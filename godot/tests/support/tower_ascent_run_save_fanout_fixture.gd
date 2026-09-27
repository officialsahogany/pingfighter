extends RefCounted

const Shop := preload("res://tests/tower_ascent_shop_node_smoke.gd")
const Training := preload("res://tests/tower_ascent_training_node_smoke.gd")
const Spring := preload("res://tests/tower_ascent_guardian_spring_node_smoke.gd")
const Rest := preload("res://tests/tower_ascent_rest_node_smoke.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimeCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ActiveItems := preload("res://scripts/items/active_item_runtime.gd")
const CodexStore := preload("res://scripts/lingpet/guardian_codex_store.gd")
const UnlockFilter := preload("res://scripts/tower_ascent/tower_ascent_unlock_filter.gd")


class Owner:
	extends Node2D
	var values: Dictionary = {}
	func copy_fields(prototype: Object) -> void:
		for property: Dictionary in prototype.get_property_list():
			if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var value: Variant = prototype.get(property.name)
				values[str(property.name)] = value.duplicate(true) if value is Array or value is Dictionary else value
	func _get_property_list() -> Array[Dictionary]:
		var properties: Array[Dictionary] = []
		for key: String in values:
			properties.append({"name": key, "type": typeof(values[key]), "usage": PROPERTY_USAGE_DEFAULT})
		return properties
	func _get(property: StringName) -> Variant:
		return values.get(str(property))
	func _set(property: StringName, value: Variant) -> bool:
		if not values.has(str(property)): return false
		values[str(property)] = value
		return true
	func request_battle_redraw() -> void:
		values["redraw_requests"] = int(values.get("redraw_requests", 0)) + 1
	func set_tower_ascent_guardian_projection(sealed_guardians: Array, soul_summoning_owned: bool) -> void:
		values["tower_ascent_sealed_guardians"] = sealed_guardians.duplicate(true)
		values["tower_ascent_soul_summoning_owned"] = soul_summoning_owned


class Lingpet:
	extends Spring.FakeLingpetRuntime
	var pending_offer: Dictionary = {}
	func _publish_owner(owner: Object) -> void:
		if owner == null: return
		var companion := str(snapshot.get("state", "")) == "companion"
		for key in ["lingpet_id", "active_lingpet_id", "current_lingpet_id"]:
			owner.set(key, str(snapshot.get("pet_id", "")) if companion else "")
		for key in ["lingpet_state", "ringpet_state"]:
			owner.set(key, "companion" if companion else "none")
		for key in ["lingpet_slots", "ringpet_slots"]:
			owner.set(key, snapshot.get("lingpet_slots", []).duplicate(true))
		for key in ["lingpet_active_slot_index", "ringpet_active_slot_index"]:
			owner.set(key, 0 if companion else -1)
	func begin_tower_spring_overflow_compare(offer: Dictionary, _owner: Object = null, _registry: Object = null) -> bool:
		pending_offer = offer.duplicate(true)
		return not pending_offer.is_empty()
	func commit_tower_spring_overflow_replace(slot_index: int, offer: Dictionary, owner: Object = null, registry: Object = null) -> bool:
		if slot_index != 0 or offer != pending_offer: return false
		return grant_and_activate_tower_spring_guardian(str(offer.get("pet_id", "")), owner, registry)
	func record_tower_spring_guardian_purchase_discovery(pet_id: String, registry: Object) -> void:
		var flow: Object = registry.get_instance("tower_ascent_flow_owner")
		flow.record_guardian_identity_reveal(pet_id, registry)


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	func get_instance(key: String) -> Variant:
		return instances.get(key)
	func get_cached_instance(key: String) -> Variant:
		return instances.get(key)


class DefeatScoreboard:
	extends RefCounted
	func is_player_defeated() -> bool:
		return true


class ContinueScreen:
	extends RefCounted
	var continuation: Callable
	var consumption: Callable
	func show_with_consume(_owner: Object, _registry: Object, next: Callable, consume: Callable) -> bool:
		continuation = next
		consumption = consume
		return true
	func confirm() -> void:
		consumption.call()
		continuation.call()
		continuation = Callable()
		consumption = Callable()


class RouteServe:
	extends "res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
	func begin(owner: Object, registry: Object, wind_model: Variant = {}, stall_target_picker: Callable = Callable()) -> Dictionary:
		# Use the existing deterministic route-flight fixture, while keeping a
		# real Node as the save source. Battle physics is outside this seal.
		var result := super.begin(null, registry, wind_model, stall_target_picker)
		_owner = owner
		return result


class LateQuestionPool:
	extends "res://tests/support/tower_scripted_event_test_fixture.gd".RoutedQuestionPool
	func _as_scripted(resolution: Dictionary) -> Dictionary:
		# Preserve the real pool's serialized state; only its test-facing
		# presentation is mapped to the shared test descriptor on this late node.
		if not resolution.is_empty():
			resolution["event_id"] = "taiji_elder"
			resolution["modal_kind"] = "scripted_event"
		return resolution


class Flow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
	var snapshot_exports := 0
	var sites: Array[String] = []
	var drop_site := ""
	var reverse := ""
	func _init() -> void:
		_route_serve_runtime = RouteServe.new()
	func export_snapshot(sync_phases: bool = true, combat_graph: Dictionary = {}) -> Dictionary:
		snapshot_exports += 1
		return super.export_snapshot(sync_phases, combat_graph)
	func _request_run_autosave(changed: bool, result: Dictionary, source: Node = null) -> void:
		var stack := get_stack()
		var site := str(stack[1].get("function", "")) if stack.size() > 1 else ""
		if changed and bool(result.get("accepted", false)):
			sites.append(site)
		if site == drop_site and not drop_site.is_empty(): return
		if reverse == "effect" and site == "_begin_event_combat_victory_scoped" and changed:
			# Keep the victory receipt but deliberately erase both granted effects.
			_run_state.set("_gold", int(_run_state.export_economy().gold) - 17)
			_run_state.set("_muhon", int(_run_state.export_economy().muhon) - 3)
		if reverse == "ember_effect" and site == "_execute_shop_purchase" and str(result.get("purchase", {}).get("kind", "")) == "ember":
			_run_state.ember_current -= 1
		if reverse == "floor_effect" and site == "_complete_map_transition_scoped" and changed:
			# Retain floor-grant history while removing the actual healing.
			_run_state.ember_current = maxi(0, _run_state.ember_current - 1)
		if reverse == "empty" and _phase in [PHASE_COMBAT, PHASE_ROUTE_AIM] and is_instance_valid(_active_owner):
			var service: Node = (_active_owner as Node).get_tree().root.get_node("TowerRunSaveCoordinator")
			var path: String = service.get_save_path()
			assert(path.is_absolute_path() and path.contains("tower_s3_"))
			# Same deliberately broken empty-file policy as S2, on a private slot.
			var empty_file := FileAccess.open(path, FileAccess.WRITE)
			empty_file.close()
		if reverse == "applied_only" and not bool(result.get("applied", false)): return
		if reverse == "nested" and changed and bool(result.get("accepted", false)):
			# Broken inner publication: the real outer scope will publish again.
			RunSaveTrigger.after_action(self, changed, result, source)
		super._request_run_autosave(changed, result, source)
	func execute_node_action(action_id: String, requested_resolution_id: String = "") -> Dictionary:
		var result := super.execute_node_action(action_id, requested_resolution_id)
		if reverse == "rejected" and not bool(result.get("accepted", false)):
			RunSaveTrigger.after_action(self, true, {"accepted": true})
		return result


static func owner() -> Owner:
	var value := Owner.new()
	for prototype: Object in [Shop.FakeOwner.new(), Training.FakeOwner.new(), Spring.FakeOwner.new(), Rest.FakeOwner.new()]:
		value.copy_fields(prototype)
	value.values["current_stage"] = 1
	value.values["selected_character_type"] = "smasher"
	return value


static func registry(private_root: String) -> Registry:
	var value := Registry.new()
	var codex := CodexStore.new()
	codex.set_save_path(private_root.path_join("codex.cfg"))
	value.instances = {
		"runtime_perk_state": RuntimeState.new(),
		"runtime_perk_catalog": RuntimeCatalog.new(),
		"smasher_skill_config": SkillConfig.new(),
		"active_item_runtime": ActiveItems.new(),
		"active_item_hud_state": Rest.FakeActiveItemHudState.new(),
		"lingpet_egg_runtime": Lingpet.new(),
		"guardian_codex_store": codex,
		UnlockFilter.STORE_KEY: Shop.FakeUnlockStore.new(),
	}
	return value


static func install_guard_reverse(flow: Object) -> int:
	# Mutate the actual helper in memory. The test redirects the autoload's
	# endpoint before this can run, including this deliberately broken guard.
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_run_save_trigger.gd").replace(
		"if tree.current_scene != source:", "if false: # S3 counterproof: missing current-scene guard"
	)
	var error := script.reload()
	if error == OK: flow.set("_run_save_trigger", script.new())
	return error
