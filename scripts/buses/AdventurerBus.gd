extends Node

signal adventurer_roster_changed
signal recruitment_pool_changed
signal mission_dispatched(adventurers: Array, mission: Dictionary, hex_id: String)
signal missions_resolved(reports: Array)
signal missions_changed
signal adventurer_hired(adventurer_data: Dictionary)
signal adventurer_died(adventurer_data: Dictionary)
## Story 28.2: somebody is ready again after a wound or a rest (from process_adventurer_recovery); from_status is what
## they recovered from (WOUNDED or RESTING).
signal adventurer_recovered(adventurer_data: Dictionary, from_status: int)
## Story 28.2: a party came back from a contract that went well (from _resolve_party_mission, on a success only).
signal party_returned_well(adventurers: Array, mission: Dictionary)
