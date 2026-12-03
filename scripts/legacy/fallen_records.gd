# fallen_records.gd — the rules of the fallen (Epic 19). A death's record is written once, at the death, to codex.dat
# `fallen_heroes` by the save system; this file holds what is worked out from it:
#   the line written with it (Story 19.5: data/reveal/death_records.json, DRAFT). Only the save system builds that line;
#     every reader shows the stored one;
#   the order of the fallen, the runs they fell in, the page of one of them (Story 19.4: the Codex's Fallen Heroes chapter;
#     the wall, Story 19.3, and the graves, Story 19.2, read the same);
#   how long ago a death was (Story 19.3: a fresh one's candle on the wall; Story 19.2: the stones).
# Pure and static; reads its one data file; no autoload names; no class name: loaded by path.
extends RefCounted

const CODEX_UI := "res://scripts/menus/codex/codex_ui.gd"
const HISTORY_CHAPTER := "res://scripts/menus/codex/history_chapter.gd"
const ARTEFACTS_CHAPTER := "res://scripts/menus/codex/artefacts_chapter.gd"
const TEMPLATES_PATH := "res://data/reveal/death_records.json"
## The shipped values, used for whatever the file doesn't hold.
const DEFAULT_TEMPLATES := {
	"template": "{name}, {class} — fell {cause} on Day {day}, never to return.",
	"causes": {
		"combat": "in battle",
		"escort": "on the road, guarding others",
		"gathering": "in the wilds, far from help",
		"investigation": "chasing a rumour into the dark",
		"delivery": "carrying the guild's word",
		"construction": "building something meant to outlast them",
		"unknown": "far from the hearth",
	},
	"labels": {
		"combat": "In battle",
		"escort": "On escort",
		"gathering": "Gathering",
		"investigation": "Scouting",
		"delivery": "On delivery",
		"construction": "At work",
		"unknown": "Unknown",
	},
}

static var _templates: Dictionary = {}
static var warnings := 0   # how often a fallback was warned about (the tests count it)


## The words of a death's record, checked: {template, causes, labels}. The file is read once a session.
static func templates() -> Dictionary:
	if _templates.is_empty():
		var json := JSON.new()
		var found := FileAccess.file_exists(TEMPLATES_PATH) and json.parse(FileAccess.get_file_as_string(TEMPLATES_PATH)) == OK
		_use(json.data if found else null)
	return _templates


## Test seam: these words instead of the file's; null = the file's again, at the next read.
static func set_templates(cfg) -> void:
	_templates = {}
	if cfg is Dictionary:
		_use(cfg)


static func _use(raw) -> void:
	var warn: Array = []
	_templates = checked(raw, warn)
	if not warn.is_empty():
		warnings += 1
		push_warning("[Legacy] fallback: %s: %s" % [TEMPLATES_PATH, warn[0]])


## death_records.json checked: what is missing or no text is the built-in value, named in ONE text in `warn`.
static func checked(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULT_TEMPLATES.duplicate(true)
	if not (raw is Dictionary):
		warn.append("missing or not readable; the built-in words")
		return out
	var missing: Array = []
	if raw.get("template") is String and str(raw.template) != "":
		out.template = raw.template
	else:
		missing.append("template")
	for part in ["causes", "labels"]:
		var given: Dictionary = raw.get(part) if raw.get(part) is Dictionary else {}
		for k in given:
			if given[k] is String and given[k] != "":
				out[part][str(k)] = given[k]
		for k in DEFAULT_TEMPLATES[part]:
			if not (given.get(k) is String) or given[k] == "":
				missing.append("%s.%s" % [part, k])
	if not missing.is_empty():
		warn.append("no %s; the built-in words for them" % ", ".join(missing))
	return out


## The line written with a death: the record's name, class, cause and day in the template. The name goes in last, so a
## name with braces stays as it is.
static func context_line(entry: Dictionary, tpl: Dictionary) -> String:
	var causes: Dictionary = tpl.get("causes", {})
	var day = entry.get("death_day", 0)
	return str(tpl.get("template", "")) \
		.replace("{cause}", str(causes.get(str(entry.get("cause_of_death", "")), causes.get("unknown", "")))) \
		.replace("{day}", str(int(day) if (day is int or day is float) else 0)) \
		.replace("{class}", str(entry.get("class", ""))) \
		.replace("{name}", str(entry.get("name", "")))


# --- the fallen, in order (Story 18.1, moved here by Story 19.4) ---

## codex.fallen_heroes, newest death first: the timestamp (real time, so it holds across runs, review P6), then the
## in-run death day, then the later in the file; junk skipped.
static func fallen_entries(codex: Dictionary) -> Array:
	var raw = codex.get("fallen_heroes", [])
	if not (raw is Array):
		return []
	var tagged: Array = []
	for i in (raw as Array).size():
		if raw[i] is Dictionary:
			tagged.append([raw[i], i])
	tagged.sort_custom(_newer)
	return tagged.map(func(t): return t[0])


static func _newer(a: Array, b: Array) -> bool:
	var ta := _n(a[0].get("timestamp"))
	var tb := _n(b[0].get("timestamp"))
	if ta != tb:
		return ta > tb
	var da := _n(a[0].get("death_day"))
	var db := _n(b[0].get("death_day"))
	if da != db:
		return da > db
	return int(a[1]) > int(b[1])


static func _n(v) -> float:
	return float(v) if _is_num(v) else -INF


static func _is_num(v) -> bool:
	return v is int or v is float


## A deck card by id ({} when the deck doesn't know it: an old codex has "the_tower").
static func card_of(deck: Array, card_id) -> Dictionary:
	for c in deck:
		if c is Dictionary and str(c.get("id", "")) == str(card_id):
			return c
	return {}


## Is `entry` the hero `focus` names? An id (numbers as numbers), or {id, name, hire_day}: the id and, when given, the
## name and the hire day must match too (ids restarted every session before Story 4.2).
static func is_focus(entry: Dictionary, focus) -> bool:
	if focus is Dictionary:
		if not _same_id(entry.get("id"), focus.get("id")):
			return false
		if str(focus.get("name", "")) != "" and str(entry.get("name", "")) != str(focus.name):
			return false
		var fh = focus.get("hire_day")
		var eh = entry.get("hire_day")
		return not (_is_num(fh) and _is_num(eh) and int(fh) != int(eh))
	return focus != null and _same_id(entry.get("id"), focus)


static func _same_id(a, b) -> bool:
	if _is_num(a) and _is_num(b):
		return int(a) == int(b)
	return a != null and str(a) == str(b)


# --- the runs they fell in (Story 19.4, DM-11) ---

## The run the codex says is being played (the save system's rule, kept equal by Test 50).
static func now_run(codex: Dictionary) -> int:
	var started = codex.get("runs_started")
	if _is_num(started) and int(started) > 0:
		return int(started)
	var falls = codex.get("total_runs")
	return (int(falls) if _is_num(falls) else 0) + 1


## The run a record was written in; 0 for a record from before Story 19.5.
static func run_of(entry: Dictionary) -> int:
	return int(entry.run) if _is_num(entry.get("run")) and int(entry.run) > 0 else 0


## The run filter's choices: [{key, label}], "all" first, then each run someone fell in, newest first, then "none" (the
## records from before runs were written). `text`: codex_book.json's words.
static func run_options(codex: Dictionary, text: Dictionary) -> Array:
	var ui = load(CODEX_UI)
	var cfg := {"text": text}
	var out: Array = [{"key": "all", "label": ui.text(cfg, "fallen_all_runs")}]
	var runs: Array = []
	var unrecorded := false
	for e in fallen_entries(codex):
		var r := run_of(e)
		if r == 0:
			unrecorded = true
		elif not runs.has(r):
			runs.append(r)
	runs.sort()
	runs.reverse()
	for r in runs:
		out.append({"key": r, "label": _run_label(r, codex, cfg)})
	if unrecorded:
		out.append({"key": "none", "label": ui.text(cfg, "fallen_run_unrecorded")})
	return out


## A run's name: this guild; else as the Guild History chapter names its entry; else its number and its newest death's date.
static func _run_label(run: int, codex: Dictionary, cfg: Dictionary) -> String:
	var ui = load(CODEX_UI)
	if run == now_run(codex):
		return ui.text(cfg, "fallen_run_current")
	var guild: String = ui.text(cfg, "history_guild_fallback", {"run": run})
	var date := ""
	for e in entries_of_run(codex, run):   # newest first
		if _is_num(e.get("timestamp")):
			date = Time.get_date_string_from_unix_time(int(e.timestamp))
			break
	var history = codex.get("guild_history")
	for h in (history if history is Array else []):
		if h is Dictionary and _is_num(h.get("run_started")) and int(h.run_started) == run:
			var view: Dictionary = load(HISTORY_CHAPTER).history_view(h, cfg)
			guild = view.guild
			date = view.date
	return ui.text(cfg, "fallen_run_label", {"guild": guild, "date": date}) if date != "" else guild


## The fallen of one of run_options' keys, newest first.
static func entries_of_run(codex: Dictionary, key) -> Array:
	var all := fallen_entries(codex)
	if key is String and key == "all":
		return all
	var want := int(key) if _is_num(key) else 0
	return all.filter(func(e): return run_of(e) == want)


# --- the page of one of them (Story 19.4, DM-5: the same for the book, the wall and a grave) ---

## What a record's page shows: {name, class_line, lines, context_line, artefacts}. Only what the record holds; the line as
## stored. `tpl`: templates(); `text`: codex_book.json's words.
static func fallen_view(entry: Dictionary, codex: Dictionary, deck: Array, tpl: Dictionary, text: Dictionary) -> Dictionary:
	var ui = load(CODEX_UI)
	var cfg := {"text": text}
	var card_name := str(card_of(deck, entry.get("tarot_card", "")).get("name", ""))
	var lines: Array = []
	var level = entry.get("level")
	var day = entry.get("death_day", entry.get("day_fallen"))
	var hired = entry.get("hire_day")
	var served = entry.get("days_served")
	if _is_num(level):
		lines.append(ui.text(cfg, "fallen_level", {"n": int(level)}))
	if _is_num(day):
		lines.append(ui.text(cfg, "fallen_fell_run", {"day": int(day), "run": run_of(entry)}) if run_of(entry) > 0 else ui.text(cfg, "fallen_fell", {"day": int(day)}))
	if entry.get("cause_of_death") is String:
		var labels: Dictionary = tpl.get("labels", {})
		lines.append(ui.text(cfg, "fallen_cause", {"cause": labels.get(entry.cause_of_death, labels.get("unknown", ""))}))
	if str(entry.get("mission_name", "")) != "":
		lines.append(ui.text(cfg, "fallen_mission", {"mission": entry.mission_name}))
	if not _is_num(served) and _is_num(hired) and int(hired) >= 1 and _is_num(day):
		served = int(day) - int(hired)   # an old record: worked out to be shown, never written
	if _is_num(served):
		lines.append(ui.text(cfg, "fallen_served", {"n": int(served)}))
	if _is_num(entry.get("missions_completed")):
		lines.append(ui.text(cfg, "fallen_missions", {"n": int(entry.missions_completed)}))
	var artefacts: Array = []
	var finds: Array = load(ARTEFACTS_CHAPTER).artefact_entries(codex)
	for i in finds.size():
		if _found_by(finds[i], entry):
			artefacts.append({"index": i, "name": str(finds[i].get("name", finds[i].get("id", "?")))})
	var cls := str(entry.get("class", ""))
	return {"name": str(entry.get("name", "")), "class_line": "%s · %s" % [cls, card_name] if card_name != "" and cls != "" else cls + card_name,
		"lines": lines, "context_line": str(entry.get("context_line", "")) if entry.get("context_line") is String else "", "artefacts": artefacts}


## Did this hero find that artefact? The artefacts chapter's rule the other way round: the id as a number, the name, and
## the hire day when both have one.
static func _found_by(find: Dictionary, entry: Dictionary) -> bool:
	if not (_is_num(find.get("found_by_id")) and _is_num(entry.get("id"))) or int(find.found_by_id) != int(entry.id) \
			or str(find.get("found_by", "")) == "" or str(find.found_by) != str(entry.get("name", "")):
		return false
	var fh = find.get("found_by_hire_day")
	var eh = entry.get("hire_day")
	return not (_is_num(fh) and _is_num(eh) and int(fh) != int(eh))


# --- how long ago (Stories 19.3 and 19.2, DM-8) ---

## How a death's plaque or stone looks: "fresh" (this run, at most cfg.fresh_days days ago), "settled" (this run), "old"
## (the run before, or a record from before runs were written), "ancient" (earlier runs; a lore stone). `now`: now_run();
## `cfg`: memorial.json's `weathering`.
static func weathering(entry: Dictionary, now: int, now_day: int, cfg: Dictionary) -> String:
	if entry.get("lore") is bool and entry.lore:
		return "ancient"
	var run := run_of(entry)
	if run == 0:
		return "old"
	if run < now:
		return "old" if run == now - 1 else "ancient"
	var day = entry.get("death_day", entry.get("day_fallen"))
	var days = cfg.get("fresh_days", 3)
	return "fresh" if _is_num(day) and now_day - int(day) <= (int(days) if _is_num(days) else 3) else "settled"
