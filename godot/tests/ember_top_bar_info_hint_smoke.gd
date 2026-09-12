extends SceneTree

# 상단 띠 "정보창 TAB" 힌트 씰(사용자 요청 9/12: 지도 M 힌트 왼쪽에 상반신 실루엣 + TAB).
# - 베이크: 절차 실루엣 조각(머리/어깨 채움, 셀 여백 투명, 위가 아래보다 밝음) + 밉맵 CanvasTexture.
# - 레이아웃: 지도 힌트 왼쪽·같은 띠 높이·레터박스 안. 지도 힌트가 꺼지면 명판에 직접 앵커.
#   여백 부족/충돌 = 통째로 숨김(지도 힌트는 무관).
# - 생산 경로: draw_top_mini → 리테인드 호스트 → 두 힌트 draw. idle 6드로우, 호버 8드로우.
# - 클릭: 캐릭터 정보 라우터 press-arm → release-open 이 TAB 과 같은 open() 을 부른다.
# - GRT-063: 전투 부트 소유자(지도 힌트 스텝 바로 뒤).

const Hint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const MapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const FlameCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Router := preload("res://scripts/core/battle_character_info_input_router.gd")

const ACCEPTANCE_VIEW := Vector2(2020, 1246)
# 그림자 판 1 + 실루엣 1 + 키캡 판 2 + 글자 2.
const EXPECTED_HINT_DRAWS := 6
const EXPECTED_HOVER_DRAWS := 8


class FakeRegistry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object:
		return entries.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return entries.get(key, null)


class FakeCharacterInfo:
	extends RefCounted
	var open_calls := 0
	func open(_owner: Object, _registry: Object) -> void:
		open_calls += 1


class ProductionCanvas:
	extends Node2D
	var board: Object = null
	var game: Dictionary = {}
	var stakes: Dictionary = {}
	func _draw() -> void:
		board.draw_top_mini(self, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes)


var checks := 0
var failures: Array[String] = []
var _modules: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	preload("res://scripts/hud/pillar_hud_retained_host.gd")._enabled = null
	_verify_bake()
	_verify_layout_geometry()
	_verify_boot_owner_contract()
	await _verify_production_draw_hover_and_click()
	Flags.debug_clear_vertical_slice_override()
	if failures.is_empty():
		print("EMBER_INFO_HINT_SEALS bake=PASS layout=PASS boot_owner=PASS retained_draw=PASS hover_press=PASS click=PASS")
		print("ember_top_bar_info_hint_smoke: ok checks=%d" % checks)
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_info_hint_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
	quit(1)


func _verify_bake() -> void:
	Hint.reset_cache_for_test()
	check(Hint.texture() == null and not Hint.is_enabled(), "cold cache is empty and disabled (lookup only)")
	check(Hint.prewarm_step(), "silhouette bakes in one ladder step")
	var texture: Texture2D = Hint.texture()
	check(texture is CanvasTexture and (texture as CanvasTexture).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "silhouette is a linear+mipmap CanvasTexture over the NEAREST canvas")
	if not (texture is CanvasTexture):
		return
	var image: Image = (texture as CanvasTexture).diffuse_texture.get_image()
	check(image != null and image.get_size() == Vector2i(Hint.SILHOUETTE_CELL, Hint.SILHOUETTE_CELL) and image.has_mipmaps(), "128px cell with mipmaps")
	if image == null:
		return
	var head := image.get_pixelv(Vector2i(Hint.SILHOUETTE_HEAD_CENTER))
	var shoulder := image.get_pixelv(Vector2i(64, 100))
	var neck_gap := image.get_pixelv(Vector2i(64, 70))
	var corner := image.get_pixelv(Vector2i(2, 2))
	var side := image.get_pixelv(Vector2i(12, 40))
	check(head.a > 0.99 and shoulder.a > 0.99, "head and shoulders are filled")
	check(neck_gap.a < 0.05, "the head is separated from the shoulders (user-icon read)")
	check(corner.a == 0.0 and side.a == 0.0, "cell margins and the area beside the head stay transparent")
	check(head.get_luminance() > shoulder.get_luminance(), "vertical gradient: top brighter than bottom")
	var edge := image.get_pixelv(Vector2i(64, 116))
	check(edge.a > 0.5 and edge.get_luminance() < shoulder.get_luminance(), "inner rim shading darkens toward the silhouette edge")
	check(Hint.is_enabled(), "baked = enabled (no feature flag: the info overlay exists in every battle)")


func _verify_layout_geometry() -> void:
	MapHint.reset_cache_for_test()
	MapHint.prewarm()
	Flags.debug_set_vertical_slice_enabled(true)
	for view: Vector2 in [ACCEPTANCE_VIEW, Vector2(1920, 1080), Vector2(2560, 1440)]:
		var game: Dictionary = Layout.new().build_game_layout(view, 760, 750)
		var hud_rects := {"left": [], "right": []}
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 760.0, hud_rects)
		var map_layout: Dictionary = MapHint.build_layout(chrome, hud_rects)
		var layout: Dictionary = Hint.build_layout(chrome, hud_rects)
		check(not map_layout.is_empty() and not layout.is_empty(), "both hints fit " + str(view))
		if layout.is_empty() or map_layout.is_empty():
			continue
		var scale: float = float(chrome.scale)
		var bounds: Rect2 = layout.bounds
		var icon: Rect2 = layout.icon_rect
		var keycap: Rect2 = layout.keycap_rect
		var well: Rect2 = chrome.currency_rect
		check(bool(layout.anchored_to_map), "anchored to the map hint " + str(view))
		check(absf((map_layout.bounds as Rect2).position.x - bounds.end.x - Hint.RAIL_SOURCE_GAP * scale) < 0.01, "sits RAIL_GAP left of the map hint " + str(view))
		check(bounds.end.x <= game.game_offset.x and bounds.position.x >= MapHint.SCREEN_EDGE_SOURCE_MARGIN * scale, "stays in the left letterbox with the edge margin " + str(view))
		check(icon.end.x < keycap.position.x, "silhouette left of the TAB keycap " + str(view))
		check(absf(icon.get_center().y - well.get_center().y) < 0.01 and absf(keycap.get_center().y - well.get_center().y) < 0.01, "centered on the plaque well " + str(view))
		check(absf(icon.size.y - Hint.ICON_SOURCE_SIZE * scale) < 0.001 and absf(keycap.size.y - Hint.KEYCAP_SOURCE_HEIGHT * scale) < 0.001, "sizes scale with the chrome " + str(view))
		check(keycap.size.x > (map_layout.keycap_rect as Rect2).size.x, "TAB keycap is wider than the M keycap " + str(view))
		check(not bounds.intersects(map_layout.bounds), "no overlap with the map hint " + str(view))
		var colliding := {"left": [Rect2(icon.get_center(), Vector2(4, 4))], "right": []}
		check(Hint.build_layout(chrome, colliding).is_empty() and not MapHint.build_layout(chrome, colliding).is_empty(), "a collision on the info hint hides only the info hint " + str(view))
	# 지도 힌트가 꺼지면(플래그 OFF) 정보창 힌트가 명판 바로 왼쪽으로 당겨진다.
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size)
	Flags.debug_set_vertical_slice_enabled(false)
	var solo: Dictionary = Hint.build_layout(chrome)
	Flags.debug_set_vertical_slice_enabled(true)
	check(not solo.is_empty() and not bool(solo.anchored_to_map), "map hint OFF = info hint anchors to the plaque")
	if not solo.is_empty():
		check(absf((chrome.left_plaque_rect as Rect2).position.x - (solo.bounds as Rect2).end.x - MapHint.PLAQUE_SOURCE_GAP * scale_of(chrome)) < 0.01, "plaque anchor keeps the plaque gap")
	check(Hint.build_layout(Chrome.build_layout(Vector2(46, 45), Vector2(668, 660))).is_empty(), "no plaque = no info hint")
	check(Hint.build_layout({}).is_empty(), "empty chrome = empty layout")


func scale_of(chrome: Dictionary) -> float:
	return float(chrome.get("scale", 0.0))


func _verify_boot_owner_contract() -> void:
	var boot_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	var step_index: int = boot_source.find("func prewarm_runtime_perk_overlay_assets_step(")
	var map_index: int = boot_source.find("EmberTopBarMapHint.prewarm_step()", step_index)
	var info_index: int = boot_source.find("EmberTopBarInfoHint.prewarm_step()", step_index)
	var ward_index: int = boot_source.find("PerkFusionSpellbreakerWardTextureCache.prewarm_step()", step_index)
	check(step_index >= 0 and info_index > map_index and map_index > step_index, "the battle boot step bakes the info hint right after the map hint (GRT-063)")
	check(ward_index > info_index, "the info hint bake sits before the ward ladder")
	var mini_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_top_mini_renderer.gd")
	check(mini_source.find("EmberTopBarInfoHint.draw(") > mini_source.find("EmberTopBarMapHint.draw("), "the top mini renderer draws the info hint after the map hint (anchor order)")
	var board_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_renderer.gd")
	var key_index: int = board_source.find("func _build_top_mini_state_key(")
	check(key_index > 0 and board_source.find("info_hint_hover", key_index) > key_index, "the retained key carries the info hint hover/press bits (GRT-020)")


func _verify_production_draw_hover_and_click() -> void:
	if Loader.load_imported_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) == null:
		check(false, "top bar chrome texture is required for the production leg")
		return
	Hint.reset_cache_for_test()
	Hint.prewarm()
	MapHint.reset_cache_for_test()
	MapHint.prewarm()
	FlameCache.prewarm()
	Flags.debug_set_vertical_slice_enabled(true)
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var board := Board.new()
	var canvas := ProductionCanvas.new()
	canvas.board = board
	canvas.game = game
	root.add_child(canvas)
	var owner := Node.new()
	root.add_child(owner)
	var stakes := {
		"ember_mode": true,
		"top_bar_hud_rects": {"left": [], "right": []},
		"top_bar_currency_context": {"gold_hud_amount": 450, "tower_muhon_hud_amount": 14, "tower_muhon_hud_visible": true},
	}
	canvas.stakes = stakes
	canvas.queue_redraw()
	await _settle()
	var host: Node = canvas.get_node_or_null("TopMiniScoreboardRetainedHost")
	check(host != null and host.is_inside_tree(), "production entry attached the retained host")
	if host == null:
		return
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes.duplicate(true))
	await _settle()
	check(board.top_mini_renderer.last_info_hint_draw_count == EXPECTED_HINT_DRAWS, "idle production pass draws shadow + silhouette + keycap + glyph (%d)" % board.top_mini_renderer.last_info_hint_draw_count)
	check(board.top_mini_renderer.last_map_hint_draw_count == 5, "the map hint still draws beside it")
	var expected: Dictionary = Hint.build_layout(Chrome.build_layout(game.game_offset, game.game_size, 760.0, stakes.top_bar_hud_rects), stakes.top_bar_hud_rects)
	var hit_rect: Rect2 = board.get_info_hint_hit_rect()
	check(hit_rect.has_area() and hit_rect.is_equal_approx(expected.bounds), "draw publishes the info hint bounds as its hit rect")
	check(not hit_rect.intersects(board.get_map_hint_hit_rect()), "info and map hit rects do not overlap")

	# 호버/프레스: 정보창 힌트 위의 포인터는 정보창 힌트만 밝힌다.
	var idle_key: Array = _key(board, game, stakes)
	board.debug_map_hint_pointer_override = (expected.icon_rect as Rect2).get_center()
	var stakes_hover: Dictionary = stakes.duplicate(true)
	var redraws_before: int = host.redraw_request_count
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_hover)
	await _settle()
	check(bool(stakes_hover.get("info_hint_hover", false)) and not bool(stakes_hover.get("map_hint_hover", true)), "pointer over the silhouette = info hover only")
	check(_key(board, game, stakes_hover) != idle_key and host.redraw_request_count == redraws_before + 1, "info hover invalidates the key exactly once")
	check(board.top_mini_renderer.last_info_hint_draw_count == EXPECTED_HOVER_DRAWS and board.top_mini_renderer.last_map_hint_draw_count == 5, "info hover adds the glow layers to the info hint only")
	board.debug_map_hint_pressed_override = true
	var stakes_pressed: Dictionary = stakes.duplicate(true)
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_pressed)
	await _settle()
	check(bool(stakes_pressed.get("info_hint_pressed", false)) and _key(board, game, stakes_pressed) != _key(board, game, stakes_hover), "press flips the key again")
	check(board.top_mini_renderer.last_info_hint_draw_count == EXPECTED_HOVER_DRAWS, "pressed keeps the glow")
	board.debug_map_hint_pressed_override = false
	board.debug_map_hint_pointer_override = Vector2(4.0, 4.0)
	var stakes_out: Dictionary = stakes.duplicate(true)
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_out)
	await _settle()
	check(not bool(stakes_out.get("info_hint_hover", true)) and board.top_mini_renderer.last_info_hint_draw_count == EXPECTED_HINT_DRAWS, "hover exit returns to idle")
	board.set_top_mini_visible(canvas, false)
	check(board.get_info_hint_hit_rect() == Rect2(), "hidden host exposes no info hit rect")
	board.set_top_mini_visible(canvas, true)

	# 라우터 클릭: TAB 과 같은 open() 경로.
	var registry := FakeRegistry.new()
	registry.entries["scoreboard_renderer"] = board
	var info := FakeCharacterInfo.new()
	_modules = {"character_info_overlay": info}
	var getter := Callable(self, "_get_module")
	var router := Router.new()
	var center: Vector2 = (expected.icon_rect as Rect2).get_center()
	var map_center: Vector2 = board.get_map_hint_hit_rect().get_center()
	check(router.handle_open_shortcut(_mouse(center, true), owner, registry, getter, ACCEPTANCE_VIEW), "press on the silhouette arms")
	check(router.is_hint_press_armed() and info.open_calls == 0, "press alone does not open")
	check(router.handle_open_shortcut(_mouse(center, false), owner, registry, getter, ACCEPTANCE_VIEW) and info.open_calls == 1, "release on the silhouette opens the character info overlay")
	check(router.handle_open_shortcut(_mouse((expected.keycap_rect as Rect2).get_center(), true), owner, registry, getter, ACCEPTANCE_VIEW) and router.handle_open_shortcut(_mouse((expected.keycap_rect as Rect2).get_center(), false), owner, registry, getter, ACCEPTANCE_VIEW) and info.open_calls == 2, "the TAB keycap is clickable too")
	check(router.handle_open_shortcut(_mouse(center, true), owner, registry, getter, ACCEPTANCE_VIEW) and router.handle_open_shortcut(_mouse(Vector2(4.0, 4.0), false), owner, registry, getter, ACCEPTANCE_VIEW) and info.open_calls == 2, "release outside cancels")
	check(not router.handle_open_shortcut(_mouse(map_center, true), owner, registry, getter, ACCEPTANCE_VIEW), "a press on the neighbouring map hint is not ours (falls through to the map router)")
	check(not router.handle_open_shortcut(_mouse(map_center, false), owner, registry, getter, ACCEPTANCE_VIEW), "unarmed release is not ours")
	var right := _mouse(center, true)
	right.button_index = MOUSE_BUTTON_RIGHT
	check(not router.handle_open_shortcut(right, owner, registry, getter, ACCEPTANCE_VIEW), "right button never arms")
	board.set_top_mini_visible(canvas, false)
	check(not router.handle_open_shortcut(_mouse(center, true), owner, registry, getter, ACCEPTANCE_VIEW), "a hidden hint cannot be clicked")
	board.set_top_mini_visible(canvas, true)
	var tab := InputEventKey.new()
	tab.pressed = true
	tab.keycode = KEY_TAB
	check(router.handle_open_shortcut(tab, owner, registry, getter, ACCEPTANCE_VIEW) and info.open_calls == 3, "the TAB key still opens the overlay")
	var bare := FakeRegistry.new()
	check(not router.handle_open_shortcut(_mouse(center, true), owner, bare, getter, ACCEPTANCE_VIEW), "no scoreboard renderer = not ours")

	board.debug_map_hint_pointer_override = null
	root.remove_child(owner)
	owner.free()
	root.remove_child(canvas)
	canvas.free()


func _get_module(key: String) -> Object:
	return _modules.get(key, null)


func _mouse(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	event.global_position = position
	return event


func _key(board: Object, game: Dictionary, stakes: Dictionary) -> Array:
	return board._build_top_mini_state_key(game.game_offset, game.game_size, 760.0, 2, 1, false, 1.0, stakes, 0.0, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
