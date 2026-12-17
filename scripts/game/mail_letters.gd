extends RefCounted
## The mail's letters (2026-11-30, the hall's HUD): what each event says when it lands in the Mailbox and when it is
## opened. Pure builders, no state. Every word is DRAFT (Raphael rewrites).
##
## A letter is a Dictionary:
##   kind  "contract" (drawn as the map board's rolled scroll, its seal in the danger's colour) or "letter" (an envelope)
##   tone  "threat" (red wax), "good" (gold) or "info" (brown); a contract's colour is its danger
##   danger  1..5 for a contract
##   cap, what, sub   the label beside the icon: a small caption, the line, an optional grey note
##   kind_line, title, from, body   the opened sheet's head and text
##   terms   [[label, value], ...] ruled terms under the text
##   contracts   [{"name", "danger", "pay", "days"}, ...] for a posting of several contracts
##   action  "map" (a "Show on the map" button) or ""
##   topic   what it is news of (2026-12-17): the Mailbox keeps one letter per topic, the newest ("tax", "board",
##           "guild_tier", "tavern_tier", "staff:<name>"); a rumour's contract and a town's leads have none

const DANGER_TEXT := {1: "Easy", 2: "Low Risk", 3: "Moderate", 4: "Dangerous", 5: "Extreme"}


static func danger_text(d: int) -> String:
	return str(DANGER_TEXT.get(clampi(d, 1, 5), "Unknown"))


static func pay_text(mission: Dictionary) -> String:
	var r = mission.get("reward_range", null)
	if r is Array and r.size() >= 2:
		return "%d–%d gold" % [int(r[0]), int(r[1])]
	if mission.has("reward"):
		return "%d gold" % int(mission.get("reward", 0))
	return "—"


static func days_text(mission: Dictionary) -> String:
	var d := int(mission.get("duration_days", mission.get("duration", 1)))
	return "%d day%s" % [d, "" if d == 1 else "s"]


static func hands_text(mission: Dictionary) -> String:
	var n := int(mission.get("required_adventurers", 1))
	return "%d adventurer%s" % [n, "" if n == 1 else "s"]


## The board's fresh contracts as one letter (a posting of six is one letter, not six). `day`: the posting's day.
static func contracts_posted(missions: Array, day: int) -> Dictionary:
	var top := 1
	var rows: Array = []
	for m in missions:
		if not (m is Dictionary):
			continue
		var d := clampi(int(m.get("danger", 1)), 1, 5)
		top = maxi(top, d)
		rows.append({"name": str(m.get("name", "?")), "danger": d, "pay": pay_text(m), "days": days_text(m)})
	return {
		"kind": "contract", "tone": "info", "danger": top,
		"cap": "New contracts", "what": "%d on the board" % rows.size(), "sub": "",
		"kind_line": "Contracts · the guild board", "title": "New contracts on the board",
		"from": "Posted on the morning of Day %d" % day,
		"body": "Fresh work, pinned at the guild board. Each one waits on the map until someone takes it.",
		"terms": [], "contracts": rows, "action": "map", "topic": "board",
	}


## One contract that came from something overheard (PatronSpawner's rumour contracts).
static func rumour_contract(mission: Dictionary) -> Dictionary:
	var d := clampi(int(mission.get("danger", 1)), 1, 5)
	return {
		"kind": "contract", "tone": "info", "danger": d,
		"cap": "New contract", "what": str(mission.get("name", "?")), "sub": "from a rumour",
		"kind_line": "Contract · from a rumour", "title": str(mission.get("name", "?")),
		"from": "Spurred by what you overheard at the bar",
		"body": str(mission.get("description", "")),
		"terms": [["Pay", pay_text(mission)], ["Danger", danger_text(d)], ["Away", days_text(mission)], ["Hands", hands_text(mission)]],
		"contracts": [], "action": "map",
	}


## Listen for work (2026-11-30): what an adventurer heard in a town's taverns, the leads it brought (contracts near the
## town, on the map until `until_day`).
static func leads_heard(who: String, place: String, missions: Array, until_day: int) -> Dictionary:
	var top := 1
	var rows: Array = []
	for m in missions:
		if not (m is Dictionary):
			continue
		var d := clampi(int(m.get("danger", 1)), 1, 5)
		top = maxi(top, d)
		rows.append({"name": str(m.get("name", "?")), "danger": d, "pay": pay_text(m), "days": days_text(m)})
	return {
		"kind": "contract", "tone": "info", "danger": top,
		"cap": "Leads", "what": "%d from %s" % [rows.size(), place], "sub": "",
		"kind_line": "Leads · heard in %s" % place, "title": "What %s heard in %s" % [who, place],
		"from": "%s, back from a night in the taverns of %s" % [who, place],
		"body": "Work people talked about over their cups. Each lead waits on the map near %s until day %d." % [place, until_day],
		"terms": [], "contracts": rows, "action": "map",
	}


static func tax_warning(days_left: int, amount: int, due_day: int, gold_now: int) -> Dictionary:
	var when := "tomorrow" if days_left == 1 else "in %d days" % days_left
	return {
		"kind": "letter", "tone": "threat",
		"cap": "Tax", "what": "%d gold due %s" % [amount, when], "sub": "",
		"kind_line": "Notice · from the crown", "title": "Tax due %s" % when,
		"from": "Sealed by the crown's collector",
		"body": "By order of the crown, the guild owes its tax on Day %d, at nightfall." % due_day,
		"terms": [["Owed", "%d gold" % amount], ["You hold", "%d gold" % gold_now], ["If unpaid", "Grace days, then the guild is seized"]],
		"contracts": [], "action": "", "topic": "tax",
	}


static func tax_paid(amount: int, next_due_day: int) -> Dictionary:
	return {
		"kind": "letter", "tone": "info",
		"cap": "Tax", "what": "%d gold paid" % amount, "sub": "",
		"kind_line": "Receipt · from the crown", "title": "Tax paid",
		"from": "Signed by the crown's collector",
		"body": "The collector took %d gold. The next tax falls due on Day %d." % [amount, next_due_day],
		"terms": [], "contracts": [], "action": "", "topic": "tax",
	}


static func tax_overdue(days_remaining: int) -> Dictionary:
	var left := "%d day%s" % [days_remaining, "" if days_remaining == 1 else "s"]
	return {
		"kind": "letter", "tone": "threat",
		"cap": "Tax", "what": "Overdue · %s left" % left, "sub": "",
		"kind_line": "Notice · from the crown", "title": "Tax overdue",
		"from": "Sealed by the crown's collector",
		"body": "The guild has not paid its tax. In %s the crown seizes the guild." % left,
		"terms": [], "contracts": [], "action": "", "topic": "tax",
	}


static func reputation_tier(tier: String) -> Dictionary:
	return {
		"kind": "letter", "tone": "good",
		"cap": "Reputation", "what": "The guild is now %s" % tier, "sub": "",
		"kind_line": "Word of the guild", "title": "The guild is now %s" % tier,
		"from": "What they say in town",
		"body": "Word of the guild has spread. Better recruits will knock, and new work opens at the board.",
		"terms": [], "contracts": [], "action": "", "topic": "guild_tier",
	}


## Story 14.8: the tavern's tier reached (the guild's is reputation_tier above). DRAFT.
static func tavern_tier(tier: String) -> Dictionary:
	return {
		"kind": "letter", "tone": "good",
		"cap": "Tavern", "what": "The tavern is now %s" % tier, "sub": "",
		"kind_line": "Word of the hall", "title": "The tavern is now %s" % tier,
		"from": "What they say in town",
		"body": "Word of the hall has spread. Patrons tip better.",
		"terms": [], "contracts": [], "action": "", "topic": "tavern_tier",
	}


static func staff_unpaid(staff_name: String, sentence: String) -> Dictionary:
	return {
		"kind": "letter", "tone": "threat",
		"cap": "Staff", "what": "%s went unpaid" % staff_name, "sub": "",
		"kind_line": "Letter · from your staff", "title": "%s went unpaid" % staff_name,
		"from": "Left on the bar this morning",
		"body": sentence,
		"terms": [], "contracts": [], "action": "", "topic": "staff:%s" % staff_name,
	}


static func staff_back(staff_name: String) -> Dictionary:
	return {
		"kind": "letter", "tone": "info",
		"cap": "Staff", "what": "%s is back to work" % staff_name, "sub": "",
		"kind_line": "Letter · from your staff", "title": "%s is back to work" % staff_name,
		"from": "Left on the bar this morning",
		"body": "Paid in full, %s is back at work." % staff_name,
		"terms": [], "contracts": [], "action": "", "topic": "staff:%s" % staff_name,
	}
