# kitchen_door.gd — the locked door to the hall's unused kitchen (2026-12-04, Raphael: outside, the tavern has a wing by
# the chimney that the hall doesn't have inside; "leave a door there", the kitchen itself is for after the demo).
# It stands in the south wall at the south-west corner, the near wall the camera looks over: that wall is cut at 1 m
# (b9_wall_low), so the door is cut with it, a plank door between two posts, two boards nailed across its hall side and
# a padlock. E in front of it rattles it and says it is locked (NotificationManager's banner). One E never does two
# things: it acts only while ZonePromptUI.owns_e(zone). Made in code and added by main_tavern.gd under the hall's
# Architecture, so MainTavern.tscn isn't touched. Loaded by path: no class_name.
extends Node3D

const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")

const AT := Vector3(-3.6, 0.0, 4.48)      # in the south wall's line (South_0, x -5 to -3; its hall face is z 4.30)
const WIDTH := 0.95
const HEIGHT := 1.1                       # the wall is cut at 1.0: the door and its posts stand a little proud of it
const THICK := 0.44                       # the wall is 0.36 thick
const POST := 0.2
const PROMPT := "Press E - Try the door"
const LOCKED_TEXT := "Locked. Nobody has cooked in the old kitchen for years."
const REFUSAL_GAP_MS := 1500              # one banner per try, not one per key repeat
const RATTLE := 0.025                     # metres the door gives when tried

var zone: Area3D
var tries := 0

var _leaf: MeshInstance3D
var _ui: Node = null
var _refused_at := -REFUSAL_GAP_MS


func _ready() -> void:
	name = "KitchenDoor"
	position = AT
	rotation.y = PI                # local +Z looks into the hall (north)
	_build()


## Whether a try at `now` (ms) gets its banner, the last one having been at `last` (pure).
static func refusal_due(now: int, last: int) -> bool:
	return now - last >= REFUSAL_GAP_MS


func _build() -> void:
	var timber := _mat(Color(0.2, 0.13, 0.08), 0.9)
	var planks := _mat(Color(0.42, 0.2, 0.12), 0.85)
	var board := _mat(Color(0.5, 0.38, 0.24), 0.95)
	var iron := _mat(Color(0.16, 0.16, 0.17), 0.55, 0.6)
	var half := WIDTH * 0.5
	var face := THICK * 0.5
	for sx in [-1.0, 1.0]:
		_box("Post", Vector3(POST, HEIGHT + 0.12, THICK + 0.08), Vector3(sx * (half + POST * 0.5), (HEIGHT + 0.12) * 0.5, 0.0), timber)
	_leaf = _box("Leaf", Vector3(WIDTH, HEIGHT, THICK - 0.1), Vector3(0.0, HEIGHT * 0.5, 0.0), planks)
	# Iron straps over its cut top, so it reads as a door from above.
	for sx in [-0.28, 0.28]:
		_box("Strap", Vector3(0.07, 0.03, THICK - 0.06), Vector3(sx, HEIGHT + 0.005, 0.0), iron)
	# Two old boards nailed across its hall side, and the padlock.
	for spec in [[0.78, 7.0], [0.4, -9.0]]:
		_box("Board", Vector3(WIDTH + POST * 2.0 + 0.1, 0.15, 0.05), Vector3(0.0, spec[0], face), board).rotation.z = deg_to_rad(spec[1])
	_box("Padlock", Vector3(0.18, 0.2, 0.07), Vector3(-half + 0.14, 0.6, face + 0.04), iron)
	# Where E tries it.
	zone = Area3D.new()
	zone.name = "TryZone"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.0, 1.4)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, face + 0.7)
	zone.add_child(shape)
	add_child(zone)


static func _mat(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _box(part: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if _ui == null or not is_instance_valid(_ui):
		_ui = ZONE_PROMPT_UI.find(get_tree())
		if _ui != null:
			_ui.register_zone(zone, PROMPT)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	if _ui == null or not is_instance_valid(_ui) or not _ui.owns_e(zone):
		return
	try_door()
	get_viewport().set_input_as_handled()


## Rattle the door and say it is locked.
func try_door() -> void:
	tries += 1
	var t := create_tween()
	for dz in [-RATTLE, RATTLE * 0.4, -RATTLE * 0.5, 0.0]:
		t.tween_property(_leaf, "position:z", dz, 0.06)
	var now := Time.get_ticks_msec()
	if not refusal_due(now, _refused_at):
		return
	_refused_at = now
	var nm := get_node_or_null("/root/NotificationManager")
	if nm and nm.has_method("show_banner"):
		nm.show_banner(LOCKED_TEXT, true)
