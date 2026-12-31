class_name MaterialFactory
extends RefCounted
## Central place for the few StandardMaterial3D looks used by the avatar.

## Project setting that lets desktop builds use subsurface scattering on skin.
const SKIN_SCATTER_SETTING := "rendering/avatar/skin_subsurface_scatter"

## Subsurface scattering only exists in Forward+ and Mobile. The web build and
## the Compatibility renderer fall back to a rim light, which both support.
static func skin_scatter_enabled() -> bool:
	if not bool(ProjectSettings.get_setting(SKIN_SCATTER_SETTING, true)):
		return false
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"

static func skin(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.metallic = 0.0
	if skin_scatter_enabled():
		# Light scatters under skin, which softens the hard, plastic edge of flat albedo.
		material.subsurf_scatter_enabled = true
		material.subsurf_scatter_skin_mode = true
		material.subsurf_scatter_strength = 0.35
	else:
		# A soft rim lifts the silhouette, so edges stop reading as a flat cut-out.
		material.rim_enabled = true
		material.rim = 0.3
		material.rim_tint = 0.5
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


## Translucent cosmetic layer over the skin. The colour's alpha sets its strength.
## Set vertex_colors when each vertex carries its own colour and alpha.
static func makeup(color: Color, vertex_colors := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = vertex_colors
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.5
	material.metallic = 0.0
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
