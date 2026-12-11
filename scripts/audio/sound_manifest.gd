# sound_manifest.gd — one path per sound (Story 24.1, AU-2). The registry is data/sound_manifest.json: key -> {kind,
# path, loop, placeholder, source, licence}, and buses: kind -> bus. Code asks by key, never by path; replacing a sound
# is editing its path (an .ogg, .mp3 or .wav all work: the loop is applied here).
# - stream(key): a duplicate of the loaded stream with the entry's loop applied (the cached resource is never changed).
#   An unknown key, or a path that doesn't load: null and ONE warning for that key.
# - bus_for(key): the kind's bus; a bus the layout doesn't have falls back (Ambient -> SFX -> Master, Music -> Master,
#   SFX -> Master).
# - validate(manifest): what is wrong with it, as text (empty: nothing).
# Pure statics; loaded by path, no class_name (as the rules scripts).
extends RefCounted

const PATH := "res://data/sound_manifest.json"
const KINDS := ["ambience", "music", "cue", "sfx"]
const FALLBACK := {"Ambient": ["SFX", "Master"], "Music": ["Master"], "SFX": ["Master"]}

static var path_override := ""   # tests: another manifest file
static var _manifest = null      # the parsed file, once read
static var _cache := {}          # key -> the loaded stream (never handed out: stream() duplicates it)
static var _warned := {}         # key -> true once warned
static var warnings := 0         # how many warnings this loader has given (tests)


## The parsed manifest ({} when the file is missing or broken: one warning).
static func manifest() -> Dictionary:
	if _manifest == null:
		var p := path_override if path_override != "" else PATH
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		if parsed is Dictionary:
			_manifest = parsed
		else:
			_manifest = {}
			_warn("_file", "[Audio] manifest: %s is missing or not JSON: no sounds" % p)
	return _manifest


## Forget the file, the loaded streams and the warnings given (a new manifest, or a test).
static func reload() -> void:
	_manifest = null
	_cache.clear()
	_warned.clear()


static func entry(key: String) -> Dictionary:
	var sounds = manifest().get("sounds", {})
	var e = sounds.get(key, {}) if sounds is Dictionary else {}
	return e if e is Dictionary else {}


## Every key, or those of one kind, sorted.
static func keys(kind := "") -> Array:
	var sounds = manifest().get("sounds", {})
	var out: Array = []
	if sounds is Dictionary:
		for k in sounds:
			if kind == "" or (sounds[k] is Dictionary and str(sounds[k].get("kind", "")) == kind):
				out.append(str(k))
	out.sort()
	return out


## The key's sound, ready to play: a duplicate with its loop applied. Null (and one warning) when it can't be had.
static func stream(key: String) -> AudioStream:
	var e := entry(key)
	if e.is_empty():
		_warn(key, "[Audio] sound: no key '%s' in the manifest" % key)
		return null
	if not _cache.has(key):
		var p := str(e.get("path", ""))
		var res = load(p) if p != "" and ResourceLoader.exists(p) else null
		if not (res is AudioStream):
			_warn(key, "[Audio] sound: '%s' doesn't load from %s" % [key, p])
			return null
		_cache[key] = res
	return apply_loop((_cache[key] as AudioStream).duplicate(), bool(e.get("loop", false)))


## The loop, whatever the format: WAV -> forward over the whole file unless the import set one already (frames from
## the length: an imported WAV is QOA-compressed, so its data size isn't PCM); Ogg / MP3 -> loop. A one-shot: none.
static func apply_loop(s: AudioStream, loop: bool) -> AudioStream:
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		if not loop:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(round(w.get_length() * w.mix_rate))
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = loop
	return s


## The bus the key plays on. `have`: the buses there are (tests); empty = AudioServer's.
static func bus_for(key: String, have: Array = []) -> String:
	return bus_of_kind(str(entry(key).get("kind", "")), have)


## The bus a kind plays on (ambience, music, cue, sfx), with the same fallback.
static func bus_of_kind(kind: String, have: Array = []) -> String:
	var buses = manifest().get("buses", {})
	var want := str((buses if buses is Dictionary else {}).get(kind, "Master"))
	var present: Array = have.duplicate()
	if present.is_empty():
		for i in AudioServer.bus_count:
			present.append(AudioServer.get_bus_name(i))
	if want in present:
		return want
	for b in FALLBACK.get(want, ["Master"]):
		if b in present:
			return b
	return "Master"


## What is wrong with a manifest, one line each (empty: nothing).
static func validate(m) -> Array:
	var out: Array = []
	if not (m is Dictionary):
		return ["the manifest is not an object"]
	var buses = m.get("buses")
	if not (buses is Dictionary):
		out.append("no buses")
		buses = {}
	var sounds = m.get("sounds")
	if not (sounds is Dictionary) or sounds.is_empty():
		out.append("no sounds")
		return out
	for k in sounds:
		var e = sounds[k]
		if not (e is Dictionary):
			out.append("%s: not an object" % k)
			continue
		var kind := str(e.get("kind", ""))
		if not kind in KINDS:
			out.append("%s: kind '%s'" % [k, kind])
		elif not buses.has(kind):
			out.append("%s: no bus for kind '%s'" % [k, kind])
		if not str(e.get("path", "")).begins_with("res://"):
			out.append("%s: path '%s'" % [k, e.get("path", "")])
		for flag in ["loop", "placeholder"]:
			if not (e.get(flag) is bool):
				out.append("%s: %s is not true or false" % [k, flag])
		for text in ["source", "licence"]:
			if str(e.get(text, "")).strip_edges() == "":
				out.append("%s: no %s" % [k, text])
	return out


static func _warn(key: String, line: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	warnings += 1
	push_warning(line)
