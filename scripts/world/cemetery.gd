# cemetery.gd — the guild's cemetery (Story 19.2, DM-17…DM-19): a walled plot in ExteriorWorld's clearing north of the
# tavern, a gravestone for every adventurer who fell, all runs. The lore stones stand in the back row (data/legacy/
# lore_graves.json: graves from before the first campaign, never generated); in front of them three rows of heroes,
# oldest at the back left, newest nearest the gate; over the plot's size the newest stay (the book keeps everyone). A
# stone weathers with its age (fallen_records.gd weathering): fresh ones are pale with a mound of raw earth, old ones dark.
# Stand at a stone: the prompt names the dead (the words on a stone are too small for the camera); E on a hero's grave
# opens the Codex on their record (the tree paused: the exterior has no set_world_frozen), E on a lore stone shows its
# card (stone_card.gd; time runs on). One E never does two things: a grave acts only while ZonePromptUI.owns_e(its zone).
# Placeholder bodies built here from data/legacy/memorial.json `cemetery`, each replaced by a scene named there (Story
# 25.18's E1-E3). It builds once, at _ready: the exterior is loaded by walking out, so every death is already written.
# Reads the codex in memory, the deck and the lore file; writes nothing. Loaded by path (no class name).
extends Node3D

const RECORDS := preload("res://scripts/legacy/fallen_records.gd")
const CONFIG := preload("res://scripts/legacy/memorial_config.gd")
const ZONE_PROMPT_UI := preload("res://scripts/game/ZonePromptUI.gd")
const BOOK_SCRIPT := "res://scripts/menus/codex_menu.gd"
const CARD_SCRIPT := "res://scripts/ui/stone_card.gd"
const LORE_PATH := "res://data/legacy/lore_graves.json"
const COOLDOWN := 0.5            # seconds after the book or a card closes before E reads again
const TOP_BLOCK := 0.18          # the height of a stone's narrower top block
const TOP_WIDTH := 0.7           # its width, of the slab's

## Set before _ready (the tests); else the save system's codex, the data manager's deck and the lore file.
var codex = null
var deck = null
var lore = null

var graves: Array = []           # every stone built: {node, zone, anchor, kind ("hero" / "lore"), entry, prompt}
var hidden := 0                  # the fallen with no stone (over the plot's size)

@onready var _graves: Node3D = $Graves
@onready var _border: Node3D = $Border
@onready var _gate: Marker3D = $Gate

var _cfg: Dictionary = {}        # memorial.json's `cemetery`
var _text: Dictionary = {}
var _prompt_ui: Node = null
var _cooldown := 0.0
var _book: Node = null
var _card: Node = null
var _mats: Dictionary = {}

static var warnings := 0         # how often a fallback was warned about (the tests count it)
static var _warned: Dictionary = {}


# --- the rules (pure) ---

## Where `count` heroes lie: {slots: [{pos (local), row, column}], shown: [indexes into the oldest-first list], hidden}:
## the back row first, left to right (seen from the gate), oldest first; over columns x rows the newest.
static func plots(count: int, cfg: Dictionary) -> Dictionary:
	var columns := maxi(1, int(cfg.columns))
	var rows: Array = cfg.hero_rows_z
	var most := columns * rows.size()
	var gone := maxi(0, count - most)
	var slots: Array = []
	for i in mini(count, most):
		var column := i % columns
		var row := i / columns
		slots.append({"row": row, "column": column, "pos": Vector3(column_x(column, cfg), 0.0, float(rows[row]))})
	return {"slots": slots, "shown": range(gone, count), "hidden": gone}


## Where the lore stones stand: the back row, each on its own `column`; one off the row, or on a taken column, is left out.
static func lore_slots(stones: Array, cfg: Dictionary) -> Array:
	var columns := maxi(1, int(cfg.columns))
	var taken := {}
	var out: Array = []
	for i in stones.size():
		var s = stones[i]
		if not (s is Dictionary) or not (s.get("column") is int or s.get("column") is float):
			continue
		var column := int(s.column)
		if column < 0 or column >= columns or taken.has(column):
			continue
		taken[column] = true
		out.append({"index": i, "column": column, "pos": Vector3(column_x(column, cfg), 0.0, float(cfg.lore_row_z))})
	return out


static func column_x(column: int, cfg: Dictionary) -> float:
	return (column - (maxi(1, int(cfg.columns)) - 1) * 0.5) * float(cfg.pitch_x)


## The plot's wall, local: [{name, size, pos}], the gate's opening in the middle of the +z side.
static func border_segments(cfg: Dictionary) -> Array:
	var b: Dictionary = cfg.border
	var w := float(b.size[0])
	var d := float(b.size[1])
	var h := float(b.height)
	var t := float(b.thickness)
	var side := maxf(0.0, (w - float(b.gate_width)) * 0.5)
	return [
		{"name": "Wall_North", "size": Vector3(w + t, h, t), "pos": Vector3(0.0, h * 0.5, -d * 0.5)},
		{"name": "Wall_West", "size": Vector3(t, h, d - t), "pos": Vector3(-w * 0.5, h * 0.5, 0.0)},
		{"name": "Wall_East", "size": Vector3(t, h, d - t), "pos": Vector3(w * 0.5, h * 0.5, 0.0)},
		{"name": "Wall_SouthWest", "size": Vector3(side + t * 0.5, h, t), "pos": Vector3(-(w * 0.5 + t * 0.5) + (side + t * 0.5) * 0.5, h * 0.5, d * 0.5)},
		{"name": "Wall_SouthEast", "size": Vector3(side + t * 0.5, h, t), "pos": Vector3((w * 0.5 + t * 0.5) - (side + t * 0.5) * 0.5, h * 0.5, d * 0.5)},
	]


## The words on a stone's face; a line whose class isn't known is left out. The name goes in last (braces stay).
static func face_text(entry: Dictionary, template: String) -> String:
	var out: Array = []
	for line in template.split("\n"):
		if line.contains("{class}") and _word(entry.get("class")) == "":
			continue
		out.append(line.replace("{class}", _word(entry.get("class"))).replace("{name}", _word(entry.get("name"))))
	return "\n".join(out)


static func prompt_text(entry: Dictionary, template: String) -> String:
	return template.replace("{class}", _word(entry.get("class"))).replace("{name}", _word(entry.get("name")))


static func built_line(shown: int, lore_stones: int, gone: int) -> String:
	return "[Cemetery] built: %d graves, %d lore stones (%d not shown)" % [shown, lore_stones, gone]


## The lore stones of a lore_graves.json text ({graves: [...]}); anything else: none, and `warn` says why.
static func lore_of(raw, warn: Array) -> Array:
	if not (raw is Dictionary) or not (raw.get("graves") is Array):
		warn.append("missing or not readable; no lore stones")
		return []
	return (raw.graves as Array).filter(func(g): return g is Dictionary and g.get("face") is String and g.face != "")


static func _word(v) -> String:
	return "" if v == null else str(v)


static func _warn_once(key: String, what: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	warnings += 1
	push_warning("[Cemetery] fallback: " + what)


# --- the plot ---

func _ready() -> void:
	var cfg := CONFIG.config()
	_cfg = cfg.cemetery
	_text = cfg.text
	rebuild()
	# The exterior adds its ZonePromptUI in its own _ready, after this one: look for a while (the wall's pattern).
	for i in 30:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		_prompt_ui = ZONE_PROMPT_UI.find(get_tree())
		if _prompt_ui:
			for g in graves:
				_prompt_ui.claim(g.zone, g.prompt, g.anchor)
			return


## The wall, every stone and every lore stone again, from the codex as it is now.
func rebuild() -> void:
	for host in [_graves, _border]:
		for c in host.get_children():
			host.remove_child(c)
			c.queue_free()
	graves = []
	_build_border()
	var book := _codex()
	var oldest_first := RECORDS.fallen_entries(book)
	oldest_first.reverse()
	var plan := plots(oldest_first.size(), _cfg)
	hidden = plan.hidden
	var gm := get_node_or_null("/root/GameManager")
	var today := int(gm.get("current_day")) if gm else 0
	var run := RECORDS.now_run(book)
	for i in plan.slots.size():
		var entry: Dictionary = oldest_first[plan.shown[i]]
		var state: String = RECORDS.weathering(entry, run, today, CONFIG.config().weathering)
		var grave := _grave("Grave_%d" % i, plan.slots[i].pos, state, face_text(entry, str(_text.grave_face)), 0.0, "")
		_register(grave, "hero", entry, prompt_text(entry, str(_text.grave_prompt_hero)))
	var stones := _lore()
	var lore_count := 0
	for slot in lore_slots(stones, _cfg):
		var stone: Dictionary = stones[slot.index]
		var tilt = stone.get("tilt_deg", 0.0)
		var grave := _grave("Lore_%s" % _word(stone.get("id", slot.index)), slot.pos, "ancient", str(stone.face),
			float(tilt) if (tilt is int or tilt is float) else 0.0, _word(stone.get("body", "")))
		_register(grave, "lore", stone, str(_text.grave_prompt_lore))
		lore_count += 1
	if hidden > 0:
		print("[Cemetery] %d of the fallen have no stone here: the plot holds the newest %d; the book keeps everyone" % [hidden, plan.slots.size()])
	print(built_line(plan.slots.size(), lore_count, hidden))


func _register(grave: Node3D, kind: String, entry: Dictionary, prompt: String) -> void:
	_graves.add_child(grave)
	var g := {"node": grave, "zone": grave.get_node("ReadZone"), "anchor": grave.get_node("Anchor"), "kind": kind, "entry": entry, "prompt": prompt}
	graves.append(g)
	if _prompt_ui != null and is_instance_valid(_prompt_ui):
		_prompt_ui.claim(g.zone, prompt, g.anchor)


## The grave at `i` of `graves` ({} past the end).
func grave(i: int) -> Dictionary:
	return graves[i] if i >= 0 and i < graves.size() else {}


## A stone facing the gate (+z): its body (the placeholder, or the state's scene), a collider its size, its words, its
## zone in front; a fresh one has a mound of raw earth. `own_body`: a lore stone's own scene path.
func _grave(grave_name: String, pos: Vector3, state: String, words: String, tilt_deg: float, own_body: String) -> Node3D:
	var size := _vec(_cfg.stone_size)
	var g := Node3D.new()
	g.name = grave_name
	g.position = pos
	g.set_meta("weathering", state)
	var stone := Node3D.new()
	stone.name = "Stone"
	stone.rotation.z = deg_to_rad(tilt_deg)
	g.add_child(stone)
	var body: Node = _swap("lore body", own_body) if own_body != "" else _swap("stone_scenes." + state, str(_cfg.stone_scenes.get(state, "")))
	if body:
		stone.add_child(body)
	else:
		var mat := _mat("grave_stone_" + state, str(_cfg.placeholder.get(state, "#62635a")))
		var slab := _box(Vector3(size.x, size.y - TOP_BLOCK, size.z), mat, Vector3(0.0, (size.y - TOP_BLOCK) * 0.5, 0.0))
		slab.name = "Slab"
		stone.add_child(slab)
		var top := _box(Vector3(size.x * TOP_WIDTH, TOP_BLOCK, size.z), mat, Vector3(0.0, size.y - TOP_BLOCK * 0.5, 0.0))
		top.name = "Top"
		stone.add_child(top)
	var solid := StaticBody3D.new()
	solid.name = "Body"
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	solid.add_child(shape)
	g.add_child(solid)
	var label := Label3D.new()
	label.name = "Label"
	label.text = words
	label.pixel_size = 0.0028
	label.font_size = 40
	label.outline_size = 6
	label.modulate = _color(_cfg.placeholder.text)
	label.outline_modulate = Color(0.08, 0.08, 0.08)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.width = (size.x - 0.08) / label.pixel_size
	label.shaded = true          # lit by the day, not glowing
	label.double_sided = false
	label.position = Vector3(0.0, (size.y - TOP_BLOCK) * 0.55, size.z * 0.5 + 0.012)
	stone.add_child(label)
	if state == "fresh":
		var mound_size := _vec(_cfg.mound_size)
		var mound: Node = _swap("mound_scene", str(_cfg.mound_scene))
		if mound == null:
			mound = _box(mound_size, _mat("grave_mound", str(_cfg.placeholder.earth)), Vector3(0.0, mound_size.y * 0.5, 0.0))
		mound.name = "Mound"
		(mound as Node3D).position += Vector3(0.0, 0.0, size.z * 0.5 + 0.05 + mound_size.z * 0.5)
		g.add_child(mound)
	var at := Vector3(0.0, 0.0, float(_cfg.zone_offset))
	var zone := Area3D.new()
	zone.name = "ReadZone"
	zone.position = at + Vector3(0.0, 0.9, 0.0)
	var zshape := CollisionShape3D.new()
	zshape.name = "CollisionShape3D"
	var sphere := SphereShape3D.new()
	sphere.radius = float(_cfg.zone_radius)
	zshape.shape = sphere
	zone.add_child(zshape)
	g.add_child(zone)
	var anchor := Marker3D.new()
	anchor.name = "Anchor"
	anchor.position = at
	g.add_child(anchor)
	return g


## The low wall round the plot with its gate, or the border scene; the Gate marker stands in the opening.
func _build_border() -> void:
	var b: Dictionary = _cfg.border
	_gate.position = Vector3(0.0, 0.0, float(b.size[1]) * 0.5)
	var scene: Node = _swap("border_scene", str(_cfg.border_scene))
	if scene:
		_border.add_child(scene)
		return
	var mat := _mat("cemetery_wall", str(_cfg.placeholder.wall))
	for seg in border_segments(_cfg):
		var wall := _box(seg.size, mat, seg.pos)
		wall.name = seg.name
		var solid := StaticBody3D.new()
		solid.name = "Body"
		var shape := CollisionShape3D.new()
		shape.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = seg.size
		shape.shape = box
		solid.add_child(shape)
		wall.add_child(solid)
		_border.add_child(wall)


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


func _mat(key: String, color: String) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = "placeholder_" + key
		m.albedo_color = _color(color)
		m.roughness = 0.95
		_mats[key] = m
	return _mats[key]


static func _box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi


static func _color(v) -> Color:
	return Color.from_string(str(v), Color(0.4, 0.4, 0.38))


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


func _lore() -> Array:
	if lore is Array:
		return lore
	var json := JSON.new()
	var found := FileAccess.file_exists(LORE_PATH) and json.parse(FileAccess.get_file_as_string(LORE_PATH)) == OK
	var warn: Array = []
	var out := lore_of(json.data if found else null, warn)
	if not warn.is_empty():
		_warn_once("lore", "%s: %s" % [LORE_PATH, warn[0]])
	return out


# --- reading a stone ---

func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	for g in graves:
		if can_read(g):
			get_viewport().set_input_as_handled()
			read(g)
			return


## The player stands at this grave, E is its (the prompt UI's owner), and nothing else holds the player.
func can_read(g: Dictionary) -> bool:
	if g.is_empty() or not is_inside_tree() or get_tree().paused or _cooldown > 0.0 or is_book_open() or is_card_open():
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var zone: Area3D = g.zone
	if player == null or not is_instance_valid(zone) or not zone.overlaps_body(player):
		return false
	if _prompt_ui == null or not is_instance_valid(_prompt_ui) or not _prompt_ui.owns_e(zone):
		return false
	if not get_tree().get_nodes_in_group("dialogue_open").is_empty() or ZONE_PROMPT_UI.modal_open(get_tree()):
		return false
	var gm := get_node_or_null("/root/GameManager")
	return not (gm and gm.get("game_over_active"))


## A hero's grave: the book on their record, the world paused while it is open. A lore stone: its card.
func read(g: Dictionary) -> void:
	if g.is_empty() or is_book_open() or is_card_open() or not is_inside_tree():
		return
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	_cooldown = COOLDOWN
	if g.kind == "hero":
		var entry: Dictionary = g.entry
		var book = load(BOOK_SCRIPT).new()
		book.pause_world = true
		book.opened_from = "grave"
		book.start_chapter = "fallen"
		book.start_focus = {"id": entry.get("id"), "name": entry.get("name"), "hire_day": entry.get("hire_day")}
		if codex is Dictionary:
			book.codex = codex
		if deck is Array:
			book.deck = deck
		host.add_child(book)
		_book = book
		book.closed.connect(_on_closed, CONNECT_ONE_SHOT)
	else:
		var stone: Dictionary = g.entry
		var card = load(CARD_SCRIPT).new()
		card.face = _word(stone.get("face"))
		card.age = _word(stone.get("age"))
		card.epitaph = _word(stone.get("epitaph"))
		card.close_text = str(_text.stone_card_close)
		card.colors = _cfg.placeholder
		host.add_child(card)
		_card = card
		card.closed.connect(_on_closed, CONNECT_ONE_SHOT)


func is_book_open() -> bool:
	return _book != null and is_instance_valid(_book) and not _book.is_queued_for_deletion() and not _book.is_closing()


func is_card_open() -> bool:
	return _card != null and is_instance_valid(_card) and not _card.is_queued_for_deletion()


func _on_closed() -> void:
	_book = null
	_card = null
	_cooldown = COOLDOWN
