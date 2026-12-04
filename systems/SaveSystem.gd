# SaveSystem.gd - Dual-file save architecture (savegame + codex)
extends Node

const SAVE_FILE = "user://eternal_guild_save.json"
const CODEX_FILE = "user://codex.dat"
const CURRENT_SCHEMA_VERSION = 2
# Story 25.9 replaced the Cleric with the Healer (one class list, six demo classes): old saves and
# codex entries are renamed on load (v1 -> v2), so they get the Healer's body, lines and bonus.
const RENAMED_CLASSES := {"Cleric": "Healer"}

# Story 11.2: the save this session reads and writes. Tests and Stage D runs point it at a copy, so they never
# touch the player's save; codex_path (review P4) follows the same redirect for codex.dat.
var save_path: String = SAVE_FILE
var codex_path: String = CODEX_FILE
## Story 11.2 review (P1): a run is live once a save was loaded or a New Game made its first save. The automatic
## saves (the timer, the end of a day, a game over, the reveal's pre-save) need it: a scene launched straight from
## the editor runs on the default Day 1 and must never write it over the player's run.
var run_active := false
## The file the last read_save() took (P12) and that save's day: Continue / Load tell the player about a fallback.
var last_loaded_from := ""
var last_loaded_day := 0
## Test seam (Test 27, review P3): "swap" makes the next commit's move-in fail once, to prove the old save comes back.
var debug_fail_commit := ""
var autosave_timer: Timer
var save_in_progress: bool = false
var load_in_progress: bool = false

var codex_data: Dictionary = {}
## Story 13.4: the folder the last fallen run's save went to (end_run), "" until a run fell this session. Epic 22's
## legacy transition can read the fallen run there (the save slot is already empty).
var last_archive_dir := ""
## Story 13.4 review P3: a fallen run's tombstone beside the save (<save_path>.fallen), written before anything moves and
## kept while any of its files stayed behind: the slot reads as empty until a new run's first save.
const FALLEN_SUFFIX := ".fallen"
## Test seam (Test 32, review P3): "rename" makes every archive rename fail (the copy + remove fallback runs); a file
## suffix (".backup1") makes that file's move fail altogether.
var debug_fail_archive := ""

signal save_completed(success: bool)
signal load_completed(success: bool)
signal autosave_triggered()

func _ready():
	print("[SaveSystem] Initialized")
	_load_codex()
	setup_autosave_timer()

	# The day's autosave runs at the END of GameManager.advance_day() (save_end_of_day, review P5), not on day_changed,
	# which fires before the night's work. A fall's last save is end_run()'s (Story 13.4), which GameManager calls
	# before the fall is announced.

func setup_autosave_timer():
	var interval = DataManager.get_config("autosave_interval_seconds", 300)
	autosave_timer = Timer.new()
	autosave_timer.wait_time = float(interval)
	autosave_timer.timeout.connect(_on_autosave_timer_timeout)
	autosave_timer.autostart = true
	add_child(autosave_timer)
	print("[SaveSystem] Autosave timer: ", interval, "s")

func _on_autosave_timer_timeout():
	if not can_autosave():
		return
	autosave_triggered.emit()
	autosave_game()

## Story 11.2: the timer autosave runs only in a live run (P1) and in a scene the save can resume into (the hall,
## outside: their roots are in the player_scene group). In the main menu it saved the menu as the resume scene
## (Continue then reopened the menu), and on a fresh launch the default Day-1 state over the player's run.
func can_autosave() -> bool:
	if not run_active or GameManager.game_over_active or not is_inside_tree():   # Story 13.4: never a fallen run
		return false
	var cs := get_tree().current_scene
	return cs != null and cs.is_in_group("player_scene")

## Review P5: called by GameManager.advance_day() once the whole night is done (wages, missions, the fire, recruits).
func save_end_of_day() -> bool:
	if not can_autosave():
		return false
	return autosave_game()

## Review P1: New Game's first save (the hall's _ready) starts the run.
func start_new_run_save() -> bool:
	if FileAccess.file_exists(save_path + FALLEN_SUFFIX):
		DirAccess.remove_absolute(save_path + FALLEN_SUFFIX)   # Story 13.4 review P3: the new run takes the slot
	count_run_started()
	run_active = true
	return save_game_state("new_game_start", true)

## Story 13.4 (DG-2): where a fallen run leaves the save slot. GameManager.trigger_game_over() calls it before the fall
## is announced: (1) the codex.dat entry (record_run_end: guild_history), (2) the fallen state saved one last time
## (game_over_save), (3) the save and its backups moved to <save folder>/fallen_runs/<stamp>/ (archived, not deleted),
## so Continue can't resume the run. Then the run is over (run_active false). Only in a live run (review P1): a scene
## launched straight from the editor records and moves nothing. Returns the archive folder, or "".
func end_run(summary: Dictionary) -> String:
	if not run_active:
		print("[SaveSystem] skip: no live run, the fall is not recorded")
		return ""
	record_run_end(summary)
	save_game_state("game_over_save", true)
	_write_fallen_mark()   # review P3: before anything moves, so a half-moved slot is never resumed
	var dir := archive_run_save()
	run_active = false
	return dir

## Review P3: the slot holds a fallen run: its tombstone is there, or the save on disk is a game-over save (the old B key).
func slot_fallen() -> bool:
	if FileAccess.file_exists(save_path + FALLEN_SUFFIX):
		return true
	if FileAccess.file_exists(save_path):
		return str(_read_json_file(save_path).get("save_type", "")) == "game_over_save"
	return false

func _write_fallen_mark() -> void:
	var f := FileAccess.open(save_path + FALLEN_SUFFIX, FileAccess.WRITE)
	if f == null:
		push_error("[SaveSystem] error: couldn't mark the fallen run (%s)" % (save_path + FALLEN_SUFFIX))
		return
	f.store_string(Time.get_datetime_string_from_system())
	f.close()

## Moves one file (review P3: a rename that fails, e.g. a file held by an antivirus, falls back to copy + remove).
func _move_file(src: String, dst: String) -> bool:
	if debug_fail_archive != "" and debug_fail_archive != "rename" and src.ends_with(debug_fail_archive):
		return false
	if debug_fail_archive != "rename" and DirAccess.rename_absolute(src, dst) == OK:
		return true
	if DirAccess.copy_absolute(src, dst) != OK:
		return false
	return DirAccess.remove_absolute(src) == OK

## Story 13.4: moves the save, its .prev / .tmp (read_save() would put those back) and every backup into a new folder
## <save folder>/fallen_runs/<YYYYMMDD-HHMMSS> (-2, -3... when it exists; no ':' in the name). Returns the folder, or ""
## when there was nothing to move or a move failed (an error is pushed; what didn't move stays).
func archive_run_save() -> String:
	var files: Array[String] = []
	for suffix in ["", ".prev", ".tmp"]:
		if FileAccess.file_exists(save_path + suffix):
			files.append(save_path + suffix)
	for i in range(1, _max_backups() + 2):
		if FileAccess.file_exists(save_path + ".backup" + str(i)):
			files.append(save_path + ".backup" + str(i))
	if files.is_empty():
		return ""
	var root := save_path.get_base_dir().path_join("fallen_runs")
	var stamp := archive_stamp(Time.get_datetime_dict_from_system())
	var dir := root.path_join(stamp)
	var n := 2
	while DirAccess.dir_exists_absolute(dir):
		dir = root.path_join("%s-%d" % [stamp, n])
		n += 1
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		push_error("[SaveSystem] error: couldn't archive the fallen run (no folder %s); the save stays" % dir)
		return ""
	var failed: Array[String] = []
	for f in files:
		if not _move_file(f, dir.path_join(f.get_file())):
			failed.append(f.get_file())
	if not failed.is_empty():
		push_error("[SaveSystem] error: couldn't archive the fallen run (%s stayed in %s; its .fallen tombstone keeps it from loading)" % [", ".join(failed), save_path.get_base_dir()])
		return ""
	if FileAccess.file_exists(save_path + FALLEN_SUFFIX):
		DirAccess.remove_absolute(save_path + FALLEN_SUFFIX)   # everything moved: the slot is simply empty
	last_archive_dir = dir
	print("[SaveSystem] archive: the fallen run's save moved to ", dir)
	return dir

## A folder name for a date (Time.get_datetime_dict_from_system()): YYYYMMDD-HHMMSS. Pure.
static func archive_stamp(dt: Dictionary) -> String:
	return "%04d%02d%02d-%02d%02d%02d" % [int(dt.get("year", 0)), int(dt.get("month", 0)), int(dt.get("day", 0)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]


# === MAIN SAVE/LOAD ===

func save_game() -> bool:
	return save_game_state("manual_save")

func autosave_game() -> bool:
	return save_game_state("autosave", true)

func save_game_state(save_type: String = "manual_save", silent: bool = false) -> bool:
	# Story 13.4 (DG-8): a fallen run is never saved again (the pause menu, the timer); end_run() writes its last one.
	if GameManager.game_over_active and save_type != "game_over_save":
		print("[SaveSystem] refuse: the run has fallen (", save_type, ")")
		return false
	if save_in_progress:
		if not silent:
			print("[SaveSystem] Save already in progress, skipping")
		return false

	save_in_progress = true

	if not silent:
		print("[SaveSystem] Saving (", save_type, ")...")

	var save_data = GameManager.get_save_data()

	save_data["schema_version"] = CURRENT_SCHEMA_VERSION
	save_data["save_type"] = save_type
	save_data["save_timestamp"] = Time.get_unix_time_from_system()
	save_data["save_date_string"] = Time.get_datetime_string_from_system()
	save_data["game_version"] = "1.0.0"
	save_data["total_playtime"] = _calculate_playtime()

	save_data["beer_shortage_days"] = GameManager.beer_shortage_days
	save_data["adventurer_morale"] = GameManager.adventurer_morale

	# Story 11.3: the backups rotate only once the new save is in place (review P3: the swap is undoable), so a failed
	# save leaves the save and every backup as they were.
	var success = _write_file_atomic(save_path, save_data, true)

	save_in_progress = false
	save_completed.emit(success)

	if success:
		if not silent:
			print("[SaveSystem] Saved (", save_type, ")")
			if GameManager.has_method("log_message"):
				GameManager.log_message("Game saved")
	else:
		if not silent:
			print("[SaveSystem] Save FAILED")
		if GameManager.has_method("log_message"):
			GameManager.log_message("Save failed - check permissions")

	return success


## Story 11.2: reads the save (or its newest readable backup), applies it to GameManager and returns the state it
## applied (player_position / player_scene included; SaveSystem.player_spot() reads them), or {} when nothing could
## be loaded. Callers test .is_empty(), then go to resume_scene().
func load_game() -> Dictionary:
	var save_data := read_save()
	if save_data.is_empty():
		load_completed.emit(false)
		return {}

	load_in_progress = true
	GameManager.load_save_data(save_data)
	load_in_progress = false
	run_active = true   # review P1: a loaded run may autosave
	# Review P15: the epic's {scene, x, y, z} block, in the returned state only (never written).
	save_data["player_spot"] = player_spot(save_data)

	print("[SaveSystem] loaded: Day ", save_data.get("current_day", 1))

	load_completed.emit(true)
	return save_data


## Story 11.2: the save's state, migrated and validated, without applying it: the main file, else the newest
## readable backup (game-architecture: a corrupt save loads the most recent valid backup). {} when none is readable.
func read_save() -> Dictionary:
	last_loaded_from = ""
	last_loaded_day = 0
	if slot_fallen():   # Story 13.4 review P3: a fallen run is never resumed
		print("[SaveSystem] The slot holds a fallen run: nothing to load at ", save_path)
		return {}
	var recovered := ""
	if not FileAccess.file_exists(save_path):
		recovered = _recover_interrupted_swap()
	var paths: Array[String] = [save_path]
	for i in range(1, _max_backups() + 1):
		paths.append(save_path + ".backup" + str(i))
	for i in paths.size():
		if not FileAccess.file_exists(paths[i]):
			continue
		print("[SaveSystem] Loading from: ", paths[i])
		var data := _read_json_file(paths[i])
		if data.is_empty():
			continue
		data = _migrate_save_data(data)
		if not _validate_save_data(data):
			continue
		if i > 0:
			push_warning("[SaveSystem] warn: save unreadable, loaded backup %d" % i)
		# P12: where it came from (a .prev put back counts as the one before the latest)
		last_loaded_from = save_path + recovered if i == 0 and recovered == ".prev" else paths[i]
		last_loaded_day = int(data.get("current_day", 0))
		return data
	print("[SaveSystem] No readable save at: ", save_path)
	return {}


## Review P10: after a crash mid-swap the save is missing; the newest save sits in .tmp (complete: it is checked
## before a swap starts) or the old one in .prev. The first readable one (.tmp first) is put back as the save.
## Returns the suffix it used, or "".
func _recover_interrupted_swap() -> String:
	for suffix in [".tmp", ".prev"]:
		var p: String = save_path + suffix
		if not FileAccess.file_exists(p):
			continue
		var data := _read_json_file(p)
		if data.is_empty() or not _validate_save_data(_migrate_save_data(data)):
			continue
		if DirAccess.rename_absolute(p, save_path) == OK:
			push_warning("[SaveSystem] warn: the save was missing; put %s back in its place" % p.get_file())
			return suffix
	return ""


## Review P12: a line for the player when the last load didn't come from the latest save ("" when it did). DRAFT text.
func load_notice() -> String:
	if last_loaded_from == "" or last_loaded_from == save_path:
		return ""
	if last_loaded_from.ends_with(".prev"):
		return "Your latest save couldn't be read; loaded the one before it (Day %d)." % last_loaded_day
	return "Your latest save couldn't be read; loaded backup %s (Day %d)." % [last_loaded_from.get_extension().trim_prefix("backup"), last_loaded_day]


## Story 11.2: the player's saved spot as {"scene", "x", "y", "z"} (the save keeps player_position [x, y, z] and
## player_scene), or {} when the save has no position of three numbers.
static func player_spot(data: Dictionary) -> Dictionary:
	var p = data.get("player_position", [])
	if not (p is Array and p.size() == 3):
		return {}
	for c in p:
		if not (c is int or c is float):
			return {}
	var scene = data.get("player_scene", "")
	return {"scene": scene if scene is String else "", "x": float(p[0]), "y": float(p[1]), "z": float(p[2])}


# === RESUME (Story 11.2) ===

const DEFAULT_RESUME_SCENE := "res://scenes/MainTavern.tscn"   # its PlayerSpawnPoint is the New Game start
const WARN_SCENE_NOT_FOUND := "[SaveSystem] warn: saved scene not found, falling back to default spawn"

## Where a loaded save resumes. A saved scene that is empty, missing, or not a player scene (no player_scene group
## on its root: the main menu, the hex map) goes to the tavern's spawn point; the saved spot is dropped then, as it
## belongs to another scene. Pure, so the failsafe suite can walk the table: {scene, keep_spawn, warning}.
static func resume_target_for(saved: String, exists: bool, is_player: bool) -> Dictionary:
	if saved == "":
		return {"scene": DEFAULT_RESUME_SCENE, "keep_spawn": false, "warning": ""}
	if not exists:
		return {"scene": DEFAULT_RESUME_SCENE, "keep_spawn": false, "warning": WARN_SCENE_NOT_FOUND}
	if not is_player:
		return {"scene": DEFAULT_RESUME_SCENE, "keep_spawn": false,
			"warning": "[SaveSystem] warn: saved scene is not a player scene (%s), falling back to default spawn" % saved}
	return {"scene": saved, "keep_spawn": true, "warning": ""}


## True when the scene file's root is in the player_scene group (read from the PackedScene, not instanced).
static func is_player_scene(path: String) -> bool:
	if not (path.ends_with(".tscn") or path.ends_with(".scn")) or not ResourceLoader.exists(path):
		return false
	var ps = load(path)
	if not (ps is PackedScene):
		return false
	var st: SceneState = (ps as PackedScene).get_state()
	return st.get_node_count() > 0 and st.get_node_groups(0).has("player_scene")


## The scene Continue and the pause menu's Load change to after load_game(): the saved scene, or the tavern (with
## the warning, and PlayerManager's pending spot dropped).
func resume_scene() -> String:
	var saved: String = GameManager.saved_player_scene
	var exists := saved != "" and ResourceLoader.exists(saved)
	var t := resume_target_for(saved, exists, exists and is_player_scene(saved))
	if t.warning != "":
		push_warning(t.warning)
	if not t.keep_spawn:
		PlayerManager.clear_pending_spawn()
	return t.scene


func _max_backups() -> int:
	return maxi(1, int(DataManager.get_config("max_backup_files", 3)))


# === CODEX (eternal cross-run persistence) ===

func _load_codex():
	if FileAccess.file_exists(codex_path):
		codex_data = _read_json_file(codex_path)
		if codex_data.is_empty():
			codex_data = _default_codex()
		print("[SaveSystem] Codex loaded: ", codex_data.keys().size(), " keys")
		# In memory only: the codex file is rewritten with the next record, not on load.
		var renamed := rename_classes(codex_data)
		if renamed > 0:
			print("[SaveSystem] Migrated codex: %d retired class record(s) renamed (Cleric -> Healer)" % renamed)
	else:
		codex_data = _default_codex()
		_save_codex()
		print("[SaveSystem] Codex created")

func _save_codex() -> bool:
	return _write_file_atomic(codex_path, codex_data)

func _default_codex() -> Dictionary:
	return {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"fallen_heroes": [],
		"guild_achievements": [],
		"artifacts_found": [],
		"guild_history": [],   # one entry per run's end (Story 13.4: a fall; Epics 21/22 add The Reading's)
		"total_runs": 0,
		"best_day_reached": 0,
		"total_gold_earned": 0,
		"total_missions_completed": 0,
		"tarot_unlocked": [],   # Story 17.1: the Tarot cards unlocked in play, every run (card ids, append-only)
		"tarot_unlock_context": {},   # Story 17.1: card id -> {adventurer, event, trigger, day, run}: the Codex page's line
	}

## Story 18.3 review P5: every new run counts itself in codex.dat (`runs_started`, one codex write at its first save), so
## a Prior artefact's `run` is the run it was found in, whether that run ends in a fall, a New Game or the demo's end
## (`total_runs` grows only at a fall). An older codex starts the count after its falls.
func count_run_started() -> void:
	codex_data["runs_started"] = maxi(_codex_int("runs_started"), _codex_int("total_runs")) + 1
	_save_codex()

## The run this session plays (pure): codex `runs_started` when a run was counted, else the run after the last fall.
static func current_run_number(codex: Dictionary) -> int:
	var started = codex.get("runs_started")
	if (started is int or started is float) and int(started) > 0:
		return int(started)
	var falls = codex.get("total_runs")
	return (int(falls) if (falls is int or falls is float) else 0) + 1

func _codex_int(key: String) -> int:
	var v = codex_data.get(key)
	return int(v) if (v is int or v is float) else 0

func get_codex(key: String, fallback = null):
	return codex_data.get(key, fallback)

func set_codex(key: String, value) -> void:
	codex_data[key] = value

func save_codex() -> bool:
	return _save_codex()

## Story 4.2 review P10 (pure): a codex entry is this adventurer when the id, the name and the hire day all match (a
## saved 3.0 is 3; a missing hire day is -1 on both sides).
static func same_fallen_hero(existing, adventurer: Dictionary) -> bool:
	if not (existing is Dictionary):
		return false
	var num := func(v, fallback): return float(v) if (v is int or v is float) else fallback
	var a = existing.get("id")
	var b = adventurer.get("id")
	var same_id: bool = num.call(a, -2.0) == num.call(b, -3.0) if ((a is int or a is float) and (b is int or b is float)) \
		else (a != null and typeof(a) == typeof(b) and a == b)
	return same_id and str(existing.get("name", "")) == str(adventurer.get("name", "Unknown")) \
		and num.call(existing.get("hire_day"), -1.0) == num.call(adventurer.get("hire_day"), -1.0)


const FALLEN_RECORDS := preload("res://scripts/legacy/fallen_records.gd")   # Story 19.5: the words of a death's record

## Story 19.5: `context` = {cause: the mission's category, mission_name, level}: how they died, written with the record,
## and the record's line (death_records.json), written here once and never again.
func record_fallen_hero(adventurer: Dictionary, context: Dictionary = {}) -> void:
	# Story 7.1 — the cemetery/memorial record, written at the moment of death (before the
	# reveal panels play) so a crash mid-reveal still leaves the codex correct.
	if not (codex_data.get("fallen_heroes") is Array):
		codex_data["fallen_heroes"] = []   # _load_codex uses the file as it is: an old one may not have the list
	var adv_id = adventurer.get("id", -1)
	# Guard against double-recording the same hero if the death path is ever re-entered. The same hero is the same id,
	# name AND hire day (Story 4.2 review P10): ids restarted at 1 every session before 4.2, so an id alone could
	# belong to a hero of an earlier run, and the new death went unrecorded.
	if adv_id != -1:
		for existing in codex_data["fallen_heroes"]:
			if same_fallen_hero(existing, adventurer):
				return
	var death_day = GameManager.current_day
	var tpl := FALLEN_RECORDS.templates()
	var cause = context.get("cause")
	var entry = {
		"id": adv_id,
		"name": adventurer.get("name", "Unknown"),
		"class": adventurer.get("class", "Unknown"),
		"tarot_card": adventurer.get("tarot_card", ""),
		"hire_day": adventurer.get("hire_day", -1),
		"death_day": death_day,
		"day_fallen": death_day,  # legacy alias for pre-7.1 readers
		"missions_completed": adventurer.get("missions_completed", 0),
		"timestamp": Time.get_unix_time_from_system(),
		"cause_of_death": cause if cause is String and tpl.causes.has(cause) else "unknown",
		"mission_name": context.mission_name if context.get("mission_name") is String else "",
		"run": current_run_number(codex_data),
	}
	if context.get("level") is int or context.get("level") is float:
		entry["level"] = int(context.level)
	var hired = entry["hire_day"]
	if (hired is int or hired is float) and int(hired) >= 1:
		entry["days_served"] = int(death_day) - int(hired)
	entry["context_line"] = FALLEN_RECORDS.context_line(entry, tpl)
	codex_data["fallen_heroes"].append(entry)
	_save_codex()
	print("[SaveSystem] record: fallen %s (%s, Day %d, run %d)" % [entry["name"], entry["cause_of_death"], int(death_day), entry["run"]])

## Story 18.3 (DC-8): `finder` is the adventurer who found it (the loot roll's recipient): its name, id and class are
## written with the find (found_by, found_by_id, found_by_class), so the Codex's Prior Artefacts chapter can say who, and
## link to their entry if they later fell. Every find also records `run` (this run's number: total_runs + 1).
func record_artifact_found(artifact_id: String, finder: Dictionary = {}) -> void:
	# Epic 12 — the artifact-tier loot record. Not attached to an adventurer (they die,
	# retire, age out); the guild's collection of relics is eternal, same as fallen_heroes.
	var def: Dictionary = DataManager.artifacts.get(artifact_id, {})
	var entry = {
		"id": artifact_id,
		"name": def.get("display_name", artifact_id),
		"description": def.get("description", ""),
		"found_day": GameManager.current_day,
		"timestamp": Time.get_unix_time_from_system(),
		"run": current_run_number(codex_data),
	}
	if not finder.is_empty():
		entry["found_by"] = str(finder.get("name", "Unknown"))
		entry["found_by_id"] = finder.get("id", -1)
		entry["found_by_class"] = str(finder.get("class", ""))
		if finder.get("hire_day") is int or finder.get("hire_day") is float:
			entry["found_by_hire_day"] = int(finder.hire_day)   # review P3: an id alone can come back in a later session
	# codex.dat files written before this field existed won't have the key yet — _load_codex()
	# doesn't merge in new _default_codex() keys, it uses the file as-is (same latent gap
	# record_fallen_hero() has for fallen_heroes, just guarding against it explicitly here).
	if not codex_data.has("artifacts_found"):
		codex_data["artifacts_found"] = []
	codex_data["artifacts_found"].append(entry)
	_save_codex()

var tarot_codex_warnings := 0   # Story 17.1: warnings raised this session about junk Tarot keys in codex.dat (one at most)

## Story 17.1 (DA-5): a Tarot card unlocked in play, kept for every run. Its id is appended to `tarot_unlocked` and,
## when there is one, its story (`context`: {adventurer, event, trigger, day, run}, the line the Codex page shows) is
## kept in `tarot_unlock_context`, in ONE codex write; returns whether that write went through. False, and nothing
## written, for "" or a card already there. This is the only writer of the two keys (its one caller is
## GameManager.unlock_tarot_card), and nothing resets them: a New Game and a run's end leave them, only the debug
## delete_codex_file wipes the codex. An older codex.dat has neither key (they are made here); a key that holds
## something else is replaced, the ids that are text kept, with one warning a session.
func record_tarot_unlock(card_id: String, context: Dictionary = {}) -> bool:
	if card_id == "":
		return false
	var junk := false
	var ids: Array = []
	var saved = codex_data.get("tarot_unlocked")
	if saved is Array:
		for id in saved:
			if id is String:
				ids.append(id)
			else:
				junk = true
	elif saved != null:
		junk = true
	if ids.has(card_id):
		return false
	var stories = codex_data.get("tarot_unlock_context")
	if not (stories is Dictionary):
		junk = junk or stories != null
		stories = {}
	if junk and tarot_codex_warnings == 0:
		tarot_codex_warnings = 1
		push_warning("[SaveSystem] fallback: codex.dat's Tarot keys held something else; the card ids that are text are kept")
	ids.append(card_id)
	if not context.is_empty():
		stories[card_id] = context.duplicate(true)
	codex_data["tarot_unlocked"] = ids
	codex_data["tarot_unlock_context"] = stories
	return _save_codex()

## A run's end in codex.dat (Story 13.4): the totals, and `entry` (GameManager.run_summary(): the guild history entry
## the fall screen shows) appended to guild_history with its run number. Epic 21 adds Fame and the heir to the same
## entry. One atomic write.
func record_run_end(entry: Dictionary = {}) -> void:
	var before := {"runs_started": codex_data.get("runs_started"), "total_runs": codex_data.get("total_runs")}
	codex_data["total_runs"] = int(codex_data.get("total_runs", 0)) + 1
	var day := int(entry.get("end_day", GameManager.current_day))
	if day > int(codex_data.get("best_day_reached", 0)):
		codex_data["best_day_reached"] = day
	codex_data["total_gold_earned"] = int(codex_data.get("total_gold_earned", 0)) + int(entry.get("gold_at_end", GameManager.gold))
	codex_data["total_missions_completed"] = int(codex_data.get("total_missions_completed", 0)) \
		+ int(entry.get("missions_completed", GameManager.total_missions_completed))
	if not entry.is_empty():
		var e := entry.duplicate(true)
		e["run"] = codex_data["total_runs"]
		e["run_started"] = current_run_number(before)   # Story 19.5: the run's own number, as its fallen's records hold it
		if not (codex_data.get("guild_history") is Array):
			codex_data["guild_history"] = []   # a codex.dat from before Story 13.4
		codex_data["guild_history"].append(e)
	_save_codex()


# === SCHEMA MIGRATION ===

func _migrate_save_data(data: Dictionary) -> Dictionary:
	# A junk or missing version reads as 0 (Story 11.2: int(null) would abort the load).
	var v = data.get("schema_version", 0)
	var version: int = int(v) if (v is int or v is float) else 0

	if version == CURRENT_SCHEMA_VERSION:
		return data

	if version > CURRENT_SCHEMA_VERSION:
		# Story 11.2: a save from a newer build loads best-effort; load_save_data() ignores the keys it doesn't know.
		print("[SaveSystem] Save schema v", version, " is newer than this build (v", CURRENT_SCHEMA_VERSION, "): loading known fields")
		return data

	print("[SaveSystem] Migrating save from schema v", version, " to v", CURRENT_SCHEMA_VERSION)

	if version < 1:
		data["schema_version"] = 1
		print("[SaveSystem] v0 -> v1: added schema_version")

	if version < 2:
		var renamed := rename_classes(data)
		data["schema_version"] = 2
		print("[SaveSystem] v1 -> v2: %d Cleric record(s) renamed to Healer" % renamed)

	return data


## Renames retired classes (RENAMED_CLASSES) in every "class" / "adventurer_class" value found anywhere
## in `data` (roster, recruits, mission entries and parties, reports, codex heroes). Returns the count.
static func rename_classes(data) -> int:
	var n := 0
	if data is Dictionary:
		for key in data:
			var v = data[key]
			if (key == "class" or key == "adventurer_class") and v is String and RENAMED_CLASSES.has(v):
				data[key] = RENAMED_CLASSES[v]
				n += 1
			elif v is Dictionary or v is Array:
				n += rename_classes(v)
	elif data is Array:
		for v in data:
			if v is Dictionary or v is Array:
				n += rename_classes(v)
	return n


# === ATOMIC FILE I/O ===

## Writes `data` to `filepath` through a .tmp file, then commits it (_commit_tmp). Story 11.3: on any failure the
## tmp file is removed, the old file (and every backup) stays as it was, and this returns false. `rotate` (the save,
## not the codex): the replaced save becomes .backup1.
func _write_file_atomic(filepath: String, data: Dictionary, rotate := false) -> bool:
	var tmp_path := filepath + ".tmp"
	var json_string: String = JSON.stringify(data, "\t")
	# Review P11 (verified in 4.4.1): a NAN or INF value is written as a bare nan / inf, which JSON can't read back.
	if JSON.new().parse(json_string) != OK:
		push_error("[SaveSystem] error: %s would not read back (a NaN or INF value?); the old file is kept" % filepath.get_file())
		return false

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		print("[SaveSystem] Cannot open tmp file: ", tmp_path, " (error ", FileAccess.get_open_error(), ")")
		return false
	file.store_string(json_string)
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		print("[SaveSystem] Write failed: ", tmp_path, " (error ", write_err, "); the old file is kept")
		DirAccess.remove_absolute(tmp_path)
		return false
	return _commit_tmp(tmp_path, filepath, json_string.to_utf8_buffer().size(), rotate)


## Story 11.3 (review P3, P6): moves a written tmp file into place, undoably. The tmp file must hold exactly
## `expected` bytes (a full disk writes short); the old file steps aside as .prev; the tmp file moves in (if it
## can't, .prev moves back); only then does .prev become .backup1 (`rotate`) or go. Every failure removes the tmp
## file and leaves the old file and every backup as they were. Nothing is renamed before the folder opens.
func _commit_tmp(tmp_path: String, filepath: String, expected: int, rotate := false) -> bool:
	if not written_size_ok(tmp_path, expected):
		print("[SaveSystem] Write not confirmed: ", tmp_path, " (not the ", expected, " bytes written); the old file is kept")
		DirAccess.remove_absolute(tmp_path)
		return false
	# The file's own folder (Story 11.2: save_path may point below user://; renaming in user:// itself would hit
	# the player's save instead).
	var dir := DirAccess.open(filepath.get_base_dir())
	if dir == null:
		print("[SaveSystem] Cannot open ", filepath.get_base_dir(), " for the swap; the old file is kept")
		DirAccess.remove_absolute(tmp_path)
		return false
	var fname := filepath.get_file()
	var prev_fname := fname + ".prev"
	var tmp_fname := tmp_path.get_file()
	var had_old := dir.file_exists(fname)
	if had_old:
		if dir.file_exists(prev_fname):
			dir.remove(prev_fname)   # left by an interrupted swap; the file itself is intact
		var err := dir.rename(fname, prev_fname)
		if err != OK:
			print("[SaveSystem] Cannot move the old file aside (error ", err, "); it is kept")
			dir.remove(tmp_fname)
			return false
	var err_in: Error = ERR_FILE_CANT_WRITE if debug_fail_commit == "swap" else dir.rename(tmp_fname, fname)
	if err_in != OK:
		print("[SaveSystem] Cannot move the new file in (error ", err_in, "); the old file is put back")
		if had_old:
			dir.rename(prev_fname, fname)
		dir.remove(tmp_fname)
		return false
	if had_old:
		if rotate:
			_rotate_backups(filepath, filepath + ".prev")
		else:
			dir.remove(prev_fname)
	return true

## Story 11.3: true when the file at `path` holds exactly `expected` bytes (a short write or a missing file: false).
static func written_size_ok(path: String, expected: int) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	f.close()
	return n == expected

func _read_json_file(filepath: String) -> Dictionary:
	if not FileAccess.file_exists(filepath):
		return {}

	var file = FileAccess.open(filepath, FileAccess.READ)
	if file == null:
		print("[SaveSystem] Cannot open: ", filepath, " error: ", FileAccess.get_open_error())
		return {}

	var json_text = file.get_as_text()
	file.close()

	if json_text.is_empty():
		return {}

	var json = JSON.new()
	var parse_result = json.parse(json_text)

	if parse_result != OK:
		print("[SaveSystem] JSON parse error in ", filepath, " line ", json.get_error_line(), ": ", json.get_error_message())
		return {}

	if not json.data is Dictionary:
		print("[SaveSystem] Parsed data is not Dictionary in: ", filepath)
		return {}

	return json.data


# === BACKUP SYSTEM ===

## Shifts every backup one down (the oldest drops off) and moves the replaced save (`prev_path`) in as .backup1:
## a rename, so the save is never copied. Runs after the new save is in place (review P3). Story 11.3: the old
## loop deleted .backup3 instead of moving .backup2 into it, so only two backups were ever kept.
func _rotate_backups(filepath: String, prev_path: String) -> void:
	var n := _max_backups()
	var oldest := filepath + ".backup" + str(n)
	if FileAccess.file_exists(oldest):
		DirAccess.remove_absolute(oldest)
	for i in range(n - 1, 0, -1):
		var b := filepath + ".backup" + str(i)
		if FileAccess.file_exists(b):
			DirAccess.rename_absolute(b, filepath + ".backup" + str(i + 1))
	if DirAccess.rename_absolute(prev_path, filepath + ".backup1") != OK:
		print("[SaveSystem] Could not keep the previous save as .backup1")

func restore_from_backup(backup_number: int = 1) -> bool:
	var backup_path = save_path + ".backup" + str(backup_number)

	if not FileAccess.file_exists(backup_path):
		print("[SaveSystem] Backup not found: ", backup_path)
		return false

	DirAccess.copy_absolute(backup_path, save_path)
	print("[SaveSystem] Restored from backup: ", backup_path)

	return not load_game().is_empty()


# === VALIDATION ===

func _validate_save_data(data: Dictionary) -> bool:
	var required_fields = ["current_day", "gold", "beer_stock", "adventurers"]

	for field in required_fields:
		if not data.has(field):
			print("[SaveSystem] Missing field: ", field)
			return false

	if not (data["current_day"] is int or data["current_day"] is float):
		print("[SaveSystem] current_day not numeric")
		return false

	if int(data["current_day"]) < 1:
		print("[SaveSystem] Invalid day: ", data["current_day"])
		return false

	if not (data["gold"] is int or data["gold"] is float):
		print("[SaveSystem] gold not numeric")
		return false

	if not data["adventurers"] is Array:
		print("[SaveSystem] adventurers not Array")
		return false

	return true


# === UTILITY ===

## Story 11.2: a backup counts (load_game() falls back to it when the main file is missing or broken).
func has_save_file() -> bool:
	if slot_fallen():   # Story 13.4 review P3
		return false
	if FileAccess.file_exists(save_path):
		return true
	for i in range(1, _max_backups() + 1):
		if FileAccess.file_exists(save_path + ".backup" + str(i)):
			return true
	return false

func get_save_info() -> Dictionary:
	if not has_save_file():
		return {}

	var save_data = _read_json_file(save_path)
	if save_data.is_empty():
		return {}

	return {
		"day": save_data.get("current_day", 1),
		"gold": save_data.get("gold", 0),
		"adventurers": save_data.get("adventurers", []).size(),
		"save_date": save_data.get("save_date_string", "Unknown"),
		"save_type": save_data.get("save_type", "manual_save"),
		"playtime": save_data.get("total_playtime", 0),
		"schema_version": save_data.get("schema_version", 0),
	}

func _calculate_playtime() -> float:
	return (GameManager.current_day - 1) * 60.0

func delete_save_file() -> bool:
	if has_save_file():
		DirAccess.remove_absolute(save_path)
		print("[SaveSystem] Save file deleted")
		return true
	return false

func delete_codex_file() -> bool:
	if FileAccess.file_exists(codex_path):
		DirAccess.remove_absolute(codex_path)
		codex_data = _default_codex()
		print("[SaveSystem] Codex file deleted")
		return true
	return false

func get_available_backups() -> Array:
	var max_backups = int(DataManager.get_config("max_backup_files", 3))
	var backups = []
	for i in range(1, max_backups + 1):
		var backup_path = save_path + ".backup" + str(i)
		if FileAccess.file_exists(backup_path):
			var backup_data = _read_json_file(backup_path)
			if not backup_data.is_empty():
				backups.append({
					"number": i,
					"day": backup_data.get("current_day", 1),
					"date": backup_data.get("save_date_string", "Unknown"),
					"path": backup_path
				})
	return backups


# === DEBUG ===

func print_save_debug():
	print("=== SAVE SYSTEM DEBUG ===")
	print("Save file exists: ", has_save_file())
	print("Codex file exists: ", FileAccess.file_exists(codex_path))
	print("Save in progress: ", save_in_progress)
	print("Schema version: ", CURRENT_SCHEMA_VERSION)
	print("Available backups: ", get_available_backups().size())

	if has_save_file():
		var info = get_save_info()
		print("Save - Day: ", info.get("day"), ", Gold: ", info.get("gold"), ", Schema: ", info.get("schema_version"))

	print("Codex: ", codex_data)
	print("========================")

func force_save():
	print("[SaveSystem] DEBUG force save")
	save_game_state("debug_save")

func export_save_data() -> String:
	if not has_save_file():
		return "No save file found"

	var save_data = _read_json_file(save_path)
	return JSON.stringify(save_data, "\t")
