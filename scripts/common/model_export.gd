class_name ModelExport
extends RefCounted

const Builder := preload("res://scripts/common/generator_builder.gd")
## Writes any [GeneratorBuilder] as a glTF/GLB file. Every generator shares this
## path, so the per-generator exporters only build the model and choose clips.


## Bakes material overrides into the meshes, prepares the clips and writes [param path].
## The caller keeps ownership of [param model]. Returns the GLTF error code.
static func write_glb(model: Builder, path: String, clips: Array, fps: int) -> Error:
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
	model.prepare_export(clips)
	return write_scene(model, path, fps)

## Writes an already prepared scene as GLB. Generators that build their own
## animation tracks call this directly. [param fps] <= 0 keeps the glTF default.
## The caller keeps ownership of [param model].
static func write_scene(model: Node3D, path: String, fps: int = 0) -> Error:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if fps > 0:
		state.bake_fps = fps
	var err := doc.append_from_scene(model, state)
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	return err
