extends "res://scripts/wardrobe_parts.gd"
## All plates are children of the segment they protect. Keep joint pivots free.


func _init() -> void:
	fabric.metallic = 0.32
	fabric.roughness = 0.54
	dark.albedo_color = Color("16212b")
	gem.emission_enabled = true
	gem.emission = Color("17bbda")


func chest(parent: Node3D, id: String) -> void:
	if id == "none":
		return
	root = parent
	var heavy := id == "siege"
	part("NeckSeal", M.profile([Vector4(0.079, 0.265, 0.079, 0),
		Vector4(0.059, 0.319, 0.062, 0), Vector4(0.056, 0.359, 0.058, 0)]), dark)
	part("Carrier", M.profile([Vector4(0.132, 0.113, 0.113, 0),
		Vector4(0.151, 0.2, 0.123, 0), Vector4(0.153, 0.253, 0.115, 0),
		Vector4(0.084, 0.29, 0.089, 0)], 16, 0.68), dark)
	for s: float in [-1, 1]:
		var x := s * 0.069
		var plate := part("ChestPlate", M.profile([Vector4(0.041, -0.059, 0.012, 0),
			Vector4(0.065, -0.032, 0.024, 0), Vector4(0.065, 0.036, 0.027, 0),
			Vector4(0.05, 0.058, 0.016, 0)], 12, 0.5), fabric, Vector3(x, 0.207, 0.112))
		plate.rotation.y = s * 0.26
		bar("Chevron", dark, Vector3(s * 0.019, 0.19, 0.153), Vector3(s * 0.112, 0.226, 0.128), 0.009)
		bar("Signal", gem, Vector3(s * 0.027, 0.194, 0.159), Vector3(s * 0.084, 0.216, 0.144), 0.003)
		box("BackPlate", fabric, Vector3(x, 0.202, -0.113), Vector3(0.093, 0.132, 0.036)).rotation.y = -s * 0.29
	if heavy:
		for i in 3:
			var y := 0.051 + i * 0.037
			part("AbdominalPlate", M.profile([Vector4(0.131, y, 0.115, 0),
				Vector4(0.144, y + 0.01, 0.128, 0), Vector4(0.145, y + 0.034, 0.129, 0)], 16, 0.66), shadow if i == 1 else fabric)
		box("PowerCell", shadow, Vector3(0, 0.19, -0.136), Vector3(0.075, 0.177, 0.055))
		for i in 4:
			box("CoolingFin", gem if i == 0 else dark, Vector3(0, 0.24 - i * 0.03, -0.165), Vector3(0.055, 0.012, 0.006))
	else:
		for i in range(-2, 3):
			var pos := Vector3(i * 0.046, 0.119, 0.126 - 0.006 * i * i)
			box("UtilityPouch", shadow, pos, Vector3(0.042, 0.069, 0.036)).rotation.y = i * 0.24
			box("Flap", fabric, pos + Vector3(0, 0.02, 0.017), Vector3(0.043, 0.023, 0.014)).rotation.y = i * 0.24


func arm(joints: Dictionary, side: float, id: String) -> void:
	if id == "none":
		return
	root = joints.upper
	var heavy := id == "siege"
	var offset := Vector3(side * 0.017, 0, 0)
	var size := Vector3.ONE if heavy else Vector3(0.83, 0.68, 0.87)
	part("Pauldron", M.profile([Vector4(0.073, -0.067, 0.08, 0),
		Vector4(0.079, -0.049, 0.086, 0), Vector4(0.073, 0.02, 0.082, 0),
		Vector4(0.049, 0.05, 0.06, 0), Vector4(0.001, 0.055, 0.001, 0)], 12, 0.65), fabric, offset, size)
	part("PauldronEdge", M.profile([Vector4(0.074, -0.068, 0.081, 0),
		Vector4(0.08, -0.053, 0.087, 0)], 12, 0.65), shadow, offset, size)
	if heavy:
		root = joints.fore
		part("Bracer", M.profile([Vector4(0.046, -0.106, 0.049, 0),
			Vector4(0.055, -0.084, 0.056, 0), Vector4(0.058, -0.019, 0.061, 0)], 10, 0.68), fabric)
		box("WristDisplay", gem, Vector3(0, -0.057, 0.058), Vector3(0.024, 0.039, 0.005))


func leg(joints: Dictionary, side: float, width: float, p: CharacterParams) -> void:
	root = joints.thigh
	if p.outfit == "patrol":
		var pos := Vector3(side * 0.059 * width, -0.071, 0.012)
		box("CargoPocket", dark, pos, Vector3(0.032, 0.078, 0.089))
		box("CargoFlap", silver, pos + Vector3(side * 0.015, 0.024, 0), Vector3(0.008, 0.014, 0.078))
	elif p.outfit == "vector" and p.armor != "siege":
		bar("LegSeam", gem, Vector3(side * width * 0.045, -0.024, 0.062),
			Vector3(side * width * 0.031, -0.098, 0.061), 0.004)
	if p.armor == "none":
		return
	if p.armor == "siege" and not Catalog.has_skirt(p.outfit):
		part("ThighPlate", M.profile([Vector4(0.035, -0.116, 0.013, 0.058),
			Vector4(0.054, -0.086, 0.023, 0.059), Vector4(0.058, -0.027, 0.021, 0.061)], 12, 0.55),
			fabric, Vector3.ZERO, Vector3(width, 1, 1))
	root = joints.shin
	part("KneeGuard", M.profile([Vector4(0.024, -0.046, 0.012, 0.056),
		Vector4(0.049, -0.012, 0.026, 0.058), Vector4(0.048, 0.026, 0.025, 0.057),
		Vector4(0.026, 0.041, 0.014, 0.052)], 10, 0.62), fabric, Vector3.ZERO, Vector3(width, 1, 1))
