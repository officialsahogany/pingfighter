extends SceneTree

const YanguiHoechunRuntime := preload("res://scripts/items/mythic_item_yangui_hoechun_runtime.gd")
const YanguiHoechunFieldRenderer := preload("res://scripts/items/mythic_item_yangui_hoechun_field_renderer.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const BallRoundController := preload("res://scripts/ball/ball_round_controller.gd")
const MatchRoundRestartController := preload("res://scripts/core/match_round_restart_controller.gd")
const MatchScoreEventController := preload("res://scripts/core/match_score_event_controller.gd")

const STEP_SEC := 1.0 / 120.0
const FIELD_WIDTH := 760.0
const PADDLE_CENTER_Y := 715.0
const FOCUSED_TEST_PATH := "res://tests/yangui_hoechun_wave_contract_smoke.gd"
const REVERSE_DIRECTION_FIXTURE_ENV := "FEEDBACK13_B7_REVERSE_WAVE_DIRECTION_FIXTURE"
const DISABLE_PXFRAME_SWEEP_FIXTURE_ENV := (
	"FEEDBACK17_Z3_DISABLE_PXFRAME_SWEEP_FIXTURE"
)

var _failed := false


class FakeAudioRouter:
	var reflect_count := 0

	func play_yangui_hoechun_reflect_audio(_runtime: Object, _registry: Object, _speed: float) -> void:
		reflect_count += 1


class FakeRuntime:
	var audio_router := FakeAudioRouter.new()

	func _safe_owner_get(owner: Object, property_name: String, fallback: Variant) -> Variant:
		var value: Variant = owner.get(property_name)
		return fallback if value == null else value

	func _get_vector2(value: Variant) -> Vector2:
		return value if value is Vector2 else Vector2.ZERO


class FakeOwner:
	var ball_active := false
	var ball_pos := Vector2.ZERO
	var ball_vel := Vector2.ZERO
	var ball_radius := 14.3
	var ball_size := 28.6


class FakeRegistry:
	pass


class FakeMythicLifecycle:
	var yangui_hoechun_runtime: Object = YanguiHoechunRuntime.new()
	var cancel_score := false

	func reset_round(_registry: Object = null) -> void:
		yangui_hoechun_runtime.clear_runtime()

	func try_trigger_foul_whistle(_loss_type: String, _deps: Dictionary) -> bool:
		return cancel_score


class FakeScoreState:
	func score_for(scoring_side: String) -> Dictionary:
		return {
			"player_score": 1 if scoring_side == "player" else 0,
			"boss_score": 1 if scoring_side == "boss" else 0,
			"match_finished": false,
			"next_player_serves": scoring_side == "boss",
			"win_goal": 7,
			"deuce_mode": false,
			"deuce_goal": 9,
		}

	func would_score_finish(_scoring_side: String) -> bool:
		return false

	func get_snapshot() -> Dictionary:
		return {"deuce_mode": false, "player_score": 0, "boss_score": 0}


class FakeYanguiFieldRenderer:
	var draw_calls := 0

	func draw_effect(_canvas: CanvasItem, _shake_offset: Vector2, context: Dictionary) -> void:
		if bool(context.get("visible", false)):
			draw_calls += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var direction_results := _seal_outward_direction()
	var reach_results := _seal_wall_reach_and_speed()
	var array_results := _seal_multi_wave_and_capacity()
	var reflect_results := _seal_persistent_reflection_and_sweep()
	var dissipation_results := _seal_monotonic_dissipation()
	var fade_results := _seal_fading_side_still_reflects()
	var hitbox_results := _seal_body_hitbox_matches_art()
	var wriggle_results := _seal_wall_hold_wriggle()
	_seal_backstop()
	var lifecycle_results := _seal_lifecycle_routes()
	var draw_results := _seal_draw_wiring_and_lists()
	var edge_results := _seal_edge_origins_no_overlap()
	if _failed:
		push_error("yangui_hoechun_wave_contract_smoke: failed")
		quit(1)
		return
	print("[YanguiDirectionSeal] left_vx=%.3f right_vx=%.3f divergence=%.3f->%.3f outward=true" % [
		float(direction_results["left_velocity_x"]),
		float(direction_results["right_velocity_x"]),
		float(direction_results["before_divergence"]),
		float(direction_results["after_divergence"]),
	])
	print("[YanguiWaveReachSeal] center=%.3fs left_corner=%.3fs right_corner=%.3fs fronts=0/760" % [
		float(reach_results["center"]),
		float(reach_results["left_corner"]),
		float(reach_results["right_corner"]),
	])
	print("[YanguiWaveSpeedSeal] px_sec=%.3f phase_rad_sec=%.3f" % [
		float(reach_results["speed"]),
		float(reach_results["phase_speed"]),
	])
	print("[YanguiWaveArraySeal] active_cap=3 retained_fading=%d records_after_fade=%d no_teleport=true" % [
		int(array_results["retained_fading"]),
		int(array_results["records_after_fade"]),
	])
	print("[YanguiWaveReflectSeal] reflections_per_wave=%d persistent=true terminated_by=%s moving_ticks=%d/%d speed=%.1f/%.1f" % [
		int(reflect_results["reflections"]),
		str(reflect_results["terminated_by"]),
		int(reflect_results["base_ticks"]),
		int(reflect_results["fast_ticks"]),
		float(reflect_results["base_speed"]),
		float(reflect_results["fast_speed"]),
	])
	print("[YanguiDissipationSeal] before=%.3f after_retrigger=%.3f monotonic=true" % [
		float(dissipation_results["before"]),
		float(dissipation_results["after"]),
	])
	print("[YanguiFadeReflectSeal] wall_fading_alpha=%.3f wall_fade_reflected=true cap_fading_alpha=%.3f cap_fade_reflected=true finished_reflected=false" % [
		float(fade_results["wall_alpha"]),
		float(fade_results["cap_alpha"]),
	])
	print("[YanguiWallWriggleSeal] hold_sec=%.2f bumps=%d max_recoil=%.1f max_bulge=%.3f hold_alpha=%.3f hold_reflected=true then=wall_fade finished_at=%.2f" % [
		float(wriggle_results["hold_sec"]),
		int(wriggle_results["bumps"]),
		float(wriggle_results["max_recoil"]),
		float(wriggle_results["max_bulge"]),
		float(wriggle_results["hold_alpha"]),
		float(wriggle_results["finished_at"]),
	])
	print("[YanguiBodyHitboxSeal] body_px=%.1f renderer_body_px=%.1f top=%.1f/%.1f bottom=%.1f/%.1f mid_body=hit tail_behind=pass above_art=pass paddle_center=pass" % [
		float(hitbox_results["body_px"]),
		float(hitbox_results["renderer_body_px"]),
		float(hitbox_results["top"]),
		float(hitbox_results["art_top"]),
		float(hitbox_results["bottom"]),
		float(hitbox_results["art_bottom"]),
	])
	print("[YanguiWaveLifecycleSeal] score=%d serve=%d restart=%d reset=%d cancel=%d" % [
		int(lifecycle_results["score"]),
		int(lifecycle_results["serve"]),
		int(lifecycle_results["restart"]),
		int(lifecycle_results["reset"]),
		int(lifecycle_results["cancel"]),
	])
	print("[YanguiDrawWiringSeal] renderer_calls=%d visibility=%s ci_pre_push=lockstep" % [
		int(draw_results["renderer_calls"]),
		str(draw_results["visibility"]),
	])
	print("[YanguiEdgeOriginSeal] left_origin=%.1f right_origin=%.1f gap=%.1f no_overlap=true" % [
		float(edge_results["left_origin_x"]),
		float(edge_results["right_origin_x"]),
		float(edge_results["gap"]),
	])
	print("yangui_hoechun_wave_contract_smoke: ok")
	quit(0)


func _seal_outward_direction() -> Dictionary:
	var runtime: Object = YanguiHoechunRuntime.new()
	if OS.has_environment(REVERSE_DIRECTION_FIXTURE_ENV):
		runtime.set_test_wave_direction_multiplier(-1.0)
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	_start_wave(runtime, Vector2(380.0, PADDLE_CENTER_Y))
	var before := _single_wave(runtime)
	_advance(runtime, fake_runtime, owner, registry, 0.5)
	var after := _single_wave(runtime)
	var left_delta := float(after["left_front_x"]) - float(before["left_front_x"])
	var right_delta := float(after["right_front_x"]) - float(before["right_front_x"])
	var left_velocity_x := left_delta / 0.5
	var right_velocity_x := right_delta / 0.5
	var before_divergence := float(before["right_front_x"]) - float(before["left_front_x"])
	var after_divergence := float(after["right_front_x"]) - float(after["left_front_x"])
	_expect(left_velocity_x < -0.001, "left Yangui wave x velocity must point outward")
	_expect(right_velocity_x > 0.001, "right Yangui wave x velocity must point outward")
	_expect(after_divergence > before_divergence, "paired Yangui wave divergence must grow after emission")
	return {
		"left_velocity_x": left_velocity_x,
		"right_velocity_x": right_velocity_x,
		"before_divergence": before_divergence,
		"after_divergence": after_divergence,
	}


func _seal_wall_reach_and_speed() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var center_result := _run_until_both_walls(380.0, fake_runtime, owner, registry)
	var left_result := _run_until_both_walls(77.5, fake_runtime, owner, registry)
	var right_result := _run_until_both_walls(682.5, fake_runtime, owner, registry)
	_expect(_within(float(center_result["completed_sec"]), 2.80, 2.95), "center wave should reach both walls in about 2.9s")
	_expect(_within(float(left_result["completed_sec"]), 5.10, 5.30), "left-corner wave should reach the far wall in about 5.2s")
	_expect(_within(float(right_result["completed_sec"]), 5.10, 5.30), "right-corner wave should reach the far wall in about 5.2s")

	var speed_runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(speed_runtime, Vector2(380.0, PADDLE_CENTER_Y))
	_advance(speed_runtime, fake_runtime, owner, registry, 1.0)
	var before := _single_wave(speed_runtime)
	_advance(speed_runtime, fake_runtime, owner, registry, 0.5)
	var after := _single_wave(speed_runtime)
	var measured_speed := (float(after["right_front_x"]) - float(before["right_front_x"])) / 0.5
	var measured_phase_speed := _phase_delta(float(before["phase"]), float(after["phase"])) / 0.5
	_expect(absf(measured_speed - 130.0) <= 0.05, "running wave speed should be 130 px/s")
	_expect(absf(measured_phase_speed - 2.38) <= 0.005, "ripple phase should also be slowed by 30%")
	_expect(float(before["right_alpha"]) >= 0.999 and float(after["right_alpha"]) >= 0.999, "traveling waves should not fade before wall contact")
	return {
		"center": center_result["completed_sec"],
		"left_corner": left_result["completed_sec"],
		"right_corner": right_result["completed_sec"],
		"speed": measured_speed,
		"phase_speed": measured_phase_speed,
	}


func _run_until_both_walls(
	origin_x: float,
	fake_runtime: FakeRuntime,
	owner: FakeOwner,
	registry: FakeRegistry
) -> Dictionary:
	var runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(runtime, Vector2(origin_x, PADDLE_CENTER_Y))
	var elapsed := 0.0
	var left_reached := false
	var right_reached := false
	var completed_sec := -1.0
	while runtime.has_visible_effects() and elapsed < 9.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		var contexts: Array[Dictionary] = runtime.get_debug_wave_contexts()
		if contexts.is_empty():
			continue
		var context: Dictionary = contexts[0]
		if bool(context["left_reached_wall"]):
			left_reached = true
			_expect(float(context["left_front_x"]) <= 0.001, "left branch must touch x<=0 before termination")
		if bool(context["right_reached_wall"]):
			right_reached = true
			_expect(float(context["right_front_x"]) >= FIELD_WIDTH - 0.001, "right branch must touch x>=760 before termination")
		if left_reached and right_reached and completed_sec < 0.0:
			completed_sec = elapsed
	_expect(left_reached and right_reached, "both branches must reach their own wall")
	_expect(completed_sec > 0.0, "wall completion time should be recorded")
	_expect(not runtime.has_visible_effects(), "wall hold + dissipation should finish instead of leaving a timed ghost")
	_expect(
		elapsed >= completed_sec + float(runtime.WALL_HOLD_DURATION_SEC) - 0.05,
		"the far side must stay at its wall for the hold duration before fading"
	)
	return {"completed_sec": completed_sec}


func _seal_multi_wave_and_capacity() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(runtime, Vector2(260.0, PADDLE_CENTER_Y))
	_advance(runtime, fake_runtime, owner, registry, 0.8)
	var first_before := _single_wave(runtime)
	_start_wave(runtime, Vector2(420.0, PADDLE_CENTER_Y))
	var first_after := _context_for_id(runtime, int(first_before["wave_id"]))
	_expect(_as_vector2(first_after["origin"]).is_equal_approx(_as_vector2(first_before["origin"])), "retrigger must not teleport the existing wave origin")
	_expect(is_equal_approx(float(first_after["right_front_x"]), float(first_before["right_front_x"])), "retrigger must not rewind existing wave travel")

	runtime.clear_runtime()
	for origin_x in [180.0, 280.0, 380.0, 480.0, 580.0]:
		_start_wave(runtime, Vector2(origin_x, PADDLE_CENTER_Y))
	_expect(runtime.get_active_wave_count() == 3, "wave gameplay capacity should be capped at three")
	var contexts: Array[Dictionary] = runtime.get_debug_wave_contexts()
	_expect(contexts.size() == 5, "capacity eviction should retain every in-progress visual dissipation tail")
	var oldest: Dictionary = contexts[0]
	var second_oldest: Dictionary = contexts[1]
	_expect(bool(oldest["retired_by_cap"]), "oldest wave should enter capacity dissipation")
	_expect(bool(second_oldest["retired_by_cap"]), "second-oldest wave should also remain while capacity-dissipating")
	_expect(_as_vector2(oldest["origin"]).is_equal_approx(Vector2(180.0, PADDLE_CENTER_Y)), "capacity eviction must preserve the oldest origin while dissipating")
	_advance(runtime, fake_runtime, owner, registry, 0.2)
	oldest = _context_for_id(runtime, int(oldest["wave_id"]))
	second_oldest = _context_for_id(runtime, int(second_oldest["wave_id"]))
	_expect(_within(float(oldest["alpha"]), 0.45, 0.55), "capacity-evicted wave should fade instead of hard-resetting")
	_expect(_within(float(second_oldest["alpha"]), 0.45, 0.55), "every capacity tail should complete the same visible fade")
	_advance(runtime, fake_runtime, owner, registry, 0.21)
	contexts = runtime.get_debug_wave_contexts()
	_expect(contexts.size() == 3, "capacity tails should be removed only after their fade finishes")
	return {"retained_fading": 2, "records_after_fade": contexts.size()}


# 반사는 기파를 소모하지 않는다 (사용자 결정 2026-09-13): 같은 기파가 다시
# 내려오는 공을 몇 번이든 되튕기고, 종료는 벽 도달·용량·백스톱만이 소유한다.
func _seal_persistent_reflection_and_sweep() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	if OS.has_environment(DISABLE_PXFRAME_SWEEP_FIXTURE_ENV):
		runtime.set_test_ball_segment_prediction_enabled(false)
	_start_wave(runtime, Vector2(380.0, PADDLE_CENTER_Y))
	_advance(runtime, fake_runtime, owner, registry, 1.0)
	_start_wave(runtime, Vector2(430.0, PADDLE_CENTER_Y))
	var contexts: Array[Dictionary] = runtime.get_debug_wave_contexts()
	var first_id := int(contexts[0]["wave_id"])
	var second_id := int(contexts[1]["wave_id"])
	owner.ball_active = true
	owner.ball_pos = Vector2(float(contexts[0]["left_front_x"]), 680.0)
	owner.ball_vel = Vector2(500.0, 900.0)
	var first_speed := owner.ball_vel.length()
	_advance(runtime, fake_runtime, owner, registry, 0.001)
	_expect(owner.ball_vel.y < 0.0, "first wave should reflect a descending ball upward")
	_expect(is_equal_approx(owner.ball_vel.length(), first_speed), "reflection must preserve ball speed")
	_expect(fake_runtime.audio_router.reflect_count == 1, "one descent should reflect exactly once")
	var first_context := _context_for_id(runtime, first_id)
	var second_context := _context_for_id(runtime, second_id)
	_expect(int(first_context["reflect_count"]) == 1, "reflecting wave should count its own reflection")
	_expect(int(second_context["reflect_count"]) == 0, "one wave reflection must not be credited to sibling waves")
	_expect(
		str(first_context["left_state"]) == "traveling" and str(first_context["right_state"]) == "traveling",
		"reflection must not dissipate either side of the reflecting wave"
	)
	_expect(is_equal_approx(float(first_context["alpha"]), 1.0), "reflecting wave must keep full alpha")
	# 상승 중인 공은 판정에 들지 않는다: 같은 프레임열에서 연속 재반사 없음.
	_advance(runtime, fake_runtime, owner, registry, 0.01)
	_expect(fake_runtime.audio_router.reflect_count == 1, "an ascending ball must not be re-reflected by the same wave")
	# 같은 공이 다시 내려오면 같은 기파가 다시 되튕긴다 (지속 반사).
	_advance(runtime, fake_runtime, owner, registry, 0.5)
	first_context = _context_for_id(runtime, first_id)
	owner.ball_pos = Vector2(float(first_context.get("left_front_x", 0.0)), 680.0)
	owner.ball_vel = Vector2(-300.0, 900.0)
	_advance(runtime, fake_runtime, owner, registry, 0.001)
	_expect(owner.ball_vel.y < 0.0, "a second descent onto the same traveling wave should reflect again")
	_expect(fake_runtime.audio_router.reflect_count == 2, "persistent wave should reflect a second descent")
	first_context = _context_for_id(runtime, first_id)
	var reflections := int(first_context["reflect_count"])
	_expect(reflections == 2, "reflect_count should follow every reflection on the same wave")
	_expect(str(first_context["left_state"]) == "traveling", "second reflection must still not dissipate the wave")
	# 종료는 벽이 소유한다: 반사 후에도 벽 도달 → 벽 머무름 → 벽 사유 소멸.
	var terminated_by := ""
	var elapsed := 0.0
	while elapsed < 6.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		first_context = _context_for_id(runtime, first_id)
		if first_context.is_empty():
			break
		if bool(first_context["left_reached_wall"]) and bool(first_context["right_reached_wall"]):
			_expect(
				str(first_context["left_state"]) == "wall_hold" and str(first_context["right_state"]) == "wall_hold",
				"both sides must hold at their walls after reflections instead of fading immediately"
			)
			break
	_expect(not first_context.is_empty(), "wave must still exist when both sides reach their walls")
	_advance(runtime, fake_runtime, owner, registry, float(runtime.WALL_HOLD_DURATION_SEC) + STEP_SEC)
	first_context = _context_for_id(runtime, first_id)
	if not first_context.is_empty():
		terminated_by = str(first_context.get("left_dissipate_reason", ""))
		_expect(str(first_context.get("right_dissipate_reason", "")) == "wall", "right side must terminate by wall after reflections")
	_expect(terminated_by == "wall", "a reflected wave must terminate only by reaching the wall")
	_advance(runtime, fake_runtime, owner, registry, 0.30)
	_expect(_context_for_id(runtime, first_id).is_empty(), "wall-terminated wave should finish its 0.25s fade")

	var base_sweep := _run_moving_ball_sweep(4.0)
	var fast_sweep := _run_moving_ball_sweep(190.0)
	_expect(bool(base_sweep["reflected"]), "moving descending ball should cross and reflect from the traveling wave")
	_expect(bool(fast_sweep["reflected"]), "high-speed frame-unit ball must not tunnel through the traveling wave")
	_expect(int(base_sweep["ticks"]) >= 2, "normal-speed fixture must advance across multiple production-order ticks")
	_expect(int(fast_sweep["ticks"]) == 1, "high-speed fixture must reflect on the predictive pre-ball tick")
	return {
		"reflections": reflections,
		"terminated_by": terminated_by,
		"base_ticks": base_sweep["ticks"],
		"fast_ticks": fast_sweep["ticks"],
		"base_speed": base_sweep["speed"],
		"fast_speed": fast_sweep["speed"],
	}


func _run_moving_ball_sweep(vertical_speed_px_frame: float) -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	if OS.has_environment(DISABLE_PXFRAME_SWEEP_FIXTURE_ENV):
		runtime.set_test_ball_segment_prediction_enabled(false)
	_start_wave(runtime, Vector2(380.0, PADDLE_CENTER_Y))
	_advance(runtime, fake_runtime, owner, registry, 1.0)
	var context := _single_wave(runtime)
	owner.ball_active = true
	# 판정 상단은 그림 상단(origin.y-58)에 붙어 있다. 30틱 안에 닿도록 600 에서
	# 떨어뜨린다: 4px/frame(2px/틱)이면 ~22틱, 190px/frame 이면 1틱.
	owner.ball_pos = Vector2(float(context["right_front_x"]), 600.0)
	owner.ball_vel = Vector2(2.0, vertical_speed_px_frame)
	var initial_speed := owner.ball_vel.length()
	var ticks := 0
	while owner.ball_vel.y > 0.0 and owner.ball_pos.y < 770.0 and ticks < 30:
		# Match BattleFrameFlowController: mythic update precedes the real ball
		# step, whose stored velocity unit is px per 60 Hz frame.
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		ticks += 1
		if owner.ball_vel.y > 0.0:
			owner.ball_pos += owner.ball_vel * STEP_SEC * 60.0
	_expect(is_equal_approx(owner.ball_vel.length(), initial_speed), "moving sweep reflection must preserve velocity magnitude")
	_expect(fake_runtime.audio_router.reflect_count == 1, "moving sweep should reflect exactly once per descent")
	return {
		"reflected": owner.ball_vel.y < 0.0,
		"ticks": ticks,
		"speed": initial_speed,
	}


func _seal_monotonic_dissipation() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(runtime, Vector2(77.5, PADDLE_CENTER_Y))
	var elapsed := 0.0
	var context := _single_wave(runtime)
	while str(context["left_state"]) != "wall_hold" and elapsed < 1.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		context = _single_wave(runtime)
	_advance(runtime, fake_runtime, owner, registry, float(runtime.WALL_HOLD_DURATION_SEC) + 0.001)
	_advance(runtime, fake_runtime, owner, registry, 0.10)
	context = _single_wave(runtime)
	var before := float(context["left_alpha"])
	owner.ball_active = true
	owner.ball_pos = Vector2(float(context["right_front_x"]), 680.0)
	owner.ball_vel = Vector2(0.0, 900.0)
	_advance(runtime, fake_runtime, owner, registry, 0.001)
	context = _single_wave(runtime)
	var after := float(context["left_alpha"])
	_expect(int(context["reflect_count"]) == 1, "opposite traveling side should reflect without consuming the wave")
	_expect(str(context["right_state"]) == "traveling", "reflecting side must keep traveling toward its wall")
	_expect(after <= before + 0.002, "a reflection must not reset an already wall-fading side back to alpha one")
	return {"before": before, "after": after}


# 보이는 동안은 맞는다 (사용자 결정 2026-09-13): 벽·용량 페이드 중인 쪽도
# 하강 공을 반사하고, 알파 0(finished)이 된 뒤에만 공이 통과한다.
func _seal_fading_side_still_reflects() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(runtime, Vector2(77.5, PADDLE_CENTER_Y))
	var elapsed := 0.0
	var context := _single_wave(runtime)
	while str(context["left_state"]) != "wall_hold" and elapsed < 1.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		context = _single_wave(runtime)
	_advance(runtime, fake_runtime, owner, registry, float(runtime.WALL_HOLD_DURATION_SEC) + 0.001)
	_advance(runtime, fake_runtime, owner, registry, 0.10)
	context = _single_wave(runtime)
	var wall_alpha := float(context["left_alpha"])
	_expect(str(context["left_state"]) == "dissipating" and wall_alpha > 0.3 and wall_alpha < 0.9, "fixture must sample the wall fade mid-way")
	owner.ball_active = true
	owner.ball_pos = Vector2(float(context["left_front_x"]) + 10.0, 680.0)
	owner.ball_vel = Vector2(-200.0, 900.0)
	_advance(runtime, fake_runtime, owner, registry, 0.001)
	_expect(owner.ball_vel.y < 0.0, "a wall-fading side must still reflect a descending ball while visible")
	_expect(fake_runtime.audio_router.reflect_count == 1, "wall-fade reflection should play the reflect cue once")
	context = _single_wave(runtime)
	_expect(str(context["left_state"]) == "dissipating", "reflecting during the fade must not revive or finish the side")
	_expect(float(context["left_alpha"]) <= wall_alpha + 0.002, "reflecting during the fade must not reset alpha upward")
	_advance(runtime, fake_runtime, owner, registry, 0.30)
	context = _single_wave(runtime)
	_expect(str(context["left_state"]) == "finished", "wall fade should finish within 0.25s after the sample")
	owner.ball_pos = Vector2(10.0, 680.0)
	owner.ball_vel = Vector2(-200.0, 900.0)
	_advance(runtime, fake_runtime, owner, registry, 0.001)
	_expect(owner.ball_vel.y > 0.0, "a finished (alpha zero) side must let the ball pass")
	_expect(fake_runtime.audio_router.reflect_count == 1, "finished side must not play a reflect cue")

	# 용량 퇴출 페이드도 같은 규칙: 보이는 동안은 맞는다.
	var cap_runtime: Object = YanguiHoechunRuntime.new()
	var cap_audio := FakeRuntime.new()
	var cap_owner := FakeOwner.new()
	for origin_x in [180.0, 300.0, 420.0]:
		_start_wave(cap_runtime, Vector2(origin_x, PADDLE_CENTER_Y))
		_advance(cap_runtime, cap_audio, cap_owner, registry, 0.30)
	_start_wave(cap_runtime, Vector2(540.0, PADDLE_CENTER_Y))
	_advance(cap_runtime, cap_audio, cap_owner, registry, 0.15)
	var oldest := _context_for_id(cap_runtime, 1)
	var cap_alpha := float(oldest["left_alpha"])
	_expect(bool(oldest["retired_by_cap"]) and str(oldest["left_state"]) == "dissipating" and cap_alpha > 0.3, "fixture must sample the capacity fade mid-way")
	cap_owner.ball_active = true
	cap_owner.ball_pos = Vector2(float(oldest["left_front_x"]), 680.0)
	cap_owner.ball_vel = Vector2(0.0, 900.0)
	_advance(cap_runtime, cap_audio, cap_owner, registry, 0.001)
	_expect(cap_owner.ball_vel.y < 0.0, "a capacity-fading side must still reflect while visible")
	_expect(cap_audio.audio_router.reflect_count == 1, "capacity-fade reflection should play the reflect cue once")
	return {"wall_alpha": wall_alpha, "cap_alpha": cap_alpha}


# 판정 상자 = 그림 (사용자 지적 2026-09-13 "타격범위가 그림보다 좁다").
# 런타임 상수를 렌더러 pipeline status 에서 계산한 알파 몸통 치수와 대조하고,
# 몸통 중간은 맞고 꼬리 뒤·그림 위·패들 중앙(원점 안쪽)은 통과함을 관측한다.
func _seal_body_hitbox_matches_art() -> Dictionary:
	var renderer: Object = YanguiHoechunFieldRenderer.new()
	var status: Dictionary = renderer.get_pipeline_status()
	var source_rect: Rect2 = status.get("source_rect", Rect2())
	var content_rect: Rect2 = status.get("alpha_content_rect", Rect2())
	var anchor: Vector2 = status.get("front_anchor_uv", Vector2.ZERO)
	var draw_length := float(status.get("reference_draw_length", 0.0))
	var half_height := float(status.get("reference_half_height", 0.0))
	_expect(source_rect.size.x > 0.0 and draw_length > 0.0, "renderer pipeline status must expose the sheet geometry")
	var renderer_body_px := draw_length * (anchor.x - content_rect.position.x / source_rect.size.x)
	var draw_height := draw_length * source_rect.size.y / source_rect.size.x
	var baseline_offset := half_height * 0.20
	var sheet_top_offset := baseline_offset + draw_height * anchor.y
	var art_top := sheet_top_offset - draw_height * (content_rect.position.y / source_rect.size.y)
	var art_bottom := draw_height * (content_rect.end.y / source_rect.size.y) - sheet_top_offset
	var runtime: Object = YanguiHoechunRuntime.new()
	var body_px := float(runtime.WAVE_BODY_LENGTH_PX)
	var top := float(runtime.WAVE_HITBOX_TOP_OFFSET)
	var bottom := float(runtime.WAVE_HITBOX_BOTTOM_OFFSET)
	_expect(absf(body_px - renderer_body_px) <= 1.0, "runtime body hitbox length must match the renderer's visible alpha body within 1px")
	_expect(top >= art_top and top <= art_top + 8.0, "hitbox top must hug the art top (0..8px pad)")
	_expect(bottom >= art_bottom and bottom <= art_bottom + 8.0, "hitbox bottom must hug the art bottom (0..8px pad)")

	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	runtime.call("_start_wave", Vector2(380.0, PADDLE_CENTER_Y), 77.5)
	_advance(runtime, fake_runtime, owner, registry, 2.5)
	var context := _single_wave(runtime)
	var right_front := float(context["right_front_x"])
	var right_origin := float(context["right_origin_x"])
	_expect(right_front - right_origin > body_px + 20.0, "fixture must extend the body fully before probing it")
	owner.ball_active = true
	# 몸통 중간: 팁에서 150px 뒤. 옛 ±20 팁 판정으로는 절대 맞지 않던 자리.
	owner.ball_pos = Vector2(right_front - 150.0, PADDLE_CENTER_Y - 40.0)
	owner.ball_vel = Vector2(0.0, 12.0)
	_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
	_expect(owner.ball_vel.y < 0.0, "a ball descending onto the middle of the drawn body must reflect")
	_expect(fake_runtime.audio_router.reflect_count == 1, "mid-body reflection should play one cue")
	# 꼬리 뒤: 보이는 몸통 끝보다 30px 더 뒤 (+ 공 반지름).
	owner.ball_pos = Vector2(right_front - body_px - owner.ball_radius - 30.0, PADDLE_CENTER_Y - 40.0)
	owner.ball_vel = Vector2(0.0, 12.0)
	_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
	_expect(owner.ball_vel.y > 0.0, "a ball behind the visible tail must pass")
	# 그림 위: 판정 상단보다 20px 위, 한 스텝에 상단을 넘지 않는 속도.
	owner.ball_pos = Vector2(right_front - 150.0, PADDLE_CENTER_Y - top - owner.ball_radius - 20.0)
	owner.ball_vel = Vector2(0.0, 6.0)
	_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
	_expect(owner.ball_vel.y > 0.0, "a ball above the drawn body must pass until it reaches the art")
	_expect(fake_runtime.audio_router.reflect_count == 1, "misses must not play reflect cues")
	# 패들 중앙(양쪽 원점 안쪽): 어린 기파에서도 통과.
	var young: Object = YanguiHoechunRuntime.new()
	var young_audio := FakeRuntime.new()
	var young_owner := FakeOwner.new()
	young.call("_start_wave", Vector2(380.0, PADDLE_CENTER_Y), 77.5)
	_advance(young, young_audio, young_owner, registry, 0.5)
	young_owner.ball_active = true
	young_owner.ball_pos = Vector2(380.0, PADDLE_CENTER_Y - 40.0)
	young_owner.ball_vel = Vector2(0.0, 12.0)
	_advance(young, young_audio, young_owner, registry, STEP_SEC)
	_expect(young_owner.ball_vel.y > 0.0, "the paddle center between both origins must never be inside a body hitbox")
	var young_context := _single_wave(young)
	young_owner.ball_pos = Vector2(float(young_context["right_origin_x"]) + 30.0, PADDLE_CENTER_Y - 40.0)
	young_owner.ball_vel = Vector2(0.0, 12.0)
	_advance(young, young_audio, young_owner, registry, STEP_SEC)
	_expect(young_owner.ball_vel.y < 0.0, "a young wave's short cropped body must still reflect inside its visible span")
	return {
		"body_px": body_px,
		"renderer_body_px": renderer_body_px,
		"top": top,
		"art_top": art_top,
		"bottom": bottom,
		"art_bottom": art_bottom,
	}


# 벽에 닿으면 2초 머물며 꿈틀거리고(감쇠 되튐 4번) 그 뒤 벽 사유로 0.25초
# 소멸한다 (사용자 결정 2026-09-13). 머무는 동안 알파 1, 판정 살아 있음.
func _seal_wall_hold_wriggle() -> Dictionary:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	_start_wave(runtime, Vector2(77.5, PADDLE_CENTER_Y))
	var elapsed := 0.0
	var context := _single_wave(runtime)
	while str(context["left_state"]) != "wall_hold" and elapsed < 1.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		context = _single_wave(runtime)
	_expect(str(context["left_state"]) == "wall_hold", "reaching the wall must enter wall_hold instead of dissipating")
	_expect(bool(context["left_reached_wall"]) and float(context["left_front_x"]) <= 0.001, "held side keeps its gameplay front on the wall")
	var hold_started := elapsed
	var hold_alpha_min := 1.0
	var max_recoil := 0.0
	var max_bulge := 0.0
	var bumps := 0
	var previous_recoil := 0.0
	var rising := false
	var hold_reflected := false
	var hold_end := -1.0
	while elapsed < hold_started + 3.0:
		_advance(runtime, fake_runtime, owner, registry, STEP_SEC)
		elapsed += STEP_SEC
		context = _single_wave(runtime)
		if str(context["left_state"]) != "wall_hold":
			hold_end = elapsed
			break
		hold_alpha_min = minf(hold_alpha_min, float(context["left_alpha"]))
		var recoil := float(context["left_wriggle_recoil"])
		max_recoil = maxf(max_recoil, recoil)
		max_bulge = maxf(max_bulge, float(context["left_wriggle_bulge"]))
		if recoil > previous_recoil + 0.0001:
			rising = true
		elif rising and recoil < previous_recoil - 0.0001 and previous_recoil > 2.0:
			bumps += 1
			rising = false
		previous_recoil = recoil
		if not hold_reflected and elapsed > hold_started + 0.9:
			owner.ball_active = true
			owner.ball_pos = Vector2(10.0, 680.0)
			owner.ball_vel = Vector2(-200.0, 900.0)
			_advance(runtime, fake_runtime, owner, registry, 0.001)
			elapsed += 0.001
			hold_reflected = owner.ball_vel.y < 0.0
			_expect(hold_reflected, "a wall-held side must still reflect a descending ball")
			owner.ball_active = false
	var hold_sec := hold_end - hold_started
	_expect(hold_end > 0.0, "wall hold must end on its own")
	_expect(absf(hold_sec - float(runtime.WALL_HOLD_DURATION_SEC)) <= 0.03, "wall hold should last the configured duration (2.0s)")
	_expect(hold_alpha_min >= 0.999, "the wave must stay fully visible while held at the wall")
	_expect(bumps >= 3, "the held side should visibly bump against the wall at least three times")
	_expect(max_recoil >= 8.0, "wriggle recoil should be visible (>= 8px)")
	_expect(max_bulge >= 0.05, "wriggle should bulge vertically on contact")
	_expect(str(context["left_state"]) == "dissipating" and str(context["left_dissipate_reason"]) == "wall", "hold must hand over to the 0.25s wall fade")
	_expect(is_zero_approx(float(context["left_wriggle_recoil"])), "wriggle must stop once the fade starts")
	_advance(runtime, fake_runtime, owner, registry, 0.30)
	elapsed += 0.30
	context = _single_wave(runtime)
	_expect(str(context["left_state"]) == "finished", "wall fade must finish 0.25s after the hold")
	return {
		"hold_sec": hold_sec,
		"bumps": bumps,
		"max_recoil": max_recoil,
		"max_bulge": max_bulge,
		"hold_alpha": hold_alpha_min,
		"finished_at": elapsed,
	}


func _seal_backstop() -> void:
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = YanguiHoechunRuntime.new()
	runtime.set_test_wall_termination_enabled(false)
	_start_wave(runtime, Vector2(380.0, PADDLE_CENTER_Y))
	_advance(runtime, fake_runtime, owner, registry, float(runtime.MAX_LIFETIME_SEC) + 0.01)
	_expect(runtime.get_last_backstop_wave_id() == 1, "failed wall fixture should trigger the lifetime backstop")
	_expect(not runtime.has_visible_effects(), "backstop should terminate an otherwise immortal wave")


func _seal_lifecycle_routes() -> Dictionary:
	var production_mythic: Object = MythicItemRuntime.new()
	while not production_mythic.prewarm_initialization_step(true, false):
		pass
	_seed_lifecycle_wave(production_mythic)
	BallRoundController.new().reset_ball({}, {"mythic_item_runtime": production_mythic}, {})
	_expect(_lifecycle_wave_count(production_mythic) == 0, "production reset path should empty the actual Yangui array")
	var reset_count := _lifecycle_wave_count(production_mythic)

	_seed_lifecycle_wave(production_mythic)
	BallRoundController.new().serve_ball({}, {"mythic_item_runtime": production_mythic}, {})
	_expect(_lifecycle_wave_count(production_mythic) == 0, "production serve path should empty the actual Yangui array")
	var serve_count := _lifecycle_wave_count(production_mythic)

	_seed_lifecycle_wave(production_mythic)
	MatchRoundRestartController.new().handle_round_restart("rematch", {}, {
		"reset_ball": Callable(self, "_reset_lifecycle_wave").bind(production_mythic),
	})
	_expect(_lifecycle_wave_count(production_mythic) == 0, "production round-restart callback should empty the actual Yangui array")
	var restart_count := _lifecycle_wave_count(production_mythic)

	_seed_lifecycle_wave(production_mythic)
	MatchScoreEventController.new().handle_score_event("player", {"score_state": FakeScoreState.new()}, {
		"reset_ball": Callable(self, "_reset_lifecycle_wave").bind(production_mythic),
	})
	_expect(_lifecycle_wave_count(production_mythic) == 0, "accepted-score reset callback should empty the actual Yangui array")
	var score_count := _lifecycle_wave_count(production_mythic)

	var cancel_mythic := FakeMythicLifecycle.new()
	_seed_lifecycle_wave(cancel_mythic)
	cancel_mythic.cancel_score = true
	MatchScoreEventController.new().handle_score_event("boss", {
		"score_state": FakeScoreState.new(),
		"mythic_item_runtime": cancel_mythic,
	}, {
		"reset_ball": Callable(self, "_reset_lifecycle_wave").bind(cancel_mythic),
	})
	_expect(_lifecycle_wave_count(cancel_mythic) == 0, "boss-score cancellation should converge through the production reset path")
	return {
		"score": score_count,
		"serve": serve_count,
		"restart": restart_count,
		"reset": reset_count,
		"cancel": _lifecycle_wave_count(cancel_mythic),
	}


func _seal_draw_wiring_and_lists() -> Dictionary:
	var runtime: Object = MythicItemRuntime.new()
	while not runtime.prewarm_initialization_step(true, false):
		pass
	_start_wave(runtime.yangui_hoechun_runtime, Vector2(380.0, PADDLE_CENTER_Y))
	var visibility := bool(runtime.has_visible_field_effects())
	_expect(visibility, "production field visibility must stay true for a visible Yangui wave")
	var fake_renderer := FakeYanguiFieldRenderer.new()
	runtime.field_effect_renderer.set_yangui_hoechun_field_renderer_for_test(fake_renderer)
	var canvas := Node2D.new()
	runtime.draw_field_effects(canvas, null, Vector2.ZERO)
	canvas.free()
	_expect(fake_renderer.draw_calls == 1, "production field draw must invoke the Yangui renderer exactly once")
	var wedge_source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_yangui_hoechun_field_renderer.gd")
	_expect(wedge_source.find("CORE_LENGTH_PX := 276.0") >= 0, "wedge core should stay within the approved 250-300px range")
	_expect(wedge_source.find("CRESCENT_COUNT := 3") >= 0, "wedge should carry exactly three crescent tracks")
	_expect(wedge_source.find("draw_colored_polygon") >= 0, "wedge layers should be filled geometry")
	_expect(wedge_source.find("draw_polyline") < 0 and wedge_source.find("draw_arc") < 0, "wedge renderer must not restore closed outline aesthetics")
	var ci_path := ProjectSettings.globalize_path("res://../.github/workflows/godot-ci.yml")
	var ci_source := FileAccess.get_file_as_string(ci_path)
	var pre_push_source := FileAccess.get_file_as_string("res://tools/run_pre_push_checks.ps1")
	_expect(ci_source.count(FOCUSED_TEST_PATH) == 1, "focused CI must list the Yangui wave smoke exactly once")
	_expect(pre_push_source.count(FOCUSED_TEST_PATH) == 1, "pre-push must list the Yangui wave smoke exactly once")
	_expect(ci_source.count("res://tests/") == pre_push_source.count("res://tests/"), "focused CI and pre-push smoke lists must remain lockstep")
	return {"renderer_calls": fake_renderer.draw_calls, "visibility": visibility}


func _seed_lifecycle_wave(mythic: Object) -> void:
	_start_wave(mythic.yangui_hoechun_runtime, Vector2(380.0, PADDLE_CENTER_Y))


func _reset_lifecycle_wave(mythic: Object) -> void:
	BallRoundController.new().reset_ball({}, {"mythic_item_runtime": mythic}, {})


func _lifecycle_wave_count(mythic: Object) -> int:
	return mythic.yangui_hoechun_runtime.get_debug_wave_contexts().size()


func _start_wave(runtime: Object, origin: Vector2) -> void:
	runtime.call("_start_wave", origin)


func _advance(runtime: Object, fake_runtime: Object, owner: Object, registry: Object, delta: float) -> void:
	runtime.call("_advance_effect", fake_runtime, owner, registry, delta)


func _single_wave(runtime: Object) -> Dictionary:
	var contexts: Array[Dictionary] = runtime.get_debug_wave_contexts()
	_expect(contexts.size() == 1, "fixture should own exactly one wave")
	return contexts[0] if not contexts.is_empty() else {}


func _context_for_id(runtime: Object, wave_id: int) -> Dictionary:
	for context in runtime.get_debug_wave_contexts():
		if int(context.get("wave_id", 0)) == wave_id:
			return context
	return {}


func _phase_delta(before: float, after: float) -> float:
	return fposmod(after - before, TAU * 1024.0)


func _within(value: float, minimum: float, maximum: float) -> bool:
	return value >= minimum and value <= maximum


func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


func _seal_edge_origins_no_overlap() -> Dictionary:
	# 원문(9/1): 기파는 패들 양쪽 끝에서 좌 1·우 1로 발산하고 서로 겹치지 않는다.
	var runtime: Object = YanguiHoechunRuntime.new()
	var fake_runtime := FakeRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var half := 77.5
	runtime.call("_start_wave", Vector2(380.0, PADDLE_CENTER_Y), half)
	var context := _single_wave(runtime)
	var left_origin := float(context.get("left_origin_x", -INF))
	var right_origin := float(context.get("right_origin_x", INF))
	_expect(is_equal_approx(left_origin, 380.0 - half), "left emission origin must sit at the paddle's left end")
	_expect(is_equal_approx(right_origin, 380.0 + half), "right emission origin must sit at the paddle's right end")
	_expect(left_origin < right_origin, "the two emission origins must never coincide")
	_advance(runtime, fake_runtime, owner, registry, 0.5)
	var after := _single_wave(runtime)
	_expect(float(after["left_front_x"]) <= left_origin + 0.001, "left body must stay left of its own edge origin")
	_expect(float(after["right_front_x"]) >= right_origin - 0.001, "right body must stay right of its own edge origin")
	# 호환 레그: 반폭 없이 시작한 구 호출은 중심 원점 폴백을 유지한다.
	var legacy: Object = YanguiHoechunRuntime.new()
	legacy.call("_start_wave", Vector2(380.0, PADDLE_CENTER_Y))
	var legacy_context := _single_wave(legacy)
	_expect(
		is_equal_approx(float(legacy_context.get("left_origin_x", -1.0)), 380.0)
		and is_equal_approx(float(legacy_context.get("right_origin_x", -1.0)), 380.0),
		"half-extent-less start must fall back to the center origin"
	)
	return {
		"left_origin_x": left_origin,
		"right_origin_x": right_origin,
		"gap": right_origin - left_origin,
	}


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
