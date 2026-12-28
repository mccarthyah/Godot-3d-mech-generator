extends SceneTree
## godot --headless --path . --script res://tests/mech_generation_test.gd

const Params := preload("res://scripts/mech/mech_params.gd")
const Builder := preload("res://scripts/mech/mech.gd")
const Exporter := preload("res://scripts/mech/mech_asset_export.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _run() -> void:
	var p := Params.new()
	for roll in 128:
		p.randomize_look(roll)
		var first := p.to_dict()
		p.reset()
		p.randomize_look(first.seed)
		_check(first == p.values and first.seed == roll, "Replay failed for %d" % roll)
		for key in Params.RANGES:
			var bounds: Array = Params.RANGES[key]
			_check(bounds[0] <= first[key] and first[key] <= bounds[1], key)
		for key in Params.STYLE_OPTIONS:
			_check(first[key] >= 0 and first[key] < Params.STYLE_OPTIONS[key].size(), key)
	p.randomize_look()
	var roll := p.to_dict()
	p.randomize_look(roll.seed)
	_check(roll == p.values, "Fresh seed did not replay")
	var slot := "test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(p.save_slot(slot), "Save")
	p.reset()
	_check(p.load_slot(slot), "Load")
	_check(p.delete_slot(slot), "Clean up")
	for key in Params.VEHICLE_KEYS + Params.SHIP_KEYS:
		_check(p.values[key] == roll[key], "Form changed on load: " + key)
	for role in Params.COLOUR_ROLES:
		_check(p.values[role] == roll[role], "Colour changed on load: " + role)
	p.from_dict({"blue": "(0.2, 0.4, 0.7, 1.0)"})
	_check(p.values.blue == Color(0.2, 0.4, 0.7) and p.values.armor_scale == 1.0, "Legacy slot")

	var mech := Builder.new()
	root.add_child(mech)
	for i in Params.PRESETS.size():
		p.apply_preset(i)
		var design := p.to_dict()
		p.randomize_look(i)
		p.apply_preset(i)
		_check(design == p.values, "Preset inherited previous build")
		mech.rebuild(design)
		for clip in Builder.CLIPS:
			mech.sample_export_pose(clip, mech.export_duration(clip) * 0.45)
			_check(mech.motion == clip, clip)
		for item: MeshInstance3D in mech.find_children("*", "MeshInstance3D", true, false):
			if item.visible:
				_check(item.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_NORMAL != 0, item.name)
		if design.gun == 0:
			_check_binding(mech, "Left hand palm", "HandL")
		if design.gun == 2:
			_check_binding(mech, "Twin muzzle bore", "HandL")
		if design.sensor == 1:
			_check_binding(mech, "Mast", "Head")
		if design.missiles == 2:
			_check_binding(mech, "Rack strut", "BatteryL")
			_check_binding(mech, "missile pod1", "BatteryR")
		await process_frame
	mech.rebuild({"shoulder_armor": 0, "flank_plates": 0, "knee_plates": 0, "bolts": 1})
	for group in ["shoulder bolt*", "side bolt*", "knee bolt*"]:
		for bolt in mech.find_children(group, "MeshInstance3D", true, false):
			_check(not bolt.visible, "Floating bolt")
	await _check_gaits(mech)
	await _check_hands(mech)
	await _check_conversion(mech)
	_check_form_rolls()
	await _check_form_geometry(mech)
	_check_controls()
	_check_saves()
	_check_restyle(mech)
	await _check_editing()
	mech.free()

	var exporter := Exporter.new()
	root.add_child(exporter)
	p.apply_preset(6)
	p.values.running_gear = 2
	p.values.roof = 2
	p.values.wings = 3
	p.values.engines = 2
	var path := "user://" + slot + ".glb"
	_check(exporter.export_model(p.to_dict(), path, Builder.CLIPS) == OK, "GLB export")
	_check(exporter.export_model(p.to_dict(), path, ["Idle"]) == ERR_ALREADY_EXISTS, "Export replaced a file")
	_check(exporter.export_model(p.to_dict(), path, Builder.CLIPS, 24, true) == OK, "GLB overwrite")
	var state := GLTFState.new()
	_check(GLTFDocument.new().append_from_file(path, state) == OK, "GLB read")
	_check(state.json.get("animations", []).size() == Builder.CLIPS.size(), "GLB clips")
	_check(state.json.has("skins"), "Missing skin")
	var nodes := {}
	for joint in state.json.skins[0].joints:
		nodes[state.json.nodes[joint].name] = joint
	for name in ["Pad5", "WingL", "WingR", "FrontL", "RearR", "Nose", "MiddleR", "RoofKit", "LowerWingL", "BoosterR"]:
		_check(nodes.has(name), "GLB missing " + name)
	var deployed := false
	for clip in state.json.animations:
		if clip.name == Builder.Conversion.CLIP:
			for channel in clip.channels:
				if channel.target.node == nodes.WingL and channel.target.path == "rotation":
					deployed = true
	_check(deployed, "Missing GLB wing deployment")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	exporter.free()
	print("Mech generation checks: %d failures" % failures)
	quit(int(failures > 0))


## Hand-edited or damaged slots must still produce a buildable design.
func _check_saves() -> void:
	var p := Params.new()
	p.from_dict({"chassis": 99.0, "gun": -4, "wings": "wide", "height": "tall", "bulk": 50,
		"armor_scale": NAN, "blue": ["a", 0, 0, 1], "yellow": Color.RED, "white": 7, "seed": 12.0, "junk": 1})
	var v := p.values
	_check(v.chassis == Params.STYLE_OPTIONS.chassis.size() - 1 and v.gun == 0 and v.wings == 0, "Style bounds")
	_check(v.height == 1.0 and v.bulk == Params.RANGES.bulk[1] and v.armor_scale == 1.0, "Slider bounds")
	_check(v.blue == Params.DEFAULTS.blue and v.white == Params.DEFAULTS.white and v.yellow == Color.RED, "Colour types")
	_check(v.seed == 12 and v.size() == Params.DEFAULTS.size(), "Unknown keys")


## The quick paths must look the same as building from scratch.
func _check_restyle(mech: Builder) -> void:
	for visor in 2:
		var before := Params.new()
		before.values.visor = visor
		var after := Params.new()
		after.randomize_look(4)
		for key in Params.DEFAULTS:
			if key not in Builder.FINISH_KEYS:
				after.values[key] = before.values[key]
		_check(Builder.same_build(before.values, after.values), "Finish change needs no rebuild")
		mech.rebuild(before.values)
		mech.restyle(after.values)
		_check_same(mech, after.values)
	var p := Params.new()
	p.values.chassis = 2
	mech.rebuild(p.values)
	p.values.armor_scale = 1.3
	_check(not Builder.same_build(Params.DEFAULTS, p.values), "Armour changes geometry")
	mech.rebuild(p.values)
	_check_same(mech, p.values)
	p.values.gun = 0
	mech.rebuild(p.values)
	_check_same(mech, p.values)


func _check_same(mech: Builder, values: Dictionary) -> void:
	var fresh := Builder.new()
	root.add_child(fresh)
	fresh.rebuild(values)
	_check(mech.scale.is_equal_approx(fresh.scale), "Scale differs from a fresh build")
	var a := mech.find_children("*", "MeshInstance3D", true, false)
	var b := fresh.find_children("*", "MeshInstance3D", true, false)
	_check(a.size() == b.size(), "Part count")
	for i in mini(a.size(), b.size()):
		var x: StandardMaterial3D = a[i].material_override
		var y: StandardMaterial3D = b[i].material_override
		_check(x.albedo_color == y.albedo_color and x.emission_enabled == y.emission_enabled, "Paint " + a[i].name)
		_check(not y.emission_enabled or x.emission == y.emission, "Glow " + a[i].name)
		_check(a[i].get_aabb().is_equal_approx(b[i].get_aabb()), "Shape " + a[i].name)
	for clip in ["Walk", "Shoot", Builder.Conversion.CLIP]:
		mech.sample_export_pose(clip, 0.7)
		fresh.sample_export_pose(clip, 0.7)
		for bone in fresh.skeleton.get_bone_count():
			_check(mech.skeleton.get_bone_global_pose(bone).is_equal_approx(fresh.skeleton.get_bone_global_pose(bone)), "Pose " + clip)
	fresh.free()


func _check_editing() -> void:
	var studio = load("res://scenes/mech_studio.tscn").instantiate()
	root.add_child(studio)
	studio.params.randomize_look(5)
	studio._sync_controls()
	var original: Dictionary = studio.params.to_dict()
	var steps: int = studio.history.size()
	studio._play_clip("Walk")
	studio.mech.player.seek(0.5, true)
	var body: Skeleton3D = studio.mech.skeleton
	for i in 8:
		studio.controls.height.value = 0.9 + i * 0.02
		studio._refresh()
	_check(studio.history.size() == steps + 1, "One drag is one undo step")
	_check(studio.mech.skeleton == body, "Height drag rebuilt the mech")
	_check(studio.params.values.seed == -1 and studio.seed_input.text == "", "Stale seed")
	studio.controls.bulk.value = 1.3
	studio._refresh()
	_check(studio.history.size() == steps + 2, "Each control has its own undo step")
	studio.controls.armor_scale.value = 0.85
	studio._refresh()
	_check(studio.mech.skeleton != body and studio.mech.motion == "Walk", "Armour rebuild keeps the clip")
	_check(absf(studio.mech.player.current_animation_position - 0.5) < 0.01, "Rebuild restarted the clip")
	for i in 3:
		studio._restore_history(false)
	_check(studio.params.values == original and studio.seed_input.text == "5", "Undo restores the seeded build")
	studio._restore_history(true)
	_check(studio.params.values.height == studio.controls.height.value and studio.params.values.seed == -1, "Redo")
	await process_frame
	studio.free()


func _check_form_rolls() -> void:
	var params := Params.new()
	var vehicles := {}
	var ships := {}
	for seed_value in 512:
		params.randomize_look(seed_value)
		var p := params.values
		vehicles[Vector3i(p.running_gear, p.front_end, p.roof)] = true
		ships[Vector3i(p.wings, p.nose, p.engines)] = true
	_check(vehicles.size() == 36 and ships.size() == 36, "Seeded form variety")
	for vehicle in [true, false]:
		var before := params.to_dict()
		var keys := Params.VEHICLE_KEYS if vehicle else Params.SHIP_KEYS
		params.reroll_form(vehicle)
		_check(before[keys[0]] != params.values[keys[0]], "Reroll must change silhouette")
		for key in before:
			if key != "seed" and key not in keys:
				_check(before[key] == params.values[key], "Reroll changed " + key)


func _check_form_geometry(mech: Builder) -> void:
	var clip := Builder.Conversion.CLIP
	for style in 4:
		mech.rebuild({"running_gear": style, "front_end": style % 3, "roof": style % 3,
			"wings": style, "nose": style % 3, "engines": style % 3})
		var rig := mech.skeleton
		mech.sample_export_pose(clip, 0.0)
		var wheel := rig.get_bone_global_pose(rig.find_bone("FrontR"))
		# Front wheel radius is 0.62 in road space, packed to 78% at rest.
		_check(absf(wheel.origin.y - wheel.basis.y.length() * 0.62 * 0.78) < 0.001, "Wheel contact")
		if style == 2:
			_check(rig.find_bone("MiddleR") >= 0, "Third axle")
		if style == 3:
			_check(rig.find_bone("TracksL") >= 0, "Road tracks")
		mech.sample_export_pose(clip, Builder.Conversion.DURATION)
		var wing := rig.get_bone_global_pose(rig.find_bone("WingR"))
		var hinge := rig.get_bone_global_rest(rig.find_bone("WingR")).origin
		var light := mech.find_child("Wing light2", true, false) as MeshInstance3D
		var tip := wing * (light.get_aabb().get_center() - hinge)
		_check(tip.x > 2.4, "Wing did not extend")
		if style == 1:
			_check(tip.z > 0.5, "Forward sweep")
		if style == 2:
			_check(tip.y > 3, "Gull wing height")
		if style == 3:
			_check(rig.find_bone("LowerWingL") >= 0, "Split wings")
		await process_frame


func _check_conversion(mech: Builder) -> void:
	var clip := Builder.Conversion.CLIP
	for style in Params.STYLE_OPTIONS.chassis.size():
		mech.rebuild({"chassis": style, "gun": style % 3, "missiles": style % 3})
		var rig := mech.skeleton
		var wheel := rig.find_bone("FrontR")
		var nose := rig.find_bone("Nose")
		mech.sample_export_pose("Idle", 0.0)
		var upright: Array[Transform3D] = []
		for bone in rig.get_bone_count():
			upright.append(rig.get_bone_global_pose(bone))
		var link := rig.find_bone("LinkFrontR")
		var hub := rig.get_bone_global_rest(wheel).origin
		var tip := rig.get_bone_global_rest(link).affine_inverse() * hub
		for i in 61:
			mech.sample_export_pose(clip, i / 10.0)
			var mount := rig.get_bone_global_pose(link) * tip
			_check(mount.distance_to(rig.get_bone_global_pose(wheel).origin) < 0.002, "Disconnected wheel")
		mech.sample_export_pose(clip, 0)
		_check(is_equal_approx(rig.get_bone_global_pose(wheel).origin.y, 0.62), "Road wheel contact")
		mech.sample_export_pose(clip, Builder.Conversion.DURATION)
		_check(rig.get_bone_global_pose(nose).origin.z > 1.5, "Prow did not deploy")
		_check(rig.get_bone_global_pose(wheel).origin.y > 1.5, "Wheel did not retract")
		for mode in [clip, "Idle"]:
			mech.sample_export_pose(clip, Builder.Conversion.DURATION)
			mech.sample_export_pose(mode, Builder.Conversion.DURATION / 2 if mode == clip else 0.0)
			for bone in rig.get_bone_count():
				var pose := rig.get_bone_global_pose(bone)
				_check(pose.is_equal_approx(upright[bone]), "Mech reset %s %s %s" % [style, mode, rig.get_bone_name(bone)])
		await process_frame


func _check_controls() -> void:
	var studio = load("res://scenes/mech_studio.tscn").instantiate()
	root.add_child(studio)
	studio.sequence.pressed.emit()
	_check(studio.playhead == 0, "Sequence starts on the road")
	studio._process(3)
	_check(studio.playhead == 3, "Sequence passes through mech")
	studio.sequence.pressed.emit()
	studio._process(1)
	_check(studio.playhead == 3, "Pause")
	studio.sequence.pressed.emit()
	studio._process(3)
	_check(studio.playhead == 6 and not studio.travelling, "Hold spaceship")
	studio.form_buttons[0].pressed.emit()
	studio._process(6)
	_check(studio.playhead == 0, "Reverse to vehicle")
	studio.timeline.value = 4.5
	studio._refresh()
	_check(studio.playhead == 4.5 and studio.mech.motion == Builder.Conversion.CLIP, "Scrub after rebuild")
	studio.form_buttons[1].pressed.emit()
	studio._process(2)
	_check(studio.mech.motion == "Idle", "Mech button returns to idle")
	studio._reroll_form(true)
	var vehicle: Dictionary = studio.params.to_dict()
	_check(studio.playhead == 0 and vehicle.running_gear != 0, "Inspect vehicle reroll")
	studio._reroll_form(false)
	_check(studio.playhead == 6 and studio.params.values.wings != 0, "Inspect spaceship reroll")
	studio._restore_history(false)
	_check(studio.params.values == vehicle, "Undo spaceship reroll")
	studio.free()


## The model's left hand uses HandR. The copied meshes retain their
## original "Left " prefix on HandL for compatibility with earlier exports.
func _check_hands(mech: Builder) -> void:
	for style in Params.STYLE_OPTIONS.chassis.size():
		mech.rebuild({"chassis": style, "gun": 0, "height": 1.22, "bulk": 0.75})
		var rig := mech.skeleton
		for side in ["R", "L"]:
			var prefix := "" if side == "R" else "Left "
			var wrist := rig.find_bone("Hand" + side)
			var elbow := rig.find_bone("Elbow" + side)
			var inward := Vector3.LEFT if side == "R" else Vector3.RIGHT
			var palm := mech.find_child(prefix + "hand palm", true, false) as MeshInstance3D
			var thumb := mech.find_child(prefix + "thumb", true, false) as MeshInstance3D
			var tip := mech.find_child(prefix + "finger tip0", true, false) as MeshInstance3D
			for part in [palm, thumb, tip]:
				_check_binding(mech, part.name, "Hand" + side)
			var center := palm.get_aabb().get_center()
			var grip := tip.get_aabb().get_center() - center
			var thumb_offset := thumb.get_aabb().get_center() - center
			var palm_offset := center - rig.get_bone_global_rest(wrist).origin
			_check(palm_offset.normalized().dot(Vector3.DOWN) > 0.99, "Palm off wrist axis")
			_check(grip.dot(inward) > 0.15, "Fingers curl outward")
			for clip in Builder.CLIPS:
				if clip == Builder.Conversion.CLIP:
					continue # The arms fold into the body during conversion.
				for i in 31:
					mech.sample_export_pose(clip, mech.export_duration(clip) * i / 30.0)
					var hand := rig.get_bone_global_pose(wrist).basis
					var arm := rig.get_bone_global_pose(elbow).basis
					_check(hand.is_equal_approx(arm), "%s wrist broke from cuff in %s" % [side, clip])
					_check((hand * thumb_offset).y > 0, "%s thumb down in %s at %d" % [side, clip, i])
		await process_frame


func _check_gaits(mech: Builder) -> void:
	for style in Params.STYLE_OPTIONS.chassis.size():
		mech.rebuild({"chassis": style, "gun": 2})
		var rig := mech.skeleton
		var count: int = [2, 2, 4, 6, 0][style]
		var height: float = [0.43, 0.28, 0.19, 0.19, 0.0][style]
		var wrist := rig.find_bone("HandL")
		var peak := 0.0
		var lowest := INF
		var highest := -INF
		for clip in ["Idle", "Walk", "Shoot", "Walk and Shoot"]:
			var samples := roundi(mech.export_duration(clip) * 40)
			for i in samples:
				var time := i / 40.0
				mech.sample_export_pose(clip, time)
				var aim := rig.get_bone_global_pose(wrist).basis.z
				_check(absf(aim.x) < 0.003, "Barrel yaw %s %s %s" % [style, clip, aim])
				if clip in ["Shoot", "Walk and Shoot"] and _is_aim_hold(time):
					_check(aim.z > 0.99, "Gun not level at %.2f" % time)
				if clip != "Walk":
					continue
				var y := rig.get_bone_global_pose(rig.find_bone("Pelvis")).origin.y
				lowest = minf(lowest, y)
				highest = maxf(highest, y)
				var planted := 0
				for leg in count:
					var bone: String = ["FootL", "FootR"][leg] if style == 0 else "Pad" + str(leg)
					var pose := rig.get_bone_global_pose(rig.find_bone(bone))
					var clearance := pose.origin.y - height
					_check(clearance >= -0.004, "Foot clipping %d %.3f" % [style, clearance])
					_check(pose.basis.y.y > 0.999, "Sole tilted")
					peak = maxf(peak, clearance)
					if clearance < 0.005:
						planted += 1
				_check(planted * 2 >= count, "No support %d %d %d" % [style, i, planted])
				if style == 4:
					var bogies := rig.get_bone_global_pose(rig.find_bone("Bogies"))
					_check(absf(bogies.origin.y - 0.55) < 0.001, "Tracks lifted")
		if count:
			_check(peak > 0.4 and highest - lowest > 0.13, "Missing stomp")
		await process_frame


## Shoot holds the aim pose at these times (see SHOOT_KEYS in mech_chassis.gd).
func _is_aim_hold(time: float) -> bool:
	for hold in [1.25, 2.6, 3.15, 4.8, 5.25]:
		if absf(time - hold) < 0.001:
			return true
	return false


func _check_binding(mech: Node, title: String, bone: String) -> void:
	var item := mech.find_child(title, true, false) as MeshInstance3D
	_check(item != null and item.visible, title)
	if item != null:
		var arrays := item.mesh.surface_get_arrays(0)
		_check(item.skin.get_bind_name(arrays[Mesh.ARRAY_BONES][0]) == bone, title + " binding")
