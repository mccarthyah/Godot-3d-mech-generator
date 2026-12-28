class_name CreatorUI
extends Control
## The creator panel: every control writes into a CharacterParams instance
## which is forwarded to the Character node.

signal params_changed(params: CharacterParams)
signal reset_view_requested()
signal face_view_requested()
signal hands_view_requested()
signal feet_view_requested()
## Share of the screen height covered by the portrait sheet, or 0.
signal sheet_changed(fraction: float)

const Wardrobe = preload("res://scripts/wardrobe_catalog.gd")
const SpriteDialog = preload("res://scripts/sprite_dialog.gd")
const Switcher = preload("res://scripts/studio_switcher.gd")
const DYES: Array[Color] = [Color("ad2149"), Color("da6b29"), Color("dbac45"), Color("237658"),
	Color("16888d"), Color("334d8f"), Color("6640a7"), Color("232339")]
const LEATHERS: Array[Color] = [Color("202039"), Color("563228"), Color("a65b2f"), Color("ebdcca"),
	Color("ad2149"), Color("237658"), Color("334d8f"), Color("6640a7")]
const PANEL_RIGHT := 0.27
const PANEL_MIN_WIDTH := 320.0
const VIEWS_TOP := 0.93
const SECTION_COLOR := Color("70d6cd")
const TEXT_COLOR := Color(0.84, 0.87, 0.93)
const MUTED_COLOR := Color(0.6, 0.64, 0.73)
const PRIMARY_COLOR := Color("14757c")
const PRIMARY_HOVER := Color("16888d")
const PRIMARY_PRESSED := Color("106068")

const PREVIEWS := ["idle", "walk", "jump", "crouch", "wave", "fight_idle"] + Character.Motion.STRIKES + [""]
const SHORTCUTS := [KEY_1, KEY_3, KEY_4, KEY_5, KEY_2, KEY_F, KEY_J, KEY_K, KEY_L, KEY_U,
	KEY_Z, KEY_X, KEY_C, KEY_0]
## Portrait shows one tab at a time; landscape stacks the pages in one list.
const TABS := ["Wardrobe", "Colours", "Body", "Face", "Motion", "Export"]
const SHEET := 0.5
## The sheet is laid out for a phone about this many points wide.
const SHEET_WIDTH := 500.0
const TOUCH_HEIGHT := 44.0
var _portrait := false
var _tab := "Wardrobe"
var _pages := {}
var _tab_buttons := {}
var _margin: MarginContainer
var _shell: VBoxContainer
var _top_bar: HBoxContainer
var _tab_grid: GridContainer
var _header: VBoxContainer
var _header_row: HBoxContainer
var _reset_button: Button
var _history_rows: Array[HBoxContainer] = []
var _edit_button: Button
var _done_button: Button
var _sprites_button: Button
var _motion_scroll: ScrollContainer
var _motion_gutter: MarginContainer
var _motion_list: VBoxContainer
var _motion_grids: Array[GridContainer] = []
var _key_labels: Array[Label] = []
var _views: HBoxContainer
var _hint: Label
var _root_scale: Array = []
var _motion_buttons: Dictionary = {}
var _character: Character = null
var _params := CharacterParams.new()
var _panel: PanelContainer
var _content: VBoxContainer
var _main_scroll: ScrollContainer
var _face_scroll: ScrollContainer
var _suspend := false
var _value_labels := {}
var _value_formats := {}
var _sliders := {}
var _pickers := {}
var _options := {}
var _body_style_row: HBoxContainer
var _cycle_buttons: Array[Button] = []
var _status_label: Label
var switcher: Switcher
var _slot_button: OptionButton
var _load_button: Button
var _export_folder: Button
var _undo_buttons: Array[Button] = []
var _redo_buttons: Array[Button] = []
const HISTORY_LIMIT := 40
## Slider and colour picker changes within this window share an undo step.
const MERGE_MS := 700
var _history: Array[CharacterParams] = []
var _future: Array[CharacterParams] = []
var _recorded: CharacterParams
var _restoring := false
var _merge_key := ""
var _merge_time := 0
var _sprite_dialog: SpriteDialog


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	var window := get_window()
	_root_scale = [window.content_scale_mode, window.content_scale_size, window.content_scale_factor]
	window.size_changed.connect(_fit_window)
	_fit_window()


## The window outlives this scene, so hand it back as it was.
func _exit_tree() -> void:
	var window := get_window()
	window.size_changed.disconnect(_fit_window)
	window.content_scale_mode = _root_scale[0]
	window.content_scale_size = _root_scale[1]
	window.content_scale_factor = _root_scale[2]


# --- Portrait -----------------------------------------------------------

## Desktop builds keep the side panel. Browsers and phones follow the window.
func _fit_window() -> void:
	var web := OS.has_feature("web")
	if not web and not OS.has_feature("mobile"):
		return
	var window := get_window()
	var pixels := Vector2(window.size)
	var portrait := pixels.y > pixels.x
	var density := float(JavaScriptBridge.eval("window.devicePixelRatio || 1")) if web else DisplayServer.screen_get_scale()
	var wanted := pixels.x / SHEET_WIDTH if portrait else minf(pixels.x / 1280.0, pixels.y / 720.0)
	var factor := clampf(wanted, 1.0, maxf(1.0, density))
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_size = Vector2i.ZERO
		window.content_scale_factor = factor # Calls back here once applied.
	_apply_layout(portrait)


func get_sheet() -> float:
	return SHEET if _portrait else 0.0


func _apply_layout(portrait: bool) -> void:
	if portrait == _portrait:
		return
	_portrait = portrait
	_panel.custom_minimum_size.x = 0.0 if portrait else PANEL_MIN_WIDTH
	if portrait:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		_panel.anchor_top = 1.0 - SHEET
		_panel.offset_top = 0.0
		_set_margins(12, 12, 10, 8)
	else:
		_set_margins(18, 6, 16, 14)
		_place_side_panel()
	# The switcher, undo, redo and reset sit above the tabs, as in the other studios.
	var undo := _undo_buttons[0]
	var redo := _redo_buttons[0]
	if portrait:
		for control: Control in [switcher, undo, redo, _reset_button]:
			control.reparent(_top_bar, false)
	else:
		switcher.reparent(_header, false)
		_header.move_child(switcher, 0)
		_reset_button.reparent(_header_row, false)
		undo.reparent(_history_rows[0], false)
		redo.reparent(_history_rows[0], false)
	switcher.size_flags_stretch_ratio = 2.4 if portrait else 1.0
	switcher.add_theme_font_size_override("font_size", 16 if portrait else 20)
	_reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if portrait else Control.SIZE_FILL
	for control: Control in [_history_rows[0], _history_rows[1], _edit_button, _done_button, _hint, _motion_scroll]:
		control.visible = not portrait
	_sprites_button.reparent(_pages.Export if portrait else _header, false)
	_body_style_row.reparent(_pages.Body if portrait else _header, false)
	for button in _cycle_buttons:
		button.visible = not portrait
	if portrait:
		_pages.Body.move_child(_body_style_row, 0)
		_pages.Export.move_child(_sprites_button, 0)
	_motion_list.reparent(_pages.Motion if portrait else _motion_gutter, false)
	_views.reparent(_pages.Motion if portrait else self, false)
	if portrait:
		_pages.Motion.move_child(_views, 0)
	else:
		_place_views()
	for grid in _motion_grids:
		grid.columns = 3 if portrait else 1
	for label in _key_labels:
		label.visible = not portrait
	for button: Button in _motion_buttons.values():
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER if portrait else HORIZONTAL_ALIGNMENT_LEFT
	_top_bar.visible = portrait
	_tab_grid.visible = portrait
	_size_for_touch(_panel, portrait)
	if portrait:
		_select_tab("Face" if _face_scroll.visible else _tab)
	else:
		for page in _pages:
			_pages[page].visible = page != "Motion"
		_header.show()
	sheet_changed.emit(get_sheet())


func _select_tab(tab: String) -> void:
	var left_face := _tab == "Face" and _face_scroll.visible and tab != "Face"
	_tab = tab
	for key in _tab_buttons:
		_tab_buttons[key].set_pressed_no_signal(key == tab)
	_face_scroll.visible = tab == "Face"
	_main_scroll.visible = tab != "Face"
	_header.visible = tab == "Wardrobe"
	for page in _pages:
		_pages[page].visible = page == tab
	_main_scroll.scroll_vertical = 0
	if tab == "Face":
		_focus_face()
	elif left_face:
		reset_view_requested.emit()


## Finger-sized controls in portrait, the original sizes in landscape.
func _size_for_touch(node: Node, touch: bool) -> void:
	if node is BaseButton or node is Slider:
		if not node.has_meta("compact"):
			node.set_meta("compact", node.custom_minimum_size)
		var size_needed: Vector2 = node.get_meta("compact")
		if touch:
			size_needed.y = maxf(size_needed.y, TOUCH_HEIGHT)
			if node.has_meta("swatch"):
				size_needed.x = 38.0
		node.custom_minimum_size = size_needed
	elif node is ScrollContainer:
		node.scroll_deadzone = 12 if touch else 0
	if node is HSlider:
		if touch:
			var track := StyleBoxFlat.new()
			track.bg_color = Color("536681")
			track.content_margin_top = 5
			track.content_margin_bottom = 5
			node.add_theme_stylebox_override("slider", track)
		else:
			node.remove_theme_stylebox_override("slider")
	for child in node.get_children():
		_size_for_touch(child, touch)


func bind(character: Character) -> void:
	_character = character
	_character.animation_changed.connect(_show_animation)


func _session() -> Dictionary:
	return {"params": _params.duplicate(), "history": _history, "future": _future}


func restore_session(session: Dictionary) -> void:
	set_params(session.params)
	_history = session.history
	_future = session.future
	_update_history()


func get_panel() -> Control:
	return _panel


func get_params() -> CharacterParams:
	return _params.duplicate()


func set_params(new_params: CharacterParams) -> void:
	_suspend = true
	_params = new_params.duplicate().normalize()
	for prop in _sliders:
		_sliders[prop].value = _params.get(prop)
	for prop in _pickers:
		_pickers[prop].color = _params.get(prop)
	for prop in _options:
		var info: Dictionary = _options[prop]
		var values: Array = info["values"]
		var index := values.find(_params.get(prop))
		if index >= 0:
			(info["button"] as OptionButton).select(index)
	_suspend = false
	_refresh_labels()
	_apply()


# --- Layout -------------------------------------------------------------

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _flat(Color("111d30"), 16))
	# Narrow windows would otherwise cut off the controls.
	_panel.custom_minimum_size.x = PANEL_MIN_WIDTH
	_place_side_panel()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	_margin = MarginContainer.new()
	var margin := _margin
	_set_margins(18, 6, 16, 14)
	_panel.add_child(margin)

	_shell = VBoxContainer.new()
	_shell.add_theme_constant_override("separation", 8)
	margin.add_child(_shell)
	_build_tabs()
	_main_scroll = ScrollContainer.new()
	_main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.add_child(_main_scroll)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_main_scroll.add_child(_beside_scrollbar(_content))

	var stack := _content
	_header = _page(stack, "")
	_build_header()
	_body_style_row = _option("Body style", "body_style", ["Stylized", "Semi-realistic"], ["stylized", "natural"])
	_page(stack, "Wardrobe")
	_section("Future soldier kits")
	var kits := HBoxContainer.new()
	_content.add_child(kits)
	for id in ["recon", "siege"]:
		var button := _button(id.capitalize(), _soldier_kit.bind(id))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 36
		kits.add_child(button)
	_section("Wardrobe")
	_wardrobe_row("Hat", "hat", Wardrobe.HATS)
	_wardrobe_row("Outfit", "outfit", Wardrobe.OUTFITS)
	_wardrobe_row("Armor", "armor", Wardrobe.ARMOR)
	_wardrobe_row("Cape", "cape", Wardrobe.CAPES)
	_wardrobe_row("Shoes", "footwear", Wardrobe.FOOTWEAR)
	_wardrobe_row("Gloves", "gloves", Wardrobe.GLOVES)
	_wardrobe_row("Beard", "facial_hair", Wardrobe.FACIAL_HAIR)
	_option("Eyewear", "accessory", ["None", "Glasses"], ["none", "glasses"])
	_page(stack, "Colours")
	_build_outfit_section()
	_page(stack, "Body")
	_build_body_section()
	_build_skin_section()
	_build_hair_section()
	_page(stack, "Export")
	_build_preset_section()
	_build_footer()
	_page(stack, "Motion").hide()
	_build_motion_panel()
	_face_scroll = ScrollContainer.new()
	_face_scroll.hide()
	_face_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.add_child(_face_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_face_scroll.add_child(_beside_scrollbar(_content))
	_build_face_section()
	_content = stack
	reset_view_requested.connect(_show_main)
	hands_view_requested.connect(_show_main)
	feet_view_requested.connect(_show_main)


func _set_margins(left: int, right: int, top: int, bottom: int) -> void:
	_margin.add_theme_constant_override("margin_left", left)
	_margin.add_theme_constant_override("margin_right", right)
	_margin.add_theme_constant_override("margin_top", top)
	_margin.add_theme_constant_override("margin_bottom", bottom)


func _place_side_panel() -> void:
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.anchor_left = 0.02
	_panel.anchor_top = 0.02
	_panel.anchor_right = PANEL_RIGHT
	_panel.anchor_bottom = 0.98


func _build_tabs() -> void:
	_top_bar = HBoxContainer.new()
	_top_bar.hide()
	_shell.add_child(_top_bar)
	_tab_grid = GridContainer.new()
	_tab_grid.columns = 3
	_tab_grid.add_theme_constant_override("h_separation", 6)
	_tab_grid.add_theme_constant_override("v_separation", 6)
	_tab_grid.hide()
	_shell.add_child(_tab_grid)
	for tab: String in TABS:
		var button := _button(tab, _select_tab.bind(tab))
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("pressed", _flat(PRIMARY_COLOR, 6))
		_tab_grid.add_child(button)
		_tab_buttons[tab] = button


## Starts a group of sections. New controls go into it until the next call.
func _page(stack: VBoxContainer, title: String) -> VBoxContainer:
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	stack.add_child(_content)
	if not title.is_empty():
		_pages[title] = _content
	return _content


## Keeps the scrollbar clear of the controls.
func _beside_scrollbar(content: Control) -> MarginContainer:
	var gutter := MarginContainer.new()
	gutter.add_theme_constant_override("margin_right", 10)
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_child(content)
	return gutter


func _build_motion_panel() -> void:
	# Scroll in short windows instead of covering the view buttons.
	var scroll := ScrollContainer.new()
	scroll.name = "AnimationScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.anchor_left = 1.0
	scroll.anchor_right = 1.0
	scroll.offset_left = -183
	scroll.offset_right = -14
	scroll.offset_top = 26
	add_child(scroll)
	_motion_scroll = scroll
	var panel := VBoxContainer.new()
	_motion_list = panel
	panel.name = "Animations"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 6)
	var gutter := _beside_scrollbar(panel)
	_motion_gutter = gutter
	scroll.add_child(gutter)
	# End at the last button so the space below still orbits the camera.
	var fit := func():
		scroll.offset_bottom = minf(scroll.offset_top + gutter.get_combined_minimum_size().y, size.y * VIEWS_TOP - 8)
	resized.connect(fit)
	gutter.minimum_size_changed.connect(fit)
	var title := Label.new()
	title.text = "ANIMATIONS"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", SECTION_COLOR)
	panel.add_child(title)
	var grid := _motion_grid(panel)
	for i in PREVIEWS.size():
		var clip: String = PREVIEWS[i]
		if clip == "fight_idle":
			var heading := Label.new()
			heading.text = "FIGHT"
			heading.add_theme_font_size_override("font_size", 14)
			heading.add_theme_color_override("font_color", SECTION_COLOR)
			panel.add_child(heading)
			grid = _motion_grid(panel)
		var caption := "Stop" if clip.is_empty() else clip.capitalize()
		var button := _button(caption, _preview.bind(clip))
		button.name = caption
		button.custom_minimum_size = Vector2(0, 38)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var color := PRIMARY_COLOR if "pressed" in state else Color("132239")
			if "hover" in state:
				color = color.lightened(0.08)
			var box := _flat(color, 9)
			box.content_margin_left = 15
			button.add_theme_stylebox_override(state, box)
		var key := Label.new()
		key.text = OS.get_keycode_string(SHORTCUTS[i])
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_font_size_override("font_size", 14)
		key.add_theme_color_override("font_color", TEXT_COLOR)
		button.add_child(key)
		key.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		key.position.x -= 16
		_key_labels.append(key)
		grid.add_child(button)
		_motion_buttons[clip] = button


func _motion_grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	_motion_grids.append(grid)
	return grid


func _show_animation(clip: String) -> void:
	for key in _motion_buttons:
		_motion_buttons[key].set_pressed_no_signal(key == clip)


func _preview(clip: String) -> void:
	if clip.is_empty():
		_character.stop_animation(true)
	else:
		_character.play_animation(clip)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	if event.is_command_or_control_pressed() and not event.alt_pressed:
		if event.keycode == KEY_Z or event.keycode == KEY_Y:
			_step_history(event.keycode == KEY_Y or event.shift_pressed)
			get_viewport().set_input_as_handled()
		return
	if event.echo or event.alt_pressed or event.ctrl_pressed or event.meta_pressed:
		return
	var index := SHORTCUTS.find(event.keycode)
	if index >= 0:
		_preview(PREVIEWS[index])
		get_viewport().set_input_as_handled()


func _build_header() -> void:
	switcher = Switcher.new()
	switcher.setup(Switcher.CHARACTER, _session)
	switcher.custom_minimum_size.y = 42
	switcher.add_theme_font_size_override("font_size", 20)
	_content.add_child(switcher)

	var row := HBoxContainer.new()
	_header_row = row
	var randomize := _button("Randomize look", Callable(self, "_randomize"))
	randomize.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	randomize.add_theme_stylebox_override("normal", _flat(PRIMARY_COLOR, 8))
	randomize.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 8))
	randomize.add_theme_stylebox_override("pressed", _flat(PRIMARY_PRESSED, 8))
	randomize.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(randomize)
	var reset := _button("Reset", _reset)
	reset.custom_minimum_size = Vector2(74, 38)
	row.add_child(reset)
	_reset_button = reset
	_content.add_child(row)
	_build_history_row()

	var edit := _button("Edit face", _edit_face)
	edit.custom_minimum_size.y = 36
	_content.add_child(edit)
	_edit_button = edit
	var sprites := _button("Export 2D sprites…", _open_sprites)
	sprites.custom_minimum_size.y = 36
	_content.add_child(sprites)
	_sprites_button = sprites


func _build_history_row() -> void:
	var row := HBoxContainer.new()
	_history_rows.append(row)
	var undo := _button("Undo", _step_history.bind(false))
	undo.tooltip_text = "Ctrl+Z"
	_undo_buttons.append(undo)
	var redo := _button("Redo", _step_history.bind(true))
	redo.tooltip_text = "Ctrl+Y or Ctrl+Shift+Z"
	_redo_buttons.append(redo)
	for button: Button in [undo, redo]:
		button.disabled = true
		button.custom_minimum_size.y = 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	_content.add_child(row)


func _open_sprites() -> void:
	if _sprite_dialog == null:
		_sprite_dialog = SpriteDialog.new()
		_sprite_dialog.visible = false
		_sprite_dialog.character = _character
		add_child(_sprite_dialog)
	_sprite_dialog.popup_centered()


func _soldier_kit(id: String) -> void:
	var p := _params.duplicate()
	var heavy := id == "siege"
	p.outfit = "vector" if heavy else "patrol"
	p.armor = id
	p.hat = "sentinel"
	p.cape = "none"
	p.gloves = "pulse"
	p.footwear = "mag"
	p.sleeve_length = 1.0
	p.bottom_length = 1.0
	p.top_color = Color("303c50") if heavy else Color("536753")
	p.bottom_color = Color("242c38") if heavy else Color("303e38")
	p.armor_color = Color("7894aa") if heavy else Color("657348")
	p.hat_color = p.armor_color
	p.glove_color = p.bottom_color
	p.shoe_color = p.bottom_color
	set_params(p)


func _build_body_section() -> void:
	_section("Body")
	_slider("Height", 1.45, 2.05, 0.01, "height", "%.2f m")
	_slider("Build", 0.0, 1.0, 0.01, "build", "%.0f%%")
	_slider("Head size", 0.82, 1.18, 0.01, "head_size", "%.2f×")


func _build_skin_section() -> void:
	_section("Skin")
	_color("Skin tone", "skin", Palettes.SKIN)


func _build_hair_section() -> void:
	_section("Hair")
	_option("Cut", "hair_style", ["Bald", "Short", "Bob", "Long", "Ponytail", "Curly"],
			["bald", "short", "bob", "long", "ponytail", "curly"])
	_color("Colour", "hair_color", Palettes.HAIR)


func _build_face_section() -> void:
	var row := HBoxContainer.new()
	_content.add_child(row)
	var done := _button("Done", reset_view_requested.emit)
	done.add_theme_stylebox_override("normal", _flat(PRIMARY_COLOR, 8))
	row.add_child(done)
	_done_button = done
	row.add_child(_button("Reset face", _reset_face))
	for item in row.get_children():
		item.custom_minimum_size.y = 36
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_history_row()
	_section("Face shape")
	_wardrobe_row("Shape", "face_shape", CharacterParams.FACE_SHAPES)
	_face_slider("Jaw width", "jaw_width")
	_face_slider("Chin length", "chin_length")
	_section("Eyes")
	_wardrobe_row("Shape", "eye_shape", CharacterParams.EYE_SHAPES)
	_face_slider("Size", "eye_size")
	_face_slider("Spacing", "eye_spacing")
	_face_slider("Tilt", "eye_tilt")
	_color("Eye colour", "eye_color", Palettes.EYES)
	_section("Mouth")
	_wardrobe_row("Style", "mouth_style", CharacterParams.MOUTHS)
	_face_slider("Width", "mouth_width")
	_face_slider("Height", "mouth_height")
	_section("Eyebrows")
	_wardrobe_row("Style", "brow_style", CharacterParams.BROWS)
	_face_slider("Height", "brow_height")
	_face_slider("Thickness", "brow_thickness")
	_face_slider("Tilt", "brow_tilt")


func _face_slider(label: String, prop: String) -> void:
	var limits: Vector2 = CharacterParams.FACE_RANGES[prop]
	var tilt := prop.ends_with("_tilt")
	_slider(label, limits.x, limits.y, 1.0 if tilt else 0.01, prop, "%.0f°" if tilt else "%.0f%%")


func _edit_face() -> void:
	if _portrait:
		_select_tab("Face")
		return
	_main_scroll.hide()
	_face_scroll.show()
	_focus_face()


func _focus_face() -> void:
	if _character == null:
		return
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	face_view_requested.emit()


func _show_main() -> void:
	if _portrait:
		return # The tabs decide what the sheet shows.
	_face_scroll.hide()
	_main_scroll.show()


func _reset_face() -> void:
	_params.copy_face(CharacterParams.new())
	set_params(_params)


func _build_outfit_section() -> void:
	_section("Colours & fit")
	_color("Fabric", "top_color", Palettes.TOPS)
	_color("Contrast", "bottom_color", Palettes.BOTTOMS)
	_color("Armor", "armor_color", [Color("60788b"), Color("c7d3db"), Color("384334"),
		Color("ba9464"), Color("c44231"), Color("235776"), Color("55506a"), Color("252c36")])
	_color("Hat", "hat_color", DYES)
	_color("Cape", "cape_color", DYES)
	_color("Shoes", "shoe_color", LEATHERS)
	_color("Gloves", "glove_color", LEATHERS)
	_color("Beard", "beard_color", Palettes.HAIR)
	_slider("Sleeve length", 0.0, 1.0, 0.01, "sleeve_length", "%.0f%%")
	_slider("Hem length", 0.0, 1.0, 0.01, "bottom_length", "%.0f%%")


func _build_preset_section() -> void:
	_section("Presets")
	var row := HBoxContainer.new()
	_slot_button = OptionButton.new()
	_slot_button.add_item("A", 0)
	_slot_button.add_item("B", 1)
	_slot_button.add_item("C", 2)
	_slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_slot_button)
	row.add_child(_button("Save", Callable(self, "_save_preset")))
	_load_button = _button("Load", Callable(self, "_load_preset"))
	row.add_child(_load_button)
	_slot_button.item_selected.connect(_update_load.unbind(1))
	_update_load()
	_content.add_child(row)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", MUTED_COLOR)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_status_label)


func _inspect_hands() -> void:
	# Raised or swinging hands can be outside the close-up frame.
	if _character.is_playing() and not _character.is_playing("idle"):
		_character.stop_animation()
	hands_view_requested.emit()


func _build_footer() -> void:
	var export_button := _button("Export character (.tscn)", Callable(self, "_export_scene"))
	export_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(export_button)
	if not OS.has_feature("web"):
		_export_folder = _button("Show export in folder", func():
			OS.shell_show_in_file_manager(ProjectSettings.globalize_path(_export_folder.get_meta("path"))))
		_export_folder.hide()
		_content.add_child(_export_folder)

	var hint := Label.new()
	hint.text = "Drag to orbit  /  Scroll to zoom"
	_hint = hint
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.295
	hint.anchor_top = 0.945
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", TEXT_COLOR)
	add_child(hint)
	var place_hint := func():
		hint.offset_left = maxf(0.0, _panel.get_rect().end.x + 14.0 - hint.anchor_left * size.x)
	_panel.resized.connect(place_hint)
	place_hint.call_deferred()

	var views := HBoxContainer.new()
	_views = views
	_place_views()
	views.add_theme_constant_override("separation", 8)
	views.add_child(_button("Face", _edit_face))
	views.add_child(_button("Hands", _inspect_hands))
	views.add_child(_button("Feet", feet_view_requested.emit))
	views.add_child(_button("Full body", reset_view_requested.emit))
	for button in views.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(views)


func _place_views() -> void:
	_views.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_views.anchor_left = 0.67
	_views.anchor_right = 0.98
	_views.anchor_top = VIEWS_TOP
	_views.anchor_bottom = 0.98


# --- Control helpers ----------------------------------------------------

func _section(title: String) -> void:
	var label := Label.new()
	label.text = title.to_upper()
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", SECTION_COLOR)
	_content.add_child(label)
	_content.add_child(HSeparator.new())


func _slider(title: String, min_value: float, max_value: float, step: float, prop: String, fmt: String) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var value_label := Label.new()
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.custom_minimum_size = Vector2(66, 0)
	row.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = clampf(float(_params.get(prop)), min_value, max_value)
	slider.value_changed.connect(_on_slider.bind(prop, fmt, value_label))
	row.add_child(slider)

	_content.add_child(row)
	_sliders[prop] = slider
	_value_labels[prop] = value_label
	_value_formats[prop] = fmt
	value_label.text = _format_value(fmt, _params.get(prop))


func _color(title: String, prop: String, swatches: Array[Color]) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(52, 32)
	picker.color = _params.get(prop)
	picker.color_changed.connect(_on_color.bind(prop))
	row.add_child(picker)
	_content.add_child(row)
	_pickers[prop] = picker

	var swatch_row := HBoxContainer.new()
	for swatch in swatches:
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(26, 26)
		chip.set_meta("swatch", true)
		chip.tooltip_text = "#%s" % swatch.to_html()
		chip.add_theme_stylebox_override("normal", _flat(swatch, 6))
		chip.add_theme_stylebox_override("hover", _flat(swatch.lightened(0.14), 6))
		chip.pressed.connect(_on_swatch.bind(prop, swatch))
		swatch_row.add_child(chip)
	_content.add_child(swatch_row)


func _wardrobe_row(title: String, prop: String, catalog: Dictionary) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 57
	row.add_child(label)
	var values: Array[String] = []
	values.assign(catalog.keys())
	var option := OptionButton.new()
	option.name = prop.capitalize() + "Style"
	option.fit_to_longest_item = false
	option.clip_text = true
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for id in values:
		option.add_item(catalog[id])
	option.select(values.find(_params.get(prop)))
	option.item_selected.connect(_on_option.bind(prop, values))
	var prev := _button("<", _cycle.bind(prop, -1))
	var next := _button(">", _cycle.bind(prop, 1))
	for button in [prev, next]:
		_cycle_buttons.append(button)
		button.custom_minimum_size = Vector2(29, 36)
		button.add_theme_stylebox_override("normal", _flat(Color("223550"), 6))
		button.add_theme_stylebox_override("hover", _flat(PRIMARY_HOVER, 6))
	prev.tooltip_text = "Previous " + title.to_lower()
	next.tooltip_text = "Next " + title.to_lower()
	row.add_child(prev)
	row.add_child(option)
	row.add_child(next)
	_content.add_child(row)
	_options[prop] = {"button": option, "values": values}


func _cycle(prop: String, direction: int) -> void:
	var option: OptionButton = _options[prop].button
	var index := posmod(option.selected + direction, option.item_count)
	option.select(index)
	_on_option(index, prop, _options[prop].values)


func _option(title: String, prop: String, labels: Array[String], values: Array[String]) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(96, 0)
	row.add_child(label)

	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in labels.size():
		option.add_item(labels[i], i)
	var index := values.find(_params.get(prop))
	if index < 0:
		index = 0
	option.select(index)
	option.item_selected.connect(_on_option.bind(prop, values))
	row.add_child(option)
	_content.add_child(row)
	_options[prop] = {"button": option, "labels": labels, "values": values}
	return row


func _button(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callable)
	return button


func _flat(color: Color, radius: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	return box


# --- Callbacks ----------------------------------------------------------

func _on_slider(value: float, prop: String, fmt: String, value_label: Label) -> void:
	if _suspend:
		return
	_params.set(prop, value)
	value_label.text = _format_value(fmt, value)
	_apply(prop)


func _on_color(color: Color, prop: String) -> void:
	if _suspend:
		return
	_params.set(prop, color)
	_apply(prop)


func _on_swatch(prop: String, color: Color) -> void:
	_suspend = true
	_params.set(prop, color)
	_pickers[prop].color = color
	_suspend = false
	_apply()


func _on_option(index: int, prop: String, values: Array[String]) -> void:
	if _suspend or index < 0 or index >= values.size():
		return
	_params.set(prop, values[index])
	_apply()


func _format_value(fmt: String, value: float) -> String:
	return fmt % (value * 100.0 if fmt.ends_with("%%") else value)


func _refresh_labels() -> void:
	for prop in _value_labels:
		var label := _value_labels[prop] as Label
		if label == null:
			continue
		var fmt: String = _value_formats.get(prop, "%.2f")
		label.text = _format_value(fmt, _params.get(prop))


## [param merge_key] names the control when an edit arrives as a stream.
func _apply(merge_key := "") -> void:
	_record(merge_key)
	if _character != null:
		_character.set_params(_params)
	emit_signal("params_changed", _params.duplicate())


# --- History ------------------------------------------------------------

func _record(merge_key: String) -> void:
	var now := Time.get_ticks_msec()
	if _recorded != null and not _restoring:
		if _recorded.to_dict() == _params.to_dict():
			return
		if merge_key.is_empty() or merge_key != _merge_key or now - _merge_time > MERGE_MS:
			_history.append(_recorded)
			if _history.size() > HISTORY_LIMIT:
				_history.pop_front()
		_future.clear()
	_merge_key = merge_key
	_merge_time = now
	_recorded = _params.duplicate()
	_update_history()


func _step_history(redo: bool) -> void:
	var source := _future if redo else _history
	if source.is_empty():
		return
	(_history if redo else _future).append(_recorded)
	_restoring = true
	set_params(source.pop_back())
	_restoring = false
	_status_label.text = "Redone" if redo else "Undone"


func _update_history() -> void:
	for button in _undo_buttons:
		button.disabled = _history.is_empty()
	for button in _redo_buttons:
		button.disabled = _future.is_empty()


# --- Actions ------------------------------------------------------------

func _update_load() -> void:
	_load_button.disabled = not PresetStore.exists(PresetStore.SLOTS[_slot_index()])



func _reset() -> void:
	set_params(CharacterParams.new())
	_status_label.text = "Reset to defaults"


func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var fresh := CharacterParams.new()
	fresh.body_style = _params.body_style
	fresh.height = rng.randf_range(1.55, 1.95)
	fresh.build = rng.randf_range(0.25, 0.85)
	fresh.head_size = rng.randf_range(0.9, 1.12)
	fresh.skin = Palettes.SKIN[rng.randi_range(0, Palettes.SKIN.size() - 1)]
	fresh.hair_style = Palettes.HAIR_STYLES[rng.randi_range(0, Palettes.HAIR_STYLES.size() - 1)]
	fresh.hair_color = Palettes.HAIR[rng.randi_range(0, Palettes.HAIR.size() - 1)]
	for prop in CharacterParams.FACE_STYLES:
		fresh.set(prop, CharacterParams.FACE_STYLES[prop].keys().pick_random())
	for prop in CharacterParams.FACE_RANGES:
		var limits: Vector2 = CharacterParams.FACE_RANGES[prop]
		var step := 1.0 if prop.ends_with("_tilt") else 0.01
		fresh.set(prop, snappedf(lerpf(limits.x, limits.y, rng.randf_range(0.18, 0.82)), step))
	fresh.eye_color = Palettes.EYES[rng.randi_range(0, Palettes.EYES.size() - 1)]
	var outfit: Array = Palettes.OUTFIT_PAIRS[rng.randi_range(0, Palettes.OUTFIT_PAIRS.size() - 1)]
	fresh.top_color = outfit[0]
	fresh.bottom_color = outfit[1]
	fresh.sleeve_length = rng.randf_range(0.15, 1.0)
	fresh.bottom_length = rng.randf_range(0.55, 1.0)
	fresh.accessory = "glasses" if rng.randf() < 0.22 else "none"
	fresh.hat = Wardrobe.HATS.keys().pick_random()
	fresh.outfit = Wardrobe.OUTFITS.keys().pick_random()
	fresh.cape = Wardrobe.CAPES.keys().pick_random() if rng.randf() < 0.56 else "none"
	fresh.hat_color = fresh.top_color if rng.randf() < 0.5 else DYES.pick_random()
	fresh.cape_color = DYES.pick_random()
	fresh.footwear = Wardrobe.FOOTWEAR.keys().pick_random()
	fresh.gloves = Wardrobe.GLOVES.keys().pick_random() if rng.randf() < 0.65 else "none"
	fresh.facial_hair = Wardrobe.FACIAL_HAIR.keys().pick_random() if rng.randf() < 0.35 else "none"
	fresh.shoe_color = LEATHERS.pick_random()
	fresh.glove_color = fresh.shoe_color if rng.randf() < 0.7 else fresh.top_color
	fresh.beard_color = fresh.hair_color
	set_params(fresh)
	_status_label.text = "Randomized"


func _save_preset() -> void:
	var index := _slot_index()
	var slot := PresetStore.SLOTS[index]
	if PresetStore.save(slot, _params):
		_status_label.text = "Saved to slot %s" % slot
	else:
		_status_label.text = "Could not save preset"
	_update_load()


func _load_preset() -> void:
	var index := _slot_index()
	var slot := PresetStore.SLOTS[index]
	var loaded: CharacterParams = PresetStore.load(slot)
	if loaded == null:
		_status_label.text = ("Slot %s could not be read" if PresetStore.exists(slot) else "Slot %s is empty") % slot
		return
	set_params(loaded)
	_status_label.text = "Loaded slot %s" % slot


func _slot_index() -> int:
	var selected := _slot_button.selected
	if selected < 0 or selected >= _slot_button.item_count:
		return 0
	return _slot_button.get_item_id(selected)


func _export_scene() -> void:
	if _character == null:
		return
	# Save the generated rig and clips without the script that builds them again.
	var avatar := _character.export_copy()
	for child in avatar.find_children("*", "", true, false):
		child.owner = avatar
	var packed := PackedScene.new()
	var error := packed.pack(avatar)
	avatar.free()
	# The date keeps exports from different sessions apart.
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "user://character_%s_%d.tscn" % [stamp, Time.get_ticks_msec()]
	if error == OK:
		error = ResourceSaver.save(packed, path)
	if error == OK:
		_status_label.text = "Exported %s" % path.get_file()
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(path), path.get_file(), "text/plain")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			_export_folder.set_meta("path", path)
			_export_folder.show()
	else:
		_status_label.text = "Export failed (error %d)" % error
