extends SceneTree

# 건곤환문 포탈 흡입·반대편 상단 배출(WG-S1, 2026-09-16) 계약 봉인.
#
# ⚠️계약 1~6 은 상태 모듈 메서드를 직접 부르지 않고 **실제 공 경로**(BallUpdateController →
# BallFrameMotionController → BallMotionEventProcessor → 실제 BallMotionStepper/CollisionDetector)와
# 실제 deps 빌더(BallDependencyContext / effects·player_control·match_player_skill 빌더)를 태워 판정한다.
# 실점 게이트가 살아 있음(포탈 밖 공은 boss_scored)을 같은 하네스에서 먼저 증명해 공허 GREEN 을 막는다.

const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const BallDependencyContext := preload("res://scripts/ball/ball_dependency_context.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const BallIntensity := preload("res://scripts/ball/ball_intensity.gd")
const BallUpdateStaticConfig := preload("res://scripts/ball/ball_update_static_config.gd")
const BallRoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
const BattleDrawBallContext := preload("res://scripts/core/battle_draw_ball_context.gd")
const BattleDrawPlayfieldSceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const EffectsCharacterDepsBuilder := preload("res://scripts/core/battle_update_effects_character_deps_builder.gd")
const PlayerControlDepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const MatchPlayerSkillDepsBuilder := preload("res://scripts/core/battle_update_match_player_skill_deps_builder.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const SmasherWarpGateState := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const SuctionState := preload("res://scripts/characters/smasher_warp_gate_portal_suction_state.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const FIELD_WIDTH := 760.0
const WIDE_WIDTH := 1334.0
const DELTA := 1.0 / 60.0
const CONTROL_ROW_TEXT := "문으로 빨려 들어 반대편 위로 나옴"

var _failed := false


class FakeRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


class FakeAudio:
	extends RefCounted
	var exit_calls := 0
	var loop_calls := 0

	func play_warp_gate_portal_exit() -> void:
		exit_calls += 1

	func play_warp_gate_loop() -> void:
		loop_calls += 1

	func stop_warp_gate_loop() -> void:
		pass

	func sync_warp_gate_loop(_active: bool) -> void:
		pass


class FakeFeedback:
	extends RefCounted
	var shake_calls := 0

	func set_screen_shake(_duration: float, _strength: float) -> void:
		shake_calls += 1


class FakeRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return false


# 패들 반사 최소 구현: 실제 스테퍼가 player_paddle 이벤트를 내면 공을 위로 되돌리고 플레이어 타구로 기록한다.
class FakePaddleBounceController:
	extends RefCounted
	var bounce_count := 0

	func bounce(_paddle_x: float, _paddle_w: float, is_player: bool, context: Dictionary, deps: Dictionary, _callbacks: Dictionary) -> Dictionary:
		bounce_count += 1
		var vel: Vector2 = context.get("ball_vel", Vector2(0.0, 10.0))
		var ball_intensity: Object = deps.get("ball_intensity", null)
		if ball_intensity != null:
			ball_intensity.register_hit("player" if is_player else "boss")
		return {
			"ball_vel": Vector2(vel.x, -absf(vel.y)) if is_player else Vector2(vel.x, absf(vel.y)),
			"player_collision_cooldown": 6.0,
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_registration_through_real_deps_builders()
	_test_scoring_gate_is_live_without_portal_band()
	_test_contract1_suction_only_for_descending_boss_ball()
	_test_contract2a_capture_radius_hides_ball_and_blocks_score()
	_test_contract2b_floor_band_capture_precedes_boss_score()
	_test_contract2b_paddle_under_ball_keeps_paddle_priority()
	_test_review_unblockable_paddle_and_diagonal_landing()
	_test_contract3_exit_opposite_top_after_one_second()
	_test_contract3_random_exit_direction()
	_test_contract3_reverse_leg_right_capture_exits_left_top()
	_test_contract3_fps_scale_correction()
	_test_contract4_exit_portal_life_and_audio_once()
	_test_contract5_recapture_lock()
	_test_contract6_round_cleanup_cancels_pending_exit()
	_test_contract6_gate_expiry_cancels_and_restores_ball()
	_test_contract6_match_reset_cancels()
	_test_contract7_tooltip_copy()
	_test_contract8_effects_lifecycle()
	if _failed:
		quit(1)
		return
	print("smasher_warp_gate_portal_suction_smoke: ok")
	quit(0)


# ---------------------------------------------------------------------------
# 하네스
# ---------------------------------------------------------------------------

func _make_harness(width: float = FIELD_WIDTH, player_x: float = 300.0) -> Dictionary:
	var registry := FakeRegistry.new()
	var warp_gate: Object = SmasherWarpGateState.new()
	var ball_intensity: Object = BallIntensity.new()
	var ball_physics: Object = BallPhysics.new()
	ball_physics.configure_context(1, "champion", false, "")
	var audio := FakeAudio.new()
	var feedback := FakeFeedback.new()
	var paddle_bounce := FakePaddleBounceController.new()
	registry.instances = {
		"smasher_warp_gate_state": warp_gate,
		"ball_intensity": ball_intensity,
		"ball_physics": ball_physics,
		"ball_motion_stepper": BallMotionStepper.new(),
		"paddle_bounce_controller": paddle_bounce,
		"game_audio": audio,
		"battle_feedback_state": feedback,
		"round_flow_state": FakeRoundState.new(),
	}
	var deps: Dictionary = BallDependencyContext.new().build_update_deps(registry, {
		"selected_character_type": "smasher",
		"current_stage": 3,
		"stage1_boss_variant": "dalji",
	})
	var paddle_size := Vector2(155.0, 50.0)
	var player_y: float = 700.0 if width <= FIELD_WIDTH else 688.0
	var player_pos := Vector2(player_x, player_y)
	var gate_left: float = 0.0 if width <= FIELD_WIDTH else 150.0
	var gate_right: float = width if width <= FIELD_WIDTH else width - 150.0
	var movement_config := {
		"width": width,
		"play_right": width,
		"player_rope_left": gate_left,
		"player_rope_right": gate_right,
		"paddle_width": paddle_size.x,
		"paddle_height": paddle_size.y,
	}
	# 위치/치수 동기화는 실제 입력 경로(update_input)로. 발동 자체는 홀드 0.5초라 여기선 활성 플래그를 직접 켠다.
	warp_gate.update_input({}, 1000, 100.0, player_pos, movement_config, {})
	warp_gate.active = true
	warp_gate.start_msec = 1000
	warp_gate.end_msec = 1000 + warp_gate.BASE_DURATION_MSEC
	warp_gate.total_duration_msec = warp_gate.BASE_DURATION_MSEC
	var context: Dictionary = BallUpdateStaticConfig.new().build_update_config(width)
	context.merge({
		"ball_active": true,
		"ball_pos": Vector2(width * 0.5, 300.0),
		"ball_pos_prev": Vector2(width * 0.5, 300.0),
		"ball_vel": Vector2(0.0, 14.0),
		"skip_ball_motion_step": false,
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
		"ball_serve_origin": "boss",
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
		"vertical_bounce_count": 0,
		"special_gauge": 0.0,
		"selected_character_type": "smasher",
		"current_stage": 3,
		"player_pos": player_pos,
		"player_paddle_size": paddle_size,
		"paddle_width": paddle_size.x,
		"player_y": player_y,
		"boss_pos": Vector2(width * 0.5 - 50.0, float(context.get("boss_y", 25.0))),
		"ai_mode": "champion",
	}, true)
	return {
		"registry": registry,
		"warp_gate": warp_gate,
		"suction": warp_gate.get_portal_suction_state_for_tests(),
		"ball_intensity": ball_intensity,
		"ball_physics": ball_physics,
		"audio": audio,
		"feedback": feedback,
		"paddle_bounce": paddle_bounce,
		"deps": deps,
		"context": context,
		"controller": BallUpdateController.new(),
		"gate_lines": Vector2(gate_left, gate_right),
		"portal_y": warp_gate.get_portal_suction_center(-1).y,
		"boss_y": float(context.get("boss_y", 25.0)),
		"width": width,
	}


func _place_ball(harness: Dictionary, pos: Vector2, vel: Vector2, hit_by: String) -> void:
	var context: Dictionary = harness["context"]
	context["ball_pos"] = pos
	context["ball_pos_prev"] = pos
	context["ball_vel"] = vel
	context["ball_active"] = true
	context["skip_ball_motion_step"] = false
	context["ball_impact_boost"] = 1.0
	var ball_intensity: Object = harness["ball_intensity"]
	ball_intensity.reset()
	if hit_by != "":
		ball_intensity.register_hit(hit_by)


# 실제 공 경로 1틱. 결과 스냅샷을 컨텍스트에 되돌려 다음 틱이 이어진다(프로덕션 드라이버와 같은 순환).
func _step(harness: Dictionary, delta: float = DELTA) -> String:
	var controller: Object = harness["controller"]
	var result: Dictionary = controller.update(delta, harness["context"], harness["deps"])
	var snapshot: Variant = result.get("snapshot", {})
	if snapshot is Dictionary:
		(harness["context"] as Dictionary).merge(snapshot, true)
	return str(result.get("score_event", ""))


func _run_until(harness: Dictionary, max_frames: int, predicate: Callable) -> Dictionary:
	for frame in range(max_frames):
		var event: String = _step(harness)
		if event != "":
			return {"score_event": event, "frames": frame + 1}
		if predicate.call(harness):
			return {"score_event": "", "frames": frame + 1}
	return {"score_event": "", "frames": max_frames, "timeout": true}


func _vec(harness: Dictionary, key: String) -> Vector2:
	var value: Variant = (harness["context"] as Dictionary).get(key, Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


func _capture_left(harness: Dictionary) -> Dictionary:
	var center: Vector2 = harness["warp_gate"].get_portal_suction_center(-1)
	_place_ball(harness, center + Vector2(20.0, -20.0), Vector2(0.0, 14.0), "boss")
	return _run_until(harness, 4, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))


# ---------------------------------------------------------------------------
# 레그
# ---------------------------------------------------------------------------

func _test_registration_through_real_deps_builders() -> void:
	var harness: Dictionary = _make_harness()
	var registry: Object = harness["registry"]
	var warp_gate: Object = harness["warp_gate"]
	var ball_deps: Dictionary = harness["deps"]
	_expect(ball_deps.get("smasher_warp_gate_state", null) == warp_gate, "실제 BallDependencyContext 공 경로 deps 가 건곤환문 상태를 실어야 한다")
	_expect(ball_deps.get("ball_intensity", null) == harness["ball_intensity"], "공 경로 deps 가 ball_intensity(보스 타구 판정 근거)를 실어야 한다")
	_expect(ball_deps.get("motion_stepper", null) != null, "공 경로 deps 가 실제 모션 스테퍼를 실어야 한다(실점 게이트 살아 있음)")
	var effects_deps: Dictionary = EffectsCharacterDepsBuilder.new().build_deps(registry, "smasher")
	_expect(effects_deps.get("smasher_warp_gate_state", null) == warp_gate, "이펙트 캐릭터 deps 빌더가 건곤환문 상태를 실어야 한다(흡인 궤적·섬광 갱신 경로)")
	var control_deps: Dictionary = PlayerControlDepsBuilder.new().build_deps(registry, "smasher")
	_expect(control_deps.get("smasher_warp_gate_state", null) == warp_gate, "플레이어 조작 deps 빌더가 건곤환문 상태를 실어야 한다")
	var skill_deps: Dictionary = MatchPlayerSkillDepsBuilder.new().build_deps(registry, "smasher")
	_expect(skill_deps.get("smasher_warp_gate_state", null) == warp_gate, "매치 플레이어 스킬 deps 빌더가 건곤환문 상태를 실어야 한다")
	# 하위 상태는 소유자 리셋 계약을 상속한다.
	var suction: Object = harness["suction"]
	_expect(suction != null and suction.has_method("apply_ball_motion"), "건곤환문 상태가 포탈 흡입 하위 상태를 소유해야 한다")
	# 실 GameAudio 파사드(새 WAV 없음).
	var audio_source: String = FileAccess.get_file_as_string("res://scripts/audio/game_audio.gd")
	_expect(audio_source.find("func play_warp_gate_portal_exit(") >= 0, "GameAudio 가 포탈 배출 큐 파사드를 가져야 한다")
	_expect(audio_source.find("void_phantom_launch_sfx, 1.15") >= 0, "배출 큐는 기존 스매셔 발사 큐를 피치 재사용해야 한다(새 WAV 금지, 예산 불변)")
	var manifest_source: String = FileAccess.get_file_as_string("res://scripts/audio/smasher_skill_audio.gd")
	_expect(manifest_source.find("warp_gate_portal") < 0, "포탈 배출은 새 오디오 플레이어를 등록하지 않아야 한다(예산 227 불변)")


# 공허 GREEN 방어: 같은 하네스에서 포탈 띠 밖으로 떨어지는 보스 타구는 실제 스테퍼가 boss_scored 를 낸다.
func _test_scoring_gate_is_live_without_portal_band() -> void:
	# 패들(x 550~705)은 공(x 380) 아래에 없다 — 순수 실점 경로.
	var harness: Dictionary = _make_harness(FIELD_WIDTH, 550.0)
	_place_ball(harness, Vector2(FIELD_WIDTH * 0.5, 690.0), Vector2(0.0, 14.0), "boss")
	var outcome: Dictionary = _run_until(harness, 30, func(_h: Dictionary) -> bool: return false)
	_expect(str(outcome.get("score_event", "")) == "boss", "포탈 띠 밖(필드 중앙)으로 떨어진 보스 타구는 실제 경로에서 boss 실점이어야 한다(실점 게이트 생존 증명)")
	_expect(not bool(harness["warp_gate"].is_ball_captured()), "포탈 띠 밖 공은 포획되지 않아야 한다")


func _test_contract1_suction_only_for_descending_boss_ball() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var center: Vector2 = warp_gate.get_portal_suction_center(-1)
	_expect(is_equal_approx(center.x, 0.0), "760 필드의 왼쪽 포탈 중심 x 는 게이트 선(0)이어야 한다")
	# 반경 안(≈190) · 내려오는 보스 타구 → 포탈 중심 쪽으로 당긴다(속력 보존).
	var start := center + Vector2(150.0, -118.0)
	_place_ball(harness, start, Vector2(0.0, 14.0), "boss")
	_step(harness)
	var pulled_vel: Vector2 = _vec(harness, "ball_vel")
	_expect(pulled_vel.x < -0.05, "흡입 범위 안의 내려오는 보스 타구는 포탈 중심(왼쪽)으로 x 속도가 생겨야 한다: %s" % pulled_vel)
	_expect(absf(pulled_vel.length() - 14.0) < 0.05, "흡인진과 같은 방식으로 속력은 보존돼야 한다: %.3f" % pulled_vel.length())
	_expect(bool(harness["suction"].is_pulling()), "흡입 프레임은 흡인 시각 정보를 켜야 한다(이펙트 경로 소비)")
	_expect(bool(warp_gate.has_visible_effects()), "흡입 중에는 건곤환문 가시 이펙트가 있어야 한다")

	# 반증 레그: 플레이어 타구는 당기지 않는다.
	_place_ball(harness, start, Vector2(0.0, 14.0), "player")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "플레이어 타구는 같은 위치에서도 당기지 않아야 한다")
	# 서브 직후 공(last_hit_by 빈 문자열)도 당기지 않는다.
	_place_ball(harness, start, Vector2(0.0, 14.0), "")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "서브 직후 공은 당기지 않아야 한다")
	# 올라가는 보스 타구도 당기지 않는다.
	_place_ball(harness, start, Vector2(0.0, -14.0), "boss")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "올라가는 공은 당기지 않아야 한다")
	# 반경 밖(≈300)은 당기지 않는다.
	_place_ball(harness, center + Vector2(260.0, -150.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "흡입 반경 밖의 보스 타구는 당기지 않아야 한다")
	# 건곤환문 비활성이면 당기지 않는다.
	warp_gate.active = false
	_place_ball(harness, start, Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "건곤환문이 꺼져 있으면 포탈 흡입도 없어야 한다")
	_expect(SuctionState.WG_SUCTION_RADIUS < 400.0, "포탈 흡입 반경은 흡인진(400)보다 작아야 한다")


func _test_contract2a_capture_radius_hides_ball_and_blocks_score() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var center: Vector2 = warp_gate.get_portal_suction_center(-1)
	var outcome: Dictionary = _capture_left(harness)
	_expect(str(outcome.get("score_event", "")) == "", "포획 프레임에 실점 판정이 나면 안 된다")
	_expect(bool(warp_gate.is_ball_captured()), "포탈 중심 반경 안의 당겨진 보스 타구는 포획돼야 한다")
	_expect(bool((harness["context"] as Dictionary).get("skip_ball_motion_step", false)), "포획 중 공 경로는 skip_ball_motion_step 으로 소유돼야 한다")
	_expect(_vec(harness, "ball_pos").is_equal_approx(center), "포획된 공은 포탈 중심에 머물러야 한다")
	_expect(_vec(harness, "ball_vel") == Vector2.ZERO, "포획된 공의 속도는 0 이어야 한다")
	_expect(int(harness["feedback"].shake_calls) >= 1, "포획 순간 짧은 화면 흔들림 피드백이 나가야 한다")
	# 화면에서 사라짐: 실제 드로우 컨텍스트 경로.
	var scene_context: Object = BattleDrawPlayfieldSceneContext.new()
	_expect(bool(scene_context.call("_is_warp_gate_ball_captured", harness["registry"], "smasher")), "플레이필드 드로우 컨텍스트가 포획 상태를 질의해야 한다")
	_expect(not bool(scene_context.call("_is_warp_gate_ball_captured", harness["registry"], "viper")), "다른 캐릭터 컨텍스트에서는 포획 질의가 꺼져야 한다")
	var scene_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_draw_playfield_scene_context.gd")
	_expect(scene_source.find("\"warp_gate_ball_captured\": _is_warp_gate_ball_captured(registry, selected_character_type)") >= 0, "드로우 씬 컨텍스트가 warp_gate_ball_captured 키를 발행해야 한다")
	var ball_draw: Dictionary = BattleDrawBallContext.new().build_draw(
		{"ball_active": true, "ball_pos": center, "warp_gate_ball_captured": true, "ball_size": 28.6},
		{"round_state": FakeRoundState.new()}
	)
	_expect(not bool(ball_draw.get("should_draw", true)), "포획 중 공 드로우는 숨겨져야 한다")
	var ball_draw_visible: Dictionary = BattleDrawBallContext.new().build_draw(
		{"ball_active": true, "ball_pos": center, "warp_gate_ball_captured": false, "ball_size": 28.6},
		{"round_state": FakeRoundState.new()}
	)
	_expect(bool(ball_draw_visible.get("should_draw", false)), "포획이 아니면 공 드로우는 그대로 보여야 한다")
	# 포획 중 여러 프레임 동안도 실점이 없다.
	for _frame in range(20):
		_expect(_step(harness) == "", "포획 중에는 실점 판정이 나면 안 된다")
	_expect(bool(warp_gate.is_ball_captured()), "20프레임 뒤에도 포획이 유지돼야 한다")


func _test_contract2b_floor_band_capture_precedes_boss_score() -> void:
	var harness: Dictionary = _make_harness(FIELD_WIDTH, 500.0)
	var warp_gate: Object = harness["warp_gate"]
	# 포탈 x 띠(게이트 선 ± 60) 안에서 바닥까지 내려오는 보스 타구. 플레이어 패들은 x=500 으로 멀리.
	_place_ball(harness, Vector2(44.0, 690.0), Vector2(0.0, 22.0), "boss")
	var outcome: Dictionary = _run_until(harness, 8, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(str(outcome.get("score_event", "")) == "", "포탈 띠 안에서 바닥에 닿은 보스 타구는 실점이 아니라 포획이어야 한다")
	_expect(bool(warp_gate.is_ball_captured()), "포탈 띠 안 바닥 도달은 포획이어야 한다")
	_expect(int(warp_gate.get_portal_suction_state_for_tests().get_capture_side()) == -1, "왼쪽 띠에서의 포획은 왼쪽 포탈이어야 한다")
	# 오른쪽 띠 역방향.
	var right_harness: Dictionary = _make_harness(FIELD_WIDTH, 300.0)
	_place_ball(right_harness, Vector2(FIELD_WIDTH - 44.0, 690.0), Vector2(0.0, 22.0), "boss")
	var right_outcome: Dictionary = _run_until(right_harness, 8, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(str(right_outcome.get("score_event", "")) == "" and bool(right_harness["warp_gate"].is_ball_captured()), "오른쪽 포탈 띠 바닥 도달도 포획이어야 한다")
	_expect(int(right_harness["suction"].get_capture_side()) == 1, "오른쪽 띠에서의 포획은 오른쪽 포탈이어야 한다")
	# 플레이어 타구는 같은 띠에서 바닥에 닿아도 포획되지 않고 정상 실점 경로다.
	var player_harness: Dictionary = _make_harness(FIELD_WIDTH, 500.0)
	_place_ball(player_harness, Vector2(44.0, 690.0), Vector2(0.0, 22.0), "player")
	var player_outcome: Dictionary = _run_until(player_harness, 8, func(_h: Dictionary) -> bool: return false)
	_expect(str(player_outcome.get("score_event", "")) == "boss", "플레이어 타구는 포탈 띠 바닥에서도 포획되지 않고 boss 실점이어야 한다")


# 코덱스 리뷰 f484cc5cb P2: 받아칠 수 없는 패들(쿨다운 중·공보다 위에 떠 있음)은 포획을 막지 않고,
# 대각선으로 띠에 착지하는 공은 바닥을 지나는 시점의 x 로 판정한다.
func _test_review_unblockable_paddle_and_diagonal_landing() -> void:
	# (1) 패들이 띠 아래에 있지만 충돌 쿨다운 중 → 반사 0, 포획 1, 실점 0.
	var cooldown_harness: Dictionary = _make_harness(FIELD_WIDTH, 0.0)
	_place_ball(cooldown_harness, Vector2(44.0, 690.0), Vector2(0.0, 22.0), "boss")
	(cooldown_harness["context"] as Dictionary)["player_collision_cooldown"] = 30.0
	var cooldown_outcome: Dictionary = _run_until(cooldown_harness, 8, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(str(cooldown_outcome.get("score_event", "")) == "" and bool(cooldown_harness["warp_gate"].is_ball_captured()), "쿨다운 중인 패들은 포획을 막지 않는다 (event=%s)" % str(cooldown_outcome.get("score_event", "")))
	# (2) 패들이 공보다 위에 떠 있음(근두운 비행 고도) → 포획.
	var airborne_harness: Dictionary = _make_harness(FIELD_WIDTH, 0.0)
	_place_ball(airborne_harness, Vector2(44.0, 690.0), Vector2(0.0, 22.0), "boss")
	(airborne_harness["context"] as Dictionary)["player_pos"] = Vector2(0.0, 400.0)
	var airborne_outcome: Dictionary = _run_until(airborne_harness, 8, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(str(airborne_outcome.get("score_event", "")) == "" and bool(airborne_harness["warp_gate"].is_ball_captured()), "공보다 위에 떠 있는 패들은 포획을 막지 않는다 (event=%s)" % str(airborne_outcome.get("score_event", "")))
	# (2b) 패들 바닥(패딩 포함 y=655)과 공 윗면이 아직 겹치는 경계(공 중심 658): 패들 우선(반사 1, 포획 0).
	#      공 전체가 패들 아래(중심 680)면 포획. (코덱스 재확인 2de6f39e0 P2: 공 반경 포함 충돌 영역)
	var overlap_harness: Dictionary = _make_harness(FIELD_WIDTH, 0.0)
	(overlap_harness["context"] as Dictionary)["player_pos"] = Vector2(0.0, 600.0)
	overlap_harness["warp_gate"].update_effects(0.0, {"current_msec": 2000, "width": FIELD_WIDTH, "player_pos": Vector2(0.0, 600.0), "player_paddle_size": Vector2(155.0, 50.0)}, overlap_harness["deps"])
	_place_ball(overlap_harness, Vector2(44.0, 658.0), Vector2(0.0, 14.0), "boss")
	var overlap_outcome: Dictionary = _run_until(overlap_harness, 6, func(h: Dictionary) -> bool: return int(h["paddle_bounce"].bounce_count) > 0 or bool(h["warp_gate"].is_ball_captured()))
	_expect(int(overlap_harness["paddle_bounce"].bounce_count) == 1 and not bool(overlap_harness["warp_gate"].is_ball_captured()) and str(overlap_outcome.get("score_event", "")) == "", "공 반경이 패들과 겹치면 패들 반사가 우선이다 (bounce=%d captured=%s)" % [int(overlap_harness["paddle_bounce"].bounce_count), bool(overlap_harness["warp_gate"].is_ball_captured())])
	var below_harness: Dictionary = _make_harness(FIELD_WIDTH, 0.0)
	(below_harness["context"] as Dictionary)["player_pos"] = Vector2(0.0, 600.0)
	below_harness["warp_gate"].update_effects(0.0, {"current_msec": 2000, "width": FIELD_WIDTH, "player_pos": Vector2(0.0, 600.0), "player_paddle_size": Vector2(155.0, 50.0)}, below_harness["deps"])
	_place_ball(below_harness, Vector2(44.0, 680.0), Vector2(0.0, 14.0), "boss")
	var below_outcome: Dictionary = _run_until(below_harness, 8, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(bool(below_harness["warp_gate"].is_ball_captured()) and int(below_harness["paddle_bounce"].bounce_count) == 0 and str(below_outcome.get("score_event", "")) == "", "공 전체가 패들 아래를 지나면 포획한다")
	# (3) 대각선 착지: (65,725) 속도 (-18,20) fps_scale 2 → 바닥 통과 x ≈ 32 (띠 안) → 포획. 오른쪽 대칭도.
	for side in [-1, 1]:
		var diagonal_harness: Dictionary = _make_harness(FIELD_WIDTH, 500.0 if side < 0 else 100.0)
		var start_x: float = 65.0 if side < 0 else FIELD_WIDTH - 65.0
		_place_ball(diagonal_harness, Vector2(start_x, 725.0), Vector2(18.0 * float(side), 20.0), "boss")
		var diagonal_outcome: Dictionary = _run_until_delta(diagonal_harness, 4, DELTA * 2.0, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
		_expect(str(diagonal_outcome.get("score_event", "")) == "" and bool(diagonal_harness["warp_gate"].is_ball_captured()), "대각선 낙하는 바닥 통과 x 로 포획한다 (side %d, event=%s)" % [side, str(diagonal_outcome.get("score_event", ""))])
		_expect(int(diagonal_harness["suction"].get_capture_side()) == side, "대각선 낙하 포획 쪽 (side %d)" % side)
	# (4) 대조: 띠 밖으로 벗어나며 바닥에 닿는 대각선 공은 포획하지 않는다(현재 x 는 띠 안, 바닥 x 는 밖).
	var away_harness: Dictionary = _make_harness(FIELD_WIDTH, 500.0)
	_place_ball(away_harness, Vector2(55.0, 725.0), Vector2(30.0, 20.0), "boss")
	var away_outcome: Dictionary = _run_until_delta(away_harness, 4, DELTA * 2.0, func(_h: Dictionary) -> bool: return false)
	_expect(not bool(away_harness["warp_gate"].is_ball_captured()) and str(away_outcome.get("score_event", "")) == "boss", "띠 밖으로 나가며 닿는 공은 포획하지 않는다 (event=%s)" % str(away_outcome.get("score_event", "")))


func _run_until_delta(harness: Dictionary, max_frames: int, delta: float, predicate: Callable) -> Dictionary:
	for frame in range(max_frames):
		var event: String = _step(harness, delta)
		if event != "":
			return {"score_event": event, "frames": frame + 1}
		if predicate.call(harness):
			return {"score_event": "", "frames": frame + 1}
	return {"score_event": "", "frames": max_frames, "timeout": true}


func _test_contract2b_paddle_under_ball_keeps_paddle_priority() -> void:
	# 패들이 포탈 띠 아래에 서 있으면 포획 대신 실제 패들 반사가 우선이다.
	var harness: Dictionary = _make_harness(FIELD_WIDTH, 0.0)
	_place_ball(harness, Vector2(44.0, 640.0), Vector2(0.0, 22.0), "boss")
	var outcome: Dictionary = _run_until(harness, 10, func(h: Dictionary) -> bool: return int(h["paddle_bounce"].bounce_count) > 0)
	_expect(int(harness["paddle_bounce"].bounce_count) > 0, "포탈 띠 아래에 선 패들은 공을 정상 반사해야 한다")
	_expect(not bool(harness["warp_gate"].is_ball_captured()), "패들이 받아친 공은 포획되지 않아야 한다")
	_expect(str(outcome.get("score_event", "")) == "", "패들 반사 구간에 실점이 있으면 안 된다")


func _test_contract3_exit_opposite_top_after_one_second() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var suction: Object = harness["suction"]
	var ball_intensity: Object = harness["ball_intensity"]
	var ball_physics: Object = harness["ball_physics"]
	var captured_speed := 14.0
	_capture_left(harness)
	_expect(bool(warp_gate.is_ball_captured()), "배출 레그 전제: 왼쪽 포탈 포획")
	var frames_before_release := 0
	while bool(warp_gate.is_ball_captured()) and frames_before_release < 120:
		_expect(_step(harness) == "", "배출 대기 중 실점이 나면 안 된다")
		frames_before_release += 1
	_expect(frames_before_release == int(SuctionState.WG_EXIT_DELAY_FRAMES), "포획 1.0초(60틱) 뒤에 배출돼야 한다: %d" % frames_before_release)
	_expect(not bool((harness["context"] as Dictionary).get("skip_ball_motion_step", true)), "배출 프레임에는 stale skip 을 내려야 한다")
	var expected_exit: Vector2 = SuctionState.get_exit_center(-1, harness["gate_lines"], harness["boss_y"])
	_expect(is_equal_approx(expected_exit.x, FIELD_WIDTH - SuctionState.WG_EXIT_INSET), "왼쪽 포획의 배출 x 는 우측 게이트 선에서 안쪽 110 이어야 한다")
	_expect(is_equal_approx(expected_exit.y, harness["boss_y"] + SuctionState.WG_EXIT_Y), "배출 y 는 보스 열 + 90 이어야 한다")
	var release_pos: Vector2 = _vec(harness, "ball_pos")
	var release_vel: Vector2 = _vec(harness, "ball_vel")
	# 배출 프레임의 스냅샷은 배출 포탈 중심 근처(같은 프레임 step_motion 으로 1틱 이동)여야 한다.
	_expect(release_pos.distance_to(expected_exit) <= captured_speed * 1.5 + 0.01, "배출 위치는 반대편(우측) 상단 포탈 중심이어야 한다: %s vs %s" % [release_pos, expected_exit])
	# 배출 방향 = 360도 랜덤(수평 ±8도 제외). 단위 방향이고 수직 성분이 sin(8도) 이상.
	_expect(release_vel.length() > 0.0 and absf(release_vel.normalized().y) >= sin(deg_to_rad(SuctionState.WG_EXIT_HORIZONTAL_EXCLUSION_DEG)) - 0.001, "배출 방향은 수평 제외 띠 밖의 랜덤 각이어야 한다: %s" % release_vel)
	_expect(release_vel.normalized().distance_to(suction.last_exit_direction) < 0.001, "배출 속도 방향은 기록된 last_exit_direction 과 같다")
	var min_speed: float = float(ball_physics.get_minimum_rally_speed())
	_expect(absf(release_vel.length() - maxf(captured_speed, min_speed)) < 0.06, "배출 속력은 포획 당시 속력(하한 서브 속력)이어야 한다: %.3f" % release_vel.length())
	_expect(str(ball_intensity.get_last_hit_by()) == "player", "배출된 공은 플레이어 타구여야 한다")
	_expect(int(suction.release_count) == 1, "배출 카운트 1")
	_expect(int(harness["audio"].exit_calls) == 1, "배출 순간 큐가 정확히 1회 울려야 한다")
	# 배출 뒤 실제 스테퍼로 뽑힌 방향대로 계속 날아간다(랜덤이라 위/아래 어느 쪽이든 부호가 유지된다).
	var exit_direction: Vector2 = release_vel.normalized()
	for _frame in range(3):
		_expect(_step(harness) == "", "배출 직후 실점이 나면 안 된다")
	var travelled: Vector2 = _vec(harness, "ball_pos") - release_pos
	_expect(signf(travelled.y) == signf(exit_direction.y), "배출된 공은 뽑힌 방향의 세로 부호대로 계속 날아간다 (%s)" % travelled)


# 사용자 결정(2026-09-16): 배출 방향 360도 랜덤. 전역 RNG(매치 시드) 사용, 수평 ±8도 제외, 4사분면 전부 등장, 시드 결정적.
func _test_contract3_random_exit_direction() -> void:
	var exclusion: float = sin(deg_to_rad(SuctionState.WG_EXIT_HORIZONTAL_EXCLUSION_DEG))
	seed(20260916)
	var quadrants := {"up_left": 0, "up_right": 0, "down_left": 0, "down_right": 0}
	var first: Array = []
	for index in range(400):
		var direction: Vector2 = SuctionState.roll_exit_direction()
		_expect(absf(direction.length() - 1.0) < 0.001, "랜덤 배출 방향은 단위 벡터")
		_expect(absf(direction.y) >= exclusion - 0.0001, "수평 ±8도 띠는 제외된다 (%s)" % direction)
		var key: String = ("up" if direction.y < 0.0 else "down") + ("_left" if direction.x < 0.0 else "_right")
		quadrants[key] = int(quadrants[key]) + 1
		if index < 8:
			first.append(direction)
	for key in quadrants:
		_expect(int(quadrants[key]) >= 25, "400회 중 %s 사분면 25회 이상 (%d)" % [key, int(quadrants[key])])
	var up_total: int = int(quadrants["up_left"]) + int(quadrants["up_right"])
	var up_ratio: float = float(up_total) / 400.0
	_expect(absf(up_ratio - SuctionState.WG_EXIT_UP_CHANCE) <= 0.07, "위(보스 쪽) 배출 비율은 30 퍼센트 근처 (%.3f)" % up_ratio)
	_expect(is_equal_approx(SuctionState.WG_EXIT_UP_CHANCE, 0.30), "위 30% / 아래 70% 상수")
	# 같은 시드면 같은 순서(씰 재현·리플레이 결정성).
	seed(20260916)
	for index in range(8):
		_expect(SuctionState.roll_exit_direction().distance_to(first[index]) < 0.000001, "시드가 같으면 배출 각 순서가 같다 (%d)" % index)
	# 옛 고정 각 API 는 남아 있되(문서·폴백) 배출은 랜덤을 쓴다: 두 번의 포획→배출이 서로 다른 방향을 낼 수 있다.
	seed(7)
	var seen := {}
	for trial in range(6):
		var harness: Dictionary = _make_harness(FIELD_WIDTH, 500.0)
		_capture_left(harness)
		_run_until(harness, int(SuctionState.WG_EXIT_DELAY_FRAMES) + 2, func(h: Dictionary) -> bool: return int(h["suction"].release_count) > 0)
		seen[str((harness["suction"].last_exit_direction as Vector2).snapped(Vector2(0.01, 0.01)))] = true
	_expect(seen.size() >= 3, "실제 포획→배출 6회가 서로 다른 방향을 낸다 (%d)" % seen.size())


func _test_contract3_reverse_leg_right_capture_exits_left_top() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var center: Vector2 = warp_gate.get_portal_suction_center(1)
	_place_ball(harness, center + Vector2(-20.0, -20.0), Vector2(0.0, 14.0), "boss")
	_run_until(harness, 4, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(bool(warp_gate.is_ball_captured()) and int(harness["suction"].get_capture_side()) == 1, "오른쪽 포탈 포획")
	var frames := 0
	while bool(warp_gate.is_ball_captured()) and frames < 120:
		_step(harness)
		frames += 1
	var expected_exit: Vector2 = SuctionState.get_exit_center(1, harness["gate_lines"], harness["boss_y"])
	_expect(is_equal_approx(expected_exit.x, SuctionState.WG_EXIT_INSET), "오른쪽 포획의 배출 x 는 좌측 게이트 선에서 안쪽 110 이어야 한다")
	_expect(_vec(harness, "ball_pos").distance_to(expected_exit) <= 14.0 * 1.5 + 0.01, "오른쪽 포탈 포획은 좌측 상단에서 배출돼야 한다: %s" % _vec(harness, "ball_pos"))
	var vel: Vector2 = _vec(harness, "ball_vel")
	_expect(vel.length() > 0.0 and absf(vel.normalized().y) >= sin(deg_to_rad(SuctionState.WG_EXIT_HORIZONTAL_EXCLUSION_DEG)) - 0.001, "좌측 상단 배출도 360도 랜덤(수평 제외)이어야 한다: %s" % vel)
	# 와이드(1334) 필드: 게이트 선이 로프 경계라 배출도 로프 기준.
	var wide: Dictionary = _make_harness(WIDE_WIDTH)
	var wide_center: Vector2 = wide["warp_gate"].get_portal_suction_center(-1)
	_expect(is_equal_approx(wide_center.x, 150.0), "와이드 필드의 왼쪽 포탈 중심 x 는 로프 경계여야 한다")
	_place_ball(wide, wide_center + Vector2(20.0, -20.0), Vector2(0.0, 14.0), "boss")
	_run_until(wide, 4, func(h: Dictionary) -> bool: return bool(h["warp_gate"].is_ball_captured()))
	_expect(bool(wide["warp_gate"].is_ball_captured()), "와이드 필드에서도 포획돼야 한다")
	var wide_exit: Vector2 = SuctionState.get_exit_center(-1, wide["gate_lines"], wide["boss_y"])
	_expect(is_equal_approx(wide_exit.x, WIDE_WIDTH - 150.0 - SuctionState.WG_EXIT_INSET), "와이드 배출 x 는 우측 로프 경계에서 안쪽 110 이어야 한다")
	_expect(is_equal_approx(float(wide["boss_y"]), Policy.get_boss_lane_y(WIDE_WIDTH)), "와이드 하네스 boss_y 는 정책 보스 열이어야 한다")
	_expect(is_equal_approx(wide_exit.y, float(wide["boss_y"]) + SuctionState.WG_EXIT_Y), "와이드 배출 y 는 풀블리드 보스 열 + 90 이어야 한다")


func _test_contract3_fps_scale_correction() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	_capture_left(harness)
	var frames := 0
	while bool(warp_gate.is_ball_captured()) and frames < 120:
		_step(harness, 1.0 / 30.0)
		frames += 1
	_expect(frames == int(SuctionState.WG_EXIT_DELAY_FRAMES / 2.0), "fps_scale 2 틱에서는 30틱 뒤에 배출돼야 한다(벽시계 1초 보정): %d" % frames)


func _test_contract4_exit_portal_life_and_audio_once() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	_capture_left(harness)
	var exit_portal_frame := -1
	var frames := 0
	while bool(warp_gate.is_ball_captured()) and frames < 120:
		_step(harness)
		frames += 1
		if exit_portal_frame < 0:
			for portal in warp_gate.portals:
				if str(portal.get("kind", "")).begins_with("exit"):
					exit_portal_frame = frames
	_expect(exit_portal_frame > 0, "배출 포탈 버스트가 기존 포탈 목록에 스폰돼야 한다")
	_expect(exit_portal_frame == int(SuctionState.WG_EXIT_DELAY_FRAMES - SuctionState.WG_EXIT_PORTAL_LEAD_FRAMES), "배출 포탈은 공보다 12틱 먼저 열려야 한다(열림 → 배출 → 닫힘): %d" % exit_portal_frame)
	var exit_portals: Array = []
	for portal in warp_gate.portals:
		if str(portal.get("kind", "")).begins_with("exit"):
			exit_portals.append(portal)
	_expect(exit_portals.size() == 1, "배출 포탈 버스트는 포획당 하나여야 한다: %d" % exit_portals.size())
	var exit_portal: Dictionary = exit_portals[0] if not exit_portals.is_empty() else {}
	_expect(int(exit_portal.get("life_msec", 0)) == warp_gate.PORTAL_LIFE_MSEC, "배출 포탈 수명은 PORTAL_LIFE_MSEC(620) 재사용이어야 한다")
	_expect(str(exit_portal.get("kind", "")) == "exit_right", "왼쪽 포획의 배출 포탈 종은 exit_right 여야 한다")
	_expect(int(exit_portal.get("side", 0)) == 1 and not bool(exit_portal.get("wall_anchor", true)), "배출 포탈은 우측 방향·비벽앵커 버스트여야 한다")
	var expected_exit: Vector2 = SuctionState.get_exit_center(-1, harness["gate_lines"], harness["boss_y"])
	_expect((exit_portal.get("center", Vector2.ZERO) as Vector2).is_equal_approx(expected_exit), "배출 포탈 중심은 배출 위치와 같아야 한다")
	_expect(int(harness["audio"].exit_calls) == 1, "배출 큐는 1회")
	for _frame in range(5):
		_step(harness)
	_expect(int(harness["audio"].exit_calls) == 1, "배출 뒤 프레임에서 큐가 반복되면 안 된다")
	# 실 GameAudio 에 파사드가 있고 흡입/포획 순간에는 새 소리를 내지 않는다.
	var audio: Object = GameAudio.new()
	_expect(audio.has_method("play_warp_gate_portal_exit"), "실 GameAudio 는 play_warp_gate_portal_exit 파사드를 가져야 한다")
	if audio is Node:
		(audio as Node).free()


func _test_contract5_recapture_lock() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var suction: Object = harness["suction"]
	_capture_left(harness)
	var frames := 0
	while bool(warp_gate.is_ball_captured()) and frames < 120:
		_step(harness)
		frames += 1
	_expect(float(suction.get_recapture_lock_frames()) > 0.0, "배출 직후 재포획 잠금이 걸려야 한다")
	# 잠금 중: 같은 공이 보스 타구가 되어 포탈 반경 안으로 내려와도 당기지도 포획하지도 않는다.
	var center: Vector2 = warp_gate.get_portal_suction_center(-1)
	_place_ball(harness, center + Vector2(20.0, -20.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(not bool(warp_gate.is_ball_captured()), "재포획 잠금 중에는 포획되지 않아야 한다")
	_place_ball(harness, center + Vector2(150.0, -118.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(is_zero_approx(_vec(harness, "ball_vel").x), "재포획 잠금 중에는 당기지도 않아야 한다")
	# 잠금(1.5초 = 90틱) 소진 뒤에는 다시 당긴다.
	var lock_frames: float = float(suction.get_recapture_lock_frames())
	_expect(absf(SuctionState.WG_RECAPTURE_LOCK_FRAMES - 90.0) < 0.001, "재포획 잠금은 1500ms = 90틱이어야 한다")
	_place_ball(harness, Vector2(FIELD_WIDTH * 0.5, 100.0), Vector2(0.0, 0.5), "player")
	for _frame in range(int(ceil(lock_frames)) + 1):
		_step(harness)
	_expect(is_zero_approx(float(suction.get_recapture_lock_frames())), "잠금은 틱 수만큼 소진돼야 한다")
	_place_ball(harness, center + Vector2(150.0, -118.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(_vec(harness, "ball_vel").x < -0.05, "잠금이 끝나면 같은 활성 안에서 다시 당겨야 한다(포획 횟수 제한 없음, 결정 D2)")
	_place_ball(harness, center + Vector2(20.0, -20.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(bool(warp_gate.is_ball_captured()) and int(suction.capture_count) == 2, "같은 활성 안에서 두 번째 포획이 가능해야 한다")


func _test_contract6_round_cleanup_cancels_pending_exit() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	_capture_left(harness)
	for _frame in range(20):
		_step(harness)
	_expect(bool(warp_gate.is_ball_captured()), "취소 레그 전제: 배출 대기 중")
	# 실제 라운드 정리 경로(득점/라운드 종료 → ball_round_cleanup.reset_power_and_drive → warp_gate.reset_round).
	BallRoundCleanup.new().reset_power_and_drive(harness["deps"], true)
	_expect(not bool(warp_gate.is_ball_captured()), "라운드 정리는 대기 중인 배출을 취소해야 한다")
	_expect(not bool(warp_gate.active), "라운드 경계에서 건곤환문은 일시정지(비활성)돼야 한다")
	# 다음 라운드의 새 공(서브 뒤 정상 활성)은 텔레포트되지 않고 정상 경로를 따른다.
	_place_ball(harness, Vector2(FIELD_WIDTH * 0.5, 300.0), Vector2(0.0, 14.0), "boss")
	_step(harness)
	_expect(_vec(harness, "ball_pos").is_equal_approx(Vector2(FIELD_WIDTH * 0.5, 314.0)), "리셋 뒤 새 공은 유령 배출 없이 정상 이동해야 한다: %s" % _vec(harness, "ball_pos"))
	_expect(int(harness["audio"].exit_calls) == 0, "취소된 배출은 소리도 내지 않아야 한다")
	for portal in warp_gate.portals:
		_expect(not str(portal.get("kind", "")).begins_with("exit"), "취소된 배출은 배출 포탈도 남기지 않아야 한다")


func _test_contract6_gate_expiry_cancels_and_restores_ball() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var center: Vector2 = warp_gate.get_portal_suction_center(-1)
	_capture_left(harness)
	for _frame in range(10):
		_step(harness)
	# 건곤환문 지속시간 종료(이펙트 경로 _deactivate 와 같은 결과) → 다음 공 경로 틱에서 취소·복원.
	warp_gate.update_effects(1.0, {
		"current_msec": warp_gate.end_msec + 1,
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_active": true,
		"ball_pos": center,
		"ball_vel": Vector2.ZERO,
		"width": FIELD_WIDTH,
	}, harness["deps"])
	_expect(not bool(warp_gate.active), "지속시간 종료로 건곤환문이 꺼져야 한다")
	var event: String = _step(harness)
	_expect(event == "", "취소 프레임에 실점이 나면 안 된다")
	_expect(not bool(warp_gate.is_ball_captured()), "건곤환문 종료는 대기 중인 배출을 취소해야 한다")
	_expect(not bool((harness["context"] as Dictionary).get("skip_ball_motion_step", true)), "취소 뒤 skip 이 내려가 공이 유령으로 남지 않아야 한다")
	var restored_pos: Vector2 = _vec(harness, "ball_pos")
	_expect(restored_pos.distance_to(center) <= 14.0 * 1.5 + 0.01, "취소된 공은 포획 지점에서 정상 경로로 복원돼야 한다: %s" % restored_pos)
	_expect(_vec(harness, "ball_vel").y > 0.0, "취소된 공은 포획 당시 속도(내려오는 방향)로 복원돼야 한다")
	_expect(int(harness["audio"].exit_calls) == 0, "취소는 배출 큐를 울리지 않아야 한다")


func _test_contract6_match_reset_cancels() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	_capture_left(harness)
	warp_gate.reset()
	_expect(not bool(warp_gate.is_ball_captured()), "매치 리셋(reset)은 포획을 취소해야 한다")
	_expect(not bool(warp_gate.has_visible_effects()), "매치 리셋 뒤 포탈 흡입 이펙트도 전부 지워져야 한다")
	_expect(not bool(warp_gate.needs_effect_update()), "매치 리셋 뒤 갱신 필요도 없어야 한다")


func _test_contract7_tooltip_copy() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var skill_data: Dictionary = SmasherSkillConfig.new().get_skill_data("warp_gate")
	var ko_description: String = str(skill_data.get("description", ""))
	_expect(ko_description.contains("빨아들여") and ko_description.contains("1초 뒤 반대편 상단 문"), "KO 설명이 포탈 흡입·1초 뒤 반대편 상단 배출을 설명해야 한다")
	_expect(not ko_description.contains("—") and not ko_description.contains("–"), "KO 설명에 엠대시가 없어야 한다")
	_expect(ko_description.ends_with("습니다.") or ko_description.ends_with("니다."), "KO 설명은 존댓말이어야 한다")
	_expect(str(skill_data.get("motion_hint", "")).contains("빨아들임"), "KO motion_hint 가 보스 타구 흡입을 언급해야 한다")
	var rows: Array = SmasherSkillOrbTooltipRenderer.CONTROL_ROWS.get("warp_gate", [])
	var found_row := false
	for row in rows:
		for token in row:
			if str(token[1]) == CONTROL_ROW_TEXT:
				found_row = true
	_expect(found_row, "CONTROL_ROWS.warp_gate 에 '%s' 행이 있어야 한다" % CONTROL_ROW_TEXT)
	var exact_tables := {
		"EXACT_TEXT_EN": LanguageSettingsData.EXACT_TEXT_EN,
		"EXACT_TEXT_ZH": LanguageSettingsData.EXACT_TEXT_ZH,
		"EXACT_TEXT_JA": LanguageSettingsData.EXACT_TEXT_JA,
		"EXACT_TEXT_ES": LanguageSettingsData.EXACT_TEXT_ES,
		"EXACT_TEXT_PT_BR_OVERRIDES": LanguageSettingsData.EXACT_TEXT_PT_BR_OVERRIDES,
		"EXACT_TEXT_RU_OVERRIDES": LanguageSettingsData.EXACT_TEXT_RU_OVERRIDES,
	}
	for table_name in exact_tables.keys():
		var table: Dictionary = exact_tables[table_name]
		_expect(table.has(CONTROL_ROW_TEXT), "%s 가 툴팁 행 문구를 번역해야 한다" % table_name)
	var tooltip_renderer: Object = SmasherSkillOrbTooltipRenderer.new()
	var text_width: float = SmasherSkillOrbTooltipRenderer.TOOLTIP_WIDTH - SmasherSkillOrbTooltipRenderer.PADDING * 2.0
	for language in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		LanguageSettings.set_test_locale_override(language)
		var localized: Dictionary = SmasherSkillConfig.new().get_skill_data("warp_gate")
		var description: String = str(localized.get("description", ""))
		_expect(description.contains("1"), "%s 설명이 1초 배출을 언급해야 한다" % language)
		var wrapped: Array = tooltip_renderer.call("_wrap_text", description, ThemeDB.fallback_font, 12, text_width, 99)
		_expect(wrapped.size() <= int(localized.get("description_max_lines", 5)), "%s 설명이 예약 줄 수 안에 들어야 한다(%d/%d)" % [language, wrapped.size(), int(localized.get("description_max_lines", 5))])
		var translated_row: String = LanguageSettings.translate_text(CONTROL_ROW_TEXT)
		_expect(translated_row != "", "%s 툴팁 행 번역이 비어 있지 않아야 한다" % language)
		if language != "ko":
			_expect(translated_row != CONTROL_ROW_TEXT, "%s 툴팁 행은 번역돼야 한다" % language)
	LanguageSettings.set_test_locale_override("")


func _test_contract8_effects_lifecycle() -> void:
	var harness: Dictionary = _make_harness()
	var warp_gate: Object = harness["warp_gate"]
	var suction: Object = harness["suction"]
	var center: Vector2 = warp_gate.get_portal_suction_center(-1)
	var effect_context := {
		"current_msec": 1200,
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_active": true,
		"width": FIELD_WIDTH,
	}
	# 흡입 프레임(공 경로) → 이펙트 경로에서 흡인 궤적 빛조각이 스폰된다.
	var pull_start: Vector2 = center + Vector2(150.0, -118.0)
	_place_ball(harness, pull_start, Vector2(0.0, 14.0), "boss")
	_step(harness)
	warp_gate.update_effects(1.0, effect_context, harness["deps"])
	warp_gate.update_effects(1.0, effect_context, harness["deps"])
	_expect(int(suction.get_streak_count()) > 0, "흡입 중 이펙트 경로가 흡인 궤적 빛조각을 스폰해야 한다")
	# 공을 매 프레임 같은 자리에 되돌려 포획 없이 흡입만 40프레임 지속 → 상한이 지켜진다.
	for _frame in range(40):
		_place_ball(harness, pull_start, Vector2(0.0, 14.0), "boss")
		_step(harness)
		warp_gate.update_effects(1.0, effect_context, harness["deps"])
	_expect(bool(suction.is_pulling()), "지속 흡입 프레임은 계속 흡인 상태여야 한다")
	_expect(int(suction.get_streak_count()) > 0 and int(suction.get_streak_count()) <= SuctionState.STREAK_CAP, "흡인 궤적은 상한 안에서 돌아야 한다: %d" % int(suction.get_streak_count()))
	_expect(not bool(warp_gate.is_ball_captured()), "흡입만으로는 포획되지 않아야 한다(반경 밖)")
	# 포획 → 섬광 1, 배출 → 섬광 2. 이펙트는 공 경로 없이 이펙트 경로만으로 수명이 끝난다.
	_capture_left(harness)
	_expect(int(suction.get_flash_count()) >= 1, "포획 순간 섬광이 스폰돼야 한다")
	var frames := 0
	while bool(warp_gate.is_ball_captured()) and frames < 120:
		_step(harness)
		frames += 1
	_expect(int(suction.get_flash_count()) >= 1, "배출 순간 섬광이 스폰돼야 한다")
	warp_gate.active = false
	for _frame in range(int(SuctionState.FLASH_LIFE_FRAMES) + int(SuctionState.STREAK_LIFE_MAX_FRAMES) + 2):
		warp_gate.update_effects(1.0, effect_context, harness["deps"])
	_expect(int(suction.get_streak_count()) == 0 and int(suction.get_flash_count()) == 0, "흡인 궤적·섬광은 수명이 끝나면 전부 정리돼야 한다")
	_expect(not bool(suction.has_visible_effects()), "이펙트 정리 뒤 가시 이펙트가 남으면 안 된다")
	# 절차 드로우 계약: 선 스트로크 금지, 회전 쿼드는 draw_primitive, draw_set_transform 금지.
	var source: String = FileAccess.get_file_as_string("res://scripts/characters/smasher_warp_gate_portal_suction_state.gd")
	_expect(source.find("draw_line(") < 0 and source.find("draw_polyline(") < 0 and source.find("draw_arc(") < 0, "포탈 흡입 이펙트는 선 스트로크를 쓰지 않아야 한다(빛으로)")
	_expect(source.find("draw_set_transform(") < 0 and source.find("draw_set_transform_matrix(") < 0, "하위 즉시 렌더러는 draw_set_transform 을 쓰지 않아야 한다(GRT-061)")
	_expect(source.find("canvas.draw_primitive(points, colors, uvs, texture)") >= 0, "회전 텍스처 쿼드는 draw_primitive 4점이어야 한다(GRT-066)")
	_expect(source.find("gameplay_loop_audio_cleanup") < 0 and source.find("play_warp_gate_loop") < 0, "포탈 흡입은 루프 오디오를 소유하지 않는다")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("smasher_warp_gate_portal_suction_smoke: " + message)
