extends RefCounted

# 상단 미니 점수판 머리 표지("연장전!" 자리) 문구 + 불타는 판 디스패치의 단일 소유자.
#   7점제 듀스(6:6 사다리)                    -> "연장전!"  규칙상 실제 연장이다.
#   불씨 모드, 어느 한쪽이라도 마지막 불씨(1)  -> "결정전!"  연장이 아니라 다음 판이 승부를 가른다.
# 전투 노드 1:1 에 "연장전!" 이 뜨는 것이 어색하다는 사용자 지적(2026-09-22)으로 갈랐다.
# 같은 날 2차 지적: 3:1 처럼 한쪽만 마지막 불씨일 때 문구만 바뀌고 판에 불이 안 붙었다
# (문구는 일반 렌더러의 정지 프레임에 얹고, 불꽃은 듀스 렌더러에만 있었다). 마지막 불씨면
# 양쪽/한쪽을 가리지 않고 같은 불타는 판을 쓴다 — 표지와 연출이 갈리지 않게 술어를 하나로 둔다.
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")

const OVERTIME_LABEL_TEXT := "연장전!"
const LAST_EMBER_LABEL_TEXT := "결정전!"
const LABEL_BODY_COLOR := Color(1.0, 1.0, 230.0 / 255.0)
const LABEL_SHADOW_COLOR := Color(100.0 / 255.0, 30.0 / 255.0, 5.0 / 255.0, 0.95)

# 드로우 경로에서 매 프레임 translate_text 사전 탐색을 피한다: (원문, 언어) 한 쌍만 캐시.
static var _cached_source := ""
static var _cached_language := ""
static var _cached_text := ""


static func is_ember_stakes(stakes: Dictionary) -> bool:
	return bool(stakes.get("ember_mode", false))


# 마지막 불씨 게이트. 7점제 매치 포인트(4:2 등)와 지도 투영(can_win 강제 false)은 해당 없음.
static func is_last_ember_label_active(stakes: Dictionary) -> bool:
	return is_ember_stakes(stakes) and (
		bool(stakes.get("player_can_win", false)) or bool(stakes.get("boss_can_win", false))
	)


# 불타는 판(듀스 렌더러) 디스패치 정본. 두 호출자가 같은 술어를 읽어야 표지와 연출이 갈리지 않는다:
# scoreboard_renderer 는 리테인드 상태 키와 animated(= 매 프레임 재발행 → 불꽃이 실제로 움직인다)를,
# scoreboard_top_mini_renderer 는 어느 렌더러로 그릴지를 정한다. 마지막 인자 두 개는 deuce_mode 를
# 배선하지 않은 호출자용 7점제 폴백(리터럴 6을 두면 룰 변경 때 조용히 어긋난다, GRT-054).
static func is_flame_board_active(stakes: Dictionary, deuce_mode: bool, player_score: int, boss_score: int) -> bool:
	if deuce_mode or is_last_ember_label_active(stakes):
		return true
	if is_ember_stakes(stakes):
		return false
	return (
		player_score >= MatchScoreState.DEUCE_TRIGGER
		and boss_score >= MatchScoreState.DEUCE_TRIGGER
		and player_score == boss_score
	)


static func resolve_source_text(stakes: Dictionary) -> String:
	return LAST_EMBER_LABEL_TEXT if is_ember_stakes(stakes) else OVERTIME_LABEL_TEXT


static func resolve_text(stakes: Dictionary) -> String:
	return translated(resolve_source_text(stakes))


static func translated(source: String) -> String:
	var language := LanguageSettings.get_language()
	if source != _cached_source or language != _cached_language:
		_cached_source = source
		_cached_language = language
		_cached_text = LanguageSettings.translate_text(source)
	return _cached_text


static func label_center(rect: Rect2, scale_factor: float) -> Vector2:
	return Vector2(rect.get_center().x, maxf(10.0 * scale_factor, rect.position.y - 12.0 * scale_factor))


static func label_font_size(scale_factor: float) -> int:
	return maxi(10, int(11.0 * scale_factor))
