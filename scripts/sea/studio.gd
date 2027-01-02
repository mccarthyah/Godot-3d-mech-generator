extends Node3D
## Sea Creature Studio: pick a body plan, a style and proportions, then orbit the result.
const Sea = preload("res://scripts/sea/sea_creature.gd")
const Design = preload("res://scripts/sea/sea_design.gd")
const Switcher = preload("res://scripts/studio_switcher.gd")
const StudioKit = preload("res://scripts/common/studio_kit.gd")
const Pinch = preload("res://scripts/pinch_zoom.gd")
const ACCENT := Color("5ffbf1")

var values: Dictionary = Design.DEFAULT.duplicate(true)
var history: Array = []
var future: Array = []
var model: Sea
var camera := Camera3D.new()
var pinch := Pinch.new()
var yaw := 0.6
var pitch := 0.2
var distance := 5.0
## Closest and farthest camera distances. The far end lets the whole aquarium-sized model fit.
const ZOOM_RANGE := Vector2(1.0, 25.0)
var dragging := false
var bounds := AABB()
var panel := PanelContainer.new()
var heading := Switcher.new()
var plan_buttons: Array[Button] = []
var style_buttons := {}
var sliders := {}
var seed_input := LineEdit.new()
var undo_button: Button
var redo_button: Button
var size_label := Label.new()
var message := Label.new()
var portrait := false


func _ready() -> void:
	var session: Dictionary = Switcher.sessions.get(Switcher.SEA, {})
	if not session.is_empty():
		values = session.values
		history = session.history
		future = session.future
	_stage()
	add_child(camera)
	camera.fov = 34
	camera.current = true
	add_child(pinch)
	pinch.zoomed.connect(_zoom)
	_build_ui()
	_sync()
	_rebuild()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _session() -> Dictionary:
	return {"values": values.duplicate(true), "history": history, "future": future}


func _stage() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4e6f0")
	env.ambient_light_energy = 0.45
	world.environment = env
	add_child(world)
	var layer := CanvasLayer.new()
	layer.layer = -4
	add_child(layer)
	var backdrop := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.width = 960
	gradient.height = 680
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.4)
	gradient.fill_to = Vector2(1.2, 0.95)
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("1b4d63"), Color("06131d")])
	backdrop.texture = gradient
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light(Vector3(-3, 5, 4), Color("fff4e0"), 1.0)
	_light(Vector3(4, 2, 2), Color("bfe9ff"), 0.45)
	_light(Vector3(1, 3, -5), Color("5ffbf1"), 0.8)


func _light(pos: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	add_child(light)
	light.position = pos
	light.look_at(Vector3.ZERO)


func _rebuild() -> void:
	if model:
		remove_child(model)
		model.queue_free()
	model = Sea.new()
	model.name = "SeaCreature"
	add_child(model)
	model.build(values)
	bounds = AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(mesh.global_transform * mesh.get_aabb())
	size_label.text = "%s   /   %.2f m long" % [Design.PLANS[values.plan], bounds.size.z]
	_frame()


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	portrait = vp.y > vp.x
	if portrait:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.offset_left = 6
		panel.offset_right = -6
		panel.offset_top = -vp.y * 0.5
		panel.offset_bottom = -6
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		panel.offset_left = 12
		panel.offset_top = 12
		panel.offset_bottom = -12
		panel.offset_right = minf(405, vp.x * 0.43)
	_frame.call_deferred()


func _frame() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var focus := bounds.get_center()
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var radius := maxf(bounds.size.length() * 0.62, 1.2) * distance / 5.0
	camera.position = focus + offset * radius
	camera.look_at(focus)
	# Keep the creature clear of the panel.
	var fraction := panel.size.y / vp.y if portrait else panel.size.x / vp.x
	var half_fov := tan(deg_to_rad(camera.fov * 0.5))
	camera.h_offset = 0.0 if portrait else -fraction * radius * half_fov * vp.x / vp.y
	camera.v_offset = -fraction * radius * half_fov if portrait else 0.0


func _zoom(factor: float) -> void:
	distance = clampf(distance / factor, ZOOM_RANGE.x, ZOOM_RANGE.y)
	_frame()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
	elif event is InputEventMouseMotion and dragging and not pinch.busy and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		yaw -= event.relative.x * 0.008
		pitch = clampf(pitch + event.relative.y * 0.008, -0.06, 1.34)
		_frame()
	elif event is InputEventKey and event.pressed and (event.ctrl_pressed or event.meta_pressed):
		if event.keycode in [KEY_Y, KEY_Z]:
			_undo(event.shift_pressed or event.keycode == KEY_Y)


## Changes one value as a single undoable step.
func _edit(value: Variant, key: String) -> void:
	if values[key] == value:
		_sync()
		return
	_replace(_with(key, value))


func _with(key: String, value: Variant) -> Dictionary:
	var next := values.duplicate(true)
	next[key] = value
	next.seed = -1
	return Design.normalize(next)


func _replace(next: Dictionary) -> void:
	history.append(values.duplicate(true))
	future.clear()
	values = next
	_sync()
	_rebuild()


func _undo(redo: bool) -> void:
	var from: Array = future if redo else history
	if from.is_empty():
		return
	var to: Array = history if redo else future
	to.append(values)
	values = from.pop_back()
	_sync()
	_rebuild()


func _randomize() -> void:
	_replace(Design.generate(randi_range(0, 2147483647)))


func _replay() -> void:
	var text := seed_input.text.strip_edges()
	if text.is_valid_int():
		_replace(Design.generate(int(text)))


func _sync() -> void:
	for i in plan_buttons.size():
		plan_buttons[i].set_pressed_no_signal(i == values.plan)
	for style in style_buttons:
		style_buttons[style].set_pressed_no_signal(style == values.style)
	for key in sliders:
		sliders[key].set_value_no_signal(values[key])
	if values.seed >= 0:
		seed_input.text = str(values.seed)
	else:
		seed_input.text = ""
	undo_button.disabled = history.is_empty()
	redo_button.disabled = future.is_empty()


func _box(color: Color, pad := 6) -> StyleBoxFlat:
	return StudioKit.box(color, pad)


func _button(parent: Control, title: String, action: Callable, toggle := false) -> Button:
	return StudioKit.button(parent, title, action, toggle)


func _slider(box: Control, title: String, key: String, low: float, high: float, step: float) -> void:
	var row := StudioKit.row(box)
	StudioKit.label(row, title).custom_minimum_size.x = 104
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size.y = StudioKit.TOUCH_MIN
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		_edit(int(round(value)) if key == "count" else snappedf(value, 0.01), key))
	row.add_child(slider)
	sliders[key] = slider


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	var background := _box(Color("101c2c"), 12)
	background.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", background)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 9)
	panel.add_child(shell)
	var bar := StudioKit.row(shell)
	heading.setup(Switcher.SEA, _session)
	heading.custom_minimum_size.y = 44
	heading.size_flags_stretch_ratio = 2.6
	bar.add_child(heading)
	undo_button = _button(bar, "Undo", _undo.bind(false))
	redo_button = _button(bar, "Redo", _undo.bind(true))
	size_label.add_theme_font_size_override("font_size", StudioKit.FONT_SIZE)
	shell.add_child(size_label)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 10
	shell.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	scroll.add_child(page)

	StudioKit.label(page, "BODY PLAN").add_theme_color_override("font_color", ACCENT)
	var plans := GridContainer.new()
	plans.columns = 2
	page.add_child(plans)
	for i in Design.PLANS.size():
		plan_buttons.append(_button(plans, Design.PLANS[i], _edit.bind(i, "plan"), true))

	StudioKit.label(page, "STYLE").add_theme_color_override("font_color", ACCENT)
	var styles := GridContainer.new()
	styles.columns = 2
	page.add_child(styles)
	for style in Design.STYLES:
		style_buttons[style] = _button(styles, style, _edit.bind(style, "style"), true)

	StudioKit.label(page, "PROPORTIONS").add_theme_color_override("font_color", ACCENT)
	_slider(page, "Scale", "scale", Design.LIMITS.scale[0], Design.LIMITS.scale[1], 0.01)
	_slider(page, "Length", "stretch", Design.LIMITS.stretch[0], Design.LIMITS.stretch[1], 0.01)
	_slider(page, "Spots", "count", Design.LIMITS.count[0], Design.LIMITS.count[1], 1)

	StudioKit.label(page, "SEED").add_theme_color_override("font_color", ACCENT)
	var seed_row := StudioKit.row(page)
	seed_input.placeholder_text = "Seed"
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.text_submitted.connect(func(_text: String) -> void: _replay())
	seed_row.add_child(seed_input)
	_button(seed_row, "Replay", _replay)
	var roll := _button(page, "Randomize", _randomize)
	roll.add_theme_stylebox_override("normal", _box(Color("126a70")))

	StudioKit.label(page, "FILES").add_theme_color_override("font_color", ACCENT)
	_button(page, "Export GLB", _choose_path)
	_button(page, "Export 2D sprites…", _sprites)
	message.add_theme_font_size_override("font_size", StudioKit.FONT_SIZE)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	page.add_child(message)


func _choose_path() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.glb", "Sea creature")
	dialog.current_file = "sea_creature.glb"
	add_child(dialog)
	dialog.file_selected.connect(func(path: String) -> void:
		dialog.queue_free()
		_export(path))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)


func _sprites() -> void:
	var dialog := preload("res://scripts/sprite_dialog.gd").new()
	dialog.kind = "sea"
	dialog.values = values.duplicate(true)
	dialog.sets = {"All animations":Sea.CLIPS.keys(), "Idle only":["Idle"], "Swim only":["Swim"], "Strike only":["Strike"]}
	dialog.visible = false
	add_child(dialog)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()


func _export(path: String) -> void:
	var err := model.export_glb(path)
	message.text = "Saved " + path.get_file() if err == OK else "Export failed. " + error_string(err)
