extends RefCounted

# 피드백29-7 (2026-09-18): 운폭낙하(근두운 S 더블탭 도술 착지) 구름 장막 연출.
# 예전엔 같은 크기의 구름 조각을 사각형에 균등하게 깔았다. 이제 착지점에서 양쪽으로 0.5초 동안 앞선 쪽부터 부풀어 오르며
# 퍼진다(레퍼런스: 가운데가 두텁고 끝으로 갈수록 작아지며 끝은 위로 말린다). 뒤 겹(크고 옅은 푸른 구름)과 앞 겹(작고 밝은 구름),
# 끝의 소용돌이 조각으로 풍성하게 읽히고, 표시 알파는 상태가 주는 시계로 서서히 사라진다.
# 배치·흔들림·회전은 전부 결정적 해시(전역/게임플레이 RNG 무접촉)다. 조각은 4점 텍스처 쿼드(draw_primitive, GRT-066)로 그린다.
# 코덱스 리뷰 P2(2026-09-18): 조각 간격·크기 비율·부풀기 곡선은 smasher_nimbus_wave_geometry 가 단일 소유한다. 상태의 판정 사각도
# 같은 기하로 "보이는 구름의 바깥 끝" 을 계산하므로 표시와 판정이 같은 확장 기준을 쓴다(그려진 조각 밖의 공은 맞지 않는다).

const WaveGeometry := preload("res://scripts/characters/smasher_nimbus_wave_geometry.gd")
const PUFF_SPACING_PX := WaveGeometry.PUFF_SPACING_PX
const GROW_SECONDS := WaveGeometry.GROW_SECONDS
const CENTER_SIZE_RATIO := WaveGeometry.CENTER_SIZE_RATIO
const TIP_SIZE_RATIO := WaveGeometry.TIP_SIZE_RATIO
const PUFF_WIDTH_RATIO := WaveGeometry.PUFF_WIDTH_RATIO
const PUFF_HEIGHT_RATIO := 1.25
const TIP_CURL_LIFT_PX := 22.0
const TIP_CURL_START := 0.7
const JITTER_PX := 5.0
const JITTER_DEG := 14.0
const DRIFT_OUT_PX_PER_SECOND := 6.0
const RISE_PX_PER_SECOND := 4.0
const FADE_SHRINK := WaveGeometry.FADE_SHRINK
const WISP_SIZE_RATIO := 0.45
const WISP_LIFT_PX := [18.0, 34.0]
const MAX_QUADS := 72
const BACK_LAYER := {"scale": 1.5, "alpha": 0.5, "tint": Color(0.80, 0.90, 1.0)}
const FRONT_LAYER := {"scale": 1.0, "alpha": 0.95, "tint": Color(0.92, 0.97, 1.0)}

var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
# 같은 소용돌이 무늬가 줄지어 반복되지 않게 홀수 조각은 좌우를 뒤집는다(UV 만 바꾼다 — 음수 폭 트랩 회피).
var _uvs_flipped := PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)])


# wave: {"full_rect": 완전히 퍼진 사각, "center_x": 착지 중심 x, "age_msec": 생성 후 경과, "spread_msec": 퍼지는 시간,
#        "alpha": 상태가 준 표시 알파(0..1, 페이드)}. 반환 = 그릴 조각 목록(뒤 겹부터). 조각: center, size, rotation, color.
static func build_puffs(wave: Dictionary) -> Array[Dictionary]:
	var puffs: Array[Dictionary] = []
	var full_rect: Rect2 = wave.get("full_rect", wave.get("rect", Rect2()))
	if not full_rect.has_area():
		return puffs
	var fade := clampf(float(wave.get("alpha", 0.0)), 0.0, 1.0)
	if fade <= 0.0:
		return puffs
	var center_x := float(wave.get("center_x", full_rect.get_center().x))
	var age := maxf(0.0, float(wave.get("age_msec", 0))) / 1000.0
	var spread_seconds := maxf(0.05, float(wave.get("spread_msec", 500)) / 1000.0)
	var half_reach := maxf(1.0, full_rect.size.x * 0.5)
	var base_height := full_rect.size.y
	var base_y := full_rect.position.y + base_height * 0.55
	var count_side := WaveGeometry.count_side(half_reach)
	var shrink := WaveGeometry.fade_shrink(fade)
	for layer: Dictionary in [BACK_LAYER, FRONT_LAYER]:
		var layer_scale := float(layer["scale"])
		var layer_alpha := float(layer["alpha"]) * fade
		var tint: Color = layer["tint"]
		for side: float in [-1.0, 1.0]:
			for index: int in range(count_side + 1):
				if side < 0.0 and index == 0:
					continue
				var distance := WaveGeometry.puff_distance(index)
				var reach_ratio := WaveGeometry.reach_ratio(distance, half_reach)
				# 앞선(선형)이 닿은 뒤 GROW_SECONDS 동안 부풀어 오른다(뒤로 살짝 넘쳤다 돌아오는 탄성). 판정 사각과 같은 기하.
				var growth := WaveGeometry.growth(age, reach_ratio, spread_seconds)
				if growth <= 0.0:
					continue
				var swell := WaveGeometry.swell(growth)
				var size_ratio := WaveGeometry.size_ratio(reach_ratio)
				var jitter := _jitter(index, int(side), layer_scale > 1.0)
				var curl := TIP_CURL_LIFT_PX * smoothstep(TIP_CURL_START, 1.0, reach_ratio)
				var lift := curl + jitter.y + RISE_PX_PER_SECOND * age + (base_height * 0.1 if layer_scale > 1.0 else 0.0)
				# 뒤 겹은 앞 겹 조각 사이에 반 칸 어긋나게 깔려 빈틈을 메운다.
				var stagger := PUFF_SPACING_PX * 0.5 if layer_scale > 1.0 and index > 0 else 0.0
				var x := center_x + side * (distance + stagger + DRIFT_OUT_PX_PER_SECOND * age * reach_ratio) + jitter.x
				var size := Vector2(PUFF_SPACING_PX * PUFF_WIDTH_RATIO, base_height * PUFF_HEIGHT_RATIO) * size_ratio * layer_scale * swell * shrink
				var flipped := (index + (1 if side < 0.0 else 0)) % 2 == 1
				puffs.append({"center": Vector2(x, base_y - lift), "size": size, "rotation": deg_to_rad(jitter.z), "color": Color(tint.r, tint.g, tint.b, layer_alpha * swell), "flip": flipped})
				# 끝 조각 위로 말려 오르는 소용돌이 두 점(앞 겹만).
				if layer_scale <= 1.0 and index == count_side and growth > 0.6:
					var wisp_grow := clampf((growth - 0.6) / 0.4, 0.0, 1.0)
					for wisp_index in range(WISP_LIFT_PX.size()):
						var wisp_lift := float(WISP_LIFT_PX[wisp_index]) * wisp_grow
						var wisp_size := size * WISP_SIZE_RATIO * (1.0 - 0.25 * float(wisp_index))
						puffs.append({"center": Vector2(x + side * 6.0 * float(wisp_index + 1), base_y - lift - wisp_lift), "size": wisp_size,
							"rotation": deg_to_rad(jitter.z * 2.0 + side * 25.0 * float(wisp_index + 1)), "color": Color(tint.r, tint.g, tint.b, layer_alpha * wisp_grow * 0.85), "flip": side < 0.0, "wisp": true})
				if puffs.size() >= MAX_QUADS:
					return puffs
	return puffs


func draw(canvas: CanvasItem, texture: Texture2D, wave: Dictionary, shake_offset: Vector2) -> int:
	if canvas == null or texture == null:
		return 0
	var puffs := build_puffs(wave)
	for puff in puffs:
		_draw_quad(canvas, texture, Vector2(puff["center"]) + shake_offset, Vector2(puff["size"]), float(puff["rotation"]), Color(puff["color"]), bool(puff.get("flip", false)))
	return puffs.size()


func _draw_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color, flipped: bool = false) -> void:
	var half: Vector2 = size * 0.5
	var cos_r: float = cos(rotation)
	var sin_r: float = sin(rotation)
	var right := Vector2(cos_r, sin_r) * half.x
	var down := Vector2(-sin_r, cos_r) * half.y
	_points[0] = center - right - down
	_points[1] = center + right - down
	_points[2] = center + right + down
	_points[3] = center - right + down
	for index in range(4):
		_colors[index] = color
	canvas.draw_primitive(_points, _colors, _uvs_flipped if flipped else _uvs, texture)


# (dx px, dy px, 회전 deg). 같은 (index, side, layer) 는 항상 같은 값이고 RNG 를 건드리지 않는다.
static func _jitter(index: int, side: int, back_layer: bool) -> Vector3:
	var salt := (index & 0xFF) * 73856093 ^ ((side + 3) * 19349663) ^ ((2 if back_layer else 1) * 83492791)
	return Vector3(
		(_unit(salt, 1) * 2.0 - 1.0) * JITTER_PX,
		(_unit(salt, 2) * 2.0 - 1.0) * JITTER_PX,
		(_unit(salt, 3) * 2.0 - 1.0) * JITTER_DEG
	)


static func _unit(salt: int, channel: int) -> float:
	var mixed: int = (salt ^ (channel * 0x27D4EB2F)) & 0x7FFFFFFF
	mixed ^= mixed >> 13
	mixed = (mixed * 0x5BD1E995) & 0x7FFFFFFF
	mixed ^= mixed >> 15
	return float(mixed & 0xFFFF) / 65535.0
