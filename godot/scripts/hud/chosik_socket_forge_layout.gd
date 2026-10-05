extends RefCounted

# 초식 소켓 강화 "구슬 채우기" 화면의 배치(docs/chosik_socket_upgrade_design.md §10.8).
# 강화 모달의 카드 띠 자리 하나를 받아 큰 초식 그림(왼쪽)·구슬 4개(그림의 특징 부위)·효과 칸(오른쪽)을 나눈다.
# 그리는 쪽(chosik_socket_forge_renderer)과 클릭 판정(tower_reward_pick_state)이 같은 함수를 부른다(GRT-022).

const MEDALLION_RADIUS_RATIO := 0.44 # 카드 띠 높이 대비 원판 반지름
# 카드 아이콘과 같은 비율: 원판 반지름 = 아이콘 사각형 폭 × 0.56 / 1.04(그림 PNG 의 투명 여백 포함).
const ICON_PER_MEDALLION := 1.04 / 0.56
const MEDALLION_LEFT_MARGIN_RATIO := 0.06 # 카드 띠 폭 대비
const INFO_GAP_RATIO := 0.06
const INFO_RIGHT_MARGIN_RATIO := 0.035
const BEAD_RADIUS_RATIO := 0.064 # 아이콘 사각형 폭 대비
const BEAD_HIT_RADIUS_RATIO := 1.25 # 금테까지 누를 수 있게


static func build(band_rect: Rect2, socket_uvs: Array) -> Dictionary:
	if not band_rect.has_area():
		return {}
	var medallion_radius := band_rect.size.y * MEDALLION_RADIUS_RATIO
	var center := Vector2(
		band_rect.position.x + band_rect.size.x * MEDALLION_LEFT_MARGIN_RATIO + medallion_radius,
		band_rect.get_center().y
	)
	var icon_size := medallion_radius * ICON_PER_MEDALLION
	var icon_rect := Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size)
	var bead_radius := icon_size * BEAD_RADIUS_RATIO
	var beads: Array[Vector2] = []
	for uv_value: Variant in socket_uvs:
		if uv_value is Vector2:
			beads.append(icon_rect.position + (uv_value as Vector2) * icon_rect.size)
	var info_left := center.x + medallion_radius + band_rect.size.x * INFO_GAP_RATIO
	var info_rect := Rect2(
		Vector2(info_left, band_rect.position.y + band_rect.size.y * 0.08),
		Vector2(
			maxf(1.0, band_rect.end.x - band_rect.size.x * INFO_RIGHT_MARGIN_RATIO - info_left),
			band_rect.size.y * 0.84
		)
	)
	return {
		"band_rect": band_rect,
		"medallion_center": center,
		"medallion_radius": medallion_radius,
		"icon_rect": icon_rect,
		"bead_centers": beads,
		"bead_radius": bead_radius,
		"info_rect": info_rect,
	}


# 누른 자리의 구슬 번호(0부터). 겹치면 가장 가까운 구슬.
static func bead_index_at(forge_layout: Dictionary, position: Vector2) -> int:
	var centers_value: Variant = forge_layout.get("bead_centers", [])
	if not (centers_value is Array):
		return -1
	var hit_radius := float(forge_layout.get("bead_radius", 0.0)) * BEAD_HIT_RADIUS_RATIO
	var best := -1
	var best_distance := INF
	var centers: Array = centers_value
	for index in range(centers.size()):
		if not (centers[index] is Vector2):
			continue
		var distance := (centers[index] as Vector2).distance_to(position)
		if distance <= hit_radius and distance < best_distance:
			best = index
			best_distance = distance
	return best
