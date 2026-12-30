# fountain_water.gd: the town fountain's water moves (E21 v2, village_kit/S_fountain_v2.gltf). It puts fountain_water.gdshader
# on the model's four pieces of water and tells each pool where its streams land (the model's Drop* markers). As a
# material_override, so exterior_look.gd's kit look leaves it alone. Loaded by path: no class_name.
extends Node3D

const WATER_SHADER := preload("res://assets/shaders/fountain_water.gdshader")
## piece -> [kind (0 a pool, 1 a fall), how far its rings run, the markers where water lands in it, the stone round it
## (x a round basin's radius, or y and z half a trough's length and width), its middle, half the pillar's foot in it]
const PIECES := {
	"WaterPool": [0, 1.15, ["DropPool"], Vector4(1.44, 0, 0, 0), Vector2.ZERO, 0.40],
	"WaterTrough": [0, 0.55, ["DropTrough"], Vector4(0, 0.675, 0.185, 0), Vector2(0.06, 2.095), 0.0],
	"FallPipe": [1, 0.0, [], Vector4.ZERO, Vector2.ZERO, 0.0],
	"FallNotch": [1, 0.0, [], Vector4.ZERO, Vector2.ZERO, 0.0],
}


func _ready() -> void:
	for piece in PIECES:
		var mi := find_child(piece, true, false) as MeshInstance3D
		if mi == null:
			push_warning("[FountainWater] no %s under %s" % [piece, name])
			continue
		var m := ShaderMaterial.new()
		m.shader = WATER_SHADER
		m.set_shader_parameter("kind", PIECES[piece][0])
		m.set_shader_parameter("reach", PIECES[piece][1])
		m.set_shader_parameter("rim", PIECES[piece][3])
		m.set_shader_parameter("middle", PIECES[piece][4])
		m.set_shader_parameter("post", PIECES[piece][5])
		var slot := "drop_a"
		for marker in PIECES[piece][2]:
			var d := find_child(marker, true, false) as Node3D
			if d:
				m.set_shader_parameter(slot, Vector2(d.position.x, d.position.z))
				slot = "drop_b"
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
