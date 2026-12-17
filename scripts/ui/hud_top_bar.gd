extends PanelContainer
## The status bar (2026-11-30, Raphael's HUD: "Bar at the bottom stays"). In the hall it is still the node
## GameUI/TopStatsBar (main_tavern.gd and its tests know it by that name), at the bottom centre: the Ledger button, the
## day and the clock, the stock, the tax, the reputation, on one strip of dark glass (paper_style.gd glass_box). Each
## stat is a gold Mate SC caption and a parchment value; thin rules split the groups. hud_stats.gd fills it through
## set_stat() and main_tavern.gd wires the Ledger button (ledger_pressed) to the Ledger (ledger_scroll.gd); nothing here
## reads the game. Only the Ledger button takes the mouse.
## 2026-12-03 (Raphael: "the menu of the indoors should follow through onto the outside", "increase the size of the
## bottom bar"): the town has one too (exteriorworld.gd, without the Ledger: with_ledger false), a third bigger than it
## was. On a window too narrow for it, it shrinks to fit.

signal ledger_pressed

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const MAIL_ICON := preload("res://scripts/ui/mail_icon.gd")
const CAPTION_SIZE := 20
const VALUE_SIZE := 27
const LEDGER_SIZE := 21
const KEY_SIZE := 17
const BOTTOM_MARGIN := 16.0
const SIDE_MARGIN := 12.0     # the least glass-free edge on a narrow window
const SCALE_STEP := 0.05
const SCALE_MIN := 0.5

## The stats in order, [key, caption] (no caption: the value alone); "|" is a thin rule between two groups.
const LAYOUT := ["|", ["day", "Day"], ["clock", ""], "|", ["gold", "Gold"], ["beer", "Beer"], ["wood", "Wood"], ["fire", "Fire"],
	"|", ["tax", "Tax"], "|", ["tavern", "Tavern"], ["guild", "Guild"]]   # Story 14.8: the two reputations
## A value that changes all day keeps the width of its widest text, so the stats after it don't shift as it ticks.
const WIDEST := {"clock": "23:50 · Late night", "tavern": "999 · Respected", "guild": "999 · Respected"}

var with_ledger := true        # set before it enters the tree: the Ledger button is the hall's
var _values: Dictionary = {}   # key -> its value Label
var _shown: Dictionary = {}    # key -> [text, color], to fill the row again at another size
var _k := 1.0                  # the size it is drawn at (1.0 unless the window is too narrow)
var _row: HBoxContainer
var _ledger_button: PanelContainer
var _ledger_open := false
var _ledger_hover := false
var _flat: StyleBoxFlat
var _lit: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := PAPER_STYLE.glass_box()
	box.content_margin_left = 10.0 if with_ledger else 22.0
	box.content_margin_right = 24.0
	box.content_margin_top += 3.0
	box.content_margin_bottom += 3.0
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0.0, 4.0)
	add_theme_stylebox_override("panel", box)
	_build_row()
	get_viewport().size_changed.connect(_fit)
	minimum_size_changed.connect(_shrink_to_fit, CONNECT_DEFERRED)


## The bottom centre of the screen, growing with its stats (in the hall the scene says so).
func place_bottom() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func _build_row() -> void:
	if _row:
		remove_child(_row)
		_row.queue_free()
	_values.clear()
	_row = HBoxContainer.new()
	_row.name = "Row"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", _px(21))
	add_child(_row)
	if with_ledger:
		_row.add_child(_make_ledger_button())
	var first := not with_ledger
	for item in LAYOUT:
		if not (first and item is String):   # no rule before the first stat when there is no Ledger button
			_row.add_child(_rule() if item is String else _stat(str(item[0]), str(item[1])))
		first = false
	for key in _shown:
		set_stat(str(key), str(_shown[key][0]), _shown[key][1])


func _px(n: float) -> int:
	return maxi(1, roundi(n * _k))


## The largest size, at most `from`, that fits between the window's sides. A window's change starts again from the full
## size; a wider stat only shrinks the row (so it can't flicker between two sizes).
func _fit(from := 1.0) -> void:
	if not is_inside_tree() or _row == null:
		return
	var room := get_viewport_rect().size.x - SIDE_MARGIN * 2.0
	if not is_equal_approx(from, _k):
		_k = from
		_build_row()
	while get_combined_minimum_size().x > room and _k > SCALE_MIN:
		_k = maxf(SCALE_MIN, _k - SCALE_STEP)
		_build_row()


func _shrink_to_fit() -> void:
	_fit(_k)


## Show a stat's value (its key from LAYOUT); color: the value's ink (parchment by default).
func set_stat(key: String, text: String, color: Color = PAPER_STYLE.CHRONICLE) -> void:
	var l: Label = _values.get(key)
	if l == null:
		return
	_shown[key] = [text, color]
	l.text = text
	l.add_theme_color_override("font_color", color)


## The Ledger button looks lit while the Ledger is unrolled.
func set_ledger_open(on: bool) -> void:
	_ledger_open = on
	_restyle_ledger_button()


func _restyle_ledger_button() -> void:
	if _ledger_button:
		_ledger_button.add_theme_stylebox_override("panel", _lit if (_ledger_open or _ledger_hover) else _flat)


## A small rolled scroll, "Ledger" and its key: a container (so it sizes to them) that lights on hover and takes the
## left click.
func _make_ledger_button() -> PanelContainer:
	var b := PanelContainer.new()
	b.name = "LedgerButton"
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "The Ledger (L)"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flat = StyleBoxFlat.new()
	_flat.bg_color = Color(0, 0, 0, 0)
	_flat.set_corner_radius_all(5)
	_flat.content_margin_left = 6.0
	_flat.content_margin_right = 10.0
	_flat.content_margin_top = 4.0
	_flat.content_margin_bottom = 4.0
	_lit = _flat.duplicate() as StyleBoxFlat
	_lit.bg_color = Color(PAPER_STYLE.GOLD, 0.12)
	_lit.border_color = Color(PAPER_STYLE.GOLD, 0.45)
	_lit.set_border_width_all(1)
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			b.accept_event()
			ledger_pressed.emit())
	b.mouse_entered.connect(func(): _ledger_hover = true; _restyle_ledger_button())
	b.mouse_exited.connect(func(): _ledger_hover = false; _restyle_ledger_button())
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", _px(10))
	var roll: Control = MAIL_ICON.new()
	roll.custom_minimum_size = Vector2(_px(54), _px(27))
	roll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll.setup("roll")
	hb.add_child(roll)
	var cap := Label.new()
	cap.text = "Ledger"
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_override("font", PAPER_STYLE.TITLE_FONT)
	cap.add_theme_font_size_override("font_size", _px(LEDGER_SIZE))
	cap.add_theme_color_override("font_color", PAPER_STYLE.GOLD)
	hb.add_child(cap)
	var key := Label.new()
	key.text = "L"
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.79, 0.73, 0.61)
	kb.set_corner_radius_all(3)
	kb.content_margin_left = 5.0
	kb.content_margin_right = 5.0
	kb.content_margin_top = 1.0
	kb.content_margin_bottom = 1.0
	key.add_theme_stylebox_override("normal", kb)
	key.add_theme_font_size_override("font_size", _px(KEY_SIZE))
	key.add_theme_color_override("font_color", Color(0.07, 0.05, 0.03))
	hb.add_child(key)
	b.add_child(hb)
	_ledger_button = b
	_restyle_ledger_button()
	return b


func _stat(key: String, caption: String) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.name = key.capitalize().replace(" ", "") + "Stat"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", _px(9))
	if caption != "":
		var c := Label.new()
		c.text = caption
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.add_theme_font_override("font", PAPER_STYLE.TITLE_FONT)
		c.add_theme_font_size_override("font_size", _px(CAPTION_SIZE))
		c.add_theme_color_override("font_color", PAPER_STYLE.GOLD)
		box.add_child(c)
	var v := Label.new()
	v.name = "Value"
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	v.add_theme_font_size_override("font_size", _px(VALUE_SIZE))
	v.add_theme_color_override("font_color", PAPER_STYLE.CHRONICLE)
	if WIDEST.has(key):
		v.custom_minimum_size.x = ceilf(PAPER_STYLE.BODY_FONT.get_string_size(str(WIDEST[key]), HORIZONTAL_ALIGNMENT_LEFT, -1,
			_px(VALUE_SIZE)).x)
	box.add_child(v)
	_values[key] = v
	return box


func _rule() -> VSeparator:
	var line := StyleBoxLine.new()
	line.vertical = true
	line.color = Color(PAPER_STYLE.EDGE, 0.9)
	line.thickness = 1
	line.grow_begin = -4.0
	line.grow_end = -4.0
	var sep := VSeparator.new()
	sep.add_theme_stylebox_override("separator", line)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep
