class_name PortraitSocket
extends TextureRect
## Shared portrait component (Story 7.5). One implementation, used by the Roster panel (Epic 4)
## and the End-of-Day Reveal (Epic 7). Always renders SOMETHING valid — never a broken image.
##
## Resolution priority: emotional-state variant → the adventurer's drawn face (face_for) → neutral portrait
## (Tarot card) → legacy class portrait → class-colored silhouette fallback. Class colours are data-driven
## (class_colors.json).

const CLASS_COLORS_PATH := "res://data/config/class_colors.json"
const CARD_CONFIG_PATH := "res://data/config/tarot_card.json"   # Story 4.2: the Tarot card's look
static var _class_colors: Dictionary = {}
static var _silhouette_cache: Dictionary = {}
static var _card_config: Dictionary = {}
static var _card_config_loaded := false
static var _plate_warned: Dictionary = {}   # class -> true: a card drawn on the plate is warned about once a session
## The hires' drawn faces (idea A12, locked 2026-12-02): <class>_<n>.png, n from 1 with no gap, 256 px. A new class or a
## fourth face is a file dropped here, no code change.
const FACE_DIR := "res://assets/characters/portraits/talk/"
static var _faces_cache: Dictionary = {}    # class (lower case) -> Array[String] of paths
## The beast-kin faces (idea A13): game_config.json › beastkin_faces {chance, by_class: {class: [paths]}}, read once.
const GAME_CONFIG_PATH := "res://data/config/game_config.json"
static var _beast_config: Dictionary = {}
static var _beast_config_loaded := false

## Apply the resolved portrait to THIS node (when the socket is used as an instanced TextureRect).
func set_adventurer(adv: Dictionary, emotional_state: String = "") -> void:
	texture = resolve_texture(adv, emotional_state)

## Shared resolver — returns a valid Texture2D for any adventurer/recruit dict. Never null.
static func resolve_texture(adv: Dictionary, emotional_state: String = "") -> Texture2D:
	var base: String = adv.get("portrait", "")

	# 1. Emotional-state variant, e.g. ".../major_00_the_fool_wounded.png"
	if emotional_state != "" and base != "":
		var variant := base.get_basename() + "_" + emotional_state + "." + base.get_extension()
		if ResourceLoader.exists(variant):
			return load(variant)

	# 2. The adventurer's own drawn face (one of their class's, kept in `face`)
	var face := face_for(adv)
	if face != "":
		return load(face)

	# 3. Neutral portrait (the Tarot card path from Epic 4.1)
	if base != "" and ResourceLoader.exists(base):
		return load(base)

	# 4. Legacy class portrait (existing art for the base classes)
	var cls: String = str(adv.get("class", ""))
	if cls != "":
		var class_path := "res://assets/portraits/" + cls.to_lower() + ".png"
		if ResourceLoader.exists(class_path):
			return load(class_path)

	# 5. Class-colored silhouette fallback — never crashes
	push_warning("[PortraitSocket] portrait missing for adventurer %s, rendering fallback" % str(adv.get("id", "?")))
	return _silhouette_for(cls)

## Every drawn face of a class: FACE_DIR/<class>_1.png, _2, ... up to the first missing number. [] for a class with none.
static func class_faces(cls: String) -> Array:
	var key := cls.to_lower()
	if key == "":
		return []
	if not _faces_cache.has(key):
		var found: Array = []
		var n := 1
		while ResourceLoader.exists("%s%s_%d.png" % [FACE_DIR, key, n]):
			found.append("%s%s_%d.png" % [FACE_DIR, key, n])
			n += 1
		_faces_cache[key] = found
	return _faces_cache[key]

## game_config.json › beastkin_faces, read once a session (FileAccess: this class names no autoload). {} without it.
static func beast_config() -> Dictionary:
	if not _beast_config_loaded:
		_beast_config_loaded = true
		_beast_config = {}
		if FileAccess.file_exists(GAME_CONFIG_PATH):
			var data = JSON.parse_string(FileAccess.get_file_as_string(GAME_CONFIG_PATH))
			if data is Dictionary and data.get("beastkin_faces") is Dictionary:
				_beast_config = data["beastkin_faces"]
	return _beast_config

## Tests: use `cfg` as the beast-kin config (null: read the file again next time).
static func set_beast_config(cfg) -> void:
	_beast_config_loaded = cfg is Dictionary
	_beast_config = cfg if cfg is Dictionary else {}

## The beast-kin faces a class may wear (beastkin_faces.by_class), those whose file exists. [] for a class with none.
static func beast_faces(cls: String) -> Array:
	var by_class = beast_config().get("by_class", {})
	var raw = by_class.get(cls, []) if by_class is Dictionary else []
	var out: Array = []
	if raw is Array:
		for p in raw:
			if p is String and ResourceLoader.exists(p):
				out.append(p)
	return out

## How often an applicant draws a beast-kin face (beastkin_faces.chance, 0..1; 0 without one).
static func beast_chance() -> float:
	var c = beast_config().get("chance", 0.0)
	return clampf(float(c), 0.0, 1.0) if (c is int or c is float) else 0.0

## A face for a new applicant of `cls`. With beast_chance(), a beast-kin face of the class that nobody in `used` (paths)
## wears: each beast-kin is one person. Else at random among the class's human faces not in `used`, any of them once
## all are taken. "" for a class with no face. `roll`, `beast_roll` (tests): 0..1 in place of randf().
static func pick_face(cls: String, used: Array = [], roll: float = -1.0, beast_roll: float = -1.0) -> String:
	var r := roll if roll >= 0.0 else randf()
	var beasts := beast_faces(cls).filter(func(p): return not used.has(p))
	var all := class_faces(cls)
	if not beasts.is_empty() and (all.is_empty() or (beast_roll if beast_roll >= 0.0 else randf()) < beast_chance()):
		return str(beasts[mini(int(r * beasts.size()), beasts.size() - 1)])
	if all.is_empty():
		return ""
	var free := all.filter(func(p): return not used.has(p))
	var pool: Array = free if not free.is_empty() else all
	return str(pool[mini(int(r * pool.size()), pool.size() - 1)])

## The drawn face of an adventurer, applicant or report record: its `face` when that file exists, else (a save from
## before faces, a record without one) one of its class's faces chosen by its id, the same one every time. "" when the
## class has no face.
static func face_for(adv: Dictionary) -> String:
	var kept := str(adv.get("face", ""))
	if kept != "" and ResourceLoader.exists(kept):
		return kept
	var all := class_faces(str(adv.get("class", "")))
	if all.is_empty():
		return ""
	return str(all[absi(hash(str(adv.get("id", adv.get("name", ""))))) % all.size()])

## The art on an adventurer's or applicant's Tarot card (Story 4.2, decision D-1: class silhouettes in the card frame
## until the paintings are funded): {texture, tint, painting}. The card's own painting at the record's `portrait` path
## when that file exists (commissioned art drops in there, no code change), else the class silhouette named in
## tarot_card.json, tinted by its silhouette_tint, else the class-coloured plate. The texture is never null. Unlike
## resolve_texture() it never falls back to the class portrait paintings (assets/portraits/, placeholders).
static func resolve_card_art(adv: Dictionary) -> Dictionary:
	var base := str(adv.get("portrait", ""))
	if base != "" and ResourceLoader.exists(base):
		var painting = load(base)
		if painting is Texture2D:
			return {"texture": painting, "tint": Color.WHITE, "painting": true}
	var cls := str(adv.get("class", ""))
	var cfg := card_config()
	var sil = cfg.get("silhouettes", {})
	var path := str(sil.get(cls, "")) if sil is Dictionary else ""
	if path != "" and ResourceLoader.exists(path):
		var tex = load(path)
		if tex is Texture2D:
			return {"texture": tex, "tint": silhouette_tint(cls, cfg), "painting": false}
	if not _plate_warned.has(cls):
		_plate_warned[cls] = true
		push_warning("[PortraitSocket] fallback: no card silhouette for class '%s'; drawing the class plate" % cls)
	return {"texture": _silhouette_for(cls), "tint": Color.WHITE, "painting": false}

## The silhouettes' tint from a card config: "class" (class_colors.json, the default) or a colour string.
static func silhouette_tint(cls: String, cfg: Dictionary) -> Color:
	var t := str(cfg.get("silhouette_tint", "class"))
	if t == "class" or t == "":
		return class_color(cls)
	return Color.from_string(t, class_color(cls))

## A class's colour from class_colors.json (its default for an unknown class).
static func class_color(cls: String) -> Color:
	if _class_colors.is_empty():
		_load_class_colors()
	var classes = _class_colors.get("classes", {})
	var hex = classes.get(cls, _class_colors.get("default", "#7a7a7a")) if classes is Dictionary else _class_colors.get("default", "#7a7a7a")
	return Color.from_string(str(hex), Color(0.48, 0.48, 0.48))

## The Tarot card's look, data/config/tarot_card.json, read once a session (FileAccess: this class names no autoload).
## {} when the file is missing or isn't an object.
static func card_config() -> Dictionary:
	if not _card_config_loaded:
		_card_config_loaded = true
		_card_config = {}
		if FileAccess.file_exists(CARD_CONFIG_PATH):
			var data = JSON.parse_string(FileAccess.get_file_as_string(CARD_CONFIG_PATH))
			if data is Dictionary:
				_card_config = data
	return _card_config

## A Tarot card's height for `width` at tarot_card.json's aspect (width / height; 0.6 when it has none or a bad one).
## Every card size comes from here (Story 4.2 review P3): the hire desk's cards and the roster's thumbnails.
static func card_height(width: float) -> float:
	var a = card_config().get("aspect", 0.6)
	var aspect := float(a) if ((a is int or a is float) and float(a) > 0.05) else 0.6
	return round(width / aspect)

## Tests: use `cfg` as the card config (null: read the file again next time) and forget the once-a-session warnings.
static func set_card_config(cfg) -> void:
	_card_config_loaded = cfg is Dictionary
	_card_config = cfg if cfg is Dictionary else {}
	_plate_warned = {}

static func _silhouette_for(cls: String) -> Texture2D:
	if _silhouette_cache.has(cls):
		return _silhouette_cache[cls]
	if _class_colors.is_empty():
		_load_class_colors()
	var hex: String = _class_colors.get("classes", {}).get(cls, _class_colors.get("default", "#7a7a7a"))
	var col := Color.from_string(hex, Color(0.48, 0.48, 0.48))
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(col)
	# Simple dark border so silhouettes read as a framed placeholder
	for x in range(64):
		for y in range(64):
			if x < 2 or x > 61 or y < 2 or y > 61:
				img.set_pixel(x, y, Color(0, 0, 0, 0.6))
	var tex := ImageTexture.create_from_image(img)
	_silhouette_cache[cls] = tex
	return tex

static func _load_class_colors() -> void:
	if not FileAccess.file_exists(CLASS_COLORS_PATH):
		_class_colors = {"classes": {}, "default": "#7a7a7a"}
		return
	var f := FileAccess.open(CLASS_COLORS_PATH, FileAccess.READ)
	if f == null:
		_class_colors = {"classes": {}, "default": "#7a7a7a"}
		return
	var data = JSON.parse_string(f.get_as_text())
	_class_colors = data if data is Dictionary else {"classes": {}, "default": "#7a7a7a"}
