extends SceneTree

const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const GameplayActorModuleCatalog := preload(
	"res://scripts/resources/gameplay_actor_module_catalog.gd"
)
const Stage1DaljiCooldownState := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const Stage2BossState := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2MolewangState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const Stage2ArachneState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const Stage3BossVariantState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage3TeddyBearState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")
const Stage3AliceState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const Stage4MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Stage4BossVariantState := preload("res://scripts/stages/stage4/stage4_boss_variant_skill_state.gd")
const Stage4PillarBackground := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
const Stage5BossState := preload("res://scripts/stages/stage5/stage5_boss_state.gd")

const PRODUCER_ROOT := "res://scripts/stages"
const EVENT_PRODUCER_ROOT := "res://scripts/tower_ascent"
# Expectations/adapters only: discovery still reads the directory and runtime HUD.
const MONKEY_PRODUCER_PATH := "res://scripts/tower_ascent/tower_monkey_combat_state.gd"
const SANJEOK_PRODUCER_PATH := "res://scripts/tower_ascent/tower_sanjeok_combat_state.gd"
const MONKEY_SKILL_IDS := ["monkey_banana_slice", "monkey_wild_roar"]
const OMIT_EVENT_DISCOVERY_FIXTURE_ENV := "BOSS_SKILL_CARD_OMIT_EVENT_DISCOVERY_FIXTURE"
const ZERO_INITIAL_FIXTURE_ENV := "BOSS_SKILL_CARD_ZERO_INITIAL_FIXTURE"
const AUTO_TRIGGER_BLOCK_FIXTURE_ENV := "BOSS_SKILL_BLOCK_AUTO_TRIGGER_FIXTURE"
const ZERO_ROUND_RESET_FIXTURE_ENV := "BOSS_SKILL_CARD_ZERO_ROUND_RESET_FIXTURE"
const VISION_ZERO_ACTIVATION_FIXTURE_ENV := "VISION_ZERO_ACTIVATION_COOLDOWN_FIXTURE"
const NO_CONTACT_TICK_REMOVAL_FIXTURE_ENV := "BOSS_SKILL_NO_CONTACT_TICK_REMOVAL_FIXTURE"
const NO_CONTACT_FRAMES := 6
const EPSILON := 0.0001
const VALID_CONTRACTS := [
	"time",
	"deferred_time",
	"event_cycle",
	"dependent_cycle",
	"score_latched",
	"resource_gauge",
	"placeholder",
]
const ON_BOSS_HIT_SKILL_IDS := [
	"sanjeok_club_strike",
	"whip",
	"fan_wind",
	"arrest_rope",
	"spinning_claw",
	"web_trap",
	"psycho_ball",
	"cotton_throw",
	"cotton_bomb",
	"deadly_hug",
	"heart_beam",
	"size_shift",
	"rabbit_projectile",
	"meditation",
	"hongryun_inferno",
	"stage7_clone",
	"stage7_cloud",
	"mukhyeon_tempered_hit",
]

var _failures: Array[String] = []
var _producers: Array[Dictionary] = []
var _boss_count := 0
var _skill_count := 0
var _trigger_instant_count := 0
var _trigger_on_boss_hit_count := 0
var _trigger_match_count := 0
var _round_preserve_skill_count := 0
var _round_reset_exception_count := 0
var _round_transition_check_count := 0
var _round_cast_cancel_count := 0
var _vision_count := 0
var _vision_round_preserve_count := 0
var _vision_cooldown_trio_count := 0
var _hit_trigger_ready_gate_case_count := 0
var _no_contact_boss_count := 0
var _no_contact_timed_skill_count := 0
var _no_contact_excluded_skill_count := 0
var _contract_counts := {
	"time": 0,
	"deferred_time": 0,
	"event_cycle": 0,
	"dependent_cycle": 0,
	"score_latched": 0,
	"resource_gauge": 0,
	"placeholder": 0,
}


class FakeStage1AutoSkill:
	extends RefCounted

	var active := false
	var block_activation := false

	func is_active() -> bool:
		return active

	func was_used_this_round() -> bool:
		return false

	func activate(_context: Dictionary, _deps: Dictionary = {}) -> bool:
		if block_activation:
			return false
		active = true
		return true


class FakeStage2Background:
	extends RefCounted

	var quake_active := false
	var water_phase := "idle"
	var rock_count := 1

	func is_quake_active() -> bool:
		return quake_active

	func is_boss_rage_active() -> bool:
		return false

	func get_water_cannon_phase() -> String:
		return water_phase

	func get_rock_count() -> int:
		return rock_count

	func activate_quake(
		_duration: float,
		_rock_count: int,
		_enraged: bool,
		_launch_guard: bool,
		_deps: Dictionary
	) -> bool:
		quake_active = true
		return true

	func activate_water_cannon(_context: Dictionary, _deps: Dictionary) -> bool:
		water_phase = "charging"
		return true


class FakeVisionOwner:
	extends RefCounted

	var special_gauge := 1000.0


class FakeVisionSkillConfig:
	extends RefCounted

	var equipped_skill_id := ""
	var cooldown_seconds := 0.0

	func _init(skill_id: String, duration: float) -> void:
		equipped_skill_id = skill_id
		cooldown_seconds = duration

	func is_skill_equipped(skill_id: String) -> bool:
		return skill_id == equipped_skill_id

	func get_cooldown_seconds(skill_id: String) -> float:
		return cooldown_seconds if skill_id == equipped_skill_id else 0.0


func _init() -> void:
	if OS.get_environment(VISION_ZERO_ACTIVATION_FIXTURE_ENV) == "1":
		print("[VisionCooldownCounterproof] ZERO_ACTIVATION_COOLDOWN=EXPECTED_RED")
		_verify_common_vision_cooldowns()
		if _failures.is_empty():
			_failures.append("zero-activation Vision fixture must be rejected")
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	if OS.get_environment(AUTO_TRIGGER_BLOCK_FIXTURE_ENV) == "1":
		_verify_auto_trigger_negative_fixture()
		for failure in _failures:
			push_error(failure)
		quit(1 if not _failures.is_empty() else 0)
		return
	_discover_all_producers()
	_verify_no_contact_per_frame_cooldowns()
	_verify_hit_trigger_ready_gates()
	_verify_common_vision_cooldowns()
	_verify_every_reset_and_update()
	_verify_target_cast_round_cleanup_preserves()
	_verify_every_cast_reloads_and_ticks()
	_verify_production_update_owner()
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print(
		"[BossSkillCardCooldownContract] BOSSES=%d SKILLS=%d TIME=%d DEFERRED_TIME=%d EVENT_CYCLE=%d SCORE_LATCHED=%d RESOURCE_GAUGE=%d PLACEHOLDER=%d ROUND_TRANSITION_CHECKS=%d ROUND_PRESERVE=%d ROUND_RESET_EXCEPTIONS=%d ROUND_CAST_CANCEL=%d"
		% [
			_boss_count,
			_skill_count,
			int(_contract_counts.get("time", 0)),
			int(_contract_counts.get("deferred_time", 0)),
			int(_contract_counts.get("event_cycle", 0)),
			int(_contract_counts.get("score_latched", 0)),
			int(_contract_counts.get("resource_gauge", 0)),
			int(_contract_counts.get("placeholder", 0)),
			_round_transition_check_count,
			_round_preserve_skill_count,
			_round_reset_exception_count,
			_round_cast_cancel_count,
		]
	)
	print(
		"[BossSkillCardCooldownContract] DISCOVERY=runtime_hud_producers+common_vision_catalog STAGES=1-8 SINGLE_UPDATE_OWNER=true CAST_RELOAD=true ROUND_TRANSITION=contract_metadata NEGATIVE_FIXTURE_ENVS=%s,%s,%s"
		% [ZERO_INITIAL_FIXTURE_ENV, ZERO_ROUND_RESET_FIXTURE_ENV, VISION_ZERO_ACTIVATION_FIXTURE_ENV]
	)
	print(
		"[BossSkillCardCooldownContract] VISIONS=%d VISION_ROUND_PRESERVE=%d VISION_COOLDOWN_TRIO=%d"
		% [_vision_count, _vision_round_preserve_count, _vision_cooldown_trio_count]
	)
	print(
		"[BossSkillCardCooldownContract] TRIGGER_DECLARATIONS=%d TRIGGER_INSTANT=%d TRIGGER_ON_BOSS_HIT=%d TRIGGER_MATCH=%d AUTO_BLOCK_NEGATIVE_FIXTURE_ENV=%s"
		% [_skill_count, _trigger_instant_count, _trigger_on_boss_hit_count, _trigger_match_count, AUTO_TRIGGER_BLOCK_FIXTURE_ENV]
	)
	print(
		"[BossSkillCardCooldownContract] HIT_TRIGGER_READY_GATE_CASES=%d SHARED_PREDICATES=true"
		% _hit_trigger_ready_gate_case_count
	)
	print(
		"[BossSkillNoContactProgressSeal] BOSSES=%d TIMED_SKILLS=%d EXCLUDED_NON_TIME=%d FRAMES=%d CONTACTS=0 PRODUCTION_ENTRY=true NEGATIVE_FIXTURE_ENV=%s"
		% [
			_no_contact_boss_count,
			_no_contact_timed_skill_count,
			_no_contact_excluded_skill_count,
			NO_CONTACT_FRAMES,
			NO_CONTACT_TICK_REMOVAL_FIXTURE_ENV,
		]
	)
	print("[BossSkillCardCooldownContract] EVENT_PRODUCER=tower_monkey_combat_state HUD_KEY=monkey_boss_skill_hud_skills CARDS=2 IDS=%s GREEN=true RESET=true ROUND_PRESERVE=true CAST_RELOAD=true NO_CONTACT_SINGLE_UPDATE=true" % str(MONKEY_SKILL_IDS))
	print("boss_skill_card_cooldown_contract_smoke: ok")
	quit(0)


func _verify_auto_trigger_negative_fixture() -> void:
	var state := Stage1DaljiCooldownState.new()
	var runtime: Dictionary = state._get_runtime("spinning_top")
	runtime["timer"] = float(runtime.get("duration", 1.0))
	runtime["ready"] = true
	runtime["status"] = "ready"
	state.skill_runtime["spinning_top"] = runtime
	var blocked_auto_skill := FakeStage1AutoSkill.new()
	blocked_auto_skill.block_activation = true
	state.update(0.0, _base_context(1), {"stage1_dalji_spinning_top_skill_state": blocked_auto_skill})
	_expect(blocked_auto_skill.active, "instant-declared spinning_top must activate automatically when its card is full")


func _verify_hit_trigger_ready_gates() -> void:
	var background := FakeStage2Background.new()

	var arachne_path := "res://scripts/stages/stage2/stage2_arachne_boss_state.gd"
	var arachne: Object = _new_state(arachne_path)
	var arachne_context := _context_for_path(arachne_path)
	arachne.web_trap_cooldown = 0.0
	var arachne_card: Dictionary = _skill_map(arachne_path, arachne, arachne_context, background).get("web_trap", {})
	_expect(bool(arachne_card.get("ready", false)), "Arachne Web Trap must be ready when its cooldown reaches zero")
	_expect(str(arachne_card.get("status", "")) == "ready", "Arachne Web Trap must read as ready at zero cooldown")
	_expect(not arachne_card.has("activation_gauge"), "Arachne Web Trap must omit the retired activation gauge")
	_expect(bool(arachne_card.get("ready", false)) == bool(arachne.can_activate_web_trap()), "Arachne Web Trap card must consume the production activation predicate")
	_hit_trigger_ready_gate_case_count += 1
	var arachne_hit: Dictionary = arachne.register_boss_hit(Vector2(2.0, 8.0), arachne_context, {})
	_expect(bool(arachne_hit.get("arachne_web_trap_triggered", false)), "Arachne Web Trap ready state must traverse the production hit trigger")
	_hit_trigger_ready_gate_case_count += 1
	var arachne_source := FileAccess.get_file_as_string(arachne_path)
	_expect(_count_occurrences(arachne_source, "can_activate_web_trap()") == 3, "Arachne Web Trap activation and card must share one predicate owner")

	var mole_path := "res://scripts/stages/stage2/stage2_molewang_boss_state.gd"
	var mole: Object = _new_state(mole_path)
	var mole_context := _context_for_path(mole_path)
	mole.tunnel_cooldown = 0.0
	mole.spinning_claw_timer = 0.0
	var tunnel_card: Dictionary = _skill_map(mole_path, mole, mole_context, background).get("tunnel_raid", {})
	_expect(bool(tunnel_card.get("ready", false)), "Molewang Tunnel Raid must be ready when its cooldown and auto-trigger gates are clear")
	_expect(str(tunnel_card.get("status", "")) == "ready", "Molewang Tunnel Raid must read as ready at zero cooldown")
	_expect(not tunnel_card.has("activation_gauge"), "Molewang Tunnel Raid must omit the retired activation gauge")
	_expect(bool(tunnel_card.get("ready", false)) == bool(mole.can_activate_tunnel(mole_context)), "Molewang Tunnel Raid card must consume the production activation predicate")
	_hit_trigger_ready_gate_case_count += 1
	mole_context["waiting_for_serve"] = true
	tunnel_card = _skill_map(mole_path, mole, mole_context, background).get("tunnel_raid", {})
	_expect(not bool(tunnel_card.get("ready", true)), "Molewang Tunnel Raid must stay not-ready during serve wait")
	_expect(not mole.can_activate_tunnel(mole_context), "Molewang Tunnel Raid auto-trigger predicate must reject serve wait")
	_hit_trigger_ready_gate_case_count += 1
	mole_context["waiting_for_serve"] = false
	mole_context["ball_active"] = false
	tunnel_card = _skill_map(mole_path, mole, mole_context, background).get("tunnel_raid", {})
	_expect(not bool(tunnel_card.get("ready", true)), "Molewang Tunnel Raid must stay not-ready while the ball is inactive")
	_expect(not mole.can_activate_tunnel(mole_context), "Molewang Tunnel Raid auto-trigger predicate must reject an inactive ball")
	_hit_trigger_ready_gate_case_count += 1
	mole_context["ball_active"] = true
	mole.spinning_claw_timer = 0.1
	tunnel_card = _skill_map(mole_path, mole, mole_context, background).get("tunnel_raid", {})
	_expect(not bool(tunnel_card.get("ready", true)), "Molewang Tunnel Raid must stay not-ready while Spinning Claw is active")
	_expect(not mole.can_activate_tunnel(mole_context), "Molewang Tunnel Raid auto-trigger predicate must reject an active Spinning Claw")
	_hit_trigger_ready_gate_case_count += 1
	mole.spinning_claw_timer = 0.0
	tunnel_card = _skill_map(mole_path, mole, mole_context, background).get("tunnel_raid", {})
	_expect(bool(tunnel_card.get("ready", false)), "Molewang Tunnel Raid must become ready when every auto-trigger gate holds")
	_expect(bool(tunnel_card.get("ready", false)) == bool(mole.can_activate_tunnel(mole_context)), "Molewang Tunnel Raid ready publication must equal its live auto-trigger predicate")
	# The pillar HUD context intentionally omits ball/serve fields. The card must
	# therefore reuse the last production update snapshot instead of falling back
	# to a permanently-false approximation of the auto-trigger predicate.
	mole.tunnel_cooldown = 1.0
	mole.update(0.0, mole_context, {})
	mole.tunnel_cooldown = 0.0
	var sparse_hud_card: Dictionary = _skill_map(mole_path, mole, {}, background).get("tunnel_raid", {})
	_expect(bool(sparse_hud_card.get("ready", false)), "Molewang Tunnel Raid sparse pillar HUD must reuse the last live-ready ball/serve snapshot")
	mole_context["waiting_for_serve"] = true
	mole.tunnel_cooldown = 1.0
	mole.update(0.0, mole_context, {})
	mole.tunnel_cooldown = 0.0
	sparse_hud_card = _skill_map(mole_path, mole, {}, background).get("tunnel_raid", {})
	_expect(not bool(sparse_hud_card.get("ready", true)), "Molewang Tunnel Raid sparse pillar HUD must preserve the last live serve-wait block")
	mole_context["waiting_for_serve"] = false
	mole.tunnel_cooldown = 1.0
	var blocked_update: Dictionary = mole.update(0.0, mole_context, {})
	_expect(
		not mole.tunnel_active and not blocked_update.has("stage2_molewang_tunnel_scripted_active"),
		"Molewang Tunnel Raid must not auto-start while its cooldown is positive"
	)
	mole.tunnel_cooldown = 0.0
	var tunnel_update: Dictionary = mole.update(0.0, mole_context, {})
	_expect(
		mole.tunnel_active
			and bool(tunnel_update.get("molewang_tunnel_triggered", false))
			and bool(tunnel_update.get("stage2_molewang_tunnel_scripted_active", false)),
		"Molewang Tunnel Raid ready state must auto-start through the production update owner"
	)
	_hit_trigger_ready_gate_case_count += 1
	mole = _new_state(mole_path)
	mole.spinning_claw_cooldown = 0.0
	var mole_card: Dictionary = _skill_map(mole_path, mole, mole_context, background).get("spinning_claw", {})
	_expect(bool(mole_card.get("ready", false)), "Molewang Spinning Claw must be ready at zero cooldown")
	_expect(not mole_card.has("activation_gauge"), "Molewang Spinning Claw must omit the retired activation gauge")
	_expect(bool(mole_card.get("ready", false)) == bool(mole.can_activate_spinning_claw()), "Molewang Spinning Claw card must consume the production activation predicate")
	_hit_trigger_ready_gate_case_count += 1
	var mole_hit: Dictionary = mole.register_boss_hit(Vector2(2.0, 8.0), mole_context, {})
	_expect(bool(mole_hit.get("molewang_spinning_claw_triggered", false)), "Molewang Spinning Claw ready state must traverse the production hit trigger")
	_hit_trigger_ready_gate_case_count += 1
	var mole_source := FileAccess.get_file_as_string(mole_path)
	_expect(_count_occurrences(mole_source, "can_activate_spinning_claw()") == 3, "Molewang Spinning Claw activation and card must share one predicate owner")
	_expect(_count_occurrences(mole_source, "can_activate_tunnel(") == 3, "Molewang Tunnel Raid auto activation and card must share one predicate owner")

	var stage3_path := "res://scripts/stages/stage3/stage3_boss_skill_state.gd"
	var stage3: Object = _new_state(stage3_path)
	var stage3_context := _context_for_path(stage3_path)
	var psychoball_state: Object = stage3.get("_psychoball_state")
	psychoball_state.psycho_cooldown = 0.0
	stage3_context["waiting_for_serve"] = true
	var psycho_card: Dictionary = _skill_map(stage3_path, stage3, stage3_context, background).get("psycho_ball", {})
	_expect(not bool(psycho_card.get("ready", true)), "Yeonmyo Psychoball must stay not-ready during serve wait")
	_expect(bool(psycho_card.get("ready", false)) == bool(psychoball_state.can_trigger(stage3_context, stage3.kuromi_awakening)), "Yeonmyo Psychoball card must consume the production trigger predicate")
	_hit_trigger_ready_gate_case_count += 1
	stage3_context["waiting_for_serve"] = false
	psycho_card = _skill_map(stage3_path, stage3, stage3_context, background).get("psycho_ball", {})
	_expect(bool(psycho_card.get("ready", false)), "Yeonmyo Psychoball must become ready when its full context gate holds")
	var psycho_hit: Dictionary = stage3.register_boss_hit(Vector2(2.0, 8.0), stage3_context, {})
	_expect(bool(psycho_hit.get("stage3_psychoball_hit_triggered", false)), "Yeonmyo Psychoball ready state must traverse the production hit trigger")
	_hit_trigger_ready_gate_case_count += 1
	var stage3_source := FileAccess.get_file_as_string(stage3_path)
	_expect(_count_occurrences(stage3_source, "_psychoball_state.can_trigger(") == 2, "Yeonmyo Psychoball activation and card must share one predicate owner")

	var teddy_path := "res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd"
	var teddy: Object = _new_state(teddy_path)
	var teddy_context := _context_for_path(teddy_path)
	for cooldown_name in ["cotton_throw_cooldown", "cotton_bomb_cooldown", "deadly_hug_cooldown", "heart_beam_cooldown"]:
		teddy.set(cooldown_name, 0.0)
	teddy.cotton_throw_windup = 1.0
	var teddy_cards := _skill_map(teddy_path, teddy, teddy_context, background)
	_expect(not bool((teddy_cards.get("cotton_bomb", {}) as Dictionary).get("ready", true)), "Teddy Cotton Bomb must be blocked by Cotton Throw windup")
	_expect(bool((teddy_cards.get("cotton_bomb", {}) as Dictionary).get("ready", false)) == bool(teddy.can_trigger_cotton_bomb()), "Teddy Cotton Bomb card must consume its production trigger predicate")
	_hit_trigger_ready_gate_case_count += 1
	teddy.cotton_throw_windup = 0.0
	teddy.cotton_throw_projectiles = [{"remaining": 1.0}]
	teddy_cards = _skill_map(teddy_path, teddy, teddy_context, background)
	_expect(not bool((teddy_cards.get("deadly_hug", {}) as Dictionary).get("ready", true)), "Teddy Deadly Hug must be blocked by a live Cotton Throw projectile")
	_expect(bool((teddy_cards.get("deadly_hug", {}) as Dictionary).get("ready", false)) == bool(teddy.can_trigger_deadly_hug()), "Teddy Deadly Hug card must consume its production trigger predicate")
	_hit_trigger_ready_gate_case_count += 1
	teddy.cotton_throw_projectiles.clear()
	teddy.deadly_hug_timer = 1.0
	teddy_cards = _skill_map(teddy_path, teddy, teddy_context, background)
	_expect(not bool((teddy_cards.get("heart_beam", {}) as Dictionary).get("ready", true)), "Teddy Heart Beam must be blocked by a live Deadly Hug zone")
	_expect(bool((teddy_cards.get("heart_beam", {}) as Dictionary).get("ready", false)) == bool(teddy.can_trigger_heart_beam()), "Teddy Heart Beam card must consume its production trigger predicate")
	_hit_trigger_ready_gate_case_count += 1
	teddy.deadly_hug_timer = 0.0
	teddy_cards = _skill_map(teddy_path, teddy, teddy_context, background)
	_expect(bool((teddy_cards.get("cotton_throw", {}) as Dictionary).get("ready", false)), "Teddy ready publication must select the first production hit priority")
	for teddy_skill_id in ["cotton_bomb", "deadly_hug", "heart_beam"]:
		_expect(not bool((teddy_cards.get(teddy_skill_id, {}) as Dictionary).get("ready", true)), "Teddy lower-priority %s card must not claim the same hit" % teddy_skill_id)
	_hit_trigger_ready_gate_case_count += 1
	var teddy_source := FileAccess.get_file_as_string(teddy_path)
	for teddy_gate_name in ["can_trigger_cotton_throw()", "can_trigger_cotton_bomb()", "can_trigger_deadly_hug()", "can_trigger_heart_beam()"]:
		_expect(_count_occurrences(teddy_source, teddy_gate_name) == 2, "Teddy gate must have one owner plus the shared priority consumer: %s" % teddy_gate_name)

	var alice_path := "res://scripts/stages/stage3/stage3_alice_boss_state.gd"
	var alice: Object = _new_state(alice_path)
	var alice_context := _context_for_path(alice_path)
	alice.mirror_cooldown = 0.0
	alice.size_shift_cooldown = 0.0
	alice.rabbit_cooldown = 0.0
	alice.mirror_active = true
	var alice_cards := _skill_map(alice_path, alice, alice_context, background)
	_expect(not bool((alice_cards.get("size_shift", {}) as Dictionary).get("ready", true)), "Alice Size Shift must be blocked while Mirror World is active")
	_expect(bool((alice_cards.get("size_shift", {}) as Dictionary).get("ready", false)) == bool(alice.can_trigger_size_shift()), "Alice Size Shift card must consume its production trigger predicate")
	_hit_trigger_ready_gate_case_count += 1
	alice.mirror_active = false
	alice_cards = _skill_map(alice_path, alice, alice_context, background)
	_expect(bool((alice_cards.get("mirror_world", {}) as Dictionary).get("ready", false)), "Alice mirror card must publish the automatic cooldown boundary")
	_expect(bool((alice_cards.get("size_shift", {}) as Dictionary).get("ready", false)), "Alice size-shift card must independently publish the first hit priority")
	_expect(not bool((alice_cards.get("rabbit_projectile", {}) as Dictionary).get("ready", true)), "Alice rabbit card must not claim the same hit as size shift")
	var alice_update: Dictionary = alice.update(0.0, alice_context, {})
	_expect(bool(alice_update.get("stage3_alice_mirror_active", false)), "Alice ready mirror card must traverse the production automatic update")
	_hit_trigger_ready_gate_case_count += 1
	var alice_source := FileAccess.get_file_as_string(alice_path)
	_expect(_count_occurrences(alice_source, "can_trigger_mirror_world()") == 3, "Alice mirror gate must have one owner plus update and card consumers")
	for alice_gate_name in ["can_trigger_size_shift()", "can_trigger_rabbit_projectile()"]:
		_expect(_count_occurrences(alice_source, alice_gate_name) == 2, "Alice gate must have one owner plus the shared priority consumer: %s" % alice_gate_name)

	var akamu_path := "res://scripts/stages/stage7/stage7_akamu_state.gd"
	var akamu: Object = _new_state(akamu_path, false)
	var akamu_context := _context_for_path(akamu_path)
	akamu.debug_set_gauge(100.0)
	akamu.debug_set_clone_cooldown_remaining(0.0)
	akamu_context["lingpet_puppet_grab_active"] = true
	akamu.update(0.0, akamu_context, {})
	var akamu_card: Dictionary = _skill_map(akamu_path, akamu, akamu_context, background).get("stage7_clone", {})
	_expect(not bool(akamu_card.get("ready", true)), "Akamu Clone must be not-ready during external scripted motion")
	_expect(not akamu.debug_start_clone_cast(akamu_context, false, false), "Akamu Clone production owner must reject the same scripted-motion conflict")
	_hit_trigger_ready_gate_case_count += 1
	akamu_context["lingpet_puppet_grab_active"] = false
	akamu.update(0.0, akamu_context, {})
	akamu_card = _skill_map(akamu_path, akamu, akamu_context, background).get("stage7_clone", {})
	_expect(bool(akamu_card.get("ready", false)), "Akamu Clone must become ready after the shared scripted-motion conflict clears")
	_expect(akamu.debug_start_clone_cast(akamu_context, false, false), "Akamu Clone ready state must traverse its production activation owner")
	_hit_trigger_ready_gate_case_count += 1


func _discover_all_producers() -> void:
	var paths: Array[String] = []
	var directories: Array[String] = []
	for stage_dir_value in DirAccess.get_directories_at(PRODUCER_ROOT):
		var stage_dir := str(stage_dir_value)
		if not stage_dir.begins_with("stage"):
			continue
		directories.append(PRODUCER_ROOT.path_join(stage_dir))
	if OS.get_environment(OMIT_EVENT_DISCOVERY_FIXTURE_ENV) != "1":
		directories.append(EVENT_PRODUCER_ROOT)
	for directory_path in directories:
		for file_value in DirAccess.get_files_at(directory_path):
			var file_name := str(file_value)
			if not file_name.ends_with(".gd"):
				continue
			var path := directory_path.path_join(file_name)
			var source := FileAccess.get_file_as_string(path)
			if source.find("func get_hud_context") < 0:
				continue
			# Stage 2/3 variant routers delegate to the same concrete owners found
			# below. They are call paths, not additional bosses.
			if file_name.ends_with("_boss_variant_skill_state.gd"):
				continue
			paths.append(path)
	paths.sort()

	var covered_stages := {}
	var monkey_discovered := false
	for path in paths:
		var state := _new_state(path)
		if state == null:
			continue
		var context := _context_for_path(path)
		var skills := _skill_map(path, state, context, FakeStage2Background.new())
		if skills.is_empty():
			continue
		var skill_ids: Array[String] = []
		for skill_id_value in skills.keys():
			skill_ids.append(str(skill_id_value))
		skill_ids.sort()
		if path == MONKEY_PRODUCER_PATH:
			monkey_discovered = true
			_expect(skill_ids == MONKEY_SKILL_IDS, "monkey runtime HUD discovery must find exactly both skill cards: %s" % str(skill_ids))
			print("[BossSkillCardDiscovery] path=%s HUD_KEY=monkey_boss_skill_hud_skills CARDS=%d IDS=%s" % [path, skill_ids.size(), str(skill_ids)])
		var stage := int(context.get("current_stage", 0))
		covered_stages[stage] = true
		_producers.append({
			"id": path.get_file().trim_suffix(".gd"),
			"path": path,
			"stage": stage,
			"skill_ids": skill_ids,
		})
	_boss_count = _producers.size()
	_expect(monkey_discovered, "runtime HUD discovery must include monkey_boss_skill_hud_skills from the Tower event producer directory")
	_expect(_boss_count > 0, "runtime HUD producer discovery must find at least one boss")
	for stage in range(1, 9):
		_expect(bool(covered_stages.get(stage, false)), "runtime HUD producer discovery must cover Stage %d" % stage)


func _verify_common_vision_cooldowns() -> void:
	var zero_activation_fixture := OS.get_environment(VISION_ZERO_ACTIVATION_FIXTURE_ENV) == "1"
	for skill_id in CommonSkillCatalog.get_all_skill_ids():
		var skill_data := CommonSkillCatalog.get_skill_data(skill_id)
		if not bool(skill_data.get("vision_chosik", false)):
			continue
		_vision_count += 1
		var boss_id := str(skill_data.get("boss_id", "")).strip_edges()
		var state_key := "%s_vision_chosik_state" % boss_id
		var module_data: Dictionary = GameplayActorModuleCatalog.MODULES.get(state_key, {})
		_expect(not module_data.is_empty(), "%s must resolve through gameplay actor modules" % skill_id)
		var path := str(module_data.get("path", ""))
		var state := _new_state(path)
		if state == null:
			continue
		var duration := float(skill_data.get("cooldown", 0.0))
		_expect(duration > 0.0, "%s Vision cooldown must be positive" % skill_id)
		var activation_duration := 0.0 if zero_activation_fixture and skill_id == CommonSkillCatalog.GAKSITAL_VISION_FAN_THROW_ID else duration
		var activation := _activate_vision_state(state, skill_id, activation_duration)
		_expect(bool(activation.get("activated", false)), "%s must activate through its real input command" % skill_id)
		_expect(float(activation.get("special_gauge", 1000.0)) < 1000.0, "%s activation must spend its real gauge cost" % skill_id)
		var armed_duration := float(state.get("cooldown_remaining"))
		_expect(is_equal_approx(armed_duration, duration), "%s real activation must arm catalog cooldown" % skill_id)
		_call_reset_round(state, state_key)
		var after_round := float(state.get("cooldown_remaining"))
		_expect(
			is_equal_approx(after_round, armed_duration),
			"%s reset_round must preserve Vision cooldown" % skill_id
		)
		if is_equal_approx(after_round, armed_duration):
			_vision_round_preserve_count += 1
		var advance_count := int(state.call("advance_cooldowns_by_msec", 1000))
		var after_advance := float(state.get("cooldown_remaining"))
		var reduce_count := int(state.call("reduce_all_cooldowns_by_fraction", 0.2))
		var after_reduce := float(state.get("cooldown_remaining"))
		state.call("reset_cooldowns")
		var after_reset := float(state.get("cooldown_remaining"))
		var trio_green := (
			advance_count == 1
			and is_equal_approx(after_advance, maxf(0.0, armed_duration - 1.0))
			and reduce_count == 1
			and is_equal_approx(after_reduce, maxf(0.0, armed_duration - 1.0 - armed_duration * 0.2))
			and is_zero_approx(after_reset)
		)
		_expect(trio_green, "%s must satisfy the Vision cooldown trio" % skill_id)
		if trio_green:
			_vision_cooldown_trio_count += 1


func _activate_vision_state(state: Object, skill_id: String, cooldown_seconds: float) -> Dictionary:
	var owner := FakeVisionOwner.new()
	var skill_config := FakeVisionSkillConfig.new(skill_id, cooldown_seconds)
	if skill_id == CommonSkillCatalog.CHEONGRINGWI_VISION_DRAGON_TORRENT_ID:
		# This contract owns cooldown activation, not bitmap import. A tiny in-memory
		# texture keeps the focused smoke independent of LFS/import hydration while
		# still traversing the real Cheongringwi command and activation owner.
		var fixture_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		fixture_image.fill(Color.WHITE)
		var fixture_texture := ImageTexture.create_from_image(fixture_image)
		state.set("_rock_texture", fixture_texture)
		state.set("_rock_debris_texture", fixture_texture)
	var config := {
		"ball_active": true,
		"player_skill_input_locked": false,
		"special_gauge": owner.special_gauge,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"width": 760.0,
		"height": 750.0,
		"current_stage": 1,
	}
	var deps := {"owner": owner, "skill_config": skill_config}
	var player_pos := Vector2(300.0, 680.0)
	if skill_id == CommonSkillCatalog.DALJI_VISION_CHAIN_TOP_ID:
		return state.call("update", 0.0, {"up_pressed": true}, true, player_pos, config, deps)
	if skill_id == CommonSkillCatalog.GAKSITAL_VISION_FAN_THROW_ID:
		return state.call("update", 0.0, {"secondary_action_pressed": true, "secondary_action_just_pressed": true}, true, player_pos, config, deps)
	if skill_id == CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID:
		return state.call("update", 0.0, {"down_pressed": true}, true, player_pos, config, deps)
	if skill_id == CommonSkillCatalog.MOLEWANG_VISION_TUNNEL_RAID_ID:
		return state.call("update", 0.0, {"action_pressed": true, "action_just_pressed": true}, true, player_pos, config, deps)
	if skill_id == CommonSkillCatalog.CHEONGRINGWI_VISION_DRAGON_TORRENT_ID:
		state.call("update", 0.0, {"left_pressed": true}, true, player_pos, config, deps)
		state.call("update", 0.0, {}, true, player_pos, config, deps)
		state.call("update", 0.0, {"right_pressed": true}, true, player_pos, config, deps)
		state.call("update", 0.0, {}, true, player_pos, config, deps)
		return state.call("update", 0.0, {"left_pressed": true}, true, player_pos, config, deps)
	return {}

func _verify_every_reset_and_update() -> void:
	var use_zero_fixture := OS.get_environment(ZERO_INITIAL_FIXTURE_ENV) == "1"
	for producer in _producers:
		var path := str(producer.get("path", ""))
		var producer_id := str(producer.get("id", ""))
		var state := _new_state(path)
		var context := _context_for_path(path)
		var background := FakeStage2Background.new()
		if use_zero_fixture and path.ends_with("stage7_akamu_state.gd"):
			state.debug_set_clone_cooldown_remaining(0.0)
		var initial_skills := _skill_map(path, state, context, background)
		_expect(not initial_skills.is_empty(), "%s reset must publish boss skill cards" % producer_id)
		var discovered_ids: Array[String] = []
		for skill_id_value in initial_skills.keys():
			var skill_id := str(skill_id_value)
			discovered_ids.append(skill_id)
			_validate_initial_skill(producer_id, skill_id, initial_skills[skill_id])
			_skill_count += 1
		discovered_ids.sort()
		_expect(
			discovered_ids == (producer.get("skill_ids", []) as Array),
			"%s skill roster changed between discovery and reset: discovered=%s reset=%s"
			% [producer_id, producer.get("skill_ids", []), discovered_ids]
		)

		# Additive activation-gauge fields make card fill the conjunction of the
		# cooldown and resource gates. Prime only that optional gate so this GRT-060
		# leg continues to isolate the live cooldown owner's forward progress;
		# producers without the new fields retain the exact historical path.
		_prime_optional_activation_gates(state, initial_skills)
		initial_skills = _skill_map(path, state, context, background)
		var initial_progress := _progress_map(initial_skills)
		_advance_initial_contracts(path, state, context, background, initial_skills)
		var advanced_skills := _skill_map(path, state, context, background)
		for skill_id in initial_skills:
			var initial_skill: Dictionary = initial_skills[skill_id]
			var contract := str(initial_skill.get("cooldown_contract", ""))
			if contract not in ["time", "deferred_time", "resource_gauge"]:
				continue
			var before := float(initial_progress.get(skill_id, -1.0))
			var after := float((advanced_skills.get(skill_id, {}) as Dictionary).get("progress", -1.0))
			_expect(
				after > before + EPSILON,
				"%s/%s progress must advance through its live owner (%.6f -> %.6f)"
				% [producer_id, skill_id, before, after]
			)
		_verify_round_transition_preserves(path, producer_id, state, context, background, advanced_skills)


func _verify_round_transition_preserves(
	path: String,
	producer_id: String,
	state: Object,
	context: Dictionary,
	background: FakeStage2Background,
	advanced_skills: Dictionary
) -> void:
	var preserve_ids: Array[String] = []
	var reset_exception_ids: Array[String] = []
	for skill_id_value in advanced_skills.keys():
		var skill_id := str(skill_id_value)
		var skill: Dictionary = advanced_skills[skill_id]
		var contract := str(skill.get("cooldown_contract", ""))
		if contract not in ["time", "deferred_time", "event_cycle"]:
			continue
		if str(skill.get("round_transition_policy", "preserve")) == "reset":
			reset_exception_ids.append(skill_id)
		else:
			preserve_ids.append(skill_id)
	if preserve_ids.is_empty() and reset_exception_ids.is_empty():
		return
	# event_cycle uses a score latch to expose its tick rail. Consume a few live
	# ticks while still pending so this same reset_round call covers the historical
	# friend_moles branch that zeroed the remaining ticks.
	if "friend_moles" in preserve_ids:
		state.handle_score_event("player", {"player_score": 4}, {})
		_tick_state(path, state, context, background, 3)
	var before_skills := _skill_map(path, state, context, background)
	var before_remaining := {}
	var before_totals := {}
	var checked_ids := preserve_ids + reset_exception_ids
	preserve_ids.sort()
	reset_exception_ids.sort()
	for skill_id in checked_ids:
		var skill: Dictionary = before_skills.get(skill_id, {})
		var remaining := _round_remaining(state, skill_id, skill)
		var total := _round_total(skill_id, skill)
		_expect(
			remaining > EPSILON and remaining < total - EPSILON,
			"%s/%s round probe must partially consume cooldown before reset_round (remaining %.6f / total %.6f)"
			% [producer_id, skill_id, remaining, total]
		)
		before_remaining[skill_id] = remaining
		before_totals[skill_id] = total

	_call_reset_round(state, producer_id)
	if OS.get_environment(ZERO_ROUND_RESET_FIXTURE_ENV) == "1" and path.ends_with("stage2_molewang_boss_state.gd"):
		# Test-only counterfactual: reproduce the removed round-boundary write
		# without teaching production code about a test environment variable.
		state.spinning_claw_cooldown = 0.0
	var after_skills := _skill_map(path, state, context, background)
	for skill_id in preserve_ids:
		var after_skill: Dictionary = after_skills.get(skill_id, {})
		var before := float(before_remaining.get(skill_id, -1.0))
		var after := _round_remaining(state, skill_id, after_skill)
		_expect(
			absf(after - before) <= EPSILON,
			"%s/%s reset_round must preserve cooldown remaining (%.6f -> %.6f)"
			% [producer_id, skill_id, before, after]
		)
		_round_preserve_skill_count += 1
		_round_transition_check_count += 1
	for skill_id in reset_exception_ids:
		var after_skill: Dictionary = after_skills.get(skill_id, {})
		var before := float(before_remaining.get(skill_id, -1.0))
		var total := float(before_totals.get(skill_id, -1.0))
		var after := _round_remaining(state, skill_id, after_skill)
		_expect(
			after > before + EPSILON and absf(after - total) <= EPSILON,
			"%s/%s declared round reset must re-arm its documented total (%.6f -> %.6f / total %.6f)"
			% [producer_id, skill_id, before, after, total]
		)
		_round_transition_check_count += 1


func _verify_target_cast_round_cleanup_preserves() -> void:
	var specs := [
		{
			"path": "res://scripts/stages/stage2/stage2_molewang_boss_state.gd",
			"skills": ["tunnel_raid", "spinning_claw", "friend_moles"],
		},
		{
			"path": "res://scripts/stages/stage3/stage3_alice_boss_state.gd",
			"skills": ["mirror_world", "size_shift", "rabbit_projectile"],
		},
		{"path": MONKEY_PRODUCER_PATH, "skills": MONKEY_SKILL_IDS},
		{"path": SANJEOK_PRODUCER_PATH, "skills": ["sanjeok_club_strike"]},
	]
	for spec_value in specs:
		var spec: Dictionary = spec_value
		var path := str(spec.get("path", ""))
		for skill_id_value in spec.get("skills", []):
			var skill_id := str(skill_id_value)
			var producer_id := path.get_file().trim_suffix(".gd")
			var state := _new_state(path)
			var context := _context_for_path(path)
			var background := FakeStage2Background.new()
			var cast := _cast_skill(skill_id, state, context, background)
			_expect(cast, "%s/%s cast-round fixture must activate" % [producer_id, skill_id])
			if not cast:
				continue
			var before_skill: Dictionary = _skill_map(path, state, context, background).get(skill_id, {})
			var before := _round_remaining(state, skill_id, before_skill)
			_expect(before > EPSILON, "%s/%s active cast must have a positive reloaded cooldown" % [producer_id, skill_id])
			_call_reset_round(state, producer_id)
			var after_skill: Dictionary = _skill_map(path, state, context, background).get(skill_id, {})
			var after := _round_remaining(state, skill_id, after_skill)
			_expect(absf(after - before) <= EPSILON, "%s/%s cast cancellation must preserve cooldown (%.6f -> %.6f)" % [producer_id, skill_id, before, after])
			_expect(_cast_transients_cleared(state, skill_id), "%s/%s reset_round must cancel active cast transients" % [producer_id, skill_id])
			_round_cast_cancel_count += 1


func _cast_transients_cleared(state: Object, skill_id: String) -> bool:
	match skill_id:
		"sanjeok_club_strike":
			return not bool(state.preparing) and state.recovery_remaining_frames <= EPSILON and state.get_ball_speed_cap() == 0.0
		"monkey_banana_slice", "monkey_wild_roar":
			return not bool(state.banana_preparing) and float(state.banana_recovery_remaining_frames) <= EPSILON and not state.has_visible_effects() and state.get_ball_speed_cap() == 0.0
		"tunnel_raid":
			return not bool(state.tunnel_active) and str(state.tunnel_phase) == "idle"
		"spinning_claw":
			return float(state.spinning_claw_timer) <= EPSILON
		"friend_moles":
			return not bool(state.friend_moles_active) and (state.friend_moles as Array).is_empty()
		"mirror_world":
			return not bool(state.mirror_active) and float(state.mirror_timer) <= EPSILON
		"size_shift":
			return not bool(state.size_shift_active) and float(state.size_shift_timer) <= EPSILON and absf(float(state.size_shift_scale) - 1.0) <= EPSILON
		"rabbit_projectile":
			return not bool(state.rabbit_active) and float(state.rabbit_windup) <= EPSILON and (state.rabbit_projectiles as Array).is_empty()
	return false


func _round_remaining(state: Object, skill_id: String, skill: Dictionary) -> float:
	if skill_id == "friend_moles":
		return float(state.friend_moles_cooldown_ticks_remaining) / float(Stage2MolewangState.PHYSICS_TICKS_PER_SECOND)
	if skill_id == "speed_defense":
		return maxf(0.0, Stage2BossState.SPEED_DEFENSE_INTERVAL_SEC - float(state.speed_defense_since_activation))
	return float(skill.get("cooldown_remaining", -1.0))


func _round_total(skill_id: String, skill: Dictionary) -> float:
	if skill_id == "speed_defense":
		return Stage2BossState.SPEED_DEFENSE_INTERVAL_SEC
	return float(skill.get("cooldown_total", 0.0))


func _call_reset_round(state: Object, producer_id: String) -> void:
	_expect(state.has_method("reset_round"), "%s must implement reset_round for the round cooldown contract" % producer_id)
	if not state.has_method("reset_round"):
		return
	var args: Array = []
	if _method_argument_count(state, "reset_round") >= 1:
		args = [{}]
	state.callv("reset_round", args)


func _prime_optional_activation_gates(state: Object, skills: Dictionary) -> void:
	var required_gauge := 0.0
	for skill_value in skills.values():
		var skill: Dictionary = skill_value if skill_value is Dictionary else {}
		if skill.has("activation_gauge_cost"):
			required_gauge = maxf(required_gauge, float(skill.get("activation_gauge_cost", 0.0)))
	if required_gauge <= 0.0:
		return
	state.set("boss_special_gauge", required_gauge)


func _validate_initial_skill(producer_id: String, skill_id: String, skill: Dictionary) -> void:
	for key in [
		"id",
		"status",
		"cooldown_remaining",
		"cooldown_total",
		"progress",
		"ready",
		"cooldown_contract",
		"initial_ready_allowed",
		"trigger_type",
	]:
		_expect(skill.has(key), "%s/%s reset card is missing required key %s" % [producer_id, skill_id, key])
	var total := float(skill.get("cooldown_total", 0.0))
	var remaining := float(skill.get("cooldown_remaining", -1.0))
	var progress := float(skill.get("progress", -1.0))
	var ready := bool(skill.get("ready", false))
	var allowed := bool(skill.get("initial_ready_allowed", false))
	var contract := str(skill.get("cooldown_contract", ""))
	var trigger_type := str(skill.get("trigger_type", ""))
	_expect(str(skill.get("id", "")) == skill_id, "%s/%s card id must be stable" % [producer_id, skill_id])
	_expect(total > EPSILON, "%s/%s cooldown_total must be positive (got %.6f)" % [producer_id, skill_id, total])
	_expect(remaining >= -EPSILON, "%s/%s cooldown_remaining must be non-negative" % [producer_id, skill_id])
	_expect(progress >= -EPSILON and progress <= 1.0 + EPSILON, "%s/%s progress must stay inside 0..1" % [producer_id, skill_id])
	_expect(contract in VALID_CONTRACTS, "%s/%s has unknown cooldown_contract=%s" % [producer_id, skill_id, contract])
	_expect(BossSkillTriggerClass.is_valid(trigger_type), "%s/%s has missing or invalid trigger_type=%s" % [producer_id, skill_id, trigger_type])
	var expected_trigger := _expected_trigger_type(skill_id)
	_expect(trigger_type == expected_trigger, "%s/%s trigger declaration must match production behavior (expected=%s got=%s)" % [producer_id, skill_id, expected_trigger, trigger_type])
	if trigger_type == expected_trigger:
		_trigger_match_count += 1
	if trigger_type == BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT:
		_trigger_on_boss_hit_count += 1
	elif trigger_type == BossSkillTriggerClass.TRIGGER_INSTANT:
		_trigger_instant_count += 1
	var round_policy := str(skill.get("round_transition_policy", "preserve"))
	if skill.has("round_transition_policy"):
		_expect(contract in ["time", "deferred_time", "event_cycle"], "%s/%s round transition policy is only valid for cooldown rails" % [producer_id, skill_id])
		_expect(round_policy == "reset", "%s/%s explicit round transition policy must declare the exceptional reset" % [producer_id, skill_id])
		_expect(not str(skill.get("round_transition_reason", "")).is_empty(), "%s/%s round reset exception must publish a reason" % [producer_id, skill_id])
		if round_policy == "reset":
			_round_reset_exception_count += 1
	if _contract_counts.has(contract):
		_contract_counts[contract] = int(_contract_counts.get(contract, 0)) + 1
	if contract == "placeholder":
		_expect(not bool(skill.get("implemented", true)), "%s/%s placeholder must declare implemented=false" % [producer_id, skill_id])
		_expect(not ready and progress < 1.0 - EPSILON, "%s/%s placeholder must stay explicitly unavailable" % [producer_id, skill_id])
		return
	if ready or progress >= 1.0 - EPSILON:
		_expect(allowed, "%s/%s reset is immediately ready without initial_ready_allowed=true" % [producer_id, skill_id])
	else:
		_expect(not allowed, "%s/%s declares an unused initial-ready exception" % [producer_id, skill_id])


func _advance_initial_contracts(
	path: String,
	state: Object,
	context: Dictionary,
	background: FakeStage2Background,
	initial_skills: Dictionary
) -> void:
	var has_live_tick_contract := false
	for skill in initial_skills.values():
		if str((skill as Dictionary).get("cooldown_contract", "")) in ["time", "deferred_time"]:
			has_live_tick_contract = true
			break
	if has_live_tick_contract:
		_tick_state(path, state, context, background, 3)
	if initial_skills.has("hongryun_inferno"):
		state.register_fireball_hit_player()
	# Tetriser's resource gauge charges in the same live update already run for
	# its three time skills, so no second tick is added here (GRT-018).


func _verify_every_cast_reloads_and_ticks() -> void:
	for producer in _producers:
		var path := str(producer.get("path", ""))
		var producer_id := str(producer.get("id", ""))
		for skill_id_value in producer.get("skill_ids", []):
			var skill_id := str(skill_id_value)
			var state := _new_state(path)
			var context := _context_for_path(path)
			var background := FakeStage2Background.new()
			var initial_skill: Dictionary = _skill_map(path, state, context, background).get(skill_id, {})
			var contract := str(initial_skill.get("cooldown_contract", ""))
			if contract == "placeholder":
				_expect(not bool(initial_skill.get("implemented", true)), "%s/%s placeholder must remain explicit" % [producer_id, skill_id])
				continue
			var cast := _cast_skill(skill_id, state, context, background)
			_expect(cast, "%s/%s contract fixture must traverse its activation owner" % [producer_id, skill_id])
			if not cast:
				continue
			if skill_id == "psycho_ball":
				while state.is_psychoball_hitstop_active():
					state.update(0.05, context, {})
			var cast_skill: Dictionary = _skill_map(path, state, context, background).get(skill_id, {})
			_expect(not cast_skill.is_empty(), "%s/%s must remain published after cast" % [producer_id, skill_id])
			if skill_id == "friend_moles":
				state._stop_friend_moles()
				cast_skill = _skill_map(path, state, context, background).get(skill_id, {})
			if skill_id == "speed_defense":
				state.update(Stage2BossState.SPEED_DEFENSE_DURATION_SEC, context, {"stage_background": background})
				cast_skill = _skill_map(path, state, context, background).get(skill_id, {})
			var reloaded_remaining := float(cast_skill.get("cooldown_remaining", 0.0))
			if contract == "dependent_cycle":
				_expect(skill_id == "danhong_samjae_burn" and bool(cast_skill.get("active", false))
					and not bool(cast_skill.get("ready", true)) and is_zero_approx(reloaded_remaining),
					"Danhong ritual must start from the expired barrier without an independent timer")
				var control := _new_state(path)
				_tick_state(path, control, context, background, 3)
				var locked: Dictionary = _skill_map(path, control, context, background).get(skill_id, {})
				_expect(not bool(locked.get("active", true)) and not bool(locked.get("ready", true)),
					"ordinary time ticks must not start a ritual before its barrier cycle")
				continue
			_expect(reloaded_remaining > EPSILON, "%s/%s cast must reload a positive cooldown/resource" % [producer_id, skill_id])
			if skill_id == "hongryun_inferno":
				# The resource cannot recharge while Inferno owns the ball. End the
				# live cast through its production cleanup, then measure the next hit.
				state.resolve_inferno_player_miss(Vector2.ZERO, {})
				state.register_fireball_hit_player()
				_assert_remaining_drop(path, state, context, background, skill_id, reloaded_remaining, 1.0, producer_id)
				continue
			if skill_id == "stage6_super":
				state.update(0.05, context, {})
				_assert_remaining_drop(path, state, context, background, skill_id, reloaded_remaining, 1.25, producer_id)
				continue
			if skill_id == "illusion_ripple":
				state.illusion_active = false
			_advance_after_cast(path, state, context, background)
			var expected_drop := 1.0 / 72.0 if contract == "event_cycle" else _expected_time_drop(path)
			_assert_remaining_drop(path, state, context, background, skill_id, reloaded_remaining, expected_drop, producer_id)


func _assert_remaining_drop(
	path: String,
	state: Object,
	context: Dictionary,
	background: FakeStage2Background,
	skill_id: String,
	before: float,
	expected_drop: float,
	producer_id: String
) -> void:
	var after_skill: Dictionary = _skill_map(path, state, context, background).get(skill_id, {})
	var after := float(after_skill.get("cooldown_remaining", before))
	_expect(
		absf((before - after) - expected_drop) <= 0.001,
		"%s/%s cooldown must advance exactly once after cast (expected drop %.6f, got %.6f)"
		% [producer_id, skill_id, expected_drop, before - after]
	)


func _cast_skill(skill_id: String, state: Object, context: Dictionary, background: FakeStage2Background) -> bool:
	var roster_cast: Variant = _cast_roster_skill(skill_id, state, context)
	if roster_cast != null:
		return bool(roster_cast)
	if skill_id == "sanjeok_club_strike":
		state.cooldown_remaining_frames = 0.0
		# 212569888b adds the contact hold before the boosted downswing.
		return state.register_boss_hit(Vector2(0.0, 10.0), context, {}) == Vector2.ZERO and state.is_holding_ball()
	if skill_id == "sanjeok_powder_bomb":
		state.bomb_state.cooldown_remaining_frames = 0.0
		state.update(1.0, context, {})
		var windup: float = state.bomb_state.windup_remaining_frames
		if windup <= 0.0:
			return false
		state.update(windup, context, {})
		return not state.bomb_state.bombs.is_empty() and state.bomb_state.cooldown_remaining_frames > 0.0
	if skill_id in MONKEY_SKILL_IDS:
		var controller := BattleEffectsUpdateController.new()
		var deps := {"tower_monkey_combat_state": state}
		if skill_id == "monkey_banana_slice":
			state.banana_cooldown_remaining_frames = 0.0
			controller.update(0.0, context, deps)
			controller.update(0.45, context, deps)
			return state.banana_field.bananas.size() == 1
		state.roar_cooldown_remaining_frames = 0.0
		context["ball_pos"] = Vector2(380.0, 200.0)
		context["ball_vel"] = Vector2(0.0, -10.0)
		controller.update(0.0, context, deps)
		return state.get_ball_speed_cap() > 0.0
	if skill_id in ["whip", "fan_wind", "arrest_rope"]:
		var runtime: Dictionary = state._get_runtime(skill_id)
		runtime["timer"] = float(runtime.get("duration", 1.0))
		runtime["ready"] = true
		runtime["status"] = "ready"
		state.skill_runtime[skill_id] = runtime
		return bool(state.consume_on_hit(skill_id, context, {}))
	if skill_id in ["spinning_top", "fan_throw", "patrol_guards"]:
		var runtime: Dictionary = state._get_runtime(skill_id)
		runtime["timer"] = float(runtime.get("duration", 1.0))
		runtime["ready"] = true
		runtime["status"] = "ready"
		state.skill_runtime[skill_id] = runtime
		var auto_skill := FakeStage1AutoSkill.new()
		auto_skill.block_activation = OS.get_environment(AUTO_TRIGGER_BLOCK_FIXTURE_ENV) == "1"
		var dep_key := str({
			"spinning_top": "stage1_dalji_spinning_top_skill_state",
			"fan_throw": "stage1_gaksital_fan_throw_skill_state",
			"patrol_guards": "stage1_pododaejang_patrol_guards_skill_state",
		}.get(skill_id, ""))
		state.update(0.0, context, {dep_key: auto_skill})
		return auto_skill.active
	match skill_id:
		"jungle_quake":
			state.quake_cooldown = 0.0
			return bool(state._activate_quake_from_cooldown(context, {}, background))
		"water_cannon":
			state.water_cannon_delay = 0.0
			return bool(state._update_water_cannon_schedule(context, {}, background))
		"speed_defense":
			state._activate_speed_defense(380.0, {}, context)
			return state.speed_defense_active
		"tunnel_raid":
			state.tunnel_cooldown = 0.0
			state.update(0.0, context, {})
			return state.tunnel_active
		"spinning_claw":
			state.spinning_claw_cooldown = 0.0
			var result: Dictionary = state.register_boss_hit(Vector2(2.0, 8.0), context, {})
			return bool(result.get("molewang_spinning_claw_triggered", false))
		"friend_moles":
			state.handle_score_event("player", {"player_score": 4}, {})
			state.reset_round()
			# Round transition starts the preserved 40-second event cycle. Move
			# that test-only clock to expiry so the activation owner can reload it.
			state.friend_moles_cooldown_ticks_remaining = 0
			state.update(0.0, context, {})
			return state.friend_moles_active
		"web_trap":
			state._activate_web_trap(context, {})
			return not state.web_trap_projectile.is_empty()
		"web_rescue":
			state.web_rescue_cooldown = 0.0
			context["ball_pos"] = Vector2(380.0, 0.0)
			context["ball_vel"] = Vector2(0.0, -8.0)
			state.update(0.0, context, {})
			return state.web_rescue_active
		"spider_rage":
			state.handle_score_event("player", {"player_score": 4}, {})
			state.reset_round()
			return state.rage_active
		"tear_shower":
			state.get("_tear_shower_state").activate(context, {})
			return true
		"curse_chest":
			state.get("_curse_chest_state").activate({})
			return true
		"psycho_ball":
			state.get("_psychoball_state").activate(context)
			return true
		"cotton_throw":
			state._activate_cotton_throw({})
			return true
		"cotton_bomb":
			state._activate_cotton_bomb({})
			return true
		"deadly_hug":
			state._activate_deadly_hug(context, {})
			return true
		"heart_beam":
			state._activate_heart_beam(context, {})
			return true
		"mirror_world":
			state._activate_mirror({})
			return true
		"size_shift":
			state._activate_size_shift(context, {}, 2.0)
			return true
		"rabbit_projectile":
			state._activate_rabbits()
			return true
		"magnetic_field":
			return bool(state.force_activate_magnetic(context, {}))
		"meditation":
			return bool(state.force_activate_meditation(context, {}))
		"illusion_ripple":
			return bool(state.force_activate_illusion())
		"hongryun_fireball":
			state.fireball_cooldown = 0.0
			state.update(0.05, context, {})
			return state.fireball_cooldown > 0.0
		"hongryun_inferno":
			state.debug_force_inferno_ready()
			var result: Dictionary = state.register_boss_paddle_contact(Vector2(0.0, -8.0), {}, context)
			return bool(result.get("stage5_hongryun_inferno_started", false))
		"stage6_tetro_drop":
			state.debug_set_gauge(30.0)
			state.debug_set_spawn_timer(0.0)
			state.update(0.05, context, {})
			return state.debug_get_tetromino_count() > 0
		"stage6_guard":
			state.debug_set_gauge(100.0)
			# WIP refactor moved the timer into the guard owner module. set() on the
			# aggregate is a silent no-op, so reach the real owner (GRT-051 sibling).
			state.get("_guard_state").set("_timer_sec", 0.0)
			state.update(0.05, context, {})
			return state.debug_get_guard_count() > 0
		"stage6_wall":
			state.debug_set_gauge(50.0)
			state.get("_wall_state").set("_timer_sec", 0.0)
			state.update(0.05, context, {})
			return state.debug_get_wall_piece_count() > 0
		"stage6_super":
			state.debug_set_gauge(500.0)
			state.update(0.05, context, {})
			if not state.debug_is_super_active():
				return false
			state.debug_set_gauge(0.0)
			state.update(0.05, context, {})
			return not state.debug_is_super_active()
		"stage7_clone":
			state.debug_set_gauge(100.0)
			state.debug_set_clone_cooldown_remaining(0.0)
			if not state.debug_start_clone_cast(context, false, true):
				return false
			for _tick in range(5):
				state.update(0.1, context, {})
			return float(state.debug_get_clone_snapshot().get("cooldown_remaining_sec", 0.0)) > 0.0
		"stage7_shuriken":
			state.debug_set_gauge(100.0)
			state.debug_set_shuriken_cooldown_remaining(0.0, 8.0)
			state.update(1.0 / 60.0, context, {})
			for _tick in range(18):
				state.update(1.0 / 60.0, context, {})
			return float(state.debug_get_shuriken_snapshot().get("cooldown_remaining_sec", 0.0)) >= 8.0
		"stage7_cloud":
			state.debug_set_gauge(120.0)
			state.debug_set_cloud_cooldown_remaining(0.0, 15.0)
			return bool(state.debug_start_cloud(context, {}, false, true))
		"stage7_superspeed":
			state.debug_set_shuriken_cooldown_remaining(999.0, 999.0)
			state.debug_set_superspeed_cooldown_remaining(0.0)
			state.debug_set_gauge(250.0)
			if not state.debug_start_superspeed(context):
				return false
			# Cross the 10-second duration by one clamped tick so a floating
			# endpoint residue cannot hide the production 50-second reload.
			for _tick in range(101):
				state.update(0.1, context, {})
			return float(state.debug_get_superspeed_snapshot().get("cooldown_remaining_sec", 0.0)) > 0.0
	return false


# f9255d5bc7 / 2a5d475cc0 add four independent boss producers. Exercise their
# real update/contact entry points; only the fixture's initial clocks are set.
func _cast_roster_skill(skill_id: String, state: Object, context: Dictionary) -> Variant:
	var auto_fields := {
		"biyeon_crosswind": ["wind_cooldown", "wind_remaining"],
		"biyeon_wind_veil": ["veil_cooldown", "veil_remaining"],
		"ure_thunder_resonance": ["resonance_cooldown", "resonance_remaining"],
		"ure_triple_thunder": ["thunder_cooldown", "strikes"],
		"danhong_ash_mark": ["mark_cooldown", "fires"],
		"danhong_talisman_barrier": ["barrier_cooldown", "barrier_remaining"],
		"mukhyeon_mirror_gate": ["portal_cooldown", "portal_warning"],
		"mukhyeon_shard_rain": ["shard_cooldown", "shard_warning"],
	}
	if auto_fields.has(skill_id):
		var fields: Array = auto_fields[skill_id]
		state.set(fields[0], 0.0)
		state.update(0.05, context, {})
		var active: Variant = state.get(fields[1])
		return (not active.is_empty() if active is Array else float(active) > 0.0)
	if skill_id == "biyeon_azure_vortex":
		state.vortex_cooldown = 0.0
		state.update(0.0, context, {})
		var fired: bool = state.vortex_slash_remaining > 0.0 or state.vortex_remaining > 0.0
		if state.has_method("cancel_full_skill_cutin"):
			state.cancel_full_skill_cutin()
		return fired
	if skill_id == "ure_storm_drum_domain":
		state.domain_cooldown = 0.0
		state.update(0.0, context, {})
		var fired: bool = state.is_full_skill_cutin_active() and state.domain_remaining > 0.0
		if state.has_method("cancel_full_skill_cutin"):
			state.cancel_full_skill_cutin()
		return fired
	if skill_id == "mukhyeon_tempered_hit":
		state.update(0.0, context, {})
		state.charge_cooldown = 0.0
		return state.register_boss_contact(context, {}) > 1.0 and state.charge_flash > 0.0
	if skill_id == "danhong_samjae_burn":
		state.barrier_cooldown = 0.0
		state.update(0.05, context, {})
		if state.barrier_remaining <= 0.0 or state.talismans.is_empty():
			return false
		state.barrier_remaining = 0.01
		state.update(0.05, context, {})
		return not state.ritual_queue.is_empty() or not state.fires.is_empty()
	return null


func _expected_trigger_type(skill_id: String) -> String:
	return (
		BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT
		if skill_id in ON_BOSS_HIT_SKILL_IDS
		else BossSkillTriggerClass.TRIGGER_INSTANT
	)


func _verify_production_update_owner() -> void:
	var controller := BattleEffectsUpdateController.new()
	for producer in _producers:
		var path := str(producer.get("path", ""))
		if int(producer.get("stage", 0)) != 1:
			continue
		if path == SANJEOK_PRODUCER_PATH:
			continue # The event owner is measured through its actual deps below.
		var state := _new_state(path, false)
		var context := _context_for_path(path)
		var dep_key := _stage1_cooldown_dep_key(path)
		controller.update(1.0 / 60.0, context, {dep_key: state})
		var first_skill: Dictionary = state.skill_runtime.values()[0]
		_expect(absf(float(first_skill.get("timer", 0.0)) - 1.0) <= EPSILON, "%s production controller must tick exactly once" % producer.get("id", ""))

	for variant_id in ["molewang", "arachne"]:
		var state := Stage2BossVariantState.new()
		state.reset()
		var context := _base_context(2)
		context["stage_boss_variant"] = variant_id
		state.update(0.0, context, {})
		controller.update(0.05, context, {"stage2_boss_skill_state": state})
		var actual: float = float(state.molewang_state.tunnel_cooldown) if variant_id == "molewang" else float(state.arachne_state.web_trap_cooldown)
		var initial: float = Stage2MolewangState.TUNNEL_INITIAL_COOLDOWN_SEC if variant_id == "molewang" else Stage2ArachneState.WEB_TRAP_INITIAL_COOLDOWN_SEC
		_expect(absf(actual - initial + 0.05) <= EPSILON, "%s production controller must tick exactly once" % variant_id)

	for variant_id in ["teddy_bear", "alice"]:
		var state := Stage3BossVariantState.new()
		state.reset()
		var context := _base_context(3)
		context["stage_boss_variant"] = variant_id
		state.update(0.0, context, {})
		controller.update(0.05, context, {"stage3_boss_skill_state": state})
		var actual: float = float(state.teddy_bear_state.cotton_throw_cooldown) if variant_id == "teddy_bear" else float(state.alice_state.mirror_cooldown)
		var initial: float = Stage3TeddyBearState.COTTON_THROW_INITIAL_COOLDOWN_SEC if variant_id == "teddy_bear" else Stage3AliceState.MIRROR_INITIAL_COOLDOWN_SEC
		_expect(absf(actual - initial + 0.05) <= EPSILON, "%s production controller must tick exactly once" % variant_id)

	# Alphabetical discovery can start with Biyeon. This probe names Ponk,
	# while the complete no-contact audit below uses the live variant router.
	var stage4_state := Stage4BossVariantState.new()
	stage4_state.reset()
	var stage4_map := Stage4MapState.new()
	var stage4_background := Stage4PillarBackground.new()
	controller.update(0.05, _base_context(4), {
		"stage_background": stage4_background,
		"stage4_map_state": stage4_map,
		"stage4_ponk_skill_state": stage4_state,
	})
	_expect(absf(float(stage4_state.magnetic_cooldown_seconds) - 24.95) <= EPSILON, "Stage 4 production background chain must tick Ponk exactly once")
	# The production background intentionally caches its dependency dictionary.
	# Break the test-only background -> deps -> background cycle before exit.
	stage4_background.reset()

	for stage in [5, 6, 7]:
		var path := _producer_path_for_stage(stage)
		var state := _new_state(path, false)
		var context := _base_context(stage)
		var before: float
		var skill_id: String
		var dep_key: String
		match stage:
			5:
				before = float(state.fireball_cooldown)
				skill_id = "hongryun_fireball"
				dep_key = "stage5_hongryun_state"
			6:
				before = float(_skill_map(path, state, context, FakeStage2Background.new())["stage6_tetro_drop"].get("cooldown_remaining", 0.0))
				skill_id = "stage6_tetro_drop"
				dep_key = "stage6_tetriser_state"
			7:
				# Score 4 starts Awakening and legitimately consumes this frame.
				# This owner-count probe needs an ordinary live combat frame.
				context["player_score"] = 0
				before = float(state.debug_get_clone_snapshot().get("cooldown_remaining_sec", 0.0))
				skill_id = "stage7_clone"
				dep_key = "stage7_akamu_state"
		controller.update(0.05, context, {dep_key: state})
		var after := float(_skill_map(path, state, context, FakeStage2Background.new())[skill_id].get("cooldown_remaining", before))
		_expect(absf((before - after) - 0.05) <= EPSILON, "Stage %d production controller must tick exactly once" % stage)

	var controller_source := FileAccess.get_file_as_string("res://scripts/effects/battle_effects_update_controller.gd")
	for marker in [
		"stage5_hongryun_state.update(delta, context, effect_deps)",
		"stage6_tetriser_state.update(delta, context, effect_deps)",
		"stage7_akamu_state.update(delta, context, effect_deps)",
		"stage8_minotaur_state.update(delta, context, effect_deps)",
	]:
		_expect(_count_occurrences(controller_source, marker) == 1, "production update owner must contain exactly one call: %s" % marker)
	var background_source := FileAccess.get_file_as_string("res://scripts/stages/stage4/stage4_pillar_background.gd")
	var map_source := FileAccess.get_file_as_string("res://scripts/stages/stage4/stage4_map_state.gd")
	_expect(_count_occurrences(background_source, "map_state.update(delta, context, deps)") == 1, "Stage 4 background must tick map state exactly once")
	_expect(_count_occurrences(map_source, "ponk_skill_state.update(delta, event_context, deps)") == 1, "Stage 4 map must tick Ponk state exactly once")


func _verify_no_contact_per_frame_cooldowns() -> void:
	var controller := BattleEffectsUpdateController.new()
	var remove_teddy_route := OS.get_environment(NO_CONTACT_TICK_REMOVAL_FIXTURE_ENV) == "1"
	if remove_teddy_route:
		print("[BossSkillNoContactCounterproof] REMOVED_ROUTE=controller->stage3_boss_skill_state(teddy_bear) EXPECTED_RED=true")
	for producer in _producers:
		var path := str(producer.get("path", ""))
		var producer_id := str(producer.get("id", ""))
		var stage := int(producer.get("stage", 0))
		var context := _context_for_path(path)
		# No score, contact, or proximity event is injected. The ball remains in
		# open play far below the boss while only the production frame controller
		# advances the active boss state.
		context["player_score"] = 0
		context["boss_hit_count"] = 0
		context["ball_pos"] = Vector2(380.0, 350.0)
		var probe := _build_no_contact_production_probe(path, stage)
		var hud_owner: Object = probe.get("hud_owner", null)
		var deps: Dictionary = probe.get("deps", {})
		var background := FakeStage2Background.new()
		_expect(hud_owner != null, "%s must resolve a production no-contact HUD owner" % producer_id)
		if hud_owner == null:
			continue

		# A zero-delta pass selects the Stage 2/3 production variant router without
		# consuming any cooldown. Every measured frame below still enters through
		# BattleEffectsUpdateController.update().
		controller.update(0.0, context, deps)
		var before_skills := _skill_map(path, hud_owner, context, background)
		var timed_ids: Array[String] = []
		var excluded_ids: Array[String] = []
		for skill_id_value in before_skills.keys():
			var skill_id := str(skill_id_value)
			var skill: Dictionary = before_skills[skill_id]
			var contract := str(skill.get("cooldown_contract", ""))
			if contract in ["time", "deferred_time"]:
				timed_ids.append(skill_id)
			else:
				excluded_ids.append("%s:%s" % [skill_id, contract])
		timed_ids.sort()
		excluded_ids.sort()

		for _frame in range(NO_CONTACT_FRAMES):
			var frame_deps := deps
			if remove_teddy_route and producer_id == "stage3_teddy_bear_boss_state":
				frame_deps = deps.duplicate()
				frame_deps.erase("stage3_boss_skill_state")
			controller.update(1.0 / 60.0, context, frame_deps)

		var after_skills := _skill_map(path, hud_owner, context, background)
		for skill_id in timed_ids:
			var before_skill: Dictionary = before_skills.get(skill_id, {})
			var after_skill: Dictionary = after_skills.get(skill_id, {})
			var before_remaining := float(before_skill.get("cooldown_remaining", -1.0))
			var after_remaining := float(after_skill.get("cooldown_remaining", -1.0))
			var before_progress := float(before_skill.get("progress", -1.0))
			var after_progress := float(after_skill.get("progress", -1.0))
			var before_total := maxf(EPSILON, float(before_skill.get("cooldown_total", 0.0)))
			var after_total := maxf(EPSILON, float(after_skill.get("cooldown_total", 0.0)))
			var expected_before := clampf(1.0 - before_remaining / before_total, 0.0, 1.0)
			var expected_after := clampf(1.0 - after_remaining / after_total, 0.0, 1.0)
			if path in [MONKEY_PRODUCER_PATH, SANJEOK_PRODUCER_PATH]:
				_expect(absf(before_remaining - after_remaining - float(NO_CONTACT_FRAMES) / 60.0) <= EPSILON,
					"%s/%s production controller must tick exactly once per frame" % [producer_id, skill_id])
			_expect(
				before_remaining > EPSILON,
				"%s/%s no-contact probe must start with positive cooldown remaining"
				% [producer_id, skill_id]
			)
			_expect(
				after_remaining < before_remaining - EPSILON,
				"%s/%s cooldown must decrease across %d no-contact production frames (%.6f -> %.6f)"
				% [producer_id, skill_id, NO_CONTACT_FRAMES, before_remaining, after_remaining]
			)
			_expect(
				absf(before_progress - expected_before) <= EPSILON
					and absf(after_progress - expected_after) <= EPSILON,
				"%s/%s card progress must publish its per-frame cooldown rail without a contact-fed gate (before %.6f/%.6f after %.6f/%.6f)"
				% [producer_id, skill_id, before_progress, expected_before, after_progress, expected_after]
			)
			_expect(
				after_progress > before_progress + EPSILON,
				"%s/%s card progress must advance across %d no-contact production frames (%.6f -> %.6f)"
				% [producer_id, skill_id, NO_CONTACT_FRAMES, before_progress, after_progress]
			)
		_no_contact_boss_count += 1
		_no_contact_timed_skill_count += timed_ids.size()
		_no_contact_excluded_skill_count += excluded_ids.size()
		print(
			"[BossSkillNoContactAudit] boss=%s stage=%d route=%s timed=%s excluded=%s frames=%d contacts=0"
			% [
				producer_id,
				stage,
				_no_contact_route_label(stage, path),
				str(timed_ids),
				str(excluded_ids),
				NO_CONTACT_FRAMES,
			]
		)
		var cleanup_owner: Object = probe.get("cleanup_owner", null)
		if cleanup_owner != null and cleanup_owner.has_method("reset"):
			cleanup_owner.reset()
	_expect(_no_contact_boss_count == _boss_count, "no-contact audit must cover every discovered boss")
	_expect(_no_contact_boss_count >= 16, "no-contact audit must retain the 14 stage bosses plus both Tower event producers")


func _build_no_contact_production_probe(path: String, stage: int) -> Dictionary:
	if path == SANJEOK_PRODUCER_PATH:
		var sanjeok := _new_state(path)
		return {"hud_owner": sanjeok, "deps": {"tower_sanjeok_combat_state": sanjeok}}
	if path == MONKEY_PRODUCER_PATH:
		var monkey := _new_state(path)
		return {"hud_owner": monkey, "deps": {"tower_monkey_combat_state": monkey}}
	var state: Object = null
	var deps := {}
	var cleanup_owner: Object = null
	match stage:
		1:
			state = _new_state(path, true)
			deps[_stage1_cooldown_dep_key(path)] = state
		2:
			state = Stage2BossVariantState.new()
			state.reset()
			deps["stage2_boss_skill_state"] = state
			deps["stage_background"] = FakeStage2Background.new()
		3:
			state = Stage3BossVariantState.new()
			state.reset()
			deps["stage3_boss_skill_state"] = state
		4:
			state = Stage4BossVariantState.new()
			state.reset()
			var map_state := Stage4MapState.new()
			var stage_background := Stage4PillarBackground.new()
			deps["stage_background"] = stage_background
			deps["stage4_map_state"] = map_state
			deps["stage4_ponk_skill_state"] = state
			cleanup_owner = stage_background
		5:
			state = Stage5BossState.new()
			state.reset()
			state.set_variant(str(_context_for_path(path).get("stage_boss_variant", "hongryun")))
			deps["stage5_hongryun_state"] = state
		6:
			state = _new_state(path, true)
			deps["stage6_tetriser_state"] = state
		7:
			state = _new_state(path, true)
			deps["stage7_akamu_state"] = state
		8:
			state = _new_state(path, true)
			deps["stage8_minotaur_state"] = state
	return {
		"hud_owner": state,
		"deps": deps,
		"cleanup_owner": cleanup_owner,
	}


func _no_contact_route_label(stage: int, path: String) -> String:
	if path == SANJEOK_PRODUCER_PATH:
		return "battle_effects_update_controller->tower_sanjeok_combat_state"
	if path == MONKEY_PRODUCER_PATH:
		return "battle_effects_update_controller->tower_monkey_combat_state"
	match stage:
		1:
			return "battle_effects_update_controller->%s" % _stage1_cooldown_dep_key(path)
		2:
			return "battle_effects_update_controller->stage2_boss_variant_skill_state"
		3:
			return "battle_effects_update_controller->stage3_boss_variant_skill_state"
		4:
			return "battle_effects_update_controller->stage4_pillar_background->stage4_map_state->stage4_boss_variant_skill_state"
		5:
			return "battle_effects_update_controller->stage5_hongryun_state"
		6:
			return "battle_effects_update_controller->stage6_tetriser_state"
		7:
			return "battle_effects_update_controller->stage7_akamu_state"
		8:
			return "battle_effects_update_controller->stage8_minotaur_state"
	return "missing"


func _tick_state(path: String, state: Object, context: Dictionary, background: FakeStage2Background, count: int) -> void:
	for _index in range(count):
		if path == MONKEY_PRODUCER_PATH:
			state.update(3.0, context, {}) # 0.05 seconds in the owner's 60 Hz units.
		elif int(context.get("current_stage", 0)) == 1:
			state.update(1.0, context, {})
		elif int(context.get("current_stage", 0)) == 2 and path.ends_with("stage2_boss_skill_state.gd"):
			state.update(0.05, context, {"stage_background": background})
		else:
			state.update(0.05, context, {})


func _advance_after_cast(path: String, state: Object, context: Dictionary, background: FakeStage2Background) -> void:
	_tick_state(path, state, context, background, 1)


func _expected_time_drop(path: String) -> float:
	return 1.0 / 60.0 if _stage_from_path(path) == 1 else 0.05


func _skill_map(path: String, state: Object, context: Dictionary, background: FakeStage2Background) -> Dictionary:
	var argument_count := _method_argument_count(state, "get_hud_context")
	var args: Array = []
	if argument_count == 1:
		args = [{}]
	elif argument_count >= 2:
		args = [background, context]
	var hud_value: Variant = state.callv("get_hud_context", args)
	var hud_context: Dictionary = hud_value if hud_value is Dictionary else {}
	var result := {}
	for key_value in hud_context.keys():
		var key := str(key_value)
		if not key.ends_with("_boss_skill_hud_skills"):
			continue
		for value in hud_context.get(key, []):
			if value is Dictionary:
				var skill: Dictionary = value
				result[str(skill.get("id", ""))] = skill
	return result


func _new_state(path: String, prepare_first_publication: bool = true) -> Object:
	var script_value: Variant = load(path)
	if not (script_value is Script) or not (script_value as Script).can_instantiate():
		_expect(false, "could not instantiate discovered HUD producer: %s" % path)
		return null
	var state: Object = (script_value as Script).new()
	if state.has_method("reset"):
		state.call("reset")
	if prepare_first_publication and path.ends_with("stage7_akamu_state.gd"):
		# Superspeed is absent while locked. Its first player-visible publication
		# is Awakening completion, which arms the production 50-second cooldown.
		state.debug_force_complete_awakening()
	return state


func _context_for_path(path: String) -> Dictionary:
	var stage := _stage_from_path(path)
	var context := _base_context(stage)
	if path == MONKEY_PRODUCER_PATH:
		context["event_combat_encounter_id"] = "monkey_forest"
	if stage == 1:
		if path.contains("gaksital"):
			context["stage1_boss_variant"] = "gaksi"
		elif path.contains("pododaejang"):
			context["stage1_boss_variant"] = "podo"
		else:
			context["stage1_boss_variant"] = "dalji"
	elif stage == 2:
		if path.contains("molewang"):
			context["stage_boss_variant"] = "molewang"
		elif path.contains("arachne"):
			context["stage_boss_variant"] = "arachne"
		else:
			context["stage_boss_variant"] = "cheongringwi"
	elif stage == 3:
		if path.contains("teddy_bear"):
			context["stage_boss_variant"] = "teddy_bear"
		elif path.contains("alice"):
			context["stage_boss_variant"] = "alice"
		else:
			context["stage_boss_variant"] = "yeonmyo"
	elif stage == 4:
		if path.ends_with("stage4_biyeon_state.gd"):
			context["stage_boss_variant"] = "biyeon"
		elif path.ends_with("stage4_ure_state.gd"):
			context["stage_boss_variant"] = "ure"
		else:
			context["stage_boss_variant"] = "ponk"
	elif stage == 5:
		if path.ends_with("stage5_danhong_state.gd"):
			context["stage_boss_variant"] = "danhong"
		elif path.ends_with("stage5_mukhyeon_state.gd"):
			context["stage_boss_variant"] = "mukhyeon"
		else:
			context["stage_boss_variant"] = "hongryun"
	if path == SANJEOK_PRODUCER_PATH:
		context["stage1_boss_variant"] = "podo"
		context["event_combat_encounter_id"] = "sanjeok"
	return context


func _base_context(stage: int) -> Dictionary:
	return {
		"current_stage": stage,
		"stage_boss_variant": "",
		"ball_active": true,
		"waiting_for_serve": false,
		"player_score": 4,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 350.0),
		"ball_vel": Vector2(2.0, 8.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": false},
	}


func _stage_from_path(path: String) -> int:
	if path == SANJEOK_PRODUCER_PATH:
		return 1
	if path == MONKEY_PRODUCER_PATH:
		return 2
	# Do not cap discovery at today's highest stage. A future stage directory
	# must enter the seal automatically and fail on missing metadata/fixtures.
	for segment_value in path.split("/"):
		var segment := str(segment_value)
		if not segment.begins_with("stage"):
			continue
		var suffix := segment.trim_prefix("stage")
		if suffix.is_valid_int():
			return int(suffix)
	return 0


func _method_argument_count(state: Object, method_name: String) -> int:
	for method_value in state.get_method_list():
		var method: Dictionary = method_value
		if str(method.get("name", "")) == method_name:
			return (method.get("args", []) as Array).size()
	return 0


func _producer_path_for_stage(stage: int) -> String:
	for producer in _producers:
		if int(producer.get("stage", 0)) == stage:
			return str(producer.get("path", ""))
	return ""


func _stage1_cooldown_dep_key(path: String) -> String:
	if path.contains("gaksital"):
		return "stage1_gaksital_boss_skill_cooldown_state"
	if path.contains("pododaejang"):
		return "stage1_pododaejang_boss_skill_cooldown_state"
	return "stage1_dalji_boss_skill_cooldown_state"


func _progress_map(skills: Dictionary) -> Dictionary:
	var result := {}
	for skill_id in skills:
		result[skill_id] = float((skills[skill_id] as Dictionary).get("progress", -1.0))
	return result


func _count_occurrences(source: String, marker: String) -> int:
	var count := 0
	var offset := 0
	while true:
		var found := source.find(marker, offset)
		if found < 0:
			return count
		count += 1
		offset = found + marker.length()
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
