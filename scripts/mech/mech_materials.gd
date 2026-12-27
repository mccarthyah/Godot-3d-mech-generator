class_name MechMaterials
extends RefCounted
## StandardMaterial3D looks for the mech creator.
##
## Mechs read as manufactured objects, so the palette leans on metalness,
## painted panels and emissive accent/lighting instead of the creature's
## organic skin. Each builder call returns a fresh material so colour changes
## never mutate shared state and the GLB exporter can bake overrides safely.

static func chassis(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.35
	m.roughness = 0.45
	return m


## Painted, non-emissive armour plate (yellow in the reference look).
static func armor(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.2
	m.roughness = 0.38
	return m


static func panel(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.25
	m.roughness = 0.62
	return m


static func frame(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.92
	m.roughness = 0.33
	return m


static func accent(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.35
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.7
	return m


static func cockpit(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.12
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.28
	return m


static func glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.0
	m.roughness = 0.5
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.25
	return m
