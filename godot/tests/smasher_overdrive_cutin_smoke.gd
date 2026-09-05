extends SceneTree

const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const WallBounceController := preload("res://scripts/ball/wall_bounce_controller.gd")
const WallBounceState := preload("res://scripts/ball/wall_bounce_state.gd")
const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const SkillCutinDriveRenderer := preload("res://scripts/hud/skill_cutin_drive_renderer.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const SmasherOverdriveState := preload("res://scripts/characters/smasher_overdrive_state.gd")
const SmasherOverdriveMeteorFxHost := preload(
	"res://scripts/characters/smasher_overdrive_meteor_fx_host.gd"
)
const SmasherOverdriveMeteorPresentation := preload(
	"res://scripts/characters/smasher_overdrive_meteor_presentation.gd"
)
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")

const CUTIN_PORTRAIT_PATH := "res://assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png"
const CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.manifest.json"
const ACTIVATION_SFX_PATH := "res://assets/sounds/thunderboltboom.wav"
const ACTIVATION_VOICE_PATHS := [
	"res://assets/sounds/voice/mika_byeokryeok_yuseong_activation_v1.mp3",
	"res://assets/sounds/voice/mika_byeokryeok_yuseong_activation_v2.mp3",
]
const CUTIN_PORTRAIT_SIZE := Vector2i(1536, 1024)

var _failures: Array[String] = []
var _draw_ran := false


class FakeSkillConfig:
	extends RefCounted

	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "smasher_overdrive"

	func get_skill_cost(_skill_name: String) -> float:
		return 220.0


class FakeSkillState:
	extends RefCounted

	var triggered_skill := ""

	func get_configured_cooldown_remaining(_skill_name: String, _current_msec: int, _config: Object) -> float:
		return 0.0

	func trigger_configured_cooldown(skill_name: String, _current_msec: int, _config: Object) -> void:
		triggered_skill = skill_name


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"secondary_action_pressed": true, "power_smash_direction": 1}


class FakeAudio:
	extends RefCounted

	var activation_calls := 0

	func play_smasher_overdrive_activation() -> void:
		activation_calls += 1


# 실제 WallBounceController 에 위임하면서 resolver 의 **진짜 입력/출력**을 기록한다.
# 틱 시작 속도를 저장하면 안 된다 — 생산 경로는 apply_smasher_overdrive 가 헤딩을
# 먼저 덮어쓴 뒤 step_motion 이 벽을 처리하므로, resolver 입력은 그 갱신된 속도다.
class RecordingWallBounceController:
	extends RefCounted

	var inner: Object = null
	var calls: Array[Dictionary] = []

	func _init(controller: Object) -> void:
		inner = controller

	func reset_round() -> void:
		if inner != null and inner.has_method("reset_round"):
			inner.reset_round()

	func register_paddle_hit() -> void:
		if inner != null and inner.has_method("register_paddle_hit"):
			inner.register_paddle_hit()

	func process(
		ball_velocity: Vector2,
		impact_boost: float,
		side: String,
		impact_pos: Vector2,
		field_height: float,
		deps: Dictionary
	) -> Dictionary:
		var result: Dictionary = inner.process(
			ball_velocity,
			impact_boost,
			side,
			impact_pos,
			field_height,
			deps
		)
		var out_vel: Variant = result.get("ball_vel", ball_velocity)
		calls.append({
			"in_vel": ball_velocity,
			"side": side,
			"out_vel": out_vel if out_vel is Vector2 else ball_velocity,
		})
		return result


class CutinDrawProbe:
	extends Node2D

	var host: Object = null
	var state: Object = null
	var smoke: Object = null

	func _draw() -> void:
		if host == null or state == null:
			return
		for progress in [0.0, 0.10, 0.35, 0.70, 0.90, 1.0]:
			state.begin(SmasherOverdriveState.CUTIN_DURATION_SEC)
			state.update(float(progress) * SmasherOverdriveState.CUTIN_DURATION_SEC)
			host.draw_smasher_overdrive_cutin(self, state, Vector2(920.0, 620.0))
		if smoke != null:
			smoke._draw_ran = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_launch_starts_half_cutin_without_freeze_and_plays_sound()
	_test_half_cutin_outlives_gameplay_trajectory()
	_test_meteor_telegraphs_and_lands_on_trajectory_break()
	_test_wall_reflected_flight_keeps_the_telegraph_exact()
	_test_predictor_refuses_to_forecast_across_a_wall()
	_test_pre_break_termination_clears_the_telegraph()
	_test_round_reset_contract()
	_test_renderer_and_prewarm_contract()
	_test_production_meteor_routing_contract()
	_test_manifest_import_and_audio_contract()
	await _test_draw_path()
	await _test_meteor_host_draw_path()
	await _test_pipeline_warm_gates_loading()
	await _test_pipeline_warm_timeout_is_not_success()
	ProjectResourceLoader.clear_caches()
	for _frame_index in 8:
		await process_frame
	if _failures.is_empty():
		print("smasher_overdrive_cutin_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_launch_starts_half_cutin_without_freeze_and_plays_sound() -> void:
	var overdrive_state := SmasherOverdriveState.new()
	var power_state := SmasherPowerSmashState.new()
	var audio := FakeAudio.new()
	var deps := _build_deps(power_state, audio)
	overdrive_state.update_input(
		{"secondary_action_pressed": true},
		1000,
		300.0,
		Vector2.ZERO,
		{"ball_active": true, "player_skill_input_locked": false},
		deps
	)
	_expect(overdrive_state.is_armed(), "holding secondary action should arm Smasher Overdrive")
	_expect(not overdrive_state.is_partial_cutin_active(), "arming alone must not start the half cut-in")
	var result: Dictionary = overdrive_state.try_launch_on_player_hit(
		Vector2(5.0, -10.0),
		{"ball_active": true, "special_gauge": 300.0, "current_msec": 1000},
		deps
	)
	_expect(bool(result.get("launched", false)), "player-paddle contact should launch Smasher Overdrive")
	_expect(overdrive_state.is_partial_cutin_active(), "the real launch edge should start the upper-left half cut-in")
	_expect(
		not overdrive_state.has_visible_effects(),
		"the launch edge must leave the meteor unspawned -- it belongs to the reversal point"
	)
	_expect(not power_state.is_freeze_active(), "the restored half cut-in must not freeze combat")
	_expect(not power_state.is_cutin_active(), "the full-screen skill cut-in owner must stay inactive")
	_expect(is_equal_approx(overdrive_state.cutin_state.get_duration(), SmasherOverdriveState.CUTIN_DURATION_SEC), "half cut-in should use the original 1.2-second duration")
	_expect(audio.activation_calls == 1, "launch should play the dedicated activation sound exactly once")
	_expect(str(deps["skill_state"].triggered_skill) == "smasher_overdrive", "launch should retain the smasher_overdrive cooldown id")
	var full_presenter_source := FileAccess.get_file_as_string("res://scripts/core/battle_skill_cutin_presenter.gd")
	var half_presenter_source := FileAccess.get_file_as_string("res://scripts/core/battle_drive_cutin_presenter.gd")
	_expect(not full_presenter_source.contains("smasher_overdrive_state"), "Byeokryeok Yuseong must not route through the full-screen presenter")
	_expect(half_presenter_source.contains("smasher_overdrive_state"), "Byeokryeok Yuseong should route through the upper-left half-cut-in presenter")


func _test_half_cutin_outlives_gameplay_trajectory() -> void:
	var launch := _launch_overdrive()
	var overdrive_state: Object = launch["overdrive_state"]
	var power_state: Object = launch["power_state"]
	overdrive_state.notify_boss_guard()
	_expect(not overdrive_state.is_active(), "boss guard should end the gameplay trajectory")
	_expect(overdrive_state.needs_effect_update(), "boss guard should preserve the detached half cut-in")
	_expect(overdrive_state.is_partial_cutin_active(), "boss guard must not truncate the detached half cut-in")
	var progress_before_update: float = overdrive_state.cutin_state.get_progress()
	BattleEffectsUpdateController.new().update(
		1.0 / 60.0,
		{"selected_character_type": "smasher", "ball_active": true, "ball_size": 28.6},
		{"power_state": power_state, "smasher_overdrive_state": overdrive_state}
	)
	_expect(
		overdrive_state.cutin_state.get_progress() > progress_before_update,
		"production effects controller should advance the detached half cut-in"
	)


# 유성의 시그니처는 발사가 아니라 역꺾임에 꽂힌다. 궤도는 반드시 실전
# BallUpdateController.update() 를 관통해야 한다 — 하위 함수를 직접 부르면
# 배선 결함(예: deps 에 motion_stepper 누락 -> step_motion 즉시 반환)이 그대로
# 통과하고, 실전 변위식·벽 판정·72Hz 틱 스케일도 검증되지 않는다.
func _test_meteor_telegraphs_and_lands_on_trajectory_break() -> void:
	var launch := _launch_overdrive({
		"player_pos": Vector2(280.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	var overdrive_state: Object = launch["overdrive_state"]
	var power_state: Object = launch["power_state"]
	_expect(
		not overdrive_state.has_visible_effects(),
		"launch alone must NOT spawn the meteor -- the signature belongs to the reversal point"
	)

	var flight: Dictionary = _drive_overdrive_flight(
		overdrive_state,
		power_state,
		Vector2(380.0, 700.0),
		Vector2(5.0, -10.0)
	)
	_expect(bool(flight.get("ball_moved", false)), "the production ball path must actually advance the ball")
	_expect(int(flight.get("armed_tick", -1)) >= 0, "the meteor must arm inside the pre-break window")
	_expect(
		int(flight.get("break_tick", -1)) > int(flight.get("armed_tick", -1)),
		"the telegraph must precede the break, not trail it"
	)
	_expect(
		str(flight.get("armed_phase", "")) == "descent",
		"the telegraph must open in the descent phase"
	)
	var armed_ball_pos: Vector2 = flight.get("armed_ball_pos", Vector2.ZERO)
	_expect(
		armed_ball_pos.y < 520.0 and armed_ball_pos.y > 120.0,
		"the telegraph must open on the boss-side approach, not at the paddle"
	)
	var first_prediction: Vector2 = flight.get("first_prediction", Vector2.ZERO)
	_expect(
		first_prediction.y < armed_ball_pos.y,
		"the predicted impact must sit AHEAD of the ball, further up the approach"
	)

	var kink_pos: Vector2 = overdrive_state.last_kink_event.get("pos", Vector2.ZERO)
	var landed: Dictionary = overdrive_state.get_meteor_fx_snapshot()
	_expect(
		landed.get("impact_pos", Vector2.ZERO).is_equal_approx(kink_pos),
		"the meteor must land exactly on the reversal coordinate"
	)
	_expect(str(landed.get("phase", "")) == "impact", "the burst must fire on the break frame itself")
	_expect(not bool(landed.get("break_pending", true)), "landing must release the predicted-flight clock lock")
	# 예측기가 실제 꺾임 조건을 매 틱 재평가하므로 오차는 부동소수 수준이어야 한다.
	# 허용치를 느슨하게 두면 "현재 vel.y 로 한 번만 나누는" 회귀를 못 잡는다.
	# 첫 예보뿐 아니라 **예고 중 모든 프레임**의 예보가 참값 안에 있어야 한다.
	var worst_error: float = float(flight.get("worst_prediction_error", -1.0))
	_expect(
		worst_error >= 0.0 and worst_error < 2.0,
		"every telegraph frame must aim at the real break point (worst off by %.2f px)" % worst_error
	)
	var approach_dir: Vector2 = landed.get("approach_dir", Vector2.ZERO)
	_expect(
		approach_dir.y > 0.0
		and signf(approach_dir.x) == signf(float(overdrive_state.break_sign)),
		"the meteor must dive in from the side it knocks the ball toward"
	)

	var controller := BattleEffectsUpdateController.new()
	var effects_context := {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_size": 28.6,
	}
	var effects_deps := {
		"power_state": power_state,
		"smasher_overdrive_state": overdrive_state,
	}
	var elapsed_before: float = float(landed.get("elapsed_frames", 0.0))
	controller.update(1.0 / 60.0, effects_context, effects_deps)
	_expect(
		float(overdrive_state.get_meteor_fx_snapshot().get("elapsed_frames", 0.0)) > elapsed_before,
		"the production effects update must own the post-landing clock"
	)
	for _frame_index in range(int(ceil(SmasherOverdriveState.METEOR_TOTAL_FRAMES)) + 2):
		controller.update(1.0 / 60.0, effects_context, effects_deps)
	_expect(not overdrive_state.has_visible_effects(), "meteor burst should self-clean after its short linger")


# 꺾임 전에 궤도가 끝나면 예고 중이던 유성은 명중할 대상이 없다. 이 시계는
# 볼-패스가 몰아주므로 그냥 두면 화면에 얼어붙은 채 영구히 남는다.
func _test_pre_break_termination_clears_the_telegraph() -> void:
	var launch := _launch_overdrive()
	var overdrive_state: Object = launch["overdrive_state"]
	var power_state: Object = launch["power_state"]
	var flight: Dictionary = _drive_overdrive_flight(
		overdrive_state,
		power_state,
		Vector2(380.0, 700.0),
		Vector2(5.0, -10.0),
		true
	)
	_expect(int(flight.get("armed_tick", -1)) >= 0, "precondition: the telegraph opened mid-flight")
	_expect(overdrive_state.has_visible_effects(), "precondition: the telegraph is mid-descent")
	_expect(
		bool(overdrive_state.get_meteor_fx_snapshot().get("break_pending", false)),
		"precondition: the telegraph clock is still locked to the predicted break"
	)
	overdrive_state.notify_boss_guard()
	_expect(
		not overdrive_state.has_visible_effects(),
		"a boss guard before the break must drop the telegraph instead of freezing it mid-air"
	)


# 벽을 건너는 궤도. 생산 반사는 반지름 경계 보정 + 양축 WALL_DAMPING +
# notify_ball_reflected 재시드(글라이드 재개, break_sign 반전 가능)까지가 한
# 묶음이라 예측기가 heading.x 만 뒤집어 흉내내면 두 벌의 물리가 갈라진다.
# 계약: 반사가 실제로 일어나는 비행에서도 예고가 뜬 모든 프레임의 예보는
# 참 꺾임 좌표 안에 있어야 한다(예보 불가 구간에는 아예 뜨지 않는다).
func _test_wall_reflected_flight_keeps_the_telegraph_exact() -> void:
	var launch := _launch_overdrive()
	var overdrive_state: Object = launch["overdrive_state"]
	var power_state: Object = launch["power_state"]
	# 발사 헤딩(+26.6도)에서 기만 활강 목표(-18도)까지 도는 동안 공은 먼저 오른쪽으로
	# ~17px 밀린 뒤 좌향으로 전환한다. 시작 x 를 벽 가까이 잡아야 실제로 벽에 닿는다.
	var flight: Dictionary = _drive_overdrive_flight(
		overdrive_state,
		power_state,
		Vector2(45.0, 700.0),
		Vector2(5.0, -10.0)
	)
	_expect(
		bool(flight.get("wall_touched", false)),
		"precondition: the production wall resolver must actually run (otherwise this leg proves nothing)"
	)
	# 좌표가 벽에 보정된 것만으로는 "반사됐다"가 아니다. 생산 반사 수학
	# (wall_bounce_state.resolve: 벽 반대 방향으로 x 반전 + 양축 WALL_DAMPING)을
	# resolver 의 실제 입력/출력 속도로 확인한다.
	var wall_calls: Array = flight.get("wall_calls", [])
	if not wall_calls.is_empty():
		var first_call: Dictionary = wall_calls[0]
		var in_vel: Vector2 = first_call.get("in_vel", Vector2.ZERO)
		var out_vel: Vector2 = first_call.get("out_vel", Vector2.ZERO)
		var damping: float = WallBounceState.WALL_DAMPING
		_expect(
			str(first_call.get("side", "")) == "left",
			"this leg should reach the LEFT wall (got '%s')" % str(first_call.get("side", ""))
		)
		_expect(
			in_vel.x < 0.0 and out_vel.x > 0.0,
			"the wall bounce must reverse x from outward to inward (%.3f -> %.3f)" % [in_vel.x, out_vel.x]
		)
		_expect(
			is_equal_approx(absf(out_vel.x), absf(in_vel.x) * damping),
			"wall bounce must damp x by %.2f (%.4f -> %.4f)" % [damping, absf(in_vel.x), absf(out_vel.x)]
		)
		_expect(
			is_equal_approx(absf(out_vel.y), absf(in_vel.y) * damping),
			"wall bounce must damp y by %.2f (%.4f -> %.4f)" % [damping, absf(in_vel.y), absf(out_vel.y)]
		)
	_expect(int(flight.get("break_tick", -1)) >= 0, "the reflected flight must still reach its break")
	var kink_pos: Vector2 = overdrive_state.last_kink_event.get("pos", Vector2.ZERO)
	_expect(
		overdrive_state.get_meteor_fx_snapshot().get("impact_pos", Vector2.ZERO).is_equal_approx(kink_pos),
		"a wall-reflected flight must still land the meteor exactly on the reversal coordinate"
	)
	var worst_error: float = float(flight.get("worst_prediction_error", -1.0))
	if int(flight.get("armed_tick", -1)) >= 0:
		_expect(
			worst_error < 2.0,
			"a telegraph shown across a reflected flight must stay exact (worst off by %.2f px)" % worst_error
		)


# 예보가 벽을 건너야 하는 프레임에서는 아예 예보를 내지 않는다(frames = -1).
# 위 통합 레그와 짝을 이루는 순수함수 단언이다.
func _test_predictor_refuses_to_forecast_across_a_wall() -> void:
	var state := SmasherOverdriveState.new()
	var clear_forecast: Dictionary = state._predict_break(
		Vector2(380.0, 360.0),
		Vector2(0.0, -1.0),
		14.5,
		60.0 / 72.0,
		84.3,
		28.6,
		760.0
	)
	_expect(
		float(clear_forecast.get("frames", -1.0)) >= 0.0,
		"a clear approach must produce a forecast"
	)
	var wall_forecast: Dictionary = state._predict_break(
		Vector2(24.0, 360.0),
		Vector2(-0.34, -0.94).normalized(),
		14.5,
		60.0 / 72.0,
		84.3,
		28.6,
		760.0
	)
	_expect(
		float(wall_forecast.get("frames", 0.0)) < 0.0,
		"a forecast that would cross the wall must be refused instead of guessed"
	)


# 실전 생산 경로 관통 드라이브. BallUpdateController.update() 가 프레임 컨텍스트를
# 만들고 apply_smasher_overdrive -> step_motion(진짜 BallMotionStepper) 순서로
# 굴린다. 반환값의 snapshot 을 매 틱 컨텍스트로 되먹여 실제 물리 적분을 잇는다.
func _drive_overdrive_flight(
	overdrive_state: Object,
	power_state: Object,
	ball_pos: Vector2,
	ball_vel: Vector2,
	stop_on_arm: bool = false
) -> Dictionary:
	var controller := BallUpdateController.new()
	var context := _flight_context(ball_pos, ball_vel)
	# ⚠️wall_bounce_controller 가 없으면 _process_wall 이 즉시 반환해 속도 반전과
	# WALL_DAMPING 이 적용되지 않는다. 그런데 이벤트명만으로 overdrive_reflection 은
	# 이미 참이라 notify_ball_reflected 는 **변경되지 않은 속도로** 호출된다 —
	# 좌표만 벽에 보정된 "가짜 반사"가 되어 벽 계약이 봉인되지 않는다.
	var wall_recorder := RecordingWallBounceController.new(WallBounceController.new())
	var deps := {
		"motion_stepper": BallMotionStepper.new(),
		"wall_bounce_controller": wall_recorder,
		"smasher_overdrive_state": overdrive_state,
		"power_state": power_state,
	}
	var ball_size: float = float(context.get("ball_size", 28.6))
	var width: float = float(context.get("width", 760.0))
	var result := {
		"armed_tick": -1,
		"break_tick": -1,
		"armed_ball_pos": Vector2.ZERO,
		"armed_phase": "",
		"first_prediction": Vector2.ZERO,
		"worst_prediction_error": -1.0,
		"wall_touched": false,
		"wall_calls": [],
		"ball_moved": false,
	}
	var predictions: Array[Vector2] = []
	var tick_index := 0
	while tick_index < 400:
		var update_result: Dictionary = controller.update(1.0 / 72.0, context, deps, {})
		var snapshot: Dictionary = update_result.get("snapshot", {})
		if snapshot.is_empty():
			break
		context.merge(snapshot, true)
		var live_pos: Vector2 = _vec(context, "ball_pos")
		if not live_pos.is_equal_approx(ball_pos):
			result["ball_moved"] = true
		# 벽 접촉 판정은 좌표 보정이 아니라 **resolver 가 실제로 불렸는가**로 한다.
		result["wall_touched"] = not wall_recorder.calls.is_empty()
		result["wall_calls"] = wall_recorder.calls
		var meteor: Dictionary = overdrive_state.get_meteor_fx_snapshot()
		if bool(meteor.get("active", false)) and bool(meteor.get("break_pending", false)):
			if int(result["armed_tick"]) < 0:
				result["armed_tick"] = tick_index
				result["armed_ball_pos"] = live_pos
				result["armed_phase"] = str(meteor.get("phase", ""))
				result["first_prediction"] = _vec(meteor, "impact_pos")
			predictions.append(_vec(meteor, "impact_pos"))
		if int(overdrive_state.get_snapshot().get("kink_serial", 0)) > 0:
			result["break_tick"] = tick_index
			break
		if stop_on_arm and int(result["armed_tick"]) >= 0:
			break
		tick_index += 1
	if not predictions.is_empty() and int(result["break_tick"]) >= 0:
		var kink_pos: Vector2 = overdrive_state.last_kink_event.get("pos", Vector2.ZERO)
		var worst := 0.0
		for prediction in predictions:
			worst = maxf(worst, prediction.distance_to(kink_pos))
		result["worst_prediction_error"] = worst
	return result


# impact / linger 경계에서 실제 스프라이트 크기와 알파를 읽는다. burst_progress 는
# 상태 모듈이 쓰는 것과 같은 식(경과 프레임 기준 단조 진행도)으로 만든다.
func _sample_burst_frame(host: Object, base_state: Dictionary, phase: String, phase_progress: float) -> Dictionary:
	var impact_frames: float = SmasherOverdriveState.METEOR_IMPACT_FRAMES
	var linger_frames: float = SmasherOverdriveState.METEOR_LINGER_FRAMES
	var elapsed: float = phase_progress * impact_frames
	if phase == "linger":
		elapsed = impact_frames + phase_progress * linger_frames
	var state: Dictionary = base_state.duplicate(true)
	state["phase"] = phase
	state["phase_progress"] = phase_progress
	state["burst_progress"] = elapsed / (impact_frames + linger_frames)
	host.sync_state(state, true)
	var burst: Sprite2D = host.get_node_or_null("ImpactBurst") as Sprite2D
	var ring: Sprite2D = host.get_node_or_null("GroundRing") as Sprite2D
	return {
		"burst_scale": burst.scale.x if burst != null else 0.0,
		"ring_scale": ring.scale.x if ring != null else 0.0,
		"burst_alpha": burst.modulate.a if burst != null else 0.0,
		"ring_alpha": ring.modulate.a if ring != null else 0.0,
	}


func _flight_context(ball_pos: Vector2, ball_vel: Vector2) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": ball_pos,
		"ball_vel": ball_vel,
		"ball_impact_boost": 1.0,
		"ball_size": 28.6,
		"width": 760.0,
		"height": 750.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"hitbox_padding": 5.0,
		"player_pos": Vector2(280.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_render_interpolation_enabled": false,
	}


func _vec(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


func _test_round_reset_contract() -> void:
	var launch := _launch_overdrive()
	var overdrive_state: Object = launch["overdrive_state"]
	var power_state: Object = launch["power_state"]
	overdrive_state.reset_round()
	power_state.reset()
	_expect(not overdrive_state.is_active(), "round reset should clear the trajectory state")
	_expect(not overdrive_state.is_partial_cutin_active(), "round reset should clear the half-cut-in state")
	_expect(not overdrive_state.needs_effect_update(), "round reset should clear the active launch-triggered meteor state")
	_expect(not power_state.is_cutin_active() and not power_state.is_freeze_active(), "half-cut-in launch must leave the shared full-screen owner clear")


func _test_renderer_and_prewarm_contract() -> void:
	var host := SkillCutinOverlayHost.new()
	_expect(SkillCutinDriveRenderer.SKILL_SMASHER_OVERDRIVE == "smasher_overdrive", "half renderer should preserve the runtime id")
	_expect(SkillCutinDriveRenderer.SMASHER_OVERDRIVE_TITLE_TEXT == "벽력유성", "half renderer should use the Korean title")
	_expect(host.has_method("draw_smasher_overdrive_cutin"), "overlay host should expose the Byeokryeok Yuseong half-cut-in draw")
	_expect(host.has_method("compute_smasher_overdrive_slide_px"), "overlay host should expose the half-cut-in slide timing")
	_expect(SkillCutinDriveRenderer.compute_smasher_overdrive_slide_px(0.0, 920.0) < -400.0, "half cut-in should enter from the left")
	_expect(is_zero_approx(SkillCutinDriveRenderer.compute_smasher_overdrive_slide_px(0.4, 920.0)), "half cut-in should stay seated through its hold")
	_expect(SkillCutinDriveRenderer.compute_smasher_overdrive_slide_px(0.9, 920.0) < -100.0, "half cut-in should exit left after the hold")
	var prewarm_steps: Array = host._build_asset_prewarm_steps("smasher")
	_expect(
		prewarm_steps.any(func(step: Variant) -> bool: return step is Dictionary and str(step.get("kind", "")) == "drive_texture" and str(step.get("path", "")) == CUTIN_PORTRAIT_PATH),
		"selected-Smasher prewarm should load the Byeokryeok Yuseong portrait through the half-cut-in cache"
	)
	var texture: Texture2D = host.call("_get_drive_texture", CUTIN_PORTRAIT_PATH) as Texture2D
	_expect(texture != null, "half-cut-in portrait should load through the shared cut-in cache")
	if texture != null:
		_expect(Vector2i(texture.get_width(), texture.get_height()) == CUTIN_PORTRAIT_SIZE, "half cut-in should remain one 1536x1024 portrait")
	var overdrive_state := SmasherOverdriveState.new()
	var meteor_prewarm_steps := 0
	while not overdrive_state.prewarm_assets_step() and meteor_prewarm_steps < 8:
		meteor_prewarm_steps += 1
	_expect(meteor_prewarm_steps < 8, "selected-Smasher prewarm should stage the immediate meteor textures and node pipeline")
	var effects_source := FileAccess.get_file_as_string("res://scripts/effects/battle_effects_update_controller.gd")
	var meteor_update_index := effects_source.find("overdrive_state.update_effects(")
	_expect(meteor_update_index >= 0, "effects update must advance the half cut-in and immediate meteor through the overdrive owner")


func _test_production_meteor_routing_contract() -> void:
	var deps_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_update_effects_character_deps_builder.gd"
	)
	_expect(
		deps_source.contains('deps["smasher_overdrive_state"]'),
		"Smasher effects dependencies should publish the overdrive state for the immediate meteor clock"
	)
	var effects_drawer_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_playfield_effects_drawer.gd"
	)
	_expect(
		effects_drawer_source.contains("func draw_smasher_overdrive_meteor_effect(")
		and effects_drawer_source.contains("overdrive_state.draw_meteor_fx("),
		"playfield effects drawer should route the active meteor snapshot into its detached host"
	)
	var scene_drawer_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_playfield_scene_drawer.gd"
	)
	_expect(
		scene_drawer_source.contains("effects_drawer.draw_smasher_overdrive_meteor_effect("),
		"production scene draw order should include the meteor route"
	)
	# 유성 예고는 볼-패스가 매 틱 몰아준다. 실동작은 위 통합 레그
	# (_drive_overdrive_flight -> BallUpdateController.update)가 증명하고, 여기서는
	# 그 한 줄이 step_motion 보다 **앞선다**는 순서만 추가로 못박는다.
	var ball_update_source := FileAccess.get_file_as_string(
		"res://scripts/ball/ball_update_controller.gd"
	)
	var overdrive_apply_index := ball_update_source.find("apply_smasher_overdrive(scene, fps_scale,")
	var step_motion_index := ball_update_source.find("motion_event_processor.step_motion(")
	_expect(
		overdrive_apply_index >= 0,
		"the ball update path must drive the overdrive trajectory with the physics tick scale"
	)
	_expect(
		step_motion_index >= 0 and overdrive_apply_index < step_motion_index,
		"the overdrive apply must run BEFORE step_motion so the break and its telegraph use this tick's geometry"
	)


func _test_manifest_import_and_audio_contract() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "Byeokryeok Yuseong cut-in manifest should parse")
	if parsed is Dictionary:
		var manifest: Dictionary = parsed
		_expect(str(manifest.get("skill_id", "")) == "smasher_overdrive", "manifest should preserve the runtime id")
		_expect(str(manifest.get("presentation", "")) == "upper_left_half_cutin_static_illustration", "manifest should record the restored static half-cut-in presentation")
		var runtime_composition: Dictionary = manifest.get("runtime_composition", {})
		_expect(not bool(runtime_composition.get("freezes_gameplay", true)), "manifest should record that the half cut-in does not freeze gameplay")
		_expect(is_equal_approx(float(runtime_composition.get("duration_seconds", 0.0)), 1.2), "manifest should record the 1.2-second half-cut-in duration")
		_expect(
			str(runtime_composition.get("meteor_trigger", "")) == "telegraphed_onto_trajectory_break",
			"manifest should record that the meteor is telegraphed onto the trajectory break, not the launch"
		)
		_expect(str(runtime_composition.get("activation_sfx", "")) == ACTIVATION_SFX_PATH, "manifest should record the dedicated activation sound")
	var import_config := ConfigFile.new()
	var import_path := "%s.import" % CUTIN_PORTRAIT_PATH
	_expect(import_config.load(import_path) == OK, "cut-in should have an import sidecar")
	_expect(int(import_config.get_value("params", "compress/mode", -1)) == 2, "half cut-in should use VRAM compression")
	_expect(bool(import_config.get_value("params", "compress/high_quality", false)), "half cut-in should use high-quality VRAM compression")
	_expect(FileAccess.file_exists(ACTIVATION_SFX_PATH), "dedicated activation sound should exist")
	for voice_path in ACTIVATION_VOICE_PATHS:
		_expect(FileAccess.file_exists(voice_path), "Byeokryeok Yuseong activation voice should exist: %s" % voice_path)
		_expect(ProjectResourceLoader.load_audio_stream(voice_path) != null, "Byeokryeok Yuseong activation voice should load: %s" % voice_path)
		var voice_import := ConfigFile.new()
		_expect(voice_import.load("%s.import" % voice_path) == OK, "Byeokryeok Yuseong activation voice should have an import sidecar: %s" % voice_path)
		_expect(not bool(voice_import.get_value("params", "loop", true)), "Byeokryeok Yuseong activation voice must remain one-shot: %s" % voice_path)

	var audio := GameAudio.new()
	var activation_player := AudioStreamPlayer.new()
	var activation_stream := AudioStreamGenerator.new()
	activation_player.stream = activation_stream
	get_root().add_child(activation_player)
	var voice_player := AudioStreamPlayer.new()
	get_root().add_child(voice_player)
	var voice_candidates: Array[AudioStream] = [
		AudioStreamGenerator.new(),
		AudioStreamGenerator.new(),
	]
	audio.set("smasher_overdrive_activation_sfx", activation_player)
	audio.set("mika_smasher_overdrive_voice_sfx", voice_player)
	audio.set("mika_smasher_overdrive_voice_streams", voice_candidates)
	var audio_owner: Object = audio.get("smasher_skill_audio")
	_expect(audio_owner.get_voice_prewarm_stream_paths().has(ACTIVATION_VOICE_PATHS[0]), "primary activation voice should be prewarmed")
	_expect(audio_owner.get_voice_prewarm_stream_paths().has(ACTIVATION_VOICE_PATHS[1]), "alternate activation voice should be prewarmed")
	audio.play_smasher_overdrive_activation()
	_expect(activation_player.stream == activation_stream, "activation playback must retain the existing thunderbolt layer")
	_expect(voice_candidates.has(voice_player.stream), "activation playback should choose one of the two authored voice takes")
	audio.set("mika_smasher_overdrive_voice_streams", [])
	audio = null
	activation_player.free()
	voice_player.free()


func _test_draw_path() -> void:
	var host := SkillCutinOverlayHost.new()
	host.call("_get_drive_texture", CUTIN_PORTRAIT_PATH)
	var launch := _launch_overdrive()
	var overdrive_state: Object = launch["overdrive_state"]
	var probe := CutinDrawProbe.new()
	probe.host = host
	probe.state = overdrive_state.cutin_state
	probe.smoke = self
	get_root().add_child(probe)
	probe.queue_redraw()
	for _frame_index in 3:
		await process_frame
	_expect(_draw_ran, "real upper-left Byeokryeok Yuseong draw path should run without errors")
	probe.queue_free()


func _test_meteor_host_draw_path() -> void:
	var host := SmasherOverdriveMeteorFxHost.new()
	get_root().add_child(host)
	await process_frame
	var base_state := {
		"active": true,
		"phase": "descent",
		"phase_progress": 0.55,
		"impact_screen_pos": Vector2(480.0, 248.0),
		"clip_position": Vector2(100.0, 40.0),
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"approach_dir": Vector2(0.72, 0.69).normalized(),
		"approach_travel": SmasherOverdriveState.METEOR_APPROACH_TRAVEL,
		"break_heading": Vector2(0.56, -0.83).normalized(),
		"serial": 7,
	}
	host.sync_state(base_state, true)
	await process_frame
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("active", false)), "meteor host should become visible for an active descent snapshot")
	_expect(bool(status.get("meteor_visible", false)) and bool(status.get("trail_emitting", false)), "descent should render the energy core and trailing particles")
	_expect(status.get("clip_position", Vector2.ZERO) == Vector2(100.0, 40.0), "meteor host should anchor its clip to the game canvas offset")
	_expect(status.get("clip_size", Vector2.ZERO) == Vector2(760.0, 750.0), "meteor host should clip to the full Godot playfield")

	base_state["phase"] = "impact"
	base_state["phase_progress"] = 0.25
	base_state["burst_progress"] = 0.0625
	host.sync_state(base_state, true)
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.get("impact_visible", false)) and bool(status.get("ring_visible", false)), "impact should swap to the burst and the mid-air shock ring")
	_expect(bool(status.get("impact_emitting", false)), "impact should emit the one-shot explosion sparks")
	# 회색 판/띠 격리: 공유 plasma PNG 를 건드리지 않고 이 호스트의 정지 폭발
	# 스프라이트에만 휘도 게이트를 태운다(강하 코어는 제외 = 격리 확인).
	_expect(
		bool(status.get("burst_luma_gated", false)) and bool(status.get("ring_luma_gated", false)),
		"the mid-air burst and shock ring must run the host-local luma gate"
	)
	_expect(
		not bool(status.get("core_luma_gated", true)),
		"the descent core must stay on the plain additive material -- the gate is scoped to the static burst"
	)

	# impact -> linger 경계 연속성. 단계 로컬 phase_progress 로 크기/알파를 굴리면
	# 이 두 프레임 사이에서 크기와 페이드가 한 번에 떨어진다(수축 + 페이드 팝).
	var boundary_impact: Dictionary = _sample_burst_frame(host, base_state, "impact", 1.0)
	await process_frame
	var boundary_linger: Dictionary = _sample_burst_frame(host, base_state, "linger", 0.0)
	await process_frame
	for key in ["burst_scale", "ring_scale", "burst_alpha", "ring_alpha"]:
		var before: float = float(boundary_impact.get(key, 0.0))
		var after: float = float(boundary_linger.get(key, 0.0))
		_expect(
			absf(after - before) <= maxf(0.02, absf(before) * 0.06),
			"%s must stay continuous across the impact->linger boundary (%.3f -> %.3f)" % [key, before, after]
		)
	host.set_active(false)
	status = host.get_debug_status()
	_expect(not bool(status.get("active", true)) and not bool(status.get("trail_emitting", true)), "single host cleanup should hide the meteor and stop particle emission")
	host.tear_down(true)
	await process_frame


# 휘도 게이트 셰이더의 캔버스 파이프라인은 실제 2D draw 에서만 컴파일된다.
# 프리웜 step 이 첫 호출에 곧바로 true 를 반환하면 "로딩 안에서 컴파일 완료"
# 계약이 없는 것이고, 컴파일 비용이 첫 시전 프레임으로 새어 나간다.
func _test_pipeline_warm_gates_loading() -> void:
	var overdrive_state := SmasherOverdriveState.new()
	var host_parent := Node2D.new()
	get_root().add_child(host_parent)
	await process_frame
	_expect(
		not overdrive_state.prewarm_runtime_nodes_step(host_parent),
		"the runtime-node prewarm must HOLD loading until the warm draw is actually rendered"
	)
	var meteor_host: Node = overdrive_state.get_meteor_fx_host_for_tests()
	_expect(meteor_host != null, "the warm step should have created the meteor FX host")
	if meteor_host != null:
		_expect(
			meteor_host.visible,
			"the warm draw must be submitted inside the visible canvas, not culled off-viewport"
		)
		var warm_rect := Rect2(meteor_host.position, meteor_host.size)
		_expect(
			warm_rect.position.x >= 0.0 and warm_rect.position.y >= 0.0 and warm_rect.size.x > 0.0,
			"the warm rect must sit inside the viewport (got %s)" % str(warm_rect)
		)
	var completed := false
	var frames_before := Engine.get_frames_drawn()
	for _frame_index in 8:
		await process_frame
		if overdrive_state.prewarm_runtime_nodes_step(host_parent):
			completed = true
			break
	print("[R9PipelineWarm] display=%s rendered_frames=%d status=%s" % [DisplayServer.get_name(), Engine.get_frames_drawn() - frames_before, overdrive_state.get_meteor_pipeline_warm_status()])
	if DisplayServer.get_name() == "headless":
		_expect(Engine.get_frames_drawn() == frames_before, "headless must not claim a rendered pipeline frame")
		_expect(not completed and overdrive_state.get_meteor_pipeline_warm_status() == "pending", "a headless warm must remain pending until the explicit timeout leg")
		if meteor_host != null:
			_expect(meteor_host.visible, "a pending headless warm must retain its submitted probe")
		host_parent.queue_free()
		await process_frame
		return
	# The four rendered-completion assertions remain mandatory in the Vulkan
	# runner; headless process frames cannot stand in for an actual GPU draw.
	_expect(completed, "the warm step must finish once a frame has actually been drawn")
	_expect(
		str(overdrive_state.get_meteor_pipeline_warm_status()) == "complete",
		"a rendered warm must report complete (got '%s')" % str(overdrive_state.get_meteor_pipeline_warm_status())
	)
	if meteor_host != null:
		_expect(not meteor_host.visible, "the warm draw must hide itself once the pipeline is compiled")
	_expect(
		overdrive_state.prewarm_runtime_nodes_step(host_parent),
		"a completed warm must stay completed instead of re-holding loading"
	)
	host_parent.queue_free()
	await process_frame


# ⚠️폴 상한은 무한 대기 방지용 fail-open 이지 성공이 아니다. 프레임을 한 번도
# 양보하지 않고 상한까지 호출하면 로딩은 풀리되 **complete 로 승격되면 안 된다** —
# 그렇지 않으면 draw 가 나간 적 없는데 "첫 시전 무컴파일"의 근거로 쓰이게 된다.
func _test_pipeline_warm_timeout_is_not_success() -> void:
	var overdrive_state := SmasherOverdriveState.new()
	var host_parent := Node2D.new()
	get_root().add_child(host_parent)
	await process_frame
	var released := false
	var polls := 0
	# 이 루프 안에서는 절대 await 하지 않는다 — 프레임이 그려지면 정상 완료 경로가
	# 열려 이 레그가 무의미해진다.
	while polls < SmasherOverdriveMeteorPresentation.PIPELINE_WARM_MAX_POLLS + 8:
		polls += 1
		if overdrive_state.prewarm_runtime_nodes_step(host_parent):
			released = true
			break
	_expect(released, "the warm step must fail open instead of hanging a frame-starved loader")
	_expect(
		str(overdrive_state.get_meteor_pipeline_warm_status()) == "timed_out",
		"a warm that never rendered must record timed_out, NOT complete (got '%s')"
			% str(overdrive_state.get_meteor_pipeline_warm_status())
	)
	var meteor_host: Node = overdrive_state.get_meteor_fx_host_for_tests()
	if meteor_host != null:
		_expect(not meteor_host.visible, "a timed-out warm must still hide its probe sprites")
	host_parent.queue_free()
	await process_frame


func _launch_overdrive(extra_context: Dictionary = {}) -> Dictionary:
	var overdrive_state := SmasherOverdriveState.new()
	var power_state := SmasherPowerSmashState.new()
	var audio := FakeAudio.new()
	var launch_context := {
		"ball_active": true,
		"special_gauge": 300.0,
		"current_msec": 1000,
	}
	launch_context.merge(extra_context, true)
	var result: Dictionary = overdrive_state.try_launch_on_player_hit(
		Vector2(5.0, -10.0),
		launch_context,
		_build_deps(power_state, audio)
	)
	_expect(bool(result.get("launched", false)), "test setup should launch Smasher Overdrive")
	return {"overdrive_state": overdrive_state, "power_state": power_state, "audio": audio}


func _build_deps(power_state: Object, audio: Object) -> Dictionary:
	return {
		"input_reader": FakeInputReader.new(),
		"skill_config": FakeSkillConfig.new(),
		"skill_state": FakeSkillState.new(),
		"power_state": power_state,
		"audio": audio,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
