# tarot_unlocks.gd — the Tarot cards' unlock rules (Story 17.1; DA-4, DA-5).
#
# One rule for "is this card unlocked": the deck's `unlock_trigger: "start"` cards, plus the ids codex.dat keeps in
# `tarot_unlocked` (written by SaveSystem.record_tarot_unlock, which only GameManager.unlock_tarot_card calls). The
# Codex's Tarot chapter (Story 18.2) and GameManager.is_tarot_unlocked both ask here, so every system reads one answer.
# A card's optional keys (unlock_trigger, unlock_event, codex_lore, class_gate, archetype, codex_secret,
# silhouette_class) are absent from the deck when unused: card_text reads one as text, "" when it is absent.
# Pure statics: the callers pass the deck and the codex. No class_name, no autoload names.
extends RefCounted


## A card's optional key as text: its value when it is a String, else "" (a missing key, a number, null, a list, a card
## that isn't a Dictionary). Every reader of an optional key goes through here.
static func card_text(card, key: String) -> String:
	if not (card is Dictionary):
		return ""
	var v = (card as Dictionary).get(key)
	return str(v) if v is String else ""


## The ids of the unlocked cards: the deck's "start" cards in deck order, then the codex's `tarot_unlocked` ids the deck
## knows (Strings only, each once). A `tarot_unlocked` that isn't a list counts as none, and the reason is appended to
## `warn`: each caller words and rate-limits its own warning (Story 14.6's resolve_config pattern).
static func unlocked_ids(deck: Array, codex: Dictionary, warn: Array = []) -> Array:
	var known := {}
	var out: Array = []
	for c in deck:
		if c is Dictionary:
			var id := str(c.get("id", ""))
			known[id] = true
			if card_text(c, "unlock_trigger") == "start" and not out.has(id):
				out.append(id)
	var extra = codex.get("tarot_unlocked", [])
	if not (extra is Array):
		warn.append("codex.dat tarot_unlocked is not a list; only the starting cards are revealed")
		extra = []
	for id in extra:
		if id is String and known.has(id) and not out.has(id):
			out.append(id)
	return out


## Whether a card is unlocked: a card of the deck that starts unlocked or that codex.dat holds. Never "" and never an
## id the deck doesn't know.
static func is_unlocked(card_id: String, deck: Array, codex: Dictionary, warn: Array = []) -> bool:
	return card_id != "" and unlocked_ids(deck, codex, warn).has(card_id)


## The first sentence of a text (Story 17.3: the reveal shows one line of a card's note): up to and including its first
## ". ", "! " or "? " (the stop kept, the space dropped), else the whole text.
static func first_sentence(text: String) -> String:
	var cut := -1
	for stop in [". ", "! ", "? "]:
		var at := text.find(stop)
		if at >= 0 and (cut < 0 or at < cut):
			cut = at
	return text.substr(0, cut + 1) if cut >= 0 else text


# === The triggers (Story 17.2; DA-7 to DA-9) ===
# A card's `unlock_trigger` says what unlocks it in play: "first_death" (the first death the codex sees while the card
# is locked) or "missions:N" (one adventurer's N-th completed contract, checked at "N or more" so a missed event catches
# up at their next success). "start" cards are unlocked from the first run. "patrons:N", "run_end" and
# "class_hired:<Class>" are reserved: they parse as deferred and never fire.

## What an unlock says on the card's Codex page ("First revealed when <adventurer> <event>.") when the card has no
## `unlock_event` of its own, per trigger type. "{n}" is the trigger's number. DRAFT.
const DEFAULT_EVENTS := {"first_death": "did not come back", "missions": "completed {n} contracts for the guild"}


## A card's unlock_trigger, parsed: {type: "start"}, {type: "first_death"}, {type: "missions", n: N} (N a whole number,
## 1 or more), {type: "none"} for "", {type: "deferred"} for a trigger that isn't built yet, {type: "invalid"} for
## anything else (a number, "missions:0", "First_Death").
static func parse_trigger(text) -> Dictionary:
	if not (text is String):
		return {"type": "invalid"}
	if text == "":
		return {"type": "none"}
	if text == "start" or text == "first_death":
		return {"type": text}
	if text == "run_end":
		return {"type": "deferred"}
	var parts: PackedStringArray = (text as String).split(":")
	if parts.size() != 2 or parts[1] == "":
		return {"type": "invalid"}
	var count := int(parts[1]) if str(int(parts[1])) == parts[1] else 0   # digits only: no sign, no space, no fraction
	if parts[0] == "missions" and count >= 1:
		return {"type": "missions", "n": count}
	if (parts[0] == "patrons" and count >= 1) or parts[0] == "class_hired":
		return {"type": "deferred"}
	return {"type": "invalid"}


## The locked cards an event unlocks (pure), in deck order: [{id, context}]. `event` is {kind, adventurer, day, run}
## and, for a "mission_success", missions_completed (that adventurer's count). Kind "death" matches a `first_death`
## card; "mission_success" matches a `missions:N` card once the count is N or more. A card already unlocked, a start
## card, a card without a trigger and a deferred or invalid trigger never match. `context` is what the card's Codex page
## keeps: {adventurer, event, trigger, day, run}; its adventurer and event are never empty (the page's line needs both).
static func cards_for_event(deck: Array, codex: Dictionary, event: Dictionary) -> Array:
	var out: Array = []
	var unlocked := unlocked_ids(deck, codex)
	var kind := str(event.get("kind", ""))
	var who = event.get("adventurer")
	for card in deck:
		if not (card is Dictionary) or str(card.get("id", "")) == "" or unlocked.has(str(card.get("id", ""))):
			continue
		var text := card_text(card, "unlock_trigger")
		var trigger := parse_trigger(text)
		var n := int(trigger.get("n", 0))
		var hit := false
		if trigger.type == "first_death":
			hit = kind == "death"
		elif trigger.type == "missions":
			hit = kind == "mission_success" and _event_int(event, "missions_completed") >= n
		if not hit:
			continue
		var phrase := card_text(card, "unlock_event")
		if phrase == "":
			phrase = str(DEFAULT_EVENTS.get(trigger.type, ""))
		out.append({"id": str(card.get("id", "")), "context": {
			"adventurer": str(who) if who is String and who != "" else "someone",
			"event": phrase.replace("{n}", str(n)),
			"trigger": text,
			"day": _event_int(event, "day"),
			"run": _event_int(event, "run"),
		}})
	return out


static func _event_int(event: Dictionary, key: String) -> int:
	var v = event.get(key)
	return int(v) if (v is int or v is float) else 0
