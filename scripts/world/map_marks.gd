# map_marks.gd — what a world's history left on its map (2026-12-30, Raphael: "now put the history's marks on the map"):
# towns that stayed ruins, burned houses in towns that were lived in again, pillars gone dark, a hill up in the air.
# world_history.gd's marks() names them; write() puts each into its hex's record as rec["past"] (plain data, saved with
# the world; a save or a world without a history has none and looks as it did). HexMapGenerator dresses each tile with
# dress() and hangs the hill; map_places.gd has the words. Models: tools/blender/map_landmarks/build_history_marks.py.
# Loaded by path, no class_name.
extends RefCounted

const WORLD_HISTORY := preload("res://scripts/world/world_history.gd")
const DIR := "res://assets/environment/custom/map_marks/"
const RUINS_BURNED := DIR + "ruins_burned.gltf"
const RUINS_EMPTY := DIR + "ruins_empty.gltf"
const BURNED_HOUSE := DIR + "burned_house.gltf"
const ISLE_ROCK := DIR + "isle_rock.gltf"
const ISLE_PIT := DIR + "isle_pit.gltf"
const RUIN := "town_ruin"             # its record's "monument"
const HIGH := WORLD_HISTORY.HILL_HIGH
const BLACK_YEARS := 100              # so long a fire still shows: black ruins, burned houses in a town
const DARK_GLASS := Color(0.13, 0.13, 0.15)

static var _dark: StandardMaterial3D = null


## Puts the history's marks into the records; an emptied town's becomes a monument, a ruin nobody lives in.
static func write(by_coord: Dictionary, marks: Array) -> void:
	for m in marks:
		var rec = by_coord.get(m.at)
		if not rec is Dictionary:
			continue
		rec["past"] = m.past
		if m.past.kind == "ruin":
			rec["is_zone"] = false
			rec["location_name"] = ""
			for key in ["town_tier", "town_variant", "zone_building"]:
				rec.erase(key)
			rec["monument"] = RUIN
			rec["monument_name"] = "The Ruins of %s" % m.past.name   # DRAFT
			rec["topper_paths"] = [RUINS_BURNED if m.past.how in ["burned", "dragon"] and shows_fire(m.past.y) else RUINS_EMPTY]


## What the history says about this hex, or {}.
static func past(rec: Dictionary) -> Dictionary:
	var p = rec.get("past")
	return p if p is Dictionary else {}


## Is this one of the hexes up in the air?
static func is_up(rec: Dictionary) -> bool:
	return past(rec).get("kind", "") == "isle"


static func shows_fire(year) -> bool:
	return WORLD_HISTORY.YEARS - int(year) <= BLACK_YEARS


## A tile and its toppers, just made: a town that burned not long ago keeps some black houses, an opened pillar is dark.
static func dress(tile: Node3D, rec: Dictionary) -> void:
	var p := past(rec)
	if p.get("kind", "") == "town" and has_burned_houses(rec):
		var homes := tile.find_children("home_*", "Node3D", true, false).filter(func(n): return n.scene_file_path != "")
		for home in homes.slice(-2 if homes.size() > 2 else -1):
			var black := (load(BURNED_HOUSE) as PackedScene).instantiate() as Node3D
			black.name = "burned_house"
			black.transform = home.transform
			home.get_parent().add_child(black)
			home.free()
	elif p.get("kind", "") == "dark":
		if _dark == null:
			_dark = StandardMaterial3D.new()
			_dark.albedo_color = DARK_GLASS
			_dark.roughness = 0.5
		for mi in tile.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if m != null and m.emission_enabled:
					mi.set_surface_override_material(i, _dark)


## Does the town show the fire it had? A city's keep and quarters are stone and stand.
static func has_burned_houses(rec: Dictionary) -> bool:
	var p := past(rec)
	return p.has("burned") and shows_fire(p.burned) and str(rec.get("town_tier", "")) in ["hamlet", "town"]
