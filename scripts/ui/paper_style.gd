extends RefCounted
## The menus' paper and inks (2026-11-30, Raphael: the main menu's new background, then "the escape menu needs a bit
## of a refurbishing"): the title screen (main_menu.gd) and the pause menu (pause_menu.gd) share this look.
## The colours are the map board's (world_map_board.gd SCROLL_PAPER, SCROLL_EDGE, SCROLL_SLOT, INK, INK_SOFT,
## INK_RED), copied rather than preloaded so the title screen doesn't load the board and its hex map scene.
## The buttons are small scrolls like the map table's (map_table.gd _style_button); the titles are in Mate SC and the
## intro's gold, its "Chronicle" lead style (data/narrative/intro.json).

const PAPER := Color(0.87, 0.80, 0.63, 0.98)
const EDGE := Color(0.45, 0.32, 0.18, 1.0)
const SLOT := Color(0.78, 0.70, 0.52, 1.0)
const INK := Color(0.20, 0.13, 0.07, 1.0)
const INK_SOFT := Color(0.40, 0.31, 0.20, 1.0)
const WAX := Color(0.62, 0.13, 0.10, 1.0)            # the one button that matters, like a wax seal
const GOLD := Color("#deba76")                       # intro.json lead_color
const VEIL := Color(0.02, 0.04, 0.06, 0.62)          # over the paused game
const TITLE_FONT := preload("res://assets/fonts/matesc/MateSC-Regular.ttf")
const BUTTON_FONT_SIZE := 20

## The hall's HUD (2026-11-30, Raphael: "rework the data display"): the intro's "Chronicle" words (intro.json text_style:
## Simonetta in parchment, Mate SC captions in gold) on dark glass, so the hall shows through (hud_top_bar.gd,
## mail_stack.gd, the banners); the Ledger and an opened letter are paper (ledger_scroll.gd, mail_stack.gd).
const CHRONICLE := Color("#f6ecd6")                  # intro.json text_style color
const BODY_FONT := preload("res://assets/fonts/simonetta/Simonetta-Regular.ttf")
const GLASS := Color(0.07, 0.05, 0.035, 0.80)
const GLASS_OUTLINE := Color(0.04, 0.03, 0.02, 1.0)  # around letters that sit over the hall itself


## A small scroll: paper with rolled sides and ink letters, or red wax with paper letters.
static func style_button(b: Button, wax := false) -> void:
	var base: Color = WAX if wax else PAPER
	var edge: Color = WAX.darkened(0.4) if wax else EDGE
	var letters: Color = PAPER if wax else INK
	b.add_theme_stylebox_override("normal", button_box(base, edge))
	b.add_theme_stylebox_override("hover", button_box(base.lightened(0.12) if wax else SLOT, edge if wax else INK))
	b.add_theme_stylebox_override("pressed", button_box(base.darkened(0.18), edge))
	b.add_theme_stylebox_override("disabled", button_box(Color(base, 0.5), Color(edge, 0.5)))
	b.add_theme_stylebox_override("focus", focus_box())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, letters)
	b.add_theme_color_override("font_disabled_color", Color(letters, 0.55))
	b.add_theme_font_override("font", TITLE_FONT)
	b.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)


static func button_box(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.border_width_left = 6      # the rolled sides, like a small scroll's
	s.border_width_right = 6
	s.set_corner_radius_all(3)
	s.content_margin_left = 18.0
	s.content_margin_right = 18.0
	s.content_margin_top = 7.0
	s.content_margin_bottom = 7.0
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0.0, 2.0)
	return s


## Keyboard focus: an ink outline just outside the button, drawn over its normal look.
static func focus_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color(INK, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.set_expand_margin_all(3.0)
	return s


## A sheet of paper with a thick edge and a soft shadow, for a panel or a menu's background.
static func sheet_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.border_color = EDGE
	s.set_border_width_all(3)
	s.set_corner_radius_all(4)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	s.shadow_size = 18
	s.shadow_offset = Vector2(0.0, 6.0)
	return s


## The HUD's dark glass: a thin brown edge, soft corners. Callers may change its colours' alpha afterwards (the log fades).
static func glass_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = GLASS
	s.border_color = Color(EDGE, 0.85)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


## A centred line of Mate SC.
static func title_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", TITLE_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A thin ink rule across a menu.
static func rule() -> HSeparator:
	var line := StyleBoxLine.new()
	line.color = Color(INK_SOFT, 0.6)
	line.thickness = 2
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", line)
	return sep


## The menus' confirmations and messages on paper: a brown title bar, a paper body, ink words, scroll buttons.
## Set it on an AcceptDialog or a ConfirmationDialog (dialog.theme) before it pops up.
static func dialog_theme() -> Theme:
	var t := Theme.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = EDGE.darkened(0.25)
	frame.set_corner_radius_all(4)
	frame.expand_margin_left = 6.0
	frame.expand_margin_right = 6.0
	frame.expand_margin_bottom = 6.0
	frame.expand_margin_top = 34.0       # the title bar
	frame.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	frame.shadow_size = 18
	frame.shadow_offset = Vector2(0.0, 6.0)
	t.set_stylebox("embedded_border", "Window", frame)
	t.set_stylebox("embedded_unfocused_border", "Window", frame)
	t.set_constant("title_height", "Window", 34)
	t.set_font("title_font", "Window", TITLE_FONT)
	t.set_font_size("title_font_size", "Window", 18)
	t.set_color("title_color", "Window", PAPER)
	var body := StyleBoxFlat.new()
	body.bg_color = PAPER
	body.set_content_margin_all(16.0)
	t.set_stylebox("panel", "AcceptDialog", body)
	t.set_constant("buttons_separation", "AcceptDialog", 14)
	t.set_color("font_color", "Label", INK)
	t.set_font_size("font_size", "Label", 18)
	t.set_stylebox("normal", "Button", button_box(PAPER, EDGE))
	t.set_stylebox("hover", "Button", button_box(SLOT, INK))
	t.set_stylebox("pressed", "Button", button_box(PAPER.darkened(0.18), EDGE))
	t.set_stylebox("focus", "Button", focus_box())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", INK)
	t.set_font("font", "Button", TITLE_FONT)
	t.set_font_size("font_size", "Button", 18)
	return t


## The hall's paper popups (2026-12-04, Raphael: the tavern menu and the sleep menu "need a better ux ui"): the bar's
## Tavern Management (tavern_management.gd, staff_panel.gd) and the bedroom (bedroom_popup.gd) are sheets like the pause
## menu's: a Mate SC title and captions, Simonetta words in ink, small scroll buttons, the one that matters in red wax.
const POPUP_TITLE_SIZE := 30
const CAPTION_SIZE := 17
const BODY_SIZE := 18
const NOTE_SIZE := 15
const OFFER_FONT_SIZE := 16


## A PopupPanel as a paper sheet. No shadow: a popup is a window and would cut it off at its edge.
static func style_popup(p: PopupPanel) -> void:
	var s := sheet_box()
	s.shadow_size = 0
	s.content_margin_left = 26.0
	s.content_margin_right = 26.0
	s.content_margin_top = 18.0
	s.content_margin_bottom = 20.0
	p.add_theme_stylebox_override("panel", s)


## Simonetta words in ink on an existing label.
static func style_body(l: Label, size := BODY_SIZE, color := INK) -> void:
	l.add_theme_font_override("font", BODY_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)


## Mate SC on an existing label: a title or a section's caption.
static func style_title(l: Label, size := POPUP_TITLE_SIZE, color := INK) -> void:
	l.add_theme_font_override("font", TITLE_FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)


## A line of Simonetta.
static func body_label(text: String, size := BODY_SIZE, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	style_body(l, size, color)
	return l


## A section's caption: Mate SC in soft ink, left.
static func caption_label(text: String) -> Label:
	var l := title_label(text, CAPTION_SIZE, INK_SOFT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## A small scroll for an offer or a row's action: style_button with smaller letters and tighter sides.
static func style_offer(b: Button, wax := false) -> void:
	style_button(b, wax)
	b.add_theme_font_size_override("font_size", OFFER_FONT_SIZE)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var box := b.get_theme_stylebox(k) as StyleBoxFlat
		if box != null:
			box.content_margin_left = 10.0
			box.content_margin_right = 10.0
			box.content_margin_top = 5.0
			box.content_margin_bottom = 5.0
			box.shadow_size = 2

