# hex_look.gd — the world map's hexes reskinned toward the exterior's Octopath look (Raphael 2026-11-03: "Octopath
# reskin", "Just make 3 for now: Grass. Water... Forest.", then "make all the other land masses ... with new water /
# beach shore lines"). The KayKit pieces keep their shapes; every land and sea piece of the map (the base tiles, the
# coast tiles and the nature toppers: trees, hills, mountains, rocks, water plants; never the buildings, the guild's
# pieces or the clouds) takes hex_reskin.gdshader: its own atlas, each cell redrawn in world space. A mesh is dressed
# only when the piece it belongs to (its nearest instanced ancestor) is a land/sea piece, so a building on a grass tile
# keeps its look.
# The shoreline: set_map() gives the shader a mask, one texel per hex (land white, sea black), and every land tile
# paints its beach and every water tile its shallows and foam along the edges they share. With the look on, the
# generator builds a coast hex as a grass tile (the beach comes from the mask) and keeps KayKit's coast tile hidden
# under it (COAST_SWAP_CHILD), so dress(off) can show KayKit again. HexMapGenerator calls set_map() and dress()
# (game_config "hex_look", true when absent); dev key 5 on the map steps through the looks. Loaded by path: no class_name.
#
# Two looks (`style`, game_config "hex_look_style"):
# - "painted" (2026-12-24, after the redraw K8 "Map 1"; Raphael: "Build look 3"): hex_painted.gdshader on the ground and sea (the
#   tiles stretched over the gap between the map's rows, olive and ochre grass, turquoise shallows), our own mountains,
#   woods and hills in place of KayKit's (PIECES: each KayKit piece's mesh is swapped in place, so no tile gains a node
#   and off puts it back), and a warmer light (light()). A piece's variant, size and turn come from its hex (tile_info),
#   never from an RNG: a stored world looks the same each time.
# - "octopath": the look before it (hex_reskin.gdshader), as described above.
extends RefCounted

const PAINTED := "painted"
const OCTOPATH := "octopath"
const STYLES := [PAINTED, OCTOPATH]
static var style := PAINTED

const SHADER := preload("res://assets/shaders/hex_reskin.gdshader")
const PAINTED_SHADER := preload("res://assets/shaders/hex_painted.gdshader")
const PIECE_SHADER := preload("res://assets/shaders/map_piece.gdshader")
const PIECES := preload("res://assets/environment/custom/map_pieces/map_pieces.glb")
## The painted ground tiles' stretch along the map's z: the rows stand 2.0 apart, a pointy hex 2 wide needs 1.732.
const ROW_STRETCH := 1.1547
const GROUND_DIRS := ["base", "coast", "rivers"]
## What KayKit's toppers become: the start of a file name (checked in this order) -> a family of PIECES' meshes. A family
## with trees has a pine and an oak side. Rocks and water plants stay KayKit's.
const FAMILIES := [["mountain_", "peak"], ["hills_", "hill"], ["hill_single_", "knoll"], ["trees_A_small", "copse"],
	["trees_B_small", "copse"], ["trees_", "wood"], ["tree_single_", "tree"]]
const INFO_META := &"hex_look_info"       # on a tile: tile_info()
const LIGHT_META := &"hex_look_light"     # on what light() changed: the values before
const SAVED_META := &"hex_look_saved"
const SWAP_META := &"hex_coast_swap"      # on a coast hex built as a grass tile
const COAST_SWAP_CHILD := "KayKitCoast"   # the hidden KayKit coast tile under it
const HEX_DIR := "res://assets/environment/hexagons/"
## The folders of the map's land and sea pieces (the generator's base, coast and nature pieces, and World Gen v2's
## river tiles since 2026-11-08, so a stored v2 world shows its rivers reskinned on the hall's map too), and the pieces
## in them that aren't land (the fog clouds).
const LAND_DIRS := ["base", "coast", "nature", "rivers"]
const NOT_LAND := ["cloud_big.gltf", "cloud_small.gltf"]
const GRASS := "res://assets/environment/hexagons/base/hex_grass.gltf"
const WATER := "res://assets/environment/hexagons/base/hex_water.gltf"
const COAST := [
	"res://assets/environment/hexagons/coast/hex_coast_A.gltf", "res://assets/environment/hexagons/coast/hex_coast_B.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_C.gltf", "res://assets/environment/hexagons/coast/hex_coast_D.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_E.gltf",
]

## The mountains (the pieces named mountain_*): their own material (mountain = 1: crags and snow) and stretched up
## MOUNTAIN_STRETCH, so KayKit's low stone mesas read as mountains (Raphael: "can you also do the mountains?").
const MOUNTAIN_TAG := "/mountain_"
const MOUNTAIN_STRETCH := 1.5
const SCALE_META := &"hex_look_scale"

## Neighbour offsets (odd rows sit half a column right), as HexMapGenerator's.
const NEIGHBORS_EVEN := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(0, 1), Vector2i(-1, 1)]
const NEIGHBORS_ODD := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1)]

static var _mats := {}   # [atlas texture, mountain?, ground?, style] -> its material
static var _map := {}    # the shader's shoreline uniforms (set_map)
static var _river_tiles := {}   # World Gen v2's RIVER_TILES: each tile's open edges
static var _pieces := {}   # PIECES' meshes by name
static var _piece_mat: ShaderMaterial = null
static var _noise: FastNoiseLite = null


## game_config's hex_look and hex_look_style as [on, style], a warning and the default for a value that is neither.
static func read_config(dm: Node) -> Array:
	var on = dm.get_config("hex_look", true) if dm else true
	if not on is bool:
		push_warning("[hex_look] game_config hex_look = %s is not true/false; using true" % [on])
		on = true
	var st = dm.get_config("hex_look_style", PAINTED) if dm else PAINTED
	if not st is String or not st in STYLES:
		push_warning("[hex_look] game_config hex_look_style = %s is not one of %s; using %s" % [st, STYLES, PAINTED])
		st = PAINTED
	return [on, st]


## True for a land or sea piece of the map (the reskin's pieces).
static func is_piece(path: String) -> bool:
	if not path.begins_with(HEX_DIR) or path.get_file() in NOT_LAND:
		return false
	return path.trim_prefix(HEX_DIR).get_slice("/", 0) in LAND_DIRS


## True for a record that is sea (its biome, or a water base tile in an older record).
static func is_sea(rec: Dictionary) -> bool:
	return str(rec.get("biome", "")) == "sea" or str(rec.get("base_path", "")) == WATER


## Give the shader the map's land and sea (one texel per hex, from the records' offset coords) and where the map sits.
static func set_map(records: Array, origin: Vector3) -> void:
	if records.is_empty():
		_map = {}
		return
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for rec in records:
		var c: Vector2i = rec.coord
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var size := hi - lo + Vector2i.ONE
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)   # R: land; G: a river tile's edges, as bits; B: the dark land
	img.fill(Color.BLACK)
	for rec in records:
		if not is_sea(rec):
			var c: Vector2i = rec.coord
			img.set_pixel(c.x - lo.x, c.y - lo.y, Color(1.0, _river_bits(rec) / 255.0, 1.0 if rec.get("beyond", false) else 0.0))
	_map = {"hex_mask": ImageTexture.create_from_image(img), "mask_origin": Vector2(lo), "mask_size": Vector2(size),
		"map_origin": origin, "shore_on": 1.0, "col_step": HexGrid.COL_STEP, "row_step": HexGrid.ROW_STEP,
		"row_offset": HexGrid.ROW_OFFSET}
	if style == PAINTED:
		_map.merge(_near_map(records, lo, hi))
		_map.merge(_far_map(records, lo, hi))
	for m in _mats.values():
		_apply_map(m)
	if _piece_mat != null:
		_apply_map(_piece_mat)


## The edges a hex's river tile opens on as drawn, as bits (E, SE, SW, W, NW, NE); 0 when it shows no river. Read from the
## tile and its turn, not from the record's river_mask: World Gen v2 takes the closest tile when none fits the mask.
static func _river_bits(rec: Dictionary) -> int:
	var tile := str(rec.get("base_path", "")).get_file().get_basename().trim_suffix("_curvy")
	if not tile.begins_with("hex_river_"):
		return 0
	if _river_tiles.is_empty():
		_river_tiles = load("res://scripts/world/world_gen_v2.gd").RIVER_TILES   # loaded late: it extends the generator, which preloads this
	var turns := roundi(float(rec.get("base_rot_y", 0.0)) / (PI / 3.0))
	var bits := 0
	for e in _river_tiles.get(tile, []):
		bits |= 1 << posmod(int(e) - turns, 6)
	return bits


## A map picture's size, a pixel a metre with `edge` round it: whole 32s, since halving an odd size again and again (its
## mipmaps, for the blur) drifts what is drawn on it by metres at the far side.
static func _map_size(lo: Vector2i, hi: Vector2i, edge: float) -> Vector2i:
	return Vector2i(ceili(((hi.x - lo.x) * HexGrid.COL_STEP + edge * 2.0) / 32.0), ceili(((hi.y - lo.y) * HexGrid.ROW_STEP + edge * 2.0) / 32.0)) * 32


## The painted look's tints: the map's land, forest and mountains (R, G, B), a pixel a metre, blurred over a few hexes.
static func _near_map(records: Array, lo: Vector2i, hi: Vector2i) -> Dictionary:
	const EDGE := 16.0
	var from := Vector2(lo.x * HexGrid.COL_STEP - EDGE, lo.y * HexGrid.ROW_STEP - EDGE)
	var size := _map_size(lo, hi, EDGE)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for rec in records:
		if is_sea(rec):
			continue
		var w := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
		var biome := str(rec.get("biome", ""))
		img.fill_rect(Rect2i(int(w.x - from.x) - 1, int(w.z - from.y) - 1, 2, 2),
			Color(1.0, 1.0 if biome == "forest" else 0.0, 1.0 if biome == "mountain" else 0.0))
	img.generate_mipmaps()
	img.resize(maxi(size.x / 5, 1), maxi(size.y / 5, 1), Image.INTERPOLATE_TRILINEAR)
	img.clear_mipmaps()
	img.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	return {"near_map": ImageTexture.create_from_image(img), "near_rect": Vector4(from.x, from.y, size.x, size.y)}


## Where the map ends and what lies beyond it, a pixel a metre, blurred over a few hexes. here_map: a tile stands here
## (toward 0 the sea fades into the open sea around the map); dark_map: the dark land and the sea round it; chasm_map.
static func _far_map(records: Array, lo: Vector2i, hi: Vector2i) -> Dictionary:
	const EDGE := 16.0
	var from := Vector2(lo.x * HexGrid.COL_STEP - EDGE, lo.y * HexGrid.ROW_STEP - EDGE)
	var size := _map_size(lo, hi, EDGE)
	var here := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var dark := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var chasm := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var rift := []
	for rec in records:
		var w := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
		var spot := Rect2i(int(w.x - from.x) - 1, int(w.z - from.y) - 1, 2, 2)
		here.fill_rect(spot, Color.WHITE)
		if rec.get("chasm", false):
			rift.append(spot)
		elif rec.get("beyond", false) and not is_sea(rec):
			dark.fill_rect(spot.grow(4), Color.WHITE)
	rift.sort_custom(func(a, b): return a.position.x < b.position.x)
	for i in rift.size():   # the Chasm narrows to its two ends
		var in_from_end := mini(i, rift.size() - 1 - i)
		chasm.fill_rect(rift[i] if in_from_end < 3 else rift[i].grow_individual(0, 1, 0, 1 if in_from_end > 5 else 0), Color.WHITE)
	for pair in [[here, 7], [dark, 5], [chasm, 3]]:
		var img: Image = pair[0]
		img.generate_mipmaps()
		img.resize(maxi(size.x / int(pair[1]), 1), maxi(size.y / int(pair[1]), 1), Image.INTERPOLATE_TRILINEAR)
		img.clear_mipmaps()
		img.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	return {"here_map": ImageTexture.create_from_image(here), "dark_map": ImageTexture.create_from_image(dark),
		"chasm_map": ImageTexture.create_from_image(chasm)}


## What the painted look needs to know of a hex to pick its piece: `h` (a number of its own), `same` (how many of its
## neighbours are its biome), `tight` (a neighbour has something a mountain's foot must not bury), `pine` (dark pine: by
## the ranges and in the cold; oak elsewhere) and `lift` (-1..1, slow over the map: a range's passes). `by_coord`: the
## map's records by coord. The hidden Prior ruins (Story 10.9) are left out: their hex must look like any other.
static func tile_info(rec: Dictionary, by_coord: Dictionary) -> Dictionary:
	var c = rec.get("coord")
	if not c is Vector2i:
		return {}
	var same := 0
	var tight := false
	var rocks := false
	for d in (NEIGHBORS_ODD if c.y % 2 != 0 else NEIGHBORS_EVEN):
		var o: Dictionary = by_coord.get(c + d, {})
		if o.is_empty():
			continue
		if o.get("biome", "") == rec.get("biome", ""):
			same += 1
		rocks = rocks or o.get("biome", "") == "mountain"
		tight = tight or o.get("is_zone", false) or o.get("is_center", false) or o.get("settle_site", false) \
			or o.has("monument") or o.has("landmark") or _river_bits(o) != 0
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 0
		_noise.frequency = 0.035
	var w := HexGrid.offset_to_world(c.x, c.y)
	return {"h": absi(hash(c)), "same": same, "tight": tight, "lift": _noise.get_noise_2d(w.x * 2.6 + 90.0, w.z * 2.6),
		"pine": rocks or float(rec.get("temperature", 0.5)) + _noise.get_noise_2d(w.x, w.z) * 0.35 < 0.42}


## The family of PIECES a KayKit topper becomes in the painted look, "" for one that stays.
static func family(path: String) -> String:
	if not is_piece(path) or not "/nature/" in path or "_cut" in path:   # felled trees stay KayKit's
		return ""
	for f in FAMILIES:
		if path.get_file().begins_with(f[0]):
			return f[1]
	return ""


## The piece's mesh and how it stands: [mesh name, transform], from its hex (tile_info; {} = the first of its family).
static func piece_for(fam: String, info: Dictionary) -> Array:
	var h := int(info.get("h", 0))
	var wood := "pine" if info.get("pine", false) else "oak"
	var turn := deg_to_rad(float(h / 700 % 360))
	var size := Vector3.ONE
	var mesh := ""
	match fam:
		"peak":
			mesh = "peak_" + "abcd"[h % 4]
			var inner := int(info.get("same", 0)) / 6.0
			var wide := lerpf(0.86, 1.04, inner) * (0.74 if info.get("tight", false) else 1.0)
			# a range rises toward its middle, with passes
			size = Vector3(wide, lerpf(0.62, 1.12, inner) * (0.78 + 0.0045 * (h / 7 % 100)) * (1.0 + 0.55 * float(info.get("lift", 0.0))), wide)
		"wood":
			mesh = "wood_%s_%s" % [wood, "abc"[h % 3]]
			size.y = 0.92 + (h / 11 % 100) * 0.002
			turn = PI if h / 5 % 2 == 0 else 0.0   # it fills its stretched hex: only a half turn fits
		"hill":
			mesh = "hill_bare" if h % 3 == 0 else "hill_" + wood
			size.y = 0.85 + (h / 11 % 100) * 0.004
		"knoll":
			mesh = "knoll_" + "ab"[h % 2]
		_:
			mesh = "%s_%s" % [fam, wood]
	return [mesh, Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), Vector3.ZERO)]


static func _piece_mesh(mesh_name: String) -> Mesh:
	if _pieces.is_empty():
		var lib := PIECES.instantiate()
		for m in lib.find_children("*", "MeshInstance3D", true, false):
			_pieces[str(m.name)] = (m as MeshInstance3D).mesh
		lib.free()
	return _pieces.get(mesh_name)


static func _piece_material() -> ShaderMaterial:
	if _piece_mat == null:
		_piece_mat = ShaderMaterial.new()
		_piece_mat.shader = PIECE_SHADER
		_apply_map(_piece_mat)
	return _piece_mat


## The painted look's light on a map's own environment, sun and open sea (any may be null): on, or back as they were.
static func light(env: Environment, sun: DirectionalLight3D, sea: StandardMaterial3D, on: bool) -> void:
	_set_saved(env, on, {"background_color": Color(0.306, 0.404, 0.392), "ambient_light_color": Color(0.72, 0.68, 0.66),
		"ambient_light_energy": 0.62})
	_set_saved(sun, on, {"light_color": Color(1.0, 0.92, 0.78), "light_energy": 1.25,
		"rotation_degrees": Vector3(-46.0, -48.0, 0.0), "shadow_blur": 1.4})
	_set_saved(sea, on, {"albedo_color": Color(0.25, 0.38, 0.43)})


static func _set_saved(obj: Object, on: bool, values: Dictionary) -> void:
	if obj == null or on == obj.has_meta(LIGHT_META):
		return
	if on:
		var was := {}
		for k in values:
			was[k] = obj.get(k)
		obj.set_meta(LIGHT_META, was)
	else:
		values = obj.get_meta(LIGHT_META)
		obj.remove_meta(LIGHT_META)
	for k in values:
		obj.set(k, values[k])


## Dress (or undress) every mesh under `node` whose piece is a land or sea piece; returns how many meshes are dressed
## (on) or were undressed (off). A coast hex built as a grass tile shows its grass on, its hidden KayKit tile off.
static func dress(node: Node, on := true) -> int:
	if node == null:
		return 0
	for swap in _swapped(node):
		var kk := swap.get_node_or_null(COAST_SWAP_CHILD) as Node3D
		if kk:
			kk.visible = not on
		for c in swap.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = on
	for piece in _mountains(node):
		if on and style == OCTOPATH and not piece.has_meta(SCALE_META):
			piece.set_meta(SCALE_META, piece.scale)
			piece.scale = piece.scale * Vector3(1.0, MOUNTAIN_STRETCH, 1.0)
		elif not on and piece.has_meta(SCALE_META):
			piece.scale = piece.get_meta(SCALE_META)
			piece.remove_meta(SCALE_META)
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.push_front(node)
	var n := 0
	for m in meshes:
		var mi := m as MeshInstance3D
		var piece_path := _piece_of(mi, node)
		if not is_piece(piece_path):
			continue
		if on:
			if mi.has_meta(SAVED_META):
				n += 1          # already dressed
				continue
			var fam := family(piece_path) if style == PAINTED else ""
			var mat := _piece_material() if fam != "" else _material(mi.get_active_material(0), MOUNTAIN_TAG in piece_path,
				piece_path.trim_prefix(HEX_DIR).get_slice("/", 0) in GROUND_DIRS)
			if mat == null:
				continue
			mi.set_meta(SAVED_META, [mi.material_override, mi.mesh, mi.transform])
			if fam != "":
				var pick := piece_for(fam, _info_of(mi, node))
				mi.mesh = _piece_mesh(pick[0])
				mi.transform = pick[1]
			mi.material_override = mat
			n += 1
		elif mi.has_meta(SAVED_META):
			var was: Array = mi.get_meta(SAVED_META)
			if mi.mesh != was[1]:
				mi.mesh = was[1]
				mi.transform = was[2]
			mi.material_override = was[0]
			mi.remove_meta(SAVED_META)
			n += 1
	return n


## The mountain pieces (instanced roots) under `node`.
static func _mountains(node: Node) -> Array:
	var out: Array = node.find_children("*", "Node3D", true, false).filter(func(x): return MOUNTAIN_TAG in x.scene_file_path and is_piece(x.scene_file_path))
	if MOUNTAIN_TAG in node.scene_file_path and is_piece(node.scene_file_path):
		out.push_front(node)
	return out


static func _swapped(node: Node) -> Array:
	var out: Array = node.find_children("*", "Node3D", true, false).filter(func(x): return x.has_meta(SWAP_META))
	if node.has_meta(SWAP_META):
		out.push_front(node)
	return out


## The scene file of the piece a mesh belongs to: its nearest ancestor (itself included, up to `stop`) that is an
## instanced scene.
static func _piece_of(mi: Node, stop: Node) -> String:
	var cur := mi
	while cur != null:
		if cur.scene_file_path != "":
			return cur.scene_file_path
		if cur == stop:
			break
		cur = cur.get_parent()
	return ""


## The hex's tile_info on a mesh's nearest ancestor that has one (the tile), {} when none has.
static func _info_of(mi: Node, stop: Node) -> Dictionary:
	var cur := mi
	while cur != null:
		if cur.has_meta(INFO_META):
			return cur.get_meta(INFO_META)
		if cur == stop:
			break
		cur = cur.get_parent()
	return {}


## One material per atlas texture (the piece's own), kind (octopath: a mountain's has crags and snow; painted: a ground
## tile is stretched) and style, or null for a mesh without a textured material.
static func _material(src: Material, is_mountain := false, is_ground := false) -> ShaderMaterial:
	var base := src as BaseMaterial3D
	if base == null or base.albedo_texture == null:
		return null
	var key := [base.albedo_texture, is_mountain, is_ground, style]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = PAINTED_SHADER if style == PAINTED else SHADER
		m.set_shader_parameter("atlas", base.albedo_texture)
		m.set_shader_parameter("ground", 1.0 if is_ground else 0.0)
		m.set_shader_parameter("mountain", 1.0 if is_mountain else 0.0)
		_apply_map(m)
		_mats[key] = m
	return _mats[key]


static func _apply_map(m: ShaderMaterial) -> void:
	if _map.is_empty():
		m.set_shader_parameter("shore_on", 0.0)
		return
	for k in _map:
		m.set_shader_parameter(k, _map[k])
