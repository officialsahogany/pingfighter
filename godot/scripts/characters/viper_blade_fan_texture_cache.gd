extends RefCounted

# 세린 월영참(blade_rush)/혈영참(dark_blade) 부채꼴 검기 절차 텍스처 조각 캐시 (BF-FX-1).
#
# 부트/스테이지 진입 프리웜에서 한 번만 굽는 정적 조각이다. 검기 본체는 극좌표(u=호 방향,
# v=반지름)로 굽고, 드로우 경로가 원래 부채꼴 호(viper_skill_blade_effect_renderer)의 삼각형
# 팬 위에 UV 로 펼친다. 부채꼴 실루엣과 꼬리 휨(tail_shift)은 그대로고 안쪽 질감만 바뀐다.
#
# 조각
# - fan_air / fan_dark: 본체. 중심 먹빛 → 보랏빛(또는 진홍) 붓결 워시 → 바깥 테의 달빛
#   초승달 광대(v≈RIM_V) → 그 밖의 옅은 안개 후광. 선이 아니라 넓은 알파 면으로 테를 읽힌다.
# - streak_air / streak_dark: 호 방향으로 흐르는 붓결 오버레이. u 방향으로 주기적이라 두 주기를
#   이어 굽고(폭 2×), 드로우가 [0, 0.5) 범위의 u 오프셋으로 스크롤한다(래핑 없음).
# - wake: 무채색 잔광 띠(길이 u, 두께 v). 팔레트 틴트는 정점 색으로 준다.
# - ember: 무채색 소프트 불티. 정점/틴트 색으로 팔레트를 준다.
#
# 규약
# - 모든 조각은 투명 여백 + 페더를 갖는다. MIX 즉시 드로우 전용(ADD 아님: GRT-065 무관).
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 조각은 행 밴드로 쪼개 스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 굽는다.

const PIECE_ROLES: Array[String] = [
	"fan_air",
	"fan_dark",
	"streak_air",
	"streak_dark",
	"wake",
	"ember",
]

const MAX_PIXELS_PER_STEP := 12288

const FAN_WIDTH := 192
const FAN_HEIGHT := 64
const STREAK_PERIOD := 192
const STREAK_WIDTH := STREAK_PERIOD * 2
const STREAK_HEIGHT := 48
const WAKE_WIDTH := 64
const WAKE_HEIGHT := 16
const EMBER_SIZE := 12

# 드로우 배율: 히트박스 호 반지름 × FAN_DRAW_SCALE 까지 텍스처를 펼친다. 히트박스 테가
# v = RIM_V 에 오도록 초승달 광대를 그 자리에 굽는다.
const FAN_DRAW_SCALE := 1.30
const RIM_V := 1.0 / FAN_DRAW_SCALE

# 월영참 팔레트: 먹빛 남보라 → 보라 → 연보라 → 달빛.
const AIR_INK := Color(0.26, 0.12, 0.50, 1.0)
const AIR_BODY := Color(0.52, 0.30, 0.86, 1.0)
const AIR_LIGHT := Color(0.70, 0.52, 0.96, 1.0)
const AIR_MOON := Color(0.95, 0.90, 1.0, 1.0)
const AIR_HAZE := Color(0.56, 0.36, 0.92, 1.0)
const AIR_STREAK := Color(0.84, 0.70, 1.0, 1.0)

# 혈영참 팔레트: 먹빛 → 진홍 → 붉은 빛 → 달군 쇳빛.
const DARK_INK := Color(0.30, 0.02, 0.08, 1.0)
const DARK_BODY := Color(0.66, 0.08, 0.12, 1.0)
const DARK_LIGHT := Color(0.88, 0.16, 0.14, 1.0)
const DARK_MOON := Color(1.0, 0.80, 0.60, 1.0)
const DARK_HAZE := Color(0.76, 0.10, 0.10, 1.0)
const DARK_STREAK := Color(1.0, 0.48, 0.36, 1.0)

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _pending_role := ""
static var _pending_image: Image = null
static var _pending_row := 0
# 테스트 관측용: ImageTexture 생성 횟수(드로우 경로 신규 생성 0 씰).
static var _texture_create_count := 0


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
		_texture_create_count += 1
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


static func get_texture_create_count() -> int:
	return _texture_create_count


# 캐시 조회 전용(GRT-003). 프리웜 전에는 null.
static func get_texture(role: String) -> Texture2D:
	var cached: Variant = _textures.get(role, null)
	if cached is Texture2D:
		return cached
	return null


static func has_all_pieces() -> bool:
	for role: String in PIECE_ROLES:
		if not (_textures.get(role, null) is Texture2D):
			return false
	return true


static func get_piece_count() -> int:
	var count := 0
	for role: String in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			count += 1
	return count


static func total_baked_pixels() -> int:
	var total := 0
	for role: String in PIECE_ROLES:
		var piece_size := _piece_size(role)
		total += piece_size.x * piece_size.y
	return total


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
		"fan_air", "fan_dark":
			return Vector2i(FAN_WIDTH, FAN_HEIGHT)
		"streak_air", "streak_dark":
			return Vector2i(STREAK_WIDTH, STREAK_HEIGHT)
		"wake":
			return Vector2i(WAKE_WIDTH, WAKE_HEIGHT)
		"ember":
			return Vector2i(EMBER_SIZE, EMBER_SIZE)
	return Vector2i.ZERO


static func _create_image(role: String) -> Image:
	var piece_size := _piece_size(role)
	var image := Image.create(piece_size.x, piece_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image


static func _fill_rows(role: String, image: Image, y_start: int, y_end: int) -> void:
	match role:
		"fan_air":
			_fill_fan_rows(image, y_start, y_end, AIR_INK, AIR_BODY, AIR_LIGHT, AIR_MOON, AIR_HAZE)
		"fan_dark":
			_fill_fan_rows(image, y_start, y_end, DARK_INK, DARK_BODY, DARK_LIGHT, DARK_MOON, DARK_HAZE)
		"streak_air":
			_fill_streak_rows(image, y_start, y_end, AIR_STREAK, AIR_MOON)
		"streak_dark":
			_fill_streak_rows(image, y_start, y_end, DARK_STREAK, DARK_MOON)
		"wake":
			_fill_wake_rows(image, y_start, y_end)
		"ember":
			_fill_ember_rows(image, y_start, y_end)


# 결정적 해시 잡음(0..1). 종이결/먹 번짐용 값 잡음의 격자 원천.
static func _hash01(ix: int, iy: int, seed: int) -> float:
	var n := ix * 374761393 + iy * 668265263 + seed * 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65535.0


# 2겹 값 잡음(0..1), 셀 크기 cell 픽셀. 프리웜 전용(느려도 됨).
static func _grain(x: float, y: float, cell: float, seed: int) -> float:
	var total := 0.0
	var amplitude := 0.66
	var scale := cell
	for octave in range(2):
		var fx := x / scale
		var fy := y / scale
		var ix := int(floorf(fx))
		var iy := int(floorf(fy))
		var tx := smoothstep(0.0, 1.0, fx - float(ix))
		var ty := smoothstep(0.0, 1.0, fy - float(iy))
		var a := _hash01(ix, iy, seed + octave)
		var b := _hash01(ix + 1, iy, seed + octave)
		var c := _hash01(ix, iy + 1, seed + octave)
		var d := _hash01(ix + 1, iy + 1, seed + octave)
		total += lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty) * amplitude
		amplitude *= 0.5
		scale *= 0.5
	return clampf(total, 0.0, 1.0)


# 붓결: 호 방향(u, 주기 1)으로 굵고 가는 줄기가 섞인 결. v 에 따라 살짝 비틀린다.
static func _brush(u: float, v: float, twist: float) -> float:
	var phase := u * TAU
	var s := 0.0
	# 낮은 배음 + 위상 흔들림: 고르게 박힌 살이 아니라 굵고 가는 붓 자국이 불규칙하게 섞인다.
	s += 0.45 * sin(phase * 3.0 + 0.9 + v * twist * 1.7)
	s += 0.30 * sin(phase * 5.0 + 2.3 - v * twist * 2.9 + 0.8 * sin(phase * 1.0 + 0.4))
	s += 0.25 * sin(phase * 11.0 + 4.1 + v * twist * 4.3 + 1.3 * sin(phase * 2.0 + 1.1))
	return clampf(0.5 + 0.5 * s, 0.0, 1.0)


# 본체(극좌표 u=호, v=반지름). 중심 먹빛 → 붓결 워시 → 초승달 광대(RIM_V) → 안개 후광.
static func _fill_fan_rows(image: Image, y_start: int, y_end: int, ink: Color, body: Color, light: Color, moon: Color, haze: Color) -> void:
	for y in range(y_start, y_end):
		var v := (float(y) + 0.5) / float(FAN_HEIGHT)
		var core := pow(clampf(1.0 - v / 0.30, 0.0, 1.0), 2.0) * 0.70
		var wash := smoothstep(0.03, 0.30, v) * (1.0 - smoothstep(RIM_V - 0.10, RIM_V + 0.02, v))
		var crescent_center := RIM_V - 0.015
		var shoulder := exp(-pow((v - (RIM_V - 0.03)) / 0.12, 2.0)) * 0.42
		# 바깥 후광은 얇게: 날 바깥 윤곽이 또렷이 서도록 짧게 끊는다(끝선 날카롭게, 2026-09-20 rev2).
		var halo := smoothstep(RIM_V - 0.04, RIM_V + 0.02, v) * pow(1.0 - smoothstep(RIM_V + 0.01, RIM_V + 0.10, v), 2.2) * 0.12
		# 날(刃): 초승달 안쪽의 얇고 뜨거운 심선. 타격감의 핵심이라 부드러운 띠와 별개로 날카롭게 굽는다.
		var keen := exp(-pow((v - crescent_center) / 0.014, 2.0))
		# 날 바깥쪽 절단: 심선 밖으로는 급하게 떨어져 바깥 윤곽이 칼같이 선다(안쪽은 shoulder 로 부드럽게).
		var outer_cut := 1.0 - smoothstep(crescent_center + 0.008, crescent_center + 0.035, v)
		# 먹띠: 날 바로 안쪽의 진한 먹 그림자. 밝은 날이 튀어나오게 대비를 준다.
		var ink_band := exp(-pow((v - (RIM_V - 0.085)) / 0.045, 2.0)) * 0.70
		for x in range(FAN_WIDTH):
			var u := (float(x) + 0.5) / float(FAN_WIDTH)
			# 양옆 직선 끝선: 페더를 2~3텍셀로 좁혀 날카로운 쐐기로 읽히게 하고, 얇은 밝은 옆날선을 얹는다.
			var side := smoothstep(0.0, 0.016, u) * (1.0 - smoothstep(0.984, 1.0, u))
			var side_line := (exp(-pow((u - 0.018) / 0.010, 2.0)) + exp(-pow((u - 0.982) / 0.010, 2.0))) * smoothstep(0.08, 0.30, v) * (1.0 - smoothstep(RIM_V - 0.03, RIM_V + 0.01, v))
			var brush := _brush(u, v, 1.0)
			var strand := pow(smoothstep(0.25, 1.0, brush), 1.5)
			# 척추선: 가운데 밝은 한 줄기(이전 검기의 spine 계승).
			var spine := exp(-pow((u - 0.5) / 0.014, 2.0)) * smoothstep(0.04, 0.22, v) * (1.0 - smoothstep(RIM_V - 0.12, RIM_V - 0.02, v))
			var grain := _grain(float(x), float(y), 7.0, 11)
			var cloud := _grain(float(x), float(y), 14.0, 47)
			# 초승달: 가운데가 두껍고 양끝으로 가늘어지는 달의 테. 붓결로 밝기가 출렁인다.
			var moon_bulge := 0.55 + 0.45 * sin(u * PI)
			var crescent := exp(-pow((v - crescent_center) / (0.030 + 0.030 * moon_bulge), 2.0)) * maxf(outer_cut, 1.0 - smoothstep(crescent_center - 0.02, crescent_center, v))
			var wash_alpha := wash * 1.0 * (0.62 + 0.50 * strand) * (0.84 + 0.30 * cloud) * (0.92 + 0.16 * grain)
			# 붓으로 그은 달의 테: 낮은 주기로 굵기·밝기가 출렁이고 붓결로도 흔들린다.
			var stroke_wave := 0.85 + 0.15 * sin(u * TAU * 2.5 + 1.0)
			var edge_alpha := (crescent * (0.55 + 0.30 * moon_bulge) + shoulder * (0.70 + 0.30 * moon_bulge)) * (0.84 + 0.24 * strand) * stroke_wave + keen * 1.0
			var halo_alpha := halo * (0.80 + 0.30 * grain)
			var alpha := clampf((core + wash_alpha + ink_band + edge_alpha * maxf(outer_cut, 1.0 - smoothstep(crescent_center - 0.02, crescent_center, v)) + halo_alpha * outer_cut + spine * 0.9 + side_line * 0.85) * side, 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var radial := clampf(v / RIM_V, 0.0, 1.0)
			var base: Color
			if radial < 0.48:
				base = ink.lerp(body, smoothstep(0.0, 0.48, radial))
			else:
				base = body.lerp(light, smoothstep(0.48, 1.0, radial))
			base = base.lerp(light, strand * 0.28)
			# 먹띠는 먹빛으로 가라앉히고, 날은 달빛으로 완전히 띄운다.
			base = base.lerp(ink, clampf(ink_band / 0.70, 0.0, 1.0) * 0.75)
			var edge_mix := clampf(crescent * 0.9 + shoulder * 0.45 + keen * 1.4 + spine * 0.9 + side_line * 1.1, 0.0, 1.0)
			var color := base.lerp(moon, edge_mix)
			var halo_mix := clampf(halo / 0.40, 0.0, 1.0) * smoothstep(RIM_V + 0.03, RIM_V + 0.12, v)
			color = color.lerp(haze, halo_mix)
			color.a = alpha
			image.set_pixel(x, y, color)


# 붓결 오버레이(u 주기 STREAK_PERIOD, 두 주기 이어 굽기). 반지름 포락은 워시 구간에만 산다.
static func _fill_streak_rows(image: Image, y_start: int, y_end: int, streak_color: Color, tip_color: Color) -> void:
	for y in range(y_start, y_end):
		var v := (float(y) + 0.5) / float(STREAK_HEIGHT)
		var envelope := smoothstep(0.06, 0.34, v) * (1.0 - smoothstep(RIM_V - 0.16, RIM_V + 0.02, v))
		for x in range(STREAK_WIDTH):
			var u := (float(x) + 0.5) / float(STREAK_PERIOD)
			var brush := _brush(u, v, 2.2)
			var strand := pow(smoothstep(0.42, 1.0, brush), 2.2)
			var grain := _grain(float(x), float(y), 5.0, 29)
			var alpha := clampf(strand * envelope * 0.78 * (0.84 + 0.32 * grain), 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var color := streak_color.lerp(tip_color, clampf(strand * 0.6 * v, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)


# 잔광 띠(무채색 MIX 스트립): 가운데 밝고 위아래로 풀리며 양 끝(u 0/1)만 페더.
static func _fill_wake_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_h := float(WAKE_HEIGHT) * 0.5
	for y in range(y_start, y_end):
		var v := (float(y) + 0.5 - half_h) / half_h
		var across := 1.0 - smoothstep(0.0, 1.0, absf(v))
		var band := pow(across, 1.7)
		for x in range(WAKE_WIDTH):
			var u := (float(x) + 0.5) / float(WAKE_WIDTH)
			var ends := smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.90, 1.0, u))
			var alpha := band * ends
			if alpha <= 0.003:
				continue
			var lum := 0.78 + 0.22 * pow(across, 3.0)
			image.set_pixel(x, y, Color(lum, lum, lum, clampf(alpha, 0.0, 1.0)))


# 불티(무채색 MIX 점): 밝은 심 + 짧은 안개.
static func _fill_ember_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(EMBER_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(EMBER_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var dist := p.length()
			var core := pow(clampf(1.0 - dist * 2.2, 0.0, 1.0), 1.3)
			var haze := pow(clampf(1.0 - dist, 0.0, 1.0), 2.4) * 0.5
			var alpha := clampf(core + haze, 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var lum := 0.72 + 0.28 * clampf(core * 1.3, 0.0, 1.0)
			image.set_pixel(x, y, Color(lum, lum, lum, alpha))
