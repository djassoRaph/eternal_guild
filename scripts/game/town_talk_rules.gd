# town_talk_rules.gd — the town's talk (Story 10.8, doc 17), pure and static. A villager in town with something to tell
# shows E, and E tells it: one drop of the town's past per person per day. The data (data/narrative/town_talk.json):
# drops {id, subject, kind, stage}, kind being the villager's variant_id; the speaker and prompt of each kind; the
# reputation tier labels that open stage 2 and 3 (stage 1 is always open). Which drop: among the drops of the person's
# kind not heard this run whose stage is open, the lowest stage first, then the file's order; none when the person has
# told one today. The state (GameManager.town_talk): {heard: [ids], told: {person: day}}; a person is a villager's node
# name. Every function returns a new value and never changes the one given. No autoload names, no dice, no class_name:
# loaded by path (GameManager, the tests).
extends RefCounted

## Stage -> the reputation_tiers label that opens it, when the data's is missing or isn't a tier.
const DEFAULT_STAGES := {2: "Known", 3: "Trusted"}
const DEFAULT_RADIUS := 1.2
## A stage whose tier isn't in the list never opens.
const UNREACHABLE := 1 << 30


## The empty state: nothing heard, nobody told.
static func empty() -> Dictionary:
	return {"heard": [], "told": {}}


## town_talk.json `raw`, cleaned against `tier_labels` (the reputation_tier_list's labels, in order): {dialogue, stages
## {1: 0, 2: tier index, 3: tier index}, kinds {variant_id: {speaker, prompt}}, zone_radius, drops [{id, subject, kind,
## stage}]}, or {} (nobody has anything to tell) when `raw` isn't an object or names no lines' file. One warning per
## kind of fault in `warn`: a bad tier label (Known / Trusted), a bad kind, a bad radius (1.2), bad drops (each dropped).
static func checked(raw, tier_labels: Array, warn: Array) -> Dictionary:
	if not (raw is Dictionary):
		warn.append("[TownTalk] fallback: town_talk.json is missing or not an object: nobody in town has anything to tell")
		return {}
	var dialogue = raw.get("dialogue")
	if not (dialogue is String) or not str(dialogue).begins_with("res://"):
		warn.append("[TownTalk] fallback: town_talk.json names no lines' file (%s): nobody in town has anything to tell" % [dialogue])
		return {}
	var stages := {1: 0}
	var bad_stage := []
	var rs = raw.get("stages")
	for s in [2, 3]:
		var label = rs.get(str(s)) if rs is Dictionary else null
		var i := tier_labels.find(str(label)) if label is String else -1
		if i < 0:
			bad_stage.append("%d: %s" % [s, label])
			i = tier_labels.find(DEFAULT_STAGES[s])
			if i < 0:
				i = UNREACHABLE
		stages[s] = i
	if not bad_stage.is_empty():
		warn.append("[TownTalk] fallback: stages %s don't name tiers of reputation_tiers: Known and Trusted" % [bad_stage])
	var kinds := {}
	var bad_kind := []
	var rk = raw.get("kinds")
	if rk is Dictionary:
		for k in rk:
			var v = rk[k]
			if k is String and str(k) != "" and v is Dictionary and v.get("speaker") is String and str(v.speaker) != "" and v.get("prompt") is String and str(v.prompt) != "":
				kinds[str(k)] = {"speaker": str(v.speaker), "prompt": str(v.prompt)}
			else:
				bad_kind.append(str(k))
	else:
		bad_kind.append("kinds %s" % [rk])
	if not bad_kind.is_empty():
		warn.append("[TownTalk] fallback: kinds %s have no speaker or prompt: nobody of them shows E" % [bad_kind])
	var radius = raw.get("zone_radius", DEFAULT_RADIUS)
	if not ((radius is float or radius is int) and float(radius) > 0.0):
		warn.append("[TownTalk] fallback: zone_radius %s is not a positive number: %.1f" % [radius, DEFAULT_RADIUS])
		radius = DEFAULT_RADIUS
	var drops := []
	var bad_drop := []
	var ids := {}
	var pairs := {}
	var rd = raw.get("drops")
	for d in (rd if rd is Array else []):
		var ok: bool = d is Dictionary and d.get("id") is String and str(d.id) != "" and d.get("subject") is String and str(d.subject) != "" \
			and d.get("kind") is String and kinds.has(str(d.kind)) and _whole(d.get("stage")) and int(d.stage) >= 1 and int(d.stage) <= 3
		if ok and not ids.has(str(d.id)) and not pairs.has([str(d.subject), str(d.kind)]):
			ids[str(d.id)] = true
			pairs[[str(d.subject), str(d.kind)]] = true
			drops.append({"id": str(d.id), "subject": str(d.subject), "kind": str(d.kind), "stage": int(d.stage)})
		else:
			bad_drop.append(str(d.get("id", d)) if d is Dictionary else str(d))
	if not (rd is Array):
		bad_drop.append("drops %s" % [rd])
	if not bad_drop.is_empty():
		warn.append("[TownTalk] fallback: drops %s dropped (no id or subject, an unknown kind, a stage not 1 to 3, there twice)" % [bad_drop])
	return {"dialogue": str(dialogue), "stages": stages, "kinds": kinds, "zone_radius": float(radius), "drops": drops}


## `cfg` with only the drops whose id is one of `titles` (the lines' file's titles); one warning naming the rest.
static func with_titles(cfg: Dictionary, titles: Array, warn: Array) -> Dictionary:
	if cfg.is_empty():
		return {}
	var out := cfg.duplicate(true)
	var kept := []
	var skipped := []
	for d in cfg.get("drops", []):
		if titles.has(str(d.id)):
			kept.append((d as Dictionary).duplicate())
		else:
			skipped.append(str(d.id))
	out.drops = kept
	if not skipped.is_empty():
		warn.append("[TownTalk] fallback: %s have no title in %s: skipped" % [skipped, cfg.get("dialogue", "?")])
	return out


## The highest stage open at the peak tier `peak_tier` (1 to 3).
static func open_stage(peak_tier: int, cfg: Dictionary) -> int:
	var stages: Dictionary = cfg.get("stages", {})
	var open := 1
	for s in [2, 3]:
		if peak_tier >= int(stages.get(s, UNREACHABLE)):
			open = s
	return open


## The next drop of `kind` up to `stage` not in `heard`: the lowest stage first, then the file's order; {} when none.
static func next_drop(cfg: Dictionary, kind: String, stage: int, heard: Array) -> Dictionary:
	for s in range(1, stage + 1):
		for d in cfg.get("drops", []):
			if str(d.kind) == kind and int(d.stage) == s and not heard.has(str(d.id)):
				return (d as Dictionary).duplicate()
	return {}


## The drop `person` (of `kind`) tells on `day` at the peak tier `peak_tier`, or {}: none when they told one today, when
## the data doesn't know their kind, or when there is nothing left at the open stages.
static func drop_for(state: Dictionary, cfg: Dictionary, person: String, kind: String, day: int, peak_tier: int) -> Dictionary:
	if cfg.is_empty() or not (cfg.get("kinds", {}) as Dictionary).has(kind):
		return {}
	var told: Dictionary = state.get("told", {})
	if told.has(person) and int(told[person]) == day:
		return {}
	return next_drop(cfg, kind, open_stage(peak_tier, cfg), state.get("heard", []))


## The state after `person` told `id` on `day`: the id heard (once), the person told today.
static func told(state: Dictionary, person: String, id: String, day: int) -> Dictionary:
	var heard: Array = (state.get("heard", []) as Array).duplicate()
	var by: Dictionary = (state.get("told", {}) as Dictionary).duplicate()
	if not heard.has(id):
		heard.append(id)
	by[person] = day
	return {"heard": heard, "told": by}


## The state as the save writes it.
static func for_save(state: Dictionary) -> Dictionary:
	return {"heard": (state.get("heard", []) as Array).duplicate(), "told": (state.get("told", {}) as Dictionary).duplicate()}


## A saved state read defensively: {state, warning}. No block (an older save): empty, no warning; a block that isn't an
## object: empty, a warning; an id that isn't text, is empty or is there twice, or a day that isn't a whole number from 1:
## dropped, a warning. An id no file knows stays (a later lines' file may know it).
static func from_save(raw) -> Dictionary:
	if raw == null:
		return {"state": empty(), "warning": ""}
	if not (raw is Dictionary):
		return {"state": empty(), "warning": "[TownTalk] load: the saved town_talk %s is not an object; empty" % [raw]}
	var s := empty()
	var bad := []
	var h = raw.get("heard", [])
	if h is Array:
		for id in h:
			if id is String and id != "" and not (s.heard as Array).has(id):
				(s.heard as Array).append(id)
			else:
				bad.append("heard %s" % [id])
	else:
		bad.append("heard %s" % [h])
	var t = raw.get("told", {})
	if t is Dictionary:
		for p in t:
			if p is String and p != "" and _whole(t[p]) and int(t[p]) >= 1:
				s.told[p] = int(t[p])
			else:
				bad.append("told %s: %s" % [p, t[p]])
	else:
		bad.append("told %s" % [t])
	var warning := "" if bad.is_empty() else "[TownTalk] load: dropped from the saved town_talk: %s" % [bad]
	return {"state": s, "warning": warning}


## A whole number: an int, or a float with nothing after the point (JSON gives floats).
static func _whole(v) -> bool:
	return v is int or (v is float and is_finite(v) and float(v) == floorf(v))
