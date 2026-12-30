# File: systems/WorldManager.gd

# WorldManager.gd - Singleton Autoload
# Authoritative source for the current world state, including the map,
# settlements, and points of interest. It loads the core world data
# that the generator will use.
extends Node

# --- World State Data ---
const MAP_MARKS := preload("res://scripts/world/map_marks.gd")   # what the world's history did to a hex

var world_map: Array = []
var capitals: Array = []
var landmarks: Array = []
var chosen_center: Dictionary = {}   # the tavern_site hex the player picked
## The big events of the world's history, as New Game's table told them (world_story.gd): {"name", "years", "events"}; {} in
## a world from before 2026-12-29.
var world_story: Dictionary = {}
var overheard_rumours: Array = []    # Story 8.5 — eavesdropped rumours; drained by the Latest News feed (Epic 6)

# --- Loaded Game Data ---
var capital_definitions: Dictionary = {}
var faction_data: Dictionary = {}
const CAPITALS_DATA_PATH = "res://data/settlements/capitals.json"
const FACTIONS_DATA_PATH = "res://data/config/factions.json"
const HEX_GENERATOR_PATH = "res://scripts/world/HexMapGenerator.gd"   # owns the ruin rule (Story 25.2)


func _ready():
	_load_capital_definitions()
	load_faction_data()

# Called by the world map when the player confirms their tavern spot,
# and by GameManager.load_save_data() when restoring from a save file.
func set_generated_world(records: Array, center: Dictionary, story: Dictionary = {}) -> void:
	world_map = records.duplicate(true)
	chosen_center = center.duplicate(true)
	world_story = story.duplicate(true)
	print("[WorldManager] Stored world: ", world_map.size(), " hexes. Center: ", chosen_center.get("id", "?"))


func get_save_data() -> Dictionary:
	var serialized: Array = []
	for rec in world_map:
		var copy = rec.duplicate(true)
		var c = copy.get("coord")
		if c is Vector2i or c is Vector2:
			copy["coord"] = [c.x, c.y]
		serialized.append(copy)
	# Story 11.2: the Latest News rumours (Story 8.5) belong to the run, so they are saved with the world.
	return {"world_map": serialized, "chosen_center": chosen_center.duplicate(true),
		"overheard_rumours": overheard_rumours.duplicate(), "world_story": world_story.duplicate(true)}


func load_save_data(data: Dictionary) -> void:
	var records: Array = data.get("world_map", [])
	for rec in records:
		var c = rec.get("coord")
		if c is Array and c.size() == 2:
			rec["coord"] = Vector2i(int(c[0]), int(c[1]))
	world_map = records
	chosen_center = data.get("chosen_center", {})
	var rumours = data.get("overheard_rumours", [])   # a save from before Story 11.2 has none
	overheard_rumours = (rumours as Array).filter(func(r): return r is String) if rumours is Array else []
	var story = data.get("world_story", {})   # a save from before 2026-12-29 has none
	world_story = story if story is Dictionary else {}
	print("[WorldManager] Restored world: ", world_map.size(), " hexes, ", overheard_rumours.size(), " rumours")
	_reserve_ruin_if_missing()


## Story 11.2: what belongs to one run and isn't the map itself (New Game).
func reset_run_state() -> void:
	overheard_rumours.clear()


## Story 11.2 review (P13): a loaded save without a world keeps nothing of the run before it.
func clear_world() -> void:
	world_map = []
	chosen_center = {}
	world_story = {}
	reset_run_state()


## Saves made before Story 25.2 have no Prior Ruins hex: reserve one now with the generator's own
## rule (HexMapGenerator.pick_ruin_hex, no RNG draw). The seed isn't saved, so the pick key is the
## record count, and the same save always gets the same hex.
func _reserve_ruin_if_missing() -> void:
	if world_map.is_empty() or world_map.any(func(r): return r.get("is_ruin", false)):
		return
	var gen_script = load(HEX_GENERATOR_PATH)
	var center := _center_coord()
	for rec in world_map:
		if rec.get("is_center", false):
			center = _coord_of(rec)
			break
	var pick: Dictionary = gen_script.pick_ruin_hex(world_map, center, world_map.size())
	if pick.is_empty():
		push_warning("[WorldManager] ruin: this save has no free land hex next to the tavern — none reserved.")
		return
	gen_script.mark_ruin(pick)
	print("[WorldManager] Reserved ruin: %s at %s (the save predates Story 25.2)" % [pick.get("id", "?"), str(pick.get("coord"))])


## Story 10.9: the hidden ruin beside the tavern is found. The record it was hidden on, now `ruin_discovered`; {} when there
## is none (found already, or a world with no ruin).
func reveal_ruin() -> Dictionary:
	for rec in world_map:
		if rec.get("is_ruin", false) and not rec.get("ruin_discovered", false):
			rec["ruin_discovered"] = true
			return rec
	return {}


## Can this hex hold a generic mission? Not the tavern, a settlement, a locked hex, the sea,
## the reserved Prior Ruins hex (hidden until discovered, Story 6.2 / 25.2), anything beyond the Chasm (the dark land), or
## the hill in the air (map_marks.gd).
## Static so the headless failsafe suite can test it without the DataManager autoload.
static func is_mission_eligible(hex: Dictionary) -> bool:
	return not (hex.get("is_center", false) or hex.get("is_zone", false) or hex.get("locked", false)
		or hex.get("biome", "") == "sea" or hex.get("is_ruin", false) or hex.get("beyond", false)
		or MAP_MARKS.is_up(hex))


## Story 9.4: a quest hook's contract (it carries a hook_id): a refresh keeps it on its hex until GameManager expires it.
static func holds_hook(hex: Dictionary) -> bool:
	var m = hex.get("active_mission")
	return m is Dictionary and str(m.get("hook_id", "")) != ""


func assign_missions_to_hexes(missions: Array) -> void:
	if world_map.is_empty():
		return
	# Clear old, non-locked assignments (Story 9.4: a quest hook's contract stays for its window).
	for hex in world_map:
		if not hex.get("locked", false) and not holds_hook(hex):
			hex["active_mission"] = null

	# Eligible hexes, each annotated with its hex-distance from the tavern.
	var center_coord := _center_coord()
	var eligible: Array = []
	for hex in world_map:
		if not is_mission_eligible(hex) or holds_hook(hex):
			continue
		eligible.append({"hex": hex, "d": _hex_distance(center_coord, _coord_of(hex))})
	if eligible.is_empty():
		return
	var max_d := 1
	for e in eligible:
		max_d = maxi(max_d, e["d"])

	# Place each mission near its "reach" — a distance that scales with the quest's
	# duration (and a little with danger). Short/easy quests land close to the tavern;
	# long/dangerous ones sit farther out. Fixes 1-day quests spawning across the map.
	var used := {}
	var placed := 0
	for mission in missions:
		var band := _distance_band_for(mission, max_d)
		# Story 6.10: the first board's job aims at the near end of its band, every other one anywhere in it.
		var target := band.x if is_same(mission.get("first_board"), true) else randf_range(band.x, band.y)
		var idx := _pick_hex(eligible, used, mission, band, target)
		if idx == -1:
			if only_there(mission):
				continue  # its place isn't free; the others still have theirs
			break  # every eligible hex is taken
		eligible[idx]["hex"]["active_mission"] = mission
		used[idx] = true
		placed += 1
	print("[WorldManager] Assigned ", placed, " missions (distance-aware, max reach ", max_d, ") to hex tiles")


func assign_one_mission(mission: Dictionary) -> bool:
	"""Place a single mission on the nearest free eligible hex, using the same distance-band
	logic as assign_missions_to_hexes() — but additive-only (never clears other hexes' missions).
	Used for rumour-triggered mission spawns (Epic 6 / eavesdropping patch point). Returns false
	if there's no world yet or no free hex to place it on."""
	if world_map.is_empty():
		return false

	var center_coord := _center_coord()
	var eligible: Array = []
	for hex in world_map:
		if not is_mission_eligible(hex):
			continue
		if hex.get("active_mission", null) != null:
			continue
		eligible.append({"hex": hex, "d": _hex_distance(center_coord, _coord_of(hex))})
	if eligible.is_empty():
		return false

	var max_d := 1
	for e in eligible:
		max_d = maxi(max_d, e["d"])

	var band := _distance_band_for(mission, max_d)
	var target := randf_range(band.x, band.y)
	var idx := _pick_hex(eligible, {}, mission, band, target)
	if idx == -1:
		return false

	eligible[idx]["hex"]["active_mission"] = mission
	return true


## 2026-11-30 (Listen for work): place a single mission on a free eligible hex near `around_hex_id` (the town someone
## listened in), its reach measured from that hex instead of the tavern: the same distance band (_distance_band_for) and
## pick (_pick_hex) as assign_one_mission, and additive-only like it. Returns the hex's id, or "" when there's no world,
## no such hex or no free hex.
func assign_mission_near(mission: Dictionary, around_hex_id: String) -> String:
	if world_map.is_empty() or around_hex_id == "":
		return ""
	var around: Dictionary = {}
	for hex in world_map:
		if hex is Dictionary and str(hex.get("id", "")) == around_hex_id:
			around = hex
			break
	if around.is_empty():
		return ""
	var from := _coord_of(around)
	var eligible: Array = []
	for hex in world_map:
		if not is_mission_eligible(hex) or hex.get("active_mission", null) != null:
			continue
		eligible.append({"hex": hex, "d": _hex_distance(from, _coord_of(hex))})
	if eligible.is_empty():
		return ""
	var max_d := 1
	for e in eligible:
		max_d = maxi(max_d, e["d"])
	var band := _distance_band_for(mission, max_d)
	var idx := _pick_hex(eligible, {}, mission, band, randf_range(band.x, band.y))
	if idx == -1:
		return ""
	eligible[idx]["hex"]["active_mission"] = mission
	return str(eligible[idx]["hex"].get("id", ""))


func _distance_band_for(mission: Dictionary, max_d: int) -> Vector2:
	# Reach grows ~linearly with quest length (hexes per travel-day) plus a touch of danger.
	# Tunable via game_config.json; sensible defaults so no config edit is required.
	var per_day: float = DataManager.get_config("mission_hexes_per_day", 3.0)
	var spread: float = DataManager.get_config("mission_distance_spread", 2.0)
	var dur := float(mission.get("duration_days", 1))
	var danger := float(mission.get("danger", 1))
	var reach := dur * per_day + (danger - 1.0)
	var lo := maxf(1.0, reach - spread)
	var hi := minf(reach + spread, float(max_d))
	if lo > hi:
		lo = hi
	return Vector2(lo, hi)


## 2026-11-08: a contract whose template names a landmark (data/missions/mission_types.json "landmark": "slime_bog") goes
## to a free hex with that landmark (World Gen v2's mission landmarks) when one lies within its band, LANDMARK_SLACK
## hexes of give either side, the one nearest its target. Otherwise to the free hex nearest its target that isn't
## another kind's landmark (no herb-gathering at a demon crypt), and only when there is none, to any free hex.
const LANDMARK_SLACK := 2.0

## 2026-12-27 (the strange places' quests): a template with "only_there": true beside its "monument" goes to such a place or
## nowhere (no purple lake's contract on a plain field). The hexes it may go to, from the tavern: as near as the place is
## (it can't move), and no farther than any contract of its length. Any other mission: its band, with the usual give.
static func only_there(mission: Dictionary) -> bool:
	return is_same(mission.get("only_there"), true)


static func reach_for(mission: Dictionary, band: Vector2) -> Vector2:
	return Vector2(0.0 if only_there(mission) else band.x - LANDMARK_SLACK, band.y + LANDMARK_SLACK)


## Whether an only_there mission has its place in reach of the tavern, free for a contract (true for any other mission).
## A new posting clears the board first; `empty_only`: a contract added to a posted board needs a hex without one.
func has_place_for(mission: Dictionary, empty_only := false) -> bool:
	if not only_there(mission):
		return true
	var kinds = mission.get("monument", [])
	if not kinds is Array:
		return false
	var far := reach_for(mission, _distance_band_for(mission, 1 << 20)).y
	var center := _center_coord()
	for hex in world_map:
		if str(hex.get("monument", "")) in kinds and is_mission_eligible(hex) and not holds_hook(hex) \
				and not (empty_only and hex.get("active_mission") != null) and _hex_distance(center, _coord_of(hex)) <= far:
			return true
	return false


func _pick_hex(eligible: Array, used: Dictionary, mission: Dictionary, band: Vector2, target: float) -> int:
	var tied := _pick_tied(eligible, used, mission, band, target)   # 2026-11-29: a town's or a monument's contract
	if tied != -1 or only_there(mission):
		return tied
	var kind := str(mission.get("landmark", ""))
	if kind != "":
		var best := -1
		var best_diff := INF
		for i in eligible.size():
			if used.has(i) or str(eligible[i]["hex"].get("landmark", "")) != kind:
				continue
			var d := float(eligible[i]["d"])
			if d < band.x - LANDMARK_SLACK or d > band.y + LANDMARK_SLACK:
				continue
			if absf(d - target) < best_diff:
				best_diff = absf(d - target)
				best = i
		if best != -1:
			return best
	var plain := -1
	var plain_diff := INF
	for i in eligible.size():
		var lm := str(eligible[i]["hex"].get("landmark", ""))
		if used.has(i) or (lm != "" and lm != kind):
			continue
		var diff: float = absf(float(eligible[i]["d"]) - target)
		if diff < plain_diff:
			plain_diff = diff
			plain = i
	if plain != -1:
		return plain
	return _closest_unused_to(eligible, used, target)


func _closest_unused_to(eligible: Array, used: Dictionary, target: float) -> int:
	# The free eligible hex whose distance is nearest `target`.
	var best := -1
	var best_diff := INF
	for i in eligible.size():
		if used.has(i):
			continue
		var diff: float = absf(float(eligible[i]["d"]) - target)
		if diff < best_diff:
			best_diff = diff
			best = i
	return best


## 2026-11-29 (Raphael: a place to settle teases the work around it, and the game backs the tease): a template may say
## "posted_by": "town" (the deliveries and escorts) or "monument": [kinds] (data/missions/mission_types.json). A town's
## contract goes to a free hex beside a settlement in its band and says so ("Posted in <town>. " before its
## description, `posted_in` on it); a monument's to a free monument hex of one of its kinds in its band. The same give
## as a landmark (LANDMARK_SLACK), the one nearest its target. Contracts are still rolled at random: this only decides
## where a rolled one goes. Returns -1 for an untied template or none in reach (the caller's plain rules follow).
const TOWN_POST_PREFIX := "Posted in %s. "

func _pick_tied(eligible: Array, used: Dictionary, mission: Dictionary, band: Vector2, target: float) -> int:
	var by_town := str(mission.get("posted_by", "")) == "town"
	var kinds = mission.get("monument", [])
	var by_monument: bool = kinds is Array and not kinds.is_empty()
	if not by_town and not by_monument:
		return -1
	var sides := _town_sides() if by_town else {}
	var reach := reach_for(mission, band)
	var best := -1
	var best_diff := INF
	for i in eligible.size():
		if used.has(i):
			continue
		var hex: Dictionary = eligible[i]["hex"]
		if by_town:
			if str(hex.get("landmark", "")) != "" or not sides.has(_coord_of(hex)):
				continue
		elif not str(hex.get("monument", "")) in kinds:
			continue
		var d := float(eligible[i]["d"])
		if d < reach.x or d > reach.y:
			continue
		if absf(d - target) < best_diff:
			best_diff = absf(d - target)
			best = i
	if best != -1 and by_town and not mission.has("posted_in"):
		var town := str(sides[_coord_of(eligible[best]["hex"])])
		mission["posted_in"] = town
		mission["description"] = (TOWN_POST_PREFIX % town) + str(mission.get("description", ""))
	return best


## Every hex beside a settlement -> that settlement's name (a city's quarters carry the city's), from world_map.
func _town_sides() -> Dictionary:
	if _hex_gen_script == null:
		_hex_gen_script = load(HEX_GENERATOR_PATH)
	var out := {}
	for hex in world_map:
		if not hex.get("is_zone", false):
			continue
		for nb in _hex_gen_script._neighbors_of(_coord_of(hex)):
			if not out.has(nb):
				out[nb] = str(hex.get("location_name", "a town"))
	return out


func _center_coord() -> Vector2i:
	return _coord_to_vec(chosen_center.get("coord"))


func _coord_of(hex: Dictionary) -> Vector2i:
	return _coord_to_vec(hex.get("coord"))


func _coord_to_vec(c) -> Vector2i:
	if c is Vector2i:
		return c
	if c is Vector2:
		return Vector2i(int(c.x), int(c.y))
	if c is Array and c.size() == 2:
		return Vector2i(int(c[0]), int(c[1]))
	# A save writes chosen_center's Vector2i through JSON as the text "(x, y)"; until 2026-11-08 it came
	# back as (0, 0), right only because the tavern sat there (Test 58).
	if c is String:
		var parts: PackedStringArray = c.strip_edges().trim_prefix("(").trim_suffix(")").split(",")
		if parts.size() == 2 and parts[0].strip_edges().is_valid_int() and parts[1].strip_edges().is_valid_int():
			return Vector2i(parts[0].strip_edges().to_int(), parts[1].strip_edges().to_int())
	return Vector2i.ZERO


var _hex_gen_script = null   # HexMapGenerator.gd, loaded on first use by _hex_distance


## Steps between two hexes. The records' coords are odd-r offset (col, row), as HexMapGenerator makes
## them, so this is the generator's own rule (one copy of the hex math). Until 2026-11-08 this read
## them as axial (q, r): 932 of the 1,261 hexes got the wrong distance from the tavern (Test 58).
func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	if _hex_gen_script == null:
		_hex_gen_script = load(HEX_GENERATOR_PATH)
	return _hex_gen_script._hex_distance(a, b)


# --- Data Loading ---
func _load_capital_definitions():
	"""
	Loads the main faction capitals from the JSON file. This is done once
	at startup. This keeps our world generation data-driven and easy to mod.
	"""
	if not FileAccess.file_exists(CAPITALS_DATA_PATH):
		print("WorldManager Error: capitals.json not found at %s" % CAPITALS_DATA_PATH)
		return

	var file = FileAccess.open(CAPITALS_DATA_PATH, FileAccess.READ)
	var content = JSON.parse_string(file.get_as_text())
	if content:
		capital_definitions = content
	else:
		print("WorldManager Error: Failed to parse capitals.json.")


func load_faction_data():
	if not FileAccess.file_exists(FACTIONS_DATA_PATH):
		print("[WorldManager] factions.json not found at ", FACTIONS_DATA_PATH)
		return
	var file = FileAccess.open(FACTIONS_DATA_PATH, FileAccess.READ)
	var content = JSON.parse_string(file.get_as_text())
	if content:
		faction_data = content
		print("[WorldManager] Factions loaded: ", faction_data.get("rival_guild_names", []).size(), " rivals, ", faction_data.get("biomes", []).size(), " biomes")
	else:
		print("[WorldManager] Failed to parse factions.json")
