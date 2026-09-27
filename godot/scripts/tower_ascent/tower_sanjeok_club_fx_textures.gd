extends RefCounted

# Procedural pixel fragments for the Sanjeok club strike (charge gauge and
# impact light). Stage 1 actor prewarm bakes one texture per step; draw paths
# only read the cached textures and never bake. White RGB carries the shading
# so callers tint through modulate; the knot ornament keeps its painted gold.
const DISC_SIZE := 64
const BAND_SIZE := 128
# The shock wave is a soft band of light, never a stroked outline: a wide
# gaussian around this radius with no bright core line.
const BAND_RADIUS_RATIO := 0.72
const BAND_SIGMA := 0.085
const RAY_SIZE := Vector2i(128, 32)
const CAPSULE_SIZE := Vector2i(96, 48)
const KNOT_SIZE := 32

static var _disc: ImageTexture = null
static var _band: ImageTexture = null
static var _ray: ImageTexture = null
static var _capsule: ImageTexture = null
static var _knot: ImageTexture = null


static func prewarm() -> void:
	while not prewarm_step():
		pass


static func prewarm_step() -> bool:
	if _disc == null:
		_disc = _bake_disc()
		return false
	if _band == null:
		_band = _bake_band()
		return false
	if _ray == null:
		_ray = _bake_ray()
		return false
	if _capsule == null:
		_capsule = _bake_capsule()
		return false
	if _knot == null:
		_knot = _bake_knot()
		return false
	return true


static func is_ready() -> bool:
	return _disc != null and _band != null and _ray != null and _capsule != null and _knot != null


# Peek only. A missing texture means the stage-entry prewarm has not run; the
# host then skips that layer instead of baking on the draw path.
static func disc() -> Texture2D:
	return _disc


static func band() -> Texture2D:
	return _band


static func ray() -> Texture2D:
	return _ray


static func capsule() -> Texture2D:
	return _capsule


static func knot() -> Texture2D:
	return _knot


# Soft round light: a gaussian core that reaches exactly zero at the rim.
static func _bake_disc() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(DISC_SIZE * DISC_SIZE * 4)
	var half := (float(DISC_SIZE) - 1.0) * 0.5
	var offset := 0
	for y in range(DISC_SIZE):
		var dy := (float(y) - half) / half
		for x in range(DISC_SIZE):
			var dx := (float(x) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var alpha := exp(-4.2 * r * r) * (1.0 - _smoothstep(0.78, 1.0, r))
			_write(data, offset, 1.0, alpha)
			offset += 4
	return _texture(DISC_SIZE, DISC_SIZE, data)


static func _bake_band() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(BAND_SIZE * BAND_SIZE * 4)
	var half := (float(BAND_SIZE) - 1.0) * 0.5
	var offset := 0
	for y in range(BAND_SIZE):
		var dy := (float(y) - half) / half
		for x in range(BAND_SIZE):
			var dx := (float(x) - half) / half
			var r := sqrt(dx * dx + dy * dy)
			var t := (r - BAND_RADIUS_RATIO) / BAND_SIGMA
			var alpha := exp(-t * t) * (1.0 - _smoothstep(0.92, 1.0, r))
			_write(data, offset, 1.0, alpha)
			offset += 4
	return _texture(BAND_SIZE, BAND_SIZE, data)


# Tapered light streak along +x: full width at the base (u=0), a point at the
# tip (u=1). The base fades in over a few texels so a quad never shows a cut.
static func _bake_ray() -> ImageTexture:
	var w := RAY_SIZE.x
	var h := RAY_SIZE.y
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var half := (float(h) - 1.0) * 0.5
	var offset := 0
	for y in range(h):
		var v := absf(float(y) - half) / half
		for x in range(w):
			var u := float(x) / float(w - 1)
			var width := maxf(0.02, pow(1.0 - u, 0.85))
			var across := exp(-3.4 * (v / width) * (v / width)) if v < width else 0.0
			var along := _smoothstep(0.0, 0.07, u) * pow(1.0 - u, 0.55)
			# A hot centre line keeps the streak readable against warm backgrounds.
			var core := exp(-40.0 * v * v) * (1.0 - u) * 0.35
			_write(data, offset, 1.0, clampf(across * along + core * along, 0.0, 1.0))
			offset += 4
	return _texture(w, h, data)


# Anti-aliased stadium for three-slice drawing. The middle columns are
# horizontally uniform; RGB bakes a lit top edge and a darker belly.
static func _bake_capsule() -> ImageTexture:
	var w := CAPSULE_SIZE.x
	var h := CAPSULE_SIZE.y
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var radius := float(h) * 0.5
	var edge := radius - 1.0
	var left := radius
	var right := float(w) - radius
	var offset := 0
	for y in range(h):
		var py := float(y) + 0.5
		var fy := py / float(h)
		var shade := lerpf(1.0, 0.68, fy)
		shade += 0.22 * exp(-pow((fy - 0.2) / 0.09, 2.0))
		for x in range(w):
			var px := float(x) + 0.5
			var cx := clampf(px, left, right)
			var d := Vector2(px - cx, py - radius).length() - edge
			_write(data, offset, clampf(shade, 0.0, 1.0), clampf(0.5 - d, 0.0, 1.0))
			offset += 4
	return _texture(w, h, data)


# Gilded knot ornament for the gauge ends: a diamond with a lit upper-left
# face, a darker rim and a small crimson bead.
static func _bake_knot() -> ImageTexture:
	var data := PackedByteArray()
	data.resize(KNOT_SIZE * KNOT_SIZE * 4)
	var half := float(KNOT_SIZE) * 0.5
	var outer := half - 1.5
	var inner := outer - 3.2
	var offset := 0
	for y in range(KNOT_SIZE):
		var dy := float(y) + 0.5 - half
		for x in range(KNOT_SIZE):
			var dx := float(x) + 0.5 - half
			var diamond := absf(dx) + absf(dy)
			var alpha := clampf(outer + 0.7 - diamond, 0.0, 1.0)
			var light := clampf(0.5 - (dx + dy) / (2.0 * outer), 0.0, 1.0)
			var face := Color(0.70, 0.50, 0.22).lerp(Color(1.0, 0.86, 0.52), light)
			var rim := Color(0.42, 0.28, 0.12)
			var color := rim.lerp(face, clampf(inner + 0.7 - diamond, 0.0, 1.0))
			var bead := sqrt(dx * dx + dy * dy)
			if bead < 3.6:
				var bead_mix := clampf(3.6 - bead, 0.0, 1.0)
				var bead_color := Color(0.58, 0.12, 0.10).lerp(Color(1.0, 0.72, 0.62), clampf(0.5 - (dx + dy) / 5.0, 0.0, 1.0) * 0.55)
				color = color.lerp(bead_color, bead_mix)
			data[offset] = _byte(color.r)
			data[offset + 1] = _byte(color.g)
			data[offset + 2] = _byte(color.b)
			data[offset + 3] = _byte(alpha)
			offset += 4
	return _texture(KNOT_SIZE, KNOT_SIZE, data)


static func _write(data: PackedByteArray, offset: int, value: float, alpha: float) -> void:
	var channel := _byte(value)
	data[offset] = channel
	data[offset + 1] = channel
	data[offset + 2] = channel
	data[offset + 3] = _byte(alpha)


static func _byte(value: float) -> int:
	return int(clampf(round(value * 255.0), 0.0, 255.0))


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _texture(w: int, h: int, data: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))
