# stone_card.gd — what a lore stone in the cemetery says (Story 19.2, DM-19): a slate card in the middle of the screen,
# the stone's face large, its age muted, its epitaph whole (wrapped, never trimmed), and Close. Esc, E or Close shuts it.
# Modal: it is in `blocks_player` (the player stands, the E prompt hides) and takes every key while open. It does NOT
# pause the tree: outside, time runs on (K-19); only the book pauses. A placeholder panel (`placeholder_stone_card`),
# its colours from memorial.json cemetery.placeholder. Set the texts before adding it. Loaded by path (no class name).
extends CanvasLayer

signal closed

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const WIDTH := 520.0

var face := ""
var age := ""
var epitaph := ""
var close_text := "Close"
var colors: Dictionary = {}      # {card, card_edge, text}

var _opened_frame := -1
var _closed := false


func _ready() -> void:
	layer = 90
	add_to_group("blocks_player")
	add_to_group("stone_card_open")
	_opened_frame = Engine.get_process_frames()
	var ink := _color("text", Color(0.93, 0.9, 0.83))
	var centre := CenterContainer.new()
	centre.name = "Centre"
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(centre)
	var panel := PanelContainer.new()
	panel.name = "placeholder_stone_card"
	var slate := StyleBoxFlat.new()
	slate.bg_color = _color("card", Color(0.17, 0.18, 0.17))
	slate.border_color = _color("card_edge", Color(0.33, 0.35, 0.31))
	slate.set_border_width_all(3)
	slate.set_corner_radius_all(4)
	slate.set_content_margin_all(26.0)
	slate.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	slate.shadow_size = 16
	panel.add_theme_stylebox_override("panel", slate)
	panel.custom_minimum_size = Vector2(WIDTH, 0.0)
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var face_label := PAPER_STYLE.title_label(face, 30, ink)
	face_label.name = "Face"
	face_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(face_label)
	var age_label := PAPER_STYLE.title_label(age, 17, Color(ink, 0.6))
	age_label.name = "Age"
	age_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(age_label)
	var words := PAPER_STYLE.body_label(epitaph, 21, ink)
	words.name = "Epitaph"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(WIDTH - 52.0, 0.0)
	column.add_child(words)
	var row := CenterContainer.new()
	column.add_child(row)
	var button := Button.new()
	button.name = "Close"
	button.text = close_text
	PAPER_STYLE.style_button(button)
	button.pressed.connect(close)
	row.add_child(button)


func _color(key: String, fallback: Color) -> Color:
	return Color.from_string(str(colors.get(key, "")), fallback)


## Every key is the card's while it is open; Esc or E shuts it (not the E that opened it).
func _input(event: InputEvent) -> void:
	if _closed or not (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if Engine.get_process_frames() == _opened_frame or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel") or event.is_action("interact"):
		close()


func close() -> void:
	if _closed:
		return
	_closed = true
	visible = false
	closed.emit()
	queue_free()
