# map_places.gd — what the world map says about its settlements and monuments (2026-11-08): the hover's one line and
# the click panel's extra lines, shared by the map table (New Game, scripts/world/map_table.gd) and the hall's World
# Map (scenes/world/world_map_board.gd). World Gen v2 sets the record keys (town_tier, town_variant, city_of,
# monument, monument_name, landmark, landmark_name). DRAFT words throughout. Loaded by path, no class_name.
extends RefCounted

const MAP_MARKS := preload("res://scripts/world/map_marks.gd")   # what the world's history did to a hex (rec["past"])
const TODAY := MAP_MARKS.WORLD_HISTORY.YEARS

const TIERS := {"hamlet": "a hamlet", "town": "a town", "city": "a city", "city_quarter": "a city"}
const MONUMENT_LINES := {
	"prior_pillar": "An old Prior pillar. Its hourglass still glows; nobody remembers what it was for.",
	"standing_stones": "Standing stones, older than any town. One carving on the altar still glows.",
	"watchtower": "A watchtower over the coast and the roads. Someone still keeps its fire.",
	"hermit_tower": "A lone tower far from any town. A lantern burns at the top every night.",
	# 2026-12-01, World Gen v2's MONUMENTS_LATE
	"cold_hearth": "A guild tavern burned out long ago. Its fire is cold, but the Prior pillar at its heart still glows.",
	"master_dojo": "A walled training hall on a hill. A gong sounds there at dawn.",
	"fallen_colossus": "A giant Prior statue lies buried here. One stone hand still reaches for the sky, and the rain has made a pond in it.",
	"cult_altar": "Black stones round a chained altar. The sigil in the ground glows red at night.",
	"refugee_camp": "Patched tents and wagons by the road: families from the villages that went silent.",
	# 2026-12-27, World Gen v2's MONUMENTS_STRANGE
	"stone_mushrooms": "Mushrooms as tall as towers, turned to stone long ago. Masons cut them up to make roofs.",
	"purple_lake": "A lake of purple water with a white salt shore. People rake the salt. Nobody drinks the water.",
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
	"stone_mushrooms": "the stone mushrooms", "purple_lake": "a purple lake", "town_ruin": "a ruined town",
}
## What the history did, by its mark's kind; {when} is "in 215, 85 years ago". DRAFT.
const ISLE_NAME := "The Hill in the Air"
const PAST_LINES := {
	"isle": "It came loose from {name} and went up into the air {when}, sheep and all. The hole is still there. So are the sheep.",
	"dark": "An old Prior pillar. Its hourglass went dark {when}, when {by} opened it to see why it glowed.",
	"fire": "A guild tavern that burned down {when}. Its fire is cold, but the Prior pillar at its heart still glows.",
	"stone_mushrooms": "Mushrooms as tall as towers. They came up {when}, and by the autumn they had turned to stone. Masons cut them up to make roofs.",
	"purple_lake": "A lake with a white salt shore. Its water turned purple {when}. People rake the salt. Nobody drinks the water.",
}
const RUIN_LINES := {
	"burned": "{name} burned {when}. Nobody ever built it up again.",
	"dragon": "A dragon came to {name} {when}. The people who got away never came back.",
	"sickness": "The sickness emptied {name} {when}. Nobody has wanted to live there since.",
	"dark": "{name} went silent {when}. Nobody knows what became of its people.",
	"left": "The last families left {name} {when}. There were not enough hands to work the land.",
}
## The dark land over the Chasm (World Gen v2's _dark_land, 2026-12-24): what a `beyond` hex is called and its line. DRAFT.
const BEYOND := {
	"fortress": ["The Demon Lord's Fortress", "Its windows burn red all night. No candle merchant will admit to the account."],
	"chasm": ["The Chasm", "The sea goes over the edge here. Nobody has ever heard it land."],
	"deadland": ["The dark lands", "Ash, black rock, burnt trees. Mapmakers draw this part quickly and from far away."],
}
const BEYOND_CONTRACTS := "No contracts past the Chasm. Not yet."
const TOWN_LINES := {
	"city": ["The seat of its land: a keep, with quarters round it."],
	"town": ["A market town.", "A church town round an old Prior pillar."],
	"hamlet": ["A few houses round a well.", "A few houses and a windmill."],
}


## A hex of the dark land or the Chasm as [name, line]; [] for any other hex (the strait's plain sea too).
static func beyond_words(rec: Dictionary) -> Array:
	if not rec.get("beyond", false):
		return []
	for k in ["fortress", "chasm"]:
		if rec.get(k, false):
			return BEYOND[k]
	return BEYOND.get(str(rec.get("biome", "")), [])


## The hover's line for a settlement ("Barst, a city") or a monument ("The Ellowmere Ring"), or "" for any other hex.
## A settlement from before 2026-11-08 has no size: just its name.
static func short_line(rec: Dictionary) -> String:
	var beyond := beyond_words(rec)
	if not beyond.is_empty():
		return beyond[0]
	if MAP_MARKS.is_up(rec):
		return ISLE_NAME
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
	var beyond := beyond_words(rec)
	if not beyond.is_empty():
		return [beyond[1]]
	var past := MAP_MARKS.past(rec)
	var kind := str(past.get("kind", ""))
	var line: String = RUIN_LINES.get(str(past.get("how", "")), "") if kind == "ruin" \
		else PAST_LINES.get(str(rec.get("monument", "")) if kind == "turned" else kind, "")
	if line != "":
		return [line.format({"when": when(past.y), "name": _mid(str(past.get("name", ""))) if kind == "isle" else str(past.get("name", "")), "by": str(past.get("by", "somebody"))})]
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
	return [lines[clampi(int(rec.get("town_variant", 0)), 0, lines.size() - 1)]] + _town_past(rec, past)


## A town's own years: when it was built, and the last time it burned or stood empty.
static func _town_past(rec: Dictionary, past: Dictionary) -> Array:
	if not past.has("built"):
		return []
	var built := int(past.built)
	var out := "Built this year." if built >= TODAY else "Built in %d." % built
	if past.has("burned"):
		out += " It burned %s%s." % [when(past.burned), ", and some houses were never built up again" if MAP_MARKS.has_burned_houses(rec) else ""]
	elif past.has("empty"):
		out += " It stood empty from %d %s." % [int(past.empty[0]), "until this year" if int(past.empty[1]) >= TODAY else "to %d" % int(past.empty[1])]
	return [out]


## "in 215, 85 years ago" (the story scroll counts to TODAY).
static func when(year) -> String:
	var ago := TODAY - int(year)
	return "this year" if ago <= 0 else ("in %d, a year ago" % int(year) if ago == 1 else "in %d, %d years ago" % [int(year), ago])


## A name inside a sentence: "The Barrow Hills" -> "the Barrow Hills".
static func _mid(place: String) -> String:
	return "the " + place.substr(4) if place.begins_with("The ") else place
