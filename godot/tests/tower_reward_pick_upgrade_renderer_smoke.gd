extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerRewardPickState := preload(
	"res://scripts/tower_ascent/tower_reward_pick_state.gd"
)
const TowerRewardPickUpgradeLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd"
)
const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)

const REFERENCE_VIEW := Vector2(1400.0, 1050.0)

var _failures: Array[String] = []


class BadgeRuntimeState:
	extends RefCounted

	var runtime_skill_levels := {
		"megingjord": 1,
		"common_swiftness": 2,
	}

	func get_snapshot() -> Dictionary:
		return {
			"runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"effective_runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"pending_skill_choices": 0,
			"gold_from_perks": 0,
		}


class BadgeFlowOwner:
	extends RefCounted

	func get_run_state_snapshot() -> Dictionary:
		return {"muhon": 0, "gold": 0, "chance_gems": 0}


class RewardDrawRouteSpy:
	extends RuntimePerkOverlayRenderer

	var draw_calls := 0
	var last_status_model: Dictionary = {}
	var suppress_draw_route := false

	func draw_tower_reward_pick(
		_canvas: CanvasItem,
		view_model: Dictionary,
		runtime_state: Object,
		catalog: Object,
		_icon_renderer: Object,
		_view_size: Vector2,
		snapshot: Dictionary,
		_mouse_pos: Vector2
	) -> void:
		if suppress_draw_route:
			return
		draw_calls += 1
		var layout_value: Variant = view_model.get("layout", {})
		var layout: Dictionary = layout_value if layout_value is Dictionary else {}
		var panel_rect_value: Variant = layout.get("panel_rect", Rect2())
		var panel_rect: Rect2 = (
			panel_rect_value as Rect2
			if panel_rect_value is Rect2
			else Rect2()
		)
		last_status_model = build_tower_reward_status_interaction_model(
			runtime_state,
			catalog,
			snapshot,
			panel_rect
		)


func _init() -> void:
	_verify_upgrade_compare_layout_and_hit_rects()
	_verify_all_level_and_max_rank_layouts()
	_verify_wrapped_replacement_layout_and_hit_rects()
	_verify_locked_replacement_tag_reserves_width_beside_long_name()
	_verify_shared_status_interaction_model()
	_verify_folded_fusion_and_effective_projection()
	_verify_delta_rows_and_card_row_budget()
	_verify_localization_and_bag_icon_contract()
	_verify_mythic_status_badge_and_production_draw_route()
	if _failures.is_empty():
		print("tower_reward_pick_upgrade_renderer_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_upgrade_compare_layout_and_hit_rects() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var modal := {
		"kind": "upgrade",
		"cards": [_level_card(1, "current"), _level_card(2, "next")],
		"show_all_levels": false,
		"can_upgrade": true,
		"max_level": 5,
	}
	var layout: Dictionary = renderer.build_tower_reward_upgrade_layout(
		REFERENCE_VIEW,
		modal
	)
	var expected_panel := Rect2(149.0, 79.0, 1123.0, 916.0)
	var panel: Rect2 = layout.get("panel_rect", Rect2())
	var cards: Array = layout.get("card_rects", []) as Array
	_expect(panel == expected_panel, "image2 reference view must preserve the authored modal frame")
	_expect(cards.size() == 2, "collapsed upgrade comparison must expose current and next cards")
	if cards.size() == 2:
		var current_rect: Rect2 = cards[0]
		var next_rect: Rect2 = cards[1]
		_expect(current_rect.end.x < next_rect.position.x, "comparison cards must leave room for the gold arrow")
		_expect(panel.encloses(current_rect) and panel.encloses(next_rect), "comparison cards must stay inside the frame")
		_expect(
			is_equal_approx(
				current_rect.size.x / current_rect.size.y,
				TowerRewardCardSpec.CANONICAL_ASPECT
			)
			and current_rect.size.is_equal_approx(next_rect.size),
			"collapsed comparison must use two equal canonical reward-card shells"
		)
		_expect(
			renderer.get_tower_reward_upgrade_card_index_at(
				current_rect.position + Vector2.ONE,
				REFERENCE_VIEW,
				modal
			) == 0,
			"current-card top-left corner must share the painted card hit rect"
		)
		_expect(
			renderer.get_tower_reward_upgrade_card_index_at(
				next_rect.end - Vector2.ONE,
				REFERENCE_VIEW,
				modal
			) == 1,
			"next-card bottom-right corner must share the painted card hit rect"
		)
	for action_name: String in ["back_arrow", "checkbox", "back", "confirm"]:
		var key: String = str({
			"back_arrow": "back_arrow_rect",
			"checkbox": "checkbox_rect",
			"back": "back_button_rect",
			"confirm": "confirm_button_rect",
		}[action_name])
		var action_rect: Rect2 = layout.get(key, Rect2())
		var modal_with_layout := modal.duplicate(true)
		modal_with_layout["layout"] = layout
		_expect(
			renderer.get_tower_reward_upgrade_action_at(
				action_rect.position + Vector2.ONE,
				REFERENCE_VIEW,
				modal_with_layout
			) == action_name,
			"%s top-left corner must use the shared action rect" % action_name
		)


func _verify_all_level_and_max_rank_layouts() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var three_cards: Array[Dictionary] = []
	for level in range(1, 4):
		three_cards.append(_level_card(level, "level"))
	var three_modal := {
		"cards": three_cards,
		"show_all_levels": true,
		"can_upgrade": true,
		"max_level": 3,
	}
	var three_layout: Dictionary = renderer.build_tower_reward_upgrade_layout(
		REFERENCE_VIEW,
		three_modal
	)
	var three_rects: Array = three_layout.get("card_rects", []) as Array
	_expect(
		three_rects.size() == 3
		and int(three_layout.get("columns", 0)) == 3
		and int(three_layout.get("rows", 0)) == 1,
		"three-rank all-level mode must paint one canonical left-to-right row"
	)
	if three_rects.size() == 3:
		var first: Rect2 = three_rects[0]
		var second: Rect2 = three_rects[1]
		var third: Rect2 = three_rects[2]
		_expect(
			first.position.x < second.position.x
			and second.position.x < third.position.x
			and is_equal_approx(first.position.y, second.position.y)
			and is_equal_approx(second.position.y, third.position.y),
			"rank one, two, and three cards must read left-to-right without wrapping"
		)
		for rect_value: Variant in three_rects:
			var rect := rect_value as Rect2
			_expect(
				is_equal_approx(
					rect.size.x / rect.size.y,
					TowerRewardCardSpec.CANONICAL_ASPECT
				),
				"all-level shells must preserve the canonical reward-card aspect"
			)
	_expect(
		bool(three_layout.get("canonical_reward_card_spec", false)),
		"show-all mode must publish the canonical reward-card geometry contract"
	)
	if str(three_layout.get("layout_source", "")) == "approved_imagegen_v1":
		_expect(
			bool(three_layout.get("cover_baked_card_band", false))
			and bool(three_layout.get("draw_card_shells", false)),
			"show-all mode must replace the baked comparison pair with canonical live card shells"
		)

	var all_cards: Array[Dictionary] = []
	for level in range(1, 6):
		all_cards.append(_level_card(level, "level"))
	var all_modal := {
		"cards": all_cards,
		"show_all_levels": true,
		"can_upgrade": true,
		"max_level": 5,
	}
	var all_layout: Dictionary = renderer.build_tower_reward_upgrade_layout(
		REFERENCE_VIEW,
		all_modal
	)
	var all_rects: Array = all_layout.get("card_rects", []) as Array
	var card_band: Rect2 = all_layout.get("card_band_rect", Rect2())
	var checkbox: Rect2 = all_layout.get("checkbox_rect", Rect2())
	_expect(
		all_rects.size() == 5
		and int(all_layout.get("columns", 0)) == 3
		and int(all_layout.get("rows", 0)) == 2,
		"five-rank all-level mode must enumerate the catalog maximum in a three-column wrapped grid"
	)
	for index in range(all_rects.size()):
		var rect: Rect2 = all_rects[index]
		_expect(card_band.encloses(rect), "all-level card %d must stay inside the computed card band" % index)
		_expect(not rect.intersects(checkbox), "all-level card %d must not collide with the checkbox" % index)
		if index > 0:
			_expect(not rect.intersects(all_rects[index - 1] as Rect2), "all-level cards must not overlap")

	var max_modal := {
		"cards": [_level_card(5, "current")],
		"show_all_levels": false,
		"can_upgrade": false,
		"max_level": 5,
	}
	var max_layout: Dictionary = renderer.build_tower_reward_upgrade_layout(
		REFERENCE_VIEW,
		max_modal
	)
	var max_rects: Array = max_layout.get("card_rects", []) as Array
	_expect(
		max_rects.size() == 1,
		"maximum rank must show one read-only current card"
	)
	_expect(
		not (max_layout.get("arrow_rect", Rect2()) as Rect2).has_area(),
		"maximum rank must omit the comparison arrow and phantom next card"
	)
	if max_rects.size() == 1:
		var max_rect := max_rects[0] as Rect2
		var max_band: Rect2 = max_layout.get("card_band_rect", Rect2())
		var transition_rect: Rect2 = max_layout.get("transition_card_rect", Rect2())
		_expect(
			is_equal_approx(max_rect.get_center().x, max_band.get_center().x)
			and max_rect.is_equal_approx(transition_rect),
			"maximum-rank current card must replace the empty pair with the centered canonical card"
		)
	if str(max_layout.get("layout_source", "")) == "approved_imagegen_v1":
		_expect(
			bool(max_layout.get("cover_baked_card_band", false))
			and bool(max_layout.get("draw_card_shells", false)),
			"maximum-rank mode must cover both baked slots and paint one live shell"
		)


func _verify_wrapped_replacement_layout_and_hit_rects() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var candidates: Array[Dictionary] = []
	for index in range(10):
		candidates.append({"name": "perk_%d" % index})
	var modal := {"kind": "mugong_replace", "candidates": candidates}
	var layout: Dictionary = renderer.build_tower_reward_mugong_swap_layout(
		REFERENCE_VIEW,
		modal
	)
	var panel: Rect2 = layout.get("panel_rect", Rect2())
	var rects: Array = layout.get("option_rects", []) as Array
	var cancel_rect: Rect2 = layout.get("cancel_rect", Rect2())
	_expect(rects.size() == 10, "replacement modal must expose every occupied Mugong cell")
	_expect(int(layout.get("columns", 0)) <= 5 and int(layout.get("rows", 0)) == 2, "ten replacement choices must wrap instead of shrinking into one row")
	for index in range(rects.size()):
		var rect: Rect2 = rects[index]
		_expect(panel.encloses(rect), "replacement option %d must stay in the panel" % index)
		_expect(not rect.intersects(cancel_rect), "replacement option %d must not collide with cancel" % index)
		var with_layout := modal.duplicate(true)
		with_layout["layout"] = layout
		_expect(
			renderer.get_tower_reward_mugong_swap_option_index_at(
				rect.end - Vector2.ONE,
				REFERENCE_VIEW,
				with_layout
			) == index,
			"replacement option %d corner must share its painted rect" % index
		)
	var cancel_modal := modal.duplicate(true)
	cancel_modal["layout"] = layout
	_expect(
		renderer.is_tower_reward_mugong_swap_cancel_at(
			cancel_rect.position + Vector2.ONE,
			REFERENCE_VIEW,
			cancel_modal
		),
		"replacement cancel top-left corner must be clickable"
	)


func _verify_locked_replacement_tag_reserves_width_beside_long_name() -> void:
	# 잠금 칸의 "교체 불가" 태그는 긴 합일 이름과 한 문자열로 합치지 않는다.
	# 합치면 760x750 에서 이름이 말줄임될 때 태그가 먼저 잘려 사라진다
	# (a0adb9818 리뷰 P2). 태그는 카드 우상단 배지로 통째로 그리고, 이름은
	# 라벨 폭 전체를 가운데 정렬로 쓴다. 배지는 카드 안에 있고 이름 줄과 겹치지 않는다.
	var renderer := RuntimePerkOverlayRenderer.new()
	var long_name := "철산공 + 인보결 · 작은 깨달음 합일 · 기맥 확장"
	var locked := {
		"name": long_name,
		"rank_text": "합일",
		"locked": true,
		"locked_tag_text": "교체 불가",
	}
	var unlocked := {"name": long_name, "rank_text": "합일", "locked": false}
	var font: Font = renderer._get_font()
	for view: Vector2 in [Vector2(760.0, 750.0), Vector2(1920.0, 1080.0), REFERENCE_VIEW]:
		var modal := {"kind": "mugong_replace", "candidates": [locked, unlocked, locked, locked, locked, locked, locked]}
		var layout: Dictionary = renderer.build_tower_reward_mugong_swap_layout(view, modal)
		var rect: Rect2 = (layout.get("option_rects", []) as Array)[0]
		var label_layout: Dictionary = renderer.build_tower_reward_mugong_swap_label_layout(locked, rect)
		var full_width := float(label_layout.get("full_width", 0.0))
		var tag_width := float(label_layout.get("tag_width", 0.0))
		var tag_rect: Rect2 = label_layout.get("tag_rect", Rect2())
		var tag_font_size := int(label_layout.get("tag_font_size", 0))
		_expect(
			str(label_layout.get("tag_text", "")) == "교체 불가"
			and tag_width > 0.0
			and is_equal_approx(tag_width, renderer._get_text_size(font, "교체 불가", tag_font_size).x),
			"%s: locked cell must expose the whole tag with its unabridged measured width" % view
		)
		_expect(
			tag_rect.has_area()
			and rect.encloses(tag_rect)
			and tag_rect.size.x >= tag_width
			and tag_rect.size.y >= font.get_height(tag_font_size),
			"%s: the tag badge must fully contain the tag text inside the card" % view
		)
		var tag_baseline: Vector2 = label_layout.get("tag_baseline", Vector2.ZERO)
		_expect(
			tag_baseline.x - tag_width >= tag_rect.position.x
			and tag_baseline.x <= tag_rect.end.x
			and tag_baseline.y <= tag_rect.end.y,
			"%s: the right-aligned tag baseline must stay inside its badge" % view
		)
		_expect(
			tag_rect.end.y <= float(label_layout.get("label_top", 0.0)),
			"%s: the tag badge must not overlap the name line" % view
		)
		var name_width := float(label_layout.get("name_max_width", 0.0))
		_expect(
			is_equal_approx(name_width, full_width),
			"%s: the name keeps the full label width because the tag lives in the badge" % view
		)
		var fit: Dictionary = renderer._get_fitted_text(
			font,
			long_name,
			int(label_layout.get("label_font_size", 14)),
			10,
			name_width
		)
		var fitted := str(fit.get("text", ""))
		var fitted_width: float = renderer._get_text_size(font, fitted, int(fit.get("font_size", 14))).x
		var label_center: Vector2 = label_layout.get("label_center", Vector2.ZERO)
		_expect(
			not fitted.is_empty()
			and fitted_width <= name_width + 0.5
			and label_center.x - fitted_width * 0.5 >= rect.position.x
			and label_center.x + fitted_width * 0.5 <= rect.end.x,
			"%s: the centered ellipsized name must stay inside the card" % view
		)
		var unlocked_layout: Dictionary = renderer.build_tower_reward_mugong_swap_label_layout(unlocked, rect)
		_expect(
			str(unlocked_layout.get("tag_text", "")).is_empty()
			and not (unlocked_layout.get("tag_rect", Rect2()) as Rect2).has_area(),
			"%s: a swappable cell draws no tag badge" % view
		)


func _verify_shared_status_interaction_model() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var catalog := RuntimePerkCatalog.new()
	var snapshot := {
		"runtime_skill_levels": {
			"common_bulk_up": 2,
			"dash_amplification": 2,
			"common_expansion": 1,
		},
		"effective_runtime_skill_levels": {
			"common_bulk_up": 2,
			"dash_amplification": 2,
			"common_expansion": 1,
		},
		"perk_slot_status": {"count": 3, "limit": 6, "is_full": false},
		"perk_slot_status_cached": true,
	}
	var panel := Rect2(120.0, 760.0, 1160.0, 150.0)
	var model: Dictionary = renderer.build_tower_reward_status_interaction_model(
		null,
		catalog,
		snapshot,
		panel,
		{},
		true
	)
	var cells: Array = model.get("cells", []) as Array
	_expect(
		cells.size() == int(model.get("display_slots", 0)) and cells.size() == 6,
		"the six painted owned/empty slots must share the exact interaction model"
	)
	var dash_targets: Array[String] = []
	var expansion_cell: Dictionary = {}
	var bulk_cell: Dictionary = {}
	for cell_value: Variant in cells:
		var cell: Dictionary = cell_value as Dictionary
		match str(cell.get("canonical_id", "")):
			"dash_amplification":
				dash_targets.append(str(cell.get("target_key", "")))
			"common_expansion":
				expansion_cell = cell
			"common_bulk_up":
				bulk_cell = cell
	_expect(dash_targets.size() == 2 and dash_targets[0] != dash_targets[1], "each dash-token slot must retain a distinct replacement identity")
	_expect(bool(expansion_cell.get("upgrade_inspectable", false)), "legacy expansion must remain available for in-place upgrade")
	_expect(bool(expansion_cell.get("replacement_eligible", false)), "the currently slot-consuming legacy expansion must remain a replacement target")
	_expect(bool(bulk_cell.get("can_upgrade", false)), "owned nonmaximum Mugong must expose the upgrade CTA")
	var bulk_rect: Rect2 = bulk_cell.get("rect", Rect2())
	var hit: Dictionary = renderer.get_tower_reward_status_cell_at(
		model,
		bulk_rect.position + Vector2.ONE
	)
	_expect(str(hit.get("canonical_id", "")) == "common_bulk_up", "status top-left hit must resolve through the painted interaction model")
	_expect(
		renderer.get_tower_reward_status_cell_at(
			model,
			bulk_rect.position - Vector2.ONE
		).is_empty(),
		"one pixel outside the status cell must not open the upgrade modal"
	)


func _verify_folded_fusion_and_effective_projection() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var catalog := RuntimePerkCatalog.new()
	var effective_snapshot := {
		"runtime_skill_levels": {"common_bulk_up": 1},
		"effective_runtime_skill_levels": {"common_bulk_up": 3},
		"perk_slot_status": {"count": 1, "limit": 6, "is_full": false},
		"perk_slot_status_cached": true,
	}
	var effective_model: Dictionary = renderer.build_tower_reward_status_interaction_model(
		null,
		catalog,
		effective_snapshot,
		Rect2(120.0, 760.0, 1160.0, 150.0),
		{},
		true
	)
	var effective_cell := _find_cell(
		effective_model.get("cells", []) as Array,
		"common_bulk_up"
	)
	_expect(
		int(effective_cell.get("base_level", 0)) == 1
		and int(effective_cell.get("effective_level", 0)) == 1,
		"reward upgrade ledger must display raw rank despite an effective-level snapshot"
	)

	# ⭐기본 경로 대조군: owner_raw_projection 미지정(=false)은 인배틀 수련 모달의
	# `_draw_status_panel` 폴백이 타는 경로다 — 여기까지 raw로 뒤집히면 GRT-041
	# (전투/TAB=투영 정본) 위반이므로 유효 극성이 유지되어야 한다.
	var default_model: Dictionary = renderer.build_tower_reward_status_interaction_model(
		null,
		catalog,
		effective_snapshot,
		Rect2(120.0, 760.0, 1160.0, 150.0)
	)
	var default_cell := _find_cell(
		default_model.get("cells", []) as Array,
		"common_bulk_up"
	)
	_expect(
		int(default_cell.get("base_level", 0)) == 1
		and int(default_cell.get("effective_level", 0)) == 3,
		"shared-builder default path must keep effective projection for the in-battle ledger (GRT-041)"
	)

	var fusion_snapshot := {
		"runtime_skill_levels": {
			"common_bulk_up": 1,
			"common_swiftness": 1,
		},
		"effective_runtime_skill_levels": {},
		"perk_slot_status": {"count": 1, "limit": 6, "is_full": false},
		"perk_slot_status_cached": true,
		"perk_fusion_display_projection": {
			"entries": [{
				"type": "fusion",
				"id": "fusion_1",
				"fusion_id": "fusion_1",
				"fusion_revision": 1,
				"sources": ["common_bulk_up", "common_swiftness"],
				"source_names": ["bulk", "swift"],
				"base_levels": {"common_bulk_up": 1, "common_swiftness": 1},
				"effective_levels": {"common_bulk_up": 1, "common_swiftness": 1},
				"summary": "fusion fixture",
				"slot_cost": 1,
				"record_payload": {
					"fusion_id": "fusion_1",
					"sources": ["common_bulk_up", "common_swiftness"],
					"outcome": "success",
				},
			}],
		},
	}
	var fusion_model: Dictionary = renderer.build_tower_reward_status_interaction_model(
		null,
		catalog,
		fusion_snapshot,
		Rect2(120.0, 760.0, 1160.0, 150.0),
		{},
		true
	)
	var fusion_cell := _find_cell(fusion_model.get("cells", []) as Array, "fusion_1")
	_expect(not fusion_cell.is_empty(), "folded fusion must remain one status/replacement cell")
	_expect(not bool(fusion_cell.get("upgrade_inspectable", true)), "synthetic fusion projection must not pretend to have a next rank")
	_expect(bool(fusion_cell.get("replacement_eligible", false)), "folded fusion must remain a coherent replacement target")
	_expect(str(fusion_cell.get("target_key", "")) == "fusion:fusion_1", "fusion replacement identity must use the preserved projection id")


func _verify_delta_rows_and_card_row_budget() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var shrapnel_armor: Dictionary = RuntimePerkCatalog.CONVERTED_PERKS.get(
		"shrapnel_armor",
		{}
	)
	var shrapnel_descriptions: Dictionary = shrapnel_armor.get("descriptions", {})
	var shrapnel_rows: Array = renderer.build_tower_reward_upgrade_stat_rows(
		str(shrapnel_descriptions.get(1, "")),
		str(shrapnel_descriptions.get(2, ""))
	)
	var shrapnel_expected := ["(▲6%)", "(▲3개)", "(▲1)", "(▲10)"]
	_expect(shrapnel_rows.size() == 4, "shrapnel armor 1->2 must preserve all four option rows")
	for index in range(mini(shrapnel_rows.size(), shrapnel_expected.size())):
		_expect(
			str((shrapnel_rows[index] as Dictionary).get("delta", "")) == shrapnel_expected[index],
			"shrapnel armor option %d must expose its own typed delta" % index
		)
	var rows: Array = renderer.build_tower_reward_upgrade_stat_rows(
		"공격력 +15%, 치명타 확률 +5%",
		"공격력 +25%, 치명타 확률 +10%"
	)
	_expect(rows.size() == 2, "comparison helper must preserve both stat rows")
	if rows.size() == 2:
		_expect(str((rows[0] as Dictionary).get("delta", "")) == "(▲10%)", "first stat must expose the green ten-percent delta")
		_expect(str((rows[1] as Dictionary).get("delta", "")) == "(▲5%)", "second stat must expose the green five-percent delta")
	var mixed_unit_rows: Array = renderer.build_tower_reward_upgrade_stat_rows(
		"피해 10% 지속 2초 단계 3",
		"피해 15% 지속 3.5초 단계 5"
	)
	_expect(mixed_unit_rows.size() == 1, "multi-token option must remain one comparison row")
	if mixed_unit_rows.size() == 1:
		_expect(
			str((mixed_unit_rows[0] as Dictionary).get("delta", "")) == "(▲5%) (▲1.5초) (▲2)",
			"percent, seconds, and unitless tokens must all retain their own delta units"
		)
	var modal := {
		"cards": [_level_card(1, "level"), _level_card(2, "level"), _level_card(3, "level"), _level_card(4, "level"), _level_card(5, "level")],
		"show_all_levels": true,
		"can_upgrade": true,
		"max_level": 5,
	}
	var layout: Dictionary = renderer.build_tower_reward_upgrade_layout(
		REFERENCE_VIEW,
		modal
	)
	for rect_value: Variant in layout.get("card_rects", []) as Array:
		var content: Dictionary = renderer.build_tower_reward_upgrade_card_content_layout(
			{
				"choice": {
					"description": "공격력 +25%, 치명타 확률 +10%, 기력 회복 속도 +20%",
				},
				"previous_description": "공격력 +15%, 치명타 확률 +5%, 기력 회복 속도 +10%",
			},
			rect_value as Rect2
		)
		var content_rect: Rect2 = content.get("content_rect", Rect2())
		_expect(bool(content.get("fits", false)), "five-card all-level text must fit its computed row budget")
		_expect(
			bool(content.get("fits_horizontal", false)),
			"comparison values and green deltas must fit inside the canonical card width"
		)
		_expect(float(content.get("last_baseline_y", INF)) <= content_rect.end.y, "last comparison baseline must stay inside the card")


func _verify_localization_and_bag_icon_contract() -> void:
	var required_keys := [
		"owned_upgrade_title",
		"owned_upgrade_cta",
		"upgrade_show_all",
		"upgrade_back",
		"upgrade_confirm",
		"upgrade_max_rank",
		"upgrade_cost",
		"upgrade_current",
		"upgrade_after",
		"mugong_swap_title",
		"mugong_swap_new_label",
		"mugong_swap_hint",
		"bag_expansion_name",
		"bag_expansion_description",
		"bag_expansion_detail",
	]
	var locales := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]
	for key_value: Variant in required_keys:
		var key := str(key_value)
		var entries: Dictionary = TowerRewardPickLocalization.TEXT.get(key, {})
		for locale_value: Variant in locales:
			var locale := str(locale_value)
			var text := str(entries.get(locale, ""))
			_expect(not text.is_empty(), "%s must define the %s locale" % [key, locale])
			_expect(not text.contains("—"), "%s/%s must not use an em dash" % [key, locale])
	var bag_path := str(RuntimePerkIconRenderer.PERK_ICON_PATHS.get(
		"tower_bag_expansion",
		""
	))
	_expect(bag_path.ends_with("item_bag_expansion_perk_icon.png"), "tower_bag_expansion must reuse the retired bag art without reusing its runtime id")
	_expect(FileAccess.file_exists(bag_path), "tower_bag_expansion icon source must exist")


func _verify_mythic_status_badge_and_production_draw_route() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var catalog := RuntimePerkCatalog.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var runtime := BadgeRuntimeState.new()
	var snapshot := runtime.get_snapshot()
	var status_model: Dictionary = renderer.build_tower_reward_status_interaction_model(
		runtime,
		catalog,
		snapshot.merged({
			"perk_slot_status": {"count": 2, "limit": 6, "is_full": false},
			"perk_slot_status_cached": true,
		}),
		Rect2(120.0, 760.0, 1160.0, 150.0),
		{},
		true
	)
	var mythic_cell := _find_cell(
		status_model.get("cells", []) as Array,
		"megingjord"
	)
	var normal_cell := _find_cell(
		status_model.get("cells", []) as Array,
		"common_swiftness"
	)
	var mythic_entry: Dictionary = mythic_cell.get("entry", {})
	var normal_entry: Dictionary = normal_cell.get("entry", {})
	_expect(
		renderer.get_status_badge_text(mythic_entry) == "절세무공",
		"mythic owned card must replace the rank star with the localized 절세무공 tag"
	)
	_expect(
		renderer.get_status_badge_text(normal_entry)
		== LanguageSettings.format_mugong_level(2, int(normal_entry.get("max_level", 1))),
		"ordinary owned card must retain its authored Mugong rank star"
	)
	var mythic_rect: Rect2 = mythic_cell.get("rect", Rect2())
	var badge_geometry: Dictionary = renderer.get_status_badge_geometry(
		mythic_rect,
		"절세무공"
	)
	_expect(
		mythic_rect.has_area()
		and mythic_rect.encloses(badge_geometry.get("rect", Rect2())),
		"the restored mythic tag must stay inside the painted owned-card cell"
	)

	var route_spy := RewardDrawRouteSpy.new()
	route_spy.suppress_draw_route = (
		OS.get_environment("FEEDBACK13_B5_REMOVED_DRAW_ROUTE_FIXTURE") == "1"
	)
	var state := TowerRewardPickState.new()
	state.active = true
	state.animation_time = 1.0
	state.set("_runtime_state", runtime)
	state.set("_catalog", catalog)
	state.set("_card_renderer", route_spy)
	state.set("_flow_owner", BadgeFlowOwner.new())
	state.set("_current_perk_slot_status", {
		"count": 2,
		"limit": 6,
		"is_full": false,
	})
	state.draw(null, REFERENCE_VIEW)
	_expect(
		route_spy.draw_calls == 1
		and not _find_cell(
			route_spy.last_status_model.get("cells", []) as Array,
			"megingjord"
		).is_empty(),
		"TowerRewardPickState.draw must carry the live mythic status cell into the production reward drawer"
	)
	LanguageSettings.set_test_locale_override("")


func _level_card(level: int, role: String) -> Dictionary:
	return {
		"role": role,
		"display_level": level,
		"choice": {
			"id": "common_bulk_up",
			"name": "철산공",
			"description": "몸집 크기 %d%% 증가" % (level * 6),
			"next_level": level,
			"max_level": 5,
			"icon_color": Color(1.0, 0.58, 0.31),
		},
	}


func _find_cell(cells: Array, canonical_id: String) -> Dictionary:
	for cell_value: Variant in cells:
		if cell_value is Dictionary and str((cell_value as Dictionary).get("canonical_id", "")) == canonical_id:
			return (cell_value as Dictionary).duplicate(true)
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
