# round_bar.gd — the round bar's way in (Raphael's design 21, 2026-12-26): a big flap in the oak and two swing doors
# under it, at the back (φ 180). They open for the Bartender on his way in or out (bartender.gd flap_wanted()) and for
# the player who walks up to them, then close again. The flap lifts on its hinges; the doors fold right back against
# the counter's outside, so nothing stands in the way. They have no collision: the way in stays free, as it always was.
extends Node3D

const FLAP_LIFT := deg_to_rad(98.0)
const DOOR_SWING := deg_to_rad(160.0)
const OPEN_SECONDS := 0.45
const CLOSE_SECONDS := 0.7
const LINGER := 0.7                 # stays open a moment behind whoever came through
const PLAYER_HALF_WIDTH := 1.0      # the player opens it from straight in front (metres either side of φ 180)
const PLAYER_R := Vector2(1.5, 4.7) # ... and it stays up while he stands right behind it
const PLAYER_INSIDE := 1.7          # metres either side of φ 180 behind the counter: he may come round the ring at a run
const COUNTER_IN := 2.6
const UNHURRIED := 1.8              # m/s, his walk: faster than this he throws them open faster too

var _parts: Array = []              # [node, rest transform, axis, full angle]
var _open := 0.0
var _linger := 0.0
var _hurry := 1.0


func _ready() -> void:
	for spec in [["bar_flap", Vector3.RIGHT, FLAP_LIFT], ["bar_door_a", Vector3.UP, -DOOR_SWING], ["bar_door_b", Vector3.UP, DOOR_SWING]]:
		var n := find_child(spec[0], true, false) as Node3D
		if n == null:
			push_warning("[RoundBar] missing: %s in the bar's model, it will not open" % spec[0])
			continue
		_parts.append([n, n.transform, spec[1], spec[2]])


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if wanted():
		_linger = LINGER
	else:
		_linger = maxf(0.0, _linger - delta)
	var goal := 1.0 if _linger > 0.0 else 0.0
	if _open == goal:
		return
	_open = move_toward(_open, goal, delta / (OPEN_SECONDS / _hurry if goal > _open else CLOSE_SECONDS))
	var k := smoothstep(0.0, 1.0, _open)
	for p in _parts:
		(p[0] as Node3D).transform = (p[1] as Transform3D) * Transform3D(Basis(p[2], float(p[3]) * k), Vector3.ZERO)


## How far open, 0 (shut) to 1.
func openness() -> float:
	return _open


## Whether someone is coming through.
func wanted() -> bool:
	_hurry = 1.0
	for s in get_tree().get_nodes_in_group("staff"):
		if s.has_method("flap_wanted") and s.flap_wanted():
			return true
	for p in get_tree().get_nodes_in_group("player"):
		if not p is Node3D:
			continue
		var v: Vector3 = global_basis.inverse() * (p.velocity if p is CharacterBody3D else Vector3.ZERO)
		if player_opens(to_local((p as Node3D).global_position), v.z):
			_hurry = maxf(1.0, absf(v.z) / UNHURRIED)
			return true
	return false


## Whether the player at a spot (in the bar's space) opens the way in. `coming` is his speed towards the bar from the
## back (m/s): the faster he comes, the earlier it starts, so it is up before he is under it, at a run too.
static func player_opens(at: Vector3, coming: float) -> bool:
	var inside := Vector2(at.x, at.z).length() < COUNTER_IN
	return at_flap(at, PLAYER_INSIDE if inside else PLAYER_HALF_WIDTH, PLAYER_R + Vector2(0.0, maxf(0.0, coming) * OPEN_SECONDS))


## Whether a spot (in the bar's space) is in front of the flap or just behind it.
static func at_flap(at: Vector3, half_width: float, radii: Vector2) -> bool:
	var r := Vector2(at.x, at.z).length()
	return at.z < 0.0 and absf(at.x) < half_width and r > radii.x and r < radii.y
