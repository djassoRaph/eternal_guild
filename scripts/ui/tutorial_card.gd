# tutorial_card.gd — the tutorial's card (Story 5.1, AC 5; decision TU-3): what the step is and what to do now.
#
# A paper card at the screen's top-left (data/tutorial/tutorial_paths.json `look`: card_width, margin, the sizes and the
# objective's colour): the step's title (Mate SC), its line (Simonetta), the objective in red ink. A CanvasLayer at 102:
# over the HUD (100), under the map table (105) and the story panels (118). It takes no input: every control ignores the
# mouse, and it never grabs a key (NFR-9). The director (tutorial_director.gd) fills it and says when it shows; the
# words are data.
extends CanvasLayer

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const LAYER := 102

var panel: PanelContainer
var title_label: Label
var text_label: Label
var objective_label: Label


func _init() -> void:
	layer = LAYER
	name = "TutorialCard"


func _ready() -> void:
	_build(GameManager.tutorial_paths().look)
	set_shown(false)


func _build(look: Dictionary) -> void:
	var margin := float(look.get("margin", 24))
	panel = PanelContainer.new()
	panel.name = "Card"
	panel.position = Vector2(margin, margin)
	panel.custom_minimum_size = Vector2(float(look.get("card_width", 400)), 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := PAPER_STYLE.sheet_box()
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	title_label = PAPER_STYLE.title_label("", int(look.get("title_size", 24)), PAPER_STYLE.INK)
	title_label.name = "Title"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(title_label)
	text_label = PAPER_STYLE.body_label("", int(look.get("text_size", 18)), PAPER_STYLE.INK)
	text_label.name = "Text"
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text_label)
	objective_label = PAPER_STYLE.body_label("", int(look.get("objective_size", 18)), look.get("objective_color", PAPER_STYLE.WAX))
	objective_label.name = "Objective"
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(objective_label)
	for c in panel.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The lines know the card's width from the start: a hidden container never lays its children out, so a wrapped
	# line measured at width 0 (one word a line) made the first card screen-tall (Stage D 2026-12-09).
	var inner := float(look.get("card_width", 400)) - box.content_margin_left - box.content_margin_right
	for l in [title_label, text_label, objective_label]:
		(l as Label).custom_minimum_size.x = inner
	# A Control grows to its minimum but never shrinks by itself: a shorter text fits the card back to its words.
	panel.minimum_size_changed.connect(_fit)


## The card's words; an empty line is hidden.
func show_card(title: String, text: String, objective: String) -> void:
	for pair in [[title_label, title], [text_label, text], [objective_label, objective]]:
		var l: Label = pair[0]
		l.text = pair[1]
		l.visible = pair[1] != ""


func set_shown(on: bool) -> void:
	if panel != null and panel.visible != on:
		panel.visible = on
		if on:
			panel.reset_size()


## The card's height back to its words (after a text change or a show), once the frame's layout has run.
func _fit() -> void:
	if panel != null and panel.visible:
		panel.reset_size.call_deferred()
