# audio_rules.gd — what the hall should sound like, as pure statics (Story 24.1; 24.2 and 24.3 add theirs here).
# Every level and time comes from game_config.json › audio_mix (`mix`): a missing key turns its layer off and appends
# one text naming the key to `warn` (AudioDirector warns once per text). The only number in here is the floor.
# Loaded by path, no class_name.
extends RefCounted

const SILENT_DB := -80.0
const HEARTH_PATH := "res://scripts/game/hearth.gd"
const PATRON_PATH := "res://scripts/npcs/RealisticPatron.gd"
const TAVERN_LIGHT_PATH := "res://scripts/game/tavern_lighting.gd"   # its PHASE_ALIASES only (24.2)
const SEATED_STATES := ["SEATED", "WAITING_SERVICE", "DRINKING"]   # a patron at a table talks (the murmur)
const AMBIENCE_CONTEXTS := ["tavern", "fallen"]                     # the hall's sound stays when the run ends there (24.2's MU-2)

static var _seated_values = null   # the PatronState values that count, read once from RealisticPatron.gd


## The context a scene is in, from audio_mix.scene_contexts (scene path -> context); a game over in the hall is
## "fallen"; anything else (no scene: the suite, a dev scene) is "none".
static func context_for(scene_path: String, game_over_active: bool, mix: Dictionary) -> String:
	var map = mix.get("scene_contexts", {})
	var ctx := str(map.get(scene_path, "none")) if map is Dictionary and scene_path != "" else "none"
	if ctx == "tavern" and game_over_active:
		return "fallen"
	return ctx


static func ambience_on(context: String) -> bool:
	return context in AMBIENCE_CONTEXTS


## A plain level (room_tone_db, pillar_hum_db).
static func level(mix: Dictionary, key: String, warn: Array = []) -> float:
	var v = mix.get(key)
	if v is float or v is int:
		return float(v)
	warn.append("[Audio] audio_mix.%s is missing: that layer stays off" % key)
	return SILENT_DB


static func fire_band(fuel: float) -> String:
	return str(load(HEARTH_PATH).band_for(fuel))


## The fire by the hearth's band (out, dying, low, high).
static func fire_db(fuel: float, mix: Dictionary, warn: Array = []) -> float:
	var band := fire_band(fuel)
	var table = mix.get("fire_db_by_band")
	if table is Dictionary and (table.get(band) is float or table.get(band) is int):
		return float(table[band])
	warn.append("[Audio] audio_mix.fire_db_by_band.%s is missing: the fire stays off" % band)
	return SILENT_DB


## The murmur by how many sit and talk: the list's entry n, the last one for anything above.
static func murmur_db(seated: int, mix: Dictionary, warn: Array = []) -> float:
	var list = mix.get("murmur_db_by_seated")
	if list is Array and not list.is_empty():
		var v = list[clampi(seated, 0, list.size() - 1)]
		if v is float or v is int:
			return float(v)
	warn.append("[Audio] audio_mix.murmur_db_by_seated is missing: the murmur stays off")
	return SILENT_DB


## The weather the config sets ("none" when it doesn't say).
static func weather_of(mix: Dictionary) -> String:
	return str(mix.get("weather", "none"))


## The bleed of the weather through the walls.
static func weather_db(weather: String, mix: Dictionary, warn: Array = []) -> float:
	var table = mix.get("weather_db")
	if table is Dictionary and (table.get(weather) is float or table.get(weather) is int):
		return float(table[weather])
	warn.append("[Audio] audio_mix.weather_db.%s is missing: no weather heard" % weather)
	return SILENT_DB


## How long a level takes to move (0: at once).
static func fade_seconds(mix: Dictionary, warn: Array = []) -> float:
	return seconds_of(mix, "fade_seconds", warn)


## A time from audio_mix (seconds, never below 0); missing: 0 (at once) and a warning naming it.
static func seconds_of(mix: Dictionary, key: String, warn: Array = []) -> float:
	var v = mix.get(key)
	if v is float or v is int:
		return maxf(float(v), 0.0)
	warn.append("[Audio] audio_mix.%s is missing: that move happens at once" % key)
	return 0.0


## How far the Bard's song ducks the bed (24.2, MU-5); missing: no duck and a warning.
static func bard_duck_db(mix: Dictionary, warn: Array = []) -> float:
	var v = mix.get("bard_duck_db")
	if v is float or v is int:
		return minf(float(v), 0.0)
	warn.append("[Audio] audio_mix.bard_duck_db is missing: the bed doesn't duck under the Bard")
	return 0.0


## The level `elapsed` seconds into a move from `from_db` to `to_db` (linear in dB).
static func faded(from_db: float, to_db: float, elapsed: float, fade: float) -> float:
	if fade <= 0.0 or elapsed >= fade:
		return to_db
	return lerpf(from_db, to_db, maxf(elapsed, 0.0) / fade)


## Who sits and talks: patrons whose current_state is seated, waiting for service or drinking (read through
## RealisticPatron.gd's PatronState constants, never its class name), plus the hired sitting in the hall (28.1's
## HallPresence: its seated_count()).
static func seated_count(patrons: Array, hall = null) -> int:
	if _seated_values == null:
		_seated_values = []
		var states = load(PATRON_PATH).get_script_constant_map().get("PatronState", {})
		for name in SEATED_STATES:
			if states.has(name):
				_seated_values.append(states[name])
	var n := 0
	for p in patrons:
		if is_instance_valid(p) and p.get("current_state") != null and p.get("current_state") in _seated_values:
			n += 1
	if hall != null and is_instance_valid(hall) and hall.has_method("seated_count"):
		n += int(hall.seated_count())
	return n


# --- Story 24.2: the music ---------------------------------------------------------------------------------------------

## The track for a context (MU-2, MU-3): the reveal's while one is open; menu and exterior from music_by_context; the
## hall by the phase (music_by_phase; a name it doesn't have through TavernLighting's aliases, "reveal" = late_night;
## still unknown: the day's track and a warning); fallen and none: "" (silence).
static func music_key_for(context: String, phase: String, reveal_active: bool, mix: Dictionary, warn: Array = []) -> String:
	if reveal_active:
		var r := str(mix.get("reveal_music", ""))
		if r == "":
			warn.append("[Audio] audio_mix.reveal_music is missing: no reveal track")
		return r
	if context == "menu" or context == "exterior":
		var by = mix.get("music_by_context")
		if by is Dictionary and str(by.get(context, "")) != "":
			return str(by[context])
		warn.append("[Audio] audio_mix.music_by_context.%s is missing: no music there" % context)
		return ""
	if context != "tavern":
		return ""
	var table = mix.get("music_by_phase")
	if not (table is Dictionary) or table.is_empty():
		warn.append("[Audio] audio_mix.music_by_phase is missing: no music in the hall")
		return ""
	var p := phase
	if not table.has(p):
		p = str(load(TAVERN_LIGHT_PATH).get_script_constant_map().get("PHASE_ALIASES", {}).get(phase, phase))
	if table.has(p):
		return str(table[p])
	warn.append("[Audio] music: unknown phase '%s': the day's track" % phase)
	return str(table.get("day", ""))


## A music player's level in dB under its full level, at angle `theta` (0 silent ... PI/2 full): sin, so the two
## players of a crossfade keep the power (each -3 dB half-way); at 0, the floor.
static func music_gain_db(theta: float) -> float:
	var g := sin(clampf(theta, 0.0, PI / 2.0))
	return maxf(linear_to_db(g), SILENT_DB) if g > 0.0 else SILENT_DB


## Whether the Bard's song ducks the bed now (GameManager.bard_playing_now(); a GameManager without it: no).
static func bard_ducks(gm) -> bool:
	return gm != null and gm.has_method("bard_playing_now") and gm.bard_playing_now() == true


# --- Story 24.3: the reveal ------------------------------------------------------------------------------------------

## What a report sounds like (RV-1): a listener's return nothing (no dice were thrown); dead; wounded; returned: success
## or failed by its dice; an unknown fate nothing.
static func outcome_for(type: String, fate: String, success: bool) -> String:
	if type == "listen":
		return ""
	match fate:
		"dead":
			return "dead"
		"wounded":
			return "wounded"
		"returned":
			return "success" if success else "failed"
	return ""


## A reveal cue's key from audio_mix.reveal_cues (open, success, failed, wounded, dead); missing: "" and a warning.
static func cue_key(mix: Dictionary, cue_name: String, warn: Array = []) -> String:
	var cues = mix.get("reveal_cues")
	if cues is Dictionary and str(cues.get(cue_name, "")) != "":
		return str(cues[cue_name])
	warn.append("[Audio] audio_mix.reveal_cues.%s is missing: that cue stays silent" % cue_name)
	return ""


## A sound key audio_mix names (death_tone, new_day_cue); missing: "" and a warning.
static func key_of(mix: Dictionary, key: String, warn: Array = []) -> String:
	var v := str(mix.get(key, ""))
	if v == "":
		warn.append("[Audio] audio_mix.%s is missing: that sound stays silent" % key)
	return v
