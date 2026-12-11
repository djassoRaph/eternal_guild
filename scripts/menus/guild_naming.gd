# guild_naming.gd — the guild naming screen (Story 5.1, AC 2; decisions TU-6, TU-9): every new run starts here.
#
# GameManager.NEW_RUN_SCENE (scenes/GuildNaming.tscn): the main menu's New Game and the fall screen's New Run come here
# after GameManager.begin_new_run(). One paper sheet over the main menu's key art: the title, a field holding the
# default name (selected, so typing replaces it; game_config guild_name_max_length at most), the box "Walk me through
# the first day" (ticked for a first-time player, Story 5.6: GameManager.tutorial_offered; hidden when the profile has
# no tutorial path) and two buttons. Found the guild (or Enter in the field): GameManager.set_guild_name,
# start_tutorial(the box), then GameManager.INTRO_SCENE. Back (or Esc):
# GameManager.cancel_new_run() and the main menu (nothing was saved; Continue still loads the old run). The words are
# data/tutorial/tutorial_paths.json `naming` (DRAFT). Built in code; no autoload state but GameManager's run is touched,
# and SaveSystem never saves here (this root isn't a player_scene). `scene_changer` is a test seam.
extends Control

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const MENU_SCENE := "res://scenes/MainMenu.tscn"
const KEY_ART := "res://assets/ui/main_menu_background.png"
const FIELD_SIZE := 26

## Where a button goes: called with a scene path (tests record it); default: change the scene.
var scene_changer: Callable = Callable()

var title_label: Label
var field: LineEdit
var checkbox: CheckBox
var confirm_button: Button
var back_button: Button
var _leaving := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	field.grab_focus()
	field.select_all()


func _build() -> void:
	var naming: Dictionary = GameManager.tutorial_paths().naming
	var art := TextureRect.new()
	art.name = "KeyArt"
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(KEY_ART):
		art.texture = load(KEY_ART)
	add_child(art)
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = PAPER_STYLE.VEIL
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var sheet := PanelContainer.new()
	sheet.name = "Sheet"
	sheet.custom_minimum_size = Vector2(600, 0)
	var box := PAPER_STYLE.sheet_box()
	box.set_content_margin_all(36)
	sheet.add_theme_stylebox_override("panel", box)
	center.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	sheet.add_child(v)

	title_label = PAPER_STYLE.title_label(str(naming.title), 40, PAPER_STYLE.INK)
	title_label.name = "Title"
	v.add_child(title_label)
	v.add_child(PAPER_STYLE.rule())

	field = LineEdit.new()
	field.name = "NameField"
	field.text = GameManager.guild_display_name()
	field.max_length = GameManager.guild_name_max_length()
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size = Vector2(0, 56)
	field.add_theme_font_override("font", PAPER_STYLE.TITLE_FONT)
	field.add_theme_font_size_override("font_size", FIELD_SIZE)
	field.add_theme_color_override("font_color", PAPER_STYLE.INK)
	field.add_theme_color_override("caret_color", PAPER_STYLE.INK)
	field.add_theme_color_override("selection_color", Color(PAPER_STYLE.GOLD, 0.55))
	var slot := StyleBoxFlat.new()
	slot.bg_color = PAPER_STYLE.SLOT
	slot.border_color = PAPER_STYLE.EDGE
	slot.set_border_width_all(2)
	slot.set_corner_radius_all(3)
	slot.set_content_margin_all(10)
	field.add_theme_stylebox_override("normal", slot)
	var lit := slot.duplicate()
	lit.border_color = PAPER_STYLE.WAX
	field.add_theme_stylebox_override("focus", lit)
	field.text_submitted.connect(func(_t): confirm())
	v.add_child(field)

	checkbox = CheckBox.new()
	checkbox.name = "TutorialBox"
	checkbox.text = str(naming.checkbox)
	checkbox.button_pressed = GameManager.tutorial_offered()   # Story 5.6: a first-time player's box is ticked (codex.dat)
	checkbox.visible = GameManager.tutorial_path_id() != ""
	checkbox.focus_mode = Control.FOCUS_ALL
	checkbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	checkbox.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	checkbox.add_theme_font_size_override("font_size", PAPER_STYLE.BODY_SIZE + 2)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		checkbox.add_theme_color_override(c, PAPER_STYLE.INK)
	v.add_child(checkbox)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	back_button = Button.new()
	back_button.name = "Back"
	back_button.text = str(naming.back)
	back_button.custom_minimum_size = Vector2(180, 48)
	PAPER_STYLE.style_button(back_button, false)
	back_button.pressed.connect(back)
	row.add_child(back_button)
	confirm_button = Button.new()
	confirm_button.name = "Found"
	confirm_button.text = str(naming.confirm)
	confirm_button.custom_minimum_size = Vector2(240, 48)
	PAPER_STYLE.style_button(confirm_button, true)
	confirm_button.pressed.connect(confirm)
	row.add_child(confirm_button)


## Found the guild: the name kept (cleaned; empty = the default), the tutorial started when the box is ticked, the intro.
func confirm() -> void:
	if _leaving:
		return
	_leaving = true
	var kept := GameManager.set_guild_name(field.text)
	GameManager.start_tutorial(checkbox.visible and checkbox.button_pressed)
	print("[GuildNaming] founded '%s' (tutorial: %s)" % [kept, "on" if GameManager.tutorial_active() else "off"])
	_go(GameManager.INTRO_SCENE)


## Back: the new run is called off, the main menu.
func back() -> void:
	if _leaving:
		return
	_leaving = true
	GameManager.cancel_new_run()
	_go(MENU_SCENE)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		back()


func _go(path: String) -> void:
	if scene_changer.is_valid():
		scene_changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
