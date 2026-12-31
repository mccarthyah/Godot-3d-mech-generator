extends SceneTree
## Makeup is a face style: off by default, soft adds blush and lip tint, bold adds eyeshadow.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)



func _all_front_facing(mesh: ArrayMesh) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	var count: int = idx.size() if idx != null else v.size()
	for t in range(0, count, 3):
		var a := v[idx[t]] if idx != null else v[t]
		var b := v[idx[t + 1]] if idx != null else v[t + 1]
		var c := v[idx[t + 2]] if idx != null else v[t + 2]
		if (b - a).cross(c - a).z < -0.000001:
			return false
	return true


func _max_alpha(mesh: ArrayMesh) -> float:
	var alpha := 0.0
	for c in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		alpha = maxf(alpha, c.a)
	return alpha


func _mean_colour(mesh: ArrayMesh) -> Color:
	var sum := Color(0, 0, 0, 0)
	var colours: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for c in colours:
		sum += c
	return sum / colours.size()


func _run() -> void:
	_check(CharacterParams.new().makeup == "none", "Makeup should default to none")
	_check(CharacterParams.parse({"makeup": "glitter"}).makeup == "none", "Unknown makeup should normalise to none")
	var saved := CharacterParams.new()
	saved.makeup = "bold"
	_check(CharacterParams.parse(saved.to_dict()).makeup == "bold", "Makeup did not round-trip")

	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var character: Character = main.get_node("CharacterRoot")
	var head := character._head
	var p := CharacterParams.new()
	p.skin = Color("e0a987")

	p.makeup = "none"
	character.set_params(p)
	character._rebuild()
	_check(not head.get_node("Blush").visible and not head.get_node("LipTint").visible
		and not head.get_node("EyeShadow").visible, "No makeup should hide every cosmetic layer")

	p.makeup = "soft"
	character.set_params(p)
	character._rebuild()
	var blush: MeshInstance3D = head.get_node("Blush")
	_check(blush.visible and head.get_node("LipTint").visible, "Soft should show blush and lip tint")
	_check(not head.get_node("EyeShadow").visible, "Soft should not add eyeshadow")
	_check(blush.material_override.albedo_color.a < 0.4, "Soft blush should be light")
	var cheeks := blush.mesh.get_aabb()
	_check(absf(cheeks.get_center().x) < 0.7 and cheeks.size.x > 0.9, "Blush should sit across both cheeks")

	p.makeup = "bold"
	p.eye_spacing = 1.0
	character.set_params(p)
	character._rebuild()
	var shadow: MeshInstance3D = head.get_node("EyeShadow")
	var lashes: MeshInstance3D = head.get_node("LowerLashes")
	_check(shadow.visible and lashes.visible, "Bold should show the eye look by default")
	_check(shadow.mesh.get_aabb().get_center().y > head.get_node("Blush").mesh.get_aabb().get_center().y,
		"Eyeshadow should sit above the blush")
	_check(blush.material_override.albedo_color.a > 0.4, "Bold blush should be stronger")
	_check(_max_alpha(shadow.mesh) > 0.2 and _max_alpha(shadow.mesh) <= 1.0, "Shadow should have visible, bounded alpha")

	# Each shadow look paints differently, and none hides the layer.
	var colours := {}
	for look in ["wash", "halo", "sweep", "sunset"]:
		p.eye_shadow = look
		character.set_params(p)
		character._rebuild()
		_check(shadow.visible, "Shadow look %s should show" % look)
		colours[look] = _mean_colour(shadow.mesh)
	for a in colours:
		for b in colours:
			if a < b:
				_check(not colours[a].is_equal_approx(colours[b]), "Looks %s and %s should differ" % [a, b])
	p.eye_shadow = "none"
	character.set_params(p)
	character._rebuild()
	_check(not shadow.visible, "Shadow none should hide the shadow layer")

	p.lower_lashes = "none"
	character.set_params(p)
	character._rebuild()
	_check(not lashes.visible, "Lashes none should hide the lashes")
	for style in ["outer", "dots", "fan"]:
		p.lower_lashes = style
		character.set_params(p)
		character._rebuild()
		_check(lashes.visible and lashes.mesh.get_surface_count() == 1, "Lash style %s should build" % style)
		_check(lashes.mesh.get_aabb().size.y < 0.2, "Lashes should stay within the eye height (%s)" % style)

	# The eye look must sit on the eye rings, not on the cheek below them.
	p.lower_lashes = "outer"
	character.set_params(p)
	character._rebuild()
	var eye_centre_y: float = head.get_node("Eyes").position.y
	var lash_box: AABB = lashes.mesh.get_aabb()
	_check(absf(lash_box.get_center().y - eye_centre_y) < 0.25, "Lashes should sit beside the eye, not on the cheek")
	_check(shadow.mesh.get_aabb().get_center().y > eye_centre_y - 0.25, "Shadow should sit on the lid, not below it")

	# Every overlay triangle must face the camera, or one eye is culled.
	for look in ["wash", "halo", "sweep", "sunset"]:
		p.eye_shadow = look
		character.set_params(p)
		character._rebuild()
		_check(_all_front_facing(shadow.mesh), "Shadow %s has back-facing triangles" % look)
	for style in ["outer", "dots", "fan"]:
		p.lower_lashes = style
		character.set_params(p)
		character._rebuild()
		_check(_all_front_facing(lashes.mesh), "Lashes %s have back-facing triangles" % style)
	p.eye_shadow = "wash"
	p.lower_lashes = "outer"

	p.makeup = "soft"
	p.eye_shadow = "wash"
	p.lower_lashes = "outer"
	character.set_params(p)
	character._rebuild()
	_check(not shadow.visible and not lashes.visible, "Soft should not show the eye look")

	# The creator's Makeup, Shadow and Lashes rows cycle their styles.
	var ui: CreatorUI = main.get_node("Overlay/UI")
	ui.set_params(CharacterParams.new())
	ui._cycle("makeup", 1)
	_check(ui._params.makeup == "soft", "Creator row should cycle makeup to soft")
	ui._cycle("eye_shadow", 1)
	_check(ui._params.eye_shadow == "halo", "Shadow row should cycle from wash to halo")
	ui._cycle("lower_lashes", 1)
	_check(ui._params.lower_lashes == "dots", "Lashes row should cycle from outer to dots")

	print("Makeup checks: %d failures" % failures)
	quit(failures)
