# tarot_reveal.gd — the Tarot card reveal (Story 17.3; DA-10, DA-11; FR-76).
#
# One newly unlocked card, full screen: "New entry unlocked: <name>" over the card's back, which turns to its face (the
# art the Codex draws for it: tarot_chapter.art_for), then the card's name, its arcana line and its unlock line (the
# Codex page's own words: tarot_chapter.page_view) and the first sentence of its note. Once the face has been up
# `min_seconds`: a hint and two buttons. Any key or Continue ends it; "Open the Codex" opens the book on the card's page,
# and the reveal ends when the book closes.
#
# While it is in the tree it is in "card_reveal" (one reveal at a time; the King's messenger waits for it) and in
# "blocks_player" (the player stands, E opens nothing, the day clock holds), and every key is its own: nothing under it
# reacts. It runs over a paused tree.
#
# The words and the look are data/reveal/tarot_reveal.json (config(): the built-in values and one warning when the file
# is missing or a key is bad). The look is a placeholder: a dim backdrop and the TarotCard as the Codex draws it.
# The caller (the autoload that queues the reveals) sets `card`, `codex`, `book_cfg`, `min_seconds` and `flip_seconds`
# before adding it. Loaded by path: no class name, and no autoload is named here.
extends CanvasLayer

signal finished

const CONFIG_PATH := "res://data/reveal/tarot_reveal.json"
const CARD_SCENE := "res://scenes/ui/TarotCard.tscn"
const BOOK_SCRIPT := "res://scripts/menus/codex_menu.gd"
const CHAPTER := preload("res://scripts/menus/codex/tarot_chapter.gd")
const TAROT := preload("res://scripts/tarot/tarot_unlocks.gd")
const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const LAYER := 120   # over the dialogue box, the pause menu and the fall screen (110) and the story panels (118); under the nod-off black (125) and the Codex (128)
const GROUPS := ["card_reveal", "blocks_player"]
const LINE_WIDTH := 620.0
const FOOTER_HEIGHT := 84.0
const DEFAULTS := {
	"title": "New entry unlocked: {name}",
	"continue": "Continue",
	"open_codex": "Open the Codex",
	"hint": "Press any key",
	"look": {"backdrop": "#000000c8", "ink": "#e8d8b0", "muted": "#b8a684", "card_size": [240, 400]},
}

## The config fallback warned (once a session; tests read and reset it).
static var warnings := 0
## "The Codex can't be opened from the reveal" warned (once a session; tests read and reset it).
static var book_warnings := 0
static var _config: Dictionary = {}
static var _config_loaded := false

## The deck card to reveal (a tarot_deck.json entry).
var card: Dictionary = {}
## The codex whose unlock story the lines read (codex.dat in memory).
var codex: Dictionary = {}
## The Codex book's config (codex_ui.config()): the arcana line and the unlock line are its words.
var book_cfg: Dictionary = {}
## Seconds the face must be up before a key or a button ends the reveal (game_config.json tarot_reveal_min_seconds).
var min_seconds := 1.5
## Seconds the card takes to turn (game_config.json tarot_reveal_flip_seconds).
var flip_seconds := 0.6
## Seconds the back is shown before it turns.
var flip_delay := 0.3
## The deck the book reads when it is opened from here (null: the game's).
var deck = null
## The book's script (tests point it at nothing).
var book_script := BOOK_SCRIPT

var backdrop: ColorRect
var title_label: Label
var card_face: Control        # the TarotCard
var lines: VBoxContainer      # the four lines under the card; they fade in once the face is up
var name_label: Label
var arcana_label: Label
var unlock_label: Label
var lore_label: Label
var hint_label: Label
var continue_button: Button
var codex_button: Button
## The card has turned: its face is up.
var face_up := false
## `min_seconds` have passed since the face came up: a key or a button ends the reveal.
var input_open := false

var _done := false
var _book: Node = null


## data/reveal/tarot_reveal.json, checked, read once a session.
static func config() -> Dictionary:
	if not _config_loaded:
		var raw = null
		if FileAccess.file_exists(CONFIG_PATH):
			raw = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		set_config(raw)
	return _config


## Use `raw` as the file's content (tests; null = no file): checked, with the one warning a session when a key is bad.
static func set_config(raw) -> void:
	var warn: Array = []
	_config = checked(raw, warn)
	_config_loaded = true
	if not warn.is_empty() and warnings == 0:
		warnings += 1
		push_warning("[TarotReveal] fallback: %s; using the built-in values for those" % "; ".join(warn))


## Read the file again next time (tests).
static func reset_config() -> void:
	_config = {}
	_config_loaded = false


## `raw` as a full config (pure): every key DEFAULTS has, a missing or wrongly typed one at its built-in value and named
## in `warn`. card_size comes back as whole numbers.
static func checked(raw, warn: Array) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate(true)
	if not (raw is Dictionary):
		warn.append("%s is missing or not a JSON object" % CONFIG_PATH)
		return out
	for key in ["title", "continue", "open_codex", "hint"]:
		var v = raw.get(key)
		if v is String and v != "":
			out[key] = v
		else:
			warn.append("no '%s'" % key)
	var look = raw.get("look")
	if not (look is Dictionary):
		warn.append("no 'look'")
		return out
	for key in ["backdrop", "ink", "muted"]:
		var v = look.get(key)
		if v is String and Color.html_is_valid(v):
			out.look[key] = v
		else:
			warn.append("look.%s is not a colour" % key)
	var s = look.get("card_size")
	if s is Array and s.size() == 2 and s.all(func(n): return (n is int or n is float) and n >= 1):
		out.look.card_size = [int(s[0]), int(s[1])]
	else:
		warn.append("look.card_size is not [width, height]")
	return out


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS   # a fall screen or a story panel may have paused the tree
	for g in GROUPS:
		add_to_group(g)
	_build()
	card_face.set_back()
	var half := maxf(flip_seconds, 0.0) * 0.5
	var tw := create_tween()
	tw.tween_interval(maxf(flip_delay, 0.01))
	tw.tween_property(card_face, "scale:x", 0.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_show_face)
	tw.tween_property(card_face, "scale:x", 1.0, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_on_face_up)


## Every key is the reveal's (nothing under it reacts). Once `min_seconds` have passed, a key press ends it.
func _input(event: InputEvent) -> void:
	if _done or book() != null:
		return   # the book opened from here takes the keys itself
	if not (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if input_open and event.is_pressed() and not event.is_echo():
		finish()


## End the reveal: `finished` once, out of its groups, gone.
func finish() -> void:
	if _done:
		return
	_done = true
	for g in GROUPS:
		remove_from_group(g)
	visible = false
	finished.emit()
	queue_free()


## "Open the Codex": the book opens on this card's page (the world held while it is open, as the book in the hall does),
## the reveal hides behind it and ends when the book closes. No book: one warning, and the reveal ends at once.
func open_codex() -> void:
	if _done or _book != null:
		return
	var b: Node = make_book() if is_inside_tree() else null
	if b == null:
		if book_warnings == 0:
			book_warnings += 1
			push_warning("[TarotReveal] fallback: the Codex can't be opened from the reveal (%s); the reveal ends" % book_script)
		finish()
		return
	_book = b
	visible = false
	b.closed.connect(finish)
	b.tree_exited.connect(finish)   # freed without close() (a scene change): the reveal never waits behind nothing
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	host.add_child(b)


## The Codex book set to open on this card's page, not yet in the tree; null when its script doesn't load.
func make_book() -> Node:
	var script = load(book_script) if book_script != "" and ResourceLoader.exists(book_script) else null
	if not (script is GDScript):
		return null
	var b = (script as GDScript).new()
	if not (b is Node):
		return null
	b.codex = codex
	b.deck = deck
	b.pause_world = true
	b.opened_from = "reveal"
	b.start_chapter = "tarot"
	b.start_focus = str(card.get("id", ""))
	return b


## The book opened from here while it is open, else null.
func book() -> Node:
	return _book if _book != null and is_instance_valid(_book) and not _book.is_queued_for_deletion() else null


func _show_face() -> void:
	card_face.set_card(card, CHAPTER.art_for(card))


func _on_face_up() -> void:
	face_up = true
	create_tween().tween_property(lines, "modulate:a", 1.0, 0.35)
	get_tree().create_timer(maxf(min_seconds, 0.0), true).timeout.connect(_open_input)   # counts while the tree is paused too


func _open_input() -> void:
	if _done:
		return
	input_open = true
	hint_label.visible = true
	continue_button.visible = true
	codex_button.visible = true


func _build() -> void:
	var cfg := config()
	var look: Dictionary = cfg.look
	var ink := Color.from_string(str(look.ink), Color.WHITE)
	var muted := Color.from_string(str(look.muted), Color.GRAY)
	var card_size := Vector2(float(look.card_size[0]), float(look.card_size[1]))
	backdrop = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color.from_string(str(look.backdrop), Color(0, 0, 0, 0.78))
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP   # no click reaches the game under it
	add_child(backdrop)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	title_label = PAPER_STYLE.title_label(str(cfg.title).replace("{name}", str(card.get("name", ""))), 28, ink)
	title_label.name = "Title"
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title_label)

	var holder := Control.new()   # a plain Control: the card keeps its own size and turns about its centre
	holder.name = "CardHolder"
	holder.custom_minimum_size = card_size
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(holder)
	card_face = load(CARD_SCENE).instantiate()
	card_face.name = "Card"
	card_face.custom_minimum_size = card_size
	card_face.position = Vector2.ZERO
	card_face.size = card_size
	card_face.pivot_offset = card_size * 0.5
	holder.add_child(card_face)

	lines = VBoxContainer.new()
	lines.name = "Lines"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 4)
	lines.modulate.a = 0.0
	column.add_child(lines)
	var view: Dictionary = CHAPTER.page_view(card, codex, book_cfg)
	name_label = _line("Name", str(card.get("name", "")), PAPER_STYLE.TITLE_FONT, 24, ink)
	arcana_label = _line("Arcana", str(view.arcana_line), PAPER_STYLE.BODY_FONT, 17, muted)
	unlock_label = _line("Unlock", str(view.unlock_line), PAPER_STYLE.BODY_FONT, 17, muted)
	lore_label = _line("Lore", TAROT.first_sentence(TAROT.card_text(card, "codex_lore")), PAPER_STYLE.BODY_FONT, 18, ink)

	var footer := VBoxContainer.new()   # its height is kept: the hint and the buttons appear without moving the card
	footer.name = "Footer"
	footer.custom_minimum_size = Vector2(0.0, FOOTER_HEIGHT)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	hint_label = Label.new()
	hint_label.name = "Hint"
	hint_label.text = str(cfg.hint)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", muted)
	hint_label.visible = false
	footer.add_child(hint_label)
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	footer.add_child(row)
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.text = str(cfg["continue"])
	PAPER_STYLE.style_button(continue_button, true)
	continue_button.pressed.connect(finish)
	codex_button = Button.new()
	codex_button.name = "OpenCodex"
	codex_button.text = str(cfg.open_codex)
	PAPER_STYLE.style_button(codex_button)
	codex_button.pressed.connect(open_codex)
	for b in [continue_button, codex_button]:
		b.focus_mode = Control.FOCUS_NONE   # any key ends the reveal, so the buttons are the mouse's
		b.visible = false
		row.add_child(b)


## One centred line under the card; an empty one is hidden, not blank.
func _line(node_name: String, text: String, font: Font, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.name = node_name
	l.text = text
	l.visible = text != ""
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LINE_WIDTH, 0.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	lines.add_child(l)
	return l
