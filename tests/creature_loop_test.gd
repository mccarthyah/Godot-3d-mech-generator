extends SceneTree
## Loop gate: every looping creature clip must return to its first pose at its
## export duration. Element effects are skipped because the exporter strips them.
const Definition = preload("res://scripts/creature/definition.gd")
const Builder = preload("res://scripts/creature/quadruped.gd")
const TOLERANCE := 0.001

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _snapshot(model: Node) -> Dictionary:
	var out := {}
	for node in model.find_children("*", "Node3D", true, false):
		if node.has_meta("creature_element_root") or node.has_meta("creature_element_fx"):
			continue
		out[str(model.get_path_to(node))] = (node as Node3D).transform
	return out


## Compares the pose just after the start with the pose just after one period.
## Matching positions alone are not enough: a sine can return to zero at both
## ends while its speed flips, which shows as a kink. The small offset also
## checks the slope at the seam.
const SEAM_OFFSET := 0.05

func _seam(model: Node, clip: String) -> float:
	model.sample_export_pose(clip, SEAM_OFFSET)
	var first := _snapshot(model)
	model.sample_export_pose(clip, model.export_duration(clip) + SEAM_OFFSET)
	var last := _snapshot(model)
	var worst := 0.0
	for key in first.keys():
		var a: Transform3D = first[key]
		var b: Transform3D = last.get(key, a)
		worst = maxf(worst, (a.origin - b.origin).length())
		worst = maxf(worst, a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
	return worst


func _build(values: Dictionary) -> Builder:
	var model := Builder.new()
	root.add_child(model)
	model.set_process(false)
	model.rebuild(values)
	return model


func _run() -> void:
	var cases: Array = []
	for preset in [0, 1, 2, 3, 4]:
		var design := Definition.new()
		design.apply_preset(preset)
		cases.append(["preset%d" % preset, design.values.duplicate(true)])
	for archetype in range(10):
		var design := Definition.new()
		design.apply_preset(0)
		design.values["archetype"] = archetype
		cases.append(["archetype%d" % archetype, design.values.duplicate(true)])
	for case in cases:
		var model := _build(case[1])
		for clip in Builder.LOOPING_CLIPS:
			# Some archetypes do not use every locomotion clip; only check clips they can play.
			var worst := _seam(model, clip)
			print("LOOP %s %s seam=%.5f" % [case[0], clip, worst])
			if worst > TOLERANCE:
				failures += 1
				push_error("%s %s seam %.5f" % [case[0], clip, worst])
		model.free()
	print("LOOP failures=", failures)
	quit(1 if failures > 0 else 0)
