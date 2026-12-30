# world_history.gd — 300 years of history for a World Gen v2 map (2026-12-29, Raphael: "every new map generates an entire
# random history lore", "I want that depth please": Dwarf Fortress's way, not a shortcut).
# People, families, towns and realms live year by year on the map's own towns; the history is the record of it. Every
# event keeps the events that caused it (`why`). world_story.gd picks the dozen big ones New Game's story scroll shows.
# Pure logic, no nodes: take(records) copies what it needs, then live(seed) may run on a worker thread (New Game's table
# does that while the tiles spin); `cancel` stops it at the next year.
# One seed, one map: always the same history.
#
# It is the try-out of 2026-12-27 rewritten (planning repo, _bmad-output/experiments/world-history-2026-12-27: sim.js,
# peoples.js, politics.js, wonders.js) and draws its random numbers in the same order, so with changes_map on the two can
# be compared event by event; a few draws whose result is not used are there only for that.
#
# changes_map off (the game): the map does not show yet what its history did to it, so the history keeps to the map:
#   - only the map's own towns take part, and one that burned or emptied is lived in again by today (_resettle);
#   - the stone mushrooms and the purple lakes are the ones on the map, and each has its year (_explain_places);
#   - the map's old pillars all glow, so the ones people pull down are others, gone since (_lose_pillars);
#   - a hill that rises drifts away on the wind; the guild whose burned house stands on the map had its fire long ago.
# changes_map on: the history also founds towns on the places to settle, leaves ruins, puts pillars out, and turns lakes,
# woods and hills.
#
# The peoples, their beliefs, the names and many sentences: data/world/peoples.json. Every sentence is DRAFT.
extends RefCounted

const PEOPLES_PATH := "res://data/world/peoples.json"
const NAMES_PATH := "res://data/world/name_bases.json"
const YEARS := 300
const COST := {"sea": 1.2, "coast": 1.0, "grass": 1.0, "forest": 1.7, "hills": 2.1, "mountain": 4.5}
const TOWN_CAP := {"city": 5200.0, "town": 2300.0, "hamlet": 750.0, "site": 620.0}
const EDGE_EVEN := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const EDGE_ODD := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
const LANDS := ["northmark", "heartland", "southreach"]
const M32 := 0xFFFFFFFF
const COLORS := 16            # how many colours the try-out's page gives the realms (only their draws are kept)
const NEVER := -9999
const REALM_NAMES := {"eldest": ["the Kingdom of N", "the Crown of N"], "vote": ["the Council of N", "the League of N"],
	"named": ["the Wardenship of N", "the Keeping of N"]}
const FREE_NAMES := ["the Free Town of N", "the Commons of N"]
const MIND_CHANCE := {"plague": 0.3, "hunger": 0.35, "dark": 0.8, "split": 0.18, "usurp": 0.7, "taken": 0.14, "burned": 0.4,
	"wreck": 0.6, "port": 1.0}
const NTH := ["", "first", "second", "third", "fourth", "fifth"]
# changes_map off
const RESETTLE_AFTER := 12    # years a town stands empty at least
const RESETTLE_FROM := 40     # in the last so many years, empty towns fill up again
const PLACES_FROM := 0.45     # the share of the years after which a strange place nobody has explained yet may come up
const GUILD_BY := 0.62        # the guild has opened by then at the latest, and has burned by GUILD_BURNED_BY
const GUILD_BURNED_BY := 0.86
# what it leaves on the map (marks(), 2026-12-30)
const RUINS_MOST := 3         # emptied towns that stay empty for good: at most so many, and one town in RUINS_SHARE, never a city
const RUINS_SHARE := 5
const RUINS_FROM := 0.3       # the share of the years from which on
const RUIN_CHANCE := 0.35
const TOWN_IN_REACH := 12     # steps: a place to settle that has a town so near keeps one
const HILL_CHANCE := 0.75
const HILL_REACH := 34        # steps from what woke it to the hill that goes up and stays up
const HILL_HIGH := 5.6        # how high it hangs (map_marks.gd draws it there), for what it would hide


class Hex:
	var i := 0
	var x := 0
	var y := 0
	var q := 0                # its axial column (y is the row)
	var biome := ""
	var cul := ""
	var feature := ""
	var river := ""
	var lake := false
	var nb := []

class Town:
	var id := 0
	var hex := 0
	var name := ""
	var tier := ""
	var cul := ""
	var real := true          # on the map; false: one of its places to settle
	var food := 0.0
	var wood := 0.0
	var ore := 0.0
	var sea := 0.0
	var cap := 0.0
	var to := PackedFloat64Array()   # the way to every town, by town id
	var born := -1
	var dead := -1
	var lost := false         # nobody goes back: a ruin on the map today
	var how := ""             # why it is empty
	var ruin_ev := -1
	var last_dead := -1
	var civ := -1
	var mix := {}             # who lives there: people id -> share
	var pop := 0
	var wealth := 0.0
	var walls := 0
	var realm := -1
	var folk := []            # the people we follow, by id
	var unrest := 0.0
	var anger := []           # events not forgotten
	var ev := []
	var taken = null          # {"y", "e"}
	var trade := {}           # town ids, in order
	var sick := 0
	var sick_ev := -1
	var sick_y := NEVER
	var salt := -1            # the strange lake whose salt it sells
	var loose := NEVER
	var rose := NEVER
	var banned := NEVER
	var under := 0

class Person:
	var id := 0
	var n := ""
	var h := 0                # house id
	var folk := ""
	var sex := 0              # 0 she, 1 he
	var b := 0
	var d := -1
	var par := []             # [father, mother], or none known
	var sp := -1
	var kids := []
	var home := 0
	var job := ""
	var amb := 0              # ambition, temper, honour, greed, wit, courage, kindness: 2..98
	var tem := 0
	var hon := 0
	var gre := 0
	var wit := 0
	var cou := 0
	var kin := 0
	var nick := ""
	var hate := {}            # person id -> the event it is for
	var ev := []
	var claim = null          # {"t": a town, "e": the event}
	var hunt := -1            # the beast that killed a parent
	var die_ev := -1

class Realm:
	var id := 0
	var civ := 0
	var name := ""
	var color := 0
	var born := 0
	var dead := -1
	var seat := 0
	var ruler := -1
	var regent := -1
	var reg_ev := -1
	var towns := []
	var rel := {}             # realm id -> Feeling
	var fly := ""             # the ships it builds
	var fly_ev := -1
	var rest := -1

class Feeling:
	var v := 0.0
	var why := []
	var good := []

class War:
	var a := 0
	var b := 0
	var start := 0
	var end := -1
	var e := 0
	var score := 0
	var dead := 0
	var last := 0
	var takes := 0

class Thing:
	var id := 0
	var name := ""
	var what := ""
	var by := 0
	var at := ""              # "p" a person, "t" a town, "beast", "hoard", "ruin", "hex"
	var at_id := 0

class Beast:
	var id := 0
	var kind := ""
	var hex := 0
	var name := ""
	var lair := ""
	var hoard := []
	var dead := -1
	var hurt := -1
	var hurt_n := 0
	var e := -1
	var last := -1
	var last_t := 0

class Strange:
	var id := 0
	var kind := ""            # "lake", "wood", "isle"
	var hexes := []
	var name := ""
	var y := 0
	var e := -1
	var stays := false        # a hill still in the air over the map

class Civ:
	var id := 0
	var name := ""
	var way := ""
	var lang := ""
	var says := {}            # question -> answer
	var why := {}             # question -> the event that changed it
	var ship := ""
	var ships := -1           # the event that gave it ships
	var changed := NEVER
	var grew := false

class Pillar:
	var id := 0
	var hex := 0
	var name := ""
	var lit := true
	var why := -1
	var by := ""              # who opened it, and from where

class Event:
	var id := 0
	var y := 0
	var kind := ""
	var big := 0              # 1 small news .. 9 everyone knows it
	var txt := ""             # with links: {p3} a person, {t2} a town, {r1} a realm, {a0} a thing, {b0} a beast, ...
	var noun := ""            # the event as a thing: "the killing of {p3}"
	var hex := -1
	var why := []
	var kids := []


var changes_map := false
var cancel := false           # set from the main thread: the history stops at the next year

var hexes: Array = []
var towns_all: Array = []     # T
var people: Array = []        # P
var realms: Array = []        # R
var houses: Array = []        # family names
var things: Array = []        # A
var beasts: Array = []        # B
var strange: Array = []       # S
var civs: Array = []          # C
var pillars: Array = []
var events: Array = []        # EV
var year := 0

var _a := 0                   # the random numbers' state
var _data := {}
var _samples := {}
var _kept := 0                # the first so many pillars stand on the map (changes_map off): nobody takes one away, some go dark
var _places := []             # the map's towns, then its places to settle: [hex id, name, tier, on the map]
var _open := []
var _busy := {}               # hex id -> true: a town, a monument, a landmark or a place to settle stands there
var _sites := []              # the places to settle, by hex id
var _hills = null             # where a hill can go up and stay up: [[the seven hexes, middle first], its hill country], ...
var _marks := {}              # monument or landmark kind -> [{hex, name}]
var _pieces := {}             # "forest", "lake", "hills" -> [{hexes, name, used}]
var _folk := {}               # people id -> its entry in peoples.json
var _q := {}                  # question id -> its entry
var _used_names := {}
var _house_names := {}
var _by_name := {}            # first name -> everyone who had it
var _alive: Array = []
var _claims := {}             # person id -> the living person who claims a town
var _wars: Array = []
var _open_wars: Array = []
var _pacts: Array = []        # {"a", "b", "e", "off"}
var _living_c = null          # the living realms, in order; null: ask again
var _rulers_c := {}
var _towns_c = null
var _gaps := {}
var _bad := 0                 # the hunger: years left, where, its event
var _bad_cul := ""
var _bad_why := -1
var _dark := false
var _dark_n := 0
var _dark_since := 0
var _dark_why := -1
var _dark_last := -99
var _guild_mark := {}
var _guild_born := -1
var _guild_dead := -1
var _guild_folk: Array = []
var _guild_e := -1
var _style := {}
var _told := {}
var _seen := 0
var _once := {}
var _hints: Array = []        # [kind, event]
var _ship := {}               # the empty ship: {"e", "t", "y"}
var _plan: Array = []         # the beasts to come: {"m", "kind", "y"}
var _towers: Array = []
var _camps: Array = []
var _refuge: Array = []
var _ref := RegEx.create_from_string("\\{([pt])(\\d+)\\}")
var _name_head := RegEx.create_from_string("(?i)^[^aeiou]*[aeiou]+[^aeiou]")
var _name_tail := RegEx.create_from_string("(?i)[^aeiou]?[aeiou]+[^aeiou]*[aeiou]?[^aeiou]*$")
var _four := RegEx.create_from_string("(?i)[^aeiouy]{4}")
var _three := RegEx.create_from_string("(?i)[^aeiouy]{3}")
var _three_ok := RegEx.create_from_string("(?i)rth|sth|lst|rst|ngl|ldr|ndr|str|rsh|ght|nth")
var _thrice := RegEx.create_from_string("(.)\\1\\1")


## The whole history of the world `records` describes (World Gen v2's records; only read): take(), then live().
func simulate(records: Array, map_seed: int, history_seed := 1) -> bool:
	take(records)
	return live(map_seed, history_seed)


## Lives the years. False when it was cancelled or the map has fewer than two towns to live in.
func live(map_seed: int, history_seed := 1) -> bool:
	_data = _read(PEOPLES_PATH)
	var bases: Dictionary = _read(NAMES_PATH).get("bases", {})
	for k in bases:
		_samples[k] = bases[k].samples
	if _data.is_empty() or _samples.is_empty():
		return false
	for f in _data.folk:
		_folk[f.id] = f
	for q in _data.questions:
		_q[q.id] = q
	_a = ((map_seed * 7919) ^ (history_seed * 104729) ^ 0x51ED) & M32
	_read_land()
	if cancel or towns_all.filter(func(t): return t.real).size() < 2:
		return false
	for t in towns_all:
		_used_names[t.name.to_lower()] = true
	for m in _marks.get("prior_pillar", []):
		_pillar(m.hex, m.name)
	var hearths: Array = _marks.get("cold_hearth", [])
	_guild_mark = hearths[0] if not hearths.is_empty() else {}
	if not changes_map:
		_lose_pillars()
	_plan_wonders()
	_first_towns()
	for y in range(2, YEARS + 1):
		if cancel:
			return false
		year = y
		_towns_year()
		_plague()
		_people_year()
		_wonders_year()
		_peoples_year()
		_politics_year()
		for x in living():
			for k in x.rel:
				var f: Feeling = x.rel[k]
				f.v += 0.6 if f.v < base(x.civ, realms[k].civ) else -0.6
				if f.v > -8.0:
					f.why = f.why.slice(-1)
	_today()
	return true


static func _read(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not d is Dictionary:
		push_warning("[WorldHistory] %s could not be read: this world has no history" % path)
		return {}
	return d


# ── Chance, lists, words ──────────────────────────────────────────────────────

func r() -> float:   # mulberry32
	_a = (_a + 0x6D2B79F5) & M32
	var t := ((_a ^ (_a >> 15)) * (1 | _a)) & M32
	t = ((t + (((t ^ (t >> 7)) * (61 | t)) & M32)) & M32) ^ t
	return float(t ^ (t >> 14)) / 4294967296.0

func ri(a: int, b: int) -> int:
	return a + int(r() * (b - a + 1))

func chance(p: float) -> bool:
	return r() < p

func pick(a: Array):   # draws even from an empty list: null
	var i := int(r() * a.size())
	return a[i] if not a.is_empty() else null

## One of [[item, weight], ...], or null when nothing weighs anything.
func weigh(a: Array):
	var s := 0.0
	for x in a:
		s += maxf(0.0, x[1])
	if s <= 0.0:
		return null
	var v := r() * s
	for x in a:
		v -= maxf(0.0, x[1])
		if v <= 0.0:
			return x[0]
	return a[-1][0]

func shuffled(a: Array) -> Array:
	a = a.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := int(r() * (i + 1))
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a

## The first item with the highest key, or null.
static func top(a: Array, key: Callable):
	var best = null
	var best_k := -INF
	for x in a:
		var k := float(key.call(x))
		if k > best_k:
			best_k = k
			best = x
	return best

## Sorted by key, lowest first; equal ones keep their order.
static func by(a: Array, key: Callable) -> Array:
	var rows := []
	for i in a.size():
		rows.append([float(key.call(a[i])), i])
	rows.sort()
	return rows.map(func(x): return a[x[1]])

static func first(a: Array, ok: Callable):
	for x in a:
		if ok.call(x):
			return x
	return null

static func rnd(x: float) -> int:
	return floori(x + 0.5)

static func last_of(a: Array):   # -1: none (event ids)
	return a[-1] if not a.is_empty() else -1

static func an(s: String) -> String:
	return ("an " if s.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + s

static func count(n: int, one: String) -> String:
	return "%d %s" % [n, one if n == 1 else one + "s"]

func nm(p: Person) -> String: return "{p%d}" % p.id
func tn(t: Town) -> String: return "{t%d}" % t.id
func rn(x: Realm) -> String: return "{r%d}" % x.id
func cn(i: int) -> String: return "{c%d}" % i
static func he(p: Person) -> String: return "he" if p.sex == 1 else "she"
static func his(p: Person) -> String: return "his" if p.sex == 1 else "her"
static func him(p: Person) -> String: return "him" if p.sex == 1 else "her"

## A sentence with its links written out.
func words(s: String) -> String:
	var out := ""
	var i := 0
	while true:
		var a := s.find("{", i)
		if a < 0:
			break
		var b := s.find("}", a)
		out += s.substr(i, a - i) + _link(s[a + 1], int(s.substr(a + 2, b - a - 2)))
		i = b + 1
	out += s.substr(i)
	var up := true   # a capital after every full stop
	for k in out.length():
		var ch := out[k]
		if up and ch != " ":
			if ch != ch.to_upper():
				out = out.substr(0, k) + ch.to_upper() + out.substr(k + 1)
			up = false
		elif ch == " " and k > 0 and out[k - 1] in [".", "!", "?"]:
			up = true
	return out

func _link(kind: String, i: int) -> String:
	match kind:
		"p": return people[i].n + " " + houses[people[i].h]
		"t": return towns_all[i].name
		"r": return realms[i].name
		"a": return things[i].name
		"b": return beasts[i].name
		"s": return strange[i].name
		"i": return pillars[i].name
		"c": return civs[i].name
	return ""

## Writes an event into the record. hex -1: everywhere. `why`: the events behind it (-1 is dropped); `also`: links to
## people and towns it touches without naming them.
func ev(kind: String, big: int, txt: String, noun: String, hex: int, why: Array = [], also := "") -> int:
	var e := Event.new()
	e.id = events.size()
	e.y = year
	e.kind = kind
	e.big = big
	e.txt = txt
	e.noun = noun
	e.hex = hex
	for w in why:
		if w != null and w >= 0 and not w in e.why and e.why.size() < 3:
			e.why.append(w)
	events.append(e)
	for w in e.why:
		events[w].kids.append(e.id)
	for m in _ref.search_all(txt + also):
		var o = people[int(m.get_string(2))] if m.get_string(1) == "p" else towns_all[int(m.get_string(2))]
		if o.ev.is_empty() or o.ev[-1] != e.id:
			o.ev.append(e.id)
	return e.id


# ── The land ──────────────────────────────────────────────────────────────────

## Copies the land, its towns and its marks out of the records.
func take(records: Array) -> void:
	for rec in records:
		if rec.get("beyond", false):
			continue
		var h := Hex.new()
		h.i = hexes.size()
		h.x = rec.coord.x
		h.y = rec.coord.y
		h.q = h.x - (h.y - (h.y & 1)) / 2
		h.biome = str(rec.biome)
		h.cul = str(rec.culture)
		h.feature = str(rec.feature)
		h.river = str(rec.river)
		h.lake = rec.is_lake
		hexes.append(h)
		var tier := str(rec.get("town_tier", ""))
		if tier != "" and tier != "city_quarter" and str(rec.location_name) != "":
			_places.append([h.i, str(rec.location_name), tier, true])
		if changes_map and rec.get("settle_site", false):
			_open.append([h.i, "", "site", false])
		if rec.get("settle_site", false):
			_sites.append(h.i)
		if rec.get("settle_site", false) or rec.get("is_zone", false) or rec.has("monument") or rec.has("landmark"):
			_busy[h.i] = true
		for key in ["monument", "landmark"]:
			var kind := str(rec.get(key, ""))
			if kind != "":
				if not _marks.has(kind):
					_marks[kind] = []
				_marks[kind].append({"hex": h.i, "name": str(rec.get(key + "_name", ""))})


func _read_land() -> void:
	var n := hexes.size()
	var at := {}
	for h in hexes:
		at[Vector2i(h.x, h.y)] = h.i
	var nb := PackedInt32Array()
	nb.resize(n * 6)
	var cost := PackedFloat64Array()
	cost.resize(n)
	var sea := PackedByteArray()
	sea.resize(n)
	for h in hexes:
		var k := 0
		for d in (EDGE_ODD if h.y % 2 != 0 else EDGE_EVEN):
			var j: int = at.get(Vector2i(h.x, h.y) + d, -1)
			nb[h.i * 6 + k] = j
			k += 1
			if j >= 0:
				h.nb.append(j)
		cost[h.i] = 1.5 if h.lake else COST.get(h.biome, 1.0)
		sea[h.i] = 1 if h.biome == "sea" and not h.lake else 0
	for f in _places + _open:
		var t := Town.new()
		t.id = towns_all.size()
		t.hex = f[0]
		t.name = f[1]
		t.tier = f[2]
		t.real = f[3]
		t.cul = hexes[t.hex].cul
		var num := {"grass": 0, "coast": 0, "forest": 0, "hills": 0, "mountain": 0, "sea": 0}
		var rivers := 0
		for i in _ring(t.hex, 3):
			if hexes[i].river != "":
				rivers += 1
			if not hexes[i].lake and num.has(hexes[i].biome):
				num[hexes[i].biome] += 1
		t.food = num.grass + num.coast + rivers * 0.7
		t.wood = num.forest
		t.ore = num.hills + num.mountain * 1.5
		t.sea = num.sea
		t.cap = TOWN_CAP[t.tier] * (0.75 + minf(t.food, 26.0) / 52.0)
		towns_all.append(t)
	for t in towns_all:
		if cancel:
			return
		var d := _spread(t.hex, n, nb, cost, sea)
		for o in towns_all:
			t.to.append(d[o.hex])
	for kind in ["forest", "lake", "hills"]:
		_pieces[kind] = []
	if not changes_map:
		for m in _marks.get("stone_mushrooms", []):
			_pieces.forest.append({"hexes": [m.hex], "name": m.name, "used": false})
		for m in _marks.get("purple_lake", []):
			_pieces.lake.append({"hexes": [m.hex], "name": m.name, "used": false})
	_find_pieces(["forest", "lake", "hills"] if changes_map else ["hills"])


func _ring(from: int, steps: int) -> Array:
	var seen := {from: true}
	var cur := [from]
	for k in steps:
		var next := []
		for i in cur:
			for j in hexes[i].nb:
				if not seen.has(j):
					seen[j] = true
					next.append(j)
		cur = next
	return seen.keys()


## What the way from one hex to every other costs; going aboard a ship costs time.
func _spread(from: int, n: int, nb: PackedInt32Array, cost: PackedFloat64Array, sea: PackedByteArray) -> PackedFloat64Array:
	var d := PackedFloat64Array()
	d.resize(n)
	d.fill(1e9)
	d[from] = 0.0
	var buckets := []
	buckets.resize(900)
	buckets[0] = [from]
	for c in 900:
		if buckets[c] == null:
			continue
		for i: int in buckets[c]:
			var di := d[i]
			if int(di * 10.0 + 0.5) < c:
				continue
			for k in range(i * 6, i * 6 + 6):
				var j := nb[k]
				if j < 0:
					continue
				var m := di + cost[j] + (3.0 if sea[j] == 1 and sea[i] == 0 else 0.0)
				if m < d[j] and m < 89.0:
					d[j] = m
					var b := int(m * 10.0 + 0.5)
					if buckets[b] == null:
						buckets[b] = [j]
					else:
						buckets[b].append(j)
	return d


## Woods, lakes and hills as whole pieces that have a name.
func _find_pieces(kinds: Array) -> void:
	var seen := {}
	for h in hexes:
		for kind in kinds:
			var key: String = kind + str(h.i)
			if not _is_piece(h, kind) or seen.has(key):
				continue
			var comp := []
			var todo := [h.i]
			seen[key] = true
			while not todo.is_empty():
				var i: int = todo.pop_back()
				comp.append(i)
				for j in hexes[i].nb:
					if _is_piece(hexes[j], kind) and not seen.has(kind + str(j)):
						seen[kind + str(j)] = true
						todo.append(j)
			if hexes[comp[0]].feature != "" and comp.size() >= (2 if kind == "lake" else 8):
				_pieces[kind].append({"hexes": comp, "name": hexes[comp[0]].feature, "used": false})

static func _is_piece(h: Hex, kind: String) -> bool:
	return h.lake if kind == "lake" else h.biome == kind

func dist(i: int, j: int) -> int:
	var a: Hex = hexes[i]
	var b: Hex = hexes[j]
	var dq := a.q - b.q
	var dr := a.y - b.y
	return (absi(dq) + absi(dr) + absi(dq + dr)) / 2

func nearest(i: int, reach := 99) -> Array:
	return by(towns().filter(func(t): return dist(t.hex, i) < reach), func(t): return dist(t.hex, i))


# ── People ────────────────────────────────────────────────────────────────────

func age(p: Person) -> int: return year - p.b
func adult(p: Person) -> bool: return p.d < 0 and year - p.b >= 16
func unwed(p: Person) -> bool:
	return adult(p) and (p.sp < 0 or people[p.sp].d >= 0) and age(p) < 45

func folk_of(t: Town) -> Array:
	return t.folk.map(func(i): return people[i])

func kids_of(p: Person) -> Array:
	var out := []
	for k in p.kids:
		if people[k].d < 0:
			out.append(people[k])
	return out

func realm_of(p: Person) -> Realm:
	if _living_c == null:
		living()
	return _rulers_c.get(p.id)

func title(p: Person) -> String:
	var x := realm_of(p)
	if x == null:
		return ""
	match says(x.civ, "rule"):
		"vote": return "Speaker "
		"named": return "Warden "
	if x.towns.size() > 1:
		return "King " if p.sex == 1 else "Queen "
	return "Lord " if p.sex == 1 else "Lady "

## "a dwarf smith", "an elf".
func what(p: Person) -> String:
	var job := {"guild": "adventurer"}.get(p.job, p.job) as String
	return an(str(_folk[p.folk].one) + (" " + job if job != "" else ""))

func _house(cul: String) -> int:
	var parts: Array = _data.family_names[cul]
	var n := ""
	var k := 0
	while true:
		n = str(pick(parts[0])) + str(pick(parts[1]))
		if not _house_names.has(n) and _thrice.search(n) == null:
			break
		k += 1
		if k > 40:
			break
	_house_names[n] = true
	houses.append(n)
	return houses.size() - 1

## Someone new in `home`: a child (par: [father, mother] ids), or a grown-up of that age.
func person(home: Town, years: int, job := "", sex := -1, par: Array = [], h := -1) -> Person:
	var cul: String = civs[home.civ].lang
	var p := Person.new()
	p.folk = people[pick(par)].folk if not par.is_empty() else str(weigh(home.mix.keys().map(func(k): return [k, home.mix[k]])))
	p.sex = sex if sex >= 0 else (0 if chance(0.5) else 1)
	var names: Array = _data.first_names[cul][p.sex]
	for k in 13:
		p.n = pick(names)
		if k == 12 or not _name_taken(p.n, home.id, h):
			break
	var tr := []
	for k in ["amb", "tem", "hon", "gre", "wit", "cou", "kin"]:
		var mid: float = 50.0 if par.is_empty() else (people[par[0]].get(k) + people[par[1]].get(k)) / 2.0
		tr.append(clampi(rnd(mid + (r() + r() - 1.0) * (50.0 if par.is_empty() else 38.0)), 2, 98))
	p.amb = tr[0]
	p.tem = tr[1]
	p.hon = tr[2]
	p.gre = tr[3]
	p.wit = tr[4]
	p.cou = tr[5]
	p.kin = tr[6]
	p.h = h if h >= 0 else _house(cul)
	p.id = people.size()
	p.b = year - years
	p.par = par
	p.home = home.id
	p.job = job
	people.append(p)
	_alive.append(p)
	if not _by_name.has(p.n):
		_by_name[p.n] = []
	_by_name[p.n].append(p)
	home.folk.append(p.id)
	for x in par:
		people[x].kids.append(p.id)
	return p

func _name_taken(n: String, home: int, h: int) -> bool:
	for q in _by_name.get(n, []):
		if (q.d < 0 or year - q.d < 25) and (q.home == home or q.h == h):
			return true
	return false

func move(p: Person, t: Town) -> void:
	towns_all[p.home].folk.erase(p.id)
	p.home = t.id
	t.folk.append(p.id)

func hate_for(victim: Person, killer: Person, e: int) -> void:
	for k in victim.kids + [victim.sp]:
		if k >= 0 and people[k].d < 0 and k != killer.id:
			people[k].hate[killer.id] = e

func claim(p: Person, c) -> void:
	p.claim = c
	if c != null and p.d < 0:
		_claims[p.id] = p
	else:
		_claims.erase(p.id)

func die(p: Person, e: int) -> void:
	if p.d >= 0:
		return
	p.d = year
	p.die_ev = e
	_claims.erase(p.id)
	towns_all[p.home].folk.erase(p.id)
	for a in things:
		if a.at == "p" and a.at_id == p.id:
			var heir = top(kids_of(p), func(k): return -k.b)
			a.at = "p" if heir != null else "t"
			a.at_id = heir.id if heir != null else p.home
	var x := realm_of(p)
	if x != null:
		_succession(x, p, e)

func wed(a: Person, b: Person) -> void:
	a.sp = b.id
	b.sp = a.id
	if a.home != b.home:
		if realm_of(b) != null or (realm_of(a) == null and chance(0.5)):
			move(a, towns_all[b.home])
		else:
			move(b, towns_all[a.home])

func _people_year() -> void:
	_alive = _alive.filter(func(p): return p.d < 0)
	for p: Person in _alive.duplicate():
		if p.d >= 0:
			continue
		var a := age(p)
		var t: Town = towns_all[p.home]
		var x := realm_of(p)
		if chance(0.03 if a < 3 else (0.004 if a < 50 else (0.02 if a < 62 else (0.07 if a < 74 else 0.2)))):
			var e := -1
			var how := "a fever" if a < 12 else (str(pick(["a fever", "a fall from a horse", "a bad winter"])) if a < 55 else "old age")
			if x != null:
				e = ev("death", 3, "%s%s of %s died of %s, aged %d." % [title(p), nm(p), rn(x), how, a], "the death of " + nm(p), t.hex)
			elif p.ev.size() > 4:
				e = ev("death", 1, "%s died of %s in %s, aged %d." % [nm(p), how, tn(t), a], "the death of " + nm(p), t.hex)
			die(p, e)
			continue
		# children of the families we follow
		var s: Person = people[p.sp] if p.sp >= 0 else null
		if p.sex == 0 and s != null and s.d < 0 and a >= 18 and a < 43 and p.kids.size() < 6 \
				and (x != null or realm_of(s) != null or (p.kids.size() < 2 and p.ev.size() + s.ev.size() > 1)) and chance(0.24):
			chance(0.5)
			person(t, 0, "", -1, [s.id, p.id], p.h if x != null else s.h)
		elif unwed(p) and x == null and a < 40 and chance(0.05):
			var o = first(folk_of(t), func(q): return q.sex != p.sex and unwed(q) and absi(q.b - p.b) < 14 and q.h != p.h)
			if o != null:
				wed(p, o)
		if x != null and unwed(p) and a > 17 and chance(0.3):
			var o = first(folk_of(t), func(q): return q.sex != p.sex and unwed(q) and q.h != p.h and absi(q.b - p.b) < 18)
			wed(p, o if o != null else person(t, ri(18, 28), "", 1 - p.sex))
		if adult(p) and a < 60 and not p.hate.is_empty():
			_revenge(p, t)
		# an ambitious heir, a poisoned cup
		if p.d < 0 and x != null and a > 45:
			var h = top(kids_of(p), func(k): return -k.b)
			if h != null and adult(h) and h.amb > 76 and h.hon < 34 and chance(0.03):
				die(p, ev("poison", 7, "%s%s died at supper, aged %d. Only %s knew why: %s had waited long enough." % [title(p), nm(p), a, nm(h), he(h)],
					"the poisoning of " + nm(p), t.hex))
	for x in living():
		if x.regent < 0:
			continue
		var g: Person = people[x.regent]
		var h: Person = people[x.ruler]
		if g.d >= 0:
			x.regent = -1
			continue
		if age(h) < 16:
			continue
		var seat: Town = towns_all[x.seat]
		x.regent = -1
		if g.amb > 60 and g.hon < 55 and not h.id in g.kids:
			var to = first(living(), func(o): return o != x)
			var e := ev("usurp", 8, "%s came of age, and %s did not give back the rule of %s. %s %s." % [nm(h), nm(g), rn(x), nm(h),
				"was sent away to " + tn(towns_all[to.seat]) if to != null else "was locked away"], "the stealing of %s's crown" % nm(h), seat.hex, [x.reg_ev])
			h.hate[g.id] = e
			_crown(x, g)
			if to != null:
				move(h, towns_all[to.seat])
			claim(h, {"t": x.seat, "e": e})
		else:
			ev("crown", 2, "%s came of age, and %s gave %s the rule of %s the same day." % [nm(h), nm(g), him(h), rn(x)], "the coming of age of " + nm(h),
				seat.hex, [x.reg_ev])

func _revenge(p: Person, t: Town) -> void:
	var ids := p.hate.keys()
	ids.sort()
	for k in ids:
		var q: Person = people[k]
		if q.d >= 0:
			p.hate.erase(k)
			continue
		if not chance((p.tem + p.cou - p.kin) / 4200.0) or t.to[q.home] >= 45.0:
			continue
		var e0: int = p.hate[k]
		var win := r() * (p.cou + 20) > r() * (q.cou + (70 if realm_of(q) != null else 10))
		var rq := realm_of(q)
		var tq: Town = towns_all[q.home]
		p.hate.erase(k)
		if win:
			var e := ev("murder", 8 if rq != null else 5, "%s found %s%s in %s and killed %s. It was for %s." % [nm(p), title(q), nm(q), tn(tq), him(q),
				events[e0].noun], "the killing of " + nm(q), tq.hex, [e0])
			hate_for(q, p, e)
			var rp: Realm = realms[t.realm] if t.realm >= 0 else null
			die(q, e)
			if rq != null and rp != null and rp != rq and rq.dead < 0:
				feel(rq, rp, -55.0, e)
			if chance(0.55):
				var e2 := ev("hanged", 3, "%s was caught on the road and hanged." % nm(p), "the hanging of " + nm(p), tq.hex, [e])
				if rq != null and rq.dead < 0 and people[rq.ruler].d < 0:
					hate_for(p, people[rq.ruler], e2)
				die(p, e2)
		else:
			var e := ev("failed", 3, "%s tried to kill %s%s for %s, and died trying." % [nm(p), title(q), nm(q), events[e0].noun], "the attempt on " + nm(q), tq.hex, [e0])
			hate_for(p, q, e)
			die(p, e)
		return


# ── Realms ────────────────────────────────────────────────────────────────────

func living() -> Array:
	if _living_c == null:
		_living_c = realms.filter(func(x): return x.dead < 0)
		_rulers_c = {}
		for x in _living_c:
			if not _rulers_c.has(x.ruler):
				_rulers_c[x.ruler] = x
	return _living_c

func realm(t: Town, ruler: Person, names: Array = []) -> Realm:
	var x := Realm.new()
	x.id = realms.size()
	x.civ = t.civ
	x.name = str(pick(names if not names.is_empty() else REALM_NAMES[says(t.civ, "rule")])).replace("N", t.name)
	var used := living().map(func(o): return o.color)
	var left := shuffled(range(COLORS).filter(func(c): return not c in used))
	x.color = left[0] if not left.is_empty() else x.id % COLORS
	x.born = year
	x.seat = t.id
	x.ruler = ruler.id
	realms.append(x)
	_living_c = null
	give(t, x)
	return x

func _end(x: Realm) -> void:
	x.dead = year
	_living_c = null
	for q in wars(x):
		q.end = year

func give(t: Town, x: Realm) -> void:
	if t.realm >= 0:
		var o: Realm = realms[t.realm]
		o.towns = o.towns.filter(func(i): return i != t.id)
	t.realm = x.id if x != null else -1
	if x != null:
		x.towns.append(t.id)
	_gaps.clear()

func rel(a: Realm, b: Realm) -> Feeling:
	if not a.rel.has(b.id):
		a.rel[b.id] = Feeling.new()
	return a.rel[b.id]

func feel(a: Realm, b: Realm, d: float, e: int) -> void:
	for f in [rel(a, b), rel(b, a)]:
		f.v = clampf(f.v + d, -100.0, 100.0)
		(f.why if d < 0.0 else f.good).append(e)

func size(x: Realm) -> int:
	var s := 0
	for i in x.towns:
		s += towns_all[i].pop
	return s

func gap(a: Realm, b: Realm) -> float:
	var key := a.id * 4096 + b.id
	if not _gaps.has(key):
		var m := 1e9
		for i in a.towns:
			for j in b.towns:
				m = minf(m, towns_all[i].to[j])
		_gaps[key] = m
	return _gaps[key]

func near(x: Realm, d: float) -> Array:
	return living().filter(func(o): return o != x and gap(x, o) < d)

func wars(x: Realm) -> Array:
	return _open_wars.filter(func(q): return q.end < 0 and (q.a == x.id or q.b == x.id))

func at_war(a: Realm, b: Realm) -> bool:
	for q in _open_wars:
		if q.end < 0 and ((q.a == a.id and q.b == b.id) or (q.a == b.id and q.b == a.id)):
			return true
	return false

func _end_realm(x: Realm, e: int) -> void:
	_end(x)
	var ru: Person = people[x.ruler]
	if ru.d >= 0:
		return
	var seat: Town = towns_all[x.seat]
	var fam := [ru] + kids_of(ru)
	var f = top(living(), func(o): return rel(o, x).v + 40.0 - towns_all[o.seat].to[x.seat] / 2.0)
	if f == null or f.towns.is_empty():
		return
	var to: Town = towns_all[f.seat]
	for p in fam:
		move(p, to)
	var e2 := ev("exile", 4, "%s lost %s and fled to %s%s." % [nm(ru), tn(seat), tn(to), " with %s family" % his(ru) if fam.size() > 1 else ""],
		"the exile of " + nm(ru), to.hex, [e])
	for p in fam:
		if p != ru:
			p.ev.append(e2)
		claim(p, {"t": x.seat, "e": e2})

## A new ruler is the moment a far town asks itself why it still sends taxes.
func _loosen(x: Realm, why: Array) -> void:
	if x.dead >= 0 or x.towns.size() < 4:
		return
	var pull := func(t): return t.to[x.seat] / 26.0 + t.unrest / 40.0 + (0.5 if t.civ != x.civ else 0.0) + x.towns.size() / 14.0
	var b = top(x.towns.map(func(i): return towns_all[i]).filter(func(t): return t.id != x.seat and t.pop > 160 and t.loose <= year - 20), pull)
	if b == null or not chance(minf(0.42, (pull.call(b) - 1.1) * 0.26)):
		return
	b.loose = year
	var ru: Person = people[x.ruler]
	if ru.d >= 0:
		return
	var l = top(folk_of(b).filter(func(p): return adult(p) and realm_of(p) == null and age(p) < 60 and x.regent != p.id), func(p): return p.amb)
	if l == null:
		l = person(b, ri(26, 44), "captain")
	var was := what(l)
	l.job = ""
	var old := x.towns.duplicate()
	var y := realm(b, l)
	for i in old:
		var t: Town = towns_all[i]
		if i != b.id and i != x.seat and t.to[b.id] < t.to[x.seat] * 0.7 and chance(0.7):
			give(t, y)
	var more := y.towns.size() - 1
	var e := ev("split", 7, "%s, %s of %s, did not come to swear loyalty to %s. %s stopped sending taxes, and %s began." % [nm(l), was, tn(b), nm(ru),
		tn(b) + (" and %s" % ("one other town" if more == 1 else "%d other towns" % more) if more > 0 else ""), rn(y)], "the breaking away of " + tn(b),
		b.hex, why + b.anger.slice(-2))
	feel(x, y, -42.0, e)
	b.unrest = 0.0
	b.anger = []
	b.taken = null

func _crown(x: Realm, p: Person) -> void:
	x.ruler = p.id
	x.regent = -1
	_living_c = null
	if p.home != x.seat:
		move(p, towns_all[x.seat])
	p.job = ""
	if p.claim != null and p.claim.t == x.seat:
		claim(p, null)

func _succession(x: Realm, dead: Person, e: int) -> void:
	var n := events.size()
	_next_ruler(x, dead, e)
	var why := [e]
	for k in range(n, events.size()):
		if events[k].kind in ["crown", "regent"]:
			why = [k]
			break
	_loosen(x, why)

func _next_ruler(x: Realm, dead: Person, e: int) -> void:
	if x.dead >= 0 or x.towns.is_empty():
		return
	var seat: Town = towns_all[x.seat]
	var here_too := func(p): return towns_all[p.home].realm == x.id or p.home == x.seat
	var kids := by(kids_of(dead), func(k): return k.b)
	var line := kids.duplicate()
	if not dead.par.is_empty():
		for k in people[dead.par[0]].kids:
			if people[k].d < 0 and k != dead.id:
				line.append(people[k])
	line = line.filter(func(p): return realm_of(p) == null)
	var why := [e]
	var here := folk_of(seat).filter(func(p): return adult(p) and realm_of(p) == null and age(p) < 66)
	var eldest = first(kids, func(p): return adult(p) and realm_of(p) == null and here_too.call(p))
	match says(x.civ, "rule"):
		"vote":
			var c = weigh(here.map(func(p): return [p, pow(p.wit + p.kin + p.cou + (40 if p in kids else 0), 3)]))
			if c == null:
				c = person(seat, ri(28, 45), "smith")
			var n := ri(2, maxi(6, rnd(seat.pop / 9.0)))
			var was := what(c)
			_crown(x, c)
			var e1 := ev("crown", 3, "%s voted. %s, %s, won by %d votes." % [tn(seat), nm(c),
				"the %s of %s" % ["son" if c.sex == 1 else "daughter", nm(dead)] if c in kids else was, n], "the vote that chose " + nm(c), seat.hex, why)
			var sore = first(([eldest] if eldest != null else []) + here, func(p): return p != c and p.amb > 68 and p.hon < 42)
			if sore != null and x.towns.size() > 1 and chance(0.4):
				_split_off(x, sore, c, [e1], "said the votes had been counted wrong")
			return
		"named":
			var c = top(here.filter(func(p): return not p in kids and p.sp != dead.id), func(p): return p.hon + p.wit)
			if c == null:
				c = person(seat, ri(28, 45), "scholar")
			var was := what(c)
			_crown(x, c)
			var sore: bool = eldest != null and eldest.amb > 55
			var e1 := ev("crown", 4 if sore else 3, "%s had named %s, %s, to rule next.%s" % [nm(dead), nm(c), was, "" if eldest == null
				else " %s, the ruler's own %s, heard it at the funeral." % [nm(eldest), "son" if eldest.sex == 1 else "daughter"]], "the naming of " + nm(c), seat.hex, why)
			if sore:
				if x.towns.size() > 1 and chance(0.4):
					_split_off(x, eldest, c, [e1], "would not follow " + nm(c))
				else:
					claim(eldest, {"t": seat.id, "e": e1})
			return
	if line.is_empty():
		var c = top(folk_of(seat).filter(func(p): return adult(p) and realm_of(p) == null), func(p): return p.amb)
		if c == null:
			c = person(seat, ri(28, 45), "captain")
		var was: String = c.job
		_crown(x, c)
		ev("crown", 4, "%s left no heir. %s, %s, took the rule of %s." % [nm(dead), nm(c), "of no great family" if was == "" else "the town's " + was, rn(x)],
			"the end of the %s line" % houses[dead.h], seat.hex, why)
		return
	var heir: Person = line[0]
	var rival = first(line.slice(1), func(p): return adult(p) and p.amb > 62 and p.hon < 48 and here_too.call(p))
	if age(heir) < 16:
		var g = top(folk_of(seat).filter(func(p): return adult(p) and p != heir and realm_of(p) == null), func(p): return p.wit + (1000 if p.sp == dead.id else 0))
		_crown(x, heir)
		if g != null:
			x.regent = g.id
			var a := age(heir)
			x.reg_ev = ev("regent", 3, "%s was %s when %s died. %s ruled %s for %s." % [nm(heir), "not yet one" if a == 0 else count(a, "year") + " old", nm(dead),
				nm(g), rn(x), him(heir)], "the child ruler of " + rn(x), seat.hex, why)
		return
	_crown(x, heir)
	var e1 := ev("crown", 2, "%s followed %s as ruler of %s, aged %d." % [nm(heir), nm(dead), rn(x), age(heir)], "the crowning of " + nm(heir), seat.hex, why)
	if rival != null and x.towns.size() > 1 and chance(0.75):
		_split_off(x, rival, heir, [e1] + why, "would not kneel to " + nm(heir))

func _split_off(x: Realm, rival: Person, heir: Person, why: Array, said: String) -> void:
	var parts := by(x.towns.filter(func(i): return i != x.seat), func(i): return -towns_all[i].pop)
	var home: Town = towns_all[parts[0]]
	move(rival, home)
	rival.job = ""
	var y := realm(home, rival)
	for i in parts:
		var t: Town = towns_all[i]
		if i != home.id and t.to[home.id] < t.to[x.seat]:
			give(t, y)
	var e2 := ev("split", 8, "%s %s. %s took %s and began %s." % [nm(rival), said, he(rival).capitalize(), tn(home), rn(y)],
		"the split between %s and %s" % [nm(heir), nm(rival)], home.hex, why)
	feel(x, y, -70.0, e2)
	rival.hate[heir.id] = e2
	heir.hate[rival.id] = e2


# ── Towns ─────────────────────────────────────────────────────────────────────

func towns() -> Array:
	if _towns_c == null:
		_towns_c = towns_all.filter(func(t): return t.born >= 0 and t.dead < 0)
	return _towns_c

func treasures(t: Town) -> Array:
	return things.filter(func(a): return a.at == "t" and a.at_id == t.id)

func _make(p: Person, t: Town) -> void:
	var c: Array = _data.treasures[t.cul]
	var taken := func(n): return things.any(func(a): return a.name == n)
	var n := ""
	for k in 21:
		n = pick(c[1])
		if not taken.call(n):
			break
	if taken.call(n):
		return
	var a := Thing.new()
	a.id = things.size()
	a.name = n
	a.what = pick(c[0])
	a.by = p.id
	a.at = "t"
	a.at_id = t.id
	things.append(a)
	ev("made", 3, "%s of %s finished %s finest work: a %s called {a%d}." % [nm(p), tn(t), his(p), a.what, a.id], "the making of {a%d}" % a.id, t.hex)

func _new_name(cul: String) -> String:
	var s: Array = _samples[cul]
	for k in 60:
		var a: String = pick(s)
		var b: String = pick(s)
		var m := _name_head.search(a)
		var z := _name_tail.search(b)
		if m == null or z == null:
			continue
		var n := m.get_string() + z.get_string().to_lower()
		if n.length() > 4 and n.length() < 11 and not _used_names.has(n.to_lower()) and not n in s and _thrice.search(n.to_lower()) == null \
				and _four.search(n) == null and (_three.search(n) == null or _three_ok.search(n) != null):
			_used_names[n.to_lower()] = true
			return n
	return "New " + str(pick(s))

func _found(t: Town, pop: int, leader: Person, x: Realm, from: Town) -> void:
	if from != null:
		t.civ = from.civ
		t.mix = _drift(from.mix)
	if t.name == "":
		t.name = _new_name(t.cul)
	if t.born < 0:
		t.born = year
	t.dead = -1
	t.pop = pop
	t.wealth = 5.0
	t.realm = -1
	_towns_c = null
	if leader.home != t.id:
		move(leader, t)
	if x != null:
		give(t, x)

func _ruin(t: Town, e: int, how: String) -> void:
	t.dead = year
	t.last_dead = year
	t.how = how
	t.ruin_ev = e
	_towns_c = null
	var x: Realm = realms[t.realm] if t.realm >= 0 else null
	give(t, null)
	var go = top(towns().filter(func(o): return o.to[t.id] < 40.0), func(o): return -o.to[t.id])
	var ppl := folk_of(t)
	if go != null:
		var n := rnd(t.pop * 0.45)
		_blend(go, t, n)
		go.pop += n
		go.unrest += 12.0
		for p in ppl:
			move(p, go)
		if n > 90:
			ev("flight", 3, "About %d people from %s walked to %s with what they could carry." % [rnd(n / 10.0) * 10, tn(t), tn(go)], "the flight from " + tn(t),
				go.hex, [e])
	else:
		for p in ppl:
			die(p, e)
	t.pop = 0
	if not changes_map and year > YEARS * RUINS_FROM and _may_stay_empty(t):
		t.lost = chance(RUIN_CHANCE)
	for a in treasures(t):
		if chance(0.6):
			a.at = "ruin"
		elif go != null:
			a.at_id = go.id
	if x != null and x.dead < 0:
		if x.towns.is_empty():
			_end_realm(x, e)
		elif x.seat == t.id:
			_new_seat(x)
			var seat: Town = towns_all[x.seat]
			ev("seat", 3, "%s was ruled from %s from then on." % [rn(x), tn(seat)], "the move to " + tn(seat), seat.hex, [e])

## An emptied town may stay a ruin on the map, if few others have and no place to settle loses its only town in reach.
func _may_stay_empty(t: Town) -> bool:
	var most := mini(RUINS_MOST, towns_all.size() / RUINS_SHARE)
	if t.tier == "city" or towns_all.filter(func(o): return o.lost).size() >= most:
		return false
	return _sites.all(func(i): return (dist(i, t.hex) > TOWN_IN_REACH
		or towns_all.any(func(o): return o != t and not o.lost and dist(i, o.hex) <= TOWN_IN_REACH)))

func _new_seat(x: Realm) -> void:
	x.seat = top(x.towns, func(i): return towns_all[i].pop)
	if people[x.ruler].d < 0:
		move(people[x.ruler], towns_all[x.seat])

func _first_towns() -> void:
	year = 1
	var own := towns_all.filter(func(t): return t.real)
	var want := mini(8, maxi(5, rnd(own.size() / 2.4)))
	var starts := []
	for t in by(shuffled(own), func(t): return -{"city": 2, "town": 1, "hamlet": 0}[t.tier]):
		if starts.size() >= want:
			break
		if starts.all(func(o): return o.to[t.id] > 13.0):
			starts.append(t)
	for t: Town in starts:
		_begin(t)
		var l := person(t, ri(26, 40))
		_found(t, ri(260, 520), l, null, null)
		realm(t, l)
		wed(l, person(t, ri(20, 30), "", 1 - l.sex))
		var h: Hex = hexes[t.hex]
		ev("founded", 4, "%s, %s, and a few hundred people built %s%s." % [nm(l), what(l), tn(t), " on " + h.river if h.river != "" else
			(" by " + h.feature if h.feature != "" else "")], "the founding of " + tn(t), t.hex)

func _towns_year() -> void:
	if _bad > 0:
		_bad -= 1
	elif chance(0.028):
		_bad = ri(1, 3)
		_bad_cul = pick(LANDS)
		_bad_why = ev("hunger", 5, "%s. The hunger lasted %s." % [{"northmark": "Snow fell in summer in the north", "heartland": "It rained on every harvest in the middle country",
			"southreach": "No rain fell in the south"}[_bad_cul], "a year" if _bad == 1 else "%d years" % _bad], "the hunger of %d" % year, -1)
		for t in towns():
			if t.cul == _bad_cul:
				t.ev.append(_bad_why)
	for t: Town in towns():
		var poor := _bad > 0 and _bad_cul == t.cul
		var x: Realm = realms[t.realm]
		t.pop = maxi(20, rnd(t.pop + (t.pop * 0.035 * (1.0 - t.pop / t.cap) - (t.pop * (0.05 + maxf(0.0, 14.0 - t.food) * 0.004) if poor else 0.0))))
		t.wealth = maxf(0.0, minf(400.0, t.wealth + t.pop / 900.0 + t.ore / 14.0 + t.trade.size() * 0.9 + (1.5 if t.salt >= 0 else 0.0) - t.wealth * 0.035))
		if poor:
			t.unrest += 3.0
			if not _bad_why in t.anger:
				t.anger.append(_bad_why)
		t.unrest = maxf(0.0, t.unrest - (0.9 if t.id != x.seat and t.to[x.seat] > 20.0 else 2.0) + (0.7 if t.civ != x.civ else 0.0))
		for i in t.trade.keys():
			var o: Town = towns_all[i]
			if o.dead >= 0 or (o.realm != t.realm and o.realm >= 0 and at_war(realms[o.realm], x)):
				t.trade.erase(i)
				o.trade.erase(t.id)
		if t.pop > minf(900.0, t.cap * 0.62) and chance(0.05 * (1.8 if year > YEARS * 0.55 else 1.0)) and wars(x).is_empty():
			_send_settlers(t, x, poor)
		if t.trade.size() < 3 and chance(0.03):
			_open_road(t, x)
		# people the town needs
		var heirs := kids_of(people[x.ruler])
		var heir: Person = heirs[0] if not heirs.is_empty() else null
		for j in ["captain", "smith"] + (["priest", "scholar"] if t.pop > 500 else []) + (["merchant"] if t.pop > 1200 else []):
			if t.folk.any(func(i): return people[i].job == j) or not chance(0.35):
				continue
			var c = first(folk_of(t), func(p): return adult(p) and p.job == "" and age(p) < 40 and p.id != x.ruler and p != heir and p.claim == null)
			if c != null:
				c.job = j
			else:
				if not chance(0.85):
					pick(LANDS)
				person(t, ri(20, 34), j)
		var sm = first(folk_of(t), func(p): return p.job == "smith")
		if sm != null and sm.wit > 58 and not things.any(func(a): return a.by == sm.id) and t.wealth > 40.0 and chance(0.04):
			_make(sm, t)
		if t.pop < 45 and t.born < year - 20 and chance(0.2):
			_ruin(t, ev("left", 4, "The last families left %s. There were not enough hands to work it." % tn(t), "the emptying of " + tn(t), t.hex, t.anger.slice(-2)), "left")

## A crowded or hungry town sends people out.
func _send_settlers(t: Town, x: Realm, poor: bool) -> void:
	var to := []
	for o in towns_all:
		if o.born >= 0 and not (o.dead >= 0 and _may_return(o)):
			continue
		if t.to[o.id] < 30.0 and not (_dark and hexes[o.hex].y < -14):
			to.append([o, (3.0 if o.real else 0.7) * 30.0 / (t.to[o.id] + 4.0)])
	var o = weigh(to)
	if o == null:
		return
	_settle(o, t, x, poor)
	var other = first(living(), func(y): return y != x and y.towns.any(func(i): return towns_all[i].to[o.id] < 9.0))
	if other != null and chance(0.5):
		feel(x, other, -28.0, ev("border", 4, "%s said the land round %s was theirs. Nobody moved." % [rn(other), tn(o)], "the quarrel over " + tn(o), o.hex, [last_of(o.ev)]))

func _may_return(o: Town) -> bool:
	if changes_map:
		return year - o.dead > 40 and o.how != "dark"
	return not o.lost and year - o.dead > (60 if o.how == "dark" else RESETTLE_AFTER)

func _settle(o: Town, t: Town, x: Realm, poor: bool) -> void:
	var again := o.dead >= 0
	var ru: Person = people[x.ruler]
	var heirs := kids_of(ru)
	var heir: Person = heirs[0] if not heirs.is_empty() else null
	var l = top(folk_of(t).filter(func(p): return adult(p) and age(p) < 50 and p.id != x.ruler and x.regent != p.id and p != heir and p.claim == null),
		func(p): return p.cou)
	var sib: bool = l != null and not ru.par.is_empty() and not l.par.is_empty() and l.par[0] == ru.par[0]
	if l == null:
		l = person(t, ri(22, 36))
	var why := [_bad_why if poor else -1, o.ruin_ev if again else -1]
	_found(o, ri(60, 140), l, x, t)
	if l.sp >= 0 and people[l.sp].d < 0:
		move(people[l.sp], o)
	t.pop -= 120
	if again:
		ev("founded", 4, "%s led settlers from %s back into the ruins of %s, empty for %d years." % [nm(l), tn(t), tn(o), year - o.last_dead], "the founding of " + tn(o),
			o.hex, why)
	else:
		ev("founded", 2, "%s%s led settlers out of %s%s and founded %s." % [nm(l), ", %s of the ruler," % ("brother" if l.sex == 1 else "sister") if sib else "", tn(t),
			" to find better ground" if poor else "", tn(o)], "the founding of " + tn(o), o.hex, why)

func _open_road(t: Town, x: Realm) -> void:
	var o = top(towns().filter(func(o): return (o != t and not t.trade.has(o.id) and t.to[o.id] < 26.0
		and not (o.realm != t.realm and (at_war(realms[o.realm], x) or rel(realms[o.realm], x).v < -25.0)))), func(o): return -t.to[o.id])
	if o == null:
		return
	t.trade[o.id] = true
	o.trade[t.id] = true
	if o.realm == t.realm:
		return
	var goods := func(q, z): return "iron" if q.ore > 12.0 else ("salt fish" if q.sea > 8.0 else ("timber" if q.wood > 14.0 else z))
	var a: String = goods.call(t, "grain")
	var b: String = goods.call(o, "wool")
	feel(realms[o.realm], x, 14.0, ev("trade", 1, "%s and %s opened a road between them: %s." % [tn(t), tn(o), a + " and gossip" if a == b
		else "%s one way, %s the other" % [a, b]], "the road between %s and %s" % [tn(t), tn(o)], t.hex))

func _plague() -> void:
	if chance(0.011) and towns().size() > 5:
		var t = weigh(towns().map(func(t): return [t, t.trade.size() + (2 if t.salt >= 0 else 0)]))
		if t != null and t.sick == 0:
			var why := -1
			if t.salt >= 0:
				why = strange[t.salt].e
			elif not t.trade.is_empty():
				var road = first(towns_all[t.trade.keys()[0]].ev, func(i): return events[i].kind == "trade")
				why = road if road != null else -1
			t.sick = 3
			t.sick_ev = ev("plague", 6, "A sickness came to %s%s." % [tn(t), ". People blamed the lake" if t.salt >= 0 else (" on a ship" if t.sea > 6.0 else " with a trader")],
				"the sickness of %d" % year, t.hex, [why])
	for t: Town in towns():
		if t.sick == 0:
			continue
		t.sick -= 1
		t.pop = rnd(t.pop * (1.0 - (0.1 + r() * 0.22)))
		t.anger.append(t.sick_ev)
		t.unrest += 6.0
		for i in t.folk.duplicate():
			var p: Person = people[i]
			if p.d < 0 and chance(0.09):
				var x := realm_of(p)
				die(p, ev("death", 4 if x != null else 2, "%s%s died of the sickness in %s, aged %d." % [title(p), nm(p), tn(t), age(p)], "the death of " + nm(p), t.hex,
					[t.sick_ev]) if x != null or p.ev.size() > 3 else t.sick_ev)
		for i in t.trade:
			var o: Town = towns_all[i]
			if o.sick == 0 and o.dead < 0 and chance(0.32) and o.sick_y <= year - 25:
				o.sick = 3
				o.sick_y = year
				o.sick_ev = ev("plague", 3, "The sickness went down the road from %s to %s." % [tn(t), tn(o)], "the sickness in " + tn(o), o.hex, [t.sick_ev])
		t.sick_y = year
		if t.pop < 130 and t.born < year - 8 and chance(0.6):
			_ruin(t, ev("empty", 7, "The sickness emptied %s. The doors were left open." % tn(t), "the emptying of " + tn(t), t.hex, [t.sick_ev]), "sickness")


# ── The peoples: ways of life that several folk share ─────────────────────────
# Raphael's rules (2026-12-27): a civilisation is a way of life, not a race; they fight over what they believe, not over
# what they are; a folk never decides a class, a job or a temper.

func says(civ: int, q: String) -> String:
	return civs[civ].says[q]

func _answer(civ: int, q: String) -> Dictionary:
	return _q[q].answers[civs[civ].says[q]]

func _way_of(t: Town) -> String:
	var s := {"river": 1.25 if hexes[t.hex].river != "" else 0.0, "sea": t.sea / 9.0, "wood": t.wood / 12.0, "hill": t.ore / 12.0, "plain": t.food / 24.0}
	return top(s.keys(), func(k): return s[k] / (1.0 + 0.8 * civs.filter(func(x): return x.way == k).size()))

func _civ(t: Town, from: Civ) -> Civ:   # a people: new, or grown out of an older one
	var x := Civ.new()
	x.id = civs.size()
	x.way = from.way if from != null else _way_of(t)
	x.name = "the %s of %s" % [_data.ways[x.way].word, t.name]
	x.lang = t.cul
	var ships: Array = _data.ways[x.way].ships
	_style[x.way] = (_style[x.way] if _style.has(x.way) else ri(0, 1)) + 1
	x.ship = from.ship if from != null else ships[_style[x.way] % ships.size()]
	for q in _data.questions:
		var a = weigh(q.answers.keys().map(func(k): return [k, 1.0 / (1.0 + 1.4 * civs.filter(func(c): return c.says[q.id] == k).size())])) if from == null else null
		x.says[q.id] = from.says[q.id] if from != null else a
		x.why[q.id] = from.why[q.id] if from != null else -1
	civs.append(x)
	return x

## Who lives together: three to five folk, never one alone. Old friends are found together more often.
func _mix_for(way: String) -> Dictionary:
	var got := []
	var has := func(g): return got.any(func(f): return f.group == g)
	var n := ri(3, 5)
	for k in 60:
		if got.size() >= n:
			break
		var opts := []
		for f in _data.folk:
			if f in got:
				continue
			var friend: bool = _data.old_friends.any(func(p): return f.group in p and has.call(p[1] if p[0] == f.group else p[0]))
			opts.append([f, f.often * (2.2 if f.get("likes", "") == way else 1.0) * (2.4 if friend else 1.0)
				* ((0.45 if f.group == "beast-kin" else 0.0) if has.call(f.group) else 1.0) / (1.0 + 0.6 * towns_all.filter(func(t): return t.mix.has(f.id)).size())])
		var f = weigh(opts)
		if f != null:
			got.append(f)
	var m := {}
	for i in got.size():
		m[got[i].id] = (0.5 + r()) / (1.0 + i * 0.35)
	return _norm(m)

static func _norm(m: Dictionary) -> Dictionary:
	var s := 0.0
	for k in m:
		s += m[k]
	for k in m.keys():
		m[k] /= s
		if m[k] < 0.015:
			m.erase(k)
	return m

func _drift(m: Dictionary) -> Dictionary:
	var out := {}
	for k in m:
		out[k] = m[k] * (0.55 + r() * 0.9)
	return _norm(out)

func _blend(t: Town, from: Town, n: int) -> void:
	var a := float(n) / (t.pop + n)
	var m := {}
	for k in t.mix:
		m[k] = t.mix[k] * (1.0 - a)
	for k in from.mix:
		m[k] = m.get(k, 0.0) + from.mix[k] * a
	t.mix = _norm(m)

func _begin(t: Town) -> void:
	var x := _civ(t, null)
	t.civ = x.id
	t.mix = _mix_for(x.way)

func differ(a: int, b: int) -> Array:
	return [] if a == b else _data.questions.map(func(q): return q.id).filter(func(q): return says(a, q) != says(b, q))

func base(a: int, b: int) -> float:
	return 22.0 if a == b else maxf(-24.0, 20.0 - differ(a, b).size() * 6.5)

func _unlike(t: Town, x: Realm) -> String:
	var q = first(shuffled(differ(t.civ, x.civ)), func(q): return _answer(t.civ, q).has("did"))
	return "" if q == null else " The town %s. Its new rulers did not." % _answer(t.civ, q).did

func _peoples_year() -> void:
	_quarrels()
	_minds()
	_forget()
	_mysteries()
	_flight()

## Two realms that answer a question differently, and the day it mattered.
func _quarrels() -> void:
	for x in living():
		for o in near(x, 22.0):
			if o.id < x.id or x.civ == o.civ or at_war(x, o):
				continue
			var d := differ(x.civ, o.civ)
			if d.is_empty() or not chance(0.004 * d.size()):
				continue
			var swap := not chance(0.5)
			var a: Realm = o if swap else x
			var b: Realm = x if swap else o
			var opt := []
			for q in d:
				var said := _answer(b.civ, q)
				var needs := str(said.get("needs", ""))
				if (needs == "host flies" and not (b.fly != "" and says(a.civ, "sky") == "dead")) or (needs == "guest flies" and a.fly == ""):
					continue
				for s in said.quarrels:
					opt.append([[q, s], _q[q].weight / pow(1.0 + 5.0 * _told.get(s, 0), 1.6)])
			var g = weigh(opt)
			if g == null or _told.get(g[1], 0) > 2:
				continue
			_told[g[1]] = _told.get(g[1], 0) + 1
			var q: String = g[0]
			var tb: Town = towns_all[top(b.towns, func(m): return -a.towns.map(func(i): return towns_all[i].to[m]).min())]
			var ta: Town = towns_all[top(a.towns, func(m): return -tb.to[m])]
			var noun: String = {"dead": "the three merchants", "strangers": "the night in " + tn(tb), "debt": "the unpaid debt", "land": "the fields near " + tn(ta),
				"rule": "the insult in " + tn(tb), "stones": "the mason and the old stone", "sky": "the ship over " + tn(ta if says(b.civ, q) == "all" else tb),
				"beer": "the beer"}[q]
			var e := ev("quarrel", 5, str(g[1]).replace("{A}", rn(a)).replace("{B}", rn(b)).replace("{TA}", tn(ta)).replace("{TB}", tn(tb)), noun, tb.hex,
				[civs[b.civ].why[q], civs[a.civ].why[q]])
			feel(a, b, -_q[q].weight * (0.8 + r() * 0.6), e)

## After something big, a town may see things differently. Its people change with it, or it becomes a people of its own.
func _minds() -> void:
	var news := events.slice(_seen)
	_seen = events.size()
	for e: Event in news:
		for m in _data.changes_of_mind:
			if m.after != e.kind or not chance(MIND_CHANCE[m.after]):
				continue
			var t: Town = null
			if m.after == "hunger":
				t = pick(towns().filter(func(t): return t.cul == _bad_cul and t.pop > 60))
			elif m.after == "dark":
				t = pick(by(towns(), func(t): return hexes[t.hex].y).slice(0, 6))
			else:
				t = first(towns_all, func(t): return t.hex == e.hex)
				if t == null:
					t = top(towns(), func(t): return -dist(t.hex, e.hex))
			if t == null or t.civ < 0:
				continue
			var x: Civ = civs[t.civ]
			if x.says[m.question] == m.to or x.changed > year - 25:
				continue
			var own := towns().filter(func(o): return o.civ == x.id)
			var alone: bool = own.size() > 2 and t.dead < 0 and t.pop > 150 and civs.size() < 14 and not m.after in ["split", "usurp", "burned"] and chance(0.5)
			var y := x
			if alone:
				y = _civ(t, x)
				for o in own.filter(func(o): return o == t or (o.to[t.id] < 9.0 and chance(0.6))):
					o.civ = y.id
				if t.realm >= 0 and realms[t.realm].seat == t.id:
					realms[t.realm].civ = y.id
			var e2 := ev("mind", 7 if alone else 5, str(m.text).replace("{T}", tn(t)).replace("{C}", "the town" if alone else cn(x.id))
				+ (" The rest of %s would not have it, and before long %s were a people of their own." % [cn(x.id), cn(y.id)] if alone else ""),
				"the birth of " + cn(y.id) if alone else "the day %s changed their minds" % cn(x.id), t.hex, [e.id])
			y.says[m.question] = m.to
			y.why[m.question] = e2
			y.changed = year
			x.changed = year
			if m.question == "sky" and m.to == "dead":
				for o in living():
					if o.civ == y.id:
						o.fly = ""
			break

## A town ruled by others for long enough forgets, unless it is angry.
func _forget() -> void:
	for t: Town in towns():
		if t.realm < 0 or t.civ == realms[t.realm].civ:
			t.under = 0
			continue
		var x: Realm = realms[t.realm]
		t.under += 1
		if t.under > 45 and t.unrest < 16.0 and chance(0.03):
			var old := t.civ
			var d = first(shuffled(differ(old, x.civ)), func(q): return _answer(old, q).has("did"))
			t.civ = x.civ
			t.under = 0
			ev("forget", 3, "The children in %s had grown up with the ways of %s.%s" % [tn(t), cn(x.civ), "" if d == null
				else " Only the oldest still remembered that the town once %s." % _answer(old, d).did], "the forgetting in " + tn(t), t.hex, [t.taken.e if t.taken != null else -1])

## Things nobody in the world can explain (peoples.json "cliffhangers"): once each.
func _hint(k: String, t: Town, big := 6, hex := -1, why: Array = [], p: Person = null) -> int:
	var noun: String = {"shadow": "the shadow over " + tn(t), "ship": "the empty ship", "boots": "the flight of " + nm(p) if p != null else "", "letter": "the letter in the crystal",
		"wall": "the room under " + tn(t), "song": "the verse nobody will translate", "light": "the green light under " + tn(t)}[k]
	var e := ev("hint", big, str(_data.cliffhangers[k]).replace("{T}", tn(t)).replace("{P}", "%s, %s," % [nm(p), what(p)] if p != null else "")
		.replace("{H}", his(p) if p != null else "their"), noun, hex if hex >= 0 else t.hex, why)
	_hints.append([k, e])
	_once[k] = true
	return e

func _mysteries() -> void:
	var all := towns()
	if all.size() < 4:
		return
	var mine := func(): return weigh(all.filter(func(t): return t.ore > 8.0 and t.pop > 200).map(func(t): return [t, t.ore]))
	if not _once.has("shadow") and year > 60 and chance(0.02):
		_hint("shadow", pick(all))
	if _ship.is_empty() and year > YEARS * 0.3 and (chance(0.03) or year > YEARS * 0.55):
		var t: Town = weigh(all.map(func(t): return [t, 6 if says(t.civ, "sky") == "all" else 1]))
		var i: int = pick(hexes[t.hex].nb.filter(func(i): return hexes[i].biome != "sea") + [t.hex])
		_ship = {"e": _hint("ship", t, 8, i, _hints.filter(func(h): return h[0] == "shadow").map(func(h): return h[1])), "t": t.id, "y": year}
	if not _once.has("light") and year > 80 and chance(0.012):
		var t = mine.call()
		if t != null:
			_hint("light", t)
	if not _once.has("wall") and year > 120 and chance(0.01):
		var t = mine.call()
		if t != null:
			_hint("wall", t)
	if not _once.has("song") and year > 100 and chance(0.012):
		var t = pick(all.filter(func(t): return t.mix.get("reptile", 0.0) > 0.12))
		if t != null:
			_hint("song", t, 4)
	if not _ship.is_empty() and not _once.has("boots") and year > _ship.y + 35 and chance(0.03):
		var x = pick(living().filter(func(x): return x.fly != ""))
		if x != null:
			var t: Town = towns_all[x.seat]
			var p = top(folk_of(t).filter(func(p): return adult(p) and realm_of(p) == null and x.regent != p.id), func(p): return p.cou)
			if p != null:
				die(p, _hint("boots", t, 7, -1, [_ship.e, x.fly_ev], p))

## An old stone has gone dark: some peoples mind, and somebody writes a letter.
func _stone_gone(t: Town, x: Realm, e: int) -> void:
	for o in living():
		if o != x and says(o.civ, "stones") == "holy" and says(x.civ, "stones") != "holy" and gap(o, x) < 34.0:
			feel(o, x, -34.0, e)
	if not _once.has("letter") and chance(0.75):
		_hint("letter", t, 7, -1, [e])

## The ships people on the ground build, once they have a crystal. Each people has its own style.
func _flight() -> void:
	var isle = first(strange, func(s): return s.kind == "isle")
	if _ship.is_empty() and isle == null:
		return
	for x: Realm in living():
		var cv: Civ = civs[x.civ]
		var seat: Town = towns_all[x.seat]
		if x.fly != "" or says(x.civ, "sky") != "all":
			continue
		if cv.ships >= 0 and events[cv.ships].y < year - 6:
			x.fly = cv.ship
			x.fly_ev = cv.ships
			continue
		var kin = first(living(), func(o): return o != x and o.fly != "" and o.civ == x.civ)
		var has_ship: bool = not _ship.is_empty() and towns_all[_ship.t].realm == x.id
		var near_isle: bool = isle != null and x.towns.any(func(i): return dist(towns_all[i].hex, isle.hexes[0]) < 18)
		var friend = first(living(), func(o): return o != x and o.fly != "" and rel(x, o).v > 8.0)
		if seat.wealth < 20.0 or not chance(0.14 if has_ship else (0.1 if kin != null else (0.07 if near_isle else (0.045 if friend != null else 0.012)))):
			continue
		var sm = first(folk_of(seat), func(p): return adult(p) and realm_of(p) == null and p.job in ["scholar", "smith"])
		if sm == null:
			sm = person(seat, ri(24, 50), "smith")
		var how := "paid a fortune for one blue crystal from the market, and built a ship round it"
		var why: int = _ship.e if not _ship.is_empty() else isle.e
		if has_ship:
			how = "took the crystal out of the empty ship, and found out what it did by floating off a roof with it"
			why = _ship.e
		elif near_isle:
			how = "brought a blue crystal down from {s%d}, and found out what it did by floating off a roof with it" % isle.id
			why = isle.e
		elif kin != null or friend != null:
			how = "bought a ship from %s and took it apart to see how it worked" % rn(kin if kin != null else friend)
			why = (kin if kin != null else friend).fly_ev
		x.fly = cv.ship
		x.fly_ev = ev("fly", 8, "%s, %s of %s, %s. %s now builds %s." % [nm(sm), what(sm), tn(seat), how, rn(x), cv.ship], "the first flight over " + tn(seat), seat.hex, [why])
		if cv.ships < 0:
			cv.ships = x.fly_ev
		if sm.nick == "":
			sm.nick = "the Flier"
		seat.wealth += 25.0
	for x: Realm in living():
		if x.fly != "" and says(x.civ, "sky") != "all":
			x.fly = ""
		if x.fly == "":
			continue
		if chance(0.007):
			var t: Town = towns_all[pick(x.towns)]
			var ns := near(x, 30.0)
			var u: Town = towns_all[pick(ns[0].towns)] if not ns.is_empty() and chance(0.6) else t
			var h = pick(hexes.filter(func(h): return h.biome != "sea" and dist(h.i, u.hex) < 6 and dist(h.i, u.hex) > 1))
			if h != null:
				ev("wreck", 5, "A ship from %s came down in a storm near %s, carrying %s.%s" % [rn(x), tn(u), pick(_data.cargo), " It is still lying there." if changes_map else ""],
					"the wreck near " + tn(u), h.i, [x.fly_ev])
		var yng = first(near(x, 24.0), func(o): return says(o.civ, "sky") != "all" and year - events[x.fly_ev].y > 30)
		if yng != null and not civs[yng.civ].grew and chance(0.012):
			var c: Civ = civs[yng.civ]
			c.grew = true
			var t: Town = towns_all[yng.seat]
			var m = first(_data.changes_of_mind, func(m): return m.after == "port")
			c.why["sky"] = ev("mind", 5, str(m.text).replace("{T}", tn(t)).replace("{C}", cn(c.id)), "the day %s changed their minds" % cn(c.id), t.hex, [x.fly_ev])
			c.says["sky"] = "all"


# ── Rulers: promises, marriages, quarrels, wars, risings and the ones who come back ──

func _politics_year() -> void:
	for x in living():
		if x.dead < 0:
			_rule(x)
	_open_wars = _open_wars.filter(func(q): return q.end < 0)
	for q in _open_wars.duplicate():
		_war_year(q)
	_risings()
	var ids := _claims.keys()   # a claim goes on to the children
	ids.sort()
	var i := 0
	while i < ids.size():
		var p: Person = _claims[ids[i]]
		i += 1
		if age(p) <= 40 or realm_of(p) != null:
			continue
		for k in kids_of(p):
			if k.claim == null and realm_of(k) == null:
				claim(k, p.claim)
				ids.insert(ids.bsearch(k.id), k.id)

func _leader(x: Realm) -> Person:
	var ru: Person = people[x.ruler]
	if adult(ru) and age(ru) < 62 and ru.cou > 48:
		return ru
	var kid = first(kids_of(ru), func(k): return adult(k) and k.cou > 50 and realm_of(k) == null)
	if kid != null:
		return kid
	for i in x.towns:
		for j in towns_all[i].folk:
			if people[j].job == "captain" and adult(people[j]):
				return people[j]
	return person(towns_all[x.seat], ri(25, 40), "captain")

func _strength(x: Realm, t: Town, lead: Person, home: bool) -> float:
	var men := 0.0
	var money := 0.0
	for i in x.towns:
		var o: Town = towns_all[i]
		men += o.pop * (0.09 if o.to[t.id] < 18.0 else (0.035 if o.to[t.id] < 30.0 else 0.008))
		money += o.wealth
	return men * (1.0 + money / 900.0) * (0.8 + lead.cou / 250.0 + lead.wit / 250.0) * (1.12 + t.walls * 0.14 if home else 1.0) \
		* (1.25 if x.fly != "" and not home else 1.0) * (0.7 + r() * 0.6)

func _war(a: Realm, b: Realm, e: int) -> void:
	var q := War.new()
	q.a = a.id
	q.b = b.id
	q.start = year
	q.e = e
	q.last = e
	_wars.append(q)
	_open_wars.append(q)

func _declare(a: Realm, b: Realm, because: Array, reason: String) -> void:
	var ru: Person = people[a.ruler]
	var e := ev("war", 7, "%s%s of %s went to war with %s%s." % [title(ru), nm(ru), rn(a), rn(b), reason], "the war between %s and %s" % [rn(a), rn(b)],
		towns_all[b.seat].hex, because)
	_war(a, b, e)
	feel(a, b, -25.0, e)
	for x in [a, b]:
		for i in x.towns:
			for o in towns_all[i].trade.keys():
				if towns_all[o].realm == (b if x == a else a).id:
					towns_all[i].trade.erase(o)
					towns_all[o].trade.erase(i)
	for p in _pacts.filter(func(p): return not p.off and (p.a == b.id or p.b == b.id)):   # promises to come and help
		var f: Realm = realms[p.b if p.a == b.id else p.a]
		if f.dead >= 0 or f == a or at_war(f, a):
			continue
		var fr: Person = people[f.ruler]
		if fr.d >= 0 or (fr.hon > 42 and not wars(f).is_empty()) or (f.rest > year and chance(0.7)):
			continue
		var home: int = towns_all[f.seat].hex
		if fr.hon > 42:
			var e2 := ev("ally", 4, "%s kept the promise to %s and marched on %s." % [nm(fr), rn(b), rn(a)], "the promise %s kept" % nm(fr), home, [e, p.e])
			_war(f, a, e2)
			feel(f, a, -30.0, e2)
			feel(f, b, 25.0, e2)
		else:
			p.off = true
			feel(f, b, -40.0, ev("broken", 5, "%s asked %s for the help %s had promised. Nobody came." % [rn(b), nm(fr), he(fr)], "the promise %s broke" % nm(fr), home, [e, p.e]))

func _peace(q: War, txt: String) -> int:
	q.end = year
	for i in [q.a, q.b]:
		realms[i].rest = year + ri(9, 24)
	var a: Realm = realms[q.a]
	var b: Realm = realms[q.b]
	var e := ev("peace", 3, txt, "the peace of %d" % year, towns_all[b.seat].hex, [q.last])
	rel(a, b).v = maxf(rel(a, b).v, -30.0)
	rel(b, a).v = maxf(rel(b, a).v, -30.0)
	return e

func _war_year(q: War) -> void:
	var a: Realm = realms[q.a]
	var b: Realm = realms[q.b]
	if a.dead >= 0 or b.dead >= 0 or a.towns.is_empty() or b.towns.is_empty():
		q.end = year
		return
	if year == q.start and not chance(0.5):
		return
	if chance(0.78) and not _battle(q, a, b):
		return
	var years := year - q.start
	if years < 2 or not chance(0.2 + years * 0.07):
		return
	var lose := b if q.score > 0 else a
	var win := a if q.score > 0 else b
	var ka = first(kids_of(people[lose.ruler]), func(p): return unwed(p) and age(p) < 32)
	var kb = first(kids_of(people[win.ruler]), func(p): return ka != null and unwed(p) and p.sex != ka.sex and age(p) < 32)
	if ka != null and kb != null and chance(0.4):
		var e := _peace(q, "The war between %s and %s ended with a wedding: %s married %s." % [rn(a), rn(b), nm(ka), nm(kb)])
		wed(ka, kb)
		feel(a, b, 45.0, e)
	elif q.score == 0:
		_peace(q, "After %s %s and %s stopped fighting. Neither had won anything." % [count(years, "year"), rn(a), rn(b)])
	else:
		var e := _peace(q, "%s paid %s to go home. The war had lasted %s." % [rn(lose), rn(win), count(years, "year")])
		var seat: Town = towns_all[lose.seat]
		seat.wealth *= 0.55
		towns_all[win.seat].wealth += 25.0
		seat.unrest += 10.0
		seat.anger.append(e)

## One battle of a war. False: the year is over for this war (a small fight, a peace, a realm gone).
func _battle(q: War, a: Realm, b: Realm) -> bool:
	var forth := chance(0.62 + q.score * 0.06)
	var x := a if forth else b
	var y := b if forth else a
	var close := by(y.towns, func(i): return x.towns.map(func(j): return towns_all[j].to[i]).min())
	var t: Town = towns_all[close[1] if close.size() > 1 and chance(0.3) else close[0]]
	var lx := _leader(x)
	var ly := _leader(y)
	var sx := _strength(x, t, lx, false)
	var sy := _strength(y, t, ly, true)
	var won := sx > sy
	var ratio := sx / sy
	var spots: Array = (hexes[t.hex].nb + [t.hex]).filter(func(i): return hexes[i].biome != "sea")
	var spot = pick(spots)
	if spot == null:
		spot = t.hex
	var dead := rnd((sx + sy) * (0.04 + r() * 0.1))
	var loser := ly if won else lx
	var victor := lx if won else ly
	q.dead += dead
	t.pop = maxi(25, t.pop - rnd(dead * 0.4))
	q.score += (1 if won else -1) * (1 if x == a else -1)
	var falls := chance(0.2 + (minf(0.2, ratio * 0.06) if won else 0.05))
	if not falls and dead < 400 and not (won and ratio > 1.18) and chance(0.7):
		if won:
			t.unrest += 2.0
		return false
	var ground: String = hexes[spot].river if hexes[spot].river != "" else hexes[spot].feature
	var e := ev("battle", 6 if falls else 3, "%s beat %s%s %s %s. About %d died%s." % [nm(victor), title(loser), nm(loser), "at %s, near" % ground if ground != "" else "outside", tn(t),
		maxi(10, rnd(dead / 10.0) * 10), ", and %s was one of them" % nm(loser) if falls else ""], "the battle near " + tn(t), spot, [q.e])
	q.last = e
	if falls:
		hate_for(loser, victor, e)
		var sw = first(things, func(o): return o.at == "p" and o.at_id == loser.id)
		if sw != null:
			if chance(0.5):
				sw.at_id = victor.id
				ev("taken", 3, "%s carried off {a%d}, the %s of %s." % [nm(victor), sw.id, sw.what, nm(loser)], "the taking of {a%d}" % sw.id, spot, [e])
			else:
				sw.at = "hex"
				sw.at_id = spot
				ev("lost", 4, "{a%d} was never found after the battle." % sw.id, "the loss of {a%d}" % sw.id, spot, [e])
		die(loser, e)
	for p in pillars:
		if p.lit and p.id >= _kept and dist(p.hex, spot) < 5 and dead > 120 and chance(0.16):
			p.lit = false
			p.why = ev("pillar", 4, "The fighting broke {i%d}. Its light went out. Nobody thought about it again." % p.id, "the breaking of {i%d}" % p.id, p.hex, [e])
	if a.dead >= 0 or b.dead >= 0:
		q.end = year
		return false
	if not (won and ratio > 1.18 and t.id in y.towns):
		return true
	var cruel := lx.tem - lx.kin * 0.6 + (18.0 if rel(x, y).v < -70.0 else 0.0)
	var hoard := treasures(t)
	var loot: Thing = hoard[0] if not hoard.is_empty() else null
	if cruel > 42.0 and chance(0.55):
		var e2 := ev("burned", 9, "%s burned %s. Of %d people, fewer than half got out." % [nm(lx), tn(t), maxi(50, rnd(t.pop / 50.0) * 50)], "the burning of " + tn(t), t.hex,
			[e] + rel(x, y).why.slice(-1))
		feel(x, y, -60.0, e2)
		for o in living():
			if o != x and o != y and gap(o, x) < 30.0:
				feel(o, x, -14.0, e2)
		for i in t.folk:
			if chance(0.5):
				people[i].hate[lx.id] = e2
		if loot != null:
			if chance(0.6):
				loot.at_id = x.seat
			else:
				loot.at = "ruin"
		_ruin(t, e2, "burned")
	else:
		var weeks := ri(3, 30)
		var fell: String = pick(["%s opened its gates to %s." % [tn(t), nm(lx)], "%s held out for %d weeks, and then gave up to %s." % [tn(t), weeks, nm(lx)],
			"%s took %s in one night." % [nm(lx), tn(t)], "Somebody in %s left a door open for %s, and the town fell." % [tn(t), nm(lx)]])
		var e2 := ev("taken", 6, fell + (_unlike(t, x) if t.civ != x.civ else ""), "the fall of " + tn(t), t.hex, [e])
		t.taken = {"y": year, "e": e2}
		t.unrest += 26.0
		t.anger.append(e2)
		give(t, x)
		feel(x, y, -20.0, e2)
		if loot != null and chance(0.7):
			var seat: Town = towns_all[x.seat]
			loot.at_id = x.seat
			ev("taken", 3, "{a%d} was carried from %s to %s." % [loot.id, tn(t), tn(seat)], "the taking of {a%d}" % loot.id, seat.hex, [e2])
			feel(x, y, -10.0, e2)
		if y.towns.is_empty():
			_end_realm(y, e2)
			ev("fallen", 8, "%s was no more. It had lasted %s." % [rn(y), count(year - y.born, "year")], "the end of " + rn(y), t.hex, [e2])
			q.end = year
			return false
		if y.seat == t.id:
			_new_seat(y)
	if y.dead >= 0 or y.towns.is_empty():
		q.end = year
		return false
	q.takes += 1
	if (q.takes >= 2 and chance(0.75)) or chance(0.3):
		_peace(q, "%s had what it came for, and the war with %s stopped." % [rn(x), rn(y)])
		return false
	return true

## A ruler's year: what could be done, weighed by temper, and one of them chosen.
func _rule(x: Realm) -> void:
	var p: Person = people[x.ruler]
	var all := 0
	for o in living():
		all += size(o)
	if float(size(x)) / all > 0.36:   # everybody is afraid of the biggest
		for o in near(x, 26.0):
			rel(o, x).v -= 1.3
			rel(x, o).v -= 0.6
	if p.d >= 0 or (x.regent >= 0 and chance(0.7)) or not chance(0.42):
		return
	var seat: Town = towns_all[x.seat]
	var busy := not wars(x).is_empty()
	var ns := near(x, 26.0)
	var opt := []
	for o: Realm in ns:
		var f := rel(x, o)
		var v := f.v
		var q: Person = people[o.ruler]
		if q.d >= 0 or at_war(x, o):
			continue
		var weight := float(size(x)) / (size(o) + 1)
		var there: Town = towns_all[o.seat]
		var tired := x.rest > year and v > -80.0
		if not busy and not tired and v < -30.0 and weight > 0.55:
			opt.append([_declare.bind(x, o, f.why.slice(-1), ". The reason was " + events[f.why[-1]].noun if not f.why.is_empty() else ""),
				(p.tem + p.amb - p.kin * 0.7) / 150.0 * minf(2.0, weight) * (-v / 45.0)])
		if not busy and _bad > 0 and _bad_cul == seat.cul and there.cul != seat.cul and weight > 0.7:
			opt.append([_declare.bind(x, o, [_bad_why], " for bread. %s own fields were empty" % his(p).capitalize()), (p.cou + 50 - p.hon) / 70.0])
		if not busy and not tired and p.claim != null and towns_all[p.claim.t].realm == o.id:
			opt.append([_declare.bind(x, o, [p.claim.e], " to take back %s, which had been %s family's" % [tn(towns_all[p.claim.t]), his(p)]), p.amb / 18.0])
		if not busy and not tired and weight > 1.5 and there.wealth > 90.0 and p.gre > 64 and v < 25.0:
			opt.append([_declare.bind(x, o, [], ". %s was rich, and %s was not" % [tn(there), he(p)]), (p.gre - p.hon * 0.5) / 34.0])
		if v > -12.0 and not _pacts.any(func(k): return not k.off and events[k.e].y > year - 45 and ((k.a == x.id and k.b == o.id) or (k.a == o.id and k.b == x.id))):
			opt.append([_pact.bind(x, o), (p.wit + p.hon) / 620.0 * (1.9 if near(o, 30.0).any(func(z): return z != x and size(z) > size(o) * 1.3) else 0.5)])
		if v > -45.0:
			var k1 = first(kids_of(p), func(k): return unwed(k) and age(k) < 30 and realm_of(k) == null)
			var k2 = null if k1 == null else first([q] + kids_of(q), func(k): return unwed(k) and age(k) < 40 and k.sex != k1.sex and k.h != k1.h)
			if k2 != null:
				opt.append([_wedding.bind(x, o, k1, k2), 1.25])
	if x.towns.size() == 1 and not busy and x.born < year - 8:
		for o: Realm in ns:
			var both := ""
			for q in shuffled(["dead", "strangers", "debt", "land", "beer", "stones"]):
				if both == "" and says(x.civ, q) == says(o.civ, q):
					both = _answer(x.civ, q).get("did", "")
			var v := rel(x, o).v
			if v > 9.0 and size(o) > size(x) * 1.2 and not at_war(x, o) and both != "":
				opt.append([_join.bind(x, o, both), 0.55 + v / 60.0])
	if seat.wealth > 45.0:
		var wt: Town = towns_all[top(x.towns, func(i): return -towns_all[i].walls)]
		if wt.walls < 3:
			opt.append([_build_walls.bind(p, seat, wt), 2.0 if wt.ev.any(func(i): return events[i].y > year - 15 and events[i].kind in ["battle", "beast"]) else 0.35])
		if seat.wealth > 80.0:
			opt.append([_build_gift.bind(p, seat), p.kin / 330.0])
	if p.gre > 58 and seat.wealth < 120.0:
		opt.append([_tax.bind(p, x, seat, busy), (p.gre - p.kin * 0.5) / 30.0])
	if seat.unrest > 14.0 and p.kin > 55:
		opt.append([_open_stores.bind(p, seat), p.kin / 40.0])
	for i in x.towns:
		var t: Town = towns_all[i]
		if t.civ != x.civ and p.tem + p.hon * 0.3 > p.kin and t.banned <= year - 45:
			var q = first(shuffled(differ(t.civ, x.civ)), func(q): return _answer(t.civ, q).has("do"))
			if q != null:
				opt.append([_ban.bind(p, t, q), 0.28])
	opt.append([func(): pass, 1.1])
	weigh(opt).call()

func _pact(x: Realm, o: Realm) -> void:
	var e := ev("pact", 3, "%s and %s promised to defend each other's towns." % [nm(people[x.ruler]), nm(people[o.ruler])], "the promise between %s and %s" % [rn(x), rn(o)],
		towns_all[x.seat].hex, rel(x, o).good.slice(-1))
	_pacts.append({"a": x.id, "b": o.id, "e": e, "off": false})
	feel(x, o, 22.0, e)

func _wedding(x: Realm, o: Realm, k1: Person, k2: Person) -> void:
	var at: int = towns_all[x.seat].hex
	if chance(0.7):
		var e := ev("wedding", 3, "%s of %s married %s of %s." % [nm(k1), rn(x), nm(k2), rn(o)], "the wedding of %s and %s" % [nm(k1), nm(k2)], at, rel(x, o).good.slice(-1))
		wed(k1, k2)
		feel(x, o, 34.0, e)
		return
	var home: Town = towns_all[k1.home]
	var love = first(folk_of(home), func(z): return z.sex != k1.sex and unwed(z) and z != k2 and z.h != k1.h)
	if love == null:
		love = person(home, ri(19, 28), "smith", 1 - k1.sex)
	var e := ev("jilted", 6, "%s was promised to %s of %s, and ran off with %s, %s, the night before the wedding." % [nm(k1), nm(k2), rn(o), nm(love), what(love)],
		"the wedding %s ran from" % nm(k1), at)
	wed(k1, love)
	feel(x, o, -46.0, e)

func _join(x: Realm, o: Realm, both: String) -> void:
	var seat: Town = towns_all[x.seat]
	both = " ".join(Array(both.split(" ")).map(func(w): return "their" if w == "its" else w))
	ev("union", 5, "%s was tired of standing alone, and asked to join %s. Both %s, which settled most of it." % [tn(seat), rn(o), both], "the joining of " + tn(seat), seat.hex,
		[last_of(seat.anger), last_of(rel(x, o).good)])
	for i in x.towns.duplicate():
		var t: Town = towns_all[i]
		give(t, o)
		t.unrest = 0.0
		t.taken = null
	_end(x)

func _build_walls(p: Person, seat: Town, wt: Town) -> void:
	var last := wt.ev.filter(func(i): return events[i].kind in ["battle", "burned", "taken", "beast"]).slice(-1)
	wt.walls += 1
	seat.wealth -= 30.0
	if not last.is_empty() and chance(0.45):
		ev("walls", 2, "%s built %s %s." % [nm(p), ["the first walls round", "higher walls round", "a third ring of walls round"][wt.walls - 1], tn(wt)], "the walls of " + tn(wt),
			wt.hex, last)

func _build_gift(p: Person, seat: Town) -> void:
	seat.wealth -= 45.0
	var gift: String = pick(_data.gifts.filter(func(z): return seat.sea > 6.0 or not "harbour" in z))
	seat.unrest -= 8.0
	ev("built", 2, "%s gave %s %s." % [nm(p), tn(seat), gift], "the building of " + tn(seat), seat.hex, [_bad_why if "granary" in gift else -1])

func _tax(p: Person, x: Realm, seat: Town, busy: bool) -> void:
	seat.wealth += 28.0
	if not (_bad > 0 or (busy and chance(0.35))) and chance(0.93):
		seat.unrest += 4.0
		return
	var e := ev("tax", 2, "%s raised the taxes of %s%s." % [nm(p), rn(x), ", in the middle of the hunger" if _bad > 0 else (" to pay for the war" if busy else "")],
		nm(p) + "'s taxes", seat.hex, [_bad_why if _bad > 0 else -1])
	for i in x.towns:
		towns_all[i].unrest += 9.0
		towns_all[i].anger.append(e)

func _open_stores(p: Person, seat: Town) -> void:
	seat.unrest -= 16.0
	ev("kind", 2, "%s opened %s own stores to %s." % [nm(p), his(p), tn(seat)], "the open stores of " + nm(p), seat.hex, seat.anger.slice(-1))
	if p.nick == "" and chance(0.5):
		p.nick = "the Kind"

func _ban(p: Person, t: Town, q: String) -> void:
	t.banned = year
	var e := ev("ban", 5, "%s%s forbade %s to %s." % [title(p), nm(p), tn(t), _answer(t.civ, q).do], "the ban on " + tn(t), t.hex,
		[t.taken.e if t.taken != null else -1, civs[t.civ].why[q]])
	t.unrest += 20.0
	t.anger.append(e)

## Towns that were taken remember it for two generations.
func _risings() -> void:
	for t: Town in towns():
		if t.realm < 0:
			continue
		var x: Realm = realms[t.realm]
		if x.dead >= 0 or (x.seat == t.id and t.unrest < 48.0):
			continue
		if t.taken != null and year - t.taken.y < 60:
			t.unrest += 1.4
		if t.civ != x.civ:
			t.unrest += 0.5
		if t.unrest > 30.0 and t.rose <= year - 18:
			_maybe_rise(t, x)
		t.anger = t.anger.filter(func(i): return year - events[i].y < 55).slice(-5)

func _maybe_rise(t: Town, x: Realm) -> void:
	var exile: Person = null
	for i in _claims:
		var p: Person = _claims[i]
		if p.claim.t == t.id and adult(p) and age(p) < 60 and realm_of(p) == null and (exile == null or p.id < exile.id):
			exile = p
	if not chance((t.unrest - 26.0) / 300.0 + (0.035 if exile != null and exile.amb > 45 else 0.0)):
		return
	var ru: Person = people[x.ruler]
	var own_seat := x.seat == t.id
	var back := exile != null and chance(0.75)
	var l: Person = exile if back else top(folk_of(t).filter(func(p): return adult(p) and realm_of(p) == null and p.h != ru.h), func(p): return p.cou)
	if l == null:
		l = person(t, ri(24, 40), "miller")
	t.rose = year
	var because: Array = [exile.claim.e if back else -1] + t.anger.slice(-2)
	var lead := _leader(x)
	var win := r() * (t.pop * (0.09 + t.walls * 0.02)) * (1.0 + l.cou / 100.0) * (1.0 if wars(x).is_empty() else 2.0) * (1.0 + t.to[x.seat] / 24.0) \
		* (1.3 if t.civ != x.civ else 1.0) > r() * mini(size(x), 5200) * 0.055 * (1.0 + lead.cou / 140.0)
	var reason: String = events[t.anger[-1]].noun if not t.anger.is_empty() else ""
	if l.home != t.id:
		move(l, t)
	if not win:
		var e := ev("crushed", 5, "%s raised %s against %s%s. %s put it down and hanged %s in the square." % [nm(l), tn(t), rn(x), " over " + reason if reason != "" else "",
			nm(lead), him(l)], "the hanging of " + nm(l), t.hex, because)
		hate_for(l, lead, e)
		die(l, e)
		t.unrest = 12.0
		t.anger.append(e)
		t.pop = rnd(t.pop * 0.94)
		return
	var away: int = year - events[l.claim.e].y if back else 0
	var e := ev("return", 8, "%s came back to %s %s. The people opened the gate at night, and %s lost the town." % [nm(l), tn(t),
		"within the year" if away == 0 else "after " + count(away, "year"), rn(x)],
		"the return of " + nm(l), t.hex, because) if back else ev("rising", 8, "%s threw out the rulers of %s. %s, %s, led them%s." % [tn(t), rn(x), nm(l), what(l),
		". They had not forgotten " + reason if reason != "" else ""], "the rising of " + tn(t), t.hex, because)
	t.unrest = 0.0
	t.anger = []
	t.taken = null
	if own_seat and x.towns.size() == 1:
		_end(x)
		hate_for(ru, l, e)
		var b = top(towns().filter(func(o): return o != t and o.realm != x.id), func(o): return -t.to[o.id])
		if b != null:
			move(ru, b)
			claim(ru, {"t": t.id, "e": e})
	var y := realm(t, l, [] if back else FREE_NAMES)
	claim(l, null)
	if x.dead < 0:
		if own_seat:
			x.seat = top(x.towns, func(i): return towns_all[i].pop)
			move(ru, towns_all[x.seat])
		feel(x, y, -50.0, e)


# ── Wonders: beasts, the dark, strange places, the old guild ──────────────────
# Every one of them sits on a real hex of the map: the lairs, crypts, pillars, camps and towers World Gen v2 placed.

func _plan_wonders() -> void:
	for m in shuffled(_marks.get("dragon_lair", [])):
		_plan.append({"m": m, "kind": "dragon", "y": 0})
	for m in shuffled(_marks.get("goblin_warren", [])).slice(0, 2):
		_plan.append({"m": m, "kind": "goblins", "y": 0})
	for m in shuffled(_marks.get("demon_crypt", [])).slice(0, 1):
		_plan.append({"m": m, "kind": "crypt", "y": 0})
	for p in _plan:
		p.y = ri(35, rnd(YEARS * 0.6)) if p.kind == "dragon" else ri(20, rnd(YEARS * 0.75))
	_towers = shuffled(_marks.get("watchtower", []))
	_camps = shuffled(_marks.get("bandit_hideout", []))
	_refuge = shuffled(_marks.get("refugee_camp", []))
	_pieces.forest = shuffled(_pieces.forest.filter(func(p): return p.hexes.size() < 170))
	_pieces.lake = shuffled(_pieces.lake)
	_pieces.hills = shuffled(_pieces.hills)

func _pillar(hex: int, called: String) -> void:
	var p := Pillar.new()
	p.id = pillars.size()
	p.hex = hex
	p.name = called
	pillars.append(p)

## As many pillars as the map still has, that it has no more: each a few steps from a town, on open ground.
func _lose_pillars() -> void:
	_kept = pillars.size()
	var free := hexes.filter(func(h): return h.biome in ["grass", "forest", "hills"] and not h.lake and h.river == "")
	for k in _kept:
		var t: Town = pick(towns_all)
		var spots := free.filter(func(h): return dist(h.i, t.hex) in [4, 5, 6, 7, 8])
		if not spots.is_empty():
			_pillar(pick(spots).i, "the Pillar of " + _new_name(t.cul))

func _wonders_year() -> void:
	_beasts()
	_dig()
	if not changes_map:
		_explain_places()
	_dark_year()
	_guild_year()
	_small_things()
	if not changes_map and year > YEARS - RESETTLE_FROM:
		for t in towns_all.filter(func(t): return t.dead >= 0 and _may_return(t)):
			if chance(0.12):
				_resettle(t)

func _beast_name() -> String:
	var s: Array = _samples.elder
	var a: String = pick(s)
	var b: String = pick(s)
	var n := a.substr(0, ceili(a.length() * 0.6)) + b.right(3)
	var m := _thrice.search(n)
	return n if m == null else n.substr(0, m.get_start() + 2) + n.substr(m.get_end())

func _beasts() -> void:
	for p in _plan:
		if p.y != year:
			continue
		var close := nearest(p.m.hex, 30)
		if close.is_empty():
			p.y += 12
			continue
		var t: Town = close[0]
		var b := Beast.new()
		b.id = beasts.size()
		b.kind = p.kind
		b.hex = p.m.hex
		b.lair = p.m.name
		b.name = _beast_name() if p.kind == "dragon" else ("the goblins of " if p.kind == "goblins" else "the thing in ") + b.lair
		beasts.append(b)
		match b.kind:
			"dragon":
				b.e = ev("beast", 6, ("Miners from %s dug too far into the mountain and woke a dragon. People called it {b%d}." if t.ore > 9.0
					else "A dragon came over the sea and settled in the cliffs near %s. People called it {b%d}.") % [tn(t), b.id], "the coming of {b%d}" % b.id, b.hex, [], tn(t))
			"goblins":
				b.e = ev("beast", 3, "Goblins dug themselves in at %s, a day from %s." % [b.lair, tn(t)], "the goblins near " + tn(t), b.hex,
					t.ev.filter(func(i): return events[i].kind in ["battle", "burned"]).slice(-1))
			_:
				b.e = ev("beast", 4, "Something moved into %s. The shepherds of %s stopped going near it." % [b.lair, tn(t)], "the thing in " + b.lair, b.hex)
	for b: Beast in beasts:
		if b.dead >= 0:
			continue
		if chance(0.12 * (1.0 if b.kind == "dragon" else 0.42) + (0.3 if b.hurt == year - 1 else 0.0)):
			_attack(b)
		elif b.last >= 0 and chance(0.075 + (0.0 if b.kind == "dragon" else 0.03)):
			_hunt(b)

func _attack(b: Beast) -> void:
	var big := 1.0 if b.kind == "dragon" else 0.42
	var close := nearest(b.hex, 22).slice(0, 4)
	var t: Town = weigh(range(close.size()).map(func(i): return [close[i], (5 - i) * (1.0 + close[i].wealth / 90.0)]))
	if t == null:
		return
	var n := maxi(3, rnd(t.pop * (0.02 + r() * 0.09) * big / (1.0 + t.walls * 0.4)))
	t.pop -= n
	t.wealth *= 1.0 - 0.35 * big
	var hoard := treasures(t)
	var a: Thing = hoard[0] if not hoard.is_empty() and chance(0.6 if b.kind == "dragon" else 0.25) else null
	var txt := ""
	var noun := ""
	match b.kind:
		"dragon":
			txt = "{b%d} came down on %s. %d people died%s." % [b.id, tn(t), n, ", and it flew home with {a%d}" % a.id if a != null else ""]
			noun = "{b%d}'s attack" % b.id
		"goblins":
			txt = "Goblins raided %s at night. %d people died%s." % [tn(t), n, ", and {a%d} was gone in the morning" % a.id if a != null else ""]
			noun = "the goblin raid"
		_:
			txt = "%d people went missing round %s%s." % [n, tn(t), ", and so did {a%d}" % a.id if a != null else ""]
			noun = "the missing people"
	var e := ev("beast", 5 if b.kind == "dragon" else 2, txt, "%s at %s" % [noun, tn(t)], t.hex, [b.e])
	b.last = e
	b.last_t = t.id
	if a != null:
		a.at = "beast"
		a.at_id = b.id
		b.hoard.append(a)
	t.anger.append(e)
	t.unrest += 5.0 * big
	for i in t.folk.duplicate():
		if not chance(0.05 * big + 0.01):
			continue
		var p: Person = people[i]
		var e2 := ev("death", 5, "%s%s was one of the dead." % [title(p), nm(p)], "the death of " + nm(p), t.hex, [e]) if realm_of(p) != null else e
		var kids := kids_of(p)
		die(p, e2)
		for k in kids:
			k.hunt = b.id
	if t.pop < 90 and t.born < year - 10 and b.kind == "dragon":
		_ruin(t, ev("empty", 7, "Nobody stayed in %s after that." % tn(t), "the emptying of " + tn(t), t.hex, [e]), "dragon")

func _hunt(b: Beast) -> void:
	var t: Town = towns_all[b.last_t]
	if t.dead >= 0:
		return
	var all := []
	for o in nearest(b.hex, 34):
		all.append_array(folk_of(o).filter(func(p): return adult(p) and age(p) < 55 and realm_of(p) == null))
	var hero = first(all, func(p): return p.hunt == b.id)
	if hero == null and _guild_born >= 0 and _guild_dead < 0:
		hero = first(_guild_folk.map(func(i): return people[i]), func(p): return adult(p) and age(p) < 55)
	if hero == null:
		hero = top(all, func(p): return p.cou)
	if hero == null:
		return
	var n := ri(3, 14)
	var a = first(things, func(o): return o.at == "p" and o.at_id == hero.id)
	var mine: float = r() * (hero.cou + hero.wit + (45 if a != null else 0) + n * 3 + b.hurt_n * 18)
	var its := r() * (330 if b.kind == "dragon" else 170)
	var win: bool = b.hurt_n > 0 and mine > its   # the first to go up never wins
	var who := nm(hero)
	if hero.hunt == b.id:
		who += ", whose %s it had killed," % ("father" if not hero.par.is_empty() and people[hero.par[0]].d >= 0 else "mother")
	elif hero.id in _guild_folk:
		who += " of the guild"
	else:
		who += ", %s," % what(hero)
	if not win:
		b.hurt = year
		b.hurt_n += 1
		var e := ev("failed", 4 if b.kind == "dragon" else 2, "%s went up to %s with %d others to kill {b%d}. %s." % [who, b.lair, n, b.id, "None of them came back" if chance(0.6)
			else "One of them came back, and would not talk about it"], "the last climb of " + nm(hero), b.hex, [b.last])
		if a != null:
			a.at = "beast"
			a.at_id = b.id
			b.hoard.append(a)
		b.last = e
		var kids := kids_of(hero)
		die(hero, e)
		for k in kids:
			k.hunt = b.id
		return
	b.dead = year
	var e := ev("slain", 8 if b.kind == "dragon" else 4, "%s went up to %s with %d others and killed %s{b%d}. %d of them came home." % [who, b.lair, n, "the dragon " if b.kind == "dragon" else "", b.id, ri(1, maxi(2, n - 1))],
		"the killing of {b%d}" % b.id, b.hex, [b.last])
	if b.kind == "dragon":
		hero.nick = "Dragonkiller"
	elif hero.nick == "":
		hero.nick = "the Goblin-breaker" if b.kind == "goblins" else "Cryptkeeper"
	for o in b.hoard:
		if chance(0.55):
			o.at = "p"
			o.at_id = hero.id
			ev("foundit", 3, "%s came back carrying {a%d}, which nobody had seen for years." % [nm(hero), o.id], "the return of {a%d}" % o.id, b.hex, [e])
		else:
			o.at = "hoard"
	if b.kind != "dragon":
		return
	if chance(0.55):
		_lake_goes_bad(b.hex, e, "The dragon {b%d} had fallen into it, and nobody could get it out" % b.id)
	var x: Realm = realms[t.realm] if t.realm >= 0 else null
	if x == null or people[x.ruler].d >= 0 or x.towns.size() < 2 or hero.amb <= 55 or not chance(0.6):
		return
	var ru: Person = people[x.ruler]
	var other: int = first(x.towns, func(i): return i != x.seat)
	var o: Town = towns_all[other]
	move(hero, o)
	hero.job = "captain"
	var e2 := ev("reward", 4, "%s%s gave %s the keeping of %s as thanks." % [title(ru), nm(ru), nm(hero), tn(o)], "the gift of %s to %s" % [tn(o), nm(hero)], o.hex, [e])
	if hero.amb > 72 and chance(0.6):
		var y := realm(o, hero)
		feel(x, y, -55.0, ev("split", 7, "%s found that people followed %s more gladly than %s, and stopped sending taxes. %s began." % [nm(hero), him(hero), nm(ru), rn(y)],
			"the breaking away of " + tn(o), o.hex, [e2]))

## A strange place comes to be: always because of something people did.
func _strange_place(kind: String, piece: Dictionary, spots: Array, txt: String, noun: String, why: int) -> Strange:
	piece.used = true
	var s := Strange.new()
	s.id = strange.size()
	s.kind = kind
	s.hexes = spots
	s.name = piece.name
	s.y = year
	strange.append(s)
	var link := "{s%d}" % s.id
	s.e = ev("strange", 8, txt.replace("{s}", link), noun.replace("{s}", link), spots[spots.size() / 2], [why])
	return s

## The nearest piece nobody has changed yet, or {}. The map's own strange places may lie any way off.
func _closest_piece(kind: String, i: int, reach: int) -> Dictionary:
	var how_far := func(p): return p.hexes.map(func(h): return dist(h, i)).min()
	var p = top(_pieces[kind].filter(func(p): return not p.used), func(p): return -how_far.call(p))
	return p if p != null and (how_far.call(p) <= reach or (not changes_map and kind != "hills")) else {}

func _lake_goes_bad(i: int, e: int, because := "") -> bool:
	var p := _closest_piece("lake", i, 20)
	if p.is_empty():
		return false
	var close := nearest(p.hexes[0], 12)
	var cause := ". %s%s" % [because.substr(0, 1).to_upper(), because.substr(1)] if because != "" else ""
	var s := _strange_place("lake", p, p.hexes, ("The water of {s} turned purple" if changes_map
		else "The water of a lake%s turned purple. People call it {s}" % _near_words(close)) + cause
		+ ". White salt grew along the shore, and nobody could say what kind.", "the turning of {s}", e)
	if close.is_empty():
		return true
	var t: Town = close[0]
	if chance(0.55):
		t.salt = s.id
		t.wealth += 40.0
		ev("salt", 4, "%s began to sell the salt from {s%d}. It kept meat for a year, and it turned the cooks' hands blue." % [tn(t), s.id], "the salt trade of " + tn(t), t.hex, [s.e])
	else:
		t.pop = rnd(t.pop * 0.72)
		ev("sour", 3, "The fields of %s went white where the lake reached them, and a quarter of the town left." % tn(t), "the white fields of " + tn(t), t.hex, [s.e])
	return true

func _wood_turns(i: int, e: int) -> bool:
	var p := _closest_piece("forest", i, 16)
	if p.is_empty():
		return false
	var spots: Array = p.hexes
	if spots.size() > 34:
		spots = by(spots, func(h): return dist(h, i)).slice(0, 34)
	var close := nearest(spots[0], 12)
	var s := _strange_place("wood", p, spots, "Mushrooms as tall as towers came up all over {s}. In one summer they had turned to stone, and the trees with them." if changes_map
		else "Mushrooms as tall as towers came up in a wood%s. In one summer they had turned to stone. People call the place {s}." % _near_words(close), "the turning of {s}", e)
	if not close.is_empty() and chance(0.6):
		close[0].wealth += 18.0
		ev("built", 2, "The masons of %s found that the stone mushrooms could be cut like cheese. Half the town has a roof made of one." % tn(close[0]),
			"the mushroom roofs of " + tn(close[0]), close[0].hex, [s.e])
	return true

func _hill_rises(i: int, e: int) -> bool:
	if not changes_map and _hill_stays_up(i, e):
		return true
	var p := _closest_piece("hills", i, 20)
	if p.is_empty():
		return false
	_strange_place("isle", p, by(p.hexes, func(h): return dist(h, i)).slice(0, 7), "A piece of {s} came loose and went up into the air, sheep and all. "
		+ ("It is still there. Under it hang blue crystals as big as houses." if changes_map
		else "The wind took it. Some days it still goes by, with blue crystals as big as houses hanging under it."), "the hill that rose from {s}", e)
	return true

## The first hill that finds room hangs over the map today: seven free hexes of one hill country, hiding nothing.
func _hill_stays_up(i: int, e: int) -> bool:
	if strange.any(func(s): return s.stays):
		return false
	if _hills == null:
		_hills = _rooms_for_a_hill() if chance(HILL_CHANCE) else []   # not over every world
	var room = top(_hills.filter(func(r): return not r[1].used and dist(r[0][0], i) <= HILL_REACH), func(r): return -dist(r[0][0], i))
	if room == null:
		return false
	var s := _strange_place("isle", room[1], room[0], "A piece of {s} came loose and went up into the air, sheep and all. It is still there. Under it hang blue crystals as big as houses.",
		"the hill that rose from {s}", e)
	events[s.e].hex = room[0][0]
	s.stays = true
	return true

func _rooms_for_a_hill() -> Array:
	var out := []
	for piece in _pieces.hills:
		for i in piece.hexes:
			var seven: Array = [i] + hexes[i].nb
			if seven.size() == 7 and seven.all(func(j): return not _busy.has(j) and not hexes[j].lake and hexes[j].river == "" and hexes[j].biome in ["hills", "grass", "forest"]) \
					and not _hides_something(i):
				out.append([seven, piece])
	return out

## Would a hill in the air over hex `i` stand before a town or a monument, for the table's camera or the hall's? The
## shift is how far each camera sees a thing move for every step up; a hill reaches HILL_WIDE to every side.
func _hides_something(i: int) -> bool:
	const HILL_WIDE := 4.7
	var at := func(j): return Vector2(hexes[j].x * 2.0 + (1.0 if hexes[j].y % 2 != 0 else 0.0), hexes[j].y * 2.0)
	var here: Vector2 = at.call(i)
	for j in _busy:
		var there: Vector2 = at.call(j)
		if here.distance_to(there) > 14.0:
			continue
		for shift in [Vector2(0.4, -0.95), Vector2(-0.4, -0.46)]:
			if Geometry2D.get_closest_point_to_segment(there, here, here + shift * HILL_HIGH).distance_to(there) < HILL_WIDE:
				return true
	return false

func _near_words(close: Array) -> String:
	return " near " + tn(close[0]) if not close.is_empty() else ""

## The map's strange places have all come to be by today: those that nothing has explained yet, one at a time.
func _explain_places() -> void:
	if year < YEARS * PLACES_FROM:
		return
	for kind in ["forest", "lake"]:
		var left: Array = _pieces[kind].filter(func(p): return not p.used)
		if left.is_empty() or not (chance(0.02) or year > YEARS - 12):
			continue
		if kind == "forest":
			_wood_turns(left[0].hexes[0], -1)
		else:
			_lake_goes_bad(left[0].hexes[0], -1)

## Digging up a pillar for its stone, or to see how it works.
func _dig() -> void:
	if year < 40 or not chance(0.024):
		return
	var may := pillars.filter(func(p): return p.lit and p.id >= _kept)
	if not changes_map:
		var on_map := _openable()
		if not on_map.is_empty() and chance(0.5):
			may = on_map
	var p = pick(may)
	if p == null:
		return
	var close := nearest(p.hex, 14)
	if close.is_empty():
		return
	var t: Town = close[0]
	var x: Realm = realms[t.realm]
	var ru: Person = people[x.ruler]
	if ru.d >= 0:
		return
	var view := says(t.civ, "stones")
	if view == "holy" and says(x.civ, "stones") == "holy" and chance(0.9):
		return
	var sc: Person = null
	if view == "open":
		sc = first(folk_of(t), func(q): return q.job == "scholar" and adult(q))
		if sc == null:
			sc = person(t, ri(25, 50), "scholar")
	p.lit = false
	var why := [civs[t.civ].why["stones"]] + t.ev.filter(func(i): return events[i].kind in ["walls", "tax", "battle"] and events[i].y > year - 12).slice(-1)
	p.why = ev("pillar", 5, "%s, %s of %s, opened {i%d} to see why it glowed. It stopped glowing%s." % [nm(sc), what(sc), tn(t), p.id,
			", and people took the stones home" if not changes_map and p.id >= _kept else ""] if sc != null
		else "%s%s had {i%d} pulled down for its stone%s. Its light went out." % [title(ru), nm(ru), p.id,
			" to finish a wall" if x.towns.any(func(i): return towns_all[i].walls > 0) else ""], "the end of {i%d}" % p.id, p.hex, why, tn(t))
	p.by = "%s of %s" % [nm(sc), tn(t)] if sc != null else ""
	_stone_gone(t, x, p.why)
	for f in shuffled([_wood_turns, _hill_rises, _lake_goes_bad]):
		if f.call(p.hex, p.why):
			break

## The map's pillars that somebody could open: they go dark but stay where they are. At most half of them.
func _openable() -> Array:
	var on_map := pillars.slice(0, _kept)
	if on_map.filter(func(p): return not p.lit).size() * 2 + 2 > _kept:
		return []
	return on_map.filter(func(p):
		var close := nearest(p.hex, 14)
		return p.lit and not close.is_empty() and says(close[0].civ, "stones") == "open")

func _dark_year() -> void:
	var out := pillars.filter(func(p): return not p.lit)
	if not _dark and out.size() >= 2 and year - _dark_last > 45 and chance(0.03 * out.size()):
		_dark = true
		_dark_n += 1
		_dark_since = year
		var nth: String = NTH[_dark_n] if _dark_n < NTH.size() else "last"
		_dark_why = ev("dark", 9, "The dark came out of the north for the %s time. Fires would not stay lit, and things came over the Chasm. Nobody could say why it came now." % nth,
			"the %s dark" % nth, -1, out.map(func(p): return p.why).slice(-3))
	if not _dark:
		return
	var line := by(towns(), func(t): return hexes[t.hex].y)
	if chance(0.34) and line.size() > 5:
		var t: Town = line[ri(0, 1)]
		t.pop = rnd(t.pop * 0.5)
		var e := ev("silent", 8, "%s went silent. The people who went to look never came back." % tn(t), "the silence of " + tn(t), t.hex, [_dark_why])
		for i in t.folk.duplicate():
			if chance(0.45) and realm_of(people[i]) == null:
				die(people[i], e)
		_ruin(t, e, "dark")
		if not _refuge.is_empty() and chance(0.7):
			var m: Dictionary = _refuge.pop_back()
			var close := nearest(m.hex, 20)
			if not close.is_empty():
				ev("camp", 3, "Families from %s put up tents near %s, at %s. Some of them never took the tents down." % [tn(t), tn(close[0]), m.name], "the camp at " + m.name, m.hex, [e])
	if year - _dark_since <= 3 or not chance(0.16):
		return
	# it ends when a light is lit again
	var p: Pillar = pick(out)
	var all := []
	for t in towns():
		all.append_array(folk_of(t).filter(func(q): return adult(q) and age(q) < 60))
	var five := shuffled(by(all, func(q): return -(q.cou + q.wit)).slice(0, 14)).slice(0, 5)
	if five.size() < 5:
		return
	if not changes_map:   # one that stands on the map, the farthest north first; one that is dark before the others
		var on_map := by(pillars.slice(0, _kept), func(q): return hexes[q.hex].y)
		var dark := on_map.filter(func(q): return not q.lit)
		if dark.is_empty():
			p.lit = true
			p = on_map[(_dark_n - 1) % _kept]
		else:
			p = dark[0]
	p.lit = true
	var lost := five.slice(1).filter(func(_q): return chance(0.45))
	var gone := "All five came home."
	if not lost.is_empty():
		var names := lost.map(func(q): return nm(q))
		gone = (names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]) + " did not come home."
	var e := ev("dawn", 9, "%s and %s walked north to {i%d} and got it to burn again. That winter the dark went back over the Chasm. %s" % [
		", ".join(five.slice(0, 4).map(func(q): return nm(q))), nm(five[4]), p.id, gone], "the walk of the five", p.hex, [_dark_why])
	_dark = false
	_dark_last = year
	five[0].nick = "Lampbearer"
	var xs := []
	for q in five:
		var x: Realm = realms[towns_all[q.home].realm]
		if not x in xs:
			xs.append(x)
	for i in xs.size():
		for j in range(i + 1, xs.size()):
			feel(xs[i], xs[j], 38.0, e)
	for q in lost:
		die(q, e)
	if chance(0.7):
		ev("feast", 2, "Since then people put a lamp in the window on the longest night, and leave five cups on the table.", "the Night of Five Cups", -1, [e])

## The guild whose house still stands on the map, burned out.
func _guild_year() -> void:
	if _guild_mark.is_empty() or _guild_dead >= 0:
		return
	var at: int = _guild_mark.hex
	if _guild_born < 0:
		var late := not changes_map and year >= YEARS * GUILD_BY
		if year <= YEARS * 0.38 or not (chance(0.05) or late):
			return
		var close := nearest(at, 99 if late else 25)
		if close.is_empty():
			return
		var t: Town = close[0]
		var f = top(folk_of(t).filter(func(p): return adult(p) and realm_of(p) == null), func(p): return p.cou)
		if f == null:
			f = person(t, 30)
		_guild_born = year
		_guild_folk = [f.id, person(t, ri(20, 30), "guild").id]
		pick(LANDS)
		_guild_folk.append(person(t, ri(20, 30), "guild").id)
		_guild_e = ev("guild", 5, "%s opened a tavern round an old pillar near %s, and hung a board by the door for people who needed help with something dangerous. It was the first adventurers' guild."
			% [nm(f), tn(t)], "the first guild", at, t.ev.filter(func(i): return events[i].kind in ["beast", "dark"]).slice(-1))
		return
	_guild_folk = _guild_folk.filter(func(i): return people[i].d < 0)
	if _guild_folk.size() < 4 and chance(0.25):
		var close := nearest(at, 40)
		if not close.is_empty():
			_guild_folk.append(person(close[0], ri(18, 28), "guild").id)
	if year > _guild_born + 25 and year > YEARS * 0.68 and (chance(0.05) or (not changes_map and year >= YEARS * GUILD_BURNED_BY)):
		_guild_dead = year
		var inside := ""
		if changes_map and not _guild_folk.is_empty():
			var names := _guild_folk.slice(0, 3).map(func(i): return nm(people[i]))
			inside = (names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1]) + " were inside. "
		# what became of the people is a mystery on purpose (Raphael 2026-12-27)
		var e := ev("guild", 8, "The guild's tavern burned down in one night. %sNobody agrees on how the fire started%s. The house was never built up again." % [inside,
			"" if changes_map else ", or on what became of the people"], "the burning of the guild", at, [_guild_e])
		for i in _guild_folk:
			die(people[i], e)

func _small_things() -> void:
	if not _towers.is_empty() and chance(0.05):
		var m: Dictionary = _towers[0]
		var war = first(_open_wars, func(q): return q.end < 0)
		var close := nearest(m.hex, 14)
		if not close.is_empty() and (war != null or _dark):
			_towers.pop_front()
			var ru: Person = people[realms[close[0].realm].ruler]
			if ru.d < 0:
				ev("built", 2, "%s built %s, to see %s coming." % [nm(ru), m.name, "the dark" if _dark else "an army"], "the building of " + m.name, m.hex,
					[_dark_why if _dark else war.e])
	if not _camps.is_empty() and chance(0.06):
		var q = first(_wars, func(q): return q.end >= 0 and year - q.end < 5 and q.dead > 60)
		if q == null:
			return
		var m: Dictionary = _camps.pop_front()
		var close := nearest(m.hex, 24)
		if close.is_empty():
			return
		var t: Town = close[0]
		var l := person(t, ri(22, 36), "outlaw")
		var e := ev("outlaws", 4, "The war was over and nobody had paid them. %s and a hundred soldiers became robbers, and live at %s." % [nm(l), m.name], "the robbers of " + m.name,
			m.hex, [q.last], tn(t))
		if not t.trade.is_empty() and chance(0.6):
			var o: Town = towns_all[t.trade.keys()[0]]
			t.trade.erase(o.id)
			o.trade.erase(t.id)
			ev("road", 2, "The road from %s to %s was given up because of them." % [tn(t), tn(o)], "the closing of the road to " + tn(o), o.hex, [e])


# ── Today ─────────────────────────────────────────────────────────────────────

## An empty town of the map is lived in again (changes_map off: the map shows it standing).
func _resettle(o: Town) -> void:
	var from = top(towns().filter(func(t): return t.pop > 160), func(t): return -t.to[o.id])
	if from != null:
		_settle(o, from, realms[from.realm], false)

## The map's own towns that nobody has built yet are the young ones.
func _today() -> void:
	for t: Town in towns_all.filter(func(t): return t.real and t.born < 0):
		var close := nearest(t.hex)
		if close.is_empty():
			continue
		var o: Town = close[0]
		var l := person(o, ri(24, 40))
		t.civ = o.civ
		t.mix = _drift(o.mix)
		t.born = year
		t.pop = ri(40, 90)
		t.realm = o.realm
		realms[o.realm].towns.append(t.id)
		_towns_c = null
		move(l, t)
		ev("founded", 2, "%s and a few families from %s have just started building %s." % [nm(l), tn(o), tn(t)], "the founding of " + tn(t), t.hex)
	if not changes_map:
		if not towns_all.any(func(t): return t.lost):   # a world where towns died shows one of them, if it can
			var t = top(towns_all.filter(func(t): return t.dead >= 0 and _may_stay_empty(t)), func(t): return t.dead)
			if t != null:
				t.lost = true
		for t in towns_all.filter(func(t): return t.dead >= 0 and not t.lost):
			_resettle(t)


## What these years left on the map (changes_map off): [{"at": its hex's coord, "past": {...}}, ...], numbers and words only.
## map_marks.gd writes each "past" into its hex's record. "kind" is
##   "town"    a town of today: the year it was "built", and "burned" or "empty": [from, until], the last time either happened
##   "ruin"    a town nobody went back to: its "name", "built", the year "y" it ended, "how"
##   "dark"    a pillar somebody ("by") opened in the year "y"
##   "turned"  a purple lake or a wood of stone mushrooms, since "y"
##   "fire"    the first guild's tavern burned in "y"
##   "isle"    one of the seven hexes that went up into the air in "y", off the hills "name"; "mid": their middle's coord
func marks() -> Array:
	var out := []
	var add := func(i: int, past: Dictionary): out.append({"at": Vector2i(hexes[i].x, hexes[i].y), "past": past})
	for t: Town in towns_all:
		var own := events.filter(func(e): return e.hex == t.hex and e.kind in ["founded", "burned"])
		var built = first(own, func(e): return e.kind == "founded")
		var past := {"kind": "town", "built": built.y if built != null else t.born}
		if t.lost:
			past.merge({"kind": "ruin", "name": t.name, "y": t.last_dead, "how": t.how}, true)
		else:
			var fires := own.filter(func(e): return e.kind == "burned")
			if not fires.is_empty():
				past["burned"] = fires[-1].y
			if t.last_dead >= 0 and (fires.is_empty() or fires[-1].y < t.last_dead):
				var back = first(own, func(e): return e.kind == "founded" and e.id > t.ruin_ev)
				past["empty"] = [t.last_dead, back.y if back != null else YEARS]
		add.call(t.hex, past)
	for p in pillars.slice(0, _kept):
		if not p.lit:
			add.call(p.hex, {"kind": "dark", "y": events[p.why].y, "by": words(p.by)})
	for s in strange:
		if s.stays:
			for i in s.hexes:
				add.call(i, {"kind": "isle", "y": s.y, "name": s.name, "mid": [hexes[s.hexes[0]].x, hexes[s.hexes[0]].y]})
		elif s.kind != "isle" and _busy.has(s.hexes[0]):
			add.call(s.hexes[0], {"kind": "turned", "y": s.y})
	if _guild_dead >= 0:
		add.call(_guild_mark.hex, {"kind": "fire", "y": _guild_dead})
	return out

## The events those marks come from (event id -> true): the story tells them before others of their weight.
func seen_on_map() -> Dictionary:
	var out := {}
	for t in towns_all.filter(func(t): return t.lost):
		out[t.ruin_ev] = true
	for p in pillars.slice(0, _kept).filter(func(p): return not p.lit):
		out[p.why] = true
	for s in strange.filter(func(s): return s.stays):
		out[s.e] = true
	return out
