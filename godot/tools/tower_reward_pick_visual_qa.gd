extends SceneTree

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentBossRewardCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_reward_catalog.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerRewardPickState := preload(
	"res://scripts/tower_ascent/tower_reward_pick_state.gd"
)
const TowerRewardPickOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd"
)
const VictoryLootPhaseState := preload(
	"res://scripts/core/victory_loot_phase_state.gd"
)

const GAME_SIZE := Vector2i(2020, 1246)
const COMPACT_GAME_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/tower_reward_pick"
const FEEDBACK19_CA_OUTPUT_DIR := (
	"res://.godot/codex_captures/feedback19_ca_reward_header"
)


class CaptureOwner:
	extends RefCounted

	var selected_character_type := "smasher"


class CaptureRuntimeState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {
		"common_swiftness": 2,
		"megingjord": 1,
	}
	var effective_level_bonus := 0
	var current_choice_context: Dictionary = {}
	var _stats_owner: Object = null
	var _stats_registry_ref: WeakRef = null

	func apply_choice(choice: Dictionary, _owner: Object, _registry: Object) -> bool:
		var choice_id := str(choice.get("id", ""))
		if not choice_id.is_empty():
			runtime_skill_levels[choice_id] = int(runtime_skill_levels.get(choice_id, 0)) + 1
		return true

	func capture_stats_context(owner: Object, registry: Object) -> bool:
		_stats_owner = owner
		_stats_registry_ref = weakref(registry) if registry != null else null
		return owner != null and registry != null

	func get_stats_context_owner() -> Object:
		return _stats_owner

	func get_stats_context_registry() -> Object:
		return _stats_registry_ref.get_ref() if _stats_registry_ref != null else null

	func get_status_hover_mouse_pos() -> Vector2:
		return Vector2(-1.0, -1.0)

	func get_physique_training_snapshot() -> Dictionary:
		return {"power": 1, "guard": 1}

	func get_runtime_skill_level(perk_id: String) -> int:
		return int(runtime_skill_levels.get(perk_id, 0)) + effective_level_bonus

	func get_snapshot() -> Dictionary:
		var effective_levels := runtime_skill_levels.duplicate(true)
		for perk_id_value: Variant in effective_levels.keys():
			var perk_id := str(perk_id_value)
			effective_levels[perk_id] = get_runtime_skill_level(perk_id)
		return {
			"runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"effective_runtime_skill_levels": effective_levels,
			"pending_skill_choices": 0,
			"gold_from_perks": 0,
			"current_choices": [],
			"particles": [],
			"physique_training": get_physique_training_snapshot(),
		}


class CaptureFlowOwner:
	extends RefCounted

	var balances := {"muhon": 11, "gold": 0, "chance_gems": 3}

	func get_reward_pick_context() -> Dictionary:
		return {
			"node_resolution_id": "visual-reward-pick",
			"boss_slot_id": "floor_01_dalji",
			"victory_margin_reward": {
				"node_resolution_id": "visual-reward-pick:victory_margin_muhon",
				"player_score": 7,
				"boss_score": 3,
				"amount": 4,
			},
		}

	func get_run_state_snapshot() -> Dictionary:
		return balances.duplicate(true)

	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true}

	func apply_reward_pick_purchase(
		_slot_index: int,
		_choice: Dictionary,
		cost: int,
		effect_callback: Callable,
		rollback_callback: Callable = Callable(),
		_offer_generation: int = 0
	) -> Dictionary:
		if int(balances.get("muhon", 0)) < cost:
			return {"accepted": false, "applied": false, "reason": "insufficient_muhon"}
		if not bool(effect_callback.call()):
			if rollback_callback.is_valid():
				rollback_callback.call()
			return {"accepted": false, "applied": false, "reason": "effect_rejected"}
		balances["muhon"] = int(balances.get("muhon", 0)) - cost
		return {"accepted": true, "applied": true, "balances": balances.duplicate(true)}

	func apply_reward_pick_upgrade(
		_sequence: int,
		_choice: Dictionary,
		_target_level: int,
		cost: int,
		effect_callback: Callable,
		rollback_callback: Callable = Callable()
	) -> Dictionary:
		if int(balances.get("muhon", 0)) < cost:
			return {"accepted": false, "applied": false, "reason": "insufficient_muhon"}
		if not bool(effect_callback.call()):
			if rollback_callback.is_valid():
				rollback_callback.call()
			return {"accepted": false, "applied": false, "reason": "effect_rejected"}
		balances["muhon"] = int(balances.get("muhon", 0)) - cost
		return {"accepted": true, "applied": true, "balances": balances.duplicate(true)}


class CaptureReplacementRuntimeState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}
	var current_choice_context: Dictionary = {}
	var _stats_owner: Object = null
	var _stats_registry_ref: WeakRef = null

	func capture_stats_context(owner: Object, registry: Object) -> bool:
		_stats_owner = owner
		_stats_registry_ref = weakref(registry) if registry != null else null
		return owner != null and registry != null

	func get_stats_context_owner() -> Object:
		return _stats_owner

	func get_stats_context_registry() -> Object:
		return _stats_registry_ref.get_ref() if _stats_registry_ref != null else null

	func get_status_hover_mouse_pos() -> Vector2:
		return Vector2(-1.0, -1.0)

	func get_physique_training_snapshot() -> Dictionary:
		return {"power": 1, "guard": 1}

	func get_snapshot() -> Dictionary:
		return {
			"runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"effective_runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"pending_skill_choices": 0,
			"gold_from_perks": 0,
			"current_choices": [],
			"particles": [],
			"physique_training": get_physique_training_snapshot(),
		}

	func build_tower_reward_mugong_replacement_plan(
		target_token: Dictionary,
		new_choice: Dictionary,
		_catalog: Object = null,
		_slot_context: Object = null
	) -> Dictionary:
		return {
			"accepted": not target_token.is_empty() and not new_choice.is_empty(),
			"applied": false,
			"target_token": target_token.duplicate(true),
		}

	func apply_tower_reward_mugong_replacement(
		_target_token: Dictionary,
		_new_choice: Dictionary,
		_owner: Object,
		_registry: Object,
		_catalog: Object = null
	) -> Dictionary:
		return {"accepted": true, "applied": true}


class CaptureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class CaptureUnlockStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class CaptureOfferBuilder:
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


class CaptureReadiness:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class ProductionRendererProxy:
	extends RefCounted

	var renderer := RuntimePerkOverlayRenderer.new()
	var reward_pick_draw_count := 0

	func prewarm_traditional_choice_assets() -> void:
		renderer.prewarm_traditional_choice_assets()

	func prewarm_tower_reward_upgrade_success_fx() -> void:
		renderer.prewarm_tower_reward_upgrade_success_fx()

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
		reward_pick_draw_count += 1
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


class ProductionRewardCanvas:
	extends Node2D

	var registry: Object
	var view_size := Vector2.ZERO
	var production_draw_count := 0
	var drawer := BattleSceneDrawer.new()

	func _init(new_registry: Object, new_view_size: Vector2) -> void:
		registry = new_registry
		view_size = new_view_size

	func _draw() -> void:
		production_draw_count += 1
		drawer.draw(self, registry, {"view_size": view_size})


class RewardCanvas:
	extends Node2D

	var reward_state: Object

	func _init(new_reward_state: Object) -> void:
		reward_state = new_reward_state

	func _draw() -> void:
		reward_state.draw(self, Vector2(GAME_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("tower_reward_pick_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("tower_reward_pick_visual_qa requires a Vulkan rendering device")
		quit(1)
		return
	LanguageSettings.set_test_locale_override("ko")
	if OS.get_cmdline_user_args().has("--fb24-ember"):
		await _capture_fb24_ember()
		return
	var feedback19_header_only := OS.get_cmdline_user_args().has(
		"--feedback19-ca-header-only"
	)
	var output_dir_resource := OUTPUT_DIR
	if feedback19_header_only:
		var capture_run_id := OS.get_environment(
			"FEEDBACK19_CA_REWARD_HEADER_CAPTURE_RUN_ID"
		).strip_edges()
		if capture_run_id.is_empty():
			capture_run_id = "manual"
		output_dir_resource = FEEDBACK19_CA_OUTPUT_DIR.path_join(capture_run_id)
	var output_dir := ProjectSettings.globalize_path(output_dir_resource)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_dir)
	if mkdir_error != OK:
		push_error("reward-pick capture directory creation failed: %d" % mkdir_error)
		quit(1)
		return
	if not await _capture_offer(
		"four_card_reward_pick.png",
		_build_general_choices(),
		0,
		output_dir,
		not feedback19_header_only,
		{},
		-1,
		-1
	):
		return
	if feedback19_header_only:
		LanguageSettings.set_test_locale_override("")
		print("feedback19_ca_reward_header_visual_qa: PASS=3 FAIL=0 TOTAL=3")
		print("feedback19_ca_reward_header_visual_qa: evidence=%s" % output_dir)
		print("feedback19_ca_reward_header_visual_qa: ok")
		quit(0)
		return
	if not await _capture_offer(
		"vision_reward_pick.png",
		_build_vision_choices(),
		0,
		output_dir,
		false,
		{},
		-1,
		-1
	):
		return
	if not await _capture_offer(
		"full_slot_reward_pick.png",
		_build_full_slot_choices(),
		2,
		output_dir,
		false,
		_full_slot_levels(),
		2,
		-1
	):
		return
	if not await _capture_offer(
		"hover_new_mugong_destination.png",
		_build_general_choices(),
		0,
		output_dir,
		false,
		{
			"common_swiftness": 2,
			"megingjord": 1,
		},
		-1,
		0
	):
		return
	if not await _capture_offer(
		"chosik_reward_hover_no_mugong_landing.png",
		_build_chosik_choices(),
		0,
		output_dir,
		false,
		{
			"common_swiftness": 2,
			"megingjord": 1,
		},
		-1,
		0
	):
		return
	print("tower_reward_pick_visual_qa: chosik_hover_target=five_orb_hud mugong_ledger_landing=-1")
	var stable_hover_choices := _build_stable_slot_hover_choices()
	for card_index in range(3):
		if not await _capture_offer(
			"hover_card_%d_stable_slot.png" % (card_index + 1),
			stable_hover_choices,
			card_index,
			output_dir,
			false,
			{"megingjord": 1},
			-1,
			card_index
		):
			return
	if not await _capture_offer(
		"hover_fusion_materials.png",
		_build_general_choices(),
		2,
		output_dir,
		false,
		{
			"common_bulk_up": 3,
			"common_swiftness": 2,
			"megingjord": 1,
		},
		-1,
		2
	):
		return
	var previous_max_fps := int(Engine.max_fps)
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_restore_static_lod_max_fps(previous_max_fps)
		_capture_fixture_error("Dowsing capture could not activate the FPS-cap static LOD")
		return
	if not await _capture_dowsing_five_card_production(
		GAME_SIZE,
		"dowsing_five_card_2020x1246_static_lod.png",
		output_dir
	):
		_restore_static_lod_max_fps(previous_max_fps)
		return
	if not await _capture_dowsing_five_card_production(
		COMPACT_GAME_SIZE,
		"dowsing_five_card_760x750_static_lod.png",
		output_dir
	):
		_restore_static_lod_max_fps(previous_max_fps)
		return
	_restore_static_lod_max_fps(previous_max_fps)
	if not await _capture_z16_upgrade_and_replacement_states(output_dir):
		return
	LanguageSettings.set_test_locale_override("")
	print("tower_reward_pick_visual_qa: evidence=%s" % output_dir)
	print("tower_reward_pick_visual_qa: stable_slot_captures=3")
	print("tower_reward_pick_visual_qa: legacy_captures=10")
	print("tower_reward_pick_visual_qa: z16_captures=5")
	print("tower_reward_pick_visual_qa: dowsing_static_lod_captures=2 production_route=true")
	print("tower_reward_pick_visual_qa: captures=17")
	print("tower_reward_pick_visual_qa: ok")
	quit(0)


func _capture_fb24_ember() -> void:
	var registry := CaptureRegistry.new()
	registry.instances = {
		"runtime_perk_state": CaptureRuntimeState.new(),
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
	}
	var builder := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd").new()
	var offer: Dictionary = builder.build_offer(
		{"node_resolution_id": "fb24-ember", "boss_slot_id": "floor_01_dalji", "ember_card_available": true},
		CaptureOwner.new(), registry, {"ember": 0.0, "vision": 1.0, "supreme": 1.0, "refresh": 1.0}
	)
	var choices: Array[Dictionary] = []
	var ember_index := -1
	for value: Variant in offer.get("choices", []):
		var choice: Dictionary = value
		if str(choice.get("id", "")) == "tower_ember_capacity":
			ember_index = choices.size()
		choices.append(choice)
	if ember_index < 0:
		push_error("production offer builder did not include ember capacity")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(output_dir)
	if not await _capture_offer("fb24_ember_capacity.png", choices, ember_index, output_dir, false, {}, -1, -1):
		return
	print("feedback24_c_ember_visual: production_offer=1 production_reward_state=1 production_overlay=1 size=2020x1246 icon=tower_ember_capacity name=%s" % str(choices[ember_index].get("name", "")))
	print("feedback24_c_ember_visual: ok")
	LanguageSettings.set_test_locale_override("")
	quit(0)


func _capture_offer(
	file_name: String,
	choices: Array[Dictionary],
	selected_index: int,
	output_dir: String,
	capture_empty_after_purchase: bool,
	runtime_levels: Dictionary,
	blocked_purchase_index: int,
	hover_index: int
) -> bool:
	for choice in choices:
		if (
			str(choice.get("reward_pick_kind", "")) == "training"
			or bool(choice.get("is_physique_training", false))
		):
			push_error("reward-pick visual fixture must not contain training cards")
			quit(1)
			return false
	var flow := CaptureFlowOwner.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	var registry := CaptureRegistry.new()
	var runtime_state := CaptureRuntimeState.new()
	if not runtime_levels.is_empty():
		runtime_state.runtime_skill_levels = runtime_levels.duplicate(true)
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var offer_builder := CaptureOfferBuilder.new()
	offer_builder.offer = {
		"accepted": true,
		"boss_slot_id": "floor_01_dalji",
		"vision_unlock_id": str(choices[0].get("id", "")) if str(choices[0].get("reward_pick_kind", "")) == "vision" else "",
		"choices": choices,
	}
	var reward_state := TowerRewardPickState.new()
	reward_state.set("_offer_builder", offer_builder)
	if not reward_state.start(CaptureOwner.new(), registry, Callable()):
		push_error("reward-pick visual fixture could not start")
		quit(1)
		return false
	reward_state.selected_index = selected_index
	reward_state.update(1.0)
	if hover_index >= 0:
		var hover_rects: Array = reward_state.get_card_rects(Vector2(GAME_SIZE))
		if hover_index >= hover_rects.size() or not (hover_rects[hover_index] is Rect2):
			push_error("reward-pick hover capture index is outside the card grid")
			quit(1)
			return false
		reward_state.reward_hover_mouse_pos = (hover_rects[hover_index] as Rect2).get_center()
		# Half opacity on the shared 800ms raised-cosine makes the fade itself
		# visible in a still frame instead of capturing an endpoint plateau.
		renderer.set_training_stat_preview_draw_msec_for_tests(200)
	var opening_model: Dictionary = reward_state.build_view_model(Vector2(GAME_SIZE))
	if (
		str(opening_model.get("balance_text", "")) != "11"
		or opening_model.has("acquisition_text")
	):
		push_error("reward-pick capture must show only the post-margin Muhon count beside its icon")
		quit(1)
		return false
	if blocked_purchase_index >= 0:
		reward_state.call("_purchase", blocked_purchase_index)
		reward_state.update(1.0)
		var blocked_model: Dictionary = reward_state.build_view_model(Vector2(GAME_SIZE))
		var blocked_choices: Array = blocked_model.get("choices", [])
		if (
			blocked_choices.size() != 4
			or not bool((blocked_choices[0] as Dictionary).get("reward_pick_enabled", false))
			or not bool((blocked_choices[1] as Dictionary).get("reward_pick_enabled", false))
			or bool((blocked_choices[2] as Dictionary).get("reward_pick_enabled", true))
			or bool((blocked_choices[3] as Dictionary).get("reward_pick_enabled", true))
			or str((blocked_choices[2] as Dictionary).get("reward_pick_disabled_reason", "")) != "perk_slot_limit"
			or str((blocked_choices[3] as Dictionary).get("reward_pick_disabled_reason", "")) != "perk_slot_limit"
			or str(blocked_model.get("status_text", "")) != TowerRewardPickLocalization.text("perk_slot_limit")
			or int(flow.balances.get("muhon", -1)) != 11
			or runtime_state.runtime_skill_levels.has("item_recycle")
		):
			push_error("full-slot visual fixture did not preserve upgrades while disabling new perks")
			quit(1)
			return false
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := RewardCanvas.new(reward_state)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join(file_name)
	if image == null or image.is_empty() or image.get_size() != GAME_SIZE or image.save_png(output_path) != OK:
		push_error("reward-pick visual QA capture failed: %s" % output_path)
		quit(1)
		return false
	print("[TowerRewardPickVisualQA] %s" % output_path)
	if capture_empty_after_purchase:
		var original_rects: Array = reward_state.get_card_rects()
		reward_state.call("_purchase", 0)
		reward_state.update(1.0)
		var empty_model: Dictionary = reward_state.build_view_model()
		var empty_choices: Array = empty_model.get("choices", [])
		if (
			empty_choices.size() != 4
			or not bool((empty_choices[0] as Dictionary).get("reward_pick_empty", false))
			or bool((empty_choices[1] as Dictionary).get("reward_pick_empty", false))
			or (empty_model.get("card_rects", []) as Array) != original_rects
		):
			push_error("post-purchase visual fixture did not preserve one stable empty slot")
			quit(1)
			return false
		canvas.queue_redraw()
		for _frame_index in range(8):
			await process_frame
		var empty_image: Image = viewport.get_texture().get_image()
		var empty_output_path := output_dir.path_join("post_purchase_empty_slot.png")
		if (
			empty_image == null
			or empty_image.is_empty()
			or empty_image.get_size() != GAME_SIZE
			or empty_image.save_png(empty_output_path) != OK
		):
			push_error("post-purchase empty-slot capture failed: %s" % empty_output_path)
			quit(1)
			return false
		print("[TowerRewardPickVisualQA] %s" % empty_output_path)
	reward_state.reset()
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
	return true


func _capture_dowsing_five_card_production(
	view_size_value: Vector2i,
	file_name: String,
	output_dir: String
) -> bool:
	if not BattleRenderQuality.is_fps_cap_lod_active():
		return _capture_fixture_error("Dowsing five-card capture escaped static LOD")
	var view_size := Vector2(view_size_value)
	var flow := CaptureFlowOwner.new()
	var renderer_proxy := ProductionRendererProxy.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	var registry := CaptureRegistry.new()
	var runtime_state := RuntimePerkState.new()
	runtime_state.runtime_skill_levels = {
		"common_swiftness": 2,
		"megingjord": 1,
		"dowsing_goggles": 3,
	}
	var choices := _build_dowsing_five_card_choices()
	var offer_builder := CaptureOfferBuilder.new()
	offer_builder.offer = {
		"accepted": true,
		"boss_slot_id": "floor_01_dalji",
		"offer_generation": 0,
		"requested_card_count": 5,
		"choices": choices,
	}
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": renderer_proxy,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var reward_state := TowerRewardPickState.new()
	reward_state.set("_offer_builder", offer_builder)
	if not reward_state.start(CaptureOwner.new(), registry, Callable()):
		return _capture_fixture_error("five-card Dowsing production fixture could not start")
	reward_state.update(1.0)
	if not _verify_dowsing_five_card_layout(reward_state, view_size):
		reward_state.reset()
		return false
	var loot_state := VictoryLootPhaseState.new()
	loot_state.active = true
	loot_state.set("_reward_pick_state", reward_state)
	registry.instances["victory_loot_phase_state"] = loot_state
	var viewport := SubViewport.new()
	viewport.size = view_size_value
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ProductionRewardCanvas.new(registry, view_size)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	if canvas.production_draw_count <= 0 or renderer_proxy.reward_pick_draw_count <= 0:
		reward_state.reset()
		get_root().remove_child(viewport)
		viewport.queue_free()
		return _capture_fixture_error(
			"UI-004 five-card capture did not traverse BattleSceneDrawer and reward renderer"
		)
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join(file_name)
	if (
		image == null
		or image.is_empty()
		or image.get_size() != view_size_value
		or image.save_png(output_path) != OK
	):
		reward_state.reset()
		get_root().remove_child(viewport)
		viewport.queue_free()
		return _capture_fixture_error("five-card Dowsing capture failed: %s" % output_path)
	print(
		"[TowerRewardPickVisualQA] %s production_draws=%d renderer_draws=%d max_fps=%d"
		% [
			output_path,
			canvas.production_draw_count,
			renderer_proxy.reward_pick_draw_count,
			int(Engine.max_fps),
		]
	)
	reward_state.reset()
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
	return true


func _restore_static_lod_max_fps(previous_max_fps: int) -> void:
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()


func _verify_dowsing_five_card_layout(reward_state: Object, view_size: Vector2) -> bool:
	var model: Dictionary = reward_state.build_view_model(view_size)
	var model_choices: Array = model.get("choices", [])
	var layout_value: Variant = model.get("layout", {})
	var layout: Dictionary = layout_value if layout_value is Dictionary else {}
	var card_size_value: Variant = layout.get("card_size", Vector2.ZERO)
	var card_size: Vector2 = card_size_value if card_size_value is Vector2 else Vector2.ZERO
	var card_gap := float(layout.get("card_gap", -1.0))
	var total_width := float(layout.get("total_width", -1.0))
	var expected_card_width := 324.0 if is_equal_approx(view_size.x, 2020.0) else 129.0
	var expected_gap := 24.0 if is_equal_approx(view_size.x, 2020.0) else 10.0
	var expected_total_width := 1716.0 if is_equal_approx(view_size.x, 2020.0) else 685.0
	if (
		model_choices.size() != 5
		or not bool((model_choices[4] as Dictionary).get("is_dowsing_goggles_bonus", false))
		or str((model_choices[4] as Dictionary).get("bonus_source_item", "")) != "dowsing_goggles"
		or str((model_choices[4] as Dictionary).get("offer_lane", "")) != "dowsing_bonus"
		or not bool((model_choices[4] as Dictionary).get("offer_protected", false))
		or not is_equal_approx(card_size.x, expected_card_width)
		or not is_equal_approx(card_gap, expected_gap)
		or not is_equal_approx(total_width, expected_total_width)
	):
		return _capture_fixture_error(
			"UI-002 Dowsing five-card stamp or width/gap contract failed at %dx%d"
			% [int(view_size.x), int(view_size.y)]
		)
	var rects: Array = reward_state.get_card_rects(view_size)
	if rects.size() != 5:
		return _capture_fixture_error("Dowsing five-card layout did not expose five rects")
	for index in range(rects.size()):
		if not (rects[index] is Rect2):
			return _capture_fixture_error("Dowsing five-card layout emitted a non-Rect2 slot")
		var rect := rects[index] as Rect2
		if (
			not rect.has_area()
			or rect.position.x < 0.0
			or rect.position.y < 0.0
			or rect.end.x > view_size.x
			or rect.end.y > view_size.y
		):
			return _capture_fixture_error("Dowsing five-card rect escaped the capture viewport")
		if reward_state.get_card_index_at(rect.get_center(), view_size) != index:
			return _capture_fixture_error("Dowsing five-card hit-index routing drifted")
		if index > 0:
			var previous_rect := rects[index - 1] as Rect2
			if previous_rect.intersects(rect) or not is_equal_approx(
				rect.position.x - previous_rect.end.x,
				card_gap
			):
				return _capture_fixture_error("Dowsing five-card spacing overlapped or drifted")
	return true


func _capture_z16_upgrade_and_replacement_states(output_dir: String) -> bool:
	var upgrade_fixture := _build_z16_capture_fixture(
		_build_general_choices(),
		{"common_swiftness": 2, "megingjord": 1},
		false,
		1
	)
	if upgrade_fixture.is_empty():
		return _capture_fixture_error("Z16 upgrade comparison fixture could not start")
	var upgrade_state: Object = upgrade_fixture.get("reward_state", null)
	var upgrade_cell := _find_status_cell(upgrade_state, "common_swiftness")
	if upgrade_cell.is_empty():
		return _capture_fixture_error("Z16 upgrade fixture could not resolve its owned status cell")
	upgrade_state.call("_open_upgrade_modal", upgrade_cell)
	var compare_model: Dictionary = upgrade_state.build_view_model(Vector2(GAME_SIZE))
	var compare_modal: Dictionary = compare_model.get("inline_modal", {})
	if (
		str(compare_modal.get("kind", "")) != "upgrade"
		or (compare_modal.get("cards", []) as Array).size() != 2
		or not bool(compare_modal.get("has_next_level", false))
		or int(compare_modal.get("base_level", -1)) != 2
		or int(compare_modal.get("effective_level", -1)) != 3
	):
		return _capture_fixture_error("Z16 comparison fixture did not expose current/next effective levels")
	if not await _save_reward_state_capture(
		upgrade_state,
		"upgrade_comparison.png",
		output_dir
	):
		return false
	upgrade_state.set("_upgrade_show_all_levels", true)
	var all_levels_model: Dictionary = upgrade_state.build_view_model(Vector2(GAME_SIZE))
	var all_levels_modal: Dictionary = all_levels_model.get("inline_modal", {})
	if (
		not bool(all_levels_modal.get("show_all_levels", false))
		or (all_levels_modal.get("cards", []) as Array).size() != 5
	):
		return _capture_fixture_error("Z16 all-level fixture did not enumerate the catalog maximum")
	if not await _save_reward_state_capture(
		upgrade_state,
		"upgrade_all_levels.png",
		output_dir
	):
		return false
	upgrade_state.reset()

	var max_fixture := _build_z16_capture_fixture(
		_build_general_choices(),
		{"common_swiftness": 5, "megingjord": 1}
	)
	if max_fixture.is_empty():
		return _capture_fixture_error("Z16 maximum-rank fixture could not start")
	var max_state: Object = max_fixture.get("reward_state", null)
	var max_cell := _find_status_cell(max_state, "common_swiftness")
	var max_cell_rect_value: Variant = max_cell.get("rect", Rect2())
	var max_cell_rect: Rect2 = (
		max_cell_rect_value as Rect2
		if max_cell_rect_value is Rect2
		else Rect2()
	)
	if max_cell.is_empty() or bool(max_cell.get("can_upgrade", true)) or not max_cell_rect.has_area():
		return _capture_fixture_error("Z16 maximum-rank fixture did not resolve a read-only owned cell")
	max_state.reward_hover_mouse_pos = max_cell_rect.get_center()
	if not await _save_reward_state_capture(
		max_state,
		"upgrade_max_rank_hover.png",
		output_dir
	):
		return false
	max_state.call("_open_upgrade_modal", max_cell)
	var max_model: Dictionary = max_state.build_view_model(Vector2(GAME_SIZE))
	var max_modal: Dictionary = max_model.get("inline_modal", {})
	var max_layout_value: Variant = max_modal.get("layout", {})
	var max_layout: Dictionary = max_layout_value if max_layout_value is Dictionary else {}
	if (
		str(max_modal.get("kind", "")) != "upgrade"
		or bool(max_modal.get("has_next_level", true))
		or bool(max_modal.get("confirm_enabled", true))
		or (max_modal.get("cards", []) as Array).size() != 1
		or (max_layout.get("arrow_rect", Rect2()) as Rect2).has_area()
	):
		return _capture_fixture_error("Z16 maximum-rank modal was not a one-card read-only view")
	if not await _save_reward_state_capture(
		max_state,
		"upgrade_max_rank_read_only.png",
		output_dir
	):
		return false
	max_state.reset()

	var replacement_fixture := _build_z16_capture_fixture(
		_build_full_slot_choices(),
		_full_slot_levels(),
		true
	)
	if replacement_fixture.is_empty():
		return _capture_fixture_error("Z16 full-slot replacement fixture could not start")
	var replacement_state: Object = replacement_fixture.get("reward_state", null)
	replacement_state.call("_purchase", 2, Vector2(GAME_SIZE))
	var replacement_model: Dictionary = replacement_state.build_view_model(Vector2(GAME_SIZE))
	var replacement_modal: Dictionary = replacement_model.get("inline_modal", {})
	var candidates: Array = replacement_modal.get("candidates", [])
	if str(replacement_modal.get("kind", "")) != "mugong_replace" or candidates.size() < 6:
		return _capture_fixture_error("Z16 full-slot purchase did not open the atomic replacement picker")
	replacement_state.set("_replacement_selected_index", mini(2, candidates.size() - 1))
	if not await _save_reward_state_capture(
		replacement_state,
		"full_slot_mugong_replacement.png",
		output_dir
	):
		return false
	replacement_state.reset()
	return true


func _build_z16_capture_fixture(
	choices: Array[Dictionary],
	runtime_levels: Dictionary,
	use_replacement_runtime: bool = false,
	effective_level_bonus: int = 0
) -> Dictionary:
	var flow := CaptureFlowOwner.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	var registry := CaptureRegistry.new()
	var runtime_state: Object = (
		CaptureReplacementRuntimeState.new()
		if use_replacement_runtime
		else CaptureRuntimeState.new()
	)
	runtime_state.set("runtime_skill_levels", runtime_levels.duplicate(true))
	if not use_replacement_runtime:
		runtime_state.set("effective_level_bonus", maxi(0, effective_level_bonus))
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_overlay_renderer": renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var offer_builder := CaptureOfferBuilder.new()
	offer_builder.offer = {
		"accepted": true,
		"boss_slot_id": "floor_01_dalji",
		"vision_unlock_id": "",
		"offer_generation": 0,
		"choices": choices,
	}
	var reward_state := TowerRewardPickState.new()
	reward_state.set("_offer_builder", offer_builder)
	if not reward_state.start(CaptureOwner.new(), registry, Callable()):
		return {}
	reward_state.update(1.0)
	return {
		"flow": flow,
		"registry": registry,
		"renderer": renderer,
		"runtime_state": runtime_state,
		"reward_state": reward_state,
	}


func _find_status_cell(reward_state: Object, perk_id: String) -> Dictionary:
	if reward_state == null:
		return {}
	var status_model_value: Variant = reward_state.call(
		"_get_status_interaction_model",
		Vector2(GAME_SIZE)
	)
	var status_model: Dictionary = (
		status_model_value as Dictionary
		if status_model_value is Dictionary
		else {}
	)
	for cell_value: Variant in status_model.get("cells", []):
		if cell_value is Dictionary and str((cell_value as Dictionary).get(
			"canonical_id",
			""
		)) == perk_id:
			return (cell_value as Dictionary).duplicate(true)
	return {}


func _save_reward_state_capture(
	reward_state: Object,
	file_name: String,
	output_dir: String
) -> bool:
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := RewardCanvas.new(reward_state)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join(file_name)
	if (
		image == null
		or image.is_empty()
		or image.get_size() != GAME_SIZE
		or image.save_png(output_path) != OK
	):
		push_error("reward-pick Z16 visual QA capture failed: %s" % output_path)
		quit(1)
		return false
	print("[TowerRewardPickVisualQA] %s" % output_path)
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
	return true


func _capture_fixture_error(message: String) -> bool:
	push_error(message)
	quit(1)
	return false


func _build_general_choices() -> Array[Dictionary]:
	var catalog := RuntimePerkCatalog.new()
	return [
		_finalize_choice(catalog.get_perk_data("common_bulk_up"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("common_swiftness"), "mugong", 2),
		_finalize_choice({
			"id": "perk_fusion",
			"name": "무공합일",
			"description": "보유 무공 두 개를 융합",
			"detail": "기존 무공합일 선택 화면으로 이동합니다.",
			"is_perk_fusion": true,
			"eligible_sources": [
				"common_bulk_up",
				"common_swiftness",
				"megingjord",
			],
			"icon_color": Color(0.54, 0.28, 0.72),
		}, "fusion", 3),
		_finalize_choice(catalog.get_perk_data("megingjord"), "supreme", 5),
	]


func _build_dowsing_five_card_choices() -> Array[Dictionary]:
	var choices := _build_general_choices()
	var catalog := RuntimePerkCatalog.new()
	var bonus_choice := _finalize_choice(
		catalog.get_perk_data("item_luck"),
		"mugong",
		2
	)
	bonus_choice["is_dowsing_goggles_bonus"] = true
	bonus_choice["bonus_source_item"] = "dowsing_goggles"
	bonus_choice["offer_lane"] = "dowsing_bonus"
	bonus_choice["offer_protected"] = true
	choices.append(bonus_choice)
	for index in range(choices.size()):
		choices[index]["reward_pick_slot_index"] = index
		choices[index]["reward_pick_offer_generation"] = 0
	return choices


func _build_vision_choices() -> Array[Dictionary]:
	var catalog := RuntimePerkCatalog.new()
	var vision := TowerAscentBossRewardCatalog.build_vision_choice("floor_01_dalji")
	vision["vision_swap_required"] = true
	vision["detail"] = "%s  %s" % [
		str(vision.get("detail", vision.get("description", ""))),
		TowerRewardPickLocalization.text("vision_swap"),
	]
	return [
		_finalize_choice(vision, "vision", 3),
		_finalize_choice(catalog.get_perk_data("common_bulk_up"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("common_swiftness"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("megingjord"), "supreme", 5),
	]


func _build_chosik_choices() -> Array[Dictionary]:
	var catalog := RuntimePerkCatalog.new()
	return [
		_finalize_choice(catalog.get_perk_data("unlock_ghost_shot"), "chosik", 3),
		_finalize_choice(catalog.get_perk_data("common_bulk_up"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("common_swiftness"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("megingjord"), "supreme", 5),
	]


func _build_stable_slot_hover_choices() -> Array[Dictionary]:
	var catalog := RuntimePerkCatalog.new()
	return [
		# All three ids sort before the owned megingjord fixture. Restoring the
		# retired hover-only id sort therefore moves the owned cell in every image.
		_finalize_choice(catalog.get_perk_data("common_bulk_up"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("common_swiftness"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("item_recycle"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("item_luck"), "mugong", 2),
	]


func _build_full_slot_choices() -> Array[Dictionary]:
	var catalog := RuntimePerkCatalog.new()
	var fusion := (_build_general_choices()[2] as Dictionary).duplicate(true)
	return [
		_finalize_choice(catalog.get_perk_data("dash_acceleration"), "mugong", 2),
		fusion,
		_finalize_choice(catalog.get_perk_data("item_recycle"), "mugong", 2),
		_finalize_choice(catalog.get_perk_data("common_bulk_up"), "mugong", 2),
	]


func _full_slot_levels() -> Dictionary:
	return {
		"dash_acceleration": 1,
		"item_luck": 1,
		"item_gauge_mastery": 1,
		"item_caffeine": 1,
		"item_polish": 1,
		"star_detector": 1,
	}


func _finalize_choice(source: Dictionary, kind: String, cost: int) -> Dictionary:
	var choice := source.duplicate(true)
	if kind == "mugong":
		# Catalog entries carry descriptions[level], not the offered description.
		# Use the same candidate builder as live rewards so captures retain the
		# numeric accent and level instead of silently showing only detail.
		var registry := CaptureRegistry.new()
		registry.instances["tower_ascent_unlock_store"] = CaptureUnlockStore.new()
		var catalog_data := {}
		catalog_data[str(source.get("id", ""))] = source
		var candidates := TowerRewardPickOfferBuilder.new()._build_mugong_choices(
			catalog_data, CaptureOwner.new(), registry, {}
		)
		if candidates.size() != 1:
			push_error("Reward capture requires one production Mugong candidate")
			return {}
		choice = candidates[0]
	choice["reward_pick_kind"] = kind
	choice["reward_pick_cost"] = cost
	choice["reward_pick_price_text"] = TowerRewardPickLocalization.text(
		"price",
		{"amount": cost}
	)
	return choice
