extends OptionButton
## Studio title that doubles as the menu for moving between the creators.
## Each studio's design and undo history are kept until the app closes.

const StudioKit = preload("res://scripts/common/studio_kit.gd")
const MECH := "res://scenes/mech_studio.tscn"
const CHARACTER := "res://scenes/main.tscn"
const CREATURE := "res://scenes/creature_studio.tscn"
const ALIEN := "res://scenes/alien_studio.tscn"
const SEA := "res://scenes/sea_studio.tscn"
## Paths rather than preloads: every one of these scenes contains this menu.
const STUDIOS := {MECH: "Mech Studio", CHARACTER: "Character Creator", CREATURE: "Creature Studio",
	ALIEN: "Alien Generator", SEA: "Sea Creature Studio"}

func _ready() -> void:
	_fit()
	# A method on this node, so the connection ends when this studio is freed.
	get_window().size_changed.connect(_fit)


func _fit() -> void:
	StudioKit.fit_window(get_window())


## Scene path -> the state that studio returned from its capture callback.
static var sessions := {}

var _scene: String
var _capture: Callable


## [param capture] returns a Dictionary the studio can restore itself from.
func setup(scene: String, capture: Callable) -> void:
	_scene = scene
	_capture = capture
	tooltip_text = "Switch creator"
	fit_to_longest_item = false
	clip_text = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for path: String in STUDIOS:
		add_item(STUDIOS[path])
	select(STUDIOS.keys().find(scene))
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("2c456a") if state == "hover" else Color("223550")
		box.set_corner_radius_all(6)
		box.content_margin_left = 10
		box.content_margin_right = 8
		add_theme_stylebox_override(state, box)
	item_selected.connect(_switch)


func _switch(index: int) -> void:
	var target: String = STUDIOS.keys()[index]
	if target == _scene:
		return
	sessions[_scene] = _capture.call()
	var error := get_tree().change_scene_to_file(target)
	if error != OK:
		push_error("Could not open %s: %s" % [target, error_string(error)])
		select(STUDIOS.keys().find(_scene))
