# listen_rules.gd — Listen for work (2026-11-30, Raphael's Fort of Chains quest ladder, step 1: "The first adventurer
# could also be used to go out and listen to rumors if there's no quests"). The board posts few contracts
# (game_config.json contracts_per_posting), so a free adventurer can spend a night in a town's taverns and come back
# the next morning with leads near it. This file holds the rules and the words; GameManager does the work
# (send_to_listen, _resolve_listen), the World Map's town scroll asks (world_map_board.gd), the Reveal shows the return
# (morning_briefing.gd). The leads are quest hooks with origin "listen" (quest_hooks.gd). DRAFT words throughout.
# Pure and static; no autoload names; no class_name: loaded by path.
extends RefCounted

const KIND := "listen"
const POSTING_DEFAULT := [2, 4]   # contracts each time the board posts (every second morning)
const LEADS_DEFAULT := [1, 3]     # leads a night's listening brings back
const DAYS_DEFAULT := 3           # how long a lead stays on the map


## Whether a World Map record is a town the guild can listen in: a settlement hex (is_zone, with a name). A city's
## quarters count as the city.
static func is_town(rec) -> bool:
	return rec is Dictionary and bool(rec.get("is_zone", false)) and str(rec.get("location_name", "")) != ""


static func town_name(rec) -> String:
	return str(rec.get("location_name", "")) if rec is Dictionary else ""


## The errand as a one-day mission: it goes out through send_on_mission like a contract, with no hex to lock, no danger
## and no pay; `listen_hex` is the town it listens in.
static func errand(place: String, hex_id: String) -> Dictionary:
	return {"name": "Listening for work in %s" % place, "kind": KIND, "category": KIND, "duration_days": 1, "danger": 1,
		"reward_range": [0, 0], "place": place, "listen_hex": hex_id,
		"description": "A night in the taverns of %s, listening for work." % place}


## Whether a mission (or anything) is a listening errand.
static func is_errand(m) -> bool:
	return m is Dictionary and str(m.get("kind", "")) == KIND


## A [min, max] range from the config: two whole numbers with lo <= min <= max <= hi. null (no key): `fallback`, quietly;
## anything else that isn't such a range: `fallback`, and a warning appended to `warn`.
static func range_of(v, fallback: Array, lo: int, hi: int, key: String, warn: Array) -> Array:
	if v is Array and (v as Array).size() == 2 and _whole(v[0]) and _whole(v[1]) \
			and int(v[0]) >= lo and int(v[0]) <= int(v[1]) and int(v[1]) <= hi:
		return [int(v[0]), int(v[1])]
	if v != null:
		warn.append("[GameManager] fallback: %s %s is not a [min, max] range within %d..%d; %s" % [key, v, lo, hi, fallback])
	return fallback.duplicate()


## A whole number of days from the config (1..30); null: DAYS_DEFAULT quietly; anything else: DAYS_DEFAULT and a warning.
static func days_of(v, warn: Array) -> int:
	if _whole(v) and int(v) >= 1 and int(v) <= 30:
		return int(v)
	if v != null:
		warn.append("[GameManager] fallback: listen_lead_days %s is not a whole number of days (1..30); %d" % [v, DAYS_DEFAULT])
	return DAYS_DEFAULT


## A count in the range [min, max] from a roll in [0, 1): each count equally likely.
static func pick(r: Array, roll: float) -> int:
	var lo := int(r[0])
	var span := int(r[1]) - lo + 1
	return lo + clampi(int(floor(clampf(roll, 0.0, 1.0) * float(span))), 0, span - 1)


# ── The words (DRAFT: Raphael rewrites) ──────────────────────────────────────

static func scroll_title(place: String) -> String:
	return "Listen for work in %s" % place


static func scroll_body(place: String, leads: Array, days: int) -> String:
	return ("Send one of your adventurers to sit in the taverns of %s tonight and listen. They come back tomorrow "
		+ "morning with whatever work they heard of: %s near %s, each open for %d days. No danger, no pay.") \
		% [place, _count_words(leads), place, days]


static func busy_text(who: String, place: String) -> String:
	return "%s is listening in %s tonight." % [who, place]


static func nobody_text() -> String:
	return "Nobody is free to go tonight."


## The town's hover line on the World Map.
static func hover_text() -> String:
	return "Click to send someone to listen for work"


## The Ledger's line when they're back.
static func returned_line(who: String, place: String, n: int) -> String:
	if n <= 0:
		return "%s came back from %s with nothing new." % [who, place]
	return "%s came back from %s with %d lead%s." % [who, place, n, "" if n == 1 else "s"]


## The line on a lead's scroll (world_map_board.hook_text).
static func scroll_lead(place: String, expires_day: int) -> String:
	return "Heard in %s · until day %d" % [place, expires_day]


## The Ledger's line when a lead's window passes untaken.
static func expired_line(name: String, place: String) -> String:
	return "The lead from %s, %s, has gone cold." % [place, name]


## The Reveal's result and details for a listener's return.
static func reveal_result(n: int) -> String:
	if n <= 0:
		return "BACK WITH NOTHING NEW"
	return "BACK WITH %d LEAD%s" % [n, "" if n == 1 else "S"]


static func reveal_details(place: String, names: Array) -> String:
	if names.is_empty():
		return "Nobody in %s had work to give." % place
	var out := "Heard in %s:" % place
	for n in names:
		out += "\n· " + str(n)
	return out


static func _count_words(r: Array) -> String:
	if int(r[0]) == int(r[1]):
		return "%d lead%s" % [int(r[0]), "" if int(r[0]) == 1 else "s"]
	return "%d to %d leads" % [int(r[0]), int(r[1])]


static func _whole(v) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and is_equal_approx(float(v), roundf(float(v)))
