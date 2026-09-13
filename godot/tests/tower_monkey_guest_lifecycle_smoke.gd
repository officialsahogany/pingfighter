extends SceneTree
# expect-zero-object-leaks

const RuntimeFixture := preload("res://tests/lingpet_guest_companion_smoke.gd")
const DefeatFixture := preload("res://tests/tower_ascent_chance_gem_defeat_smoke.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Checkpoint := preload("res://scripts/lingpet/lingpet_guest_companion_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const CombatFixture := preload("res://tests/support/tower_combat_checkpoint_fixture.gd")
const Score := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const MonkeyFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const EventIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")
var _failures: Array[String] = []
var _checks := 0

class Owner:
	extends "res://tests/lingpet_egg_runtime_smoke.gd".FakeOwner
	var chance_gems_count := 0
	var chance_gems_max := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	var previous_ember := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	for ending in ["victory", "defeat", "reset"]:
		_verify(ending)
	for carried_guest in [false, true]:
		_verify_event_receipt(carried_guest)
	_verify_checkpoint_gate()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember)
	Flags.debug_clear_vertical_slice_override()
	preload("res://scripts/resources/project_resource_loader.gd").clear_caches()
	for frame in range(3): await process_frame
	if _failures.is_empty():
		print("MF_C_LIFECYCLE checks=%d victory=1 final_defeat=1 gem_retry=1 reset=1 checkpoint_consumption=1 fields_clean=1 real_event_victory=2 shared_identity_reverse=2" % _checks)
		print("tower_monkey_guest_lifecycle_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _verify(ending: String) -> void:
	var flow := Flow.new()
	flow.set_record_store_path_for_tests(OS.get_cache_dir().path_join("mf_c_%d_%s.cfg" % [OS.get_process_id(), ending]))
	var runtime := RuntimeFixture.Runtime.new()
	var owner := Owner.new()
	owner.ai_mode = "champion"
	var registry := RuntimeFixture.Registry.new()
	registry.entries.lingpet_egg_runtime = runtime
	registry.entries.runtime_perk_state = DefeatFixture.FakeRuntimeState.new()
	registry.entries.scoreboard_state = DefeatFixture.FakeScoreboard.new()
	registry.entries.defeat_chance_gems_continue_screen = DefeatFixture.FakeContinueScreen.new()
	var state: Object = flow.get("_run_state")
	state.begin("mf-c-" + ending)
	state.queue_monkey_guest()
	_expect(flow.begin_guest_guardian_battle(owner, registry), "guest begins " + ending)
	runtime.get("_companion_skill_states")[0].cooldown = 18.0
	runtime.get("_companion_skill_states")[1].cooldown = 23.0
	var image: Dictionary = Owners._capture_guardian(registry)
	_expect(image.save_snapshot.state == "none" and not image.save_snapshot.lingpet_loadouts.has("monkeyring"), "combat personal image excludes guest")
	_expect(Checkpoint.validate(image.guest_runtime), "combat consumption image valid")
	runtime.get("_companion_skill_states")[0].cooldown = 0.0
	_expect(Checkpoint.restore(image.guest_runtime, runtime, owner, registry), "guest checkpoint restoration")
	_expect(is_equal_approx(runtime.get("_companion_skill_states")[0].cooldown, 18.0) and is_equal_approx(runtime.get("_companion_skill_states")[1].cooldown, 23.0), "both cooldowns survive restore")
	if ending == "defeat":
		var gems: int = state.get_chance_gems()
		_expect(gems > 0, "retry fixture has gem")
		_expect(flow.resolve_defeat(registry, owner, Callable(), Callable()), "production gem defeat handled")
		registry.entries.defeat_chance_gems_continue_screen.confirm()
		_expect(state.get_chance_gems() == gems - 1 and state.guest_guardian.status == "active", "gem consumed and active receipt retained")
		_expect(runtime.is_guest_companion_active() and flow.begin_guest_guardian_battle(owner, registry), "retry preserves live guest")
		while state.get_chance_gems() > 0: state.consume_chance_gem()
	var host: Object = runtime.get("_skill_runtime_host")
	var banana: Object = host.call("_get_banana_slice_skill")
	var roar: Object = host.call("_get_wild_roar_skill")
	banana.launch(Vector2(380, 620), owner, {"skill_level": 3})
	roar.launch(Vector2(380, 620), owner, {"skill_level": 3})
	_expect(int(banana.get("_phase")) != 0 and float(roar.get("_vfx_timer")) > 0.0, "live guest fields launched")
	if ending == "victory":
		_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry, "map_seed": 771122, "current_stage": 1}), "production victory resolution")
	elif ending == "defeat":
		_expect(flow.resolve_defeat(registry, owner, Callable(), Callable()), "production final defeat settlement")
		_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "final defeat reaches settlement")
	else:
		flow.call("_reset_runtime_state")
	_expect(state.guest_guardian.status == "" and not runtime.is_guest_companion_active(), "receipt and guest cleared " + ending)
	_expect(runtime.get_snapshot().state == "none", "original NONE restored " + ending)
	_expect(int(banana.get("_phase")) == 0 and banana.get("_projectiles").is_empty() and banana.get("_landed_bananas").is_empty() and is_zero_approx(float(roar.get("_vfx_timer"))), "banana and roar residues cleaned " + ending)
	if OS.get_environment("MF_C_REVERSE") == "cleanup":
		_expect(runtime.is_guest_companion_active(), "RED resolved node must release guest")
	flow.call("_reset_runtime_state")
	runtime.reset_for_tests()
	registry.entries.clear()


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _verify_event_receipt(carried_guest: bool) -> void:
	var flow := Flow.new()
	flow.set_record_store_path_for_tests(OS.get_cache_dir().path_join("mf_c_event_%d_%d.cfg" % [OS.get_process_id(), int(carried_guest)]))
	if not MonkeyFixture.begin(flow, _capture_event):
		_expect(false, "authored narrator reaches production event flow")
		flow.call("_reset_runtime_state")
		return
	var runtime := RuntimeFixture.Runtime.new()
	var owner := Owner.new()
	owner.ai_mode = "champion"
	var original := runtime.get_save_snapshot().duplicate(true)
	var registry := RuntimeFixture.Registry.new()
	registry.entries = {"tower_ascent_flow_owner": flow, "lingpet_egg_runtime": runtime}
	var state: Object = flow.get("_run_state")
	var node_id := flow.get_current_node_id()
	_expect(flow.execute_node_action(MonkeyFixture.ACTION, "mf-c-real-choice").accepted, "real encounter choice accepted without resolver injection")
	MonkeyFixture.drain(flow)
	flow.update_selective(0.01)
	var encounter := flow.get_event_combat_encounter()
	_expect(encounter.get("encounter_id") == "monkey_forest" and encounter.get("stage") == 2 and encounter.get("boss_ember") in [3, 4], "flow projects actual monkey encounter and persisted ember")
	_expect(state.guest_guardian.status == "", "source battle entry grants no guest")
	if carried_guest:
		state.queue_monkey_guest()
		_expect(flow.begin_guest_guardian_battle(owner, registry), "previous receipt activates for event battle")
	_expect(EventIdentity.skill_variant(registry, 2, "cheongringwi") == "monkey", "guest never overrides the shared enemy identity")
	_expect(EventIdentity.skill_variant(registry, 1, "podo") == "podo", "monkey encounter never selects sanjeok identity")
	_expect(flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}), "real event victory prepared")
	_expect(flow.begin_vertical_slice(null, _capture_event, {"registry": registry}), "production event victory modal commits receipt")
	_expect(not runtime.is_guest_companion_active() and runtime.get_save_snapshot() == original, "previous guest retires before new receipt")
	_expect(state.guest_guardian == {"pet_id": "monkeyring", "status": "pending"}, "actual victory queues exactly one next-battle guest")
	var snapshot := flow.export_persistable_snapshot()
	var restored := Flow.new()
	MonkeyFixture.install(restored)
	_expect(restored.restore_snapshot(snapshot, _capture_event), "real victory snapshot restores with authored narrator")
	_expect(restored.get("_run_state").guest_guardian == state.guest_guardian, "pending guest survives real event flow restore")
	_expect(restored.get("_scripted_event_node").complete_combat_victory(node_id, restored.get("_run_state"), {}).get("reason") == "already_committed", "restored real victory cannot grant again")
	_expect(flow.begin_guest_guardian_battle(owner, registry), "new receipt activates on next battle")
	_expect(EventIdentity.skill_variant(registry, 2, "cheongringwi") == "cheongringwi", "resolved monkey identity reverses while guest stays active")
	flow.get("_scripted_event_node").complete_combat_victory(node_id, state, {})
	_expect(state.guest_guardian.status == "active", "duplicate source victory cannot replace active guest with pending")
	flow.end_guest_guardian_battle(owner, registry)
	flow.get("_scripted_event_node").complete_combat_victory(node_id, state, {})
	_expect(state.guest_guardian.status == "", "consumed source victory cannot regrant guest")
	restored.call("_reset_runtime_state")
	flow.call("_reset_runtime_state")
	runtime.reset_for_tests()
	registry.entries.clear()


func _capture_event(_encounter: Dictionary) -> void:
	pass


func _verify_checkpoint_gate() -> void:
	var owner := CombatFixture.Owner.new()
	root.add_child(owner)
	owner.set("current_stage", 1)
	owner.set("selected_character_type", "smasher")
	var registry := CombatFixture.Registry.new()
	var flow := Flow.new()
	registry.tower = flow
	flow.get("_run_state").begin("mf-c-checkpoint")
	_expect(Owners.prepare(registry, 1, "smasher"), "checkpoint production owners prepared")
	var runtime: Object = registry.get_instance("lingpet_egg_runtime")
	flow.get("_run_state").queue_monkey_guest()
	_expect(flow.begin_guest_guardian_battle(owner, registry), "checkpoint guest begins")
	runtime.get("_companion_skill_states")[0].cooldown = 18.0
	runtime.get("_companion_skill_states")[1].cooldown = 23.0
	var image := Owners.capture(owner, registry, 1, "smasher")
	_expect(Owners.validate(image), "complete owner image validates with guest consumption")
	var score := Score.capture(registry.get_instance("match_score_state"), registry.get_instance("ember_run_life_state"), registry.get_instance("round_flow_state"))
	_expect(Score.validate(score), "score restore fixture validates")
	registry.get_instance("scoreboard_state")
	var gate: Object = flow.combat_checkpoint_gate
	gate.set("_checkpoint", {"owners": image, "score": score})
	gate.set("_restoring", true)
	runtime.get("_companion_skill_states")[0].cooldown = 0.0
	_expect(gate.finish_restore(flow, owner, registry), "production checkpoint finish restores owners then guest")
	_expect(runtime.is_guest_companion_active() and flow.get("_run_state").guest_guardian.status == "active", "checkpoint returns active companion")
	_expect(is_equal_approx(runtime.get("_companion_skill_states")[0].cooldown, 18.0) and is_equal_approx(runtime.get("_companion_skill_states")[1].cooldown, 23.0), "production gate preserves both guest cooldowns")
	flow.call("_reset_runtime_state")
	registry.tower = null
	registry.clear_all()
	owner.free()
