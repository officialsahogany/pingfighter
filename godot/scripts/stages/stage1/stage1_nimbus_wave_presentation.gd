extends RefCounted

# 피드백29-7 (2026-09-18): 운폭낙하(근두운 S 더블탭 도술 착지) 구름 장막 연출.
# 예전엔 같은 크기의 구름 조각을 사각형에 균등하게 깔았다. 이제 착지점에서 양쪽으로 0.5초 동안 앞선 쪽부터 부풀어 오르며
# 퍼진다(레퍼런스: 가운데가 두텁고 끝으로 갈수록 작아지며 끝은 위로 말린다). 뒤 겹(크고 옅은 푸른 구름)과 앞 겹(작고 밝은 구름),
# 끝의 소용돌이 조각으로 풍성하게 읽히고, 표시 알파는 상태가 주는 시계로 서서히 사라진다.
# 배치·흔들림·회전은 전부 결정적 해시(전역/게임플레이 RNG 무접촉)다. 조각은 4점 텍스처 쿼드(draw_primitive, GRT-066)로 그린다.
# 코덱스 리뷰 P2(2026-09-18): 조각 간격·크기 비율·부풀기 곡선은 smasher_nimbus_wave_geometry 가 단일 소유한다. 상태의 판정 사각도
# 같은 기하로 "보이는 구름의 바깥 끝" 을 계산하므로 표시와 판정이 같은 확장 기준을 쓴다(그려진 조각 밖의 공은 맞지 않는다).
# 코덱스 리뷰 P2(2026-09-19): 조각 배치(흔들림·말림·상승·표류 포함)도 기하 모듈의 puff_placement 하나가 주고, 상태의 판정은
# 앞 겹 조각마다의 2D 내접 사각 목록이라 끝 조각 아래 빈 공간(높이 방향)도 맞지 않는다.
# 사용자 2026-09-25 "공이 닿은 부분만 구름이 흩어지면서 없어지게": wave.consumed(puff_key → Vector2(흩어진 장막 나이 ms, 충돌 x 오프셋))
# 에 든 조각은 제자리에 그리지 않고, scatter_msec 동안 작은 조각 셋으로 갈라져 충돌 지점 반대편·위로 날아가며 옅어진다.
# 판정은 상태가 같은 consumed 로 이미 뺐다(표시 = 판정). 흩어지는 조각은 맨 나중에 그려 쿼드 상한에서 먼저 잘린다.

const WaveGeometry := preload("res://scripts/characters/smasher_nimbus_wave_geometry.gd")
const PUFF_SPACING_PX := WaveGeometry.PUFF_SPACING_PX
const GROW_SECONDS := WaveGeometry.GROW_SECONDS
const CENTER_SIZE_RATIO := WaveGeometry.CENTER_SIZE_RATIO
const TIP_SIZE_RATIO := WaveGeometry.TIP_SIZE_RATIO
const PUFF_WIDTH_RATIO := WaveGeometry.PUFF_WIDTH_RATIO
const PUFF_HEIGHT_RATIO := WaveGeometry.PUFF_HEIGHT_RATIO
const TIP_CURL_LIFT_PX := WaveGeometry.TIP_CURL_LIFT_PX
const TIP_CURL_START := WaveGeometry.TIP_CURL_START
const JITTER_PX := WaveGeometry.JITTER_PX
const JITTER_DEG := WaveGeometry.JITTER_DEG
const DRIFT_OUT_PX_PER_SECOND := WaveGeometry.DRIFT_OUT_PX_PER_SECOND
const RISE_PX_PER_SECOND := WaveGeometry.RISE_PX_PER_SECOND
const FADE_SHRINK := WaveGeometry.FADE_SHRINK
const WISP_SIZE_RATIO := 0.45
const WISP_LIFT_PX := [18.0, 34.0]
# 앞·뒤 겹 50 + 소용돌이 4 + 흩어지는 조각(소비 조각마다 SCATTER_SHARDS). 한 번에 여러 곳이 흩어져도 본 장막이 잘리지 않는 여유.
const MAX_QUADS := 110
const SCATTER_SHARDS := 3
const SCATTER_SHARD_SIZE_RATIO := 0.55
const SCATTER_SHARD_GROW := 0.45
const SCATTER_TRAVEL_PX := 46.0
const SCATTER_RISE_PX := 30.0
const SCATTER_SPIN_DEG := 50.0
const BACK_LAYER := {"back": true, "alpha": 0.5, "tint": Color(0.80, 0.90, 1.0)}
const FRONT_LAYER := {"back": false, "alpha": 0.95, "tint": Color(0.92, 0.97, 1.0)}

var _points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
# 같은 소용돌이 무늬가 줄지어 반복되지 않게 홀수 조각은 좌우를 뒤집는다(UV 만 바꾼다 — 음수 폭 트랩 회피).
var _uvs_flipped := PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)])


# wave: {"full_rect": 완전히 퍼진 사각, "center_x": 착지 중심 x, "age_msec": 생성 후 경과, "spread_msec": 퍼지는 시간,
#        "alpha": 상태가 준 표시 알파(0..1, 페이드)}. 반환 = 그릴 조각 목록(뒤 겹부터). 조각: center, size, rotation, color.
# 조각 배치는 전부 WaveGeometry.puff_placement 가 준다(상태의 판정 조각과 같은 값) — 여기서는 겹 색·소용돌이만 더한다.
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
	var base := Vector2(center_x, full_rect.position.y + base_height * WaveGeometry.BASE_Y_RATIO)
	var count_side := WaveGeometry.count_side(half_reach)
	var consumed_value: Variant = wave.get("consumed", {})
	var consumed: Dictionary = consumed_value if consumed_value is Dictionary else {}
	for layer: Dictionary in [BACK_LAYER, FRONT_LAYER]:
		var back_layer := bool(layer["back"])
		var layer_alpha := float(layer["alpha"]) * fade
		var tint: Color = layer["tint"]
		for side: int in [-1, 1]:
			for index: int in range(count_side + 1):
				if side < 0 and index == 0:
					continue
				if consumed.has(WaveGeometry.puff_key(index, side, back_layer)):
					continue
				var placement := WaveGeometry.puff_placement(index, side, age, half_reach, spread_seconds, fade, base_height, back_layer)
				if placement.is_empty():
					continue
				var growth := float(placement["growth"])
				var swell := float(placement["swell"])
				var center: Vector2 = base + Vector2(placement["offset"])
				var size: Vector2 = placement["size"]
				var rotation := float(placement["rotation"])
				var flipped := WaveGeometry.puff_flipped(index, side)
				puffs.append({"center": center, "size": size, "rotation": rotation, "color": Color(tint.r, tint.g, tint.b, layer_alpha * swell), "flip": flipped})
				# 끝 조각 위로 말려 오르는 소용돌이 두 점(앞 겹만).
				if not back_layer and index == count_side and growth > 0.6:
					var wisp_grow := clampf((growth - 0.6) / 0.4, 0.0, 1.0)
					for wisp_index in range(WISP_LIFT_PX.size()):
						var wisp_lift := float(WISP_LIFT_PX[wisp_index]) * wisp_grow
						var wisp_size := size * WISP_SIZE_RATIO * (1.0 - 0.25 * float(wisp_index))
						puffs.append({"center": Vector2(center.x + float(side) * 6.0 * float(wisp_index + 1), center.y - wisp_lift), "size": wisp_size,
							"rotation": rotation * 2.0 + deg_to_rad(float(side) * 25.0 * float(wisp_index + 1)), "color": Color(tint.r, tint.g, tint.b, layer_alpha * wisp_grow * 0.85), "flip": side < 0, "wisp": true})
				if puffs.size() >= MAX_QUADS:
					return puffs
	if not consumed.is_empty():
		_append_scatter_shards(puffs, consumed, wave, base, age, half_reach, spread_seconds, fade, base_height)
	return puffs


# 흩어진 조각: 흩어진 순간의 자리·크기(그때 보였던 조각만)에서 작은 조각 SCATTER_SHARDS 개로 갈라져 충돌 지점 반대편·위로 퍼지며
# 부풀고 옅어진다. 방향·회전은 조각 키 해시(결정적, RNG 무접촉).
static func _append_scatter_shards(puffs: Array[Dictionary], consumed: Dictionary, wave: Dictionary, base: Vector2, age: float, half_reach: float, spread_seconds: float, fade: float, base_height: float) -> void:
	var scatter_msec := maxf(1.0, float(wave.get("scatter_msec", 420)))
	for key_value: Variant in consumed:
		var key := int(key_value)
		var mark_value: Variant = consumed[key_value]
		if not (mark_value is Vector2):
			continue
		var mark: Vector2 = mark_value
		var t := (age * 1000.0 - mark.x) / scatter_msec
		if t < 0.0 or t >= 1.0:
			continue
		var index := WaveGeometry.key_index(key)
		var side := WaveGeometry.key_side(key)
		var back_layer := WaveGeometry.key_is_back(key)
		var placement := WaveGeometry.puff_placement(index, side, mark.x / 1000.0, half_reach, spread_seconds, fade, base_height, back_layer)
		if placement.is_empty() or float(placement["swell"]) < WaveGeometry.VISIBLE_SWELL:
			continue
		var layer: Dictionary = BACK_LAYER if back_layer else FRONT_LAYER
		var tint: Color = layer["tint"]
		var center: Vector2 = base + Vector2(placement["offset"])
		var away := signf(center.x - (base.x + mark.y))
		if away == 0.0:
			away = float(side)
		var ease_out := 1.0 - pow(1.0 - t, 2.0)
		var shard_alpha := float(layer["alpha"]) * fade * float(placement["swell"]) * pow(1.0 - t, 1.6)
		var shard_size: Vector2 = Vector2(placement["size"]) * SCATTER_SHARD_SIZE_RATIO * (1.0 + SCATTER_SHARD_GROW * ease_out)
		for shard in range(SCATTER_SHARDS):
			if puffs.size() >= MAX_QUADS:
				return
			var jitter := WaveGeometry.puff_jitter(index + shard * 17, side, back_layer)
			# 조각 셋: 바깥쪽 비스듬히 위, 바로 위, 안쪽 위(조금). 각자 흔들림만큼 비틀어 똑같은 부채꼴이 반복되지 않게 한다.
			var spread_dir := Vector2(away * (1.0 - 0.8 * float(shard)) + jitter.x / WaveGeometry.JITTER_PX * 0.3, -1.0 - 0.25 * float(shard % 2)).normalized()
			var travel := spread_dir * SCATTER_TRAVEL_PX * ease_out + Vector2(0.0, -SCATTER_RISE_PX * ease_out * 0.5)
			var rotation := float(placement["rotation"]) + deg_to_rad(jitter.z / WaveGeometry.JITTER_DEG * SCATTER_SPIN_DEG) * t
			puffs.append({"center": center + travel, "size": shard_size * (1.0 - 0.15 * float(shard)), "rotation": rotation,
				"color": Color(tint.r, tint.g, tint.b, shard_alpha), "flip": (shard + index) % 2 == 1, "scatter": true})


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
