extends SceneTree
## Beard follows hair colour until the user picks their own; teeth and tongue warm with the skin.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	# Parameters: the beard links to the hair until it is set on its own.
	var p := CharacterParams.new()
	_check(p.beard_follows_hair, "Beard should follow hair by default")
	p.hair_color = Color("aa3300")
	p = p.normalize()
	_check(p.beard_color == Color("aa3300"), "Linked beard should take the hair colour")
	p.beard_follows_hair = false
	p.beard_color = Color("112233")
	p.hair_color = Color("00ff00")
	p = p.normalize()
	_check(p.beard_color == Color("112233"), "Unlinked beard should keep its own colour")

	# Saves keep the flag and the colour.
	var q := CharacterParams.parse(p.to_dict())
	_check(not q.beard_follows_hair and q.beard_color == Color("112233"), "Beard link did not round-trip")
	# Older saves: a beard that differed from the hair was a choice; a matching one was the default.
	_check(not CharacterParams.parse({"hair_color": "ff0000", "beard_color": "00ff00"}).beard_follows_hair,
		"Legacy differing beard should stay unlinked")
	_check(CharacterParams.parse({"hair_color": "ff0000", "beard_color": "ff0000"}).beard_follows_hair,
		"Legacy matching beard should stay linked")

	# Teeth warm with the skin.
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var character: Character = main.get_node("CharacterRoot")
	var light := CharacterParams.new()
	light.skin = Color("f2c7a5")
	character.set_params(light)
	character._rebuild()
	var teeth_light: Color = character._head.get_node("Teeth").material_override.albedo_color
	var dark := CharacterParams.new()
	dark.skin = Color("5a3420")
	character.set_params(dark)
	character._rebuild()
	var teeth_dark: Color = character._head.get_node("Teeth").material_override.albedo_color
	_check(not teeth_light.is_equal_approx(teeth_dark), "Teeth colour should change with skin")
	_check(teeth_dark.is_equal_approx(Color("fff8eb").lerp(dark.skin, 0.08)), "Teeth should blend 8% toward skin")

	# Creator: the picker and checkbox keep the beard in step with the hair.
	var ui: CreatorUI = main.get_node("Overlay/UI")
	var base := CharacterParams.new()
	ui.set_params(base)
	ui._on_color(Color("aa3300"), "hair_color")
	_check(ui._params.beard_color == Color("aa3300"), "Hair change should move a linked beard")
	ui._on_color(Color("0000ff"), "beard_color")
	_check(not ui._params.beard_follows_hair, "Picking a beard colour should unlink it")
	ui._on_color(Color("00aa00"), "hair_color")
	_check(ui._params.beard_color == Color("0000ff"), "Hair change should leave an unlinked beard alone")
	ui._on_beard_link(true)
	_check(ui._params.beard_color == Color("00aa00") and ui._beard_link.button_pressed,
		"Re-linking should copy the hair colour")

	print("Beard and mouth link checks: %d failures" % failures)
	quit(failures)
