# bake_tavern_navmesh.gd — re-bakes MainTavern's navigation mesh (TavernNavigation) headless and writes it to
# res://tools/tavern/_baked_navmesh.tres, for tools/tavern/patch_navmesh.py to copy into MainTavern.tscn (only the
# NavigationMesh sub-resource's vertices and polygons change: the rest of the scene is left byte for byte).
# The tavern rebuild (2026-11-29): the guild dais, its steps and the stairs changed the walkable floor.
#   "<godot>" --headless --path <project> --script res://tools/tavern/bake_tavern_navmesh.gd
extends SceneTree

const SCENE := "res://scenes/MainTavern.tscn"
const REGION := "SubViewportContainer/SubViewport/TavernNavigation"
const OUT := "res://tools/tavern/_baked_navmesh.tres"


func _initialize() -> void:
	var packed := load(SCENE) as PackedScene
	var root := packed.instantiate()
	get_root().add_child(root)
	await process_frame
	var region := root.get_node_or_null(REGION) as NavigationRegion3D
	if region == null:
		push_error("[bake] no NavigationRegion3D at %s" % REGION)
		quit(1)
		return
	# the second floor isn't walked by NPCs yet: only its posts and the stair's low end (PostsBody) are baked
	var upstairs := region.get_node_or_null("Architecture/SecondFloor/Body") as StaticBody3D
	if upstairs:
		upstairs.collision_layer = 0
	var nm := region.navigation_mesh
	var before := nm.get_polygon_count()
	region.bake_navigation_mesh(false)       # synchronous: parses the region's static colliders as saved
	await process_frame
	nm = region.navigation_mesh
	print("[bake] polygons %d -> %d, vertices %d" % [before, nm.get_polygon_count(), nm.get_vertices().size()])
	var err := ResourceSaver.save(nm, OUT)
	print("[bake] saved %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)
