extends Node

# Novel Pattern 1: reveal-before-display — deaths written to codex before UI reveal
signal adventurer_died(adventurer_data: Dictionary)

# Story 17.1: a Tarot card was unlocked in play. Emitted once per card ever, by GameManager.unlock_tarot_card, AFTER
# codex.dat holds it (write before reveal: the reveal is cosmetic). Loads and New Game never emit it.
signal tarot_card_unlocked(card_id: String)
