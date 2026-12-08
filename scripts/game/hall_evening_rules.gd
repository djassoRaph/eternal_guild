# hall_evening_rules.gd — they have an evening (Story 28.5; plan: documentation/design/13_ADVENTURERS_IN_THE_HALL.md
# §10 step 4, its overheard talk only). Pure and static, so the suite feeds it fixtures: the lines file checked, who is
# seated, the pairs, what a pair talks about and who speaks first, which exchange, the names filled in, the evening's
# gates, the hearing, the order among pairs. It knows the roster's records and HallMinds' events (Dictionaries) and
# nothing else of the game; a card's suit and a concern are read through hall_minds_rules.gd. The director is
# hall_evening.gd (hall_presence's child); the lines are data/characters/hall_evening.json. Loaded by path.
extends RefCounted

const MINDS := preload("res://scripts/game/hall_minds_rules.gd")
## What a pair talks about, in the order tried: the first that fits (AC 3).
const WHENS := ["someone_died", "good_day", "new_here", "nothing_much"]
const SUITS := ["wands", "cups", "swords", "pentacles"]
## A line is at most this long with a ten-letter name in each brace (the bubble wraps at 24 characters: three rows).
const MAX_CHARS := 60
const NAME_STAND_IN := "XXXXXXXXXX"
const BRACES := ["{a}", "{b}", "{about}"]
## The day clock's minute dusk starts at, when the clock's own table can't say.
const DUSK_MINUTES := 1020.0
## hall_evening.json's numbers when the file (or a key) is missing or broken.
const DEFAULTS := {
	"from_phase": "dusk",
	"until_minutes": 1440.0,
	"pair_metres": 2.0,
	"hear_metres": 6.0,
	"floor_metres": 1.5,
	"per_evening": 3,
	"gap_seconds": 20.0,
	"line_seconds": 3.5,
	"beat_seconds": 0.4,
	"bubble_gap": 0.30,
}
# [key, the least it may be, whether that least is allowed]
const NUMBERS := [["until_minutes", 0.0, false], ["pair_metres", 0.0, false], ["hear_metres", 0.0, false], ["floor_metres", 0.0, true],
	["gap_seconds", 0.0, true], ["line_seconds", 0.0, false], ["beat_seconds", 0.0, true], ["bubble_gap", 0.0, true]]


## The data as the evening uses it: the built-in numbers with every good value of `raw` on top (a bad one keeps the
## built-in number, one line in `warn`; a missing one is the built-in number), and the good exchanges in the file's
## order (each bad one dropped with one line). `raw` not an object, or no list of exchanges: nobody talks (one line).
## `from_minutes` is dusk's minute here; the director puts the day clock's own in its place.
static func checked(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	out["exchanges"] = []
	out["from_minutes"] = DUSK_MINUTES
	if not (raw is Dictionary):
		warn.append("[Hall] fallback: hall_evening.json is missing or not an object; the built-in numbers and no exchanges (nobody talks)")
		return out
	var d: Dictionary = raw
	if d.has("from_phase"):
		if d["from_phase"] is String and str(d["from_phase"]) != "":
			out["from_phase"] = str(d["from_phase"])
		else:
			warn.append("[Hall] fallback: hall_evening.json from_phase %s is not a phase's name; %s" % [d["from_phase"], out["from_phase"]])
	for row in NUMBERS:
		var key: String = row[0]
		if not d.has(key):
			continue
		var v = d[key]
		if _is_number(v) and (float(v) > float(row[1]) or (row[2] and float(v) == float(row[1]))):
			out[key] = float(v)
		else:
			warn.append("[Hall] fallback: hall_evening.json %s %s doesn't fit; %s" % [key, v, out[key]])
	if d.has("per_evening"):
		var n = d["per_evening"]
		if _whole(n) and int(n) >= 0:
			out["per_evening"] = int(n)
		else:
			warn.append("[Hall] fallback: hall_evening.json per_evening %s is not a whole number; %d" % [n, out["per_evening"]])
	var list = d.get("exchanges")
	if not (list is Array):
		warn.append("[Hall] fallback: hall_evening.json exchanges %s is not a list; no exchanges (nobody talks)" % [list])
		return out
	var seen := {}
	for e in list:
		var fault := _fault(e, seen)
		if fault != "":
			warn.append("[Hall] fallback: hall_evening.json exchange %s dropped: %s" % [e.get("id", "?") if e is Dictionary else e, fault])
			continue
		var lines := []
		for l in e["lines"]:
			lines.append({"by": str(l["by"]), "text": str(l["text"])})
		out["exchanges"].append({"id": str(e["id"]), "when": str(e["when"]), "suit": str(e["suit"]), "lines": lines})
		seen[str(e["id"])] = true
	return out


## Why exchange `e` can't be played ("" when it can): no id or one already kept, an unknown when or suit, not 2 or 3
## lines, a line by the wrong one (a first, then turn about), an empty line, a stray or open brace, {about} outside
## someone_died, a line too long.
static func _fault(e, seen: Dictionary) -> String:
	if not (e is Dictionary):
		return "not an object"
	var id = e.get("id")
	if not (id is String) or str(id) == "":
		return "no id"
	if seen.has(str(id)):
		return "its id is already an exchange's"
	if not (str(e.get("when", "")) in WHENS) or not (e.get("when") is String):
		return "unknown when '%s'" % [e.get("when")]
	if not (str(e.get("suit", "")) in SUITS) or not (e.get("suit") is String):
		return "unknown suit '%s'" % [e.get("suit")]
	var lines = e.get("lines")
	if not (lines is Array) or (lines as Array).size() < 2 or (lines as Array).size() > 3:
		return "2 or 3 lines"
	for i in (lines as Array).size():
		var l = lines[i]
		if not (l is Dictionary) or not ((l as Dictionary).get("by") is String) or not ((l as Dictionary).get("text") is String):
			return "line %d is not {by, text}" % (i + 1)
		var want := "a" if i % 2 == 0 else "b"
		if str(l["by"]) != want:
			return "line %d is by '%s', not %s (a first, then turn about)" % [i + 1, l["by"], want]
		var text := str(l["text"])
		if text.strip_edges() == "":
			return "line %d is empty" % (i + 1)
		var bare := text
		for b in BRACES:
			bare = bare.replace(b, "")
		if bare.contains("{") or bare.contains("}"):
			return "line %d has a stray brace" % (i + 1)
		if text.contains("{about}") and str(e["when"]) != "someone_died":
			return "line %d has {about} outside someone_died" % (i + 1)
		if line_length(text) > MAX_CHARS:
			return "line %d is %d characters with ten-letter names (%d at most)" % [i + 1, line_length(text), MAX_CHARS]
	return ""


## A line's length with a ten-letter name in each brace.
static func line_length(text: String) -> int:
	var t := text
	for b in BRACES:
		t = t.replace(b, NAME_STAND_IN)
	return t.length()


## The seated among `rows` ([{id, mode, settled, at}], one a body): those whose mode is "seated" and who are settled
## (at their place, no move waiting): [{id, at}]. Standing, on the floor, walking, sitting down or about to get up: no.
static func seated(rows: Array) -> Array:
	var out := []
	for r in rows:
		if r is Dictionary and str(r.get("mode", "")) == "seated" and r.get("settled") == true and r.get("at") is Vector3 and _whole(r.get("id")):
			out.append({"id": int(r["id"]), "at": r["at"]})
	return out


## Every two of `seated` ([{id, at}]) no more than `metres` apart, flat: [[lower id, higher id], ...], by the lower id,
## then the higher.
static func pairs(seated_list: Array, metres: float) -> Array:
	var out := []
	for i in seated_list.size():
		for j in range(i + 1, seated_list.size()):
			var p: Vector3 = seated_list[i]["at"]
			var q: Vector3 = seated_list[j]["at"]
			if Vector2(p.x - q.x, p.z - q.z).length() <= metres:
				var x := int(seated_list[i]["id"])
				var y := int(seated_list[j]["id"])
				out.append([mini(x, y), maxi(x, y)])
	out.sort_custom(func(m, n): return m[0] < n[0] or (m[0] == n[0] and m[1] < n[1]))
	return out


## What two records talk about (AC 3): {when, a, b, about}: the first situation that fits, and in it the one hired
## first (the lower id) tried as the first speaker `a`, then the other; `about` is the dead one's name (someone_died
## only, else ""). The same whichever order they come in. {} when either isn't a record with an id.
static func situation(x, y, events: Array) -> Dictionary:
	if not (x is Dictionary) or not (y is Dictionary) or not _whole(x.get("id")) or not _whole(y.get("id")) or int(x["id"]) == int(y["id"]):
		return {}
	var first: Dictionary = x if int(x["id"]) < int(y["id"]) else y
	var second: Dictionary = y if int(x["id"]) < int(y["id"]) else x
	for when in WHENS:
		for t in [[first, second], [second, first]]:
			var about = _fits(when, t[0], t[1], events)
			if about is String:
				return {"when": when, "a": t[0], "b": t[1], "about": about}
	return {}


## Whether `when` fits with `a` speaking first to `b`: "" (or the dead one's name, someone_died) when it does, null
## when it doesn't.
static func _fits(when: String, a: Dictionary, b: Dictionary, events: Array):
	var ca := MINDS.clean_concern(a.get("concern"))
	var cb := MINDS.clean_concern(b.get("concern"))
	match when:
		"someone_died":
			if str(ca.get("kind", "")) != "someone_died":
				return null
			var e := _event(events, int(ca["about"]))
			if str(e.get("kind", "")) != "died" or not (e.get("name") is String) or str(e["name"]) == "":
				return null
			return str(e["name"])
		"good_day":
			if str(ca.get("kind", "")) != "good_day" or str(cb.get("kind", "")) != "good_day":
				return null
			var went = _event(events, int(ca["about"])).get("with", [])
			return "" if went is Array and _ints(went).has(int(b["id"])) else null
		"new_here":
			return "" if str(ca.get("kind", "")) == "new_here" and str(cb.get("kind", "")) != "new_here" else null
	return ""


## The exchange for situation `sit` (situation's): the first in `exchanges` of its `when` and of `a`'s suit (a Major by
## its element in `majors`, no card Swords) not in `overheard`; {} when they are all heard: that pair says nothing.
static func exchange_for(sit: Dictionary, exchanges: Array, overheard: Array, majors: Dictionary) -> Dictionary:
	var a = sit.get("a")
	if not (a is Dictionary):
		return {}
	return pick(exchanges, str(sit.get("when", "")), MINDS.suit_of((a as Dictionary).get("tarot_card"), majors), overheard)


## The first exchange of `when` and `suit` whose id isn't in `overheard` ([{id, ...}]); {} when there is none.
static func pick(exchanges: Array, when: String, suit: String, overheard: Array) -> Dictionary:
	var heard := {}
	for o in overheard:
		if o is Dictionary and (o as Dictionary).get("id") is String:
			heard[str(o["id"])] = true
	for e in exchanges:
		if e is Dictionary and str(e.get("when", "")) == when and str(e.get("suit", "")) == suit and not heard.has(str(e.get("id", ""))):
			return e
	return {}


## A line with their names in: {a}, {b} and {about}.
static func fill(text: String, a_name: String, b_name: String, about: String) -> String:
	return text.replace("{about}", about).replace("{a}", a_name).replace("{b}", b_name)


## Whether an exchange may start now (AC 2), the evening's own gates: the clock runs (`state.running`), none is
## playing, fewer than per_evening were heard this evening, the gap since the last is over, and `minute` is from
## from_minutes to until_minutes.
static func may_start(state: Dictionary, cfg: Dictionary, minute: float) -> bool:
	return bool(state.get("running", false)) and not bool(state.get("playing", false)) \
		and int(state.get("count", 0)) < int(cfg.get("per_evening", DEFAULTS["per_evening"])) and float(state.get("gap_left", 0.0)) <= 0.0 \
		and minute >= float(cfg.get("from_minutes", DUSK_MINUTES)) and minute < float(cfg.get("until_minutes", DEFAULTS["until_minutes"]))


## Whether `x` and `y` may still talk this evening: neither has been in an exchange yet (`state.people`), and their
## pair wasn't found spent (`state.spent_pairs`).
static func pair_free(state: Dictionary, x: int, y: int) -> bool:
	var people = state.get("people", {})
	var spent = state.get("spent_pairs", {})
	return not (people is Dictionary and ((people as Dictionary).has(x) or (people as Dictionary).has(y))) \
		and not (spent is Dictionary and (spent as Dictionary).has(pair_key(x, y)))


static func pair_key(x: int, y: int) -> String:
	return "%d:%d" % [mini(x, y), maxi(x, y)]


## Whether the player at `player_at` hears a pair whose midpoint is `mid`: hear_metres at most, flat; floor_metres
## at most above or below; and, when the hall's floor is known (`inside_box`, an AABB), standing inside it. No player
## (not a Vector3): no.
static func within_hearing(player_at, mid: Vector3, cfg: Dictionary, inside_box = null) -> bool:
	if not (player_at is Vector3):
		return false
	var p: Vector3 = player_at
	if Vector2(p.x - mid.x, p.z - mid.z).length() > float(cfg.get("hear_metres", DEFAULTS["hear_metres"])):
		return false
	if absf(p.y - mid.y) > float(cfg.get("floor_metres", DEFAULTS["floor_metres"])):
		return false
	if inside_box is AABB:
		var b: AABB = inside_box
		return p.x >= b.position.x and p.x <= b.end.x and p.z >= b.position.z and p.z <= b.end.z
	return true


## Several pairs ([{when, dist, x, y, ...}]): the one whose situation comes first, then the nearest to the player
## (`dist`), then the lower ids. A sorted copy.
static func choose(cands: Array) -> Array:
	var before := func(p: Dictionary, q: Dictionary) -> bool:
		var wp := WHENS.find(str(p.get("when", "")))
		var wq := WHENS.find(str(q.get("when", "")))
		if wp != wq:
			return wp < wq
		if not is_equal_approx(float(p.get("dist", 0.0)), float(q.get("dist", 0.0))):
			return float(p.get("dist", 0.0)) < float(q.get("dist", 0.0))
		if int(p.get("x", 0)) != int(q.get("x", 0)):
			return int(p.get("x", 0)) < int(q.get("x", 0))
		return int(p.get("y", 0)) < int(q.get("y", 0))
	var out := cands.duplicate()
	out.sort_custom(before)
	return out


# --- small helpers -------------------------------------------------------------------------------------------------

static func _event(events: Array, id: int) -> Dictionary:
	for e in events:
		if e is Dictionary and _whole((e as Dictionary).get("id")) and int(e["id"]) == id:
			return e
	return {}


static func _is_number(v) -> bool:
	return (v is float or v is int) and is_finite(float(v))


static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(v) == floorf(float(v)))


static func _ints(v) -> Array:
	var out := []
	if v is Array:
		for n in v:
			if _whole(n):
				out.append(int(n))
	return out
