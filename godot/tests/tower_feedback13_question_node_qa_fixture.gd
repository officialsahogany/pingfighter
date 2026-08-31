extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentMapGenerator := preload(
	"res://scripts/tower_ascent/tower_ascent_map_generator.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentMapIconography := preload(
	"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
)
const TowerNoncombatNodeBackgroundCatalog := preload(
	"res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)

const CAPTURE_SPECS := [
	{"state": "question_map", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "question_map_missing_bitmap", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "dialogue_typing", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "dialogue_missing_bitmap", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "dialogue_revealed", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "exchange_decision", "lod": "static_hud_lod", "max_fps": 60},
	{"state": "question_map", "lod": "high_refresh_lod", "max_fps": 144},
	{"state": "dialogue_typing", "lod": "high_refresh_lod", "max_fps": 144},
	{"state": "dialogue_revealed", "lod": "high_refresh_lod", "max_fps": 144},
	{"state": "exchange_decision", "lod": "high_refresh_lod", "max_fps": 144},
]
const ASSET_MODE_POSITIVE := "positive"
const ASSET_MODE_QUESTION_MISSING := "question_missing"
const ASSET_MODE_TAIJI_MISSING := "taiji_missing"


class FakeOwner:
	extends RefCounted

	var current_stage := 4
	var selected_character_type := "smasher"
	var runtime_perk_levels: Dictionary = {}
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


class FakeUnlockStore:
	extends RefCounted

	var unlocked_ids := {
		"angel_blessing": true,
		"baal_boots": true,
	}

	func is_unlocked(content_type: String, content_id: String) -> bool:
		return (
			content_type == "runtime_perk"
			and bool(unlocked_ids.get(content_id, false))
		)


func begin_contract() -> Dictionary:
	var token := {
		"conversion_enabled": PerkConversionFlags.is_enabled(),
		"max_fps": int(Engine.max_fps),
	}
	PerkConversionFlags.debug_set_enabled(true)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	return token


func end_contract(token: Dictionary) -> void:
	Engine.max_fps = int(token.get("max_fps", 0))
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(bool(token.get(
		"conversion_enabled",
		false
	)))


func build_question_map_flow(
	run_id: String,
	asset_mode: String = ASSET_MODE_POSITIVE
) -> Dictionary:
	var map_seed := TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed(
		"taiji_elder"
	)
	var owner := FakeOwner.new()
	var runtime_perk_state: Object = RuntimePerkState.new()
	runtime_perk_state.runtime_skill_levels = {
		"common_swiftness": 3,
		"common_bulk_up": 2,
		"item_luck": 2,
	}
	var registry := FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": runtime_perk_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"tower_ascent_unlock_store": FakeUnlockStore.new(),
	}
	var flow := TowerAscentFlowOwner.new()
	if asset_mode == ASSET_MODE_QUESTION_MISSING:
		var missing_renderer := TowerAscentFlowRenderer.new()
		missing_renderer.set("_map_iconography", TowerAscentMapIconography.new(
			Callable(self, "_resource_exists_without_question"),
			Callable(self, "_resource_load_texture")
		))
		flow.set("_renderer", missing_renderer)
	elif asset_mode == ASSET_MODE_TAIJI_MISSING:
		flow.set(
			"_noncombat_node_background_catalog",
			TowerNoncombatNodeBackgroundCatalog.new(
				Callable(self, "_resource_exists_without_taiji"),
				Callable(self, "_resource_load_texture")
			)
		)
	registry.instances["tower_ascent_flow_owner"] = flow
	var began := bool(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": run_id,
		"map_seed": map_seed,
		"registry": registry,
	}))
	var question_target_visible := false
	var question_target: Dictionary = {}
	if began:
		for target in flow.get_route_aim_targets():
			if str(target.get("kind", "")) == "question":
				question_target_visible = true
				question_target = (target as Dictionary).duplicate(true)
				break
	return {
		"began": began,
		"arrived": false,
		"question_target_visible": question_target_visible,
		"question_target": question_target,
		"asset_mode": asset_mode,
		"map_seed": map_seed,
		"owner": owner,
		"registry": registry,
		"runtime_perk_state": runtime_perk_state,
		"flow": flow,
		"renderer": flow.get("_renderer"),
		"input_controller": BattleSceneInputController.new(),
		"production_controller_call_count": 0,
	}


func build_arrived_taiji_flow(
	run_id: String,
	asset_mode: String = ASSET_MODE_POSITIVE
) -> Dictionary:
	var bundle := build_question_map_flow(run_id, asset_mode)
	var flow: Object = bundle.get("flow", null)
	var owner: Object = bundle.get("owner", null)
	var arrived := (
		bool(bundle.get("began", false))
		and bool(bundle.get("question_target_visible", false))
		and TowerAscentNodeArrivalTestFixture.advance_to_node_modal(
			flow,
			"question",
			owner,
			"taiji_elder"
		)
	)
	bundle["arrived"] = arrived
	return bundle


func _resource_exists_without_question(path: String) -> bool:
	return (
		path != TowerAscentMapIconography.NODE_ICON_PATH_BY_KIND["question"]
		and ResourceLoader.exists(path, "Texture2D")
	)


func _resource_exists_without_taiji(path: String) -> bool:
	return (
		path != TowerNoncombatNodeBackgroundCatalog.TAIJI_ELDER_BITMAP_PATH
		and ResourceLoader.exists(path, "Texture2D")
	)


func _resource_load_texture(path: String) -> Resource:
	return ResourceLoader.load(path, "Texture2D")


func presentation(flow: Object) -> Dictionary:
	if flow == null:
		return {}
	var value: Variant = flow.get_node_modal_view_model().get(
		"taiji_elder_presentation",
		{}
	)
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func send_pointer_pair(bundle: Dictionary, position: Vector2) -> void:
	send_pointer_press(bundle, position)
	send_pointer_release(bundle, position)


func send_pointer_motion(bundle: Dictionary, position: Vector2) -> void:
	if OS.get_environment("FEEDBACK15_TAIJI_HOVER_REMOVED_ROUTE") == "1":
		return
	var motion := InputEventMouseMotion.new()
	motion.position = position
	_route_production_input(bundle, motion)


func send_pointer_press(bundle: Dictionary, position: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.pressed = true
	_route_production_input(bundle, press)


func send_pointer_release(bundle: Dictionary, position: Vector2) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = position
	release.pressed = false
	_route_production_input(bundle, release)


func send_unarmed_pointer_release(bundle: Dictionary, position: Vector2) -> void:
	send_pointer_release(bundle, position)


func send_key_pair(bundle: Dictionary, keycode: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = keycode
	press.physical_keycode = keycode
	press.pressed = true
	_route_production_input(bundle, press)
	var release := InputEventKey.new()
	release.keycode = keycode
	release.physical_keycode = keycode
	release.pressed = false
	_route_production_input(bundle, release)


func _route_production_input(bundle: Dictionary, event: InputEvent) -> void:
	var controller: Object = bundle.get("input_controller", null)
	var owner: Object = bundle.get("owner", null)
	var registry: Object = bundle.get("registry", null)
	if controller == null or registry == null:
		return
	controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	bundle["production_controller_call_count"] = (
		int(bundle.get("production_controller_call_count", 0)) + 1
	)


func advance_dialogue_to_decision(bundle: Dictionary) -> bool:
	var flow: Object = bundle.get("flow", null)
	for _step in range(16):
		var current := presentation(flow)
		if str(current.get("phase", "")) == "decision":
			return true
		if str(current.get("phase", "")) != "dialogue":
			return false
		var dialogue: Dictionary = current.get("rpg_dialogue", {})
		if bool(dialogue.get("typing", false)):
			send_pointer_pair(bundle, Vector2(380.0, 590.0))
		send_pointer_pair(bundle, Vector2(380.0, 590.0))
	return str(presentation(flow).get("phase", "")) == "decision"


func audit_question_map_separation(seed_count: int) -> Dictionary:
	var generator := TowerAscentMapGenerator.new()
	var question_node_count := 0
	var revealed_event_kind_count := 0
	for seed_offset in range(maxi(0, seed_count)):
		var graph: Dictionary = generator.generate_tower(9203 + seed_offset * 7919)
		for phase_value in graph.get("phases", []):
			if not (phase_value is Dictionary):
				continue
			for node_value in (phase_value as Dictionary).get("nodes", []):
				if not (node_value is Dictionary):
					continue
				var kind := str((node_value as Dictionary).get("kind", ""))
				if kind == "question":
					question_node_count += 1
				elif kind in ["rest", "taiji_elder"]:
					revealed_event_kind_count += 1
	return {
		"seed_count": maxi(0, seed_count),
		"question_node_count": question_node_count,
		"revealed_event_kind_count": revealed_event_kind_count,
	}


func visual_capture_manifest_count() -> int:
	return CAPTURE_SPECS.size()
