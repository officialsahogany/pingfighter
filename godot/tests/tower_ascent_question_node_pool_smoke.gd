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
const QUESTION_KIND := "question"
const EVENT_KINDS: Array[String] = ["rest", "taiji_elder"]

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
	_verify_generated_map_separation_across_seeds()
	_verify_actual_arrival_save_restore_and_reset()
	_verify_question_localization_and_promoted_bitmap()
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_question_node_q1_seal: production_arrival=1 registry=2 once_per_run=2 exhausted_rest=1 seeds=128 map_separation=1 deterministic=1 gameplay_rng_unchanged=1 save_restore=2 reset=1 locales=7 icon_bitmap=1 icon_missing_fallback_red=1 negative_legs=4")
		print("tower_ascent_question_node_pool_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_registered_pool_and_exhaustion() -> void:
	var pool := TowerAscentQuestionNodePool.new()
	pool.begin_run(1729)
	_expect(
		pool.get_registered_event_ids() == EVENT_KINDS,
		"question pool registry must expose sorted rest and taiji_elder entries"
	)
	var gameplay_rng := RandomNumberGenerator.new()
	gameplay_rng.seed = 991827
	var rng_before := gameplay_rng.state
	var first: Dictionary = pool.resolve_node("question-a")
	var second: Dictionary = pool.resolve_node("question-b")
	var third: Dictionary = pool.resolve_node("question-c")
	_expect(
		EVENT_KINDS.has(str(first.get("event_id", "")))
		and EVENT_KINDS.has(str(second.get("event_id", "")))
		and str(first.get("event_id", "")) != str(second.get("event_id", "")),
		"the first two question visits must consume each registered event exactly once"
	)
	_expect(
		str(third.get("event_id", "")) == "rest"
		and bool(third.get("exhausted_fallback", false)),
		"an exhausted question pool must use the declared rest fallback"
	)
	_expect(
		pool.resolve_node("question-a") == first,
		"a repeated node lookup must return the stored event without consuming again"
	)
	_expect(
		gameplay_rng.state == rng_before,
		"question presentation selection must not advance gameplay RNG"
	)
	var repeated := TowerAscentQuestionNodePool.new()
	repeated.begin_run(1729)
	_expect(
		repeated.resolve_node("question-a") == first,
		"same run seed, node id, and generation must resolve byte-deterministically"
	)
	var invalid_state := pool.export_state()
	invalid_state["consumed_event_ids"] = ["unregistered"]
	var rejected := TowerAscentQuestionNodePool.new()
	_expect(
		not rejected.restore_state(invalid_state, 1729),
		"restore must reject an unregistered consumed event"
	)


func _verify_generated_map_separation_across_seeds() -> void:
	var generator := TowerAscentMapGenerator.new()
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
					kind not in EVENT_KINDS,
					"generated maps must not reveal pooled rest or taiji_elder kinds"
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
