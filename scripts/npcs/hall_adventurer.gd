# hall_adventurer.gd — a hired adventurer's body in the hall (Story 28.1, PT-9). A view of one roster record: it holds
# the record's id and nothing else of it, and never writes to it; the hall's coordinator (scripts/game/hall_presence.gd)
# reads the roster and tells the body where to sit, which tint to wear and what to hold.
# It reuses the King's messenger's script for the body, the walk and the fade, with its own _ready (the parents' claims E
# at once and joins the visitors' groups: not here).
# Story 28.3: its talk zone (the visitors' 1.2 m sphere at chest height, group "hall_talk_zone") is claimed with the
# scene's ZonePromptUI ("Press E - Talk to <name>", the hall's `prompt`) only while it is at its place and staying there,
# and released while it walks, gets up or leaves. E while it is theirs (the parents' _unhandled_input) emits
# talk_requested; the hall opens the conversation.
# The body is the class's own (classes.json's model_path; its measured numbers are the same file's row in
# townsfolk.json); an unknown class or a missing file takes the fallback body, with one warning per class.
# How it moves: the hall gives it a place (set_place): a seat to sit on (its own, or a chair borrowed for what is on its
# mind, Story 28.2), or a spot to stand on or to sit on the floor at, facing a way. It is put there at once (place_now:
# a hall just loaded, a new day), or comes in from the porch through the front door, without physics over the porch's
# step, then along the navmesh to the place, where it sits down as the patrons do, stands, or sits down on the floor
# (walk_in). Given another place it gets up (after its turn) and walks there (move_on). Sent away it waits its turn,
# stands up, walks to the door, goes out to the porch and is freed (leave_hall). A walk that takes too long ends on the
# place; a walk out fades, as the visitors'. On a good day it may Cheer once, seated (cheer).
# In the hall it wears the guild's mark (set_mark: a red neckerchief fitted to its body, or a plain kerchief made in
# code, hung from the chest bone) and its own cloth tint (set_tint: a copy of the toon material on the cloth surface only), and from dusk it may
# hold a drink (set_drink).
# Built in code (no scene file); loaded by path.
extends "res://scripts/npcs/royal_messenger_npc.gd"

const SIT_SECONDS := 0.85     # Sit_Chair_Down and Sit_Chair_StandUp with a margin (the patrons' number; never awaited)
const SIT_LIFT_SECONDS := 0.6
const SEAT_ARRIVE := 0.35     # this close to the seat's approach point counts as there
const SEAT_NEAR := 1.5        # the navmesh ended this close to it (a stool's lies inside the counter's margin): there too
const GLIDE_ARRIVE := 0.02
const WAYPOINT_REACH := 0.6   # a path point this close counts as passed: off the dais the navmesh's slope floats 0.54 m over the floor
const CLOTH_SUFFIX := "_Body" # the cloth surface's material (RT_<Class>_Body); RT_<Class>_Head is the face and hair
const MARK_NAME := "GuildMark"
const MARK_COLOUR := Color(0.80, 0.10, 0.10)   # the data's mark.colour and mark.trim when it has none
const MARK_TRIM := Color(0.93, 0.85, 0.62)
const MARK_GLOW := 0.3            # how much of the main colour the kerchief gives off (it stays red in the shade)
const SCARF_PAINT := "res://assets/characters/custom/guild_scarf.png"   # every fitted neckerchief's one picture
# The plain kerchief's shape (metres, from the base of the neck): the mantle's top ring and rim, the two points.
const MARK_NECK_Y := 0.03
const MARK_RIM_Y := -0.035
const MARK_HALF_WIDTH := 0.19
const MARK_HALF_DEPTH := 0.15
const MARK_BACK_DROP := 0.30      # how far the back point hangs below the rim, and how far out from the spine it ends
const MARK_BACK_OUT := 0.18
const MARK_FRONT_DROP := 0.15
const MARK_FRONT_OUT := 0.16
const HEAD_BONE := "head"
const DRINK_SLOT := "DrinkSlot"
const HAND_BONE := "handslot.r"
const HandGrip := preload("res://scripts/game/hand_grip.gd")   # real fingers close on the vessel, on a body that has them
const UPRIGHT_FRAMES := 2
const TALK_GROUP := "hall_talk_zone"   # Story 28.3: ZonePromptUI's rule for the hired (nearer than a waiting patron: E)

## One warning per class for a fallback body (the session's).
static var fallback_warned := {}
static var _mark_kits := {}   # a scarf's file, or "<colour><trim>" -> {mesh, material}: one of each for every body that wears them

## The roster record's id: all the body knows of who it is.
var adventurer_id := -1
## The record's class when the body was made (the body it wears).
var class_id := ""
## Its place: "sit" on a seat, or "stand" or "floor" on `spot`, facing `facing` (radians). `place_key` names the place,
## so the hall knows when it changed.
var pose := "sit"
var spot := Vector3.ZERO
var facing := 0.0
var place_key := ""
## The seat it sits on, when its pose is "sit": its name (<parent>/<node>) and the seat itself: {approach: Vector3,
## sit: Transform3D, height: float}.
var seat_id := ""
var seat: Dictionary = {}
## How many times it cheered (the suite counts them), and the day it last did (the hall's).
var cheers := 0
var cheered_day := -1
var porch := Vector3.ZERO
var door_inside := Vector3.ZERO
## Seconds it waits, seated, before it gets up to leave (a party leaves one after another).
var leave_wait := 0.0
## The guild mark, hanging from a bone; null on a body with no skeleton.
var mark: Node3D = null
## The tint's number worn (-1: none yet).
var tint_index := -1
## The vessel in the right hand (null: hands free) and what it shows: "" or "<drink>:<full|empty>".
var drink_node: Node3D = null
var drink_shown := ""
var tankard_scale := 1.8
# The parents' `mode` here: "" (just made), "walking_in", "to_place", "sitting", "seated", "floor_down", "on_floor",
# "stood", "rising" (getting up for another place), "leaving" (waiting its turn), "standing", "to_door", "to_porch".
var _wait_left := 0.0
var _clip_left := 0.0
var _was_seated := false
var _was_floor := false
var _move_left := -1.0        # seconds until it gets up for its new place (-1: no move waiting)
var _cheer_left := 0.0
var _cloth: Array = []        # [{mesh: MeshInstance3D, surface: int, shared: Material}], found at the first tint
var _hidden_items: Array = []
var _upright_in := 0          # frames until the vessel just put in the hand is stood upright


static func reset_warnings() -> void:
	fallback_warned.clear()


func _ready() -> void:
	add_to_group("hall_adventurer")
	set_process(false)                   # only while a vessel waits to be stood upright
	collision_layer = 0b00000010         # as patrons and visitors: the world collides with it, it blocks nobody
	collision_mask = 0b00000001
	var cap := CollisionShape3D.new()
	cap.shape = CapsuleShape3D.new()
	(cap.shape as CapsuleShape3D).radius = 0.35
	(cap.shape as CapsuleShape3D).height = 1.7
	cap.position = Vector3(0, 0.85, 0)
	add_child(cap)
	_spawn_body()
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = WAYPOINT_REACH
	_agent.target_desired_distance = SEAT_ARRIVE
	_agent.max_speed = WALK_SPEED
	_agent.radius = 0.4
	_agent.height = 1.8
	add_child(_agent)
	talk_zone = Area3D.new()              # Story 28.3: claimed by _sync_zone while it is at its place
	talk_zone.name = "TalkZone"
	talk_zone.add_to_group(TALK_GROUP)
	var zs := CollisionShape3D.new()
	zs.shape = SphereShape3D.new()
	(zs.shape as SphereShape3D).radius = TALK_RADIUS
	zs.position = Vector3(0, 1.0, 0)
	talk_zone.add_child(zs)
	add_child(talk_zone)
	talk_zone.body_entered.connect(_on_body_entered)
	talk_zone.body_exited.connect(_on_body_exited)
	approach = false
	_play("Idle")


## The class's body, dressed as the patrons' are. Its row in townsfolk.json (the same file) brings the measured numbers.
func _spawn_body() -> void:
	var ps = load(PATRON_SCRIPT)
	var row: Dictionary = DataManager.get_character_class_data(class_id) if class_id != "" else {}
	var path := str(row.get("model_path", ""))
	var variant: Dictionary = ps.variant_of(path) if path != "" else {}
	if variant.is_empty() and path != "":
		variant = {"id": class_id, "model_path": path, "fallback_model_path": str(row.get("fallback_model_path", "")),
			"look": str(row.get("look", ""))}
	var body: Dictionary = ps.instance_body(variant) if not variant.is_empty() else {"node": null, "path": "", "fallback": false}
	var forced := false
	if body.node == null:
		forced = true
		variant = {"id": "fallback", "model_path": str(ps.FALLBACK_MODELS[0])}
		body = ps.instance_body(variant)
	if forced or body.fallback:
		_warn_fallback("no body for class '%s' (%s)" % [class_id, path if path != "" else "no such class"])
	if body.node == null:
		return
	model = body.node
	model.name = "HiredModel"
	add_child(model)
	body_variant = variant
	body_path = str(body.path)
	using_fallback = forced or body.fallback
	ps.dress_body(model, variant, using_fallback)
	_walk_rate = ps.clip_rate(variant, "walk_ground_speed", WALK_SPEED, using_fallback)
	var ts = variant.get("tankard_scale")
	tankard_scale = float(ts) if not using_fallback and (ts is float or ts is int) and float(ts) > 0.0 else float(ps.TANKARD_HELD_SCALE)
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	_anim = aps[0] as AnimationPlayer if not aps.is_empty() else null


func _warn_fallback(what: String) -> void:
	if fallback_warned.has(class_id):
		return
	fallback_warned[class_id] = true
	push_warning("[Hall] fallback: %s; the fallback body" % what)


## E is theirs (Story 28.3): at their place and staying there, not leaving, out of the cooldown, the player in their zone,
## and the ZonePromptUI gives their zone E (its gate; a patron waiting in range and as near or nearer takes it).
func can_talk() -> bool:
	if leaving or fading or _cooldown > 0.0 or not is_settled() or _player == null or not is_instance_valid(_player) or not is_inside_tree():
		return false
	return _ui != null and is_instance_valid(_ui) and _ui.owns_e(talk_zone)


## Story 28.3: the talk zone is claimed while it is at its place and staying there, else released (walking in, getting
## up for another place, leaving, fading). The scene's ZonePromptUI is looked for while there is none.
func _sync_zone() -> void:
	if talk_zone == null or not is_inside_tree():
		return
	if _ui == null or not is_instance_valid(_ui):
		_ui = ZONE_UI.find(get_tree())
		if _ui == null:
			return
	var want := is_settled() and not leaving and not fading
	var has: bool = _ui.connected_zones.has(talk_zone)
	if want and not has:
		_ui.claim(talk_zone, prompt, self)
	elif has and not want:
		_ui.release(talk_zone)


## A clip played once (the parents' _play loops whatever it plays; the patrons play these two the same way).
func _play_once(anim_name: String) -> bool:
	if _anim == null or not _anim.has_animation(anim_name):
		return false
	_anim.get_animation(anim_name).loop_mode = Animation.LOOP_NONE
	_anim.play(anim_name, 0.2)
	return true


# --- Its place ---

## Its place: on `seat_name` (`the_seat`) when `how` is "sit", else on `at`, standing ("stand") or on the floor
## ("floor"), facing `face_deg` degrees (the way a body walking along +Z faces at 0). `key` names the place. Nothing
## moves yet: place_now puts it there at once, move_on walks it there.
func set_place(key: String, how: String, seat_name: String, the_seat: Dictionary, at: Vector3, face_deg: float) -> void:
	place_key = key
	pose = how if how in ["sit", "stand", "floor"] else "sit"
	seat_id = seat_name
	seat = the_seat
	spot = at
	facing = deg_to_rad(face_deg)


## Walks to its place after `delay` seconds, getting up first. Still coming in: it goes there once through the door;
## already walking or getting up: it heads for the new place.
func move_on(delay: float) -> void:
	match mode:
		"to_place":
			_aim(_target_point())
		"seated", "sitting", "floor_down", "on_floor", "stood":
			_move_left = maxf(delay, 0.0)


## At its place and staying there: seated, standing still or on the floor, with no move waiting.
func is_settled() -> bool:
	return mode in ["seated", "stood", "on_floor"] and _move_left < 0.0


func _target_point() -> Vector3:
	return _approach() if pose == "sit" else spot


func _has_seat() -> bool:
	return seat.get("sit") is Transform3D


func _approach() -> Vector3:
	var a = seat.get("approach")
	return a if a is Vector3 else global_position


func _seat_height() -> float:
	return float(seat.get("height", 0.72))


## At its place at once, in its pose (a hall just loaded, a new day, a walk that took too long): on the seat; or on its
## spot, facing its way, standing or sitting on the floor. Only a seated body holds a drink.
func place_now() -> void:
	_move_left = -1.0
	_cheer_left = 0.0
	velocity = Vector3.ZERO
	if pose == "sit":
		_settle(false)
		mode = "seated"
		_play("Sit_Chair_Idle")
		return
	set_drink("", "", {})
	global_position = spot
	rotation.y = facing
	if model:
		model.position.y = 0.0
	if pose == "floor":
		mode = "on_floor"
		_play("Sit_Floor_Idle")
	else:
		mode = "stood"
		_play("Idle")


## Onto the seat's root spot, facing the way the seat faces; the body lifted onto a seat higher than the sit clips' (a
## bar stool), as the patrons are.
func _settle(animate: bool) -> void:
	if not _has_seat():
		return
	var ps = load(PATRON_SCRIPT)
	var t: Transform3D = seat["sit"]
	var target: Vector3 = ps.seat_root(t, _seat_height())
	var lift := maxf(_seat_height() - float(ps.SIT_CLIP_SEAT), 0.0)
	rotation.y = atan2(t.basis.z.x, t.basis.z.z)
	if animate:
		create_tween().tween_property(self, "global_position", Vector3(target.x, global_position.y, target.z), 0.25)
		if model:
			create_tween().tween_property(model, "position:y", lift, SIT_LIFT_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		global_position = target
		if model:
			model.position.y = lift


# --- In and out ---

## A new hire comes in: from the porch through the door, then to its place. Not there after walk_in_timeout: placed.
func walk_in() -> void:
	global_position = porch
	var d := _flat(door_inside - porch)
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)
	mode = "walking_in"
	_phase_left = walk_in_timeout
	_aim(door_inside)


## Sent out, dismissed or gone: after `delay` seconds it stands up, walks to the point inside the door, goes out to the
## porch and is freed. Not out `timeout` seconds after its first step, it fades (the visitors' way).
func leave_hall(delay: float, door_at: Vector3, porch_at: Vector3, timeout: float) -> void:
	if mode in ["leaving", "standing", "to_door", "to_porch"]:
		return
	door_inside = door_at
	porch = porch_at
	leave_timeout = timeout
	leave_wait = maxf(delay, 0.0)
	_wait_left = leave_wait
	_was_seated = mode in ["seated", "sitting"]
	_was_floor = mode in ["on_floor", "floor_down"]
	_move_left = -1.0
	_cheer_left = 0.0
	leaving = true
	mode = "leaving"


func _stand_up() -> void:
	set_drink("", "", {})
	var clip := _get_up(_was_seated, _was_floor)
	if clip > 0.0:
		_clip_left = clip
		mode = "standing"
	else:
		_to_door()


## Gets up from a seat (down off a stool too) or from the floor: the clip's seconds, or 0 when there is nothing to get
## up from (or no clip).
func _get_up(from_seat: bool, from_floor: bool) -> float:
	if from_seat and _play_once("Sit_Chair_StandUp"):
		if model and model.position.y > 0.0:   # down off the stool while standing up
			create_tween().tween_property(model, "position:y", 0.0, SIT_LIFT_SECONDS) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		return SIT_SECONDS
	if from_floor and _play_once("Sit_Floor_StandUp"):
		return _clip_seconds("Sit_Floor_StandUp")
	return 0.0


## A clip's length at the speed it plays at (1), a little over; 0 when the body has no such clip. A timer, never
## animation_finished (the patrons' rule).
func _clip_seconds(anim_name: String) -> float:
	if _anim == null or not _anim.has_animation(anim_name):
		return 0.0
	return _anim.get_animation(anim_name).length + 0.05


## Up for its new place: off the seat or the floor (its clip), then the walk.
func _rise() -> void:
	_move_left = -1.0
	_cheer_left = 0.0
	set_drink("", "", {})
	var clip := _get_up(mode in ["seated", "sitting"], mode in ["on_floor", "floor_down"])
	if clip > 0.0:
		_clip_left = clip
		mode = "rising"
	else:
		_walk_to_place()


func _walk_to_place() -> void:
	if model:
		model.position.y = 0.0
	mode = "to_place"
	_phase_left = walk_in_timeout
	_aim(_target_point())


## There: it sits down on the seat; or steps onto the spot, turns its way, and stands or sits down on the floor.
func _arrive() -> void:
	velocity = Vector3.ZERO
	if pose == "sit":
		_sit_down()
		return
	create_tween().tween_property(self, "global_position", Vector3(spot.x, global_position.y, spot.z), 0.25)
	create_tween().tween_property(self, "rotation:y", rotation.y + wrapf(facing - rotation.y, -PI, PI), 0.25)
	var clip := _clip_seconds("Sit_Floor_Down") if pose == "floor" else 0.0
	if clip > 0.0 and _play_once("Sit_Floor_Down"):
		_clip_left = clip
		mode = "floor_down"
	elif pose == "floor":
		mode = "on_floor"
		_play("Sit_Floor_Idle")
	else:
		mode = "stood"
		_play("Idle")


## The good day's Cheer, once, seated (as a served patron cheers), then back to sitting. False when it isn't seated or
## has no such clip.
func cheer() -> bool:
	if mode != "seated" or _move_left >= 0.0 or not _play_once("Cheer"):
		return false
	cheers += 1
	_cheer_left = _clip_seconds("Cheer")
	return true


func _to_door() -> void:
	if model:
		model.position.y = 0.0
	mode = "to_door"
	_phase_left = leave_timeout
	_aim(door_inside)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)   # the parents' talk cooldown (their _physics_process isn't called)
	_sync_zone()
	if fading:
		return
	if _move_left >= 0.0:
		_move_left -= delta
		if _move_left < 0.0:
			_rise()
	if _cheer_left > 0.0:
		_cheer_left -= delta
		if _cheer_left <= 0.0 and mode == "seated":
			_play("Sit_Chair_Idle")
	match mode:
		"walking_in":
			_phase_left -= delta
			if global_position.distance_to(door_inside) <= GLIDE_ARRIVE:
				mode = "to_place"
				_aim(_target_point())
			elif _phase_left <= 0.0:
				_late_in()
			else:
				_glide_toward(door_inside, delta)
		"to_place":
			_phase_left -= delta
			var goal := _target_point()
			var d := _flat(goal - global_position).length()
			if d <= SEAT_ARRIVE or (_agent.is_navigation_finished() and d <= SEAT_NEAR):
				_arrive()
			elif _phase_left <= 0.0:
				_late_in()
			else:
				_step_toward(goal, delta)
		"sitting":
			_clip_left -= delta
			if _clip_left <= 0.0:
				mode = "seated"
				_play("Sit_Chair_Idle")
		"floor_down":
			_clip_left -= delta
			if _clip_left <= 0.0:
				mode = "on_floor"
				_play("Sit_Floor_Idle")
		"rising":
			_clip_left -= delta
			if _clip_left <= 0.0:
				_walk_to_place()
		"leaving":
			_wait_left -= delta
			if _wait_left <= 0.0:
				_stand_up()
		"standing":
			_clip_left -= delta
			if _clip_left <= 0.0:
				_to_door()
		"to_door":
			_phase_left -= delta
			if _flat(door_inside - global_position).length() <= STEP_ARRIVE:
				mode = "to_porch"
			elif _phase_left <= 0.0:
				_fade_out()
			else:
				_step_toward(door_inside, delta)
		"to_porch":
			_phase_left -= delta
			if global_position.distance_to(porch) <= GLIDE_ARRIVE:
				_gone()
			elif _phase_left <= 0.0:
				_fade_out()
			else:
				_glide_toward(porch, delta)


func _sit_down() -> void:
	velocity = Vector3.ZERO
	_settle(true)
	mode = "sitting"
	_clip_left = SIT_SECONDS if _play_once("Sit_Chair_Down") else 0.0


func _late_in() -> void:
	print("[Hall] %s isn't at its place after %.0f s: placed there" % [name, walk_in_timeout])
	place_now()


# --- Told apart: the mark and the tint ---

## The guild's mark (PT-5), hanging from a bone (`cfg`: {colour, trim, bone, offset}, the data's mark): the red
## neckerchief fitted to this body (mark_scarf), or the plain kerchief in the data's colours on a body that has none. One
## mesh a body and one material for all of them; it casts no shadow.
func set_mark(cfg: Dictionary) -> void:
	if mark != null or model == null:
		return
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var bone := str(cfg.get("bone", "chest"))
	if skel.find_bone(bone) < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = MARK_NAME + "Slot"
	att.bone_name = bone
	skel.add_child(att)
	var mi := MeshInstance3D.new()
	mi.name = MARK_NAME
	var kit := _scarf_kit(mark_scarf(body_variant, using_fallback))
	if not kit.is_empty():
		mi.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse()   # modelled on the body as it stands at rest
	else:
		kit = _mark_kit(_colour_of(cfg.get("colour"), MARK_COLOUR), _colour_of(cfg.get("trim"), MARK_TRIM))
		mi.position = mark_spot(skel, bone, cfg.get("offset"))
	mi.mesh = kit["mesh"]
	mi.material_override = kit["material"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	att.add_child(mi)
	mark = mi


## Where the kerchief hangs on `bone`: the base of this body's own neck (the head bone's root in the rest pose, so a
## short body and a tall one both wear it at the neck), moved by the data's `offset`. A body with no head bone: the
## offset alone.
static func mark_spot(skel: Skeleton3D, bone: String, offset) -> Vector3:
	var at := Vector3.ZERO
	var b := skel.find_bone(bone)
	var head := skel.find_bone(HEAD_BONE)
	if b >= 0 and head >= 0:
		at = skel.get_bone_global_rest(b).affine_inverse() * skel.get_bone_global_rest(head).origin
	if offset is Array and (offset as Array).size() == 3:
		at += Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
	return at


## The neckerchief made for this body: its townsfolk.json row's `mark_scarf` (a scene with one mesh, in the body's own
## rest pose). None named, a file that is not there, or a fallback body: "", the plain kerchief.
static func mark_scarf(variant: Dictionary, fallback: bool) -> String:
	var f = variant.get("mark_scarf")
	return f if not fallback and f is String and f != "" and ResourceLoader.exists(f) else ""


## A fitted neckerchief's mesh, loaded once, and the one painted material they all share. {}: no such scarf.
static func _scarf_kit(path: String) -> Dictionary:
	if path == "":
		return {}
	if not _mark_kits.has(path):
		var scene := load(path) as PackedScene
		var made: Node = scene.instantiate() if scene != null else null
		var found := made.find_children("*", "MeshInstance3D", true, false) if made != null else []
		_mark_kits[path] = {} if found.is_empty() else {"mesh": (found[0] as MeshInstance3D).mesh, "material": _scarf_material()}
		if made != null:
			made.free()
	return _mark_kits[path]


static func _scarf_material() -> StandardMaterial3D:
	if not _mark_kits.has(SCARF_PAINT):
		var m := _cloth_material()
		m.albedo_texture = load(SCARF_PAINT)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.emission_texture = m.albedo_texture
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color.WHITE
		_mark_kits[SCARF_PAINT] = m
	return _mark_kits[SCARF_PAINT]


## Cloth that takes the light in bands as the bodies do; a little of its own colour glows, so the mark keeps it on a back
## turned to the light.
static func _cloth_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission_energy_multiplier = MARK_GLOW
	return m


static func _colour_of(raw, fallback: Color) -> Color:
	if raw is Array and (raw as Array).size() == 3:
		return Color(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback


## The plain kerchief's mesh and material for a pair of colours, made once. The colours are the vertices'.
static func _mark_kit(main: Color, trim: Color) -> Dictionary:
	var key := main.to_html(false) + trim.to_html(false)
	if not _mark_kits.has(key):
		var m := _cloth_material()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.emission = main
		_mark_kits[key] = {"mesh": _kerchief(main, trim), "material": m}
	return _mark_kits[key]


## The plain kerchief: a short mantle from the neck out over the shoulders, a long point down the back and a short one on the
## chest, each edged with the trim so it shows on cloth of its own colour and from behind (most seats turn their back
## to the camera). Its origin is the base of the neck; +Z is the wearer's front. Under 80 triangles, one surface.
static func _kerchief(main: Color, trim: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 14
	# the mantle's rings, top to bottom: [height, half width, half depth, the colour of the band that ends here]
	var rings := [[MARK_NECK_Y, 0.075, 0.08, main], [MARK_RIM_Y, MARK_HALF_WIDTH, MARK_HALF_DEPTH, main],
		[MARK_RIM_Y - 0.03, MARK_HALF_WIDTH + 0.02, MARK_HALF_DEPTH + 0.015, trim]]
	for r in rings.size() - 1:
		var up: Array = rings[r]
		var low: Array = rings[r + 1]
		st.set_color(low[3])
		for i in sides:
			var a0 := TAU * float(i) / float(sides)
			var a1 := TAU * float(i + 1) / float(sides)
			var t0 := Vector3(sin(a0) * float(up[1]), float(up[0]), cos(a0) * float(up[2]))
			var t1 := Vector3(sin(a1) * float(up[1]), float(up[0]), cos(a1) * float(up[2]))
			var b0 := Vector3(sin(a0) * float(low[1]), float(low[0]), cos(a0) * float(low[2]))
			var b1 := Vector3(sin(a1) * float(low[1]), float(low[0]), cos(a1) * float(low[2]))
			for v in [t0, b0, b1, t0, b1, t1]:
				st.set_normal(Vector3(v.x, 0.12, v.z).normalized())
				st.add_vertex(v)
	# the points: the trim's triangle on the cloth, the main colour's smaller one a finger's width outside it
	for side in [[-1.0, MARK_BACK_DROP, MARK_BACK_OUT, 0.17], [1.0, MARK_FRONT_DROP, MARK_FRONT_OUT, 0.10]]:
		var front: float = side[0]
		var drop: float = side[1]
		var out: float = side[2]
		var half: float = side[3]
		var top_y := MARK_RIM_Y - 0.02
		var top_z := front * (MARK_HALF_DEPTH + 0.015) * sqrt(maxf(1.0 - pow(half / (MARK_HALF_WIDTH + 0.02), 2.0), 0.0))
		var tip := Vector3(0.0, top_y - drop, front * out)
		var edge := [Vector3(-half, top_y, top_z), tip, Vector3(half, top_y, top_z)]
		var lift := Vector3(0.0, 0.0, front * 0.012)
		var inner := [Vector3(-half * 0.70, top_y - 0.005, top_z) + lift, tip + Vector3(0.0, drop * 0.20, 0.0) + lift,
			Vector3(half * 0.70, top_y - 0.005, top_z) + lift]
		for pair in [[edge, trim], [inner, main]]:
			st.set_color(pair[1])
			for v in pair[0]:
				st.set_normal(Vector3(0.0, 0.25, front).normalized())
				st.add_vertex(v)
	return st.commit()


## The cloth tint (PT-6): `rgb` multiplies the colour of a copy of the toon material on the cloth surface; the face and
## hair keep theirs, and the shared toon is never edited. `index` is the tint's number (the record's), kept to know
## when it changed.
func set_tint(index: int, rgb: Array) -> void:
	if index == tint_index or model == null or rgb.size() < 3:
		return
	tint_index = index
	if _cloth.is_empty():
		for n in model.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				if src == null or not str(src.resource_name).ends_with(CLOTH_SUFFIX):
					continue
				var drawn: Material = mi.get_surface_override_material(s)
				_cloth.append({"mesh": mi, "surface": s, "shared": drawn if drawn != null else src})
	for c in _cloth:
		var copy: Material = (c["shared"] as Material).duplicate()
		if copy is BaseMaterial3D:
			var base: Color = (copy as BaseMaterial3D).albedo_color
			(copy as BaseMaterial3D).albedo_color = Color(base.r * float(rgb[0]), base.g * float(rgb[1]), base.b * float(rgb[2]), base.a)
		elif copy is ShaderMaterial:
			var p = (copy as ShaderMaterial).get_shader_parameter("albedo_color")
			var b2: Color = p if p is Color else Color.WHITE
			(copy as ShaderMaterial).set_shader_parameter("albedo_color", Color(b2.r * float(rgb[0]), b2.g * float(rgb[1]), b2.b * float(rgb[2]), b2.a))
		(c["mesh"] as MeshInstance3D).set_surface_override_material(int(c["surface"]), copy)


# --- The evening drink ---

## What is in the right hand: nothing (`kind` or `state` ""), or `kind`'s vessel, "full" or "empty" (`row`: {full,
## empty}, two scene files). Held as the patrons hold their tankard: on handslot.r, upright, at the body's own scale.
func set_drink(kind: String, state: String, row: Dictionary) -> void:
	var want := "%s:%s" % [kind, state] if kind != "" and state != "" else ""
	if want == drink_shown:
		return
	_drop_drink()
	drink_shown = want
	if want == "" or model == null:
		return
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var slot := skel.find_bone(HAND_BONE)
	if slot < 0:
		return
	var path := str(row.get(state, ""))
	var scene := load(path) as PackedScene if path != "" and ResourceLoader.exists(path) else null
	var mug := scene.instantiate() as Node3D if scene else null
	if mug == null:
		return
	for a in model.find_children("*", "BoneAttachment3D", true, false):
		# whatever the body carries in that hand (a fallback body's items hang on the slot's child bones)
		var b := skel.find_bone((a as BoneAttachment3D).bone_name)
		if b >= 0 and (b == slot or skel.get_bone_parent(b) == slot) and (a as Node3D).visible:
			(a as Node3D).visible = false
			_hidden_items.append(a)
	var att := BoneAttachment3D.new()
	att.name = DRINK_SLOT
	att.bone_name = HAND_BONE
	skel.add_child(att)
	att.add_child(mug)
	drink_node = mug
	HandGrip.set_grip(model, true)
	mug.visible = false     # shown once it stands upright (two frames on)
	_upright_in = UPRIGHT_FRAMES
	set_process(true)


## The hand bone is tilted in the sit pose: once the attachment has followed the bone (two frames), the vessel in the
## hand is turned upright in the body's own frame, and rides the hand with that offset. Counted here, on whatever is in
## the hand by then (the patrons' one-shot connections can't be made twice in two frames by one body).
func _process(_delta: float) -> void:
	_upright_in -= 1
	if _upright_in > 0:
		return
	set_process(false)
	if drink_node != null and is_instance_valid(drink_node) and drink_node.is_inside_tree() and model:
		drink_node.global_basis = Basis(model.global_basis.get_rotation_quaternion()).scaled(Vector3.ONE * tankard_scale)
		drink_node.visible = true


func _drop_drink() -> void:
	if drink_node != null and is_instance_valid(drink_node):
		HandGrip.set_grip(model, false)
		var att := drink_node.get_parent()
		if att is BoneAttachment3D:   # the slot made for it in set_drink
			att.queue_free()
		else:
			drink_node.queue_free()
	drink_node = null
	for a in _hidden_items:
		if is_instance_valid(a):
			(a as Node3D).visible = true
	_hidden_items.clear()
