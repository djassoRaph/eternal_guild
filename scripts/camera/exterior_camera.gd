# exterior_camera.gd
# The camera outside (ExteriorWorld's Camera3D). Since 2026-12-01 (documentation/design/11_TOWN_LAYOUT_PLAN.md §5;
# Raphael: "Perspective"): a perspective camera on the hall's side (yaw 45°, the side player.gd's move keys assume),
# 24-56 m back (38 by default, mouse wheel), tilted 36-46° with the zoom, a narrow 30° field of view. The player stays
# centred (the old follow offset aimed 13 m off him), with a little look-ahead toward where he walks, followed by a
# critically damped spring past a small dead zone; the frame is kept inside the terrain mesh, so the void past its edge
# never shows; whatever stands between the camera and the player fades (scripts/camera/occluder_fade.gd, a child).
# game_config "exterior_camera": "perspective" (also when absent) or "ortho": the flat view, centred, size 30, 40°.
# frame_distance() tells exterior_look.gd how far the camera is from what it frames, so the haze follows the zoom.
extends Camera3D

const FADE_SCRIPT := preload("res://scripts/camera/occluder_fade.gd")
const MODE_PERSPECTIVE := "perspective"
const MODE_ORTHO := "ortho"
const TERRAIN_PATH := "Terrain"

@export var yaw_deg: float = 45.0            # the hall's side; player.gd's move axes assume it
@export var fov_deg: float = 30.0            # vertical
@export var distance_default: float = 38.0
@export var distance_min: float = 24.0
@export var distance_max: float = 56.0
@export var zoom_step: float = 4.0           # metres per wheel notch
@export var pitch_near_deg: float = 36.0     # at distance_min
@export var pitch_far_deg: float = 46.0      # at distance_max (about 40° at the default 38 m)
@export var ortho_size_default: float = 30.0
@export var ortho_size_min: float = 18.0
@export var ortho_size_max: float = 44.0
@export var ortho_pitch_deg: float = 40.0
@export var ortho_back: float = 30.0         # how far back the ortho camera sits (the near plane must clear the roofs)
@export var follow_time: float = 0.25        # the spring's smooth time, seconds
@export var dead_zone: float = 0.3           # metres he can move before the camera does
@export var look_ahead: float = 3.0          # metres toward where he walks, at full speed
@export var look_ahead_time: float = 0.6     # seconds to lean in or come back
@export var focus_height: float = 1.0        # metres above his feet
@export var keep_in_terrain: bool = true     # keep the frame inside the terrain mesh (Terrain/*)
@export var zoom_ease: float = 8.0           # 1/s

var mode := MODE_PERSPECTIVE
var player: CharacterBody3D = null
var distance := 38.0                         # the current camera distance (eased toward target_distance)
var target_distance := 38.0
var target_size := 30.0                      # ortho only
var _anchor := Vector3.ZERO                  # the dead zone's centre
var _lead := Vector3.ZERO                    # the look-ahead offset (eased)
var _focus := Vector3.ZERO                   # what the camera centres on (the spring's position)
var _focus_vel := Vector3.ZERO
var _started := false
var _terrain_rect := Rect2()                 # x/z extent of the terrain mesh; zero size = no clamp
var _terrain_read := false


func _ready() -> void:
	mode = _config_mode()
	distance_default = clampf(distance_default, distance_min, distance_max)
	distance = distance_default
	target_distance = distance_default
	target_size = clampf(ortho_size_default, ortho_size_min, ortho_size_max)
	if mode == MODE_ORTHO:
		projection = PROJECTION_ORTHOGONAL
		size = target_size
	else:
		projection = PROJECTION_PERSPECTIVE
		fov = fov_deg
	far = maxf(far, 300.0)
	rotation_degrees = Vector3(-_pitch(), yaw_deg, 0.0)
	current = true
	var fade := Node.new()
	fade.name = "OccluderFade"
	fade.set_script(FADE_SCRIPT)
	add_child(fade)
	print("ExteriorCamera: %s" % mode)
	# the player is added by PlayerManager after the scene is in the tree
	await get_tree().process_frame
	await get_tree().process_frame
	_find_player()


## "perspective" (also when the key is absent or not understood) or "ortho".
func _config_mode() -> String:
	var dm := get_node_or_null("/root/DataManager")
	var v = dm.get_config("exterior_camera", MODE_PERSPECTIVE) if dm and dm.has_method("get_config") else MODE_PERSPECTIVE
	if str(v) == MODE_ORTHO:
		return MODE_ORTHO
	if str(v) != MODE_PERSPECTIVE:
		push_warning("ExteriorCamera: game_config exterior_camera = %s is not perspective/ortho; using perspective" % [v])
	return MODE_PERSPECTIVE


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is CharacterBody3D:
		player = players[0]
		return
	var root := get_tree().current_scene
	if root:
		player = _search_for_player(root)


func _search_for_player(node: Node) -> CharacterBody3D:
	if node.name == "Player" and node is CharacterBody3D:
		return node
	for child in node.get_children():
		var found := _search_for_player(child)
		if found:
			return found
	return null


func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	var dir := 0.0
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		dir = -1.0
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		dir = 1.0
	else:
		return
	if mode == MODE_ORTHO:
		target_size = clampf(target_size + dir * 2.0, ortho_size_min, ortho_size_max)
	else:
		target_distance = clampf(target_distance + dir * zoom_step, distance_min, distance_max)


## How far the camera is from the point it centres on (exterior_look.gd moves the haze with it).
func frame_distance() -> float:
	return ortho_back if mode == MODE_ORTHO else distance


## Put the camera on the player at once, no glide (on arrival; a driver may call it after moving him).
func snap_to_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	_anchor = player.global_position + Vector3.UP * focus_height
	_focus = _anchor
	_focus_vel = Vector3.ZERO
	_lead = Vector3.ZERO
	distance = target_distance
	if mode == MODE_ORTHO:
		size = target_size
	_place()
	_started = true


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_started = false
		_find_player()
		return
	if not _started:
		snap_to_player()
		return
	var k := 1.0 - exp(-zoom_ease * delta)
	if mode == MODE_ORTHO:
		size = lerpf(size, target_size, k)
	else:
		distance = lerpf(distance, target_distance, k)
	# the dead zone: the anchor is dragged once he is more than dead_zone from it
	var p := player.global_position + Vector3.UP * focus_height
	var off := p - _anchor
	if off.length() > dead_zone:
		_anchor = p - off.normalized() * dead_zone
	# the look-ahead: up to look_ahead metres toward where he walks, scaled by his speed
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var top_speed := maxf(float(player.get("speed")) if player.get("speed") != null else 5.0, 0.1)
	var want := Vector3.ZERO
	if v.length() > 0.1:
		want = v.normalized() * look_ahead * clampf(v.length() / top_speed, 0.0, 1.0)
	_lead = _lead.lerp(want, 1.0 - exp(-delta * 3.0 / maxf(look_ahead_time, 0.01)))
	_focus = _smooth_damp(_focus, _anchor + _lead, delta)
	_place()


## A critically damped spring toward `goal` (the usual SmoothDamp), follow_time seconds to settle.
func _smooth_damp(from: Vector3, goal: Vector3, delta: float) -> Vector3:
	var t := maxf(follow_time, 0.0001)
	var omega := 2.0 / t
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := from - goal
	var temp := (_focus_vel + omega * change) * delta
	_focus_vel = (_focus_vel - omega * temp) * e
	return goal + (change + temp) * e


func _pitch() -> float:
	if mode == MODE_ORTHO:
		return ortho_pitch_deg
	var t := inverse_lerp(distance_min, distance_max, distance) if distance_max > distance_min else 0.5
	return lerpf(pitch_near_deg, pitch_far_deg, clampf(t, 0.0, 1.0))


## Aim at _focus from the current distance and tilt, then slide the frame back inside the terrain if it shows past it.
func _place() -> void:
	var basis_now := Basis.from_euler(Vector3(deg_to_rad(-_pitch()), deg_to_rad(yaw_deg), 0.0))
	var back := ortho_back if mode == MODE_ORTHO else distance
	var focus := _focus
	if keep_in_terrain:
		focus += _terrain_shift(focus, basis_now, back)
	global_transform = Transform3D(basis_now, focus + basis_now.z * back)


## The (x, z) shift that brings the frame's ground footprint (at the player's feet) inside the terrain mesh.
func _terrain_shift(focus: Vector3, b: Basis, back: float) -> Vector3:
	if not _terrain_read:
		_read_terrain()
	if _terrain_rect.size.x <= 0.0 or _terrain_rect.size.y <= 0.0:
		return Vector3.ZERO
	var corners := ground_footprint(focus, b, back, player.global_position.y if player else focus.y - focus_height)
	if corners.is_empty():
		return Vector3.ZERO
	var x0 := INF
	var x1 := -INF
	var z0 := INF
	var z1 := -INF
	for c in corners:
		x0 = minf(x0, c.x)
		x1 = maxf(x1, c.x)
		z0 = minf(z0, c.y)
		z1 = maxf(z1, c.y)
	return Vector3(_axis_shift(x0, x1, _terrain_rect.position.x, _terrain_rect.end.x), 0.0,
		_axis_shift(z0, z1, _terrain_rect.position.y, _terrain_rect.end.y))


static func _axis_shift(lo: float, hi: float, lim_lo: float, lim_hi: float) -> float:
	if hi - lo >= lim_hi - lim_lo:
		return (lim_lo + lim_hi) * 0.5 - (lo + hi) * 0.5   # the frame is wider than the terrain: centre it
	if lo < lim_lo:
		return lim_lo - lo
	if hi > lim_hi:
		return lim_hi - hi
	return 0.0


## Where the four screen corners meet the ground plane y = ground_y, as (x, z); [] when a corner looks above it.
func ground_footprint(focus: Vector3, b: Basis, back: float, ground_y: float) -> Array:
	var vp := get_viewport()
	var aspect := 16.0 / 9.0
	if vp:
		var r := vp.get_visible_rect().size
		if r.y > 0.0:
			aspect = r.x / r.y
	var eye := focus + b.z * back
	var out := []
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var o: Vector3
		var d: Vector3
		if mode == MODE_ORTHO:
			o = eye + b.x * s.x * size * aspect * 0.5 + b.y * s.y * size * 0.5
			d = -b.z
		else:
			var th := tan(deg_to_rad(fov) * 0.5)
			o = eye
			d = -b.z + b.x * s.x * th * aspect + b.y * s.y * th
		if d.y > -0.02:
			return []
		var t := (ground_y - o.y) / d.y
		var hit := o + d * t
		out.append(Vector2(hit.x, hit.z))
	return out


## The terrain mesh's x/z extent (its MeshInstance3Ds under the scene's Terrain node), read once.
func _read_terrain() -> void:
	_terrain_read = true
	var terrain := get_parent().get_node_or_null(TERRAIN_PATH) if get_parent() else null
	if terrain == null:
		return
	var box := AABB()
	var first := true
	for mi in terrain.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var wb: AABB = m.global_transform * m.get_aabb()
		box = wb if first else box.merge(wb)
		first = false
	if not first:
		_terrain_rect = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
