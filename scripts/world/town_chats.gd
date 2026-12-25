# town_chats.gd — the town talks (2026-12-25, Raphael: "do they talk among each other?", "Build it"). ExteriorWorld's child
# (TownChats), made in its _ready. As the player comes into town, today's pairs (scripts/game/town_chats_rules.gd over
# data/dialogue/town_chats.json) are already standing together, face to face. When the player is near, they say their few
# words in the patrons' bubbles, one line at a time; then the walker of the two goes back to their round. Nothing else
# comes of it but GameManager.town_chats (what was heard, and when), so nothing repeats in a run.
# A dialogue box opening stops a chat; not heard to its last line, it starts again once the box is closed and the player
# is near.
# The cabbage man (2026-12-25, Raphael: "I wanted to also reference the cabbages from avatar", "Build him"): when a job went
# well, some of his chats find his barrow wrecked, another way each time (RULES.barrow says how it stands today); after the
# last he sells turnips.
extends Node

const RULES := preload("res://scripts/game/town_chats_rules.gd")
const VILLAGER := preload("res://scripts/npcs/villager.gd")

## A line leans this far to its speaker's own side (metres), away from the other: with the two so close, words over the
## middle don't say whose they are.
const ASIDE := 1.5

## The cabbage man's goods, one child for each way the barrow can stand (named for it), and the barrow; TIPPED lays it on its
## side (its own frame, before its size).
const CABBAGES := "Village/Cabbages"
const BARROW := "Village/Street/StallBarrow"
const TIPPED := Transform3D(Vector3(-0.2588, -0.9659, 0), Vector3(0.9659, -0.2588, 0), Vector3(0, 0, 1), Vector3(-0.09, 0.1556, 0))

var cfg: Dictionary = {}
var about := ""                    # the dead one's name, for {about}
## The pairs standing together, not yet heard: [{chat, host: node, guest: node}].
var waiting: Array = []
## The chat being said ({} when none): {pair, next: the next line's index, left: seconds}.
var playing: Dictionary = {}
var _bubble: Node = null


func _init() -> void:
	name = "TownChats"


func _ready() -> void:
	cfg = GameManager.town_chats_config()
	stage()


## Puts today's pairs together. A chat whose people aren't both in this town is left out.
func stage() -> void:
	waiting = []
	playing = {}
	var people := {}
	for v in get_tree().get_nodes_in_group("villagers"):
		if v is VILLAGER and get_parent() != null and get_parent().is_ancestor_of(v):
			people[str(v.name)] = v
	var facts: Dictionary = GameManager.town_facts()
	about = str(facts.died)
	var today: Array = RULES.todays(cfg, GameManager.town_chats, facts)
	stand_barrow(get_parent(), RULES.barrow(cfg, GameManager.town_chats, today, int(facts.day)))
	for c in today:
		if not people.has(c.host) or not people.has(c.guest):
			continue
		var host: Node3D = people[c.host]
		var guest: Node3D = people[c.guest]
		var at: Vector2 = cfg.places[c.host]
		var beside := Vector3(at.x, host.global_position.y, at.y)
		guest.meet(beside, host.global_position)
		host.meet(host.global_position, beside)
		waiting.append({"chat": c, "host": host, "guest": guest})
		print("[Town] %s and %s stand together today: %s" % [c.host, c.guest, c.id])


## The barrow in `town` as `how` has it: that one's goods shown, the others' hidden. A town without them: nothing.
static func stand_barrow(town: Node, how: String) -> void:
	var goods := town.get_node_or_null(CABBAGES) if town != null else null
	if goods == null:
		return
	for g in goods.get_children():
		g.visible = str(g.name) == how
	var it := town.get_node_or_null(BARROW) as Node3D
	if it != null:   # the goods stand in the barrow's frame
		it.transform = (goods as Node3D).transform.scaled_local(Vector3.ONE * it.scale.x) * (TIPPED if how == "tipped" else Transform3D.IDENTITY)


func _process(delta: float) -> void:
	step(delta)


## One tick: the chat being said goes on (or stops, for a dialogue box); else the nearest pair in hearing begins, once no
## other bubble is up.
func step(delta: float) -> void:
	var box: bool = not get_tree().get_nodes_in_group("dialogue_open").is_empty()
	if not playing.is_empty():
		if box or not _both(playing.pair):
			_stop()
			return
		playing.left = float(playing.left) - delta
		if float(playing.left) <= 0.0:
			if int(playing.next) >= (playing.pair.chat.lines as Array).size():
				_done()
			else:
				_say_next()
		return
	if box or waiting.is_empty() or VILLAGER.anyone_speaking():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var best := float(cfg.hear_metres)
	var pick := {}
	for p in waiting:
		if not _both(p):
			continue
		var mid: Vector3 = (p.host.global_position + p.guest.global_position) * 0.5
		var d := Vector2(player.global_position.x - mid.x, player.global_position.z - mid.z).length()
		if d <= best:
			best = d
			pick = p
	if not pick.is_empty():
		playing = {"pair": pick, "next": 0, "left": 0.0}
		_say_next()


## The next line over its speaker; the one before goes. The last line begun: the chat is heard.
func _say_next() -> void:
	var c: Dictionary = playing.pair.chat
	var i := int(playing.next)
	var line: Dictionary = c.lines[i]
	_drop_bubble()
	var host_speaks: bool = str(line.by) == str(c.host)
	var who: Node3D = playing.pair.host if host_speaks else playing.pair.guest
	var other: Node3D = playing.pair.guest if host_speaks else playing.pair.host
	var aside := who.global_position - other.global_position
	aside.y = 0.0
	_bubble = who.say_aloud(RULES.fill(str(line.text), about), float(cfg.line_seconds), aside.normalized() * ASIDE)
	playing.next = i + 1
	playing.left = float(cfg.line_seconds) + float(cfg.beat_seconds)
	if i + 1 == (c.lines as Array).size():
		GameManager.town_chat_heard(str(c.id))


## Said to the end: they part. The host turns back to their work, a walker goes home.
func _done() -> void:
	var p: Dictionary = playing.pair
	playing = {}
	waiting.erase(p)
	_part(p)


## Cut short. Heard to its last line, it is over and they part; else they stay as they are, and it can start again.
func _stop() -> void:
	_drop_bubble()
	if GameManager.town_chats.has(str(playing.pair.chat.id)):
		_done()
	else:
		playing = {}


func _part(p: Dictionary) -> void:
	if is_instance_valid(p.host):
		p.host.part([])
	if is_instance_valid(p.guest):
		p.guest.part((cfg.ways.get(p.chat.guest, {}) as Dictionary).get(p.chat.host, []))


func _both(p: Dictionary) -> bool:
	return is_instance_valid(p.host) and is_instance_valid(p.guest) and p.host.is_inside_tree() and p.guest.is_inside_tree()


func _drop_bubble() -> void:
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null
