# bard.gd — the hall's side of the travelling Bard (Epic 9, Stories 9.1/9.2). GameManager keeps the visit (bard_visit:
# coming -> waiting -> performing | refused; saved) and rolls it in the morning; this node, added by main_tavern.gd,
# shows it. When today's visit is "coming", the day clock has reached its minute, the hall's phase is one of its open
# hours (day_clock_rules.OPEN_PHASES: day, dusk, evening; TavernLighting's, read live, else the last
# GameBus.day_phase_changed), the run hasn't fallen and nothing holds the hall (a conversation, the briefing, a blocking
# screen, another visitor: a disturbance's or the King's messenger (one visitor at a time, K-20), a card reveal, the
# frozen world), it waits arrival_delay_seconds of that, then the Bard (bard_npc.gd) appears on the porch and walks in
# through the front door to the wait spot; an event banner says he is at the door; the state is "waiting". E opens his
# door title (data/dialogue/bard.dialogue: door_first once a run, then door_N, never the same twice in a row) with a
# bridge kept here; when the box closes: "allow" -> GameManager.allow_bard() and he goes to play (Story 9.2); "refuse"
# -> GameManager.refuse_bard("refused") and he walks out; nothing -> he keeps waiting. Not decided by wait_until (clock
# time, bard_wait_hours), or at late night, he moves on: refuse_bard("timeout"), a leaving line in a bubble, a banner,
# the walk out. Story 9.2: let in, he walks to his perform spot (a bard_perform_point node wins: Story 25.12's corner)
# and plays until the clock's closing hour (the perform clip, the lute in his hands, a sign over his head, his music:
# bard.json's music_path or the code-made placeholder phrase); E there opens one of his songs; at closing he says his
# last line and walks out (he played today: the visit stays "performing"). A load during his visit places him back (at
# the wait spot, or playing at his spot). The night (the visit is no longer today's) takes him away. The content is
# data/narrative/bard.json (DRAFT). No class_name: loaded by path.
extends Node

const NPC_SCRIPT := "res://scripts/npcs/bard_npc.gd"
const DATA_PATH := "res://data/narrative/bard.json"
const Runner := preload("res://scripts/dialogue/dialogue_runner.gd")
const DayClockRules := preload("res://scripts/game/day_clock_rules.gd")
const BardRules := preload("res://scripts/game/bard_rules.gd")
const CHECK_SECONDS := 1.0
const FIRST_FLAG := "bard_first_visit"   # set by door_first (bridge.mark_seen) and when its first line shows
## Every key bard.json may hold, with the value used when the file (or the key) is missing.
const DEFAULTS := {
	"bard": {"body": "merchant", "speaker": "bard", "dialogue": "res://data/dialogue/bard.dialogue",
		"porch": [16.72, -0.33, 1.2], "route_in": [[13.9, 0.0, 1.2]], "wait_spot": [10.25, 2.75, -115.0],
		"perform_spot": [-3.6, -1.2, 90.0], "walk_in_timeout_seconds": 12.0, "perform_clip": "Interact",
		"lute": {"carry": {"bone": "chest", "offset": [0.0, 0.05, -0.22], "rotation_deg": [0.0, 0.0, 35.0]},
			"play": {"bone": "chest", "offset": [0.0, -0.12, 0.24], "rotation_deg": [0.0, 0.0, 60.0]}, "scale": 1.0},
		"indicator": "♪", "music_path": "", "music_volume_db": -10.0},
	"text": {"prompt_door": "Press E - Talk to the Bard", "prompt_play": "Press E - Listen to the Bard",
		"banner_arrival": "A travelling bard is waiting at the door.", "banner_refused": "The Bard moves on.",
		"banner_timeout": "The Bard got tired of waiting and moved on.",
		"banner_allowed": "The Bard plays for the room. He keeps a share of the tips.",
		"day_end": "The Bard kept {share} gold of the day's tips.", "payment_suffix": " (the Bard keeps {share})"},
	"leave_lines": ["No one at the door. The road it is."],
	"closing_lines": ["That's the last song. Good night, keeper."],
	"rumours": ["The Bard sang of {place}."],
}
const PERFORM_POINT_GROUP := "bard_perform_point"   # the stage's BardMark (BardStage.tscn, the tavern rebuild 2026-11-29) wins over perform_spot
const PLACEHOLDER_LUTE := "res://scripts/audio/placeholder_lute.gd"
const POINT_KEYS := ["porch"]
const SPOT_KEYS := ["wait_spot", "perform_spot"]
const POINT_LIST_KEYS := ["route_in"]

## Where his body is added (the patrons' parent, TavernNavigation); found in the scene unless set first (tests).
var world_parent: Node3D = null
## The hall's TavernLighting (its `phase` read live); found unless set first (tests). None: `phase`.
var lighting: Node = null
## The last GameBus.day_phase_changed ("reveal" is late_night); at start the lighting's, or "day" without one.
var phase := ""
## bard.json, merged over DEFAULTS. Tests may set `data_override` (merged the same way) before the node enters.
var data: Dictionary = {}
var data_override: Dictionary = {}
## The day clock's minutes (tests); unset: GameManager.day_clock_minutes.
var minutes_provider: Callable
## The player (tests; for facing him when a conversation opens); unset: PlayerManager's.
var player_provider: Callable
var npc: Node = null
var _bridge: RefCounted = null
var _box: Node = null
var _box_title := ""
var _counting := false      # the arrival delay is running (everything was clear when it started)
var _delay_left := 0.0
var _check_left := 0.0
## Where bard.json is read from (tests may point it elsewhere before the node enters). Missing or broken: no Bard in
## the hall at all, one warning (Epic 9 review P7, 9.1 AC 3; the visits are still rolled and close undecided at night).
var data_path := DATA_PATH
var _no_data := false
## Epic 9 review P6: the door title of today's visit, so talking again before deciding replays it (not "back again").
var _door_day := -1
var _door_title := ""
static var _last_door := -1   # the door opening he used last (never twice in a row; the session's)
static var _last_song := -1   # Story 9.2: the song he sang last, the same rule


func _ready() -> void:
	add_to_group("bard_controller")
	var from_file := load_data(data_path)
	_no_data = from_file.is_empty()
	data = merged(from_file, data_override)
	var scene := get_tree().current_scene
	if world_parent == null and scene:
		var spawner := scene.find_child("PatronSpawner", true, false)
		if spawner and spawner.get_parent() is Node3D:
			world_parent = spawner.get_parent()
	if lighting == null and scene:
		lighting = scene.find_child("TavernLighting", true, false)
	if phase == "":
		phase = _lighting_phase()
	if phase == "":
		phase = "day"
	GameBus.day_phase_changed.connect(_on_day_phase)
	check()


func _process(delta: float) -> void:
	if _counting and _delay_left > 0.0:
		_delay_left -= delta
		if _delay_left <= 0.0:
			check()
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		check()


## bard.json, or {} with one warning when it is missing or broken (then no Bard comes to the hall: review P7).
static func load_data(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[Bard] missing: %s; no Bard in the hall" % path)
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		push_warning("[Bard] missing: %s is not a JSON object; no Bard in the hall" % path)
		return {}
	return d


## DEFAULTS with `over` on top, one level deep per section (lists and the lute's object replaced whole). A key DEFAULTS
## doesn't know, and "_comment", are dropped; a value is taken only when it fits its default's type (a point 3 numbers; a
## spot [x, z, yaw]; a list of points; a list of strings), else the default stays with one "[Bard] fallback: ..." warning.
static func merged(from_file: Dictionary, over: Dictionary = {}) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	for src in [from_file, over]:
		for k in src:
			if str(k).begins_with("_") or not out.has(k):
				continue
			if out[k] is Dictionary:
				if not (src[k] is Dictionary):
					push_warning("[Bard] fallback: %s is %s, not an object; the defaults" % [k, src[k]])
					continue
				for kk in src[k]:
					if str(kk).begins_with("_") or not (out[k] as Dictionary).has(kk):
						continue
					if fits(str(kk), out[k][kk], src[k][kk]):
						out[k][kk] = src[k][kk]
					else:
						push_warning("[Bard] fallback: %s.%s %s doesn't fit; the default %s" % [k, kk, src[k][kk], out[k][kk]])
			elif fits(str(k), out[k], src[k]):
				out[k] = src[k]
			else:
				push_warning("[Bard] fallback: %s %s doesn't fit; the default %s" % [k, src[k], out[k]])
	return out


## Whether `v` may replace `default` for `key` (pure).
static func fits(key: String, default, v) -> bool:
	if key in POINT_KEYS or key in SPOT_KEYS:
		return is_point(v)
	if key in POINT_LIST_KEYS:
		return v is Array and not (v as Array).is_empty() and (v as Array).all(func(q): return is_point(q))
	if default is Array:
		return v is Array and not (v as Array).is_empty() and (v as Array).all(func(x): return x is String and x != "")
	if default is Dictionary:
		return v is Dictionary
	if default is bool:
		return v is bool
	if default is int or default is float:
		return (v is int or v is float) and is_finite(float(v))
	if default is String:
		return v is String
	return typeof(v) == typeof(default)


static func is_point(v) -> bool:
	return v is Array and (v as Array).size() == 3 and (v as Array).all(func(x): return (x is int or x is float) and is_finite(float(x)))


static func _v3(v) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if is_point(v) else Vector3.ZERO


## A spot [x, z, yaw_deg] as a floor point (y 0).
static func spot_point(v) -> Vector3:
	return Vector3(float(v[0]), 0.0, float(v[1])) if is_point(v) else Vector3.ZERO


# ---------------------------------------------------------------- when he comes

## The day clock's minutes now.
func minutes() -> float:
	return float(minutes_provider.call()) if minutes_provider.is_valid() else float(GameManager.day_clock_minutes)


## The hall's phase now: TavernLighting's, read live, else the last GameBus phase.
func phase_now() -> String:
	var p := _lighting_phase()
	return p if p != "" else phase


func _lighting_phase() -> String:
	if lighting == null or not is_instance_valid(lighting):
		return ""
	var p = lighting.get("phase")
	return str(p) if p != null else ""


## What holds the hall, so he doesn't walk in yet ("" when nothing): a conversation, the morning briefing, a blocking
## screen, another visitor (K-20), a pending card reveal, the frozen world.
func blocker() -> String:
	if Runner.is_open():
		return "a conversation"
	for g in ["morning_briefing", "blocks_player", "mission_board"]:
		for n in get_tree().get_nodes_in_group(g):
			if n.get("visible") != false:
				return g
	for g in ["disturbance_npc", "royal_messenger"]:
		for n in get_tree().get_nodes_in_group(g):
			if not n.is_queued_for_deletion():
				return "a visitor"
	if _card_reveal_pending():
		return "a card reveal"
	var scene := get_tree().current_scene
	if scene and scene.has_method("is_world_frozen") and scene.is_world_frozen():
		return "the world is frozen"
	var svc = scene.get_node_or_null("SubViewportContainer") if scene else null
	if svc is Node and (svc as Node).process_mode == Node.PROCESS_MODE_DISABLED:
		return "the world is frozen"
	return ""


func _card_reveal_pending() -> bool:
	# Story 17.3's hook, when it exists (a dynamic call: it doesn't yet); review P17: the autoload by name, no /root path
	if NotificationManager.has_method("card_reveal_pending"):
		return bool(NotificationManager.call("card_reveal_pending"))
	return not get_tree().get_nodes_in_group("card_reveal").is_empty()


## Show today's Bard when he is due in the hall; time him out at the door; send away one whose visit is over.
func check() -> void:
	var v: Dictionary = GameManager.bard_visit
	var today: bool = GameManager.bard_today()
	var st := str(v.get("state", ""))
	var now := phase_now()
	if npc != null and is_instance_valid(npc):
		if not today:
			print("[Bard] gone: his visit is over (the night)")
			npc.queue_free()
			npc = null
			return
		if GameManager.game_over_active:   # Epic 9 review P14: the guild fell: he stops playing and goes
			if not npc.leaving:
				print("[Bard] the guild fell: he stops and walks out")
				npc.leave()
			return
		if st == "waiting" and not _box_open() and (BardRules.wait_over(v, minutes()) or not (now in _open_phases(v, now))):
			_timeout()
		elif st == "refused" and not npc.leaving:
			npc.leave()
		elif st == "performing" and not npc.leaving and not _box_open() and minutes() >= closing_minute():
			_close_performance()
		return
	npc = null
	if _no_data or world_parent == null or not is_instance_valid(world_parent) or not today or GameManager.game_over_active:
		_counting = false
		return
	if st == "waiting":
		if BardRules.wait_over(v, minutes()) or not (now in _open_phases(v, now)):
			_timeout()   # the player came back after his patience ran out: he has gone (no body, the banner)
		else:
			_spawn(true)   # a load (or the hall re-entered) during his wait: back at the wait spot, no banner
		return
	if st == "performing":
		if minutes() < closing_minute():
			_spawn(true)   # Story 9.2: a load during his performance: back at his spot, playing
		return
	if not BardRules.may_arrive(v, GameManager.current_day, now, minutes(), _open_phases(v, now),
			GameManager.game_over_active, blocker() != ""):
		_counting = false   # the delay starts again once nothing is in the way
		return
	if not _counting:
		_counting = true
		_delay_left = 0.0 if _called_now(v) else float(GameManager.bard_config().arrival_delay_seconds)
	if _delay_left > 0.0:
		return
	_counting = false
	_spawn(false)


func _box_open() -> bool:
	return _box != null and is_instance_valid(_box)


## F12's "Call him now" (GameManager.debug_call_bard marks the visit "now"): he comes whatever the hour, at once.
static func _called_now(v: Dictionary) -> bool:
	return v.get("now") is bool and v.now


## The phases he may come and wait in: the hall's open hours; for a visit F12 called "now", the phase it is too.
static func _open_phases(v: Dictionary, now: String) -> Array:
	return DayClockRules.OPEN_PHASES + [now] if _called_now(v) else DayClockRules.OPEN_PHASES


# ---------------------------------------------------------------- F12 (2026-11-30)

## F12: what the hall's Bard is doing and what holds him, in one line.
func debug_status() -> String:
	var v: Dictionary = GameManager.bard_visit
	if _no_data:
		return "no bard.json: no Bard in the hall"
	if not GameManager.bard_today():
		return "no visit today" if v.is_empty() else "no visit today (the one on file is day %d's)" % int(v.get("day", 0))
	var st := str(v.get("state", ""))
	var here: bool = npc != null and is_instance_valid(npc) and not npc.leaving
	match st:
		"coming":
			var why := blocker()
			if GameManager.game_over_active:
				why = "the guild has fallen"
			elif not (phase_now() in _open_phases(v, phase_now())):
				why = "the hall's hours (%s now; he comes 9:00-23:00)" % phase_now()
			elif minutes() < float(v.get("arrive_minute", 0)):
				why = "his hour, %s" % DayClockRules.format_time(float(v.arrive_minute))
			if why != "":
				return "coming%s, held by %s" % [" (F12: now)" if _called_now(v) else "", why]
			return "coming%s: at the door in a moment" % [" (F12: now)" if _called_now(v) else ""]
		"waiting":
			return ("waiting at the door until %s" % DayClockRules.format_time(float(v.get("wait_until", 0)))) if here else "waiting (no body here: the hall shows him when you come in)"
		"performing":
			if minutes() >= closing_minute():
				return "played today; gone at closing"
			return ("playing until %s" % DayClockRules.format_time(closing_minute())) if here else "playing (no body here: the hall shows him when you come in)"
		"refused":
			return "turned away today"
	return st


## F12: let him play, as "Play, then." does. "" when done, else why not.
func debug_allow() -> String:
	if _box_open():
		return "a conversation with him is open"
	if not GameManager.allow_bard():
		return "he isn't waiting at the door (%s)" % str(GameManager.bard_visit.get("state", "no visit"))
	_start_performing()
	return ""


## F12: turn him away, as "Not tonight." does. "" when done, else why not.
func debug_refuse() -> String:
	if _box_open():
		return "a conversation with him is open"
	if not GameManager.refuse_bard("refused"):
		return "he isn't at the door (%s)" % str(GameManager.bard_visit.get("state", "no visit"))
	_turned_away()
	return ""


## Turned away ("Not tonight." or F12): he walks out, a banner.
func _turned_away() -> void:
	if npc != null and is_instance_valid(npc):
		npc.leave()
	var banner := str(data.text.get("banner_refused", ""))
	if banner != "":
		NotificationManager.show_banner(banner, true)


func _spawn(placed: bool) -> void:
	var m: Dictionary = data.bard
	var n = load(NPC_SCRIPT).new()
	n.name = "Bard"
	n.setup(str(m.get("body", "merchant")), str(data.text.get("prompt_door", "Press E - Talk")), _v3(m.get("porch")))
	n.lute_cfg = m.get("lute", {}) if m.get("lute") is Dictionary else {}
	n.wait_spot = spot_point(m.get("wait_spot"))
	n.wait_yaw_deg = float(m.wait_spot[2]) if is_point(m.get("wait_spot")) else 180.0
	var route: Array = []
	for q in m.get("route_in", []):
		route.append(_v3(q))
	n.route = route
	n.approach = false
	n.walk_in_timeout = float(m.get("walk_in_timeout_seconds", 12.0))
	var ps := perform_spot()   # Story 9.2: where and how he plays
	n.perform_spot = ps[0]
	n.perform_yaw_deg = float(ps[1])
	n.perform_clip = str(m.get("perform_clip", "Interact"))
	n.indicator_text = str(m.get("indicator", ""))
	n.music_provider = music_stream   # Epic 9 review P13: made when he first plays, not as he walks in (the code-made phrase takes a moment)
	n.music_volume_db = float(m.get("music_volume_db", -10.0))
	world_parent.add_child(n)
	n.talk_requested.connect(_on_talk_requested)
	npc = n
	if placed and str(GameManager.bard_visit.get("state", "")) == "performing":
		n.place_performing()
		n.set_prompt(str(data.text.get("prompt_play", "Press E - Listen")))
		print("[Bard] back at his spot, playing (a load)")
		return
	if placed:
		n.place_waiting()
		print("[Bard] back at the wait spot (a load)")
		return
	n.global_position = _v3(m.get("porch"))
	n.walk_in()
	GameManager.bard_arrived()
	print("[Bard] walks in (day %d, %s)" % [GameManager.current_day, DayClockRules.format_time(minutes())])
	var banner := str(data.text.get("banner_arrival", ""))
	if banner != "":
		NotificationManager.show_banner(banner, true)   # an event banner: it waits its turn


## His patience ran out (or the night came): turned away by the clock. A leaving line if he is here, the banner, the walk.
func _timeout() -> void:
	if not GameManager.refuse_bard("timeout"):
		return
	var lines: Array = data.get("leave_lines", [])
	if npc != null and is_instance_valid(npc):
		if not lines.is_empty():
			npc.say(str(lines[randi() % lines.size()]))
		npc.leave()
	var banner := str(data.text.get("banner_timeout", ""))
	if banner != "":
		NotificationManager.show_banner(banner, true)


func _on_day_phase(p: String) -> void:
	phase = "late_night" if p == "reveal" else p
	_counting = false
	check()


# ---------------------------------------------------------------- talking

## The door title to play (pure but for the roll): door_first until the flag is set (if the file has it), then one of
## door_1..N (whatever numbers the file has), never `last` again. "" when the file has none. Returns [title, index].
static func door_title(titles: Dictionary, numbered: Array, first_seen: bool, last: int, roll: float) -> Array:
	if not first_seen and titles.has("door_first"):
		return ["door_first", last]
	var i := BardRules.pick_index(numbered.size(), last, roll)
	return ["", last] if i < 0 else [str(numbered[i]), i]


func _on_talk_requested(who: Node) -> void:
	if _box_open():
		return
	var st := str(GameManager.bard_visit.get("state", ""))
	if not GameManager.bard_today() or not (st in ["waiting", "performing"]):
		if who.has_method("conversation_over"):
			who.conversation_over()
		return
	var path := str(data.bard.get("dialogue", ""))
	var res := Runner.load_dialogue(path)
	if res == null:
		return
	_bridge = Runner.new_bridge()
	var titles: Dictionary = res.get("titles") if res.get("titles") is Dictionary else {}
	var pick: Array
	if st == "performing":   # Story 9.2: listening to him: one of his songs, never the same twice in a row
		var songs := Runner.numbered_titles(res, "song_")
		var k := BardRules.pick_index(songs.size(), _last_song, randf())
		pick = ["", _last_song] if k < 0 else [str(songs[k]), k]
	elif _door_day == GameManager.current_day and _door_title != "" and titles.has(_door_title):
		pick = [_door_title, _last_door]   # review P6: the same visit, the same door title (walked away, then back)
	else:
		pick = door_title(titles, Runner.numbered_titles(res, "door_"), _bridge.seen(FIRST_FLAG), _last_door, randf())
	var title := str(pick[0])
	if title == "":
		push_warning("[Bard] refuse: %s has no title for him now (%s)" % [path, st])
		return
	_box = Runner.open(who, res, title, _bridge)
	if _box == null:
		return
	if st == "performing":
		_last_song = int(pick[1])
	else:
		_last_door = int(pick[1])
		_door_day = GameManager.current_day
		_door_title = title
	_box_title = title
	_box.closed.connect(_on_conversation_closed)
	if title == "door_first":
		_bridge.mark_seen(FIRST_FLAG)   # seen from here even if the file's own mark_seen line goes missing
	var p = player_provider.call() if player_provider.is_valid() else (PlayerManager.player if is_instance_valid(PlayerManager.player) else null)
	if p is Node3D and who.has_method("face_now"):
		who.face_now((p as Node3D).global_position)


func _on_conversation_closed() -> void:
	_box = null
	var choice := str(_bridge.choice) if _bridge != null else ""
	_bridge = null
	if npc != null and is_instance_valid(npc):
		npc.conversation_over()
	match choice:
		"":
			pass   # Esc or "(Walk away.)": he keeps waiting
		"allow":
			if GameManager.allow_bard():
				_start_performing()
		"refuse":
			if GameManager.refuse_bard("refused"):
				_turned_away()
		_:
			push_warning("[Bard] ignore: an unknown choice '%s' from %s" % [choice, _box_title])


# ---------------------------------------------------------------- the performance (Story 9.2)

## Let in: he goes to his spot and plays until closing; the banner says what he keeps.
func _start_performing() -> void:
	if npc != null and is_instance_valid(npc):
		npc.go_perform()
		npc.set_prompt(str(data.text.get("prompt_play", "Press E - Listen")))
	var banner := str(data.text.get("banner_allowed", ""))
	if banner != "":
		NotificationManager.show_banner(banner, true)


## Closing time (the day clock's closing_hour, as the guests go home): his last line, the walk out. The visit stays
## "performing": he played today.
func _close_performance() -> void:
	var lines: Array = data.get("closing_lines", [])
	if not lines.is_empty():
		npc.say(str(lines[randi() % lines.size()]))
	npc.leave()
	print("[Bard] closing time: the last song (day %d, %s)" % [GameManager.current_day, DayClockRules.format_time(minutes())])


## The clock's closing minute (day_clock closing_hour; the guests not yet served go home then).
func closing_minute() -> float:
	return float(GameManager.day_clock_config().get("closing", 1440.0))


## Where he plays: a node in group bard_perform_point (Story 25.12's corner) wins, else bard.json's perform_spot.
## [Vector3, yaw_deg].
func perform_spot() -> Array:
	for n in get_tree().get_nodes_in_group(PERFORM_POINT_GROUP):
		if n is Node3D and (n as Node3D).is_inside_tree():
			return [(n as Node3D).global_position, rad_to_deg((n as Node3D).global_rotation.y)]
	var s = data.bard.get("perform_spot")
	return [spot_point(s), float(s[2]) if is_point(s) else 90.0]


## His music: bard.json's music_path when it loads, else the code-made placeholder phrase.
func music_stream() -> AudioStream:
	var p := str(data.bard.get("music_path", ""))
	if p != "":
		var s = load(p) if ResourceLoader.exists(p) else null
		if s is AudioStream:
			return s
		push_warning("[Bard] fallback: music_path %s doesn't load; the placeholder phrase" % p)
	return load(PLACEHOLDER_LUTE).phrase()
