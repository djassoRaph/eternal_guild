# town_dressing.gd: the small things of the town outside (toward "Town 2", 2026-12-24; ExteriorWorld's node Dressing):
# the river's reeds and stones, the meadows' grass, what grows on the terrace wall, and the smoke over the chimneys.
# tools/exterior/gen_town_v2.py writes where they are (`pieces`, `smoke`); here each kind becomes a few MultiMeshes, one per
# CHUNK of ground, so the camera draws only what it sees. Nothing here blocks the player. exterior_look.gd sets the smoke's
# light by the time of day (set_light). Loaded by path: no class_name.
extends Node3D

const KIT := "res://assets/environment/custom/town_kit/"
const PAINT := preload("res://assets/shaders/town_paint.gdshader")
const SMOKE := preload("res://assets/shaders/ext_smoke.gdshader")
const CHUNK := 40.0
const STRIDE := 5                            # x, y, z, yaw, scale
const SHADOWS := ["reeds_a", "reeds_b", "boulder_a", "boulder_b", "bush_a", "bush_b"]
const SWAYING := "T_Leaf"
const PLUME := Vector2(2.6, 6.5)             # the smoke card's width and height, metres

## piece name (town_kit) -> x, y, z, yaw, scale of each copy, one after the other.
@export var pieces: Dictionary = {}
## The chimneys that smoke.
@export var smoke: PackedVector3Array = []

var smoke_material: ShaderMaterial


func _ready() -> void:
	for piece in pieces:
		_build(str(piece), pieces[piece])
	_build_smoke()


func _build(piece: String, spots: PackedFloat32Array) -> void:
	var src := mesh_of(KIT + piece + ".gltf")
	if src == null:
		push_warning("[TownDressing] no mesh in %s" % piece)
		return
	var mats := []
	for s in src.get_surface_count():
		var own := src.surface_get_material(s)
		mats.append(paint(own != null and own.resource_name == SWAYING))
	var chunks := {}
	for i in range(0, spots.size() - STRIDE + 1, STRIDE):
		var cell := Vector2i(floori(spots[i] / CHUNK), floori(spots[i + 2] / CHUNK))
		if not chunks.has(cell):
			chunks[cell] = []
		var b := Basis(Vector3.UP, spots[i + 3]).scaled(Vector3.ONE * spots[i + 4])
		chunks[cell].append(Transform3D(b, Vector3(spots[i], spots[i + 1], spots[i + 2])))
	for cell in chunks:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src
		mm.instance_count = chunks[cell].size()
		var home := Vector3((cell.x + 0.5) * CHUNK, 0.0, (cell.y + 0.5) * CHUNK)
		for k in chunks[cell].size():
			var xf: Transform3D = chunks[cell][k]
			xf.origin -= home
			mm.set_instance_transform(k, xf)
		var mi := MultiMeshInstance3D.new()
		mi.name = "%s_%d_%d" % [piece, cell.x, cell.y]
		mi.multimesh = mm
		mi.position = home
		if mats.size() == 1:
			mi.material_override = mats[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if piece in SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## The first mesh in an imported piece.
static func mesh_of(path: String) -> Mesh:
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return null
	var n := scene.instantiate()
	var found: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		found.push_front(n)
	var mesh: Mesh = found[0].mesh if not found.is_empty() else null
	n.free()
	return mesh


## The painted material: `sways` for leaves, reeds and grass.
static func paint(sways: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("sway", 1.0 if sways else 0.0)
	return m


func _build_smoke() -> void:
	if smoke.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = PLUME
	quad.center_offset = Vector3(0.0, PLUME.y / 2.0, 0.0)
	smoke_material = ShaderMaterial.new()
	smoke_material.shader = SMOKE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = smoke.size()
	for i in smoke.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, smoke[i] + Vector3(0.0, -0.25, 0.0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Smoke"
	mi.multimesh = mm
	mi.material_override = smoke_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The smoke's colour in this light.
func set_light(c: Color) -> void:
	if smoke_material:
		smoke_material.set_shader_parameter("lit", Vector3(c.r, c.g, c.b))
