# PlayerManager.gd
# AUTOLOAD SINGLETON - Add to Project Settings > Autoload as "PlayerManager"
# Manages persistent player across scene transitions
extends Node


# =============================================================================
# CONFIG
# =============================================================================
const PLAYER_SCENE_PATH := "res://scenes/player/Player.tscn"


# =============================================================================
# STATE
# =============================================================================
var player: CharacterBody3D = null
var player_scene: PackedScene = null
var is_transitioning := false
var pending_spawn_position := Vector3.ZERO
var has_pending_spawn := false
var _last_scene_name := ""


# =============================================================================
# SIGNALS
# =============================================================================
signal player_spawned(p: CharacterBody3D)
signal scene_transition_completed(scene_name: String)


# =============================================================================
# READY
# =============================================================================
func _ready() -> void:
	print("========================================")
	print("PlayerManager: INITIALIZING...")
	print("========================================")
	
	# Preload player scene if it exists
	if ResourceLoader.exists(PLAYER_SCENE_PATH):
		player_scene = load(PLAYER_SCENE_PATH)
		print("Player scene loaded: ", PLAYER_SCENE_PATH)
	else:
		print("No Player.tscn at: ", PLAYER_SCENE_PATH)
	
	# Connect to tree signals - multiple methods for reliability
	get_tree().node_added.connect(_on_node_added)
	get_tree().tree_changed.connect(_on_tree_changed)
	
	# Track current scene
	if get_tree().current_scene:
		_last_scene_name = get_tree().current_scene.name
		print("Initial scene: ", _last_scene_name)
	
	print("PlayerManager READY")
	print("========================================")


## Story 11.2: forget a saved spot that belongs to another scene (a resume that fell back to the tavern, or a save
## without a position), so the next scene uses its own spawn point.
func clear_pending_spawn() -> void:
	has_pending_spawn = false
	pending_spawn_position = Vector3.ZERO


# =============================================================================
# PUBLIC: TRANSITION TO SCENE
# =============================================================================
func transition_to_scene(scene_path: String, spawn_pos: Vector3 = Vector3.ZERO) -> void:
	print("")
	print("========================================")
	print("TRANSITION REQUESTED")
	print("   To: ", scene_path)
	print("   Spawn: ", spawn_pos)
	print("========================================")
	
	if is_transitioning:
		print("Already transitioning! Ignoring.")
		return
	
	# Check scene exists
	if not ResourceLoader.exists(scene_path):
		print("ERROR: Scene does not exist: ", scene_path)
		return
	print("Scene file exists")
	
	is_transitioning = true
	
	# Store spawn position
	if spawn_pos != Vector3.ZERO:
		pending_spawn_position = spawn_pos
		has_pending_spawn = true
		print("Spawn position saved")
	
	# Remove player from current parent
	if player and is_instance_valid(player):
		var parent = player.get_parent()
		if parent:
			print("Removing player from: ", parent.name)
			parent.remove_child(player)
		else:
			print("Player has no parent")
	else:
		print("No valid player reference")
	
	var zui_script = preload("res://scripts/game/ZonePromptUI.gd")
	var zui = zui_script.find(get_tree())
	if zui:
		zui.clear_all_zones()
	
	# DO THE SCENE CHANGE
	print("Calling change_scene_to_file()...")
	var result = get_tree().change_scene_to_file(scene_path)
	print("Result: ", result, " (0 = OK)")
	
	if result != OK:
		print("Scene change FAILED!")
		is_transitioning = false
	else:
		print("Scene change initiated!")
	
	print("========================================")


# =============================================================================
# SCENE DETECTION
# =============================================================================
func _on_node_added(node: Node) -> void:
	if node == get_tree().current_scene:
		print("Node added is current_scene: ", node.name)
		call_deferred("_handle_new_scene", node)


func _on_tree_changed() -> void:
	if not get_tree(): 
		return
	var current = get_tree().current_scene
	if current and current.name != _last_scene_name:
		print("Tree changed, new scene: ", current.name)
		_last_scene_name = current.name
		call_deferred("_handle_new_scene", current)


func _process(_delta: float) -> void:
	# Backup detection via polling
	if not is_transitioning:
		return
	
	var current = get_tree().current_scene
	if current and current.name != _last_scene_name:
		print("Scene change detected via _process: ", current.name)
		_last_scene_name = current.name
		call_deferred("_handle_new_scene", current)


# =============================================================================
# HANDLE NEW SCENE LOADED
# =============================================================================
func _handle_new_scene(scene_root: Node) -> void:
	print("")
	print("========================================")
	print("NEW SCENE LOADED: ", scene_root.name)
	print("========================================")

	# Only manage the player in scenes that opt in. The menu and the hex
	# map have no floor or spawn point — injecting a player there makes it
	# fall through the void. Scenes that want a player join the
	# "player_scene" group (set in the editor on the scene root).
	if not scene_root.is_in_group("player_scene"):
		print("Scene '", scene_root.name, "' is not a player_scene — PlayerManager standing down.")
		is_transitioning = false
		return

	# Find where to put player
	var parent_node = _find_player_parent(scene_root)
	print("Player parent: ", parent_node.get_path() if parent_node else "NONE")
	
	# Determine spawn position
	var spawn_pos := Vector3.ZERO
	
	if has_pending_spawn:
		spawn_pos = pending_spawn_position
		has_pending_spawn = false
		# A save from an older layout (ExteriorWorld before Story 25.29) can hold a spot outside
		# the walls or off the terrain: use the scene's own spawn point instead.
		var why := spawn_reject_reason(scene_root, spawn_pos)
		var fallback_sp: Node3D = _find_spawn_point(scene_root) if why != "" else null
		if fallback_sp:
			print("[PlayerManager] Spawn rejected: %s is %s; using %s at %s" % [spawn_pos, why, fallback_sp.name, fallback_sp.global_position])
			spawn_pos = fallback_sp.global_position
		else:
			if why != "":
				push_warning("[PlayerManager] Spawn: %s is %s and the scene has no spawn point; keeping it." % [spawn_pos, why])
			print("Using pending spawn: ", spawn_pos)
	else:
		var sp = _find_spawn_point(scene_root)
		if sp:
			spawn_pos = sp.global_position
			print("Found spawn point: ", sp.name, " at ", spawn_pos)
	
	# Check for existing player in scene
	var existing = _find_player_in_scene(scene_root)
	
	if existing:
		print("Found existing player in scene")
		if player and player != existing:
			print("Removing duplicate, keeping ours")
			if spawn_pos == Vector3.ZERO:
				spawn_pos = existing.global_position
			existing.queue_free()
		else:
			# Adopt existing
			player = existing
			_setup_player(player)
			print("Adopted existing player")
			is_transitioning = false
			emit_signal("scene_transition_completed", scene_root.name)
			return
	
	# Add our player to scene
	if player and is_instance_valid(player):
		print("Adding player to scene...")
		if parent_node:
			parent_node.add_child(player)
		else:
			scene_root.add_child(player)
		
		if spawn_pos != Vector3.ZERO:
			player.global_position = spawn_pos
		
		print("Player added at: ", player.global_position)
	else:
		print("No player to add, creating new one...")
		player = _create_player(parent_node if parent_node else scene_root, spawn_pos)
	
	is_transitioning = false
	emit_signal("scene_transition_completed", scene_root.name)
	print("========================================")


# =============================================================================
# HELPERS
# =============================================================================
func _find_player_parent(root: Node) -> Node:
	# Check for SubViewport pattern (MainTavern)
	var sv = root.get_node_or_null("SubViewportContainer/SubViewport")
	if sv:
		print("   Found SubViewport structure")
		return sv
	return root


func _find_spawn_point(root: Node) -> Node3D:
	for name in ["PlayerSpawnPoint", "SpawnPoint", "PlayerSpawn"]:
		var sp = _find_node(root, name)
		if sp and sp is Node3D:
			return sp
	return null


## Why `pos` (a world position) can't be used as a spawn in this scene, or "" if it can. Reads the
## scene's own geometry: the "Bounds" walls (box colliders round the play area), the "Terrain" meshes and
## collider, and the bodies of the buildings (Town v2: a save from before the town spread out can stand where a
## house is now, or under a hill), and MainTavern's two floors (a save from before the front door moved to the east
## wall, 2026-12-03, can stand on the old south porch). A scene without them accepts any position. Static so the
## failsafe suite can call it.
static func spawn_reject_reason(scene_root: Node, pos: Vector3) -> String:
	var bounds := scene_root.get_node_or_null("Bounds")
	if bounds:
		var walls: Array[AABB] = []
		for c in bounds.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var size: Vector3 = c.shape.size
				walls.append(_to_root(scene_root, c) * AABB(-size * 0.5, size))
		if not walls.is_empty():
			var outer: AABB = walls[0]
			for w in walls:
				outer = outer.merge(w)
			if not _xz_inside(outer, pos) or walls.any(func(w): return _xz_inside(w, pos)):
				return "outside the play-area walls"
	var terrain := scene_root.get_node_or_null("Terrain")
	if terrain:
		var ground := AABB()
		var found := false
		for mi in terrain.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = _to_root(scene_root, mi) * (mi as MeshInstance3D).get_aabb()
			ground = box if not found else ground.merge(box)
			found = true
		if found:
			if not _xz_inside(ground, pos):
				return "off the terrain"
			if pos.y < ground.position.y:
				return "under the terrain"
			if pos.y < _terrain_height(scene_root, terrain, pos) - SPAWN_SINK:
				return "under the ground"
	for parent_name in ["Village", "Farms", "Landmarks"]:
		var parent := scene_root.get_node_or_null(parent_name)
		if parent == null:
			continue
		for c in parent.find_children("*", "CollisionShape3D", true, false):
			var box := (c as CollisionShape3D).shape as BoxShape3D
			if box == null:
				continue
			var local: Vector3 = _to_root(scene_root, c).affine_inverse() * pos
			if absf(local.x) < box.size.x * 0.5 and absf(local.z) < box.size.z * 0.5 and absf(local.y) < box.size.y * 0.5 + 0.5:
				return "inside a building"
	var hall := scene_root.get_node_or_null(HALL_PATH)
	if hall:
		var floors: Array[AABB] = []
		for floor_name in HALL_FLOORS:
			var c := hall.get_node_or_null(floor_name + "/StaticBody3D/CollisionShape3D") as CollisionShape3D
			if c and c.shape is BoxShape3D:
				var size: Vector3 = (c.shape as BoxShape3D).size
				floors.append(_to_root(scene_root, c) * AABB(-size * 0.5, size))
		if not floors.is_empty() and not floors.any(func(f): return _xz_inside(f, pos)):
			return "off the hall's floor"
	return ""


const HALL_PATH := "SubViewportContainer/SubViewport/TavernNavigation/Architecture"   # MainTavern
const HALL_FLOORS := ["Floor", "FloorEntrance"]   # the hall and the porch


const SPAWN_SINK := 0.4   # a saved spot may be this far under the ground (the feet's own margin) and still be fine


## The terrain collider's height under `pos` (XZ), or -INF when nothing is there.
static func _terrain_height(scene_root: Node, terrain: Node, pos: Vector3) -> float:
	var best := -INF
	for c in terrain.find_children("*", "CollisionShape3D", true, false):
		var tri := (c as CollisionShape3D).shape as ConcavePolygonShape3D
		if tri == null:
			continue
		var xf := _to_root(scene_root, c)
		var p: Vector3 = xf.affine_inverse() * pos
		var f := tri.get_faces()
		for i in range(0, f.size(), 3):
			var a := f[i]
			var b := f[i + 1]
			var d := f[i + 2]
			if (p.x < a.x and p.x < b.x and p.x < d.x) or (p.x > a.x and p.x > b.x and p.x > d.x) \
					or (p.z < a.z and p.z < b.z and p.z < d.z) or (p.z > a.z and p.z > b.z and p.z > d.z):
				continue
			var det := (b.z - d.z) * (a.x - d.x) + (d.x - b.x) * (a.z - d.z)
			if absf(det) < 1e-9:
				continue
			var u := ((b.z - d.z) * (p.x - d.x) + (d.x - b.x) * (p.z - d.z)) / det
			var v := ((d.z - a.z) * (p.x - d.x) + (a.x - d.x) * (p.z - d.z)) / det
			if u >= -0.001 and v >= -0.001 and u + v <= 1.001:
				best = maxf(best, (xf * Vector3(p.x, u * a.y + v * b.y + (1.0 - u - v) * d.y, p.z)).y)
	return best


static func _xz_inside(box: AABB, p: Vector3) -> bool:
	return p.x >= box.position.x and p.x <= box.end.x and p.z >= box.position.z and p.z <= box.end.z


## `n`'s transform relative to the world the scene root sits in; works before the scene is in the tree.
static func _to_root(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	if root is Node3D:
		t = (root as Node3D).transform * t
	return t


func _find_player_in_scene(root: Node) -> CharacterBody3D:
	# Check group
	var group = get_tree().get_nodes_in_group("player")
	if group.size() > 0:
		return group[0]
	
	# Search by name
	var p = _find_node(root, "Player")
	if p and p is CharacterBody3D:
		return p
	
	return null


func _find_node(root: Node, target_name: String) -> Node:
	if root.name == target_name:
		return root
	for child in root.get_children():
		var found = _find_node(child, target_name)
		if found:
			return found
	return null


func _setup_player(p: CharacterBody3D) -> void:
	if not p.is_in_group("player"):
		p.add_to_group("player")


func _create_player(parent: Node, pos: Vector3) -> CharacterBody3D:
	var p: CharacterBody3D
	
	if player_scene:
		p = player_scene.instantiate()
		print("Instantiated from Player.tscn")
	else:
		p = CharacterBody3D.new()
		var col = CollisionShape3D.new()
		var shape = CapsuleShape3D.new()
		shape.radius = 0.4
		shape.height = 1.5
		col.shape = shape
		p.add_child(col)
		print("Created basic player (no scene)")
	
	p.name = "Player"
	parent.add_child(p)
	p.global_position = pos
	_setup_player(p)
	
	emit_signal("player_spawned", p)
	return p
