extends RefCounted

const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const BossEnragedTransformationCues := preload("res://scripts/status/boss_enraged_transformation_cues.gd")

const GAUGE_MAX := 500.0
const STAGE1_BUTTERFLY_GAUGE_GAIN := 200.0

# 탑 분노 전투 시작 변신의 소리·화면 흔들림(진행도 경계 검출 상태라 컨트롤러가 하나를 들고 있다).
var enraged_transformation_cues: Object = BossEnragedTransformationCues.new()


func update(delta: float, context: Dictionary, deps: Dictionary) -> Dictionary:
	var fps_scale: float = delta * 60.0
	var now_msec: int = int(context.get("current_msec", Time.get_ticks_msec()))
	var dash_snapshot: Dictionary = _get_dictionary(context, "dash_snapshot")
	var dash_token_max: int = int(dash_snapshot.get("max_tokens", 1))
	var loop_audio_allowed: bool = _is_loop_audio_allowed(context, deps)
	var effect_deps: Dictionary = deps
	if not loop_audio_allowed:
		effect_deps = deps.duplicate()
		effect_deps["audio"] = null

	var feedback = deps.get("feedback", null)
	if feedback != null:
		feedback.update(delta, dash_token_max)
		_push_odins_eye_cinematic_shake(feedback, deps.get("mythic_item_runtime", null), now_msec)
		_publish_cheongringwi_vision_quake_shake(
			feedback,
			deps.get("cheongringwi_vision_chosik_state", null)
		)
	# 실점 파단은 feedback 유무와 무관하게 자기 시계를 돌려야 한다(공백 프레임 금지).
	# feedback 이 있으면 리셋 직후인 이 자리에서 결정적 오프셋을 민다 — 아래
	# hitstop 게이트보다 위라 게이트가 열려도 정확히 한 번만 틱한다.
	_update_score_concede_breach(delta, feedback, deps)
	# 즉살 연출 시계(2026-10-05): 파단과 같은 자리(feedback 리셋 직후, hitstop 게이트 위)라 득점판 중에도 정확히 한 번 돈다.
	_update_instant_kill(delta, feedback, deps)
	# 탑 분노 전투 시작 변신(2026-10-07): 떨림·폭발 소리와 화면 흔들림. 파단·즉살과 같은 자리(feedback 리셋 직후, hitstop
	# 게이트 위)라 프레임마다 돈다. 변신은 서브 대기 중이라 반복음 정리로 비운 effect_deps 가 아니라 원래 audio 를 준다.
	enraged_transformation_cues.update(float(context.get("boss_enraged_transformation_progress", -1.0)), feedback, deps.get("audio", null))
	# 득점의 손맛 실험(B): 무너짐 판정·연출 시계. 파단과 같은 자리(feedback 리셋 직후, hitstop 게이트 위)라
	# 결정적 셰이크가 프레임당 한 번만 밀린다. 게이트가 닫힌 프레임에는 게임플레이 판정만 쉰다.
	_update_scoring_feel(delta, context, effect_deps, bool(context.get("short_hitstop_active", false)))

	var audio = deps.get("audio", null)
	if audio != null:
		audio.update(delta)
		if loop_audio_allowed and audio.has_method("sync_dash_delay"):
			audio.sync_dash_delay(_is_dash_recovery_audio_active(dash_snapshot))
		elif not loop_audio_allowed:
			GameplayLoopAudioCleanup.stop_all(audio, true)

	# Keep cooldown/feedback maintenance above this gate exactly once. Existing
	# autonomous FX hosts keep their own lifetime clocks; skill owners do not tick.
	if bool(context.get("short_hitstop_active", false)):
		_update_hitstop_particles(delta, deps, loop_audio_allowed)
		return {}

	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("update"):
		status_effect_state.update(fps_scale, context, effect_deps)

	_merge_active_item_boss_skill_pause(context, deps.get("active_item_runtime", null))

	var stage1_balloon_event = deps.get("stage1_balloon_event", null)
	if stage1_balloon_event != null and stage1_balloon_event.has_method("update"):
		stage1_balloon_event.update(delta, context, effect_deps)

	var stage1_boss_variant: String = _normalize_stage1_boss_variant(context.get("stage1_boss_variant", deps.get("stage1_boss_variant", "dalji")))
	var gaksital_cooldown_state = deps.get("stage1_gaksital_boss_skill_cooldown_state", null)
	var sanjeok_state: Object = deps.get("tower_sanjeok_combat_state")
	if sanjeok_state != null:
		sanjeok_state.update(fps_scale, context, effect_deps)
	elif stage1_boss_variant == "gaksi" \
			and gaksital_cooldown_state != null \
			and gaksital_cooldown_state.has_method("update"):
		var active_item_runtime = deps.get("active_item_runtime", null)
		if active_item_runtime != null and active_item_runtime.has_method("get_boss_ai_context"):
			context.merge(active_item_runtime.get_boss_ai_context(), true)
		gaksital_cooldown_state.update(fps_scale, context, effect_deps)
	elif stage1_boss_variant == "podo":
		var active_item_runtime = deps.get("active_item_runtime", null)
		if active_item_runtime != null and active_item_runtime.has_method("get_boss_ai_context"):
			context.merge(active_item_runtime.get_boss_ai_context(), true)
		var pododaejang_cooldown_state = deps.get("stage1_pododaejang_boss_skill_cooldown_state", null)
		if pododaejang_cooldown_state != null and pododaejang_cooldown_state.has_method("update"):
			pododaejang_cooldown_state.update(fps_scale, context, effect_deps)
		var arrest_rope_state = deps.get("stage1_pododaejang_arrest_rope_skill_state", null)
		if arrest_rope_state != null and arrest_rope_state.has_method("update"):
			var arrest_rope_result: Dictionary = arrest_rope_state.update(fps_scale, context, effect_deps)
			context.merge(arrest_rope_result, true)
	elif stage1_boss_variant == "dalji":
		var dalji_cooldown_state = deps.get("stage1_dalji_boss_skill_cooldown_state", null)
		if dalji_cooldown_state != null and dalji_cooldown_state.has_method("update"):
			var active_item_runtime = deps.get("active_item_runtime", null)
			if active_item_runtime != null and active_item_runtime.has_method("get_boss_ai_context"):
				context.merge(active_item_runtime.get_boss_ai_context(), true)
			dalji_cooldown_state.update(fps_scale, context, effect_deps)

	var stage2_boss_skill_state = deps.get("stage2_boss_skill_state", null)
	var stage2_boss_skill_result: Dictionary = {}
	var monkey: Object = deps.get("tower_monkey_combat_state")
	if monkey != null:
		context["event_combat_encounter_id"] = "monkey_forest"
		var monkey_pause := bool(context.get("active_item_boss_skill_cooldown_paused", false))
		var monkey_active_items: Object = deps.get("active_item_runtime")
		if monkey_active_items != null and monkey_active_items.has_method("get_boss_ai_context"):
			context.merge(monkey_active_items.get_boss_ai_context(), true)
		if status_effect_state != null and status_effect_state.has_method("get_boss_ai_context"):
			context.merge(status_effect_state.get_boss_ai_context(), true)
		context["active_item_boss_skill_cooldown_paused"] = monkey_pause or bool(context.get("active_item_boss_skill_cooldown_paused", false))
		_merge_score_context(context, deps.get("score_state"))
		stage2_boss_skill_result = monkey.update(fps_scale, context, effect_deps)
		context.merge(stage2_boss_skill_result, true)
	if stage2_boss_skill_state != null and stage2_boss_skill_state.has_method("update"):
		_merge_score_context(context, deps.get("score_state", null))
		stage2_boss_skill_result = stage2_boss_skill_state.update(delta, context, effect_deps)
		context.merge(stage2_boss_skill_result, true)

	var stage3_boss_skill_state = deps.get("stage3_boss_skill_state", null)
	var stage3_boss_skill_result: Dictionary = {}
	if stage3_boss_skill_state != null and stage3_boss_skill_state.has_method("update"):
		_merge_score_context(context, deps.get("score_state", null))
		stage3_boss_skill_result = stage3_boss_skill_state.update(delta, context, effect_deps)
		context.merge(stage3_boss_skill_result, true)

	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	var stage5_hongryun_result: Dictionary = {}
	if (
		int(context.get("current_stage", 1)) == 5
		and stage5_hongryun_state != null
		and stage5_hongryun_state.has_method("update")
	):
		_merge_score_context(context, deps.get("score_state", null))
		stage5_hongryun_result = stage5_hongryun_state.update(delta, context, effect_deps)
		context.merge(stage5_hongryun_result, true)

	var stage5_hongryun_fire_machine_event: Object = deps.get("stage5_hongryun_fire_machine_event", null)
	var stage5_hongryun_fire_machine_result: Dictionary = {}
	if (
		int(context.get("current_stage", 1)) == 5
		and stage5_hongryun_fire_machine_event != null
		and stage5_hongryun_fire_machine_event.has_method("update")
	):
		stage5_hongryun_fire_machine_result = stage5_hongryun_fire_machine_event.update(delta, context, effect_deps)
		context.merge(stage5_hongryun_fire_machine_result, true)

	var stage6_tetriser_state: Object = deps.get("stage6_tetriser_state", null)
	var stage6_tetriser_result: Dictionary = {}
	if (
		int(context.get("current_stage", 1)) == 6
		and stage6_tetriser_state != null
		and stage6_tetriser_state.has_method("update")
	):
		_merge_score_context(context, deps.get("score_state", null))
		stage6_tetriser_result = stage6_tetriser_state.update(delta, context, effect_deps)
		context.merge(stage6_tetriser_result, true)

	var stage7_akamu_state: Object = deps.get("stage7_akamu_state", null)
	var stage7_akamu_result: Dictionary = {}
	if (
		int(context.get("current_stage", 1)) == 7
		and stage7_akamu_state != null
		and stage7_akamu_state.has_method("update")
	):
		_merge_score_context(context, deps.get("score_state", null))
		stage7_akamu_result = stage7_akamu_state.update(delta, context, effect_deps)
		context.merge(stage7_akamu_result, true)

	var stage8_minotaur_state: Object = deps.get("stage8_minotaur_state", null)
	var stage8_minotaur_result: Dictionary = {}
	if (
		int(context.get("current_stage", 1)) == 8
		and stage8_minotaur_state != null
		and stage8_minotaur_state.has_method("update")
	):
		_merge_score_context(context, deps.get("score_state", null))
		stage8_minotaur_result = stage8_minotaur_state.update(delta, context, effect_deps)
		context.merge(stage8_minotaur_result, true)

	var drive_text_timer_frames: float = max(
		0.0,
		float(context.get("drive_text_timer_frames", 0.0)) - fps_scale
	)

	var ball_pos: Vector2 = _get_vector2(context, "ball_pos", Vector2.ZERO)
	var power_state = deps.get("power_state", null)
	if power_state != null:
		power_state.update_text_timer(fps_scale)
		power_state.update_effects(
			fps_scale,
			ball_pos,
			bool(context.get("ball_active", false)),
			float(context.get("ball_size", 0.0)),
			context
		)

	# 벽력유성은 발동 즉시 시작한 지면 유성과 독립 하프 컷인을 같은 상태에서 병행 갱신한다.
	var overdrive_state: Object = deps.get("smasher_overdrive_state", null)
	if _needs_effect_update(overdrive_state) and overdrive_state.has_method("update_effects"):
		overdrive_state.update_effects(fps_scale, context, effect_deps)

	var plasma_state: Object = deps.get("smasher_plasma_state", null)
	if _needs_effect_update(plasma_state) and plasma_state.has_method("update_effects"):
		plasma_state.update_effects(fps_scale, context, effect_deps)

	var recovery_state: Object = deps.get("smasher_recovery_state", null)
	if _needs_effect_update(recovery_state) and recovery_state.has_method("update_effects"):
		recovery_state.update_effects(fps_scale, context, effect_deps)

	var cleanse_state: Object = deps.get("smasher_cleanse_state", null)
	if _needs_effect_update(cleanse_state) and cleanse_state.has_method("update_effects"):
		cleanse_state.update_effects(fps_scale, context, effect_deps)

	var warp_gate_state: Object = deps.get("smasher_warp_gate_state", null)
	if _needs_effect_update(warp_gate_state) and warp_gate_state.has_method("update_effects"):
		warp_gate_state.update_effects(fps_scale, context, effect_deps)
	if audio != null and audio.has_method("sync_warp_gate_loop") and warp_gate_state != null and warp_gate_state.has_method("is_active"):
		audio.sync_warp_gate_loop(loop_audio_allowed and bool(warp_gate_state.is_active()))

	var wheel_state: Object = deps.get("smasher_wheel_state", null)
	if _needs_effect_update(wheel_state) and wheel_state.has_method("update_effects"):
		wheel_state.update_effects(fps_scale, context, effect_deps)
	if audio != null and audio.has_method("sync_smasher_wheel_loop") and wheel_state != null and wheel_state.has_method("is_active"):
		audio.sync_smasher_wheel_loop(loop_audio_allowed and bool(wheel_state.is_active()))

	# 허공환영 팝 파티클은 초식이 끝난 뒤에도 남은 수명만큼 재생돼야 해서
	# 공 경로가 아니라 이펙트 경로에서 돈다(공 경로는 active 게이트에 걸린다).
	var void_phantom_state: Object = deps.get("smasher_void_phantom_state", null)
	if _needs_effect_update(void_phantom_state) and void_phantom_state.has_method("update_effects"):
		void_phantom_state.update_effects(fps_scale)

	# 피드백26-2: 근두운 초식(천뢰반격·뇌령주) 발사·비행·폭발은 owner/registry 가 있는 이펙트 경로에서 돈다.
	var nimbus_skill_runtime: Object = deps.get("smasher_nimbus_skill_runtime", null)
	if _needs_effect_update(nimbus_skill_runtime) and nimbus_skill_runtime.has_method("update_effects"):
		nimbus_skill_runtime.update_effects(fps_scale, context, effect_deps)

	var magnum_state: Object = deps.get("smasher_magnum_grip_state", null)
	if _needs_effect_update(magnum_state) and magnum_state.has_method("update_effects"):
		magnum_state.update_effects(fps_scale, now_msec, context)
	if audio != null and audio.has_method("sync_magnum_grip") and magnum_state != null and magnum_state.has_method("is_active"):
		audio.sync_magnum_grip(loop_audio_allowed and bool(magnum_state.is_active()))

	var dash_spirit_state: Object = deps.get("smasher_dash_spirit_state", null)
	if _needs_effect_update(dash_spirit_state) and dash_spirit_state.has_method("update_effects"):
		dash_spirit_state.update_effects(fps_scale)

	var shield_kiting_state: Object = deps.get("smasher_shield_kiting_state", null)
	if _needs_effect_update(shield_kiting_state) and shield_kiting_state.has_method("update_effects"):
		shield_kiting_state.update_effects(fps_scale)

	var blacksmith_thor_shield_state: Object = deps.get("blacksmith_thor_shield_state", null)
	var blacksmith_thor_shield_result: Dictionary = {}
	if _needs_effect_update(blacksmith_thor_shield_state) and blacksmith_thor_shield_state.has_method("update_effects"):
		blacksmith_thor_shield_result = blacksmith_thor_shield_state.update_effects(fps_scale, context, effect_deps)
		if not blacksmith_thor_shield_result.is_empty():
			context.merge(blacksmith_thor_shield_result, true)

	var commando_firearm_runtime: Object = deps.get("commando_firearm_runtime", null)
	var commando_firearm_result: Dictionary = {}
	if _needs_effect_update(commando_firearm_runtime) and commando_firearm_runtime.has_method("update_effects"):
		commando_firearm_result = commando_firearm_runtime.update_effects(fps_scale, now_msec, context, effect_deps)
		if not commando_firearm_result.is_empty():
			context.merge(commando_firearm_result, true)

	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if _needs_effect_update(viper_skill_runtime) and viper_skill_runtime.has_method("update_effects"):
		viper_skill_runtime.update_effects(fps_scale, now_msec, context, effect_deps)
	if (
		audio != null
		and audio.has_method("sync_chaos_spear_blackhole_loop")
		and viper_skill_runtime != null
		and viper_skill_runtime.has_method("is_chaos_blackhole_audio_active")
	):
		audio.sync_chaos_spear_blackhole_loop(loop_audio_allowed and bool(viper_skill_runtime.is_chaos_blackhole_audio_active()))

	var monkey_blessing_delivery_state: Object = deps.get("monkey_blessing_delivery_state", null)
	if _needs_effect_update(monkey_blessing_delivery_state) and monkey_blessing_delivery_state.has_method("update_effects"):
		monkey_blessing_delivery_state.update_effects(delta, context, effect_deps)

	var commando_reload_delivery_state: Object = deps.get("commando_reload_delivery_state", null)
	if _needs_effect_update(commando_reload_delivery_state) and commando_reload_delivery_state.has_method("update_effects"):
		commando_reload_delivery_state.update_effects(delta, context, effect_deps)

	var combo_state = deps.get("combo_state", null)
	if _is_smasher_context(context) and combo_state != null:
		combo_state.update_timers(fps_scale)

	var stage_background = deps.get("stage_background", null)
	if stage_background != null:
		if stage_background.has_method("update"):
			stage_background.update(delta, context, effect_deps)

	var stage2_monkey_banana_result: Dictionary = {}
	var stage2_monkey_banana_event = deps.get("stage2_monkey_banana_event", null)
	if (
		int(context.get("current_stage", 1)) == 2
		and stage2_monkey_banana_event != null
		and stage2_monkey_banana_event.has_method("update")
	):
		stage2_monkey_banana_result = stage2_monkey_banana_event.update(delta, context, effect_deps)
		context.merge(stage2_monkey_banana_result, true)

	var next_special_gauge: float = float(context.get("special_gauge", 0.0))
	if (
		int(context.get("current_stage", 1)) == 1
		and stage_background != null
		and stage_background.has_method("consume_butterfly_gauge_recovery")
		and bool(stage_background.consume_butterfly_gauge_recovery())
	):
		var gauge_max: float = float(context.get("gauge_max", GAUGE_MAX))
		var old_special_gauge: float = next_special_gauge
		next_special_gauge = min(gauge_max, next_special_gauge + STAGE1_BUTTERFLY_GAUGE_GAIN)
		if next_special_gauge > old_special_gauge:
			if feedback != null and feedback.has_method("trigger_gauge_flash"):
				feedback.trigger_gauge_flash()
			if audio != null and audio.has_method("play_item_get"):
				audio.play_item_get()
	if stage2_monkey_banana_result.has("special_gauge"):
		next_special_gauge = float(stage2_monkey_banana_result.get("special_gauge", next_special_gauge))
	var commando_firearm_gauge_gain: float = max(0.0, float(commando_firearm_result.get("commando_firearm_special_gauge_gain", 0.0)))
	if commando_firearm_gauge_gain > 0.0:
		var commando_gauge_max: float = max(1.0, float(context.get("gauge_max", GAUGE_MAX)))
		var old_special_gauge: float = next_special_gauge
		next_special_gauge = min(commando_gauge_max, next_special_gauge + commando_firearm_gauge_gain)
		commando_firearm_result["commando_firearm_special_gauge_gain_applied"] = next_special_gauge - old_special_gauge
		commando_firearm_result["commando_firearm_special_gauge_after"] = next_special_gauge
		if next_special_gauge > old_special_gauge and feedback != null and feedback.has_method("trigger_gauge_flash"):
			feedback.trigger_gauge_flash()

	var orb_hud_state = deps.get("orb_hud_state", null)
	if orb_hud_state != null:
		orb_hud_state.sync_gauge_spin(
			max(0, int(round(next_special_gauge))),
			now_msec
		)
		orb_hud_state.sync_dash_token_spin(
			max(0, int(dash_snapshot.get("tokens", 0))),
			now_msec
		)

	_update_actor_animation(delta, context, deps, dash_snapshot)

	var impact_effects = deps.get("impact_effects", null)
	if impact_effects != null:
		impact_effects.update(delta)

	var result := {
		"drive_text_timer_frames": drive_text_timer_frames,
		"special_gauge": next_special_gauge,
	}
	result.merge(stage2_monkey_banana_result, true)
	result.merge(stage2_boss_skill_result, true)
	result.merge(stage3_boss_skill_result, true)
	result.merge(stage5_hongryun_result, true)
	result.merge(stage5_hongryun_fire_machine_result, true)
	# 아카무 스크립트 보스 좌표/해제 신호가 owner까지 도달해야 한다 —
	# context 병합만으로는 이번 프레임의 임시 사본에서 끝난다.
	result.merge(stage7_akamu_result, true)
	result.merge(commando_firearm_result, true)
	result.merge(blacksmith_thor_shield_result, true)
	result["special_gauge"] = next_special_gauge
	return result


func _update_hitstop_particles(delta: float, deps: Dictionary, loop_audio_allowed: bool) -> void:
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects != null:
		ball_effects.update_hitstop_particles(delta * 60.0)
	var impact: Object = deps.get("impact_effects", null)
	if impact != null:
		impact.update(delta)
	var viper: Object = deps.get("viper_skill_runtime", null)
	if viper != null:
		viper.update_hitstop_particles(delta * 60.0)
	# State cannot change under hitstop. Reconcile retained loops from that same
	# state, without calling the skill update methods that also advance attacks.
	var audio: Object = deps.get("audio", null)
	if audio == null:
		return
	for entry in [
		["smasher_warp_gate_state", "sync_warp_gate_loop", "is_active"],
		["smasher_wheel_state", "sync_smasher_wheel_loop", "is_active"],
		["smasher_magnum_grip_state", "sync_magnum_grip", "is_active"],
		["viper_skill_runtime", "sync_chaos_spear_blackhole_loop", "is_chaos_blackhole_audio_active"],
	]:
		var state: Object = deps.get(entry[0], null)
		if state != null and audio.has_method(entry[1]) and state.has_method(entry[2]):
			audio.call(entry[1], loop_audio_allowed and bool(state.call(entry[2])))


# 오딘의 눈 부활/사망 시네마틱 화면흔들림: state 곡선(px)을 프레임-리셋되는
# fixed shake offset으로 민다. 반드시 feedback.update(리셋) 직후 — mythic 틱은
# 프레임 순서상 먼저라 거기서 밀면 이 리셋에 지워진다. 방향은 결정적 단위원
# 회전(고주파) — offset.length()가 항상 곡선 강도와 일치해야 BANG 스파이크
# 12px이 그대로 12px로 착지한다(주파수 상이 sin/cos 조합은 실길이가
# 0~√2×강도로 요동해 스파이크가 2.5px로 증발하거나 17px로 튄다).
# 실점 파단(연출 조사 2026-09-23 P1) 틱. 상태가 결정적 셰이크를 직접 밀고
# 수명이 다하면 스스로 clear() 한다. 전역 RNG 는 소비하지 않는다.
func _update_score_concede_breach(delta: float, feedback: Object, deps: Dictionary) -> void:
	var breach: Object = deps.get("score_concede_breach_state", null)
	if breach == null or not breach.has_method("update"):
		return
	if breach.has_method("has_visible_work") and not bool(breach.has_visible_work()):
		return
	breach.update(delta, feedback)


# 즉살 연출(instant_kill_state) 틱. 끝나면 상태가 스스로 clear() 한다. 전역 RNG 는 소비하지 않는다.
func _update_instant_kill(delta: float, feedback: Object, deps: Dictionary) -> void:
	var instant_kill: Object = deps.get("instant_kill_state", null)
	if instant_kill == null or not instant_kill.has_method("update"):
		return
	if instant_kill.has_method("has_visible_work") and not bool(instant_kill.has_visible_work()):
		return
	instant_kill.update(delta, feedback)


# 득점의 손맛 실험(B) 틱. 실험이 꺼져 있으면(기본값) 런타임을 부르지도 않는다.
func _update_scoring_feel(delta: float, context: Dictionary, deps: Dictionary, hitstop_active: bool) -> void:
	if not ScoringFeelExperiment.is_any_enabled():
		return
	var runtime: Object = deps.get("scoring_feel_runtime", null)
	if runtime == null or not runtime.has_method("update"):
		return
	runtime.update(delta, context, deps, hitstop_active)


func _push_odins_eye_cinematic_shake(feedback: Object, mythic_item_runtime: Object, now_msec: int) -> void:
	if mythic_item_runtime == null or not feedback.has_method("push_fixed_shake_offset"):
		return
	if not mythic_item_runtime.has_method("get_odins_eye_cinematic_shake_intensity"):
		return
	var intensity: float = float(mythic_item_runtime.get_odins_eye_cinematic_shake_intensity())
	if intensity <= 0.0:
		return
	var angle: float = float(now_msec) / 1000.0 * 47.0
	feedback.push_fixed_shake_offset(Vector2(cos(angle), sin(angle)) * intensity)


func _publish_cheongringwi_vision_quake_shake(feedback: Object, vision_state: Object) -> void:
	if vision_state == null or not vision_state.has_method("publish_screen_shake"):
		return
	vision_state.publish_screen_shake(feedback)


func _update_actor_animation(
	delta: float,
	context: Dictionary,
	deps: Dictionary,
	dash_snapshot: Dictionary
) -> void:
	var animation_state = deps.get("animation_state", null)
	if animation_state == null:
		return
	# 벼리's raised Thor Shield owns the body pose (original umbrella pose outranks
	# the paddle-hit swing), so an incoming ball must not start the attack windup.
	var thor_shield: Object = deps.get("blacksmith_thor_shield_state", null)
	var thor_shield_guard_pose: bool = (
		thor_shield != null
		and thor_shield.has_method("is_guard_active")
		and bool(thor_shield.is_guard_active())
	)
	animation_state.update(delta, {
		"player_speed": float(context.get("player_speed", 0.0)),
		"dash_active": dash_snapshot.get("active", false),
		"player_has_sprite": bool(context.get("player_has_sprite", false)),
		"player_has_idle_sprite": bool(context.get("player_has_idle_sprite", false)),
		# Preserve the historic 0.15s fallback for other sheets. The new pixel
		# idle's authored cadence must survive this animation-context boundary.
		"player_idle_animation_speed": float(context.get("player_idle_animation_speed", 0.15)) if bool(context.get("player_pixel_idle", false)) else 0.15,
		"player_sprite_frame_count": int(context.get("player_sprite_frame_count", 6)),
		"player_sprite_animation_speed": float(context.get("player_sprite_animation_speed", 0.10)),
		"player_walk_distance_per_frame": float(context.get("player_walk_distance_per_frame", 0.0)),
		"player_has_hit_sprite": bool(context.get("player_has_attack_sheet", false)) and not thor_shield_guard_pose,
		"player_hit_frame_count": int(context.get("player_hit_frame_count", 4)),
		"player_hit_impact_frame": int(context.get("player_hit_impact_frame", 0)),
		"player_hit_linear_frames": bool(context.get("player_hit_linear_frames", false)),
		"player_hit_anim_duration": float(context.get("player_hit_anim_duration", 0.36)),
		"ball_pos": _get_vector2(context, "ball_pos", Vector2.ZERO),
		"ball_vel": _get_vector2(context, "ball_vel", Vector2.ZERO),
		"ball_active": bool(context.get("ball_active", false)),
		"ball_impact_boost": float(context.get("ball_impact_boost", 1.0)),
		"ball_size": float(context.get("ball_size", 0.0)),
		"player_pos": _get_vector2(context, "player_pos", Vector2.ZERO),
		"player_paddle_size": _get_vector2(context, "player_paddle_size", Vector2.ZERO),
		"player_collision_cooldown": float(context.get("player_collision_cooldown", 0.0)),
		"boss_pos": _get_vector2(context, "boss_pos", Vector2.ZERO),
		"boss_vel": float(context.get("boss_vel", 0.0)),
		"boss_has_sprite": bool(context.get("boss_has_sprite", false)),
		"boss_sprite_frame_count": int(context.get("boss_sprite_frame_count", 8)),
		"boss_sprite_animation_speed": float(context.get("boss_sprite_animation_speed", 0.10)),
		"boss_has_hit_sprite": bool(context.get("boss_has_hit_sprite", false)),
		"boss_hit_frame_count": int(context.get("boss_hit_frame_count", 8)),
		"boss_hit_frame_speed": float(context.get("boss_hit_frame_speed", 0.075)),
		"boss_collision_cooldown": float(context.get("boss_collision_cooldown", 0.0)),
		"boss_paddle_width": float(context.get("boss_paddle_width", 100.0)),
		"boss_hitbox_height": float(context.get("boss_hitbox_height", 40.0)),
	})


func _get_dictionary(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	if value is Dictionary:
		return value
	return {}


func _merge_score_context(context: Dictionary, score_state: Object) -> void:
	if score_state == null or not score_state.has_method("get_snapshot"):
		return
	var score_snapshot: Dictionary = score_state.get_snapshot()
	context["player_score"] = int(score_snapshot.get("player_score", 0))
	context["boss_phase_score"] = int(score_snapshot.get("boss_phase_score", score_snapshot.get("player_score", 0)))
	context["ember_mode"] = bool(score_snapshot.get("ember_mode", false))
	context["match_finished"] = bool(score_snapshot.get("match_finished", false))
	context["last_ember_both"] = bool(score_snapshot.get("last_ember_both", false))
	context["boss_score"] = int(score_snapshot.get("boss_score", 0))
	if score_state.has_method("is_player_in_danger"):
		context["player_in_danger"] = bool(score_state.is_player_in_danger())


func _is_dash_recovery_audio_active(dash_snapshot: Dictionary) -> bool:
	return (
		bool(dash_snapshot.get("recovering", false))
		or (
			not bool(dash_snapshot.get("active", false))
			and float(dash_snapshot.get("stun_timer", 0.0)) > 0.0
		)
	)


func _needs_effect_update(state: Object) -> bool:
	if state == null:
		return false
	if state.has_method("needs_effect_update"):
		return bool(state.needs_effect_update())
	if state.has_method("has_visible_effects"):
		return bool(state.has_visible_effects())
	return true


func _is_loop_audio_allowed(context: Dictionary, deps: Dictionary) -> bool:
	var scoreboard_state: Object = deps.get("scoreboard_state", null)
	if scoreboard_state != null and scoreboard_state.has_method("is_active") and bool(scoreboard_state.is_active()):
		return false
	if bool(context.get("waiting_for_serve", false)):
		return false
	return bool(context.get("ball_active", false))


func _is_smasher_context(context: Dictionary) -> bool:
	return str(context.get("selected_character_type", "smasher")).strip_edges().to_lower() == "smasher"


func _merge_active_item_boss_skill_pause(context: Dictionary, active_item_runtime: Object) -> void:
	if bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false)):
		context["active_item_boss_skill_cooldown_paused"] = true
	if active_item_runtime == null or not active_item_runtime.has_method("get_boss_ai_context"):
		return
	var boss_context: Dictionary = active_item_runtime.get_boss_ai_context()
	for key in ["active_item_tear_gas_cooldown_pause_active", "active_item_boss_skill_cooldown_paused"]:
		if boss_context.has(key):
			if key == "active_item_boss_skill_cooldown_paused":
				context[key] = bool(context.get(key, false)) or bool(boss_context[key])
			else:
				context[key] = boss_context[key]


func _normalize_stage1_boss_variant(value: Variant) -> String:
	var variant: String = str(value).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback
