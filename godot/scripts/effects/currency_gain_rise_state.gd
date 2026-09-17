extends RefCounted

# 피드백28 D2(2026-09-17): 무혼·금화·불씨를 얻는 순간 캐릭터(플레이어 패들) 주변에서 가는 빛줄기가 위로 솟구치고
# 잔별이 반짝이는 획득 연출(참고 영상: 세로 광선 막대 + 4각 반짝임). 색은 종류별: 무혼 보라·금화 노랑·불씨 파랑.
# 순수 표시 모델(전장 좌표, 벽시계 기준). 게임플레이 RNG 를 건드리지 않는다(독립 RandomNumberGenerator).
# 컨테이너는 고정 풀(PackedArray)이라 그리기/재생 경로에서 할당이 없다. 라운드 리셋·서브 대기에서 clear().

const KIND_MUHON := "muhon"
const KIND_GOLD := "gold"
const KIND_EMBER := "ember"
const COLORS := {
	KIND_MUHON: Color(0.74, 0.46, 1.0),
	KIND_GOLD: Color(1.0, 0.86, 0.36),
	KIND_EMBER: Color(0.46, 0.80, 1.0),
}
const STREAKS_PER_EVENT := 12
const SPARKLES_PER_EVENT := 9
const MAX_EVENTS := 6
const MAX_STREAKS := STREAKS_PER_EVENT * MAX_EVENTS
const MAX_SPARKLES := SPARKLES_PER_EVENT * MAX_EVENTS
const EVENT_LIFETIME_SEC := 0.95
const STREAK_SPREAD_X := 62.0
const STREAK_HEIGHT_MIN := 24.0
const STREAK_HEIGHT_MAX := 82.0
const STREAK_RISE_MIN := 150.0
const STREAK_RISE_MAX := 280.0
const STREAK_DELAY_MAX := 0.28
const STREAK_WIDTH := 3.0
# 줄기 뒤 넓은 흐린 빛(발광 느낌, 선 금지 규칙: 빛으로).
const STREAK_GLOW_WIDTH := 9.0
const STREAK_GLOW_ALPHA := 0.38
const SPARKLE_SPREAD := Vector2(78.0, 40.0)
const SPARKLE_SIZE_MIN := 3.0
const SPARKLE_SIZE_MAX := 7.0
const PRESENTATION_SEED := 0x0D2C01A5

var _rng := RandomNumberGenerator.new()
# 이벤트별: 종류(색)·시작 msec·기준점.
var _event_kind: PackedStringArray = PackedStringArray()
var _event_start_msec: PackedInt64Array = PackedInt64Array()
var _event_anchor: PackedVector2Array = PackedVector2Array()
# 줄기: x, 시작 y, 높이, 상승 속도, 지연.
var _streak_x: PackedFloat32Array = PackedFloat32Array()
var _streak_y: PackedFloat32Array = PackedFloat32Array()
var _streak_height: PackedFloat32Array = PackedFloat32Array()
var _streak_rise: PackedFloat32Array = PackedFloat32Array()
var _streak_delay: PackedFloat32Array = PackedFloat32Array()
# 잔별: 위치·크기·반짝임 위상·상승 속도.
var _sparkle_pos: PackedVector2Array = PackedVector2Array()
var _sparkle_size: PackedFloat32Array = PackedFloat32Array()
var _sparkle_phase: PackedFloat32Array = PackedFloat32Array()
var _sparkle_rise: PackedFloat32Array = PackedFloat32Array()
var _event_count := 0
var _next_slot := 0
var _play_count := 0


func _init() -> void:
	_rng.seed = PRESENTATION_SEED
	_event_kind.resize(MAX_EVENTS)
	_event_start_msec.resize(MAX_EVENTS)
	_event_anchor.resize(MAX_EVENTS)
	_streak_x.resize(MAX_STREAKS)
	_streak_y.resize(MAX_STREAKS)
	_streak_height.resize(MAX_STREAKS)
	_streak_rise.resize(MAX_STREAKS)
	_streak_delay.resize(MAX_STREAKS)
	_sparkle_pos.resize(MAX_SPARKLES)
	_sparkle_size.resize(MAX_SPARKLES)
	_sparkle_phase.resize(MAX_SPARKLES)
	_sparkle_rise.resize(MAX_SPARKLES)
	clear()


static func color_for(kind: String) -> Color:
	return COLORS.get(kind, COLORS[KIND_MUHON])


static func is_known_kind(kind: String) -> bool:
	return COLORS.has(kind)


# 획득 1회 = 이벤트 1개(줄기 12 + 잔별 9). 슬롯이 다 차면 가장 오래된 것을 덮어쓴다(할당 없음).
func play(kind: String, anchor: Vector2, now_msec: int = Time.get_ticks_msec()) -> int:
	if not is_known_kind(kind):
		return -1
	var slot := _next_slot
	_next_slot = (_next_slot + 1) % MAX_EVENTS
	_event_count = mini(MAX_EVENTS, _event_count + 1)
	_event_kind[slot] = kind
	_event_start_msec[slot] = now_msec
	_event_anchor[slot] = anchor
	var base := slot * STREAKS_PER_EVENT
	for index in range(STREAKS_PER_EVENT):
		var spread := float(index) / float(STREAKS_PER_EVENT - 1) * 2.0 - 1.0
		_streak_x[base + index] = spread * STREAK_SPREAD_X + _rng.randf_range(-6.0, 6.0)
		_streak_y[base + index] = _rng.randf_range(-6.0, 18.0)
		_streak_height[base + index] = _rng.randf_range(STREAK_HEIGHT_MIN, STREAK_HEIGHT_MAX)
		_streak_rise[base + index] = _rng.randf_range(STREAK_RISE_MIN, STREAK_RISE_MAX)
		_streak_delay[base + index] = _rng.randf_range(0.0, STREAK_DELAY_MAX)
	var sparkle_base := slot * SPARKLES_PER_EVENT
	for index in range(SPARKLES_PER_EVENT):
		_sparkle_pos[sparkle_base + index] = Vector2(_rng.randf_range(-SPARKLE_SPREAD.x, SPARKLE_SPREAD.x), _rng.randf_range(-SPARKLE_SPREAD.y, SPARKLE_SPREAD.y))
		_sparkle_size[sparkle_base + index] = _rng.randf_range(SPARKLE_SIZE_MIN, SPARKLE_SIZE_MAX)
		_sparkle_phase[sparkle_base + index] = _rng.randf_range(0.0, TAU)
		_sparkle_rise[sparkle_base + index] = _rng.randf_range(20.0, 60.0)
	_play_count += 1
	return slot


func clear() -> void:
	_event_count = 0
	_next_slot = 0
	for slot in range(MAX_EVENTS):
		_event_kind[slot] = ""
		_event_start_msec[slot] = -1
		_event_anchor[slot] = Vector2.ZERO


func reset() -> void:
	clear()


func get_play_count() -> int:
	return _play_count


func event_age_sec(slot: int, now_msec: int) -> float:
	var start := int(_event_start_msec[slot])
	if start < 0:
		return -1.0
	return float(now_msec - start) / 1000.0


func is_event_live(slot: int, now_msec: int) -> bool:
	var age := event_age_sec(slot, now_msec)
	return age >= 0.0 and age < EVENT_LIFETIME_SEC


func has_visible_work(now_msec: int = Time.get_ticks_msec()) -> bool:
	for slot in range(MAX_EVENTS):
		if is_event_live(slot, now_msec):
			return true
	return false


func live_event_count(now_msec: int = Time.get_ticks_msec()) -> int:
	var count := 0
	for slot in range(MAX_EVENTS):
		if is_event_live(slot, now_msec):
			count += 1
	return count


func event_kind(slot: int) -> String:
	return _event_kind[slot]


func event_anchor(slot: int) -> Vector2:
	return _event_anchor[slot]


# 그리기(전장 좌표, 흔들림 오프셋 포함). 줄기 = 세로 그라디언트 쿼드(위 투명 → 아래 색), 잔별 = 4각 별(가로·세로 마름모 2장).
# draw_primitive 4점 쿼드(GRT-066). 프레임당 할당 없음: 점/색 배열은 재사용한다.
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _empty_uvs := PackedVector2Array()
var _last_draw_streaks := 0
var _last_draw_sparkles := 0


# canvas 는 CanvasItem(실전) 또는 draw_primitive 를 가진 기록기(씰). 정적 타입은 Object.
func draw(canvas: Object, shake_offset: Vector2 = Vector2.ZERO, now_msec: int = Time.get_ticks_msec()) -> int:
	_last_draw_streaks = 0
	_last_draw_sparkles = 0
	if canvas == null:
		return 0
	for slot in range(MAX_EVENTS):
		var age := event_age_sec(slot, now_msec)
		if age < 0.0 or age >= EVENT_LIFETIME_SEC:
			continue
		var color := color_for(_event_kind[slot])
		var anchor: Vector2 = _event_anchor[slot] + shake_offset
		var base := slot * STREAKS_PER_EVENT
		for index in range(STREAKS_PER_EVENT):
			var at := base + index
			var local := age - float(_streak_delay[at])
			if local <= 0.0:
				continue
			var span := EVENT_LIFETIME_SEC - float(_streak_delay[at])
			var progress := clampf(local / maxf(0.05, span), 0.0, 1.0)
			var fade_in := clampf(local / 0.10, 0.0, 1.0)
			var alpha := fade_in * (1.0 - smoothstep(0.55, 1.0, progress))
			if alpha <= 0.01:
				continue
			var x := anchor.x + float(_streak_x[at])
			var bottom := anchor.y + float(_streak_y[at]) - float(_streak_rise[at]) * local
			var top := bottom - float(_streak_height[at]) * (0.6 + 0.4 * fade_in)
			var half := STREAK_WIDTH * 0.5
			_quad_points[0] = Vector2(x - half, top)
			_quad_points[1] = Vector2(x + half, top)
			_quad_points[2] = Vector2(x + half, bottom)
			_quad_points[3] = Vector2(x - half, bottom)
			var head := Color(color.r, color.g, color.b, 0.0)
			var glow := Color(color.r, color.g, color.b, alpha * STREAK_GLOW_ALPHA)
			# 뒤: 넓고 흐린 발광 띠.
			var glow_half := STREAK_GLOW_WIDTH * 0.5
			_quad_points[0] = Vector2(x - glow_half, top)
			_quad_points[1] = Vector2(x + glow_half, top)
			_quad_points[2] = Vector2(x + glow_half, bottom)
			_quad_points[3] = Vector2(x - glow_half, bottom)
			_quad_colors[0] = head
			_quad_colors[1] = head
			_quad_colors[2] = glow
			_quad_colors[3] = glow
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			# 앞: 가는 밝은 심(흰빛 섞은 종류 색).
			var tail := Color(minf(1.0, color.r * 0.7 + 0.45), minf(1.0, color.g * 0.7 + 0.45), minf(1.0, color.b * 0.7 + 0.45), alpha)
			_quad_points[0] = Vector2(x - half, top)
			_quad_points[1] = Vector2(x + half, top)
			_quad_points[2] = Vector2(x + half, bottom)
			_quad_points[3] = Vector2(x - half, bottom)
			_quad_colors[2] = tail
			_quad_colors[3] = tail
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			_last_draw_streaks += 1
		var sparkle_base := slot * SPARKLES_PER_EVENT
		for index in range(SPARKLES_PER_EVENT):
			var at := sparkle_base + index
			var progress := clampf(age / EVENT_LIFETIME_SEC, 0.0, 1.0)
			var twinkle := 0.5 + 0.5 * sin(age * 14.0 + float(_sparkle_phase[at]))
			var alpha := clampf(age / 0.12, 0.0, 1.0) * (1.0 - smoothstep(0.6, 1.0, progress)) * (0.35 + 0.65 * twinkle)
			if alpha <= 0.02:
				continue
			var pos: Vector2 = anchor + _sparkle_pos[at] + Vector2(0.0, -float(_sparkle_rise[at]) * age)
			var size := float(_sparkle_size[at]) * (0.5 + 0.5 * twinkle)
			var core := Color(minf(1.0, color.r + 0.35), minf(1.0, color.g + 0.35), minf(1.0, color.b + 0.35), alpha)
			var rim := Color(color.r, color.g, color.b, 0.0)
			# 세로 마름모
			_quad_points[0] = pos + Vector2(0.0, -size)
			_quad_points[1] = pos + Vector2(size * 0.28, 0.0)
			_quad_points[2] = pos + Vector2(0.0, size)
			_quad_points[3] = pos + Vector2(-size * 0.28, 0.0)
			_quad_colors[0] = rim
			_quad_colors[1] = core
			_quad_colors[2] = rim
			_quad_colors[3] = core
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			# 가로 마름모
			_quad_points[0] = pos + Vector2(-size, 0.0)
			_quad_points[1] = pos + Vector2(0.0, -size * 0.28)
			_quad_points[2] = pos + Vector2(size, 0.0)
			_quad_points[3] = pos + Vector2(0.0, size * 0.28)
			canvas.draw_primitive(_quad_points, _quad_colors, _empty_uvs)
			_last_draw_sparkles += 1
	return _last_draw_streaks + _last_draw_sparkles


func get_last_draw_counts() -> Dictionary:
	return {"streaks": _last_draw_streaks, "sparkles": _last_draw_sparkles}
