class_name Mech
extends Node3D
## Industrial mech built from the rigged reference model.
##
## [code]assets/mech/industrial_mech_rigged.glb[/code] carries a 16-bone skeleton
## and baked clips (Idle, Walk, Jump, Punch, Shoot, Duck). [method rebuild]
## instances it, recolours its parts from the colourway and toggles the optional
## parts (missile pods, cannon, hazard stripes, exhaust, ear fins). Motion plays
## through the model's own [AnimationPlayer], so the live preview, the sprite
## exporter and the GLB exporter all sample the same clips.

const MechMaterials = preload("res://scripts/mech/mech_materials.gd")
const KIT := preload("res://assets/mech/industrial_mech_rigged.glb")

## The model is about 4.6 units tall; this maps it to roughly 1.85 m.
const KIT_SCALE := 0.4

## Clip name -> length in seconds. Matches the clips baked into the GLB.
const CLIP_LENGTHS := {"Idle": 2.0, "Walk": 1.2, "Jump": 1.2, "Punch": 0.8, "Shoot": 0.9, "Duck": 1.4}
const LOOP_CLIPS := ["Idle", "Walk"]

## Reference material colours (sRGB), used to recognise a part's paint role
## when the importer does not keep the material name.
const ROLE_REFERENCE := {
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

## Optional-part groups, keyed by base part name (digits and dashes removed).
const OPTIONAL_GROUPS := {
	"missiles": ["missile pod", "launcher face", "launcher port"],
	"gun": ["gun body", "gun top", "muzzle rim", "muzzle bore"],
	"hazard": ["hazard"],
	"exhaust": ["back exhaust", "exhaust rim", "exhaust opening"],
	"ears": ["ear"],
	"shoulder_armor": ["shoulder armor"],
	"knee_plates": ["knee shield", "knee cap side"],
	"flank_plates": ["chest side", "abdomen plate"],
	"bolts": ["chest bolt", "side bolt", "thigh bolt", "knee bolt", "shoulder bolt"],
}

signal returned_to_base(clip: String)

var skeleton: Skeleton3D
var player: AnimationPlayer
var motion := "Idle"
var base_motion := "Idle"
var playback_speed := 1.0:
	set(value):
		playback_speed = value
		if player != null:
			player.speed_scale = value


func _ready() -> void:
	pass


# === Build =================================================================

func rebuild(p: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	skeleton = null
	player = null

	var height := float(p.get("height", 1.0))
	var bulk := float(p.get("bulk", 1.0))
	scale = Vector3(KIT_SCALE * bulk, KIT_SCALE * height, KIT_SCALE * bulk)

	var root := KIT.instantiate() as Node3D
	add_child(root)
	var skeletons: Array = root.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		skeleton = skeletons[0] as Skeleton3D
	var players: Array = root.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		player = players[0] as AnimationPlayer
		player.animation_finished.connect(_on_animation_finished)
		player.speed_scale = playback_speed
		for clip in CLIP_LENGTHS:
			if player.has_animation(clip):
				var anim := player.get_animation(clip)
				anim.loop_mode = Animation.LOOP_LINEAR if clip in LOOP_CLIPS else Animation.LOOP_NONE

	var cache := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var item := node as MeshInstance3D
		var role := _role_of(item)
		if not cache.has(role):
			cache[role] = _material_for(role, p)
		item.material_override = cache[role]
		item.visible = _is_visible(item.name, p)

	motion = "Idle"
	base_motion = "Idle"
	play_motion("Idle")


## Paint role of a part, from its reference material (name first, colour second).
func _role_of(item: MeshInstance3D) -> String:
	if item.mesh == null or item.mesh.get_surface_count() == 0:
		return "blue"
	var mat := item.mesh.surface_get_material(0) as BaseMaterial3D
	if mat == null:
		return "blue"
	if ROLE_REFERENCE.has(mat.resource_name):
		return mat.resource_name
	var best := "blue"
	var best_distance := INF
	for role in ROLE_REFERENCE:
		var ref: Color = ROLE_REFERENCE[role]
		var c: Color = mat.albedo_color
		var distance := absf(c.r - ref.r) + absf(c.g - ref.g) + absf(c.b - ref.b)
		if distance < best_distance:
			best_distance = distance
			best = role
	return best


func _material_for(role: String, p: Dictionary) -> Material:
	match role:
		"glow":
			if int(p.get("visor", 0)) == 1:
				return MechMaterials.paint(p.get("black", ROLE_REFERENCE.black))
			return MechMaterials.glow(p.get("glow", ROLE_REFERENCE.glow))
		"steel":
			return MechMaterials.paint(p.get("steel", ROLE_REFERENCE.steel), 0.8, 0.35)
		"gold":
			return MechMaterials.paint(p.get("gold", ROLE_REFERENCE.gold), 0.6, 0.4)
		"black":
			return MechMaterials.paint(p.get("black", ROLE_REFERENCE.black), 0.1, 0.8)
		_:
			return MechMaterials.paint(p.get(role, ROLE_REFERENCE[role]))


func _is_visible(part_name: String, p: Dictionary) -> bool:
	var base := _base_name(part_name)
	for option in OPTIONAL_GROUPS:
		if base in OPTIONAL_GROUPS[option]:
			return int(p.get(option, 1)) == 1
	return true


## "launcher port1-10" -> "launcher port"
func _base_name(part_name: String) -> String:
	var out := ""
	for c in part_name:
		if not (c.is_valid_int() or c == "-"):
			out += c
	return out.strip_edges()


# === Animation =============================================================

func play_motion(clip: String) -> void:
	if player == null or not player.has_animation(clip):
		return
	motion = clip
	if clip in LOOP_CLIPS:
		base_motion = clip
	player.play(clip)
	player.speed_scale = playback_speed


func export_duration(clip: String) -> float:
	if player != null and player.has_animation(clip):
		return player.get_animation(clip).length
	return float(CLIP_LENGTHS.get(clip, 2.0))


## Export helper: pose the model at an exact time within a clip.
func sample_export_pose(clip: String, seconds: float) -> void:
	if player == null or not player.has_animation(clip):
		return
	motion = clip
	player.play(clip)
	player.seek(seconds, true)
	player.pause()


func _on_animation_finished(finished: StringName) -> void:
	if String(finished) in LOOP_CLIPS:
		return
	if String(finished) != motion:
		return
	motion = base_motion
	play_motion(base_motion)
	returned_to_base.emit(motion)
