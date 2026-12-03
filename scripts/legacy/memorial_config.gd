# memorial_config.gd — data/legacy/memorial.json, checked (Story 19.3: the wall in the hall; Story 19.2: the cemetery).
# What the file doesn't hold, or holds as another kind of value, is the built-in value below (the shipped ones), with ONE
# warning that names it. Pure and static; no autoload names; no class name: loaded by path.
extends RefCounted

const PATH := "res://data/legacy/memorial.json"
const DEFAULTS := {
	"wall": {
		"columns": 6,
		"rows": 3,
		"pitch": [0.56, 0.52],
		"floor_y": 0.7,
		"top_row_y": 2.28,
		"header_y": 2.62,
		"crest_y": 3.18,
		"plaque_size": {"minor": [0.46, 0.34], "major": [0.5, 0.46]},
		"zone": {"size": [3.6, 2.0, 1.6], "center": [0.0, 1.0, 0.85]},
		"plaque_scenes": {"minor": "", "major": ""},
		"header_scene": "",
		"candle": "res://assets/environment/decorations/candle_thin_lit.obj",
		"placeholder": {
			"brass": "#9a7430",
			"brass_edge": "#5a4420",
			"frame": "#2e1c12",
			"frame_edge": "#8a6a30",
			"header": "#3a2a1e",
			"text": "#efe0bc",
			"highlight": "#3fb7a6",
		},
	},
	"weathering": {"fresh_days": 3},
	"text": {
		"wall_header": "THE FALLEN",
		"wall_prompt": "Press E - {name}, {class}",
		"plaque": "{name}\n{class}\nFell Day {day}",
	},
}

static var _config: Dictionary = {}
static var warnings := 0   # how often a fallback was warned about (the tests count it)


## The checked data, read once a session.
static func config() -> Dictionary:
	if _config.is_empty():
		var json := JSON.new()
		var found := FileAccess.file_exists(PATH) and json.parse(FileAccess.get_file_as_string(PATH)) == OK
		_use(json.data if found else null)
	return _config


## Test seam: this instead of the file; null = the file again, at the next read.
static func set_config(raw) -> void:
	_config = {}
	if raw is Dictionary:
		_use(raw)


static func _use(raw) -> void:
	var warn: Array = []
	_config = checked(raw, warn)
	if not warn.is_empty():
		warnings += 1
		push_warning("[Memorial] fallback: %s: %s" % [PATH, warn[0]])


## memorial.json checked against DEFAULTS; what is missing or of another kind is named in ONE text in `warn`.
static func checked(raw, warn: Array) -> Dictionary:
	if not (raw is Dictionary):
		warn.append("missing or not readable; the built-in values")
		return DEFAULTS.duplicate(true)
	var missing: Array = []
	var out: Dictionary = _merged(DEFAULTS, raw, "", missing)
	if not missing.is_empty():
		warn.append("no usable %s; the built-in values for them" % ", ".join(missing))
	return out


static func _merged(base: Dictionary, raw: Dictionary, at: String, missing: Array) -> Dictionary:
	var out := {}
	for k in base:
		var path: String = at + str(k)
		var given = raw.get(k)
		if base[k] is Dictionary:
			if given is Dictionary:
				out[k] = _merged(base[k], given, path + ".", missing)
			else:
				missing.append(path)
				out[k] = base[k].duplicate(true)
		elif _same_kind(base[k], given):
			out[k] = int(given) if base[k] is int else given
		else:
			missing.append(path)
			out[k] = base[k].duplicate() if base[k] is Array else base[k]
	return out


## A number for a number, a list of as many numbers for a list, a text for a text (empty only where the built-in is).
static func _same_kind(base, given) -> bool:
	if base is int or base is float:
		return given is int or given is float
	if base is Array:
		return given is Array and given.size() == base.size() and given.all(func(v): return v is int or v is float)
	return given is String and (given != "" or base == "")
