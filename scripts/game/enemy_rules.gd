# enemy_rules.gd — the enemies on the job (Story 6.11; Raphael, 2026-12-02: "a file json that has random type of ...
# enemies that could do something"). A failed solo contract draws one of data/missions/enemies.json: it says what
# happened, and what it does decides the consequence. A contract that went well may have met one too. This file holds
# the rules and the report's words (DRAFT); DataManager.enemies holds the checked file, GameManager does the work
# (_resolve_solo_mission, complete_mission), the Reveal shows the line (morning_briefing.gd). The odds never move.
# Pure and static; no autoload names; no class_name: loaded by path.
extends RefCounted

const DOES := ["fight", "hurt", "sick", "rob"]   # what a failure does: as ever / wounded / rest, no wound / unhurt
const SEEN_DEFAULT := 0.25                       # how often a job that went well met one anyway
const SICK_DAYS_DEFAULT := 2


## enemies.json checked: {seen_when_it_goes_well, sick_days, enemies}, each enemy {id, name, jobs, does, lines} and a
## `prize` [min, max] when it has one. What can't be used is dropped or put right, with a text in `warn`.
static func checked(raw, warn: Array) -> Dictionary:
	var out := {"seen_when_it_goes_well": SEEN_DEFAULT, "sick_days": SICK_DAYS_DEFAULT, "enemies": []}
	if not (raw is Dictionary) or not (raw.get("enemies") is Array) or (raw.enemies as Array).is_empty():
		warn.append("no list of enemies; none will come")
		return out
	var seen = raw.get("seen_when_it_goes_well")
	if (seen is int or seen is float) and float(seen) >= 0.0 and float(seen) <= 1.0:
		out.seen_when_it_goes_well = float(seen)
	elif seen != null:
		warn.append("seen_when_it_goes_well %s is not a number within 0..1; %s" % [seen, SEEN_DEFAULT])
	var sick = raw.get("sick_days")
	if _whole(sick) and int(sick) >= 1 and int(sick) <= 5:
		out.sick_days = int(sick)
	elif sick != null:
		warn.append("sick_days %s is not a whole number within 1..5; %d" % [sick, SICK_DAYS_DEFAULT])
	for e in raw.enemies:
		var enemy := _checked_enemy(e, warn)
		if not enemy.is_empty():
			out.enemies.append(enemy)
	if out.enemies.is_empty():
		warn.append("no enemy is usable; none will come")
	return out


## One enemy of the list, checked; {} when it can't be used (no id, or no job with a weight above 0).
static func _checked_enemy(e, warn: Array) -> Dictionary:
	if not (e is Dictionary) or not (e.get("id") is String) or str(e.id) == "":
		warn.append("an enemy without an id is dropped: %s" % [e.get("name", e) if e is Dictionary else e])
		return {}
	var id := str(e.id)
	var jobs := {}
	if e.get("jobs") is Dictionary:
		for j in e.jobs:
			var w = e.jobs[j]
			if (w is int or w is float) and is_finite(float(w)) and float(w) > 0.0:
				jobs[str(j)] = float(w)
	if jobs.is_empty():
		warn.append("enemy '%s' has no job with a weight above 0; dropped" % id)
		return {}
	var does := str(e.get("does", ""))
	if not DOES.has(does):
		warn.append("enemy '%s' does '%s', which is none of %s; a fight" % [id, does, DOES])
		does = "fight"
	var lines := {}
	var given = e.get("lines")
	for k in ["failed", "well", "died"]:
		var l = given.get(k) if given is Dictionary else null
		lines[k] = str(l) if l is String else ""
	var out := {"id": id, "name": str(e.get("name", id)), "jobs": jobs, "does": does, "lines": lines}
	var prize = e.get("prize")
	if prize is Array and (prize as Array).size() == 2 and _whole(prize[0]) and _whole(prize[1]) \
			and int(prize[0]) >= 0 and int(prize[0]) <= int(prize[1]):
		out["prize"] = [int(prize[0]), int(prize[1])]
	elif prize != null:
		warn.append("enemy '%s': prize %s is not a [min, max] of whole numbers; none" % [id, prize])
	return out


## Whether any enemy of the list belongs to this job (a mission template's id).
static func has_any(enemies, job_id: String) -> bool:
	return job_id != "" and enemies is Array and (enemies as Array).any(func(e): return (e.jobs as Dictionary).has(job_id))


## One enemy of this job, by weight, in the list's order, from a roll in [0, 1); {} for none.
static func draw(enemies, job_id: String, roll: float) -> Dictionary:
	if not has_any(enemies, job_id):
		return {}
	var mine: Array = (enemies as Array).filter(func(e): return (e.jobs as Dictionary).has(job_id))
	var total := 0.0
	for e in mine:
		total += float(e.jobs[job_id])
	var at := clampf(roll, 0.0, 1.0) * total
	for e in mine:
		at -= float(e.jobs[job_id])
		if at < 0.0:
			return e
	return mine.back()


## The enemy's line for an outcome ("failed", "well" or "died"; no line for a death: the failed one), {name} = `who`.
## Replaced, not formatted: a name may hold braces or a percent sign.
static func line(enemy: Dictionary, outcome: String, who: String) -> String:
	var lines = enemy.get("lines")
	if not (lines is Dictionary):
		return ""
	var text := str(lines.get(outcome, ""))
	if text == "" and outcome == "died":
		text = str(lines.get("failed", ""))
	return text.replace("{name}", who)


## What the report says under the roll of someone who failed without a wound ("" for a fight or a wound). DRAFT.
static func rest_line(does: String, who: String, sick_days: int) -> String:
	match does:
		"sick":
			return "%s came home sick: %d day%s rest." % [who, sick_days, "'s" if sick_days == 1 else "s'"]
		"rob":
			return "%s came home with nothing." % who
	return ""


static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and v == floorf(v))
