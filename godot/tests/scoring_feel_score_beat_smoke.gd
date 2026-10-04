extends SceneTree

# 득점 박자·결정타 봉인 (득점의 손맛 실험 B1·B2, 2026-09-29).
#
# 계약:
#  1. 스코어보드 박자(impact hold): 이 동안 두루마리 시계가 0 에 서고 오버레이가 보이지 않는다. 끝나면 곧바로
#     시작하고, 서브까지의 전체 길이가 정확히 박자만큼 늘어난다. start/reset 이 지우고, 비활성·비유한 값은 무시.
#  2. 결정타 판정은 실제 득점 초크 포인트(battle_scene_match_event_driver.handle_score_event)에서 점수 흐름보다
#     먼저 읽는다 — 흐름이 상태이상을 지워도(취소 경로의 reset_ball) 헬렐레를 본다. 결과는 점수가 받아들여져
#     스코어보드가 섰을 때만: 기력 가득, 박자 0.4초, 금빛·문구, 징(매치 결정 득점이면 징 생략).
#  3. 일반 득점 0.15초, 매치 결정 득점 0.30초. 보스 득점은 게이지를 BOSS_SCORE_KEEP_RATIO 만 남긴다. 취소된 득점은 아무것도 바꾸지 않는다.
#  4. 실험이 꺼지면 득점 경로가 런타임을 부르지 않는다. score_beat 만 켜면 박자만 건다.
#  5. 그리기: 트리에 붙은 CanvasItem 의 실제 _draw 에서 게이지·결정타가 명령을 내고, 지우면 0. 드로어는 peek 만.
#  6. 전역 RNG 무소비, 선 없음(빛 텍스처만), 7개 언어 문구, 전투 경계에서만 정리(서브 리셋 아님).

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Stagger := preload("res://scripts/status/boss_stagger_state.gd")
const Runtime := preload("res://scripts/core/scoring_feel_runtime.gd")
const Presentation := preload("res://scripts/effects/scoring_feel_presentation.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const Driver := preload("res://scripts/core/battle_scene_match_event_driver.gd")
const EffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const ResetController := preload("res://scripts/core/match_reset_controller.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const BattleUiLocalization := preload("res://scripts/core/battle_ui_localization.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const DELTA := 1.0 / 60.0

var _failures: Array[String] = []


class Registry:
	extends RefCounted
	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class OwnerFake:
	extends RefCounted
	var current_stage := 1
	var special_gauge := 120.0
	var special_gauge_max := 500.0
	var ball_pos := Vector2(820.0, -6.0)
	var ball_vel := Vector2(3.0, -14.0)
	var playfield_width := 1334.0


class FlowFake:
	extends RefCounted
	var mode := "accept"
	var match_finished := false
	var clear_statuses_first := false
	var calls := 0

	func handle_score_event(registry: Object, scoring_side: String, _reset_ball: Callable, _stage: int, _owner: Object) -> void:
		calls += 1
		if clear_statuses_first:
			var status: Object = registry.get_instance("status_effect_state")
			if status != null:
				status.reset_round()
		if mode != "accept":
			return
		var scoreboard: Object = registry.get_instance("scoreboard_state")
		scoreboard.start(
			1 if scoring_side == "player" else 0,
			1 if scoring_side == "boss" else 0,
			match_finished,
			scoring_side
		)


class AudioSpy:
	extends RefCounted
	var gong := 0

	func play_decisive_blow_gong() -> void:
		gong += 1


class DrawSpy:
	extends RefCounted
	var calls := 0

	func draw(_canvas: CanvasItem, _shake: Vector2, _context: Dictionary) -> int:
		calls += 1
		return 0


class ProbeCanvas:
	extends Node2D
	var runtime: Object = null
	var draw_context: Dictionary = {}
	var last_drawn := -1

	func _draw() -> void:
		last_drawn = 0
		if runtime != null:
			last_drawn = int(runtime.draw(self, Vector2.ZERO, draw_context))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_scoreboard_hold_contract()
	_driver_decisive_contract()
	_driver_normal_boss_and_match_points_contract()
	_driver_cancelled_score_contract()
	_driver_switch_contract()
	_global_rng_contract()
	_light_not_stroke_contract()
	_localization_contract()
	_reset_boundary_contract()
	_wiring_order_contract()
	await _draw_path_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("scoring_feel_score_beat_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _scoreboard_hold_contract() -> void:
	var board: Object = Scoreboard.new()
	board.set_impact_hold(0.4)
	_near(board.get_impact_hold_remaining(), 0.0, "an inactive scoreboard ignores the hold")
	board.start(1, 0, false, "player")
	board.set_impact_hold(NAN)
	_near(board.get_impact_hold_remaining(), 0.0, "a non-finite hold is ignored")
	board.set_impact_hold(5.0)
	_near(board.get_impact_hold_remaining(), 1.0, "the hold is clamped to 1s")
	board.set_impact_hold(0.4)
	for step in range(4):
		board.update_scoreboard(0.1)
		_near(board.get_timer(), 0.0, "the scroll clock stands at 0 during the hold (step %d)" % step)
		_near(board.get_overlay_alpha(), 0.0, "the overlay stays invisible during the hold (step %d)" % step)
	_near(board.get_impact_hold_remaining(), 0.0, "0.4s of 0.1 steps consumes the hold with no residue frame (GRT-037)")
	board.update_scoreboard(0.1)
	_near(board.get_timer(), 0.1, "the scroll starts on the very next update")
	board.set_impact_hold(0.3)
	board.start(0, 1, false, "boss")
	_near(board.get_impact_hold_remaining(), 0.0, "start() clears a stale hold")
	board.set_impact_hold(0.3)
	board.reset()
	_near(board.get_impact_hold_remaining(), 0.0, "reset() clears the hold")

	var control_frames: int = _frames_to_serve(0.0)
	var held_frames: int = _frames_to_serve(0.15)
	_expect(held_frames - control_frames == 9, "a 0.15s hold delays the serve by exactly 9 frames (control %d, held %d)" % [control_frames, held_frames])


func _frames_to_serve(hold: float) -> int:
	var board: Object = Scoreboard.new()
	board.start(1, 0, false, "player")
	if hold > 0.0:
		board.set_impact_hold(hold)
	var frames := 0
	var result := 0
	while result == 0 and frames < 2000:
		result = int(board.update_scoreboard(DELTA))
		frames += 1
	return frames


func _driver_decisive_contract() -> void:
	var setup := _setup(["stagger", "score_beat"], true)
	# 흐름 안에서 상태이상이 지워지는 최악의 순서: 그래도 결정타는 흐름 전에 읽힌다.
	setup["flow"].clear_statuses_first = true
	var owner := OwnerFake.new()
	Driver.new().handle_score_event("player", owner, setup["registry"])
	var runtime: Object = setup["runtime"]
	_expect(bool(runtime.get_last_score_result().get("decisive", false)), "a point scored past the dizzy boss is decisive")
	_near(owner.special_gauge, 500.0, "a decisive point fills energy")
	_near(setup["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_DECISIVE_SEC, "a decisive point holds the scroll 0.4s")
	var fx: Dictionary = runtime.presentation.get_debug_state()
	_expect(bool(fx.get("decisive_active", false)), "the decisive bloom is live")
	_near((fx.get("decisive_pos", Vector2.ZERO) as Vector2).x, 820.0, "the bloom sits where the ball crossed")
	_near((fx.get("decisive_pos", Vector2.ZERO) as Vector2).y, 0.0, "on the boss goal line")
	_expect(setup["audio"].gong == 1, "a non-final decisive point strikes the gong once")
	_expect(runtime.stagger.get_decisive_count() == 1, "the decisive point is counted")
	# 반증: 흐름 뒤에 읽었다면(상태이상이 이미 지워진 뒤) 결정타를 놓친다. 순서가 판정을 만든다.
	var late := _setup(["stagger", "score_beat"], true)
	late["status"].reset_round()
	_expect(not bool(late["runtime"].capture_score("player", late["registry"])), "negative control: reading after the status wipe misses the decisive window")


func _driver_normal_boss_and_match_points_contract() -> void:
	var normal := _setup(["stagger", "score_beat"], false)
	for _index in range(4):
		normal["runtime"].stagger.charge(Stagger.KIND_EDGE_HIT, 10.0, 0)
	var owner := OwnerFake.new()
	Driver.new().handle_score_event("player", owner, normal["registry"])
	_expect(not bool(normal["runtime"].get_last_score_result().get("decisive", true)), "a plain player point is not decisive")
	_near(owner.special_gauge, 120.0, "a plain point leaves energy alone")
	_near(normal["runtime"].stagger.get_value(), 40.0, "a plain player point keeps the gauge")
	_near(normal["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_NORMAL_SEC, "a plain point holds 0.15s")
	_expect(normal["audio"].gong == 0, "no gong on a plain point")

	var boss := _setup(["stagger", "score_beat"], false)
	for _index in range(4):
		boss["runtime"].stagger.charge(Stagger.KIND_EDGE_HIT, 10.0, 0)
	Driver.new().handle_score_event("boss", OwnerFake.new(), boss["registry"])
	_near(boss["runtime"].stagger.get_value(), 40.0 * Stagger.BOSS_SCORE_KEEP_RATIO, "a boss point keeps BOSS_SCORE_KEEP_RATIO of the gauge")
	_near(boss["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_NORMAL_SEC, "a boss point also gets the beat")

	var match_point := _setup(["stagger", "score_beat"], false)
	for _index in range(4):
		match_point["runtime"].stagger.charge(Stagger.KIND_EDGE_HIT, 10.0, 0)
	match_point["flow"].match_finished = true
	Driver.new().handle_score_event("player", OwnerFake.new(), match_point["registry"])
	_near(match_point["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_MATCH_SEC, "a match-deciding point holds 0.30s")
	_near(match_point["runtime"].stagger.get_value(), 0.0, "a finished match clears the gauge (no band over the result or loot screen)")

	var final_decisive := _setup(["stagger", "score_beat"], true)
	final_decisive["flow"].match_finished = true
	var final_owner := OwnerFake.new()
	Driver.new().handle_score_event("player", final_owner, final_decisive["registry"])
	_near(final_decisive["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_DECISIVE_SEC, "a match-ending decisive point still holds 0.4s")
	_expect(final_decisive["audio"].gong == 0, "a match-ending decisive point leaves the stage-clear gong alone")
	_near(final_owner.special_gauge, 500.0, "a match-ending decisive point still fills energy")


func _driver_cancelled_score_contract() -> void:
	var setup := _setup(["stagger", "score_beat"], true)
	setup["flow"].mode = "cancel"
	var owner := OwnerFake.new()
	Driver.new().handle_score_event("player", owner, setup["registry"])
	_expect(setup["flow"].calls == 1, "fixture: the flow driver ran")
	_expect(not bool(setup["scoreboard"].is_active()), "fixture: a cancelled point starts no scoreboard")
	_near(owner.special_gauge, 120.0, "a cancelled point grants no decisive energy")
	_expect(setup["runtime"].get_last_score_result().is_empty(), "a cancelled point is never committed")
	_expect(setup["audio"].gong == 0, "a cancelled point strikes no gong")
	_expect(not bool(setup["runtime"].presentation.get_debug_state().get("decisive_active", true)), "a cancelled point shows no decisive bloom")

	var boss_cancel := _setup(["stagger", "score_beat"], false)
	for _index in range(4):
		boss_cancel["runtime"].stagger.charge(Stagger.KIND_EDGE_HIT, 10.0, 0)
	boss_cancel["flow"].mode = "cancel"
	Driver.new().handle_score_event("boss", OwnerFake.new(), boss_cancel["registry"])
	_near(boss_cancel["runtime"].stagger.get_value(), 40.0, "a cancelled boss point (foul whistle, revival) keeps the gauge")


func _driver_switch_contract() -> void:
	var off := _setup(["stagger"], true)
	Experiment.debug_set_features([])
	var owner := OwnerFake.new()
	Driver.new().handle_score_event("player", owner, off["registry"])
	_expect(off["runtime"].get_last_score_result().is_empty(), "off: the score path never consults the runtime")
	_near(owner.special_gauge, 120.0, "off: no decisive energy")
	_near(off["scoreboard"].get_impact_hold_remaining(), 0.0, "off: no beat")
	_expect(off["flow"].calls == 1, "off: the normal flow still runs")

	var beat_only := _setup(["stagger"], true)
	Experiment.debug_set_features(["score_beat"])
	var beat_owner := OwnerFake.new()
	Driver.new().handle_score_event("player", beat_owner, beat_only["registry"])
	_near(beat_only["scoreboard"].get_impact_hold_remaining(), Runtime.SCORE_BEAT_NORMAL_SEC, "score_beat alone holds a plain beat")
	_near(beat_owner.special_gauge, 120.0, "score_beat alone never grants decisive energy")
	Experiment.debug_clear_override()


func _global_rng_contract() -> void:
	seed(4242)
	var control: Array[int] = [randi(), randi(), randi()]
	seed(4242)
	var setup := _setup(["stagger", "score_beat", "sweet_spot"], true)
	var runtime: Object = setup["runtime"]
	var feedback: Object = Feedback.new()
	runtime.presentation.trigger_sweet_spot(Vector2(400.0, 690.0))
	runtime.presentation.trigger_break(Vector2(667.0, 45.0))
	runtime.presentation.trigger_decisive(Vector2(820.0, -4.0), 1334.0)
	for _frame in range(40):
		feedback.update(DELTA, 1)
		runtime.update(DELTA, _effects_context(Vector2(0.0, -8.0), setup["registry"]), {"feedback": feedback, "status_effect_state": setup["status"]}, false)
	var observed: Array[int] = [randi(), randi(), randi()]
	_expect(observed == control, "gauge, break, sweet, decisive and their shakes never consume the global RNG")
	seed(4242)
	randf()
	var shifted: Array[int] = [randi(), randi(), randi()]
	_expect(shifted != control, "negative control: one global randf() does shift the stream")
	Experiment.debug_clear_override()


func _light_not_stroke_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/effects/scoring_feel_presentation.gd")
	for stroke in ["draw_line(", "draw_arc(", "draw_polyline(", "draw_rect(", "draw_circle(", "draw_colored_polygon("]:
		_expect(not source.contains(stroke), "the presentation draws no %s (light only)" % stroke)
	_expect(not source.contains(".gdshader") and not source.contains("ShaderMaterial"), "no new shader, so no PSO prewarm step")
	for section in ["func _draw_gauge(", "func _draw_break(", "func _draw_sweet(", "func _draw_decisive("]:
		var body: String = SourceContractFunctionBody.extract(source, section)
		_expect(not body.is_empty(), "%s exists" % section)
		_expect(not body.contains(".append(") and not body.contains(".new("), "%s allocates nothing" % section)
	var gauge_body: String = SourceContractFunctionBody.extract(source, "func _draw_gauge(")
	var soot_at: int = gauge_body.find("GOLD_SOOT, GAUGE_TRACK_ALPHA")
	var fill_light_at: int = gauge_body.find("GOLD_HALO, (0.82")
	_expect(soot_at > 0 and fill_light_at > soot_at, "the gauge lays the ink track beneath the gold fill")
	_expect(source.contains("func bake_capsule_texture()") and gauge_body.contains("_capsule_texture if _capsule_texture != null else glow"), "the band is a baked capsule, peeked (never built) in the draw path")


func _localization_contract() -> void:
	var row: Array = BattleUiLocalization.TEXT.get(Presentation.DECISIVE_TEXT, [])
	_expect(row.size() == 6, "결정타! has six translations")
	for index in range(row.size()):
		var text := str(row[index])
		_expect(not text.strip_edges().is_empty(), "translation %d is not empty" % index)
		_expect(not _has_hangul(text), "translation %d carries no Hangul" % index)
	for locale in Presentation.LOCALES:
		var translated: String = Presentation.translate_for(Presentation.DECISIVE_TEXT, locale)
		_expect(not translated.is_empty(), "prewarm text resolves for %s" % locale)
		if locale != "ko":
			_expect(not _has_hangul(translated), "%s text is translated" % locale)


func _reset_boundary_contract() -> void:
	var setup := _setup(["stagger", "score_beat"], false)
	var runtime: Object = setup["runtime"]
	runtime.stagger.charge(Stagger.KIND_EDGE_HIT, 60.0, 0)
	runtime.presentation.trigger_decisive(Vector2(500.0, -3.0), 1334.0)
	ResetController.new().reset_stage_state({"scoring_feel_runtime": runtime})
	_near(runtime.stagger.get_value(), 0.0, "battle reset clears the gauge")
	_expect(not runtime.presentation.has_visible_work(), "battle reset clears every scoring-feel light")
	var cleanup_source: String = FileAccess.get_file_as_string("res://scripts/ball/ball_round_cleanup.gd")
	_expect(not cleanup_source.contains("scoring_feel"), "the serve/score reset does NOT clear the decisive FX it would kill on frame one")
	Experiment.debug_clear_override()


func _wiring_order_contract() -> void:
	var driver_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_scene_match_event_driver.gd")
	var capture_at: int = driver_source.find("scoring_feel.capture_score(scoring_side, registry)")
	var flow_at: int = driver_source.find("match_flow_driver.handle_score_event(")
	var commit_at: int = driver_source.find("scoring_feel.commit_score(")
	_expect(capture_at > 0 and flow_at > capture_at, "the decisive window is read before the score flow")
	_expect(commit_at > flow_at, "the result is committed after the score flow")
	_expect(driver_source.contains("not scoreboard_was_active and _is_scoreboard_active(registry)"), "commit only when this point started the scoreboard")


func _draw_path_contract() -> void:
	var setup := _setup(["stagger", "score_beat"], false)
	var runtime: Object = setup["runtime"]
	runtime.stagger.charge(Stagger.KIND_EDGE_HIT, 60.0, 0)
	var feedback: Object = Feedback.new()
	for _frame in range(14):
		feedback.update(DELTA, 1)
		runtime.update(DELTA, _effects_context(Vector2(0.0, 8.0), setup["registry"]), {"feedback": feedback, "status_effect_state": setup["status"]}, false)
	var canvas := ProbeCanvas.new()
	canvas.name = "ScoringFeelProbe"
	canvas.runtime = runtime
	canvas.draw_context = {"boss_pos": Vector2(617.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var gauge_only: int = canvas.last_drawn
	_expect(gauge_only >= 4, "a real _draw paints the stagger gauge (commands %d)" % gauge_only)
	runtime.presentation.trigger_decisive(Vector2(900.0, -2.0), 1334.0)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn >= gauge_only + 6, "the decisive bloom and text add commands (%d)" % canvas.last_drawn)
	runtime.reset()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.last_drawn == 0, "a reset runtime draws nothing")

	# 게이지는 보스 스프라이트와 같은 보간 위치를 쓴다(이전 물리 위치 → 현재 위치).
	var just_ticked := {
		"boss_pos": Vector2(100.0, 25.0),
		"boss_pos_prev": Vector2(80.0, 25.0),
		"boss_interp_last_physics_usec": Time.get_ticks_usec(),
		"boss_render_interpolation_enabled": true,
	}
	var interpolated: Vector2 = Runtime.render_boss_pos(just_ticked)
	_expect(interpolated.x >= 80.0 and interpolated.x < 95.0, "right after a physics tick the gauge sits near the previous boss position (x %.2f)" % interpolated.x)
	just_ticked["boss_render_interpolation_enabled"] = false
	_near(Runtime.render_boss_pos(just_ticked).x, 100.0, "with interpolation off the gauge uses the physics position")
	var stale := just_ticked.duplicate()
	stale["boss_render_interpolation_enabled"] = true
	stale["boss_interp_last_physics_usec"] = Time.get_ticks_usec() - 1000000
	_near(Runtime.render_boss_pos(stale).x, 100.0, "a full tick later the gauge reaches the current position")

	var drawer: Object = EffectsDrawer.new()
	var spy := DrawSpy.new()
	var spy_registry := Registry.new()
	spy_registry.modules["scoring_feel_runtime"] = spy
	drawer.draw_scoring_feel(canvas, spy_registry, Vector2.ZERO, {})
	_expect(spy.calls == 1, "the impact pass peeks the cached runtime and draws it")
	drawer.draw_scoring_feel(canvas, Registry.new(), Vector2.ZERO, {})
	drawer.draw_scoring_feel(RefCounted.new(), spy_registry, Vector2.ZERO, {})
	_expect(spy.calls == 1, "no cached runtime or a non-canvas draws nothing")
	canvas.queue_free()
	Experiment.debug_clear_override()


func _setup(features: Array, dizzy: bool) -> Dictionary:
	Experiment.debug_set_features(features)
	var registry := Registry.new()
	var runtime: Object = Runtime.new()
	var status: Object = StatusState.new()
	var scoreboard: Object = Scoreboard.new()
	var flow := FlowFake.new()
	var audio := AudioSpy.new()
	registry.modules["scoring_feel_runtime"] = runtime
	registry.modules["status_effect_state"] = status
	registry.modules["scoreboard_state"] = scoreboard
	registry.modules["battle_scene_match_flow_driver"] = flow
	registry.modules["game_audio"] = audio
	if dizzy:
		while not runtime.stagger.is_pending_break():
			runtime.stagger.charge(Stagger.KIND_EDGE_HIT, 30.0, 0)
		# 채운 공에서는 무너지지 않는다 — 대기를 연 플레이어의 다음 타구(가운데, 충전 없음)를 먼저 친다.
		runtime.stagger.note_player_paddle_hit(0.5, 600.0, false, 0)
		runtime.stagger.update(DELTA, -7.0, true, status, 0)
		_expect(bool(status.has_status_source("boss", "stun", Stagger.SOURCE)), "fixture: the boss is dizzy")
	return {
		"registry": registry,
		"runtime": runtime,
		"status": status,
		"scoreboard": scoreboard,
		"flow": flow,
		"audio": audio,
	}


func _effects_context(ball_vel: Vector2, registry: Object) -> Dictionary:
	return {
		"ai_mode": "champion",
		"ball_pos": Vector2(600.0, 400.0),
		"ball_vel": ball_vel,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"registry": registry,
	}


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code: int = text.unicode_at(index)
		if (code >= 0xAC00 and code <= 0xD7A3) or (code >= 0x1100 and code <= 0x11FF) or (code >= 0x3130 and code <= 0x318F):
			return true
	return false


func _near(actual: float, expected: float, label: String) -> void:
	_expect(absf(actual - expected) <= 0.001, "%s (expected %.3f, got %.3f)" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("scoring_feel_score_beat_smoke: " + label)
