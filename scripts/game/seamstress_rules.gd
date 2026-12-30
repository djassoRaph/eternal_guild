# seamstress_rules.gd — the seamstress's rules (Story 28.4), pure and static. Tamsin, from the village, comes into the
# hall of an evening on the days in config "seamstress".visit_days (the demo's 2, 4 and 6), never on a day the King's
# messenger or the Bard has (that visit is skipped, not moved), and hangs a panel on the guild's tapestry (the bard
# stage's curtain) when the guild has grown. What counts as growing is data (data/narrative/seamstress.json milestones:
# {id, when, at, title, cloth, mark}): a milestone is earned once its number (when: hired, jobs, taxes, staff or tier) is
# `at` or more; earned keeps the order they were earned in (two on one check: the data's order) and is never taken back.
# The state (GameManager.seamstress): {earned: [ids], woven: [{id, day}], visits: int, visit: {} | {day, state: coming |
# here, met, given}}. Her gift is the oldest earned id not yet woven, one a visit; it changes hands at one line of the
# talk (bridge.choose("given")); not given by late night, it waits for her next visit. `visits` counts the evenings she
# was talked to, from the first line. Every function returns a new state and never changes the one given. No autoload
# names, no dice, no class_name: loaded by path (GameManager, the hall's seamstress.gd and guild_tapestry.gd, the tests).
extends RefCounted

const DayClockRules := preload("res://scripts/game/day_clock_rules.gd")

const DATA_PATH := "res://data/narrative/seamstress.json"
## The five numbers a milestone may count: GameManager.seamstress_facts().
const WHENS := ["hired", "jobs", "taxes", "staff", "tier"]
const VISIT_STATES := ["coming", "here"]
const DEFAULT_PHASES := ["dusk", "evening"]
## A milestone whose cloth isn't a colour: this plain linen.
const DEFAULT_CLOTH := [0.62, 0.56, 0.46]
## seamstress.json's twin (failsafe Test 82 checks they agree): every key the file may hold, with the value used when the
## file or the key is missing or broken.
const DEFAULTS := {
	"speaker": "seamstress",
	# her own body, redrawn from her new portrait (2026-12-30; <art>/spellcast/tamsin/): walk_ground_speed is her own walk's,
	# head_top her standing top. The one before it, g28_seamstress_real.glb (2026-12-08, walk_ground_speed 1.06), stays to go back
	"body": {"id": "seamstress", "display_name": "Tamsin", "model_path": "res://assets/characters/custom/g28_seamstress_painted_real.glb",
		"look": "realistic", "names": "feminine", "walk_ground_speed": 1.2, "head_top": 1.737},
	"dialogue": "res://data/dialogue/seamstress.dialogue",
	"porch": [16.72, -0.33, 1.2],
	"route_in": [[13.9, 0.0, 1.2]],
	"wait_spot": [-1.6, -1.25, -90.0],
	"walk_in_timeout_seconds": 12.0,
	"arrival_delay_seconds": 10.0,
	"text": {
		"prompt_stranger": "Press E - Talk to the seamstress",
		"prompt_known": "Press E - Talk to Tamsin",
		"banner_arrival_stranger": "A woman from the village has come in. She's looking at your curtain.",
		"banner_arrival_known": "Tamsin is in the hall.",
		"banner_gift": "A new panel hangs on the guild's tapestry: %s.",
	},
	"tapestry": {
		"origin": [-4.64, 2.22, -1.2],
		"yaw_deg": 90.0,
		"panel_size": [0.5, 0.7],
		"pitch": 0.54,
		"max_panels": 5,
		"panel_scenes": {},
	},
	"milestones": [
		{"id": "first_hire", "when": "hired", "at": 1, "title": "The First Door", "cloth": [0.86, 0.80, 0.66], "mark": "door"},
		{"id": "first_job", "when": "jobs", "at": 1, "title": "The Road Back", "cloth": [0.24, 0.33, 0.34], "mark": "road"},
		{"id": "first_tax", "when": "taxes", "at": 1, "title": "The King's Coin", "cloth": [0.42, 0.33, 0.14], "mark": "coin"},
		{"id": "first_staff", "when": "staff", "at": 1, "title": "The Apron", "cloth": [0.22, 0.27, 0.40], "mark": "apron"},
		{"id": "known", "when": "tier", "at": 1, "title": "The Sign", "cloth": [0.80, 0.72, 0.52], "mark": "sign"},
	],
}
const POINT_KEYS := ["porch", "wait_spot"]
const SECONDS_KEYS := ["walk_in_timeout_seconds", "arrival_delay_seconds"]


## The config of the run's profile (game_config.json "seamstress"): {enabled, visit_days, arrival_phases}. Not an object:
## off, one warning. A bad value: dropped (a day that isn't a whole number from 1, or is there twice; a phase she can't
## come in: one of the hall's open phases) or its default (enabled not true or false: off), one warning each; no good
## phase: dusk and evening, one warning. Unknown keys ("_comment") are skipped.
static func config_from(raw, warn: Array) -> Dictionary:
	var out := {"enabled": false, "visit_days": [], "arrival_phases": DEFAULT_PHASES.duplicate()}
	if not (raw is Dictionary):
		warn.append("[Seamstress] fallback: the seamstress config is %s, not an object; she doesn't come" % [raw])
		return out
	var e = raw.get("enabled", false)
	if e is bool:
		out.enabled = e
	else:
		warn.append("[Seamstress] fallback: seamstress.enabled %s is not true or false; off" % [e])
	var days = raw.get("visit_days", [])
	if days is Array:
		for d in days:
			if not _whole(d) or int(d) < 1:
				warn.append("[Seamstress] fallback: seamstress.visit_days %s is not a day; skipped" % [d])
			elif (out.visit_days as Array).has(int(d)):
				warn.append("[Seamstress] fallback: seamstress.visit_days has day %d twice; once" % int(d))
			else:
				(out.visit_days as Array).append(int(d))
	else:
		warn.append("[Seamstress] fallback: seamstress.visit_days %s is not a list; no days" % [days])
	var ph = raw.get("arrival_phases", DEFAULT_PHASES)
	var phases := []
	if ph is Array:
		for p in ph:
			if p is String and DayClockRules.OPEN_PHASES.has(p) and not phases.has(p):
				phases.append(p)
			else:
				warn.append("[Seamstress] fallback: seamstress.arrival_phases %s is not an open phase (%s); skipped" % [p, DayClockRules.OPEN_PHASES])
	else:
		warn.append("[Seamstress] fallback: seamstress.arrival_phases %s is not a list" % [ph])
	if phases.is_empty():
		if ph is Array:
			warn.append("[Seamstress] fallback: seamstress.arrival_phases has no phase she can come in; %s" % [DEFAULT_PHASES])
		phases = DEFAULT_PHASES.duplicate()
	out.arrival_phases = phases
	return out


## seamstress.json over DEFAULTS. Not an object (a missing file): the defaults, one warning. A key DEFAULTS doesn't know,
## and "_comment", are skipped; a value is taken only when it fits (a point: 3 numbers; seconds: a number from 0; a body:
## a variant id or a variant object with an id; text: a string, banner_gift with one %s; the tapestry's numbers
## positive, max_panels a whole number from 1, panel_scenes {id: path}), else the default, one warning. Milestones:
## milestones_from().
static func data_from(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	if not (raw is Dictionary):
		warn.append("[Seamstress] fallback: %s is missing or not a JSON object; the built-in defaults" % DATA_PATH)
		return out
	for k in raw:
		var key := str(k)
		if key.begins_with("_") or not out.has(key):
			continue
		var v = raw[k]
		match key:
			"speaker", "dialogue":
				if v is String and v != "":
					out[key] = v
				else:
					_bad(warn, key, v)
			"body":
				if (v is String and v != "") or (v is Dictionary and v.get("id") is String and str(v.id) != ""):
					out.body = v.duplicate(true) if v is Dictionary else v
				else:
					_bad(warn, key, v)
			"porch", "wait_spot":
				if is_point(v):
					out[key] = _floats(v)
				else:
					_bad(warn, key, v)
			"route_in":
				if v is Array and not (v as Array).is_empty() and (v as Array).all(func(q): return is_point(q)):
					out.route_in = (v as Array).map(func(q): return _floats(q))
				else:
					_bad(warn, key, v)
			"walk_in_timeout_seconds", "arrival_delay_seconds":
				if _number(v) and float(v) >= 0.0:
					out[key] = float(v)
				else:
					_bad(warn, key, v)
			"text":
				if v is Dictionary:
					for t in v:
						if str(t).begins_with("_") or not (out.text as Dictionary).has(str(t)):
							continue
						var s = v[t]
						if s is String and s != "" and (str(t) != "banner_gift" or (s.count("%s") == 1 and s.count("%") == 1)):
							out.text[str(t)] = s
						else:
							_bad(warn, "text." + str(t), s)
				else:
					_bad(warn, key, v)
			"tapestry":
				if v is Dictionary:
					_tapestry_into(out.tapestry, v, warn)
				else:
					_bad(warn, key, v)
			"milestones":
				if v is Array:
					out.milestones = milestones_from(v, warn)
				else:
					_bad(warn, key, v)
	return out


static func _tapestry_into(tp: Dictionary, v: Dictionary, warn: Array) -> void:
	for t in v:
		var key := str(t)
		if key.begins_with("_") or not tp.has(key):
			continue
		var x = v[t]
		var ok := false
		match key:
			"origin":
				ok = is_point(x)
				if ok:
					tp.origin = _floats(x)
			"yaw_deg":
				ok = _number(x)
				if ok:
					tp.yaw_deg = float(x)
			"panel_size":
				ok = x is Array and (x as Array).size() == 2 and (x as Array).all(func(n): return _number(n) and float(n) > 0.0)
				if ok:
					tp.panel_size = _floats(x)
			"pitch":
				ok = _number(x) and float(x) > 0.0
				if ok:
					tp.pitch = float(x)
			"max_panels":
				ok = _whole(x) and int(x) >= 1
				if ok:
					tp.max_panels = int(x)
			"panel_scenes":
				ok = x is Dictionary
				if ok:
					var scenes := {}
					for id in x:
						if x[id] is String and (str(x[id]).begins_with("res://") or str(x[id]).begins_with("user://")):
							scenes[str(id)] = str(x[id])
						else:
							_bad(warn, "tapestry.panel_scenes." + str(id), x[id])
					tp.panel_scenes = scenes
		if not ok:
			_bad(warn, "tapestry." + key, x)


## The milestones, checked in order: one that isn't an object, has no id or one already listed, an unknown `when` (it
## could never be earned), an `at` that isn't a whole number from 1 or no title is dropped with one warning; a cloth that
## isn't [r, g, b] in 0..1 is DEFAULT_CLOTH and a mark that isn't a string is none, one warning each.
static func milestones_from(raw: Array, warn: Array) -> Array:
	var out := []
	var ids := {}
	for m in raw:
		if not (m is Dictionary):
			warn.append("[Seamstress] fallback: milestone %s is not an object; dropped" % [m])
			continue
		var id = m.get("id")
		if not (id is String) or str(id) == "":
			warn.append("[Seamstress] fallback: milestone %s has no id; dropped" % [m])
			continue
		if ids.has(id):
			warn.append("[Seamstress] fallback: milestone '%s' is listed twice; the first kept" % id)
			continue
		var when = m.get("when")
		if not (when is String) or not WHENS.has(when):
			warn.append("[Seamstress] fallback: milestone '%s' counts '%s', not one of %s; never earned, dropped" % [id, when, WHENS])
			continue
		var at = m.get("at")
		if not _whole(at) or int(at) < 1:
			warn.append("[Seamstress] fallback: milestone '%s' at %s is not a whole number from 1; dropped" % [id, at])
			continue
		var title = m.get("title")
		if not (title is String) or str(title).strip_edges() == "":
			warn.append("[Seamstress] fallback: milestone '%s' has no title; dropped" % id)
			continue
		var cloth: Array = DEFAULT_CLOTH.duplicate()
		var c = m.get("cloth")
		if c is Array and (c as Array).size() == 3 and (c as Array).all(func(n): return _number(n) and float(n) >= 0.0 and float(n) <= 1.0):
			cloth = _floats(c)
		else:
			warn.append("[Seamstress] fallback: milestone '%s' cloth %s is not [r, g, b] in 0..1; plain linen" % [id, c])
		var mark = m.get("mark", "")
		if not (mark is String):
			warn.append("[Seamstress] fallback: milestone '%s' mark %s is not a word; no mark" % [id, mark])
			mark = ""
		ids[id] = true
		out.append({"id": id, "when": when, "at": int(at), "title": title, "cloth": cloth, "mark": mark})
	return out


## A new run's state: nothing earned, nothing woven, no visit.
static func empty() -> Dictionary:
	return {"earned": [], "woven": [], "visits": 0, "visit": {}}


## `state` with every key (a missing or wrong-typed one: empty()'s), deep-copied.
static func whole(state) -> Dictionary:
	var s := empty()
	if state is Dictionary:
		for k in s:
			var v = state.get(k)
			if v != null and typeof(v) == typeof(s[k]):
				s[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return s


## What's earned after a check: each milestone not yet earned whose number in `facts` ({hired, jobs, taxes, staff, tier};
## a number not given is 0) is `at` or more, appended in the data's order.
static func earned(state, milestones: Array, facts: Dictionary) -> Dictionary:
	var s := whole(state)
	for m in milestones:
		if not (m is Dictionary):
			continue
		var id := str(m.get("id", ""))
		var when := str(m.get("when", ""))
		if id == "" or (s.earned as Array).has(id) or not WHENS.has(when):
			continue
		var n = facts.get(when, 0)
		if _number(n) and float(n) >= float(m.get("at", 1)):
			(s.earned as Array).append(id)
	return s


## The panel she has with her: the oldest earned id not yet woven, or "" (nothing left, or one given this visit).
static func gift(state) -> String:
	var s := whole(state)
	if (s.visit as Dictionary).get("given") == true:
		return ""
	var woven_ids := (s.woven as Array).map(func(w): return str(w.get("id", "")) if w is Dictionary else "")
	for id in s.earned:
		if not woven_ids.has(str(id)):
			return str(id)
	return ""


## The morning (GameManager.advance_day, after the Bard's): what's earned checked; yesterday's visit over (one she never
## got in to is lost: not a visit); today a visit "coming" when today is one of her days and nobody else has it
## (`taken_day`: the King's messenger's day or the Bard's). Off: the state as it was.
static func morning(state, day: int, cfg: Dictionary, milestones: Array, facts: Dictionary, taken_day: bool) -> Dictionary:
	if cfg.get("enabled") != true:
		return whole(state)
	var s := earned(state, milestones, facts)
	s.visit = {}
	var days = cfg.get("visit_days", [])
	if days is Array and (days as Array).has(day) and not taken_day:
		s.visit = {"day": day, "state": "coming", "met": false, "given": false}
	return s


## She walked in: today's "coming" visit is "here". Any other state: as it was.
static func arrived(state, day: int) -> Dictionary:
	var s := whole(state)
	var v: Dictionary = s.visit
	if str(v.get("state", "")) == "coming" and int(v.get("day", -1)) == day:
		v.state = "here"
	return s


## Her first line of the evening is on screen: met, and one visit more. Once an evening, and only while she is in.
static func met(state) -> Dictionary:
	var s := whole(state)
	var v: Dictionary = s.visit
	if str(v.get("state", "")) == "here" and v.get("met") != true:
		v.met = true
		s.visits = int(s.visits) + 1
	return s


## The panel `id` handed over (the box closed with bridge.choice "given"): only the one she holds, only while she is in,
## once a visit.
static func give(state, id: String, day: int) -> Dictionary:
	var s := whole(state)
	var v: Dictionary = s.visit
	if id == "" or str(v.get("state", "")) != "here" or id != gift(s):
		return s
	(s.woven as Array).append({"id": id, "day": day})
	v.given = true
	return s


## How many evenings she was talked to before tonight (0: they meet): the same all evening (one less once met).
static func visits_before(state) -> int:
	if not (state is Dictionary):
		return 0
	var v = state.get("visit", {})
	var met_now: bool = v is Dictionary and v.get("met") == true
	return maxi(0, int(state.get("visits", 0)) - (1 if met_now else 0))


## The next short line of `n` (1..n) after `last`, in turn, never `last` again when there are two or more; none: 0.
static func short(n: int, last: int) -> int:
	if n <= 0:
		return 0
	if last < 1 or last >= n:
		return 1
	return last + 1


## The title E opens, of the file's `titles`: {title, short}. Before her first line tonight: "visit"; while she still
## holds a gift (Esc before the hand-over): "gift_<id>", or "gift_any" when the file has none for it; after: the next
## of short_1..short_N (`short` is the one opened, to be passed back as `last_short`). A title the file lacks: "".
static func talk_title(state, titles: Array, last_short: int) -> Dictionary:
	var s := whole(state)
	if (s.visit as Dictionary).get("met") != true:
		return {"title": "visit" if titles.has("visit") else "", "short": last_short}
	var g := gift(s)
	if g != "":
		var t := "gift_" + g
		if not titles.has(t):
			t = "gift_any" if titles.has("gift_any") else ""
		return {"title": t, "short": last_short}
	var n := 0
	while titles.has("short_%d" % (n + 1)):
		n += 1
	var k := short(n, last_short)
	return {"title": ("short_%d" % k) if k > 0 else "", "short": k}


## The state as saved (JSON-safe).
static func for_save(state) -> Dictionary:
	return whole(state)


## The saved state, read defensively: {state, warning}. None (an old save): empty, silently. Not an object: empty, with
## a warning. Junk is dropped, with one warning: an earned id that isn't one or is there twice, a woven entry without an
## id or a day (or an id woven twice), a count that isn't a whole number from 0, a visit in no known state. Ints as ints.
static func from_save(raw) -> Dictionary:
	if raw == null:
		return {"state": empty(), "warning": ""}
	if not (raw is Dictionary):
		return {"state": empty(), "warning": "[Seamstress] load: the saved seamstress %s is not an object; empty" % [raw]}
	var s := empty()
	var bad := []
	var e = raw.get("earned", [])
	if e is Array:
		for id in e:
			if id is String and id != "" and not (s.earned as Array).has(id):
				(s.earned as Array).append(id)
			else:
				bad.append("earned %s" % [id])
	else:
		bad.append("earned %s" % [e])
	var w = raw.get("woven", [])
	if w is Array:
		var seen := {}
		for x in w:
			if x is Dictionary and x.get("id") is String and str(x.id) != "" and not seen.has(str(x.id)) and _whole(x.get("day")) and int(x.day) >= 1:
				seen[str(x.id)] = true
				(s.woven as Array).append({"id": str(x.id), "day": int(x.day)})
			else:
				bad.append("woven %s" % [x])
	else:
		bad.append("woven %s" % [w])
	var n = raw.get("visits", 0)
	if _whole(n) and int(n) >= 0:
		s.visits = int(n)
	else:
		bad.append("visits %s" % [n])
	var v = raw.get("visit", {})
	if v is Dictionary and not (v as Dictionary).is_empty():
		if _whole(v.get("day")) and int(v.day) >= 1 and VISIT_STATES.has(v.get("state")) and v.get("met") is bool and v.get("given") is bool:
			s.visit = {"day": int(v.day), "state": str(v.state), "met": v.met, "given": v.given}
		else:
			bad.append("visit %s" % [v])
	elif not (v is Dictionary):
		bad.append("visit %s" % [v])
	return {"state": s, "warning": "" if bad.is_empty() else "[Seamstress] load: the saved seamstress: dropped %s" % [bad]}


static func is_point(v) -> bool:
	return v is Array and (v as Array).size() == 3 and (v as Array).all(func(x): return _number(x))


static func _floats(v: Array) -> Array:
	return v.map(func(x): return float(x))


static func _number(v) -> bool:
	return (v is int or v is float) and is_finite(float(v))


static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and v == floorf(v))


static func _bad(warn: Array, key: String, v) -> void:
	warn.append("[Seamstress] fallback: %s %s doesn't fit; the default" % [key, v])
