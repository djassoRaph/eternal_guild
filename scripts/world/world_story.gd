# world_story.gd — the big events of a world's history, for New Game's story scroll and the years told while the map's
# tiles spin (2026-12-29). Raphael: "but only the big elements/events", "Ten seconds is right".
# tell(history) picks SHOWN events out of a world_history.gd: rare things, things with many effects and links of a long
# chain of causes count most; at most two of a kind, 40 years apart. TOLD of them, all of different kinds, stop the count.
# The result is plain data (numbers, strings, arrays): it goes into the save as it is (WorldManager.world_story).
extends RefCounted

const WH := preload("res://scripts/world/world_history.gd")
const SHOWN := 12
const TOLD := 4
const BIG := 6                # the least an event must weigh to be shown
const OF_A_KIND := 2
const KIND_YEARS := 40        # between two of a kind
const TOLD_YEARS := 25        # between two told ones
const LONG := 145             # letters; whole sentences only
const LONG_STRANGE := 210     # what nobody can explain gets more room, and so do five names
const EMPTIED := ["burned", "empty", "silent"]
## How long a town that stands today was empty; the second list when its people came back only this year. DRAFT words.
const EMPTY_UNTIL := ["It stood empty until %d.", "Nobody lived there again until %d.", "It was %d before anybody lived there again.", "The first new roof went up in %d."]
## A town nobody went back to: its ruins are on the map.
const EMPTY_STILL := ["Nobody has lived there since.", "It is still empty today.", "The ruins are still there."]
const DARK_STILL := ["It stopped glowing, and has been dark ever since.", "It went out like a candle, and is still out today."]
const SEEN := 1.5             # what an event weighs more when the map still shows what it did
const EMPTY_NOW := ["It stood empty until this year.", "People are only now moving back in.", "It is being built again this year."]
## Lines that lean on the event before them, which the story may have left out. DRAFT.
const ALONE := [["^A week later a flat piece", "One morning a flat piece"], ["^Nobody stayed in (.+?) after that\\.", "The last people left $1."]]
## The second time a story says one of these, it says it another way: event kind -> [what it says, the other way]. DRAFT.
const AGAIN := {
	"dawn": [["^(.+) walked north to (.+?) and got it to burn again\\. That winter the dark went back over the Chasm\\.",
		"The dark had come again. $1 walked north to $2 and lit it, and by spring the dark was gone."]],
	"burned": [["Of (\\d+) people, fewer than half got out\\.", "More than half of its $1 people died there."]],
	"silent": [["^(.+?) went silent\\. The people who went to look never came back\\.", "No smoke came from $1 that winter. This time, nobody went to look."]],
	"empty": [["^The sickness emptied (.+?)\\. The doors were left open\\.", "The sickness came to $1. By spring there was nobody left to ring the bell."]],
	"rising": [["^(.+?) threw out the rulers of (.+?)\\. ", "The people of $1 had had enough of $2, and threw its rulers out. "]],
	"return": [["The people opened the gate at night, and (.+?) lost the town\\.", "Nobody fought. By morning $1 had lost the town."]],
	"split": [["(He|She) took (.+?) and began (.+?)\\.", "$2 broke away too, and became $3."]],
	"murder": [["^(.+?) found (.+?) in (.+?) and killed (him|her)\\.", "$2 was stabbed in $3 one night. $1 did not run."]],
	"fallen": [["^(.+?) was no more\\. It had lasted (\\d+) years\\.", "The end came for $1 too, after $2 years."]],
	"strange": [["^A piece of (.+?) came loose and went up into the air, sheep and all\\.", "Then a piece of $1 went up too, and took its sheep along."],
		["^The water of a lake(.*?) turned purple\\.", "The water of another lake$1 turned purple."],
		["White salt grew along the shore, and nobody could say what kind\\.", "The same white salt grew along the shore."],
		["^Mushrooms as tall as towers came up in a wood(.*?)\\. In one summer they had turned to stone\\.",
			"It happened again in a wood$1: mushrooms as tall as towers, and all of them stone by the autumn."]],
	"fly": [["took the crystal out of the empty ship, and found out what it did by floating off a roof with it",
			"found the drawings somebody had made of the empty ship, and built one like it"],
		["and found out what it did by floating off a roof with it", "and built a ship round it"],
		["paid a fortune for one blue crystal from the market", "sold a house to buy one blue crystal"]],
}
const WONDER := ["strange", "hint", "fly", "dawn", "pillar", "slain", "silent"]


## {"years": 300, "events": [{"y": 41, "text": "...", "at": [x, y], "told": true, "kind": "war"}, ...]}, oldest first;
## {} when nothing happened.
static func tell(h: RefCounted) -> Dictionary:
	var all: Array = h.events
	if all.is_empty():
		return {}
	var of_kind := {}
	for e in all:
		of_kind[e.kind] = of_kind.get(e.kind, 0) + 1
	var chain := {}
	for c in chains(all, 2):
		for i in c:
			chain[i] = true
	var seen: Dictionary = h.seen_on_map()
	var score := func(e): return _worth(e, of_kind) + minf(6, e.kids.size()) * 0.12 + (0.5 if chain.has(e.id) else 0.0) + (SEEN if seen.has(e.id) else 0.0)
	var got := []
	for e in WH.by(all, func(e): return -score.call(e)):
		if got.size() >= SHOWN:
			break
		if e.hex >= 0 and (e.big >= BIG or seen.has(e.id)) and got.filter(func(g): return g.kind == e.kind).size() < OF_A_KIND \
				and not got.any(func(g): return absi(g.y - e.y) < KIND_YEARS if g.kind == e.kind else g.hex == e.hex and absi(g.y - e.y) < 6):
			got.append(e)
	var start = WH.first(all, func(e): return e.y <= 12 and e.hex >= 0 and e.kind == "founded")
	if start != null:
		got.push_front(start)
	var told := []
	for e in WH.by(got, func(e): return -score.call(e) - (1000.0 if e.kind in WONDER else 0.0)):
		var wonders := told.filter(func(t): return t.kind in WONDER).size() + (1 if e.kind in WONDER else 0)
		if told.size() < TOLD and wonders < TOLD and not told.any(func(t): return t.kind == e.kind or absi(t.y - e.y) < TOLD_YEARS):
			told.append(e)
	got = WH.by(got, func(e): return e.y * 100000 + e.id)
	var out := []
	var said := {}
	var empty := 0
	var still := 0
	var dark := 0
	for e in got:
		var x: WH.Hex = h.hexes[e.hex]
		var text := short(_another_way(h.words(e.txt), e.kind, said), LONG_STRANGE if e.kind in ["hint", "strange", "dawn"] else LONG)
		if e.kind == "pillar" and seen.has(e.id) and e.y < WH.YEARS:   # nobody has lit it again
			text = text.trim_suffix("It stopped glowing.") + DARK_STILL[dark % DARK_STILL.size()]
			dark += 1
		if e.kind in EMPTIED + ["left"] and seen.has(e.id):   # the map shows its ruins
			text += " " + EMPTY_STILL[still % EMPTY_STILL.size()]
			still += 1
		elif e.kind in EMPTIED:   # the map shows the town standing
			var back = WH.first(all, func(b): return b.id > e.id and b.kind == "founded" and b.hex == e.hex)
			if back != null:
				var now: bool = back.y >= WH.YEARS
				text += " " + (EMPTY_NOW[empty % EMPTY_NOW.size()] if now else EMPTY_UNTIL[empty % EMPTY_UNTIL.size()] % back.y)
				empty += 1
		out.append({"y": e.y, "text": text, "at": [x.x, x.y], "told": e in told, "kind": e.kind})
	return {"years": WH.YEARS, "events": out}


## ALONE's lines stand by themselves; a story that has already said one of AGAIN's says it the other way (`said` remembers).
static func _another_way(text: String, kind: String, said: Dictionary) -> String:
	for way in ALONE:
		text = RegEx.create_from_string(way[0]).sub(text, way[1])
	for way in AGAIN.get(kind, []):
		var line := RegEx.create_from_string(way[0])
		if line.search(text) != null:
			if said.has(way[0]):
				text = line.sub(text, way[1])
			said[way[0]] = true
	return text


## The first sentences that fit; "in The Stag's Wood" becomes "in the Stag's Wood".
static func short(s: String, most: int) -> String:
	s = RegEx.create_from_string("([a-z,]) The (?=[A-Z])").sub(s, "$1 the ", true)
	var out := ""
	for m in RegEx.create_from_string("[^.!?]+[.!?]+").search_all(s):
		var one := m.get_string().strip_edges()
		if out != "" and out.length() + 1 + one.length() > most:
			break
		out += one if out == "" else " " + one
	return out


## A rare thing is worth more than the hundredth battle.
static func _worth(e: WH.Event, of_kind: Dictionary) -> float:
	return (0.4 + e.big / 5.0) * minf(1.7, 4.5 / sqrt(of_kind[e.kind] + 4))


## The longest true chains of cause and effect, each cut to its best dozen events in a row (event ids).
static func chains(all: Array, n: int) -> Array:
	var of_kind := {}
	for e in all:
		of_kind[e.kind] = of_kind.get(e.kind, 0) + 1
	var worth := []
	var best := []
	var from := []
	for e in all:
		worth.append(_worth(e, of_kind))
		best.append(worth[-1])
		from.append(-1)
		for c in e.why:
			if best[c] + worth[-1] > best[-1]:
				best[-1] = best[c] + worth[-1]
				from[-1] = c
	var used := {}
	var out := []
	for e in WH.by(all, func(e): return -best[e.id]):
		if out.size() >= n:
			break
		var line := []
		var c: int = e.id
		while c != -1:
			line.push_front(c)
			c = from[c]
		var top := []
		var top_v := -INF
		for i in line.size() - 3:
			var part := line.slice(i, i + 12)
			var kinds := {}
			var v := 0.0
			for k in part:
				kinds[all[k].kind] = true
				v += 0.0 if used.has(k) else worth[k]
			v *= 0.5 + kinds.size() / 10.0
			if v > top_v:
				top_v = v
				top = part
		var kinds := {}
		for k in top:
			kinds[all[k].kind] = true
		if kinds.size() < 4 or top.filter(func(k): return used.has(k)).size() > top.size() * 0.2:
			continue
		for k in top:
			used[k] = true
		out.append(top)
	return out
