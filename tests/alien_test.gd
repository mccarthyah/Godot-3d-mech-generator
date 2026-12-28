extends SceneTree
## godot --headless --path . --script res://tests/alien_test.gd
const Design = preload("res://scripts/alien/design.gd")
const Alien = preload("res://scripts/alien/alien.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			push_error(reason)


func _run() -> void:
	for i in 96:
		var values := Design.generate(i)
		_check(values == Design.generate(i), "Unstable seed")
		_check(values == Design.parse(JSON.parse_string(JSON.stringify(values))), "Preset round trip")
	_check(Design.parse({"form":false}).is_empty(), "Bad preset")
	for i in 20:
		var alien := Alien.new()
		root.add_child(alien)
		var values := Design.preset(i) if i < 6 else Design.generate(i)
		if i < 4:
			values.scale = 1.3
		if i >= 12:
			for key in Design.LIMITS:
				values[key] = Design.LIMITS[key][int(i >= 16)]
		alien.build(values)
		var form: int = values.form
		_check(alien.limbs.size() == [2,6,4,0][form], "Wrong leg count")
		_check((form != 3 or alien.tail.size() > 20), "Serpent spine")
		for clip in Alien.CLIPS:
			alien.pose(clip,0)
			var start := alien.head.global_transform
			for frame in 25:
				alien.pose(clip,frame*Alien.CLIPS[clip]/24.0)
				for joint in alien.joints:
					_check(joint.transform.is_finite() and joint.basis.determinant() > 0, "Invalid joint")
				for leg in alien.limbs:
					var tip: Vector3 = leg.lower.transform*(Vector3.DOWN*leg.length)
					_check(tip.distance_to(leg.ankle.position+leg.heel) < 0.002, "Leg detached %d %s %d" % [i,clip,frame])
					_check(leg.ankle.position.y >= leg.foot.y-0.001, "Foot under ground")
			_check(start.is_equal_approx(alien.head.global_transform), "Pose did not loop")
		if i < 4:
			_roundtrip(alien,i)
		alien.free()
		await process_frame
	print("Alien checks: %d failures" % failures)
	quit(int(failures > 0))


func _roundtrip(alien: Node3D, form: int) -> void:
	var path := "user://alien-test-%d-%d.glb" % [OS.get_process_id(),form]
	_check(alien.export_glb(path) == OK, "GLB export")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	_check(doc.append_from_file(path,state) == OK, "GLB import")
	var scene := doc.generate_scene(state)
	if scene:
		root.add_child(scene)
		var exported := scene.find_children("*","MeshInstance3D",true,false)
		var original := alien.find_children("*","MeshInstance3D",true,false)
		_check(exported.size() == original.size(), "Lost meshes")
		var extent := AABB()
		for mesh: MeshInstance3D in exported:
			extent = extent.merge(mesh.global_transform * mesh.get_aabb())
		var expected := AABB()
		for mesh: MeshInstance3D in original:
			expected = expected.merge(mesh.global_transform * mesh.get_aabb())
		_check(extent.size.distance_to(expected.size) < 0.015, "Scale changed %s %s" % [extent.size,expected.size])
		var players := scene.find_children("*","AnimationPlayer",true,false)
		_check(players.size() == 1,"GLB animation player")
		for player: AnimationPlayer in players:
			for clip in Alien.CLIPS:
				_check(player.has_animation(clip),"Missing " + clip)
				player.play(clip)
				player.seek(Alien.CLIPS[clip]*0.25,true)
				_check(player.get_animation(clip).get_track_count() > 2, "Empty animation")
		scene.free()
	else:
		_check(false,"Could not restore alien")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

