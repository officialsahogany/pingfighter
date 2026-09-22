extends SceneTree

# 상단 미니 점수판 마지막 불씨 씰 (사용자 2026-09-22).
#   1차 지적: 전투 노드 1:1 에 "연장전!" 은 어색하다 -> 불씨 모드는 "결정전!".
#   2차 지적: 3:1 처럼 한쪽만 마지막 불씨면 문구만 바뀌고 판에 불이 안 붙는다 -> 같은 불타는 판을 쓴다.
# 레그:
#   L1 술어 소유자: 문구(불씨 "결정전!" / 7점제 "연장전!")와 불타는 판 디스패치가 한 소유자에서 나온다.
#      불씨 모드는 7점제 6:6 폴백을 쓰지 않는다(불씨 6:6 은 평범한 중반이다).
#   L2 일반 렌더러: 어떤 stakes 로도 표지를 그리지 않는다(마지막 불씨는 듀스 경로 소유 = 죽은 분기 금지).
#   L3 듀스 렌더러: 불씨 stakes -> "결정전!", 7점제 6:6 -> "연장전!".
#   L4 디스패치: 한쪽만 마지막 불씨(deuce_mode=false)도 듀스 렌더러로 간다. 여유/7점제 매치 포인트/
#      지도 투영은 일반 렌더러. 7점제 6:6 폴백은 유지.
#   L5 생산 경로: 실 MatchScoreState 불씨 목표 · 실 EmberRunLifeState · 실 득점 이벤트 -> stage1 드로어 ->
#      ScoreboardRenderer -> dispatch. 3:2=표지 없음, 7:1(한쪽)·1:1(양쪽) 모두 듀스 경로 "결정전!".
#   L6 리테인드 호스트: 마지막 불씨면 점수 레이어가 매 프레임 재발행된다(= 불꽃이 실제로 움직인다).
#      여유 상태는 첫 발행 뒤 정지(픽셀 불변 재사용).
#   L7 번역: 7로케일.

const StakesLabel := preload("res://scripts/hud/scoreboard_top_mini_stakes_label.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const Deuce := preload("res://scripts/hud/scoreboard_top_mini_deuce_renderer.gd")
const TopMini := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const GAME_OFFSET := Vector2(260.0, 40.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const BOARD_RECT := Rect2(20.0, 6.0, 212.0, 59.0)
const EMBER_BOSS_LAST := {"ember_mode": true, "player_can_win": true, "boss_can_win": false}
const EMBER_PLAYER_LAST := {"ember_mode": true, "player_can_win": false, "boss_can_win": true}
const EMBER_BOTH_LAST := {"ember_mode": true, "player_can_win": true, "boss_can_win": true}
const EMBER_CALM := {"ember_mode": true, "player_can_win": false, "boss_can_win": false}
const LEGACY_MATCH_POINT := {"player_can_win": true, "boss_can_win": false}
const LEGACY_DEUCE := {"player_can_win": true, "boss_can_win": true}
const RUN_PROJECTION := {"ember_mode": true, "ember_run_projection": true, "player_can_win": false, "boss_can_win": false}


class TextSpy:
	extends "res://scripts/hud/scoreboard_top_mini_text_renderer.gd"
	var labels: Array[String] = []
	var glow_colors: Array[Color] = []
	var glow_strengths: Array[float] = []
	var centers: Array[Vector2] = []

	func draw_score_text(canvas: CanvasItem, center: Vector2, text: String, font_size: int, color: Color, shadow_color: Color, glow_color: Color, glow_strength: float) -> void:
		labels.append(text)
		glow_colors.append(glow_color)
		glow_strengths.append(glow_strength)
		centers.append(center)
		super.draw_score_text(canvas, center, text, font_size, color, shadow_color, glow_color, glow_strength)

	func clear() -> void:
		labels.clear()
		glow_colors.clear()
		glow_strengths.clear()
		centers.clear()


class FakeSideRenderer:
	extends RefCounted
	var draw_calls := 0
	var last_stakes: Dictionary = {}

	func draw(_canvas: Node2D, _rect: Rect2, _a: float, _b: float, _c: float, _player: int, _boss: int,
		_quality: float = 1.0, stakes: Dictionary = {}) -> void:
		draw_calls += 1
		last_stakes = stakes.duplicate(true)

	func draw_ember_values(canvas: Node2D, rect: Rect2, a: float, b: float, c: float, player: int, boss: int,
		quality: float = 1.0, stakes: Dictionary = {}, _textures: Dictionary = {}) -> void:
		draw(canvas, rect, a, b, c, player, boss, quality, stakes)


class DrawProbe:
	extends Node2D
	var render: Callable

	func _draw() -> void:
		if render.is_valid():
			render.call(self)


var _failures: Array[String] = []
var _checks := 0
var _probe: DrawProbe = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Pieces.prewarm()
	Presentation.clear(0)
	# 생산 경로는 텍스처가 준비된 분기(띠 크롬 + 아틀라스 숫자 + 칸 안쪽 불꽃)다. 세그먼트 폴백만
	# 돌리면 칸 불꽃 호출이 0이라 "불이 붙는가"를 못 본다 — 실제 임포트 자산을 먼저 올린다.
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
		Paths.TOP_BAR_CHROME_TEXTURE_PATH]:
		_expect(Loader.load_imported_texture(path) != null, "required mini-board texture missing: " + path)
	_probe = DrawProbe.new()
	root.add_child(_probe)
	_verify_predicate_owner()
	await _verify_normal_renderer_never_labels()
	await _verify_deuce_renderer_label()
	await _verify_dispatch_routes_flame_board()
	await _verify_production_path()
	await _verify_retained_host_animates_flame()
	_verify_localization()
	_probe.queue_free()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	if _failures.is_empty():
		print("LAST_EMBER_LABEL_SEALS owner=PASS normal=PASS deuce=PASS dispatch=PASS production=PASS retained=PASS localization=PASS")
		print("scoreboard_top_mini_last_ember_label_smoke: ok checks=%d" % _checks)
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		print("scoreboard_top_mini_last_ember_label_smoke: FAILED checks=%d failures=%d" % [_checks, _failures.size()])
		quit(1)


func _draw_once(render: Callable) -> void:
	_probe.render = render
	_probe.queue_redraw()
	await process_frame
	await process_frame
	_probe.render = Callable()


func _verify_predicate_owner() -> void:
	_expect(StakesLabel.resolve_source_text(EMBER_BOTH_LAST) == "결정전!", "ember stakes resolve to 결정전!")
	_expect(StakesLabel.resolve_source_text(LEGACY_DEUCE) == "연장전!", "7-point deuce keeps 연장전!")
	_expect(StakesLabel.resolve_source_text({}) == "연장전!", "empty stakes keep 연장전!")
	_expect(StakesLabel.is_last_ember_label_active(EMBER_BOSS_LAST), "boss-side last ember is a last-ember state")
	_expect(StakesLabel.is_last_ember_label_active(EMBER_PLAYER_LAST), "player-side last ember is a last-ember state")
	_expect(StakesLabel.is_last_ember_label_active(EMBER_BOTH_LAST), "both-sided last ember is a last-ember state")
	_expect(not StakesLabel.is_last_ember_label_active(EMBER_CALM), "ember mode with both sides comfortable is not last ember")
	_expect(not StakesLabel.is_last_ember_label_active(LEGACY_MATCH_POINT), "7-point match point is not last ember")
	_expect(not StakesLabel.is_last_ember_label_active(RUN_PROJECTION), "run projection is not last ember")
	# 불타는 판 = 마지막 불씨 ∪ 7점제 듀스. 문구와 같은 술어를 써야 "문구만 바뀌고 불은 안 붙는" 갈림이 없다.
	_expect(StakesLabel.is_flame_board_active(EMBER_BOSS_LAST, false, 5, 1), "boss-side last ember burns the board without deuce_mode")
	_expect(StakesLabel.is_flame_board_active(EMBER_PLAYER_LAST, false, 1, 5), "player-side last ember burns the board without deuce_mode")
	_expect(StakesLabel.is_flame_board_active(EMBER_BOTH_LAST, true, 1, 1), "both-sided last ember burns the board")
	_expect(not StakesLabel.is_flame_board_active(EMBER_CALM, false, 7, 3), "comfortable ember board does not burn")
	_expect(not StakesLabel.is_flame_board_active(RUN_PROJECTION, false, 7, -1), "run projection board does not burn")
	# ★불씨 6:6 은 평범한 중반이다. 7점제 동점 폴백이 불씨 모드로 새면 여기서 잘못 불이 붙는다.
	_expect(
		not StakesLabel.is_flame_board_active(EMBER_CALM, false, MatchScoreState.DEUCE_TRIGGER, MatchScoreState.DEUCE_TRIGGER),
		"ember mode must not inherit the 7-point tie fallback"
	)
	_expect(not StakesLabel.is_flame_board_active(LEGACY_MATCH_POINT, false, 4, 2), "7-point match point does not burn")
	_expect(
		StakesLabel.is_flame_board_active(LEGACY_DEUCE, false, MatchScoreState.DEUCE_TRIGGER, MatchScoreState.DEUCE_TRIGGER),
		"7-point tie still burns through the unwired-caller fallback"
	)
	_expect(StakesLabel.is_flame_board_active({}, true, 0, 0), "an explicit deuce_mode flag always burns")
	_expect(StakesLabel.label_center(BOARD_RECT, 1.0) == Vector2(BOARD_RECT.get_center().x, 10.0), "label sits on the deuce label anchor (clamped to 10px)")
	_expect(StakesLabel.label_center(Rect2(20.0, 60.0, 212.0, 59.0), 2.0) == Vector2(126.0, 36.0), "label anchor scales with the board")
	_expect(StakesLabel.label_font_size(1.0) == 11 and StakesLabel.label_font_size(0.5) == 10, "label font size keeps the deuce label floor")


func _verify_normal_renderer_never_labels() -> void:
	var renderer := Normal.new()
	var spy := TextSpy.new()
	renderer.text_renderer = spy
	var textures := _placeholder_textures()
	for stakes: Dictionary in [EMBER_BOSS_LAST, EMBER_PLAYER_LAST, EMBER_BOTH_LAST, EMBER_CALM, LEGACY_MATCH_POINT, RUN_PROJECTION, {}]:
		spy.clear()
		await _draw_once(func(canvas: Node2D) -> void:
			renderer.draw_ember_values(canvas, BOARD_RECT, 1.0, 0.0, 0.0, 5, -1 if stakes.has("ember_run_projection") else 1, 1.0, stakes, textures))
		_expect(spy.labels.is_empty(), "normal renderer must not draw a head label (stakes=%s labels=%s)" % [stakes, spy.labels])
	_expect(not renderer.has_method("_draw_last_ember_label"), "the normal renderer's last-ember label branch is removed, not just unreachable")


func _verify_deuce_renderer_label() -> void:
	var renderer := Deuce.new()
	var spy := TextSpy.new()
	renderer.text_renderer = spy
	var textures := _placeholder_textures()
	var cases: Array[Dictionary] = [
		{"name": "ember both last", "stakes": EMBER_BOTH_LAST, "scores": Vector2i(1, 1), "label": "결정전!"},
		{"name": "ember boss last", "stakes": EMBER_BOSS_LAST, "scores": Vector2i(5, 1), "label": "결정전!"},
		{"name": "ember player last", "stakes": EMBER_PLAYER_LAST, "scores": Vector2i(1, 5), "label": "결정전!"},
		{"name": "7-point 6:6", "stakes": LEGACY_DEUCE, "scores": Vector2i(6, 6), "label": "연장전!"},
		{"name": "7-point legacy caller", "stakes": {}, "scores": Vector2i(6, 6), "label": "연장전!"},
	]
	for case: Dictionary in cases:
		spy.clear()
		var stakes: Dictionary = case.stakes
		var scores: Vector2i = case.scores
		await _draw_once(func(canvas: Node2D) -> void:
			renderer.draw(canvas, BOARD_RECT, 1.0, 0.3, 0.0, scores.x, scores.y, 1.0, stakes, textures))
		_expect(spy.labels == Array([case.label], TYPE_STRING, "", null), "deuce renderer %s labels=%s" % [case.name, spy.labels])
		_expect(not spy.centers.is_empty() and spy.centers[0] == StakesLabel.label_center(BOARD_RECT, 1.0), "deuce renderer %s keeps the label anchor" % case.name)
		_expect(not spy.glow_colors.is_empty() and spy.glow_colors[0] == Deuce.DEUCE_GLOW_COLOR, "deuce renderer %s keeps the deuce glow" % case.name)


func _verify_dispatch_routes_flame_board() -> void:
	var renderer := TopMini.new()
	var normal := FakeSideRenderer.new()
	var deuce := FakeSideRenderer.new()
	renderer.normal_renderer = normal
	renderer.deuce_renderer = deuce
	var cases: Array[Dictionary] = [
		{"name": "ember boss last", "stakes": EMBER_BOSS_LAST, "deuce_mode": false, "scores": Vector2i(5, 1), "flame": true},
		{"name": "ember player last", "stakes": EMBER_PLAYER_LAST, "deuce_mode": false, "scores": Vector2i(1, 5), "flame": true},
		{"name": "ember both last", "stakes": EMBER_BOTH_LAST, "deuce_mode": true, "scores": Vector2i(1, 1), "flame": true},
		{"name": "ember comfortable", "stakes": EMBER_CALM, "deuce_mode": false, "scores": Vector2i(7, 3), "flame": false},
		{"name": "ember mid 6:6", "stakes": EMBER_CALM, "deuce_mode": false, "scores": Vector2i(6, 6), "flame": false},
		{"name": "run projection", "stakes": RUN_PROJECTION, "deuce_mode": false, "scores": Vector2i(7, -1), "flame": false},
		{"name": "7-point match point", "stakes": LEGACY_MATCH_POINT, "deuce_mode": false, "scores": Vector2i(4, 2), "flame": false},
		{"name": "7-point 6:6 fallback", "stakes": LEGACY_DEUCE, "deuce_mode": false, "scores": Vector2i(6, 6), "flame": true},
	]
	# 실제 띠 크롬까지 그리는 경로이므로 반드시 _draw() 안에서 돌린다(밖에서 부르면 엔진이 거부한다).
	for case: Dictionary in cases:
		normal.draw_calls = 0
		deuce.draw_calls = 0
		var scores: Vector2i = case.scores
		var stakes: Dictionary = case.stakes
		var deuce_mode: bool = case.deuce_mode
		await _draw_once(func(canvas: Node2D) -> void:
			renderer.draw(canvas, GAME_OFFSET, GAME_SIZE, 760.0, scores.x, scores.y,
				deuce_mode, 0.0, 0.35, 0.0, 1.0, stakes))
		var flame: bool = case.flame
		_expect(
			deuce.draw_calls == (1 if flame else 0) and normal.draw_calls == (0 if flame else 1),
			"dispatch %s expected flame=%s (deuce=%d normal=%d)" % [case.name, flame, deuce.draw_calls, normal.draw_calls]
		)
		if flame:
			_expect(deuce.last_stakes.get("player_can_win", false) == stakes.get("player_can_win", false)
				and deuce.last_stakes.get("boss_can_win", false) == stakes.get("boss_can_win", false),
				"dispatch %s forwards the stakes flags unchanged" % case.name)


func _verify_production_path() -> void:
	# 3 불씨 vs 2 불씨 전투 노드. 실 규칙 상태 + 실 불씨 생명 상태 + 실 득점 이벤트.
	var fixture := Fixture.new(3, 2, 9)
	var board := Board.new()
	var normal_spy := TextSpy.new()
	var deuce_spy := TextSpy.new()
	var normal_flames := FlameSpy.new()
	board.top_mini_renderer.normal_renderer.text_renderer = normal_spy
	board.top_mini_renderer.deuce_renderer.text_renderer = deuce_spy
	board.top_mini_renderer.deuce_renderer.effect_renderer = normal_flames
	fixture.registry.entries["scoreboard_renderer"] = board
	var drawer := Mini.new()
	var context := {"width": 760.0, "height": 750.0, "top_mini_score_sparkle_duration": 0.35}
	var states := {"scoreboard_state": fixture.board}
	var draw_battle := func() -> void:
		normal_spy.clear()
		deuce_spy.clear()
		normal_flames.panel_calls = 0
		normal_flames.board_calls = 0
		fixture.ember.sync()
		await _draw_once(func(canvas: Node2D) -> void:
			drawer.draw(canvas, context, fixture.registry, states, GAME_OFFSET, GAME_SIZE, 0.0, true))

	await draw_battle.call()
	_expect(fixture.ember.player_current == 3 and fixture.ember.boss_current == 2, "fixture starts 3:2 embers")
	_expect(normal_spy.labels.is_empty() and deuce_spy.labels.is_empty(), "3:2 embers draw no label (normal=%s deuce=%s)" % [normal_spy.labels, deuce_spy.labels])
	_expect(normal_flames.panel_calls == 0 and normal_flames.board_calls == 0, "3:2 embers draw no flame at all")

	fixture.score_for("player")
	await draw_battle.call()
	_expect(fixture.ember.boss_current == 1 and not fixture.score.is_last_ember_both(), "player point leaves the boss on its last ember only")
	_expect(deuce_spy.labels == Array(["결정전!"], TYPE_STRING, "", null), "one-sided last ember routes 결정전! through the burning board (got %s)" % [deuce_spy.labels])
	_expect(normal_spy.labels.is_empty(), "one-sided last ember never draws a second label from the normal renderer")
	_expect(normal_flames.panel_calls == 2, "one-sided last ember burns both score bays (panel draws=%d board draws=%d)" % [normal_flames.panel_calls, normal_flames.board_calls])

	fixture.score_for("boss")
	fixture.score_for("boss")
	await draw_battle.call()
	_expect(fixture.ember.player_current == 1 and fixture.score.is_last_ember_both(), "two boss points make both sides last ember")
	_expect(not fixture.board.is_match_won() and not fixture.board.is_player_defeated(), "1:1 embers is still a live match")
	_expect(deuce_spy.labels == Array(["결정전!"], TYPE_STRING, "", null), "both last ember keeps 결정전! on the burning board (got %s)" % [deuce_spy.labels])
	_expect(normal_flames.panel_calls == 2, "both last ember keeps both bays burning (panel draws=%d board draws=%d)" % [normal_flames.panel_calls, normal_flames.board_calls])


class FlameSpy:
	extends "res://scripts/hud/scoreboard_top_mini_deuce_effect_renderer.gd"
	var panel_calls := 0
	var board_calls := 0

	func draw_panel_overlay(canvas: CanvasItem, panel_rect: Rect2, scale_factor: float, t: float,
		quality_scale: float = 1.0, alpha_multiplier: float = 1.0) -> void:
		panel_calls += 1
		super.draw_panel_overlay(canvas, panel_rect, scale_factor, t, quality_scale, alpha_multiplier)

	# 텍스처 폴백(세그먼트) 분기의 전판 화염. 실전은 위 칸 오버레이를 쓴다.
	func draw(canvas: CanvasItem, rect: Rect2, scale_factor: float, t: float,
		quality_scale: float = 1.0, stakes: Dictionary = {}) -> float:
		board_calls += 1
		return super.draw(canvas, rect, scale_factor, t, quality_scale, stakes)


# 리테인드 자식이 상태 키를 재사용해 버리면 불꽃은 한 프레임에 굳는다(사용자가 본 "애니메이션 미재생").
# 마지막 불씨에서는 점수 레이어가 매 프레임 다시 제출되어야 한다.
func _verify_retained_host_animates_flame() -> void:
	for case: Dictionary in [
		{"name": "boss last ember", "player": 5, "boss": 1, "animated": true},
		{"name": "player last ember", "player": 1, "boss": 5, "animated": true},
		{"name": "comfortable", "player": 5, "boss": 3, "animated": false},
	]:
		var board := Board.new()
		var canvas := Node2D.new()
		root.add_child(canvas)
		var host := Host.new()
		canvas.add_child(host)
		await process_frame
		var stakes := {
			"ember_mode": true,
			"player_can_win": int(case.boss) == 1,
			"boss_can_win": int(case.player) == 1,
			"ember_row": {},
		}
		var baseline := -1
		for frame in range(6):
			board.draw_top_mini(canvas, GAME_OFFSET, GAME_SIZE, 760.0, int(case.player), int(case.boss),
				false, 0.0, 0.35, 0.05 * float(frame), 1.0, stakes.duplicate(true))
			await process_frame
			if frame == 1:
				baseline = host.part_layers[2].redraw_request_count
		var delta: int = host.part_layers[2].redraw_request_count - baseline
		if bool(case.animated):
			_expect(delta >= 4, "%s must re-submit the score layer every frame (delta=%d)" % [case.name, delta])
		else:
			_expect(delta == 0, "%s must keep reusing the retained score layer (delta=%d)" % [case.name, delta])
		root.remove_child(canvas)
		canvas.free()


func _verify_localization() -> void:
	var saved := LanguageSettings.get_language()
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var text := StakesLabel.translated(StakesLabel.LAST_EMBER_LABEL_TEXT)
		_expect(not text.is_empty(), locale + " has a last-ember label")
		_expect(locale == "ko" or not _has_hangul(text), locale + " last-ember label leaks Korean: " + text)
		_expect(text == LanguageSettings.translate_text("결정전!"), locale + " label cache matches translate_text")
		_expect(StakesLabel.resolve_text(EMBER_BOSS_LAST) == text, locale + " ember stakes resolve through the cache")
		var overtime := StakesLabel.translated(StakesLabel.OVERTIME_LABEL_TEXT)
		_expect(overtime == LanguageSettings.translate_text("연장전!"), locale + " overtime label still translates")
	LanguageSettings.set_test_locale_override("ko")
	_expect(StakesLabel.translated("결정전!") == "결정전!", "ko label is the source text")
	LanguageSettings.set_test_locale_override("en")
	_expect(StakesLabel.translated("결정전!") == "Match point!", "switching language refreshes the cached label")
	LanguageSettings.set_test_locale_override("")
	_expect(LanguageSettings.get_language() == saved, "locale override restored")


func _placeholder_textures() -> Dictionary:
	var textures := {}
	for key: String in ["frame", "glow", "digits"]:
		var texture := PlaceholderTexture2D.new()
		texture.size = Vector2(64.0, 64.0)
		textures[key] = texture
	return textures


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x3131 and code <= 0x318E):
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
