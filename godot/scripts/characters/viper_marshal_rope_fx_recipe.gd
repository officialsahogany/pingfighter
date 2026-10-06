extends RefCounted

# 세린 무영발·연환무영각 벽 타기 연출 그림책(2026-10-06 재작업, 사용자 "로프도 좀 허접하지않나" → "업그레이드하자").
#
# 보라 끈 허리띠를 닮은 꼬인 검보라 줄 끝에 금 갈고리 추를 달아 벽으로 던진다: 물결치며 날아가 붙을 자리 위 벽에 꽂히고
# (돌가루·먼지·먹빛 연기·금빛 반짝), 팽팽하게 떨며 세린을 끌어당긴 뒤, 붙으면 느슨해져 허리로 감겨 든다.
# 벽 붙기는 먼지와 그림자 안개, 돌진은 끝이 가는 그림자 잔상 띠, 연환무영각은 몸을 감싸는 검보라 불꽃 기운.
# 판정·시간·위치는 viper_skill_marshal_kick_runtime 그대로이고 여기서는 런타임 필드를 읽기만 한다.
# 그리기는 게임 좌표 + 셰이크, draw_set_transform 없음(GRT-061), 난수 없음(위치·프레임 해시), 선 그리기 없음.
# 텍스처는 viper_skill_runtime.prewarm_assets_step 에서 굽는다. 그리기 경로에서는 굽지 않는다(GRT-003, GRT-063).

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

# 박자(60 fps 프레임 단위, 런타임 marshal_phase_frames 와 같은 시계).
const THROW_FRAMES := 4.5
const BITE_FRAMES := 16.0
const RETRACT_FRAMES := 9.0
const CONTACT_FRAMES := 12.0
const CHARGE_FADE_IN_FRAMES := 3.0

# 자리: 붙을 자리 중심은 벽에서 15 안쪽(wall_inset)이다. 갈고리는 그보다 위 벽면에 꽂힌다.
const ANCHOR_RISE := 44.0
const ANCHOR_WALL_REACH := 13.0
const HAND_OFFSET := Vector2(10.0, -12.0)

const ROPE_WIDTH := 7.5
const ROPE_AURA_WIDTH := 26.0
const ROPE_SAMPLES := 22
const ROPE_SAMPLES_LOD := 14
const STREAK_SAMPLES := 9
# 꼬임 텍스처 한 장(8 꼬임)이 덮는 줄 길이(게임 단위). 줄이 길면 여러 장으로 이어 붙인다.
const BRAID_TILE := 56.0
const MAX_BRAID_QUADS := 72
const LOD_SCALE := 0.75

const ROPE_SHADOW := Color(0.02, 0.0, 0.03)
const SHADOW_AURA := Color(0.22, 0.05, 0.32)
const DEEP_VIOLET := Color(0.40, 0.14, 0.62)
const VIOLET := Color(0.62, 0.30, 0.92)
const LAVENDER := Color(0.86, 0.72, 1.0)
const DUST := Color(0.96, 0.92, 0.84)
const CHIP := Color(0.86, 0.80, 0.72)
const GOLD := Color(1.0, 0.82, 0.38)

const TEXTURE_KEYS := ["braid", "soft_line", "soft", "dart", "chip"]
const BRAID_W := 128
const BRAID_H := 16
const SOFT_LINE_W := 64
const SOFT_LINE_H := 16
const SOFT_SIZE := 64
const DART_SIZE := 32
const CHIP_SIZE := 16

static var _textures: Dictionary = {}

var last_draw_count := 0
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
var _rope_points := PackedVector2Array()
var _rope_normals := PackedVector2Array()
var _strip_points := PackedVector2Array()
var _strip_colors := PackedColorArray()
var _strip_uvs := PackedVector2Array()
var _strip_index_cache: Dictionary = {}
var _braid_points := PackedVector2Array()
var _braid_colors := PackedColorArray()
var _braid_uvs := PackedVector2Array()
var _braid_index_cache: Array[PackedInt32Array] = []
var _no_bones := PackedInt32Array()
var _no_weights := PackedFloat32Array()


func _init() -> void:
	var most := maxi(ROPE_SAMPLES, STREAK_SAMPLES)
	_rope_points.resize(most)
	_rope_normals.resize(most)
	_strip_points.resize(most * 2)
	_strip_colors.resize(most * 2)
	_strip_uvs.resize(most * 2)
	for samples in [ROPE_SAMPLES, ROPE_SAMPLES_LOD, STREAK_SAMPLES]:
		_strip_index_cache[samples] = _build_strip_indices(samples - 1)
	_braid_points.resize(MAX_BRAID_QUADS * 4)
	_braid_colors.resize(MAX_BRAID_QUADS * 4)
	_braid_uvs.resize(MAX_BRAID_QUADS * 4)
	# 쿼드 수마다 정확한 크기의 인덱스 배열(삼각형 배열 count 는 -1 로 통째 사용).
	_braid_index_cache.append(PackedInt32Array())
	for quads in range(1, MAX_BRAID_QUADS + 1):
		_braid_index_cache.append(_build_quad_indices(quads))


# ---------------------------------------------------------------- 프리웜

static func prewarm_textures() -> void:
	if is_prewarmed():
		return
	ImpactFlareTextureCache.prewarm()
	var data := _blank(BRAID_W, BRAID_H)
	_fill_braid(data, BRAID_W, BRAID_H)
	_textures["braid"] = _make_texture(BRAID_W, BRAID_H, data)
	data = _blank(SOFT_LINE_W, SOFT_LINE_H)
	_fill_soft_line(data, SOFT_LINE_W, SOFT_LINE_H)
	_textures["soft_line"] = _make_texture(SOFT_LINE_W, SOFT_LINE_H, data)
	data = _blank(SOFT_SIZE, SOFT_SIZE)
	_fill_soft(data, SOFT_SIZE, SOFT_SIZE)
	_textures["soft"] = _make_texture(SOFT_SIZE, SOFT_SIZE, data)
	data = _blank(DART_SIZE, DART_SIZE)
	_fill_dart(data, DART_SIZE, DART_SIZE)
	_textures["dart"] = _make_texture(DART_SIZE, DART_SIZE, data)
	data = _blank(CHIP_SIZE, CHIP_SIZE)
	_fill_chip(data, CHIP_SIZE, CHIP_SIZE)
	_textures["chip"] = _make_texture(CHIP_SIZE, CHIP_SIZE, data)


static func is_prewarmed() -> bool:
	for key in TEXTURE_KEYS:
		if not _textures.has(key) or _textures[key] == null:
			return false
	return ImpactFlareTextureCache.peek_sparkle_texture() != null


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func reset_for_test() -> void:
	_textures.clear()


# ---------------------------------------------------------------- 박자·자리(정적, 결정적)

static func ease_out_cubic(t: float) -> float:
	var k := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - k * k * k


static func ease_in_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func window(t: float, from_t: float, to_t: float) -> float:
	return clampf((t - from_t) / maxf(0.0001, to_t - from_t), 0.0, 1.0)


# 벽 쪽: 붙을 자리 중심이 필드 왼쪽 반이면 왼쪽 벽(-1).
static func wall_side(wall_center: Vector2, field_width: float) -> float:
	return -1.0 if wall_center.x < field_width * 0.5 else 1.0


static func anchor_point(wall_center: Vector2, side: float) -> Vector2:
	return wall_center + Vector2(side * ANCHOR_WALL_REACH, -ANCHOR_RISE)


static func hand_point(body_center: Vector2, side: float) -> Vector2:
	return body_center + Vector2(side * HAND_OFFSET.x, HAND_OFFSET.y)


# 던진 갈고리 추 끝의 진행(0 = 손, 1 = 벽에 꽂힘).
static func throw_progress(phase_frames: float) -> float:
	return ease_out_cubic(phase_frames / THROW_FRAMES)


static func retract_progress(phase_frames: float) -> float:
	return ease_in_out(phase_frames / RETRACT_FRAMES)


static func hash01(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 1274126177) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


static func position_seed(pos: Vector2) -> int:
	return int(roundf(pos.x * 7.0)) * 92821 + int(roundf(pos.y * 11.0)) * 68917


# ---------------------------------------------------------------- 그리기(혼합, 플레이필드 캔버스)

func draw_marshal(canvas: CanvasItem, shake_offset: Vector2, runtime: Object, effect_lod_scale: float = 1.0) -> int:
	last_draw_count = 0
	if canvas == null or runtime == null or not is_prewarmed():
		return 0
	var lod := effect_lod_scale < LOD_SCALE
	var clock := float(Engine.get_physics_frames()) / maxf(1.0, float(Engine.physics_ticks_per_second))
	var paddle: Vector2 = runtime.marshal_paddle_size
	var field_width := float(runtime.field_width)
	if bool(runtime.phantom_aura_active) and bool(runtime.marshal_active):
		_draw_phantom_aura(canvas, runtime.marshal_visual_pos + paddle * 0.5 + shake_offset, clock, lod)
	var phase := int(runtime.marshal_phase)
	var frames := float(runtime.marshal_phase_frames)
	var lines: Array = runtime.marshal_web_lines
	if not lines.is_empty() and lines[0] is Dictionary:
		var line: Dictionary = lines[0]
		var wall_still: Vector2 = _as_vector2(line.get("to", Vector2.ZERO))
		var body: Vector2 = _as_vector2(line.get("from", Vector2.ZERO)) + shake_offset
		_draw_rope_throw(canvas, body, wall_still + shake_offset, wall_side(wall_still, field_width), frames, position_seed(wall_still), lod)
	if not bool(runtime.marshal_active):
		return last_draw_count
	# 해시 씨앗은 셰이크를 뺀 자리에서 뽑는다(흔들릴 때마다 조각 배치가 바뀌지 않게).
	var wall_still_center: Vector2 = runtime.marshal_wall_pos + paddle * 0.5
	var wall_center := wall_still_center + shake_offset
	var side := wall_side(wall_still_center, field_width)
	var wall_seed := position_seed(wall_still_center)
	if phase == 1:
		_draw_rope_retract(canvas, wall_center, side, frames, lod)
		_draw_wall_contact(canvas, wall_center, side, frames, clock, wall_seed, lod)
	elif phase == 6:
		_draw_wall_contact(canvas, wall_center, side, CONTACT_FRAMES + frames, clock, wall_seed, lod)
	elif phase == 2:
		var start_still: Vector2 = runtime.marshal_charge_start_pos + paddle * 0.5
		var current: Vector2 = runtime.marshal_visual_pos + paddle * 0.5 + shake_offset
		_draw_charge_streak(canvas, start_still + shake_offset, current, frames, clock, position_seed(start_still), lod)
	return last_draw_count


# 던지기 → 꽂힘 → 끌려가기(벽으로 뛰기·다시 오르기 단계: 런타임이 몸 중심 → 붙을 자리 줄을 매 프레임 갱신한다).
func _draw_rope_throw(canvas: CanvasItem, body: Vector2, wall: Vector2, side: float, frames: float, seed_value: int, lod: bool) -> void:
	var anchor := anchor_point(wall, side)
	var hand := hand_point(body, side)
	var throw_t := throw_progress(frames)
	var tip := hand.lerp(anchor, throw_t)
	var bite_age := frames - THROW_FRAMES
	var flying := 1.0 - clampf(frames / THROW_FRAMES, 0.0, 1.0)
	# 날아가는 동안 물결(끝으로 갈수록 사라짐) + 살짝 처짐, 꽂힌 뒤에는 팽팽하게 떨림이 잦아든다.
	var wave_amp := 9.0 * flying
	var vibration := 3.6 * exp(-maxf(0.0, bite_age) / 5.0) * sin(frames * 2.6) if bite_age >= 0.0 else 0.0
	var count := ROPE_SAMPLES_LOD if lod else ROPE_SAMPLES
	_build_rope(hand, tip, wave_amp, frames * 1.6, 10.0 * flying, vibration, count)
	_draw_rope_body(canvas, count, 1.0, -frames * 0.06)
	if bite_age >= 0.0:
		_draw_rope_wisps(canvas, count, frames, seed_value, lod)
	_draw_dart(canvas, count, 1.0)
	if bite_age >= 0.0 and bite_age < BITE_FRAMES:
		_draw_bite(canvas, anchor, side, bite_age / BITE_FRAMES, seed_value, lod)


# 붙은 뒤: 갈고리가 빠지며 줄이 느슨하게 출렁이다 허리로 감겨 든다.
func _draw_rope_retract(canvas: CanvasItem, wall_center: Vector2, side: float, frames: float, lod: bool) -> void:
	var anchor := anchor_point(wall_center, side)
	var hand := hand_point(wall_center, side)
	var r := retract_progress(frames)
	if frames < 8.0:
		var soft := get_texture("soft")
		var k := frames / 8.0
		for index in 2:
			var drift := Vector2(-side * (6.0 + 10.0 * k), -4.0 * float(index) - 6.0 * k)
			_quad(canvas, soft, anchor + drift, Vector2.ONE * (16.0 + 18.0 * k), 0.0, Color(DUST, 0.48 * (1.0 - k)))
	if r >= 1.0:
		return
	var tip := anchor.lerp(hand, r)
	var fade := 1.0 - window(r, 0.65, 1.0)
	var count := ROPE_SAMPLES_LOD
	_build_rope(hand, tip, 4.0 * (1.0 - r), frames * 1.2, 14.0 * sin(minf(1.0, r * 1.4) * PI) + 4.0, 0.0, count)
	_draw_rope_body(canvas, count, fade, frames * 0.08)
	_draw_dart(canvas, count, fade)


# 벽 붙기: 닿는 순간 먼지, 붙어 있는 동안 몸에 그림자 안개.
func _draw_wall_contact(canvas: CanvasItem, wall_center: Vector2, side: float, frames: float, clock: float, seed_value: int, lod: bool) -> void:
	var soft := get_texture("soft")
	var contact := wall_center + Vector2(side * 14.0, 16.0)
	if frames < CONTACT_FRAMES:
		var k := frames / CONTACT_FRAMES
		for index in (2 if lod else 3):
			var h := hash01(index, 31, seed_value)
			var drift := Vector2(-side * (4.0 + 18.0 * h) * ease_out_cubic(k), (h - 0.5) * 30.0 * ease_out_cubic(k))
			_quad(canvas, soft, contact + drift, Vector2.ONE * (22.0 + 26.0 * k + 8.0 * h), 0.0, Color(DUST, 0.66 * (1.0 - k)))
	var breath := 0.5 + 0.5 * sin(clock * 7.0)
	_quad(canvas, soft, wall_center + Vector2(0.0, 4.0), Vector2(110.0, 130.0) * (0.95 + 0.08 * breath), 0.0, Color(SHADOW_AURA, 0.26 + 0.06 * breath))
	for index in (2 if lod else 3):
		var cycle := fposmod(clock * 1.3 + hash01(index, 32, seed_value), 1.0)
		var wisp := wall_center + Vector2((hash01(index, 33, seed_value) - 0.5) * 34.0, 18.0 - 52.0 * cycle)
		_quad(canvas, soft, wisp, Vector2(16.0, 32.0) * (1.0 - 0.5 * cycle), 0.0, Color(DEEP_VIOLET, 0.40 * sin(cycle * PI)))


# 돌진: 벽에서 세린까지 끝이 가는 그림자 잔상 띠(세린 쪽이 굵고 짙다)와 뒤로 흩어지는 그림자 조각.
func _draw_charge_streak(canvas: CanvasItem, start: Vector2, current: Vector2, frames: float, clock: float, seed_value: int, lod: bool) -> void:
	if start.distance_squared_to(current) < 16.0:
		return
	var fade_in := clampf(frames / CHARGE_FADE_IN_FRAMES, 0.0, 1.0)
	var soft_line := get_texture("soft_line")
	for index in STREAK_SAMPLES:
		var s := float(index) / float(STREAK_SAMPLES - 1)
		_rope_points[index] = start.lerp(current, s)
	_compute_normals(STREAK_SAMPLES)
	_soft_strip(canvas, soft_line, STREAK_SAMPLES, 6.0, 40.0, 0.06 * fade_in, 0.58 * fade_in, SHADOW_AURA)
	_soft_strip(canvas, soft_line, STREAK_SAMPLES, 2.0, 12.0, 0.04 * fade_in, 0.50 * fade_in, VIOLET)
	var soft := get_texture("soft")
	var axis := current - start
	var normal := Vector2(-axis.y, axis.x).normalized()
	for index in (3 if lod else 5):
		var h := hash01(index, 41, seed_value)
		var along := fposmod(0.35 + h * 0.6 - clock * 0.9, 1.0)
		var pos := start.lerp(current, along) + normal * (h - 0.5) * 26.0
		_quad(canvas, soft, pos, Vector2.ONE * (12.0 + 10.0 * h), 0.0, Color(SHADOW_AURA, 0.30 * along * fade_in))


# 연환무영각: 몸을 감싸는 검보라 불꽃 기운(면 겹 + 위로 피어오르는 불꽃 혀). 테두리 원·도는 점은 없다.
func _draw_phantom_aura(canvas: CanvasItem, center: Vector2, clock: float, lod: bool) -> void:
	var soft := get_texture("soft")
	var pulse := 0.5 + 0.5 * sin(clock * 6.0)
	# 몸보다 넓게 깔리는 검보라 기운(가우스가 빨리 줄어 실제로 보이는 폭은 크기의 절반쯤이다).
	_quad(canvas, soft, center + Vector2(0.0, -6.0), Vector2(230.0, 250.0) * (1.0 + 0.05 * pulse), 0.0, Color(SHADOW_AURA, 0.34))
	_quad(canvas, soft, center + Vector2(0.0, -10.0), Vector2(150.0, 170.0), 0.0, Color(DEEP_VIOLET, 0.24 + 0.06 * pulse))
	_quad(canvas, soft, center + Vector2(0.0, -12.0), Vector2.ONE * 70.0, 0.0, Color(LAVENDER, 0.14 + 0.06 * pulse))
	# 불꽃 혀: 몸 둘레(실루엣 밖)에서 피어올라 위로 가늘어진다.
	var count := 6 if lod else 10
	for index in count:
		var h1 := hash01(index, 51, 7)
		var h2 := hash01(index, 52, 7)
		var cycle := fposmod(clock * (1.1 + 0.4 * h1) + h2, 1.0)
		var around := TAU * (float(index) + 0.5 * h1) / float(count)
		var base := center + Vector2(cos(around) * 52.0, sin(around) * 40.0 + 6.0)
		var sway := sin(clock * 5.0 + h1 * TAU) * 7.0 * cycle
		var pos := base + Vector2(sway, -58.0 * cycle)
		var size := Vector2(20.0, 46.0) * (1.0 - 0.55 * cycle) * (0.8 + 0.4 * h2)
		var tint := DEEP_VIOLET.lerp(VIOLET, h2)
		_quad(canvas, soft, pos, size, sway * 0.02, Color(tint, 0.58 * sin(cycle * PI)))


# ---------------------------------------------------------------- 줄

# 손 → 끝 줄 표본: 물결(wave_amp, 양 끝 0) + 처짐(sag, 아래로) + 팽팽한 떨림(vibration, 가운데 최대).
func _build_rope(hand: Vector2, tip: Vector2, wave_amp: float, wave_phase: float, sag: float, vibration: float, count: int) -> void:
	var axis := tip - hand
	var length := axis.length()
	var normal := Vector2(-axis.y, axis.x) / length if length > 0.001 else Vector2.UP
	for index in count:
		var s := float(index) / float(count - 1)
		var envelope := 4.0 * s * (1.0 - s)
		var lateral := wave_amp * sin(s * TAU * 1.5 - wave_phase) * envelope + vibration * sin(s * PI)
		_rope_points[index] = hand + axis * s + normal * lateral + Vector2(0.0, sag * envelope)
	_compute_normals(count)


func _compute_normals(count: int) -> void:
	for index in count:
		var a := _rope_points[maxi(0, index - 1)]
		var b := _rope_points[mini(count - 1, index + 1)]
		var d := b - a
		if d.length_squared() < 0.000001:
			_rope_normals[index] = Vector2.UP
		else:
			d = d.normalized()
			_rope_normals[index] = Vector2(-d.y, d.x)


func _draw_rope_body(canvas: CanvasItem, count: int, alpha: float, twist_offset: float) -> void:
	var soft_line := get_texture("soft_line")
	# 그림자 → 암영 기운 → 꼬인 줄.
	_offset_points(count, Vector2(3.0, 5.0))
	_soft_strip(canvas, soft_line, count, 9.0, 9.0, 0.24 * alpha, 0.24 * alpha, ROPE_SHADOW)
	_offset_points(count, Vector2(-3.0, -5.0))
	_soft_strip(canvas, soft_line, count, ROPE_AURA_WIDTH, ROPE_AURA_WIDTH, 0.26 * alpha, 0.32 * alpha, SHADOW_AURA)
	_braid(canvas, get_texture("braid"), count, ROPE_WIDTH, alpha, twist_offset)
	# 결 따라 도는 옅은 윤기(어두운 층에서도 줄이 보이게).
	_offset_points(count, Vector2(0.0, -1.2))
	_soft_strip(canvas, soft_line, count, 2.6, 2.6, 0.30 * alpha, 0.38 * alpha, LAVENDER)
	_offset_points(count, Vector2(0.0, 1.2))


func _draw_rope_wisps(canvas: CanvasItem, count: int, frames: float, seed_value: int, lod: bool) -> void:
	var soft := get_texture("soft")
	for index in (3 if lod else 4):
		var h := hash01(index, 21, seed_value)
		var s := fposmod(h + frames * 0.045, 1.0)
		var at := s * float(count - 1)
		var i0 := int(floor(at))
		var i1 := mini(count - 1, i0 + 1)
		var pos := _rope_points[i0].lerp(_rope_points[i1], at - float(i0)) + _rope_normals[i0] * (h - 0.5) * 10.0
		_quad(canvas, soft, pos, Vector2.ONE * (16.0 + 9.0 * h), 0.0, Color(SHADOW_AURA, 0.34 * sin(s * PI)))


# 금 갈고리 추: 줄 끝 방향으로 촉이 벽을 향한다(꽂힌 뒤에는 촉 끝이 벽 안으로 묻힌다).
func _draw_dart(canvas: CanvasItem, count: int, alpha: float) -> void:
	var tip := _rope_points[count - 1]
	var d := tip - _rope_points[count - 2]
	var rotation := d.angle() if d.length_squared() > 0.0001 else 0.0
	_quad(canvas, get_texture("soft"), tip, Vector2.ONE * 34.0, 0.0, Color(GOLD, 0.30 * alpha))
	_quad(canvas, get_texture("dart"), tip - Vector2.from_angle(rotation) * 4.0, Vector2.ONE * 24.0, rotation, Color(1.0, 1.0, 1.0, alpha))


# 꽂힘: 벽 반대쪽으로 튀는 돌가루, 먼지, 먹빛 연기, 짧은 금빛 반짝.
func _draw_bite(canvas: CanvasItem, anchor: Vector2, side: float, k: float, seed_value: int, lod: bool) -> void:
	var soft := get_texture("soft")
	var chip := get_texture("chip")
	var out := Vector2(-side, 0.0)
	for index in (2 if lod else 3):
		var h := hash01(index, 11, seed_value)
		var drift := out.rotated((h - 0.5) * 1.6) * (8.0 + 22.0 * ease_out_cubic(k))
		_quad(canvas, soft, anchor + drift, Vector2.ONE * (18.0 + 26.0 * ease_out_cubic(k)), 0.0, Color(DUST, 0.55 * (1.0 - k)))
	for index in 2:
		var h := hash01(index, 12, seed_value)
		_quad(canvas, soft, anchor + out * (6.0 + 14.0 * k) + Vector2(0.0, -10.0 * k - 6.0 * h), Vector2.ONE * (20.0 + 26.0 * k), 0.0, Color(SHADOW_AURA, 0.34 * (1.0 - k)))
	for index in (4 if lod else 6):
		var h1 := hash01(index, 13, seed_value)
		var h2 := hash01(index, 14, seed_value)
		var dir := out.rotated((h1 - 0.5) * 2.2)
		var pos := anchor + dir * (4.0 + (14.0 + 26.0 * h2) * ease_out_cubic(k)) + Vector2(0.0, 34.0 * k * k)
		_quad(canvas, chip, pos, Vector2.ONE * (6.0 + 5.0 * h2), h1 * TAU + k * 6.0 * (h2 - 0.5), Color(CHIP, 1.0 - window(k, 0.55, 1.0)))
	var sparkle := ImpactFlareTextureCache.peek_sparkle_texture()
	if sparkle != null and k < 0.5:
		_quad(canvas, sparkle, anchor, Vector2.ONE * 30.0 * (1.0 - k), k * 2.0, Color(GOLD, 0.85 * (1.0 - k * 2.0)))


# ---------------------------------------------------------------- 그리기 도구

func _offset_points(count: int, offset: Vector2) -> void:
	for index in count:
		_rope_points[index] += offset


# 표본을 따라 늘인 부드러운 띠(u 는 0..1 한 장). 폭·알파는 앞 → 뒤로 선형.
func _soft_strip(canvas: CanvasItem, texture: Texture2D, count: int, width_head: float, width_tail: float, alpha_head: float, alpha_tail: float, color: Color) -> void:
	if texture == null or maxf(alpha_head, alpha_tail) <= 0.003:
		return
	for index in count:
		var s := float(index) / float(count - 1)
		var half := lerpf(width_head, width_tail, s) * 0.5
		var p := _rope_points[index]
		var n := _rope_normals[index]
		_strip_points[index * 2] = p + n * half
		_strip_points[index * 2 + 1] = p - n * half
		_strip_uvs[index * 2] = Vector2(s, 0.0)
		_strip_uvs[index * 2 + 1] = Vector2(s, 1.0)
		var c := Color(color, lerpf(alpha_head, alpha_tail, s))
		_strip_colors[index * 2] = c
		_strip_colors[index * 2 + 1] = c
	var indices: PackedInt32Array = _strip_index_cache[count]
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, _strip_points, _strip_colors, _strip_uvs,
		_no_bones, _no_weights, texture.get_rid(), -1
	)
	last_draw_count += 1


# 꼬인 줄: 꼬임 텍스처를 BRAID_TILE 마다 한 장씩 이어 붙인다(장 경계에서 쿼드를 끊어 u 를 0 으로 되돌린다).
func _braid(canvas: CanvasItem, texture: Texture2D, count: int, width: float, alpha: float, u_offset: float) -> void:
	if texture == null or alpha <= 0.003:
		return
	var quads := 0
	var u := u_offset - floorf(u_offset)
	var half := width * 0.5
	var color := Color(1.0, 1.0, 1.0, alpha)
	for index in count - 1:
		var a := _rope_points[index]
		var b := _rope_points[index + 1]
		var seg := a.distance_to(b)
		if seg < 0.01:
			continue
		var na := _rope_normals[index]
		var nb := _rope_normals[index + 1]
		var t0 := 0.0
		var left := seg / BRAID_TILE
		while left > 0.000001 and quads < MAX_BRAID_QUADS:
			var step_u := minf(left, 1.0 - u)
			var t1 := minf(1.0, t0 + step_u * BRAID_TILE / seg)
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var n0 := na.lerp(nb, t0).normalized()
			var n1 := na.lerp(nb, t1).normalized()
			var base := quads * 4
			_braid_points[base] = p0 + n0 * half
			_braid_points[base + 1] = p1 + n1 * half
			_braid_points[base + 2] = p1 - n1 * half
			_braid_points[base + 3] = p0 - n0 * half
			_braid_uvs[base] = Vector2(u, 0.0)
			_braid_uvs[base + 1] = Vector2(u + step_u, 0.0)
			_braid_uvs[base + 2] = Vector2(u + step_u, 1.0)
			_braid_uvs[base + 3] = Vector2(u, 1.0)
			for corner in 4:
				_braid_colors[base + corner] = color
			quads += 1
			u += step_u
			left -= step_u
			t0 = t1
			if u >= 0.9999:
				u = 0.0
	if quads <= 0:
		return
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), _braid_index_cache[quads], _braid_points, _braid_colors, _braid_uvs,
		_no_bones, _no_weights, texture.get_rid(), -1
	)
	last_draw_count += 1


# 4점 텍스처 쿼드(GRT-066): 미리 만든 배열만 고쳐 제출한다.
func _quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color) -> void:
	if texture == null or color.a <= 0.003 or size.x <= 0.1 or size.y <= 0.1:
		return
	var half_x := Vector2(cos(rotation), sin(rotation)) * size.x * 0.5
	var half_y := Vector2(-sin(rotation), cos(rotation)) * size.y * 0.5
	_quad_points[0] = center - half_x - half_y
	_quad_points[1] = center + half_x - half_y
	_quad_points[2] = center + half_x + half_y
	_quad_points[3] = center - half_x + half_y
	for index in 4:
		_quad_colors[index] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	last_draw_count += 1


static func _build_strip_indices(segments: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(segments * 6)
	for step in segments:
		var a := step * 2
		indices[step * 6] = a
		indices[step * 6 + 1] = a + 2
		indices[step * 6 + 2] = a + 1
		indices[step * 6 + 3] = a + 1
		indices[step * 6 + 4] = a + 2
		indices[step * 6 + 5] = a + 3
	return indices


static func _build_quad_indices(quads: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(quads * 6)
	for quad in quads:
		var a := quad * 4
		indices[quad * 6] = a
		indices[quad * 6 + 1] = a + 1
		indices[quad * 6 + 2] = a + 2
		indices[quad * 6 + 3] = a
		indices[quad * 6 + 4] = a + 2
		indices[quad * 6 + 5] = a + 3
	return indices


static func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


# ---------------------------------------------------------------- 굽기(프리웜 전용)

static func _blank(width: int, height: int) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(width * height * 4)
	return data


static func _make_texture(width: int, height: int, data: PackedByteArray) -> ImageTexture:
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	return ImageTexture.create_from_image(image)


static func _put(data: PackedByteArray, index: int, color: Color, alpha: float) -> void:
	data[index * 4] = clampi(int(roundf(color.r * 255.0)), 0, 255)
	data[index * 4 + 1] = clampi(int(roundf(color.g * 255.0)), 0, 255)
	data[index * 4 + 2] = clampi(int(roundf(color.b * 255.0)), 0, 255)
	data[index * 4 + 3] = clampi(int(roundf(alpha * 255.0)), 0, 255)


# 세 가닥으로 꼰 검보라 줄(가로로 8 꼬임, 이음매 없이 반복). 가닥마다 색이 조금 달라 꼬임이 보인다.
static func _fill_braid(data: PackedByteArray, width: int, height: int) -> void:
	var period := float(width) / 8.0
	for y in height:
		var v := (float(y) + 0.5) / float(height)
		var across := absf(v * 2.0 - 1.0)
		var roundness := sqrt(maxf(0.0, 1.0 - across * across))
		var edge := clampf((1.0 - across) * 3.2, 0.0, 1.0)
		for x in width:
			var ply := ((float(x) + 0.5) / period + v * 0.85) * 3.0
			var strand := posmod(int(floorf(ply)), 3)
			var band := ply - floorf(ply)
			var lobe := pow(sin(band * PI), 0.7)
			var base := Color(0.30, 0.12, 0.40)
			if strand == 1:
				base = Color(0.18, 0.06, 0.26)
			elif strand == 2:
				base = Color(0.42, 0.19, 0.55)
			var lit := roundness * lobe
			var color := base * (0.30 + 0.70 * lit)
			color = color.lerp(LAVENDER, pow(lit, 8.0) * 0.55)
			_put(data, y * width + x, color, edge * (0.78 + 0.22 * lobe))


# 가로로 고른 부드러운 띠(세로 가우스).
static func _fill_soft_line(data: PackedByteArray, width: int, height: int) -> void:
	for y in height:
		var v := ((float(y) + 0.5) / float(height)) * 2.0 - 1.0
		var alpha := exp(-v * v * 4.5) * (1.0 - smoothstep(0.85, 1.0, absf(v)))
		for x in width:
			_put(data, y * width + x, Color.WHITE, alpha)


# 고리 없는 둥근 가우스.
static func _fill_soft(data: PackedByteArray, width: int, height: int) -> void:
	var half := float(width) * 0.5
	for y in height:
		for x in width:
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var alpha := exp(-d * d * 4.0) * (1.0 - smoothstep(0.85, 1.0, d))
			_put(data, y * width + x, Color.WHITE, alpha)


# 금 갈고리 추(오른쪽을 향한 촉 + 뒤 고리, 어두운 테 위에 금). 4×4 부분 표본으로 가장자리를 부드럽게.
static func _fill_dart(data: PackedByteArray, width: int, height: int) -> void:
	var head := PackedVector2Array([Vector2(30.0, 16.0), Vector2(13.0, 8.0), Vector2(17.0, 16.0), Vector2(13.0, 24.0)])
	var rim := PackedVector2Array([Vector2(31.5, 16.0), Vector2(11.5, 6.5), Vector2(15.8, 16.0), Vector2(11.5, 25.5)])
	for y in height:
		for x in width:
			var gold := 0.0
			var dark := 0.0
			for sy in 4:
				for sx in 4:
					var p := Vector2(float(x) + (float(sx) + 0.5) / 4.0, float(y) + (float(sy) + 0.5) / 4.0)
					var ring := p.distance_to(Vector2(9.0, 16.0))
					if Geometry2D.is_point_in_polygon(p, head) or (ring >= 2.4 and ring <= 4.2):
						gold += 1.0 / 16.0
					elif Geometry2D.is_point_in_polygon(p, rim) or (ring >= 1.6 and ring <= 5.0):
						dark += 1.0 / 16.0
			var shade := 1.0 - clampf(absf(float(y) + 0.5 - 15.0) / 10.0, 0.0, 1.0) * 0.45
			var color := GOLD * (0.62 + 0.38 * shade)
			if float(y) + 0.5 < 15.0:
				color = color.lerp(Color(1.0, 0.96, 0.80), 0.35 * shade)
			var alpha := gold + dark
			if alpha <= 0.0:
				_put(data, y * width + x, Color.BLACK, 0.0)
				continue
			_put(data, y * width + x, Color(0.22, 0.12, 0.04).lerp(color, gold / alpha), minf(1.0, alpha))


# 돌가루 조각(모난 오각형, 위쪽이 밝다).
static func _fill_chip(data: PackedByteArray, width: int, height: int) -> void:
	var shape := PackedVector2Array([Vector2(3.0, 5.0), Vector2(9.0, 2.0), Vector2(14.0, 6.0), Vector2(12.0, 13.0), Vector2(4.0, 12.0)])
	for y in height:
		for x in width:
			var cover := 0.0
			for sy in 3:
				for sx in 3:
					var p := Vector2(float(x) + (float(sx) + 0.5) / 3.0, float(y) + (float(sy) + 0.5) / 3.0)
					if Geometry2D.is_point_in_polygon(p, shape):
						cover += 1.0 / 9.0
			var light := 1.0 - clampf((float(y) - 2.0) / 11.0, 0.0, 1.0) * 0.5
			_put(data, y * width + x, Color(light, light, light), cover)
