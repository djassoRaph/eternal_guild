# ponytail.gd: hair that swings (2026-12-27, the redrawn Rogue; the Ranger's braid the same day; Tamsin's loose hair 2026-12-30). A body whose skeleton
# has the chain ponytail1..ponytail4
# gets Godot's own spring bones on it, kept off her head and the shawl on her back. RealisticPatron.dress_body calls
# add() for every guest, hired hero and villager; a body without the chain is left alone. Loaded by path: no class_name.
#
# The numbers were tuned in a small test project (<art>/spellcast/rogue/skeleton/swing_test/): the tail hangs when she
# stands, trails when she jogs at 2.5 m/s, swings out in a turn, and settles in about half a second. Lighter than this
# and it stands out behind her at a walk.
extends RefCounted

const CHAIN := ["ponytail1", "ponytail2", "ponytail3", "ponytail4"]
const NODE_NAME := "Ponytail"
const STIFFNESS := [3.6, 1.7, 1.15, 0.85]    # joint by joint: the tie holds the arch, the length hangs
const DRAG := [0.45, 0.27, 0.21, 0.19]
const GRAVITY := [0.0, 0.8, 1.0, 1.1]
## Body by body, by the name of its mesh, in metres and in its own rest pose: `tip` = from the last bone to the tip of the
## hair; `radius` = the hair's, joint by joint; and what the hair may not enter: `balls` [bone it follows, centre, radius]
## for the head, `rolls` [bone, centre, radius, length, direction] for the back (a direction: a capsule that is not lying
## straight across, the Ranger's quiver). `stiffness`, `drag`, `gravity`: for hair that is no tail, instead of the ones above.
const BODIES := {
	"Rogue_Body": {"tip": 0.13, "radius": [0.030, 0.036, 0.026, 0.012],
		"balls": [["head", Vector3(0, 1.600, -0.018), 0.108], ["head", Vector3(0, 1.655, -0.030), 0.095]],
		"rolls": [["chest", Vector3(0, 1.385, -0.070), 0.088, 0.32], ["chest", Vector3(0, 1.295, -0.092), 0.096, 0.32],
			["chest", Vector3(0, 1.160, -0.045), 0.092, 0.30]]},
	"Ranger_Body": {"tip": 0.115, "radius": [0.030, 0.030, 0.028, 0.024],
		"balls": [["head", Vector3(0, 1.555, 0.004), 0.094], ["head", Vector3(0, 1.625, 0.0), 0.090]],
		"rolls": [["chest", Vector3(0, 1.330, -0.095), 0.092, 0.34], ["chest", Vector3(0, 1.215, -0.072), 0.088, 0.34],
			["chest", Vector3(0, 1.090, -0.058), 0.086, 0.34],
			["chest", Vector3(0.138, 1.222, -0.191), 0.056, 0.42, Vector3(0.053, 0.385, -0.052)]]},
	# loose hair as wide as her back, lying on it: it stirs at a walk and settles, it never flies
	"Tamsin_Body": {"tip": 0.095, "radius": [0.026, 0.034, 0.032, 0.026],
		"stiffness": [7.0, 5.0, 4.0, 3.2], "drag": [0.55, 0.45, 0.40, 0.38], "gravity": [0.0, 0.4, 0.5, 0.6],
		"balls": [["head", Vector3(0, 1.560, -0.055), 0.108]],
		"rolls": [["chest", Vector3(0, 1.330, -0.030), 0.090, 0.34], ["chest", Vector3(0, 1.250, -0.060), 0.088, 0.34],
			["chest", Vector3(0, 1.165, -0.046), 0.088, 0.34]]},
}


## The swing on `model`'s hair: the simulator, or null when the body has no ponytail. Twice on one body: the first one.
## Godot makes the joints only for a skeleton that is in the scene, and never later: a body dressed before it enters (the
## hired in the hall) gets its swing as it enters, and null here.
static func add(model: Node) -> SpringBoneSimulator3D:
	var skels := model.find_children("*", "Skeleton3D", true, false) if model != null else []
	var sk: Skeleton3D = skels[0] if not skels.is_empty() else null
	if sk == null or not CHAIN.all(func(b): return sk.find_bone(b) >= 0):
		return null
	var body := numbers(model)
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
	sim.set_end_bone_length(0, body.tip)
	sim.set_individual_config(0, true)
	for j in sim.get_joint_count(0):
		var k := mini(j, CHAIN.size() - 1)
		sim.set_joint_stiffness(0, j, body.get("stiffness", STIFFNESS)[k])
		sim.set_joint_drag(0, j, body.get("drag", DRAG)[k])
		sim.set_joint_gravity(0, j, body.get("gravity", GRAVITY)[k])
		sim.set_joint_gravity_direction(0, j, Vector3.DOWN)
		sim.set_joint_radius(0, j, body.radius[k])
	for b in body.balls:
		var ball := SpringBoneCollisionSphere3D.new()
		ball.radius = b[2]
		_place(sim, ball, sk, b[0], b[1])
	for r in body.rolls:
		var roll := SpringBoneCollisionCapsule3D.new()
		roll.radius = r[2]
		roll.height = r[3]
		_place(sim, roll, sk, r[0], r[1])
		var rest := sk.get_bone_global_rest(sk.find_bone(r[0])).basis.orthonormalized()
		var lie := Basis(Quaternion(Vector3.UP, (r[4] as Vector3).normalized())) if r.size() > 4 else Basis(Vector3.BACK, PI / 2.0)
		roll.rotation_offset = (rest.inverse() * lie).get_rotation_quaternion()
	sim.set_enable_all_child_collisions(0, true)
	return sim


## The numbers of this body's hair; a body that is not in the table swings by the Rogue's.
static func numbers(model: Node) -> Dictionary:
	for mesh in BODIES:
		if model.find_child(mesh, true, false) != null:
			return BODIES[mesh]
	return BODIES["Rogue_Body"]


static func _place(sim: SpringBoneSimulator3D, shape: SpringBoneCollision3D, sk: Skeleton3D, bone: String, at: Vector3) -> void:
	sim.add_child(shape)
	shape.bone_name = bone
	shape.position_offset = sk.get_bone_global_rest(sk.find_bone(bone)).affine_inverse() * at
