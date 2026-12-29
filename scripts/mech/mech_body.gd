class_name MechBody
extends RefCounted
## Builds the mech body in code from kit_layout.gd: a Skeleton3D with the
## reference bones and one rigid box per part. Parts follow the GLB kit's
## conventions (one bone each, skin binds at the inverse of the bone's global
## rest, paint role on the material's resource_name) so the equipment code can
## use them unchanged.

const Layout := preload("res://scripts/mech/kit_layout.gd")
## Bevel size in skeleton units (capped at half the part's smallest half-size).
const BEVEL := 0.09

const ROLE_COLOUR := {
	"dark": Color(0.149, 0.2, 0.275),
	"blue": Color(0.224, 0.475, 0.714),
	"yellow": Color(0.933, 0.698, 0.235),
	"steel": Color(0.608, 0.643, 0.675),
	"white": Color(0.847, 0.863, 0.878),
	"light": Color(0.376, 0.608, 0.816),
	"gold": Color(0.718, 0.482, 0.125),
	"black": Color(0.082, 0.114, 0.157),
	"glow": Color(1.0, 0.855, 0.396),
}


## Adds the skeleton under [param parent], with every part as its child. Returns the skeleton.
static func build(parent: Node3D) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	parent.add_child(skeleton)

	var global_rest := {}
	for bone in Layout.BONES:
		var title: String = bone[0]
		var index := skeleton.add_bone(title)
		var local: Vector3 = bone[2]
		if bone[1] == "-":
			global_rest[title] = local
		else:
			skeleton.set_bone_parent(index, skeleton.find_bone(bone[1]))
			global_rest[title] = global_rest[bone[1]] + local
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, local))
	skeleton.reset_bone_poses()

	var skin := Skin.new()
	var bind_of := {}
	for bone in Layout.BONES:
		bind_of[bone[0]] = skin.get_bind_count()
		skin.add_named_bind(bone[0], Transform3D(Basis.IDENTITY, -global_rest[bone[0]]))

	for part in Layout.PARTS:
		var item := MeshInstance3D.new()
		item.name = part.name
		item.mesh = _box_mesh(part.center, part.size, bind_of[part.bone], part.role)
		item.skin = skin
		item.skeleton = NodePath("..")
		# Like the imported kit: skinned parts are children of the Skeleton3D.
		skeleton.add_child(item)
	return skeleton


## One bevelled box in skeleton rest space, every vertex bound to [param bind].
## The box is the Minkowski sum of a smaller box and an octahedron of radius
## [constant BEVEL]: flat faces, 45-degree edge bevels and triangular corner
## facets, all flat-shaded. Faces are clockwise seen from outside (Godot's front).
static func _box_mesh(center: Vector3, size: Vector3, bind: int, role: String) -> ArrayMesh:
	var h := size * 0.5
	var r := minf(BEVEL, minf(h.x, minf(h.y, h.z)) * 0.5)
	var inner := h - Vector3(r, r, r)
	var points := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var core := Vector3(sx * inner.x, sy * inner.y, sz * inner.z)
				for axis in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
					points.append(core + axis * r)
	# Support planes: 6 faces, 12 edge bevels and 8 corners of the polytope.
	var normals: Array[Vector3] = []
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		normals.append(n)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			normals.append(Vector3(a, b, 0).normalized())
			normals.append(Vector3(a, 0, b).normalized())
			normals.append(Vector3(0, a, b).normalized())
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				normals.append(Vector3(sx, sy, sz).normalized())
	var vertices := PackedVector3Array()
	var face_normals := PackedVector3Array()
	for n in normals:
		var top := -INF
		for p in points:
			top = maxf(top, p.dot(n))
		var ring: Array[Vector3] = []
		for p in points:
			if p.dot(n) >= top - 0.000001 and not _has_point(ring, p):
				ring.append(p)
		# Order the polygon around its centre, seen from outside.
		var mid := Vector3.ZERO
		for p in ring:
			mid += p
		mid /= ring.size()
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u)
		var angle := func(p: Vector3) -> float:
			return atan2((p - mid).dot(v), (p - mid).dot(u))
		ring.sort_custom(func(a: Vector3, b: Vector3) -> bool: return angle.call(a) < angle.call(b))
		for i in range(1, ring.size() - 1):
			var a := ring[0]
			var b := ring[i]
			var c := ring[i + 1]
			# Clockwise from outside: the right-hand normal points into the box.
			if (b - a).cross(c - a).dot(n) > 0.0:
				var swap := b
				b = c
				c = swap
			vertices.append_array([center + a, center + b, center + c])
			face_normals.append_array([n, n, n])
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in vertices.size():
		bones.append_array([bind, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
		indices.append(i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = face_normals
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.resource_name = role
	material.albedo_color = ROLE_COLOUR.get(role, Color.WHITE)
	mesh.surface_set_material(0, material)
	return mesh


static func _has_point(list: Array[Vector3], p: Vector3) -> bool:
	for q in list:
		if q.distance_squared_to(p) < 0.0000001:
			return true
	return false
