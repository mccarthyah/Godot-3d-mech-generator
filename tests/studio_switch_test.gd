extends SceneTree
## godot --headless --path . --script res://tests/studio_switch_test.gd

const Switcher := preload("res://scripts/studio_switcher.gd")
var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _settle() -> void:
	for i in 4:
		await process_frame


## Choose a studio through its menu, as a player would.
func _open(menu: Switcher, scene: String) -> Node:
	var index := Switcher.STUDIOS.keys().find(scene)
	menu.select(index)
	menu.item_selected.emit(index)
	await _settle()
	_check(current_scene != null and current_scene.scene_file_path == scene, "Did not open " + scene)
	_check(root.get_child_count() == 1, "The previous studio is still running")
	return current_scene


func _run() -> void:
	_check(change_scene_to_file(Switcher.MECH) == OK, "Mech Studio")
	await _settle()
	var mech := current_scene
	_check(mech.history.is_empty(), "First visit has undo history")
	mech.heading.item_selected.emit(0)
	await _settle()
	_check(current_scene == mech, "Choosing the open studio reloaded it")
	mech.params.apply_preset(4)
	mech._sync_controls()
	var preset: Dictionary = mech.params.to_dict()
	# Leave before the queued slider rebuild has run.
	mech.controls.height.value = 0.95
	var edited: Dictionary = mech.params.to_dict()

	var character := await _open(mech.heading, Switcher.CHARACTER)
	var ui: CreatorUI = character._ui
	_check(ui._history.is_empty(), "Character starts with undo history")
	ui._cycle("body_style", 1)
	ui._soldier_kit("siege")
	ui._cycle("hat", 3)
	ui._sliders.build.value = 0.9
	var look := ui.get_params().to_dict()

	var scale := [root.content_scale_mode, root.content_scale_size, root.content_scale_factor]
	var creature := await _open(ui.switcher, Switcher.CREATURE)
	_check(creature.history.is_empty(), "Creature starts with undo history")
	creature.design.apply_preset(9)
	creature._sync_controls()
	var beast: Dictionary = creature.design.values.duplicate(true)
	# High-density browsers scale the window for this studio only.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_factor = 2.0

	mech = await _open(creature.heading, Switcher.MECH)
	_check([root.content_scale_mode, root.content_scale_size, root.content_scale_factor] == scale, "Window scale leaked")
	_check(mech.params.to_dict() == edited, "Mech design lost")
	_check(is_equal_approx(mech.controls.height.value, 0.95), "Mech controls out of date")
	var steps: int = mech.history.size()
	mech._refresh()
	_check(mech.history.size() == steps, "Returning added an undo step")
	mech._restore_history(false)
	_check(mech.params.to_dict() == preset and mech.future.size() == 1, "Mech undo lost")

	character = await _open(mech.heading, Switcher.CHARACTER)
	ui = character._ui
	_check(ui.get_params().to_dict() == look, "Character lost")
	_check(character._character.get_params().hat == look.hat, "Avatar out of date")
	_check(ui._history.size() == 4 and not ui._undo_buttons[0].disabled, "Character undo lost")
	ui._step_history(false)
	ui._step_history(false)
	_check(ui.get_params().is_natural() and ui.get_params().armor == "siege", "Soldier kit lost")
	ui._step_history(false)
	_check(ui.get_params().is_natural() and ui.get_params().armor == "none", "Kit undo changed body")
	ui._step_history(false)
	_check(ui.get_params().to_dict() == CharacterParams.new().to_dict(), "Character undo")

	creature = await _open(ui.switcher, Switcher.CREATURE)
	_check(creature.design.values == beast and creature.history.size() == 1, "Creature lost")
	var alien := await _open(creature.heading, Switcher.ALIEN)
	alien.forms[3].pressed.emit()
	alien._randomize(true)
	var roll: Dictionary = alien.values.duplicate(true)
	_check(roll.form == 3 and roll.seed >= 0, "Vary changed body plan")
	alien.controls.mass.value = 0.84 if roll.mass != 0.84 else 1.21
	var custom: Dictionary = alien.values.duplicate(true)
	_check(custom.seed == -1, "Edited alien kept seed")
	mech = await _open(alien.heading, Switcher.MECH)
	alien = await _open(mech.heading, Switcher.ALIEN)
	_check(alien.values == custom and alien.model.form == 3, "Alien design lost")
	alien.undo_button.pressed.emit()
	_check(alien.values == roll, "Alien undo lost")
	alien.redo_button.pressed.emit()
	_check(alien.values == custom, "Alien redo lost")
	alien.seed_input.text = str(roll.seed)
	alien._replay()
	_check(alien.values == roll, "Alien seed replay")
	alien.compare.button_pressed = true
	await _settle()
	_check(alien.soldier.visible and alien.soldier.get_params().is_natural(), "Soldier comparison")
	print("Studio switch checks: %d failures" % failures)
	quit(int(failures > 0))
