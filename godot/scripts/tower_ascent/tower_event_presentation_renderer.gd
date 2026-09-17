extends RefCounted

# Owns scripted-event and Taiji-elder portrait/dialogue/offer painting and Sanjeok prewarm. Shares the node-button presenter.

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")

var _buttons: NodeButtons
const NodeVisualPolicy := preload("res://scripts/tower_ascent/tower_node_visual_policy.gd")

const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)

const INK := Color("30271f")

const SCRIPTED_EVENT_NORMAL_TEXT_COLOR := Color("fff8e2")

const SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR := Color("a9adb5")

const SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR := Color("272832")

const SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR := Color("bfb49e")

const TowerSanjeokPortraitArt := preload("res://scripts/tower_ascent/tower_sanjeok_portrait_art.gd")
const TaijiPortraitArt := preload("res://scripts/tower_ascent/tower_taiji_elder_portrait_art.gd")
const TowerScriptedPortraitArtCatalog := preload("res://scripts/tower_ascent/tower_scripted_portrait_art_catalog.gd")
const TowerScriptedEventCatalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")

var _scripted_event_portrait_robe_points := PackedVector2Array([
	Vector2(110.0, 141.6), Vector2(44.0, 346.0), Vector2(176.0, 346.0),
])

var _scripted_event_shadow_body_points := PackedVector2Array([
	Vector2(96.0, 120.0), Vector2(124.0, 120.0),
	Vector2(124.0, 144.0), Vector2(153.0, 156.0),
	Vector2(195.0, 245.0), Vector2(173.0, 255.0),
	Vector2(149.0, 208.0), Vector2(142.0, 248.0),
	Vector2(176.0, 346.0), Vector2(44.0, 346.0),
	Vector2(78.0, 248.0), Vector2(71.0, 208.0),
	Vector2(47.0, 255.0), Vector2(25.0, 245.0),
	Vector2(67.0, 156.0), Vector2(96.0, 144.0),
])

var _last_rpg_dialogue_draw_receipt: Dictionary = {}

var _last_scripted_event_question_layout: Dictionary = {}

var _sanjeok_portrait_art: Object = TowerScriptedPortraitArtCatalog.new()
var _taiji_portrait_art := TaijiPortraitArt.new()


func _init(buttons: NodeButtons) -> void:
	_buttons = buttons


func prewarm_sanjeok_portrait_assets_step() -> bool:
	return _sanjeok_portrait_art.prewarm_step()


func prewarm_taiji_portrait_assets_step() -> bool:
	return _taiji_portrait_art.prewarm_step()


func _draw_taiji_elder_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var moon_center := rect.position + Vector2(rect.size.x * 0.72, rect.size.y * 0.22)
	canvas.draw_circle(moon_center, rect.size.y * 0.105, Color(accent, 0.20))
	canvas.draw_circle(moon_center, rect.size.y * 0.075, Color("e8dfbe"))
	var distant_mountains := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.62),
		rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.38),
		rect.position + Vector2(rect.size.x * 0.33, rect.size.y * 0.66),
		rect.position + Vector2(rect.size.x * 0.51, rect.size.y * 0.44),
		rect.position + Vector2(rect.size.x * 0.69, rect.size.y * 0.63),
		rect.position + Vector2(rect.size.x * 0.84, rect.size.y * 0.46),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.60),
		rect.end,
	])
	canvas.draw_colored_polygon(distant_mountains, Color("171d25"))
	var foreground := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.80),
		rect.position + Vector2(rect.size.x * 0.25, rect.size.y * 0.68),
		rect.position + Vector2(rect.size.x * 0.48, rect.size.y * 0.84),
		rect.position + Vector2(rect.size.x * 0.75, rect.size.y * 0.70),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.78),
		rect.end,
	])
	canvas.draw_colored_polygon(foreground, Color("0c1119"))
	var seal_center := rect.position + Vector2(rect.size.x * 0.50, rect.size.y * 0.27)
	var seal_radius := rect.size.y * 0.070
	canvas.draw_circle(seal_center, seal_radius, Color(0.94, 0.91, 0.80, 0.16))
	canvas.draw_circle(seal_center - Vector2(0.0, seal_radius * 0.48), seal_radius * 0.48, Color(0.04, 0.05, 0.07, 0.78))
	canvas.draw_circle(seal_center + Vector2(0.0, seal_radius * 0.48), seal_radius * 0.48, Color(0.92, 0.88, 0.74, 0.72))
	canvas.draw_circle(seal_center - Vector2(0.0, seal_radius * 0.48), seal_radius * 0.13, Color(0.92, 0.88, 0.74, 0.84))
	canvas.draw_circle(seal_center + Vector2(0.0, seal_radius * 0.48), seal_radius * 0.13, Color(0.04, 0.05, 0.07, 0.88))
	canvas.draw_arc(seal_center, seal_radius, 0.0, TAU, 64, Color(accent, 0.74), 2.0)


func _draw_scripted_event_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var horizon_y := rect.position.y + rect.size.y * 0.64
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.76, rect.size.y * 0.20),
		rect.size.y * 0.11,
		Color(accent, 0.18)
	)
	canvas.draw_rect(
		Rect2(Vector2(rect.position.x, horizon_y), Vector2(rect.size.x, rect.end.y - horizon_y)),
		Color("171517"),
		true
	)
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var pillar_x := rect.get_center().x + side * rect.size.x * 0.39
		canvas.draw_rect(
			Rect2(Vector2(pillar_x - 18.0, rect.position.y), Vector2(36.0, rect.size.y)),
			Color("211c1d"),
			true
		)
		canvas.draw_line(
			Vector2(pillar_x, rect.position.y),
			Vector2(pillar_x, rect.end.y),
			Color(accent, 0.32),
			3.0
		)
	for index in range(7):
		var x := rect.position.x + rect.size.x * (0.10 + float(index) * 0.135)
		var y := horizon_y + float(index % 3) * rect.size.y * 0.045
		canvas.draw_circle(
			Vector2(x, y),
			7.0 + float(index % 2) * 4.0,
			Color(accent, 0.16)
		)


func _draw_scripted_event_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary,
	previous_dialogue_receipt: Dictionary
) -> void:
	_last_rpg_dialogue_draw_receipt = previous_dialogue_receipt
	var font := ThemeDB.fallback_font
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var scene_portrait := TowerScriptedEventCatalog.is_scene_portrait_kind(str(presentation.get("portrait_kind", "")))
	var title_baseline := _screen_point(
		Vector2(170.0, 68.0) if scene_portrait else Vector2(286.0, 78.0),
		content_scale, content_offset
	)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(presentation.get("title", model.get("title", ""))),
		HORIZONTAL_ALIGNMENT_CENTER,
		420.0 * content_scale,
		maxi(16, int(round(30.0 * content_scale))),
		7,
		Color(0.02, 0.02, 0.025, 0.94)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(presentation.get("title", model.get("title", ""))),
		HORIZONTAL_ALIGNMENT_CENTER,
		420.0 * content_scale,
		maxi(16, int(round(30.0 * content_scale))),
		Color("ead8ad")
	)
	_draw_scripted_event_portrait(canvas, presentation, content_scale)
	var phase := str(presentation.get("phase", ""))
	if phase in ["intro", "reply", "result"]:
		var dialogue_value: Variant = presentation.get("rpg_dialogue", {})
		if dialogue_value is Dictionary and bool(
			(dialogue_value as Dictionary).get("enabled", false)
		):
			var dialogue_model := dialogue_value as Dictionary
			var dialogue_text_color := (
				SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR
				if str(dialogue_model.get("style", "normal")) == "monologue"
				else SCRIPTED_EVENT_NORMAL_TEXT_COLOR
			)
			_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
				canvas,
				dialogue_model,
				bool(render_context.get("node_modal_static_hud_lod", false)),
				false,
				_rpg_dialogue_chrome_bundle(render_context),
				dialogue_text_color,
				# Scene portraits (including absent/missing art) own this whole slot.
				str(presentation.get("portrait_pose", "")) == "shadow"
				or TowerScriptedEventCatalog.is_scene_portrait_kind(str(presentation.get("portrait_kind", "")))
			)
		return
	if phase != "decision":
		return
	var question_rect: Rect2 = presentation.get("question_rect", Rect2())
	canvas.draw_rect(question_rect, Color(0.035, 0.04, 0.055, 0.88), true)
	canvas.draw_rect(question_rect, Color("bfa76e"), false, 2.0 * content_scale)
	var context_line := str(presentation.get("context_line", "")).strip_edges()
	var question_inner := question_rect.grow(-16.0 * content_scale)
	var context_size := maxi(12, int(round(16.0 * content_scale)))
	var question_size := maxi(13, int(round(19.0 * content_scale)))
	var question_top := question_inner.position
	question_top.y += font.get_ascent(context_size if not context_line.is_empty() else question_size)
	if not context_line.is_empty():
		canvas.draw_multiline_string(
			font,
			question_top,
			context_line,
			HORIZONTAL_ALIGNMENT_LEFT,
			question_rect.size.x - 32.0 * content_scale,
			context_size,
			-1,
			Color("c7bfae")
		)
		question_top.y += font.get_multiline_string_size(
			context_line, HORIZONTAL_ALIGNMENT_LEFT, question_inner.size.x, context_size
		).y + 6.0 * content_scale + font.get_ascent(question_size) - font.get_ascent(context_size)
	_last_scripted_event_question_layout = {
		"inner_rect": question_inner,
		"question_baseline": question_top,
		"question_font_size": question_size,
		"question_top": question_top.y - font.get_ascent(question_size),
	}
	canvas.draw_multiline_string(
		font,
		question_top,
		str(presentation.get("question", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		question_rect.size.x - 32.0 * content_scale,
		question_size,
		-1,
		Color("f4ecd8")
	)
	if bool(presentation.get("final_offer", false)) and not scene_portrait:
		var card_rect: Rect2 = presentation.get("final_card_rect", Rect2())
		canvas.draw_rect(card_rect, Color(0.10, 0.085, 0.08, 0.96), true)
		canvas.draw_rect(card_rect, Color("d0ad62"), false, 3.0 * content_scale)
		canvas.draw_circle(
			card_rect.position + Vector2(card_rect.size.x * 0.5, card_rect.size.y * 0.34),
			42.0 * content_scale,
			Color("8f4032")
		)
		canvas.draw_arc(
			card_rect.position + Vector2(card_rect.size.x * 0.5, card_rect.size.y * 0.34),
			50.0 * content_scale,
			0.0,
			TAU,
			48,
			Color("e1c17a"),
			3.0 * content_scale
		)
		canvas.draw_string(
			font,
			card_rect.position + Vector2(18.0, card_rect.size.y * 0.61),
			str(presentation.get("card_title", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			card_rect.size.x - 36.0,
			maxi(15, int(round(23.0 * content_scale))),
			Color("f2dfae")
		)
		canvas.draw_multiline_string(
			font,
			card_rect.position + Vector2(22.0, card_rect.size.y * 0.76),
			str(presentation.get("card_description", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			card_rect.size.x - 44.0,
			maxi(11, int(round(15.0 * content_scale))),
			3,
			Color("d8d0bd")
		)
	_draw_scripted_event_options(canvas, presentation, content_scale, model, render_context)


func _draw_scripted_event_portrait(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float
) -> void:
	var rect: Rect2 = presentation.get("portrait_rect", Rect2())
	if not rect.has_area():
		return
	if str(presentation.get("portrait_pose", "")) == "absent":
		return
	var shadow := str(presentation.get("portrait_pose", "")) == "shadow"
	var portrait_kind := str(presentation.get("portrait_kind", "generic_npc"))
	var scene_portrait := TowerScriptedEventCatalog.is_scene_portrait_kind(portrait_kind)
	if not scene_portrait:
		canvas.draw_rect(
			rect,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR if shadow else Color(0.025, 0.028, 0.035, 0.84),
			true
		)
		canvas.draw_rect(rect, Color("8f7e62"), false, 2.0 * content_scale)
	var portrait_texture: Texture2D = _sanjeok_portrait_art.get_cached_texture(
		str(presentation.get("portrait_kind", "generic_npc")),
		str(presentation.get("portrait_pose", "closed_sleeve"))
	)
	if portrait_kind == "monkey" and portrait_texture == null:
		return
	if portrait_texture != null:
		canvas.draw_texture_rect(
			portrait_texture,
			TowerSanjeokPortraitArt.contain_rect(rect, portrait_texture.get_size()),
			false
		)
	else:
		var center := rect.get_center()
		var head_center := Vector2(center.x, rect.position.y + rect.size.y * 0.27)
		canvas.draw_circle(
			head_center,
			rect.size.x * 0.17,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR if shadow else Color("c2aa8a")
		)
		if not shadow:
			canvas.draw_arc(
				head_center - Vector2(0.0, rect.size.y * 0.035),
				rect.size.x * 0.18,
				PI,
				TAU,
				24,
				Color("d8d0c2"),
				12.0 * content_scale
			)
		canvas.draw_set_transform(rect.position, 0.0, rect.size / Vector2(220.0, 354.0))
		canvas.draw_colored_polygon(
			_scripted_event_shadow_body_points if shadow else _scripted_event_portrait_robe_points,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR if shadow else Color("554846")
		)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sleeve_raised := portrait_kind == "sanjeok" and str(presentation.get("portrait_pose", "")) == "sleeve_raised"
		var arm_y := rect.position.y + rect.size.y * (0.48 if sleeve_raised else 0.62)
		var arm_end_y := rect.position.y + rect.size.y * (0.39 if sleeve_raised else 0.70)
		if not shadow:
			canvas.draw_line(
				Vector2(center.x - rect.size.x * 0.10, arm_y),
				Vector2(rect.position.x + rect.size.x * 0.12, arm_end_y),
				Color("6f5b56"),
				18.0 * content_scale
			)
			canvas.draw_line(
				Vector2(center.x + rect.size.x * 0.10, arm_y),
				Vector2(rect.end.x - rect.size.x * 0.12, arm_end_y),
				Color("6f5b56"),
				18.0 * content_scale
			)
	var speaker := str(presentation.get("speaker", "")).strip_edges()
	if speaker.is_empty():
		return
	var nameplate_rect: Rect2 = presentation.get("nameplate_rect", Rect2())
	if not nameplate_rect.has_area():
		return
	canvas.draw_rect(nameplate_rect, Color(0.08, 0.065, 0.055, 0.96), true)
	canvas.draw_rect(nameplate_rect, Color("c6a966"), false, 2.0 * content_scale)
	canvas.draw_string(
		ThemeDB.fallback_font,
		nameplate_rect.position + Vector2(8.0, nameplate_rect.size.y * 0.68),
		speaker,
		HORIZONTAL_ALIGNMENT_CENTER,
		nameplate_rect.size.x - 16.0,
		maxi(12, int(round(18.0 * content_scale))),
		Color("f2e6c7")
	)


func _draw_scripted_event_options(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	model: Dictionary = {},
	render_context: Dictionary = {}
) -> void:
	var actions_value: Variant = presentation.get("actions", [])
	var rects_value: Variant = presentation.get("action_rects", [])
	if not (actions_value is Array) or not (rects_value is Array):
		return
	var actions := actions_value as Array
	var rects := rects_value as Array
	var selected_index := int(presentation.get("selected_index", 0))
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var action := actions[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		_buttons._draw_node_modal_unified_button(
			canvas, rect, action, selected, content_scale,
			_buttons._node_modal_button_visual(model, index),
			bool(render_context.get("node_modal_static_hud_lod", false)),
			true, "scripted_event"
		)


func _draw_taiji_elder_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary,
	previous_dialogue_receipt: Dictionary
) -> void:
	_last_rpg_dialogue_draw_receipt = previous_dialogue_receipt
	var font := ThemeDB.fallback_font
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var pose := str(presentation.get("portrait_pose", "nostalgic"))
	var portrait := _taiji_portrait_art.get_cached_texture(pose)
	var portrait_rect := TaijiPortraitArt.portrait_rect(model.get("view_size", Vector2(760.0, 750.0)))
	if portrait != null:
		canvas.draw_texture_rect(portrait, portrait_rect, false)
	elif str(presentation.get("phase", "dialogue")) == "decision":
		_draw_taiji_elder_figure(canvas, content_scale, content_offset)
	var title_baseline := _screen_point(
		Vector2(126.0, 68.0),
		content_scale,
		content_offset
	)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(31.0 * content_scale))),
		7,
		Color(0.02, 0.025, 0.035, 0.92)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(31.0 * content_scale))),
		Color("efe3b6")
	)
	var phase := str(presentation.get("phase", "dialogue"))
	if phase in ["dialogue", "result"]:
		var dialogue_value: Variant = presentation.get("rpg_dialogue", {})
		if (
			dialogue_value is Dictionary
			and bool((dialogue_value as Dictionary).get("enabled", false))
		):
			_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
				canvas,
				dialogue_value as Dictionary,
				bool(render_context.get("node_modal_static_hud_lod", false)),
				false,
				_rpg_dialogue_chrome_bundle(render_context),
				SCRIPTED_EVENT_NORMAL_TEXT_COLOR,
				portrait != null
			)
			_last_rpg_dialogue_draw_receipt.merge({
				"portrait_pose": pose,
				"portrait_bitmap_draw_count": 1 if portrait != null else 0,
				"portrait_rect": portrait_rect,
				"portrait_resource_path": portrait.resource_path if portrait != null else "",
			})
		return
	var source_card_value: Variant = presentation.get("source_card", {})
	var target_card_value: Variant = presentation.get("target_card", {})
	var source_card: Dictionary = (
		source_card_value as Dictionary
		if source_card_value is Dictionary
		else {}
	)
	var target_card: Dictionary = (
		target_card_value as Dictionary
		if target_card_value is Dictionary
		else {}
	)
	var pointer_visuals_value: Variant = presentation.get("pointer_visuals", {})
	var pointer_visuals: Dictionary = (
		pointer_visuals_value as Dictionary
		if pointer_visuals_value is Dictionary
		else {}
	)
	_draw_taiji_elder_offer_card(
		canvas,
		source_card,
		presentation.get("source_card_rect", Rect2()),
		render_context,
		false,
		0,
		pointer_visuals.get("taiji_elder:source", {})
	)
	_draw_taiji_elder_offer_card(
		canvas,
		target_card,
		presentation.get("target_card_rect", Rect2()),
		render_context,
		true,
		1,
		pointer_visuals.get("taiji_elder:target", {})
	)
	_draw_taiji_elder_card_label(
		canvas,
		presentation.get("source_card_rect", Rect2()),
		str(presentation.get("source_card_label", "")),
		content_scale
	)
	_draw_taiji_elder_card_label(
		canvas,
		presentation.get("target_card_rect", Rect2()),
		str(presentation.get("target_card_label", "")),
		content_scale
	)
	var exchange_center := _screen_point(
		Vector2(380.0, 364.0),
		content_scale,
		content_offset
	)
	canvas.draw_circle(exchange_center, 23.0 * content_scale, Color(0.03, 0.04, 0.055, 0.94))
	canvas.draw_arc(
		exchange_center,
		23.0 * content_scale,
		0.0,
		TAU,
		32,
		Color("d8c77f"),
		2.0 * content_scale
	)
	canvas.draw_string(
		font,
		exchange_center + Vector2(-19.0, 7.0) * content_scale,
		"↔",
		HORIZONTAL_ALIGNMENT_CENTER,
		38.0 * content_scale,
		maxi(13, int(round(24.0 * content_scale))),
		Color("f4e7b4")
	)
	if phase == "decision":
		var question_rect: Rect2 = presentation.get("question_rect", Rect2())
		canvas.draw_rect(question_rect, Color(0.025, 0.035, 0.050, 0.93), true)
		canvas.draw_string(
			font,
			question_rect.position + Vector2(0.0, question_rect.size.y * 0.68),
			str(presentation.get("question", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			question_rect.size.x,
			maxi(11, int(round(20.0 * content_scale))),
			Color("fff7db")
		)
		var actions: Array = model.get("actions", [])
		var action_rects: Array = presentation.get("action_rects", [])
		var selected := int(presentation.get("selection", 1))
		for action_index in range(mini(actions.size(), action_rects.size())):
			if actions[action_index] is Dictionary and action_rects[action_index] is Rect2:
				var action := actions[action_index] as Dictionary
				var action_visual_value: Variant = pointer_visuals.get(
					str(action.get("id", "")),
					{}
				)
				var action_visual: Dictionary = (
					action_visual_value as Dictionary
					if action_visual_value is Dictionary
					else {}
				)
				_draw_taiji_elder_decision_button(
					canvas,
					action_rects[action_index] as Rect2,
					action,
					action_index == selected,
					content_scale,
					render_context,
					action_visual,
					action_index == 0
				)
		return
	var result_rect: Rect2 = presentation.get("result_rect", Rect2())
	canvas.draw_rect(result_rect, Color(0.025, 0.035, 0.050, 0.94), true)
	canvas.draw_rect(result_rect, Color("d8c77f"), false, 2.0 * content_scale)
	_draw_taiji_elder_wrapped_text(
		canvas,
		str(presentation.get("result_text", "")),
		result_rect.grow(-14.0 * content_scale),
		maxi(11, int(round(19.0 * content_scale))),
		Color("fff7db"),
		3
	)


func _draw_taiji_elder_card_label(
	canvas: CanvasItem,
	card_rect_value: Variant,
	label: String,
	content_scale: float
) -> Dictionary:
	var copy := label.strip_edges()
	if copy.is_empty() or not (card_rect_value is Rect2):
		return {}
	var card_rect := card_rect_value as Rect2
	if not card_rect.has_area():
		return {}
	var safe_scale := maxf(0.001, content_scale)
	var label_height := 28.0 * safe_scale
	var label_gap := 8.0 * safe_scale
	var label_rect := Rect2(
		Vector2(
			card_rect.position.x,
			card_rect.position.y - label_gap - label_height
		),
		Vector2(card_rect.size.x, label_height)
	)
	canvas.draw_rect(label_rect, Color(0.025, 0.035, 0.050, 0.94), true)
	canvas.draw_rect(
		label_rect,
		Color(0.85, 0.75, 0.45, 0.88),
		false,
		maxf(1.0, 1.5 * safe_scale)
	)
	var font := ThemeDB.fallback_font
	var font_size := maxi(10, int(round(15.0 * safe_scale)))
	var baseline := label_rect.position + Vector2(0.0, label_rect.size.y * 0.71)
	canvas.draw_string_outline(
		font,
		baseline,
		copy,
		HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x,
		font_size,
		maxi(2, int(round(3.0 * safe_scale))),
		Color(0.015, 0.020, 0.028, 0.96)
	)
	canvas.draw_string(
		font,
		baseline,
		copy,
		HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x,
		font_size,
		Color("fff1c2")
	)
	return {
		"text": copy,
		"rect": label_rect,
		"card_rect": card_rect,
	}


func _draw_taiji_elder_figure(
	canvas: CanvasItem,
	content_scale: float,
	content_offset: Vector2
) -> void:
	var center := _screen_point(Vector2(380.0, 310.0), content_scale, content_offset)
	canvas.draw_circle(center + Vector2(0.0, 112.0) * content_scale, 106.0 * content_scale, Color(0.86, 0.80, 0.61, 0.07))
	var robe := PackedVector2Array([
		center + Vector2(-112.0, 160.0) * content_scale,
		center + Vector2(-54.0, 6.0) * content_scale,
		center + Vector2(0.0, -22.0) * content_scale,
		center + Vector2(54.0, 6.0) * content_scale,
		center + Vector2(112.0, 160.0) * content_scale,
	])
	canvas.draw_colored_polygon(robe, Color("232a31"))
	canvas.draw_polyline(robe, Color("d8c77f"), 2.0 * content_scale)
	canvas.draw_circle(center - Vector2(0.0, 54.0) * content_scale, 43.0 * content_scale, Color("d1b789"))
	canvas.draw_arc(center - Vector2(0.0, 55.0) * content_scale, 45.0 * content_scale, PI, TAU, 24, Color("e9e4d3"), 10.0 * content_scale)
	canvas.draw_line(
		center + Vector2(-76.0, 12.0) * content_scale,
		center + Vector2(-105.0, 176.0) * content_scale,
		Color("80613b"),
		7.0 * content_scale
	)
	canvas.draw_arc(center + Vector2(0.0, -42.0) * content_scale, 30.0 * content_scale, 0.18, PI - 0.18, 20, Color("e7e0c7"), 4.0 * content_scale)


func _draw_taiji_elder_offer_card(
	canvas: CanvasItem,
	card: Dictionary,
	rect_value: Variant,
	render_context: Dictionary,
	mythic: bool,
	paper_variant: int,
	pointer_visual_state: Dictionary = {}
) -> void:
	if not (rect_value is Rect2) or not (rect_value as Rect2).has_area():
		return
	var rect := rect_value as Rect2
	var choice := card.duplicate(true)
	if mythic:
		choice["rarity"] = "mythic"
	var action := {
		"id": "taiji_elder:target" if mythic else "taiji_elder:source",
		"label": str(choice.get("name", choice.get("id", ""))),
		"enabled": true,
		"payload": {"choice": choice},
	}
	var card_renderer: Object = render_context.get("card_renderer", null)
	if card_renderer != null and card_renderer.has_method("draw_tower_node_card"):
		var visual_state := NodeVisualPolicy.build_tower_node_card_visual_state(
			"taiji_elder",
			true,
			[pointer_visual_state],
			0,
			not pointer_visual_state.is_empty(),
			Color("d8c77f")
		)
		card_renderer.call(
			"draw_tower_node_card",
			canvas,
			action,
			rect,
			false,
			render_context.get("icon_renderer", null),
			paper_variant,
			render_context.get("active_item_hud_visuals", null),
			visual_state
		)
		return
	var hover_blend := clampf(float(pointer_visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(pointer_visual_state.get("pressed", false))
	var paint_rect := rect.grow(-3.0) if pressed else rect.grow(3.0 * hover_blend)
	var fill := Color("ead9b5") if mythic else Color("d8c79c")
	if hover_blend > 0.0:
		fill = fill.lightened(0.10 * hover_blend)
	if pressed:
		fill = fill.darkened(0.08)
	canvas.draw_rect(paint_rect, fill, true)
	canvas.draw_rect(
		paint_rect,
		Color("d8a945") if mythic else Color("4f4535"),
		false,
		3.0 + hover_blend
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		paint_rect.position + Vector2(10.0, 36.0),
		str(action.get("label", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		paint_rect.size.x - 20.0,
		16,
		INK
	)


func _draw_taiji_elder_decision_button(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float,
	render_context: Dictionary,
	pointer_visual_state: Dictionary,
	primary: bool
) -> void:
	var hover_blend := clampf(float(pointer_visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var hovered := hover_blend > 0.0
	var pressed := bool(pointer_visual_state.get("pressed", false))
	var card_renderer: Object = render_context.get("card_renderer", null)
	if (
		card_renderer != null
		and card_renderer.has_method("_draw_tower_reward_modal_button")
	):
		card_renderer.call(
			"_draw_tower_reward_modal_button",
			canvas,
			rect,
			str(action.get("label", "")),
			bool(action.get("enabled", true)),
			primary,
			"",
			hovered,
			pressed,
			bool(render_context.get("node_modal_static_hud_lod", false))
		)
		if selected and not hovered and not pressed:
			canvas.draw_rect(
				rect.grow(-5.0 * content_scale),
				Color(1.0, 0.86, 0.47, 0.82),
				false,
				1.5 * content_scale
			)
		return
	_buttons._draw_node_modal_unified_button(
		canvas, rect, action, primary, content_scale, pointer_visual_state,
		bool(render_context.get("node_modal_static_hud_lod", false)),
		true, "taiji_fallback"
	)


func _draw_taiji_elder_wrapped_text(
	canvas: CanvasItem,
	text_value: String,
	rect: Rect2,
	font_size: int,
	color: Color,
	max_lines: int
) -> void:
	if text_value.is_empty() or not rect.has_area():
		return
	var font := ThemeDB.fallback_font
	var lines: Array[String] = []
	var current := ""
	for word_value in text_value.split(" ", false):
		var word := str(word_value)
		var candidate := word if current.is_empty() else "%s %s" % [current, word]
		if (
			not current.is_empty()
			and font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x > rect.size.x
		):
			lines.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty():
		lines.append(current)
	if lines.size() > max_lines:
		lines.resize(max_lines)
	var line_height := float(font_size) * 1.34
	var first_baseline := rect.get_center().y - line_height * float(lines.size() - 1) * 0.5 + float(font_size) * 0.36
	for line_index in range(lines.size()):
		canvas.draw_string(
			font,
			Vector2(rect.position.x, first_baseline + float(line_index) * line_height),
			lines[line_index],
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			font_size,
			color
		)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


static func _rpg_dialogue_chrome_bundle(render_context: Dictionary) -> Dictionary:
	var bundle_value: Variant = render_context.get("rpg_dialogue_chrome_assets", {})
	return bundle_value as Dictionary if bundle_value is Dictionary else {}


func get_dialogue_draw_receipt() -> Dictionary:
	return _last_rpg_dialogue_draw_receipt
