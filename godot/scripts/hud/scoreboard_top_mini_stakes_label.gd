extends RefCounted

# 상단 미니 점수판 머리 표지("연장전!" 자리) 문구의 단일 소유자.
#   7점제 듀스(6:6 사다리)                    -> "연장전!"  규칙상 실제 연장이다.
#   불씨 모드, 어느 한쪽이라도 마지막 불씨(1)  -> "결정전!"  연장이 아니라 다음 판이 승부를 가른다.
# 전투 노드 1:1 에 "연장전!" 이 뜨는 것이 어색하다는 사용자 지적(2026-09-22)으로 갈랐다.
# 양쪽 다 1 이면 듀스 렌더러(불꽃 크롬) 위에, 한쪽만 1 이면 일반 렌더러의 정지 프레임 위에
# 같은 문구를 얹는다. 후자를 듀스 렌더러로 승격하지 않는다: 2불씨 전투 노드는 2라운드부터
# 상시라 유병률이 높고, 프리미엄 절차 리드로우를 매 프레임 지불하게 된다(GRT-043).
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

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


# 일반 렌더러 경로의 표지 게이트. 7점제 매치 포인트(4:2 등)는 종전대로 표지가 없다.
static func is_last_ember_label_active(stakes: Dictionary) -> bool:
	return is_ember_stakes(stakes) and (
		bool(stakes.get("player_can_win", false)) or bool(stakes.get("boss_can_win", false))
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
