extends "res://addons/character_forge/sprite_baker.gd"
const Builder = preload("res://scripts/mech/mech.gd")
const ModelExport := preload("res://scripts/common/model_export.gd")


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
	var err := ModelExport.write_glb(model, path, clips, fps)
	model.queue_free()
	return err
