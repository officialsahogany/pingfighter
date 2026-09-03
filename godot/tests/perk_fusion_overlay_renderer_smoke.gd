extends SceneTree

const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")
const PerkFusionOverlayRenderer := preload("res://scripts/hud/perk_fusion_overlay_renderer.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const PerkFusionOutcomeRules := preload("res://scripts/characters/perk_fusion_outcome_rules.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const TowerRewardCardSpec := preload("res://scripts/tower_ascent/tower_reward_card_spec.gd")

var _failures: Array[String] = []


class MaterialCatalogProbe:
	extends RefCounted

	func level_one_description(perk_id: String) -> String:
		return "1성 %s 수치 11" % perk_id

	func current_description(perk_id: String) -> String:
		return "현재 %s 수치 22" % perk_id

	func max_description(perk_id: String) -> String:
		return "극성 %s 수치 99" % perk_id

	func get_perk_data(perk_id: String) -> Dictionary:
		return {
			"id": perk_id,
			"name": "Material %s" % perk_id,
			"current_level": 2,
			"max_level": 3,
			"descriptions": {
				1: level_one_description(perk_id),
				2: current_description(perk_id),
				3: max_description(perk_id),
			},
			"description": current_description(perk_id),
			"detail": "legacy compact detail",
			"rarity": "common",
			"icon_color": Color(0.30, 0.84, 0.74),
		}


class ProductionCardRendererProbe:
	extends RuntimePerkOverlayRenderer

	var remove_route := false
	var remove_material_max_summary := false
	var draw_calls := 0
	var actions: Array[Dictionary] = []
	var card_rects: Array[Rect2] = []
	var selected_states: Array[bool] = []
	var visual_states: Array[Dictionary] = []
	var draw_receipts: Array[Dictionary] = []

	func draw_tower_node_card(
		canvas: CanvasItem,
		action: Dictionary,
		rect: Rect2,
		selected: bool,
		icon_renderer: Object,
		paper_variant: int = 0,
		active_item_hud_visuals: Object = null,
		visual_state: Dictionary = {}
	) -> Dictionary:
		var painted_action := action.duplicate(true)
		if remove_material_max_summary:
			var payload_value: Variant = painted_action.get("payload", {})
			var payload: Dictionary = (
				(payload_value as Dictionary).duplicate(true)
				if payload_value is Dictionary
				else {}
			)
			var choice_value: Variant = payload.get("choice", {})
			var choice: Dictionary = (
				(choice_value as Dictionary).duplicate(true)
				if choice_value is Dictionary
				else {}
			)
			choice["description"] = ""
			payload["choice"] = choice
			painted_action["payload"] = payload
		draw_calls += 1
		actions.append(painted_action.duplicate(true))
		card_rects.append(rect)
		selected_states.append(selected)
		visual_states.append(visual_state.duplicate(true))
		if remove_route:
			return {}
		var receipt := super.draw_tower_node_card(
			canvas,
			painted_action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			active_item_hud_visuals,
			visual_state
		)
		draw_receipts.append(receipt.duplicate(true))
		return receipt


class OutcomeHoverRendererProbe:
	extends PerkFusionOverlayRenderer

	var remove_hover_route := false
	var outcome_title_calls: Array[Dictionary] = []
	var limited_lines: Array[String] = []

	func _draw_outcome_hover_feedback(
		canvas: CanvasItem,
		medallion_rect: Rect2,
		probability_rect: Rect2,
		display_name: String,
		tooltip_text: String,
		accent: Color,
		lod_contract: Dictionary
	) -> Dictionary:
		if remove_hover_route:
			return {"removed_hover_route": true}
		return super._draw_outcome_hover_feedback(
			canvas,
			medallion_rect,
			probability_rect,
			display_name,
			tooltip_text,
			accent,
			lod_contract
		)

	func _outcome_title(outcome: String, byproduct_count: int = 0) -> String:
		var title := super._outcome_title(outcome, byproduct_count)
		outcome_title_calls.append({
			"outcome": outcome,
			"byproduct_count": byproduct_count,
			"title": title,
		})
		return title

	func _limit_line(text: String, max_chars: int) -> String:
		var visible_line := super._limit_line(text, max_chars)
		limited_lines.append(visible_line)
		return visible_line


class K4PointerRendererProbe:
	extends PerkFusionOverlayRenderer

	var remove_premium_button_route := false

	func _paint_premium_button(
		canvas: CanvasItem,
		rect: Rect2,
		label: String,
		enabled: bool,
		primary: bool,
		card_renderer: Object,
		hovered: bool,
		pressed: bool,
		reduced_lod: bool
	) -> bool:
		if remove_premium_button_route:
			return false
		return super._paint_premium_button(
			canvas,
			rect,
			label,
			enabled,
			primary,
			card_renderer,
			hovered,
			pressed,
			reduced_lod
		)


class FusionRuntimeStateProbe:
	extends RefCounted

	var fusion_snapshot: Dictionary = {}

	func is_choice_active() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {}

	func is_perk_fusion_modal_active() -> bool:
		return true

	func get_perk_fusion_modal_snapshot() -> Dictionary:
		return fusion_snapshot.duplicate(true)


class MaterialDrawCanvas:
	extends Node2D

	var renderer: Object
	var painter: Object
	var runtime_state: Object
	var catalog: Object
	var snapshot: Dictionary = {}
	var view_size := Vector2(760.0, 750.0)

	func _draw() -> void:
		if renderer == null or painter == null or runtime_state == null:
			return
		painter.draw(self, runtime_state, catalog, view_size, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_layout_bounds_and_hit_testing()
	_verify_paged_layout_keeps_highlight_visible()
	_verify_renderer_contract()
	await _verify_canonical_material_card_draw_route()
	await _verify_pointer_and_button_visual_routes()
	await _verify_outcome_grade_hover_draw_route()

	if _failures.is_empty():
		print(
			"perk_fusion_k4_seal: reward_card_spec=1 canonical_painter=2 "
			+ "outer_route=1 self_painter=1 large_icons=2 nameplates=2 "
			+ "production_cap7_min_width=1 pointer_hits=7 dense_heading_clearance=1 compact_420=1 "
			+ "aa1_four_card_row_budget=1 aa1_text_rects_nonoverlap=1 aa1_corner_hits=4 "
			+ "pointer_hover_out=1 pointer_press=1 navigation_focus=1 "
			+ "premium_buttons=4 static_lod=visible removed_route_red=1"
		)
		print(
			"perk_fusion_k6_hover_seal: medallions=5 labels=5 tooltips=5 "
			+ "hover_border=0 internal_glow=5 hover_brightness=5 static_lod=visible "
			+ "copy_truncation=two_dots removed_hover_red=1"
		)
		print("feedback17_aa_seal: aa1=green aa2=green aa3=green aa4=ascension_receipt")
		print(
			"feedback16_q2_seal: localized_max_summary=2 polarity_source=max "
			+ "production_cap7_summaries=7 static_lod=visible removed_summary_red=1"
		)
		print("perk_fusion_overlay_renderer_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_layout_bounds_and_hit_testing() -> void:
	var helper := PerkFusionModalLayout.new()
	var snapshot := {
		"phase": "materials",
		"candidate_ids": ["alpha", "beta", "gamma", "delta", "epsilon", "zeta"],
		"highlight_index": 2,
	}
	for view_size in [Vector2(760.0, 750.0), Vector2(420.0, 560.0), Vector2(300.0, 420.0)]:
		var layout: Dictionary = helper.build_layout(snapshot, view_size)
		_expect(
			str(layout.get("candidate_card_spec", "")) == "tower_reward_card_spec",
			"material layout must identify the shared tower reward card spec"
		)
		_expect(
			is_equal_approx(
				float(layout.get("candidate_card_aspect", 0.0)),
				TowerRewardCardSpec.CANONICAL_ASPECT
			),
			"material layout must expose the canonical reward-card aspect"
		)
		var panel_rect: Rect2 = _rect(layout.get("panel_rect", Rect2()))
		_expect(_rect_inside(panel_rect, Rect2(Vector2.ZERO, view_size)), "panel should remain within the requested view")
		_expect(_rect_inside(_rect(layout.get("back_rect", Rect2())), panel_rect), "back button should remain inside the panel")
		_expect(_rect_inside(_rect(layout.get("confirm_rect", Rect2())), panel_rect), "confirm button should remain inside the panel")
		var rects: Array = _array(layout.get("candidate_rects", []))
		_expect(rects.size() == 6, "layout should preserve one rect slot per candidate")
		for index_value in _array(layout.get("visible_candidate_indices", [])):
			var index: int = int(index_value)
			var candidate_rect: Rect2 = _rect(rects[index])
			_expect(candidate_rect.size.x > 0.0 and candidate_rect.size.y > 0.0, "visible candidate rect should have positive size")
			_expect(
				is_equal_approx(
					candidate_rect.size.x / candidate_rect.size.y,
					TowerRewardCardSpec.CANONICAL_ASPECT
				),
				"visible material cards must use the canonical reward-card aspect"
			)
			_expect(_rect_inside(candidate_rect, panel_rect), "visible candidate rect should remain inside the panel")
			_expect(helper.get_candidate_index_at(snapshot, candidate_rect.get_center(), view_size) == index, "candidate center should hit its source index")
			_expect(helper.hit_test_candidate(snapshot, candidate_rect.get_center(), view_size) == index, "candidate hit-test alias should preserve the source index")
		_expect(helper.get_candidate_index_at(snapshot, Vector2(-10.0, -10.0), view_size) == -1, "outside point should miss every candidate")
		_expect(helper.get_action_at(snapshot, _rect(layout.get("back_rect", Rect2())).get_center(), view_size) == "back", "back button center should resolve the back action")
		_expect(helper.get_action_at(snapshot, _rect(layout.get("confirm_rect", Rect2())).get_center(), view_size) == "confirm", "confirm button center should resolve the confirm action")
	var production_cap_snapshot := {
		"phase": "materials",
		"candidate_ids": ["a", "b", "c", "d", "e", "f", "g"],
		"highlight_index": 6,
	}
	var production_cap_layout: Dictionary = helper.build_layout(
		production_cap_snapshot,
		Vector2(760.0, 750.0)
	)
	_expect(
		int(production_cap_layout.get("candidate_columns", 0)) == 3
		and int(production_cap_layout.get("candidate_rows", 0)) == 3
		and int(production_cap_layout.get("page_count", 0)) == 1
		and bool(production_cap_layout.get("dense_material_grid", false)),
		"the seven-slot production cap must remain a single pointer-accessible grid"
	)
	var production_panel := _rect(production_cap_layout.get("panel_rect", Rect2()))
	var production_grid := _rect(production_cap_layout.get("grid_rect", Rect2()))
	var production_back := _rect(production_cap_layout.get("back_rect", Rect2()))
	var production_confirm := _rect(production_cap_layout.get("confirm_rect", Rect2()))
	var production_rects: Array = _array(production_cap_layout.get("candidate_rects", []))
	for index_value in _array(production_cap_layout.get("visible_candidate_indices", [])):
		var candidate_index := int(index_value)
		var candidate_rect := _rect(production_rects[candidate_index])
		_expect(
			candidate_rect.size.x >= PerkFusionModalLayout.MIN_CARD_WIDTH
			and _rect_inside(candidate_rect, production_grid)
			and _rect_inside(candidate_rect, production_panel)
			and not candidate_rect.intersects(production_back)
			and not candidate_rect.intersects(production_confirm)
			and helper.get_candidate_index_at(
				production_cap_snapshot,
				candidate_rect.get_center(),
				Vector2(760.0, 750.0)
			) == candidate_index,
			"each seven-slot card must keep MIN width, containment, and pointer hit authority"
		)
		for other_index in range(candidate_index + 1, production_rects.size()):
			_expect(
				not candidate_rect.intersects(_rect(production_rects[other_index])),
				"seven-slot production material cards must not overlap"
			)
	_expect(
		production_grid.position.y
			>= production_panel.position.y + PerkFusionModalLayout.DENSE_MATERIAL_HEADER_MAX_HEIGHT
		and production_grid.end.y <= production_back.position.y
		and production_grid.end.y <= production_confirm.position.y
		and _rect_inside(production_back, production_panel)
		and _rect_inside(production_confirm, production_panel),
		"dense cards must remain between the heading band and full-size footer buttons"
	)
	var heading_probe := PerkFusionOverlayRenderer.new()
	var subtitle_fit: Dictionary = heading_probe._fit_text_layout(
		PerkFusionLocalization.text("materials_subtitle"),
		13,
		production_panel.size.x * 0.72,
		9
	)
	var subtitle_size: Vector2 = subtitle_fit.get("size", Vector2.ZERO) as Vector2
	var subtitle_center_y := production_panel.position.y + minf(
		PerkFusionOverlayRenderer.HEADING_SUBTITLE_CENTER_Y,
		production_panel.size.y
			* PerkFusionOverlayRenderer.HEADING_SUBTITLE_CENTER_Y_FRAC
	)
	_expect(
		subtitle_center_y + subtitle_size.y * 0.5 + 6.0
			<= production_grid.position.y,
		"dense first-row cards must leave a measured glyph-safe gap below the subtitle"
	)

	var compact_confirm_snapshot := {
		"phase": "confirm",
		"candidate_ids": ["a", "b", "c", "d", "e", "f", "g"],
		"selected_source_ids": ["a", "b"],
		"highlight_index": 0,
	}
	var compact_layout: Dictionary = helper.build_layout(
		compact_confirm_snapshot,
		Vector2(420.0, 560.0)
	)
	var compact_panel := _rect(compact_layout.get("panel_rect", Rect2()))
	var compact_grid := _rect(compact_layout.get("grid_rect", Rect2()))
	var compact_pairs: Array = _array(compact_layout.get("pair_rects", []))
	var compact_probability := _rect(compact_layout.get("probability_rect", Rect2()))
	_expect(
		compact_pairs.size() == 2
		and _rect_inside(_rect(compact_pairs[0]), compact_grid)
		and _rect_inside(_rect(compact_pairs[1]), compact_grid)
		and not _rect(compact_pairs[0]).intersects(_rect(compact_pairs[1]))
		and _rect_inside(compact_probability, compact_grid)
		and _rect_inside(_rect(compact_layout.get("back_rect", Rect2())), compact_panel)
		and _rect_inside(_rect(compact_layout.get("confirm_rect", Rect2())), compact_panel),
		"420x560 confirm layout must preserve K5 scroll, probability, and button containment"
	)


func _verify_paged_layout_keeps_highlight_visible() -> void:
	var helper := PerkFusionModalLayout.new()
	var candidate_ids: Array[String] = []
	for index in range(19):
		candidate_ids.append("candidate_%02d" % index)
	var snapshot := {
		"phase": "materials",
		"candidate_ids": candidate_ids,
		"highlight_index": 18,
	}
	var view_size := Vector2(760.0, 750.0)
	var layout: Dictionary = helper.build_layout(snapshot, view_size)
	var visible_indices: Array = _array(layout.get("visible_candidate_indices", []))
	_expect(visible_indices.has(18), "the page should always include the highlighted candidate")
	_expect(visible_indices.size() <= PerkFusionModalLayout.MAX_COLUMNS * PerkFusionModalLayout.MAX_ROWS, "visible row count should stay clamped")
	var rects: Array = _array(layout.get("candidate_rects", []))
	_expect(rects.size() == candidate_ids.size(), "paging should retain original candidate index alignment")
	_expect(helper.get_candidate_index_at(snapshot, _rect(rects[18]).get_center(), view_size) == 18, "paged hit test should return the original candidate index")


func _verify_renderer_contract() -> void:
	var renderer := PerkFusionOverlayRenderer.new()
	renderer.prewarm_assets()
	renderer.reset()
	renderer.draw(null, {}, null, Vector2.ZERO)
	_expect(renderer.has_method("draw"), "renderer should expose draw")
	_expect(renderer.has_method("prewarm_assets"), "renderer should expose prewarm_assets")
	_expect(renderer.has_method("reset"), "renderer should expose reset")

	var source: String = FileAccess.get_file_as_string("res://scripts/hud/perk_fusion_overlay_renderer.gd")
	_expect(source.find("func draw(") >= 0, "renderer should declare the integration draw API")
	_expect(source.find("canvas: CanvasItem") >= 0, "draw API should require a CanvasItem")
	_expect(source.find("fusion_snapshot: Dictionary") >= 0, "draw API should receive the fusion snapshot")
	_expect(source.find("icon_renderer: Object = null") >= 0, "draw API should keep the icon renderer optional")
	for phase_name in ["materials", "confirm", "animation", "reveal"]:
		_expect(source.find("\"%s\"" % phase_name) >= 0, "renderer should explicitly support the %s phase" % phase_name)
	_expect(source.find("PerkFusionLocalization") >= 0, "renderer should route visible copy through the fusion localization owner")
	var layout_source := FileAccess.get_file_as_string("res://scripts/characters/perk_fusion_modal_layout.gd")
	_expect(source.find("snapshot.get(\"highlighted_index\"") < 0 and layout_source.find("snapshot.get(\"highlighted_index\"") < 0, "overlay and layout should consume only canonical highlight_index")
	for ghost_lookup in [
		"snapshot.get(\"probabilities\"",
		"snapshot.get(\"outcome_probabilities\"",
		"snapshot.get(\"preview\"",
		"snapshot.get(\"duration\"",
		"snapshot.get(\"animation_duration\"",
		"snapshot.get(\"phase_time\"",
		"snapshot.get(\"progress\"",
		"snapshot.get(\"selected_sources\"",
		"snapshot.get(\"record\"",
		"snapshot.get(\"result\"",
		"snapshot.get(\"outcome\"",
		"snapshot.get(\"fusion_revision\"",
	]:
		_expect(source.find(ghost_lookup) < 0, "overlay should not probe ghost snapshot key: %s" % ghost_lookup)
	_expect(source.find("func _format_preview_value(") < 0, "unused preview formatter should be removed")
	_expect(source.find("func _byproduct_name(") < 0, "unused byproduct-name wrapper should be removed")
	var canonical_probabilities: Dictionary = renderer._get_probabilities({
		"outcome_preview": {"weights": {
			"success": 0.20,
			"side_effect": 0.10,
			"byproduct": 0.70,
			"byproduct_count_1": 0.40,
			"byproduct_count_2": 0.20,
			"byproduct_count_3": 0.10,
		}},
	})
	_expect(is_equal_approx(float(canonical_probabilities.get("success", 0.0)), 0.20), "overlay should read preservation probability from canonical outcome_preview.weights")
	_expect(is_equal_approx(float(canonical_probabilities.get("side_effect", 0.0)), 0.10), "overlay should read qi-deviation probability from canonical outcome_preview.weights")
	_expect(is_equal_approx(float(canonical_probabilities.get("byproduct_count_1", 0.0)), 0.40), "overlay should expose the one-art final probability")
	_expect(is_equal_approx(float(canonical_probabilities.get("byproduct_count_2", 0.0)), 0.20), "overlay should expose the two-art final probability")
	_expect(is_equal_approx(float(canonical_probabilities.get("byproduct_count_3", 0.0)), 0.10), "overlay should expose the three-art final probability")
	var shifted_probabilities: Dictionary = renderer._get_probabilities({
		"outcome_preview": {
			"weights": {
				"success": 20.0,
				"side_effect": 10.0,
				"byproduct": 70.0,
				"byproduct_count_1": 27.4,
				"byproduct_count_2": 28.4,
				"byproduct_count_3": 14.2,
			},
			"rare_slot_chance_percent_by_count": {1: 30.0, 2: 40.0, 3: 100.0},
		},
	})
	_expect(is_equal_approx(float(shifted_probabilities.get("byproduct_count_1", 0.0)), 27.4), "overlay must render the shifted count-1 weight without rebuilding 4:2:1")
	_expect(is_equal_approx(float(shifted_probabilities.get("byproduct_count_2", 0.0)), 28.4), "overlay must render the shifted count-2 weight without rebuilding 4:2:1")
	_expect(is_equal_approx(float(shifted_probabilities.get("byproduct_count_3", 0.0)), 14.2), "overlay must render the shifted count-3 weight without rebuilding 4:2:1")
	var rare_preview := {"rare_slot_chance_percent_by_count": {1: 30.0, 2: 40.0, 3: 100.0}}
	_expect(renderer._rare_slot_probability_label(rare_preview, 1).contains("30%"), "count-1 probability column must show its rare-slot chance")
	_expect(renderer._rare_slot_probability_label(rare_preview, 2).contains("40%"), "count-2 probability column must show its rare-slot chance")
	_expect(renderer._rare_slot_probability_label(rare_preview, 3).contains("100%"), "count-3 probability column must show its guaranteed rare slot")
	var fallback_probabilities: Dictionary = renderer._get_probabilities({})
	var authored_weights := PerkFusionOutcomeRules.build_final_outcome_weights(false)
	_expect(fallback_probabilities == authored_weights, "missing preview weights should fall back to the production outcome-rules owner")
	_expect(source.find("weights.get(\"success\", 20.0)") < 0, "overlay must not duplicate authored outcome constants in a renderer fallback")
	# 콜드부트 타임라인이 duration 권위(CB1) — 리터럴 대신 권위 파생 절반값으로
	# 같은 canonical-read 속성을 검사한다(duration 재조정에 중립).
	_expect(
		is_equal_approx(
			renderer._animation_progress({"animation_remaining": float(renderer.DEFAULT_ANIMATION_DURATION) * 0.5}),
			0.5
		),
		"overlay animation should read canonical animation_remaining"
	)
	_expect(renderer._selected_sources({"selected_source_ids": ["alpha", "beta"]}) == ["alpha", "beta"], "overlay should read canonical selected_source_ids")
	_expect(renderer._record({"committed_record": {"fusion_id": "fusion_0"}}).get("fusion_id", "") == "fusion_0", "overlay should read canonical committed_record")
	var localization_source := FileAccess.get_file_as_string("res://scripts/characters/perk_fusion_localization.gd")
	for korean_text in ["합일할 무공 선택", "합일 확인", "합일 중..", "주화입마 발생", "상승무공 발현", "결정 키를 눌러 계속"]:
		_expect(localization_source.find(korean_text) >= 0, "localization owner should keep Korean copy for: %s" % korean_text)
	_expect(source.find("get_perk_data") >= 0, "renderer should resolve candidate names through the perk catalog")
	_expect(source.find("icon_renderer.draw_icon") >= 0, "renderer should reuse the perk icon renderer when available")
	_expect(source.find("Image.get_image") < 0 and source.find(".get_image(") < 0, "draw path must not scan image pixels")
	_expect(source.find("create_from_image") < 0, "draw path must not create textures from images")
	var detail_lines: Array[String] = renderer._result_lines({
		"sources": ["alpha", "beta"],
		"option_penalties": {
			"alpha": {"power": {"original_value": 100.0, "adjusted_value": 80.0}},
		},
		"deleted_options": {"beta": ["shield"]},
		"byproducts": ["reverb", "limit_break"],
		"byproduct_payloads": {"limit_break": {"eligible_sources": ["alpha"]}},
	}, "side_effect", null)
	var detail_text := "\n".join(detail_lines)
	_expect(detail_text.contains("100") and detail_text.contains("80") and detail_text.contains("20"), "S4 reveal should show actual before/after and realized penalty percent")
	_expect(detail_text.contains(PerkFusionLocalization.option_label("power")) and detail_text.contains(PerkFusionLocalization.option_label("shield")), "S4 reveal should name changed and deleted options without leaking raw keys")
	_expect(detail_text.contains(PerkFusionLocalization.byproduct_name("reverb")), "S4 reveal should list concrete byproduct names")
	_expect(detail_text.contains(PerkFusionLocalization.byproduct_name("limit_break")) and detail_text.contains("alpha"), "S4 reveal should include the limit-break payload target")
	var sensor_preview := PerkFusionLocalization.option_preview("auto_dash_cooldown_sec", 15.0, "reverse")
	var shrapnel_preview := PerkFusionLocalization.option_preview("shard_count", 8, "forward")
	_expect(not sensor_preview.contains("auto_dash_cooldown_sec") and sensor_preview.contains(PerkFusionLocalization.option_label("auto_dash_cooldown_sec")), "S2 preview should localize the sensor cooldown label")
	_expect(sensor_preview.contains("15") and sensor_preview.contains("초"), "S2 preview should show the sensor cooldown unit")
	_expect(not shrapnel_preview.contains("shard_count") and shrapnel_preview.contains(PerkFusionLocalization.option_label("shard_count")), "S2 preview should localize the shrapnel count label")
	_expect(shrapnel_preview.contains("8") and shrapnel_preview.contains("개"), "S2 preview should show the shrapnel count unit")
	_expect(source.find("_draw_reveal(canvas, fusion_snapshot, catalog, layout, icon_renderer)") >= 0, "S4 reveal should receive the icon renderer for its result card")
	_expect(source.find("PerkFusionIconKey.build(") >= 0, "S4 reveal should render the revisioned material-composite result card")


func _verify_canonical_material_card_draw_route() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)

	var renderer := PerkFusionOverlayRenderer.new()
	var painter := ProductionCardRendererProbe.new()
	painter.remove_route = (
		OS.get_environment("FEEDBACK15_K4_REMOVED_CARD_RENDERER_ROUTE") == "1"
	)
	painter.remove_material_max_summary = (
		OS.get_environment("FEEDBACK16_Q2_REMOVED_MAX_SUMMARY") == "1"
	)
	var draw_canvas := MaterialDrawCanvas.new()
	draw_canvas.renderer = renderer
	draw_canvas.painter = painter
	var runtime_state := FusionRuntimeStateProbe.new()
	runtime_state.fusion_snapshot = {
		"phase": "materials",
		"candidate_ids": ["alpha", "beta"],
		"selected_source_ids": ["alpha"],
		"highlight_index": 1,
	}
	draw_canvas.runtime_state = runtime_state
	var material_catalog := MaterialCatalogProbe.new()
	draw_canvas.catalog = material_catalog
	draw_canvas.snapshot = runtime_state.fusion_snapshot.duplicate(true)
	painter.set("_perk_fusion_overlay_renderer", renderer)
	viewport.add_child(draw_canvas)
	for _attempt in range(4):
		draw_canvas.queue_redraw()
		await process_frame
		if int(renderer.get_last_material_card_draw_receipt().get("card_count", 0)) == 2:
			break

	var receipt := renderer.get_last_material_card_draw_receipt()
	_expect(
		str(receipt.get("layout_source", "")) == "tower_reward_card_spec",
		"material draw receipt must retain the shared reward-card layout owner"
	)
	_expect(
		int(receipt.get("card_count", 0)) == 2
		and int(receipt.get("canonical_card_count", 0)) == 2
		and int(receipt.get("fallback_card_count", -1)) == 0,
		"both fusion materials must traverse the canonical reward-card painter"
	)
	_expect(
		str(receipt.get("lod_mode", "")) == "static_hud_lod"
		and bool(receipt.get("reduced_lod_visible", false)),
		"48 FPS static LOD must keep both canonical material cards visible"
	)
	_expect(
		painter.draw_calls >= 2 and painter.actions.size() >= 2,
		"the outer production overlay must route two cards back through its own painter"
	)

	if painter.actions.size() >= 2:
		var action_start := painter.actions.size() - 2
		for offset in range(2):
			var action := painter.actions[action_start + offset]
			var payload_value: Variant = action.get("payload", {})
			var payload: Dictionary = payload_value if payload_value is Dictionary else {}
			var choice_value: Variant = payload.get("choice", {})
			var choice: Dictionary = choice_value if choice_value is Dictionary else {}
			_expect(
				str(action.get("id", "")).begins_with("perk_fusion:material:")
				and not str(choice.get("name", "")).is_empty()
				and int(choice.get("max_level", 0)) == 3
				and str(choice.get("level_text", "")) == PerkFusionLocalization.text("max_level"),
				"canonical material action must carry the nameplate name and max-polarity label"
			)
			var perk_id := str(choice.get("id", ""))
			var expected_max_description := material_catalog.max_description(perk_id)
			_expect(
				str(choice.get("description", "")) == expected_max_description
				and str(choice.get("description", ""))
					!= material_catalog.current_description(perk_id)
				and str(choice.get("description", ""))
					!= material_catalog.level_one_description(perk_id)
				and str(choice.get("detail", "")).is_empty()
				and bool(choice.get("hide_hover_detail", false)),
				"material cards must use localized descriptions[max_level], never current or Lv.1 copy"
			)

	if painter.card_rects.size() >= 2 and painter.visual_states.size() >= 2:
		var rect_start := painter.card_rects.size() - 2
		var visual_start := painter.visual_states.size() - 2
		for offset in range(2):
			var card_rect := painter.card_rects[rect_start + offset]
			var visual_state := painter.visual_states[visual_start + offset]
			_expect(
				is_equal_approx(
					card_rect.size.x / card_rect.size.y,
					TowerRewardCardSpec.CANONICAL_ASPECT
				),
				"production painter must receive canonical reward-card geometry"
			)
			_expect(
				bool(visual_state.get("canonical_reward_card_spec", false))
				and bool(visual_state.get("static_hud_lod", false)),
				"production painter must receive canonical and static-LOD visual state"
			)

	var card_receipts: Array = _array(receipt.get("cards", []))
	_expect(card_receipts.size() == 2, "material receipt must include one record per visible card")
	for card_value in card_receipts:
		var card_receipt: Dictionary = card_value if card_value is Dictionary else {}
		var card_rect: Rect2 = _rect(card_receipt.get("card_rect", Rect2()))
		var medallion_value: Variant = card_receipt.get("medallion_geometry", {})
		var medallion: Dictionary = medallion_value if medallion_value is Dictionary else {}
		var choice_value: Variant = card_receipt.get("choice", {})
		var choice: Dictionary = choice_value if choice_value is Dictionary else {}
		var perk_id := str(card_receipt.get("perk_id", ""))
		var description_rows: Array = _array(card_receipt.get("description_rows", []))
		_expect(
			bool(card_receipt.get("canonical_reward_card_spec", false))
			and bool(card_receipt.get("card_renderer_routed", false))
			and _is_large_medallion(card_rect, medallion),
			"each material must paint a canonical card with a large icon medallion"
		)
		_expect(
			str(choice.get("description", "")) == material_catalog.max_description(perk_id)
			and not description_rows.is_empty()
			and int(card_receipt.get("appended_description_row_count", 0)) > 0
			and not bool(card_receipt.get("description_hidden_by_budget", true)),
			"production painter receipt must contain visible max-polarity summary rows"
		)

	# AA1: exercise the reported four-material production path. The same layout
	# rects feed drawing and hit testing (GRT-022), while exact fitted glyph
	# bounds from the canonical painter prove the lower rows stay inside their
	# own cards (GRT-021).
	var four_candidate_ids := ["alpha", "beta", "gamma", "delta"]
	var four_snapshot := {
		"phase": "materials",
		"candidate_ids": four_candidate_ids,
		"selected_source_ids": [],
		"highlight_index": 0,
	}
	runtime_state.fusion_snapshot = four_snapshot
	draw_canvas.catalog = material_catalog
	await _draw_until_material_receipt(draw_canvas, renderer, 4)
	var four_receipt := renderer.get_last_material_card_draw_receipt()
	var four_cards: Array = _array(four_receipt.get("cards", []))
	_expect(
		int(four_receipt.get("card_count", 0)) == 4
		and int(four_receipt.get("canonical_card_count", 0)) == 4,
		"AA1 must paint all four reported materials through the production canonical painter"
	)
	var all_description_bounds: Array[Rect2] = []
	var four_layout := PerkFusionModalLayout.new().build_layout(
		four_snapshot,
		Vector2(760.0, 750.0)
	)
	for candidate_index in range(four_cards.size()):
		var four_card: Dictionary = four_cards[candidate_index]
		var four_card_rect := _rect(four_card.get("card_rect", Rect2()))
		_expect(
			four_card_rect.size.y >= 230.0,
			"AA1 four-card row budget must retain at least 230px per canonical card"
		)
		_expect(
			PerkFusionModalLayout.new().get_candidate_index_at(
				four_snapshot,
				four_card_rect.position + Vector2(3.0, 3.0),
				Vector2(760.0, 750.0)
			) == candidate_index,
			"AA1 card top-corner hit must resolve through the shared production layout"
		)
		for text_rect_value: Variant in _array(four_card.get("description_text_rects", [])):
			var text_rect := _rect(text_rect_value)
			_expect(
				text_rect.has_area() and four_card_rect.encloses(text_rect),
				"AA1 actual fitted description glyph bounds must stay inside their card"
			)
			for prior_rect: Rect2 in all_description_bounds:
				_expect(
					not text_rect.intersects(prior_rect),
					"AA1 actual description glyph bounds must not overlap across four cards"
				)
			all_description_bounds.append(text_rect)
	_expect(
		bool(four_layout.get("dense_material_grid", false))
		and all_description_bounds.size() >= 4,
		"AA1 four-material layout must select the expanded row budget and paint measured text"
	)

	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var live_catalog := RuntimePerkCatalog.new()
	var live_candidate_ids := ["sensor", "shrapnel_armor"]
	runtime_state.fusion_snapshot = {
		"phase": "materials",
		"candidate_ids": live_candidate_ids,
		"selected_source_ids": [],
		"highlight_index": 0,
	}
	draw_canvas.catalog = live_catalog
	await _draw_until_material_receipt(draw_canvas, renderer, 2)
	var live_receipt := renderer.get_last_material_card_draw_receipt()
	var live_cards: Array = _array(live_receipt.get("cards", []))
	_expect(
		int(live_receipt.get("canonical_card_count", 0)) == 2
		and str(live_receipt.get("lod_mode", "")) == "static_hud_lod",
		"localized RuntimePerkCatalog summaries must retain canonical cards in static LOD"
	)
	for candidate_index in range(live_candidate_ids.size()):
		var perk_id: String = live_candidate_ids[candidate_index]
		var perk_data: Dictionary = live_catalog.get_perk_data(perk_id)
		var max_level := int(perk_data.get("max_level", 1))
		var descriptions_value: Variant = perk_data.get("descriptions", {})
		var descriptions: Dictionary = (
			descriptions_value as Dictionary
			if descriptions_value is Dictionary
			else {}
		)
		var expected_max_description := str(descriptions.get(max_level, ""))
		var live_card := _card_receipt_at(live_cards, candidate_index)
		var choice_value: Variant = live_card.get("choice", {})
		var choice: Dictionary = choice_value if choice_value is Dictionary else {}
		_expect(
			str(choice.get("description", "")) == expected_max_description
			and not expected_max_description.is_empty()
			and int(choice.get("max_level", 0)) == max_level
			and str(choice.get("level_text", "")) == PerkFusionLocalization.text("max_level")
			and not _array(live_card.get("description_rows", [])).is_empty()
			and not bool(live_card.get("description_hidden_by_budget", true)),
			"production painter must consume localized RuntimePerkCatalog descriptions[max_level] for %s" % perk_id
		)
	LanguageSettings.set_test_locale_override("")

	draw_canvas.queue_free()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame


func _verify_pointer_and_button_visual_routes() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)

	var renderer := K4PointerRendererProbe.new()
	renderer.remove_premium_button_route = (
		OS.get_environment("FEEDBACK15_K4_REMOVED_PREMIUM_BUTTON_ROUTE") == "1"
	)
	var painter := ProductionCardRendererProbe.new()
	painter.set("_perk_fusion_overlay_renderer", renderer)
	var runtime_state := FusionRuntimeStateProbe.new()
	var draw_canvas := MaterialDrawCanvas.new()
	draw_canvas.renderer = renderer
	draw_canvas.painter = painter
	draw_canvas.runtime_state = runtime_state
	var material_catalog := MaterialCatalogProbe.new()
	draw_canvas.catalog = material_catalog
	viewport.add_child(draw_canvas)

	var dense_snapshot := {
		"phase": "materials",
		"candidate_ids": ["a", "b", "c", "d", "e", "f", "g"],
		"selected_source_ids": [],
		"highlight_index": 6,
		"navigation_focus_active": true,
		"pointer_visual_state": {},
	}
	runtime_state.fusion_snapshot = dense_snapshot
	await _draw_until_material_receipt(draw_canvas, renderer, 7)
	var dense_receipt := renderer.get_last_material_card_draw_receipt()
	_expect(
		int(dense_receipt.get("card_count", 0)) == 7
		and int(dense_receipt.get("canonical_card_count", 0)) == 7
		and int(dense_receipt.get("fallback_card_count", -1)) == 0
		and str(dense_receipt.get("lod_mode", "")) == "static_hud_lod"
		and bool(dense_receipt.get("reduced_lod_visible", false)),
		"actual Canvas must paint all seven production-cap materials canonically in static LOD"
	)
	for card_value: Variant in _array(dense_receipt.get("cards", [])):
		var dense_card: Dictionary = card_value if card_value is Dictionary else {}
		var perk_id := str(dense_card.get("perk_id", ""))
		var choice_value: Variant = dense_card.get("choice", {})
		var choice: Dictionary = choice_value if choice_value is Dictionary else {}
		_expect(
			_rect(dense_card.get("card_rect", Rect2())).size.x
				>= PerkFusionModalLayout.MIN_CARD_WIDTH,
			"actual Canvas must retain MIN_CARD_WIDTH for every production-cap material"
		)
		_expect(
			bool(dense_card.get("canonical_reward_card_spec", false))
			and str(dense_card.get("lod_mode", "")) == "static_hud_lod"
			and str(choice.get("description", "")) == material_catalog.max_description(perk_id)
			and str(choice.get("description", ""))
				!= material_catalog.current_description(perk_id)
			and str(choice.get("description", ""))
				!= material_catalog.level_one_description(perk_id)
			and str(choice.get("level_text", "")) == PerkFusionLocalization.text("max_level")
			and not _array(dense_card.get("description_rows", [])).is_empty()
			and int(dense_card.get("appended_description_row_count", 0)) > 0
			and not bool(dense_card.get("description_hidden_by_budget", true)),
			"every production-cap painter receipt must keep a visible max-polarity summary"
		)

	var snapshot := {
		"phase": "materials",
		"candidate_ids": ["alpha", "beta"],
		"selected_source_ids": ["alpha", "beta"],
		"highlight_index": 1,
		"navigation_focus_active": true,
		"pointer_visual_state": {
			"hover_candidate_index": -1,
			"pressed_candidate_index": -1,
			"hover_action": "",
			"pressed_action": "",
		},
	}
	runtime_state.fusion_snapshot = snapshot
	await _draw_until_material_receipt(draw_canvas, renderer, 2)
	var navigation_receipt := renderer.get_last_material_card_draw_receipt()
	var navigation_cards: Array = _array(navigation_receipt.get("cards", []))
	var navigation_target := _card_receipt_at(navigation_cards, 1)
	_expect(
		bool(navigation_receipt.get("navigation_focus_active", false))
		and bool(navigation_target.get("navigation_focused", false))
		and bool(navigation_target.get("focus_visible", false))
		and not bool(navigation_target.get("hovered", true)),
		"keyboard/gamepad highlight must remain visible without masquerading as pointer hover"
	)

	(snapshot["pointer_visual_state"] as Dictionary)["hover_candidate_index"] = 0
	(snapshot["pointer_visual_state"] as Dictionary)["pressed_candidate_index"] = 0
	snapshot["navigation_focus_active"] = false
	runtime_state.fusion_snapshot = snapshot
	await _draw_until_material_receipt(draw_canvas, renderer, 2)
	var pointer_receipt := renderer.get_last_material_card_draw_receipt()
	var pointer_cards: Array = _array(pointer_receipt.get("cards", []))
	var pointer_target := _card_receipt_at(pointer_cards, 0)
	var former_navigation_target := _card_receipt_at(pointer_cards, 1)
	_expect(
		bool(pointer_target.get("hovered", false))
		and bool(pointer_target.get("pressed", false))
		and bool(pointer_target.get("focus_visible", false))
		and not bool(former_navigation_target.get("focus_visible", true)),
		"pointer-down must paint hover plus press and suppress stale navigation focus"
	)

	(snapshot["pointer_visual_state"] as Dictionary)["hover_candidate_index"] = -1
	(snapshot["pointer_visual_state"] as Dictionary)["pressed_candidate_index"] = -1
	runtime_state.fusion_snapshot = snapshot
	await _draw_until_material_receipt(draw_canvas, renderer, 2)
	var cleared_cards: Array = _array(
		renderer.get_last_material_card_draw_receipt().get("cards", [])
	)
	_expect(
		not bool(_card_receipt_at(cleared_cards, 0).get("focus_visible", true))
		and not bool(_card_receipt_at(cleared_cards, 1).get("focus_visible", true)),
		"pointer hover-out must clear every material-card focus visual"
	)

	(snapshot["pointer_visual_state"] as Dictionary)["hover_action"] = "back"
	(snapshot["pointer_visual_state"] as Dictionary)["pressed_action"] = "back"
	runtime_state.fusion_snapshot = snapshot
	await _draw_until_material_receipt(draw_canvas, renderer, 2)
	var material_buttons: Array = _array(
		renderer.get_last_material_card_draw_receipt().get("button_receipts", [])
	)
	var material_back := _button_receipt_for(material_buttons, "back")
	var material_confirm := _button_receipt_for(material_buttons, "confirm")
	_expect(
		material_buttons.size() == 2
		and bool(material_back.get("enabled", false))
		and bool(material_back.get("hovered", false))
		and bool(material_back.get("pressed", false))
		and bool(material_back.get("premium_button_route", false))
		and bool(material_confirm.get("enabled", false))
		and bool(material_confirm.get("premium_button_route", false)),
		"materials Back and Confirm must use the premium route with real press state"
	)

	snapshot["phase"] = "confirm"
	(snapshot["pointer_visual_state"] as Dictionary)["hover_action"] = "confirm"
	(snapshot["pointer_visual_state"] as Dictionary)["pressed_action"] = "confirm"
	snapshot["source_previews"] = []
	snapshot["outcome_hover_index"] = -1
	runtime_state.fusion_snapshot = snapshot
	for _attempt in range(4):
		draw_canvas.queue_redraw()
		await process_frame
		if int(renderer.get_last_confirm_draw_receipt().get("premium_button_route_count", 0)) == 2:
			break
	var confirm_buttons: Array = _array(
		renderer.get_last_confirm_draw_receipt().get("button_receipts", [])
	)
	var reselect_button := _button_receipt_for(confirm_buttons, "back")
	var commit_button := _button_receipt_for(confirm_buttons, "confirm")
	_expect(
		confirm_buttons.size() == 2
		and bool(reselect_button.get("enabled", false))
		and bool(reselect_button.get("premium_button_route", false))
		and bool(commit_button.get("enabled", false))
		and bool(commit_button.get("hovered", false))
		and bool(commit_button.get("pressed", false))
		and bool(commit_button.get("premium_button_route", false)),
		"confirm Reselect and Commit must use the premium route with real press state"
	)
	_expect(
		str(renderer.get_last_confirm_draw_receipt().get("lod_mode", ""))
			== "static_hud_lod"
		and bool(renderer.get_last_confirm_draw_receipt().get(
			"reduced_lod_visible",
			false
		)),
		"static LOD must retain K4 card focus and premium button feedback"
	)
	viewport.size = Vector2i(420, 560)
	draw_canvas.view_size = Vector2(420.0, 560.0)
	draw_canvas.queue_redraw()
	await process_frame
	var compact_confirm_receipt := renderer.get_last_confirm_draw_receipt()
	_expect(
		int(compact_confirm_receipt.get("card_count", 0)) == 2
		and int(compact_confirm_receipt.get("clean_card_count", 0)) == 2
		and int(compact_confirm_receipt.get("premium_button_route_count", 0)) == 2,
		"actual 420x560 Canvas must preserve K5 clean scrolls and premium footer buttons"
	)
	for card_value: Variant in _array(compact_confirm_receipt.get("cards", [])):
		var confirm_card: Dictionary = card_value if card_value is Dictionary else {}
		var icon_rect := _rect(confirm_card.get("icon_rect", Rect2()))
		var content_center: Vector2 = confirm_card.get(
			"scroll_content_center",
			Vector2.INF
		) as Vector2
		_expect(
			icon_rect.has_area()
			and icon_rect.get_center().distance_to(content_center) <= 2.0,
			"AA2 confirm icon center must match the scroll content center within 2px"
		)
		var scroll_rect := _rect(confirm_card.get("card_rect", Rect2()))
		_expect(
			scroll_rect.has_area()
			and absf(content_center.x - scroll_rect.get_center().x)
				<= scroll_rect.size.x * 0.015,
			"scroll content center must sit at the parchment's visual center (measured 31/28px bands), not a stale asymmetric inset"
		)
		_expect(
			not bool(confirm_card.get("polarity_label_drawn", true))
			and int(confirm_card.get("painted_text_row_count", 0)) == 1,
			"AA2 confirm scroll must omit the bottom polarity label"
		)

	draw_canvas.renderer = null
	draw_canvas.painter = null
	draw_canvas.runtime_state = null
	draw_canvas.catalog = null
	draw_canvas.queue_free()
	viewport.queue_free()
	painter.set("_perk_fusion_overlay_renderer", null)
	Engine.max_fps = old_max_fps
	await process_frame


func _verify_outcome_grade_hover_draw_route() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var expected_names: Array[String] = [
		"주화입마",
		"평정",
		"작은 깨달음",
		"큰 깨달음",
		"득도",
	]
	var expected_tooltips: Array[String] = [
		"확률은 낮지만 합일 과정에서 흐름이 어긋나 영구적인 손상을 입을 수도 있습니다",
		"무난히 합일이 이루어졌으나 큰 깨달음이나 진전이 없어 상승무공을 깨우치지 못할수도 있습니다",
		"운기의 흐름을 깨우쳐 상승무공 1개를 체득합니다",
		"하늘의 이치를 깨달아 상승무공 2개를 체득합니다",
		"삼라만상의 이치를 통달하여 상승무공 3개를 체득합니다",
	]
	var expected_keys: Array[String] = [
		PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		PerkFusionOutcomeRules.OUTCOME_SUCCESS,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3,
	]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var renderer := OutcomeHoverRendererProbe.new()
	renderer.remove_hover_route = (
		OS.get_environment("FEEDBACK15_K6_REMOVED_OUTCOME_HOVER_ROUTE") == "1"
	)
	var outer_renderer := RuntimePerkOverlayRenderer.new()
	outer_renderer.set("_perk_fusion_overlay_renderer", renderer)
	var runtime_state := FusionRuntimeStateProbe.new()
	var snapshot := {
		"phase": "confirm",
		"candidate_ids": ["alpha", "beta"],
		"selected_source_ids": ["alpha", "beta"],
		"highlight_index": 0,
		"outcome_hover_index": -1,
		"source_previews": [],
		"outcome_preview": {
			"weights": {
				"side_effect": 10.0,
				"success": 20.0,
				"byproduct_count_1": 40.0,
				"byproduct_count_2": 20.0,
				"byproduct_count_3": 10.0,
			},
			"rare_slot_chance_percent_by_count": {1: 30.0, 2: 40.0, 3: 100.0},
		},
	}
	runtime_state.fusion_snapshot = snapshot
	var draw_canvas := MaterialDrawCanvas.new()
	draw_canvas.renderer = renderer
	draw_canvas.painter = outer_renderer
	draw_canvas.runtime_state = runtime_state
	draw_canvas.catalog = MaterialCatalogProbe.new()
	draw_canvas.view_size = Vector2(760.0, 750.0)
	viewport.add_child(draw_canvas)
	for hover_index in range(5):
		snapshot["outcome_hover_index"] = hover_index
		runtime_state.fusion_snapshot = snapshot
		for _attempt in range(4):
			draw_canvas.queue_redraw()
			await process_frame
			if int(renderer.get_last_outcome_hover_draw_receipt().get("hover_index", -1)) == hover_index:
				break
		var receipt := renderer.get_last_outcome_hover_draw_receipt()
		_expect(
			int(receipt.get("medallion_count", 0)) == 5
			and str(receipt.get("hit_rect_source", "")) == "perk_fusion_modal_layout",
			"outcome renderer must consume all five layout-owned medallion rects"
		)
		_expect(
			receipt.get("internal_probability_keys", []) == expected_keys,
			"outcome hover presentation must preserve all internal probability keys"
		)
		_expect(
			receipt.get("probability_values", []) == [10.0, 20.0, 40.0, 20.0, 10.0]
			and str((_array(receipt.get("rare_slot_labels", [])))[2]).contains("30%")
			and str((_array(receipt.get("rare_slot_labels", [])))[3]).contains("40%")
			and str((_array(receipt.get("rare_slot_labels", [])))[4]).contains("100%"),
			"outcome hover presentation must retain percentages and rare-slot annotations"
		)
		_expect(
			receipt.get("display_names", []) == expected_names,
			"five medallions must use the centralized result-grade display names"
		)
		_expect(
			bool(receipt.get("hover_brightness_visible", false))
			and not bool(receipt.get("hover_border_visible", true))
			and bool(receipt.get("hover_internal_glow_visible", false))
			and bool(receipt.get("tooltip_visible", false)),
			"hovered outcome %d must paint internal brightness and tooltip without a rectangular border" % hover_index
		)
		_expect(
			str(receipt.get("tooltip_text", "")) == expected_tooltips[hover_index]
			and " ".join(_array(receipt.get("tooltip_rows", []))) == expected_tooltips[hover_index],
			"hovered outcome %d must paint the exact localized tooltip" % hover_index
		)
		_expect(
			str(receipt.get("lod_mode", "")) == "static_hud_lod"
			and bool(receipt.get("reduced_lod_visible", false)),
			"static LOD must retain complete outcome hover feedback"
		)

	snapshot["outcome_hover_index"] = -1
	runtime_state.fusion_snapshot = snapshot
	draw_canvas.queue_redraw()
	await process_frame
	var cleared_receipt := renderer.get_last_outcome_hover_draw_receipt()
	_expect(
		int(cleared_receipt.get("hover_index", 99)) == -1
		and not bool(cleared_receipt.get("tooltip_visible", true))
		and not bool(cleared_receipt.get("hover_border_visible", true))
		and not bool(cleared_receipt.get("hover_internal_glow_visible", true)),
		"moving outside outcome medallions must clear tooltip and internal glow"
	)
	(snapshot["outcome_preview"] as Dictionary)["core_stabilize_armed"] = true
	snapshot["outcome_hover_index"] = 0
	runtime_state.fusion_snapshot = snapshot
	draw_canvas.queue_redraw()
	await process_frame
	var stable_receipt := renderer.get_last_outcome_hover_draw_receipt()
	var stable_names: Array = _array(stable_receipt.get("display_names", []))
	_expect(
		str(stable_names[0]) == PerkFusionLocalization.text("prob_core_stable")
		and str(stable_receipt.get("tooltip_text", ""))
			== PerkFusionLocalization.byproduct_detail("core_stabilize")
		and str(stable_receipt.get("tooltip_text", "")) != expected_tooltips[1]
		and (_array(stable_receipt.get("internal_probability_keys", [])))[0]
			== PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		"armed core lane must keep the established stabilization copy without changing its internal probability key"
	)
	_expect(
		renderer._outcome_title(PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT, 0) == expected_names[0]
		and renderer._outcome_title(PerkFusionOutcomeRules.OUTCOME_SUCCESS, 0) == expected_names[1]
		and renderer._outcome_title(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT, 1) == expected_names[2]
		and renderer._outcome_title(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT, 2) == expected_names[3]
		and renderer._outcome_title(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT, 3) == expected_names[4],
		"reveal title helper must derive renamed grades from the realized byproduct count"
	)
	renderer.outcome_title_calls.clear()
	renderer.limited_lines.clear()
	snapshot["phase"] = "reveal"
	var long_source_id := "alpha_with_an_intentionally_long_visible_name_that_requires_copy_truncation"
	snapshot["committed_record"] = {
		"outcome": PerkFusionOutcomeRules.OUTCOME_BYPRODUCT,
		"sources": ["alpha", "beta", long_source_id],
		"byproducts": ["small", "great", "enlightened"],
		"option_penalties": {
			long_source_id: {
				"power": {"original_value": 100.0, "adjusted_value": 80.0},
			},
		},
	}
	runtime_state.fusion_snapshot = snapshot
	draw_canvas.queue_redraw()
	await process_frame
	var reveal_call: Dictionary = (
		renderer.outcome_title_calls.back()
		if not renderer.outcome_title_calls.is_empty()
		else {}
	)
	_expect(
		str(reveal_call.get("outcome", "")) == PerkFusionOutcomeRules.OUTCOME_BYPRODUCT
		and int(reveal_call.get("byproduct_count", 0)) == 3
		and str(reveal_call.get("title", "")) == expected_names[4],
		"production reveal draw must derive 득도 from the realized byproduct count"
	)
	# 상승무공 경로는 사양상 말줄임 표면이 없다(설명=자동 줄바꿈 계약).
	# 두 점 말줄임 가시 레그는 _limit_line이 사는 표준 리빌 경로로 검증한다.
	renderer.limited_lines.clear()
	var standard_record: Dictionary = (snapshot["committed_record"] as Dictionary).duplicate(true)
	standard_record["outcome"] = PerkFusionOutcomeRules.OUTCOME_STABLE
	standard_record["byproducts"] = []
	snapshot["committed_record"] = standard_record
	runtime_state.fusion_snapshot = snapshot
	draw_canvas.queue_redraw()
	await process_frame
	var visible_two_dot_truncation := false
	for visible_line: String in renderer.limited_lines:
		if visible_line.ends_with("..") and not visible_line.ends_with("..."):
			visible_two_dot_truncation = true
			break
	_expect(
		visible_two_dot_truncation,
		"production reveal Canvas must truncate long visible result copy with exactly two dots"
	)
	var fitted_copy: Dictionary = renderer._fit_text_layout(
		"visible_copy_that_is_far_too_long_for_this_nameplate",
		20,
		42.0,
		20
	)
	var fitted_text := str(fitted_copy.get("text", ""))
	_expect(
		fitted_text.ends_with("..") and not fitted_text.ends_with("..."),
		"visible width-fitting paths must truncate copy with exactly two dots"
	)
	draw_canvas.renderer = null
	draw_canvas.painter = null
	draw_canvas.runtime_state = null
	draw_canvas.catalog = null
	draw_canvas.queue_free()
	viewport.queue_free()
	outer_renderer.set("_perk_fusion_overlay_renderer", null)
	outer_renderer = null
	renderer = null
	runtime_state = null
	LanguageSettings.set_test_locale_override("")
	Engine.max_fps = old_max_fps
	await process_frame


func _draw_until_material_receipt(
	draw_canvas: CanvasItem,
	renderer: Object,
	expected_count: int
) -> void:
	for _attempt in range(4):
		draw_canvas.queue_redraw()
		await process_frame
		if int(renderer.get_last_material_card_draw_receipt().get(
			"card_count",
			0
		)) == expected_count:
			return


func _card_receipt_at(receipts: Array, candidate_index: int) -> Dictionary:
	for receipt_value: Variant in receipts:
		if not receipt_value is Dictionary:
			continue
		var receipt: Dictionary = receipt_value
		if int(receipt.get("candidate_index", -1)) == candidate_index:
			return receipt
	return {}


func _button_receipt_for(receipts: Array, action: String) -> Dictionary:
	for receipt_value: Variant in receipts:
		if not receipt_value is Dictionary:
			continue
		var receipt: Dictionary = receipt_value
		if str(receipt.get("action", "")) == action:
			return receipt
	return {}


func _is_large_medallion(rect: Rect2, medallion: Dictionary) -> bool:
	var icon_size := float(medallion.get("icon_size", 0.0))
	var outer_diameter := 2.0 * (float(medallion.get("radius", 0.0)) + 5.0)
	return (
		rect.has_area()
		and icon_size >= rect.size.x * 0.30
		and outer_diameter >= rect.size.x * 0.35
	)


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	const EPSILON := 0.01
	return (
		inner.position.x >= outer.position.x - EPSILON
		and inner.position.y >= outer.position.y - EPSILON
		and inner.end.x <= outer.end.x + EPSILON
		and inner.end.y <= outer.end.y + EPSILON
	)


func _rect(value: Variant) -> Rect2:
	return value if value is Rect2 else Rect2()


func _array(value: Variant) -> Array:
	return value if value is Array else []


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
