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
var _tab_names: Array = ["State", "Economy", "Missions", "NPCs", "Failures"]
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

# ============================================================
# UI CONSTRUCTION
# ============================================================

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left   = 15
	_panel.offset_top    = 15
	_panel.offset_right  = -15
	_panel.offset_bottom = -15
	add_child(_panel)

	var root_vbox := VBoxContainer.new()
	_panel.add_child(root_vbox)

	# --- Header ---
	var header := Label.new()
	header.text = "ETERNAL GUILD — DEBUG PANEL       [F12 closes]"
	header.add_theme_font_size_override("font_size", 14)
	root_vbox.add_child(header)
	root_vbox.add_child(HSeparator.new())

	# --- Tab bar ---
	var tab_row := HBoxContainer.new()
	root_vbox.add_child(tab_row)
	for i in range(_tab_names.size()):
		var btn := Button.new()
		btn.text = _tab_names[i]
		btn.pressed.connect(_switch_tab.bind(i))
		tab_row.add_child(btn)
	root_vbox.add_child(HSeparator.new())

	# --- Scrollable content area ---
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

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

func _switch_tab(index: int) -> void:
	_current_tab = index
	for i in range(_content_stack.size()):
		_content_stack[i].visible = (i == index)
	if index == 0:
		_refresh_state_tab()

# ============================================================
# TAB 0 — STATE INSPECTOR
# ============================================================

func _build_tab_state(parent: VBoxContainer) -> void:
	_h(parent, "LIVE GAME STATE")

	var keys := [
		"gold", "beer", "firewood", "fuel",
		"day", "clock", "tax_due_day", "tax", "disturbance", "demo_ending", "bard",
		"adventurers_count", "active_missions_count",
		"tier_unlocked", "reputation",
		"beer_shortage_days", "total_missions_completed"
	]
	for key in keys:
		var lbl := Label.new()
		lbl.text = key + ": ..."
		lbl.add_theme_font_size_override("font_size", 12)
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
	_sl("demo_ending",             demo_ending_line(gm.demo_ending, gm.demo_ending_config(), gm.tavern_reputation, gm.taxes_paid_count))   # Story 10.7
	_sl("bard",                    bard_line(gm.bard_visit, gm.bard_last_visit_day))   # Epic 9
	_sl("adventurers_count",       str(gm.adventurers.size()) + " / " + str(gm.max_adventurers))
	_sl("active_missions_count",   str(gm.active_missions.size()) + " active")
	_sl("tier_unlocked",           "Tier " + str(gm.mission_tier_unlocked))
	_sl("reputation",              str(gm.tavern_reputation))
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
	var gold_row := HBoxContainer.new()
	parent.add_child(gold_row)
	_btn(gold_row, "+100",    func(): GameManager.add_gold(100))
	_btn(gold_row, "+500",    func(): GameManager.add_gold(500))
	_btn(gold_row, "+1000",   func(): GameManager.add_gold(1000))
	_btn(gold_row, "Bankrupt",func(): _force_gold(0))
	_btn(gold_row, "Set 50g", func(): _force_gold(50))

	_h(parent, "BEER")
	var beer_row := HBoxContainer.new()
	parent.add_child(beer_row)
	_btn(beer_row, "+5 kegs",   func(): GameManager.add_beer(5))
	_btn(beer_row, "+20 kegs",  func(): GameManager.add_beer(20))
	_btn(beer_row, "Empty",     func(): _force_beer(0))
	_btn(beer_row, "Fill (50)", func(): GameManager.add_beer(50))

	_h(parent, "FIREWOOD & FUEL")
	var fire_row := HBoxContainer.new()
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

	parent.add_child(HSeparator.new())
	_h(parent, "DAY CLOCK (Story 3.7: forward only; the panel holds the clock while open)")
	var clock_row := HBoxContainer.new()
	parent.add_child(clock_row)
	for hm in [[9, 0], [17, 0], [19, 0], [20, 0], [22, 59], [23, 59], [24, 59], [25, 58]]:
		var minutes: float = float(hm[0]) * 60.0 + float(hm[1])
		_btn(clock_row, "%d:%02d" % [int(hm[0]) % 24, int(hm[1])], func(): _debug_clock_jump(minutes))
	var speed_row := HBoxContainer.new()
	parent.add_child(speed_row)
	for s in [1.0, 10.0, 60.0]:
		_btn(speed_row, "Speed x%d" % int(s), func(): _debug_clock_speed(s))

	parent.add_child(HSeparator.new())
	_h(parent, "JUMP TO DAY")
	var day_row := HBoxContainer.new()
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
	var tier_row := HBoxContainer.new()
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
		GameManager.adjust_reputation(50 - GameManager.tavern_reputation)  # the authority: Den Fa's state follows (Story 10.3)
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
	var tier_row := HBoxContainer.new()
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
	var spawn_row := HBoxContainer.new()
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
		var row := HBoxContainer.new()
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
	var bard_row := HBoxContainer.new()
	parent.add_child(bard_row)
	_btn(bard_row, "Call him now", func(): _debug_bard_call(false))
	_btn(bard_row, "Call him + a quest lead", func(): _debug_bard_call(true))
	var bard_row2 := HBoxContainer.new()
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
	GameManager._reset_dialogue_state()   # Den Fa back to early, conversation flags and run counters cleared (Story 10.3)
	GameManager.total_missions_completed = 0
	GameManager.adventurers.clear()
	GameManager.active_missions.clear()
	GameManager.day_changed.emit(1)
	GameManager.adventurer_roster_changed.emit()
	print("Full reset — Day 1 starting state restored")

# ============================================================
# SHARED HELPERS
# ============================================================

func _find_main_tavern() -> Node:
	## Find main tavern via group. Add to_group("main_tavern") in your tavern scene.
	return get_tree().get_first_node_in_group("main_tavern")

func _h(parent: Node, text: String) -> void:
	var lbl := Label.new()
	lbl.text = "— " + text + " —"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.5))
	parent.add_child(lbl)

func _btn(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _btn_full(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
