extends SceneTree

const Stats := preload("res://scripts/tower_ascent/tower_ascent_run_stats.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Ball := preload("res://scripts/ball/ball_intensity.gd")
const Skill := preload("res://scripts/characters/viper_skill_state.gd")
const Facade := preload("res://scripts/items/active_item_runtime_use_facade.gd")
const Recovery := preload("res://scripts/items/active_item_pending_throw_recovery.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Policy := preload("res://scripts/tower_ascent/tower_ascent_perk_candidate_policy.gd")
const Model := preload("res://scripts/tower_ascent/tower_ascent_settlement_dashboard_model.gd")
const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
var _failures: Array[String] = []
var _checks := 0

class Owner:
	extends RefCounted
	var selected_character_type := "viper"
	var current_stage := 1
	var chance_gems_count := 0
	var chance_gems_max := 3
	var active_item_slots: Array = []
	func request_battle_redraw() -> void: pass

class Portals:
	extends RefCounted
	# 13c1924ce: 차원문 활성 전에 전장 폭을 포탈 스포너에 전달한다.
	var field_width := 760.0

class Router:
	extends RefCounted
	var success := true
	var spawn_portals := Portals.new()
	func apply_item_effect(_item: Dictionary, _owner: Object, _registry: Object, _effect: Object, _throw: Object) -> bool:
		return success
	func activate_dimension_gate() -> bool: return success

class Throw:
	extends RefCounted
	var windup := false
	func is_throw_windup_active() -> bool: return windup
	func cancel_pending_throw_windups() -> void: windup = false

class Slots:
	extends RefCounted
	var last_item_use_msec := 0

class ItemRuntime:
	extends RefCounted
	var effect_router := Router.new()
	var field_spawn_controller := Router.new()
	var effect_controller: Object
	var throw_controller := Throw.new()
	var slot_controller := Slots.new()
	var pending_throw_recovery := Recovery.new()

class Registry:
	extends RefCounted
	var modules: Dictionary = {}
	var cold_calls := 0
	func get_cached_instance(key: String) -> Object: return modules.get(key)
	func get_instance(key: String) -> Object:
		if key == "tower_ascent_flow_owner": cold_calls += 1
		return modules.get(key)

class UnboundStats:
	extends "res://scripts/tower_ascent/tower_ascent_run_stats_bindings.gd"
	func bind_battle(_flow_owner: Object, _registry_owner: Object, _battle_owner: Object) -> void:
		pass


func _init() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	_verify_state()
	_verify_producers()
	_verify_mugong()
	_verify_new_run_perks()
	Flags.debug_clear_vertical_slice_override()
	print("RUN_STATS checks=%d failures=%s" % [_checks, JSON.stringify(_failures)])
	if _failures.is_empty(): print("tower_ascent_run_stats_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _verify_state() -> void:
	var stats := Stats.new()
	stats.record_ball_hit()
	stats.record_item_use("speedboots")
	stats.record_chosik_use("shadow_step")
	var exported := stats.export_state()
	var restored := Stats.new()
	_expect(restored.restore_state(exported) and restored.export_state() == exported, "counter round trip")
	exported.active_item_uses.speedboots = 90
	_expect(stats.active_item_uses.speedboots == 1, "export is independent")
	for invalid in [null, [], {"player_ball_hits": true}, {"active_item_uses": {"a": 1.5}}, {"chosik_uses": {1: 2}}]:
		_expect(not restored.restore_state(invalid), "reject wrong counter types")
	_expect(restored.restore_state({"player_ball_hits": -5, "active_item_uses": {"a": -1}}), "clamp negative imported counters")
	_expect(restored.player_ball_hits == 0 and restored.active_item_uses.is_empty(), "negative clamp")
	stats.refund_item_use("speedboots")
	stats.refund_item_use("speedboots")
	_expect(stats.active_item_uses.is_empty(), "refund never negative")
	stats.reset()
	_expect(stats.export_state() == Stats.new().export_state(), "new run is zero")
	var run := Run.new()
	run.begin("economy")
	run.apply_reward_bundle({"gold": 100, "muhon": 7})
	run.apply_economy_transaction({"gold": 60, "muhon": 4}, {"gold": 3, "muhon": 2})
	_expect(run.get_gold_gained_total() == 103 and run.get_muhon_gained_total() == 9, "earned totals survive spending")
	_expect(run.export_economy().gold == 43 and run.export_economy().muhon == 5, "balances stay independent")
	var economic_copy := Run.new()
	economic_copy.begin("copy", run.export_economy())
	_expect(economic_copy.get_gold_gained_total() == 103, "economy totals restore")
	economic_copy.begin("old", {"gold": 8, "muhon": 2})
	_expect(economic_copy.get_gold_gained_total() == 0 and economic_copy.get_muhon_gained_total() == 0, "old economy defaults")


func _verify_producers() -> void:
	var flow := Flow.new()
	var record_path := "user://tower_run_stats_%d.cfg" % Time.get_ticks_usec()
	flow.set_record_store_path_for_tests(record_path)
	var owner := Owner.new()
	var registry := Registry.new()
	var ball := Ball.new()
	var skill := Skill.new()
	registry.modules = {"tower_ascent_flow_owner": flow, "ball_intensity": ball, "viper_skill_state": skill}
	flow.record_player_ball_hit()
	flow.record_active_item_use("speedboots")
	flow.record_chosik_use("shadow_step")
	_expect(flow.get_run_stats_snapshot() == Stats.new().export_state(), "non-Tower public hooks no-op")
	_expect(flow.prepare_vertical_slice_combat(owner, {"run_id": "stats-one", "current_stage": 1, "map_seed": 4201}), "production run prepare")
	ball.register_hit("player")
	skill.trigger_cooldown("shadow_step", 100, 2.0)
	_expect(flow.get_run_stats_snapshot().player_ball_hits == 0 and flow.get_run_stats_snapshot().chosik_uses.is_empty(), "unbound producer negative leg")
	if OS.get_environment("DASHBOARD_STATS_REVERSE") == "1":
		flow._run_stats_bindings = UnboundStats.new()
	flow.configure_ember_battle(registry, owner)
	var before_cold := registry.cold_calls
	ball.register_contact("pet", "player")
	ball.register_hit("boss")
	ball.reset()
	ball.register_hit("player")
	skill.trigger_cooldown("shadow_step", 200, 2.0)
	skill.refund_skill_cooldown("shadow_step")
	skill.refund_skill_cooldown("shadow_step")
	skill.trigger_cooldown("marshal_kick", 300, 2.0)
	skill.apply_save_snapshot(skill.get_save_snapshot())
	var items := ItemRuntime.new()
	var facade := Facade.new()
	_expect(facade.apply_item_effect(items, {"name": "speedboots"}, owner, registry), "successful production facade")
	items.effect_router.success = false
	_expect(not facade.apply_item_effect(items, {"name": "speedboots"}, owner, registry), "failed item effect not used")
	items.effect_router.success = true
	facade.apply_item_effect(items, {"name": "grenade"}, owner, registry)
	items.throw_controller.windup = true
	facade.backup_pending_throw_item(items, {"name": "grenade"}, 0, owner, registry)
	facade.restore_pending_throw_item_on_round_end(items, owner, registry)
	# A repeated round-end or bare windup cancellation must not refund another item.
	facade.restore_pending_throw_item_on_round_end(items, owner, registry)
	var counters: Dictionary = flow.get_run_stats_snapshot()
	_expect(counters.player_ball_hits == 2, "player contacts only; round reset retains listener")
	_expect(counters.active_item_uses == {"speedboots": 1}, "successful uses less real restored throw")
	_expect(counters.chosik_uses == {"marshal_kick": 1}, "cast cancellation refund; save apply does not count")
	_expect(registry.cold_calls == before_cold, "event hooks never cold-create a Tower owner")
	# Pandora audio may query an audio owner, but its statistics still use a cache peek.
	facade.apply_item_effect(items, {"name": "pandora_box"}, owner, registry)
	_expect(flow.get_run_stats_snapshot().active_item_uses.get("pandora_box", 0) == 1, "Pandora success counted")
	var base: Dictionary = flow.export_snapshot()
	var fingerprint := Checkpoint.fingerprint(base)
	ball.register_hit("player")
	var live: Dictionary = flow.export_snapshot(false)
	_expect(base.run_stats.player_ball_hits == 2 and live.run_stats.player_ball_hits == 3, "score boundary copy owns captured counters")
	_expect(Checkpoint.fingerprint(base) == fingerprint, "live counters do not mutate durable base fingerprint")
	flow._prepared = false
	_expect(flow.prepare_vertical_slice_combat(owner, {"current_stage": 1}), "existing run combat reentry")
	_expect(flow.get_run_stats_snapshot() == live.run_stats, "combat reentry preserves cumulative counters")
	_expect(flow.begin_vertical_slice(owner, Callable()), "production stable boundary")
	_expect(flow.export_persistable_snapshot().is_empty(), "in-flight route aiming is not a stable save boundary")
	flow.debug_launch_at_target(0)
	flow.update_selective(5.0, owner)
	flow.update_selective(1.0, owner)
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "target arrival provides a stable map transition")
	var stable: Dictionary = flow.export_persistable_snapshot()
	_expect(not stable.is_empty(), "persistable snapshot is admitted")
	var copy := Flow.new()
	copy.set_record_store_path_for_tests(record_path)
	_expect(copy.restore_snapshot(stable), "flow snapshot counter restore")
	_expect(copy.get_run_stats_snapshot() == live.run_stats, "restored flow counters identical")
	copy.call("_reset_runtime_state")
	# 281f71d3b: settlement ends the run and must never become a resume boundary.
	var settlement: Dictionary = await flow.begin_run_settlement("defeat", 1, "stats:settlement")
	_expect(bool(settlement.get("accepted", false)), "production settlement boundary")
	_expect(flow.export_persistable_snapshot().is_empty(), "settlement must not publish a persistable snapshot")
	_expect(not copy.restore_snapshot(flow.export_snapshot()), "settlement snapshot restore is rejected")
	flow.record_player_ball_hit()
	flow.record_active_item_use("grenade")
	_expect(flow.get_run_stats_snapshot() == live.run_stats, "settlement keeps collection closed")
	flow.call("_reset_runtime_state")
	_expect(flow.prepare_vertical_slice_combat(owner, {"run_id": "stats-two", "current_stage": 1, "map_seed": 4202}), "second production run prepare")
	_expect(flow.get_run_stats_snapshot() == Stats.new().export_state(), "second run counters reset")
	flow.call("_reset_runtime_state")
	registry.modules.clear()
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(record_path))


func _verify_mugong() -> void:
	var policy := Policy.new()
	var data := {"id": "item_polish", "max_level": 3, "rarity": "rare"}
	_expect(Policy.is_mugong_kind(data), "owned classification includes maxed mugong")
	_expect(not policy.is_mugong_candidate(data, {"item_polish": 3}, "smasher", null), "candidate still excludes saturated mugong")
	for excluded in [{"id": "x", "rarity": "mythic"}, {"id": "x", "unlocks_skill": "drive"}, {"id": "x", "is_instant": true}]:
		_expect(not Policy.is_mugong_kind(excluded), "non-mugong exclusion")
	var model := Model.new()
	var held := model.held_mugong({"runtime_perk_snapshot": {"runtime_skill_levels": {"item_polish": 3, "item_luck": 2}}},
		{"picked_perk_id": "item_luck"}, [{"choice_id": "item_polish"}])
	_expect(held == ["item_luck", "item_polish"], "first acquisition ordering retains saturated mugong")
	_expect(not Policy.is_mugong_kind({"id": "common_expansion"}), "retired owned mugong always excluded")
	_expect(not Policy.is_mugong_kind({"id": "dash_lightweight"}), "training migration excluded from held mugong")


func _verify_new_run_perks() -> void:
	var runtime := preload("res://scripts/characters/runtime_perk_state.gd").new()
	var reset := preload("res://scripts/core/match_reset_controller.gd").new()
	runtime.runtime_skill_levels = {"dash_lightweight": 5, "item_luck": 2}
	reset.reset_for_stage_transition({"runtime_perk_state": runtime}, {})
	_expect(runtime.runtime_skill_levels.size() == 2, "stage transition retains held perks")
	reset.reset_game({"runtime_perk_state": runtime}, {})
	_expect(runtime.runtime_skill_levels.is_empty(), "production new game reset clears all previous run perks")
	var data: Dictionary = preload("res://scripts/characters/runtime_perk_catalog.gd").new().get_perk_data("item_polish")
	data["id"] = "item_polish"
	_expect(runtime.apply_choice_at_target_level(data, 2, null, null), "production start-card level grant")
	_expect(runtime.runtime_skill_levels == {"item_polish": 2}, "new run contains only the starting card")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)
