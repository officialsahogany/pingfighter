extends SceneTree
# expect-zero-object-leaks

const Runtime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const Guest := preload("res://scripts/lingpet/lingpet_guest_companion_state.gd")
const Lifecycle := preload("res://scripts/tower_ascent/tower_guest_guardian_lifecycle.gd")
const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Fixture := preload("res://tests/lingpet_egg_runtime_smoke.gd")
const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const AudioFixture := preload("res://tests/gameplay_loop_audio_cleanup_smoke.gd")
var _failures: Array[String] = []
var _checks := 0

class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key)
	func get_cached_instance(key: String) -> Object: return entries.get(key)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var runtime := Runtime.new()
	var owner := Fixture.FakeOwner.new()
	owner.ai_mode = "champion"
	var registry := Registry.new()
	registry.entries.lingpet_egg_runtime = runtime
	var audio := AudioFixture.FakeAudio.new()
	registry.entries.game_audio = audio
	var state := RunState.new()
	state.begin("mf-c-runtime")
	_expect(not Lifecycle.begin_battle(state, owner, registry), "NEG no pending means no guest")
	_expect(runtime.get_snapshot().state == Runtime.STATE_NONE, "no pending keeps NONE")
	runtime.set_duration_pool_for_tests(0.0, 40.0)
	var before := runtime.get_save_snapshot().duplicate(true)
	state.queue_monkey_guest()
	if OS.get_environment("MF_C_REVERSE") == "no_pending":
		state.guest_guardian = {"pet_id": "", "status": ""}
		_expect(Lifecycle.begin_battle(state, owner, registry), "RED missing pending blocks guest entry")
		state.queue_monkey_guest()
	_expect(Lifecycle.begin_battle(state, owner, registry), "pending battle entry")
	_expect(state.guest_guardian.status == "active", "pending becomes active")
	_expect(runtime.is_companion_active("monkeyring") and not runtime.is_acquire_cutin_active(), "immediate companion without cutin")
	var profile: Object = runtime.get("_current_profile")
	_expect(profile.get_active_slot_count() == 2 and profile.get_passive_slot_count() == 2, "slots 2/2")
	_expect(profile.is_second_active_unlocked(), "GRT-024 second active enabled without enhancement")
	var prewarm_ready := false
	for step in range(300):
		if runtime.prewarm_current_companion_runtime_step(owner):
			prewarm_ready = true
			break
		await process_frame
	_expect(prewarm_ready, "guest visual prewarm completes without personal loadout cache")
	for slot in [0, 1]:
		_expect(int(profile.get_active_skill(slot).level) == 3, "active level 3 slot %d" % slot)
		_expect(int(profile.get_passive_skill(slot).level) == 3, "passive level 3 slot %d" % slot)
	_expect(is_equal_approx(profile.get_stat("defense_rate", 0.0), 0.24), "guest defense 0.24")
	_expect(is_equal_approx(profile.get_stat("hit_gauge_gain", 0.0), 40.0), "hit gauge gain 40")
	_expect(runtime.get_rail_card_surface().get("companion_skill_id_1", "") == "monkeyring_wild_roar", "rail carries second active slot")
	_expect(Rail.build_entries(registry).size() == 2, "production rail exposes only the two active cards; guest passives never become cards")
	for entry: Dictionary in Rail.build_entries(registry):
		_expect(not Rail.get_level_badge_layout_for_tests(Rect2(0, 0, 200, 60), entry, 2.0).is_empty(), "every guest card draws its star badge")
	_expect(runtime.get_snapshot().pet_id == "monkeyring", "information panel receives guest identity")
	_expect(not runtime.call("_record_guardian_discovery_at_reveal", "monkeyring", registry).accepted, "NEG guest discovery is rejected")
	_expect(runtime.try_toggle_guardian_stow(owner, registry) and not runtime.is_guardian_stowed(), "toggle consumed without stow")
	_expect(not runtime.deploy_egg_from_item(owner, registry, true), "NEG egg rejected even bypassing summon access")
	if OS.get_environment("MF_C_REVERSE") == "egg":
		_expect(runtime.deploy_egg_from_item(owner, registry, true), "RED guest rejects egg acquisition")
	for step in range(1200): runtime.update(0.1, owner, registry)
	_expect(runtime.is_companion_active("monkeyring") and is_zero_approx(runtime.get_duration_pool_current()), "120 seconds at zero vitality do not stow guest")
	_expect(runtime.get_save_snapshot() == before, "guest never enters personal save")
	_expect(Lifecycle.begin_battle(state, owner, registry), "active retry entry remains guest")
	_expect(runtime.get_save_snapshot() == before, "retry never replaces original snapshot")
	var duration: Object = runtime.get("_guardian_run_state").get("_duration_state")
	duration.set_pool_for_tests(25.0, 40.0)
	for step in range(1200): runtime.update(0.1, owner, registry)
	_expect(is_equal_approx(runtime.get_duration_pool_current(), 25.0), "120 seconds preserve positive vitality too")
	_expect(Lifecycle.finish_battle(state, owner, registry), "resolved battle ends guest")
	_expect(runtime.get_snapshot().state == Runtime.STATE_NONE and state.guest_guardian.status == "", "NONE and receipt restored")
	_expect(_same_save(runtime.get_save_snapshot(), before), "empty original save restored exactly")
	_expect(audio.calls.has("stop_lingpet_gatling_loop") and audio.calls.has("stop_lingpet_guardian_enhance_cutin_loop"), "registered guardian loops stopped")
	_expect(not duration.is_drain_exempt_latched(), "champion drain latch restored")
	_expect(not runtime.end_guest_companion(owner, registry), "duplicate end has no effect")
	# Acquisition between award and entry remains personal and loses no time.
	state.queue_monkey_guest()
	_expect(runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry), "personal guardian acquired while pending")
	runtime.set_duration_pool_for_tests(25.0, 40.0)
	runtime.get("_companion_skill_states")[0].cooldown = 17.0
	var owned_before := runtime.get_save_snapshot().duplicate(true)
	_expect(Lifecycle.begin_battle(state, owner, registry), "guest suspends newly acquired guardian")
	_expect(runtime.get_save_snapshot() == owned_before, "personal collection and loadouts unchanged during guest")
	_expect(runtime.get("_current_profile").enhancement_rewards == preload("res://scripts/lingpet/lingpet_enhancement_buff_store.gd").get_empty_reward_counts(), "guest gets no enhancement stacks")
	for step in range(100): runtime.update(0.1, owner, registry)
	_expect(Lifecycle.finish_battle(state, owner, registry), "owned guardian restored on resolution")
	_expect(runtime.get_snapshot().pet_id == "maribo", "information panel returns to personal identity")
	_expect(_same_save(runtime.get_save_snapshot(), owned_before), "personal save restored exactly")
	_expect(is_equal_approx(runtime.get("_companion_skill_states")[0].cooldown, 17.0), "personal live cooldown suspended and restored")
	_expect(runtime.debug_grant_and_activate_pet("rabi", owner, false, "", "", registry), "personal flight guardian fixture")
	var flight_before := runtime.get_save_snapshot().duplicate(true)
	state.queue_monkey_guest()
	_expect(Lifecycle.begin_battle(state, owner, registry), "guest suspends flight guardian")
	runtime.update(0.1, owner, registry)
	_expect(Lifecycle.finish_battle(state, owner, registry), "flight guardian restored")
	_expect(_same_save(runtime.get_save_snapshot(), flight_before), "flight motion style and target restored exactly")
	runtime.reset_for_tests()
	registry.entries.clear()
	preload("res://scripts/resources/project_resource_loader.gd").clear_caches()
	for frame in range(3): await process_frame
	if _failures.is_empty():
		print("lingpet_guest_companion: checks=%d zero_vitality_seconds=120 slots=2/2 levels=3,3,3,3" % _checks)
		print("lingpet_guest_companion_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _same_save(actual: Dictionary, expected: Dictionary) -> bool:
	for key in expected:
		if actual.get(key) != expected[key]: print("MF_C_RESTORE_DIFF key=%s actual=%s expected=%s" % [key, str(actual.get(key)), str(expected[key])])
	return actual == expected
