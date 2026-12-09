# seamstress.gd — the hall's side of the seamstress (Story 28.4). GameManager keeps her state (seamstress: earned,
# woven, visits, visit {day, state coming -> here, met, given}; saved) and makes today's visit "coming" in the morning
# on one of her days (config "seamstress", the demo only); this node, added by main_tavern.gd, shows it. When today's
# visit is "coming", the hall's phase is one of her arrival_phases (dusk, evening; TavernLighting's, read live, else the
# last GameBus.day_phase_changed), the run hasn't fallen and nothing holds the hall (the King's messenger's list: a
# conversation, the briefing, a blocking screen, another visitor, a card reveal, the frozen world), it waits
# arrival_delay_seconds of that, then Tamsin (seamstress_npc.gd) appears on the porch and walks in through the front
# door to her spot at the foot of the bard stage, facing its curtain; an event banner says she is in (by her name once
# they have met); the visit is "here". E opens, of data/dialogue/seamstress.dialogue (the rules' talk_title): the
# evening's first, `visit` (her first line counts the evening: GameManager.seamstress_met()); while she still holds her
# gift (Esc before the hand-over), that gift's title; after it, short_1..N in turn. When the box closes with
# bridge.choice "given", GameManager.seamstress_give(), the tapestry rebuilt at once (group guild_tapestry) and an event
# banner names the panel. Nothing else changes (SM-10). At late night she is gone, as the messenger is; an evening she
# never got in is lost. A load during her evening places her at her spot (no banner) or walks her in. Off for the run's
# profile: nothing. Her data is data/narrative/seamstress.json (GameManager.seamstress_data()). No signal, no
# class_name: loaded by path.
extends Node

const NPC_SCRIPT := "res://scripts/npcs/seamstress_npc.gd"
const Runner := preload("res://scripts/dialogue/dialogue_runner.gd")
const DayClockRules := preload("res://scripts/game/day_clock_rules.gd")
const SeamstressRules := preload("res://scripts/game/seamstress_rules.gd")
const CHECK_SECONDS := 1.0
const TAPESTRY_GROUP := "guild_tapestry"

## Where her body is added (the patrons' parent, TavernNavigation); found in the scene unless set first (tests).
var world_parent: Node3D = null
## The hall's TavernLighting (its `phase` read live); found unless set first (tests). None: `phase`.
var lighting: Node = null
## The last GameBus.day_phase_changed ("reveal" is late_night); at start the lighting's, or "day" without one.
var phase := ""
## seamstress.json as GameManager read it. Tests may set `data_override` (its top-level keys over the file's, checked the
## same way) before the node enters.
var data: Dictionary = {}
var data_override: Dictionary = {}
var npc: Node = null
var _bridge: RefCounted = null
var _box: Node = null
var _box_title := ""
var _counting := false      # the arrival delay is running (everything was clear when it started)
var _delay_left := 0.0
var _check_left := 0.0
static var _last_short := 0   # the short line she said last (never twice running; the session's)


func _ready() -> void:
	add_to_group("seamstress_controller")
	data = _load_data()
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


## GameManager's seamstress data, or (tests) data_override's keys over it, checked again by the rules.
func _load_data() -> Dictionary:
	var base: Dictionary = GameManager.seamstress_data()
	if data_override.is_empty():
		return base.duplicate(true)
	var raw: Dictionary = base.duplicate(true)
	for k in data_override:
		raw[k] = data_override[k]
	var warn: Array = []
	var out := SeamstressRules.data_from(raw, warn)
	for w in warn:
		push_warning(w)
	return out


# ---------------------------------------------------------------- when she comes

## The hall's phase now: TavernLighting's, read live, else the last GameBus phase.
func phase_now() -> String:
	var p := _lighting_phase()
	return p if p != "" else phase


func _lighting_phase() -> String:
	if lighting == null or not is_instance_valid(lighting):
		return ""
	var p = lighting.get("phase")
	return str(p) if p != null else ""


## What holds the hall, so she doesn't walk in yet ("" when nothing): a conversation, the morning briefing, a blocking
## screen, another visitor (one at a time), a pending card reveal, the frozen world.
func blocker() -> String:
	if Runner.is_open():
		return "a conversation"
	for g in ["morning_briefing", "blocks_player", "mission_board"]:
		for n in get_tree().get_nodes_in_group(g):
			if n.get("visible") != false:
				return g
	for g in ["disturbance_npc", "royal_messenger", "bard"]:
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
	if NotificationManager.has_method("card_reveal_pending"):
		return bool(NotificationManager.call("card_reveal_pending"))
	return not get_tree().get_nodes_in_group("card_reveal").is_empty()


## Show her when she is due in the hall; send her off when her evening is over.
func check() -> void:
	var on: bool = GameManager.seamstress_config().enabled
	var now := phase_now()
	if npc != null and is_instance_valid(npc):
		if not on or not GameManager.seamstress_here() or GameManager.game_over_active or now == "late_night":
			print("[Seamstress] gone: her evening is over")
			npc.queue_free()
			npc = null
		return
	npc = null
	if not on or world_parent == null or not is_instance_valid(world_parent) or GameManager.game_over_active:
		_counting = false
		return
	if GameManager.seamstress_here():
		if now in DayClockRules.OPEN_PHASES:
			_spawn(true)   # a load (or the hall re-entered) during her evening: at her spot, no banner
		return
	if not (GameManager.seamstress_due() and now in GameManager.seamstress_config().arrival_phases and blocker() == ""):
		_counting = false   # the delay starts again once nothing is in the way
		return
	if not _counting:
		_counting = true
		_delay_left = float(data.get("arrival_delay_seconds", 10.0))
	if _delay_left > 0.0:
		return
	_counting = false
	_spawn(false)


## Whether they have met (on any evening, this one included): her prompt and banner use her name.
func _known() -> bool:
	return int(GameManager.seamstress.get("visits", 0)) > 0


func _prompt() -> String:
	return str(data.text.get("prompt_known" if _known() else "prompt_stranger", "Press E - Talk"))


func _spawn(placed: bool) -> void:
	var n = load(NPC_SCRIPT).new()
	n.name = "Seamstress"
	n.setup_body(data.get("body"), _prompt(), _v3(data.get("porch")))
	var ws = data.get("wait_spot")
	n.wait_spot = Vector3(float(ws[0]), 0.0, float(ws[1])) if SeamstressRules.is_point(ws) else Vector3.ZERO
	n.wait_yaw_deg = float(ws[2]) if SeamstressRules.is_point(ws) else 180.0
	var route: Array = []
	for q in data.get("route_in", []):
		route.append(_v3(q))
	n.route = route
	n.approach = false
	n.walk_in_timeout = float(data.get("walk_in_timeout_seconds", 12.0))
	world_parent.add_child(n)
	n.talk_requested.connect(_on_talk_requested)
	npc = n
	if placed:
		n.place_waiting()
		print("[Seamstress] back at her spot (a load)")
		return
	n.global_position = _v3(data.get("porch"))
	n.walk_in()
	var known := _known()
	GameManager.seamstress_arrived()
	print("[Seamstress] walks in (day %d)" % GameManager.current_day)
	var banner := str(data.text.get("banner_arrival_known" if known else "banner_arrival_stranger", ""))
	if banner != "":
		NotificationManager.show_banner(banner, true)   # an event banner: it waits its turn


static func _v3(v) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if SeamstressRules.is_point(v) else Vector3.ZERO


func _on_day_phase(p: String) -> void:
	phase = "late_night" if p == "reveal" else p
	if phase == "late_night" and npc != null and is_instance_valid(npc):
		print("[Seamstress] gone: late night")
		npc.queue_free()   # her evening is over; a gift not given waits for her next visit
		npc = null
	_counting = false
	check()


# ---------------------------------------------------------------- talking

func _box_open() -> bool:
	return _box != null and is_instance_valid(_box)


func _on_talk_requested(who: Node) -> void:
	if _box_open():
		return
	if not GameManager.seamstress_here():
		if who.has_method("conversation_over"):
			who.conversation_over()
		return
	var path := str(data.get("dialogue", ""))
	var res := Runner.load_dialogue(path)
	if res == null:
		return   # the runner warned once
	var titles: Array = (res.get("titles") as Dictionary).keys() if res.get("titles") is Dictionary else []
	var pick: Dictionary = SeamstressRules.talk_title(GameManager.seamstress, titles, _last_short)
	var title := str(pick.title)
	if title == "":
		push_warning("[Seamstress] refuse: %s has no title for her now (%s)" % [path, GameManager.seamstress.get("visit")])
		return
	_bridge = Runner.new_bridge()
	_box = Runner.open(who, res, title, _bridge)
	if _box == null:
		_bridge = null
		return
	_box_title = title
	if title.begins_with("short_"):
		_last_short = int(pick.short)
	_box.closed.connect(_on_conversation_closed)
	GameManager.seamstress_met()   # her first line is on screen: the evening counts (once)


func _on_conversation_closed() -> void:
	_box = null
	var choice := str(_bridge.choice) if _bridge != null else ""
	_bridge = null
	if npc != null and is_instance_valid(npc):
		npc.conversation_over()
		npc.set_prompt(_prompt())
	match choice:
		"":
			pass   # Esc, or a talk without the hand-over: a gift still in her hands waits for the next E
		"given":
			_give()
		_:
			push_warning("[Seamstress] ignore: an unknown choice '%s' from %s" % [choice, _box_title])


## The hand-over: woven, on the wall at once, a banner with the panel's title.
func _give() -> void:
	var id := GameManager.seamstress_gift()
	if id == "" or not GameManager.seamstress_give(id):
		return
	get_tree().call_group(TAPESTRY_GROUP, "rebuild")
	var title := id
	for m in data.get("milestones", []):
		if m is Dictionary and str(m.get("id", "")) == id:
			title = str(m.get("title", id))
	var banner := str(data.text.get("banner_gift", ""))
	if banner != "":
		NotificationManager.show_banner(banner % title, true)
