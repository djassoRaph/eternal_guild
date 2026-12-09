# guild_tapestry.gd — the guild's tapestry (Story 28.4, idea T7): the panels the seamstress has hung, on the bard stage's
# curtain. A Node3D made in code, added by main_tavern.gd under the hall's Architecture node (as the kitchen door is;
# Architecture sits at the world's origin, so `origin` is a hall point). Nothing hangs until the first panel (her first
# line is about the bare curtain); then an iron rod and one cloth panel for each of GameManager.seamstress.woven, left
# to right as seen from the room in the order given, at most max_panels, the row centred on `origin` (rehung, wider,
# when one is added). Only looked at: no collision, no E zone, no card, no shadow cast. Built at _ready from the save
# and again when the hall's controller (seamstress.gd) hands a panel over: get_tree().call_group("guild_tapestry",
# "rebuild"). A panel is a placeholder, named placeholder_tapestry_panel: a quad with the hall's banner cloth
# (hall_banner.gdshader, the old guild's banners) in the milestone's `cloth` colour, new (little fade), and a flat mark on
# it of two or three quads (door, road, coin, apron, sign; a mark it doesn't know, or an id the data doesn't list:
# plain cloth). tapestry.panel_scenes.<id> in data/narrative/seamstress.json swaps that panel for a scene (its origin
# the panel's top centre, facing +z, the room) with no code change; a path that doesn't load keeps the placeholder, one
# warning. Place, size and spacing are data (tapestry: origin, yaw_deg, panel_size, pitch, max_panels). Off for the
# run's profile: nothing hangs. No signal, no class_name: loaded by path.
extends Node3D

const SeamstressRules := preload("res://scripts/game/seamstress_rules.gd")
const BANNER_SHADER := preload("res://assets/shaders/hall_banner.gdshader")
const PANEL_NAME := "placeholder_tapestry_panel"
const ROD_COLOUR := Color(0.16, 0.15, 0.14)
const NEW_CLOTH_FADE := 0.05   # the old guild's banners are 0.3: hers are new
const STAND_OFF := 0.004       # a mark's quads sit this far in front of the cloth (and of each other)

## seamstress.json as GameManager read it; tests may set it (a dictionary of the same shape) before build().
var data: Dictionary = {}


func _ready() -> void:
	add_to_group("guild_tapestry")
	if name.begins_with("@") or name == "":
		name = "GuildTapestry"
	if data.is_empty():
		data = GameManager.seamstress_data().duplicate(true)
	rebuild()


## Hang what GameManager says is woven (nothing when she is off for the run's profile).
func rebuild() -> void:
	if not GameManager.seamstress_config().enabled:
		build([])
		return
	build(GameManager.seamstress.get("woven", []) as Array)


## Take everything down and hang `woven` ([{id, day}], in order): the rod and up to max_panels panels.
func build(woven: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var tp: Dictionary = data.get("tapestry", {}) if data.get("tapestry") is Dictionary else {}
	var defaults: Dictionary = SeamstressRules.DEFAULTS.tapestry
	var origin = tp.get("origin", defaults.origin)
	position = Vector3(float(origin[0]), float(origin[1]), float(origin[2])) if SeamstressRules.is_point(origin) else Vector3.ZERO
	rotation = Vector3(0.0, deg_to_rad(float(tp.get("yaw_deg", defaults.yaw_deg))), 0.0)
	var size_v = tp.get("panel_size", defaults.panel_size)
	var size := Vector2(float(size_v[0]), float(size_v[1])) if size_v is Array and (size_v as Array).size() == 2 else Vector2(0.5, 0.7)
	var pitch := float(tp.get("pitch", defaults.pitch))
	var n := mini(woven.size(), maxi(1, int(tp.get("max_panels", defaults.max_panels))))
	if n <= 0:
		return
	add_child(_rod(n * pitch + 0.1))
	var scenes: Dictionary = tp.get("panel_scenes", {}) if tp.get("panel_scenes") is Dictionary else {}
	for i in n:
		var w = woven[i]
		var id := str(w.get("id", "")) if w is Dictionary else ""
		var slot := Node3D.new()
		slot.name = "Panel%d" % (i + 1)
		slot.position = Vector3((float(i) - float(n - 1) * 0.5) * pitch, 0.0, 0.0)
		add_child(slot)
		var art := _art(id, str(scenes.get(id, "")))
		slot.add_child(art if art != null else _placeholder(id, size, i))


## The milestone `id` in the data ({} when it isn't listed).
func _milestone(id: String) -> Dictionary:
	for m in data.get("milestones", []):
		if m is Dictionary and str(m.get("id", "")) == id:
			return m
	return {}


## panel_scenes.<id>: the scene's instance, or null (none given, or it doesn't load: one warning).
func _art(id: String, path: String) -> Node:
	if path == "":
		return null
	var ps = load(path) if ResourceLoader.exists(path) else null
	if ps is PackedScene:
		var node := (ps as PackedScene).instantiate()
		if node != null:
			return node
	push_warning("[Seamstress] fallback: tapestry.panel_scenes.%s %s doesn't load; the placeholder" % [id, path])
	return null


func _rod(length: float) -> MeshInstance3D:
	var rod := CylinderMesh.new()
	rod.top_radius = 0.018
	rod.bottom_radius = 0.018
	rod.height = length
	rod.radial_segments = 6
	var m := MeshInstance3D.new()
	m.name = "Rod"
	m.mesh = rod
	m.material_override = _flat(ROD_COLOUR, 0.5)
	m.position = Vector3(0.0, 0.03, 0.02)
	m.rotation = Vector3(0.0, 0.0, PI * 0.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## The placeholder: the cloth hanging from the rod (its top at the slot), the mark on it.
func _placeholder(id: String, size: Vector2, index: int) -> MeshInstance3D:
	var ms := _milestone(id)
	var c = ms.get("cloth", SeamstressRules.DEFAULT_CLOTH)
	var cloth := Color(float(c[0]), float(c[1]), float(c[2])) if c is Array and (c as Array).size() == 3 else Color(0.62, 0.56, 0.46)
	var thread := Color(0.20, 0.15, 0.10) if cloth.get_luminance() > 0.5 else Color(0.86, 0.79, 0.62)
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = BANNER_SHADER
	mat.set_shader_parameter("cloth", cloth)
	mat.set_shader_parameter("trim", thread)
	mat.set_shader_parameter("fade", NEW_CLOTH_FADE)
	mat.set_shader_parameter("seed", 5.0 + float(index) * 1.7)
	var panel := MeshInstance3D.new()
	panel.name = PANEL_NAME
	panel.mesh = quad
	panel.material_override = mat
	panel.position = Vector3(0.0, -size.y * 0.5, 0.0)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not ms.is_empty():
		var k := 0
		for q in mark_quads(str(ms.get("mark", "")), size):
			k += 1
			var part := _quad(q[0], q[1], q[2], thread if q[3] else cloth.darkened(0.25), q[4])
			part.name = "Mark%d" % k
			panel.add_child(part)
	return panel


## A mark as quads (pure): [[centre (x, y on the panel, from its centre), size, roll in degrees, thread (else a darker
## cloth), layer (0 nearest the cloth)], ...]; [] for a mark it doesn't know. Sizes are fractions of the panel.
static func mark_quads(mark: String, size: Vector2) -> Array:
	var w := size.x
	var h := size.y
	var out := []
	match mark:
		"door":   # an open door: its frame, the dark doorway, a step
			out = [[Vector2(0.0, 0.06), Vector2(0.34, 0.36), 0.0, true, 0], [Vector2(0.0, 0.05), Vector2(0.22, 0.30), 0.0, false, 1],
				[Vector2(0.0, -0.13), Vector2(0.44, 0.04), 0.0, true, 0]]
		"road":   # a road bending away to a low horizon
			out = [[Vector2(-0.05, -0.04), Vector2(0.10, 0.30), 18.0, true, 0], [Vector2(0.05, 0.14), Vector2(0.07, 0.16), -22.0, true, 0],
				[Vector2(0.0, 0.22), Vector2(0.60, 0.02), 0.0, true, 0]]
		"coin":   # a coin: two squares turned to an eight-point round, a square hole
			out = [[Vector2(0.0, 0.05), Vector2(0.30, 0.21), 0.0, true, 0], [Vector2(0.0, 0.05), Vector2(0.30, 0.21), 45.0, true, 0],
				[Vector2(0.0, 0.05), Vector2(0.09, 0.064), 0.0, false, 1]]
		"apron":  # an apron: its bib, the skirt, the tie
			out = [[Vector2(0.0, 0.14), Vector2(0.18, 0.10), 0.0, true, 0], [Vector2(0.0, -0.02), Vector2(0.34, 0.22), 0.0, true, 0],
				[Vector2(0.0, 0.08), Vector2(0.56, 0.025), 0.0, false, 1]]
		"sign":   # a hanging sign: its two chains, the board
			out = [[Vector2(-0.14, 0.17), Vector2(0.02, 0.10), 0.0, true, 0], [Vector2(0.14, 0.17), Vector2(0.02, 0.10), 0.0, true, 0],
				[Vector2(0.0, 0.04), Vector2(0.46, 0.17), 0.0, true, 0]]
	return out.map(func(q): return [Vector2(q[0].x * w, q[0].y * h), Vector2(q[1].x * w, q[1].y * h), q[2], q[3], q[4]])


func _quad(at: Vector2, size: Vector2, roll_deg: float, colour: Color, layer: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var m := MeshInstance3D.new()
	m.mesh = quad
	m.material_override = _flat(colour, 1.0)
	m.position = Vector3(at.x, at.y, STAND_OFF * float(layer + 1))
	m.rotation = Vector3(0.0, 0.0, deg_to_rad(roll_deg))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _flat(colour: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
