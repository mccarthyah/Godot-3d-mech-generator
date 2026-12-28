extends Node3D
const Alien = preload("res://scripts/alien/alien.gd")
const Design = preload("res://scripts/alien/design.gd")
const Switcher = preload("res://scripts/studio_switcher.gd")
const Pinch = preload("res://scripts/pinch_zoom.gd")
const ACCENT := Color("77e2d2")
const PANELS := ["Anatomy","Surface","Motion","Files"]
var values := Design.preset(0)
var history: Array = []
var future: Array = []
var last_key := ""
var last_edit := 0
var dirty := false
var model: Alien
var soldier: Character
var camera := Camera3D.new()
var pinch := Pinch.new()
var yaw := 0.59
var pitch := 0.19
var distance := 5.0
var dragging := false
var bounds := AABB()
var travel_bounds := AABB()
var motion := "Idle"
var timer := 0.0
var speed := 1.0
var paused := false
var panel := PanelContainer.new()
var heading := Switcher.new()
var pages := {}
var tabs := {}
var forms: Array[Button] = []
var clips := {}
var controls := {}
var numbers := {}
var dyes: Array[ColorPickerButton] = []
var seed_input := LineEdit.new()
var undo_button: Button
var redo_button: Button
var message := Label.new()
var size_label := Label.new()
var compare := CheckButton.new()
var pause_button: Button
var portrait := false


func _ready() -> void:
	var session: Dictionary = Switcher.sessions.get(Switcher.ALIEN,{})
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
	return {"values":values.duplicate(true),"history":history,"future":future}


func _stage() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbdcf0")
	env.ambient_light_energy = 0.42
	env.ssao_enabled = true
	env.ssao_radius = 0.17
	env.ssao_intensity = 2.2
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
	gradient.fill_from = Vector2(0.63,0.43)
	gradient.fill_to = Vector2(1.2,0.95)
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color("526976"), Color("0d1827")])
	backdrop.texture = gradient
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light(Vector3(-3,5,4),Color("fff0d7"),1.05,true)
	_light(Vector3(4,2,2),Color("cae3ff"),0.49,false)
	_light(Vector3(1,3,-5),Color("a4edff"),1.25,false)
	var disc := CylinderMesh.new()
	disc.top_radius = 5.4
	disc.bottom_radius = 5.42
	disc.height = 0.09
	disc.radial_segments = 128
	_floor_part(disc,Color("111e29"),-0.051)
	for radius: float in [0.99,1.98,2.01,3.32]:
		_floor_part(MeshFactory.torus(radius,radius+0.007),Color("2a414d"),-0.005)


func _floor_part(mesh: Mesh, color: Color, y: float) -> void:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.87
	part.mesh = mesh
	part.material_override = mat
	part.position.y = y
	add_child(part)


func _light(pos: Vector3, tint: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.directional_shadow_max_distance = 18.0
	add_child(light)
	light.position = pos
	light.look_at(Vector3.ZERO)


func _rebuild() -> void:
	dirty = false
	if model:
		model.free()
	model = Alien.new()
	model.name = "Alien"
	add_child(model)
	model.build(values)
	bounds = AABB()
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		bounds = bounds.merge(mesh.global_transform*mesh.get_aabb())
	travel_bounds = bounds
	if values.form == Alien.SERPENT:
		# Keep the view stable over the full lateral sweep of the tail.
		for i in 12:
			model.pose("Travel", Alien.CLIPS.Travel*i/12.0)
			for vertebra in model.tail:
				travel_bounds = travel_bounds.expand(vertebra.global_position)
		model.pose(motion,timer)
	size_label.text = "%s   /   %.2f m tall" % [Design.FORMS[values.form], bounds.end.y]
	_frame()


func _compare(on: bool) -> void:
	if on and not soldier:
		soldier = Character.new()
		add_child(soldier)
		var p := CharacterParams.new()
		p.body_style = "natural"
		p.armor = "siege"
		p.outfit = "vector"
		p.hat = "sentinel"
		p.gloves = "pulse"
		p.footwear = "mag"
		p.top_color = Color("303c50")
		p.bottom_color = Color("242c38")
		p.hat_color = p.armor_color
		p.shoe_color = p.bottom_color
		p.glove_color = p.bottom_color
		p.bottom_length = 1.0
		p.sleeve_length = 1.0
		soldier.set_params(p)
		soldier.play_animation("idle")
	if soldier:
		soldier.visible = on
	_frame()


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	portrait = vp.y > vp.x
	if portrait:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.offset_left = 6
		panel.offset_right = -6
		panel.offset_top = -vp.y*0.54
		panel.offset_bottom = -6
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		panel.offset_left = 12
		panel.offset_top = 12
		panel.offset_bottom = -12
		panel.offset_right = minf(405,vp.x*0.43)
	_frame.call_deferred()


func _frame() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport().get_visible_rect().size
	var region := travel_bounds if motion == "Travel" else bounds
	if soldier and soldier.visible:
		soldier.position.x = region.end.x + 0.6
		region = region.merge(AABB(soldier.position-Vector3(0.39,0,0.22),Vector3(0.78,1.9,0.44)))
	var focus := region.get_center()
	var offset := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var right := Vector3.UP.cross(offset).normalized()
	var up := offset.cross(right)
	var fraction := panel.size.y/vp.y if portrait else panel.size.x/vp.x
	var height := 1.0-fraction if portrait else 1.0
	var width := vp.x/vp.y * (1.0 if portrait else 1.0-fraction)
	var half_fov := tan(deg_to_rad(camera.fov*0.5))
	var radius := 0.0
	for i in 8:
		var point := region.get_endpoint(i)-focus
		var span := maxf(absf(point.dot(up))/height,absf(point.dot(right))/width)
		radius = maxf(radius,span*1.13/half_fov+point.dot(offset))
	radius *= distance/5.0
	camera.position = focus+offset*radius
	camera.look_at(focus)
	camera.h_offset = 0.0 if portrait else -fraction*radius*half_fov*vp.x/vp.y
	camera.v_offset = -fraction*radius*half_fov if portrait else 0.0


func _zoom(factor: float) -> void:
	distance = clampf(distance/factor,1.1,10.0)
	_frame()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.12)
	elif event is InputEventMouseMotion and dragging and not pinch.busy and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		yaw -= event.relative.x*0.008
		pitch = clampf(pitch+event.relative.y*0.008,-0.06,1.34)
		_frame()
	elif event is InputEventKey and event.pressed and (event.ctrl_pressed or event.meta_pressed):
		if event.keycode in [KEY_Y,KEY_Z]:
			_undo(event.shift_pressed or event.keycode == KEY_Y)


func _process(delta: float) -> void:
	if dirty:
		_rebuild()
	if not paused:
		timer += delta*speed
		if timer >= Alien.CLIPS[motion]:
			if motion == "Strike":
				_play("Idle")
			else:
				timer = fmod(timer,Alien.CLIPS[motion])
	model.pose(motion,timer)


func _play(clip: String) -> void:
	motion = clip
	timer = 0.0
	paused = false
	pause_button.text = "Pause"
	for name in clips:
		clips[name].set_pressed_no_signal(name == clip)
	if model:
		_frame()


func _box(color: Color, pad := 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	style.set_content_margin_all(pad)
	return style


func _button(parent: Control, title: String, action: Callable, toggle := false) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 39
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",_box(Color("203047")))
	b.add_theme_stylebox_override("hover",_box(Color("324a62")))
	b.add_theme_stylebox_override("pressed",_box(Color("136d6e")))
	b.add_theme_stylebox_override("hover_pressed",_box(Color("177b7d")))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_color_override("font_color",Color("c5d5dd"))
	parent.add_child(label)
	return label


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	parent.add_child(row)
	return row


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	var background := _box(Color("101c2c"),12)
	background.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel",background)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation",9)
	panel.add_child(shell)
	var bar := _row(shell)
	heading.setup(Switcher.ALIEN,_session)
	heading.custom_minimum_size.y = 44
	heading.size_flags_stretch_ratio = 2.6
	bar.add_child(heading)
	undo_button = _button(bar,"Undo",_undo.bind(false))
	redo_button = _button(bar,"Redo",_undo.bind(true))
	var nav := _row(shell)
	for title in PANELS:
		tabs[title] = _button(nav,title,_tab.bind(title),true)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 10
	shell.add_child(scroll)
	for title in PANELS:
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation",10)
		pages[title] = page
		scroll.add_child(page)
	var body: VBoxContainer = pages.Anatomy
	var tag := _label(body,"BODY PLAN")
	tag.add_theme_color_override("font_color",ACCENT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	body.add_child(grid)
	for i in Design.FORMS.size():
		forms.append(_button(grid,Design.FORMS[i],_edit.bind(i,"form"),true))
	var actions := _row(body)
	var roll := _button(actions,"Randomize all",_randomize.bind(false))
	roll.add_theme_stylebox_override("normal",_box(Color("126a70")))
	_button(actions,"Vary this plan",_randomize.bind(true))
	var seed_row := _row(body)
	seed_input.placeholder_text = "Seed"
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.size_flags_stretch_ratio = 2
	seed_input.text_submitted.connect(func(_text): _replay())
	seed_row.add_child(seed_input)
	_button(seed_row,"Replay",_replay)
	body.add_child(HSeparator.new())
	_option(body,"Skull","head",Design.HEADS)
	_option(body,"Crest","crest",Design.CRESTS)
	_option(body,"Eye pairs","pairs",["None","One","Two","Three"])
	for key in Design.LIMITS:
		_slider(body,key)
	var surface: VBoxContainer = pages.Surface
	_label(surface,"COLOUR SETS").add_theme_color_override("font_color",ACCENT)
	var palettes := GridContainer.new()
	palettes.columns = 2
	surface.add_child(palettes)
	for title in Design.PALETTES:
		_button(palettes,title,_edit.bind(Design.PALETTES[title],"colors"))
	surface.add_child(HSeparator.new())
	for i in Design.PARTS.size():
		var line := _row(surface)
		_label(line,Design.PARTS[i]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dye := ColorPickerButton.new()
		dye.custom_minimum_size = Vector2(118,42)
		dye.edit_alpha = false
		dye.color_changed.connect(_dye.bind(i))
		line.add_child(dye)
		dyes.append(dye)
	var movement: VBoxContainer = pages.Motion
	_label(movement,"ANIMATION").add_theme_color_override("font_color",ACCENT)
	var buttons := _row(movement)
	for clip in Alien.CLIPS:
		clips[clip] = _button(buttons,clip,_play.bind(clip),true)
	_label(movement,"Playback speed")
	var rate := HSlider.new()
	rate.min_value = 0.2
	rate.max_value = 2.0
	rate.step = 0.05
	rate.value = 1.0
	rate.custom_minimum_size.y = 36
	rate.value_changed.connect(func(value): speed = value)
	movement.add_child(rate)
	pause_button = _button(movement,"Pause",func():
		paused = not paused
		pause_button.text = "Resume" if paused else "Pause")
	_play("Idle")
	var files: VBoxContainer = pages.Files
	_label(files,"SPECIMENS").add_theme_color_override("font_color",ACCENT)
	for i in Design.PRESETS.size():
		_button(files,Design.PRESETS.keys()[i],_replace.bind(Design.preset(i)))
	var slots := _row(files)
	_button(slots,"Save design",_save)
	_button(slots,"Load design",_load_design)
	_button(files,"Export 2D sprites…",_sprites)
	_button(files,"Export animated GLB",_choose_path)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	files.add_child(message)
	shell.add_child(HSeparator.new())
	size_label.add_theme_color_override("font_color",ACCENT)
	shell.add_child(size_label)
	var footer := _row(shell)
	compare.text = "Soldier scale"
	compare.toggled.connect(_compare)
	footer.add_child(compare)
	_button(footer,"Reset view",_reset_camera)
	_tab("Anatomy")


func _reset_camera() -> void:
	distance = 5.0
	pitch = 0.19
	yaw = 0.59
	_frame()


func _tab(page: String) -> void:
	for key in pages:
		pages[key].visible = key == page
		tabs[key].set_pressed_no_signal(key == page)
	pages[page].get_parent().scroll_vertical = 0


func _option(box: Control, title: String, key: String, items: Array) -> void:
	var row := _row(box)
	_label(row,title).custom_minimum_size.x = 104
	var option := OptionButton.new()
	option.custom_minimum_size.y = 38
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		option.add_item(item)
	option.item_selected.connect(_edit.bind(key))
	row.add_child(option)
	controls[key] = option


func _slider(box: Control, key: String) -> void:
	var row := _row(box)
	_label(row,"Head" if key == "skull" else key.capitalize()).custom_minimum_size.x = 64
	var slider := HSlider.new()
	slider.min_value = Design.LIMITS[key][0]
	slider.max_value = Design.LIMITS[key][1]
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 32
	slider.value_changed.connect(_edit.bind(key))
	row.add_child(slider)
	controls[key] = slider
	numbers[key] = _label(row,"")
	numbers[key].custom_minimum_size.x = 44


func _replace(next: Dictionary, key := "") -> void:
	if next != values:
		var now := Time.get_ticks_msec()
		if key == "" or key != last_key or now-last_edit > 700:
			history.append(values)
			if history.size() > 40:
				history.pop_front()
		last_edit = now
		last_key = key
		future.clear()
		values = next.duplicate(true)
		dirty = true
	_sync()


func _edit(value: Variant, key: String) -> void:
	if values[key] == value:
		_sync()
		return
	var next := values.duplicate(true)
	next[key] = value
	next.seed = -1
	_replace(next,key if key in Design.LIMITS else "")


func _dye(color: Color, i: int) -> void:
	var next := values.duplicate(true)
	next.colors[i] = color.to_html(false)
	next.seed = -1
	_replace(next,"dye%d" % i)


func _sync() -> void:
	undo_button.disabled = history.is_empty()
	redo_button.disabled = future.is_empty()
	seed_input.text = "" if values.seed < 0 else str(values.seed)
	for i in forms.size():
		forms[i].set_pressed_no_signal(i == values.form)
	for key in controls:
		if key in numbers:
			controls[key].set_value_no_signal(values[key])
			numbers[key].text = "%.2f" % values[key]
		else:
			controls[key].select(values[key])
	for i in dyes.size():
		dyes[i].color = Color(values.colors[i])
	controls.tail.get_parent().visible = values.form != Alien.INSECT
	controls.spines.get_parent().visible = values.crest != 0 or values.form == Alien.SERPENT


func _undo(redo: bool) -> void:
	var from: Array = future if redo else history
	if from.is_empty():
		return
	var to: Array = history if redo else future
	to.append(values)
	values = from.pop_back()
	last_key = ""
	dirty = true
	_sync()


func _randomize(keep_form: bool) -> void:
	var number := randi_range(0,2147483647)
	if keep_form:
		number = number - number%4 + int(values.form)
	_replace(Design.generate(number))


func _replay() -> void:
	if seed_input.text.is_valid_int() and seed_input.text.to_int() >= 0 and seed_input.text.to_int() <= 2147483647:
		_replace(Design.generate(seed_input.text.to_int()))
	else:
		seed_input.clear()
		seed_input.placeholder_text = "Use 0–2147483647"


func _save() -> void:
	var file := FileAccess.open("user://alien_design.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(values))
		message.text = "Design saved locally."
	else:
		message.text = "Could not save the design."


func _load_design() -> void:
	var path := "user://alien_design.json"
	var parsed := Design.parse(JSON.parse_string(FileAccess.get_file_as_string(path))) if FileAccess.file_exists(path) else {}
	if parsed.is_empty():
		message.text = "No valid saved design."
	else:
		_replace(parsed)
		message.text = "Design loaded."


func _choose_path() -> void:
	if OS.has_feature("web"):
		var path := "user://alien.glb"
		if _export(path) == OK:
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(path),"alien.glb","model/gltf-binary")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.add_filter("*.glb","Animated alien")
	dialog.current_file = "alien.glb"
	add_child(dialog)
	dialog.file_selected.connect(func(path):
		dialog.queue_free()
		_export(path))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)


func _export(path: String) -> Error:
	if dirty:
		_rebuild()
	var err := model.export_glb(path)
	message.text = "Saved "+path.get_file() if err == OK else "Export failed. "+error_string(err)
	return err


func _sprites() -> void:
	var dialog := preload("res://scripts/sprite_dialog.gd").new()
	dialog.kind = "alien"
	dialog.values = values.duplicate(true)
	dialog.sets = {"All animations":Alien.CLIPS.keys(),"Travel only":["Travel"],"Idle only":["Idle"],"Strike only":["Strike"]}
	dialog.visible = false
	add_child(dialog)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()
