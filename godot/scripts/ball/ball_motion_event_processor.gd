extends RefCounted

const HudPayload := preload("res://scripts/ball/hud_obstacle_payload_resolver.gd")
const HudBumperDwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
var _hud_payload := HudPayload.new()

const EventCombatIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")
const BallWallBankShotLane := preload("res://scripts/ball/ball_wall_bank_shot_lane.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")

const OVERDRIVE_REFLECTION_EVENTS := {
	"wall": true,
	"hud_obstacle": true,
	"sand_terrain": true,
	"brick_wall": true,
	"trampoline": true,
	"campfire": true,
	"horn_strawberry_field": true,
	"lingpet_bone_barrier": true,
	"holy_barrier": true,
	"adversity_armor": true,
	"player_paddle": true,
	"boss_paddle": true,
	"stage5_danhong_talisman": true,
}

# 벽 뱅크샷 대기(연환팽이·세린 검기)를 자기 처리기가 직접 소비하거나 접는 이벤트. 나머지 이벤트는 공 방향을 바꿨으면
# step_motion 이 대기를 접는다(BallWallBankShotLane 의 대기 소유권 규칙).
const BANK_SHOT_SELF_RESOLVED_EVENTS := {
	"none": true,
	"wall": true,
	"sand_terrain": true,
	"hud_obstacle": true,
	"player_paddle": true,
	"boss_paddle": true,
	"player_scored": true,
	"boss_scored": true,
}

const InstantKillShotRules := preload("res://scripts/ball/instant_kill_shot_rules.gd")

var _character_runtime: Object = PlayerCharacterRuntime.new()


func step_motion(
	scene: Dictionary,
	fps_scale: float,
	context: Dictionary,
	deps: Dictionary,
	callbacks: Dictionary,
	perf_logger: Object = null
) -> String:
	var motion_stepper = deps.get("motion_stepper", null)
	if motion_stepper == null:
		return ""

	var started: int = int(perf_logger.begin_sample()) if perf_logger != null else 0
	var step_context := _build_step_context(context, scene, deps)
	if perf_logger != null:
		perf_logger.finish_sample("ball.motion.context", started)
	started = int(perf_logger.begin_sample()) if perf_logger != null else 0
	var step_result: Dictionary = motion_stepper.step(
		_get_vector2(scene, "ball_pos", Vector2.ZERO),
		_get_vector2(scene, "ball_vel", Vector2.ZERO) * float(scene.get("ball_impact_boost", 1.0)) * fps_scale * float(context.get("ball_motion_step_multiplier", 1.0)),
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		step_context
	)
	if perf_logger != null:
		perf_logger.finish_sample("ball.motion.collision", started)
	started = int(perf_logger.begin_sample()) if perf_logger != null else 0
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	if bool(step_context.get("hud_obstacle_pierce_boss_side", false)):
		_register_hud_pierce_flash(scene, step_context, context, deps)
	# 즉살(2026-10-05): 스텝이 공이 보스를 뚫고 지나가는 것을 봤으면 공 접촉 기록에 후보를 남긴다(표시 전용).
	if step_context.has("instant_kill_pierce_pos"):
		InstantKillShotRules.record_boss_pierce(
			deps,
			_get_vector2(step_context, "instant_kill_pierce_pos", Vector2.ZERO),
			_get_vector2(scene, "ball_vel", Vector2.ZERO)
		)

	var pre_event_vel := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var event: String = str(step_result.get("event", "none"))
	var hud_hits: Object = deps.get("hud_obstacle_hit_state", null)
	if hud_hits != null:
		hud_hits.observe_event(event)
	var outcome := ""
	var overdrive_reflection: bool = OVERDRIVE_REFLECTION_EVENTS.has(event)
	if event == "wall":
		if _process_wall(step_result, scene, context, deps):
			outcome = "rematch"
	elif event == "hud_obstacle":
		_process_hud_obstacle(step_result, scene, context, deps)
	elif event == "sand_terrain":
		_process_sand_terrain(step_result, scene, deps)
	elif event == "brick_wall":
		_process_brick_wall(step_result, scene, context, deps)
	elif event == "trampoline":
		_process_trampoline(step_result, scene, context, deps)
	elif event == "campfire":
		_process_campfire(step_result, scene, context, deps)
	elif event == "horn_strawberry_field":
		_process_horn_strawberry_field(step_result, scene, deps)
	elif event == "lingpet_bone_barrier":
		_process_lingpet_bone_barrier(step_result, scene, deps)
	elif event == "blacksmith_turret":
		_process_blacksmith_turret(step_result, scene, deps)
	elif event == "holy_barrier":
		_process_holy_barrier(step_result, scene, context, deps)
	elif event == "adversity_armor":
		_process_adversity_armor(step_result, scene, deps)
	elif event == "stage4_ure_wave":
		var stage4_state: Object = deps.get("stage4_ponk_skill_state", null) as Object
		if stage4_state != null and stage4_state.has_method("commit_ure_wave_collision"):
			stage4_state.commit_ure_wave_collision(step_result)
	elif event == "stage4_biyeon_wind" or event == "stage4_biyeon_vortex":
		var stage4_state: Object = deps.get("stage4_ponk_skill_state", null) as Object
		if stage4_state != null and stage4_state.has_method("commit_biyeon_collision") and bool(stage4_state.commit_biyeon_collision(step_result)):
			scene["ball_vel"] = _get_vector2(step_result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
			var ball_effects: Object = deps.get("ball_effects", null) as Object
			if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
				var pulse_kind := "biyeon_crosswind_enraged" if bool(step_result.get("enraged", false)) else "biyeon_crosswind"
				ball_effects.register_hit_pulse(
					_get_vector2(step_result, "contact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
					_get_vector2(scene, "ball_vel", Vector2.ZERO),
					0.92 if event == "stage4_biyeon_vortex" else 0.86,
					pulse_kind
				)
			var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
			if audio != null:
				if event == "stage4_biyeon_vortex" and audio.has_method("play_stage4_biyeon_vortex_toss"):
					audio.play_stage4_biyeon_vortex_toss()
				elif audio.has_method("play_stage4_biyeon_wind_curve"):
					audio.play_stage4_biyeon_wind_curve()
		# Redirecting a wind crossing or vortex capture is not a paddle
		# reflection; do not spend overdrive's reflection budget for it.
	elif event == "stage5_danhong_talisman":
		var stage5_state: Object = deps.get("stage5_hongryun_state", null) as Object
		overdrive_reflection = stage5_state != null and stage5_state.has_method("commit_talisman_hit") and bool(stage5_state.commit_talisman_hit(step_result, deps))
		if overdrive_reflection:
			scene["ball_vel"] = _get_vector2(step_result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
			var ball_effects: Object = deps.get("ball_effects", null) as Object
			if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
				ball_effects.register_hit_pulse(scene["ball_pos"], scene["ball_vel"], 0.7, "danhong_talisman")
	elif event == "stage5_mukhyeon_portal" or event == "stage5_mukhyeon_shard":
		var stage5_state: Object = deps.get("stage5_hongryun_state", null) as Object
		if stage5_state != null and stage5_state.has_method("commit_mukhyeon_collision") and bool(stage5_state.commit_mukhyeon_collision(step_result, deps)):
			scene["ball_vel"] = _get_vector2(step_result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
	elif event == "stage7_wind_aura":
		_process_stage7_wind_aura(step_result, scene)
	elif event == "player_paddle" or event == "boss_paddle":
		# 패들 이벤트의 오버드라이브 반사는 이벤트명 선판정이 아니라 실제
		# 반사 커밋 여부로 게이트한다 — 무형화 무시·컨트롤러 부재·빈 결과에서
		# 가짜 반사 통지가 나가지 않도록.
		overdrive_reflection = _process_paddle(step_result, scene, context, deps, callbacks)
		if bool(step_result.get("warp_gate_afterimage_hit", false)):
			overdrive_reflection = false
	elif event == "player_scored":
		_close_perk_fusion_overload_cap(scene)
		if _process_stage2_quake_boss_backstop(scene, context, deps):
			overdrive_reflection = true
		else:
			outcome = "player"
	elif event == "boss_scored":
		_close_perk_fusion_overload_cap(scene)
		outcome = "boss"
	# 벽 뱅크샷 대기 소유권(2026-09-23): 위 처리기가 공 방향을 바꿨으면(아이템 배리어·스테이지 장애물·트램펄린 받기 등)
	# 그 반사가 공을 소유한다. 대기를 접지 않으면 다음 커브 틱이 공을 그 면으로 되돌려 같은 곳에 다시 부딪힌다.
	if not BANK_SHOT_SELF_RESOLVED_EVENTS.has(event):
		BallWallBankShotLane.end_pending_if_redirected(deps, pre_event_vel, _get_vector2(scene, "ball_vel", pre_event_vel))
	if outcome.is_empty() and int(context.get("current_stage", 0)) == 5 and str(context.get("stage_boss_variant", "")) == "mukhyeon":
		var mirror_state: Object = deps.get("stage5_hongryun_state", null) as Object
		if mirror_state != null and mirror_state.has_method("resolve_mukhyeon_player_hits"):
			mirror_state.resolve_mukhyeon_player_hits(context, deps)
	var event_combat: Object = EventCombatIdentity.skill_state(deps)
	if event_combat != null:
		event_combat.restore_defensive_return(event, scene)
	if overdrive_reflection:
		_notify_smasher_overdrive_reflection(
			scene,
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			deps
		)
	if perf_logger != null:
		perf_logger.finish_sample("ball.motion.event." + event, started)
	return outcome


func _process_sand_terrain(step_result: Dictionary, scene: Dictionary, deps: Dictionary) -> void:
	var pre_contact_vel := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	scene["ball_vel"] = _get_vector2(step_result, "ball_vel", pre_contact_vel)
	# 벽 뱅크샷 대기(2026-09-23): 좌우 벽에 붙은 모래 둑은 그 쪽 벽을 대신한다(스테퍼가 벽보다 먼저 판정). 그 쪽에 무장된
	# 소유자가 벽 가속으로 소비하고, 소비가 없으면(위·아래 모래 포함) 방향이 바뀐 반사가 대기를 접는다.
	var sand_side := str(step_result.get("side", ""))
	var bank_shot_result: Dictionary = {}
	if sand_side == "left" or sand_side == "right":
		bank_shot_result = BallWallBankShotLane.consume_at_wall(deps, _get_vector2(scene, "ball_vel", pre_contact_vel), sand_side, pre_contact_vel.length(), float(scene.get("ball_impact_boost", 1.0)))
	if bank_shot_result.is_empty():
		BallWallBankShotLane.end_pending_if_redirected(deps, pre_contact_vel, _get_vector2(scene, "ball_vel", pre_contact_vel))
	else:
		scene.merge(bank_shot_result, true)
	var impact_speed: float = float(step_result.get("impact_speed", scene["ball_vel"].length()))
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_wall_hit"):
		audio.play_wall_hit(impact_speed)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			_get_vector2(scene, "ball_vel", Vector2.ZERO),
			0.42,
			"sand_terrain"
		)


func _process_stage7_wind_aura(step_result: Dictionary, scene: Dictionary) -> void:
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	scene["ball_vel"] = _get_vector2(step_result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))


func _build_step_context(context: Dictionary, scene: Dictionary, deps: Dictionary) -> Dictionary:
	var step_context: Dictionary = {
		"ball_size": float(context.get("ball_size", 28.6)),
		"width": float(context.get("width", 760.0)),
		"height": float(context.get("height", 750.0)),
		"max_step_distance": float(context.get("max_step_distance", 12.0)),
		"player_pos": _get_vector2(context, "player_pos", Vector2.ZERO),
		"player_paddle_size": _get_vector2(context, "player_paddle_size", Vector2.ZERO),
		"boss_pos": _get_vector2(context, "boss_pos", Vector2.ZERO),
		"boss_paddle_size": _get_vector2(context, "boss_paddle_size", Vector2.ZERO),
		"hitbox_padding": float(context.get("hitbox_padding", 5.0)),
		"viper_dark_blade_rising_contact_active": bool(context.get("viper_dark_blade_rising_contact_active", false)),
		"warp_gate_active": bool(context.get("warp_gate_active", false)),
		"player_paddle_mirror_offset_x": float(context.get("player_paddle_mirror_offset_x", 0.0)),
		"warp_gate_afterimage_rects": context.get("warp_gate_afterimage_rects", []),
		"dash_acceleration_active": bool(context.get("dash_acceleration_active", false)),
		"dash_acceleration_width_bonus": maxf(0.0, float(context.get("dash_acceleration_width_bonus", 0.0))),
		"dash_acceleration_height_bonus": maxf(0.0, float(context.get("dash_acceleration_height_bonus", 0.0))),
		"player_collision_cooldown": float(scene.get("player_collision_cooldown", 0.0)),
		"player_guard_available": bool(context.get("player_guard_available", true)),
		"boss_collision_cooldown": float(scene.get("boss_collision_cooldown", 0.0)),
		"stopwatch_score_blocking": bool(context.get("stopwatch_score_blocking", false)),
		"stopwatch_recovery_active": bool(context.get("stopwatch_recovery_active", false)),
		"perk_resume_score_blocking": bool(context.get("perk_resume_score_blocking", false)),
		"lingpet_star_coil_freeze_boss_skill_cd": bool(context.get(
			"lingpet_star_coil_freeze_boss_skill_cd",
			false
		)),
		"weather_event_state": deps.get("weather_event_state", null),
	}
	if int(context.get("current_stage", 1)) == 4 and str(context.get("stage_boss_variant", "")) == "biyeon":
		step_context["stage4_biyeon_state"] = deps.get("stage4_ponk_skill_state", null)
	if int(context.get("current_stage", 1)) == 4 and str(context.get("stage_boss_variant", "")) == "ure":
		step_context["stage4_ure_state"] = deps.get("stage4_ponk_skill_state", null)
	if int(context.get("current_stage", 1)) == 5 and str(context.get("stage_boss_variant", "")) == "danhong":
		step_context["stage5_talisman_state"] = deps.get("stage5_hongryun_state", null)
	if int(context.get("current_stage", 1)) == 5 and str(context.get("stage_boss_variant", "")) == "mukhyeon":
		step_context["stage5_mukhyeon_state"] = deps.get("stage5_hongryun_state", null)
	step_context["stage7_akamu_state"] = deps.get(
		"stage7_akamu_state",
		context.get("stage7_akamu_state", null)
	)
	step_context["stage7_akamu_audio"] = deps.get(
		"audio",
		context.get("stage7_akamu_audio", null)
	)
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime != null and active_item_runtime.has_method("get_ball_collision_context"):
		step_context.merge(active_item_runtime.get_ball_collision_context(), true)
	if (
		step_context.get("stage7_akamu_state", null) != null
		and active_item_runtime != null
		and active_item_runtime.has_method("get_boss_ai_context")
	):
		var active_item_boss_context: Dictionary = active_item_runtime.get_boss_ai_context()
		if active_item_boss_context.has("active_item_tear_gas_cooldown_pause_active"):
			step_context["active_item_tear_gas_cooldown_pause_active"] = active_item_boss_context[
				"active_item_tear_gas_cooldown_pause_active"
			]
		if active_item_boss_context.has("active_item_boss_skill_cooldown_paused"):
			step_context["active_item_boss_skill_cooldown_paused"] = active_item_boss_context[
				"active_item_boss_skill_cooldown_paused"
			]
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_ball_collision_context"):
		step_context.merge(mythic_item_runtime.get_ball_collision_context(), true)
	var lingpet_egg_runtime: Object = deps.get("lingpet_egg_runtime", null)
	if lingpet_egg_runtime != null and lingpet_egg_runtime.has_method("get_ball_collision_context"):
		step_context.merge(lingpet_egg_runtime.get_ball_collision_context(), true)
	if context.has("player_guard_available"):
		step_context["player_guard_available"] = bool(context.get("player_guard_available", true))
	if context.has("viper_dual_glitch_state"):
		step_context["viper_dual_glitch_state"] = str(context.get("viper_dual_glitch_state", "idle"))
	if context.has("viper_dual_glitch_clone_rects"):
		step_context["viper_dual_glitch_clone_rects"] = context.get("viper_dual_glitch_clone_rects", [])
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if (
		not step_context.has("viper_dual_glitch_clone_rects")
		and _is_selected_character(context, "smasher", "viper")
		and viper_skill_runtime != null
		and viper_skill_runtime.has_method("get_ball_collision_context")
	):
		var viper_collision_context: Dictionary = viper_skill_runtime.get_ball_collision_context()
		if viper_collision_context.has("player_guard_available"):
			step_context["player_guard_available"] = bool(viper_collision_context.get("player_guard_available", true))
		if viper_collision_context.has("viper_dual_glitch_state"):
			step_context["viper_dual_glitch_state"] = str(viper_collision_context.get("viper_dual_glitch_state", "idle"))
		if viper_collision_context.has("viper_dual_glitch_clone_rects"):
			step_context["viper_dual_glitch_clone_rects"] = viper_collision_context.get("viper_dual_glitch_clone_rects", [])
	# 월영참/혈영참 관통(사용자 결정 2026-09-20): 검기에 맞아 날아간 공은 보스 쪽 HUD 장애물(스킬카드·활주구슬·카드 캡)을
	# 관통한다. 무장·해제는 viper 런타임(blade_hud_pierce)이 소유하고 여기서는 공 경로(스텝 컨텍스트) 플래그로만 옮긴다
	# (effects 경로 컨텍스트가 아니라 deps 의 런타임을 직접 읽는다). 검출기는 겹침 뒤에만 id 를 보므로 비무장 비용은 없다.
	if viper_skill_runtime != null and viper_skill_runtime.has_method("is_blade_hud_pierce_armed") and bool(viper_skill_runtime.is_blade_hud_pierce_armed()):
		step_context["hud_obstacle_pierce_boss_side"] = true
	if _is_selected_character(context, "smasher", "blacksmith"):
		var blacksmith_shield_state: Object = deps.get("blacksmith_thor_shield_state", null)
		if blacksmith_shield_state != null and blacksmith_shield_state.has_method("get_ball_collision_context"):
			step_context.merge(blacksmith_shield_state.get_ball_collision_context(step_context), true)
		# 벼리 화차(2026-10-06): 보스가 친 공만 몸으로 받는다. 마지막 타자가 비었으면 서브한 쪽이다
		# (ball_update_controller 의 last_hit_by 폴백과 같다).
		var blacksmith_turret_state: Object = deps.get("blacksmith_turret_state", null)
		if blacksmith_turret_state != null and blacksmith_turret_state.has_method("get_ball_collision_context"):
			var turret_ball_owner := str(context.get("last_hit_by", "")).strip_edges().to_lower()
			if turret_ball_owner == "":
				turret_ball_owner = str(scene.get("ball_serve_origin", context.get("ball_serve_origin", ""))).strip_edges().to_lower()
			step_context.merge(blacksmith_turret_state.get_ball_collision_context(turret_ball_owner), true)
	if context.has("hud_obstacles"):
		step_context["hud_obstacles"] = context["hud_obstacles"]
	# 땅굴파기 잠행 중에는 기본 패들이 막지 못한다. 위 세린 분기가 쉬는 동안 true 를 다시
	# 실으므로 맨 끝에서 거짓만 얹는다(AND). 쌍영분신·토르 방패 분기는 그대로다.
	var molewang_vision_state: Object = deps.get("molewang_vision_chosik_state", null)
	if (
		molewang_vision_state != null
		and molewang_vision_state.has_method("is_player_guard_available")
		and not bool(molewang_vision_state.is_player_guard_available())
	):
		step_context["player_guard_available"] = false
	return step_context


func _is_selected_character(context: Dictionary, fallback: String, target: String) -> bool:
	var value: Variant = context.get("selected_character_type", fallback)
	if str(value).strip_edges() == "":
		return false
	return _character_runtime.normalize(value) == target


func _process_wall(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> bool:
	var controller = deps.get("wall_bounce_controller", null)
	if controller == null:
		return false
	var impact_pos: Vector2 = _get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	var result: Dictionary = controller.process(
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		float(scene.get("ball_impact_boost", 1.0)),
		str(step_result.get("side", "")),
		impact_pos,
		float(context.get("height", 750.0)),
		{
			"audio": deps.get("audio", null),
			"impact_effects": deps.get("impact_effects", null),
			"ball_effects": deps.get("ball_effects", null),
			"stage_background": deps.get("stage_background", null),
			"feedback": deps.get("feedback", null),
			"dalji_vision_chosik_state": deps.get("dalji_vision_chosik_state", null),
			"viper_skill_runtime": deps.get("viper_skill_runtime", null),
		}
	)
	scene.merge(result, true)
	if not bool(result.get("rematch_requested", false)):
		_record_highlight_wall_hit(impact_pos, deps)
		_notify_power_smash_wall_bounce(step_result, deps)
		_apply_chargebag_wall_gauge(scene, context, deps)
		# 황금 궤적: 해소된 벽 바운스마다 정확 1회 — 0 지급이어도 부산물
		# 런타임의 캡/쿼리 상태는 전진한다(캡 클램프·라운드 잔여는 런타임
		# award 트랜잭션이 소유).
		var fusion_runtime: Object = deps.get("runtime_perk_state", null)
		if fusion_runtime != null and fusion_runtime.has_method("award_perk_fusion_wall_bounce_gold"):
			var awarded_gold: int = int(fusion_runtime.award_perk_fusion_wall_bounce_gold({}, deps))
			# 패들 타구 골드와 같은 볼 스냅샷 채널로 누적값을 반환해야 HUD와
			# 스테이지 클리어 정산 owner가 다음 타구를 기다리지 않고 갱신된다.
			if awarded_gold > 0 and fusion_runtime.has_method("get_runtime_perk_gold_total"):
				scene["runtime_perk_gold"] = int(fusion_runtime.get_runtime_perk_gold_total())
	return bool(result.get("rematch_requested", false))


func _process_holy_barrier(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var reflected_vel := Vector2(ball_vel.x, -abs(ball_vel.y))
	var whip_state: Object = deps.get("stage1_dalji_whip_skill_state", null)
	if whip_state != null and whip_state.has_method("register_player_hit"):
		var whip_result: Dictionary = whip_state.register_player_hit(reflected_vel, context)
		if not whip_result.is_empty():
			reflected_vel = _get_vector2(whip_result, "ball_vel", reflected_vel)
			scene["ball_impact_boost"] = float(whip_result.get("ball_impact_boost", scene.get("ball_impact_boost", 1.0)))
			scene["ball_boost_decay_rate"] = float(whip_result.get("ball_boost_decay_rate", scene.get("ball_boost_decay_rate", 0.975)))
			scene["ball_min_boost"] = float(whip_result.get("ball_min_boost", scene.get("ball_min_boost", 0.70)))
			if bool(whip_result.get("whip_deactivated", false)):
				scene["stage1_dalji_whip_controls_speed"] = false
	scene["ball_vel"] = reflected_vel
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))

	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_wall_hit"):
		audio.play_wall_hit(abs(ball_vel.y))

	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	if active_item_runtime != null and active_item_runtime.has_method("notify_holy_barrier_hit"):
		active_item_runtime.notify_holy_barrier_hit(_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)))
	_register_ball_hit_pulse(step_result, scene, deps, "holy_barrier", 0.72)


func _process_horn_strawberry_field(step_result: Dictionary, scene: Dictionary, deps: Dictionary) -> void:
	var original_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var built := bool(step_result.get("built", true))
	scene["ball_vel"] = _get_vector2(step_result, "ball_vel", original_vel)
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))

	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime != null and mythic_item_runtime.has_method("notify_horn_strawberry_field_hit"):
		mythic_item_runtime.notify_horn_strawberry_field_hit(
			int(step_result.get("barrier_id", 0)),
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			deps
		)
	_register_ball_hit_pulse(step_result, scene, deps, "horn_strawberry_field", 0.72 if built else 0.38)


func _process_lingpet_bone_barrier(step_result: Dictionary, scene: Dictionary, deps: Dictionary) -> void:
	var original_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var built := bool(step_result.get("built", true))
	var next_vel := _get_vector2(step_result, "ball_vel", original_vel)
	scene["ball_vel"] = next_vel
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))

	var lingpet_runtime: Object = deps.get("lingpet_egg_runtime", null)
	if lingpet_runtime != null and lingpet_runtime.has_method("notify_lingpet_bone_barrier_hit"):
		lingpet_runtime.notify_lingpet_bone_barrier_hit(
			int(step_result.get("barrier_id", 0)),
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			next_vel,
			built,
			deps.get("registry", null)
		)
	_register_ball_hit_pulse(step_result, scene, deps, "lingpet_bone_barrier", 0.72 if built else 0.38)


# 벼리 화차(2026-10-06): 원본처럼 공을 화차 상자 위로 올려 곧장 위로 돌려보내고 마지막 타자를 플레이어로 바꾼다.
# 화차는 그때마다 체력 1 을 잃는다(0 이면 그 자리에서 무너진다).
func _process_blacksmith_turret(step_result: Dictionary, scene: Dictionary, deps: Dictionary) -> void:
	scene["ball_vel"] = _get_vector2(step_result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	var intensity: Object = deps.get("ball_intensity", null)
	if intensity != null and intensity.has_method("register_hit"):
		intensity.register_hit("player")
	var turret_state: Object = deps.get("blacksmith_turret_state", null)
	if turret_state != null and turret_state.has_method("notify_ball_hit"):
		turret_state.notify_ball_hit(_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)), deps)
	_register_ball_hit_pulse(step_result, scene, deps, "blacksmith_turret", 0.72)


func _process_adversity_armor(step_result: Dictionary, scene: Dictionary, deps: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var reflected_y: float = -max(abs(ball_vel.y), 8.0)
	scene["ball_vel"] = Vector2(ball_vel.x, reflected_y)
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	# 역경의갑주 배리어는 built 상태를 쓰지 않는다(무적 게이팅만; 펄스 0.78 고정).
	# 형제 처리기(뿔딸기 장판·링펫 뼈 배리어)에서 복붙된 4번째 built 인자는
	# 3인자 계약(impact_pos, ball_vel, deps)에 없어 런타임 크래시였다.
	if mythic_item_runtime != null and mythic_item_runtime.has_method("notify_adversity_armor_barrier_hit"):
		mythic_item_runtime.notify_adversity_armor_barrier_hit(
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
			ball_vel,
			deps
		)
	_register_ball_hit_pulse(step_result, scene, deps, "adversity_armor", 0.78)


# 관통 접촉 표시(2026-09-20): 관통 중인 공이 보스 쪽 장애물과 겹치는 프레임에 그 장애물의 접촉 펄스만 남긴다
# (hud_obstacle_feedback 테두리 발광). 반사·페이로드·눌림·군집 스트릭은 없다. 무장 프레임에만 돌고 장애물 수는 한 자리.
func _register_hud_pierce_flash(scene: Dictionary, step_context: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var hits: Object = deps.get("hud_obstacle_hit_state", null)
	if hits == null or not hits.has_method("register_pierce"):
		return
	var ball_pos := _get_vector2(scene, "ball_pos", Vector2.ZERO)
	var half := float(step_context.get("ball_size", 28.6)) * 0.5
	var now_msec := int(context.get("current_msec", Time.get_ticks_msec()))
	for obstacle in step_context.get("hud_obstacles", []):
		if not (obstacle is Dictionary):
			continue
		var obstacle_id := str(obstacle.get("id", ""))
		if not HudBumperDwell.is_boss_side(obstacle_id):
			continue
		var overlapping := false
		if str(obstacle.get("shape", "")) == "circle":
			var reach := float(obstacle.get("radius", 0.0)) + half
			overlapping = ball_pos.distance_squared_to(obstacle.get("center", Vector2.INF)) < reach * reach
		else:
			overlapping = Rect2(obstacle.get("rect", Rect2())).grow(half).has_point(ball_pos)
		if overlapping:
			hits.register_pierce(obstacle_id, now_msec)


func _process_hud_obstacle(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var velocity := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var normal := _get_vector2(step_result, "normal", Vector2.UP)
	var impact_speed := absf(velocity.dot(normal))
	var reflected := velocity - 2.0 * velocity.dot(normal) * normal
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	var hits: Object = deps.get("hud_obstacle_hit_state", null)
	if hits != null:
		hits.register_hit(str(step_result.get("obstacle_id", "")), int(context.get("current_msec", Time.get_ticks_msec())))
	var obstacle_id := str(step_result.get("obstacle_id", ""))
	var big_orb := HudBumperDwell.is_big_orb(obstacle_id)
	var obstacle_center := _get_vector2(step_result, "obstacle_center", Vector2.INF)
	var obstacle_radius := float(step_result.get("obstacle_radius", 0.0))
	if big_orb:
		reflected = reflected.normalized() * minf(reflected.length() * 1.3, float(context.get("max_ball_speed", 36.0)))
		# 플레이어 쪽 큰 구슬(기력·활주)에서 아래로 향하는 반사는 실점으로 이어진다 → 초식구슬처럼
		# 중앙 쪽 대각선 위로(사용자 결정 2026-09-16). 보스 오브는 무변.
		if HudBumperDwell.is_player_big_orb(obstacle_id) and obstacle_center != Vector2.INF:
			reflected = HudBumperDwell.compute_player_orb_updraft(reflected, normal, obstacle_center, float(context.get("width", 760.0)))
	var dwell: Object = deps.get("hud_bumper_dwell_state", null)
	var pocket_roll: Dictionary = {}
	if HudBumperDwell.is_skill_orb(obstacle_id) and obstacle_center != Vector2.INF:
		# 초식구슬 = 스프링: 전장 중앙 쪽 대각선 위로 발사(속력 보존). 군집 하단에 맞은
		# 공이 아래로 떨어져 실점하던 경우를 막는다(사용자 결정 2026-09-16).
		reflected = HudBumperDwell.compute_skill_orb_launch(reflected, normal, obstacle_center, float(context.get("width", 760.0)))
		# 맨 오른쪽 초식구슬은 어떤 접촉이든 위로(피드백26-5): 발사가 구슬 안쪽을 향해 물리 반사로
		# 남았고 그 반사가 아래를 향하면 구슬 테두리 굴림으로 바깥 위 45°까지 굴러 나간다.
		if reflected.y > 0.0 and dwell != null and dwell.has_method("begin_pocket_roll") 				and obstacle_id == HudBumperDwell.rightmost_skill_orb_id(context.get("hud_obstacles", [])):
			pocket_roll = HudBumperDwell.build_orb_rim_roll(_get_vector2(scene, "ball_pos", Vector2.ZERO), reflected.length(), float(context.get("ball_size", 28.6)) * 0.5, obstacle_center, obstacle_radius, float(context.get("width", 760.0)))
	# 군집 갇힘 탈출(사용자 결정 2026-09-16): 패들 없이 HUD 장애물만 5회 연속이면 이번 접촉의
	# 방출을 바꾼다. 기력구슬 주머니(허브+초식구슬 고리 환대) 안이면 눌림 뒤 허브 테두리 굴림으로
	# 열린 끝까지 나가고(dwell 소유), 그 밖(복도 등)은 전장 중앙 쪽으로 1회 발사한다. 스트릭은
	# 여기서 다시 세므로 옛 A9 20회 보정(hits.apply_escape)은 도달 불가 → 더는 부르지 않는다.
	if pocket_roll.is_empty() and hits != null and int(hits.get("consecutive_hits")) >= HudBumperDwell.CLUSTER_ESCAPE_HITS:
		hits.set("consecutive_hits", 0)
		var contact := _get_vector2(scene, "ball_pos", Vector2.ZERO)
		if HudBumperDwell.is_dwell_target(obstacle_id) and dwell != null and dwell.has_method("begin_pocket_roll"):
			pocket_roll = HudBumperDwell.build_pocket_roll(contact, reflected.length(), float(context.get("ball_size", 28.6)) * 0.5, context.get("hud_obstacles", []))
		if pocket_roll.is_empty():
			reflected = HudBumperDwell.compute_cluster_escape(reflected, normal, velocity, contact, float(context.get("width", 760.0)), float(context.get("height", 750.0)))
	# 액티브 아이템 트레이 밑면(사용자 결정 2026-09-17): 밑면 반사는 우측 아래 구석으로 떨어져 실점하므로
	# 트레이 아래 모서리로 빠져나가 좌측 상단(전장 중앙 쪽 위) 대각선으로 랜덤 각 발사한다.
	if HudBumperDwell.is_item_tray(obstacle_id):
		var tray_launch: Dictionary = HudBumperDwell.build_item_tray_underside_launch(reflected, normal, HudBumperDwell.item_tray_union_rect(context.get("hud_obstacles", [])), float(context.get("ball_size", 28.6)) * 0.5, float(context.get("width", 760.0)))
		if not tray_launch.is_empty():
			scene["ball_pos"] = tray_launch.ball_pos
			reflected = tray_launch.ball_vel
	# 피드백29-3: 스킬카드·액티브 아이템 HUD 의 세로면 반사도 벽처럼 좌우 왕복 계수에 들어가고 수평 정체 보정을 받는다
	# (가로 법선일 때만). 주머니 굴림은 dwell 이 속도를 소유하므로 제외.
	var wall_controller: Object = deps.get("wall_bounce_controller", null)
	if pocket_roll.is_empty() and wall_controller != null and wall_controller.has_method("process_hud_side_bounce"):
		reflected = _get_vector2(wall_controller.process_hud_side_bounce(reflected, normal, int(context.get("current_msec", Time.get_ticks_msec()))), "ball_vel", reflected)
	# 벽 뱅크샷 대기(2026-09-23, 사용자 보고 "액티브 아이템 슬롯에 맞으면 튕기지 않고 계속 미끄러진다"): 대기 중 커브는
	# 매 프레임 방향을 설정하므로, 여기서 정리하지 않으면 다음 틱이 반사된 공을 같은 장애물로 되돌린다.
	# 액티브 아이템 트레이(슬롯·캡·백월)는 그쪽 벽을 대신한다. 그 쪽에 무장된 소유자가 1회 벽 가속으로 소비하고
	# (밑면은 위에서 정한 모서리 위치를 두고 발사 방향만 레인 출구가 된다), 다른 쪽에 무장됐으면 대기만 접는다.
	# 그 밖의 HUD 장애물(기력·활주 구슬, 초식구슬, 보스 구슬·카드·캡)은 자기 반사·눌림·방출을 그대로 두고 대기만 접는다
	# (큰 구슬은 자체 +30%·상승 방출이 있어 벽 가속을 겹치지 않는다). 세린 관통 공은 보스 쪽 장애물에서 이벤트가 없다.
	if HudBumperDwell.is_item_tray(obstacle_id):
		var tray_x := obstacle_center.x if obstacle_center != Vector2.INF else _get_vector2(scene, "ball_pos", Vector2.ZERO).x
		var tray_side := "right" if tray_x >= float(context.get("width", 760.0)) * 0.5 else "left"
		var bank_shot_result: Dictionary = BallWallBankShotLane.consume_at_wall(deps, reflected, tray_side, velocity.length(), float(scene.get("ball_impact_boost", 1.0)))
		if bank_shot_result.is_empty():
			BallWallBankShotLane.end_pending_all(deps)
		else:
			scene.merge(bank_shot_result, true)
			reflected = _get_vector2(bank_shot_result, "ball_vel", reflected)
	else:
		BallWallBankShotLane.end_pending_all(deps)
	scene["ball_vel"] = reflected
	# 피드백28 A2(2026-09-17): 풍운천선무 반격 공이 보스 대신 HUD 장애물(스킬카드·아이템 트레이 등)에 먼저 닿으면 벽 판정이
	# 아니라서 회선(빙글빙글)이 걸리지 않고 힘없이 떨어졌다. 무장된 회선 권리는 보스 가드와 같은 방식으로 여기서 소비한다
	# (눌림 채널을 타는 큰 구슬·초식구슬은 방출 속도가 dwell 소유라 제외). 무장이 없으면 notify 가 빈 결과라 무변.
	if not HudBumperDwell.is_dwell_target(obstacle_id) and _is_smasher_wheel_rebound_armed(deps):
		_notify_smasher_wheel_boss_guard(scene, context, deps)
	var payload := {"applied": [], "snapshot": {}}
	if bool(context.get("combat_phase_active", false)):
		var payload_context := context.duplicate()
		payload_context["ball_snapshot"] = scene
		payload = _hud_payload.resolve(obstacle_id, str(context.get("last_hit_by", "")), payload_context, deps)
		scene.merge(payload.snapshot, true)
	# 큰 구슬 3종은 즉시 반사 대신 8프레임 눌림(sink→hold→spring)을 탄다. 확정된 반사
	# 속도는 dwell 이 보관했다가 방출 프레임에 싣고, 그동안 공은 skip 소유 채널에 있다.
	# (이전의 2프레임 전역 히트스톱은 공만 머무는 dwell 로 대체됐다.)
	# 초식구슬도 같은 소유 채널로 짧은 스프링 눌림(6px·6f)을 탄다. 주머니 굴림이면 눌림 뒤 방출
	# 대신 허브 테두리 굴림(계획된 방출 속도는 dwell 이 보관).
	if HudBumperDwell.is_dwell_target(obstacle_id) and dwell != null and dwell.has_method("begin"):
		if pocket_roll.is_empty():
			dwell.begin(obstacle_id, _get_vector2(scene, "ball_pos", Vector2.ZERO), normal, _get_vector2(scene, "ball_vel", reflected), obstacle_center, obstacle_radius)
		else:
			dwell.begin_pocket_roll(obstacle_id, _get_vector2(scene, "ball_pos", Vector2.ZERO), normal, pocket_roll, obstacle_center, obstacle_radius)
		scene["ball_vel"] = Vector2.ZERO
		scene["skip_ball_motion_step"] = true
	var applied: bool = not payload.applied.is_empty()
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_wall_hit"):
		audio.play_wall_hit(impact_speed)
	if applied and audio != null and audio.has_method("play_gauge_full"):
		audio.play_gauge_full()
	_register_ball_hit_pulse(step_result, scene, deps, "hud_obstacle", 1.0 if applied else 0.58)


func _process_brick_wall(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	scene["ball_vel"] = Vector2(ball_vel.x * 0.8, -abs(ball_vel.y))
	scene["ball_pos"] = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))

	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	var hit_result: Dictionary = {}
	if active_item_runtime != null and active_item_runtime.has_method("notify_brick_wall_hit"):
		hit_result = active_item_runtime.notify_brick_wall_hit(
			int(step_result.get("wall_index", -1)),
			_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
		)

	var audio: Object = deps.get("audio", null)
	if audio != null:
		if bool(hit_result.get("destroyed", false)) and audio.has_method("play_brick_wall_destroy"):
			audio.play_brick_wall_destroy()
		elif audio.has_method("play_wall_hit"):
			audio.play_wall_hit(abs(ball_vel.y))

	if bool(hit_result.get("destroyed", false)):
		var feedback: Object = deps.get("feedback", null)
		if feedback != null and feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(0.035, 1.1)
	_apply_chargebag_wall_gauge(scene, context, deps)
	_register_ball_hit_pulse(step_result, scene, deps, "brick_wall", 0.58)


func _process_trampoline(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var ball_pos: Vector2 = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	# Any trampoline contact is a successful player-side floor save: release
	# the Dalji whip like the holy barrier / lingpet guard precedents, or the
	# still-active whip flips the launch back down every frame (launch-nullify
	# recapture loop that defers the floor loss until the mat expires). Keep
	# the trampoline's own velocities — the whip guard-counter clamp would
	# swallow the slingshot launch overspeed.
	var whip_state: Object = deps.get("stage1_dalji_whip_skill_state", null)
	if whip_state != null and whip_state.has_method("register_player_hit"):
		var whip_result: Dictionary = whip_state.register_player_hit(ball_vel, context)
		if bool(whip_result.get("whip_deactivated", false)):
			scene["stage1_dalji_whip_controls_speed"] = false
	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	var hit_result: Dictionary = {}
	if active_item_runtime != null and active_item_runtime.has_method("notify_trampoline_hit"):
		hit_result = active_item_runtime.notify_trampoline_hit(
			int(step_result.get("trampoline_index", -1)),
			ball_pos,
			ball_vel
		)
	scene["ball_pos"] = ball_pos

	var audio: Object = deps.get("audio", null)
	var phase: String = str(hit_result.get("phase", ""))
	if phase == "catch" or phase == "sinking" or phase == "hold":
		scene["ball_vel"] = _get_vector2(hit_result, "ball_vel", ball_vel)
		if phase == "catch" and audio != null and audio.has_method("play_trampoline_catch"):
			audio.play_trampoline_catch()
		return

	# "launch" — and the defensive fallback when the runtime is missing.
	var launch_velocity: Vector2 = _get_vector2(hit_result, "bounce_velocity", Vector2(ball_vel.x, -max(abs(ball_vel.y), 9.0)))
	scene["ball_vel"] = launch_velocity
	# The slingshot launch may exceed the global ball speed cap by up to 30%;
	# raise the cap key consumed by ball_frame_motion_controller so the
	# per-frame clamp does not silently swallow the overspeed. The frames TTL
	# keeps the opened cap alive across the frame boundary (schema + snapshot
	# whitelist) until ball_frame_motion_controller ticks it out.
	scene["trampoline_launch_speed_cap"] = max(
		float(scene.get("trampoline_launch_speed_cap", 0.0)),
		launch_velocity.length()
	)
	scene["trampoline_launch_speed_cap_frames"] = max(
		float(scene.get("trampoline_launch_speed_cap_frames", 0.0)),
		float(hit_result.get("launch_speed_cap_frames", 0.0))
	)
	if audio != null:
		if audio.has_method("play_trampoline_bounce"):
			audio.play_trampoline_bounce(abs(_get_vector2(scene, "ball_vel", Vector2.ZERO).y))
		elif audio.has_method("play_wall_hit"):
			audio.play_wall_hit(abs(ball_vel.y))
	_register_ball_hit_pulse(step_result, scene, deps, "trampoline", 0.66)


func _process_campfire(step_result: Dictionary, scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var ball_vel: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var ball_pos: Vector2 = _get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	# Like the other player-side floor saves, extinguishing the campfire must
	# release Dalji's ball control so it cannot flip the committed reflection
	# back downward on the next frame.
	var whip_state: Object = deps.get("stage1_dalji_whip_skill_state", null)
	if whip_state != null and whip_state.has_method("register_player_hit"):
		var whip_result: Dictionary = whip_state.register_player_hit(ball_vel, context)
		if bool(whip_result.get("whip_deactivated", false)):
			scene["stage1_dalji_whip_controls_speed"] = false

	var active_item_runtime: Object = deps.get("active_item_runtime", null)
	var hit_result: Dictionary = {}
	if active_item_runtime != null and active_item_runtime.has_method("notify_campfire_hit"):
		hit_result = active_item_runtime.notify_campfire_hit(
			int(step_result.get("campfire_index", -1)),
			_get_vector2(step_result, "impact_pos", ball_pos)
		)

	scene["ball_pos"] = ball_pos
	scene["ball_vel"] = Vector2(ball_vel.x * 0.85, -maxf(absf(ball_vel.y), 8.0))
	var destroyed: bool = bool(hit_result.get("destroyed", false))
	var audio: Object = deps.get("audio", null)
	if audio != null:
		if destroyed and audio.has_method("play_molotov_explosion"):
			audio.play_molotov_explosion()
		elif destroyed and audio.has_method("play_brick_wall_destroy"):
			audio.play_brick_wall_destroy()
		elif audio.has_method("play_wall_hit"):
			audio.play_wall_hit(absf(ball_vel.y))
	if destroyed:
		var feedback: Object = deps.get("feedback", null)
		if feedback != null and feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(0.035, 1.0)
	_register_ball_hit_pulse(step_result, scene, deps, "campfire", 0.68)


func _process_paddle(
	step_result: Dictionary,
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary,
	callbacks: Dictionary
) -> bool:
	var controller = deps.get("paddle_bounce_controller", null)
	if controller == null:
		return false
	if not bool(step_result.get("is_player", false)) and _is_stage7_boss_ball_intangible(context, deps):
		# 아카무 무형화: 보스 패들 접촉 이벤트를 정상 반사 처리 전에 통째로
		# 무시한다(속도 보존·훅 미호출·점수 이벤트 없음).
		return false
	var wall_controller = deps.get("wall_bounce_controller", null)
	if wall_controller != null and wall_controller.has_method("register_paddle_hit"):
		wall_controller.register_paddle_hit()
	var paddle_context: Dictionary = context.duplicate()
	paddle_context.merge(scene, true)
	for key in [
		"warp_gate_afterimage_hit",
		"warp_gate_afterimage_id",
		"warp_gate_afterimage_source",
		"viper_dual_glitch_clone_hit",
		"viper_dual_glitch_clone_index",
		"viper_dual_glitch_clone_side",
		"blacksmith_thor_shield_hit",
		"blacksmith_thor_shield_rect",
		"blacksmith_thor_shield_gauge_gain",
		"blacksmith_umbrella_open",
		"blacksmith_umbrella_gauge_gain",
	]:
		if step_result.has(key):
			paddle_context[key] = step_result[key]
	var is_afterimage_hit := bool(step_result.get("warp_gate_afterimage_hit", false))
	var bounce_deps: Dictionary = _build_afterimage_bounce_deps(deps, str(step_result.get("warp_gate_afterimage_source", "warp_gate"))) if is_afterimage_hit else deps
	var result: Dictionary = controller.bounce(
		float(step_result.get("paddle_x", 0.0)),
		float(step_result.get("paddle_w", context.get("paddle_width", 155.0))),
		bool(step_result.get("is_player", false)),
		paddle_context,
		bounce_deps,
		callbacks
	)
	scene.merge(result, true)
	if result.is_empty():
		return false
	if bool(step_result.get("is_player", false)):
		# 플레이어 반사(패들·분신·잔상)가 공을 새로 소유한다: 벽 전 재타격은 대기 중인 벽 뱅크샷을 접는다(연환팽이 포함.
		# 세린 검기 레인은 post-hit 핸들러가 이미 통째로 비운다). 접지 않으면 커브가 반사된 공을 다시 벽 쪽으로 돌린다.
		BallWallBankShotLane.end_pending_all(deps)
		_record_highlight_paddle_hit(true, step_result, result, context, deps)
		if is_afterimage_hit:
			_consume_warp_gate_afterimage(step_result, scene, context, deps)
			return true
		# 풍운천선무 회선 권리는 이번 초식의 반격 공에만 붙는다. 같은 접촉이
		# 실제 천선무 타격이었으면(= controller.bounce 안에서 consume_ball_hit 가
		# 벽력추진은 활주 패들 접촉에서 직접 추첨하므로, 이 선행 훅은 기존
		# 저장 데이터와 호출부를 위한 무해한 호환 알림으로만 남긴다.
		if not bool(result.get("smasher_wheel_hit", false)):
			_release_smasher_wheel_rebound_arm(deps)
		_apply_perk_fusion_thunder_drive_after_dash_bounce(
			step_result,
			scene,
			context,
			deps
		)
		_try_activate_perk_fusion_spellbreaker_guard(step_result, scene, context, deps)
		_notify_perk_fusion_paddle_skill_edges(result, deps)
		# 벽력유성 발사: 우클릭 유지 상태로 받아친 타구가 곧 발사다. 위 훅들이
		# 끝난 뒤(= scene["ball_vel"]가 이번 타구의 최종 나가는 속도로 확정된
		# 뒤) 시도해야 "맞은 각도로 발사" 계약이 성립한다.
		_try_launch_smasher_overdrive(scene, context, deps)
		# 허공환영 발사: 벽력유성과 같은 접촉-발동 계열이지만 좌클릭+↓ 커맨드라
		# 버튼이 겹치지 않는다. 환영은 이번 타구의 최종 나가는 속도를 복제하므로
		# 위 훅들이 모두 끝난 뒤에 시도해야 실제 공과 같은 각/속력으로 갈라진다.
		_try_launch_smasher_void_phantom(scene, context, deps)
		return true
	if not bool(result.get("normal_boss_bounce_committed", false)):
		return false
	_record_highlight_paddle_hit(false, step_result, result, context, deps)
	_restore_perk_fusion_thunder_drive_after_boss_guard(scene, deps)
	# 벽 전 보스 가드도 대기를 접는다(연환팽이 포함): 되돌아오는 공을 커브가 다시 보스 쪽 장애물로 몰지 않게. 복원보다
	# 먼저 접어야 연환팽이가 접힐 때 넘긴 타격 전 속도(누적 +50% 팽이 가속 제거)가 바로 이 가드에서 적용된다.
	BallWallBankShotLane.end_pending_all(deps)
	_restore_dalji_vision_wall_boost_after_boss_guard(scene, deps)
	# 보스가 가드하면 벽력추진 효과 종료. 커밋된 정상 보스 반사만 인정한다
	# (아카무 무형화 / 빈 결과는 위에서 이미 걸러졌다). reset() 이후의
	# _notify_smasher_overdrive_reflection 은 비활성 조기반환이라 무해하다.
	_notify_smasher_overdrive_boss_guard(deps)
	# 풍운천선무는 반대로 보스 가드에서 끝나지 않는다: 반격 공이 곧장 낙하하는
	# 대신 회선으로 감겨 내려갔다가 다시 솟구친다(발동당 1회). 같은
	# normal_boss_bounce_committed 판정을 공유한다.
	_notify_smasher_wheel_boss_guard(scene, context, deps)
	_notify_stage7_boss_paddle_hit(scene, context, deps)
	return true


func _record_highlight_wall_hit(impact_pos: Vector2, deps: Dictionary) -> void:
	var recorder: Object = deps.get("victory_highlight_recorder", null)
	if recorder != null and recorder.has_method("record_wall_hit"):
		recorder.record_wall_hit(impact_pos)


func _record_highlight_paddle_hit(
	is_player: bool,
	step_result: Dictionary,
	result: Dictionary,
	context: Dictionary,
	deps: Dictionary
) -> void:
	var recorder: Object = deps.get("victory_highlight_recorder", null)
	if recorder == null:
		return
	var impact_pos: Vector2 = _get_vector2(step_result, "impact_pos", Vector2.ZERO)
	var skill_tag: String = _resolve_highlight_skill_tag(step_result, result, context) if is_player else ""
	if is_player and recorder.has_method("record_player_hit"):
		recorder.record_player_hit(impact_pos, skill_tag)
	elif not is_player and recorder.has_method("record_boss_hit"):
		recorder.record_boss_hit(impact_pos, skill_tag)


func _resolve_highlight_skill_tag(
	step_result: Dictionary,
	result: Dictionary,
	context: Dictionary
) -> String:
	if bool(step_result.get("warp_gate_afterimage_hit", false)):
		return str(step_result.get("warp_gate_afterimage_source", "warp_gate"))
	var explicit_tag: String = str(result.get("skill_tag", context.get("last_player_skill_tag", "")))
	if not explicit_tag.is_empty():
		return explicit_tag
	if bool(result.get("smasher_wheel_hit", false)):
		return "smasher_wheel"
	if bool(step_result.get("viper_dual_glitch_clone_hit", false)):
		return "viper_dual_glitch"
	if bool(result.get("commando_bowling_trap_guard_hit", false)):
		return "commando_bowling_trap"
	if bool(step_result.get("blacksmith_thor_shield_hit", false)):
		return "blacksmith_thor_shield"
	if bool(context.get("dash_active", false)):
		return "dash"
	return ""


func _build_afterimage_bounce_deps(deps: Dictionary, source: String = "warp_gate") -> Dictionary:
	var bounce_deps: Dictionary = deps.duplicate()
	if source == "nimbus_wave":
		bounce_deps["nimbus_wave_hit"] = true
	if source == "nimbus_ride":
		bounce_deps["nimbus_trail_hit"] = true
	bounce_deps["player_skill_input_locked"] = true
	# 잔영은 일반 반사 물리만 빌린다. 이미 대기 중인 한미량 초식도 이 가상
	# 패들 접촉을 실제 플레이어 접촉으로 소비하면 안 된다.
	for key in [
		"power_state",
		"skill_state",
		"smasher_cleanse_state",
		"smasher_magnum_grip_state",
		"smasher_wheel_state",
		"smasher_void_phantom_state",
	]:
		bounce_deps.erase(key)
	return bounce_deps


func _consume_warp_gate_afterimage(
	step_result: Dictionary,
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary
) -> void:
	var source := str(step_result.get("warp_gate_afterimage_source", "warp_gate"))
	var state_key := "smasher_nimbus_ride_state" if source in ["nimbus_ride", "nimbus_wave"] else "smasher_warp_gate_state"
	var state: Object = deps.get(state_key, null)
	var impact_pos: Vector2 = _get_vector2(
		step_result,
		"impact_pos",
		_get_vector2(scene, "ball_pos", Vector2.ZERO)
	)
	if source == "nimbus_wave":
		# 운폭낙하 장막은 맞은 조각(항목 id = 조각 고정 키) 둘레만 흩어지고 남은 장막은 계속 받아친다.
		if state != null and state.has_method("consume_wave_hit"):
			state.consume_wave_hit(int(step_result.get("warp_gate_afterimage_id", -1)), impact_pos)
		return
	if state == null or not state.has_method("consume_afterimage_hit"):
		return
	state.consume_afterimage_hit(
		int(step_result.get("warp_gate_afterimage_id", -1)),
		impact_pos,
		int(context.get("warp_gate_afterimage_time_msec", -1))
	)


# 실제 활주 중 플레이어 패들 반사 직후 15%를 한 번 추첨한다.
# 성공 시 발동 직전 유효속도를 보관하고 +80% 캡을 열며, 정상 보스 가드에서 복구한다.
func _apply_perk_fusion_thunder_drive_after_dash_bounce(
	step_result: Dictionary,
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary
) -> void:
	if not _is_player_dash_active(deps):
		return
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if (
		fusion_runtime == null
		or not fusion_runtime.has_method("can_trigger_perk_fusion_dash_paddle_speed_boost")
		or not bool(fusion_runtime.can_trigger_perk_fusion_dash_paddle_speed_boost())
		or not fusion_runtime.has_method("try_trigger_perk_fusion_dash_paddle_speed_boost")
	):
		return
	# 유효속도 공간 계약: 커밋된 랠리 보정 캡으로 먼저 정규화한 뒤 ×배수 —
	# 그래야 임팩트 부스트 유무와 무관하게 결과가 정확히 "유효캡 × 배수"다.
	var boost: float = maxf(1.0, float(scene.get("ball_impact_boost", 1.0)))
	var effective_cap: float = float(scene.get("max_ball_speed", 26.0))
	if boost > 1.001:
		effective_cap = float(scene.get("impact_boost_max_ball_speed", effective_cap))
	var velocity: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var effective_speed: float = velocity.length() * boost
	var restore_effective_speed := minf(effective_speed, effective_cap)
	if restore_effective_speed <= 0.001:
		return
	var roll_unit := randf()
	if context.has("perk_fusion_thunder_drive_roll_unit"):
		roll_unit = clampf(float(context.get("perk_fusion_thunder_drive_roll_unit", 1.0)), 0.0, 1.0)
	var activation: Dictionary = fusion_runtime.try_trigger_perk_fusion_dash_paddle_speed_boost(
		roll_unit,
		restore_effective_speed
	)
	if not bool(activation.get("triggered", false)):
		return
	var multiplier := maxf(1.0, float(activation.get("speed_multiplier", 1.0)))
	var target_effective := restore_effective_speed * multiplier
	scene["ball_vel"] = velocity.normalized() * (target_effective / boost)
	scene["perk_fusion_overload_speed_cap"] = target_effective
	scene["perk_fusion_overload_speed_cap_frames"] = 180.0
	_trigger_perk_fusion_thunder_drive_vfx(step_result, scene, deps)


func _restore_perk_fusion_thunder_drive_after_boss_guard(
	scene: Dictionary,
	deps: Dictionary
) -> void:
	var restore_effective_speed := 0.0
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if (
		fusion_runtime != null
		and fusion_runtime.has_method("consume_perk_fusion_boss_guard_restore_effective_speed")
	):
		restore_effective_speed = maxf(
			0.0,
			float(fusion_runtime.consume_perk_fusion_boss_guard_restore_effective_speed())
		)
	if restore_effective_speed > 0.001:
		var velocity: Vector2 = _get_vector2(scene, "ball_vel", Vector2.ZERO)
		if velocity.length_squared() > 0.0001:
			var boost := maxf(1.0, float(scene.get("ball_impact_boost", 1.0)))
			scene["ball_vel"] = velocity.normalized() * (restore_effective_speed / boost)
	_close_perk_fusion_overload_cap(scene)


# 벽 뱅크샷 소유자(연환팽이·세린 검기) 전부에서 복원 속도를 소비한다. 둘 다 있으면 더 낮은 쪽(먼저 맞은 타격 전 속도).
func _restore_dalji_vision_wall_boost_after_boss_guard(
	scene: Dictionary,
	deps: Dictionary
) -> void:
	var restore_effective_speed := 0.0
	for state: Object in BallWallBankShotLane.owners(deps, "consume_boss_guard_wall_speed_restore_effective_speed"):
		var owner_restore := maxf(0.0, float(state.consume_boss_guard_wall_speed_restore_effective_speed()))
		if owner_restore > 0.001:
			restore_effective_speed = owner_restore if restore_effective_speed <= 0.001 else minf(restore_effective_speed, owner_restore)
	if restore_effective_speed <= 0.001:
		return
	var velocity := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	if velocity.length_squared() <= 0.0001:
		return
	var impact_boost := maxf(1.0, float(scene.get("ball_impact_boost", 1.0)))
	scene["ball_vel"] = velocity.normalized() * (restore_effective_speed / impact_boost)


func _try_activate_perk_fusion_spellbreaker_guard(
	step_result: Dictionary,
	scene: Dictionary,
	context: Dictionary,
	deps: Dictionary
) -> void:
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if (
		fusion_runtime == null
		or not fusion_runtime.has_method("can_activate_perk_fusion_spellbreaker_guard")
		or not bool(fusion_runtime.can_activate_perk_fusion_spellbreaker_guard())
		or not fusion_runtime.has_method("try_activate_perk_fusion_spellbreaker_guard")
	):
		return
	var roll_unit := randf()
	if context.has("perk_fusion_spellbreaker_guard_roll_unit"):
		roll_unit = clampf(float(context.get("perk_fusion_spellbreaker_guard_roll_unit", 1.0)), 0.0, 1.0)
	var player_pos := _get_vector2(context, "player_pos", Vector2(302.5, 700.0))
	var player_size := Vector2(
		maxf(1.0, float(context.get("player_paddle_width", 155.0))),
		maxf(1.0, float(context.get("player_paddle_height", 50.0)))
	)
	var activation: Dictionary = fusion_runtime.try_activate_perk_fusion_spellbreaker_guard(
		roll_unit,
		player_pos + player_size * 0.5
	)
	if not bool(activation.get("triggered", false)):
		return
	var impact_pos := _get_vector2(
		step_result,
		"impact_pos",
		_get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", player_pos))
	)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(impact_pos, _get_vector2(scene, "ball_vel", Vector2.ZERO), 0.9, "spellbreaker_guard")


func _is_player_dash_active(deps: Dictionary) -> bool:
	var dash_state: Object = deps.get("dash_state", null)
	if dash_state == null:
		return false
	if dash_state.has_method("is_active"):
		return bool(dash_state.is_active())
	if dash_state.has_method("get_snapshot"):
		var snapshot: Dictionary = dash_state.get_snapshot()
		return bool(snapshot.get("active", false))
	return false


func _trigger_perk_fusion_thunder_drive_vfx(
	step_result: Dictionary,
	scene: Dictionary,
	deps: Dictionary
) -> void:
	var impact_pos := _get_vector2(
		step_result,
		"impact_pos",
		_get_vector2(step_result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	)
	var velocity := _get_vector2(scene, "ball_vel", Vector2.ZERO)
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null and ball_effects.has_method("register_hit_pulse"):
		ball_effects.register_hit_pulse(impact_pos, velocity, 1.0, "thunder_drive")
	var impact_effects: Object = deps.get("impact_effects", null)
	if impact_effects == null:
		return
	if impact_effects.has_method("create_thunder_drive_burst"):
		impact_effects.create_thunder_drive_burst(impact_pos, velocity)
		return
	if impact_effects.has_method("create_energy_explosion"):
		impact_effects.create_energy_explosion(impact_pos, 0.9, 1.0)
	if impact_effects.has_method("spawn_hit_particles"):
		impact_effects.spawn_hit_particles(
			impact_pos,
			Color(0.36, 0.92, 1.0),
			velocity,
			1.0,
			velocity.length()
		)


func _close_perk_fusion_overload_cap(scene: Dictionary) -> void:
	scene["perk_fusion_overload_speed_cap"] = 0.0
	scene["perk_fusion_overload_speed_cap_frames"] = 0.0


# 패들 소유 파워스매싱/드라이브 활성화 에지 → 융합 스킬 사용 훅(잔향 등)
# 1회 통지. 에지 플래그는 패들 컨트롤러 결과가 소유한다.
func _notify_perk_fusion_paddle_skill_edges(result: Dictionary, deps: Dictionary) -> void:
	if not bool(result.get("power_activated", false)) and not bool(result.get("drive_activated", false)):
		return
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if fusion_runtime != null and fusion_runtime.has_method("notify_perk_fusion_skill_used"):
		fusion_runtime.notify_perk_fusion_skill_used()


func _is_stage7_boss_ball_intangible(context: Dictionary, deps: Dictionary) -> bool:
	if int(context.get("current_stage", 1)) != 7:
		return false
	var state: Object = deps.get("stage7_akamu_state", null)
	return (
		state != null
		and state.has_method("is_boss_ball_intangible")
		and bool(state.is_boss_ball_intangible())
	)


func _notify_stage7_boss_paddle_hit(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	if int(context.get("current_stage", 1)) != 7:
		return
	var state: Object = deps.get("stage7_akamu_state", null)
	if state == null or not state.has_method("handle_boss_paddle_hit"):
		return
	state.handle_boss_paddle_hit(scene, context, deps)


func _process_stage2_quake_boss_backstop(scene: Dictionary, context: Dictionary, deps: Dictionary) -> bool:
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background == null or not stage_background.has_method("resolve_quake_boss_backstop"):
		return false
	return bool(stage_background.resolve_quake_boss_backstop(scene, context, deps))


func _apply_chargebag_wall_gauge(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("apply_chargebag_wall_bounce_gauge"):
		return
	var current_gauge: float = float(scene.get("special_gauge", context.get("special_gauge", 0.0)))
	var wall_context: Dictionary = context.duplicate()
	wall_context.merge(scene, true)
	if not wall_context.has("gauge_max"):
		wall_context["gauge_max"] = float(context.get("gauge_max", context.get("special_gauge_max", 500.0)))
	if not wall_context.has("gauge_charge_per_hit"):
		wall_context["gauge_charge_per_hit"] = float(context.get("gauge_charge_per_hit", 50.0))
	if not wall_context.has("selected_character_type"):
		wall_context["selected_character_type"] = str(context.get("selected_character_type", "smasher"))
	var next_gauge: float = float(mythic_item_runtime.apply_chargebag_wall_bounce_gauge(current_gauge, wall_context, deps))
	if not is_equal_approx(next_gauge, current_gauge):
		scene["special_gauge"] = next_gauge


func _notify_power_smash_wall_bounce(step_result: Dictionary, deps: Dictionary) -> void:
	var power_state: Object = deps.get("power_state", null)
	if power_state == null or not power_state.has_method("notify_wall_bounce"):
		return
	power_state.notify_wall_bounce(str(step_result.get("side", "")))


func _notify_smasher_overdrive_reflection(scene: Dictionary, impact_pos: Vector2, deps: Dictionary) -> void:
	var state: Object = deps.get("smasher_overdrive_state", null)
	if state == null or not state.has_method("notify_ball_reflected"):
		return
	state.notify_ball_reflected(_get_vector2(scene, "ball_vel", Vector2.ZERO), impact_pos)


# 벽력유성은 "우클릭 유지 + 플레이어 타구" 시점에 발사된다(파워스매싱과 동일한
# 접촉-시점 발동 계약). 게이지 차감은 스냅샷되는 scene dict 에 반영해야 한다 —
# ball_update_controller 가 프레임 끝에 scene 의 모든 키를 owner 로 되쓰므로
# owner 만 갱신하면 그대로 환불된다(볼-패스 owner-스냅샷 스탯 환불 트랩).
func _try_launch_smasher_overdrive(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var state: Object = deps.get("smasher_overdrive_state", null)
	if state == null or not state.has_method("try_launch_on_player_hit"):
		return
	if str(context.get("selected_character_type", "smasher")) != "smasher":
		return
	var launch_context: Dictionary = context.duplicate()
	launch_context.merge(scene, true)
	var result: Dictionary = state.try_launch_on_player_hit(
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		launch_context,
		deps
	)
	if not bool(result.get("launched", false)):
		return
	if result.has("special_gauge"):
		scene["special_gauge"] = float(result.get("special_gauge", scene.get("special_gauge", 0.0)))
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if fusion_runtime != null and fusion_runtime.has_method("notify_perk_fusion_skill_used"):
		fusion_runtime.notify_perk_fusion_skill_used()


# 허공환영도 볼-패스 접촉 발동이라 게이지 차감은 스냅샷되는 scene dict 에
# 반영해야 한다 — owner 만 갱신하면 프레임 끝 apply_snapshot 이 되쓰면서
# 환불된다(볼-패스 owner-스냅샷 스탯 환불 트랩).
func _try_launch_smasher_void_phantom(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	var state: Object = deps.get("smasher_void_phantom_state", null)
	if state == null or not state.has_method("try_launch_on_player_hit"):
		return
	if str(context.get("selected_character_type", "smasher")) != "smasher":
		return
	var launch_context: Dictionary = context.duplicate()
	launch_context.merge(scene, true)
	var result: Dictionary = state.try_launch_on_player_hit(
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		launch_context,
		deps
	)
	if not bool(result.get("launched", false)):
		return
	if result.has("ball_pos"):
		scene["ball_pos"] = _get_vector2(result, "ball_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO))
	# 기만 비행 감속(-40%). 게이지와 같은 이유로 scene 에 써야 한다 — owner 만
	# 갱신하면 프레임 끝 apply_snapshot 이 원래 속도로 되쓴다. 원속 복원은 보스
	# 가드 반사(paddle_bounce_controller)가 소유한다.
	if result.has("ball_vel"):
		scene["ball_vel"] = _get_vector2(result, "ball_vel", _get_vector2(scene, "ball_vel", Vector2.ZERO))
	if result.has("skip_ball_motion_step"):
		scene["skip_ball_motion_step"] = bool(result.get("skip_ball_motion_step", false))
	if result.has("special_gauge"):
		scene["special_gauge"] = float(result.get("special_gauge", scene.get("special_gauge", 0.0)))
	var fusion_runtime: Object = deps.get("runtime_perk_state", null)
	if fusion_runtime != null and fusion_runtime.has_method("notify_perk_fusion_skill_used"):
		fusion_runtime.notify_perk_fusion_skill_used()


func _notify_smasher_overdrive_boss_guard(deps: Dictionary) -> void:
	var state: Object = deps.get("smasher_overdrive_state", null)
	if state == null or not state.has_method("notify_boss_guard"):
		return
	state.notify_boss_guard()


# ⚠️덕타이핑 동적 호출이라 파서가 인자 수를 검증하지 못한다. 형제 훅
# (_notify_smasher_overdrive_boss_guard 는 무인자)에서 호출문을 복붙하지 말 것 —
# 이쪽은 (ball_pos, context, deps) 3인자 계약이다.
func _notify_smasher_wheel_boss_guard(scene: Dictionary, context: Dictionary, deps: Dictionary) -> void:
	if str(context.get("selected_character_type", "smasher")) != "smasher":
		return
	var state: Object = deps.get("smasher_wheel_state", null)
	if state == null or not state.has_method("notify_boss_guard_rebound"):
		return
	var result: Dictionary = state.notify_boss_guard_rebound(
		_get_vector2(scene, "ball_pos", Vector2.ZERO),
		{
			# 가드 직후의 리턴 속도가 회선의 "원래 속도" 기준점이다 —
			# 여기서 감속했다가 회선 끝에 이 값으로 되돌아온다.
			"ball_vel": _get_vector2(scene, "ball_vel", Vector2.ZERO),
			"ball_impact_boost": float(scene.get("ball_impact_boost", 1.0)),
			"width": float(context.get("width", 760.0)),
			"height": float(context.get("height", 750.0)),
		},
		deps
	)
	if result.is_empty():
		return
	scene.merge(result, true)


# 회선이 이미 도는 중(is_rebound_active)이면 HUD 접촉으로 끝내지 않는다(notify 는 2차 가드로 해석해 종료시키므로).
func _is_smasher_wheel_rebound_armed(deps: Dictionary) -> bool:
	var state: Object = deps.get("smasher_wheel_state", null)
	if state == null or not state.has_method("is_rebound_armed") or not state.has_method("is_rebound_active"):
		return false
	return bool(state.is_rebound_armed()) and not bool(state.is_rebound_active())


func _release_smasher_wheel_rebound_arm(deps: Dictionary) -> void:
	var state: Object = deps.get("smasher_wheel_state", null)
	if state == null or not state.has_method("notify_player_bounce_rebound_release"):
		return
	state.notify_player_bounce_rebound_release()


func _register_ball_hit_pulse(
	step_result: Dictionary,
	scene: Dictionary,
	deps: Dictionary,
	kind: String,
	intensity: float
) -> void:
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects == null or not ball_effects.has_method("register_hit_pulse"):
		return
	ball_effects.register_hit_pulse(
		_get_vector2(step_result, "impact_pos", _get_vector2(scene, "ball_pos", Vector2.ZERO)),
		_get_vector2(scene, "ball_vel", Vector2.ZERO),
		intensity,
		kind
	)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BallContextReader.get_vector2(source, key, fallback)
