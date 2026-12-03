# fallen_chapter.gd — the Codex's Fallen Heroes chapter (Story 18.1; rebuilt by Story 19.4).
#
# The left page: how many fell, the run filter (all runs, each run someone fell in, the records from before runs were
# written: fallen_records.gd's run_options) and a row per hero, newest death first: the card's art, name and class, the run
# and the day. The right page: the record of the one selected (fallen_records.gd's fallen_view): their Tarot card, name,
# class and card, what the record holds, the line written at their death exactly as it was stored, and a button per
# artefact they found (it opens that page). This page is the one the wall (19.3) and the graves (19.2) open.
#
# The chapter opens on the newest record, or on `focus` (a hero's id, or {id, name, hire_day}: 18.3's "See The Fallen", the
# wall, a grave), always with all runs shown. A click on a row or the book's arrows turn to another record; every record
# shown is a read (the book's note_read). Read only.
# Loaded by path; no class name, no autoload names (the book passes the codex and the deck).
extends RefCounted

const UI := preload("res://scripts/menus/codex/codex_ui.gd")
const FALLEN := preload("res://scripts/legacy/fallen_records.gd")
const CARD_SCENE := "res://scenes/ui/TarotCard.tscn"
const CARD_WIDTH := 190.0
const THUMB := Vector2(40, 48)

var rows: Array = []         # [{entry, node}] in display order (tests read it)
var focused: Control = null  # the selected (highlighted) row, if any
var selected := -1
var _ctx: Dictionary = {}
var _scroll: ScrollContainer
var _list: VBoxContainer
var _right: VBoxContainer
var _count: Label
var _filter: OptionButton
var _options: Array = []


# The rules moved to fallen_records.gd (Story 19.4); these forwards keep the callers that knew them here.
static func fallen_entries(codex: Dictionary) -> Array:
	return FALLEN.fallen_entries(codex)


static func card_of(deck: Array, card_id) -> Dictionary:
	return FALLEN.card_of(deck, card_id)


static func is_focus(entry: Dictionary, focus) -> bool:
	return FALLEN.is_focus(entry, focus)


func build(left: VBoxContainer, right: VBoxContainer, ctx: Dictionary) -> void:
	_ctx = ctx
	_right = right
	var cfg: Dictionary = ctx.cfg
	var entries := FALLEN.fallen_entries(_codex())
	_count = UI.label(cfg, UI.text(cfg, "fallen_count", {"n": entries.size()}), "body", true)
	_count.name = "Count"
	left.add_child(_count)
	if entries.is_empty():
		var empty := UI.label(cfg, UI.text(cfg, "fallen_empty"), "body", true, true)
		empty.name = "Empty"
		left.add_child(empty)
		var epi := UI.label(cfg, UI.text(cfg, "fallen_epigraph"), "body", true, true)
		epi.name = "Epigraph"
		right.add_child(epi)
		return
	left.add_child(_build_filter(cfg))
	_scroll = UI.scroll("FallenScroll")
	left.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "FallenList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	_fill(entries)
	var want := 0
	if ctx.get("focus") != null:
		for i in entries.size():
			if FALLEN.is_focus(entries[i], ctx.focus):
				want = i
				break
	select(want)


## Select hero `i`: their row highlighted (the others not) and scrolled into view, their record on the right page, read.
func select(i: int) -> void:
	if i < 0 or i >= rows.size():
		return
	var cfg: Dictionary = _ctx.cfg
	selected = i
	for k in rows.size():
		var box := UI.box(UI.color(cfg, "highlight"), UI.color(cfg, "accent"), 2) if k == i else UI.box(Color(0, 0, 0, 0))
		(rows[k].node as PanelContainer).add_theme_stylebox_override("panel", box)
	focused = rows[i].node
	_see.call_deferred(focused)
	_show_page(rows[i].entry)
	var book = _book()
	if book != null and book.has_method("note_read"):
		var hid = rows[i].entry.get("id", i)
		book.note_read("fallen", UI.num(hid) if (hid is int or hid is float) else str(hid))


## Scroll to a row once it is laid out (a filter picked meanwhile may have replaced it).
func _see(row) -> void:
	if is_instance_valid(row) and is_instance_valid(_scroll) and row.is_inside_tree() and _scroll.is_ancestor_of(row):
		_scroll.ensure_control_visible(row)


## Turn to the next (1) or previous (-1) hero (the book's arrow keys), wrapping; from nothing selected, the first.
func turn(dir: int) -> void:
	if rows.is_empty():
		return
	select(0 if selected < 0 else posmod(selected + dir, rows.size()))


## The book's Esc: the filter's list, when it is open, closes first (true).
func dismiss() -> bool:
	if _filter == null or not is_instance_valid(_filter) or not _filter.get_popup().visible:
		return false
	_filter.get_popup().hide()
	return true


func _codex() -> Dictionary:
	return _ctx.codex if _ctx.codex is Dictionary else {}


func _deck() -> Array:
	return _ctx.deck if _ctx.deck is Array else []


func _book():
	var book = _ctx.get("book")
	return book if book != null and is_instance_valid(book) else null


func _build_filter(cfg: Dictionary) -> OptionButton:
	_options = FALLEN.run_options(_codex(), cfg.text if cfg.get("text") is Dictionary else {})
	_filter = OptionButton.new()
	_filter.name = "RunFilter"
	_filter.focus_mode = Control.FOCUS_NONE
	_filter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_filter.custom_minimum_size = Vector2(300, 0)
	_filter.clip_text = true
	var edge := UI.color(cfg, "page_edge")
	for s in [["normal", "muted_ink", 1], ["hover", "accent", 1], ["pressed", "accent", 2], ["hover_pressed", "accent", 2]]:
		_filter.add_theme_stylebox_override(s[0], UI.box(Color(edge.r, edge.g, edge.b, 0.55), UI.color(cfg, s[1]), s[2]))
	_filter.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_filter.add_theme_color_override(c, UI.color(cfg, "ink"))
	_filter.add_theme_font_size_override("font_size", UI.font_size(cfg, "body"))
	for o in _options:
		_filter.add_item(o.label)
	_filter.select(0)
	var pop := _filter.get_popup()
	pop.add_theme_stylebox_override("panel", UI.box(UI.color(cfg, "page"), UI.color(cfg, "muted_ink"), 1))
	pop.add_theme_stylebox_override("hover", UI.box(UI.color(cfg, "highlight")))
	for c in ["font_color", "font_hover_color"]:
		pop.add_theme_color_override(c, UI.color(cfg, "ink"))
	pop.add_theme_font_size_override("font_size", UI.font_size(cfg, "body"))
	_filter.item_selected.connect(_on_filter)
	return _filter


## Another run picked: its records alone, the newest shown.
func _on_filter(i: int) -> void:
	if i < 0 or i >= _options.size():
		return
	_fill(FALLEN.entries_of_run(_codex(), _options[i].key))
	select(0)


func _fill(entries: Array) -> void:
	var cfg: Dictionary = _ctx.cfg
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	rows = []
	selected = -1
	focused = null
	_count.text = UI.text(cfg, "fallen_count", {"n": entries.size()})
	for i in entries.size():
		var row := _row(entries[i], cfg)
		row.gui_input.connect(_on_row_input.bind(i))
		_list.add_child(row)
		rows.append({"entry": entries[i], "node": row})


func _on_row_input(event: InputEvent, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select(i)


func _row(e: Dictionary, cfg: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0)))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var art := _art(e)
	var thumb := TextureRect.new()
	thumb.name = "Thumb"
	thumb.custom_minimum_size = THUMB
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.texture = art.texture
	thumb.self_modulate = art.tint
	row.add_child(thumb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.label(cfg, UI.text(cfg, "fallen_row", {"name": str(e.get("name", "")), "class": str(e.get("class", ""))}), "body")
	top.name = "Name"
	info.add_child(top)
	var day = e.get("death_day", e.get("day_fallen"))
	var run := FALLEN.run_of(e)
	var sub := ""
	if day is int or day is float:
		sub = UI.text(cfg, "fallen_row_run", {"run": run, "day": int(day)}) if run > 0 else UI.text(cfg, "fallen_row_day", {"day": int(day)})
	var detail := UI.label(cfg, sub, "small", true)
	detail.name = "Detail"
	info.add_child(detail)
	row.add_child(info)
	return panel


## The hero's card's art: its painting, else their class's silhouette (D-1).
func _art(e: Dictionary) -> Dictionary:
	return PortraitSocket.resolve_card_art({"class": str(e.get("class", "")), "portrait": str(FALLEN.card_of(_deck(), e.get("tarot_card", "")).get("portrait", ""))})


## The right page: one hero's record, in a scroll area (a long line and many artefacts never leave the page).
func _show_page(e: Dictionary) -> void:
	for c in _right.get_children():
		_right.remove_child(c)
		c.queue_free()
	var cfg: Dictionary = _ctx.cfg
	var view := FALLEN.fallen_view(e, _codex(), _deck(), FALLEN.templates(), cfg.text if cfg.get("text") is Dictionary else {})
	var sc := UI.scroll("RecordScroll")
	_right.add_child(sc)
	var page := VBoxContainer.new()
	page.name = "Record"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 14)
	sc.add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	page.add_child(head)
	var card: Control = (load(CARD_SCENE) as PackedScene).instantiate()
	card.name = "Card"
	card.custom_minimum_size = Vector2(CARD_WIDTH, PortraitSocket.card_height(CARD_WIDTH))
	head.add_child(card)
	var deck_card := FALLEN.card_of(_deck(), e.get("tarot_card", ""))
	card.set_card(deck_card, _art(e))
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.add_theme_constant_override("separation", 6)
	head.add_child(facts)
	var who := UI.label(cfg, view.name, "title", false, true)
	who.name = "PageName"
	facts.add_child(who)
	var cls := UI.label(cfg, view.class_line, "body", true, true)
	cls.name = "PageClass"
	facts.add_child(cls)
	for i in view.lines.size():
		var l := UI.label(cfg, view.lines[i], "body", false, true)
		l.name = "PageFact%d" % i
		facts.add_child(l)
	if view.context_line != "":
		var line := UI.label(cfg, view.context_line, "heading", true, true)
		line.name = "PageLine"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		page.add_child(line)
	var book = _book()
	for a in view.artefacts:
		var b := UI.book_button(cfg, UI.text(cfg, "fallen_found", {"artefact": a.name}))
		b.name = "Found%d" % a.index
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if book != null and book.has_method("show_chapter"):
			b.pressed.connect(book.show_chapter.bind("artefacts", a.index))
		page.add_child(b)
