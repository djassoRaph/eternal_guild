# hall_evening.gd — they have an evening (Story 28.5; plan: documentation/design/13_ADVENTURERS_IN_THE_HALL.md §10
# step 4, its overheard talk). hall_presence.gd's child (HallEvening), made in its _ready: no autoload, no global class
# name, loaded by path. Once a second, of an evening, it looks for two of the hired sat side by side near the player and
# lets them say a few words to each other in the patrons' bubbles (8.4's patron_speech_bubble.gd), one line at a time.
# The rules are hall_evening_rules.gd; the lines are data/characters/hall_evening.json. Nothing changes because of it
# but HallMinds' list of what was heard (heard), so nothing repeats. Its own count, people and gap are not saved.
extends Node

const Rules := preload("res://scripts/game/hall_evening_rules.gd")
const PresenceRules := preload("res://scripts/game/hall_presence_rules.gd")
const MindsRules := preload("res://scripts/game/hall_minds_rules.gd")
const BUBBLE := preload("res://scripts/fx/patron_speech_bubble.gd")
const DATA_PATH := "res://data/characters/hall_evening.json"
const CHECK_SECONDS := 1.0          # hall_presence's own beat
const SIT_CLIP_SEAT := 0.45         # RealisticPatron.SIT_CLIP_SEAT: the sit clips' seat height
const SEAT_HEIGHT := 0.72           # a seat with no height (hall_adventurer's own default)
const FLOOR_SHAPE := "Architecture/Floor/StaticBody3D/CollisionShape3D"   # the hall's floor under world_parent (T0)

## The player's position (tests): a Callable returning a Vector3. Unset: PlayerManager.player's.
var player_provider: Callable
var data_path := DATA_PATH
var data_override = null           # the file's object in its place (tests); null: the file
var cfg: Dictionary = {}
var warned: Dictionary = {}

## This evening: its day, how many were heard, who has been in one (id -> true) and the pairs found spent (pair_key ->
## true), the running clock's seconds left before another may start.
var day := -1
var count := 0
var people: Dictionary = {}
var spent_pairs: Dictionary = {}
var gap_left := 0.0
## The exchange playing ({} when none): {id, lines, a, b, names: {a, b}, about, next: index, left: seconds}.
var playing: Dictionary = {}

var _bubbles: Dictionary = {}       # speaker id -> their bubble now
var _check_left := 0.0
var _box = null                     # the hall's floor as an AABB, flat (null: not known)
var _box_looked := false


func _init() -> void:
	name = "HallEvening"


func _ready() -> void:
	reload_data()


func _exit_tree() -> void:
	_free_bubbles()


## Reads hall_evening.json again (or data_override); each bad value or exchange is warned about once a session.
func reload_data() -> void:
	var raw = data_override
	if raw == null:
		raw = JSON.parse_string(FileAccess.get_file_as_string(data_path)) if FileAccess.file_exists(data_path) else null
	var lines: Array = []
	cfg = Rules.checked(raw, lines)
	for line in lines:
		if not warned.has(line):
			warned[line] = true
			push_warning(line)
	cfg["from_minutes"] = PresenceRules.phase_start(str(cfg["from_phase"]), GameManager.day_clock_config(), Rules.DUSK_MINUTES)


func _process(delta: float) -> void:
	step(delta)


## One tick of `delta` seconds: a new day starts a new evening; the exchange playing goes on, or stops; the gap runs
## down with the clock; once a second a new one may start.
func step(delta: float) -> void:
	var today := int(GameManager.current_day)
	if today != day:
		day = today
		reset_evening()
	var hall := get_parent()
	var running: bool = hall != null and hall.has_method("_running") and hall._running()
	if not playing.is_empty():
		_go_on(delta, running)
	elif running and gap_left > 0.0:
		gap_left -= delta
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		if playing.is_empty():
			try_start()


## The evening afresh (a new day, a load): nobody has talked, nothing is spent, no gap; the one playing stops.
func reset_evening() -> void:
	_free_bubbles()
	playing = {}
	count = 0
	people = {}
	spent_pairs = {}
	gap_left = 0.0


## Starts the first exchange that may start now (AC 1 to 4), if any. true when one did.
func try_start() -> bool:
	var hall := get_parent()
	if hall == null or not ("bodies" in hall) or not hall.has_method("_running") or not hall.has_method("_minutes"):
		return false
	var state := {"running": hall._running(), "playing": not playing.is_empty(), "count": count, "gap_left": gap_left}
	if not Rules.may_start(state, cfg, float(hall._minutes())):
		return false
	var player_at = _player_at()
	if not (player_at is Vector3):
		return false
	var minds: Node = GameManager.hall_minds() if GameManager.has_method("hall_minds") else null
	if minds == null:
		return false
	var recs := {}
	for r in GameManager.adventurers:
		if r is Dictionary and MindsRules._whole(r.get("id")):
			recs[int(r.id)] = r
	var rows := []
	var bodies: Dictionary = hall.bodies
	for id in bodies:
		var b = bodies[id]
		if _sat(b) and recs.has(int(id)):
			rows.append({"id": int(id), "mode": "seated", "settled": true, "at": (b as Node3D).global_position})
	var seated: Array = Rules.seated(rows)
	var at := {}
	for s in seated:
		at[int(s.id)] = s.at
	var box = _floor_box(hall)
	var cands := []
	for p in Rules.pairs(seated, float(cfg["pair_metres"])):
		var x := int(p[0])
		var y := int(p[1])
		if not Rules.pair_free({"people": people, "spent_pairs": spent_pairs}, x, y):
			continue
		var mid: Vector3 = (at[x] + at[y]) * 0.5
		if not Rules.within_hearing(player_at, mid, cfg, box):
			continue
		var sit: Dictionary = Rules.situation(recs[x], recs[y], minds.events)
		if sit.is_empty():
			continue
		var flat := Vector2((player_at as Vector3).x - mid.x, (player_at as Vector3).z - mid.z).length()
		cands.append({"when": sit.when, "dist": flat, "x": x, "y": y, "sit": sit})
	var majors = minds.cfg.get("majors", MindsRules.DEFAULTS["majors"]) if minds.cfg is Dictionary else MindsRules.DEFAULTS["majors"]
	for c in Rules.choose(cands):
		var ex: Dictionary = Rules.exchange_for(c.sit, cfg["exchanges"], minds.overheard, majors)
		if ex.is_empty():
			spent_pairs[Rules.pair_key(c.x, c.y)] = true   # all of theirs heard: silence, till tomorrow (AC 4)
			continue
		_begin(ex, c.sit, minds)
		return true
	return false


## Stops the exchange playing at once, its bubbles freed (AC 8). It still counts as heard; the rest is never said.
func stop() -> void:
	_free_bubbles()
	playing = {}
	gap_left = float(cfg.get("gap_seconds", Rules.DEFAULTS["gap_seconds"]))


func _begin(ex: Dictionary, sit: Dictionary, minds: Node) -> void:
	var a: Dictionary = sit.a
	var b: Dictionary = sit.b
	playing = {"id": str(ex.id), "lines": ex.lines, "a": int(a.id), "b": int(b.id), "about": str(sit.get("about", "")),
		"names": {"a": str(a.get("name", "")), "b": str(b.get("name", ""))}, "next": 0, "left": 0.0}
	_say_next()
	minds.heard(str(ex.id), int(a.id), int(b.id))
	count += 1
	people[int(a.id)] = true
	people[int(b.id)] = true


func _go_on(delta: float, running: bool) -> void:
	var hall := get_parent()
	var bodies: Dictionary = hall.bodies if hall != null and "bodies" in hall else {}
	if not running or not _sat(bodies.get(int(playing.a))) or not _sat(bodies.get(int(playing.b))):
		stop()
		return
	playing.left = float(playing.left) - delta
	if float(playing.left) > 0.0:
		return
	if int(playing.next) >= (playing.lines as Array).size():
		stop()   # its last line has had its time
		return
	_say_next()


## Shows the next line over its speaker (AC 6) and sets when the one after comes (or the end).
func _say_next() -> void:
	var lines: Array = playing.lines
	var i := int(playing.next)
	var line: Dictionary = lines[i]
	var by := str(line.by)
	var speaker := int(playing.a) if by == "a" else int(playing.b)
	var text := Rules.fill(str(line.text), str(playing.names.a), str(playing.names.b), str(playing.about))
	var hall := get_parent()
	var body = (hall.bodies as Dictionary).get(speaker) if hall != null and "bodies" in hall else null
	var before = _bubbles.get(speaker)
	if before != null and is_instance_valid(before):
		before.queue_free()
	_bubbles.erase(speaker)
	var line_seconds := float(cfg["line_seconds"])
	if body != null and is_instance_valid(body):
		var bubble = BUBBLE.new()
		bubble.position.y = _bubble_y(body)
		body.add_child(bubble)
		bubble.say(text, line_seconds)
		_bubbles[speaker] = bubble
	playing.next = i + 1
	playing.left = line_seconds + (float(cfg["beat_seconds"]) if i + 1 < lines.size() else 0.0)


## How high the bubble sits under the body: over their measured seated head by bubble_gap, as a patron's
## (RealisticPatron.seated_head_height); no measured head: the bubble's own height.
func _bubble_y(body) -> float:
	var top = body.body_variant.get("sit_head_top") if "body_variant" in body and body.body_variant is Dictionary else null
	var fallback: bool = bool(body.using_fallback) if "using_fallback" in body else true
	if fallback or not (top is float or top is int) or not is_finite(float(top)):
		return 0.0
	var seat_h := SEAT_HEIGHT
	if "seat" in body and body.seat is Dictionary:
		seat_h = float((body.seat as Dictionary).get("height", SEAT_HEIGHT))
	return float(top) + maxf(seat_h - SIT_CLIP_SEAT, 0.0) + float(cfg["bubble_gap"]) - float(BUBBLE.HEAD_HEIGHT)


## Whether `b` is a body sat in its seat and staying there: seated, settled, not leaving, not freed.
func _sat(b) -> bool:
	return b != null and is_instance_valid(b) and not b.is_queued_for_deletion() and b is Node3D and "mode" in b \
		and str(b.mode) == "seated" and b.has_method("is_settled") and b.is_settled()


func _player_at():
	if player_provider.is_valid():
		return player_provider.call()
	var p = PlayerManager.player if "player" in PlayerManager else null
	if p != null and is_instance_valid(p) and p is Node3D:
		return (p as Node3D).global_position
	return null


## The hall's floor, flat, from the scene (looked for once): the player must stand over it to hear (a bubble draws
## through walls). Not there (a test's stand-in hall): no such check.
func _floor_box(hall: Node):
	if _box_looked:
		return _box
	_box_looked = true
	var wp = hall.world_parent if "world_parent" in hall else null
	var cs = wp.get_node_or_null(FLOOR_SHAPE) if wp != null and is_instance_valid(wp) else null
	if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D:
		var size: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
		_box = (cs as CollisionShape3D).global_transform * AABB(-size * 0.5, size)
	return _box


func _free_bubbles() -> void:
	for k in _bubbles:
		var bb = _bubbles[k]
		if bb != null and is_instance_valid(bb):
			bb.queue_free()
	_bubbles = {}
