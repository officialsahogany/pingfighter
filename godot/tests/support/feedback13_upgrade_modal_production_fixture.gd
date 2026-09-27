extends RefCounted

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerRewardPickState := preload(
	"res://scripts/tower_ascent/tower_reward_pick_state.gd"
)
const VictoryLootPhaseState := preload(
	"res://scripts/core/victory_loot_phase_state.gd"
)

const DEFAULT_VIEW_SIZE := Vector2(1400.0, 1050.0)


class FixtureOwner:
	extends Node2D

	var current_stage := 1
	var selected_character_type := "smasher"
	var stage1_boss_variant := "dalji"
	var starting_dash_tokens := 1
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_pos := Vector2(302.5, 700.0)
	var redraw_requests := 0
	var production_draw_count := 0
	var registry: Object = null
	var view_size := DEFAULT_VIEW_SIZE
	var drawer := BattleSceneDrawer.new()

	func request_battle_redraw() -> void:
		redraw_requests += 1
		queue_redraw()

	func _draw() -> void:
		production_draw_count += 1
		drawer.draw(self, registry, {"view_size": view_size})


class FixtureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FixtureReadiness:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class FixtureFlowOwner:
	extends RefCounted

	var balances := {"muhon": 30, "gold": 0, "chance_gems": 3}
	var upgrade_costs: Array[int] = []
	var upgrade_targets: Array[int] = []
	var upgrade_calls := 0
	var muhon_waiver_receipt: Dictionary = {}
	var read_only_map_preview_visible := false
	var read_only_map_preview_open_calls := 0

	func get_reward_pick_context() -> Dictionary:
		return {
			"node_resolution_id": "feedback13-v3-production-fixture",
			"boss_slot_id": "floor_01_dalji",
			"victory_margin_reward": {
				"player_score": 7,
				"boss_score": 3,
				"amount": 4,
			},
		}

	func get_run_state_snapshot() -> Dictionary:
		return balances.duplicate(true)

	func apply_reward_pick_upgrade(
		_sequence: int,
		_choice: Dictionary,
		target_level: int,
		cost: int,
		effect_callback: Callable,
		rollback_callback: Callable = Callable()
	) -> Dictionary:
		upgrade_calls += 1
		upgrade_costs.append(cost)
		upgrade_targets.append(target_level)
		var muhon_waived := bool(muhon_waiver_receipt.get("waived", false))
		if not muhon_waived and int(balances.get("muhon", 0)) < cost:
			return {"accepted": false, "applied": false, "reason": "insufficient_muhon"}
		if not effect_callback.is_valid() or not bool(effect_callback.call()):
			if rollback_callback.is_valid():
				rollback_callback.call()
			return {"accepted": false, "applied": false, "reason": "effect_rejected"}
		if muhon_waived:
			return {
				"accepted": true,
				"applied": true,
				"reason": "committed",
				"muhon_waived": true,
				"listed_muhon_cost": cost,
				"charged_muhon_cost": 0,
				"muhon_waiver": muhon_waiver_receipt.duplicate(true),
			}
		balances["muhon"] = int(balances.get("muhon", 0)) - cost
		return {"accepted": true, "applied": true, "reason": "committed"}

	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true}

	# The production map router opens the read-only preview through this owner
	# (battle_tower_map_overlay_input_router.gd::_open_via_flow_owner).
	func open_read_only_map_preview(
		_owner: Object,
		_registry: Object,
		_context: Dictionary = {}
	) -> bool:
		read_only_map_preview_open_calls += 1
		read_only_map_preview_visible = true
		return true

	func is_read_only_map_preview_visible() -> bool:
		return read_only_map_preview_visible


class FixtureOfferBuilder:
	extends RefCounted

	var offer: Dictionary = {}

	func build_offer(
		_context: Dictionary,
		_owner: Object,
		_registry: Object,
		_roll_overrides: Dictionary = {},
		_reroll_counter: int = 0
	) -> Dictionary:
		return offer.duplicate(true)


class NoImportRendererProxy:
	extends RefCounted

	var renderer := RuntimePerkOverlayRenderer.new()

	func prewarm_traditional_choice_assets() -> void:
		renderer.prewarm_traditional_choice_assets()

	func get_tower_reward_upgrade_chrome_status() -> Dictionary:
		return renderer.get_tower_reward_upgrade_chrome_status()

	func prewarm_tower_reward_upgrade_success_fx() -> void:
		renderer.prewarm_tower_reward_upgrade_success_fx()

	func get_tower_reward_upgrade_success_fx_status() -> Dictionary:
		return renderer.get_tower_reward_upgrade_success_fx_status()

	func reset_tower_reward_upgrade_success_fx() -> void:
		renderer.reset_tower_reward_upgrade_success_fx()

	func build_tower_reward_status_interaction_model(
		runtime_state: Object,
		catalog: Object,
		snapshot: Dictionary,
		panel_rect: Rect2,
		reward_hover_preview: Dictionary = {},
		owner_raw_projection: bool = false
	) -> Dictionary:
		return renderer.build_tower_reward_status_interaction_model(
			runtime_state,
			catalog,
			snapshot,
			panel_rect,
			reward_hover_preview,
			owner_raw_projection
		)

	func get_tower_reward_status_cell_at(
		interaction_model: Dictionary,
		position: Vector2,
		require_upgrade_inspectable: bool = true
	) -> Dictionary:
		return renderer.get_tower_reward_status_cell_at(
			interaction_model,
			position,
			require_upgrade_inspectable
		)

	func build_tower_reward_upgrade_layout(
		view_size: Vector2,
		modal_model: Dictionary
	) -> Dictionary:
		return renderer.build_tower_reward_upgrade_layout(view_size, modal_model)

	func get_tower_reward_upgrade_action_at(
		position: Vector2,
		view_size: Vector2,
		modal_model: Dictionary
	) -> String:
		return renderer.get_tower_reward_upgrade_action_at(
			position,
			view_size,
			modal_model
		)

	func count_tower_reward_upgrade_card_deltas(card_model: Dictionary) -> int:
		return renderer.count_tower_reward_upgrade_card_deltas(card_model)

	func draw_tower_reward_pick(
		canvas: CanvasItem,
		view_model: Dictionary,
		runtime_state: Object,
		catalog: Object,
		icon_renderer: Object,
		view_size: Vector2,
		snapshot: Dictionary,
		mouse_pos: Vector2
	) -> void:
		renderer.draw_tower_reward_pick(
			canvas,
			view_model,
			runtime_state,
			catalog,
			icon_renderer,
			view_size,
			snapshot,
			mouse_pos
		)


var view_size := DEFAULT_VIEW_SIZE
var owner: FixtureOwner = null
var registry: FixtureRegistry = null
var flow: FixtureFlowOwner = null
var runtime_state: Object = null
var catalog: Object = null
var renderer_proxy: NoImportRendererProxy = null
var real_icon_renderer: Object = null
var real_icon_prewarm_ids: Array[String] = []
var reward_state: Object = null
var loot_state: Object = null
var input_controller := BattleSceneInputController.new()
var production_input_event_count := 0


func build(
	parent: Node,
	requested_view_size: Vector2 = DEFAULT_VIEW_SIZE,
	use_real_icons: bool = false,
	focused_icon_ids: Array[String] = []
) -> bool:
	view_size = requested_view_size
	owner = FixtureOwner.new()
	owner.view_size = view_size
	registry = FixtureRegistry.new()
	flow = FixtureFlowOwner.new()
	runtime_state = RuntimePerkState.new()
	runtime_state.runtime_skill_levels = {
		"common_swiftness": 2,
		"megingjord": 1,
	}
	runtime_state.item_perk_level_bonus = 1
	catalog = RuntimePerkCatalog.new()
	renderer_proxy = NoImportRendererProxy.new()
	if use_real_icons:
		real_icon_renderer = RuntimePerkIconRenderer.new()
		real_icon_prewarm_ids.clear()
		for icon_id in focused_icon_ids:
			var normalized_id := icon_id.strip_edges()
			if normalized_id.is_empty() or normalized_id in real_icon_prewarm_ids:
				continue
			# has_icon() resolves and caches only the requested production texture.
			# This gives visual QA a focused prewarm without loading the full catalog.
			if not bool(real_icon_renderer.call("has_icon", normalized_id)):
				return false
			real_icon_prewarm_ids.append(normalized_id)
	var offer_builder := FixtureOfferBuilder.new()
	var offer_choice: Dictionary = catalog.get_perk_data("common_bulk_up")
	offer_choice["reward_pick_kind"] = "mugong"
	offer_choice["reward_pick_cost"] = 99
	offer_builder.offer = {
		"accepted": true,
		"boss_slot_id": "floor_01_dalji",
		"offer_generation": 0,
		"choices": [offer_choice],
	}
	registry.instances = {
		"battle_scene_readiness_controller": FixtureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": renderer_proxy,
	}
	reward_state = TowerRewardPickState.new()
	reward_state.set("_offer_builder", offer_builder)
	if not reward_state.start(owner, registry, Callable()):
		return false
	reward_state.update(1.0)
	# The production state owns the full boot prewarm when a renderer is present.
	# Install this already-focused QA renderer only after start so the optional
	# mode cannot accidentally expand its four-ID visual sample to the catalog.
	if real_icon_renderer != null:
		registry.instances["runtime_perk_icon_renderer"] = real_icon_renderer
		reward_state.set("_icon_renderer", real_icon_renderer)
	loot_state = VictoryLootPhaseState.new()
	loot_state.active = true
	loot_state.set("_reward_pick_state", reward_state)
	registry.instances["victory_loot_phase_state"] = loot_state
	owner.registry = registry
	parent.add_child(owner)
	return true


func open_upgrade_via_production_input(perk_id: String = "common_swiftness") -> bool:
	var status_model_value: Variant = reward_state.call(
		"_get_status_interaction_model",
		view_size
	)
	var status_model: Dictionary = (
		status_model_value as Dictionary
		if status_model_value is Dictionary
		else {}
	)
	for cell_value: Variant in status_model.get("cells", []):
		if not (cell_value is Dictionary):
			continue
		var cell := cell_value as Dictionary
		if str(cell.get("canonical_id", "")) != perk_id:
			continue
		var rect: Rect2 = cell.get("rect", Rect2())
		if not rect.has_area():
			return false
		route_mouse_button(rect.get_center(), true)
		return str(get_modal().get("kind", "")) == "upgrade"
	return false


func route_mouse_motion(position: Vector2) -> void:
	production_input_event_count += 1
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	input_controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)


func route_mouse_button(position: Vector2, pressed: bool) -> void:
	production_input_event_count += 1
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	input_controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)


func route_key(keycode: Key) -> void:
	production_input_event_count += 1
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	input_controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)


func get_modal() -> Dictionary:
	var model: Dictionary = reward_state.build_view_model(view_size)
	var modal_value: Variant = model.get("inline_modal", {})
	return (modal_value as Dictionary).duplicate(true) if modal_value is Dictionary else {}


func get_action_center(action: String) -> Vector2:
	var modal := get_modal()
	var layout_value: Variant = modal.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var key := str({
		"back_arrow": "back_arrow_rect",
		"checkbox": "checkbox_rect",
		"back": "back_button_rect",
		"confirm": "confirm_button_rect",
	}.get(action, ""))
	var rect_value: Variant = layout.get(key, Rect2())
	return (rect_value as Rect2).get_center() if rect_value is Rect2 else Vector2(-1.0, -1.0)


func get_production_route_status() -> Dictionary:
	var success_fx_status: Dictionary = {}
	if renderer_proxy != null:
		success_fx_status = renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	return {
		"battle_scene_draw_count": (
			owner.production_draw_count if owner != null else 0
		),
		"battle_scene_input_event_count": production_input_event_count,
		"renderer_last_draw_source": (
			str(renderer_proxy.get_tower_reward_upgrade_chrome_status().get(
				"last_draw_source",
				""
			))
			if renderer_proxy != null
			else ""
		),
		"approved_flame_texture_promoted": bool(success_fx_status.get(
			"approved_flame_texture_promoted",
			false
		)),
		"success_fx_source": str(success_fx_status.get("texture_piece_source", "")),
		"success_fx_cut": str(success_fx_status.get("cut", "")),
		"success_fx_parent_name": str(success_fx_status.get("parent_name", "")),
		"success_fx_visible_piece_roles": success_fx_status.get(
			"visible_piece_roles",
			[]
		),
		"real_icon_renderer": real_icon_renderer != null,
		"reward_state_real_icon_renderer": (
			reward_state != null
			and reward_state.get("_icon_renderer") == real_icon_renderer
		),
		"real_icon_prewarm_ids": real_icon_prewarm_ids.duplicate(),
	}


func dispose() -> void:
	if reward_state != null:
		reward_state.reset()
	if owner != null and is_instance_valid(owner):
		owner.queue_free()
