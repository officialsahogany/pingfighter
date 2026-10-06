extends SceneTree

## 지굴왕 비전 · 땅굴파기 씰 (정본: docs/molewang_vision_tunnel_raid_plan.md §7).
## 상태를 직접 찌르는 다리와, 생산 경로(공용 갱신 드라이버, 공 갱신 훅, 스텝 문맥 빌더,
## 충돌 검출기, 라운드 정리, 수호령 판정)를 관통하는 다리를 함께 둔다.

const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const MolewangVisionChosikState := preload("res://scripts/characters/molewang_vision_chosik_state.gd")
const MolewangVisionChosikRenderer := preload("res://scripts/characters/molewang_vision_chosik_renderer.gd")
const GameplayActorModuleCatalog := preload("res://scripts/resources/gameplay_actor_module_catalog.gd")
const VisionInputExclusivePolicy := preload("res://scripts/characters/vision_input_exclusive_policy.gd")
const BattleSceneActorUpdateDriver := preload("res://scripts/core/battle_scene_actor_update_driver.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BallRoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
const MatchScoreEventController := preload("res://scripts/core/match_score_event_controller.gd")
const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const LingpetCompanionPlayerRuntimeResolver := preload(
	"res://scripts/lingpet/lingpet_companion_player_runtime_resolver.gd"
)
const TowerAscentBossRewardCatalog := preload("res://scripts/tower_ascent/tower_ascent_boss_reward_catalog.gd")
const TowerCombatOwnerCheckpoint := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const BattleScenePrewarmKeySets := preload("res://scripts/core/battle_scene_update_prewarm_key_sets.gd")
const RuntimePerkInstantRewards := preload("res://scripts/characters/runtime_perk_instant_rewards.gd")
const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const SkillOrbTooltipEffectPreviewRenderer := preload(
	"res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd"
)
const Stage1PillarHudSceneDrawer := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")

const SKILL_ID := "molewang_vision_tunnel_raid"
const UNLOCK_ID := "unlock_molewang_vision_tunnel_raid"
const STATE_KEY := "molewang_vision_chosik_state"
const STEP := 1.0 / 72.0
const LANGUAGES := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

var _failures: Array[String] = []
var _legs := 0


class FakeInputReader:
	extends RefCounted

	var calls := 0
	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		calls += 1
		return snapshot.duplicate(true)


class FakeSkillConfig:
	extends RefCounted

	var equipped := true

	func is_skill_equipped(skill_id: String) -> bool:
		return equipped and skill_id == SKILL_ID

	func get_cooldown_seconds(skill_id: String) -> float:
		return float(CommonSkillCatalog.get_skill_data(skill_id).get("cooldown", 0.0))


class FakeOwner:
	extends RefCounted

	var special_gauge := 500.0
	var selected_character_type := "smasher"
	var player_pos := Vector2(300.0, 700.0)
	var player_paddle_width := 155.0
	var player_speed := 0.0
	var gameplay_frame_counter := 0
	var current_stage := 1
	var activated := false


class FakeRegistry:
	extends RefCounted

	var instances := {}

	func _init(next_instances: Dictionary = {}) -> void:
		instances = next_instances

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


class FakeContextBuilder:
	extends RefCounted

	var deps: Dictionary = {}

	func build_player_control_deps(_registry: Object, _character_type: String, _current_stage: int = 0) -> Dictionary:
		return deps.duplicate()


class FakeConfigBuilder:
	extends RefCounted

	var config: Dictionary = {}

	func build_config(_owner: Object, _registry: Object, _character_type: String, _context_builder: Object) -> Dictionary:
		return config.duplicate(true)


class FakeController:
	extends RefCounted

	var calls := 0
	var snapshot: Dictionary = {}
	var dash_snapshot: Dictionary = {}
	var config_snapshot: Dictionary = {}
	var move_x := 0.0

	func update(
		_delta: float,
		frame_counter: int,
		player_pos: Vector2,
		player_speed: float,
		config: Dictionary,
		deps: Dictionary
	) -> Dictionary:
		calls += 1
		config_snapshot = config.duplicate(true)
		var input_reader: Object = deps.get("input_reader", null)
		snapshot = input_reader.get_snapshot() if input_reader != null else {}
		var dash_input_reader: Object = deps.get("dash_input_reader", null)
		dash_snapshot = dash_input_reader.get_snapshot() if dash_input_reader != null else {}
		return {
			"frame_counter": frame_counter + 1,
			"player_pos": player_pos + Vector2(move_x, 0.0),
			"player_speed": player_speed,
			"special_gauge": float(config.get("special_gauge", 0.0)),
		}


class FakeResultApplier:
	extends RefCounted

	func apply_player_result(owner: Object, _registry: Object, result: Dictionary) -> void:
		for key: String in result:
			owner.set(key, result[key])

	func apply_boss_result(_owner: Object, _result: Dictionary) -> void:
		pass


class FakeDashState:
	extends RefCounted

	var cancel_calls := 0
	var clear_recovery_calls := 0

	func cancel_active_without_recovery() -> bool:
		cancel_calls += 1
		return true

	func clear_recovery() -> void:
		clear_recovery_calls += 1


class FakeMovementState:
	extends RefCounted

	var reset_calls := 0

	func reset() -> void:
		reset_calls += 1


class FakeThorShield:
	extends RefCounted

	var guard := true

	func is_guard_active() -> bool:
		return guard


class FakeViperRuntime:
	extends RefCounted

	func is_player_guard_available() -> bool:
		return true

	func get_ball_collision_context() -> Dictionary:
		return {"player_guard_available": true}


class FakeBallIntensity:
	extends RefCounted

	var contacts: Array = []

	func register_contact(source: String, side: String, _data: Dictionary = {}) -> void:
		contacts.append([source, side])


class FakeAudio:
	extends RefCounted

	var spike_calls := 0
	var impact_calls := 0

	func play_stage2_molewang_tunnel_spike() -> void:
		spike_calls += 1

	func play_stage2_molewang_tunnel_impact() -> void:
		impact_calls += 1


class FakeFeedback:
	extends RefCounted

	var shake_calls := 0

	func max_screen_shake(_duration: float, _strength: float) -> void:
		shake_calls += 1


class DrawProbe:
	extends Node2D

	var sprite_renderer: Object = null
	var texture: Texture2D = null
	var context: Dictionary = {}
	var tunnel_state: Object = null
	var drawn := false

	func _draw() -> void:
		if sprite_renderer != null and texture != null:
			sprite_renderer.call(
				"_draw_texture_region",
				self,
				texture,
				Rect2(Vector2(100.0, 590.0), Vector2(160.0, 160.0)),
				Rect2(Vector2.ZERO, Vector2(16.0, 16.0)),
				context
			)
		if tunnel_state != null:
			tunnel_state.draw(self, Vector2.ZERO)
		drawn = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_catalog_and_rewards()
	_verify_driver_activation_and_negative_legs()
	_verify_phase_clock_and_guard()
	_verify_strike_hit_miss_and_immunity()
	_verify_rock_wall_and_ball_hook()
	_verify_guard_in_ball_path()
	_verify_guard_consumers()
	_verify_lifecycle()
	_verify_registration_lists()
	await _verify_draw_path()
	_finish()


func _base_config(gauge: float = 500.0) -> Dictionary:
	return {
		"ball_active": true,
		"player_skill_input_locked": false,
		"special_gauge": gauge,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"width": 760.0,
		"height": 750.0,
		"current_stage": 1,
		"player_floor_y": 700.0,
	}


func _base_deps(state: Object, extra: Dictionary = {}) -> Dictionary:
	var deps := {
		"skill_config": FakeSkillConfig.new(),
		"owner": FakeOwner.new(),
		"status_effect_state": StatusEffectState.new(),
		"dash_state": FakeDashState.new(),
		"movement_state": FakeMovementState.new(),
		"audio": FakeAudio.new(),
		"feedback": FakeFeedback.new(),
		STATE_KEY: state,
	}
	deps.merge(extra, true)
	return deps


func _activate_direct(state: Object, config: Dictionary, deps: Dictionary, player_pos: Vector2 = Vector2(300.0, 700.0)) -> Dictionary:
	return state.update(0.0, {"action_pressed": true, "action_just_pressed": true}, true, player_pos, config, deps)


func _tick(state: Object, config: Dictionary, deps: Dictionary, seconds: float) -> void:
	var frames := int(ceil(seconds / STEP))
	for _frame in range(frames):
		state.update(STEP, {}, false, Vector2(300.0, 700.0), config, deps)


# 1. 카탈로그·열거·7개 언어·탑 보상 슬롯.
func _verify_catalog_and_rewards() -> void:
	_legs += 1
	_expect(CommonSkillCatalog.is_common_skill(SKILL_ID), "catalog must list the skill as common")
	_expect(CommonSkillCatalog.is_common_unlock(UNLOCK_ID), "catalog must list the manual as common unlock")
	_expect(CommonSkillCatalog.is_vision_unlock_id(UNLOCK_ID), "catalog must list the manual as a Vision unlock")
	_expect(CommonSkillCatalog.get_unlock_id_for_skill(SKILL_ID) == UNLOCK_ID, "skill -> unlock mapping")
	_expect(CommonSkillCatalog.get_skill_id_for_unlock(UNLOCK_ID) == SKILL_ID, "unlock -> skill mapping")
	_expect(CommonSkillCatalog.get_all_skill_ids().has(SKILL_ID), "get_all_skill_ids must include the skill")
	_expect(CommonSkillCatalog.get_all_skill_data().has(SKILL_ID), "get_all_skill_data must include the skill")
	_expect(is_equal_approx(float(CommonSkillCatalog.get_skill_costs().get(SKILL_ID, 0.0)), 180.0), "cost map must carry 180")
	_expect(CommonSkillCatalog.get_skill_colors().has(SKILL_ID), "color map must include the skill")
	_expect(is_equal_approx(float(CommonSkillCatalog.get_cooldown_seconds_map().get(SKILL_ID, 0.0)), 30.0), "cooldown map must carry 30 s")
	var skill_data := CommonSkillCatalog.get_skill_data(SKILL_ID)
	_expect(str(skill_data.get("name", "")) == SKILL_ID, "get_skill_data must not fall back to Soul Summon")
	_expect(bool(skill_data.get("vision_chosik", false)), "skill data must be flagged vision_chosik")
	_expect(str(skill_data.get("boss_id", "")) == "molewang", "boss_id must be molewang")
	_expect(str(skill_data.get("key", "")) == "vision_modifier", "key must be vision_modifier")
	var module_data: Dictionary = GameplayActorModuleCatalog.MODULES.get(STATE_KEY, {})
	_expect(str(module_data.get("path", "")) == "res://scripts/characters/molewang_vision_chosik_state.gd", "module catalog must resolve the state key from boss_id")
	var unlock_data := CommonSkillCatalog.get_unlock_perk_data(UNLOCK_ID)
	_expect(str(unlock_data.get("unlocks_skill", "")) == SKILL_ID, "manual must unlock the skill")
	_expect(str(unlock_data.get("tree", "")) == "boss_vision_unlock", "manual must live in the boss Vision tree")
	var copy_table: Dictionary = CommonSkillCatalog._MOLEWANG_VISION_COPY_BY_LANGUAGE
	for language: String in LANGUAGES:
		var copy: Dictionary = copy_table.get(language, {})
		for key: String in ["name", "manual_name", "timer_label", "description", "how_to_use", "motion_hint", "perk_description"]:
			_expect(str(copy.get(key, "")).strip_edges() != "", "%s copy must define %s" % [language, key])
		var description := str(copy.get("description", ""))
		_expect(description.split("\n").size() <= 3, "%s description must fit the 3-line orb tooltip" % language)
		_expect(not str(copy.get("how_to_use", "")).contains("\n"), "%s how_to_use must be one line" % language)
	for key: String in ["name", "description", "perk_description", "motion_hint", "how_to_use"]:
		_expect(not str((copy_table["ko"] as Dictionary).get(key, "")).contains("—"), "Korean copy must not use an em dash (%s)" % key)
	_expect(TowerAscentBossRewardCatalog.get_vision_unlock_id("floor_02_molewang") == UNLOCK_ID, "tower Burrow King slot must offer this Vision")
	_expect(TowerAscentBossRewardCatalog.get_vision_skill_id("floor_02_molewang") == SKILL_ID, "tower slot must resolve the skill")
	_expect(not TowerAscentBossRewardCatalog.build_vision_choice("floor_02_molewang").is_empty(), "tower slot must build a Vision choice")
	_expect(TowerAscentBossRewardCatalog.get_legacy_vision_unlock_id_for_stage_variant(2, "molewang") == UNLOCK_ID, "legacy Stage 2 molewang route must offer this Vision")
	_expect(
		TowerAscentBossRewardCatalog.get_legacy_vision_unlock_id_for_stage_variant(2, "cheongringwi")
		== CommonSkillCatalog.CHEONGRINGWI_VISION_DRAGON_TORRENT_UNLOCK_ID,
		"legacy Stage 2 Cheongringwi route must keep Earth-Vein Quake"
	)
	_expect(TowerAscentBossRewardCatalog.get_vision_unlock_id("floor_02_arachne") == "", "Arachne must not borrow this Vision")


# 2. 공용 갱신 드라이버로 발동, 빈 입력 리더, 이동 잠금, 반대 다리.
func _verify_driver_activation_and_negative_legs() -> void:
	_legs += 1
	var setup := _driver_setup()
	var actor_driver: Object = setup["driver"]
	var owner: FakeOwner = setup["owner"]
	var registry: FakeRegistry = setup["registry"]
	var controller: FakeController = setup["controller"]
	var reader: FakeInputReader = setup["reader"]
	var state: Object = setup["state"]
	var dash: FakeDashState = setup["dash"]
	Input.action_press("vision_modifier")
	reader.snapshot = {"action_pressed": true, "action_just_pressed": true}
	actor_driver.reset_vision_input_frame_cache_for_test()
	actor_driver.update_player_control(owner, registry, STEP)
	_expect(str(state.get("phase")) == "dig", "Shift + Space through the actor driver must start the dig")
	_expect(is_equal_approx(owner.special_gauge, 320.0), "activation must spend 180 vigor through the result applier")
	_expect(is_equal_approx(float(state.get("cooldown_remaining")), 30.0), "activation must arm the 30 s cooldown")
	_expect(dash.cancel_calls == 1 and dash.clear_recovery_calls == 1, "activation must cancel an active dash and its recovery")
	_expect(bool(controller.dash_snapshot.get("dash_blocked", false)), "the controller dash lane must be blocked during the trip")
	_expect(not bool(controller.snapshot.get("action_pressed", false)), "the controller must not see the activating Space press")
	_expect(bool(controller.config_snapshot.get("horizontal_input_locked", false)), "horizontal input must be locked during the trip")
	_expect(owner.player_pos == Vector2(300.0, 700.0), "player_pos must stay at the activation spot")
	# 컨트롤러가 이동을 돌려도 이동 잠금이 발동 자리로 묶는다.
	Input.action_release("vision_modifier")
	reader.snapshot = {"left_pressed": true, "direction": -1.0, "down_pressed": true}
	controller.move_x = -40.0
	for _frame in range(20):
		actor_driver.reset_vision_input_frame_cache_for_test()
		actor_driver.update_player_control(owner, registry, STEP)
	_expect(owner.player_pos == Vector2(300.0, 700.0), "movement lock must pin player_pos during the trip")
	_expect(not bool(controller.snapshot.get("left_pressed", false)), "held movement keys must not reach the controller during the trip")
	for _frame in range(200):
		actor_driver.reset_vision_input_frame_cache_for_test()
		actor_driver.update_player_control(owner, registry, STEP)
		if str(state.get("phase")) == "idle":
			break
	_expect(str(state.get("phase")) == "idle", "the trip must end through the driver")
	actor_driver.reset_vision_input_frame_cache_for_test()
	actor_driver.update_player_control(owner, registry, STEP)
	_expect(bool(controller.snapshot.get("left_pressed", false)), "input must return to the controller after the trip")
	_expect(owner.player_pos.x < 300.0, "movement must resume after the trip")
	controller.move_x = 0.0
	# 반대 다리: Shift 없음 / 기력 부족 / 쿨 / 공 없음 / 토르 방패 / 기절 / 미장착.
	var negative_cases := {
		"no modifier": {"modifier": false},
		"low vigor": {"gauge": 100.0},
		"cooldown": {"cooldown": 5.0},
		"ball inactive": {"ball_active": false},
		"thor shield": {"thor": true},
		"player stun": {"stun": true},
		"not equipped": {"unequipped": true},
		"skill input lock": {"locked": true},
	}
	for case_name: String in negative_cases:
		var case: Dictionary = negative_cases[case_name]
		var probe: Object = MolewangVisionChosikState.new()
		var config := _base_config(float(case.get("gauge", 500.0)))
		config["ball_active"] = bool(case.get("ball_active", true))
		config["player_skill_input_locked"] = bool(case.get("locked", false))
		var extra := {}
		if bool(case.get("thor", false)):
			extra["blacksmith_thor_shield_state"] = FakeThorShield.new()
		var deps := _base_deps(probe, extra)
		if bool(case.get("unequipped", false)):
			(deps["skill_config"] as FakeSkillConfig).equipped = false
		if bool(case.get("stun", false)):
			(deps["status_effect_state"] as Object).apply_status("player", "stun", 60.0, {"source": "test"}, "test")
		probe.set("cooldown_remaining", float(case.get("cooldown", 0.0)))
		var owner_probe: FakeOwner = deps["owner"]
		var result: Dictionary = probe.update(
			0.0,
			{"action_pressed": true, "action_just_pressed": true},
			bool(case.get("modifier", true)),
			Vector2(300.0, 700.0),
			config,
			deps
		)
		_expect(not bool(result.get("activated", false)), "%s must not activate" % case_name)
		_expect(str(probe.get("phase")) == "idle", "%s must stay idle" % case_name)
		_expect(is_equal_approx(owner_probe.special_gauge, 500.0), "%s must not spend vigor" % case_name)
		_expect(probe.get("rocks").is_empty(), "%s must not throw the rock wall" % case_name)
	# 엣지 없이 누르고 있는 Space 는 발동하지 않는다(한 번 누를 때 한 번).
	var held: Object = MolewangVisionChosikState.new()
	var held_deps := _base_deps(held)
	held.update(0.0, {"action_pressed": true}, false, Vector2(300.0, 700.0), _base_config(), held_deps)
	var held_result: Dictionary = held.update(0.0, {"action_pressed": true}, true, Vector2(300.0, 700.0), _base_config(), held_deps)
	_expect(not bool(held_result.get("activated", false)), "holding Space before Shift must not activate")


func _driver_setup() -> Dictionary:
	var reader := FakeInputReader.new()
	var skill_config := FakeSkillConfig.new()
	var actor_driver: Object = BattleSceneActorUpdateDriver.new()
	var controller := FakeController.new()
	var state: Object = MolewangVisionChosikState.new()
	var dash := FakeDashState.new()
	var context_builder := FakeContextBuilder.new()
	context_builder.deps = {
		"input_reader": reader,
		"dash_input_reader": reader,
		"skill_config": skill_config,
		"status_effect_state": StatusEffectState.new(),
		"dash_state": dash,
		"movement_state": FakeMovementState.new(),
		STATE_KEY: state,
	}
	var owner := FakeOwner.new()
	var config_builder := FakeConfigBuilder.new()
	config_builder.config = _base_config(500.0)
	var registry := FakeRegistry.new({
		"battle_scene_actor_update_driver": actor_driver,
		"battle_scene_player_control_config_builder": config_builder,
		"battle_scene_actor_update_result_applier": FakeResultApplier.new(),
		"battle_update_context": context_builder,
		"smasher_input_reader": reader,
		"smasher_skill_config": skill_config,
		"smasher_player_controller": controller,
	})
	return {
		"driver": actor_driver,
		"owner": owner,
		"registry": registry,
		"controller": controller,
		"reader": reader,
		"state": state,
		"dash": dash,
	}


# 3. 단계 시계(합 1.67초, 땅속 전진·후진 0.50초 길의 1.3배 속도)와 막기 가능·이동 잠금 구간.
func _verify_phase_clock_and_guard() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	var config := _base_config()
	var deps := _base_deps(state)
	var result := _activate_direct(state, config, deps)
	_expect(bool(result.get("activated", false)), "direct activation must succeed")
	_expect(not bool(state.is_player_guard_available()), "dig must not guard")
	var seen := {}
	var elapsed := 0.0
	var guard_by_phase := {}
	while elapsed < 3.0:
		state.update(STEP, {}, false, Vector2(300.0, 700.0), config, deps)
		elapsed += STEP
		var phase := str(state.get("phase"))
		if not seen.has(phase):
			seen[phase] = elapsed
		guard_by_phase[phase] = bool(state.is_player_guard_available())
		if phase != "idle":
			_expect(bool(state.is_movement_locked()), "movement must stay locked in %s" % phase)
		if phase == "idle":
			break
	# 사용자 2026-10-06 "전진속도, 후진속도 30%증가": 기본 0.50초 길을 1.3배 빠르게(0.385초) 간다.
	var tunnel_sec := 0.50 / 1.3
	_expect(is_equal_approx(float(MolewangVisionChosikState.TRAVEL_SEC), tunnel_sec), "travel must run 30 percent faster than the 0.50 s base")
	_expect(is_equal_approx(float(MolewangVisionChosikState.RETURN_SEC), tunnel_sec), "return must run 30 percent faster than the 0.50 s base")
	var emerge_at := 0.30 + tunnel_sec
	var return_at := emerge_at + 0.40
	var surface_at := return_at + tunnel_sec
	var idle_at := surface_at + 0.20
	_expect(absf(float(seen.get("travel", -1.0)) - 0.30) <= STEP * 1.5, "travel must start at 0.30 s")
	_expect(absf(float(seen.get("emerge", -1.0)) - emerge_at) <= STEP * 1.5, "emerge must start at %.3f s" % emerge_at)
	_expect(absf(float(seen.get("return", -1.0)) - return_at) <= STEP * 1.5, "return must start at %.3f s" % return_at)
	_expect(absf(float(seen.get("surface", -1.0)) - surface_at) <= STEP * 1.5, "surface must start at %.3f s" % surface_at)
	_expect(absf(float(seen.get("idle", -1.0)) - idle_at) <= STEP * 1.5, "the trip must end at %.3f s" % idle_at)
	for phase: String in ["travel", "emerge", "return"]:
		_expect(guard_by_phase.get(phase, true) == false, "%s must not guard" % phase)
	_expect(guard_by_phase.get("surface", false) == true, "surface must guard again")
	_expect(not bool(state.is_movement_locked()), "movement must unlock at idle")
	# 몸 그림 계약: travel/return 은 숨김, emerge 는 보스 발밑.
	var probe: Object = MolewangVisionChosikState.new()
	_activate_direct(probe, config, _base_deps(probe))
	var probe_deps := _base_deps(probe)
	_tick(probe, config, probe_deps, 0.15)
	var dig_ctx: Dictionary = probe.get_actor_draw_context()
	_expect(not bool(dig_ctx.get("molewang_tunnel_vision_hidden", true)), "dig must draw the sinking body")
	_expect(float(dig_ctx.get("molewang_tunnel_vision_bury_ratio", 0.0)) > 0.1, "dig must bury the body")
	_tick(probe, config, probe_deps, 0.3)
	var travel_ctx: Dictionary = probe.get_actor_draw_context()
	_expect(bool(travel_ctx.get("molewang_tunnel_vision_hidden", false)), "travel must hide the body")
	# emerge 의 40% 지점(다 솟은 순간, 치솟기 창 0.13~0.65 의 가운데쯤). 지금까지 0.45 초 흘렀다.
	var emerge_mid: float = MolewangVisionChosikState.DIG_SEC + MolewangVisionChosikState.TRAVEL_SEC + MolewangVisionChosikState.EMERGE_SEC * 0.4
	_tick(probe, config, probe_deps, emerge_mid - 0.45)
	var emerge_ctx: Dictionary = probe.get_actor_draw_context()
	_expect(str(emerge_ctx.get("molewang_tunnel_vision_phase", "")) == "emerge", "probe must be in emerge")
	var emerge_pos := emerge_ctx.get("molewang_tunnel_vision_player_pos", Vector2.ZERO) as Vector2
	_expect(emerge_pos.y > 65.0 and emerge_pos.y < 260.0, "emerge must draw the body just under the boss")
	_expect(absf(emerge_pos.x + 155.0 * 0.5 - 380.0) < 1.0, "emerge must center on the boss")
	_expect(float(emerge_ctx.get("molewang_tunnel_vision_lunge_px", 0.0)) > 1.0, "emerge must lunge the body upward around the strike beat")
	_expect(is_zero_approx(float(dig_ctx.get("molewang_tunnel_vision_lunge_px", 0.0))), "only emerge may lunge")


# 4. 솟구침: 보스 기절·넉백 1회, 비켜 있으면 없음, 면역이면 없음.
func _verify_strike_hit_miss_and_immunity() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	var config := _base_config()
	var deps := _base_deps(state)
	_activate_direct(state, config, deps)
	_tick(state, config, deps, 1.25)
	var status: Object = deps["status_effect_state"]
	_expect(bool(state.get("strike_hit")), "the emerge must strike a boss standing above")
	_expect(bool(status.has_status_source("boss", "stun", "molewang_vision_tunnel_raid")), "the strike must stun the boss through status_effect_state")
	var stun: Dictionary = status.get_status_source("boss", "stun", "molewang_vision_tunnel_raid")
	_expect(float(stun.get("knockback_vel", 0.0)) > 0.0, "a boss right of the emerge center must be knocked right")
	var audio: FakeAudio = deps["audio"]
	_expect(audio.impact_calls == 1, "the strike beat must play the tunnel impact once")
	_expect((deps["feedback"] as FakeFeedback).shake_calls >= 1, "the strike beat must shake the screen")
	# 비켜 섬: emerge 에 들어선 뒤 보스가 멀리 가면 기절이 없다.
	var miss: Object = MolewangVisionChosikState.new()
	var miss_config := _base_config()
	var miss_deps := _base_deps(miss)
	_activate_direct(miss, miss_config, miss_deps)
	# emerge 에 막 들어선 순간(들이받는 박자 전)에 보스를 옮긴다.
	_tick(miss, miss_config, miss_deps, MolewangVisionChosikState.DIG_SEC + MolewangVisionChosikState.TRAVEL_SEC + 0.01)
	_expect(str(miss.get("phase")) == "emerge", "miss probe must be in emerge")
	_expect(not bool(miss.get("strike_beat_done")), "miss probe must move the boss before the strike beat")
	miss_config["boss_pos"] = Vector2(640.0, 25.0)
	_tick(miss, miss_config, miss_deps, 0.5)
	_expect(not bool(miss.get("strike_hit")), "a boss that left the column must not be struck")
	_expect(not bool((miss_deps["status_effect_state"] as Object).has_status_source("boss", "stun", "molewang_vision_tunnel_raid")), "a missed strike must not stun")
	# 면역: 2층 용린호체.
	var immune: Object = MolewangVisionChosikState.new()
	var immune_config := _base_config()
	immune_config["current_stage"] = 2
	immune_config["stage2_speed_defense_active"] = true
	var immune_deps := _base_deps(immune)
	_activate_direct(immune, immune_config, immune_deps)
	_tick(immune, immune_config, immune_deps, 1.25)
	_expect(bool(immune.get("strike_hit")), "an immune boss is still hit visually")
	_expect(not bool((immune_deps["status_effect_state"] as Object).has_status_source("boss", "stun", "molewang_vision_tunnel_raid")), "an immune boss must not be stunned")


# 5. 바위벽: 보스가 친 공만, 내려올 때만, 스윕, 한 번에 부서짐, 실제 공 갱신 훅.
func _verify_rock_wall_and_ball_hook() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	state.set_rng_seed_for_tests(77)
	var config := _base_config()
	var deps := _base_deps(state)
	_activate_direct(state, config, deps)
	var rocks: Array = state.get("rocks")
	# 사용자 2026-10-06 "바위 생성량 30%증가": 원본 8개 × 1.3 = 10.4 → 10개.
	_expect(MolewangVisionChosikState.ROCK_COUNT == 10, "the wall must be the original 8 rocks raised 30 percent (10)")
	_expect(rocks.size() == MolewangVisionChosikState.ROCK_COUNT, "the dig must throw every rock of the wall")
	_tick(state, config, deps, 0.6)
	rocks = state.get("rocks")
	var landed: Dictionary = {}
	for rock_value: Variant in rocks:
		var rock: Dictionary = rock_value
		_expect(not bool(rock.get("falling", true)), "every rock must land within 0.6 s")
		var rock_pos := rock.get("pos", Vector2.ZERO) as Vector2
		_expect(rock_pos.y >= 700.0 - 160.0 - 0.5 and rock_pos.y <= 700.0 - 130.0 + 0.5, "rocks must land on the band in front of the goal")
		if landed.is_empty():
			landed = rock
	var target := landed.get("pos", Vector2.ZERO) as Vector2
	var radius := float(landed.get("radius", 12.5))
	# 내가 친 공·올라가는 공은 지나간다.
	var player_hit: Dictionary = state.apply_ball_motion(target + Vector2(0.0, -radius - 20.0), Vector2(0.0, 9.0), 28.6, "player", 1.0)
	_expect(player_hit.is_empty(), "a player-hit ball must pass the rock wall")
	var rising: Dictionary = state.apply_ball_motion(target + Vector2(0.0, radius + 20.0), Vector2(0.0, -9.0), 28.6, "boss", 1.0)
	_expect(rising.is_empty(), "a rising ball must pass the rock wall")
	# 빠른 공: 이번 프레임 안에 바위를 통째로 지나치는 경로도 스윕으로 잡는다.
	var fast_start := target + Vector2(0.0, -radius - 14.3 - 30.0)
	var fast: Dictionary = state.apply_ball_motion(fast_start, Vector2(0.0, 120.0), 28.6, "boss", 1.0)
	_expect(bool(fast.get("molewang_vision_reflected", false)), "a fast boss-hit ball must be caught by the sweep")
	_expect((fast.get("ball_vel", Vector2.ZERO) as Vector2).y < 0.0, "the rock must send the ball back up")
	_expect(is_equal_approx((fast.get("ball_vel", Vector2.ZERO) as Vector2).length(), 120.0), "the rock must keep ball speed")
	_expect((state.get("rocks") as Array).size() == MolewangVisionChosikState.ROCK_COUNT - 1, "a struck rock must break")
	# 실제 공 갱신 훅(ball_update_controller._apply_molewang_vision_chosik).
	var second: Dictionary = (state.get("rocks") as Array)[0]
	var second_pos := second.get("pos", Vector2.ZERO) as Vector2
	var scene := {
		"ball_pos": second_pos + Vector2(0.0, -float(second.get("radius", 12.5)) - 16.0),
		"ball_vel": Vector2(1.5, 8.0),
		"ball_size": 28.6,
	}
	var intensity := FakeBallIntensity.new()
	var ball_deps := {STATE_KEY: state, "ball_intensity": intensity}
	var controller: Object = BallUpdateController.new()
	var reflected: bool = controller.call("_apply_molewang_vision_chosik", scene, {"last_hit_by": "boss"}, ball_deps, 1.0)
	_expect(reflected, "the production ball hook must reflect a boss-hit ball off the wall")
	_expect((scene.get("ball_vel", Vector2.ZERO) as Vector2).y < 0.0, "the production hook must write the reflected velocity")
	_expect(intensity.contacts.size() == 1 and str(intensity.contacts[0][1]) == "player", "a rock return must count as a player contact")
	var skip_scene := {"ball_pos": second_pos, "ball_vel": Vector2(0.0, 8.0), "skip_ball_motion_step": true}
	_expect(not bool(controller.call("_apply_molewang_vision_chosik", skip_scene, {"last_hit_by": "boss"}, ball_deps, 1.0)), "an owned (skipped) ball must not touch the wall")
	var source := FileAccess.get_file_as_string("res://scripts/ball/ball_update_controller.gd")
	var cheongringwi_call := source.find("_apply_cheongringwi_vision_chosik(scene, frame_context, frame_deps, fps_scale)")
	var molewang_call := source.find("_apply_molewang_vision_chosik(scene, frame_context, frame_deps, fps_scale)")
	var skip_gate := source.find("if bool(scene.get(\"skip_ball_motion_step\", false)):\n\t\tvar skip_observation_context")
	_expect(molewang_call > cheongringwi_call and cheongringwi_call > 0, "the wall hook must run after Earth-Vein Quake in update()")
	_expect(skip_gate > molewang_call, "the wall hook must run before the skip gate and step_motion")
	# 무너짐: 유지 시간 뒤 모두 사라진다.
	_tick(state, config, deps, 7.0)
	_expect((state.get("rocks") as Array).is_empty(), "the wall must crumble after its hold")


# 6. 막기 불가: 스텝 문맥 빌더와 실제 충돌 검출기, 세린 덮어쓰기 반대 다리.
func _verify_guard_in_ball_path() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	var config := _base_config()
	_activate_direct(state, config, _base_deps(state))
	var processor: Object = BallMotionEventProcessor.new()
	var detector: Object = BallMotionCollisionDetector.new()
	var context := {
		"selected_character_type": "viper",
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"player_guard_available": true,
	}
	var deps := {STATE_KEY: state, "viper_skill_runtime": FakeViperRuntime.new()}
	var step_context: Dictionary = processor.call("_build_step_context", context, {}, deps)
	_expect(step_context.get("player_guard_available", true) == false, "the step context must AND the trip over Serin's idle true")
	var ball_pos := Vector2(377.0, 696.0)
	var hit: Dictionary = detector.check_paddles(ball_pos, Vector2(0.0, 8.0), 28.6, step_context)
	_expect(hit.is_empty(), "the base paddle must not catch the ball while underground")
	var frame_context: Dictionary = BallUpdateController.new().call("_build_frame_context", context, deps)
	_expect(frame_context.get("player_guard_available", true) == false, "the frame context must carry the trip guard flag")
	# 대조군: 잠행이 끝나면 같은 공을 막는다.
	var idle: Object = MolewangVisionChosikState.new()
	var idle_deps := {STATE_KEY: idle, "viper_skill_runtime": FakeViperRuntime.new()}
	var idle_step: Dictionary = processor.call("_build_step_context", context, {}, idle_deps)
	var idle_hit: Dictionary = detector.check_paddles(ball_pos, Vector2(0.0, 8.0), 28.6, idle_step)
	_expect(not idle_hit.is_empty(), "control: an idle state must leave the paddle catching the ball")


# 9. 수호령 막기 판정·귀환광보 소비자.
func _verify_guard_consumers() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	var registry := FakeRegistry.new({STATE_KEY: state, "viper_skill_runtime": FakeViperRuntime.new()})
	var resolver: Object = LingpetCompanionPlayerRuntimeResolver.new()
	_expect(bool(resolver.is_player_guard_available(registry)), "control: idle must leave lingpet guard available")
	_activate_direct(state, _base_config(), _base_deps(state))
	_expect(not bool(resolver.is_player_guard_available(registry)), "lingpet guard consumers must see the trip")
	var fusion_source := FileAccess.get_file_as_string("res://scripts/characters/runtime_perk_fusion_runtime_state.gd")
	_expect(fusion_source.contains("_get_cached_instance(registry, \"molewang_vision_chosik_state\")"), "returning-light fusion must read the trip guard")


# 7. 끝내기: 라운드 리셋·득점 경계·공 사라짐·매치 리셋, 쿨 유지.
func _verify_lifecycle() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	var config := _base_config()
	var deps := _base_deps(state)
	_activate_direct(state, config, deps)
	_tick(state, config, deps, 0.4)
	BallRoundCleanup.new().reset_power_and_drive({STATE_KEY: state}, false)
	_expect(str(state.get("phase")) == "idle", "production round cleanup must end the trip")
	_expect((state.get("rocks") as Array).is_empty() and (state.get("mounds") as Array).is_empty(), "round cleanup must clear the wall and mounds")
	_expect(float(state.get("cooldown_remaining")) > 25.0, "round cleanup must keep the cooldown")
	var scored: Object = MolewangVisionChosikState.new()
	_activate_direct(scored, config, _base_deps(scored))
	MatchScoreEventController.new().call("_clear_common_vision_round_boundary_fx", {STATE_KEY: scored})
	_expect(str(scored.get("phase")) == "idle", "the score boundary must end the trip")
	var vanished: Object = MolewangVisionChosikState.new()
	var vanished_deps := _base_deps(vanished)
	_activate_direct(vanished, config, vanished_deps)
	var lost_ball := _base_config()
	lost_ball["ball_active"] = false
	vanished.update(STEP, {}, false, Vector2(300.0, 700.0), lost_ball, vanished_deps)
	_expect(str(vanished.get("phase")) == "idle", "losing the ball mid-trip must end the trip")
	_expect(bool(vanished.is_player_guard_available()), "the paddle must guard again once the trip ends")
	vanished.reset()
	_expect(is_zero_approx(float(vanished.get("cooldown_remaining"))), "match reset must clear the cooldown")
	var cooled: Object = MolewangVisionChosikState.new()
	_activate_direct(cooled, config, _base_deps(cooled))
	_expect(int(cooled.advance_cooldowns_by_msec(1000)) == 1 and is_equal_approx(float(cooled.get("cooldown_remaining")), 29.0), "cooldown advance")
	_expect(int(cooled.reduce_all_cooldowns_by_fraction(0.5)) == 1 and is_equal_approx(float(cooled.get("cooldown_remaining")), 14.0), "cooldown fraction")
	cooled.reset_cooldowns()
	_expect(is_zero_approx(float(cooled.get("cooldown_remaining"))), "cooldown reset")


# 등재: 입력 정책·프리웜·정리 목록·체크포인트·HUD·툴팁.
func _verify_registration_lists() -> void:
	_legs += 1
	_expect(VisionInputExclusivePolicy.VISION_SKILL_IDS.has(SKILL_ID), "exclusive input policy must list the skill")
	_expect(VisionInputExclusivePolicy.VISION_SKILL_EXTRA_BLOCKED_HOLD_CHANNELS.has(SKILL_ID), "exclusive input policy must declare extra channels")
	_expect(BattleScenePrewarmKeySets.EFFECTS_COMMON_CHARACTER_PREWARM_KEYS.has(STATE_KEY), "effects prewarm keys")
	_expect(BattleScenePrewarmKeySets.MATCH_PLAYER_SKILL_COMMON_PREWARM_KEYS.has(STATE_KEY), "match player skill prewarm keys")
	_expect(RuntimePerkInstantRewards.VISION_COOLDOWN_STATE_KEYS.has(STATE_KEY), "gauge-full reward cooldown keys")
	_expect(str(TowerCombatOwnerCheckpoint.COMMON.get(STATE_KEY, "")).contains("cooldown_remaining"), "tower checkpoint must persist the cooldown")
	_expect(Stage1PillarHudSceneDrawer.VISION_STATE_KEYS.get(SKILL_ID, "") == STATE_KEY, "pillar HUD must read the state cooldown")
	_expect(SmasherSkillOrbTooltipRenderer.COMMON_CONTROL_ROWS.has(SKILL_ID), "orb tooltip must show the control row")
	_expect(SkillOrbTooltipEffectPreviewRenderer.VISION_EFFECT_PREVIEW_TYPES.has(SKILL_ID), "orb tooltip preview must cover the skill")
	for path: String in [
		"res://scripts/core/battle_scene_update_prewarm_driver.gd",
		"res://scripts/core/battle_boot_warmup_controller.gd",
		"res://scripts/core/match_reset_controller.gd",
		"res://scripts/items/active_item_campfire_runtime.gd",
		"res://scripts/items/active_item_regeneration_potion_runtime.gd",
		"res://scripts/items/mythic_item_rainbow_fur_glove_runtime.gd",
		"res://scripts/core/battle_update_player_control_deps_builder.gd",
		"res://scripts/core/battle_update_match_player_skill_deps_builder.gd",
		"res://scripts/core/battle_draw_scene_context.gd",
		"res://scripts/core/battle_scene_update_prewarm_plan.gd",
	]:
		# 그 파일이 다른 비전초식 상태를 열거하는 목록을 가질 때만 우리 것도 있어야 한다
		# (재생 물약·무지개털 장갑의 비전 쿨 목록처럼 아직 착지하지 않은 목록은 건너뛴다).
		var source := FileAccess.get_file_as_string(path)
		var lists_visions := false
		for other_key: String in ["dalji_vision_chosik_state", "gaksital_vision_chosik_state", "cheongringwi_vision_chosik_state", "yeonmyo_vision_chosik_state"]:
			if source.contains("\"%s\"" % other_key):
				lists_visions = true
		if lists_visions:
			_expect(source.contains("\"%s\"" % STATE_KEY), "%s must register %s" % [path, STATE_KEY])
	var ball_deps_source := FileAccess.get_file_as_string("res://scripts/ball/ball_dependency_context.gd")
	_expect(ball_deps_source.count("\"%s\"" % STATE_KEY) >= 6, "ball dependency context must list the state in update and both round deps")


# 8. 그리기: 지면선 자르기, 이펙트 렌더러, 프리웜 뒤 그리기 경로 무할당.
func _verify_draw_path() -> void:
	_legs += 1
	var state: Object = MolewangVisionChosikState.new()
	state.prewarm_assets()
	var renderer: Object = state.get("renderer")
	_expect(bool(renderer.is_prewarmed()), "prewarm must bake the mound and dust fragments")
	var config := _base_config()
	var deps := _base_deps(state)
	_activate_direct(state, config, deps)
	_tick(state, config, deps, 0.2)
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var probe := DrawProbe.new()
	probe.sprite_renderer = Stage1PlayerSpriteRenderer.new()
	probe.texture = ImageTexture.create_from_image(image)
	probe.context = {"player_sprite_ground_clip_y": 700.0}
	probe.tunnel_state = state
	root.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.drawn, "the draw probe must run inside _draw")
	var last: Dictionary = probe.sprite_renderer.get_last_drawn_sprite()
	var dest := last.get("dest_rect", Rect2()) as Rect2
	var region := last.get("region", Rect2()) as Rect2
	_expect(is_equal_approx(dest.end.y, 700.0), "the sprite funnel must cut the body at the ground line")
	_expect(is_equal_approx(region.size.y, 16.0 * (110.0 / 160.0)), "the source region must shrink with the visible body")
	probe.context = {"player_sprite_ground_clip_y": 580.0}
	probe.sprite_renderer.set("_last_drawn_sprite", {})
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect((probe.sprite_renderer.get_last_drawn_sprite() as Dictionary).is_empty(), "a fully buried body must not draw")
	probe.queue_free()
	var actor_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
	_expect(actor_source.contains("if bool(context.get(\"molewang_tunnel_vision_hidden\", false)):"), "the actor renderer must hide the underground body")
	var draw_context_source := FileAccess.get_file_as_string("res://scripts/core/battle_draw_actor_context.gd")
	_expect(draw_context_source.contains("molewang_vision_state.get_actor_draw_context()"), "every character must receive the tunnel draw context")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("molewang_vision_tunnel_raid_smoke: ok legs=%d" % _legs)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	print("molewang_vision_tunnel_raid_smoke: FAILED %d" % _failures.size())
	quit(1)
