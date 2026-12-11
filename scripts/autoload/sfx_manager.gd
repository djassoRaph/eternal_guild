extends Node
## SfxManager — pooled one-shot sound playback, routed to the "SFX" audio bus (Epic 2),
## so every SFX automatically respects the player's SFX volume slider.
##
## Its sounds are the manifest's entries of kind "sfx" (data/sound_manifest.json, Story 24.3 RV-6: one path table for
## every sound); a new SFX is a new manifest entry, never a path here. Loads them at start and NO-OPS (one warning per
## name) on a sound it doesn't have, so the game never crashes on a missing/unimported sound. Reuse this for beer-pour,
## fire-feed, door, etc. — do not bolt one-off AudioStreamPlayers onto individual scenes.
##
## Usage:  SfxManager.play("coins")

const Manifest := preload("res://scripts/audio/sound_manifest.gd")
const POOL_SIZE := 8

var warnings := 0             # how many missing-sound warnings it has given (tests)

var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _warned := {}
var _next: int = 0

func _ready() -> void:
	var bus := Manifest.bus_of_kind("sfx")   # "SFX", or Master when the layout has no SFX bus
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_players.append(p)

	# Load whatever the manifest lists; the loader warns (doesn't crash) on anything missing/unimported.
	for key in Manifest.keys("sfx"):
		var s := Manifest.stream(key)
		if s != null:
			_streams[key] = s

	print("SfxManager ready — bus '%s', %d sound(s) loaded" % [bus, _streams.size()])

## Play a one-shot SFX by name. pitch_variation adds a small random pitch so repeats
## don't sound robotic. Silent no-op if the sound isn't loaded (one warning per name).
func play(sfx_name: String, pitch_variation: float = 0.08) -> void:
	if not _streams.has(sfx_name):
		if not _warned.has(sfx_name):
			_warned[sfx_name] = true
			warnings += 1
			push_warning("[Audio] sfx: no sound '%s' (data/sound_manifest.json, kind sfx)" % sfx_name)
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()
