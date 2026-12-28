extends "res://scripts/sprite_dialog.gd"


func _init() -> void:
	kind = "creature"


func _build_sets() -> void:
	sets = {"All animations": available, "Walk only": ["Walk"], "Movement": [], "Fight": [], "Behaviour": []}
	for clip in available:
		if clip in ["Idle", "Walk", "Run", "Jump", "Fly", "Swim", "Slither", "Trot", "Creep", "Sprint", "Land", "Glide", "Takeoff", "Touchdown", "Fold Wings"]:
			sets["Movement"].append(clip)
		elif clip in ["Roar", "Look Around", "Threaten", "Sniff", "Sleep", "Wake Up", "Sit", "Eat", "Drink", "Shake Off", "Celebrate"]:
			sets["Behaviour"].append(clip)
		else:
			sets["Fight"].append(clip)
