# tutorial_director.gd — the hall's tutorial director (Story 5.1, AC 3-6; Stories 5.2, 5.4 and 5.5; Epic 5 decisions
# TU-1, TU-3, TU-4, TU-5, TU-7, TU-8).
#
# A per-scene Node in group "tutorial" (UI nodes are not singletons): main_tavern.gd adds it at the end of its _ready,
# after Story 10.1's StoryPanels. With no tutorial this run (GameManager.tutorial_current_step() == "") it does nothing.
# It runs the run's current step when the step's kind is one it knows; 5.1 knows "discovery", 5.2 "serve", 5.4 "recruit",
# 5.5 "dispatch", 5.3 "reveal":
# - discovery: the day clock is held from the start (the director joins day_clock.gd's HOLD_GROUP; hold_reason names
#   it), so no guest walks in (PatronSpawner.can_spawn_patron refuses while the clock isn't running) and the day waits.
#   The opening: while the run's opening panel (a run_start panel StoryPanels.why_not lets open, or open now) is due,
#   it waits; after game_config tutorial_run_start_wait_seconds of a free screen it starts anyway. The stops, in order
#   (tutorial_paths.json): the card (tutorial_card.gd) says what to do, a floor rune ring (the hall's FloorRuneCue)
#   stands at the stop, dark while the hall's own E ring there is lit (the stop's `zone`). Within `radius` m (flat) of
#   the stop, with the screen free, its story panel plays (StoryPanels.play); its `finished` notes the stop
#   (GameManager.tutorial_note). A panel already seen this run notes it at once; one that can't show (off, unknown,
#   refused) puts the stop's fallback_text in the card for tutorial_card_closing_seconds, then notes it. The last stop
#   noted: the step done (GameManager.tutorial_step_done), the hold left, the first guest let in once (the spawner's
#   spawn_patron, when can_spawn_patron agrees), the step's closing line. A resume (Continue) starts at the first stop
#   not yet noted.
# - serve (Story 5.2, SV-1..SV-5): the clock runs. No guest in yet: the card's waiting line. A guest in (group
#   patrons): the card and its objective ("{n}/{count}"), and an arrow (a Label3D glyph, a child of the guest, so it
#   leaves with them) over the guest to serve: the first one, then the nearest waiting one, while that one is unserved.
#   The player's drinks (EconomyBus.drink_served "player"; the Bartender's are his) are recorded in tutorial.served
#   whenever the tutorial is on (TU-7: a drink before the gate counts when it opens; a Continue keeps the count). Beer
#   at 0: the no-beer card and a ring on the bar. At the count: the step done, the arrow gone, the closing line with a
#   ring at the fireplace for the closing seconds. The bar can't earn (no beer, less gold than a pint): the gate is
#   skipped, its line in the card: never a soft-lock.
# - recruit (Story 5.4, RC-1..RC-6): the guild already has someone (hired during the earlier steps: the director notes
#   every hire in tutorial.hired whenever the tutorial is on): done at once. Else today's pool is made (ensure_hire_pool,
#   as the desk would) and the card says: someone can be hired (its card, a ring at the hire desk), no one affordable
#   (cant_afford, no ring), or no one today (no_applicants, no ring). Gold, roster or pool changes re-check it; gold
#   that comes the same day gives the affordable objective and the ring. Each new morning (day_changed) the card again,
#   its right variant, once the screen is free (the briefing gone). Any hire (AdventurerBus.adventurer_hired): the step
#   done, the ring gone, the closing line (closing_seated in 28.1's hall, group hall_presence). Nothing blocks the day.
#   The hire desk asks hire_note for its applicants: a note on one of them, chosen when the desk opens, kept until it
#   closes (recruitment_popup.gd's _applicant_column).
# - dispatch (Story 5.5, SO-1..SO-5): a contract already sent while the tutorial was on (the director notes every
#   contract's dispatch in tutorial.dispatched; an errand, Listen for work, is none), or someone out on a contract: done
#   at once. Else the card says: send someone (its card, a ring at the notice board), no one ready (the waiting
#   objective, no ring), or no open contract on the map and none posted on open (the empty board's objective, no ring);
#   roster and mission changes re-check it, and each new morning shows it again once the screen is free. While the World
#   Map is open (group mission_board) and someone can be sent: callouts (tutorial_callouts.gd) on a layer of their own,
#   the board's child, at the rects its tutorial_anchors() reports every frame: the location until a contract's scroll
#   opens, then the contract and its Send button. A contract sent (AdventurerBus.mission_dispatched): the step done,
#   the ring and the callouts gone, the closing line (shown once the board is closed). Nothing blocks the day.
# - reveal (Story 5.3, RG-1..RG-6): no card, no ring; nothing blocks the day. The first morning briefing (group
#   morning_briefing) with a contract's report (a listener's return is none) carries the notes: on its beats
#   (GameBus.reveal_beat, 24.3) a callouts layer (tutorial_callouts.gd, layer 103) as the briefing's child: on "open" the
#   pre-line on its panel; on the first contract report the item callouts (the portrait or a party's group row, the
#   outcome, the loot when it found some, the flavor line) for tutorial_callout_seconds; on a death the death line, by
#   where the advance button comes back; on the last report the final line by the button, once the item callouts are
#   gone and the button shows. Each beat clears the last one's notes. "close" once a contract report showed: the step
#   done (a close before one: the step waits for the next briefing). The briefing's keys and clicks stay its own.
# - A step's closing line shows first; a next step "started" meanwhile begins when it ends (5.4's recruit after 5.2).
# - The card shows only while the screen is free (StoryPanels.screen_free: no panel, conversation, briefing, modal).
# - F12 (Story 5.6): a step skipped while it runs lets go (the hold left, the ring and the arrow gone, the card hidden);
#   a step "started" while nothing runs (F12's restart) is picked up where the clock is (GameBus.tutorial_step_changed).
# day_end_block() is the Sleep block's text for the current step (the bedroom's sleep_block asks it, Story 5.2).
# It takes no input and names no absolute node path (NFR-9). Pure rules: tutorial_rules.gd. No class_name: loaded by path.
extends Node

const RULES := preload("res://scripts/tutorial/tutorial_rules.gd")
const STORY_PANELS := preload("res://scripts/narrative/story_panels.gd")
const CARD := preload("res://scripts/ui/tutorial_card.gd")
const BEACON := preload("res://scenes/game/FloorRuneCue.tscn")
const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")
const DAY_CLOCK := preload("res://scripts/game/day_clock.gd")
const CALLOUTS := preload("res://scripts/ui/tutorial_callouts.gd")
const LISTEN_RULES := preload("res://scripts/game/listen_rules.gd")
const KNOWN_KINDS := ["discovery", "serve", "recruit", "dispatch", "reveal"]
## The World Map's callouts (Story 5.5, SO-3): over the board's own layer (105), under the dialogue box (110).
const CALLOUT_LAYER := 106
## The morning reveal's notes (Story 5.3, RG-2): over the briefing (its layer 100), as its child.
const REVEAL_LAYER := 103
## morning_briefing.gd's panel: its vbox's separation and its margin (px), where the hidden advance button comes back.
const BRIEFING_SEPARATION := 16.0
const BRIEFING_MARGIN := 24.0
const DEFAULT_CLOSING_SECONDS := 6.0
const DEFAULT_WAIT_SECONDS := 5.0
## The serve gate's arrow (TU-5 c; TU-11: a glyph, a placeholder) over the guest to serve.
const ARROW_TEXT := "▼"
const ARROW_HEIGHT := 2.5       # m above the guest's origin (the floor): over a standing head and a chair's beer emote
const ARROW_BOB := 0.08         # m up and down, as the beer emote bobs
const ARROW_OVER_EMOTE := 0.55  # m from a showing beer emote's centre (its radius 0.29, the triangle's half 0.15, a gap): a
								# bar stool lifts the guest 0.27 m and the emote up to 2.34 m (Stage D, 2026-12-10)

## "idle" (nothing to run, or done), "opening", "discovery", "panel" (a stop's panel open), "serve" (the serve gate),
## "recruit" (the recruit gate), "dispatch" (the dispatch gate), "closing" (a line in the card).
var state := "idle"
var card = null
var beacon: Node3D = null
## The serve gate's arrow (a child of the guest it points at), or null.
var arrow: Label3D = null
## The step this director runs ({} = none).
var step: Dictionary = {}

var _stop: Dictionary = {}
var _ring: Dictionary = {}       # the spot the beacon stands on ({} = none)
var _overlay: Node = null
var _opening_free := 0.0
var _closing_left := 0.0
var _closing_stop := ""       # the stop a fallback line notes when it ends ("" = the step's closing line)
var _closing_ring := false    # the closing line has its own ring (the serve gate's fireplace)
var _beacon_zone: Area3D = null
var _serve_mode := ""         # the serve gate's card: "waiting", "serve", "no_beer"
var _words: Array = []        # the card's words now (written only when they change)
var _ending := false          # ending its own step: its own "done"/"skipped" is no let-go; the next "started" waits
var _queued := ""             # a step "started" while a step's closing line shows
var _recruit_mode := ""       # the recruit card: "hire", "affordable", "cant_afford", "no_applicants" ("" none yet)
var _recheck := false         # a gate's state changed (gold, the roster, the pool, the missions): check again next tick
var _fresh := false           # a new morning: a gate's card again once the screen is free
var _note_pick = null         # the applicant the desk's note is on (their id) while the desk is open; null: choose
var _note_desk: Window = null # the hire desk that asked (its closing clears the choice)
var _dispatch_mode := ""      # the dispatch card: "send", "waiting", "empty" ("" none yet)
var _callouts: Node = null    # the callouts layer (tutorial_callouts.gd): the open World Map's or the briefing's child
var _reveal_host: Node = null # the morning briefing the reveal's notes ride on, or null
var _reveal_items: Array = [] # the item callouts' keys (the first contract report's)
var _reveal_shown := false    # a contract's report showed in this briefing: its close ends the step
var _reveal_taught := false   # the item callouts given (once a briefing)
var _reveal_death := false    # the death line shows (until the next beat)
var _reveal_final := false    # the last report: the final line once the item callouts are gone and the button shows


## The beacon's stand-in prompt UI (floor_rune_cue.gd asks it): lit while the director says so.
class BeaconLight:
	extends RefCounted
	var director = null

	func owns_e(_zone) -> bool:
		return director != null and is_instance_valid(director) and director.beacon_lit()


func _enter_tree() -> void:
	if not GameBus.tutorial_step_changed.is_connected(_on_step_changed):
		GameBus.tutorial_step_changed.connect(_on_step_changed)
	if not EconomyBus.drink_served.is_connected(_on_drink_served):
		EconomyBus.drink_served.connect(_on_drink_served)
	if not AdventurerBus.adventurer_hired.is_connected(_on_adventurer_hired):
		AdventurerBus.adventurer_hired.connect(_on_adventurer_hired)
	if not GameManager.gold_changed.is_connected(_on_gold_changed):
		GameManager.gold_changed.connect(_on_gold_changed)
	if not GameManager.adventurer_roster_changed.is_connected(_on_hire_state_changed):
		GameManager.adventurer_roster_changed.connect(_on_hire_state_changed)
	if not GameManager.recruitment_pool_changed.is_connected(_on_hire_state_changed):
		GameManager.recruitment_pool_changed.connect(_on_hire_state_changed)
	if not GameManager.day_changed.is_connected(_on_day_changed):
		GameManager.day_changed.connect(_on_day_changed)
	if not AdventurerBus.mission_dispatched.is_connected(_on_mission_dispatched):
		AdventurerBus.mission_dispatched.connect(_on_mission_dispatched)
	if not AdventurerBus.missions_changed.is_connected(_on_missions_changed):
		AdventurerBus.missions_changed.connect(_on_missions_changed)
	if not GameBus.reveal_beat.is_connected(_on_reveal_beat):
		GameBus.reveal_beat.connect(_on_reveal_beat)


func _ready() -> void:
	add_to_group("tutorial")
	var id := GameManager.tutorial_current_step()
	if id != "":
		_begin(id)


## Runs step `id` when its kind is one this director knows: discovery (the clock held, the card, the opening wait), the
## serve, recruit or dispatch gate.
func _begin(id: String) -> void:
	var s: Dictionary = RULES.step_by_id(GameManager.tutorial_steps(), id)
	var kind := str(s.get("kind", ""))
	if not KNOWN_KINDS.has(kind):
		return   # 5.3-5.5's kinds come with their stories
	step = s
	_stop = {}
	_overlay = null
	_opening_free = 0.0
	_closing_stop = ""
	_closing_ring = false
	_serve_mode = ""
	_words = []
	_recruit_mode = ""
	_recheck = false
	_fresh = false
	_note_pick = null
	_dispatch_mode = ""
	_drop_callouts()
	_reveal_reset()
	if card == null:
		card = CARD.new()
		add_child(card)
	if kind == "serve":
		state = "serve"
		print("[Tutorial] %s: the gate opens (%d/%d served)" % [id, _served(), _count()])
		return
	if kind == "recruit":
		state = "recruit"
		if not GameManager.adventurers.is_empty():   # RC-2: hired during the earlier steps
			print("[Tutorial] %s: the guild already has someone" % id)
			_recruit_done()
			return
		print("[Tutorial] %s: the gate opens" % id)
		_recruit_check(true)
		return
	if kind == "dispatch":
		state = "dispatch"
		if _dispatched_already():   # SO-2: a contract sent during the earlier steps, or someone out on one
			print("[Tutorial] %s: a contract is already out" % id)
			_dispatch_done()
			return
		print("[Tutorial] %s: the gate opens" % id)
		_dispatch_check(true)
		return
	if kind == "reveal":
		state = "reveal"
		print("[Tutorial] %s: waiting for the first morning reveal with a contract" % id)
		return
	add_to_group(DAY_CLOCK.HOLD_GROUP)
	_show(str(step.card.title), str(step.card.text), "")
	state = "opening"
	print("[Tutorial] %s: the clock held; waiting for the opening" % id)


## Story 5.6 (F12): the step this director runs skipped (or done) by someone else: let go; a step started while
## nothing runs (a restart): pick it up. While a step's closing line shows, the next step waits for it.
func _on_step_changed(id: String, how: String) -> void:
	if _ending:
		if how == "started":
			_queued = id
		return
	if how == "started":
		if state == "idle":
			_begin(id)
		elif state == "closing" and _closing_stop == "":
			_queued = id
		elif ["serve", "recruit", "dispatch", "reveal"].has(state) and id != str(step.get("id", "")):   # F12's restart mid-gate
			_let_go("restarted")
			_begin(id)
	elif state != "idle" and id == str(step.get("id", "")):
		_let_go(how)


## The step ended without this director (F12's skip): no hold, no ring, no arrow, no callouts, the card hidden. A stop's
## open panel closes on its own.
func _let_go(how: String) -> void:
	remove_from_group(DAY_CLOCK.HOLD_GROUP)
	_drop_beacon()
	_drop_arrow()
	state = "idle"
	_stop = {}
	_overlay = null
	_closing_stop = ""
	_closing_ring = false
	_serve_mode = ""
	_queued = ""
	_recruit_mode = ""
	_recheck = false
	_fresh = false
	_note_pick = null
	_dispatch_mode = ""
	_drop_callouts()
	_reveal_reset()
	if card != null:
		card.set_shown(false)
	print("[Tutorial] %s %s: the hold left" % [str(step.get("id", "")), how])


func _exit_tree() -> void:
	if GameBus.tutorial_step_changed.is_connected(_on_step_changed):
		GameBus.tutorial_step_changed.disconnect(_on_step_changed)
	if EconomyBus.drink_served.is_connected(_on_drink_served):
		EconomyBus.drink_served.disconnect(_on_drink_served)
	if AdventurerBus.adventurer_hired.is_connected(_on_adventurer_hired):
		AdventurerBus.adventurer_hired.disconnect(_on_adventurer_hired)
	if GameManager.gold_changed.is_connected(_on_gold_changed):
		GameManager.gold_changed.disconnect(_on_gold_changed)
	if GameManager.adventurer_roster_changed.is_connected(_on_hire_state_changed):
		GameManager.adventurer_roster_changed.disconnect(_on_hire_state_changed)
	if GameManager.recruitment_pool_changed.is_connected(_on_hire_state_changed):
		GameManager.recruitment_pool_changed.disconnect(_on_hire_state_changed)
	if GameManager.day_changed.is_connected(_on_day_changed):
		GameManager.day_changed.disconnect(_on_day_changed)
	if AdventurerBus.mission_dispatched.is_connected(_on_mission_dispatched):
		AdventurerBus.mission_dispatched.disconnect(_on_mission_dispatched)
	if AdventurerBus.missions_changed.is_connected(_on_missions_changed):
		AdventurerBus.missions_changed.disconnect(_on_missions_changed)
	if GameBus.reveal_beat.is_connected(_on_reveal_beat):
		GameBus.reveal_beat.disconnect(_on_reveal_beat)
	_drop_callouts()
	if _note_desk != null and is_instance_valid(_note_desk) and _note_desk.visibility_changed.is_connected(_on_desk_visibility):
		_note_desk.visibility_changed.disconnect(_on_desk_visibility)
	_note_desk = null
	_drop_beacon()
	_drop_arrow(false)
	if _beacon_zone != null and is_instance_valid(_beacon_zone):
		_beacon_zone.free()
	_beacon_zone = null


func _process(delta: float) -> void:
	if state == "idle":
		return
	var free := STORY_PANELS.screen_free(get_tree())
	match state:
		"opening":
			card.set_shown(false)
			if not free:
				return
			if _opening_pending():
				_opening_free += delta
				if _opening_free < _config_seconds("tutorial_run_start_wait_seconds", DEFAULT_WAIT_SECONDS):
					return
				print("[Tutorial] the opening panel didn't clear: starting anyway")
			state = "discovery"
			_discovery_tick(free)
		"discovery":
			_discovery_tick(free)
		"panel":
			card.set_shown(false)
			if _overlay == null or not is_instance_valid(_overlay):
				_on_panel_finished(str(_stop.get("id", "")))
		"serve":
			_serve_tick(free)
		"recruit":
			_recruit_tick(free)
		"dispatch":
			_dispatch_tick(free)
		"reveal":
			_reveal_tick()
		"closing":
			card.set_shown(free)
			if free:   # Story 5.4: its seconds run only while it can be read (a hire happens with the desk still open)
				_closing_left -= delta
			if _closing_left <= 0.0:
				_end_closing()


# === Discovery (Story 5.1) ===

func _discovery_tick(free: bool) -> void:
	var s := _current_stop()
	if s.is_empty():
		_finish()
		return
	if str(s.id) != str(_stop.get("id", "")):
		_stop = s
		_show(str(step.card.title), str(step.card.text), str(s.objective))
		_place_beacon(s)
	card.set_shown(free)
	if not free:
		return
	var player = get_tree().get_first_node_in_group("player")
	var at = _stop_point(_stop)
	if player is Node3D and at is Vector3 and STORY_PANELS.flat_distance((player as Node3D).global_position, at) <= float(_stop.radius):
		_arrive(_stop)


## The stop's panel, or why it can't play: seen (noted now), busy (next frame), else the fallback line.
func _arrive(s: Dictionary) -> void:
	var pid := str(s.get("panel", ""))
	var sp = get_tree().get_first_node_in_group("story_panels")
	var why := "no panel" if pid == "" else ("no story panels" if sp == null else str(sp.why_not(pid)))
	if why == "another panel is open":
		return
	if why == "seen this run":
		_note(str(s.id))
		return
	if why == "":
		var o = sp.play(pid)
		if o != null:
			_overlay = o
			state = "panel"
			card.set_shown(false)
			if o.has_signal("finished"):
				o.finished.connect(_on_panel_finished.bind(str(s.id)), CONNECT_ONE_SHOT)
			return
	print("[Tutorial] stop %s: panel '%s' can't show (%s): its fallback line" % [s.id, pid, why])
	if str(s.get("fallback_text", "")) == "":
		_note(str(s.id))
		return
	_closing(str(s.fallback_text), str(s.id))


func _on_panel_finished(stop_id: String) -> void:
	if state != "panel":
		return
	_overlay = null
	state = "discovery"
	_note(stop_id)


func _note(stop_id: String) -> void:
	GameManager.tutorial_note("stops", stop_id)
	print("[Tutorial] stop %s noted" % stop_id)
	_stop = {}
	if state == "discovery" and _current_stop().is_empty():
		_finish()


## The last stop noted: the step done, the hold left, the first guest in, the closing line (or the next step).
func _finish() -> void:
	var id := str(step.get("id", ""))
	remove_from_group(DAY_CLOCK.HOLD_GROUP)
	_drop_beacon()
	_mark(id, "done")
	var spawner = get_tree().get_first_node_in_group("patron_spawner")
	if spawner != null and spawner.has_method("can_spawn_patron") and spawner.can_spawn_patron():
		spawner.spawn_patron()
		print("[Tutorial] %s done: the clock runs, the first guest comes in" % id)
	else:
		print("[Tutorial] %s done: the clock runs (no guest let in now)" % id)
	_after_step({})


## The first stop of the step not yet noted ({} = all noted).
func _current_stop() -> Dictionary:
	var noted: Array = GameManager.tutorial.get("stops", []) if GameManager.tutorial is Dictionary else []
	for s in step.get("stops", []):
		if not noted.has(str(s.id)):
			return s
	return {}


# === The serve gate (Story 5.2) ===

func _serve_tick(free: bool) -> void:
	var id := str(step.get("id", ""))
	var now := GameManager.tutorial_current_step()
	if now != id:   # someone else moved the run on: let go, and run what is current
		_let_go("moved on")
		if now != "":
			_begin(now)
		return
	if _served() >= _count():
		_serve_done()
		return
	if not _bar_can_earn():
		_skip_gate("the bar can't earn (no beer, less gold than a pint)")
		return
	var title := str(step.card.title)
	var nb: Dictionary = step.get("no_beer", {}) if step.get("no_beer") is Dictionary else {}
	if GameManager.beer_stock <= 0:
		if _serve_mode != "no_beer":
			_serve_mode = "no_beer"
			_drop_arrow()
			if str(nb.get("target", "")) != "":
				_place_beacon(nb)
			print("[Tutorial] %s: out of beer: the bar" % id)
		_show(title, str(nb.get("text", "")), str(nb.get("objective", "")))
		card.set_shown(free)
		return
	if _serve_mode == "no_beer":
		_drop_beacon()
	var guests := _guests()
	if guests.is_empty():
		_serve_mode = "waiting"
		_show(title, "", _fmt(str(step.get("waiting_objective", ""))))
	else:
		_serve_mode = "serve"
		_show(title, str(step.card.text), _fmt(str(step.card.objective)))
	_aim_arrow(guests, free)
	card.set_shown(free)


## TU-7 / SV-2: the player's drinks, recorded whenever the tutorial is on (one served before the gate counts when it
## opens); the Bartender's are his.
func _on_drink_served(server: String) -> void:
	if server != "player" or not GameManager.tutorial_active():
		return
	var n := _served() + 1
	GameManager.tutorial_note("served", n)
	print("[Tutorial] the player served a drink (%d)" % n)


## At the count: the step done, the arrow gone, the closing line with the fireplace's ring.
func _serve_done() -> void:
	var id := str(step.get("id", ""))
	_drop_arrow()
	_drop_beacon()
	print("[Tutorial] %s: %d served: done" % [id, _served()])
	_mark(id, "done")
	_after_step(step.get("closing_target", {}) if step.get("closing_target") is Dictionary else {})


## TU-4's escape: the bar can't earn, so the gate can't be passed: skipped, its line in the card.
func _skip_gate(why: String) -> void:
	var id := str(step.get("id", ""))
	_drop_arrow()
	_drop_beacon()
	print("[Tutorial] %s skipped: %s" % [id, why])
	_mark(id, "skipped")
	var line := str(step.get("skipped_text", ""))
	if line != "":
		_closing(line, "")
	else:
		_next_or_idle()


func _served() -> int:
	return int(GameManager.tutorial.get("served", 0)) if GameManager.tutorial is Dictionary else 0


func _count() -> int:
	return int(step.get("count", RULES.DEFAULT_SERVE_COUNT))


## {n}: the drinks served so far (up to the count); {count}: the count.
func _fmt(text: String) -> String:
	return text.replace("{n}", str(mini(_served(), _count()))).replace("{count}", str(_count()))


## The guests in the hall (group patrons; a hired person at a table, a visitor, the Bard and the messenger aren't).
func _guests() -> Array:
	var out: Array = []
	for g in get_tree().get_nodes_in_group("patrons"):
		if g is Node3D and g.is_inside_tree() and not g.is_queued_for_deletion():
			out.append(g)
	return out


## Not served yet and not on the way home (RealisticPatron's has_been_served, going_home).
func _unserved(g: Node) -> bool:
	return g.get("has_been_served") != true and g.get("going_home") != true


## SV-1: the arrow's guest keeps it while unserved; else the nearest guest waiting for a drink; else the nearest unserved.
func _arrow_guest(guests: Array) -> Node3D:
	if arrow != null and is_instance_valid(arrow):
		var cur = arrow.get_parent()
		if guests.has(cur) and _unserved(cur):
			return cur
	var player = get_tree().get_first_node_in_group("player")
	var from: Vector3 = (player as Node3D).global_position if player is Node3D else Vector3.ZERO
	var best: Node3D = null
	var best_d := INF
	var best_waits := false
	for g in guests:
		if not _unserved(g):
			continue
		var waits: bool = g.has_method("is_waiting_for_service") and g.is_waiting_for_service()
		if best_waits and not waits:
			continue
		var dist := STORY_PANELS.flat_distance(from, (g as Node3D).global_position)
		if (waits and not best_waits) or dist < best_d:
			best = g
			best_d = dist
			best_waits = waits
	return best


func _aim_arrow(guests: Array, free: bool) -> void:
	var t := _arrow_guest(guests)
	if t == null:
		_drop_arrow()
		return
	if arrow == null or not is_instance_valid(arrow) or arrow.get_parent() != t:
		_drop_arrow()
		arrow = _make_arrow()
		t.add_child(arrow)
	arrow.visible = free
	var y := ARROW_HEIGHT + sin(Time.get_ticks_msec() / 1000.0 * 3.0) * ARROW_BOB
	var e = t.get("service_indicator")   # the guest's beer emote: the arrow rides over it when it would reach it
	if e is Node3D and is_instance_valid(e) and (e as Node3D).visible:
		y = maxf(y, (e as Node3D).position.y + ARROW_OVER_EMOTE)
	arrow.position = Vector3(0.0, y, 0.0)


func _make_arrow() -> Label3D:
	var a := Label3D.new()
	a.name = "TutorialArrow"
	a.text = ARROW_TEXT
	a.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	a.no_depth_test = true
	a.font_size = 96
	a.pixel_size = 0.004
	a.outline_size = 18
	a.modulate = Color(1.0, 0.82, 0.32)
	a.outline_modulate = Color(0.3, 0.1, 0.05)
	return a


## The arrow gone; `detach` takes it off its guest at once (not while the tree is being torn down).
func _drop_arrow(detach := true) -> void:
	if arrow != null and is_instance_valid(arrow):
		if detach and arrow.get_parent() != null:
			arrow.get_parent().remove_child(arrow)
		arrow.queue_free()
	arrow = null


func _bar_can_earn() -> bool:
	var p = DataManager.get_config("beer_pint_price", 1)
	var price := int(p) if (p is int or p is float) else 1
	return GameManager.can_earn_at_bar(GameManager.beer_stock, GameManager.gold, price)


# === The recruit gate (Story 5.4) ===

func _recruit_tick(free: bool) -> void:
	var id := str(step.get("id", ""))
	var now := GameManager.tutorial_current_step()
	if now != id:   # someone else moved the run on: let go, and run what is current
		_let_go("moved on")
		if now != "":
			_begin(now)
		return
	if _fresh and free:   # RC-1: a new morning, the briefing gone
		_fresh = false
		_recheck = false
		_recruit_check(true)
	elif _recheck:
		_recheck = false
		_recruit_check(false)
	card.set_shown(free)


## RC-3: the card's variant now, from today's pool (made now if the day never had one, as the desk would) and who in
## it the guild can hire. `fresh` (the step's start, a new morning): the card again from its first line; else gold that
## came the same day turns a can't-afford (or no-applicants) card into the affordable objective, no new card.
func _recruit_check(fresh: bool) -> void:
	GameManager.ensure_hire_pool()
	var mode: String = RULES.recruit_mode(GameManager.get_available_recruits().size(), GameManager.hireable_count())
	if mode == "hire" and not fresh and ["cant_afford", "no_applicants", "affordable"].has(_recruit_mode):
		mode = "affordable"
	if fresh:
		_words = []
	if mode != _recruit_mode:
		print("[Tutorial] %s: %s" % [str(step.get("id", "")), mode])
	_recruit_mode = mode
	var title := str(step.card.title)
	match mode:
		"hire":
			_show(title, str(step.card.text), str(step.card.objective))
		"affordable":
			_show(title, str(step.card.text), str(step.get("affordable_objective", "")))
		_:
			var w: Dictionary = step.get(mode) if step.get(mode) is Dictionary else {}
			_show(title, str(w.get("text", "")), str(w.get("objective", "")))
	if mode == "hire" or mode == "affordable":
		_place_beacon(step)
	else:
		_drop_beacon()


## TU-7: every hire is noted while the tutorial is on (a hire during the earlier steps completes this one when it
## starts, RC-2); one while the recruit step runs completes it.
func _on_adventurer_hired(_adventurer: Dictionary) -> void:
	if not GameManager.tutorial_active():
		return
	GameManager.tutorial_note("hired", true)
	print("[Tutorial] a hire noted")
	if state == "recruit" and str(step.get("id", "")) == GameManager.tutorial_current_step():
		_recruit_done()


func _on_gold_changed(_gold: int) -> void:
	_recheck = true


func _on_hire_state_changed() -> void:
	_recheck = true


func _on_day_changed(_day: int) -> void:
	_fresh = true


## The step done: the ring gone, the closing line (RC-6: in 28.1's hall, where the hire walks in and sits, its seated
## line), then the next step or nothing.
func _recruit_done() -> void:
	var id := str(step.get("id", ""))
	_drop_beacon()
	_recruit_mode = ""
	_note_pick = null
	print("[Tutorial] %s: hired: done" % id)
	_mark(id, "done")
	var seated := is_inside_tree() and get_tree().get_first_node_in_group("hall_presence") != null and str(step.get("closing_seated", "")) != ""
	var line := str(step.get("closing_seated" if seated else "closing", ""))
	if line != "":
		_closing(line, "")
	else:
		_next_or_idle()


## RC-4, RC-5: the hire desk's note on `recruit` ("" none): only while the recruit step runs, and only on the applicant
## chosen when the desk opened (the cheapest the guild can hire now, else the cheapest; a tie: the lower id), kept until
## it closes, whatever rebuilds the desk meanwhile. recruitment_popup.gd's _applicant_column asks, passing itself.
func hire_note(recruit: Dictionary, desk: Node = null) -> String:
	if state != "recruit" or str(step.get("id", "")) != GameManager.tutorial_current_step():
		return ""
	if desk is Window and desk != _note_desk:
		if _note_desk != null and is_instance_valid(_note_desk) and _note_desk.visibility_changed.is_connected(_on_desk_visibility):
			_note_desk.visibility_changed.disconnect(_on_desk_visibility)
		_note_desk = desk as Window
		_note_desk.visibility_changed.connect(_on_desk_visibility)
	if _note_pick == null:
		_note_pick = _pick_note_applicant()
	if _note_pick == null or not GameManager._same_id(GameManager._id_key(recruit.get("id")), GameManager._id_key(_note_pick)):
		return ""
	var drink: String = RULES.drink_phrase(recruit.get("drink_preference"), step.get("drink_phrases", {}))
	return RULES.format_note(str(step.get("note", "")), GameManager.wage_of(recruit), drink)


## The note's colour (and its column's edge): the path file's look.note_color.
func note_color() -> Color:
	var c = (GameManager.tutorial_paths().get("look", {}) as Dictionary).get("note_color")
	return c if c is Color else RULES.DEFAULT_LOOK.note_color


## The desk closed: the next open chooses again.
func _on_desk_visibility() -> void:
	if _note_desk == null or not is_instance_valid(_note_desk) or not _note_desk.visible:
		_note_pick = null


## The id of the applicant the note goes on (RULES.note_pick over today's pool, hireable by the desk's own rule), or null.
func _pick_note_applicant():
	var recs: Array = GameManager.get_available_recruits()
	var can: Array = []
	for r in recs:
		can.append(r is Dictionary and GameManager.hire_block_reason(r) == "")
	var i: int = RULES.note_pick(recs, can)
	return recs[i].get("id") if i >= 0 else null


# === The dispatch gate (Story 5.5) ===

func _dispatch_tick(free: bool) -> void:
	var id := str(step.get("id", ""))
	var now := GameManager.tutorial_current_step()
	if now != id:   # someone else moved the run on: let go, and run what is current
		_let_go("moved on")
		if now != "":
			_begin(now)
		return
	if _fresh and free:   # SO-1: a new morning, the briefing gone: the card again
		_fresh = false
		_recheck = false
		_dispatch_check(true)
	elif _recheck:
		_recheck = false
		_dispatch_check(false)
	_tend_callouts()
	card.set_shown(free)


## SO-1: the card's variant now: someone ready and a contract to take (the card, the ring at the notice board), no one
## ready (the waiting objective, no ring), or no open contract on the map and none posted when the board opens (the
## empty board's objective, no ring). `fresh` (the step's start, a new morning): the card again from its first line.
func _dispatch_check(fresh: bool) -> void:
	var mode: String = RULES.dispatch_mode(GameManager.get_ready_adventurers().size(), _open_contracts(), _will_post())
	if fresh:
		_words = []
	if mode != _dispatch_mode:
		print("[Tutorial] %s: %s" % [str(step.get("id", "")), mode])
	_dispatch_mode = mode
	var title := str(step.card.title)
	match mode:
		"send":
			_show(title, str(step.card.text), str(step.card.objective))
			_place_beacon(step)
		"waiting":
			_show(title, "", str(step.get("waiting_objective", "")))
			_drop_beacon()
		_:
			_show(title, "", str(step.get("empty_objective", "")))
			_drop_beacon()


## The contracts on the map someone could be sent on now: a record holding a mission that isn't taken, a town's or an
## errand.
func _open_contracts() -> int:
	var n := 0
	for rec in WorldManager.world_map:
		if rec is Dictionary and rec.get("active_mission") is Dictionary and not GameManager.is_hex_taken(rec) \
				and not LISTEN_RULES.is_town(rec) and not LISTEN_RULES.is_errand(rec.active_mission):
			n += 1
	return n


## The board posts the run's first contracts when it is opened on Day 1 with nothing posted (zone_interactions.gd).
func _will_post() -> bool:
	return GameManager.available_missions.is_empty() and GameManager.current_day <= 1


## SO-2: a contract's dispatch noted while the tutorial was on, or someone out on a contract (not an errand) now.
func _dispatched_already() -> bool:
	if GameManager.tutorial is Dictionary and GameManager.tutorial.get("dispatched") == true:
		return true
	for e in GameManager.active_missions:
		if e is Dictionary and not LISTEN_RULES.is_errand(e.get("mission")):
			return true
	return false


## SO-3: while the World Map is open and someone can be sent, the callouts on a layer of their own, the open board's
## child (so they go with it): the location until a contract's scroll opens, then the contract and its Send button;
## where the board's tutorial_anchors() says, every frame (the scroll grows out of its marker).
func _tend_callouts() -> void:
	var board := _open_board()
	if board == null:
		_drop_callouts()
		return
	if _callouts == null or not is_instance_valid(_callouts) or _callouts.get_parent() != board:
		_drop_callouts()
		_callouts = CALLOUTS.new()
		_callouts.name = "TutorialCallouts"
		_callouts.attach(board, CALLOUT_LAYER)
		print("[Tutorial] %s: the World Map's callouts" % str(step.get("id", "")))
	if "leave_note_room" in board:
		board.leave_note_room = _dispatch_mode == "send"   # 2026-12-27: the contract's picture leaves the Send note its place
	if _dispatch_mode != "send":
		_callouts.clear()
		return
	var at: Dictionary = board.tutorial_anchors()
	var words: Dictionary = step.get("callouts") if step.get("callouts") is Dictionary else {}
	if at.get("scroll") is Rect2:
		_callouts.remove("location")
		_callout("contract", at.get("scroll"), str(words.get("contract", "")), "right")
		_callout("send", at.get("send"), str(words.get("send", "")), "below")
	else:
		_callouts.remove("contract")
		_callouts.remove("send")
		_callout("location", at.get("marker"), str(words.get("location", "")), "auto")


func _callout(key: String, rect, text: String, side: String) -> void:
	if rect is Rect2 and text != "":
		_callouts.point_rect(key, rect, text, 0.0, side)
	else:
		_callouts.remove(key)


## The open World Map (a shown node in group mission_board that reports its anchors), or null.
func _open_board() -> Node:
	for b in get_tree().get_nodes_in_group("mission_board"):
		if b is CanvasItem and (b as CanvasItem).is_visible_in_tree() and b.has_method("tutorial_anchors") and not b.is_queued_for_deletion():
			return b
	return null


func _drop_callouts() -> void:
	if _callouts != null and is_instance_valid(_callouts):
		_callouts.queue_free()
	_callouts = null


## TU-7, SO-4: a contract's dispatch is noted whenever the tutorial is on (one sent during the earlier steps completes
## this step when it starts, SO-2); one while the step runs completes it. An errand (Listen for work) is no dispatch: it
## only changes who is ready.
func _on_mission_dispatched(_adventurers: Array, mission: Dictionary, _hex_id: String) -> void:
	if LISTEN_RULES.is_errand(mission):
		_recheck = true
		return
	if not GameManager.tutorial_active():
		return
	GameManager.tutorial_note("dispatched", true)
	print("[Tutorial] a contract's dispatch noted")
	if state == "dispatch" and str(step.get("id", "")) == GameManager.tutorial_current_step():
		_dispatch_done()


func _on_missions_changed() -> void:
	_recheck = true


## The step done: the ring and the callouts gone, the closing line (it waits for a free screen: the board closed), then
## the next step or nothing (SO-5: no hard gate after it).
func _dispatch_done() -> void:
	var id := str(step.get("id", ""))
	_drop_beacon()
	_drop_callouts()
	_dispatch_mode = ""
	print("[Tutorial] %s: a contract sent: done" % id)
	_mark(id, "done")
	_after_step({})


# === The reveal (Story 5.3) ===

## The current step moved on without this director: let go, run what is current. Else the notes' timing: the death line
## kept where the button comes back; the final line once the item callouts are gone and the button shows.
func _reveal_tick() -> void:
	var id := str(step.get("id", ""))
	var now := GameManager.tutorial_current_step()
	if now != id:
		_let_go("moved on")
		if now != "":
			_begin(now)
		return
	card.set_shown(false)
	if not _reveal_live():
		return
	if _reveal_death:
		_callouts.point_rect("death", _button_spot(), str(step.get("death_line", "")), 0.0, "left")
	if _reveal_final and _reveal_items.all(func(k): return not _callouts.has_note(str(k))):
		var b = _reveal_host.get("continue_button")
		if b is Control and (b as Control).is_visible_in_tree():
			_reveal_final = false
			_callouts.point(b, str(step.get("final_line", "")), 0.0, "right")


## RG-1..RG-6: the briefing's beats while the reveal step runs. Beats with no briefing up (a test's) do nothing.
func _on_reveal_beat(beat: String, detail: Dictionary) -> void:
	if state != "reveal" or str(step.get("id", "")) != GameManager.tutorial_current_step():
		return
	match beat:
		"open":
			if _reveal_attach() and str(step.get("pre_line", "")) != "":
				_callouts.point(_reveal_host.get("panel"), str(step.get("pre_line", "")), 0.0, "auto")
		"report":
			if _reveal_live() or _reveal_attach():
				_reveal_report(detail)
		"close":
			if _reveal_live():
				_reveal_close(bool(detail.get("aborted", false)))


## The briefing with a contract's report (the last such one up), its layer of notes made once; false: none up.
func _reveal_attach() -> bool:
	var host := _reveal_briefing()
	if host == null:
		return false
	if host != _reveal_host or _callouts == null or not is_instance_valid(_callouts) or _callouts.get_parent() != host:
		_drop_callouts()
		_reveal_reset()
		_reveal_host = host
		_callouts = CALLOUTS.new()
		_callouts.name = "TutorialCallouts"
		_callouts.attach(host, REVEAL_LAYER)
		print("[Tutorial] %s: the morning reveal's notes" % str(step.get("id", "")))
	return true


func _reveal_briefing() -> Node:
	var found: Node = null
	for b in get_tree().get_nodes_in_group("morning_briefing"):
		if b.is_queued_for_deletion() or not (b.get("reports") is Array) or not (b.get("panel") is Control):
			continue
		if (b.get("reports") as Array).any(func(r): return r is Dictionary and str(r.get("type", "")) != LISTEN_RULES.KIND):
			found = b
	return found


func _reveal_live() -> bool:
	return (_reveal_host != null and is_instance_valid(_reveal_host) and _callouts != null and is_instance_valid(_callouts)
		and _callouts.get_parent() == _reveal_host)


## A report shown: the last beat's notes gone; the first contract report's item callouts (RG-3); a death's line (RG-4);
## the last report's final line, once it can show (RG-5).
func _reveal_report(detail: Dictionary) -> void:
	_callouts.clear()
	_reveal_items = []
	_reveal_death = false
	_reveal_final = false
	var reports: Array = _reveal_host.get("reports")
	var index := int(detail.get("index", -1))
	if index < 0 or index >= reports.size():
		return
	var r = reports[index]
	var kind := str(detail.get("type", ""))
	if kind != LISTEN_RULES.KIND:
		_reveal_shown = true
		if not _reveal_taught:
			_reveal_taught = true
			var words: Dictionary = step.get("callouts") if step.get("callouts") is Dictionary else {}
			var seconds := _config_seconds("tutorial_callout_seconds", 3.0)
			_reveal_item("group_row" if kind == "party" else "portrait_socket", str(words.get("portrait", "")), seconds, "left")
			_reveal_item("result_label", str(words.get("outcome", "")), seconds, "right")
			if r is Dictionary and r.get("loot") is Dictionary:
				_reveal_item("details_label", str(words.get("loot", "")), seconds, "left")
			_reveal_item("flavor_label", str(words.get("flavor", "")), seconds, "right")
	if str(detail.get("fate", "")) == "dead" and str(step.get("death_line", "")) != "":
		_reveal_death = true
		_callouts.point_rect("death", _button_spot(), str(step.get("death_line", "")), 0.0, "left")
	_reveal_final = index == reports.size() - 1 and str(step.get("final_line", "")) != ""


## An item callout on the briefing's control `member`, when it shows (a Label with words: none on an empty line).
func _reveal_item(member: String, text: String, seconds: float, side: String) -> void:
	var c = _reveal_host.get(member)
	if text == "" or not (c is Control) or not (c as Control).is_visible_in_tree():
		return
	if c is Label and (c as Label).text.strip_edges() == "":
		return
	_reveal_items.append(_callouts.point(c, text, seconds, side))


## RG-4: the advance button's rect when it shows; while the death pause hides it, where it comes back (the panel grows
## by the button and its separation, and stays centred).
func _button_spot() -> Rect2:
	var b = _reveal_host.get("continue_button")
	if b is Control and (b as Control).is_visible_in_tree():
		return (b as Control).get_global_transform() * Rect2(Vector2.ZERO, (b as Control).size)
	var p := _reveal_host.get("panel") as Control
	var pr := p.get_global_transform() * Rect2(Vector2.ZERO, p.size)
	var size: Vector2 = (b as Control).custom_minimum_size if b is Control else Vector2(200, 40)
	var y := pr.end.y - BRIEFING_MARGIN + BRIEFING_SEPARATION - (size.y + BRIEFING_SEPARATION) * 0.5
	return Rect2(Vector2(pr.get_center().x - size.x * 0.5, y), size)


## RG-6: the briefing closed. Once a contract's report showed (finished or not): the step done. Before: it waits.
func _reveal_close(aborted: bool) -> void:
	var id := str(step.get("id", ""))
	var shown := _reveal_shown
	_drop_callouts()
	_reveal_reset()
	if not shown:
		print("[Tutorial] %s: the briefing closed before a contract's report: the step waits" % id)
		return
	print("[Tutorial] %s: the first morning reveal read%s: done" % [id, " (closed early)" if aborted else ""])
	_mark(id, "done")
	_after_step({})


func _reveal_reset() -> void:
	_reveal_host = null
	_reveal_items = []
	_reveal_shown = false
	_reveal_taught = false
	_reveal_death = false
	_reveal_final = false


# === A step's end: its closing line, then the next ===

## The step marked done or skipped by this director: its own signal is no let-go; the next step's "started" waits.
func _mark(id: String, how: String) -> void:
	_queued = ""
	_ending = true
	if how == "done":
		GameManager.tutorial_step_done(id)
	else:
		GameManager.tutorial_skip_step(id)
	_ending = false


## The step's closing line (with `ring` when it has a target), else the next step at once.
func _after_step(ring: Dictionary) -> void:
	var line := str(step.get("closing", ""))
	if line != "":
		_closing(line, "", ring)
	else:
		_next_or_idle()


func _closing(text: String, stop_id: String, ring: Dictionary = {}) -> void:
	state = "closing"
	_closing_stop = stop_id
	_closing_left = _config_seconds("tutorial_card_closing_seconds", DEFAULT_CLOSING_SECONDS)
	_closing_ring = false
	_show(str(step.card.title), text, "")
	if str(ring.get("target", "")) != "":
		_place_beacon(ring)
		_closing_ring = beacon != null and is_instance_valid(beacon) and beacon.visible


func _end_closing() -> void:
	if _closing_stop != "":
		var id := _closing_stop
		_closing_stop = ""
		state = "discovery"
		_note(id)
		return
	_closing_ring = false
	_drop_beacon()
	_next_or_idle()


## The step "started" meanwhile, if it is still the current one; else nothing (the card hidden).
func _next_or_idle() -> void:
	state = "idle"
	var q := _queued
	_queued = ""
	if q != "" and q == GameManager.tutorial_current_step():
		_begin(q)
	if state == "idle" and card != null:
		card.set_shown(false)


## The card's words, written only when they change (a write re-fits the card).
func _show(title: String, text: String, objective: String) -> void:
	text = _keys(text)
	var w := [title, text, objective]
	if w != _words:
		_words = w
		card.show_card(title, text, objective)


## {run_key} and {keep_running_key}: the keys as the player has them set (Settings can change them).
func _keys(text: String) -> String:
	if not text.contains("_key}"):
		return text
	return text.replace("{run_key}", SettingsManager.get_action_key_label("run")) \
		.replace("{keep_running_key}", SettingsManager.get_action_key_label("run_toggle"))


# === The ring ===

## The spot in the world (its target's frame, plus the offset), or null when the target isn't there.
func _stop_point(s: Dictionary):
	var hall := get_parent()
	var t: Node3D = null
	if hall != null:
		t = hall.get_node_or_null(NodePath(str(s.get("target", "")))) as Node3D
	if t == null or not t.is_inside_tree():
		return null
	return t.global_transform * (s.get("offset", Vector3.ZERO) as Vector3)


func _place_beacon(s: Dictionary) -> void:
	var at = _stop_point(s)
	if not (at is Vector3):
		push_warning("[Tutorial] %s: no 3D node at '%s': no ring" % [str(s.get("id", "ring")), str(s.get("target", ""))])
		if beacon != null and is_instance_valid(beacon):
			beacon.visible = false
		_ring = {}
		return
	var target := get_parent().get_node(NodePath(str(s.target))) as Node3D
	var host: Node = target.get_parent() if target.get_parent() is Node3D else target
	if beacon == null or not is_instance_valid(beacon):
		if _beacon_zone == null or not is_instance_valid(_beacon_zone):   # one zone for every ring (a restart rebuilds the ring)
			_beacon_zone = Area3D.new()   # never in the tree: no prompt ever owns it but our stand-in
			_beacon_zone.name = "TutorialBeaconZone"
		beacon = BEACON.instantiate()
		beacon.name = "TutorialBeacon"
		beacon.zone = _beacon_zone
		var light := BeaconLight.new()
		light.director = self
		beacon.prompt_ui = light
	if beacon.get_parent() != host:
		if beacon.get_parent() != null:
			beacon.get_parent().remove_child(beacon)
		host.add_child(beacon)
	beacon.visible = true
	beacon.global_position = at
	_ring = s


func _drop_beacon() -> void:
	if beacon != null and is_instance_valid(beacon):
		beacon.queue_free()
	beacon = null
	_ring = {}


## The ring is lit with the screen free: in discovery at the stop; in the serve gate at the bar while out of beer, and
## at the fireplace while the closing line shows; in the recruit gate at the hire desk while someone can be hired; in
## the dispatch gate at the notice board while someone can be sent; never while the hall's own E ring there is lit (its
## zone owning E).
func beacon_lit() -> bool:
	if not STORY_PANELS.screen_free(get_tree()):
		return false
	var spot: Dictionary = {}
	if state == "discovery":
		spot = _stop
	elif (state == "serve" and _serve_mode == "no_beer") or (state == "closing" and _closing_ring) \
			or (state == "recruit" and (_recruit_mode == "hire" or _recruit_mode == "affordable")) \
			or (state == "dispatch" and _dispatch_mode == "send"):
		spot = _ring
	if spot.is_empty():
		return false
	var zpath := str(spot.get("zone", ""))
	if zpath == "":
		return true
	var z := get_parent().get_node_or_null(NodePath(zpath)) as Area3D
	var ui = ZONE_PROMPT_UI.find(get_tree())
	return not (z != null and ui != null and ui.owns_e(z))


## A run_start panel is still due (StoryPanels would open it, or it is open now).
func _opening_pending() -> bool:
	var sp = get_tree().get_first_node_in_group("story_panels")
	if sp == null or not (sp.get("panels") is Dictionary):
		return false
	for id in sp.panels:
		var p = sp.panels[id]
		if p is Dictionary and str((p.get("trigger", {}) as Dictionary).get("type", "")) == "run_start":
			var why := str(sp.why_not(str(id)))
			if why == "" or why == "another panel is open":
				return true
	return false


## The Sleep block's text for the current step (TU-4, Story 5.2; bedroom_popup.gd's sleep_block asks it after the
## hour): "" = Sleep may go ahead. Never a soft-lock: the serve gate is skipped when the bar can't earn (no beer, less
## gold than a pint); none at late night (no more guests: the step waits for the morning).
func day_end_block() -> String:
	var id := GameManager.tutorial_current_step()
	if id == "":
		return ""
	var s: Dictionary = RULES.step_by_id(GameManager.tutorial_steps(), id)
	if ["recruit", "dispatch", "reveal"].has(str(s.get("kind", ""))):   # RC-3, Stories 5.5, 5.3: these never block the day
		return ""
	var can_earn := _bar_can_earn()
	if str(s.get("kind", "")) == "serve" and not can_earn:
		if state == "serve" and str(step.get("id", "")) == id:
			_skip_gate("the bar can't earn (no beer, less gold than a pint)")
		else:
			print("[Tutorial] %s skipped: the bar can't earn" % id)
			GameManager.tutorial_skip_step(id)
		return ""
	return RULES.day_end_block(s, can_earn, GameManager.day_clock_phase())


func _config_seconds(key: String, fallback: float) -> float:
	var v = DataManager.get_config(key, fallback)
	if (v is int or v is float) and float(v) >= 0.0:
		return float(v)
	push_warning("[Tutorial] fallback: game_config %s '%s' is not a number >= 0: %s" % [key, str(v), fallback])
	return fallback
