extends SceneTree

const Stage2Actor := preload("res://scripts/stages/stage2/stage2_actor_renderer.gd")
const ResourcePrewarm := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const TowerFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerFlowState := preload("res://scripts/tower_ascent/tower_ascent_flow_state.gd")
const BootScripts := preload("res://scripts/resources/boot_script_request_queue.gd")
const SkillText := preload("res://scripts/hud/character_info_overlay_prewarm_text_utils.gd")
const CharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const OverlayOwnerState := preload("res://scripts/hud/character_info_overlay_owner_state.gd")
const EntryPlan := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const EmberTextureCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

var _failures: Array[String] = []


class StagedChild:
	extends RefCounted
	var label := ""
	var required_calls := 2
	var calls := 0
	var monolithic_calls := 0
	var events: Array[String] = []
	func prewarm_assets_step() -> bool:
		calls += 1
		events.append(label)
		return calls >= required_calls
	func prewarm_assets() -> void:
		monolithic_calls += 1
		while not prewarm_assets_step():
			pass


class TowerOwner:
	extends RefCounted
	var renderer_calls := 0
	var muhon_calls := 0
	func prewarm_boot_renderer_assets_step() -> bool:
		renderer_calls += 1
		return renderer_calls >= 3
	func prewarm_muhon_collection(_owner: Object) -> Dictionary:
		muhon_calls += 1
		return {"accepted": true}


class Registry:
	extends RefCounted
	var tower := TowerOwner.new()
	func get_instance(key: String) -> Object:
		return tower if key == "tower_ascent_flow_owner" else null


class SkillConfig:
	extends RefCounted
	func get_snapshot() -> Dictionary:
		return {"skill_data": {"shared": {"korean": "shared", "description": "retained"}}}


class InfoOverlay:
	extends RefCounted
	var calls := 0
	var entries: Array = []
	func prewarm_assets_step(_owner: Object, registry: Object, getter: Callable,
			_shared: bool, _view: Vector2, _pets: Variant, _perf: Object, _prefix: String) -> bool:
		calls += 1
		entries = SkillText.build_skill_text_prewarm_entries(CharacterRuntime.new(), registry,
			getter, Callable(OverlayOwnerState, "prewarm_instance"))
		return true


class ScriptReadinessRegistry:
	extends RefCounted
	var ready := false
	var requests: Array[String] = []
	var cold_lookups: Array[String] = []
	var overlay := InfoOverlay.new()
	var config := SkillConfig.new()
	func request_threaded_script(key: String) -> bool:
		requests.append(key)
		return is_threaded_script_ready(key)
	func is_threaded_script_ready(key: String) -> bool:
		return ready or key == "character_info_overlay"
	func get_instance(key: String) -> Object:
		if key == "character_info_overlay":
			return overlay
		if key.ends_with("_skill_config"):
			if not ready:
				cold_lookups.append(key)
			return config
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode in ["distinct", "shared", "no_variant"]:
		_check_stage2_children(mode)
	_check_tower_renderer_gate()
	_check_real_tower_loading_readiness()
	_check_skill_text_script_readiness()
	if _failures.is_empty():
		print("stutter_f_boot_split_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _child(label: String, required_calls: int, events: Array[String]) -> StagedChild:
	var child := StagedChild.new()
	child.label = label
	child.required_calls = required_calls
	child.events = events
	return child


func _check_stage2_children(mode: String) -> void:
	var renderer := Stage2Actor.new()
	var events: Array[String] = []
	var field := _child("field", 2, events)
	var variant := _child("variant", 3, events)
	var boss := _child("boss", 2, events)
	var firearm := _child("firearm", 2, events)
	renderer.playfield_renderer = field
	renderer.variant_boss_renderer = variant if mode == "distinct" else (boss if mode == "shared" else null)
	renderer.boss_renderer = boss
	renderer.commando_firearm_renderer = firearm
	var completed := false
	for _step in range(32):
		var count_before := events.size()
		completed = renderer.prewarm_assets_step()
		_expect(events.size() - count_before <= 1,
			mode + ": one parent prewarm call must advance at most one child chunk")
		if completed:
			break
	var expected: Array[String] = ["field", "field"]
	if mode == "distinct":
		expected.append_array(["variant", "variant", "variant"])
	expected.append_array(["boss", "boss", "firearm", "firearm"])
	_expect(completed and events == expected,
		mode + ": loading must finish all selected and fallback assets in stable order")
	_expect(field.monolithic_calls + variant.monolithic_calls + boss.monolithic_calls + firearm.monolithic_calls == 0,
		mode + ": staged children must never be drained by monolithic prewarm")
	_expect(renderer.prewarm_assets_step() and events == expected,
		mode + ": completed loading must remain complete without repeating child work")


func _check_tower_renderer_gate() -> void:
	TowerFlags.debug_set_vertical_slice_enabled(true)
	var registry := Registry.new()
	var controller := ResourcePrewarm.new()
	for expected_call in range(1, 4):
		controller.prewarm_tower_ascent_runtime_step(null, Callable(registry, "get_instance"), 0)
		_expect(registry.tower.renderer_calls == expected_call,
			"Tower loading must poll the renderer's staged preparation before advancing")
		_expect(registry.tower.muhon_calls == 0,
			"Tower loading must not advance to collection/map work while renderer preparation is pending")
	if registry.tower.renderer_calls == 3:
		controller.prewarm_tower_ascent_runtime_step(null, Callable(registry, "get_instance"), 0)
		_expect(registry.tower.muhon_calls == 1,
			"Tower loading must resume the existing next stage after renderer preparation")
	TowerFlags.debug_clear_vertical_slice_override()


func _check_real_tower_loading_readiness() -> void:
	EmberTextureCache.reset_cache_for_test()
	var previous_active: bool = BootScripts.active
	TowerFlags.debug_set_vertical_slice_enabled(true)
	BootScripts.active = true
	var flow := TowerFlowState.new()
	BootScripts.active = previous_active
	TowerFlags.debug_clear_vertical_slice_override()
	var renderer: Object = flow._renderer
	_expect(not bool(renderer.get_training_dummy_asset_debug_state().get("loaded", false)),
		"Boot-time Tower construction must leave asset work to the loading owner")
	_expect(int(renderer.get_training_ui_art_debug_state().get("load_attempt_count", -1)) == 0,
		"Boot-time Tower construction must not synchronously drain the training art catalog")
	_expect(flow.has_method("prewarm_boot_renderer_assets_step"),
		"Tower flow must expose its renderer loading readiness to the boot owner")
	if not flow.has_method("prewarm_boot_renderer_assets_step"):
		return
	var completed := false
	var calls := 0
	# The Ember atlas now bakes in declared row bands (2abe60842).
	# Keep the original allowance for the other renderer owners.
	# Settlement now prewarms one catalog entry per cooperative call.
	const SettlementRenderer := preload("res://scripts/tower_ascent/tower_ascent_settlement_renderer.gd")
	var settlement_jobs := SettlementRenderer.ART.size() + 2 + SettlementRenderer.ItemCatalog.CATALOG_ORDER.size()
	var bosses := SettlementRenderer.Bosses.new()
	for floor_number in range(SettlementRenderer.Bosses.PLAYABLE_ROSTER_FLOOR_MIN, SettlementRenderer.Bosses.PLAYABLE_ROSTER_FLOOR_MAX + 1):
		settlement_jobs += bosses.get_floor_slots(floor_number).size()
	settlement_jobs += renderer.get("_settlement_renderer").get("_perks").covered_ids().size()
	for paths: Dictionary in [SettlementRenderer.SkillPaths.SMASHER_SKILL_ICON_PATHS, SettlementRenderer.SkillPaths.VIPER_SKILL_ICON_PATHS, SettlementRenderer.SkillPaths.COMMANDO_SKILL_ICON_PATHS]:
		settlement_jobs += paths.size()
	var call_limit := 32 + EmberTextureCache.expected_prewarm_steps() + settlement_jobs
	while calls < call_limit and not completed:
		calls += 1
		completed = bool(flow.call("prewarm_boot_renderer_assets_step"))
	_expect(completed and calls > EmberTextureCache.expected_prewarm_steps(),
		"Real Tower assets must complete in multiple bounded loading calls")
	_expect(EmberTextureCache.is_prewarmed(),
		"Tower loading readiness must include the landed Ember texture owner")
	_expect(renderer.get("_ember_pickup_drawer") == EmberTextureCache,
		"Tower loading must retain the landed Ember pickup drawer")
	for role: String in EmberTextureCache.PIECE_ROLES:
		_expect(EmberTextureCache.get_texture(role) != null,
			"Tower loading must prepare every Ember piece before first map draw: " + role)
	var eager := TowerFlowState.new()
	var eager_renderer: Object = eager._renderer
	for property: String in [
		"_route_wind_vane_atlas_texture", "_training_dummy_texture",
		"_training_timing_gauge_frame_texture", "_training_timing_gauge_pointer_texture",
		"_training_hanji_surface_texture", "_training_ledger_frame_texture",
	]:
		_expect(renderer.get(property) != null and renderer.get(property) == eager_renderer.get(property),
			"Staged and eager Tower preparation must preserve the same cached asset: " + property)
	_expect(renderer.get_training_ui_art_debug_state() == eager_renderer.get_training_ui_art_debug_state(),
		"Staged Tower loading must retain the eager training art bundle and rejection contract")
	var art_before: Dictionary = renderer.get_training_ui_art_debug_state()
	_expect(bool(flow.call("prewarm_boot_renderer_assets_step")) and renderer.get_training_ui_art_debug_state() == art_before,
		"Completed Tower loading must not retry or change the prepared asset bundle")
	TowerFlags.debug_set_vertical_slice_enabled(false)
	BootScripts.active = true
	var legacy := TowerFlowState.new()
	BootScripts.active = previous_active
	TowerFlags.debug_clear_vertical_slice_override()
	_expect(bool(legacy._renderer.get_training_dummy_asset_debug_state().get("loaded", false)),
		"When the Tower boot stage is disabled, direct construction must retain eager readiness")


func _check_skill_text_script_readiness() -> void:
	var previous_active: bool = BootScripts.active
	BootScripts.active = true
	var registry := ScriptReadinessRegistry.new()
	var controller := ResourcePrewarm.new()
	var completed := controller.prewarm_character_info_resources_step(null, Callable(registry, "get_instance"))
	_expect(not completed and registry.overlay.calls == 0 and registry.cold_lookups.is_empty(),
		"Character info loading must wait for every skill-text config script before resolving entries")
	for key: String in ["smasher_skill_config", "viper_skill_config", "commando_skill_config"]:
		_expect(registry.requests.has(key), "Skill text loading must request its real consumer: " + key)
	var requests: Array[Dictionary] = EntryPlan.collect_script_requests("smasher", 2)
	for path: String in ["res://scripts/characters/smasher_skill_config.gd",
			"res://scripts/characters/viper_skill_config.gd", "res://scripts/characters/commando_skill_config.gd"]:
		var found := false
		for request: Dictionary in requests:
			found = found or str(request.get("path", "")) == path
		_expect(found, "Entry script queue must include the skill text dependency: " + path)
	registry.ready = true
	completed = controller.prewarm_character_info_resources_step(null, Callable(registry, "get_instance"))
	_expect(completed and registry.overlay.calls == 1 and registry.overlay.entries.size() == 1,
		"Ready skill configs must preserve the real entry builder's deduplication and completion")
	BootScripts.active = previous_active


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
