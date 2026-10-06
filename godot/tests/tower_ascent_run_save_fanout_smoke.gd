extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_ascent_run_save_fanout_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const PerkFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

var _checks := 0
var _failures: Array[String] = []
var _points: Array[String] = []
var _private_root := ""
var _serial := 0
var _service: Node
var _live_before: Array = []
var _seeds: Dictionary = {}
var _drop_site := ""
var _reverse := ""
var _measurements: Array[Dictionary] = []


func _initialize() -> void:
	_private_root = OS.get_cache_dir().path_join("tower_s3_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_expect(DirAccess.make_dir_recursive_absolute(_private_root) == OK, "private directory created")
	_live_before = _live_signature()
	_drop_site = OS.get_environment("S3_DROP_SITE")
	_reverse = OS.get_environment("S3_REVERSE")
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	# 재클리어 선택(하산/더 오른다)·신선계 길을 시험한다: 신선계 깃발(기본 꺼짐, 2026-10-07)을 켠다.
	Flags.debug_set_immortal_realm_enabled(true)
	PerkFlags.debug_set_enabled(true)
	_service = root.get_node("TowerRunSaveCoordinator")
	_expect(_service.set_save_path(_path("initial")), "redirect autoload before any live fixture action")
	_verify_color_wire()
	var suites := {
		"routes": _verify_routes, "new_map": _verify_new_map, "shop": _verify_shop,
		"training": _verify_training, "rest": _verify_rest, "spring": _verify_spring,
		"spring_browse": _verify_spring_browse, "spring_ritual": _verify_spring_ritual,
		"swaps": _verify_chosik_swaps, "taiji_monk": _verify_taiji_and_monk,
		"event": _verify_scripted_event, "combat_event": _verify_event_combat,
		"endings": _verify_endings, "ending_choices": _verify_ending_choices,
		"isolation": _verify_noop_and_isolation,
	}
	var only := OS.get_environment("S3_ONLY")
	_expect(only.is_empty() or suites.has(only), "selected suite exists")
	for suite: String in suites:
		if only.is_empty() or only == suite: (suites[suite] as Callable).call()
	# S11 entry coroutines resume on process_frame after this synchronous fanout
	# driver has polled its workers; release them before leak-checked tree exit.
	await process_frame
	await process_frame
	_expect(not _points.is_empty(), "at least one production point executed")
	_expect(_live_signature() == _live_before, "real user primary backup and tombstone unchanged")
	Flags.debug_clear_vertical_slice_override()
	Flags.debug_clear_immortal_realm_override()
	PerkFlags.debug_set_enabled(false)
	print("S3_CHECKS assertions=%d failures=%s points=%s reverse=%s drop_site=%s private_root=%s performance_accepted=false" %
		[_checks, _failures, _points, _reverse, _drop_site, _private_root])
	if _failures.is_empty(): print("tower_ascent_run_save_fanout_smoke: ok")
	else:
		for failure in _failures: push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _path(label: String) -> String:
	_serial += 1
	return _private_root.path_join("%s_%d.cfg" % [label, _serial])


func _verify_color_wire() -> void:
	const Guard := preload("res://scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd")
	const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
	var colors: Array[Color] = [Color(0.125, 0.25, 1.5, 0.75)]
	var wire := var_to_bytes(colors)
	_expect(Guard.new().inspect(wire).ok, "typed Color array admitted without object types")
	_expect(var_to_bytes(bytes_to_var(wire)) == wire, "Color wire lossless")
	var scalar := var_to_bytes(colors[0])
	for count in range(scalar.size()):
		_expect(not Guard.new().inspect(scalar.slice(0, count)).ok, "truncated Color rejected before decode")
	var invalid_flags := scalar.duplicate()
	invalid_flags.encode_u32(0, TYPE_COLOR | (1 << 16))
	_expect(not Guard.new().inspect(invalid_flags).ok, "Color cannot claim double-precision flag")
	_expect(not Codec._safe_value(Color(NAN, 0.0, 0.0, 1.0), 0, [0, 0]), "nonfinite Color rejected")


func _seed(kind: String, owner: Object, registry: Object) -> int:
	if not _seeds.has(kind):
		_seeds[kind] = (
			Arrival.find_initial_question_route_seed("taiji_elder" if kind == "scripted_event" else kind, "", owner, registry)
			if kind in ["rest", "taiji_elder", "scripted_event"]
			else Arrival.find_initial_route_seed(kind)
		)
	return int(_seeds[kind])


func _fresh(kind: String, arrive: bool = true, history_pairs: int = 0) -> Dictionary:
	_wait()
	current_scene = null
	var owner := Fixture.owner()
	root.add_child(owner)
	var registry := Fixture.registry(_private_root)
	var flow := Fixture.Flow.new()
	flow.set_record_store_path_for_tests(_path("records"))
	if kind == "scripted_event":
		EventFixture.install_pool(flow)
		flow.set("_scripted_event_catalog", EventFixture.catalog())
		flow.set("_scripted_event_node", EventFixture.node())
	registry.instances["tower_ascent_flow_owner"] = flow
	var map_seed := _seed(kind, owner, registry)
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "s3-%s-%d" % [kind, _serial], "map_seed": map_seed, "registry": registry,
		"run_state": {"gold": 100000, "muhon": 100000, "chance_gems": 3},
	}), "production begin " + kind)
	if kind == "taiji_elder":
		registry.instances.runtime_perk_state.runtime_skill_levels = {"item_luck": 2, "dash_acceleration": 3}
	if arrive:
		var question := kind in ["rest", "taiji_elder", "scripted_event"]
		_expect(Arrival.advance_to_node_modal(flow, "question" if question else kind, owner, kind),
			"production arrival " + kind)
	var run_state: Object = flow.get("_run_state")
	for _entry in range(history_pairs):
		run_state.apply_ember_delta(-1, "round_lost")
		run_state.apply_ember_delta(1, "route_pickup")
	flow.drop_site = _drop_site
	flow.reverse = _reverse
	var bundle := {"flow": flow, "owner": owner, "registry": registry, "kind": kind}
	return bundle


func _bind(bundle: Dictionary, prime: bool = true) -> void:
	_wait()
	_expect(_service.set_save_path(_path(str(bundle.kind))), "private autoload endpoint")
	current_scene = bundle.owner
	bundle.flow.set("_active_owner", bundle.owner)
	bundle.flow.set("_active_registry", bundle.registry)
	if prime:
		var snapshot: Dictionary = bundle.flow.export_persistable_snapshot()
		_expect(not snapshot.is_empty(), "nonempty prime " + str(bundle.kind))
		if not snapshot.is_empty():
			_service.request_snapshot(snapshot, root.get_node("GameSelectionState").get_selection(), bundle.owner)
			_wait()


func _perform(label: String, bundle: Dictionary, action: Callable, requests: int = 1, exports: int = 1) -> Variant:
	var flow: Object = bundle.flow
	_wait()
	var before := _signature()
	var accepted_before: int = int(_service.get_status().accepted_requests)
	flow.snapshot_exports = 0
	flow.sites.clear()
	var started := Time.get_ticks_usec()
	var result: Variant = action.call()
	var elapsed := Time.get_ticks_usec() - started
	var count: int = flow.snapshot_exports
	var accepted: int = int(_service.get_status().accepted_requests) - accepted_before
	_expect(count == exports, "%s snapshot exports expected=%d actual=%d" % [label, exports, count])
	_expect(accepted == requests, "%s requests expected=%d actual=%d" % [label, requests, accepted])
	var expected: Dictionary = flow.export_persistable_snapshot() if requests > 0 else {}
	_wait()
	if requests > 0:
		var loaded := _read()
		_expect(bool(loaded.get("found", false)), label + " disk file exists")
		if bool(loaded.get("found", false)):
			_expect(var_to_bytes(loaded.snapshot) == var_to_bytes(expected), label + " complete post-action payload on disk")
			_expect(int(loaded.generation) == int(before[2]) + 1, label + " one durable generation")
	else:
		_expect(_signature() == before, label + " bytes generation mtime unchanged")
	_points.append(label)
	_measurements.append({"point": label, "usec": elapsed, "exports": count, "payload": var_to_bytes(expected).size()})
	print("S3_POINT %s snapshots=%d requests=%d action_usec=%d sites=%s" % [label, count, accepted, elapsed, flow.sites])
	return result


func _noop(label: String, bundle: Dictionary, action: Callable, exports: int = 0) -> Variant:
	return _perform(label, bundle, action, 0, exports)


func _discard_action(label: String, bundle: Dictionary, action: Callable) -> void:
	_wait()
	var flow: Object = bundle.flow
	var before: int = _service.get_status().accepted_requests
	flow.snapshot_exports = 0
	action.call()
	_expect(flow.snapshot_exports == 0, label + " emits no snapshot")
	_expect(int(_service.get_status().accepted_requests) == before + 1, label + " admits one delete")
	_expect(flow.export_persistable_snapshot().is_empty(), label + " cannot persist settlement")
	_wait()
	_expect(not bool(_read().get("found", false)), label + " tombstone hides previous boundary")
	_points.append(label)
	print("S3_POINT %s snapshots=0 delete_requests=1 ended_run=true" % label)


func _wait() -> void:
	if _service == null: return
	var deadline := Time.get_ticks_msec() + 15000
	while _service.get_active_count() > 0 or _service.get_pending_count() > 0:
		_service.poll()
		var last: Dictionary = _service.get_status().get("last_result", {}).get("status", {})
		if _service.get_active_count() == 0 and last.has("ok") and not bool(last.ok):
			_expect(false, "worker failed: " + str(last.get("reason", "")))
			_diagnose_data(_service.get("_pending").get("snapshot", {}), "snapshot")
			# Failed private jobs have no live worker. Discard only this test's
			# retry slot so the failure can terminate instead of masking later errors.
			_service.get("_pending").clear()
			break
		if Time.get_ticks_msec() >= deadline: break
		OS.delay_msec(1)
	_expect(_service.get_active_count() == 0 and _service.get_pending_count() == 0, "worker terminal before next action")


func _diagnose_data(value: Variant, path: String, depth: int = 0) -> void:
	const Guard := preload("res://scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd")
	if typeof(value) not in Guard.DATA_TYPES or depth > Guard.MAX_DEPTH:
		print("S3_INVALID_DATA path=%s type=%s depth=%d" % [path, type_string(typeof(value)), depth])
		return
	if value is Dictionary:
		for key: Variant in value: _diagnose_data(value[key], path + "/" + str(key), depth + 1)
	elif value is Array:
		for index in range(value.size()): _diagnose_data(value[index], path + "/%d" % index, depth + 1)


func _read() -> Dictionary:
	var store := Store.new()
	_expect(_service.get_save_path().begins_with(_private_root + "/"), "reader endpoint private")
	store.set_save_path(_service.get_save_path())
	return store.load()


func _signature() -> Array:
	var path: String = _service.get_save_path()
	return [_digest(path), FileAccess.get_modified_time(path), _service.get_generation()]


func _live_signature() -> Array:
	var result: Array = []
	for suffix in ["", Store.BACKUP_SUFFIX, Store.TOMBSTONE_SUFFIX]:
		result.append(_digest(Store.SAVE_PATH + suffix))
	return result


func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"


func _close(bundle: Dictionary) -> void:
	_wait()
	bundle.flow.set("_active_owner", null)
	bundle.flow.call("_reset_runtime_state")
	bundle.registry.instances.clear()
	current_scene = null
	bundle.owner.free()
	bundle.clear()


func _action(bundle: Dictionary, prefix: String, operation: String = "") -> Dictionary:
	var model: Dictionary = bundle.flow.get_node_modal_view_model()
	for candidate: Dictionary in model.get("actions", []):
		if not str(candidate.get("id", "")).begins_with(prefix): continue
		if not operation.is_empty() and str(candidate.get("payload", {}).get("operation", "")) != operation: continue
		if bool(candidate.get("enabled", true)): return candidate
	_expect(false, "action available " + prefix + "/" + operation)
	return {}


func _verify_routes() -> void:
	var bundle := _fresh("shop", false)
	var flow: Object = bundle.flow
	_bind(bundle, false)
	var target := ""
	for target_id: String in flow.get_route_target_ids():
		if str(flow.call("_get_node", target_id).get("kind", "")) == "shop": target = target_id
	_expect(not target.is_empty(), "generated shop target")
	_perform("route_target", bundle, Callable(flow, "_resolve_route_target").bind(target))
	_noop("route_target_duplicate", bundle, Callable(flow, "_resolve_route_target").bind(target))
	# Finish creating prewarm before the arrival action; this is not an autosave.
	for _step in range(1000):
		if flow.is_node_modal_render_context_ready(): break
		flow.prewarm_node_modal_render_modules_step()
	_perform("node_arrival_floor", bundle, Callable(flow, "_complete_map_transition"))
	_noop("node_arrival_duplicate", bundle, Callable(flow, "_complete_map_transition"))
	var snapshot := _read().get("snapshot", {}) as Dictionary
	var economy: Dictionary = flow.get("_run_state").export_economy()
	var restored := Fixture.Flow.new()
	restored.set_record_store_path_for_tests(_path("restored_records"))
	_expect(restored.restore_snapshot(snapshot, Callable(), bundle.owner, bundle.registry), "arrived node restores")
	_expect(restored.get("_run_state").export_economy() == economy, "floor grant persists once across restore")
	_expect(restored.get_generated_shop_inventory() == flow.get_generated_shop_inventory(), "arrival offers do not reroll")
	restored.call("_reset_runtime_state")
	_close(bundle)


func _verify_shop() -> void:
	var bundle := _fresh("shop")
	_bind(bundle)
	var flow: Object = bundle.flow
	var purchase := _action(bundle, "shop_purchase:")
	var stock_id := str(purchase.get("id", ""))
	var gold_before: int = int(flow.get("_run_state").export_economy().gold)
	var result: Dictionary = _perform("shop_purchase", bundle, Callable(flow, "execute_node_action").bind(stock_id, "s3:purchase"))
	_expect(bool(result.get("accepted", false)) and result.has("purchase"), "purchase actually committed")
	if result.has("purchase"):
		_expect(int(flow.get("_run_state").export_economy().gold) == gold_before - int(result.purchase.price), "purchase gold charged once")
	_noop("shop_sold_out", bundle, Callable(flow, "execute_node_action").bind(stock_id, "s3:purchase"))
	var slots: Array = bundle.owner.get("active_item_slots")
	if not slots.is_empty():
		var sold_item: Dictionary = slots[0].duplicate(true)
		_perform("shop_sale", bundle, Callable(flow, "execute_node_action").bind("shop_sell:0", "s3:sale"))
		var snapshot: Dictionary = _read().snapshot
		var after_sale: Dictionary = flow.get("_run_state").export_economy()
		_expect(flow.restore_snapshot(snapshot, Callable(), bundle.owner, bundle.registry), "sale snapshot restores")
		# Reacquiring the same item must not permit replay of the old sale receipt.
		bundle.owner.set("active_item_slots", [sold_item])
		_noop("shop_sale_restored_duplicate", bundle, Callable(flow, "_execute_shop_sale").bind(0, "s3:sale"))
		_expect(flow.get("_run_state").export_economy() == after_sale, "restored sale does not grant gold twice")
	else:
		_expect(false, "purchase created a sellable active slot")
	if Flags.is_ember_rules_enabled():
		flow.get("_run_state").apply_ember_delta(-1, "round_lost")
		flow.call("_refresh_shop_modal", "")
		var ember_before: int = flow.get("_run_state").get_ember()
		var inventory: Dictionary = flow.call("_get_shop_inventory_entry")
		var ember_stock := ""
		for stock: Dictionary in inventory.get("stock", []):
			if str(stock.get("kind", "")) == "ember" and not stock.get("sold", false): ember_stock = str(stock.stock_id)
		_expect(not ember_stock.is_empty(), "Ember stock found by kind")
		_perform("shop_ember", bundle, Callable(flow, "execute_node_action").bind("shop_purchase:" + ember_stock, "s3:ember"))
		_expect(flow.get("_run_state").get_ember() == ember_before + 1, "shop grants one actual Ember")
		var ember_snapshot: Dictionary = _read().snapshot
		_expect(flow.restore_snapshot(ember_snapshot, Callable(), bundle.owner, bundle.registry), "shop Ember restores")
		_noop("shop_ember_duplicate", bundle, Callable(flow, "execute_node_action").bind("shop_purchase:" + ember_stock, "s3:ember"))
		_expect(flow.get("_run_state").get_ember() == ember_before + 1, "restored shop Ember effect remains exactly once")
	# A second live stock with a deliberately empty balance exercises rejection.
	var next_action := _action(bundle, "shop_purchase:")
	flow.get("_run_state").set("_gold", 0)
	_noop("shop_insufficient", bundle, Callable(flow, "execute_node_action").bind(str(next_action.get("id", "")), "s3:poor"))
	_close(bundle)


func _verify_training() -> void:
	var bundle := _fresh("training")
	_bind(bundle)
	var flow: Object = bundle.flow
	var action := _action(bundle, "training_")
	var roll_before: int = flow.get_training_timing_roll_count_for_tests()
	_perform("training_timing_start", bundle, Callable(flow, "_begin_training_timing_action").bind(action, "s3:timing"))
	_expect(flow.get_training_timing_roll_count_for_tests() > roll_before, "target sample consumed")
	var started_roll: int = flow.get_training_timing_roll_count_for_tests()
	_perform("training_timing_cancel", bundle, Callable(flow, "_cancel_training_timing"))
	_expect(flow.get_training_timing_roll_count_for_tests() == started_roll, "cancel does not rewind target sample")
	_noop("training_cancel_duplicate", bundle, Callable(flow, "_cancel_training_timing"))
	_perform("training_purchase", bundle, Callable(flow, "execute_node_action").bind(str(action.id), "s3:training"))
	_noop("training_resolution_duplicate", bundle, Callable(flow, "execute_node_action").bind(str(action.id), "s3:training"))
	action = _action(bundle, "training_")
	_perform("training_timing_restart", bundle, Callable(flow, "_begin_training_timing_action").bind(action, "s3:timing-resolve"))
	_perform("training_timing_result", bundle, Callable(flow, "_resolve_training_timing"))
	_noop("training_result_duplicate", bundle, Callable(flow, "_resolve_training_timing"))
	_close(bundle)


func _advance_dialogue(bundle: Dictionary, kind: String) -> void:
	var flow: Object = bundle.flow
	for _step in range(100):
		var modal: Object = flow.get("_node_modal_state")
		var active: bool = (
			modal.is_campfire_dialogue_phase() if kind == "rest"
			else modal.is_taiji_elder_dialogue_phase() or modal.is_taiji_elder_result_phase() if kind == "taiji_elder"
			else modal.is_scripted_event_dialogue_phase()
		)
		if not active: break
		var before: Array = flow.call("_node_dialogue_save_progress", kind)
		var requests: int = int(_service.get_status().accepted_requests)
		flow.snapshot_exports = 0
		var started := Time.get_ticks_usec()
		flow.call("_advance_node_dialogue", kind)
		var elapsed := Time.get_ticks_usec() - started
		var changed: bool = flow.call("_node_dialogue_save_progress", kind) != before
		var count: int = flow.snapshot_exports
		_measurements.append({"point": "dialogue_" + kind, "usec": elapsed, "exports": count, "payload": 0})
		_expect(count == (1 if changed else 0), "dialogue phase/line only: " + kind)
		_expect(int(_service.get_status().accepted_requests) - requests == (1 if changed else 0), "typing skip is not a checkpoint: " + kind)
		if changed:
			var expected: Dictionary = flow.export_persistable_snapshot()
			_wait()
			_expect(var_to_bytes(_read().get("snapshot", {})) == var_to_bytes(expected), "dialogue complete state saved: " + kind)
			_points.append("dialogue_" + kind)
	_wait()


func _verify_rest() -> void:
	for action_id in ["rest:rest", "rest:cook_banana", "rest:take_campfire"]:
		var bundle := _fresh("rest")
		var flow: Object = bundle.flow
		if action_id == "rest:cook_banana": bundle.owner.set("active_item_slots", [{"name": "banana"}])
		_bind(bundle)
		_perform("campfire_ignite", bundle, Callable(flow, "_ignite_campfire_with_autosave"))
		for _step in range(3): flow.update_selective(0.5, bundle.owner)
		_advance_dialogue(bundle, "rest")
		_perform(action_id, bundle, Callable(flow, "execute_node_action").bind(action_id, "s3:" + action_id))
		_verify_rest_effect(bundle, action_id)
		var expected_economy: Dictionary = flow.get("_run_state").export_economy()
		var expected_history: Array = flow.get_rest_history()
		var snapshot: Dictionary = _read().snapshot
		_expect(flow.restore_snapshot(snapshot, Callable(), bundle.owner, bundle.registry), "rest state restores " + action_id)
		_noop("rest_resolution_duplicate", bundle, Callable(flow, "_execute_rest_action").bind(action_id, "s3:" + action_id))
		_expect(flow.get_rest_history() == expected_history, "rest receipt occurs once")
		_expect(flow.get("_run_state").export_economy() == expected_economy, "rest economy occurs once")
		_verify_rest_effect(bundle, action_id)
		_close(bundle)


func _verify_rest_effect(bundle: Dictionary, action_id: String) -> void:
	var slots: Array = bundle.owner.get("active_item_slots")
	if action_id == "rest:cook_banana":
		_expect(slots.is_empty(), "banana effect consumes the owned banana")
		_expect(int(bundle.registry.instances.runtime_perk_state.runtime_skill_levels.get("banana_master", 0)) == 1,
			"banana effect grants exactly Lv1 Banana Master")
	elif action_id == "rest:take_campfire":
		_expect(slots.size() == 1 and str(slots[0].get("name", "")) == "campfire", "campfire effect grants the real item")
	else:
		_expect(bundle.flow.get("_rest_node").export_state().get("next_battle_full_gauge_pending", false), "rest effect arms next-battle gauge")


func _verify_spring() -> void:
	var bundle := _fresh("guardian_spring")
	_bind(bundle)
	var flow: Object = bundle.flow
	_perform("spring_palm", bundle, Callable(flow, "execute_node_action").bind("guardian_spring:palm", "s3:palm"))
	var pick := _action(bundle, "guardian_spring:", "first_pick")
	_perform("spring_first_pick_outer", bundle, Callable(flow, "_confirm_node_modal_action").bind(pick))
	var pet: String = str(bundle.owner.get("lingpet_id"))
	_expect(not pet.is_empty(), "first pick has actual guardian")
	_perform("guardian_identity", bundle, Callable(flow, "record_guardian_identity_reveal").bind(pet, bundle.registry))
	_noop("guardian_identity_duplicate", bundle, Callable(flow, "record_guardian_identity_reveal").bind(pet, bundle.registry))
	_close(bundle)


func _verify_scripted_event() -> void:
	_expect(not Catalog.new().get_descriptor_ids().has(EventFixture.EVENT_ID), "test-only descriptor absent from production catalog")
	for late in [false, true]:
		var bundle := _fresh_late_event() if late else _fresh("scripted_event", false)
		_bind(bundle, late)
		var flow: Object = bundle.flow
		var measure_start := _measurements.size()
		if not late:
			# Route selection precedes the measured node. Measure its actual arrival.
			for target: Dictionary in flow.get_route_aim_targets():
				if str(target.get("kind", "")) == "question":
					flow.call("_resolve_route_target", str(target.id))
					break
			_wait()
		for _step in range(1000):
			if flow.is_node_modal_render_context_ready(): break
			flow.prewarm_node_modal_render_modules_step()
		var ember_before: int = flow.get("_run_state").get_ember()
		_perform("event_node_arrival", bundle, Callable(flow, "_complete_map_transition"))
		if late and Flags.is_ember_rules_enabled():
			var expected_ember: int = mini(flow.get("_run_state").get_ember_max(), ember_before + 2)
			_expect(flow.get("_run_state").get_ember() == expected_ember and expected_ember > ember_before, "late arrival applies real floor Ember")
			var arrived: Dictionary = _read().snapshot
			_expect(flow.restore_snapshot(arrived, Callable(), bundle.owner, bundle.registry), "late event arrival restores")
			_expect(flow.get("_run_state").get_ember() == expected_ember, "restored floor grant is not repeated")
		_advance_dialogue(bundle, "scripted_event")
		for suffix in ["remain", "afraid", "deep", "accept"]:
			_advance_dialogue(bundle, "scripted_event")
			var action_id: String = EventFixture.ACTION_PREFIX + suffix
			var result: Dictionary = _perform("event_" + suffix, bundle, Callable(flow, "execute_node_action").bind(action_id, "s3:event:" + suffix))
			if suffix != "accept":
				_expect(result.get("accepted", false) and not result.get("applied", true) and result.get("reason") == "phase_advanced",
					"accepted without applied must save")
		_noop("event_duplicate", bundle, Callable(flow, "_execute_scripted_event_action").bind(EventFixture.ACTION_PREFIX + "accept", "s3:event:accept"))
		_advance_dialogue(bundle, "scripted_event")
		_noop("event_node_exit", bundle, Callable(flow, "_try_enter_route_aim_from_node_modal"))
		_expect(flow.get_phase_name() == "ROUTE_AIM", "whole event node completed")
		var total_usec := 0
		var total_exports := 0
		for index in range(measure_start, _measurements.size()):
			total_usec += int(_measurements[index].usec)
			total_exports += int(_measurements[index].exports)
		print("S3_NODE_COST kind=scripted_event late=%s action_count=%d snapshot_count=%d cumulative_main_usec=%d payload_bytes=%d performance_accepted=false" %
			[late, _measurements.size() - measure_start, total_exports, total_usec, var_to_bytes(_read().snapshot).size()])
		_close(bundle)


func _fresh_late_event() -> Dictionary:
	var bundle := _fresh("scripted_event", false)
	var flow: Object = bundle.flow
	var pool := Fixture.LateQuestionPool.new()
	pool.begin_run(int(flow.get("_map_seed")))
	flow.set("_question_node_pool", pool)
	# As in S1, bypass battles while production route/resolution owners append
	# history. The late event itself is entered and completed by production Flow.
	for phase_index in [0, 1]:
		_expect(flow.call("_activate_graph_phase", phase_index), "late graph activates")
		var graph: Dictionary = flow.get("_graph_phases")[phase_index]
		var node_id := str(graph.nodes[0].id)
		for _step in range(100):
			var targets: Array[String] = flow.call("_outgoing_target_ids", node_id)
			if targets.is_empty(): break
			flow.set("_current_node_id", node_id)
			flow.set("_route_source_node_id", node_id)
			flow.set("_route_target_ids", targets)
			flow.set("_phase", flow.PHASE_ROUTE_AIM)
			flow.call("_refresh_route_target_cache")
			var target := targets[0]
			if phase_index == 1:
				for candidate: String in targets:
					if str(flow.call("_get_node", candidate).get("kind", "")) == "question": target = candidate
			flow.call("_resolve_route_target", target)
			if phase_index == 1 and str(flow.call("_get_node", target).get("kind", "")) == "question":
				flow.get("_run_state").apply_ember_delta(-1, "round_lost")
				return bundle
			_expect(flow.call("_commit_node_resolution", target, "combat_victory", {
				"reward_source": "victory_loot_phase", "reward_bundle": {"gold": 20}}, "s3:late:" + target), "late resolution recorded")
			for _loss in range(4):
				flow.get("_run_state").apply_ember_delta(-1, "round_lost")
				flow.get("_run_state").apply_ember_delta(1, "route_pickup")
			node_id = target
	_expect(false, "late connected route has a question node")
	return bundle


func _verify_endings() -> void:
	var bundle := _fresh("shop")
	_bind(bundle)
	var flow: Object = bundle.flow
	SaveFixture.new().call("_place_gate", flow, 9)
	_perform("ending_teaser_open", bundle, Callable(flow, "begin_floor_nine_resolution").bind("s3:ending", Callable(), bundle.owner, bundle.registry))
	_discard_action("ending_teaser_confirm_settlement", bundle, Callable(flow, "_dismiss_fake_ending_teaser"))
	_noop("settlement_reopen", bundle, Callable(flow, "begin_run_settlement").bind(
		"standard_clear", 9, str(flow.get_settlement_state_snapshot().get("resolution_id", "")), Callable(), bundle.owner, bundle.registry))
	_close(bundle)
	bundle = _fresh("shop")
	flow = bundle.flow
	_expect(flow.get("_record_store").record_clear(9, "standard_clear", false, "s3:gauntlet-prior").get("accepted", false), "gauntlet prior clear")
	SaveFixture.new().call("_place_gate", flow, 9)
	_expect(flow.begin_floor_nine_resolution("s3:gauntlet-choice", Callable(), bundle.owner, bundle.registry).get("accepted", false), "gauntlet choice opens")
	_expect(flow.choose_ending_route("continue").get("accepted", false), "true route unlocked through production choice")
	_bind(bundle)
	_expect(bool(flow.call("_activate_graph_phase", 1)), "gauntlet production phase")
	SaveFixture.new().call("_place_gate", flow, 11)
	flow.set("_phase", flow.PHASE_COMBAT)
	_noop("gauntlet_start_combat_boundary", bundle, Callable(flow, "begin_floor_eleven_gauntlet").bind("s3:gauntlet"), 1)
	_perform("gauntlet_victory", bundle, Callable(flow, "resolve_gauntlet_victory").bind(Callable(), bundle.owner, bundle.registry, "s3:gauntlet:0"))
	var gauntlet_snapshot: Dictionary = _read().get("snapshot", {})
	var restore_probe := Fixture.Flow.new()
	_expect(restore_probe.restore_snapshot(gauntlet_snapshot, Callable(), bundle.owner, bundle.registry), "real gauntlet transition restores")
	var broken_gauntlet := gauntlet_snapshot.duplicate(true)
	broken_gauntlet["gauntlet_state"] = {}
	const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
	_expect(not Codec.validate_snapshot(broken_gauntlet, root.get_node("GameSelectionState").get_selection()).is_empty(), "gauntlet requires valid transition state")
	restore_probe.call("_reset_runtime_state")
	_noop("gauntlet_victory_duplicate", bundle, Callable(flow, "resolve_gauntlet_victory").bind(Callable(), bundle.owner, bundle.registry, "s3:gauntlet:0"))
	_noop("gauntlet_confirm_combat", bundle, Callable(flow, "_confirm_gauntlet_transition"))
	var encounter_count: int = flow.get("_gauntlet_state").export_state().sequence.size()
	for index in range(1, encounter_count):
		var victory := Callable(flow, "resolve_gauntlet_victory").bind(Callable(), bundle.owner, bundle.registry, "s3:gauntlet:%d" % index)
		if index == encounter_count - 1:
			_noop("gauntlet_terminal_reward_boundary", bundle, victory)
		else:
			_perform("gauntlet_followup_victory", bundle, victory)
			_noop("gauntlet_followup_confirm", bundle, Callable(flow, "_confirm_gauntlet_transition"))
	_discard_action("true_ending_settlement", bundle, Callable(flow, "begin_floor_twelve_true_ending").bind("s3:true-ending", Callable(), bundle.owner, bundle.registry))
	_noop("true_ending_duplicate", bundle, Callable(flow, "begin_floor_twelve_true_ending").bind("s3:true-ending", Callable(), bundle.owner, bundle.registry))
	_close(bundle)


func _verify_noop_and_isolation() -> void:
	var bundle := _fresh("scripted_event")
	_bind(bundle)
	var flow: Object = bundle.flow
	_noop("rejected_action", bundle, Callable(flow, "execute_node_action").bind("invalid", "s3:invalid"))
	# The public endpoint is still the autoload, redirected before even the RED
	# guard-removal fixture is installed. No intentional write touches user://.
	current_scene = null
	if _reverse == "scene_guard":
		_expect(Fixture.install_guard_reverse(flow) == OK, "real helper guard mutation compiled")
	_advance_dialogue_without_assertions(flow)
	_noop("not_current_scene", bundle, Callable(flow, "execute_node_action").bind(EventFixture.ACTION_PREFIX + "remain", "s3:isolated"))
	current_scene = bundle.owner
	for phase in [flow.PHASE_COMBAT, flow.PHASE_ROUTE_AIM]:
		flow.set("_phase", phase)
		_noop("empty_boundary_%d" % phase, bundle, Callable(flow, "_request_run_autosave").bind(true, {"accepted": true}), 1)
	_close(bundle)


func _advance_dialogue_without_assertions(flow: Object) -> void:
	var modal: Object = flow.get("_node_modal_state")
	for _step in range(100):
		if not modal.is_scripted_event_dialogue_phase(): break
		modal.advance_scripted_event_dialogue()



func _verify_new_map() -> void:
	_wait()
	current_scene = null
	var owner := Fixture.owner()
	root.add_child(owner)
	var registry := Fixture.registry(_private_root)
	var flow := Fixture.Flow.new()
	flow.drop_site = _drop_site
	flow.reverse = _reverse
	flow.set_record_store_path_for_tests(_path("new_map_records"))
	var bundle := {"flow": flow, "owner": owner, "registry": registry, "kind": "new_map"}
	_expect(flow.prepare_new_run_map(owner, {"map_seed": 771122, "registry": registry, "run_id": "s3:new-map"}), "new map prepared by production owner")
	_bind(bundle, false)
	var card := {"consumed": true, "picked_perk_id": "s3-card-receipt", "picked_kind": "mugong",
		"offer_ids": PackedStringArray(["s3-card-receipt"])}
	_noop("start_card_unstable", bundle, Callable(flow, "record_start_card_result").bind(card), 1)
	_perform("new_run_map", bundle, Callable(flow, "begin_new_run_map").bind(owner, Callable(), {"registry": registry}))
	_expect(_read().snapshot.get("run_progress", {}).get("start_card", {}).get("picked_perk_id") == "s3-card-receipt",
		"first stable map includes existing start-card receipt")
	_noop("new_run_map_duplicate", bundle, Callable(flow, "begin_new_run_map").bind(owner, Callable(), {"registry": registry}))
	_noop("start_card_duplicate", bundle, Callable(flow, "record_start_card_result").bind(card))
	_close(bundle)


func _verify_taiji_and_monk() -> void:
	var bundle := _fresh("taiji_elder")
	_bind(bundle)
	var flow: Object = bundle.flow
	_advance_dialogue(bundle, "taiji_elder")
	var choice := _action(bundle, "taiji_elder:")
	_perform("taiji_choice", bundle, Callable(flow, "execute_node_action").bind(str(choice.id), "s3:taiji"))
	_noop("taiji_duplicate", bundle, Callable(flow, "_execute_taiji_elder_action").bind(str(choice.id), "s3:taiji"))
	_advance_dialogue(bundle, "taiji_elder")
	_close(bundle)
	bundle = _fresh("fallen_monk")
	_bind(bundle)
	flow = bundle.flow
	choice = _action(bundle, "fallen_monk:")
	_perform("fallen_monk_choice", bundle, Callable(flow, "execute_node_action").bind(str(choice.id), "s3:monk"))
	_noop("fallen_monk_duplicate", bundle, Callable(flow, "_execute_fallen_monk_action").bind(str(choice.id), "s3:monk"))
	_close(bundle)


func _verify_ending_choices() -> void:
	for choice in ["descend", "continue"]:
		var bundle := _fresh("shop")
		var flow: Object = bundle.flow
		var records: Object = flow.get("_record_store")
		_expect(records.record_clear(9, "standard_clear", false, "s3:prior:" + choice).get("accepted", false), "prior ending record isolated")
		SaveFixture.new().call("_place_gate", flow, 9)
		_bind(bundle, false)
		_perform("ending_choice_open", bundle, Callable(flow, "begin_floor_nine_resolution").bind("s3:choice:" + choice, Callable(), bundle.owner, bundle.registry))
		if choice == "descend":
			_discard_action("ending_choose_descend", bundle, Callable(flow, "choose_ending_route").bind(choice))
		else:
			_perform("ending_choose_continue", bundle, Callable(flow, "choose_ending_route").bind(choice))
		_noop("ending_choice_duplicate", bundle, Callable(flow, "choose_ending_route").bind(choice))
		var chosen: Dictionary = _read().get("snapshot", {})
		if choice == "descend":
			_expect(chosen.is_empty(), "descend ends run instead of restoring settlement")
		else:
			_expect(flow.restore_snapshot(chosen, Callable(), bundle.owner, bundle.registry), "chosen continuation restores including cross-phase bridge")
		if choice == "continue":
			const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
			var session: Dictionary = root.get_node("GameSelectionState").get_selection()
			var broken := chosen.duplicate(true)
			broken.current_node_id = "not-in-any-graph"
			broken.route_source_node_id = broken.current_node_id
			_expect(Codec.validate_snapshot(broken, session) == "graph_cursor", "bridge exception rejects an invented source")
			broken = chosen.duplicate(true)
			broken.ending_state.route_unlocked = false
			_expect(Codec.validate_snapshot(broken, session) == "graph_cursor", "bridge exception requires unlocked route")
		_close(bundle)


func _fresh_combat_event() -> Dictionary:
	var bundle := _fresh("scripted_event", false)
	var flow: Object = bundle.flow
	var descriptor := EventFixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0].duplicate(true)
	option.effect = {"combat": {"encounter_id": "s3-event", "victory_reply_key": descriptor.intro_line_keys[0], "defeat_reply_key": descriptor.intro_line_keys[1]}}
	descriptor.final_options = [option]
	var catalog := Catalog.new({EventFixture.EVENT_ID: descriptor})
	flow.set("_scripted_event_catalog", catalog)
	flow.set("_scripted_event_node", EventNode.new(catalog))
	flow.set_event_combat_encounter_resolver(Callable(self, "_event_encounter"))
	flow.set("_finish_callback", Callable(self, "_finish_encounter"))
	_expect(Arrival.advance_to_node_modal(flow, "question", bundle.owner, "scripted_event"), "combat event production arrival")
	_bind(bundle)
	_advance_dialogue(bundle, "scripted_event")
	return bundle


func _verify_event_combat() -> void:
	var bundle := _fresh_combat_event()
	var flow: Object = bundle.flow
	_perform("event_combat_entry_pending", bundle, Callable(flow, "execute_node_action").bind(EventFixture.ACTION_PREFIX + "accept", "s3:combat"))
	_perform("event_combat_in_combat", bundle, Callable(flow, "_start_scripted_event_combat"))
	_expect(str(_read().snapshot.scripted_event_state.visits[0].get("combat", {}).get("status", "")) == "in_combat", "unresolved COMBAT is durable")
	_perform("event_combat_victory_pending", bundle, Callable(flow, "prepare_vertical_slice_combat").bind(bundle.owner,
		{"registry": bundle.registry, "node_reward_bundle": {"gold": 17, "muhon": 3}}))
	_noop("event_victory_prepare_duplicate", bundle, Callable(flow, "prepare_vertical_slice_combat").bind(bundle.owner,
		{"registry": bundle.registry, "node_reward_bundle": {"gold": 17, "muhon": 3}}))
	var economy_before: Dictionary = flow.get("_run_state").export_economy()
	_perform("event_combat_victory_complete", bundle, Callable(flow, "begin_vertical_slice").bind(bundle.owner, Callable(self, "_finish_encounter"), {"registry": bundle.registry}))
	var economy_after: Dictionary = flow.get("_run_state").export_economy()
	_expect(int(economy_after.gold) == int(economy_before.gold) + 17, "event victory gold granted once")
	_expect(int(economy_after.muhon) == int(economy_before.muhon) + 3, "event victory muhon granted once")
	var snapshot: Dictionary = _read().snapshot
	_expect(flow.restore_snapshot(snapshot, Callable(), bundle.owner, bundle.registry), "completed event restores")
	_noop("event_combat_victory_duplicate", bundle, Callable(flow, "_begin_event_combat_victory").bind(bundle.owner, Callable(), {"registry": bundle.registry}))
	_expect(flow.get("_run_state").export_economy() == economy_after, "restored victory grants neither currency twice")
	_close(bundle)
	bundle = _fresh_combat_event()
	flow = bundle.flow
	_perform("event_retry_entry", bundle, Callable(flow, "execute_node_action").bind(EventFixture.ACTION_PREFIX + "accept", "s3:retry"))
	_perform("event_retry_start", bundle, Callable(flow, "_start_scripted_event_combat"))
	_perform("event_arrival_recovery", bundle, Callable(flow, "_recover_event_combat_arrival").bind(bundle.owner, bundle.registry, Callable(self, "_finish_encounter")))
	_perform("event_recovered_start", bundle, Callable(flow, "_start_scripted_event_combat"))
	# Install the owner result, then exercise the Flow's actual retry wrapper.
	var defeat: Dictionary = flow.get("_scripted_event_node").record_combat_defeat(flow.get_current_node_id())
	_expect(defeat.get("changed", false), "event defeat owner advances")
	_perform("event_defeat_retry", bundle, Callable(flow, "_resume_event_combat_after_defeat").bind(bundle.owner, bundle.registry, Callable(self, "_finish_encounter")))
	_perform("event_defeat_restart", bundle, Callable(flow, "_start_scripted_event_combat"))
	bundle.registry.instances["scoreboard_state"] = Fixture.DefeatScoreboard.new()
	var continue_screen := Fixture.ContinueScreen.new()
	bundle.registry.instances["defeat_chance_gems_continue_screen"] = continue_screen
	var resolve_defeat := Callable(flow, "resolve_defeat").bind(bundle.registry, bundle.owner, Callable(self, "_finish_encounter"), Callable())
	if Flags.is_ember_rules_enabled():
		_discard_action("event_resolve_defeat", bundle, resolve_defeat)
	else:
		_perform("event_resolve_defeat", bundle, resolve_defeat)
	_noop("event_resolve_defeat_duplicate", bundle, Callable(flow, "resolve_defeat").bind(bundle.registry, bundle.owner, Callable(self, "_finish_encounter"), Callable()))
	if not Flags.is_ember_rules_enabled():
		var gems_before: int = flow.get("_run_state").get_chance_gems()
		_perform("event_defeat_continue", bundle, Callable(continue_screen, "confirm"))
		_expect(flow.get("_run_state").get_chance_gems() == gems_before - 1, "retry consumes one gem before snapshot")
	_close(bundle)


func _event_encounter(encounter_id: String) -> Dictionary:
	return {"encounter_id": encounter_id, "stage": 1, "variant": "podo", "display_name": "S3 fixture"}


func _finish_encounter(_encounter: Dictionary) -> void:
	pass



func _verify_spring_browse() -> void:
	_verify_spring_browse_case(false)
	_verify_spring_browse_case(true)


func _verify_spring_browse_case(known_identity: bool) -> void:
	var bundle := _fresh("guardian_spring")
	var flow: Object = bundle.flow
	var runtime: Object = bundle.registry.instances.lingpet_egg_runtime
	# Existing companion is a setup precondition, not an autosave trigger.
	_expect(runtime.grant_and_activate_tower_spring_guardian("lunabi", bundle.owner, bundle.registry), "existing guardian fixture")
	flow.call("_refresh_guardian_spring_modal", "")
	_bind(bundle)
	var enhance := _action(bundle, "guardian_spring:", "enhance")
	var enhance_calls: int = runtime.enhance_calls
	_perform("spring_enhance", bundle, Callable(flow, "execute_node_action").bind(str(enhance.id), "s3:enhance"))
	_expect(runtime.enhance_calls == enhance_calls + 1, "enhance effect delivered once")
	var browse := _action(bundle, "guardian_spring:", "browse")
	_perform("spring_browse", bundle, Callable(flow, "execute_node_action").bind(str(browse.id), "s3:browse"))
	var candidate := _action(bundle, "guardian_spring:", "browse_candidate")
	_perform("spring_compare", bundle, Callable(flow, "execute_node_action").bind(str(candidate.id), "s3:compare"))
	_perform("spring_compare_cancel", bundle, Callable(flow, "cancel_guardian_spring_browse_compare"))
	_noop("spring_compare_cancel_duplicate", bundle, Callable(flow, "cancel_guardian_spring_browse_compare"))
	_perform("spring_compare_reopen", bundle, Callable(flow, "execute_node_action").bind(str(candidate.id), "s3:compare-again"))
	# Both new and already-known identities must still save the purchase. The
	# latter isolates the outer hook from its otherwise redundant discovery hook.
	if known_identity:
		var pending: Dictionary = flow.get("_guardian_spring_node").export_state().pending_browse_offer
		flow.record_guardian_identity_reveal(str(pending.pet_id), bundle.registry)
		_wait()
	var gold_before: int = int(flow.get("_run_state").export_economy().gold)
	var result: Dictionary = _perform("spring_browse_purchase_known" if known_identity else "spring_browse_purchase", bundle, Callable(flow, "commit_guardian_spring_browse_purchase").bind(0))
	if result.has("record"):
		_expect(int(flow.get("_run_state").export_economy().gold) == gold_before - int(result.record.cost_gold), "browse purchase gold applied once")
		_expect(str(bundle.owner.get("lingpet_id")) == str(result.record.pet_id), "browse effect delivered to owner")
	else:
		_expect(false, "browse purchase has a receipt")
	_noop("spring_purchase_duplicate", bundle, Callable(flow, "commit_guardian_spring_browse_purchase").bind(0))
	_perform("spring_browse_return", bundle, Callable(flow, "return_guardian_spring_browse"))
	_close(bundle)


func _verify_spring_ritual() -> void:
	var bundle := _fresh("guardian_spring")
	var flow: Object = bundle.flow
	# This fixture is a later visit, before a guardian identity has been revealed.
	flow.get("_run_state").restore_guardian_prayer_state(1, false)
	flow.call("_refresh_guardian_spring_modal", "")
	_bind(bundle)
	var prayer := _action(bundle, "guardian_spring:", "prayer")
	var modal: Object = flow.get("_node_modal_state")
	_expect(modal.reveal_guardian_spring_menu(), "prayer statue reveals menu")
	_expect(modal.begin_guardian_spring_ritual(prayer), "prayer ritual actually starts")
	for _step in range(200): modal.advance_guardian_spring_presentation(0.1)
	_perform("spring_ritual_complete", bundle, Callable(flow, "_complete_guardian_spring_ritual_if_ready"))
	_expect(flow.get("_run_state").get_prayer_count() == 2, "ritual applies one prayer after completion")
	_noop("spring_ritual_duplicate", bundle, Callable(flow, "_complete_guardian_spring_ritual_if_ready"))
	_close(bundle)


func _fill_chosik_slots(bundle: Dictionary) -> void:
	var config: Object = bundle.registry.instances.smasher_skill_config
	for skill_id: String in Fixture.SkillConfig.SKILL_DATA:
		if config.is_shared_slot_full(): break
		config.unlock_and_equip_skill(skill_id)
	_expect(config.is_shared_slot_full(), "full shared slots by production equip API")


func _verify_chosik_swaps() -> void:
	for kind in ["guardian_spring", "fallen_monk"]:
		var bundle := _fresh(kind)
		var flow: Object = bundle.flow
		_fill_chosik_slots(bundle)
		if kind == "fallen_monk": flow.call("_refresh_fallen_monk_modal", "")
		else: flow.call("_refresh_guardian_spring_modal", "")
		_bind(bundle)
		var action := _action(bundle, "guardian_spring:palm" if kind == "guardian_spring" else "fallen_monk:")
		_noop(kind + "_swap_open", bundle, Callable(flow, "execute_node_action").bind(str(action.id), "s3:swap-cancel"))
		_expect(flow.has_pending_guardian_spring_chosik_swap(), "production swap pending " + kind)
		_perform(kind + "_swap_cancel", bundle, Callable(flow, "cancel_guardian_spring_chosik_swap"))
		_noop(kind + "_swap_cancel_duplicate", bundle, Callable(flow, "cancel_guardian_spring_chosik_swap"))
		_noop(kind + "_swap_reopen", bundle, Callable(flow, "execute_node_action").bind(str(action.id), "s3:swap-commit"))
		var runtime: Object = bundle.registry.instances.runtime_perk_state
		_expect(runtime.confirm_pending_unlock_swap(bundle.owner, bundle.registry), "actual shared-slot replacement confirmed " + kind)
		_perform(kind + "_swap_commit", bundle, Callable(flow, "commit_guardian_spring_chosik_swap"))
		_noop(kind + "_swap_commit_duplicate", bundle, Callable(flow, "commit_guardian_spring_chosik_swap"))
		_close(bundle)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)
