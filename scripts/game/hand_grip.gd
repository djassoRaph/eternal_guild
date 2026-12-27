# hand_grip.gd: real fingers close on what the right hand holds (2026-12-27, the redrawn Rogue; the older bodies have
# mittens). The seated clips leave her fingers relaxed, so a tankard would hang beside them. While she holds one, this
# lays her own closed fingers over whatever clip plays: the pose is read from the body's clip GRIP_CLIP, so a next body
# with fingers needs nothing here. The guests (RealisticPatron) and the hired in the hall (hall_adventurer) call set_grip.
# A SkeletonModifier3D runs after the animation each frame. Loaded by path: no class_name.
extends SkeletonModifier3D

const GRIP_CLIP := "1H_Melee_Attack_Chop"    # a sword held in the right hand: the fingers stay closed all through it
const FINGERS := ["index1.r", "index2.r", "index3.r", "middle1.r", "middle2.r", "middle3.r", "ring1.r", "ring2.r", "ring3.r",
	"little1.r", "little2.r", "little3.r", "thumb1.r", "thumb2.r"]
const NODE_NAME := "HandGrip"

var pose := {}                               # bone index -> Quaternion


## Close the right hand's fingers on `model` (or let go). A body without finger bones, or without the clip: nothing.
static func set_grip(model: Node, closed: bool) -> void:
	var skels := model.find_children("*", "Skeleton3D", true, false) if model != null else []
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	var grip := sk.get_node_or_null(NODE_NAME)
	if grip == null and closed:
		var found := _closed_fingers(model, sk)
		if found.is_empty():
			return
		grip = load("res://scripts/game/hand_grip.gd").new()
		grip.name = NODE_NAME
		grip.pose = found
		sk.add_child(grip)
	if grip != null:
		(grip as SkeletonModifier3D).active = closed


static func _closed_fingers(model: Node, sk: Skeleton3D) -> Dictionary:
	if not FINGERS.all(func(b): return sk.find_bone(b) >= 0):
		return {}
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or not (players[0] as AnimationPlayer).has_animation(GRIP_CLIP):
		return {}
	var clip := (players[0] as AnimationPlayer).get_animation(GRIP_CLIP)
	var out := {}
	for t in clip.get_track_count():
		var bone := str(clip.track_get_path(t).get_concatenated_subnames())
		if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D and bone in FINGERS:
			out[sk.find_bone(bone)] = clip.rotation_track_interpolate(t, 0.0)
	return out if out.size() == FINGERS.size() else {}


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in pose:
		sk.set_bone_pose_rotation(b, (sk.get_bone_pose_rotation(b) as Quaternion).slerp(pose[b], influence))
