# town_chats_rules.gd — the town talks (2026-12-25): which two villagers stand together today, and what they say. Pure and
# static, so the suite feeds it fixtures: the lines file checked, whether a chat fits the day, the day's chats, the saved
# state read back. It names no autoload and rolls no dice. The director is scripts/world/town_chats.gd; the lines are
# data/dialogue/town_chats.json; the state (GameManager.town_chats) is {chat id: the day it was heard}. Loaded by path.
extends RefCounted

## What a chat is about, the news first: the order they are given out in.
const WHENS := ["died", "home", "tax", "any"]
## A line is at most this long with a ten-letter name in {about}.
const MAX_CHARS := 80
const NAME_STAND_IN := "XXXXXXXXXX"
const ABOUT := "{about}"
const LINES := Vector2i(2, 4)
## How the cabbage man's barrow can stand (2026-12-25; the nodes under Village/Cabbages): full on an ordinary day; a chat's
## "barrow" on its day; the last of them for good, from the day after the chat before it.
const BARROW_FULL := "heap"
const BARROW_LAST := "turnips"
const BARROWS := ["tipped", "arrows", "flat", "one", BARROW_LAST]
## The numbers when the file (or one of them) is missing or broken.
const DEFAULTS := {"per_day": 2, "hear_metres": 7.5, "line_seconds": 3.0, "beat_seconds": 0.5}


## town_chats.json `raw`, cleaned: {per_day, hear_metres, line_seconds, beat_seconds, places {host: Vector2}, ways {guest:
## {host: [Vector2]}}, chats [{id, when, after, barrow, host, guest, lines [{by, text}]}]}. A bad number is the built-in one, a bad
## place, way or chat is dropped; one line in `warn` each. Not an object, or no list of chats: nobody talks.
static func checked(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	out.merge({"places": {}, "ways": {}, "chats": []})
	if not (raw is Dictionary):
		warn.append("[TownChats] fallback: town_chats.json is missing or not an object: nobody in town talks to anybody")
		return out
	for key in DEFAULTS:
		if not raw.has(key):
			continue
		var v = raw[key]
		var whole: bool = DEFAULTS[key] is int
		if _number(v) and float(v) >= 0.0 and (key == "beat_seconds" or key == "per_day" or float(v) > 0.0) and (not whole or float(v) == floorf(float(v))):
			out[key] = int(v) if whole else float(v)
		else:
			warn.append("[TownChats] fallback: %s %s doesn't fit: %s" % [key, v, DEFAULTS[key]])
	var places = raw.get("places")
	for host in (places if places is Dictionary else {}):
		if _point(places[host]):
			out.places[str(host)] = Vector2(float(places[host][0]), float(places[host][1]))
		else:
			warn.append("[TownChats] fallback: the place beside %s, %s, is not [x, z]: nobody meets there" % [host, places[host]])
	var ways = raw.get("ways")
	for guest in (ways if ways is Dictionary else {}):
		for host in (ways[guest] if ways[guest] is Dictionary else {}):
			var pts = ways[guest][host]
			if pts is Array and (pts as Array).all(func(p): return _point(p)):
				if not out.ways.has(str(guest)):
					out.ways[str(guest)] = {}
				out.ways[str(guest)][str(host)] = (pts as Array).map(func(p): return Vector2(float(p[0]), float(p[1])))
			else:
				warn.append("[TownChats] fallback: %s's way home from %s, %s, is not a list of [x, z]: straight home" % [guest, host, pts])
	var list = raw.get("chats")
	if not (list is Array):
		warn.append("[TownChats] fallback: chats %s is not a list: nobody in town talks to anybody" % [list])
		return out
	var ids := (list as Array).filter(func(c): return c is Dictionary).map(func(c): return str(c.get("id", "")))
	var seen := {}
	for c in list:
		var why := _fault(c, seen, ids, out.places)
		if why != "":
			warn.append("[TownChats] fallback: chat %s dropped: %s" % [c.get("id", "?") if c is Dictionary else c, why])
			continue
		seen[str(c.id)] = true
		out.chats.append({"id": str(c.id), "when": str(c.when), "after": str(c.get("after", "")), "barrow": str(c.get("barrow", "")), "host": str(c.host), "guest": str(c.guest),
			"lines": (c.lines as Array).map(func(l): return {"by": str(l.by), "text": str(l.text)})})
	return out


## Why chat `c` can't be used ("" when it can).
static func _fault(c, seen: Dictionary, ids: Array, places: Dictionary) -> String:
	if not (c is Dictionary):
		return "not an object"
	for key in ["id", "when", "host", "guest"]:
		if not (c.get(key) is String) or str(c[key]) == "":
			return "no %s" % key
	if seen.has(str(c.id)):
		return "its id is already a chat's"
	if not WHENS.has(str(c.when)):
		return "unknown when '%s'" % c.when
	if str(c.host) == str(c.guest):
		return "nobody talks to themselves"
	if not places.has(str(c.host)):
		return "no place beside %s" % c.host
	if c.has("after") and (not (c.after is String) or not ids.has(str(c.after)) or str(c.after) == str(c.id)):
		return "after '%s' is no other chat" % [c.after]
	if c.has("barrow") and not (c.barrow is String and BARROWS.has(c.barrow)):
		return "unknown barrow '%s'" % [c.barrow]
	var lines = c.get("lines")
	if not (lines is Array) or (lines as Array).size() < LINES.x or (lines as Array).size() > LINES.y:
		return "%d to %d lines" % [LINES.x, LINES.y]
	var speakers := {}
	for i in (lines as Array).size():
		var l = lines[i]
		if not (l is Dictionary) or not (l.get("by") is String) or not (l.get("text") is String) or str(l.text).strip_edges() == "":
			return "line %d is not {by, text}" % (i + 1)
		if not [str(c.host), str(c.guest)].has(str(l.by)):
			return "line %d is by '%s', neither of the two" % [i + 1, l.by]
		speakers[str(l.by)] = true
		var bare := str(l.text).replace(ABOUT, "")
		if bare.contains("{") or bare.contains("}"):
			return "line %d has a stray brace" % (i + 1)
		if bare != str(l.text) and str(c.when) != "died":
			return "line %d has {about}, and nobody died" % (i + 1)
		if line_length(str(l.text)) > MAX_CHARS:
			return "line %d is %d characters (%d at most)" % [i + 1, line_length(str(l.text)), MAX_CHARS]
	return "" if speakers.size() == 2 else "only one of them speaks"


## A line's length with a ten-letter name in it.
static func line_length(text: String) -> int:
	return text.replace(ABOUT, NAME_STAND_IN).length()


## The day, for the chats: {day, died (the newest dead's name, today's or yesterday's, "" for none), home (a job done well
## this morning), tax (due today or tomorrow, or overdue)}, from HallMinds' `events`, the due day and the grace days used.
static func facts(day: int, events: Array, tax_due_day: int, tax_grace_days: int) -> Dictionary:
	var out := {"day": day, "died": "", "home": false, "tax": tax_grace_days > 0 or (tax_due_day - day >= 0 and tax_due_day - day <= 1)}
	for e in events:
		if not (e is Dictionary) or not _number(e.get("day")):
			continue
		if str(e.get("kind", "")) == "died" and int(e.day) >= day - 1 and int(e.day) <= day and str(e.get("name", "")) != "":
			out.died = str(e.name)
		elif str(e.get("kind", "")) == "well" and int(e.day) == day:
			out.home = true
	return out


## Whether what chat `c` is about is true today. Nobody jokes about a homecoming with someone dead.
static func fits(c: Dictionary, f: Dictionary) -> bool:
	match str(c.when):
		"died":
			return str(f.get("died", "")) != ""
		"home":
			return bool(f.get("home", false)) and str(f.get("died", "")) == ""
		"tax":
			return bool(f.get("tax", false))
	return true


## Today's chats still to hear, at most per_day less those heard today: the news first (WHENS' order), then the file's
## order. None heard before this run; `after`'s heard on an earlier day; each piece of news once a day; nobody twice a day.
static func todays(cfg: Dictionary, heard: Dictionary, f: Dictionary) -> Array:
	var day := int(f.get("day", 1))
	var busy := {}
	var told := {}
	var left := int(cfg.get("per_day", DEFAULTS.per_day))
	for c in cfg.get("chats", []):
		if heard.has(c.id) and int(heard[c.id]) == day:
			left -= 1
			busy[c.host] = true
			busy[c.guest] = true
			told[c.when] = true
	var out := []
	for w in WHENS:
		for c in cfg.get("chats", []):
			if out.size() >= left:
				return out
			if str(c.when) != w or heard.has(c.id) or busy.has(c.host) or busy.has(c.guest) or (w != "any" and told.has(w)) or not fits(c, f):
				continue
			if str(c.after) != "" and (not heard.has(c.after) or int(heard[c.after]) >= day):
				continue
			out.append(c)
			busy[c.host] = true
			busy[c.guest] = true
			told[w] = true
	return out


## How the cabbage man's barrow stands on `day`: as one of `today`'s chats has it, or one heard today (back in town, it still
## lies there); turnips for good once the chat before them was heard on an earlier day; else full.
static func barrow(cfg: Dictionary, heard: Dictionary, today: Array, day: int) -> String:
	var out := BARROW_FULL
	for c in cfg.get("chats", []):
		if str(c.get("barrow", "")) == "":
			continue
		if today.has(c) or (heard.has(c.id) and int(heard[c.id]) == day):
			return str(c.barrow)
		if str(c.barrow) == BARROW_LAST and heard.has(c.after) and int(heard[c.after]) < day:
			out = BARROW_LAST
	return out


## A line as it is said.
static func fill(text: String, about: String) -> String:
	return text.replace(ABOUT, about)


## A save's {chat id: day} back: anything that isn't a name with a whole day from 1 is dropped (an older save: empty).
static func from_save(raw) -> Dictionary:
	var out := {}
	for k in (raw if raw is Dictionary else {}):
		if k is String and str(k) != "" and _number(raw[k]) and float(raw[k]) == floorf(float(raw[k])) and int(raw[k]) >= 1:
			out[str(k)] = int(raw[k])
	return out


static func _number(v) -> bool:
	return (v is int or v is float) and is_finite(float(v))


static func _point(v) -> bool:
	return v is Array and (v as Array).size() == 2 and _number(v[0]) and _number(v[1])
