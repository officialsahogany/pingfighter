extends RefCounted

const M7Cost := preload("res://scripts/characters/viper_frame_cost_policy.gd")

const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")
const BallFrameMotionController := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const BallRenderInterpolation := preload("res://scripts/ball/ball_render_interpolation.gd")
const BallWallBankShotLane := preload("res://scripts/ball/ball_wall_bank_shot_lane.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const ViperAirborneLod := preload("res://scripts/core/viper_airborne_lod.gd")

const STAGE5_HONGRYUN_GUARD_X_SHRINK := 24.0
const STAGE5_HONGRYUN_GUARD_Y_SHRINK := 8.0
const STAGE5_HONGRYUN_GUARD_PADDING_SCALE := 0.5
const STAGE5_HONGRYUN_GUARD_UPWARD_BALL_FACTOR := 0.35
const JUNIOR_POWER_SMASH_SPEED_CAP_MULT := 1.30

var frame_motion_controller: Object = BallFrameMotionController.new()
var motion_event_processor: Object = BallMotionEventProcessor.new()


func update(delta: float, context: Dictionary, deps: Dictionary, callbacks: Dictionary = {}) -> Dictionary:
	var perf_logger: Object = deps.get("perf_logger", null)
	var frame_context_start: int = _perf_begin(perf_logger)
	var frame_context: Dictionary = _build_frame_context(context, deps)
	var frame_deps: Dictionary = _resolve_stage_deps(frame_context, deps)
	var scene: Dictionary = _build_scene_snapshot(frame_context)
	BallRenderInterpolation.begin_physics_step(scene)
	_perf_end(perf_logger, "ball.update.frame_context", frame_context_start)
	var fps_scale: float = delta * 60.0
	if str(frame_context.get("selected_character_type", "smasher")) != "smasher":
		frame_deps["combo_state"] = null
		frame_deps["power_state"] = null
	var power_state: Object = frame_deps.get("power_state", null)
	var ricochet_released := _observe_viper_wall_leap_ball_availability(frame_context, frame_deps, scene)

	if _is_stage3_psychoball_hitstop_active(frame_context, frame_deps):
		return _snapshot_result(scene)

	if power_state != null and power_state.is_freeze_active():
		frame_motion_controller.update_power_freeze(delta, scene, frame_context, frame_deps)
		return _snapshot_result(scene)

	if bool(frame_context.get("viper_dmk_freeze_active", false)) or bool(frame_context.get("viper_nerve_strike_freeze_active", false)):
		return _snapshot_result(scene)

	if bool(frame_context.get("stopwatch_freeze_active", false)) or bool(frame_context.get("perk_resume_freeze_active", false)):
		scene["ball_vel"] = Vector2.ZERO
		return _snapshot_result(scene)

	if not bool(frame_context.get("ball_active", false)):
		return _snapshot_result(scene) if ricochet_released else {}
	var sanjeok: Object = frame_deps.get("tower_sanjeok_combat_state", null)
	# frame_deps carries round_state/feedback/audio/ball_effects for the release impact.
	if sanjeok != null and sanjeok.advance_ball_hold(fps_scale, scene, frame_context, frame_deps):
		_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
		return _snapshot_result(scene)
	_apply_stage5_ball_motion_hijack(scene, frame_context, frame_deps)

	var power_smashing_parabola_active: bool = power_state != null and power_state.is_parabola_active()
	frame_context["power_smashing_parabola_active"] = power_smashing_parabola_active
	var ball_speed_recovery_active: bool = (
		bool(frame_context.get("stopwatch_recovery_active", false))
		or bool(frame_context.get("perk_resume_recovery_active", false))
	)
	var motion_apply_start: int = _perf_begin(perf_logger)
	frame_motion_controller.update_serve_collision_cooldowns(scene, fps_scale)
	frame_motion_controller.update_trampoline_launch_cap(scene, fps_scale)
	frame_motion_controller.update_dalji_vision_ball_modifiers(scene, fps_scale, frame_deps)
	# 융합 과부하 failsafe TTL: 보스 리턴/득점이 없어도 열린 캡이 90프레임을
	# 넘겨 살 수 없다 — 실 볼 업데이트마다 1회 틱(스킵 프레임 포함).
	frame_motion_controller.update_perk_fusion_overload_speed_cap(scene, fps_scale)
	if not power_smashing_parabola_active and not ball_speed_recovery_active:
		frame_motion_controller.apply_ball_speed_limits(scene, frame_deps)

	frame_motion_controller.apply_impact_decay(scene, fps_scale, frame_deps)
	frame_motion_controller.apply_ball_spin(scene, fps_scale, frame_deps)
	frame_motion_controller.apply_power_motion(scene, fps_scale, frame_context, frame_deps)
	var m7_ball_skill_motion: int = M7Cost.begin(deps) if M7Cost.profile else 0
	frame_motion_controller.apply_viper_chaos_spear(scene, fps_scale, frame_context, frame_deps)
	if m7_ball_skill_motion > 0:
		M7Cost.end(deps, "ball.skill_motion", m7_ball_skill_motion)
	# 연습모드 정지공 홀드는 바이퍼 스킬 패스 직후·skip 단축 평가 전이어야 한다:
	# 홀드 중에도 쉐도우 스텝이 공을 때릴 수 있고, 히트 프레임에 같은 프레임 해제된다.
	frame_motion_controller.apply_viper_practice_hold(scene, frame_context, frame_deps)
	# 허공환영은 발동 접촉 뒤 1초 동안 공을 한미량 앞에 소유한다. skip 조기 반환보다
	# 먼저 틱해야 마지막 차지 프레임에 stale skip을 내리고 즉시 정상 발사할 수 있다.
	frame_motion_controller.apply_smasher_void_phantom_charge(
		scene, fps_scale, frame_context, frame_deps
	)
	# HUD 범퍼 눌림 소유는 skip 조기 반환보다 먼저 틱해야 방출 프레임에 skip 을 내리고
	# 같은 프레임에 반사 속도로 즉시 출발한다(허공환영 차지와 같은 이유).
	frame_motion_controller.apply_hud_bumper_dwell(scene, fps_scale, frame_deps)
	# 활주 반동 발사(2026-09-22): 활주구슬 활주 접촉 프레임의 요청을 dwell 틱 직후에 소비한다(눌림 중 공은 방출 속도 교체,
	# 자유 공은 즉시 발사 또는 테두리 굴림 시작 = dwell 소유·skip).
	frame_motion_controller.apply_hud_orb_recoil_launch(scene, frame_context, frame_deps)
	# 건곤환문 포탈 흡입·포획·배출(WG-S1)도 공 소유형이라 skip 조기 반환보다 먼저 틱한다. 포획 프레임에
	# skip 을 올려 아래 step_motion(실점 게이트)에 닿지 않고, 배출 프레임에 skip 을 내려 즉시 정상 출발한다.
	frame_motion_controller.apply_smasher_warp_gate_portal_suction(scene, fps_scale, frame_context, frame_deps)
	var boss_vision_reflected: bool = _apply_dalji_vision_chosik(scene, frame_context, frame_deps)
	if not boss_vision_reflected:
		_apply_cheongringwi_vision_chosik(scene, frame_context, frame_deps, fps_scale)
	# 땅굴파기 바위벽은 보스가 친 공이 내려올 때만 받는다. 지맥진동 바위가 먼저 위로 돌려
	# 보낸 공은 아래로 가지 않으므로 같은 프레임에 두 번 튕기지 않는다.
	_apply_molewang_vision_chosik(scene, frame_context, frame_deps, fps_scale)
	frame_motion_controller.apply_stage1_gaksital_fan_wind(scene, fps_scale, frame_context, frame_deps)
	if bool(scene.get("skip_ball_motion_step", false)):
		var skip_observation_context: Dictionary = frame_context.duplicate()
		skip_observation_context.merge(scene, true)
		_observe_viper_wall_leap_ball_availability(skip_observation_context, frame_deps, scene)
		var stage5_hongryun_guarded: bool = _try_release_stage5_hongryun_player_paddle_hit(scene, frame_context, frame_deps, callbacks)
		if not stage5_hongryun_guarded:
			stage5_hongryun_guarded = _try_release_stage5_hongryun_holy_barrier(scene, frame_context, frame_deps)
		if not stage5_hongryun_guarded:
			var stage5_score_event: String = _try_resolve_stage5_hongryun_floor_miss(scene, frame_context, frame_deps)
			if stage5_score_event != "":
				return _snapshot_result(scene, {"score_event": stage5_score_event})
			if not _try_release_viper_chaos_player_paddle_hit(scene, frame_context, frame_deps, callbacks):
				if not _try_update_poseidon_capture(scene, fps_scale, frame_context, frame_deps):
					_tick_shield_kiting_during_motion_skip(scene, fps_scale, frame_context, frame_deps)
					_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
					return _snapshot_result(scene)
				frame_context.merge(scene, true)
		frame_context.merge(scene, true)
		if bool(scene.get("skip_ball_motion_step", false)):
			var retained_skip_observation_context: Dictionary = frame_context.duplicate()
			retained_skip_observation_context.merge(scene, true)
			_observe_viper_wall_leap_ball_availability(retained_skip_observation_context, frame_deps, scene)
			_tick_shield_kiting_during_motion_skip(scene, fps_scale, frame_context, frame_deps)
			_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
			return _snapshot_result(scene)
	frame_motion_controller.apply_stage1_dalji_whip(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_stage1_dalji_spinning_top(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_stage1_gaksital_fan_throw(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_stage1_pododaejang_patrol_guards(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_magnum_grip(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_active_item_magnet_field(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_poseidon_trident(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_weather_motion(scene, fps_scale, frame_deps)
	_perf_end(perf_logger, "ball.update.motion_apply", motion_apply_start)
	if bool(scene.get("skip_ball_motion_step", false)):
		var applied_skip_observation_context: Dictionary = frame_context.duplicate()
		applied_skip_observation_context.merge(scene, true)
		_observe_viper_wall_leap_ball_availability(applied_skip_observation_context, frame_deps, scene)
		_tick_shield_kiting_during_motion_skip(scene, fps_scale, frame_context, frame_deps)
		_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
		return _snapshot_result(scene)
	_apply_stage_background_ball_motion(scene, frame_context, frame_deps, fps_scale)
	var stage1_dalji_whip_controls_speed: bool = bool(scene.get("stage1_dalji_whip_controls_speed", false))

	if power_smashing_parabola_active and not _is_speed_limit_disabled(frame_context):
		frame_motion_controller.apply_power_smash_speed_limit(
			scene,
			_get_power_smash_effective_speed_cap(scene, frame_context, frame_deps)
		)
	elif not stage1_dalji_whip_controls_speed and not ball_speed_recovery_active:
		frame_motion_controller.apply_ball_speed_limits(scene, frame_deps)

	frame_motion_controller.apply_laurel_leaf_shield_collision(scene, frame_context, frame_deps)
	frame_motion_controller.apply_smasher_overdrive(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_smasher_wheel_rebound(scene, fps_scale, frame_context, frame_deps)
	scene["previous_ball_pos"] = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var motion_step_start: int = _perf_begin(perf_logger)
	var score_event: String = motion_event_processor.step_motion(scene, fps_scale, frame_context, frame_deps, callbacks, perf_logger)
	var post_step_observation_context: Dictionary = frame_context.duplicate()
	post_step_observation_context.merge(scene, true)
	_observe_viper_wall_leap_ball_availability(post_step_observation_context, frame_deps, scene)
	_perf_end(perf_logger, "ball.update.motion_step", motion_step_start)
	if score_event == "rematch":
		return _snapshot_result(scene, {"round_restart_event": "rematch"})
	if score_event != "":
		# 바이퍼 연습모드 라이브 구간(마샬 대기)의 공 상실은 점수 대신 재시도로
		# 흡수한다(S5). notify_ball_lost 는 마샬 구간에서만 true 이므로 본게임
		# 득점은 절대 삼키지 않는다.
		if _try_intercept_viper_practice_ball_loss(scene, frame_deps):
			return _snapshot_result(scene)
		return _snapshot_result(scene, {"score_event": score_event})
	# A boss bounce may start the hold inside step_motion. Stop the remainder
	# of this tick without consuming charge time on the contact frame itself.
	if sanjeok != null and sanjeok.is_holding_ball():
		sanjeok.pin_held_ball(scene)
		_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
		return _snapshot_result(scene)
	# 홀로그램 분신 훅은 step_motion(패들 충돌 반사) '뒤'에 있어야 한다:
	# 패들 반사로 상승 전환한 그 프레임에 스폰·롤이 끝나야, 다음 물리
	# 프레임의 보스 AI(공 업데이트보다 먼저 돈다)가 첫 상승 프레임부터
	# 분신을 본다. motion 앞이면 스폰이 한 틱 늦어 AI가 진짜 공을 1틱
	# 먼저 추적한다. skip_ball_motion_step 프레임은 위의 조기 반환으로
	# 여기 오지 않으므로 홀드 중 분신 정지 계약도 유지된다.
	frame_motion_controller.apply_smasher_void_phantom_decoys(scene, fps_scale, frame_context, frame_deps)
	var stage_collision_start: int = _perf_begin(perf_logger)
	var pre_collision_vel := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	_process_stage_background_collision(scene, frame_context, frame_deps)
	_process_stage1_balloon_collision(scene, frame_context, frame_deps)
	_process_commando_supply_drop_collision(scene, frame_context, frame_deps)
	_process_commando_firearm_collision(scene, frame_context, frame_deps)
	_process_stage6_tetromino_collision(scene, frame_context, frame_deps)
	_process_stage7_akamu_collision(scene, frame_context, frame_deps)
	frame_motion_controller.apply_smasher_wheel_collision(scene, frame_context, frame_deps)
	frame_motion_controller.apply_shield_kiting_collision(scene, fps_scale, frame_context, frame_deps)
	frame_motion_controller.apply_dash_spirit_collision(scene, frame_context, frame_deps)
	# 스텝 뒤 충돌(스테이지 장애물·풍선·보급 상자·화기·테트로미노·아카무·휠·방패·대시 정령)이 공 방향을 바꿨으면 그 반사가
	# 공을 소유한다. 벽 뱅크샷 대기를 접어 다음 커브 틱이 공을 그 장애물로 되돌리지 않게 한다(대기 소유권 규칙).
	BallWallBankShotLane.end_pending_if_redirected(frame_deps, pre_collision_vel, _get_vector2(scene, "ball_vel", pre_collision_vel))
	_perf_end(perf_logger, "ball.update.stage_collision", stage_collision_start)
	if power_smashing_parabola_active and not _is_speed_limit_disabled(frame_context):
		frame_motion_controller.apply_power_smash_speed_limit(
			scene,
			_get_power_smash_effective_speed_cap(scene, frame_context, frame_deps)
		)
	elif not stage1_dalji_whip_controls_speed and not ball_speed_recovery_active:
		frame_motion_controller.apply_ball_speed_limits(scene, frame_deps)

	var effects_start: int = _perf_begin(perf_logger)
	_update_ball_effects(scene, fps_scale, frame_context, frame_deps)
	_perf_end(perf_logger, "ball.update.effects", effects_start)
	return _snapshot_result(scene)


func _snapshot_result(scene: Dictionary, extra: Dictionary = {}) -> Dictionary:
	BallRenderInterpolation.finalize_physics_step(scene)
	var result: Dictionary = {"snapshot": scene}
	result.merge(extra, true)
	return result


func _apply_dalji_vision_chosik(scene: Dictionary, context: Dictionary, deps: Dictionary) -> bool:
	# Ball-owning skills (Hongryun inferno trail, Void Phantom charge, etc.)
	# publish skip before this hook. Their visible ball position is only a
	# projection; reflecting it would be overwritten by the owner next tick while
	# still corrupting rally ownership, audio, and hit feedback.
	if bool(scene.get("skip_ball_motion_step", false)):
		return false
	var state: Object = deps.get("dalji_vision_chosik_state", null)
	if state == null or not state.has_method("apply_ball_motion"):
		return false
	var last_hit_by: String = str(context.get("last_hit_by", "")).strip_edges().to_lower()
	if last_hit_by == "":
		last_hit_by = str(scene.get("ball_serve_origin", context.get("ball_serve_origin", ""))).strip_edges().to_lower()
	var result: Dictionary = state.apply_ball_motion(
		_get_vector2(scene, "ball_pos", Vector2.ZERO),
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		float(scene.get("ball_size", context.get("ball_size", 28.6))),
		_get_vector2(context, "boss_pos", Vector2.ZERO),
		float(context.get("boss_paddle_width", 100.0)),
		float(context.get("boss_hitbox_height", 40.0)),
		last_hit_by
	)
	for key in ["ball_pos", "ball_vel"]:
		if result.has(key):
			scene[key] = result[key]
	if not bool(result.get("dalji_vision_reflected", false)):
		return false
	# 팽이 타격은 새 뱅크샷의 무장이다: 공 하나에 뱅크샷 하나, 가장 최근 무장이 공을 소유한다(세린 검기 대기는 접는다).
	BallWallBankShotLane.end_pending_all(deps, state)
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_intensity != null:
		if ball_intensity.has_method("register_contact"):
			ball_intensity.register_contact(
				"dalji_vision_chain_top",
				"player",
				{"source": "dalji_vision_chain_top", "reflection": true}
			)
		elif ball_intensity.has_method("register_hit"):
			ball_intensity.register_hit("player")
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_whipcrack"):
		audio.play_whipcrack(0.82)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(
			_get_vector2(result, "dalji_vision_impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			_get_vector2(scene, "ball_vel", Vector2.ZERO),
			0.82,
			"dalji_vision_chain_top"
		)
	return true


func _apply_cheongringwi_vision_chosik(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	fps_scale: float = 1.0
) -> bool:
	if bool(scene.get("skip_ball_motion_step", false)):
		return false
	var state: Object = deps.get("cheongringwi_vision_chosik_state", null)
	if state == null or not state.has_method("apply_ball_motion"):
		return false
	var last_hit_by := str(context.get("last_hit_by", "")).strip_edges().to_lower()
	if last_hit_by == "":
		last_hit_by = str(scene.get("ball_serve_origin", context.get("ball_serve_origin", ""))).strip_edges().to_lower()
	var result: Dictionary = state.apply_ball_motion(
		_get_vector2(scene, "ball_pos", Vector2.ZERO),
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		float(scene.get("ball_size", context.get("ball_size", 28.6))),
		_get_vector2(context, "boss_pos", Vector2.ZERO),
		float(context.get("boss_paddle_width", 100.0)),
		float(context.get("boss_hitbox_height", 40.0)),
		last_hit_by,
		context,
		fps_scale
	)
	for key in ["ball_pos", "ball_vel", "max_ball_speed", "impact_boost_max_ball_speed"]:
		if result.has(key):
			scene[key] = result[key]
	if not bool(result.get("cheongringwi_vision_reflected", false)):
		return false
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_intensity != null:
		if ball_intensity.has_method("register_contact"):
			ball_intensity.register_contact(
				"cheongringwi_vision_dragon_torrent",
				"player",
				{"source": "cheongringwi_vision_dragon_torrent", "reflection": true}
			)
		elif ball_intensity.has_method("register_hit"):
			ball_intensity.register_hit("player")
	var broken_rock_value: Variant = result.get("cheongringwi_vision_broken_rock", {})
	if broken_rock_value is Dictionary and state.has_method("publish_rock_break_feedback"):
		state.publish_rock_break_feedback(broken_rock_value as Dictionary, deps)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(
			_get_vector2(result, "cheongringwi_vision_impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			_get_vector2(scene, "ball_vel", Vector2.ZERO),
			0.92,
			"cheongringwi_vision_dragon_torrent"
		)
	return true


func _apply_molewang_vision_chosik(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	fps_scale: float = 1.0
) -> bool:
	if bool(scene.get("skip_ball_motion_step", false)):
		return false
	var state: Object = deps.get("molewang_vision_chosik_state", null)
	if state == null or not state.has_method("apply_ball_motion"):
		return false
	var last_hit_by := str(context.get("last_hit_by", "")).strip_edges().to_lower()
	if last_hit_by == "":
		last_hit_by = str(scene.get("ball_serve_origin", context.get("ball_serve_origin", ""))).strip_edges().to_lower()
	var result: Dictionary = state.apply_ball_motion(
		_get_vector2(scene, "ball_pos", Vector2.ZERO),
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		float(scene.get("ball_size", context.get("ball_size", 28.6))),
		last_hit_by,
		fps_scale
	)
	if not bool(result.get("molewang_vision_reflected", false)):
		return false
	scene["ball_pos"] = _get_vector2(result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	scene["ball_vel"] = _get_vector2(result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_intensity != null:
		if ball_intensity.has_method("register_contact"):
			ball_intensity.register_contact(
				"molewang_vision_tunnel_raid",
				"player",
				{"source": "molewang_vision_tunnel_raid", "reflection": true}
			)
		elif ball_intensity.has_method("register_hit"):
			ball_intensity.register_hit("player")
	var broken_rock_value: Variant = result.get("molewang_vision_broken_rock", {})
	if broken_rock_value is Dictionary and state.has_method("publish_rock_break_feedback"):
		state.publish_rock_break_feedback(broken_rock_value as Dictionary, deps)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(
			_get_vector2(result, "molewang_vision_impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			_get_vector2(scene, "ball_vel", Vector2.ZERO),
			0.92,
			"molewang_vision_tunnel_raid"
		)
	return true


func _is_stage3_psychoball_hitstop_active(context: Dictionary, deps: Dictionary) -> bool:
	if int(context.get("current_stage", 1)) != 3:
		return false
	var stage3_boss_skill_state: Object = deps.get("stage3_boss_skill_state", null)
	return (
		stage3_boss_skill_state != null
		and stage3_boss_skill_state.has_method("is_psychoball_hitstop_active")
		and bool(stage3_boss_skill_state.is_psychoball_hitstop_active())
	)


func _observe_viper_wall_leap_ball_availability(context: Dictionary, deps: Dictionary, scene: Dictionary) -> bool:
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if viper_skill_runtime != null and viper_skill_runtime.has_method("observe_wall_leap_ball_availability"):
		viper_skill_runtime.observe_wall_leap_ball_availability(context, deps)
	return frame_motion_controller.release_viper_ricochet_slash_ball(scene, deps)


func _apply_stage5_ball_motion_hijack(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	if int(context.get("current_stage", 1)) != 5:
		return
	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	if stage5_hongryun_state == null or not stage5_hongryun_state.has_method("should_skip_ball_motion_step"):
		return
	scene["skip_ball_motion_step"] = bool(stage5_hongryun_state.should_skip_ball_motion_step())


func _try_release_stage5_hongryun_player_paddle_hit(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	callbacks: Dictionary
) -> bool:
	if int(context.get("current_stage", 1)) != 5:
		return false
	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	if stage5_hongryun_state == null:
		return false
	if stage5_hongryun_state.has_method("is_inferno_active") and not bool(stage5_hongryun_state.is_inferno_active()):
		return false
	var contact: Dictionary = _get_stage5_hongryun_player_paddle_contact(scene, context)
	if contact.is_empty():
		return false
	if contact.has("ball_pos"):
		scene["ball_pos"] = contact["ball_pos"]

	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	if stage5_hongryun_state.has_method("resolve_inferno_player_guard"):
		var paddle_x: float = float(contact.get("paddle_x", INF))
		var paddle_w: float = float(contact.get("paddle_w", 0.0))
		var guard_result: Dictionary = stage5_hongryun_state.resolve_inferno_player_guard(ball_pos, deps, paddle_x, paddle_w)
		scene.merge(guard_result, true)

	var controller: Object = deps.get("paddle_bounce_controller", null)
	if controller != null and controller.has_method("bounce"):
		var paddle_context: Dictionary = context.duplicate()
		paddle_context.merge(scene, true)
		var scene_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
		var context_vel: Vector2 = _get_vector2(context, "ball_vel", scene_vel)
		if context_vel.length() > scene_vel.length():
			paddle_context["ball_vel"] = context_vel
		var bounce_result: Dictionary = controller.bounce(
			float(contact.get("paddle_x", 0.0)),
			float(contact.get("paddle_w", context.get("paddle_width", 155.0))),
			true,
			paddle_context,
			deps,
			callbacks
		)
		if not bounce_result.is_empty():
			scene.merge(bounce_result, true)
		else:
			_apply_chaos_player_contact_fallback(scene, context, contact)
	else:
		_apply_chaos_player_contact_fallback(scene, context, contact)
	scene["skip_ball_motion_step"] = false
	scene["player_collision_cooldown"] = max(6.0, float(scene.get("player_collision_cooldown", 0.0)))
	if not bool(scene.get("stage5_hongryun_inferno_glance_bounce", false)):
		scene["stage5_hongryun_inferno_guarded"] = true
	return true


func _try_release_stage5_hongryun_holy_barrier(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary
) -> bool:
	# 금강결계(바닥 무적)는 normal step_motion()의 check_holy_barrier()로 공을
	# 받아내지만, 홍련폭염 trail 공은 ball_hold로 step_motion()을 통째로 우회하므로
	# 그 차단 경로가 닿지 않는다. trail 공이 베리어 띠에 닿으면 여기서 명시적으로
	# 위로 반사하고 inferno를 종료해 normal physics로 되돌린다 (가드/미스 경로와
	# 동일 패턴). 이 가드가 없으면 무적 바닥을 무시하고 floor-miss로 새서 패배한다.
	if int(context.get("current_stage", 1)) != 5:
		return false
	if not bool(context.get("holy_barrier_active", false)):
		return false
	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	if stage5_hongryun_state == null:
		return false
	if stage5_hongryun_state.has_method("is_inferno_active") and not bool(stage5_hongryun_state.is_inferno_active()):
		return false
	if (
		stage5_hongryun_state.has_method("get_ball_hijack_reason")
		and str(stage5_hongryun_state.get_ball_hijack_reason()) != "hongryun_inferno_trail"
	):
		return false
	var ball_size: float = max(1.0, float(context.get("ball_size", 28.6)))
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var width: float = float(context.get("width", 760.0))
	var barrier_y: float = float(context.get("holy_barrier_y", 725.0))
	var barrier_height: float = float(context.get("holy_barrier_height", 20.0))
	var ball_rect := Rect2(ball_pos.x - ball_size * 0.5, ball_pos.y - ball_size * 0.5, ball_size, ball_size)
	var barrier_rect := Rect2(0.0, barrier_y, width, barrier_height)
	if not barrier_rect.intersects(ball_rect):
		return false

	# trail 공은 항상 위(보스 쪽)에서 베리어로 하강해 들어오므로 순간 ball_vel.y가
	# 진동으로 음수여도 -abs()로 위쪽 반사를 보장한다. 속도 게이트를 두면 베리어 띠
	# 하단 프레임에서 놓쳐 floor-miss로 새는 한 프레임 구멍이 생기므로 두지 않는다.
	ball_pos.y = barrier_y - ball_size * 0.5
	scene["ball_pos"] = ball_pos
	scene["ball_vel"] = Vector2(ball_vel.x, -abs(ball_vel.y))
	if stage5_hongryun_state.has_method("resolve_inferno_holy_barrier"):
		var block_result: Dictionary = stage5_hongryun_state.resolve_inferno_holy_barrier(ball_pos, deps)
		scene.merge(block_result, true)
	scene["skip_ball_motion_step"] = false
	scene["player_collision_cooldown"] = max(6.0, float(scene.get("player_collision_cooldown", 0.0)))

	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime != null and active_item_runtime.has_method("notify_holy_barrier_hit"):
		active_item_runtime.notify_holy_barrier_hit(Vector2(ball_pos.x, barrier_y))
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_wall_hit"):
		audio.play_wall_hit(abs(ball_vel.y))
	return true


func _try_resolve_stage5_hongryun_floor_miss(scene: Dictionary, context: Dictionary, deps: Dictionary) -> String:
	if int(context.get("current_stage", 1)) != 5:
		return ""
	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	if stage5_hongryun_state == null:
		return ""
	if stage5_hongryun_state.has_method("is_inferno_active") and not bool(stage5_hongryun_state.is_inferno_active()):
		return ""
	if (
		stage5_hongryun_state.has_method("get_ball_hijack_reason")
		and str(stage5_hongryun_state.get_ball_hijack_reason()) != "hongryun_inferno_trail"
	):
		return ""
	var ball_size: float = max(1.0, float(context.get("ball_size", 28.6)))
	var field_height: float = max(1.0, float(context.get("height", 750.0)))
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	if ball_pos.y + ball_size * 0.5 < field_height - 0.01:
		return ""
	if stage5_hongryun_state.has_method("resolve_inferno_player_miss"):
		var miss_result: Dictionary = stage5_hongryun_state.resolve_inferno_player_miss(ball_pos, deps)
		scene.merge(miss_result, true)
	else:
		scene["skip_ball_motion_step"] = false
		scene["stage5_hongryun_inferno_missed_player"] = true
	return "boss"


func _get_stage5_hongryun_player_paddle_contact(scene: Dictionary, context: Dictionary) -> Dictionary:
	var ball_size: float = max(1.0, float(context.get("ball_size", 28.6)))
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var ball_rect := Rect2(ball_pos - Vector2(ball_size, ball_size) * 0.5, Vector2(ball_size, ball_size))
	var hitbox_padding: float = float(context.get("hitbox_padding", 5.0))
	var guard_padding: float = max(0.0, hitbox_padding * STAGE5_HONGRYUN_GUARD_PADDING_SCALE)
	var player_pos: Vector2 = _get_vector2(context, "player_pos", Vector2.ZERO)
	var player_size: Vector2 = _get_vector2(
		context,
		"player_paddle_size",
		Vector2(float(context.get("paddle_width", 155.0)), float(context.get("paddle_height", 50.0)))
	)
	if player_size.x <= 0.0 or player_size.y <= 0.0:
		return {}
	var x_shrink: float = min(STAGE5_HONGRYUN_GUARD_X_SHRINK, player_size.x * 0.22)
	var y_shrink: float = min(STAGE5_HONGRYUN_GUARD_Y_SHRINK, player_size.y * 0.22)
	var base_rect := Rect2(
		player_pos.x + x_shrink - guard_padding,
		player_pos.y + y_shrink - guard_padding,
		max(1.0, player_size.x - x_shrink * 2.0 + guard_padding * 2.0),
		max(1.0, player_size.y - y_shrink * 2.0 + guard_padding * 2.0)
	)
	var dash_width_bonus := 0.0
	if bool(context.get("dash_acceleration_active", false)):
		dash_width_bonus = maxf(0.0, float(context.get("dash_acceleration_width_bonus", 0.0)))
		var height_bonus: float = maxf(0.0, float(context.get("dash_acceleration_height_bonus", 0.0)))
		if dash_width_bonus > 0.0:
			base_rect.position.x -= dash_width_bonus * 0.5
			base_rect.size.x += dash_width_bonus
		if height_bonus > 0.0:
			base_rect.position.y -= height_bonus * 0.5
			base_rect.size.y += height_bonus
	var catch_rect := base_rect
	catch_rect.position.y -= ball_size * STAGE5_HONGRYUN_GUARD_UPWARD_BALL_FACTOR
	catch_rect.size.y += ball_size * STAGE5_HONGRYUN_GUARD_UPWARD_BALL_FACTOR
	var collision_rect: Rect2 = _resolve_viper_chaos_player_collision_rect(catch_rect, ball_rect, context)
	if not collision_rect.intersects(ball_rect):
		return {}
	var result := {
		"paddle_x": player_pos.x - dash_width_bonus * 0.5,
		"paddle_w": player_size.x + dash_width_bonus,
	}
	var dash_contact: Dictionary = BallMotionCollisionDetector.resolve_dash_acceleration_contact(
		ball_pos,
		_get_vector2(scene, "ball_vel", Vector2.DOWN),
		ball_size,
		collision_rect,
		context
	)
	if not dash_contact.is_empty():
		result.merge(dash_contact, true)
	return result


func _try_update_poseidon_capture(
	scene: Dictionary,
	fps_scale: float,
	context: Dictionary,
	deps: Dictionary
) -> bool:
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("apply_poseidon_wave_to_ball"):
		return false
	if not _is_poseidon_capture_active(mythic_item_runtime):
		return false
	frame_motion_controller.apply_poseidon_trident(scene, fps_scale, context, deps)
	return true


func _tick_shield_kiting_during_motion_skip(
	scene: Dictionary,
	fps_scale: float,
	context: Dictionary,
	deps: Dictionary
) -> void:
	if str(context.get("selected_character_type", "smasher")) != "smasher":
		return
	var shield_kiting_state: Object = deps.get("smasher_shield_kiting_state", null)
	if shield_kiting_state == null or not shield_kiting_state.has_method("update_and_collide"):
		return
	var shield_context: Dictionary = context.duplicate()
	shield_context.merge(scene, true)
	frame_motion_controller.apply_shield_kiting_collision(scene, fps_scale, shield_context, deps)


func _is_poseidon_capture_active(mythic_item_runtime: Object) -> bool:
	if mythic_item_runtime.has_method("get_poseidon_context"):
		var poseidon_context: Variant = mythic_item_runtime.get_poseidon_context()
		if poseidon_context is Dictionary:
			return bool(poseidon_context.get("capture_active", false))
	if mythic_item_runtime.has_method("get_snapshot"):
		var snapshot: Variant = mythic_item_runtime.get_snapshot()
		if snapshot is Dictionary:
			return bool(snapshot.get("poseidon_trident_capture_active", false))
	return false


func _try_release_viper_chaos_player_paddle_hit(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	callbacks: Dictionary
) -> bool:
	if str(context.get("selected_character_type", "smasher")) != "viper":
		return false
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if viper_skill_runtime == null or not viper_skill_runtime.has_method("get_snapshot"):
		return false
	var viper_snapshot: Dictionary = viper_skill_runtime.get_snapshot()
	if str(viper_snapshot.get("chaos_state", "")) != "blackhole":
		return false
	var contact: Dictionary = _get_viper_chaos_player_paddle_contact(scene, context)
	if contact.is_empty():
		return false
	if viper_skill_runtime.has_method("release_chaos_blackhole_from_hit"):
		viper_skill_runtime.release_chaos_blackhole_from_hit(deps, context)
	elif viper_skill_runtime.has_method("register_player_ball_contact"):
		viper_skill_runtime.register_player_ball_contact(deps, context)

	var controller: Object = deps.get("paddle_bounce_controller", null)
	if controller != null and controller.has_method("bounce"):
		var paddle_context: Dictionary = context.duplicate()
		paddle_context.merge(scene, true)
		var scene_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
		var context_vel: Vector2 = _get_vector2(context, "ball_vel", scene_vel)
		if context_vel.length() > scene_vel.length():
			paddle_context["ball_vel"] = context_vel
		var bounce_result: Dictionary = controller.bounce(
			float(contact.get("paddle_x", 0.0)),
			float(contact.get("paddle_w", context.get("paddle_width", 155.0))),
			true,
			paddle_context,
			deps,
			callbacks
		)
		if not bounce_result.is_empty():
			scene.merge(bounce_result, true)
		else:
			_apply_chaos_player_contact_fallback(scene, context, contact)
	else:
		_apply_chaos_player_contact_fallback(scene, context, contact)
	scene["skip_ball_motion_step"] = false
	scene["player_collision_cooldown"] = max(6.0, float(scene.get("player_collision_cooldown", 0.0)))
	return true


func _get_viper_chaos_player_paddle_contact(scene: Dictionary, context: Dictionary) -> Dictionary:
	var ball_size: float = max(1.0, float(context.get("ball_size", 28.6)))
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var ball_rect := Rect2(ball_pos - Vector2(ball_size, ball_size) * 0.5, Vector2(ball_size, ball_size))
	var hitbox_padding: float = float(context.get("hitbox_padding", 5.0))
	var player_pos: Vector2 = _get_vector2(context, "player_pos", Vector2.ZERO)
	var player_size: Vector2 = _get_vector2(
		context,
		"player_paddle_size",
		Vector2(float(context.get("paddle_width", 155.0)), float(context.get("paddle_height", 50.0)))
	)
	if player_size.x <= 0.0 or player_size.y <= 0.0:
		return {}
	var base_rect := Rect2(
		player_pos.x - hitbox_padding,
		player_pos.y - hitbox_padding,
		player_size.x + hitbox_padding * 2.0,
		player_size.y + hitbox_padding * 2.0
	)
	var collision_rect: Rect2 = _resolve_viper_chaos_player_collision_rect(base_rect, ball_rect, context)
	if not collision_rect.intersects(ball_rect):
		return {}
	return {
		"paddle_x": collision_rect.position.x + hitbox_padding,
		"paddle_w": player_size.x,
	}


func _resolve_viper_chaos_player_collision_rect(base_rect: Rect2, ball_rect: Rect2, context: Dictionary) -> Rect2:
	var mirror_offset_x: float = float(context.get("player_paddle_mirror_offset_x", 0.0))
	if abs(mirror_offset_x) <= 0.01:
		return base_rect
	var mirror_rect := Rect2(base_rect.position + Vector2(mirror_offset_x, 0.0), base_rect.size)
	var base_hit: bool = base_rect.intersects(ball_rect)
	var mirror_hit: bool = mirror_rect.intersects(ball_rect)
	if mirror_hit and not base_hit:
		return mirror_rect
	if base_hit and not mirror_hit:
		return base_rect
	if mirror_hit and base_hit:
		var ball_center: Vector2 = ball_rect.get_center()
		if abs(ball_center.x - mirror_rect.get_center().x) < abs(ball_center.x - base_rect.get_center().x):
			return mirror_rect
	return base_rect


func _apply_chaos_player_contact_fallback(scene: Dictionary, context: Dictionary, contact: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var context_vel: Vector2 = _get_vector2(context, "ball_vel", ball_vel)
	if context_vel.length() > ball_vel.length():
		ball_vel = context_vel
	var paddle_x: float = float(contact.get("paddle_x", 0.0))
	var paddle_w: float = max(1.0, float(contact.get("paddle_w", context.get("paddle_width", 155.0))))
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var hit_pos: float = clamp((ball_pos.x - (paddle_x + paddle_w * 0.5)) / (paddle_w * 0.5), -1.0, 1.0)
	var max_angle: float = float(context.get("max_bounce_angle", 60.0))
	var launch_dir := Vector2(0.0, -1.0).rotated(deg_to_rad(hit_pos * max_angle)).normalized()
	var min_speed: float = float(context.get("min_ball_speed", 3.0))
	var max_speed: float = float(context.get("max_ball_speed", 20.0))
	if _is_speed_limit_disabled(context):
		max_speed = INF
	var speed: float = clamp(max(ball_vel.length(), min_speed), min_speed, max_speed)
	scene["ball_vel"] = launch_dir * speed


func _process_stage1_balloon_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var balloon_event: Object = deps.get("stage1_balloon_event", null)
	if balloon_event == null or not balloon_event.has_method("resolve_ball_collision"):
		return
	balloon_event.resolve_ball_collision(scene, context, deps)


func _process_commando_supply_drop_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var supply_drop_state: Object = deps.get("commando_supply_drop_state", null)
	if supply_drop_state == null or not supply_drop_state.has_method("resolve_ball_collision"):
		return
	supply_drop_state.resolve_ball_collision(scene, context, deps)


func _process_commando_firearm_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var firearm_runtime: Object = deps.get("commando_firearm_runtime", null)
	if firearm_runtime == null or not firearm_runtime.has_method("resolve_ball_collision"):
		return
	firearm_runtime.resolve_ball_collision(scene, context, deps)


func _process_stage_background_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background == null or not stage_background.has_method("resolve_ball_collision"):
		return
	stage_background.resolve_ball_collision(scene, context, deps)


func _process_stage6_tetromino_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	if int(context.get("current_stage", 1)) != 6:
		return
	var stage6_tetriser_state: Object = deps.get("stage6_tetriser_state", null)
	if stage6_tetriser_state == null or not stage6_tetriser_state.has_method("resolve_ball_collision"):
		return
	stage6_tetriser_state.resolve_ball_collision(scene, context, deps)


func _process_stage7_akamu_collision(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	if int(context.get("current_stage", 1)) != 7:
		return
	var stage7_akamu_state: Object = deps.get("stage7_akamu_state", null)
	if stage7_akamu_state == null or not stage7_akamu_state.has_method("resolve_ball_collision"):
		return
	stage7_akamu_state.resolve_ball_collision(scene, context, deps)


func _apply_stage_background_ball_motion(
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	fps_scale: float
) -> void:
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background == null:
		return
	if stage_background.has_method("apply_ball_motion"):
		stage_background.apply_ball_motion(scene, context, deps, fps_scale)
		return
	if stage_background.has_method("apply_quake_ball_motion"):
		stage_background.apply_quake_ball_motion(scene, context, deps, fps_scale)


func _build_frame_context(context: Dictionary, deps: Dictionary) -> Dictionary:
	var frame_context: Dictionary = context.duplicate()
	var m7_context := M7Cost.begin(deps) if M7Cost.profile else 0
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime != null and active_item_runtime.has_method("get_ball_collision_context"):
		frame_context.merge(active_item_runtime.get_ball_collision_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.active_item_runtime", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_ball_collision_context"):
		frame_context.merge(mythic_item_runtime.get_ball_collision_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.mythic_item_runtime", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var lingpet_runtime: Object = deps.get("lingpet_egg_runtime", null)
	if lingpet_runtime != null and lingpet_runtime.has_method("get_ball_collision_context"):
		frame_context.merge(lingpet_runtime.get_ball_collision_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.lingpet_runtime", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var viper_jetpack_state: Object = deps.get("viper_jetpack_state", null)
	if (
		str(frame_context.get("selected_character_type", "smasher")) == "viper"
		and viper_jetpack_state != null
		and viper_jetpack_state.has_method("get_ball_collision_context")
	):
		frame_context.merge(viper_jetpack_state.get_ball_collision_context(
			_get_vector2(frame_context, "player_pos", Vector2.ZERO),
			_get_vector2(frame_context, "player_paddle_size", Vector2(155.0, 50.0))
		), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.viper_jetpack_state", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if (
		str(frame_context.get("selected_character_type", "smasher")) == "viper"
		and viper_skill_runtime != null
		and viper_skill_runtime.has_method("get_ball_collision_context")
	):
		frame_context.merge(viper_skill_runtime.get_ball_collision_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.viper_skill_runtime", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state != null and runtime_perk_state.has_method("get_ball_resume_context"):
		frame_context.merge(runtime_perk_state.get_ball_resume_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.runtime_perk_state", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var dash_state: Object = deps.get("dash_state", null)
	if dash_state != null and dash_state.has_method("get_ball_collision_context"):
		frame_context.merge(dash_state.get_ball_collision_context(), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.dash_state", m7_context)
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var warp_gate_state: Object = deps.get("smasher_warp_gate_state", null)
	if warp_gate_state != null and warp_gate_state.has_method("get_ball_collision_context"):
		frame_context.merge(warp_gate_state.get_ball_collision_context(
			_get_vector2(frame_context, "player_pos", Vector2.ZERO),
			_get_vector2(frame_context, "player_paddle_size", Vector2(155.0, 50.0))
		), true)
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.warp_gate_state", m7_context)
	var nimbus_state: Object = deps.get("smasher_nimbus_ride_state", null)
	if nimbus_state != null:
		var nimbus_context: Dictionary = nimbus_state.get_ball_collision_context()
		if nimbus_state.is_airborne():
			frame_context.merge(nimbus_context, true)
		else:
			# Mystic landing is already IDLE. Append its wave without replacing
			# the now-unsealed Warp Gate's independently owned afterimages.
			var wave_rects: Array = nimbus_context.get("warp_gate_afterimage_rects", [])
			if not wave_rects.is_empty():
				var rects: Array = frame_context.get("warp_gate_afterimage_rects", []).duplicate()
				rects.append_array(wave_rects)
				frame_context["warp_gate_afterimage_rects"] = rects
	m7_context = M7Cost.begin(deps) if M7Cost.profile else 0
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_intensity != null:
		if ball_intensity.has_method("get_rally_count"):
			frame_context["ball_rally_count"] = int(ball_intensity.get_rally_count())
			frame_context["rally_count"] = int(ball_intensity.get_rally_count())
		if ball_intensity.has_method("get_last_hit_by"):
			frame_context["last_hit_by"] = str(ball_intensity.get_last_hit_by())
	if m7_context > 0:
		M7Cost.end(deps, "ball.context.ball_intensity", m7_context)
	# 땅굴파기 잠행 중에는 기본 패들이 막지 못한다. 세린 문맥이 쉬는 동안 true 를 싣기
	# 때문에 덮어쓰지 않고 맨 끝에서 거짓만 얹는다(AND).
	var molewang_vision_state: Object = deps.get("molewang_vision_chosik_state", null)
	if (
		molewang_vision_state != null
		and molewang_vision_state.has_method("is_player_guard_available")
		and not bool(molewang_vision_state.is_player_guard_available())
	):
		frame_context["player_guard_available"] = false
	return frame_context


func _build_scene_snapshot(context: Dictionary) -> Dictionary:
	return {
		"ball_pos": _get_vector2(context, "ball_pos", Vector2.ZERO),
		"ball_pos_prev": _get_vector2(
			context,
			"ball_pos_prev",
			_get_vector2(context, "ball_pos", Vector2.ZERO)
		),
		"ball_interp_reset_requested": bool(context.get("ball_interp_reset_requested", false)),
		"perk_fusion_overload_speed_cap": float(context.get("perk_fusion_overload_speed_cap", 0.0)),
		"perk_fusion_overload_speed_cap_frames": float(context.get("perk_fusion_overload_speed_cap_frames", 0.0)),
		"ball_interp_last_physics_usec": int(context.get("ball_interp_last_physics_usec", 0)),
		"ball_render_interpolation_enabled": bool(context.get("ball_render_interpolation_enabled", true)),
		"ball_vel": _get_vector2(context, "ball_vel", Vector2.ZERO),
		"skip_ball_motion_step": bool(context.get("skip_ball_motion_step", false)),
		"ball_impact_boost": float(context.get("ball_impact_boost", 1.0)),
		"ball_boost_decay_rate": float(context.get("ball_boost_decay_rate", 0.975)),
		"ball_min_boost": float(context.get("ball_min_boost", 0.70)),
		"ball_serve_origin": str(context.get("ball_serve_origin", "")),
		"rally_speed_cap_bonus": float(context.get("rally_speed_cap_bonus", 0.0)),
		"player_collision_cooldown": float(context.get("player_collision_cooldown", 0.0)),
		"boss_collision_cooldown": float(context.get("boss_collision_cooldown", 0.0)),
		"vertical_bounce_count": int(context.get("vertical_bounce_count", 0)),
		"ball_spin_strength": float(context.get("ball_spin_strength", 0.0)),
		"ball_spin_direction": int(context.get("ball_spin_direction", 0)),
		"drive_ball_active": bool(context.get("drive_ball_active", false)),
		"drive_hit_boss": bool(context.get("drive_hit_boss", false)),
		"drive_speed_increase": float(context.get("drive_speed_increase", 0.0)),
		"drive_text_timer_frames": float(context.get("drive_text_timer_frames", 0.0)),
		"special_gauge": float(context.get("special_gauge", 0.0)),
		"player_speed": float(context.get("player_speed", 0.0)),
		"boss_vel": float(context.get("boss_vel", 0.0)),
		"commando_bowling_trap_guard_armed": bool(context.get("commando_bowling_trap_guard_armed", false)),
		"commando_bowling_trap_guard_source": str(context.get("commando_bowling_trap_guard_source", "")),
		"commando_bowling_trap_guard_knockback_power": float(context.get("commando_bowling_trap_guard_knockback_power", 0.0)),
		"commando_bowling_trap_guard_stun_frames": float(context.get("commando_bowling_trap_guard_stun_frames", 0.0)),
		"commando_bowling_trap_guard_restore_speed": float(context.get("commando_bowling_trap_guard_restore_speed", 0.0)),
		"commando_suicide_drone_ball_boost_active": bool(context.get("commando_suicide_drone_ball_boost_active", false)),
		"commando_suicide_drone_ball_restore_speed": float(context.get("commando_suicide_drone_ball_restore_speed", 0.0)),
		"commando_suicide_drone_ball_boosted_speed": float(context.get("commando_suicide_drone_ball_boosted_speed", 0.0)),
		"lingpet_wild_roar_ball_boost_active": bool(context.get("lingpet_wild_roar_ball_boost_active", false)),
		"lingpet_wild_roar_ball_restore_speed": float(context.get("lingpet_wild_roar_ball_restore_speed", 0.0)),
		"active_item_aipill_ball_boost_active": bool(context.get("active_item_aipill_ball_boost_active", false)),
		"lingpet_mokrin_ball_boost_active": bool(context.get("lingpet_mokrin_ball_boost_active", false)),
		"viper_knockback_overlay_active": bool(context.get("viper_knockback_overlay_active", false)),
		"ai_mode": str(context.get("ai_mode", "champion")),
		"speed_limit_disabled": bool(context.get("speed_limit_disabled", false)),
		"max_ball_speed": float(context.get("max_ball_speed", 26.0)),
		"power_smash_max_ball_speed": float(context.get("power_smash_max_ball_speed", 35.0)),
		"impact_boost_max_ball_speed": float(context.get("impact_boost_max_ball_speed", 26.0)),
		"fire_weather_max_ball_speed": float(context.get("fire_weather_max_ball_speed", 35.0)),
		"fire_weather_speed_cap_active": bool(context.get("fire_weather_speed_cap_active", false)),
		"smasher_wheel_speed_cap": float(context.get("smasher_wheel_speed_cap", 0.0)),
		"trampoline_launch_speed_cap": float(context.get("trampoline_launch_speed_cap", 0.0)),
		"trampoline_launch_speed_cap_frames": float(context.get("trampoline_launch_speed_cap_frames", 0.0)),
	}


# 바이퍼 연습모드(테스트리그 튜토리얼) 라이브 구간에서 공이 득점 경로로 빠지면
# 점수 대신 재시도로 되돌린다(S5). notify_ball_lost 는 AWAIT_MARSHAL 에서만 true 를
# 반환하므로(완료/비활성/홀드 구간은 false) 본게임 득점은 절대 삼키지 않는다.
# 공은 비활성화만 하고, 연습모드 HUD 업데이트(_stage_held_ball)가 다음 프레임에
# 홀드 지점에 재실체화한다. docs/viper_practice_mode_slice_plan.md §S5.
func _try_intercept_viper_practice_ball_loss(scene: Dictionary, frame_deps: Dictionary) -> bool:
	var practice: Object = frame_deps.get("viper_practice_mode", null)
	if practice == null or not practice.has_method("notify_ball_lost"):
		return false
	if not bool(practice.notify_ball_lost()):
		return false
	scene["ball_active"] = false
	scene["ball_vel"] = Vector2.ZERO
	# 연습모드 재시도는 라운드 리셋 없이 공만 재실체화한다 — 이전 허공환영
	# 환영·락이 남으면 홀드 중에도 그려지고, 재상승 첫 프레임의 보스 AI가
	# 오래된 락을 재사용한다. 여기서 명시적으로 정리한다.
	var void_phantom_state: Object = frame_deps.get("smasher_void_phantom_state", null)
	if void_phantom_state != null and void_phantom_state.has_method("clear_decoys_and_lock"):
		void_phantom_state.clear_decoys_and_lock()
	return true


func _resolve_stage_deps(context: Dictionary, deps: Dictionary) -> Dictionary:
	var resolved: Dictionary = deps.duplicate()
	var current_stage: int = int(context.get("current_stage", 1))
	var router: Object = deps.get("stage_runtime_router", null)
	var stage_background: Object = null
	if router != null and router.has_method("get_module_key"):
		var key: String = str(router.get_module_key(current_stage, "stage_background"))
		if key != "":
			stage_background = deps.get(key, null)
	if stage_background == null:
		stage_background = deps.get("stage_background", null)
	resolved["stage_background"] = stage_background
	return resolved


func _update_ball_effects(scene: Dictionary, fps_scale: float, context: Dictionary, deps: Dictionary) -> void:
	var ball_effects: Object = deps.get("ball_effects", null)
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_effects == null or ball_intensity == null:
		return
	var ball_pos: Vector2 = _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var ball_radius: float = max(
		float(context.get("ball_size", 28.6)) * 0.5,
		float(context.get("ball_render_radius", float(context.get("ball_size", 28.6)) * 0.5))
	)
	var effect_lod_scale: float = ViperAirborneLod.effect_scale(context)
	ball_effects.update_ghost_trail(ball_pos, ball_radius, fps_scale)
	ball_intensity.update_transition(ball_vel, fps_scale)
	ball_effects.update_intensity_particles(
		ball_pos,
		ball_vel,
		fps_scale,
		ball_intensity.calculate(ball_vel),
		ball_intensity.get_current_colors(),
		effect_lod_scale
	)


func _get_power_smash_effective_speed_cap(scene: Dictionary, context: Dictionary, deps: Dictionary = {}) -> float:
	var speed_cap: float = float(context.get("power_smash_max_ball_speed", 35.0))
	if _normalize_league_mode(str(context.get("ai_mode", "champion"))) == "junior":
		speed_cap *= JUNIOR_POWER_SMASH_SPEED_CAP_MULT
	var impact_boost: float = max(1.0, float(scene.get("ball_impact_boost", 1.0)))
	if impact_boost > 1.001:
		speed_cap = max(speed_cap, float(context.get("impact_boost_max_ball_speed", 26.0)))
	speed_cap = max(speed_cap, _get_magnum_grip_speed_cap(deps))
	speed_cap = max(speed_cap, _get_viper_blade_speed_cap(deps))
	if bool(context.get("fire_weather_speed_cap_active", false)):
		speed_cap = min(speed_cap, float(context.get("fire_weather_max_ball_speed", 35.0)))
	# 융합 과부하 일시 캡은 파워스매싱 캡 경로도 관통한다(일반 하드캡 상위).
	var overload_cap: float = float(scene.get("perk_fusion_overload_speed_cap", 0.0))
	if overload_cap > 0.0:
		speed_cap = max(speed_cap, overload_cap)
	return speed_cap


func _normalize_league_mode(ai_mode: String) -> String:
	return BattleSceneConfig.normalize_league_mode(ai_mode)


func _is_speed_limit_disabled(context: Dictionary) -> bool:
	return (
		bool(context.get("speed_limit_disabled", false))
		or bool(context.get("commando_suicide_drone_ball_boost_active", false))
		or bool(context.get("lingpet_wild_roar_ball_boost_active", false))
		or bool(context.get("active_item_aipill_ball_boost_active", false))
		or bool(context.get("lingpet_mokrin_ball_boost_active", false))
	)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BallContextReader.get_vector2(source, key, fallback)


func _get_magnum_grip_speed_cap(deps: Dictionary) -> float:
	var magnum_state: Object = deps.get("smasher_magnum_grip_state", null)
	if magnum_state == null:
		return 0.0
	var cap := 0.0
	if magnum_state.has_method("get_release_hit_speed_cap"):
		cap = max(cap, float(magnum_state.get_release_hit_speed_cap()))
	if magnum_state.has_method("get_pending_release_hit_speed_cap"):
		cap = max(cap, float(magnum_state.get_pending_release_hit_speed_cap()))
	return cap


func _get_viper_blade_speed_cap(deps: Dictionary) -> float:
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if viper_skill_runtime == null or not viper_skill_runtime.has_method("get_blade_hit_speed_cap"):
		return 0.0
	return float(viper_skill_runtime.get_blade_hit_speed_cap())


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
