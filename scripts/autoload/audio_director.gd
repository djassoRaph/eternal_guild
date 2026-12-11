# audio_director.gd — AudioDirector (autoload, after SfxManager): the game's sound beyond the one-shots.
# - Story 24.1, the hall's ambience: five looping layers on the Ambient bus (room tone, the fire, the patrons' murmur,
#   the weather through the walls, the pillar's hum), each at the level audio_rules.gd reads from audio_mix, slewed
#   linearly in dB over audio_mix.fade_seconds. A layer at the floor is stopped; it starts again from the floor.
# - Story 24.2, the music: two players (A/B) on the Music bus; a change of track crossfades at equal power over
#   music_crossfade_seconds (a change mid-crossfade starts from the levels as they are; the same track asked again
#   goes on playing). The track comes from the context (menu, exterior, the hall by the clock's phase; fallen and none
#   are silence); the Bard's song ducks it; the briefing's "open" holds it on the reveal track until its "close".
# - Story 24.3, the reveal (GameBus.reveal_beat, in the hall only): the open cue; each outcome's cue; the death beat
#   (the bed down to near-silence, the sting, a held hollow tone; the next beat ends the tone and the bed comes back
#   after a silence); at the close the new day's cue, then the phase's bed. The new day's cue once a morning, also on
#   a morning with no briefing (GameBus.day_phase_changed "morning"). Timed steps wait in a small timeline.
# - Every POLL_SECONDS it reads the scene: its context (audio_mix.scene_contexts), the fire's fuel, who sits and talks,
#   the clock's phase (GameManager.day_clock_phase(): one clock), whether the Bard plays, the day.
# - PROCESS_MODE_ALWAYS: a dialogue or the Codex don't cut the sound. The buses are the player's.
# - The Esc menu holds the music (2026-12-11, Raphael: "On pause music must stop"): while a node of the group
#   "pause_menu" (pause_menu.gd, the hall's and outside's) is visible, the music players are paused where they are
#   and their levels don't move; they resume from there when it closes. The ambience goes on.
# - Tests: set_manual(true) (never polls the scene, hears no signal), feed(inputs), tick(delta), state(), mix_override.
# - No level, time or sound file is written here: they come from audio_mix and the manifest (the floor,
#   audio_rules.SILENT_DB, aside).
extends Node

const Rules := preload("res://scripts/audio/audio_rules.gd")
const Manifest := preload("res://scripts/audio/sound_manifest.gd")
const LAYERS := {"amb_room_tone": "room_tone", "amb_fire": "fire", "amb_murmur": "murmur", "amb_weather": "weather",
	"amb_pillar_hum": "pillar_hum"}   # manifest key -> its name in the log
const TONE := "death_tone"           # the death beat's held tone: a layer of its own (its key from audio_mix.death_tone)
const MUSIC_PLAYERS := ["music_a", "music_b"]
const CUE_PLAYERS := ["cue_a", "cue_b", "cue_c"]
const POLL_SECONDS := 0.25
const AT_ONCE := 1e9                 # a rate for a move of no time
const SOON := 1e-6                   # a timeline step this close is due
const LOG_KEEP := 40

var mix_override = null      # tests: an audio_mix used instead of the config's
var log_lines: Array = []    # the last [Audio] lines
var cue_log: Array = []      # the last cues played: {key, path, db}
var warnings := 0            # how many warnings this director has given

var _manual := false
var _inputs := {"context": "none", "fuel": 0.0, "seated": 0, "phase": "", "bard": false, "day": 0, "briefing_pending": false}
var _weather := ""           # set_weather(); "" = audio_mix.weather
var _context := "none"
var _fade := 0.0
var _layers := {}            # key -> {player, path, target, from, t, fade, on} (the five ambience layers and TONE)
var _music: Array = []       # the two music players: {player, key, theta, target, rate, on}; level = sin(theta)
var _music_key := ""         # the track asked for ("" = silence)
var _music_full := Rules.SILENT_DB   # audio_mix.music_db, once a track is asked for
var _duck := 0.0             # the Bard's duck now (dB under the bed's level), moving to _duck_to
var _duck_to := 0.0
var _duck_rate := 0.0
var _bed_drop := 0.0         # the death beat's drop of the bed now (dB), moving to _drop_to
var _drop_to := 0.0
var _drop_rate := 0.0
var _reveal_active := false
var _after_death := false    # the last report was a death: its tone is up
var _timeline: Array = []    # {t: seconds left, do: "bed_back" | "new_day" | "phase_bed"}
var _cues: Array = []
var _cue_next := 0
var _last_cue: AudioStreamPlayer = null
var _new_day_for := -1       # the day whose new-day cue has played
var _warned := {}
var _poll := 0.0
var _held := false           # the music paused while the Esc menu is up (hold_music)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in LAYERS:
		_add_layer(key, Manifest.stream(key), Manifest.bus_for(key), str(Manifest.entry(key).get("path", "")))
	_add_layer(TONE, null, Manifest.bus_of_kind("cue"), "")
	for player_name in MUSIC_PLAYERS:
		_music.append({"player": _add_player(player_name, Manifest.bus_of_kind("music")), "key": "", "theta": 0.0,
			"target": 0.0, "rate": 0.0, "on": false})
	for player_name in CUE_PLAYERS:
		_cues.append(_add_player(player_name, Manifest.bus_of_kind("cue")))
	var bus := get_node_or_null("/root/GameBus")
	if bus != null and not _manual:
		bus.reveal_beat.connect(reveal_beat)
		bus.day_phase_changed.connect(on_day_phase)


func _add_player(player_name: String, bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = player_name
	p.bus = bus_name
	p.volume_db = Rules.SILENT_DB
	add_child(p)
	return p


func _add_layer(key: String, stream: AudioStream, bus_name: String, path: String) -> void:
	var p := _add_player(key, bus_name)
	p.stream = stream
	_layers[key] = {"player": p, "path": path, "key": "", "target": Rules.SILENT_DB, "from": Rules.SILENT_DB, "t": 0.0,
		"fade": 0.0, "on": false}


func _process(delta: float) -> void:
	if _manual:
		return
	var menu := menu_open()
	if menu != _held:
		hold_music(menu)
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_SECONDS
		_inputs.merge(_read_scene(), true)
		_apply()
	tick(delta)


## The Esc menu is up: a visible node of the group "pause_menu" (pause_menu.gd joins it in _ready).
func menu_open() -> bool:
	for n in get_tree().get_nodes_in_group("pause_menu"):
		if n.get("visible") == true:
			return true
	return false


## Pause (on) or resume (off) the music players where they are; while held their levels don't move (tick) and a
## track started meanwhile starts paused. The ambience and the cues are not held.
func hold_music(on: bool) -> void:
	if on == _held:
		return
	_held = on
	for m in _music:
		m["player"].stream_paused = on
	_log("[Audio] music held (pause menu)" if on else "[Audio] music resumed")


## Tests: on = never read the scene, hear no signal; the inputs come from feed(). Set it before adding the node.
func set_manual(on: bool) -> void:
	_manual = on


## Tests: some of {context, fuel, seated, phase, bard, day, briefing_pending}; the targets follow at once (apply
## false: as a scene would change between two polls).
func feed(inputs: Dictionary, apply := true) -> void:
	_inputs.merge(inputs, true)
	if apply:
		_apply()


## The weather heard through the walls ("none", "rain", "wind"; "" = audio_mix.weather).
func set_weather(weather_name: String) -> void:
	_weather = weather_name
	_apply()


## The briefing's beats (GameBus.reveal_beat; RV-5: only in the hall).
func reveal_beat(beat: String, detail: Dictionary = {}) -> void:
	if _context != "tavern" or _layers.is_empty():
		return
	var mix := _mix()
	var warn: Array = []
	match beat:
		"open":
			_timeline.clear()
			_after_death = false
			_bed_to(0.0, 0.0)
			_reveal_active = true
			_music_full = Rules.level(mix, "music_db", warn)
			_music_to(Rules.music_key_for(_context, "", true, mix, warn), Rules.seconds_of(mix, "reveal_in_seconds", warn), true)
			_play_cue(Rules.cue_key(mix, "open", warn), mix, warn)
		"report":
			_on_report(detail, mix, warn)
		"close":
			_on_close(detail.get("aborted") == true, mix, warn)
	for line in warn:
		_warn_once(line)


## The clock's "morning" (GameBus.day_phase_changed): the new day's cue when no briefing waits (one is told at its
## close); once a morning.
func on_day_phase(phase: String) -> void:
	if phase != "morning" or _context != "tavern":
		return
	if not _briefing_pending():
		var warn: Array = []
		_new_day_cue(_mix(), warn)
		for line in warn:
			_warn_once(line)


func _on_report(detail: Dictionary, mix: Dictionary, warn: Array) -> void:
	var outcome := Rules.outcome_for(str(detail.get("type", "")), str(detail.get("fate", "")), detail.get("success") == true)
	if outcome == "dead":
		_timeline = _timeline.filter(func(a): return a["do"] != "bed_back")
		_play_cue(Rules.cue_key(mix, "dead", warn), mix, warn)
		_bed_to(Rules.level(mix, "death_bed_db", warn) - _music_full, Rules.seconds_of(mix, "death_fade_seconds", warn))
		var key := Rules.key_of(mix, "death_tone", warn)
		var tone: Dictionary = _layers[TONE]
		if key != "" and tone["key"] != key:
			tone["player"].stream = Manifest.stream(key)
			tone["key"] = key
			tone["path"] = str(Manifest.entry(key).get("path", ""))
		_set_target(TONE, Rules.level(mix, "death_tone_db", warn), "held", Rules.seconds_of(mix, "death_tone_in_seconds", warn), "reveal")
		_after_death = true
		return
	if _after_death:
		_schedule(_end_death(mix, warn), "bed_back")
	if outcome != "":
		_play_cue(Rules.cue_key(mix, outcome, warn), mix, warn)


## The tone out over death_tone_out_seconds; returns when the quiet after it ends (the bed may come back then).
func _end_death(mix: Dictionary, warn: Array) -> float:
	var out := Rules.seconds_of(mix, "death_tone_out_seconds", warn)
	_set_target(TONE, Rules.SILENT_DB, "the next beat", out, "reveal")
	_after_death = false
	return out + Rules.seconds_of(mix, "death_silence_seconds", warn)


func _on_close(aborted: bool, mix: Dictionary, warn: Array) -> void:
	var gap := _end_death(mix, warn) if _after_death else 0.0
	_timeline = _timeline.filter(func(a): return a["do"] != "bed_back")
	if aborted:
		_bed_to(0.0, Rules.seconds_of(mix, "music_crossfade_seconds", warn))
		_reveal_active = false
		_apply()
		return
	_music_to("", Rules.seconds_of(mix, "reveal_out_seconds", warn))   # the reveal's bed out; the hold stays
	_schedule(gap, "new_day")
	_schedule(gap + Rules.seconds_of(mix, "new_day_lead_seconds", warn), "phase_bed")


func _schedule(seconds: float, what: String) -> void:
	_timeline.append({"t": seconds, "do": what})


func _run(what: String) -> void:
	var mix := _mix()
	var warn: Array = []
	match what:
		"bed_back":
			_bed_to(0.0, Rules.seconds_of(mix, "music_crossfade_seconds", warn))
		"new_day":
			_new_day_cue(mix, warn)
		"phase_bed":
			_bed_to(0.0, 0.0)
			_reveal_active = false
			_apply()
	for line in warn:
		_warn_once(line)


func _new_day_cue(mix: Dictionary, warn: Array) -> void:
	var day := _day_now()
	if day == _new_day_for:
		return
	_new_day_for = day
	_play_cue(Rules.key_of(mix, "new_day_cue", warn), mix, warn)


func _bed_to(drop: float, seconds: float) -> void:
	_drop_rate = absf(drop - _bed_drop) / seconds if seconds > 0.0 else AT_ONCE
	_drop_to = drop


func _play_cue(key: String, mix: Dictionary, warn: Array) -> void:
	if key == "":
		return
	var level := Rules.level(mix, "reveal_cue_db", warn)
	var s := Manifest.stream(key)
	if s == null or level <= Rules.SILENT_DB:
		return
	var p: AudioStreamPlayer = _cues[_cue_next]
	_cue_next = (_cue_next + 1) % _cues.size()
	p.stop()
	p.stream = s
	p.volume_db = level
	if p.is_inside_tree():
		p.play()
	_last_cue = p
	cue_log.append({"key": key, "path": str(Manifest.entry(key).get("path", "")), "db": level})
	if cue_log.size() > LOG_KEEP:
		cue_log.pop_front()
	_log("[Audio] cue: %s at %s dB" % [key, _db_text(level)])


func last_cue_player() -> AudioStreamPlayer:
	return _last_cue


## Moves the timeline, then every playing layer and music player `delta` seconds along; one at the floor with nowhere
## to go stops.
func tick(delta: float) -> void:
	if not _timeline.is_empty():
		var due: Array = []
		for a in _timeline:
			a["t"] -= delta
			if a["t"] <= SOON:
				due.append(a)
		for a in due:
			_timeline.erase(a)
			_run(a["do"])
	for key in _layers:
		var l: Dictionary = _layers[key]
		if not l["on"]:
			continue
		l["t"] += delta
		var v: float = Rules.faded(l["from"], l["target"], l["t"], l["fade"])
		l["player"].volume_db = v
		if v <= Rules.SILENT_DB and l["target"] <= Rules.SILENT_DB:
			l["player"].stop()
			l["on"] = false
	_duck = move_toward(_duck, _duck_to, _duck_rate * delta)
	_bed_drop = move_toward(_bed_drop, _drop_to, _drop_rate * delta)
	for m in _music:
		if not m["on"] or _held:
			continue
		m["theta"] = move_toward(m["theta"], m["target"], m["rate"] * delta)
		var p: AudioStreamPlayer = m["player"]
		p.volume_db = Rules.SILENT_DB if m["theta"] <= 0.0 else _music_full + _duck + _bed_drop + Rules.music_gain_db(m["theta"])
		if m["theta"] <= 0.0 and m["target"] <= 0.0:
			p.stop()
			m["on"] = false


func player_for(key: String) -> AudioStreamPlayer:
	if _layers.has(key):
		return _layers[key]["player"]
	for m in _music:
		if m["player"].name == key:
			return m["player"]
	return null


## What the director has asked for: the context, the phase; per layer (the ambience and the death tone) its key, file,
## bus, target and level and whether it is on; the music (the track asked for, the reveal's hold, the duck, each
## player); the reveal (open, after a death, the bed's drop, the timeline). Headless runs have no real playback:
## this is what tests read.
func state() -> Dictionary:
	var layers := {}
	for key in _layers:
		var l: Dictionary = _layers[key]
		layers[key] = {"key": key, "stream": l["path"], "bus": str(l["player"].bus), "target_db": l["target"],
			"volume_db": l["player"].volume_db, "playing": l["on"]}
	var players: Array = []
	for m in _music:
		var p: AudioStreamPlayer = m["player"]
		players.append({"name": str(p.name), "key": m["key"], "bus": str(p.bus), "volume_db": p.volume_db, "playing": m["on"],
			"theta": m["theta"], "paused": p.stream_paused, "position": p.get_playback_position() if m["on"] and p.is_inside_tree() else 0.0})
	return {"context": _context, "phase": str(_inputs.get("phase", "")), "manual": _manual, "inputs": _inputs.duplicate(),
		"layers": layers, "music": {"key": _music_key, "reveal": _reveal_active, "duck": _duck, "held": _held, "players": players},
		"reveal": {"active": _reveal_active, "after_death": _after_death, "bed_drop": _bed_drop,
			"timeline": _timeline.map(func(a): return a["do"]), "new_day_for": _new_day_for}}


func _mix() -> Dictionary:
	if mix_override is Dictionary:
		return mix_override
	var dm := get_node_or_null("/root/DataManager")
	var m = dm.get_config("audio_mix", {}) if dm != null else {}
	return m if m is Dictionary else {}


func _gm() -> Node:
	return get_node_or_null("/root/GameManager")


func _day_now() -> int:
	var gm := _gm()
	if not _manual and gm != null and gm.has_method("get_day"):
		return int(gm.get_day())
	return int(_inputs.get("day", 0))


func _briefing_pending() -> bool:
	var gm := _gm()
	if not _manual and gm != null:
		return gm.get("has_pending_briefing") == true
	return _inputs.get("briefing_pending") == true


func _read_scene() -> Dictionary:
	var scene := get_tree().current_scene
	var gm := _gm()
	var path := scene.scene_file_path if scene != null else ""
	var out := {"context": Rules.context_for(path, gm != null and gm.get("game_over_active") == true, _mix()), "seated": 0,
		"bard": Rules.bard_ducks(gm)}
	if gm != null:
		if gm.has_method("get_fireplace_fuel"):
			out["fuel"] = float(gm.get_fireplace_fuel())
		if gm.has_method("day_clock_phase"):
			out["phase"] = str(gm.day_clock_phase())
	if Rules.ambience_on(out["context"]) and scene != null:
		out["seated"] = Rules.seated_count(get_tree().get_nodes_in_group("patrons"), scene.get_node_or_null("HallPresence"))
	return out


func _apply() -> void:
	if _layers.is_empty():
		return
	var mix := _mix()
	var warn: Array = []
	var ctx := str(_inputs.get("context", "none"))
	if ctx != _context:
		_log("[Audio] context: %s -> %s" % [_context, ctx])
		_context = ctx
		_timeline.clear()           # a reveal doesn't follow anyone out of the hall
		_reveal_active = false
		_after_death = false
		_bed_to(0.0, 0.0)
	if Rules.ambience_on(ctx):
		if mix.is_empty():
			warn.append("[Audio] game_config.json has no audio_mix: the hall stays silent")
		_fade = Rules.fade_seconds(mix, warn)
		var fuel := float(_inputs.get("fuel", 0.0))
		var seated := int(_inputs.get("seated", 0))
		var weather := _weather if _weather != "" else Rules.weather_of(mix)
		_set_target("amb_room_tone", Rules.level(mix, "room_tone_db", warn), "on")
		_set_target("amb_fire", Rules.fire_db(fuel, mix, warn), Rules.fire_band(fuel))
		_set_target("amb_murmur", Rules.murmur_db(seated, mix, warn), "%d seated" % seated)
		_set_target("amb_weather", Rules.weather_db(weather, mix, warn), weather)
		_set_target("amb_pillar_hum", Rules.level(mix, "pillar_hum_db", warn), "on")
	else:
		_fade = Rules.fade_seconds(mix, [])
		for key in _layers:
			_set_target(key, Rules.SILENT_DB, "outside the hall")
	_apply_music(mix, ctx, warn)
	for line in warn:
		_warn_once(line)


func _apply_music(mix: Dictionary, ctx: String, warn: Array) -> void:
	var duck_to := Rules.bard_duck_db(mix, warn) if _inputs.get("bard", false) == true else 0.0
	if duck_to != _duck_to:
		var cross := Rules.seconds_of(mix, "music_crossfade_seconds", warn)
		_duck_rate = absf(duck_to - _duck) / cross if cross > 0.0 else AT_ONCE
		_duck_to = duck_to
	if _reveal_active:
		return   # the reveal holds the music until its close
	var key := Rules.music_key_for(ctx, str(_inputs.get("phase", "")), false, mix, warn)
	if key != "":
		_music_full = Rules.level(mix, "music_db", warn)
		if _music_full <= Rules.SILENT_DB:
			key = ""
	if key != _music_key:
		_music_to(key, Rules.seconds_of(mix, "music_crossfade_seconds", warn))


## Crossfades to `key` ("" = silence) over `seconds`. The player already playing it (on its way out) turns back;
## otherwise the quieter player takes it from its start (restart: always so, the reveal's track). Every other player
## fades out from where it is: no level jumps up.
func _music_to(key: String, seconds: float, restart := false) -> void:
	if key == _music_key and not restart:
		return
	var rate := (PI / 2.0) / seconds if seconds > 0.0 else AT_ONCE
	var inc := -1
	if key != "" and not restart:
		for i in _music.size():
			if _music[i]["on"] and _music[i]["key"] == key:
				inc = i
	if key != "" and inc < 0:
		inc = 0 if _music[0]["theta"] <= _music[1]["theta"] else 1
		var m: Dictionary = _music[inc]
		var p: AudioStreamPlayer = m["player"]
		p.stop()
		p.stream = Manifest.stream(key)
		m["key"] = key
		m["theta"] = 0.0
		m["on"] = p.stream != null
		if m["on"]:
			p.volume_db = Rules.SILENT_DB
			if p.is_inside_tree():
				p.play(0.0)
			p.stream_paused = _held
	for i in _music.size():
		_music[i]["target"] = PI / 2.0 if i == inc else 0.0
		_music[i]["rate"] = rate
	_log("[Audio] music: %s -> %s (%.1f s)" % [_music_key if _music_key != "" else "silence", key if key != "" else "silence", seconds])
	_music_key = key


## A layer's new target (fade: its time, else the ambience's fade_seconds).
func _set_target(key: String, db: float, why: String, fade := -1.0, what := "ambience") -> void:
	var l: Dictionary = _layers[key]
	var p: AudioStreamPlayer = l["player"]
	if p.stream == null:
		db = Rules.SILENT_DB   # nothing to play (the loader has warned)
	if is_equal_approx(db, l["target"]):
		return
	l["from"] = p.volume_db if l["on"] else Rules.SILENT_DB
	l["target"] = db
	l["t"] = 0.0
	l["fade"] = fade if fade >= 0.0 else _fade
	if db > Rules.SILENT_DB and not l["on"]:
		p.volume_db = Rules.SILENT_DB
		l["on"] = true
		if p.is_inside_tree():
			p.play()
	_log("[Audio] %s: %s %s -> %s dB" % [what, LAYERS.get(key, key), why, _db_text(db)])


## -14 -> "-14", -14.5 -> "-14.5".
static func _db_text(db: float) -> String:
	return str(int(db)) if db == floorf(db) else String.num(db, 1)


func _log(line: String) -> void:
	print(line)
	log_lines.append(line)
	if log_lines.size() > LOG_KEEP:
		log_lines.pop_front()


func _warn_once(line: String) -> void:
	if _warned.has(line):
		return
	_warned[line] = true
	warnings += 1
	push_warning(line)
