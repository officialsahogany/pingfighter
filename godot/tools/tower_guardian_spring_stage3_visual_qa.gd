extends SceneTree

const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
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
const TowerAscentNodeActionTransaction := preload(
	"res://scripts/tower_ascent/tower_ascent_node_action_transaction.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)
const TowerGuardianSpringOfferBuilder := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_offer_builder.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_PATH := "res://.godot/codex_captures/guardian_spring_stage3/floor_5_elite_cards.png"
const OUTPUT_BROWSE_BACK_PATH := (
	"res://.godot/codex_captures/guardian_spring_stage3/feedback19_ce_browse_back.png"
)
const OUTPUT_RETURNED_MENU_PATH := (
	"res://.godot/codex_captures/guardian_spring_stage3/feedback19_ce_returned_menu.png"
)


class QaLingpetRuntime:
	extends RefCounted
	var active_pet_id: String

	func _init(pet_id: String) -> void:
		active_pet_id = pet_id

	func build_save_snapshot() -> Dictionary:
		return {
			"state": "companion",
			"pet_id": active_pet_id,
			"owned_pet_ids": [active_pet_id],
			"guardian_run_state": {"pets": {active_pet_id: {}}},
		}

	func build_guardian_enhance_live_candidates(_owner: Object = null) -> Array:
		return [{"type": "mobility"}]


class QaRegistry:
	extends RefCounted
	var runtime: Object

	func _init(runtime_value: Object) -> void:
		runtime = runtime_value

	func get_instance(key: String) -> Object:
		return runtime if key == "lingpet_egg_runtime" else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class QaOwner:
	extends RefCounted

	func set_tower_ascent_guardian_projection(
		_sealed_guardians: Array,
		_soul_summoning_owned: bool
	) -> void:
		pass


class CaptureFlow:
	extends RefCounted
	var modal_state: Object
	var card_renderer: Object
	var icon_renderer: Object

	func _init(state_value: Object, card_value: Object, icon_value: Object) -> void:
		modal_state = state_value
		card_renderer = card_value
		icon_renderer = icon_value

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func get_node_modal_view_model(view_size: Vector2) -> Dictionary:
		return modal_state.build_view_model(view_size)

	func get_node_modal_kind() -> String:
		return "guardian_spring"

	func get_node_modal_render_context() -> Dictionary:
		return {"card_renderer": card_renderer, "icon_renderer": icon_renderer}


class CaptureCanvas:
	extends Node2D
	var flow: Object
	var renderer := TowerAscentFlowRenderer.new()

	func _init(flow_value: Object) -> void:
		flow = flow_value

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
		push_error("tower_guardian_spring_stage3_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("tower_guardian_spring_stage3_visual_qa requires Vulkan")
		quit(1)
		return
	var active_pet_id := "maribo"
	var offers: Array[Dictionary] = TowerGuardianSpringOfferBuilder.new().build_browse_offers(
		53005,
		"spring-05",
		1,
		5,
		[active_pet_id]
	)
	for offer in offers:
		offer["node_id"] = "spring-05"
		offer["map_seed"] = 53005
		offer["browse_sequence"] = 1
	var spring := TowerAscentGuardianSpringNode.new()
	spring.restore_state({
		"soul_summoning_owned": true,
		"first_pick_completed": true,
		"active_guardian": {"pet_id": active_pet_id, "display_name": "마리보"},
		"browse_sequence": 1,
		"browse_offers": offers,
		"browse_view_active": true,
	})
	var run_state := TowerAscentRunState.new()
	if not run_state.begin("spring-s3-visual", {"muhon": 20, "gold": 2000}):
		push_error("Feedback19 CE visual run state failed to start")
		quit(1)
		return
	run_state.reveal_floor(5)
	var owner := QaOwner.new()
	var registry := QaRegistry.new(QaLingpetRuntime.new(active_pet_id))
	var actions := spring.build_actions(
		"spring-05",
		53005,
		run_state,
		owner,
		registry
	)
	if actions.size() != 3:
		push_error("S3 visual fixture must expose exactly three elite cards")
		quit(1)
		return
	for action in actions:
		if str(action.get("payload", {}).get("operation", "")) != "browse_candidate":
			continue
		var payload: Dictionary = action.get("payload", {})
		var offer: Dictionary = payload.get("offer", {})
		var offer_price := int(offer.get("price_gold", -1))
		if (
			offer_price <= 0
			or int(action.get("cost_gold", -1)) != offer_price
			or int(payload.get("cost", -1)) != offer_price
			or not str(action.get("cost_text", "")).contains(str(offer_price))
		):
			push_error("S3 elite card lost its production offer-price route")
			quit(1)
			return
	var card_renderer := RuntimePerkOverlayRenderer.new()
	var icon_renderer := RuntimePerkIconRenderer.new()
	card_renderer.prewarm_traditional_choice_assets()
	_prewarm_guardian_portraits(icon_renderer)
	var modal := TowerAscentNodeModalState.new()
	modal.open("spring-s3-visual", "guardian_spring", {"muhon": 20, "gold": 2000}, actions)
	var browse_model := modal.build_view_model(Vector2(VIEW_SIZE))
	var browse_modal_actions: Array = browse_model.get("actions", [])
	if (
		browse_modal_actions.is_empty()
		or str((browse_modal_actions[-1] as Dictionary).get("label", "")) != "돌아가기"
	):
		push_error("Feedback19 CE browse footer must render 돌아가기")
		quit(1)
		return
	modal.set_clock_msec_for_tests(1000)
	var action_rects := modal.get_action_rects(Vector2(VIEW_SIZE))
	if action_rects.size() < 4:
		push_error("S3 visual fixture did not allocate three production card rectangles")
		quit(1)
		return
	modal.update_hover_at_position(
		(action_rects[1] as Rect2).get_center(),
		Vector2(VIEW_SIZE)
	)
	modal.set_clock_msec_for_tests(1160)
	var output_path := ProjectSettings.globalize_path(OUTPUT_PATH)
	var browse_back_path := ProjectSettings.globalize_path(OUTPUT_BROWSE_BACK_PATH)
	var returned_menu_path := ProjectSettings.globalize_path(OUTPUT_RETURNED_MENU_PATH)
	if DirAccess.make_dir_recursive_absolute(output_path.get_base_dir()) != OK:
		push_error("S3 capture directory creation failed")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var flow := CaptureFlow.new(modal, card_renderer, icon_renderer)
	var canvas := CaptureCanvas.new(flow)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(output_path) != OK:
		push_error("S3 elite-card capture failed")
		quit(1)
		return
	modal.update_hover_at_position(
		(action_rects[-1] as Rect2).get_center(),
		Vector2(VIEW_SIZE)
	)
	modal.set_clock_msec_for_tests(1320)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(browse_back_path) != OK:
		push_error("Feedback19 CE distinct browse-back capture failed")
		quit(1)
		return
	var return_result := spring.return_from_browse("spring-05", 53005)
	if not bool(return_result.get("accepted", false)):
		push_error("Feedback19 CE visual fixture could not return from browse")
		quit(1)
		return
	var original_offer_bytes := var_to_bytes(spring.export_state().get("browse_offers", []))
	var resolution_ids: Dictionary = {}
	var transaction := TowerAscentNodeActionTransaction.new()
	var entry_ids: Array[String] = []
	var returned_actions: Array[Dictionary] = []
	for cycle_index in range(3):
		returned_actions = spring.build_actions(
			"spring-05",
			53005,
			run_state,
			owner,
			registry
		)
		var browse_action := _find_operation(returned_actions, "browse")
		var entry_id := str(browse_action.get("id", ""))
		entry_ids.append(entry_id)
		var entry_result: Dictionary = spring.execute_action(
			entry_id,
			"spring-s3-visual:%s" % entry_id,
			"spring-05",
			53005,
			run_state,
			resolution_ids,
			transaction,
			owner,
			registry
		)
		if (
			not bool(entry_result.get("applied", false))
			or var_to_bytes(spring.export_state().get("browse_offers", []))
			!= original_offer_bytes
		):
			push_error("Feedback19 CE visual browse cycle %d failed" % (cycle_index + 1))
			quit(1)
			return
		var cycle_actions := spring.build_actions(
			"spring-05",
			53005,
			run_state,
			owner,
			registry
		)
		if not _contains_operation(cycle_actions, "browse_candidate"):
			push_error("Feedback19 CE visual browse cycle lost its offers")
			quit(1)
			return
		return_result = spring.return_from_browse("spring-05", 53005)
		if not bool(return_result.get("accepted", false)):
			push_error("Feedback19 CE visual browse cycle could not return")
			quit(1)
			return
	var unique_entry_ids: Dictionary = {}
	for entry_id in entry_ids:
		unique_entry_ids[entry_id] = true
	if unique_entry_ids.size() != 3:
		push_error("Feedback19 CE visual browse entry IDs repeated")
		quit(1)
		return
	returned_actions = spring.build_actions(
		"spring-05",
		53005,
		run_state,
		owner,
		registry
	)
	modal.set_actions(returned_actions)
	modal.set_status_text("강화 ↔ 둘러보기 3회 왕복 완료 · 이번 방문의 제안 3개 유지")
	var returned_model := modal.build_view_model(Vector2(VIEW_SIZE))
	var returned_modal_actions: Array = returned_model.get("actions", [])
	var preserved_offers: Array = spring.export_state().get("browse_offers", [])
	if (
		returned_actions.size() != 2
		or not _contains_operation(returned_actions, "enhance")
		or not _contains_operation(returned_actions, "browse")
		or returned_modal_actions.is_empty()
		or str((returned_modal_actions[-1] as Dictionary).get("label", "")) != "샘터를 떠난다"
		or preserved_offers.size() != 3
	):
		push_error("Feedback19 CE returned Spring menu lost actions, leave copy, or offers")
		quit(1)
		return
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(returned_menu_path) != OK:
		push_error("Feedback19 CE returned-menu capture failed")
		quit(1)
		return
	print("[GuardianSpringS3VisualQA] %s" % output_path)
	print("[GuardianSpringFeedback19CEBrowseBack] %s" % browse_back_path)
	print("[GuardianSpringFeedback19CEReturnedMenu] %s" % returned_menu_path)
	print("tower_guardian_spring_stage3_visual_qa: cards=3 elite=3 footer=back floor=5 price_route=production")
	print("tower_guardian_spring_stage3_visual_qa: browse_roundtrip_3x_unique_ids_offers_preserved=ok")
	print("tower_guardian_spring_stage3_visual_qa: ok")
	quit(0)


func _contains_operation(actions: Array, operation: String) -> bool:
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var payload: Dictionary = (action_value as Dictionary).get("payload", {})
		if str(payload.get("operation", "")) == operation:
			return true
	return false


func _find_operation(actions: Array, operation: String) -> Dictionary:
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var action := action_value as Dictionary
		var payload: Dictionary = action.get("payload", {})
		if str(payload.get("operation", "")) == operation:
			return action
	return {}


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
