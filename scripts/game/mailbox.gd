extends Node
## The guild's mail (2026-11-30, Raphael's HUD: "Mail stays until opened. Or right click to dismiss it discreetly. And
## fade too after a day"). Letters that need the player land here: tax, staff and reputation events from
## NotificationManager while the hall shows its mail, and the contract postings and rumour contracts. The hall's mail
## stack (scripts/ui/mail_stack.gd) draws them on the right edge.
## A letter goes when it is read, set aside (right-click) or a game day after it came (LIFETIME_MINUTES of the day
## clock, the night counted as the clock counts it); letter_removed says which, and the hall files it in the Ledger.
## 2026-12-17 (the UX tour: after a sleep the stack held two "New contracts" and two Tax letters): a letter with a topic
## replaces the older letter on it (filed as replaced), so the stack holds the latest word on each thing.
## A persistent child of GameManager (like the DayClock), saved through GameManager's save seam (_mail_save_data).
## The letters' wording is built by scripts/game/mail_letters.gd.

signal letter_posted(letter: Dictionary)
signal letter_removed(letter: Dictionary, how: String)

const LIFETIME_MINUTES := 1440.0   # a game day
const MAX_LETTERS := 8             # a ninth pushes the oldest out (filed as faded)
const HOW_READ := "read"
const HOW_ASIDE := "set aside"
const HOW_FADED := "faded unread"
const HOW_REPLACED := "replaced"   # newer word on its topic came
# An older save's letters carry no topic: their caption names it (the staff's from the line's name).
const TOPIC_BY_CAP := {"Tax": "tax", "New contracts": "board", "Reputation": "guild_tier", "Tavern": "tavern_tier"}

var letters: Array = []            # oldest first; each a Dictionary from mail_letters.gd, plus "id", "born" and "day"
var next_id := 1
var mailed_contracts: Array = []   # a save's names of contracts already told, from before contracts were marked themselves
                                   # (2026-11-30); read until the next posting, then empty


func _ready() -> void:
	var bus = get_node_or_null("/root/GameBus")
	if bus and bus.has_signal("day_clock_changed"):
		bus.day_clock_changed.connect(func(_m): expire())
	var gm = get_node_or_null("/root/GameManager")
	if gm and gm.has_signal("day_changed"):
		gm.day_changed.connect(func(_d): expire())


## Game time as one number: the day times a day's minutes, plus the clock's minutes (they pass midnight up to 2:00, so
## the count never goes back when the next day starts at 6:00).
static func now_minutes() -> float:
	var gm = Engine.get_main_loop().root.get_node_or_null("GameManager") if Engine.get_main_loop() else null
	if gm == null:
		return 0.0
	return float(gm.current_day) * 1440.0 + float(gm.day_clock_minutes)


## Post a letter (a Dictionary from mail_letters.gd). Returns it with its id, birth time and day. The older letters on
## its topic go first (HOW_REPLACED), so the stack never shows yesterday's word beside today's.
func post(letter: Dictionary) -> Dictionary:
	var topic := topic_of(letter)
	if topic != "":
		for old in letters.duplicate():
			if topic_of(old) == topic:
				remove(int(old.get("id", 0)), HOW_REPLACED)
	var l := letter.duplicate(true)
	l["id"] = next_id
	next_id += 1
	l["born"] = now_minutes()
	var gm = get_node_or_null("/root/GameManager")
	l["day"] = int(gm.current_day) if gm else 0
	letters.append(l)
	letter_posted.emit(l)
	while letters.size() > MAX_LETTERS:
		remove(int(letters[0].get("id", 0)), HOW_FADED)
	return l


## A letter goes (read, set aside or faded). False when there is no such letter.
func remove(id: int, how: String) -> bool:
	for i in letters.size():
		if int(letters[i].get("id", 0)) == id:
			var l: Dictionary = letters[i]
			letters.remove_at(i)
			letter_removed.emit(l, how)
			return true
	return false


## What a letter is news of ("" for none): its "topic", else (an older save's) the one its caption names.
static func topic_of(l: Dictionary) -> String:
	if l.has("topic"):
		return str(l.get("topic", ""))
	var cap := str(l.get("cap", ""))
	if cap == "Staff":
		var what := str(l.get("what", ""))
		for tail in [" went unpaid", " is back to work"]:
			if what.ends_with(tail):
				return "staff:" + what.trim_suffix(tail)
		return ""
	return str(TOPIC_BY_CAP.get(cap, ""))


## The letter with this id ({} when gone).
func letter(id: int) -> Dictionary:
	for l in letters:
		if int(l.get("id", 0)) == id:
			return l
	return {}


## Letters older than a game day fade (filed as unread). `now` for tests; -1 = the clock now.
func expire(now: float = -1.0) -> void:
	var t := now if now >= 0.0 else now_minutes()
	for l in letters.duplicate():
		if t - float(l.get("born", t)) >= LIFETIME_MINUTES:
			remove(int(l.get("id", 0)), HOW_FADED)


## The board's contracts not yet told in a letter (Dictionaries from GameManager.available_missions): each told one
## carries "mailed" (saved with it), so a Continue or a dispatch never posts it again while a new posting's contract
## with the same name is still news (2026-11-30: names repeat between postings; telling by name hid them).
func unmailed_contracts(missions: Array) -> Array:
	return missions.filter(_untold)


func _untold(m) -> bool:
	return m is Dictionary and not bool(m.get("mailed", false)) and not mailed_contracts.has(str(m.get("name", "")))


## The board's contracts are now told: each is marked (and an older save's names are done with).
func mark_contracts_mailed(missions: Array) -> void:
	mailed_contracts.clear()
	for m in missions:
		if m is Dictionary:
			m["mailed"] = true


func reset() -> void:
	letters.clear()
	next_id = 1
	mailed_contracts.clear()


func get_save_data() -> Dictionary:
	return {"letters": letters.duplicate(true), "next_id": next_id, "mailed_contracts": mailed_contracts.duplicate()}


## Read defensively: junk letters are dropped, a missing block (an older save) is an empty mailbox.
func load_save_data(v) -> void:
	reset()
	if not (v is Dictionary):
		return
	var raw = v.get("letters", [])
	if raw is Array:
		for l in raw:
			if l is Dictionary and l.has("id") and l.has("born"):
				letters.append(l)
	# a save from before topics may hold several letters on one: the newest stays (quietly: it is a load, not news)
	var seen := {}
	for i in range(letters.size() - 1, -1, -1):
		var t := topic_of(letters[i])
		if t == "":
			continue
		if seen.has(t):
			letters.remove_at(i)
		else:
			seen[t] = true
	next_id = maxi(int(v.get("next_id", 1)) if (v.get("next_id") is int or v.get("next_id") is float) else 1, 1)
	for l in letters:
		next_id = maxi(next_id, int(l.get("id", 0)) + 1)
	var mc = v.get("mailed_contracts", [])
	if mc is Array:
		for n in mc:
			mailed_contracts.append(str(n))
