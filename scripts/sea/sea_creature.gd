extends "res://scripts/common/generator_builder.gd"
## Builds a sea creature from three body plans, using the shared tissue primitive.
## The model is metres-scale, +Z facing. Animation comes in a later step.
const Tissue = preload("res://scripts/alien/tissue.gd")
const Design = preload("res://scripts/sea/sea_design.gd")
const ModelExport := preload("res://scripts/common/model_export.gd")
## Clip lengths in seconds. Idle and Swim loop; Strike plays once and returns to the base motion.
const CLIPS := {"Idle": 3.2, "Swim": 1.6, "Strike": 0.9}
## How far each kind of moving part swings, in radians, at full amplitude.
const SWING := {"fin": 0.3, "claw": 0.15, "wing": 0.5, "wave": 0.12}
const H := Tissue.HIDE
const D := Tissue.DARK
const C := Tissue.SHELL
const B := Tissue.BONE
const L := Tissue.LIGHT
const MUSCLE := Tissue.MUSCLE
const PLATE := Tissue.PLATE
const SPIKE := Tissue.SPIKE
const TUBE := Tissue.TUBE

const FISH := 0
const JELLY := 1
const CRUSTACEAN := 2
const CEPHALOPOD := 3
const EEL := 4
const RAY := 5

var skin: Tissue
var v: Dictionary
var _clip := ""
var _base := "Idle"
var _clock := 0.0
## Moving parts: each entry swings its mesh about a pivot during poses.
var _limbs: Array = []


func build(values: Dictionary, coarse := false) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	v = Design.normalize(values)
	_limbs.clear()
	var colours: Array = Design.STYLES[v.style]
	skin = Tissue.new(colours)
	skin.coarse = coarse
	scale = Vector3.ONE * v.scale
	match v.plan:
		FISH: _fish()
		JELLY: _jelly()
		CRUSTACEAN: _crustacean()
		CEPHALOPOD: _cephalopod()
		EEL: _eel()
		RAY: _ray()
	_details()


func rebuild(values: Dictionary) -> void:
	build(values)


func _fish() -> void:
	var s: float = v.stretch
	skin.strand(self, Vector3(0, 0, -0.42 * s), Vector3(0, 0, 0.42 * s), 0.2, H, Vector3.ZERO, 1.0, MUSCLE)
	# A flat tail and a dorsal fin.
	skin.strand(self, Vector3(0, 0, -0.4 * s), Vector3(0, 0, -0.72 * s), 0.16, C, Vector3.ZERO, 0.25, PLATE)
	skin.strand(self, Vector3(0, 0.12, 0.1 * s), Vector3(0, 0.12, -0.3 * s), 0.1, B, Vector3(0, 0.12, 0), 0.1, PLATE)
	for sign_value: float in [-1.0, 1.0]:
		_limb(skin.strand(self, Vector3(sign_value * 0.18, -0.02, 0.15 * s), Vector3(sign_value * 0.38, -0.08, 0.05 * s),
			0.05, B, Vector3.ZERO, 0.4, PLATE), Vector3(sign_value * 0.18, -0.02, 0.15 * s), Vector3(0, 0, 1), sign_value, 0.0, "fin")
		skin.strand(self, Vector3(sign_value * 0.12, 0.05, 0.3 * s), Vector3(sign_value * 0.13, 0.06, 0.31 * s),
			0.03, L, Vector3.ZERO, 1.0, MUSCLE)
	# Luminous spots along the flank, one per count.
	var count: int = v["count"]
	for i in count:
		var t := float(i) / maxf(1.0, float(count - 1))
		var z := lerpf(-0.3 * s, 0.3 * s, t)
		skin.strand(self, Vector3(0.2, 0.02, z), Vector3(0.205, 0.02, z + 0.01), 0.022, L, Vector3.ZERO, 1.0, MUSCLE)


func _jelly() -> void:
	var s: float = v.stretch
	skin.strand(self, Vector3(0, 0.3, 0), Vector3(0, 0.62, 0), 0.3, H, Vector3.ZERO, 1.0, TUBE, 4)
	var count: int = v["count"]
	for i in count:
		var angle: float = TAU * i / float(count)
		var root := Vector3(cos(angle) * 0.18, 0.28, sin(angle) * 0.18)
		var drop: float = 0.55 * s * (0.8 + 0.4 * (i % 2))
		var tip := root + Vector3(cos(angle) * 0.05, -drop, sin(angle) * 0.05)
		_limb(skin.strand(self, root, tip, 0.03, L, Vector3(cos(angle) * 0.1, 0, sin(angle) * 0.1), 1.0, MUSCLE), root, Vector3(-sin(angle), 0, cos(angle)), 1.0, angle, "tentacle")


## A torpedo mantle with side fins and eyes, and one arm per count, trailing behind.
func _cephalopod() -> void:
	var s: float = v.stretch
	skin.strand(self, Vector3(0, 0.02, -0.3 * s), Vector3(0, 0.02, 0.2 * s), 0.25, H, Vector3.ZERO, 1.0, TUBE, 4)
	# Triangular side fins at the rear of the mantle.
	for sign_value: float in [-1.0, 1.0]:
		skin.strand(self, Vector3(sign_value * 0.16, 0.0, -0.25 * s), Vector3(sign_value * 0.36, -0.02, -0.5 * s),
			0.06, C, Vector3.ZERO, 0.4, PLATE)
		skin.strand(self, Vector3(sign_value * 0.2, 0.1, 0.06 * s), Vector3(sign_value * 0.21, 0.11, 0.07 * s),
			0.065, L, Vector3.ZERO, 1.0, MUSCLE)
	# The funnel under the head.
	skin.strand(self, Vector3(0, -0.16, 0.18 * s), Vector3(0, -0.26, 0.3 * s), 0.05, B, Vector3.ZERO, 1.0, PLATE)
	# Arms alternate in length and curl back from the head. Suckers sit on the outer half.
	var count: int = v["count"]
	for i in count:
		var angle: float = TAU * i / float(count)
		var root := Vector3(cos(angle) * 0.1, -0.1, 0.05 * s + sin(angle) * 0.05)
		var reach: float = (0.8 + 0.4 * (i % 2)) * s
		var tip := root + Vector3(cos(angle) * 0.18 * reach, -0.28 * reach, -0.62 * reach)
		var bend := Vector3(cos(angle) * 0.12, -0.04, 0)
		_limb(skin.strand(self, root, tip, 0.035, C, bend, 0.8, MUSCLE), root, Vector3.RIGHT, 1.0, i * 0.8, "arm")
		for j in 3:
			var t := 0.5 + 0.15 * j
			var spot := root.lerp(tip, t) + bend * (4.0 * t * (1.0 - t))
			_limb(skin.strand(self, spot, spot + Vector3(cos(angle) * 0.01, -0.005, 0.005), 0.012, L, Vector3.ZERO, 1.0, MUSCLE), root, Vector3.RIGHT, 1.0, i * 0.8, "arm")


## A long, sinuous body that tapers to the tail. Each segment waves about the body axis.
func _eel() -> void:
	var s: float = v.stretch
	var segments := 8
	for i in segments:
		var t0 := float(i) / segments
		var t1 := float(i + 1) / segments
		var a := _eel_point(t0, s)
		var b := _eel_point(t1, s)
		var part := skin.strand(self, a, b, lerpf(0.04, 0.14, t0), H, Vector3.ZERO, 1.0, MUSCLE)
		_limb(part, Vector3.ZERO, Vector3.UP, 1.0, a.z * 4.0, "wave")
	var ridge_a := _eel_point(0.1, s) + Vector3(0, 0.15, 0)
	var ridge_b := _eel_point(0.9, s) + Vector3(0, 0.1, 0)
	_limb(skin.strand(self, ridge_a, ridge_b, 0.05, C, Vector3.ZERO, 0.3, PLATE), Vector3.ZERO, Vector3.UP, 1.0, 0.0, "wave")
	var head := _eel_point(1.0, s)
	for sign_value: float in [-1.0, 1.0]:
		skin.strand(self, head + Vector3(sign_value * 0.06, 0.05, 0.02), head + Vector3(sign_value * 0.07, 0.06, 0.03),
			0.03, L, Vector3.ZERO, 1.0, MUSCLE)


func _eel_point(t: float, s: float) -> Vector3:
	return Vector3(0.08 * sin(t * TAU * 1.5), 0.0, lerpf(-0.7 * s, 0.6 * s, t))


## A flat disc with long wings that flap about the body axis, and a whip tail.
func _ray() -> void:
	var s: float = v.stretch
	skin.strand(self, Vector3(0, 0.0, -0.3 * s), Vector3(0, 0.02, 0.25 * s), 0.16, H, Vector3.ZERO, 1.0, TUBE, 3)
	for sign_value: float in [-1.0, 1.0]:
		for k in 4:
			var t := float(k) / 3.0
			var root := Vector3(sign_value * 0.12, 0.0, lerpf(0.25 * s, -0.25 * s, t))
			var tip := Vector3(sign_value * 0.95, 0.0, lerpf(0.2, -0.2, t) * s)
			var wing := skin.strand(self, root, tip, 0.07, H, Vector3(0, 0.05, 0), 1.0, MUSCLE)
			# Mirrored amplitude so both wings lift together.
			_limb(wing, Vector3.ZERO, Vector3.BACK, sign_value, 0.0, "wing")
		_eye(Vector3(sign_value * 0.1, 0.11, 0.22 * s), 0.035, sign_value)
	_limb(skin.strand(self, Vector3(0, 0, -0.3 * s), Vector3(0, 0.0, -1.0 * s), 0.03, C, Vector3(0, 0.03, 0), 0.5, SPIKE),
		Vector3.ZERO, Vector3.UP, 1.0, 0.0, "wave")


func _crustacean() -> void:
	var s: float = v.stretch
	skin.strand(self, Vector3(0, 0.05, -0.1), Vector3(0, 0.05, 0.35 * s), 0.2, C, Vector3.ZERO, 0.75, PLATE, 5)
	skin.strand(self, Vector3(0, 0.05, 0.35 * s), Vector3(0, 0.02, 0.6 * s), 0.05, C, Vector3.ZERO, 1.0, SPIKE)
	# Segmented abdomen narrowing to a flat tail fan.
	for i in 4:
		var a := Vector3(0, 0.02, -0.1 * s - i * 0.12 * s)
		var b := Vector3(0, 0.0, -0.1 * s - (i + 1) * 0.12 * s)
		skin.strand(self, a, b, 0.17 - 0.02 * i, C, Vector3.ZERO, 0.9, PLATE)
	skin.strand(self, Vector3(0, 0, -0.6 * s), Vector3(0, 0, -0.78 * s), 0.14, B, Vector3.ZERO, 0.3, PLATE)
	for row in 3:
		for sign_value: float in [-1.0, 1.0]:
			var root := Vector3(sign_value * 0.14, -0.05, 0.1 - row * 0.12)
			var knee := root + Vector3(sign_value * 0.18, -0.18, 0)
			var foot := knee + Vector3(sign_value * 0.05, -0.12, 0)
			skin.strand(self, root, knee, 0.03, B)
			skin.strand(self, knee, foot, 0.022, B)
	# Claws and eye stalks at the front.
	for sign_value: float in [-1.0, 1.0]:
		var wrist := Vector3(sign_value * 0.18, 0, 0.3 * s)
		var hand := Vector3(sign_value * 0.3, 0.05, 0.6 * s)
		_limb(skin.strand(self, wrist, hand, 0.05, C, Vector3.ZERO, 1.0, PLATE), wrist, Vector3.UP, sign_value, 0.0, "claw")
		skin.strand(self, hand, hand + Vector3(sign_value * 0.04, 0.02, 0.1), 0.04, C, Vector3.ZERO, 0.6, SPIKE)
		skin.strand(self, Vector3(sign_value * 0.08, 0.15, 0.3 * s), Vector3(sign_value * 0.1, 0.28, 0.35 * s),
			0.03, L, Vector3.ZERO, 1.0, MUSCLE)


## Writes the creature as a GLB. The export builds its own copy, because the
## shared writer strips material overrides from the model it is given.
func export_glb(path: String) -> Error:
	var copy: Node3D = get_script().new()
	copy.build(v)
	# Unscaled holder, so the copy's own scale is applied exactly once.
	var holder := Node3D.new()
	get_tree().root.add_child(holder)
	holder.add_child(copy)
	var err := ModelExport.write_glb(copy, path, [], 24)
	holder.queue_free()
	return err


func export_duration(clip: String) -> float:
	return CLIPS.get(clip, 0.0)


## Poses the whole body at [param seconds]. Idle bobs and sways, Swim pulses
## forward, and Strike lunges once. Limbs are not posed separately yet.
func sample_export_pose(clip: String, seconds: float) -> void:
	if not CLIPS.has(clip):
		return
	var length: float = CLIPS[clip]
	var phase := TAU * seconds / length
	_pose_limbs(clip, seconds)
	match clip:
		"Idle":
			position = Vector3(0, 0.02 * sin(phase), 0)
			rotation = Vector3(0, 0, 0.03 * sin(phase))
		"Swim":
			position = Vector3(0, 0.04 * sin(2.0 * phase), 0)
			rotation = Vector3(0.06 * sin(phase), 0, 0)
		"Strike":
			var lunge := sin(clampf(seconds / length, 0.0, 1.0) * PI)
			position = Vector3(0, 0, 0.25 * lunge)
			rotation = Vector3(-0.2 * lunge, 0, 0)


## Starts [param clip] for live playback. Loops keep running until another clip starts.
func play_motion(clip: String) -> void:
	if not CLIPS.has(clip):
		return
	_clip = clip
	if clip != "Strike":
		_base = clip
	_clock = 0.0
	set_process(true)
	sample_export_pose(clip, 0.0)


func _process(delta: float) -> void:
	if _clip.is_empty():
		return
	_clock += delta
	var length: float = CLIPS[_clip]
	if _clock >= length:
		if _clip == "Strike":
			_clip = _base
			_clock = fmod(_clock, length)
			returned_to_base.emit("Strike")
		else:
			_clock = fmod(_clock, length)
	sample_export_pose(_clip, _clock)


## Registers a mesh that swings about [param pivot] when posed. [param offset] staggers neighbours.
func _limb(part: MeshInstance3D, pivot: Vector3, axis: Vector3, amp: float, offset: float, group: String) -> void:
	_limbs.append({"part": part, "pivot": pivot, "axis": axis.normalized(), "amp": amp, "offset": offset, "group": group})


func _pose_limbs(clip: String, seconds: float) -> void:
	var length: float = CLIPS[clip]
	var lunge := sin(clampf(seconds / length, 0.0, 1.0) * PI)
	var phase := TAU * seconds / length
	for limb in _limbs:
		var swing: float
		if clip == "Strike":
			swing = limb.amp * 0.7 * lunge
		else:
			var size: float = SWING.get(limb.group, 0.2)
			var rate := 2.0 if clip == "Swim" else 1.0
			swing = limb.amp * size * sin(rate * phase + limb.offset)
		var basis := Basis(limb.axis, swing)
		var part: MeshInstance3D = limb.part
		part.transform = Transform3D(basis, limb.pivot - basis * limb.pivot)


## A dark pupil with a light glint, set on the surface at [param at].
func _eye(at: Vector3, radius: float, side: float) -> void:
	skin.strand(self, at, at + Vector3(side * 0.01, 0, 0.03), radius, D, Vector3.ZERO, 1.0, MUSCLE)
	skin.strand(self, at + Vector3(side * 0.02, radius * 0.5, 0.05), at + Vector3(side * 0.02, radius * 0.5, 0.055),
		radius * 0.25, L, Vector3.ZERO, 1.0, MUSCLE)


## Head and surface detail for each plan: eyes, mouths, gills and feelers.
func _details() -> void:
	var s: float = v.stretch
	match v.plan:
		FISH:
			for side: float in [-1.0, 1.0]:
				_eye(Vector3(side * 0.19, 0.05, 0.3 * s), 0.05, side)
				# Gill cover with ridges, and a jaw with small teeth.
				skin.strand(self, Vector3(side * 0.2, 0.07, 0.3 * s), Vector3(side * 0.21, -0.05, 0.2 * s),
					0.06, C, Vector3(side * 0.05, 0, 0), 0.4, PLATE, 3)
			skin.strand(self, Vector3(0, -0.1, 0.38 * s), Vector3(0, -0.08, 0.5 * s), 0.05, B, Vector3.ZERO, 0.6, PLATE)
			for k in 3:
				var tooth := Vector3(0, -0.1, (0.4 + 0.04 * k) * s)
				skin.strand(self, tooth, tooth + Vector3(0, -0.03, 0.01), 0.012, B, Vector3.ZERO, 1.0, SPIKE)
		EEL:
			var head := _eel_point(1.0, s)
			for side: float in [-1.0, 1.0]:
				_eye(head + Vector3(side * 0.09, 0.05, -0.04 * s), 0.03, side)
			for k in 4:
				var tooth := head + Vector3(0, -0.04, 0.02 + 0.03 * k)
				skin.strand(self, tooth, tooth + Vector3(0, -0.02, 0.01), 0.01, B, Vector3.ZERO, 1.0, SPIKE)
		CRUSTACEAN:
			for side: float in [-1.0, 1.0]:
				_eye(Vector3(side * 0.1, 0.29, 0.36 * s), 0.035, side)
				# Long feelers from the front of the head.
				skin.strand(self, Vector3(side * 0.07, 0.1, 0.55 * s), Vector3(side * 0.12, 0.05, 0.95 * s),
					0.012, L, Vector3(side * 0.05, 0.05, 0), 1.0, MUSCLE)
		CEPHALOPOD:
			# A parrot-like beak where the arms meet.
			for side: float in [-1.0, 1.0]:
				skin.strand(self, Vector3(side * 0.03, -0.12, 0.2 * s), Vector3(0, -0.18, 0.27 * s), 0.02, B, Vector3.ZERO, 1.0, SPIKE)
		JELLY:
			# A frilled bell margin.
			var count: int = v["count"]
			for i in 16:
				var angle: float = TAU * i / 16.0
				var p := Vector3(cos(angle) * 0.3, 0.3, sin(angle) * 0.3)
				skin.strand(self, p, p + Vector3(cos(angle) * 0.02, -0.03, sin(angle) * 0.02), 0.02, L, Vector3.ZERO, 1.0, MUSCLE)
		RAY:
			# Gill slits and a mouth on the underside.
			for side: float in [-1.0, 1.0]:
				for k in 3:
					var slit := Vector3(side * 0.3, -0.02, (0.0 + k * 0.06) * s)
					skin.strand(self, slit, slit + Vector3(side * 0.03, 0, 0.01), 0.012, D, Vector3.ZERO, 1.0, MUSCLE)
			skin.strand(self, Vector3(0, -0.02, 0.2 * s), Vector3(0, -0.02, 0.26 * s), 0.03, D, Vector3.ZERO, 1.0, MUSCLE)
