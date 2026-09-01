extends SceneTree

# 허공환영(void_phantom) 계약 봉인.
#
# ⚠️이 초식의 발동은 컨트롤러가 아니라 **볼-패스 패들 접촉**에서 일어난다
# (천뢰격/벽력유성과 동일). 상태 모듈 메서드를 직접 부르는 레그는 공허-GREEN
# 이므로, 발동 레그는 반드시 BallMotionEventProcessor.step_motion 을 관통한다.

const BallFrameMotionController := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleSkillCutinPresenter := preload("res://scripts/core/battle_skill_cutin_presenter.gd")
const BattleFrameFlowController := preload("res://scripts/core/battle_frame_flow_controller.gd")
const BossAiPredictionState := preload("res://scripts/ai/boss_ai_prediction_state.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BossAiContextBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const PaddleBounceSkillRouter := preload("res://scripts/ball/paddle_bounce_skill_router.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SmasherPlayerController := preload("res://scripts/characters/smasher_player_controller.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const SmasherVoidPhantomState := preload("res://scripts/characters/smasher_void_phantom_state.gd")
const SmasherWarpGateState := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const SkillOrbTooltipEffectPreviewRenderer := preload("res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const BattleSkillIconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")

const TOOLTIP_PREVIEW_VIEW_SIZE := Vector2i(360, 180)
const TOOLTIP_PREVIEW_FLIGHT_SAFE_START := 0.34
const TOOLTIP_PREVIEW_FLIGHT_SAFE_END := 0.90
const TOOLTIP_PREVIEW_DRAW_TIMEOUT_MSEC := 4500
const TOOLTIP_PREVIEW_COLOR := Color(0.72, 0.42, 1.0)
const VOID_PHANTOM_VOICE_PATHS := [
	"res://assets/sounds/voice/mika_void_phantom_activation_v1.mp3",
	"res://assets/sounds/voice/mika_void_phantom_activation_v2.mp3",
]

var _failed := false


class VoidPhantomTooltipPreviewProbe:
	extends Node2D

	var renderer: Object = SkillOrbTooltipEffectPreviewRenderer.new()
	var draw_count := 0
	var flight_draw_count := 0

	func _draw() -> void:
		var local_progress: float = float(Time.get_ticks_msec() % 3600) / 3600.0
		var is_safe_flight_phase := (
			local_progress >= TOOLTIP_PREVIEW_FLIGHT_SAFE_START
			and local_progress <= TOOLTIP_PREVIEW_FLIGHT_SAFE_END
		)
		draw_count += 1
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(TOOLTIP_PREVIEW_VIEW_SIZE)),
			Color(0.015, 0.018, 0.025, 1.0),
			true
		)
		renderer.draw(
			self,
			Rect2(Vector2(20.0, 20.0), Vector2(320.0, 140.0)),
			"void_phantom_split",
			TOOLTIP_PREVIEW_COLOR,
			local_progress
		)
		if is_safe_flight_phase:
			flight_draw_count += 1


class FakeSkillState:
	var triggered_skill := ""
	var triggered_cooldown := 0.0
	var remaining := 0.0
	# ⚠️스킬별 쿨타임 분리. 공용 remaining 만 쓰면 "허공환영만 쿨 중" 대조군에서
	# 건곤환문까지 같이 막혀 대조군이 무의미해진다.
	var per_skill_remaining: Dictionary = {}

	func get_configured_cooldown_remaining(skill_name: String, _current_msec: int, _skill_config: Object) -> float:
		if per_skill_remaining.has(skill_name):
			return float(per_skill_remaining[skill_name])
		return remaining

	func trigger_configured_cooldown(skill_name: String, _current_msec: int, skill_config: Object) -> void:
		triggered_skill = skill_name
		triggered_cooldown = float(skill_config.get_cooldown_seconds(skill_name))


class FakeInputReader:
	var snapshot: Dictionary = {}
	var read_count := 0

	func get_snapshot() -> Dictionary:
		read_count += 1
		return snapshot.duplicate(true)


class FakePlayerMovementState:
	var call_count := 0
	var last_direction := 99.0

	func update_horizontal(
		_delta: float,
		player_pos: Vector2,
		player_speed: float,
		direction: float,
		_play_left: float,
		_play_right: float,
		_paddle_width: float,
		_config: Dictionary
	) -> Dictionary:
		call_count += 1
		last_direction = direction
		return {
			"player_pos": player_pos + Vector2(direction * 10.0, 0.0),
			"player_speed": player_speed,
		}


# 실 정책과 같은 '모양'의 최저속 하한을 가진 물리 스텁 — ball_vel 클램프와
# impact_boost 재승수 두 갈래를 모두 갖춰야 하한 게이트 레그가 의미를 가진다.
# 수치만 고정해 레그를 결정적으로 만든다(실 정책 수치는 별도 단언에서 본다).
class FloorBallPhysics:
	extends RefCounted

	var minimum_rally_speed := 12.0

	func enforce_minimum_rally_speed(velocity: Vector2) -> Vector2:
		var speed: float = velocity.length()
		if speed <= 0.0 or speed >= minimum_rally_speed:
			return velocity
		return velocity.normalized() * minimum_rally_speed

	func get_minimum_effective_boost(velocity: Vector2) -> float:
		var speed: float = velocity.length()
		if speed <= 0.0:
			return 1.0
		return minimum_rally_speed / speed

	func compute_dynamic_impact_boost(
		_ball_vel: Vector2,
		_current_speed: float,
		_launch_angle_rad: float
	) -> Dictionary:
		return {"boost": 1.0, "decay_rate": 0.975, "min_boost": 0.70}


class FakePaddleMotionStepper:
	var is_player := true

	func step(ball_pos: Vector2, _effective_motion: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"event": "player_paddle" if is_player else "boss_paddle",
			"ball_pos": ball_pos,
			"impact_pos": ball_pos,
			"is_player": is_player,
			"paddle_x": 300.0,
			"paddle_w": 155.0 if is_player else 100.0,
		}


class FakePaddleBounceController:
	var out_vel := Vector2(4.0, -10.0)

	func bounce(
		_paddle_x: float,
		_paddle_w: float,
		_is_player: bool,
		_context: Dictionary,
		_deps: Dictionary,
		_callbacks: Dictionary
	) -> Dictionary:
		return {"ball_vel": out_vel}


# 소유권 레그 전용: '반드시 발동하는' 천뢰격 / 벽력타 스텁. 이게 없으면
# "양보했다"와 "원래부터 발동 못 한다"가 구별되지 않는다(공허-GREEN).
class FakePowerActivationController:
	func try_activate(context: Dictionary, _deps: Dictionary, _callbacks: Dictionary) -> Dictionary:
		return {
			"activated": true,
			"special_gauge": float(context.get("special_gauge", 0.0)) - 300.0,
		}


class FakeDriveActivationRouter:
	func try_activate(
		_speed: float,
		_angle_rad: float,
		_hit_pos: float,
		_accel_scale: float,
		_ball_pos: Vector2,
		_ball_spin_strength: float,
		_ball_spin_direction: int,
		_drive_speed_increase: float,
		_drive_ball_active: bool,
		_drive_hit_boss: bool,
		_special_gauge: float,
		_drive_text_timer_frames: float,
		_context: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {"activated": true}


class FakeAudio:
	var cast_count := 0
	var full_skill_cutin_count := 0
	var pop_count := 0
	var charge_count := 0
	var charge_stop_count := 0
	var launch_count := 0

	func play_void_phantom_cast() -> void:
		cast_count += 1

	func play_full_skill_cutin() -> void:
		full_skill_cutin_count += 1

	func play_void_phantom_pop() -> void:
		pop_count += 1

	func play_void_phantom_charge() -> void:
		charge_count += 1

	func stop_void_phantom_charge() -> void:
		charge_stop_count += 1

	func play_void_phantom_launch() -> void:
		launch_count += 1


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var ai_mode := "champion"
	var selected_character_type := "smasher"
	var ball_active := true
	var player_pos := Vector2(300.0, 690.0)
	var ball_pos := Vector2(380.0, 680.0)
	var ball_vel := Vector2(0.0, -12.0)
	var ball_impact_boost := 1.0
	var ball_boost_decay_rate := 1.0
	var ball_min_boost := 1.0


class FakeRoundState:
	extends RefCounted

	var waiting_for_serve := false

	func is_waiting_for_serve() -> bool:
		return waiting_for_serve

	func does_player_serve() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {"serve_timer": 0.0, "serve_delay": 1.0}


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}
	var cached_instances: Dictionary = {}

	func _init() -> void:
		instances["round_flow_state"] = FakeRoundState.new()

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return cached_instances.get(key, null)


class FakeTooltipFlowProbe:
	extends RefCounted

	var pause_count := 0
	var resume_count := 0
	var overlay_redraw_count := 0
	var overlay_hide_count := 0
	var ball_update_count := 0

	func build_callbacks() -> Dictionary:
		return {
			"pause_skill_cooldowns": Callable(self, "pause_skill_cooldowns"),
			"resume_skill_cooldowns": Callable(self, "resume_skill_cooldowns"),
			"queue_skill_orb_tooltip_overlay_redraw": Callable(self, "queue_overlay_redraw"),
			"hide_skill_orb_tooltip_overlay": Callable(self, "hide_overlay"),
			"update_ball": Callable(self, "update_ball"),
		}

	func pause_skill_cooldowns() -> void:
		pause_count += 1

	func resume_skill_cooldowns() -> void:
		resume_count += 1

	func queue_overlay_redraw() -> void:
		overlay_redraw_count += 1

	func hide_overlay() -> void:
		overlay_hide_count += 1

	func update_ball(_delta: float) -> void:
		ball_update_count += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_config_registration_and_preview()
	_test_tooltip_pause_resumes_on_exit()
	_test_contact_launch_through_real_paddle_path()
	_test_charge_holds_ball_then_releases_through_real_motion_owner()
	_test_charge_audio_plays_on_first_real_charge_tick()
	_test_charge_locks_player_control_for_the_same_60_frames()
	_test_launch_slows_the_ball_and_decoys_together()
	_test_slow_survives_the_minimum_rally_speed_floor()
	_test_boss_guard_restores_the_original_speed()
	_test_slow_window_closes_without_a_boss_guard()
	_test_decoy_count_is_always_two()
	_test_launch_requires_the_full_command()
	_test_one_shot_does_not_respawn_on_later_ascents()
	_test_contact_ownership_yields_power_smash_and_drive()
	_test_warp_gate_hold_is_suppressed_by_the_command()
	_test_launch_frame_does_not_advance_ahead_of_the_real_ball()
	_test_boss_ai_substitutes_locked_decoy_and_falls_back()
	_test_locked_decoy_prediction_and_boss_settle_do_not_jitter()
	_test_decoys_spread_wide_enough_to_beat_one_paddle()
	_test_boss_attention_wavers_but_returns_to_the_commit_target()
	_test_deception_reveal_opens_the_reaction_dash_window()
	_test_reveal_dash_wires_through_context_and_fires_a_real_dash()
	_test_reveal_dash_uses_exact_real_ball_prediction()
	_test_reveal_dash_cannot_chain_into_a_normal_dash()
	_test_decoy_death_and_round_reset_clear_state()

	if _failed:
		quit(1)
		return
	await _test_tooltip_preview_draw_path()
	if _failed:
		quit(1)
		return
	print("smasher_void_phantom_smoke: ok")
	quit(0)


func _test_config_registration_and_preview() -> void:
	var config := SmasherSkillConfig.new()
	_expect(is_equal_approx(config.get_skill_cost("void_phantom"), 320.0), "허공환영 기력 소모는 320이어야 한다")
	_expect(is_equal_approx(float(config.get_skill_data("void_phantom").get("cost", 0.0)), 320.0), "허공환영 HUD 데이터 기력 소모는 320이어야 한다")
	_expect(is_equal_approx(config.get_cooldown_seconds("void_phantom"), 70.0), "허공환영 쿨타임은 70초여야 한다")
	_expect(config.unlock_and_equip_skill("void_phantom"), "허공환영은 일반 액티브 장착 경로를 타야 한다")
	_expect(
		config.get_cooldown_reduction_skill_ids().has("void_phantom"),
		"허공환영은 스킬 쿨감 대상에 포함돼야 한다(초월관/현자의반지)"
	)

	var perk: Dictionary = RuntimePerkCatalog.new().get_perk_data("unlock_void_phantom")
	_expect(str(perk.get("unlocks_skill", "")) == "void_phantom", "비급 퍽은 런타임 스킬 id로 매핑돼야 한다")
	_expect(str(perk.get("character_restriction", "")) == "smasher", "허공환영 비급은 한미량 전용이어야 한다")

	var data: Dictionary = config.get_skill_data("void_phantom")
	_expect(
		str(data.get("description", "")).contains("반투명"),
		"허공환영 툴팁은 환영 본체가 반투명하다는 현재 비주얼 계약을 알려야 한다"
	)
	_expect(
		str(data.get("description", "")).contains("환영 2개")
		and not str(data.get("description", "")).contains("1~2"),
		"허공환영 툴팁은 항상 환영 2개가 발사되는 현재 계약을 알려야 한다"
	)
	_expect(str(data.get("korean", "")) == "허공환영", "표시명은 허공환영이어야 한다")
	_expect(not str(data.get("how_to_use", "")).contains("\n"), "how_to_use 는 개행 없는 한 문장이어야 한다")
	_expect(str(data.get("description", "")).split("\n").size() <= 3, "orb 툴팁 설명은 3줄 이내여야 한다")
	var wrapped_description: Array[String] = SmasherSkillOrbTooltipRenderer.new()._wrap_text(
		str(data.get("description", "")), ThemeDB.fallback_font, 12, 276.0, 5
	)
	_expect(
		"".join(wrapped_description) == str(data.get("description", "")).replace("\n", ""),
		"허공환영의 고정 2환영 설명은 실제 오브 툴팁 5줄 예산 안에서 잘림 없이 보여야 한다"
	)

	# 실제 오브 툴팁은 how_to_use 문장을 곧바로 그리지 않고 CONTROL_ROWS의
	# 구조화 행을 우선한다. 메타데이터만 확인하면 조작법이 화면에서 사라져도
	# GREEN이므로, 키·마우스·접촉 맥락까지 실 렌더러에서 봉인한다.
	var tooltip_renderer: Object = SmasherSkillOrbTooltipRenderer.new()
	var control_rows: Array = tooltip_renderer._get_control_rows("void_phantom", "smasher")
	_expect(control_rows.size() == 2, "허공환영 오브 툴팁은 접촉 맥락 + 커맨드 2행이어야 한다")
	_expect(_has_control_token(control_rows, "text", "받아치기"), "조작행은 패들 접촉 발동임을 보여야 한다")
	_expect(_has_control_token(control_rows, "key", "S"), "조작행은 S 키를 보여야 한다")
	_expect(_has_control_token(control_rows, "key", "↓"), "조작행은 아래 방향키를 보여야 한다")
	_expect(_has_control_token(control_rows, "mouse_left"), "조작행은 좌클릭 아이콘을 보여야 한다")
	_expect(_has_control_token(control_rows, "accent", "홀드 발동"), "조작행은 홀드 발동임을 보여야 한다")

	# 구조화 행이 없는 신규 스킬은 how_to_use 폴백을 써야 한다. motion_hint를
	# 먼저 붙이면 배열이 비지 않아 폴백이 사라지는 이번 실사고를 역으로 봉인한다.
	var missing_rows: Array = tooltip_renderer._build_control_rows(
		"__missing_control_row__",
		"smasher",
		"동작 묘사만 있는 경우",
		ThemeDB.fallback_font,
		12,
		260.0
	)
	_expect(missing_rows.is_empty(), "구조화 조작행이 없으면 motion_hint가 how_to_use 폴백을 가로채면 안 된다")

	# 툴팁 프리뷰 계약: 전용 브랜치가 없으면 드라이브 커브 씬으로 조용히 폴백해
	# 다른 초식의 연출이 표시된다.
	var preview_renderer: Object = SkillOrbTooltipEffectPreviewRenderer.new()
	_expect(
		preview_renderer.get_effect_preview_family(str(data.get("effect_type", ""))) == "smasher",
		"허공환영 effect_type 은 실제 스매셔 프리뷰 패밀리로 해석돼야 한다(무음 폴백 금지)"
	)
	var two_phantom_offsets: Array[float] = preview_renderer._build_void_phantom_offsets()
	_expect(
		two_phantom_offsets == [-34.0, 34.0],
		"허공환영 프리뷰는 넓어진 실전 배치처럼 환영 2개를 좌우 대칭으로 보여야 한다"
	)
	_expect(
		BattleSkillIconPaths.SMASHER_SKILL_ICON_PATHS.has("void_phantom"),
		"5-오브 HUD 아이콘 경로가 등록돼야 한다"
	)


func _test_tooltip_preview_draw_path() -> void:
	# A helper return-value assertion cannot seal the production assignment site.
	# Attach a real CanvasItem and keep drawing until the phase-gated flight branch
	# (boss guard + phantoms + real ball) has actually executed.
	get_root().size = TOOLTIP_PREVIEW_VIEW_SIZE
	var probe := VoidPhantomTooltipPreviewProbe.new()
	probe.name = "VoidPhantomTooltipPreviewProbe"
	get_root().add_child(probe)
	var started_msec := Time.get_ticks_msec()
	while (
		probe.flight_draw_count <= 0
		and Time.get_ticks_msec() - started_msec < TOOLTIP_PREVIEW_DRAW_TIMEOUT_MSEC
	):
		probe.queue_redraw()
		await process_frame
	_expect(probe.draw_count > 0, "Void Phantom tooltip preview should enter a live CanvasItem draw callback")
	_expect(
		probe.flight_draw_count > 0,
		"Void Phantom tooltip preview should traverse the phase-gated boss/phantom/real-ball draw branch"
	)
	probe.queue_free()


func _test_tooltip_pause_resumes_on_exit() -> void:
	var flow := BattleFrameFlowController.new()
	var probe := FakeTooltipFlowProbe.new()
	var callbacks: Dictionary = probe.build_callbacks()
	flow.update(1.0 / 60.0, {
		"skill_orb_tooltip_active": true,
		"skill_orb_tooltip_key": "void_phantom",
	}, callbacks)
	_expect(probe.pause_count == 1, "허공환영 툴팁 진입은 쿨타임을 1회 정지해야 한다")
	_expect(probe.overlay_redraw_count == 1, "허공환영 툴팁 진입은 오버레이를 그려야 한다")
	_expect(probe.ball_update_count == 0, "허공환영 툴팁 열람 중에는 전투가 정지돼야 한다")

	flow.update(1.0 / 60.0, {
		"skill_orb_tooltip_active": false,
		"skill_orb_tooltip_key": "",
	}, callbacks)
	_expect(probe.resume_count == 1, "허공환영 툴팁 이탈은 쿨타임을 반드시 재개해야 한다")
	_expect(probe.overlay_hide_count == 1, "허공환영 툴팁 이탈은 오버레이를 닫아야 한다")
	_expect(probe.ball_update_count == 1, "허공환영 툴팁 이탈 프레임부터 전투 업데이트가 재개돼야 한다")


func _test_contact_launch_through_real_paddle_path() -> void:
	var audio := FakeAudio.new()
	var harness: Dictionary = _drive_player_paddle_hit(
		_command_snapshot(), Vector2(4.0, -10.0), {}, {"audio": audio}
	)
	var state: Object = harness["state"]
	var power_state: Object = harness["deps"]["power_state"]
	_expect(state.is_active(), "↓+좌클릭 유지 상태의 타구는 허공환영을 발동시켜야 한다")
	_expect(power_state.is_freeze_active(), "허공환영 발동 타구는 1.65초 풀 컷인 동결을 시작해야 한다")
	_expect(power_state.is_cutin_active(), "허공환영 발동 타구는 공용 풀 스킬 컷인 상태를 열어야 한다")
	_expect(
		power_state.cutin_state.get_skill_name() == "void_phantom",
		"풀 컷인은 허공환영 전용 프로필을 선택해야 한다"
	)
	_expect(
		is_equal_approx(power_state.cutin_state.get_duration(), SmasherVoidPhantomState.CUTIN_FREEZE_DURATION),
		"허공환영 컷인과 실제 전투 동결 시간은 같아야 한다"
	)
	_expect(audio.full_skill_cutin_count == 1, "허공환영 풀 컷인은 공통 skill_cutin1 SFX를 정확히 1회 재생해야 한다")
	var presenter_registry := FakeRegistry.new()
	presenter_registry.cached_instances["smasher_power_smash_state"] = power_state
	_expect(
		BattleSkillCutinPresenter.new().call("_get_active_cutin_state", presenter_registry) == power_state.cutin_state,
		"전투 풀 컷인 presenter가 실제 허공환영 발동 상태를 찾아야 한다"
	)
	var cutin_profile: Dictionary = SkillCutinOverlayHost.new().call("_get_cutin_profile", "void_phantom")
	_expect(str(cutin_profile.get("title", "")) == "허공환영", "컷인 제목은 현재 초식명이어야 한다")
	_expect(bool(cutin_profile.get("fullscreen_fill", false)), "허공환영은 풀스크린 컷인 프로필이어야 한다")
	_expect(bool(cutin_profile.get("fullscreen_cover", false)), "허공환영 컷인 원화는 화면을 빈틈없이 덮어야 한다")
	_expect(bool(cutin_profile.get("void_phantom_split_orbs", false)), "허공환영 컷인은 좌우 환영공 분열 레이어를 켜야 한다")
	_expect(
		is_equal_approx(float(harness["scene"].get("special_gauge", -1.0)), 80.0),
		"발동은 스냅샷되는 scene dict 에 320을 차감해야 한다(owner 만 갱신하면 프레임 끝에 환불된다)"
	)
	_expect(
		harness["deps"]["skill_state"].triggered_skill == "void_phantom",
		"발동은 공용 쿨타임을 걸어야 한다"
	)
	_expect(
		is_equal_approx(harness["deps"]["skill_state"].triggered_cooldown, 70.0),
		"HUD 가 읽는 쿨타임은 최종 실효값이어야 한다"
	)
	var snapshot: Dictionary = state.get_snapshot()
	_expect(int(snapshot.get("void_phantom_roll_count", 0)) == 1, "기만 굴림은 차지 해제당 정확히 1회여야 한다")
	_expect(int(snapshot.get("void_phantom_decoy_count", 0)) == 2, "1초 차지 해제와 동시에 환영 2개가 생성돼야 한다")


func _test_charge_holds_ball_then_releases_through_real_motion_owner() -> void:
	var out_vel := Vector2(6.0, -18.0)
	var harness: Dictionary = _drive_player_charge_start(_command_snapshot(), out_vel)
	var state: Object = harness["state"]
	var scene: Dictionary = harness["scene"]
	_expect(state.is_charging(), "발동 접촉 직후에는 1초 차지 상태여야 한다")
	_expect(bool(scene.get("skip_ball_motion_step", false)), "차지 중에는 실제 공 모션 step을 막아야 한다")
	_expect(_vec(scene, "ball_vel") == Vector2.ZERO, "차지 중 공은 속도 0의 통제불능 고정공이어야 한다")
	var start_snapshot: Dictionary = state.get_snapshot()
	_expect(int(start_snapshot.get("void_phantom_roll_count", -1)) == 0, "기만 굴림은 차지 완료 전에는 일어나면 안 된다")
	_expect(int(start_snapshot.get("void_phantom_decoy_count", -1)) == 0, "환영공은 차지 완료 전에는 생성되면 안 된다")
	var actor_context: Dictionary = state.get_actor_draw_context()
	_expect(bool(actor_context.get("player_void_phantom_charge_active", false)), "차지 중 한미량 전용 스프라이트 상태를 공개해야 한다")
	_expect(int(actor_context.get("player_void_phantom_charge_frame", -1)) == 0, "차지 첫 프레임은 시트 0번 셀이어야 한다")

	var motion := BallFrameMotionController.new()
	var charge_context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_pos": Vector2(360.0, 700.0),
		"player_paddle_size": Vector2(100.0, 50.0),
	}
	for _frame in range(59):
		motion.apply_smasher_void_phantom_charge(scene, 1.0, charge_context, harness["deps"])
	_expect(state.is_charging(), "59프레임까지는 차지가 유지돼야 한다")
	_expect(bool(scene.get("skip_ball_motion_step", false)), "59프레임에는 공 모션 skip이 유지돼야 한다")
	_expect(is_equal_approx(_vec(scene, "ball_pos").x, 410.0), "고정공은 차지 중 이동한 한미량의 중앙을 따라가야 한다")
	_expect(
		is_equal_approx(
			_vec(scene, "ball_pos").y,
			700.0 - 28.6 * SmasherVoidPhantomState.CHARGE_BALL_FORWARD_GAP_MULT
		),
		"고정공은 한미량 패들보다 보스 방향 앞쪽에 머물러야 한다"
	)
	_expect(_vec(scene, "ball_vel") == Vector2.ZERO, "59프레임까지 공 속도는 0이어야 한다")

	motion.apply_smasher_void_phantom_charge(scene, 1.0, charge_context, harness["deps"])
	_expect(not state.is_charging(), "60프레임째에는 차지가 끝나야 한다")
	_expect(not bool(scene.get("skip_ball_motion_step", true)), "발사 프레임에는 stale skip을 반드시 내려야 한다")
	var expected_speed: float = out_vel.length() * SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR
	_expect(is_equal_approx(_vec(scene, "ball_vel").length(), expected_speed), "발사 프레임에는 보존한 -20%% 속도로 공을 복원해야 한다")
	var release_snapshot: Dictionary = state.get_snapshot()
	_expect(int(release_snapshot.get("void_phantom_roll_count", 0)) == 1, "기만 굴림은 차지 해제 시 정확히 한 번이어야 한다")
	_expect(int(release_snapshot.get("void_phantom_decoy_count", 0)) == 2, "차지 해제와 동시에 환영공 2개가 생성돼야 한다")
	_expect(int(state.get_actor_draw_context().get("player_void_phantom_charge_frame", -1)) == -1, "발사 뒤 차지 캐릭터 시트는 즉시 내려가야 한다")

	var cancel_harness: Dictionary = _drive_player_charge_start(_command_snapshot(), out_vel)
	cancel_harness["state"].reset_round()
	_expect(not cancel_harness["state"].is_active(), "라운드 리셋은 진행 중 차지까지 취소해야 한다")
	_expect(cancel_harness["state"].build_draw_context().is_empty(), "차지 취소 뒤 도술 이펙트 컨텍스트가 남으면 안 된다")


# 차징 라이저 SFX 계약. 컷인 동결 동안 볼-패스가 정지하므로(발동 프레임 재생은
# 컷인에만 울리고 차징 구간이 무음이 된다), 라이저는 실제 차징 첫 틱에서 정확히
# 1회 재생돼야 하고, 시간 정지 틱은 트리거가 아니며, 정지는 중단에서만 나간다.
func _test_charge_audio_plays_on_first_real_charge_tick() -> void:
	for voice_path: String in VOID_PHANTOM_VOICE_PATHS:
		var voice_stream: AudioStream = ProjectResourceLoader.load_audio_stream(voice_path)
		_expect(voice_stream != null, "허공환영 한미량 발동 보이스가 로드돼야 한다: %s" % voice_path)
		if voice_stream != null:
			_expect(voice_stream.get_length() > 0.0, "허공환영 발동 보이스 길이는 0보다 커야 한다")
	_expect(
		FileAccess.file_exists("res://assets/sounds/void_phantom_charge.wav"),
		"차징 라이저 WAV 가 리포 에셋 트리에 편입돼 있어야 한다"
	)
	_expect(
		FileAccess.file_exists("res://assets/sounds/void_phantom_launch.wav"),
		"발사 블라스트 WAV 가 리포 에셋 트리에 편입돼 있어야 한다"
	)
	var audio_registry: Object = load("res://scripts/audio/smasher_skill_audio.gd").new()
	_expect(
		str(audio_registry.get_spec("void_phantom_voice").get("path", "")) == VOID_PHANTOM_VOICE_PATHS[0],
		"void_phantom_voice 큐는 첫 번째 한미량 발동 보이스를 기본 스트림으로 가져야 한다"
	)
	for voice_path: String in VOID_PHANTOM_VOICE_PATHS:
		_expect(
			audio_registry.get_voice_prewarm_stream_paths().has(voice_path),
			"모든 허공환영 보이스 후보가 프리웜 경로에 포함돼야 한다: %s" % voice_path
		)
	_expect(
		audio_registry.get_skill_prewarm_stream_paths().has(
			"res://assets/sounds/void_phantom_charge.wav"
		),
		"차징 라이저는 스매셔 스킬 큐로 등록돼 프리웜 경로에 포함돼야 한다"
	)
	_expect(
		audio_registry.get_skill_prewarm_stream_paths().has(
			"res://assets/sounds/void_phantom_launch.wav"
		),
		"발사 블라스트는 스매셔 스킬 큐로 등록돼 프리웜 경로에 포함돼야 한다"
	)

	var audio_host := Node.new()
	get_root().add_child(audio_host)
	var production_audio := GameAudio.new()
	production_audio.owner_node = audio_host
	production_audio._setup_smasher_skill_sfx()
	_expect(production_audio.mika_void_phantom_voice_sfx != null, "허공환영 보이스 플레이어가 생성돼야 한다")
	_expect(production_audio.mika_void_phantom_voice_streams.size() == 2, "허공환영 보이스 후보 2개가 로드돼야 한다")
	var probe_streams: Array[AudioStream] = [AudioStreamGenerator.new(), AudioStreamGenerator.new()]
	production_audio.mika_void_phantom_voice_streams = probe_streams
	production_audio.play_void_phantom_cast()
	_expect(
		probe_streams.has(production_audio.mika_void_phantom_voice_sfx.stream),
		"play_void_phantom_cast는 설정된 한미량 발동 보이스 후보 중 하나를 골라야 한다"
	)
	production_audio.mika_void_phantom_voice_streams = []
	production_audio = null
	audio_host.free()

	var audio := FakeAudio.new()
	var harness: Dictionary = _drive_player_charge_start(
		_command_snapshot(), Vector2(4.0, -12.0), {}, {"audio": audio}
	)
	var state: Object = harness["state"]
	_expect(state.is_charging(), "라이저 레그 사전조건: 차징 시작")
	_expect(audio.cast_count == 1, "발동 접촉 프레임에는 시전 SFX 가 나가야 한다")
	_expect(
		audio.charge_count == 0,
		"발동(컷인) 프레임에 라이저가 나가면 컷인에만 울리고 차징 구간이 무음이 된다"
	)

	var motion := BallFrameMotionController.new()
	var charge_context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_pos": Vector2(330.0, 700.0),
		"player_paddle_size": Vector2(100.0, 50.0),
	}
	# 시간 정지 틱(fps_scale 0)은 경과가 전진하지 않으므로 라이저 트리거가 아니다.
	motion.apply_smasher_void_phantom_charge(harness["scene"], 0.0, charge_context, harness["deps"])
	_expect(audio.charge_count == 0, "시간 정지 틱은 라이저를 발사하면 안 된다")
	motion.apply_smasher_void_phantom_charge(harness["scene"], 1.0, charge_context, harness["deps"])
	_expect(audio.charge_count == 1, "실제 차징 첫 틱은 라이저를 정확히 1회 재생해야 한다")
	for _frame in range(58):
		motion.apply_smasher_void_phantom_charge(harness["scene"], 1.0, charge_context, harness["deps"])
	_expect(audio.charge_count == 1, "차징 유지 틱이 라이저를 재트리거하면 안 된다")
	_expect(audio.launch_count == 0, "발사 블라스트는 차징 중에는 나가면 안 된다")
	motion.apply_smasher_void_phantom_charge(harness["scene"], 1.0, charge_context, harness["deps"])
	_expect(not state.is_charging(), "라이저 레그 사전조건: 60프레임 발사 완료")
	_expect(audio.charge_count == 1, "발사 프레임도 라이저를 재트리거하면 안 된다")
	_expect(audio.charge_stop_count == 0, "정상 발사는 라이저 테일을 끊지 않는다")
	_expect(audio.launch_count == 1, "60프레임 발사 프레임에는 블라스트가 정확히 1회 나가야 한다")

	# 중단 대조군: 서브 대기 리셋은 라이저를 즉시 정지해야 한다.
	var cancel_audio := FakeAudio.new()
	var cancel: Dictionary = _drive_player_charge_start(
		_command_snapshot(), Vector2(4.0, -12.0), {}, {"audio": cancel_audio}
	)
	var cancel_context: Dictionary = charge_context.duplicate(true)
	motion.apply_smasher_void_phantom_charge(cancel["scene"], 1.0, cancel_context, cancel["deps"])
	_expect(cancel_audio.charge_count == 1, "중단 레그 사전조건: 라이저 재생 시작")
	cancel_context["waiting_for_serve"] = true
	motion.apply_smasher_void_phantom_charge(cancel["scene"], 1.0, cancel_context, cancel["deps"])
	_expect(not bool(cancel["state"].is_charging()), "서브 대기 중단은 차징을 리셋해야 한다")
	_expect(cancel_audio.charge_stop_count == 1, "차징 중단은 라이저를 즉시 정지해야 한다")
	_expect(cancel_audio.launch_count == 0, "중단된 차징이 발사 블라스트를 내면 안 된다")


# 발동 타구 감속(-20%) 계약. 실제 step_motion 을 관통한 scene["ball_vel"] 로 본다.
func _test_charge_locks_player_control_for_the_same_60_frames() -> void:
	var harness: Dictionary = _drive_player_charge_start(
		_command_snapshot(), Vector2(5.0, -16.0)
	)
	var state: Object = harness["state"]
	var deps: Dictionary = harness["deps"]
	var input_reader: FakeInputReader = deps["input_reader"]
	input_reader.snapshot = {
		"direction": 1.0,
		"right_pressed": true,
		"down_pressed": true,
		"action_pressed": true,
	}
	var movement := FakePlayerMovementState.new()
	deps["movement_state"] = movement
	var read_count_before: int = input_reader.read_count
	var start_pos := Vector2(330.0, 700.0)
	var config := {
		"special_gauge": 50.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_width": 100.0,
		"paddle_height": 50.0,
	}
	var locked: Dictionary = SmasherPlayerController.new().update(
		1.0 / 60.0, 10, start_pos, 12.0, config, deps
	)
	_expect(state.is_player_control_locked(), "차지 중 상태가 플레이어 조작 잠금을 직접 소유해야 한다")
	_expect(_vec(locked, "player_pos") == start_pos, "차지 1초 동안 방향 입력으로 한미량이 움직이면 안 된다")
	_expect(is_zero_approx(float(locked.get("player_speed", 1.0))), "차지 중 잔류 이동 속도도 0으로 고정해야 한다")
	_expect(input_reader.read_count == read_count_before, "조작 잠금 분기는 이동·대시·초식 입력을 읽기 전에 반환해야 한다")
	_expect(movement.call_count == 1 and is_zero_approx(movement.last_direction), "잠금 중 이동 상태에는 중립 방향만 전달해야 한다")

	var charge_context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_pos": start_pos,
		"player_paddle_size": Vector2(100.0, 50.0),
	}
	for _frame in range(60):
		BallFrameMotionController.new().apply_smasher_void_phantom_charge(
			harness["scene"], 1.0, charge_context, deps
		)
	_expect(not state.is_player_control_locked(), "60프레임 발사와 동시에 플레이어 조작 잠금이 풀려야 한다")
	input_reader.snapshot = {"direction": 1.0, "right_pressed": true}
	var unlocked: Dictionary = SmasherPlayerController.new().update(
		1.0 / 60.0, 70, start_pos, 0.0, config, deps
	)
	_expect(_vec(unlocked, "player_pos").x > start_pos.x, "발사 다음 플레이어 업데이트에는 같은 방향 입력이 다시 이동해야 한다")


func _test_launch_slows_the_ball_and_decoys_together() -> void:
	var out_vel := Vector2(6.0, -18.0)
	var harness: Dictionary = _drive_player_paddle_hit(_command_snapshot(), out_vel)
	var state: Object = harness["state"]
	_expect(state.is_active(), "감속 레그 사전조건: 발동 성공")

	var launched: Vector2 = _vec(harness["scene"], "ball_vel")
	var expected_speed: float = out_vel.length() * SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR
	_expect(
		is_equal_approx(launched.length(), expected_speed),
		"발동 타구는 나가는 공속을 -20%%로 눌러 scene 에 반영해야 한다 (%.3f vs %.3f)" % [launched.length(), expected_speed]
	)
	_expect(
		is_equal_approx(launched.angle(), out_vel.angle()),
		"감속은 크기만 바꾼다 — 각도가 틀어지면 '맞은 각도로 나간다' 계약이 깨진다"
	)

	# 환영이 실제 공보다 빠르면 어느 쪽이 진짜인지 첫 프레임에 들통난다.
	var decoy_speeds: Array = _decoy_speeds(state)
	_expect(not decoy_speeds.is_empty(), "감속 레그 사전조건: 환영 생성")
	for speed_value in decoy_speeds:
		_expect(
			is_equal_approx(float(speed_value), expected_speed),
			"환영은 감속된 실제 공과 같은 속력이어야 한다 (%.3f vs %.3f)" % [speed_value, expected_speed]
		)
	_expect(
		is_equal_approx(float(state.peek_suppressed_launch_speed()), out_vel.length()),
		"복원용 원속은 감속 '전' 크기를 들고 있어야 한다"
	)


# ⚠️최저속 하한은 ball_vel 클램프 + impact_boost 재승수로 이중이라, 한쪽만 풀면
# 감속이 조용히 먹힌다. 실제 apply_ball_speed_limits 를 태워 양쪽을 함께 본다.
func _test_slow_survives_the_minimum_rally_speed_floor() -> void:
	# 게이트의 전제 자체를 먼저 못 박는다 — 평범한 랠리 타구를 -20% 하면
	# 실 정책 하한 아래로 내려가므로 게이트가 없으면 감속이 무력화된다.
	var floor_speed: float = float(BallSpeedPolicy.new().get_minimum_rally_speed({}))
	_expect(
		11.0 * SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR < floor_speed,
		"게이트 전제 붕괴: -20%% 한 평범한 타구가 실 하한(%.2f) 위면 이 게이트는 무의미하다" % floor_speed
	)

	var motion := BallFrameMotionController.new()
	var physics := FloorBallPhysics.new()
	var slowed := Vector2(0.0, -9.0)

	var armed: Object = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -15.0))["state"]
	_expect(float(armed.peek_suppressed_launch_speed()) > 0.0, "하한 레그 사전조건: 감속 창 열림")
	var armed_scene := {"ball_vel": slowed, "ball_impact_boost": 1.0, "max_ball_speed": 26.0}
	motion.apply_ball_speed_limits(
		armed_scene, {"ball_physics": physics, "smasher_void_phantom_state": armed}
	)
	_expect(
		is_equal_approx(_vec(armed_scene, "ball_vel").length(), slowed.length()),
		"감속 창에서는 최저속 클램프가 공속을 되돌리면 안 된다 (%.3f)" % _vec(armed_scene, "ball_vel").length()
	)
	_expect(
		is_equal_approx(float(armed_scene.get("ball_impact_boost", 0.0)), 1.0),
		"impact_boost 재승수까지 막아야 실효 이동거리가 실제로 느려진다"
	)

	# ⭐대조군: 창이 닫힌 평범한 공에서 하한이 죽으면 전역 회귀다.
	var idle_scene := {"ball_vel": slowed, "ball_impact_boost": 1.0, "max_ball_speed": 26.0}
	motion.apply_ball_speed_limits(
		idle_scene,
		{"ball_physics": physics, "smasher_void_phantom_state": SmasherVoidPhantomState.new()}
	)
	_expect(
		is_equal_approx(_vec(idle_scene, "ball_vel").length(), physics.minimum_rally_speed),
		"허공환영 창 밖에서는 최저속 하한이 그대로 살아 있어야 한다 (%.3f)" % _vec(idle_scene, "ball_vel").length()
	)


# 감속 창의 계약은 "보스가 가드할 때까지"다. ⚠️상태 헬퍼 반환값만 보면 실경로를
# 안 지나므로, 실제 PaddleBounceController 를 보스(is_player=false)로 태운다.
func _test_boss_guard_restores_the_original_speed() -> void:
	var harness: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -18.0))
	var state: Object = harness["state"]
	var original_speed: float = float(state.peek_suppressed_launch_speed())
	_expect(original_speed > 0.0, "복원 레그 사전조건: 감속 창 열림")
	var slowed_vel: Vector2 = _vec(harness["scene"], "ball_vel")

	var guarded_speed: float = _vec(_drive_boss_guard_bounce(slowed_vel, state), "ball_vel").length()
	_expect(
		guarded_speed >= original_speed - 0.01,
		"보스 가드 반사는 원속으로 되돌아와야 한다 — 아니면 감속이 랠리 전체로 샌다 (%.3f < %.3f)"
			% [guarded_speed, original_speed]
	)
	_expect(
		is_equal_approx(float(state.peek_suppressed_launch_speed()), 0.0),
		"가드 1회로 창이 닫혀야 한다(최저속 하한도 즉시 복귀)"
	)

	# ⭐대조군: 감속 창이 없는 평범한 보스 반사는 이 복원을 받으면 안 된다.
	# 랠리 가속분까지 감안해 '창 유무로 결과가 갈리는지'로 판정한다.
	var plain_speed: float = _vec(
		_drive_boss_guard_bounce(slowed_vel, SmasherVoidPhantomState.new()), "ball_vel"
	).length()
	_expect(
		guarded_speed > plain_speed + 0.5,
		"감속 창이 있을 때만 원속 복원이 일어나야 한다 (창: %.3f, 대조군: %.3f)" % [guarded_speed, plain_speed]
	)


# 보스 가드 없이 하강 전환한 공(디플렉트 등)에서 창이 남으면, 한참 뒤의 무관한
# 보스 반사가 이 원속으로 부풀려진다(스테일 복원).
func _test_slow_window_closes_without_a_boss_guard() -> void:
	var harness: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -12.0))
	var state: Object = harness["state"]
	_expect(float(state.peek_suppressed_launch_speed()) > 0.0, "누수 레그 사전조건: 감속 창 열림")
	state.apply_ball_path_tick(1.0, _descending_context(), harness["deps"])
	_expect(
		is_equal_approx(float(state.peek_suppressed_launch_speed()), 0.0),
		"가드 없이 하강 전환하면 감속 창은 닫혀야 한다"
	)

	# 라운드 리셋도 창을 남기면 안 된다(다음 라운드 첫 보스 반사가 부풀려진다).
	var live: Object = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -12.0))["state"]
	_expect(float(live.peek_suppressed_launch_speed()) > 0.0, "리셋 레그 사전조건: 감속 창 열림")
	live.reset_round()
	_expect(
		is_equal_approx(float(live.peek_suppressed_launch_speed()), 0.0),
		"라운드 리셋은 감속 창을 지워야 한다"
	)


func _test_decoy_count_is_always_two() -> void:
	# 화면상 공 총 3개 = 실제 공 1 + 좌우 환영 2. 확률 분기로 한쪽 환영만 빠지는
	# 회귀를 막기 위해 여러 번의 실제 접촉-차지-해제 경로를 반복한다.
	seed(20260803)
	for index in range(20):
		var harness: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -11.0))
		var state: Object = harness["state"]
		var count: int = int(state.get_snapshot().get("void_phantom_decoy_count", 0))
		_expect(count == 2, "허공환영은 항상 가짜 공 2개를 발사해야 한다 (관측: %d)" % count)
		var draw_decoys: Array = state.build_draw_context().get("decoys", [])
		if draw_decoys.size() == 2:
			var left_decoy: Dictionary = draw_decoys[0]
			var right_decoy: Dictionary = draw_decoys[1]
			var left_vel: Vector2 = _vec(left_decoy, "vel")
			var right_vel: Vector2 = _vec(right_decoy, "vel")
			_expect(
				left_vel.x < 0.0 and right_vel.x > 0.0,
				"고정 환영 2개는 수직 타구 기준 좌우 한 개씩 갈라져야 한다"
			)


func _test_launch_requires_the_full_command() -> void:
	var no_down: Dictionary = _drive_player_paddle_hit({"action_pressed": true}, Vector2(4.0, -10.0))
	_expect(not no_down["state"].is_active(), "좌클릭만으로는 발동하면 안 된다")

	var no_click: Dictionary = _drive_player_paddle_hit({"down_pressed": true}, Vector2(4.0, -10.0))
	_expect(not no_click["state"].is_active(), "↓만으로는 발동하면 안 된다")

	var locked: Dictionary = _drive_player_paddle_hit(
		_command_snapshot(), Vector2(4.0, -10.0), {"player_skill_input_locked": true}
	)
	_expect(
		not locked["state"].is_active(),
		"볼-패스는 raw 리더를 들고 있으므로 변신/스턴 락을 발동 지점에서 재검사해야 한다"
	)

	var descending: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(4.0, 10.0))
	_expect(not descending["state"].is_active(), "하강 타구는 기만할 비행이 없어 발동하면 안 된다")

	var broke: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(4.0, -10.0), {}, {}, 250.0)
	_expect(not broke["state"].is_active(), "기력 320 미만이면 발동하면 안 된다")


func _test_one_shot_does_not_respawn_on_later_ascents() -> void:
	# 1회성 계약: 발동 1회 = 환영 1세트. 이후 상승/재상승은 새 환영을 만들지 않는다.
	var harness: Dictionary = _drive_player_paddle_hit(_command_snapshot(), Vector2(0.0, -10.0))
	var state: Object = harness["state"]
	var first_roll: int = int(state.get_snapshot().get("void_phantom_roll_count", 0))
	var deps: Dictionary = harness["deps"]

	for index in range(5):
		state.apply_ball_path_tick(1.0, _ascending_context(), deps)
	_expect(
		int(state.get_snapshot().get("void_phantom_roll_count", 0)) == first_roll,
		"공 경로 틱은 새 기만 굴림을 만들지 않아야 한다(1회성)"
	)

	# 하강 → 재상승 사이클을 돌려도 재스폰이 없어야 한다.
	state.apply_ball_path_tick(1.0, _descending_context(), deps)
	state.apply_ball_path_tick(1.0, _ascending_context(), deps)
	_expect(
		int(state.get_snapshot().get("void_phantom_roll_count", 0)) == first_roll,
		"재상승은 지속형 아이템처럼 환영을 재생성하면 안 된다"
	)


func _test_contact_ownership_yields_power_smash_and_drive() -> void:
	# ⚠️천뢰격/벽력타는 스텁이 없으면 어차피 activated=false 라서, 스텁 없이
	# "발동 안 했다"만 보면 공허-GREEN 이다. 반드시 '발동하는' 스텁을 꽂고
	# 소유권 주장 유무로 결과가 갈리는지를 본다.
	var claimed: Dictionary = _drive_contact_routers(_command_snapshot(), true)
	_expect(
		not bool(claimed["power"].get("activated", false)),
		"허공환영이 소유권을 주장한 접촉에서 천뢰격이 발동하면 두 초식이 같은 타구를 다툰다"
	)
	_expect(
		is_equal_approx(float(claimed["power"].get("special_gauge", -1.0)), 400.0),
		"양보한 접촉은 기력을 건드리지 않아야 한다"
	)
	_expect(not bool(claimed["drive"].get("activated", false)), "허공환영 소유 접촉에서는 벽력타도 양보해야 한다")

	# ⭐대조군 1: 같은 입력이라도 허공환영 미장착이면 기존 초식이 그대로 발동한다.
	var unequipped: Dictionary = _drive_contact_routers(_command_snapshot(), false)
	_expect(
		bool(unequipped["power"].get("activated", false)),
		"허공환영 미장착 빌드는 천뢰격 접촉 동작이 100% 유지돼야 한다"
	)
	_expect(
		bool(unequipped["drive"].get("activated", false)),
		"허공환영 미장착 빌드는 벽력타 접촉 동작이 100% 유지돼야 한다"
	)

	# ⭐대조군 2: 장착돼 있어도 커맨드를 안 눌렀으면 양보하지 않는다.
	var no_command: Dictionary = _drive_contact_routers({"action_pressed": true}, true)
	_expect(
		bool(no_command["power"].get("activated", false)),
		"↓ 없이 좌클릭만 누른 접촉은 천뢰격 소유이며 양보 대상이 아니다"
	)

	# ⭐대조군 3: 기력 320 미만이면 소유권을 주장하지 않는다.
	var poor: Dictionary = _drive_contact_routers(_command_snapshot(), true, 250.0)
	_expect(
		bool(poor["power"].get("activated", false)),
		"기력 부족으로 허공환영이 못 나가는 접촉까지 양보시키면 기존 초식이 죽는다"
	)


func _test_warp_gate_hold_is_suppressed_by_the_command() -> void:
	# ↓ + 좌클릭 = 허공환영 커맨드. 실제로 발동 가능하면 건곤환문 무장을 막는다.
	var armed: Dictionary = _drive_warp_gate_hold(_command_snapshot(), 999.0)
	_expect(
		not bool(armed["result"].get("activated", false)),
		"좌클릭이 함께 눌린 ↓ 홀드는 허공환영 커맨드이므로 건곤환문 무장을 막아야 한다"
	)

	# ⭐대조군 1: 좌클릭 없이 ↓만 홀드하면 건곤환문은 그대로 열려야 한다.
	var plain: Dictionary = _drive_warp_gate_hold({"down_pressed": true}, 999.0)
	_expect(
		bool(plain["result"].get("activated", false)),
		"좌클릭 없는 ↓ 홀드는 기존 건곤환문 동작 그대로여야 한다"
	)

	# ⭐대조군 2: 기력이 건곤환문(100)은 되지만 허공환영(320)은 안 되는 구간.
	# 허공환영이 못 나가는 입력이므로 소유권도 없다 — 건곤환문이 열려야 한다.
	var poor: Dictionary = _drive_warp_gate_hold(_command_snapshot(), 250.0)
	_expect(
		bool(poor["result"].get("activated", false)),
		"기력 100~319 구간에서 건곤환문이 봉인되면 허공환영은 쓰지도 못한 채 초식 하나가 죽는다"
	)

	# ⭐대조군 3: 허공환영만 쿨타임 중(70초). 건곤환문은 준비돼 있으므로 열려야 한다.
	var cooling: Dictionary = _drive_warp_gate_hold(
		_command_snapshot(), 999.0, {"void_phantom": 12.0}
	)
	_expect(
		bool(cooling["result"].get("activated", false)),
		"허공환영 70초 쿨 내내 건곤환문이 봉인되면 안 된다"
	)

	# ⭐대조군 4: 이미 환영이 날고 있으면 재발동 불가 = 그 입력의 임자가 아니다.
	var busy: Dictionary = _drive_warp_gate_hold(_command_snapshot(), 999.0, {}, true)
	_expect(
		bool(busy["result"].get("activated", false)),
		"환영 비행 중에는 허공환영이 재발동 불가이므로 건곤환문 소유권을 뺏으면 안 된다"
	)

	# ⭐대조군 5: 입력락. 건곤환문도 같이 막히는 상태라 발동 여부로는 갈리지 않으므로
	# 소유권 술어 자체가 false 인지를 본다(락 해제 후 정상 무장 보장).
	var locked_state := SmasherVoidPhantomState.new()
	var locked_deps: Dictionary = _build_warp_deps()
	_expect(
		not locked_state.is_command_armable(
			4000, 999.0, {"ball_active": true, "player_skill_input_locked": true}, locked_deps
		),
		"입력락 중에는 허공환영이 발동 불가이므로 소유권을 주장하면 안 된다"
	)


# 발동 프레임 계약: 실제 공은 접촉 지점에 머물고 나가는 속도는 다음 프레임부터
# 적분된다. 환영이 같은 프레임에 한 틱 나가면 첫 렌더부터 실제 공보다 앞서
# 가는 눈에 보이는 텔이 된다. ⚠️step_motion 만 도는 하네스는 이 결함을 못 잡는다 —
# ball_update_controller 의 실제 순서(step_motion → 환영 틱)를 그대로 재현한다.
func _test_launch_frame_does_not_advance_ahead_of_the_real_ball() -> void:
	var harness: Dictionary = _drive_full_ball_frame(_command_snapshot(), Vector2(0.0, -12.0))
	var state: Object = harness["state"]
	_expect(state.is_active(), "발동 프레임 레그 사전조건: 발동 성공")

	var contact_pos: Vector2 = _vec(harness["scene"], "ball_pos")
	var launch_draw_context: Dictionary = state.build_draw_context()
	var launch_origin_before: Vector2 = _vec(launch_draw_context, "launch_origin")
	var launch_serial_before: int = int(launch_draw_context.get("launch_serial", 0))
	_expect(
		bool(launch_draw_context.get("has_launch_origin", false)),
		"발동 균열 유효성은 흔들림 합산 좌표가 아니라 명시적 bool로 전달돼야 한다"
	)
	_expect(launch_serial_before > 0, "성공한 발동은 양수 launch_serial을 가져야 한다")
	_expect(
		launch_origin_before == contact_pos,
		"발동 균열 앵커는 타구 접촉 지점에 고정돼야 한다 (anchor=%s contact=%s)"
			% [str(launch_origin_before), str(contact_pos)]
	)
	var launch_positions: Array = _decoy_positions(state)
	_expect(not launch_positions.is_empty(), "발동 프레임에 환영이 존재해야 한다")
	for pos_value in launch_positions:
		var pos: Vector2 = pos_value
		_expect(
			is_equal_approx(pos.y, contact_pos.y),
			"발동 프레임의 환영은 실제 공(접촉 지점)과 같은 높이여야 한다 (환영 y=%.2f, 공 y=%.2f)" % [pos.y, contact_pos.y]
		)

	# 다음 틱부터는 정상적으로 나간다 — 가드가 '영구 정지'가 아님을 함께 봉인한다.
	BallFrameMotionController.new().apply_smasher_void_phantom_decoys(
		harness["scene"], 1.0, harness["context"], harness["deps"]
	)
	var next_positions: Array = _decoy_positions(state)
	var launch_origin_after: Vector2 = _vec(state.build_draw_context(), "launch_origin")
	_expect(
		launch_origin_after == launch_origin_before,
		"발동 균열이 상승하는 환영을 따라가면 안 된다 (before=%s after=%s)"
			% [str(launch_origin_before), str(launch_origin_after)]
	)
	_expect(next_positions.size() == launch_positions.size(), "다음 틱에도 환영 수가 유지돼야 한다")
	for index in range(next_positions.size()):
		var moved: Vector2 = next_positions[index]
		_expect(
			moved.y < contact_pos.y - 1.0,
			"발동 다음 틱부터는 환영이 실제 공과 함께 상승해야 한다 (y=%.2f)" % moved.y
		)

	var second_harness: Dictionary = _drive_full_ball_frame(
		_command_snapshot(), Vector2(0.0, -12.0)
	)
	var second_serial: int = int(
		second_harness["state"].build_draw_context().get("launch_serial", 0)
	)
	_expect(
		second_serial > launch_serial_before,
		"새 발동 serial은 상태 인스턴스/라운드가 달라도 증가해 슬롯 잔상을 분리해야 한다"
	)


func _test_boss_ai_substitutes_locked_decoy_and_falls_back() -> void:
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	var deps := _build_deps()
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	state.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 620.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_finish_direct_charge(state, deps)
	_expect(state.is_active(), "기만 레그 사전조건: 발동 성공")

	var peek: Dictionary = state.peek_deception_ball_context()
	_expect(bool(peek.get("active", false)), "확률 1.0 이면 반드시 환영 하나가 잠겨야 한다")

	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	registry.cached_instances["smasher_void_phantom_state"] = state
	var context: Dictionary = BossAiContextBuilder.new().build_context(owner, registry)
	_expect(bool(context.get("void_phantom_deception_active", false)), "보스 AI 컨텍스트가 기만 활성을 실어야 한다")
	_expect(
		_vec(context, "ball_pos") == _vec(peek, "ball_pos"),
		"보스 AI 는 실제 공이 아니라 잠긴 환영 좌표를 추적해야 한다"
	)

	# 하강 프레임 stale-lock 가드: 공이 이미 내려오면 즉시 진짜 공으로 폴백.
	owner.ball_vel = Vector2(3.0, 9.0)
	var descent: Dictionary = BossAiContextBuilder.new().build_context(owner, registry)
	_expect(
		not bool(descent.get("void_phantom_deception_active", false)),
		"하강 프레임은 공 틱이 락을 풀기 전에도 진짜 공으로 폴백해야 한다"
	)
	_expect(_vec(descent, "ball_pos") == owner.ball_pos, "폴백 프레임은 실제 공 좌표를 실어야 한다")

	# 확률 실패 굴림은 잠금 없음 = 기만 없음.
	var missed := SmasherVoidPhantomState.new()
	missed.deception_chance_override = 0.0
	var missed_deps := _build_deps()
	var missed_reader := FakeInputReader.new()
	missed_reader.snapshot = _command_snapshot()
	missed_deps["input_reader"] = missed_reader
	missed.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 620.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		missed_deps
	)
	_finish_direct_charge(missed, missed_deps)
	_expect(
		not bool(missed.peek_deception_ball_context().get("active", false)),
		"굴림 실패는 실제 공 추적으로 남아야 한다"
	)


func _test_locked_decoy_prediction_and_boss_settle_do_not_jitter() -> void:
	# 실제 허공환영 분신 → AI 컨텍스트 치환 → 예측기 → BossAiState 이동까지
	# 연속 관통한다. generic resolver만 직접 부르면 분신 타깃 자체가 프레임마다
	# 바뀌는 결함과 도착 후 한계 순환을 구별할 수 없다.
	seed(73131)
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	# 이 레그의 계약은 '확정 목표를 추적하는 동안'의 예측 안정성 + 정착이다.
	# 곁눈질은 의도적으로 목표를 흔드는 별개 계약이므로 여기서는 끄고, 곁눈질
	# 자체는 _test_boss_attention_wavers_but_returns_to_the_commit_target 가 본다.
	state.attention_glance_enabled = false
	var deps := _build_deps()
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	var real_ball_vel := Vector2(4.0, -10.0)
	state.try_launch_on_player_hit(
		real_ball_vel,
		{"ball_pos": Vector2(380.0, 620.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_finish_direct_charge(state, deps)
	_expect(state.is_active(), "허공환영 보스 정착 레그 사전조건: 발동 성공")

	var owner := FakeOwner.new()
	owner.ball_vel = real_ball_vel * SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR
	var registry := FakeRegistry.new()
	registry.cached_instances["smasher_void_phantom_state"] = state
	var context_builder := BossAiContextBuilder.new()
	var predictor := BossAiPredictionState.new()
	var ai_state := BossAiState.new()
	var initial_context: Dictionary = context_builder.build_context(owner, registry)
	initial_context["boss_mistake_chance"] = 0.0
	initial_context["boss_dash_enabled"] = false
	var target_x: float = predictor.predict_exact_arrival_x(
		_vec(initial_context, "ball_pos"),
		_vec(initial_context, "ball_vel"),
		float(initial_context.get("prediction_play_left", 0.0)),
		float(initial_context.get("prediction_play_right", 760.0)),
		float(initial_context.get("boss_paddle_width", 100.0)),
		initial_context,
		1.0
	)
	var boss_width: float = float(initial_context.get("boss_paddle_width", 100.0))
	# 정확히 일치시키면 데드존 없는 구 구현도 분기를 타지 않아 공허-GREEN이다.
	var boss_pos := Vector2(target_x - boss_width * 0.5 + 0.4, 25.0)
	var boss_vel := 0.0
	var target_min := INF
	var target_max := -INF
	var boss_min := INF
	var boss_max := -INF
	var sampled_frames := 0

	for frame in range(72):
		var context: Dictionary = context_builder.build_context(owner, registry)
		if not bool(context.get("void_phantom_deception_active", false)):
			break
		context["boss_mistake_chance"] = 0.0
		context["boss_dash_enabled"] = false
		var predicted_x: float = predictor.predict_exact_arrival_x(
			_vec(context, "ball_pos"),
			_vec(context, "ball_vel"),
			float(context.get("prediction_play_left", 0.0)),
			float(context.get("prediction_play_right", 760.0)),
			float(context.get("boss_paddle_width", 100.0)),
			context,
			1.0
		)
		target_min = minf(target_min, predicted_x)
		target_max = maxf(target_max, predicted_x)
		var result: Dictionary = ai_state.update(1.0 / 60.0, boss_pos, boss_vel, context)
		boss_pos = _vec(result, "boss_pos")
		boss_vel = float(result.get("boss_vel", 0.0))
		if frame >= 12:
			var boss_center: float = boss_pos.x + boss_width * 0.5
			boss_min = minf(boss_min, boss_center)
			boss_max = maxf(boss_max, boss_center)
			sampled_frames += 1
		state.apply_ball_path_tick(1.0, {"ball_vel": owner.ball_vel, "waiting_for_serve": false}, deps)

	_expect(sampled_frames >= 48, "허공환영 보스 정착 레그는 충분한 기만 비행 프레임을 관통해야 한다")
	_expect(
		target_max - target_min < 0.01,
		"잠긴 환영의 예측 목표는 비행 중 흔들리지 않아야 한다 (span=%.4fpx)" % (target_max - target_min)
	)
	_expect(
		boss_max - boss_min < 0.2,
		"잠긴 환영 목표에 도착한 보스가 제자리 진동하면 안 된다 (peak-to-peak=%.3fpx)" % (boss_max - boss_min)
	)


# 얼타는 연출 계약: 곁눈질이 실제로 목표를 흔들되, 간파 전에는 반드시 확정
# 목표로 되돌아온다(= 판정을 바꾸지 않는다).
# 분산 폭 계약. 상수만 읽으면 실제 궤적이 얼마나 벌어지는지는 아무도 안 본다 —
# 실제 공이 보스 라인에 닿는 시점의 좌우 분리폭(px)을 잰다.
# ⚠️보스 패들은 100px 이다. 분리폭이 그 아래면 보스가 한 자리에서 둘 다 커버해
# 기만 자체가 성립하지 않는다.
func _test_decoys_spread_wide_enough_to_beat_one_paddle() -> void:
	seed(555001)
	var real_speed := 10.0
	var start_y := 700.0
	var arrival_frames: int = int(
		(start_y - SmasherVoidPhantomState.REAL_BALL_INTERCEPT_Y) / real_speed
	)
	var min_separation := INF
	var max_separation := -INF
	for trial in range(40):
		var state := SmasherVoidPhantomState.new()
		state.deception_chance_override = 1.0
		state.attention_glance_enabled = false
		var deps := _build_deps()
		var reader := FakeInputReader.new()
		reader.snapshot = _command_snapshot()
		deps["input_reader"] = reader
		# 수직 타구 → 분리폭이 온전히 환영 각도에서만 나온다.
		state.try_launch_on_player_hit(
			Vector2(0.0, -real_speed / SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR),
			{"ball_pos": Vector2(380.0, start_y), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
			deps
		)
		_finish_direct_charge(state, deps)
		if not state.is_active():
			continue
		for frame in range(arrival_frames):
			if not state.is_active():
				break
			state.apply_ball_path_tick(1.0, _rising_real_ball_context(frame, start_y, real_speed), deps)
		for pos_value in _decoy_positions(state):
			var separation: float = absf(float(pos_value.x) - 380.0)
			min_separation = minf(min_separation, separation)
			max_separation = maxf(max_separation, separation)

	# ⚠️임계는 '보스 패들보다 넓다' 같은 느슨한 값이면 안 된다 — 구 각도(10~22°)의
	# 실측이 106~228px 이라 그 정도는 그대로 통과해 변별력이 0이 된다.
	# 현행(24~35°)은 좁은 케이스부터 더 벌어져야 한다. 구 18~34° 실측 최소
	# 188px가 그대로면 통과하지 못하도록 최소 임계를 그 위에 둔다.
	_expect(max_separation > -INF, "분산 레그 사전조건: 보스 라인 시점에 살아있는 환영 관측")
	print("void_phantom_runtime_spread: min=%.1fpx max=%.1fpx" % [min_separation, max_separation])
	_expect(
		min_separation >= 235.0,
		"가장 좁게 갈라진 환영도 실 공에서 보스 패들 두 칸 이상 벌어져야 한다 (최소 %.1fpx)" % min_separation
	)
	_expect(
		max_separation >= 300.0,
		"넓게 갈라진 케이스가 패들 세 칸에 못 미치면 '넓게 분산'이 아니다 (최대 %.1fpx)" % max_separation
	)


func _test_boss_attention_wavers_but_returns_to_the_commit_target() -> void:
	seed(20260731)
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	var deps := _build_deps()
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	state.try_launch_on_player_hit(
		Vector2(4.0, -10.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_finish_direct_charge(state, deps)
	_expect(state.is_active(), "곁눈질 레그 사전조건: 발동 성공")
	var commit_index: int = int(state.get_snapshot().get("void_phantom_locked_decoy_index", -1))
	_expect(commit_index >= 0, "곁눈질 레그 사전조건: 기만 굴림 성공(확정 목표 존재)")
	var owner := FakeOwner.new()
	owner.ball_pos = Vector2(380.0, 700.0)
	owner.ball_vel = Vector2(4.0, -10.0) * SmasherVoidPhantomState.LAUNCH_SPEED_SLOW_FACTOR
	var registry := FakeRegistry.new()
	registry.cached_instances["smasher_void_phantom_state"] = state
	var context_builder := BossAiContextBuilder.new()

	var glance_frames := 0
	var commit_frames := 0
	var routed_glance_frames := 0
	var returned_after_glance := false
	var was_glancing := false
	for frame in range(90):
		if not state.is_active() or bool(state.get_snapshot().get("void_phantom_deception_revealed", false)):
			break
		var attention: int = int(state.get_snapshot().get("void_phantom_attention_index", -1))
		if attention == commit_index:
			commit_frames += 1
			if was_glancing:
				returned_after_glance = true
			was_glancing = false
		else:
			glance_frames += 1
			was_glancing = true
			# 상태 인덱스만 바뀌고 실전 AI 컨텍스트가 계속 확정 환영을 싣는
			# 공허-GREEN을 막는다. -1은 실공, 그 외는 현재 곁눈질 환영이다.
			var routed: Dictionary = context_builder.build_context(owner, registry)
			var peek: Dictionary = state.peek_deception_ball_context()
			var expected_pos: Vector2 = owner.ball_pos
			if bool(peek.get("active", false)):
				expected_pos = _vec(peek, "ball_pos")
			if _vec(routed, "ball_pos").is_equal_approx(expected_pos):
				routed_glance_frames += 1
		state.apply_ball_path_tick(1.0, _ascending_context(), deps)

	_expect(glance_frames > 0, "보스가 한 번도 다른 공을 쳐다보지 않으면 얼타는 맛이 없다")
	_expect(commit_frames > glance_frames, "곁눈질이 확정 추적보다 길면 기만이 아니라 무작위다 (곁눈질 %d / 확정 %d)" % [glance_frames, commit_frames])
	_expect(returned_after_glance, "곁눈질 뒤 확정 목표로 복귀하지 않으면 판정이 바뀐다")
	_expect(
		routed_glance_frames == glance_frames,
		"곁눈질 전 프레임이 실제 보스 AI 컨텍스트까지 전달돼야 한다 (%d/%d)"
		% [routed_glance_frames, glance_frames]
	)

	# ⭐대조군: 훅을 끄면 곁눈질이 0이어야 한다(위 레그가 무작위 노이즈를 세는 게
	# 아니라 실제로 곁눈질 스케줄을 세고 있음을 보장).
	var steady := SmasherVoidPhantomState.new()
	steady.deception_chance_override = 1.0
	steady.attention_glance_enabled = false
	var steady_deps := _build_deps()
	var steady_reader := FakeInputReader.new()
	steady_reader.snapshot = _command_snapshot()
	steady_deps["input_reader"] = steady_reader
	steady.try_launch_on_player_hit(
		Vector2(4.0, -10.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		steady_deps
	)
	_finish_direct_charge(steady, steady_deps)
	var steady_commit: int = int(steady.get_snapshot().get("void_phantom_locked_decoy_index", -1))
	var steady_glances := 0
	for frame in range(90):
		if not steady.is_active() or bool(steady.get_snapshot().get("void_phantom_deception_revealed", false)):
			break
		if int(steady.get_snapshot().get("void_phantom_attention_index", -1)) != steady_commit:
			steady_glances += 1
		steady.apply_ball_path_tick(1.0, _ascending_context(), steady_deps)
	_expect(steady_glances == 0, "훅을 끈 대조군에서 곁눈질이 나오면 안 된다 (%d 프레임)" % steady_glances)


# 간파 계약: 환영이 보스 라인에 붙기 '전에' 가짜임을 알아채고, 락을 풀고,
# 반응 대쉬 창을 연다. ⚠️환영 소멸을 기다리면 실제 공이 이미 지나간 뒤다.
func _test_deception_reveal_opens_the_reaction_dash_window() -> void:
	seed(4242)
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	var deps := _build_deps()
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	state.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_finish_direct_charge(state, deps)
	_expect(state.is_active(), "간파 레그 사전조건: 발동 성공")
	_expect(
		bool(state.peek_deception_ball_context().get("active", false)),
		"간파 레그 사전조건: 확률 1.0 이면 환영이 잠긴다"
	)
	_expect(not state.peek_reveal_dash_window_active(), "발동 직후에 반응 대쉬 창이 열려 있으면 안 된다")

	# 실제 공: y=700 에서 10px/frame 상승 → 보스 라인(84.3) 도착은 약 61.6 프레임.
	var real_ball_speed := 10.0
	var real_ball_start_y := 700.0
	var real_arrival_frame: float = (
		(real_ball_start_y - SmasherVoidPhantomState.REAL_BALL_INTERCEPT_Y) / real_ball_speed
	)
	var revealed_at := -1
	var window_frames := 0
	var reveal_flash_ratios: Array[float] = []
	for frame in range(400):
		if not state.is_active():
			break
		state.apply_ball_path_tick(
			1.0, _rising_real_ball_context(frame, real_ball_start_y, real_ball_speed), deps
		)
		if bool(state.get_snapshot().get("void_phantom_deception_revealed", false)) and revealed_at < 0:
			revealed_at = frame
		if state.peek_reveal_dash_window_active():
			window_frames += 1
			reveal_flash_ratios.append(
				float(state.build_draw_context().get("reveal_flash_ratio", 0.0))
			)

	_expect(revealed_at >= 0, "실제 공이 보스 라인에 닿기 전에 간파가 일어나야 한다")
	_expect(window_frames > 0, "간파는 반응 대쉬 창을 열어야 한다")
	_expect(
		reveal_flash_ratios.size() >= 8,
		"간파 균열 플래시는 한 틱 항진값이 아니라 10프레임 창을 따라가야 한다"
	)
	if reveal_flash_ratios.size() >= 2:
		_expect(
			reveal_flash_ratios[0] > 0.8 and reveal_flash_ratios[-1] < 0.2,
			"간파 균열 플래시는 강하게 시작해 거의 0까지 감쇠해야 한다 (first=%.2f last=%.2f)"
				% [reveal_flash_ratios[0], reveal_flash_ratios[-1]]
		)
		for ratio_index in range(1, reveal_flash_ratios.size()):
			_expect(
				reveal_flash_ratios[ratio_index] < reveal_flash_ratios[ratio_index - 1],
				"간파 균열 플래시는 매 프레임 단조 감쇠해야 한다 (%d: %.2f -> %.2f)"
					% [
						ratio_index,
						reveal_flash_ratios[ratio_index - 1],
						reveal_flash_ratios[ratio_index],
					]
			)
	_expect(
		is_zero_approx(float(state.build_draw_context().get("reveal_flash_ratio", 0.0))),
		"간파 창이 닫힌 뒤 렌더 비율이 남아 있으면 균열 플래시가 고착된다"
	)
	# ⚠️이 레그의 핵심. 간파가 실제 공 도착 직전에 걸리면 대쉬가 보이지도 않는다.
	# 각도(DECOY_ANGLE)를 넓혀도 이 여유가 유지돼야 한다 — 환영 기준으로 재던
	# 구현에서는 34°에서 이 값이 한 자리로 무너졌다.
	_expect(
		real_arrival_frame - float(revealed_at) >= 12.0,
		"간파는 실제 공 도착보다 충분히 앞서야 반응 대쉬가 보인다 (여유 %.1f 프레임)"
			% (real_arrival_frame - float(revealed_at))
	)
	_expect(
		not bool(state.peek_deception_ball_context().get("active", false)),
		"간파 후에는 락이 풀려 보스가 실제 공을 쫓아야 한다"
	)

	# ⚠️핵심: 간파는 환영이 '터지기 전'이어야 반응할 시간이 남는다. 환영이 이미
	# 소멸한 뒤 열리는 창은 이번 랠리에 아무 의미가 없다.
	var alive_at_reveal := SmasherVoidPhantomState.new()
	alive_at_reveal.deception_chance_override = 1.0
	var alive_deps := _build_deps()
	var alive_reader := FakeInputReader.new()
	alive_reader.snapshot = _command_snapshot()
	alive_deps["input_reader"] = alive_reader
	alive_at_reveal.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		alive_deps
	)
	_finish_direct_charge(alive_at_reveal, alive_deps)
	var decoys_alive_at_reveal := -1
	for frame in range(400):
		if not alive_at_reveal.is_active():
			break
		alive_at_reveal.apply_ball_path_tick(1.0, _rising_real_ball_context(frame), alive_deps)
		if bool(alive_at_reveal.get_snapshot().get("void_phantom_deception_revealed", false)):
			decoys_alive_at_reveal = int(
				alive_at_reveal.get_snapshot().get("void_phantom_decoy_count", 0)
			)
			break
	_expect(
		decoys_alive_at_reveal >= 1,
		"간파 시점에 환영이 이미 전부 터졌다면 반응할 시간이 없다는 뜻이다 (생존 %d)" % decoys_alive_at_reveal
	)


# 배선 + 실제 대쉬. ⚠️상태의 창 플래그만 단언하면 보스가 실제로 튀는지는 아무도
# 안 본다 — 컨텍스트 빌더와 BossAiState.update 를 각각 관통한다.
func _test_reveal_dash_wires_through_context_and_fires_a_real_dash() -> void:
	seed(9001)
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	var deps := _build_deps()
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	state.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_finish_direct_charge(state, deps)
	for frame in range(400):
		if not state.is_active() or state.peek_reveal_dash_window_active():
			break
		state.apply_ball_path_tick(1.0, _rising_real_ball_context(frame), deps)
	_expect(state.peek_reveal_dash_window_active(), "대쉬 배선 레그 사전조건: 간파 창 열림")

	var owner := FakeOwner.new()
	owner.ball_pos = Vector2(600.0, 400.0)
	owner.ball_vel = Vector2(0.0, -6.0)
	var registry := FakeRegistry.new()
	registry.cached_instances["smasher_void_phantom_state"] = state
	var builder := BossAiContextBuilder.new()
	var context: Dictionary = builder.build_context(owner, registry)
	_expect(
		bool(context.get("void_phantom_reveal_dash_pending", false)),
		"간파 창은 보스 AI 컨텍스트로 배선돼야 한다"
	)

	# ⭐대조군 1: 간파하지 않은 상태는 창을 싣지 않는다.
	var fresh_registry := FakeRegistry.new()
	fresh_registry.cached_instances["smasher_void_phantom_state"] = SmasherVoidPhantomState.new()
	_expect(
		not bool(builder.build_context(owner, fresh_registry).get("void_phantom_reveal_dash_pending", false)),
		"간파 전에 대쉬 창이 실리면 보스가 아무 때나 튄다"
	)

	# 일반 예측 대쉬가 절대 못 나가는 배치(수직 갭 335px > 근접 게이트 100px)라,
	# 대쉬가 시작되면 그건 간파 반응 대쉬뿐이다.
	context["boss_mistake_chance"] = 0.0
	var boss_pos := Vector2(300.0, 25.0)
	var ai_state := BossAiState.new()
	ai_state.update(1.0 / 60.0, boss_pos, 0.0, context)
	_expect(ai_state.boss_dash_active, "간파 창에서 보스는 실제로 반응 대쉬를 시작해야 한다")
	var boss_center: float = boss_pos.x + float(context.get("boss_paddle_width", 100.0)) * 0.5
	var lunge: float = absf(ai_state.boss_dash_target_x - boss_center)
	_expect(
		lunge <= BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE + 0.01,
		"반응 대쉬가 상한을 넘으면 기만이 성공한 랠리를 통째로 되돌린다 (%.1fpx)" % lunge
	)
	_expect(lunge > 0.0, "반응 대쉬 목표가 제자리면 연출이 없다")

	# ⭐대조군 2: 같은 배치에서 창이 없으면 대쉬는 안 나간다(일반 대쉬 게이트가 막는다).
	var idle_context: Dictionary = context.duplicate(true)
	idle_context["void_phantom_reveal_dash_pending"] = false
	var idle_ai := BossAiState.new()
	idle_ai.update(1.0 / 60.0, Vector2(300.0, 25.0), 0.0, idle_context)
	_expect(
		not idle_ai.boss_dash_active,
		"간파 창 밖에서 같은 배치가 대쉬를 내면 이 레그는 변별력이 없다"
	)


# 간파 직후의 목표는 별도 직선 근사가 아니라 기존 실공 도착 예측 계약을 쓴다.
# 부스트/감쇠와 실제 보스 충돌선을 일부러 크게 벌려 두면 두 계산은 서로 다른 x를 낸다.
func _test_reveal_dash_uses_exact_real_ball_prediction() -> void:
	var context := {
		"void_phantom_reveal_dash_pending": true,
		"boss_dash_enabled": true,
		"waiting_for_serve": false,
		"ball_active": true,
		"ball_pos": Vector2(400.0, 200.0),
		"ball_vel": Vector2(5.0, -5.0),
		"ball_impact_boost": 2.0,
		"ball_boost_decay_rate": 0.5,
		"ball_min_boost": 0.7,
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"prediction_play_left": 0.0,
		"prediction_play_right": 760.0,
		"boss_y": 25.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"hitbox_padding": 5.0,
		"ball_size": 28.6,
		"boss_mistake_chance": 0.0,
	}
	var boss_pos := Vector2(400.0, 25.0)
	var boss_center: float = boss_pos.x + 50.0
	var predictor := BossAiPredictionState.new()
	var exact_x: float = predictor.predict_exact_arrival_x(
		context["ball_pos"],
		context["ball_vel"],
		context["prediction_play_left"],
		context["prediction_play_right"],
		context["boss_paddle_width"],
		context,
		1.0
	)
	var expected_target: float = boss_center + minf(
		absf(exact_x - boss_center),
		BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE
	)
	var ai_state := BossAiState.new()
	ai_state.update(1.0 / 60.0, boss_pos, 0.0, context)
	_expect(ai_state.boss_dash_active, "정확 예측 대조군에서도 간파 반응 대쉬가 시작돼야 한다")
	_expect(
		is_equal_approx(ai_state.boss_dash_target_x, expected_target),
		"간파 반응 대쉬가 실공의 부스트/감쇠·충돌선을 반영해야 한다 (expected %.3f, got %.3f)"
		% [expected_target, ai_state.boss_dash_target_x]
	)


# 반응 대쉬는 130px짜리 1회성 연출 비트다. 끝나는 순간 일반 체인 대쉬로 갈아타면
# 토큰을 먹고 상한 밖으로 더 달려 기만 성공의 보상을 되돌리므로 종료까지 관통한다.
func _test_reveal_dash_cannot_chain_into_a_normal_dash() -> void:
	var context := {
		"void_phantom_reveal_dash_pending": true,
		"boss_dash_enabled": true,
		"boss_dash_chain_enabled": true,
		"boss_dash_chain_trigger_chance": 1.0,
		"boss_dash_trigger_chance": 1.0,
		"boss_dash_max_tokens": 2,
		"waiting_for_serve": false,
		"ball_active": true,
		"ball_pos": Vector2(650.0, 120.0),
		"ball_vel": Vector2(0.0, -6.0),
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 1.0,
		"ball_min_boost": 1.0,
		"width": 760.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"prediction_play_left": 0.0,
		"prediction_play_right": 760.0,
		"boss_y": 25.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"hitbox_padding": 5.0,
		"ball_size": 28.6,
		"boss_max_speed": 6.3175,
		"boss_mistake_chance": 0.0,
	}
	var boss_pos := Vector2(300.0, 25.0)
	var start_center: float = boss_pos.x + 50.0
	var ai_state := BossAiState.new()
	var result: Dictionary = ai_state.update(1.0 / 60.0, boss_pos, 0.0, context)
	boss_pos = _vec(result, "boss_pos")
	var tokens_after_start: int = ai_state.boss_dash_tokens
	for _frame in range(30):
		if not ai_state.boss_dash_active:
			break
		result = ai_state.update(1.0 / 60.0, boss_pos, float(result.get("boss_vel", 0.0)), context)
		boss_pos = _vec(result, "boss_pos")
	var final_center: float = boss_pos.x + 50.0
	_expect(not ai_state.boss_dash_active, "간파 반응 대쉬는 짧은 1회 이동 뒤 종료돼야 한다")
	_expect(
		ai_state.boss_dash_tokens == tokens_after_start,
		"무료 반응 대쉬 종료가 일반 체인 대쉬를 열어 토큰을 먹으면 안 된다"
	)
	_expect(
		absf(final_center - start_center) <= BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE + 0.01,
		"반응 대쉬 전체 변위가 130px 상한을 넘어가면 안 된다 (%.2fpx)" % absf(final_center - start_center)
	)


func _test_decoy_death_and_round_reset_clear_state() -> void:
	var state := SmasherVoidPhantomState.new()
	state.deception_chance_override = 1.0
	var deps := _build_deps()
	var audio := FakeAudio.new()
	deps["audio"] = audio
	var reader := FakeInputReader.new()
	reader.snapshot = _command_snapshot()
	deps["input_reader"] = reader
	state.try_launch_on_player_hit(
		Vector2(0.0, -14.0),
		{"ball_pos": Vector2(380.0, 700.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		deps
	)
	_expect(audio.cast_count == 1, "발동 시 시전 SFX 가 한 번 나가야 한다")
	_finish_direct_charge(state, deps)

	# 보스 라인까지 밀어 올리면 환영이 팝하며 죽고 초식이 스스로 끝난다.
	for index in range(200):
		if not state.is_active():
			break
		state.apply_ball_path_tick(1.0, _ascending_context(), deps)
	_expect(not state.is_active(), "환영이 전부 소멸하면 1회성 초식은 스스로 종료돼야 한다")
	_expect(audio.pop_count >= 1, "환영 소멸은 팝 SFX 를 내야 한다")
	_expect(
		not bool(state.peek_deception_ball_context().get("active", false)),
		"죽은 환영이 잠금으로 남으면 보스가 유령을 추적한다"
	)

	# 팝 파티클은 초식 종료 후에도 이펙트 경로에서 수명을 마쳐야 한다.
	_expect(state.needs_effect_update(), "남은 팝 파티클은 이펙트 갱신을 요구해야 한다")
	for index in range(40):
		state.update_effects(1.0)
	_expect(not state.needs_effect_update(), "팝 파티클은 수명이 끝나면 정리돼야 한다")
	_expect(not state.has_visible_effects(), "정리 후에는 그릴 것이 남지 않아야 한다")

	# 라운드 리셋은 잔여 상태를 전부 지운다.
	var live := SmasherVoidPhantomState.new()
	var live_deps := _build_deps()
	var live_reader := FakeInputReader.new()
	live_reader.snapshot = _command_snapshot()
	live_deps["input_reader"] = live_reader
	live.try_launch_on_player_hit(
		Vector2(0.0, -10.0),
		{"ball_pos": Vector2(380.0, 620.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 5000},
		live_deps
	)
	_expect(live.is_active(), "리셋 레그 사전조건: 발동 성공")
	live.reset_round()
	_expect(not live.is_active(), "라운드 리셋은 허공환영을 종료해야 한다")
	_expect(not live.has_visible_effects(), "라운드 리셋은 환영/팝을 모두 지워야 한다")
	_expect(live.build_draw_context().is_empty(), "리셋 후 draw 컨텍스트는 비어야 한다")


# ---------------------------------------------------------------------------
# 하네스
# ---------------------------------------------------------------------------

func _command_snapshot() -> Dictionary:
	return {"down_pressed": true, "action_pressed": true}


func _build_deps() -> Dictionary:
	var config := SmasherSkillConfig.new()
	config.unlock_and_equip_skill("void_phantom")
	return {
		"skill_config": config,
		"skill_state": FakeSkillState.new(),
		"power_state": SmasherPowerSmashState.new(),
	}


func _finish_direct_charge(state: Object, deps: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for _frame in range(60):
		result = state.apply_charge_ball_motion(
			1.0,
			{"ball_active": true, "waiting_for_serve": false},
			deps
		)
	return result


# 간파는 '실제 공'의 남은 프레임으로 걸린다. 정지한 ball_pos 를 계속 먹이면
# 간파가 영원히 안 걸려 공허-GREEN 이 되므로, 실 프레임처럼 공을 함께 전진시킨다.
func _rising_real_ball_context(frame: int, start_y: float = 700.0, speed: float = 10.0) -> Dictionary:
	return {
		"ball_vel": Vector2(0.0, -speed),
		"ball_pos": Vector2(380.0, start_y - speed * float(frame)),
	}


func _ascending_context() -> Dictionary:
	return {"ball_vel": Vector2(0.0, -12.0), "ball_pos": Vector2(380.0, 400.0)}


func _descending_context() -> Dictionary:
	return {"ball_vel": Vector2(0.0, 12.0), "ball_pos": Vector2(380.0, 500.0)}


# 실전 발동 경로를 그대로 태운 뒤 60프레임 차지를 완료해, 기존 기만 비행
# 계약 테스트들이 발사 이후 상태를 검증하게 한다.
func _drive_player_paddle_hit(
	input_snapshot: Dictionary,
	out_vel: Vector2,
	extra_context: Dictionary = {},
	extra_deps: Dictionary = {},
	special_gauge: float = 400.0
) -> Dictionary:
	var harness: Dictionary = _drive_player_charge_start(
		input_snapshot, out_vel, extra_context, extra_deps, special_gauge
	)
	var charge_context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_pos": Vector2(330.0, 700.0),
		"player_paddle_size": Vector2(100.0, 50.0),
	}
	for _frame in range(60):
		BallFrameMotionController.new().apply_smasher_void_phantom_charge(
			harness["scene"], 1.0, charge_context, harness["deps"]
		)
	return harness


# 접촉 직후의 차지 시작 상태가 필요한 레그. step_motion -> player paddle contact를
# 관통하며, 상태 메서드 직접 호출로 발동을 위조하지 않는다.
func _drive_player_charge_start(
	input_snapshot: Dictionary,
	out_vel: Vector2,
	extra_context: Dictionary = {},
	extra_deps: Dictionary = {},
	special_gauge: float = 400.0
) -> Dictionary:
	var state := SmasherVoidPhantomState.new()
	var deps := _build_deps()
	deps.merge(extra_deps, true)
	var reader := FakeInputReader.new()
	reader.snapshot = input_snapshot
	deps["input_reader"] = reader
	deps["motion_stepper"] = FakePaddleMotionStepper.new()
	var controller := FakePaddleBounceController.new()
	controller.out_vel = out_vel
	deps["paddle_bounce_controller"] = controller
	deps["smasher_void_phantom_state"] = state

	var scene := {
		"ball_pos": Vector2(380.0, 680.0),
		"ball_vel": Vector2(2.0, 9.0),
		"ball_impact_boost": 1.0,
		"special_gauge": special_gauge,
	}
	var context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"current_msec": 5000,
		"player_pos": Vector2(330.0, 700.0),
		"player_paddle_size": Vector2(100.0, 50.0),
	}
	context.merge(extra_context, true)
	BallMotionEventProcessor.new().step_motion(scene, 1.0, context, deps, {})
	return {"state": state, "scene": scene, "deps": deps}


func _build_warp_deps() -> Dictionary:
	# 두 초식이 같은 ↓ 키를 쓰므로 둘 다 장착된 실전 빌드에서 본다.
	var skill_config := SmasherSkillConfig.new()
	skill_config.unlock_and_equip_skill("warp_gate")
	skill_config.unlock_and_equip_skill("void_phantom")
	return {"skill_config": skill_config, "skill_state": FakeSkillState.new()}


# 건곤환문 홀드를 HOLD_MSEC 넘게 유지시키고 결과를 돌려준다.
func _drive_warp_gate_hold(
	input_snapshot: Dictionary,
	special_gauge: float,
	per_skill_cooldowns: Dictionary = {},
	void_phantom_already_active: bool = false
) -> Dictionary:
	var deps: Dictionary = _build_warp_deps()
	deps["skill_state"].per_skill_remaining = per_skill_cooldowns
	var phantom := SmasherVoidPhantomState.new()
	if void_phantom_already_active:
		# 실전과 같은 경로로 활성화시킨다(플래그 직접 대입 금지).
		var launch_deps: Dictionary = _build_deps()
		var reader := FakeInputReader.new()
		reader.snapshot = _command_snapshot()
		launch_deps["input_reader"] = reader
		phantom.try_launch_on_player_hit(
			Vector2(0.0, -10.0),
			{"ball_pos": Vector2(380.0, 620.0), "ball_active": true, "special_gauge": 400.0, "current_msec": 0},
			launch_deps
		)
	deps["smasher_void_phantom_state"] = phantom
	var config: Dictionary = {"ball_active": true, "player_skill_input_locked": false}
	var gate := SmasherWarpGateState.new()
	gate.update_input(input_snapshot, 0, special_gauge, Vector2(300.0, 690.0), config, deps)
	var result: Dictionary = gate.update_input(
		input_snapshot, 4000, special_gauge, Vector2(300.0, 690.0), config, deps
	)
	return {"gate": gate, "result": result, "phantom": phantom, "deps": deps}


func _decoy_speeds(state: Object) -> Array:
	var speeds: Array = []
	var draw_context: Dictionary = state.build_draw_context()
	for decoy_value in draw_context.get("decoys", []):
		if decoy_value is Dictionary:
			speeds.append(_vec(decoy_value, "vel").length())
	return speeds


# 실제 보스 반사 1회. 무형화 분기는 controller.bounce 호출 전에 걸러지므로
# 여기 도달 = 가드 확정이며, 그 지점이 원속 복원의 소유자다.
func _drive_boss_guard_bounce(ball_vel: Vector2, state: Object) -> Dictionary:
	var context: Dictionary = _boss_bounce_context()
	context["ball_vel"] = ball_vel
	return PaddleBounceController.new().bounce(
		300.0,
		100.0,
		false,
		context,
		{
			"ball_physics": FloorBallPhysics.new(),
			"paddle_bounce_state": PaddleBounceState.new(),
			"smasher_void_phantom_state": state,
		},
		{}
	)


func _boss_bounce_context() -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": Vector2(350.0, 65.0),
		"ball_size": 28.6,
		"player_pos": Vector2(300.0, 700.0),
		"boss_pos": Vector2(300.0, 25.0),
		"player_y": 700.0,
		"boss_y": 25.0,
		"paddle_width": 100.0,
		"paddle_height": 50.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"max_bounce_angle": 60.0,
		"min_ball_speed": 3.0,
		"max_ball_speed": 26.0,
		"impact_boost_max_ball_speed": 26.0,
		"base_ball_speed": 8.0,
		"ball_impact_boost": 1.0,
		"current_msec": 5000,
	}


func _decoy_positions(state: Object) -> Array:
	var positions: Array = []
	var draw_context: Dictionary = state.build_draw_context()
	for decoy_value in draw_context.get("decoys", []):
		if decoy_value is Dictionary:
			positions.append(_vec(decoy_value, "pos"))
	return positions


# ball_update_controller 한 프레임의 실제 순서를 재현한다:
# step_motion(패들 접촉 → 발동) 다음에 같은 프레임의 환영 틱이 한 번 더 돈다.
func _drive_full_ball_frame(input_snapshot: Dictionary, out_vel: Vector2) -> Dictionary:
	var harness: Dictionary = _drive_player_paddle_hit(input_snapshot, out_vel)
	var context := {
		"ball_size": 28.6,
		"selected_character_type": "smasher",
		"ball_active": true,
		"current_msec": 5000,
	}
	BallFrameMotionController.new().apply_smasher_void_phantom_decoys(
		harness["scene"], 1.0, context, harness["deps"]
	)
	harness["context"] = context
	return harness


# 접촉 라우터 두 개를 같은 조건으로 통과시켜 결과를 돌려준다.
func _drive_contact_routers(
	input_snapshot: Dictionary,
	equip_void_phantom: bool,
	special_gauge: float = 400.0
) -> Dictionary:
	var router := PaddleBounceSkillRouter.new()
	router.drive_activation_router = FakeDriveActivationRouter.new()
	var skill_config := SmasherSkillConfig.new()
	if equip_void_phantom:
		skill_config.unlock_and_equip_skill("void_phantom")
	var reader := FakeInputReader.new()
	reader.snapshot = input_snapshot
	var deps := {
		"skill_config": skill_config,
		"skill_state": FakeSkillState.new(),
		"input_reader": reader,
		"smasher_void_phantom_state": SmasherVoidPhantomState.new(),
		"power_activation_controller": FakePowerActivationController.new(),
	}
	var context := {"current_msec": 5000, "ball_active": true}
	return {
		"power": router.try_activate_power_smashing(
			Vector2(380.0, 680.0), true, special_gauge, context, deps, {}
		),
		"drive": router.try_activate_drive(
			10.0, 0.0, 0.0, 1.0, Vector2(380.0, 680.0), 0.0, 0, 0.0, false, false,
			special_gauge, 0.0, context, deps
		),
	}


func _vec(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	return value if value is Vector2 else Vector2.ZERO


func _has_control_token(rows: Array, expected_type: String, expected_value: String = "") -> bool:
	for row_value in rows:
		if not (row_value is Array):
			continue
		for token_value in row_value:
			if not (token_value is Array):
				continue
			var token: Array = token_value
			if token.size() < 2 or str(token[0]) != expected_type:
				continue
			if expected_value.is_empty() or str(token[1]) == expected_value:
				return true
	return false


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
