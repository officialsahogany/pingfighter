extends RefCounted

# Stage 6 돌무지 장군 돌 조각 캐시 (2026-09-25 환격전화).
#
# 낙석(테트로)·돌방패(가드)·돌담(벽)·잔돌(파편)·빛돌(큐브 면)을 손그림 돌로 그리는 조각을
# 부트/스테이지 진입 프리웜에서 한 스텝에 하나씩 굽는다. `_draw` / `_process` /
# `_physics_process` / 첫 가시 전투 프레임에서는 굽지 않는다(콜드 진입 스톨).
#
# 돌 조각은 회색조 RGB + 알파(보통 블렌드)라서 호출자가 modulate 로 돌 빛깔을 입힌다.
# 빛 조각(rune·glow·ring·puff)은 흰 RGB 에 알파만 담아 호출자가 빛 색을 입힌다.
# 모든 조각은 고정 시드 FastNoiseLite 로만 굽는다(게임플레이 RNG 를 건드리지 않는다).

const CELL_SIZE := 40
const FACE_SIZE := 64
const GLOW_SIZE := 64
const PUFF_SIZE := 48
const RING_SIZE := 128
const CELL_VARIANTS := 4

const CELL_ROLES := ["cell_0", "cell_1", "cell_2", "cell_3"]
const BAKE_STEPS := [
	"cell_0",
	"cell_1",
	"cell_2",
	"cell_3",
	"slab",
	"wall",
	"face",
	"rune",
	"glow",
	"puff",
	"ring",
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


# 굽지 않은 역할은 null 이다. 그리는 쪽은 null 이면 그 겹을 건너뛴다(그리기 경로에서 굽지 않는다).
static func peek_texture(role: String) -> ImageTexture:
	return _textures.get(role, null)


static func get_texture(role: String) -> ImageTexture:
	if not _textures.has(role):
		_bake(role)
	return _textures.get(role, null)


static func get_baked_role_count() -> int:
	return _textures.size()


# 그리기 경로용: 역할 문자열을 새로 만들지 않고 상수 배열로 변형 칸 조각을 찾는다.
static func peek_cell(variant: int) -> ImageTexture:
	return _textures.get(CELL_ROLES[posmod(variant, CELL_VARIANTS)], null)


static func _bake(role: String) -> void:
	if _textures.has(role):
		return
	var image: Image = null
	match role:
		"cell_0":
			image = _bake_stone_cell(0)
		"cell_1":
			image = _bake_stone_cell(1)
		"cell_2":
			image = _bake_stone_cell(2)
		"cell_3":
			image = _bake_stone_cell(3)
		"slab":
			image = _bake_slab()
		"wall":
			image = _bake_wall()
		"face":
			image = _bake_face()
		"rune":
			image = _bake_rune()
		"glow":
			image = _bake_glow()
		"puff":
			image = _bake_puff()
		"ring":
			image = _bake_ring()
		_:
			return
	_textures[role] = ImageTexture.create_from_image(image)


static func _smooth(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _rounded_box_sdf(p: Vector2, half: Vector2, r: float) -> float:
	var q := Vector2(absf(p.x), absf(p.y)) - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.000001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _noise(seed_value: int, frequency: float, kind: int = FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = kind
	noise.frequency = frequency
	return noise


static func _new_data(size: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(size * size * 4)
	return data


static func _put(data: PackedByteArray, index: int, value: float, alpha: float) -> void:
	var c := int(round(clampf(value, 0.0, 1.0) * 255.0))
	data[index] = c
	data[index + 1] = c
	data[index + 2] = c
	data[index + 3] = int(round(clampf(alpha, 0.0, 1.0) * 255.0))


static func _to_image(size: int, data: PackedByteArray) -> Image:
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)


# 한 칸 돌: 둥근 네모 실루엣 + 가장자리 결 흔들림, 왼쪽 위 빛·오른쪽 아래 그늘의 큰 덩어리, 옅은 얼룩,
# 칸 안쪽 오른쪽 아래로 깔린 접촉 그림자. 1·3번은 가는 금, 2번은 모서리 이 빠짐.
static func _bake_stone_cell(variant: int) -> Image:
	var size := CELL_SIZE
	var data := _new_data(size)
	var edge := _noise(4101 + variant * 17, 0.9)
	var mottle := _noise(4201 + variant * 31, 0.075)
	var grain := _noise(4301 + variant * 13, 0.32)
	var radius: float = [0.30, 0.24, 0.34, 0.27][variant]
	var half := Vector2([0.88, 0.90, 0.86, 0.89][variant], [0.86, 0.84, 0.88, 0.87][variant])
	var crack_a := Vector2([0.0, -0.62, 0.0, 0.58][variant], [0.0, -0.20, 0.0, 0.54][variant])
	var crack_b := Vector2([0.0, -0.18, 0.0, 0.16][variant], [0.0, 0.06, 0.0, 0.22][variant])
	var crack_c := Vector2([0.0, 0.08, 0.0, -0.10][variant], [0.0, 0.40, 0.0, 0.46][variant])
	var has_crack := variant == 1 or variant == 3
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var ang := atan2(p.y, p.x)
			var sdf := _rounded_box_sdf(p, half, radius) + edge.get_noise_2d(cos(ang) * 3.0, sin(ang) * 3.0) * 0.045
			if variant == 2:
				sdf = maxf(sdf, 0.30 - p.distance_to(Vector2(0.92, -0.90)))
			var alpha := clampf(0.5 - sdf / (px * 1.4), 0.0, 1.0)
			var shadow_sdf := _rounded_box_sdf(p - Vector2(0.06, 0.09), half, radius)
			var shadow := clampf(0.5 - shadow_sdf / (px * 2.6), 0.0, 1.0) * 0.42
			var i := (y * size + x) * 4
			if alpha <= 0.0:
				_put(data, i, 0.0, shadow)
				continue
			var rim := _smooth(-0.34, 0.0, sdf)
			var facing := 0.0
			if p.length() > 0.0001:
				facing = p.normalized().dot(Vector2(-0.70, -0.72))
			var v := 0.74
			v += rim * facing * 0.28
			v -= rim * 0.05
			v -= (p.x * 0.35 + p.y * 0.65) * 0.07
			v += mottle.get_noise_2d(float(x), float(y)) * 0.07
			v += grain.get_noise_2d(float(x), float(y)) * 0.022
			v -= _smooth(0.30, 1.0, p.y) * 0.06 * (1.0 - rim)
			if has_crack:
				var d := minf(_segment_distance(p, crack_a, crack_b), _segment_distance(p, crack_b, crack_c))
				v *= lerpf(0.66, 1.0, _smooth(0.0, 0.045, d))
				if p.y > crack_b.y:
					v += _smooth(0.045, 0.02, absf(d - 0.05)) * 0.035
			var out_a := alpha + shadow * (1.0 - alpha)
			_put(data, i, clampf(v, 0.0, 1.0) * alpha / maxf(0.0001, out_a), out_a)
	return _to_image(size, data)


# 돌방패: 모서리를 조금만 굴린 다듬은 판석, 윗면 빛·아랫면 그늘, 가로 정 자국 두 줄.
static func _bake_slab() -> Image:
	var size := CELL_SIZE
	var data := _new_data(size)
	var mottle := _noise(4401, 0.06)
	var grain := _noise(4402, 0.30)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var sdf := _rounded_box_sdf(p, Vector2(0.94, 0.84), 0.12)
			var alpha := clampf(0.5 - sdf / (px * 1.2), 0.0, 1.0)
			var i := (y * size + x) * 4
			if alpha <= 0.0:
				_put(data, i, 0.0, 0.0)
				continue
			var rim := _smooth(-0.24, 0.0, sdf)
			var facing := 0.0
			if p.length() > 0.0001:
				facing = Vector2(p.x * 0.35, p.y).normalized().dot(Vector2(-0.35, -0.94))
			var v := 0.76
			v += rim * facing * 0.30
			v -= p.y * 0.08
			v += mottle.get_noise_2d(float(x), float(y)) * 0.08
			v += grain.get_noise_2d(float(x), float(y)) * 0.03
			v -= exp(-pow((p.y + 0.22) / 0.05, 2.0)) * 0.05
			v -= exp(-pow((p.y - 0.30) / 0.05, 2.0)) * 0.04
			_put(data, i, v, alpha)
	return _to_image(size, data)


# 돌담: 칸 안에 막돌 두세 개와 어두운 줄눈. 칸끼리 붙으면 담으로 읽힌다.
static func _bake_wall() -> Image:
	var size := CELL_SIZE
	var data := _new_data(size)
	var cells := _noise(4501, 0.055, FastNoiseLite.TYPE_CELLULAR)
	cells.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var values := _noise(4501, 0.055, FastNoiseLite.TYPE_CELLULAR)
	values.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	values.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var mottle := _noise(4502, 0.09)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var sdf := _rounded_box_sdf(p, Vector2(0.95, 0.95), 0.16)
			var alpha := clampf(0.5 - sdf / (px * 1.2), 0.0, 1.0)
			var i := (y * size + x) * 4
			if alpha <= 0.0:
				_put(data, i, 0.0, 0.0)
				continue
			var edge_value := cells.get_noise_2d(float(x) + 7.0, float(y) + 3.0)
			var stone := values.get_noise_2d(float(x) + 7.0, float(y) + 3.0)
			var mortar := 1.0 - _smooth(-0.95, -0.80, edge_value)
			var v := 0.70 + stone * 0.10
			v += _smooth(-0.80, -0.30, edge_value) * 0.07
			v += mottle.get_noise_2d(float(x), float(y)) * 0.05
			v -= (p.x * 0.3 + p.y * 0.7) * 0.05
			v = lerpf(v, 0.30, mortar)
			v -= _smooth(-0.22, 0.0, sdf) * 0.10
			_put(data, i, v, alpha)
	return _to_image(size, data)


# 빛돌 면: 불투명한 정사각 돌면. 가장자리가 살짝 어두워 면 경계가 선 없이 읽힌다.
static func _bake_face() -> Image:
	var size := FACE_SIZE
	var data := _new_data(size)
	var mottle := _noise(4601, 0.06)
	var grain := _noise(4602, 0.28)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var edge_dist := 1.0 - maxf(absf(p.x), absf(p.y))
			var v := 0.74
			v += mottle.get_noise_2d(float(x), float(y)) * 0.07
			v += grain.get_noise_2d(float(x), float(y)) * 0.025
			v -= (1.0 - _smooth(0.0, 0.16, edge_dist)) * 0.20
			_put(data, (y * size + x) * 4, v, 1.0)
	return _to_image(size, data)


# 빛돌 속빛(흰색, 투명 바탕): 가운데에서 갈라져 나가는 금 사이로 새는 빛. 호출자가 금빛으로 입혀
# 면 위에 한 번 더 그린다.
static func _bake_rune() -> Image:
	var size := FACE_SIZE
	var data := _new_data(size)
	var px := 2.0 / float(size)
	var heart := Vector2(-0.04, 0.02)
	var segments: Array = [
		[heart, Vector2(-0.30, -0.18)], [Vector2(-0.30, -0.18), Vector2(-0.42, -0.52)],
		[Vector2(-0.30, -0.18), Vector2(-0.64, -0.10)],
		[heart, Vector2(0.22, -0.26)], [Vector2(0.22, -0.26), Vector2(0.30, -0.66)],
		[heart, Vector2(0.30, 0.20)], [Vector2(0.30, 0.20), Vector2(0.66, 0.14)],
		[Vector2(0.30, 0.20), Vector2(0.40, 0.56)],
		[heart, Vector2(-0.22, 0.34)], [Vector2(-0.22, 0.34), Vector2(-0.50, 0.58)],
	]
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var d := 9.0
			for seg in segments:
				d = minf(d, _segment_distance(p, seg[0], seg[1]))
			var taper := 1.0 - _smooth(0.10, 0.85, p.length()) * 0.55
			var w := 0.040 * taper
			var core := _smooth(w, w * 0.30, d)
			var halo := _smooth(w * 4.0, w, d) * 0.40 * taper
			var glow := _smooth(0.34, 0.0, p.distance_to(heart)) * 0.55
			_put(data, (y * size + x) * 4, 1.0, maxf(maxf(core, halo), glow))
	return _to_image(size, data)


static func _bake_glow() -> Image:
	var size := GLOW_SIZE
	var data := _new_data(size)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			_put(data, (y * size + x) * 4, 1.0, pow(1.0 - clampf(p.length(), 0.0, 1.0), 2.2))
	return _to_image(size, data)


# 잔돌 먼지: 가장자리가 뭉게진 흙먼지 한 덩이.
static func _bake_puff() -> Image:
	var size := PUFF_SIZE
	var data := _new_data(size)
	var billow := _noise(4701, 0.11)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var r := p.length() + billow.get_noise_2d(float(x), float(y)) * 0.22
			var tone := 0.92 + billow.get_noise_2d(float(x) + 40.0, float(y)) * 0.08
			_put(data, (y * size + x) * 4, tone, _smooth(0.95, 0.25, r) * 0.9)
	return _to_image(size, data)


# 흙먼지 고리 / 빛돌 경계: 가운데가 빈 부드러운 테.
static func _bake_ring() -> Image:
	var size := RING_SIZE
	var data := _new_data(size)
	var px := 2.0 / float(size)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) + 0.5) * px - 1.0, (float(y) + 0.5) * px - 1.0)
			var r := p.length()
			var a := exp(-pow((r - 0.80) / 0.075, 2.0)) + exp(-pow((r - 0.80) / 0.20, 2.0)) * 0.25
			_put(data, (y * size + x) * 4, 1.0, a)
	return _to_image(size, data)
