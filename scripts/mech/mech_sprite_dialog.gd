extends "res://scripts/sprite_dialog.gd"


func _init() -> void:
	kind = "mech"


func _build_sets() -> void:
	sets = {"All animations": available, "Movement": [], "Battle": []}
	for clip in available:
		if clip in ["Idle", "Walk", "Jump", "Duck", "Walk and Shoot"]:
			sets["Movement"].append(clip)
		elif clip == Baker.Actor.Robot.Conversion.CLIP:
			sets["Transformation"] = [clip]
		elif clip in ["Punch", "Shoot"]:
			sets["Battle"].append(clip)
