extends SceneTree
const Baker = preload("res://addons/character_forge/sprite_baker.gd")
const Atlas = Baker.Atlas
const Game = preload("res://addons/character_forge/combat.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	for n in [8,16,32]:
		var labels := Atlas.names(n)
		check(labels.size() == n and labels[n/4] == "e" and labels[n/2] == "n", "Compass")
		for px in [16,127,128,129,255,256,257,384,512]:
			var plan := Baker.plan_clip("mech","Shoot",px,30,n)
			var used := {}
			for d in n:
				for f in plan.frames:
					var index := Atlas.page(plan,d,f)
					var rect := Atlas.frame_rect(plan,px,d,f)
					var key := Vector3i(rect.position.x,rect.position.y,index)
					check(index < plan.files.size() and rect.end.x <= 4096 and rect.end.y <= 4096 and not used.has(key),"Overlapping or out-of-range cell")
					used[key] = true
	var job := Baker.new()
	root.add_child(job)
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://addons/character_forge/roster.json"))
	check(Baker.validate_options({"directions":32.0,"pitch":41.0}).is_empty(),"JSON options")
	for invalid in [{"directions":12},{"pitch":91},{"pixels":0},{"actions":[]},{"passes":["invalid"]}]:
		check(not Baker.validate_options(invalid).is_empty(),"Invalid setting")
	check(not Baker.check_recipe(roster[2],{"passes":["upper"]}).is_empty(),"Creature split")
	var game := Game.new()
	game.setup(roster[0],roster[3],2)
	game.units[0] = Vector2(3,0)
	game.units[1] = Vector2(5,0)
	game.step(0.01,Vector2.ZERO,Vector2.RIGHT,true)
	check(game.hp[0] == 75 and game.hp[1] == 160,"Nearest enemy")
	game.step(0.11,Vector2.ZERO,Vector2.RIGHT,true)
	check(game.score == 1 and game.units[0].length() >= 5.0,"Kill and respawn")
	var armed := Baker.Rig.new()
	root.add_child(armed)
	armed.build("mech",Baker.Actor.resolve({"id":"Test","kind":"mech","overrides":{"gun":1}}))
	check(armed.socket_name == "muzzle","Armed mech socket")
	armed.free()
	for i in roster.size():
		var spec: Dictionary = roster[i]
		var design := Baker.Actor.resolve(spec)
		var actions := Baker.Actor.actions(spec.kind,design)
		check(Baker.check_recipe(spec,{}).is_empty(),"Default recipe " + spec.id)
		var dialog := preload("res://scripts/sprite_dialog.gd").new()
		dialog.kind = spec.kind
		dialog.values = design
		dialog.sets = {"All":actions.values()}
		dialog.visible = false
		root.add_child(dialog)
		dialog._directions.select(2)
		dialog._angle.select(3)
		dialog._describe()
		check(dialog._direction_count() == 32 and dialog._elevation.editable and not dialog._action.disabled,"Studio options")
		dialog.free()
		var rig := Baker.Rig.new()
		root.add_child(rig)
		rig.build(spec.kind,design)
		rig.sample(actions.move,0.22)
		check(rig.bounds().size.length() > 0.5 and (rig.socket or rig.socket_joint >= 0),"Missing model or socket")
		if Baker.can_split(spec.kind,design):
			check(rig.meshes.any(rig.upper) and not rig.meshes.all(rig.upper), "Missing layer")
		print(spec.kind," ",rig.socket_name," ",rig.bounds())
		rig.free()
		if DisplayServer.get_name() == "headless":
			continue
		var layers := [Baker.PASSES,["upper","lower"],[],["upper","lower"]][i] as Array
		var count: int = [32,16,8,32][i]
		var path := "user://%s_%d.zip" % [spec.id,Time.get_ticks_usec()]
		var err := await job.bake_recipe(spec,path,{"pixels":128,"directions":count,"actions":["move"],"passes":layers,"pitch":41})
		check(err == OK,"Capture " + error_string(err))
		if err == OK:
			verify(path,actions.move,count,layers)
			if "--keep" in OS.get_cmdline_user_args():
				print(ProjectSettings.globalize_path(path))
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	job.free()
	print("Shooter checks finished with %d failures" % failures)
	quit(int(failures > 0))


func verify(path: String, clip: String, count: int, layers: Array) -> void:
	var reader := ZIPReader.new()
	check(reader.open(path) == OK, "Archive")
	check(reader.file_exists("body.tscn"), "Collider scene")
	if "normal" in layers:
		check(reader.file_exists("lit_frames.tres"), "CanvasTexture resource")
	var meta: Dictionary = JSON.parse_string(reader.read_file("animations.json").get_string_from_utf8())
	var info: Dictionary = meta.animations[clip]
	check(meta.actions.move == Atlas.stem(clip) and meta.view_degrees == 41 and meta.directions.size() == count,"Manifest")
	check(meta.sockets[clip].size() == count and meta.sockets[clip][-1].size() == info.frames,"Sockets")
	for layer in ["color"] + layers:
		var prefix: String = "" if layer == "color" else layer + "_"
		check(reader.file_exists(prefix+"frames.tres"),"SpriteFrames")
		var sheet := Image.new()
		var page := -1
		for d in count:
			for f in int(info.frames):
				var index := Atlas.page(info,d,f)
				if page != index:
					page = index
					check(sheet.load_png_from_buffer(reader.read_file(prefix+info.files[page])) == OK,"Missing sheet")
				var cell := Atlas.frame_rect(info,int(meta.frame_size),d,f)
				var bounds := sheet.get_region(cell).get_used_rect()
				if not bounds.has_area() or not Rect2i(Vector2i.ONE,cell.size-Vector2i(2,2)).encloses(bounds):
					check(false,"%s %s dir %d frame %d cropped or empty" % [clip,layer,d,f])
					reader.close()
					return
	reader.close()
