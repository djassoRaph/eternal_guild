# tutorial_callouts.gd — the tutorial's callouts (Story 5.5; Story 5.3 shares it): small paper notes, each with a pointer
# to what it names, on a CanvasLayer that a host (the World Map, the morning briefing) carries as its child, so the notes
# go when the host goes.
#
# attach(host, layer) adds the layer as the host's child. point(anchor, text, seconds, side) points at a Control (its
# drawn rect read every frame, so the note follows it while it moves or scales) and returns the note's key;
# point_rect(key, rect, text, seconds, side) at a rect the caller gives (calling it again with the same key moves it or
# changes its words). seconds 0 = until removed. remove(key), clear(); has_note(key), keys(). Where a note goes:
# place_note (pure): beside the rect, on `side` when it fits, else its opposite, else the other sides ("auto": right,
# left, below, above), never over the rect, kept inside the viewport.
# Every Control ignores the mouse and the script takes no input: the host's clicks and keys are its own. paper_style.gd's
# look (DRAFT). No class_name: loaded by path.
extends CanvasLayer

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const SIDES := ["right", "left", "below", "above"]
const OPPOSITE := {"right": "left", "left": "right", "below": "above", "above": "below"}
const NOTE_WIDTH := 280.0   # the note's text width (px); its height follows its words
const GAP := 16.0           # between the rect and the note: the pointer spans it
const MARGIN := 8.0         # from the viewport's edge
const FONT_SIZE := 18
const POINTER_HALF := 9.0   # half the pointer's base (px)

## key -> {anchor: Control or null, rect: Rect2, note: PanelContainer, label: Label, side: String, left: float (s; 0 = no
## time limit), placed: Dictionary (place_note's last answer)}
var _items: Dictionary = {}
var _pointers: Control = null


## Adds the layer (at `layer`) as `host`'s child; returns it.
func attach(host: Node, layer_index: int) -> Node:
	layer = layer_index
	host.add_child(self)
	return self


## A note pointing at `anchor` (a Control: its drawn rect, every frame); its key. Pointing at the same Control again
## changes its words.
func point(anchor: Control, text: String, seconds: float = 0.0, side: String = "auto") -> String:
	var key := "c%d" % anchor.get_instance_id()
	_set_item(key, anchor, _drawn(anchor), text, seconds, side)
	return key


## A note pointing at `rect` (in the viewport's coordinates) under `key`; again with the same key: moved, its words changed
## (its time left as it was).
func point_rect(key: String, rect: Rect2, text: String, seconds: float = 0.0, side: String = "auto") -> void:
	_set_item(key, null, rect, text, seconds, side)


func remove(key: String) -> void:
	var it = _items.get(key)
	if it is Dictionary:
		var n = it.get("note")
		if n != null and is_instance_valid(n):
			n.queue_free()
	_items.erase(key)
	if _pointers != null:
		_pointers.queue_redraw()


func clear() -> void:
	for key in _items.keys():
		remove(str(key))


func has_note(key: String) -> bool:
	return _items.has(key)


func keys() -> Array:
	return _items.keys()


## The note's rect beside `anchor` (a size `note` note in a `view`-sized viewport): {rect: Rect2, side: String}. On `side`
## when it fits (else its opposite, else the other sides); "auto": right, left, below, above. Sliding along its side keeps
## it in the view; with no side that fits, the first, pushed into the view.
static func place_note(anchor: Rect2, note: Vector2, view: Vector2, side: String = "auto") -> Dictionary:
	var order: Array = SIDES.duplicate()
	if SIDES.has(side):
		order = [side, OPPOSITE[side]]
		for s in SIDES:
			if not order.has(s):
				order.append(s)
	for s in order:
		var r := _beside(anchor, note, view, s)
		if _fits(r, view) and not r.intersects(anchor):
			return {"rect": r, "side": s}
	var first := _beside(anchor, note, view, order[0])
	first.position = Vector2(_clampf(first.position.x, MARGIN, view.x - note.x - MARGIN), _clampf(first.position.y, MARGIN, view.y - note.y - MARGIN))
	return {"rect": first, "side": order[0]}


static func _beside(anchor: Rect2, note: Vector2, view: Vector2, s: String) -> Rect2:
	var c := anchor.get_center()
	var pos := Vector2.ZERO
	match s:
		"right":
			pos = Vector2(anchor.end.x + GAP, _clampf(c.y - note.y * 0.5, MARGIN, view.y - note.y - MARGIN))
		"left":
			pos = Vector2(anchor.position.x - GAP - note.x, _clampf(c.y - note.y * 0.5, MARGIN, view.y - note.y - MARGIN))
		"below":
			pos = Vector2(_clampf(c.x - note.x * 0.5, MARGIN, view.x - note.x - MARGIN), anchor.end.y + GAP)
		_:
			pos = Vector2(_clampf(c.x - note.x * 0.5, MARGIN, view.x - note.x - MARGIN), anchor.position.y - GAP - note.y)
	return Rect2(pos, note)


static func _fits(r: Rect2, view: Vector2) -> bool:
	return r.position.x >= MARGIN - 0.01 and r.position.y >= MARGIN - 0.01 and r.end.x <= view.x - MARGIN + 0.01 and r.end.y <= view.y - MARGIN + 0.01


## clampf that keeps `lo` when the range is empty (a note wider than the view starts at the margin).
static func _clampf(v: float, lo: float, hi: float) -> float:
	return lo if hi < lo else clampf(v, lo, hi)


static func _drawn(c: Control) -> Rect2:
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)


func _set_item(key: String, anchor: Control, rect: Rect2, text: String, seconds: float, side: String) -> void:
	var it = _items.get(key)
	if not (it is Dictionary):
		it = {"anchor": anchor, "rect": rect, "note": null, "label": null, "side": side, "left": maxf(seconds, 0.0), "placed": {}}
		_items[key] = it
		_build_note(it)
	it.anchor = anchor
	it.rect = rect
	it.side = side
	if (it.label as Label).text != text:
		(it.label as Label).text = text
		(it.note as Control).reset_size()
	_place(it)


func _build_note(it: Dictionary) -> void:
	if _pointers == null:
		_pointers = Control.new()
		_pointers.name = "Pointers"
		_pointers.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pointers.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pointers.draw.connect(_draw_pointers)
		add_child(_pointers)
	var note := PanelContainer.new()
	note.name = "Note"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := PAPER_STYLE.sheet_box()
	box.shadow_size = 8
	box.shadow_offset = Vector2(0.0, 3.0)
	box.set_border_width_all(2)
	box.set_content_margin_all(10.0)
	note.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.name = "Text"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = NOTE_WIDTH
	label.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", PAPER_STYLE.INK)
	note.add_child(label)
	add_child(note)
	it.note = note
	it.label = label


func _process(delta: float) -> void:
	for key in _items.keys():
		var it: Dictionary = _items[key]
		var a = it.get("anchor")
		if a != null:
			if not is_instance_valid(a) or not (a as Control).is_inside_tree():
				remove(str(key))
				continue
			it.rect = _drawn(a)
		if float(it.left) > 0.0:
			it.left = float(it.left) - delta
			if float(it.left) <= 0.0:
				remove(str(key))
				continue
		_place(it)


func _place(it: Dictionary) -> void:
	var note := it.note as Control
	if note == null or not is_instance_valid(note):
		return
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var size := note.get_combined_minimum_size()
	it.placed = place_note(it.rect as Rect2, size, view, str(it.side))
	note.position = (it.placed.rect as Rect2).position
	note.size = size
	if _pointers != null:
		_pointers.queue_redraw()


## Each note's pointer: a small wedge from the note's edge across the gap to the rect it names.
func _draw_pointers() -> void:
	for it in _items.values():
		var p: Dictionary = it.get("placed", {})
		if not (p.get("rect") is Rect2):
			continue
		var n: Rect2 = p.rect
		var a: Rect2 = it.rect
		var tip := Vector2.ZERO
		var base := Vector2.ZERO
		var along := Vector2.ZERO
		match str(p.get("side", "")):
			"right":
				base = Vector2(n.position.x + 1.0, clampf(a.get_center().y, n.position.y + 12.0, n.end.y - 12.0))
				tip = Vector2(a.end.x + 2.0, clampf(base.y, a.position.y, a.end.y))
				along = Vector2(0.0, 1.0)
			"left":
				base = Vector2(n.end.x - 1.0, clampf(a.get_center().y, n.position.y + 12.0, n.end.y - 12.0))
				tip = Vector2(a.position.x - 2.0, clampf(base.y, a.position.y, a.end.y))
				along = Vector2(0.0, 1.0)
			"below":
				base = Vector2(clampf(a.get_center().x, n.position.x + 12.0, n.end.x - 12.0), n.position.y + 1.0)
				tip = Vector2(clampf(base.x, a.position.x, a.end.x), a.end.y + 2.0)
				along = Vector2(1.0, 0.0)
			_:
				base = Vector2(clampf(a.get_center().x, n.position.x + 12.0, n.end.x - 12.0), n.end.y - 1.0)
				tip = Vector2(clampf(base.x, a.position.x, a.end.x), a.position.y - 2.0)
				along = Vector2(1.0, 0.0)
		var wedge := PackedVector2Array([base - along * POINTER_HALF, tip, base + along * POINTER_HALF])
		_pointers.draw_colored_polygon(wedge, PAPER_STYLE.EDGE)
