# dialogue_bridge.gd — what a .dialogue file may read of the game (Story 10.2, AC 4).
#
# Dialogue Manager resolves a name in a condition, mutation or {{…}} through its game states; the
# DialogueBox passes this object as `bridge` ({"bridge": DialogueBridge}), so files say
# `if bridge.deaths_this_run > 0` or `do bridge.mark_seen("den_fa_first_contact")`, never `GameManager.x`
# (Test 20 lints every .dialogue under data/dialogue/ against this script's names).
# Every value is read live from GameManager / DataManager by their autoload names (NFR-9) and is
# read-only; the conversation flags are the one thing a conversation writes (saved per run), plus (Story 14.4) its own
# answer, choose(id), which the caller reads when the box closes (not saved).
# Story 28.3: a hired adventurer's talk in the hall (data/dialogue/adventurers/) reads its facts here too, given when the
# box opens (dialogue_runner.new_bridge(facts), from hall_talk_rules.gd facts()), read-only like the rest.
# No class_name (S8): preloaded by path (dialogue_runner.gd).
extends RefCounted

const TALK := preload("res://scripts/game/hall_talk_rules.gd")

## The guild's reputation points (Story 14.8: GameManager.guild_reputation; the tavern's is tavern_reputation below).
var reputation: int:
	get:
		return GameManager.guild_reputation
	set(_v):
		_read_only("reputation")

## The guild's name as the game shows it (Story 5.1: GameManager.guild_display_name(), the default until it is named).
var guild_name: String:
	get:
		return GameManager.guild_display_name()
	set(_v):
		_read_only("guild_name")

## The current reputation tier's label ("Unknown", "Known", "Trusted", "Respected", "Honored").
var reputation_tier: String:
	get:
		return str(GameManager.get_guild_reputation_tier().get("label", "Unknown"))
	set(_v):
		_read_only("reputation_tier")

## The current tier's index (0 = Unknown … 4 = Honored): GameManager's, from the same sorted list as the label.
var reputation_tier_index: int:
	get:
		return GameManager.get_guild_reputation_tier_index()
	set(_v):
		_read_only("reputation_tier_index")

## Story 14.8: the tavern's reputation points, its tier's label and index (reputation_tiers).
var tavern_reputation: int:
	get:
		return GameManager.tavern_reputation
	set(_v):
		_read_only("tavern_reputation")

var tavern_reputation_tier: String:
	get:
		return str(GameManager.get_reputation_tier().get("label", "Unknown"))
	set(_v):
		_read_only("tavern_reputation_tier")

var tavern_reputation_tier_index: int:
	get:
		return GameManager.get_reputation_tier_index()
	set(_v):
		_read_only("tavern_reputation_tier_index")

var day: int:
	get:
		return GameManager.current_day
	set(_v):
		_read_only("day")

## Adventurers on the roster now.
var roster_size: int:
	get:
		return GameManager.adventurers.size()
	set(_v):
		_read_only("roster_size")

## Adventurers hired this run (every successful hire, including those since dead or dismissed).
var adventurers_hired: int:
	get:
		return GameManager.adventurers_hired_this_run
	set(_v):
		_read_only("adventurers_hired")

var deaths_this_run: int:
	get:
		return GameManager.deaths_this_run
	set(_v):
		_read_only("deaths_this_run")

var gold: int:
	get:
		return GameManager.gold
	set(_v):
		_read_only("gold")

## Den Fa's state: "early", "mid" or "late" (Story 10.3; GameManager.den_fa_state, forward only).
var den_fa_state: String:
	get:
		return GameManager.den_fa_state
	set(_v):
		_read_only("den_fa_state")

## The demo build's profile (game_config.json "profile").
var is_demo: bool:
	get:
		return DataManager.is_demo()   # Story 14.6
	set(_v):
		_read_only("is_demo")


## Epic 9: the day clock's phase now ("morning", "day", "dusk", "evening", "late_night"; Story 3.7), so a greeting fits
## the hour ("Evening, keeper." reads wrong at 10:00).
var day_phase: String:
	get:
		return GameManager.day_clock_phase()
	set(_v):
		_read_only("day_phase")


## Story 14.4: today's tavern disturbance's type ("" when none) and its subject (the mourner's lost adventurer; "" else).
var disturbance_type: String:
	get:
		return str(GameManager.pending_disturbance.get("type", ""))
	set(_v):
		_read_only("disturbance_type")

var disturbance_subject: String:
	get:
		return str(GameManager.pending_disturbance.get("subject", ""))
	set(_v):
		_read_only("disturbance_subject")

## Story 28.4: the panel the seamstress has with her tonight (the oldest milestone earned and not yet on the guild's
## tapestry, data/narrative/seamstress.json), or "" (the guild hasn't moved since her last one, or it was given tonight).
var seamstress_gift: String:
	get:
		return GameManager.seamstress_gift()
	set(_v):
		_read_only("seamstress_gift")

## Story 28.4: how many evenings she was talked to before tonight (0: they meet); the same all evening.
var seamstress_visits: int:
	get:
		return GameManager.seamstress_visits_before()
	set(_v):
		_read_only("seamstress_visits")

## Story 14.4: this conversation's answer, set by choose(id) in the file; the caller that opened the box with this
## bridge (dialogue_runner's optional argument) reads it when the box closes. Per conversation, never saved.
var choice: String:
	get:
		return _choice
	set(_v):
		_read_only("choice")

var _choice := ""


## Story 28.3: what a hired adventurer's talk may say, all true or not said (AC 5). Not given: "" (each file has a line
## for that), went_along false, job_said "the job", waited 4 (hall_talk_rules.gd NO_FACTS).
## The conversation this talk goes on to: an opener ends `=> {{bridge.talk_body}}`.
var talk_body: String:
	get:
		return _fact_word("talk_body")
	set(_v):
		_read_only("talk_body")

## someone_died: who died.
var about: String:
	get:
		return _fact_word("about")
	set(_v):
		_read_only("about")

## someone_died: whether they went on that job too.
var went_along: bool:
	get:
		return _facts.get("went_along") == true
	set(_v):
		_read_only("went_along")

## The nearest other one of the hired in the hall now.
var other: String:
	get:
		return _fact_word("other")
	set(_v):
		_read_only("other")

## good_day: who came back with them.
var companion: String:
	get:
		return _fact_word("companion")
	set(_v):
		_read_only("companion")

## The job in plain words (data/dialogue/adventurers/jobs.json), "the job" when it isn't listed.
var job_said: String:
	get:
		var s := _fact_word("job_said")
		return s if s != "" else TALK.JOB_UNKNOWN
	set(_v):
		_read_only("job_said")

## Where the job was.
var place: String:
	get:
		return _fact_word("place")
	set(_v):
		_read_only("place")

## kept_waiting: the last one sent out while they waited.
var sent_name: String:
	get:
		return _fact_word("sent_name")
	set(_v):
		_read_only("sent_name")

## kept_waiting: the days waited.
var waited: int:
	get:
		var v = _facts.get("waited")
		return int(v) if (v is int or (v is float and is_finite(v) and float(v) == floorf(float(v)))) and int(v) > 0 else TALK.WAITED_UNKNOWN
	set(_v):
		_read_only("waited")

var _facts: Dictionary = {}


## `facts` (Story 28.3): a talk's facts ({talk_body, about, ...}); none: a bridge for any other conversation.
func _init(facts: Dictionary = {}) -> void:
	_facts = facts.duplicate()


## Story 14.4: record the player's answer (a .dialogue reply: do bridge.choose("eject")).
func choose(id: String) -> void:
	_choice = id


## Story 14.4 review P8: whether the guild can pay what today's disturbance's `id` reply costs (its outcome's gold loss in
## data/disturbances/disturbances.json, so the price lives in one place); a reply that costs nothing is always
## affordable. A paid reply is offered only then: `- Give her some coin. [if bridge.can_afford("pay")]`.
func can_afford(id: String) -> bool:
	var ev: Dictionary = GameManager.pending_disturbance
	var o: Dictionary = GameManager.disturbance_outcome(GameManager.disturbance_types(), str(ev.get("type", "")), str(ev.get("truth", "")), id)
	return GameManager.gold >= -mini(0, int(o.get("gold", 0)))


## Whether a conversation flag is set this run (e.g. "den_fa_first_contact").
func seen(id: String) -> bool:
	return GameManager.dialogue_flags.get(id, false) == true


## Set a conversation flag for the rest of the run (saved with the run).
func mark_seen(id: String) -> void:
	GameManager.dialogue_flags[id] = true


func _fact_word(key: String) -> String:
	var v = _facts.get(key)
	return str(v) if v is String else ""


func _read_only(what: String) -> void:
	push_warning("[Dialogue] ignore: bridge.%s is read-only (a .dialogue file tried to set it)" % what)
