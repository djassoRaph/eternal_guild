# quest_hooks.gd — the quest hooks' one door (Story 9.4). A hook is a lead from a story source (today the Bard's songs,
# origin "bard"): a real contract placed on the World Map for a time window, then gone. The records live in a plain list
# (GameManager.quest_hooks, saved with the run) and every read or write of them goes through these functions, so the
# game is not coupled to a quest plugin: when Epic 23 adopts QuestSystem 2 (game-architecture.md D8; not installed for
# the demo, Story 9.4 Q-1) this file is the one that talks to it. for_mission_desk() is the Mission Desk's stub slot
# (Epic 23: the City Hub's desk lists the open leads; nothing calls it in the demo).
#
# A record: {id, origin, day, expires_day, name, place, faction, hex_id, state: open | expired | done}. The contract on
# the hex carries origin, hook_id, expires_day, place and faction.
# Pure and static; no autoload names; no class_name: loaded by path.
extends RefCounted

const STATES := ["open", "expired", "done"]
const KEYS := ["id", "origin", "day", "expires_day", "name", "place", "faction", "hex_id", "state"]
## The template fields that tie a contract to a kind of place (mission_types.json "landmark", "posted_by", "monument" and
## their "teaser", WorldManager's "posted_in"; 2026-11-08 / 11-29): a hook's copy drops them, so it is placed by its band.
const TEMPLATE_TIES := ["landmark", "posted_by", "monument", "only_there", "teaser", "posted_in"]


## A hook from `template` ({name, description} with {place}/{faction}/{capital}) on `mission` (a copy is tagged and
## returned): {hook, mission}. The contract's name and description are the template's, filled with `names`; its reward
## range is multiplied by `mult` (rounded, the low end at least 1, the high end at least the low); it lasts `days` days.
static func make(day: int, n: int, template: Dictionary, mission: Dictionary, names: Dictionary, days: int, mult: float,
		origin := "bard") -> Dictionary:
	var m := mission.duplicate(true)
	for tie in TEMPLATE_TIES:   # a lead goes where the song points, not where its template's contracts go
		m.erase(tie)
	var id := "%s_%d_%d" % [origin, day, n]
	var name := _fill(str(template.get("name", m.get("name", "A lead"))), names)
	m["name"] = name
	if str(template.get("description", "")) != "":
		m["description"] = _fill(str(template.description), names)
	var rr = m.get("reward_range")
	if rr is Array and (rr as Array).size() == 2:
		var lo := maxi(1, int(round(float(rr[0]) * mult)))
		var hi := maxi(lo, int(round(float(rr[1]) * mult)))
		m["reward_range"] = [lo, hi]
	m["origin"] = origin
	m["hook_id"] = id
	m["expires_day"] = day + days
	m["place"] = str(names.get("place", ""))
	m["faction"] = str(names.get("faction", ""))
	var hook := {"id": id, "origin": origin, "day": day, "expires_day": day + days, "name": name,
		"place": m.place, "faction": m.faction, "hex_id": "", "state": "open"}
	return {"hook": hook, "mission": m}


static func add(hooks: Array, hook: Dictionary) -> void:
	hooks.append(hook)


## Where the hook's contract was placed (the caller places it, then records the hex here).
static func set_hex(hook: Dictionary, hex_id: String) -> void:
	hook["hex_id"] = hex_id


## A copy of a record's fields for a banner or a log line: {id, name, place, expires_day, hex_id, origin} (origin since
## 2026-11-30: Listen for work's leads are worded apart from the Bard's).
static func describe(hook: Dictionary) -> Dictionary:
	return {"id": str(hook.get("id", "")), "name": str(hook.get("name", "")), "place": str(hook.get("place", "")),
		"expires_day": int(hook.get("expires_day", 0)) if _whole(hook.get("expires_day")) else 0, "hex_id": str(hook.get("hex_id", "")),
		"origin": str(hook.get("origin", ""))}


## Whether `hex` (a World Map record, or {}) still holds this hook's contract.
static func holds(hex, hook: Dictionary) -> bool:
	var on = hex.get("active_mission") if hex is Dictionary else null
	return on is Dictionary and str(on.get("hook_id", "")) != "" and str(on.get("hook_id", "")) == str(hook.get("id", ""))


## The morning (Epic 9 review P5: the rule lives here, not in GameManager): each open hook whose hex no longer holds its
## contract (dispatched and resolved, or gone) is done; one past its window (expires_day < `day`) whose hex nobody is out
## on is expired. `hex_of`: Callable(hex_id) -> the hex record or {}; `taken`: Callable(hex) -> bool. Sets the states;
## returns describe() of each hook it expired (the caller clears those hexes and says so).
static func settle(hooks: Array, day: int, hex_of: Callable, taken: Callable) -> Array:
	var out := []
	for h in open(hooks):
		var hex = hex_of.call(str(h.get("hex_id", "")))
		if not holds(hex, h):
			h["state"] = "done"
		elif int(h.get("expires_day", 0)) < day and not bool(taken.call(hex)):
			h["state"] = "expired"
			out.append(describe(h))
	return out


## The hexes of `hexes` holding a hook's contract that has no open record (a record dropped from a bad save; review P5).
static func orphans(hooks: Array, hexes: Array) -> Array:
	var ids := {}
	for h in open(hooks):
		ids[str(h.get("id", ""))] = true
	var out := []
	for x in hexes:
		if x is Dictionary and is_hook_mission(x.get("active_mission")) and not ids.has(str(x.active_mission.get("hook_id", ""))):
			out.append(x)
	return out


## How many hooks were made on `day` (the next one's number).
static func count_on_day(hooks: Array, day: int) -> int:
	return hooks.filter(func(h): return h is Dictionary and int(h.get("day", 0)) == day).size()


## The open hooks.
static func open(hooks: Array) -> Array:
	return hooks.filter(func(h): return h is Dictionary and str(h.get("state", "")) == "open")


## The open hooks whose window has passed by `day` (expires_day < day).
static func expired(hooks: Array, day: int) -> Array:
	return open(hooks).filter(func(h): return int(h.get("expires_day", 0)) < day)


static func set_state(hooks: Array, id: String, state: String) -> bool:
	if not (state in STATES):
		return false
	for h in hooks:
		if h is Dictionary and str(h.get("id", "")) == id:
			h["state"] = state
			return true
	return false


## The Mission Desk's stub slot (Epic 23): the open leads still in their window on `day`.
static func for_mission_desk(hooks: Array, day: int) -> Array:
	return open(hooks).filter(func(h): return int(h.get("expires_day", 0)) >= day)


## Whether a contract is a hook's (it carries a hook_id).
static func is_hook_mission(m) -> bool:
	return m is Dictionary and str(m.get("hook_id", "")) != ""


## The saved list (pure) as {hooks, warning}: none -> [] silently; not a list -> [] with a warning; a record without an
## id, a whole expires_day or a known state is dropped (one warning for all of them).
static func from_save(v) -> Dictionary:
	if v == null:
		return {"hooks": [], "warning": ""}
	if not (v is Array):
		return {"hooks": [], "warning": "[GameManager] load: quest_hooks %s is not a list; none" % [v]}
	var out := []
	var dropped := 0
	for h in v:
		var ok: bool = h is Dictionary and str(h.get("id", "")) != "" and _whole(h.get("expires_day")) and str(h.get("state", "")) in STATES
		if not ok:
			dropped += 1
			continue
		var r := {}
		for k in KEYS:
			r[k] = h.get(k, "")
		r.day = int(h.get("day", 0)) if _whole(h.get("day")) else 0
		r.expires_day = int(h.expires_day)
		out.append(r)
	return {"hooks": out, "warning": "" if dropped == 0 else "[GameManager] load: %d quest hook record(s) unreadable; dropped" % dropped}


static func _fill(template: String, names: Dictionary) -> String:
	var out := template
	for k in names:
		out = out.replace("{%s}" % k, str(names[k]))
	return out


static func _whole(v) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and is_equal_approx(float(v), roundf(float(v)))
