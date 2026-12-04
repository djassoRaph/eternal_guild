extends PopupPanel
# tavern_management.gd: the bar's menu (E at the Bar). Beer by the pint and the staff (Story 16.2's staff_panel.gd).
# 2026-12-04 (Raphael: "they're still in the old style they need a better ux ui"): a paper sheet like the pause menu's
# (paper_style.gd): what you have at the top, the four beer offers side by side with their price and why one is off,
# the staff rows, a Done button. A purchase or a staff action rebuilds the sheet in place (it used to close and reopen).
# Player-facing text is DRAFT.

const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const STAFF_PANEL_SCRIPT := "res://scripts/ui/staff_panel.gd"
const TITLE_TEXT := "The Bar"
const SHEET_WIDTH := 520
const GUEST_PAYS := 6     # what a guest pays for a pint (the note under the offers)
## The offers: [pints, gold]. Gold 0: game_config beer_pint_price (Story 13.4 review P2: the soft-lock rule reads it too).
const OFFERS := [[1, 0], [5, 5], [10, 9], [20, 17]]

@onready var main_container = $MainContainer

func _ready():
	add_to_group("blocks_player")
	PAPER_STYLE.style_popup(self)
	print("Tavern Management Popup ready")

func open_tavern_management():
	populate_popup_content()
	size = Vector2i(get_contents_minimum_size())   # the sheet fits its content (a hidden popup keeps its old size)
	popup_centered()

## Rebuild the sheet from GameManager's numbers, in place.
func populate_popup_content():
	for child in main_container.get_children():
		main_container.remove_child(child)
		child.queue_free()
	main_container.add_theme_constant_override("separation", 10)
	main_container.custom_minimum_size = Vector2(SHEET_WIDTH, 0)
	create_beer_ui()
	if visible:
		reset_size.call_deferred()   # a row came or went: the sheet fits its content again

func create_beer_ui():
	var title: Label = PAPER_STYLE.title_label(TITLE_TEXT, PAPER_STYLE.POPUP_TITLE_SIZE, PAPER_STYLE.INK)
	title.name = "Title"
	main_container.add_child(title)
	create_status_display()
	main_container.add_child(PAPER_STYLE.rule())
	create_purchase_buttons()
	# Story 16.2: the staff (the placeholder hire UX: hire, dismiss, pay a striker's back wage)
	create_staff_section()
	main_container.add_child(PAPER_STYLE.rule())
	var done := Button.new()
	done.name = "Close"
	done.text = "Done"
	PAPER_STYLE.style_button(done)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.custom_minimum_size = Vector2(160, 0)
	done.pressed.connect(hide)
	main_container.add_child(done)

func create_staff_section():
	var section = load(STAFF_PANEL_SCRIPT).new()
	section.name = "StaffSection"
	main_container.add_child(section)
	section.refresh()
	section.acted.connect(_on_staff_acted)

## A staff action ran (Story 16.2): the gold line and the rows change, so the sheet is rebuilt. A refusal stays shown in
## its row instead.
func _on_staff_acted(_role: String, _action: String, why: String) -> void:
	if why != "":
		return
	populate_popup_content.call_deferred()

## What you have: the gold and the beer, one line under the title.
func create_status_display():
	var status: Label = PAPER_STYLE.body_label(status_text(GameManager.get_gold(), GameManager.get_beer()), 20)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_container.add_child(status)

static func status_text(gold: int, pints: int) -> String:
	return "%d gold  ·  %s in the cellar" % [gold, pints_text(pints)]

static func pints_text(pints: int) -> String:
	return "1 pint" if pints == 1 else "%d pints" % pints

## The offers as views: [{pints, cost, text, enabled}], from OFFERS, a pint's price and the gold. Pure.
static func beer_offers(pint_price: int, gold: int) -> Array:
	var out: Array = []
	for o in OFFERS:
		var cost: int = int(o[1]) if int(o[1]) > 0 else maxi(1, pint_price) * int(o[0])
		out.append({"pints": int(o[0]), "cost": cost, "text": "%s\n%d gold" % [pints_text(int(o[0])), cost], "enabled": gold >= cost})
	return out

## The line under the offers: what a guest pays, or (in red) that the gold doesn't reach the cheapest one.
static func offers_note(offers: Array) -> Dictionary:
	if not offers.is_empty() and not offers.any(func(o): return o.enabled):
		return {"text": "Not enough gold: the cheapest is %d gold." % int(offers[0].cost), "short": true}
	return {"text": "A guest pays %d gold a pint. Ten or more come cheaper." % GUEST_PAYS, "short": false}

func create_purchase_buttons():
	main_container.add_child(PAPER_STYLE.caption_label("Buy beer"))
	var row := HBoxContainer.new()
	row.name = "BeerOffers"
	row.add_theme_constant_override("separation", 10)
	main_container.add_child(row)
	var offers := beer_offers(int(DataManager.get_config("beer_pint_price", 1)), GameManager.get_gold())
	for o in offers:
		var b := Button.new()
		b.name = "Buy%d" % o.pints
		b.text = o.text
		b.disabled = not o.enabled
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PAPER_STYLE.style_offer(b)
		b.pressed.connect(buy_beer_pints.bind(o.pints, o.cost))
		row.add_child(b)
	var note := offers_note(offers)
	var note_label: Label = PAPER_STYLE.body_label(note.text, PAPER_STYLE.NOTE_SIZE, PAPER_STYLE.WAX if note.short else PAPER_STYLE.INK_SOFT)
	note_label.name = "BeerNote"
	main_container.add_child(note_label)

func buy_beer_pints(pints: int, cost: int):
	"""Purchase beer using GameManager - PINT-BASED SYSTEM"""
	if GameManager.spend_gold(cost):
		GameManager.add_beer(pints)
		send_log_message("Bought %s of beer for %d gold." % [pints_text(pints), cost])
		populate_popup_content()
	else:
		send_log_message("Not enough gold: %s cost %d gold." % [pints_text(pints), cost])
		populate_popup_content()

func send_log_message(message: String):
	"""Send message to GameManager logging system"""
	GameManager.log_message(message)
