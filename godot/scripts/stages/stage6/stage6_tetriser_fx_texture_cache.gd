extends RefCounted

# Stage 6 Tetriser 절차 베이크 조각 캐시 (레이저 / 크리스탈 실드 공용).
#
# 두 fx_host 가 쓰는 ImageTexture 조각을 부트/스테이지 진입 프리웜에서 한 번만
# 굽는다. `_draw` / `_process` / `_physics_process` / 첫 가시 전투 프레임에서는
# 절대 굽지 않는다(콜드 진입 스톨).
#
# GRT-047: ADD 블렌드는 어두운 조각에 더할 빛이 없다. 모든 조각은 가운데가 찬
# 밝은 RGB 로 굽는다(알파만 낮추고 RGB 는 1.0 근처로 유지).
# GRT-065: 조각 RGB 에 알파를 미리 곱하지 않는다. ADD 경로에서 alpha 제곱으로
# 죽는다.

const BEAM_PROFILE_SIZE := Vector2i(256, 64)
const BEAM_GROUND_SIZE := Vector2i(256, 64)
const FLARE_SIZE := 128
const MOTE_SIZE := 24
const CRYSTAL_BODY_SIZE := 96
const CRYSTAL_RING_SIZE := 192
const CRYSTAL_SHARD_SIZE := 24

# 프리웜 스텝 이름 순서. 스텝당 조각 하나만 굽는다.
# 배열 리터럴로 둔다. `PackedStringArray([...])` 는 생성자 호출이라 상수식이
# 아니고, 다른 스크립트에서 `FxTextureCache.BAKE_STEPS` 로 읽을 때
# "Could not resolve external class member" 파싱 오류가 난다.
const BAKE_STEPS := [
	"beam_profile",
	"beam_ground",
	"beam_flare",
	"beam_mote",
	"crystal_body",
	"crystal_ring",
	"crystal_sweep",
	"crystal_shard",
]

static var _textures: Dictionary = {}
static var _step_index: int = 0
static var _prewarmed: bool = false


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 한 프레임 한 조각. 렌더러의 prewarm_assets_step 체인에서 호출한다.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	if _step_index >= BAKE_STEPS.size():
		_prewarmed = true
		_step_index = 0
		return true
	_bake(String(BAKE_STEPS[_step_index]))
	_step_index += 1
	if _step_index >= BAKE_STEPS.size():
		_prewarmed = true
		_step_index = 0
		return true
	return false


static func is_prewarmed() -> bool:
	return _prewarmed


static func get_texture(role: String) -> ImageTexture:
	if _textures.has(role):
		return _textures[role]
	_bake(role)
	return _textures.get(role, null)


static func get_baked_role_count() -> int:
	return _textures.size()


static func _bake(role: String) -> void:
	if _textures.has(role):
		return
	match role:
		"beam_profile":
			_textures[role] = _bake_beam_profile()
		"beam_ground":
			_textures[role] = _bake_beam_ground()
		"beam_flare":
			_textures[role] = _bake_flare()
		"beam_mote":
			_textures[role] = _bake_mote()
		"crystal_body":
			_textures[role] = _bake_crystal_body()
		"crystal_ring":
			_textures[role] = _bake_crystal_ring()
		"crystal_sweep":
			_textures[role] = _bake_crystal_sweep()
		"crystal_shard":
			_textures[role] = _bake_crystal_shard()
		_:
			return


# 빔 길이 방향(X) 양끝 페더 + 폭 방향(Y) 채움 봉투. 셰이더가 이 봉투 안에서
# 코어/헤일로 프로파일을 다시 조각한다. 선이 아니라 채워진 띠다.
static func _bake_beam_profile() -> ImageTexture:
	var size := BEAM_PROFILE_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var half_y: float = maxf(1.0, float(size.y - 1) * 0.5)
	for y in range(size.y):
		var across: float = absf((float(y) - half_y) / half_y)
		# 폭 방향은 가운데가 꽉 찬 채움. 가장자리만 부드럽게 떨어진다.
		var body: float = pow(clampf(1.0 - across, 0.0, 1.0), 1.35)
		for x in range(size.x):
			var along: float = float(x) / maxf(1.0, float(size.x - 1))
			# 발사구(0) 쪽이 더 두껍고 착탄(1) 쪽에서 살짝 좁아진다.
			var taper: float = 1.0 - 0.18 * along
			# 양끝 페더로 쿼드 모서리가 각지게 드러나지 않게 한다.
			var end_feather: float = smoothstep(0.0, 0.045, along) * (1.0 - smoothstep(0.955, 1.0, along))
			var alpha: float = clampf(body * taper * end_feather, 0.0, 1.0)
			var hot: float = pow(clampf(1.0 - across * 1.6, 0.0, 1.0), 2.0)
			var r: float = 1.0
			var g: float = clampf(0.72 + 0.28 * hot, 0.0, 1.0)
			var b: float = clampf(0.42 + 0.52 * hot, 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, alpha))
	return ImageTexture.create_from_image(image)


# 지면 반사용 납작한 빛 번짐. 폭 방향으로 훨씬 넓고 흐리다.
static func _bake_beam_ground() -> ImageTexture:
	var size := BEAM_GROUND_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var half_y: float = maxf(1.0, float(size.y - 1) * 0.5)
	for y in range(size.y):
		var across: float = absf((float(y) - half_y) / half_y)
		var body: float = pow(clampf(1.0 - across, 0.0, 1.0), 2.4)
		for x in range(size.x):
			var along: float = float(x) / maxf(1.0, float(size.x - 1))
			# 착탄 쪽이 더 밝게 고이도록 길이 방향 가중치를 준다.
			var pool: float = 0.42 + 0.58 * pow(along, 1.6)
			var end_feather: float = smoothstep(0.0, 0.12, along) * (1.0 - smoothstep(0.88, 1.0, along))
			var alpha: float = clampf(body * pool * end_feather, 0.0, 1.0)
			var r: float = 1.0
			var g: float = clampf(0.52 + 0.30 * body, 0.0, 1.0)
			var b: float = clampf(0.24 + 0.26 * body, 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, alpha))
	return ImageTexture.create_from_image(image)


# 발사점 폭발 / 착탄점 산란 공용 방사 플레어. 중심이 흰빛으로 포화된다.
static func _bake_flare() -> ImageTexture:
	var size := FLARE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist >= 1.0:
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
				continue
			var falloff: float = pow(clampf(1.0 - dist, 0.0, 1.0), 2.2)
			var core: float = pow(clampf(1.0 - dist * 2.6, 0.0, 1.0), 2.0)
			# 네 갈래 별빛은 선이 아니라 채워진 부채로 굽는다.
			var angle: float = atan2(dy, dx)
			var spike: float = pow(absf(cos(angle * 2.0)), 6.0) * pow(clampf(1.0 - dist, 0.0, 1.0), 1.1)
			var alpha: float = clampf(falloff * 0.72 + core * 0.9 + spike * 0.34, 0.0, 1.0)
			var r: float = 1.0
			var g: float = clampf(0.62 + 0.38 * (core + spike * 0.5), 0.0, 1.0)
			var b: float = clampf(0.30 + 0.66 * core, 0.0, 1.0)
			image.set_pixel(x, y, Color(r, g, b, alpha))
	return ImageTexture.create_from_image(image)


# 파티클용 작은 빛점. 둘레 선 없이 중심 포화 + 페더.
static func _bake_mote() -> ImageTexture:
	var size := MOTE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			var alpha: float = pow(clampf(1.0 - dist, 0.0, 1.0), 1.7)
			var core: float = pow(clampf(1.0 - dist * 2.2, 0.0, 1.0), 2.0)
			image.set_pixel(
				x,
				y,
				Color(1.0, clampf(0.70 + 0.30 * core, 0.0, 1.0), clampf(0.40 + 0.55 * core, 0.0, 1.0), clampf(alpha, 0.0, 1.0))
			)
	return ImageTexture.create_from_image(image)


# 결정 본체 봉투. 실루엣(육각 패싯)은 셰이더가 다시 조각하므로 여기서는
# 중심이 찬 방사 봉투 + 결정 결 그레인만 굽는다.
static func _bake_crystal_body() -> ImageTexture:
	var size := CRYSTAL_BODY_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist >= 1.0:
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
				continue
			# 몸통은 평평한 고원 + 가장자리 페더다. 방사 falloff 를 그대로
			# 쓰면 셰이더가 다각형을 채워도 알파가 먼저 죽어 반짝이 점으로
			# 읽힌다(첫 실창 캡처에서 확인).
			var plateau: float = 1.0 - smoothstep(0.78, 1.0, dist)
			# 결정 결: 대각 층상 무늬. 셰이더 내부 반사가 이 결을 타고 흐른다.
			var grain: float = 0.86 + 0.14 * sin((dx + dy) * 22.0)
			var core: float = pow(clampf(1.0 - dist * 1.9, 0.0, 1.0), 1.8)
			var alpha: float = clampf(plateau * grain * 0.94 + core * 0.30, 0.0, 1.0)
			image.set_pixel(
				x,
				y,
				Color(1.0, clampf(0.86 + 0.14 * core, 0.0, 1.0), 1.0, alpha)
			)
	return ImageTexture.create_from_image(image)


# 형성 중 결계 띠. 안팎이 부드럽게 페더된 채움 고리다. draw_arc 스트로크를
# 대신하며, 두께 전체가 빛으로 채워져 있다.
static func _bake_crystal_ring() -> ImageTexture:
	var size := CRYSTAL_RING_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			# 반지름 0.78 을 중심으로 한 넓은 채움 밴드.
			var band: float = 1.0 - clampf(absf(dist - 0.78) / 0.20, 0.0, 1.0)
			band = pow(band, 1.5)
			var inner_bloom: float = pow(clampf(1.0 - dist / 0.78, 0.0, 1.0), 3.4) * 0.22
			var alpha: float = clampf(band * 0.82 + inner_bloom, 0.0, 1.0)
			image.set_pixel(x, y, Color(0.72, 0.96, 1.0, alpha))
	return ImageTexture.create_from_image(image)


# 형성 진행 표시. 각도에 따라 밝기가 감쇠하는 고리 — 회전시키면 빛 하나가
# 띠를 돌며 꼬리를 남기는 읽기가 된다(호 스트로크가 아니다).
static func _bake_crystal_sweep() -> ImageTexture:
	var size := CRYSTAL_RING_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var dist: float = sqrt(dx * dx + dy * dy)
			var band: float = 1.0 - clampf(absf(dist - 0.72) / 0.16, 0.0, 1.0)
			band = pow(band, 1.3)
			# 0 rad 에서 가장 밝고 한 바퀴 돌며 꺼진다.
			var tail: float = fposmod(atan2(dy, dx), TAU) / TAU
			var head: float = pow(clampf(1.0 - tail, 0.0, 1.0), 2.6)
			var alpha: float = clampf(band * head, 0.0, 1.0)
			var g: float = clampf(0.78 + 0.22 * head, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, g, clampf(0.28 + 0.36 * head, 0.0, 1.0), alpha))
	return ImageTexture.create_from_image(image)


# 증발 파편용 조각. 마름모 채움 + 페더.
static func _bake_crystal_shard() -> ImageTexture:
	var size := CRYSTAL_SHARD_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = maxf(1.0, center)
	for y in range(size):
		var dy: float = (float(y) - center) / max_dist
		for x in range(size):
			var dx: float = (float(x) - center) / max_dist
			var diamond: float = 1.0 - (absf(dx) * 0.72 + absf(dy) * 1.32)
			var alpha: float = pow(clampf(diamond, 0.0, 1.0), 1.4)
			image.set_pixel(x, y, Color(0.92, 0.99, 1.0, clampf(alpha, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)
