extends SceneTree
## Open the real studio windows. A wrapping caption used to collapse to one
## pixel in the grid, stretching its neighbouring field over hundreds of pixels.
const Studios := preload("res://scripts/studio_switcher.gd")
const Dialog := preload("res://scripts/sprite_dialog.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _settle() -> void:
	for i in 6:
		await process_frame


func _run() -> void:
	root.gui_embed_subwindows = true
	for path: String in Studios.STUDIOS:
		# The sea studio has no export dialog yet; its GLB and sprite export is the next slice.
		if path == Studios.SEA:
			continue
		root.size = Vector2i(1024,720)
		change_scene_to_file(path)
		await _settle()
		var studio := current_scene
		var dialog: Dialog
		match path:
			Studios.CREATURE:
				var tab: Button = studio.category_buttons.get("Files")
				_check(tab != null and tab.is_visible_in_tree(), "Creature export tab missing")
				if not tab:
					continue
				tab.pressed.emit()
				await _settle()
				_check(studio.export_button.is_visible_in_tree() and studio.animated_model.is_visible_in_tree(), "Creature export page hidden")
				_check(studio.pages["Export"].is_visible_in_tree(), "Creature export is not on the Files tab")
				studio.export_button.pressed.emit()
			Studios.MECH: studio._choose_export_path()
			Studios.ALIEN: studio._sprites()
			Studios.CHARACTER:
				studio._ui._open_sprites()
				dialog = studio._ui._sprite_dialog
		if not dialog:
			for window in studio.get_children():
				if window is Dialog:
					dialog = window
		await _settle()
		_check(dialog != null and dialog.visible, "No export dialog in " + path)
		if not dialog:
			continue
		# Headless popup_centered clamps the window to its 1x1 virtual
		# screen. Resize the host so the same reflow runs on every backend.
		root.size = Vector2i(1000,720)
		await _settle()
		_check(not dialog._custom.visible and not dialog._elevation.visible, "Unexpected custom fields")
		_layout(dialog, 2)
		dialog._size.select(dialog.SIZES.size())
		dialog._angle.select(3)
		dialog._describe()
		await _settle()
		_check(dialog._custom.visible and dialog._elevation.visible, "Missing custom fields")
		_layout(dialog, 2)
		root.size = Vector2i(375,640)
		await _settle()
		_layout(dialog, 1)
		dialog._scroll.ensure_control_visible(dialog._layers)
		await _settle()
		_check(dialog._scroll.get_global_rect().encloses(dialog._layers.get_global_rect()), "Can't scroll to layers")
		dialog._close()
		await _settle()
	print("Export dialog checks finished with %d failures" % failures)
	quit(int(failures > 0))


func _layout(dialog: Dialog, columns: int) -> void:
	var area := Rect2(Vector2.ZERO, Vector2(dialog.size))
	_check(dialog._settings.columns == columns, "Wrong column count in " + dialog.kind)
	for field in dialog._settings.get_children():
		if not field.visible:
			continue
		if field is Label:
			var font: Font = field.get_theme_font("font")
			var size: int = field.get_theme_font_size("font_size")
			var width := font.get_string_size(field.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
			_check(field.size.x >= width and field.size.y <= 48, "Wrapped or clipped caption " + field.text)
		else:
			_check(field.size.x > 160 and field.size.y <= 64, "Bad field size " + str(field.size))
		_check(field.get_global_rect().end.x <= area.end.x, "Horizontal overflow")
	for button in [dialog._action,dialog._back]:
		_check(area.encloses(button.get_global_rect()), "Action outside dialog")
