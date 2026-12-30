# story_scroll.gd — the second scroll on New Game's map table (2026-12-29): the big events of the world's history, one
# under the other. Raphael 2026-12-27: "two scrolls on a single table, one horizontal, that we can go and zoom in and out
# of the map itself; and then the other vertical that lists the store lore if we want to go through it".
# map_table.gd builds it left of the map, writes a world_story.gd story on it, inks the lines while the years are told and
# hands it the wheel and the clicks. The words are a 2D page in a SubViewport, shown on the paper; it only draws while
# something on it moves.
extends Node3D

const HEAD_FONT := preload("res://assets/fonts/matesc/MateSC-Regular.ttf")
const HAND_FONT := preload("res://assets/fonts/simonetta/Simonetta-Regular.ttf")
const INK := Color(0.20, 0.13, 0.07)
const RED := Color(0.62, 0.13, 0.10)
const W := 46.0                    # its width, its length on the table, the thickness of the paper and of the rollers
const D := 61.0
const THICK := 0.3
const ROLL := 2.4
const PAGE := Vector2i(1150, 1400)  # the page, in pixels, and how long it lies on the paper
const PAGE_D := 56.0
const PX := 25.0                   # pixels a table unit
const NOTHING := "Nobody wrote down what happened here."   # DRAFT: a world too small for a history
# lit like the paper; 5 x 5 samples over each pixel's footprint, since a viewport has no mipmaps
const INK_SHADER := """shader_type spatial;
render_mode shadows_disabled;
uniform sampler2D ink : source_color, filter_linear, repeat_disable;
void fragment() {
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec4 s = vec4(0.0);
	for (int i = 0; i < 5; i++) for (int j = 0; j < 5; j++) {
		vec4 t = texture(ink, UV + dx * (float(i) / 5.0 - 0.4) + dy * (float(j) / 5.0 - 0.4));
		s += vec4(t.rgb * t.a, t.a);
	}
	ALBEDO = s.rgb / max(s.a, 0.001);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = s.a / 25.0 * smoothstep(0.0, 0.025, UV.y) * smoothstep(1.0, 0.975, UV.y);
}
"""

var rows: Array = []               # one Control an event, in the story's order

var _sheet: Node3D                 # hangs from the top roller and grows toward the camera
var _roll: Node3D
var _page: SubViewport
var _list: VBoxContainer
var _face: StandardMaterial3D
var _at := 0.0                     # how far the page is rolled, in pixels
var _to := 0.0
var _busy := 0.0                   # seconds the page still draws


## `paper`: the map scroll's paper, one of its own; `wood`: the rollers' knobs.
func build(paper: StandardMaterial3D, wood: Color, edge: Color) -> void:
	_sheet = Node3D.new()
	_sheet.position.z = -D * 0.5
	_sheet.scale.z = 0.02
	add_child(_sheet)
	var box := BoxMesh.new()
	box.size = Vector3(W, THICK, D)
	_part(_sheet, box, Vector3(0.0, THICK * 0.5, D * 0.5), paper)
	var plane := PlaneMesh.new()
	plane.size = Vector2(W, D)
	_face = paper.duplicate()
	(_face.albedo_texture as NoiseTexture2D).seamless = true   # it moves with the words
	_part(_sheet, plane, Vector3(0.0, THICK + 0.01, D * 0.5), _face)
	_roller(wood, edge).position = Vector3(0.0, ROLL, -D * 0.5)
	_roll = _roller(wood, edge)
	_roll.position = Vector3(0.0, ROLL, -D * 0.5 + 2.0 * ROLL)

	_page = SubViewport.new()
	_page.name = "Page"
	_page.size = PAGE
	_page.transparent_bg = true
	_page.disable_3d = true
	_page.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_page)
	_list = VBoxContainer.new()
	_list.position = Vector2(60.0, 0.0)
	_list.custom_minimum_size.x = PAGE.x - 120.0
	_list.add_theme_constant_override("separation", 34)
	_page.add_child(_list)
	var words := PlaneMesh.new()
	words.size = Vector2(W, PAGE_D)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = INK_SHADER
	mat.set_shader_parameter("ink", _page.get_texture())
	_part(self, words, Vector3(0.0, THICK + 0.06, 0.0), mat)


func _part(to: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	to.add_child(mi)
	return mi


func _roller(wood: Color, edge: Color) -> Node3D:
	var r := Node3D.new()
	add_child(r)
	for spec in [[ROLL, W + 1.0, 0.0, edge], [ROLL * 0.55, 4.0, -1.0, wood], [ROLL * 0.55, 4.0, 1.0, wood]]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec[0]
		cyl.bottom_radius = spec[0]
		cyl.height = spec[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = spec[3]
		m.roughness = 1.0
		_part(r, cyl, Vector3(spec[2] * (W * 0.5 + 2.5), 0.0, 0.0), m).rotation_degrees.z = 90.0
	return r


func unroll(seconds: float) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sheet, "scale:z", 1.0, seconds)
	tw.tween_property(_roll, "position:z", D * 0.5, seconds)


# ── The words ─────────────────────────────────────────────────────────────────

## An empty page: the next world's story isn't known yet.
func clear() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	rows.clear()
	_at = 0.0
	_to = 0.0
	_lay()
	_draw_for(0.5)


## Writes a story (world_story.gd) under the world's name; its lines stay invisible until ink().
func write(world_name: String, events: Array) -> void:
	clear()
	_gap(60.0)
	var title := _label(HEAD_FONT, 82, INK, "The story of %s" % world_name)   # DRAFT
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(title)
	for e in events:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 30)
		row.modulate.a = 0.0
		var y := _label(HEAD_FONT, 62, RED, str(int(e.y)))
		y.custom_minimum_size.x = 130.0
		y.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		y.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(y)
		row.add_child(_label(HAND_FONT, 50, INK, str(e.text)))
		_list.add_child(row)
		rows.append(row)
	if events.is_empty():
		_list.add_child(_label(HAND_FONT, 50, INK, NOTHING))
	_gap(90.0)
	_draw_for(0.5)


func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	_list.add_child(c)


func _label(font: Font, px: int, color: Color, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if font == HAND_FONT else TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL if font == HAND_FONT else Control.SIZE_FILL
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


## Event `i`'s year has come: its line appears, and the page rolls until it is in view.
func ink(i: int, seconds := 0.35) -> void:
	var row: Control = rows[i]
	if seconds > 0.0:
		create_tween().tween_property(row, "modulate:a", 1.0, seconds)
	else:
		row.modulate.a = 1.0
	_to = clampf(row.position.y + row.size.y - PAGE.y + 60.0, 0.0, _most())
	_draw_for(seconds + 0.3)


# ── Rolling and pointing ──────────────────────────────────────────────────────

func _most() -> float:
	return maxf(_list.size.y - PAGE.y, 0.0)


func roll(px: float) -> void:
	_to = clampf(_to + px, 0.0, _most())


func roll_to_start() -> void:
	_to = 0.0


func _draw_for(seconds: float) -> void:
	_busy = maxf(_busy, seconds)


func _lay() -> void:
	_list.position.y = -_at
	_face.uv1_offset.y = _at / PX / D   # the paper's grain moves with its words


func _process(delta: float) -> void:
	var was := _at
	_at = lerpf(_at, clampf(_to, 0.0, _most()), 1.0 - exp(-delta * 9.0))
	if absf(_at - was) > 0.01:
		_lay()
		_roll.rotation.x += (_at - was) / PX / ROLL
		_draw_for(0.1)
	_page.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _busy > 0.0 else SubViewport.UPDATE_DISABLED
	_busy -= delta


## Whether a point of the table (the world's) lies on this scroll.
func covers(p: Vector3) -> bool:
	return absf(p.x - global_position.x) < W * 0.5 and absf(p.z - global_position.z) < D * 0.5


## Which event is written there, or -1.
func row_at(p: Vector3) -> int:
	if not covers(p):
		return -1
	var y := (p.z - global_position.z + PAGE_D * 0.5) * PX + _at
	for i in rows.size():
		var r: Control = rows[i]
		if y >= r.position.y - 12.0 and y <= r.position.y + r.size.y + 12.0:
			return i
	return -1
