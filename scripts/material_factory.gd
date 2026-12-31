class_name MaterialFactory
extends RefCounted
## Central place for the few StandardMaterial3D looks used by the avatar.

static func skin(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic = 0.0
	# Light scatters under skin, which softens the hard, plastic edge of flat albedo.
	material.subsurf_scatter_enabled = true
	material.subsurf_scatter_skin_mode = true
	material.subsurf_scatter_strength = 0.35
	return material


static func cloth(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	return material


static func hair(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	material.metallic = 0.0
	# Strands catch a stretched highlight across their length instead of a flat matte sheen.
	material.anisotropy_enabled = true
	material.anisotropy = 0.6
	return material


static func eye_white() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.89, 0.83)
	material.roughness = 0.35
	material.metallic = 0.0
	return material


static func eye(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.26
	material.metallic = 0.0
	return material


static func pupil() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.03, 0.03, 0.04)
	material.roughness = 0.2
	material.metallic = 0.0
	return material


static func glint() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 1.0, 1.0)
	material.roughness = 0.05
	material.metallic = 0.0
	return material


static func metal(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.85
	material.roughness = 0.3
	return material
