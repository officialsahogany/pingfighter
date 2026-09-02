extends SceneTree

# 복주머니 아이콘 계약은 feedback17_y 스모크가 소유한다. 이 QA는 피드백18의
# 드래그 즉시판매와 금화 플로트 실창 캡처만 중복 없이 소유한다.
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const VIEW_SIZE := Vector2i(1456, 1086)
const OUTPUT_DIR := "res://.godot/codex_captures/tower_shop_screen_redesign"
const OUTPUT_NAME_FLOOR_PRICE := "tower_shop_feedback19_ce_floor5_prices_1456x1086.png"
const OUTPUT_NAME_DRAG := "tower_shop_feedback18_drag_1456x1086.png"
const OUTPUT_NAME_FLOAT := "tower_shop_feedback20_da_sale_float_1456x1086.png"
const PRICE_FIXTURE_FLOOR := 5
const SHOP_BACKGROUND_PATH := (
	"res://assets/sprites/tower/noncombat/shop_arena_background_imagegen_v1.png"
)
const PRODUCT_ITEM_NAMES := [
	"gauge_charge",
	"life_elixir",
	"mystic_dice",
	"wall",
	"boomerang",
	"elixir_of_mastery",
]


class CaptureFlow:
	extends RefCounted
	var model: Dictionary = {}
	var background: Texture2D
	var context: Dictionary = {}

	func get_node_modal_view_model(_view_size: Vector2) -> Dictionary:
		return model.duplicate(true)

	func get_node_modal_kind() -> String:
		return "shop"

	func get_node_modal_render_context() -> Dictionary:
		return context

	func get_retained_noncombat_node_background_resolution() -> Dictionary:
		return {
			"kind": "shop",
			"source": "bitmap",
			"texture": background,
			"ready": background != null,
			"fallback_to_stage_background": background == null,
		}


class CaptureCanvas:
	extends Node2D
	var flow: Object
	var renderer: Object

	func _draw() -> void:
		renderer.draw_fullscreen_node_modal(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)


class CaptureActiveItemVisuals:
	extends RefCounted
	var texture_by_path: Dictionary = {}

	func prewarm(items: Array[Dictionary]) -> bool:
		for item_data in items:
			var path := str(item_data.get("icon_path", ""))
			if path.is_empty() or texture_by_path.has(path):
				continue
			var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
			if texture == null:
				return false
			texture_by_path[path] = texture
		return true

	func get_icon_texture(item_data: Dictionary) -> Texture2D:
		return texture_by_path.get(str(item_data.get("icon_path", "")), null) as Texture2D

	func get_item_color(item_data: Dictionary) -> Color:
		var color_value: Variant = item_data.get("color", Color(0.78, 0.78, 0.78))
		return color_value as Color if color_value is Color else Color(0.78, 0.78, 0.78)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		return
	var background := ResourceLoader.load(SHOP_BACKGROUND_PATH, "Texture2D") as Texture2D
	if background == null:
		_fail("approved shop-arena background did not load")
		return

	var modal := TowerAscentNodeModalState.new()
	modal.open(
		"tower-shop-feedback19-ce-visual-qa",
		"shop",
		{"gold": 830, "muhon": 42},
		_build_actions()
	)
	modal.set_status_text("5층 매입가 · 층마다 10% 복리 인상 · 판매가는 원가의 50%")
	modal.set_shop_owned_items(_build_owned_slots())
	var base_model := modal.build_view_model(Vector2(VIEW_SIZE))
	if not _verify_base_model(base_model):
		_fail("Feedback18 shop base structure contract failed")
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var renderer := TowerAscentFlowRenderer.new()
	var flow := CaptureFlow.new()
	flow.background = background
	var active_item_visuals := CaptureActiveItemVisuals.new()
	if not active_item_visuals.prewarm(_visual_item_data()):
		_fail("production active-item icon texture did not load")
		return
	var card_renderer := RuntimePerkOverlayRenderer.new()
	card_renderer.prewarm_tower_shop_cells(
		base_model.get("actions", []),
		base_model.get("shop_owned_items", []),
		base_model,
		active_item_visuals
	)
	flow.context = {
		"card_renderer": card_renderer,
		"active_item_hud_visuals": active_item_visuals,
	}
	var canvas := CaptureCanvas.new()
	canvas.flow = flow
	canvas.renderer = renderer
	viewport.add_child(canvas)
	flow.model = base_model
	var floor_price_path := output_dir.path_join(OUTPUT_NAME_FLOOR_PRICE)
	if not await _capture_frame(viewport, canvas, floor_price_path):
		_fail("Feedback19 CE floor-price Vulkan capture save failed")
		return
	var debug := renderer.get_tower_shop_draw_debug_state_for_tests()
	if not _verify_draw_debug(debug, false, 0):
		_fail("Feedback19 CE floor-price draw path exceeded its budget or lost content")
		return

	var owned_rects: Array = base_model.get("shop_owned_slot_rects", [])
	var stock_panel := base_model.get("shop_stock_panel_rect", Rect2()) as Rect2
	var source_point := (owned_rects[1] as Rect2).get_center()
	var drop_point := stock_panel.get_center()
	modal.begin_pointer_press(source_point, Vector2(VIEW_SIZE))
	modal.update_hover_at_position(drop_point, Vector2(VIEW_SIZE))
	var drag_model := modal.build_view_model(Vector2(VIEW_SIZE))
	var drag_visual: Dictionary = drag_model.get("shop_drag", {})
	if (
		drag_visual.is_empty()
		or not bool(drag_visual.get("drop_target_active", false))
		or not (drag_visual.get("lifted_rect", Rect2()) as Rect2).has_area()
	):
		_fail("Feedback18 drag model lost lifted icon or shared valid-drop region")
		return
	flow.model = drag_model
	var drag_path := output_dir.path_join(OUTPUT_NAME_DRAG)
	if not await _capture_frame(viewport, canvas, drag_path):
		_fail("Feedback18 drag Vulkan capture save failed")
		return
	debug = renderer.get_tower_shop_draw_debug_state_for_tests()
	if not _verify_draw_debug(debug, true, 0):
		_fail("Feedback18 drag draw path exceeded its budget or lost content")
		return

	modal.set_clock_msec_for_tests(1000)
	var sale_action := modal.release_pointer_at_position(drop_point, Vector2(VIEW_SIZE))
	if str(sale_action.get("id", "")) != "shop_sell:1":
		_fail("Feedback18 drag release did not produce the immediate sale action")
		return
	modal.record_action_feedback(sale_action, {
		"accepted": true,
		"applied": true,
		"message": "sale visual QA",
		"shop_transaction_feedback": {
			"event_id": "tower-shop-feedback18-visual-sale",
			"kind": "sale",
			"gold_delta": 200,
		},
	}, Vector2(VIEW_SIZE))
	modal.set_clock_msec_for_tests(1600)
	var float_model := modal.build_view_model(Vector2(VIEW_SIZE))
	var float_visuals: Array = float_model.get("shop_gold_float_visuals", [])
	if (
		float_visuals.size() != 1
		or str((float_visuals[0] as Dictionary).get("text", "")) != "+200"
		or not str((float_visuals[0] as Dictionary).get(
			"icon_texture_path",
			""
		)).ends_with("convert_to_gold_perk_icon.png")
		or not is_equal_approx(float((float_visuals[0] as Dictionary).get("progress", -1.0)), 0.5)
		or not is_equal_approx(float((float_visuals[0] as Dictionary).get("alpha", -1.0)), 1.0)
	):
		_fail("Feedback18 sale float lost signed copy, midpoint rise, or fade timing")
		return
	flow.model = float_model
	var float_path := output_dir.path_join(OUTPUT_NAME_FLOAT)
	if not await _capture_frame(viewport, canvas, float_path):
		_fail("Feedback18 sale-float Vulkan capture save failed")
		return
	debug = renderer.get_tower_shop_draw_debug_state_for_tests()
	if not _verify_draw_debug(debug, false, 1):
		_fail("Feedback18 float draw path exceeded its budget or lost content")
		return

	print("tower_shop_screen_redesign_visual_qa: evidence_floor5=%s" % floor_price_path)
	print("tower_shop_screen_redesign_visual_qa: evidence_drag=%s" % drag_path)
	print("tower_shop_screen_redesign_visual_qa: evidence_float=%s" % float_path)
	print("tower_shop_screen_redesign_visual_qa: immediate_sale_no_confirm=ok")
	print("tower_shop_screen_redesign_visual_qa: drag_lift_and_drop_region=ok")
	print("tower_shop_screen_redesign_visual_qa: sale_float_midpoint=+200_plus_one_coin_bitmap_rise15_fade1")
	print("tower_shop_screen_redesign_visual_qa: floor5_lucky_pouch=293 sell_base_half=ok")
	print("tower_shop_screen_redesign_visual_qa: structure=7+exit")
	print("tower_shop_screen_redesign_visual_qa: draw_budget=ok")
	print("tower_shop_screen_redesign_visual_qa: vulkan=ok")
	print("tower_shop_screen_redesign_visual_qa: ok")
	quit(0)


func _build_actions() -> Array[Dictionary]:
	var catalog := ActiveItemCatalog.new()
	var actions: Array[Dictionary] = []
	for index in range(PRODUCT_ITEM_NAMES.size()):
		var item_data: Dictionary = catalog.build_item_by_name(PRODUCT_ITEM_NAMES[index])
		var base_price := TowerAscentTuning.get_shop_active_item_gold_price(
			str(item_data.get("name", ""))
		)
		var price := TowerAscentTuning.shop_purchase_price_gold(
			base_price,
			PRICE_FIXTURE_FLOOR
		)
		actions.append({
			"id": "shop_purchase:visual-%d" % index,
			"label": str(item_data.get("display_name", item_data.get("name", ""))),
			"cost_gold": price,
			"cost_text": "%d 금화" % price,
			"enabled": true,
			"payload": {"choice": _active_item_choice(item_data)},
		})
	var capsule_price := TowerAscentTuning.shop_purchase_price_gold(
		TowerAscentTuning.TEMP_PHASE_C_SHOP_CAPSULE_PRICE,
		PRICE_FIXTURE_FLOOR
	)
	actions.append({
		"id": "shop_purchase:visual-lucky-pouch",
		"label": "복주머니",
		"cost_gold": capsule_price,
		"cost_text": "%d 금화" % capsule_price,
		"enabled": true,
		"payload": {"choice": {
			"id": "lucky_pouch",
			"name": "복주머니",
			"description": "무작위 액티브 아이템 하나를 획득합니다.",
			"level_text": "행운 물자",
			"rarity": "unknown",
			"card_content_kind": "capsule",
			"icon_color": Color(0.88, 0.55, 0.22),
			"item_data": {},
		}},
	})
	return actions


func _build_owned_slots() -> Array[Dictionary]:
	var catalog := ActiveItemCatalog.new()
	var result: Array[Dictionary] = []
	for slot_index in range(3):
		var item_data := catalog.build_item_by_name(PRODUCT_ITEM_NAMES[slot_index])
		var choice := _active_item_choice(item_data)
		var original_price := TowerAscentTuning.get_shop_active_item_gold_price(
			str(item_data.get("name", ""))
		)
		choice["slot_index"] = slot_index
		choice["sellable"] = true
		choice["sell_price"] = int(
			original_price * TowerAscentTuning.SHOP_ACTIVE_ITEM_SELL_PRICE_RATIO
		)
		result.append(choice)
	return result


func _visual_item_data() -> Array[Dictionary]:
	var catalog := ActiveItemCatalog.new()
	var result: Array[Dictionary] = []
	for item_name in PRODUCT_ITEM_NAMES:
		result.append(catalog.build_item_by_name(str(item_name)))
	return result


func _active_item_choice(item_data: Dictionary) -> Dictionary:
	return {
		"id": str(item_data.get("name", "")),
		"name": str(item_data.get("display_name", item_data.get("name", ""))),
		"description": str(item_data.get("description", "")),
		"level_text": str(item_data.get("rarity", "common")),
		"rarity": str(item_data.get("rarity", "common")),
		"card_content_kind": "active_item",
		"item_data": item_data,
	}


func _verify_base_model(model: Dictionary) -> bool:
	var actions: Array = model.get("actions", [])
	var action_rects: Array = model.get("action_rects", [])
	var product_rects: Array = model.get("shop_stock_card_rects", [])
	var owned_rects: Array = model.get("shop_owned_slot_rects", [])
	if actions.size() != 8 or action_rects.size() != 8:
		return false
	if product_rects.size() != 7 or owned_rects.size() != 3:
		return false
	if str((actions[7] as Dictionary).get("id", "")) != "end_work":
		return false
	if int((actions[6] as Dictionary).get("cost_gold", -1)) != 293:
		return false
	for action_value in actions:
		var action_text := var_to_str(action_value)
		if (
			action_text.contains("chance_gem")
			or action_text.contains("shop_sell_select:")
			or action_text.contains("shop_sell_confirm:")
		):
			return false
	for owned_value in model.get("shop_owned_items", []) as Array:
		if bool((owned_value as Dictionary).get("sale_selected", false)):
			return false
	return true


func _verify_draw_debug(
	debug: Dictionary,
	expected_drag_active: bool,
	expected_float_count: int
) -> bool:
	return (
		int(debug.get("product_count", -1)) == 7
		and int(debug.get("owned_slot_count", -1)) == 3
		and int(debug.get("currency_entry_count", -1)) == 2
		and bool(debug.get("drag_active", false)) == expected_drag_active
		and int(debug.get("gold_float_count", -1)) == expected_float_count
		and int(debug.get("gold_float_number_draw_count", -1)) == expected_float_count
		and int(debug.get("gold_float_icon_texture_draw_count", -1)) == expected_float_count
		and (
			expected_float_count == 0
			or str(debug.get("gold_float_icon_texture_path", "")).ends_with(
				"convert_to_gold_perk_icon.png"
			)
		)
		and bool(debug.get("within_ceiling", false))
	)


func _capture_frame(
	viewport: SubViewport,
	canvas: CanvasItem,
	output_path: String
) -> bool:
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var image := viewport.get_texture().get_image()
	return (
		image != null
		and not image.is_empty()
		and image.save_png(output_path) == OK
	)


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
