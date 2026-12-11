# tutorial_rules.gd — Epic 5's tutorial and the guild's name: the pure rules (Story 5.1; decisions TU-2, TU-6, TU-9).
#
# Static functions only, so tests feed fixtures: the guild name's cleaning, the path file's parser (data/tutorial/
# tutorial_paths.json: one path per profile, its steps in order, every word DRAFT), the run state's shape and its load,
# the current step, the Sleep block's rule (5.2 uses it), the Ledger's heading, who is offered the tutorial (Story
# 5.6), the recruit gate's card and desk note (Story 5.4) and the dispatch gate's card (Story 5.5). GameManager preloads this script and
# owns the state (guild_name, tutorial); the hall's director (tutorial_director.gd) runs the steps. No class_name, no
# autoload names: loaded by path.
extends RefCounted

const PATHS_FILE := "res://data/tutorial/tutorial_paths.json"
## The step kinds the code implements (TU-2); a path picks, orders and words them.
const KINDS := ["discovery", "serve", "recruit", "dispatch", "reveal"]
const ID_PATTERN := "^[a-z0-9_]+$"
const DEFAULT_NAME := "The Eternal Guild"
const DEFAULT_MAX_LENGTH := 30
const MAX_LENGTH_CAP := 60
## The Ledger's old first line (MainTavern.tscn's EventLog), replaced by the guild's heading at load.
const WELCOME_PREFIX := "Welcome to the Adventurer's Guild Management Game!"
const DEFAULT_LOOK := {"card_width": 400, "margin": 24, "title_size": 24, "text_size": 18, "objective_size": 18,
	"objective_color": Color(0.48, 0.13, 0.09), "note_color": Color(1.0, 0.62, 0.3)}
const DEFAULT_NAMING := {"title": "Name your guild", "checkbox": "Walk me through the first day",
	"confirm": "Found the guild", "back": "Back", "ledger_heading": "The book of {guild}."}
const STATE_KEYS := ["path", "done", "stops", "served", "hired", "dispatched"]
## The serve gate's drinks when its count is missing or bad (Story 5.2).
## A reveal step's callouts (Story 5.3), in the order they show.
const REVEAL_CALLOUTS := ["portrait", "outcome", "loot", "flavor"]
const DEFAULT_SERVE_COUNT := 2
## The hire desk note's drink words by drink_preference (Story 5.4, RC-5); a path's drink_phrases override them. DRAFT.
const DEFAULT_DRINK_PHRASES := {"beer": "prefers beer", "mead": "prefers mead", "cider": "prefers cider", "none": "doesn't drink"}


# === The guild's name ===

## The name as the game keeps it: whitespace runs (spaces, tabs, newlines) collapsed to one space, the ends trimmed,
## control characters and [ ] dropped (the Ledger is BBCode), cut to max_len characters. Empty (or not a string):
## `fallback`. Letters of any script are kept.
static func clean_guild_name(raw, fallback: String, max_len: int) -> String:
	var s := str(raw) if (raw is String or raw is StringName) else ""
	var cap := max_len if max_len > 0 else DEFAULT_MAX_LENGTH
	var out := ""
	var gap := false
	for i in s.length():
		var c := s.unicode_at(i)
		if c == 91 or c == 93:   # [ ]
			continue
		if c == 32 or (c >= 9 and c <= 13) or c == 0xA0 or c == 0x2028 or c == 0x2029:
			gap = true
			continue
		if c < 32 or (c >= 127 and c < 160):
			continue
		if gap and out != "":
			out += " "
		gap = false
		out += String.chr(c)
	out = out.substr(0, cap).strip_edges()
	return out if out != "" else fallback


## {default, max_length, warnings}: game_config's guild_name_default (a name that cleans to something) and
## guild_name_max_length (a whole number 1..60); a bad value takes the built-in one with a warning.
static func name_config(default_raw, max_raw) -> Dictionary:
	var warnings: Array = []
	var max_len := DEFAULT_MAX_LENGTH
	if (max_raw is int or max_raw is float) and float(max_raw) == floorf(float(max_raw)) and int(max_raw) >= 1 and int(max_raw) <= MAX_LENGTH_CAP:
		max_len = int(max_raw)
	elif max_raw != null:
		warnings.append("[GameManager] fallback: game_config guild_name_max_length '%s' is not a whole number 1..%d: %d" % [str(max_raw), MAX_LENGTH_CAP, DEFAULT_MAX_LENGTH])
	var nm := clean_guild_name(default_raw, "", max_len)
	if nm == "":
		if default_raw != null:
			warnings.append("[GameManager] fallback: game_config guild_name_default '%s' is not a name: '%s'" % [str(default_raw), DEFAULT_NAME])
		nm = DEFAULT_NAME.substr(0, max_len)
	return {"default": nm, "max_length": max_len, "warnings": warnings}


## The Ledger's text with its old welcome line (WELCOME_PREFIX) replaced by `heading`; a text without it is unchanged.
static func ledger_heading(log_text: String, heading: String) -> String:
	var lines := log_text.split("\n")
	for i in lines.size():
		if lines[i].begins_with(WELCOME_PREFIX):
			lines[i] = heading
			return "\n".join(lines)
	return log_text


# === The path file ===

## tutorial_paths.json read with Godot's parser: the object, or null when the file is missing or unparsable.
static func load_paths(path := PATHS_FILE) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return j.data


## {paths: id -> {steps: [step]}, look, naming, warnings}. Never fails: not an object -> no paths (a "fallback:"
## warning). A step with a bad id, an unknown kind, or an `after` that names no earlier step is skipped with a warning
## (so are the steps after it that need it); a discovery stop without a target or a radius > 0 is skipped (a discovery
## with no stop left is skipped); a path with no step left is dropped. Missing optional keys take their defaults; a
## serve step's (Story 5.2) count is a whole number >= 1 (else 2, with a warning when it was there), its no_beer and
## closing_target are rings ({target, offset, zone}; no_beer with its text and objective). A recruit step (Story 5.4)
## stands its ring by its own target, offset and zone; its note, drink_phrases (over the built-in ones), cant_afford and
## no_applicants ({text, objective}), affordable_objective and closing_seated. A step's other keys (5.3's, 5.5's) are
## kept as they are.
static func parse_paths(data) -> Dictionary:
	var warnings: Array = []
	var out := {"paths": {}, "look": DEFAULT_LOOK.duplicate(), "naming": DEFAULT_NAMING.duplicate(), "warnings": warnings}
	if not (data is Dictionary):
		warnings.append("fallback: %s is missing or unreadable: no tutorial" % PATHS_FILE)
		return out
	out.look = _parse_look(data.get("look"), warnings)
	out.naming = _parse_naming(data.get("naming"), warnings)
	var raw = data.get("paths")
	if not (raw is Dictionary):
		warnings.append("fallback: %s has no paths object: no tutorial" % PATHS_FILE)
		return out
	var re := RegEx.create_from_string(ID_PATTERN)
	for pid in raw:
		var p = raw[pid]
		var steps_raw = p.get("steps") if p is Dictionary else null
		if not (steps_raw is Array):
			warnings.append("skip: path %s has no steps list" % str(pid))
			continue
		var steps: Array = []
		var ids: Array = []
		for i in (steps_raw as Array).size():
			var s = steps_raw[i]
			var where := "%s.steps[%d]" % [str(pid), i]
			if not (s is Dictionary):
				warnings.append("skip: %s is not an object" % where)
				continue
			var id := str(s.get("id", "")) if s.get("id") is String else ""
			if id == "" or re.search(id) == null or ids.has(id):
				warnings.append("skip: %s has no id (a-z, 0-9, _) or repeats one: '%s'" % [where, id])
				continue
			var kind := str(s.get("kind", "")) if s.get("kind") is String else ""
			if not KINDS.has(kind):
				warnings.append("skip: %s (%s) has an unknown kind '%s'" % [where, id, kind])
				continue
			var after := str(s.get("after", "")) if s.get("after") is String else ""
			if after != "" and not ids.has(after):
				warnings.append("skip: %s (%s) comes after '%s', which is no earlier step" % [where, id, after])
				continue
			var step := {}
			for k in s:   # a later story's own keys, kept as they are
				if not str(k).begins_with("_"):
					step[str(k)] = s[k]
			step.id = id
			step.kind = kind
			step.after = after
			step.min_day = _whole(s.get("min_day"), 0, 0, "%s.min_day" % where, warnings)
			step.card = _strings(s.get("card"), ["title", "text", "objective"], "%s.card" % where, warnings)
			step.closing = _text(s.get("closing"), "%s.closing" % where, warnings)
			step.blocks_day_end = _text(s.get("blocks_day_end"), "%s.blocks_day_end" % where, warnings)
			if kind == "serve":   # Story 5.2: the gate's count, its lines and its two rings
				step.count = _whole(s.get("count"), DEFAULT_SERVE_COUNT, 1, "%s.count" % where, warnings)
				step.waiting_objective = _text(s.get("waiting_objective"), "%s.waiting_objective" % where, warnings)
				step.no_beer = _spot(s.get("no_beer"), ["text", "objective"], "%s.no_beer" % where, warnings)
				step.closing_target = _spot(s.get("closing_target"), [], "%s.closing_target" % where, warnings)
				step.skipped_text = _text(s.get("skipped_text"), "%s.skipped_text" % where, warnings)
			if kind == "recruit":   # Story 5.4: the desk's ring, the note, the card's variants, the closing lines
				step.target = _text(s.get("target"), "%s.target" % where, warnings)
				step.offset = _offset(s.get("offset"), where, warnings)
				step.zone = _text(s.get("zone"), "%s.zone" % where, warnings)
				step.note = _text(s.get("note"), "%s.note" % where, warnings)
				step.drink_phrases = _phrases(s.get("drink_phrases"), "%s.drink_phrases" % where, warnings)
				step.cant_afford = _strings(s.get("cant_afford"), ["text", "objective"], "%s.cant_afford" % where, warnings)
				step.no_applicants = _strings(s.get("no_applicants"), ["text", "objective"], "%s.no_applicants" % where, warnings)
				step.affordable_objective = _text(s.get("affordable_objective"), "%s.affordable_objective" % where, warnings)
				step.closing_seated = _text(s.get("closing_seated"), "%s.closing_seated" % where, warnings)
			if kind == "dispatch":   # Story 5.5: the notice board's ring, the World Map's callouts, the card's variants
				step.target = _text(s.get("target"), "%s.target" % where, warnings)
				step.offset = _offset(s.get("offset"), where, warnings)
				step.zone = _text(s.get("zone"), "%s.zone" % where, warnings)
				step.callouts = _strings(s.get("callouts"), ["location", "contract", "send"], "%s.callouts" % where, warnings)
				step.waiting_objective = _text(s.get("waiting_objective"), "%s.waiting_objective" % where, warnings)
				step.empty_objective = _text(s.get("empty_objective"), "%s.empty_objective" % where, warnings)
			if kind == "reveal":   # Story 5.3: the morning reveal's lines (one missing or not text: that line skipped)
				step.pre_line = _line(s.get("pre_line"), "%s.pre_line" % where, warnings)
				step.callouts = _lines(s.get("callouts"), REVEAL_CALLOUTS, "%s.callouts" % where, warnings)
				step.death_line = _line(s.get("death_line"), "%s.death_line" % where, warnings)
				step.final_line = _line(s.get("final_line"), "%s.final_line" % where, warnings)
			if kind == "discovery":
				step.stops = _parse_stops(s.get("stops"), where, warnings)
				if (step.stops as Array).is_empty():
					warnings.append("skip: %s (%s) has no stop left" % [where, id])
					continue
			steps.append(step)
			ids.append(id)
		if steps.is_empty():
			warnings.append("skip: path %s has no step left" % str(pid))
			continue
		out.paths[str(pid)] = {"steps": steps}
	return out


static func _parse_stops(raw, where: String, warnings: Array) -> Array:
	var out: Array = []
	if not (raw is Array):
		warnings.append("skip: %s.stops is not a list" % where)
		return out
	var ids: Array = []
	for i in (raw as Array).size():
		var st = raw[i]
		var w := "%s.stops[%d]" % [where, i]
		if not (st is Dictionary):
			warnings.append("skip: %s is not an object" % w)
			continue
		var id := str(st.get("id", "")) if st.get("id") is String else ""
		var target := str(st.get("target", "")) if st.get("target") is String else ""
		var r = st.get("radius")
		if id == "" or ids.has(id) or target == "" or not (r is int or r is float) or float(r) <= 0.0:
			warnings.append("skip: %s needs an id of its own, a target path and a radius > 0" % w)
			continue
		out.append({"id": id, "panel": _text(st.get("panel"), w + ".panel", warnings),
			"fallback_text": _text(st.get("fallback_text"), w + ".fallback_text", warnings),
			"objective": _text(st.get("objective"), w + ".objective", warnings),
			"target": target, "offset": _offset(st.get("offset"), w, warnings), "radius": float(r),
			"zone": _text(st.get("zone"), w + ".zone", warnings)})
		ids.append(id)
	return out


## [x, y, z] in metres; anything else: none (a warning when there was something).
static func _offset(o, where: String, warnings: Array) -> Vector3:
	if o is Array and o.size() == 3 and (o as Array).all(func(x): return x is int or x is float):
		return Vector3(float(o[0]), float(o[1]), float(o[2]))
	if o != null:
		warnings.append("default: %s.offset is not [x, y, z]: none" % where)
	return Vector3.ZERO


## A ring's spot with its words (Story 5.2's no_beer {text, objective, target, offset, zone} and closing_target {target,
## offset, zone}): target "" = no ring. Not an object: no ring, no words, one warning.
static func _spot(raw, words: Array, where: String, warnings: Array) -> Dictionary:
	var out := {"target": "", "offset": Vector3.ZERO, "zone": ""}
	for k in words:
		out[k] = ""
	if raw == null:
		return out
	if not (raw is Dictionary):
		warnings.append("default: %s is not an object: no ring" % where)
		return out
	for k in words:
		out[k] = _text(raw.get(k), "%s.%s" % [where, k], warnings)
	out.target = _text(raw.get("target"), where + ".target", warnings)
	out.offset = _offset(raw.get("offset"), where, warnings)
	out.zone = _text(raw.get("zone"), where + ".zone", warnings)
	return out


static func _parse_look(raw, warnings: Array) -> Dictionary:
	var out := DEFAULT_LOOK.duplicate()
	if raw == null:
		return out
	if not (raw is Dictionary):
		warnings.append("look: not an object: the built-in look")
		return out
	for k in raw:
		var key := str(k)
		var v = raw[k]
		if key.begins_with("_"):
			continue
		if key.ends_with("_color") and DEFAULT_LOOK.has(key):   # objective_color, note_color (Story 5.4)
			if v is String and Color.html_is_valid(v):
				out[key] = Color.html(v)
			else:
				warnings.append("look: %s '%s' is not a colour: the built-in one" % [key, str(v)])
		elif DEFAULT_LOOK.has(key):
			if (v is int or v is float) and float(v) > 0.0:
				out[key] = int(v)
			else:
				warnings.append("look: %s '%s' is not a number > 0: the built-in one" % [key, str(v)])
		else:
			warnings.append("look: %s is not a look key: ignored" % key)
	return out


static func _parse_naming(raw, warnings: Array) -> Dictionary:
	var out := DEFAULT_NAMING.duplicate()
	if raw == null:
		return out
	if not (raw is Dictionary):
		warnings.append("naming: not an object: the built-in words")
		return out
	for key in DEFAULT_NAMING:
		var v = raw.get(key)
		if v is String and str(v) != "":
			out[key] = str(v)
		elif v != null:
			warnings.append("naming: %s '%s' is not a line: the built-in one" % [key, str(v)])
	return out


static func _text(v, where: String, warnings: Array) -> String:
	if v == null:
		return ""
	if v is String:
		return str(v)
	warnings.append("default: %s '%s' is not text: none" % [where, str(v)])
	return ""


## A reveal step's line (Story 5.3): text, else "" (that line skipped) and a warning, missing or not.
static func _line(v, where: String, warnings: Array) -> String:
	if v == null:
		warnings.append("skip: %s is missing: that line skipped" % where)
		return ""
	return _text(v, where, warnings)


## A reveal step's callouts (Story 5.3): each key's line (_line); not an object, or missing: none, one warning.
static func _lines(raw, keys: Array, where: String, warnings: Array) -> Dictionary:
	var out := {}
	for k in keys:
		out[k] = ""
	if not (raw is Dictionary):
		warnings.append("skip: %s %s: no callouts" % [where, "is missing" if raw == null else "is not an object"])
		return out
	for k in keys:
		out[k] = _line(raw.get(k), "%s.%s" % [where, k], warnings)
	return out


static func _strings(raw, keys: Array, where: String, warnings: Array) -> Dictionary:
	var out := {}
	for k in keys:
		out[k] = ""
	if raw == null:
		return out
	if not (raw is Dictionary):
		warnings.append("default: %s is not an object: no words" % where)
		return out
	for k in keys:
		out[k] = _text(raw.get(k), "%s.%s" % [where, k], warnings)
	return out


## The built-in drink phrases with a path's own over them (each a line of text); not an object: the built-in ones and
## a warning. Missing: the built-in ones, silent.
static func _phrases(raw, where: String, warnings: Array) -> Dictionary:
	var out := DEFAULT_DRINK_PHRASES.duplicate()
	if raw == null:
		return out
	if not (raw is Dictionary):
		warnings.append("default: %s is not an object: the built-in phrases" % where)
		return out
	for k in raw:
		if str(k).begins_with("_"):
			continue
		if raw[k] is String and str(raw[k]) != "":
			out[str(k)] = str(raw[k])
		else:
			warnings.append("default: %s.%s '%s' is not a line: %s" % [where, str(k), str(raw[k]), "the built-in one" if out.has(str(k)) else "none"])
	return out


static func _whole(v, fallback: int, minimum: int, where: String, warnings: Array) -> int:
	if v == null:
		return fallback
	if (v is int or v is float) and float(v) == floorf(float(v)) and int(v) >= minimum:
		return int(v)
	warnings.append("default: %s '%s' is not a whole number >= %d: %d" % [where, str(v), minimum, fallback])
	return fallback


# === The run's state ===

## The dispatch gate's card (Story 5.5, SO-1): "waiting" (no adventurer ready), "empty" (no open contract on the map and
## none posted when the board opens: `will_post`, Day 1's first posting), else "send".
static func dispatch_mode(ready: int, open_contracts: int, will_post: bool) -> String:
	if ready <= 0:
		return "waiting"
	if open_contracts <= 0 and not will_post:
		return "empty"
	return "send"


## A new run's tutorial on path `path_id` (TU-6): nothing done, nothing noted.
static func new_state(path_id: String) -> Dictionary:
	return {"path": path_id, "done": [], "stops": [], "served": 0, "hired": false, "dispatched": false}


## {state, warning}: a saved tutorial read defensively. Missing (an older save) or {}: no tutorial, no warning. Not an
## object, a path the file doesn't have, or a value of the wrong type: no tutorial and one warning. Good: a clean copy.
static func from_save(v, known_paths: Array) -> Dictionary:
	if v == null or (v is Dictionary and (v as Dictionary).is_empty()):
		return {"state": {}, "warning": ""}
	var bad := ""
	if not (v is Dictionary):
		bad = "not an object"
	elif not (v.get("path") is String) or not known_paths.has(str(v.path)):
		bad = "path '%s' is not a tutorial path" % str(v.get("path"))
	elif not _string_list(v.get("done", [])) or not _string_list(v.get("stops", [])):
		bad = "done or stops is not a list of ids"
	elif not (v.get("served", 0) is int or v.get("served", 0) is float) or float(v.get("served", 0)) < 0.0:
		bad = "served is not a count"
	elif not (v.get("hired", false) is bool) or not (v.get("dispatched", false) is bool):
		bad = "hired or dispatched is not true/false"
	if bad != "":
		return {"state": {}, "warning": "[GameManager] load: tutorial %s: no tutorial this run" % bad}
	var s := new_state(str(v.path))
	s.done = (v.get("done", []) as Array).map(func(x): return str(x))
	s.stops = (v.get("stops", []) as Array).map(func(x): return str(x))
	s.served = int(v.get("served", 0))
	s.hired = v.get("hired", false)
	s.dispatched = v.get("dispatched", false)
	return {"state": s, "warning": ""}


static func _string_list(v) -> bool:
	return v is Array and (v as Array).all(func(x): return x is String)


## The step now: the first step of `steps` not in `done` whose `after` is "" or done; "" when every step is done.
static func current_step(steps: Array, done: Array) -> String:
	for s in steps:
		var id := str(s.get("id", ""))
		if done.has(id):
			continue
		var after := str(s.get("after", ""))
		if after == "" or done.has(after):
			return id
	return ""


## The step with id `id` in `steps`, or {}.
static func step_by_id(steps: Array, id: String) -> Dictionary:
	for s in steps:
		if s is Dictionary and str(s.get("id", "")) == id:
			return s
	return {}


## TU-4: the Sleep block's text for the current step: its blocks_day_end while the bar can still earn and it isn't past
## last call (late_night: no more guests); "" otherwise, never a soft-lock. The 2:00 nod-off is never blocked.
static func day_end_block(step: Dictionary, can_earn: bool, phase: String) -> String:
	var text := str(step.get("blocks_day_end", ""))
	if text == "" or not can_earn or phase == "late_night":
		return ""
	return text


# === The recruit gate (Story 5.4; decisions RC-3..RC-5) ===

## RC-3: the recruit card's variant from today's pool and who in it the guild can hire now: "no_applicants" (no one
## today, or the deck dealt), "cant_afford", or "hire".
static func recruit_mode(pool_size: int, hireable: int) -> String:
	if pool_size <= 0:
		return "no_applicants"
	if hireable <= 0:
		return "cant_afford"
	return "hire"


## RC-4: the index in `recruits` of the applicant the hire desk's note goes on: the cheapest (hiring_cost) of those
## `hireable` says the guild can hire now, else the cheapest of all; a tie: the lower id. -1 when there is none. Entries
## that aren't records are skipped; `hireable` is read by index (missing: false).
static func note_pick(recruits: Array, hireable: Array) -> int:
	var best := -1
	var best_can := false
	for i in recruits.size():
		var r = recruits[i]
		if not (r is Dictionary):
			continue
		var can: bool = i < hireable.size() and hireable[i] == true
		if best < 0 or (can and not best_can) or (can == best_can and _before(r, recruits[best])):
			best = i
			best_can = can
	return best


## a comes before b: a lower hiring_cost (10 when it holds none, as the desk shows it), then a lower id (numbers as
## numbers, a save's floats too; anything else as text).
static func _before(a: Dictionary, b: Dictionary) -> bool:
	var ca := _cost(a)
	var cb := _cost(b)
	if ca != cb:
		return ca < cb
	var ia = a.get("id")
	var ib = b.get("id")
	if (ia is int or ia is float) and (ib is int or ib is float):
		return float(ia) < float(ib)
	return str(ia) < str(ib)


static func _cost(r: Dictionary) -> float:
	var c = r.get("hiring_cost", 10)
	return float(c) if (c is int or c is float) else 10.0


## RC-5: the note with the applicant's own numbers: {wage} (gold a day) and {drink} (drink_phrase).
static func format_note(note: String, wage: int, drink: String) -> String:
	return note.replace("{wage}", str(wage)).replace("{drink}", drink)


## RC-5: the note's words for a drink_preference: the step's phrase for it (`phrases`, the built-in ones without);
## none (or no preference) "doesn't drink" unless the phrases say otherwise; an id with no phrase: "drinks <id>".
static func drink_phrase(drink, phrases) -> String:
	var id := "none" if drink == null or str(drink) == "" else str(drink)
	var table: Dictionary = phrases if phrases is Dictionary else DEFAULT_DRINK_PHRASES
	if table.get(id) is String and str(table[id]) != "":
		return str(table[id])
	if DEFAULT_DRINK_PHRASES.has(id):
		return str(DEFAULT_DRINK_PHRASES[id])
	return "drinks %s" % id


# === Who is walked through it (Story 5.6; decisions SK-1, SK-3) ===

## SK-3: offered when forced (features.json force_tutorial), or when codex.dat counts no finished run (total_runs: a
## number below 1; junk or missing counts as 0) and no finished tutorial (tutorial_completed: only true counts).
## runs_started is not the rule: a first-time player who quits on Day 1 and starts again is offered it again.
static func should_offer(codex: Dictionary, force: bool) -> bool:
	if force:
		return true
	var runs = codex.get("total_runs")
	var finished_runs := int(runs) if (runs is int or runs is float) else 0
	var finished = codex.get("tutorial_completed")
	return finished_runs < 1 and not (finished is bool and finished)


## F12's progress within a step (SK-6): a discovery's noted stops of its own ("1/3"); "" for the other kinds until their
## stories give them one.
static func step_progress(step: Dictionary, state: Dictionary) -> String:
	if str(step.get("kind", "")) != "discovery":
		return ""
	var stops: Array = step.get("stops", []) if step.get("stops") is Array else []
	var noted: Array = state.get("stops", []) if state.get("stops") is Array else []
	var n := 0
	for s in stops:
		if s is Dictionary and noted.has(str(s.get("id", ""))):
			n += 1
	return "%d/%d" % [n, stops.size()]
