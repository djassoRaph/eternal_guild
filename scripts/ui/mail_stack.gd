extends Control
## The hall's mail (2026-11-30, Raphael's HUD, mockup "Bar below" / "Opened mail"): GameManager's Mailbox drawn on the
## right edge, newest on top. A letter drops in from above, bounces and floats (the map board marker's bob); a label
## sits on its left. Left-click opens it as a sheet of paper beside the stack; closing it (Close, the letter again, Esc)
## counts as read. Right-click sets it aside quietly. Both, and the letters that fade after a day, go through the
## Mailbox, which tells the hall to file them in the Ledger.
## While this node is in the tree (group "mail_view"), NotificationManager sends its tax, staff and reputation events
## here instead of banners. It also posts the board's fresh contracts as one letter (missions_changed).
## main_tavern.gd adds it to GameUI (before PopupManager, so popups draw over it) and hides it while a popup is open.

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const MAIL_ICON := preload("res://scripts/ui/mail_icon.gd")
const MAIL_LETTERS := preload("res://scripts/game/mail_letters.gd")
const MAILBOX := preload("res://scripts/game/mailbox.gd")

const WIDTH := 560.0          # the stack's width: labels plus icons
const ROW_H := 60.0
const ICON := Vector2(84, 46)
const LABEL_MAX := 400.0
const NOTE_W := 580.0
const DROP_FROM := -420.0     # the letter falls from above the screen
const RIGHT_MARGIN := 22.0
const TOP_MARGIN := 26.0

var _rows := {}               # letter id -> row (HBoxContainer)
var _order: Array = []        # letter ids, newest first
var _note: Control = null
var _note_id := -1


func _ready() -> void:
	name = "MailStack"
	add_to_group("mail_view")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -WIDTH - RIGHT_MARGIN
	offset_right = -RIGHT_MARGIN
	offset_top = TOP_MARGIN
	offset_bottom = TOP_MARGIN + ROW_H * 8.0
	var mb = GameManager.mailbox()
	mb.letter_posted.connect(_on_posted)
	mb.letter_removed.connect(_on_removed)
	for l in mb.letters:
		_add_row(l, false)
	_layout(false)
	GameManager.missions_changed.connect(_mail_new_contracts)
	_mail_new_contracts.call_deferred()


## The board's contracts not yet told become one letter (a refresh of six is one letter).
func _mail_new_contracts() -> void:
	if not is_inside_tree():
		return
	var mb = GameManager.mailbox()
	var fresh: Array = mb.unmailed_contracts(GameManager.available_missions)
	mb.mark_contracts_mailed(GameManager.available_missions)
	if not fresh.is_empty():
		mb.post(MAIL_LETTERS.contracts_posted(fresh, int(GameManager.current_day)))


## Close the open letter (Esc, from main_tavern._input): true when one was open.
func close_note() -> bool:
	if _note_id < 0:
		return false
	GameManager.mailbox().remove(_note_id, MAILBOX.HOW_READ)
	return true


func _on_posted(l: Dictionary) -> void:
	_add_row(l, true)
	_layout(true)


func _on_removed(l: Dictionary, how: String) -> void:
	var id := int(l.get("id", 0))
	if id == _note_id:
		_drop_note()
	var row: Control = _rows.get(id)
	_rows.erase(id)
	_order.erase(id)
	if row != null and is_instance_valid(row):
		var tw := row.create_tween().set_parallel(true)
		if how == MAILBOX.HOW_FADED:
			tw.tween_property(row, "modulate:a", 0.0, 1.4)
		else:
			tw.tween_property(row, "modulate:a", 0.0, 0.3)
			tw.tween_property(row, "position:x", row.position.x + 60.0, 0.3)
		tw.chain().tween_callback(row.queue_free)
	_layout(true)


func _add_row(l: Dictionary, drop: bool) -> void:
	var id := int(l.get("id", 0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	row.size = Vector2(WIDTH, ROW_H)
	row.position = Vector2(0.0, 0.0)

	var tag := _make_tag(l)
	tag.gui_input.connect(_on_row_input.bind(id))
	row.add_child(tag)

	var hit := Control.new()
	hit.custom_minimum_size = ICON
	hit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = "Click to read. Right-click to set it aside."
	hit.gui_input.connect(_on_row_input.bind(id))
	var art: Control = MAIL_ICON.new()
	art.size = ICON
	art.pivot_offset = ICON * 0.5
	var is_contract := str(l.get("kind", "letter")) == "contract"
	art.setup("scroll" if is_contract else "letter", int(l.get("danger", 1)), str(l.get("tone", "info")))
	hit.add_child(art)
	row.add_child(hit)

	add_child(row)
	_rows[id] = row
	_order.push_front(id)
	if drop:
		art.position.y = DROP_FROM
		art.rotation = -0.28
		tag.modulate.a = 0.0
		var tw := art.create_tween().set_parallel(true)
		tw.tween_property(art, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(art, "rotation", 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(_bob.bind(art))
		var tt := tag.create_tween()
		tt.tween_interval(0.6)
		tt.tween_property(tag, "modulate:a", 1.0, 0.35)
	else:
		_bob(art)


## The float: the map marker's bob (4 px, 1.1 s each way).
func _bob(art: Control) -> void:
	if not is_instance_valid(art):
		return
	var b := art.create_tween().set_loops()
	b.tween_property(art, "position:y", -4.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	b.tween_property(art, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The label beside a letter: a small caption (red for a threat) over its line, on the HUD's glass.
func _make_tag(l: Dictionary) -> PanelContainer:
	var tag := PanelContainer.new()
	var box := PAPER_STYLE.glass_box()
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 5.0
	box.content_margin_bottom = 6.0
	var threat := str(l.get("tone", "")) == "threat"
	if threat:
		box.border_width_left = 3
		box.border_color = Color(0.96, 0.38, 0.32)
	tag.add_theme_stylebox_override("panel", box)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_STOP
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := _label(str(l.get("cap", "")), PAPER_STYLE.TITLE_FONT, 14, Color(0.96, 0.38, 0.32) if threat else PAPER_STYLE.GOLD)
	var what_text := str(l.get("what", ""))
	if str(l.get("sub", "")) != "":
		what_text += "  ·  " + str(l.get("sub", ""))
	var what := _label(what_text, PAPER_STYLE.BODY_FONT, 18, PAPER_STYLE.CHRONICLE)
	what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	what.custom_minimum_size.x = minf(LABEL_MAX, PAPER_STYLE.BODY_FONT.get_string_size(what_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 2.0)
	vb.add_child(cap)
	vb.add_child(what)
	tag.add_child(vb)
	return tag


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _layout(animate: bool) -> void:
	for i in _order.size():
		var row: Control = _rows.get(_order[i])
		if row == null:
			continue
		var y := float(i) * ROW_H
		if animate and row.position.y != y:
			row.create_tween().tween_property(row, "position:y", y, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			row.position.y = y
	if _note != null:
		_place_note()


func _on_row_input(event: InputEvent, id: int) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_toggle_note(id)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		GameManager.mailbox().remove(id, MAILBOX.HOW_ASIDE)


## Open a letter; the open one again reads it (closes it). Opening another reads the one that was open.
func _toggle_note(id: int) -> void:
	var mb = GameManager.mailbox()
	if _note_id == id:
		mb.remove(id, MAILBOX.HOW_READ)
		return
	if _note_id >= 0:
		mb.remove(_note_id, MAILBOX.HOW_READ)
	var l: Dictionary = mb.letter(id)
	if l.is_empty():
		return
	_note = _build_note(l)
	_note_id = id
	add_child(_note)
	_place_note()


func _drop_note() -> void:
	if _note != null and is_instance_valid(_note):
		_note.queue_free()
	_note = null
	_note_id = -1


## Beside the stack, level with its letter, kept above the status bar.
func _place_note() -> void:
	if _note == null:
		return
	var i := _order.find(_note_id)
	var h: float = _note.get_child(0).get_combined_minimum_size().y if _note.get_child_count() > 0 else 400.0
	_note.size = Vector2(NOTE_W, h)
	var screen_h := get_viewport_rect().size.y
	var y := clampf(float(maxi(i, 0)) * ROW_H - 6.0, 0.0, maxf(0.0, screen_h - TOP_MARGIN - 110.0 - h))
	_note.position = Vector2(-NOTE_W - 16.0 + (WIDTH - LABEL_MAX - ICON.x - 40.0), y)


## The opened letter: a sheet of paper (paper_style), its wax seal at the top right.
func _build_note(l: Dictionary) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	var sb := PAPER_STYLE.sheet_box()
	sb.content_margin_left = 30.0
	sb.content_margin_right = 30.0
	sb.content_margin_top = 26.0
	sb.content_margin_bottom = 22.0
	sb.shadow_size = 12
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size.x = NOTE_W
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var text_w := NOTE_W - 60.0

	var kind := _label(str(l.get("kind_line", "")).to_upper(), PAPER_STYLE.TITLE_FONT, 14, PAPER_STYLE.INK_SOFT)
	vb.add_child(kind)
	var title := _label(str(l.get("title", "")), PAPER_STYLE.TITLE_FONT, 30, PAPER_STYLE.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = text_w - 90.0
	vb.add_child(title)
	if str(l.get("from", "")) != "":
		vb.add_child(_label(str(l.get("from", "")), PAPER_STYLE.BODY_FONT, 17, PAPER_STYLE.INK_SOFT))
	if str(l.get("body", "")) != "":
		var body := _label(str(l.get("body", "")), PAPER_STYLE.BODY_FONT, 19, PAPER_STYLE.INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size.x = text_w
		vb.add_child(body)

	var terms: Array = l.get("terms", []) if l.get("terms", []) is Array else []
	var rows: Array = l.get("contracts", []) if l.get("contracts", []) is Array else []
	if not terms.is_empty() or not rows.is_empty():
		vb.add_child(PAPER_STYLE.rule())
	if not terms.is_empty():
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 6)
		for t in terms:
			if not (t is Array) or t.size() < 2:
				continue
			grid.add_child(_label(str(t[0]), PAPER_STYLE.TITLE_FONT, 15, PAPER_STYLE.INK_SOFT))
			var dd := _label(str(t[1]), PAPER_STYLE.BODY_FONT, 18, PAPER_STYLE.INK)
			if str(t[0]) == "Danger":
				dd.add_theme_color_override("font_color", MAIL_ICON.danger_ink(int(l.get("danger", 1))))
			dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dd.custom_minimum_size.x = text_w - 150.0
			grid.add_child(dd)
		vb.add_child(grid)
	for c in rows:
		if not (c is Dictionary):
			continue
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var icon: Control = MAIL_ICON.new()
		icon.custom_minimum_size = Vector2(52, 26)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.setup("scroll", int(c.get("danger", 1)))
		line.add_child(icon)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.add_child(_label(str(c.get("name", "")), PAPER_STYLE.TITLE_FONT, 18, PAPER_STYLE.INK))
		col.add_child(_label("%s · %s · %s" % [MAIL_LETTERS.danger_text(int(c.get("danger", 1))), str(c.get("pay", "")), str(c.get("days", ""))],
			PAPER_STYLE.BODY_FONT, 15, PAPER_STYLE.INK_SOFT))
		line.add_child(col)
		vb.add_child(line)
	vb.add_child(PAPER_STYLE.rule())

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	var id := int(l.get("id", 0))
	if str(l.get("action", "")) == "map":
		var go := Button.new()
		go.text = "Show on the map"
		PAPER_STYLE.style_button(go, true)
		go.pressed.connect(_show_on_map.bind(id))
		btns.add_child(go)
	var close := Button.new()
	close.text = "Close"
	PAPER_STYLE.style_button(close)
	close.pressed.connect(func(): GameManager.mailbox().remove(id, MAILBOX.HOW_READ))
	btns.add_child(close)
	vb.add_child(btns)
	panel.add_child(vb)
	root.add_child(panel)

	var seal: Control = MAIL_ICON.new()
	var is_contract := str(l.get("kind", "")) == "contract"
	var crown := str(l.get("kind_line", "")).contains("crown")
	seal.setup("seal", int(l.get("danger", 1)), "danger" if is_contract else str(l.get("tone", "info")), "crown" if crown else "hourglass")
	seal.size = Vector2(78, 110)
	seal.position = Vector2(NOTE_W - 108.0, -22.0)
	root.add_child(seal)
	return root


## "Show on the map": the letter is read and the World Map opens (the hall's zone_interactions, as its E does).
func _show_on_map(id: int) -> void:
	GameManager.mailbox().remove(id, MAILBOX.HOW_READ)
	var zi = get_tree().get_first_node_in_group("zone_interactions")
	if zi and zi.has_method("open_mission_board"):
		zi.open_mission_board()
