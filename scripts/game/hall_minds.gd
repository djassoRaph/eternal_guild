# hall_minds.gd — what the hired have on their minds, and what happened to them (Story 28.2, SO-1). GameManager's
# child, like the Mailbox (no autoload, no global class name: loaded by path). It alone writes quirk, memories, concern,
# concern_before and ready_since on the roster's records; the hall and everything else only read them. It keeps what
# happened (the last 40 events), the quirks of this run's dead, the seats kept empty for the dead and the day it last
# chose. The rules are hall_minds_rules.gd; the data is data/characters/concerns.json and quirks.json. It says nothing:
# no ledger line, no letter, no banner (plan 13 §6.1).
# Story 28.3: it alone writes a talk too (talk_begun, when the hall's window shows its first line): the day they talked
# (talked_day), their last short line (last_short), the concern talked over (talked) and eased (eased), and the lines
# said this run (spoken, saved). The rules are hall_talk_rules.gd.
# Story 28.5: it alone writes what the player overheard of an evening (heard, from hall_evening.gd): each exchange is
# heard once a run (overheard, saved).
extends Node

const RULES := preload("res://scripts/game/hall_minds_rules.gd")
const TALK := preload("res://scripts/game/hall_talk_rules.gd")
const CONCERNS_PATH := "res://data/characters/concerns.json"
const QUIRKS_PATH := "res://data/characters/quirks.json"
const READY := AdventurerStatus.Status.READY
const WOUNDED := AdventurerStatus.Status.WOUNDED
const DEAD := AdventurerStatus.Status.DEAD

## What happened: [{id, day, kind, adv_id, name, class, with: [ids], job, place, seat}] (a death also: seat_at,
## hire_day), the oldest dropped after 40. Kinds: hired, sent, well, failed, listened, died, left.
var events: Array = []
var next_event_id: int = 1
## The quirks of this run's dead: never given again this run.
var spent_quirks: Array = []
## The seats kept empty for the dead: [{seat, until}] (free again on `until`).
var empty_seats: Array = []
## The day the morning's choice was last made (0: never).
var settled_day: int = 0
## Story 28.3: the openers and conversations said this run: [{line: "<file>/<title>", by, day}] (hall_talk_rules.gd).
var spoken: Array = []
## Story 28.5: the evening exchanges overheard this run: [{id, a, b, day}] (an exchange of hall_evening.json, its two).
var overheard: Array = []
## quirks.json's rows and concerns.json's numbers, as the rules read them.
var quirks: Array = []
var cfg: Dictionary = {}
## Each warning is said once a session: line -> true.
var warned: Dictionary = {}
## The quirk's pick (tests): n -> an index in [0, n). Not valid: HallMinds' own dice (_rng), so a pick never moves the
## shared random numbers the missions roll on.
var roll: Callable = Callable()
var _rng := RandomNumberGenerator.new()
var quirks_path: String = QUIRKS_PATH
var concerns_path: String = CONCERNS_PATH

var _gm: Node = null
## The roster as last seen: id -> {name, class, seat}. Somebody gone from it without a death has left.
var _known: Dictionary = {}
## Deaths whose loss nobody remembers yet: event ids. The resolver writes it (with the job); else the next morning.
var _unmourned: Array = []


func _ready() -> void:
	_gm = get_parent()
	_rng.randomize()
	reload_data()
	var ab := get_node_or_null("/root/AdventurerBus")
	if ab != null:
		ab.adventurer_hired.connect(_on_hired)
		ab.mission_dispatched.connect(_on_dispatched)
		ab.adventurer_roster_changed.connect(_on_roster_changed)
		ab.adventurer_recovered.connect(_on_recovered)
	var lb := get_node_or_null("/root/LegacyBus")
	if lb != null:
		lb.adventurer_died.connect(_on_died)
	var gb := get_node_or_null("/root/GameBus")
	if gb != null:
		gb.day_phase_changed.connect(_on_phase)
	know_roster()


## Reads the two files again; each bad value or row is warned about once a session.
func reload_data() -> void:
	var w: Array = []
	cfg = RULES.checked_concerns(_read_json(concerns_path), w)
	quirks = RULES.checked_quirks(_read_json(quirks_path), w)
	for line in w:
		_warn(str(line))


## A new run: nothing has happened yet.
func reset() -> void:
	events = []
	next_event_id = 1
	spent_quirks = []
	empty_seats = []
	settled_day = 0
	spoken = []
	overheard = []
	_unmourned = []
	know_roster()


## Takes the roster as it is now as the one last seen (after a load, a new run, a test's roster).
func know_roster() -> void:
	_known = {}
	for a in _roster():
		if a is Dictionary:
			_known[_id(a)] = _who(a)


## quirks.json's row for `id`; {} when there is none.
func quirk_row(id: String) -> Dictionary:
	for r in quirks:
		if r is Dictionary and str(r.get("id", "")) == id:
			return r
	return {}


## The seats kept empty for the dead today, by name.
func empty_now() -> Array:
	return RULES.empty_now(empty_seats, _day())


## The event `id` (what a concern is about), a copy; {} when it is no longer kept.
func event_of(id: int) -> Dictionary:
	return _event(id).duplicate(true)


## The hall chose `seat` for what is on `rec`'s mind: written once in the concern and kept until it ends. false when
## nothing is on their mind, or a chair is already theirs.
func borrow(rec: Dictionary, seat: String) -> bool:
	var c = rec.get("concern")
	if seat == "" or not (c is Dictionary) or (c as Dictionary).is_empty() or str((c as Dictionary).get("seat", "")) != "":
		return false
	(c as Dictionary)["seat"] = seat
	return true


## The morning's choice, once a day (on "morning", and after a load whose day wasn't chosen yet): the losses no
## resolver reported are remembered, the empty seats whose days are over are free, and everybody in the hall gets
## their concern. What ended or was replaced goes to concern_before, for good.
func settle() -> void:
	var day := _day()
	for id in _unmourned.duplicate():
		_mourn(_event(int(id)))
	_unmourned = []
	empty_seats = RULES.still_empty(empty_seats, day)
	var roster := _roster()
	var chosen: Dictionary = RULES.settle(roster, events, day, cfg)
	for a in roster:
		if not (a is Dictionary) or not chosen.has(_id(a)):
			continue
		var now: Dictionary = (chosen[_id(a)] as Dictionary).duplicate()
		var old := RULES.clean_concern(a.get("concern"))
		if not old.is_empty() and old != now:
			a["concern_before"] = RULES.past(a.get("concern_before", []), old)
		if RULES.eased_before(now, day):
			now["seat"] = ""   # Story 28.3: eased, they sit in their own seat from this morning; the borrowed chair is free
		a["concern"] = now
	settled_day = day


## Story 28.3: the hall's window showed a talk's first line (TT-1: an Esc before it spends nothing). `lines`: the opener
## and conversation said ("<file>/<title>"), none for the short line; `short_title`: the short line said, if one. The
## day is spent (talked_day); a hard day is eased by their first E of a day, once a concern (until a day sooner, eased
## today); lines said talk the concern over and go to `spoken`. false: nobody on the roster has `adv_id`.
func talk_begun(adv_id: int, lines: Array, short_title: String = "") -> bool:
	var rec: Dictionary = {}
	for a in _roster():
		if a is Dictionary and _id(a) == adv_id:
			rec = a
			break
	if rec.is_empty():
		return false
	var day := _day()
	var c = rec.get("concern")
	if c is Dictionary and not (c as Dictionary).is_empty():
		if TALK.eases(rec, c, day):
			c["until"] = int(c.get("until", day)) - 1
			c["eased"] = day
		if not lines.is_empty():
			c["talked"] = true
	for l in lines:
		spoken.append({"line": str(l), "by": adv_id, "day": day})
	rec["talked_day"] = day
	if short_title != "":
		rec["last_short"] = short_title
	return true


## Story 28.5: the player heard exchange `id` begin between `a_id` and `b_id` (hall_evening.gd, at its first line). It
## is never played again this run. Nothing else changes: no concern, memory or record.
func heard(id: String, a_id: int, b_id: int) -> void:
	overheard.append({"id": id, "a": a_id, "b": b_id, "day": _day()})


## What a resolver made of a contract (GameManager._resolve_mission, before anybody hears of the result): an event for
## each who went (well, failed or listened, with the job, the contract's own place and who else went; a death
## completes the event written when they died) and the memory of it; the loss of the dead, for everybody of the guild.
func mission_resolved(entry: Dictionary, result: Dictionary) -> void:
	var m: Dictionary = entry.get("mission") if entry.get("mission") is Dictionary else {}
	var kind_of_job := str(result.get("type", ""))
	var job := str(result.get("mission_name", m.get("name", "")))
	var where := _place_of(m)
	if kind_of_job == "listen" and result.get("place") is String and str(result.get("place")) != "":
		where = str(result.get("place"))
	var people: Array = []
	if entry.get("party") is Array:
		people = (entry.get("party") as Array).filter(func(a): return a is Dictionary)
	elif entry.get("adventurer") is Dictionary:
		people = [entry.get("adventurer")]
	var fates := {}
	var members = result.get("members")
	if members is Array:
		for mm in members:
			if mm is Dictionary:
				fates[_int(mm.get("id"))] = str(mm.get("fate", ""))
	var ids: Array = people.map(func(a): return _id(a))
	var success := bool(result.get("success", false))
	var made: Array = []
	var deaths: Array = []
	for a in people:
		var id := _id(a)
		var others: Array = ids.filter(func(i): return i != id)
		if a.get("status") == DEAD or fates.get(id, "") == "dead" or (kind_of_job == "solo" and result.get("alive") == false):
			var d := _pending_death(id)
			if d.is_empty():
				d = _record_death(a)
			d["job"] = job
			d["place"] = where
			d["with"] = others
			deaths.append(d)
			continue
		var kind := "listened" if kind_of_job == "listen" else ("well" if success else "failed")
		made.append([a, _add_event(kind, a, {"with": others, "job": job, "place": where})])
		if kind == "listened":
			a["ready_since"] = _day()
	var names := _names()
	for pair in made:
		_remember(pair[0], RULES.memory_from(pair[1], pair[0], names))
	for d in deaths:
		_unmourned.erase(int(d.id))
		_mourn(d)


func get_save_data() -> Dictionary:
	return {"events": events.duplicate(true), "next_event_id": next_event_id, "spent_quirks": spent_quirks.duplicate(),
		"empty_seats": empty_seats.duplicate(true), "settled_day": settled_day, "spoken": spoken.duplicate(true),
		"overheard": overheard.duplicate(true)}


## A save's minds back: junk dropped, the ids and days whole numbers again. The records are healed (an older save: a
## quirk given, the background filled from the list by id, no memories, nothing on their mind, the ready ready since
## today), and a day not chosen yet is chosen now (the day's autosave is written before "morning").
func load_save_data(v) -> void:
	var d: Dictionary = v if v is Dictionary else {}
	events = RULES.clean_events(d.get("events"))
	var last := 0
	for e in events:
		last = maxi(last, int(e.id))
	var n = d.get("next_event_id")
	next_event_id = maxi(maxi(1, int(n) if _whole(n) else 1), last + 1)
	spent_quirks = RULES.clean_spent(d.get("spent_quirks"))
	empty_seats = RULES.clean_empty(d.get("empty_seats"))
	var s = d.get("settled_day")
	settled_day = int(s) if _whole(s) else 0
	spoken = TALK.clean_spoken(d.get("spoken"))   # an older save: nothing said yet
	overheard = RULES.clean_overheard(d.get("overheard"))   # an older save: nothing overheard yet
	_unmourned = []
	_heal_records()
	know_roster()
	if settled_day != _day():
		settle()


func _heal_records() -> void:
	var day := _day()
	var backgrounds := _backgrounds()
	for a in _roster():
		if not (a is Dictionary):
			continue
		if not a.has("quirk"):
			a["quirk"] = _pick(RULES.free_quirks(quirks, _roster(), spent_quirks))
		elif not (a.get("quirk") is String):
			a["quirk"] = ""
		if not (a.get("background") is String) and not backgrounds.is_empty():
			a["background"] = str(backgrounds[posmod(_id(a), backgrounds.size())])
		a["memories"] = RULES.clean_memories(a.get("memories"))
		a["concern"] = RULES.clean_concern(a.get("concern"))
		if a.has("concern_before"):
			a["concern_before"] = RULES.clean_before(a.get("concern_before"))
		var rs = a.get("ready_since")
		if _whole(rs):
			a["ready_since"] = int(rs)
		elif a.get("status") == READY:
			a["ready_since"] = day
		else:
			a.erase("ready_since")
		var td = a.get("talked_day")   # Story 28.3: kept only as a day
		if _whole(td):
			a["talked_day"] = int(td)
		else:
			a.erase("talked_day")
		if not (a.get("last_short") is String):
			a.erase("last_short")


# --- what the game tells it ------------------------------------------------------------------------------------------

## A hire: a quirk nobody living has and no dead one of this run had (none left: none), the first memory, ready from
## today, and new here at once while fewer than two are.
func _on_hired(rec: Dictionary) -> void:
	var day := _day()
	rec["quirk"] = _pick(RULES.free_quirks(quirks, _roster(), spent_quirks))
	var e := _add_event("hired", rec, {})
	rec["memories"] = []
	_remember(rec, RULES.memory_from(e, rec, _names()))
	rec["ready_since"] = day
	rec["concern"] = {}
	var new_ones := 0
	for a in _roster():
		var c: Dictionary = RULES.clean_concern(a.get("concern")) if a is Dictionary else {}
		if not c.is_empty() and str(c.kind) == "new_here" and day < int(c.until):
			new_ones += 1
	if new_ones < int(cfg.get("per_event", 2)):
		rec["concern"] = {"kind": "new_here", "about": int(e.id), "since": day, "until": day + int(cfg["new_here"]["days"]), "seat": ""}
	_known[_id(rec)] = _who(rec)


## Sent out: a `sent` event; whatever was on their mind is over, for good; they are no longer waiting.
func _on_dispatched(advs: Array, mission, _hex_id: String) -> void:
	var m: Dictionary = mission if mission is Dictionary else {}
	var ids: Array = advs.filter(func(a): return a is Dictionary).map(func(a): return _id(a))
	for a in advs:
		if not (a is Dictionary):
			continue
		var id := _id(a)
		_add_event("sent", a, {"with": ids.filter(func(i): return i != id), "job": str(m.get("name", "")), "place": _place_of(m)})
		var old := RULES.clean_concern(a.get("concern"))
		if not old.is_empty():
			a["concern_before"] = RULES.past(a.get("concern_before", []), old)
		a["concern"] = {}
		a.erase("ready_since")


## A death (LegacyBus.adventurer_died: the record, seat included, before it leaves the roster).
func _on_died(rec: Dictionary) -> void:
	_record_death(rec)


## Ready again (AdventurerBus.adventurer_recovered): ready from today; a healed wound is a memory, a night's rest isn't.
func _on_recovered(rec: Dictionary, from_status: int) -> void:
	rec["ready_since"] = _day()
	if from_status == WOUNDED:
		_remember(rec, RULES.memory_plain(_day(), "recovered"))


## Somebody known yesterday and gone without a death (dismissed, deserted): `left`.
func _on_roster_changed() -> void:
	var now := {}
	for a in _roster():
		if a is Dictionary:
			now[_id(a)] = _who(a)
	for id in _known:
		if not now.has(id):
			var w: Dictionary = _known[id]
			_add_event("left", {"id": id, "name": w["name"], "class": w["class"], "seat": w["seat"]}, {})
	_known = now


func _on_phase(phase: String) -> void:
	if phase == "morning" and settled_day != _day():
		settle()


# --- events and memories ---------------------------------------------------------------------------------------------

func _add_event(kind: String, rec: Dictionary, extra: Dictionary) -> Dictionary:
	var e := {"id": next_event_id, "day": _day(), "kind": kind, "adv_id": _id(rec), "name": str(rec.get("name", "")),
		"class": str(rec.get("class", "")), "with": [], "job": "", "place": "", "seat": _seat_of(rec)}
	e.merge(extra, true)
	next_event_id += 1
	events.append(e)
	while events.size() > RULES.EVENTS_KEPT:
		events.pop_front()
	return e


## A death written now: the `died` event (with where their seat stands and their hire day, for who feels it), their
## seat kept empty, their quirk spent; the loss is remembered when a resolver reports it, else the next morning.
func _record_death(rec: Dictionary) -> Dictionary:
	var extra := {}
	var at = rec.get("seat_at")
	if at is Array and (at as Array).size() == 2 and (at as Array).all(func(x): return (x is int or x is float) and is_finite(float(x))):
		extra["seat_at"] = [float(at[0]), float(at[1])]
	if _whole(rec.get("hire_day")):
		extra["hire_day"] = int(rec.get("hire_day"))
	var e := _add_event("died", rec, extra)
	var seat := _seat_of(rec)
	if seat != "":
		empty_seats.append({"seat": seat, "until": RULES.empty_until(_day(), cfg)})
	var q = rec.get("quirk")
	if q is String and str(q) != "" and not spent_quirks.has(str(q)):
		spent_quirks.append(str(q))
	_unmourned.append(int(e.id))
	_known.erase(_id(rec))
	return e


## The died event of `id` whose loss nobody remembers yet; {} when there is none.
func _pending_death(id: int) -> Dictionary:
	for eid in _unmourned:
		var e := _event(int(eid))
		if not e.is_empty() and _int(e.get("adv_id")) == id:
			return e
	return {}


## Everybody of the guild remembers the loss of `e`'s dead.
func _mourn(e: Dictionary) -> void:
	if e.is_empty():
		return
	var names := _names()
	for a in _roster():
		if a is Dictionary and a.get("status") != DEAD:
			_remember(a, RULES.memory_from(e, a, names))


func _remember(rec: Dictionary, m: Dictionary) -> void:
	if m.is_empty():
		return
	var list = rec.get("memories")
	rec["memories"] = RULES.remember(list if list is Array else [], m)


## id -> name, of everybody the events and the roster know.
func _names() -> Dictionary:
	var out := {}
	for e in events:
		if e is Dictionary:
			out[_int(e.get("adv_id"))] = str(e.get("name", ""))
	for a in _roster():
		if a is Dictionary:
			out[_id(a)] = str(a.get("name", ""))
	return out


func _event(id: int) -> Dictionary:
	for e in events:
		if e is Dictionary and _int(e.get("id")) == id:
			return e
	return {}


# --- small helpers -------------------------------------------------------------------------------------------------

func _pick(free: Array) -> String:
	if free.is_empty():
		return ""
	var i: int = int(roll.call(free.size())) if roll.is_valid() else _rng.randi_range(0, free.size() - 1)
	return str(free[posmod(i, free.size())])


func _day() -> int:
	return int(_gm.get("current_day")) if _gm != null else 0


func _roster() -> Array:
	var r = _gm.get("adventurers") if _gm != null else null
	return r if r is Array else []


## The recruits' backgrounds (GameManager.RECRUIT_BACKGROUNDS), for an older save's records.
func _backgrounds() -> Array:
	if _gm == null or _gm.get_script() == null:
		return []
	var list = _gm.get_script().get_script_constant_map().get("RECRUIT_BACKGROUNDS", [])
	return list if list is Array else []


func _id(a) -> int:
	return _int((a as Dictionary).get("id")) if a is Dictionary else -1


func _who(a: Dictionary) -> Dictionary:
	return {"name": str(a.get("name", "")), "class": str(a.get("class", "")), "seat": _seat_of(a)}


func _seat_of(a: Dictionary) -> String:
	var s = a.get("seat", "")
	return str(s) if s is String else ""


## A contract's own place; none: "" (never invented).
func _place_of(m: Dictionary) -> String:
	var p = m.get("place", "")
	return str(p) if p is String else ""


func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(v) == floorf(float(v)))


func _int(v) -> int:
	return int(v) if _whole(v) else -1


func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _warn(line: String) -> void:
	if warned.has(line):
		return
	warned[line] = true
	push_warning(line)
