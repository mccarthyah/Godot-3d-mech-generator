extends SceneTree
## Golden gate for the creature migration (Phase 3). Exports fixed designs and
## prints a SHA-256 for each GLB, so later slices can prove output is unchanged.
const Definition = preload("res://scripts/creature/definition.gd")
const Exporter = preload("res://scripts/creature/asset_export.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var exporter := Exporter.new()
	root.add_child(exporter)
	var cases: Array = []
	for preset in [0, 1, 2, 3]:
		var design := Definition.new()
		design.apply_preset(preset)
		cases.append(["preset%d" % preset, design.values.duplicate(true)])
	var random := Definition.new()
	random.randomize_design(7)
	cases.append(["random7", random.values.duplicate(true)])
	var failures := 0
	for case in cases:
		var name: String = case[0]
		var values: Dictionary = case[1]
		var static_clips: Array[String] = []
		var walk_clips: Array[String] = ["Idle", "Walk"]
		for variant in [["static", static_clips], ["clips", walk_clips]]:
			var path := "/tmp/creature_golden_%s_%s.glb" % [name, variant[0]]
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
			var clip_list: Array[String] = variant[1]
			var err := exporter.export_model(values, path, clip_list)
			var hash := ""
			if err == OK:
				hash = FileAccess.get_sha256(path)
			else:
				failures += 1
			print("CREATUREGOLD ", name, " ", variant[0], " err=", err, " sha=", hash)
	print("CREATUREGOLD failures=", failures)
	quit(0)
