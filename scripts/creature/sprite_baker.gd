extends "res://addons/character_forge/sprite_baker.gd"
const Builder = preload("res://scripts/creature/quadruped.gd")


static func layout(clip: String, pixels: int, fps: int, directions := 8) -> Dictionary:
	return plan_clip("creature",clip,pixels,fps,directions)


static func scene_text(clip: String, anchor: Vector2i) -> String:
	return Atlas.scene_text("creature",clip,anchor)


func bake(values: Dictionary, clips: Array, pixels: int, fps: int, pitch: int, path: String, directions := 8, passes := []) -> Error:
	return await capture("creature",values,clips,pixels,fps,pitch,path,directions,passes)
