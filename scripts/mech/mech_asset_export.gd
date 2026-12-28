extends "res://addons/character_forge/sprite_baker.gd"
const Builder = preload("res://scripts/mech/mech.gd")


static func layout(clip: String, pixels: int, fps: int, directions := 8) -> Dictionary:
	return plan_clip("mech",clip,pixels,fps,directions)


static func scene_text(clip: String, anchor: Vector2i) -> String:
	return Atlas.scene_text("mech",clip,anchor)


func bake(values: Dictionary, clips: Array, pixels: int, fps: int, pitch: int, path: String, directions := 8, passes := []) -> Error:
	return await capture("mech",values,clips,pixels,fps,pitch,path,directions,passes)


# === GLB / model export (mirrors the creature asset_export contract) =======

## Static neutral-pose GLB by default; procedural clips are baked as glTF
## animation tracks so the mech animates in any standard glTF viewer.
## An existing file is only replaced when [param overwrite] is set.
func export_model(values: Dictionary, path: String, clips: Array = [], fps: int = 24, overwrite := false) -> Error:
	if FileAccess.file_exists(path) and not overwrite:
		return ERR_ALREADY_EXISTS
	var model := Builder.new()
	add_child(model)
	model.set_process(false)
	model.rebuild(values)
	model.sample_export_pose("Idle", 0.0)
	# Bake the per-instance material overrides into standalone mesh surfaces so
	# the StandardMaterial3D palette survives the glTF round-trip.
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if not instance.visible:
			instance.free()
			continue
		if instance.mesh == null or instance.material_override == null:
			continue
		var mesh := instance.mesh.duplicate() as Mesh
		for surface in mesh.get_surface_count():
			mesh.surface_set_material(surface, instance.material_override)
		instance.mesh = mesh
		instance.material_override = null
	# The kit already has bone tracks. Baking mesh node transforms would
	# duplicate the clips and record stationary nodes instead of the poses.
	if clips.is_empty():
		model.player.free()
	else:
		var library := model.player.get_animation_library("")
		for name in library.get_animation_list():
			if String(name) not in clips:
				library.remove_animation(name)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	state.bake_fps = fps
	var err := doc.append_from_scene(model, state)
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	model.queue_free()
	return err
