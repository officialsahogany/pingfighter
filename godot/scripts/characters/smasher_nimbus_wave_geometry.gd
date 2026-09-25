extends RefCounted

# 피드백29-7 코덱스 리뷰 P2(2026-09-18): 운폭낙하 구름 장막의 "표시" 와 "판정" 이 같은 확장 기준을 쓴다.
# 조각 배치(간격·크기 비율·흔들림·말림·상승·표류)와 앞선 뒤 부풀기(성장 곡선)를 여기서 한 번만 정의하고,
#  - 표현기(stage1_nimbus_wave_presentation)는 puff_placement 로 조각을 그리고,
#  - 상태(smasher_nimbus_ride_state)는 같은 배치에서 hit_segments 로 "지금 보이는 앞 겹 조각" 마다 판정 조각을 만든다.
# 코덱스 리뷰 P2(2026-09-19): 판정이 x 범위만 표시를 따르고 높이는 바닥 사각(패들 높이) 고정이라, 끝 조각(위로 말리고 작음)
# 아래 빈 공간의 공이 맞았다. 이제 판정은 조각별 2D 내접 사각의 목록이다(판정 ⊆ 그려진 앞 겹 조각 합집합).
# 코덱스 리뷰 P3(2026-09-19): "0.5초 안에 전체 범위" — 앞선이 (spread − GROW) 동안 끝까지 달리고 닿은 조각이 GROW 동안 부풀어,
# 끝 조각도 spread(0.5초)에 다 부푼다(예전엔 앞선 0.5초 뒤 0.25초를 더 기다렸다).
# 코덱스 재리뷰 P2(2026-09-19): 조각 쿼드 전체가 아니라 구름 PNG 의 불투명 실루엣 안에서만 판정한다 — 텍스처의 투명 여백(초승달
# 파도의 오른쪽 아래)에 있던 공이 맞았다. PUFF_OPAQUE_UV_RECTS 는 오프라인 실측 상수(매 프레임 이미지 알파를 읽지 않는다).
# 사용자 2026-09-25 "공이 닿은 부분만 구름이 흩어지면서 없어지게", "완전히 사라지지 않는 한 계속 반사": 조각마다 고정 키(puff_key)가
# 있고, 공이 닿으면 그 조각 둘레(consume_keys_near)의 앞·뒤 겹 조각만 소비된다. 소비된 조각은 판정(hit_segments)과 표시에서 빠진다.
# 순수 함수만 있다(RNG·시계 무접촉).

const PUFF_SPACING_PX := 34.0
const GROW_SECONDS := 0.2
const CENTER_SIZE_RATIO := 1.35
const TIP_SIZE_RATIO := 0.55
const PUFF_WIDTH_RATIO := 1.9
const PUFF_HEIGHT_RATIO := 1.25
# 조각 중심의 기준선 = 바닥 y + 패들 높이 × 이 비율.
const BASE_Y_RATIO := 0.55
const TIP_CURL_LIFT_PX := 22.0
const TIP_CURL_START := 0.7
const JITTER_PX := 5.0
const JITTER_DEG := 14.0
const DRIFT_OUT_PX_PER_SECOND := 6.0
const RISE_PX_PER_SECOND := 4.0
const BACK_LAYER_SCALE := 1.5
const BACK_LAYER_EXTRA_LIFT_RATIO := 0.1
# 조각이 이만큼 부풀어야 "보인다" 고 친다(판정용). 이보다 작은 조각은 알파도 낮아 안개에 가깝다.
const VISIBLE_SWELL := 0.35
# 판정 조각을 실루엣 사각에서 안쪽으로 물리는 여유(부동소수). 검출기 hitbox_padding(5px)은 조각 항목이 hitbox_padding=0 으로 끄므로
# 여기서 더 물리지 않는다(끝 조각의 실루엣 몸통은 10px 남짓이라 6px 을 물리면 판정이 사라져 도달 거리가 무너진다).
const HIT_EDGE_MARGIN_PX := 1.0
const FADE_SHRINK := 0.15
# 구름 텍스처(assets/sprites/skills/smasher_wheel_vfx/pungun_cloud_puff.png, 256×256)에서 alpha ≥ PUFF_OPAQUE_ALPHA_MIN 인
# 텍셀만으로 채워지는 내접 사각 두 개(UV 0..1, 몸통 + 오른쪽 아래 꼬리; 실루엣의 57%). 그림이 바뀌면 씰이 실제 PNG 로 다시 잰다.
const PUFF_OPAQUE_ALPHA_MIN := 0.25
const PUFF_OPAQUE_UV_RECTS: Array[Rect2] = [
	Rect2(0.1289, 0.2617, 0.2969, 0.3906),
	Rect2(0.4258, 0.5859, 0.2109, 0.1602),
]
# 공이 닿으면 흩어지는 반경 = 맞은 조각 폭 × 이 비율, 최소 조각 간격 한 칸. 조각끼리 크게 겹치므로 한 조각만 빼면 이웃이 자리를 덮어
# 구멍이 안 보인다 → 맞은 조각과 반경 안 이웃(보통 앞 겹 3조각)이 함께 흩어진다. 뒤 겹은 반 칸 어긋나 깔리므로 반 칸을 더 본다.
const CONSUME_RADIUS_WIDTH_RATIO := 0.5
const CONSUME_MIN_RADIUS_PX := PUFF_SPACING_PX
const CONSUME_BACK_EXTRA_PX := PUFF_SPACING_PX * 0.5


# 조각 고정 키(판정 항목 id·소비 표식 공용). 판정 목록 순서는 퍼지면서 바뀌어도 같은 (index, side, layer) 는 같은 키다.
static func puff_key(index: int, side: int, back_layer: bool = false) -> int:
	return (index << 2) | (1 if side < 0 else 0) | (2 if back_layer else 0)


static func key_index(key: int) -> int:
	return key >> 2


static func key_side(key: int) -> int:
	return -1 if (key & 1) == 1 else 1


static func key_is_back(key: int) -> bool:
	return (key & 2) == 2


# 앞 겹 조각 수(착지 중심 1 + 양쪽). 전부 소비되면 장막이 다 흩어진 것이다.
static func front_puff_count(half_reach: float) -> int:
	return count_side(half_reach) * 2 + 1


# 조각 중심의 x 오프셋(착지 중심 기준). 부풀기와 무관하므로 아직 안 부푼 조각의 자리도 안다.
static func puff_offset_x(index: int, side: int, age_sec: float, half_reach: float, back_layer: bool) -> float:
	var distance := puff_distance(index)
	var ratio := reach_ratio(distance, half_reach)
	var stagger := PUFF_SPACING_PX * 0.5 if back_layer and index > 0 else 0.0
	return float(side) * (distance + stagger + DRIFT_OUT_PX_PER_SECOND * age_sec * ratio) + puff_jitter(index, side, back_layer).x


# 공이 앞 겹 조각 hit_key 에 닿았을 때 흩어질 조각 키들(맞은 조각 + 반경 안의 앞·뒤 겹 조각, 아직 안 부푼 자리 포함 — 나중에 부풀어
# 구멍을 메우지 않게). impact_offset_x 는 착지 중심 기준 충돌 x. 맞은 조각이 아직 안 보이면(판정도 없었다) 빈 목록.
static func consume_keys_near(hit_key: int, impact_offset_x: float, age_sec: float, half_reach: float, spread_sec: float, fade: float, base_height: float) -> Array[int]:
	var keys: Array[int] = []
	var hit_index := key_index(hit_key)
	var hit_side := key_side(hit_key)
	if hit_key < 0 or key_is_back(hit_key) or hit_index > count_side(half_reach) or (hit_side < 0 and hit_index == 0):
		return keys
	var hit := puff_placement(hit_index, hit_side, age_sec, half_reach, spread_sec, fade, base_height, false)
	if hit.is_empty():
		return keys
	var radius := maxf(CONSUME_MIN_RADIUS_PX, Vector2(hit["size"]).x * CONSUME_RADIUS_WIDTH_RATIO)
	keys.append(hit_key)
	for back_layer: bool in [false, true]:
		var layer_radius := radius + (CONSUME_BACK_EXTRA_PX if back_layer else 0.0)
		for side: int in [1, -1]:
			for index in range(count_side(half_reach) + 1):
				if side < 0 and index == 0:
					continue
				var key := puff_key(index, side, back_layer)
				if key == hit_key:
					continue
				if absf(puff_offset_x(index, side, age_sec, half_reach, back_layer) - impact_offset_x) <= layer_radius:
					keys.append(key)
	return keys


static func count_side(half_reach: float) -> int:
	return int(ceilf(maxf(1.0, half_reach) / PUFF_SPACING_PX))


static func puff_distance(index: int) -> float:
	return float(index) * PUFF_SPACING_PX


static func reach_ratio(distance: float, half_reach: float) -> float:
	return clampf(distance / maxf(1.0, half_reach), 0.0, 1.0)


# 앞선이 착지점에서 끝까지 달리는 시간. 끝 조각이 spread 에 다 부풀도록 GROW 만큼 앞당긴다.
static func front_seconds(spread_sec: float) -> float:
	return maxf(0.05, spread_sec - GROW_SECONDS)


# 앞선(선형: half_reach × age/front)이 조각에 닿은 뒤 GROW_SECONDS 동안 0→1.
static func growth(age_sec: float, ratio: float, spread_sec: float) -> float:
	return clampf((age_sec - ratio * front_seconds(spread_sec)) / GROW_SECONDS, 0.0, 1.0)


# 뒤로 살짝 넘쳤다 돌아오는 탄성 부풀기(1 에서 다시 1).
static func swell(growth_value: float) -> float:
	var g := clampf(growth_value, 0.0, 1.0)
	if g <= 0.0:
		return 0.0
	return (1.0 - pow(1.0 - g, 3.0)) * (1.0 + 0.15 * sin(g * PI))


static func size_ratio(ratio: float) -> float:
	return lerpf(CENTER_SIZE_RATIO, TIP_SIZE_RATIO, pow(clampf(ratio, 0.0, 1.0), 1.2))


static func fade_shrink(fade: float) -> float:
	return 1.0 - FADE_SHRINK * (1.0 - clampf(fade, 0.0, 1.0))


# (dx px, dy px, 회전 deg). 같은 (index, side, layer) 는 항상 같은 값이고 RNG 를 건드리지 않는다.
static func puff_jitter(index: int, side: int, back_layer: bool) -> Vector3:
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


# 조각 하나의 배치(표시 = 판정). offset 은 기준점(착지 중심 x, floor_y + base_height × BASE_Y_RATIO) 기준.
# 반환 {} = 앞선이 아직 닿지 않아 그리지 않는다. 키: offset, size, rotation(rad), growth, swell, ratio.
static func puff_placement(index: int, side: int, age_sec: float, half_reach: float, spread_sec: float, fade: float, base_height: float, back_layer: bool) -> Dictionary:
	var distance := puff_distance(index)
	var ratio := reach_ratio(distance, half_reach)
	var growth_value := growth(age_sec, ratio, spread_sec)
	if growth_value <= 0.0:
		return {}
	var swell_value := swell(growth_value)
	var jitter := puff_jitter(index, side, back_layer)
	var curl := TIP_CURL_LIFT_PX * smoothstep(TIP_CURL_START, 1.0, ratio)
	var lift := curl + jitter.y + RISE_PX_PER_SECOND * age_sec + (base_height * BACK_LAYER_EXTRA_LIFT_RATIO if back_layer else 0.0)
	# 뒤 겹은 앞 겹 조각 사이에 반 칸 어긋나게 깔려 빈틈을 메운다(puff_offset_x 가 x 를 단일 소유 — 소비 반경과 같은 값).
	var layer_scale := BACK_LAYER_SCALE if back_layer else 1.0
	var x := puff_offset_x(index, side, age_sec, half_reach, back_layer)
	var size := Vector2(PUFF_SPACING_PX * PUFF_WIDTH_RATIO, base_height * PUFF_HEIGHT_RATIO) * size_ratio(ratio) * layer_scale * swell_value * fade_shrink(fade)
	return {"offset": Vector2(x, -lift), "size": size, "rotation": deg_to_rad(jitter.z), "growth": growth_value, "swell": swell_value, "ratio": ratio}


# 같은 소용돌이 무늬가 줄지어 반복되지 않게 홀수 조각은 좌우를 뒤집는다(표시는 UV 만 바꾸고, 판정은 실루엣 사각을 좌우 대칭한다).
static func puff_flipped(index: int, side: int) -> bool:
	return (index + (1 if side < 0 else 0)) % 2 == 1


# 회전한 조각 쿼드(center, size, rotation)에 내접하는 축 정렬 사각(중심 공유). 회전이 커서 내접이 없으면 빈 Rect2.
# 반폭 (hx·cos − hy·sin, hy·cos − hx·sin) 인 축 정렬 사각의 모든 점은 회전 사각 안에 있다.
static func inscribed_rect(center: Vector2, size: Vector2, rotation: float) -> Rect2:
	var cos_r := absf(cos(rotation))
	var sin_r := absf(sin(rotation))
	var half := Vector2(size.x * 0.5 * cos_r - size.y * 0.5 * sin_r, size.y * 0.5 * cos_r - size.x * 0.5 * sin_r)
	if half.x <= 0.0 or half.y <= 0.0:
		return Rect2()
	return Rect2(center - half, half * 2.0)


# 조각 쿼드 안의 불투명 실루엣 사각(uv_rect) 하나를 월드로 옮긴 뒤 내접 축 정렬 사각을 HIT_EDGE_MARGIN 만큼 물린 것. 없으면 빈 Rect2.
static func opaque_hit_rect(center: Vector2, size: Vector2, rotation: float, flipped: bool, uv_rect: Rect2) -> Rect2:
	var uv_center := uv_rect.get_center()
	var local := Vector2(((0.5 - uv_center.x) if flipped else (uv_center.x - 0.5)) * size.x, (uv_center.y - 0.5) * size.y)
	var sub_size := Vector2(uv_rect.size.x * size.x, uv_rect.size.y * size.y)
	return inscribed_rect(center + local.rotated(rotation), sub_size, rotation).grow(-HIT_EDGE_MARGIN_PX)


# 판정 조각 목록: 앞 겹의 보이는 조각(부풀기 ≥ VISIBLE_SWELL)마다, 그 쿼드 안 불투명 실루엣 사각(몸통·꼬리)의 내접 사각을
# HIT_EDGE_MARGIN 만큼 물린 것. 아직 부풀지 않은 자리·끝 조각 아래 빈 공간·텍스처 투명 여백의 공은 맞지 않고, 보이는 구름 안의 공만 맞는다.
# consumed(puff_key → 무엇이든)에 든 조각은 이미 흩어졌으므로 빠진다. keys_out 이 Array 면 사각마다 그 조각의 puff_key 를 나란히 담는다.
static func hit_segments(age_sec: float, half_reach: float, spread_sec: float, fade: float, center_x: float, floor_y: float, base_height: float, consumed: Dictionary = {}, keys_out: Variant = null) -> Array[Rect2]:
	var segments: Array[Rect2] = []
	var base := Vector2(center_x, floor_y + base_height * BASE_Y_RATIO)
	var collect_keys := keys_out is Array
	for side: int in [1, -1]:
		for index in range(count_side(half_reach) + 1):
			if side < 0 and index == 0:
				continue
			var key := puff_key(index, side)
			if consumed.has(key):
				continue
			var puff := puff_placement(index, side, age_sec, half_reach, spread_sec, fade, base_height, false)
			if puff.is_empty() or float(puff["swell"]) < VISIBLE_SWELL:
				continue
			var center: Vector2 = base + Vector2(puff["offset"])
			var flipped := puff_flipped(index, side)
			for uv_rect in PUFF_OPAQUE_UV_RECTS:
				var inner := opaque_hit_rect(center, Vector2(puff["size"]), float(puff["rotation"]), flipped, uv_rect)
				if inner.size.x <= 0.0 or inner.size.y <= 0.0:
					continue
				segments.append(inner)
				if collect_keys:
					(keys_out as Array).append(key)
	return segments


# 판정 조각들의 x 합집합 [min_x, max_x]. 조각이 없으면 (center_x, center_x) 처럼 폭 0 이 되도록 호출자가 처리한다.
static func segments_x_span(segments: Array[Rect2]) -> Vector2:
	var span := Vector2(INF, -INF)
	for segment in segments:
		span.x = minf(span.x, segment.position.x)
		span.y = maxf(span.y, segment.end.x)
	return span


# 지금 보이는 구름(앞 겹, 부풀기 ≥ VISIBLE_SWELL)의 바깥 끝(착지 중심 기준 반폭, 양쪽 중 큰 쪽). 아무 조각도 안 보이면 0.
static func visible_half_width(age_sec: float, half_reach: float, spread_sec: float, base_height: float, fade: float = 1.0) -> float:
	var span := segments_x_span(hit_segments(age_sec, half_reach, spread_sec, fade, 0.0, 0.0, base_height))
	if span.x > span.y:
		return 0.0
	return maxf(0.0, maxf(-span.x, span.y))
