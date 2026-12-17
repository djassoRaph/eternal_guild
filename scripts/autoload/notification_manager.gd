extends Node
## NotificationManager (autoload) — non-blocking low-resource banners (Story 3.5).
## Listens to EconomyBus; pops a fading banner when gold / beer / comfort crosses a low threshold.
## Owns its own CanvasLayer, so no scene editing is required.
## 2026-11-30 (the hall's HUD): while the hall shows its mail (a node in group "mail_view", scripts/ui/mail_stack.gd),
## the tax, staff and reputation events become letters in GameManager's Mailbox, a rumour contract too, and what is
## overheard goes in the Ledger; anywhere else (outside, the map table, a test) they stay banners, exactly as before.
## The banners wear the HUD's dark glass.

const MAX_VISIBLE := 2
const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
const MAIL_LETTERS := preload("res://scripts/game/mail_letters.gd")

var _warn_gold := 20
var _warn_beer := 2
var _warn_comfort := 25.0
var _duration := 4.0
var _cooldown := 15.0

var _container: VBoxContainer
var _active := {}      # type -> currently-below (edge detection / re-arm)
var _cooldowns := {}   # type -> seconds remaining


func _ready() -> void:
	if DataManager:
		_warn_gold = int(DataManager.get_config("warn_gold_below", _warn_gold))
		_warn_beer = int(DataManager.get_config("warn_beer_below", _warn_beer))
		_warn_comfort = float(DataManager.get_config("warn_comfort_below", _warn_comfort))
		_duration = float(DataManager.get_config("notification_duration_seconds", _duration))
		_cooldown = float(DataManager.get_config("notification_cooldown_seconds", _cooldown))

	# Own banner layer, anchored top-center. Banners stack downward.
	var layer := CanvasLayer.new()
	layer.layer = 64
	add_child(layer)
	_container = VBoxContainer.new()
	_container.anchor_left = 0.5
	_container.anchor_right = 0.5
	_container.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_container.grow_vertical = Control.GROW_DIRECTION_END
	_container.offset_top = 24.0   # the hall's status bar is at the bottom (2026-11-30), the top is free again
	_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_container.add_theme_constant_override("separation", 8)
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_container)

	if EconomyBus:
		EconomyBus.gold_changed.connect(_on_gold_changed)
		EconomyBus.beer_changed.connect(_on_beer_changed)
		EconomyBus.fireplace_fuel_changed.connect(_on_comfort_changed)
		# Story 13.1 (DT-6): the tax cycle's events, one banner each (no cooldown: each is its own event).
		EconomyBus.tax_warning.connect(func(days_left: int, amount: int): _event(tax_warning_text(days_left, amount),
			MAIL_LETTERS.tax_warning(days_left, amount, int(GameManager.tax_due_day), int(GameManager.gold))))
		EconomyBus.tax_paid.connect(func(amount: int): _event(tax_paid_text(amount), MAIL_LETTERS.tax_paid(amount, int(GameManager.tax_due_day))))
		EconomyBus.tax_overdue.connect(func(days_remaining: int): _event(tax_overdue_text(days_remaining), MAIL_LETTERS.tax_overdue(days_remaining)))
		EconomyBus.staff_wage_unpaid.connect(_on_staff_wage_unpaid)   # Story 16.5: an event each, no cooldown
	if GuildBus:
		GuildBus.staff_strike_changed.connect(_on_staff_strike_changed)
		GuildBus.reputation_tier_reached.connect(_on_reputation_tier_reached)   # Story 14.6 (DP-6; review P9); 14.8: the tavern's
		GuildBus.guild_reputation_tier_reached.connect(_on_guild_reputation_tier_reached)   # Story 14.8: the guild's
	if GameBus:
		GameBus.game_over_triggered.connect(func(_cause: String): clear_banners())   # Story 13.4 review P8
	if LegacyBus:
		LegacyBus.tarot_card_unlocked.connect(_on_tarot_card_unlocked)   # Story 17.3: the card reveals' queue
	get_tree().process_frame.connect(_card_tick)   # it runs while the tree is paused too (a fall screen pauses it)


## Story 14.6 (DP-6): a tier reached shows a banner, once a run (review P9: GuildBus.reputation_tier_reached, sent only for
## a tier above the run's highest so far, so reputation hovering at a threshold shows one); a drop shows nothing (14.3's
## subdued drop is deferred). An event banner (review, 2026-11-01): it waits its turn, never pushed out by a warning.
## Story 14.8: the tavern's tier ("The tavern is now X.") and the guild's ("The guild is now X."), each with its letter.
func _on_reputation_tier_reached(tier: String) -> void:
	_event(tavern_rise_text(tier), MAIL_LETTERS.tavern_tier(tier))


func _on_guild_reputation_tier_reached(tier: String) -> void:
	_event(tier_rise_text(tier), MAIL_LETTERS.reputation_tier(tier))


## 2026-11-30: an event as a letter while the hall shows its mail, else as an event banner (as before).
func _event(msg: String, letter: Dictionary) -> void:
	if _mail_showing():
		GameManager.mailbox().post(letter)
		return
	show_banner(msg, true)


## The hall's mail is on screen (its node is in the tree; a popup only hides it for a while).
func _mail_showing() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("mail_view") != null and GameManager.has_method("mailbox")


## A rumour overheard at the bar (PatronSpawner): a line in the hall's Ledger, else the "Overheard:" banner as before.
func show_overheard(line: String) -> void:
	if _mail_showing():
		var ledger = get_tree().get_first_node_in_group("ledger")
		if ledger and ledger.has_method("append_heard"):
			ledger.append_heard(line)
			return
	show_banner("Overheard: " + line)


## A rumour that became a contract (PatronSpawner): a letter in the hall, else its banner as before.
func show_rumour_contract(mission: Dictionary, banner_text: String) -> void:
	if _mail_showing():
		GameManager.mailbox().post(MAIL_LETTERS.rumour_contract(mission))
		return
	show_banner(banner_text)


## Listen for work (2026-11-30): a listener is back with leads (GameManager._resolve_listen): a letter in the hall, else
## an event banner with the same news.
func show_leads(who: String, place: String, missions: Array, until_day: int) -> void:
	_event("%s heard of %d lead%s near %s. They're on the map until day %d." % [who, missions.size(),
		"" if missions.size() == 1 else "s", place, until_day], MAIL_LETTERS.leads_heard(who, place, missions, until_day))

## Story 14.6: the tier rise banner. DRAFT (Raphael rewrites).
static func tier_rise_text(tier: String) -> String:
	return "The guild is now %s." % tier


## Story 14.8: the tavern's tier rise banner. DRAFT (Raphael rewrites).
static func tavern_rise_text(tier: String) -> String:
	return "The tavern is now %s." % tier


## Story 16.5: a staff wage unpaid this morning, worded from the record GameManager has already updated.
func _on_staff_wage_unpaid(staff_id: String) -> void:
	var rec: Dictionary = GameManager.staff_record_by_id(staff_id)
	if not rec.is_empty():
		var sentence := staff_unpaid_text(str(rec.get("name", "?")), int(rec.get("missed_days", 1)), GameManager.staff_missed_days_to_leave())
		_event(sentence, MAIL_LETTERS.staff_unpaid(_cap(str(rec.get("name", "?"))), sentence))

## Story 16.5: a strike ended for a member still hired (the back wage paid). A dismissal or a leaving ends one too, with
## the record already not hired: no banner (the leaving had its own).
func _on_staff_strike_changed(staff_id: String, on_strike: bool) -> void:
	var rec: Dictionary = GameManager.staff_record_by_id(staff_id)
	if not on_strike and rec.get("hired") == true:
		_event("%s is back to work." % _cap(str(rec.get("name", "?"))), MAIL_LETTERS.staff_back(_cap(str(rec.get("name", "?")))))

## Story 16.5: the unpaid-wage banner: GameManager's sentence (the event log has the same one, review P5).
static func staff_unpaid_text(staff_name: String, missed: int, leave_after: int) -> String:
	return GameManager.staff_unpaid_text(staff_name, missed, leave_after)

static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


## Frees every banner and drops the waiting ones (Story 13.4 review P8: the fall's pause froze them, and they played out
## over the main menu).
func clear_banners() -> void:
	for c in _container.get_children():
		c.queue_free()
	drop_queued()


## Epic 16 review P5: event banners (tax, staff) wait here when two events are already on screen.
var _queue: Array = []
var _newest := ""

## The newest banner text shown or queued ("" after clear_banners / drop_queued).
func newest_text() -> String:
	return _newest

## The event banners waiting their turn, oldest first.
func queued_texts() -> Array:
	return _queue.duplicate()

## Drops the waiting banners (and forgets the newest text).
func drop_queued() -> void:
	_queue.clear()
	_newest = ""


# --- The Tarot card reveals (Story 17.3; DA-10) ---
# A card that unlocks (LegacyBus.tarot_card_unlocked, sent after codex.dat holds it) gets its reveal
# (scripts/ui/tarot_reveal.gd), one at a time, in unlock order. A reveal is not a letter and not a banner: it shows by
# itself, at least one frame after the unlock (the bedroom adds the morning briefing right after the night that
# unlocked it), and never under a morning briefing, a story panel, a conversation, the Codex or the nod-off black. A
# fall screen doesn't hold it back: the card shows first, above it.

const TAROT_REVEAL_SCRIPT := "res://scripts/ui/tarot_reveal.gd"
const CODEX_UI_SCRIPT := "res://scripts/menus/codex/codex_ui.gd"
## A reveal waits while a member of one of these groups is in the tree.
const REVEAL_WAIT_GROUPS := ["morning_briefing", "story_panel_open", "dialogue_open", "codex_open"]

## false: unlocks still queue, but no reveal shows and none counts as pending (the test suite turns it off, so a test's
## unlock never leaves an overlay up; Test 56 turns it on for its own checks).
var card_reveals_enabled := true
var _card_queue: Array = []       # card ids waiting, in unlock order
var _card_reveal: Node = null     # the reveal on screen
var _card_queued_frame := -1      # the frame of the last unlock: nothing shows in that frame
var _card_warned := {}            # card id -> true: a reveal that couldn't be made is warned about once


## A reveal is on screen or on its way (the King's messenger waits for it: royal_messenger.gd card_reveal_pending).
func card_reveal_pending() -> bool:
	return _card_showing() or (card_reveals_enabled and not _card_queue.is_empty())


## The ids of the cards waiting for their reveal, in unlock order (not the one on screen).
func pending_card_reveals() -> Array:
	return _card_queue.duplicate()


## Empty the queue and free the reveal on screen.
func clear_card_reveals() -> void:
	_card_queue.clear()
	if _card_showing():
		_card_reveal.queue_free()
	_card_reveal = null


func _on_tarot_card_unlocked(card_id: String) -> void:
	if card_id == "" or _card_queue.has(card_id):
		return
	_card_queue.append(card_id)
	_card_queued_frame = Engine.get_process_frames()


func _card_showing() -> bool:
	return _card_reveal != null and is_instance_valid(_card_reveal) and not _card_reveal.is_queued_for_deletion()


## Every frame (SceneTree.process_frame, so a paused tree doesn't stop it): once the reveal on screen is gone and
## nothing holds the next one back, it shows.
func _card_tick() -> void:
	if _card_queue.is_empty() or _card_showing():
		return
	_card_reveal = null
	if not card_reveals_enabled or Engine.get_process_frames() <= _card_queued_frame or _card_reveal_blocked():
		return
	_show_card_reveal(str(_card_queue.pop_front()))


## Something the reveal mustn't come up under is on screen.
func _card_reveal_blocked() -> bool:
	for g in REVEAL_WAIT_GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			if not n.is_queued_for_deletion():
				return true
	var clock = GameManager.day_clock_node() if GameManager.has_method("day_clock_node") else null
	return clock != null and clock.has_method("overlay_up") and clock.overlay_up()   # the nod-off black would cover it


func _show_card_reveal(card_id: String) -> void:
	var card: Dictionary = DataManager.get_tarot_card(card_id)
	var script = load(TAROT_REVEAL_SCRIPT) if ResourceLoader.exists(TAROT_REVEAL_SCRIPT) else null
	if card.is_empty() or not (script is GDScript):
		if not _card_warned.has(card_id):
			_card_warned[card_id] = true
			push_warning("[NotificationManager] fallback: no reveal for tarot card '%s' (%s)" % [card_id,
				"the deck doesn't know it" if card.is_empty() else "tarot_reveal.gd doesn't load"])
		return
	var reveal = (script as GDScript).new()
	reveal.card = card
	reveal.codex = SaveSystem.codex_data
	reveal.book_cfg = load(CODEX_UI_SCRIPT).config()
	reveal.min_seconds = _card_seconds("tarot_reveal_min_seconds", 1.5)
	reveal.flip_seconds = _card_seconds("tarot_reveal_flip_seconds", 0.6)
	_card_reveal = reveal
	get_tree().root.add_child(reveal)
	print("[NotificationManager] reveal: tarot %s" % card_id)


## One of the reveal's two times from game_config.json: a number, 0 or more, else `fallback`.
func _card_seconds(key: String, fallback: float) -> float:
	var v = DataManager.get_config(key, fallback)
	return float(v) if (v is int or v is float) and float(v) >= 0.0 else fallback


## Story 13.1 (DT-6): the tax banners' text. DRAFT (Raphael rewrites).
static func tax_warning_text(days_left: int, amount: int) -> String:
	if days_left == 1:
		return "Tax due tomorrow: %d gold." % amount
	return "Tax due in %d days: %d gold." % [days_left, amount]

static func tax_paid_text(amount: int) -> String:
	return "Tax paid: %d gold." % amount

static func tax_overdue_text(days_remaining: int) -> String:
	return "Tax overdue. %d day%s before the guild is seized." % [days_remaining, "" if days_remaining == 1 else "s"]


func _process(delta: float) -> void:
	for k in _cooldowns:
		if _cooldowns[k] > 0.0:
			_cooldowns[k] -= delta


func _on_gold_changed(v: int) -> void:
	_check("gold", float(v), float(_warn_gold), "Coins low")

func _on_beer_changed(v: int) -> void:
	_check("beer", float(v), float(_warn_beer), "Beer running low")

func _on_comfort_changed(v: float) -> void:
	# Only warn for a DYING fire (lit but low). A fully-out fire (0) is a normal resting state.
	if v > 0.0:
		_check("comfort", v, _warn_comfort, "Fireplace dying")
	else:
		_active["comfort"] = false


func _check(type: String, value: float, threshold: float, msg: String) -> void:
	if value < threshold:
		if not _active.get(type, false) and _cooldowns.get(type, 0.0) <= 0.0:
			_active[type] = true
			_cooldowns[type] = _cooldown
			show_banner(msg)
	else:
		_active[type] = false  # recovered — re-arm for next time


## A banner (at most MAX_VISIBLE on screen). `event` (Epic 16 review P5): a tax or staff event, never pushed out by a
## low-resource warning. Full: the oldest low-resource banner makes room; with only events on screen an event waits its
## turn (shown when a banner goes) and a low-resource warning is dropped.
func show_banner(msg: String, event := false) -> void:
	var live := _live_banners()
	if live.size() >= MAX_VISIBLE:
		var low := live.filter(func(b): return not b.get_meta("event", false))
		if not low.is_empty():
			_container.remove_child(low[0])
			low[0].queue_free()
		elif event:
			_queue.append(msg)
			_newest = msg
			return
		else:
			return
	_newest = msg
	_add_banner(msg, event)


## The banners on screen (not on their way out), oldest first.
func _live_banners() -> Array:
	return _container.get_children().filter(func(c): return not c.is_queued_for_deletion())


## A banner's time is up: it goes, and the next waiting event shows.
func _banner_done(panel: Node) -> void:
	if is_instance_valid(panel):
		if panel.get_parent() == _container:
			_container.remove_child(panel)
		panel.queue_free()
	if not _queue.is_empty() and _live_banners().size() < MAX_VISIBLE:
		_add_banner(str(_queue.pop_front()), true)


func _add_banner(msg: String, event: bool) -> void:
	var panel := PanelContainer.new()
	panel.set_meta("event", event)
	panel.modulate = Color(1, 1, 1, 0)  # fade in
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", PAPER_STYLE.glass_box())   # 2026-11-30: the HUD's dark glass
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 4)
	var label := Label.new()
	label.text = msg
	label.add_theme_font_override("font", PAPER_STYLE.BODY_FONT)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", PAPER_STYLE.CHRONICLE)
	margin.add_child(label)
	panel.add_child(margin)
	_container.add_child(panel)

	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	tw.tween_interval(_duration)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_banner_done.bind(panel))
