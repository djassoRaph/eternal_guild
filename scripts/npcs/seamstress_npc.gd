# seamstress_npc.gd — the seamstress's body in the hall (Story 28.4): Tamsin, from the village. A visitor as the King's
# messenger is (it extends royal_messenger_npc.gd by path: a townsfolk body by variant id with the patrons' loader and
# look, the visitors' fallback body when hers doesn't load, the 1.2 m talk zone given E by the scene's ZonePromptUI,
# talk_requested, the cooldown, the walk in from the porch through the front door), but she never seeks the player
# (approach off, SM-3): through the door she walks to her spot at the foot of the bard stage and stands there facing the
# stage's curtain, where her tapestry hangs. She doesn't sit, drink, turn to the player or move while talked to. Her zone
# is given up for the walk in and claimed once she is at her spot (as the Bard's). `body` may be a variant object
# ({id, model_path, ...}, her own body by data, no code change): then that is the pool her body is picked from. The
# hall's controller (scripts/game/seamstress.gd) decides when she comes and what a talk does. Built in code (no scene
# file); no class_name: loaded by path.
extends "res://scripts/npcs/royal_messenger_npc.gd"

const SEAMSTRESS_COOLDOWN := 1.0   # after a talk, before E is hers again (the visitors' 1 s; the messenger takes 3)
const TO_SPOT_TIMEOUT := 30.0      # Stage D 2026-12-08: through the door, not at her spot after this: she is placed there

## Through the door, not at her spot after this many seconds (a chair, a crowd in the way): she is placed there.
var to_spot_timeout := TO_SPOT_TIMEOUT
var _to_spot_left := 0.0


## Set before the node enters the tree (the controller): her body (a townsfolk variant id, or a variant object), the
## prompt, where she leaves by.
func setup_body(body, prompt_text: String, exit_at: Vector3) -> void:
	if body is Dictionary and str((body as Dictionary).get("id", "")) != "":
		pool_override = [(body as Dictionary).duplicate(true)]
		setup(str(body.id), prompt_text, exit_at)
	else:
		setup(str(body), prompt_text, exit_at)


func _ready() -> void:
	super()   # the body, the agent, the talk zone and its E; group royal_messenger (taken off below)
	remove_from_group("royal_messenger")   # not the King's messenger: his controller and Test 53 count that group
	add_to_group("seamstress")
	cooldown_seconds = SEAMSTRESS_COOLDOWN
	approach = false


## Her E only once she is through the door (the base's zone may be claimed before the walk in starts).
func can_talk() -> bool:
	return mode != "walking_in" and super()


func walk_in() -> void:
	_pass_through_player()
	super()
	if mode == "walking_in":
		_release()


## Stage D 2026-12-08: the player is on the world's layer and walks through every NPC, but her body met theirs and she
## stood a minute behind a player who stood in her way. She walks through the player too.
func _pass_through_player() -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p is PhysicsBody3D and p != self and not get_collision_exceptions().has(p):
			add_collision_exception_with(p)


## `at` on the floor under it (a spot is [x, z, yaw]: y 0, and the hall's floor is a little above), else as given.
func on_floor(at: Vector3) -> Vector3:
	if not is_inside_tree():
		return at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.2, 0.0), at - Vector3(0.0, 1.0, 0.0), 1)
	var skip: Array[RID] = [get_rid()]
	for p in get_tree().get_nodes_in_group("player"):
		if p is CollisionObject3D:
			skip.append((p as CollisionObject3D).get_rid())   # the player stood on her spot: not on their head
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(at.x, float(hit.position.y), at.z) if not hit.is_empty() else at


func _go_wait() -> void:
	_pass_through_player()
	_to_spot_left = to_spot_timeout
	super()


## A load (or the hall re-entered) during her evening: at her spot at once, standing, E hers.
func place_waiting() -> void:
	global_position = on_floor(wait_spot)
	rotation.y = deg_to_rad(wait_yaw_deg)
	_approached = true
	_stand("waiting", Vector3.INF)
	set_prompt(prompt)


func _stand(where: String, face_at: Vector3) -> void:
	super(where, face_at)
	if where == "waiting" and not leaving:
		set_prompt(prompt)


## The prompt her talk zone shows ("Press E - Talk to the seamstress" until they have met, then by her name).
func set_prompt(text: String) -> void:
	prompt = text
	if _ui != null and is_instance_valid(_ui) and talk_zone != null and not leaving and mode != "walking_in":
		_ui.claim(talk_zone, text, self)


func _physics_process(delta: float) -> void:
	# the base claims her zone as soon as it finds the hall's ZonePromptUI, which can be a few frames into the walk in
	if mode == "walking_in" and _ui != null and is_instance_valid(_ui) and talk_zone != null and _ui.connected_zones.has(talk_zone):
		_release()
	if mode == "to_wait" and not leaving and not fading:
		_to_spot_left -= delta
		if _to_spot_left <= 0.0:
			print("[Seamstress] not at her spot after %.0f s: placed there" % to_spot_timeout)
			global_position = on_floor(wait_spot)
			_stand("waiting", Vector3.INF)
			return
	super(delta)
