extends RefCounted

# 3층 환묘 연묘 · 환구전이 동안 바닥을 갈아 끼우는 '환몽' 배경 그림책(2026-10-07, 사용자 "자홍색과 짙은 보라색이 0.6초 주기로
# 번갈아 덮는걸 환격전풍으로 좀더 다르게 교체" + "바닥그림이 통째로 사라지는건 오히려 재밌다 ... 잠시 다른 배경으로 교체되는거지").
#
# 바닥은 그대로 통째로 가린다(불투명 밤하늘). 그 위에 분홍·보라 먹 흘림이 천천히 소용돌이치고, 원본의 0.6초 박자(35 프레임 중
# 앞 15 = 밝음)는 자홍빛이 아래에서 번졌다 가라앉는 맥박으로 남긴다. 가운데에는 카드 그림의 '깨진 하트'를 닮은 분홍 달이 흐릿하게
# 떠서 박자마다 금 사이로 빛이 새고, 하트 혼불이 피어오른다. 발동 순간은 공에서 분홍 빛과 먹 튐, 시작은 보스에서 번지는 먹 물결,
# 끝은 0.33초 걷힘. 공이 순간이동하면 떠난 자리에 먹 연기, 나타난 자리에 분홍 불꽃, 두 자리를 잇는 흐린 먹 자국.
# 그리기는 바닥 바로 위(캐릭터·보스·공 아래), 게임 좌표 + 셰이크, 모든 쿼드는 전장 사각형 안으로 자른다(위 띠·기둥으로 안 샌다).
# 난수 없음(위치·프레임 해시), 벽시계 없음(상태의 realm_clock), draw_set_transform·선 그리기 없음(GRT-061/066).
# 텍스처는 stage3_menhera_skill_effect_renderer.prewarm_assets_step 에서 나눠 굽는다(그리기에서 굽지 않는다, GRT-003/063).

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const FIELD_HEIGHT := 750.0
const BEAT_FRAMES := 35.0
const BEAT_ON_FRAMES := 15.0
const REALM_IN_FRAMES := 22.0
const INK_FRONT_FRAMES := 26.0
const TELEPORT_FX_FRAMES := 18.0
const LOD_SCALE := 0.75
const HEART_MOTES := 9
const HEART_MOTES_LOD := 5
const VEIL_BLOTS := 3
const STARS := 42
const STARS_LOD := 24
const INK_FRONT_BLOTS := 18

const NIGHT_TOP := Color(0.035, 0.012, 0.07)
const NIGHT_BOTTOM := Color(0.11, 0.03, 0.16)
const PLUM := Color(0.60, 0.16, 0.54)
const INDIGO := Color(0.26, 0.16, 0.58)
const MAGENTA := Color(1.0, 0.39, 1.0)
const DEEP_PURPLE := Color(0.39, 0.0, 0.59)
const ROSE := Color(1.0, 0.66, 0.86)
const HEART_PINK := Color(1.0, 0.48, 0.76)
const INK := Color(0.10, 0.02, 0.12)

const TEXTURE_KEYS := ["nebula_a", "nebula_b", "soft", "heart_left", "heart_right", "heart_mote", "blot"]
const NEBULA_SIZE := 384
const SOFT_SIZE := 64
const HEART_SIZE := 128
const MOTE_SIZE := 32
const BLOT_SIZE := 96
const NOISE_SEED := 20261007

static var _textures: Dictionary = {}
static var _bake_step := 0

var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_indices := PackedInt32Array()
var _no_bones := PackedInt32Array()
var _no_weights := PackedFloat32Array()

const WISP_SEGMENTS := 10


func _init() -> void:
	_strip_points.resize((WISP_SEGMENTS + 1) * 2)
	_strip_colors.resize((WISP_SEGMENTS + 1) * 2)
	_strip_uvs.resize((WISP_SEGMENTS + 1) * 2)
	_strip_indices.resize(WISP_SEGMENTS * 6)
	for step in WISP_SEGMENTS:
		var a := step * 2
		_strip_indices[step * 6] = a
		_strip_indices[step * 6 + 1] = a + 2
		_strip_indices[step * 6 + 2] = a + 1
		_strip_indices[step * 6 + 3] = a + 1
		_strip_indices[step * 6 + 4] = a + 2
		_strip_indices[step * 6 + 5] = a + 3


# ---------------------------------------------------------------- 프리웜(한 번에 한 장씩 굽는다)

static func prewarm_step() -> bool:
	if is_prewarmed():
		return true
	match _bake_step:
		0:
			ImpactFlareTextureCache.prewarm()
			_textures["soft"] = _make_texture(SOFT_SIZE, SOFT_SIZE, _bake_soft())
		1:
			_textures["nebula_a"] = _bake_nebula(NOISE_SEED, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, FastNoiseLite.FRACTAL_FBM, 0.0055, 70.0)
		2:
			_textures["nebula_b"] = _bake_nebula(NOISE_SEED + 7, FastNoiseLite.TYPE_PERLIN, FastNoiseLite.FRACTAL_RIDGED, 0.0045, 45.0)
		3:
			_bake_heart_halves()
			_textures["heart_mote"] = _make_texture(MOTE_SIZE, MOTE_SIZE, _bake_heart_mote())
		4:
			_textures["blot"] = _make_texture(BLOT_SIZE, BLOT_SIZE, _bake_blot())
	_bake_step += 1
	return is_prewarmed()


static func prewarm() -> void:
	while not prewarm_step():
		if _bake_step > 8:
			return


static func is_prewarmed() -> bool:
	for key in TEXTURE_KEYS:
		if not _textures.has(key) or _textures[key] == null:
			return false
	return ImpactFlareTextureCache.peek_sparkle_texture() != null


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func reset_for_test() -> void:
	_textures.clear()
	_bake_step = 0


# ---------------------------------------------------------------- 박자(정적, 결정적)

# 원본 박자: 35 프레임마다 앞 15 프레임이 밝다. 밝음이 시작될 때 확 번지고(2.5 프레임) 천천히 가라앉는다.
static func beat_pulse(clock_frames: float) -> float:
	var f := fposmod(clock_frames, BEAT_FRAMES)
	return minf(1.0, f / 2.5) * exp(-f / 13.0)


static func is_beat_on(clock_frames: float) -> bool:
	return fposmod(clock_frames, BEAT_FRAMES) < BEAT_ON_FRAMES


static func realm_alpha(active: bool, clock_frames: float, fade_ratio: float) -> float:
	if active:
		return smoothstep(0.0, 1.0, clampf(clock_frames / REALM_IN_FRAMES, 0.0, 1.0))
	return clampf(fade_ratio, 0.0, 1.0)


static func hash01(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


# ---------------------------------------------------------------- 그리기

# 환몽 배경 전체. 반환 = 그린 쿼드·띠 수. 환구전이가 꺼져 있고 걷힘도 끝났으면 아무것도 그리지 않는다.
func draw_realm(canvas: CanvasItem, context: Dictionary, field: Rect2, quality: float) -> int:
	last_draw_count = 0
	var active := bool(context.get("stage3_emotional_overdrive_active", false))
	var clock := float(context.get("stage3_psychoball_realm_clock", context.get("stage3_psycho_bg_timer", 0.0)))
	var fade := float(context.get("stage3_psychoball_realm_fade", 0.0))
	var alpha := realm_alpha(active, clock, fade)
	if canvas == null or alpha <= 0.003 or field.size.x <= 1.0:
		return 0
	_draw_night(canvas, field, alpha)
	if not is_prewarmed():
		return last_draw_count
	var lod := quality < LOD_SCALE
	var pulse := beat_pulse(clock)
	var t := clock / 60.0
	_draw_nebula(canvas, get_texture("nebula_b"), field, t * -0.030, Vector2(sin(t * 0.07), cos(t * 0.05)) * 0.10, Color(INDIGO, 0.36 * alpha))
	_draw_nebula(canvas, get_texture("nebula_a"), field, t * 0.045 + 1.3, Vector2(cos(t * 0.06), sin(t * 0.08)) * 0.10,
		Color(PLUM.lerp(MAGENTA, 0.35 * pulse), (0.38 + 0.16 * pulse) * alpha))
	_draw_stars(canvas, field, clock, alpha, lod)
	var soft := get_texture("soft")
	var center := field.position + field.size * Vector2(0.5, 0.48)
	# 박자 빛: 가운데에서 자홍이 확 번지고, 아래에서 짙은 보라가 받쳐 준다.
	_quad_clipped(canvas, soft, center, Vector2(field.size.x * 1.25, field.size.y * 1.35), Color(MAGENTA, 0.30 * pulse * alpha), field)
	_quad_clipped(canvas, soft, field.position + Vector2(field.size.x * 0.5, field.size.y * 1.02), Vector2(field.size.x * 1.4, field.size.y * 0.9),
		Color(DEEP_PURPLE, (0.34 + 0.12 * (1.0 - pulse)) * alpha), field)
	_draw_broken_heart(canvas, center, clock, pulse, alpha, field)
	_draw_heart_motes(canvas, field, clock, alpha, lod)
	_draw_veil(canvas, field, clock, alpha)
	_draw_vignette(canvas, field, alpha)
	var boss_center := _boss_center(context, field)
	_quad_clipped(canvas, soft, boss_center, Vector2(230.0, 170.0) * (1.0 + 0.10 * pulse), Color(MAGENTA, (0.20 + 0.18 * pulse) * alpha), field)
	if active and clock < INK_FRONT_FRAMES:
		_draw_ink_front(canvas, boss_center, clock / INK_FRONT_FRAMES, field)
	_draw_teleport(canvas, context, field)
	return last_draw_count


# 발동 순간(히트스톱 0.12 s, ratio 1 → 0): 공에서 분홍 빛이 터지고 먹이 사방으로 튄다. 전장을 덮는 평면 사각형은 없다.
func draw_activation_flash(canvas: CanvasItem, context: Dictionary, field: Rect2, ball: Vector2) -> int:
	last_draw_count = 0
	if canvas == null or not bool(context.get("stage3_psychoball_hitstop_active", false)) or not is_prewarmed():
		return 0
	var ratio := clampf(float(context.get("stage3_psychoball_hitstop_ratio", 0.0)), 0.0, 1.0)
	var grow := 1.0 - ratio
	var soft := get_texture("soft")
	_quad_clipped(canvas, soft, ball, Vector2.ONE * field.size.x * 1.6, Color(MAGENTA, 0.22 * ratio), field)
	_quad_clipped(canvas, soft, ball, Vector2.ONE * (180.0 + 220.0 * grow), Color(ROSE, 0.80 * ratio), field)
	_quad_clipped(canvas, soft, ball, Vector2.ONE * (70.0 + 60.0 * grow), Color(Color.WHITE, 0.85 * ratio), field)
	var blot := get_texture("blot")
	for index in 7:
		var h := hash01(index, 3, 41)
		var dir := Vector2.from_angle(TAU * (float(index) + h * 0.6) / 7.0)
		var pos := ball + dir * (36.0 + 120.0 * grow * (0.7 + 0.5 * h))
		_quad_clipped(canvas, blot, pos, Vector2.ONE * (34.0 + 26.0 * h) * (0.8 + 0.6 * grow), Color(PLUM.darkened(0.45), 0.55 * ratio), field)
	return last_draw_count


# 연기에 풀린 환구 조각(상태의 입자 그대로): 평면 원 대신 부드러운 분홍·보라 불티.
func draw_neutralize_particle(canvas: CanvasItem, pos: Vector2, size: float, color: Color) -> void:
	if canvas == null or not is_prewarmed():
		return
	var soft := get_texture("soft")
	_quad(canvas, soft, pos, Vector2.ONE * size * 4.2, Color(color, color.a * 0.45))
	_quad(canvas, soft, pos, Vector2.ONE * size * 1.6, Color(color.lightened(0.35), color.a))


# ---------------------------------------------------------------- 겹

func _draw_night(canvas: CanvasItem, field: Rect2, alpha: float) -> void:
	_quad_points[0] = field.position
	_quad_points[1] = field.position + Vector2(field.size.x, 0.0)
	_quad_points[2] = field.end
	_quad_points[3] = field.position + Vector2(0.0, field.size.y)
	_quad_colors[0] = Color(NIGHT_TOP, alpha)
	_quad_colors[1] = Color(NIGHT_TOP, alpha)
	_quad_colors[2] = Color(NIGHT_BOTTOM, alpha)
	_quad_colors[3] = Color(NIGHT_BOTTOM, alpha)
	canvas.draw_primitive(_quad_points, _quad_colors, PackedVector2Array())
	last_draw_count += 1


# 먹 흘림 한 겹: 전장 사각형 그대로 그리고, 큰 잡음 그림 안의 창(UV)을 돌리고 옮긴다. 창 모서리는 늘 그림 안이다.
func _draw_nebula(canvas: CanvasItem, texture: Texture2D, field: Rect2, angle: float, pan: Vector2, color: Color) -> void:
	if texture == null or color.a <= 0.003:
		return
	var half_v := 0.19
	var half_u := half_v * field.size.x / maxf(1.0, field.size.y)
	var scale := minf(1.0, 0.36 / maxf(0.001, Vector2(half_u, half_v).length()))
	half_u *= scale
	half_v *= scale
	var middle := Vector2(0.5, 0.5) + pan
	var axis_u := Vector2(cos(angle), sin(angle))
	var axis_v := Vector2(-sin(angle), cos(angle))
	_quad_points[0] = field.position
	_quad_points[1] = field.position + Vector2(field.size.x, 0.0)
	_quad_points[2] = field.end
	_quad_points[3] = field.position + Vector2(0.0, field.size.y)
	_quad_uvs[0] = middle - axis_u * half_u - axis_v * half_v
	_quad_uvs[1] = middle + axis_u * half_u - axis_v * half_v
	_quad_uvs[2] = middle + axis_u * half_u + axis_v * half_v
	_quad_uvs[3] = middle - axis_u * half_u + axis_v * half_v
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


# 반짝이는 별: 해시로 고정된 자리에서 각자 다른 박자로 깜빡인다.
func _draw_stars(canvas: CanvasItem, field: Rect2, clock: float, alpha: float, lod: bool) -> void:
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	var soft := get_texture("soft")
	var count := STARS_LOD if lod else STARS
	for index in count:
		var h1 := hash01(index, 71, 13)
		var h2 := hash01(index, 72, 13)
		var h3 := hash01(index, 73, 13)
		var pos := field.position + Vector2(field.size.x * (0.03 + 0.94 * h1), field.size.y * (0.04 + 0.92 * h2))
		var twinkle := 0.5 + 0.5 * sin(clock / 60.0 * (1.4 + 2.2 * h3) + h1 * TAU)
		var size := 5.0 + 9.0 * h3
		var tint := ROSE.lerp(Color(0.80, 0.78, 1.0), h2)
		_quad_clipped(canvas, soft, pos, Vector2.ONE * size * 2.6, Color(tint, 0.10 * twinkle * alpha), field)
		if h3 > 0.55:
			_quad_clipped(canvas, sparkle, pos, Vector2.ONE * size * (1.4 + 0.8 * twinkle), Color(tint, 0.70 * twinkle * alpha), field)
		else:
			_quad_clipped(canvas, soft, pos, Vector2.ONE * size * 0.7, Color(tint, 0.65 * twinkle * alpha), field)


# 깨진 하트 달: 카드 그림의 깨진 분홍 하트를 흐릿한 달처럼 띄운다. 두 쪽이 박자마다 살짝 벌어지고 금 사이로 빛이 샌다.
func _draw_broken_heart(canvas: CanvasItem, center: Vector2, clock: float, pulse: float, alpha: float, field: Rect2) -> void:
	var soft := get_texture("soft")
	var bob := Vector2(0.0, 6.0 * sin(clock / 60.0 * 1.1))
	var size := Vector2(330.0, 300.0) * (1.0 + 0.03 * pulse)
	var pos := center + bob
	_quad_clipped(canvas, soft, pos, size * 1.9, Color(HEART_PINK, (0.10 + 0.08 * pulse) * alpha), field)
	# 금 사이 빛: 두 쪽 뒤의 가는 세로 빛.
	_quad_clipped(canvas, soft, pos, Vector2(size.x * 0.22, size.y * 1.05), Color(ROSE, (0.16 + 0.55 * pulse) * alpha), field)
	var split := 5.0 + 7.0 * pulse
	var left := get_texture("heart_left")
	var right := get_texture("heart_right")
	# 가장자리 빛(살짝 큰 두 쪽을 옅게) → 몸통 → 왼쪽 위 밝은 칠.
	_quad_clipped(canvas, left, pos + Vector2(-split - 3.0, 0.0), size * 1.07, Color(ROSE, (0.10 + 0.10 * pulse) * alpha), field)
	_quad_clipped(canvas, right, pos + Vector2(split + 3.0, 2.0), size * 1.07, Color(ROSE, (0.10 + 0.10 * pulse) * alpha), field)
	_quad_clipped(canvas, left, pos + Vector2(-split, 0.0), size, Color(HEART_PINK, (0.30 + 0.12 * pulse) * alpha), field)
	_quad_clipped(canvas, right, pos + Vector2(split, 2.0), size, Color(HEART_PINK, (0.30 + 0.12 * pulse) * alpha), field)
	_quad_clipped(canvas, left, pos + Vector2(-split - 10.0, -14.0), size * 0.62, Color(ROSE, 0.20 * alpha), field)
	_quad_clipped(canvas, right, pos + Vector2(split + 10.0, -12.0), size * 0.62, Color(ROSE, 0.14 * alpha), field)
	# 박자마다 금 사이로 반짝이가 새어 나온다.
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	var beat_age := fposmod(clock, BEAT_FRAMES)
	if beat_age < BEAT_ON_FRAMES:
		var k := beat_age / BEAT_ON_FRAMES
		var beat_index := int(floor(clock / BEAT_FRAMES))
		for index in 3:
			var h := hash01(beat_index, index, 61)
			var from_crack := pos + Vector2((h - 0.5) * 12.0, size.y * (-0.25 + 0.5 * hash01(beat_index, index + 7, 61)))
			var drift := Vector2((h - 0.5) * 120.0, -40.0 - 50.0 * h) * k
			_quad(canvas, sparkle, from_crack + drift, Vector2.ONE * (26.0 * (1.0 - k) + 6.0), Color(ROSE, 0.85 * (1.0 - k) * alpha))


func _draw_heart_motes(canvas: CanvasItem, field: Rect2, clock: float, alpha: float, lod: bool) -> void:
	var mote := get_texture("heart_mote")
	var soft := get_texture("soft")
	var count := HEART_MOTES_LOD if lod else HEART_MOTES
	for index in count:
		var h1 := hash01(index, 11, 7)
		var h2 := hash01(index, 12, 7)
		var speed := 0.0035 + 0.0030 * h2
		var cycle := fposmod(clock * speed + h1, 1.0)
		var x := field.position.x + field.size.x * (0.06 + 0.88 * hash01(index, 13, 7)) + 26.0 * sin(clock / 60.0 * (0.9 + h1) + h2 * TAU)
		var y := field.end.y + 40.0 - (field.size.y + 120.0) * cycle
		var life := sin(cycle * PI)
		var size := 20.0 + 16.0 * h2
		var tint := HEART_PINK.lerp(Color(0.72, 0.46, 1.0), h1)
		_quad_clipped(canvas, soft, Vector2(x, y), Vector2.ONE * size * 3.0, Color(tint, 0.20 * life * alpha), field)
		_quad_clipped(canvas, mote, Vector2(x, y), Vector2.ONE * size, Color(tint.lightened(0.2), 0.72 * life * alpha), field)


# 먹 장막: 큰 먹 덩이 셋이 천천히 가로질러 하트 달과 하늘을 가렸다 드러낸다.
func _draw_veil(canvas: CanvasItem, field: Rect2, clock: float, alpha: float) -> void:
	var blot := get_texture("blot")
	for index in VEIL_BLOTS:
		var h := hash01(index, 21, 9)
		var cycle := fposmod(clock * (0.0012 + 0.0008 * h) + h, 1.0)
		var x := field.position.x - 300.0 + (field.size.x + 600.0) * cycle
		var y := field.position.y + field.size.y * (0.22 + 0.5 * hash01(index, 22, 9))
		_quad_clipped(canvas, blot, Vector2(x, y), Vector2(520.0, 300.0) * (0.8 + 0.5 * h), Color(INK, 0.34 * alpha), field)


# 가장자리 어둠: 네 변에서 안쪽으로 옅어지는 띠(정점 색 그라데이션, 텍스처 없음).
func _draw_vignette(canvas: CanvasItem, field: Rect2, alpha: float) -> void:
	var edge := Color(INK, 0.55 * alpha)
	var clear := Color(INK, 0.0)
	var depth_x := field.size.x * 0.16
	var depth_y := field.size.y * 0.20
	_gradient_quad(canvas, field.position, field.position + Vector2(field.size.x, depth_y), edge, clear, true)
	_gradient_quad(canvas, field.position + Vector2(0.0, field.size.y - depth_y), field.end, clear, edge, true)
	_gradient_quad(canvas, field.position, field.position + Vector2(depth_x, field.size.y), edge, clear, false)
	_gradient_quad(canvas, field.position + Vector2(field.size.x - depth_x, 0.0), field.end, clear, edge, false)


# 시작: 보스에서 먹 물결이 번져 나가며 세계가 바뀐다(넓고 부드러운 먹 띠, 닫힌 선 아님).
func _draw_ink_front(canvas: CanvasItem, origin: Vector2, t: float, field: Rect2) -> void:
	var eased := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 2.0)
	var reach := field.size.length() * 1.05 * eased
	var fade := 1.0 - clampf(t, 0.0, 1.0)
	var blot := get_texture("blot")
	var soft := get_texture("soft")
	# 번지는 먹 물결 = 고리 둘레에 놓인 먹 덩이들(각도·크기 흩뜨림), 안쪽에 옅은 자홍.
	for index in INK_FRONT_BLOTS:
		var h1 := hash01(index, 41, 3)
		var h2 := hash01(index, 42, 3)
		var angle := TAU * (float(index) + h1 * 0.8) / float(INK_FRONT_BLOTS)
		var r := reach * (0.86 + 0.20 * h2)
		var pos := origin + Vector2.from_angle(angle) * r
		var size := (150.0 + 170.0 * h2) * (0.5 + 0.5 * eased)
		_quad_clipped(canvas, blot, pos, Vector2(size, size * (0.75 + 0.3 * h1)), Color(INK, 0.72 * fade), field)
		_quad_clipped(canvas, soft, origin + Vector2.from_angle(angle) * r * 0.80, Vector2.ONE * size * 1.3, Color(MAGENTA, 0.12 * fade), field)


# 순간이동: 떠난 자리 먹 연기, 나타난 자리 분홍 불꽃과 반짝, 두 자리를 잇는 흐린 먹 자국.
func _draw_teleport(canvas: CanvasItem, context: Dictionary, field: Rect2) -> void:
	var age := float(context.get("stage3_psychoball_teleport_age", -1.0))
	if age < 0.0 or age > TELEPORT_FX_FRAMES:
		return
	var from: Vector2 = _as_vector2(context.get("stage3_psychoball_teleport_from", Vector2.ZERO)) + field.position
	var to: Vector2 = _as_vector2(context.get("stage3_psychoball_teleport_to", Vector2.ZERO)) + field.position
	var k := age / TELEPORT_FX_FRAMES
	var soft := get_texture("soft")
	# 떠난 자리: 어두운 하늘에서도 보이게 보랏빛 연기가 퍼지며 사라지고, 가운데만 먹이 남는다.
	_quad_clipped(canvas, soft, from, Vector2.ONE * (110.0 + 90.0 * k), Color(PLUM, 0.55 * (1.0 - k)), field)
	_quad_clipped(canvas, get_texture("blot"), from, Vector2.ONE * (46.0 + 50.0 * k), Color(INK, 0.60 * (1.0 - k)), field)
	if k < 0.6:
		_wisp(canvas, from, to, Color(ROSE.lerp(PLUM, 0.4), 0.55 * (1.0 - k / 0.6)))
	_quad_clipped(canvas, soft, to, Vector2.ONE * (200.0 - 90.0 * k), Color(ROSE, 0.80 * (1.0 - k)), field)
	_quad_clipped(canvas, soft, to, Vector2.ONE * (70.0 - 24.0 * k), Color(Color.WHITE, 0.75 * (1.0 - k)), field)
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	for index in 4:
		var h := hash01(index, 31, 5)
		var dir := Vector2.from_angle(TAU * (float(index) + h * 0.5) / 4.0 + 0.4)
		_quad(canvas, sparkle, to + dir * (20.0 + 46.0 * k), Vector2.ONE * (22.0 * (1.0 - k)), Color(ROSE, 0.85 * (1.0 - k)))


func _wisp(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color) -> void:
	var soft := get_texture("soft")
	var axis := to - from
	var length := axis.length()
	if length < 4.0:
		return
	var normal := Vector2(-axis.y, axis.x) / length
	var bend := normal * length * 0.18
	for step in WISP_SEGMENTS + 1:
		var s := float(step) / float(WISP_SEGMENTS)
		var p := from.lerp(to, s) + bend * 4.0 * s * (1.0 - s)
		var half := 6.0 + 15.0 * sin(s * PI)
		var tangent := (to - from + bend * 4.0 * (1.0 - 2.0 * s)).normalized()
		var n := Vector2(-tangent.y, tangent.x)
		_strip_points[step * 2] = p + n * half
		_strip_points[step * 2 + 1] = p - n * half
		_strip_uvs[step * 2] = Vector2(0.5, 0.0)
		_strip_uvs[step * 2 + 1] = Vector2(0.5, 1.0)
		var c := Color(color, color.a * sin(s * PI))
		_strip_colors[step * 2] = c
		_strip_colors[step * 2 + 1] = c
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), _strip_indices, _strip_points, _strip_colors, _strip_uvs,
		_no_bones, _no_weights, soft.get_rid(), -1
	)
	last_draw_count += 1


func _boss_center(context: Dictionary, field: Rect2) -> Vector2:
	var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Vector2(field.size.x * 0.5 - 50.0, 25.0)))
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)))
	return field.position + boss_pos + boss_size * 0.5 + Vector2(0.0, 30.0)


# ---------------------------------------------------------------- 그리기 도구

# 축 정렬 쿼드를 전장 사각형으로 잘라 그린다(UV 도 같은 비율로 자른다).
func _quad_clipped(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, color: Color, clip: Rect2) -> void:
	if texture == null or color.a <= 0.003 or size.x <= 0.5 or size.y <= 0.5:
		return
	var rect := Rect2(center - size * 0.5, size)
	var cut := rect.intersection(clip)
	if cut.size.x <= 0.1 or cut.size.y <= 0.1:
		return
	var uv0 := (cut.position - rect.position) / rect.size
	var uv1 := (cut.end - rect.position) / rect.size
	_quad_points[0] = cut.position
	_quad_points[1] = Vector2(cut.end.x, cut.position.y)
	_quad_points[2] = cut.end
	_quad_points[3] = Vector2(cut.position.x, cut.end.y)
	_quad_uvs[0] = uv0
	_quad_uvs[1] = Vector2(uv1.x, uv0.y)
	_quad_uvs[2] = uv1
	_quad_uvs[3] = Vector2(uv0.x, uv1.y)
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


func _quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, color: Color) -> void:
	if texture == null or color.a <= 0.003 or size.x <= 0.5:
		return
	var half := size * 0.5
	_quad_points[0] = center - half
	_quad_points[1] = center + Vector2(half.x, -half.y)
	_quad_points[2] = center + half
	_quad_points[3] = center + Vector2(-half.x, half.y)
	_quad_uvs[0] = Vector2(0.0, 0.0)
	_quad_uvs[1] = Vector2(1.0, 0.0)
	_quad_uvs[2] = Vector2(1.0, 1.0)
	_quad_uvs[3] = Vector2(0.0, 1.0)
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


func _gradient_quad(canvas: CanvasItem, from: Vector2, to: Vector2, color_a: Color, color_b: Color, vertical: bool) -> void:
	_quad_points[0] = from
	_quad_points[1] = Vector2(to.x, from.y)
	_quad_points[2] = to
	_quad_points[3] = Vector2(from.x, to.y)
	if vertical:
		_quad_colors[0] = color_a
		_quad_colors[1] = color_a
		_quad_colors[2] = color_b
		_quad_colors[3] = color_b
	else:
		_quad_colors[0] = color_a
		_quad_colors[1] = color_b
		_quad_colors[2] = color_b
		_quad_colors[3] = color_a
	canvas.draw_primitive(_quad_points, _quad_colors, PackedVector2Array())
	last_draw_count += 1


static func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


# ---------------------------------------------------------------- 굽기(프리웜 전용)

static func _make_texture(width: int, height: int, data: PackedByteArray) -> ImageTexture:
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(image)


static func _put(data: PackedByteArray, index: int, value: float, alpha: float) -> void:
	var v := clampi(int(roundf(value * 255.0)), 0, 255)
	data[index * 4] = v
	data[index * 4 + 1] = v
	data[index * 4 + 2] = v
	data[index * 4 + 3] = clampi(int(roundf(alpha * 255.0)), 0, 255)


# 먹 흘림 잡음(엔진 잡음 생성, 회색 → RGBA). 밝기·대비를 키워 먹 덩이와 빈 자리가 갈리게.
static func _bake_nebula(seed_value: int, noise_type: int, fractal: int, frequency: float, warp: float) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = 4
	noise.domain_warp_enabled = true
	noise.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	noise.domain_warp_amplitude = warp
	noise.domain_warp_frequency = frequency * 0.8
	var image: Image = noise.get_image(NEBULA_SIZE, NEBULA_SIZE, false, false, true)
	image.convert(Image.FORMAT_RGBA8)
	image.adjust_bcs(0.92, 1.85, 1.0)
	return ImageTexture.create_from_image(image)


static func _bake_soft() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SOFT_SIZE * SOFT_SIZE * 4)
	var half := float(SOFT_SIZE) * 0.5
	for y in SOFT_SIZE:
		for x in SOFT_SIZE:
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			_put(data, y * SOFT_SIZE + x, 1.0, exp(-d * d * 3.2) * (1.0 - smoothstep(0.82, 1.0, d)))
	return data


# 하트 안팎 판정(고전 하트 곡선). 반환 < 0 이 안쪽.
static func _heart_field(u: float, v: float) -> float:
	var x := (u - 0.5) * 2.7
	var y := (0.56 - v) * 2.7
	var a := x * x + y * y - 1.0
	return a * a * a - x * x * y * y * y


# 가운데를 지그재그로 가르는 금.
static func _crack_u(v: float) -> float:
	return 0.5 + 0.030 * sin(v * 23.0) + 0.018 * sin(v * 57.0 + 1.3)


static func _bake_heart_halves() -> void:
	var left := PackedByteArray()
	var right := PackedByteArray()
	left.resize(HEART_SIZE * HEART_SIZE * 4)
	right.resize(HEART_SIZE * HEART_SIZE * 4)
	for y in HEART_SIZE:
		var v := (float(y) + 0.5) / float(HEART_SIZE)
		var crack := _crack_u(v)
		for x in HEART_SIZE:
			var u := (float(x) + 0.5) / float(HEART_SIZE)
			var f := _heart_field(u, v)
			var inside := clampf(0.5 - f * 6.0, 0.0, 1.0)
			# 안쪽이 밝고 가장자리로 갈수록 살짝 어두운 칠, 왼쪽 위 하이라이트.
			var shade := 0.78 + 0.22 * clampf(1.0 - Vector2(u - 0.36, v - 0.30).length() * 2.2, 0.0, 1.0)
			var index := y * HEART_SIZE + x
			var gap := 0.012
			var left_alpha := inside * clampf((crack - gap - u) * 90.0, 0.0, 1.0)
			var right_alpha := inside * clampf((u - crack - gap) * 90.0, 0.0, 1.0)
			_put(left, index, shade, left_alpha)
			_put(right, index, shade, right_alpha)
	_textures["heart_left"] = _make_texture(HEART_SIZE, HEART_SIZE, left)
	_textures["heart_right"] = _make_texture(HEART_SIZE, HEART_SIZE, right)


static func _bake_heart_mote() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(MOTE_SIZE * MOTE_SIZE * 4)
	for y in MOTE_SIZE:
		for x in MOTE_SIZE:
			var f := _heart_field((float(x) + 0.5) / float(MOTE_SIZE), (float(y) + 0.5) / float(MOTE_SIZE))
			_put(data, y * MOTE_SIZE + x, 1.0, clampf(0.5 - f * 4.0, 0.0, 1.0))
	return data


# 먹 덩이: 둘레가 각도마다 들쭉날쭉한 부드러운 얼룩.
static func _bake_blot() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(BLOT_SIZE * BLOT_SIZE * 4)
	var half := float(BLOT_SIZE) * 0.5
	for y in BLOT_SIZE:
		for x in BLOT_SIZE:
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half)
			var angle := d.angle()
			var edge := 0.74 + 0.035 * sin(angle * 3.0 + 0.7) + 0.05 * sin(angle * 7.0 + 2.1) + 0.035 * sin(angle * 13.0 + 0.4) + 0.02 * sin(angle * 23.0)
			var r := d.length() / half
			var alpha := clampf((edge - r) / 0.30, 0.0, 1.0)
			_put(data, y * BLOT_SIZE + x, 1.0, alpha * alpha * (3.0 - 2.0 * alpha))
	return data
