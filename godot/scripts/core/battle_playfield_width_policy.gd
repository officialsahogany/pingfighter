extends RefCounted

const OwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const DEFAULT_PLAYFIELD_WIDTH := 760.0
const WIDE_PLAYFIELD_WIDTH := 1334.0
# Compatibility alias for the existing Stage 1 seals and callers.
const STAGE1_PLAYFIELD_WIDTH := WIDE_PLAYFIELD_WIDTH
const PLAYFIELD_HEIGHT := 750.0
const BOSS_WIDE_MOVEMENT_SCALE_MODE := "width_ratio"
const PLAYER_WIDE_MOVEMENT_SCALE := 1.5
const PLAYER_WIDE_DASH_DISTANCE_SCALE := 1.3
const DEFAULT_BOSS_LANE_Y := 25.0
# 풀블리드 보스 열 오프셋. PW-6 A(2026-09-15)는 상단 바가 전장 위 41px 를 덮어 보스 패들 상단 16px 이 가려지자 24 를 내렸다.
# 풀블리드 프레임(2026-09-18)이 바를 전장 밖 띠(FULL_BLEED_TOP_RESERVE)로 올린 뒤에는 그 근거가 사라졌고, 실플레이에서
# 보스가 아래로 처져 보였다(사용자 결정 2026-09-20 "보스를 y 축 기준 조금 더 위로"). 레거시 760 과 같은 열 25 로 복귀.
const FULL_BLEED_BOSS_LANE_OFFSET := 0.0
# 풀블리드 보스 활주구슬 중심 = 보스 열 + 79 (PW-6 A 의 49→128 관계). 구슬 원(r55)이 보스 패들 밴드(열..열+40)와 만나야
# hud_rope_context 가 오른쪽 보스 로프를 만들므로, 열이 움직이면 구슬도 같은 양만큼 따라가 로프 현(chord)을 유지한다.
const FULL_BLEED_BOSS_ORB_LANE_GAP := 79.0
const DEFAULT_PLAYER_LANE_Y := 700.0
const FULL_BLEED_PLAYER_LANE_OFFSET := 12.0
# 풀블리드 프레임(전장 단위, 사용자 결정 2026-09-18 "어떤 모니터든 같은 구도"): 창에 맞추는 것은 전장 750 이 아니라
# [상단 HUD 바 띠][전장][하단 여백] 프레임이다. 상단 바 자연 높이 41(ember_top_bar_chrome) + 여백 3.
# 하단 여백은 0 이다(사용자 결정 2026-10-04: 종전 하단 8 단위 띠는 그림이 없어 창모드에서 전장 아래 빈 공간으로 보였다).
# 16:9 는 세로가 기준이 돼 전장이 창 아래 끝에 닿고 좌우에 얇은 배경 띠가 남는다(기둥 배경이 창 전체를 덮으므로 검지
# 않다). 16:10 처럼 세로가 남으면 바가 TOP_GROW_MAX 만큼 자란 뒤 나머지가 하단 띠로 간다. 760 레거시·모바일은 예약 0
# (종전 여백 규칙).
const FULL_BLEED_TOP_RESERVE := 44.0
const FULL_BLEED_BOTTOM_RESERVE := 0.0
const FULL_BLEED_TOP_GROW_MAX := 14.0
# 탑 흐름 국면 중 층 폭(width_for_stage)을 유지하는 국면. MAP_OVERLAY 는 밑에 깔린 폭을 그대로 둔다(목록 밖).
const BATTLE_WIDTH_FLOW_PHASES := [
	"COMBAT", "MAP_TRANSITION", "ROUTE_AIM",
	"RUN_SETTLEMENT", "ENDING_CHOICE", "FAKE_ENDING_TEASER", "GAUNTLET_TRANSITION", "NODE_MODAL",
]


static func get_player_lane_y(width: float, paddle_height: float = 50.0) -> float:
	return PLAYFIELD_HEIGHT - paddle_height - (FULL_BLEED_PLAYER_LANE_OFFSET if is_full_bleed(width) else 0.0)


static func get_player_y(owner: Object) -> float:
	return OwnerReader.get_vector2(owner, "player_pos", Vector2(0.0, get_player_lane_y(get_width(owner)))).y


static func get_boss_lane_y(width: float) -> float:
	return DEFAULT_BOSS_LANE_Y + (FULL_BLEED_BOSS_LANE_OFFSET if is_full_bleed(width) else 0.0)


static func get_boss_orb_y(width: float) -> float:
	return get_boss_lane_y(width) + FULL_BLEED_BOSS_ORB_LANE_GAP if is_full_bleed(width) else 70.0


static func get_boss_y(owner: Object) -> float:
	return OwnerReader.get_vector2(owner, "boss_pos", Vector2(0.0, get_boss_lane_y(get_width(owner)))).y


static func get_boss_movement_scale(width: float) -> float:
	return width / DEFAULT_PLAYFIELD_WIDTH if BOSS_WIDE_MOVEMENT_SCALE_MODE == "width_ratio" else 1.0


static func get_player_movement_scale(width: float) -> float:
	return PLAYER_WIDE_MOVEMENT_SCALE if is_full_bleed(width) else 1.0


static func get_player_dash_distance_scale(width: float) -> float:
	return PLAYER_WIDE_DASH_DISTANCE_SCALE if is_full_bleed(width) else 1.0


# Desktop presentation only; mobile retains its existing layout path.
static func is_full_bleed(width: float) -> bool:
	# Screen-to-field division can return 760.000061 for a legacy 760 layout.
	return width > DEFAULT_PLAYFIELD_WIDTH + 0.001 and not (
		OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	)


# 760x750 저작 패널(등정 종료·엔딩 선택·가짜 엔딩·연전 전환)을 전투 폭 위에 중앙 정렬하는 x 오프셋(PW-11).
# 그리기와 히트 판정이 같은 값을 써야 한다. 760 레거시·모바일은 0.
static func get_legacy_panel_offset_x(width: float) -> float:
	return (width - DEFAULT_PLAYFIELD_WIDTH) * 0.5 if is_full_bleed(width) else 0.0


static func get_layout_margins_y(width: float, legacy_margin: float = 30.0) -> Vector2:
	return Vector2.ZERO if is_full_bleed(width) else Vector2(legacy_margin, legacy_margin)


# 풀블리드 프레임 예약(전장 단위). 화면 px 여백(get_layout_margins_y)과 달리 배율에 따라 커진다.
static func get_frame_reserve(width: float) -> Dictionary:
	if not is_full_bleed(width):
		return {"top": 0.0, "bottom": 0.0, "top_grow_max": 0.0}
	return {"top": FULL_BLEED_TOP_RESERVE, "bottom": FULL_BLEED_BOTTOM_RESERVE, "top_grow_max": FULL_BLEED_TOP_GROW_MAX}


static func width_for_stage(stage_id: int, mobile: bool = false) -> float:
	if mobile or OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return DEFAULT_PLAYFIELD_WIDTH
	# Tutorial/practice and unreleased stage IDs keep their existing 760 layout.
	return WIDE_PLAYFIELD_WIDTH if stage_id >= 1 and stage_id <= 7 else DEFAULT_PLAYFIELD_WIDTH


static func get_width(owner: Object) -> float:
	return float(OwnerReader.get_value(owner, "playfield_width", DEFAULT_PLAYFIELD_WIDTH))


static func apply_stage_entry(owner: Object) -> float:
	if owner == null:
		return DEFAULT_PLAYFIELD_WIDTH
	var width := width_for_stage(int(OwnerReader.get_value(owner, "current_stage", 1)))
	owner.set("playfield_width", width)
	return width


static func sync_frame(owner: Object, registry: Object) -> float:
	var width := get_width(owner)
	if owner == null or registry == null or not registry.has_method("get_cached_instance"):
		return width
	# A lookup only: never instantiate the Tower flow in a draw/physics frame.
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow == null or not flow.has_method("is_active") or not flow.is_active():
		return width
	var phase: String = str(flow.get_phase_name())
	if phase == "MAP_OVERLAY":
		return width
	# PW-11(실플레이 10차, 2026-09-16): 전투 화면 위에 그려지는 탑 비전투 국면(등정 종료·엔딩 선택·가짜 엔딩·연전 전환)과
	# NPC 노드 모달(D1 가정)도 전투와 같은 층 폭을 유지한다. 760 으로 되돌리면 필러 HUD 가 레거시 배치(구슬 밀집·하단
	# 액티브 슬롯)로 바뀌고 좌우에 필러 아트가 나온다. 760 저작 패널(등정 종료)은 렌더러가 (폭-760)/2 만큼 중앙 정렬한다.
	var next_width := width_for_stage(int(OwnerReader.get_value(owner, "current_stage", 1)))
	if phase not in BATTLE_WIDTH_FLOW_PHASES:
		next_width = DEFAULT_PLAYFIELD_WIDTH
	if width != next_width:
		owner.set("playfield_width", next_width)
	return next_width
