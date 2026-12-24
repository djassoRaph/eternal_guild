# map_places.gd — what the world map says about its settlements and monuments (2026-11-08): the hover's one line and
# the click panel's extra lines, shared by the map table (New Game, scripts/world/map_table.gd) and the hall's World
# Map (scenes/world/world_map_board.gd). World Gen v2 sets the record keys (town_tier, town_variant, city_of,
# monument, monument_name, landmark, landmark_name). DRAFT words throughout. Loaded by path, no class_name.
extends RefCounted

const TIERS := {"hamlet": "a hamlet", "town": "a town", "city": "a city", "city_quarter": "a city"}
const MONUMENT_LINES := {
	"prior_pillar": "An old Prior pillar. Its hourglass still glows; nobody remembers what it was for.",
	"standing_stones": "Standing stones, older than any town. One carving on the altar still glows.",
	"watchtower": "A watchtower over the coast and the roads. Someone still keeps its fire.",
	"hermit_tower": "A lone tower far from any town. A lantern burns at the top every night.",
	# 2026-12-01, World Gen v2's MONUMENTS_LATE
	"cold_hearth": "A guild tavern burned out long ago. Its fire is cold, but the Prior pillar at its heart still glows.",
	"master_dojo": "A walled training hall on a hill. A gong sounds there at dawn.",
	"fallen_colossus": "A giant Prior statue, fallen in three pieces. One stone hand still reaches for the sky.",
	"cult_altar": "Black stones round a chained altar. The sigil in the ground glows red at night.",
	"refugee_camp": "Patched tents and wagons by the road: families from the villages that went silent.",
}
const LANDMARK_LINES := {
	"demon_crypt": "A ruined crypt. A red glow rises from the stairs below.",
	"dragon_lair": "A cave in the crag, scorched black. Bones lie at its mouth.",
	"bandit_hideout": "A bandit camp behind sharpened logs.",
	"goblin_warren": "A mound burrowed full of goblin holes.",
	"slime_bog": "A murky bog. Something glistens in the shallows.",
	"herb_glade": "A quiet glade where healers' herbs grow.",
	"broken_caravan": "Wagons left on the road, one on its side, the cargo spilled. Tracks run off into the trees.",
}
## A landmark's or a monument's kind in a few words (the map table's "Work nearby" lines, 2026-11-29). DRAFT.
const KIND_WORDS := {
	"demon_crypt": "a demon crypt", "dragon_lair": "a dragon's lair", "bandit_hideout": "a bandit hideout",
	"goblin_warren": "a goblin warren", "slime_bog": "a slime bog", "herb_glade": "an herb glade",
	"prior_pillar": "an old Prior pillar", "standing_stones": "standing stones", "watchtower": "a watchtower",
	"hermit_tower": "the Hermit's Tower",
	"cold_hearth": "the Cold Hearth", "master_dojo": "the master's dojo", "fallen_colossus": "a fallen colossus",
	"cult_altar": "a cult altar", "refugee_camp": "a refugee camp", "broken_caravan": "a lost caravan",
}
const TOWN_LINES := {
	"city": ["The seat of its land: a keep, with quarters round it."],
	"town": ["A market town.", "A church town round an old Prior pillar."],
	"hamlet": ["A few houses round a well.", "A few houses and a windmill."],
}


## The hover's line for a settlement ("Barst, a city") or a monument ("The Ellowmere Ring"), or "" for any other hex.
## A settlement from before 2026-11-08 has no size: just its name.
static func short_line(rec: Dictionary) -> String:
	if rec.has("monument"):
		return str(rec.get("monument_name", "A monument"))
	if rec.has("landmark"):
		return str(rec.get("landmark_name", "A landmark"))
	if rec.get("is_zone", false) and str(rec.get("location_name", "")) != "":
		var tier := str(rec.get("town_tier", ""))
		return "%s, %s" % [rec.location_name, TIERS[tier]] if TIERS.has(tier) else str(rec.location_name)
	return ""


## The click panel's lines about the place itself (none for an ordinary hex).
static func detail_lines(rec: Dictionary) -> Array:
	if rec.has("monument"):
		var m: String = MONUMENT_LINES.get(str(rec.monument), "")
		return [m] if m != "" else []
	if rec.has("landmark"):
		var l: String = LANDMARK_LINES.get(str(rec.landmark), "")
		return [l] if l != "" else []
	if not rec.get("is_zone", false):
		return []
	var tier := str(rec.get("town_tier", ""))
	if tier == "city_quarter":
		return ["A quarter of %s." % str(rec.get("location_name", "the city"))]
	var lines: Array = TOWN_LINES.get(tier, [])
	if lines.is_empty():
		return []
	return [lines[clampi(int(rec.get("town_variant", 0)), 0, lines.size() - 1)]]
