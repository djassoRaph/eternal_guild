# hall_presence_rules.gd — the rules of the hired in the hall (Story 28.1), pure and static so the suite feeds them
# fixtures: who is in the hall, whose seat is whose, which cloth tint, who has a drink this evening and whether it is
# full or empty. It knows the roster's records (Dictionaries) and the status enum, and nothing else of the game; the
# patrons' spawner is loaded by path only when a seat is picked (its pick_seat keeps the elbow room). The hall's
# coordinator (hall_presence.gd) asks; the data is data/characters/hall_presence.json. Loaded by path.
extends RefCounted

const SPAWNER := "res://scripts/npcs/PatronSpawner.gd"
const TINTS := 8
## In the hall: ready, resting or wounded (PT-2: at every hour). Out on a contract or dead: not there.
const IN_HALL := [AdventurerStatus.Status.READY, AdventurerStatus.Status.RESTING, AdventurerStatus.Status.WOUNDED]
## The day clock's minute dusk starts at, when the clock's own table can't say.
const DUSK_MINUTES := 1020.0
## hall_presence.json's built-in copy: every key the file may hold, with the value used when it (or the key) is missing.
const DEFAULTS := {
	"seats_by_trait": {
		"brave": ["Stool08", "Stool09", "Stool10", "Stool07"],
		"greedy": ["Stool"],
		"experienced": ["FiresideArmchair", "FiresideBenchNorth"],
		"lucky": ["StageTable3", "StageTable4", "StageTable2"],
		"reckless": ["StageTable5", "StageTable6"],
	},
	"mark": {"colour": [0.80, 0.10, 0.10], "trim": [0.93, 0.85, 0.62], "bone": "chest", "offset": [0.0, 0.0, 0.0]},
	"tints": [[0.72, 0.92, 1.25], [0.68, 1.20, 0.68], [1.05, 0.70, 1.25], [0.65, 1.15, 1.15],
		[1.30, 1.15, 0.55], [0.60, 0.60, 0.65], [1.30, 0.85, 1.00], [1.25, 0.80, 0.50]],
	"drink_from_phase": "dusk",
	"empty_from_hour": 20.0,
	"empty_spread_minutes": 90.0,
	"leave_gap_seconds": 0.6,
	"walk_in_timeout_seconds": 30.0,
	"leave_timeout_seconds": 12.0,
}


## The data as the hall uses it: the built-in copy with every good value of `raw` on top. A value that doesn't fit keeps
## the built-in one and adds one line to `warn`; a key the copy doesn't know is dropped; a trait's name is read without
## case, and a trait the copy doesn't have may bring its own list. `raw` not an object: the copy, one line.
static func checked(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	if not (raw is Dictionary):
		warn.append("[Hall] fallback: hall_presence.json is not an object; the built-in copy")
		return out
	var d: Dictionary = raw
	if d.has("seats_by_trait"):
		var lists = d["seats_by_trait"]
		if lists is Dictionary:
			for k in lists:
				var key := str(k).strip_edges().to_lower()
				if key == "" or key.begins_with("_"):
					continue
				if _is_words(lists[k]):
					out["seats_by_trait"][key] = (lists[k] as Array).duplicate()
				else:
					warn.append("[Hall] fallback: seats_by_trait.%s %s is not a list of seat names; %s" % [key, lists[k],
						out["seats_by_trait"].get(key, "any free seat")])
		else:
			warn.append("[Hall] fallback: seats_by_trait %s is not an object; the built-in lists" % [lists])
	if d.has("mark"):
		var m = d["mark"]
		if m is Dictionary:
			for k in ["colour", "trim", "offset"]:
				if not m.has(k):
					continue
				if _is_numbers(m[k], 3, -INF if k == "offset" else 0.0):
					out["mark"][k] = _floats(m[k])
				else:
					warn.append("[Hall] fallback: mark.%s %s is not three numbers; %s" % [k, m[k], out["mark"][k]])
			if m.has("bone"):
				if m["bone"] is String and str(m["bone"]) != "":
					out["mark"]["bone"] = str(m["bone"])
				else:
					warn.append("[Hall] fallback: mark.bone %s is not a bone's name; %s" % [m["bone"], out["mark"]["bone"]])
		else:
			warn.append("[Hall] fallback: mark %s is not an object; the built-in mark" % [m])
	if d.has("tints"):
		var t = d["tints"]
		if t is Array and (t as Array).size() == TINTS and (t as Array).all(func(c): return _is_numbers(c, 3, 0.0)):
			out["tints"] = (t as Array).map(func(c): return _floats(c))
		else:
			warn.append("[Hall] fallback: tints must be %d colours of three numbers; the built-in tints" % TINTS)
	if d.has("drink_from_phase"):
		if d["drink_from_phase"] is String and str(d["drink_from_phase"]) != "":
			out["drink_from_phase"] = str(d["drink_from_phase"])
		else:
			warn.append("[Hall] fallback: drink_from_phase %s is not a phase's name; %s" % [d["drink_from_phase"], out["drink_from_phase"]])
	# [key, the least it may be, whether that least is allowed]
	for row in [["empty_from_hour", 0.0, true], ["empty_spread_minutes", 1.0, true], ["leave_gap_seconds", 0.0, true],
			["walk_in_timeout_seconds", 0.0, false], ["leave_timeout_seconds", 0.0, false]]:
		var key: String = row[0]
		if not d.has(key):
			continue
		var v = d[key]
		if _is_number(v) and (float(v) > float(row[1]) or (row[2] and float(v) == float(row[1]))):
			out[key] = float(v)
		else:
			warn.append("[Hall] fallback: %s %s doesn't fit; %s" % [key, v, out[key]])
	return out


static func _is_number(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## An Array of `count` finite numbers, each at least `least`.
static func _is_numbers(v, count: int, least: float) -> bool:
	if not (v is Array) or (v as Array).size() != count:
		return false
	for n in v:
		if not _is_number(n) or float(n) < least:
			return false
	return true


static func _floats(v: Array) -> Array:
	var out := []
	for n in v:
		out.append(float(n))
	return out


## A list with at least one entry, every entry a word.
static func _is_words(v) -> bool:
	if not (v is Array) or (v as Array).is_empty():
		return false
	for w in v:
		if not (w is String) or str(w) == "":
			return false
	return true


## A record's status as the enum (a save may hold a label or a float; none, or junk: ready).
static func status_of(rec: Dictionary) -> int:
	var s = rec.get("status", AdventurerStatus.Status.READY)
	if s is String:
		return AdventurerStatus.from_save(s)
	return int(s) if (s is int or s is float) else AdventurerStatus.Status.READY


static func living(rec: Dictionary) -> bool:
	return status_of(rec) != AdventurerStatus.Status.DEAD


## The records that are in the hall, in the roster's own order (the hire order).
static func present(roster: Array) -> Array:
	var out := []
	for r in roster:
		if r is Dictionary and status_of(r) in IN_HALL:
			out.append(r)
	return out


## A seat's name, as a record keeps it: <parent>/<node> (StageTable7Chair2/SeatPoint). All of a hall's differ.
static func seat_name(marker: Node) -> String:
	if marker == null:
		return ""
	var par := marker.get_parent()
	return "%s/%s" % [par.name, marker.name] if par != null else str(marker.name)


## The index in `seats` (the spawner's list) of the seat named `id`; -1 when the hall has none by that name.
static func seat_index(seats: Array, id: String) -> int:
	if id == "":
		return -1
	for i in seats.size():
		if seats[i] is Dictionary and str((seats[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


## A seat for somebody of `trait_key`: one of the free seats whose name begins with a word of the trait's list (`lists`:
## the data's seats_by_trait); none of those free, or a trait with no list: any free seat that has a name. `taken` are
## indices into `seats` (a patron's, another hired person's). Picked as the patrons pick theirs: with elbow room from
## every taken seat when there is some. Returns the seat's name, or "" when the hall is full. A table spot with no
## marker has no name, so it is never anybody's own.
static func choose_seat(trait_key: String, seats: Array, taken: Array, lists: Dictionary, roll: float) -> String:
	var words = lists.get(trait_key.strip_edges().to_lower(), [])
	var named := []
	var own := []
	for i in seats.size():
		var id := str((seats[i] as Dictionary).get("id", "")) if seats[i] is Dictionary else ""
		if id == "":
			continue
		named.append(i)
		if words is Array and (words as Array).any(func(w): return id.begins_with(str(w))):
			own.append(i)
	for pool in [own, named]:
		var at := _pick(seats, pool, taken, roll)
		if at >= 0:
			return str(seats[at]["id"])
	return ""


## One of `pool`'s seats that isn't taken, through the spawner's pick_seat on a list of just those and the taken ones
## (so only `pool` can be picked, and only real sitters crowd a seat). -1 when none is free.
static func _pick(seats: Array, pool: Array, taken: Array, roll: float) -> int:
	var sub := []
	var from := []
	for i in pool:
		if not i in taken:
			from.append(i)
			sub.append(seats[i])
	if sub.is_empty():
		return -1
	var occupied := []
	for j in taken:
		if (j is int or j is float) and int(j) >= 0 and int(j) < seats.size():
			occupied.append(sub.size())
			sub.append(seats[int(j)])
	var k: int = load(SPAWNER).pick_seat(sub, occupied, roll)
	return from[k] if k >= 0 and k < from.size() else -1


## The seats that are somebody's: every living record's, also of those who are out (kept for good, PT-4), each followed
## by the chair they borrowed for what is on their mind (Story 28.2); then `extra` (the seats kept empty for the dead).
## Each once, in that order.
static func reserved(roster: Array, extra: Array = []) -> Array:
	var out := []
	for r in roster:
		if not (r is Dictionary) or not living(r):
			continue
		var c = (r as Dictionary).get("concern")
		for s in [(r as Dictionary).get("seat"), (c as Dictionary).get("seat") if c is Dictionary else ""]:
			if s is String and str(s) != "" and not out.has(str(s)):
				out.append(str(s))
	for s in extra:
		if s is String and str(s) != "" and not out.has(str(s)):
			out.append(str(s))
	return out


## Whether the record holds a tint's number (0 to 7; a save's float counts).
static func valid_tint(rec: Dictionary) -> bool:
	var t = rec.get("hall_tint")
	return _is_number(t) and float(t) == floorf(float(t)) and int(t) >= 0 and int(t) < TINTS


## The tint for a new person of class `cls`: the lowest number no living record of that class has; all eight taken: the
## least used, the lowest first.
static func choose_tint(cls: String, roster: Array) -> int:
	var used := []
	used.resize(TINTS)
	used.fill(0)
	var key := cls.strip_edges().to_lower()
	for r in roster:
		if r is Dictionary and living(r) and valid_tint(r) and str(r.get("class", "")).strip_edges().to_lower() == key:
			used[int(r["hall_tint"])] += 1
	var best := 0
	for i in TINTS:
		if used[i] < used[best]:
			best = i
	return best


## What a record drinks: its preference's id ("beer" when it has none); "" for somebody who doesn't drink.
static func drink_of(rec: Dictionary) -> String:
	var d := str(rec.get("drink_preference", "beer")).strip_edges().to_lower()
	if d == "":
		d = "beer"
	return "" if d == "none" else d


## The ids that have a drink this evening (PT-7, PT-8): the first drinkers of `present_recs` (the hire order), as many as
## `pints`; nobody at 0; nobody while a shortage runs (`shortage_days` above 0) that the pints don't end for the whole
## roster (`roster_size`).
static func drinks_out(present_recs: Array, pints: int, shortage_days: int, roster_size: int) -> Array:
	if pints <= 0 or (shortage_days > 0 and pints < roster_size):
		return []
	var out := []
	for r in present_recs:
		if out.size() >= pints:
			break
		if r is Dictionary and drink_of(r) != "":
			out.append(int(r.get("id", 0)))
	return out


## The day clock's minute from which `id`'s vessel is the empty one: empty_from_hour plus 0 to spread - 1, by id.
static func empty_minute(id: int, cfg: Dictionary) -> float:
	var spread := maxi(1, int(float(cfg.get("empty_spread_minutes", DEFAULTS["empty_spread_minutes"]))))
	return float(cfg.get("empty_from_hour", DEFAULTS["empty_from_hour"])) * 60.0 + float(posmod(id * 37 + 11, spread))


## What is in `id`'s hand at `minutes`: "" before the drinks come out (cfg.drink_from_minutes, dusk's), then "full",
## then "empty" from their own minute until bed. Only the clock and the id decide, so a rebuilt hall shows the same.
static func drink_state(minutes: float, id: int, cfg: Dictionary) -> String:
	if minutes < float(cfg.get("drink_from_minutes", DUSK_MINUTES)):
		return ""
	return "empty" if minutes >= empty_minute(id, cfg) else "full"


## The minute `phase` starts at in the day clock's config ({phases: [[minutes, name], ...]}); not there: `fallback`.
static func phase_start(phase: String, clock_cfg: Dictionary, fallback: float) -> float:
	var ph = clock_cfg.get("phases", [])
	if ph is Array:
		for e in ph:
			if e is Array and (e as Array).size() >= 2 and str(e[1]) == phase and _is_number(e[0]):
				return float(e[0])
	return fallback


## A drink's vessel: its row of `rows` (the config's drink_vessels: {full, empty}, two files `exists` says are there);
## no row, a broken one or a file that isn't there: `tankard`, with one line in `warn`.
static func vessel_row(drink: String, rows, tankard: Dictionary, exists: Callable, warn: Array) -> Dictionary:
	var row = (rows as Dictionary).get(drink) if rows is Dictionary else null
	if row is Dictionary:
		var full = row.get("full")
		var empty = row.get("empty")
		if full is String and empty is String and exists.call(full) and exists.call(empty):
			return {"full": full, "empty": empty}
		warn.append("[Hall] fallback: drink_vessels.%s names a vessel that isn't there (%s, %s); the tankard" % [drink, full, empty])
	elif row == null:
		warn.append("[Hall] fallback: no drink_vessels row for %s; the tankard" % drink)
	else:
		warn.append("[Hall] fallback: drink_vessels.%s %s is not an object; the tankard" % [drink, row])
	return tankard
