class_name StudioKit
extends RefCounted
## Shared control factories for every generator studio (phase 5 shell).
## Controls use the same look and touch sizing so the four studios feel alike
## and stay usable on phones.

## One control standard for every studio: tall enough for a thumb and large
## text for readability. Every button, option, slider and picker uses it.
const CONTROL_MIN := 54.0
const CONTROL_FONT := 18
## Smallest height for a touch target, in pixels (same as the control standard).
const TOUCH_MIN := CONTROL_MIN
const LABEL_COLOR := Color("c5d5dd")
const BUTTON_FILL := Color("203047")
const BUTTON_HOVER := Color("324a62")
const BUTTON_ON := Color("136d6e")
const BUTTON_ON_HOVER := Color("177b7d")
const FONT_SIZE := CONTROL_FONT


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
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	b.add_theme_stylebox_override("normal", box(BUTTON_FILL))
	b.add_theme_stylebox_override("hover", box(BUTTON_HOVER))
	b.add_theme_stylebox_override("pressed", box(BUTTON_ON))
	b.add_theme_stylebox_override("hover_pressed", box(BUTTON_ON_HOVER))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Applies the shared control size and font to any existing control.
static func control(c: Control) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, CONTROL_MIN)
	c.add_theme_font_size_override("font_size", CONTROL_FONT)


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
