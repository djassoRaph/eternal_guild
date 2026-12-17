# debug_panel.gd
# ============================================================
# Eternal Guild — Debug Panel
# F12 to toggle. Root node must be CanvasLayer.
# Add DebugPanel.tscn as a child of MainTavern scene.
# All UI is built in code — no editor setup needed.
# ============================================================

extends CanvasLayer

# === STATE ===
var _visible: bool = false
var _current_tab: int = 0
var _tab_names: Array = ["State", "Economy", "Missions", "NPCs", "Failures", "Tarot"]
var _content_stack: Array = []
var _state_labels: Dictionary = {}
var _bard_status: Label = null   # Epic 9: the NPCs tab's Bard line

# === MAIN PANEL REF ===
var _panel: PanelContainer

# ============================================================
# INIT
# ============================================================

func _ready() -> void:
	layer = 100
	_build_ui()
	_panel.visible = false
	print("DebugPanel ready — press F12 to toggle")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12:
			_toggle()

## F12 or the × button: open or close the panel.
func _toggle() -> void:
	_visible = !_visible
	_panel.visible = _visible
	# Story 3.7 (CL-12): the open panel holds the day clock (a jump stays where it was put while you read)
	if _visible:
		add_to_group("day_clock_hold")
	else:
		remove_from_group("day_clock_hold")
	if _visible and _current_tab == 0:
		_refresh_state_tab()
	if _visible:
		_debug_bard_refresh()
		_fit_height.call_deferred()

# ============================================================
# UI CONSTRUCTION
# ============================================================

## 2026-11-30 (Raphael: "kind of ugly ... takes up too much space"): a compact panel docked on the left, above the
## hall's bottom bar, in one small dark theme (_make_theme); the game stays visible and clickable beside it.
const PANEL_WIDTH := 380
const PANEL_BOTTOM_CLEAR := 84   # the hall's status bar sits at the bottom centre
const INK := Color(0.93, 0.89, 0.80)
const GOLD := Color(0.90, 0.75, 0.45)

var _tab_buttons: Array = []
var _scroll: ScrollContainer = null

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0   # as tall as the open tab, up to the bottom bar (_fit_height)
	_panel.offset_left = 12
	_panel.offset_top = 12
	_panel.offset_right = 12 + PANEL_WIDTH
	_panel.offset_bottom = 12 + 200
	_panel.custom_minimum_size.x = PANEL_WIDTH   # reset_size (_fit_height) would shrink it to the tab row
	_panel.theme = _make_theme()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.06, 0.05, 0.92)
	bg.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(root_vbox)

	# --- Header: the title, and a close button (F12 does the same) ---
	var header_row := HBoxContainer.new()
	root_vbox.add_child(header_row)
	var header := Label.new()
	header.text = "DEBUG  ·  F12"
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", GOLD)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header)
	var close := Button.new()
	close.text = "×"
	close.flat = true
	close.tooltip_text = "Close (F12)"
	close.pressed.connect(_toggle)
	header_row.add_child(close)

	# --- Tab bar: the open tab stays lit ---
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	root_vbox.add_child(tab_row)
	var group := ButtonGroup.new()
	_tab_buttons.clear()
	for i in range(_tab_names.size()):
		var btn := Button.new()
		btn.text = _tab_names[i]
		btn.toggle_mode = true
		btn.button_group = group
		btn.button_pressed = (i == _current_tab)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(i))
		tab_row.add_child(btn)
		_tab_buttons.append(btn)

	# --- Scrollable content area (no sideways scroll: long lines wrap) ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)
	_scroll = scroll

	var content_vbox := VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content_vbox)

	# One VBoxContainer per tab — only the active one is visible
	_content_stack.clear()
	for i in range(_tab_names.size()):
		var tab := VBoxContainer.new()
		tab.visible = (i == 0)
		content_vbox.add_child(tab)
		_content_stack.append(tab)

	_build_tab_state    (_content_stack[0])
	_build_tab_economy  (_content_stack[1])
	_build_tab_missions (_content_stack[2])
	_build_tab_npcs     (_content_stack[3])
	_build_tab_failures (_content_stack[4])
	_build_tab_tarot    (_content_stack[5])

func _switch_tab(index: int) -> void:
	_current_tab = index
	for i in range(_content_stack.size()):
		_content_stack[i].visible = (i == index)
	for i in _tab_buttons.size():   # only the open tab lit (a switch from code doesn't go through the ButtonGroup)
		(_tab_buttons[i] as Button).set_pressed_no_signal(i == index)
	if index == 0:
		_refresh_state_tab()
	if index == 3:
		_debug_bard_refresh()
	if index == 5:
		_refresh_tarot_tab()   # Story 17.1: the locked cards, read again from codex.dat
	_fit_height.call_deferred()

## The panel as tall as the open tab's content, scrolling past the room above the hall's bottom bar.
func _fit_height() -> void:
	if _scroll == null or not is_inside_tree() or _current_tab >= _content_stack.size():
		return
	var content := _content_stack[_current_tab] as Control
	var chrome := _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y   # header, tabs, margins
	var room := get_viewport().get_visible_rect().size.y - 12.0 - PANEL_BOTTOM_CLEAR - chrome
	_scroll.custom_minimum_size.y = clampf(content.get_combined_minimum_size().y + 4.0, 80.0, maxf(80.0, room))
	_panel.reset_size()

## The panel's one look: small type, compact dark buttons, the hall's gold for what is lit.
func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 12
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.17, 0.14, 0.11, 0.95)
	btn.border_color = Color(1, 1, 1, 0.07)
	btn.set_border_width_all(1)
	btn.set_corner_radius_all(3)
	btn.content_margin_left = 8
	btn.content_margin_right = 8
	btn.content_margin_top = 3
	btn.content_margin_bottom = 3
	var hover := btn.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.27, 0.21, 0.15, 1.0)
	var pressed := btn.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.42, 0.31, 0.16, 1.0)
	pressed.border_color = GOLD
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", btn)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.95, 0.82))
	t.set_color("font_hover_pressed_color", "Button", Color(1.0, 0.95, 0.82))
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_constant("separation", "VBoxContainer", 3)
	t.set_constant("separation", "HBoxContainer", 4)
	t.set_constant("h_separation", "HFlowContainer", 4)
	t.set_constant("v_separation", "HFlowContainer", 4)
	var line := StyleBoxLine.new()
	line.color = Color(1, 1, 1, 0.08)
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 8)
	return t

# ============================================================
# TAB 0 — STATE INSPECTOR
# ============================================================

func _build_tab_state(parent: VBoxContainer) -> void:
	_h(parent, "LIVE GAME STATE")

	var keys := [
		"gold", "beer", "firewood", "fuel",
		"day", "clock", "tax_due_day", "tax", "disturbance", "demo_ending", "bard", "tutorial",
		"adventurers_count", "active_missions_count",
		"tier_unlocked", "reputation", "guild_reputation",
		"beer_shortage_days", "total_missions_completed"
	]
	for key in keys:
		var lbl := Label.new()
		lbl.text = key + ": ..."
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # the panel is narrow (2026-11-30): long lines wrap
		parent.add_child(lbl)
		_state_labels[key] = lbl

	parent.add_child(HSeparator.new())
	_h(parent, "Roster Detail")
	var roster_lbl := Label.new()
	roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_lbl.text = "(empty)"
	parent.add_child(roster_lbl)
	_state_labels["roster_detail"] = roster_lbl

	_h(parent, "Active Missions Detail")
	var mission_lbl := Label.new()
	mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_lbl.text = "(none)"
	parent.add_child(mission_lbl)
	_state_labels["mission_detail"] = mission_lbl

	_h(parent, "Staff")   # Story 16.1: every staff record (role, hired, wage, strike)
	var staff_lbl := Label.new()
	staff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	staff_lbl.text = "(none)"
	parent.add_child(staff_lbl)
	_state_labels["staff_detail"] = staff_lbl

	parent.add_child(HSeparator.new())
	_btn_full(parent, "Refresh Now", _refresh_state_tab)

func _refresh_state_tab() -> void:
	if not is_instance_valid(GameManager):
		return
	var gm := GameManager

	_sl("gold",                    str(gm.gold) + " gp")
	_sl("beer",                    str(gm.beer_stock) + " kegs")
	_sl("firewood",                str(gm.firewood_stock) + " logs")
	_sl("fuel",                    str(snappedf(gm.fireplace_fuel * 100.0, 0.1)) + "%")
	_sl("day",                     "Day " + str(gm.current_day))
	var dc = gm.day_clock_node() if gm.has_method("day_clock_node") else null   # Story 3.7
	_sl("clock",                   clock_line(gm.day_clock_minutes, gm.day_clock_phase(), dc.get_speed() if dc else 1.0,
		dc.held_reason() if dc else "no clock"))
	_sl("tax_due_day",             "Day " + str(gm.tax_due_day))
	# Story 13.1 (DT-7): the cycle as the morning check will see it
	var tax_cfg: Dictionary = gm.tax_config()
	_sl("tax",                     "due Day %d (in %d d) · %d g · grace %d/%d · paid %d" % [gm.tax_due_day,
		gm.tax_due_day - gm.current_day, gm.current_tax_amount(), gm.tax_grace_days,
		int(tax_cfg.grace_days), gm.taxes_paid_count])
	_sl("disturbance",             disturbance_line(gm.pending_disturbance, gm.last_disturbance_day))   # Story 14.4
	_sl("demo_ending",             demo_ending_line(gm.demo_ending, gm.demo_ending_config(), gm.guild_reputation, gm.taxes_paid_count))   # Story 10.7
	_sl("bard",                    bard_line(gm.bard_visit, gm.bard_last_visit_day))   # Epic 9
	_sl("tutorial",                tutorial_line(gm.tutorial, gm.tutorial_current_step(), gm.tutorial_progress()))   # Story 5.6
	_sl("adventurers_count",       str(gm.adventurers.size()) + " / " + str(gm.max_adventurers))
	_sl("active_missions_count",   str(gm.active_missions.size()) + " active")
	_sl("tier_unlocked",           "Tier " + str(gm.mission_tier_unlocked))
	_sl("reputation",              "tavern %d · %s" % [gm.tavern_reputation, str(gm.get_reputation_tier().get("label", ""))])
	_sl("guild_reputation",        "guild %d · %s" % [gm.guild_reputation, str(gm.get_guild_reputation_tier().get("label", ""))])   # Story 14.8
	_sl("beer_shortage_days",      str(gm.beer_shortage_days) + " consecutive days")
	_sl("total_missions_completed",str(gm.total_missions_completed))

	# Roster
	if gm.adventurers.is_empty():
		_state_labels["roster_detail"].text = "(no adventurers hired)"
	else:
		var lines: Array = []
		for adv in gm.adventurers:
			lines.append("• %s  [%s]  — %s" % [
				adv.get("name", "?"),
				adv.get("class", "?"),
				AdventurerStatus.to_string_label(adv.get("status", AdventurerStatus.Status.READY))
			])
		_state_labels["roster_detail"].text = "\n".join(lines)

	# Active missions
	if gm.active_missions.is_empty():
		_state_labels["mission_detail"].text = "(no active missions)"
	else:
		var lines: Array = []
		for entry in gm.active_missions:
			var mission_name: String = entry.mission.get("name", "Unknown")
			var days_left: int = entry.days_remaining
			if entry.get("is_party_mission", false):
				var names = ", ".join(entry.party.map(func(a): return a.get("name", "?")))
				lines.append("• [PARTY] %s — %dd remaining (%s)" % [mission_name, days_left, names])
			else:
				var adv_name: String = entry.adventurer.get("name", "?")
				lines.append("• %s → %s — %dd remaining" % [adv_name, mission_name, days_left])
		_state_labels["mission_detail"].text = "\n".join(lines)

	# Staff (Story 16.1)
	var staff_lines: Array = []
	for rec in gm.staff:
		if rec is Dictionary:
			staff_lines.append(staff_line(rec))
	_state_labels["staff_detail"].text = "\n".join(staff_lines) if not staff_lines.is_empty() else "(no staff records)"
	if _current_tab == 0:
		_fit_height.call_deferred()   # the lines changed: the panel follows their height

## One staff record as the F12 State tab shows it (Story 16.1).
static func staff_line(rec: Dictionary) -> String:
	var head := "• %s [%s] %s, %d g/day" % [rec.get("name", "?"), rec.get("staff_id", "?"),
		"hired" if rec.get("hired") == true else "not hired", int(rec.get("daily_wage", 0))]
	if rec.get("hired") != true:
		var debt := int(rec.get("owed", 0))
		return head + (", owes %d g (paid on hiring, K-12)" % debt if debt > 0 else "")
	if rec.get("on_strike") == true:
		return head + ", on strike (owes %d g, missed %d)" % [int(rec.get("owed", 0)), int(rec.get("missed_days", 0))]
	return head + ", working"

## Story 10.7 (KM-13): the demo's ending as the State tab shows it: off (the full game), or its state and the two
## conditions ("none · rep 18/32 · taxes 1/2", "due day 7 · …", "coming, day 7 · …").
static func demo_ending_line(st: Dictionary, cfg: Dictionary, reputation: int, taxes: int) -> String:
	if not bool(cfg.get("active", false)):
		return "off (this run's profile)"
	var head := "none"
	if not st.is_empty():
		head = ("due day %d" if str(st.get("state", "")) == "due" else str(st.get("state", "?")) + ", day %d") % int(st.get("day", 0))
	return "%s · rep %d/%d · taxes %d/%d" % [head, reputation, int(cfg.get("min_reputation", 0)), taxes, int(cfg.get("min_taxes_paid", 0))]

## Epic 9: the Bard's visit as the State tab shows it ("none · last 3", "waiting, day 3 at 12:40 · last 3").
static func bard_line(v: Dictionary, last_day: int) -> String:
	if v.is_empty():
		return "none · last %d" % last_day
	var at := int(v.get("arrive_minute", 0))
	return "%s, day %d at %d:%02d%s · last %d" % [v.get("state", "?"), int(v.get("day", 0)), posmod(at / 60, 24), posmod(at, 60),
		", hook" if v.get("hook") is bool and v.hook else "", last_day]

## Story 3.7 (CL-12): the day clock as the State tab shows it: "20:40 evening · x1 · running", "… · held: a screen",
## "… · off: MainMenu".
static func clock_line(minutes: float, phase: String, speed: float, hold: String) -> String:
	var t := "%d:%02d" % [posmod(int(floor(minutes)) / 60, 24), posmod(int(floor(minutes)), 60)]
	var state := "running" if hold == "" else (hold if hold.begins_with("off") or hold == "no clock" else "held: " + hold)
	var sp := str(int(speed)) if is_equal_approx(speed, roundf(speed)) else str(speed)
	return "%s %s · x%s · %s" % [t, phase, sp, state]

## Story 5.6 (SK-6): the run's tutorial as the State tab shows it: "off" (none this run), "demo · serve 1/2 · done
## discovery" (the path, the current step and its progress, the steps done or skipped), "complete".
static func tutorial_line(state: Dictionary, current: String, progress: String) -> String:
	if state.is_empty():
		return "off"
	if current == "":
		return "complete"
	var done: Array = state.get("done", []) if state.get("done") is Array else []
	return "%s · %s%s · done %s" % [str(state.get("path", "?")), current, (" " + progress) if progress != "" else "",
		", ".join(done.map(func(d): return str(d))) if not done.is_empty() else "none"]

## Story 14.4: today's disturbance as the State tab shows it.
static func disturbance_line(ev: Dictionary, last_day: int) -> String:
	if ev.is_empty():
		return "none · last %d" % last_day
	return "%s (%s) %s, day %d · last %d" % [ev.get("type", "?"), ev.get("truth", "?"), ev.get("state", "?"), int(ev.get("day", 0)), last_day]

func _sl(key: String, value: String) -> void:
	if _state_labels.has(key):
		_state_labels[key].text = key.replace("_", " ") + ":  " + value

# ============================================================
# TAB 1 — ECONOMY INJECTOR
# ============================================================

func _build_tab_economy(parent: VBoxContainer) -> void:
	_h(parent, "GOLD")
	var gold_row := HFlowContainer.new()
	parent.add_child(gold_row)
	_btn(gold_row, "+100",    func(): GameManager.add_gold(100))
	_btn(gold_row, "+500",    func(): GameManager.add_gold(500))
	_btn(gold_row, "+1000",   func(): GameManager.add_gold(1000))
	_btn(gold_row, "Bankrupt",func(): _force_gold(0))
	_btn(gold_row, "Set 50g", func(): _force_gold(50))

	_h(parent, "BEER")
	var beer_row := HFlowContainer.new()
	parent.add_child(beer_row)
	_btn(beer_row, "+5 kegs",   func(): GameManager.add_beer(5))
	_btn(beer_row, "+20 kegs",  func(): GameManager.add_beer(20))
	_btn(beer_row, "Empty",     func(): _force_beer(0))
	_btn(beer_row, "Fill (50)", func(): GameManager.add_beer(50))

	_h(parent, "FIREWOOD & FUEL")
	var fire_row := HFlowContainer.new()
	parent.add_child(fire_row)
	_btn(fire_row, "+5 logs",  func(): GameManager.add_firewood(5))
	_btn(fire_row, "Max logs", func(): GameManager.add_firewood(GameManager.max_firewood_storage))
	_btn(fire_row, "No logs",  func(): _force_firewood(0))
	_btn(fire_row, "Full fuel",func(): _force_fuel(1.0))
	_btn(fire_row, "No fuel",  func(): _force_fuel(0.0))

	parent.add_child(HSeparator.new())
	_h(parent, "EVENTS")
	_btn_full(parent, "Trigger Tax Event NOW",     _debug_trigger_tax)
	_btn_full(parent, "Force Beer Shortage (3d)",   _debug_force_beer_shortage)
	_btn_full(parent, "Reset Economy to Start",     _debug_reset_economy)
	_btn_full(parent, "Queue a thief now",          func(): GameManager.debug_queue_disturbance("thief", "guilty"))   # Story 14.4
	_btn_full(parent, "Demo ending now",            func(): GameManager.debug_demo_ending_now())   # Story 10.7 (demo only)
	_btn_full(parent, "The Bard visits now",        func(): _debug_bard_call(true))   # Epic 9 (with a quest hook; NPCs tab: the Bard's own section)
	_btn_full(parent, "Tutorial: skip the rest",    func(): GameManager.debug_tutorial_skip_rest())   # Story 5.6 (no codex write)
	_btn_full(parent, "Tutorial: restart this run", func(): GameManager.debug_tutorial_restart())   # Story 5.6 (the hall picks it up)

	parent.add_child(HSeparator.new())
	_h(parent, "DAY CLOCK (Story 3.7: forward only; the panel holds the clock while open)")
	var clock_row := HFlowContainer.new()
	parent.add_child(clock_row)
	for hm in [[9, 0], [17, 0], [19, 0], [20, 0], [22, 59], [23, 59], [24, 59], [25, 58]]:
		var minutes: float = float(hm[0]) * 60.0 + float(hm[1])
		_btn(clock_row, "%d:%02d" % [int(hm[0]) % 24, int(hm[1])], func(): _debug_clock_jump(minutes))
	var speed_row := HFlowContainer.new()
	parent.add_child(speed_row)
	for s in [1.0, 10.0, 60.0]:
		_btn(speed_row, "Speed x%d" % int(s), func(): _debug_clock_speed(s))

	parent.add_child(HSeparator.new())
	_h(parent, "JUMP TO DAY")
	var day_row := HFlowContainer.new()
	parent.add_child(day_row)
	for target_day in [15, 29, 30, 31, 60]:
		var btn := Button.new()
		btn.text = "Day " + str(target_day)
		btn.pressed.connect(func():
			GameManager.current_day = target_day
			GameManager.day_changed.emit(target_day)
			print("Debug: jumped to Day ", target_day)
		)
		day_row.add_child(btn)

	parent.add_child(HSeparator.new())
	_h(parent, "TIER UNLOCK (sets all prerequisites)")
	var tier_row := HFlowContainer.new()
	parent.add_child(tier_row)

	var t2_btn := Button.new()
	t2_btn.text = "⬆Unlock Tier 2"
	t2_btn.pressed.connect(func():
		GameManager.mission_tier_unlocked = 2
		GameManager.taxes_paid_count = 1
		GameManager.refresh_available_missions()
		print("Debug: Tier 2 unlocked (taxes_paid_count=1)")
	)
	tier_row.add_child(t2_btn)

	var t3_btn := Button.new()
	t3_btn.text = "⬆Unlock Tier 3"
	t3_btn.pressed.connect(func():
		GameManager.mission_tier_unlocked = 3
		GameManager.taxes_paid_count = 2
		GameManager.adjust_guild_reputation(50 - GameManager.guild_reputation)  # the guild's: Den Fa's state follows (Story 10.3, 14.8)
		GameManager.adjust_reputation(50 - GameManager.tavern_reputation)       # and the tavern's
		GameManager.total_missions_completed = 10
		GameManager.refresh_available_missions()
		print("Debug: Tier 3 unlocked (all prerequisites set)")
	)
	tier_row.add_child(t3_btn)

## Story 3.7: the day clock forward to `minutes` (DayClock.jump_to: the crossed phases sent in order; earlier: refused).
func _debug_clock_jump(minutes: float) -> bool:
	var dc = GameManager.day_clock_node()
	var ok: bool = dc != null and dc.jump_to(minutes)
	_refresh_state_tab()
	return ok

func _debug_clock_speed(s: float) -> void:
	var dc = GameManager.day_clock_node()
	if dc != null:
		dc.set_speed(s)
	_refresh_state_tab()

func _force_gold(v: int) -> void:
	GameManager.gold = v
	GameManager.gold_changed.emit(v)

func _force_beer(v: int) -> void:
	GameManager.beer_stock = v
	GameManager.beer_changed.emit(v)

func _force_firewood(v: int) -> void:
	GameManager.firewood_stock = v
	GameManager.firewood_changed.emit(v)

func _force_fuel(v: float) -> void:
	GameManager.fireplace_fuel = v
	GameManager.fireplace_fuel_changed.emit(v)

## Story 13.1 (DT-7) and its review (P5): collect the tax now. With too little gold nothing changes (a press used to
## move the due day and count as a grace morning: three ended the run); with enough it asks, then today becomes the due
## day and the real morning check pays it. A fall is tested with Failures > Game Over: Bankruptcy.
func _debug_trigger_tax() -> void:
	var amount: int = GameManager.current_tax_amount()
	if GameManager.gold < amount:
		GameManager.log_message("[Debug] can't pay the tax (%d gold): nothing changed. To test a fall, use Failures > Game Over: Bankruptcy." % amount)
		return
	var d := ConfirmationDialog.new()
	d.title = "Trigger Tax Event"
	d.dialog_text = "Collect the tax now (%d gold)? The next due day moves to Day %d." % [amount, GameManager.current_day + int(GameManager.tax_config().interval_days)]
	d.confirmed.connect(func():
		d.queue_free()
		_debug_collect_tax())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()

func _debug_collect_tax() -> void:
	GameManager.tax_due_day = GameManager.current_day
	GameManager.check_tax_deadline()
	print("Debug: tax collected (due day %d)" % GameManager.current_day)
	_refresh_state_tab()

func _debug_force_beer_shortage() -> void:
	_force_beer(0)
	GameManager.beer_shortage_days = 3
	print("Beer shortage forced — shortage_days = 3")

func _debug_reset_economy() -> void:
	_force_gold(1000)
	_force_beer(10)
	_force_firewood(5)
	_force_fuel(0.5)
	GameManager.beer_shortage_days = 0
	GameManager.daily_operating_cost = 5
	print("Economy reset to Day 1 starting values")

# ============================================================
# TAB 2 — MISSION CONTROL
# ============================================================

func _build_tab_missions(parent: VBoxContainer) -> void:
	_h(parent, "MISSION CONTROL")
	_btn_full(parent, "Force Generate New Missions",        _debug_gen_missions)
	_btn_full(parent, "Complete All Active — SUCCESS",       func(): _debug_complete_all("success"))
	_btn_full(parent, "Complete All Active — FAILURE",       func(): _debug_complete_all("failure"))
	_btn_full(parent, "Complete All Active — RANDOM",        _debug_complete_random)
	_btn_full(parent, "Simulate Day End (no sleep anim)",    _debug_simulate_day_end)

	parent.add_child(HSeparator.new())
	_h(parent, "TIER UNLOCK")
	var tier_row := HFlowContainer.new()
	parent.add_child(tier_row)
	_btn(tier_row, "Tier 1", func(): _debug_set_tier(1))
	_btn(tier_row, "Tier 2", func(): _debug_set_tier(2))
	_btn(tier_row, "Tier 3", func(): _debug_set_tier(3))

	parent.add_child(HSeparator.new())
	_h(parent, "Available Missions (after Generate):")
	var avail_lbl := Label.new()
	avail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	avail_lbl.text = "(press Generate above)"
	parent.add_child(avail_lbl)
	_state_labels["avail_missions"] = avail_lbl

func _debug_gen_missions() -> void:
	# Was calling the legacy GameManager.refresh_missions() (DataManager.generateAvailableMissions()),
	# a different code path from the tiered one the World Map Board actually uses
	# (GameManager.refresh_available_missions() -> DataManager.generate_daily_missions_with_tiers()).
	# That made this button lie about what the board would show. Call the real path.
	GameManager.refresh_available_missions()
	var missions: Array = GameManager.available_missions
	if missions.is_empty():
		_state_labels["avail_missions"].text = "(none generated — check DataManager)"
	else:
		var lines: Array = []
		for m in missions:
			lines.append("• " + m.get("name", m.get("title", "Unknown")))
		_state_labels["avail_missions"].text = "\n".join(lines)
	print("Missions regenerated: ", missions.size())

func _debug_complete_all(result: String) -> void:
	if GameManager.active_missions.is_empty():
		print("No active missions to resolve")
		return
	for m in GameManager.active_missions.duplicate():
		if GameManager.has_method("resolve_mission"):
			GameManager.resolve_mission(m, result)
		else:
			print("GameManager.resolve_mission() not yet implemented — wire it up when mission system is ready")
			break
	print("All missions forced → ", result.to_upper())

func _debug_complete_random() -> void:
	for m in GameManager.active_missions.duplicate():
		var result := "success" if randf() > 0.5 else "failure"
		if GameManager.has_method("resolve_mission"):
			GameManager.resolve_mission(m, result)
	print("All missions resolved randomly")

func _debug_set_tier(tier: int) -> void:
	GameManager.mission_tier_unlocked = tier
	print("Mission tier set to ", tier)

func _debug_simulate_day_end() -> void:
	if GameManager.has_method("advance_day"):
		GameManager.advance_day()
		print("Day end simulated — now Day ", GameManager.current_day)
	else:
		print("GameManager.advance_day() not found")

# ============================================================
# TAB 3 — NPC SANDBOX
# ============================================================

func _build_tab_npcs(parent: VBoxContainer) -> void:
	_h(parent, "PATRON SPAWNING")
	var spawn_row := HFlowContainer.new()
	parent.add_child(spawn_row)
	_btn(spawn_row, "Spawn 1",    func(): _debug_spawn_patrons(1))
	_btn(spawn_row, "Spawn 5",    func(): _debug_spawn_patrons(5))
	_btn(spawn_row, "Spawn 10",   func(): _debug_spawn_patrons(10))
	_btn_full(parent, "Despawn All Patrons", _debug_despawn_all)

	parent.add_child(HSeparator.new())
	_h(parent, "ADVENTURER ROSTER")
	_btn_full(parent, "Add Random Adventurer",  _debug_add_adventurer)
	_btn_full(parent, "Fill Roster to Max",       _debug_fill_roster)
	_btn_full(parent, "Clear Entire Roster",     _debug_clear_roster)

	parent.add_child(HSeparator.new())
	_h(parent, "RECRUITMENT")
	_btn_full(parent, "Refresh Daily Recruits", _debug_refresh_recruits)

	parent.add_child(HSeparator.new())
	_h(parent, "STAFF")   # Story 16.1: through GameManager's staff authority (hire_staff, dismiss_staff, ...)
	for role in GameManager.staff_roles().keys():
		var who := str(GameManager.staff_roles()[role].get("display_name", role)) if GameManager.staff_roles()[role] is Dictionary else str(role)
		var row := HFlowContainer.new()
		parent.add_child(row)
		_btn(row, "Hire " + who, func(): _debug_staff_said(GameManager.hire_staff(role)))
		_btn(row, "Dismiss " + who, func(): _debug_staff_said(GameManager.dismiss_staff(role)))
		_btn(row, "Pay " + who, func(): _debug_staff_pay(role))
		_btn(row, "Strike " + who, func(): GameManager.debug_set_staff_strike(role, GameManager.staff_record(role).get("on_strike") != true))

	# Epic 9 (2026-11-30, Raphael: "F12 needs to be able to call him"): the travelling Bard, through GameManager's visit
	# (debug_call_bard / debug_clear_bard) and the hall's controller (scripts/game/bard.gd: debug_allow, debug_refuse)
	parent.add_child(HSeparator.new())
	_h(parent, "THE BARD")
	_bard_status = Label.new()
	_bard_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_bard_status)
	var bard_row := HFlowContainer.new()
	parent.add_child(bard_row)
	_btn(bard_row, "Call him now", func(): _debug_bard_call(false))
	_btn(bard_row, "Call him + a quest lead", func(): _debug_bard_call(true))
	var bard_row2 := HFlowContainer.new()
	parent.add_child(bard_row2)
	_btn(bard_row2, "Let him play", func(): _debug_bard_do("allow"))
	_btn(bard_row2, "Send him away", func(): _debug_bard_do("refuse"))
	_btn(bard_row2, "Clear today's visit", func(): _debug_bard_do("clear"))
	_debug_bard_refresh()

## F12: the Bard to the door now, whatever the hour (GameManager.debug_call_bard); `hook`: a quest lead if he plays.
## Close the panel to watch him walk in (the hall holds no visitor while a conversation or the briefing is up).
func _debug_bard_call(hook: bool) -> void:
	var why := GameManager.debug_call_bard(hook)
	GameManager.log_message("[F12] bard: " + (why if why != "" else "called to the door now" + (", with a quest lead" if hook else "")))
	var c = get_tree().get_first_node_in_group("bard_controller")
	if why == "" and c != null:
		c.check()
	_debug_bard_refresh()

## F12: "allow" / "refuse" through the hall's controller (he walks to the stage, or out); "clear" forgets today's visit.
func _debug_bard_do(action: String) -> void:
	var c = get_tree().get_first_node_in_group("bard_controller")
	var why := ""
	match action:
		"clear":
			GameManager.debug_clear_bard()
			if c != null:
				c.check()
		_:
			if c == null:
				why = "not in the hall (go inside the tavern)"
			else:
				why = c.debug_allow() if action == "allow" else c.debug_refuse()
	GameManager.log_message("[F12] bard: %s%s" % [action, (": " + why) if why != "" else " done"])
	_debug_bard_refresh()

## The Bard section's line: the visit and what the hall's controller sees.
func _debug_bard_refresh() -> void:
	if _bard_status == null:
		return
	var c = get_tree().get_first_node_in_group("bard_controller") if is_inside_tree() else null
	var hall := str(c.debug_status()) if c != null else "not in the hall"
	_bard_status.text = "%s — %s" % [bard_line(GameManager.bard_visit, GameManager.bard_last_visit_day), hall]

## Pay a striker's back wage (Story 16.5's pay_staff_back_wage).
func _debug_staff_pay(role: String) -> void:
	if GameManager.has_method("pay_staff_back_wage"):
		_debug_staff_said(GameManager.pay_staff_back_wage(role))

## A staff action's refusal, said in the event log ("" = done).
func _debug_staff_said(why: String) -> void:
	if why != "":
		GameManager.log_message("[F12] staff: " + why)
	_refresh_state_tab()

func _debug_spawn_patrons(count: int) -> void:
	var tavern := _find_main_tavern()
	if tavern and tavern.has_method("spawn_patron"):
		for i in range(count):
			tavern.spawn_patron()
		print("Spawned ", count, " patron(s) via MainTavern")
	elif GameManager.has_method("spawn_patron"):
		for i in range(count):
			GameManager.spawn_patron()
	else:
		print("No spawn_patron() found on MainTavern or GameManager — add the group 'main_tavern' to your scene root")

func _debug_despawn_all() -> void:
	if GameManager.has_method("despawn_all_patrons"):
		GameManager.despawn_all_patrons()
		print("All patrons despawned")
	else:
		print("GameManager.despawn_all_patrons() not found")

func _debug_classes() -> Array:
	var classes = DataManager.get_config("adventurer_classes", ["Fighter", "Rogue", "Mage", "Healer"])
	return classes if classes is Array and not classes.is_empty() else ["Fighter"]

func _debug_add_adventurer() -> void:
	var dummy := {
		"name": "Debug Hero " + str(GameManager.adventurers.size() + 1),
		"class": _debug_classes()[randi() % _debug_classes().size()],
		"level": 1,
		"status": AdventurerStatus.Status.READY,
		"id": "dbg_" + str(Time.get_ticks_msec())
	}
	# Try DataManager first for a proper generated adventurer
	if DataManager.has_method("generate_adventurer"):
		dummy = DataManager.generate_adventurer()
	GameManager.adventurers.append(dummy)
	GameManager.adventurer_roster_changed.emit()
	print("Added adventurer: ", dummy.get("name", "?"))

func _debug_fill_roster() -> void:
	var slots := GameManager.max_adventurers - GameManager.adventurers.size()
	for i in range(slots):
		_debug_add_adventurer()
	print("Roster filled to max (", GameManager.max_adventurers, ")")

func _debug_clear_roster() -> void:
	GameManager.adventurers.clear()
	GameManager.adventurer_roster_changed.emit()
	print("Roster cleared")

func _debug_refresh_recruits() -> void:
	if GameManager.has_method("refresh_recruitment"):
		GameManager.refresh_recruitment()
		print("Recruitment pool refreshed via GameManager")
	elif DataManager.has_method("generate_daily_recruits"):
		DataManager.generate_daily_recruits()
		print("Recruitment pool refreshed via DataManager")
	else:
		print("No refresh_recruitment() found")

# ============================================================
# TAB 4 — FAILURE STATE TESTING
# ============================================================

func _build_tab_failures(parent: VBoxContainer) -> void:
	_h(parent, "FAILURE STATE TESTING")

	var warn := Label.new()
	warn.text = "These end the run for real: the fall goes into codex.dat and the save moves to fallen_runs/."
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.add_theme_color_override("font_color", Color(1.0, 0.6, 0.1))
	parent.add_child(warn)
	parent.add_child(HSeparator.new())

	_btn_full(parent, "Game Over: Bankruptcy",              _go_bankruptcy)
	_btn_full(parent, "Game Over: Beer Shortage (3 days)",  _go_beer_shortage)
	_btn_full(parent, "Game Over: All Adventurers Dead",    _go_all_dead)
	_btn_full(parent, "Game Over: Direct Generic Trigger",  _go_direct)

	parent.add_child(HSeparator.new())
	_h(parent, "RECOVERY")
	_btn_full(parent, "Full Reset → Day 1 Starting State",  _full_reset)

## Story 13.4 (DG-13): the real path: no gold, the tax due today with the grace at its last day, then the morning's
## tax check (it used to set daily_operating_cost, which nothing reads since Story 4.4).
func _go_bankruptcy() -> void:
	_force_gold(0)
	var cfg: Dictionary = GameManager.tax_config()
	GameManager.tax_due_day = GameManager.current_day
	GameManager.tax_grace_days = maxi(0, int(cfg.grace_days) - 1)
	GameManager.check_tax_deadline()
	print("Bankruptcy scenario triggered")

func _go_beer_shortage() -> void:
	_force_beer(0)
	GameManager.beer_shortage_days = 3
	if GameManager.has_method("check_game_over_conditions"):
		GameManager.check_game_over_conditions()
	elif GameManager.has_method("trigger_game_over"):
		GameManager.trigger_game_over("beer_shortage", "The tavern ran dry for three days. Patrons went elsewhere.")
	print("Beer shortage game over triggered")

func _go_all_dead() -> void:
	GameManager.adventurers.clear()
	GameManager.adventurer_roster_changed.emit()
	if GameManager.has_method("trigger_game_over"):
		GameManager.trigger_game_over("no_adventurers", "Every adventurer under your banner has perished.")
	print("All adventurers killed, game over triggered")

func _go_direct() -> void:
	if GameManager.has_method("trigger_game_over"):
		GameManager.trigger_game_over("test_game_over", "DEBUG: Manual game over trigger.")
	else:
		print("GameManager.trigger_game_over() not found")

func _full_reset() -> void:
	_force_gold(1000)
	_force_beer(10)
	_force_firewood(5)
	_force_fuel(0.5)
	GameManager.beer_shortage_days    = 0
	GameManager.current_day           = 1
	GameManager.daily_operating_cost  = 5
	GameManager.mission_tier_unlocked = 1
	GameManager.adjust_reputation(-GameManager.tavern_reputation)
	GameManager.adjust_guild_reputation(-GameManager.guild_reputation)   # Story 14.8
	GameManager._reset_dialogue_state()   # Den Fa back to early, conversation flags and run counters cleared (Story 10.3)
	GameManager.total_missions_completed = 0
	GameManager.adventurers.clear()
	GameManager.active_missions.clear()
	GameManager.day_changed.emit(1)
	GameManager.adventurer_roster_changed.emit()
	print("Full reset — Day 1 starting state restored")

# ============================================================
# TAB 5 — TAROT (Story 17.1)
# ============================================================

const TAROT_UNLOCKS := preload("res://scripts/tarot/tarot_unlocks.gd")
const TAROT_CARD_SCRIPT := preload("res://scripts/ui/tarot_card.gd")

var _tarot_readout: Label = null
var _tarot_pick: OptionButton = null
var _tarot_unlock_btn: Button = null
var _tarot_locked: Array = []   # the locked cards' ids, in the list's order

## Story 17.1 (DA-12): how many cards are revealed, the locked ones, and a button that unlocks the picked card through
## the game's one path (GameManager.unlock_tarot_card, with no context: a debug unlock has no story line on its page).
func _build_tab_tarot(parent: VBoxContainer) -> void:
	_h(parent, "TAROT CARDS")
	_tarot_readout = Label.new()
	parent.add_child(_tarot_readout)
	_tarot_pick = OptionButton.new()
	_tarot_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_tarot_pick)
	_tarot_unlock_btn = _btn(parent, "Unlock (writes codex.dat)", _debug_tarot_unlock)
	_refresh_tarot_tab()

## A card's line in the list: "XIV Temperance" for a Major Arcana (its numeral), the name alone for a Minor.
static func tarot_label(card: Dictionary) -> String:
	var n = card.get("number")
	var card_name := str(card.get("name", card.get("id", "?")))
	if str(card.get("arcana", "")) == "major" and (n is int or n is float):
		return "%s %s" % [TAROT_CARD_SCRIPT.roman(int(n)), card_name]
	return card_name

## The readout and the list, read again from the deck and codex.dat (when the tab opens, and after an unlock).
func _refresh_tarot_tab() -> void:
	if _tarot_pick == null:
		return
	var deck: Array = DataManager.get_tarot_deck()
	var unlocked: Array = TAROT_UNLOCKS.unlocked_ids(deck, SaveSystem.codex_data)
	_tarot_readout.text = "Revealed: %d / %d" % [unlocked.size(), deck.size()]
	_tarot_pick.clear()
	_tarot_locked.clear()
	for card in deck:
		if card is Dictionary and not unlocked.has(str(card.get("id", ""))):
			_tarot_locked.append(str(card.get("id", "")))
			_tarot_pick.add_item(tarot_label(card))
	_tarot_unlock_btn.disabled = _tarot_locked.is_empty()

func _debug_tarot_unlock() -> void:
	var i := _tarot_pick.selected
	if i < 0 or i >= _tarot_locked.size():
		return
	GameManager.unlock_tarot_card(_tarot_locked[i])
	_refresh_tarot_tab()

# ============================================================
# SHARED HELPERS
# ============================================================

func _find_main_tavern() -> Node:
	## Find main tavern via group. Add to_group("main_tavern") in your tavern scene.
	return get_tree().get_first_node_in_group("main_tavern")

func _h(parent: Node, text: String) -> void:
	var lbl := Label.new()
	lbl.text = text.to_upper()
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", GOLD)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(lbl)

func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## A section's action buttons: consecutive ones share one wrapping row (they used to take a full line each).
func _btn_full(parent: Node, text: String, cb: Callable) -> Button:
	var flow: Node = parent.get_child(parent.get_child_count() - 1) if parent.get_child_count() > 0 else null
	if not (flow is HFlowContainer and flow.has_meta("btn_full")):
		flow = HFlowContainer.new()
		flow.set_meta("btn_full", true)
		parent.add_child(flow)
	return _btn(flow, text, cb)
