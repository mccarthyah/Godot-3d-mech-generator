extends SceneTree
## godot --headless --path . --script res://tests/mobile_layout_test.gd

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


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event)


func _move(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	root.push_input(event)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	for scene: String in Switcher.STUDIOS:
		change_scene_to_file(scene)
		await _settle()
		_check_pinch(current_scene, scene)
	change_scene_to_file(Switcher.CHARACTER)
	await _settle()
	await _check_portrait(current_scene)
	print("Mobile layout checks: %d failures" % failures)
	quit(int(failures > 0))


## Clear preview space between the panel and the animation list.
func _check_pinch(studio: Node, scene: String) -> void:
	var view: Node = studio._camera if scene == Switcher.CHARACTER else studio
	var pinch: Node = view._pinch if scene == Switcher.CHARACTER else view.pinch
	var start: float = view.distance
	var angles := Vector2(view.yaw, view.pitch)
	var a := Vector2(600, 300)
	_touch(0, a, true)
	_move(0, a + Vector2(5, 0))
	_check(view.distance == start and not pinch.busy, "One finger zoomed " + scene)
	_move(0, a)
	_touch(1, a + Vector2(100, 0), true)
	_check(pinch.busy, "Second finger ignored in " + scene)
	_move(1, a + Vector2(125, 0))
	_check(is_equal_approx(view.distance, start / 1.25), "Pinch out did not zoom in " + scene)
	_move(1, a + Vector2(100, 0))
	_check(is_equal_approx(view.distance, start), "Pinch in did not zoom out " + scene)
	_move(1, a + Vector2(2, 0))
	# The sea studio zooms out further than the others, so its far limit is 25.
	var far_limit := 25.0 if scene == "res://scenes/sea_studio.tscn" else 10.0
	_check(view.distance > start and view.distance <= far_limit, "Zoom limit in " + scene)
	_check(Vector2(view.yaw, view.pitch) == angles, "Pinch turned the view in " + scene)
	_touch(0, a, false)
	_check(pinch.busy, "The remaining finger can orbit in " + scene)
	_touch(1, a, false)
	_check(not pinch.busy, "Pinch never ended in " + scene)
	# Fingers on the panel belong to its controls.
	var before: float = view.distance
	_touch(0, Vector2(100, 300), true)
	_touch(1, Vector2(200, 300), true)
	_move(1, Vector2(260, 300))
	_check(view.distance == before, "Pinch on the panel zoomed " + scene)
	_touch(0, Vector2(100, 300), false)
	_touch(1, Vector2(260, 300), false)


func _check_portrait(scene: Node) -> void:
	var ui: CreatorUI = scene._ui
	var camera: CameraController = scene._camera
	var lens: Camera3D = camera.get_node("Camera")
	ui._cycle("hat", 5)
	var look := ui.get_params().to_dict()
	var desktop := [ui._panel.get_rect(), lens.position, lens.h_offset, lens.v_offset]
	root.size = Vector2i(500, 1000)
	ui._apply_layout(true)
	await _settle()
	var sheet := ui._panel.get_rect()
	_check(sheet.position.y >= 499 and sheet.end.x <= 500 and sheet.end.y <= 1000, "Sheet covers the preview")
	_check(sheet.size.x > 480, "Sheet is not full width")
	for control: Control in ui.get_children():
		_check(control == ui._panel or not control.is_visible_in_tree(), "%s floats over the preview" % control.name)
	_check(lens.h_offset == 0.0, "Preview is off centre")
	for tab: String in CreatorUI.TABS:
		ui._tab_buttons[tab].pressed.emit()
		await process_frame
		_check(ui._face_scroll.visible == (tab == "Face"), "Wrong page for " + tab)
		_check(ui._options.body_style.button.is_visible_in_tree() == (tab == "Body"), "Body style tab")
		_check(ui._options.armor.button.is_visible_in_tree() == (tab == "Wardrobe"), "Armor tab")
		var scroll := ui._face_scroll if tab == "Face" else ui._main_scroll
		_check(scroll.get_child(0).get_combined_minimum_size().x <= scroll.size.x, tab + " is cut off")
		_check((camera._view == CameraController.View.FACE) == (tab == "Face"), "Wrong view for " + tab)
	ui._tab_buttons.Motion.pressed.emit()
	ui.feet_view_requested.emit()
	_check(ui._pages.Motion.visible, "A view button left the Motion tab")
	ui.reset_view_requested.emit()
	await _check_framing(ui, lens)
	ui._undo_buttons[0].pressed.emit()
	while not ui._history.is_empty():
		ui._undo_buttons[0].pressed.emit()
	_check(ui.get_params().to_dict() == CharacterParams.new().to_dict(), "Undo in portrait")
	ui._cycle("hat", 5)

	root.size = Vector2i(1280, 800)
	ui._apply_layout(false)
	await _settle()
	_check(ui.get_params().to_dict() == look, "Rotating changed the character")
	_check(ui._panel.get_rect().is_equal_approx(desktop[0]), "Side panel moved")
	_check(lens.position.is_equal_approx(desktop[1]) and lens.h_offset == desktop[2] and lens.v_offset == desktop[3], "Desktop view moved")
	_check(ui._motion_scroll.is_visible_in_tree() and ui._motion_list.is_visible_in_tree() and ui._views.get_parent() == ui, "Side controls missing")
	_check(ui._options.body_style.button.is_visible_in_tree(), "Desktop body style missing")
	_check(ui._header.get_child(0) == ui.switcher and ui._header.visible, "Header order")


## Head, hat and feet stay between the top of the screen and the sheet.
func _check_framing(ui: CreatorUI, lens: Camera3D) -> void:
	for style in ["stylized", "natural"]:
		await _check_body_framing(ui, lens, style)


func _check_body_framing(ui: CreatorUI, lens: Camera3D, style: String) -> void:
	for height: float in [1.45, 2.05]:
		var p := CharacterParams.new()
		p.body_style = style
		p.height = height
		p.hat = "wizard"
		ui.set_params(p)
		await _settle()
		var crown := height * (1.0 + CharacterParams.Wardrobe.clearance(p.hat) * p.head_radius())
		var top := lens.unproject_position(Vector3(0, crown, 0))
		var feet := lens.unproject_position(Vector3.ZERO)
		_check(top.y > 0 and feet.y < 500, "Cropped at %.2f m: %s %s" % [height, top, feet])
		_check(absf(top.x - 250) < 2.0 and feet.y - top.y > 300, "Badly framed at %.2f m" % height)
