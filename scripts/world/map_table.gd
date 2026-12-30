# map_table.gd
# New Game's world map since 2026-11-08 (scenes/world/NewRunMap.tscn, new_run on; GameManager.WORLD_MAP_SCENE): the
# intro hands over here, a World Gen v2 world at game_config's size (world_gen_width / world_gen_height /
# world_gen_type) is revealed on the table with its 20-30 places to settle (world_gen_tavern_sites; 2D gold marks;
# Raphael 2026-11-08, the old settlement-choice plan's number). Any place's panel offers "Settle here": World Gen v2's
# settle_at() makes it the tavern, the records go to WorldManager.set_generated_world() and the hall loads, as
# HexMapTest's MapControls did. Back returns to the main menu; Another world rolls a new one. The dev scene (scenes/dev/MapTable.tscn, new_run off) is the prototype below,
# with its R / T keys, and hands nothing on.
# New Game's second scroll (2026-12-29, Raphael 2026-12-27: "every new map generates an entire random history lore", "two
# scrolls on a single table", "Ten seconds is right"): each world gets 300 years of history (world_history.gd, on its own
# thread); while the tiles spin the years count under the world's name, the told events stop the count, and each big event
# is inked on the story scroll (story_scroll.gd) as its year goes by. A click skips. The wheel rolls the story, a click leans
# over it to read, a click on a line shows its place on the map; two buttons switch. settle() hands the story to
# WorldManager with the world.
#
# Prototype (Raphael 2026-11-07, his sketch): the world map on a scroll on a table. The scroll unrolls on the existing
# table (assets/environment/furniture/table.glb), the real HexMapTest reveal (spin, flip, settle) plays in a window
# cut into the scroll, then the map slides UNDER the scroll: drag it (left or middle button), or WASD / arrows; the
# mouse wheel leans the camera in and out. Hover names the hex (a 2D label and a 2D hex outline: UI feedback stays
# 2D, never a 3D glow); a click opens a small 2D panel with more about it. R rolls a new world. With World Gen v2 on
# (scripts/world/world_gen_v2.gd, the default here) the world has a type, ranges, rivers and invented names: its
# name is shown over the table, hover and click name rivers, lakes, forests, ranges and lands, T cycles world types.
#
# How the window works: the map lives in its own World3D inside a SubViewport, drawn by a camera that copies the table
# camera's pose, offset by the pan. A quad on the scroll (assets/shaders/map_window.gdshader) shows that render at
# SCREEN_UV, so the map has the table's perspective but only shows through the window, framed by the paper. Picking
# is hex math on the window plane (no Area3D per hex), the way a 100,000-hex map would have to do it.
#
# Nothing here writes a save: SaveSystem's autosave can't fire (can_autosave() needs a live run and a scene root in
# the player_scene group, and this root is in neither, so PlayerManager stands down too). Only settle() writes, to
# WorldManager, just before the hall loads. The dev scene (run it with F6) hands nothing on. Placeholder art: the
# scroll and frame are plain shapes; the root is assumed to sit at the origin.
extends Node3D

## New Game's map: World Gen v2 at game_config's size, Settle / Back / Another world, no dev keys. Off = the dev table.
@export var new_run: bool = false
## World Gen v2 (scripts/world/world_gen_v2.gd: world types, ranges, climate, rivers, names); off = the game's
## HexMapGenerator island. Always on for new_run.
@export var use_world_gen_v2: bool = true
## v2: the world's size in hexes (100 x 64 = 6,400) and its type ("random" rolls one; T cycles them).
@export var world_width: int = 100
@export var world_height: int = 64
@export_enum("random", "continent", "archipelago", "twin", "inland_sea") var world_type: String = "random"
## The old generator's size: HexMapGenerator's map_radius (40 = 4,921 hexes; the game uses 20).
@export var map_radius: int = 40
## 0 = a new world every run; any other number = that seed.
@export var map_seed: int = 0
## World units a second the map slides with the keys at full view (half that leaning all the way in).
@export var key_pan_speed: float = 70.0
## v2: how many places to settle a world offers, rolled between x and y (new_run: game_config world_gen_tavern_sites).
@export var tavern_sites := Vector2i(20, 30)

const TABLE_SCENE := "res://assets/environment/furniture/table.glb"
const HEX_MAP_SCENE := "res://scenes/HexMapTest.tscn"
const WINDOW_SHADER := "res://assets/shaders/map_window.gdshader"
const WORLD_MANAGER := "res://systems/WorldManager.gd"   # is_mission_eligible(), static
const WORLD_GEN_V2 := "res://scripts/world/world_gen_v2.gd"
const HEX_LOOK := preload("res://scripts/world/hex_look.gd")   # the map's look: its light and its hexes' shape
const MAP_PLACES := preload("res://scripts/world/map_places.gd")   # what settlements and monuments say (shared with the hall's map)
const WORLD_HISTORY := preload("res://scripts/world/world_history.gd")
const WORLD_STORY := preload("res://scripts/world/world_story.gd")
const MAP_MARKS := preload("res://scripts/world/map_marks.gd")   # what that history left on the map
const STORY_SCROLL := preload("res://scripts/world/story_scroll.gd")
const MENU_SCENE := "res://scenes/MainMenu.tscn"
const TAVERN_SCENE := "res://scenes/MainTavern.tscn"
## new_run: game_config's world size, kept to what the per-hex tiles can draw (100 x 64 = 6,400 hexes by default).
const RUN_SIZE_DEFAULT := Vector2i(100, 64)
const RUN_SIZE_MIN := 24
const RUN_SIZE_MAX := 160
const WORLD_KINDS := ["continent", "archipelago", "twin", "inland_sea"]
const KIND_NAMES := {"continent": "a continent", "archipelago": "an archipelago", "twin": "twin continents",
	"inland_sea": "lands round an inland sea"}

const TABLE_SCALE := 70.0            # table.glb is 1 x 0.657 x 2 m; a hex is 2 units across
const TABLE_HEIGHT := 0.656775       # table.glb's top, measured
const PAPER_THICK := 0.3
const SCROLL_W := 124.0
const SCROLL_D := 64.0
const ROLL_R := 2.4
const MARGIN := 2.5                  # parchment between the window and the rollers / the paper's edge
const FRAME_W := 0.9
const FRAME_H := 0.35
const WIN_W := SCROLL_W - 2.0 * (ROLL_R + MARGIN)
const WIN_D := SCROLL_D - 2.0 * MARGIN

const PAPER := Color(0.87, 0.80, 0.63)
const WOOD_DARK := Color(0.30, 0.19, 0.11)
const FRAME_INK := Color(0.24, 0.16, 0.10)
const BACKGROUND := Color(0.07, 0.055, 0.045)
const FLOOR := Color(0.16, 0.11, 0.08)
const SEA := Color(0.15, 0.29, 0.34)          # near the hex water's average, as rendered
const SEA_SLACK := 4.0                         # open sea the window may show past the map's edge
const OUTLINE := Color(1.0, 0.85, 0.45, 0.95)
const GOLD := Color(0.95, 0.88, 0.62)

const CAM_FOV := 38.0
const CAM_DIR := Vector3(-0.42, 1.05, 1.0)   # from the table toward the camera: front-left, above
const CAM_DIST := 205.0
const CAM_TARGET_Z := 4.0
const LEAN_MIN := 0.16                       # the wheel leans the camera between these (fractions of CAM_DIST);
                                             # 0.42 until 2026-11-08, closer now so a town's houses read
const LEAN_MAX := 1.0
const LEAN_STEP := 0.07

const HEX_R := 1.1547      # a hex's corner radius (pointy-top, 2 units across the flats)
const CLICK_SLOP := 6.0    # pixels a press may move and still count as a click
const BIOME_NAMES := {"sea": "Sea", "coast": "Coast", "grass": "Grassland", "forest": "Forest", "hills": "Hills",
	"mountain": "Mountains", "tavern_site": "Your tavern", "deadland": "Ash"}
const HINT := "Drag or WASD / arrows: slide the map   ·   Wheel: lean in / out   ·   Click a hex: details   ·   R: new world   ·   T: next world type"
const RUN_HINT := "Drag or WASD / arrows: slide the map   ·   Wheel: lean in / out   ·   Click a hex: details   ·   Click a gold mark to settle there"   # DRAFT
## The story scroll: where it lies, the longer table under both scrolls, where the camera looks with both in view and when
## it reads, how close the buttons go, and the ten seconds (the count itself, and each told event's stop). Words DRAFT.
const STORY_X := -94.5
const TABLE_LONG := 1.40
const TABLE_X := -27.5
const VIEW_X := -27.0
const VIEW_BACK := 1.04
const READ_AT := 12.0
const READ_DIR := Vector3(0.0, 1.0, 0.42)
const READ_DIST := 103.0
const MAP_LEAN := 0.62
const EVENT_LEAN := 0.36
const COUNT_SECONDS := 2.6
const STOP_SECONDS := 1.9
const STORY_WHEEL := 130.0
const TELL_HINT := "Click to skip the years"
const READ_HINT := "Wheel: roll the story   ·   Click a year: see where it happened   ·   Right click or Esc: back to the table"
## The places to settle (World Gen v2's settle_site records): their 2D marks, and how far their panel counts towns.
const SITE_GOLD := Color(0.98, 0.82, 0.38, 0.95)
const SITE_SHADE := Color(0.10, 0.07, 0.05, 0.80)
const RING_RED := Color(0.86, 0.22, 0.15)
const SITE_NEAR := 12
## What a place to settle might offer (2026-11-29, _work_lines): the stages (Tier 1, 2, 3), how many untied monuments it
## names at most, and the lines' words. DRAFT.
const STAGE_NAMES := ["Early", "Middle", "Late"]
## The paper and inks of the table's 2D UI: the hall's contract scroll's (one palette), each stage's tag [fill, letters],
## the tag's width, the scroll's margin, and the untied monuments' tag.
## The stage tags are one brown, darker the later (2026-12-03, Raphael: "a late game in red is good and it's red so a
## user will think it's bad"). Never the green / gold / red inks here: on the board those mean danger and success chance.
const BOARD := preload("res://scenes/world/world_map_board.gd")
const STAGE_TAGS := [[BOARD.SCROLL_SLOT, BOARD.INK], [BOARD.INK_SOFT, BOARD.SCROLL_PAPER], [BOARD.INK, BOARD.SCROLL_PAPER]]
const STAGE_TAG_W := 62.0
const SCROLL_MARGIN := 16.0
const WORK_ALSO_TAG := "Nearby"
const WORK_ALSO_TAG_INKS := [Color.TRANSPARENT, BOARD.INK_SOFT]   # an outline only: it is not a stage
## The click panel's width: any hex, and a place to settle (its longer lines wrap less).
const DETAIL_W := 320.0
const DETAIL_W_SITE := 420.0
const WORK_MONUMENTS_MAX := 3
const WORK_HEADER := "What you might find here"
const WORK_CLOSE := "%s close by"
const WORK_ALSO := "Also nearby: %s"
## new_run: game_config world_gen_tavern_sites, [least, most] places to settle per world (whole numbers 1..RUN_SITES_MAX).
const RUN_SITES_DEFAULT := Vector2i(20, 30)
const RUN_SITES_MAX := 60

var _paper_y := 0.0        # the window plane (the paper's top); the map's tile tops (its y = 0) sit on it
var _cam: Camera3D
var _sv: SubViewport
var _map_cam: Camera3D
var _map_light := []       # the map view's [Environment, sun, open sea's material]
var _map: Node3D = null
var _by_coord := {}        # Vector2i -> the map's record
var _home := Vector2i.ZERO
var _lo := Vector2.ZERO    # the map's extent (hex centres, x / z)
var _hi := Vector2.ZERO
var _pan := Vector2.ZERO   # where the map sits under the window (x / z); the point under the window's centre is -_pan
var _lean := LEAN_MAX
var _lean_target := LEAN_MAX
var _live := false         # the reveal is done: input on

var _paper_pivot: Node3D
var _right_roll: Node3D
var _window: MeshInstance3D
var _frame: Node3D

var _ui: CanvasLayer
var _outline: Control
var _hover_panel: PanelContainer
var _hover_label: Label
var _hint: Label
var _title: Label
var _subtitle: Label
var _detail: Control = null
var _hover_rec: Dictionary = {}
var _over_hill := false        # the mouse is on the hill in the air, not on the hole under it

var _mouse := Vector2(-1.0, -1.0)   # the last mouse position any mouse event carried
var _dragging := false
var _drag_moved := 0.0
var _drag_last := Vector3.ZERO
var _wm_script = null

var _sites: Array = []    # the world's places to settle (World Gen v2 records with settle_site), until one is settled
var _towns: Array = []    # its settlements (is_zone)
var _landmarks: Array = []    # its mission landmarks (World Gen v2 "landmark"): where landmark contracts go
var _monuments: Array = []    # its monuments (World Gen v2 "monument")
var _back_btn: Button = null      # new_run only
var _another_btn: Button = null
var _settled := false

## No years told: the story is on the scroll at once (the tests; the player clicks).
var skip_years := false
var _story: STORY_SCROLL = null   # new_run only
var _tale = null                  # the world's story (world_story.gd, with its "name"), or null until it is written
var _history: WORLD_HISTORY = null
var _story_thread: Thread = null
var _telling := false
var _skip := false
var _read := 0.0                  # 0 the table, 1 leaning over the story
var _read_target := 0.0
var _switch := {}                 # "story" / "map" -> its button
var _year_box: VBoxContainer
var _year: Label
var _told: Label
var _slip: PanelContainer         # the event the map shows, on a slip of paper beside its ring
var _slip_year: Label
var _slip_line: Label
var _ring_at = null               # the coord of that event's hex


func _ready() -> void:
	_wm_script = load(WORLD_MANAGER)
	if new_run:
		_read_run_config()
	_paper_y = TABLE_HEIGHT * TABLE_SCALE + PAPER_THICK
	_build_map_view()
	_build_table()
	_build_ui()
	if new_run:
		_build_run_buttons()
	_update_cameras()
	get_viewport().size_changed.connect(_fit_map_view)
	_hint.text = "Unrolling the map…"
	_spawn_map()   # the world builds while the scroll unrolls (2026-11-29: no load once the window opens)
	await get_tree().create_timer(0.6).timeout
	await _unroll(2.0)
	_window.visible = true
	_frame.visible = true
	_map.call("reveal_async")   # its own grass spins; the swap waits for the build if it isn't done yet
	if _story != null:
		_tell()


func _process(delta: float) -> void:
	_lean = lerpf(_lean, _lean_target, 1.0 - exp(-delta * 10.0))
	_read = lerpf(_read, _read_target, 1.0 - exp(-delta * 7.0))
	if _live:
		_set_pan(_pan)   # leaning out tightens the limit again
		if _read_target == 0.0:
			_key_pan(delta)
	_update_cameras()
	_update_hover()
	if _story != null:
		_take_story()
		_show_switch()


## A table left mid-history (Back) stops it and waits for its thread (a thread must be joined).
func _exit_tree() -> void:
	if _story_thread != null:
		_history.cancel = true
		_story_thread.wait_to_finish()
		_story_thread = null


# ── The map ───────────────────────────────────────────────────────────────────

## The real HexMapTest, inside the map view: its own camera, light and buttons are dropped (the table's camera and the
## map camera take over). It builds on the async path (HexMapGenerator.prepare_async: the records on a worker thread,
## the tiles a slice per frame), so no frame freezes (Raphael 2026-11-29: "a second of nothingness" before the spin).
## The first world builds behind the unrolling scroll and _ready() starts its reveal; Another world (R on the dev table)
## starts the spin on the shown world's tiles at once, and they turn over into the new world when it is built.
func _spawn_map() -> void:
	_live = false
	if _another_btn != null:
		_another_btn.disabled = true
	_close_detail()
	_hover_rec = {}
	var old: Node3D = _map
	var map = (load(HEX_MAP_SCENE) as PackedScene).instantiate()   # HexMapGenerator.gd: its fields are set by name
	for child_name in ["CanvasLayer", "Camera3D", "DirectionalLight3D"]:
		var n: Node = map.get_node_or_null(child_name)
		if n:
			map.remove_child(n)
			n.free()
	if use_world_gen_v2:
		map.set_script(load(WORLD_GEN_V2))   # extends HexMapGenerator: same reveal and tiles, a new world
		map.set("world_width", world_width)
		map.set("world_height", world_height)
		map.set("world_type", world_type)
		map.set("tavern_sites", tavern_sites)
	else:
		map.set("map_radius", map_radius)
	map.set("randomize_seed_on_generate", map_seed == 0)
	if map_seed != 0:
		map.set("map_seed", map_seed)
	map.set("deferred_reveal", true)   # _ready() builds nothing: prepare_async() below does, without a freeze
	map.connect("reveal_finished", _on_reveal_finished)
	map.connect("records_ready", _on_records_ready.bind(map, old == null))
	map.connect("swapped", _on_swapped.bind(map, old))
	map.connect("look_changed", func(): _light_map(map.call("is_painted")))   # dev key 5
	_sv.add_child(map)
	_map = map
	if _story != null:
		_tale = null
		_story.clear()
		_leave_story()
		_forget_event()
		_lean_target = LEAN_MAX   # both scrolls in view while the years are told
		map.set("hold_reveal", true)   # until then (_tell)
		map.set("hold_build", true)    # until the history has written its marks into the records (_take_story)
	_hint.text = "Inking the map…"
	map.call("prepare_async", old == null)   # first (it clears the map); runs on past its first frame
	if old != null:
		_by_coord.clear()   # the old world's marks and names go now; the new one's come with its tiles (_on_swapped)
		_sites.clear()
		_towns.clear()
		_title.visible = false
		_subtitle.text = ""
		map.call("reveal_async", old)   # the spin starts on this click; the new map frees the old one after
		if _story != null:
			_tell()


## The new world's records are built: index them now (the hover and the gold marks wait for _live, so nothing shows
## early, and the swap's frame stays light). The first world is also aimed and named at once (the scroll is still
## unrolling); another waits for its swap, so the old one doesn't jump while it spins.
func _on_records_ready(map: Node3D, first: bool) -> void:
	if map != _map:
		return
	_index(map.call("get_records"))
	if first:
		_aim_and_name()
	if _story != null:
		_history = WORLD_HISTORY.new()
		_history.take(map.call("get_records"))
		_story_thread = Thread.new()
		_story_thread.start(_write_story.bind(_history, int(map.get("map_seed")), str(map.get("world_name"))))


## The new tiles took the old world's place (mid-turn): aim the window and name it. (The new map frees the old one, a
## slice per frame, once it has settled.)
func _on_swapped(map: Node3D, old: Node3D) -> void:
	if map == _map and old != null:
		_aim_and_name()


func _aim_and_name() -> void:
	var home := HexGrid.offset_to_world(_home.x, _home.y)
	_set_pan(Vector2(-home.x, -home.z))   # the tavern under the window's centre
	_show_title()


## The world's name over the table (v2 names it; the old generator doesn't).
func _show_title() -> void:
	var wn := str(_map.get("world_name")) if use_world_gen_v2 and _map.get("world_name") != null else ""
	_title.text = wn
	_title.visible = wn != ""
	var kind := str(_map.get("world_kind")) if use_world_gen_v2 and _map.get("world_kind") != null else ""
	if new_run:
		_subtitle.text = KIND_NAMES.get(kind, "an island")
		if not _sites.is_empty():
			_subtitle.text += " · %d places to settle" % _sites.size()   # DRAFT
	else:
		_subtitle.text = "%s · seed %d" % [KIND_NAMES.get(kind, "an island"), int(_map.get("map_seed"))]


func _on_reveal_finished() -> void:
	_live = true
	_hint.text = RUN_HINT if new_run else HINT
	if _story != null:
		_year_box.visible = false
		_subtitle.visible = true
		_story.roll_to_start()
	if _another_btn != null:
		_another_btn.disabled = false


## The map's records by coord, its extent, its places to settle and towns. _home: the tavern, or (World Gen v2, before
## the player settles) the world's first place to settle, its tavern_coord: where the window opens.
func _index(records: Array) -> void:
	_by_coord.clear()
	_sites.clear()
	_towns.clear()
	_landmarks.clear()
	_monuments.clear()
	_lo = Vector2(INF, INF)
	_hi = Vector2(-INF, -INF)
	var centre_found := false
	for rec in records:
		var c: Vector2i = rec.coord
		_by_coord[c] = rec
		if rec.get("is_center", false):
			_home = c
			centre_found = true
		if rec.get("settle_site", false):
			_sites.append(rec)
		if rec.get("is_zone", false):
			_towns.append(rec)
		if rec.has("landmark"):
			_landmarks.append(rec)
		if rec.has("monument"):
			_monuments.append(rec)
		var w := HexGrid.offset_to_world(c.x, c.y)
		_lo = Vector2(minf(_lo.x, w.x), minf(_lo.y, w.z))
		_hi = Vector2(maxf(_hi.x, w.x), maxf(_hi.y, w.z))
	if not centre_found and _map != null and _map.get("tavern_coord") is Vector2i:
		_home = _map.get("tavern_coord")


## Keeps the window over the map: at most SEA_SLACK of open sea shows past the map's edge.
## Leaned in, the screen shows only the window's middle (about _lean of it), so the limit shrinks with the lean and
## every edge of the map can still come to the screen (2026-11-08, with the closer LEAN_MIN).
func _set_pan(p: Vector2) -> void:
	if _by_coord.is_empty():
		_pan = p
		return
	var k := clampf(_lean, LEAN_MIN, 1.0)
	_pan = Vector2(-_clamp_centre(-p.x, _lo.x - 1.0, _hi.x + 1.0, WIN_W * 0.5 * k),
		-_clamp_centre(-p.y, _lo.y - HEX_R, _hi.y + HEX_R, WIN_D * 0.5 * k))


## Where the window's centre may sit along one axis, given the map's extent [lo, hi] and the window's half size; a map
## narrower than the window stays centred.
func _clamp_centre(c: float, lo: float, hi: float, half: float) -> float:
	var a := lo - SEA_SLACK + half
	var b := hi + SEA_SLACK - half
	if a > b:
		return (lo + hi) * 0.5
	return clampf(c, a, b)


func _key_pan(delta: float) -> void:
	var f := 0.0
	var r := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		f += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		f -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		r += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		r -= 1.0
	if f == 0.0 and r == 0.0:
		return
	var fwd := -_cam.global_transform.basis.z
	fwd.y = 0.0
	var right := _cam.global_transform.basis.x
	right.y = 0.0
	var speed := key_pan_speed * lerpf(0.5, 1.0, inverse_lerp(LEAN_MIN, LEAN_MAX, _lean))
	var move := (fwd.normalized() * f + right.normalized() * r).normalized() * speed * delta
	# Looking further away means the map slides toward the camera.
	_set_pan(_pan - Vector2(move.x, move.z))


# ── Cameras ───────────────────────────────────────────────────────────────────

## The table camera leans along one line; the map camera copies its pose, shifted by the pan and the paper's height,
## so the map's tile tops land on the window plane in the table's own perspective.
func _update_cameras() -> void:
	var target := Vector3(0.0, _paper_y, CAM_TARGET_Z)
	var back := CAM_DIST * _lean
	if _story != null:   # both scrolls in view from afar; leaning in goes to the map
		var out := smoothstep(0.5, LEAN_MAX, _lean)
		target.x = VIEW_X * out
		back *= lerpf(1.0, VIEW_BACK, out)
	_cam.position = target + CAM_DIR.normalized() * back
	_cam.look_at(target, Vector3.UP)
	if _read > 0.001:
		var at := Vector3(STORY_X + READ_AT, _paper_y, 1.0)
		var over := Transform3D(Basis(), at + READ_DIR.normalized() * READ_DIST).looking_at(at, Vector3.UP)
		_cam.transform = _cam.transform.interpolate_with(over, _read)
	var t := _cam.global_transform
	t.origin -= Vector3(_pan.x, _paper_y, _pan.y)
	_map_cam.transform = t


func _fit_map_view() -> void:
	_sv.size = Vector2i(get_viewport().get_visible_rect().size)


# ── Input ─────────────────────────────────────────────────────────────────────

## Sees every mouse event first (the panel's button included) only to remember where the mouse is; consumes nothing.
func _input(event: InputEvent) -> void:
	var m := event as InputEventMouse
	if m:
		_mouse = m.position


func _unhandled_input(event: InputEvent) -> void:
	if _story != null and _story_input(event):
		return
	var mb := event as InputEventMouseButton
	if mb:
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_lean_target = clampf(_lean_target - LEAN_STEP, LEAN_MIN, LEAN_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_lean_target = clampf(_lean_target + LEAN_STEP, LEAN_MIN, LEAN_MAX)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				var hit = _plane_hit(mb.position)
				if _live and hit != null and _in_window(hit):
					_dragging = true
					_drag_moved = 0.0
					_drag_last = hit
			elif _dragging:
				_dragging = false
				if mb.button_index == MOUSE_BUTTON_LEFT and _drag_moved < CLICK_SLOP:
					_open_detail(_hex_at(mb.position))
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_close_detail()
		return
	var mm := event as InputEventMouseMotion
	if mm and _dragging:
		_drag_moved += mm.relative.length()
		var hit = _plane_hit(mm.position)
		if hit != null:
			var d: Vector3 = hit - _drag_last
			_set_pan(_pan + Vector2(d.x, d.z))
			_drag_last = hit
		return
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		if k.keycode == KEY_ESCAPE:
			_close_detail()
		elif new_run:
			return   # the dev keys below are the dev table's; New Game has its buttons
		elif k.keycode == KEY_R and _live:
			_spawn_map()
		elif k.keycode == KEY_T and _live and use_world_gen_v2:
			var at := WORLD_KINDS.find(world_type)
			world_type = WORLD_KINDS[(at + 1) % WORLD_KINDS.size()]
			_spawn_map()


## Where the mouse ray meets the window plane (the paper's top), or null.
func _plane_hit(screen_pos: Vector2, high := 0.0):
	var origin := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return null
	var t := (_paper_y + high - origin.y) / dir.y
	if t < 0.0:
		return null
	return origin + dir * t


func _in_window(p: Vector3) -> bool:
	return absf(p.x) <= WIN_W * 0.5 and absf(p.z) <= WIN_D * 0.5


## The record under the mouse, or {}. The hill in the air is before whatever lies behind it.
func _hex_at(screen_pos: Vector2) -> Dictionary:
	var up := _hex_on(screen_pos, MAP_MARKS.HIGH)
	_over_hill = MAP_MARKS.is_up(up)
	return up if _over_hill else _hex_on(screen_pos, 0.0)


## The hex under the mouse, `high` above the map: the nearest hex centre to the plane point, in the map's own coordinates.
func _hex_on(screen_pos: Vector2, high: float) -> Dictionary:
	var hit = _plane_hit(screen_pos, high)
	if hit == null or not _in_window(hit) or _by_coord.is_empty():
		return {}
	var m := Vector2(hit.x - _pan.x, hit.z - _pan.y)
	var tall := _hex_stretch()   # measured as if the hexes were regular, so the pick follows the hexes' drawn edges
	var row0 := roundi(m.y / HexGrid.ROW_STEP)
	var best := Vector2i.ZERO
	var best_d := INF
	for r in range(row0 - 1, row0 + 2):
		var off := HexGrid.ROW_OFFSET if r % 2 != 0 else 0.0
		var c0 := roundi((m.x - off) / HexGrid.COL_STEP)
		for c in range(c0 - 1, c0 + 2):
			var w := HexGrid.offset_to_world(c, r)
			var d := Vector2(w.x - m.x, (w.z - m.y) / tall).length_squared()
			if d < best_d:
				best_d = d
				best = Vector2i(c, r)
	if best_d > HEX_R * HEX_R:
		return {}
	return _by_coord.get(best, {})


## How far the map's look stretches its hexes along z (hex_look.gd: the painted look closes the gaps between the rows).
func _hex_stretch() -> float:
	return HEX_LOOK.ROW_STRETCH if _map != null and _map.call("is_painted") else 1.0


# ── Hover and details (2D only) ───────────────────────────────────────────────

func _update_hover() -> void:
	var rec: Dictionary = {}
	if _live and _read_target == 0.0 and _mouse.x >= 0.0 and not (_dragging and _drag_moved >= CLICK_SLOP):
		rec = _hex_at(_mouse)
	_hover_rec = rec
	if rec.is_empty():
		_hover_panel.visible = false
	else:
		_hover_label.text = _short_name(rec)
		_hover_panel.visible = true
		_hover_panel.reset_size()
		_hover_panel.position = _mouse + Vector2(18.0, 20.0)
	_outline.queue_redraw()


func _draw_outline() -> void:
	_draw_sites()
	_draw_ring()
	if _hover_rec.is_empty():
		return
	var c: Vector2i = _hover_rec.coord
	var w := HexGrid.offset_to_world(c.x, c.y)
	var corners := [Vector2(0.0, -HEX_R), Vector2(1.0, -HEX_R * 0.5), Vector2(1.0, HEX_R * 0.5),
		Vector2(0.0, HEX_R), Vector2(-1.0, HEX_R * 0.5), Vector2(-1.0, -HEX_R * 0.5)]
	var pts := PackedVector2Array()
	var tall := _hex_stretch()
	for k in corners:
		var o := Vector3(w.x + k.x + _pan.x, _paper_y + 0.05 + (MAP_MARKS.HIGH if _over_hill else 0.0), w.z + k.y * tall + _pan.y)
		if _cam.is_position_behind(o):
			return
		pts.append(_cam.unproject_position(o))
	pts.append(pts[0])
	_outline.draw_polyline(pts, OUTLINE, 2.5, true)


## The places to settle, as 2D gold marks over the window (UI cues stay 2D), sized to a hex at the current lean; the
## hovered one larger. Drawn once the reveal is done.
func _draw_sites() -> void:
	if not _live or _sites.is_empty():
		return
	for s in _sites:
		var sc: Vector2i = s.coord
		var sw := HexGrid.offset_to_world(sc.x, sc.y)
		var p := Vector3(sw.x + _pan.x, _paper_y + 0.05, sw.z + _pan.y)
		if not _in_window(p) or _cam.is_position_behind(p):
			continue
		var at := _cam.unproject_position(p)
		var hex_px := at.distance_to(_cam.unproject_position(p + Vector3(1.0, 0.0, 0.0)))
		var r := clampf(hex_px * (0.95 if is_same(s, _hover_rec) else 0.7), 5.0, 16.0)
		_outline.draw_circle(at, r + 2.0, SITE_SHADE)
		_outline.draw_arc(at, r, 0.0, TAU, 28, SITE_GOLD, 2.0, true)
		_outline.draw_circle(at, maxf(r * 0.3, 2.0), SITE_GOLD)


## The hover's one line: the most particular name the hex has (settlement, river, lake, forest, range), else its terrain.
func _short_name(rec: Dictionary) -> String:
	if rec.get("is_ruin", false) and not rec.get("ruin_discovered", false):
		return "Unknown Ruins"
	if rec.get("is_center", false):
		return "Your tavern"
	if rec.get("settle_site", false):
		return "A place to settle"   # DRAFT
	var place := MAP_PLACES.short_line(rec)   # a settlement with its size, or a monument's name
	if place != "":
		return place
	if rec.get("is_zone", false):
		return str(rec.get("location_name", "Settlement"))
	if int(rec.get("river_mask", 0)) != 0 and str(rec.get("river", "")) != "":
		return str(rec.river)
	if str(rec.get("feature", "")) != "":
		return str(rec.feature)
	return _terrain(rec)


func _terrain(rec: Dictionary) -> String:
	if rec.get("is_lake", false):
		return "Lake"
	var biome := str(rec.get("biome", ""))
	var t: String = BIOME_NAMES.get(biome, biome.capitalize())
	if int(rec.get("river_mask", 0)) != 0:
		t += " by a river" if not rec.get("is_center", false) else ""
	return t


## The click panel (a popup: freed on close, never hidden): a parchment scroll like the hall's contract scroll
## (world_map_board.gd's paper and inks; 2026-11-29, Raphael: "ux ui that"). Its facts in soft ink; a place to settle
## then says what it might offer, stage by stage (a tag, darker the later the stage, one row per place, a rule between stages);
## then the contract line, Settle here (the wax-red button) and Close. DRAFT text throughout.
func _open_detail(rec: Dictionary) -> void:
	_close_detail()
	if rec.is_empty():
		return
	var site: bool = rec.get("settle_site", false)
	var width: float = DETAIL_W_SITE if site else DETAIL_W
	var inner := width - 2.0 * SCROLL_MARGIN
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0.0)
	panel.add_theme_stylebox_override("panel", _scroll_style())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var title := _ink(_short_name(rec), 22, BOARD.INK, inner)
	box.add_child(title)
	var c: Vector2i = rec.coord
	var facts: Array = ["Terrain: %s" % _terrain(rec)]
	if str(rec.get("region", "")) != "":
		facts.append("Land: %s" % rec.region)
	if str(rec.get("river", "")) != "" and title.text != str(rec.river):
		facts.append("River: %s" % rec.river)
	if str(rec.get("feature", "")) != "" and title.text != str(rec.feature):
		facts.append(str(rec.feature))
	if site:
		facts.append_array(_site_lines(rec))
	facts.append_array(MAP_PLACES.detail_lines(rec))
	if not new_run:
		facts.append("Hex %d, %d" % [c.x, c.y])   # the dev table's
	if not rec.get("is_center", false) and _map != null and _sites.is_empty():   # a tavern stands: how far from it
		var d: int = _map.call("_hex_distance", _home, c)   # HexMapGenerator's (offset coords, static)
		var per_day: float = 3.0
		var dm := get_node_or_null("/root/DataManager")
		if dm:
			per_day = float(dm.get_config("mission_hexes_per_day", 3.0))
		facts.append("From the tavern: %d hexes, about %d days out" % [d, maxi(1, ceili(d / maxf(per_day, 0.1)))])
	for f in facts:
		box.add_child(_ink(f, 14, BOARD.INK_SOFT, inner))
	if site:
		var work := _work_sections(rec)
		if not work.stages.is_empty() or not work.also.is_empty():
			box.add_child(_rule(BOARD.INK, 0.45, 2))
			box.add_child(_ink(WORK_HEADER, 15, BOARD.INK_GOLD, inner))
			for i in work.stages.size():
				if i > 0:
					box.add_child(_rule(BOARD.INK_SOFT, 0.3, 1))
				var st: Dictionary = work.stages[i]
				box.add_child(_stage_row(STAGE_NAMES[st.tier - 1], STAGE_TAGS[st.tier - 1], st.items, inner))
			if not work.also.is_empty():
				box.add_child(_rule(BOARD.INK_SOFT, 0.3, 1))
				box.add_child(_stage_row(WORK_ALSO_TAG, WORK_ALSO_TAG_INKS, work.also, inner))
	box.add_child(_rule(BOARD.INK, 0.45, 2))
	box.add_child(_ink(_contract_line(rec), 14, BOARD.INK, inner))
	if not new_run:
		box.add_child(_ink("Mission types: shown here once missions use the big map", 13, BOARD.INK_SOFT, inner))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	if new_run and _can_settle(rec):
		var settle_btn := Button.new()
		settle_btn.name = "SettleButton"
		settle_btn.text = "Settle here"   # DRAFT
		settle_btn.focus_mode = Control.FOCUS_NONE
		settle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(settle_btn, true)
		settle_btn.pressed.connect(_on_settle_pressed.bind(rec))
		buttons.add_child(settle_btn)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(close, false)
	close.pressed.connect(_close_detail)
	buttons.add_child(close)
	box.add_child(buttons)
	_ui.add_child(panel)
	panel.reset_size()
	_place_detail(panel)
	panel.resized.connect(_place_detail.bind(panel))   # its wrapped lines settle after this frame: keep it on screen
	_detail = panel


## One stage of what a place might offer: its tag (tag_inks: [fill, letters], edged in soft ink) and one row per place,
## "what  ·  where" (the place in soft ink).
func _stage_row(tag_text: String, tag_inks: Array, items: Array, inner: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var tag := Label.new()
	tag.text = tag_text.to_upper()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", tag_inks[1])
	var ts := StyleBoxFlat.new()
	ts.bg_color = tag_inks[0]
	ts.border_color = BOARD.INK_SOFT
	ts.set_border_width_all(1)
	ts.set_corner_radius_all(3)
	ts.content_margin_left = 5.0
	ts.content_margin_right = 5.0
	ts.content_margin_top = 1.0
	ts.content_margin_bottom = 1.0
	tag.add_theme_stylebox_override("normal", ts)
	tag.custom_minimum_size = Vector2(STAGE_TAG_W, 0.0)
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(tag)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in items:
		var t := RichTextLabel.new()
		t.bbcode_enabled = true
		t.fit_content = true
		t.scroll_active = false
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(inner - STAGE_TAG_W - 8.0, 0.0)
		t.add_theme_font_size_override("normal_font_size", 14)
		t.add_theme_color_override("default_color", BOARD.INK)
		t.text = "%s[color=#%s]  ·  %s[/color]" % [str(it.what).replace("[", "[lb]"), BOARD.INK_SOFT.to_html(false),
			str(it.where).replace("[", "[lb]")]
		list.add_child(t)
	row.add_child(list)
	return row


## A line of ink, wrapped at `width`.
func _ink(text: String, font_size: int, color: Color, width: float) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0.0)   # a wrap width up front, so the panel sizes to its text
	return l


## A ruled line across the scroll.
func _rule(color: Color, alpha: float, height: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(color, alpha)
	r.custom_minimum_size = Vector2(0.0, float(height))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The click panel at the screen's right edge, 24 px in, whatever size its lines settle to (2026-11-29: a long line
## once pushed it past the edge), lifted when it would run off the bottom, and scaled down to fit a window shorter than
## it (the busiest place to settle is ~710 px tall).
func _place_detail(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	var vp := get_viewport().get_visible_rect().size
	var k := minf(1.0, (vp.y - 16.0) / maxf(panel.size.y, 1.0))
	panel.scale = Vector2(k, k)
	var shown := panel.size * k
	panel.position = Vector2(maxf(vp.x - shown.x - 24.0, 8.0), maxf(minf(90.0, vp.y - shown.y - 8.0), 8.0))


func _contract_line(rec: Dictionary) -> String:
	if rec.get("is_center", false):
		return "Your guild's home"
	if rec.get("settle_site", false):
		return "Your tavern could stand here"   # DRAFT
	if rec.get("is_zone", false):
		return "A settlement: it posts its own contracts"
	if rec.get("is_ruin", false):
		return "Nobody has been inside"
	if rec.get("beyond", false):
		return MAP_PLACES.BEYOND_CONTRACTS
	if MAP_MARKS.is_up(rec):
		return "No contracts up there"   # DRAFT
	if str(rec.get("biome", "")) == "sea":
		return "No contracts at sea"
	if _wm_script != null and _wm_script.is_mission_eligible(rec):
		return "Contracts can be posted here"
	return "No contracts here"


func _close_detail() -> void:
	if _detail != null and is_instance_valid(_detail):
		_detail.queue_free()
	_detail = null


# ── New Game (new_run) ────────────────────────────────────────────────────────

## new_run: World Gen v2 at game_config's size and type, a new seed every time.
func _read_run_config() -> void:
	var dm := get_node_or_null("/root/DataManager")
	var w = dm.get_config("world_gen_width", RUN_SIZE_DEFAULT.x) if dm else RUN_SIZE_DEFAULT.x
	var h = dm.get_config("world_gen_height", RUN_SIZE_DEFAULT.y) if dm else RUN_SIZE_DEFAULT.y
	var t = dm.get_config("world_gen_type", "random") if dm else "random"
	var s = dm.get_config("world_gen_tavern_sites", [RUN_SITES_DEFAULT.x, RUN_SITES_DEFAULT.y]) if dm \
		else [RUN_SITES_DEFAULT.x, RUN_SITES_DEFAULT.y]
	var run := run_world(w, h, t, s)
	for warning in run.warnings:
		push_warning("[MapTable] game_config " + str(warning))
	use_world_gen_v2 = true
	world_width = run.width
	world_height = run.height
	world_type = run.type
	tavern_sites = run.sites
	map_seed = 0


## game_config's world_gen_width / world_gen_height (whole numbers, RUN_SIZE_MIN..RUN_SIZE_MAX), world_gen_type
## ("random" or one of WORLD_KINDS) and world_gen_tavern_sites ([least, most], whole numbers 1..RUN_SITES_MAX); a bad
## value falls back to the default with a warning. Static for the suite.
static func run_world(width, height, kind, sites = [20, 30]) -> Dictionary:
	var out := {"width": RUN_SIZE_DEFAULT.x, "height": RUN_SIZE_DEFAULT.y, "type": "random", "sites": RUN_SITES_DEFAULT,
		"warnings": []}
	var whole := func(v, lo: int, hi: int) -> bool:
		return (v is int or v is float) and float(v) == floorf(float(v)) and int(v) >= lo and int(v) <= hi
	if sites is Array and sites.size() == 2 and whole.call(sites[0], 1, RUN_SITES_MAX) \
			and whole.call(sites[1], 1, RUN_SITES_MAX) and int(sites[0]) <= int(sites[1]):
		out.sites = Vector2i(int(sites[0]), int(sites[1]))
	else:
		out.warnings.append("world_gen_tavern_sites = %s is not [least, most], whole numbers from 1 to %d; using [%d, %d]"
			% [str(sites), RUN_SITES_MAX, RUN_SITES_DEFAULT.x, RUN_SITES_DEFAULT.y])
	for spec in [["width", width, "world_gen_width"], ["height", height, "world_gen_height"]]:
		var v = spec[1]
		if (v is int or v is float) and float(v) == floorf(float(v)) and int(v) >= RUN_SIZE_MIN and int(v) <= RUN_SIZE_MAX:
			out[spec[0]] = int(v)
		else:
			out.warnings.append("%s = %s is not a whole number from %d to %d; using %d"
				% [spec[2], str(v), RUN_SIZE_MIN, RUN_SIZE_MAX, out[spec[0]]])
	if kind is String and (kind == "random" or kind in WORLD_KINDS):
		out.type = kind
	else:
		out.warnings.append("world_gen_type = %s is not \"random\" or one of %s; using random" % [str(kind), WORLD_KINDS])
	return out


## Whether the player may settle at this hex: one of the world's places to settle, or (a world without them) its tavern.
func _can_settle(rec: Dictionary) -> bool:
	return rec.get("settle_site", false) or (_sites.is_empty() and rec.get("is_center", false))


## What a place to settle shows before you choose (the old plan's visible indicators; its hidden consequences are not
## built): the water beside it, the nearest town and how many towns lie within SITE_NEAR steps. DRAFT words.
func _site_lines(rec: Dictionary) -> Array:
	var c: Vector2i = rec.coord
	var water := []
	for nb in _map.call("_neighbors_of", c):
		var o = _by_coord.get(nb)
		if not o is Dictionary:
			continue
		var w := ""
		if int(o.get("river_mask", 0)) != 0:
			w = "a river"
		elif o.get("is_lake", false):
			w = "a lake"
		elif str(o.get("biome", "")) == "sea":
			w = "the sea"
		if w != "" and not w in water:
			water.append(w)
	var lines := ["By %s" % " and ".join(PackedStringArray(water)) if not water.is_empty() else "Inland"]
	var nearest: Dictionary = {}
	var nearest_d := 1 << 30
	var near := 0
	for z in _towns:
		var d: int = _map.call("_hex_distance", c, z.coord)
		if d < nearest_d:
			nearest_d = d
			nearest = z
		if d <= SITE_NEAR:
			near += 1
	if not nearest.is_empty():
		lines.append("Nearest town: %s, %s" % [str(nearest.get("location_name", "a town")), _hexes(nearest_d)])
	lines.append("%s within %d hexes" % ["No town" if near == 0 else ("1 town" if near == 1 else "%d towns" % near), SITE_NEAR])
	return lines


## What a place to settle might offer (Raphael 2026-11-29: "it must appear as if it is possible to get missions like
## that, not always a true thing ... to incite players to choose locations because of the monuments around them": the
## old settlement-choice plan's visible indicators), as {"stages": [{"tier", "items": [{"what", "where"}]}], "also":
## [{"what", "where"}]}. By stage (STAGE_NAMES: the templates' tiers), each template tied to a place (mission_types.json
## "landmark", "monument", "posted_by": "town") with the nearest such place it could go to from here by WorldManager's
## own rule (its distance band, LANDMARK_SLACK of give; a town's contract lands beside the town, so a hex more either
## way), said with its "teaser" (a place's teasers joined); a Tier 1 landmark none of is in reach is still offered close
## by (settling makes sure of one: World Gen v2's EARLY_LANDMARKS). "also": the monuments within SITE_NEAR none of those
## named. Contracts are rolled at random: these are possibilities, never promises. Empty without DataManager or
## WorldManager. DRAFT words.
func _work_sections(rec: Dictionary) -> Dictionary:
	var out := {"stages": [], "also": []}
	var dm := get_node_or_null("/root/DataManager")
	var wm := get_node_or_null("/root/WorldManager")
	if dm == null or wm == null or not wm.has_method("_distance_band_for") or _map == null:
		return out
	var c: Vector2i = rec.coord
	var early: Array = load(WORLD_GEN_V2).EARLY_LANDMARKS
	var types = dm.get("mission_types")
	var templates = types.get("mission_templates", []) if types is Dictionary else []
	var heads := _towns.filter(func(z): return str(z.get("town_tier", "")) != "city_quarter")   # a city once, not per quarter
	var by_stage := {}   # tier -> {place key: {"teasers": [...], "where": "..."}}, in the order found
	var named := {}      # monument ids a stage already names
	for m in templates:
		if not m is Dictionary or str(m.get("teaser", "")) == "":
			continue
		var band: Vector2 = wm.call("_distance_band_for", m, 1 << 20)
		var reach: Vector2 = _wm_script.reach_for(m, band)
		var lo := reach.x
		var hi := reach.y
		var kind := str(m.get("landmark", ""))
		var kinds = m.get("monument", [])
		var place := {}
		if kind != "":
			var lm := _nearest_in(_landmarks, c, lo, hi, func(r): return str(r.landmark) == kind)
			if not lm.is_empty():
				place = {"key": str(lm.rec.id), "where": "%s, %s" % [str(lm.rec.get("landmark_name", kind)), _hexes(lm.d)]}
			elif kind in early:
				place = {"key": "close:" + kind, "where": WORK_CLOSE % MAP_PLACES.KIND_WORDS.get(kind, kind)}
		elif kinds is Array and not kinds.is_empty():
			var mo := _nearest_in(_monuments, c, lo, hi, func(r): return str(r.monument) in kinds)
			if not mo.is_empty():
				named[str(mo.rec.id)] = true
				place = {"key": str(mo.rec.id), "where": "%s, %s" % [MAP_PLACES.short_line(mo.rec), _hexes(mo.d)]}
		elif str(m.get("posted_by", "")) == "town":
			var tw := _nearest_in(heads, c, lo - 1.0, hi + 1.0, func(_r): return true)
			if not tw.is_empty():
				place = {"key": str(tw.rec.id), "where": "%s, %s" % [str(tw.rec.get("location_name", "a town")), _hexes(tw.d)]}
		if place.is_empty():
			continue
		var tier := clampi(int(m.get("tier", 1)), 1, STAGE_NAMES.size())
		var stage: Dictionary = by_stage.get(tier, {})
		if not stage.has(place.key):
			stage[place.key] = {"teasers": [], "where": place.where}
		if not str(m.teaser) in stage[place.key].teasers:
			stage[place.key].teasers.append(str(m.teaser))
		by_stage[tier] = stage
	for tier in range(1, STAGE_NAMES.size() + 1):
		if not by_stage.has(tier):
			continue
		var items := []
		for key in by_stage[tier]:
			var e: Dictionary = by_stage[tier][key]
			items.append({"what": _and_list(e.teasers), "where": e.where})
		out.stages.append({"tier": tier, "items": items})
	var near := []
	for mo in _monuments:
		var d: int = _map.call("_hex_distance", c, mo.coord)
		if d <= SITE_NEAR and not named.has(str(mo.id)):
			near.append([d, mo])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for pair in near.slice(0, WORK_MONUMENTS_MAX):
		out.also.append({"what": MAP_PLACES.short_line(pair[1]), "where": _hexes(pair[0])})
	return out


## _work_sections() as text lines: the header, "Early: what (where); what (where)", ..., "Also nearby: ..."; [] when it
## has nothing (the suite reads these).
func _work_lines(rec: Dictionary) -> Array:
	var s := _work_sections(rec)
	var lines := []
	for st in s.stages:
		var parts := PackedStringArray(st.items.map(func(i): return "%s (%s)" % [i.what, i.where]))
		lines.append("%s: %s" % [STAGE_NAMES[st.tier - 1], "; ".join(parts)])
	if not s.also.is_empty():
		lines.append(WORK_ALSO % ", ".join(PackedStringArray(s.also.map(func(i): return "%s (%s)" % [i.what, i.where]))))
	return [WORK_HEADER] + lines if not lines.is_empty() else []


## The record in `list` nearest `c` between lo and hi hexes that `ok` accepts: {"rec", "d"}, or {}.
func _nearest_in(list: Array, c: Vector2i, lo: float, hi: float, ok: Callable) -> Dictionary:
	var best := {}
	var best_d := 1 << 30
	for r in list:
		if not ok.call(r):
			continue
		var d: int = _map.call("_hex_distance", c, r.coord)
		if d >= lo and d <= hi and d < best_d:
			best_d = d
			best = {"rec": r, "d": d}
	return best


## "a", "a and b", "a, b and c".
static func _and_list(items: Array) -> String:
	if items.size() <= 1:
		return "" if items.is_empty() else str(items[0])
	return "%s and %s" % [", ".join(PackedStringArray(items.slice(0, items.size() - 1))), str(items[-1])]


## "1 hex", "7 hexes".
static func _hexes(n: int) -> String:
	return "1 hex" if n == 1 else "%d hexes" % n


## new_run: makes `site` the tavern (World Gen v2's settle_at(): the Prior Ruins beside it, the other places cleared),
## hands the world to WorldManager with it as the centre, and returns true; false (nothing changed or stored) before
## the reveal ends, twice, or for a hex that isn't a place to settle. No site = the one the window opened on. The hall
## loads after, in _on_settle_pressed(), so the suite can settle without leaving the scene.
func settle(site: Dictionary = {}) -> bool:
	if not new_run or not _live or _map == null or _settled:
		return false
	if site.is_empty():
		site = _by_coord.get(_home, {})
	if not _can_settle(site):
		push_warning("[MapTable] settle: %s is not a place to settle; nothing stored" % str(site.get("id", "?")))
		return false
	var wm := get_node_or_null("/root/WorldManager")
	if wm == null or not wm.has_method("set_generated_world"):
		push_warning("[MapTable] settle: WorldManager.set_generated_world() is missing; nothing stored")
		return false
	if site.get("settle_site", false):
		if not _map.has_method("settle_at") or not _map.call("settle_at", site):
			push_warning("[MapTable] settle: %s could not be made the tavern; nothing stored" % str(site.get("id", "?")))
			return false
		_sites.clear()
	_home = site.coord
	var records: Array = _map.call("get_records")
	wm.set_generated_world(records, site, _tale if _tale is Dictionary else {})
	_settled = true
	print("[MapTable] settled: \"%s\" (%s), %d hexes, the tavern at %s" % [_title.text, _subtitle.text, records.size(), str(_home)])
	return true


func _on_settle_pressed(site: Dictionary = {}) -> void:
	if settle(site):
		_close_detail()
		get_tree().change_scene_to_file(TAVERN_SCENE)


func _on_back_pressed() -> void:
	# 2026-12-11 (5.1's deferred bug): the new run never began, as the naming screen's Back says (cancel_new_run),
	# else Continue would run the hall's new-run branch on the loaded run (a first save, the opening panels).
	var gm := get_node_or_null("/root/GameManager")
	if new_run and gm and gm.has_method("cancel_new_run"):
		gm.cancel_new_run()
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_another_pressed() -> void:
	if _live:
		_spawn_map()


func _build_run_buttons() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(24.0, 24.0)
	box.add_theme_constant_override("separation", 8)
	_ui.add_child(box)
	_back_btn = _run_button("← Back", _on_back_pressed)   # DRAFT words
	box.add_child(_back_btn)
	_another_btn = _run_button("Another world", _on_another_pressed)
	_another_btn.disabled = true   # until the first reveal ends
	box.add_child(_another_btn)
	_build_story_ui()


func _run_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(190.0, 42.0)
	b.focus_mode = Control.FOCUS_NONE   # the keys slide the map; they never press these
	_style_button(b, false)   # a paper tab (2026-11-29)
	b.pressed.connect(on_press)
	return b


# ── The story of the world (new_run) ──────────────────────────────────────────

## On its own thread: the world's 300 years, then the big events out of them. {"name"} alone when there are none.
## "marks": what it left on the map, for _take_story() alone.
static func _write_story(history: WORLD_HISTORY, seed_: int, world_name: String) -> Dictionary:
	var lived := history.live(seed_)
	var story: Dictionary = WORLD_STORY.tell(history) if lived else {}
	story["name"] = world_name
	story["marks"] = history.marks() if lived else []
	return story


## The thread is done: its marks go into the map's records (the tiles are made after), its story on the scroll, unseen
## until its years are told.
func _take_story() -> void:
	if _story_thread == null or _story_thread.is_alive():
		return
	var story = _story_thread.wait_to_finish()
	_story_thread = null
	_history = null
	_tale = story if story is Dictionary else {"name": _title.text}   # an error in the history: a world without a story
	MAP_MARKS.write(_by_coord, _tale.get("marks", []))
	_tale.erase("marks")
	_index(_map.call("get_records"))   # a ruin is no town any more
	_map.set("hold_build", false)
	_story.write(str(_tale.name), _tale.get("events", []))


## Counts the years under the world's name while the tiles spin, then lets them land. A told event stops the count; every
## event is inked on the scroll as its year goes by. About ten seconds; a click ends it.
func _tell() -> void:
	var map := _map
	_telling = true
	_skip = skip_years
	_subtitle.visible = false
	_year.text = ""
	_told.text = ""
	_year_box.visible = true
	_hint.text = TELL_HINT
	while _tale == null:
		if not await _next_frame():
			return
	if not await _next_frame():   # the page has laid its lines out
		return
	_title.text = str(_tale.name)
	_title.visible = true
	var events: Array = _tale.get("events", [])
	var years := float(_tale.get("years", 0))
	var y := 0.0
	var done := 0
	while y < years and not _skip:
		if not await _next_frame():
			return
		y = minf(y + get_process_delta_time() * years / COUNT_SECONDS, years)
		while done < events.size() and events[done].y <= y and not _skip:
			var e: Dictionary = events[done]
			_story.ink(done)
			done += 1
			if e.told:
				y = float(e.y)
				_year.text = "Year %d" % int(e.y)
				_told.text = e.text
				_told.modulate.a = 0.0
				create_tween().tween_property(_told, "modulate:a", 1.0, 0.2)
				var left := STOP_SECONDS
				while left > 0.0 and not _skip:
					if not await _next_frame():
						return
					left -= get_process_delta_time()
		_year.text = "Year %d" % int(y)
	while done < events.size():
		_story.ink(done, 0.0 if _skip else 0.35)
		done += 1
	if not events.is_empty():
		_year.text = "Year %d" % int(years)
		_told.text = "Today"   # DRAFT
	_telling = false
	_hint.text = "Inking the map…"
	map.set("hold_reveal", false)


## Waits one frame; false when the table has left the tree (Back): the coroutine stops there.
func _next_frame() -> bool:
	if not is_inside_tree():
		return false
	await get_tree().process_frame
	return is_inside_tree()


## The clicks and the wheel that are the story's: true when this event was one.
func _story_input(event: InputEvent) -> bool:
	var mb := event as InputEventMouseButton
	var key := event as InputEventKey
	var tap: bool = key != null and key.pressed and not key.echo
	if _telling:
		if (mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT) or (tap and key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
			_skip = true
			return true
		return false
	var reading := _read_target > 0.0
	if tap and key.keycode == KEY_ESCAPE and reading:
		_leave_story()
		return true
	if not (mb and mb.pressed) or not _live:
		return false
	var hit = _plane_hit(mb.position)
	var over: bool = hit != null and _story.covers(hit)
	if not reading and not over:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_forget_event()
		return false
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP: _story.roll(-STORY_WHEEL)
		MOUSE_BUTTON_WHEEL_DOWN: _story.roll(STORY_WHEEL)
		MOUSE_BUTTON_RIGHT: _leave_story()
		MOUSE_BUTTON_LEFT:
			var row: int = _story.row_at(hit) if over else -1
			if not reading:
				_open_story()
			elif row >= 0:
				show_event(row)
			elif not over:
				_leave_story()
	return true


func _open_story() -> void:
	_close_detail()
	_forget_event()
	_read_target = 1.0
	_hint.text = READ_HINT


func _open_map() -> void:
	_leave_story()
	_lean_target = MAP_LEAN


func _leave_story() -> void:
	_read_target = 0.0
	if _live:
		_hint.text = RUN_HINT


func _forget_event() -> void:
	_ring_at = null
	_slip.visible = false


## Back to the map, which slides to where event `i` happened: a red ring, and its words beside it.
func show_event(i: int) -> void:
	var e: Dictionary = _tale.events[i]
	_leave_story()
	_slip_year.text = "Year %d" % int(e.y)
	_slip_line.text = e.text
	_slip.size = Vector2.ZERO   # as small as its words
	_lean_target = EVENT_LEAN
	_ring_at = Vector2i(int(e.at[0]), int(e.at[1]))
	var w := HexGrid.offset_to_world(_ring_at.x, _ring_at.y)
	var up := CAM_DIR * _height_at(_ring_at) / CAM_DIR.y   # the camera sees what is high up farther back
	create_tween().tween_method(_set_pan, _pan, Vector2(up.x - w.x, up.z - w.z), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## How high over the map the hex at `c` is drawn.
func _height_at(c: Vector2i) -> float:
	return MAP_MARKS.HIGH if MAP_MARKS.is_up(_by_coord.get(c, {})) else 0.0


func _draw_ring() -> void:
	if _slip == null:
		return
	_slip.visible = false
	if _ring_at == null or not _live or _read > 0.3:
		return
	var w := HexGrid.offset_to_world(_ring_at.x, _ring_at.y)
	var high := _height_at(_ring_at)
	var p := Vector3(w.x + _pan.x, _paper_y + 0.05 + high, w.z + _pan.y)
	if not _in_window(p) or _cam.is_position_behind(p):
		return
	var at := _cam.unproject_position(p)
	var hex_px := at.distance_to(_cam.unproject_position(p + _cam.global_transform.basis.x))
	var r := maxf(26.0, hex_px * (4.2 if high > 0.0 else 1.5)) + 3.0 * sin(Time.get_ticks_msec() / 260.0)
	_outline.draw_arc(at, r, 0.0, TAU, 48, SITE_SHADE, 8.0, true)
	_outline.draw_arc(at, r, 0.0, TAU, 48, RING_RED, 4.0, true)
	var room := get_viewport().get_visible_rect().size - _slip.size - Vector2(16.0, 60.0)
	_slip.position = Vector2(at.x + r + 18.0 if at.x + r + 18.0 < room.x else at.x - r - 18.0 - _slip.size.x, clampf(at.y - _slip.size.y * 0.5, 110.0, maxf(room.y, 110.0)))
	_slip.visible = true


## The one you are looking at is pressed in, in dark ink; from afar, neither is.
func _show_switch() -> void:
	for k in _switch:
		var b: Button = _switch[k]
		b.disabled = _telling or not _live
		var here: bool = _read_target > 0.0 if k == "story" else _read_target == 0.0 and _lean_target < 0.8
		if b.has_meta("here") and b.get_meta("here") == here:
			continue
		b.set_meta("here", here)
		_style_button(b, false)
		if here:
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, _button_box(BOARD.INK_SOFT, BOARD.INK))
			for s in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(s, BOARD.SCROLL_PAPER)
		b.add_theme_font_override("font", STORY_SCROLL.HEAD_FONT)
		b.add_theme_font_size_override("font_size", 25)


## The year and its event under the world's name, the slip beside a ring, and the two buttons (Raphael 2026-12-27: "give a
## visible button to switch from log to map").
func _build_story_ui() -> void:
	_year_box = VBoxContainer.new()
	_year_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_year_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_year_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_year_box.offset_top = 62.0
	_year = _over_label(STORY_SCROLL.HEAD_FONT, 40, GOLD)
	_told = _over_label(STORY_SCROLL.HAND_FONT, 30, Color(0.95, 0.90, 0.80))
	_told.custom_minimum_size.x = 980.0
	_told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_year_box.add_child(_year)
	_year_box.add_child(_told)
	_year_box.visible = false
	_ui.add_child(_year_box)

	_slip = PanelContainer.new()
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.add_theme_stylebox_override("panel", _panel_style(0.98))
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE   # a click on the slip is a click on the map
	col.add_theme_constant_override("separation", 0)
	_slip_year = _ink("", 26, BOARD.INK_RED, 0.0)
	_slip_year.add_theme_font_override("font", STORY_SCROLL.HEAD_FONT)
	_slip_year.autowrap_mode = TextServer.AUTOWRAP_OFF
	_slip_line = _ink("", 22, BOARD.INK, 380.0)
	_slip_line.add_theme_font_override("font", STORY_SCROLL.HAND_FONT)
	col.add_child(_slip_year)
	col.add_child(_slip_line)
	_slip.add_child(col)
	_slip.visible = false
	_ui.add_child(_slip)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -58.0
	bar.add_theme_constant_override("separation", 0)
	for spec in [["story", "The story", _open_story], ["map", "The map", _open_map]]:   # DRAFT words
		var b := Button.new()
		b.text = spec[1]
		b.custom_minimum_size = Vector2(190.0, 58.0)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[2])
		bar.add_child(b)
		_switch[spec[0]] = b
	_ui.add_child(bar)
	_show_switch()


func _over_label(font: Font, px: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	l.add_theme_constant_override("outline_size", 8)
	return l


# ── Building ──────────────────────────────────────────────────────────────────

func _build_map_view() -> void:
	_sv = SubViewport.new()
	_sv.name = "MapView"
	_sv.own_world_3d = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sv.msaa_3d = get_viewport().msaa_3d
	_sv.screen_space_aa = get_viewport().screen_space_aa
	add_child(_sv)
	_fit_map_view()

	var we := WorldEnvironment.new()
	we.environment = _environment(SEA)
	_sv.add_child(we)
	var sun := _sun()
	_sv.add_child(sun)

	# the sea past the world's edge: the map slides over open water, never over nothing
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000.0, 4000.0)
	sea.mesh = plane
	sea.position.y = -0.25   # just under the water tiles' tops (-0.2)
	sea.material_override = _mat(SEA)
	_sv.add_child(sea)
	# the painted look lights the map itself (hex_look.gd); the table keeps its own light
	_map_light = [we.environment, sun, sea.material_override]
	var look: Array = HEX_LOOK.read_config(get_node_or_null("/root/DataManager"))
	_light_map(look[0] and look[1] == HEX_LOOK.PAINTED)

	_map_cam = Camera3D.new()
	_map_cam.fov = CAM_FOV
	_map_cam.far = 3000.0
	_sv.add_child(_map_cam)
	_map_cam.current = true


func _light_map(painted: bool) -> void:
	HEX_LOOK.light(_map_light[0], _map_light[1], _map_light[2], painted)


func _build_table() -> void:
	var we := WorldEnvironment.new()
	we.environment = _environment(BACKGROUND)
	add_child(we)
	add_child(_sun())

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1200.0, 1200.0)
	floor_mi.mesh = plane
	floor_mi.material_override = _mat(FLOOR)
	add_child(floor_mi)

	var table: Node3D = (load(TABLE_SCENE) as PackedScene).instantiate()
	table.scale = Vector3.ONE * TABLE_SCALE
	table.rotation_degrees.y = 90.0   # its long side along x
	add_child(table)
	if new_run:
		table.scale.z *= TABLE_LONG
		table.position.x = TABLE_X
		_story = STORY_SCROLL.new()
		_story.name = "StoryScroll"
		_story.position = Vector3(STORY_X, TABLE_HEIGHT * TABLE_SCALE, 0.0)
		add_child(_story)
		_story.build(_paper_mat(), WOOD_DARK, PAPER.darkened(0.12))

	# the scroll: a sheet that grows from the left roller while the right roller rolls across
	var table_top := TABLE_HEIGHT * TABLE_SCALE
	_paper_pivot = Node3D.new()
	_paper_pivot.position = Vector3(-SCROLL_W * 0.5, table_top, 0.0)
	_paper_pivot.scale = Vector3(0.02, 1.0, 1.0)
	add_child(_paper_pivot)
	var paper := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(SCROLL_W, PAPER_THICK, SCROLL_D)
	paper.mesh = box
	paper.position = Vector3(SCROLL_W * 0.5, PAPER_THICK * 0.5, 0.0)
	paper.material_override = _paper_mat()
	_paper_pivot.add_child(paper)
	add_child(_roller(Vector3(-SCROLL_W * 0.5, table_top + ROLL_R, 0.0)))
	_right_roll = _roller(Vector3(-SCROLL_W * 0.5 + 2.0 * ROLL_R, table_top + ROLL_R, 0.0))
	add_child(_right_roll)

	# the frame round the window (the sketch's border), shown once the scroll is open
	_frame = Node3D.new()
	_frame.visible = false
	add_child(_frame)
	var y := _paper_y + FRAME_H * 0.5
	for side in [-1.0, 1.0]:
		_frame.add_child(_bar(Vector3(WIN_W + 2.0 * FRAME_W, FRAME_H, FRAME_W),
			Vector3(0.0, y, side * (WIN_D + FRAME_W) * 0.5)))
		_frame.add_child(_bar(Vector3(FRAME_W, FRAME_H, WIN_D), Vector3(side * (WIN_W + FRAME_W) * 0.5, y, 0.0)))

	# the window: the map view, shown through the paper
	_window = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(WIN_W, WIN_D)
	_window.mesh = quad
	_window.position.y = _paper_y + 0.02
	var wm := ShaderMaterial.new()
	wm.shader = load(WINDOW_SHADER)
	wm.render_priority = 1
	wm.set_shader_parameter("map_view", _sv.get_texture())
	_window.material_override = wm
	_window.visible = false
	add_child(_window)

	_cam = Camera3D.new()
	_cam.fov = CAM_FOV
	_cam.far = 3000.0
	add_child(_cam)
	_cam.current = true


func _unroll(seconds: float) -> void:
	var start_x := _right_roll.position.x
	var end_x := SCROLL_W * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_paper_pivot, "scale:x", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_roll, "position:x", end_x, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_right_roll, "rotation:z", -(end_x - start_x) / ROLL_R, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _story != null:
		_story.unroll(seconds)
	await tw.finished


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)

	_outline = Control.new()
	_outline.set_anchors_preset(Control.PRESET_FULL_RECT)
	_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outline.draw.connect(_draw_outline)
	_ui.add_child(_outline)

	_hover_panel = PanelContainer.new()
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.add_theme_stylebox_override("panel", _panel_style(0.96))
	_hover_panel.visible = false
	_hover_label = Label.new()
	_hover_label.add_theme_font_size_override("font_size", 15)
	_hover_label.add_theme_color_override("font_color", BOARD.INK)
	_hover_panel.add_child(_hover_label)
	_ui.add_child(_hover_panel)

	var hint_panel := PanelContainer.new()
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", _panel_style(0.94))
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_panel.offset_left = 16.0
	hint_panel.offset_bottom = -12.0
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", BOARD.INK)
	hint_panel.add_child(_hint)
	_ui.add_child(hint_panel)

	# the world's name over the table (2D, like every other cue here)
	var head := VBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.set_anchors_preset(Control.PRESET_CENTER_TOP)
	head.grow_horizontal = Control.GROW_DIRECTION_BOTH
	head.offset_top = 14.0
	head.add_theme_constant_override("separation", 0)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 36)
	_title.add_theme_color_override("font_color", GOLD)
	_title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	_title.add_theme_constant_override("outline_size", 8)
	_title.visible = false
	head.add_child(_title)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 15)
	_subtitle.add_theme_color_override("font_color", Color(0.85, 0.80, 0.70, 0.9))
	_subtitle.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
	_subtitle.add_theme_constant_override("outline_size", 5)
	head.add_child(_subtitle)
	_ui.add_child(head)


# ── Pieces ────────────────────────────────────────────────────────────────────

func _environment(background: Color) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.47, 0.40)
	env.ambient_light_energy = 0.55
	return env


## The same sun in both worlds, so the map and the table are lit alike.
func _sun() -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 600.0
	sun.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	return sun


func _roller(pos: Vector3) -> Node3D:
	var r := Node3D.new()
	r.position = pos
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ROLL_R
	cyl.bottom_radius = ROLL_R
	cyl.height = SCROLL_D + 1.0
	body.mesh = cyl
	body.rotation_degrees.x = 90.0
	body.material_override = _mat(PAPER.darkened(0.12))
	r.add_child(body)
	for side in [-1.0, 1.0]:
		var knob := MeshInstance3D.new()
		var k := CylinderMesh.new()
		k.top_radius = ROLL_R * 0.55
		k.bottom_radius = ROLL_R * 0.55
		k.height = 4.0
		knob.mesh = k
		knob.rotation_degrees.x = 90.0
		knob.position = Vector3(0.0, 0.0, side * (SCROLL_D * 0.5 + 2.5))
		knob.material_override = _mat(WOOD_DARK)
		r.add_child(knob)
	return r


func _bar(size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = _mat(FRAME_INK)
	return mi


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


func _paper_mat() -> StandardMaterial3D:
	var m := _mat(Color.WHITE)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.noise = noise
	var g := Gradient.new()
	g.set_color(0, PAPER.darkened(0.10))
	g.set_color(1, PAPER.lightened(0.06))
	tex.color_ramp = g
	m.albedo_texture = tex
	return m


## The table's 2D UI on paper (2026-11-29, Raphael: the buttons "need to be redone" in the game's art direction): the
## hover tag and the hint strip are small parchment slips, alpha their paper's opacity.
func _panel_style(alpha: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(BOARD.SCROLL_PAPER, alpha)
	s.border_color = BOARD.SCROLL_EDGE
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 5.0
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	s.shadow_size = 4
	return s


## The click panel's scroll: the hall's contract-scroll paper, its rolled ends top and bottom, a shadow on the table.
func _scroll_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = BOARD.SCROLL_PAPER
	s.border_color = BOARD.SCROLL_EDGE
	s.set_border_width_all(2)
	s.border_width_top = 10      # the rolled ends
	s.border_width_bottom = 10
	s.set_corner_radius_all(4)
	s.set_content_margin_all(SCROLL_MARGIN)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0.0, 4.0)
	return s


## A paper button (a parchment tab, its sides rolled in the scroll's edge ink: Back, Another world, Close) or a wax one
## (sealing-wax red with paper letters: Settle here, the one that decides). Hover darkens the paper or warms the wax;
## disabled fades both.
func _style_button(b: Button, wax: bool) -> void:
	var base: Color = BOARD.INK_RED if wax else BOARD.SCROLL_PAPER
	var edge: Color = BOARD.INK_RED.darkened(0.4) if wax else BOARD.SCROLL_EDGE
	var letters: Color = BOARD.SCROLL_PAPER if wax else BOARD.INK
	b.add_theme_stylebox_override("normal", _button_box(base, edge))
	b.add_theme_stylebox_override("hover", _button_box(base.lightened(0.12) if wax else BOARD.SCROLL_SLOT, edge if wax else BOARD.INK))
	b.add_theme_stylebox_override("pressed", _button_box(base.darkened(0.18), edge))
	b.add_theme_stylebox_override("disabled", _button_box(Color(base, 0.5), Color(edge, 0.5)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, letters)
	b.add_theme_color_override("font_disabled_color", Color(letters, 0.55))
	b.add_theme_font_size_override("font_size", 16)


func _button_box(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.border_width_left = 6      # the rolled sides, like a small scroll's
	s.border_width_right = 6
	s.set_corner_radius_all(3)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0.0, 2.0)
	return s
