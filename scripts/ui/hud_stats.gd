# hud_stats.gd - what the status bar says (hud_top_bar.gd), read from the game and kept up to date: the day and its clock,
# gold, beer, wood, the fire, the tax, the two reputations (Story 14.8: the tavern's and the guild's). Its own node since 2026-12-03 (Raphael: "the menu of the indoors
# should follow through onto the outside as well"): the hall (main_tavern.gd) and the town (exteriorworld.gd) each add
# one under their bar, so both show the same words. No class_name: loaded by path.
extends Node

const DAY_CLOCK_RULES := preload("res://scripts/game/day_clock_rules.gd")   # Story 3.7: the clock's words
const PAPER_STYLE := preload("res://scripts/ui/paper_style.gd")
## The fire's value by its level (2026-11-30: inks readable on the bar's dark glass).
const FIRE_COZY := Color(0.56, 0.86, 0.46)
const FIRE_WARM := Color(0.96, 0.84, 0.40)
const FIRE_CHILLY := Color(0.98, 0.60, 0.26)
const FIRE_COLD := Color(0.96, 0.38, 0.32)
const TAX_DUE := Color(0.96, 0.38, 0.32)   # the tax value when it falls due within a day (the fire's cold red)

var bar: Control = null   # hud_top_bar.gd (or a stand-in with set_stat()); the parent when none was given


func _ready() -> void:
	if bar == null:
		bar = get_parent() as Control
	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.beer_changed.connect(_on_beer_changed)
	GameManager.day_changed.connect(_on_day_changed)
	GameManager.firewood_changed.connect(_on_firewood_changed)
	GameManager.fireplace_fuel_changed.connect(_on_fuel_changed)
	GameManager.reputation_changed.connect(_on_reputation_changed)
	GameManager.guild_reputation_changed.connect(_on_guild_reputation_changed)   # Story 14.8
	GameManager.adventurer_roster_changed.connect(update_tax)
	EconomyBus.tax_paid.connect(_on_tax_event)
	EconomyBus.tax_overdue.connect(_on_tax_event)
	GameBus.day_clock_changed.connect(_on_clock)
	GameBus.day_phase_changed.connect(_on_clock)
	refresh()


## Every stat from the game as it is now.
func refresh() -> void:
	_on_gold_changed(GameManager.get_gold())
	_on_beer_changed(GameManager.get_beer())
	_on_day_changed(GameManager.get_day())
	_on_firewood_changed(GameManager.get_firewood_stock())
	_on_fuel_changed(GameManager.get_fireplace_fuel())
	_on_reputation_changed(GameManager.tavern_reputation)
	_on_guild_reputation_changed(GameManager.guild_reputation)


func _on_gold_changed(new_amount: int) -> void:
	bar.set_stat("gold", str(new_amount))


func _on_beer_changed(new_amount: int) -> void:
	bar.set_stat("beer", str(new_amount))


func _on_day_changed(new_day: int) -> void:
	bar.set_stat("day", str(new_day))
	update_clock()
	update_tax()


func _on_firewood_changed(new_amount: int) -> void:
	bar.set_stat("wood", "%d/%d" % [new_amount, GameManager.get_max_firewood_storage()])


## The fire's level, with its effect on comfort. Out before its first light of the day is a chore, not an alarm
## (2026-12-17, Raphael: "Soften the HUD line"; it goes out every night): "Out · light it" in the bar's ink.
func _on_fuel_changed(new_percentage: float) -> void:
	var fuel := int(new_percentage)
	if fuel >= 75:
		bar.set_stat("fire", "%d%% · Cozy, +tips" % fuel, FIRE_COZY)
	elif fuel >= 50:
		bar.set_stat("fire", "%d%% · Warm" % fuel, FIRE_WARM)
	elif fuel >= 25:
		bar.set_stat("fire", "%d%% · Chilly" % fuel, FIRE_CHILLY)
	elif fuel > 0:
		bar.set_stat("fire", "%d%% · Cold, no tips" % fuel, FIRE_COLD)
	elif GameManager.fire_lit_today:
		bar.set_stat("fire", "Out · no tips", FIRE_COLD)
	else:
		bar.set_stat("fire", "Out · light it")


## The tavern's reputation and its tier (Story 14.8: "Tavern 24 · Trusted").
func _on_reputation_changed(new_value: int) -> void:
	var tier: Dictionary = GameManager.get_reputation_tier()
	bar.set_stat("tavern", "%d · %s" % [new_value, str(tier.get("label", "Unknown"))])


## The guild's reputation and its tier, on the guild's ladder (Story 14.8: "Guild 11 · Respected").
func _on_guild_reputation_changed(new_value: int) -> void:
	var tier: Dictionary = GameManager.get_guild_reputation_tier()
	bar.set_stat("guild", "%d · %s" % [new_value, str(tier.get("label", "Unknown"))])


func _on_tax_event(_value) -> void:
	update_tax()


func _on_clock(_value) -> void:
	update_clock()


## The clock (Story 3.7, CL-11): "20:40 · Evening", in day_clock.display_step_minutes steps.
func update_clock() -> void:
	bar.set_stat("clock", DAY_CLOCK_RULES.hud_text(GameManager.day_clock_minutes, GameManager.day_clock_config()), PAPER_STYLE.GOLD)


## The tax: what's owed and on which day; red from the day before (and overdue in its grace days).
func update_tax() -> void:
	var amount := int(GameManager.current_tax_amount())
	var left := int(GameManager.tax_due_day) - int(GameManager.current_day)
	var when := "Day %d" % int(GameManager.tax_due_day)
	if left < 0 or int(GameManager.tax_grace_days) > 0:
		when = "overdue"
	elif left == 0:
		when = "today"
	elif left == 1:
		when = "tomorrow"
	bar.set_stat("tax", "%d · %s" % [amount, when], TAX_DUE if left <= 1 else PAPER_STYLE.CHRONICLE)
