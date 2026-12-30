class_name StudioKit
extends RefCounted
## Shared control factories for every generator studio (phase 5 shell).
## Controls use the same look and touch sizing so the four studios feel alike
## and stay usable on phones.

## One control standard for every studio, taken from the character creator
## (36 px controls, 14 pt text). Every button, option, slider and picker uses it.
const CONTROL_MIN := 36.0
const CONTROL_FONT := 14
## Smallest height for a touch target, in pixels (same as the control standard).
const TOUCH_MIN := CONTROL_MIN
const LABEL_COLOR := Color(0.84, 0.87, 0.93)
const BUTTON_FILL := Color("223550")
const BUTTON_HOVER := Color("2c456a")
const BUTTON_ON := Color("14757c")
const BUTTON_ON_HOVER := Color("16888d")
const FONT_SIZE := CONTROL_FONT
const PANEL_FILL := Color("111d30")
const SLIDER_TRACK := Color("536681")
## Portrait sheet width, in points, that the controls are sized for.
const SHEET_WIDTH := 500.0


## Rounded panel background with a content margin.
static func box(color: Color, pad := 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	style.set_content_margin_all(pad)
	return style


## Full-width button at least [constant TOUCH_MIN] tall. Connects [param action]
## to pressed and adds the button to [param parent].
static func button(parent: Control, title: String, action: Callable, toggle := false) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = TOUCH_MIN
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	style_button(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Shared button look. Only fills states the caller has not styled already.
static func style_button(b: Button) -> void:
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	var states := {"normal": BUTTON_FILL, "hover": BUTTON_HOVER, "pressed": BUTTON_ON, "hover_pressed": BUTTON_ON_HOVER}
	for state in states:
		if not b.has_theme_stylebox_override(state):
			b.add_theme_stylebox_override(state, box(states[state]))


## Shared popup-menu look for an OptionButton's list.
static func style_popup(menu: PopupMenu) -> void:
	menu.add_theme_font_size_override("font_size", CONTROL_FONT)
	menu.add_theme_stylebox_override("panel", box(PANEL_FILL, 6))
	menu.add_theme_stylebox_override("hover", box(BUTTON_HOVER))


## Applies the shared control size, font and look to any existing control.
static func control(c: Control) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, CONTROL_MIN)
	c.add_theme_font_size_override("font_size", CONTROL_FONT)
	if c is Button:
		style_button(c)
	if c is OptionButton:
		style_popup(c.get_popup())
	if c is HSlider:
		var track := StyleBoxFlat.new()
		track.bg_color = SLIDER_TRACK
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		c.add_theme_stylebox_override("slider", track)


## Scales the whole window on phones and browsers so every studio's controls
## come out the same physical size. Desktop windows keep their own size.
static func fit_window(window: Window) -> void:
	var web := OS.has_feature("web")
	if not web and not OS.has_feature("mobile"):
		return
	var pixels := Vector2(window.size)
	var portrait := pixels.y > pixels.x
	var density := float(JavaScriptBridge.eval("window.devicePixelRatio || 1")) if web else DisplayServer.screen_get_scale()
	var wanted := pixels.x / SHEET_WIDTH if portrait else minf(pixels.x / 1280.0, pixels.y / 720.0)
	var factor := clampf(wanted, 1.0, maxf(1.0, density))
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_size = Vector2i.ZERO
		window.content_scale_factor = factor


## Caption label in the shared colour.
static func label(parent: Control, text: String) -> Label:
	var caption := Label.new()
	caption.text = text
	caption.add_theme_font_size_override("font_size", FONT_SIZE)
	caption.add_theme_color_override("font_color", LABEL_COLOR)
	parent.add_child(caption)
	return caption


## Horizontal row with the shared spacing.
static func row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	parent.add_child(line)
	return line
