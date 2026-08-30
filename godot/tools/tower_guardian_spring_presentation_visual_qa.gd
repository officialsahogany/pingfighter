extends SceneTree

const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneDrawer := preload(
	"res://scripts/core/battle_scene_drawer.gd"
)
const BattleRenderQuality := preload(
	"res://scripts/core/battle_render_quality.gd"
)
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const SmasherSkillConfig := preload(
	"res://scripts/characters/smasher_skill_config.gd"
)
const GuardianCodexStore := preload(
	"res://scripts/lingpet/guardian_codex_store.gd"
)
const GuardianSpringChosikSwapOverlayHost := preload(
	"res://scripts/hud/guardian_spring_chosik_swap_overlay_host.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentGuardianSpringNode := preload(
	"res://scripts/tower_ascent/tower_ascent_guardian_spring_node.gd"
)
const GuardianSpringProductionFixtureTypes := preload(
	"res://tests/tower_ascent_guardian_spring_node_smoke.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)
const TowerGuardianSpringPresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/guardian_spring_presentation"
const STATUE_SOURCE_PATH := "res://assets/sprites/tower/noncombat/guardian_spring_presentation/guardian_spring_statue_palm_stele_imagegen_v1.png"
const CAPSULE_SOURCE_PATH := "res://assets/sprites/tower/noncombat/guardian_spring_presentation/guardian_spring_capsule_frame_jade_seed_imagegen_v1.png"


class CaptureFlow:
	extends TowerAscentFlowOwner
	var modal_state: Object
	var render_context: Dictionary
	var input_calls := 0
	var fullscreen_draw_calls := 0

	func _init(state_value: Object, context_value: Dictionary) -> void:
		modal_state = state_value
		render_context = context_value

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func is_active() -> bool:
		return true

	func handle_input(event: InputEvent) -> bool:
		input_calls += 1
		if event is InputEventMouseMotion:
			modal_state.update_hover_at_position(
				(event as InputEventMouseMotion).position,
				Vector2(VIEW_SIZE)
			)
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
		fullscreen_draw_calls += 1
		super.draw_fullscreen_surface(canvas, fallback_rect, walker_model)

class CaptureRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class CaptureCanvas:
	extends Node2D
	var flow: Object
	var scene_registry: Object
	var drawer := BattleSceneDrawer.new()
	var swap_host: Object = null
	var runtime_state: Object = null
	var registry: Object = null
	var draw_sample_label := ""
	var draw_samples_by_label: Dictionary = {}

	func _init(flow_value: Object, registry_value: Object) -> void:
		flow = flow_value
		scene_registry = registry_value

	func _draw() -> void:
		var draw_started_usec := Time.get_ticks_usec()
		drawer.draw(self, scene_registry, {
			"width": float(VIEW_SIZE.x),
			"height": float(VIEW_SIZE.y),
			"pillar_width": 0.0,
			"view_size": Vector2(VIEW_SIZE),
			"context_owner": self,
		})
		if not draw_sample_label.is_empty():
			var samples: Array = draw_samples_by_label.get(draw_sample_label, [])
			samples.append(maxi(0, Time.get_ticks_usec() - draw_started_usec))
			draw_samples_by_label[draw_sample_label] = samples
		if swap_host != null:
			swap_host.draw(self, flow, runtime_state, registry, Vector2(VIEW_SIZE))

	func get_draw_sample_stats(label: String) -> Dictionary:
		var samples: Array = draw_samples_by_label.get(label, [])
		if samples.is_empty():
			return {"average_usec": 0.0, "max_usec": 0, "sample_count": 0}
		var total_usec := 0
		var max_usec := 0
		for sample_value in samples:
			var sample_usec := int(sample_value)
			total_usec += sample_usec
			max_usec = maxi(max_usec, sample_usec)
		return {
			"average_usec": float(total_usec) / float(samples.size()),
			"max_usec": max_usec,
			"sample_count": samples.size(),
		}


var _viewport: SubViewport
var _canvas: CaptureCanvas
var _flow: CaptureFlow


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("tower_guardian_spring_presentation_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("tower_guardian_spring_presentation_visual_qa requires Vulkan")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("guardian spring presentation capture directory creation failed")
		quit(1)
		return

	var catalog := TowerGuardianSpringPresentationAssetCatalog.new()
	var asset_bundle: Dictionary = catalog.prewarm_all()
	if not bool(asset_bundle.get("ready", false)):
		push_error("approved guardian spring presentation assets failed to prewarm")
		quit(1)
		return
	var card_renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	card_renderer.prewarm_traditional_choice_assets()
	_prewarm_guardian_portraits(icon_renderer)

	var modal := TowerAscentNodeModalState.new()
	modal.open("spring-presentation-qa", "guardian_spring", {"gold": 2400, "muhon": 20}, _menu_actions())
	modal.configure_guardian_spring_presentation(true, Vector2(662.0, 690.0))
	_flow = CaptureFlow.new(modal, {
		"card_renderer": card_renderer,
		"icon_renderer": icon_renderer,
		"guardian_spring_presentation_assets": asset_bundle,
	})
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	var input_controller := BattleSceneInputController.new()
	var input_registry := CaptureRegistry.new()
	input_registry.instances["tower_ascent_flow_owner"] = _flow
	var input_module_getter := Callable(input_registry, "get_instance")
	_canvas = CaptureCanvas.new(_flow, input_registry)
	_viewport.add_child(_canvas)

	var statue_before: Image = await _capture("statue_before.png")
	var statue_model: Dictionary = modal.build_view_model(Vector2(VIEW_SIZE))
	var statue_rect: Rect2 = statue_model.get("guardian_spring_presentation", {}).get("statue_rect", Rect2())
	modal.update_hover_at_position(statue_rect.get_center(), Vector2(VIEW_SIZE))
	var statue_hover: Image = await _capture("statue_hover.png")
	var glow_metrics := _measure_hover_glow(statue_before, statue_hover, statue_rect)
	var outside_glow_delta := int(glow_metrics.get("outside_delta_pixels", -1))
	var strong_inside_delta := int(glow_metrics.get("strong_inside_delta_pixels", 0))
	if outside_glow_delta != 0:
		push_error("hover glow brightened %d background pixels outside the statue silhouette" % outside_glow_delta)
		quit(1)
		return
	if strong_inside_delta < 5000:
		push_error("hover glow strong delta is too weak: %d pixels" % strong_inside_delta)
		quit(1)
		return

	modal.reveal_guardian_spring_menu()
	modal.set_status_text(str(TowerAscentNodeModalLocalization.TEXT_BY_LOCALE["ko"][TowerAscentNodeModalLocalization.KEY_SPRING_STATUE_DIALOGUE]))
	var first_visit_actions := _production_first_visit_actions()
	if not _first_visit_contract_is_safe(first_visit_actions):
		push_error("production first-visit actions failed the spoiler-safe visual contract")
		quit(1)
		return
	modal.set_actions(first_visit_actions)
	await _capture("first_visit_safe_actions.png")
	modal.set_actions(_menu_actions())
	modal.begin_guardian_spring_ritual(_menu_actions()[0])
	modal.advance_guardian_spring_presentation(1.7)
	await _capture("palm_ascend_mid.png")
	modal.advance_guardian_spring_presentation(1.71)
	await _capture("palm_reveal.png")
	modal.advance_guardian_spring_presentation(0.41)
	await _capture("palm_confirmation.png")
	modal.handle_guardian_spring_confirmation_input(_pressed_action("ui_right"), Vector2(VIEW_SIZE))
	modal.handle_guardian_spring_confirmation_input(_pressed_action("ui_accept"), Vector2(VIEW_SIZE))
	modal.advance_guardian_spring_presentation(1.5)
	await _capture("palm_absorb_mid.png")
	modal.advance_guardian_spring_presentation(1.51)
	await _capture("palm_impact.png")

	modal.configure_guardian_spring_presentation(true, Vector2(640.0, 690.0))
	modal.reveal_guardian_spring_menu()
	modal.begin_guardian_spring_ritual(_menu_actions()[1])
	modal.advance_guardian_spring_presentation(1.0)
	await _capture("prayer_glow_mid.png")
	modal.advance_guardian_spring_presentation(1.01)
	modal.take_completed_guardian_spring_action()
	modal.set_status_text(TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_SPRING_PRAYER_COMPLETED,
		{"bonus": "3.0"}
	))
	await _capture("prayer_result.png")

	modal.open("spring-capsule-qa", "guardian_spring", {"gold": 2400, "muhon": 20}, _capsule_actions())
	modal.configure_guardian_spring_presentation(true)
	modal.reveal_guardian_spring_menu()
	modal.set_status_text("수호령의 기운을 살펴봅니다")
	var capsule_rects: Array = modal.get_action_rects(Vector2(VIEW_SIZE))
	modal.update_hover_at_position(Vector2(-20.0, -20.0), Vector2(VIEW_SIZE))
	var previous_max_fps := int(Engine.get("max_fps"))
	Engine.set("max_fps", BattleRenderQuality.FPS_CAP_LOD_MAX_FPS)
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_fps_cap_lod_active():
		push_error("Guardian Spring price capture failed to force static HUD LOD")
		quit(1)
		return
	var static_lod_draw_calls_before := _flow.fullscreen_draw_calls
	await _capture("feedback13_s7_price_static_hud_lod.png")
	if _flow.fullscreen_draw_calls <= static_lod_draw_calls_before:
		push_error("static HUD LOD capture did not traverse BattleSceneDrawer into the Tower flow")
		quit(1)
		return
	Engine.set("max_fps", BattleRenderQuality.HIGH_REFRESH_LOD_MIN_FPS)
	BattleRenderQuality.reset_cache_for_test()
	if not BattleRenderQuality.is_high_refresh_lod_active():
		push_error("Guardian Spring price capture failed to force high-refresh LOD")
		quit(1)
		return
	var high_refresh_draw_calls_before := _flow.fullscreen_draw_calls
	await _capture("feedback13_s7_price_high_refresh_lod.png")
	if _flow.fullscreen_draw_calls <= high_refresh_draw_calls_before:
		push_error("high-refresh LOD capture did not traverse BattleSceneDrawer into the Tower flow")
		quit(1)
		return
	Engine.set("max_fps", previous_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	var browse_idle: Image = await _capture("feedback13_browse_idle.png")
	var hover_event := InputEventMouseMotion.new()
	hover_event.position = (capsule_rects[1] as Rect2).get_center()
	hover_event.global_position = hover_event.position
	input_controller.handle_unhandled_input(
		hover_event,
		_canvas,
		input_registry,
		input_module_getter,
		{}
	)
	if _flow.input_calls != 1 or modal.get_hovered_index() != 1:
		push_error("production Battle input did not route the Spring browse hover")
		quit(1)
		return
	var browse_hover: Image = await _capture("feedback13_browse_hover_name_only.png")
	var browse_hover_delta_pixels := _count_changed_pixels(browse_idle, browse_hover, 6)
	if browse_hover_delta_pixels < 250:
		push_error("Spring browse hover name delta is too weak: %d pixels" % browse_hover_delta_pixels)
		quit(1)
		return
	var actual_capsule_texture: Texture2D = asset_bundle.get("textures", {}).get("capsule", null) as Texture2D
	var empty_capsule_image := Image.create_empty(1086, 1448, false, Image.FORMAT_RGBA8)
	empty_capsule_image.fill(Color.TRANSPARENT)
	var no_frame_bundle := asset_bundle.duplicate(true)
	var no_frame_textures: Dictionary = no_frame_bundle.get("textures", {})
	no_frame_textures["capsule"] = ImageTexture.create_from_image(empty_capsule_image)
	no_frame_bundle["textures"] = no_frame_textures
	_flow.render_context["guardian_spring_presentation_assets"] = no_frame_bundle
	var capsule_no_frame: Image = await _capture("capsules_no_frame_reference.png")
	_flow.render_context["guardian_spring_presentation_assets"] = asset_bundle
	var capsules_t0: Image = await _capture("capsules_t0.png")
	var contrast_metrics := _measure_capsule_exterior_contrast(
		capsule_no_frame,
		capsules_t0,
		capsule_rects
	)
	var strong_ratio := float(contrast_metrics.get("strong_ratio", 0.0))
	var mean_delta := float(contrast_metrics.get("mean_delta", 0.0))
	if actual_capsule_texture == null or strong_ratio < 0.35 or mean_delta < 12.0:
		push_error("capsule exterior contrast is weak: strong_ratio=%.4f mean_delta=%.2f" % [strong_ratio, mean_delta])
		quit(1)
		return
	modal.advance_guardian_spring_presentation(0.91)
	var capsules_t1: Image = await _capture("capsules_t1.png")
	var float_delta_pixels := _count_changed_pixels(capsules_t0, capsules_t1, 6)
	if float_delta_pixels < 1500:
		push_error("capsule float frames are not visibly distinct: %d pixels" % float_delta_pixels)
		quit(1)
		return

	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var swap_owner := GuardianSpringProductionFixtureTypes.FakeOwner.new()
	var swap_lingpet_runtime := GuardianSpringProductionFixtureTypes.FakeLingpetRuntime.new()
	var runtime_state := RuntimePerkState.new()
	var swap_skill_config := SmasherSkillConfig.new()
	swap_skill_config.equipped_skills = [
		"drive",
		"power_smashing",
		"plasma",
		"recovery",
		"magnum_grip",
	]
	var swap_codex := GuardianCodexStore.new()
	swap_codex.set_save_path("user://tower_guardian_spring_presentation_visual_qa.cfg")
	swap_codex.clear()
	var swap_registry := GuardianSpringProductionFixtureTypes.FakeRegistry.new()
	swap_registry.instances = {
		"guardian_codex_store": swap_codex,
		"lingpet_egg_runtime": swap_lingpet_runtime,
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_state": runtime_state,
		"smasher_skill_config": swap_skill_config,
		"runtime_perk_overlay_renderer": card_renderer,
		"runtime_perk_icon_renderer": icon_renderer,
	}
	var swap_flow := TowerAscentFlowOwner.new()
	swap_registry.instances["tower_ascent_flow_owner"] = swap_flow
	var swap_map_seed := TowerAscentNodeArrivalTestFixture.find_initial_route_seed(
		"guardian_spring"
	)
	if (
		not swap_flow.begin_vertical_slice(swap_owner, Callable(), {
			"run_id": "guardian-spring-presentation-visual-swap",
			"map_seed": swap_map_seed,
			"node_modal_kind": "guardian_spring",
			"run_state": {"muhon": 0, "gold": 0, "chance_gems": 3},
			"registry": swap_registry,
		})
		or not TowerAscentNodeArrivalTestFixture.advance_to_node_modal(
			swap_flow,
			"guardian_spring",
			swap_owner
		)
	):
		push_error("production Chosik swap visual fixture failed to reach the Spring modal")
		quit(1)
		return
	swap_flow.call("_refresh_guardian_spring_modal", "")
	_canvas.flow = swap_flow
	input_registry.instances["tower_ascent_flow_owner"] = swap_flow
	var swap_reference: Image = await _capture("chosik_swap_reference.png")
	var palm_result: Dictionary = swap_flow.execute_node_action(
		"guardian_spring:palm",
		"guardian-spring-presentation-visual-swap:palm"
	)
	if (
		not bool(palm_result.get("accepted", false))
		or not runtime_state.has_pending_unlock_swap()
		or not swap_flow.has_pending_guardian_spring_chosik_swap()
	):
		push_error("production Chosik swap visual fixture failed to open both pending owners")
		quit(1)
		return
	runtime_state.unlock_swap_selected_index = 2
	var swap_host := GuardianSpringChosikSwapOverlayHost.new()
	_canvas.swap_host = swap_host
	_canvas.runtime_state = runtime_state
	_canvas.registry = swap_registry
	var swap_dialog: Image = await _capture("chosik_swap_dialog.png")
	var swap_dialog_delta_pixels := _count_changed_pixels(swap_reference, swap_dialog, 10)
	if swap_dialog_delta_pixels < 50000:
		push_error("standalone Chosik swap dialog is not visibly present: %d pixels" % swap_dialog_delta_pixels)
		quit(1)
		return
	var dim_corner_pixels := _count_corner_changed_pixels(
		swap_reference,
		swap_dialog,
		80,
		2
	)
	if dim_corner_pixels <= 0:
		push_error(
			"standalone Chosik swap failed to dim the fullscreen Tower map: %d corner pixels"
			% dim_corner_pixels
		)
		quit(1)
		return
	var minimum_icon_text_gap := INF
	for rect_value in runtime_state.get_unlock_swap_option_rects(Vector2(VIEW_SIZE)):
		var content_layout: Dictionary = card_renderer.build_unlock_swap_option_content_layout(
			rect_value as Rect2
		)
		minimum_icon_text_gap = minf(
			minimum_icon_text_gap,
			float(content_layout.get("icon_text_gap", -1.0))
		)
	if minimum_icon_text_gap < 4.0:
		push_error("five-choice icon/text geometry overlaps: %.2fpx" % minimum_icon_text_gap)
		quit(1)
		return
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	if not swap_host.handle_input(
		escape,
		swap_flow,
		runtime_state,
		swap_owner,
		swap_registry,
		Vector2(VIEW_SIZE)
	) or runtime_state.has_pending_unlock_swap():
		push_error("standalone Chosik swap dialog failed to own Esc and clear its pending state")
		quit(1)
		return
	swap_flow.update_selective(0.0, swap_owner)
	var restored_palm := _find_action(
		swap_flow.get_node_modal_view_model(Vector2(VIEW_SIZE)).get("actions", []),
		"guardian_spring:palm"
	)
	if (
		swap_flow.has_pending_guardian_spring_chosik_swap()
		or not bool(restored_palm.get("enabled", false))
	):
		push_error("production flow update failed to cancel Spring-local pending state and restore palm")
		quit(1)
		return
	var swap_restored: Image = await _capture("chosik_swap_escape_restored.png")
	var swap_restore_delta_pixels := _count_changed_pixels(swap_reference, swap_restored, 2)
	if swap_restore_delta_pixels != 0:
		push_error("Esc did not restore the backing Spring modal exactly: %d pixels" % swap_restore_delta_pixels)
		quit(1)
		return

	print("[GuardianSpringPresentationVisualQA] %s" % output_dir)
	print("tower_guardian_spring_presentation_visual_qa: GLOW_OUTSIDE_SILHOUETTE_PIXELS=%d STRONG_INSIDE_DELTA_PIXELS=%d" % [outside_glow_delta, strong_inside_delta])
	print("tower_guardian_spring_presentation_visual_qa: CAPSULE_EXTERIOR_STRONG_RATIO=%.4f MEAN_DELTA=%.2f" % [strong_ratio, mean_delta])
	print("tower_guardian_spring_presentation_visual_qa: CAPSULE_FLOAT_DELTA_PIXELS=%d" % float_delta_pixels)
	print("tower_guardian_spring_presentation_visual_qa: FEEDBACK13_BROWSE_HOVER_NAME_ONLY_DELTA_PIXELS=%d INPUT_CALLS=%d" % [browse_hover_delta_pixels, _flow.input_calls])
	print("tower_guardian_spring_presentation_visual_qa: CHOSIK_SWAP_DELTA_PIXELS=%d ESC_RESTORE_DELTA_PIXELS=%d" % [swap_dialog_delta_pixels, swap_restore_delta_pixels])
	print("tower_guardian_spring_presentation_visual_qa: DIM_CORNER_PIXELS=%d MIN_ICON_TEXT_GAP_PX=%.2f" % [dim_corner_pixels, minimum_icon_text_gap])
	var ritual_draw_stats := _canvas.get_draw_sample_stats("palm_absorb_mid.png")
	print(
		"tower_guardian_spring_presentation_visual_qa: DRAW_TOWER_FULLSCREEN_MAP_ABSORB_MID_AVG_USEC=%.2f MAX_USEC=%d N=%d"
		% [
			float(ritual_draw_stats.get("average_usec", 0.0)),
			int(ritual_draw_stats.get("max_usec", 0)),
			int(ritual_draw_stats.get("sample_count", 0)),
		]
	)
	print("tower_guardian_spring_presentation_visual_qa: FIRST_VISIT_SAFE_ACTIONS=2 REWARD_IDENTITIES=0")
	print("tower_guardian_spring_presentation_visual_qa: S7_PRICES=80,170,670 STATIC_HUD_LOD=forced HIGH_REFRESH_LOD=forced PRODUCTION_DRAWER_FLOW_RUNTIME_CALLS=%d" % _flow.fullscreen_draw_calls)
	print("tower_guardian_spring_presentation_visual_qa: captures=feedback13_s7_price_static_hud_lod.png,feedback13_s7_price_high_refresh_lod.png,feedback13_browse_idle.png,feedback13_browse_hover_name_only.png,first_visit_safe_actions.png,palm_ascend_mid.png,palm_reveal.png,palm_confirmation.png,palm_absorb_mid.png,palm_impact.png,prayer_glow_mid.png,prayer_result.png,capsules_t0.png,capsules_t1.png,chosik_swap_dialog.png,chosik_swap_escape_restored.png")
	swap_flow.call("_reset_runtime_state")
	swap_registry.instances.clear()
	swap_codex.clear()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	print("tower_guardian_spring_presentation_visual_qa: ok")
	quit(0)


func _capture(file_name: String) -> Image:
	_canvas.draw_sample_label = file_name
	for _frame_index in range(4):
		_canvas.queue_redraw()
		await process_frame
	_canvas.draw_sample_label = ""
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("guardian spring presentation frame capture failed: %s" % file_name)
		quit(1)
		return Image.new()
	var output_path := ProjectSettings.globalize_path("%s/%s" % [OUTPUT_DIR, file_name])
	if image.save_png(output_path) != OK:
		push_error("guardian spring presentation PNG save failed: %s" % output_path)
		quit(1)
		return Image.new()
	return image


func _measure_hover_glow(before: Image, after: Image, statue_rect: Rect2) -> Dictionary:
	var statue := Image.load_from_file(ProjectSettings.globalize_path(STATUE_SOURCE_PATH))
	statue.convert(Image.FORMAT_RGBA8)
	before.convert(Image.FORMAT_RGBA8)
	after.convert(Image.FORMAT_RGBA8)
	var outside_delta_pixels := 0
	var strong_inside_delta_pixels := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var delta := _pixel_delta_255(before.get_pixel(x, y), after.get_pixel(x, y))
			if delta <= 2:
				continue
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var inside_silhouette := false
			if statue_rect.has_point(point):
				var uv := (point - statue_rect.position) / statue_rect.size
				# The production draw downsamples 1024x1536 to 324x486 with linear
				# filtering. Classify the rendered silhouette with the same bilinear
				# alpha footprint so anti-aliased stone-edge pixels are not mislabeled
				# as background; zero-alpha background remains a strict RED.
				inside_silhouette = _sample_bilinear_alpha(statue, uv) > (1.0 / 1024.0)
			if not inside_silhouette:
				outside_delta_pixels += 1
			elif delta >= 40:
				strong_inside_delta_pixels += 1
	return {
		"outside_delta_pixels": outside_delta_pixels,
		"strong_inside_delta_pixels": strong_inside_delta_pixels,
	}


func _measure_capsule_exterior_contrast(
	without_frame: Image,
	with_frame: Image,
	capsule_rects: Array
) -> Dictionary:
	var capsule := Image.load_from_file(ProjectSettings.globalize_path(CAPSULE_SOURCE_PATH))
	capsule.convert(Image.FORMAT_RGBA8)
	without_frame.convert(Image.FORMAT_RGBA8)
	with_frame.convert(Image.FORMAT_RGBA8)
	var sampled_pixels := 0
	var strong_pixels := 0
	var delta_sum := 0.0
	for action_index in range(mini(3, capsule_rects.size())):
		var rect: Rect2 = capsule_rects[action_index]
		var left := maxi(0, int(floor(rect.position.x)))
		var top := maxi(0, int(floor(rect.position.y)))
		var right := mini(VIEW_SIZE.x, int(ceil(rect.end.x)))
		var bottom := mini(VIEW_SIZE.y, int(ceil(rect.end.y)))
		for y in range(top, bottom):
			for x in range(left, right):
				var uv := (Vector2(float(x) + 0.5, float(y) + 0.5) - rect.position) / rect.size
				if not (uv.x < 0.28 or uv.x > 0.72 or uv.y < 0.20 or uv.y > 0.82):
					continue
				var sx := clampi(int(floor(uv.x * float(capsule.get_width()))), 0, capsule.get_width() - 1)
				var sy := clampi(int(floor(uv.y * float(capsule.get_height()))), 0, capsule.get_height() - 1)
				if capsule.get_pixel(sx, sy).a < 0.08:
					continue
				var delta := _pixel_delta_255(without_frame.get_pixel(x, y), with_frame.get_pixel(x, y))
				sampled_pixels += 1
				delta_sum += float(delta)
				if delta >= 18:
					strong_pixels += 1
	return {
		"sampled_pixels": sampled_pixels,
		"strong_ratio": float(strong_pixels) / float(maxi(1, sampled_pixels)),
		"mean_delta": delta_sum / float(maxi(1, sampled_pixels)),
	}


func _count_changed_pixels(first: Image, second: Image, threshold: int) -> int:
	first.convert(Image.FORMAT_RGBA8)
	second.convert(Image.FORMAT_RGBA8)
	var result := 0
	for y in range(mini(first.get_height(), second.get_height())):
		for x in range(mini(first.get_width(), second.get_width())):
			if _pixel_delta_255(first.get_pixel(x, y), second.get_pixel(x, y)) >= threshold:
				result += 1
	return result


func _count_corner_changed_pixels(
	first: Image,
	second: Image,
	corner_size: int,
	threshold: int
) -> int:
	first.convert(Image.FORMAT_RGBA8)
	second.convert(Image.FORMAT_RGBA8)
	var width := mini(first.get_width(), second.get_width())
	var height := mini(first.get_height(), second.get_height())
	var sample_size := mini(corner_size, mini(width, height))
	var result := 0
	for y in range(sample_size):
		for x in range(sample_size):
			for sample_x in [x, width - sample_size + x]:
				if _pixel_delta_255(
					first.get_pixel(sample_x, y),
					second.get_pixel(sample_x, y)
				) >= threshold:
					result += 1
	for y in range(height - sample_size, height):
		for x in range(sample_size):
			for sample_x in [x, width - sample_size + x]:
				if _pixel_delta_255(
					first.get_pixel(sample_x, y),
					second.get_pixel(sample_x, y)
				) >= threshold:
					result += 1
	return result


func _find_action(actions: Array, action_id: String) -> Dictionary:
	for action_value in actions:
		if (
			action_value is Dictionary
			and str((action_value as Dictionary).get("id", "")) == action_id
		):
			return action_value as Dictionary
	return {}


func _pixel_delta_255(first: Color, second: Color) -> int:
	return int(round(maxf(
		absf(first.r - second.r),
		maxf(absf(first.g - second.g), absf(first.b - second.b))
	) * 255.0))


func _sample_bilinear_alpha(image: Image, uv: Vector2) -> float:
	var sample_x := clampf(
		uv.x * float(image.get_width()) - 0.5,
		0.0,
		float(image.get_width() - 1)
	)
	var sample_y := clampf(
		uv.y * float(image.get_height()) - 0.5,
		0.0,
		float(image.get_height() - 1)
	)
	var x0 := int(floor(sample_x))
	var y0 := int(floor(sample_y))
	var x1 := mini(image.get_width() - 1, x0 + 1)
	var y1 := mini(image.get_height() - 1, y0 + 1)
	var tx := sample_x - float(x0)
	var ty := sample_y - float(y0)
	var top := lerpf(image.get_pixel(x0, y0).a, image.get_pixel(x1, y0).a, tx)
	var bottom := lerpf(image.get_pixel(x0, y1).a, image.get_pixel(x1, y1).a, tx)
	return lerpf(top, bottom, ty)


func _prewarm_guardian_portraits(icon_renderer: Object) -> void:
	var jobs_value: Variant = icon_renderer.call("_build_prewarm_asset_jobs")
	if not (jobs_value is Array):
		return
	for job_value in jobs_value as Array:
		if (
			job_value is Dictionary
			and str((job_value as Dictionary).get("type", "")) == "guardian_portrait"
		):
			icon_renderer.call("_run_prewarm_asset_job", job_value)


func _menu_actions() -> Array[Dictionary]:
	return [
		{
			"id": "guardian_spring:palm",
			"label": "손바닥을 대본다",
			"enabled": true,
			"payload": {"operation": "palm", "cost": 0},
		},
		{
			"id": "guardian_spring:prayer",
			"label": "기도한다",
			"enabled": true,
			"payload": {"operation": "prayer", "cost": 0},
		},
		{"id": "end_work", "label": "업무 종료", "enabled": true, "payload": {}},
	]


func _production_first_visit_actions() -> Array[Dictionary]:
	var run_state := TowerAscentRunState.new()
	if not run_state.begin("guardian-spring-presentation-first-visit", {"gold": 0, "muhon": 20}):
		return []
	var registry := GuardianSpringProductionFixtureTypes.FakeRegistry.new()
	registry.instances = {
		"lingpet_egg_runtime": GuardianSpringProductionFixtureTypes.FakeLingpetRuntime.new(),
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_state": RuntimePerkState.new(),
		"smasher_skill_config": SmasherSkillConfig.new(),
	}
	return TowerAscentGuardianSpringNode.new().build_actions(
		"guardian-spring-presentation-first-visit",
		8107,
		run_state,
		GuardianSpringProductionFixtureTypes.FakeOwner.new(),
		registry
	)


func _first_visit_contract_is_safe(actions: Array[Dictionary]) -> bool:
	if actions.size() != 2:
		return false
	var expected_labels := ["손바닥을 대본다", "기도한다"]
	var expected_descriptions := [
		"바위가 무엇을 내어줄지는 알 수 없습니다.",
		"정성을 들이면 기운이 오릅니다.",
	]
	for index in range(actions.size()):
		var action: Dictionary = actions[index]
		var choice: Dictionary = action.get("payload", {}).get("choice", {})
		if (
			str(action.get("label", "")) != expected_labels[index]
			or str(choice.get("name", "")) != expected_labels[index]
			or str(choice.get("description", "")) != expected_descriptions[index]
			or not str(choice.get("guardian_pet_id", "")).is_empty()
			or not str(choice.get("guardian_portrait_path", "")).is_empty()
			or not bool(choice.get("hide_hover_detail", false))
		):
			return false
	return true


func _pressed_action(action_name: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	return event


func _capsule_actions() -> Array[Dictionary]:
	return [
		_guardian_action("maribo", "마리보", "browse_candidate", "물결탄 Lv.1\n회복의 숨결 Lv.1", 80, false),
		_guardian_action("koyora", "코요라", "browse_candidate", "물결탄 Lv.3\n회복의 숨결 Lv.2", 170, false),
		_guardian_action("lunabi", "루나비", "browse_candidate", "달빛탄 Lv.4 / 별빛탄 Lv.2\n월광의 기운 Lv.3 / 별의 숨결 Lv.1\n기동 2 / 방어 1 / 게이지 3", 670, false),
		{"id": "end_work", "label": "업무 종료", "enabled": true, "payload": {}},
	]


func _guardian_action(
	pet_id: String,
	display_name: String,
	operation: String,
	description: String,
	cost_gold: int,
	blind_preview: bool
) -> Dictionary:
	var cost_text := "무료" if cost_gold == 0 else "%d 금화" % cost_gold
	var offer := {"price_gold": cost_gold}
	return {
		"id": "guardian_spring:%s:%s" % [operation, pet_id],
		"label": display_name,
		"cost_text": cost_text,
		"cost_gold": cost_gold,
		"enabled": true,
		"payload": {
			"operation": operation,
			"pet_id": pet_id,
			"cost": cost_gold,
			"offer": offer.duplicate(true),
			"choice": {
				"name": display_name,
				"description": description,
				"guardian_blind_preview": blind_preview,
				"guardian_offer": offer.duplicate(true),
			},
		},
	}
