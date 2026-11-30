# occluder_fade.gd
# Whatever stands between the exterior camera and the player fades, so the player is never lost behind a house or a
# tree (2026-12-01, documentation/design/11_TOWN_LAYOUT_PLAN.md §5: the perspective camera's one problem in the shots).
# A child of the camera (exterior_camera.gd adds it). The pieces it can fade are the kit buildings and the guild tavern
# (group village_kit) and the forest (group nature_kit). Every CHECK_EVERY frames it tests three lines of sight (feet,
# chest, head) from the camera to the player against each nearby piece's box, in the piece's own frame, stopping
# STOP_SHORT metres before him; a piece on a line fades to FADED (GeometryInstance3D.transparency, so the materials
# exterior_look.gd owns are never touched, and the piece still casts its shadow), and back to solid when it is off.
# Loaded by path: no class_name.
extends Node

const GROUPS := [&"village_kit", &"nature_kit"]
const FADED := 0.92              # 0 solid .. 1 gone; Stage D 2026-12-01: 0.72 and 0.85 left a murky x-ray of the
                                 # house's inside walls, 1.0 lost the house; 0.92 keeps its outline, the player clear
const FADE_SPEED := 4.0          # transparency per second
const RADIUS := 45.0             # only pieces this close to the player (metres, on the ground) are tested
const CHECK_EVERY := 2           # frames between line-of-sight checks
const STOP_SHORT := 0.8          # the lines stop this far before the player (a wall he leans on stays solid)
const GROW := 0.15               # metres added round each piece's box
const SIGHT_HEIGHTS := [0.4, 1.1, 1.8]

var faded := FADED               # how far a piece fades (a driver or a setting may change it)
var pieces: Array = []           # [{root: Node3D, meshes: Array, box: AABB (root-local)}]
var alpha := {}                  # piece index -> current transparency, while it is above 0
var occluding := {}              # piece index -> true, from the last check
var _collected := false
var _frame := 0


func _process(delta: float) -> void:
	var cam := get_parent() as Camera3D
	if cam == null:
		return
	var player = cam.get("player")
	if player == null or not is_instance_valid(player):
		return
	if not _collected:
		collect()
	_frame += 1
	if _frame % CHECK_EVERY == 0:
		occluding = find_occluders(cam, (player as Node3D).global_position)
	for i in occluding:
		if not alpha.has(i):
			alpha[i] = 0.0
	for i in alpha.keys():
		var goal := faded if occluding.has(i) else 0.0
		var a := move_toward(float(alpha[i]), goal, FADE_SPEED * delta)
		_set_alpha(i, a)
		if a <= 0.0 and goal <= 0.0:
			alpha.erase(i)
		else:
			alpha[i] = a


## The pieces in GROUPS under the camera's scene, each with its meshes and its box in its own frame.
func collect() -> void:
	_collected = true
	pieces.clear()
	for g in GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			var root := n as Node3D
			if root == null or not is_instance_valid(root):
				continue
			var inv := root.global_transform.affine_inverse()
			var meshes := []
			var box := AABB()
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null:
					continue
				var local: AABB = (inv * m.global_transform) * m.get_aabb()
				box = local if meshes.is_empty() else box.merge(local)
				meshes.append(m)
			if not meshes.is_empty():
				pieces.append({"root": root, "meshes": meshes, "box": box.grow(GROW)})


## The pieces that cut a line of sight from the camera to the player standing at `feet`: {index: true}.
func find_occluders(cam: Camera3D, feet: Vector3) -> Dictionary:
	var hit := {}
	var back := cam.global_transform.basis.z
	var lines := []
	for h in SIGHT_HEIGHTS:
		var p: Vector3 = feet + Vector3.UP * float(h)
		# where the line of sight starts: the camera itself, or (orthographic) its plane straight back along the view
		var eye: Vector3 = cam.global_position
		if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
			eye = p + back * (cam.global_position - p).dot(back)
		var to_eye := eye - p
		if to_eye.length() <= STOP_SHORT:
			continue
		lines.append([eye, p + to_eye.normalized() * STOP_SHORT])
	var r2 := RADIUS * RADIUS
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		var root := piece.root as Node3D
		if not is_instance_valid(root) or not root.is_inside_tree():
			continue
		var at := root.global_position
		if Vector2(at.x - feet.x, at.z - feet.z).length_squared() > r2:
			continue
		var inv := root.global_transform.affine_inverse()
		var box: AABB = piece.box
		for l in lines:
			if box.intersects_segment(inv * (l[0] as Vector3), inv * (l[1] as Vector3)):
				hit[i] = true
				break
	return hit


func _set_alpha(i: int, a: float) -> void:
	if i < 0 or i >= pieces.size():
		return
	for m in pieces[i].meshes:
		if is_instance_valid(m):
			(m as GeometryInstance3D).transparency = a


## Everything solid again (the scene going away, or a driver wanting a clean frame).
func clear() -> void:
	for i in alpha.keys():
		_set_alpha(i, 0.0)
	alpha.clear()
	occluding.clear()
