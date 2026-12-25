# exteriorworld.gd
# Main script for ExteriorWorld scene
extends Node3D

const HUD_BAR := preload("res://scripts/ui/hud_top_bar.gd")     # 2026-12-03: the hall's status bar, outside too
const HUD_STATS := preload("res://scripts/ui/hud_stats.gd")

var status_bar: PanelContainer


## Story 3.7 (K-19): time passes outside too: the exterior is a day scene, so the day clock runs here.
func _enter_tree() -> void:
	add_to_group("day_clock_scene")


## 2026-12-03 (Raphael: "the menu of the indoors should follow through onto the outside as well ... data daty gold beers
## etc"): the hall's status bar at the bottom, with the same numbers. No Ledger button: the Ledger is the hall's. It
## replaces Story 3.7's corner clock.
func _add_status_bar() -> void:
	var ui := CanvasLayer.new()
	ui.name = "GameUI"
	add_child(ui)
	status_bar = HUD_BAR.new()
	status_bar.name = "TopStatsBar"
	status_bar.with_ledger = false
	ui.add_child(status_bar)
	status_bar.place_bottom()
	var stats := HUD_STATS.new()
	stats.name = "HudStats"
	status_bar.add_child(stats)


func _process(_delta: float) -> void:
	if status_bar:
		status_bar.visible = not GameManager.game_over_active   # as in the hall: the fall screen owns the screen


func _ready() -> void:
	var zui_script = preload("res://scripts/game/ZonePromptUI.gd")
	var zui = zui_script.new()
	add_child(zui)
	_add_status_bar()
	# Story 11.3: the pause menu outside (Esc): Save, Load, Save & Exit... as in the hall. It builds its own buttons
	# and pauses the tree while open.
	var pause_menu = CanvasLayer.new()
	pause_menu.name = "PauseMenu"
	pause_menu.set_script(preload("res://scripts/menus/pause_menu.gd"))
	pause_menu.handles_escape = true
	add_child(pause_menu)
	# the exterior look (scripts/world/exterior_look.gd; brainstorm 2026-11-03: Raphael's Octopath shot): always there,
	# it reads game_config "exterior_look" (true when absent) itself, so dev key 5 can turn it on when the config is off
	var look: Node = preload("res://scripts/world/exterior_look.gd").new()
	look.name = "ExteriorLook"
	add_child(look)
	add_child(preload("res://scripts/world/town_chats.gd").new())   # 2026-12-25: two of the townsfolk talking to each other

	await get_tree().process_frame
	
	# Check if player exists
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		print("ExteriorWorld: Player found at ", players[0].global_position)
	else:
		print("ExteriorWorld: Waiting for PlayerManager to add player...")
	
	print("ExteriorWorld: Ready")
