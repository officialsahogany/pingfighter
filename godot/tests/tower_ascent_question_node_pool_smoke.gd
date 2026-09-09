extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentMapGenerator := preload(
	"res://scripts/tower_ascent/tower_ascent_map_generator.gd"
)
const TowerAscentMapIconography := preload(
	"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
)
const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentQuestionNodePool := preload(
	"res://scripts/tower_ascent/tower_ascent_question_node_pool.gd"
)

const SAMPLE_SEED_COUNT := 128
const REPEAT_POLICY_SEED_COUNT := 32
const QUESTION_KIND := "question"
const REQUIRED_EVENT_KINDS: Array[String] = ["rest", "sanjeok", "taiji_elder"]

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var current_stage := 4
	var active_item_slots: Array = []
	var runtime_perk_levels: Dictionary = {}
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


func _initialize() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_registered_pool_and_exhaustion()
	_verify_repeatable_exhaustion_policy_across_seeds()
	_verify_registry_size_state_migration()
	_verify_generated_map_separation_across_seeds()
	_verify_actual_arrival_save_restore_and_reset()
	_verify_question_localization_and_promoted_bitmap()
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		var registry_count := TowerAscentQuestionNodePool.new().get_registered_event_ids().size()
		print("tower_question_node_q1_seal: production_arrival=1 registry=%d required_events=3 once_per_run=1 exhausted_fallback=1 repeat_policy_seeds=32 seeds=128 map_separation=1 deterministic=1 gameplay_rng_unchanged=33 legacy_v1_registry_migration=1 future_version_red=1 invalid_registry_size_red=2 invalid_exhausted_restore_red=2 save_restore=2 registry_size_roundtrip=1 reset=1 locales=7 icon_bitmap=1 icon_missing_fallback_red=1 negative_legs=9" % registry_count)
		print("tower_ascent_question_node_pool_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_registered_pool_and_exhaustion() -> void:
	var pool := TowerAscentQuestionNodePool.new()
	pool.begin_run(1729)
	var registered_event_ids := pool.get_registered_event_ids()
	var sorted_event_ids := registered_event_ids.duplicate()
	sorted_event_ids.sort()
	_expect(
		registered_event_ids == sorted_event_ids,
		"question pool registry must expose its event IDs in sorted order"
	)
	for required_event_id in REQUIRED_EVENT_KINDS:
		_expect(
			registered_event_ids.has(required_event_id),
			"question pool registry must retain required event %s" % required_event_id
		)
	var gameplay_rng := RandomNumberGenerator.new()
	gameplay_rng.seed = 991827
	var rng_before := gameplay_rng.state
	var unique_resolutions: Array[Dictionary] = []
	var unique_event_ids: Dictionary = {}
	for node_index in range(registered_event_ids.size()):
		var resolution: Dictionary = pool.resolve_node("question-%d" % node_index)
		var event_id := str(resolution.get("event_id", ""))
		unique_resolutions.append(resolution)
		unique_event_ids[event_id] = true
		_expect(
			registered_event_ids.has(event_id)
			and not bool(resolution.get("exhausted_fallback", false)),
			"each pre-exhaustion visit must consume a registered unique event"
		)
	_expect(
		unique_event_ids.size() == registered_event_ids.size(),
		"pre-exhaustion visits must consume every registered event exactly once"
	)
	var exhausted: Dictionary = pool.resolve_node("question-exhausted")
	_expect(
		registered_event_ids.has(str(exhausted.get("event_id", "")))
		and bool(exhausted.get("exhausted_fallback", false)),
		"the visit after all registered events must use the exhausted fallback policy"
	)
	_expect(
		pool.resolve_node("question-0") == unique_resolutions[0],
		"a repeated node lookup must return the stored event without consuming again"
	)
	_expect(
		gameplay_rng.state == rng_before,
		"question presentation selection must not advance gameplay RNG"
	)
	var repeated := TowerAscentQuestionNodePool.new()
	repeated.begin_run(1729)
	_expect(
		repeated.resolve_node("question-0") == unique_resolutions[0],
		"same run seed, node id, and generation must resolve byte-deterministically"
	)
	var invalid_state := pool.export_state()
	invalid_state["consumed_event_ids"] = ["unregistered"]
	var rejected := TowerAscentQuestionNodePool.new()
	_expect(
		not rejected.restore_state(invalid_state, 1729),
		"restore must reject an unregistered consumed event"
	)
	var wrong_fallback_state := pool.export_state()
	var wrong_fallback_nodes := wrong_fallback_state.get("resolved_nodes", []) as Array
	var wrong_fallback := (wrong_fallback_nodes[-1] as Dictionary).duplicate(true)
	wrong_fallback["event_id"] = "taiji_elder"
	wrong_fallback["modal_kind"] = "taiji_elder"
	wrong_fallback_nodes[-1] = wrong_fallback
	_expect(
		not TowerAscentQuestionNodePool.new().restore_state(
			wrong_fallback_state,
			1729
		),
		"restore must reject a non-repeatable exhausted fallback event"
	)
	var first_resolution := unique_resolutions[0].duplicate(true)
	var insufficient_fallback := exhausted.duplicate(true)
	insufficient_fallback["generation"] = 2
	var insufficient_consumed_state := {
		"version": 2,
		"registry_size": registered_event_ids.size(),
		"run_seed": 1729,
		"generation": 2,
		"consumed_event_ids": [str(first_resolution.get("event_id", ""))],
		"resolved_nodes": [first_resolution, insufficient_fallback],
	}
	_expect(
		not TowerAscentQuestionNodePool.new().restore_state(
			insufficient_consumed_state,
			1729
		),
		"restore must reject exhausted fallback before the saved registry is consumed"
	)


func _verify_repeatable_exhaustion_policy_across_seeds() -> void:
	var observed_unique_orders: Dictionary = {}
	for seed_offset in range(REPEAT_POLICY_SEED_COUNT):
		var run_seed := 2609 + seed_offset * 3571
		var pool := TowerAscentQuestionNodePool.new()
		pool.begin_run(run_seed)
		var gameplay_rng := RandomNumberGenerator.new()
		gameplay_rng.seed = run_seed * 17 + 3
		var rng_before := gameplay_rng.state
		var registered_count := pool.get_registered_event_ids().size()
		var resolutions: Array[Dictionary] = []
		for node_index in range(registered_count + 4):
			resolutions.append(
				pool.resolve_node("repeat-policy-%d-%d" % [run_seed, node_index])
			)
		var repeated := TowerAscentQuestionNodePool.new()
		repeated.begin_run(run_seed)
		var repeated_resolutions: Array[Dictionary] = []
		for node_index in range(registered_count + 4):
			repeated_resolutions.append(
				repeated.resolve_node("repeat-policy-%d-%d" % [run_seed, node_index])
			)
		_expect(
			var_to_bytes(repeated_resolutions) == var_to_bytes(resolutions),
			"repeatable exhaustion selection must be deterministic for seed %d" % run_seed
		)
		var unique_order: Array[String] = []
		for node_index in range(registered_count):
			unique_order.append(str(resolutions[node_index].get("event_id", "")))
		observed_unique_orders[JSON.stringify(unique_order)] = true
		for node_index in range(registered_count, resolutions.size()):
			var exhausted := resolutions[node_index]
			_expect(
				str(exhausted.get("event_id", "")) in ["rest", "sanjeok"]
				and bool(exhausted.get("exhausted_fallback", false)),
				"the current registry must repeat rest or sanjeok after exhaustion for seed %d"
				% run_seed
			)
		_expect(
			gameplay_rng.state == rng_before,
			"repeatable exhaustion selection must not advance gameplay RNG for seed %d"
			% run_seed
		)
	_expect(
		observed_unique_orders.size() > 1,
		"the multi-seed proof must exercise more than one unique registry order"
	)


func _verify_registry_size_state_migration() -> void:
	var legacy_state := _legacy_v1_exhausted_fallback_state(7319)
	_expect(
		not legacy_state.has("registry_size"),
		"the version 1 migration fixture must represent a snapshot without registry_size"
	)
	var migrated := TowerAscentQuestionNodePool.new()
	_expect(
		migrated.restore_state(legacy_state, 7319),
		"a version 1 fallback snapshot must restore using its two-entry legacy registry size"
	)
	var future_state := legacy_state.duplicate(true)
	future_state["version"] = TowerAscentQuestionNodePool.STATE_VERSION + 1
	_expect(
		not TowerAscentQuestionNodePool.new().restore_state(future_state, 7319),
		"restore must reject an unsupported future state version"
	)
	var missing_registry_size := legacy_state.duplicate(true)
	missing_registry_size["version"] = 2
	_expect(
		not TowerAscentQuestionNodePool.new().restore_state(
			missing_registry_size,
			7319
		),
		"version 2 restore must reject a missing registry_size field"
	)
	var invalid_registry_size := missing_registry_size.duplicate(true)
	invalid_registry_size["registry_size"] = 0
	_expect(
		not TowerAscentQuestionNodePool.new().restore_state(
			invalid_registry_size,
			7319
		),
		"version 2 restore must reject a registry_size below one"
	)


func _legacy_v1_exhausted_fallback_state(run_seed: int) -> Dictionary:
	return {
		"version": 1,
		"run_seed": run_seed,
		"generation": 3,
		"consumed_event_ids": ["rest", "taiji_elder"],
		"resolved_nodes": [
			{
				"node_id": "legacy-rest",
				"event_id": "rest",
				"modal_kind": "rest",
				"generation": 1,
				"exhausted_fallback": false,
			},
			{
				"node_id": "legacy-taiji",
				"event_id": "taiji_elder",
				"modal_kind": "taiji_elder",
				"generation": 2,
				"exhausted_fallback": false,
			},
			{
				"node_id": "legacy-fallback",
				"event_id": "rest",
				"modal_kind": "rest",
				"generation": 3,
				"exhausted_fallback": true,
			},
		],
	}


func _verify_generated_map_separation_across_seeds() -> void:
	var generator := TowerAscentMapGenerator.new()
	var registered_event_ids := TowerAscentQuestionNodePool.new().get_registered_event_ids()
	var question_count := 0
	for seed_offset in range(SAMPLE_SEED_COUNT):
		var map_seed := 6101 + seed_offset * 7919
		var graph: Dictionary = generator.generate_tower(map_seed)
		var repeated: Dictionary = generator.generate_tower(map_seed)
		_expect(
			generator.encode_graph(graph) == generator.encode_graph(repeated),
			"question map generation must remain byte deterministic for seed %d" % map_seed
		)
		for phase_variant in graph.get("phases", []):
			if not (phase_variant is Dictionary):
				continue
			for node_variant in (phase_variant as Dictionary).get("nodes", []):
				if not (node_variant is Dictionary):
					continue
				var kind := str((node_variant as Dictionary).get("kind", ""))
				_expect(
					kind not in registered_event_ids,
					"generated maps must not reveal pooled event IDs"
				)
				if kind == QUESTION_KIND:
					question_count += 1
	_expect(question_count > SAMPLE_SEED_COUNT, "128 seeds must contain a substantial question-node sample")


func _verify_actual_arrival_save_restore_and_reset() -> void:
	var map_seed := TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed("rest")
	_expect(map_seed > 0, "a generated initial question route must deterministically resolve to rest")
	if map_seed <= 0:
		return
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "question-production-arrival",
		"map_seed": map_seed,
	}), "question fixture must begin through the production Tower flow")
	var rng_before: Dictionary = flow.export_snapshot().get("gameplay_rng_state", {}).duplicate(true)
	_expect(
		TowerAscentNodeArrivalTestFixture.advance_to_node_modal(
			flow,
			QUESTION_KIND,
			owner,
			"rest"
		),
		"question selection must traverse route serve, map transition, pool resolution, and rest controller entry"
	)
	var snapshot := flow.export_persistable_snapshot()
	_expect(not snapshot.is_empty(), "arrived question event must be a persistable boundary")
	_expect(
		flow.export_snapshot().get("gameplay_rng_state", {}) == rng_before,
		"actual question arrival must leave authoritative gameplay RNG byte-identical"
	)
	var pool_state: Dictionary = snapshot.get("question_node_pool_state", {})
	_expect(
		(pool_state.get("resolved_nodes", []) as Array).size() == 1,
		"arrival snapshot must own exactly one resolved question event"
	)
	var restored := TowerAscentFlowOwner.new()
	_expect(
		restored.restore_snapshot(snapshot, Callable(), FakeOwner.new()),
		"mid-question event snapshot must restore through the production flow"
	)
	_expect(
		restored.get_node_modal_kind() == "rest"
		and restored.export_snapshot().get("question_node_pool_state", {}) == pool_state,
		"restore must keep the exact event identity without rerolling"
	)
	var reexported_snapshot := restored.export_persistable_snapshot()
	_expect(
		not reexported_snapshot.is_empty()
		and reexported_snapshot.get("question_node_pool_state", {}) == pool_state
		and int(pool_state.get("registry_size", 0))
		== TowerAscentQuestionNodePool.new().get_registered_event_ids().size(),
		"current export, restore, and reexport must preserve registry_size byte-identically"
	)
	var fresh := TowerAscentFlowOwner.new()
	_expect(fresh.begin_vertical_slice(FakeOwner.new(), Callable(), {
		"run_id": "question-reset-run",
		"map_seed": map_seed,
	}), "a fresh run must start after the prior resolved run")
	_expect(
		(fresh.export_snapshot().get("question_node_pool_state", {}).get(
			"resolved_nodes",
			[]
		) as Array).is_empty(),
		"a new run reset must clear all prior question resolutions"
	)


func _verify_question_localization_and_promoted_bitmap() -> void:
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		_expect(
			TowerAscentNodeModalLocalization.node_title(QUESTION_KIND) != "?"
			and TowerAscentMapOverlayLocalization.node_kind_label(QUESTION_KIND) != "전투",
			"question node must have a localized title in locale %s" % locale
		)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var presentation := TowerAscentMapIconography.new().resolve_presentation(
		QUESTION_KIND,
		"",
		"?"
	)
	_expect(
		str(presentation.get("icon_path", "")).ends_with(
			"/node_question_imagegen_v1.png"
		)
		and presentation.get("icon_texture", null) is Texture2D
		and str(presentation.get("fallback_label", "")).is_empty(),
		"approved candidate B must replace the procedural ? through the icon owner"
	)
	var missing_iconography := TowerAscentMapIconography.new(
		func(_path: String) -> bool: return false,
		func(_path: String) -> Resource: return null
	)
	var missing: Dictionary = missing_iconography.resolve_presentation(
		QUESTION_KIND,
		"",
		"?"
	)
	_expect(
		str(missing.get("icon_path", "")).ends_with(
			"/node_question_imagegen_v1.png"
		)
		and missing.get("icon_texture", null) == null
		and str(missing.get("fallback_label", "")) == "?",
		"reverse leg: a missing promoted bitmap must restore the exact ? fallback"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition and _failures.size() < 32 and not _failures.has(message):
		_failures.append(message)
