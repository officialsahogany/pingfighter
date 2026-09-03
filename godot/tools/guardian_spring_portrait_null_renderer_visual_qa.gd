extends SceneTree

const GameplayModuleRegistry := preload(
	"res://scripts/resources/gameplay_module_registry.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)

const VIEW_SIZE := Vector2i(1920, 1080)
const OUTPUT_PATH := (
	"res://.godot/codex_captures/guardian_spring_portrait_null_renderer/"
	+ "guardian_spring_portraits_1920x1080.png"
)
const PREWARM_FRAME_GUARD := 1800


class CaptureCanvas:
	extends Node2D

	var flow: Object = null
	var renderer := TowerAscentFlowRenderer.new(false)
	var observations: Array[Dictionary] = []

	func _ready() -> void:
		renderer.set_guardian_spring_capsule_draw_observer_for_tests(
			Callable(self, "_record_capsule_draw")
		)

	func _record_capsule_draw(
		pet_id: String,
		icon_renderer_missing: bool,
		portrait_drawn: bool,
		fallback_drawn: bool
	) -> void:
		observations.append({
			"pet_id": pet_id,
			"icon_renderer_missing": icon_renderer_missing,
			"portrait_drawn": portrait_drawn,
			"fallback_drawn": fallback_drawn,
		})

	func _draw() -> void:
		renderer.draw_fullscreen_node_modal(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("visual QA requires Vulkan")
		return

	var registry := GameplayModuleRegistry.new()
	registry.clear_instances()
	var flow := TowerAscentFlowOwner.new()
	flow.set("_active_registry", registry)
	flow.set("_active", true)
	flow.call("begin_node_modal_render_module_prewarm", registry)
	var prewarm_done := false
	for _frame_index in range(PREWARM_FRAME_GUARD):
		flow.update_selective(0.0)
		if bool(flow.call("is_node_modal_render_context_ready")):
			prewarm_done = true
			break
		await process_frame
	if not prewarm_done:
		_fail("production node-modal renderer prewarm exceeded its frame guard")
		return

	var context: Dictionary = flow.get_node_modal_render_context()
	for key in ["card_renderer", "icon_renderer", "active_item_hud_visuals"]:
		if context.get(key, null) == null:
			_fail("production context is missing cached module: %s" % key)
			return

	var presentation_bundle: Dictionary = flow.prewarm_guardian_spring_presentation_assets()
	if not bool(presentation_bundle.get("ready", false)):
		_fail("Guardian Spring presentation bundle is not ready")
		return
	var actions := _build_capsule_actions()
	if actions.size() != 4:
		_fail("visual QA fixture must contain three capsules and one exit action")
		return
	flow.set("_current_node_id", "portrait-null-renderer-qa")
	flow.set("_node_modal_kind", "guardian_spring")
	flow.set("_phase", 1)
	var modal: Object = flow.get("_node_modal_state")
	modal.open(
		"portrait-null-renderer-qa",
		"guardian_spring",
		{"gold": 300, "muhon": 0},
		actions
	)
	if not modal.configure_guardian_spring_presentation(true):
		_fail("Guardian Spring presentation did not enable")
		return
	if not modal.reveal_guardian_spring_menu():
		_fail("Guardian Spring capsule menu did not open")
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.flow = flow
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(5):
		await process_frame

	var latest_by_pet: Dictionary = {}
	for observation in canvas.observations:
		latest_by_pet[str(observation.get("pet_id", ""))] = observation
	for action in actions.slice(0, 3):
		var pet_id := str((action as Dictionary).get("payload", {}).get("pet_id", ""))
		var observation: Dictionary = latest_by_pet.get(pet_id, {})
		if (
			observation.is_empty()
			or bool(observation.get("icon_renderer_missing", true))
			or not bool(observation.get("portrait_drawn", false))
			or bool(observation.get("fallback_drawn", true))
		):
			_fail("capsule did not draw its production portrait: %s" % pet_id)
			return

	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("Vulkan capture is empty or has the wrong size")
		return
	var output_global := ProjectSettings.globalize_path(OUTPUT_PATH)
	var output_dir := output_global.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create capture directory")
		return
	if image.save_png(output_global) != OK:
		_fail("could not save Vulkan capture")
		return

	viewport.queue_free()
	flow.set("_active", false)
	registry.clear_instances()
	await process_frame
	await process_frame
	print(
		"guardian_spring_portrait_null_renderer_visual_qa: portraits=3 "
		+ "fallbacks=0 capture=%s" % OUTPUT_PATH
	)
	print("guardian_spring_portrait_null_renderer_visual_qa: ok")
	quit(0)


func _build_capsule_actions() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	var pet_ids := LingpetCatalog.get_debug_pet_ids()
	for index in range(mini(3, pet_ids.size())):
		var pet_id := str(pet_ids[index])
		actions.append({
			"id": "guardian_spring:first_pick:%s" % pet_id,
			"label": LingpetCatalog.get_display_name(pet_id),
			"description": "수호령과 인연을 맺습니다.",
			"enabled": true,
			"payload": {
				"operation": "first_pick",
				"pet_id": pet_id,
			},
		})
	actions.append({
		"id": "end_work",
		"label": "샘터를 떠난다",
		"description": "탑의 길로 돌아갑니다.",
		"enabled": true,
		"payload": {"operation": "end_work"},
	})
	return actions


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
