# hall_yard.gd — the yard outside the guild hall's front door (scenes/game/HallYard.tscn, built by
# tools/tavern/gen_hall_yard.py): grass and a cobbled path with the town's own ground materials, and the town kit's tints on
# its plants, so the ground outside the hall's door is the ground outside the tavern's. Its lamp is one of the hall's
# tavern_candle lights and its daylight one of its tavern_window lights: TavernLighting drives both by mood and phase.
# Loaded by path: no class_name.
extends Node3D

const EXTERIOR_LOOK := preload("res://scripts/world/exterior_look.gd")


func _ready() -> void:
	for mi in $Ground.find_children("*", "MeshInstance3D", true, false):
		var mat := EXTERIOR_LOOK.ground_material(mi.name)
		if mat:
			(mi as MeshInstance3D).material_override = mat
	EXTERIOR_LOOK.apply_kit(self, true, {})
