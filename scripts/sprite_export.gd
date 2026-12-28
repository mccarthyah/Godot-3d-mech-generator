extends "res://addons/character_forge/sprite_baker.gd"
const Motion = preload("res://scripts/avatar_motion.gd")


static func layout(clip: String, pixels: int, fps: int, directions := 8) -> Dictionary:
	return plan_clip("character",clip,pixels,fps,directions)


static func scene_text(clip: String, anchor: Vector2i) -> String:
	return Atlas.scene_text("character",clip,anchor)


func bake(character: Character, clips: Array, pixels: int, fps: int, pitch: int, path: String, directions := 8, passes := []) -> Error:
	return await capture("character",character.get_params().to_dict(),clips,pixels,fps,pitch,path,directions,passes)
