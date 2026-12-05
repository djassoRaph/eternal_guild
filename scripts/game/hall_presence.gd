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
# Loaded by path.
extends Node

const BODY_SCRIPT := "res://scripts/npcs/hall_adventurer.gd"
const PATRON_SCRIPT := "res://scripts/npcs/RealisticPatron.gd"
const BARD_SCRIPT := "res://scripts/game/bard.gd"
const DATA_PATH := "res://data/characters/hall_presence.json"
const Rules := preload("res://scripts/game/hall_presence_rules.gd")
const Spawner := preload("res://scripts/npcs/PatronSpawner.gd")
const SEAT_GROUP := "patron_seat"
const CHECK_SECONDS := 1.0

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
var _leavers: Array = []
var _placed_day := -1
var _urgent := true
var _check_left := 0.0
var _vessels: Dictionary = {}


func _ready() -> void:
	add_to_group("hall_presence")
	_load_data()
	var scene := get_tree().current_scene
	var found: Node = scene.find_child("PatronSpawner", true, false) if scene else null
	if spawner == null:
		spawner = found
	if world_parent == null and found and found.get_parent() is Node3D:
		world_parent = found.get_parent()
	if porch == Vector3.INF or door_inside == Vector3.INF:
		_door_points()
	AdventurerBus.adventurer_roster_changed.connect(_on_roster_changed)
	GameBus.day_phase_changed.connect(_on_day_phase)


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
	data["drink_from_minutes"] = Rules.phase_start(str(data["drink_from_phase"]), GameManager.day_clock_config(), Rules.DUSK_MINUTES)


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
			GameManager.set_hall_place(rec, seat, _tint_of(rec, roster))
		elif not Rules.valid_tint(rec):
			GameManager.set_hall_place(rec, seat, _tint_of(rec, roster))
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

	# Everybody who is to be here: a body, on their seat or on their way to it, in their tint.
	for id in order:
		var rec: Dictionary = wanted[id]
		var seat := str(rec["seat"])
		var b = bodies.get(id)
		if b == null:
			b = _make_body(id, rec, seat, seat_map[seat])
			bodies[id] = b
			if placing:
				b.place_seated()
			else:
				b.walk_in()
		else:
			if b.seat_id != seat:
				b.take_seat(seat, seat_map[seat])
			if placing and b.mode != "seated":
				b.place_seated()
		b.set_tint(int(rec["hall_tint"]), data["tints"][int(rec["hall_tint"])])

	_drinks(here, roster.size())
	if placing and not waiting:
		_placed_day = day
	return true


## A seat for `rec`, by trait: never one a patron is on or walking to, nor one that is somebody's (`whose`).
func _choose_seat(rec: Dictionary, whose: Dictionary) -> String:
	var seats: Array = spawner.seats
	var taken: Array = (spawner.occupied_tables as Dictionary).keys()
	for i in seats.size():
		if seats[i] is Dictionary and whose.has(str((seats[i] as Dictionary).get("id", ""))):
			taken.append(i)
	return Rules.choose_seat(str(rec.get("personality", "")), seats, taken, data["seats_by_trait"], randf())


func _tint_of(rec: Dictionary, roster: Array) -> int:
	return int(rec["hall_tint"]) if Rules.valid_tint(rec) else Rules.choose_tint(str(rec.get("class", "")), roster)


func _make_body(id: int, rec: Dictionary, seat: String, the_seat: Dictionary) -> Node:
	var b = load(BODY_SCRIPT).new()
	b.name = "Hired_%d" % id
	b.adventurer_id = id
	b.class_id = str(rec.get("class", ""))
	b.seat_id = seat
	b.seat = the_seat
	b.porch = porch
	b.door_inside = door_inside
	b.walk_in_timeout = float(data["walk_in_timeout_seconds"])
	b.leave_timeout = float(data["leave_timeout_seconds"])
	world_parent.add_child(b)
	b.set_mark(data["mark"])
	return b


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
