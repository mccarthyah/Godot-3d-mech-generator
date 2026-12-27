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

## Clips the studio offers. The first seven are baked in the GLB; "Walk and
## Shoot" is built at runtime from the Walk legs and the Shoot arm.
const CLIPS: Array[String] = ["Idle", "Walk", "Jump", "Punch", "Shoot", "Duck", "Walk and Shoot"]

## Shoot repeats its baked cycle this many times per play.
const SHOOT_REPEATS := 3
## Walk and Shoot runs 3 walk cycles against 4 shoot cycles so both loop together.
const WALK_SHOOT_WALK_REPEATS := 3
const WALK_SHOOT_SHOOT_REPEATS := 4
## Multiplies the knee rotation in Walk, so the legs bend more.
const KNEE_GAINS := {"KneeL": 1.6, "KneeR": 1.6}
## Bones the Walk and Shoot clip takes from the Shoot clip (left arm and head).
const SHOOT_BONES := ["ShoulderL", "ElbowL", "Head"]

## Clip name -> length in seconds (after the build-time changes above).
const CLIP_LENGTHS := {"Idle": 2.0, "Walk": 1.2, "Jump": 1.2, "Punch": 0.8, "Shoot": 2.7, "Duck": 1.4, "Walk and Shoot": 3.6}
const LOOP_CLIPS := ["Idle", "Walk", "Walk and Shoot"]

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
		_mount_gun_on_forearm(root, skeleton)
	var players: Array = root.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		player = players[0] as AnimationPlayer
		player.animation_finished.connect(_on_animation_finished)
		player.speed_scale = playback_speed
		_build_clip_library(player)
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


## The right-arm cannon sits at 90 degrees to the forearm in the reference rig,
## so raising the arm swings the barrel up. Turn the hand's rest pose about the
## wrist so the barrel runs along the forearm: the gun then points forward when
## the arm comes up to shoulder height. The skin follows the rotation.
func _mount_gun_on_forearm(root: Node, skel: Skeleton3D) -> void:
	var hand := skel.find_bone("HandL")
	var elbow := skel.find_bone("ElbowL")
	if hand < 0 or elbow < 0:
		return
	var body := Vector3.ZERO
	var muzzle := Vector3.ZERO
	var nb := 0
	var nm := 0
	var to_skel := skel.global_transform.affine_inverse()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var item := node as MeshInstance3D
		var centre := to_skel * (item.global_transform * item.get_aabb().get_center())
		if item.name == "gun body" or item.name == "gun top":
			body += centre
			nb += 1
		elif item.name == "muzzle rim" or item.name == "muzzle bore":
			muzzle += centre
			nm += 1
	if nb == 0 or nm == 0:
		return
	var barrel := ((muzzle / nm) - (body / nb)).normalized()
	var hand_g := skel.get_bone_global_rest(hand)
	var elbow_g := skel.get_bone_global_rest(elbow)
	var forearm := (hand_g.origin - elbow_g.origin).normalized()
	var turn := Basis(Quaternion(barrel, forearm))
	# Pose, not rest: the clips never key the hand, so this holds in every clip.
	var rest_local := skel.get_bone_rest(hand).basis
	var wanted_local := elbow_g.basis.inverse() * turn * hand_g.basis
	skel.set_bone_pose_rotation(hand, (rest_local.inverse() * wanted_local).get_rotation_quaternion())


# === Animation =============================================================

## Replaces the instance's clips with derived copies. The GLB's own animations
## are never edited, so each rebuild starts from the baked data.
func _build_clip_library(player: AnimationPlayer) -> void:
	var source := player.get_animation_library("")
	if source == null or not source.has_animation("Walk") or not source.has_animation("Shoot"):
		return
	var walk := _scale_rotations(source.get_animation("Walk").duplicate(true), KNEE_GAINS)
	var shoot_cycle := source.get_animation("Shoot")
	var walk_cycle := walk
	var lib := AnimationLibrary.new()
	for clip in ["Idle", "Jump", "Punch", "Duck"]:
		if source.has_animation(clip):
			lib.add_animation(clip, source.get_animation(clip).duplicate(true))
	lib.add_animation("Walk", walk)
	lib.add_animation("Shoot", _tile(shoot_cycle, shoot_cycle.length, SHOOT_REPEATS))
	var walk_track_src := _tile(walk_cycle, walk_cycle.length, WALK_SHOOT_WALK_REPEATS)
	var shoot_track_src := _tile(shoot_cycle, shoot_cycle.length, WALK_SHOOT_SHOOT_REPEATS)
	var combo := Animation.new()
	combo.length = walk_track_src.length
	combo.loop_mode = Animation.LOOP_LINEAR
	for i in walk_track_src.get_track_count():
		if _bone_of(walk_track_src, i) not in SHOOT_BONES:
			_append_track(combo, walk_track_src, i)
	for i in shoot_track_src.get_track_count():
		if _bone_of(shoot_track_src, i) in SHOOT_BONES:
			_append_track(combo, shoot_track_src, i)
	lib.add_animation("Walk and Shoot", combo)
	for name in player.get_animation_library_list():
		player.remove_animation_library(name)
	player.add_animation_library("", lib)


## Scales each bone's rotation keys by its gain in [param gains] (slerp from
## rest, so the angle scales). Bones not listed are left alone.
func _scale_rotations(anim: Animation, gains: Dictionary) -> Animation:
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_ROTATION_3D or not gains.has(_bone_of(anim, i)):
			continue
		var gain: float = gains[_bone_of(anim, i)]
		for k in anim.track_get_key_count(i):
			var q: Quaternion = anim.track_get_key_value(i, k)
			anim.track_set_key_value(i, k, Quaternion.IDENTITY.slerp(q, gain))
	return anim


## Repeats one cycle [param repeats] times into a new looping animation. The
## last key returns to the cycle's first pose, so the join is seamless.
func _tile(src: Animation, cycle: float, repeats: int) -> Animation:
	var out := Animation.new()
	out.length = cycle * repeats
	out.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var t := out.add_track(src.track_get_type(i))
		out.track_set_path(t, src.track_get_path(i))
		out.track_set_interpolation_type(t, src.track_get_interpolation_type(i))
		var keys := src.track_get_key_count(i)
		if keys == 0:
			continue
		for r in repeats:
			for k in keys:
				var kt := src.track_get_key_time(i, k)
				if kt >= cycle - 0.0001:
					continue
				out.track_insert_key(t, kt + r * cycle, src.track_get_key_value(i, k), src.track_get_key_transition(i, k))
		out.track_insert_key(t, out.length, src.track_get_key_value(i, 0), 1.0)
	return out


func _append_track(dst: Animation, src: Animation, index: int) -> void:
	var t := dst.add_track(src.track_get_type(index))
	dst.track_set_path(t, src.track_get_path(index))
	dst.track_set_interpolation_type(t, src.track_get_interpolation_type(index))
	for k in src.track_get_key_count(index):
		dst.track_insert_key(t, src.track_get_key_time(index, k), src.track_get_key_value(index, k), src.track_get_key_transition(index, k))


## Bone name of a track path such as "world/Skeleton3D:KneeL".
func _bone_of(anim: Animation, index: int) -> String:
	var path := String(anim.track_get_path(index))
	var colon := path.rfind(":")
	return path.substr(colon + 1) if colon >= 0 else path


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
