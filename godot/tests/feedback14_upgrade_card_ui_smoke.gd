extends SceneTree

const LanguageSettings := preload(
	"res://scripts/core/language_settings.gd"
)
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerEventPresentationRenderer := preload(
	"res://scripts/tower_ascent/tower_event_presentation_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const THREE_LEVEL_PERK_ID := "dash_acceleration"

var _failures: Array[String] = []


class ProductionRendererProbe:
	extends RuntimePerkOverlayRenderer

	var remove_reward_draw_route := false
	var remove_taiji_pointer_draw_route := false
	var remove_current_owned_stamp_route := false
	var production_draw_calls := 0
	var production_node_draw_calls := 0
	var node_draw_receipts: Array[Dictionary] = []
	var node_visual_states: Array[Dictionary] = []
	var node_action_ids: Array[String] = []
	var premium_button_calls: Array[Dictionary] = []

	func draw_tower_reward_pick(
		canvas: CanvasItem,
		view_model: Dictionary,
		runtime_state: Object,
		catalog: Object,
		icon_renderer: Object,
		view_size: Vector2,
		snapshot: Dictionary,
		mouse_pos: Vector2
	) -> void:
		if remove_reward_draw_route:
			return
		production_draw_calls += 1
		super.draw_tower_reward_pick(
			canvas,
			view_model,
			runtime_state,
			catalog,
			icon_renderer,
			view_size,
			snapshot,
			mouse_pos
		)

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
		if remove_reward_draw_route:
			return {}
		var routed_visual_state := visual_state
		if (
			remove_taiji_pointer_draw_route
			and str(action.get("id", "")) in ["taiji_elder:source", "taiji_elder:target"]
		):
			routed_visual_state = visual_state.duplicate(true)
			routed_visual_state.erase("hover_blend")
			routed_visual_state.erase("pressed")
		production_node_draw_calls += 1
		node_action_ids.append(str(action.get("id", "")))
		node_visual_states.append(routed_visual_state.duplicate(true))
		var receipt := super.draw_tower_node_card(
			canvas,
			action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			active_item_hud_visuals,
			routed_visual_state
		)
		node_draw_receipts.append(receipt.duplicate(true))
		return receipt

	func _paint_tower_reward_current_owned_stamp(
		canvas: CanvasItem,
		card_rect: Rect2,
		border: Rect2
	) -> Dictionary:
		if remove_current_owned_stamp_route:
			return {
				"drawn": false,
				"source": "removed_test_route",
				"rect": Rect2(),
			}
		return super._paint_tower_reward_current_owned_stamp(
			canvas,
			card_rect,
			border
		)

	func _draw_tower_reward_modal_button(
		canvas: CanvasItem,
		rect: Rect2,
		label: String,
		enabled: bool,
		primary: bool,
		secondary: String = "",
		hovered: bool = false,
		pressed: bool = false,
		reduced_lod: bool = false
	) -> void:
		var routed_hovered := hovered
		var routed_pressed := pressed
		if remove_taiji_pointer_draw_route:
			routed_hovered = false
			routed_pressed = false
		premium_button_calls.append({
			"label": label,
			"enabled": enabled,
			"primary": primary,
			"hovered": routed_hovered,
			"pressed": routed_pressed,
			"reduced_lod": reduced_lod,
		})
		super._draw_tower_reward_modal_button(
			canvas,
			rect,
			label,
			enabled,
			primary,
			secondary,
			routed_hovered,
			routed_pressed,
			reduced_lod
		)


class ProductionNodeModalCanvas:
	extends Node2D

	var flow_renderer: Object = null
	var model: Dictionary = {}
	var render_context: Dictionary = {}

	func _draw() -> void:
		if flow_renderer == null or model.is_empty():
			return
		flow_renderer.call("_draw_node_modal", self, model, render_context)


class ProductionEventRendererProbe:
	extends TowerEventPresentationRenderer

	var remove_taiji_label_draw_route := false
	var taiji_label_draw_receipts: Array[Dictionary] = []

	func _draw_taiji_elder_card_label(
		canvas: CanvasItem,
		card_rect_value: Variant,
		label: String,
		content_scale: float
	) -> Dictionary:
		if remove_taiji_label_draw_route:
			return {}
		var receipt := super._draw_taiji_elder_card_label(
			canvas,
			card_rect_value,
			label,
			content_scale
		)
		if not receipt.is_empty():
			taiji_label_draw_receipts.append(receipt.duplicate(true))
		return receipt


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	var built := fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(built, "production reward-pick fixture must start")
	_verify_taiji_card_label_locale_coverage()
	if built:
		var renderer := ProductionRendererProbe.new()
		renderer.remove_reward_draw_route = (
			OS.get_environment("FEEDBACK14_UPGRADE_CARD_UI_REMOVED_ROUTE") == "1"
		)
		renderer.remove_taiji_pointer_draw_route = (
			OS.get_environment("FEEDBACK15_TAIJI_HOVER_REMOVED_ROUTE") == "1"
		)
		renderer.remove_current_owned_stamp_route = (
			OS.get_environment("FEEDBACK16_Q1_REMOVED_OWNED_STAMP_ROUTE") == "1"
		)
		renderer.prewarm_traditional_choice_assets()
		fixture.reward_state.set("_card_renderer", renderer)
		fixture.registry.instances["runtime_perk_overlay_renderer"] = renderer
		fixture.runtime_state.runtime_skill_levels[THREE_LEVEL_PERK_ID] = 2
		fixture.reward_state.set("_perk_slot_status_dirty", true)
		await _verify_upgrade_modal_production_route(fixture, renderer)
		await _verify_current_owned_stamp_cache_only_fallback(fixture, renderer)
		await _verify_taiji_and_fallen_monk_card_parity(fixture, renderer)
	fixture.dispose()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print(
			"feedback14_upgrade_card_ui_seal: off=2 on=3 max=1 "
			+ "transition=current/wreath/upgraded canonical=upgrade/taiji/fallen "
			+ "taiji_hover_press=cards/buttons taiji_labels=2x7 taiji_copy=two_dots "
			+ "static_lod=visible removed_route_red=3"
		)
		print(
			"feedback16_q1_seal: approved_owned_stamp=5 current_only=5 "
			+ "procedural_fallback=1 cache_only_draw=sealed "
			+ "static_lod=visible removed_stamp_red=5"
		)
		print("feedback14_upgrade_card_ui_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_upgrade_modal_production_route(
	fixture: Object,
	renderer: ProductionRendererProbe
) -> void:
	_expect(
		fixture.open_upgrade_via_production_input(THREE_LEVEL_PERK_ID),
		"production BattleSceneInputController must open the three-level upgrade modal"
	)
	var compare: Dictionary = fixture.get_modal()
	if compare.is_empty():
		return
	_verify_compare_mode(compare, renderer)

	_activate_action(fixture, "checkbox")
	var show_all: Dictionary = fixture.get_modal()
	_verify_show_all_mode(show_all, renderer)
	await _draw_and_verify_receipt(
		fixture,
		renderer,
		"show_all",
		3,
		3,
		1
	)

	_activate_action(fixture, "checkbox")
	compare = fixture.get_modal()
	_verify_compare_mode(compare, renderer)
	await _draw_and_verify_receipt(
		fixture,
		renderer,
		"compare",
		2,
		2,
		1
	)

	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	var success := _success_model(fixture)
	_expect(
		fixture.flow.upgrade_calls == 1
		and bool(success.get("active", false))
		and bool(success.get("cards_hidden", false)),
		"upgrade confirmation must commit once and replace the comparison list with the transition card"
	)
	_verify_success_stage(success, "ignition", "current", 2)
	var transition_rect: Rect2 = success.get("target_rect", Rect2())
	var success_layout: Dictionary = fixture.get_modal().get("layout", {})
	var card_band: Rect2 = success_layout.get("card_band_rect", Rect2())
	_expect(
		transition_rect.has_area()
		and is_equal_approx(transition_rect.get_center().x, card_band.get_center().x),
		"the V4 flame target must move from the old right preview to the centered current card"
	)
	var calls_before_retrigger: int = fixture.flow.upgrade_calls
	fixture.reward_state.call("_try_purchase_upgrade", Vector2(VIEW_SIZE))
	fixture.route_mouse_motion(confirm_center)
	_expect(
		fixture.flow.upgrade_calls == calls_before_retrigger
		and bool(_success_model(fixture).get("active", false)),
		"the active presentation must lock transactions while non-skip motion preserves it"
	)
	await _draw_and_verify_receipt(
		fixture,
		renderer,
		"transition_current",
		0,
		1,
		1
	)

	fixture.reward_state.update(0.31)
	success = _success_model(fixture)
	_verify_success_stage(success, "wreath", "current", 2)
	fixture.reward_state.update(0.56)
	success = _success_model(fixture)
	_verify_success_stage(success, "wreath", "current", 2)
	fixture.reward_state.update(0.02)
	success = _success_model(fixture)
	_verify_success_stage(success, "burst", "upgraded", 3)
	await _draw_and_verify_receipt(
		fixture,
		renderer,
		"transition_upgraded",
		0,
		1,
		1
	)

	fixture.route_key(KEY_SPACE)
	_expect(
		_success_model(fixture).is_empty()
		and fixture.flow.upgrade_calls == 1,
		"the existing key skip policy must finish presentation without retriggering"
	)
	var max_rank: Dictionary = fixture.get_modal()
	_verify_max_rank_mode(max_rank, renderer)
	_activate_action(fixture, "checkbox")
	max_rank = fixture.get_modal()
	_expect(
		not bool(max_rank.get("show_all_levels", true))
		and (max_rank.get("cards", []) as Array).size() == 1,
		"maximum rank must force one centered card even when the sticky show-all control is toggled"
	)
	_verify_max_rank_mode(max_rank, renderer)
	await _draw_and_verify_receipt(
		fixture,
		renderer,
		"max_rank",
		1,
		1,
		1
	)
	_expect(
		renderer.production_draw_calls >= 4,
		"UI-004 must reach the production reward renderer; removed-route fixture must turn this seal RED"
	)


func _verify_compare_mode(
	modal: Dictionary,
	renderer: ProductionRendererProbe
) -> void:
	var cards: Array = modal.get("cards", [])
	var layout: Dictionary = modal.get("layout", {})
	var rects: Array = layout.get("card_rects", [])
	_expect(
		not bool(modal.get("show_all_levels", true))
		and cards.size() == 2
		and rects.size() == 2
		and (layout.get("arrow_rect", Rect2()) as Rect2).has_area(),
		"checkbox OFF must preserve the current-to-next two-card comparison"
	)
	_expect(
		_count_current_cards(cards) == 1
		and int((cards[0] as Dictionary).get("base_level", 0)) == 2
		and int((cards[1] as Dictionary).get("base_level", 0)) == 3,
		"OFF comparison must identify the owned level without changing the next-level delta card"
	)
	_verify_large_medallions(rects, renderer, "upgrade comparison")


func _verify_show_all_mode(
	modal: Dictionary,
	renderer: ProductionRendererProbe
) -> void:
	var cards: Array = modal.get("cards", [])
	var layout: Dictionary = modal.get("layout", {})
	var rects: Array = layout.get("card_rects", [])
	var base_levels: Array[int] = []
	for card_value: Variant in cards:
		if card_value is Dictionary:
			base_levels.append(int((card_value as Dictionary).get("base_level", 0)))
	_expect(
		bool(modal.get("show_all_levels", false))
		and base_levels == [1, 2, 3]
		and int(layout.get("columns", 0)) == 3
		and int(layout.get("rows", 0)) == 1,
		"checkbox ON must project levels 1, 2, and 3 in one logical row"
	)
	_expect(
		rects.size() == 3
		and _rects_are_one_left_to_right_row(rects),
		"the three level cards must be equal, non-overlapping, and ordered left to right"
	)
	_expect(
		_count_current_cards(cards) == 1
		and bool((cards[1] as Dictionary).get("is_current_level", false)),
		"the owned middle level must retain exactly one current-level highlight"
	)
	_expect(
		str((cards[1] as Dictionary).get("previous_description", "")).length() > 0
		and str((cards[2] as Dictionary).get("previous_description", "")).length() > 0,
		"show-all cards must retain the existing value and increase-delta inputs"
	)
	for index in range(rects.size()):
		var rect := rects[index] as Rect2
		_expect(
			renderer.get_tower_reward_upgrade_card_index_at(
				rect.get_center(),
				Vector2(VIEW_SIZE),
				modal
			) == index,
			"show-all paint rect %d must remain its production hit authority" % index
		)
	_verify_large_medallions(rects, renderer, "upgrade show-all")


func _verify_success_stage(
	success: Dictionary,
	expected_cut: String,
	expected_stage: String,
	expected_base_level: int
) -> void:
	var display_card: Dictionary = success.get("display_card", {})
	_expect(
		bool(success.get("active", false))
		and bool(success.get("cards_hidden", false))
		and str(success.get("cut", "")) == expected_cut
		and str(success.get("display_stage", "")) == expected_stage
		and int(display_card.get("base_level", 0)) == expected_base_level,
		"success phase must be %s/%s on base level %d"
		% [expected_cut, expected_stage, expected_base_level]
	)


func _verify_max_rank_mode(
	modal: Dictionary,
	renderer: ProductionRendererProbe
) -> void:
	var cards: Array = modal.get("cards", [])
	var layout: Dictionary = modal.get("layout", {})
	var rects: Array = layout.get("card_rects", [])
	var band: Rect2 = layout.get("card_band_rect", Rect2())
	var confirm_rect: Rect2 = layout.get("confirm_button_rect", Rect2())
	_expect(
		not bool(modal.get("has_next_level", true))
		and cards.size() == 1
		and rects.size() == 1
		and _count_current_cards(cards) == 1,
		"max rank must expose only the owned card"
	)
	if rects.size() == 1:
		var card_rect := rects[0] as Rect2
		_expect(
			is_equal_approx(card_rect.get_center().x, band.get_center().x),
			"max-rank card must be centered instead of leaving an empty right card"
		)
		_verify_large_medallions(rects, renderer, "max-rank upgrade")
	_expect(
		confirm_rect.has_area()
		and renderer.get_tower_reward_upgrade_action_at(
			confirm_rect.get_center(),
			Vector2(VIEW_SIZE),
			modal
		) == "confirm"
		and not str(modal.get("max_rank_text", "")).is_empty(),
		"the disabled maximum-rank button must remain in the production action layout"
	)


func _draw_and_verify_receipt(
	fixture: Object,
	renderer: ProductionRendererProbe,
	expected_mode: String,
	expected_normal_cards: int,
	expected_shells: int,
	expected_current_highlights: int
) -> void:
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var receipt := renderer.get_last_tower_reward_upgrade_draw_receipt()
	_expect(
		str(receipt.get("mode", "")) == expected_mode
		and int(receipt.get("normal_card_count", -1)) == expected_normal_cards
		and int(receipt.get("card_shell_count", -1)) == expected_shells
		and int(receipt.get("current_highlight_count", -1)) == expected_current_highlights,
		"production draw receipt must seal %s card composition" % expected_mode
	)
	_expect(
		renderer.get_last_tower_reward_upgrade_lod_trace() == "reduced-visible"
		and renderer.get_last_tower_reward_upgrade_lod_reason() == "fps_cap",
		"static HUD LOD must keep the complete card composition visible"
	)
	var stamp_rects: Array = receipt.get("current_owned_stamp_rects", []) as Array
	var stamp_paints: Array = receipt.get("current_owned_stamp_paints", []) as Array
	_expect(
		int(receipt.get("current_owned_stamp_expected_count", -1))
			== expected_current_highlights
		and int(receipt.get("current_owned_stamp_draw_count", -1))
			== expected_current_highlights
		and int(receipt.get("current_owned_stamp_approved_draw_count", -1))
			== expected_current_highlights
		and int(receipt.get("current_owned_stamp_fallback_draw_count", -1)) == 0
		and str(receipt.get("current_owned_stamp_source", ""))
			== "approved_imagegen_v1"
		and stamp_rects.size() == expected_current_highlights
		and stamp_paints.size() == expected_current_highlights
		and bool(receipt.get("current_owned_stamp_asset_ready", false))
		and bool(receipt.get("reduced_lod", false))
		and bool(receipt.get("current_owned_stamp_reduced_lod_visible", false))
		and str(receipt.get("current_owned_stamp_asset_path", ""))
			== RuntimePerkOverlayRenderer.TOWER_REWARD_CURRENT_OWNED_STAMP_PATH
		and receipt.get("current_owned_stamp_source_size", Vector2i.ZERO)
			== RuntimePerkOverlayRenderer.TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE
		and receipt.get("current_owned_stamp_expected_source_size", Vector2i.ZERO)
			== RuntimePerkOverlayRenderer.TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE,
		"production paint receipt must seal one approved current-owned stamp "
		+ "through reduced LOD for %s" % expected_mode
	)
	for paint_value in stamp_paints:
		var paint: Dictionary = paint_value if paint_value is Dictionary else {}
		var stamp_rect: Rect2 = paint.get("rect", Rect2())
		var card_rect: Rect2 = paint.get("card_rect", Rect2())
		var border_rect: Rect2 = paint.get("border_rect", Rect2())
		_expect(
			bool(paint.get("drawn", false))
			and str(paint.get("source", "")) == "approved_imagegen_v1"
			and bool(paint.get("contained", false))
			and stamp_rect.has_area()
			and is_equal_approx(stamp_rect.size.x, stamp_rect.size.y)
			and stamp_rect.size.x >= 26.0
			and stamp_rect.size.x <= 36.0
			and card_rect.grow(0.01).encloses(stamp_rect)
			and border_rect.grow(0.01).encloses(stamp_rect),
			"approved current-owned painter must report its exact contained square "
			+ "for %s" % expected_mode
		)
	var modal: Dictionary = fixture.get_modal()
	if bool(modal.get("approved_chrome_promoted", false)) and expected_mode in [
		"compare",
		"show_all",
		"max_rank",
		"transition_current",
		"transition_upgraded",
	]:
		_expect(
			bool(receipt.get("baked_card_band_covered", false)),
			"approved chrome %s must cover its baked two-card band before dynamic composition"
			% expected_mode
		)


func _verify_current_owned_stamp_cache_only_fallback(
	fixture: Object,
	renderer: ProductionRendererProbe
) -> void:
	var restore_removed_route := renderer.remove_current_owned_stamp_route
	renderer.remove_current_owned_stamp_route = false
	_expect(
		ProjectResourceLoader.get_cached_texture(
			RuntimePerkOverlayRenderer.TOWER_REWARD_CURRENT_OWNED_STAMP_PATH
		) != null,
		"cache-only fallback proof requires the approved stamp to remain available "
		+ "in the shared prewarm cache"
	)
	renderer.set("_tower_reward_current_owned_stamp_texture", null)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var receipt := renderer.get_last_tower_reward_upgrade_draw_receipt()
	var stamp_paints: Array = receipt.get("current_owned_stamp_paints", []) as Array
	var paint: Dictionary = (
		stamp_paints[0] as Dictionary
		if stamp_paints.size() == 1 and stamp_paints[0] is Dictionary
		else {}
	)
	_expect(
		int(receipt.get("current_owned_stamp_expected_count", -1)) == 1
		and int(receipt.get("current_owned_stamp_draw_count", -1)) == 1
		and int(receipt.get("current_owned_stamp_approved_draw_count", -1)) == 0
		and int(receipt.get("current_owned_stamp_fallback_draw_count", -1)) == 1
		and str(receipt.get("current_owned_stamp_source", ""))
			== "procedural_fallback"
		and not bool(receipt.get("current_owned_stamp_asset_ready", true))
		and receipt.get("current_owned_stamp_source_size", Vector2i.ONE)
			== Vector2i.ZERO
		and bool(receipt.get("current_owned_stamp_reduced_lod_visible", false))
		and stamp_paints.size() == 1
		and bool(paint.get("drawn", false))
		and bool(paint.get("contained", false)),
		"an empty renderer-local stamp cache must use the procedural current-owned "
		+ "fallback without loading the shared cached texture during draw"
	)
	renderer.remove_current_owned_stamp_route = restore_removed_route
	renderer.prewarm_traditional_choice_assets()


func _verify_taiji_and_fallen_monk_card_parity(
	fixture: Object,
	renderer: ProductionRendererProbe
) -> void:
	var catalog: Object = fixture.catalog
	var source_choice: Dictionary = catalog.get_perk_data(THREE_LEVEL_PERK_ID)
	source_choice["id"] = THREE_LEVEL_PERK_ID
	source_choice["current_level"] = 1
	source_choice["next_level"] = 2
	var target_choice: Dictionary = catalog.get_perk_data("megingjord")
	target_choice["id"] = "megingjord"
	target_choice["current_level"] = 0
	target_choice["next_level"] = 1

	var monk_actions: Array[Dictionary] = [
		_node_card_action("fallen_monk:acquire:source", source_choice),
		_node_card_action("fallen_monk:acquire:target", target_choice),
	]
	var monk := TowerAscentNodeModalState.new()
	monk.open("feedback14-fallen-card-parity", "fallen_monk", {"muhon": 20}, monk_actions)
	var monk_model := monk.build_view_model()
	var monk_rects: Array = monk_model.get("action_rects", [])
	_expect(
		bool(monk_model.get("canonical_reward_card_spec", false))
		and monk_rects.size() >= 2
		and (monk_rects[0] as Rect2).size.is_equal_approx(
			TowerRewardCardSpec.NODE_CARD_SIZE
		),
		"Fallen Monk production state must request canonical reward cards"
	)

	var taiji_actions: Array[Dictionary] = [
		{"id": "taiji_elder:accept", "label": "yes", "enabled": true},
		{"id": "taiji_elder:decline", "label": "no", "enabled": true},
	]
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var taiji := TowerAscentNodeModalState.new()
	taiji.open("feedback15-taiji-pointer-parity", "taiji_elder", {}, taiji_actions)
	taiji.configure_taiji_elder_presentation({
		"source_card": source_choice,
		"target_card": target_choice,
		"dialogue_lines": [],
		"question": "exchange?",
	})
	taiji.advance_taiji_elder_dialogue()
	var taiji_full_model := taiji.build_view_model()
	var taiji_model: Dictionary = taiji_full_model.get("taiji_elder_presentation", {})
	var source_rect: Rect2 = taiji_model.get("source_card_rect", Rect2())
	var target_rect: Rect2 = taiji_model.get("target_card_rect", Rect2())
	_expect(
		str(taiji_model.get("source_card_label", "")) == "나의 무공"
		and str(taiji_model.get("target_card_label", "")) == "현노학 대사의 무공",
		"Taiji production presentation must carry both exact Korean card labels"
	)
	_expect(
		bool(taiji_model.get("canonical_reward_card_spec", false))
		and source_rect.has_area()
		and source_rect.size.is_equal_approx(target_rect.size)
		and source_rect.size.is_equal_approx(TowerRewardCardSpec.NODE_CARD_SIZE)
		and is_equal_approx(source_rect.position.y, target_rect.position.y)
		and not source_rect.intersects(target_rect),
		"Taiji production presentation must expose a matched horizontal canonical-card pair"
	)
	_expect(
		(taiji_model.get("pointer_visuals", {}) as Dictionary).is_empty()
		and not bool(taiji_model.get("has_pointer_visuals", true)),
		"idle Taiji state must preserve the no-allocation pointer-visual fast path"
	)

	var first_rect := monk_rects[0] as Rect2 if monk_rects.size() > 0 else Rect2()
	monk.set_clock_msec_for_tests(1000)
	monk.update_hover_at_position(first_rect.get_center())
	monk.begin_pointer_press(first_rect.get_center())
	monk.set_clock_msec_for_tests(1200)
	monk_model = monk.build_view_model()
	var flow_renderer := TowerAscentFlowRenderer.new()
	var event_renderer := ProductionEventRendererProbe.new(flow_renderer._node_buttons)
	flow_renderer._event_presentation = event_renderer
	event_renderer.remove_taiji_label_draw_route = (
		OS.get_environment("FEEDBACK15_TAIJI_LABEL_REMOVED_ROUTE") == "1"
	)
	var draw_canvas := ProductionNodeModalCanvas.new()
	draw_canvas.flow_renderer = flow_renderer
	draw_canvas.render_context = {
		"card_renderer": renderer,
		"icon_renderer": null,
		"node_modal_static_hud_lod": true,
	}
	fixture.owner.get_parent().add_child(draw_canvas)
	var receipt_start := renderer.node_draw_receipts.size()
	draw_canvas.model = monk_model
	draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	var monk_receipts := renderer.node_draw_receipts.slice(receipt_start)
	var monk_visuals := renderer.node_visual_states.slice(receipt_start)
	_expect(
		monk_receipts.size() == 2,
		"the production Fallen Monk modal renderer must route both actions through the reward-card owner"
	)
	for index in range(monk_receipts.size()):
		var draw_receipt := monk_receipts[index] as Dictionary
		var medallion: Dictionary = draw_receipt.get("medallion_geometry", {})
		_expect(
			bool(draw_receipt.get("canonical_reward_card_spec", false))
			and _is_large_medallion(monk_rects[index] as Rect2, medallion),
			"Fallen Monk production flow must paint canonical reward cards with large medallions"
		)
	_expect(
		monk_visuals.size() >= 1
		and bool((monk_visuals[0] as Dictionary).get("pressed", false))
		and float((monk_visuals[0] as Dictionary).get("hover_blend", 0.0)) > 0.0,
		"Fallen Monk production interaction visuals must carry hover and press into the renderer"
	)

	taiji.set_clock_msec_for_tests(2000)
	taiji.update_hover_at_position(source_rect.get_center())
	taiji.set_clock_msec_for_tests(2120)
	_expect(
		taiji.begin_pointer_press(source_rect.get_center()),
		"Taiji source-card press must be consumed as a visual-only surface"
	)
	taiji_full_model = taiji.build_view_model()
	receipt_start = renderer.node_draw_receipts.size()
	var action_id_start := renderer.node_action_ids.size()
	var button_start := renderer.premium_button_calls.size()
	var label_receipt_start := event_renderer.taiji_label_draw_receipts.size()
	draw_canvas.model = taiji_full_model
	draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	var taiji_receipts := renderer.node_draw_receipts.slice(receipt_start)
	var taiji_action_ids := renderer.node_action_ids.slice(action_id_start)
	var taiji_visuals := renderer.node_visual_states.slice(receipt_start)
	var label_receipts := event_renderer.taiji_label_draw_receipts.slice(
		label_receipt_start
	)
	var source_draw_visual := _find_node_visual(
		taiji_action_ids,
		taiji_visuals,
		"taiji_elder:source"
	)
	var target_draw_visual := _find_node_visual(
		taiji_action_ids,
		taiji_visuals,
		"taiji_elder:target"
	)
	_expect(
		taiji_receipts.size() == 2,
		"the production Taiji presentation renderer must route both exchange cards through the reward-card owner"
	)
	_expect(
		label_receipts.size() == 2,
		"the production Taiji Canvas route must draw exactly two upper card labels"
	)
	_verify_taiji_label_receipt(
		_find_taiji_label_receipt(label_receipts, "나의 무공"),
		"나의 무공",
		source_rect
	)
	_verify_taiji_label_receipt(
		_find_taiji_label_receipt(label_receipts, "현노학 대사의 무공"),
		"현노학 대사의 무공",
		target_rect
	)
	var taiji_rects: Array[Rect2] = [source_rect, target_rect]
	for index in range(taiji_receipts.size()):
		var draw_receipt := taiji_receipts[index] as Dictionary
		_expect(
			bool(draw_receipt.get("canonical_reward_card_spec", false))
			and _is_large_medallion(
				taiji_rects[index],
				draw_receipt.get("medallion_geometry", {})
			),
			"Taiji production flow must paint canonical reward cards with large medallions"
		)
	_expect(
		float(source_draw_visual.get("hover_blend", 0.0)) >= 0.99
		and bool(source_draw_visual.get("pressed", false))
		and float(target_draw_visual.get("other_dim_amount", 0.0)) > 0.0,
		"Taiji source-card hover and press must reach the canonical reward-card renderer"
	)
	_expect(
		_all_button_calls_reduced(renderer.premium_button_calls.slice(button_start)),
		"Taiji premium buttons must preserve their complete static-LOD composition"
	)
	_expect(
		taiji.release_pointer_at_position(source_rect.get_center()).is_empty(),
		"Taiji source-card release must return no action"
	)

	taiji.set_clock_msec_for_tests(2200)
	taiji.update_hover_at_position(target_rect.get_center())
	taiji.set_clock_msec_for_tests(2320)
	taiji.begin_pointer_press(target_rect.get_center())
	taiji_full_model = taiji.build_view_model()
	action_id_start = renderer.node_action_ids.size()
	receipt_start = renderer.node_visual_states.size()
	draw_canvas.model = taiji_full_model
	draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	target_draw_visual = _find_node_visual(
		renderer.node_action_ids.slice(action_id_start),
		renderer.node_visual_states.slice(receipt_start),
		"taiji_elder:target"
	)
	_expect(
		float(target_draw_visual.get("hover_blend", 0.0)) >= 0.99
		and bool(target_draw_visual.get("pressed", false)),
		"Taiji target-card hover and press must reach the canonical reward-card renderer"
	)
	_expect(
		taiji.release_pointer_at_position(target_rect.get_center()).is_empty(),
		"Taiji target-card release must return no action"
	)

	var decline_rect: Rect2 = taiji_model.get("decline_rect", Rect2())
	taiji.set_clock_msec_for_tests(2400)
	taiji.update_hover_at_position(decline_rect.get_center())
	taiji.set_clock_msec_for_tests(2520)
	taiji.begin_pointer_press(decline_rect.get_center())
	button_start = renderer.premium_button_calls.size()
	draw_canvas.model = taiji.build_view_model()
	draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	var decline_button_call := _find_premium_button_call(
		renderer.premium_button_calls.slice(button_start),
		false
	)
	_expect(
		bool(decline_button_call.get("hovered", false))
		and bool(decline_button_call.get("pressed", false))
		and bool(decline_button_call.get("reduced_lod", false)),
		"Taiji No button must invoke the premium hover/border/press contract under static LOD"
	)
	_expect(
		taiji.release_pointer_at_position(Vector2(10.0, 10.0)).is_empty(),
		"Taiji No-button release outside its armed rect must return no action"
	)

	var accept_rect: Rect2 = taiji_model.get("accept_rect", Rect2())
	taiji.set_clock_msec_for_tests(2600)
	taiji.update_hover_at_position(accept_rect.get_center())
	taiji.set_clock_msec_for_tests(2720)
	taiji.begin_pointer_press(accept_rect.get_center())
	button_start = renderer.premium_button_calls.size()
	draw_canvas.model = taiji.build_view_model()
	draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	var accept_button_call := _find_premium_button_call(
		renderer.premium_button_calls.slice(button_start),
		true
	)
	_expect(
		bool(accept_button_call.get("hovered", false))
		and bool(accept_button_call.get("pressed", false))
		and bool(accept_button_call.get("reduced_lod", false)),
		"Taiji Yes button must invoke the premium hover/border/press contract under static LOD"
	)
	taiji.cancel_pointer_press()
	draw_canvas.queue_free()
	LanguageSettings.set_test_locale_override("")
	_expect(
		renderer.production_node_draw_calls >= 4,
		"removed-route reverse fixture must turn the production Fallen/Taiji card routes RED"
	)
	var shop_state := TowerAscentFlowRenderer.build_tower_node_card_visual_state(
		"shop",
		false,
		[],
		0,
		false,
		Color.WHITE
	)
	_expect(
		not bool(shop_state.get("canonical_reward_card_spec", false)),
		"unrelated shop cards must not inherit the Taiji/Fallen reward-card route"
	)


func _verify_taiji_card_label_locale_coverage() -> void:
	var label_keys: Array[String] = [
		TowerAscentNodeModalLocalization.KEY_TAIJI_ELDER_SOURCE_CARD_LABEL,
		TowerAscentNodeModalLocalization.KEY_TAIJI_ELDER_TARGET_CARD_LABEL,
	]
	var result_accept_key := (
		TowerAscentNodeModalLocalization.KEY_TAIJI_ELDER_RESULT_ACCEPT
	)
	_expect(
		LanguageSettings.SUPPORTED_LANGUAGES.size() == 7,
		"Taiji card-label coverage must follow the canonical seven locales"
	)
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		var locale_text: Dictionary = (
			TowerAscentNodeModalLocalization.TEXT_BY_LOCALE.get(locale, {})
		)
		LanguageSettings.set_test_locale_override(locale)
		for key in label_keys:
			var direct_text := str(locale_text.get(key, ""))
			_expect(
				locale_text.has(key) and not direct_text.is_empty(),
				"Taiji card label %s must have a direct translation for %s"
				% [key, locale]
			)
			_expect(
				TowerAscentNodeModalLocalization.text(key) == direct_text,
				"Taiji card label %s must resolve through the active %s locale"
				% [key, locale]
			)
			_expect(
				not direct_text.contains(String.chr(0x2014)),
				"Taiji card label %s must not contain an em dash for %s"
				% [key, locale]
			)
		var result_accept_text := str(locale_text.get(result_accept_key, ""))
		_expect(
			locale_text.has(result_accept_key)
			and TowerAscentNodeModalLocalization.text(result_accept_key)
			== result_accept_text,
			"Taiji result acceptance copy must resolve directly for %s" % locale
		)
		_expect(
			result_accept_text.ends_with("..")
			and not result_accept_text.contains("...")
			and not result_accept_text.contains(String.chr(0x2026))
			and not result_accept_text.contains(String.chr(0x2014)),
			"Taiji result acceptance copy must use two dots and no em dash for %s"
			% locale
		)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_expect(
		TowerAscentNodeModalLocalization.text(label_keys[0]) == "나의 무공"
		and TowerAscentNodeModalLocalization.text(label_keys[1]) == "현노학 대사의 무공",
		"Korean Taiji card labels must preserve the requested literals"
	)
	LanguageSettings.set_test_locale_override("")


func _find_taiji_label_receipt(receipts: Array, expected_text: String) -> Dictionary:
	for receipt_value in receipts:
		if (
			receipt_value is Dictionary
			and str((receipt_value as Dictionary).get("text", "")) == expected_text
		):
			return (receipt_value as Dictionary).duplicate(true)
	return {}


func _verify_taiji_label_receipt(
	receipt: Dictionary,
	expected_text: String,
	expected_card_rect: Rect2
) -> void:
	var label_rect: Rect2 = receipt.get("rect", Rect2())
	var card_rect: Rect2 = receipt.get("card_rect", Rect2())
	_expect(
		str(receipt.get("text", "")) == expected_text
		and label_rect.has_area()
		and card_rect.is_equal_approx(expected_card_rect)
		and is_equal_approx(label_rect.get_center().x, expected_card_rect.get_center().x)
		and label_rect.end.y <= expected_card_rect.position.y,
		"Taiji label '%s' must be drawn centered above its actual card rect"
		% expected_text
	)


func _find_node_visual(action_ids: Array, visuals: Array, action_id: String) -> Dictionary:
	for index in range(mini(action_ids.size(), visuals.size())):
		if str(action_ids[index]) == action_id and visuals[index] is Dictionary:
			return (visuals[index] as Dictionary).duplicate(true)
	return {}


func _find_premium_button_call(calls: Array, primary: bool) -> Dictionary:
	for call_value: Variant in calls:
		if call_value is Dictionary and bool((call_value as Dictionary).get(
			"primary",
			false
		)) == primary:
			return (call_value as Dictionary).duplicate(true)
	return {}


func _all_button_calls_reduced(calls: Array) -> bool:
	if calls.is_empty():
		return false
	for call_value: Variant in calls:
		if (
			not (call_value is Dictionary)
			or not bool((call_value as Dictionary).get("reduced_lod", false))
		):
			return false
	return true


func _verify_large_medallions(
	rects: Array,
	renderer: ProductionRendererProbe,
	label: String
) -> void:
	for rect_value: Variant in rects:
		if not (rect_value is Rect2):
			_expect(false, "%s must provide Rect2 card geometry" % label)
			continue
		var rect := rect_value as Rect2
		var medallion := renderer.get_card_medallion_geometry(rect)
		_expect(
			_is_large_medallion(rect, medallion),
			"%s must use the canonical large medallion instead of the old 40px icon"
			% label
		)


func _is_large_medallion(rect: Rect2, medallion: Dictionary) -> bool:
	var icon_size := float(medallion.get("icon_size", 0.0))
	var outer_diameter := 2.0 * (float(medallion.get("radius", 0.0)) + 5.0)
	return (
		rect.has_area()
		and icon_size >= rect.size.x * 0.30
		and outer_diameter >= rect.size.x * 0.35
	)


func _rects_are_one_left_to_right_row(rects: Array) -> bool:
	if rects.size() != 3:
		return false
	for index in range(rects.size()):
		if not (rects[index] is Rect2):
			return false
		var rect := rects[index] as Rect2
		if not rect.has_area():
			return false
		if index == 0:
			continue
		var previous := rects[index - 1] as Rect2
		if (
			not rect.size.is_equal_approx(previous.size)
			or not is_equal_approx(rect.position.y, previous.position.y)
			or rect.position.x <= previous.end.x
		):
			return false
	return true


func _count_current_cards(cards: Array) -> int:
	var result := 0
	for card_value: Variant in cards:
		if card_value is Dictionary and bool(
			(card_value as Dictionary).get("is_current_level", false)
		):
			result += 1
	return result


func _activate_action(fixture: Object, action: String) -> void:
	var center: Vector2 = fixture.get_action_center(action)
	fixture.route_mouse_motion(center)
	fixture.route_mouse_button(center, true)
	fixture.route_mouse_button(center, false)


func _success_model(fixture: Object) -> Dictionary:
	var modal: Dictionary = fixture.get_modal()
	var value: Variant = modal.get("upgrade_success", {})
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _node_card_action(action_id: String, choice: Dictionary) -> Dictionary:
	return {
		"id": action_id,
		"label": str(choice.get("name", action_id)),
		"enabled": true,
		"payload": {"choice": choice.duplicate(true)},
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
