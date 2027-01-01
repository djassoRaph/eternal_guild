class_name MapRim
extends SubViewportContainer
# map_rim.gd
# The hall's map table, close up, round the World Map (2026-12-30, Raphael: "Map Table to... resemble the experience of the
# map loading gen thingy"). The board (scenes/world/world_map_board.gd) keeps its own map view and markers; this lies over it
# and draws the same table that stands in the hall (B4 v2, b4_map_table.glb) without its parchment: inside the walnut rim
# a window shows the board's map at SCREEN_UV, as New Game's scroll does (map_table.gd, map_window.gdshader). Its camera
# copies the board's pose without the pan, so the table stays put while the map slides under the rim.

const TABLE := "res://assets/environment/custom/b4_map_table.glb"
const WINDOW_SHADER := "res://assets/shaders/map_window.gdshader"
const OWN_MAP := ["map_sheet"]                 # the model's parchment: the real world lies there instead
const SEALS := "notice_"                       # and its wax seals: the contracts have their scrolls

const SCALE := 43.0                            # map units a metre of the table
const PLANE := 0.788                           # the height of the table's sunken top, in metres: the map lies there
const HALF := Vector2(1.16, 0.71) * SCALE      # half the opening inside the rim
const FLOOR := Color(0.115, 0.080, 0.062)
const DARK := Color(0.05, 0.04, 0.035)
const CANDLES := [Vector3(-1.255, 1.07, 0.805), Vector3(1.255, 1.045, 0.805), Vector3(-1.255, 1.09, -0.805), Vector3(1.255, 1.105, -0.805)]
const CANDLE := Color(1.0, 0.70, 0.36)

var _view: SubViewport
var _cam: Camera3D


## `map`: the board's map viewport; `fov`: its camera's.
func build(map: SubViewport, fov: float) -> void:
	name = "MapRim"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.size = map.size
	_view.own_world_3d = true
	_view.handle_input_locally = false
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DARK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.62, 0.56)
	env.ambient_light_energy = 0.62
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.90, 0.76)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 400.0
	sun.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	_view.add_child(sun)

	var top := -PLANE * SCALE
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = FLOOR
	mat.roughness = 1.0
	ground.material_override = mat
	ground.position.y = top
	_view.add_child(ground)

	if ResourceLoader.exists(TABLE):
		var table: Node3D = (load(TABLE) as PackedScene).instantiate()
		for n in table.find_children("*", "Node3D", true, false):
			if str(n.name) in OWN_MAP or str(n.name).begins_with(SEALS):
				(n as Node3D).visible = false
		table.scale = Vector3.ONE * SCALE
		table.position.y = top
		_view.add_child(table)
		for c in CANDLES:
			var lamp := OmniLight3D.new()
			lamp.position = c * SCALE + Vector3(0.0, top + 3.0, 0.0)
			lamp.light_color = CANDLE
			lamp.light_energy = 1.7
			lamp.omni_range = 46.0
			_view.add_child(lamp)

	var window := MeshInstance3D.new()
	window.name = "Window"
	var quad := PlaneMesh.new()
	quad.size = HALF * 2.0
	window.mesh = quad
	var glass := ShaderMaterial.new()
	glass.shader = load(WINDOW_SHADER)
	glass.render_priority = 1
	glass.set_shader_parameter("map_view", map.get_texture())
	window.material_override = glass
	_view.add_child(window)

	_cam = Camera3D.new()
	_cam.fov = fov
	_cam.far = 3000.0
	_view.add_child(_cam)
	_cam.current = true


## The table's camera: `back` from the middle of the opening, turned as the map's.
func look(back: Vector3) -> void:
	if _cam != null:
		_cam.position = back
		_cam.look_at(Vector3.ZERO, Vector3.UP)
