# ponytail.gd: hair that swings (2026-12-27, the redrawn Rogue). A body whose skeleton has the chain ponytail1..ponytail4
# gets Godot's own spring bones on it, kept off her head and the shawl on her back. RealisticPatron.dress_body calls
# add() for every guest, hired hero and villager; a body without the chain is left alone. Loaded by path: no class_name.
#
# The numbers were tuned in a small test project (<art>/spellcast/rogue/skeleton/swing_test/): the tail hangs when she
# stands, trails when she jogs at 2.5 m/s, swings out in a turn, and settles in about half a second. Lighter than this
# and it stands out behind her at a walk.
extends RefCounted

const CHAIN := ["ponytail1", "ponytail2", "ponytail3", "ponytail4"]
const NODE_NAME := "Ponytail"
const TIP_LENGTH := 0.13                     # from the last bone to the tip of the hair, metres
const STIFFNESS := [3.6, 1.7, 1.15, 0.85]    # joint by joint: the tie holds the arch, the length hangs
const DRAG := [0.45, 0.27, 0.21, 0.19]
const GRAVITY := [0.0, 0.8, 1.0, 1.1]
const RADIUS := [0.030, 0.036, 0.026, 0.012]
## What the hair may not enter, in the body's rest pose (metres): [bone it follows, centre, radius]; the shawl's are
## capsules lying across her back: [bone, centre, radius, length].
const HEAD_BALLS := [["head", Vector3(0, 1.600, -0.018), 0.108], ["head", Vector3(0, 1.655, -0.030), 0.095]]
const BACK_ROLLS := [["chest", Vector3(0, 1.385, -0.070), 0.088, 0.32], ["chest", Vector3(0, 1.295, -0.092), 0.096, 0.32],
	["chest", Vector3(0, 1.160, -0.045), 0.092, 0.30]]


## The swing on `model`'s hair: the simulator, or null when the body has no ponytail. Twice on one body: the first one.
## Godot makes the joints only for a skeleton that is in the scene, and never later: a body dressed before it enters (the
## hired in the hall) gets its swing as it enters, and null here.
static func add(model: Node) -> SpringBoneSimulator3D:
	var skels := model.find_children("*", "Skeleton3D", true, false) if model != null else []
	var sk: Skeleton3D = skels[0] if not skels.is_empty() else null
	if sk == null or not CHAIN.all(func(b): return sk.find_bone(b) >= 0):
		return null
	if sk.has_node(NODE_NAME):
		return sk.get_node(NODE_NAME) as SpringBoneSimulator3D
	if not sk.is_inside_tree():
		sk.ready.connect(add.bind(model), CONNECT_ONE_SHOT)
		return null
	var sim := SpringBoneSimulator3D.new()
	sim.name = NODE_NAME
	sk.add_child(sim)
	sim.setting_count = 1
	sim.set_root_bone_name(0, CHAIN[0])
	sim.set_end_bone_name(0, CHAIN[-1])
	sim.set_extend_end_bone(0, true)
	sim.set_end_bone_direction(0, SpringBoneSimulator3D.BONE_DIRECTION_FROM_PARENT)
	sim.set_end_bone_length(0, TIP_LENGTH)
	sim.set_individual_config(0, true)
	for j in sim.get_joint_count(0):
		var k := mini(j, CHAIN.size() - 1)
		sim.set_joint_stiffness(0, j, STIFFNESS[k])
		sim.set_joint_drag(0, j, DRAG[k])
		sim.set_joint_gravity(0, j, GRAVITY[k])
		sim.set_joint_gravity_direction(0, j, Vector3.DOWN)
		sim.set_joint_radius(0, j, RADIUS[k])
	for b in HEAD_BALLS:
		var ball := SpringBoneCollisionSphere3D.new()
		ball.radius = b[2]
		_place(sim, ball, sk, b[0], b[1])
	for r in BACK_ROLLS:
		var roll := SpringBoneCollisionCapsule3D.new()
		roll.radius = r[2]
		roll.height = r[3]
		_place(sim, roll, sk, r[0], r[1])
		var rest := sk.get_bone_global_rest(sk.find_bone(r[0])).basis.orthonormalized()
		roll.rotation_offset = (rest.inverse() * Basis(Vector3.BACK, PI / 2.0)).get_rotation_quaternion()
	sim.set_enable_all_child_collisions(0, true)
	return sim


static func _place(sim: SpringBoneSimulator3D, shape: SpringBoneCollision3D, sk: Skeleton3D, bone: String, at: Vector3) -> void:
	sim.add_child(shape)
	shape.bone_name = bone
	shape.position_offset = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * at
