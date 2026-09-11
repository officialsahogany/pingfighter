extends SceneTree

# 상단 띠 "지도 M" 힌트 씰(사용자 결정 9/12: 좌측 필러 중단 힌트 대신 금화·무혼 명판 왼쪽).
# - 프리웜: 캐시 조회 전용 + 밉맵 CanvasTexture(NEAREST 캔버스 위 축소 품질).
# - 레이아웃: 명판 바깥 끝 왼쪽·같은 띠 높이·레터박스 안. 명판 없음/충돌/여백 부족 = 통째로 숨김.
# - 생산 경로: scoreboard_renderer 리테인드 호스트 _draw → top_mini_renderer.draw → 힌트 draw.
#   플래그 OFF / 텍스처 미준비 = 0 드로우(RED 대조).
# - GRT-063: 전투 부트 소유자(불씨 사다리 뒤, 결계 사다리 앞).

const Hint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const ACCEPTANCE_VIEW := Vector2(2020, 1246)
# 아이콘 1 + 키캡 판 2 + 글자(외곽선/본문) 2.
const EXPECTED_HINT_DRAWS := 5

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_prewarm_and_enable_gate()
	_verify_layout_geometry()
	_verify_boot_owner_contract()
	await _verify_production_retained_draw_path()
	Flags.debug_clear_vertical_slice_override()
	if failures.is_empty():
		print("EMBER_MAP_HINT_SEALS prewarm=PASS layout=PASS boot_owner=PASS retained_draw=PASS")
		print("ember_top_bar_map_hint_smoke: ok checks=%d" % checks)
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_map_hint_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
	quit(1)


func _verify_prewarm_and_enable_gate() -> void:
	Hint.reset_cache_for_test()
	Flags.debug_set_vertical_slice_enabled(true)
	check(Hint.texture() == null, "cold cache starts empty (lookup only, never loads)")
	check(not Hint.is_enabled(), "flag ON without a prewarmed icon stays hidden (fail-closed, GRT-004)")
	check(Hint.prewarm_step(), "the 256px icon prewarms in one ladder step")
	check(Hint.is_prewarmed(), "prewarm receipt")
	var texture: Texture2D = Hint.texture()
	check(texture is CanvasTexture, "icon is wrapped in a CanvasTexture so the NEAREST battle canvas cannot alias it")
	if texture is CanvasTexture:
		var wrapped: CanvasTexture = texture
		check(wrapped.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "CanvasTexture forces linear+mipmap sampling")
		var diffuse: Texture2D = wrapped.diffuse_texture
		check(diffuse != null and diffuse.get_size() == Vector2(256, 256), "diffuse keeps the accepted 256px imagegen icon")
		check(diffuse != null and diffuse.get_image() != null and diffuse.get_image().has_mipmaps(), "diffuse carries generated mipmaps")
	check(Hint.is_enabled(), "flag ON + prewarmed icon = enabled")
	Flags.debug_set_vertical_slice_enabled(false)
	check(not Hint.is_enabled(), "flag OFF hides the hint even with the icon ready")
	Flags.debug_set_vertical_slice_enabled(true)


func _verify_layout_geometry() -> void:
	for view: Vector2 in [ACCEPTANCE_VIEW, Vector2(1920, 1080), Vector2(2560, 1440)]:
		var game: Dictionary = Layout.new().build_game_layout(view, 760, 750)
		var hud_rects := {"left": [], "right": []}
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 760.0, hud_rects)
		check(bool(chrome.get("left_plaque_visible", false)), "fixture exposes the left plaque " + str(view))
		var layout: Dictionary = Hint.build_layout(chrome, hud_rects)
		check(not layout.is_empty(), "hint fits left of the plaque " + str(view))
		if layout.is_empty():
			continue
		var scale: float = float(chrome.scale)
		var plaque: Rect2 = chrome.left_plaque_rect
		var well: Rect2 = chrome.currency_rect
		var bounds: Rect2 = layout.bounds
		var icon: Rect2 = layout.icon_rect
		var keycap: Rect2 = layout.keycap_rect
		check(bounds.end.x < plaque.position.x, "hint ends before the plaque's outer end " + str(view))
		check(absf(plaque.position.x - bounds.end.x - Hint.PLAQUE_SOURCE_GAP * scale) < 0.01, "plaque gap scales with the chrome " + str(view))
		check(bounds.end.x <= game.game_offset.x, "hint stays wholly in the left letterbox (no 80px inset, no playfield overlap) " + str(view))
		check(bounds.position.x >= Hint.SCREEN_EDGE_SOURCE_MARGIN * scale, "hint keeps the screen-edge margin " + str(view))
		check(icon.end.x < keycap.position.x, "icon sits left of the M keycap " + str(view))
		check(absf(icon.get_center().y - well.get_center().y) < 0.01, "icon centered on the plaque well " + str(view))
		check(absf(keycap.get_center().y - well.get_center().y) < 0.01, "keycap centered on the plaque well " + str(view))
		check(absf(icon.size.x - icon.size.y) < 0.001 and absf(icon.size.y - Hint.ICON_SOURCE_SIZE * scale) < 0.001, "icon is a square scaled by the chrome " + str(view))
		check(absf(keycap.size.y - Hint.KEYCAP_SOURCE_HEIGHT * scale) < 0.001, "keycap height scales with the chrome " + str(view))
		check(int(layout.font_size) == maxi(8, int(round(Hint.KEYCAP_FONT_SOURCE_SIZE * scale))), "keycap glyph size scales with the chrome " + str(view))
		check(bounds.position.y > 0.0 and bounds.end.y < game.game_offset.y, "hint stays inside the top letterbox band " + str(view))
		# 왼쪽 HUD 사각과 겹치면 통째로 숨긴다(잘라 그리지 않는다). 멀리 있는 사각은 무관.
		var colliding := {"left": [Rect2(bounds.position + bounds.size * 0.5, Vector2(4, 4))], "right": []}
		check(Hint.build_layout(chrome, colliding).is_empty(), "left HUD collision hides the whole hint " + str(view))
		var distant := {"left": [Rect2(Vector2(4, game.game_offset.y + 400), Vector2(40, 40))], "right": []}
		check(not Hint.build_layout(chrome, distant).is_empty(), "a distant left HUD rect leaves the hint alone " + str(view))
	# 명판이 못 들어가는 폭(offset.x=46)과 띠 자체가 없는 760x750 은 힌트도 없다.
	check(Hint.build_layout(Chrome.build_layout(Vector2(46, 45), Vector2(668, 660))).is_empty(), "no plaque = no hint")
	var square: Dictionary = Layout.new().build_game_layout(Vector2(760, 750), 760, 750)
	check(Hint.build_layout(Chrome.build_layout(square.game_offset, square.game_size)).is_empty(), "760x750 without a letterbox hides the hint")
	check(Hint.build_layout({}).is_empty(), "empty chrome = empty layout")


func _verify_boot_owner_contract() -> void:
	var boot_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	var step_index: int = boot_source.find("func prewarm_runtime_perk_overlay_assets_step(")
	var ember_index: int = boot_source.find("EmberPresentationTextureCache.prewarm_step()", step_index)
	var hint_index: int = boot_source.find("EmberTopBarMapHint.prewarm_step()", step_index)
	var ward_index: int = boot_source.find("PerkFusionSpellbreakerWardTextureCache.prewarm_step()", step_index)
	check(step_index >= 0 and hint_index > step_index, "the battle boot step must own the map hint icon prewarm (GRT-063)")
	check(hint_index > ember_index and ember_index > 0, "the hint prewarm sits after the ember bake ladder")
	check(ward_index > hint_index and ward_index > 0, "the hint prewarm sits before the ward bake ladder")
	var mini_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_top_mini_renderer.gd")
	check(mini_source.find("EmberTopBarMapHint.draw(canvas, chrome") > 0, "the top mini renderer draws the hint from the chrome layout")
	var board_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_renderer.gd")
	var key_index: int = board_source.find("func _build_top_mini_state_key(")
	check(key_index > 0 and board_source.find("EmberTopBarMapHint.is_enabled()", key_index) > key_index, "the retained state key carries the hint enable gate (GRT-020)")


func _verify_production_retained_draw_path() -> void:
	if Loader.load_imported_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) == null:
		check(false, "top bar chrome texture is required for the production draw leg")
		return
	Hint.reset_cache_for_test()
	Hint.prewarm()
	Flags.debug_set_vertical_slice_enabled(true)
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var board := Board.new()
	var host := Host.new()
	root.add_child(host)
	var stakes := {
		"ember_mode": true,
		"top_bar_hud_rects": {"left": [], "right": []},
		"top_bar_currency_context": {"gold_hud_amount": 450, "tower_muhon_hud_amount": 14, "tower_muhon_hud_visible": true},
	}
	var args: Array = [game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes]
	var enabled_key: Array = _key(board, game, stakes)
	host.update_state(board.top_mini_renderer, args, enabled_key, false)
	await _settle()
	check(host.draw_invocation_count >= 1, "retained host _draw dispatched")
	check(board.top_mini_renderer.last_top_bar_draw_count > 0, "chrome drew in the same pass")
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HINT_DRAWS, "production pass draws icon + keycap + glyph (%d)" % board.top_mini_renderer.last_map_hint_draw_count)

	# RED 대조 1: 플래그 OFF → 상태 키가 바뀌어 다시 그리고, 힌트 드로우 0.
	Flags.debug_set_vertical_slice_enabled(false)
	var disabled_key: Array = _key(board, game, stakes)
	check(disabled_key != enabled_key, "flag flip invalidates the retained key")
	var redraws_before: int = host.redraw_request_count
	host.update_state(board.top_mini_renderer, args, disabled_key, false)
	await _settle()
	check(host.redraw_request_count == redraws_before + 1, "flag flip requests exactly one redraw")
	check(board.top_mini_renderer.last_map_hint_draw_count == 0, "flag OFF draws no hint")
	check(board.top_mini_renderer.last_top_bar_draw_count > 0, "flag OFF keeps the chrome")

	# RED 대조 2: 플래그 ON 인데 아이콘 미준비 → 0 드로우(조용한 폴백 아님, 키가 갈린다).
	Flags.debug_set_vertical_slice_enabled(true)
	Hint.reset_cache_for_test()
	var cold_key: Array = _key(board, game, stakes)
	check(cold_key != enabled_key and cold_key == disabled_key, "missing icon disables the key like flag OFF")
	host.update_state(board.top_mini_renderer, args, cold_key, false)
	await _settle()
	check(board.top_mini_renderer.last_map_hint_draw_count == 0, "unprewarmed icon draws no hint")

	# 복구: 다시 프리웜하면 키가 돌아오고 힌트가 돌아온다.
	Hint.prewarm()
	host.update_state(board.top_mini_renderer, args, _key(board, game, stakes), false)
	await _settle()
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HINT_DRAWS, "re-prewarm restores the hint")

	# 명판이 없는 폭에서는 힌트도 0(크롬은 끝마감으로 닫힌다).
	var narrow_args: Array = args.duplicate()
	narrow_args[0] = Vector2(46, 45)
	narrow_args[1] = Vector2(668, 660)
	host.update_state(board.top_mini_renderer, narrow_args, ["narrow"], false)
	await _settle()
	check(board.top_mini_renderer.last_top_bar_draw_count > 0 and board.top_mini_renderer.last_map_hint_draw_count == 0, "no plaque width draws chrome but no hint")
	root.remove_child(host)
	host.free()


func _key(board: Object, game: Dictionary, stakes: Dictionary) -> Array:
	return board._build_top_mini_state_key(game.game_offset, game.game_size, 760.0, 2, 1, false, 1.0, stakes, 0.0, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
