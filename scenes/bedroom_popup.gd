# bedroom_popup.gd: the bedroom's sheet (the editor-built tree in MainTavern.tscn, dressed on paper in _dress)
# Attach to: GameUI/PopupManager/BedroomPopup (PopupPanel)
extends PopupPanel

# === UI ELEMENT REFERENCES ===
# Day Summary Section
@onready var summary_title = $MarginContainer/MainVBox/DaySummaryContainer/TitleLabel
@onready var gold_label = $MarginContainer/MainVBox/DaySummaryContainer/GoldLabel
@onready var beer_label = $MarginContainer/MainVBox/DaySummaryContainer/BeerLabel
@onready var adventurers_label = $MarginContainer/MainVBox/DaySummaryContainer/AdventurersLabel

# Firewood Section
@onready var stock_label = $MarginContainer/MainVBox/FirewoodContainer/StockLabel
@onready var buy_3_button = $MarginContainer/MainVBox/FirewoodContainer/ButtonsContainer/Buy3Button
@onready var buy_5_button = $MarginContainer/MainVBox/FirewoodContainer/ButtonsContainer/Buy5Button
@onready var buy_10_button = $MarginContainer/MainVBox/FirewoodContainer/ButtonsContainer/Buy10Button

# Sleep Button
@onready var sleep_button = $MarginContainer/MainVBox/SleepButton

# Story 3.7 (K-16): the night through the day clock. Sleep from the evening hour (day_clock.sleep_from_hour); the 2:00
# nod-off runs this same sequence with reason "nod_off" (never refused). The clock (GameManager's DayClock) sends the
# phases: end_day() at the night's start (late_night if not yet), begin_day() on the new morning (morning).
const NOD_OFF := "nod_off"
const DayClockRules := preload("res://scripts/game/day_clock_rules.gd")
var _sleep_text := ""     # the scene's own Sleep text, restored when sleep is allowed

# 2026-12-04 (Raphael: the sleep menu is "still in the old style", "needs a better ux ui"): a paper sheet like the pause
# menu's (paper_style.gd), dressed here in code so the scene's tree, names and paths stay as they are. The title is
# the room, the day and the hour; what you have is one line; the firewood offers sit side by side with their price and
# the reason one is off; Sleep is the red wax button. Player-facing text is DRAFT.
const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const TITLE_TEXT := "Your Quarters"
const SLEEP_TEXT := "Sleep until morning"
const SHEET_WIDTH := 500
## The firewood offers: [bundles, gold], in the order of the scene's Buy3Button, Buy5Button, Buy10Button.
const FIREWOOD_OFFERS := [[3, 15], [5, 25], [10, 45]]
var _day_label: Label
var _firewood_note: Label

func _ready():
	add_to_group("blocks_player")
	add_to_group("bedroom")   # Story 3.7: the day clock's nod-off finds the night's path here
	print("Bedroom Popup ready (Editor UI version)")
	_sleep_text = SLEEP_TEXT

	# Connect button signals
	var buttons := [buy_3_button, buy_5_button, buy_10_button]
	for i in buttons.size():
		buttons[i].pressed.connect(purchase_firewood.bind(FIREWOOD_OFFERS[i][0], FIREWOOD_OFFERS[i][1]))
	sleep_button.pressed.connect(start_sleep_sequence)
	_dress()

## The scene's tree on paper: fonts and inks, the scene's emoji headings replaced or hidden, the three firewood buttons
## moved into one row, the notes added. Every node the script and the tests name keeps its name.
func _dress() -> void:
	PAPER_STYLE.style_popup(self)
	var vbox: Control = $MarginContainer/MainVBox
	vbox.custom_minimum_size = Vector2(SHEET_WIDTH, 0)
	vbox.add_theme_constant_override("separation", 10)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		$MarginContainer.add_theme_constant_override(side, 0)   # the sheet's own margins (style_popup)
	var summary: Control = $MarginContainer/MainVBox/DaySummaryContainer
	summary.add_theme_constant_override("separation", 4)
	PAPER_STYLE.style_title(summary_title)
	summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n in ["SummaryTitle", "HSeparator"]:        # the scene's second heading and its line: the day is under the title
		var old = summary.get_node_or_null(n)
		if old != null:
			old.hide()
	_day_label = PAPER_STYLE.title_label("", PAPER_STYLE.CAPTION_SIZE, PAPER_STYLE.INK_SOFT)
	_day_label.name = "DayLabel"
	summary.add_child(_day_label)
	summary.move_child(_day_label, summary_title.get_index() + 1)
	# what you have: one line (GoldLabel); the other two labels fold into it
	PAPER_STYLE.style_body(gold_label, 20)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	beer_label.hide()
	adventurers_label.hide()
	for n in ["HSeparator2", "HSeparator3"]:
		var sep = vbox.get_node_or_null(n)
		if sep is HSeparator:
			sep.add_theme_stylebox_override("separator", PAPER_STYLE.rule().get_theme_stylebox("separator"))
	var firewood: Control = $MarginContainer/MainVBox/FirewoodContainer
	var heading = firewood.get_node_or_null("FirewoodTitle")
	if heading is Label:
		heading.text = "Firewood"
		PAPER_STYLE.style_title(heading, PAPER_STYLE.CAPTION_SIZE, PAPER_STYLE.INK_SOFT)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	PAPER_STYLE.style_body(stock_label)
	stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var info = firewood.get_node_or_null("InfoLabel")
	if info != null:
		info.hide()
	var row := HBoxContainer.new()
	row.name = "FirewoodOffers"
	row.add_theme_constant_override("separation", 10)
	firewood.add_child(row)
	for b in [buy_3_button, buy_5_button, buy_10_button]:
		b.get_parent().remove_child(b)
		row.add_child(b)
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PAPER_STYLE.style_offer(b)
	_firewood_note = PAPER_STYLE.body_label("", PAPER_STYLE.NOTE_SIZE, PAPER_STYLE.INK_SOFT)
	_firewood_note.name = "FirewoodNote"
	firewood.add_child(_firewood_note)
	PAPER_STYLE.style_button(sleep_button, true)
	sleep_button.custom_minimum_size = Vector2(0, 46)
	var back := Button.new()
	back.name = "Close"
	back.text = "Not yet"
	PAPER_STYLE.style_offer(back)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size = Vector2(150, 0)
	back.pressed.connect(hide)
	vbox.add_child(back)

func open_bedroom():
	"""Open the bedroom/quarters interface with updated info"""
	update_all_displays()
	size = Vector2i(get_contents_minimum_size())   # as tall as its content (the scene's 450 x 600 left a blank foot)
	popup_centered()
	GameManager.log_message("Reviewing the day before resting...")
	# Story 3.7: no phase here (the day clock sends evening at 19:00); the open popup holds the clock (blocks_player)

func update_all_displays():
	"""Update all UI elements with current GameManager data"""
	summary_title.text = TITLE_TEXT
	if _day_label != null:
		_day_label.text = "Day %d  ·  %s" % [GameManager.get_day(), DayClockRules.format_time(GameManager.day_clock_minutes)]
	gold_label.text = summary_text(GameManager.get_gold(), GameManager.get_beer(), GameManager.get_adventurer_count())
	beer_label.text = "Beer: " + str(GameManager.get_beer()) + " pints"
	adventurers_label.text = "Adventurers: " + str(GameManager.get_adventurer_count())
	stock_label.text = stock_text(GameManager.get_firewood_stock(), GameManager.get_max_firewood_storage())
	update_button_availability()

static func summary_text(gold: int, pints: int, adventurers: int) -> String:
	return "%d gold  ·  %s of beer  ·  %s" % [gold, "1 pint" if pints == 1 else "%d pints" % pints,
		"1 adventurer" if adventurers == 1 else "%d adventurers" % adventurers]

static func stock_text(stock: int, room: int) -> String:
	return "%d of %d bundles in the store. A bundle feeds the fire by a quarter." % [stock, room]

## The firewood offers as views: [{bundles, cost, text, enabled, reason}], from the gold and the room left in the store.
## A full store comes before a short purse. Pure.
static func firewood_offers(gold: int, stock: int, room: int) -> Array:
	var out: Array = []
	for o in FIREWOOD_OFFERS:
		var bundles := int(o[0])
		var cost := int(o[1])
		var reason := ""
		if stock + bundles > room:
			reason = "The store is full." if stock >= room else "The store has room for %d more." % (room - stock)
		elif gold < cost:
			reason = "Not enough gold."
		out.append({"bundles": bundles, "cost": cost, "text": "%d bundles\n%d gold" % [bundles, cost], "enabled": reason == "", "reason": reason})
	return out

## The line under the offers: why they are off (all of them: in red), else why some are, else nothing.
static func firewood_note(offers: Array) -> Dictionary:
	var reasons: Array = []
	for o in offers:
		if o.reason != "" and not reasons.has(o.reason):
			reasons.append(o.reason)
	return {"text": " ".join(reasons), "all_off": not offers.is_empty() and offers.all(func(o): return not o.enabled)}

func update_button_availability():
	"""Enable/disable purchase buttons based on gold and storage"""
	var offers := firewood_offers(GameManager.get_gold(), GameManager.get_firewood_stock(), GameManager.get_max_firewood_storage())
	var buttons := [buy_3_button, buy_5_button, buy_10_button]
	for i in buttons.size():
		buttons[i].text = offers[i].text
		buttons[i].disabled = not offers[i].enabled
	if _firewood_note != null:
		var note := firewood_note(offers)
		_firewood_note.text = note.text
		_firewood_note.visible = note.text != ""
		_firewood_note.add_theme_color_override("font_color", PAPER_STYLE.WAX if note.all_off else PAPER_STYLE.INK_SOFT)

	# Story 3.7 (K-16): Sleep from the evening hour; earlier the button says why (the firewood buttons above stay)
	var block := sleep_block()
	sleep_button.disabled = block != ""
	sleep_button.text = block if block != "" else _sleep_text

## "" when the guildmaster may go to bed now, else the line the Sleep button shows: the day clock's hour first (Story
## 3.7), then the tutorial's serve gate (Story 5.2: the hall's director in group "tutorial"; none, no block).
func sleep_block() -> String:
	var line := _clock_block()
	if line != "":
		return line
	return _tutorial_block()

func _clock_block() -> String:
	return GameManager.day_clock_sleep_block() if GameManager.has_method("day_clock_sleep_block") else ""

## Story 5.2 (SV-3): the hall's tutorial director's day_end_block ("" = none; it never blocks the nod-off, which doesn't ask).
func _tutorial_block() -> String:
	var t = get_tree().get_first_node_in_group("tutorial") if is_inside_tree() else null
	return str(t.day_end_block()) if t != null and t.has_method("day_end_block") else ""

func purchase_firewood(bundles: int, cost: int):
	"""Attempt to purchase firewood"""
	if GameManager.purchase_firewood(bundles, cost):
		# Success - refresh the display
		update_all_displays()
	else:
		update_all_displays()   # the reason is GameManager's log line, and the note under the offers

func start_sleep_sequence(reason := "bed"):
	"""Begin the sleep/day advancement sequence ("bed": the Sleep button; "nod_off": the day clock at 2:00)"""
	if reason != NOD_OFF:
		var block := sleep_block()
		if block != "":
			if _clock_block() != "":
				print("[DayClock] refuse: sleep at %s (%s)" % [DayClockRules.format_time(GameManager.day_clock_minutes), block])
			else:
				print("[Tutorial] block: sleep (%s)" % block)   # Story 5.2: the serve gate is still open
			return   # Story 3.7: a second guard behind the disabled button
	var clock = GameManager.day_clock_node() if GameManager.has_method("day_clock_node") else null
	if reason == NOD_OFF:
		var line := str(DayClockRules.text("nod_off"))
		GameManager.log_message(line)
		NotificationManager.show_banner(line, true)
	else:
		GameManager.log_message("Heading to bed for the night...")
	if clock != null:
		clock.end_day(reason)   # Story 3.7: the clock jumps to the night's end, late_night sent if it wasn't
	else:
		GameBus.day_phase_changed.emit("late_night")   # no day clock (a bare scene): the hall goes quiet as you sleep

	# Close this popup
	hide()
	
	# Small delay for better UX
	await get_tree().create_timer(0.3).timeout
	
	# Get fade system
	var fade_system = get_node_or_null("/root/Node3D/UIOverlay/FadeToBlack")
	
	if fade_system:
		# Despawn all patrons BEFORE fade starts
		GameManager.despawn_all_patrons()
		
		# Connect to fade completion (disconnect first to avoid duplicates)
		if fade_system.fade_complete.is_connected(_on_fade_complete):
			fade_system.fade_complete.disconnect(_on_fade_complete)
		fade_system.fade_complete.connect(_on_fade_complete)
		
		# Start fade animation
		fade_system.start_sleep_fade()
	else:
		# Fallback if fade system not found
		print("Fade system not found! Advancing day immediately.")
		GameManager.despawn_all_patrons()
		_on_fade_complete()

func _on_fade_complete():
	"""Called when fade animation completes - advance the day, then show morning briefing"""
	# Advance day in GameManager (includes mission resolution, recovery, etc.)
	GameManager.advance_day()
	if GameManager.game_over_active:
		# Story 13.4 review P6: the guild fell this morning: no "new day"; the night's reports still come first
		if GameManager.has_pending_briefing:
			_show_morning_briefing()
		return

	print("New day started through bedroom sequence")
	GameManager.log_message("A new day dawns at %s!" % GameManager.guild_display_name())   # Story 5.1: the guild's name
	var clock = GameManager.day_clock_node() if GameManager.has_method("day_clock_node") else null
	if clock != null:
		clock.begin_day()   # Story 3.7: "morning" from the clock (advance_day put it at 6:00); the briefing holds it there
	else:
		GameBus.day_phase_changed.emit("morning")   # no day clock (a bare scene): the new day's morning light

	if GameManager.has_pending_briefing:
		_show_morning_briefing()   # K-10 (2026-11-01): always on waking, whatever the staff (the Quest Dealer briefs while it shows)


func _show_morning_briefing():
	"""Create and display the morning briefing UI (morning_briefing.gd present())"""
	load("res://scenes/ui/script/morning_briefing.gd").present(get_tree())
