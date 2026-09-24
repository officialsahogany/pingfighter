extends SceneTree

# 축성공/강신결/회선철수 첫 획득 1회 아이템 지급 씰 (사용자 결정 2026-09-14).
# 옛 Z19 규칙(전투 노드마다 1개)에 대한 반증: 두 번째 노드 인트로는 아무것도
# 주지 않아야 한다.

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkMugongItemGrantState := preload("res://scripts/characters/runtime_perk_stage_start_item_grant_state.gd")
const StageBallSpawnIntroFinishLifecycle := preload("res://scripts/core/stage_ball_spawn_intro_finish_lifecycle.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerCombatOwnerCheckpoint := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")

const MAPPINGS := [
	{"perk_id": "master", "perk_name": "축성공", "item_id": "wall", "item_name": "토벽패"},
	{"perk_id": "neural_helmet", "perk_name": "강신결", "item_id": "aipill", "item_name": "신령환"},
	{"perk_id": "reinforced_boomerang_gauntlet", "perk_name": "회선철수", "item_id": "boomerang", "item_name": "회선표"},
]

var _failures: Array[String] = []
var _perk_catalog: Object


class FakeOwner:
	extends RefCounted

	var current_stage: int
	var active_item_slots: Array

	func _init(stage_value: int, slots: Array = []) -> void:
		current_stage = stage_value
		active_item_slots = slots.duplicate(true)


class FakeHudState:
	extends RefCounted

	var selected_index := -1

	func set_selected_index(index: int) -> void:
		selected_index = index


class FakeRoundState:
	extends RefCounted

	var prepared := 0

	func prepare_serve_after_intro() -> void:
		prepared += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary

	func _init(source: Dictionary) -> void:
		instances = source

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


class FakeTowerFlow:
	extends RefCounted

	var run_id: String
	var node_id: String

	func _init(run_value: String, node_value: String) -> void:
		run_id = run_value
		node_id = node_value

	func get_run_id() -> String:
		return run_id

	func get_current_node_id() -> String:
		return node_id


class FakeIntro:
	extends RefCounted

	var active := true
	var overlay_active := true
	var serve_handoff_done := false
	var elapsed_sec := 1.0
	var owner_snapshot_calls := 0
	var serve_sync_calls := 0

	func _apply_owner_spawn_snapshot(_owner: Object, _target_pos: Vector2) -> void:
		owner_snapshot_calls += 1

	func _sync_serve_input(_registry: Object) -> void:
		serve_sync_calls += 1

	func _has_completed_serve_handoff() -> bool:
		return serve_handoff_done

	func is_overlay_active() -> bool:
		return active or overlay_active


class FakeIntroReset:
	extends RefCounted

	var calls := 0

	func reset_state(_intro: Object) -> void:
		calls += 1


func _init() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_perk_catalog = RuntimePerkCatalog.new()
	_verify_catalog_id_and_korean_name_contracts()
	_verify_acquisition_grants_once_through_production_apply_choice()
	_verify_level_up_and_target_level_path_do_not_regrant()
	_verify_next_battle_node_intro_grants_nothing()
	_verify_multi_owned_order_and_actual_inventory_capacity()
	_verify_full_inventory_defers_to_next_intro_then_once()
	_verify_missing_active_item_runtime_defers_to_next_intro()
	_verify_unmapped_perk_is_ignored()
	_verify_run_save_round_trip_blocks_resume_regrant()
	_verify_legacy_images_deliver_once_then_stop()
	_verify_checkpoint_field_contract_and_reset()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")

	if _failures.is_empty():
		print("runtime_perk_stage_start_item_grant_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog_id_and_korean_name_contracts() -> void:
	var item_catalog := ActiveItemCatalog.new()
	for contract: Dictionary in MAPPINGS:
		var perk_id: String = str(contract["perk_id"])
		var item_id: String = str(contract["item_id"])
		var perk_data: Dictionary = _perk_catalog.get_perk_data(perk_id)
		var item_data: Dictionary = item_catalog.build_item_by_name(item_id)
		_expect(str(perk_data.get("id", "")) == perk_id, "%s must be an actual runtime perk catalog id" % perk_id)
		_expect(
			str(perk_data.get("name", "")) == str(contract["perk_name"]),
			"%s must resolve to Korean catalog name %s" % [perk_id, str(contract["perk_name"])]
		)
		_expect(str(item_data.get("name", "")) == item_id, "%s must be an actual active item catalog id" % item_id)
		_expect(
			str(item_data.get("display_name", "")) == str(contract["item_name"]),
			"%s must resolve to Korean catalog name %s" % [item_id, str(contract["item_name"])]
		)
		_expect(
			RuntimePerkMugongItemGrantState.get_grant_item_id(perk_id) == item_id,
			"%s mapping must stay pinned to %s in the grant owner" % [perk_id, item_id]
		)


func _verify_acquisition_grants_once_through_production_apply_choice() -> void:
	for mapping: Dictionary in MAPPINGS:
		var perk_id: String = str(mapping["perk_id"])
		var item_id: String = str(mapping["item_id"])
		var fixture: Dictionary = _build_fixture({})
		var owner: FakeOwner = fixture["owner"]
		var runtime: Object = fixture["runtime"]
		_expect(_acquire(fixture, perk_id), "%s acquisition must traverse the production apply_choice level path" % perk_id)
		_expect(int(runtime.runtime_skill_levels.get(perk_id, 0)) == 1, "%s acquisition must commit Lv.1" % perk_id)
		_expect(
			_slot_item_ids(owner) == [item_id],
			"%s first acquisition should grant catalog item id %s immediately" % [perk_id, item_id]
		)
		_expect(int(fixture["hud_state"].selected_index) == 0, "actual active item runtime should select the granted slot")
		var snapshot: Dictionary = runtime.get_stage_start_item_grant_snapshot()
		var result: Dictionary = snapshot.get("last_result", {})
		_expect(str(result.get("trigger", "")) == "acquire", "acquisition grant should report the acquire trigger")
		_expect(str(result.get("perk_id", "")) == perk_id, "acquisition grant should report the acquired perk id")
		_expect(str(result.get("reason", "")) == "granted", "acquisition grant should report granted")
		_expect(result.get("granted_item_ids", []) == [item_id], "facade snapshot should expose the granted catalog id")
		_expect(snapshot.get("granted_perk_ids", []) == [perk_id], "ledger should record the perk exactly once")

		_finish_real_intro(fixture)
		_expect(
			_slot_item_ids(owner) == [item_id],
			"%s: the battle intro after acquisition must not grant a second %s" % [perk_id, item_id]
		)
		var intro_result: Dictionary = runtime.get_stage_start_item_grant_snapshot().get("last_result", {})
		_expect(str(intro_result.get("trigger", "")) == "stage_intro", "intro reconcile should report the stage_intro trigger")
		_expect(str(intro_result.get("reason", "")) == "already_granted", "intro after a delivered acquisition should report already_granted")
		_expect(int(fixture["round_state"].prepared) == 1, "real intro finish should still prepare serve before flushing perks")


func _verify_level_up_and_target_level_path_do_not_regrant() -> void:
	var fixture: Dictionary = _build_fixture({})
	var owner: FakeOwner = fixture["owner"]
	_expect(_acquire(fixture, "master"), "Lv.1 acquisition must be accepted")
	_expect(_acquire(fixture, "master"), "Lv.2 level-up must be accepted")
	_expect(_acquire(fixture, "master"), "Lv.3 level-up must be accepted")
	_expect(int(fixture["runtime"].runtime_skill_levels.get("master", 0)) == 3, "three acquisitions should reach Lv.3")
	_expect(_slot_item_ids(owner) == ["wall"], "level-ups after the first acquisition must not grant more walls")

	var target_fixture: Dictionary = _build_fixture({})
	var target_runtime: Object = target_fixture["runtime"]
	var choice: Dictionary = _perk_catalog.get_perk_data("neural_helmet")
	_expect(
		bool(target_runtime.apply_choice_at_target_level(choice, 2, target_fixture["owner"], target_fixture["registry"])),
		"target-level acquisition path must be accepted"
	)
	_expect(int(target_runtime.runtime_skill_levels.get("neural_helmet", 0)) == 2, "target-level path should commit Lv.2 directly")
	_expect(
		_slot_item_ids(target_fixture["owner"]) == ["aipill"],
		"target-level acquisition path must also deliver the first-acquisition item exactly once"
	)


func _verify_next_battle_node_intro_grants_nothing() -> void:
	var fixture: Dictionary = _build_fixture({}, 1)
	var owner: FakeOwner = fixture["owner"]
	var registry: FakeRegistry = fixture["registry"]
	var flow := FakeTowerFlow.new("tower-entry-run", "floor01-combat-a")
	registry.instances["tower_ascent_flow_owner"] = flow
	_expect(_acquire(fixture, "master"), "Tower acquisition must be accepted")
	_expect(_slot_item_ids(owner) == ["wall"], "Tower acquisition should grant one wall")

	var same_node: Dictionary = _call_facade(fixture)
	_expect(str(same_node.get("reason", "")) == "already_granted", "same-node rally restart must report already_granted")
	flow.node_id = "floor02-combat-b"
	var next_node: Dictionary = _call_facade(fixture)
	_expect(str(next_node.get("reason", "")) == "already_granted", "the next Tower combat node must not reopen a grant (old per-node rule is gone)")
	owner.current_stage = 2
	flow.node_id = "floor03-combat-c"
	var next_stage: Dictionary = _call_facade(fixture)
	_expect(str(next_stage.get("reason", "")) == "already_granted", "a new stage number must not reopen a grant either")
	_expect(_slot_item_ids(owner) == ["wall"], "three later battle entries must leave the single wall untouched")

	var unowned: Dictionary = _call_facade(_build_fixture({}))
	_expect(bool(unowned.get("processed", false)), "an unowned intro should still run the reconcile")
	_expect(str(unowned.get("reason", "")) == "no_owned_mugong", "unowned intro should report no_owned_mugong")


func _verify_multi_owned_order_and_actual_inventory_capacity() -> void:
	var fixture: Dictionary = _build_fixture({})
	for mapping: Dictionary in MAPPINGS:
		_expect(_acquire(fixture, str(mapping["perk_id"])), "%s acquisition must be accepted" % str(mapping["perk_id"]))
	var expected_ids := ["wall", "aipill", "boomerang"]
	_expect(_slot_item_ids(fixture["owner"]) == expected_ids, "sequential acquisitions should fill the three base slots in acquisition order")
	var intro: Dictionary = _call_facade(fixture)
	_expect(intro.get("owned_perk_ids", []) == ["master", "neural_helmet", "reinforced_boomerang_gauntlet"], "intro should see all three owned")
	_expect((intro.get("pending_perk_ids", []) as Array).is_empty(), "intro should have nothing pending once all three were delivered")
	_expect(_slot_item_ids(fixture["owner"]) == expected_ids, "intro must not add a fourth item")

	var pre_owned: Dictionary = _build_fixture({
		"master": 1,
		"neural_helmet": 1,
		"reinforced_boomerang_gauntlet": 1,
	})
	var pre_owned_result: Dictionary = _call_facade(pre_owned)
	_expect(pre_owned_result.get("granted_item_ids", []) == expected_ids, "pending owned mugong should be delivered in stable mapping order at the intro")
	_expect(_slot_item_ids(pre_owned["owner"]) == expected_ids, "deferred delivery should reach the actual inventory")
	_expect(str(_call_facade(pre_owned).get("reason", "")) == "already_granted", "deferred delivery must also be once-only")


func _verify_full_inventory_defers_to_next_intro_then_once() -> void:
	var full_slots: Array = [
		{"name": "gauge_charge", "effect": "gauge_charge"},
		{"name": "life_elixir", "effect": "life_elixir"},
		{"name": "wall", "effect": "wall"},
	]
	var fixture: Dictionary = _build_fixture({}, 1, full_slots)
	var owner: FakeOwner = fixture["owner"]
	var runtime: Object = fixture["runtime"]
	_expect(_acquire(fixture, "master"), "acquisition with a full inventory must still be accepted as a perk")
	var rejected: Dictionary = runtime.get_stage_start_item_grant_snapshot().get("last_result", {})
	var skipped: Array = rejected.get("skipped_grants", [])
	_expect(str(rejected.get("reason", "")) == "grant_rejected", "full inventory should report a rejected grant")
	_expect(owner.active_item_slots.size() == 3, "full inventory must remain unchanged when overflow is false")
	_expect(skipped.size() == 1, "full inventory should expose one skipped mapping")
	if skipped.size() == 1 and skipped[0] is Dictionary:
		var skip: Dictionary = skipped[0]
		_expect(str(skip.get("perk_id", "")) == "master", "skip result should retain the owning mugong id")
		_expect(str(skip.get("item_id", "")) == "wall", "skip result should retain the rejected item id")
		_expect(str(skip.get("reason", "")) == "inventory_full_or_grant_rejected", "skip result should expose the inventory rejection reason")
	_expect((runtime.get_stage_start_item_grant_snapshot().get("granted_perk_ids", []) as Array).is_empty(), "a rejected grant must not enter the ledger")

	var still_full: Dictionary = _call_facade(fixture)
	_expect(str(still_full.get("reason", "")) == "grant_rejected", "intro with a still-full inventory should retry and be rejected again")
	_expect(owner.active_item_slots.size() == 3, "still-full retry must not overflow")

	owner.active_item_slots.pop_back()
	var retried: Dictionary = _call_facade(fixture)
	_expect(retried.get("granted_item_ids", []) == ["wall"], "the first intro with room must deliver the deferred wall")
	_expect(_slot_item_ids(owner) == ["gauge_charge", "life_elixir", "wall"], "deferred wall should land in the freed slot")
	_expect(str(_call_facade(fixture).get("reason", "")) == "already_granted", "the deferred delivery must be once-only afterwards")
	_expect(owner.active_item_slots.size() == 3, "no further intro may add another wall")


func _verify_missing_active_item_runtime_defers_to_next_intro() -> void:
	var fixture: Dictionary = _build_fixture({})
	var registry: FakeRegistry = fixture["registry"]
	var runtime: Object = fixture["runtime"]
	var active_item_runtime: Object = registry.instances["active_item_runtime"]
	registry.instances.erase("active_item_runtime")
	_expect(_acquire(fixture, "reinforced_boomerang_gauntlet"), "acquisition without an active item runtime must still be accepted as a perk")
	var unavailable: Dictionary = runtime.get_stage_start_item_grant_snapshot().get("last_result", {})
	_expect(str(unavailable.get("reason", "")) == "active_item_runtime_unavailable", "missing runtime should report active_item_runtime_unavailable")
	_expect(fixture["owner"].active_item_slots.is_empty(), "missing runtime must not grant")
	registry.instances["active_item_runtime"] = active_item_runtime
	var delivered: Dictionary = _call_facade(fixture)
	_expect(delivered.get("granted_item_ids", []) == ["boomerang"], "the next intro with a runtime must deliver the deferred boomerang")
	_expect(str(_call_facade(fixture).get("reason", "")) == "already_granted", "deferred boomerang must be once-only")


func _verify_unmapped_perk_is_ignored() -> void:
	var fixture: Dictionary = _build_fixture({})
	var runtime: Object = fixture["runtime"]
	_expect(_acquire(fixture, "gold_digger"), "an unrelated mugong acquisition must be accepted")
	_expect(fixture["owner"].active_item_slots.is_empty(), "an unrelated mugong must not grant any item")
	_expect(runtime.get_stage_start_item_grant_snapshot().get("last_result", {}).is_empty(), "an unrelated mugong must not touch the grant ledger result")
	_expect(not RuntimePerkMugongItemGrantState.is_mapped_perk("gold_digger"), "gold_digger must not be a mapped grant perk")


func _verify_run_save_round_trip_blocks_resume_regrant() -> void:
	var fixture: Dictionary = _build_fixture({})
	_expect(_acquire(fixture, "master"), "acquisition before save must be accepted")
	var save: Dictionary = fixture["runtime"].build_unlock_save_snapshot()
	var grants_value: Variant = save.get("mugong_item_grants", null)
	_expect(grants_value is Dictionary, "unlock save snapshot must carry the mugong item grant ledger")
	if grants_value is Dictionary:
		_expect((grants_value as Dictionary).get("granted_perk_ids", []) == ["master"], "saved ledger should list the delivered perk")
		_expect(int((grants_value as Dictionary).get("version", 0)) == RuntimePerkMugongItemGrantState.SAVE_VERSION, "saved ledger should be versioned")

	var resumed: Dictionary = _build_fixture({})
	var restore_result: Dictionary = resumed["runtime"].apply_unlock_save_snapshot(save)
	_expect(bool(restore_result.get("restored", false)), "unlock save must restore")
	_expect(int(resumed["runtime"].runtime_skill_levels.get("master", 0)) == 1, "restore should bring the perk back")
	_expect(resumed["runtime"].get_stage_start_item_grant_snapshot().get("granted_perk_ids", []) == ["master"], "restore should bring the ledger back")
	var resumed_intro: Dictionary = _call_facade(resumed)
	_expect(str(resumed_intro.get("reason", "")) == "already_granted", "resuming a run must not re-grant a delivered mugong item")
	_expect(resumed["owner"].active_item_slots.is_empty(), "resume intro must leave the inventory untouched")

	# Counterfactual: the same save without the ledger would be re-granted.
	var stripped: Dictionary = save.duplicate(true)
	stripped.erase("mugong_item_grants")
	var stripped_fixture: Dictionary = _build_fixture({})
	_expect(bool(stripped_fixture["runtime"].apply_unlock_save_snapshot(stripped).get("restored", false)), "ledger-less save must still restore")
	_expect(_call_facade(stripped_fixture).get("granted_item_ids", []) == ["wall"], "without the saved ledger the resume intro would deliver again (proves the ledger is what blocks it)")


func _verify_legacy_images_deliver_once_then_stop() -> void:
	var legacy_save: Dictionary = _build_fixture({"master": 1})
	var legacy_result: Dictionary = legacy_save["runtime"].apply_unlock_save_snapshot({
		"version": 3,
		"runtime_skill_levels": {"master": 1, "neural_helmet": 1},
	})
	_expect(bool(legacy_result.get("restored", false)), "legacy version-3 save without a ledger must restore")
	_expect((legacy_save["runtime"].get_stage_start_item_grant_snapshot().get("granted_perk_ids", []) as Array).is_empty(), "legacy save restores an empty ledger")
	var first_intro: Dictionary = _call_facade(legacy_save)
	_expect(first_intro.get("granted_item_ids", []) == ["wall", "aipill"], "legacy save delivers each owned mugong item once at the next intro")
	_expect(str(_call_facade(legacy_save).get("reason", "")) == "already_granted", "legacy save delivery is once-only afterwards")

	var legacy_checkpoint: Dictionary = _build_fixture({"master": 1})
	var runtime: Object = legacy_checkpoint["runtime"]
	var grant_state: Object = runtime.get("_stage_start_item_grant_state")
	var ledger: Dictionary = grant_state.get("_processed_entries")
	ledger["stage:1"] = {"entry_key": "stage:1", "entry_kind": "stage", "stage": 1}
	ledger["tower:8:old-run:14:floor01-combat"] = {"entry_key": "tower:8:old-run:14:floor01-combat", "entry_kind": "tower", "stage": 1}
	var migrated: Dictionary = _call_facade(legacy_checkpoint)
	_expect(migrated.get("granted_item_ids", []) == ["wall"], "legacy node-keyed checkpoint image delivers the owned mugong item once")
	_expect(runtime.get_stage_start_item_grant_snapshot().get("granted_perk_ids", []) == ["master"], "legacy node keys must be purged and replaced by the perk-id ledger")
	_expect((grant_state.get("_processed_entries") as Dictionary).keys() == ["master"], "legacy node keys must not linger in the checkpoint field")
	_expect(str(_call_facade(legacy_checkpoint).get("reason", "")) == "already_granted", "migrated legacy image is once-only afterwards")


func _verify_checkpoint_field_contract_and_reset() -> void:
	var schema_entry: String = str(TowerCombatOwnerCheckpoint.COMMON.get("runtime_perk_state._stage_start_item_grant_state", ""))
	_expect(schema_entry == "_processed_entries _last_result", "combat checkpoint v1 field list for the grant owner must stay unchanged")
	var fixture: Dictionary = _build_fixture({})
	var runtime: Object = fixture["runtime"]
	var grant_state: Object = runtime.get("_stage_start_item_grant_state")
	_expect(grant_state != null, "runtime perk state must still own the grant state under the checkpoint path")
	for field: String in schema_entry.split(" "):
		_expect(grant_state.get(field) is Dictionary, "checkpoint field %s must remain a Dictionary on the grant owner" % field)
	_expect(_acquire(fixture, "master"), "acquisition before checkpoint capture must be accepted")
	var captured: Dictionary = (grant_state.get("_processed_entries") as Dictionary).duplicate(true)
	_expect(captured.keys() == ["master"], "checkpoint field should carry the perk-id ledger")

	# Combat checkpoint restore path: clear + merge into the live dictionary.
	var restored_fixture: Dictionary = _build_fixture({"master": 1})
	var restored_state: Object = restored_fixture["runtime"].get("_stage_start_item_grant_state")
	var live_ledger: Dictionary = restored_state.get("_processed_entries")
	live_ledger.clear()
	live_ledger.merge(captured)
	_expect(str(_call_facade(restored_fixture).get("reason", "")) == "already_granted", "a restored combat checkpoint ledger must block re-delivery")
	_expect(restored_fixture["owner"].active_item_slots.is_empty(), "restored combat checkpoint must not grant again")

	runtime.reset()
	_expect((runtime.get_stage_start_item_grant_snapshot().get("granted_perk_ids", []) as Array).is_empty(), "full runtime reset should clear the ledger for a new run")
	runtime.runtime_skill_levels["master"] = 1
	var after_reset: Dictionary = _call_facade(fixture)
	_expect(after_reset.get("granted_item_ids", []) == ["wall"], "a new run may deliver the mugong item again")
	_expect(_slot_item_ids(fixture["owner"]) == ["wall", "wall"], "reset ledger clear should allow the new-run delivery to reach the inventory")


func _build_fixture(levels: Dictionary, stage: int = 1, slots: Array = []) -> Dictionary:
	var runtime: Object = RuntimePerkState.new()
	runtime.runtime_skill_levels = levels.duplicate(true)
	var active_item_runtime: Object = ActiveItemRuntime.new()
	var owner := FakeOwner.new(stage, slots)
	var hud_state := FakeHudState.new()
	var round_state := FakeRoundState.new()
	var registry := FakeRegistry.new({})
	registry.instances = {
		"runtime_perk_state": runtime,
		"runtime_perk_catalog": _perk_catalog,
		"active_item_runtime": active_item_runtime,
		"active_item_hud_state": hud_state,
		"round_flow_state": round_state,
	}
	return {
		"runtime": runtime,
		"active_item_runtime": active_item_runtime,
		"owner": owner,
		"registry": registry,
		"hud_state": hud_state,
		"round_state": round_state,
	}


func _acquire(fixture: Dictionary, perk_id: String) -> bool:
	var choice: Dictionary = _perk_catalog.get_perk_data(perk_id)
	if choice.is_empty():
		return false
	return bool(fixture["runtime"].apply_choice(choice, fixture["owner"], fixture["registry"]))


func _finish_real_intro(fixture: Dictionary) -> void:
	var intro := FakeIntro.new()
	var intro_reset := FakeIntroReset.new()
	StageBallSpawnIntroFinishLifecycle.new().finish_intro(
		intro,
		fixture["owner"],
		fixture["registry"],
		Vector2(200.0, 300.0),
		intro_reset
	)
	_expect(not intro.active and not intro.overlay_active, "real intro finish should close the overlay")
	_expect(intro.owner_snapshot_calls == 1, "real intro finish should apply the spawn snapshot")
	_expect(intro.serve_sync_calls == 1, "real intro finish should synchronize serve input")
	_expect(intro_reset.calls == 1, "real intro finish should run reset lifecycle")


func _call_facade(fixture: Dictionary) -> Dictionary:
	var runtime: Object = fixture["runtime"]
	var result: Dictionary = runtime.on_ball_spawn_intro_finished(
		fixture["owner"],
		fixture["registry"]
	)
	var stage_result: Variant = result.get("stage_start_item_grant", {})
	return stage_result if stage_result is Dictionary else {}


func _slot_item_ids(owner: FakeOwner) -> Array[String]:
	var ids: Array[String] = []
	for slot_value: Variant in owner.active_item_slots:
		if slot_value is Dictionary:
			ids.append(str((slot_value as Dictionary).get("name", "")))
	return ids


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
