extends RefCounted

# Owns Tower shop presentation, item tooltip, sale-float painting and draw-budget receipts. Transactions and input remain in their original owners.

const BalanceRenderer := preload("res://scripts/tower_ascent/tower_balance_renderer.gd")

var _balances: BalanceRenderer
const TowerShopNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)

const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)

const SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH := (
	"res://assets/sprites/perks/convert_to_gold_perk_icon.png"
)

const SHOP_GOLD_FLOAT_ICON_TEXTURE := preload(
	"res://assets/sprites/perks/convert_to_gold_perk_icon.png"
)

const MODAL_RECT := Rect2(24.0, 28.0, 712.0, 694.0)

const TOWER_SHOP_FRAME_DRAW_OP_CEILING := 180

var _tower_shop_draw_debug_state: Dictionary = {}


func _init(balances: BalanceRenderer) -> void:
	_balances = balances


func get_tower_shop_draw_debug_state_for_tests() -> Dictionary:
	return _tower_shop_draw_debug_state.duplicate(true)


func build_tower_shop_header_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	# 상점 헤더의 금화·무혼 잔액은 상단 띠(F1/F2 착지)가 같은 값을 상시 표시하므로 그리지 않는다
	# (사용자 결정 2026-09-13). 레이아웃 계약(entries 키)은 유지하되 비워 둔다.
	var entry_sources: Array = []
	var entries: Array[Dictionary] = []
	for entry_source in entry_sources:
		var entry_rect := _screen_rect(
			entry_source.get("rect", Rect2()),
			safe_scale,
			content_offset
		)
		var icon_size := 18.0 * safe_scale
		var icon_center := Vector2(
			entry_rect.position.x + 10.0 * safe_scale + icon_size * 0.5,
			entry_rect.get_center().y
		)
		var text_left := icon_center.x + icon_size * 0.5 + 7.0 * safe_scale
		entries.append({
			"currency": str(entry_source.get("currency", "")),
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {
		"title_baseline": _screen_point(Vector2(36.0, 59.0), safe_scale, content_offset),
		"entries": entries,
	}


func _draw_shop_stacked_screen(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> Dictionary:
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var modal_rect: Rect2 = model.get("modal_rect", MODAL_RECT)
	var stock_panel: Rect2 = model.get("shop_stock_panel_rect", Rect2())
	var owned_panel: Rect2 = model.get("shop_owned_panel_rect", Rect2())
	var font := ThemeDB.fallback_font
	var draw_ops := 0
	# The retained noncombat arena bitmap remains visible through one dark ink wash.
	# Large horizontal bands carry the hierarchy; tiny closed ornamental outlines do not.
	canvas.draw_rect(modal_rect, Color(0.015, 0.011, 0.010, 0.88), true)
	canvas.draw_rect(modal_rect, Color(0.64, 0.43, 0.18, 0.72), false, 2.0 * content_scale)
	draw_ops += 2
	var header := build_tower_shop_header_layout(content_scale, content_offset)
	# 상단 띠(후행 패스)가 제목을 덮지 않도록 제목만 띠 하단 + 10px 아래로 내린다(2026-09-14).
	var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
	var title_baseline: Vector2 = header.get("title_baseline", modal_rect.position)
	var title_glyph_top := title_baseline.y - 27.0 * content_scale * 0.85
	if reserved_bottom > 0.0 and title_glyph_top < reserved_bottom + 10.0 * content_scale:
		title_baseline.y += reserved_bottom + 10.0 * content_scale - title_glyph_top
	canvas.draw_string(
		font,
		title_baseline,
		"←  %s" % str(model.get("title", "상점")),
		HORIZONTAL_ALIGNMENT_LEFT,
		330.0 * content_scale,
		maxi(16, int(round(27.0 * content_scale))),
		Color(0.97, 0.88, 0.68, 1.0)
	)
	canvas.draw_line(
		_screen_point(Vector2(30.0, 82.0), content_scale, content_offset),
		_screen_point(Vector2(730.0, 82.0), content_scale, content_offset),
		Color(0.82, 0.58, 0.24, 0.72),
		2.0 * content_scale
	)
	draw_ops += 2
	# 잔액 행은 상단 띠가 대신한다(build_tower_shop_header_layout 참조). 영수증 계수만 남긴다.
	var balance_entries: Array = header.get("entries", [])
	for panel_rect in [stock_panel, owned_panel]:
		if not panel_rect.has_area():
			continue
		canvas.draw_rect(panel_rect, Color(0.035, 0.025, 0.020, 0.84), true)
		canvas.draw_rect(panel_rect, Color(0.52, 0.36, 0.18, 0.78), false, 1.0 * content_scale)
		draw_ops += 2
	var shop_drag_value: Variant = model.get("shop_drag", {})
	var shop_drag: Dictionary = (
		shop_drag_value as Dictionary
		if shop_drag_value is Dictionary
		else {}
	)
	if not shop_drag.is_empty() and stock_panel.has_area():
		var drop_target_active := bool(shop_drag.get("drop_target_active", false))
		var drop_color := (
			Color(0.22, 0.74, 0.38, 0.18)
			if drop_target_active
			else Color(0.88, 0.66, 0.24, 0.10)
		)
		canvas.draw_rect(stock_panel, drop_color, true)
		canvas.draw_rect(
			stock_panel,
			Color(0.34, 0.95, 0.50, 0.92) if drop_target_active else Color(0.92, 0.72, 0.32, 0.72),
			false,
			3.0 * content_scale
		)
		draw_ops += 2
	canvas.draw_line(
		_screen_point(Vector2(76.0, 480.0), content_scale, content_offset),
		_screen_point(Vector2(684.0, 480.0), content_scale, content_offset),
		Color(0.82, 0.58, 0.24, 0.46),
		1.0 * content_scale
	)
	draw_ops += 1
	canvas.draw_string(
		font,
		stock_panel.position + Vector2(14.0, 27.0) * content_scale,
		str(model.get("shop_stock_label", "상점 상품")),
		HORIZONTAL_ALIGNMENT_LEFT,
		stock_panel.size.x - 28.0 * content_scale,
		maxi(11, int(round(17.0 * content_scale))),
		Color(0.94, 0.82, 0.59, 1.0)
	)
	canvas.draw_string(
		font,
		owned_panel.position + Vector2(14.0, 27.0) * content_scale,
		str(model.get("shop_player_label", "소지 아이템")),
		HORIZONTAL_ALIGNMENT_LEFT,
		owned_panel.size.x * 0.48,
		maxi(11, int(round(17.0 * content_scale))),
		Color(0.94, 0.82, 0.59, 1.0)
	)
	canvas.draw_string(
		font,
		owned_panel.position + Vector2(owned_panel.size.x * 0.50, 27.0 * content_scale),
		str(model.get(
			"shop_owned_read_only_text",
			TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SHOP_OWNED_SALE_HINT
			)
		)),
		HORIZONTAL_ALIGNMENT_RIGHT,
		owned_panel.size.x * 0.46,
		maxi(9, int(round(12.0 * content_scale))),
		Color(0.63, 0.58, 0.51, 0.94)
	)
	draw_ops += 3
	var card_renderer: Object = render_context.get("card_renderer", null)
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	var active_visuals: Object = render_context.get("active_item_hud_visuals", null)
	var actions: Array = model.get("actions", [])
	var stock_rects: Array = model.get("shop_stock_card_rects", [])
	var selected_index := int(model.get("selected_index", -1))
	var hovered_index := int(model.get("hovered_index", -1))
	var stock_visible_index := 0
	var drawn_product_count := 0
	if card_renderer != null and card_renderer.has_method("draw_tower_shop_product_card"):
		for action_index in range(actions.size()):
			if not (actions[action_index] is Dictionary):
				continue
			var action := actions[action_index] as Dictionary
			if str(action.get("id", "")) == TowerShopNodeModalState.ACTION_END_WORK:
				continue
			if stock_visible_index >= stock_rects.size():
				break
			if not (stock_rects[stock_visible_index] is Rect2):
				stock_visible_index += 1
				continue
			var draw_result_value: Variant = card_renderer.call(
				"draw_tower_shop_product_card",
				canvas,
				action,
				stock_rects[stock_visible_index] as Rect2,
				action_index == selected_index,
				action_index == hovered_index,
				bool(action.get("enabled", true)),
				icon_renderer,
				active_visuals
			)
			if draw_result_value is Dictionary:
				draw_ops += int((draw_result_value as Dictionary).get("draw_ops", 0))
			drawn_product_count += 1
			stock_visible_index += 1
	var owned_items: Array = model.get("shop_owned_items", [])
	var owned_rects: Array = model.get("shop_owned_slot_rects", [])
	var hovered_owned_index := int(model.get("hovered_owned_index", -1))
	var drawn_owned_slot_count := 0
	if card_renderer != null and card_renderer.has_method("draw_tower_shop_owned_slot"):
		for slot_index in range(mini(owned_items.size(), owned_rects.size())):
			if not (owned_items[slot_index] is Dictionary) or not (owned_rects[slot_index] is Rect2):
				continue
			var draw_result_value: Variant = card_renderer.call(
				"draw_tower_shop_owned_slot",
				canvas,
				owned_items[slot_index] as Dictionary,
				owned_rects[slot_index] as Rect2,
				slot_index == hovered_owned_index,
				icon_renderer,
				active_visuals
			)
			if draw_result_value is Dictionary:
				draw_ops += int((draw_result_value as Dictionary).get("draw_ops", 0))
			drawn_owned_slot_count += 1
		if not shop_drag.is_empty():
			var lifted_choice_value: Variant = shop_drag.get("choice", {})
			var lifted_rect_value: Variant = shop_drag.get("lifted_rect", Rect2())
			if lifted_choice_value is Dictionary and lifted_rect_value is Rect2:
				var lifted_draw_result: Variant = card_renderer.call(
					"draw_tower_shop_owned_slot",
					canvas,
					lifted_choice_value as Dictionary,
					lifted_rect_value as Rect2,
					true,
					icon_renderer,
					active_visuals
				)
				if lifted_draw_result is Dictionary:
					draw_ops += int((lifted_draw_result as Dictionary).get("draw_ops", 0))
	var gold_float_visuals: Array = model.get("shop_gold_float_visuals", [])
	var gold_float_receipt := _draw_shop_gold_float_visuals(
		canvas,
		gold_float_visuals,
		content_scale
	)
	draw_ops += int(gold_float_receipt.get("draw_ops", 0))
	return {
		"draw_ops": draw_ops,
		"draw_op_ceiling": TOWER_SHOP_FRAME_DRAW_OP_CEILING,
		"product_count": drawn_product_count,
		"owned_slot_count": drawn_owned_slot_count,
		"currency_entry_count": balance_entries.size(),
		"drag_active": not shop_drag.is_empty(),
		"gold_float_count": gold_float_visuals.size(),
		"gold_float_number_draw_count": int(
			gold_float_receipt.get("number_draw_count", 0)
		),
		"gold_float_icon_texture_draw_count": int(
			gold_float_receipt.get("icon_texture_draw_count", 0)
		),
		"gold_float_icon_texture_path": str(
			gold_float_receipt.get("icon_texture_path", "")
		),
		"used_stacked_layout": true,
		"within_ceiling": draw_ops <= TOWER_SHOP_FRAME_DRAW_OP_CEILING,
	}


func _draw_shop_gold_float_visuals(
	canvas: CanvasItem,
	visuals: Array,
	content_scale: float
) -> Dictionary:
	var receipt := {
		"draw_ops": 0,
		"number_draw_count": 0,
		"icon_texture_draw_count": 0,
		"icon_texture_path": "",
	}
	if visuals.is_empty():
		return receipt
	var font := ThemeDB.fallback_font
	var font_size := maxi(11, int(round(18.0 * content_scale)))
	var outline_size := maxi(1, int(round(2.0 * content_scale)))
	for visual_value in visuals:
		if not (visual_value is Dictionary):
			continue
		var visual := visual_value as Dictionary
		var alpha := clampf(float(visual.get("alpha", 1.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var text := str(visual.get("text", ""))
		var baseline: Vector2 = visual.get("position", Vector2.ZERO)
		baseline += Vector2(0.0, 20.0 * content_scale)
		var color := (
			Color(0.20, 1.0, 0.39, alpha)
			if int(visual.get("gold_delta", 0)) > 0
			else Color(1.0, 0.31, 0.31, alpha)
		)
		canvas.draw_string_outline(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			outline_size,
			Color(0.0, 0.0, 0.0, 0.88 * alpha)
		)
		canvas.draw_string(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			color
		)
		var text_width := font.get_string_size(
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size
		).x
		var icon_size := maxf(12.0, 18.0 * content_scale)
		var icon_center_y := baseline.y - float(font_size) * 0.34
		var icon_rect := Rect2(
			Vector2(
				baseline.x + text_width + 4.0 * content_scale,
				icon_center_y - icon_size * 0.5
			),
			Vector2(icon_size, icon_size)
		)
		# GRT-038: the reused bitmap is explicitly scaled to the inline glyph box;
		# native-size TextureRect behavior would explode a 1280px source in this HUD.
		canvas.draw_texture_rect(
			SHOP_GOLD_FLOAT_ICON_TEXTURE,
			icon_rect,
			false,
			Color(1.0, 1.0, 1.0, alpha)
		)
		receipt["draw_ops"] = int(receipt["draw_ops"]) + 3
		receipt["number_draw_count"] = int(receipt["number_draw_count"]) + 1
		receipt["icon_texture_draw_count"] = (
			int(receipt["icon_texture_draw_count"]) + 1
		)
		receipt["icon_texture_path"] = SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH
	return receipt


func _draw_shop_item_tooltip(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var shop_drag_value: Variant = model.get("shop_drag", {})
	if shop_drag_value is Dictionary and not (shop_drag_value as Dictionary).is_empty():
		return
	var tooltip_overlay: Object = render_context.get("shop_item_tooltip_overlay", null)
	if (
		tooltip_overlay == null
		or not tooltip_overlay.has_method("_set_hover_data")
		or not tooltip_overlay.has_method("_draw_dual_item_tooltip")
	):
		return
	var choice: Dictionary = {}
	var action: Dictionary = {}
	var anchor_rect := Rect2()
	var entries: Array = []
	var right_header := ""
	var hovered_owned_index := int(model.get("hovered_owned_index", -1))
	if hovered_owned_index >= 0:
		var owned_items: Array = model.get("shop_owned_items", [])
		var owned_rects: Array = model.get("shop_owned_slot_rects", [])
		if hovered_owned_index >= owned_items.size() or hovered_owned_index >= owned_rects.size():
			return
		if not (owned_items[hovered_owned_index] is Dictionary):
			return
		choice = owned_items[hovered_owned_index] as Dictionary
		if choice.is_empty() or bool(choice.get("empty_slot", false)):
			return
		anchor_rect = owned_rects[hovered_owned_index] as Rect2
		entries = [{
			"text": (
				"판매가 %d 금화 · 원가의 50%%" % int(choice.get("sell_price", 0))
				if bool(choice.get("sellable", false))
				else str(choice.get(
					"unsellable_reason",
					"이 아이템은 판매할 수 없습니다."
				))
			)
		}]
		right_header = str(model.get("shop_player_label", "소지 아이템"))
	else:
		var hovered_index := int(model.get("hovered_index", -1))
		var actions: Array = model.get("actions", [])
		var action_rects: Array = model.get("action_rects", [])
		if hovered_index < 0 or hovered_index >= actions.size() or hovered_index >= action_rects.size():
			return
		if not (actions[hovered_index] is Dictionary) or not (action_rects[hovered_index] is Rect2):
			return
		action = actions[hovered_index] as Dictionary
		if str(action.get("id", "")) == TowerShopNodeModalState.ACTION_END_WORK:
			return
		var payload_value: Variant = action.get("payload", {})
		if not (payload_value is Dictionary):
			return
		var choice_value: Variant = (payload_value as Dictionary).get("choice", {})
		if not (choice_value is Dictionary):
			return
		choice = choice_value as Dictionary
		anchor_rect = action_rects[hovered_index] as Rect2
		entries.append({"text": str(action.get("cost_text", ""))})
		var reason := str(action.get("unavailable_reason", "")).strip_edges()
		entries.append({
			"text": reason if not reason.is_empty() else str(model.get(
				"shop_purchase_available_text",
				"구매 가능"
			))
		})
		right_header = str(model.get("shop_stock_label", "상점 상품"))
	if choice.is_empty() or not anchor_rect.has_area():
		return
	var body := str(choice.get("description", "")).strip_edges()
	if body.is_empty():
		body = "설명이 없습니다."
	var color_value: Variant = choice.get("icon_color", Color(0.78, 0.65, 0.42))
	var color: Color = color_value if color_value is Color else Color(0.78, 0.65, 0.42)
	var data_value: Variant = tooltip_overlay.call(
		"_set_hover_data",
		{},
		str(choice.get("name", action.get("label", ""))),
		str(choice.get("level_text", choice.get("rarity", ""))),
		body,
		color,
		Color.WHITE,
		anchor_rect,
		entries,
		right_header
	)
	if not (data_value is Dictionary):
		return
	tooltip_overlay.call(
		"_draw_dual_item_tooltip",
		canvas,
		data_value as Dictionary,
		model.get("pointer_position", anchor_rect.get_center()),
		model.get("view_size", Vector2(760.0, 750.0)),
		ThemeDB.fallback_font,
		color,
		str(choice.get("name", action.get("label", ""))),
		str(choice.get("level_text", choice.get("rarity", ""))),
		body,
		entries,
		render_context.get("icon_renderer", null)
	)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)
