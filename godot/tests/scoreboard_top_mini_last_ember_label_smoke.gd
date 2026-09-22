extends SceneTree

# 상단 미니 점수판 머리 표지 씰 (사용자 2026-09-22: 전투 노드 1:1 에 "연장전!" 은 어색하다 → 마지막 불씨는 "결정전!").
#   L1 문구 소유자: 불씨 stakes -> "결정전!", 7점제 stakes -> "연장전!". 게이트 = 불씨 + (player_can_win | boss_can_win).
#   L2 일반 렌더러(트리 안 _draw 관통): 불씨 한쪽 마지막 불씨에서 표지 1회, 상태 색 발광(승기 금 / 위기 적), LOD 발광 0.
#      반증: 7점제 매치 포인트 / 불씨 양쪽 여유 / 지도 투영(can_win 강제 false) -> 표지 0회.
#   L3 듀스 렌더러: 불씨 양쪽 마지막 불씨 -> "결정전!", 7점제 6:6 -> "연장전!" 유지.
#   L4 생산 경로: 픽스처(실 MatchScoreState 불씨 목표 · 실 EmberRunLifeState · 실 득점 이벤트) -> stage1 드로어 ->
#      ScoreboardRenderer 즉시 경로 -> 미니 렌더러 dispatch -> 텍스트 스파이. 3:2 시작은 표지 없음, 플레이어 득점(보스 1)
#      = 일반 경로 표지, 보스 득점 2회(양쪽 1) = 듀스 경로 표지.
#   L5 번역: 7개 로케일 모두 비어 있지 않고 비한국어에 한글이 새지 않으며, 언어 전환 시 표지 캐시가 갱신된다.

const StakesLabel := preload("res://scripts/hud/scoreboard_top_mini_stakes_label.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const Deuce := preload("res://scripts/hud/scoreboard_top_mini_deuce_renderer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

const GAME_OFFSET := Vector2(260.0, 40.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const BOARD_RECT := Rect2(20.0, 6.0, 212.0, 59.0)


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
	_probe = DrawProbe.new()
	root.add_child(_probe)
	_verify_label_owner()
	await _verify_normal_renderer_label()
	await _verify_deuce_renderer_label()
	await _verify_production_path()
	_verify_localization()
	_probe.queue_free()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	if _failures.is_empty():
		print("LAST_EMBER_LABEL_SEALS owner=PASS normal=PASS deuce=PASS production=PASS localization=PASS")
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


func _verify_label_owner() -> void:
	var ember_both := {"ember_mode": true, "player_can_win": true, "boss_can_win": true}
	var ember_player := {"ember_mode": true, "player_can_win": true, "boss_can_win": false}
	var ember_boss := {"ember_mode": true, "player_can_win": false, "boss_can_win": true}
	var ember_calm := {"ember_mode": true, "player_can_win": false, "boss_can_win": false}
	var legacy_match_point := {"player_can_win": true, "boss_can_win": false}
	var legacy_deuce := {"player_can_win": true, "boss_can_win": true}
	_expect(StakesLabel.resolve_source_text(ember_both) == "결정전!", "ember stakes resolve to 결정전!")
	_expect(StakesLabel.resolve_source_text(legacy_deuce) == "연장전!", "7-point deuce keeps 연장전!")
	_expect(StakesLabel.resolve_source_text({}) == "연장전!", "empty stakes keep 연장전!")
	_expect(StakesLabel.is_last_ember_label_active(ember_player), "player-side last ember activates the label")
	_expect(StakesLabel.is_last_ember_label_active(ember_boss), "boss-side last ember activates the label")
	_expect(StakesLabel.is_last_ember_label_active(ember_both), "both-sided last ember activates the label")
	_expect(not StakesLabel.is_last_ember_label_active(ember_calm), "ember mode with both sides comfortable has no label")
	_expect(not StakesLabel.is_last_ember_label_active(legacy_match_point), "7-point match point has no label")
	_expect(not StakesLabel.is_last_ember_label_active({}), "empty stakes have no label")
	_expect(StakesLabel.label_center(BOARD_RECT, 1.0) == Vector2(BOARD_RECT.get_center().x, 10.0), "label sits on the deuce label anchor (clamped to 10px)")
	_expect(StakesLabel.label_center(Rect2(20.0, 60.0, 212.0, 59.0), 2.0) == Vector2(126.0, 36.0), "label anchor scales with the board")
	_expect(StakesLabel.label_font_size(1.0) == 11 and StakesLabel.label_font_size(0.5) == 10, "label font size keeps the deuce label floor")


func _verify_normal_renderer_label() -> void:
	var renderer := Normal.new()
	var spy := TextSpy.new()
	renderer.text_renderer = spy
	var textures := _placeholder_textures()
	var cases: Array[Dictionary] = [
		{"name": "player last ember", "stakes": {"ember_mode": true, "player_can_win": true, "boss_can_win": false}, "quality": 1.0,
			"labels": ["결정전!"], "glow": Normal.OPPORTUNITY_SCORE_COLOR, "strength": Normal.LAST_EMBER_LABEL_GLOW_STRENGTH},
		{"name": "boss last ember", "stakes": {"ember_mode": true, "player_can_win": false, "boss_can_win": true}, "quality": 1.0,
			"labels": ["결정전!"], "glow": Normal.BOSS_NORMAL_GLOW_COLOR, "strength": Normal.LAST_EMBER_LABEL_GLOW_STRENGTH},
		{"name": "player last ember under LOD", "stakes": {"ember_mode": true, "player_can_win": true, "boss_can_win": false}, "quality": 0.5,
			"labels": ["결정전!"], "glow": Normal.OPPORTUNITY_SCORE_COLOR, "strength": 0.0},
		{"name": "7-point match point", "stakes": {"player_can_win": true, "boss_can_win": false}, "quality": 1.0, "labels": []},
		{"name": "ember both comfortable", "stakes": {"ember_mode": true, "player_can_win": false, "boss_can_win": false}, "quality": 1.0, "labels": []},
		{"name": "run projection", "stakes": {"ember_mode": true, "ember_run_projection": true, "player_can_win": false, "boss_can_win": false}, "quality": 1.0, "labels": []},
	]
	for case: Dictionary in cases:
		spy.clear()
		var stakes: Dictionary = case.stakes
		var quality: float = case.quality
		await _draw_once(func(canvas: Node2D) -> void:
			renderer.draw_ember_values(canvas, BOARD_RECT, 1.0, 0.0, 0.0, 5, -1 if stakes.has("ember_run_projection") else 1, quality, stakes, textures))
		var expected: Array = case.labels
		_expect(spy.labels == Array(expected, TYPE_STRING, "", null), "normal renderer %s labels=%s expected=%s" % [case.name, spy.labels, expected])
		if expected.is_empty():
			continue
		# RED 에서 레그가 중단되지 않게(GRT-040) 빈 스파이는 단언 실패로만 기록한다.
		if spy.labels.is_empty():
			_expect(false, "normal renderer %s drew no label to inspect" % case.name)
			continue
		_expect(spy.glow_colors[0] == case.glow, "normal renderer %s uses the status glow color" % case.name)
		_expect(is_equal_approx(spy.glow_strengths[0], float(case.strength)), "normal renderer %s glow strength %.2f" % [case.name, spy.glow_strengths[0]])
		_expect(spy.centers[0] == StakesLabel.label_center(BOARD_RECT, 1.0), "normal renderer %s label anchor" % case.name)
	# 같은 stakes 두 번 = 같은 픽셀 명령(펄스 없음): 리테인드 재사용의 전제.
	spy.clear()
	var steady := {"ember_mode": true, "player_can_win": true, "boss_can_win": false}
	for repeat in range(2):
		await _draw_once(func(canvas: Node2D) -> void:
			renderer.draw_ember_values(canvas, BOARD_RECT, 1.0, 0.0, 0.0, 5, 1, 1.0, steady, textures))
	_expect(spy.glow_strengths.size() == 2 and is_equal_approx(spy.glow_strengths[0], spy.glow_strengths[1]), "steady one-sided label has no per-frame pulse")


func _verify_deuce_renderer_label() -> void:
	var renderer := Deuce.new()
	var spy := TextSpy.new()
	renderer.text_renderer = spy
	var textures := _placeholder_textures()
	var cases: Array[Dictionary] = [
		{"name": "ember both last", "stakes": {"ember_mode": true, "player_can_win": true, "boss_can_win": true}, "scores": Vector2i(1, 1), "label": "결정전!"},
		{"name": "7-point 6:6", "stakes": {"player_can_win": true, "boss_can_win": true}, "scores": Vector2i(6, 6), "label": "연장전!"},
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


func _verify_production_path() -> void:
	# 3 불씨 vs 2 불씨 전투 노드. 실 규칙 상태 + 실 불씨 생명 상태 + 실 득점 이벤트.
	var fixture := Fixture.new(3, 2, 9)
	var board := Board.new()
	var normal_spy := TextSpy.new()
	var deuce_spy := TextSpy.new()
	board.top_mini_renderer.normal_renderer.text_renderer = normal_spy
	board.top_mini_renderer.deuce_renderer.text_renderer = deuce_spy
	fixture.registry.entries["scoreboard_renderer"] = board
	var drawer := Mini.new()
	var context := {"width": 760.0, "height": 750.0, "top_mini_score_sparkle_duration": 0.35}
	var states := {"scoreboard_state": fixture.board}
	var draw_battle := func() -> void:
		normal_spy.clear()
		deuce_spy.clear()
		fixture.ember.sync()
		await _draw_once(func(canvas: Node2D) -> void:
			drawer.draw(canvas, context, fixture.registry, states, GAME_OFFSET, GAME_SIZE, 0.0, true))

	await draw_battle.call()
	_expect(fixture.ember.player_current == 3 and fixture.ember.boss_current == 2, "fixture starts 3:2 embers")
	_expect(normal_spy.labels.is_empty() and deuce_spy.labels.is_empty(), "3:2 embers draw no label (normal=%s deuce=%s)" % [normal_spy.labels, deuce_spy.labels])

	fixture.score_for("player")
	await draw_battle.call()
	_expect(fixture.ember.boss_current == 1 and not fixture.score.is_last_ember_both(), "player point leaves the boss on its last ember only")
	_expect(normal_spy.labels == Array(["결정전!"], TYPE_STRING, "", null), "boss last ember routes 결정전! through the normal renderer (got %s)" % [normal_spy.labels])
	_expect(not normal_spy.glow_colors.is_empty() and normal_spy.glow_colors[0] == Normal.OPPORTUNITY_SCORE_COLOR, "boss last ember label glows opportunity gold")
	_expect(deuce_spy.labels.is_empty(), "one-sided last ember never enters the deuce renderer")

	fixture.score_for("boss")
	fixture.score_for("boss")
	await draw_battle.call()
	_expect(fixture.ember.player_current == 1 and fixture.score.is_last_ember_both(), "two boss points make both sides last ember")
	_expect(not fixture.board.is_match_won() and not fixture.board.is_player_defeated(), "1:1 embers is still a live match")
	_expect(deuce_spy.labels == Array(["결정전!"], TYPE_STRING, "", null), "both last ember routes 결정전! through the deuce renderer (got %s)" % [deuce_spy.labels])
	_expect(normal_spy.labels.is_empty(), "both last ember draws no second label from the normal renderer")


func _verify_localization() -> void:
	var saved := LanguageSettings.get_language()
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var text := StakesLabel.translated(StakesLabel.LAST_EMBER_LABEL_TEXT)
		_expect(not text.is_empty(), locale + " has a last-ember label")
		_expect(locale == "ko" or not _has_hangul(text), locale + " last-ember label leaks Korean: " + text)
		_expect(text == LanguageSettings.translate_text("결정전!"), locale + " label cache matches translate_text")
		_expect(StakesLabel.resolve_text({"ember_mode": true, "player_can_win": true}) == text, locale + " ember stakes resolve through the cache")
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
