extends RefCounted

# Owns shared node-button chrome, text measurement cache and draw receipts. Prewarmed by the facade.

const NodeVisualPolicy := preload("res://scripts/tower_ascent/tower_node_visual_policy.gd")

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const TextLayoutCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")

const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")

const HwangyeokUnifiedButtonDrawer := preload(
	"res://scripts/ui/hwangyeok_unified_button_drawer.gd"
)

const PAPER := Color("f1dfb8")

const SEALED := Color("5e5145")

static var _node_button_text_cache := TextLayoutCache.new()

var _campfire_unified_button_drawer: Object = HwangyeokUnifiedButtonDrawer.new()

var _last_node_modal_button_draw_receipts: Array[Dictionary] = []


func _draw_modal_action_row(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float = 1.0,
	visual_state: Dictionary = {},
	reduced_lod: bool = false
) -> void:
	# Spring's leave and browse-return actions both retain the end_work ID.
	var secondary := str(action.get("id", "")) == "end_work"
	_draw_node_modal_unified_button(
		canvas, rect, action, selected and not secondary,
		content_scale, visual_state, reduced_lod
	)


func _node_modal_button_visual(model: Dictionary, index: int) -> Dictionary:
	var visuals: Array = model.get("interaction_visuals", [])
	if index < visuals.size() and visuals[index] is Dictionary:
		return visuals[index] as Dictionary
	return {
		"hover_blend": 1.0 if index == int(model.get("hovered_index", -1)) else 0.0,
		"pressed": index == int(model.get("pressed_index", -1)),
	}


func _draw_node_modal_unified_button(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	primary: bool,
	content_scale: float,
	visual_state: Dictionary,
	reduced_lod: bool,
	centered: bool = false,
	surface: String = "modal_action_row"
) -> void:
	var visual_plan := NodeVisualPolicy.build_modal_action_row_visual_plan(
		rect,
		visual_state,
		content_scale
	)
	var visual_rect: Rect2 = visual_plan.get("visual_rect", rect)
	var enabled := bool(action.get("enabled", true))
	var button_start := MetaPerf.begin()
	var receipt: Dictionary = _campfire_unified_button_drawer.draw_chrome(
		canvas, visual_rect, enabled, primary and enabled,
		float(visual_plan.get("hover_blend", 0.0)) > 0.0,
		bool(visual_plan.get("pressed", false)), reduced_lod
	)
	MetaPerf.finish("button.chrome", button_start)
	button_start = MetaPerf.begin()
	var label_rect: Rect2 = receipt.get("label_rect", Rect2())
	var label := str(action.get("label", ""))
	var cost := str(action.get("cost_text", ""))
	var font := ThemeDB.fallback_font
	var text_color := PAPER if enabled else Color(SEALED, 0.86)
	var cost_muhon := int(action.get("cost_muhon", 0))
	var gap := 8.0 * content_scale if not cost.is_empty() else 0.0
	var cost_size := (
		MuhonCostGlyph.fit_font_size(
			font, cost_muhon, maxi(9, int(round(14.0 * content_scale))), 9,
			label_rect.size.x * 0.35
		)
		if cost_muhon > 0
		else _node_modal_fitted_font_size(
			font, cost, maxi(9, int(round(14.0 * content_scale))),
			label_rect.size.x * 0.35, label_rect.size.y
		)
	)
	var cost_width := (
		MuhonCostGlyph.measure(font, cost_muhon, cost_size).x
		if cost_muhon > 0
		else _node_modal_text_size(font, cost, cost_size).x
	)
	var label_width := maxf(1.0, label_rect.size.x - cost_width - gap)
	var label_size := _node_modal_fitted_font_size(
		font, label, maxi(10, int(round(16.0 * content_scale))),
		label_width, label_rect.size.y
	)
	var baseline := label_rect.get_center().y + (
		font.get_ascent(label_size) - font.get_descent(label_size)
	) * 0.5
	canvas.draw_string(
		font, Vector2(label_rect.position.x, baseline), label,
		HORIZONTAL_ALIGNMENT_CENTER if centered and cost.is_empty() else HORIZONTAL_ALIGNMENT_LEFT,
		label_width, label_size, text_color
	)
	if cost_muhon > 0:
		# 무혼 cost draws as "<amount> <soul orb>"; `cost_text` stays for receipts.
		MuhonCostGlyph.draw(
			canvas, font, cost_muhon,
			Vector2(label_rect.end.x - cost_width, label_rect.get_center().y + (
				font.get_ascent(cost_size) - font.get_descent(cost_size)
			) * 0.5), cost_size, text_color
		)
	elif not cost.is_empty():
		canvas.draw_string(
			font, Vector2(label_rect.end.x - cost_width, label_rect.get_center().y + (
				font.get_ascent(cost_size) - font.get_descent(cost_size)
			) * 0.5), cost, HORIZONTAL_ALIGNMENT_RIGHT, cost_width, cost_size, text_color
		)
	# Keep the shop's existing draw budget receipt honest after replacing its
	# two flat rectangles with nine texture-region draws.
	var chrome_draw_ops := 9 if bool(receipt.get("nine_patch", false)) else 3
	if not bool(receipt.get("nine_patch", false)) and not reduced_lod and enabled and str(receipt.get("state", "")) != "pressed":
		chrome_draw_ops += 1
	receipt.merge({
		"surface": surface, "action_id": str(action.get("id", "")),
		"label": label, "cost_text": cost, "enabled": enabled,
		"hit_rect": rect, "visual_rect": visual_rect, "live_text": true,
		"label_font_size": label_size, "label_available_width": label_width,
		"label_measured_width": _node_modal_text_size(font, label, label_size).x,
		"cost_measured_width": cost_width,
		"draw_ops": chrome_draw_ops + 1 + (0 if cost.is_empty() else 1),
		"label_top": baseline - font.get_ascent(label_size),
		"label_bottom": baseline + font.get_descent(label_size),
	})
	_last_node_modal_button_draw_receipts.append(receipt)
	MetaPerf.finish("button.text", button_start)


static func _node_modal_text_size(font: Font, text: String, size: int) -> Vector2:
	return _node_button_text_cache.measure(font, text, size)


static func _node_modal_fitted_font_size(
	font: Font, text: String, preferred: int, width: float, height: float
) -> int:
	return _node_button_text_cache.fit_size(font, text, preferred, width, height)


func get_node_button_text_cache_status() -> Dictionary:
	return _node_button_text_cache.get_status()
