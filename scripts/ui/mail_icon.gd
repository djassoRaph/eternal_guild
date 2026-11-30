extends Control
## The mail's drawn icons (2026-11-30, the hall's HUD), all in one Control drawn at its own size:
##   "scroll"   a contract: the World Map's rolled-scroll marker (world_map_board.gd _draw_scroll_marker), larger, its
##              ribbon and seal in the danger's colour, so a contract in the mail looks like the one on the map
##   "letter"   other news: a sealed envelope, the wax by tone (threat red, good gold, info brown)
##   "seal"     an opened letter's big wax seal with ribbon tails (the hourglass of the guild; the crown on a crown notice)
##   "roll"     the Ledger button's small rolled scroll (no ribbon, no seal)
## Mouse passes through; the mail stack's row takes the clicks.

const PAPER := Color(0.91, 0.83, 0.63, 1.0)        # world_map_board.gd MARKER_PAPER
const PAPER_SHADE := Color(0.74, 0.63, 0.44, 1.0)  # MARKER_PAPER_SHADE
const WOOD := Color(0.38, 0.23, 0.12, 1.0)         # MARKER_WOOD
const LINE := Color(0.12, 0.08, 0.05, 0.95)        # MARKER_LINE
const FLAP := Color(0.85, 0.76, 0.54, 1.0)
const TONE_WAX := {"threat": Color(0.62, 0.13, 0.10), "good": Color(0.72, 0.54, 0.11), "info": Color(0.35, 0.27, 0.19)}

var mode := "scroll"
var danger := 1
var tone := "info"
var emblem := "hourglass"     # "hourglass" or "crown" (seal mode)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_mode: String, p_danger := 1, p_tone := "info", p_emblem := "hourglass") -> Control:
	mode = p_mode
	danger = clampi(p_danger, 1, 5)
	tone = p_tone
	emblem = p_emblem
	queue_redraw()
	return self


## Same values as world_map_board.gd _danger_color (the ribbon, darkened like the marker's).
static func danger_color(d: int) -> Color:
	match d:
		1: return Color.GREEN
		2: return Color.YELLOW
		3: return Color.ORANGE
		4: return Color.RED
		5: return Color.PURPLE
	return Color.WHITE


## Same values as world_map_board.gd _danger_ink (the seal: the colours as ink on parchment).
static func danger_ink(d: int) -> Color:
	match d:
		1: return Color(0.13, 0.42, 0.15, 1.0)
		2: return Color(0.52, 0.38, 0.03, 1.0)
		3: return Color(0.70, 0.35, 0.04, 1.0)
		4: return Color(0.62, 0.13, 0.10, 1.0)
		5: return Color(0.40, 0.12, 0.50, 1.0)
	return Color(0.20, 0.13, 0.07, 1.0)


func _draw() -> void:
	match mode:
		"scroll":
			_scroll(true)
		"roll":
			_scroll(false)
		"letter":
			_envelope()
		"seal":
			_seal()


## The marker's scroll is 48 x 24 units around its centre; scaled to fit this Control.
func _scroll(dressed: bool) -> void:
	var k := minf(size.x / 48.0, size.y / 24.0)
	draw_set_transform(size * 0.5, 0.0, Vector2(k, k))
	var body := Rect2(-17.0, -8.0, 34.0, 16.0)
	draw_rect(body, PAPER)
	draw_rect(Rect2(body.position.x, 3.0, body.size.x, 5.0), PAPER_SHADE)
	draw_line(Vector2(-15.0, -5.5), Vector2(15.0, -5.5), PAPER.lightened(0.35), 1.5)
	draw_rect(body, LINE, false, 1.5)
	for side in [-1.0, 1.0]:
		var knob := Rect2(Vector2(side * 19.5 - 2.5, -10.0), Vector2(5.0, 20.0))
		draw_rect(knob, WOOD)
		draw_rect(knob, LINE, false, 1.5)
	if dressed:
		draw_rect(Rect2(-3.0, -8.0, 6.0, 16.0), danger_color(danger).darkened(0.15))
		draw_circle(Vector2(0.0, 0.5), 5.5, LINE)
		draw_circle(Vector2(0.0, 0.5), 4.5, danger_ink(danger))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## An envelope 40 x 24 units, its flap closed by the wax.
func _envelope() -> void:
	var k := minf(size.x / 48.0, size.y / 26.0)
	draw_set_transform(size * 0.5, 0.0, Vector2(k, k))
	var body := Rect2(-19.0, -11.0, 38.0, 22.0)
	draw_rect(body, PAPER)
	draw_line(Vector2(-19.0, 11.0), Vector2(-4.0, 0.0), PAPER_SHADE, 1.3)
	draw_line(Vector2(19.0, 11.0), Vector2(4.0, 0.0), PAPER_SHADE, 1.3)
	var flap := PackedVector2Array([Vector2(-19.0, -11.0), Vector2(0.0, 3.0), Vector2(19.0, -11.0)])
	draw_colored_polygon(flap, FLAP)
	draw_polyline(flap, LINE, 1.5)
	draw_rect(body, LINE, false, 1.5)
	draw_circle(Vector2(0.0, 3.0), 5.5, LINE)
	draw_circle(Vector2(0.0, 3.0), 4.5, _wax())
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The big seal: a wavy wax disc with two ribbon tails, 78 x 110 units.
func _seal() -> void:
	var k := minf(size.x / 78.0, size.y / 110.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var wax := _wax()
	if emblem != "crown":   # ribbon tails on every seal but the crown's notice
		var rib := wax.lightened(0.15)
		draw_colored_polygon(PackedVector2Array([Vector2(30, 52), Vector2(22, 108), Vector2(32, 98), Vector2(38, 108), Vector2(42, 54)]), rib)
		draw_colored_polygon(PackedVector2Array([Vector2(44, 54), Vector2(46, 108), Vector2(53, 97), Vector2(61, 106), Vector2(50, 50)]), rib.darkened(0.15))
	var pts := PackedVector2Array()
	for i in 32:
		var a := float(i) / 32.0 * TAU
		var r := 25.0 if i % 2 else 28.0
		pts.append(Vector2(39.0, 38.0) + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, wax)
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0, 0.35), 1.5)
	draw_arc(Vector2(39.0, 38.0), 18.0, 0.0, TAU, 40, Color(0, 0, 0, 0.28), 2.0)
	draw_circle(Vector2(33.0, 31.0), 9.0, Color(1, 1, 1, 0.12))
	var mark := Color(1.0, 0.9, 0.78, 0.6)
	var c := Vector2(39.0, 38.0)
	if emblem == "crown":
		draw_polyline(PackedVector2Array([c + Vector2(-10, 7), c + Vector2(-10, -4), c + Vector2(-5, 1), c + Vector2(0, -8),
			c + Vector2(5, 1), c + Vector2(10, -4), c + Vector2(10, 7), c + Vector2(-10, 7)]), mark, 2.2)
	else:
		draw_polyline(PackedVector2Array([c + Vector2(-7, -10), c + Vector2(7, -10), c + Vector2(1.5, 0), c + Vector2(7, 10),
			c + Vector2(-7, 10), c + Vector2(-1.5, 0), c + Vector2(-7, -10)]), mark, 2.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The wax: a contract's danger ink, else the tone's colour.
func _wax() -> Color:
	if tone == "danger":
		return danger_ink(danger)
	return TONE_WAX.get(tone, TONE_WAX.info)
