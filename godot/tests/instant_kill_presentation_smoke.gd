extends SceneTree

## 즉살 연출 씰 (사용자 2026-10-05 "보스가 공을 바로앞에 두고있을 때 … 공이 보스 뒤로 넘어가면서 보스가 패배 … '즉살!'" →
## "이런 득점이 나올때마다 띄우는걸로" → "지맥진동의 바위가 보스앞에있을때 보스가 공을 바위에 때렸을때 … 즉살은 여러경우에서
## 발동이되는데 … 무공이름이 나타나게하지않고 그냥 즉살자체를 고유기 느낌으로").
## 1) 판정 규칙: 보스 재충돌 잠금 중 위로 가는 공이 보스 히트박스와 겹치면 관통. 반대 다리: 잠금 없음, 아래로 감, 보스 없음
##    (굴 복귀), 옆을 지나감, 난쟁이마술 축소로 빗나감. 공 경로·조작 설정 두 컨텍스트가 같은 보스 사각형을 만든다.
## 2) 공 접촉 기록: 후보 → 다른 접촉 뒤 버림, 창 지나면 버림, 리셋에 지움(접촉 수가 맞아도), 같은 관통은 첫 자리를 지킨다.
## 3) 실제 스텝 + 움직임 처리기: 보스가 막 친 공이 되돌아와 보스를 지나 골라인을 넘으면 후보가 남고 득점. 반대 다리: 잠금이
##    풀린 공은 보스가 막는다(관통 표시 없음), 보스 옆으로 지나간 득점은 후보 없음.
## 4) 지맥진동 실제 바위: 보스가 친 공이 바위에 되튀어(플레이어 쪽 접촉) 보스를 지나면 후보가 남는다. 회천비륜·선풍각 코드는
##    즉살을 따로 부르지 않는다(친 기술이 아니라 일어난 일로 판정).
## 5) 득점 초크 포인트(실제 battle_scene_match_event_driver + 실제 ScoreboardState): 발동·두루마리 대기·징·결승점·흐름 안 리셋
##    순서·시계 어긋남. 반대 다리: 보스 득점, 막힌 공, 취소된 득점, 이미 서 있던 득점판.
## 6) 생산 배선: 효과 틱, 모든 캐릭터의 효과 deps·효과 프리웜 계획·부트 모듈 목록(활주구슬 경고 바로 뒤), 카탈로그, 리셋 경계,
##    경기 deps peek, 스텝·처리기 소스 순서.
## 7) 호스트 생명주기: 부트 프리웜 → 캔버스 부착 → 실제 드로어 동기화 → 활성·가름(전장 안만)·다섯 겹, 정지 숨김·재개, 끝, tear_down 회차
##    차단, 경화수월 반전. 역방향: 프리웜 없으면 그리기는 호스트를 만들지 않는다.
## 8) 박자표·기하(이름판). 9) 7개 언어 이름판 글자, 무공 이름 없음. 10) PSO step35·예열 노드. 11) 전역 RNG 무소비.

const Rules := preload("res://scripts/ball/instant_kill_shot_rules.gd")
const BallIntensity := preload("res://scripts/ball/ball_intensity.gd")
const InstantKillState := preload("res://scripts/effects/instant_kill_state.gd")
const Renderer := preload("res://scripts/effects/instant_kill_renderer.gd")
const FxHost := preload("res://scripts/effects/instant_kill_fx_host.gd")
const MotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const MotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const CheongringwiVisionState := preload("res://scripts/characters/cheongringwi_vision_chosik_state.gd")
const MatchEventDriver := preload("res://scripts/core/battle_scene_match_event_driver.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const EffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const CharacterDepsBuilder := preload("res://scripts/core/battle_update_effects_character_deps_builder.gd")
const MatchStateDepsBuilder := preload("res://scripts/core/battle_update_match_state_deps_builder.gd")
const MatchResetController := preload("res://scripts/core/match_reset_controller.gd")
const EffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const BootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const PrewarmPlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const ModuleCatalog := preload("res://scripts/resources/gameplay_effect_audio_module_catalog.gd")
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const EXPECTED_LEG_COUNT := 11
const TICK := 1.0 / 60.0
const CUT_SHADER_PATH := "res://shaders/playfield/instant_kill_cut.gdshader"
const BOSS_POS := Vector2(330.0, 22.0)
const BOSS_SIZE := Vector2(100.0, 40.0)
const BALL_SIZE := 28.6
const CHARACTERS := ["smasher", "viper", "soldier", "blacksmith"]

var _failures: Array[String] = []
var _leg_count := 0


class FakeOwner:
	var boss_pos := BOSS_POS
	var boss_paddle_width := BOSS_SIZE.x
	var boss_hitbox_height := BOSS_SIZE.y
	var current_stage := 1
	var playfield_width := 760.0
	var ball_pos := Vector2(392.0, -12.0)
	var ball_vel := Vector2(2.0, -16.0)


class FakeAudio:
	var gong_count := 0

	func play_decisive_blow_gong() -> void:
		gong_count += 1


class FakeFeedback:
	var pushes: Array[Vector2] = []

	func push_fixed_shake_offset(offset: Vector2) -> void:
		pushes.append(offset)


class FakeRegistry:
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


# 점수 흐름 대역: 실제 match_score_event_controller 처럼 받아들인 득점에 득점판을 세운다.
# mode: accept / finish(결승점) / cancel(취소: 득점판 없음) / accept_after_reset(흐름 안에서 공 기록이 리셋된 뒤 득점판).
class FakeMatchFlow:
	var mode := "accept"
	var scoreboard: Object = null
	var intensity: Object = null
	var calls := 0

	func handle_score_event(_registry: Object, scoring_side: String, _reset_ball_callback: Callable, _current_stage: int = 1, _owner: Object = null) -> void:
		calls += 1
		if mode == "cancel":
			return
		if mode == "accept_after_reset" and intensity != null:
			intensity.reset()
		var player_points := 3 if scoring_side == "player" else 1
		scoreboard.start(player_points, 1, mode == "finish", scoring_side, 7)


class FieldCanvas extends Node2D:
	pass


class PlanOwner:
	extends RefCounted

	var current_stage := 1
	var selected_character_type := "smasher"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	ImpactFlareTextureCache.prewarm()
	_verify_rules()
	_verify_contact_ledger()
	_verify_motion_step_pierce()
	_verify_cheongringwi_rock_pierce()
	_verify_score_choke_point()
	_verify_production_wiring()
	await _verify_host_lifecycle()
	_verify_timeline_and_geometry()
	_verify_localized_texts()
	await _verify_pso_coverage_and_warm_node()
	await _verify_global_rng_untouched()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("instant_kill_presentation_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error("instant_kill_presentation_smoke: " + failure)
	print("instant_kill_presentation_smoke: FAILED %d" % _failures.size())
	quit(1)


func _ball_context(cooldown: float = 8.0) -> Dictionary:
	return {
		"width": 760.0,
		"height": 750.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"boss_pos": BOSS_POS,
		"boss_paddle_size": BOSS_SIZE,
		"boss_paddle_width": BOSS_SIZE.x,
		"boss_hitbox_height": BOSS_SIZE.y,
		"boss_collision_shrink_scale": 1.0,
		"boss_collision_cooldown": cooldown,
		"hitbox_padding": 5.0,
		"ball_size": BALL_SIZE,
		"max_step_distance": 12.0,
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"current_stage": 1,
	}


# 1) 판정 규칙.
func _verify_rules() -> void:
	_leg_count += 1
	var context := _ball_context()
	var rect: Rect2 = Rules.resolve_boss_rect(context)
	_expect(rect.is_equal_approx(Rect2(325.0, 17.0, 110.0, 50.0)), "boss rect matches the collision detector (padding 5): %s" % rect)
	var player_config := {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_SIZE.x, "boss_hitbox_height": BOSS_SIZE.y}
	_expect(Rules.resolve_boss_rect(player_config).is_equal_approx(rect), "player control config (width/height keys) resolves the same boss rect")
	_expect(Rules.resolve_boss_rect({}).size == Vector2.ZERO, "no boss position = no rect")
	var inside := Vector2(380.0, 70.0)
	_expect(Rules.is_piercing_boss(inside, Vector2(1.0, -14.0), BALL_SIZE, context), "an upward ball overlapping the boss during its no-collision window pierces")
	_expect(not Rules.is_piercing_boss(inside, Vector2(1.0, -14.0), BALL_SIZE, _ball_context(0.0)), "without the window the boss collides instead (no pierce)")
	_expect(not Rules.is_piercing_boss(inside, Vector2(0.0, 12.0), BALL_SIZE, context), "a downward ball is not a pierce")
	var blocked := _ball_context()
	blocked["boss_collision_blocked"] = true
	_expect(not Rules.is_piercing_boss(inside, Vector2(0.0, -12.0), BALL_SIZE, blocked), "a boss that is not there (tunnel return) is not pierced")
	_expect(not Rules.is_piercing_boss(Vector2(470.0, 40.0), Vector2(0.0, -12.0), BALL_SIZE, context), "a ball passing beside the boss is not a pierce")
	var edge := Vector2(443.0, 40.0)
	_expect(Rules.is_piercing_boss(edge, Vector2(0.0, -12.0), BALL_SIZE, context), "an edge overlap pierces the full-size boss")
	var shrunk := _ball_context()
	shrunk["boss_collision_shrink_scale"] = 0.5
	_expect(not Rules.is_piercing_boss(edge, Vector2(0.0, -12.0), BALL_SIZE, shrunk), "the same edge misses the dwarf-shrunk boss")
	_expect(Rules.is_known_source(Rules.SOURCE_BOSS_PIERCE) and not Rules.is_known_source("shield_kiting"), "only the pierce event is a source")


# 2) 공 접촉 기록.
func _verify_contact_ledger() -> void:
	_leg_count += 1
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	intensity.mark_instant_kill_candidate(Rules.SOURCE_BOSS_PIERCE, Vector2(380.0, 60.0), Vector2(0.0, -14.0), 1000)
	var candidate: Dictionary = intensity.peek_instant_kill_candidate(1100)
	_expect(str(candidate.get("source", "")) == Rules.SOURCE_BOSS_PIERCE, "a fresh candidate is visible")
	_expect(intensity.peek_instant_kill_candidate(1000 + BallIntensity.INSTANT_KILL_WINDOW_MSEC + 1).is_empty(), "a candidate older than the window is dropped")
	intensity.register_hit("boss")
	_expect(intensity.peek_instant_kill_candidate(1100).is_empty(), "any later contact drops the candidate")
	# 리셋은 접촉 수를 0 으로 되돌린다: 접촉 수가 0 일 때 남긴 후보는 리셋 뒤에도 수가 맞으므로 reset() 이 직접 지워야 한다.
	var fresh: Object = BallIntensity.new()
	fresh.mark_instant_kill_candidate(Rules.SOURCE_BOSS_PIERCE, Vector2.ZERO, Vector2.UP, 2000)
	fresh.reset()
	_expect(fresh.peek_instant_kill_candidate(2000).is_empty(), "round reset clears the candidate even when the contact count still matches")
	# 같은 관통은 처음 들어간 자리를 지키고, 새 접촉 뒤의 관통은 새로 남는다.
	var ledger: Object = BallIntensity.new()
	_expect(Rules.record_boss_pierce({"ball_intensity": ledger}, Vector2(380.0, 80.0), Vector2(0.0, -14.0)), "the first pierce frame records")
	_expect(not Rules.record_boss_pierce({"ball_intensity": ledger}, Vector2(380.0, 66.0), Vector2(0.0, -14.0)), "later frames of the same pierce keep the entry point")
	_expect((ledger.peek_instant_kill_candidate().get("hit_pos", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(380.0, 80.0)), "the entry point is kept")
	ledger.register_hit("player")
	_expect(Rules.record_boss_pierce({"ball_intensity": ledger}, Vector2(390.0, 70.0), Vector2(0.0, -14.0)), "a pierce after a new contact records again")
	var registry := FakeRegistry.new()
	var peeked: Object = BallIntensity.new()
	registry.instances["ball_intensity"] = peeked
	_expect(Rules.record_boss_pierce({"registry": registry}, Vector2(380.0, 80.0), Vector2(0.0, -14.0)) and not peeked.peek_instant_kill_candidate().is_empty(), "deps without ball_intensity reach the ledger through the registry peek")


# 3) 실제 스텝 + 움직임 처리기.
func _verify_motion_step_pierce() -> void:
	_leg_count += 1
	# 보스가 막 친 공(접촉 1)이 무엇에 되튀어 보스 바로 아래에서 위로 올라온다(잠금 6 프레임 남음).
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	var outcome := _run_processor_until_score(intensity, Vector2(392.0, 100.0), Vector2(0.6, -15.0), 6.0)
	_expect(outcome == "player", "the returned ball passes through the boss and scores (outcome %s)" % outcome)
	var candidate: Dictionary = intensity.peek_instant_kill_candidate()
	_expect(str(candidate.get("source", "")) == Rules.SOURCE_BOSS_PIERCE, "the production motion step records the pierce on the ball ledger")
	var hit_pos: Vector2 = candidate.get("hit_pos", Vector2.ZERO)
	_expect(Rules.resolve_boss_rect(_ball_context()).grow(BALL_SIZE * 0.5).has_point(hit_pos), "the recorded point is where the ball entered the boss (%s)" % hit_pos)
	# 반대: 잠금이 풀린 공은 보스가 막는다(보스 패들 이벤트, 관통 표시 없음).
	var stepper: Object = MotionStepper.new()
	var blocked_context := _ball_context(0.0)
	var blocked: Dictionary = stepper.step(Vector2(392.0, 100.0), Vector2(0.0, -15.0), Vector2(0.0, -15.0), blocked_context)
	for _frame in 6:
		if str(blocked.get("event", "")) != "none":
			break
		blocked = stepper.step(_vec(blocked.get("ball_pos")), Vector2(0.0, -15.0), Vector2(0.0, -15.0), blocked_context)
	_expect(str(blocked.get("event", "")) == "boss_paddle" and not blocked_context.has("instant_kill_pierce_pos"), "with the window closed the boss collides and nothing is marked")
	# 반대: 보스 옆으로 지나간 득점은 관통이 아니다.
	var beside: Object = BallIntensity.new()
	beside.register_hit("boss")
	var beside_outcome := _run_processor_until_score(beside, Vector2(520.0, 100.0), Vector2(0.0, -15.0), 6.0)
	_expect(beside_outcome == "player" and beside.peek_instant_kill_candidate().is_empty(), "a score beside the boss is not an instant kill")


func _run_processor_until_score(intensity: Object, ball_pos: Vector2, ball_vel: Vector2, cooldown: float) -> String:
	var processor: Object = MotionEventProcessor.new()
	var deps := {"motion_stepper": MotionStepper.new(), "ball_intensity": intensity}
	var scene := {"ball_pos": ball_pos, "ball_vel": ball_vel, "ball_impact_boost": 1.0, "boss_collision_cooldown": cooldown, "player_collision_cooldown": 0.0}
	for _frame in 20:
		var outcome: String = processor.step_motion(scene, 1.0, _ball_context(cooldown), deps, {})
		if outcome != "":
			return outcome
		scene["boss_collision_cooldown"] = maxf(0.0, float(scene["boss_collision_cooldown"]) - 1.0)
	return ""


# 4) 지맥진동 실제 바위: 보스가 친 공이 보스 앞 바위에 되튄다.
func _verify_cheongringwi_rock_pierce() -> void:
	_leg_count += 1
	var vision: Object = CheongringwiVisionState.new()
	var rock_pos := Vector2(386.0, 118.0)
	vision.rocks = [{
		"pos": rock_pos,
		"radius": 30.0,
		"falling": false,
		"drop_delay": 0.0,
		"collision_cooldown": 0.0,
		"quake_offset": Vector2.ZERO,
		"life_remaining": 5.0,
	}]
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	var reflected: Dictionary = vision.apply_ball_motion(rock_pos + Vector2(4.0, -40.0), Vector2(0.4, 12.0), BALL_SIZE, BOSS_POS, BOSS_SIZE.x, BOSS_SIZE.y, "boss", {}, 1.0)
	_expect(bool(reflected.get("cheongringwi_vision_reflected", false)), "the rock reflects the boss-hit ball")
	var bounce: Vector2 = reflected.get("ball_vel", Vector2.ZERO)
	_expect(bounce.y < 0.0, "the rock sends the ball back toward the boss (%s)" % bounce)
	# 생산 경로(ball_update_controller._apply_cheongringwi_vision_chosik)는 되튐을 플레이어 쪽 접촉으로 등록한다.
	intensity.register_contact("cheongringwi_vision_dragon_torrent", "player", {"source": "cheongringwi_vision_dragon_torrent", "reflection": true})
	var outcome := _run_processor_until_score(intensity, reflected.get("ball_pos", rock_pos), bounce, 8.0)
	_expect(outcome == "player", "the rock-bounced ball passes the boss and scores (outcome %s)" % outcome)
	_expect(str(intensity.peek_instant_kill_candidate().get("source", "")) == Rules.SOURCE_BOSS_PIERCE, "the 지맥진동 rock case is an instant kill too")
	# 친 기술이 아니라 일어난 일로 판정: 두 스킬 코드는 즉살을 따로 부르지 않는다.
	for path in ["res://scripts/characters/smasher_shield_kiting_state.gd", "res://scripts/characters/viper_skill_shadow_step_runtime.gd"]:
		_expect(not FileAccess.get_file_as_string(path).contains("InstantKillShotRules"), "%s does not special-case instant kills" % path.get_file())


# 5) 득점 초크 포인트.
func _verify_score_choke_point() -> void:
	_leg_count += 1
	var accepted := _run_score("player", "accept")
	var state: Object = accepted.state
	var scoreboard: Object = accepted.scoreboard
	_expect(bool(state.active) and int(state.get_trigger_count()) == 1, "an accepted pierce score triggers 즉살")
	_expect(str(state.source) == Rules.SOURCE_BOSS_PIERCE and not bool(state.match_finished), "the trigger carries the pierce source")
	_expect(is_equal_approx(float(scoreboard.get_impact_hold_remaining()), InstantKillState.SCOREBOARD_HOLD_SEC), "the scroll waits for the whole presentation (%.3f)" % float(scoreboard.get_impact_hold_remaining()))
	_expect(int((accepted.audio as FakeAudio).gong_count) == 1, "a non-final 즉살 rings the decisive gong once")
	_expect((accepted.intensity as Object).peek_instant_kill_candidate().is_empty(), "the score consumes the candidate")
	scoreboard.update_scoreboard(InstantKillState.SCOREBOARD_HOLD_SEC - 0.05)
	_expect(is_zero_approx(float(scoreboard.get_timer())), "the scroll is still held near the end of the presentation")
	scoreboard.update_scoreboard(0.10)
	scoreboard.update_scoreboard(0.10)
	_expect(float(scoreboard.get_timer()) > 0.0, "the scroll advances after the presentation")
	# 연출 시계(물리)가 두루마리 대기(process 시간)보다 늦게 흘러도 연출이 끝나기 전에 두루마리가 덮지 않는다.
	var drift := _run_score("player", "accept")
	var drift_state: Object = drift.state
	var drift_board: Object = drift.scoreboard
	drift_board.update_scoreboard(InstantKillState.SCOREBOARD_HOLD_SEC - 0.1)
	drift_state.update(TICK * 6.0, null)
	drift_board.update_scoreboard(0.2)
	drift_board.update_scoreboard(0.1)
	_expect(is_zero_approx(float(drift_board.get_timer())) and bool(drift_state.active), "a lagging presentation clock keeps the scroll held until it ends")
	var finished := _run_score("player", "finish")
	_expect(bool((finished.state as Object).active) and bool((finished.state as Object).match_finished), "the match-finishing 즉살 still plays")
	_expect(int((finished.audio as FakeAudio).gong_count) == 0, "the match-finishing 즉살 leaves the gong to the stage clear cue")
	var reset_inside_flow := _run_score("player", "accept_after_reset")
	_expect(bool((reset_inside_flow.state as Object).active), "the candidate is captured before the flow (a reset inside the flow cannot erase it)")
	_expect(not bool((_run_score("boss", "accept").state as Object).active), "a boss score never triggers 즉살")
	_expect(not bool((_run_score("player", "cancel").state as Object).active), "a cancelled score (no scoreboard) never triggers 즉살")
	_expect(not bool((_run_score("player", "accept", true).state as Object).active), "a ball touched after the pierce never triggers 즉살")
	_expect(not bool((_run_score("player", "accept", false, true).state as Object).active), "a score while the scoreboard was already up never triggers 즉살")
	var boss_side := _run_score("boss", "accept")
	_expect((boss_side.intensity as Object).peek_instant_kill_candidate().is_empty(), "a boss score also consumes the stale candidate")


func _run_score(scoring_side: String, mode: String, touched_after: bool = false, scoreboard_already_up: bool = false) -> Dictionary:
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	intensity.mark_instant_kill_candidate(Rules.SOURCE_BOSS_PIERCE, Vector2(392.0, 70.0), Vector2(2.0, -16.0))
	if touched_after:
		intensity.register_hit("boss")
	var scoreboard: Object = ScoreboardState.new()
	if scoreboard_already_up:
		scoreboard.start(2, 1, false, "player", 7)
	var state: Object = InstantKillState.new()
	var audio := FakeAudio.new()
	var flow := FakeMatchFlow.new()
	flow.mode = mode
	flow.scoreboard = scoreboard
	flow.intensity = intensity
	var registry := FakeRegistry.new()
	registry.instances = {
		"ball_intensity": intensity,
		"instant_kill_state": state,
		"scoreboard_state": scoreboard,
		"game_audio": audio,
		"battle_scene_match_flow_driver": flow,
	}
	var driver: Object = MatchEventDriver.new()
	driver.handle_score_event(scoring_side, FakeOwner.new(), registry)
	_expect(flow.calls == 1, "the score flow ran once (%s/%s)" % [scoring_side, mode])
	return {"state": state, "scoreboard": scoreboard, "audio": audio, "intensity": intensity}


# 6) 생산 배선.
func _verify_production_wiring() -> void:
	_leg_count += 1
	var state: Object = InstantKillState.new()
	state.trigger(_sample_trigger_data())
	var feedback := FakeFeedback.new()
	var controller: Object = EffectsUpdateController.new()
	controller._update_instant_kill(TICK, feedback, {"instant_kill_state": state})
	controller._update_instant_kill(TICK, feedback, {"instant_kill_state": state})
	_expect(is_equal_approx(float(state.frame), 2.0), "the effects tick advances the presentation clock in 60fps frames (%.3f)" % float(state.frame))
	_expect(feedback.pushes.size() == 2 and feedback.pushes[1].length() > 0.1, "the tick pushes the deterministic shake channel")
	for _step in int(Renderer.FRAME_TOTAL):
		controller._update_instant_kill(TICK, feedback, {"instant_kill_state": state})
	_expect(not bool(state.active), "the presentation retires itself at FRAME_TOTAL")
	var update_body := SourceContractFunctionBody.extract(FileAccess.get_file_as_string("res://scripts/effects/battle_effects_update_controller.gd"), "func update(")
	_expect(update_body.contains("_update_instant_kill(delta, feedback, deps)"), "the production effects update calls the tick")
	# 모든 캐릭터: 효과 deps, 효과 프리웜 계획(정확히 한 번), 부트 모듈 목록(활주구슬 경고 바로 뒤, GRT-035).
	var registry := FakeRegistry.new()
	registry.instances["instant_kill_state"] = state
	var builder: Object = CharacterDepsBuilder.new()
	var planner: Object = PrewarmPlan.new()
	for character: String in CHARACTERS:
		_expect(builder.build_deps(registry, character).get("instant_kill_state", null) == state, "%s effects deps carry the presentation" % character)
		var plan_owner := PlanOwner.new()
		plan_owner.selected_character_type = character
		_expect((planner.get_effects_context_keys(plan_owner) as Array).count("instant_kill_state") == 1, "%s effects prewarm plan carries it exactly once" % character)
		var keys: Array[String] = BootWarmupPlan.get_selected_character_runtime_module_keys(character)
		var kill_index := keys.find("instant_kill_state")
		_expect(kill_index > 0 and kill_index == keys.find("hud_dash_pocket_alert_presentation") + 1, "%s boot modules carry instant_kill_state right after the shared tail" % character)
	_expect(str(Dictionary(ModuleCatalog.MODULES.get("instant_kill_state", {})).get("path", "")) == "res://scripts/effects/instant_kill_state.gd", "module catalog registers the presentation")
	var empty_registry := FakeRegistry.new()
	_expect(MatchStateDepsBuilder.new().build_deps(empty_registry).get("instant_kill_state", "missing") == null, "match deps peek (no creation) when the module is absent")
	var live: Object = InstantKillState.new()
	live.trigger(_sample_trigger_data())
	var reset_registry := FakeRegistry.new()
	reset_registry.instances["instant_kill_state"] = live
	var reset_deps: Dictionary = MatchStateDepsBuilder.new().build_deps(reset_registry)
	_expect(reset_deps.get("instant_kill_state", null) == live, "match deps carry the live presentation")
	MatchResetController.new().reset_stage_state(reset_deps)
	_expect(not bool(live.active), "the reset/cancel/stage boundary clears the presentation")
	# 소스 순서: 스텝은 보스 충돌 판정 바로 앞에서 관통을 보고, 처리기는 스텝 뒤에 기록한다.
	var stepper_body := SourceContractFunctionBody.extract(FileAccess.get_file_as_string("res://scripts/ball/ball_motion_stepper.gd"), "func step(")
	var pierce_index := stepper_body.find("InstantKillShotRules.is_piercing_boss(")
	_expect(pierce_index >= 0 and pierce_index < stepper_body.find("collision_detector.check_paddles("), "the stepper observes the pierce right before the boss collision check")
	var processor_body := SourceContractFunctionBody.extract(FileAccess.get_file_as_string("res://scripts/ball/ball_motion_event_processor.gd"), "func step_motion(")
	_expect(processor_body.find("motion_stepper.step(") < processor_body.find("InstantKillShotRules.record_boss_pierce("), "the processor records after the step")


func _sample_trigger_data(finished: bool = false) -> Dictionary:
	var boss_rect := Rect2(BOSS_POS, BOSS_SIZE)
	return {
		"source": Rules.SOURCE_BOSS_PIERCE,
		"hit_pos": Vector2(392.0, 70.0),
		"hit_vel": Vector2(1.5, -15.0),
		"boss_rect": boss_rect,
		"boss_center": boss_rect.get_center() + Vector2(0.0, 25.0),
		"field_width": 760.0,
		"match_finished": finished,
	}


# 7) 호스트 생명주기(부트 프리웜 → 부착 → 실제 드로어 동기화).
func _verify_host_lifecycle() -> void:
	_leg_count += 1
	var canvas := FieldCanvas.new()
	root.add_child(canvas)
	var bare: Object = InstantKillState.new()
	bare.trigger(_sample_trigger_data())
	var bare_registry := FakeRegistry.new()
	bare_registry.instances["instant_kill_state"] = bare
	var drawer: Object = EffectsDrawer.new()
	drawer.sync_instant_kill(canvas, bare_registry, Vector2.ZERO, {"width": 760.0})
	_expect(bare.get_fx_host() == null and BattleFxRegistry.find_host(canvas, InstantKillState.FX_HOST_NAME) == null, "the draw path never allocates the host without the boot prewarm")
	var state: Object = InstantKillState.new()
	state.prewarm_assets()
	state.prewarm_runtime_nodes(canvas)
	await process_frame
	var host: Node = state.get_fx_host()
	_expect(host != null and BattleFxRegistry.is_host_on_canvas(host, canvas), "boot prewarm builds the host and attaches it to the battle canvas")
	_expect(bool(state.get_pipeline_status().get("host_prewarmed", false)), "pipeline status reports the prewarmed host")
	var registry := FakeRegistry.new()
	registry.instances["instant_kill_state"] = state
	state.trigger(_sample_trigger_data())
	drawer.sync_instant_kill(canvas, registry, Vector2.ZERO, {"width": 760.0})
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.active) and bool(status.visible), "the production drawer sync activates the host")
	_expect(bool(status.playfield_clip_active), "playfield layers live inside a field-sized clip (GRT-045)")
	_expect(bool(status.add_layers), "glow and spark layers carry the additive material")
	_expect(bool(status.cut_uses_screen_texture) and bool(status.back_buffer_rect), "the cut reads the screen through a rect back-buffer copy")
	_expect(not Dictionary(status.texts).has("caption") and str(Dictionary(status.texts).get("kill", "")) != "", "the name plate carries only the 즉살 title (no skill name)")
	state.frame = 2.0
	state.last_update_msec = Time.get_ticks_msec()
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.cut_visible) and float(status.cut_shift_px) > 0.0 and float(status.cut_flash) > 0.0, "the boss picture itself is cut and blanched at the slash beat")
	# 보스가 맨 위(시각 중심 y 67, 가름 반경 120)라 자르지 않으면 가름 사각형이 전장 위 상단 전광판까지 올라간다(GRT-045).
	var cut_rect: Rect2 = status.cut_rect_global
	_expect(cut_rect.size.y > 0.0 and cut_rect.position.y >= -0.01 and cut_rect.end.y <= 750.01 and cut_rect.position.x >= -0.01 and cut_rect.end.x <= 760.01, "the cut stays inside the playfield, never on the top HUD scoreboard (%s)" % cut_rect)
	_expect(int(status.ink_drawn) >= 2 and int(status.glow_drawn) > 0 and int(status.spark_drawn) > 0, "three playfield layers draw (%s/%s/%s)" % [status.glow_drawn, status.ink_drawn, status.spark_drawn])
	var stroke_start: Vector2 = status.stroke_start
	var stroke_end: Vector2 = status.stroke_end
	_expect(stroke_end.y < BOSS_POS.y and stroke_start.y > BOSS_POS.y + BOSS_SIZE.y, "the stroke runs from in front of the boss through and past it")
	state.last_update_msec = Time.get_ticks_msec() - 1000
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.stalled) and not bool(status.visible), "a stalled physics clock hides the presentation")
	state.frame = Renderer.SEAL_STAMP + 2.0
	state.last_update_msec = Time.get_ticks_msec()
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.stalled) and bool(status.visible), "the presentation resumes with the physics clock")
	_expect(int(status.title_drawn) >= 8, "the name plate draws band, title and seal (%s)" % status.title_drawn)
	var title: Vector2 = status.title_screen
	_expect(is_equal_approx(title.x, 380.0), "the name plate sits on the field's horizontal center")
	var mirrored_layout := {"width": 760.0, "render_scale": 1.0, "game_offset": Vector2.ZERO, "mirrored": true}
	state.sync_fx_host(canvas, mirrored_layout, Vector2.ZERO, 1.0)
	await process_frame
	var mirrored_start: Vector2 = host.get_debug_status().stroke_start
	_expect(is_equal_approx(mirrored_start.x, 760.0 - stroke_start.x), "the mirrored playfield flips the slash")
	state.frame = Renderer.FRAME_TOTAL - 0.5
	state.update(TICK, null)
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.active) and not bool(status.visible), "host retires when the presentation ends")
	state.trigger(_sample_trigger_data())
	state.sync_fx_host(canvas, {"width": 760.0}, Vector2.ZERO, 1.0)
	_expect(bool(host.get_debug_status().active), "a new trigger re-activates the host")
	host.tear_down(false)
	state.sync_fx_host(canvas, {"width": 760.0}, Vector2.ZERO, 1.0)
	_expect(not bool(host.get_debug_status().active), "the torn-down serial cannot resurrect")
	state.trigger(_sample_trigger_data())
	state.sync_fx_host(canvas, {"width": 760.0}, Vector2.ZERO, 1.0)
	_expect(bool(host.get_debug_status().active), "the next trigger is not suppressed")
	state.clear()
	_expect(not bool(host.get_debug_status().active), "clear() lowers the host")
	canvas.queue_free()
	await process_frame


# 8) 박자표·기하.
func _verify_timeline_and_geometry() -> void:
	_leg_count += 1
	_expect(is_equal_approx(InstantKillState.SCOREBOARD_HOLD_SEC * 60.0, Renderer.FRAME_TOTAL), "the scroll hold equals the presentation length")
	_expect(InstantKillState.SCOREBOARD_HOLD_SEC <= ScoreboardState.IMPACT_HOLD_MAX_SEC, "the hold fits the scoreboard impact-hold ceiling")
	_expect(Renderer.slash_reveal(0.0) > 0.0 and is_equal_approx(Renderer.slash_reveal(Renderer.SLASH_END), 1.0), "the slash shows on frame 0 and completes by SLASH_END")
	_expect(Renderer.cut_amount(Renderer.CUT_OPEN_END) > 0.99 and Renderer.cut_amount(Renderer.CUT_CLOSE_START) > 0.99, "the cut holds open")
	_expect(is_zero_approx(Renderer.cut_amount(Renderer.CUT_CLOSE_END)) and is_zero_approx(Renderer.cut_amount(Renderer.FRAME_TOTAL)), "the cut closes back to exactly zero")
	_expect(Renderer.cut_flash(0.0) > 0.99 and is_zero_approx(Renderer.cut_flash(Renderer.FLASH_FRAMES)), "the blanch flashes at impact and fades")
	_expect(is_zero_approx(Renderer.band_reveal(Renderer.BAND_START)) and is_equal_approx(Renderer.band_reveal(Renderer.BAND_END), 1.0), "the ink band sweeps across between its beats")
	_expect(is_zero_approx(Renderer.title_alpha(Renderer.TITLE_START - 0.5)) and Renderer.title_alpha(Renderer.TITLE_SLAM) > 0.99, "the title appears only at its beat")
	_expect(Renderer.title_scale(Renderer.TITLE_START) > 1.5 and Renderer.title_scale(Renderer.TITLE_SLAM - 0.01) < 1.0 and is_equal_approx(Renderer.title_scale(Renderer.TITLE_SETTLE), 1.0), "the title slams down, presses, then settles")
	_expect(Renderer.title_impact(Renderer.TITLE_SLAM) > 0.9 and is_zero_approx(Renderer.title_impact(Renderer.TITLE_SLAM - 2.0)), "the title flash starts on the slam")
	_expect(Renderer.SEAL_STAMP > Renderer.TITLE_SLAM and is_zero_approx(Renderer.seal_alpha(Renderer.SEAL_START - 0.5)) and Renderer.seal_alpha(Renderer.SEAL_STAMP) > 0.99, "the seal is stamped after the title")
	_expect(is_zero_approx(Renderer.fade(Renderer.FRAME_TOTAL)) and is_equal_approx(Renderer.fade(Renderer.FADE_START), 1.0), "everything fades out by FRAME_TOTAL")
	var boss_rect := Rect2(BOSS_POS, BOSS_SIZE)
	var center := boss_rect.get_center() + Vector2(0.0, 25.0)
	var geometry: Dictionary = Renderer.build_geometry(Vector2(392.0, 80.0), Vector2(0.0, -15.0), boss_rect, center, 760.0)
	var pierce: Vector2 = geometry.pierce
	var dir: Vector2 = geometry.dir
	_expect(pierce.x >= boss_rect.position.x and pierce.x <= boss_rect.end.x and is_equal_approx(pierce.y, center.y), "the slash crosses the drawn boss body center")
	_expect(dir.y < 0.0 and atan2(absf(dir.x), -dir.y) >= Renderer.MIN_TILT - 0.001, "a vertical path still reads as a slash (min tilt)")
	var start: Vector2 = geometry.start
	var end: Vector2 = geometry.end
	_expect(start.y > boss_rect.end.y and end.y < boss_rect.position.y, "the stroke spans from in front of the boss to behind it")
	var title_center: Vector2 = geometry.title_center
	_expect(is_equal_approx(title_center.x, 380.0) and title_center.y > start.y, "the name plate sits on the field center below the stroke head")
	var wide: Dictionary = Renderer.build_geometry(Vector2(700.0, 80.0), Vector2(0.0, -15.0), Rect2(640.0, 22.0, 100.0, 40.0), Vector2(690.0, 67.0), 1334.0)
	_expect(is_equal_approx((wide.title_center as Vector2).x, 667.0), "the wide field centers the name plate")
	# 이름판은 전장 폭을 넘지 않는다(긴 번역은 글자가 줄어든다).
	var font: Font = Renderer.InkTextures.peek_brush_font()
	if font == null:
		Renderer.prewarm_textures()
		font = Renderer.InkTextures.peek_brush_font()
	var long_metrics: Array = Renderer.title_metrics(font, "Muerte instantánea", 1.0, 760.0)
	_expect(float(long_metrics[0]) <= 760.0 - Renderer.BAND_FIELD_MARGIN * 2.0 + 0.5, "a long title band stays inside the 760 field (%.1f)" % float(long_metrics[0]))
	var short_metrics: Array = Renderer.title_metrics(font, "즉살", 1.0, 760.0)
	_expect(is_equal_approx(float(short_metrics[0]), Renderer.BAND_MIN_WIDTH), "the Korean title uses the full-weight band")
	var state: Object = InstantKillState.new()
	var data: Dictionary = state._build_trigger_data({"source": Rules.SOURCE_BOSS_PIERCE, "hit_pos": Vector2(392.0, 70.0), "hit_vel": Vector2(2.0, -16.0)}, FakeOwner.new(), false)
	var data_rect: Rect2 = data.boss_rect
	_expect(data_rect.is_equal_approx(boss_rect) and (data.boss_center as Vector2).is_equal_approx(boss_rect.get_center() + Vector2(0.0, 25.0)), "trigger data reads the owner boss hitbox and stage-1 visual center")


# 9) 7개 언어: 이름판 글자만, 무공 이름 없음.
func _verify_localized_texts() -> void:
	_leg_count += 1
	var hangul := RegEx.new()
	hangul.compile("[\\x{AC00}-\\x{D7A3}]")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(language)
		var texts: Dictionary = Renderer.resolve_texts()
		var kill_text := str(texts.get("kill", ""))
		_expect(kill_text != "" and texts.size() == 1, "%s resolves only the title" % language)
		if language == LanguageSettings.LANGUAGE_KOREAN:
			_expect(kill_text == "즉살", "Korean title")
		else:
			_expect(hangul.search(kill_text) == null, "%s title is localized (%s)" % [language, kill_text])
	LanguageSettings.set_test_locale_override("")


# 10) PSO step35 커버리지와 예열 노드.
func _verify_pso_coverage_and_warm_node() -> void:
	_leg_count += 1
	_expect(str(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(CUT_SHADER_PATH, "")) == "battle_pso.step35", "cut shader declares its PSO owner step")
	var dispatch := SourceContractFunctionBody.extract(FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd"), "func _prewarm_draw_step")
	_expect(dispatch.contains("_prewarm_instant_kill_shader_state"), "step dispatch warms the instant kill presentation")
	var warm: Node2D = FxHost.new()
	warm.begin_pso_warm()
	var warm_canvas := Node2D.new()
	root.add_child(warm_canvas)
	warm.attach_to_canvas(warm_canvas, true)
	await process_frame
	await process_frame
	var drawn := 0
	if is_instance_valid(warm):
		var status: Dictionary = warm.get_debug_status()
		drawn = int(status.ink_drawn) + int(status.title_drawn)
	_expect(drawn > 0, "warm node draws the real layers")
	for _frame in FxHost.PSO_WARM_FRAMES + 3:
		await process_frame
	_expect(not is_instance_valid(warm), "warm node retires itself after PSO_WARM_FRAMES")
	warm_canvas.queue_free()
	await process_frame


# 11) 전역 RNG 무소비: 관통 기록·연출 시계·그리기 전체.
func _verify_global_rng_untouched() -> void:
	_leg_count += 1
	seed(424242)
	var expected: Array[int] = [randi(), randi(), randi()]
	seed(424242)
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	_run_processor_until_score(intensity, Vector2(392.0, 100.0), Vector2(0.6, -15.0), 6.0)
	var canvas := FieldCanvas.new()
	root.add_child(canvas)
	var state: Object = InstantKillState.new()
	state.prewarm_runtime_nodes(canvas)
	await process_frame
	state.trigger(_sample_trigger_data())
	for _step in 20:
		state.update(TICK * 2.0, FakeFeedback.new())
		state.sync_fx_host(canvas, {"width": 760.0}, Vector2.ZERO, 1.0)
		await process_frame
	var actual: Array[int] = [randi(), randi(), randi()]
	_expect(actual == expected, "the presentation never advances the global RNG")
	state.clear()
	canvas.queue_free()
	await process_frame


func _vec(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
