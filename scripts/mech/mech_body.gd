class_name MechBody
extends RefCounted
## Builds the mech body in code from kit_layout.gd: a Skeleton3D with the
## reference bones and one rigid box per part. Parts follow the GLB kit's
## conventions (one bone each, skin binds at the inverse of the bone's global
## rest, paint role on the material's resource_name) so the equipment code can
## use them unchanged.

const Layout := preload("res://scripts/mech/kit_layout.gd")
## Edge rounding radius in skeleton units, and grid segments per face.
const EDGE_RADIUS := 0.09
const SEGMENTS := 6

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


## One rounded box in skeleton rest space, every vertex bound to [param bind].
## Edges and corners are rounded by [constant EDGE_RADIUS] (capped at a fraction
## of the part's smallest side) so the panels catch light like the kit's.
## Faces are clockwise seen from outside, which is Godot's front face.
static func _box_mesh(center: Vector3, size: Vector3, bind: int, role: String) -> ArrayMesh:
	var h := size * 0.5
	var r := minf(EDGE_RADIUS, minf(h.x, minf(h.y, h.z)) * 0.5)
	var inner := h - Vector3(r, r, r)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
		[Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.BACK, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT],
		[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for face in faces:
		var normal: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var start := vertices.size()
		for j in SEGMENTS + 1:
			for i in SEGMENTS + 1:
				var a := -1.0 + 2.0 * i / SEGMENTS
				var b := -1.0 + 2.0 * j / SEGMENTS
				var on_face := normal + u * a + v * b
				# Project onto the rounded box: clamp to the inner core, push out by r.
				var p := on_face * h
				var core := Vector3(clampf(p.x, -inner.x, inner.x), clampf(p.y, -inner.y, inner.y), clampf(p.z, -inner.z, inner.z))
				var away := p - core
				var n := away.normalized() if away.length_squared() > 0.0 else normal
				vertices.append(center + core + n * r)
				normals.append(n)
		for j in SEGMENTS:
			for i in SEGMENTS:
				var k := start + j * (SEGMENTS + 1) + i
				var quad := [k, k + 1, k + SEGMENTS + 2, k, k + SEGMENTS + 2, k + SEGMENTS + 1]
				for t in range(0, 6, 3):
					var ia: int = quad[t]
					var ib: int = quad[t + 1]
					var ic: int = quad[t + 2]
					var tri_normal := (vertices[ib] - vertices[ia]).cross(vertices[ic] - vertices[ia])
					var centroid := (vertices[ia] + vertices[ib] + vertices[ic]) / 3.0 - center
					if tri_normal.dot(centroid) > 0.0:
						indices.append_array([ia, ic, ib])
					else:
						indices.append_array([ia, ib, ic])
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in vertices.size():
		bones.append_array([bind, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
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
