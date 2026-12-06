# hall_talk_rules.gd — what one of the hired says when you talk to them in the hall (Story 28.3; plan 13 step 3). Pure and
# static: no autoload names, no global class name, loaded by path (as bard_rules.gd). The hall (hall_presence.gd) asks; HallMinds
# (hall_minds.gd) writes what was said.
# - What is said (AC 4): with a concern not talked about yet, the opener for concern x trait (open_<trait>) and then the
#   conversation for concern x suit (<suit>_<n>, n from 1), in data/dialogue/adventurers/<concern>.dialogue. An opener
#   ends `=> {{bridge.talk_body}}`, the conversation's title.
# - Never twice (AC 6): every opener and conversation said is in `spoken` ([{line: "<file>/<title>", by, day}]). Nobody
#   says one again; two people say the same one only SPOKEN_APART days apart. A spent opener is left out; a spent
#   conversation gives way to the suit's next; none left: the short line.
# - The short line (AC 7): short.dialogue's <suit>_<n>, never the one the same person said last.
# - Only true things (AC 5): facts() fills the bridge from the concern, its event, the roster and the hall; a fact that
#   isn't known is "" (the files have a line for that), the job is said in plain words (jobs.json) or "the job".
# - The hard day (AC 8): eases() says whether this E eases it.
extends RefCounted

const FILES := ["new_here", "good_day", "someone_died", "kept_waiting"]
const SHORT_FILE := "short"
const EASED_BY_TALK := ["someone_died", "kept_waiting"]
const SPOKEN_APART := 10        # days before somebody else may say a line one person said
const JOB_UNKNOWN := "the job"
const WAITED_UNKNOWN := 4
const DEAD := AdventurerStatus.Status.DEAD

## What a talk's facts are when nothing is known (the bridge's own defaults are the same).
const NO_FACTS := {"talk_body": "", "about": "", "went_along": false, "other": "", "companion": "", "job_said": JOB_UNKNOWN,
	"place": "", "sent_name": "", "waited": WAITED_UNKNOWN}


## What `rec` says now about `concern` (AC 4, 6): {file, start, body, lines}. file: the concern's kind; body: the first
## <suit>_<n> of `titles` (the file's titles) that may be said; start: open_<trait> when it may be said too, else the
## body; lines: the ids said, "<file>/<title>", the opener first. {} (the short line) when there is no concern, it was
## talked about, the file has no opener for their trait or no conversation for the suit (a line in `warn`), or every
## conversation of the suit is spent.
static func pick(rec: Dictionary, concern: Dictionary, spoken: Array, titles: Array, suit: String, day: int, warn: Array = []) -> Dictionary:
	var kind := str(concern.get("kind", ""))
	if not (kind in FILES) or (concern.get("talked") is bool and concern.get("talked")):
		return {}
	var by := _id(rec)
	var trait_key := str(rec.get("personality", "")).strip_edges().to_lower()
	var opener := "open_" + trait_key
	if trait_key == "" or not titles.has(opener):
		warn.append("[Talk] fallback: %s.dialogue has no ~ %s: the short line" % [kind, opener])
		return {}
	var bodies := numbered(titles, suit + "_")
	if bodies.is_empty():
		warn.append("[Talk] fallback: %s.dialogue has no ~ %s_1: the short line" % [kind, suit])
		return {}
	var body := ""
	for t in bodies:
		if may_say("%s/%s" % [kind, t], by, spoken, day):
			body = t
			break
	if body == "":
		return {}
	var lines := []
	var start := body
	if may_say("%s/%s" % [kind, opener], by, spoken, day):
		start = opener
		lines.append("%s/%s" % [kind, opener])
	lines.append("%s/%s" % [kind, body])
	return {"file": kind, "start": start, "body": body, "lines": lines}


## Whether `by` may say `line` on `day`: never a line they said, and one somebody else said only SPOKEN_APART days later.
static func may_say(line: String, by: int, spoken: Array, day: int) -> bool:
	for e in spoken:
		if not (e is Dictionary) or str((e as Dictionary).get("line", "")) != line:
			continue
		if _int(e.get("by"), -1) == by or day - _int(e.get("day"), day) < SPOKEN_APART:
			return false
	return true


## The short line's title (AC 7): one of the suit's <suit>_<n> in `titles` (short.dialogue's), never `last` (the one they
## said last) while there is another; a suit with none: any suit's. `roll` in [0, 1) picks. "" when the file has none.
static func short(suit: String, titles: Array, last: String, roll: float) -> String:
	var pool := numbered(titles, suit + "_")
	if pool.is_empty():
		for s in ["wands", "cups", "swords", "pentacles"]:
			pool += numbered(titles, s + "_")
	if pool.size() > 1:
		pool.erase(last)
	if pool.is_empty():
		return ""
	return str(pool[clampi(int(floor(roll * pool.size())), 0, pool.size() - 1)])


## Whether this E eases a hard day (AC 8, TT-3): someone died or kept waiting, not eased yet, and their first E today.
static func eases(rec: Dictionary, concern: Dictionary, day: int) -> bool:
	return str(concern.get("kind", "")) in EASED_BY_TALK and _int(concern.get("eased"), 0) <= 0 and _int(rec.get("talked_day"), -1) != day


## The titles `<prefix><n>` (n from 1) of `titles`, in number order (gaps and all, as dialogue_runner.numbered_titles).
static func numbered(titles: Array, prefix: String) -> Array:
	var found := []
	for t in titles:
		var s := str(t)
		var n := s.substr(prefix.length())
		if s.begins_with(prefix) and n.is_valid_int() and int(n) >= 1:
			found.append(s)
	found.sort_custom(func(a, b): return int(str(a).substr(prefix.length())) < int(str(b).substr(prefix.length())))
	return found


## The facts a talk may say (AC 5), all true or not said: {talk_body, about, went_along, other, companion, job_said, place,
## sent_name, waited}. From `concern`'s event in `events` (a death: who died, whether they went too, the job, the place;
## a good day: who came back with them, the job, the place), the roster (only somebody on it, alive, is ever named as
## other, companion or sent_name), `near` (the ids of the others in the hall now, the nearest first), `jobs` (jobs.json,
## checked) and `job_ids` (a contract's name -> its template's id). kept_waiting: the last one sent since the wait began,
## and the days waited (WAITED_UNKNOWN when they can't be counted).
static func facts(rec: Dictionary, concern: Dictionary, events: Array, roster: Array, near: Array, day: int, jobs: Dictionary,
		job_ids: Dictionary) -> Dictionary:
	var out: Dictionary = NO_FACTS.duplicate()
	var me := _id(rec)
	var names := _living_names(roster)
	for id in near:
		if _whole(id) and int(id) != me and names.has(int(id)):
			out["other"] = names[int(id)]
			break
	var kind := str(concern.get("kind", ""))
	var about := _int(concern.get("about"), -1)
	if kind == "kept_waiting":
		var sent: Dictionary = {}
		for e in events:
			if e is Dictionary and str(e.get("kind", "")) == "sent" and _int(e.get("adv_id"), me) != me and _int(e.get("day"), -1) >= about \
					and _int(e.get("day"), day + 1) <= day and names.has(_int(e.get("adv_id"), -1)) and (sent.is_empty() or _int(e.get("id"), 0) > _int(sent.get("id"), 0)):
				sent = e
		if not sent.is_empty():
			out["sent_name"] = names[_int(sent.get("adv_id"), -1)]
		if about >= 0 and day - about > 0:
			out["waited"] = day - about
		return out
	var ev: Dictionary = {}
	for e in events:
		if e is Dictionary and _int(e.get("id"), -2) == about:
			ev = e
			break
	if ev.is_empty():
		return out
	var with_ids: Array = _ints(ev.get("with", []))
	if kind == "someone_died" and str(ev.get("kind", "")) == "died":
		out["about"] = _word(ev.get("name"))
		out["went_along"] = with_ids.has(me)
	elif kind == "good_day" and str(ev.get("kind", "")) == "well":
		for id in with_ids:
			if id != me and names.has(id):
				out["companion"] = names[id]
				break
	if kind in ["someone_died", "good_day"]:
		out["place"] = _word(ev.get("place"))
		out["job_said"] = job_said(_word(ev.get("job")), jobs, job_ids)
	return out


## A job in plain words: jobs.json's words for it (by the template's id, or by a contract's own name through `job_ids`);
## not listed: JOB_UNKNOWN.
static func job_said(job: String, jobs: Dictionary, job_ids: Dictionary) -> String:
	if job == "":
		return JOB_UNKNOWN
	if jobs.get(job) is String:
		return str(jobs[job])
	var tid = job_ids.get(job)
	if tid is String and jobs.get(tid) is String:
		return str(jobs[tid])
	return JOB_UNKNOWN


## jobs.json as the rules read it: {template id: words}, every value a non-empty string; `_comment` and bad rows left out
## (a line in `warn` each); not an object: {} and one line.
static func checked_jobs(raw, warn: Array = []) -> Dictionary:
	if not (raw is Dictionary):
		warn.append("[Talk] fallback: jobs.json is missing or not an object: every job is '%s'" % JOB_UNKNOWN)
		return {}
	var out := {}
	for k in raw:
		if str(k).begins_with("_"):
			continue
		var v = raw[k]
		if v is String and str(v).strip_edges() != "":
			out[str(k)] = str(v).strip_edges()
		else:
			warn.append("[Talk] fallback: jobs.json's '%s' is not words: '%s'" % [k, JOB_UNKNOWN])
	return out


## `spoken` as a save gives it back: [{line, by, day}], the line a non-empty string, by and day whole numbers; junk dropped.
static func clean_spoken(v) -> Array:
	if not (v is Array):
		return []
	var out := []
	for e in v:
		if e is Dictionary and (e as Dictionary).get("line") is String and str(e.line) != "" and _whole(e.get("by")) and _whole(e.get("day")):
			out.append({"line": str(e.line), "by": int(e.by), "day": int(e.day)})
	return out


## id -> name of everybody on `roster` who is alive.
static func _living_names(roster: Array) -> Dictionary:
	var out := {}
	for r in roster:
		if r is Dictionary and r.get("status") != DEAD and _whole(r.get("id")):
			out[int(r.id)] = str(r.get("name", ""))
	return out


static func _id(rec: Dictionary) -> int:
	return _int(rec.get("id"), -1)


static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(v) == floorf(float(v)))


static func _int(v, fallback: int) -> int:
	return int(v) if _whole(v) else fallback


static func _ints(v) -> Array:
	var out := []
	if v is Array:
		for n in v:
			if _whole(n):
				out.append(int(n))
	return out


static func _word(v) -> String:
	return str(v) if v is String else ""
