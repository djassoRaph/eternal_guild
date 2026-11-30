extends PanelContainer
## The hall's status bar (2026-11-30, Raphael's HUD: "Bar at the bottom stays"). It is still the node GameUI/TopStatsBar
## (main_tavern.gd and its tests know it by that name), now at the bottom centre: the Ledger button, the day and the
## clock, the stock, the tax, the reputation, on one strip of dark glass (paper_style.gd glass_box). Each stat is a gold
## Mate SC caption and a parchment value; thin rules split the groups. main_tavern.gd fills it through set_stat() and
## wires the Ledger button (ledger_pressed) to the Ledger (ledger_scroll.gd); nothing here reads the game. Only the
## Ledger button takes the mouse.

signal ledger_pressed

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const MAIL_ICON := preload("res://scripts/ui/mail_icon.gd")
const CAPTION_SIZE := 15
const VALUE_SIZE := 20

## The stats in order, [key, caption] (no caption: the value alone); "|" is a thin rule between two groups.
const LAYOUT := ["|", ["day", "Day"], ["clock", ""], "|", ["gold", "Gold"], ["beer", "Beer"], ["wood", "Wood"], ["fire", "Fire"],
	"|", ["tax", "Tax"], "|", ["reputation", "Reputation"]]
## A value that changes all day keeps the width of its widest text, so the stats after it don't shift as it ticks.
const WIDEST := {"clock": "23:50 · Late night"}

var _values: Dictionary = {}   # key -> its value Label
var _ledger_button: PanelContainer
var _ledger_open := false
var _ledger_hover := false
var _flat: StyleBoxFlat
var _lit: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := PAPER_STYLE.glass_box()
	box.content_margin_left = 8.0
	box.content_margin_right = 18.0
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	box.shadow_size = 10
	box.shadow_offset = Vector2(0.0, 4.0)
	add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	row.add_child(_make_ledger_button())
	for item in LAYOUT:
		row.add_child(_rule() if item is String else _stat(str(item[0]), str(item[1])))


## Show a stat's value (its key from LAYOUT); color: the value's ink (parchment by default).
func set_stat(key: String, text: String, color: Color = PAPER_STYLE.CHRONICLE) -> void:
	var l: Label = _values.get(key)
	if l == null:
		return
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
	hb.add_theme_constant_override("separation", 8)
	var roll: Control = MAIL_ICON.new()
	roll.custom_minimum_size = Vector2(40, 20)
	roll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll.setup("roll")
	hb.add_child(roll)
	var cap := Label.new()
	cap.text = "Ledger"
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_override("font", PAPER_STYLE.TITLE_FONT)
	cap.add_theme_font_size_override("font_size", 16)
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
	key.add_theme_font_size_override("font_size", 13)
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
	box.add_theme_constant_override("separation", 7)
	if caption != "":
		var c := Label.new()
		c.text = caption
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.add_theme_font_override("font", PAPER_STYLE.TITLE_FONT)
		c.add_theme_font_size_override("font_size", CAPTION_SIZE)
		c.add_theme_color_override("font_color", PAPER_STYLE.GOLD)
		box.add_child(c)
	var v := Label.new()
	v.name = "Value"
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	v.add_theme_font_size_override("font_size", VALUE_SIZE)
	v.add_theme_color_override("font_color", PAPER_STYLE.CHRONICLE)
	if WIDEST.has(key):
		v.custom_minimum_size.x = ceilf(PAPER_STYLE.BODY_FONT.get_string_size(str(WIDEST[key]), HORIZONTAL_ALIGNMENT_LEFT, -1,
			VALUE_SIZE).x)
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
