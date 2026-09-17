extends RefCounted

const NodeVisualPolicy := preload("res://scripts/tower_ascent/tower_node_visual_policy.gd")

# Owns campfire artwork, menu rendering and receipts. Borrows the prewarmed shared button drawer.

var _campfire_unified_button_drawer: Object
const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")

const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)

const CAMPFIRE_BODY_DRAW_SIZE := Vector2(190.0, 190.0)

const CAMPFIRE_WISP_DRAW_SIZE := Vector2(72.0, 72.0)

const CAMPFIRE_FLAME_DRAW_SIZE := Vector2(104.0, 104.0)

const CAMPFIRE_WISP_GATHER_HEIGHT_RATIO := 0.42

const CAMPFIRE_BODY_SOURCE_SIZE := Vector2(512.0, 512.0)

const CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT := Rect2(108.0, 160.0, 296.0, 45.0)

const CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT := Rect2(108.0, 205.0, 296.0, 15.0)

const CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y := 260.0

const FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV := "FEEDBACK18_BA_USE_LEGACY_FLAME_ANCHOR"

const CAMPFIRE_WISP_STARTS := {
	"wisp_cyan": Vector2(220.0, 330.0),
	"wisp_violet": Vector2(545.0, 320.0),
	"wisp_jade": Vector2(380.0, 160.0),
}

const PAPER := Color("f1dfb8")

const SEALED := Color("5e5145")

var _last_rpg_dialogue_draw_receipt: Dictionary = {}

var _last_campfire_button_draw_receipts: Array[Dictionary] = []

var _last_campfire_art_draw_receipt: Dictionary = {}


func _init(campfire_unified_button_drawer: Object) -> void:
	_campfire_unified_button_drawer = campfire_unified_button_drawer


func _draw_campfire_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary,
	previous_dialogue_receipt: Dictionary
) -> void:
	_last_rpg_dialogue_draw_receipt = previous_dialogue_receipt
	_last_campfire_button_draw_receipts.clear()
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var fire_rect: Rect2 = presentation.get("fire_rect", Rect2())
	var fire_center := fire_rect.get_center()
	var intensity := maxf(0.2, float(presentation.get("flame_intensity", 0.6)))
	var elapsed_sec := maxf(0.0, float(presentation.get("elapsed_sec", 0.0)))
	var title_baseline := _screen_point(Vector2(126.0, 70.0), content_scale, content_offset)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(32.0 * content_scale))),
		8,
		Color(0.02, 0.025, 0.06, 0.88)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(32.0 * content_scale))),
		Color("ffe6a0")
	)
	var campfire_bundle := _campfire_asset_bundle(render_context)
	if _campfire_bitmap_bundle_ready(campfire_bundle):
		_last_campfire_art_draw_receipt = _draw_campfire_bitmap_art(
			canvas,
			presentation,
			campfire_bundle,
			content_scale,
			content_offset,
			fire_center
		)
	else:
		_draw_campfire_procedural_art(
			canvas,
			presentation,
			content_scale,
			fire_rect,
			fire_center,
			intensity,
			elapsed_sec
		)
		_last_campfire_art_draw_receipt = {
			"render_mode": "procedural_fallback",
			"bundle_ready": false,
			"ignition_stage": str(presentation.get("ignition_stage", "dormant")),
			"body_bitmap_draw_count": 0,
			"wisp_bitmap_draw_count": 0,
			"flame_bitmap_draw_count": 0,
			"procedural_fire_draw_count": 1,
			"flame_frame_index": -1,
		}
	var rpg_dialogue_value: Variant = presentation.get("rpg_dialogue", {})
	if (
		rpg_dialogue_value is Dictionary
		and bool((rpg_dialogue_value as Dictionary).get("enabled", false))
	):
		_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
			canvas,
			rpg_dialogue_value as Dictionary,
			bool(render_context.get("node_modal_static_hud_lod", false)),
			false,
			_rpg_dialogue_chrome_bundle(render_context)
		)
		return
	var dialogue_text := str(presentation.get("dialogue_text", ""))
	if not dialogue_text.is_empty():
		var dialogue_rect := _screen_rect(
			Rect2(70.0, 405.0, 620.0, 64.0),
			content_scale,
			content_offset
		)
		canvas.draw_rect(dialogue_rect, Color(0.025, 0.035, 0.075, 0.90), true)
		canvas.draw_rect(dialogue_rect, Color("f1ba62"), false, 2.0 * content_scale)
		canvas.draw_string(
			font,
			dialogue_rect.position + Vector2(12.0, dialogue_rect.size.y * 0.64),
			dialogue_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			dialogue_rect.size.x - 24.0,
			maxi(11, int(round(19.0 * content_scale))),
			Color("fff5dc")
		)
	if bool(presentation.get("menu_visible", false)):
		var actions: Array = model.get("actions", [])
		var action_rects: Array = presentation.get("action_rects", [])
		var interaction_visuals: Array = model.get("interaction_visuals", [])
		var has_pointer_visuals := bool(model.get("has_pointer_visuals", false))
		var selected_index := int(model.get("selected_index", 0))
		for action_index in range(actions.size()):
			if not (actions[action_index] is Dictionary):
				continue
			var action := actions[action_index] as Dictionary
			if str(action.get("id", "")) == "end_work":
				continue
			var action_rect := (
				action_rects[action_index] as Rect2
				if action_index < action_rects.size()
				and action_rects[action_index] is Rect2
				else Rect2()
			)
			if action_rect.has_area():
				var visual_state: Dictionary = {}
				if (
					has_pointer_visuals
					and action_index < interaction_visuals.size()
					and interaction_visuals[action_index] is Dictionary
				):
					visual_state = (
						interaction_visuals[action_index] as Dictionary
					).duplicate(true)
					visual_state["node_accent"] = Color("f1ba62")
				_draw_campfire_action_row(
					canvas,
					action_rect,
					action,
					action_index == selected_index,
					content_scale,
					visual_state,
					bool(render_context.get("node_modal_static_hud_lod", false))
				)
		var status_text := str(model.get("status_text", ""))
		if not status_text.is_empty():
			canvas.draw_string(
				font,
				_screen_point(Vector2(126.0, 690.0), content_scale, content_offset),
				status_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				508.0 * content_scale,
				maxi(10, int(round(14.0 * content_scale))),
				Color("ead9bd")
			)


static func _campfire_asset_bundle(render_context: Dictionary) -> Dictionary:
	var bundle_value: Variant = render_context.get("campfire_presentation_assets", {})
	return bundle_value as Dictionary if bundle_value is Dictionary else {}


static func _campfire_bitmap_bundle_ready(bundle: Dictionary) -> bool:
	if not bool(bundle.get("ready", false)):
		return false
	var textures_value: Variant = bundle.get("textures", {})
	var contract_value: Variant = bundle.get("runtime_contract", {})
	if not (textures_value is Dictionary) or not (contract_value is Dictionary):
		return false
	var textures := textures_value as Dictionary
	for asset_key in [
		"background",
		"body",
		"wisp_cyan",
		"wisp_violet",
		"wisp_jade",
		"flame",
	]:
		if not (textures.get(asset_key, null) is Texture2D):
			return false
	var contract := contract_value as Dictionary
	return (
		int(contract.get("flame_columns", 0)) == 4
		and int(contract.get("flame_rows", 0)) == 4
		and int(contract.get("flame_frame_count", 0)) == 16
		and contract.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256)
		and is_equal_approx(
			float(contract.get("flame_frame_interval_sec", 0.0)),
			0.08
		)
	)


func _draw_campfire_bitmap_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	bundle: Dictionary,
	content_scale: float,
	content_offset: Vector2,
	fire_center: Vector2
) -> Dictionary:
	var textures := bundle.get("textures", {}) as Dictionary
	var body := textures.get("body", null) as Texture2D
	var flame := textures.get("flame", null) as Texture2D
	var hovered := bool(presentation.get("fire_hovered", false))
	var pressed := bool(presentation.get("fire_pressed", false))
	var body_scale := 0.98 if pressed else (1.04 if hovered else 1.0)
	var body_layout := build_campfire_bitmap_layout(
		fire_center,
		content_scale,
		body_scale,
		1.0
	)
	var body_rect: Rect2 = body_layout.get("body_draw_rect", Rect2())
	var flame_anchor: Vector2 = body_layout.get("flame_anchor", fire_center)
	var wisp_gather_target := _campfire_wisp_gather_target(
		body_layout,
		fire_center
	)
	var body_modulate := (
		Color(1.08, 1.06, 1.0, 1.0)
		if hovered and not pressed
		else Color.WHITE
	)
	canvas.draw_texture_rect(
		body,
		body_rect,
		false,
		body_modulate
	)

	var stage := str(presentation.get("ignition_stage", "dormant"))
	var wisp_positions: Array[Vector2] = []
	var wisp_draw_count := 0
	var wisp_light_draw_count := 0
	if stage in ["gather", "bloom"]:
		var linear_progress := clampf(
			float(presentation.get("wisp_tween_progress", 0.0)),
			0.0,
			1.0
		)
		var tween_progress := float(Tween.interpolate_value(
			0.0,
			1.0,
			linear_progress,
			1.0,
			Tween.TRANS_QUAD,
			Tween.EASE_IN_OUT
		))
		var bloom_progress := clampf(
			float(presentation.get("ignition_bloom_progress", 0.0)),
			0.0,
			1.0
		)
		var wisp_alpha := 0.92 * (1.0 - bloom_progress)
		var wisp_scale := lerpf(1.0, 0.76, tween_progress)
		for wisp_key_value: Variant in CAMPFIRE_WISP_STARTS.keys():
			var wisp_key := str(wisp_key_value)
			var wisp := textures.get(wisp_key, null) as Texture2D
			var start_canvas: Vector2 = CAMPFIRE_WISP_STARTS[wisp_key]
			var start_screen := _screen_point(
				start_canvas,
				content_scale,
				content_offset
			)
			var wisp_center := start_screen.lerp(
				wisp_gather_target,
				tween_progress
			)
			var wisp_size := CAMPFIRE_WISP_DRAW_SIZE * content_scale * wisp_scale
			var glow_size := wisp_size * 1.34
			canvas.draw_texture_rect(
				wisp,
				Rect2(wisp_center - glow_size * 0.5, glow_size),
				false,
				Color(1.0, 1.0, 1.0, wisp_alpha * 0.18)
			)
			canvas.draw_texture_rect(
				wisp,
				Rect2(wisp_center - wisp_size * 0.5, wisp_size),
				false,
				Color(1.0, 1.0, 1.0, wisp_alpha)
			)
			wisp_positions.append(wisp_center)
			wisp_draw_count += 1
			wisp_light_draw_count += 1

	var flame_draw_count := 0
	var flame_frame_index := -1
	if stage in ["bloom", "loop"]:
		flame_frame_index = clampi(
			int(presentation.get("flame_frame_index", 0)),
			0,
			15
		)
		var bloom_progress := clampf(
			float(presentation.get("ignition_bloom_progress", 1.0)),
			0.0,
			1.0
		)
		var bloom_ease := float(Tween.interpolate_value(
			0.0,
			1.0,
			bloom_progress,
			1.0,
			Tween.TRANS_BACK,
			Tween.EASE_OUT
		))
		var flame_alpha := bloom_progress if stage == "bloom" else 1.0
		var flame_scale := lerpf(0.72, 1.0, bloom_ease)
		if bool(presentation.get("rainbow_glow", false)):
			flame_scale *= 1.08
		body_layout = build_campfire_bitmap_layout(
			fire_center,
			content_scale,
			body_scale,
			flame_scale
		)
		flame_anchor = body_layout.get("flame_anchor", fire_center)
		var flame_rect: Rect2 = body_layout.get("flame_draw_rect", Rect2())
		var source_position := Vector2(
			float(flame_frame_index % 4) * 256.0,
			float(floori(float(flame_frame_index) / 4.0)) * 256.0
		)
		canvas.draw_texture_rect_region(
			flame,
			flame_rect,
			Rect2(source_position, Vector2(256.0, 256.0)),
			Color(1.0, 1.0, 1.0, flame_alpha)
		)
		flame_draw_count = 1

	return {
		"render_mode": "bitmap",
		"bundle_ready": true,
		"ignition_stage": stage,
		"body_bitmap_draw_count": 1,
		"wisp_bitmap_draw_count": wisp_draw_count,
		"wisp_light_draw_count": wisp_light_draw_count,
		"wisp_positions": wisp_positions,
		"wisp_gather_target": wisp_gather_target,
		"flame_bitmap_draw_count": flame_draw_count,
		"procedural_fire_draw_count": 0,
		"flame_frame_index": flame_frame_index,
		"flame_grid": Vector2i(4, 4),
		"flame_frame_count": 16,
		"flame_cell_size": Vector2i(256, 256),
		"body_draw_rect": body_layout.get("body_draw_rect", Rect2()),
		"brazier_inner_window_rect": body_layout.get("brazier_inner_window_rect", Rect2()),
		"brazier_rim_band_rect": body_layout.get("brazier_rim_band_rect", Rect2()),
		"lower_log_top_y": body_layout.get("lower_log_top_y", 0.0),
		"flame_anchor": flame_anchor,
		"flame_draw_rect": body_layout.get("flame_draw_rect", Rect2()),
	}


func _campfire_wisp_gather_target(
	body_layout: Dictionary,
	fallback: Vector2
) -> Vector2:
	var anchor_value: Variant = body_layout.get("wisp_gather_target", fallback)
	return anchor_value as Vector2 if anchor_value is Vector2 else fallback


func build_campfire_bitmap_layout(
	fire_center: Vector2,
	content_scale: float = 1.0,
	body_scale: float = 1.0,
	flame_scale: float = 1.0
) -> Dictionary:
	var safe_content_scale := maxf(0.001, content_scale)
	var safe_body_scale := maxf(0.001, body_scale)
	var body_size := CAMPFIRE_BODY_DRAW_SIZE * safe_content_scale * safe_body_scale
	var body_rect := Rect2(fire_center - body_size * 0.5, body_size)
	var source_to_screen := body_rect.size / CAMPFIRE_BODY_SOURCE_SIZE
	var inner_window_rect := Rect2(
		body_rect.position
			+ CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT.position * source_to_screen,
		CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT.size * source_to_screen
	)
	var rim_band_rect := Rect2(
		body_rect.position
			+ CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT.position * source_to_screen,
		CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT.size * source_to_screen
	)
	var flame_size := (
		CAMPFIRE_FLAME_DRAW_SIZE
		* safe_content_scale
		* safe_body_scale
		* maxf(0.001, flame_scale)
	)
	var flame_bottom_y := rim_band_rect.get_center().y
	if OS.get_environment(FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV).strip_edges() == "1":
		flame_bottom_y = fire_center.y - 22.0 * safe_content_scale + flame_size.y * 0.5
	var flame_anchor := Vector2(inner_window_rect.get_center().x, flame_bottom_y)
	return {
		"body_source_size": CAMPFIRE_BODY_SOURCE_SIZE,
		"brazier_inner_window_source_rect": CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT,
		"brazier_rim_band_source_rect": CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT,
		"body_draw_rect": body_rect,
		"brazier_inner_window_rect": inner_window_rect,
		"brazier_rim_band_rect": rim_band_rect,
		"lower_log_top_y": (
			body_rect.position.y
			+ CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y * source_to_screen.y
		),
		"flame_anchor": flame_anchor,
		"wisp_gather_target": flame_anchor - Vector2(0.0, flame_size.y * CAMPFIRE_WISP_GATHER_HEIGHT_RATIO),
		"flame_draw_rect": Rect2(
			Vector2(flame_anchor.x - flame_size.x * 0.5, flame_anchor.y - flame_size.y),
			flame_size
		),
	}


func _draw_campfire_procedural_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	fire_rect: Rect2,
	fire_center: Vector2,
	intensity: float,
	elapsed_sec: float
) -> void:
	if bool(presentation.get("rainbow_glow", false)):
		var rainbow_colors := [
			Color("fa556f"),
			Color("f4a949"),
			Color("f7e36c"),
			Color("65d884"),
			Color("5ab8ed"),
			Color("9778e8"),
		]
		for rainbow_index in range(rainbow_colors.size()):
			var ring_color: Color = rainbow_colors[rainbow_index]
			ring_color.a = 0.34
			canvas.draw_arc(
				fire_center,
				fire_rect.size.x * (0.50 + float(rainbow_index) * 0.07),
				0.0,
				TAU,
				64,
				ring_color,
				maxf(2.0, 5.0 * content_scale)
			)
	canvas.draw_circle(
		fire_center,
		fire_rect.size.x * 0.46,
		Color(1.0, 0.68, 0.25, 0.08 + 0.05 * intensity)
	)
	var log_half := Vector2(39.0, 15.0) * content_scale
	canvas.draw_line(
		fire_center - Vector2(log_half.x, -log_half.y),
		fire_center + Vector2(log_half.x, -log_half.y),
		Color("6f351e"),
		maxf(7.0, 12.0 * content_scale)
	)
	canvas.draw_line(
		fire_center - Vector2(log_half.x, log_half.y),
		fire_center + Vector2(log_half.x, log_half.y),
		Color("4e2619"),
		maxf(7.0, 12.0 * content_scale)
	)
	for flame_index in range(3):
		var sway := sin(
			elapsed_sec * (4.1 + float(flame_index))
			+ float(flame_index) * 1.7
		)
		var flame_x := (
			fire_center.x + (float(flame_index) - 1.0) * 25.0 * content_scale
		)
		var flame_height := (
			(55.0 + float(flame_index % 2) * 26.0) * content_scale * intensity
		)
		var flame_width := (27.0 + float(flame_index % 2) * 7.0) * content_scale
		var flame_base_y := fire_center.y + 9.0 * content_scale
		var flame_points := PackedVector2Array([
			Vector2(flame_x - flame_width, flame_base_y),
			Vector2(flame_x + flame_width, flame_base_y),
			Vector2(
				flame_x + sway * 12.0 * content_scale,
				flame_base_y - flame_height
			),
		])
		canvas.draw_colored_polygon(
			flame_points,
			Color("ff7b36") if flame_index != 1 else Color("ffd35d")
		)
	canvas.draw_circle(
		fire_center - Vector2(0.0, 22.0 * content_scale),
		maxf(8.0, 16.0 * content_scale),
		Color("fff1ad")
	)
	if str(presentation.get("phase", "")) == "dormant":
		var interaction_color := (
			Color("fff3b0")
			if bool(presentation.get("fire_hovered", false))
			else Color(0.96, 0.67, 0.28, 0.58)
		)
		canvas.draw_arc(
			fire_center,
			fire_rect.size.x * 0.49,
			0.0,
			TAU,
			64,
			interaction_color,
			maxf(2.0, 4.0 * content_scale)
		)


static func build_modal_action_row_visual_plan(
	rect: Rect2,
	visual_state: Dictionary,
	content_scale: float = 1.0
) -> Dictionary:
	return NodeVisualPolicy.build_modal_action_row_visual_plan(rect, visual_state, content_scale)


func _draw_campfire_action_row(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float = 1.0,
	visual_state: Dictionary = {},
	reduced_lod: bool = false
) -> void:
	var visual_plan := build_modal_action_row_visual_plan(
		rect,
		visual_state,
		content_scale
	)
	var visual_rect: Rect2 = visual_plan.get("visual_rect", rect)
	var enabled := bool(action.get("enabled", true))
	var hovered := float(visual_plan.get("hover_blend", 0.0)) > 0.0
	var pressed := bool(visual_plan.get("pressed", false))
	var receipt: Dictionary = _campfire_unified_button_drawer.draw_chrome(
		canvas,
		visual_rect,
		enabled,
		selected and enabled,
		hovered,
		pressed,
		reduced_lod
	)
	receipt["action_id"] = str(action.get("id", ""))
	receipt["label"] = str(action.get("label", ""))
	receipt["cost_text"] = str(action.get("cost_text", ""))
	receipt["enabled"] = enabled
	receipt["selected"] = selected
	receipt["hit_rect"] = rect
	receipt["visual_rect"] = visual_rect
	receipt["live_text"] = true
	_last_campfire_button_draw_receipts.append(receipt.duplicate(true))

	var label_rect: Rect2 = receipt.get(
		"label_rect",
		visual_rect.grow_individual(
			-34.0 * content_scale,
			-7.0 * content_scale,
			-34.0 * content_scale,
			-7.0 * content_scale
		)
	)
	var text_color := PAPER if enabled else Color(SEALED, 0.86)
	var cost_width := minf(92.0 * content_scale, label_rect.size.x * 0.28)
	var label_width := maxf(1.0, label_rect.size.x - cost_width - 8.0 * content_scale)
	var baseline_y := label_rect.position.y + minf(
		25.0 * content_scale,
		label_rect.size.y * 0.70
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(label_rect.position.x, baseline_y),
		str(action.get("label", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		label_width,
		maxi(10, int(round(16.0 * content_scale))),
		text_color
	)
	var campfire_cost_muhon := int(action.get("cost_muhon", 0))
	if campfire_cost_muhon > 0:
		MuhonCostGlyph.draw_aligned(
			canvas,
			ThemeDB.fallback_font,
			campfire_cost_muhon,
			Vector2(label_rect.end.x - cost_width, baseline_y),
			cost_width,
			HORIZONTAL_ALIGNMENT_RIGHT,
			maxi(9, int(round(14.0 * content_scale))),
			text_color
		)
	else:
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(label_rect.end.x - cost_width, baseline_y),
			str(action.get("cost_text", "")),
			HORIZONTAL_ALIGNMENT_RIGHT,
			cost_width,
			maxi(9, int(round(14.0 * content_scale))),
			text_color
		)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)


static func _rpg_dialogue_chrome_bundle(render_context: Dictionary) -> Dictionary:
	var bundle_value: Variant = render_context.get("rpg_dialogue_chrome_assets", {})
	return bundle_value as Dictionary if bundle_value is Dictionary else {}


func get_dialogue_draw_receipt() -> Dictionary:
	return _last_rpg_dialogue_draw_receipt
