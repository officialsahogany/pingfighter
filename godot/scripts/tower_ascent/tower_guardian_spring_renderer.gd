extends RefCounted

# Owns guardian-spring presentation, capsule observation and layout. Uses prepared assets and existing ritual host from render context.

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")

var _buttons: NodeButtons

const BalanceRenderer := preload("res://scripts/tower_ascent/tower_balance_renderer.gd")
const SpringPrayerResultRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd")

var _balances: BalanceRenderer
var _guardian_spring_capsule_draw_observer_for_tests := Callable()


func _init(buttons: NodeButtons, balances: BalanceRenderer) -> void:
	_buttons = buttons
	_balances = balances


func set_guardian_spring_capsule_draw_observer_for_tests(observer: Callable) -> void:
	_guardian_spring_capsule_draw_observer_for_tests = observer


func _draw_guardian_spring_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var water_rect := Rect2(
		rect.position + Vector2(0.0, rect.size.y * 0.48),
		Vector2(rect.size.x, rect.size.y * 0.52)
	)
	canvas.draw_rect(water_rect, Color("0b3540"), true)
	var spring_center := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.67)
	for index in range(8, 0, -1):
		canvas.draw_arc(
			spring_center,
			rect.size.y * (0.035 + float(index) * 0.035),
			0.0,
			TAU,
			64,
			Color(accent, 0.05 + float(8 - index) * 0.018),
			2.0
		)
	for index in range(7):
		var y := rect.position.y + rect.size.y * (0.20 + float(index) * 0.055)
		canvas.draw_arc(Vector2(rect.get_center().x, y), rect.size.x * 0.22, PI, TAU, 36, Color(0.82, 0.95, 0.91, 0.08), 7.0)


func _draw_guardian_spring_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	var asset_bundle: Dictionary = render_context.get(
		"guardian_spring_presentation_assets",
		{}
	)
	var textures: Dictionary = asset_bundle.get("textures", {})
	var background: Texture2D = textures.get("background", null) as Texture2D
	var statue: Texture2D = textures.get("statue", null) as Texture2D
	var glow: Texture2D = textures.get("glow", null) as Texture2D
	var capsule: Texture2D = textures.get("capsule", null) as Texture2D
	if background == null or statue == null or glow == null or capsule == null:
		return
	var view_size: Vector2 = model.get("view_size", Vector2(760.0, 750.0))
	var view_rect := Rect2(Vector2.ZERO, view_size)
	var background_source := _texture_cover_source_rect(background, view_rect)
	canvas.draw_texture_rect_region(
		background,
		view_rect,
		background_source,
		Color.WHITE,
		false,
		true
	)
	canvas.draw_rect(view_rect, Color(0.015, 0.055, 0.050, 0.18), true)
	_draw_guardian_spring_title(canvas, model)
	# 샘터의 금화·무혼 잔액 행은 상단 띠가 같은 값을 상시 표시하므로 그리지 않는다
	# (사용자 결정 2026-09-13). _draw_guardian_spring_balances/레이아웃 빌더는 씰 계약용으로 유지.
	var phase := str(presentation.get("phase", "statue"))
	if phase in ["ascend", "reveal", "confirm", "absorb", "impact", "prayer", "prayer_result"]:
		if phase == "impact":
			var impact_progress := float(presentation.get("phase_progress", 0.0))
			var impact_elapsed := float(presentation.get("phase_elapsed_sec", 0.0))
			var shake_strength := (1.0 - impact_progress) * 6.0
			canvas.draw_set_transform(
				Vector2(
					sin(impact_elapsed * 91.0),
					cos(impact_elapsed * 73.0)
				) * shake_strength,
				0.0,
				Vector2.ONE
			)
		_draw_guardian_spring_statue(canvas, statue, glow, presentation, true)
		_draw_guardian_spring_ritual(canvas, presentation, render_context)
		if phase == "impact":
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if phase == "confirm":
			_draw_guardian_spring_confirmation(
				canvas, presentation,
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
		return
	if bool(presentation.get("capsule_mode", false)):
		_draw_guardian_spring_capsules(
			canvas,
			model,
			presentation,
			capsule,
			render_context
		)
		return
	_draw_guardian_spring_statue(canvas, statue, glow, presentation, false)
	if phase == "menu":
		_draw_guardian_spring_dialogue(canvas, model, presentation)
		_draw_guardian_spring_menu_actions(canvas, model, render_context)
	else:
		_draw_guardian_spring_statue_prompt(canvas, model, presentation)


func _draw_guardian_spring_title(
	canvas: CanvasItem,
	model: Dictionary
) -> void:
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	var offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	# 상단 띠(후행 패스)가 제목을 덮지 않도록 띠 하단 + 10px 아래로 내린다(사용자 신고 2026-09-14).
	var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
	var title_top := offset.y + 24.0 * scale_value
	if reserved_bottom > 0.0:
		title_top = maxf(title_top, reserved_bottom + 10.0 * scale_value)
	var title_rect := Rect2(
		Vector2(offset.x + 190.0 * scale_value, title_top),
		Vector2(380.0, 54.0) * scale_value
	)
	canvas.draw_rect(title_rect, Color(0.02, 0.09, 0.075, 0.78), true)
	canvas.draw_line(
		Vector2(title_rect.position.x + 18.0 * scale_value, title_rect.end.y),
		Vector2(title_rect.end.x - 18.0 * scale_value, title_rect.end.y),
		Color(0.82, 0.72, 0.42, 0.86),
		2.0 * scale_value
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(title_rect.position.x, title_rect.position.y + 37.0 * scale_value),
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		title_rect.size.x,
		maxi(16, int(round(28.0 * scale_value))),
		Color(0.96, 0.91, 0.73)
	)


func build_guardian_spring_balance_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var entries: Array[Dictionary] = []
	for source in [
		{"currency": "gold", "rect": Rect2(28.0, 24.0, 140.0, 34.0)},
		{"currency": "muhon", "rect": Rect2(28.0, 62.0, 140.0, 34.0)},
	]:
		var entry_rect := _screen_rect(
			source.get("rect", Rect2()),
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
			"currency": str(source.get("currency", "")),
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {"entries": entries}


func _draw_guardian_spring_balances(canvas: CanvasItem, model: Dictionary) -> void:
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var layout := build_guardian_spring_balance_layout(
		content_scale,
		model.get("content_offset", Vector2.ZERO)
	)
	var entries: Array = layout.get("entries", [])
	if entries.size() != 2:
		return
	_balances._draw_balance_entry(
		canvas,
		entries[0] as Dictionary,
		str(model.get("gold_text", "")),
		content_scale
	)
	_balances._draw_balance_entry(
		canvas,
		entries[1] as Dictionary,
		str(model.get("muhon_text", "")),
		content_scale
	)


func _draw_guardian_spring_statue(
	canvas: CanvasItem,
	statue: Texture2D,
	glow: Texture2D,
	presentation: Dictionary,
	ritual: bool
) -> void:
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	if not statue_rect.has_area():
		return
	canvas.draw_texture_rect(statue, statue_rect, false, Color.WHITE)
	var glow_alpha := 0.0
	if ritual:
		var ritual_elapsed := float(presentation.get("ritual_elapsed_sec", 0.0))
		# Keep the approved filled core luminous without washing out the three
		# modular ritual pieces layered above it.
		glow_alpha = 0.44 + 0.16 * sin(ritual_elapsed * 7.0)
	elif bool(presentation.get("statue_hovered", false)):
		glow_alpha = 0.92
		if bool(presentation.get("statue_pressed", false)):
			glow_alpha = 1.0
	if glow_alpha > 0.0:
		# GRT-047/GRT-057: only the approved alpha-matched silhouette texture is
		# modulated. No rectangular halo is drawn behind transparent pixels.
		canvas.draw_texture_rect(
			glow,
			statue_rect,
			false,
			Color(1.0, 1.0, 1.0, glow_alpha)
		)


func _draw_guardian_spring_statue_prompt(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	var prompt_rect := Rect2(
		Vector2(statue_rect.position.x - 30.0, statue_rect.end.y + 10.0),
		Vector2(statue_rect.size.x + 60.0, 34.0)
	)
	canvas.draw_rect(prompt_rect, Color(0.02, 0.08, 0.07, 0.68), true)
	canvas.draw_string(
		ThemeDB.fallback_font,
		prompt_rect.position + Vector2(0.0, prompt_rect.size.y * 0.72),
		str(model.get("guardian_spring_prompt_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		prompt_rect.size.x,
		14,
		Color(0.91, 0.93, 0.78)
	)


func _draw_guardian_spring_dialogue(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var dialogue_rect: Rect2 = presentation.get("dialogue_rect", Rect2())
	if not dialogue_rect.has_area():
		return
	canvas.draw_rect(dialogue_rect, Color(0.02, 0.08, 0.07, 0.88), true)
	canvas.draw_rect(dialogue_rect, Color(0.77, 0.70, 0.43, 0.82), false, 2.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		dialogue_rect.position + Vector2(0.0, dialogue_rect.size.y * 0.67),
		str(model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		dialogue_rect.size.x,
		maxi(13, int(round(16.0 * float(model.get("content_scale", 1.0))))),
		Color(0.96, 0.93, 0.80)
	)


func _draw_guardian_spring_menu_actions(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var actions: Array = model.get("actions", [])
	var rects: Array = model.get("action_rects", [])
	var visuals: Array = model.get("interaction_visuals", [])
	var selected_index := int(model.get("selected_index", 0))
	var card_renderer: Object = render_context.get("card_renderer", null)
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var rect := rects[index] as Rect2
		if not rect.has_area():
			continue
		var action := actions[index] as Dictionary
		if str(action.get("id", "")) == "end_work":
			_buttons._draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_buttons._node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			continue
		if card_renderer != null and card_renderer.has_method("draw_tower_node_card"):
			var visual_state: Dictionary = (
				(visuals[index] as Dictionary).duplicate(true)
				if index < visuals.size() and visuals[index] is Dictionary
				else {}
			)
			visual_state["node_accent"] = Color(0.34, 0.86, 0.68)
			card_renderer.call(
				"draw_tower_node_card",
				canvas,
				action,
				rect,
				index == selected_index,
				render_context.get("icon_renderer", null),
				index,
				render_context.get("active_item_hud_visuals", null),
				visual_state
			)
		else:
			_buttons._draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_buttons._node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)


func _draw_guardian_spring_ritual(
	canvas: CanvasItem,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	if str(presentation.get("phase", "")) == "prayer_result":
		SpringPrayerResultRenderer.draw(canvas, presentation, render_context)
		return
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	var center := statue_rect.position + Vector2(
		statue_rect.size.x * 0.50,
		statue_rect.size.y * 0.47
	)
	var progress := float(presentation.get("phase_progress", 0.0))
	var pulse := 0.72 + 0.28 * sin(float(presentation.get("ritual_elapsed_sec", 0.0)) * 3.4)
	# CF: 절차 FX 호스트(구운 조각 + 전용 셰이더 + GPUParticles2D + Tween)를 실제
	# 캔버스에 붙이고 이번 프레임 위상으로 동기화한다. 아래 즉시모드 겹은 그대로
	# 남는다 — 호스트는 그 위에 빛을 더하지 기존 겹을 대체하지 않는다.
	_sync_guardian_spring_ritual_fx(canvas, presentation, center)
	var asset_bundle: Dictionary = render_context.get("guardian_spring_presentation_assets", {})
	var textures: Dictionary = asset_bundle.get("textures", {})
	var backplate: Texture2D = textures.get("ritual_backplate", null) as Texture2D
	var ring: Texture2D = textures.get("ritual_ring", null) as Texture2D
	var shard: Texture2D = textures.get("soul_seal_shard", null) as Texture2D
	var ritual_rect := Rect2(center - Vector2(150.0, 150.0), Vector2(300.0, 300.0))
	if backplate != null:
		canvas.draw_texture_rect(backplate, ritual_rect, false, Color(1.0, 1.0, 1.0, 0.42 * pulse))
	if ring != null:
		canvas.draw_texture_rect(ring, ritual_rect.grow(18.0), false, Color(1.0, 1.0, 1.0, 0.76 * pulse))
	if shard != null:
		for shard_index in range(4):
			var shard_angle := float(shard_index) * TAU / 4.0 + 0.38
			var shard_center := center + Vector2(cos(shard_angle), sin(shard_angle)) * 126.0
			canvas.draw_texture_rect(
				shard,
				Rect2(shard_center - Vector2(24.0, 24.0), Vector2(48.0, 48.0)),
				false,
				Color(1.0, 1.0, 1.0, 0.58 + 0.18 * pulse)
			)
	# Deterministic motes keep presentation randomness out of authoritative RNG.
	var elapsed := float(presentation.get("ritual_elapsed_sec", 0.0))
	for point_index in range(8):
		var phase := elapsed * (1.4 + float(point_index % 3) * 0.18) + float(point_index) * 1.91
		var radius := 42.0 + float((point_index * 17) % 68)
		var point := center + Vector2(cos(phase), sin(phase * 0.83)) * radius
		canvas.draw_circle(
			point,
			2.2 + float(point_index % 3),
			Color(0.76, 1.0, 0.90, 0.34 + 0.28 * pulse)
		)
	if str(presentation.get("operation", "")) == "prayer":
		return
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	if icon_renderer == null or not icon_renderer.has_method("draw_icon"):
		return
	var icon_rect: Rect2 = presentation.get("ritual_icon_rect", Rect2())
	if bool(presentation.get("acquisition_started", false)):
		var source_rect: Rect2 = presentation.get("ritual_icon_source_rect", icon_rect)
		var effect := {
			"progress": float(presentation.get("acquisition_progress", 0.0)),
			"target_pos": presentation.get("acquisition_target_pos", Vector2(380.0, 690.0)),
			# Guardian Spring uses only the head glyph: one 16-op fallback instead
			# of the former three trail glyphs plus head (about 64 ops total).
			"trail_count": 0,
		}
		# Reuse the existing Tower Chosik card-to-slot absorption geometry and trail.
		var card_renderer: Object = render_context.get("card_renderer", null)
		if (
			card_renderer != null
			and card_renderer.has_method("draw_tower_acquisition_absorption")
			and card_renderer.has_method("build_tower_acquisition_absorbing_rect")
		):
			card_renderer.call(
				"draw_tower_acquisition_absorption",
				canvas,
				source_rect,
				effect
			)
			var animated_rect_value: Variant = card_renderer.call(
				"build_tower_acquisition_absorbing_rect",
				source_rect,
				effect
			)
			if animated_rect_value is Rect2:
				icon_rect = animated_rect_value as Rect2
	canvas.draw_circle(
		icon_rect.get_center(),
		maxf(4.0, minf(icon_rect.size.x, icon_rect.size.y) * 0.54),
		Color(0.04, 0.17, 0.14, 0.88)
	)
	icon_renderer.call(
		"draw_icon",
		canvas,
		"unlock_soul_summon_art",
		icon_rect,
		1.0,
		true
	)
	if str(presentation.get("phase", "")) == "impact":
		var impact_center: Vector2 = presentation.get(
			"acquisition_target_pos",
			Vector2(380.0, 690.0)
		)
		canvas.draw_circle(
			impact_center,
			lerpf(18.0, 62.0, progress),
			Color(0.76, 1.0, 0.88, (1.0 - progress) * 0.20)
		)
		canvas.draw_circle(
			impact_center,
			lerpf(10.0, 34.0, progress),
			Color(0.94, 1.0, 0.82, (1.0 - progress) * 0.34)
		)


func _sync_guardian_spring_ritual_fx(
	canvas: CanvasItem,
	presentation: Dictionary,
	center: Vector2
) -> bool:
	var host_value: Variant = presentation.get("ritual_fx_host", null)
	if not (host_value is Node2D):
		return false
	var host := host_value as Node2D
	if not is_instance_valid(host) or not host.has_method("sync_ritual"):
		return false
	return bool(host.call("sync_on_canvas", canvas, {
		"phase": str(presentation.get("phase", "")),
		"operation": str(presentation.get("operation", "")),
		"phase_progress": float(presentation.get("phase_progress", 0.0)),
		"ritual_elapsed_sec": float(presentation.get("ritual_elapsed_sec", 0.0)),
		"content_scale": float(presentation.get("content_scale", 1.0)),
		"center": center,
		"confirmation_panel_rect": presentation.get("confirmation_panel_rect", Rect2()),
		"acquisition_target_pos": presentation.get("acquisition_target_pos", center),
	}))


func _draw_guardian_spring_confirmation(
	canvas: CanvasItem,
	presentation: Dictionary,
	reduced_lod: bool = false
) -> void:
	var panel: Rect2 = presentation.get("confirmation_panel_rect", Rect2())
	var no_rect: Rect2 = presentation.get("confirmation_no_rect", Rect2())
	var yes_rect: Rect2 = presentation.get("confirmation_yes_rect", Rect2())
	if not panel.has_area():
		return
	canvas.draw_rect(panel, Color(0.015, 0.07, 0.06, 0.96), true)
	canvas.draw_rect(panel, Color(0.70, 0.91, 0.70, 0.88), false, 2.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		panel.position + Vector2(20.0, 60.0),
		str(presentation.get("confirmation_question", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		panel.size.x - 40.0,
		20,
		Color(0.95, 0.96, 0.82)
	)
	var selection := int(presentation.get("confirmation_selection", 0))
	for button_index in range(2):
		var rect := no_rect if button_index == 0 else yes_rect
		var selected := selection == button_index
		_buttons._draw_node_modal_unified_button(
			canvas, rect, {
				"id": "confirmation_no" if button_index == 0 else "confirmation_yes",
				"label": str(presentation.get(
					"confirmation_no_text" if button_index == 0 else "confirmation_yes_text", ""
				)),
			}, button_index == 1,
			maxf(0.001, float(presentation.get("content_scale", 1.0))),
			{"hover_blend": 1.0 if selected else 0.0}, reduced_lod,
			true, "guardian_spring_confirmation"
		)


func _draw_guardian_spring_capsules(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	capsule_texture: Texture2D,
	render_context: Dictionary
) -> void:
	var actions: Array = model.get("actions", [])
	var rects: Array = model.get("action_rects", [])
	var selected_index := int(model.get("selected_index", 0))
	var hovered_index := int(model.get("hovered_index", -1))
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var action := actions[index] as Dictionary
		var rect := rects[index] as Rect2
		if not rect.has_area():
			continue
		var payload_value: Variant = action.get("payload", {})
		var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
		var operation := str(payload.get("operation", ""))
		if operation not in ["first_pick", "browse_candidate"]:
			_buttons._draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_buttons._node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			continue
		var active := bool(action.get("enabled", true))
		var portrait_rect := Rect2(
			rect.position + Vector2(rect.size.x * 0.26, rect.size.y * 0.24),
			Vector2(rect.size.x * 0.48, rect.size.y * 0.52)
		)
		canvas.draw_circle(
			portrait_rect.get_center(),
			minf(portrait_rect.size.x, portrait_rect.size.y) * 0.54,
			Color(0.025, 0.11, 0.10, 0.88)
		)
		var pet_id := str(payload.get("pet_id", ""))
		var portrait_drawn := (
			icon_renderer != null
			and icon_renderer.has_method("draw_guardian_portrait")
			and bool(icon_renderer.call(
				"draw_guardian_portrait",
				canvas,
				pet_id,
				portrait_rect,
				1.0,
				active
			))
		)
		if _guardian_spring_capsule_draw_observer_for_tests.is_valid():
			_guardian_spring_capsule_draw_observer_for_tests.call(
				pet_id,
				icon_renderer == null,
				portrait_drawn,
				not portrait_drawn
			)
		if not portrait_drawn:
			canvas.draw_circle(
				portrait_rect.get_center(),
				minf(portrait_rect.size.x, portrait_rect.size.y) * 0.24,
				Color(0.34, 0.78, 0.65, 0.84 if active else 0.42)
			)
		canvas.draw_texture_rect(
			capsule_texture,
			rect,
			false,
			Color.WHITE if active else Color(0.56, 0.56, 0.56, 0.78)
		)
		if index == selected_index or index == hovered_index:
			canvas.draw_line(
				rect.position + Vector2(rect.size.x * 0.20, rect.size.y * 0.10),
				rect.position + Vector2(rect.size.x * 0.80, rect.size.y * 0.10),
				Color(1.0, 0.91, 0.55, 0.96),
				3.0
			)
		if operation == "browse_candidate":
			var cost_text := str(action.get("cost_text", "")).strip_edges()
			if not cost_text.is_empty():
				var price_rect := Rect2(
					rect.position + Vector2(rect.size.x * 0.19, rect.size.y * 0.14),
					Vector2(rect.size.x * 0.62, rect.size.y * 0.10)
				)
				canvas.draw_rect(price_rect, Color(0.035, 0.12, 0.105, 0.94), true)
				canvas.draw_rect(price_rect, Color(0.98, 0.76, 0.31, 0.92), false, 1.5)
				canvas.draw_string(
					ThemeDB.fallback_font,
					price_rect.position + Vector2(0.0, price_rect.size.y * 0.73),
					cost_text,
					HORIZONTAL_ALIGNMENT_CENTER,
					price_rect.size.x,
					12,
					Color(1.0, 0.88, 0.48) if active else Color(0.66, 0.61, 0.44)
				)
		var label_rect := Rect2(
			rect.position + Vector2(rect.size.x * 0.12, rect.size.y * 0.78),
			Vector2(rect.size.x * 0.76, rect.size.y * 0.13)
		)
		canvas.draw_rect(label_rect, Color(0.015, 0.07, 0.065, 0.78), true)
		canvas.draw_string(
			ThemeDB.fallback_font,
			label_rect.position + Vector2(0.0, label_rect.size.y * 0.70),
			str(action.get("label", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			label_rect.size.x,
			13,
			Color(0.96, 0.92, 0.77) if active else Color(0.60, 0.61, 0.58)
		)
	if hovered_index >= 0 and hovered_index < actions.size():
		var hovered_action_value: Variant = actions[hovered_index]
		if hovered_action_value is Dictionary:
			_draw_guardian_spring_capsule_tooltip(
				canvas,
				hovered_action_value as Dictionary,
				model,
				render_context
			)
	_draw_guardian_spring_capsule_status(canvas, model, presentation)


func _draw_guardian_spring_capsule_tooltip(
	canvas: CanvasItem,
	action: Dictionary,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var tooltip := build_guardian_spring_capsule_tooltip_model(action, model)
	if tooltip.is_empty():
		return
	var tooltip_rect: Rect2 = tooltip.get("rect", Rect2())
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	canvas.draw_rect(tooltip_rect, Color(0.015, 0.065, 0.058, 0.94), true)
	canvas.draw_rect(tooltip_rect, Color(0.82, 0.73, 0.44, 0.88), false, 2.0 * scale_value)
	var font := ThemeDB.fallback_font
	canvas.draw_string(
		font,
		tooltip_rect.position + Vector2(16.0, 26.0) * scale_value,
		str(tooltip.get("name", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		tooltip_rect.size.x - 32.0 * scale_value,
		maxi(12, int(round(17.0 * scale_value))),
		Color(0.98, 0.92, 0.72)
	)
	if bool(tooltip.get("name_only", false)):
		return
	var description_lines: Array = tooltip.get("detail_lines", [])
	for line_index in range(description_lines.size()):
		canvas.draw_string(
			font,
			tooltip_rect.position + Vector2(16.0, 52.0 + float(line_index) * 20.0) * scale_value,
			str(description_lines[line_index]),
			HORIZONTAL_ALIGNMENT_LEFT,
			tooltip_rect.size.x - 32.0 * scale_value,
			maxi(11, int(round(13.0 * scale_value))),
			Color(0.84, 0.91, 0.83)
		)
	canvas.draw_string(
		font,
		tooltip_rect.position + Vector2(16.0, tooltip_rect.size.y - 13.0 * scale_value),
		str(tooltip.get("cost_text", "")),
		HORIZONTAL_ALIGNMENT_RIGHT,
		tooltip_rect.size.x - 32.0 * scale_value,
		maxi(11, int(round(13.0 * scale_value))),
		Color(0.98, 0.78, 0.40)
	)
	var card_renderer: Object = render_context.get("card_renderer", null)
	if card_renderer != null and card_renderer.has_method("build_tower_node_hover_detail_layout"):
		# Consume the canonical semantic row builder even though the capsule owns
		# the visual chrome. First-pick blind/full-preview policy remains action data.
		card_renderer.call("build_tower_node_hover_detail_layout", action, tooltip_rect)


func build_guardian_spring_capsule_tooltip_model(
	action: Dictionary,
	model: Dictionary
) -> Dictionary:
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	var choice_value: Variant = payload.get("choice", {})
	var choice: Dictionary = choice_value as Dictionary if choice_value is Dictionary else {}
	var operation := str(payload.get("operation", ""))
	if operation not in ["first_pick", "browse_candidate"]:
		return {}
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	var offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var name_only := operation == "browse_candidate"
	var tooltip_rect := Rect2(
		offset + Vector2(74.0, 472.0) * scale_value,
		Vector2(612.0, 52.0 if name_only else 128.0) * scale_value
	)
	var description := str(choice.get("description", "")).strip_edges()
	var description_lines: Array = Array(description.split("\n", false))
	var max_description_lines := 1 if bool(choice.get("guardian_blind_preview", false)) else 3
	return {
		"rect": tooltip_rect,
		"name": str(choice.get("name", action.get("label", ""))),
		"name_only": name_only,
		"detail_lines": (
			[] if name_only
			else description_lines.slice(0, mini(max_description_lines, description_lines.size()))
		),
		"cost_text": "" if name_only else str(action.get("cost_text", "")),
	}


func _draw_guardian_spring_capsule_status(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var dialogue_rect: Rect2 = presentation.get("dialogue_rect", Rect2())
	if not dialogue_rect.has_area():
		return
	canvas.draw_rect(dialogue_rect, Color(0.02, 0.08, 0.07, 0.82), true)
	canvas.draw_string(
		ThemeDB.fallback_font,
		dialogue_rect.position + Vector2(0.0, dialogue_rect.size.y * 0.68),
		str(model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		dialogue_rect.size.x,
		14,
		Color(0.94, 0.91, 0.77)
	)


func _texture_cover_source_rect(texture: Texture2D, target_rect: Rect2) -> Rect2:
	var texture_size := texture.get_size()
	if (
		texture_size.x <= 0.0
		or texture_size.y <= 0.0
		or target_rect.size.x <= 0.0
		or target_rect.size.y <= 0.0
	):
		return Rect2()
	var scale := maxf(
		target_rect.size.x / texture_size.x,
		target_rect.size.y / texture_size.y
	)
	var source_size := target_rect.size / maxf(0.001, scale)
	return Rect2((texture_size - source_size) * 0.5, source_size)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)
