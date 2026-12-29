class_name GeneratorBuilder
extends Node3D
## Shared contract for every procedural generator (mech, creature, alien).
##
## A builder turns one parameter dictionary into a model and can sample any of
## its clips at an exact time. Animation is not assumed to live in an
## AnimationPlayer: code-driven builders implement [method sample_export_pose]
## themselves, and export and sprite baking only ever call the methods below.
## Generators override the methods they need and keep their own clip names.

## Emitted when a looping motion has finished and the builder returns to its base motion.
signal returned_to_base(clip: String)


## Rebuilds the model from [param values]. Parameters are generator-specific.
func rebuild(_values: Dictionary) -> void:
	push_error("%s.rebuild is not implemented" % get_class())


## Length in seconds of [param clip], or 0.0 when the clip is unknown.
func export_duration(_clip: String) -> float:
	return 0.0


## Poses the model at [param seconds] into [param clip] without animating in real time.
func sample_export_pose(_clip: String, _seconds: float) -> void:
	pass


## Starts [param clip] for live playback.
func play_motion(_clip: String) -> void:
	pass


## Called by the shared exporter before a model is written. Lets a builder drop
## clips that were not requested. The default keeps everything it has.
func prepare_export(_clips: Array) -> void:
	pass
