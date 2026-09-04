extends RefCounted

# 파법호신결(spellbreaker_guard) 결계 마법진 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 부팅/스테이지 진입 프리웜에서 한 번만 굽는(Image.set_pixel)
# 정적 조각들이다. 움직임은 전부 셰이더(perk_fusion_spellbreaker_ward) +
# GPUParticles2D + Tween + 회전 쿼드가 만든다.
#
# 규약
# - 모든 조각은 투명 여백 + 방사/페더 마스크를 갖는다(회전 쿼드에서 사각 테두리 금지).
# - ADD 조각(진법 원반·부호판·후광·파열 조각·파열 광선)은 가운데가 찬 밝은 RGB로
#   굽는다(GRT-047: 어두운 아트 위 ADD 는 더할 빛이 없다).
# - MIX 조각(부적)은 한지 실체색을 직접 굽는다.
# - 닫힌 둘레를 "선"으로 긋지 않는다. 띠·쐐기·획은 전부 채움이고 가장자리는 페더다.
# - 조각은 30~210px 로 축소/확대되어 그려지므로 밉맵을 생성한다.
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 한 스텝이 통짜로 6만 픽셀을 굽지 않는다. 큰 조각은 행 밴드로
#   쪼개 스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 처리한다.

const PIECE_ROLES: Array[String] = [
	"sigil_disc",
	"rune_plate",
	"talisman",
	"halo",
	"shard",
	"beam",
]

const MAX_PIXELS_PER_STEP := 6144

const SIGIL_DISC_SIZE := 160
const RUNE_PLATE_SIZE := 64
const TALISMAN_WIDTH := 48
const TALISMAN_HEIGHT := 96
const HALO_SIZE := 128
const SHARD_SIZE := 32
const BEAM_SIZE := 64

# 법력 팔레트: 청록 -> 청백 -> 백금. 부적만 한지 노랑 + 주사 붉은색.
const WARD_EDGE := Color(0.16, 0.72, 0.88, 1.0)
const WARD_HOT := Color(0.52, 0.94, 1.0, 1.0)
const WARD_CORE := Color(0.92, 0.99, 1.0, 1.0)
const WARD_VIOLET := Color(0.58, 0.46, 1.0, 1.0)
const HANJI_PAPER := Color(0.97, 0.90, 0.64, 1.0)
const HANJI_SHADE := Color(0.86, 0.74, 0.44, 1.0)
const CINNABAR := Color(0.88, 0.18, 0.16, 1.0)
const CINNABAR_DEEP := Color(0.62, 0.09, 0.10, 1.0)

# 팔괘 8자리 × 3효. true = 양효(이어진 획), false = 음효(끊긴 획).
const TRIGRAM_LINES: Array = [
	[true, true, true],
	[true, true, false],
	[true, false, true],
	[true, false, false],
	[false, true, true],
	[false, true, false],
	[false, false, true],
	[false, false, false],
]

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _pending_role := ""
static var _pending_image: Image = null
static var _pending_row := 0


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 한 스텝은 최대 MAX_PIXELS_PER_STEP 픽셀만 굽는다. 아직 남았으면 false.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	if _pending_image == null:
		_pending_role = _next_pending_role()
		if _pending_role == "":
			_prewarmed = true
			return true
		_pending_image = _create_image(_pending_role)
		_pending_row = 0
	var width := _pending_image.get_width()
	var height := _pending_image.get_height()
	var rows_per_step := maxi(1, MAX_PIXELS_PER_STEP / maxi(1, width))
	var end_row := mini(height, _pending_row + rows_per_step)
	_fill_rows(_pending_role, _pending_image, _pending_row, end_row)
	_pending_row = end_row
	if _pending_row >= height:
		_pending_image.generate_mipmaps()
		_textures[_pending_role] = ImageTexture.create_from_image(_pending_image)
		_pending_role = ""
		_pending_image = null
		_pending_row = 0
	return false


static func is_prewarmed() -> bool:
	return _prewarmed


static func reset_for_test() -> void:
	_textures.clear()
	_prewarmed = false
	_pending_role = ""
	_pending_image = null
	_pending_row = 0


# 캐시 조회 전용(GRT-003). 프리웜 전에는 null.
static func get_texture(role: String) -> Texture2D:
	var cached: Variant = _textures.get(role, null)
	if cached is Texture2D:
		return cached
	return null


static func get_piece_count() -> int:
	var count := 0
	for role: String in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			count += 1
	return count


static func total_baked_pixels() -> int:
	return (
		SIGIL_DISC_SIZE * SIGIL_DISC_SIZE
		+ RUNE_PLATE_SIZE * RUNE_PLATE_SIZE
		+ TALISMAN_WIDTH * TALISMAN_HEIGHT
		+ HALO_SIZE * HALO_SIZE
		+ SHARD_SIZE * SHARD_SIZE
		+ BEAM_SIZE * BEAM_SIZE
	)


# 조각별 행 밴드 스텝 수의 합(씰이 사다리 길이를 검증한다).
static func expected_prewarm_steps() -> int:
	var steps := 0
	for role: String in PIECE_ROLES:
		var piece_size := _piece_size(role)
		var rows_per_step := maxi(1, MAX_PIXELS_PER_STEP / maxi(1, piece_size.x))
		steps += int(ceilf(float(piece_size.y) / float(rows_per_step)))
	return steps


static func _next_pending_role() -> String:
	for role: String in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			continue
		return role
	return ""


static func _piece_size(role: String) -> Vector2i:
	match role:
		"sigil_disc":
			return Vector2i(SIGIL_DISC_SIZE, SIGIL_DISC_SIZE)
		"rune_plate":
			return Vector2i(RUNE_PLATE_SIZE, RUNE_PLATE_SIZE)
		"talisman":
			return Vector2i(TALISMAN_WIDTH, TALISMAN_HEIGHT)
		"halo":
			return Vector2i(HALO_SIZE, HALO_SIZE)
		"shard":
			return Vector2i(SHARD_SIZE, SHARD_SIZE)
		"beam":
			return Vector2i(BEAM_SIZE, BEAM_SIZE)
	return Vector2i.ZERO


static func _create_image(role: String) -> Image:
	var piece_size := _piece_size(role)
	var image := Image.create(piece_size.x, piece_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image


static func _fill_rows(role: String, image: Image, y_start: int, y_end: int) -> void:
	match role:
		"sigil_disc":
			_fill_sigil_disc_rows(image, y_start, y_end)
		"rune_plate":
			_fill_rune_plate_rows(image, y_start, y_end)
		"talisman":
			_fill_talisman_rows(image, y_start, y_end)
		"halo":
			_fill_halo_rows(image, y_start, y_end)
		"shard":
			_fill_shard_rows(image, y_start, y_end)
		"beam":
			_fill_beam_rows(image, y_start, y_end)


# ---------------------------------------------------------------------------
# 공용 헬퍼
# ---------------------------------------------------------------------------

static func _hash22(p: Vector2) -> Vector2:
	var q := Vector2(
		p.dot(Vector2(127.1, 311.7)),
		p.dot(Vector2(269.5, 183.3))
	)
	var s := Vector2(sin(q.x) * 43758.5453, sin(q.y) * 43758.5453)
	return Vector2(-1.0 + 2.0 * (s.x - floorf(s.x)), -1.0 + 2.0 * (s.y - floorf(s.y)))


static func _vnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a := _hash22(i).dot(f)
	var b := _hash22(i + Vector2(1.0, 0.0)).dot(f - Vector2(1.0, 0.0))
	var c := _hash22(i + Vector2(0.0, 1.0)).dot(f - Vector2(0.0, 1.0))
	var d := _hash22(i + Vector2(1.0, 1.0)).dot(f - Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


# 한지 결: 아주 옅은 섬유 줄무늬. 부적/진법 바탕에 종이 실체감을 준다.
static func _hanji_grain(p: Vector2) -> float:
	return 0.5 + 0.5 * sin(p.x * 11.0 + 2.0 * sin(p.y * 6.0)) * sin(p.y * 13.0 + p.x * 2.0)


# 채움 띠: 반지름 밴드 안쪽은 1, 가장자리는 페더로 0. 선이 아니라 두께 있는 띠다.
static func _band(distance: float, inner: float, outer: float, feather: float) -> float:
	var rise := smoothstep(inner - feather, inner + feather, distance)
	var fall := 1.0 - smoothstep(outer - feather, outer + feather, distance)
	return clampf(minf(rise, fall), 0.0, 1.0)


# 선분까지 거리(획을 채움으로 굽기 위한 커널).
static func _segment_distance(point: Vector2, from_point: Vector2, to_point: Vector2) -> float:
	var span := to_point - from_point
	var length_squared := span.length_squared()
	if length_squared < 0.000001:
		return point.distance_to(from_point)
	var t := clampf((point - from_point).dot(span) / length_squared, 0.0, 1.0)
	return point.distance_to(from_point + span * t)


static func _stroke(point: Vector2, from_point: Vector2, to_point: Vector2, half_width: float, feather: float) -> float:
	var distance := _segment_distance(point, from_point, to_point)
	return 1.0 - smoothstep(half_width - feather, half_width + feather, distance)


static func _blend_light(base: Color, add_color: Color, weight: float) -> Color:
	if weight <= 0.0:
		return base
	var w := clampf(weight, 0.0, 1.0)
	return Color(
		minf(1.0, base.r + add_color.r * w),
		minf(1.0, base.g + add_color.g * w),
		minf(1.0, base.b + add_color.b * w),
		clampf(maxf(base.a, w), 0.0, 1.0)
	)


# ---------------------------------------------------------------------------
# 진법 원반(마법진 본체, ADD)
# 3중 채움 띠 + 팔괘 8자리 효(爻) 블록 + 12 방사 쐐기 + 안쪽 육망 채움 + 한지 결.
# ---------------------------------------------------------------------------

static func _fill_sigil_disc_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(SIGIL_DISC_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(SIGIL_DISC_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var radius := p.length()
			if radius > 1.0:
				continue
			var angle := atan2(p.y, p.x)
			var grain := 0.86 + 0.14 * _hanji_grain(p * 7.0)
			var pixel := Color(0.0, 0.0, 0.0, 0.0)

			# 바깥 띠 두 겹(굵은 띠 + 그 안쪽 가는 띠) — 둘 다 채움이다.
			var outer_band := _band(radius, 0.845, 0.965, 0.018)
			var outer_inner_band := _band(radius, 0.775, 0.805, 0.012)
			pixel = _blend_light(pixel, WARD_EDGE, outer_band * 0.62 * grain)
			pixel = _blend_light(pixel, WARD_HOT, outer_inner_band * 0.50 * grain)

			# 팔괘: 바깥 띠 위에 8자리 × 3효 블록을 채워 넣는다.
			var sector := int(floorf((angle + PI) / TAU * 8.0)) % 8
			var sector_center := -PI + (float(sector) + 0.5) * TAU / 8.0
			var sector_offset := absf(angle - sector_center)
			var lines: Array = TRIGRAM_LINES[sector]
			for line_index in range(3):
				# 152px 로 축소되어 그려지므로 효(爻) 획이 얇으면 점으로 뭉갠다.
				var line_radius := 0.858 + float(line_index) * 0.040
				var line_band := _band(radius, line_radius, line_radius + 0.032, 0.008)
				if line_band <= 0.0:
					continue
				var mark := 1.0 - smoothstep(0.150, 0.185, sector_offset)
				if not bool(lines[line_index]):
					mark *= smoothstep(0.034, 0.058, sector_offset)
				pixel = _blend_light(pixel, WARD_CORE, line_band * mark * 0.95 * grain)

			# 중간 띠 + 12 방사 쐐기(살). 쐐기도 채움 사다리꼴이다.
			var mid_band := _band(radius, 0.585, 0.672, 0.016)
			pixel = _blend_light(pixel, WARD_HOT, mid_band * 0.46 * grain)
			var spoke := pow(maxf(0.0, cos(angle * 12.0)), 26.0)
			var spoke_band := _band(radius, 0.672, 0.845, 0.030)
			pixel = _blend_light(pixel, WARD_VIOLET, spoke * spoke_band * 0.70)

			# 안쪽 띠 + 육망 채움(꽉 찬 별, 둘레선 없음).
			var inner_band := _band(radius, 0.300, 0.352, 0.014)
			pixel = _blend_light(pixel, WARD_EDGE, inner_band * 0.52 * grain)
			var star_reach := 0.298 * (0.62 + 0.38 * pow(absf(cos(angle * 3.0)), 0.65))
			var star_fill := 1.0 - smoothstep(star_reach - 0.030, star_reach + 0.012, radius)
			pixel = _blend_light(pixel, WARD_HOT, star_fill * 0.42)
			var star_core := 1.0 - smoothstep(0.052, 0.150, radius)
			pixel = _blend_light(pixel, WARD_CORE, star_core * 0.90)

			if pixel.a <= 0.001:
				continue
			# 가장자리 페이드(회전 쿼드에서 사각 테두리 금지).
			pixel.a = clampf(pixel.a * (1.0 - smoothstep(0.955, 1.0, radius)), 0.0, 1.0)
			image.set_pixel(x, y, pixel)


# ---------------------------------------------------------------------------
# 부호판(결계 부호, ADD): 채움 획 전서 마크 + 마름모 후광.
# ---------------------------------------------------------------------------

static func _fill_rune_plate_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(RUNE_PLATE_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(RUNE_PLATE_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var diamond := absf(p.x) * 1.18 + absf(p.y) * 0.86
			if diamond > 1.05:
				continue
			var pixel := Color(0.0, 0.0, 0.0, 0.0)
			var plate := 1.0 - smoothstep(0.52, 1.02, diamond)
			pixel = _blend_light(pixel, WARD_EDGE, plate * 0.34)
			# 전서체 부호: 대칭이면 눈꽃/별표로 읽힌다(1차 캡처 반려 사유).
			# 척추 + 길이가 다른 가로획 3개 + 오른쪽 갈고리 + 발획으로 비대칭을 준다.
			var glyph := 0.0
			glyph = maxf(glyph, _stroke(p, Vector2(0.04, -0.60), Vector2(-0.05, 0.56), 0.098, 0.052))
			glyph = maxf(glyph, _stroke(p, Vector2(-0.40, -0.42), Vector2(0.32, -0.47), 0.086, 0.048))
			glyph = maxf(glyph, _stroke(p, Vector2(-0.30, -0.08), Vector2(0.34, -0.13), 0.076, 0.046))
			glyph = maxf(glyph, _stroke(p, Vector2(-0.22, 0.22), Vector2(0.26, 0.17), 0.070, 0.046))
			glyph = maxf(glyph, _stroke(p, Vector2(0.26, 0.17), Vector2(0.44, 0.48), 0.062, 0.044))
			glyph = maxf(glyph, _stroke(p, Vector2(-0.30, 0.52), Vector2(0.20, 0.47), 0.066, 0.046))
			pixel = _blend_light(pixel, WARD_HOT, glyph * 0.78)
			pixel = _blend_light(pixel, WARD_CORE, glyph * glyph * 0.62)
			if pixel.a <= 0.001:
				continue
			pixel.a = clampf(pixel.a * (1.0 - smoothstep(0.86, 1.05, diamond)), 0.0, 1.0)
			image.set_pixel(x, y, pixel)


# ---------------------------------------------------------------------------
# 부적(MIX): 한지 노랑 바탕 + 주사 붉은 부문 + 찢긴 아래 가장자리.
# ---------------------------------------------------------------------------

static func _fill_talisman_rows(image: Image, y_start: int, y_end: int) -> void:
	var width := float(TALISMAN_WIDTH)
	var height := float(TALISMAN_HEIGHT)
	for y in range(y_start, y_end):
		for x in range(TALISMAN_WIDTH):
			var uv := Vector2((float(x) + 0.5) / width, (float(y) + 0.5) / height)
			var p := Vector2((uv.x - 0.5) * 2.0, (uv.y - 0.5) * 2.0)
			var torn := 0.90 + 0.10 * _vnoise(Vector2(uv.x * 9.0, 0.0))
			var body := (
				(1.0 - smoothstep(0.70, 0.94, absf(p.x)))
				* (1.0 - smoothstep(torn - 0.10, torn + 0.02, absf(p.y)))
			)
			if body <= 0.004:
				continue
			var fiber := 0.88 + 0.12 * _hanji_grain(Vector2(uv.x * 12.0, uv.y * 26.0))
			var paper := HANJI_SHADE.lerp(HANJI_PAPER, clampf(fiber, 0.0, 1.0))
			var ink := 0.0
			ink = maxf(ink, _stroke(p, Vector2(0.0, -0.66), Vector2(0.0, 0.52), 0.115, 0.070))
			ink = maxf(ink, _stroke(p, Vector2(-0.30, -0.48), Vector2(0.30, -0.48), 0.095, 0.065))
			ink = maxf(ink, _stroke(p, Vector2(-0.26, -0.02), Vector2(0.26, -0.14), 0.085, 0.065))
			ink = maxf(ink, _stroke(p, Vector2(0.26, -0.14), Vector2(-0.22, 0.24), 0.080, 0.065))
			ink = maxf(ink, _stroke(p, Vector2(-0.24, 0.52), Vector2(0.24, 0.52), 0.080, 0.060))
			var seal := 1.0 - smoothstep(0.10, 0.20, (p - Vector2(0.0, -0.80)).length())
			var color := paper.lerp(CINNABAR, clampf(ink * 0.92, 0.0, 1.0))
			color = color.lerp(CINNABAR_DEEP, clampf(seal * 0.85, 0.0, 1.0))
			color.a = clampf(body, 0.0, 1.0)
			image.set_pixel(x, y, color)


# ---------------------------------------------------------------------------
# 후광(ADD): 부드러운 방사 글로우. 광대 겹의 기본 조각.
# ---------------------------------------------------------------------------

static func _fill_halo_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(HALO_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(HALO_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var radius := p.length()
			if radius > 1.0:
				continue
			var falloff := pow(clampf(1.0 - radius, 0.0, 1.0), 2.35)
			var core := pow(clampf(1.0 - radius * 2.6, 0.0, 1.0), 1.6)
			var color := WARD_EDGE.lerp(WARD_HOT, clampf(falloff * 1.35, 0.0, 1.0))
			color = color.lerp(WARD_CORE, clampf(core, 0.0, 1.0))
			color.a = clampf(falloff * 0.92 + core * 0.35, 0.0, 1.0)
			if color.a <= 0.002:
				continue
			image.set_pixel(x, y, color)


# ---------------------------------------------------------------------------
# 파열 조각(ADD): 길쭉한 마름모 + 밝은 코어. 패링 버스트 파티클용.
# ---------------------------------------------------------------------------

static func _fill_shard_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(SHARD_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(SHARD_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var shape := absf(p.x) * 2.10 + absf(p.y) * 0.86
			if shape > 1.02:
				continue
			var fill := 1.0 - smoothstep(0.40, 1.02, shape)
			var core := 1.0 - smoothstep(0.02, 0.42, shape)
			var color := WARD_HOT.lerp(WARD_CORE, clampf(core, 0.0, 1.0))
			color.a = clampf(fill * 0.86 + core * 0.34, 0.0, 1.0)
			if color.a <= 0.002:
				continue
			image.set_pixel(x, y, color)


# ---------------------------------------------------------------------------
# 파열 광선(ADD): 가로로 늘여 쓰는 캡 있는 빛기둥 조각. draw_line 대체물이다
# (GRT-055: draw_line 에는 라인 캡이 없다).
# ---------------------------------------------------------------------------

static func _fill_beam_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(BEAM_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(BEAM_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var across := absf(p.y)
			var along := absf(p.x)
			var cap := 1.0 - smoothstep(0.70, 1.0, along)
			var profile := pow(clampf(1.0 - across, 0.0, 1.0), 2.6)
			var core := pow(clampf(1.0 - across * 3.4, 0.0, 1.0), 1.4)
			var alpha := clampf((profile * 0.80 + core * 0.42) * cap, 0.0, 1.0)
			if alpha <= 0.002:
				continue
			var color := WARD_EDGE.lerp(WARD_HOT, clampf(profile * 1.2, 0.0, 1.0))
			color = color.lerp(WARD_CORE, clampf(core, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)
