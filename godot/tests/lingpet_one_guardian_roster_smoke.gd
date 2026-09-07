extends SceneTree
# expect-zero-object-leaks -- the production boot fixture must retire its loads.

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetCollectionState := preload("res://scripts/lingpet/lingpet_collection_state.gd")
const LingpetCurrentProfile := preload("res://scripts/lingpet/lingpet_current_profile.gd")
const LingpetSaveRestorePlanner := preload("res://scripts/lingpet/lingpet_save_restore_planner.gd")
const LingpetOverflowChoiceState := preload("res://scripts/lingpet/lingpet_overflow_choice_state.gd")
const LingpetOverflowReplacePlan := preload("res://scripts/lingpet/lingpet_overflow_replace_plan.gd")
const LingpetOverflowChoiceOverlayHost := preload("res://scripts/hud/lingpet_overflow_choice_overlay_host.gd")
const LingpetGuardianEnhanceOfferEngine := preload("res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd")
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)

const MAX_BOOT_PREWARM_FRAMES := 4096
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const OVERFLOW_HOST_KEY := "lingpet_overflow_choice_overlay_host"
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

var _failures: Array[String] = []
var _retained_prewarm_requests: Dictionary = {}


class FakeOwner:
	extends RefCounted
	var ai_mode := "junior league"
	var selected_character_type := "smasher"
	var lingpet_id := "maribo"
	var lingpet_state := "companion"
	var lingpet_owned_pet_ids: Array = ["maribo", "lunabi", "milkring"]
	var owned_lingpet_ids: Array = lingpet_owned_pet_ids.duplicate()
	var owned_ringpet_ids: Array = lingpet_owned_pet_ids.duplicate()
	var lingpet_collection: Dictionary = {"maribo": true, "lunabi": true, "milkring": true}
	var ringpet_collection: Dictionary = lingpet_collection.duplicate(true)
	var owned_lingpets: Dictionary = lingpet_collection.duplicate(true)
	var owned_ringpets: Dictionary = lingpet_collection.duplicate(true)
	var lingpet_slots: Array = ["", "lunabi", "maribo"]
	var ringpet_slots: Array = lingpet_slots.duplicate()
	var lingpet_slot_pet_ids: Array = lingpet_slots.duplicate()
	var ringpet_slot_pet_ids: Array = lingpet_slots.duplicate()
	var lingpet_active_slot_index := 2
	var ringpet_active_slot_index := 2


class FakeChoiceRuntime:
	extends RefCounted
	var snapshot := {
		"active": true,
		"absorb_only": false,
		"pending_pet_id": "rahoset",
	}
	var replace_count := 0
	var absorb_count := 0

	func is_overflow_choice_active() -> bool:
		return true

	func get_overflow_choice_snapshot() -> Dictionary:
		return snapshot.duplicate(true)

	func commit_overflow_replace(_slot_index: int, _owner: Object, _registry: Object) -> bool:
		replace_count += 1
		return true

	func commit_overflow_absorb(_owner: Object, _registry: Object) -> bool:
		absorb_count += 1
		return true


class UnrelatedMythicPrewarmStub:
	extends RefCounted
	var prewarmed := false

	func prewarm_assets() -> void:
		prewarmed = true

	func get_venom_mist_fx_pipeline_status() -> Dictionary:
		return {"host_prewarmed": prewarmed}


class UnrelatedTowerPrewarmStub:
	extends RefCounted

	func prewarm_muhon_collection(_owner: Object) -> Dictionary:
		return {"accepted": true, "reason": "overflow_target_seal_stub"}


class OverflowPrewarmRegistry:
	extends RefCounted

	# Only unrelated subsystems are doubled. The target is created lazily through
	# the production catalog/cache, never by the fixture or a direct prewarm call.
	var production_registry: Object = GameplayModuleRegistry.new()
	var mythic := UnrelatedMythicPrewarmStub.new()
	var tower := UnrelatedTowerPrewarmStub.new()
	var overflow_host_lookup_count := 0

	func request_threaded_script(key: String) -> bool:
		if key == OVERFLOW_HOST_KEY:
			return bool(production_registry.request_threaded_script(key))
		return true

	func is_threaded_script_ready(key: String) -> bool:
		if key == OVERFLOW_HOST_KEY:
			return bool(production_registry.is_threaded_script_ready(key))
		return true

	func get_instance(key: String) -> Object:
		if key == OVERFLOW_HOST_KEY:
			overflow_host_lookup_count += 1
			return production_registry.get_instance(key)
		if key == "mythic_item_runtime":
			return mythic
		if key == "tower_ascent_flow_owner":
			return tower
		return null


class BootOwner:
	extends RefCounted

	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var selected_character_type := "smasher"
	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var lingpet_state := ""
	var lingpet_id := ""
	var current_lingpet_id := ""
	var lingpet_slots: Array = []
	var lingpet_active_slot_index := -1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_live_roster_and_collection_history_are_separate()
	_verify_legacy_three_slot_restore_takes_first_valid_only()
	_verify_collection_complete_eggs_become_absorb_only()
	_verify_two_choice_and_absorb_source_localization()
	_verify_new_guardian_portrait_and_tooltip_payload()
	await _verify_production_overflow_icon_prewarm_wiring()
	_verify_two_choice_input_routes()
	_verify_retired_cycle_source_is_absent()
	_verify_round_reset_closes_absorb_presentation()
	# This standalone boot fixture has no live frame owner to harvest lookahead
	# requests after the target completes. Drain those real requests before quit.
	for _drain_frame in range(MAX_BOOT_PREWARM_FRAMES):
		ProjectResourceLoader.try_resolve_finished_threaded_prewarm()
		ProjectResourceLoader.poll_detached_threaded_texture_results()
		if not ProjectResourceLoader.has_threaded_prewarm_in_flight():
			break
		await process_frame
	_expect(not ProjectResourceLoader.has_threaded_prewarm_in_flight(), "boot fixture must drain its threaded resource requests before quit")
	# Release the fixture's extra request only after the production consumer and
	# worker have both completed. This does not populate the host's icon cache.
	for path in _retained_prewarm_requests:
		_expect(ResourceLoader.load_threaded_get(path) is Texture2D, "retained boot request must retire a real texture: %s" % path)
	print("lingpet_one_guardian_roster_smoke: retired_fixture_requests=%d" % _retained_prewarm_requests.size())
	_retained_prewarm_requests.clear()
	if _failures.is_empty():
		print("lingpet_one_guardian_roster_smoke: ok")
		_quit_after_teardown(0)
		return
	for failure in _failures:
		push_error(failure)
	_quit_after_teardown(1)


func _quit_after_teardown(exit_code: int) -> void:
	# The coroutine's locals must unwind before application-owned async teardown,
	# not remain on the stack during SceneTree's immediate final sweep.
	var coordinator := get_root().get_node_or_null("ApplicationQuitCoordinator")
	if coordinator == null:
		push_error("production application quit coordinator must exist")
		quit(1)
		return
	coordinator.call("request_quit", exit_code)


func _retain_inflight_texture_request_for_fixture() -> void:
	# Godot 4.6 can leave a zero-ref native LoadToken if a very fast headless
	# consumer claims it before its loader worker drops the final reference.
	# Retain one user request after production has issued it; claim it at teardown.
	var path := ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests()
	if path.is_empty() or _retained_prewarm_requests.has(path):
		return
	var status := ResourceLoader.load_threaded_get_status(path)
	_expect(status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, "fixture must not start a texture request before production dispatch")
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return
	var error := ResourceLoader.load_threaded_request(path, "Texture2D", true)
	_expect(error == OK, "fixture must retain only a production-issued texture request")
	if error == OK:
		_retained_prewarm_requests[path] = true


func _verify_live_roster_and_collection_history_are_separate() -> void:
	var owner := FakeOwner.new()
	var state := LingpetCollectionState.new()
	state.sync_from_owner(owner)
	_expect(state.get_owned_pet_ids() == ["lunabi"], "legacy live roster must prefer the first valid battle slot")
	_expect(state.get_battle_slots() == ["lunabi"], "legacy slot array must adopt only its first valid slot")
	var collected: Array[String] = state.get_collected_pet_ids()
	for pet_id in ["maribo", "lunabi", "milkring"]:
		_expect(collected.has(pet_id), "legacy ids must survive as permanent collection history: %s" % pet_id)
	var replaced: Dictionary = state.replace_slot(owner, 0, "volty")
	_expect(str(replaced.get("new_pet_id", "")) == "volty", "slot zero replacement must accept one incoming guardian")
	_expect(owner.lingpet_owned_pet_ids == ["volty"], "owner live roster must stay capped at one")
	for pet_id in ["maribo", "lunabi", "milkring", "volty"]:
		_expect(bool(owner.lingpet_collection.get(pet_id, false)), "replacement must preserve collection history: %s" % pet_id)


func _verify_legacy_three_slot_restore_takes_first_valid_only() -> void:
	var state := LingpetCollectionState.new()
	var planner := LingpetSaveRestorePlanner.new()
	var plan: Dictionary = planner.build_plan({
		"state": "companion",
		"pet_id": "maribo",
		"owned_pet_ids": ["volty", "milkring", "maribo"],
		"battle_slot_pet_ids": ["", "lunabi", "maribo"],
		"active_slot_index": 2,
	}, null, state, "maribo", "companion")
	_expect(str(plan.get("pet_id", "")) == "lunabi", "legacy restore must choose the first valid slot, not the old active index")
	_expect(state.get_owned_pet_ids() == ["lunabi"], "legacy restore must publish one live owner")
	_expect(state.get_battle_slots() == ["lunabi"], "legacy restore must shrink slots to one entry")
	var collected: Array[String] = state.get_collected_pet_ids()
	for pet_id in ["volty", "milkring", "maribo"]:
		_expect(collected.has(pet_id), "legacy owned ids must migrate into collection history: %s" % pet_id)


func _verify_collection_complete_eggs_become_absorb_only() -> void:
	var owner := FakeOwner.new()
	owner.lingpet_owned_pet_ids = ["maribo"]
	owner.owned_lingpet_ids = ["maribo"]
	owner.owned_ringpet_ids = ["maribo"]
	owner.lingpet_slots = ["maribo"]
	owner.ringpet_slots = ["maribo"]
	owner.lingpet_slot_pet_ids = ["maribo"]
	owner.ringpet_slot_pet_ids = ["maribo"]
	var all_collected: Dictionary = {}
	for pet_id in LingpetCatalog.get_pet_ids():
		all_collected[pet_id] = true
	owner.lingpet_collection = all_collected.duplicate(true)
	owner.ringpet_collection = all_collected.duplicate(true)
	owner.owned_lingpets = all_collected.duplicate(true)
	owner.owned_ringpets = all_collected.duplicate(true)
	var state := LingpetCollectionState.new()
	_expect(state.should_spawn_egg(owner), "collection completion must not suppress later eggs")
	var hatch_pet_id := state.pick_hatch_pet_id(owner)
	_expect(hatch_pet_id != "", "collection-complete egg must still choose an enabled hatch identity")
	_expect(state.is_absorb_only_candidate(owner, hatch_pet_id), "collection-complete hatch must be marked absorb-only")
	var choice := LingpetOverflowChoiceState.new()
	choice.begin_main_overflow(hatch_pet_id, true)
	var plan: Dictionary = LingpetOverflowReplacePlan.new().consume(owner, 0, choice, state)
	_expect(not bool(plan.get("handled", false)), "absorb-only hatch must reject replacement")


func _verify_two_choice_and_absorb_source_localization() -> void:
	_expect(
		LingpetOverflowChoiceOverlayHost.get_art_route_for_tests()
		== "approved_hatch_chrome_with_procedural_fallback",
		"hatch modal must expose the approved bitmap route with its retained fallback"
	)
	for language in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		var choice_copy := LingpetOverflowChoiceOverlayHost.get_copy_for_language_for_tests(language)
		_expect(str(choice_copy.get("replace", "")).strip_edges() != "", "%s must localize Replace" % language)
		_expect(str(choice_copy.get("absorb", "")).strip_edges() != "", "%s must localize Absorb" % language)
		_expect(str(choice_copy.get("absorb_desc", "")).strip_edges() != "", "%s must explain the enhancement reward" % language)
		_expect(str(choice_copy.get("base_note", "")).strip_edges() != "", "%s must explain when individual bonuses are rolled" % language)
		_expect(str(choice_copy.get("passive_note", "")).strip_edges() != "", "%s must explain the shared passive roll" % language)
		_expect(str(choice_copy.get("passive_pending_title", "")).strip_edges() != "", "%s must label the pending passive slot" % language)
		_expect(str(choice_copy.get("compare_title", "")).strip_edges() != "", "%s must localize the comparison title" % language)
		_expect(str(choice_copy.get("current_guardian", "")).strip_edges() != "", "%s must label the current guardian" % language)
		_expect(str(choice_copy.get("replacement_guardian", "")).strip_edges() != "", "%s must label the replacement guardian" % language)
		_expect(str(choice_copy.get("cancel_action", "")).strip_edges() != "", "%s must localize the comparison cancel button" % language)
		_expect(str(choice_copy.get("confirm_question", "")).find("%s") >= 0, "%s replacement confirmation must include the incoming guardian name" % language)
		var result_copy := LingpetGuardianEnhanceOfferEngine.get_result_copy_for_language_for_tests(language)
		_expect(str(result_copy.get("source_absorb", "")).strip_edges() != "", "%s must localize the absorption result source" % language)


func _verify_new_guardian_portrait_and_tooltip_payload() -> void:
	var owner := FakeOwner.new()
	var collection_state := LingpetCollectionState.new()
	collection_state.sync_from_owner(owner)
	var choice := LingpetOverflowChoiceState.new()
	choice.begin_main_overflow("rahoset")
	choice.activate_after_cutin()
	var snapshot: Dictionary = choice.build_snapshot(collection_state)
	var preview_profile := LingpetCurrentProfile.new()
	preview_profile.set_pet_id("rahoset")
	var preview_loadout := LingpetCatalog.build_default_loadout("rahoset")
	preview_profile.set_loadout(
		str(preview_loadout.get("active_skill_id", "")),
		"",
		int(preview_loadout.get("active_skill_level", 1)),
		0
	)
	var preview_cooldown := float(preview_profile.get_active_skill(0).get("cooldown", 0.0))
	_expect(is_equal_approx(preview_cooldown, 24.0), "Rahoset overflow profile should apply the final guardian cooldown scale")
	var expected_art_path := LingpetCatalog.get_visual_path("rahoset", "cutin_art")
	_expect(str(snapshot.get("pending_art_path", "")) == expected_art_path, "overflow snapshot must expose the acquired guardian portrait path")
	_expect(FileAccess.file_exists(expected_art_path), "overflow guardian portrait path must point to a real source asset")
	var stats: Dictionary = snapshot.get("pending_stats", {}) as Dictionary
	_expect(is_equal_approx(float(stats.get("appearance_rate", 0.0)), 0.30), "overflow tooltip payload must expose Rahoset's appearance rate")
	_expect(is_equal_approx(float(stats.get("hit_gauge_gain", 0.0)), 40.0), "overflow tooltip payload must expose guardian vigor gain")
	_expect(str(snapshot.get("replacement_skill_name", "")) == "황사진옥", "overflow tooltip payload must expose the acquired guardian's active skill")
	_expect(str(snapshot.get("replacement_skill_description", "")).find("보스 주위") >= 0, "overflow tooltip payload must include the active skill description")
	_expect(is_equal_approx(float(snapshot.get("replacement_skill_cooldown", 0.0)), preview_cooldown), "overflow tooltip payload must expose the profile-resolved active cooldown")
	var info := LingpetOverflowChoiceOverlayHost.build_guardian_info_for_tests(snapshot, "ko")
	var expected_guardian_title := "%s %s" % [
		LingpetCatalog.get_display_name("rahoset"),
		"★".repeat(int(snapshot.get("guardian_star_rating", 1))),
	]
	_expect(
		str(info.get("title", "")) == expected_guardian_title,
		"guardian art tooltip must use the acquired guardian name and live star rating"
	)
	_expect((info.get("stat_rows", []) as Array).size() >= 4, "guardian art tooltip must present the base stat rows")
	_expect(str(info.get("skill_title", "")).find("황사진옥") >= 0, "guardian art tooltip must present the active skill name")
	_expect(str(info.get("skill_icon_path", "")) == str(snapshot.get("replacement_skill_icon_path", "")), "guardian art tooltip must preserve the active skill icon")
	_expect(str(info.get("skill_description", "")).find("진옥") >= 0, "guardian art tooltip must present the active skill details")
	_expect(str(info.get("passive_title", "")).strip_edges() != "", "guardian art tooltip must visibly label the pending passive slot")
	_expect(str(info.get("passive_note", "")).find("공용 패시브") >= 0, "guardian art tooltip must explain the random passive")
	var art_rect := LingpetOverflowChoiceOverlayHost.new().get_new_pet_art_rect_for_tests(Vector2(760.0, 750.0))
	_expect(art_rect.size.x >= 64.0 and art_rect.size.y >= 64.0, "new guardian portrait must keep the approved visible hover target")


func _verify_production_overflow_icon_prewarm_wiring() -> void:
	var registry := OverflowPrewarmRegistry.new()
	_expect(
		registry.production_registry.get_cached_instance(OVERFLOW_HOST_KEY) == null,
		"overflow host must be absent before production boot dispatch"
	)
	var controller := BattleBootResourcePrewarmController.new()
	var owner := BootOwner.new()
	var module_getter := Callable(registry, "get_instance")
	var boot_complete := false
	for _frame in range(MAX_BOOT_PREWARM_FRAMES):
		if controller.prewarm_stage_runtime_resources_step(owner, module_getter, false):
			boot_complete = true
			break
		_retain_inflight_texture_request_for_fixture()
		await process_frame
	_expect(boot_complete, "battle boot stage-runtime prewarm ladder must complete (step=%s)" % controller.get("stage_runtime_prewarm_step_index"))
	_expect(
		bool(controller.battle_lingpet_overflow_choice_assets_prewarmed),
		"production entry must finish overflow art before the playable/intro consumer"
	)

	var overflow_complete := false
	for _frame in range(MAX_BOOT_PREWARM_FRAMES):
		if controller.prewarm_deferred_runtime_resources_step(module_getter):
			overflow_complete = true
			break
		_retain_inflight_texture_request_for_fixture()
		await process_frame
	_expect(overflow_complete, "battle boot deferred prewarm ladder must finish overflow choice assets")
	var overflow_choice_host: Object = registry.production_registry.get_cached_instance(OVERFLOW_HOST_KEY)
	_expect(
		registry.overflow_host_lookup_count > 0 and overflow_choice_host != null,
		"battle boot prewarm must instantiate the production overflow choice host"
	)
	if overflow_choice_host == null:
		registry.production_registry.clear_all()
		return
	_expect(
		bool(overflow_choice_host.get("_prewarm_assets_complete"))
		and bool(controller.get("battle_lingpet_overflow_choice_assets_prewarmed")),
		"battle boot prewarm must warm overflow active/passive skill icons before draw"
	)
	var icon_cache: Dictionary = overflow_choice_host.get("_skill_icon_cache") as Dictionary
	var expected_icon_paths: Dictionary = {}
	for pet_id in LingpetCatalog.get_pet_ids():
		for skill in LingpetCatalog.get_active_skill_pool(pet_id):
			var active_icon_path := str(skill.get("icon_texture_path", ""))
			if not active_icon_path.is_empty():
				expected_icon_paths[active_icon_path] = true
	var passive_pool := LingpetCatalog.get_passive_skill_pool(LingpetCatalog.DEFAULT_PET_ID)
	_expect(not expected_icon_paths.is_empty() and not passive_pool.is_empty(), "overflow prewarm seal must cover both active and passive catalogs")
	for passive in passive_pool:
		var passive_icon_path := str(passive.get("icon_texture_path", ""))
		if not passive_icon_path.is_empty():
			expected_icon_paths[passive_icon_path] = true
	var warmed_icon_count := 0
	for icon_path in expected_icon_paths:
		_expect(icon_cache.get(icon_path) is Texture2D, "production overflow host must retain warmed icon: %s" % icon_path)
		if icon_cache.get(icon_path) is Texture2D:
			warmed_icon_count += 1
	print("lingpet_one_guardian_roster_smoke: boot=%s deferred=%s production_host=1 icons=%d/%d" % [boot_complete, overflow_complete, warmed_icon_count, expected_icon_paths.size()])
	# Every actual asset-prewarm slice must leave the authoritative RNG stream
	# unchanged. Check synchronously around each call, outside frame callbacks.
	seed(71623)
	var expected_next := randi()
	seed(71623)
	var rng_host := LingpetOverflowChoiceOverlayHost.new()
	_expect(randi() == expected_next, "overflow host construction must preserve authoritative RNG")
	var rng_prewarm_complete := false
	for _frame in range(MAX_BOOT_PREWARM_FRAMES):
		seed(71623)
		rng_prewarm_complete = rng_host.prewarm_assets_step()
		_expect(randi() == expected_next, "overflow art slice must preserve authoritative RNG exactly")
		if rng_prewarm_complete:
			break
		await process_frame
	_expect(rng_prewarm_complete, "real overflow RNG prewarm must complete")
	registry.production_registry.clear_all()
	var host_source := FileAccess.get_file_as_string(
		"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
	)
	_expect(
		host_source.find("HwangyeokUnifiedButtonDrawer") >= 0
		and host_source.find("_unified_button_drawer.prewarm_assets") >= 0
		and host_source.find("_unified_button_drawer.draw_chrome") >= 0,
		"hatch modal must prewarm and draw every action through the shared UI-007 button owner"
	)


func _verify_two_choice_input_routes() -> void:
	var owner := FakeOwner.new()
	var runtime := FakeChoiceRuntime.new()
	var host := LingpetOverflowChoiceOverlayHost.new()
	var key_one := InputEventKey.new()
	key_one.pressed = true
	key_one.keycode = KEY_1
	_expect(host.handle_input(key_one, runtime, owner, null, Vector2(760.0, 750.0)), "Replace shortcut must be consumed")
	_expect(host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_COMPARE, "first Replace action must open the comparison screen")
	_expect(runtime.replace_count == 0 and runtime.absorb_count == 0, "opening replacement comparison must not mutate the roster")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	_expect(host.handle_input(escape, runtime, owner, null, Vector2(760.0, 750.0)), "escape must be consumed")
	_expect(host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CHOICE, "comparison escape must return to the initial choice")
	_expect(runtime.replace_count == 0 and runtime.absorb_count == 0, "comparison cancellation must be a complete no-op")
	_expect(host.handle_input(key_one, runtime, owner, null, Vector2(760.0, 750.0)), "comparison reopen must be consumed")
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.keycode = KEY_ENTER
	_expect(host.handle_input(enter, runtime, owner, null, Vector2(760.0, 750.0)), "comparison Replace button must be consumed")
	_expect(host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CONFIRM, "comparison Replace must open the second confirmation")
	_expect(runtime.replace_count == 0, "second confirmation must appear before the roster commit")
	_expect(host.handle_input(escape, runtime, owner, null, Vector2(760.0, 750.0)), "confirmation escape must be consumed")
	_expect(host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_COMPARE, "confirmation escape must return to comparison")
	_expect(runtime.replace_count == 0 and runtime.absorb_count == 0, "confirmation cancellation must be a complete no-op")
	_expect(host.handle_input(enter, runtime, owner, null, Vector2(760.0, 750.0)), "comparison Replace retry must be consumed")
	_expect(host.handle_input(enter, runtime, owner, null, Vector2(760.0, 750.0)), "final confirmation must be consumed")
	_expect(runtime.replace_count == 1 and runtime.absorb_count == 0, "only final confirmation may call production replacement")
	var mouse_runtime := FakeChoiceRuntime.new()
	var mouse_host := LingpetOverflowChoiceOverlayHost.new()
	_expect(mouse_host.handle_input(key_one, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "mouse cancellation fixture must open comparison")
	var compare_layout := mouse_host.get_compare_layout_for_tests(Vector2(760.0, 750.0))
	var cancel_click := InputEventMouseButton.new()
	cancel_click.pressed = true
	cancel_click.button_index = MOUSE_BUTTON_LEFT
	cancel_click.position = (compare_layout.get("secondary_button", Rect2()) as Rect2).get_center()
	_expect(mouse_host.handle_input(cancel_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "comparison cancel press must be consumed")
	var pressed_state: Dictionary = mouse_host.get_pointer_visual_state_for_tests()
	_expect(int(pressed_state.get("pressed_index", -1)) == LingpetOverflowChoiceOverlayHost.CHOICE_ABSORB, "comparison cancel press must expose the shared pressed state")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_COMPARE, "pointer press must not commit before release")
	cancel_click.pressed = false
	_expect(mouse_host.handle_input(cancel_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "comparison cancel release must be consumed")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CHOICE, "comparison cancel button must return to the initial choice")
	_expect(mouse_runtime.replace_count == 0 and mouse_runtime.absorb_count == 0, "comparison cancel button must not mutate the roster")
	_expect(mouse_host.handle_input(key_one, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "mouse confirmation fixture must reopen comparison")
	var replace_click := InputEventMouseButton.new()
	replace_click.pressed = true
	replace_click.button_index = MOUSE_BUTTON_LEFT
	replace_click.position = (compare_layout.get("primary_button", Rect2()) as Rect2).get_center()
	_expect(mouse_host.handle_input(replace_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "comparison Replace press must be consumed")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_COMPARE, "comparison Replace press must wait for release")
	replace_click.pressed = false
	_expect(mouse_host.handle_input(replace_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "comparison Replace release must be consumed")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CONFIRM, "comparison Replace button click must open confirmation")
	_expect(mouse_runtime.replace_count == 0, "comparison Replace button click must not commit early")
	var confirm_layout := mouse_host.get_confirm_layout_for_tests(Vector2(760.0, 750.0))
	var confirm_cancel_click := InputEventMouseButton.new()
	confirm_cancel_click.pressed = true
	confirm_cancel_click.button_index = MOUSE_BUTTON_LEFT
	confirm_cancel_click.position = (confirm_layout.get("secondary_button", Rect2()) as Rect2).get_center()
	_expect(mouse_host.handle_input(confirm_cancel_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "confirmation cancel press must be consumed")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_CONFIRM, "confirmation cancel press must wait for release")
	confirm_cancel_click.pressed = false
	_expect(mouse_host.handle_input(confirm_cancel_click, mouse_runtime, owner, null, Vector2(760.0, 750.0)), "confirmation cancel release must be consumed")
	_expect(mouse_host.get_phase_for_tests() == LingpetOverflowChoiceOverlayHost.PHASE_COMPARE, "confirmation cancel button must return to comparison")
	_expect(mouse_runtime.replace_count == 0 and mouse_runtime.absorb_count == 0, "confirmation cancel button must be a complete no-op")
	var escape_runtime := FakeChoiceRuntime.new()
	var escape_host := LingpetOverflowChoiceOverlayHost.new()
	_expect(escape_host.handle_input(escape, escape_runtime, owner, null, Vector2(760.0, 750.0)), "initial escape must be consumed")
	_expect(escape_runtime.absorb_count == 1, "initial escape must preserve the production absorption shortcut")
	var absorb_only_runtime := FakeChoiceRuntime.new()
	absorb_only_runtime.snapshot["absorb_only"] = true
	var absorb_only_host := LingpetOverflowChoiceOverlayHost.new()
	_expect(absorb_only_host.handle_input(key_one, absorb_only_runtime, owner, null, Vector2(760.0, 750.0)), "absorb-only Replace shortcut must be consumed")
	_expect(absorb_only_runtime.replace_count == 0 and absorb_only_runtime.absorb_count == 1, "absorb-only hatch must not reach replacement even through the Replace shortcut")


func _verify_retired_cycle_source_is_absent() -> void:
	var router_source := FileAccess.get_file_as_string("res://scripts/core/battle_lingpet_interaction_input_router.gd")
	var runtime_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_egg_runtime.gd")
	_expect(router_source.find("LINGPET_CYCLE_KEY") < 0 and router_source.find("cycle_lingpet_slot") < 0, "battle input router must retire L/Shift+L cycling")
	_expect(runtime_source.find("func cycle_lingpet_slot") < 0, "one-guardian runtime must retire cycle API")


func _verify_round_reset_closes_absorb_presentation() -> void:
	var runtime_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_egg_runtime.gd")
	var reset_start := runtime_source.find("func reset_round(")
	var reset_end := runtime_source.find("\nfunc ", reset_start + 1)
	var reset_body := runtime_source.substr(reset_start, reset_end - reset_start)
	var absorb_at := reset_body.find("commit_overflow_absorb(owner, registry)")
	var close_after_absorb_at := reset_body.find("cancel_guardian_enhance_cutin(registry)", absorb_at + 1)
	_expect(absorb_at >= 0, "round reset must settle an unanswered hatch through absorption")
	_expect(close_after_absorb_at > absorb_at, "round reset must close the compact enhancement presentation reopened by absorption")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
