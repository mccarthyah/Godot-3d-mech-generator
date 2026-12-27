class_name Mech
extends Node3D
## Procedural bipedal mech, assembled entirely from primitives at runtime.
##
## Mirrors the creature [code]Quadruped[/code] contract: [method rebuild] takes
## a plain [Dictionary] of parameters, clears the subtree and rebuilds the whole
## rig, while [method _process] drives a small animation library. The same pose
## evaluator powers live preview and offline sprite/GLB export through
## [method sample_export_pose] / [method export_duration].

const MechMaterials = preload("res://scripts/mech/mech_materials.gd")

# Design-unit geometry (metres). Height/bulk scale these at build time.
const FOOT_H := 0.16
const SHIN_LEN := 0.40
const THIGH_LEN := 0.46
const TORSO_LEN := 0.72
const HEAD_H := 0.30

const CLIP_LENGTHS := {"Idle": 4.0, "Walk": 1.4, "Run": 0.9, "Jump": 1.1, "Attack": 0.8, "Aim": 1.6}
const LOOP_CLIPS := ["Idle", "Walk", "Run"]

# --- Rig nodes (rebuilt each refresh) --------------------------------------
var body: Node3D
var head: Node3D
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var shoulders: Array[Node3D] = []
var arms: Array[Node3D] = []

var _rest_rot: Dictionary = {}
var _rest_pos: Dictionary = {}
var displayed: Dictionary = {}

var motion := "Idle"
var previous_motion := "Idle"
var base_motion := "Idle"
var clock := 0.0
var playback_speed := 1.0
var export_sampling := false
signal returned_to_base(clip: String)


# === Primitive mesh helpers ================================================

static func box(w: float, h: float, d: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(w, h, d)
	return m


static func cyl(r: float, h: float, seg: int = 20) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = maxf(r, 0.001)
	m.bottom_radius = maxf(r, 0.001)
	m.height = maxf(h, 0.002)
	m.radial_segments = seg
	return m


static func cone(r: float, h: float, seg: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = maxf(r, 0.001)
	m.height = maxf(h, 0.002)
	m.radial_segments = seg
	return m


static func sph(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = maxf(r, 0.001)
	m.height = maxf(r * 2.0, 0.002)
	m.radial_segments = 24
	m.rings = 16
	return m


static func cap(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = maxf(r, 0.001)
	m.height = maxf(h, r * 2.0 + 0.002)
	m.radial_segments = 18
	m.rings = 8
	return m


static func tor(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = maxf(inner, 0.001)
	m.outer_radius = maxf(outer, inner + 0.001)
	m.ring_segments = 12
	m.rings = 32
	return m


func part(parent: Node3D, mesh: Mesh, pos: Vector3, size: Vector3, material: Material, role: String = "", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = pos
	item.scale = size
	item.rotation = rot
	if material != null:
		item.material_override = material
	if role != "":
		item.set_meta("mech_role", role)
	parent.add_child(item)
	return item


func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _materials(p: Dictionary) -> Dictionary:
	return {
		"chassis": MechMaterials.chassis(p.chassis),
		"panel": MechMaterials.panel(p.panel),
		"armor": MechMaterials.armor(p.accent),
		"frame": MechMaterials.frame(p.frame),
		"accent": MechMaterials.accent(p.accent),
		"cockpit": MechMaterials.cockpit(p.cockpit),
		"glow": MechMaterials.glow(p.accent),
	}


# === Build =================================================================

func rebuild(p: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	hips.clear()
	knees.clear()
	ankles.clear()
	shoulders.clear()
	arms.clear()
	body = null
	head = null
	displayed.clear()
	_rest_rot.clear()
	_rest_pos.clear()

	var H := float(p.get("height", 1.0))
	var bulk := float(p.get("bulk", 1.0))
	var stance := float(p.get("stance_width", 1.0))
	var leg_len := float(p.get("leg_length", 1.0))
	var torso_len := float(p.get("torso_length", 1.0))
	var arm_len := float(p.get("arm_length", 1.0))
	var M := _materials(p)
	var base_style := int(p.get("base_style", 0))
	var torso_style := int(p.get("torso_style", 0))
	var head_style := int(p.get("head_style", 0))
	var arm_style := int(p.get("arm_style", 1))
	var shoulder_style := int(p.get("shoulder_style", 4))
	var weapon := int(p.get("weapon", 0))
	var thruster := int(p.get("thruster", 0))

	var footH := FOOT_H * H
	var shinLen := SHIN_LEN * leg_len * H
	var thighLen := THIGH_LEN * leg_len * H
	var hipY := footH + shinLen + thighLen
	var torsoTop := TORSO_LEN * torso_len * H
	var hipHalf := 0.17 * stance * bulk

	body = pivot(self, Vector3(0, hipY, 0))
	_build_torso(body, M, H, bulk, torso_style, torsoTop)
	head = pivot(body, Vector3(0, torsoTop, 0))
	_build_head(head, M, bulk, head_style)
	_build_shoulders(body, M, H, bulk, torsoTop, shoulder_style, arm_style, weapon, arm_len)
	_build_legs(body, M, H, bulk, hipHalf, thighLen, shinLen, footH, base_style)
	_build_thrusters(body, M, bulk, torsoTop, shinLen, thruster)

	_record_rest()
	motion = "Idle"
	previous_motion = "Idle"
	base_motion = "Idle"
	clock = 0.0


func _build_torso(parent: Node3D, M: Dictionary, H: float, bulk: float, style: int, torsoTop: float) -> void:
	var w := 0.20 * bulk
	var d := 0.15 * bulk
	match style:
		1: w *= 0.9; d *= 0.9      # tapered
		2: w *= 1.1; d *= 1.1      # hunched
		3: w *= 0.78; d *= 0.82    # slim
	part(parent, box(w * 1.7, 0.24 * H, d * 1.7), Vector3(0, 0.04 * H, 0), Vector3.ONE, M.chassis, "torso")
	part(parent, box(w * 2.0, torsoTop * 0.66, d * 2.0), Vector3(0, torsoTop * 0.48, -0.01 * H), Vector3.ONE, M.chassis, "torso")
	part(parent, box(w * 1.7, torsoTop * 0.46, 0.05 * bulk), Vector3(0, torsoTop * 0.5, d + 0.02 * bulk), Vector3.ONE, M.armor, "trim")
	part(parent, box(w * 1.5, 0.16 * H, d * 1.5), Vector3(0, torsoTop * 0.88, 0), Vector3.ONE, M.chassis, "torso")
	part(parent, box(w * 2.02, 0.05 * H, d * 2.02), Vector3(0, torsoTop * 0.42, 0), Vector3.ONE, M.accent, "trim")
	part(parent, box(w * 0.5, 0.16 * H, d * 0.3), Vector3(0, torsoTop * 0.52, d * 1.7), Vector3.ONE, M.glow, "light")
	if style == 2:
		part(parent, box(w * 1.1, 0.18 * H, d * 1.2), Vector3(0, torsoTop * 0.95, -d * 0.6), Vector3.ONE, M.panel, "torso")


func _build_head(parent: Node3D, M: Dictionary, bulk: float, style: int) -> void:
	var r := 0.15 * bulk
	if style == 0:
		_build_helmet(parent, M, r)
		return
	part(parent, sph(r), Vector3(0, HEAD_H * 0.55, 0), Vector3.ONE, M.cockpit, "head")
	part(parent, tor(r * 0.7, r * 1.05), Vector3(0, HEAD_H * 0.3, 0), Vector3.ONE, M.frame, "head")
	part(parent, box(r * 1.7, HEAD_H * 0.3, r * 0.7), Vector3(0, HEAD_H * 0.55, r * 0.75), Vector3.ONE, M.frame, "head")
	part(parent, box(r * 1.5, HEAD_H * 0.08, r * 0.2), Vector3(0, HEAD_H * 0.58, r * 1.05), Vector3.ONE, M.accent, "light")
	match style:
		1:
			part(parent, box(r * 1.9, HEAD_H * 0.12, r * 0.3), Vector3(0, HEAD_H * 0.55, r * 0.95), Vector3.ONE, M.accent, "light")
		2:
			part(parent, cyl(0.012 * bulk, 0.3 * bulk), Vector3(0, HEAD_H * 1.1, -r * 0.3), Vector3.ONE, M.frame, "head")
			part(parent, sph(0.03 * bulk), Vector3(0, HEAD_H * 1.25, -r * 0.3), Vector3.ONE, M.accent, "light")
		3:
			for s in [-1.0, 1.0]:
				part(parent, cone(0.05 * bulk, 0.3 * bulk), Vector3(s * r * 0.7, HEAD_H * 1.0, -r * 0.2), Vector3.ONE, M.frame, "head", Vector3(s * 0.4, 0, 0))


func _build_helmet(parent: Node3D, M: Dictionary, r: float) -> void:
	part(parent, box(r * 2.1, HEAD_H * 0.62, r * 1.8), Vector3(0, HEAD_H * 0.5, 0), Vector3.ONE, M.chassis, "head")
	part(parent, box(r * 1.6, HEAD_H * 0.22, r * 0.14), Vector3(0, HEAD_H * 0.52, r * 0.92), Vector3.ONE, M.cockpit, "light")
	part(parent, box(r * 1.9, HEAD_H * 0.1, r * 0.5), Vector3(0, HEAD_H * 0.14, r * 0.5), Vector3.ONE, M.frame, "head")
	part(parent, box(r * 1.5, HEAD_H * 0.1, r * 1.3), Vector3(0, HEAD_H * 0.86, 0), Vector3.ONE, M.frame, "head")


func _build_legs(parent: Node3D, M: Dictionary, H: float, bulk: float, hipHalf: float, thighLen: float, shinLen: float, footH: float, base_style: int) -> void:
	for side in [-1.0, 1.0]:
		var hip := pivot(parent, Vector3(side * hipHalf, 0, 0))
		hips.append(hip)
		part(hip, sph(0.10 * bulk), Vector3.ZERO, Vector3.ONE, M.frame, "joint")
		part(hip, cyl(0.10 * bulk, thighLen, 18), Vector3(0, -thighLen * 0.5, 0), Vector3.ONE, M.panel, "leg")
		var knee := pivot(hip, Vector3(0, -thighLen, 0))
		knees.append(knee)
		part(knee, sph(0.085 * bulk), Vector3.ZERO, Vector3.ONE, M.frame, "joint")
		part(knee, cyl(0.082 * bulk, shinLen, 18), Vector3(0, -shinLen * 0.5, 0), Vector3.ONE, M.chassis, "leg")
		part(knee, box(0.15 * bulk, 0.15 * bulk, 0.08 * bulk), Vector3(0, -0.01 * bulk, 0.1 * bulk), Vector3.ONE, M.armor, "joint")
		var ankle := pivot(knee, Vector3(0, -shinLen, 0))
		ankles.append(ankle)
		_build_foot(ankle, M, H, bulk, footH, base_style)
		if base_style == 1:
			knee.rotation.x = -0.7
			ankle.rotation.x = 1.0


func _build_foot(ankle: Node3D, M: Dictionary, H: float, bulk: float, footH: float, style: int) -> void:
	match style:
		0: # Stomper: wide, flat, grounded foot.
			var fw := 0.20 * bulk
			var fd := 0.30 * bulk
			part(ankle, box(fw * 2.0, footH, fd * 2.0), Vector3(0, -footH * 0.5, fd * 0.45), Vector3.ONE, M.chassis, "foot")
			part(ankle, box(fw * 1.2, footH * 0.7, fd * 0.7), Vector3(0, -footH * 0.85, fd * 1.2), Vector3.ONE, M.frame, "foot")
			part(ankle, cyl(0.07 * bulk, footH * 0.9, 14), Vector3(0, -footH * 0.4, -fd * 0.2), Vector3.ONE, M.frame, "joint")
		1: # Reverse joint: forward wedge foot.
			part(ankle, box(0.18 * bulk, footH * 0.8, 0.42 * bulk), Vector3(0, -footH * 0.4, 0.14 * bulk), Vector3.ONE, M.chassis, "foot")
			part(ankle, cone(0.09 * bulk, 0.22 * bulk), Vector3(0, -footH * 0.3, 0.34 * bulk), Vector3.ONE, M.frame, "foot", Vector3(PI, 0, 0))
		2: # Wheel foot.
			part(ankle, cyl(0.15 * bulk, 0.12 * H, 18), Vector3(0, -footH * 0.5, 0.04), Vector3.ONE, M.frame, "foot", Vector3(0, 0, PI / 2.0))
			part(ankle, box(0.08 * bulk, footH * 0.8, 0.1 * bulk), Vector3(0, -footH * 0.5, -0.08), Vector3.ONE, M.chassis, "foot")
		3: # Claw foot.
			for a in [-0.45, 0.0, 0.45]:
				part(ankle, cone(0.045 * bulk, 0.26 * bulk), Vector3(sin(a) * 0.12 * bulk, -footH * 0.3, 0.14 * bulk), Vector3.ONE, M.chassis, "foot", Vector3(0, 0, a))


func _build_shoulders(parent: Node3D, M: Dictionary, H: float, bulk: float, torsoTop: float, shoulder_style: int, arm_style: int, weapon: int, arm_len: float) -> void:
	var w := 0.20 * bulk
	for side in [-1.0, 1.0]:
		var sh := pivot(parent, Vector3(side * (w * 1.1), torsoTop * 0.82, 0))
		shoulders.append(sh)
		match shoulder_style:
			0:
				pass
			1:
				part(sh, sph(0.16 * bulk), Vector3.ZERO, Vector3.ONE, M.panel, "shoulder")
			2:
				part(sh, cone(0.07 * bulk, 0.26 * bulk), Vector3(0, 0.1 * bulk, 0), Vector3.ONE, M.frame, "shoulder", Vector3(-0.5 * side, 0, 0))
			3:
				part(sh, box(0.16 * bulk, 0.14 * bulk, 0.22 * bulk), Vector3(0, 0, -0.1 * bulk), Vector3.ONE, M.chassis, "shoulder")
				part(sh, cyl(0.05 * bulk, 0.12 * bulk, 12), Vector3(0, 0, -0.22 * bulk), Vector3.ONE, M.glow, "light", Vector3(PI / 2.0, 0, 0))
			4:
				# Armour block with a tilted, vented pod on top (reference look).
				part(sh, box(0.2 * bulk, 0.2 * bulk, 0.22 * bulk), Vector3(0, -0.02 * bulk, 0), Vector3.ONE, M.armor, "shoulder")
				var pod := pivot(sh, Vector3(side * 0.03 * bulk, 0.18 * bulk, -0.02 * bulk))
				pod.rotation.z = -side * 0.2
				part(pod, box(0.14 * bulk, 0.22 * bulk, 0.18 * bulk), Vector3.ZERO, Vector3.ONE, M.frame, "shoulder")
				for y in [-0.06, 0.0, 0.06]:
					part(pod, box(0.1 * bulk, 0.02 * bulk, 0.01 * bulk), Vector3(0, y * bulk + 0.02 * bulk, 0.095 * bulk), Vector3.ONE, M.panel, "shoulder")
		if arm_style == 0:
			continue
		var elbow := pivot(sh, Vector3(0, -0.22 * bulk, 0))
		arms.append(elbow)
		_build_arm(elbow, M, H, bulk, arm_style, weapon, arm_len, side)


func _build_arm(elbow: Node3D, M: Dictionary, H: float, bulk: float, arm_style: int, weapon: int, arm_len: float, side: float) -> void:
	var upperLen := 0.24 * arm_len * H
	var foreLen := 0.24 * arm_len * H
	match arm_style:
		1: # Humanoid.
			part(elbow, cyl(0.06 * bulk, upperLen, 14), Vector3(0, -upperLen * 0.5, 0), Vector3.ONE, M.chassis, "arm")
			var fore := pivot(elbow, Vector3(0, -upperLen, 0))
			fore.rotation.x = 0.3
			part(fore, cyl(0.05 * bulk, foreLen, 14), Vector3(0, -foreLen * 0.5, 0), Vector3.ONE, M.panel, "arm")
			part(fore, box(0.1 * bulk, 0.08 * bulk, 0.12 * bulk), Vector3(0, -foreLen, 0), Vector3.ONE, M.frame, "hand")
			_build_weapon(fore, M, bulk, weapon, side)
		2: # Cannon arm.
			part(elbow, cyl(0.09 * bulk, upperLen + foreLen, 16), Vector3(0, -(upperLen + foreLen) * 0.5, 0), Vector3.ONE, M.chassis, "arm")
			part(elbow, cyl(0.11 * bulk, 0.1 * bulk, 16), Vector3(0, -(upperLen + foreLen), 0), Vector3.ONE, M.frame, "arm")
			_build_weapon(elbow, M, bulk, weapon, side)
		3: # Claw arm.
			part(elbow, cyl(0.07 * bulk, upperLen, 14), Vector3(0, -upperLen * 0.5, 0), Vector3.ONE, M.chassis, "arm")
			var fore := pivot(elbow, Vector3(0, -upperLen, 0))
			part(fore, cyl(0.06 * bulk, foreLen * 0.6, 14), Vector3(0, -foreLen * 0.3, 0), Vector3.ONE, M.panel, "arm")
			for s in [-1.0, 1.0]:
				part(fore, cone(0.04 * bulk, foreLen * 0.7), Vector3(s * 0.05 * bulk, -foreLen * 0.7, 0), Vector3.ONE, M.frame, "hand", Vector3(s * 0.6, 0, 0))
			_build_weapon(fore, M, bulk, weapon, side)


func _build_weapon(mount: Node3D, M: Dictionary, bulk: float, weapon: int, side: float) -> void:
	match weapon:
		0:
			pass
		1: # Blaster.
			part(mount, box(0.08 * bulk, 0.1 * bulk, 0.22 * bulk), Vector3(0, -0.02 * bulk, 0.12 * bulk), Vector3.ONE, M.panel, "weapon")
			part(mount, cyl(0.025 * bulk, 0.22 * bulk, 12), Vector3(0, -0.02 * bulk, 0.26 * bulk), Vector3.ONE, M.frame, "weapon", Vector3(PI / 2.0, 0, 0))
		2: # Cannon.
			part(mount, cyl(0.07 * bulk, 0.34 * bulk, 16), Vector3(0, -0.02 * bulk, 0.2 * bulk), Vector3.ONE, M.frame, "weapon", Vector3(PI / 2.0, 0, 0))
			part(mount, cyl(0.05 * bulk, 0.05 * bulk, 16), Vector3(0, -0.02 * bulk, 0.38 * bulk), Vector3.ONE, M.glow, "light", Vector3(PI / 2.0, 0, 0))
		3: # Melee blade.
			part(mount, box(0.04 * bulk, 0.5 * bulk, 0.02 * bulk), Vector3(0, -0.1 * bulk, 0.08 * bulk), Vector3.ONE, M.accent, "weapon")
		4: # Shield.
			part(mount, cyl(0.16 * bulk, 0.04 * bulk, 20), Vector3(side * 0.16 * bulk, -0.1 * bulk, 0.05 * bulk), Vector3.ONE, M.panel, "weapon", Vector3(0, 0, PI / 2.0))
			part(mount, tor(0.05 * bulk, 0.16 * bulk), Vector3(side * 0.16 * bulk, -0.1 * bulk, 0.07 * bulk), Vector3.ONE, M.accent, "light", Vector3(0, 0, PI / 2.0))


func _build_thrusters(parent: Node3D, M: Dictionary, bulk: float, torsoTop: float, shinLen: float, thruster: int) -> void:
	if thruster == 0:
		return
	if thruster in [1, 3]:
		for s in [-1.0, 1.0]:
			part(parent, box(0.12 * bulk, 0.3 * bulk, 0.18 * bulk), Vector3(s * 0.14 * bulk, torsoTop * 0.55, -0.22 * bulk), Vector3.ONE, M.chassis, "thruster")
			part(parent, cyl(0.05 * bulk, 0.1 * bulk, 12), Vector3(s * 0.14 * bulk, torsoTop * 0.38, -0.3 * bulk), Vector3.ONE, M.glow, "light", Vector3(PI / 2.0, 0, 0))
	if thruster in [2, 3]:
		for knee in knees:
			part(knee, cyl(0.04 * bulk, 0.08 * bulk, 12), Vector3(0.06 * bulk, -shinLen * 0.3, 0), Vector3.ONE, M.glow, "light", Vector3(0, 0, PI / 2.0))


func _record_rest() -> void:
	_rest_rot.clear()
	_rest_pos.clear()
	var nodes: Array[Node3D] = [body, head]
	nodes.append_array(hips)
	nodes.append_array(knees)
	nodes.append_array(ankles)
	nodes.append_array(shoulders)
	nodes.append_array(arms)
	for n in nodes:
		_rest_rot[n] = n.rotation
		_rest_pos[n] = n.position


# === Animation =============================================================

func _pose(clip: String, t: float) -> Dictionary:
	var ch := {
		"body_y": 0.0, "body_pitch": 0.0, "body_yaw": 0.0, "head_pitch": 0.0,
		"hip": [0.0, 0.0], "knee": [0.0, 0.0], "ankle": [0.0, 0.0],
		"shoulder": [0.0, 0.0], "arm": [0.0, 0.0],
	}
	match clip:
		"Idle":
			var ph := t * TAU / CLIP_LENGTHS["Idle"]
			ch.body_y = sin(ph) * 0.012
			ch.head_pitch = sin(ph * 0.5) * 0.03
			for i in 2:
				ch.hip[i] = sin(ph + float(i) * PI) * 0.02
				ch.knee[i] = 0.06 + sin(ph + float(i) * PI) * 0.01
				ch.ankle[i] = -ch.knee[i]
				ch.shoulder[i] = sin(ph + float(i) * PI) * 0.03
		"Walk":
			var ph := t * TAU / CLIP_LENGTHS["Walk"]
			for i in 2:
				var s := sin(ph + float(i) * PI)
				ch.hip[i] = s * 0.5
				ch.knee[i] = 0.15 + maxf(0.0, -s) * 0.6
				ch.ankle[i] = -ch.knee[i] * 0.7 + s * 0.1
				ch.shoulder[i] = -s * 0.4
			ch.body_y = absf(sin(ph)) * 0.04
			ch.body_pitch = 0.05
		"Run":
			var ph := t * TAU / CLIP_LENGTHS["Run"]
			for i in 2:
				var s := sin(ph + float(i) * PI)
				ch.hip[i] = s * 0.8
				ch.knee[i] = 0.2 + maxf(0.0, -s) * 0.9
				ch.ankle[i] = -ch.knee[i] * 0.7
				ch.shoulder[i] = -s * 0.7
			ch.body_y = absf(sin(ph)) * 0.08
			ch.body_pitch = 0.18
		"Jump":
			var p := clampf(t / CLIP_LENGTHS["Jump"], 0.0, 1.0)
			var lift := sin(PI * p)
			ch.body_y = lift * 0.5
			for i in 2:
				ch.hip[i] = -lift * 0.5
				ch.knee[i] = 0.15 + lift * 0.9
				ch.ankle[i] = -ch.knee[i] * 0.5
				ch.shoulder[i] = -lift * 0.5
		"Attack":
			var p := clampf(t / CLIP_LENGTHS["Attack"], 0.0, 1.0)
			var ext := sin(PI * p)
			ch.shoulder[0] = -ext * 1.3
			ch.arm[0] = -ext * 0.4
			ch.body_pitch = 0.08 * ext
			ch.shoulder[1] = ext * 0.3
		"Aim":
			var p := clampf(t / CLIP_LENGTHS["Aim"], 0.0, 1.0)
			var hold := sin(PI * minf(p * 1.6, 1.0))
			for i in 2:
				ch.shoulder[i] = -hold * 1.1
				ch.arm[i] = -hold * 0.5
	return ch


func _apply(ch: Dictionary) -> void:
	body.position = _rest_pos[body] + Vector3(0.0, ch.body_y, 0.0)
	body.rotation = _rest_rot[body] + Vector3(ch.body_pitch, ch.body_yaw, 0.0)
	head.rotation = _rest_rot[head] + Vector3(ch.head_pitch, 0.0, 0.0)
	for i in 2:
		hips[i].rotation = _rest_rot[hips[i]] + Vector3(ch.hip[i], 0.0, 0.0)
		knees[i].rotation = _rest_rot[knees[i]] + Vector3(ch.knee[i], 0.0, 0.0)
		ankles[i].rotation = _rest_rot[ankles[i]] + Vector3(ch.ankle[i], 0.0, 0.0)
	for i in shoulders.size():
		shoulders[i].rotation = _rest_rot[shoulders[i]] + Vector3(ch.shoulder[i], 0.0, 0.0)
		if i < arms.size():
			arms[i].rotation = _rest_rot[arms[i]] + Vector3(ch.arm[i], 0.0, 0.0)


func _lerp_ch(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		var va = a[k]
		if va is Array:
			var arr := []
			var vb = b.get(k, va)
			for i in va.size():
				var bb = vb[i] if (vb is Array and vb.size() > i) else va[i]
				arr.append(lerpf(va[i], float(bb), t))
			out[k] = arr
		else:
			out[k] = lerpf(va, float(b.get(k, va)), t)
	return out


func _process(delta: float) -> void:
	if not is_instance_valid(body):
		return
	var dt := delta * playback_speed
	var L := float(CLIP_LENGTHS.get(motion, 4.0))
	if motion in LOOP_CLIPS:
		clock += dt
		if clock > L:
			clock -= L
	else:
		clock += dt
		if clock >= L:
			motion = base_motion
			clock = 0.0
			returned_to_base.emit(motion)
	var target := _pose(motion, clock)
	if displayed.is_empty():
		displayed = target
	else:
		displayed = _lerp_ch(displayed, target, 1.0 - exp(-dt * 12.0))
	_apply(displayed)


func play_motion(clip: String) -> void:
	if clip in LOOP_CLIPS:
		base_motion = clip
	motion = clip
	clock = 0.0


# === Export hooks =========================================================

func export_duration(clip: String) -> float:
	return float(CLIP_LENGTHS.get(clip, 4.0))


func sample_export_pose(clip: String, seconds: float) -> void:
	motion = clip
	clock = seconds
	_apply(_pose(clip, seconds))
