# villager.gd — a townsperson in ExteriorWorld (Story 25.14).
#
# Stands at a post (no waypoints) or walks a loop of waypoints, pausing at each stop. When the player
# passes close, says one line of the Villager's Voice (narrative-design.md: the ambient Social Mirror)
# in the patrons' speech bubble: overheard, never addressed. The body is a townsfolk variant from
# data/characters/townsfolk.json (MOD-3), the same bodies patrons use.
# MVP per the narrative: "static placement or simple scripted paths" (NPCPresenceManager is V2).
# Story 10.8 (the town remembers, doc 17): a villager with something to tell shows E, and E tells it. GameManager
# says what this person (the node's name, of the kind variant_id) has to tell today (town_drop_for); while there is
# one, a talk zone (TalkZone, 1.2 m) is claimed from the scene's ZonePromptUI with the kind's prompt. E, when this zone
# owns E, opens the drop in the dialogue box; its first line shown tells it (town_drop_told) and the zone goes until
# tomorrow. A walker with a drop stops while the player is in the zone, and turns to face them. No bark while any box
# is open: a bubble still showing as one opens goes.
# The town talks (2026-12-25, scripts/world/town_chats.gd): two of them can meet (meet: put in their place, face to face,
# still), say lines to each other (say_aloud) and part (a walker goes home by its way, then its round goes on; one at a
# post turns back). No bark from either while they stand together.
# More people in town (2026-12-25, Raphael: "yes add more people in town for real"): the stallkeepers, the shoppers and the
# passers-by are townsfolk too, told apart by their clothes' colour and their height, and quiet: no bark, no drop. Walkers
# may cross each other's way: with somebody just ahead, a walker steps round them (way_round).
# The stick (2026-12-28, the redrawn old woman): a body with clips of its own for standing and walking on a stick
# (STICK_CLIPS) plays those, and shows the stick the patrons' look gate hides (in the tavern her hands stay free).
extends CharacterBody3D

const BARKS_PATH := "res://data/dialogue/villager_barks.json"
const REGISTERS := ["grievance", "mirror", "paranoia"]   # escalating; weights live in the data
const BUBBLE_SCRIPT := preload("res://scripts/fx/patron_speech_bubble.gd")
const RUNNER := preload("res://scripts/dialogue/dialogue_runner.gd")   # Story 10.8
const ZONE_UI := preload("res://scripts/game/ZonePromptUI.gd")         # Story 10.8
const GRAVITY := 9.8
const HEAR_RADIUS := 6.0        # the player overhears within this distance
const ARRIVE_DIST := 0.3
const BUBBLE_SCALE := 1.5       # the town camera is about twice as wide as the tavern's; keep the words readable
const BUBBLE_GAP := 0.45        # (25.31 S2) the scaled text's centre this far over a measured head
const FALL_LIMIT := 5.0         # this far below where it started = fell through the ground: put it back
const QUIET_GAP := Vector2(4.0, 8.0)   # seconds of quiet after a bubble ends before anyone speaks again
const RECENT_BARKS := 6         # lines the whole village avoids repeating
const ROUND_DIST := 1.6         # somebody this near ahead (metres): step round them
const ROUND_WIDE := 0.8         # and this near to the line walked
const ROUND_TURN := 0.95        # how far off the way (radians)
const LET_BY := INF             # way_round's answer to somebody crossing from the right: stand, they go first
const ROUND_EVERY := 0.1        # seconds between looks ahead
const STICK_CLIPS := {"Idle": "Stick_Idle", "Walking_A": "Stick_Walk"}   # what a body with a stick plays instead

@export var variant_id: String = "local"
@export var waypoints: PackedVector3Array = PackedVector3Array()   # world positions (XZ used); empty = stands
@export var walk_speed: float = 1.2
@export var pause_range: Vector2 = Vector2(2.0, 5.0)
@export var bark_cooldown_range: Vector2 = Vector2(25.0, 45.0)
@export var stops: PackedInt32Array = PackedInt32Array()   # the waypoints they pause at; empty = every one
@export var quiet: bool = false                            # says nothing and has nothing to tell
@export var clothes: Color = Color.WHITE                   # multiplies the clothes' colours (the face keeps its own)
@export var height: float = 1.0                            # the body's size

static var _barks_cache = null
static var _speaking := 0       # villager bubbles on screen; a new bark waits for silence (pause-proof)
static var _quiet_left := 0.0   # game-time quiet after the last bubble (ticked once per physics frame)
static var _quiet_frame := -1
static var _recent_barks: Array = []
static var _dyed := {}          # [a body's toon material, a colour] -> its dyed copy, shared

var body_variant: Dictionary = {}   # the townsfolk.json entry the body came from
var using_fallback := false
var body_look := ""
var walk_rate := 1.0                # Walking_A's playback rate on this body (V9)
var has_stick := false              # this body stands and walks on a stick (STICK_CLIPS)
var _model: Node3D = null
var _anim: AnimationPlayer = null
var _home := Vector3.ZERO
var _post := Vector3.ZERO           # where the scene put them
var _settled := false
var _next := 0
var _pause := 0.0
var _stuck := 0.0
var _turn := 0.0                    # stepping round somebody: how far off the way (radians)
var _look_ahead := 0.0
var _cooldown := 0.0
var _listen := 0.0
var _player_was_near := false
# Story 10.8: the talk
var talk_zone: Area3D = null        # TalkZone: claimed from the ZonePromptUI only while there is a drop to tell
var talk_drop: Dictionary = {}      # today's drop (GameManager.town_drop_for), {} when none or while a box is open
var talk_box: Node = null           # the open dialogue box, while this villager is talked to
var _ui: Node = null                # the scene's ZonePromptUI, found on the listen tick
var _talk_player: Node3D = null     # the player, while in the talk zone
# 2026-12-25: the town talks
var meeting := false                # standing with somebody, for a chat (town_chats.gd)
var _look := Vector3.ZERO           # where a standing villager turns to (zero: wherever they face)
var _way: Array = []                # Vector2s still to walk home by, before the round goes on


func _ready() -> void:
	add_to_group("villagers")
	collision_layer = 0b00000010   # as patrons: the world collides with us, we don't collide with each other
	collision_mask = 0b00000001
	_home = global_position
	_post = _home
	_spawn_model()
	_make_talk_zone()
	_cooldown = randf_range(3.0, 10.0)   # stagger the first barks
	_pause = randf_range(0.0, pause_range.y)
	_play("Idle")
	if _anim != null and _anim.current_animation != "":
		_anim.seek(randf() * _anim.current_animation_length, true)   # nobody breathes in step with their neighbour


func _spawn_model() -> void:
	var pool := RealisticPatron.townsfolk_pool()
	var variant := {}
	for v in pool:
		if str(v.get("id", "")) == variant_id:
			variant = v
	if variant.is_empty() and not pool.is_empty():
		variant = pool[0]   # unknown id: any townsperson rather than nobody
		push_warning("Villager %s: unknown variant '%s', using %s" % [name, variant_id, str(variant.get("model_path", "")).get_file()])
	# Story 25.31 S2 (AC 12, V11): the patrons' body path: the model, else its fallback; the look gate on its own body
	# (the toon look, the hand-slot props hidden), Walking_A at walk_speed / walk_ground_speed (V9), the bubble above
	# the measured head.
	var body := RealisticPatron.instance_body(variant)
	if body.node == null:
		push_warning("Villager %s: no body for variant '%s'" % [name, variant_id])
		return
	if body.fallback:
		push_warning("[Villager] fallback: %s is missing, using '%s'" % [variant.get("model_path", ""), body.path])
	_model = body.node
	_model.name = "VillagerModel"
	add_child(_model)
	body_variant = variant
	using_fallback = body.fallback
	body_look = RealisticPatron.dress_body(_model, variant, using_fallback)
	_dye()
	_model.scale = Vector3.ONE * height
	walk_rate = RealisticPatron.clip_rate(variant, "walk_ground_speed", walk_speed / height, using_fallback)
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	_anim = aps[0] as AnimationPlayer if not aps.is_empty() else null
	has_stick = not using_fallback and _anim != null and STICK_CLIPS.values().all(func(c): return _anim.has_animation(c))
	if has_stick:
		for a in RealisticPatron.hand_props(_model):
			(a as Node3D).visible = true


## The clothes in this one's colour: a dyed copy of each toon material but the head's, shared by everybody in that colour.
func _dye() -> void:
	if clothes == Color.WHITE or using_fallback:
		return
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in (mi.mesh.get_surface_count() if mi.mesh else 0):
			var toon := mi.get_surface_override_material(s)
			var worn := mi.mesh.surface_get_material(s)
			if toon == null or worn == null or worn.resource_name.ends_with("_Head"):
				continue
			var key := [toon, clothes]
			if not _dyed.has(key):
				var copy := toon.duplicate() as Material
				if copy is BaseMaterial3D:
					copy.albedo_color *= clothes
				elif copy is ShaderMaterial:
					copy.set_shader_parameter("albedo_color", (copy.get_shader_parameter("albedo_color") as Color) * clothes)
				_dyed[key] = copy
			mi.set_surface_override_material(s, _dyed[key])


## The bubble's lift (parent-local): its scaled text BUBBLE_GAP over the measured standing head, or 0 (the old
## height) on a fallback / unmeasured body.
func bubble_lift() -> float:
	var t = body_variant.get("head_top")
	if using_fallback or not (t is float or t is int) or not is_finite(float(t)):
		return 0.0
	return float(t) * height + BUBBLE_GAP - BUBBLE_SCRIPT.HEAD_HEIGHT * BUBBLE_SCALE


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return   # time_scale 0: nothing moves, and no 0/0 velocity
	if Engine.get_physics_frames() != _quiet_frame:
		_quiet_frame = Engine.get_physics_frames()
		_quiet_left = maxf(_quiet_left - delta, 0.0)
	if global_position.y < _home.y - FALL_LIMIT:
		global_position = _home   # fell through the ground somehow: back where it started
		velocity = Vector3.ZERO
	var walker := waypoints.size() >= 2
	if not walker and _settled:
		# Standing at a post: once landed, no more physics, so the player walking through can't shove
		# them off it (villagers collide with the player; the player passes through villagers).
		_play("Idle")
		if _look != Vector3.ZERO:
			_face(_look, delta)
		_listen_for_player(delta)
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	var moving := false
	velocity.x = 0.0
	velocity.z = 0.0
	if walker:
		if meeting and not _box_open():
			_face(_look, delta)   # 2026-12-25: with somebody, face to face, even with a drop to tell the player
		elif _talk_held():
			# Story 10.8 (TR-7): a drop to tell and the player in the zone, or the box open: stand, face them
			if _talk_player != null and is_instance_valid(_talk_player):
				_face(_talk_player.global_position - global_position, delta)
		elif not _way.is_empty():
			moving = _walk_to(Vector3(_way[0].x, global_position.y, _way[0].y), delta)
			if not moving:
				_way.pop_front()
		elif _pause > 0.0:
			_pause -= delta
		else:
			moving = _walk_to(waypoints[_next], delta)
			if not moving:
				if stops.is_empty() or stops.has(_next):
					_pause = randf_range(pause_range.x, pause_range.y)
				_next = (_next + 1) % waypoints.size()
				_stuck = 0.0
	var before := global_position
	move_and_slide()
	if not walker and is_on_floor():
		_settled = true
	if moving and _turn == LET_BY:
		moving = false   # still on the way, standing a moment
	if moving:
		# Blocked (a player standing in the way, a prop): give up on this stop after two seconds.
		_stuck = _stuck + delta if (global_position - before).length() < walk_speed * delta * 0.2 else 0.0
		if _stuck > 2.0:
			if _way.is_empty():
				_next = (_next + 1) % waypoints.size()
			else:
				_way.pop_front()
			_stuck = 0.0
	_play("Walking_A" if moving else "Idle")
	_listen_for_player(delta)


## Velocity for one step toward `target`, facing it (none while somebody goes by); false when already there.
func _walk_to(target: Vector3, delta: float) -> bool:
	var here := global_position
	if Vector2(target.x - here.x, target.z - here.z).length() <= ARRIVE_DIST:
		return false
	_look_ahead -= delta
	if _look_ahead <= 0.0:
		_look_ahead = ROUND_EVERY
		_turn = way_round(here, target, get_tree().get_nodes_in_group("villagers").filter(func(v): return v != self).map(func(v): return [v.global_position, v.velocity]))
	if _turn == LET_BY:
		return true
	if _turn != 0.0:
		target = step_round(here, target, _turn)
	var step := step_toward(here, target, walk_speed, delta)
	velocity.x = (step.x - here.x) / delta
	velocity.z = (step.z - here.z) / delta
	_face(Vector3(velocity.x, 0.0, velocity.z), delta)
	return true


## What somebody at `here` going to `target` does about the nearest of `others` ([where, velocity] each) close ahead: how far
## off the way to turn (radians, + to the right; 0: straight on), or LET_BY: stand a moment. One who crosses from the right
## goes first; one who crosses from the left waits for us; anybody else in the way is walked round, on the side they
## leave free, to the right when they are dead ahead. All on the ground (XZ). Someone past the target is not in the way.
static func way_round(here: Vector3, target: Vector3, others: Array) -> float:
	var way := Vector2(target.x - here.x, target.z - here.z)
	if way.length() < 0.001:
		return 0.0
	var on := way.normalized()
	var best := minf(ROUND_DIST, way.length() + ROUND_WIDE)
	var turn := 0.0
	for o in others:
		var off := Vector2(o[0].x - here.x, o[0].z - here.z)
		var d := off.length()
		if d >= best or d < 0.001 or off.dot(on) <= 0.0:
			continue
		var side := on.cross(off)   # + : on the right hand
		var goes := Vector2(o[1].x, o[1].z)
		if goes.length() > 0.3 and absf(on.dot(goes.normalized())) < 0.8 and side * on.cross(goes) < 0.0:
			best = d
			turn = LET_BY if side > 0.0 else 0.0
		elif absf(side) < ROUND_WIDE:
			best = d
			turn = -ROUND_TURN if side > 0.15 else ROUND_TURN
	return turn


## The way round: `target` turned `turn` off, from `here`.
static func step_round(here: Vector3, target: Vector3, turn: float) -> Vector3:
	return here + (target - here).rotated(Vector3.UP, -turn)


func _face(dir: Vector3, delta: float) -> void:
	if _model == null or dir.length() < 0.001:
		return
	var yaw := atan2(dir.x, dir.z) - global_rotation.y   # the model faces +Z; the root may be turned
	_model.rotation.y = lerp_angle(_model.rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))


## As RealisticPatron._patron_play_animation: loop the clip on the shared resource, then play it.
## Villagers only use looping clips (Idle, Walking_A), the same way patrons use them.
func _play(anim_name: String) -> void:
	var clip: String = STICK_CLIPS.get(anim_name, anim_name) if has_stick else anim_name
	if _anim == null or not _anim.has_animation(clip) or _anim.current_animation == clip:
		return
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.2, walk_rate if anim_name == "Walking_A" else 1.0)


## Once per half second: the talk zone claimed or released (Story 10.8); then, when the player is close,
## and this villager hasn't spoken to them yet on this visit, speak when its own cooldown is over, no
## other villager's bubble is showing, the quiet gap after the last one has passed and no dialogue box is
## open (Story 10.8, AC 4). Leaving the radius resets the visit. Recent lines aren't repeated.
func _listen_for_player(delta: float) -> void:
	_cooldown -= delta
	_listen -= delta
	if _listen > 0.0:
		return
	_listen = 0.5
	refresh_talk()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var near := player != null and player.global_position.distance_to(global_position) <= HEAR_RADIUS
	if not near:
		_player_was_near = false
		return
	if quiet or meeting or _player_was_near or _cooldown > 0.0 or _speaking > 0 or _quiet_left > 0.0:
		return
	if not get_tree().get_nodes_in_group("dialogue_open").is_empty():
		return
	var line := pick_bark(_barks(), randf(), randf(), _recent_barks)
	if line == "":
		return
	_recent_barks.append(line)
	while _recent_barks.size() > RECENT_BARKS:
		_recent_barks.pop_front()
	say_aloud(line, 4.0)
	_player_was_near = true
	_cooldown = randf_range(bark_cooldown_range.x, bark_cooldown_range.y)


## `text` in a bubble over their head for `seconds`, `aside` metres off it (a world direction); returns the bubble. While it
## shows, nobody else in town barks.
func say_aloud(text: String, seconds: float, aside := Vector3.ZERO) -> Node3D:
	var bubble = BUBBLE_SCRIPT.new()
	bubble.scale = Vector3.ONE * BUBBLE_SCALE
	bubble.position = global_transform.basis.inverse() * aside + Vector3.UP * bubble_lift()
	add_child(bubble)
	_speaking += 1
	bubble.tree_exited.connect(_on_bubble_gone)
	bubble.say(text, seconds)
	return bubble


## Whether a villager's bubble is up anywhere in town.
static func anyone_speaking() -> bool:
	return _speaking > 0


func _on_bubble_gone() -> void:
	_speaking = maxi(_speaking - 1, 0)
	_quiet_left = randf_range(QUIET_GAP.x, QUIET_GAP.y)


# --- 2026-12-25: the town talks (scripts/world/town_chats.gd) ---

## Stands at `at` from now on, turned at once toward `toward`: together with somebody, until part().
func meet(at: Vector3, toward: Vector3) -> void:
	meeting = true
	_way = []
	if at != global_position:
		global_position = at
		_home = at
		_settled = false
		velocity = Vector3.ZERO
	_look = Vector3(toward.x - at.x, 0.0, toward.z - at.z)
	if _model != null and _look.length() > 0.001:
		_model.rotation.y = atan2(_look.x, _look.z) - global_rotation.y


## The chat is over. A walker goes by `way` (Vector2s, x and z), then on with their round from its nearest stop; somebody at
## their own post turns back as they stood; a guest without a round stays.
func part(way: Array) -> void:
	meeting = false
	_player_was_near = true   # no bark on the heels of it
	if waypoints.size() < 2:
		_look = global_transform.basis.z if way.is_empty() and _own_post() else _look
		return
	_look = Vector3.ZERO
	_way = way.duplicate()
	_pause = 0.0
	_stuck = 0.0
	var from := Vector2(global_position.x, global_position.z) if _way.is_empty() else (_way[-1] as Vector2)
	_next = 0
	for i in waypoints.size():
		if from.distance_to(Vector2(waypoints[i].x, waypoints[i].z)) < from.distance_to(Vector2(waypoints[_next].x, waypoints[_next].z)):
			_next = i


func _own_post() -> bool:
	return _home.distance_to(_post) < 0.01


# --- Story 10.8: the talk ---

## The talk zone, as the visitors' (disturbance_npc.gd): a sphere of town_talk.json's zone_radius, made here (the scene
## is not touched), claimed only while there is a drop to tell.
func _make_talk_zone() -> void:
	talk_zone = Area3D.new()
	talk_zone.name = "TalkZone"
	var zs := CollisionShape3D.new()
	zs.shape = SphereShape3D.new()
	(zs.shape as SphereShape3D).radius = float(GameManager.town_talk_config().get("zone_radius", 1.2))
	zs.position = Vector3(0, 1.0, 0)
	talk_zone.add_child(zs)
	add_child(talk_zone)
	talk_zone.body_entered.connect(_on_talk_body_entered)
	talk_zone.body_exited.connect(_on_talk_body_exited)


func _on_talk_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_talk_player = body


func _on_talk_body_exited(body: Node3D) -> void:
	if body == _talk_player:
		_talk_player = null


## Today's drop from GameManager (none while this villager's box is open); the zone claimed from the scene's
## ZonePromptUI with the kind's prompt while there is one, released otherwise. On the listen tick, as a box opens and
## closes, and once a drop is told: a new day, a new tier or a drop just told shows within half a second.
func refresh_talk() -> void:
	if talk_zone == null or not is_inside_tree():
		return
	talk_drop = {} if quiet or _box_open() else GameManager.town_drop_for(str(name), variant_id)
	if _ui == null or not is_instance_valid(_ui):
		_ui = ZONE_UI.find(get_tree())
	if _ui == null:
		return
	if talk_drop.is_empty():
		if _ui.connected_zones.has(talk_zone):
			_ui.release(talk_zone)
	else:
		_ui.claim(talk_zone, str(talk_drop.get("prompt", "")), self)


## E is this villager's: a drop to tell, no box open with them, and the ZonePromptUI gives them E (nearest wins; its
## gate is shut while any box or panel is open, under a pause, at Game Over).
func can_talk() -> bool:
	return not talk_drop.is_empty() and not _box_open() and _ui != null and is_instance_valid(_ui) and _ui.owns_e(talk_zone)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo() and can_talk():
		get_viewport().set_input_as_handled()
		start_talk()


## Open today's drop in the dialogue box, said by this villager; true when it opened. Its first line shown tells it; a
## box closed before that (Esc as it opens) tells nothing and the prompt comes back. A box that won't open (another
## screen, a pause, Game Over): nothing happens.
func start_talk() -> bool:
	if talk_drop.is_empty() or _box_open():
		return false
	var id := str(talk_drop.get("id", ""))
	var box = RUNNER.start(self, str(talk_drop.get("dialogue", "")), id)
	if box == null:
		return false
	talk_box = box
	box.first_line.connect(_on_drop_shown.bind(id), CONNECT_ONE_SHOT)
	box.closed.connect(_on_talk_closed, CONNECT_ONE_SHOT)
	refresh_talk()   # the prompt goes while the box is open
	_hush_town()
	return true


## TR-8: no bark over a talk. A bubble still showing as the box opens (a bark heard on the way in) goes, on every
## villager; none starts while the box is open (_listen_for_player).
func _hush_town() -> void:
	for v in get_tree().get_nodes_in_group("villagers"):
		for c in v.get_children():
			if c.get_script() == BUBBLE_SCRIPT:
				c.queue_free()


func _on_drop_shown(id: String) -> void:
	GameManager.town_drop_told(str(name), id)
	refresh_talk()


func _on_talk_closed() -> void:
	talk_box = null
	refresh_talk()
	if not is_inside_tree():
		return   # the town is going: the find, if there was one, is saved, and the news says it
	var back: Dictionary = GameManager.take_town_call(str(name))
	if back.is_empty():
		GameManager.announce_ruin()   # nothing to say after a find: the banner at once (no find: nothing shows)
	else:
		_call_back.call_deferred(str(back.dialogue), str(back.title))   # the key that closed this window can't act on the next


## Story 10.9: this villager told the last clue about the old stones: they call the player back and say where, in one more
## window, then the banner (at once when the window can't open). No drop: nothing is told, nobody's day is used up.
func _call_back(dialogue: String, title: String) -> void:
	if not is_inside_tree():
		return
	var box = RUNNER.start(self, dialogue, title)
	if box == null:
		GameManager.announce_ruin()
		return
	talk_box = box
	box.closed.connect(_on_talk_closed, CONNECT_ONE_SHOT)   # take_town_call gives a call once: this close shows the banner
	refresh_talk()
	_hush_town()


func _box_open() -> bool:
	return talk_box != null and is_instance_valid(talk_box) and not talk_box.is_closed()


## A walker holds still: its box is open, or it has a drop to tell and the player stands in its zone.
func _talk_held() -> bool:
	if _box_open():
		return true
	return not talk_drop.is_empty() and _talk_player != null and is_instance_valid(_talk_player)


static func _barks() -> Dictionary:
	if _barks_cache == null:
		_barks_cache = {}
		var f := FileAccess.open(BARKS_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_barks_cache = parsed
	return _barks_cache


## A register by weight (grievance, mirror, paranoia, in that order), then a line from it that isn't
## in `avoid` (RealisticPatron.fresh_line). Rolls are in [0, 1); "" when there's nothing usable.
static func pick_bark(data: Dictionary, roll_register: float, roll_line: float, avoid: Array = []) -> String:
	var regs = data.get("registers", {})
	if not regs is Dictionary:
		return ""
	var usable := []
	var total := 0.0
	for r in REGISTERS:
		var reg = regs.get(r, {})
		if reg is Dictionary and reg.get("lines", []) is Array and not (reg.get("lines", []) as Array).is_empty():
			var w := maxf(float(reg.get("weight", 0)), 0.0)
			if w > 0.0:
				usable.append([w, reg.lines])
				total += w
	if total <= 0.0:
		return ""
	var x := clampf(roll_register, 0.0, 0.999999) * total
	for u in usable:
		x -= u[0]
		if x < 0.0:
			return RealisticPatron.fresh_line(u[1], avoid, roll_line)
	return ""


## One walking step in XZ: speed × dt toward the target, never past it; y is left to gravity.
static func step_toward(pos: Vector3, target: Vector3, speed: float, dt: float) -> Vector3:
	var flat := Vector2(target.x - pos.x, target.z - pos.z)
	var dist := flat.length()
	var move := minf(speed * dt, dist)
	if dist < 0.00001:
		return pos
	var d := flat / dist * move
	return Vector3(pos.x + d.x, pos.y, pos.z + d.y)
