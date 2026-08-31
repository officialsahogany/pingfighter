extends SceneTree

const MythicAcquisitionCinematic := preload(
	"res://scripts/items/mythic_item_acquisition_cinematic_v2.gd"
)
const MythicAcquisitionPresentationFactory := preload(
	"res://scripts/items/mythic_item_acquisition_presentation_factory.gd"
)
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const MythicPerkGrantHelper := preload(
	"res://scripts/characters/mythic_perk_grant_helper.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRouteBackExitPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_back_exit_policy.gd"
)
const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)

const FLIGHT_FRAME_LIMIT := 600

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_peerless_reveal_has_no_flat_backing()
	_verify_seed_differential_policy()
	_verify_back_exit_selects_once_and_preserves_pickup_rewards()
	_verify_one_choice_back_exit_does_not_consume_rng()
	_verify_normal_target_hit_does_not_consume_back_exit_rng()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	await process_frame
	if _failures.is_empty():
		print("feedback17_ad_leftovers_smoke: ok AD1=1 AD2=4")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_peerless_reveal_has_no_flat_backing() -> void:
	var cinematic := MythicAcquisitionCinematic.new()
	root.add_child(cinematic)
	await process_frame
	var perk_item_data := MythicPerkGrantHelper.build_acquisition_cinematic_item_data(
		"odins_eye",
		null
	)
	_expect(
		not str(perk_item_data.get("reveal_description", "")).is_empty(),
		"the production peerless grant payload must enable reveal text"
	)
	cinematic.trigger(
		perk_item_data,
		Vector2(220.0, 330.0),
		Vector2(380.0, 725.0)
	)
	cinematic.update(1.21)
	cinematic.update(0.41)
	cinematic.update(0.51)
	cinematic.update(0.46)
	var name_label: Label = cinematic.get("_name_label") as Label
	var description_label: Label = cinematic.get("_description_label") as Label
	_expect(
		name_label != null and name_label.visible and not name_label.text.is_empty(),
		"peerless reveal must retain the lit name label after backing removal"
	)
	_expect(
		description_label != null
		and description_label.visible
		and not description_label.text.is_empty(),
		"peerless reveal must retain the description label after backing removal"
	)
	_expect(
		_count_descendants_of_type(cinematic, "ColorRect") == 0,
		"the production acquisition cinematic must not create a flat ColorRect backing"
	)

	var plain_item := MythicItemCatalog.new().build_item_by_name("heavenly_cape")
	cinematic.trigger(plain_item, Vector2(220.0, 330.0), Vector2(380.0, 725.0))
	_expect(
		not bool(cinematic.get_snapshot().get("text_reveal_enabled", true))
		and _count_descendants_of_type(cinematic, "ColorRect") == 0,
		"the sibling plain-mythic route must share the backing-free cinematic"
	)

	var factory_host := Node2D.new()
	root.add_child(factory_host)
	MythicAcquisitionPresentationFactory.build(
		factory_host,
		null,
		null,
		null,
		null
	)
	_expect(
		_count_descendants_of_type(factory_host, "ColorRect") == 0,
		"the sibling presentation factory must not recreate the removed flat backing"
	)
	factory_host.queue_free()
	cinematic.queue_free()


func _verify_seed_differential_policy() -> void:
	var target_ids: Array[String] = ["left", "right"]
	var first := TowerAscentRouteBackExitPolicy.select_from_gameplay_state(
		_seeded_gameplay_state(1),
		target_ids
	)
	var differing: Dictionary = {}
	for seed_value in range(2, 65):
		var candidate := TowerAscentRouteBackExitPolicy.select_from_gameplay_state(
			_seeded_gameplay_state(seed_value),
			target_ids
		)
		if str(candidate.get("target_id", "")) != str(first.get("target_id", "")):
			differing = candidate
			break
	_expect(
		bool(first.get("accepted", false))
		and int(first.get("rng_consumed", 0)) == 1
		and not differing.is_empty(),
		"multi-choice rear exit must consume one authoritative roll and vary by gameplay seed"
	)


func _seeded_gameplay_state(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Route entry has already consumed wind/pickup rolls. Advance once here so
	# the differential fixture represents an in-stream authoritative snapshot
	# instead of manually assigning the raw seed as PCG state.
	rng.randi()
	return {"seed": int(rng.seed), "state": int(rng.state)}


func _verify_back_exit_selects_once_and_preserves_pickup_rewards() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	_expect(
		flow.begin_vertical_slice(
			null,
			Callable(),
			{
				"run_id": "feedback17-ad-back-exit",
				"map_seed": 83521,
				"run_state": {"gold": 10, "muhon": 20},
			}
		),
		"rear-exit fixture must enter the production route flow"
	)
	var target_ids: Array[String] = flow.get_route_target_ids()
	_expect(target_ids.size() > 1, "rear-exit fixture must expose multiple current nodes")
	if target_ids.size() <= 1:
		flow.call("_finish_vertical_slice")
		return
	var rng_before: Dictionary = flow.export_snapshot().get(
		"gameplay_rng_state",
		{}
	).duplicate(true)
	var expected := TowerAscentRouteBackExitPolicy.select_from_gameplay_state(
		rng_before,
		target_ids
	)
	var economy_before: Dictionary = flow.get_run_state_snapshot()
	var pickup_state: Object = flow.get("_route_pickup_state")
	var injected_pickups: Array[Dictionary] = [
		{
			"id": "feedback17_ad_gold",
			"kind": TowerAscentRoutePickupState.KIND_GOLD,
			"position": Vector2(380.0, 560.0),
			"hit_radius": 18.0,
			"draw_radius": 12.0,
			"amount": 7,
			"consumed": false,
		},
		{
			"id": "feedback17_ad_muhon",
			"kind": TowerAscentRoutePickupState.KIND_MUHON,
			"position": Vector2(380.0, 430.0),
			"hit_radius": 18.0,
			"draw_radius": 12.0,
			"amount": 3,
			"consumed": false,
		},
	]
	pickup_state.set("_pickups", injected_pickups)
	flow.debug_launch_miss()
	_expect(
		_advance_until_arrival(flow),
		"selector ball must cross the rear boundary and start the existing arrival flash"
	)
	var rng_after: Dictionary = flow.export_snapshot().get("gameplay_rng_state", {})
	var selected_id := flow.get_selected_target_id()
	_expect(
		selected_id == str(expected.get("target_id", "")),
		"rear exit must select the node produced by the authoritative gameplay RNG"
	)
	_expect(
		rng_after == expected.get("gameplay_rng_state", {})
		and int(expected.get("rng_consumed", 0)) == 1,
		"rear exit must commit exactly the single expected gameplay RNG roll"
	)
	var economy_after: Dictionary = flow.get_run_state_snapshot()
	_expect(
		int(economy_after.get("gold", 0))
		== int(economy_before.get("gold", 0)) + 7
		and int(economy_after.get("muhon", 0))
		== int(economy_before.get("muhon", 0)) + 3,
		"gold and Muhon contacts before rear exit must commit before route cleanup"
	)
	for _frame in range(12):
		flow.update_selective(1.0 / 60.0)
	_expect(
		flow.get_selected_target_id() == selected_id
		and flow.export_snapshot().get("gameplay_rng_state", {}) == rng_after,
		"arrival frames after rear exit must not retrigger selection or consume RNG"
	)
	flow.call("_finish_vertical_slice")


func _verify_one_choice_back_exit_does_not_consume_rng() -> void:
	var flow := _begin_route_fixture("feedback17-ad-single", 83521)
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not targets.is_empty(), "single-choice fixture must expose a route target")
	if targets.is_empty():
		flow.call("_finish_vertical_slice")
		return
	var only_target: Dictionary = targets[0].duplicate(true)
	var only_ids: Array[String] = [str(only_target.get("id", ""))]
	var only_targets: Array[Dictionary] = [only_target]
	flow.set("_available_route_target_ids", only_ids)
	flow.set("_route_aim_targets_cache", only_targets)
	(flow.get("_route_pickup_state") as Object).call("clear_route")
	var rng_before: Dictionary = flow.export_snapshot().get(
		"gameplay_rng_state",
		{}
	).duplicate(true)
	flow.debug_launch_miss()
	_expect(_advance_until_arrival(flow), "one-choice rear exit must start arrival")
	_expect(
		flow.get_selected_target_id() == only_ids[0],
		"one-choice rear exit must choose the only current node"
	)
	_expect(
		flow.export_snapshot().get("gameplay_rng_state", {}) == rng_before,
		"one-choice rear exit must not advance RNG when no random decision exists"
	)
	flow.call("_finish_vertical_slice")


func _verify_normal_target_hit_does_not_consume_back_exit_rng() -> void:
	var flow := _begin_route_fixture("feedback17-ad-normal-hit", 83521)
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not targets.is_empty(), "normal-hit fixture must expose a target")
	if targets.is_empty():
		flow.call("_finish_vertical_slice")
		return
	var expected_id := str(targets[0].get("id", ""))
	var rng_before: Dictionary = flow.export_snapshot().get(
		"gameplay_rng_state",
		{}
	).duplicate(true)
	flow.debug_launch_at_target(0)
	_expect(_advance_until_arrival(flow), "normal target collision must start arrival")
	_expect(
		flow.get_selected_target_id() == expected_id,
		"normal target collision must retain the physically hit node"
	)
	_expect(
		flow.export_snapshot().get("gameplay_rng_state", {}) == rng_before,
		"normal target collision must not consume the rear-exit RNG roll"
	)
	flow.call("_finish_vertical_slice")


func _begin_route_fixture(run_id: String, map_seed: int) -> Object:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	_expect(
		flow.begin_vertical_slice(
			null,
			Callable(),
			{"run_id": run_id, "map_seed": map_seed}
		),
		"%s must enter the production route flow" % run_id
	)
	return flow


func _advance_until_arrival(flow: Object) -> bool:
	for _frame in range(FLIGHT_FRAME_LIMIT):
		flow.update_selective(1.0 / 60.0)
		if flow.is_route_arrival_flash_active():
			return true
	return false


func _count_descendants_of_type(parent: Node, type_name: String) -> int:
	var count := 0
	for child in parent.get_children():
		if child.is_class(type_name):
			count += 1
		count += _count_descendants_of_type(child, type_name)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
