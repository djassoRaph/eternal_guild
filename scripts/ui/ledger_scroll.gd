extends Control
## The Ledger (2026-11-30, Raphael's HUD, mockup "Bar below": "hide the log behind a button that rolls it up and down
## behind the status bar"; he doesn't read the log at rest). The hall's record on a sheet of parchment rolled on a
## wooden rod that rests on the status bar's left end: the event log's lines (main_tavern.gd log_message), what was
## overheard, and every letter read, set aside or faded. The rod, the bar's Ledger button or L unrolls it upward from
## behind the bar; the same rolls it back. Lines are grouped under their day and stamped with the clock.
## One scroll: the text (EventLog, fit_content) grows inside LogContainer, which keeps to the newest line unless the
## player has scrolled up. This node is GameUI/MainArea: main_tavern.gd hides it while a popup is open (its _process).
## It comes before TopStatsBar in GameUI, so the bar draws over the sheet's foot.

signal ledger_toggled(open: bool)

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")

const WIDTH := 540.0
const ROD_H := 16.0
const CLOSED_H := 24.0        # the rod resting on the bar, a sliver of paper under it
const OPEN_H := 430.0
const OVERLAP := 10.0         # the sheet's foot behind the bar
const LEFT_INSET := 12.0
const ROLL_TIME := 0.5
const SHOW_TEXT_ABOVE := 70.0 # below this height the text is hidden (the sheet is only a sliver)
const MAX_LINES := 400
const TEXT_SIZE := 17
const CONSOLE_ONLY_PREFIX := "[GameManager]"   # GameManager's system twins of a player line stay in the console
const STAMP_INK := Color(0.52, 0.38, 0.03)     # the map board's INK_GOLD
const WOOD := Color(0.38, 0.23, 0.12)          # the map marker's MARKER_WOOD
const WOOD_DARK := Color(0.24, 0.14, 0.07)
const LINE := Color(0.12, 0.08, 0.05, 0.95)

@onready var _sheet: PanelContainer = $Sheet
@onready var _scroll: ScrollContainer = $Sheet/LogContainer
@onready var _log: RichTextLabel = $Sheet/LogContainer/EventLog

var is_open := false
var _h := CLOSED_H
var _tween: Tween
var _stick := true            # follow the newest line
var _header_day := -1
var _rod: Control


func _ready() -> void:
	add_to_group("ledger")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER_STYLE.PAPER
	sb.border_color = PAPER_STYLE.EDGE
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.content_margin_left = 20.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 14.0
	sb.content_margin_bottom = 18.0
	_sheet.add_theme_stylebox_override("panel", sb)
	_sheet.clip_contents = true
	_log.add_theme_font_override("normal_font", PAPER_STYLE.BODY_FONT)
	_log.add_theme_font_size_override("normal_font_size", TEXT_SIZE)
	_log.add_theme_color_override("default_color", PAPER_STYLE.INK)
	_log.add_theme_constant_override("line_separation", 2)
	var bar := _scroll.get_v_scroll_bar()
	_style_bar(bar)
	bar.changed.connect(_on_bar_changed)
	bar.value_changed.connect(_on_bar_moved)
	_rod = Control.new()
	_rod.name = "Rod"
	_rod.mouse_filter = Control.MOUSE_FILTER_STOP
	_rod.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_rod.tooltip_text = "The Ledger (L)"
	_rod.draw.connect(_draw_rod)
	_rod.gui_input.connect(_on_rod_input)
	add_child(_rod)
	_scroll.visible = false
	_follow_bar()


func _process(_delta: float) -> void:
	_follow_bar()


## Sit on the status bar's left end (GameUI/TopStatsBar, whose width follows its stats), the sheet's foot behind it.
func _follow_bar() -> void:
	var bar := get_parent().get_node_or_null("TopStatsBar") as Control if get_parent() else null
	if bar != null:
		position = Vector2(bar.position.x + LEFT_INSET, bar.position.y + OVERLAP - _h)
	size = Vector2(WIDTH, _h)
	if _rod:
		_rod.position = Vector2(-12.0, 0.0)
		_rod.size = Vector2(WIDTH + 24.0, ROD_H)


func toggle() -> void:
	set_open(not is_open)


func set_open(on: bool) -> void:
	if on == is_open and _tween == null:
		return
	is_open = on
	if _tween:
		_tween.kill()
	if on:
		_scroll.visible = true
		_to_newest()
	_tween = create_tween()
	_tween.tween_method(_set_height, _h, OPEN_H if on else CLOSED_H, ROLL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_roll_done)
	ledger_toggled.emit(on)


func _set_height(h: float) -> void:
	_h = h
	_scroll.visible = is_open or _h > SHOW_TEXT_ABOVE
	_follow_bar()


func _roll_done() -> void:
	_tween = null
	if not is_open:
		_scroll.visible = false
		_to_newest()


func _on_rod_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		toggle()


## L unrolls and rolls the Ledger, unless a screen holds the player (a popup, the map, a conversation) or the guild fell.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or event.keycode != KEY_L:
		return
	if not is_visible_in_tree() or ZONE_PROMPT_UI.modal_open(get_tree()) or GameManager.game_over_active:
		return
	if not get_tree().get_nodes_in_group("dialogue_open").is_empty():
		return
	toggle()
	get_viewport().set_input_as_handled()


## The rod: a wooden dowel with a knob at each end, the map marker's wood and ink.
func _draw_rod() -> void:
	var w := _rod.size.x
	var sb := StyleBoxFlat.new()
	sb.bg_color = WOOD
	sb.set_corner_radius_all(7)
	sb.border_color = LINE
	sb.set_border_width_all(2)
	_rod.draw_style_box(sb, Rect2(0.0, 0.0, w, ROD_H))
	_rod.draw_rect(Rect2(6.0, ROD_H * 0.58, w - 12.0, ROD_H * 0.28), WOOD_DARK)
	_rod.draw_line(Vector2(8.0, 4.0), Vector2(w - 8.0, 4.0), WOOD.lightened(0.3), 2.0)
	var knob := StyleBoxFlat.new()
	knob.bg_color = WOOD_DARK
	knob.set_corner_radius_all(5)
	knob.border_color = LINE
	knob.set_border_width_all(2)
	for x in [-8.0, w - 4.0]:
		_rod.draw_style_box(knob, Rect2(x, -5.0, 12.0, ROD_H + 10.0))


## Add one line, stamped with the hall clock's time ("" for none). The words are shown as written ("[" is not markup).
func append_line(message: String, stamp: String = "") -> void:
	if message.begins_with(CONSOLE_ONLY_PREFIX):
		return
	var line := message.replace("[", "[lb]")
	if stamp != "":
		line = "[color=#%s]%s[/color]  %s" % [STAMP_INK.to_html(false), stamp, line]
	_add(line)


## Something overheard at the bar (a rumour that didn't become a contract), in the softer ink.
func append_heard(text: String, stamp: String = "") -> void:
	var line := "[color=#%s]Overheard: %s[/color]" % [PAPER_STYLE.INK_SOFT.to_html(false), text.replace("[", "[lb]")]
	if stamp != "":
		line = "[color=#%s]%s[/color]  %s" % [STAMP_INK.to_html(false), stamp, line]
	_add(line)


## A letter that left the mail: "Letter read: Tax, 20 gold due tomorrow" (how: read, set aside, faded unread).
func append_filed(letter: Dictionary, how: String, stamp: String = "") -> void:
	var words := "%s, %s" % [str(letter.get("cap", "")), str(letter.get("what", ""))]
	var line := "[color=#%s][font=%s][font_size=15]Letter %s:[/font_size][/font] %s[/color]" % [
		PAPER_STYLE.INK_SOFT.to_html(false), PAPER_STYLE.TITLE_FONT.resource_path, how, words.replace("[", "[lb]")]
	if stamp != "":
		line = "[color=#%s]%s[/color]  %s" % [STAMP_INK.to_html(false), stamp, line]
	_add(line)


func _add(line: String) -> void:
	var day := int(GameManager.current_day)
	var text := _log.text
	if day != _header_day:
		_header_day = day
		var head := "[font=%s][font_size=18][color=#%s]Day %d[/color][/font_size][/font]" % [
			PAPER_STYLE.TITLE_FONT.resource_path, PAPER_STYLE.INK_SOFT.to_html(false), day]
		text = head if text == "" else text + "\n\n" + head
	text = line if text == "" else text + "\n" + line
	var lines := text.split("\n")
	if lines.size() > MAX_LINES:
		text = "\n".join(lines.slice(lines.size() - MAX_LINES))
	_log.text = text
	if not is_open:
		_stick = true


## A thin brown grabber on no track.
func _style_bar(bar: VScrollBar) -> void:
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 3.0
	track.content_margin_right = 3.0
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = PAPER_STYLE.EDGE.lightened(0.25 if state == "grabber_highlight" else (0.4 if state == "grabber_pressed" else 0.0))
		g.set_corner_radius_all(3)
		g.content_margin_left = 3.0
		g.content_margin_right = 3.0
		bar.add_theme_stylebox_override(state, g)


func _to_newest() -> void:
	_stick = true
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## The text grew (or the sheet changed height): stay on the newest line if we were on it.
func _on_bar_changed() -> void:
	if _stick:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## The player scrolled: following resumes once they are back at the bottom.
func _on_bar_moved(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	_stick = value >= bar.max_value - bar.page - 4.0
