# the_cat.gd — The Cat (Story 25.15, catalogue G11). "She was not invited. She stayed. She is a cat."
#
# The one thing she does for you: stand beside her, press E, and she lets you pet her. Usually she
# pushes her head into your hand and purrs, sits a moment, then goes back to what she was doing (asleep,
# on her way, or her stroll through town). Sometimes she only says "mrrp." and carries on.
# No autoload, no name, no story entry (FR-112, AR D11, decision F0): she is a static scene element
# with this small script. In town a parent CatStroll's AnimationPlayer walks her; petting pauses it.
#
# In the tavern she follows the warmth (Raphael, 2026-12-28): while the fire burns she sleeps in her basket
# across the hearth from Den Fa, and when it is out she sleeps on the round bar's counter. The way between is
# five legs, walked in either direction: along the counter, the jump, the floor, the hop, the basket. A fire
# that changes while she is on her way turns her round. A hall that opens finds her where she belongs.
#
# One E never does two things (Story 25.10, J6): she claims her PetZone with the scene's ZonePromptUI,
# which gives E and the prompt to the NEAREST zone the player stands in (the hearth's fire and Den Fa
# are a step away) and closes E for everyone while a patron waits in range, the tree is paused, it is
# Game Over or a mission screen is open. She pets only while owns_e(PetZone); her own live checks stay
# as a second guard. Where there's no ZonePromptUI, a Label3D over her is her prompt.
extends Node3D

const PURR_CHANCE := 0.75        # the rest of the time: "mrrp."
const PROMPT := "Press E - Pet the cat"
const COOLDOWN := 3.0            # seconds before she can be petted again
const SETTLE_SECONDS := 4.0      # she sits up (Idle) this long after the pet, then carries on
const BUBBLE_HEIGHT := 1.0       # metres above her origin (the patron bubble is set for a head at 2.45)

# Her way between the counter and the fire.
enum Leg { COUNTER, COUNTER_WALK, JUMP, FLOOR_WALK, HOP, BASKET }
const WALK_CLIP_SPEED := 0.40    # m/s the Walk clip's paws make at speed 1 (the town stroll's)
const PACE := 1.6                # indoors she walks this much quicker
const NOTICE_SECONDS := 2.0      # from the fire lit (or out) to her getting up
const SNAP_SECONDS := 1.0        # a fire that changes this soon after the hall opens (a loaded save) puts her in place
const SIT_IN_LIE_DOWN := 0.75    # LieDown stands, sits (here), curls up: from sitting she starts here
const JUMPS := {                 # clip: she leaves the ground, lands (seconds into the clip), and this much higher than the line
	"JumpDown": [0.42, 1.04, 0.12], "JumpUp": [0.52, 1.14, 0.18], "Hop": [0.24, 0.56, 0.20]}
const WAIT_REACH := 0.60         # someone this close to where she is about to step: she sits and waits
const WAIT_SECONDS := 2.5        # ... this long at most, then she goes on (she never gets stuck behind anyone)

## The town camera is about twice as wide as the tavern's: her town instance sets 1.5, as villagers use.
@export var bubble_scale := 1.0
## World points along the counter's top, from where she sleeps to where she jumps down. Empty: she stays put (town).
@export var counter_path := PackedVector3Array()
## World points on the floor, from where she lands to the edge of her basket.
@export var floor_path := PackedVector3Array()
## Her basket by the fire, and how high she lies in it above its foot (the cushion is at 0.085; higher, or the rim hides her).
@export var basket_path: NodePath
@export var cushion_height := 0.13

@onready var _anim: AnimationPlayer = $AnimationPlayer
@onready var _zone: Area3D = $PetZone

var _player: Node3D = null         # the player, while inside her PetZone
var _cooldown := 0.0
var _settle := 0.0
var _resume_clip := ""
var _stroll: AnimationPlayer = null
var _paused_stroll := false        # true only while SHE holds the stroll paused
var _prompt_ui: Node = null
var _prompt_label: Label3D = null  # only in scenes without a ZonePromptUI
var _prompt_shown := false

var _basket: Node3D = null         # set: she follows the fire
var _leg: int = Leg.COUNTER
var _dir := 1                      # +1 towards the fire, -1 back to the counter
var _off := 0.0                    # metres along the leg's line, counted from the counter's end
var _curves := {}                  # Leg.COUNTER_WALK / FLOOR_WALK -> Curve3D
var _rest_yaw := 0.0               # how she lies: her face to the camera (as she is placed in the scene)
var _doing := ""                   # a move that must end first: "Wake", "Turn", "LieDown" or a jump
var _doing_for := 0.0
var _notice := 0.0
var _age := 0.0
var _waiting := 0.0                # > 0: sitting until someone has walked by
var _waited := false               # she has waited for this one already


## "purr" below PURR_CHANCE, else "mrrp" (roll in [0, 1)).
static func reaction(roll: float) -> String:
	return "purr" if roll < PURR_CHANCE else "mrrp"


## A smooth line through the points.
static func smooth_line(points: PackedVector3Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.05
	for i in points.size():
		var h := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -h, h)
	return c


func _ready() -> void:
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)
	_anim.animation_finished.connect(_on_clip_finished)
	for c in get_parent().get_children():            # in town: CatStroll's player moves her
		if c is AnimationPlayer:
			_stroll = c
	_set_up_fire()
	# The scene adds its ZonePromptUI in its own _ready (the tavern after two frames), so look for a while.
	for i in 30:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_prompt_ui = preload("res://scripts/game/ZonePromptUI.gd").find(get_tree())
		if _prompt_ui:
			_prompt_ui.claim(_zone, PROMPT, self)
			return
	# No ZonePromptUI in this scene: a small prompt over her instead, in its yellow.
	_prompt_label = Label3D.new()
	_prompt_label.text = PROMPT
	_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label.no_depth_test = true
	_prompt_label.pixel_size = 0.005
	_prompt_label.font_size = 40
	_prompt_label.outline_size = 10
	_prompt_label.modulate = Color(1, 1, 0)
	_prompt_label.position = Vector3(0, 1.3, 0)
	_prompt_label.visible = false
	add_child(_prompt_label)


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _settle > 0.0:
		_settle -= delta
		if _settle <= 0.0:
			_carry_on()
	elif _basket != null and _anim.current_animation != "Pet":
		_follow_the_fire(delta)
	_show_prompt(can_be_petted())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo() and _cooldown <= 0.0 and can_be_petted():
		get_viewport().set_input_as_handled()
		pet()


## The player is beside her and E is hers: the prompt UI's owner (nearest zone, gate open), and her
## own live checks agree.
func can_be_petted() -> bool:
	if _player == null or not is_instance_valid(_player) or not is_inside_tree() or get_tree().paused:
		return false
	if not get_tree().get_nodes_in_group("dialogue_open").is_empty():   # a conversation is open (Story 10.2)
		return false
	if _prompt_ui != null and is_instance_valid(_prompt_ui) and not _prompt_ui.owns_e(_zone):
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("game_over_active"):
		return false
	for board in get_tree().get_nodes_in_group("mission_board"):
		if board.visible:
			return false
	for p in get_tree().get_nodes_in_group("patrons"):   # zone_interactions serves them first on E
		if p.has_method("can_be_served_by") and p.can_be_served_by(_player.global_position):
			return false
	return true


func pet() -> void:
	_cooldown = COOLDOWN
	if _doing != "" or reaction(randf()) == "mrrp":   # mid-jump, getting up or lying down she only says so; so she does sometimes
		_say("mrrp.")
		return
	if _settle <= 0.0 and _anim.current_animation != "Pet":   # remember what she was doing, once
		_resume_clip = _anim.current_animation if _anim.current_animation != "" else "Sleep"
		if _stroll and _stroll.is_playing():
			_stroll.pause()
			_paused_stroll = true
	_settle = 0.0
	_anim.play("Pet", 0.45)
	_say("prrr…")


func _on_clip_finished(clip: StringName) -> void:
	if clip == &"Pet":
		_anim.play("Idle", 0.2)
		_settle = SETTLE_SECONDS


func _carry_on() -> void:
	_settle = 0.0
	if _resume_clip == "Walk" and _basket != null:
		_walk_clip()
	elif _resume_clip == "Sleep" or _resume_clip == "":
		_lie_down(SIT_IN_LIE_DOWN)
	else:
		_anim.play(_resume_clip, 0.3)
	if _paused_stroll and _stroll:
		_paused_stroll = false
		_stroll.play()                                 # resumes where it paused


# ---------------------------------------------------------------- the counter and the fire

func _set_up_fire() -> void:
	_basket = get_node_or_null(basket_path) as Node3D if not basket_path.is_empty() else null
	if _basket == null:
		return
	if counter_path.size() < 2 or floor_path.size() < 2:
		push_warning("[TheCat] a basket but no way to it: she stays where she is")
		_basket = null
		return
	_curves = {Leg.COUNTER_WALK: smooth_line(counter_path), Leg.FLOOR_WALK: smooth_line(floor_path)}
	_rest_yaw = global_rotation.y
	_put_in_place()


## Is there a fire to lie by? (Asked every frame: the fuel's signal skips the last step from under 1 % to nothing.)
func _fire_burns() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	return gm != null and gm.has_method("get_fireplace_fuel") and float(gm.get_fireplace_fuel()) > 0.0


func _basket_spot() -> Vector3:
	return _basket.global_position + Vector3.UP * cushion_height


## Asleep where the fire says, at once.
func _put_in_place() -> void:
	var lit := _fire_burns()
	_leg = Leg.BASKET if lit else Leg.COUNTER
	_doing = ""
	_notice = 0.0
	_waiting = 0.0
	global_position = _basket_spot() if lit else counter_path[0]
	global_rotation = Vector3(0.0, _rest_yaw, 0.0)
	_anim.play("Sleep")


func _follow_the_fire(delta: float) -> void:
	_age += delta
	var goal: int = Leg.BASKET if _fire_burns() else Leg.COUNTER
	if _age < SNAP_SECONDS:
		if _leg != goal:
			_put_in_place()
		return
	if _doing != "":
		_do(delta)
		return
	match _leg:
		Leg.COUNTER, Leg.BASKET:
			if _leg == goal:
				_notice = 0.0
				return
			_notice += delta
			if _notice >= NOTICE_SECONDS:
				_notice = 0.0
				_dir = 1 if goal == Leg.BASKET else -1
				_start("Wake", 0.2)
		_:
			_dir = 1 if goal == Leg.BASKET else -1   # the fire changed on the way: she turns round
			_walk(delta)


func _start(what: String, blend := 0.15) -> void:
	_doing = what
	_doing_for = 0.0
	if what == "Turn":
		_walk_clip()
	else:
		_anim.play(what, blend)


## A move that has to end before the next: getting up, turning, a jump, lying down.
func _do(delta: float) -> void:
	_doing_for += delta
	if _doing == "Turn":                              # round once on the spot, as cats do, until she faces the hall
		global_rotation.y = rotate_toward(global_rotation.y, _rest_yaw, 3.2 * delta)
		if absf(angle_difference(global_rotation.y, _rest_yaw)) < 0.02:
			_lie_down()
		return
	if JUMPS.has(_doing):
		_fly(delta)
	if _doing_for < _anim.get_animation(_doing).length:
		return
	var done := _doing
	_doing = ""
	if done == "LieDown":
		_anim.play("Sleep", 0.3)
	else:
		_next_leg()


func _lie_down(from := 0.0) -> void:
	if _basket == null:                               # a cat with nowhere to go (a small test world): just asleep again
		_anim.play("Sleep", 0.6)
		return
	_start("LieDown", 0.3)
	_anim.seek(from)
	_doing_for = from


func _next_leg() -> void:
	_leg += _dir
	match _leg:
		Leg.COUNTER, Leg.BASKET:
			_start("Turn")
		Leg.JUMP:
			_start("JumpDown" if _dir > 0 else "JumpUp")
		Leg.HOP:
			_start("Hop")
		_:
			_off = 0.0 if _dir > 0 else (_curves[_leg] as Curve3D).get_baked_length()
			_waited = false
			_walk_clip()


func _walk_clip() -> void:
	_anim.play("Walk", 0.25, PACE)


## Where a jump starts and ends: the ends of the lines it joins.
func _jump_ends() -> Array:
	var a: Vector3 = counter_path[counter_path.size() - 1] if _leg == Leg.JUMP else floor_path[floor_path.size() - 1]
	var b: Vector3 = floor_path[0] if _leg == Leg.JUMP else _basket_spot()
	return [a, b] if _dir > 0 else [b, a]


func _fly(delta: float) -> void:
	var ends := _jump_ends()
	var j: Array = JUMPS[_doing]
	var t := clampf((_doing_for - j[0]) / (j[1] - j[0]), 0.0, 1.0)
	var p: Vector3 = (ends[0] as Vector3).lerp(ends[1], t)
	var rise: float = ends[1].y - ends[0].y
	var top := maxf(rise, 0.0) + float(j[2])           # a throw's arc: up to `top` over the start, down to the end
	var k := sqrt(top) + sqrt(top - rise)
	var up := t * k - sqrt(top)
	p.y = ends[0].y + top - up * up
	global_position = p
	_face(ends[1] - ends[0], delta, 12.0)


func _face(way: Vector3, delta: float, quick := 7.0) -> float:
	var yaw := atan2(way.x, way.z)
	global_rotation = Vector3(0.0, lerp_angle(global_rotation.y, yaw, minf(1.0, quick * delta)), 0.0)
	return absf(angle_difference(global_rotation.y, yaw))


func _walk(delta: float) -> void:
	var line: Curve3D = _curves[_leg]
	var length := line.get_baked_length()
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0 or not _someone_ahead(line):
			_waiting = 0.0
			_waited = true
			_walk_clip()
		return
	if not _waited and _someone_ahead(line):
		_waiting = WAIT_SECONDS
		_anim.play("Idle", 0.4)
		return
	if _waited and not _someone_ahead(line):
		_waited = false
	var way := line.sample_baked(clampf(_off + 0.15 * _dir, 0.0, length)) - line.sample_baked(clampf(_off - 0.05 * _dir, 0.0, length))
	var turn := _face(way, delta)
	_off += _dir * WALK_CLIP_SPEED * PACE * clampf(cos(turn), 0.1, 1.0) * delta   # slow while she turns
	global_position = line.sample_baked(clampf(_off, 0.0, length))
	if (_dir > 0 and _off >= length) or (_dir < 0 and _off <= 0.0):
		_next_leg()


## The player or a guest is standing where she is about to step.
func _someone_ahead(line: Curve3D) -> bool:
	if _leg != Leg.FLOOR_WALK:
		return false
	var at := line.sample_baked(clampf(_off + 0.75 * _dir, 0.0, line.get_baked_length()))
	for g in ["player", "patrons"]:
		for b in get_tree().get_nodes_in_group(g):
			if b is Node3D and Vector2(b.global_position.x - at.x, b.global_position.z - at.z).length() < WAIT_REACH:
				return true
	return false


func _say(text: String) -> void:
	var bubble := PatronSpeechBubble.new()
	bubble.scale = Vector3.ONE * bubble_scale
	add_child(bubble)
	bubble.position.y = BUBBLE_HEIGHT - PatronSpeechBubble.HEAD_HEIGHT * bubble_scale
	bubble.say(text, 2.0)


## Her Label3D prompt, only in scenes without a ZonePromptUI (with one, the UI shows her claimed prompt).
func _show_prompt(want: bool) -> void:
	# With a ZonePromptUI the prompt is its job (she claimed PetZone); this is only the Label3D fallback.
	if want == _prompt_shown:
		return
	_prompt_shown = want
	if _prompt_label:
		_prompt_label.visible = want


func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		_player = body


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_player = null
