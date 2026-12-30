extends SceneTree
## Checks the character GLB export: writes a file, and the file carries the
## AnimationPlayer's clips as glTF animations.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var scene := preload("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var avatar: Character = scene.get_node("CharacterRoot")
	var path := "/tmp/character_golden_test.glb"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err := avatar.export_glb(path)
	_check(err == OK, "export_glb failed: %d" % err)
	_check(FileAccess.file_exists(path), "GLB not written")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var load_err := doc.append_from_file(path, state)
	_check(load_err == OK, "GLB does not load: %d" % load_err)
	if load_err == OK:
		var doc_scene := doc.generate_scene(state)
		var players := doc_scene.find_children("*", "AnimationPlayer", true, false)
		var names: Array = []
		for player in players:
			names.append_array((player as AnimationPlayer).get_animation_list())
		_check(names.size() > 0, "GLB has no animations")
		_check(names.has("idle") or names.has("Idle"), "GLB missing idle clip; got %s" % str(names))
		print("CHARGLB animations=", names)
		doc_scene.free()
	print("CHARGLB failures=", failures)
	quit(1 if failures > 0 else 0)
