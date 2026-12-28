extends "res://addons/character_forge/sprite_baker.gd"



static func layout(clip: String, pixels: int, fps: int, directions := 8) -> Dictionary:
	return plan_clip("alien",clip,pixels,fps,directions)


static func scene_text(clip: String, anchor: Vector2i) -> String:
	return Atlas.scene_text("alien",clip,anchor)


func bake(values: Dictionary, clips: Array, pixels: int, fps: int, pitch: int, path: String, directions := 8, passes := []) -> Error:
	return await capture("alien",values,clips,pixels,fps,pitch,path,directions,passes)
