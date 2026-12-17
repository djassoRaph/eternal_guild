# morning_briefing.gd — Morning mission report screen
# Shows mission results one at a time with Darkest Dungeon-style reveal
# Story 9.5: the reveal opens on one line before report 1 (the Bard's after a night he played, else the narrator's),
# and on a morning he narrates, a report with a Prior Artifact carries his line (data/reveal/intro_lines.json).
extends CanvasLayer

var reports: Array = []
var current_report_index: int = -1
var is_animating: bool = false

var panel: PanelContainer
var title_label: Label
var mission_name_label: Label
var adventurer_label: Label
var result_label: Label
var details_label: Label
var continue_button: Button
var report_counter: Label
var portrait_socket: TextureRect
var flavor_label: Label
var panel_style: StyleBoxFlat
var _death_pause_active: bool = false
var _flavor_data: Dictionary = {}
var _last_flavor: String = ""
var group_row: HBoxContainer

# Story 9.5: the opening line (R-2, R-4, R-5)
const BARD_RULES := preload("res://scripts/game/bard_rules.gd")
const INTRO_LINES_PATH := "res://data/reveal/intro_lines.json"
const DIALOGUE_BOX_PATH := "res://scripts/ui/dialogue_box.gd"   # speakers.json's reader (the Bard's name, colour, portrait)
const BARD_COLOUR := "#5c3458"     # speakers.json's, when it has none
const PANEL_MIN := Vector2(600, 400)   # a report's panel; the opening line's hugs its line (2026-12-17: it sat two-thirds empty)
const SOCKET_SIZE := Vector2(96, 96)   # a report's portrait; the Bard's drawn face takes its own size (256 px, pixel for pixel)
const NAME_LIGHTEN := 0.45         # his colour lifted for the dark panel (#5c3458 is ~1.9:1 on it); the hue stays
const INTRO_INK := Color(0.92, 0.87, 0.76)
const FLAVOR_INK := Color(0.6, 0.58, 0.5)
const MISSION_INK := Color(0.85, 0.85, 0.8)
const INTRO_GUARD_MS := 300        # report 1 ignores presses this long after the opening (one press never skips two)
const ARTIFACT_PREFIX := "The Bard: "
const LISTEN_RULES := preload("res://scripts/game/listen_rules.gd")   # 2026-11-30: a listener's return (Listen for work)
const ENEMY_RULES := preload("res://scripts/game/enemy_rules.gd")     # Story 6.11: the enemy a solo job met
const LISTEN_INK := Color(0.85, 0.72, 0.40)
static var _last_intro := {}       # pool -> the last line it gave (a new briefing every morning: remembered here)
static var _last_artifact := ""
var intro_lines_path := INTRO_LINES_PATH   # the suite points it at a fixture
var _intro_lines: Dictionary = {}
var _narrated := false             # this morning is the Bard's (taken from GameManager in show_reports)
var _intro_mode := false           # the opening line is on the panel
var _guard_until_ms := 0
var _beat_opened := false          # Story 24.3: "open" was sent (so one "close" follows, aborted or not)
var _beat_closed := false

func _ready():
	layer = 100
	add_to_group("morning_briefing")   # Story 13.4: a fall's screen waits until the briefing closes
	_build_ui()


const SCENE_PATH := "res://scenes/ui/MorningBriefing.tscn"

## Show the pending morning reports (the one way in: the bedroom's morning; K-10, 2026-11-01: always on waking). The
## reports are taken from GameManager; without the scene they go to the event log. The briefing, or null.
static func present(tree: SceneTree) -> Node:
	var gm := tree.root.get_node_or_null("GameManager")
	if gm == null:
		return null
	var scene = load(SCENE_PATH)
	if scene is PackedScene:
		var briefing = (scene as PackedScene).instantiate()
		tree.root.add_child(briefing)
		briefing.show_reports(gm.get_and_clear_pending_reports())
		return briefing
	for report in gm.get_and_clear_pending_reports():
		gm.log_message("REPORT: " + str(report.get("mission_name", "?")) + (" — SUCCESS" if report.get("success") else " — FAILED"))
	return null

func _build_ui():
	"""Build the morning briefing UI programmatically"""
	var overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.85)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = PANEL_MIN

	panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.11, 0.1, 1.0)
	panel_style.border_color = Color(0.8, 0.65, 0.3, 0.6)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	title_label = Label.new()
	title_label.text = "MORNING BRIEFING"
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", Color(0.9, 0.75, 0.4))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_label)

	vbox.add_child(HSeparator.new())

	portrait_socket = TextureRect.new()
	portrait_socket.custom_minimum_size = SOCKET_SIZE
	portrait_socket.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_socket.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_socket.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(portrait_socket)

	group_row = HBoxContainer.new()
	group_row.alignment = BoxContainer.ALIGNMENT_CENTER
	group_row.add_theme_constant_override("separation", 16)
	group_row.visible = false
	vbox.add_child(group_row)

	mission_name_label = Label.new()
	mission_name_label.text = ""
	mission_name_label.add_theme_font_size_override("font_size", 18)
	mission_name_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.8))
	mission_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(mission_name_label)

	adventurer_label = Label.new()
	adventurer_label.text = ""
	adventurer_label.add_theme_font_size_override("font_size", 14)
	adventurer_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	adventurer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(adventurer_label)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	vbox.add_child(spacer)

	result_label = Label.new()
	result_label.text = ""
	result_label.add_theme_font_size_override("font_size", 28)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(result_label)

	details_label = Label.new()
	details_label.text = ""
	details_label.add_theme_font_size_override("font_size", 14)
	details_label.add_theme_color_override("font_color", Color(0.75, 0.75, 0.7))
	details_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(details_label)

	flavor_label = Label.new()
	flavor_label.add_theme_font_size_override("font_size", 13)
	flavor_label.add_theme_color_override("font_color", Color(0.6, 0.58, 0.5))
	flavor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flavor_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(flavor_label)

	var spacer2 = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(spacer2)

	report_counter = Label.new()
	report_counter.text = ""
	report_counter.add_theme_font_size_override("font_size", 12)
	report_counter.add_theme_color_override("font_color", Color(0.5, 0.5, 0.45))
	report_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(report_counter)

	continue_button = Button.new()
	continue_button.text = "Continue"
	continue_button.custom_minimum_size = Vector2(200, 40)
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.pressed.connect(_on_continue_pressed)
	vbox.add_child(continue_button)


func show_reports(mission_reports: Array):
	"""Called by bedroom_popup to start the briefing sequence"""
	reports = mission_reports
	current_report_index = -1
	# Story 9.5 (R-2): the narration is taken whatever the morning holds; a quiet morning shows nothing at all
	_narrated = GameManager.take_bard_narration() if GameManager.has_method("take_bard_narration") else false

	if reports.size() == 0:
		queue_free()   # Story 3.7: no phase here (the day clock sends "day" at 9:00; the briefing only holds it)
		return

	_beat("open", {"count": reports.size()})   # Story 24.3: before the opening line (it plays over the reveal's music)
	title_label.text = "MORNING BRIEFING — Day " + str(GameManager.get_day())
	_show_intro()


## Story 9.5 (R-4): the opening line before report 1. After a night the Bard played, his line (by the run's stage, or his
## loss line when someone died) under his name in his colour, his portrait once its file exists; on any other morning
## the narrator's line, no name. The panel shows only the line and Continue.
func _show_intro() -> void:
	var lines := _intro_data()
	var state := str(GameManager.get("den_fa_state")) if GameManager.get("den_fa_state") != null else "early"
	var has_death := _has_death()
	var pool := BARD_RULES.intro_pool(lines, _narrated, state, has_death)
	var warn: Array = []
	var pick: Dictionary = BARD_RULES.intro_line(lines, _narrated, state, has_death, GameManager.get_day(), randf(),
		str(_last_intro.get(pool, "")), warn)
	if not lines.has("_unreadable"):   # Epic 9 review (9.5 AC 1): an unreadable file is warned about once, by _intro_data
		for w in warn:
			push_warning(w)
	# review P16: remembered under the pool asked for (what the next morning reads) and the one that answered
	_last_intro[pool] = str(pick.template)
	_last_intro[str(pick.pool)] = str(pick.template)
	_intro_mode = true
	_death_pause_active = false
	panel.custom_minimum_size = Vector2(PANEL_MIN.x, 0.0)   # the title, the line, Continue: no empty floor under them
	for n in [group_row, adventurer_label, result_label, details_label, report_counter, mission_name_label, portrait_socket]:
		n.visible = false
	if str(pick.speaker) == "bard":
		var who := _bard_speaker()
		mission_name_label.text = str(who.get("name", "The Bard"))
		mission_name_label.add_theme_color_override("font_color", _bard_ink(who))
		mission_name_label.visible = true
		var portrait := str(who.get("portrait", ""))
		if portrait != "" and ResourceLoader.exists(portrait):
			portrait_socket.texture = load(portrait)
			if portrait_socket.texture != null:
				portrait_socket.custom_minimum_size = portrait_socket.texture.get_size()
			portrait_socket.modulate = Color(1, 1, 1, 1)
			portrait_socket.visible = true
	flavor_label.text = str(pick.line)
	flavor_label.add_theme_font_size_override("font_size", 20)
	flavor_label.add_theme_color_override("font_color", INTRO_INK)
	panel_style.border_color = Color(0.85, 0.68, 0.35, 0.7)
	panel_style.bg_color = Color(0.14, 0.12, 0.10, 1.0)
	continue_button.text = "Continue"
	continue_button.visible = true
	continue_button.modulate.a = 1.0


## The panel back to a report's look after the opening line (each report then sets its own portrait or group row).
func _restore_report_look() -> void:
	for n in [mission_name_label, adventurer_label, result_label, details_label, report_counter]:
		n.visible = true
	panel.custom_minimum_size = PANEL_MIN
	portrait_socket.custom_minimum_size = SOCKET_SIZE
	mission_name_label.add_theme_color_override("font_color", MISSION_INK)
	flavor_label.add_theme_font_size_override("font_size", 13)
	flavor_label.add_theme_color_override("font_color", FLAVOR_INK)


## Any report of this morning with a death (a solo one not alive, a party one with a casualty or a dead member).
func _has_death() -> bool:
	for r in reports:
		if not r is Dictionary:
			continue
		if str(r.get("type", "solo")) == "solo":
			if r.get("alive", true) == false:
				return true
		else:
			var cas = r.get("casualties", [])
			if cas is Array and not (cas as Array).is_empty():
				return true
			for m in r.get("members", []):
				if m is Dictionary and str(m.get("fate", "")) == "dead":
					return true
	return false


## intro_lines.json, read once per briefing; missing or broken: {} (bard_rules falls back to its built-in line) and one
## warning.
func _intro_data() -> Dictionary:
	if _intro_lines.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(intro_lines_path)) if FileAccess.file_exists(intro_lines_path) else null
		if data is Dictionary:
			_intro_lines = data
		else:
			push_warning("[MorningBriefing] fallback: %s is missing or broken; the built-in opening line" % intro_lines_path)
			_intro_lines = {"_unreadable": true}
	return _intro_lines


func _bard_speaker() -> Dictionary:
	var db = load(DIALOGUE_BOX_PATH)
	var all = db.speakers() if db != null else {}
	var who = all.get("bard", {}) if all is Dictionary else {}
	return who if who is Dictionary else {}


func _bard_ink(who: Dictionary) -> Color:
	return Color.html(str(who.get("colour", BARD_COLOUR))).lightened(NAME_LIGHTEN)


func _show_next_report():
	"""Advance to the next report"""
	current_report_index += 1

	if current_report_index >= reports.size():
		GameManager.log_message("Morning briefing complete. Time to manage the guild.")
		_beat("close", {"aborted": false})   # Story 24.3
		queue_free()   # Story 3.7: the clock runs on from 6:00 now; it sends "day" at 9:00
		return

	var report = reports[current_report_index]
	_display_report(report)


func _display_report(report: Dictionary):
	"""Show a single mission report"""
	_restore_report_look()
	mission_name_label.text = "" + report.get("mission_name", "Unknown Mission")
	if str(report.get("type", "")) == LISTEN_RULES.KIND:   # 2026-11-30: a listener back from a town, no dice
		_show_listen(report)
		_report_footer("returned")
		return

	# Portrait + fate-based tone (Story 7.2) — solo only; party is the group panel (7.4)
	var fate := "returned"
	if report.get("type", "solo") == "solo":
		var alive: bool = report.get("alive", true)
		var injured: bool = report.get("injured", false)
		fate = "dead" if not alive else ("wounded" if injured else "returned")
		_apply_fate(report, fate)
		var met = report.get("enemy_line", "")   # Story 6.11: the enemy's line, instead of the class's
		if met is String and met != "":
			flavor_label.text = met
	else:
		fate = _apply_group(report)

	# Story 9.5 (R-5): on a morning the Bard narrates, a Prior Artifact's panel carries his line instead of the flavor one
	var found = report.get("loot", null)
	if _narrated and found is Dictionary and str(found.get("tier", "")) == "artifact":
		var said := BARD_RULES.artifact_line(_intro_data(), str(found.get("id", "")), str(found.get("name", "")), randf(), _last_artifact)
		if said != "":
			_last_artifact = said
			var art = _intro_data().get("artifact")   # review P17: intro_lines.json artifact.prefix, else ARTIFACT_PREFIX
			flavor_label.text = str(art.get("prefix", ARTIFACT_PREFIX) if art is Dictionary else ARTIFACT_PREFIX) + said
			flavor_label.add_theme_color_override("font_color", _bard_ink(_bard_speaker()))

	if report.type == "solo":
		adventurer_label.text = report.get("adventurer_name", "?") + " (" + report.get("adventurer_class", "?") + ")"
	else:
		var members = report.get("party_members", [])
		adventurer_label.text = "Party of " + str(report.get("party_size", 0)) + ": " + ", ".join(members)

	if report.success:
		result_label.text = "MISSION SUCCESSFUL"
		result_label.add_theme_color_override("font_color", Color(0.3, 0.85, 0.4))

		# Epic 12 fix: this used to show the mission's config reward *range*, not what was
		# actually rolled and paid out.
		var reward: int = int(report.get("reward", 0))
		details_label.text = "Reward earned: " + str(reward) + " gold"

		# Loot (Epic 12) — only equipment/artifact tiers get a line; gold-tier loot already
		# folded silently into `reward` above, per 01_VISION.md's terse "who came back" framing.
		var loot = report.get("loot", null)
		if loot != null:
			details_label.text += "\n· found: " + str(loot.get("name", "something"))

		details_label.text += "\nRoll: " + str(report.roll) + " vs " + str(report.success_chance) + "% chance"
	else:
		result_label.text = "MISSION FAILED"
		result_label.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))

		details_label.text = "Roll: " + str(report.roll) + " vs " + str(report.success_chance) + "% chance"

		if report.type == "party":
			var casualties = report.get("casualties", [])
			var injured_list = report.get("injured", [])
			if casualties.size() > 0:
				details_label.text += "\nLost: " + ", ".join(casualties)
			if injured_list.size() > 0:
				details_label.text += "\nInjured: " + ", ".join(injured_list)
		else:
			if not report.get("alive", true):
				details_label.text += "\n" + report.get("adventurer_name", "They") + " did not return."
			elif report.get("injured", false):
				details_label.text += "\n" + report.get("adventurer_name", "They") + " returned injured."
			elif report.get("enemy") is Dictionary:   # Story 6.11: sick, or robbed
				var rest: String = ENEMY_RULES.rest_line(str(report.enemy.get("does", "")), report.get("adventurer_name", "They"),
					int(DataManager.enemies.get("sick_days", ENEMY_RULES.SICK_DAYS_DEFAULT)))
				if rest != "":
					details_label.text += "\n" + rest

	_report_footer(fate)


## 2026-11-30, Listen for work: a listener's return. No roll and no pay: their portrait as come home, how many leads they
## heard of and where (listen_rules.gd words, DRAFT).
func _show_listen(report: Dictionary) -> void:
	_apply_fate(report, "returned")
	flavor_label.text = ""   # the class's flavor lines are about a contract's fight, not a night in a tavern
	adventurer_label.text = str(report.get("adventurer_name", "?")) + " (" + str(report.get("adventurer_class", "?")) + ")"
	var names: Array = report.get("leads") if report.get("leads") is Array else []
	result_label.text = LISTEN_RULES.reveal_result(names.size())
	result_label.add_theme_color_override("font_color", LISTEN_INK)
	details_label.text = LISTEN_RULES.reveal_details(str(report.get("place", "the town")), names)


## The report's counter and its button: "Next Report →" or "Begin the Day", held back by the death pause (Story 7.3)
## when `fate` is "dead". (2026-11-30: moved out of _display_report, so a listener's report ends the same way.)
func _report_footer(fate: String) -> void:
	var shown: Dictionary = reports[current_report_index] if current_report_index >= 0 and current_report_index < reports.size() else {}
	_beat("report", {"index": current_report_index, "type": str(shown.get("type", "solo")), "fate": fate,
		"success": shown.get("success", false) == true})   # Story 24.3: every report ends here
	report_counter.text = "Report " + str(current_report_index + 1) + " of " + str(reports.size())

	if current_report_index < reports.size() - 1:
		continue_button.text = "Next Report →"
	else:
		continue_button.text = "Begin the Day"

	# Death beat — forced pause before the advance button appears (Story 7.3)
	if fate == "dead":
		_begin_death_pause()
	else:
		_death_pause_active = false
		continue_button.visible = true
		continue_button.modulate.a = 1.0


func _apply_fate(report: Dictionary, fate: String) -> void:
	"""Story 7.2 — portrait (emotional state), panel tone (warm/muted/still), and a flavor line."""
	portrait_socket.visible = true
	if group_row:
		group_row.visible = false
	var cls: String = report.get("adventurer_class", "")
	var state := "" if fate == "returned" else fate
	portrait_socket.texture = PortraitSocket.resolve_texture({
		"portrait": report.get("portrait", ""),
		"face": report.get("face", ""),
		"class": cls,
		"id": report.get("adventurer_id", "")
	}, state)
	match fate:
		"dead":
			panel_style.border_color = Color(0.35, 0.33, 0.33, 0.85)
			panel_style.bg_color = Color(0.08, 0.08, 0.09, 1.0)
			portrait_socket.modulate = Color(0.55, 0.55, 0.6, 1.0)  # still, desaturated
		"wounded":
			panel_style.border_color = Color(0.72, 0.45, 0.3, 0.75)
			panel_style.bg_color = Color(0.13, 0.11, 0.10, 1.0)
			portrait_socket.modulate = Color(0.9, 0.85, 0.82, 1.0)
		_:
			panel_style.border_color = Color(0.85, 0.68, 0.35, 0.7)  # warm
			panel_style.bg_color = Color(0.14, 0.12, 0.10, 1.0)
			portrait_socket.modulate = Color(1, 1, 1, 1)
	flavor_label.text = _flavor_line(cls, fate)

func _apply_group(report: Dictionary) -> String:
	"""Story 7.4 — side-by-side member portraits, party tone, shared flavor, Connection flag."""
	portrait_socket.visible = false
	group_row.visible = true
	for c in group_row.get_children():
		c.queue_free()

	var members: Array = report.get("members", [])
	var any_dead := false
	var any_wounded := false
	var majors_survived := 0
	for m in members:
		var m_fate: String = m.get("fate", "returned")
		if m_fate == "dead":
			any_dead = true
		elif m_fate == "wounded":
			any_wounded = true
		if m_fate != "dead" and str(m.get("tarot_card", "")).begins_with("major_"):
			majors_survived += 1
		group_row.add_child(_make_member_tile(m))

	var party_fate := "dead" if any_dead else ("wounded" if any_wounded else "returned")
	match party_fate:
		"dead":
			panel_style.border_color = Color(0.35, 0.33, 0.33, 0.85)
			panel_style.bg_color = Color(0.08, 0.08, 0.09, 1.0)
		"wounded":
			panel_style.border_color = Color(0.72, 0.45, 0.3, 0.75)
			panel_style.bg_color = Color(0.13, 0.11, 0.10, 1.0)
		_:
			panel_style.border_color = Color(0.85, 0.68, 0.35, 0.7)
			panel_style.bg_color = Color(0.14, 0.12, 0.10, 1.0)

	var flavor := _flavor_line("", party_fate)
	if majors_survived >= 2:
		flavor += "   ✦ A bond was forged."
		# Connection → codex.dat is the patch point for Epic 18 (codex.dat not built yet)
		print("[Reveal] Connection forged between %d Major Arcana (codex patch point)" % majors_survived)
	flavor_label.text = flavor
	return party_fate

func _make_member_tile(m: Dictionary) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(72, 72)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var m_fate: String = m.get("fate", "returned")
	pic.texture = PortraitSocket.resolve_texture(m, "" if m_fate == "returned" else m_fate)
	if m_fate == "dead":
		pic.modulate = Color(0.55, 0.55, 0.6, 1.0)  # still / desaturated
	elif m_fate == "wounded":
		pic.modulate = Color(0.9, 0.85, 0.82, 1.0)
	vb.add_child(pic)
	var nm := Label.new()
	nm.text = str(m.get("name", "?"))
	nm.add_theme_font_size_override("font_size", 12)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	return vb

func _flavor_line(cls: String, fate: String) -> String:
	"""Story 7.6 — data-driven (class, outcome) flavor: ≥3 variants, no immediate repeat, safe fallback."""
	if _flavor_data.is_empty():
		_load_flavor_data()
	var by_class: Dictionary = _flavor_data.get("lines", {})
	var variants: Array = by_class.get(cls.to_lower(), {}).get(fate, [])
	if variants.is_empty():
		variants = _flavor_data.get("fallback", {}).get(fate, [])
	if variants.is_empty():
		push_warning("[RevealSequencer] no flavor line for (%s, %s), using fallback" % [cls, fate])
		return "..."
	var choice: String = variants[randi() % variants.size()]
	if variants.size() >= 3:
		var guard := 0
		while choice == _last_flavor and guard < 6:
			choice = variants[randi() % variants.size()]
			guard += 1
	_last_flavor = choice
	return choice

func _load_flavor_data():
	var path := "res://data/reveal/flavor_lines.json"
	if not FileAccess.file_exists(path):
		_flavor_data = {"lines": {}, "fallback": {}}
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_flavor_data = {"lines": {}, "fallback": {}}
		return
	var data = JSON.parse_string(f.get_as_text())
	_flavor_data = data if data is Dictionary else {"lines": {}, "fallback": {}}

func _begin_death_pause() -> void:
	"""Story 7.3 — hide the advance button, hold for reveal_death_pause_seconds, then fade it in.
	Runs independently per death panel. Input is ignored while _death_pause_active."""
	_death_pause_active = true
	continue_button.visible = false
	continue_button.modulate.a = 0.0
	var dur := float(DataManager.get_config("reveal_death_pause_seconds", 2.0))
	await get_tree().create_timer(dur).timeout
	if not is_instance_valid(continue_button):
		return
	_death_pause_active = false
	continue_button.visible = true
	var t := create_tween()
	t.tween_property(continue_button, "modulate:a", 1.0, 0.4)

func _on_continue_pressed():
	"""Player acknowledges this report"""
	if _death_pause_active:
		return  # forced pause — input silently ignored (Story 7.3)
	if _intro_mode:   # Story 9.5: the opening line gives way to report 1, which ignores presses for INTRO_GUARD_MS
		_intro_mode = false
		_guard_until_ms = Time.get_ticks_msec() + INTRO_GUARD_MS
		_show_next_report()
		return
	if Time.get_ticks_msec() < _guard_until_ms:
		return
	_show_next_report()


func _input(event):
	"""Allow spacebar/enter to advance (a press, not a held key's repeats: Epic 16 review P1)"""
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_E]:
			_on_continue_pressed()
			get_viewport().set_input_as_handled()


## Story 24.3 (RV-1): an opened briefing that leaves unfinished still ends its beats ("close" {aborted: true}).
func _exit_tree() -> void:
	_beat("close", {"aborted": true})


## Story 24.3 (RV-1): the reveal's beats on GameBus, facts only (AudioDirector turns them into sound). One "open", one
## "close" after it (never one without the other).
func _beat(beat: String, detail: Dictionary) -> void:
	if beat == "open":
		_beat_opened = true
	elif beat == "close":
		if _beat_closed or not _beat_opened:
			return
		_beat_closed = true
	elif not _beat_opened or _beat_closed:
		return
	GameBus.reveal_beat.emit(beat, detail)
