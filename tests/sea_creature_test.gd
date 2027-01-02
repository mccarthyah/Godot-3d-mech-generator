extends SceneTree
## Sea creature generator: each plan builds, styles recolour, seeds repeat, and values clamp.
const Sea = preload("res://scripts/sea/sea_creature.gd")
const Design = preload("res://scripts/sea/sea_design.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _run() -> void:
	var counts := {}
	for plan in Design.PLANS.size():
		var values := Design.DEFAULT.duplicate(true)
		values.plan = plan
		var creature := Sea.new()
		root.add_child(creature)
		creature.rebuild(values)
		var parts := _parts(creature)
		_check(parts.size() >= 3, "%s should have several parts" % Design.PLANS[plan])
		_check(_finite(creature), "%s has non-finite vertices" % Design.PLANS[plan])
		counts[plan] = parts.size()
		creature.queue_free()
	_check(counts[0] != counts[1] and counts[1] != counts[2], "Plans should differ in structure")

	# Styles recolour the same plan without changing its structure.
	var styled := Sea.new()
	root.add_child(styled)
	var first := {}
	for style in Design.STYLES:
		var values := Design.DEFAULT.duplicate(true)
		values.style = style
		styled.rebuild(values)
		first[style] = _body_colour(styled)
	_check(not first["Stylised"].is_equal_approx(first["Bioluminescent"]), "Styles should recolour the body")
	_check(not first["Stylised"].is_equal_approx(first["Semi-realistic"]), "Styles should recolour the body (semi)")

	# The same seed gives the same creature, and different seeds usually differ.
	_check(Design.generate(7) == Design.generate(7), "A seed should always produce the same creature")
	_check(Design.generate(7) != Design.generate(8), "Neighbouring seeds should differ")

	# Bad values are clamped or replaced.
	var bad := Design.normalize({"plan": 9, "style": "Glitter", "scale": 50.0, "stretch": -2.0, "count": 99})
	_check(bad.plan == Design.PLANS.size() - 1, "Plan should clamp to the last plan")
	_check(bad.style == Design.DEFAULT.style, "Unknown style should fall back to the default")
	_check(is_equal_approx(bad.scale, Design.LIMITS.scale[1]), "Scale should clamp to its maximum")
	_check(is_equal_approx(bad.stretch, Design.LIMITS.stretch[0]), "Stretch should clamp to its minimum")
	_check(bad["count"] == Design.LIMITS.count[1], "Count should clamp to its maximum")

	styled.queue_free()
	# Export writes a GLB that reads back with every part.
	for plan in Design.PLANS.size():
		var values := Design.DEFAULT.duplicate(true)
		values.plan = plan
		var creature := Sea.new()
		root.add_child(creature)
		creature.rebuild(values)
		var path := "user://sea_export_%d.glb" % plan
		_check(creature.export_glb(path) == OK, "%s should export to GLB" % Design.PLANS[plan])
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		_check(doc.append_from_file(path, state) == OK, "%s GLB should re-import" % Design.PLANS[plan])
		var scene := doc.generate_scene(state)
		_check(scene != null and scene.find_children("*", "MeshInstance3D", true, false).size() >= 3,
			"%s GLB should keep its meshes" % Design.PLANS[plan])
		if scene:
			scene.free()
		creature.queue_free()

	print("Sea creature checks: %d failures" % failures)
	quit(failures)


func _parts(node: Node) -> Array:
	var found := []
	for child in node.get_children():
		if child is MeshInstance3D:
			found.append(child)
	return found


func _finite(node: Node) -> bool:
	for part: MeshInstance3D in _parts(node):
		for vertex: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if not (is_finite(vertex.x) and is_finite(vertex.y) and is_finite(vertex.z)):
				return false
	return true


func _body_colour(node: Node) -> Color:
	var part: MeshInstance3D = _parts(node)[0]
	return part.material_override.albedo_color if part.material_override else part.get_active_material(0).albedo_color
