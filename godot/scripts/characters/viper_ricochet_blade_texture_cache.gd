extends RefCounted

# 세린 검기파(ricochet_slash) 절차 텍스처 조각 캐시 (RS-FX-1).
#
# 새 비트맵 없이 부트/스테이지 진입 프리웜에서 한 번만 굽는 정적 조각들이다.
# 움직임은 전부 셰이더(viper_ricochet_blade) + GPUParticles2D + Tween + 즉시 드로우
# 리본 스트립이 만든다.
#
# 규약
# - 모든 조각은 투명 여백 + 페더 마스크를 갖는다(회전 스프라이트에서 사각 테두리 금지).
# - ADD 겹(blade_glow, ember, shard, flash 계열)은 rgb 를 알파로 프리멀티플라이하지
#   않는다(GRT-065). 밝은 rgb + 알파 감쇠만 굽는다(GRT-047).
# - 칼날 본체(blade)는 MIX 겹이다. "은은한 강철 붉음": 코어 (1.0, 0.42, 0.34) 는
#   얇은 날 능선에만, 본체 대부분은 에지 (0.62, 0.10, 0.10) ~ 중간 톤이다. 채널
#   최댓값 >= 0.85 픽셀은 본체 면적의 12% 이하여야 한다(씰 6).
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 큰 조각은 행 밴드로 쪼개 스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 굽는다.

const PIECE_ROLES: Array[String] = [
	"blade",
	"blade_glow",
	"ribbon",
	"ember",
	"shard",
]

const MAX_PIXELS_PER_STEP := 6144

const BLADE_WIDTH := 148
const BLADE_HEIGHT := 64
const BLADE_GLOW_WIDTH := 224
const BLADE_GLOW_HEIGHT := 112
const RIBBON_WIDTH := 64
const RIBBON_HEIGHT := 16
const EMBER_SIZE := 8
const SHARD_WIDTH := 8
const SHARD_HEIGHT := 24

# 검기 팔레트: 날 선 강철 붉음. 코어는 능선에만, 본체는 어둡게.
const BLADE_CORE := Color(1.0, 0.42, 0.34, 1.0)
const BLADE_MID := Color(0.66, 0.18, 0.15, 1.0)
const BLADE_EDGE := Color(0.62, 0.10, 0.10, 1.0)
const BLADE_ALPHA_MAX := 0.9
const GLOW_RGB := Color(1.0, 0.56, 0.44, 1.0)
const LIGHT_RGB := Color(1.0, 0.86, 0.72, 1.0)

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
	return (
		BLADE_WIDTH * BLADE_HEIGHT
		+ BLADE_GLOW_WIDTH * BLADE_GLOW_HEIGHT
		+ RIBBON_WIDTH * RIBBON_HEIGHT
		+ EMBER_SIZE * EMBER_SIZE
		+ SHARD_WIDTH * SHARD_HEIGHT
	)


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
		"blade":
			return Vector2i(BLADE_WIDTH, BLADE_HEIGHT)
		"blade_glow":
			return Vector2i(BLADE_GLOW_WIDTH, BLADE_GLOW_HEIGHT)
		"ribbon":
			return Vector2i(RIBBON_WIDTH, RIBBON_HEIGHT)
		"ember":
			return Vector2i(EMBER_SIZE, EMBER_SIZE)
		"shard":
			return Vector2i(SHARD_WIDTH, SHARD_HEIGHT)
	return Vector2i.ZERO


static func _create_image(role: String) -> Image:
	var piece_size := _piece_size(role)
	var image := Image.create(piece_size.x, piece_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image


static func _fill_rows(role: String, image: Image, y_start: int, y_end: int) -> void:
	match role:
		"blade":
			_fill_blade_rows(image, y_start, y_end)
		"blade_glow":
			_fill_blade_glow_rows(image, y_start, y_end)
		"ribbon":
			_fill_ribbon_rows(image, y_start, y_end)
		"ember":
			_fill_ember_rows(image, y_start, y_end)
		"shard":
			_fill_shard_rows(image, y_start, y_end)


# ---------------------------------------------------------------------------
# 날 실루엣 (공용): x = -1(뒤) .. +1(앞 날끝), y = -1..1 가로.
# 앞은 얇고 뒤는 둥근 초승달/낫. 살짝 휜 중심선으로 낫의 결을 준다.
# 반환: Vector2(d, u) — d = 두께 기준 정규화 가로 거리(|d|<1 안쪽), u = 0(뒤)..1(앞).
# ---------------------------------------------------------------------------

static func _blade_profile(x: float, y: float) -> Vector2:
	var u := clampf((x + 1.0) * 0.5, 0.0, 1.0)
	var half_thickness := 0.90 * pow(1.0 - u, 0.42) * smoothstep(0.0, 0.10, u)
	var curve := 0.22 * sin(u * PI) * (1.0 - u)
	var d := (y - curve) / maxf(half_thickness, 0.0005)
	return Vector2(d, u)


static func _fill_blade_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_w := float(BLADE_WIDTH) * 0.5
	var half_h := float(BLADE_HEIGHT) * 0.5
	for y in range(y_start, y_end):
		for x in range(BLADE_WIDTH):
			var px := (float(x) + 0.5 - half_w) / half_w
			var py := (float(y) + 0.5 - half_h) / half_h
			var profile := _blade_profile(px, py)
			var d := profile.x
			var u := profile.y
			var across := absf(d)
			if across >= 1.0:
				continue
			# 페더: 바깥 20% 는 안개, 앞 날끝은 실루엣 자체가 얇아진다.
			var mask := 1.0 - smoothstep(0.78, 1.0, across)
			mask *= smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.985, 1.0, u))
			if mask <= 0.003:
				continue
			# 본체: 가장자리는 어두운 붉음, 안쪽은 중간 톤. 코어는 능선(d = +0.42) 한 줄.
			var body_mix := 1.0 - smoothstep(0.30, 0.95, across)
			var color := BLADE_EDGE.lerp(BLADE_MID, body_mix)
			var ridge := 1.0 - smoothstep(0.0, 0.07, absf(d - 0.42))
			ridge *= smoothstep(0.06, 0.28, u)
			color = color.lerp(BLADE_CORE, ridge)
			# 뒤쪽 둥근 등은 조금 더 어둡게(강철 두께감).
			var back_shade := 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.35, u))
			color = Color(color.r * back_shade, color.g * back_shade, color.b * back_shade, 1.0)
			color.a = clampf(mask * BLADE_ALPHA_MAX, 0.0, BLADE_ALPHA_MAX)
			image.set_pixel(x, y, color)


# 같은 실루엣의 소프트 글로우(ADD). 가시 반경 ~ 베이크 반경 x0.55 규칙: 본체보다
# 큰 캔버스에 넓게 굽고 스프라이트에서 배율로 맞춘다. 실루엣 바깥 거리(px)로 번지는
# 안개가 주역이고, 본체 위에 얹히는 몫은 옅게 눌러 둔다(은은함 예산).
static func _fill_blade_glow_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_w := float(BLADE_GLOW_WIDTH) * 0.5
	var half_h := float(BLADE_GLOW_HEIGHT) * 0.5
	var blade_half_w := float(BLADE_WIDTH) * 0.5
	var blade_half_h := float(BLADE_HEIGHT) * 0.5
	for y in range(y_start, y_end):
		for x in range(BLADE_GLOW_WIDTH):
			# 글로우 캔버스 안에서 실루엣은 148x64 픽셀 그대로 가운데 놓인다(여백 = 번짐 공간).
			var blade_x := float(x) + 0.5 - half_w
			var blade_y := float(y) + 0.5 - half_h
			var px := clampf(blade_x / blade_half_w, -1.0, 1.0)
			var py := blade_y / blade_half_h
			var profile := _blade_profile(px, py)
			var u := profile.y
			var half_thickness_px := 0.90 * pow(1.0 - u, 0.42) * smoothstep(0.0, 0.10, u) * blade_half_h
			var curve_px := 0.22 * sin(u * PI) * (1.0 - u) * blade_half_h
			var out_x := maxf(0.0, absf(blade_x) - blade_half_w)
			var out_y := maxf(0.0, absf(blade_y - curve_px) - half_thickness_px)
			var outside_px := sqrt(out_x * out_x + out_y * out_y)
			var halo := pow(clampf(1.0 - outside_px / 34.0, 0.0, 1.0), 2.1)
			var inner := 0.0
			if out_x <= 0.0 and half_thickness_px > 0.5:
				inner = 1.0 - smoothstep(0.35, 1.0, absf(blade_y - curve_px) / half_thickness_px)
			var alpha := halo * 0.60 + inner * 0.16
			if alpha <= 0.003:
				continue
			var color := GLOW_RGB.lerp(LIGHT_RGB, inner * 0.35)
			color.a = clampf(alpha, 0.0, 1.0)
			image.set_pixel(x, y, color)


# 잔광 리본(MIX 즉시 드로우 스트립): 가로(u)로 이어 붙이는 소프트 띠. 세로 프로파일은
# 가운데가 밝고 위아래로 안개처럼 풀리며, 양 끝(u 0/1)만 페더라 스트립 전체가 한 줄기
# 빛으로 읽힌다.
static func _fill_ribbon_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_h := float(RIBBON_HEIGHT) * 0.5
	for y in range(y_start, y_end):
		var v := (float(y) + 0.5 - half_h) / half_h
		var across := 1.0 - smoothstep(0.0, 1.0, absf(v))
		var band := pow(across, 1.6)
		for x in range(RIBBON_WIDTH):
			var u := (float(x) + 0.5) / float(RIBBON_WIDTH)
			var ends := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u))
			var alpha := band * ends
			if alpha <= 0.003:
				continue
			var color := GLOW_RGB.lerp(LIGHT_RGB, pow(across, 3.0) * 0.6)
			color.a = clampf(alpha, 0.0, 1.0)
			image.set_pixel(x, y, color)


# 불티(ADD 파티클): 밝은 2px 심 + 짧은 안개. 크기는 파티클 배율이 정한다.
static func _fill_ember_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(EMBER_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(EMBER_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var dist := p.length()
			var core := pow(clampf(1.0 - dist * 2.4, 0.0, 1.0), 1.4)
			var haze := pow(clampf(1.0 - dist, 0.0, 1.0), 2.6) * 0.55
			var alpha := clampf(core + haze, 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var color := GLOW_RGB.lerp(LIGHT_RGB, clampf(core * 1.4, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)


# 파편(ADD 파티클, 보스 적중): 머리가 밝고 꼬리가 옅어지는 짧은 줄기. 파티클은
# particle_flag_align_y 로 속도 방향에 정렬한다(텍스처 +y = 진행 방향, 머리는 아래).
static func _fill_shard_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_w := float(SHARD_WIDTH) * 0.5
	for y in range(y_start, y_end):
		# v=0 꼬리(위), v=1 머리(아래 = 속도 방향).
		var v := (float(y) + 0.5) / float(SHARD_HEIGHT)
		var head := pow(clampf(1.0 - absf(v - 0.84) / 0.22, 0.0, 1.0), 1.3)
		var tail := pow(v, 1.6) * (1.0 - smoothstep(0.78, 1.0, v)) * 0.80
		for x in range(SHARD_WIDTH):
			var u := (float(x) + 0.5 - half_w) / half_w
			var across := 1.0 - smoothstep(0.0, 1.0, absf(u))
			var alpha := clampf((head + tail) * pow(across, 0.9), 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var color := GLOW_RGB.lerp(LIGHT_RGB, clampf(head * 1.2, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)
