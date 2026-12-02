# outdoor_preview.gd
# Quick look at a new OUTSIDE asset (a town building, an image-to-3D test) under the exterior's daytime light
# (exterior_look.gd LOOKS["day"]) and from the exterior camera's angle (exterior_camera.gd: yaw 45°, ~40° down,
# 30° field of view, 38 m back), on a plain ground, next to a kit building for scale. Standalone: it is NOT the town
# (ExteriorWorld.tscn is never touched), and the root is not in the "player_scene" group, so PlayerManager stands down.
# With kit_look on, the subject and the reference stand under a "Village" node in group village_kit and get the town's
# own kit pass (exterior_look.gd apply_kit: tint, toon diffuse, no specular), as a town building would.
#
# Controls: left drag = turn around the subject, mouse wheel = zoom, R = back to the game's angle.
# Screenshot mode (for checks from the command line): pass `-- --shot=<absolute png path>` and it saves one frame
# and quits; `--yaw=<deg> --pitch=<deg> --distance=<m> --focus=<m above ground>` move the camera for that shot;
# `--subject=<res path|none> --subject-scale=<s> --reference=<res path|none> --ref-scale=<s> --ref-offset=<x,y,z>
# --kit-look=<0|1>` swap what stands there; `--extra=<res path>@<x,y,z>@<roof r,g,b>` (repeatable) adds buildings;
# `--subject-tint=<0..1>` darkens the subject, here only. Like LookDev, it quits itself after AUTO_QUIT_SECONDS so SaveSystem's
# autosave never runs here.
extends Node3D

const EXTERIOR_LOOK := preload("res://scripts/world/exterior_look.gd")

## The asset to look at (e.g. res://assets/environment/custom/<id>.gltf).
@export var subject_scene: PackedScene
@export var subject_scale: float = 1.0
## A town building beside it, for scale (empty = none).
@export var reference_scene: PackedScene
@export var reference_scale: float = 1.0
## Where the reference stands, metres from the subject (+X = to the right in the game's view).
@export var reference_offset: Vector3 = Vector3(-17.0, 0.0, 0.0)
## The town's kit pass on both (tint + toon), as in ExteriorWorld.
@export var kit_look: bool = true
## The day phase's light and air (exterior_look.gd LOOKS: morning, day, dusk, evening, late_night, dawn).
@export var phase: String = "day"

const YAW_DEG := 45.0          # exterior_camera.gd yaw_deg
const PITCH_DEG := 40.0        # exterior_camera.gd: about 40° at the default distance
const FOV_DEG := 30.0          # exterior_camera.gd fov_deg
const DISTANCE := 38.0         # exterior_camera.gd distance_default
const DISTANCE_MIN := 12.0
const DISTANCE_MAX := 80.0
const FOCUS_HEIGHT := 4.0      # metres above the ground the camera aims at (a building's middle)
const AUTO_QUIT_SECONDS := 240.0
const SHOT_WAIT_FRAMES := 45

@onready var _camera: Camera3D = %Camera3D
@onready var _subject_root: Node3D = %Subject
@onready var _info: Label = %Info

var _yaw := YAW_DEG
var _pitch := PITCH_DEG
var _distance := DISTANCE
var _focus := FOCUS_HEIGHT
var _dragging := false
var _shot_path := ""
var _subject_tint := 1.0
var _extras: Array = []


func _ready() -> void:
	_read_args()
	var village := Node3D.new()
	village.name = "Village"                 # exterior_look.gd apply_kit looks here
	add_child(village)
	var subject_name := "(none)"
	if subject_scene:
		var s := subject_scene.instantiate() as Node3D
		s.scale = Vector3.ONE * subject_scale
		s.position = _subject_root.position
		s.add_to_group(EXTERIOR_LOOK.KIT_GROUP)
		village.add_child(s)
		subject_name = subject_scene.resource_path.get_file()
	if reference_scene:
		var ref := reference_scene.instantiate() as Node3D
		ref.position = reference_offset
		ref.scale = Vector3.ONE * reference_scale
		ref.add_to_group(EXTERIOR_LOOK.KIT_GROUP)
		village.add_child(ref)
	for e: Array in _extras:
		var b := (load(e[0]) as PackedScene).instantiate() as Node3D
		b.position = e[1]
		b.set_meta("roof_tint", e[2])
		b.add_to_group(EXTERIOR_LOOK.KIT_GROUP)
		village.add_child(b)
	if kit_look:
		var res: Dictionary = EXTERIOR_LOOK.apply_kit(self, true, {})
		print("[OutdoorPreview] kit look on %d meshes" % res.meshes)
	if _subject_tint != 1.0 and subject_scene:
		_darken(village.get_child(0), _subject_tint)
	_apply_phase(phase)
	_camera.fov = FOV_DEG
	_place_camera()
	_info.text = "%s | drag: turn, wheel: zoom, R: game angle | auto-quits in %d s (save guard)" % [
		subject_name, int(AUTO_QUIT_SECONDS)]
	print("[OutdoorPreview] subject: %s" % subject_name)
	if _shot_path != "":
		_take_shot.call_deferred()
	get_tree().create_timer(AUTO_QUIT_SECONDS).timeout.connect(_on_save_guard_timeout)


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() < 2:
			continue
		var v: String = kv[1]
		match kv[0]:
			"shot": _shot_path = v
			"yaw": _yaw = v.to_float()
			"pitch": _pitch = v.to_float()
			"distance": _distance = v.to_float()
			"focus": _focus = v.to_float()
			"subject": subject_scene = null if v == "none" else load(v) as PackedScene
			"subject-scale": subject_scale = v.to_float()
			"reference": reference_scene = null if v == "none" else load(v) as PackedScene
			"ref-scale": reference_scale = v.to_float()
			"ref-offset":
				var p := v.split(",")
				if p.size() == 3:
					reference_offset = Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())
			"kit-look": kit_look = v != "0"
			"phase": phase = v
			"subject-tint": _subject_tint = v.to_float()
			"extra":
				var x := v.split("@")
				var xyz := x[1].split(",")
				var c := x[2].split(",")
				_extras.append([x[0], Vector3(xyz[0].to_float(), xyz[1].to_float(), xyz[2].to_float()),
					Color(c[0].to_float(), c[1].to_float(), c[2].to_float())])


func _darken(root: Node, k: float) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var ov := mi.get_surface_override_material(s) as BaseMaterial3D
			if ov:
				var m := ov.duplicate() as BaseMaterial3D
				m.albedo_color = Color(ov.albedo_color.r * k, ov.albedo_color.g * k, ov.albedo_color.b * k, ov.albedo_color.a)
				mi.set_surface_override_material(s, m)


## The phase's numbers as exterior_look.gd _setup_env + _apply set them in town.
func _apply_phase(name: String) -> void:
	if not EXTERIOR_LOOK.LOOKS.has(name):
		push_warning("[OutdoorPreview] no phase '%s'" % name)
		return
	var v: Dictionary = EXTERIOR_LOOK.LOOKS[name]
	var c := func(a: Array) -> Color: return Color(a[0], a[1], a[2])
	var env: Environment = ($WorldEnvironment as WorldEnvironment).environment
	env.fog_depth_curve = 1.4
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_contrast = 1.06
	env.background_color = c.call(v.bg_color)
	env.ambient_light_color = c.call(v.ambient_color)
	env.ambient_light_energy = float(v.ambient_energy)
	env.fog_light_color = c.call(v.fog_color)
	env.fog_density = float(v.fog)
	env.glow_intensity = float(v.glow)
	env.adjustment_saturation = float(v.saturation)
	env.tonemap_exposure = float(v.exposure)
	var sun := $Sun as DirectionalLight3D
	sun.light_color = c.call(v.sun_color)
	sun.light_energy = float(v.sun_energy)
	print("[OutdoorPreview] phase: %s" % name)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(DISTANCE_MIN, _distance - 3.0)
			_place_camera()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(DISTANCE_MAX, _distance + 3.0)
			_place_camera()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * 0.3
		_pitch = clampf(_pitch + mm.relative.y * 0.2, 5.0, 85.0)
		_place_camera()
	elif event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_R:
		_yaw = YAW_DEG
		_pitch = PITCH_DEG
		_distance = DISTANCE
		_place_camera()


func _place_camera() -> void:
	var yaw := deg_to_rad(_yaw)
	var pitch := deg_to_rad(_pitch)
	var target := _subject_root.global_position + Vector3(0.0, _focus, 0.0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.global_position = target + dir * _distance
	_camera.look_at(target, Vector3.UP)
	# the haze follows the zoom, as exterior_look.gd _fog_follow_camera does in town
	var env: Environment = ($WorldEnvironment as WorldEnvironment).environment
	var shift := _distance - EXTERIOR_LOOK.FOG_REF_DISTANCE
	env.fog_depth_begin = EXTERIOR_LOOK.FOG_BEGIN + shift
	env.fog_depth_end = EXTERIOR_LOOK.FOG_END + shift


func _take_shot() -> void:
	_info.visible = false
	for i in SHOT_WAIT_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(_shot_path)
	print("[OutdoorPreview] shot saved: %s (error %d)" % [_shot_path, err])
	get_tree().quit()


func _on_save_guard_timeout() -> void:
	print("[OutdoorPreview] quit: save guard (%d s, before SaveSystem autosave)" % int(AUTO_QUIT_SECONDS))
	get_tree().quit()
