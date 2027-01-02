extends SceneTree
## Sea creature generator: each plan builds, styles recolour, seeds repeat, and values clamp.
const Sea = preload("res://scripts/sea/sea_creature.gd")
const Design = preload("res://scripts/sea/sea_design.gd")
const Forge = preload("res://addons/character_forge/api.gd")
const Baker = preload("res://addons/character_forge/sprite_baker.gd")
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
	# Each plan should have its own silhouette, so the bounding boxes must differ.
	var silhouettes := {}
	for plan in Design.PLANS.size():
		var shape := Sea.new()
		shape.build({"plan": plan})
		var box := AABB()
		for item: MeshInstance3D in shape.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(item.transform * item.get_aabb())
		silhouettes[str(box.size.snapped(Vector3.ONE * 0.05))] = true
		shape.free()
	_check(silhouettes.size() == Design.PLANS.size(), "Plans should have distinct silhouettes")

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

	# Character forge: the sea kind validates, resolves by name and by preset.
	_check(Forge.validate({"id":"Reef1","kind":"sea","preset":"Jellyfish"}) == "", "Sea preset should validate")
	_check(Forge.validate({"id":"Reef2","kind":"sea","overrides":{"plan":"Crustacean","style":"Bioluminescent","count":7}}) == "", "Sea overrides should validate")
	_check(Forge.validate({"id":"Reef3","kind":"sea","overrides":{"style":"Neon"}}) != "", "Unknown sea style should fail")
	_check(Forge.validate({"id":"Reef4","kind":"sea","preset":"Kraken"}) != "", "Unknown sea preset should fail")
	var named := Sea.new()
	named.build(Forge.Actor.resolve({"id":"Reef2","kind":"sea","overrides":{"plan":"Crustacean","style":"Bioluminescent"}}))
	_check(named.v.plan == Sea.CRUSTACEAN and named.v.style == "Bioluminescent", "Sea overrides should reach the builder")
	named.free()

	# Clips: every clip the forge exposes has a sprite plan and a length, and Strike plays once.
	for clip in Sea.CLIPS:
		_check(not Baker.plan_clip("sea", clip, 128, 12, 8).is_empty(), "Sprite plan for " + clip)
		var timed := Sea.new()
		_check(timed.export_duration(clip) == Sea.CLIPS[clip], "Duration for " + clip)
		timed.free()
	var posed := Sea.new()
	posed.build({"plan": Sea.FISH})
	posed.sample_export_pose("Idle", 0.0)
	_check(posed.position == Vector3.ZERO, "Idle starts at rest")
	posed.sample_export_pose("Strike", Sea.CLIPS.Strike * 0.5)
	_check(posed.position.z > 0.2, "Strike lunges forward")
	posed.free()
	var swimmer := Sea.new()
	root.add_child(swimmer)
	swimmer.build({"plan": Sea.JELLY})
	swimmer.sample_export_pose("Swim", 0.3)
	var moved := false
	for limb in swimmer._limbs:
		if not (limb.part as MeshInstance3D).transform.is_equal_approx(Transform3D.IDENTITY):
			moved = true
	_check(moved, "Jellyfish tentacles should move in Swim")
	# Posing the live model must not change the GLB, which builds its own rest copy.
	var rest_path := "user://sea_rest.glb"
	_check(swimmer.export_glb(rest_path) == OK, "Posed creature should still export")
	swimmer.free()

	# Rig: the sea kind builds in the capture rig and samples without error.
	var rig := Baker.Rig.new()
	root.add_child(rig)
	rig.build("sea", Forge.Actor.resolve({"id":"Rig","kind":"sea"}))
	rig.sample("Swim", 0.3)
	_check(rig.bounds().size.length() > 0.5, "Sea rig has bounds")
	rig.free()

	# The cephalopod is a long mantle with arms hanging below it: long, and taller than a fish's body.
	var squid := Sea.new()
	squid.build({"plan": Sea.CEPHALOPOD, "count": 8})
	var squid_box := AABB()
	for item: MeshInstance3D in squid.find_children("*", "MeshInstance3D", true, false):
		squid_box = squid_box.merge(item.transform * item.get_aabb())
	_check(squid_box.size.z > 0.6 and squid_box.size.y > 0.3, "Cephalopod proportions %s" % squid_box.size)
	squid.free()

	# The eel is a long thin body; the ray is wide and flat.
	for plan_case in [[Sea.EEL, "eel"], [Sea.RAY, "ray"]]:
		var shaped := Sea.new()
		shaped.build({"plan": plan_case[0]})
		var box := AABB()
		for item: MeshInstance3D in shaped.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(item.transform * item.get_aabb())
		if plan_case[1] == "eel":
			_check(box.size.z > 1.0 and box.size.z > 2.5 * box.size.y, "Eel proportions %s" % box.size)
		else:
			_check(box.size.x > 1.6 and box.size.y < 0.4, "Ray proportions %s" % box.size)
		shaped.free()

	# Detail: fish, eel, crustacean and ray carry dark eye pupils; every plan gains surface detail.
	for plan_case in [[Sea.FISH, 2], [Sea.EEL, 2], [Sea.CRUSTACEAN, 2], [Sea.RAY, 2]]:
		var detailed := Sea.new()
		detailed.build({"plan": plan_case[0]})
		var pupils := 0
		for item: MeshInstance3D in detailed.find_children("*", "MeshInstance3D", true, false):
			if String(item.name).begins_with("Membrane"):
				pupils += 1
		_check(pupils >= plan_case[1], "Plan %d should have pupils, found %d" % [plan_case[0], pupils])
		detailed.free()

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
