extends RefCounted
## The head and its features share a profile in head-local coordinates.
## Keep the skull above the eyes unchanged so existing hats and hair still fit.
const M = preload("res://scripts/mesh_factory.gd")
const Natural = preload("res://scripts/natural_face.gd")
const POWER := 0.9
const BASE := [
	Vector4(0.09, -0.925, 0.10, 0.16), Vector4(0.34, -0.89, 0.37, 0.14),
	Vector4(0.55, -0.81, 0.56, 0.11), Vector4(0.72, -0.69, 0.70, 0.075),
	Vector4(0.845, -0.53, 0.81, 0.035), Vector4(0.925, -0.33, 0.875, 0),
	Vector4(0.947, -0.10, 0.90, -0.016), Vector4(0.96, 0.20, 0.91, -0.025),
	Vector4(0.924, 0.43, 0.88, -0.04), Vector4(0.835, 0.63, 0.79, -0.05),
	Vector4(0.68, 0.80, 0.66, -0.05), Vector4(0.48, 0.915, 0.48, -0.05),
	Vector4(0.25, 0.98, 0.25, -0.05), Vector4(0.04, 1, 0.04, -0.05)
]
# Half widths from chin to cheek, plus the chin extension.
const PROFILES := {
	"round": [0.10, 0.39, 0.62, 0.78, 0.904, 0.963, -0.060],
	"oval": [0.09, 0.30, 0.48, 0.64, 0.773, 0.888, 0.100],
	"square": [0.18, 0.54, 0.78, 0.87, 0.913, 0.938, 0.012],
	"heart": [0.06, 0.22, 0.39, 0.60, 0.804, 0.953, 0.018]
}
var _natural := false
var _nose: MeshInstance3D
var _nostrils: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _upper_lip: MeshInstance3D
var _lower_lip: MeshInstance3D
var _levels := PackedFloat64Array()
var _surface: Array
var _rows: Array = []
var _last: CharacterParams
var _skin: MeshInstance3D
var _eyes: Node3D
var _brows: Array[MeshInstance3D] = []
var _spots: Array[Node3D] = []
var _mouth: MeshInstance3D
var _teeth: MeshInstance3D
var _blush: MeshInstance3D
var _lip_tint: MeshInstance3D
var _shadow: MeshInstance3D
var _lashes: MeshInstance3D
# The mouth's edge curve and half width, reused so the lip tint follows the smile.
var _mouth_edge: Callable
var _mouth_half := 0.0
var _tongue: MeshInstance3D


func create(head: Node3D, eyes: Node3D, skin: Material, brow: Material, ink: Material) -> void:
	_eyes = eyes
	_nose = head.get_node("Nose")
	_upper_lip = _part(head, "UpperLip", MaterialFactory.cloth(Color.WHITE, 0.73))
	_lower_lip = _part(head, "LowerLip", MaterialFactory.cloth(Color.WHITE, 0.62))
	var eye_mat := MaterialFactory.eye(Color.WHITE)
	eye_mat.vertex_color_use_as_albedo = true
	eye_mat.vertex_color_is_srgb = true
	eye_mat.metallic_specular = 0.15
	eye_mat.roughness = 0.6
	for side in ["Left", "Right"]:
		_nostrils.append(_part(head, "Nostril" + side, ink))
		_lids.append(_part(eyes, "Lids" + side, eye_mat))
	_skin = _part(head, "Face", skin)
	_brows = [_part(head, "BrowLeft", brow), _part(head, "BrowRight", brow)]
	_mouth = _part(head, "Mouth", ink)
	_teeth = _part(head, "Teeth", MaterialFactory.cloth(Color("fff8eb"), 0.65))
	_tongue = _part(head, "Tongue", MaterialFactory.cloth(Color("e46273"), 0.65))
	_blush = _part(head, "Blush", MaterialFactory.makeup(Color.WHITE))
	_lip_tint = _part(head, "LipTint", MaterialFactory.makeup(Color.WHITE))
	_shadow = _part(head, "EyeShadow", MaterialFactory.makeup(Color.WHITE, true))
	_lashes = _part(head, "LowerLashes", MaterialFactory.makeup(Color.WHITE, true))
	for child in head.get_children():
		if child.name.begins_with("Freckle"):
			_spots.append(child)


func _part(head: Node3D, label: String, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.material_override = material
	head.add_child(node)
	return node


func update(p: CharacterParams) -> bool:
	var shape := not _last or _natural != p.is_natural() or p.face_shape != _last.face_shape or p.jaw_width != _last.jaw_width \
			or p.chin_length != _last.chin_length
	_natural = p.is_natural()
	if shape:
		_fit_skin(p)
	if _natural:
		_upper_lip.material_override.albedo_color = p.skin.lerp(Color("8d3540"), 0.48).darkened(0.12)
		_lower_lip.material_override.albedo_color = p.skin.lerp(Color("b14c58"), 0.43)
	var eyes_changed := shape or p.eye_spacing != _last.eye_spacing or p.eye_size != _last.eye_size \
			or p.eye_shape != _last.eye_shape or p.eye_tilt != _last.eye_tilt
	if eyes_changed or (_natural and p.eye_color != _last.eye_color):
		_fit_eyes(p)
	if eyes_changed or p.brow_style != _last.brow_style or p.brow_height != _last.brow_height \
			or p.brow_thickness != _last.brow_thickness or p.brow_tilt != _last.brow_tilt:
		_fit_brows(p)
	if shape or p.mouth_style != _last.mouth_style or p.mouth_width != _last.mouth_width \
			or p.mouth_height != _last.mouth_height:
		_fit_mouth(p)
	_fit_makeup(p)
	# Teeth and tongue sit in the same light as the skin, so they warm with it.
	_teeth.material_override.albedo_color = Color("fff8eb").lerp(p.skin, 0.08)
	_tongue.material_override.albedo_color = Color("e46273").lerp(p.skin, 0.15)
	# Character.set_params replaces its normalized copy on each edit.
	_last = p
	return shape


func _fit_skin(p: CharacterParams) -> void:
	_rows = BASE.duplicate()
	var profile: Array = PROFILES.get(p.face_shape, [])
	for i in 6:
		var row: Vector4 = BASE[i]
		var weight := smoothstep(0.33, 0.81, -row.y)
		if not profile.is_empty():
			row.x = profile[i]
			row.y -= weight * profile[6]
		row.x = minf(0.973, row.x * lerpf(1.0, p.jaw_width, weight))
		row.y -= weight * (p.chin_length - 1.0) * 0.54
		_rows[i] = row
	_surface = Natural.smooth_rows(_rows) if _natural else _rows
	_levels.resize(_surface.size())
	for i in _surface.size():
		_levels[i] = _surface[i].y
	_skin.mesh = Natural.profile(_surface, POWER) if _natural else M.profile(_rows, 56, POWER)
	_nose.visible = not _natural
	_eyes.position.y = -0.064 if _natural else -0.108
	for i in 2:
		_eyes.get_child(i).visible = not _natural
		_lids[i].visible = _natural
		_nostrils[i].visible = _natural
		if _natural:
			var x := -0.092 if i == 0 else 0.092
			_nostrils[i].mesh = _band(x, 0.037, func(u: float) -> Vector2:
				var y := -0.331 + signf(x) * u * 0.006
				return Vector2(y - 0.009 * (1.0 - u*u), y + 0.009 * (1.0 - u*u)), 0.005)
	for dot in _spots:
		dot.visible = not _natural
		dot.position.z = _depth(dot.position.x, dot.position.y) + 0.006


## Move facial hair anchors with the underlying jaw. Below the chin, keep
## the width at the beard line and translate the hanging lengths together.
func jaw_point(point: Vector3) -> Vector3:
	var y := maxf(point.y, -0.75)
	for i in range(2, 7):
		var upper: Vector4 = BASE[i]
		if y > upper.y:
			continue
		var lower: Vector4 = BASE[i - 1]
		var t := inverse_lerp(lower.y, upper.y, y)
		var row: Vector4 = _rows[i - 1].lerp(_rows[i], t)
		point.x *= row.x / lerpf(lower.x, upper.x, t)
		var shift := row.y - y
		# Leave the gap below the mouth open even on very short chins.
		point.y += minf(shift, 0.04 + 0.08 * absf(point.x))
		break
	return point


func _depth(x: float, y: float) -> float:
	# Invert the same superellipse used by MeshFactory.profile.
	var i := clampi(_levels.bsearch(y), 1, _surface.size() - 1)
	var upper: Vector4 = _surface[i]
	var lower: Vector4 = _surface[i - 1]
	var row := lower.lerp(upper, clampf(inverse_lerp(lower.y, upper.y, y), 0.0, 1.0))
	var ratio := minf(1.0, absf(x) / row.x)
	var contour := Natural.relief(x, y) if _natural else 0.0
	return contour + row.w + row.z * pow(1.0 - pow(ratio, 2.0 / POWER), POWER * 0.5)


func _fit_eyes(p: CharacterParams) -> void:
	var shape := Vector2.ONE
	var tilt := deg_to_rad(p.eye_tilt)
	match p.eye_shape:
		"round": shape = Vector2(1.12, 0.925)
		"almond":
			shape = Vector2(1.13, 0.68)
			tilt += 0.16
		"relaxed":
			shape = Vector2(1.0, 0.48)
			tilt -= 0.08
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if _natural:
			_lids[i].mesh = Natural.eye(p, side, _eyes.position.y, _depth)
			continue
		var eye := _eyes.get_child(i) as Node3D
		var x := 0.358 * side * p.eye_spacing
		eye.position = Vector3(x, 0, _depth(x, _eyes.position.y) - 0.009)
		eye.rotation = Vector3(0, side * 0.31 * p.eye_spacing, side * tilt)
		eye.scale = Vector3(shape.x * p.eye_size, shape.y * p.eye_size, 1.0)


func _fit_brows(p: CharacterParams) -> void:
	for i in 2:
		var node := _brows[i]
		node.visible = p.brow_style != "none"
		if not node.visible:
			continue
		var side := -1.0 if i == 0 else 1.0
		var center := side * (0.358 * p.eye_spacing + 0.018)
		var height := 0.202 + 0.070 * p.brow_height + 0.16 * (p.eye_size - 1.0)
		if _natural:
			height = 0.072 + 0.047 * p.brow_height + 0.06 * (p.eye_size - 1.0)
		var slope := tan(deg_to_rad(p.brow_tilt)) * 0.18
		var edge := func(u: float) -> Vector2:
			var t := u * side
			var y := height + slope * t
			match p.brow_style:
				"soft": y += 0.065 * (1.0 - t * t) - 0.012 * t
				"arched": y += 0.109 * (1.0 - t * t) + 0.025 * t
				"angled": y += 0.070 * t + 0.038 - 0.08 * absf(t - 0.48)
				"worried": y += 0.035 * (1.0 - t * t) - 0.081 * t
			var r := (0.011 + 0.031 * (1.0 - t * t) - 0.007 * t) * p.brow_thickness
			if _natural:
				y = lerpf(height, y, 0.72)
				r *= 0.66
			return Vector2(y - r, y + r)
		node.mesh = _band(center, 0.225 if _natural else 0.185, edge, 0.009 if _natural else 0.014)


func _fit_mouth(p: CharacterParams) -> void:
	var style := p.mouth_style
	var y := -0.532 + p.mouth_height * 0.066
	var half := (0.109 if style == "surprise" else 0.23) * p.mouth_width
	if _natural:
		half *= 1.17
	var edge := func(u: float) -> Vector2:
		var curve := 1.0 - u * u
		var center := y
		var radius := 0.007 + 0.017 * curve
		match style:
			"smile": center += 0.065 - 0.107 * curve
			"smirk": center += 0.066 * u - 0.047 * curve
			"frown": center -= 0.06 - 0.102 * curve
			"grin", "laugh":
				center += 0.052 - 0.067 * curve
				radius = 0.007 + (0.104 if style == "laugh" else 0.069) * curve
			"surprise": radius = 0.108 * sqrt(maxf(0.0, curve))
		if _natural:
			center = lerpf(y, center, 0.58)
			if style not in ["laugh", "grin", "surprise"]:
				radius *= 0.45
		return Vector2(center - radius, center + radius)
	_upper_lip.visible = _natural
	_lower_lip.visible = _natural
	if _natural:
		var upper := func(u: float) -> Vector2:
			var line: float = edge.call(u).y
			var bow := 0.031 + 0.017 * exp(-pow((absf(u) - 0.3) / 0.22, 2))
			return Vector2(line - 0.004, line + bow * (1.0 - u * u))
		var lower := func(u: float) -> Vector2:
			var line: float = edge.call(u).x
			return Vector2(line - 0.052 * (1.0 - u * u), line + 0.004)
		_upper_lip.mesh = _band(0.0, half, upper, 0.008, 0.014)
		_lower_lip.mesh = _band(0.0, half, lower, 0.008, 0.018)
	_mouth.mesh = _band(0.0, half, edge, 0.012)
	_mouth_edge = edge
	_mouth_half = half
	_teeth.visible = style in ["grin", "laugh"]
	_tongue.visible = style == "laugh"
	if _teeth.visible:
		var teeth := func(u: float) -> Vector2:
			var top: float = edge.call(u * 0.88).y - 0.016
			return Vector2(top - 0.062 * (1.0 - u * u), top)
		_teeth.mesh = _band(0.0, half * 0.88, teeth, 0.021)
	if _tongue.visible:
		var tongue := func(u: float) -> Vector2:
			var bottom: float = edge.call(u * 0.68).x + 0.009
			return Vector2(bottom, bottom + 0.061 * (1.0 - u * u))
		_tongue.mesh = _band(0.0, half * 0.68, tongue, 0.021)


## Cosmetics sit on the skin and follow it. Soft adds blush and a lip tint.
## Bold also adds the eye look: a shadow and lower lashes, each from Mazat's recipes.
func _fit_makeup(p: CharacterParams) -> void:
	var on := p.makeup != "none"
	var bold := p.makeup == "bold"
	_blush.visible = on
	_lip_tint.visible = on
	# The eye look is fitted to the procedural eye rings, so it is off in natural mode.
	var eye_look := bold and not _natural
	_shadow.visible = eye_look and SHADOW_LOOKS.has(p.eye_shadow)
	_lashes.visible = eye_look and LASH_STROKES.has(p.lower_lashes)
	if not on:
		return
	var eye_y := _eyes.position.y
	_blush.material_override.albedo_color = Color(p.skin.lerp(Color("d9707a"), 0.45), 0.5 if bold else 0.32)
	_blush.mesh = _discs([Vector2(-0.5, eye_y - 0.13), Vector2(0.5, eye_y - 0.13)], Vector2(0.2, 0.15))
	if _mouth_edge.is_valid():
		_lip_tint.material_override.albedo_color = Color(Color("7e2446") if bold else Color("b5475f"), 0.7 if bold else 0.45)
		var edge: Callable = _mouth_edge
		var widened := func(u: float) -> Vector2:
			var l: Vector2 = edge.call(u)
			return Vector2(l.x - 0.012, l.y + 0.012)
		_lip_tint.mesh = _band(0.0, _mouth_half * 1.04, widened, 0.0135)
	if _shadow.visible:
		_shadow.mesh = _eye_shadow_mesh(p)
	if _lashes.visible:
		_lashes.mesh = _lower_lash_mesh(p)


## Shadow and lash recipes are adapted from Mazat (MIT, see THIRD_PARTY_NOTICES.md).
## Mazat paints on a 1024px atlas. Its eye socket spans about 160 px across and
## 82 px tall, so these constants convert atlas pixels to socket units.
const LID_CENTRE_PX := 555.0
const LID_HALF_WIDTH_PX := 80.0
const LID_HALF_HEIGHT_PX := 41.0
const LID_CENTRE_X_PX := 660.0
# The eye ring's lid edge, in unscaled eye-node units (see avatar_details.gd).
const LID_RING_HALF_WIDTH := 0.176
# The lash outline oval in avatar_details.gd is centred 0.016 above the eye node.
const LID_RING_CENTRE_Y := 0.016
const LID_RING_HALF_HEIGHT := 0.215
const SHADOW_BASE := Color("7d4f86")
# Mazat's atlas eyes are larger in proportion, so the same recipe needs deeper
# shading and longer lashes to read on these procedural eyes.
const SHADOW_DEPTH := 1.0
const LASH_LENGTH := 2.5
const LASH_THICKNESS := 1.6
# Lid depth, wrap past the outer corner, edge feather and lower rim depth, in atlas pixels.
const SHADOW_LOOKS := {
	"wash": {"lid": 13.0, "wing": 35.0, "feather": 9.0, "lower": 8.0},
	"halo": {"lid": 15.0, "wing": 24.0, "feather": 9.0, "lower": 13.0},
	"sweep": {"lid": 15.0, "wing": 43.0, "feather": 7.0, "lower": 9.0},
	"sunset": {"lid": 14.0, "wing": 42.0, "feather": 4.0, "lower": 10.0},
}
# Each stroke is [root x, tip dx, tip dy, width] in atlas pixels, from the lower lid.
const LASH_STROKES := {
	"outer": [[713.0, 10.0, 5.0, 2.3], [721.0, 12.0, 5.0, 3.3]],
	"dots": [[686.0, 0.0, 2.0, 1.4], [699.0, 0.0, 2.5, 2.1], [711.0, 0.0, 2.0, 2.4]],
	"fan": [[692.0, 3.0, 4.0, 1.6], [707.0, 7.0, 6.0, 2.3], [719.0, 10.0, 5.0, 2.7]],
}


## Point on an eye's lid, in head units. k runs from the inner corner (-1) to the
## outer corner (+1); y_px is the atlas height. The eye node carries the socket's
## position, tilt, shape and size, so the lid follows the eye ring exactly.
func _socket_point(eye: Node3D, side: float, k: float, y_px: float) -> Vector3:
	var local := Vector3(side * k * LID_RING_HALF_WIDTH, LID_RING_CENTRE_Y + (LID_CENTRE_PX - y_px) / LID_HALF_HEIGHT_PX * LID_RING_HALF_HEIGHT, 0.0)
	var head := _eyes.transform * eye.transform * local
	return Vector3(head.x, head.y, _depth(head.x, head.y) + 0.012)


## Upper and lower lid margins in atlas pixels. The lids are ellipses in k.
func _upper_margin(k: float) -> float:
	return LID_CENTRE_PX - LID_HALF_HEIGHT_PX * sqrt(maxf(0.0, 1.0 - minf(k, 1.0) * minf(k, 1.0)))


func _lower_margin(k: float) -> float:
	return LID_CENTRE_PX + 40.0 * sqrt(maxf(0.0, 1.0 - minf(k, 1.0) * minf(k, 1.0)))


func _bell(x: float, width: float) -> float:
	return exp(-(x / width) * (x / width))


func _eye_shadow_mesh(p: CharacterParams) -> ArrayMesh:
	var look: Dictionary = SHADOW_LOOKS[p.eye_shadow]
	var style := p.eye_shadow
	var smoked := SHADOW_BASE.lerp(Color(46, 18, 33) / 255.0, 0.48)
	var under := SHADOW_BASE.lerp(Color(1.0, 88.0 / 255.0, 111.0 / 255.0), 0.51) if style == "halo" \
		else SHADOW_BASE.lerp(smoked, 0.14)
	var light := SHADOW_BASE.lerp(Color(1.0, 239.0 / 255.0, 208.0 / 255.0), 0.91)
	var wing_k: float = look.wing / LID_HALF_WIDTH_PX
	const COLS := 40
	const ROWS := 12
	var verts := PackedVector3Array()
	var colours := PackedColorArray()
	var tris := PackedInt32Array()
	for e in 2:
		var eye := _eyes.get_child(e) as Node3D
		var side := -1.0 if e == 0 else 1.0
		for band in 2:
			var base := verts.size()
			for i in COLS + 1:
				var k := lerpf(-1.0, 1.0 + wing_k, float(i) / COLS)
				var top := _upper_margin(k)
				var bottom := _lower_margin(k)
				var lift := _crease_top(k, look)
				var drop := _crease_bottom(k, look)
				var u := (50.0 + LID_HALF_WIDTH_PX * k) / 131.0
				var tip := clampf((k - 1.0) / wing_k, 0.0, 1.0) if wing_k > 0.0 else 1.0
				var inner := smoothstep(-0.05, 0.39, u)
				var outer := smoothstep(0.45, 1.0, u)
				var intensity := inner * (1.0 - pow(tip, 4.0))
				var tip_bias := smoothstep(0.86, 1.13, u)
				var upper_strength := (0.38 if style == "sweep" else 0.55) + 0.46 * outer
				var lower_strength := _bell(u - 0.64, 0.39) if style == "halo" \
					else smoothstep(0.36, 1.06, u) * (0.86 if style == "sunset" else 0.77)
				var opacity := upper_strength if band == 0 else lower_strength
				var hit := intensity * (opacity + (1.0 - opacity) * tip_bias)
				var crease := lift if band == 0 else drop
				var margin := top if band == 0 else bottom
				for j in ROWS + 1:
					var f := float(j) / ROWS
					var y_px := lerpf(margin, crease, f)
					# Fade at the lash line and at the crease edge, where the feather sits.
					var edge := smoothstep(0.0, 0.3, f) * smoothstep(1.0, 0.75, f)
					var colour := SHADOW_BASE if band == 0 else under
					var alpha := hit * edge
					if style == "sweep" and band == 0:
						var wedge := outer * smoothstep(0.98, 0.42, tip) * edge * 0.48
						colour = colour.lerp(smoked, wedge / maxf(alpha + wedge, 0.001))
						alpha += wedge * (1.0 - alpha)
					if (style == "halo" or style == "sunset") and band == 0:
						var a := top - y_px
						var flash := _bell(u - 0.46, 0.16) * _bell(a - 14.0, 2.3) * 0.82
						if style == "halo":
							flash += _bell(u - 0.43, 0.19) * _bell(a - 11.0, 8.0) * 0.37
						colour = colour.lerp(light, flash / maxf(alpha + flash, 0.001))
						alpha += flash * (1.0 - alpha)
					colours.append(Color(colour.r, colour.g, colour.b, clampf(alpha, 0.0, 1.0)))
					verts.append(_socket_point(eye, side, k, y_px))
			_add_grid(tris, base, COLS, ROWS)
	return _overlay_mesh(verts, colours, tris)


func _crease_top(k: float, look: Dictionary) -> float:
	var top := _upper_margin(k)
	var u := (50.0 + LID_HALF_WIDTH_PX * k) / 131.0
	var inner := smoothstep(-0.05, 0.39, u)
	if k <= 0.425:
		return top - look.lid * SHADOW_DEPTH * (0.4 + inner * 0.6)
	var tip_px: float = 530.0
	var s := clampf((k - 0.425) / ((47.0 + look.wing) / LID_HALF_WIDTH_PX), 0.0, 1.0)
	return (516.0 - look.lid * SHADOW_DEPTH) + (tip_px - 516.0 + look.lid * SHADOW_DEPTH) * pow(s, 1.55)


func _crease_bottom(k: float, look: Dictionary) -> float:
	var bottom := _lower_margin(k)
	var u := (50.0 + LID_HALF_WIDTH_PX * k) / 131.0
	if k < 0.55:
		return bottom + look.lower * SHADOW_DEPTH * smoothstep(0.12, 0.62, u)
	var s := clampf((k - 0.55) / ((37.0 + look.wing) / LID_HALF_WIDTH_PX), 0.0, 1.0)
	return 591.0 + look.lower * SHADOW_DEPTH + (530.0 - 591.0 - look.lower * SHADOW_DEPTH) * pow(s, 1.23)


## Adds a grid of (COLS+1) x (ROWS+1) vertices starting at base, as two triangles per cell.
func _add_grid(tris: PackedInt32Array, base: int, cols: int, rows: int) -> void:
	for i in cols:
		for j in rows:
			var a := base + i * (rows + 1) + j
			var b := a + rows + 1
			tris.append_array([a, a + 1, b, b, a + 1, b + 1])


## Builds a triangle list whose faces all point toward the camera. The mirrored
## eye and the lower band run the grid the other way, so each triangle is
## checked and flipped if it faces away. Otherwise the back faces are culled.
func _overlay_mesh(verts: PackedVector3Array, colours: PackedColorArray, tris: PackedInt32Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, tris.size(), 3):
		var ids := [tris[t], tris[t + 1], tris[t + 2]]
		var a := verts[ids[0]]
		var b := verts[ids[1]]
		var c := verts[ids[2]]
		if (b - a).cross(c - a).z < 0.0:
			ids = [ids[0], ids[2], ids[1]]
		for id in ids:
			surface.set_color(colours[id])
			surface.add_vertex(verts[id])
	surface.generate_normals()
	return surface.commit()


func _lower_lash_mesh(p: CharacterParams) -> ArrayMesh:
	var ink := Color("342127")
	var verts := PackedVector3Array()
	var colours := PackedColorArray()
	var tris := PackedInt32Array()
	for i in 2:
		var eye := _eyes.get_child(i) as Node3D
		var side := -1.0 if i == 0 else 1.0
		for stroke in LASH_STROKES[p.lower_lashes]:
			var root_k: float = (float(stroke[0]) - LID_CENTRE_X_PX) / LID_HALF_WIDTH_PX
			var root_y: float = _lower_margin(root_k)
			var tip_k: float = root_k + float(stroke[1]) * LASH_LENGTH / LID_HALF_WIDTH_PX
			var tip_y: float = root_y + float(stroke[2]) * LASH_LENGTH
			var width: float = stroke[3] * LASH_THICKNESS
			if p.lower_lashes == "dots":
				_add_dot(verts, colours, tris, eye, side, root_k, root_y + float(stroke[2]) * LASH_LENGTH, width, ink)
				continue
			# A tapered strip from the root to the tip, drawn in 4 segments.
			const SEGMENTS := 4
			for s in SEGMENTS:
				var t0 := float(s) / SEGMENTS
				var t1 := float(s + 1) / SEGMENTS
				var k0 := lerpf(root_k, tip_k, t0)
				var y0 := lerpf(root_y, tip_y, t0)
				var k1 := lerpf(root_k, tip_k, t1)
				var y1 := lerpf(root_y, tip_y, t1)
				var w0 := width * (1.0 - t0)
				var w1 := width * (1.0 - t1)
				var quad := [Vector2(k0, y0 - w0), Vector2(k0, y0 + w0), Vector2(k1, y1 + w1), Vector2(k1, y1 - w1)]
				var base := verts.size()
				for q: Vector2 in quad:
					colours.append(Color(ink.r, ink.g, ink.b, 0.93))
					verts.append(_socket_point(eye, side, q.x, q.y))
				tris.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return _overlay_mesh(verts, colours, tris)


## A small round dot of lash ink, centred on the lid margin.
func _add_dot(verts: PackedVector3Array, colours: PackedColorArray, tris: PackedInt32Array, eye: Node3D, side: float, k: float, y_px: float, radius: float, ink: Color) -> void:
	const RIM := 12
	var base := verts.size()
	verts.append(_socket_point(eye, side, k, y_px))
	colours.append(Color(ink.r, ink.g, ink.b, 0.93))
	for n in RIM:
		var a0 := TAU * n / RIM
		verts.append(_socket_point(eye, side, k + cos(a0) * radius / LID_HALF_WIDTH_PX, y_px + sin(a0) * radius))
		colours.append(Color(ink.r, ink.g, ink.b, 0.93))
	for n in RIM:
		tris.append_array([base, base + 1 + n, base + 1 + (n + 1) % RIM])


## One flat, translucent disc per centre, laid on the skin surface.
func _discs(centers: Array, radii: Vector2) -> ArrayMesh:
	const RIM := 24
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in centers:
		var centre := Vector3(c.x, c.y, _depth(c.x, c.y) + 0.004)
		for k in RIM:
			var a0 := TAU * k / RIM
			var a1 := TAU * (k + 1) / RIM
			var p0 := Vector2(c.x + radii.x * cos(a0), c.y + radii.y * sin(a0))
			var p1 := Vector2(c.x + radii.x * cos(a1), c.y + radii.y * sin(a1))
			surface.add_vertex(centre)
			surface.add_vertex(Vector3(p0.x, p0.y, _depth(p0.x, p0.y) + 0.004))
			surface.add_vertex(Vector3(p1.x, p1.y, _depth(p1.x, p1.y) + 0.004))
	surface.generate_normals()
	return surface.commit()


## Lay each strip across the cheek, including its vertical curvature.
func _band(center: float, half: float, edges: Callable, offset: float, fullness := 0.0) -> ArrayMesh:
	const STEPS := 32
	const ROWS := 5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		var u := 2.0 * i / STEPS - 1.0
		var x := center + half * u
		var limits: Vector2 = edges.call(u)
		for j in ROWS:
			var y := lerpf(limits.x, limits.y, float(j) / (ROWS - 1))
			var bulge := fullness * sin(PI * j / (ROWS - 1)) * (1.0 - u * u)
			surface.add_vertex(Vector3(x, y, _depth(x, y) + offset + bulge))
			if i < STEPS and j < ROWS - 1:
				var k := i * ROWS + j
				for index in [k, k + 1, k + ROWS, k + ROWS, k + 1, k + ROWS + 1]:
					surface.add_index(index)
	surface.generate_normals()
	return surface.commit()
