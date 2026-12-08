# hall_minds_rules.gd — what is on a hired person's mind (Story 28.2), pure and static so the suite feeds them fixtures:
# the two data files read with their fallbacks, which quirks are free, a card's suit, how close one stood to the dead,
# the morning's candidates and who holds what, where each one is at an hour, the chair one borrows, the memory an
# event leaves and what a save's junk becomes. No dice: the same roster, events and day give the same minds. It knows
# the roster's records (Dictionaries) and the status enum, and nothing else of the game. HallMinds (hall_minds.gd)
# keeps the state and asks; the data is data/characters/concerns.json and quirks.json. No global class name: loaded by path.
extends RefCounted

const HALL := preload("res://scripts/game/hall_presence_rules.gd")

## What can be on a mind; when two weigh the same, the earlier in this list comes first.
const CONCERNS := ["someone_died", "kept_waiting", "good_day", "new_here"]
const PHASES := ["morning", "day", "dusk", "evening", "late_night"]
const BY_DAY := ["morning", "day"]
const SUITS := ["wands", "cups", "swords", "pentacles"]
const PLACES := ["board", "door", "fire", "pillar"]
const EVENT_KINDS := ["hired", "sent", "well", "failed", "listened", "died", "left"]
const MEMORY_KINDS := ["hired", "well", "failed", "hurt", "listened", "lost", "recovered"]
const TIES := ["out_together", "seat_neighbour", "same_day", "same_class", "one_roof"]
const MEMORIES_KEPT := 20
const EVENTS_KEPT := 40
const PAST_KEPT := 6
## Two seats this close (metres, on the floor) are neighbours.
const NEIGHBOUR_METRES := 2.0
## A good day's cheer: once, at a minute of the day clock from 18:00, spread over three hours by id.
const CHEER_FROM := 1080
const CHEER_SPREAD := 180
const EPS := 0.000001
const READY := AdventurerStatus.Status.READY
const WOUNDED := AdventurerStatus.Status.WOUNDED

## concerns.json's built-in copy: every key the file must hold, with the value used when it (or the key) is bad.
const DEFAULTS := {
	"nothing_below": 0.6,
	"beats_by": 1.2,
	"per_event": 2,
	"new_here": {"weight": 1.0, "days": 2, "within_days": 3},
	"good_day": {"weight": 1.0, "days": 2},
	"someone_died": {"weight": 2.0, "days": 4, "within_days": 4, "empty_days": 3,
		"ties": {"out_together": 1.0, "seat_neighbour": 0.7, "same_day": 0.6, "same_class": 0.5, "one_roof": 0.4}, "one_roof_days": 2},
	"kept_waiting": {"weight": 1.2, "days": 3, "after_days": 4},
	"traits": {
		"brave": {"kept_waiting": 1.5, "someone_died": 1.2},
		"lucky": {"good_day": 1.3, "kept_waiting": 0.7},
		"experienced": {"someone_died": 1.3, "new_here": 0.6},
		"reckless": {"kept_waiting": 1.7, "good_day": 0.8},
		"greedy": {"good_day": 1.3, "kept_waiting": 1.2, "someone_died": 0.8},
	},
	"majors": {"wands": [4, 8, 10, 14, 16, 19, 20], "cups": [2, 7, 12, 13, 18], "swords": [0, 1, 6, 11, 17], "pentacles": [3, 5, 9, 15, 21]},
	"places": {
		"board": [[5.6, 0.7, -17.9, -119.0], [5.6, 0.7, -16.4, -140.0]],
		"door": [[6.9, 0.0, 0.9, -130.0], [7.6, 0.0, 1.6, -131.0]],
		"fire": [[0.3, 0.0, -7.9, -110.0]],
		"pillar": [[7.7, 0.0, -2.4, 180.0]],
	},
}
## Each concern's numbers: w a weight above 0, d whole days from 1, d0 whole days from 0, ties the ties' weights.
const BLOCKS := {
	"new_here": {"weight": "w", "days": "d", "within_days": "d"},
	"good_day": {"weight": "w", "days": "d"},
	"someone_died": {"weight": "w", "days": "d", "within_days": "d", "empty_days": "d", "ties": "ties", "one_roof_days": "d0"},
	"kept_waiting": {"weight": "w", "days": "d", "after_days": "d"},
}


# --- the two files ---------------------------------------------------------------------------------------------------

## concerns.json as the minds use it: the built-in copy with every good value of `raw` on top. Each bad or missing
## value keeps the built-in one; the file's traits replace the built-in ones (a trait's name read without case). One
## line in `warn` for the whole file when anything was bad or missing.
static func checked_concerns(raw, warn: Array = []) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	if not (raw is Dictionary):
		warn.append("[Hall] fallback: concerns.json is not an object; the built-in numbers")
		return out
	var d: Dictionary = raw
	var bad := []
	for key in ["nothing_below", "beats_by", "per_event"]:
		var v = d.get(key)
		if key == "nothing_below" and _is_number(v) and float(v) >= 0.0:
			out[key] = float(v)
		elif key == "beats_by" and _is_number(v) and float(v) >= 1.0:
			out[key] = float(v)
		elif key == "per_event" and _whole(v) and int(v) >= 1:
			out[key] = int(v)
		else:
			bad.append("%s %s" % [key, v])
	for kind in BLOCKS:
		var block = d.get(kind)
		if not (block is Dictionary):
			bad.append("%s %s" % [kind, block])
			continue
		var spec: Dictionary = BLOCKS[kind]
		for k in spec:
			var v = (block as Dictionary).get(k)
			if str(spec[k]) == "ties":
				_read_ties(v, out[kind]["ties"], kind, bad)
			elif _fits(str(spec[k]), v):
				out[kind][k] = float(v) if str(spec[k]) == "w" else int(v)
			else:
				bad.append("%s.%s %s" % [kind, k, v])
	var traits = d.get("traits")
	if traits is Dictionary:
		var rows := {}
		for k in traits:
			var who := str(k).strip_edges().to_lower()
			if who == "" or who.begins_with("_"):
				continue
			var row = (traits as Dictionary)[k]
			if not (row is Dictionary):
				bad.append("traits.%s %s" % [who, row])
				continue
			var nums := {}
			for c in row:
				var n = (row as Dictionary)[c]
				if str(c) in CONCERNS and _is_number(n) and float(n) >= 0.0:
					nums[str(c)] = float(n)
				else:
					bad.append("traits.%s.%s %s" % [who, c, n])
			rows[who] = nums
		out["traits"] = rows
	else:
		bad.append("traits %s" % [traits])
	if _majors_ok(d.get("majors")):
		var m := {}
		for s in SUITS:
			m[s] = (d["majors"][s] as Array).map(func(n): return int(n))
		out["majors"] = m
	else:
		bad.append("majors (four suits, each Major 0 to 21 once)")
	var spots = d.get("places")
	if spots is Dictionary:
		for p in PLACES:
			var list = (spots as Dictionary).get(p)
			if _spots_ok(list):
				out["places"][p] = (list as Array).map(func(s): return _floats(s))
			else:
				bad.append("places.%s %s" % [p, list])
	else:
		bad.append("places %s" % [spots])
	if not bad.is_empty():
		warn.append("[Hall] fallback: concerns.json: %s; the built-in values for those" % [bad])
	return out


static func _read_ties(v, into: Dictionary, kind: String, bad: Array) -> void:
	if not (v is Dictionary):
		bad.append("%s.ties %s" % [kind, v])
		return
	for t in TIES:
		var n = (v as Dictionary).get(t)
		if _is_number(n) and float(n) >= 0.0:
			into[t] = float(n)
		else:
			bad.append("%s.ties.%s %s" % [kind, t, n])


static func _fits(spec: String, v) -> bool:
	if spec == "w":
		return _is_number(v) and float(v) > 0.0
	if spec == "d":
		return _whole(v) and int(v) >= 1
	if spec == "d0":
		return _whole(v) and int(v) >= 0
	return false


static func _majors_ok(v) -> bool:
	if not (v is Dictionary):
		return false
	var seen := {}
	for s in SUITS:
		var list = (v as Dictionary).get(s)
		if not (list is Array):
			return false
		for n in list:
			if not _whole(n) or int(n) < 0 or int(n) > 21 or seen.has(int(n)):
				return false
			seen[int(n)] = true
	return seen.size() == 22


## A list of at least one spot, each [x, y, z, facing in degrees].
static func _spots_ok(v) -> bool:
	if not (v is Array) or (v as Array).is_empty():
		return false
	for s in v:
		if not (s is Array) or (s as Array).size() != 4 or not (s as Array).all(func(n): return _is_number(n)):
			return false
	return true


## quirks.json's rows as the minds use them, in the file's order. A broken row is dropped with one line in `warn`;
## a file with no list of quirks gives nobody one (one line).
static func checked_quirks(raw, warn: Array = []) -> Array:
	var list = (raw as Dictionary).get("quirks") if raw is Dictionary else null
	if not (list is Array):
		warn.append("[Hall] fallback: quirks.json holds no list of quirks; nobody has one")
		return []
	var out := []
	var seen := {}
	for r in list:
		var fault := _quirk_fault(r, seen)
		if fault != "":
			warn.append("[Hall] fallback: a quirk dropped (%s): %s" % [fault, r])
			continue
		var row: Dictionary = r
		var id := str(row["id"])
		seen[id] = true
		if str(row["kind"]) == "thing":
			out.append({"id": id, "kind": "thing", "what": str(row.get("what", "")), "prop": str(row["prop"]), "on": str(row.get("on", "table")),
				"from": str(row.get("from", "")), "ahead": float(row.get("ahead", 0.55)), "side": float(row.get("side", 0.0)),
				"scale": float(row.get("scale", 1.0)), "texture": str(row.get("texture", ""))})
		else:
			out.append({"id": id, "kind": "place", "what": str(row.get("what", "")), "place": str(row["place"]),
				"phases": _strings(row.get("phases", [])), "hours": _floats(row["hours"]) if row.has("hours") else [],
				"pose": str(row.get("pose", "stand"))})
	return out


## Why a quirk's row can't be used; "" when it can.
static func _quirk_fault(r, seen: Dictionary) -> String:
	if not (r is Dictionary):
		return "not an object"
	var row: Dictionary = r
	if not (row.get("id") is String) or str(row.get("id")) == "":
		return "no id"
	if seen.has(str(row["id"])):
		return "the id is taken"
	var kind := str(row.get("kind")) if row.get("kind") is String else ""
	if kind == "thing":
		if not (row.get("prop") is String) or str(row.get("prop")) == "":
			return "no prop"
		if not (row.get("on", "table") is String) or not (str(row.get("on", "table")) in ["table", "floor"]):
			return "on is table or floor"
		var from = row.get("from", "")
		if not (from is String) or (str(from) != "" and not (str(from) in PHASES)):
			return "from is a phase of the day clock"
		for k in ["ahead", "side"]:
			if row.has(k) and not _is_number(row[k]):
				return "%s is a number" % k
		if row.has("scale") and not (_is_number(row["scale"]) and float(row["scale"]) > 0.0):
			return "scale is above 0"
		if row.has("texture") and not (row["texture"] is String):
			return "texture is a path"
		return ""
	if kind == "place":
		if not (row.get("place") is String) or not (str(row.get("place")) in PLACES):
			return "place is one of %s" % [PLACES]
		if not row.has("phases") and not row.has("hours"):
			return "no hour"
		if row.has("phases"):
			var ph = row["phases"]
			if not (ph is Array) or (ph as Array).is_empty() or not (ph as Array).all(func(p): return p is String and str(p) in PHASES):
				return "phases are phases of the day clock"
		if row.has("hours"):
			var h = row["hours"]
			if not (h is Array) or (h as Array).size() != 2 or not (h as Array).all(func(n): return _is_number(n)) \
					or float(h[0]) < 0.0 or float(h[0]) >= float(h[1]) or float(h[1]) > 24.0:
				return "hours are [from, to) of the day"
		if not (row.get("pose", "stand") is String) or not (str(row.get("pose", "stand")) in ["stand", "floor"]):
			return "pose is stand or floor"
		return ""
	return "kind is thing or place"


## The quirks a new person may get, in the file's order: none a living person of `roster` has, none in `spent` (a dead
## person's, never again this run).
static func free_quirks(rows: Array, roster: Array, spent: Array) -> Array:
	var held := {}
	for r in roster:
		if r is Dictionary and HALL.living(r) and (r as Dictionary).get("quirk") is String:
			held[str((r as Dictionary).get("quirk"))] = true
	var out := []
	for row in rows:
		if not (row is Dictionary):
			continue
		var id := str((row as Dictionary).get("id", ""))
		if id != "" and not held.has(id) and not spent.has(id):
			out.append(id)
	return out


# --- a card, a tie ---------------------------------------------------------------------------------------------------

## A card's suit by its id: a Minor's own; a Major's by its number (`majors`: the data's table); no card, or one
## nobody knows: Swords.
static func suit_of(card, majors: Dictionary) -> String:
	var id := str(card) if card is String else ""
	for s in SUITS:
		if id.begins_with(s + "_"):
			return s
	if id.begins_with("major_"):
		var n := id.get_slice("_", 1)
		if n.is_valid_int():
			for s in SUITS:
				if majors.get(s, []) is Array and (majors.get(s, []) as Array).has(int(n)):
					return s
	return "swords"


## How close `rec` stood to the dead of `event` (a died event): the strongest of the ties that hold; none, or the
## event is no death, or it is their own: 0.
static func tie(rec: Dictionary, event: Dictionary, cfg: Dictionary) -> float:
	var me := _int(rec.get("id"), -1)
	if str(event.get("kind", "")) != "died" or me == _int(event.get("adv_id"), -2):
		return 0.0
	var block: Dictionary = cfg.get("someone_died", DEFAULTS["someone_died"])
	var t: Dictionary = block.get("ties", {})
	var best := 0.0
	if _ints(event.get("with", [])).has(me) or _went_with(rec, str(event.get("name", ""))):
		best = maxf(best, float(t.get("out_together", 0.0)))
	if _is_xz(rec.get("seat_at")) and _is_xz(event.get("seat_at")) and _dist(rec.get("seat_at"), event.get("seat_at")) <= NEIGHBOUR_METRES + EPS:
		best = maxf(best, float(t.get("seat_neighbour", 0.0)))
	var mine = rec.get("hire_day")
	var theirs = event.get("hire_day")
	if _whole(mine) and _whole(theirs):
		if int(mine) == int(theirs):
			best = maxf(best, float(t.get("same_day", 0.0)))
		var by := _int(event.get("day"), 0) - int(block.get("one_roof_days", 2))
		if int(mine) <= by and int(theirs) <= by:
			best = maxf(best, float(t.get("one_roof", 0.0)))
	var cls := str(rec.get("class", "")).strip_edges().to_lower()
	if cls != "" and cls == str(event.get("class", "")).strip_edges().to_lower():
		best = maxf(best, float(t.get("same_class", 0.0)))
	return best


## Whether one of `rec`'s memories names `who` as somebody they were out with.
static func _went_with(rec: Dictionary, who: String) -> bool:
	var list = rec.get("memories", [])
	if who == "" or not (list is Array):
		return false
	for m in list:
		if m is Dictionary and (m as Dictionary).get("with") is Array and ((m as Dictionary).get("with") as Array).has(who):
			return true
	return false


# --- the morning's choice ----------------------------------------------------------------------------------------------

## The trait's number for `kind` (no row, or no number: 1).
static func _trait(rec: Dictionary, kind: String, cfg: Dictionary) -> float:
	var row = (cfg.get("traits", {}) as Dictionary).get(str(rec.get("personality", "")).strip_edges().to_lower(), {})
	return float((row as Dictionary).get(kind, 1.0)) if row is Dictionary else 1.0


## What a concern weighs for `rec`: the kind's weight, times the trait's number, times (a death) the tie to it.
static func weight_of(rec: Dictionary, concern: Dictionary, events: Array, cfg: Dictionary) -> float:
	var kind := str(concern.get("kind", ""))
	if not (kind in CONCERNS):
		return 0.0
	var w := float(cfg[kind]["weight"]) * _trait(rec, kind, cfg)
	if kind == "someone_died":
		var e := _event(events, _int(concern.get("about"), -1))
		if not e.is_empty():
			w *= tie(rec, e, cfg)
	return w


## What could be on `rec`'s mind on `day`: [{kind, about, weight, days}], the strongest first (then by CONCERNS'
## order). new_here: their own hire, within_days; good_day: back well and whole from last night; someone_died: within
## within_days, weight times tie times trait; kept_waiting: READY since `ready_since` for after_days while somebody else
## was sent (about: the day the wait began). Below nothing_below: none. Nothing about what they hold, or held.
static func candidates(rec: Dictionary, events: Array, day: int, cfg: Dictionary) -> Array:
	var me := _int(rec.get("id"), -1)
	var status := HALL.status_of(rec)
	var out := []
	for e in events:
		if not (e is Dictionary):
			continue
		var ev: Dictionary = e
		var kind := str(ev.get("kind", ""))
		var age := day - _int(ev.get("day"), -9999)
		var who := _int(ev.get("adv_id"), -2)
		var eid := _int(ev.get("id"), -1)
		if kind == "hired" and who == me and age >= 0 and age < int(cfg["new_here"]["within_days"]):
			out.append(_offer("new_here", eid, rec, 1.0, cfg))
		elif kind == "well" and who == me and age == 0 and status != WOUNDED:
			out.append(_offer("good_day", eid, rec, 1.0, cfg))
		elif kind == "died" and age >= 0 and age < int(cfg["someone_died"]["within_days"]):
			var t := tie(rec, ev, cfg)
			if t > 0.0:
				out.append(_offer("someone_died", eid, rec, t, cfg))
	var since = rec.get("ready_since")
	if status == READY and _whole(since) and day - int(since) >= int(cfg["kept_waiting"]["after_days"]):
		for e in events:
			if e is Dictionary and str((e as Dictionary).get("kind", "")) == "sent" and _int((e as Dictionary).get("adv_id"), me) != me \
					and _int((e as Dictionary).get("day"), -9999) >= int(since) and _int((e as Dictionary).get("day"), day + 1) <= day:
				out.append(_offer("kept_waiting", int(since), rec, 1.0, cfg))
				break
	var had := clean_before(rec.get("concern_before", []))
	var now := clean_concern(rec.get("concern"))
	if not now.is_empty():
		had.append({"kind": now["kind"], "about": now["about"]})
	var floor_w := float(cfg.get("nothing_below", DEFAULTS["nothing_below"]))
	out = out.filter(func(c): return float(c.weight) + EPS >= floor_w and not had.any(func(h): return h.kind == c.kind and int(h.about) == int(c.about)))
	out.sort_custom(func(a, b): return _stronger(a, b))
	return out


static func _offer(kind: String, about: int, rec: Dictionary, tie_w: float, cfg: Dictionary) -> Dictionary:
	return {"kind": kind, "about": about, "weight": float(cfg[kind]["weight"]) * tie_w * _trait(rec, kind, cfg), "days": int(cfg[kind]["days"])}


static func _stronger(a: Dictionary, b: Dictionary) -> bool:
	if absf(float(a.weight) - float(b.weight)) > EPS:
		return float(a.weight) > float(b.weight)
	var ka := CONCERNS.find(a.kind)
	var kb := CONCERNS.find(b.kind)
	if ka != kb:
		return ka < kb
	return int(a.about) < int(b.about)


## The morning's minds: {id: concern} for everybody in the hall (ready, resting, wounded); a concern is {kind, about,
## since, until, seat}, nothing much is {}. A running one stays unless a candidate weighs beats_by times as much; at
## its `until` it is over. At most per_event people hold one about the same event (a party's good day is one event),
## and at most per_event are new here, and kept waiting: the strongest, then the lower id. No dice: the roster's order
## doesn't matter, and a second settle on the same day changes nothing.
static func settle(roster: Array, events: Array, day: int, cfg: Dictionary) -> Dictionary:
	var cap := int(cfg.get("per_event", DEFAULTS["per_event"]))
	var held := {}
	var result := {}
	var running := {}
	var pairs := []
	for r in HALL.present(roster):
		var rec: Dictionary = r
		var id := _int(rec.get("id"), -1)
		var now := clean_concern(rec.get("concern"))
		result[id] = {}
		var bar := -1.0
		if not now.is_empty() and day < int(now["until"]):
			result[id] = now
			running[id] = now
			var slot := _slot(str(now["kind"]), int(now["about"]), events)
			held[slot] = int(held.get(slot, 0)) + 1
			bar = weight_of(rec, now, events, cfg) * float(cfg.get("beats_by", DEFAULTS["beats_by"]))
		for c in candidates(rec, events, day, cfg):
			if bar < 0.0 or float(c.weight) + EPS >= bar:
				pairs.append({"id": id, "c": c})
	pairs.sort_custom(func(a, b): return _pair_first(a, b))
	var moved := {}
	for p in pairs:
		var id := int(p.id)
		var c: Dictionary = p.c
		var slot := _slot(str(c.kind), int(c.about), events)
		if moved.has(id) or int(held.get(slot, 0)) >= cap:
			continue
		if running.has(id):
			var old := _slot(str(running[id]["kind"]), int(running[id]["about"]), events)
			held[old] = int(held.get(old, 0)) - 1
		held[slot] = int(held.get(slot, 0)) + 1
		result[id] = {"kind": str(c.kind), "about": int(c.about), "since": day, "until": day + int(c.days), "seat": ""}
		moved[id] = true
	return result


static func _pair_first(a: Dictionary, b: Dictionary) -> bool:
	var ca: Dictionary = a.c
	var cb: Dictionary = b.c
	if absf(float(ca.weight) - float(cb.weight)) > EPS:
		return float(ca.weight) > float(cb.weight)
	var ka := CONCERNS.find(ca.kind)
	var kb := CONCERNS.find(cb.kind)
	if ka != kb:
		return ka < kb
	if int(a.id) != int(b.id):
		return int(a.id) < int(b.id)
	return int(ca.about) < int(cb.about)


## Which share of the hall a concern takes: one event's (a party's good day is one), or being new, or being kept waiting.
static func _slot(kind: String, about: int, events: Array) -> String:
	if kind == "new_here" or kind == "kept_waiting":
		return kind
	if kind == "good_day":
		var e := _event(events, about)
		if not e.is_empty():
			var party: Array = [_int(e.get("adv_id"), -1)] + _ints(e.get("with", []))
			party.sort()
			return "well:%d:%s:%s" % [_int(e.get("day"), 0), str(e.get("job", "")), party]
	return "event:%d" % about


static func _event(events: Array, id: int) -> Dictionary:
	for e in events:
		if e is Dictionary and _int((e as Dictionary).get("id"), -1) == id:
			return e
	return {}


# --- where they are ------------------------------------------------------------------------------------------------

## Where `rec` is at `phase` (`minutes` of the day clock): {at, pose, want, seat, cheer, thing, why, about}. at: seat
## (their own), chair (one borrowed: want says which, seat names it once chosen), door, board, fire or pillar; pose:
## sit, stand or floor. A concern first, by the hour and (a death) by the card's suit; nothing on their mind and a
## habit of place at its hour: there. In their own seat, their quirk's thing is out from its phase. cheer: a good day's
## minute from dusk, else -1. `day` (Story 28.3): a concern a talk eased before `day` keeps them in their own seat at
## every hour (-1: not asked, as before).
static func place(rec: Dictionary, phase: String, minutes: float, cfg: Dictionary, quirk_row: Dictionary = {}, day: int = -1) -> Dictionary:
	var c := clean_concern(rec.get("concern"))
	var by_day := phase in BY_DAY
	var p := _seat_place(rec)
	if not c.is_empty():
		var kind := str(c["kind"])
		p["why"] = kind
		p["about"] = int(c["about"])
		if eased_before(c, day):
			pass   # eased: their own seat
		elif kind == "new_here" and by_day:
			_stand(p, "door", "stand")
		elif kind == "kept_waiting" and by_day:
			_stand(p, "board", "stand")
		elif kind == "good_day" and not by_day:
			_chair(p, "company", str(c["seat"]))
			p["cheer"] = cheer_minute(_int(rec.get("id"), 0))
		elif kind == "someone_died":
			var suit := suit_of(rec.get("tarot_card"), cfg.get("majors", DEFAULTS["majors"]))
			if suit == "wands":
				_stand(p, "board", "stand")
			elif suit == "cups":
				_chair(p, "near_empty", str(c["seat"]))
			elif suit == "pentacles":
				_stand(p, "fire", "floor")
			else:
				_chair(p, "far_empty", str(c["seat"]))
	elif str(quirk_row.get("kind", "")) == "place" and _habit_now(quirk_row, phase, minutes):
		_stand(p, str(quirk_row.get("place", "")), "floor" if str(quirk_row.get("pose", "")) == "floor" else "stand")
		p["why"] = "habit"
	if str(p["at"]) == "seat":
		p["thing"] = _thing(quirk_row, phase)
	return p


static func _seat_place(rec: Dictionary) -> Dictionary:
	var own = rec.get("seat", "")
	return {"at": "seat", "pose": "sit", "want": "", "seat": str(own) if own is String else "", "cheer": -1, "thing": "", "why": "", "about": -1}


static func _stand(p: Dictionary, at: String, pose: String) -> void:
	p["at"] = at
	p["pose"] = pose
	p["seat"] = ""


static func _chair(p: Dictionary, want: String, seat: String) -> void:
	p["at"] = "chair"
	p["pose"] = "sit"
	p["want"] = want
	p["seat"] = seat


static func _habit_now(row: Dictionary, phase: String, minutes: float) -> bool:
	var hours = row.get("hours", [])
	if hours is Array and (hours as Array).size() == 2:
		return minutes >= float(hours[0]) * 60.0 and minutes < float(hours[1]) * 60.0
	var phases = row.get("phases", [])
	return phases is Array and (phases as Array).has(phase)


## The quirk's thing, if `row` is a thing whose phase has come.
static func _thing(row: Dictionary, phase: String) -> String:
	if str(row.get("kind", "")) != "thing":
		return ""
	var from := str(row.get("from", ""))
	if from == "" or (PHASES.has(phase) and PHASES.find(phase) >= PHASES.find(from)):
		return str(row.get("id", ""))
	return ""


## Everybody of `here` placed at once: {id: place + spot + spot_index}. The standing places (board, door, fire, pillar:
## the data's spots, [x, y, z, facing]) are handed out a concern before a habit, then the earlier `since`, then the
## lower id, each the first spot left; with none left, their own seat. Who already stands at a spot of the place they
## still want keeps it (`held`: id -> "<place>:<index>"), so nobody shifts along when another leaves. Everyone else's
## spot is [] and spot_index -1 (the hall finds the chair). `day`: as place()'s (Story 28.3).
static func places(here: Array, phase: String, minutes: float, cfg: Dictionary, rows_by_id: Dictionary, held: Dictionary = {}, day: int = -1) -> Dictionary:
	var out := {}
	var standing := []
	for r in here:
		if not (r is Dictionary):
			continue
		var rec: Dictionary = r
		var id := _int(rec.get("id"), -1)
		var row = rows_by_id.get(str(rec.get("quirk", "")), {})
		var q: Dictionary = row if row is Dictionary else {}
		var p := place(rec, phase, minutes, cfg, q, day)
		p["spot"] = []
		p["spot_index"] = -1
		if str(p["at"]) in PLACES:
			var c := clean_concern(rec.get("concern"))
			standing.append({"id": id, "p": p, "rec": rec, "q": q, "habit": c.is_empty(), "since": int(c.get("since", 0))})
		else:
			out[id] = p
	standing.sort_custom(func(a, b): return _first_to_stand(a, b))
	var spots_of: Dictionary = cfg.get("places", DEFAULTS["places"])
	var taken := {}   # "<place>:<index>" -> true
	var left := []
	for s in standing:
		var at := str(s.p["at"])
		var h := str(held.get(s.id, "")) if held.get(s.id) is String else ""
		var i := int(h.get_slice(":", 1)) if h.begins_with(at + ":") and h.get_slice(":", 1).is_valid_int() else -1
		if i >= 0 and i < (spots_of.get(at, []) as Array).size() and not taken.has("%s:%d" % [at, i]):
			taken["%s:%d" % [at, i]] = true
			s.p["spot"] = spots_of[at][i]
			s.p["spot_index"] = i
			out[int(s.id)] = s.p
		else:
			left.append(s)
	for s in left:
		var p: Dictionary = s.p
		var at := str(p["at"])
		var spots: Array = spots_of.get(at, [])
		var i := 0
		while i < spots.size() and taken.has("%s:%d" % [at, i]):
			i += 1
		if i < spots.size():
			taken["%s:%d" % [at, i]] = true
			p["spot"] = spots[i]
			p["spot_index"] = i
			out[int(s.id)] = p
		else:
			var own := _seat_place(s.rec)
			own["thing"] = _thing(s.q, phase)
			own["why"] = "no_room"
			own["spot"] = []
			own["spot_index"] = -1
			out[int(s.id)] = own
	return out


static func _first_to_stand(a: Dictionary, b: Dictionary) -> bool:
	if bool(a.habit) != bool(b.habit):
		return not bool(a.habit)
	if int(a.since) != int(b.since):
		return int(a.since) < int(b.since)
	return int(a.id) < int(b.id)


## The minute of the day clock `id` cheers at on a good day: from 18:00, within three hours, the same each time.
static func cheer_minute(id: int) -> int:
	return CHEER_FROM + posmod(id * 53 + 17, CHEER_SPREAD)


## The chair somebody borrows: of `spots` ({name: [x, z]}) not in `blocked`, the nearest to `anchor` ([x, z]: the empty
## seat, or their own for company), or for far_empty the farthest; for company only within `max_metres`. Two as near:
## by name. None: "".
static func borrow(want: String, spots: Dictionary, blocked: Array, anchor, max_metres: float = INF) -> String:
	if not _is_xz(anchor):
		return ""
	var names: Array = spots.keys().map(func(k): return str(k))
	names.sort()
	var best := ""
	var best_d := 0.0
	for n in names:
		if blocked.has(n) or not _is_xz(spots.get(n)):
			continue
		var d := _dist(spots.get(n), anchor)
		if d > max_metres + EPS:
			continue
		if best == "" or (want == "far_empty" and d > best_d + EPS) or (want != "far_empty" and d < best_d - EPS):
			best = n
			best_d = d
	return best


## Whom `me` sits by on a good day, in order: who went too (`with_ids`) if they sit in their own seat, then the other
## `sitters` by the lower id; never `me`, never one of `alone` (new here: they sit alone).
static func company_order(me: int, with_ids: Array, sitters: Array, alone: Array = []) -> Array:
	var sitting := _ints(sitters)
	var skip := _ints(alone)
	var out := []
	for i in _ints(with_ids):
		if i != me and sitting.has(i) and not skip.has(i) and not out.has(i):
			out.append(i)
	sitting.sort()
	for i in sitting:
		if i != me and not skip.has(i) and not out.has(i):
			out.append(i)
	return out


# --- memories ------------------------------------------------------------------------------------------------------

## The memory `event` leaves `rec` ({} for none): their hire; a contract of theirs (well, failed, or hurt when they came
## back wounded), with its job, its place and the others out with them by name (`names`: id -> name); listening for
## work; somebody's death (lost: about them; who was out with them remembers the others). Nothing of being sent, of
## one's own death, of somebody leaving, or of another's job.
static func memory_from(event: Dictionary, rec: Dictionary, names: Dictionary) -> Dictionary:
	var me := _int(rec.get("id"), -1)
	var who := _int(event.get("adv_id"), -2)
	var kind := str(event.get("kind", ""))
	var day := _int(event.get("day"), 0)
	var job := str(event.get("job", "")) if event.get("job") is String else ""
	var where := str(event.get("place", "")) if event.get("place") is String else ""
	var with_ids := _ints(event.get("with", []))
	var others := []
	for i in with_ids:
		if i != me and names.has(i):
			others.append(str(names[i]))
	var hurt := HALL.status_of(rec) == WOUNDED
	if kind == "died":
		if who == me:
			return {}
		return _memory(day, "lost", job, where, others if with_ids.has(me) else [], str(event.get("name", "")))
	if who != me:
		return {}
	if kind == "hired":
		return _memory(day, "hired", "", "", [], "")
	if kind == "well":
		return _memory(day, "hurt" if hurt else "well", job, where, others, "")
	if kind == "failed":
		return _memory(day, "hurt" if hurt else "failed", job, where, others, "")
	if kind == "listened":
		return _memory(day, "listened", job, where, others, "")
	return {}


## A memory with no job, place or name in it (a recovery).
static func memory_plain(day: int, kind: String) -> Dictionary:
	return _memory(day, kind, "", "", [], "")


static func _memory(day: int, kind: String, job: String, where: String, together: Array, about: String) -> Dictionary:
	return {"day": day, "kind": kind, "job": job, "place": where, "with": together, "about": about}


## `list` with `m` added: twenty at most, the oldest dropped, but never a death while anything else can go.
static func remember(list: Array, m) -> Array:
	var out: Array = list.duplicate(true)
	if not (m is Dictionary) or (m as Dictionary).is_empty():
		return out
	out.append(m)
	while out.size() > MEMORIES_KEPT:
		var at := 0
		for i in out.size():
			if not (out[i] is Dictionary) or str((out[i] as Dictionary).get("kind", "")) != "lost":
				at = i
				break
		out.remove_at(at)
	return out


# --- the empty seat ------------------------------------------------------------------------------------------------

## The day the dead one's seat is free again: the day of the news and empty_days - 1 after it stay empty.
static func empty_until(day: int, cfg: Dictionary) -> int:
	return day + int((cfg.get("someone_died", DEFAULTS["someone_died"]) as Dictionary).get("empty_days", 3))


## The entries of `empty` ([{seat, until}]) still empty on `day`.
static func still_empty(empty, day: int) -> Array:
	return clean_empty(empty).filter(func(e): return day < int(e.until))


## The seats still empty on `day`, by name.
static func empty_now(empty, day: int) -> Array:
	return still_empty(empty, day).map(func(e): return str(e.seat))


# --- a save's values back ------------------------------------------------------------------------------------------

## Story 28.5: the evening exchanges overheard, as a save gives them back: [{id, a, b, day}], the ids and day whole
## numbers again; junk dropped. An exchange the file no longer has is kept (it just never plays). Not a list: none.
static func clean_overheard(v) -> Array:
	var out := []
	if not (v is Array):
		return out
	for e in v:
		if e is Dictionary and (e as Dictionary).get("id") is String and str(e.id) != "" and _whole(e.get("a")) and _whole(e.get("b")) and _whole(e.get("day")):
			out.append({"id": str(e.id), "a": int(e.a), "b": int(e.b), "day": int(e.day)})
	return out


## A concern as a save gives it back: its days whole numbers again, a missing chair no chair; junk: nothing much ({}).
## Story 28.3: `talked` (true: the player talked it over) and `eased` (the day a talk eased it) are kept when they are
## that; else left out.
static func clean_concern(v) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var d: Dictionary = v
	if not (d.get("kind") is String) or not (str(d.get("kind")) in CONCERNS):
		return {}
	for k in ["about", "since", "until"]:
		if not _whole(d.get(k)):
			return {}
	var seat = d.get("seat", "")
	var out := {"kind": str(d["kind"]), "about": int(d["about"]), "since": int(d["since"]), "until": int(d["until"]), "seat": str(seat) if seat is String else ""}
	var t = d.get("talked")
	if t is bool and t:
		out.merge({"talked": true})
	var e = d.get("eased")
	if _whole(e) and int(e) > 0:
		out.merge({"eased": int(e)})
	return out


## Story 28.3 (AC 8): whether `c` (a clean concern) was eased by a talk before `day`: from that next morning they sit in
## their own seat at every hour, and the chair it borrowed is free.
static func eased_before(c: Dictionary, day: int) -> bool:
	return day >= 0 and _whole(c.get("eased")) and int(c.get("eased")) > 0 and day > int(c.get("eased"))


## What was on their mind and is over ([{kind, about}]); junk dropped.
static func clean_before(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for e in v:
		if e is Dictionary and (e as Dictionary).get("kind") is String and str((e as Dictionary).get("kind")) in CONCERNS and _whole((e as Dictionary).get("about")):
			out.append({"kind": str(e.kind), "about": int(e.about)})
	return out.slice(maxi(0, out.size() - PAST_KEPT))


## `before` with `concern` added as over: each once, the last six.
static func past(before, concern) -> Array:
	var out := clean_before(before)
	var c := clean_concern(concern)
	if c.is_empty():
		return out
	for e in out:
		if str(e.kind) == str(c["kind"]) and int(e.about) == int(c["about"]):
			return out
	out.append({"kind": str(c["kind"]), "about": int(c["about"])})
	return out.slice(maxi(0, out.size() - PAST_KEPT))


## Memories as a save gives them back; junk dropped; twenty at most.
static func clean_memories(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for m in v:
		if not (m is Dictionary) or not ((m as Dictionary).get("kind") is String) or not (str((m as Dictionary).get("kind")) in MEMORY_KINDS) \
				or not _whole((m as Dictionary).get("day")):
			continue
		var d: Dictionary = m
		out = remember(out, _memory(int(d["day"]), str(d["kind"]), _word(d.get("job")), _word(d.get("place")), _strings(d.get("with", [])), _word(d.get("about"))))
	return out


## Events as a save gives them back: ids and days whole numbers again; junk dropped; the last forty.
static func clean_events(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for e in v:
		if not (e is Dictionary):
			continue
		var d: Dictionary = e
		if not (d.get("kind") is String) or not (str(d.get("kind")) in EVENT_KINDS) or not _whole(d.get("id")) or not _whole(d.get("day")) \
				or not _whole(d.get("adv_id")):
			continue
		var ev := {"id": int(d["id"]), "day": int(d["day"]), "kind": str(d["kind"]), "adv_id": int(d["adv_id"]), "name": _word(d.get("name")),
			"class": _word(d.get("class")), "with": _ints(d.get("with", [])), "job": _word(d.get("job")), "place": _word(d.get("place")),
			"seat": _word(d.get("seat"))}
		if _is_xz(d.get("seat_at")):
			ev["seat_at"] = _floats(d["seat_at"])
		if _whole(d.get("hire_day")):
			ev["hire_day"] = int(d["hire_day"])
		out.append(ev)
	return out.slice(maxi(0, out.size() - EVENTS_KEPT))


## The empty seats as a save gives them back ([{seat, until}]); junk dropped.
static func clean_empty(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for e in v:
		if e is Dictionary and (e as Dictionary).get("seat") is String and str((e as Dictionary).get("seat")) != "" and _whole((e as Dictionary).get("until")):
			out.append({"seat": str(e.seat), "until": int(e.until)})
	return out


## The dead ones' quirks as a save gives them back: names, each once.
static func clean_spent(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for q in v:
		if q is String and str(q) != "" and not out.has(str(q)):
			out.append(str(q))
	return out


# --- small helpers -------------------------------------------------------------------------------------------------

static func _is_number(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## A whole number (a save's 4.0 counts).
static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(v) == floorf(float(v)))


static func _int(v, fallback: int) -> int:
	return int(v) if _whole(v) else fallback


static func _ints(v) -> Array:
	var out := []
	if v is Array:
		for n in v:
			if _whole(n):
				out.append(int(n))
	return out


static func _floats(v) -> Array:
	var out := []
	if v is Array:
		for n in v:
			out.append(float(n))
	return out


static func _strings(v) -> Array:
	var out := []
	if v is Array:
		for s in v:
			if s is String:
				out.append(str(s))
	return out


static func _word(v) -> String:
	return str(v) if v is String else ""


## A spot on the floor: [x, z], two finite numbers.
static func _is_xz(v) -> bool:
	return v is Array and (v as Array).size() == 2 and _is_number(v[0]) and _is_number(v[1])


static func _dist(a: Array, b: Array) -> float:
	return Vector2(float(a[0]), float(a[1])).distance_to(Vector2(float(b[0]), float(b[1])))
