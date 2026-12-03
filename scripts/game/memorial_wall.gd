# memorial_wall.gd — the wall of the fallen (Story 19.3, DM-13…DM-16): on the hall's back wall, on the guild dais, a plaque
# for every adventurer who fell, all runs, the oldest top left, under a shield and a header between two candles. A Major Arcana card's hero has a dark frame with the card
# large; anyone else a brass plate. One who fell in this run in the last days has a lit candle under it. Placeholder bodies
# built here from data/legacy/memorial.json, each replaced by a scene named there (Story 25.18's art).
# It builds at load, and again when someone more has fallen, but never while the morning's reports are to come or on screen:
# a plaque can't tell of a death before they do. It looks twice a second, because nothing is sent when they end.
# Stand there: the plaque in the nearest column is marked and the prompt names them (the words on a plaque are too small for
# the hall's camera); E opens the Codex on that hero's record, the hall frozen (the lectern's pattern, codex_lectern.gd, and
# its one E: ReadZone claimed with the scene's ZonePromptUI). With nobody fallen there is the crest, the header and no prompt.
# Reads the codex in memory and the deck; writes nothing. No physics body; loaded by path (no class name).
extends Node3D

const RECORDS := preload("res://scripts/legacy/fallen_records.gd")
const CONFIG := preload("res://scripts/legacy/memorial_config.gd")
const HALL_DRESSING := preload("res://scripts/game/hall_dressing.gd")
const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")
const BOOK_SCRIPT := "res://scripts/menus/codex_menu.gd"
const COOLDOWN := 0.5            # seconds after the book closes before E opens it again
const LOOK_SECONDS := 0.5        # how often it looks for someone more
const EDGE := 0.02               # metres of a plaque's edge showing round its face
const CREST_SCALE := 0.88        # the hall dressing's shield, its sword's pommel clear of the header's words
const HEADER_CANDLE_X := 0.86    # the header's two candles, left and right of its plate (the wall's light)
const HEADER_CANDLE_ENERGY := 0.8
const HEADER_CANDLE_RANGE := 2.6
const CANDLE_HEIGHT := 0.2       # the candle prop is scaled to this
const CANDLE_ENERGY := 0.35
const CANDLE_RANGE := 1.4

## Set before _ready (the tests); else the save system's codex and the data manager's deck, read at each build.
var codex = null
var deck = null

var records: Array = []          # the fallen shown, oldest first: records[i] hangs on Plaque_<i>
var highlighted := -1            # the plaque the player is at (-1: not at the wall, or no plaque)

@onready var _zone: Area3D = $ReadZone
@onready var _anchor: Marker3D = $Anchor
@onready var _plaques: Node3D = $Plaques

var _wall: Dictionary = {}       # memorial.json's `wall`
var _text: Dictionary = {}
var _slots: Array = []
var _built := -1                 # how many had fallen at the last build (-1: not built yet)
var _look := 0.0
var _player: Node3D = null
var _prompt_ui: Node = null
var _prompt := ""                # the claimed prompt ("": not claimed)
var _cooldown := 0.0
var _book: Node = null
var _mats: Dictionary = {}

static var warnings := 0         # how often a fallback was warned about (the tests count it)
static var _warned: Dictionary = {}


# --- the rules (pure) ---

## Where `count` plaques hang: {slots: [{pos (local), column, row}], shown: [indexes into the oldest-first list], hidden}:
## oldest top left, row by row; over columns x rows the newest.
static func wall_slots(count: int, cfg: Dictionary) -> Dictionary:
	var columns := maxi(1, int(cfg.columns))
	var most := columns * maxi(1, int(cfg.rows))
	var hidden := maxi(0, count - most)
	var slots: Array = []
	for i in mini(count, most):
		var column := i % columns
		var row := i / columns
		slots.append({"column": column, "row": row, "pos": Vector3((column - (columns - 1) * 0.5) * float(cfg.pitch[0]),
			float(cfg.top_row_y) - float(cfg.floor_y) - row * float(cfg.pitch[1]), 0.0)})
	return {"slots": slots, "shown": range(hidden, count), "hidden": hidden}


## FR-96: a Major Arcana card's hero hangs in the Major frame; any other card, or none the deck knows, the Minor plate.
static func plaque_tier(card: Dictionary) -> String:
	return "major" if card.get("arcana") is String and card.arcana == "major" else "minor"


## The plaque in the column nearest `player_x` (the wall's space), in that column the newest; -1 with no plaque.
static func nearest_plaque(player_x: float, slots: Array) -> int:
	var best := -1
	var best_d := INF
	for i in slots.size():
		var d := absf(player_x - slots[i].pos.x)
		if d <= best_d + 0.0001:   # a later row of the same column is newer
			best_d = minf(best_d, d)
			best = i
	return best


## The words on a plaque; a line whose day or class isn't known is left out. The name goes in last (braces stay).
static func plaque_text(entry: Dictionary, template: String) -> String:
	var day = entry.get("death_day", entry.get("day_fallen"))
	var has_day := day is int or day is float
	var out: Array = []
	for line in template.split("\n"):
		if (line.contains("{day}") and not has_day) or (line.contains("{class}") and _word(entry.get("class")) == ""):
			continue
		out.append(line.replace("{day}", str(int(day)) if has_day else "").replace("{class}", _word(entry.get("class"))).replace("{name}", _word(entry.get("name"))))
	return "\n".join(out)


static func prompt_text(entry: Dictionary, template: String) -> String:
	return template.replace("{class}", _word(entry.get("class"))).replace("{name}", _word(entry.get("name")))


static func rebuilt_line(shown: int, hidden: int) -> String:
	return "[MemorialWall] rebuilt: %d plaques (%d not shown)" % [shown, hidden]


static func _word(v) -> String:
	return "" if v == null else str(v)


static func _warn_once(key: String, what: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	warnings += 1
	push_warning("[MemorialWall] fallback: " + what)


# --- the wall ---

func _ready() -> void:
	var cfg := CONFIG.config()
	_wall = cfg.wall
	_text = cfg.text
	_dress()
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)
	if _reveal_over():
		rebuild()
	# The hall adds its ZonePromptUI in its own _ready (two frames after load), so look for a while (the cat's pattern).
	for i in 30:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_prompt_ui = ZONE_PROMPT_UI.find(get_tree())
		if _prompt_ui:
			_sync_prompt()
			return


## The crest, the header and the zone: what stands before the first death.
func _dress() -> void:
	var floor_y := float(_wall.floor_y)
	$Crest.position = Vector3(0, float(_wall.crest_y) - floor_y, 0)
	$Crest.scale = Vector3.ONE * CREST_SCALE
	$Crest.add_child(HALL_DRESSING.crest())
	var header: Node3D = $Header
	header.position = Vector3(0, float(_wall.header_y) - floor_y, 0)
	var plate: MeshInstance3D = $Header/Plate
	plate.material_override = _mat("header", _wall.placeholder.header)
	var words: Label3D = $Header/Label
	words.text = str(_text.wall_header)
	words.modulate = _color(_wall.placeholder.text)
	var body := _swap("header_scene", str(_wall.header_scene))
	if body:
		header.add_child(body)
		plate.visible = false
	for side in [-1.0, 1.0]:
		var ledge := _box(Vector3(0.15, 0.03, 0.16), _mat("ledge", _wall.placeholder.frame), Vector3(side * HEADER_CANDLE_X, -0.075, 0.08))
		ledge.name = "LedgeLeft" if side < 0.0 else "LedgeRight"
		header.add_child(ledge)
		var candle := HALL_DRESSING._candle(Vector3(side * HEADER_CANDLE_X, -0.06, 0.09), HEADER_CANDLE_ENERGY, HEADER_CANDLE_RANGE, Vector3(0, 0.2, 0.25))
		candle.name = "CandleLeft" if side < 0.0 else "CandleRight"
		header.add_child(candle)
	var box := BoxShape3D.new()
	box.size = _vec(_wall.zone.size)
	_zone.position = Vector3.ZERO
	var shape: CollisionShape3D = $ReadZone/CollisionShape3D
	shape.shape = box
	shape.position = _vec(_wall.zone.center)
	_anchor.position = Vector3(shape.position.x, 0, shape.position.z + box.size.z * 0.5)


## Every plaque again, from the codex as it is now.
func rebuild() -> void:
	for c in _plaques.get_children():
		_plaques.remove_child(c)
		c.queue_free()
	var book := _codex()
	var oldest_first := RECORDS.fallen_entries(book)
	oldest_first.reverse()
	var plan := wall_slots(oldest_first.size(), _wall)
	_slots = plan.slots
	records = plan.shown.map(func(i): return oldest_first[i])
	var gm := get_node_or_null("/root/GameManager")
	var today := int(gm.get("current_day")) if gm else 0
	var cards := _deck()
	var run := RECORDS.now_run(book)
	var glow := _candle_scale()
	for i in records.size():
		var fresh: bool = RECORDS.weathering(records[i], run, today, CONFIG.config().weathering) == "fresh"
		_plaques.add_child(_plaque(i, records[i], RECORDS.card_of(cards, records[i].get("tarot_card", "")), fresh, glow))
	_built = oldest_first.size()
	highlighted = -1
	_mark()
	_sync_prompt()
	print(rebuilt_line(records.size(), plan.hidden))


## The plaque records[i] hangs on.
func plaque(i: int) -> Node3D:
	return _plaques.get_node_or_null("Plaque_%d" % i)


func highlight_color() -> Color:
	return _color(_wall.placeholder.highlight)


func _plaque(i: int, entry: Dictionary, card: Dictionary, fresh: bool, glow: float) -> Node3D:
	var tier := plaque_tier(card)
	var size := Vector2(float(_wall.plaque_size[tier][0]), float(_wall.plaque_size[tier][1]))
	var p := Node3D.new()
	p.name = "Plaque_%d" % i
	p.position = _slots[i].pos
	p.set_meta("tier", tier)
	var body := _swap("plaque_scenes." + tier, str(_wall.plaque_scenes[tier]))
	var own := Node3D.new()
	own.name = "PlaceholderBody"
	own.visible = body == null
	var edge := _box(Vector3(size.x, size.y, 0.03), _mat("plaque_%s_edge" % tier, _wall.placeholder["brass_edge" if tier == "minor" else "frame_edge"]), Vector3(0, 0, 0.015))
	edge.name = "Edge"
	own.add_child(edge)
	var face := _box(Vector3(size.x - EDGE * 2.0, size.y - EDGE * 2.0, 0.03), _mat("plaque_" + tier, _wall.placeholder["brass" if tier == "minor" else "frame"]), Vector3(0, 0, 0.022))
	face.name = "Face"
	own.add_child(face)
	p.add_child(own)
	if body:
		p.add_child(body)
	# the card: the whole height of a Major's frame, smaller on a plate
	var art_h := size.y - EDGE * (3.0 if tier == "major" else 4.0)
	var art := PortraitSocket.resolve_card_art({"class": _word(entry.get("class")), "portrait": str(card.get("portrait", ""))})
	var tex: Texture2D = art.texture
	var art_w := art_h * (float(tex.get_width()) / maxf(1.0, tex.get_height()))
	var art_x := -size.x * 0.5 + EDGE * 1.75 + art_w * 0.5
	var field := _quad(Vector2(art_w, art_h), _mat("card", str(PortraitSocket.card_config().get("field_color", "#231c18"))), Vector3(art_x, 0, 0.04))
	field.name = "Field"
	p.add_child(field)
	var ink := StandardMaterial3D.new()
	ink.resource_name = "placeholder_memorial_art"
	ink.albedo_texture = tex
	ink.albedo_color = art.tint
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.alpha_scissor_threshold = 0.5
	ink.roughness = 1.0
	var picture := _quad(Vector2(art_w, art_h), ink, Vector3(art_x, 0, 0.044))
	picture.name = "Art"
	p.add_child(picture)
	var left := art_x + art_w * 0.5 + EDGE * 0.5
	var width := size.x * 0.5 - EDGE * 1.25 - left
	var words := _label(plaque_text(entry, str(_text.plaque)), width)
	words.name = "Label"
	words.position = Vector3(left, 0, 0.044)   # a left-aligned Label3D starts at its own position
	p.add_child(words)
	if tier == "major" and card.get("epitaph") is String and card.epitaph != "":
		var last := _label(card.epitaph, width)
		last.name = "Epitaph"
		last.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		last.position = Vector3(left, -size.y * 0.5 + EDGE * 1.5, 0.044)
		p.add_child(last)
		words.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		words.position.y = size.y * 0.5 - EDGE * 1.5
	if fresh:
		_light(p, size, glow)
	return p


## A fresh plaque's ledge and its candle, at its right corner so the card stays clear; the light joins the hall's candles
## (tavern_candle, hidden until the mood lights them; `glow` how bright they burn now).
func _light(p: Node3D, size: Vector2, glow: float) -> void:
	var at := Vector3(size.x * 0.5 - 0.07, -size.y * 0.5, 0.07)
	var ledge := _box(Vector3(0.14, 0.02, 0.1), _mat("ledge", _wall.placeholder.frame), at + Vector3(0, -0.01, 0))
	ledge.name = "Ledge"
	p.add_child(ledge)
	var candle := Node3D.new()
	candle.name = "Candle"
	candle.position = at
	var path := str(_wall.candle)
	var prop = load(path) if ResourceLoader.exists(path) else null
	if prop is Mesh:
		var mesh := MeshInstance3D.new()
		mesh.mesh = prop
		mesh.scale = Vector3.ONE * (CANDLE_HEIGHT / maxf(0.01, (prop as Mesh).get_aabb().size.y))
		candle.add_child(mesh)
	elif prop is PackedScene:
		candle.add_child((prop as PackedScene).instantiate())
	else:
		_warn_once("candle=" + path, "the candle '%s' doesn't load; a light without it" % path)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0, CANDLE_HEIGHT + 0.06, 0.1)
	light.light_color = HALL_DRESSING.CANDLE_COLOR
	light.omni_range = CANDLE_RANGE
	light.set_meta("base_energy", CANDLE_ENERGY)
	light.light_energy = CANDLE_ENERGY * glow
	light.visible = glow > 0.0005
	light.shadow_enabled = false
	light.add_to_group("tavern_candle")
	candle.add_child(light)
	p.add_child(candle)


## How bright the hall's candles burn now (a wall built while they do lights its own the same).
func _candle_scale() -> float:
	for l in get_tree().get_nodes_in_group("tavern_candle"):
		if l is OmniLight3D and l.visible and float(l.get_meta("base_energy", 0.0)) > 0.0 and not is_ancestor_of(l):
			return l.light_energy / float(l.get_meta("base_energy"))
	return 0.0


## The scene at a swap path: "" none; one that doesn't load: none, warned about once.
func _swap(key: String, path: String) -> Node:
	if path == "":
		return null
	var scene = load(path) if ResourceLoader.exists(path) else null
	if scene is PackedScene:
		var inst := (scene as PackedScene).instantiate()
		inst.name = "Body"
		return inst
	_warn_once("%s=%s" % [key, path], "%s '%s' doesn't load; the placeholder stays" % [key, path])
	return null


func _label(text: String, width: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = 0.0009
	l.font_size = 38
	l.outline_size = 8
	l.outline_modulate = _color(_wall.placeholder.frame)
	l.modulate = _color(_wall.placeholder.text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.shaded = true   # lit by the room, not glowing
	l.width = width / l.pixel_size
	return l


func _mat(key: String, color: String) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = "placeholder_memorial_" + key
		m.albedo_color = _color(color)
		m.roughness = 0.85
		_mats[key] = m
	return _mats[key]


static func _box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, mat, pos)


static func _quad(size: Vector2, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _mesh(mesh, mat, pos)


static func _mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _color(v) -> Color:
	return Color.from_string(str(v), Color(0.5, 0.45, 0.35))


static func _vec(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))


func _codex() -> Dictionary:
	if codex is Dictionary:
		return codex
	var ss := get_node_or_null("/root/SaveSystem")
	var data = ss.get("codex_data") if ss else null
	return data if data is Dictionary else {}


func _deck() -> Array:
	if deck is Array:
		return deck
	var dm := get_node_or_null("/root/DataManager")
	return dm.get_tarot_deck() if dm else []


# --- when it builds again ---

## The morning's reports are over: none to come, none on screen.
func _reveal_over() -> bool:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("has_pending_briefing"):
		return false
	return get_tree().get_nodes_in_group("morning_briefing").all(func(n): return n.is_queued_for_deletion())


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_look += delta
	if _look >= LOOK_SECONDS:
		_look = 0.0
		if _reveal_over() and RECORDS.fallen_entries(_codex()).size() != _built:
			rebuild()
	_mark()


# --- the player at the wall ---

## Mark the plaque the player is at, and name them in the prompt.
func _mark() -> void:
	var now := -1
	if _player != null and is_instance_valid(_player):
		now = nearest_plaque(to_local(_player.global_position).x, _slots)
	if now == highlighted:
		return
	highlighted = now
	for i in records.size():
		var p := plaque(i)
		var on := i == now
		(p.get_node("Label") as Label3D).outline_modulate = highlight_color() if on else _color(_wall.placeholder.frame)
		var tier := str(p.get_meta("tier"))
		(p.get_node("PlaceholderBody/Edge") as MeshInstance3D).material_override = _mat("highlight", _wall.placeholder.highlight) if on \
			else _mat("plaque_%s_edge" % tier, _wall.placeholder["brass_edge" if tier == "minor" else "frame_edge"])
	_sync_prompt()


## The claimed prompt: the marked hero's (else the newest's), none without a plaque.
func _sync_prompt() -> void:
	if _prompt_ui == null or not is_instance_valid(_prompt_ui):
		return
	if records.is_empty():
		if _prompt != "":
			_prompt_ui.release(_zone)
			_prompt = ""
		return
	var words := prompt_text(records[highlighted if highlighted >= 0 else records.size() - 1], str(_text.wall_prompt))
	if words != _prompt:
		_prompt = words
		_prompt_ui.claim(_zone, words, _anchor)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo() and can_read():
		get_viewport().set_input_as_handled()
		interact()


## The player is at the wall, someone hangs there, E is its (the prompt UI's owner), and nothing else holds the player.
func can_read() -> bool:
	if records.is_empty() or highlighted < 0 or _player == null or not is_instance_valid(_player) or not is_inside_tree() or get_tree().paused:
		return false
	if _cooldown > 0.0 or is_book_open() or not get_tree().get_nodes_in_group("dialogue_open").is_empty():
		return false
	if _prompt_ui != null and is_instance_valid(_prompt_ui) and not _prompt_ui.owns_e(_zone):
		return false
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.get("game_over_active"):
		return false
	if ZONE_PROMPT_UI.modal_open(get_tree()):
		return false
	for p in get_tree().get_nodes_in_group("patrons"):   # a waiting patron takes E first (zone_interactions)
		if p.has_method("can_be_served_by") and p.can_be_served_by(_player.global_position):
			return false
	return true


## Open the book on the marked hero's record, the hall frozen while it is open. One book at a time; never over a fall.
func interact() -> void:
	if records.is_empty() or is_book_open() or not is_inside_tree() or get_tree().paused:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.get("game_over_active"):
		return
	var entry: Dictionary = records[highlighted if highlighted >= 0 else records.size() - 1]
	var book = load(BOOK_SCRIPT).new()
	book.pause_world = true
	book.opened_from = "wall"
	book.start_chapter = "fallen"
	book.start_focus = {"id": entry.get("id"), "name": entry.get("name"), "hire_day": entry.get("hire_day")}
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	host.add_child(book)
	_book = book
	_cooldown = COOLDOWN
	book.closed.connect(_on_book_closed, CONNECT_ONE_SHOT)


func is_book_open() -> bool:
	return _book != null and is_instance_valid(_book) and not _book.is_queued_for_deletion() and not _book.is_closing()


func _on_book_closed() -> void:
	_book = null
	_cooldown = COOLDOWN


func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		_player = body


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_player = null
