extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")
const PerkFusionOutcomeRules := preload("res://scripts/characters/perk_fusion_outcome_rules.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const TowerAscentNodeModalState := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const TowerCardAbsorptionTargetResolver := preload(
	"res://scripts/tower_ascent/tower_card_absorption_target_resolver.gd"
)
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const VictoryLootPhaseState := preload("res://scripts/core/victory_loot_phase_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const STATIC_FPS := 48
const OUTPUT_ROOT := "res://.godot/codex_captures/feedback15_card_fusion_ui"
const EXPECTED_CAPTURE_NAMES: Array[String] = [
	"01_k1_reward_pick_idle_static.png",
	"02_k1_reward_pick_flight_actual_ledger_static.png",
	"03_k23_taiji_idle_labels_static.png",
	"04_k2_taiji_source_card_hover_static.png",
	"05_k2_taiji_target_card_press_static.png",
	"06_k2_taiji_yes_button_hover_static.png",
	"07_k2_taiji_no_button_press_static.png",
	"08_k4_fusion_materials_hover_selected_static.png",
	"09_k5_k6_fusion_confirm_clean_grade_labels_static.png",
	"10_k6_result_tooltips_contact_sheet_static.png",
]
const K6_DISPLAY_NAMES: Array[String] = [
	"주화입마",
	"평정",
	"작은 깨달음",
	"큰 깨달음",
	"득도",
]
const K6_TOOLTIPS: Array[String] = [
	"확률은 낮지만 합일 과정에서 흐름이 어긋나 영구적인 손상을 입을 수도 있습니다",
	"무난히 합일이 이루어졌으나 큰 깨달음이나 진전이 없어 상승무공을 깨우치지 못할수도 있습니다",
	"운기의 흐름을 깨우쳐 상승무공 1개를 체득합니다",
	"하늘의 이치를 깨우쳐 상승무공 2개를 체득합니다",
	"삼라만상의 이치를 깨우쳐 상승무공 3개를 체득합니다",
]


class CaptureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class CaptureReadiness:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class CaptureOwner:
	extends RefCounted

	var selected_character_type := "smasher"


class RewardRuntimeState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {"dash_jump": 1}
	var current_choice_context: Dictionary = {}
	var apply_calls := 0
	var _stats_owner: Object = null
	var _stats_registry_ref: WeakRef = null

	func apply_choice(choice: Dictionary, _owner: Object, _registry: Object) -> bool:
		var choice_id := str(choice.get("id", "")).strip_edges()
		if choice_id.is_empty():
			return false
		apply_calls += 1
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

	func get_runtime_skill_level(perk_id: String) -> int:
		return int(runtime_skill_levels.get(perk_id, 0))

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


class RewardFlowOwner:
	extends RefCounted

	var balances := {"muhon": 20, "gold": 0, "chance_gems": 3}

	func get_reward_pick_context() -> Dictionary:
		return {
			"node_resolution_id": "feedback15-k1-visual-qa",
			"boss_slot_id": "floor_01_dalji",
			"victory_margin_reward": {
				"node_resolution_id": "feedback15-k1-visual-qa:margin",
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
		return {
			"accepted": true,
			"applied": true,
			"balances": balances.duplicate(true),
		}


class RewardOfferBuilder:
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


class ProductionSceneCanvas:
	extends Node2D

	var registry: Object = null
	var view_size := Vector2.ZERO
	var production_draw_count := 0
	var drawer := BattleSceneDrawer.new()

	func _init(registry_value: Object, view_size_value: Vector2) -> void:
		registry = registry_value
		view_size = view_size_value

	func _draw() -> void:
		production_draw_count += 1
		drawer.draw(self, registry, {"view_size": view_size})


class TaijiFlowFixture:
	extends RefCounted

	var modal_state: Object = null
	var renderer := TowerAscentFlowRenderer.new()
	var card_renderer: Object = null
	var icon_renderer: Object = null
	var fullscreen_draw_count := 0

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func get_node_modal_kind() -> String:
		return "taiji_elder"

	func get_node_modal_view_model(view_size: Vector2) -> Dictionary:
		return modal_state.build_view_model(view_size) if modal_state != null else {}

	func get_node_modal_render_context() -> Dictionary:
		return {
			"card_renderer": card_renderer,
			"icon_renderer": icon_renderer,
			"active_item_hud_visuals": null,
			"node_modal_static_hud_lod": BattleRenderQuality.is_fps_cap_lod_active(),
			"node_modal_high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
		}

	func draw(canvas: CanvasItem) -> void:
		renderer.draw(canvas, self)

	func draw_fullscreen_surface(
		canvas: CanvasItem,
		fallback_rect: Rect2 = Rect2(),
		walker_model: Dictionary = {}
	) -> void:
		fullscreen_draw_count += 1
		renderer.draw_fullscreen_surface(canvas, self, fallback_rect, walker_model)


var _failures: Array[String] = []
var _capture_variant := "after_candidate"
var _output_dir := ""
var _captures: Array[String] = []
var _old_max_fps := 0
var _static_lod_capture_count := 0
var _production_draw_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback15 card/fusion visual QA requires a real window")
		_finish(1)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Feedback15 card/fusion visual QA requires a Vulkan rendering device")
		_finish(1)
		return

	_capture_variant = _parse_capture_variant()
	_output_dir = ProjectSettings.globalize_path(
		OUTPUT_ROOT.path_join(_capture_variant)
	)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(_output_dir)
	if mkdir_error != OK:
		_fail("Capture directory could not be created: %d" % mkdir_error)
		_finish(1)
		return

	_old_max_fps = int(Engine.max_fps)
	Engine.max_fps = STATIC_FPS
	BattleRenderQuality.reset_cache_for_test()
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	PerkConversionFlags.debug_set_enabled(true)
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_fail("48 FPS did not activate the production static HUD LOD")

	if _failures.is_empty():
		await _capture_k1_reward_pick()
	if _failures.is_empty():
		await _capture_k2_k3_taiji()
	if _failures.is_empty():
		await _capture_k4_k5_k6_fusion()

	for expected_name: String in EXPECTED_CAPTURE_NAMES:
		if not _captures.has(expected_name):
			_fail("Missing capture marker for %s" % expected_name)
		if not FileAccess.file_exists(_output_dir.path_join(expected_name)):
			_fail("Missing capture file %s" % expected_name)
	if _captures.size() != EXPECTED_CAPTURE_NAMES.size():
		_fail(
			"Expected %d captures, produced %d"
			% [EXPECTED_CAPTURE_NAMES.size(), _captures.size()]
		)
	if _static_lod_capture_count != EXPECTED_CAPTURE_NAMES.size():
		_fail(
			"Every output must be captured under static LOD (%d/%d)"
			% [_static_lod_capture_count, EXPECTED_CAPTURE_NAMES.size()]
		)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		_finish(1)
		return

	print("feedback15_card_fusion_ui_visual_qa: captures=10")
	print("feedback15_card_fusion_ui_visual_qa: sections=k1:2 k23:5 k4:1 k5k6:1 k6:1")
	print(
		"feedback15_card_fusion_ui_visual_qa: production_routes="
		+ "reward_victory_input+drawer taiji_modal_state+fullscreen_drawer "
		+ "fusion_runtime_input+outer_overlay"
	)
	print("feedback15_card_fusion_ui_visual_qa: static_hud_captures=10 fps=48")
	print("feedback15_card_fusion_ui_visual_qa: k6_tooltips=5 reveal=enlightenment internal_keys=preserved")
	print(
		"feedback17_aa_visual_seal: aa1_cards=4 aa2_center_error_le=2 polarity=removed "
		+ "aa3_corner_delta=0 internal_brightness=positive aa4_stack_gaps_ge=8"
	)
	print("feedback15_card_fusion_ui_visual_qa: production_draws=%d" % _production_draw_count)
	print(
		"feedback15_card_fusion_ui_visual_qa: renderer=%s device=%s"
		% [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print("feedback15_card_fusion_ui_visual_qa: output_dir=%s" % _output_dir)
	print("feedback15_card_fusion_ui_visual_qa: ok")
	_finish(0)


func _capture_k1_reward_pick() -> void:
	var flow := RewardFlowOwner.new()
	var runtime_state := RewardRuntimeState.new()
	var catalog := RuntimePerkCatalog.new()
	var card_renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	card_renderer.prewarm_traditional_choice_assets()
	icon_renderer.prewarm_assets()
	var registry := CaptureRegistry.new()
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": card_renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var offer_builder := RewardOfferBuilder.new()
	offer_builder.offer = {
		"accepted": true,
		"boss_slot_id": "floor_01_dalji",
		"offer_generation": 0,
		"choices": [
			_reward_choice("common_swiftness", "신속", 1),
			_reward_choice("megingjord", "메긴요르드", 2),
			_reward_choice("item_luck", "행운", 3),
			_reward_choice("common_bulk_up", "강건", 4),
		],
	}
	var reward_state := TowerRewardPickState.new()
	reward_state.set("_offer_builder", offer_builder)
	if not reward_state.start(CaptureOwner.new(), registry, Callable()):
		_fail("K1 production reward state could not start")
		return
	reward_state.update(1.0)
	var loot_state := VictoryLootPhaseState.new()
	loot_state.active = true
	loot_state.set("_reward_pick_state", reward_state)
	registry.instances["victory_loot_phase_state"] = loot_state

	var idle_render: Dictionary = await _render_registry_frame(registry)
	if not _save_image(
		idle_render.get("image", null),
		EXPECTED_CAPTURE_NAMES[0],
		"K1 idle production reward board"
	):
		return
	_production_draw_count += int(idle_render.get("draw_count", 0))

	var card_rects: Array = reward_state.get_card_rects(Vector2(VIEW_SIZE))
	if card_rects.size() < 1 or not (card_rects[0] is Rect2):
		_fail("K1 reward board did not expose its first production card rect")
		return
	var click := _mouse_click((card_rects[0] as Rect2).get_center())
	if not loot_state.handle_input(click, Vector2(VIEW_SIZE)):
		_fail("K1 click did not traverse VictoryLootPhaseState.handle_input")
		return
	reward_state.update(0.34)
	var flight_model: Dictionary = reward_state.build_view_model(Vector2(VIEW_SIZE))
	var effects: Array = flight_model.get("purchase_absorption_effects", [])
	if effects.size() != 1 or not (effects[0] is Dictionary):
		_fail("K1 purchase did not expose one in-flight acquisition")
		return
	var flight: Dictionary = effects[0]
	_expect(
		str(flight.get("destination_kind", ""))
		== TowerCardAbsorptionTargetResolver.DESTINATION_MUGONG_SLOT,
		"K1 flight did not target the owned Mugong ledger"
	)
	_expect(bool(flight.get("blank_destination_cell", false)), "K1 destination cell was not blanked")
	_expect(bool(flight.get("static_hud_lod", false)), "K1 flight escaped static HUD LOD")
	_expect(int(flight.get("trail_count", -1)) == 1, "K1 static flight did not use one bounded trail")
	_expect(not str(flight.get("target_key", "")).is_empty(), "K1 flight has no actual ledger target key")
	var flight_render: Dictionary = await _render_registry_frame(registry)
	var draw_receipt := card_renderer.get_last_tower_reward_absorption_draw_receipt()
	_expect(int(draw_receipt.get("flight_count", 0)) == 1, "K1 production renderer did not paint the flight")
	_expect(
		int(draw_receipt.get("blanked_target_count", 0)) == 1,
		"K1 production renderer did not blank the destination cell"
	)
	_expect(
		bool(draw_receipt.get("overlay_after_ledger", false)),
		"K1 production renderer did not paint the flight above the ledger"
	)
	if not _failures.is_empty():
		return
	if not _save_image(
		flight_render.get("image", null),
		EXPECTED_CAPTURE_NAMES[1],
		"K1 actual post-purchase ledger-cell flight"
	):
		return
	_production_draw_count += int(flight_render.get("draw_count", 0))
	reward_state.reset()


func _capture_k2_k3_taiji() -> void:
	var catalog := RuntimePerkCatalog.new()
	var card_renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	card_renderer.prewarm_traditional_choice_assets()
	icon_renderer.prewarm_assets()
	var actions: Array[Dictionary] = [
		{"id": "taiji_elder:accept", "label": LanguageSettings.translate("main_menu.yes"), "enabled": true},
		{"id": "taiji_elder:decline", "label": LanguageSettings.translate("main_menu.no"), "enabled": true},
	]
	var modal_state := TowerAscentNodeModalState.new()
	modal_state.open(
		"feedback15-taiji-visual-qa",
		"taiji_elder",
		{"muhon": 20, "gold": 0, "chance_gems": 0},
		actions
	)
	var source_card := _catalog_choice(catalog, "item_luck", "행운", 5)
	var target_card := _catalog_choice(catalog, "megingjord", "메긴요르드", 1)
	if not modal_state.configure_taiji_elder_presentation({
		"source_card": source_card,
		"target_card": target_card,
		"dialogue_lines": [],
		"question": "태극노인의 무공과 교환하시겠습니까?",
	}):
		_fail("K2/K3 Taiji production presentation could not be configured")
		return
	if not modal_state.advance_taiji_elder_dialogue():
		_fail("K2/K3 Taiji presentation did not enter decision phase")
		return
	var flow := TaijiFlowFixture.new()
	flow.modal_state = modal_state
	flow.card_renderer = card_renderer
	flow.icon_renderer = icon_renderer
	var registry := CaptureRegistry.new()
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"tower_ascent_flow_owner": flow,
		"runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": card_renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var idle_model: Dictionary = modal_state.build_view_model(Vector2(VIEW_SIZE))
	var presentation: Dictionary = idle_model.get("taiji_elder_presentation", {})
	_expect(str(presentation.get("source_card_label", "")) == "나의 무공", "K3 source label is not localized")
	_expect(
		str(presentation.get("target_card_label", "")) == "태극노인의 무공",
		"K3 target label is not localized"
	)
	if not _failures.is_empty():
		return
	var idle_render: Dictionary = await _render_registry_frame(registry)
	if not _save_image(
		idle_render.get("image", null),
		EXPECTED_CAPTURE_NAMES[2],
		"K2/K3 Taiji idle and two localized labels"
	):
		return
	_production_draw_count += int(idle_render.get("draw_count", 0))

	var source_rect: Rect2 = presentation.get("source_card_rect", Rect2())
	var target_rect: Rect2 = presentation.get("target_card_rect", Rect2())
	var accept_rect: Rect2 = presentation.get("accept_rect", Rect2())
	var decline_rect: Rect2 = presentation.get("decline_rect", Rect2())
	if not source_rect.has_area() or not target_rect.has_area() or not accept_rect.has_area() or not decline_rect.has_area():
		_fail("K2 Taiji production pointer surfaces have invalid geometry")
		return

	await _capture_taiji_pointer_state(
		modal_state,
		flow,
		registry,
		source_rect.get_center(),
		"taiji_elder:source",
		false,
		EXPECTED_CAPTURE_NAMES[3],
		"K2 source card hover"
	)
	if not _failures.is_empty():
		return
	await _capture_taiji_pointer_state(
		modal_state,
		flow,
		registry,
		target_rect.get_center(),
		"taiji_elder:target",
		true,
		EXPECTED_CAPTURE_NAMES[4],
		"K2 target card hover and press"
	)
	if not _failures.is_empty():
		return
	await _capture_taiji_pointer_state(
		modal_state,
		flow,
		registry,
		accept_rect.get_center(),
		"taiji_elder:accept",
		false,
		EXPECTED_CAPTURE_NAMES[5],
		"K2 yes button hover"
	)
	if not _failures.is_empty():
		return
	await _capture_taiji_pointer_state(
		modal_state,
		flow,
		registry,
		decline_rect.get_center(),
		"taiji_elder:decline",
		true,
		EXPECTED_CAPTURE_NAMES[6],
		"K2 no button hover and press"
	)
	_expect(flow.fullscreen_draw_count > 0, "K2/K3 captures did not traverse fullscreen flow drawing")


func _capture_taiji_pointer_state(
	modal_state: Object,
	flow: Object,
	registry: Object,
	position: Vector2,
	expected_surface_id: String,
	pressed: bool,
	file_name: String,
	detail: String
) -> void:
	modal_state.cancel_pointer_press()
	if not modal_state.update_hover_at_position(position, Vector2(VIEW_SIZE)):
		_fail("Taiji hover input did not hit %s" % expected_surface_id)
		return
	for _frame_index in range(8):
		await process_frame
	if pressed and not modal_state.begin_pointer_press(position, Vector2(VIEW_SIZE)):
		_fail("Taiji press input did not hit %s" % expected_surface_id)
		return
	var model: Dictionary = modal_state.build_view_model(Vector2(VIEW_SIZE))
	var presentation: Dictionary = model.get("taiji_elder_presentation", {})
	var visuals: Dictionary = presentation.get("pointer_visuals", {})
	var visual: Dictionary = visuals.get(expected_surface_id, {})
	_expect(
		str(presentation.get("hovered_pointer_surface_id", "")) == expected_surface_id,
		"Taiji hover state did not retain %s" % expected_surface_id
	)
	_expect(float(visual.get("hover_blend", 0.0)) > 0.0, "Taiji hover blend is absent for %s" % expected_surface_id)
	_expect(
		bool(visual.get("pressed", false)) == pressed,
		"Taiji pressed visual mismatch for %s" % expected_surface_id
	)
	if not _failures.is_empty():
		return
	var render: Dictionary = await _render_registry_frame(registry)
	if not _save_image(render.get("image", null), file_name, detail):
		return
	_production_draw_count += int(render.get("draw_count", 0))
	modal_state.cancel_pointer_press()
	_expect(flow.fullscreen_draw_count > 0, "Taiji state did not traverse public fullscreen renderer")


func _capture_k4_k5_k6_fusion() -> void:
	var runtime_state := RuntimePerkState.new()
	var catalog := RuntimePerkCatalog.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	renderer.prewarm_assets()
	icon_renderer.prewarm_assets()
	var registry := CaptureRegistry.new()
	registry.instances = {
		"battle_scene_readiness_controller": CaptureReadiness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	runtime_state.runtime_skill_levels = {
		"item_luck": 3,
		"common_bulk_up": 5,
		"sensor": 3,
		"shrapnel_armor": 3,
	}
	var fusion_choice := {
		"id": "perk_fusion",
		"name": "무공 합일",
		"is_perk_fusion": true,
		"eligible_sources": [
			"item_luck",
			"common_bulk_up",
			"sensor",
			"shrapnel_armor",
		],
		"offer_lane": "fusion",
		"offer_protected": true,
	}
	if not runtime_state.begin_tower_reward_fusion_modal(fusion_choice, registry):
		_fail("K4 production fusion modal could not start")
		return
	var snapshot: Dictionary = runtime_state.get_perk_fusion_modal_snapshot()
	var layout := PerkFusionModalLayout.new().build_layout(snapshot, Vector2(VIEW_SIZE))
	var candidate_rects: Array = layout.get("candidate_rects", [])
	if candidate_rects.size() != 4 or not (candidate_rects[0] is Rect2) or not (candidate_rects[1] is Rect2):
		_fail("AA1 fusion materials did not expose four candidate card rects")
		return
	if not _click_fusion_runtime(
		runtime_state,
		registry,
		(candidate_rects[0] as Rect2).get_center()
	):
		_fail("K4 first material click did not traverse RuntimePerkState.handle_input")
		return
	runtime_state.handle_input(
		_mouse_motion((candidate_rects[1] as Rect2).get_center()),
		null,
		registry,
		Vector2(VIEW_SIZE)
	)
	snapshot = runtime_state.get_perk_fusion_modal_snapshot()
	_expect(str(snapshot.get("phase", "")) == "materials", "K4 capture left the materials phase")
	_expect(
		(snapshot.get("selected_source_ids", []) as Array).size() == 1,
		"K4 capture did not retain one selected material"
	)
	_expect(int(snapshot.get("highlight_index", -1)) == 1, "K4 second material is not hover-highlighted")
	if not _failures.is_empty():
		return
	var material_render: Dictionary = await _render_registry_frame(registry)
	var fusion_renderer: Object = renderer.get("_perk_fusion_overlay_renderer")
	if fusion_renderer == null or not fusion_renderer.has_method("get_last_material_card_draw_receipt"):
		_fail("K4 outer overlay did not expose its production fusion renderer")
		return
	var material_receipt: Dictionary = fusion_renderer.get_last_material_card_draw_receipt()
	_expect(int(material_receipt.get("canonical_card_count", 0)) == 4, "AA1 did not paint four canonical reward cards")
	_expect(int(material_receipt.get("fallback_card_count", -1)) == 0, "K4 fell back to compact material cards")
	_expect(
		str(material_receipt.get("layout_source", "")) == "tower_reward_card_spec",
		"K4 did not use TowerRewardCardSpec"
	)
	_expect(bool(material_receipt.get("reduced_lod_visible", false)), "K4 cards disappeared under static LOD")
	var measured_description_rects: Array[Rect2] = []
	for card_value: Variant in material_receipt.get("cards", []):
		if not (card_value is Dictionary):
			continue
		var card: Dictionary = card_value as Dictionary
		var card_rect: Rect2 = card.get("card_rect", Rect2())
		_expect(card_rect.size.y >= 230.0, "AA1 live four-card row budget fell below 230px")
		for text_rect_value: Variant in card.get("description_text_rects", []):
			if not (text_rect_value is Rect2):
				continue
			var text_rect := text_rect_value as Rect2
			_expect(card_rect.encloses(text_rect), "AA1 live description glyph bounds escaped their card")
			for prior_rect: Rect2 in measured_description_rects:
				_expect(not text_rect.intersects(prior_rect), "AA1 live description glyph bounds overlap")
			measured_description_rects.append(text_rect)
	_expect(measured_description_rects.size() >= 4, "AA1 did not expose actual description glyph bounds")
	if not _failures.is_empty():
		return
	if not _save_image(
		material_render.get("image", null),
		EXPECTED_CAPTURE_NAMES[7],
		"K4 canonical materials selected and hovered"
	):
		return
	_production_draw_count += int(material_render.get("draw_count", 0))

	_click_fusion_runtime(
		runtime_state,
		registry,
		(candidate_rects[1] as Rect2).get_center()
	)
	snapshot = runtime_state.get_perk_fusion_modal_snapshot()
	layout = PerkFusionModalLayout.new().build_layout(snapshot, Vector2(VIEW_SIZE))
	var confirm_rect: Rect2 = layout.get("confirm_rect", Rect2())
	if not confirm_rect.has_area():
		_fail("K5 fusion confirm button has no production geometry")
		return
	_click_fusion_runtime(
		runtime_state,
		registry,
		confirm_rect.get_center()
	)
	runtime_state.handle_input(
		_mouse_motion(Vector2(-20.0, -20.0)),
		null,
		registry,
		Vector2(VIEW_SIZE)
	)
	snapshot = runtime_state.get_perk_fusion_modal_snapshot()
	_expect(str(snapshot.get("phase", "")) == "confirm", "K5 actual input did not enter confirm phase")
	if not _failures.is_empty():
		return
	var confirm_render: Dictionary = await _render_registry_frame(registry)
	var confirm_receipt: Dictionary = fusion_renderer.get_last_confirm_draw_receipt()
	var outcome_receipt: Dictionary = fusion_renderer.get_last_outcome_hover_draw_receipt()
	_expect(int(confirm_receipt.get("clean_card_count", 0)) == 2, "K5 did not paint two clean confirm scrolls")
	_expect(int(confirm_receipt.get("legacy_option_row_count", -1)) == 0, "K5 painted legacy option rows")
	_expect(int(confirm_receipt.get("legacy_description_row_count", -1)) == 0, "K5 painted legacy descriptions")
	_expect(int(confirm_receipt.get("painted_text_row_count", 0)) == 2, "AA2 scrolls must contain only the two names")
	for card_value: Variant in confirm_receipt.get("cards", []):
		if not (card_value is Dictionary):
			continue
		var confirm_card: Dictionary = card_value as Dictionary
		var icon_rect: Rect2 = confirm_card.get("icon_rect", Rect2())
		var content_center: Vector2 = confirm_card.get("scroll_content_center", Vector2.INF)
		_expect(
			icon_rect.get_center().distance_to(content_center) <= 2.0,
			"AA2 live confirm icon is not centered in its scroll silhouette"
		)
		_expect(
			not bool(confirm_card.get("polarity_label_drawn", true)),
			"AA2 live confirm scroll still paints the polarity label"
		)
	_expect(
		_outcome_display_names(outcome_receipt) == K6_DISPLAY_NAMES,
		"K6 confirmation row does not expose the five renamed grades"
	)
	_expect(
		_count_nonempty_strings(outcome_receipt.get("rare_slot_labels", [])) == 3,
		"K6 confirmation row lost its three rare-slot annotations"
	)
	_expect(
		(outcome_receipt.get("probability_values", []) as Array).size() == 5,
		"K6 confirmation row lost probability values"
	)
	if not _failures.is_empty():
		return
	if not _save_image(
		confirm_render.get("image", null),
		EXPECTED_CAPTURE_NAMES[8],
		"K5 clean confirmation and K6 renamed probability row"
	):
		return
	_production_draw_count += int(confirm_render.get("draw_count", 0))

	await _capture_k6_tooltip_contact_sheet(
		runtime_state,
		registry,
		renderer,
		fusion_renderer,
		confirm_render.get("image", null)
	)


func _capture_k6_tooltip_contact_sheet(
	runtime_state: Object,
	registry: Object,
	renderer: Object,
	fusion_renderer: Object,
	idle_image_value: Variant
) -> void:
	if not (idle_image_value is Image):
		_fail("AA3 idle confirmation frame is unavailable for pixel comparison")
		return
	var idle_image := idle_image_value as Image
	var tooltip_strips: Array[Image] = []
	var internal_keys: Array[String] = []
	for hover_index in range(5):
		var snapshot: Dictionary = runtime_state.get_perk_fusion_modal_snapshot()
		var layout := PerkFusionModalLayout.new().build_layout(snapshot, Vector2(VIEW_SIZE))
		var medallion_rects: Array = layout.get("outcome_medallion_rects", [])
		if medallion_rects.size() != 5 or not (medallion_rects[hover_index] is Rect2):
			_fail("K6 outcome medallion layout does not expose five hit rects")
			return
		var hover_center := (medallion_rects[hover_index] as Rect2).get_center()
		if not runtime_state.handle_input(
			_mouse_motion(hover_center),
			null,
			registry,
			Vector2(VIEW_SIZE)
		):
			_fail("K6 outcome hover %d did not traverse RuntimePerkState.handle_input" % hover_index)
			return
		snapshot = runtime_state.get_perk_fusion_modal_snapshot()
		_expect(
			int(snapshot.get("outcome_hover_index", -1)) == hover_index,
			"K6 flow did not retain hover index %d" % hover_index
		)
		if not _failures.is_empty():
			return
		var hover_render: Dictionary = await _render_registry_frame(registry)
		var image_value: Variant = hover_render.get("image", null)
		if not (image_value is Image):
			_fail("K6 hover %d did not produce a rendered image" % hover_index)
			return
		var hover_receipt: Dictionary = fusion_renderer.get_last_outcome_hover_draw_receipt()
		var outcomes: Array = hover_receipt.get("outcomes", [])
		_expect(int(hover_receipt.get("hover_index", -1)) == hover_index, "K6 renderer hover index drifted")
		_expect(bool(hover_receipt.get("hover_brightness_visible", false)), "K6 hover brightness is absent")
		_expect(not bool(hover_receipt.get("hover_border_visible", true)), "AA3 rectangular hover border is still visible")
		_expect(bool(hover_receipt.get("hover_internal_glow_visible", false)), "AA3 internal hover glow is absent")
		_expect(bool(hover_receipt.get("tooltip_visible", false)), "K6 tooltip is not visible")
		_expect(
			str(hover_receipt.get("tooltip_text", "")) == K6_TOOLTIPS[hover_index],
			"K6 tooltip copy mismatch at grade %d" % hover_index
		)
		_expect(bool(hover_receipt.get("reduced_lod_visible", false)), "K6 tooltip disappeared under static LOD")
		if outcomes.size() == 5 and outcomes[hover_index] is Dictionary:
			internal_keys.append(str((outcomes[hover_index] as Dictionary).get("internal_probability_key", "")))
			var medallion_rect: Rect2 = (outcomes[hover_index] as Dictionary).get(
				"medallion_rect",
				Rect2()
			)
			_expect(
				_medallion_corner_delta(idle_image, image_value as Image, medallion_rect) <= 0.0001,
				"AA3 corner pixels changed outside the hovered medallion silhouette"
			)
			_expect(
				_medallion_internal_brightness_delta(
					idle_image,
					image_value as Image,
					medallion_rect
				) > 0.001,
				"AA3 hovered medallion did not gain internal brightness"
			)
		else:
			internal_keys.append("")
		if not _failures.is_empty():
			return
		var strip := _extract_tooltip_strip(image_value as Image, hover_receipt)
		if strip == null or strip.is_empty():
			_fail("K6 tooltip strip %d could not be extracted" % hover_index)
			return
		tooltip_strips.append(strip)
		_production_draw_count += int(hover_render.get("draw_count", 0))

	var expected_internal_keys: Array[String] = [
		PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		PerkFusionOutcomeRules.OUTCOME_SUCCESS,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3,
	]
	_expect(internal_keys == expected_internal_keys, "K6 display rename changed internal probability keys")
	if not _failures.is_empty():
		return

	var commit_result: Dictionary = runtime_state._confirm_perk_fusion_modal(
		null,
		registry,
		{
			"outcome": 0.90,
			"magnitude": [0.0, 0.0],
			"lane_selection": [0.0],
			"delete": 1.0,
			"byproduct_count": 1.0,
			"byproduct_selection": [0.0, 0.35, 0.70],
			"rare_slot": 1.0,
		}
	)
	if not bool(commit_result.get("accepted", false)):
		_fail("K6 deterministic production commit was rejected")
		return
	var reveal_key := InputEventKey.new()
	reveal_key.pressed = true
	reveal_key.keycode = KEY_ENTER
	reveal_key.physical_keycode = KEY_ENTER
	runtime_state.handle_input(reveal_key, null, registry, Vector2(VIEW_SIZE))
	var reveal_snapshot: Dictionary = runtime_state.get_perk_fusion_modal_snapshot()
	var record: Dictionary = reveal_snapshot.get("committed_record", {})
	var byproducts: Array = record.get("byproducts", [])
	_expect(str(reveal_snapshot.get("phase", "")) == "reveal", "K6 committed result did not enter reveal")
	_expect(
		str(record.get("outcome", "")) == PerkFusionOutcomeRules.OUTCOME_BYPRODUCT,
		"K6 reveal changed the internal byproduct outcome key"
	)
	_expect(byproducts.size() == 3, "K6 deterministic reveal did not create the 득도 grade")
	_expect(
		PerkFusionLocalization.result_grade_display_name(
			str(record.get("outcome", "")),
			byproducts.size()
		) == "득도",
		"K6 reveal does not resolve the 득도 display label"
	)
	if not _failures.is_empty():
		return
	var reveal_render: Dictionary = await _render_registry_frame(registry)
	var reveal_image_value: Variant = reveal_render.get("image", null)
	if not (reveal_image_value is Image):
		_fail("K6 reveal did not produce a rendered image")
		return
	var reveal_receipt: Dictionary = fusion_renderer.get_last_reveal_draw_receipt()
	_expect(
		float(reveal_receipt.get("subtitle_icon_vertical_gap", -1.0)) >= 8.0,
		"AA4 live reveal subtitle still touches the result icon"
	)
	_expect(
		float(reveal_receipt.get("icon_pair_vertical_gap", -1.0)) >= 8.0,
		"AA4 live result icon still touches the source-pair name"
	)
	if not _failures.is_empty():
		return
	var reveal_layout := PerkFusionModalLayout.new().build_layout(
		reveal_snapshot,
		Vector2(VIEW_SIZE)
	)
	var reveal_crop := _extract_reveal_crop(
		reveal_image_value as Image,
		reveal_layout.get("panel_rect", Rect2())
	)
	if reveal_crop == null or reveal_crop.is_empty():
		_fail("K6 reveal crop could not be extracted")
		return
	_production_draw_count += int(reveal_render.get("draw_count", 0))

	var sheet := Image.create(VIEW_SIZE.x, VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.015, 0.012, 0.010, 1.0))
	var cells: Array[Rect2i] = [
		Rect2i(20, 20, 980, 390),
		Rect2i(1020, 20, 980, 390),
		Rect2i(20, 428, 980, 390),
		Rect2i(1020, 428, 980, 390),
		Rect2i(20, 836, 980, 390),
		Rect2i(1020, 836, 980, 390),
	]
	for strip_index in range(tooltip_strips.size()):
		if not _blit_centered(sheet, tooltip_strips[strip_index], cells[strip_index]):
			_fail("K6 tooltip strip %d exceeded its contact-sheet cell" % strip_index)
			return
	if not _blit_centered(sheet, reveal_crop, cells[5]):
		_fail("K6 reveal crop exceeded its contact-sheet cell")
		return
	if not _save_image(
		sheet,
		EXPECTED_CAPTURE_NAMES[9],
		"K6 five production hover tooltips plus deterministic 득도 reveal"
	):
		return
	var outer_fusion_renderer: Object = renderer.get("_perk_fusion_overlay_renderer")
	_expect(outer_fusion_renderer == fusion_renderer, "K6 capture escaped the outer production renderer")


func _render_registry_frame(registry: Object, frame_count: int = 6) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ProductionSceneCanvas.new(registry, Vector2(VIEW_SIZE))
	viewport.add_child(canvas)
	for _frame_index in range(frame_count):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var result := {
		"image": image,
		"draw_count": canvas.production_draw_count,
	}
	viewport.queue_free()
	await process_frame
	return result


func _save_image(image_value: Variant, file_name: String, detail: String) -> bool:
	if not (image_value is Image):
		_fail("Capture %s did not return an Image" % file_name)
		return false
	var image := image_value as Image
	if image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("Capture %s has invalid dimensions" % file_name)
		return false
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_fail("Capture %s escaped static HUD LOD" % file_name)
		return false
	var output_path := _output_dir.path_join(file_name)
	if image.save_png(output_path) != OK:
		_fail("Capture %s could not be saved" % output_path)
		return false
	_captures.append(file_name)
	_static_lod_capture_count += 1
	print(
		"feedback15_card_fusion_ui_capture: %s variant=%s lod=static %s"
		% [output_path, _capture_variant, detail]
	)
	return true


func _extract_tooltip_strip(source: Image, receipt: Dictionary) -> Image:
	var tooltip_rect: Rect2 = receipt.get("tooltip_rect", Rect2())
	var outcomes: Array = receipt.get("outcomes", [])
	var hover_index := int(receipt.get("hover_index", -1))
	if not tooltip_rect.has_area() or hover_index < 0 or hover_index >= outcomes.size():
		return null
	if not (outcomes[hover_index] is Dictionary):
		return null
	var medallion_rect: Rect2 = (outcomes[hover_index] as Dictionary).get("medallion_rect", Rect2())
	if not medallion_rect.has_area():
		return null
	var union_rect := tooltip_rect.merge(medallion_rect)
	union_rect = union_rect.grow(20.0)
	union_rect.position.x -= 180.0
	union_rect.size.x += 360.0
	var crop_rect := _clamped_crop_rect(union_rect, source.get_size(), Vector2i(900, 350))
	return source.get_region(crop_rect) if crop_rect.has_area() else null


func _medallion_corner_delta(idle: Image, hovered: Image, medallion_rect: Rect2) -> float:
	if not medallion_rect.has_area():
		return INF
	var outer := medallion_rect.grow(8.0)
	var corners: Array[Vector2i] = [
		Vector2i(roundi(outer.position.x), roundi(outer.position.y)),
		Vector2i(roundi(outer.end.x), roundi(outer.position.y)),
		Vector2i(roundi(outer.position.x), roundi(outer.end.y)),
		Vector2i(roundi(outer.end.x), roundi(outer.end.y)),
	]
	var maximum_delta := 0.0
	for corner: Vector2i in corners:
		for y_offset in range(-1, 2):
			for x_offset in range(-1, 2):
				var point := corner + Vector2i(x_offset, y_offset)
				if point.x < 0 or point.y < 0 or point.x >= idle.get_width() or point.y >= idle.get_height():
					continue
				var idle_color := idle.get_pixelv(point)
				var hovered_color := hovered.get_pixelv(point)
				maximum_delta = maxf(maximum_delta, _color_delta(idle_color, hovered_color))
	return maximum_delta


func _medallion_internal_brightness_delta(
	idle: Image,
	hovered: Image,
	medallion_rect: Rect2
) -> float:
	if not medallion_rect.has_area():
		return -INF
	var center := Vector2i(
		roundi(medallion_rect.get_center().x),
		roundi(medallion_rect.get_center().y)
	)
	var radius := maxi(2, roundi(minf(medallion_rect.size.x, medallion_rect.size.y) * 0.18))
	var total_delta := 0.0
	var sample_count := 0
	for y_offset in range(-radius, radius + 1, 2):
		for x_offset in range(-radius, radius + 1, 2):
			if Vector2(x_offset, y_offset).length() > float(radius):
				continue
			var point := center + Vector2i(x_offset, y_offset)
			if point.x < 0 or point.y < 0 or point.x >= idle.get_width() or point.y >= idle.get_height():
				continue
			total_delta += (
				hovered.get_pixelv(point).get_luminance()
				- idle.get_pixelv(point).get_luminance()
			)
			sample_count += 1
	return total_delta / float(maxi(1, sample_count))


func _color_delta(left: Color, right: Color) -> float:
	return maxf(
		maxf(absf(left.r - right.r), absf(left.g - right.g)),
		maxf(absf(left.b - right.b), absf(left.a - right.a))
	)


func _extract_reveal_crop(source: Image, panel_rect: Rect2) -> Image:
	if not panel_rect.has_area():
		return null
	var crop := Rect2(panel_rect.position, Vector2(panel_rect.size.x, minf(370.0, panel_rect.size.y)))
	var crop_rect := _clamped_crop_rect(crop.grow(8.0), source.get_size(), Vector2i(950, 370))
	return source.get_region(crop_rect) if crop_rect.has_area() else null


func _clamped_crop_rect(rect: Rect2, image_size: Vector2i, max_size: Vector2i) -> Rect2i:
	var width := mini(max_size.x, maxi(1, int(ceil(rect.size.x))))
	var height := mini(max_size.y, maxi(1, int(ceil(rect.size.y))))
	var center := rect.get_center()
	var x := int(round(center.x - float(width) * 0.5))
	var y := int(round(center.y - float(height) * 0.5))
	x = clampi(x, 0, maxi(0, image_size.x - width))
	y = clampi(y, 0, maxi(0, image_size.y - height))
	return Rect2i(x, y, width, height)


func _blit_centered(destination: Image, source: Image, cell: Rect2i) -> bool:
	if source == null or source.is_empty():
		return false
	var blit_source: Image = source
	if source.get_format() != destination.get_format():
		blit_source = source.duplicate()
		blit_source.convert(destination.get_format())
	var source_size := blit_source.get_size()
	if source_size.x > cell.size.x or source_size.y > cell.size.y:
		return false
	destination.fill_rect(cell, Color(0.028, 0.022, 0.016, 1.0))
	var target := cell.position + Vector2i(
		floori(float(cell.size.x - source_size.x) * 0.5),
		floori(float(cell.size.y - source_size.y) * 0.5)
	)
	destination.blit_rect(blit_source, Rect2i(Vector2i.ZERO, source_size), target)
	return true


func _reward_choice(perk_id: String, display_name: String, cost: int) -> Dictionary:
	return {
		"id": perk_id,
		"icon_id": perk_id,
		"name": display_name,
		"description": "승리 보상 무공",
		"reward_pick_kind": "mugong",
		"reward_pick_mugong_acquisition": true,
		"reward_pick_cost": cost,
		"current_level": 0,
		"next_level": 1,
		"max_level": 5,
		"rarity": "common",
		"icon_color": Color(0.34, 0.78, 0.72),
	}


func _catalog_choice(
	catalog: Object,
	perk_id: String,
	display_name: String,
	level: int
) -> Dictionary:
	var choice: Dictionary = {}
	if catalog != null and catalog.has_method("get_perk_data"):
		var data_value: Variant = catalog.get_perk_data(perk_id)
		if data_value is Dictionary:
			choice = (data_value as Dictionary).duplicate(true)
	choice["id"] = perk_id
	choice["icon_id"] = perk_id
	choice["name"] = display_name
	choice["current_level"] = level
	choice["next_level"] = level
	choice["level_text"] = LanguageSettings.format_mugong_level(level, level)
	return choice


func _mouse_click(position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = position
	return event


func _click_fusion_runtime(
	runtime_state: Object,
	registry: Object,
	position: Vector2
) -> bool:
	var down_consumed := bool(runtime_state.handle_input(
		_mouse_click(position),
		null,
		registry,
		Vector2(VIEW_SIZE)
	))
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = position
	var release_consumed := bool(runtime_state.handle_input(
		release,
		null,
		registry,
		Vector2(VIEW_SIZE)
	))
	return down_consumed and release_consumed


func _mouse_motion(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	return event


func _outcome_display_names(receipt: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for name_value: Variant in receipt.get("display_names", []):
		result.append(str(name_value))
	return result


func _count_nonempty_strings(value: Variant) -> int:
	if not (value is Array):
		return 0
	var count := 0
	for entry_value: Variant in value as Array:
		if not str(entry_value).strip_edges().is_empty():
			count += 1
	return count


func _parse_capture_variant() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-variant="):
			var value := argument.trim_prefix("--capture-variant=").strip_edges()
			if value.is_valid_filename() and not value.is_empty():
				return value
	return "after_candidate"


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	if not _failures.has(message):
		_failures.append(message)


func _finish(exit_code: int) -> void:
	LanguageSettings.set_test_locale_override("")
	PerkConversionFlags.debug_set_enabled(false)
	Engine.max_fps = _old_max_fps
	BattleRenderQuality.reset_cache_for_test()
	quit(exit_code)
