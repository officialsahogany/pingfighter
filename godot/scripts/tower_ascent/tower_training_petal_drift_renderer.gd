extends RefCounted

# 수련장 홍매화 꽃잎 드리프트 (2026-09-21 도장 무드 업그레이드).
#
# 승리 진달래 꽃잎 아틀라스를 그대로 재사용해 화면 양쪽 레터박스 여백을 따라
# 천천히 떨어지는 꽃잎 쿼드를 그린다. 계약:
#   - 표현 전용 시계(벽시계 초)만 소비한다. 게임플레이 RNG 는 건드리지 않는다.
#   - 배치·속도·크기는 인덱스 해시로 고정된 결정론 레인이다. 같은 (index, time)
#     은 항상 같은 상태를 낸다(씰이 위치를 직접 단언할 수 있다).
#   - 레인 x 는 콘텐츠 밖 레터박스 띠(content_offset.x)에 산다. 여백이 없는
#     1:1 창에서는 화면 폭 12% 의 좁은 가장자리 띠로 줄어든다.
#   - 즉시 모드 `_draw` 안에서 프레임당 최대 PETAL_COUNT 개의 `draw_primitive`
#     텍스처 쿼드만 낸다(GRT-066). 정적 HUD LOD 에서는 줄어든 개수로 계속 그린다
#     (UI-004). draw 경로는 멤버 샘플 슬롯만 덮어써 할당이 없고, 딕셔너리를 내는
#     `petal_state()` 는 씰 전용이다.

const AzaleaPetals := preload(
	"res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd"
)

const PETAL_COUNT := 14
const STATIC_LOD_PETAL_COUNT := 6
const MIN_SIDE_BAND_RATIO := 0.12
const SIDE_BAND_CONTENT_BLEED := 30.0
const FALL_SPEED_MIN := 16.0
const FALL_SPEED_MAX := 32.0
const SWAY_AMP_MIN := 10.0
const SWAY_AMP_MAX := 26.0
const SWAY_FREQ_MIN := 0.32
const SWAY_FREQ_MAX := 0.68
const SPIN_SPEED_MIN := 0.22
const SPIN_SPEED_MAX := 0.62
const SIZE_MIN := 13.0
const SIZE_MAX := 24.0
const ALPHA_MIN := 0.62
const ALPHA_MAX := 0.92
const EDGE_MARGIN := 40.0
const EDGE_FADE := 56.0
const PETAL_TINT := Color(1.0, 0.94, 0.96, 1.0)
const BACK_TINT := Color(0.86, 0.74, 0.80, 1.0)

var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _sample_center := Vector2.ZERO
var _sample_half := Vector2.ONE
var _sample_rotation := 0.0
var _sample_alpha := 0.0
var _sample_cell := 0
var _sample_back := false
var last_draw_count := 0


static func prewarm() -> bool:
	return AzaleaPetals.prewarm_assets()


static func is_ready() -> bool:
	return AzaleaPetals.get_atlas_texture() != null


static func petal_count_for_lod(reduced_lod: bool) -> int:
	return STATIC_LOD_PETAL_COUNT if reduced_lod else PETAL_COUNT


static func _hash01(index: int, salt: int) -> float:
	var h: int = (index * 374761393 + salt * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


static func side_band_width(view_size: Vector2, content_offset_x: float, content_scale: float) -> float:
	return maxf(
		view_size.x * MIN_SIDE_BAND_RATIO,
		maxf(0.0, content_offset_x) + SIDE_BAND_CONTENT_BLEED * content_scale
	)


func _sample_petal(
	index: int,
	time_sec: float,
	view_size: Vector2,
	content_offset_x: float,
	content_scale: float
) -> void:
	var safe_scale := maxf(0.001, content_scale)
	var band := side_band_width(view_size, content_offset_x, safe_scale)
	var left_side := index % 2 == 0
	var lane_t := _hash01(index, 1)
	var lane_x := lane_t * band if left_side else view_size.x - lane_t * band
	var speed := lerpf(FALL_SPEED_MIN, FALL_SPEED_MAX, _hash01(index, 2)) * safe_scale
	var sway_amp := lerpf(SWAY_AMP_MIN, SWAY_AMP_MAX, _hash01(index, 3)) * safe_scale
	var sway_freq := lerpf(SWAY_FREQ_MIN, SWAY_FREQ_MAX, _hash01(index, 4))
	var spin_dir := 1.0 if _hash01(index, 6) < 0.5 else -1.0
	var spin := lerpf(SPIN_SPEED_MIN, SPIN_SPEED_MAX, _hash01(index, 5)) * spin_dir
	var size := lerpf(SIZE_MIN, SIZE_MAX, _hash01(index, 7)) * safe_scale
	var phase := _hash01(index, 8) * TAU
	var alpha := lerpf(ALPHA_MIN, ALPHA_MAX, _hash01(index, 9))
	var margin := EDGE_MARGIN * safe_scale
	var span := view_size.y + margin * 2.0
	var travel := fposmod(_hash01(index, 11) * span + time_sec * speed, span)
	var edge_fade := clampf(
		minf(travel, span - travel) / maxf(1.0, EDGE_FADE * safe_scale),
		0.0,
		1.0
	)
	_sample_center = Vector2(
		lane_x + sin(time_sec * sway_freq * TAU + phase) * sway_amp,
		travel - margin
	)
	_sample_half = Vector2(size, size * 0.62)
	_sample_rotation = phase + time_sec * spin
	_sample_alpha = alpha * edge_fade
	_sample_cell = int(_hash01(index, 10) * 8.0) % 8
	_sample_back = _hash01(index, 12) < 0.4


# 씰 전용 스냅샷(딕셔너리 할당). 프레임 draw 경로는 부르지 않는다.
func petal_state(
	index: int,
	time_sec: float,
	view_size: Vector2,
	content_offset_x: float,
	content_scale: float
) -> Dictionary:
	_sample_petal(index, time_sec, view_size, content_offset_x, content_scale)
	return {
		"index": index,
		"left_side": index % 2 == 0,
		"center": _sample_center,
		"half": _sample_half,
		"rotation": _sample_rotation,
		"alpha": _sample_alpha,
		"cell": _sample_cell,
		"back": _sample_back,
		"band": side_band_width(view_size, content_offset_x, maxf(0.001, content_scale)),
	}


func draw(
	canvas: CanvasItem,
	view_size: Vector2,
	content_offset_x: float,
	content_scale: float,
	time_sec: float,
	reduced_lod: bool = false
) -> int:
	last_draw_count = 0
	var texture: Texture2D = AzaleaPetals.get_atlas_texture()
	if canvas == null or texture == null or view_size.x <= 0.0 or view_size.y <= 0.0:
		return 0
	var count := petal_count_for_lod(reduced_lod)
	for index in range(count):
		_sample_petal(index, time_sec, view_size, content_offset_x, content_scale)
		if _sample_alpha <= 0.004:
			continue
		var cos_r := cos(_sample_rotation)
		var sin_r := sin(_sample_rotation)
		var axis_x := Vector2(cos_r, sin_r) * _sample_half.x
		var axis_y := Vector2(-sin_r, cos_r) * _sample_half.y
		_points[0] = _sample_center - axis_x - axis_y
		_points[1] = _sample_center + axis_x - axis_y
		_points[2] = _sample_center + axis_x + axis_y
		_points[3] = _sample_center - axis_x + axis_y
		var tint := BACK_TINT if _sample_back else PETAL_TINT
		var color := Color(tint.r, tint.g, tint.b, _sample_alpha)
		_colors[0] = color
		_colors[1] = color
		_colors[2] = color
		_colors[3] = color
		canvas.draw_primitive(
			_points,
			_colors,
			AzaleaPetals.get_cell_uv(_sample_cell),
			texture
		)
		last_draw_count += 1
	return last_draw_count
