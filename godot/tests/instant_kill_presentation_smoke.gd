extends SceneTree

## 즉살 연출 씰 (사용자 2026-10-05 "보스가 공을 바로앞에 두고있을 때 회천비륜으로 공을 맞추거나, 세린의 선풍각으로 공을
## 맞췄을 때 공이 보스 뒤로 넘어가면서 보스가 패배 … '즉살!' 이라는 연출이 뜨게" → "이런 득점이 나올때마다 띄우는걸로").
## 1) 판정 규칙: 보스 코앞에서 보스를 관통하는 길만 후보. 반대 다리: 멀다·옆으로 빗나간다·아래로 간다·이미 보스 뒤다·
##    난쟁이마술 축소로 빗나간다. 공 경로·조작 설정 두 컨텍스트가 같은 보스 사각형을 만든다.
## 2) 공 접촉 기록: 후보 → 다른 접촉(보스 타격) 뒤 버림, 창 지나면 버림, 라운드 리셋에 지움.
## 3) 회천비륜 실제 공 경로(update_and_collide → ball_hit): 코앞이면 후보, 멀면 후보 없음·이전 후보 지움.
## 4) 선풍각 실제 타격(_apply_shadow_step_hit): 공 경로 deps 와 조작 경로(레지스트리 peek) 둘 다 후보, 멀면 없음.
## 5) 득점 초크 포인트(실제 battle_scene_match_event_driver + 실제 ScoreboardState): 플레이어 득점 → 발동·두루마리 대기·징,
##    결승점 → 발동·징 없음. 반대 다리: 보스 득점, 보스가 막은 공, 취소된 득점, 이미 서 있던 득점판. 흐름이 공 기록을
##    지워도(리셋) 흐름 앞에서 잡은 후보로 발동한다(순서 봉인).
## 6) 생산 배선: 효과 갱신 틱(실제 battle_effects_update_controller)이 시계를 돌리고 결정적 셰이크를 민다, 한미량·세린의
##    효과 deps 에만 실린다, 부트 선택 캐릭터 모듈 목록 끝(한미량·세린만), 모듈 카탈로그, 리셋 경계(실제 match_reset_controller)
##    가 지운다, 경기 deps 는 peek 만 한다.
## 7) 호스트 생명주기: 부트 프리웜 → 캔버스 부착 → 필드 효과 그리기(실제 드로어 sync_instant_kill) → 활성·가름·다섯 겹,
##    물리 정지 숨김·재개, 끝에서 내림, 경계 tear_down 회차 차단, 경화수월 반전. 역방향: 프리웜 없으면 그리기는 호스트를
##    만들지 않는다.
## 8) 박자표·기하. 9) 7개 언어 글자·무공 이름. 10) PSO step35·예열 노드. 11) 전역 RNG 무소비.

const Rules := preload("res://scripts/ball/instant_kill_shot_rules.gd")
const BallIntensity := preload("res://scripts/ball/ball_intensity.gd")
const InstantKillState := preload("res://scripts/effects/instant_kill_state.gd")
const Renderer := preload("res://scripts/effects/instant_kill_renderer.gd")
const FxHost := preload("res://scripts/effects/instant_kill_fx_host.gd")
const ShieldKitingState := preload("res://scripts/characters/smasher_shield_kiting_state.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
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
	_verify_shield_kiting_hit_path()
	_verify_shadow_step_hit_path()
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


func _ball_context(ball_pos: Vector2, ball_vel: Vector2 = Vector2(0.0, 9.0)) -> Dictionary:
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
		"hitbox_padding": 5.0,
		"ball_size": BALL_SIZE,
		"ball_pos": ball_pos,
		"ball_vel": ball_vel,
		"selected_character_type": "smasher",
	}


# 1) 판정 규칙.
func _verify_rules() -> void:
	_leg_count += 1
	var rect: Rect2 = Rules.resolve_boss_rect(_ball_context(Vector2.ZERO))
	_expect(rect.is_equal_approx(Rect2(325.0, 17.0, 110.0, 50.0)), "boss rect matches the collision detector (padding 5): %s" % rect)
	var player_config := {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_SIZE.x, "boss_hitbox_height": BOSS_SIZE.y}
	_expect(Rules.resolve_boss_rect(player_config).is_equal_approx(rect), "player control config (width/height keys) resolves the same boss rect")
	_expect(Rules.resolve_boss_rect({}).size == Vector2.ZERO, "no boss position = no rect")
	# 보스 바로 앞(접촉선에서 60px 아래) 위로 = 관통.
	_expect(Rules.is_point_blank_through_boss(Vector2(380.0, 141.0), Vector2(1.0, -14.0), BALL_SIZE, rect), "point-blank upward shot through the boss is a candidate")
	_expect(Rules.is_point_blank_through_boss(Vector2(380.0, 60.0), Vector2(0.0, -12.0), BALL_SIZE, rect), "a ball already overlapping the hitbox still pierces")
	# 반대 다리.
	_expect(not Rules.is_point_blank_through_boss(Vector2(380.0, 81.3 + Rules.FRONT_DEPTH + 40.0), Vector2(0.0, -14.0), BALL_SIZE, rect), "too far below the boss is not point-blank")
	_expect(not Rules.is_point_blank_through_boss(Vector2(380.0, 141.0), Vector2(14.0, -9.0), BALL_SIZE, rect), "an angled path that clears the boss side is not a pierce")
	_expect(not Rules.is_point_blank_through_boss(Vector2(380.0, 141.0), Vector2(0.0, 12.0), BALL_SIZE, rect), "a downward ball is not a pierce")
	_expect(not Rules.is_point_blank_through_boss(Vector2(380.0, -5.0), Vector2(0.0, -12.0), BALL_SIZE, rect), "a ball already behind the boss is not a pierce")
	# 난쟁이마술 축소: 가장자리 길은 원래 보스면 관통, 줄어든 보스면 빗나감.
	var edge_shot := Vector2(445.0, 141.0)
	_expect(Rules.is_point_blank_through_boss(edge_shot, Vector2(0.0, -14.0), BALL_SIZE, rect), "edge path pierces the full-size boss")
	var shrunk_context := _ball_context(Vector2.ZERO)
	shrunk_context["boss_collision_shrink_scale"] = 0.5
	_expect(not Rules.is_point_blank_through_boss(edge_shot, Vector2(0.0, -14.0), BALL_SIZE, Rules.resolve_boss_rect(shrunk_context)), "the same edge path misses the dwarf-shrunk boss")
	_expect(Rules.is_known_source(Rules.SOURCE_SHIELD_KITING) and Rules.is_known_source(Rules.SOURCE_SHADOW_STEP) and not Rules.is_known_source("power_smash"), "only the two skills are known sources")


# 2) 공 접촉 기록.
func _verify_contact_ledger() -> void:
	_leg_count += 1
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	intensity.mark_instant_kill_candidate(Rules.SOURCE_SHADOW_STEP, Vector2(380.0, 141.0), Vector2(0.0, -14.0), 1000)
	var candidate: Dictionary = intensity.peek_instant_kill_candidate(1100)
	_expect(str(candidate.get("source", "")) == Rules.SOURCE_SHADOW_STEP, "a fresh candidate is visible")
	_expect(intensity.peek_instant_kill_candidate(1000 + BallIntensity.INSTANT_KILL_WINDOW_MSEC + 1).is_empty(), "a candidate older than the window is dropped")
	intensity.register_hit("boss")
	_expect(intensity.peek_instant_kill_candidate(1100).is_empty(), "any later contact (the boss blocked it) drops the candidate")
	# 리셋은 접촉 수를 0 으로 되돌린다: 접촉 수가 0 일 때 남긴 후보는 리셋 뒤에도 수가 맞으므로 reset() 이 직접 지워야 한다.
	var fresh: Object = BallIntensity.new()
	fresh.mark_instant_kill_candidate(Rules.SOURCE_SHIELD_KITING, Vector2.ZERO, Vector2.UP, 2000)
	fresh.reset()
	_expect(fresh.peek_instant_kill_candidate(2000).is_empty(), "round reset clears the candidate even when the contact count still matches")


# 3) 회천비륜: 실제 공 경로 update_and_collide → ball_hit 이벤트 → _apply_ball_hit.
func _verify_shield_kiting_hit_path() -> void:
	_leg_count += 1
	var near := _run_shield_hit(Vector2(392.0, 130.0))
	var near_candidate: Dictionary = (near.intensity as Object).peek_instant_kill_candidate()
	_expect(bool(near.hit), "the shield projectile hits the ball through update_and_collide")
	_expect(str(near_candidate.get("source", "")) == Rules.SOURCE_SHIELD_KITING, "point-blank shield hit leaves a shield_kiting candidate")
	_expect(int((near.intensity as Object).get_rally_contact_count()) == 1, "the shield hit registers exactly one player contact before the candidate")
	var far := _run_shield_hit(Vector2(392.0, 520.0), true)
	_expect(bool(far.hit), "the far shield hit also lands")
	_expect((far.intensity as Object).peek_instant_kill_candidate().is_empty(), "a far shield hit leaves no candidate and clears a stale one")


func _run_shield_hit(ball_center: Vector2, seed_stale_candidate: bool = false) -> Dictionary:
	var shield: Object = ShieldKitingState.new()
	var intensity: Object = BallIntensity.new()
	if seed_stale_candidate:
		intensity.mark_instant_kill_candidate(Rules.SOURCE_SHADOW_STEP, Vector2(380.0, 141.0), Vector2.UP)
	var player_size := Vector2(155.0, 50.0)
	# 방패 부착점(패들 x 0.70, y 0.34)이 공 중심에 오게 둬서 감기 끝 첫 틱에 맞힌다.
	var player_pos := ball_center - Vector2(player_size.x * 0.70, player_size.y * 0.34)
	var scene := {"ball_pos": ball_center, "ball_vel": Vector2(0.0, 9.0)}
	var context := _ball_context(ball_center, Vector2(0.0, 9.0))
	context["player_pos"] = player_pos
	context["player_paddle_size"] = player_size
	var now := Time.get_ticks_msec()
	var projectile: Dictionary = shield._build_projectile(ball_center, now - 2000, context)
	projectile["last_update_msec"] = now - 16
	projectile["gold_awarded"] = true
	shield.projectile = projectile
	var result: Dictionary = shield.update_and_collide(1.0, scene, context, {"ball_intensity": intensity})
	return {"hit": result.has("ball_vel") and (result.ball_vel as Vector2).y < 0.0, "intensity": intensity}


# 4) 선풍각: 실제 _apply_shadow_step_hit. 공 경로 deps 와 조작 경로(레지스트리 peek) 둘 다.
func _verify_shadow_step_hit_path() -> void:
	_leg_count += 1
	var ball_center := Vector2(392.0, 128.0)
	var ball_path := BallIntensity.new()
	var runtime: Object = ViperSkillRuntime.new()
	runtime.shadow_step_homing = true
	var scene := {"ball_pos": ball_center, "ball_vel": Vector2(0.0, 9.0), "player_collision_cooldown": 0.0, "ball_impact_boost": 1.0}
	var result: Dictionary = runtime._apply_shadow_step_hit(ball_center + Vector2(-40.0, 20.0), Vector2(160.0, 120.0), 1, "hologram", scene, _ball_context(ball_center), {"ball_intensity": ball_path})
	var velocity: Vector2 = result.get("ball_vel", Vector2.ZERO)
	_expect(velocity.y < 0.0, "the shadow step kick sends the ball toward the boss (%s)" % velocity)
	_expect(str(ball_path.peek_instant_kill_candidate().get("source", "")) == Rules.SOURCE_SHADOW_STEP, "point-blank shadow step (ball path deps) leaves a shadow_step candidate")
	_expect(int(ball_path.get_rally_contact_count()) == 0, "shadow step still registers no ball contact (rally semantics unchanged)")
	# 조작 경로(유도 마무리): deps 에 ball_intensity 가 없고 레지스트리만 있다. 조작 설정은 boss_paddle_width/height 를 싣는다.
	var registry := FakeRegistry.new()
	var control_path := BallIntensity.new()
	registry.instances["ball_intensity"] = control_path
	var control_runtime: Object = ViperSkillRuntime.new()
	control_runtime.shadow_step_homing = true
	var config := {"boss_pos": BOSS_POS, "boss_paddle_width": BOSS_SIZE.x, "boss_hitbox_height": BOSS_SIZE.y, "ball_size": BALL_SIZE, "ball_pos": ball_center, "ball_vel": Vector2(0.0, 9.0), "width": 760.0, "height": 750.0}
	control_runtime._apply_shadow_step_hit(ball_center, Vector2(160.0, 120.0), 1, "hologram", config, config, {"registry": registry})
	_expect(str(control_path.peek_instant_kill_candidate().get("source", "")) == Rules.SOURCE_SHADOW_STEP, "the player-control homing finish reaches the ledger through the registry peek")
	var far_path := BallIntensity.new()
	var far_runtime: Object = ViperSkillRuntime.new()
	far_runtime.shadow_step_homing = true
	var far_ball := Vector2(392.0, 640.0)
	var far_scene := {"ball_pos": far_ball, "ball_vel": Vector2(0.0, 9.0), "player_collision_cooldown": 0.0, "ball_impact_boost": 1.0}
	far_runtime._apply_shadow_step_hit(far_ball, Vector2(160.0, 120.0), 1, "hologram", far_scene, _ball_context(far_ball), {"ball_intensity": far_path})
	_expect(far_path.peek_instant_kill_candidate().is_empty(), "a far shadow step kick is not a candidate")


# 5) 득점 초크 포인트.
func _verify_score_choke_point() -> void:
	_leg_count += 1
	var accepted := _run_score("player", "accept")
	var state: Object = accepted.state
	var scoreboard: Object = accepted.scoreboard
	_expect(bool(state.active) and int(state.get_trigger_count()) == 1, "an accepted point-blank player score triggers 즉살")
	_expect(str(state.source) == Rules.SOURCE_SHADOW_STEP and not bool(state.match_finished), "the trigger carries the skill source")
	_expect(is_equal_approx(float(scoreboard.get_impact_hold_remaining()), InstantKillState.SCOREBOARD_HOLD_SEC), "the scroll waits for the whole presentation (%.3f)" % float(scoreboard.get_impact_hold_remaining()))
	_expect(int((accepted.audio as FakeAudio).gong_count) == 1, "a non-final 즉살 rings the decisive gong once")
	_expect((accepted.intensity as Object).peek_instant_kill_candidate().is_empty(), "the score consumes the candidate")
	# 두루마리는 연출 동안 서 있다가 그 뒤에 흐른다.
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
	# 반대 다리.
	_expect(not bool((_run_score("boss", "accept").state as Object).active), "a boss score never triggers 즉살")
	_expect(not bool((_run_score("player", "cancel").state as Object).active), "a cancelled score (no scoreboard) never triggers 즉살")
	_expect(not bool((_run_score("player", "accept", true).state as Object).active), "a ball the boss touched after the hit never triggers 즉살")
	_expect(not bool((_run_score("player", "accept", false, true).state as Object).active), "a score while the scoreboard was already up never triggers 즉살")
	var boss_side := _run_score("boss", "accept")
	_expect((boss_side.intensity as Object).peek_instant_kill_candidate().is_empty(), "a boss score also consumes the stale candidate")


func _run_score(scoring_side: String, mode: String, boss_touched: bool = false, scoreboard_already_up: bool = false) -> Dictionary:
	var intensity: Object = BallIntensity.new()
	intensity.register_hit("boss")
	intensity.mark_instant_kill_candidate(Rules.SOURCE_SHADOW_STEP, Vector2(392.0, 128.0), Vector2(2.0, -16.0))
	if boss_touched:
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
	# 효과 갱신 틱: 실제 컨트롤러의 갱신 자리.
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
	var update_source := FileAccess.get_file_as_string("res://scripts/effects/battle_effects_update_controller.gd")
	var update_body := SourceContractFunctionBody.extract(update_source, "func update(")
	_expect(update_body.contains("_update_instant_kill(delta, feedback, deps)"), "the production effects update calls the tick")
	# 효과 deps: 한미량·세린만 싣는다.
	var registry := FakeRegistry.new()
	registry.instances["instant_kill_state"] = state
	var builder: Object = CharacterDepsBuilder.new()
	_expect(builder.build_deps(registry, "smasher").get("instant_kill_state", null) == state, "smasher effects deps carry the presentation")
	_expect(builder.build_deps(registry, "viper").get("instant_kill_state", null) == state, "viper effects deps carry the presentation")
	_expect(not builder.build_deps(registry, "soldier").has("instant_kill_state"), "commando effects deps do not")
	_expect(not builder.build_deps(registry, "blacksmith").has("instant_kill_state"), "blacksmith effects deps do not")
	# 효과 deps 의 소비자 의존은 효과 프리웜 계획에도 정확히 한 번 있다(첫 프레임 콜드 생성 금지, GRT-003).
	var planner: Object = PrewarmPlan.new()
	for character in ["smasher", "viper", "soldier", "blacksmith"]:
		var plan_owner := PlanOwner.new()
		plan_owner.selected_character_type = character
		var plan_keys: Array = planner.get_effects_context_keys(plan_owner)
		var expected := 1 if character == "smasher" or character == "viper" else 0
		_expect(plan_keys.count("instant_kill_state") == expected, "%s effects prewarm plan carries instant_kill_state %d time(s)" % [character, expected])
	# 부트 선택 캐릭터 모듈: 한미량·세린만, 활주구슬 경고 바로 뒤(형제 씰의 모듈 번호 불변, GRT-035; 득점의 손맛 실험이 맨 끝).
	for character in ["smasher", "viper"]:
		var keys: Array[String] = BootWarmupPlan.get_selected_character_runtime_module_keys(character)
		var kill_index := keys.find("instant_kill_state")
		_expect(kill_index > 0 and kill_index == keys.find("hud_dash_pocket_alert_presentation") + 1, "%s boot modules carry instant_kill_state right after the shared tail" % character)
	for character in ["soldier", "blacksmith"]:
		_expect(not BootWarmupPlan.get_selected_character_runtime_module_keys(character).has("instant_kill_state"), "%s boot modules skip instant_kill_state" % character)
	_expect(str(Dictionary(ModuleCatalog.MODULES.get("instant_kill_state", {})).get("path", "")) == "res://scripts/effects/instant_kill_state.gd", "module catalog registers the presentation")
	# 경기 deps 는 peek 만 하고, 리셋 경계가 지운다.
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


func _sample_trigger_data(finished: bool = false) -> Dictionary:
	var boss_rect := Rect2(BOSS_POS, BOSS_SIZE)
	return {
		"source": Rules.SOURCE_SHIELD_KITING,
		"hit_pos": Vector2(392.0, 130.0),
		"hit_vel": Vector2(1.5, -15.0),
		"boss_rect": boss_rect,
		"boss_center": boss_rect.get_center() + Vector2(0.0, 25.0),
		"field_width": 760.0,
		"match_finished": finished,
		"caption": "회천비륜",
	}


# 7) 호스트 생명주기(부트 프리웜 → 부착 → 실제 드로어 동기화).
func _verify_host_lifecycle() -> void:
	_leg_count += 1
	var canvas := FieldCanvas.new()
	root.add_child(canvas)
	# 역방향: 프리웜 없으면 그리기 경로는 호스트를 만들지 않는다(GRT-063).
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
	_expect(str(Dictionary(status.texts).get("caption", "")) == "회천비륜", "caption resolved on activation")
	state.frame = 2.0
	state.last_update_msec = Time.get_ticks_msec()
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.cut_visible) and float(status.cut_shift_px) > 0.0 and float(status.cut_flash) > 0.0, "the boss picture itself is cut and blanched at the slash beat")
	_expect(int(status.ink_drawn) >= 2 and int(status.glow_drawn) > 0 and int(status.spark_drawn) > 0, "three playfield layers draw (%s/%s/%s)" % [status.glow_drawn, status.ink_drawn, status.spark_drawn])
	var stroke_start: Vector2 = status.stroke_start
	var stroke_end: Vector2 = status.stroke_end
	_expect(stroke_end.y < BOSS_POS.y and stroke_start.y > BOSS_POS.y + BOSS_SIZE.y, "the stroke runs from in front of the boss through and past it")
	# 물리 정지 → 숨김 → 재개.
	state.last_update_msec = Time.get_ticks_msec() - 1000
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.stalled) and not bool(status.visible), "a stalled physics clock hides the presentation")
	state.frame = Renderer.STAMP_LAND + 4.0
	state.last_update_msec = Time.get_ticks_msec()
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.stalled) and bool(status.visible), "the presentation resumes with the physics clock")
	_expect(int(status.seal_drawn) > 0, "the seal draws once stamped")
	var stamp: Vector2 = status.stamp_screen
	# 경화수월 반전: 게임 좌표 점만 뒤집힌다.
	var mirrored_layout := {"width": 760.0, "render_scale": 1.0, "game_offset": Vector2.ZERO, "mirrored": true}
	state.sync_fx_host(canvas, mirrored_layout, Vector2.ZERO, 1.0)
	await process_frame
	var mirrored_stamp: Vector2 = host.get_debug_status().stamp_screen
	_expect(is_equal_approx(mirrored_stamp.x, 760.0 - stamp.x) and is_equal_approx(mirrored_stamp.y, stamp.y), "the mirrored playfield flips the stamp position only in x")
	# 끝 → 내림.
	state.frame = Renderer.FRAME_TOTAL - 0.5
	state.update(TICK, null)
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.active) and not bool(status.visible), "host retires when the presentation ends")
	# 경계 tear_down: 그 회차는 되살아나지 않고, 새 회차는 붙는다.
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
	_expect(is_zero_approx(Renderer.seal_alpha(Renderer.STAMP_START - 0.5)) and Renderer.seal_alpha(Renderer.STAMP_LAND) > 0.99, "the seal appears only at its beat")
	_expect(Renderer.seal_scale(Renderer.STAMP_START) > 1.5 and Renderer.seal_scale(Renderer.STAMP_LAND - 0.01) < 1.0 and is_equal_approx(Renderer.seal_scale(Renderer.STAMP_SETTLE), 1.0), "the seal drops from large, presses, then settles")
	_expect(Renderer.stamp_impact(Renderer.STAMP_LAND) > 0.9 and is_zero_approx(Renderer.stamp_impact(Renderer.STAMP_LAND - 2.0)), "the stamp impact glow starts on landing")
	_expect(is_zero_approx(Renderer.fade(Renderer.FRAME_TOTAL)) and is_equal_approx(Renderer.fade(Renderer.FADE_START), 1.0), "everything fades out by FRAME_TOTAL")
	var boss_rect := Rect2(BOSS_POS, BOSS_SIZE)
	var center := boss_rect.get_center() + Vector2(0.0, 25.0)
	var geometry: Dictionary = Renderer.build_geometry(Vector2(392.0, 130.0), Vector2(0.0, -15.0), boss_rect, center, 760.0)
	var pierce: Vector2 = geometry.pierce
	var dir: Vector2 = geometry.dir
	_expect(pierce.x >= boss_rect.position.x and pierce.x <= boss_rect.end.x and is_equal_approx(pierce.y, center.y), "the slash crosses the drawn boss body center")
	var side_geometry: Dictionary = Renderer.build_geometry(Vector2(boss_rect.end.x + 6.0, 130.0), Vector2(0.0, -15.0), boss_rect, center, 760.0)
	var side_pierce: Vector2 = side_geometry.pierce
	_expect(side_pierce.x > center.x and side_pierce.x < center.x + boss_rect.size.x * 0.25, "an edge hit leans the slash only slightly toward the ball side")
	_expect(dir.y < 0.0 and atan2(absf(dir.x), -dir.y) >= Renderer.MIN_TILT - 0.001, "a vertical path still reads as a slash (min tilt)")
	var start: Vector2 = geometry.start
	var end: Vector2 = geometry.end
	_expect(start.y > boss_rect.end.y and end.y < boss_rect.position.y, "the stroke spans from in front of the boss to behind it")
	var edge: Dictionary = Renderer.build_geometry(Vector2(20.0, 130.0), Vector2(-1.0, -15.0), Rect2(0.0, 22.0, 100.0, 40.0), Vector2(50.0, 67.0), 760.0)
	var edge_stamp: Vector2 = edge.stamp_center
	_expect(edge_stamp.x >= Renderer.STAMP_MARGIN_X - 0.001, "the stamp stays inside the field next to a wall")
	# 득점 때 기하는 owner 의 보스 히트박스·시각 중심에서 온다.
	var state: Object = InstantKillState.new()
	var data: Dictionary = state._build_trigger_data({"source": Rules.SOURCE_SHADOW_STEP, "hit_pos": Vector2(392.0, 128.0), "hit_vel": Vector2(2.0, -16.0)}, FakeOwner.new(), false)
	var data_rect: Rect2 = data.boss_rect
	_expect(data_rect.is_equal_approx(boss_rect) and (data.boss_center as Vector2).is_equal_approx(boss_rect.get_center() + Vector2(0.0, 25.0)), "trigger data reads the owner boss hitbox and stage-1 visual center")


# 9) 7개 언어.
func _verify_localized_texts() -> void:
	_leg_count += 1
	var hangul := RegEx.new()
	hangul.compile("[\\x{AC00}-\\x{D7A3}]")
	var state: Object = InstantKillState.new()
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(language)
		var texts: Dictionary = Renderer.resolve_texts("")
		var kill_text := str(texts.get("kill", ""))
		var shield_name: String = state.resolve_skill_caption(Rules.SOURCE_SHIELD_KITING)
		var kick_name: String = state.resolve_skill_caption(Rules.SOURCE_SHADOW_STEP)
		_expect(kill_text != "" and shield_name != "" and kick_name != "", "%s texts resolve" % language)
		if language == LanguageSettings.LANGUAGE_KOREAN:
			_expect(kill_text == "즉살!" and shield_name == "회천비륜" and kick_name == "선풍각", "Korean texts")
		else:
			for text in [kill_text, shield_name, kick_name]:
				_expect(hangul.search(str(text)) == null, "%s text is localized (%s)" % [language, text])
	LanguageSettings.set_test_locale_override("")


# 10) PSO step35 커버리지와 예열 노드.
func _verify_pso_coverage_and_warm_node() -> void:
	_leg_count += 1
	_expect(str(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(CUT_SHADER_PATH, "")) == "battle_pso.step35", "cut shader declares its PSO owner step")
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	var dispatch := SourceContractFunctionBody.extract(source, "func _prewarm_draw_step")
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
		drawn = int(status.ink_drawn) + int(status.seal_drawn)
	_expect(drawn > 0, "warm node draws the real layers")
	for _frame in FxHost.PSO_WARM_FRAMES + 3:
		await process_frame
	_expect(not is_instance_valid(warm), "warm node retires itself after PSO_WARM_FRAMES")
	warm_canvas.queue_free()
	await process_frame


# 11) 전역 RNG 무소비: 후보·득점·연출 시계·그리기 전체.
func _verify_global_rng_untouched() -> void:
	_leg_count += 1
	seed(424242)
	var expected: Array[int] = [randi(), randi(), randi()]
	seed(424242)
	var intensity: Object = BallIntensity.new()
	Rules.record_skill_hit({"ball_intensity": intensity}, Rules.SOURCE_SHIELD_KITING, Vector2(392.0, 130.0), Vector2(1.0, -15.0), _ball_context(Vector2(392.0, 130.0)))
	var canvas := FieldCanvas.new()
	root.add_child(canvas)
	var state: Object = InstantKillState.new()
	state.prewarm_runtime_nodes(canvas)
	await process_frame
	state.trigger(_sample_trigger_data())
	for step in 20:
		state.update(TICK * 2.0, FakeFeedback.new())
		state.sync_fx_host(canvas, {"width": 760.0}, Vector2.ZERO, 1.0)
		await process_frame
	var actual: Array[int] = [randi(), randi(), randi()]
	_expect(actual == expected, "the presentation never advances the global RNG")
	state.clear()
	canvas.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
