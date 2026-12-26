extends CanvasLayer
class_name SettingsMenu
## Code-built settings overlay: the volumes, fullscreen and the controls. Opened by the main menu and the pause menu;
## saves on Back (or Esc).
## 2026-12-11 (Raphael, seeing it over the pause menu: "settings menu neesd to be redone as well"): the menus' paper look
## (paper_style.gd), like the pause menu it opens from: an opaque paper sheet over the veil (nothing shows through it),
## a Mate SC title and captions, Simonetta words in ink, each volume an ink slider on a paper slot with its percent,
## Fullscreen and the keys as small scrolls, Back in red wax. Two columns (Sound and Display left, Controls right) so
## the sheet fits a 1280 x 720 window. Player-facing text is a DRAFT.

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const ACTION_LABELS := {
	"move_forward": "Move Forward",
	"move_backward": "Move Backward",
	"move_left": "Move Left",
	"move_right": "Move Right",
	"run": "Run (hold)",
	"run_toggle": "Keep Running",
	"jump": "Jump",
	"interact": "Interact",
}
const BUSES := ["Master", "Music", "Ambient", "SFX"]   # Ambient: Story 24.1 (the hall's sound)
const TITLE_TEXT := "Settings"
const REBIND_NOTE := "Click a key, then press the new one.\nEsc cancels."   # DRAFT text; two set lines, no autowrap
const LISTENING_TEXT := "Press a key…"
const LABEL_WIDTH := 110.0
const SLIDER_WIDTH := 210.0
const PERCENT_WIDTH := 52.0
const KEY_WIDTH := 130.0
const CONTROLS_WIDTH := 300.0
const COLUMN_GAP := 34
const KNOB_SIZE := 18

var _listening_action := ""
var _key_buttons := {}
var _fullscreen: Button = null


func _ready() -> void:
	layer = 128  # above other UI (the pause menu is 102-110, the map board 105, the dialogue box 110)
	process_mode = Node.PROCESS_MODE_ALWAYS  # works while the game is paused

	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(PAPER_STYLE.VEIL, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var sheet := PanelContainer.new()
	sheet.name = "Sheet"
	var paper := PAPER_STYLE.sheet_box()
	paper.bg_color = Color(PAPER_STYLE.PAPER, 1.0)   # opaque: the pause menu under it doesn't show through
	paper.content_margin_left = 34.0
	paper.content_margin_right = 34.0
	paper.content_margin_top = 20.0
	paper.content_margin_bottom = 24.0
	sheet.add_theme_stylebox_override("panel", paper)
	center.add_child(sheet)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	sheet.add_child(vbox)
	var title := PAPER_STYLE.title_label(TITLE_TEXT, 34, PAPER_STYLE.INK)
	title.name = "Title"
	vbox.add_child(title)
	vbox.add_child(PAPER_STYLE.rule())

	var cols := HBoxContainer.new()
	cols.name = "Columns"
	cols.add_theme_constant_override("separation", COLUMN_GAP)
	vbox.add_child(cols)

	var left := _column("Left")
	cols.add_child(left)
	left.add_child(PAPER_STYLE.caption_label("Sound"))
	for bus_name in BUSES:
		left.add_child(_make_volume_row(bus_name))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	left.add_child(gap)
	left.add_child(PAPER_STYLE.caption_label("Display"))
	left.add_child(_make_fullscreen_row())

	cols.add_child(_ink_column_rule())

	var right := _column("Right")
	right.custom_minimum_size = Vector2(CONTROLS_WIDTH, 0)
	cols.add_child(right)
	right.add_child(PAPER_STYLE.caption_label("Controls"))
	var note := PAPER_STYLE.body_label(REBIND_NOTE, PAPER_STYLE.NOTE_SIZE, PAPER_STYLE.INK_SOFT)
	note.name = "RebindNote"
	right.add_child(note)
	for action in SettingsManager.get_rebindable_actions():
		right.add_child(_make_keybind_row(action))
	var reset := Button.new()
	reset.name = "ResetControls"
	reset.text = "Reset Controls"
	PAPER_STYLE.style_offer(reset)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.pressed.connect(_on_reset_controls)
	right.add_child(reset)

	vbox.add_child(PAPER_STYLE.rule())
	var back := Button.new()
	back.name = "Back"
	back.text = "Back"
	PAPER_STYLE.style_button(back, true)   # the one that matters, in red wax
	back.custom_minimum_size = Vector2(200, 0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	vbox.add_child(back)


func _column(column_name: String) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.name = column_name
	c.add_theme_constant_override("separation", 9)
	return c


## A thin upright ink line between the columns.
func _ink_column_rule() -> VSeparator:
	var line := StyleBoxLine.new()
	line.vertical = true
	line.color = Color(PAPER_STYLE.INK_SOFT, 0.5)
	line.thickness = 2
	var sep := VSeparator.new()
	sep.add_theme_stylebox_override("separator", line)
	return sep


## One volume: its bus name (the row's first child: failsafe Test 60 reads it), the slider, its percent.
func _make_volume_row(bus_name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Volume_" + bus_name
	row.add_theme_constant_override("separation", 12)
	var label := PAPER_STYLE.body_label(bus_name)
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = SettingsManager.get_bus_volume(bus_name)  # set before connecting
	slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_slider(slider)
	row.add_child(slider)
	var pct := PAPER_STYLE.body_label(percent_text(slider.value), PAPER_STYLE.NOTE_SIZE, PAPER_STYLE.INK_SOFT)
	pct.name = "Percent"
	pct.custom_minimum_size = Vector2(PERCENT_WIDTH, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(pct)
	slider.value_changed.connect(_on_volume_changed.bind(bus_name, pct))
	return row


func _on_volume_changed(v: float, bus_name: String, pct: Label) -> void:
	SettingsManager.set_bus_volume(bus_name, v)
	pct.text = percent_text(v)


static func percent_text(v: float) -> String:
	return "%d%%" % roundi(clampf(v, 0.0, 1.0) * 100.0)


## An ink slider on a paper slot, its knob a drop of red wax.
static func style_slider(s: HSlider) -> void:
	var slot := StyleBoxFlat.new()
	slot.bg_color = PAPER_STYLE.SLOT
	slot.border_color = PAPER_STYLE.EDGE
	slot.set_border_width_all(1)
	slot.set_corner_radius_all(3)
	slot.content_margin_top = 3.0
	slot.content_margin_bottom = 3.0
	s.add_theme_stylebox_override("slider", slot)
	var fill := slot.duplicate() as StyleBoxFlat
	fill.bg_color = PAPER_STYLE.INK_SOFT
	s.add_theme_stylebox_override("grabber_area", fill)
	var fill_hover := slot.duplicate() as StyleBoxFlat
	fill_hover.bg_color = PAPER_STYLE.INK
	s.add_theme_stylebox_override("grabber_area_highlight", fill_hover)
	s.add_theme_icon_override("grabber", knob(PAPER_STYLE.WAX))
	s.add_theme_icon_override("grabber_highlight", knob(PAPER_STYLE.WAX.lightened(0.18)))
	s.add_theme_stylebox_override("focus", PAPER_STYLE.focus_box())


## A round knob: `color` with a darker rim, soft at the edge.
static func knob(color: Color) -> ImageTexture:
	var img := Image.create(KNOB_SIZE, KNOB_SIZE, false, Image.FORMAT_RGBA8)
	var c := (KNOB_SIZE - 1) / 2.0
	var r := KNOB_SIZE / 2.0 - 1.0
	var rim := color.darkened(0.45)
	for y in KNOB_SIZE:
		for x in KNOB_SIZE:
			var d := Vector2(x - c, y - c).length()
			var a := clampf(r + 0.5 - d, 0.0, 1.0)
			var col: Color = rim if d > r - 2.0 else color
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)


func _make_fullscreen_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "FullscreenRow"
	row.add_theme_constant_override("separation", 12)
	var label := PAPER_STYLE.body_label("Fullscreen")
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	row.add_child(label)
	var b := Button.new()
	b.name = "Fullscreen"
	b.toggle_mode = true
	b.button_pressed = SettingsManager.is_fullscreen()   # set before connecting
	b.text = on_off_text(b.button_pressed)
	b.custom_minimum_size = Vector2(90, 0)
	PAPER_STYLE.style_offer(b)
	b.toggled.connect(_on_fullscreen_toggled)
	row.add_child(b)
	_fullscreen = b
	return row


func _on_fullscreen_toggled(on: bool) -> void:
	SettingsManager.set_fullscreen(on)
	if _fullscreen:
		_fullscreen.text = on_off_text(on)


static func on_off_text(on: bool) -> String:
	return "On" if on else "Off"


func _make_keybind_row(action: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Key_" + action
	row.add_theme_constant_override("separation", 12)
	var label := PAPER_STYLE.body_label(ACTION_LABELS.get(action, action))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var btn := Button.new()
	btn.name = "KeyButton"
	btn.custom_minimum_size = Vector2(KEY_WIDTH, 0)
	btn.text = SettingsManager.get_action_key_label(action)
	PAPER_STYLE.style_offer(btn)
	btn.pressed.connect(_start_listening.bind(action))
	_key_buttons[action] = btn
	row.add_child(btn)
	return row


func _start_listening(action: String) -> void:
	if _listening_action != "":
		_refresh_key_button(_listening_action)  # cancel any prior listen
	_listening_action = action
	_key_buttons[action].text = LISTENING_TEXT
	PAPER_STYLE.style_offer(_key_buttons[action], true)   # the key waiting for its press, in wax


func _refresh_key_button(action: String) -> void:
	if _key_buttons.has(action):
		_key_buttons[action].text = SettingsManager.get_action_key_label(action)
		PAPER_STYLE.style_offer(_key_buttons[action])


func _on_reset_controls() -> void:
	SettingsManager.reset_keybinds()
	for a in _key_buttons:
		_refresh_key_button(a)


func _on_back_pressed() -> void:
	SettingsManager.save_settings()
	queue_free()


func _input(event: InputEvent) -> void:
	# Rebind capture takes priority while listening
	if _listening_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode != KEY_ESCAPE:  # Esc cancels the rebind
				SettingsManager.rebind_action(_listening_action, event)
			_refresh_key_button(_listening_action)
			_listening_action = ""
			get_viewport().set_input_as_handled()
		return
	# Otherwise Esc closes the overlay
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()
