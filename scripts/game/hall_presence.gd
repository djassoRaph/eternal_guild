# hall_presence.gd — the hired in the hall (Story 28.1; plan: documentation/design/13_ADVENTURERS_IN_THE_HALL.md, step 1).
# Added by main_tavern.gd beside the Bard. One rule puts the hall right (PT-1): compare() sets the bodies against
# GameManager.adventurers, once a second, and at once when the roster changed or a morning began. The record wins; a
# body (scripts/npcs/hall_adventurer.gd) is a view that holds the record's id and never writes to it.
# - Who is there (PT-2): every READY, RESTING or WOUNDED record has one body of its class, at every hour; ON_MISSION and
#   DEAD have none. The rules are scripts/game/hall_presence_rules.gd (pure); the data data/characters/hall_presence.json.
# - When the hall may move (PT-3): only while the day clock runs (not under a screen, in a conversation, the night or
#   the morning report). So someone sent leaves when the World Map closes, and nobody comes home before the report.
# - The first compare of a hall just loaded, and the first of a new day, PLACE: bodies are seated at once and a body with
#   no right to be there is simply gone. Any later compare WALKS: a new hire comes in by the front door, someone sent or
#   dismissed stands up and goes out, one after another.
# - Their own seat and cloth tint (PT-4, PT-6) are chosen once, when the person is first seen in the hall, and kept on
#   the record (GameManager.set_hall_place): the seat by its name, from the trait's list. The seats' names come from the
#   scene's markers (PatronSpawner.seats_from_markers), so a stored seat can be used before the spawner is ready; a seat
#   that still has to be chosen waits for it (the saved patrons sit down first). A name the scene no longer has, or one
#   two records hold: one warning, a new seat for the later hire.
# - The evening drink (PT-7, PT-8): from dusk each seated drinker holds their own vessel (the config's drink_vessels),
#   as many as GameManager.evening_pints() covers, full, then empty from their own minute. Nothing is charged.
# - Where they are (Story 28.2): at every compare HallMinds' rules (scripts/game/hall_minds_rules.gd, places) say where
#   each one is this hour for what is on their mind: their own seat, a borrowed chair (chosen here once and written in
#   the concern through HallMinds.borrow), or a standing or floor place (concerns.json's places). A new place (the
#   hour, a new concern): they get up and walk there, one after another; placing puts them there. Only a seated one
#   holds a drink. A good day cheers once, seated, at its own minute. The spawner is told the borrowed chairs and the
#   seats kept empty for the dead (reserved_now), and a hire's own seat is never one of them.
# - A quirk (Story 28.2): sitting in their own seat, the quirk's thing (quirks.json) is in front of them from its phase:
#   on the table a ray finds 0.55 m before the seat, else on the floor beside the chair. No shadow, no label. Out of
#   the seat it is gone. A habit of place is a place like the others (the rules give it at its hour).
# - They talk (Story 28.3): each body's talk zone says "Press E - Talk to <name>"; its E (talk_requested) opens the
#   dialogue window here: what they say is talk_plan's (the concern's conversation, hall_talk_rules.gd, once a day while
#   there is one to say; else the short line of their suit), who they are is talk_cast's (their name, their drawn face or
#   their Tarot card). HallMinds writes what was said when the first line shows (talk_begun); an Esc before it spends
#   nothing. A concern a talk eased keeps them in their own seat from the next morning (places, by the day).
# Loaded by path.
extends Node

const BODY_SCRIPT := "res://scripts/npcs/hall_adventurer.gd"
const PATRON_SCRIPT := "res://scripts/npcs/RealisticPatron.gd"
const BARD_SCRIPT := "res://scripts/game/bard.gd"
const DATA_PATH := "res://data/characters/hall_presence.json"
const Rules := preload("res://scripts/game/hall_presence_rules.gd")
const MindsRules := preload("res://scripts/game/hall_minds_rules.gd")
const DayClockRules := preload("res://scripts/game/day_clock_rules.gd")
const Spawner := preload("res://scripts/npcs/PatronSpawner.gd")
const Talk := preload("res://scripts/game/hall_talk_rules.gd")
const Runner := preload("res://scripts/dialogue/dialogue_runner.gd")
const TALK_DIR := "res://data/dialogue/adventurers/"   # Story 28.3: the hired's lines (and jobs.json, read from here)
const TALK_PROMPT := "Press E - Talk to %s"
const SEAT_GROUP := "patron_seat"
const CHECK_SECONDS := 1.0
const CHEER_WINDOW := 30.0   # the day clock's minutes after their own minute a good day may still cheer (a hall loaded later: none)
# A quirk's thing (Story 28.2): looked for from this far before the seat (a row's `ahead` wins) out to THING_REACH, in
# THING_STEP steps (a bar stool's counter is 1 m off its seat point, a chair's table 0.4), from this high above the
# floor; a hit this high above the floor is a table (the round tables 0.76 m, the bar's counter 1.02); else it goes on
# the floor this far to the sitter's right and this far forward (the seat's front corner, clear of a bench or an
# armchair, which have no collider). A table's collider can be lower than its drawn top (the round bar's counter, by
# 0.1 m): the thing stands on the drawn top when it is at most TOP_LIFT higher. Every physics layer but the people's (2).
const THING_AHEAD := 0.55
const THING_REACH := 1.3
const THING_STEP := 0.1
const THING_BESIDE := 0.55
const THING_FLOOR_AHEAD := 0.3
const TOP_LIFT := 0.15
const THING_RAY_FROM := 1.6
const TABLE_LOW := 0.5
const TABLE_HIGH := 1.3
const THING_MASK := 0xFFFFFFFF & ~0b10
const CARD_SIZE := Vector2(0.09, 0.15)   # the face-down Tarot card on the table, metres (a little large, to read)

## Where the bodies are added (the patrons' parent, TavernNavigation); found in the scene unless set first (tests).
var world_parent: Node3D = null
## The hall's PatronSpawner (its seats, who is on them, whether they are ready); found unless set first (tests).
var spawner: Node = null
## Whether the hall may move (tests); unset: the day clock is running.
var running_provider: Callable
## The day clock's minutes (tests); unset: GameManager.day_clock_minutes.
var minutes_provider: Callable
## hall_presence.json, checked by the rules (plus drink_from_minutes, the clock's minute for drink_from_phase). Tests may
## set `data_override` (laid over the file, one level deep) before the node enters.
var data: Dictionary = {}
var data_override: Dictionary = {}
var data_path := DATA_PATH
## The porch outside the front door and the point just inside it; bard.json's (porch, route_in) unless set first.
var porch := Vector3.INF
var door_inside := Vector3.INF
## The bodies in the hall, by the record's id (int). Someone on their way out is no longer here.
var bodies: Dictionary = {}
## Every warning given, once each (its key).
var warned: Dictionary = {}
## The quirks' things out, by the record's id (Story 28.2): each a Node3D before their own seat; its meta "thing_key"
## says which thing on which seat.
var things: Dictionary = {}
var _props: Dictionary = {}     # a prop's path -> what it loads as (null: it doesn't; warned once)
var _leavers: Array = []
var _placed_day := -1
var _urgent := true
var _check_left := 0.0
var _vessels: Dictionary = {}
var _clock: Dictionary = {}     # the day clock's config (its phases)
var _own_seen: Dictionary = {}  # id -> their own seat's name at the last compare (a renamed own seat is put right at once)
## Story 28.3: where the talk files are read (tests point it elsewhere).
var talk_dir := TALK_DIR
var _jobs = null                # jobs.json as the talk rules read it, once (null: not read yet)
var _job_ids = null             # a contract's name -> its template's id (DataManager's mission templates), once
var _talk_rng := RandomNumberGenerator.new()   # the short line's pick: never the shared random numbers the missions roll on


func _ready() -> void:
	add_to_group("hall_presence")
	_talk_rng.randomize()
	_load_data()
	var scene := get_tree().current_scene
	var found: Node = scene.find_child("PatronSpawner", true, false) if scene else null
	if spawner == null:
		spawner = found
	if world_parent == null and found and found.get_parent() is Node3D:
		world_parent = found.get_parent()
	if porch == Vector3.INF or door_inside == Vector3.INF:
		_door_points()
	if spawner != null and "reserved_provider" in spawner and not (spawner.reserved_provider as Callable).is_valid():
		spawner.reserved_provider = reserved_now
	AdventurerBus.adventurer_roster_changed.connect(_on_roster_changed)
	GameBus.day_phase_changed.connect(_on_day_phase)
	add_child(load("res://scripts/game/hall_evening.gd").new())   # Story 28.5: they have an evening (HallEvening)


func _load_data() -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
	var lines: Array = []
	if not (raw is Dictionary):
		lines.append("[Hall] missing: %s is not there or not a JSON object; the built-in copy" % data_path)
		raw = {}
	var laid: Dictionary = {}
	for k in raw:
		laid[k] = raw[k]
	for k in data_override:
		if laid.get(k) is Dictionary and data_override[k] is Dictionary:
			var both: Dictionary = (laid[k] as Dictionary).duplicate()
			both.merge(data_override[k], true)
			laid[k] = both
		else:
			laid[k] = data_override[k]
	data = Rules.checked(laid, lines)
	for line in lines:
		_warn(line, line)
	_clock = GameManager.day_clock_config()
	data["drink_from_minutes"] = Rules.phase_start(str(data["drink_from_phase"]), _clock, Rules.DUSK_MINUTES)


## The front door's two points, from the Bard's data (one source for the door): his porch and the last point of his
## way in.
func _door_points() -> void:
	var bard = load(BARD_SCRIPT)
	var d: Dictionary = bard.merged(bard.load_data(bard.DATA_PATH))
	var p: Array = d["bard"]["porch"]
	var route: Array = d["bard"]["route_in"]
	var last: Array = route[-1] if not route.is_empty() else [p[0], 0.0, p[2]]
	if porch == Vector3.INF:
		porch = Vector3(float(p[0]), float(p[1]), float(p[2]))
	if door_inside == Vector3.INF:
		door_inside = Vector3(float(last[0]), float(last[1]), float(last[2]))


func _warn(key: String, line: String) -> void:
	if warned.has(key):
		return
	warned[key] = true
	push_warning(line)


func _on_roster_changed() -> void:
	_urgent = true


func _on_day_phase(phase: String) -> void:
	if phase == "morning":
		_urgent = true


## Asked every frame while something is waiting to be shown (the roster changed, a morning began, the hall just loaded:
## the clock may be held for a while, and the first frame it runs again is the moment), else once a second.
func _process(delta: float) -> void:
	_check_left -= delta
	if _urgent or _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		compare()


func _running() -> bool:
	if running_provider.is_valid():
		return bool(running_provider.call())
	var clock = GameManager.day_clock_node()
	return clock == null or clock.is_running()


func _minutes() -> float:
	return float(minutes_provider.call()) if minutes_provider.is_valid() else float(GameManager.day_clock_minutes)


## The scene's seats by name: {name: {approach, sit, height, id}} (the markers in the tree, as the spawner reads them).
func _seat_map() -> Dictionary:
	var marks := []
	for n in get_tree().get_nodes_in_group(SEAT_GROUP):
		if n is Node3D and (n as Node3D).is_inside_tree():
			marks.append(n)
	var out := {}
	for s in Spawner.seats_from_markers(marks, []):
		out[str(s["id"])] = s
	return out


func _spawner_ready() -> bool:
	return spawner != null and is_instance_valid(spawner) and spawner.has_method("seats_ready") and spawner.seats_ready()


## Put the hall right. False while it may not move (the clock is held) or there is no hall; nothing changed then.
func compare() -> bool:
	if world_parent == null or not is_instance_valid(world_parent) or not world_parent.is_inside_tree() or not _running():
		return false
	_urgent = false
	var roster: Array = GameManager.adventurers
	var day := int(GameManager.current_day)
	var placing := day != _placed_day
	var seat_map := _seat_map()
	var here: Array = Rules.present(roster)
	var waiting := false   # somebody's seat has to wait for the spawner: this compare isn't the whole placing yet

	# Whose seat is whose: the first record to name a seat of the hall has it (the hire order), in the hall or out.
	var whose := {}
	for rec in roster:
		if rec is Dictionary and Rules.living(rec):
			var named := str(rec["seat"]) if rec.get("seat") is String else ""
			if named != "" and seat_map.has(named) and not whose.has(named):
				whose[named] = rec

	# Who is to be here, each with a seat and a tint on their record.
	var wanted := {}       # id -> the record
	var order := []        # the ids, in the hire order
	for rec in here:
		var id := int(rec.get("id", -1))
		var seat := str(rec["seat"]) if rec.get("seat") is String else ""
		if seat == "" or not whose.has(seat) or not is_same(whose[seat], rec):
			if seat != "":
				_warn("seat:%d:%s" % [id, seat], "[Hall] fallback: %s's seat '%s' is %s; a new seat" % [rec.get("name", id), seat,
					"another's" if whose.has(seat) else "not in the hall"])
			if not _spawner_ready():
				waiting = true
				continue
			seat = _choose_seat(rec, whose)
			if seat == "":
				_warn("full:%d" % id, "[Hall] no free seat for %s: not in the hall until one is" % [rec.get("name", id)])
				continue
			whose[seat] = rec
			GameManager.set_hall_place(rec, seat, _tint_of(rec, roster), _floor_at(seat_map[seat]))
		elif not Rules.valid_tint(rec) or not _same_at(rec, seat_map[seat]):
			GameManager.set_hall_place(rec, seat, _tint_of(rec, roster), _floor_at(seat_map[seat]))
		wanted[id] = rec
		order.append(id)

	# Bodies with no right to be here: gone at once when placing, else out by the door, one after another.
	var gap := 0.0
	for id in bodies.keys():
		var b = bodies[id]
		if not is_instance_valid(b):
			bodies.erase(id)
		elif not wanted.has(id):
			bodies.erase(id)
			if placing:
				b.queue_free()
			else:
				b.leave_hall(gap, door_inside, porch, float(data["leave_timeout_seconds"]))
				gap += float(data["leave_gap_seconds"])
				_leavers.append(b)
	_leavers = _leavers.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	if placing:
		for b in _leavers:
			b.queue_free()
		_leavers.clear()

	# Everybody who is to be here: a body, at their place for the hour or on their way to it, in their tint.
	var targets := _places(wanted, order, seat_map)
	var minutes := _minutes()
	var move_gap := 0.0
	for id in order:
		var rec: Dictionary = wanted[id]
		var t: Dictionary = targets[id]
		var b = bodies.get(id)
		if b == null:
			b = _make_body(id, rec, t)
			bodies[id] = b
			if placing:
				b.place_now()
			else:
				b.walk_in()
		else:
			var changed: bool = b.place_key != str(t["key"])
			if changed:
				var was_own: bool = b.pose == "sit" and b.seat_id == str(_own_seen.get(id, ""))
				b.set_place(str(t["key"]), str(t["how"]), str(t["seat"]), t["the_seat"], t["at"], float(t["facing"]))
				if placing:
					pass
				elif bool(t["own"]) and was_own and b.mode in ["seated", "sitting"]:
					b.place_now()   # their own seat renamed (a record put right): no walk
				else:
					b.move_on(move_gap)
					move_gap += float(data["leave_gap_seconds"])
			if placing and (changed or not b.is_settled()):
				b.place_now()
		_own_seen[id] = str(rec["seat"])
		b.set_tint(int(rec["hall_tint"]), data["tints"][int(rec["hall_tint"])])
		var cm := int(t["cheer"])
		if cm >= 0 and b.cheered_day != day and minutes >= float(cm) and minutes < float(cm) + CHEER_WINDOW and b.cheer():
			b.cheered_day = day

	_show_things(targets)
	_drinks(here, roster.size())
	if placing and not waiting:
		_placed_day = day
	return true


## A seat for `rec`, by trait: never one a patron is on or walking to, nor one that is somebody's (`whose`), borrowed
## or kept empty for the dead (reserved_now).
func _choose_seat(rec: Dictionary, whose: Dictionary) -> String:
	var seats: Array = spawner.seats
	var taken: Array = (spawner.occupied_tables as Dictionary).keys()
	var kept := reserved_now()
	for i in seats.size():
		var sid := str((seats[i] as Dictionary).get("id", "")) if seats[i] is Dictionary else ""
		if sid != "" and (whose.has(sid) or kept.has(sid)):
			taken.append(i)
	return Rules.choose_seat(str(rec.get("personality", "")), seats, taken, data["seats_by_trait"], randf())


## The seats that are somebody's, for the spawner (its reserved_provider): everybody's own, the chairs borrowed for what
## is on their mind, and the seats kept empty for the dead today.
func reserved_now() -> Array:
	return Rules.reserved(GameManager.adventurers, _empty_seats())


## Story 24.1 (AU-12): how many of the hired sit in the hall now (a chair, sitting down, or on the floor); the murmur
## counts them with the seated patrons.
func seated_count() -> int:
	var n := 0
	for id in bodies:
		var b = bodies[id]
		if is_instance_valid(b) and str(b.get("mode")) in ["seated", "sitting", "on_floor"]:
			n += 1
	return n


func _minds() -> Node:
	return GameManager.hall_minds() if GameManager.has_method("hall_minds") else null


func _empty_seats() -> Array:
	var m := _minds()
	return m.empty_now() if m != null else []


## The phase of the day clock now ("morning" … "late_night").
func _phase() -> String:
	return DayClockRules.phase_for(_minutes(), _clock)


## Where a seat is on the floor: [x, z] of its sit point; [] for a seat with none.
static func _floor_at(the_seat: Dictionary) -> Array:
	var t = the_seat.get("sit")
	return [(t as Transform3D).origin.x, (t as Transform3D).origin.z] if t is Transform3D else []


## Whether the record already keeps where its own seat is.
static func _same_at(rec: Dictionary, the_seat: Dictionary) -> bool:
	var want := _floor_at(the_seat)
	var have = rec.get("seat_at")
	return want.is_empty() or (have is Array and (have as Array).size() == 2 and (have[0] is float or have[0] is int)
		and (have[1] is float or have[1] is int) and is_equal_approx(float(have[0]), float(want[0])) and is_equal_approx(float(have[1]), float(want[1])))


## Each one's place this hour (Story 28.2), by id: {key, how ("sit", "stand", "floor"), seat, the_seat, at, facing,
## cheer, own, thing, thing_row}. HallMinds' rules give it; a borrowed chair is found here (_chair_for), by id, after
## everybody who sits in their own seat. thing: their quirk's, out now in their own seat ("" none). Without HallMinds:
## everybody in their own seat.
func _places(wanted: Dictionary, order: Array, seat_map: Dictionary) -> Dictionary:
	var minds := _minds()
	var placed: Dictionary = {}
	var rows := {}
	if minds != null:
		for r in minds.quirks:
			if r is Dictionary:
				rows[str((r as Dictionary).get("id", ""))] = r
		var held := {}   # who stands at a spot keeps it while they still want that place
		for id in bodies:
			var b = bodies[id]
			if is_instance_valid(b) and b.pose != "sit":
				held[id] = str(b.place_key)
		placed = MindsRules.places(order.map(func(i): return wanted[i]), _phase(), _minutes(), minds.cfg, rows, held, int(GameManager.current_day))
	var sits_on := {}    # id -> the seat they sit on this hour
	var chairs := []
	for id in order:
		var at := str((placed.get(id, {}) as Dictionary).get("at", "seat"))
		if at == "chair":
			chairs.append(id)
		elif at == "seat" or not (at in MindsRules.PLACES):
			sits_on[id] = str(wanted[id]["seat"])
	chairs.sort()
	var base := _not_to_borrow(seat_map)
	for id in chairs:
		var chair := _chair_for(wanted[id], placed[id], seat_map, base, sits_on, minds)
		sits_on[id] = chair if chair != "" else str(wanted[id]["seat"])
	var out := {}
	for id in order:
		var p: Dictionary = placed.get(id, {})
		var spot = p.get("spot", [])
		if not sits_on.has(id) and spot is Array and (spot as Array).size() == 4:
			var s: Array = spot
			out[id] = {"key": "%s:%d" % [p.get("at", ""), int(p.get("spot_index", -1))], "how": "floor" if str(p.get("pose", "")) == "floor" else "stand",
				"seat": "", "the_seat": {}, "at": Vector3(float(s[0]), float(s[1]), float(s[2])), "facing": float(s[3]), "cheer": -1, "own": false,
				"thing": "", "thing_row": {}}
		else:
			var name := str(sits_on.get(id, wanted[id]["seat"]))
			var own := name == str(wanted[id]["seat"])
			var thing := str(p.get("thing", "")) if own and rows.has(str(p.get("thing", ""))) else ""
			out[id] = {"key": "seat:" + name, "how": "sit", "seat": name, "the_seat": seat_map[name], "at": Vector3.ZERO, "facing": 0.0,
				"cheer": int(p.get("cheer", -1)), "own": own, "thing": thing, "thing_row": rows.get(thing, {})}
	return out


## The quirks' things (AC 2): whoever sits in their own seat, arrived and staying, has their quirk's thing in front of
## them from its phase (the target's `thing`); anybody else has none. Made once, kept while the thing and the seat are
## the same. A prop that doesn't load: nothing, with one warning.
func _show_things(targets: Dictionary) -> void:
	for id in things.keys():
		var n = things[id]
		var key := str((n as Node).get_meta("thing_key", "")) if is_instance_valid(n) else ""
		if key == "" or not _sits_for_thing(id, targets.get(id, {})) or key != _thing_key(targets.get(id, {})):
			if is_instance_valid(n):
				(n as Node).queue_free()
			things.erase(id)
	for id in targets:
		var t: Dictionary = targets[id]
		if things.has(id) or not _sits_for_thing(id, t):
			continue
		var n := _make_thing(t["thing_row"])
		if n == null:
			continue
		n.set_meta("thing_key", _thing_key(t))
		world_parent.add_child(n)
		n.global_transform = thing_at(world_parent.get_world_3d().direct_space_state, t["the_seat"], t["thing_row"])
		n.scale = Vector3.ONE * maxf(float(t["thing_row"].get("scale", 1.0)), 0.01)
		things[id] = n


## Whether `id`'s body sits, settled, on the seat of `t`, and `t` has a thing out.
func _sits_for_thing(id, t: Dictionary) -> bool:
	var b = bodies.get(id)
	return _thing_key(t) != "" and b != null and is_instance_valid(b) and b.mode == "seated" and b.is_settled() and b.place_key == str(t.get("key", ""))


static func _thing_key(t: Dictionary) -> String:
	var what := str(t.get("thing", ""))
	return "" if what == "" else "%s|%s" % [what, t.get("seat", "")]


## A quirk's thing, made from its row's `prop` (a mesh or a scene the game has; card_back: drawn here), with no shadow.
## null when the prop doesn't load (one warning).
func _make_thing(row: Dictionary) -> Node3D:
	var path := str(row.get("prop", ""))
	var node: Node3D = null
	if path == "card_back":
		node = _card_back()
	else:
		if not _props.has(path):
			_props[path] = load(path) if path != "" and ResourceLoader.exists(path) else null
		var res = _props[path]
		if res is Mesh:
			var mi := MeshInstance3D.new()
			mi.mesh = res
			mi.material_override = _textured(str(row.get("texture", "")), str(row.get("id", "")))
			node = mi
		elif res is PackedScene:
			var made = (res as PackedScene).instantiate()
			if made is Node3D:
				node = made
			elif made != null:
				made.free()
	if node == null:
		_warn("thing:%s" % row.get("id", ""), "[Hall] missing: quirk '%s' has no prop that loads (%s); nothing shown" % [row.get("id", ""), path])
		return null
	node.name = "Thing_%s" % row.get("id", "")
	for g in [node] + node.find_children("*", "GeometryInstance3D", true, false):
		if g is GeometryInstance3D:
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## A material wearing the texture at `path` (a prop whose mesh has none of its own: the dungeon props' atlas), made
## once a path; null when the row names none, or (one warning) one that doesn't load: the mesh as it is.
func _textured(path: String, quirk: String) -> Material:
	if path == "":
		return null
	var key := "tex:" + path
	if not _props.has(key):
		var tex = load(path) if ResourceLoader.exists(path) else null
		if tex is Texture2D:
			var m := StandardMaterial3D.new()
			m.albedo_texture = tex
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_props[key] = m
		else:
			_props[key] = null
			_warn("thing_tex:%s" % quirk, "[Hall] missing: quirk '%s''s texture %s doesn't load; the prop as it is" % [quirk, path])
	return _props[key]


## The Tarot card face down: a small flat quad with the card's back (tarot_card.json `back` when it loads, else the
## placeholder back the Codex draws: the field colour, a gold rule, a teal eye).
func _card_back() -> Node3D:
	var cfg: Dictionary = PortraitSocket.card_config()
	var path := str(cfg.get("back", ""))
	var tex = load(path) if path != "" and ResourceLoader.exists(path) else null
	if not (tex is Texture2D):
		tex = ImageTexture.create_from_image(card_back_image(Color.from_string(str(cfg.get("field_color", "#231c18")), Color(0.14, 0.11, 0.09))))
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var q := PlaneMesh.new()
	q.size = CARD_SIZE
	q.center_offset = Vector3(0.0, 0.003, 0.0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	return mi


## The placeholder card back as a small image (28 x 44): the field, a gold rule round it, a teal eye in the middle.
static func card_back_image(field: Color) -> Image:
	var img := Image.create(28, 44, false, Image.FORMAT_RGBA8)
	img.fill(field)
	var rule := Color(0.69, 0.55, 0.34)
	var eye := Color(0.25, 0.72, 0.65)
	for x in 28:
		for y in 44:
			var d := Vector2(x - 13.5, y - 21.5).length()
			if x < 2 or y < 2 or x >= 26 or y >= 42 or (d >= 5.0 and d < 6.5):
				img.set_pixel(x, y, rule)
			elif d < 5.0:
				img.set_pixel(x, y, eye)
	return img


## Where a quirk's thing stands for `the_seat` ({sit, height}): on the first table (TABLE_LOW to TABLE_HIGH above the
## floor) a ray down finds from `ahead` metres before the seat out to THING_REACH (and `side` to the sitter's right),
## a step in from its edge when it was further than `ahead`; else, and for a thing `on` the floor, on the lowest thing
## at the seat's front corner (THING_BESIDE to the right, or the row's `side`; THING_FLOOR_AHEAD forward). Facing the
## seat's way.
static func thing_at(space: PhysicsDirectSpaceState3D, the_seat: Dictionary, row: Dictionary) -> Transform3D:
	var s: Transform3D = the_seat["sit"]
	var floor_y: float = s.origin.y - float(the_seat.get("height", 0.45))
	var f := Vector3(s.basis.z.x, 0.0, s.basis.z.z)
	f = f.normalized() if f.length() > 0.001 else Vector3.BACK
	var right := f.cross(Vector3.UP)
	var turn := Basis(Vector3.UP, atan2(f.x, f.z))
	var side := float(row.get("side", 0.0))
	var on_floor := str(row.get("on", "")) == "floor"
	if not on_floor:
		var ahead := float(row.get("ahead", THING_AHEAD))
		var steps := maxi(int(floor((THING_REACH - ahead) / THING_STEP + 0.001)), 0)
		for i in steps + 1:
			var d := ahead + i * THING_STEP
			var p: Vector3 = s.origin + f * d + right * side
			var y := _table_top(space, p, floor_y)
			if is_nan(y):
				continue
			if i > 0:   # its near edge: a step in, while it is the same table
				var p2: Vector3 = p + f * THING_STEP
				var y2 := _table_top(space, p2, floor_y)
				if not is_nan(y2) and absf(y2 - y) < 0.05:
					return Transform3D(turn, Vector3(p2.x, y2, p2.z))
			return Transform3D(turn, Vector3(p.x, y, p.z))
	var q: Vector3 = s.origin + right * (side if on_floor and side > 0.0 else THING_BESIDE) + f * THING_FLOOR_AHEAD
	var from := floor_y + THING_RAY_FROM
	for _i in 4:   # under a neighbour's table: look again below it
		var y := _hit_below(space, q, from, floor_y - 0.3)
		if is_nan(y):
			break
		if y - floor_y < TABLE_LOW:
			return Transform3D(turn, Vector3(q.x, y, q.z))
		from = y - 0.02
	return Transform3D(turn, Vector3(q.x, floor_y, q.z))


## The top of a table at `at` (x, z): the first hit straight down when it is TABLE_LOW to TABLE_HIGH above `floor_y`,
## on its drawn top (_drawn_top); NAN otherwise.
static func _table_top(space: PhysicsDirectSpaceState3D, at: Vector3, floor_y: float) -> float:
	if space == null:
		return NAN
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, floor_y + THING_RAY_FROM, at.z), Vector3(at.x, floor_y - 0.3, at.z), THING_MASK)
	var hit := space.intersect_ray(q)
	if not hit.has("position"):
		return NAN
	var y := float((hit["position"] as Vector3).y)
	if y - floor_y < TABLE_LOW or y - floor_y > TABLE_HIGH:
		return NAN
	return _drawn_top(hit.get("collider"), at, y)


## How high the piece of furniture `collider` is part of is drawn at `at` (x, z): the highest mesh under the collider's
## parent whose box holds the point and tops `y` (the collider's top) by at most TOP_LIFT; `y` when none does. A parent
## with many children is a room, not a piece of furniture: `y`.
static func _drawn_top(collider, at: Vector3, y: float) -> float:
	var piece = collider.get_parent() if collider is Node and is_instance_valid(collider) else null
	if not (piece is Node) or (piece as Node).get_child_count() > 16:
		return y
	var top := y
	for m in (piece as Node).find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if at.x >= b.position.x and at.x <= b.end.x and at.z >= b.position.z and at.z <= b.end.z and b.end.y > top and b.end.y <= y + TOP_LIFT:
			top = b.end.y
	return top


## The height a ray straight down at `at` (x, z) from `from_y` to `to_y` first hits (THING_MASK), NAN when nothing.
static func _hit_below(space: PhysicsDirectSpaceState3D, at: Vector3, from_y: float, to_y: float) -> float:
	if space == null:
		return NAN
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, from_y, at.z), Vector3(at.x, to_y, at.z), THING_MASK)
	var hit := space.intersect_ray(q)
	return float((hit["position"] as Vector3).y) if hit.has("position") else NAN


## The seats nobody borrows whatever is written: everybody's own (also of those who are out), the ones kept empty for
## the dead, and those a patron is on or walking to.
func _not_to_borrow(seat_map: Dictionary) -> Array:
	var out := _empty_seats().duplicate()
	for rec in GameManager.adventurers:
		if rec is Dictionary and Rules.living(rec) and rec.get("seat") is String:
			out.append(str(rec["seat"]))
	if spawner != null and is_instance_valid(spawner):
		var seats: Array = spawner.seats
		for i in (spawner.occupied_tables as Dictionary).keys():
			if (i is int) and i >= 0 and i < seats.size() and seats[i] is Dictionary:
				out.append(str((seats[i] as Dictionary).get("id", "")))
	return out.filter(func(s): return seat_map.has(s))


## The chair `rec` borrows for what is on its mind (`p`, its place: at "chair", want company, near_empty or far_empty):
## the one written in its concern, while it is still free of the seats nobody borrows (`base`); none written: chosen
## now among the free ones (not `base`, not another's written chair, not one chosen this compare) and written once
## through HallMinds.borrow. Company: by the first of those who went too who sits this hour, else by one of the
## others (MindsRules.company_order; never by somebody new here), within NEIGHBOUR_METRES; a death: the nearest to the
## empty seat, or the farthest.
## "" when there is none: their own seat.
func _chair_for(rec: Dictionary, p: Dictionary, seat_map: Dictionary, base: Array, sits_on: Dictionary, minds: Node) -> String:
	var written := str(p.get("seat", ""))
	if written != "":
		return written if seat_map.has(written) and not base.has(written) else ""
	if minds == null:
		return ""
	var blocked: Array = base + Rules.reserved(GameManager.adventurers) + sits_on.values()
	var spots := {}
	for n in seat_map:
		var at := _floor_at(seat_map[n])
		if not at.is_empty():
			spots[n] = at
	var want := str(p.get("want", ""))
	var ev: Dictionary = minds.event_of(int(p.get("about", -1)))
	var chosen := ""
	if want == "company":
		var went: Array = [ev.get("adv_id", -1)] + (ev.get("with", []) if ev.get("with") is Array else [])
		var sitting: Array = sits_on.keys()
		var alone := []   # the new ones sit alone
		for r in GameManager.adventurers:
			if r is Dictionary and r.get("concern") is Dictionary and str(r["concern"].get("kind", "")) == "new_here":
				alone.append(r.get("id", -1))
		for other in MindsRules.company_order(int(rec.get("id", -1)), went, sitting, alone):
			var theirs := str(sits_on.get(other, ""))
			if seat_map.has(theirs):
				chosen = MindsRules.borrow(want, spots, blocked, _floor_at(seat_map[theirs]), MindsRules.NEIGHBOUR_METRES)
				if chosen != "":
					break
	else:
		var empty_one := str(ev.get("seat", ""))
		var anchor = _floor_at(seat_map[empty_one]) if seat_map.has(empty_one) else ev.get("seat_at", [])
		chosen = MindsRules.borrow(want, spots, blocked, anchor)
	if chosen != "":
		minds.borrow(rec, chosen)
	return chosen


func _tint_of(rec: Dictionary, roster: Array) -> int:
	return int(rec["hall_tint"]) if Rules.valid_tint(rec) else Rules.choose_tint(str(rec.get("class", "")), roster)


func _make_body(id: int, rec: Dictionary, t: Dictionary) -> Node:
	var b = load(BODY_SCRIPT).new()
	b.name = "Hired_%d" % id
	b.adventurer_id = id
	b.class_id = str(rec.get("class", ""))
	b.set_place(str(t["key"]), str(t["how"]), str(t["seat"]), t["the_seat"], t["at"], float(t["facing"]))
	b.porch = porch
	b.door_inside = door_inside
	b.walk_in_timeout = float(data["walk_in_timeout_seconds"])
	b.leave_timeout = float(data["leave_timeout_seconds"])
	b.prompt = TALK_PROMPT % str(rec.get("name", ""))   # Story 28.3: their zone's prompt
	b.talk_requested.connect(_on_talk)
	world_parent.add_child(b)
	b.set_mark(data["mark"])
	return b


# --- They talk (Story 28.3) ------------------------------------------------------------------------------------------

## What `rec` says if the player presses E by them now, nothing spent (AC 4, 5, 7): {path, title, lines, short, facts}.
## The concern's conversation (hall_talk_rules.gd pick, with its facts) on their first E of a day, while there is one
## to say and what it is about is still known; else the short line of their suit (short: its title; lines: none).
## `near`: the ids of the others in the hall, the nearest first. {} when there is no short line either: E does nothing
## (one warning).
func talk_plan(rec: Dictionary, near: Array = []) -> Dictionary:
	var minds := _minds()
	var cfg: Dictionary = minds.cfg if minds != null else {}
	var day := int(GameManager.current_day)
	var suit := MindsRules.suit_of(rec.get("tarot_card"), cfg.get("majors", MindsRules.DEFAULTS["majors"]))
	var concern := MindsRules.clean_concern(rec.get("concern"))
	var kind := str(concern.get("kind", ""))
	var td = rec.get("talked_day")
	var talked_today: bool = (td is int or td is float) and int(td) == day
	if minds != null and kind in Talk.FILES and not talked_today and _about_known(concern, minds):
		var path := talk_dir + kind + ".dialogue"
		var res := _talk_resource(path)
		if res != null:
			var warn: Array = []
			var pick: Dictionary = Talk.pick(rec, concern, minds.spoken, (res.get("titles") as Dictionary).keys(), suit, day, warn)
			for line in warn:
				_warn(str(line), str(line))
			if not pick.is_empty():
				var facts: Dictionary = Talk.facts(rec, concern, minds.events, GameManager.adventurers, near, day, _talk_jobs(), _contract_ids())
				if kind != "someone_died" or str(facts.get("about", "")) != "":
					facts["talk_body"] = str(pick["body"])
					return {"path": path, "title": str(pick["start"]), "lines": pick["lines"], "short": "", "facts": facts}
	return _short_plan(rec, suit)


## Who `rec` is in the window (AC 2, 3): {"adventurer": {name, texture}}, their drawn face (PortraitSocket.face_for: the
## record's, else one of the class's); no face: {"adventurer": {name, card, art}}, their Tarot card. A face that doesn't
## load: the card, one warning.
func talk_cast(rec: Dictionary) -> Dictionary:
	var who := str(rec.get("name", ""))
	var face := PortraitSocket.face_for(rec)
	if face != "":
		var tex = load(face) if ResourceLoader.exists(face) else null
		if tex is Texture2D:
			return {"adventurer": {"name": who, "texture": tex}}
		_warn("face:" + face, "[Talk] fallback: %s's face %s doesn't load: their Tarot card" % [who, face])
	return {"adventurer": {"name": who, "card": GameManager.tarot_card_of(rec), "art": PortraitSocket.resolve_card_art(rec)}}


## A body's E (talk_requested): the window, with what they say and who they are. Refused (another screen, a file
## missing): nothing spent, E theirs again after the cooldown. HallMinds writes the talk when its first line shows.
func _on_talk(b: Node) -> void:
	var id := int(b.get("adventurer_id"))
	var rec: Dictionary = {}
	for r in GameManager.adventurers:
		if r is Dictionary and int(r.get("id", -1)) == id:
			rec = r
			break
	var plan: Dictionary = talk_plan(rec, _near_ids(b)) if not rec.is_empty() else {}
	var res: Resource = Runner.load_dialogue(str(plan["path"])) if not plan.is_empty() else null
	var box: Node = Runner.open(b, res, str(plan["title"]), Runner.new_bridge(plan["facts"]), talk_cast(rec)) if res != null else null
	if box == null:
		b.conversation_over()
		return
	box.first_line.connect(_on_talk_shown.bind(id, plan["lines"], str(plan["short"])), CONNECT_ONE_SHOT)
	box.closed.connect(_on_talk_closed.bind(b), CONNECT_ONE_SHOT)


func _on_talk_shown(id: int, lines: Array, short_title: String) -> void:
	var minds := _minds()
	if minds != null:
		minds.talk_begun(id, lines, short_title)


func _on_talk_closed(b) -> void:
	if is_instance_valid(b):
		b.conversation_over()


## The ids of the others in the hall, the nearest to `b` first.
func _near_ids(b: Node) -> Array:
	var at: Vector3 = (b as Node3D).global_position if b is Node3D else Vector3.ZERO
	var others: Array = []
	for id in bodies:
		var o = bodies[id]
		if is_instance_valid(o) and o != b:
			others.append([at.distance_squared_to((o as Node3D).global_position), int(id)])
	others.sort_custom(func(x, y): return x[0] < y[0])
	return others.map(func(x): return x[1])


## The short line (AC 7): one of their suit's in short.dialogue, never the one they said last; {} when there is none.
func _short_plan(rec: Dictionary, suit: String) -> Dictionary:
	var path := talk_dir + Talk.SHORT_FILE + ".dialogue"
	var res := _talk_resource(path)
	if res == null:
		return {}
	var last := str(rec.get("last_short", "")) if rec.get("last_short") is String else ""
	var title := Talk.short(suit, (res.get("titles") as Dictionary).keys(), last, _talk_rng.randf())
	if title == "":
		_warn("talk:empty:" + path, "[Talk] fallback: %s has no short line: E does nothing" % path)
		return {}
	return {"path": path, "title": title, "lines": [], "short": title, "facts": {}}


## Whether what a death or a good day is about is still kept (an event dropped: nothing true to say, the short line).
func _about_known(concern: Dictionary, minds: Node) -> bool:
	if str(concern.get("kind", "")) in ["someone_died", "good_day"]:
		return not (minds.event_of(int(concern.get("about", -1))) as Dictionary).is_empty()
	return true


## A talk file, loaded (the runner's: imported, else its text compiled); missing or broken: null, one warning a file.
func _talk_resource(path: String) -> Resource:
	var short_file := path.get_file() == Talk.SHORT_FILE + ".dialogue"
	if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		_warn("talk:" + path, "[Talk] fallback: %s is missing: %s" % [path, "E does nothing" if short_file else "the short line"])
		return null
	var res := Runner.load_dialogue(path)
	if res == null or not (res.get("titles") is Dictionary):
		_warn("talk:" + path, "[Talk] fallback: %s doesn't load: %s" % [path, "E does nothing" if short_file else "the short line"])
		return null
	return res


## jobs.json as the talk rules read it, read and checked once (each bad row one warning).
func _talk_jobs() -> Dictionary:
	if _jobs == null:
		var path := TALK_DIR + "jobs.json"
		var raw = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		var lines: Array = []
		_jobs = Talk.checked_jobs(raw, lines)
		for line in lines:
			_warn(str(line), str(line))
	return _jobs


## A contract's own name -> its template's id (data/missions/mission_types.json, DataManager's), once.
func _contract_ids() -> Dictionary:
	if _job_ids == null:
		_job_ids = {}
		for t in DataManager.mission_types.get("mission_templates", []):
			if t is Dictionary and t.get("name") is String and t.get("id") is String:
				_job_ids[str(t["name"])] = str(t["id"])
	return _job_ids


## The evening's drinks: from dusk, the first drinkers in the hall (the hire order) as far as the evening's pints go;
## each seated one of them holds their own vessel, full, then the empty one from their own minute. Everybody else's
## hands are free. Before dusk nobody is asked how much beer there is (the evening's count starts at dusk).
func _drinks(here: Array, roster_size: int) -> void:
	var minutes := _minutes()
	var holders: Array = []
	if minutes >= float(data["drink_from_minutes"]):
		holders = Rules.drinks_out(here, GameManager.evening_pints(), int(GameManager.beer_shortage_days), roster_size)
	for rec in here:
		var id := int(rec.get("id", -1))
		var b = bodies.get(id)
		if b == null or not is_instance_valid(b):
			continue
		var kind: String = Rules.drink_of(rec)
		var state: String = Rules.drink_state(minutes, id, data) if id in holders and b.mode == "seated" else ""
		if kind == "" or state == "":
			b.set_drink("", "", {})
		else:
			b.set_drink(kind, state, _vessel(kind))


## A drink's vessel files ({full, empty}); the tankard, with one warning, when the config has no good row for it.
func _vessel(kind: String) -> Dictionary:
	if not _vessels.has(kind):
		var ps = load(PATRON_SCRIPT)
		var lines: Array = []
		_vessels[kind] = Rules.vessel_row(kind, DataManager.get_config("drink_vessels", {}),
			{"full": str(ps.TANKARD_FULL), "empty": str(ps.TANKARD_EMPTY)}, func(p): return ResourceLoader.exists(str(p)), lines)
		for line in lines:
			_warn("vessel:%s" % kind, line)
	return _vessels[kind]
