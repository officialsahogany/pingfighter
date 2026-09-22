extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardTopMiniDeuceRenderer := preload("res://scripts/hud/scoreboard_top_mini_deuce_renderer.gd")
const ScoreboardTopMiniNormalRenderer := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")

const EmberTopMiniRowRenderer := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const EmberTopBarMapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const EmberTopBarInfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const EmberTopBarCurrencyTooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")
const TopBar := preload("res://scripts/hud/ember_top_bar_chrome.gd")

const BOARD_ASPECT := 3.585

var last_ember_row_draw_count := 0
var last_top_bar_draw_count := 0
var last_cloud_draw_count := 0
var last_map_hint_draw_count := 0
var last_info_hint_draw_count := 0

var deuce_renderer: Object = ScoreboardTopMiniDeuceRenderer.new()
var normal_renderer: Object = ScoreboardTopMiniNormalRenderer.new()


func supports_retained_parts() -> bool:
	return true


func peek_hwangyeok_textures() -> Dictionary:
	return {
		"top_bar": TopBar.texture(),
		"frame": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH
		),
		"glow": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH
		),
		"digits": ProjectResourceLoader.get_cached_texture(
			BattleCoreTexturePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH
		),
	}


func are_hwangyeok_textures_ready() -> bool:
	return are_legacy_hwangyeok_textures_ready() and TopBar.texture() != null


func are_legacy_hwangyeok_textures_ready() -> bool:
	var textures: Dictionary = peek_hwangyeok_textures()
	return (
		textures.get("frame", null) is Texture2D
		and textures.get("glow", null) is Texture2D
		and textures.get("digits", null) is Texture2D
	)


func draw(
	canvas: Node2D, game_offset: Vector2, game_size: Vector2, gameplay_width: float,
	player_score: int, boss_score: int, deuce_mode: bool, sparkle_timer: float,
	sparkle_duration: float, t: float, quality_scale: float = 1.0, stakes: Dictionary = {}
) -> void:
	var cost: Object = stakes.get("_top_mini_cost", null)
	var started: int = cost.clock() if cost != null else 0
	var parts_before: int = cost.redraw_sum() if started > 0 else 0
	if started > 0:
		cost.redrawing = true
	_draw_body(canvas, game_offset, game_size, gameplay_width, player_score, boss_score,
		deuce_mode, sparkle_timer, sparkle_duration, t, quality_scale, stakes)
	if cost != null:
		cost.finish_redraw(started, parts_before)


static func build_cloud_protected_rects(chrome: Dictionary, stakes: Dictionary, scale_factor: float, game_offset: Vector2, game_size: Vector2) -> Array[Rect2]:
	var protected: Array[Rect2] = []
	var hud_rects: Dictionary = stakes.get("top_bar_hud_rects", {})
	for hint: Dictionary in [EmberTopBarMapHint.build_layout(chrome, hud_rects), EmberTopBarInfoHint.build_layout(chrome, hud_rects)]:
		if not hint.is_empty():
			protected.append(hint.bounds)
	var row: Dictionary = stakes.get("ember_row", {}).duplicate()
	row["top_bar_layout"] = chrome
	for side: String in ["player", "boss"]:
		protected.append(EmberTopMiniRowRenderer.build_side_bounds(
			EmberTopMiniRowRenderer.build_side_layout(chrome.board_rect, scale_factor, game_offset, game_size, row, side)))
	return protected


# 상단 미니 띠 판 rect 정본(풀블리드 분기 + 불씨 띠 크롬 치환). 불씨 승리 FX
# (ember_victory_fx_host)가 회수 불씨의 출발점을 같은 값에서 뽑아야 실제로 그려진 불씨 줄에서
# 날아오른다. 드로우 경로가 그대로 쓰므로 새 컨테이너를 만들지 않는다(크롬은 메모이즈된 읽기전용,
# 비불씨 분기의 `{}` 는 종전과 같은 한 개).
static func resolve_top_bar_chrome(
	game_offset: Vector2,
	game_size: Vector2,
	gameplay_width: float,
	ember_mode: bool,
	hud_rects: Dictionary = {}
) -> Dictionary:
	if not ember_mode or TopBar.texture() == null:
		return {}
	return TopBar.build_layout(game_offset, game_size, gameplay_width, hud_rects)


static func resolve_box_rect(
	game_offset: Vector2,
	game_size: Vector2,
	gameplay_width: float,
	chrome: Dictionary = {}
) -> Rect2:
	if not chrome.is_empty():
		return chrome.board_rect
	var wide := PlayfieldWidthPolicy.is_full_bleed(gameplay_width)
	var box_height: float = max(30.0, floor(41.0 * game_size.x / maxf(0.001, gameplay_width)))
	if not wide:
		box_height = min(box_height, game_offset.y * 0.86)
	var box_width: float = box_height * BOARD_ASPECT
	var box_rect := Rect2(
		game_offset.x + (game_size.x - box_width) * 0.5,
		max(2.0, (game_offset.y - box_height) * 0.5),
		box_width,
		box_height
	)
	if wide:
		box_rect.position.y = game_offset.y
	return box_rect


func _draw_body(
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
	stakes: Dictionary = {}
) -> void:
	# Preserve the 11-argument entry point; only the retained host supplies this
	# private presentation selector in its owned stakes snapshot.
	var part := int(stakes.get("_retained_part", -1))
	var cost: Object = stakes.get("_top_mini_cost", null)
	if part == -1 or part == 1:
		last_ember_row_draw_count = 0
	if part <= 0:
		last_top_bar_draw_count = 0
		last_cloud_draw_count = 0
		last_map_hint_draw_count = 0
		last_info_hint_draw_count = 0
	# 이 draw 가 힌트를 안 그리면 클릭 사각도 사라져야 한다(모드 전환·띠 없음).
	if part <= 0:
		EmberTopBarMapHint.clear_hit_rect()
		EmberTopBarInfoHint.clear_hit_rect()
		EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_GOLD, Rect2())
		EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_MUHON, Rect2())
	if part == -1 or part == 1:
		EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_EMBER_PLAYER, Rect2())
		EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_EMBER_BOSS, Rect2())
	var wide := PlayfieldWidthPolicy.is_full_bleed(gameplay_width)
	if canvas == null or (game_offset.y < 20.0 and not wide):
		return

	var scale_factor: float = game_size.x / gameplay_width
	var chrome: Dictionary = resolve_top_bar_chrome(game_offset, game_size, gameplay_width,
		bool(stakes.get("ember_mode", false)), stakes.get("top_bar_hud_rects", {}))
	var box_rect := resolve_box_rect(game_offset, game_size, gameplay_width, chrome)
	if not chrome.is_empty():
		stakes = stakes.duplicate()
		stakes["top_bar_layout"] = chrome
		if part <= 0:
			last_top_bar_draw_count = TopBar.draw(canvas, chrome, TopBar.texture())
			last_cloud_draw_count = TopBar.draw_clouds(canvas, chrome, TopBar.texture(),
				build_cloud_protected_rects(chrome, stakes, scale_factor, game_offset, game_size))
		var currency_renderer: Object = stakes.get("top_bar_currency_renderer", null)
		var currency_context: Dictionary = stakes.get("top_bar_currency_context", {})
		if part <= 0 and currency_renderer != null and (bool(chrome.left_plaque_visible) or bool(currency_context.get("top_bar_currency_inside", false))):
			var currency_started: int = cost.clock() if cost != null else 0
			currency_renderer.draw_gold_hud(canvas, game_offset, game_size, stakes.get("top_bar_currency_context", {}))
			# 금화·무혼 호버 툴팁의 히트 사각 = 방금 그린 재화 레이아웃의 두 칸(그린 자리 = 호버 자리).
			if currency_renderer.has_method("build_currency_hud_layout"):
				var currency_layout: Dictionary = currency_renderer.build_currency_hud_layout(game_offset, game_size, currency_context)
				EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_GOLD, currency_layout.get("gold_rect", Rect2()))
				EmberTopBarCurrencyTooltip.publish_hit_rect(EmberTopBarCurrencyTooltip.KIND_MUHON, currency_layout.get("muhon_rect", Rect2()))
			if cost != null:
				cost.finish_section(5, currency_started)
		# 금화·무혼 명판 왼쪽의 "지도 M" 힌트(명판이 보일 때만, 같은 띠 높이).
		if part <= 0:
			last_map_hint_draw_count = EmberTopBarMapHint.draw(
				canvas, chrome, stakes.get("top_bar_hud_rects", {}),
				bool(stakes.get("map_hint_hover", false)), bool(stakes.get("map_hint_pressed", false)),
				bool(stakes.get("map_hint_route_enabled", true))
			)
		# 그 왼쪽의 "정보창 TAB" 힌트(지도 힌트 bounds 를 앵커로 쓰므로 지도 다음에 그린다).
		if part <= 0:
			last_info_hint_draw_count = EmberTopBarInfoHint.draw(
				canvas, chrome, stakes.get("top_bar_hud_rects", {}),
				bool(stakes.get("info_hint_hover", false)), bool(stakes.get("info_hint_pressed", false)),
				bool(stakes.get("info_hint_route_enabled", true))
			)
	if (part == -1 or part == 1) and bool(stakes.get("ember_mode", false)):
		var row_started: int = cost.clock() if cost != null else 0
		var row: Dictionary = stakes.get("ember_row", {})
		if not chrome.is_empty():
			row = row.duplicate()
			row["top_bar_layout"] = chrome
		last_ember_row_draw_count = EmberTopMiniRowRenderer.draw(
			canvas, box_rect, scale_factor, game_offset, game_size,
			row, quality_scale
		)
		# 불씨 호버 툴팁의 히트 사각 = 양옆 불꽃 줄 bounds(그린 줄이 없으면 빈 사각).
		if last_ember_row_draw_count > 0:
			for side: String in ["player", "boss"]:
				var side_layout: Dictionary = EmberTopMiniRowRenderer.build_side_layout(box_rect, scale_factor, game_offset, game_size, row, side)
				EmberTopBarCurrencyTooltip.publish_hit_rect(
					EmberTopBarCurrencyTooltip.KIND_EMBER_PLAYER if side == "player" else EmberTopBarCurrencyTooltip.KIND_EMBER_BOSS,
					EmberTopMiniRowRenderer.build_side_bounds(side_layout)
				)
		if cost != null:
			cost.finish_section(6, row_started)

	if part == 0 or part == 1:
		return
	var digits_started: int = cost.clock() if cost != null else 0
	var sparkle_progress := 0.0
	var sparkle_intensity := 0.0
	if sparkle_timer > 0.0:
		sparkle_progress = clamp(
			1.0 - sparkle_timer / max(0.001, sparkle_duration),
			0.0,
			1.0
		)
		sparkle_intensity = sin(sparkle_progress * PI)

	# deuce_mode 플래그가 배선되지 않은 호출자를 위한 폴백. 발동선은 룰 정본에서
	# 읽어야 한다(리터럴 4를 두면 7점제에서 4:4에 듀스 연출이 잘못 뜬다).
	var is_deuce := deuce_mode or (not bool(stakes.get("ember_mode", false)) and
		player_score >= MatchScoreState.DEUCE_TRIGGER
		and boss_score >= MatchScoreState.DEUCE_TRIGGER
		and player_score == boss_score
	)
	if is_deuce:
		deuce_renderer.draw(canvas, box_rect, scale_factor, t, sparkle_intensity, player_score, boss_score, quality_scale, stakes)
	elif bool(stakes.get("ember_run_projection", false)):
		normal_renderer.draw_ember_values(canvas, box_rect, scale_factor, sparkle_progress, sparkle_intensity, player_score, boss_score, quality_scale, stakes)
	else:
		normal_renderer.draw(canvas, box_rect, scale_factor, sparkle_progress, sparkle_intensity, player_score, boss_score, quality_scale, stakes)
	if cost != null:
		cost.finish_section(7, digits_started)
