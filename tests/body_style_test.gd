extends SceneTree
## Exercise both proportions on the same live rig, including its exported copy.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	_check(CharacterParams.parse({"version": 4}).body_style == "stylized", "Legacy style changed")
	_check(not CharacterParams.parse({"body_style": "missing"}).is_natural(), "Unknown style")
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui: CreatorUI = main.get_node("Overlay/UI")
	var avatar: Character = main.get_node("CharacterRoot")
	var player: AnimationPlayer = avatar.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var base := CharacterParams.new()
	base.hair_style = "bob"
	base.accessory = "glasses"
	base.footwear = "hiking"
	base.outfit = "astral"
	base.cape = "night"
	base.mouth_style = "laugh"
	base.eye_shape = "almond"
	ui.set_params(base)
	avatar.stop_animation()
	avatar._rebuild()
	var old_head := avatar._head.scale
	var old_boot: Vector3 = avatar._legs.r.boot.scale
	var old_arm: Vector3 = avatar._arms.l.rest.scale
	ui._cycle("body_style", 1)
	avatar._rebuild()
	var p := ui.get_params()
	_check(p.is_natural() and avatar.get_params().is_natural(), "Style selector")
	_check(CharacterParams.parse(p.to_dict()).to_dict() == p.to_dict(), "Style preset")
	_check(avatar._head.scale.y < 0.6 * old_head.y, "Head not resized")
	_check(avatar._head.get_node("Eyes/LidsLeft").visible and not avatar._head.get_node("Eyes/Left").visible,
		"Wrong eye geometry")
	_check(avatar._head.get_node("UpperLip").visible and avatar._head.get_node("Glasses").visible, "Face fit")
	_check(avatar._arms.r.hand.has_node("Finger4"), "Missing fourth finger")
	var boot: Vector3 = avatar._legs.r.boot.scale
	p.build = 1.0
	ui.set_params(p)
	avatar._rebuild()
	p.build = base.build
	ui.set_params(p)
	avatar._rebuild()
	_check(avatar._legs.r.boot.scale.is_equal_approx(boot), "Repeated boot scaling")

	var copy := avatar.export_copy()
	root.add_child(copy)
	var exported: AnimationPlayer = copy.get_node("AnimationPlayer")
	exported.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var head := copy.get_node(Character.Motion.NECK + "/Head")
	_check(head.get_node("Eyes/LidsRight").mesh != null and head.get_node("LowerLip").visible, "Missing face")
	var left: Node3D = copy.get_node(avatar.get_path_to(avatar._legs.l.foot))
	var right: Node3D = copy.get_node(avatar.get_path_to(avatar._legs.r.foot))
	for clip: String in Character.Motion.DURATIONS:
		exported.play(clip, 0)
		var anim := exported.get_animation(clip)
		var error := 0.0
		for frame in 40:
			exported.seek(anim.length * frame / 40.0, true)
			var sole := minf(left.global_position.y, right.global_position.y) - left.global_basis.y.length() * Character.Motion.ANKLE
			error = maxf(error, -sole if clip == "jump" else absf(sole))
		_check(error < 0.005, "Foot contact in %s off by %f m" % [clip, error])
	copy.free()

	avatar.play_animation("walk")
	player.advance(0.4)
	ui._cycle("body_style", 1)
	avatar._rebuild()
	_check(avatar.is_playing("walk"), "Style interrupted playback")
	_check(ui.get_params().to_dict() == base.to_dict(), "Switching style changed selections")
	_check(avatar._head.scale.is_equal_approx(old_head) and avatar._head.get_node("Eyes/Left").visible
		and not avatar._head.get_node("UpperLip").visible, "Stylized face did not return")
	_check(avatar._legs.r.boot.scale.is_equal_approx(old_boot) and avatar._arms.l.rest.scale.is_equal_approx(old_arm),
		"Stylized proportions did not return")
	ui._cycle("body_style", 1)
	ui._randomize()
	ui._reset_face()
	_check(ui.get_params().is_natural(), "Randomize or reset face changed style")
	print("Body style checks finished with %d failures" % failures)
	quit(1 if failures else 0)
