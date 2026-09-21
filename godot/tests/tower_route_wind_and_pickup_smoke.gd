extends SceneTree

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)
const TowerAscentRoutePickupFeedbackState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_feedback_state.gd"
)
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)
const TowerAscentRouteWindPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const WeatherEventRenderer := preload(
	"res://scripts/stages/common/weather_event_renderer.gd"
)
const WeatherEventState := preload(
	"res://scripts/stages/common/weather_event_state.gd"
)

const EXPECTED_LEG_COUNT := 15

var _failures: Array[String] = []
var _leg_count := 0


class WindFlow:
	extends RefCounted

	var indicator_visible := false
	var gauge_model_calls := 0
	var wind_model_calls := 0

	func has_visible_route_wind_indicator() -> bool:
		return indicator_visible

	func get_route_aim_gauge_model() -> Dictionary:
		gauge_model_calls += 1
		return {"visible": true, "origin": Vector2(380.0, 650.0)}

	func get_route_wind_model() -> Dictionary:
		wind_model_calls += 1
		return TowerAscentRouteWindPolicy.build_model(1, 2)


class PickupFeedbackFlow:
	extends RefCounted

	var feedback_state: Object = null

	func get_route_pickup_feedback_draw_models() -> Array[Dictionary]:
		return feedback_state.get_draw_models() if feedback_state != null else []


class WindCanvas:
	extends RefCounted

	var draw_calls := 0
	var texture_region_calls := 0
	var outline_circle_calls := 0

	func draw_rect(
		_rect: Rect2,
		_color: Color,
		_filled: bool = true,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		draw_calls += 1

	func draw_line(
		_from: Vector2,
		_to: Vector2,
		_color: Color,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		draw_calls += 1

	func draw_circle(
		_position: Vector2,
		_radius: float,
		_color: Color,
		_filled: bool = true,
		_width: float = -1.0,
		_antialiased: bool = false
	) -> void:
		draw_calls += 1
		if not _filled:
			outline_circle_calls += 1

	func draw_colored_polygon(
		_points: PackedVector2Array,
		_color: Color,
		_uvs: PackedVector2Array = PackedVector2Array(),
		_texture: Texture2D = null
	) -> void:
		draw_calls += 1

	func draw_set_transform(
		_position: Vector2,
		_rotation: float = 0.0,
		_scale: Vector2 = Vector2.ONE
	) -> void:
		pass

	func draw_texture_rect_region(
		_texture: Texture2D,
		_rect: Rect2,
		_src_rect: Rect2,
		_modulate: Color = Color.WHITE,
		_transpose: bool = false,
		_clip_uv: bool = true
	) -> void:
		draw_calls += 1
		texture_region_calls += 1


class PickupOwner:
	extends RefCounted

	var active_item_slots: Array = []
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class PickupGameAudio:
	extends RefCounted

	var starpoint_collect_calls := 0

	func play_starpoint_collect() -> void:
		starpoint_collect_calls += 1


class PickupRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


func _init() -> void:
	_verify_wind_visibility_threshold()
	_verify_route_wind_asset_import_and_frames()
	_verify_calm_draw_gate_skips_models_and_canvas()
	_verify_missing_wind_asset_uses_procedural_fallback()
	_verify_route_wind_visual_density_profiles()
	_verify_calm_wind_visual_zero_payload()
	_verify_weather_wind_reverse_contract()
	_verify_route_wind_bends_flight_laterally()
	_verify_pickup_roll_layout_and_rng()
	_verify_swept_pickup_contact()
	_verify_currency_collection_and_double_consume_guard()
	_verify_mugong_route_scatter_count_scope()
	_verify_currency_feedback_budget_lifetime_and_rng_isolation()
	_verify_active_item_bag_open_and_full_boundaries()
	_verify_wrap_preserves_one_shot_pickups_until_target_cleanup()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(
		_leg_count == EXPECTED_LEG_COUNT,
		"all %d wind/pickup smoke legs must execute" % EXPECTED_LEG_COUNT
	)
	if _failures.is_empty():
		print("tower_route_wind_and_pickup_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_wind_visibility_threshold() -> void:
	_leg_count += 1
	var negligible := {
		"is_windy": true,
		"strength_ratio": TowerAscentRouteWindPolicy.INDICATOR_VISIBLE_STRENGTH_THRESHOLD * 0.5,
	}
	_expect(
		not TowerAscentRouteWindPolicy.is_indicator_visible(
			TowerAscentRouteWindPolicy.calm_model()
		),
		"calm wind must hide the indicator"
	)
	_expect(
		not TowerAscentRouteWindPolicy.is_indicator_visible(negligible),
		"sub-threshold wind must hide the indicator"
	)
	_expect(
		TowerAscentRouteWindPolicy.is_indicator_visible(
			TowerAscentRouteWindPolicy.build_model(-1, 1)
		),
		"the weakest authored route wind must show the indicator"
	)


func _verify_calm_draw_gate_skips_models_and_canvas() -> void:
	_leg_count += 1
	var renderer := TowerAscentFlowRenderer.new()
	var flow := WindFlow.new()
	var canvas := WindCanvas.new()
	renderer.debug_draw_route_wind_from_flow(canvas, flow)
	_expect(flow.gauge_model_calls == 0, "GRT-043: calm wind must not build the gauge model")
	_expect(flow.wind_model_calls == 0, "GRT-043: calm wind must not build the wind draw model")
	_expect(canvas.draw_calls == 0, "GRT-043: calm wind must issue zero wind-indicator draw calls")

	flow.indicator_visible = true
	renderer.debug_draw_route_wind_from_flow(canvas, flow)
	_expect(flow.gauge_model_calls == 1, "visible wind must build one gauge model")
	_expect(flow.wind_model_calls == 1, "visible wind must build one wind draw model")
	_expect(canvas.texture_region_calls == 1, "visible wind must draw one imported atlas frame")


func _verify_route_wind_asset_import_and_frames() -> void:
	_leg_count += 1
	var renderer := TowerAscentFlowRenderer.new()
	var contract: Dictionary = renderer.get_route_wind_vane_asset_contract()
	var asset_path := str(contract.get("path", ""))
	var import_path := asset_path + ".import"
	_expect(FileAccess.file_exists(asset_path), "route wind atlas source PNG must exist")
	_expect(FileAccess.file_exists(import_path), "route wind atlas .import sidecar must exist")
	var import_config := ConfigFile.new()
	var import_error := import_config.load(import_path)
	_expect(import_error == OK, "route wind atlas .import sidecar must parse")
	var ctex_path := str(import_config.get_value("remap", "path", ""))
	_expect(
		ctex_path.ends_with(".ctex") and FileAccess.file_exists(ctex_path),
		"route wind atlas imported .ctex must materialize"
	)
	var debug_state: Dictionary = renderer.get_route_wind_vane_asset_debug_state()
	_expect(bool(debug_state.get("loaded", false)), "route wind atlas must load through the renderer")
	_expect(
		str(debug_state.get("texture_class", "")) == "CompressedTexture2D",
		"route wind atlas must resolve to the imported CompressedTexture2D, not raw PNG fallback"
	)
	_expect(
		Vector2i(debug_state.get("texture_size", Vector2i.ZERO))
		== Vector2i(contract.get("texture_size", Vector2i.ZERO)),
		"route wind atlas texture size must match the declared 7x1 grid"
	)
	_expect(int(contract.get("cols", 0)) == 7, "route wind atlas must declare seven columns")
	_expect(int(contract.get("rows", 0)) == 1, "route wind atlas must declare one row")
	_expect(int(contract.get("frames", 0)) == 7, "route wind atlas must declare seven frames")
	_expect(
		renderer.resolve_route_wind_vane_frame_index(TowerAscentRouteWindPolicy.calm_model())
		== TowerAscentFlowRenderer.ROUTE_WIND_VANE_FRAME_CALM,
		"calm wind must resolve the authored calm atlas frame"
	)
	for direction in [-1, 1]:
		for strength_level in range(1, 4):
			var frame_index := renderer.resolve_route_wind_vane_frame_index(
				TowerAscentRouteWindPolicy.build_model(direction, strength_level)
			)
			_expect(
				frame_index >= 1 and frame_index < 7,
				"every directional strength must resolve an authored atlas frame"
			)


func _verify_missing_wind_asset_uses_procedural_fallback() -> void:
	_leg_count += 1
	var renderer := TowerAscentFlowRenderer.new()
	renderer.debug_set_route_wind_vane_atlas_texture(null)
	var canvas := WindCanvas.new()
	renderer.debug_draw_route_wind_indicator(
		canvas,
		Vector2(380.0, 650.0),
		TowerAscentRouteWindPolicy.build_model(-1, 3)
	)
	_expect(canvas.texture_region_calls == 0, "missing wind art must not issue a texture draw")
	_expect(canvas.draw_calls > 0, "missing wind art must draw the procedural fallback")


func _verify_route_wind_visual_density_profiles() -> void:
	_leg_count += 1
	var weather_renderer := WeatherEventRenderer.new()
	var payload_counts: Array[int] = []
	var rendered_counts: Array[int] = []
	for strength_level in range(1, 4):
		var runtime := TowerAscentRouteServeRuntime.new()
		runtime.begin(
			null,
			null,
			TowerAscentRouteWindPolicy.build_model(1, strength_level)
		)
		for _frame in range(8):
			runtime.update(1.0 / 60.0, [], [])
		var snapshot: Dictionary = runtime.get_wind_visual_snapshot()
		var expected_target := WeatherEventState.get_presentation_wind_particle_target(
			strength_level
		)
		_expect(
			int(snapshot.get("particle_target", 0)) == expected_target,
			"route strength %d must map to weather target %d" % [
				strength_level,
				expected_target,
			]
		)
		_expect(
			int(snapshot.get("particle_count", 0)) == expected_target,
			"route strength %d must materialize its weather payload target" % strength_level
		)
		var draw_snapshot := weather_renderer.build_visual_snapshot(
			runtime.get_wind_visual_state()
		)
		payload_counts.append(int(draw_snapshot.get("particle_count", 0)))
		rendered_counts.append(int(draw_snapshot.get("rendered_particle_count", 0)))
	_expect(payload_counts == [14, 28, 34], "weak, medium, strong payload counts must be distinct")
	_expect(rendered_counts == [14, 28, 32], "weak, medium, strong draw counts must be distinct")
	var renderer_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_route_presentation_renderer.gd"
	)
	_expect(
		renderer_source.contains("_route_wind_effect_renderer.draw_wind_particles"),
		"route wind must reuse the weather renderer instead of copying streak drawing"
	)
	_expect(
		renderer_source.contains("Rect2(Vector2.ZERO, PLAYFIELD_SIZE)")
		or renderer_source.contains("Rect2(0.0, 0.0, width, height)"),
		"GRT-045 route wind must upload a playfield clip rect"
	)


func _verify_calm_wind_visual_zero_payload() -> void:
	_leg_count += 1
	var runtime := TowerAscentRouteServeRuntime.new()
	runtime.begin(null, null, TowerAscentRouteWindPolicy.calm_model())
	for _frame in range(8):
		runtime.update(1.0 / 60.0, [], [])
	var snapshot: Dictionary = runtime.get_wind_visual_snapshot()
	_expect(not bool(snapshot.get("active", true)), "calm route wind visuals must stay inactive")
	_expect(int(snapshot.get("particle_count", -1)) == 0, "GRT-043 calm wind must build zero payloads")
	_expect(
		int(WeatherEventRenderer.new().build_visual_snapshot(
			runtime.get_wind_visual_state()
		).get("rendered_particle_count", -1)) == 0,
		"GRT-043 calm wind must expose zero weather draw candidates"
	)


func _verify_weather_wind_reverse_contract() -> void:
	_leg_count += 1
	var weather := WeatherEventState.new()
	var renderer := WeatherEventRenderer.new()
	weather.force_start_weather_event("breeze", 3, 1)
	for _frame in range(8):
		weather.update(null, null, 1.0 / 60.0)
	var breeze_snapshot := renderer.build_visual_snapshot(weather)
	_expect(
		int(breeze_snapshot.get("particle_count", 0))
		== WeatherEventState.BREEZE_VISUAL_PARTICLE_TARGET,
		"ordinary breeze weather must retain its authored payload count"
	)
	weather.force_start_weather_event("gust", 1, -1)
	for _frame in range(8):
		weather.update(null, null, 1.0 / 60.0)
	var gust_snapshot := renderer.build_visual_snapshot(weather)
	_expect(
		int(gust_snapshot.get("particle_count", 0))
		== WeatherEventState.GUST_VISUAL_PARTICLE_TARGET,
		"ordinary gust weather must retain its authored payload count"
	)
	_expect(weather.get_weather_direction() == -1, "ordinary weather direction must remain authoritative")


func _verify_route_wind_bends_flight_laterally() -> void:
	# 피드백2 6항: the bias-only ruling is reversed — wind now applies a real
	# lateral force, so the drift leg is positive and lateral-only.
	_leg_count += 1
	var calm := TowerAscentRouteServeRuntime.new()
	var strong := TowerAscentRouteServeRuntime.new()
	calm.begin(null, null, TowerAscentRouteWindPolicy.calm_model())
	strong.begin(null, null, TowerAscentRouteWindPolicy.build_model(1, 3))
	var target := Vector2(380.0, 120.0)
	calm.debug_serve_toward(target)
	strong.debug_serve_toward(target)
	calm.update(1.0 / 60.0, [], [])
	strong.update(1.0 / 60.0, [], [])
	_expect(
		strong.get_ball_position().x > calm.get_ball_position().x
		and is_equal_approx(strong.get_ball_position().y, calm.get_ball_position().y),
		"route wind must bend the flying ball downwind, laterally only"
	)


func _verify_pickup_roll_layout_and_rng() -> void:
	_leg_count += 1
	var first := TowerAscentRoutePickupState.new()
	var second := TowerAscentRoutePickupState.new()
	var first_result := _begin_pickup_state(first, 92741)
	var second_result := _begin_pickup_state(second, 92741)
	_expect(bool(first_result.get("accepted", false)), "pickup roll must accept a valid active pool")
	_expect(
		first_result == second_result,
		"same gameplay RNG state must reproduce pickup rewards and layout"
	)
	var pickups: Array[Dictionary] = first.get_pickups()
	var gold_count := _count_pickup_kind(pickups, TowerAscentRoutePickupState.KIND_GOLD)
	var muhon_count := _count_pickup_kind(pickups, TowerAscentRoutePickupState.KIND_MUHON)
	var bag_count := _count_pickup_kind(pickups, TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	_expect(
		gold_count >= TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MIN
		and gold_count <= TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MAX,
		"route entry must roll two to five gold pickups"
	)
	_expect(
		muhon_count >= TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MIN
		and muhon_count <= TowerAscentTuning.TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MAX,
		"route entry must roll two to five Muhon pickups"
	)
	_expect(bag_count == 1, "route entry must roll exactly one active-item bag")
	_expect(first.get_roll_count() == 1, "one route entry must consume one pickup roll")
	for first_index in range(pickups.size()):
		var pickup_kind := str(pickups[first_index].get("kind", ""))
		if pickup_kind == TowerAscentRoutePickupState.KIND_GOLD:
			_expect(
				int(pickups[first_index].get("amount", 0)) == 100,
				"every route gold pickup must own the explicit +100 reward contract"
			)
		elif pickup_kind == TowerAscentRoutePickupState.KIND_MUHON:
			_expect(
				int(pickups[first_index].get("amount", 0)) == 1,
				"the route Muhon reward must remain +1"
			)
		var first_position := _pickup_position(pickups[first_index])
		_expect(
			TowerAscentTuning.TEMP_ROUTE_PICKUP_PLACEMENT_RECT.has_point(first_position),
			"pickup centers must stay in the authored route placement rect"
		)
		for second_index in range(first_index + 1, pickups.size()):
			_expect(
				first_position.distance_to(_pickup_position(pickups[second_index]))
				>= TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_CENTER_GAP - 0.001,
				"pickup centers must preserve the minimum spacing seal"
			)
		for target in _route_targets():
			var target_position: Vector2 = target.get("position", Vector2.ZERO)
			_expect(
				first_position.distance_to(target_position)
				>= TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_TARGET_CENTER_GAP - 0.001,
				"pickups must not overlap route targets"
			)
			_expect(
				_distance_to_segment(
					first_position,
					TowerAscentTuning.TEMP_ROUTE_PICKUP_ROUTE_ORIGIN,
					target_position
				) >= TowerAscentTuning.TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP - 0.001,
				"pickups must not overlap the direct route brush corridor"
			)


func _verify_swept_pickup_contact() -> void:
	_leg_count += 1
	var runtime := TowerAscentRouteServeRuntime.new()
	_expect(
		bool(runtime.begin(null, null, TowerAscentRouteWindPolicy.calm_model()).get(
			"accepted",
			false
		)),
		"fixture route serve must start"
	)
	var pickup := {
		"id": "swept_gold",
		"kind": TowerAscentRoutePickupState.KIND_GOLD,
		"position": Vector2(380.0, 400.0),
		"hit_radius": 20.0,
		"consumed": false,
	}
	var pickups: Array[Dictionary] = [pickup]
	var no_targets: Array[Dictionary] = []
	runtime.debug_serve_toward(Vector2(380.0, 100.0))
	var result: Dictionary = runtime.update(1.0, no_targets, pickups)
	_expect(
		_variant_array(result.get("pickup_ids", [])).has("swept_gold"),
		"a fast ball segment must report the crossed pickup"
	)
	pickup["consumed"] = true
	pickups = [pickup]
	runtime.debug_serve_toward(Vector2(380.0, 100.0))
	result = runtime.update(1.0, no_targets, pickups)
	_expect(
		not _variant_array(result.get("pickup_ids", [])).has("swept_gold"),
		"consumed pickups must not report a second contact"
	)


func _verify_currency_collection_and_double_consume_guard() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var owner := PickupOwner.new()
	var registry := PickupRegistry.new()
	var game_audio := PickupGameAudio.new()
	registry.instances["game_audio"] = game_audio
	_expect(
		flow.ensure_run_started(owner, {
			"run_id": "route-pickup-currency",
			"run_state": {"gold": 10, "muhon": 20},
		}),
		"currency fixture run must start"
	)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var state: Object = flow.get("_route_pickup_state")
	var feedback_state: Object = flow.get("_route_pickup_feedback_state")
	var gameplay_rng_before: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	feedback_state.begin_route(gameplay_rng_before)
	_expect(
		bool(_begin_pickup_state(state, 44331).get("accepted", false)),
		"currency fixture pickups must roll"
	)
	var currency_ids: Array[String] = []
	var gold_count := 0
	var muhon_count := 0
	for pickup in state.get_pickups():
		match str(pickup.get("kind", "")):
			TowerAscentRoutePickupState.KIND_GOLD:
				gold_count += 1
				currency_ids.append(str(pickup.get("id", "")))
			TowerAscentRoutePickupState.KIND_MUHON:
				muhon_count += 1
				currency_ids.append(str(pickup.get("id", "")))
	flow.call("_collect_route_pickup_contacts", currency_ids)
	var balances: Dictionary = flow.get_run_state_snapshot()
	_expect(
		int(balances.get("gold", 0)) == 10 + gold_count * 100,
		"gold contacts must credit +100 each to the run economy immediately"
	)
	_expect(int(balances.get("muhon", 0)) == 20 + muhon_count, "Muhon contacts must update run economy immediately")
	var feedback_models: Array[Dictionary] = feedback_state.get_draw_models()
	var gold_reward_label_count := 0
	for feedback_model in feedback_models:
		if str(feedback_model.get("kind", "")) == TowerAscentRoutePickupState.KIND_GOLD:
			_expect(
				int(feedback_model.get("amount", 0)) == 100
				and str(feedback_model.get("reward_text", "")) == "+100",
				"accepted gold feedback must project the authoritative +100 pickup label"
			)
			gold_reward_label_count += 1
	_expect(gold_reward_label_count == gold_count, "every gold consume must expose one +100 pickup label")
	var feedback_snapshot: Dictionary = feedback_state.get_debug_snapshot()
	_expect(
		int(feedback_snapshot.get("spawn_count", -1)) == currency_ids.size(),
		"every accepted currency consume must spawn exactly one break event"
	)
	_expect(
		game_audio.starpoint_collect_calls == currency_ids.size(),
		"every accepted currency consume must play exactly one collection sound"
	)
	_expect(
		flow.get("_gameplay_rng_state") == gameplay_rng_before,
		"presentation feedback must not advance the authoritative gameplay RNG"
	)
	flow.call("_collect_route_pickup_contacts", currency_ids)
	_expect(
		flow.get_run_state_snapshot() == balances,
		"replayed contact IDs must not double-credit route currency"
	)
	_expect(
		int(feedback_state.get_debug_snapshot().get("spawn_count", -1)) == currency_ids.size()
		and game_audio.starpoint_collect_calls == currency_ids.size(),
		"replayed consumed IDs must spawn no VFX and play no sound"
	)
	flow.call("_finish_vertical_slice")
	_expect(
		state.get_pickups().is_empty()
		and int(feedback_state.get_debug_snapshot().get("event_count", -1)) == 0,
		"run/combat exit must clean route pickups and every live feedback particle"
	)

	var rejected_flow := TowerAscentFlowOwner.new()
	var rejected_owner := PickupOwner.new()
	var rejected_registry := PickupRegistry.new()
	var rejected_audio := PickupGameAudio.new()
	rejected_registry.instances["game_audio"] = rejected_audio
	_expect(
		rejected_flow.ensure_run_started(rejected_owner, {"run_id": "route-pickup-rejected"}),
		"rejected fixture run must start before the feature gate closes"
	)
	rejected_flow.set("_active_owner", rejected_owner)
	rejected_flow.set("_active_registry", rejected_registry)
	var rejected_state: Object = rejected_flow.get("_route_pickup_state")
	var rejected_feedback: Object = rejected_flow.get("_route_pickup_feedback_state")
	_begin_pickup_state(rejected_state, 66221)
	rejected_feedback.begin_route(rejected_flow.get("_gameplay_rng_state"))
	var rejected_gold_id := _first_pickup_id(
		rejected_state.get_pickups(),
		TowerAscentRoutePickupState.KIND_GOLD
	)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	rejected_flow.call("_collect_route_pickup_contacts", [rejected_gold_id])
	_expect(
		not bool(rejected_state.get_pickup(rejected_gold_id).get("consumed", false)),
		"a rejected currency award must leave its pickup available"
	)
	_expect(
		int(rejected_feedback.get_debug_snapshot().get("spawn_count", -1)) == 0
		and rejected_audio.starpoint_collect_calls == 0,
		"a rejected currency award must spawn no VFX and play no sound"
	)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	flow.call("_reset_runtime_state")
	_expect(
		int(feedback_state.get_debug_snapshot().get("event_count", -1)) == 0,
		"flow cancel/reset must clean every live currency fragment"
	)


func _verify_mugong_route_scatter_count_scope() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var owner := PickupOwner.new()
	var registry := PickupRegistry.new()
	var runtime_perk_state := RuntimePerkState.new()
	runtime_perk_state.runtime_skill_levels = {
		"star_detector": 3,
		"gold_digger": 3,
	}
	registry.instances["runtime_perk_state"] = runtime_perk_state
	registry.instances["game_audio"] = PickupGameAudio.new()
	_expect(
		flow.ensure_run_started(owner, {
			"run_id": "route-pickup-mugong-scatter",
			"run_state": {"gold": 10, "muhon": 20},
		}),
		"Mugong route-scatter fixture run must start"
	)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	# 사용자 2026-09-22: 취금결·낙성결의 노드 선택 레인은 접촉 지급량이 아니라 삼라만상과 같은
	# 흩뿌리기 개수 배율이다. 3성 = 금화 +150% (×2.5) / 무혼 +120% (×2.2).
	var kind_scales: Dictionary = flow.call("_route_scatter_kind_count_scales")
	_expect(
		kind_scales.size() == 2
		and is_equal_approx(float(kind_scales.get("gold", 0.0)), 2.5)
		and is_equal_approx(float(kind_scales.get("muhon", 0.0)), 2.2),
		"3-star 취금결/낙성결 must resolve gold ×2.5 and Muhon ×2.2 scatter scales (%s)" % str(kind_scales)
	)
	var seed_value := 44331
	var candidates: Array[Dictionary] = [{
		"name": "gauge_charge",
		"type": "active",
		"chance": 1.0,
	}]
	var base_state := TowerAscentRoutePickupState.new()
	_expect(
		bool(_begin_pickup_state(base_state, seed_value).get("accepted", false)),
		"baseline (unowned) route pickups must roll"
	)
	var state: Object = flow.get("_route_pickup_state")
	var feedback_state: Object = flow.get("_route_pickup_feedback_state")
	var gameplay_rng_before: Dictionary = flow.get("_gameplay_rng_state").duplicate(true)
	feedback_state.begin_route(gameplay_rng_before)
	_expect(
		bool(state.begin(
			{"seed": seed_value, "state": seed_value},
			_route_targets(),
			candidates,
			null,
			TowerAscentTuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH,
			1.0,
			kind_scales
		).get("accepted", false)),
		"Mugong-scaled route pickups must roll"
	)
	var base_pickups: Array[Dictionary] = base_state.get_pickups()
	var scaled_pickups: Array[Dictionary] = state.get_pickups()
	var base_gold := _count_pickup_kind(base_pickups, TowerAscentRoutePickupState.KIND_GOLD)
	var base_muhon := _count_pickup_kind(base_pickups, TowerAscentRoutePickupState.KIND_MUHON)
	var scaled_gold := _count_pickup_kind(scaled_pickups, TowerAscentRoutePickupState.KIND_GOLD)
	var scaled_muhon := _count_pickup_kind(scaled_pickups, TowerAscentRoutePickupState.KIND_MUHON)
	_expect(
		scaled_gold > base_gold
		and scaled_gold == TowerAscentRoutePickupState.scaled_pickup_count(base_gold, 2.5),
		"3-star 취금결 must scatter round(base × 2.5) gold pickups (%d -> %d)" % [base_gold, scaled_gold]
	)
	_expect(
		scaled_muhon > base_muhon
		and scaled_muhon == TowerAscentRoutePickupState.scaled_pickup_count(base_muhon, 2.2),
		"3-star 낙성결 must scatter round(base × 2.2) Muhon pickups (%d -> %d)" % [base_muhon, scaled_muhon]
	)
	_expect(
		_count_pickup_kind(scaled_pickups, TowerAscentRoutePickupState.KIND_ACTIVE_ITEM) == 1,
		"kind scales must not multiply the active-item bag"
	)
	# 미보유 스트림 보존: 기본 픽업(자리·순서·아이템)은 앞쪽에 그대로 있고 추가분은 뒤에 붙는다.
	var prefix_preserved := scaled_pickups.size() >= base_pickups.size()
	for index in range(base_pickups.size()):
		if prefix_preserved and scaled_pickups[index] != base_pickups[index]:
			prefix_preserved = false
	_expect(prefix_preserved, "kind scales must append extras after the unowned base stream")
	# 개당 양은 그대로: 접촉 시 금화 100·무혼 1 을 정확히 한 번 지급한다(지급량 보너스 없음).
	var currency_ids: Array[String] = []
	var expected_gold := 10
	var expected_muhon := 20
	for pickup in scaled_pickups:
		var pickup_kind := str(pickup.get("kind", ""))
		if pickup_kind == TowerAscentRoutePickupState.KIND_GOLD:
			expected_gold += 100
		elif pickup_kind == TowerAscentRoutePickupState.KIND_MUHON:
			expected_muhon += 1
		else:
			continue
		_expect(
			int(pickup.get("amount", 0)) == (100 if pickup_kind == TowerAscentRoutePickupState.KIND_GOLD else 1),
			"Mugong kind scales must leave per-pickup amounts at 100 gold / 1 Muhon"
		)
		currency_ids.append(str(pickup.get("id", "")))
	flow.call("_collect_route_pickup_contacts", currency_ids)
	var contact_balances: Dictionary = flow.get_run_state_snapshot()
	_expect(
		int(contact_balances.get("gold", 0)) == expected_gold
		and int(contact_balances.get("muhon", 0)) == expected_muhon,
		"production contact traversal must credit exactly 100 gold / 1 Muhon per scattered pickup (%s)" % str(contact_balances)
	)
	_expect(
		flow.get("_gameplay_rng_state") == gameplay_rng_before,
		"kind-scaled contact traversal must not advance gameplay RNG"
	)
	# 역방향: 취금결만 보유하면 무혼 개수는 기본 그대로, 미보유면 배율 항목이 없다.
	runtime_perk_state.runtime_skill_levels = {"gold_digger": 1}
	var gold_only_scales: Dictionary = flow.call("_route_scatter_kind_count_scales")
	_expect(
		gold_only_scales.size() == 1 and is_equal_approx(float(gold_only_scales.get("gold", 0.0)), 1.4),
		"1-star 취금결 alone must resolve only the gold ×1.4 scale (%s)" % str(gold_only_scales)
	)
	var gold_only_state := TowerAscentRoutePickupState.new()
	gold_only_state.begin(
		{"seed": seed_value, "state": seed_value},
		_route_targets(),
		candidates,
		null,
		TowerAscentTuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH,
		1.0,
		gold_only_scales
	)
	_expect(
		_count_pickup_kind(gold_only_state.get_pickups(), TowerAscentRoutePickupState.KIND_MUHON) == base_muhon
		and _count_pickup_kind(gold_only_state.get_pickups(), TowerAscentRoutePickupState.KIND_GOLD)
			== TowerAscentRoutePickupState.scaled_pickup_count(base_gold, 1.4),
		"reverse leg: the gold lane must not touch the Muhon scatter count"
	)
	runtime_perk_state.runtime_skill_levels = {}
	_expect(
		(flow.call("_route_scatter_kind_count_scales") as Dictionary).is_empty(),
		"reverse leg: unowned Mugong must resolve no kind scale entries"
	)
	_expect(
		is_equal_approx(TowerAscentRoutePickupState.kind_count_scale(4.0, {"muhon": 2.2}, "muhon"), 8.8)
		and is_equal_approx(TowerAscentRoutePickupState.kind_count_scale(4.0, {"muhon": 2.2}, "gold"), 4.0)
		and is_equal_approx(TowerAscentRoutePickupState.kind_count_scale(0.5, {"gold": 0.5}, "gold"), 1.0),
		"kind_count_scale must multiply 삼라만상 by the kind scale and clamp both at 1.0"
	)


func _verify_currency_feedback_budget_lifetime_and_rng_isolation() -> void:
	_leg_count += 1
	var gameplay_rng_state := {"seed": 915731, "state": 771951}
	var gameplay_rng_before: Dictionary = gameplay_rng_state.duplicate(true)
	var first := TowerAscentRoutePickupFeedbackState.new()
	first.begin_route(gameplay_rng_state)
	first.debug_set_presentation_seed(10101)
	_expect(
		bool(first.spawn(
			TowerAscentRoutePickupFeedbackState.KIND_GOLD,
			Vector2(320.0, 360.0)
		).get("accepted", false)),
		"gold collection feedback must accept a break event"
	)
	var second := TowerAscentRoutePickupFeedbackState.new()
	second.begin_route(gameplay_rng_state)
	second.debug_set_presentation_seed(20202)
	second.spawn(
		TowerAscentRoutePickupFeedbackState.KIND_GOLD,
		Vector2(320.0, 360.0)
	)
	_expect(
		first.get_draw_models() != second.get_draw_models(),
		"independent presentation seeds must vary shard trajectories"
	)
	var frame_zero_position := _first_feedback_fragment_position(first.get_draw_models())
	var first_model: Dictionary = first.get_draw_models().front()
	var first_burst_scale := float(first_model.get("burst_scale", 0.0))
	var first_sparkle_position: Vector2 = (
		(first_model.get("sparkles", []) as Array).front().get("position", Vector2.ZERO)
	)
	first.advance(1.0 / 60.0)
	var frame_one_position := _first_feedback_fragment_position(first.get_draw_models())
	var advanced_model: Dictionary = first.get_draw_models().front()
	_expect(
		frame_one_position.distance_to(frame_zero_position) > 0.01,
		"consecutive 60 Hz frames must show fragment travel"
	)
	_expect(
		float(advanced_model.get("burst_scale", 0.0)) != first_burst_scale
		and ((advanced_model.get("sparkles", []) as Array).front().get(
			"position",
			Vector2.ZERO
		) as Vector2).distance_to(first_sparkle_position) > 0.01,
		"pickup feedback must advance its Tween pop and textured sparkle particles"
	)
	_expect(
		gameplay_rng_state == gameplay_rng_before,
		"presentation seed and fragment updates must leave gameplay RNG input untouched"
	)

	var capped := TowerAscentRoutePickupFeedbackState.new()
	capped.begin_route(gameplay_rng_state)
	for event_index in range(TowerAscentRoutePickupFeedbackState.MAX_EVENTS + 3):
		capped.spawn(
			(
				TowerAscentRoutePickupFeedbackState.KIND_GOLD
				if event_index % 2 == 0
				else TowerAscentRoutePickupFeedbackState.KIND_MUHON
			),
			Vector2(120.0 + float(event_index) * 20.0, 330.0)
		)
	var capped_snapshot: Dictionary = capped.get_debug_snapshot()
	_expect(
		int(capped_snapshot.get("event_count", -1))
		== TowerAscentRoutePickupFeedbackState.MAX_EVENTS,
		"break feedback must enforce its explicit event cap"
	)
	_expect(
		int(capped_snapshot.get("fragment_count", -1))
		== TowerAscentRoutePickupFeedbackState.MAX_FRAGMENTS,
		"break feedback must enforce its explicit fragment cap"
	)
	_expect(
		int(capped_snapshot.get("sparkle_count", -1))
		== TowerAscentRoutePickupFeedbackState.MAX_SPARKLES
		and int(capped_snapshot.get("particle_count", -1))
		== TowerAscentRoutePickupFeedbackState.MAX_PARTICLES,
		"break feedback must cap the complete shard-plus-sparkle particle budget"
	)
	var event_ids: Array = capped_snapshot.get("event_ids", [])
	_expect(
		not event_ids.is_empty() and int(event_ids.front()) == 4,
		"overflow must evict complete oldest events as one contiguous window"
	)
	var unique_fragment_ids := {}
	for fragment_id_variant in capped_snapshot.get("fragment_ids", []):
		var fragment_id := str(fragment_id_variant)
		_expect(
			not fragment_id.is_empty() and not unique_fragment_ids.has(fragment_id),
			"every live fragment must retain a unique stable ID"
		)
		unique_fragment_ids[fragment_id] = true
	var unique_sparkle_ids := {}
	for sparkle_id_variant in capped_snapshot.get("sparkle_ids", []):
		var sparkle_id := str(sparkle_id_variant)
		_expect(
			not sparkle_id.is_empty() and not unique_sparkle_ids.has(sparkle_id),
			"every live sparkle particle must retain a unique stable ID"
		)
		unique_sparkle_ids[sparkle_id] = true

	var feedback_flow := PickupFeedbackFlow.new()
	feedback_flow.feedback_state = capped
	var canvas := WindCanvas.new()
	var renderer := TowerAscentFlowRenderer.new()
	var prewarm_debug: Dictionary = renderer.get_route_collision_fx_prewarm_debug_snapshot()
	_expect(
		bool(prewarm_debug.get("prewarmed", false))
		and bool(prewarm_debug.get("glow_texture_ready", false))
		and bool(prewarm_debug.get("burst_texture_ready", false))
		and bool(prewarm_debug.get("sparkle_texture_ready", false))
		and bool(prewarm_debug.get("halo_shader_ready", false))
		and bool(prewarm_debug.get("piece_shader_ready", false)),
		"route collision textures and shader materials must prewarm before draw"
	)
	var rendered_count := renderer.debug_draw_route_pickup_feedback(
		canvas,
		feedback_flow
	)
	_expect(
		rendered_count == TowerAscentRoutePickupFeedbackState.MAX_FRAGMENTS,
		"the renderer must draw every live sparse shard without stride LOD"
	)
	_expect(
		canvas.outline_circle_calls == 0,
		"pickup break feedback must use filled glow/core/shards, not cheap line circles"
	)
	var draw_debug: Dictionary = renderer.get_route_collision_fx_debug_snapshot()
	_expect(
		str(draw_debug.get("path", "")) == "fallback"
		and int(draw_debug.get("event_count", -1)) == TowerAscentRoutePickupFeedbackState.MAX_EVENTS,
		"headless fake-canvas fallback must still invoke the production collision FX owner"
	)

	capped.advance(TowerAscentRoutePickupFeedbackState.EVENT_LIFETIME_SEC + 0.001)
	_expect(
		int(capped.get_debug_snapshot().get("event_count", -1)) == 0,
		"all pickup feedback must self-clean at its explicit lifetime boundary"
	)
	capped.spawn(
		TowerAscentRoutePickupFeedbackState.KIND_MUHON,
		Vector2(380.0, 330.0)
	)
	capped.clear()
	_expect(
		int(capped.get_debug_snapshot().get("event_count", -1)) == 0,
		"route cancel/transition cleanup must remove every live fragment immediately"
	)


func _verify_active_item_bag_open_and_full_boundaries() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var active_runtime := ActiveItemRuntime.new()
	var registry := PickupRegistry.new()
	registry.instances["active_item_runtime"] = active_runtime

	var open_flow := TowerAscentFlowOwner.new()
	var open_owner := PickupOwner.new()
	open_flow.ensure_run_started(open_owner, {"run_id": "route-bag-open"})
	open_flow.set("_active_owner", open_owner)
	open_flow.set("_active_registry", registry)
	var open_state: Object = open_flow.get("_route_pickup_state")
	_begin_pickup_state(open_state, 55119)
	var open_bag_id := _first_pickup_id(open_state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	open_flow.call("_collect_route_pickup_contacts", [open_bag_id])
	_expect(open_owner.active_item_slots.size() == 1, "an open active slot must receive the route bag item")
	_expect(
		bool(open_state.get_pickup(open_bag_id).get("consumed", false)),
		"accepted route bag must be consumed"
	)

	var full_flow := TowerAscentFlowOwner.new()
	var full_owner := PickupOwner.new()
	full_owner.active_item_slots = [
		{"name": "banana"},
		{"name": "soap"},
		{"name": "grenade"},
	]
	full_flow.ensure_run_started(full_owner, {"run_id": "route-bag-full"})
	full_flow.set("_active_owner", full_owner)
	full_flow.set("_active_registry", registry)
	var full_state: Object = full_flow.get("_route_pickup_state")
	_begin_pickup_state(full_state, 71207)
	var full_bag_id := _first_pickup_id(full_state.get_pickups(), TowerAscentRoutePickupState.KIND_ACTIVE_ITEM)
	full_flow.call("_collect_route_pickup_contacts", [full_bag_id])
	_expect(full_owner.active_item_slots.size() == 3, "a full active inventory must reject route bag overflow")
	_expect(
		not bool(full_state.get_pickup(full_bag_id).get("consumed", false)),
		"a rejected full-slot route bag must remain available on the route screen"
	)


func _verify_wrap_preserves_one_shot_pickups_until_target_cleanup() -> void:
	_leg_count += 1
	var state := TowerAscentRoutePickupState.new()
	_begin_pickup_state(state, 81031)
	var repeated_pickup := {
		"id": "wrap_repeat_gold",
		"kind": TowerAscentRoutePickupState.KIND_GOLD,
		"position": Vector2(380.0, 400.0),
		"hit_radius": 18.0,
		"draw_radius": 12.0,
		"amount": TowerAscentTuning.ROUTE_PICKUP_GOLD_AMOUNT,
		"consumed": false,
	}
	var repeated_pickups: Array[Dictionary] = [repeated_pickup]
	state.set("_pickups", repeated_pickups)
	var runtime := TowerAscentRouteServeRuntime.new()
	runtime.begin(null, null, TowerAscentRouteWindPolicy.calm_model())
	runtime.debug_serve_miss()
	var no_targets: Array[Dictionary] = []
	var status := TowerAscentRouteServeRuntime.STATUS_FLIGHT
	var contact_count := 0
	var wrap_count := 0
	var previous_y := runtime.get_ball_position().y
	for _frame in range(480):
		var result: Dictionary = runtime.update(1.0 / 60.0, no_targets, state.get_pickups())
		status = str(result.get("status", ""))
		for pickup_id in _variant_array(result.get("pickup_ids", [])):
			if str(pickup_id) == "wrap_repeat_gold":
				contact_count += 1
				state.consume(str(pickup_id))
		var current_y := runtime.get_ball_position().y
		if previous_y > 700.0 and current_y < 40.0:
			wrap_count += 1
		previous_y = current_y
	_expect(
		status == TowerAscentRouteServeRuntime.STATUS_FLIGHT
		and runtime.is_ball_in_flight()
		and wrap_count >= 3,
		"fixture bottom wrap must remain in unlimited flight across repeated field passes"
	)
	_expect(
		contact_count == 1,
		"a pickup consumed on the first pass must not be reported on later wraps"
	)
	_expect(
		bool(state.get_pickup("wrap_repeat_gold").get("consumed", false)),
		"the first wrap-pass contact must consume the authoritative pickup"
	)
	_expect(
		state.get_pickups().is_empty(),
		"a consumed pickup must remain filtered from later wrap passes"
	)
	_expect(state.get_roll_count() == 1, "bottom wraps must not reroll route pickups")
	var map_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	).replace("\r\n", "\n")
	_expect(
		map_source.find(
			(
				"_route_serve_runtime.finish_selection()\n"
				+ "\t_route_pickup_state.clear_route()\n"
				+ "\t_route_pickup_feedback_state.clear()"
			)
		) >= 0,
		"target resolution must clear route pickups and fragments at the phase boundary"
	)
	runtime.cancel()
	state.reset()
	_expect(state.get_pickups().is_empty(), "route reset must remove all pickups")
	_expect(state.get_roll_count() == 0, "run reset must reset the pickup roll counter")


func _begin_pickup_state(state: Object, seed_value: int) -> Dictionary:
	var candidates: Array[Dictionary] = [{
		"name": "gauge_charge",
		"type": "active",
		"chance": 1.0,
	}]
	return state.begin(
		{"seed": seed_value, "state": seed_value},
		_route_targets(),
		candidates
	)


func _route_targets() -> Array[Dictionary]:
	return [
		{"id": "left", "position": Vector2(220.0, 150.0), "hit_radius": 36.0},
		{"id": "right", "position": Vector2(540.0, 150.0), "hit_radius": 36.0},
	]


func _count_pickup_kind(pickups: Array[Dictionary], kind: String) -> int:
	var count := 0
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			count += 1
	return count


func _first_pickup_id(pickups: Array[Dictionary], kind: String) -> String:
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			return str(pickup.get("id", ""))
	return ""


func _pickup_position(pickup: Dictionary) -> Vector2:
	var value: Variant = pickup.get("position", Vector2.ZERO)
	return value as Vector2 if value is Vector2 else Vector2.ZERO


func _first_feedback_fragment_position(models: Array[Dictionary]) -> Vector2:
	if models.is_empty():
		return Vector2.INF
	var fragments_variant: Variant = models.front().get("fragments", [])
	if not fragments_variant is Array or (fragments_variant as Array).is_empty():
		return Vector2.INF
	var fragment_variant: Variant = (fragments_variant as Array).front()
	if not fragment_variant is Dictionary:
		return Vector2.INF
	var position_variant: Variant = (fragment_variant as Dictionary).get(
		"position",
		Vector2.INF
	)
	return position_variant as Vector2 if position_variant is Vector2 else Vector2.INF


func _variant_array(value: Variant) -> Array:
	return value as Array if value is Array else []


func _distance_to_segment(point: Vector2, start: Vector2, end: Vector2) -> float:
	var segment := end - start
	if segment.length_squared() <= 0.0001:
		return point.distance_to(start)
	var ratio := clampf(
		(point - start).dot(segment) / segment.length_squared(),
		0.0,
		1.0
	)
	return point.distance_to(start + segment * ratio)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
