# second_floor.gd — the hall's second floor (scenes/game/SecondFloor.tscn, made by tools/tavern/make_second_floor.py;
# design 14_TAVERN_UPGRADES.md §2c). Grey boxes for now (2026-12-03): the climb, the fade, the railing.
#
# The fade follows the climb, not a clock: the player's feet at FEET_LOW (a step above the landing) show none of it, at
# FEET_HIGH (a step below the top) all of it; stop on the stair and it stops. Only his feet on something count, so a jump
# doesn't flash it. Upper's pieces dissolve through hall_upstairs.gdshader's `reveal` (from the stair's head outward), its
# lamps come up with it, and Dim (hall_dim.gdshader) darkens the hall below; the view moves a little over the railing. At 0 Upper is hidden and costs nothing; the
# floor's bodies are always there.
#
# The railing: E at a Lean spot widens the camera to LEAN_SIZE over the hall; E again, or walking, steps back. One E never
# does two things: it acts only while ZonePromptUI.owns_e(spot). Loaded by path: no class_name.
extends Node3D

const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")
const FEET_LOW := 2.3
const FEET_HIGH := 3.7
const FADE_SPEED := 2.5          # the most `reveal` changes a second (a fall, a load)
const DIM := 0.3                 # how much darker the hall below gets
const UP_SHIFT := Vector3(2.4, 0.0, 1.2)   # upstairs the view leans out over the hall
const LEAN_SIZE := 22.0
const LEAN_TOWARD := 0.85        # how far the view goes from the player to the middle of the hall
const HALL_MIDDLE := Vector3(5.0, 0.0, -7.4)
const PROMPT_LEAN := "Press E - Lean on the railing"
const PROMPT_BACK := "Press E - Step back"
const MOVES := [&"move_forward", &"move_backward", &"move_left", &"move_right"]

var reveal := 0.0
var leaning: Area3D = null

var _feet := 0.0                 # the last height his feet stood at
var _player: CharacterBody3D = null
var _mats: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _spots: Array[Area3D] = []
var _ui: Node = null
@onready var _upper: Node3D = $Upper
@onready var _dim: MeshInstance3D = $Dim


func _ready() -> void:
	for n in _upper.find_children("*", "", true, false):
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var m := (n as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
			if m and not _mats.has(m):
				_mats.append(m)
		elif n is OmniLight3D:
			_lamps.append(n)
	for n in get_children():
		if n is Area3D:
			_spots.append(n)
	_apply(0.0)


## How much of the second floor shows when his feet are at height `y` (pure).
static func reveal_at(y: float) -> float:
	return smoothstep(FEET_LOW, FEET_HIGH, y)


## The height of a CharacterBody3D's feet: its capsule's lower end.
static func feet_of(body: CharacterBody3D) -> float:
	var c := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var cap := c.shape as CapsuleShape3D if c else null
	return body.global_position.y - (cap.height * 0.5 if cap else 0.75)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if _player == null:
			return
	if _player.is_on_floor():
		_feet = feet_of(_player)
	_apply(move_toward(reveal, reveal_at(_feet), FADE_SPEED * delta))
	if _dim.visible:
		(_dim.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("player", _player.global_position)
	_prompts()
	_look()
	if leaning and (_walking() or not leaning.overlaps_body(_player)):
		step_back()


func _apply(r: float) -> void:
	reveal = r
	for m in _mats:
		m.set_shader_parameter("reveal", r)
	for l in _lamps:
		l.light_energy = float(l.get_meta("base_energy", 1.0)) * r
	_upper.visible = r > 0.001
	_dim.visible = r > 0.001
	(_dim.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("amount", DIM * r)


## Where the view looks, off the player: nowhere downstairs, a little over the railing upstairs, over the hall leaning.
func _look() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and "look_shift" in cam:
		cam.look_shift = (HALL_MIDDLE - _player.global_position) * LEAN_TOWARD if leaning else UP_SHIFT * reveal


# ---------------------------------------------------------------- the railing ----------------------------------------

func _prompts() -> void:
	if _ui == null or not is_instance_valid(_ui):
		_ui = ZONE_PROMPT_UI.find(get_tree())
		if _ui == null:
			return
		for s in _spots:
			_ui.register_zone(s, PROMPT_LEAN)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	if leaning:
		step_back()
		get_viewport().set_input_as_handled()
		return
	if _ui == null or not is_instance_valid(_ui):
		return
	for s in _spots:
		if _ui.owns_e(s):
			lean(s)
			get_viewport().set_input_as_handled()
			return


func lean(spot: Area3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _player == null or not ("lean_size" in cam):
		return
	leaning = spot
	cam.lean_size = LEAN_SIZE
	var body := _player.get("body_model") as Node3D
	if body:
		var t := create_tween()
		t.tween_property(body, "rotation:y", body.rotation.y + wrapf(PI / 2.0 - body.rotation.y, -PI, PI), 0.25)
	if _ui and is_instance_valid(_ui):
		_ui.claim(spot, PROMPT_BACK)


func step_back() -> void:
	if leaning and _ui and is_instance_valid(_ui):
		_ui.claim(leaning, PROMPT_LEAN)
	leaning = null
	var cam := get_viewport().get_camera_3d()
	if cam and "lean_size" in cam:
		cam.lean_size = 0.0


func _walking() -> bool:
	for a in MOVES:
		if Input.is_action_pressed(a):
			return true
	return false
