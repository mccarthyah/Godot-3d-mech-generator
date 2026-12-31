extends SceneTree
## Run after import with godot --headless --script res://tests/wardrobe_test.gd

const Catalog = preload("res://scripts/wardrobe_catalog.gd")
const HEAD := Character.Motion.NECK + "/Head"
const CAPE := Character.Motion.CHEST + "/CapePivot/Cape"
const SKIRT := Character.Motion.HIP + "/SkirtPivot/Skirt"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var legacy := CharacterParams.parse({"version": 1, "accessory": "cap", "top_color": "328070"})
	_check(legacy.hat == "cap" and legacy.accessory == "none", "Legacy cap lost")
	_check(legacy.hat_color == legacy.top_color, "Legacy cap colour lost")
	var invalid := CharacterParams.parse({"hat": "missing", "cape": "missing", "outfit": "missing"})
	_check(invalid.hat == "none" and invalid.cape == "none" and invalid.outfit == "hoodie", "Invalid styles")

	_check_damaged_saves()

	var old := CharacterParams.parse({"version": 2, "hat": "dragon", "outfit": "ember", "hair_color": "bd5522"})
	_check(old.footwear == "sneakers" and old.gloves == "none" and old.facial_hair == "none", "Legacy defaults")
	_check(old.beard_color == old.hair_color and old.hat == "dragon", "Old colours or hat lost")
	var unknown := CharacterParams.parse({"footwear": "?", "gloves": "?", "facial_hair": "?"})
	_check(unknown.footwear == "sneakers" and unknown.gloves == "none" and unknown.facial_hair == "none", "Bad styles")
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var avatar: Character = scene.get_node("CharacterRoot")
	var ui: CreatorUI = scene.get_node("Overlay/UI")
	_check_history(ui, avatar)
	_check_export(ui)
	ui.set_params(CharacterParams.new())
	avatar.play_animation("idle")
	var player: AnimationPlayer = avatar.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var counts := {"hat": 28, "outfit": 23, "armor": 8, "cape": 6, "gloves": 12, "footwear": 12, "facial_hair": 11}
	for prop in counts:
		var picker: OptionButton = ui._options[prop].button
		_check(picker.item_count >= counts[prop], "Missing entries in " + prop)
		ui._cycle(prop, -1)
		_check(picker.selected == picker.item_count - 1, "Previous failed for " + prop)
		ui._cycle(prop, 1)
		_check(picker.selected == 0, "Next failed for " + prop)

	var camera: CameraController = scene.get_node("CameraRig")
	ui.feet_view_requested.emit()
	_check(camera.position.y < 0.3, "Feet view not centred on shoes")
	ui.hands_view_requested.emit()
	_check(camera.position.x > 0.2 and camera.position.y > 0.5, "Hands view not centred on hand")
	var beard := avatar.get_node(HEAD + "/FacialHair")
	var hats := avatar.get_node(HEAD + "/Headwear")
	var cape := avatar.get_node(CAPE)
	var skirt := avatar.get_node(SKIRT)
	var p := CharacterParams.new()
	p.accessory = "glasses"
	avatar.play_animation("walk")
	for i in Catalog.HATS.size():
		p.hat = Catalog.HATS.keys()[i]
		p.cape = Catalog.CAPES.keys()[i % Catalog.CAPES.size()]
		p.outfit = Catalog.OUTFITS.keys()[i % Catalog.OUTFITS.size()]
		p.footwear = Catalog.FOOTWEAR.keys()[i % Catalog.FOOTWEAR.size()]
		p.gloves = Catalog.GLOVES.keys()[i % Catalog.GLOVES.size()]
		p.facial_hair = Catalog.FACIAL_HAIR.keys()[i % Catalog.FACIAL_HAIR.size()]
		p.build = float(i % 2)
		p.head_size = 1.18 if p.build else 0.82
		p.sleeve_length = p.build
		p.bottom_length = 1.0 - p.build
		ui.set_params(p)
		await process_frame
		await process_frame
		player.advance(0.1)
		_check(avatar.is_playing("walk"), "Outfit change interrupted walk")
		var closed := p.hat == "sentinel" or p.hat in Catalog.ENEMY_KITS
		_check(avatar.get_node(HEAD + "/Glasses").visible != closed, "Glasses visibility under " + p.hat)
		_check(avatar.get_node(HEAD + "/Cap").visible == (p.hat == "cap"), "Cap visibility")
		_check((hats.get_child_count() > 0) == (i >= 2), "Wrong hat geometry for " + p.hat)
		_check((cape.get_child_count() > 0) == (p.cape != "none"), "Wrong cape geometry for " + p.cape)
		_check(skirt.get_meta("style") == p.outfit, "Wrong garment " + p.outfit)
		_check(beard.get_meta("style") == p.facial_hair, "Wrong beard")
		_check((beard.get_child_count() > 0) == (p.facial_hair != "none"), "Missing beard geometry")
		for side in ["l", "r"]:
			var hand: Node3D = avatar._arms[side].hand
			var foot: Node3D = avatar._legs[side].foot
			var boot: Node3D = avatar._legs[side].boot
			_check(hand.get_meta("style") == p.gloves and hand.has_node("Palm"), "Wrong glove")
			_check(hand.has_node("Cuff") == (p.gloves != "none"), "Glove cuff mismatch")
			_check(foot.get_meta("style") == p.footwear, "Wrong footwear")
			_check(boot.has_node("Shaft") == (p.footwear in ["pirate", "hiking", "snow", "armour", "mag"]), "Boot shaft")
			var sole: MeshInstance3D = foot.get_node("Sole")
			_check(is_equal_approx(sole.get_aabb().position.y, -Character.Motion.ANKLE), "Sole height")
		var hem: MeshInstance3D = skirt.get_node("Pleats")
		var has_hem := Catalog.has_skirt(p.outfit) or p.outfit in ["trench", "captain"]
		_check((hem.mesh != null) == has_hem, "Wrong hem on " + p.outfit)
		if has_hem:
			_check(hem.mesh.get_surface_count() > 0, "Missing panels on " + p.outfit)
			_check(hem.find_blend_shape_by_name("Part") == 0, "Missing pleat on " + p.outfit)
		for kick in Character.Motion.KICKS:
			var animation := player.get_animation(kick)
			var track := animation.find_track(Character.Motion.PART, Animation.TYPE_BLEND_SHAPE)
			_check((track >= 0) == has_hem, "Wrong hem track on " + p.outfit)
		if p.outfit == "hoodie":
			_check(avatar._torso.get_node("Hood").visible == (p.cape == "none"), "Hood not tucked away")

	p.footwear = "pirate"
	p.gloves = "mage"
	p.facial_hair = "braids"
	p.shoe_color = Color("ab3012")
	p.glove_color = Color("7835ab")
	# Picking a beard colour unlinks it from the hair, as the creator does.
	p.beard_follows_hair = false
	p.beard_color = Color("c87631")
	p.hat = "wizard"
	p.outfit = "astral"
	p.cape = "star"
	p.hat_color = Color("403e91")
	p.cape_color = Color("94325c")
	var restored := CharacterParams.parse(JSON.parse_string(JSON.stringify(p.to_dict())))
	_check(restored.to_dict() == p.to_dict(), "Wardrobe preset failed to round-trip")
	ui.set_params(restored)
	await process_frame
	await process_frame
	var peak := hats.get_node("Peak")
	var palm: MeshInstance3D = avatar._arms.r.hand.get_node("Palm")
	var upper: MeshInstance3D = avatar._legs.l.foot.get_node("Upper")
	var moustache: MeshInstance3D = beard.get_node("Moustache")
	p.glove_color = Color("112233")
	p.shoe_color = Color("995533")
	p.beard_color = Color("bbbbbb")
	p.hat_color = Color("228866")
	ui.set_params(p)
	await process_frame
	await process_frame
	_check(hats.get_node("Peak") == peak, "Recolour rebuilt geometry")
	_check(peak.material_override.albedo_color == p.hat_color, "Wrong hat dye")

	_check(palm.material_override.albedo_color == p.glove_color, "Glove tint")
	_check(upper.material_override.albedo_color == p.shoe_color, "Shoe tint")
	# The outfit change below rebuilds the footwear nodes.
	var upper_path := avatar.get_path_to(upper)
	_check(moustache.material_override.albedo_color == p.beard_color, "Beard tint")
	player.play("high_kick", 0.0)
	player.seek(0.45, true)
	var change := avatar.get_params()
	change.outfit = "hoodie"
	avatar.set_params(change)
	await process_frame
	await process_frame
	_check(not avatar._torso.get_node("Hood").visible, "Hood protrudes through cape")
	change.outfit = "astral"
	avatar.set_params(change)
	await process_frame
	await process_frame
	_check(skirt.get_node("Pleats").get_blend_shape_value(0) > 0.99, "Closed hem after mid-kick refit")
	_check_hem(avatar, player)
	var copy := avatar.export_copy()
	_check(is_zero_approx(copy.get_node(SKIRT + "/Pleats").get_blend_shape_value(0)), "Export kept raised hem")
	_check(skirt.get_node("Pleats").get_blend_shape_value(0) > 0.99, "Export changed preview pleat")
	for node in copy.find_children("*", "", true, false):
		node.owner = copy
	var packed := PackedScene.new()
	_check(packed.pack(copy) == OK, "Packing failed")
	copy.free()
	var exported := packed.instantiate()
	root.add_child(exported)
	_check(exported.has_node(HEAD + "/Headwear/Peak"), "Export lost wizard hat")
	_check(exported.has_node(CAPE + "/Train"), "Export lost cape")
	_check(exported.has_node(SKIRT + "/Pleats"), "Export lost skirt")
	_check(exported.has_node(HEAD + "/FacialHair/Braid"), "Export lost braids")
	_check(exported.has_node(avatar.get_path_to(palm)), "Export lost gloves")
	_check(exported.has_node(upper_path), "Export lost shoes")
	_check(exported.has_node(avatar.get_path_to(avatar._legs.r.boot.get_node("Shaft"))), "Export lost boots")
	var clips: AnimationPlayer = exported.get_node("AnimationPlayer")
	_check_hem(exported, clips)
	for key in Character.Motion.DURATIONS:
		_check(clips.has_animation(key), "Export lost " + key)
		clips.play(key)
		clips.advance(0.4)
	exported.free()
	ui.set_params(CharacterParams.new())
	await process_frame
	await process_frame
	_check(hats.get_child_count() + cape.get_child_count() == 0 and
		skirt.get_node("Pleats").mesh == null, "Reset left clothing")
	_check(beard.get_child_count() == 0 and not avatar._arms.r.hand.has_node("Cuff"), "Reset left accessories")
	_check(avatar._legs.l.foot.has_node("Sneaker"), "Reset lost sneakers")
	_check(CharacterParams.parse({"armor": "bad"}).armor == "none", "Invalid armor")
	for style in ["natural", "stylized"]:
		var base := CharacterParams.new()
		base.body_style = style
		ui.set_params(base)
		for kit in ["recon", "siege"] + Catalog.ENEMY_KITS.keys():
			if kit in Catalog.ENEMY_KITS:
				var button := ui.find_child(kit.capitalize()+"Kit", true, false) as Button
				var before := ui.get_params().to_dict()
				button.pressed.emit()
				ui._step_history(false)
				_check(ui.get_params().to_dict() == before, "Kit undo " + kit)
				ui._step_history(true)
			else:
				ui._soldier_kit(kit)
			await process_frame
			await process_frame
			var soldier := avatar.get_params()
			_check(soldier.armor == kit and soldier.body_style == style, "Kit changed body or lost armor")
			_check(CharacterParams.parse(soldier.to_dict()).to_dict() == soldier.to_dict(), "Kit preset")
			var plate: MeshInstance3D = avatar._torso.get_node("ChestPlate")
			soldier.armor_color = Color("aa6633")
			ui.set_params(soldier)
			var model := avatar.export_copy()
			_check(plate.material_override.albedo_color == soldier.armor_color, "Armor dye")
			_check(model.has_node(HEAD + "/Headwear/Visor"), "Missing visor")
			if kit in Catalog.ENEMY_KITS:
				var marker: String = {"runner":"Radio", "trooper":"Magazine", "breacher":"BlastShield",
					"warden":"FieldCore", "titan":"Reactor"}[kit]
				_check(model.find_child(marker, true, false) != null, "Missing exported kit part " + marker)
				_check(soldier.hat == kit and hats.get_meta("style") == kit, "Helmet " + kit)
				_check(not beard.visible, "Beard showing through helmet")
			for side in ["l", "r"]:
				var arm: Dictionary = avatar._arms[side]
				_check(arm.fore.has_node("Bracer") == (kit in ["siege", "breacher", "warden", "titan"]), "Wrong arm protection")
				_check(model.has_node(avatar.get_path_to(arm.upper.get_node("Pauldron"))), "Lost pauldron")
				_check(avatar._legs[side].shin.has_node("KneeGuard"), "Missing knee guard")
			model.free()
			soldier.armor = "none"
			ui.set_params(soldier)
			await process_frame
			await process_frame
			_check(not avatar._torso.has_node("Carrier") and not avatar._legs.l.shin.has_node("KneeGuard"), "Armor removal")
			_check(avatar._torso.has_node("Zip" if soldier.outfit == "patrol" else "Circuit"), "Uniform missing")
	print("Wardrobe checks finished with %d failures" % failures)
	quit(1 if failures else 0)


func _check_damaged_saves() -> void:
	var defaults := CharacterParams.new()
	for bad: Variant in [null, [1], {}, "tall", true, NAN, INF]:
		var data := {}
		for prop in defaults.to_dict():
			data[prop] = bad
		var p := CharacterParams.parse(data)
		_check(p != null and p.to_dict() == defaults.to_dict(), "Damaged save with %s" % [bad])
	var p := CharacterParams.parse({"height": 9, "build": -3.0, "skin": "oops", "hair_color": "112233"})
	_check(p.height == 2.05 and p.build == 0.0 and p.skin == defaults.skin, "Save limits")
	_check(p.beard_color == Color("112233"), "Beard follows hair")
	var slot := "test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(PresetStore.save(slot, p) and PresetStore.load(slot).to_dict() == p.to_dict(), "Preset file")
	var file := FileAccess.open(PresetStore.slot_path(slot), FileAccess.WRITE)
	file.store_string("[1, 2]")
	file.close()
	_check(PresetStore.exists(slot) and PresetStore.load(slot) == null, "Unreadable preset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PresetStore.slot_path(slot)))


func _press(ui: CreatorUI, code: Key, ctrl := false, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	ui._unhandled_key_input(event)


func _check_history(ui: CreatorUI, avatar: Character) -> void:
	_check(ui._history.is_empty() and ui._undo_buttons[0].disabled, "Startup created an undo step")
	var start := ui.get_params().to_dict()
	for code in [KEY_Z, KEY_X, KEY_C]:
		_press(ui, code, true)
		_check(avatar.is_playing("idle"), "Ctrl shortcut played a kick")
	_press(ui, KEY_Z)
	_check(avatar.is_playing("low_kick"), "Kick shortcut")
	for i in 10:
		ui._sliders.height.value = 1.5 + i * 0.02
	_check(ui._history.size() == 1, "One drag is one undo step")
	ui._sliders.build.value = 0.8
	ui._cycle("hat", 1)
	ui._cycle("hat", 1)
	_check(ui._history.size() == 4, "Separate edits need separate steps")
	for i in 4:
		_press(ui, KEY_Z, true)
	_check(ui.get_params().to_dict() == start and ui._sliders.height.value == 1.78, "Undo to start")
	_press(ui, KEY_Y, true)
	_press(ui, KEY_Z, true, true)
	_check(ui.get_params().build == 0.8 and ui._future.size() == 2, "Redo")
	ui._randomize()
	_check(ui._future.is_empty() and ui._redo_buttons[1].disabled, "New edit clears redo")
	var random := ui.get_params()
	ui._reset_face()
	ui._reset()
	_check(ui.get_params().to_dict() == start, "Reset")
	ui._step_history(false)
	ui._step_history(false)
	_check(ui.get_params().to_dict() == random.to_dict(), "Undo face reset")
	_check(ui.get_params().skin == random.skin and avatar.get_params().hat == random.hat, "Undo reaches the avatar")


## Opens the saved file, rather than only packing the scene in memory.
func _check_export(ui: CreatorUI) -> void:
	ui._export_scene()
	var path: String = ui._export_folder.get_meta("path", "")
	_check(ui._export_folder.visible and FileAccess.file_exists(path), "Export file")
	var packed := ResourceLoader.load(path) as PackedScene
	_check(packed != null, "Export does not load")
	if packed != null:
		var avatar := packed.instantiate()
		_check(avatar.get_script() == null and avatar.has_node(HEAD) and avatar.has_node("AnimationPlayer"), "Export contents")
		avatar.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check_hem(model: Node, player: AnimationPlayer) -> void:
	var hem: MeshInstance3D = model.get_node(SKIRT + "/Pleats")
	for kick in Character.Motion.KICKS:
		player.play(kick, 0.0)
		var duration := player.current_animation_length
		for phase: float in [0.0, 0.25, 0.53, 0.8, 1.0]:
			player.seek(duration * phase, true)
			var expected := 1.0 if phase > 0 and phase < 1 else 0.0
			_check(is_equal_approx(hem.get_blend_shape_value(0), expected), "Pleat timing on " + kick)
	player.seek(player.current_animation_length * 0.53, true)
