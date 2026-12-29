extends SceneTree
## godot --headless --path . --script res://tests/mech_body_test.gd
## Checks the code-built body against the layout and the reference GLB.

const Body := preload("res://scripts/mech/mech_body.gd")
const Layout := preload("res://scripts/mech/kit_layout.gd")
const KIT := preload("res://assets/mech/industrial_mech_rigged.glb")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var skeleton := Body.build(holder)
	await process_frame

	_check(skeleton.get_bone_count() == Layout.BONES.size(), "bone count")
	var reference := (KIT as PackedScene).instantiate()
	root.add_child(reference)
	var ref_skeleton: Skeleton3D = reference.find_children("*", "Skeleton3D", true, false)[0]
	for bone in Layout.BONES:
		var index := skeleton.find_bone(bone[0])
		_check(index >= 0, "missing bone " + bone[0])
		if index < 0:
			continue
		var ours := skeleton.get_bone_global_rest(index).origin
		var theirs := ref_skeleton.get_bone_global_rest(ref_skeleton.find_bone(bone[0])).origin
		_check(ours.distance_to(theirs) < 0.0005, "bone rest " + bone[0])

	var nodes := {}
	for item: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		nodes[item.name] = item
	_check(nodes.size() == Layout.PARTS.size(), "part count %d" % nodes.size())
	for part in Layout.PARTS:
		var item: MeshInstance3D = nodes.get(part.name)
		if item == null:
			_check(false, "missing part " + part.name)
			continue
		var bind: int = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES][0]
		_check(item.skin.get_bind_name(bind) == part.bone, "bind " + part.name)
		_check(item.get_node(item.skeleton) == skeleton, "skeleton path " + part.name)
		var box := item.get_aabb()
		_check(box.get_center().distance_to(part.center) < 0.0005, "centre " + part.name)
		_check(box.size.distance_to(part.size) < 0.0005, "size " + part.name)
		_check(_outward(item.mesh), "winding " + part.name)
		_check(item.mesh.surface_get_material(0).resource_name == part.role, "role " + part.name)

	print("Mech body checks: %d failures" % failures)
	quit(int(failures > 0))


## True when every triangle is clockwise seen from outside (Godot's front face),
## i.e. its right-hand normal points into the part.
func _outward(mesh: ArrayMesh) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var centre := Vector3.ZERO
	for v in vertices:
		centre += v
	centre /= vertices.size()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var normal := (b - a).cross(c - a)
		var mid := (a + b + c) / 3.0
		if normal.dot(mid - centre) >= 0.0:
			return false
	return true
