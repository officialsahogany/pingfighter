extends SceneTree

# Windowed Vulkan evidence for the approved Feedback 20 DF-3/DF-4 production
# paths. This harness uses generated in-memory backplates so it never imports or
# mutates the editor-owned project cache while a live editor/game is open.

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const CharacterInfoOverlayValueUtils := preload(
	"res://scripts/hud/character_info_overlay_value_utils.gd"
)
const LingpetHatchStatRollState := preload(
	"res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd"
)
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const LingpetOverflowGuardianSnapshotBuilder := preload(
	"res://scripts/lingpet/lingpet_overflow_guardian_snapshot_builder.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerGuardianSpringOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_offer_builder.gd"
)
const FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")

const VIEW_SIZE := Vector2i(1264, 964)
const OUTPUT_DIR := "res://docs/qa/feedback20_df_guardian_generation_star"
const FLOOR_ONE_LUCKY_MAP_SEED := 4
const FLOOR_ONE_LUCKY_OFFER_INDEX := 2
const FLOOR_ONE_LUCKY_NODE_ID := "feedback20-df-floor1-lucky"


class DictionaryOwner:
	extends RefCounted

	var fields: Dictionary = {}

	func _init(initial: Dictionary = {}) -> void:
		fields = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return fields.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		fields[str(property)] = value
		return true


class OfferLoadoutState:
	extends RefCounted

	var loadout: Dictionary = {}

	func _init(value: Dictionary) -> void:
		loadout = value.duplicate(true)

	func get_stored_loadout(_pet_id: String) -> Dictionary:
		return loadout.duplicate(true)

	func get_loadout(_pet_id: String) -> Dictionary:
		return loadout.duplicate(true)


class ComparisonRuntime:
	extends RefCounted

	var snapshot: Dictionary = {}

	func is_overflow_choice_active() -> bool:
		return true

	func get_overflow_choice_snapshot() -> Dictionary:
		return snapshot.duplicate(true)

	func commit_overflow_replace(_slot_index: int, _owner: Object, _registry: Object) -> bool:
		return true

	func cancel_overflow_choice(_owner: Object, _registry: Object) -> bool:
		return true


class CaptureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class BrowseCaptureFlow:
	extends RefCounted

	var modal_state: Object
	var render_context: Dictionary
	var production_draw_calls := 0
	var renderer: Object = TowerAscentFlowRenderer.new(false)

	func _init(state_value: Object, context_value: Dictionary) -> void:
		modal_state = state_value
		render_context = context_value

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func is_active() -> bool:
		return true

	func get_node_modal_view_model(
		view_size: Vector2 = TowerAscentNodeModalState.BASE_VIEW_SIZE
	) -> Dictionary:
		return modal_state.build_view_model(view_size)

	func get_node_modal_kind() -> String:
		return "guardian_spring"

	func get_node_modal_render_context() -> Dictionary:
		return render_context

	func draw_fullscreen_surface(
		canvas: CanvasItem,
		fallback_rect: Rect2 = Rect2(),
		walker_model: Dictionary = {}
	) -> void:
		production_draw_calls += 1
		renderer.draw_fullscreen_surface(canvas, self, fallback_rect, walker_model)


class CaptureCanvas:
	extends Node2D

	var mode := ""
	var comparison_host: Object
	var comparison_runtime: Object
	var tab_snapshot: Dictionary = {}
	var browse_flow: Object
	var browse_registry: Object
	var browse_evidence_label := ""
	var battle_drawer: Object = BattleSceneDrawer.new()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.045, 0.075), true)
		match mode:
			"compare":
				comparison_host.draw(self, comparison_runtime, Vector2(VIEW_SIZE))
			"tab":
				_draw_tab()
			"browse":
				battle_drawer.draw(self, browse_registry, {
					"width": float(VIEW_SIZE.x),
					"height": float(VIEW_SIZE.y),
					"pillar_width": 0.0,
					"view_size": Vector2(VIEW_SIZE),
					"context_owner": self,
				})
				if browse_evidence_label != "":
					draw_rect(Rect2(236.0, 604.0, 792.0, 71.0), Color(0.025, 0.08, 0.07, 0.96), true)
					draw_rect(Rect2(236.0, 604.0, 792.0, 71.0), Color(0.80, 0.73, 0.42, 0.92), false, 2.0)
					draw_string(
						FONT,
						Vector2(260.0, 647.0),
						browse_evidence_label,
						HORIZONTAL_ALIGNMENT_LEFT,
						-1.0,
						20,
						Color(1.0, 0.93, 0.68)
					)

	func _draw_tab() -> void:
		draw_string(
			FONT,
			Vector2(36.0, 48.0),
			"TAB · 캐릭터 정보 / 수호령",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			24,
			Color(0.84, 0.96, 1.0)
		)
		CharacterInfoOverlayLingpetPresenter.draw_panel(
			self,
			FONT,
			Rect2(286.0, 72.0, 692.0, 832.0),
			tab_snapshot,
			Vector2(-1000.0, -1000.0),
			{},
			[],
			[],
			[],
			[],
			{},
			{},
			null,
			Color(0.055, 0.085, 0.13, 0.98),
			Color(0.28, 0.62, 0.76, 0.80),
			Color(0.035, 0.055, 0.09, 0.96),
			Color(0.50, 0.96, 0.76),
			Color(0.48, 0.56, 0.66),
			Color(0.42, 0.84, 1.0),
			Color(1.0, 0.78, 0.34),
			Color(0.68, 0.76, 0.84),
			Color(0.075, 0.11, 0.16),
			32,
			1.18,
			Callable(),
			3,
			0.0
		)


var _viewport: SubViewport
var _canvas: CaptureCanvas


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback20_df_guardian_star_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback20_df_guardian_star_visual_qa requires Vulkan")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create Feedback 20 DF capture directory")
		quit(1)
		return
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_viewport.add_child(_canvas)

	var builder: Object = TowerGuardianSpringOfferBuilder.new()
	var comparison_offer: Dictionary = builder.build_offer_for_tests(
		"maribo", 5, 20260902, "feedback20-df-visual-compare", 0
	)
	var replacement := _build_replacement_snapshot(comparison_offer)
	replacement["art_path"] = "qa://guardian-art"
	var current := replacement.duplicate(true)
	current["display_name"] = "현재 마리보"
	current["guardian_star_rating"] = 1
	current["guardian_quality_score"] = 0.0
	current["guardian_price_gold"] = 0
	var comparison_runtime := ComparisonRuntime.new()
	comparison_runtime.snapshot = {
		"active": true,
		"compare_only": true,
		"pending_pet_id": str(comparison_offer.get("pet_id", "")),
		"current_guardian": current,
		"replacement_guardian": replacement,
	}
	_canvas.comparison_host = LingpetOverflowChoiceOverlayHost.new()
	_canvas.comparison_host.set("_pet_art_cache", {
		"qa://guardian-art": _solid_texture(Vector2i(128, 128), Color(0.20, 0.52, 0.46, 1.0)),
	})
	_canvas.comparison_runtime = comparison_runtime
	_canvas.mode = "compare"
	var compare_image := await _capture("spring_compare_five_rows_star_price.png")

	_canvas.tab_snapshot = _build_tab_snapshot(comparison_offer)
	_canvas.mode = "tab"
	var tab_image := await _capture("character_info_tab_guardian_star.png")

	var lucky_offers: Array[Dictionary] = builder.build_browse_offers(
		FLOOR_ONE_LUCKY_MAP_SEED,
		FLOOR_ONE_LUCKY_NODE_ID,
		0,
		1,
		[]
	)
	if lucky_offers.size() <= FLOOR_ONE_LUCKY_OFFER_INDEX:
		push_error("fixed floor-one lucky offer index is missing")
		quit(1)
		return
	var lucky_offer: Dictionary = lucky_offers[FLOOR_ONE_LUCKY_OFFER_INDEX]
	var lucky_loadout: Dictionary = lucky_offer.get("loadout", {}) as Dictionary
	if int(lucky_loadout.get("active_skill_level", 0)) != 3:
		push_error("fixed floor-one seed no longer produces primary active Lv.3")
		quit(1)
		return
	var spring_node: Object = TowerAscentGuardianSpringNode.new()
	var actions: Array[Dictionary] = spring_node._build_browse_candidate_actions(
		lucky_offers,
		{"gold": 99999}
	)
	for action in actions:
		var payload: Dictionary = action.get("payload", {}) as Dictionary
		var choice: Dictionary = payload.get("choice", {}) as Dictionary
		choice["guardian_portrait_path"] = ""
		payload["choice"] = choice
		action["payload"] = payload
	var modal: Object = TowerAscentNodeModalState.new()
	modal.open("feedback20-df-floor1-lucky", "guardian_spring", {"gold": 99999, "muhon": 0}, actions)
	modal.configure_guardian_spring_presentation(true)
	modal.reveal_guardian_spring_menu()
	var action_rects: Array = modal.get_action_rects(Vector2(VIEW_SIZE))
	modal.update_hover_at_position(
		(action_rects[FLOOR_ONE_LUCKY_OFFER_INDEX] as Rect2).get_center(),
		Vector2(VIEW_SIZE)
	)
	var browse_flow := BrowseCaptureFlow.new(modal, {
		"guardian_spring_presentation_assets": _build_synthetic_spring_assets(),
	})
	var browse_registry := CaptureRegistry.new()
	browse_registry.instances["tower_ascent_flow_owner"] = browse_flow
	_canvas.browse_flow = browse_flow
	_canvas.browse_registry = browse_registry
	_canvas.browse_evidence_label = "고정 시드 4 · 1층 · 백린 주 능력 Lv.3 · 별 %d · %d 금화" % [
		int(lucky_offer.get("guardian_star_rating", 0)),
		int(lucky_offer.get("price_gold", 0)),
	]
	_canvas.mode = "browse"
	var lucky_image := await _capture("floor1_fixed_seed_primary_lv3_card.png")

	if (
		_count_non_background_pixels(compare_image) < 18000
		or _count_non_background_pixels(tab_image) < 12000
		or _count_non_background_pixels(lucky_image) < 18000
		or browse_flow.production_draw_calls <= 0
	):
		push_error("one or more Feedback 20 DF captures did not traverse visible production drawing")
		quit(1)
		return
	print("feedback20_df_guardian_star_visual_qa: DISPLAY=%s RENDERER=%s" % [
		DisplayServer.get_name(), RenderingServer.get_current_rendering_method(),
	])
	print("feedback20_df_guardian_star_visual_qa: FLOOR1_SEED=%d INDEX=%d PET=%s ACTIVE_LV=3 STAR=%d PRICE=%d" % [
		FLOOR_ONE_LUCKY_MAP_SEED,
		FLOOR_ONE_LUCKY_OFFER_INDEX,
		str(lucky_offer.get("pet_id", "")),
		int(lucky_offer.get("guardian_star_rating", 0)),
		int(lucky_offer.get("price_gold", 0)),
	])
	print("feedback20_df_guardian_star_visual_qa: captures=spring_compare_five_rows_star_price.png,character_info_tab_guardian_star.png,floor1_fixed_seed_primary_lv3_card.png")
	print("feedback20_df_guardian_star_visual_qa: ok")
	quit(0)


func _build_replacement_snapshot(offer: Dictionary) -> Dictionary:
	var hatch_state: Object = LingpetHatchStatRollState.new()
	hatch_state.set_guardian_offer_profile(
		str(offer.get("pet_id", "")),
		offer.get("guardian_stat_roll", {}) as Dictionary
	)
	var snapshot: Dictionary = LingpetOverflowGuardianSnapshotBuilder.new().build_replacement(
		str(offer.get("pet_id", "")),
		OfferLoadoutState.new(offer.get("loadout", {}) as Dictionary),
		null,
		hatch_state
	)
	snapshot["art_path"] = ""
	for list_key in ["active_skills", "passive_skills"]:
		var entries: Array = snapshot.get(list_key, []) as Array
		for entry_value in entries:
			if entry_value is Dictionary:
				(entry_value as Dictionary)["icon_path"] = ""
		snapshot[list_key] = entries
	return snapshot


func _build_tab_snapshot(offer: Dictionary) -> Dictionary:
	var loadout: Dictionary = offer.get("loadout", {}) as Dictionary
	var stats: Dictionary = offer.get("guardian_stat_roll", {}) as Dictionary
	var owner := DictionaryOwner.new({
		"lingpet_id": str(offer.get("pet_id", "")),
		"active_lingpet_id": str(offer.get("pet_id", "")),
		"lingpet_state": "companion",
		"lingpet_slots": [str(offer.get("pet_id", "")), "", ""],
		"lingpet_slot_pet_ids": [str(offer.get("pet_id", "")), "", ""],
		"lingpet_active_slot_index": 0,
		"lingpet_guardian_quality_score": float(offer.get("guardian_quality_score", 0.0)),
		"lingpet_guardian_star_rating": int(offer.get("guardian_star_rating", 1)),
		"lingpet_active_skill_id": str(loadout.get("active_skill_id", "")),
		"lingpet_active_skill_level": int(loadout.get("active_skill_level", 1)),
		"lingpet_second_skill_id": str(loadout.get("second_active_skill_id", "")),
		"lingpet_second_active_skill_level": int(loadout.get("second_active_skill_level", 0)),
		"lingpet_passive_skill_id": str(loadout.get("passive_skill_id", "")),
		"lingpet_passive_skill_level": int(loadout.get("passive_skill_level", 1)),
		"lingpet_second_passive_skill_id": str(loadout.get("second_passive_skill_id", "")),
		"lingpet_second_passive_skill_level": int(loadout.get("second_passive_skill_level", 0)),
		"lingpet_companion_patrol_speed_default": float(stats.get("patrol_speed_default", 120.0)),
		"lingpet_companion_patrol_speed_min": float(stats.get("patrol_speed_min", 120.0)),
		"lingpet_companion_patrol_speed_max": float(stats.get("patrol_speed_max", 120.0)),
		"lingpet_companion_hit_gauge_gain": float(stats.get("hit_gauge_gain", 40.0)),
		"lingpet_companion_defense_rate": float(stats.get("defense_rate", 0.0)),
		"lingpet_companion_appearance_rate": float(stats.get("appearance_rate", 0.0)),
		"lingpet_duration_pool_pct": 100,
	})
	var snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	snapshot["duration_pool"] = float(stats.get("duration_pool_max", 100.0))
	snapshot["duration_pool_max"] = float(stats.get("duration_pool_max", 100.0))
	snapshot["duration_pool_pct"] = 100
	for icon_key in [
		"companion_skill_card_path",
		"companion_skill_card_path_1",
		"companion_skill_icon_path",
		"companion_skill_icon_path_1",
		"companion_passive_skill_icon_path",
		"companion_passive_skill_icon_path_1",
	]:
		snapshot[icon_key] = ""
	return snapshot


func _build_synthetic_spring_assets() -> Dictionary:
	return {
		"ready": true,
		"textures": {
			"background": _solid_texture(Vector2i(32, 32), Color(0.025, 0.12, 0.105, 1.0)),
			"statue": _solid_texture(Vector2i(8, 8), Color(0.30, 0.58, 0.46, 1.0)),
			"glow": _solid_texture(Vector2i(8, 8), Color(0.62, 0.92, 0.70, 0.45)),
			"capsule": _capsule_frame_texture(),
		},
	}


func _solid_texture(size: Vector2i, color: Color) -> Texture2D:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _capsule_frame_texture() -> Texture2D:
	var image := Image.create_empty(96, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.02, 0.10, 0.09, 0.22))
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var edge := mini(mini(x, image.get_width() - 1 - x), mini(y, image.get_height() - 1 - y))
			if edge < 5:
				image.set_pixel(x, y, Color(0.78, 0.70, 0.36, 0.94))
	return ImageTexture.create_from_image(image)


func _capture(file_name: String) -> Image:
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	var output_path := "%s/%s" % [ProjectSettings.globalize_path(OUTPUT_DIR), file_name]
	if image == null or image.is_empty() or image.save_png(output_path) != OK:
		push_error("failed to save Feedback 20 DF capture: %s" % output_path)
		quit(1)
	return image


static func _count_non_background_pixels(image: Image) -> int:
	var count := 0
	var background := image.get_pixel(0, 0)
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var pixel := image.get_pixel(x, y)
			var delta := (
				absf(pixel.r - background.r)
				+ absf(pixel.g - background.g)
				+ absf(pixel.b - background.b)
			)
			if delta > 0.10:
				count += 1
	return count
