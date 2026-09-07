extends RefCounted

# 지도 화면의 불씨 표시 — 상단 상시 표시(아이콘 1 + 현재/최대)와 전투 노드 배지.
#
# 표시 전용이다. 불씨 수치·노드별 보스 불씨는 배치 1(Codex) 소유이고 여기서는
# 런 상태와 `TowerAscentTuning.ember_for_node(node)` 를 `has_method` 게이트로
# 읽기만 한다. 둘 중 하나라도 없으면 그 부분을 그리지 않는다(배치 1 착지 전 draw 0).
#
# GRT-022: 배지는 그리기만 한다. 노드 히트 rect(`world_art_rect`)와 레이아웃 계산에
#          손대지 않는다 — 그린 자리와 클릭 자리가 갈라지면 안 된다.
# GRT-066: 조각은 4점 텍스처 쿼드(draw_primitive)로 낸다.
# GRT-063: 베이크 소유자는 `tower_ascent_flow_renderer._init()` 이다(전투 쪽은 부트 스텝).
# GRT-043: 지도는 상시 화면이라 유병률이 100% 다. 배지는 화면 밖 노드를 잘라내고
#          노드당 쿼드 1 + 숫자 1 로 묶는다. 예산 영수증은 get_last_draw_count().

const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)

const COMBAT_NODE_KINDS: Array[String] = ["boss", "combat", "enraged"]

const CHROME_ICON_HEIGHT := 30.0
const CHROME_MARGIN_X := 40.0
const CHROME_TOP_Y := 44.0
const CHROME_FONT_SIZE := 22
const CHROME_CORE_COLOR := Color(1.0, 0.86, 0.52)
const CHROME_HALO_COLOR := Color(0.86, 0.36, 0.16)
const CHROME_TEXT_COLOR := Color(0.16, 0.10, 0.07)
const CHROME_TEXT_COLOR_SUBCOVER := Color(0.96, 0.90, 0.82)

const BADGE_ICON_HEIGHT := 23.0
const BADGE_FONT_SIZE := 17
const BADGE_CORE_COLOR := Color(1.0, 0.74, 0.56)
const BADGE_HALO_COLOR := Color(0.74, 0.20, 0.15)
# 지도는 한지 바탕이다. 숫자는 먹색으로 찍고 종이색 헤일로를 뒤에 깐다
# (밝은 글자 + 어두운 그림자로는 밝은 바탕에서 읽히지 않는다).
const BADGE_TEXT_COLOR := Color(0.16, 0.06, 0.04)
const BADGE_SHADOW_COLOR := Color(0.98, 0.95, 0.88, 0.88)
const BADGE_LABEL_WIDTH := 26.0
const BADGE_QUAD_ASPECT := 0.86
# 보스 불씨는 상한 12 를 넘지 않는다. 라벨 문자열을 미리 박아 매 프레임
# str(int) 할당을 없앤다(드로우 경로 할당 0).
const BADGE_LABELS: Array[String] = [
	"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12",
]

static var _last_draw_count := 0


static func get_last_draw_count() -> int:
	return _last_draw_count


static func clear() -> void:
	_last_draw_count = 0


# 지도 전체 표시. 반환값 = 이 프레임에 실제로 낸 draw 수(예산 영수증).
static func draw(
	canvas: Object,
	model: Dictionary,
	flow: Object,
	tuning: Object
) -> int:
	_last_draw_count = 0
	if canvas == null:
		return 0
	var count := 0
	count += _draw_chrome(canvas, model, flow)
	count += _draw_node_badges(canvas, model, tuning)
	_last_draw_count = count
	return count


# 상단 상시 표시. 층 제목 크롬(가운데 명판)·E2 모션과 겹치지 않게 패널 오른쪽 위에
# 붙인다. 제목/부제는 패널 왼쪽 위를 쓴다.
static func _draw_chrome(canvas: Object, model: Dictionary, flow: Object) -> int:
	var counts: Dictionary = _resolve_run_ember(flow)
	if counts.is_empty():
		return 0
	var flame: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_FLAME
	)
	if flame == null:
		return 0
	var panel_rect: Rect2 = model.get("panel_rect", Rect2())
	if panel_rect.size.x <= 0.0:
		return 0
	var subcover: bool = bool(model.get("subcover_active", false))
	var text := "%d / %d" % [int(counts.get("current", 0)), int(counts.get("max", 0))]
	var font: Font = ThemeDB.fallback_font
	var text_width := 0.0
	if font != null:
		text_width = font.get_string_size(
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			CHROME_FONT_SIZE
		).x
	var right_x: float = panel_rect.end.x - CHROME_MARGIN_X
	var center_y: float = panel_rect.position.y + CHROME_TOP_Y
	var quad_height: float = CHROME_ICON_HEIGHT / EmberPresentationTextureCache.FLAME_BODY_HEIGHT_RATIO
	var count := 0
	if EmberPresentationTextureCache.draw_quad(
		canvas,
		flame,
		Vector2(right_x - text_width - quad_height * 0.5, center_y),
		Vector2(quad_height * BADGE_QUAD_ASPECT, quad_height),
		0.0,
		CHROME_CORE_COLOR,
		CHROME_HALO_COLOR,
		EmberPresentationTextureCache.flame_frame_uv(0)
	):
		count += 1
	if font != null and canvas.has_method("draw_string"):
		var baseline := Vector2(right_x - text_width, center_y + CHROME_FONT_SIZE * 0.36)
		canvas.draw_string(
			font,
			baseline + Vector2(1.0, 1.0),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			CHROME_FONT_SIZE,
			Color(0.0, 0.0, 0.0, 0.42)
		)
		canvas.draw_string(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			CHROME_FONT_SIZE,
			CHROME_TEXT_COLOR_SUBCOVER if subcover else CHROME_TEXT_COLOR
		)
		count += 2
	return count


# 전투 노드 배지. 노드에 저장된 보스 불씨 수를 배치 1 의 정적 질의로 읽는다.
static func _draw_node_badges(canvas: Object, model: Dictionary, tuning: Object) -> int:
	if tuning == null or not tuning.has_method("ember_for_node"):
		return 0
	var nodes_value: Variant = model.get("nodes", [])
	if not (nodes_value is Array):
		return 0
	var flame: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_FLAME
	)
	if flame == null:
		return 0
	var camera_model: Dictionary = model.get("camera", {})
	var zoom: float = maxf(
		0.001,
		float(camera_model.get(
			"render_zoom_multiplier",
			camera_model.get("zoom_multiplier", 1.0)
		))
	)
	var offset: Vector2 = _vector2(camera_model.get("offset", Vector2.ZERO))
	var view_rect: Rect2 = model.get("camera_view_rect", model.get("viewport_rect", Rect2()))
	var font: Font = ThemeDB.fallback_font
	var can_draw_string: bool = font != null and canvas.has_method("draw_string")
	var count := 0
	for node_value: Variant in nodes_value:
		if not (node_value is Dictionary):
			continue
		var node: Dictionary = node_value
		if bool(node.get("overview_hidden", false)):
			continue
		if not (str(node.get("kind", "")) in COMBAT_NODE_KINDS):
			continue
		if bool(node.get("completed", false)) or bool(node.get("skipped", false)):
			continue
		var ember_value: Variant = tuning.call("ember_for_node", node)
		var ember_count: int = int(ember_value) if (ember_value is int or ember_value is float) else 0
		if ember_count <= 0:
			continue
		# 그리기만 한다: 히트 rect 는 읽기 전용이다(GRT-022).
		var world_art_rect: Rect2 = node.get("world_art_rect", Rect2())
		var art_rect := Rect2(offset + world_art_rect.position * zoom, world_art_rect.size * zoom)
		if view_rect.size.x > 0.0 and not view_rect.grow(24.0).intersects(art_rect):
			continue
		# 배지는 메달 **바깥** 오른쪽 위 어깨에 붙인다. 메달 위에 겹치면 금박 원 위에서
		# 불꽃이 씻겨 사라진다(라벨은 좌우 레인을 쓰므로 자리 다툼은 없다).
		var badge_center := Vector2(
			art_rect.end.x + art_rect.size.x * 0.10,
			art_rect.position.y - art_rect.size.y * 0.06
		)
		var quad_height: float = (
			BADGE_ICON_HEIGHT / EmberPresentationTextureCache.FLAME_BODY_HEIGHT_RATIO
		)
		if EmberPresentationTextureCache.draw_quad(
			canvas,
			flame,
			badge_center,
			Vector2(quad_height * BADGE_QUAD_ASPECT, quad_height),
			0.0,
			BADGE_CORE_COLOR,
			BADGE_HALO_COLOR,
			EmberPresentationTextureCache.flame_frame_uv(0)
		):
			count += 1
		if can_draw_string:
			# 라벨은 한 자리 숫자다. 노드마다 get_string_size 를 부르면 폰트 셰이핑이
			# 40노드에서 밀리초 단위로 쌓인다 — 고정 폭 + 왼쪽 정렬로 측정을 없앤다.
			var label: String = BADGE_LABELS[ember_count] if ember_count < BADGE_LABELS.size() else str(ember_count)
			var baseline := Vector2(
				badge_center.x + quad_height * 0.40,
				badge_center.y + BADGE_FONT_SIZE * 0.36
			)
			canvas.draw_string(
				font,
				baseline + Vector2(1.0, 1.0),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				BADGE_LABEL_WIDTH,
				BADGE_FONT_SIZE,
				BADGE_SHADOW_COLOR
			)
			canvas.draw_string(
				font,
				baseline,
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				BADGE_LABEL_WIDTH,
				BADGE_FONT_SIZE,
				BADGE_TEXT_COLOR
			)
			count += 2
	return count


# 런 상태의 불씨 현재/최대. 배치 1 착지 전에는 빈 사전을 돌려 상단 표시를 통째로 끈다.
static func _resolve_run_ember(flow: Object) -> Dictionary:
	if flow == null:
		return {}
	var run_state: Object = flow
	if flow.has_method("get_run_state"):
		var value: Variant = flow.call("get_run_state")
		if value is Object:
			run_state = value
	if run_state == null:
		return {}
	if not run_state.has_method("get_ember") or not run_state.has_method("get_ember_max"):
		return {}
	var current_value: Variant = run_state.call("get_ember")
	var max_value: Variant = run_state.call("get_ember_max")
	if not (current_value is int or current_value is float):
		return {}
	if not (max_value is int or max_value is float):
		return {}
	var maximum: int = int(max_value)
	if maximum <= 0:
		return {}
	return {"current": int(current_value), "max": maximum}


static func _vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO
