extends RefCounted

# 피드백29-7 코덱스 리뷰 P2(2026-09-18): 운폭낙하 구름 장막의 "표시" 와 "판정" 이 같은 확장 기준을 쓴다.
# 조각 배치(간격·크기 비율)와 앞선 뒤 부풀기(성장 곡선)를 여기서 한 번만 정의하고,
#  - 표현기(stage1_nimbus_wave_presentation)는 이 값으로 조각을 그리고,
#  - 상태(smasher_nimbus_ride_state)는 같은 값으로 "지금 보이는 구름의 바깥 끝" 을 판정 반폭으로 쓴다.
# 그래서 아직 부풀지 않은 자리의 공은 맞지 않고, 보이는 구름 안의 공만 맞는다(판정 ⊆ 그려진 조각 합집합).
# 순수 함수만 있다(RNG·시계 무접촉).

const PUFF_SPACING_PX := 34.0
const GROW_SECONDS := 0.25
const CENTER_SIZE_RATIO := 1.35
const TIP_SIZE_RATIO := 0.55
const PUFF_WIDTH_RATIO := 1.9
# 조각이 이만큼 부풀어야 "보인다" 고 친다(판정 반폭 계산용). 이보다 작은 조각은 알파도 낮아 안개에 가깝다.
const VISIBLE_SWELL := 0.35
# 조각 흔들림(±5px) 과 검출기의 기본 hitbox_padding(5px) 을 합친 만큼 판정 끝을 안쪽으로 물린다(회전은 정사각에 가까운 조각을 넓힐 뿐 줄이지 않는다).
const HIT_EDGE_MARGIN_PX := 12.0
const FADE_SHRINK := 0.15


static func count_side(half_reach: float) -> int:
	return int(ceilf(maxf(1.0, half_reach) / PUFF_SPACING_PX))


static func puff_distance(index: int) -> float:
	return float(index) * PUFF_SPACING_PX


static func reach_ratio(distance: float, half_reach: float) -> float:
	return clampf(distance / maxf(1.0, half_reach), 0.0, 1.0)


# 앞선(선형: half_reach × age/spread)이 조각에 닿은 뒤 GROW_SECONDS 동안 0→1.
static func growth(age_sec: float, ratio: float, spread_sec: float) -> float:
	return clampf((age_sec - ratio * maxf(0.05, spread_sec)) / GROW_SECONDS, 0.0, 1.0)


# 뒤로 살짝 넘쳤다 돌아오는 탄성 부풀기(1 에서 다시 1).
static func swell(growth_value: float) -> float:
	var g := clampf(growth_value, 0.0, 1.0)
	if g <= 0.0:
		return 0.0
	return (1.0 - pow(1.0 - g, 3.0)) * (1.0 + 0.15 * sin(g * PI))


static func size_ratio(ratio: float) -> float:
	return lerpf(CENTER_SIZE_RATIO, TIP_SIZE_RATIO, pow(clampf(ratio, 0.0, 1.0), 1.2))


static func puff_full_width(ratio: float) -> float:
	return PUFF_SPACING_PX * PUFF_WIDTH_RATIO * size_ratio(ratio)


static func fade_shrink(fade: float) -> float:
	return 1.0 - FADE_SHRINK * (1.0 - clampf(fade, 0.0, 1.0))


# 지금 보이는 구름(앞 겹, 부풀기 ≥ VISIBLE_SWELL)의 바깥 끝. 아무 조각도 안 보이면 0.
# 명목 도달 거리(half_reach)를 넘지 않는다: 끝 조각은 명목 밖까지 그려지지만 판정은 명목 안에 머문다.
static func visible_half_width(age_sec: float, half_reach: float, spread_sec: float, fade: float = 1.0) -> float:
	var best := 0.0
	var shrink := fade_shrink(fade)
	for index in range(count_side(half_reach) + 1):
		var distance := puff_distance(index)
		var ratio := reach_ratio(distance, half_reach)
		var puff_swell := swell(growth(age_sec, ratio, spread_sec))
		if puff_swell < VISIBLE_SWELL:
			continue
		best = maxf(best, distance + puff_full_width(ratio) * puff_swell * shrink * 0.5 - HIT_EDGE_MARGIN_PX)
	return clampf(best, 0.0, half_reach)
