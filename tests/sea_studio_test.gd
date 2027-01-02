extends SceneTree
## Sea Creature Studio: the tab opens, its controls rebuild the model, and undo works.
const Switcher = preload("res://scripts/studio_switcher.gd")
const Design = preload("res://scripts/sea/sea_design.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	_check(Switcher.STUDIOS.has(Switcher.SEA), "The studio switcher should list the sea studio")
	var studio: Node3D = preload("res://scenes/sea_studio.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	_check(studio.model != null and studio.model.get_child_count() > 0, "The studio should build a creature on open")

	studio._edit(1, "plan")
	_check(studio.values.plan == 1 and studio.model.v.plan == 1, "Plan should rebuild as jellyfish")
	studio._edit("Bioluminescent", "style")
	_check(studio.values.style == "Bioluminescent", "Style should change")
	studio._edit(1.2, "stretch")
	_check(is_equal_approx(studio.values.stretch, 1.2), "Length slider value should apply")
	studio._undo(false)
	_check(is_equal_approx(studio.values.stretch, Design.DEFAULT.stretch) and studio.values.style == "Bioluminescent",
		"Undo should step back one change")
	studio._undo(false)
	_check(studio.values.style == "Stylised", "Undo should step back to the previous style")
	studio._undo(true)
	_check(studio.values.style == "Bioluminescent", "Redo should reapply the style")

	studio._zoom(0.01)
	_check(is_equal_approx(studio.distance, studio.ZOOM_RANGE.y), "Zooming out should reach the far limit")
	studio._zoom(100.0)
	_check(is_equal_approx(studio.distance, studio.ZOOM_RANGE.x), "Zooming in should reach the near limit")
	studio._randomize()
	_check(studio.values.seed >= 0, "Randomize should record a seed")
	studio.seed_input.text = "7"
	studio._replay()
	_check(studio.values.seed == 7 and studio.values.plan == Design.generate(7).plan,
		"Replay should rebuild the creature for seed 7")

	print("Sea studio checks: %d failures" % failures)
	quit(failures)

