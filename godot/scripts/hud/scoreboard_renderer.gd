extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardTopMiniRenderer := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
const ScoreboardTopMiniRetainedHost := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const TopBarChrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const EmberTopBarMapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const EmberTopBarInfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const EmberTopBarCurrencyTooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")

const TOP_MINI_RETAINED_HOST_NAME := "TopMiniScoreboardRetainedHost"
const TOP_MINI_KEY_FIELDS := ["offset", "size", "gameplay_width", "player_score", "boss_score", "deuce", "quality", "player_can_win", "boss_can_win", "sparkle_active", "textures_ready", "legacy_ready", "chrome_ready", "left_plaque", "right_plaque", "map_hint_enabled", "map_hover", "map_pressed", "info_hint_enabled", "info_hover", "info_pressed", "currency_renderer", "currency_rect", "currency_divider", "currency_inside", "gold", "muhon", "muhon_visible", "ember_mode", "ember_rules", "player_hp", "boss_hp", "player_hp_max", "boss_hp_max", "hp_animating", "high_refresh_lod"]

var overlay_renderer: Object = ScoreboardOverlayRenderer.new()
var top_mini_renderer: Object = ScoreboardTopMiniRenderer.new()
var _top_mini_host_pending: Node = null
var _top_mini_external_visible := true
var _top_mini_presentation_visible := true
# 상단 띠 힌트("지도 M"·"정보창 TAB") 포인터 시임(스모크/시각 QA 전용): null 이면 실제 뷰포트 마우스를 읽는다.
var debug_map_hint_pointer_override: Variant = null
var debug_map_hint_pressed_override := false
# 상단 띠 금화·무혼·불씨 호버 툴팁: 이번 draw 가 판정한 종류(""=없음)·오버레이 단계용 프레임 영수증·발행 드로우 수.
var _top_bar_tooltip_kind := ""
var _top_bar_tooltip_receipt: Dictionary = {}
var last_top_bar_tooltip_draw_count := 0
var _top_mini_reverse := OS.get_environment(RetainedHud.REVERSE_ENV) == "1"
var _top_bar_frame_cost: RefCounted
var _top_bar_layout: Dictionary = {}
var _top_bar_layout_key: Array = []


# Geometry publication is also used before opaque rewards, whose draw precedes
# the single late band. This prevents stale first-entry and resize anchors.
func prepare_top_bar_layout(offset: Vector2, size: Vector2, width: float, stakes: Dictionary, presentation_visible: bool) -> void:
	if not _top_mini_external_visible or not presentation_visible or (offset.y < 20.0 and not PlayfieldWidthPolicy.is_full_bleed(width)) \
		or not bool(stakes.get("ember_mode", false)) or TopBarChrome.texture() == null:
		_top_bar_layout = {}
		_top_bar_layout_key = []
		return
	var currency_context: Dictionary = stakes.get("top_bar_currency_context", {})
	var key: Array = [offset, size, width, stakes.get("top_bar_hud_rects", {}),
		stakes.get("top_bar_currency_renderer"), currency_context.get("top_bar_currency_rect", Rect2()),
		currency_context.get("top_bar_currency_divider_x"), currency_context.get("height", 750.0),
		currency_context.get("gold_hud_amount", 0), currency_context.get("tower_muhon_hud_visible", false),
		currency_context.get("tower_muhon_hud_amount", 0), currency_context.get("top_bar_currency_inside", false), ThemeDB.fallback_font]
	if key == _top_bar_layout_key:
		return
	_top_bar_layout_key = key.duplicate(true)
	_top_bar_layout = TopBarChrome.build_layout(offset, size, width, stakes.get("top_bar_hud_rects", {})).duplicate()
	var renderer: Object = stakes.get("top_bar_currency_renderer", null)
	if renderer != null and renderer.has_method("build_currency_hud_layout"):
		var currency: Dictionary = renderer.build_currency_hud_layout(offset, size, stakes.get("top_bar_currency_context", {}))
		_top_bar_layout["muhon_rect"] = currency.get("muhon_rect", Rect2())


func get_top_bar_layout() -> Dictionary:
	return _top_bar_layout.duplicate()


func draw_top_mini(
	canvas: Node2D,
	game_offset: Vector2,
	game_size: Vector2,
	gameplay_width: float,
	player_score: int,
	boss_score: int,
	deuce_mode: bool,
	sparkle_timer: float,
	sparkle_duration: float,
	t: float,
	quality_scale: float = 1.0,
	stakes: Dictionary = {},
	presentation_visible: bool = true
) -> void:
	_draw_top_mini_body(
		canvas, game_offset, game_size, gameplay_width, player_score, boss_score,
		deuce_mode, sparkle_timer, sparkle_duration, t, quality_scale, stakes, presentation_visible
	)
	_publish_top_bar_tooltip_receipt(game_offset, game_size, gameplay_width, stakes)


# Explicit ordered-canvas entry: never creates/submits a retained child, even
# when retention is enabled without a pillar host. Uses the same body and receipt.
func draw_top_mini_immediate(
	canvas: Node2D, game_offset: Vector2, game_size: Vector2, gameplay_width: float,
	player_score: int, boss_score: int, deuce_mode: bool, sparkle_timer: float,
	sparkle_duration: float, t: float, quality_scale: float = 1.0,
	stakes: Dictionary = {}, presentation_visible: bool = true
) -> void:
	_draw_top_mini_body(
		canvas, game_offset, game_size, gameplay_width, player_score, boss_score,
		deuce_mode, sparkle_timer, sparkle_duration, t, quality_scale, stakes, presentation_visible, true
	)
	_publish_top_bar_tooltip_receipt(game_offset, game_size, gameplay_width, stakes)


func _publish_top_bar_tooltip_receipt(game_offset: Vector2, game_size: Vector2, gameplay_width: float, stakes: Dictionary) -> void:
	_top_bar_frame_cost = stakes.get("_top_mini_cost", null)
	var started: int = _top_bar_frame_cost.clock() if _top_bar_frame_cost != null else 0
	# 툴팁 판은 여기서 그리지 않는다. 필러 단계는 플레이필드보다 먼저 그려져 띠 아래로 내려온 판이
	# 플레이필드에 덮인다(코덱스 리뷰 9/12). 영수증만 남기고 battle_scene_drawer 가 HUD 오버레이
	# 단계(플레이필드·일반 HUD 뒤, 퍽 스트립 툴팁과 같은 자리)에서 draw_top_bar_tooltip_overlay 를 부른다.
	_top_bar_tooltip_receipt = {}
	if _top_bar_tooltip_kind != "":
		_top_bar_tooltip_receipt = {"game_offset": game_offset, "game_size": game_size, "gameplay_width": gameplay_width, "stakes": stakes}
	if _top_bar_frame_cost != null:
		_top_bar_frame_cost.finish_section(3, started)


func _draw_top_mini_body(
	canvas: Node2D,
	game_offset: Vector2,
	game_size: Vector2,
	gameplay_width: float,
	player_score: int,
	boss_score: int,
	deuce_mode: bool,
	sparkle_timer: float,
	sparkle_duration: float,
	t: float,
	quality_scale: float = 1.0,
	stakes: Dictionary = {},
	presentation_visible: bool = true,
	immediate: bool = false
) -> void:
	# 로딩 전환의 외부 수명과 현재 화면의 수명을 합성한다. NPC NODE_MODAL은
	# 리테인드 호스트의 지난 프레임 커맨드까지 숨겨야 하므로 단순 draw skip으로
	# 끝내지 않고, 이미 부착됐거나 deferred 부착 대기 중인 호스트도 끈다.
	_top_mini_presentation_visible = presentation_visible
	prepare_top_bar_layout(game_offset, game_size, gameplay_width, stakes, presentation_visible)
	_top_bar_tooltip_kind = ""
	last_top_bar_tooltip_draw_count = 0
	var submit_started := RetainedHud.begin_submit(canvas)
	var pillar_host := RetainedHud.find_host(canvas)
	var effective_visible: bool = _top_mini_external_visible and _top_mini_presentation_visible
	var inline_frame: bool = immediate or _top_mini_reverse or bool(stakes.get("_top_mini_inline", false)) or (pillar_host != null and (pillar_host.force_immediate or pillar_host.frame_immediate))
	var host: Node2D = null if immediate else _get_or_create_top_mini_retained_host(canvas)
	if immediate:
		_apply_top_mini_host_visibility(canvas, false)
	if not effective_visible:
		_set_top_mini_host_visible(host, false)
		RetainedHud.end_submit(canvas, submit_started)
		return
	# 상단 띠 힌트("지도 M"·"정보창 TAB") 호버/프레스는 지난 draw 가 발행한 히트 사각 × 현재
	# 포인터로 판정해 stakes 에 싣는다(리테인드 키에도 실려 호버 진입/이탈 프레임에 한 번씩 다시 그린다).
	if bool(stakes.get("ember_mode", false)):
		var cost: Object = stakes.get("_top_mini_cost", null)
		var hint_started: int = cost.clock() if cost != null else 0
		var map_pointer: Dictionary = _resolve_hint_pointer(canvas, get_map_hint_hit_rect())
		stakes["map_hint_hover"] = bool(map_pointer.hover)
		stakes["map_hint_pressed"] = bool(map_pointer.pressed)
		var info_pointer: Dictionary = _resolve_hint_pointer(canvas, get_info_hint_hit_rect())
		stakes["info_hint_hover"] = bool(info_pointer.hover)
		stakes["info_hint_pressed"] = bool(info_pointer.pressed)
		if cost != null:
			cost.finish_section(2, hint_started)
		var tooltip_started: int = cost.clock() if cost != null else 0
		# 금화·무혼·불씨 툴팁도 지난 draw 의 히트 사각 × 현재 포인터. 키에는 싣지 않는다(리테인드 픽셀 불변).
		var pointer: Variant = _resolve_pointer_position(canvas)
		if pointer is Vector2:
			_top_bar_tooltip_kind = EmberTopBarCurrencyTooltip.resolve_hovered_kind(pointer)
		stakes["top_bar_tooltip_kind"] = _top_bar_tooltip_kind
		if cost != null:
			cost.finish_section(3, tooltip_started)
		# Hover is resolved now; do not wait for the next policy frame to hide
		# retained children that would otherwise cover this frame's tooltip.
		inline_frame = inline_frame or _top_bar_tooltip_kind != ""
	# 정상 상태의 미니 스코어보드는 픽셀 불변이므로 리테인드 자식 호스트에
	# 그리고, 상태 키 변화 / 애니메이션 창에만 redraw 한다(호스트 주석 참조).
	# 트리 밖 캔버스(스모크 픽스처, 헤드리스)나 호스트 부착 전 프레임은 기존
	# 즉시 경로로 폴백한다 — 폴백 동안에도 시각 동일.
	# This independently retained scoreboard predates experimental D1. Product
	# default OFF must still retain it (GRT-043 top-bar frame-cost seal).
	if host != null:
		host.frame_cost = stakes.get("_top_mini_cost", null)
	if host != null and pillar_host != null:
		host.metrics = pillar_host.metrics
		host.key_fields = TOP_MINI_KEY_FIELDS
		host.accounting_host = pillar_host
	if inline_frame:
		_set_top_mini_host_visible(host, false)
		RetainedHud.end_submit(canvas, submit_started)
		top_mini_renderer.draw(canvas, game_offset, game_size, gameplay_width, player_score, boss_score, deuce_mode, sparkle_timer, sparkle_duration, t, quality_scale, stakes)
		return
	if host != null:
		_set_top_mini_host_visible(host, true)
		# 발동선은 룰 정본에서 읽는다. 리터럴 4를 두면 7점제에서 평범한 4:4·5:5가
		# is_deuce로 잡혀 redraw 플래그가 매 프레임 서고(픽셀 불변인데도 재드로),
		# 상태 키까지 오염된다 — 듀스 표시가 안 뜨므로 눈으로는 안 보이는 회귀다.
		var is_deuce: bool = deuce_mode or (not bool(stakes.get("ember_mode", false)) and
			player_score >= MatchScoreState.DEUCE_TRIGGER
			and boss_score >= MatchScoreState.DEUCE_TRIGGER
			and player_score == boss_score
		)
		var legacy_ready: bool = (
			top_mini_renderer != null
			and top_mini_renderer.has_method("are_legacy_hwangyeok_textures_ready")
			and bool(top_mini_renderer.are_legacy_hwangyeok_textures_ready())
		)
		var chrome_ready := TopBarChrome.texture() != null
		var texture_ready := legacy_ready and chrome_ready
		var ember_row: Dictionary = stakes.get("ember_row", {})
		var envelope: Dictionary = ember_row.get("envelope", {})
		var ember_animating: bool = bool(stakes.get("ember_mode", false)) and bool(ember_row.get("rules_active", false)) and bool(envelope.get("animating", false))
		var state_key := _build_top_mini_state_key(
			game_offset, game_size, gameplay_width, player_score, boss_score,
			is_deuce, quality_scale, stakes, sparkle_timer, texture_ready, legacy_ready
		)
		var animated := sparkle_timer > 0.0 or is_deuce or ember_animating
		if not animated and host.is_inside_tree() and host.can_reuse(state_key):
			RetainedHud.end_submit(canvas, submit_started)
			return
		host.update_state(top_mini_renderer, [
			game_offset, game_size, gameplay_width, player_score, boss_score,
			deuce_mode, sparkle_timer, sparkle_duration, t, quality_scale, stakes.duplicate(true),
		], state_key, animated)
		if host.is_inside_tree():
			RetainedHud.end_submit(canvas, submit_started)
			return
	RetainedHud.end_submit(canvas, submit_started)
	top_mini_renderer.draw(
		canvas,
		game_offset,
		game_size,
		gameplay_width,
		player_score,
		boss_score,
		deuce_mode,
		sparkle_timer,
		sparkle_duration,
		t,
		quality_scale,
		stakes
	)


# 입력 라우터용: 지금 화면에 보이는 "지도 M" 힌트의 클릭 사각(화면 좌표). 호스트가
# 꺼져 있으면(모달/보상/전환) 빈 사각 — 안 보이는 힌트는 클릭되지 않는다.
func get_map_hint_hit_rect() -> Rect2:
	if not (_top_mini_external_visible and _top_mini_presentation_visible):
		return Rect2()
	return EmberTopBarMapHint.get_hit_rect()


# 입력 라우터용: 지금 화면에 보이는 "정보창 TAB" 힌트의 클릭 사각(화면 좌표). 같은 가시성 게이트.
func get_info_hint_hit_rect() -> Rect2:
	if not (_top_mini_external_visible and _top_mini_presentation_visible):
		return Rect2()
	return EmberTopBarInfoHint.get_hit_rect()


# 리테인드 정책용: 지금 프레임에 툴팁이 떠 있는가(""=없음). 호버 중엔 프레임 전체를 인라인으로 돌린다.
func get_top_bar_tooltip_kind() -> String:
	return _top_bar_tooltip_kind


# 입력/QA 용: 종류별 히트 사각(화면 좌표). 호스트가 꺼져 있으면 빈 사각.
func get_top_bar_tooltip_hit_rect(kind: String) -> Rect2:
	if not (_top_mini_external_visible and _top_mini_presentation_visible):
		return Rect2()
	return EmberTopBarCurrencyTooltip.get_hit_rect(kind)


func _resolve_pointer_position(canvas: Object) -> Variant:
	if debug_map_hint_pointer_override is Vector2:
		return debug_map_hint_pointer_override
	if canvas is CanvasItem and (canvas as CanvasItem).is_inside_tree():
		return (canvas as CanvasItem).get_global_mouse_position()
	return null


func _resolve_hint_pointer(canvas: Object, rect: Rect2) -> Dictionary:
	if not rect.has_area():
		return {"hover": false, "pressed": false}
	var pointer: Variant = _resolve_pointer_position(canvas)
	if not (pointer is Vector2):
		return {"hover": false, "pressed": false}
	var position: Vector2 = pointer
	var hover: bool = rect.has_point(position)
	var pressed: bool = hover and (debug_map_hint_pressed_override or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	return {"hover": hover, "pressed": pressed}


# 오버레이 단계 진입점(battle_scene_drawer.draw / draw_pillar_overlay): 같은 프레임의 draw_top_mini 가 남긴
# 영수증으로 판을 그린다. 영수증이 없으면(호버 없음·띠 숨김·비불씨 모드) 아무것도 안 그린다.
func draw_top_bar_tooltip_overlay(canvas: Object) -> int:
	var started: int = _top_bar_frame_cost.clock() if _top_bar_frame_cost != null else 0
	var result := _draw_top_bar_tooltip_overlay(canvas)
	if _top_bar_frame_cost != null:
		_top_bar_frame_cost.finish_section(3, started)
	return result


func _draw_top_bar_tooltip_overlay(canvas: Object) -> int:
	last_top_bar_tooltip_draw_count = 0
	if _top_bar_tooltip_kind == "" or canvas == null or _top_bar_tooltip_receipt.is_empty():
		return 0
	if not (_top_mini_external_visible and _top_mini_presentation_visible):
		return 0
	var receipt: Dictionary = _top_bar_tooltip_receipt
	_draw_top_bar_tooltip(canvas, receipt.game_offset, receipt.game_size, float(receipt.gameplay_width), receipt.stakes)
	return last_top_bar_tooltip_draw_count


func _draw_top_bar_tooltip(canvas: Object, game_offset: Vector2, game_size: Vector2, gameplay_width: float, stakes: Dictionary) -> void:
	last_top_bar_tooltip_draw_count = 0
	if _top_bar_tooltip_kind == "" or canvas == null:
		return
	var anchor: Rect2 = EmberTopBarCurrencyTooltip.get_hit_rect(_top_bar_tooltip_kind)
	if not anchor.has_area():
		return
	# GRT-044: 트리 안이면 실제 뷰포트 크기, 밖이면 레터박스 대칭 가정.
	var view_size: Vector2 = game_size + game_offset * 2.0
	if canvas is CanvasItem and (canvas as CanvasItem).is_inside_tree():
		view_size = (canvas as CanvasItem).get_viewport_rect().size
	var scale_factor: float = game_size.x / maxf(1.0, gameplay_width)
	last_top_bar_tooltip_draw_count = EmberTopBarCurrencyTooltip.draw(canvas, _top_bar_tooltip_kind, stakes, anchor, view_size, scale_factor)


func prepare_retained_hud(canvas: CanvasItem) -> void:
	_get_or_create_top_mini_retained_host(canvas)


func prewarm_victory_petals() -> bool:
	if overlay_renderer != null and overlay_renderer.has_method("prewarm_victory_petals"):
		return bool(overlay_renderer.prewarm_victory_petals())
	return true


func is_top_mini_visible() -> bool:
	return _top_mini_external_visible and _top_mini_presentation_visible


func set_top_mini_visible(owner: Object, value: bool) -> void:
	_top_mini_external_visible = value
	_apply_top_mini_host_visibility(owner, _top_mini_external_visible and _top_mini_presentation_visible)


func _apply_top_mini_host_visibility(owner: Object, value: bool) -> void:
	if value and owner is CanvasItem:
		var pillar_host := RetainedHud.find_host(owner)
		if pillar_host != null and (pillar_host.force_immediate or pillar_host.frame_immediate):
			value = false
	if _top_mini_host_pending != null and is_instance_valid(_top_mini_host_pending):
		_set_top_mini_host_visible(_top_mini_host_pending, value)
	if owner is Node:
		var existing: Node = (owner as Node).get_node_or_null(TOP_MINI_RETAINED_HOST_NAME)
		if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
			_set_top_mini_host_visible(existing, value)


func _set_top_mini_host_visible(host: Object, value: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	if host.has_method("set_presentation_visible"):
		host.set_presentation_visible(value)
	elif host is CanvasItem:
		(host as CanvasItem).visible = value


# 리테인드 호스트 redraw 게이트 키의 단일 소스. 렌더 출력에 영향을 주는 모든
# 비-애니메이션 입력이 여기 있어야 한다(누락 = 조용한 스테일 픽셀). t /
# sparkle 진행값은 애니메이션 창 플래그(animated)가 담당하므로 키에서 제외하되,
# 스파클 창의 켜짐/꺼짐 경계는 bool로 넣어 창 종료 시 정착 프레임을 1회 그린다.
func _build_top_mini_state_key(
	game_offset: Vector2,
	game_size: Vector2,
	gameplay_width: float,
	player_score: int,
	boss_score: int,
	is_deuce: bool,
	quality_scale: float,
	stakes: Dictionary,
	sparkle_timer: float,
	texture_ready: bool = false,
	known_legacy_ready: Variant = null
) -> Array:
	var row: Dictionary = stakes.get("ember_row", {})
	var envelope: Dictionary = row.get("envelope", {})
	var currency: Dictionary = stakes.get("top_bar_currency_context", {})
	var chrome_ready: bool = TopBarChrome.texture() != null
	var legacy_ready: bool = bool(known_legacy_ready) if known_legacy_ready != null else (top_mini_renderer != null and top_mini_renderer.has_method("are_legacy_hwangyeok_textures_ready") and bool(top_mini_renderer.are_legacy_hwangyeok_textures_ready()))
	var chrome: Dictionary = TopBarChrome.build_layout(game_offset, game_size, gameplay_width, stakes.get("top_bar_hud_rects", {})) if chrome_ready and bool(stakes.get("ember_mode", false)) else {}
	return [
		game_offset,
		game_size,
		gameplay_width,
		player_score,
		boss_score,
		is_deuce,
		quality_scale,
		bool(stakes.get("player_can_win", false)),
		bool(stakes.get("boss_can_win", false)),
		sparkle_timer > 0.0,
		texture_ready,
		legacy_ready,
		chrome_ready, bool(chrome.get("left_plaque_visible", false)), bool(chrome.get("right_plaque_visible", false)),
		EmberTopBarMapHint.is_enabled() and bool(stakes.get("map_hint_route_enabled", true)),
		bool(stakes.get("map_hint_hover", false)), bool(stakes.get("map_hint_pressed", false)),
		EmberTopBarInfoHint.is_enabled() and bool(stakes.get("info_hint_route_enabled", true)),
		bool(stakes.get("info_hint_hover", false)), bool(stakes.get("info_hint_pressed", false)),
		stakes.get("top_bar_currency_renderer", null),
		currency.get("top_bar_currency_rect", Rect2()),
		currency.get("top_bar_currency_divider_x", 0.0),
		bool(currency.get("top_bar_currency_inside", false)),
		int(currency.get("gold_hud_amount", 0)),
		int(currency.get("tower_muhon_hud_amount", 0)),
		bool(currency.get("tower_muhon_hud_visible", false)),
		bool(stakes.get("ember_mode", false)),
		bool(row.get("rules_active", false)),
		int(row.get("player_current", 0)), int(row.get("boss_current", 0)),
		int(row.get("player_max", 0)), int(row.get("boss_max", 0)),
		bool(envelope.get("animating", false)),
		BattleRenderQuality.is_high_refresh_lod_active(),
	]


# boost fx host와 같은 lazy-attach 패턴: 트리 안의 실캔버스에서만 호스트를
# 만들고, 생성-부착 사이 프레임은 pending 강참조로 중복 생성을 막는다.
func _get_or_create_top_mini_retained_host(canvas: Object) -> Node2D:
	if not (canvas is Node2D):
		return null
	var parent: Node = canvas as Node
	if not parent.is_inside_tree():
		return null
	var existing: Node = parent.get_node_or_null(TOP_MINI_RETAINED_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion() and existing is Node2D:
		_top_mini_host_pending = null
		return existing
	# 스테일 pending 가드: 배틀 씬 teardown이 부착된 호스트를 해제한 뒤에도
	# pending 참조가 남을 수 있다(호스트가 그 씬의 마지막 HUD 프레임에
	# 만들어진 경우 등). freed 인스턴스는 'is' 타입 검사조차 "previously
	# freed instance" 에러를 내므로 반드시 is_instance_valid를 먼저 통과시킨다.
	if _top_mini_host_pending != null and not is_instance_valid(_top_mini_host_pending):
		_top_mini_host_pending = null
	if _top_mini_host_pending != null and not _top_mini_host_pending.is_queued_for_deletion() and _top_mini_host_pending is Node2D:
		return _top_mini_host_pending
	var host: Node2D = ScoreboardTopMiniRetainedHost.new()
	_top_mini_host_pending = host
	parent.call_deferred("add_child", host)
	return host


func draw_overlay(
	canvas: Node2D,
	hud_state,
	gameplay_width: float,
	gameplay_height: float,
	win_goal: int,
	fade_in_duration: float,
	draw_context: Dictionary = {},
	perf_logger: Object = null
) -> void:
	overlay_renderer.draw(
		canvas,
		hud_state,
		gameplay_width,
		gameplay_height,
		win_goal,
		fade_in_duration,
		draw_context,
		perf_logger
	)


func get_last_deduction_lod_trace() -> String:
	if overlay_renderer != null and overlay_renderer.has_method("get_last_deduction_lod_trace"):
		return str(overlay_renderer.get_last_deduction_lod_trace())
	return "inactive"


func get_last_deduction_lod_reason() -> String:
	if overlay_renderer != null and overlay_renderer.has_method("get_last_deduction_lod_reason"):
		return str(overlay_renderer.get_last_deduction_lod_reason())
	return "none"


func get_last_deduction_phase() -> String:
	if overlay_renderer != null and overlay_renderer.has_method("get_last_deduction_phase"):
		return str(overlay_renderer.get_last_deduction_phase())
	return ""
