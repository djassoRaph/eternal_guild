# shoot_hall.gd — a still of the whole tavern hall from the game's camera angle, zoomed out (the rebuild's check).
#   "<godot>" --path <project> --resolution 1920x1080 --script res://tools/tavern/shoot_hall.gd -- <out.png> [size] [cx] [cz] [seconds] [phase]
# The UI layers are hidden for the still; [phase] (evening, late_night, ...) sets TavernLighting's phase at once.
extends SceneTree

var _frames := 0
var _scene: Node
var _out := "res://tools/tavern/_shot_hall.png"
var _size := 22.0
var _centre := Vector3(5.0, 0.0, -7.5)
var _wait_ms := 1700
var _t0 := 0
var _phase := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_out = a[0]
	if a.size() > 1:
		_size = float(a[1])
	if a.size() > 3:
		_centre = Vector3(float(a[2]), 0.0, float(a[3]))
	if a.size() > 4:
		_wait_ms = int(float(a[4]) * 1000.0)
	if a.size() > 5:
		_phase = a[5]
	_t0 = Time.get_ticks_msec()
	_scene = (load("res://scenes/MainTavern.tscn") as PackedScene).instantiate()
	get_root().add_child(_scene)
	current_scene = _scene


func _process(_delta: float) -> bool:
	_frames += 1
	var cam := _scene.get_node_or_null("SubViewportContainer/SubViewport/TavernNavigation/Camera3D") as Camera3D
	if cam and _frames >= 60:
		cam.set_process(false)
		cam.set_physics_process(false)
		cam.size = _size
		cam.global_position = _centre + Vector3(0.612373, 0.5, 0.612373) * 40.0
		for c in get_root().find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		if _phase != "" and _frames == 60:
			for n in _scene.find_children("*", "", true, false):
				if n.has_method("set_phase") and n.has_method("set_mood"):
					print("[shoot] phase ", n.call("set_phase", _phase, 0.0))
	if Time.get_ticks_msec() - _t0 >= _wait_ms and _frames >= 100:
		var img := get_root().get_texture().get_image()
		img.save_png(_out)
		print("[shoot] saved ", _out)
		quit()
	return false
