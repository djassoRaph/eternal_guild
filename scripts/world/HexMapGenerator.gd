extends Node3D
## HexMapGenerator.gd — Island generator: simplex noise + radial falloff.
##
## Design rules honored here:
##  - Generated ONCE per new game. Every visual choice (which mesh variant,
##    which rotation) is resolved at generation time and STORED in the record.
##    display_mode re-instantiates exactly what the record says — zero RNG.
##  - One seeded RNG (_rng) drives everything. Same seed = same world.
##  - Regenerate rolls a fresh seed (toggleable in Inspector).

# ── Tuning (Inspector) ────────────────────────────────────────────────────────
@export var map_radius: int = 20                    # 6 → 127 hexes, 7 → 169
@export var randomize_seed_on_generate: bool = true
@export var map_seed: int = 12345                  # used when randomize is off

# Elevation thresholds on 0..1 AFTER falloff is applied.
# (Renamed from threshold_* on purpose — stale Inspector overrides of the old
#  names can't silently fight the new math.)
@export_range(0.0, 1.0) var sea_level: float = 0.10
@export_range(0.0, 1.0) var forest_level: float = 0.50
@export_range(0.0, 1.0) var mountain_level: float = 0.75
@export_range(0.0, 4.0) var falloff_strength: float = 2.2
@export_range(0.01, 1.0) var noise_frequency: float = 0.3

@export var settlement_count: int = 10
@export var settlement_min_spacing: int = 2        # hex distance between zones

# Chance of a small decorative prop on otherwise-plain tiles.
@export_range(0.0, 1.0) var grass_decor_chance: float = 0.5
@export_range(0.0, 1.0) var sea_decor_chance: float = 0.5

# Rotate this if KayKit coast meshes face the wrong way (degrees).
@export var coast_mesh_offset_deg: float = 0.1

# When true, renders WorldManager.world_map statically instead of generating.
@export var display_mode: bool = false

# When true, _ready builds nothing: the caller runs prepare_async() and reveal_async() (New Game's map table).
@export var deferred_reveal: bool = false

# ── Signals ───────────────────────────────────────────────────────────────────
signal reveal_finished
signal tavern_hex_selected(record: Dictionary)
# The async path (prepare_async / reveal_async): the records are built; every tile is spawned; the new tiles replaced
# the cover (mid-turn, the moment the old world goes).
signal records_ready
signal prepared
signal swapped
# Dev key 5 changed the map's look: whoever lit the map lights it again (hex_look.gd's light()).
signal look_changed

# ── Animation constants ───────────────────────────────────────────────────────
const LIFT_Y := 4.0
const SPIN_PERIOD := 0.5
const TOTAL_ROTATIONS := 3.25
const SETTLE_ROT_EXTRA := 0.75
const SETTLE_DURATION := 0.8
# the hill in the air (map_marks.gd) goes up once the map has landed, and never hangs quite still
const HILL_RISE := 2.6
const HILL_BOB := 0.22
const HILL_BOB_SECONDS := 3.2
# The async path: tile spawning gets this much of each frame (the spin keeps moving), and the swap waits for this
# fraction of a turn (the tiles edge-on, as TOTAL_ROTATIONS' quarter turn has it in _run_reveal).
const SPAWN_BUDGET_USEC := 9000
const SWAP_PHASE := 0.25

# ── Asset paths ───────────────────────────────────────────────────────────────
const GRASS_SCENE := "res://assets/environment/hexagons/base/hex_grass.gltf"
## The hex look (hex_look.gd; Raphael 2026-11-03 "Octopath reskin": every land and sea piece, with its own beaches and
## shallows), on by game_config "hex_look" (true when absent), in the look "hex_look_style" names; dev key 5 on the map
## steps through the looks.
const HEX_LOOK := preload("res://scripts/world/hex_look.gd")
const MAP_MARKS := preload("res://scripts/world/map_marks.gd")   # what the world's history did to a hex
const WATER_SCENE := "res://assets/environment/hexagons/base/hex_water.gltf"

const COAST_VARIANTS := [
	"res://assets/environment/hexagons/coast/hex_coast_A.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_B.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_C.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_D.gltf",
	"res://assets/environment/hexagons/coast/hex_coast_E.gltf",
]

const FOREST_TOPPERS := [
	"res://assets/environment/hexagons/nature/trees_A_large.gltf",
	"res://assets/environment/hexagons/nature/trees_A_medium.gltf",
	"res://assets/environment/hexagons/nature/trees_B_large.gltf",
	"res://assets/environment/hexagons/nature/trees_B_medium.gltf",
	"res://assets/environment/hexagons/nature/hills_A_trees.gltf",
	"res://assets/environment/hexagons/nature/hills_B_trees.gltf",
	"res://assets/environment/hexagons/nature/hills_C_trees.gltf",
]

const MOUNTAIN_TOPPERS := [
	"res://assets/environment/hexagons/nature/mountain_A_grass.gltf",
	"res://assets/environment/hexagons/nature/mountain_A_grass_trees.gltf",
	"res://assets/environment/hexagons/nature/mountain_B_grass.gltf",
	"res://assets/environment/hexagons/nature/mountain_B_grass_trees.gltf",
	"res://assets/environment/hexagons/nature/mountain_C_grass.gltf",
	"res://assets/environment/hexagons/nature/mountain_C_grass_trees.gltf",
]

const GRASS_DECOR := [
	"res://assets/environment/hexagons/nature/rock_single_A.gltf",
	"res://assets/environment/hexagons/nature/rock_single_B.gltf",
	"res://assets/environment/hexagons/nature/rock_single_C.gltf",
	"res://assets/environment/hexagons/nature/tree_single_A.gltf",
	"res://assets/environment/hexagons/nature/tree_single_B.gltf",
	"res://assets/environment/hexagons/nature/trees_A_small.gltf",
	"res://assets/environment/hexagons/nature/trees_B_small.gltf",
	"res://assets/environment/hexagons/nature/hill_single_A.gltf",
	"res://assets/environment/hexagons/nature/hill_single_B.gltf",
]

const SEA_DECOR := [
	"res://assets/environment/hexagons/nature/waterlily_A.gltf",
	"res://assets/environment/hexagons/nature/waterlily_B.gltf",
	"res://assets/environment/hexagons/nature/waterplant_A.gltf",
	"res://assets/environment/hexagons/nature/waterplant_B.gltf",
	"res://assets/environment/hexagons/nature/waterplant_C.gltf",
]

# The Guild Tavern as a hex miniature (08 card A2) plus the guild's home banner (C9) — Story 25.8.
const TAVERN_TOPPER := "res://assets/environment/custom/a2_guild_tavern_mini.gltf"
const HOME_MARKER := "res://assets/environment/custom/c9_home_marker.gltf"
# Prior Ruins (08 card D1), reserved on one land hex next to the tavern (Story 6.2 / 25.2).
const RUIN_TOPPER := "res://assets/environment/custom/d1_prior_ruins.gltf"

# Each settlement gets a distinct building — shuffled per seed.
const ZONE_BUILDINGS := [
	"res://assets/environment/hexagons/blue/building_castle_blue.gltf",
	"res://assets/environment/hexagons/blue/building_church_blue.gltf",
	"res://assets/environment/hexagons/blue/building_market_blue.gltf",
	"res://assets/environment/hexagons/blue/building_windmill_blue.gltf",
	"res://assets/environment/hexagons/blue/building_lumbermill_blue.gltf",
	"res://assets/environment/hexagons/blue/building_barracks_blue.gltf",
	"res://assets/environment/hexagons/blue/building_watermill_blue.gltf",
	"res://assets/environment/hexagons/blue/building_mine_blue.gltf",
	"res://assets/environment/hexagons/blue/building_home_A_blue.gltf",
	"res://assets/environment/hexagons/blue/building_blacksmith_blue.gltf",
]

const CENTER_COORD := Vector2i(0, 0)

# Odd-r offset neighbor deltas (matches HexGrid: odd rows shifted +X).
const NEIGHBORS_EVEN := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(-1, -1), Vector2i(0, 1), Vector2i(-1, 1),
]
const NEIGHBORS_ODD := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, -1),
	Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1),
]

# ── Runtime state ─────────────────────────────────────────────────────────────
var _records := []
var _grass_tiles: Array = []
var _biome_tiles: Array = []
var _active_tweens: Array = []
var _is_revealing: bool = false
var _thread: Thread = null       # the async path's records build (prepare_async)
var _prepared := false           # the async path: records built and every tile spawned
var hold_build := false          # the async path: no tile is made while this is set (New Game's table: until the history has marked its records)
var _hill: Array = []            # the tiles of the hill in the air, its middle's coord, its rock, the hole it left (map_marks.gd)
var _hill_mid := []
var _hill_rock: Node3D = null
var _hill_pit: Node3D = null
var hold_reveal := false         # the async path: the cover spins on while this is set (New Game's table: until the years are told)
var _spin_t0 := 0                # the async path: when the cover started spinning (usec), the one phase every tile shares
var _tiles_root: Node3D = null    # the async path: the new tiles, hidden until the swap
var _cover_root: Node3D = null    # the async path's own grass cover (a first reveal)
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _scene_cache := {}   # path -> PackedScene; gltf loads are not free
var _hex_look_on := true
var _by_coord := {}      # the records by coord, for hex_look's tile_info; rebuilt when they change


func _ready() -> void:
	var dm := get_node_or_null("/root/DataManager")
	var look: Array = HEX_LOOK.read_config(dm)
	_hex_look_on = look[0]
	HEX_LOOK.style = look[1]
	if display_mode:
		display_stored_world()
	elif not deferred_reveal:
		generate_and_reveal()


# ── Public entry point ────────────────────────────────────────────────────────

func generate_and_reveal() -> void:
	if _is_revealing:
		print("[HexMapGenerator] Reveal already in progress — ignoring regenerate.")
		return

	if randomize_seed_on_generate:
		map_seed = randi()
	_clear_map()
	_generate_records()
	if _hex_look_on:
		HEX_LOOK.set_map(_records, global_position)

	for rec in _records:
		if rec.is_zone:
			print("  ZONE: %-8s coord=%s biome=%s name=%s" %
				[rec.id, str(rec.coord), rec.biome, rec.location_name])

	_run_reveal()


## Seed the RNG + noise from map_seed and build every record (no scene nodes, no reveal).
## Split out of generate_and_reveal() so tests can generate a world headless.
func _generate_records() -> void:
	_rng.seed = map_seed
	_noise.seed = map_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = noise_frequency
	_by_coord = {}
	print("[HexMapGenerator] Generating world with seed: ", map_seed)
	_records = _build_records()
	_resolve_visuals()
	_reserve_ruin()


## Story 6.2: reserve one land hex next to the tavern for the Prior Ruins (D1), hidden until
## discovered. Picked from the seed WITHOUT drawing from _rng, so every other hex stays
## identical for a given seed. Runs after _resolve_visuals(); only the chosen hex's topper changes.
func _reserve_ruin() -> void:
	var pick := pick_ruin_hex(_records, CENTER_COORD, map_seed)
	if pick.is_empty():
		push_warning("[HexMapGenerator] ruin: no land hex next to the tavern — none reserved.")
		return
	mark_ruin(pick)
	print("[HexMapGenerator] ruin: %s at %s biome=%s" % [pick.id, str(pick.coord), pick.biome])


## The ruin rule, shared with WorldManager's load-time reservation for saves made before Story 25.2:
## a land hex next to `center` (grass / forest / mountain, else coast), never a zone, the centre, a
## locked hex or a hex holding a mission; picked with posmod(key, n), so no RNG is drawn.
## Returns {} when no hex qualifies.
static func pick_ruin_hex(records: Array, center: Vector2i, key: int) -> Dictionary:
	var by_coord := {}
	for rec in records:
		by_coord[rec.get("coord")] = rec
	var preferred := []   # grass / forest / mountain
	var fallback := []    # coast, only if no better land touches the tavern
	for c in _neighbors_of(center):
		var rec = by_coord.get(c)
		if rec == null or rec.get("is_zone", false) or rec.get("is_center", false) or rec.get("locked", false) \
				or rec.get("active_mission") != null:
			continue
		if rec.get("biome", "") in ["grass", "forest", "mountain"]:
			preferred.append(rec)
		elif rec.get("biome", "") == "coast":
			fallback.append(rec)
	var pool := preferred if not preferred.is_empty() else fallback
	if pool.is_empty():
		return {}
	return pool[posmod(key, pool.size())]


## Turns a record into the hidden Prior Ruins hex (only its topper changes).
static func mark_ruin(rec: Dictionary) -> void:
	rec["is_ruin"] = true
	rec["ruin_discovered"] = false
	rec["topper_paths"] = [RUIN_TOPPER]


# ── World building ────────────────────────────────────────────────────────────

func _build_records() -> Array:
	var recs := []
	var by_coord := {}   # Vector2i -> record, for adjacency passes

	# Pass 1: elevation -> base biome
	var hex_index := 0
	for r in range(-map_radius, map_radius + 1):
		for q in range(-map_radius, map_radius + 1):
			if abs(q) + abs(r) + abs(-q - r) > map_radius * 2:
				continue
			var col := q + (r - (r & 1)) / 2
			var coord := Vector2i(col, r)
			var is_center := (coord == CENTER_COORD)

			var biome: String
			if is_center:
				biome = "tavern_site"
			else:
				var dist := _hex_distance(coord, CENTER_COORD)
				var dist_norm := float(dist) / float(map_radius)
				var world_pos := HexGrid.offset_to_world(coord.x, coord.y)
				# 0..1 elevation, sunk toward the edges -> island silhouette
				var elevation := (_noise.get_noise_2d(world_pos.x, world_pos.z) + 1.0) * 0.5
				elevation -= pow(dist_norm, 3.0) * falloff_strength

				if dist >= map_radius:
					biome = "sea"   # hard guarantee: water frames the island
				elif elevation < sea_level:
					biome = "sea"
				elif elevation < forest_level:
					biome = "grass"
				elif elevation < mountain_level:
					biome = "forest"
				else:
					biome = "mountain"

			var rec := {
				"id": "hex_%d" % hex_index,
				"coord": coord,
				"biome": biome,
				"is_center": is_center,
				"is_zone": false,
				"location_name": "",
				"active_mission": null,
				"base_path": "",
				"base_rot_y": 0.0,
				"topper_paths": [],
			}
			recs.append(rec)
			by_coord[coord] = rec
			hex_index += 1

	# Pass 2: coast = GRASS adjacent to sea. Forests and mountains that touch
	# water stay as they are (reads as cliffs); beaches only on open grass.
	for rec in recs:
		if rec.biome != "grass":
			continue
		if not _sea_neighbors_of(rec, by_coord).is_empty():
			rec.biome = "coast"

	# Pass 3: settlements on land, spaced apart
	_place_settlements(recs)

	# Pass 4: coast rotation toward actual adjacent water
	for rec in recs:
		if rec.biome == "coast":
			rec.base_rot_y = _coast_rotation(rec, by_coord)

	return recs


func _place_settlements(recs: Array) -> void:
	var candidates := []
	for rec in recs:
		if rec.is_center or rec.biome == "sea" or rec.biome == "coast":
			continue
		if _hex_distance(rec.coord, CENTER_COORD) < settlement_min_spacing:
			continue
		candidates.append(rec)

	var buildings := ZONE_BUILDINGS.duplicate()
	# Fisher-Yates with the seeded RNG (Array.shuffle() uses the global RNG)
	for i in range(buildings.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = buildings[i]
		buildings[i] = buildings[j]
		buildings[j] = tmp

	var placed := []
	var spacing := settlement_min_spacing
	while placed.size() < settlement_count and spacing >= 0:
		var pool := candidates.duplicate()
		while not pool.is_empty() and placed.size() < settlement_count:
			var idx := _rng.randi_range(0, pool.size() - 1)
			var pick: Dictionary = pool[idx]
			pool.remove_at(idx)
			if pick.is_zone:
				continue
			var ok := true
			for z in placed:
				if _hex_distance(pick.coord, z.coord) < spacing:
					ok = false
					break
			if ok:
				pick.is_zone = true
				pick.location_name = "Settlement %d" % (placed.size() + 1)
				pick["zone_building"] = buildings[placed.size() % buildings.size()]
				placed.append(pick)
		# Couldn't fit them all at this spacing — relax and try again.
		spacing -= 1

	if placed.size() < settlement_count:
		push_warning("[HexMapGenerator] Only placed %d/%d settlements." %
			[placed.size(), settlement_count])


# ── Visual resolution (all RNG happens HERE, results stored in records) ──────

func _resolve_visuals() -> void:
	for rec in _records:
		match rec.biome:
			"sea":
				rec.base_path = WATER_SCENE
				if _rng.randf() < sea_decor_chance:
					rec.topper_paths.append(SEA_DECOR[_rng.randi_range(0, SEA_DECOR.size() - 1)])
			"coast":
				rec.base_path = COAST_VARIANTS[_rng.randi_range(0, COAST_VARIANTS.size() - 1)]
			"forest":
				rec.base_path = GRASS_SCENE
				rec.topper_paths.append(FOREST_TOPPERS[_rng.randi_range(0, FOREST_TOPPERS.size() - 1)])
			"mountain":
				rec.base_path = GRASS_SCENE
				rec.topper_paths.append(MOUNTAIN_TOPPERS[_rng.randi_range(0, MOUNTAIN_TOPPERS.size() - 1)])
			"tavern_site":
				rec.base_path = GRASS_SCENE
				rec.topper_paths.append(TAVERN_TOPPER)
				rec.topper_paths.append(HOME_MARKER)
			_:  # plain grass
				rec.base_path = GRASS_SCENE
				if _rng.randf() < grass_decor_chance:
					rec.topper_paths.append(GRASS_DECOR[_rng.randi_range(0, GRASS_DECOR.size() - 1)])

		# Settlement building replaces nature toppers on its hex (no more
		# mine-glued-to-mountain collisions).
		if rec.is_zone:
			rec.topper_paths = [rec.get("zone_building", ZONE_BUILDINGS[0])]


# ── Hex math helpers ──────────────────────────────────────────────────────────

static func _offset_to_axial(c: Vector2i) -> Vector2i:
	return Vector2i(c.x - (c.y - (c.y & 1)) / 2, c.y)


static func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	var aa := _offset_to_axial(a)
	var bb := _offset_to_axial(b)
	var dq := aa.x - bb.x
	var dr := aa.y - bb.y
	return (abs(dq) + abs(dr) + abs(dq + dr)) / 2


static func _neighbors_of(coord: Vector2i) -> Array:
	var deltas: Array = NEIGHBORS_ODD if (coord.y & 1) == 1 else NEIGHBORS_EVEN
	var result := []
	for d in deltas:
		result.append(coord + d)
	return result


func _sea_neighbors_of(rec: Dictionary, by_coord: Dictionary) -> Array:
	var seas := []
	for n in _neighbors_of(rec.coord):
		if by_coord.has(n) and by_coord[n].biome == "sea":
			seas.append(by_coord[n])
	return seas


func _coast_rotation(rec: Dictionary, by_coord: Dictionary) -> float:
	var seas := _sea_neighbors_of(rec, by_coord)
	if seas.is_empty():
		return 0.0
	var here := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
	var dir := Vector3.ZERO
	for s in seas:
		var sp := HexGrid.offset_to_world(s.coord.x, s.coord.y)
		dir += (sp - here).normalized()
	if dir.length() < 0.01:
		# Water on opposite sides cancels out — just face the first one.
		var sp0 := HexGrid.offset_to_world(seas[0].coord.x, seas[0].coord.y)
		dir = (sp0 - here).normalized()
	dir = dir.normalized()
	var angle := atan2(-dir.z, dir.x)
	var step := deg_to_rad(60.0)
	return snappedf(angle, step) + deg_to_rad(coast_mesh_offset_deg)


# ── Scene cache ───────────────────────────────────────────────────────────────

func _load_scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path]


# ── Tile instantiation (shared by reveal + static modes) ──────────────────────

func _instantiate_tile(rec: Dictionary) -> Node3D:
	# the hex look draws its own beaches (hex_look.gd's shoreline), so a coast hex is built as a grass tile, KayKit's
	# coast tile kept hidden under it for key 5 (the record keeps its base_path)
	var swap: bool = _hex_look_on and rec.base_path in HEX_LOOK.COAST
	var packed := _load_scene(HEX_LOOK.GRASS if swap else rec.base_path)
	if packed == null:
		push_error("[HexMapGenerator] Failed to load: " + rec.base_path)
		return null
	var bt := packed.instantiate() as Node3D
	bt.name = rec.id
	bt.rotation.y = rec.get("base_rot_y", 0.0)
	if swap:
		var kk := _load_scene(rec.base_path).instantiate() as Node3D
		kk.name = HEX_LOOK.COAST_SWAP_CHILD
		kk.visible = false
		bt.add_child(kk)
		bt.set_meta(HEX_LOOK.SWAP_META, true)
	for tp in rec.topper_paths:
		var tp_packed := _load_scene(tp)
		if tp_packed != null:
			var topper := tp_packed.instantiate() as Node3D
			if topper.has_method("dress_for"):
				topper.call("dress_for", rec)   # a map town takes its culture's colours (scripts/world/map_town.gd)
			bt.add_child(topper)
	MAP_MARKS.dress(bt, rec)
	if MAP_MARKS.is_up(rec):
		_hill.append(bt)
		_hill_mid = rec.past.mid
	bt.set_meta(HEX_LOOK.INFO_META, _look_info(rec))
	if _hex_look_on:
		HEX_LOOK.dress(bt)
	return bt


func _look_info(rec: Dictionary) -> Dictionary:
	if _by_coord.is_empty():
		for r in _records:
			_by_coord[r.get("coord")] = r
	return HEX_LOOK.tile_info(rec, _by_coord)


## Dev (debug builds): key 5 steps every tile on the map through the looks: painted, octopath, KayKit's own.
func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not OS.is_debug_build() or k == null or not k.pressed or k.echo or k.keycode != KEY_5 or _thread != null:
		return
	HEX_LOOK.dress(self, false)
	var next: int = HEX_LOOK.STYLES.find(HEX_LOOK.style) + 1 if _hex_look_on else 0
	_hex_look_on = next < HEX_LOOK.STYLES.size()
	if _hex_look_on:
		HEX_LOOK.style = HEX_LOOK.STYLES[next]
		HEX_LOOK.set_map(_records, global_position)
		HEX_LOOK.dress(self)
	look_changed.emit()
	print("[HexMapGenerator] hex look: %s" % [HEX_LOOK.style if _hex_look_on else "off (KayKit)"])


## True while the map wears the painted look (its light, its stretched hexes).
func is_painted() -> bool:
	return _hex_look_on and HEX_LOOK.style == HEX_LOOK.PAINTED


# ── Teardown ──────────────────────────────────────────────────────────────────

func _clear_map() -> void:
	for tw in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	for gt in _grass_tiles:
		if is_instance_valid(gt):
			gt.queue_free()
	_grass_tiles.clear()
	for bt in _biome_tiles:
		if is_instance_valid(bt):
			bt.queue_free()
	_biome_tiles.clear()
	_hill.clear()
	_records.clear()


# ── Reveal coroutine ──────────────────────────────────────────────────────────

func _run_reveal() -> void:
	_is_revealing = true
	_spawn_all_tiles()

	# Phase: spin
	var hold: float = TOTAL_ROTATIONS * SPIN_PERIOD
	for gt in _grass_tiles:
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.tween_property(gt, "rotation:x", TOTAL_ROTATIONS * TAU, hold) \
			 .from(0.0).set_trans(Tween.TRANS_LINEAR)

	await get_tree().create_timer(hold).timeout

	if _grass_tiles.is_empty():
		_is_revealing = false
		return

	# Phase: swap
	var swap_rot: float = TOTAL_ROTATIONS * TAU
	for i in _records.size():
		var bt: Node3D = _biome_tiles[i]
		if bt == null:
			continue
		bt.rotation.x = swap_rot
		_grass_tiles[i].visible = false
		bt.visible = true

	for gt in _grass_tiles:
		if is_instance_valid(gt):
			gt.queue_free()
	_grass_tiles.clear()

	# Phase: settle
	var final_rot: float = (TOTAL_ROTATIONS + SETTLE_ROT_EXTRA) * TAU
	for bt in _biome_tiles:
		if bt == null:
			continue
		var tween := create_tween()
		_active_tweens.append(tween)
		tween.set_parallel(true)
		tween.tween_property(bt, "rotation:x", final_rot, SETTLE_ROT_EXTRA * SPIN_PERIOD) \
			 .from(swap_rot).set_trans(Tween.TRANS_LINEAR)
		tween.tween_property(bt, "position:y", 0.0, SETTLE_DURATION) \
			 .from(LIFT_Y).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(SETTLE_DURATION).timeout
	_is_revealing = false
	reveal_finished.emit()


# ── Async reveal (New Game's map table, 2026-11-29) ──────────────────────────
# Raphael: "Another world" showed a second of nothing before the spin that is meant to hide the loading; the spin must
# start first. So no frame blocks here: prepare_async() builds the records on a worker thread (World Gen v2 touches no
# node), then spawns the tiles SPAWN_BUDGET_USEC a frame under a hidden Tiles node, lifted and turned as the swap shows
# them; reveal_async() spins a cover meanwhile (the last world's map, or this map's own grass on a first reveal) and,
# once both are done and a whole spin has played, swaps cover for tiles edge-on (one visibility switch each) and
# settles them as _run_reveal() does; the cover is freed a slice per frame after (a whole world freed at once stalled a
# frame by ~0.5 s). Call prepare_async() first, then reveal_async(): prepare_async() clears the map, tweens included.

## Builds the records off the main thread and spawns every tile, a slice per frame, under a hidden Tiles node.
## own_cover: first a GrassCover of grass tiles (lifted, shown) for reveal_async() to spin. Emits records_ready, then
## prepared.
func prepare_async(own_cover: bool) -> void:
	_prepared = false
	if randomize_seed_on_generate:
		map_seed = randi()
	_clear_map()
	_tiles_root = Node3D.new()
	_tiles_root.name = "Tiles"
	_tiles_root.visible = false   # shown in one switch at the swap
	add_child(_tiles_root)
	if own_cover:
		_cover_root = Node3D.new()
		_cover_root.name = "GrassCover"
		add_child(_cover_root)
	_thread = Thread.new()
	_thread.start(_generate_records)
	while _thread.is_alive():
		if not await _next_frame():
			return
	_thread.wait_to_finish()
	_thread = null
	if _hex_look_on and own_cover:
		HEX_LOOK.set_map(_records, global_position)   # no other world on show: the shoreline mask can switch now
	records_ready.emit()
	var slice := Time.get_ticks_usec()
	if own_cover:
		for rec in _records:
			var gt := _grass_tile(rec)
			_cover_root.add_child(gt)
			_grass_tiles.append(gt)
			if _is_revealing:
				_spin(gt)   # the spin already started: join it in phase
			if Time.get_ticks_usec() - slice > SPAWN_BUDGET_USEC:
				if not await _next_frame():
					return
				slice = Time.get_ticks_usec()
	while hold_build:
		if not await _next_frame():
			return
	slice = Time.get_ticks_usec()
	var swap_rot: float = TOTAL_ROTATIONS * TAU
	for rec in _records:
		var bt := _instantiate_tile(rec)
		_biome_tiles.append(bt)
		if bt != null:
			var pos := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
			pos.y = LIFT_Y
			bt.position = pos
			bt.rotation.x = swap_rot   # as the swap shows it: edge-on, a quarter turn in
			_tiles_root.add_child(bt)
			if rec.is_center or rec.is_zone:
				_make_tile_clickable(bt, rec)
		if Time.get_ticks_usec() - slice > SPAWN_BUDGET_USEC:
			if not await _next_frame():
				return
			slice = Time.get_ticks_usec()
	_hang_hill(_tiles_root)
	_prepared = true
	prepared.emit()


## Spins the cover from now on, every tile in one phase: `cover_map`'s tiles (the last world, lifted to LIFT_Y), or
## with none this map's own grass (tiles spawned later join in). Once prepare_async() is done and TOTAL_ROTATIONS
## turns have played, at the next quarter turn the cover is hidden and the new tiles shown, then they settle. Emits
## swapped, then reveal_finished. The cover is freed a slice per frame: its own grass during the settle, cover_map after.
func reveal_async(cover_map: Node3D = null) -> void:
	_is_revealing = true
	_spin_t0 = Time.get_ticks_usec()
	if cover_map != null:
		cover_map.call("drop_hill")
	var cover: Array = cover_map.call("tile_nodes") if cover_map != null else _grass_tiles
	for n in cover:
		if is_instance_valid(n):
			_spin(n)
			if cover_map != null:
				var lift := create_tween()
				_active_tweens.append(lift)
				lift.tween_property(n, "position:y", LIFT_Y, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var hold: float = TOTAL_ROTATIONS * SPIN_PERIOD
	while not _prepared or hold_reveal or _spin_seconds() < hold:
		if not await _next_frame():
			return
	var wait := fposmod(SWAP_PHASE * SPIN_PERIOD - _spin_seconds(), SPIN_PERIOD)
	if wait > 0.001:
		await get_tree().create_timer(wait).timeout
	if not is_inside_tree():
		return

	# Phase: swap (the cover edge-on, a quarter turn in)
	for tw in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	if cover_map != null and is_instance_valid(cover_map):
		cover_map.visible = false
	_grass_tiles.clear()
	if _cover_root != null:
		var own := _cover_root
		_cover_root = null
		own.visible = false
		_free_sliced(own)   # freed during the settle (not awaited): done before the next world can be asked for
	if _hex_look_on:
		HEX_LOOK.set_map(_records, global_position)
	_tiles_root.visible = true
	swapped.emit()

	# Phase: settle (as _run_reveal's tweens draw it, one method tween for every tile)
	var settle := create_tween()
	_active_tweens.append(settle)
	settle.tween_method(_settle_step.bind(_biome_tiles.filter(func(x): return x != null)), 0.0, SETTLE_DURATION, SETTLE_DURATION)
	await settle.finished
	raise_hill(HILL_RISE)
	_is_revealing = false
	reveal_finished.emit()
	if cover_map != null and is_instance_valid(cover_map):
		await _free_sliced(cover_map)


## The settle at `elapsed` seconds, on every tile: the last SETTLE_ROT_EXTRA turn (linear) and the drop from LIFT_Y
## (quadratic ease-out), as _run_reveal()'s two tweens a tile have it.
func _settle_step(elapsed: float, tiles: Array) -> void:
	var rot: float = (TOTAL_ROTATIONS + SETTLE_ROT_EXTRA * minf(elapsed / (SETTLE_ROT_EXTRA * SPIN_PERIOD), 1.0)) * TAU
	var k := 1.0 - clampf(elapsed / SETTLE_DURATION, 0.0, 1.0)
	var y := LIFT_Y * k * k
	for bt in tiles:
		bt.rotation.x = rot
		bt.position.y = y


# ── The hill in the air (map_marks.gd) ────────────────────────────────────────

## Its rock and the hole it left, unseen until it goes up; its tiles are among the map's own.
func _hang_hill(parent: Node3D) -> void:
	if _hill.is_empty():
		return
	for path in [MAP_MARKS.ISLE_ROCK, MAP_MARKS.ISLE_PIT]:
		var n := _load_scene(path).instantiate() as Node3D
		n.position = HexGrid.offset_to_world(int(_hill_mid[0]), int(_hill_mid[1]))
		n.visible = false
		parent.add_child(n)
	_hill_rock = parent.get_child(-2)
	_hill_pit = parent.get_child(-1)


## Off it goes, in `seconds` (0: it is up already); then it bobs.
func raise_hill(seconds: float) -> void:
	if _hill.is_empty():
		return
	_hill_rock.visible = true
	_hill_pit.visible = true
	_float_hill(MAP_MARKS.HIGH if seconds <= 0.0 else 0.0)
	if seconds <= 0.0:
		_bob_hill()
		return
	var up := _hill_tween()
	up.tween_method(_float_hill, 0.0, MAP_MARKS.HIGH, seconds)
	up.tween_callback(_bob_hill)


func _bob_hill() -> void:
	var bob := _hill_tween().set_loops()
	bob.tween_method(_float_hill, MAP_MARKS.HIGH, MAP_MARKS.HIGH + HILL_BOB, HILL_BOB_SECONDS)
	bob.tween_method(_float_hill, MAP_MARKS.HIGH + HILL_BOB, MAP_MARKS.HIGH, HILL_BOB_SECONDS)


func _hill_tween() -> Tween:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_active_tweens.append(tw)
	return tw


func _float_hill(y: float) -> void:
	for t in _hill:
		t.position.y = y
	_hill_rock.position.y = y
	_hill_pit.scale.y = clampf(y, 0.02, 1.0)   # its rim would stick out of the grass before the hill is off it


## Before this map's tiles spin as the next world's cover: they are only tiles again.
func drop_hill() -> void:
	if _hill.is_empty():
		return
	for tw in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	_hill.clear()
	_hill_rock.visible = false
	_hill_pit.visible = false


## Frees `node` and everything under it SPAWN_BUDGET_USEC a frame, tile by tile (a container's tiles one at a time).
func _free_sliced(node: Node) -> void:
	var slice := Time.get_ticks_usec()
	for c in node.get_children():
		var parts: Array = c.get_children() if c.get_child_count() > 64 else []   # a Tiles / GrassCover node
		for part in parts:
			if is_instance_valid(part):
				part.free()
			if Time.get_ticks_usec() - slice > SPAWN_BUDGET_USEC:
				if not await _next_frame() or not is_instance_valid(node):
					return
				slice = Time.get_ticks_usec()
		if is_instance_valid(c):
			c.free()
		if Time.get_ticks_usec() - slice > SPAWN_BUDGET_USEC:
			if not await _next_frame() or not is_instance_valid(node):
				return
			slice = Time.get_ticks_usec()
	if is_instance_valid(node):
		node.free()


## The tiles on show (the real ones, once revealed): New Game's table spins them as the next world's cover.
func tile_nodes() -> Array:
	return _biome_tiles.filter(func(t): return t != null and is_instance_valid(t))


## One turn of the spin, looping, started at the phase every spinning tile shares (since reveal_async began).
func _spin(n: Node3D) -> void:
	var phase := fposmod(_spin_seconds(), SPIN_PERIOD) / SPIN_PERIOD * TAU
	var tw := create_tween().set_loops()
	_active_tweens.append(tw)
	tw.tween_property(n, "rotation:x", phase + TAU, SPIN_PERIOD).from(phase).set_trans(Tween.TRANS_LINEAR)


func _spin_seconds() -> float:
	return (Time.get_ticks_usec() - _spin_t0) / 1000000.0


## A grass placeholder for the spin, lifted (as _spawn_all_tiles makes them).
func _grass_tile(rec: Dictionary) -> Node3D:
	var pos := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
	pos.y = LIFT_Y
	var gt := _load_scene(GRASS_SCENE).instantiate() as Node3D
	gt.name = rec.id + "_grass"
	if _hex_look_on:
		HEX_LOOK.dress(gt)
	gt.position = pos
	return gt


## Waits one frame; false when this map has left the tree (Back mid-build): the coroutine stops there.
func _next_frame() -> bool:
	if not is_inside_tree():
		return false
	await get_tree().process_frame
	return is_inside_tree()


## A map freed mid-build waits for its records thread (a thread must be joined).
func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
		_thread = null


func _spawn_all_tiles() -> void:
	for i in _records.size():
		var rec: Dictionary = _records[i]
		var base_pos := HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
		base_pos.y = LIFT_Y

		# Grass placeholder (spin phase)
		var gt := _load_scene(GRASS_SCENE).instantiate() as Node3D
		gt.name = rec.id + "_grass"
		if _hex_look_on:
			HEX_LOOK.dress(gt)
		gt.position = base_pos
		add_child(gt)
		_grass_tiles.append(gt)

		# Real tile, hidden until swap
		var bt := _instantiate_tile(rec)
		if bt == null:
			_biome_tiles.append(null)
			continue
		bt.position = base_pos
		bt.visible = false
		add_child(bt)
		_biome_tiles.append(bt)

		if rec.is_center or rec.is_zone:
			_make_tile_clickable(bt, rec)


# ── Static display mode (renders WorldManager.world_map exactly as stored) ────

func display_stored_world() -> void:
	var stored: Array = WorldManager.world_map
	if stored.is_empty():
		push_warning("[HexMapGenerator] display_mode: WorldManager.world_map is empty — nothing to render.")
		return
	_records = stored.duplicate(true)
	_by_coord = {}
	# Saves store topper paths; an older save still names the stock KayKit tavern. The home hex is
	# an art swap (Story 25.8), not a generation choice, so its toppers follow the current art on
	# the render copy only — WorldManager.world_map is never rewritten here.
	for rec in _records:
		rec.topper_paths = home_toppers_for(rec)
	if _hex_look_on:
		HEX_LOOK.set_map(_records, global_position)
	_spawn_tiles_static()


## The toppers to render for a stored record: the tavern hex always shows the current home art; the ruin, until it is found
## (Story 10.9), shows its land instead: trees, a mountain, or bare ground. The record keeps the ruin's model.
static func home_toppers_for(rec: Dictionary) -> Array:
	if rec.get("is_center", false):
		return [TAVERN_TOPPER, HOME_MARKER]
	if rec.get("is_ruin", false) and not rec.get("ruin_discovered", false):
		match str(rec.get("biome", "")):
			"forest": return [FOREST_TOPPERS[0]]
			"mountain": return [MOUNTAIN_TOPPERS[0]]
		return []
	return rec.get("topper_paths", [])


func _spawn_tiles_static() -> void:
	for rec in _records:
		if rec.get("base_path", "") == "":
			push_warning("[HexMapGenerator] Record %s has no base_path — old-format save?" % rec.get("id", "?"))
			continue
		var bt := _instantiate_tile(rec)
		if bt == null:
			_biome_tiles.append(null)
			continue
		bt.position = HexGrid.offset_to_world(rec.coord.x, rec.coord.y)
		bt.visible = true
		add_child(bt)
		_biome_tiles.append(bt)
		_add_hover_area(bt, rec)
	_hang_hill(self)
	for rec in _records if not _hill.is_empty() else []:   # the hole can be pointed at too
		if MAP_MARKS.is_up(rec):
			_add_hover_area(_hill_pit, rec).position = HexGrid.offset_to_world(rec.coord.x, rec.coord.y) - _hill_pit.position
	raise_hill(0.0)


# ── Interactive click volumes ─────────────────────────────────────────────────

func _add_hover_area(tile: Node3D, rec: Dictionary) -> Area3D:
	var area := Area3D.new()
	area.name = "HoverArea"
	area.set_meta("hex_id", rec["id"])
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.0
	shape.height = 1.0
	col.shape = shape
	area.add_child(col)
	tile.add_child(area)
	return area


func _make_tile_clickable(tile: Node3D, rec: Dictionary) -> void:
	var area := Area3D.new()
	area.name = "ClickArea"
	area.input_ray_pickable = true
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 1.0
	shape.height = 1.0
	col.shape = shape
	area.add_child(col)
	tile.add_child(area)
	area.input_event.connect(_on_tile_input_event.bind(rec))


func _on_tile_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int, rec: Dictionary) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if rec.is_center:
			print("[HexMapGenerator] Tavern hex clicked: ", rec.id)
			tavern_hex_selected.emit(rec)
		elif rec.is_zone:
			print("[HexMapGenerator] Zone settlement clicked: ", rec.location_name, " at ", rec.coord)


func get_records() -> Array:
	return _records
