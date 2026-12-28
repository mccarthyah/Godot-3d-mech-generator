extends Node3D
## Bipedal mech creator — a desktop companion tool that builds a [Mech] from a
## [MechParams] dictionary and lets you sculpt its proportions, plates, colours,
## animations, presets and export sprites or a GLB model.

const Mech = preload("res://scripts/mech/mech.gd")
const MechParams = preload("res://scripts/mech/mech_params.gd")
const MechMaterials = preload("res://scripts/mech/mech_materials.gd")
const MechSpriteDialog = preload("res://scripts/mech/mech_sprite_dialog.gd")
const PinchZoom = preload("res://scripts/pinch_zoom.gd")
const Switcher = preload("res://scripts/studio_switcher.gd")
const ACCENT := Color("70d6cd")

const COLOUR_KEYS := ["blue", "yellow", "white", "dark", "glow"]
const COLOUR_TITLES := {"blue": "Body", "yellow": "Armour", "white": "Thighs", "dark": "Frame", "glow": "Visor"}
const SWATCHES := [Color("ad2149"), Color("da6b29"), Color("dbac45"), Color("237658"),
	Color("16888d"), Color("334d8f"), Color("6640a7"), Color("232339")]

var seed_input := LineEdit.new()
var params := MechParams.new()
var mech: Mech
var camera := Camera3D.new()
var controls: Dictionary = {}
var control_labels: Dictionary = {}
var pages: Dictionary = {}
var page_buttons: ButtonGroup = ButtonGroup.new()
var page_stack: VBoxContainer
var page_picker: OptionButton
var category_pages := {"Body": ["Body"], "Style": ["Style"], "Appearance": ["Appearance"],
	"Motion": ["Motion"], "Presets": ["Presets"], "Export": ["Export"]}
var category_buttons: Dictionary = {}
var active_category := "Body"
var yaw := 0.6
var pitch := 0.18
var distance := 5.55
var dragging := false
var pinch := PinchZoom.new()
var studio_env: Environment
var studio_panel: PanelContainer
var heading: Switcher
var is_portrait := false
var layer_root: CanvasLayer
var nav_grid: GridContainer
var swatch_grids: Array[GridContainer] = []
const MIDPOINT := Mech.Conversion.DURATION * 0.5
var form_buttons: Array[Button] = []
var timeline := HSlider.new()
var sequence := Button.new()
var travelling := false
var paused_sequence := false
var destination := MIDPOINT
var playhead := MIDPOINT
var animations: OptionButton
var ui_scale := 1.0
var export_status: Label
var exporter = preload("res://scripts/mech/mech_asset_export.gd").new()
var history: Array[Dictionary] = []
var future: Array[Dictionary] = []
var last_snapshot: Dictionary = {}
var restoring := false
## Edits to one control within this window share an undo step.
const MERGE_MS := 700
var edit_key := ""
var edit_time := 0
var merge_key := ""
var slot_buttons := {}


func _ready() -> void:
	var env := Environment.new()
	studio_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("202d42")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e4eaff")
	env.ambient_light_energy = 0.56
	env.ssao_enabled = true
	env.ssao_radius = 0.45
	env.ssao_intensity = 1.6
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	for angles in [Vector3(-45, -35, 0), Vector3(-30, 145, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_energy = 0.78 if angles.y < 0 else 0.66
		if angles.y < 0:
			light.shadow_enabled = true
			light.directional_shadow_max_distance = 14.0
			light.shadow_opacity = 0.65
		add_child(light)
	var stage := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.92
	disc.bottom_radius = 1.92
	disc.height = 0.12
	stage.mesh = disc
	stage.position.y = -0.065
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("344560")
	stage.material_override = mat
	add_child(stage)
	mech = Mech.new()
	add_child(mech)
	add_child(camera)
	add_child(pinch)
	pinch.zoomed.connect(func(factor: float):
		distance = clampf(distance / factor, 3.0, 10.0)
		_update_camera())
	camera.current = true
	camera.fov = 38
	var session: Dictionary = Switcher.sessions.get(Switcher.MECH, {})
	if not session.is_empty():
		params.values = session.values
		history = session.history
		future = session.future
	_update_camera()
	_build_ui()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_on_viewport_size_changed()
	mech.returned_to_base.connect(_select_motion_label)
	_sync_controls()


func _session() -> Dictionary:
	if last_snapshot != params.values:
		_refresh() # A slider edit may still be queued.
	return {"values": params.to_dict(), "history": history, "future": future}


func _update_camera() -> void:
	if not is_inside_tree():
		return # A deferred update can arrive after switching studios.
	var center := 0.9
	if int(params.values.chassis) >= 2:
		center = 0.78
	var road := smoothstep(0.0, MIDPOINT, MIDPOINT - playhead)
	var flight := smoothstep(0.0, MIDPOINT, playhead - MIDPOINT)
	center = lerpf(center, 0.42, road)
	var angle := clampf(pitch + 0.23 * road + 0.41 * flight, -0.1, 1.42)
	var range_to_model := distance + flight * (0.48 + maxf(0, params.values.bulk - 1.0) * 4.7)
	var target := Vector3(0, center * params.values.height, 0)
	camera.position = target + Vector3(sin(yaw) * cos(angle), sin(angle), cos(yaw) * cos(angle)) * range_to_model
	camera.look_at(target)
	if studio_panel == null or not studio_panel.visible:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	elif is_portrait:
		var half_h := range_to_model * tan(deg_to_rad(camera.fov * 0.5))
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		var panel_fraction: float = (studio_panel.size.y / vp_size.y) if vp_size.y > 0 else 0.48
		camera.h_offset = 0.0
		camera.v_offset = -panel_fraction * half_h
	else:
		var half_h := range_to_model * tan(deg_to_rad(camera.fov * 0.5))
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		var half_w: float = half_h * (vp_size.x / vp_size.y) if vp_size.y > 0 else half_h
		var panel_fraction: float = (studio_panel.size.x / vp_size.x) if vp_size.x > 0 else 0.32
		camera.h_offset = -panel_fraction * half_w
		camera.v_offset = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(3.0, distance - 0.35)
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(10.0, distance + 0.35)
		_update_camera()
	if event is InputEventMouseMotion and dragging and not pinch.busy and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		yaw -= event.relative.x * 0.008
		pitch = clampf(pitch + event.relative.y * 0.008, -0.1, 1.2)
		_update_camera()


var rebuild_ticket := 0
func _schedule_refresh() -> void:
	rebuild_ticket += 1
	var ticket := rebuild_ticket
	await get_tree().process_frame
	if ticket == rebuild_ticket:
		_refresh()


## Records a change made with one control. The build no longer matches its seed.
func _edit(key: String, value: Variant) -> void:
	params.values[key] = value
	params.values.seed = -1
	seed_input.clear()
	edit_key = key


func _refresh() -> void:
	rebuild_ticket += 1
	var previous := last_snapshot
	var current := params.to_dict()
	var now := Time.get_ticks_msec()
	if not restoring and not previous.is_empty() and previous != current:
		if edit_key == "" or edit_key != merge_key or now - edit_time > MERGE_MS:
			history.append(previous)
			if history.size() > 40:
				history.pop_front()
		future.clear()
	merge_key = edit_key
	edit_key = ""
	edit_time = now
	last_snapshot = current
	if mech.player != null and Mech.same_build(previous, current):
		mech.restyle(current)
		_update_camera()
		return
	var clip := mech.motion
	var base := mech.base_motion
	var time := mech.player.current_animation_position if mech.player != null and mech.player.is_playing() else 0.0
	mech.rebuild(current)
	if clip == Mech.Conversion.CLIP:
		mech.sample_export_pose(Mech.Conversion.CLIP, playhead)
		_set_timeline(playhead)
	else:
		# Continue the clip from the same point instead of restarting it.
		_play_clip(clip)
		mech.base_motion = base
		mech.player.seek(time, true)


func _label(box: VBoxContainer, title: String) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 18)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	return label


func _style_control(c: Control, min_h: float = 54.0, font_sz: int = 18) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, min_h)
	if font_sz > 0:
		c.add_theme_font_size_override("font_size", font_sz)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer_root = layer
	add_child(layer)
	var panel := PanelContainer.new()
	studio_panel = panel
	layer.add_child(panel)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("141c2b")
	panel_style.border_color = Color("384c6c")
	panel_style.border_width_left = 1
	panel_style.border_width_top = 2
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1
	panel_style.corner_radius_top_left = 16
	panel_style.corner_radius_top_right = 16
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.content_margin_left = 12
	panel_style.content_margin_right = 12
	panel_style.content_margin_top = 10
	panel_style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 12
	panel.offset_top = 12
	panel.offset_bottom = -12
	panel.offset_right = 380
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 8)
	panel.add_child(shell)
	var header_bar := HBoxContainer.new()
	header_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	shell.add_child(header_bar)
	heading = Switcher.new()
	heading.setup(Switcher.MECH, _session)
	heading.size_flags_stretch_ratio = 2.4
	header_bar.add_child(heading)
	for title in ["Undo", "Redo", "Reset"]:
		var action := Button.new()
		action.text = title
		_style_control(action, 42.0, 15)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_bar.add_child(action)
		action.pressed.connect(func():
			if title == "Undo":
				_restore_history(false)
			elif title == "Redo":
				_restore_history(true)
			else:
				params.reset()
				_sync_controls())
	nav_grid = GridContainer.new()
	nav_grid.columns = 3
	nav_grid.add_theme_constant_override("h_separation", 6)
	nav_grid.add_theme_constant_override("v_separation", 6)
	shell.add_child(nav_grid)
	page_picker = OptionButton.new()
	shell.add_child(page_picker)
	page_picker.item_selected.connect(func(i: int): _show_page(page_picker.get_item_text(i)))
	for category in category_pages:
		var tab := Button.new()
		tab.text = category
		tab.toggle_mode = true
		tab.button_group = page_buttons
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.clip_text = true
		var selected_style := StyleBoxFlat.new()
		selected_style.bg_color = Color("14757c")
		selected_style.set_corner_radius_all(6)
		tab.add_theme_stylebox_override("pressed", selected_style)
		nav_grid.add_child(tab)
		category_buttons[category] = tab
		tab.pressed.connect(_select_category.bind(category))
	_build_forms(shell)
	page_stack = VBoxContainer.new()
	page_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(page_stack)
	for title in ["Body", "Style", "Appearance", "Motion", "Presets", "Export"]:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		page_stack.add_child(scroll)
		var content := VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 12)
		scroll.add_child(content)
		pages[title] = content
		scroll.visible = title == "Body"
	_select_category("Body")
	_build_body(pages["Body"])
	_build_style(pages["Style"])
	_build_appearance(pages["Appearance"])
	_build_motion(pages["Motion"])
	_build_presets(pages["Presets"])
	_build_export(pages["Export"])


## Full playback starts on the road. Direct form changes traverse the
## same timeline, in either direction, including the central mech pose.
func _build_forms(shell: VBoxContainer) -> void:
	var forms := HBoxContainer.new()
	shell.add_child(forms)
	for title in ["Vehicle", "Mech", "Spaceship"]:
		var button := Button.new()
		button.text = title
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		var selected := StyleBoxFlat.new()
		selected.bg_color = Color("24516a")
		selected.set_corner_radius_all(5)
		button.add_theme_stylebox_override("pressed", selected)
		button.pressed.connect(_go_to_form.bind(form_buttons.size() * MIDPOINT))
		form_buttons.append(button)
		forms.add_child(button)
	var row := HBoxContainer.new()
	shell.add_child(row)
	sequence.custom_minimum_size.x = 132
	sequence.pressed.connect(_toggle_sequence)
	row.add_child(sequence)
	timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timeline.max_value = Mech.Conversion.DURATION
	timeline.step = 0.005
	timeline.value = MIDPOINT
	timeline.value_changed.connect(_scrub)
	row.add_child(timeline)


func _set_timeline(time: float) -> void:
	playhead = time
	timeline.set_value_no_signal(time)
	for i in form_buttons.size():
		form_buttons[i].set_pressed_no_signal(absf(time - MIDPOINT * i) < 0.1)
	sequence.text = "Pause" if travelling else ("Resume" if paused_sequence else "Play sequence")
	_update_camera()


func _scrub(time: float) -> void:
	travelling = false
	paused_sequence = false
	mech.sample_export_pose(Mech.Conversion.CLIP, time)
	_select_motion_label(Mech.Conversion.CLIP)
	_set_timeline(time)


func _go_to_form(time: float) -> void:
	destination = time
	travelling = true
	paused_sequence = false
	_select_motion_label(Mech.Conversion.CLIP)
	_set_timeline(timeline.value)


func _toggle_sequence() -> void:
	if travelling:
		travelling = false
		paused_sequence = true
		_set_timeline(timeline.value)
	elif paused_sequence:
		_go_to_form(destination)
	else:
		_scrub(0.0)
		_go_to_form(Mech.Conversion.DURATION)


func _process(delta: float) -> void:
	if not travelling:
		return
	var time := move_toward(playhead, destination, delta * mech.playback_speed)
	mech.sample_export_pose(Mech.Conversion.CLIP, time)
	if is_equal_approx(time, destination):
		travelling = false
		if destination == MIDPOINT:
			_play_clip("Idle")
			return
	_set_timeline(time)


func _play_clip(clip: String) -> void:
	if clip == Mech.Conversion.CLIP:
		_scrub(0.0)
		_go_to_form(Mech.Conversion.DURATION)
		return
	travelling = false
	paused_sequence = false
	mech.play_motion(clip)
	_select_motion_label(clip)
	_set_timeline(MIDPOINT)


func _build_body(box: VBoxContainer) -> void:
	var dice_top := Button.new()
	dice_top.text = "Randomize build"
	dice_top.custom_minimum_size.y = 56
	dice_top.add_theme_font_size_override("font_size", 20)
	box.add_child(dice_top)
	dice_top.pressed.connect(_randomize)
	var forms := HBoxContainer.new()
	box.add_child(forms)
	for title in ["Reroll vehicle", "Reroll spaceship"]:
		var roll := Button.new()
		roll.text = title
		roll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		roll.pressed.connect(_reroll_form.bind(forms.get_child_count() == 0))
		forms.add_child(roll)
	var row := HBoxContainer.new()
	box.add_child(row)
	seed_input.placeholder_text = "Build seed"
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.max_length = 10
	row.add_child(seed_input)
	var replay := Button.new()
	replay.text = "Replay seed"
	replay.custom_minimum_size.x = 124
	row.add_child(replay)
	replay.pressed.connect(_replay_seed)
	seed_input.text_submitted.connect(func(_text: String): _replay_seed())
	_label(box, "Proportions")
	for key in MechParams.RANGES:
		control_labels[key] = _label(box, "Armour size" if key == "armor_scale" else key.capitalize())
		var slider := HSlider.new()
		slider.custom_minimum_size.y = 52
		slider.min_value = MechParams.RANGES[key][0]
		slider.max_value = MechParams.RANGES[key][1]
		slider.step = 0.01
		slider.value = params.values[key]
		box.add_child(slider)
		controls[key] = slider
		_bind_slider_value(slider, control_labels[key])
		slider.value_changed.connect(func(value: float):
			_edit(key, value)
			_schedule_refresh())


func _reroll_form(vehicle: bool) -> void:
	params.reroll_form(vehicle)
	_sync_controls()
	_scrub(0.0 if vehicle else Mech.Conversion.DURATION)


func _build_style(box: VBoxContainer) -> void:
	for key in MechParams.STYLE_OPTIONS:
		if key == "running_gear":
			_label(box, "Vehicle")
		elif key == "wings":
			_label(box, "Spaceship")
		elif key == "chassis":
			_label(box, "Mech frame and loadout")
		control_labels[key] = _label(box, "Head style" if key == "cab" else key.replace("_", " ").capitalize())
		var option := OptionButton.new()
		for title in MechParams.STYLE_OPTIONS[key]:
			option.add_item(title)
		option.select(int(params.values[key]))
		_style_control(option, 54.0, 18)
		box.add_child(option)
		controls[key] = option
		option.item_selected.connect(func(index: int):
			_edit(key, index)
			_refresh()
			if key in MechParams.VEHICLE_KEYS or key in MechParams.SHIP_KEYS:
				_scrub(0.0 if key in MechParams.VEHICLE_KEYS else Mech.Conversion.DURATION))


func _build_appearance(box: VBoxContainer) -> void:
	_label(box, "Material palette")
	for key in COLOUR_KEYS:
		control_labels[key] = _label(box, COLOUR_TITLES[key])
		var picker := ColorPickerButton.new()
		picker.color = params.values[key]
		picker.custom_minimum_size.y = 52
		box.add_child(picker)
		controls[key] = picker
		var chips := GridContainer.new()
		chips.columns = 4
		chips.add_theme_constant_override("h_separation", 8)
		chips.add_theme_constant_override("v_separation", 8)
		box.add_child(chips)
		swatch_grids.append(chips)
		for shade in SWATCHES:
			var chip := Button.new()
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var style := StyleBoxFlat.new()
			style.bg_color = shade
			style.set_corner_radius_all(6)
			chip.add_theme_stylebox_override("normal", style)
			chip.add_theme_stylebox_override("hover", style)
			chip.add_theme_stylebox_override("pressed", style)
			chips.add_child(chip)
			chip.pressed.connect(func():
				picker.color = shade
				_edit(key, shade)
				_refresh())
		picker.color_changed.connect(func(value: Color):
			_edit(key, value)
			_schedule_refresh())


func _build_motion(box: VBoxContainer) -> void:
	_label(box, "Animation clip")
	animations = OptionButton.new()
	for clip in Mech.CLIPS:
		animations.add_item(clip)
	_style_control(animations, 54.0, 18)
	box.add_child(animations)
	animations.item_selected.connect(func(index: int): _play_clip(animations.get_item_text(index)))
	_label(box, "Playback speed")
	var playback := HSlider.new()
	playback.min_value = 0.25
	playback.max_value = 2.0
	playback.step = 0.05
	playback.value = 1.0
	playback.custom_minimum_size.y = 48
	box.add_child(playback)
	playback.value_changed.connect(func(value: float): mech.playback_speed = value)
	var stop_btn := Button.new()
	stop_btn.text = "Return to Idle"
	_style_control(stop_btn, 48.0, 16)
	box.add_child(stop_btn)
	stop_btn.pressed.connect(func():
		_play_clip("Idle"))
	_label(box, "Drag on the viewport to orbit. Pinch or use the wheel to zoom.")


func _build_presets(box: VBoxContainer) -> void:
	_label(box, "Design presets")
	var presets := OptionButton.new()
	for design in MechParams.PRESETS:
		presets.add_item(design.name)
	_style_control(presets, 54.0, 18)
	box.add_child(presets)
	var apply := Button.new()
	apply.text = "Apply preset"
	_style_control(apply, 54.0, 18)
	box.add_child(apply)
	apply.pressed.connect(func():
		params.apply_preset(presets.selected)
		_sync_controls())
	var dice := Button.new()
	dice.text = "Randomize build"
	dice.custom_minimum_size = Vector2(0, 56)
	dice.add_theme_font_size_override("font_size", 20)
	box.add_child(dice)
	dice.pressed.connect(_randomize)
	_label(box, "Save slots")
	var slot_grid := GridContainer.new()
	slot_grid.columns = 3
	slot_grid.add_theme_constant_override("h_separation", 6)
	slot_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(slot_grid)
	for slot in MechParams.SLOTS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 4)
		slot_grid.add_child(column)
		var title := Label.new()
		title.text = "Slot " + slot
		title.add_theme_font_size_override("font_size", 15)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		var save := Button.new()
		save.text = "Save"
		_style_control(save, 40.0, 14)
		column.add_child(save)
		save.pressed.connect(func():
			save.text = "Saved!" if params.save_slot(slot) else "Failed"
			_update_slot(slot)
			await get_tree().create_timer(0.9).timeout
			save.text = "Save")
		var load_btn := Button.new()
		load_btn.text = "Load"
		_style_control(load_btn, 40.0, 14)
		column.add_child(load_btn)
		load_btn.pressed.connect(func():
			if params.load_slot(slot):
				_sync_controls())
		var delete := Button.new()
		delete.text = "Delete"
		_style_control(delete, 40.0, 14)
		column.add_child(delete)
		delete.pressed.connect(func():
			params.delete_slot(slot)
			_update_slot(slot)
			save.text = "Save")
		slot_buttons[slot] = [load_btn, delete]
		_update_slot(slot)
	_label(box, "Saved slots are stored under user://mech_presets/.")


## Empty slots have nothing to load or delete.
func _update_slot(slot: String) -> void:
	for button: Button in slot_buttons[slot]:
		button.disabled = not MechParams.exists(slot)


func _build_export(box: VBoxContainer) -> void:
	_label(box, "GAME ASSET EXPORT")
	add_child(exporter)
	var sprite_button := Button.new()
	sprite_button.text = "Export 2D sprites"
	_style_control(sprite_button, 56.0, 18)
	box.add_child(sprite_button)
	sprite_button.pressed.connect(_choose_export_path)
	var model_button := Button.new()
	model_button.text = "Export 3D model (GLB)"
	_style_control(model_button, 52.0, 17)
	box.add_child(model_button)
	model_button.pressed.connect(_choose_model_path)
	export_status = _label(box, "")
	export_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	exporter.progress.connect(func(_completed: int, _total: int, message: String): export_status.text = message)


func _choose_export_path() -> void:
	var dialog := MechSpriteDialog.new()
	dialog.values = params.to_dict().duplicate(true)
	dialog.available = Mech.CLIPS.duplicate()
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	_size_menu(dialog, ui_scale)
	dialog.popup_centered()


func _choose_model_path() -> void:
	if OS.has_feature("web"):
		# Browsers have no save dialog here. Build in user://, then download.
		var temp := "user://mech.glb"
		var error := _export_model(temp)
		if error == OK:
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(temp), "mech.glb", "model/gltf-binary")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.glb", "3D model")
	dialog.current_file = "mech.glb"
	add_child(dialog)
	_size_menu(dialog, ui_scale)
	dialog.file_selected.connect(func(path: String):
		dialog.queue_free()
		_export_model(path))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)


## The save dialog has already confirmed replacing an existing file.
func _export_model(path: String) -> Error:
	var error: Error = exporter.export_model(params.to_dict(), path, Mech.CLIPS.duplicate(), 24, true)
	export_status.text = "Saved " + path.get_file() if error == OK else "Export failed. " + error_string(error)
	return error


func _replay_seed() -> void:
	if not seed_input.text.is_valid_int() or seed_input.text.to_int() < 0:
		seed_input.clear()
		seed_input.placeholder_text = "Enter digits only"
		return
	params.randomize_look(seed_input.text.to_int())
	_sync_controls()


func _randomize() -> void:
	params.randomize_look()
	_sync_controls()


func _restore_history(redo: bool) -> void:
	var source: Array[Dictionary] = future if redo else history
	var target: Array[Dictionary] = history if redo else future
	if source.is_empty():
		return
	target.append(params.to_dict().duplicate(true))
	params.values = source.pop_back()
	edit_key = ""
	restoring = true
	_sync_controls()
	restoring = false


func _on_viewport_size_changed() -> void:
	if studio_panel == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var is_desktop := OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")
	if is_desktop and not OS.has_feature("web"):
		_apply_layout(false)
		return
	_apply_layout(vp_size.y > vp_size.x)


func _apply_layout(portrait: bool) -> void:
	if studio_panel == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	is_portrait = portrait
	if portrait:
		var sheet_height := roundf(vp_size.y * 0.5)
		studio_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		studio_panel.offset_left = 6
		studio_panel.offset_right = -6
		studio_panel.offset_bottom = -6
		studio_panel.offset_top = -sheet_height
	else:
		studio_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		studio_panel.offset_left = 12
		studio_panel.offset_top = 12
		studio_panel.offset_bottom = -12
		studio_panel.offset_right = minf(vp_size.x * 0.42, 420.0)
	nav_grid.visible = true
	page_picker.visible = false
	nav_grid.columns = 3
	ui_scale = _ui_scale_for(portrait)
	for grid in swatch_grids:
		grid.columns = 4 if portrait else 5
	_size_menu(studio_panel, ui_scale)
	_update_camera()
	_update_camera.call_deferred()


func _bind_slider_value(slider: HSlider, label: Label) -> void:
	var title := label.text
	label.text = "%s   %.2f" % [title, slider.value]
	slider.value_changed.connect(func(value: float): label.text = "%s   %.2f" % [title, value])
	label.set_meta("slider_title", title)


## Touch-friendly scale: phones and tablets get larger text, taller controls
## and wider scrollbars. Desktop keeps the compact sizes.
func _ui_scale_for(portrait: bool) -> float:
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")
	if touch:
		return 1.35 if portrait else 1.2
	return 1.15 if portrait else 1.0


## Applies [param scale] to every control under [param node]. Font sizes and
## minimum touch-target heights are all set here, so one pass resizes the UI.
func _size_menu(node: Node, s: float) -> void:
	if node is Label:
		node.add_theme_font_size_override("font_size", roundi(16 * s))
	elif node is BaseButton or node is LineEdit or node is SpinBox or node is HSlider:
		node.custom_minimum_size.y = roundf(44.0 * s)
		node.add_theme_font_size_override("font_size", roundi(16 * s))
		if node is OptionButton:
			node.fit_to_longest_item = false
			node.clip_text = true
			var popup: PopupMenu = node.get_popup()
			popup.add_theme_font_size_override("font_size", roundi(17 * s))
			popup.add_theme_constant_override("v_separation", roundi(10 * s))
			popup.add_theme_constant_override("item_height", roundi(40 * s))
		elif node is Button:
			node.clip_text = true
		if node is SpinBox:
			node.get_line_edit().add_theme_font_size_override("font_size", roundi(16 * s))
	if node is HSlider:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("536681")
		track.content_margin_top = roundf(5 * s)
		track.content_margin_bottom = roundf(5 * s)
		node.add_theme_stylebox_override("slider", track)
	if node is ScrollContainer:
		node.scroll_deadzone = roundi(12 * s)
		node.get_v_scroll_bar().custom_minimum_size.x = roundf(12 * s)
	for child in node.get_children():
		_size_menu(child, s)


func _select_category(category: String) -> void:
	active_category = category
	for name in category_buttons:
		(category_buttons[name] as Button).set_pressed_no_signal(name == category)
	page_picker.clear()
	for title in category_pages[category]:
		page_picker.add_item(title)
	page_picker.visible = false
	page_picker.select(0)
	_show_page(page_picker.get_item_text(0))


func _show_page(title: String) -> void:
	for name in pages:
		var content: VBoxContainer = pages[name]
		content.get_parent().visible = name == title


func _sync_controls() -> void:
	seed_input.text = str(int(params.values.seed)) if int(params.values.seed) >= 0 else ""
	for key in controls:
		var control: Control = controls[key]
		if control is OptionButton:
			control.select(int(params.values[key]))
		elif control is HSlider:
			control.set_value_no_signal(float(params.values[key]))
			if control_labels.has(key) and control_labels[key].has_meta("slider_title"):
				control_labels[key].text = "%s   %.2f" % [control_labels[key].get_meta("slider_title"), control.value]
		elif control is ColorPickerButton:
			control.color = params.values[key]
	_refresh()


func _select_motion_label(clip: String) -> void:
	for index in animations.item_count:
		if animations.get_item_text(index) == clip:
			animations.select(index)
			return
