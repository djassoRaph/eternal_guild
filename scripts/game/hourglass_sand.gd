# hourglass_sand.gd — the sand in the Hourglass Pillar tells the time (Story 25.34, option 1, Raphael 2026-12-24).
#
# 6:00: all of it in the top bulb. Half has fallen at noon and the last grain lands at midnight; it runs a little faster in
# the morning, so in the cone of the bulb its surface sinks at a steady pace, which is what the eye reads. From midnight to 2:00 it melts and climbs back up like a lava lamp, and sets as sand again in the top bulb just
# before the day ends, so 2:00 and the next 6:00 look the same. Everything is a pure function of the day clock's minutes
# (day_clock_rules.gd: 6:00 = 360, 0:00 = 1440, 2:00 = 1560): a load, a jump of the debug clock or an early night needs no
# special case, and whatever holds the clock holds the sand.
#
# hourglass_pillar.gd adds one under its pillar_hourglass segment, whose glass is empty. The body drawn is the glass's inside
# (PROFILE); the shader (hourglass_sand.gdshader) finds the sand in it. PROFILE, CENTRE and HALF are the glass of
# b6_hourglass_pillar_v2.glb (the BMAD repo's pillar_clock.py: GP x GS, ZC, ZH): change them together. No class_name.
extends MeshInstance3D

const SHADER := preload("res://assets/shaders/hourglass_sand.gdshader")
const DAY_START := 360.0
const NOON := 720.0                 # half and half
const MIDNIGHT := 1440.0
const DAY_END := 1560.0
## The glass: its radius from the neck (0) to either end (18), its centre's height and half its height (metres, model space).
const PROFILE := [0.0318, 0.0365, 0.0559, 0.0855, 0.1144, 0.1471, 0.1752, 0.1975, 0.2178, 0.2353, 0.2502, 0.2624, 0.2717,
	0.2783, 0.2802, 0.2794, 0.2744, 0.2659, 0.2523]
const CENTRE := 1.566
const HALF := 0.490
const WALL := 0.005                 # the sand keeps off the glass
const FULL_LEVEL := 0.74            # how high the top bulb is filled at 6:00 (0 the neck, 1 its ceiling): its surface shows
const DIP := 1.0                    # the slope of the hollow over the neck (levels per metre from the axis)
const PILE := 1.15                  # the slope of the heap below
const BLOBS := 7
const RINGS := 28
const LEVELS := 48

## The clock's minutes (tests, pictures); unset: GameManager.day_clock_minutes.
var minutes_provider: Callable

static var _tables := {}            # "top" / "pile" / "top_flat" / "pile_flat" -> [volume at each level]; "whole" -> all the sand

var _mat: ShaderMaterial
var _time := 0.0


# ---------------------------------------------------------------- the rules (static: tests call them)

## {top: the share of the sand in the top bulb 0..1, melt: 0 sand .. 1 lava, flow: the stream runs} at these minutes.
static func state_at(minutes: float, start := DAY_START, end := DAY_END) -> Dictionary:
	if minutes < MIDNIGHT:
		var fallen := clampf((minutes - start) / maxf(MIDNIGHT - start, 1.0), 0.0, 1.0)
		var power := log(0.5) / log((MIDNIGHT - NOON) / (MIDNIGHT - DAY_START))
		return {"top": pow(1.0 - fallen, power), "melt": 0.0, "flow": fallen > 0.0 and fallen < 1.0}
	var k := clampf((minutes - MIDNIGHT) / maxf(end - MIDNIGHT, 1.0), 0.0, 1.0)
	return {"top": smoothstep(0.10, 0.90, k), "melt": smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.92, 1.0, k)), "flow": false}


## The glass's inner radius at a level (0 the neck .. 1 the end).
static func radius_at(level: float) -> float:
	var x := clampf(level, 0.0, 1.0) * (PROFILE.size() - 1)
	var i := mini(int(x), PROFILE.size() - 2)
	return lerpf(PROFILE[i], PROFILE[i + 1], x - i) - WALL


## The sand's volume in one bulb when its surface meets the axis at `level`. Top: the surface rises by `slope` away from the
## axis. Bottom (pile): levels still count from the neck, so the heap's surface sinks by `slope`.
static func volume(level: float, slope: float, pile: bool) -> float:
	var v := 0.0
	var dl := 1.0 / 40.0
	for j in 40:
		var l := (j + 0.5) * dl
		var r := radius_at(l)
		# the part of this slice's disc that is sand: r' < r with l <= level + slope r' (top), l >= level + slope r' (pile)
		var edge := (l - level) / maxf(slope, 0.0001)
		var area := 0.0
		if pile:
			area = pow(clampf(edge, 0.0, r), 2.0)
		else:
			area = r * r - pow(clampf(edge, 0.0, r), 2.0)
		v += area * dl
	return v


## The level at which that bulb holds `share` of the whole sand (the 6:00 filling).
static func level_for(share: float, pile: bool, flat: bool) -> float:
	var key := ("pile" if pile else "top") + ("_flat" if flat else "")
	var slope := 0.02 if flat else (PILE if pile else DIP)
	if not _tables.has(key):
		var t := []
		for i in LEVELS + 1:
			t.append(volume(lerpf(-0.35, 1.0, float(i) / LEVELS), slope, pile))
		_tables[key] = t
	if not _tables.has("whole"):
		_tables["whole"] = volume(FULL_LEVEL - DIP * 0.27, DIP, false)
	var want: float = clampf(share, 0.0, 1.0) * _tables["whole"]
	var tab: Array = _tables[key]
	for i in LEVELS:
		var a: float = tab[i]
		var b: float = tab[i + 1]
		if (want >= a and want <= b) or (want <= a and want >= b):
			if is_equal_approx(a, b):
				continue
			return lerpf(-0.35, 1.0, (i + (want - a) / (b - a)) / LEVELS)
	return 1.0 if pile else -0.35


# ---------------------------------------------------------------- the node

func _init() -> void:
	mesh = _body()
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("profile", PackedFloat32Array(PROFILE))
	_mat.set_shader_parameter("centre", CENTRE)
	_mat.set_shader_parameter("half_height", HALF)
	_mat.set_shader_parameter("wall", WALL)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	show_time(_minutes(), 0.0)


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		show_time(_minutes(), _time)


func set_glow(energy: float) -> void:
	_mat.set_shader_parameter("glow", energy)


## Draw this minute of the day; `seconds` moves the grains and the lava.
func show_time(minutes: float, seconds: float) -> void:
	var s := state_at(minutes)
	var melt: float = s.melt
	var pool := 1.0 - 0.10 * melt      # a tenth of it is in the blobs
	var top := _level(s.top * pool, false, melt)
	var pile := _level((1.0 - s.top) * pool, true, melt)
	_mat.set_shader_parameter("top_level", top)
	_mat.set_shader_parameter("pile_level", pile)
	_mat.set_shader_parameter("top_slope", lerpf(DIP, 0.02, melt))
	# the last of the wax draws in to a puddle instead of thinning to a film
	_mat.set_shader_parameter("pile_slope", lerpf(PILE, lerpf(0.02, 0.40, smoothstep(0.78, 0.96, pile)), melt))
	_mat.set_shader_parameter("melt", melt)
	_mat.set_shader_parameter("flow", 1.0 if s.flow else 0.0)
	_mat.set_shader_parameter("seconds", fmod(seconds, 600.0))
	_mat.set_shader_parameter("blobs", _blobs(seconds, melt, top, pile))


## level_for between the sand's slopes (melt 0) and the wax's flat pool (melt 1).
static func _level(share: float, pile: bool, melt: float) -> float:
	if melt <= 0.0:
		return level_for(share, pile, false)
	return lerpf(level_for(share, pile, false), level_for(share, pile, true), melt)


## The lava's blobs (x, height over the neck, z, radius): each leaves the pool below, squeezes through the neck, rises out of
## the pool above, hangs under the ceiling and sinks back into it.
static func _blobs(seconds: float, melt: float, top: float, pile: float) -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in BLOBS:
		var u := fposmod(seconds / (8.5 + 1.3 * (i % 3)) + i * 0.381966, 1.0)
		var from := -minf(pile + 0.10, 1.0)
		var peak := clampf(maxf(top + 0.30, 0.55), 0.0, 0.90)
		var level := 0.0
		if u < 0.72:
			var k := u / 0.72
			level = lerpf(from, peak, k * k * (3.0 - 2.0 * k) * 0.55 + k * 0.45)
		else:
			level = lerpf(peak, maxf(top - 0.10, 0.05), smoothstep(0.0, 1.0, (u - 0.72) / 0.28))
		var side := 0.105 * smoothstep(0.08, 0.5, absf(level))
		var a := i * 2.4 + seconds * 0.22
		var r := (0.062 + 0.020 * sin(i * 1.9)) * smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.90, 1.0, u)) * melt
		out.append(Vector4(cos(a) * side, level * HALF, sin(a) * side, r))
	return out


## The glass's inside as a closed body for the shader to march through.
static func _body() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for k in range(-(PROFILE.size() - 1), PROFILE.size()):
		rows.append(Vector2(PROFILE[absi(k)] - 0.001, CENTRE + HALF * k / (PROFILE.size() - 1)))
	var at := func(row: Vector2, i: int) -> Vector3:
		var a := TAU * i / RINGS
		return Vector3(cos(a) * row.x, row.y, sin(a) * row.x)
	for k in rows.size() - 1:
		for i in RINGS:
			var a: Vector3 = at.call(rows[k], i)
			var b: Vector3 = at.call(rows[k], i + 1)
			var c: Vector3 = at.call(rows[k + 1], i + 1)
			var d: Vector3 = at.call(rows[k + 1], i)
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	for i in RINGS:
		var lo: Vector2 = rows[0]
		var hi: Vector2 = rows[-1]
		for v in [Vector3(0, lo.y, 0), at.call(lo, i + 1), at.call(lo, i), Vector3(0, hi.y, 0), at.call(hi, i), at.call(hi, i + 1)]:
			st.add_vertex(v)
	return st.commit()


func _minutes() -> float:
	if minutes_provider.is_valid():
		return float(minutes_provider.call())
	var gm := get_node_or_null("/root/GameManager")
	return float(gm.day_clock_minutes) if gm and "day_clock_minutes" in gm else DAY_START
