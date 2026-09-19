extends RefCounted

# 피드백30-10 코덱스 리뷰 P2(2026-09-19): 배경판 교차 페이드의 "누적 가중치" 모델. 순수(노드·시계 무접촉).
#
# 화면에 보이는 배경은 여러 판(TextureRect)의 알파 합성이다. 교체 순간 보이던 합성을 그대로 다음 전환의
# 출발점으로 삼으려면 "지금 각 판이 화면에 기여하는 몫"(정규화 가중치, 합 1)을 얼려 두고, 새 판이 s(0→1)만큼
# 들어오는 동안 옛 판들의 몫은 (1−s)배로 줄인다. 그리기 알파는 위 판부터 계산한다:
#   alpha_i = (몫_i × 목표 덮임률 A) / (위 판들이 남긴 투과율)
# 그러면
#  - 진행 중 재선택해도 화면이 튀지 않고(얼린 합성 = 새 출발점),
#  - 완료 순간 옛 판들의 알파가 정확히 0 이라 숨겨도 밝기가 튀지 않으며(총 덮임률은 언제나 A),
#  - 판 두 장 사이의 색 배합은 s 에 대해 선형이다(바탕 기여 1−A 는 불변).
# 코덱스 리뷰 P2 후속(2026-09-19): 상한에 닿았을 때 보이는 판을 버리면 그림이 튄다. 같은 텍스처의 몫은 하나로 합치므로
# 판 수 ≤ 서로 다른 배경 수(주인공 수 ≤ 8) 이고, 상한(8)은 로스터가 8을 넘지 않는 한 닿지 않는다. 그래도 넘으면
# 몫이 가장 작은 판을 버리는 최후 수단만 남는다(그때만 미세한 튐).

const MAX_PLATES := 8
# 이보다 작은 몫의 옛 판은 버린다(재정규화 오차 ≤ 0.4%).
const PRUNE_WEIGHT := 0.004

# 아래 → 위. 마지막 원소가 새 판(들어오는 판).
var textures: Array[Texture2D] = []
# 옛 판들(마지막 제외)의 얼린 정규화 몫. 합 1(옛 판이 있을 때).
var frozen_weights: Array[float] = []
# 새 판의 진행도 s (0..1). 판이 하나뿐이면 1.
var progress: float = 1.0


func is_empty() -> bool:
	return textures.is_empty()


func plate_count() -> int:
	return textures.size()


func top_texture() -> Texture2D:
	return textures.back() if not textures.is_empty() else null


func is_crossfading() -> bool:
	return textures.size() > 1 and progress < 1.0


# 첫 판(교차 없이 즉시).
func begin(texture: Texture2D) -> void:
	textures = [texture]
	frozen_weights = []
	progress = 1.0


# 새 판으로 교체: 지금 보이는 합성(유효 몫)을 얼려 옛 판으로 두고 새 판을 위에 올린다.
func switch_to(texture: Texture2D) -> void:
	if textures.is_empty():
		begin(texture)
		return
	var effective := effective_weights()
	var kept_textures: Array[Texture2D] = []
	var kept_weights: Array[float] = []
	for index in range(textures.size()):
		if effective[index] < PRUNE_WEIGHT:
			continue
		# 같은 텍스처는 몫을 합쳐 한 판으로(불투명 배경판은 순서 무관하게 정확히 같은 합성; 고리는 겹침 가장자리만 근사).
		var existing := kept_textures.find(textures[index])
		if existing >= 0:
			kept_textures.remove_at(existing)
			var merged: float = kept_weights[existing]
			kept_weights.remove_at(existing)
			kept_textures.append(textures[index])
			kept_weights.append(merged + effective[index])
			continue
		kept_textures.append(textures[index])
		kept_weights.append(effective[index])
	# 최후 수단: 서로 다른 텍스처가 상한을 넘으면(로스터 > 8) 몫이 가장 작은 판부터 버린다.
	while kept_textures.size() > MAX_PLATES - 1:
		var smallest := 0
		for index in range(1, kept_weights.size()):
			if kept_weights[index] < kept_weights[smallest]:
				smallest = index
		kept_textures.remove_at(smallest)
		kept_weights.remove_at(smallest)
	var total := 0.0
	for weight in kept_weights:
		total += weight
	if kept_textures.is_empty() or total <= 0.0:
		begin(texture)
		return
	for index in range(kept_weights.size()):
		kept_weights[index] = kept_weights[index] / total
	kept_textures.append(texture)
	textures = kept_textures
	frozen_weights = kept_weights
	progress = 0.0


# 진행도 전진. 완료되면 옛 판을 버린다(몫 0 이라 화면은 그대로).
func advance(delta_seconds: float, duration_seconds: float) -> void:
	if textures.size() <= 1:
		progress = 1.0
		return
	if duration_seconds <= 0.0:
		progress = 1.0
	else:
		progress = minf(1.0, progress + maxf(0.0, delta_seconds) / duration_seconds)
	if progress >= 1.0:
		settle()


func settle() -> void:
	if textures.is_empty():
		return
	var top: Texture2D = textures.back()
	textures = [top]
	frozen_weights = []
	progress = 1.0


# 지금 각 판의 정규화 몫(아래 → 위, 합 1).
func effective_weights() -> Array[float]:
	var result: Array[float] = []
	if textures.is_empty():
		return result
	if textures.size() == 1:
		result.append(1.0)
		return result
	var eased := crossfade_curve(progress)
	for index in range(textures.size() - 1):
		result.append(frozen_weights[index] * (1.0 - eased))
	result.append(eased)
	return result


# 진행도 → 배합 곡선(smoothstep). 0 과 1 에서 기울기 0 이라 시작·완료 프레임이 매끈하다.
static func crossfade_curve(linear: float) -> float:
	var clamped := clampf(linear, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


# 그리기 알파(아래 → 위). coverage = 판 전체가 바탕을 덮는 목표 비율(예: 0.88). 위 판부터 계산.
func plate_alphas(coverage: float) -> Array[float]:
	var weights := effective_weights()
	var alphas: Array[float] = []
	alphas.resize(weights.size())
	var remaining := 1.0
	var target_total := clampf(coverage, 0.0, 1.0)
	for index in range(weights.size() - 1, -1, -1):
		var target: float = weights[index] * target_total
		var alpha := 0.0
		if remaining > 0.000001 and target > 0.0:
			alpha = clampf(target / remaining, 0.0, 1.0)
		alphas[index] = alpha
		remaining *= 1.0 - alpha
	return alphas


# 총 덮임률(바탕이 가려지는 비율) = 1 − Π(1 − alpha_i). 언제나 coverage 와 같아야 한다.
static func total_coverage(alphas: Array[float]) -> float:
	var remaining := 1.0
	for alpha in alphas:
		remaining *= 1.0 - clampf(alpha, 0.0, 1.0)
	return 1.0 - remaining
