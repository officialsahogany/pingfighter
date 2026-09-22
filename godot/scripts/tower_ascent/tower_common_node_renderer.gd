extends RefCounted

# Owns common node chrome, action-card composition and page controls. Shares training/shop/button receipts. The facade keeps model validation and specialized-screen dispatch.

const TrainingPresentation := preload("res://scripts/tower_ascent/tower_training_presentation_renderer.gd")

var _training: TrainingPresentation

const ShopPresentation := preload("res://scripts/tower_ascent/tower_shop_presentation_renderer.gd")

var _shop: ShopPresentation

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")

var _buttons: NodeButtons

const BalanceRenderer := preload("res://scripts/tower_ascent/tower_balance_renderer.gd")

var _balances: BalanceRenderer

const NodeBackdrops := preload("res://scripts/tower_ascent/tower_node_backdrop_renderer.gd")

var _backdrops: NodeBackdrops
const MapPresentation := preload("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")

const NodeVisualPolicy := preload("res://scripts/tower_ascent/tower_node_visual_policy.gd")

const CharacterInfoOverlayTextureDrawer := preload(
	"res://scripts/hud/character_info_overlay_texture_drawer.gd"
)

const TowerTrainingUiArtCatalog := preload(
	"res://scripts/tower_ascent/tower_training_ui_art_catalog.gd"
)

const MODAL_RECT = ShopPresentation.MODAL_RECT

const LAYOUT_FLAG_TRAINING_STAGE := "training_stage"

const LAYOUT_FLAG_SHOP_STACKED := "shop_stacked"

const LAYOUT_FLAG_PAGE_CONTROLS := "page_controls"

const TOWER_SHOP_FRAME_DRAW_OP_CEILING = ShopPresentation.TOWER_SHOP_FRAME_DRAW_OP_CEILING

const INK = MapPresentation.INK

const INK_SOFT = MapPresentation.INK_SOFT

const PAPER = MapPresentation.PAPER

const CINNABAR_DARK = MapPresentation.CINNABAR_DARK

const GOLD = MapPresentation.GOLD

const SEALED = MapPresentation.SEALED


func _init(training: TrainingPresentation, shop: ShopPresentation, buttons: NodeButtons, balances: BalanceRenderer, backdrops: NodeBackdrops) -> void:
	_training = training
	_shop = shop
	_buttons = buttons
	_balances = balances
	_backdrops = backdrops


func _draw_node_modal(
	canvas: CanvasItem,
	model_value: Variant,
	render_context: Dictionary = {}
) -> void:
	var model := model_value as Dictionary
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var modal_rect: Rect2 = model.get("modal_rect", MODAL_RECT)
	var layout_flags_value: Variant = model.get("layout_flags", {})
	var layout_flags: Dictionary = (
		layout_flags_value as Dictionary
		if layout_flags_value is Dictionary
		else {}
	)
	var training_hanji_chrome := (
		bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
		and _training._training_hanji_surface_texture != null
		and _training._training_ledger_frame_texture != null
	)
	var uses_training_c01: bool = (
		bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
		and _training._training_ui_art_catalog.is_ready()
	)
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_training._training_ui_c01_last_draw_receipt = {
			"bundle_ready": uses_training_c01,
			"card_chrome_draw_count": 0,
			"card_content_windows": [],
			"stage_panel_draw_count": 0,
			"stats_panel_draw_count": 0,
			"stats_content_window": Rect2(),
			"stats_highlight": {},
			"button_receipt": {},
			"transparent_margin_flat_backing": false,
			"card_count_policy": "repeat_for_actual_action_count",
			# 도장 무드(2026-09-21) 수령: 초점 후광·무대 안창·명판·제목 장식·꽃잎.
			"card_focus_halo_draw_count": 0,
			"stage_interior_draw_count": 0,
			"stage_plaque_drawn": false,
			"stage_plaque_rect": Rect2(),
			"title_ornament_receipt": {},
			"petal_draw_count": 0,
			"petal_reduced_lod": false,
		}
	var uses_shop_stacked := bool(layout_flags.get(LAYOUT_FLAG_SHOP_STACKED, false))
	if uses_shop_stacked:
		_shop._tower_shop_draw_debug_state = _shop._draw_shop_stacked_screen(
			canvas,
			model,
			render_context
		)
	elif uses_training_c01:
		# C01's retained fullscreen bitmap owns the opaque paper and outer frame.
		# Drawing a modal-sized plane here would erase that approved composition.
		pass
	elif training_hanji_chrome:
		# 피드백2 10항: 수련장은 캐릭터 정보창과 같은 한지 표면 + 족자 액자
		# 크롬을 쓴다. 채움은 액자 실루엣 안쪽에만 깔린다(GRT-057).
		canvas.draw_rect(modal_rect, Color("f2e6c6"), true)
		CharacterInfoOverlayTextureDrawer.draw_hanji_surface(
			canvas,
			modal_rect.grow(-3.0 * content_scale),
			0.62
		)
		CharacterInfoOverlayTextureDrawer.draw_ornate_ledger_frame(
			canvas,
			modal_rect,
			31.0 * content_scale,
			11.0 * content_scale
		)
	else:
		canvas.draw_rect(modal_rect, Color("f7e9c8"), true)
		canvas.draw_rect(modal_rect, CINNABAR_DARK, false, 5.0 * content_scale)
		canvas.draw_rect(modal_rect.grow(-13.0 * content_scale), GOLD, false, 2.0 * content_scale)
	var font := ThemeDB.fallback_font
	if not uses_shop_stacked:
		# 상단 띠(후행 패스)가 제목을 덮지 않도록 헤더 세 줄(제목·구분선·설명)을 함께 내린다(2026-09-14).
		var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
		var title_glyph_top := _screen_point(Vector2(126.0, 64.0), content_scale, content_offset).y - 30.0 * content_scale * 0.85
		var header_shift := maxf(0.0, reserved_bottom + 10.0 * content_scale - title_glyph_top) if reserved_bottom > 0.0 else 0.0
		var header_offset := content_offset + Vector2(0.0, header_shift)
		canvas.draw_string(
			font,
			_screen_point(Vector2(126.0, 64.0), content_scale, header_offset),
			str(model.get("title", "행로 정비")),
			HORIZONTAL_ALIGNMENT_CENTER,
			508.0 * content_scale,
			maxi(12, int(round(30.0 * content_scale))),
			INK
		)
		canvas.draw_line(
			_screen_point(Vector2(126.0, 78.0), content_scale, header_offset),
			_screen_point(Vector2(634.0, 78.0), content_scale, header_offset),
			GOLD,
			2.0 * content_scale
		)
		canvas.draw_string(
			font,
			_screen_point(Vector2(126.0, 100.0), content_scale, header_offset),
			str(model.get("description", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			508.0 * content_scale,
			maxi(10, int(round(16.0 * content_scale))),
			INK_SOFT
		)
		if uses_training_c01:
			# 도장 무드: 제목 양옆 구름 장식 + 설명 끝 낙관(C02 선택 비트맵, 부재 시 무동작).
			# 글리프 세로 중심은 기준선에서 글자 크기의 약 0.37 위다.
			var title_font_size := maxi(12, int(round(30.0 * content_scale)))
			var description_font_size := maxi(10, int(round(16.0 * content_scale)))
			_training._training_ui_c01_last_draw_receipt["title_ornament_receipt"] = (
				_training._draw_training_title_ornaments(
					canvas,
					font,
					str(model.get("title", "")),
					_screen_point(Vector2(380.0, 64.0), content_scale, header_offset)
						- Vector2(0.0, float(title_font_size) * 0.37),
					title_font_size,
					str(model.get("description", "")),
					_screen_point(Vector2(380.0, 100.0), content_scale, header_offset)
						- Vector2(0.0, float(description_font_size) * 0.37),
					description_font_size,
					content_scale
				)
			)
		# 공통 노드 셸(파계승 등)의 무혼·금화 잔액 행은 상단 띠가 같은 값을 상시 표시하므로
		# 그리지 않는다(사용자 결정 2026-09-13). build_balance_row_layout 계약은 포인터 씰용으로 유지.
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_training._draw_training_stage_layout(canvas, model, content_scale, render_context)
	var actions: Array = model.get("actions", [])
	var action_rects: Array = model.get("action_rects", [])
	var interaction_visuals: Array = model.get("interaction_visuals", [])
	var has_pointer_visuals := bool(model.get("has_pointer_visuals", false))
	var selected_index := int(model.get("selected_index", 0))
	var training_card_ordinal := 0
	var node_accent := GOLD
	if has_pointer_visuals:
		node_accent = _backdrops.build_node_modal_backdrop_model(
			str(model.get("node_kind", "common_shell")),
			Rect2(Vector2.ZERO, model.get("view_size", Vector2(760.0, 750.0)))
		).get("accent", GOLD)
	for index in range(actions.size()):
		if not (actions[index] is Dictionary):
			continue
		var row_rect := (
			action_rects[index] as Rect2
			if index < action_rects.size() and action_rects[index] is Rect2
			else _screen_rect(
				Rect2(126.0, 301.0 + float(index) * 43.0, 508.0, 38.0),
				content_scale,
				content_offset
			)
		)
		var action := actions[index] as Dictionary
		if uses_shop_stacked and str(action.get("id", "")) != "end_work":
			continue
		if (
			bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
			and str(action.get("id", "")) != "end_work"
		):
			training_card_ordinal += 1
			if uses_training_c01:
				# 도장 무드: 초점(키보드 선택·hover·누름) 카드 뒤에 실루엣 후광을 먼저
				# 깐다. 크롬 여백 바깥으로만 번지는 부드러운 발광이지 상자 테두리가 아니다
				# (UI-008). 크롬은 그 위에 그대로 얹힌다.
				var focus_visual: Dictionary = (
					interaction_visuals[index] as Dictionary
					if (
						has_pointer_visuals
						and index < interaction_visuals.size()
						and interaction_visuals[index] is Dictionary
					)
					else {}
				)
				var focus_strength := TrainingPresentation.resolve_training_card_focus_strength(
					index == selected_index,
					float(focus_visual.get("hover_blend", 0.0)),
					bool(focus_visual.get("pressed", false))
				)
				if _training._draw_training_card_focus_halo(
					canvas,
					row_rect,
					focus_strength,
					content_scale
				):
					_training._training_ui_c01_last_draw_receipt["card_focus_halo_draw_count"] = int(
						_training._training_ui_c01_last_draw_receipt.get("card_focus_halo_draw_count", 0)
					) + 1
				if _training._draw_training_ui_art_texture(
					canvas,
					TowerTrainingUiArtCatalog.ROLE_CARD_CHROME,
					row_rect
				):
					_training._training_ui_c01_last_draw_receipt["card_chrome_draw_count"] = int(
						_training._training_ui_c01_last_draw_receipt.get("card_chrome_draw_count", 0)
					) + 1
			else:
				_training._draw_training_card_ordinal(
					canvas,
					row_rect,
					training_card_ordinal,
					content_scale
				)
		var card_renderer: Object = render_context.get("card_renderer", null)
		var icon_renderer: Object = render_context.get("icon_renderer", null)
		var draws_card := (
			str(model.get("node_kind", "")) in [
				"shop",
				"training",
				"fallen_monk",
				"guardian_spring",
				"rest",
			]
			and str(action.get("id", "")) != "end_work"
			and card_renderer != null
			and card_renderer.has_method("draw_tower_node_card")
		)
		var action_visual_state := NodeVisualPolicy.build_tower_node_card_visual_state(
			str(model.get("node_kind", "")),
			bool(model.get("canonical_reward_card_spec", false)),
			interaction_visuals,
			index,
			has_pointer_visuals,
			node_accent
		)
		if uses_training_c01 and str(action.get("id", "")) != "end_work":
			action_visual_state["training_c01_chrome"] = true
			var card_content_windows := (
				TowerTrainingUiArtCatalog.get_card_content_windows(row_rect)
			)
			action_visual_state["training_c01_icon_content_rect"] = (
				card_content_windows.get("icon", Rect2())
			)
			action_visual_state["training_c01_cost_content_rect"] = (
				card_content_windows.get("cost", Rect2())
			)
			var content_window_receipts: Array = _training._training_ui_c01_last_draw_receipt.get(
				"card_content_windows",
				[]
			)
			content_window_receipts.append({
				"action_index": index,
				"card_rect": row_rect,
				"icon_rect": card_content_windows.get("icon", Rect2()),
				"cost_rect": card_content_windows.get("cost", Rect2()),
			})
			_training._training_ui_c01_last_draw_receipt["card_content_windows"] = (
				content_window_receipts
			)
		if draws_card:
			var uses_canonical_reward_card_spec := bool(
				model.get("canonical_reward_card_spec", false)
			)
			if has_pointer_visuals or uses_canonical_reward_card_spec or uses_training_c01:
				card_renderer.call(
					"draw_tower_node_card",
					canvas,
					action,
					row_rect,
					index == selected_index,
					icon_renderer,
					index,
					render_context.get("active_item_hud_visuals", null),
					action_visual_state
				)
			else:
				card_renderer.call(
					"draw_tower_node_card",
					canvas,
					action,
					row_rect,
					index == selected_index,
					icon_renderer,
					index,
					render_context.get("active_item_hud_visuals", null)
				)
		elif (
			uses_training_c01
			and str(action.get("id", "")) == "end_work"
			and card_renderer != null
			and card_renderer.has_method("draw_hwangyeok_unified_button")
		):
			var button_receipt_value: Variant = card_renderer.call(
				"draw_hwangyeok_unified_button",
				canvas,
				row_rect,
				str(action.get("label", "")),
				bool(action.get("enabled", true)),
				true,
				"",
				float(action_visual_state.get("hover_blend", 0.0)) > 0.0,
				bool(action_visual_state.get("pressed", false)),
				false
			)
			var button_receipt: Dictionary = (
				button_receipt_value as Dictionary
				if button_receipt_value is Dictionary
				else {}
			)
			_training._training_ui_c01_last_draw_receipt["button_receipt"] = button_receipt
		else:
			if not row_rect.has_area():
				continue
			_buttons._draw_modal_action_row(
				canvas,
				row_rect,
				action,
				index == selected_index,
				content_scale,
				action_visual_state,
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			if uses_shop_stacked:
				_shop._tower_shop_draw_debug_state["draw_ops"] = int(
					_shop._tower_shop_draw_debug_state.get("draw_ops", 0)
				) + int(_buttons._last_node_modal_button_draw_receipts.back().get("draw_ops", 0))
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_training._draw_training_stats_panel(canvas, model, render_context)
	if bool(layout_flags.get(LAYOUT_FLAG_PAGE_CONTROLS, false)):
		_draw_node_modal_page_controls(
			canvas, model, node_accent, content_scale,
			bool(render_context.get("node_modal_static_hud_lod", false))
		)
	var status_baseline: Vector2 = model.get(
		"status_baseline",
		_screen_point(Vector2(126.0, 680.0), content_scale, content_offset)
	)
	var status_text := str(model.get("status_text", ""))
	var status_font_size := maxi(10, int(round(14.0 * content_scale)))
	var status_on_deck: bool = (
		uses_training_c01
		and bool(_training._training_ui_art_catalog.has_optional_texture(
			TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02
		))
	)
	if status_on_deck:
		# C02 도장 배경에서는 상태 문구 기준선이 어두운 마루 널 위에 놓인다(톤 v2 로
		# 더 어두워짐). 먹색 대신 한지색 글자 + 옅은 먹 외곽선으로 나무 위에서도 읽힌다.
		canvas.draw_string_outline(
			font,
			status_baseline,
			status_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			508.0 * content_scale,
			status_font_size,
			maxi(2, int(round(4.0 * content_scale))),
			Color(0.08, 0.05, 0.03, 0.80)
		)
	canvas.draw_string(
		font,
		status_baseline,
		status_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		status_font_size,
		Color(0.96, 0.90, 0.74, 1.0) if status_on_deck else INK_SOFT
	)
	if uses_training_c01:
		_training._training_ui_c01_last_draw_receipt["status_text_style"] = (
			"deck_paper_outlined" if status_on_deck else "ink"
		)
		# 도장 무드: 홍매화 꽃잎 드리프트는 맨 위 층. 표현 시계는 벽시계이며 씰은
		# render_context 로 고정 시각을 넣는다. 게임플레이 RNG 는 소비하지 않는다.
		var petal_time_value: Variant = render_context.get("training_petal_time_sec", null)
		var petal_time_sec := (
			float(petal_time_value)
			if petal_time_value is float or petal_time_value is int
			else float(Time.get_ticks_msec()) * 0.001
		)
		_training._draw_training_petal_drift(canvas, model, render_context, petal_time_sec)
	if uses_shop_stacked:
		_shop._tower_shop_draw_debug_state["draw_ops"] = int(
			_shop._tower_shop_draw_debug_state.get("draw_ops", 0)
		) + 1
		_shop._tower_shop_draw_debug_state["within_ceiling"] = (
			int(_shop._tower_shop_draw_debug_state.get("draw_ops", 0))
			<= TOWER_SHOP_FRAME_DRAW_OP_CEILING
		)
		_shop._draw_shop_item_tooltip(canvas, model, render_context)


func _draw_node_modal_page_controls(
	canvas: CanvasItem,
	model: Dictionary,
	_node_accent: Color,
	content_scale: float,
	reduced_lod: bool = false
) -> void:
	var page_count := maxi(1, int(model.get("page_count", 1)))
	if page_count <= 1:
		return
	var visible_page := clampi(int(model.get("visible_page", 0)), 0, page_count - 1)
	var hovered_direction := int(model.get("hovered_page_direction", 0))
	var pressed_direction := int(model.get("pressed_page_direction", 0))
	var font := ThemeDB.fallback_font
	for spec in [
		{
			"direction": -1,
			"rect": model.get("page_previous_rect", Rect2()),
			"label": "‹",
			"enabled": visible_page > 0,
		},
		{
			"direction": 1,
			"rect": model.get("page_next_rect", Rect2()),
			"label": "›",
			"enabled": visible_page < page_count - 1,
		},
	]:
		var rect: Rect2 = spec.get("rect", Rect2())
		if not rect.has_area():
			continue
		var direction := int(spec.get("direction", 0))
		var enabled := bool(spec.get("enabled", false))
		var hovered := direction == hovered_direction
		var pressed := direction == pressed_direction
		var visual_rect := Rect2(
			Vector2(rect.get_center().x - 20.0 * content_scale, rect.position.y),
			Vector2(40.0 * content_scale, rect.size.y)
		)
		var receipt: Dictionary = _buttons._campfire_unified_button_drawer.draw_chrome(
			canvas, visual_rect, enabled, false, hovered, pressed, reduced_lod
		)
		receipt.merge({
			"surface": "page_control", "action_id": "page_previous" if direction < 0 else "page_next",
			"hit_rect": rect, "visual_rect": visual_rect, "enabled": enabled,
			"glyph": str(spec.get("label", "")), "glyph_rect": rect,
		})
		_buttons._last_node_modal_button_draw_receipts.append(receipt)
		# The 40px Vulkan sample retains a legible centered icon. Arrow controls
		# deliberately use the glyph rect, not the text button's 34px side insets.
		canvas.draw_string(
			font,
			rect.position + Vector2(0.0, rect.size.y * 0.73 + (2.0 if pressed and enabled else 0.0)),
			str(spec.get("label", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			maxi(12, int(round(24.0 * content_scale))),
			PAPER if enabled else Color(SEALED, 0.86)
		)
	var label_rect: Rect2 = model.get("page_label_rect", Rect2())
	if label_rect.has_area():
		canvas.draw_string(
			font,
			label_rect.position + Vector2(0.0, label_rect.size.y * 0.70),
			"%d / %d" % [visible_page + 1, page_count],
			HORIZONTAL_ALIGNMENT_CENTER,
			label_rect.size.x,
			maxi(10, int(round(14.0 * content_scale))),
			INK_SOFT
		)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)
