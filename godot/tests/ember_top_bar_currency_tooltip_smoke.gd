extends SceneTree

# 상단 띠 금화·무혼·불씨 호버 툴팁 씰(사용자 요청 9/12).
# - 히트 사각: 생산 draw_top_mini(리테인드 호스트 경로)가 금화/무혼 = 재화 레이아웃 두 칸,
#   불씨 = 양옆 불꽃 줄 bounds 를 발행한다(그린 자리 = 호버 자리). 서로·힌트와 안 겹친다.
# - 호버: 포인터 시임을 각 사각 가운데에 두면 그 종류만 판정되고, 판은 띠 아래·화면 안에 그려진다.
#   리테인드 키는 호버로 바뀌지 않는다(툴팁은 즉시 경로). 이탈/숨김/비불씨 모드 = 판 없음.
# - 단계: 판은 필러 단계(draw_top_mini)가 아니라 HUD 오버레이 단계(draw_top_bar_tooltip_overlay)에서 그린다.
#   필러 단계에서 그리면 뒤의 플레이필드가 덮는다(코덱스 리뷰 9/12). 씰은 draw_top_mini 만 돌린 프레임의 드로우 0 과
#   battle_scene_drawer 소스의 호출 순서(플레이필드 → HUD 오버레이 → 툴팁)를 함께 본다.
# - 정책: 툴팁이 떠 있는 프레임은 pillar_hud_retained_policy 가 인라인을 요구한다.
# - 문구: 7개 언어 키 전부 존재, 본문 wrap 은 공백 없는 CJK 문장도 폭 안으로 접는다.
# - 역방향: 히트 사각을 비우면 같은 포인터로도 판정 "" / 판 0 드로우.

const Tooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const MapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const InfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Policy := preload("res://scripts/hud/pillar_hud_retained_policy.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const FlameCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")

const ACCEPTANCE_VIEW := Vector2(2020, 1246)
const LOCALES := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]
const KEYS := ["gold.title", "gold.value", "gold.body", "muhon.title", "muhon.value", "muhon.body", "ember.value",
	"ember_player.title", "ember_player.body", "ember_boss.title", "ember_boss.body"]


class ProductionCanvas:
	extends Node2D
	var board: Object = null
	var game: Dictionary = {}
	var stakes: Dictionary = {}
	var overlay_phase := true
	var pillar_phase_draw_count := -1
	func _draw() -> void:
		# 생산 순서: 필러 단계(draw_top_mini) → 플레이필드 → HUD 오버레이 단계(툴팁).
		board.draw_top_mini(self, game.game_offset, game.game_size, 760.0, 7, 3, false, 0.0, 0.35, 0.0, 1.0, stakes)
		pillar_phase_draw_count = int(board.last_top_bar_tooltip_draw_count)
		if overlay_phase:
			board.draw_top_bar_tooltip_overlay(self)


var checks := 0
var failures: Array[String] = []
var _modules: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	preload("res://scripts/hud/pillar_hud_retained_host.gd")._enabled = null
	_verify_copy_and_wrap()
	await _verify_production_hit_rects_and_hover()
	Flags.debug_clear_vertical_slice_override()
	if failures.is_empty():
		print("EMBER_CURRENCY_TOOLTIP_SEALS copy=PASS wrap=PASS hit_rects=PASS hover=PASS key_stable=PASS overlay_phase=PASS policy=PASS reverse=PASS")
		print("ember_top_bar_currency_tooltip_smoke: ok checks=%d" % checks)
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_currency_tooltip_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
	quit(1)


func _verify_copy_and_wrap() -> void:
	for locale: String in LOCALES:
		var table: Dictionary = LanguageSettingsData.TEXT.get(locale, {})
		var missing: Array[String] = []
		for key: String in KEYS:
			var full: String = "hud.top_bar.tooltip." + key
			if not table.has(full) or str(table[full]).strip_edges() == "":
				missing.append(full)
		check(missing.is_empty(), "locale %s carries every tooltip key (missing %s)" % [locale, str(missing)])
	var korean: Dictionary = LanguageSettingsData.TEXT.get("ko", {})
	for key: String in KEYS:
		check(not str(korean.get("hud.top_bar.tooltip." + key, "")).contains("—"), "korean copy has no em dash: " + key)
	var stakes := {"top_bar_currency_context": {"gold_hud_amount": 1234, "tower_muhon_hud_amount": 56},
		"ember_row": {"player_current": 7, "player_max": 9, "boss_current": 3, "boss_max": 3}}
	var gold: Dictionary = Tooltip.build_tooltip_data(Tooltip.KIND_GOLD, stakes)
	var ember_player: Dictionary = Tooltip.build_tooltip_data(Tooltip.KIND_EMBER_PLAYER, stakes)
	var ember_boss: Dictionary = Tooltip.build_tooltip_data(Tooltip.KIND_EMBER_BOSS, stakes)
	check(str(gold.value).contains("1234") or str(gold.value).contains("1,234"), "gold value line carries the balance")
	check(str(ember_player.value) == "7 / 9" and str(ember_boss.value) == "3 / 3", "ember value lines read current / max")
	check(Tooltip.build_tooltip_data("nope", stakes).is_empty(), "unknown kind = no data")
	var font: Font = ThemeDB.fallback_font
	if font == null:
		check(false, "fallback font is required for wrap checks")
		return
	var spaced: Array[String] = Tooltip.wrap_text(font, str(gold.body), 13, 260.0, Tooltip.MAX_BODY_LINES)
	check(spaced.size() >= 2 and spaced.size() <= Tooltip.MAX_BODY_LINES, "korean body wraps into several lines within the budget (%d)" % spaced.size())
	for line: String in spaced:
		check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x <= 260.0 + 0.5, "wrapped line fits the width: " + line)
	var cjk := "登塔途中积攒的货币。用于商店购买和守护灵泉。在路线选择画面用球击中金币拾取物即可获得。"
	var cjk_lines: Array[String] = Tooltip.wrap_text(font, cjk, 13, 200.0, Tooltip.MAX_BODY_LINES)
	check(cjk_lines.size() >= 2, "a space-less CJK sentence still wraps (%d lines)" % cjk_lines.size())
	var rejoined := ""
	for line: String in cjk_lines:
		check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x <= 200.0 + 0.5, "CJK line fits the width: " + line)
		rejoined += line
	check(rejoined == cjk, "character wrapping loses no glyphs")


func _verify_production_hit_rects_and_hover() -> void:
	if Loader.load_imported_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) == null:
		check(false, "top bar chrome texture is required for the production leg")
		return
	Tooltip.reset_for_test()
	MapHint.reset_cache_for_test()
	MapHint.prewarm()
	InfoHint.reset_cache_for_test()
	InfoHint.prewarm()
	FlameCache.prewarm()
	Flags.debug_set_vertical_slice_enabled(true)
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var board := Board.new()
	var hud := Hud.new()
	var canvas := ProductionCanvas.new()
	canvas.board = board
	canvas.game = game
	root.add_child(canvas)
	var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 760.0, {"left": [], "right": []})
	var currency_context := {"gold_hud_amount": 1234, "tower_muhon_hud_amount": 56, "tower_muhon_hud_visible": true,
		"top_bar_currency_rect": chrome.currency_rect, "top_bar_currency_divider_x": chrome.currency_divider_x, "height": 750.0}
	var stakes := {
		"ember_mode": true,
		"top_bar_hud_rects": {"left": [], "right": []},
		"top_bar_currency_context": currency_context,
		"top_bar_currency_renderer": hud,
		"ember_row": {"rules_active": true, "player_current": 7, "player_max": 9, "boss_current": 3, "boss_max": 3,
			"envelope": {}, "event": {}, "final": false},
	}
	canvas.stakes = stakes
	canvas.queue_redraw()
	await _settle()
	var host: Node = canvas.get_node_or_null("TopMiniScoreboardRetainedHost")
	check(host != null and host.is_inside_tree(), "production entry attached the retained host")
	if host == null:
		return
	var idle_stakes: Dictionary = await _draw_and_settle(canvas, board, stakes, null)
	check(board.top_mini_renderer.last_ember_row_draw_count > 0, "the ember rows drew (rects are only published for drawn rows)")

	# 히트 사각 = 그린 자리.
	var currency_layout: Dictionary = hud.build_currency_hud_layout(game.game_offset, game.game_size, currency_context)
	var gold_rect: Rect2 = board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_GOLD)
	var muhon_rect: Rect2 = board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_MUHON)
	check(gold_rect.has_area() and gold_rect.is_equal_approx(currency_layout.gold_rect), "gold hit rect = drawn gold cell")
	check(muhon_rect.has_area() and muhon_rect.is_equal_approx(currency_layout.muhon_rect), "muhon hit rect = drawn muhon cell")
	var box: Rect2 = chrome.board_rect
	var row: Dictionary = stakes.ember_row.duplicate()
	row["top_bar_layout"] = chrome
	var expected_rects := {}
	for side: String in ["player", "boss"]:
		var kind: String = Tooltip.KIND_EMBER_PLAYER if side == "player" else Tooltip.KIND_EMBER_BOSS
		var side_layout: Dictionary = Row.build_side_layout(box, game.game_size.x / 760.0, game.game_offset, game.game_size, row, side)
		var expected: Rect2 = Row.build_side_bounds(side_layout)
		expected_rects[kind] = expected
		var actual: Rect2 = board.get_top_bar_tooltip_hit_rect(kind)
		check(expected.has_area() and actual.is_equal_approx(expected), "%s hit rect = drawn flame row bounds" % kind)
		# 불꽃 줄 bounds 는 첫 슬롯 중심과 마지막 슬롯 중심을 모두 품고 띠 홈 안에 있다.
		var first := Vector2(float(side_layout.anchor.x) + float(side_layout.direction) * 0.5 * float(side_layout.pitch), float(side_layout.anchor.y))
		var last := Vector2(float(side_layout.anchor.x) + float(side_layout.direction) * (float(side_layout.icon_slots) - 0.5) * float(side_layout.pitch), float(side_layout.socket_center_y))
		check(expected.has_point(first) and expected.has_point(last), "%s bounds cover the first flame and the last socket" % kind)
		check(expected.position.y >= float(chrome.groove_center_y) - float(chrome.groove_height) * 0.6 and expected.end.y <= float(chrome.groove_center_y) + float(chrome.groove_height) * 0.6, "%s bounds stay inside the groove band" % kind)
	var all_rects: Array = [gold_rect, muhon_rect, expected_rects[Tooltip.KIND_EMBER_PLAYER], expected_rects[Tooltip.KIND_EMBER_BOSS], board.get_map_hint_hit_rect(), board.get_info_hint_hit_rect()]
	for i in range(all_rects.size()):
		for j in range(i + 1, all_rects.size()):
			check(not (all_rects[i] as Rect2).intersects(all_rects[j]), "hit rects %d and %d do not overlap" % [i, j])
	check(str(idle_stakes.get("top_bar_tooltip_kind", "x")) == "" and board.get_top_bar_tooltip_kind() == "" and board.last_top_bar_tooltip_draw_count == 0, "no pointer = no tooltip")

	# 호버: 종류별로 그 사각 가운데 → 그 종류만, 판은 띠 아래·화면 안.
	var idle_key: Array = _key(board, game, idle_stakes)
	for kind: String in Tooltip.KINDS:
		var rect: Rect2 = board.get_top_bar_tooltip_hit_rect(kind)
		var hover_stakes: Dictionary = await _draw_and_settle(canvas, board, stakes, rect.get_center())
		check(str(hover_stakes.get("top_bar_tooltip_kind", "")) == kind and board.get_top_bar_tooltip_kind() == kind, "pointer over %s resolves %s" % [kind, kind])
		check(board.last_top_bar_tooltip_draw_count > 0 and board.last_top_bar_tooltip_draw_count <= 30, "%s tooltip drew within budget (%d)" % [kind, board.last_top_bar_tooltip_draw_count])
		var panel: Rect2 = Tooltip.get_last_panel_rect()
		check(panel.has_area() and panel.position.y >= rect.end.y, "%s panel sits below its anchor" % kind)
		check(panel.position.x >= 0.0 and panel.end.x <= ACCEPTANCE_VIEW.x and panel.end.y <= ACCEPTANCE_VIEW.y, "%s panel stays on screen" % kind)
		check(not panel.intersects(chrome.board_rect) and not panel.intersects(chrome.left_plaque_rect), "%s panel does not cover the bar" % kind)
		check(_key(board, game, hover_stakes) == idle_key, "%s hover leaves the retained key untouched (tooltip is inline)" % kind)
		check(not bool(hover_stakes.get("map_hint_hover", false)) and not bool(hover_stakes.get("info_hint_hover", false)), "%s hover does not light the hints" % kind)
	# 단계: 필러 단계 자체는 판을 안 그린다(플레이필드에 덮이는 자리). 오버레이 호출을 빼면 드로우 0.
	check(canvas.pillar_phase_draw_count == 0, "draw_top_mini leaves only a receipt, the pillar phase draws no panel (%d)" % canvas.pillar_phase_draw_count)
	canvas.overlay_phase = false
	await _draw_and_settle(canvas, board, stakes, gold_rect.get_center())
	check(board.get_top_bar_tooltip_kind() == Tooltip.KIND_GOLD and board.last_top_bar_tooltip_draw_count == 0, "without the overlay phase nothing is drawn even though the hover resolved")
	canvas.overlay_phase = true
	await _draw_and_settle(canvas, board, stakes, gold_rect.get_center())
	check(board.last_top_bar_tooltip_draw_count > 0, "the overlay phase draws the panel from the receipt")
	var drawer_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_scene_drawer.gd")
	var draw_index: int = drawer_source.find("func draw(")
	var playfield_index: int = drawer_source.find("_draw_transformed_playfield_scene(canvas, registry, surface)", draw_index)
	var overlays_index: int = drawer_source.find("_draw_hud_overlays(canvas, registry, view_size, layout)", playfield_index)
	var tooltip_index: int = drawer_source.find("_draw_top_bar_currency_tooltip(canvas, registry)", overlays_index)
	var reward_index: int = drawer_source.find("_draw_tower_reward_pick(canvas, registry, view_size)", draw_index)
	check(draw_index >= 0 and playfield_index > draw_index and overlays_index > playfield_index and tooltip_index > overlays_index and tooltip_index < reward_index, "battle_scene_drawer.draw orders playfield -> HUD overlays -> top bar tooltip -> reward pick")
	var overlay_pass_index: int = drawer_source.find("func draw_pillar_overlay(")
	check(overlay_pass_index > 0 and drawer_source.find("_draw_top_bar_currency_tooltip(canvas, registry)", overlay_pass_index) > drawer_source.find("_draw_hud_overlays(canvas, registry, view_size, layout)", overlay_pass_index), "the ball-spawn pillar overlay pass draws the tooltip after its HUD overlays too")
	# 정책: 툴팁이 뜬 프레임은 인라인.
	_modules = {"scoreboard_renderer": board}
	var policy := Policy.new()
	check(policy.needs_inline(Callable(self, "_get_module")), "retained policy asks for an inline frame while a tooltip is up")
	# 이탈.
	var out_stakes: Dictionary = await _draw_and_settle(canvas, board, stakes, Vector2(4.0, 4.0))
	check(str(out_stakes.get("top_bar_tooltip_kind", "x")) == "" and board.last_top_bar_tooltip_draw_count == 0, "pointer away = no tooltip")
	check(not policy.needs_inline(Callable(self, "_get_module")), "retained policy relaxes once the tooltip is gone")
	# 숨김: 호스트가 꺼지면 사각도 없다.
	board.set_top_mini_visible(canvas, false)
	check(board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_GOLD) == Rect2(), "hidden host exposes no tooltip hit rect")
	var hidden_stakes: Dictionary = await _draw_and_settle(canvas, board, stakes, gold_rect.get_center())
	check(str(hidden_stakes.get("top_bar_tooltip_kind", "x")) == "" and board.last_top_bar_tooltip_draw_count == 0, "hidden host never resolves a tooltip")
	board.set_top_mini_visible(canvas, true)
	# 역방향: 사각을 비우면 같은 포인터로도 판정 없음.
	Tooltip.clear_hit_rects()
	check(Tooltip.resolve_hovered_kind(gold_rect.get_center()) == "", "reverse: cleared hit rects resolve nothing")
	check(Tooltip.draw(canvas, Tooltip.KIND_GOLD, stakes, Rect2(), ACCEPTANCE_VIEW, 1.0) == 0, "reverse: an empty anchor draws nothing")
	# 비불씨 모드(7점제): 띠가 없으니 사각도 툴팁도 없다.
	var plain: Dictionary = stakes.duplicate(true)
	plain["ember_mode"] = false
	await _draw_and_settle(canvas, board, plain, gold_rect.get_center())
	check(board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_GOLD) == Rect2() and board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_EMBER_PLAYER) == Rect2(), "7-point mode publishes no tooltip hit rects")
	check(board.get_top_bar_tooltip_kind() == "" and board.last_top_bar_tooltip_draw_count == 0, "7-point mode draws no tooltip")

	board.debug_map_hint_pointer_override = null
	root.remove_child(canvas)
	canvas.free()


# 생산 경로 그대로: 캔버스 _draw 안에서 draw_top_mini 가 돈다(툴팁 판은 캔버스 즉시 드로우라 _draw 밖에서는 못 그린다).
# 히트 사각은 지난 draw 가 발행하므로 두 프레임 그려 호버가 정착한 뒤의 stakes 를 돌려준다.
func _draw_and_settle(canvas: Node2D, board: Object, stakes: Dictionary, pointer: Variant) -> Dictionary:
	board.debug_map_hint_pointer_override = pointer
	for pass_index in range(2):
		canvas.stakes = stakes.duplicate(true)
		canvas.queue_redraw()
		await _settle()
	return canvas.stakes


func _get_module(key: String) -> Object:
	return _modules.get(key, null)


func _key(board: Object, game: Dictionary, stakes: Dictionary) -> Array:
	return board._build_top_mini_state_key(game.game_offset, game.game_size, 760.0, 7, 3, false, 1.0, stakes, 0.0, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
