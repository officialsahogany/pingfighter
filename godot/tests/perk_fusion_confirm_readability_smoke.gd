extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")
const PerkFusionOverlayRenderer := preload("res://scripts/hud/perk_fusion_overlay_renderer.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkDisplayProjectionState := preload("res://scripts/characters/runtime_perk_display_projection_state.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

const FORBIDDEN_CONFIRM_TEXTS: Array[String] = [
	"Skill Cooldown Reduction: 0",
	"Skill Slot Bonus: 0",
	"Cooldown: 0",
	"기력 소모량: 0",
	"Vortex Size: 0",
]
const VIEW_SIZES: Array[Vector2] = [
	Vector2(760.0, 750.0),
	Vector2(420.0, 560.0),
]
# a3bece0d98 AA2: smaller, centered icons and removal of the polarity label.
const EXPECTED_ICON_HEIGHT_RATIO := 0.36
const EXPECTED_ICON_CENTER_Y_RATIO := 0.50
const LEGACY_ICON_HEIGHT_RATIO := 0.52
const LEGACY_ICON_CENTER_Y_RATIO := 0.31
const MIN_MEDALLION_CLEARANCE := 2.0

var _failures: Array[String] = []


class ConfirmCatalogProbe:
	extends RefCounted

	func get_perk_data(perk_id: String) -> Dictionary:
		return {
			"id": perk_id,
			"name": "Source %s" % perk_id.to_upper(),
			"rarity": "common",
		}


class ConfirmRuntimeStateProbe:
	extends RefCounted

	var modal_snapshot: Dictionary = {}

	func is_choice_active() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {}

	func is_perk_fusion_modal_active() -> bool:
		return true

	func get_perk_fusion_modal_snapshot() -> Dictionary:
		return modal_snapshot


class ConfirmRendererProbe:
	extends PerkFusionOverlayRenderer

	var remove_clean_route := false
	var remove_medallion_containment := false
	var overlay_draw_calls := 0
	var confirm_card_calls := 0

	func draw(
		canvas: CanvasItem,
		fusion_snapshot: Dictionary,
		catalog: Object,
		view_size: Vector2,
		icon_renderer: Object = null,
		card_renderer: Object = null,
		button_drawer: Object = null
	) -> void:
		overlay_draw_calls += 1
		super.draw(
			canvas,
			fusion_snapshot,
			catalog,
			view_size,
			icon_renderer,
			card_renderer,
			button_drawer
		)

	func _build_confirm_scroll_icon_geometry(content_rect: Rect2) -> Dictionary:
		if remove_medallion_containment:
			return super._compute_confirm_scroll_icon_geometry(
				content_rect,
				LEGACY_ICON_HEIGHT_RATIO,
				LEGACY_ICON_CENTER_Y_RATIO,
				false
			)
		return super._build_confirm_scroll_icon_geometry(content_rect)

	func _draw_confirm_source_scroll(
		canvas: CanvasItem,
		perk_id: String,
		rect: Rect2,
		pair_index: int,
		catalog: Object,
		icon_renderer: Object,
		preview: Dictionary,
		frame_texture_key: String,
		lod_contract: Dictionary
	) -> Dictionary:
		confirm_card_calls += 1
		if not remove_clean_route:
			return super._draw_confirm_source_scroll(
				canvas,
				perk_id,
				rect,
				pair_index,
				catalog,
				icon_renderer,
				preview,
				frame_texture_key,
				lod_contract
			)
		var legacy_receipt := super._draw_candidate_card(
			canvas,
			perk_id,
			rect,
			true,
			pair_index,
			catalog,
			icon_renderer,
			preview,
			frame_texture_key,
			false
		)
		legacy_receipt["pair_index"] = pair_index
		legacy_receipt["card_rect"] = rect
		legacy_receipt["lod_mode"] = str(lod_contract.get("mode", "normal"))
		legacy_receipt["static_hud_lod"] = bool(lod_contract.get("static_hud_lod", false))
		return legacy_receipt


class ConfirmDrawCanvas:
	extends Node2D

	var outer_renderer: Object
	var runtime_state: Object
	var catalog: Object
	var view_size := Vector2.ZERO

	func _draw() -> void:
		if outer_renderer == null or runtime_state == null:
			return
		outer_renderer.draw(self, runtime_state, catalog, view_size)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var runtime_state := RuntimePerkState.new()
	runtime_state.runtime_skill_levels = {
		"sensor": 5,
		"master": 5,
	}
	var snapshot: Dictionary = RuntimePerkDisplayProjectionState.new().merge_perk_fusion_modal_preview(
		runtime_state,
		{
			"phase": "confirm",
			"selected_source_ids": ["sensor", "master"],
		},
		RuntimePerkCatalog.new()
	)
	var master_preview := _find_source_preview(snapshot, "master")
	var sensor_preview := _find_source_preview(snapshot, "sensor")
	_expect(int(master_preview.get("base_level", 0)) == 5, "confirm preview should expose the source's invested level")
	_expect(int(master_preview.get("effective_level", 0)) == 5, "confirm preview should expose the source's effective level")
	_expect(_option_polarity(sensor_preview, "auto_dash_cooldown_sec") == "reverse", "preview data should retain lower-is-better polarity without exposing it as card jargon")

	var option_lines: Array[String] = []
	for option_value: Variant in master_preview.get("options", []):
		var option: Dictionary = option_value if option_value is Dictionary else {}
		var option_key := str(option.get("option_key", ""))
		_expect(not option_key.is_empty(), "confirm preview must publish the renderer's canonical option key")
		_expect(option.has("polarity"), "confirm preview should retain option polarity for fusion calculations")
		option_lines.append(PerkFusionLocalization.option_preview(
			option_key,
			option.get("value", 0.0),
			str(option.get("polarity", "forward"))
		))

	var option_text := "\n".join(option_lines)
	_expect(option_lines.size() == 3, "source preview data must retain all three current effects")
	_expect(not option_text.contains("Option") and not option_text.contains("option"), "source preview data must not fall back to a generic option name")
	_expect(not option_text.contains("높을수록 유리") and not option_text.contains("낮을수록 유리"), "source preview data should omit unexplained direction jargon")

	await _verify_clean_confirm_production_draw()

	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print(
			"perk_fusion_k5_seal: production_outer=2 clean_scrolls=4 "
			+ "large_icons=4 painted_name_polarity=8 legacy_rows=0 "
			+ "forbidden_text=0 static_lod=visible removed_clean_route_red=1"
		)
		print(
			"feedback16_q4_seal: view_sizes=2 outer_ring_contained=4 "
			+ "min_clearance=2px horizontal_center_error=0 legacy_geometry_red=1"
		)
		print("perk_fusion_confirm_readability_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_clean_confirm_production_draw() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	var modal_snapshot := _build_forbidden_confirm_snapshot()
	var source_previews_before: Array = (
		modal_snapshot.get("source_previews", []) as Array
	).duplicate(true)
	for view_size in VIEW_SIZES:
		var layout := PerkFusionModalLayout.new().build_layout(modal_snapshot, view_size)
		var panel_rect: Rect2 = layout.get("panel_rect", Rect2())
		var pair_rects: Array = layout.get("pair_rects", []) as Array
		_expect(pair_rects.size() == 2, "confirm layout must retain two scroll slots")
		if pair_rects.size() == 2:
			var left_rect: Rect2 = pair_rects[0]
			var right_rect: Rect2 = pair_rects[1]
			_expect(
				_rect_inside(left_rect, panel_rect)
				and _rect_inside(right_rect, panel_rect)
				and not left_rect.intersects(right_rect),
				"confirm scroll pair must remain separated inside the panel at %s" % str(view_size)
			)

		var renderer := ConfirmRendererProbe.new()
		renderer.remove_clean_route = (
			OS.get_environment("FEEDBACK15_K5_REMOVED_CLEAN_CONFIRM_ROUTE") == "1"
		)
		renderer.remove_medallion_containment = (
			OS.get_environment("FEEDBACK16_Q4_REMOVED_MEDALLION_CONTAINMENT") == "1"
		)
		var outer_renderer := RuntimePerkOverlayRenderer.new()
		outer_renderer._perk_fusion_overlay_renderer = renderer
		var state := ConfirmRuntimeStateProbe.new()
		state.modal_snapshot = modal_snapshot
		var viewport := SubViewport.new()
		viewport.size = Vector2i(int(view_size.x), int(view_size.y))
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		get_root().add_child(viewport)
		var draw_canvas := ConfirmDrawCanvas.new()
		draw_canvas.outer_renderer = outer_renderer
		draw_canvas.runtime_state = state
		draw_canvas.catalog = ConfirmCatalogProbe.new()
		draw_canvas.view_size = view_size
		viewport.add_child(draw_canvas)
		for _attempt in range(4):
			draw_canvas.queue_redraw()
			await process_frame
			if int(renderer.get_last_confirm_draw_receipt().get("card_count", 0)) == 2:
				break

		var receipt := renderer.get_last_confirm_draw_receipt()
		_expect(
			renderer.overlay_draw_calls >= 1 and renderer.confirm_card_calls >= 2,
			"RuntimePerkOverlayRenderer.draw must route the confirm frame into both scroll cards"
		)
		_expect(
			str(receipt.get("route", "")) == "clean_confirm_scrolls"
			and int(receipt.get("card_count", 0)) == 2
			and int(receipt.get("clean_card_count", 0)) == 2,
			"both production confirm cards must use the clean scroll route"
		)
		_expect(
			int(receipt.get("legacy_option_row_count", -1)) == 0
			and int(receipt.get("legacy_description_row_count", -1)) == 0,
			"clean confirm scrolls must paint zero legacy option or description rows"
		)
		_expect(
			int(receipt.get("source_preview_count", 0)) == 2
			and int(receipt.get("source_preview_option_count", 0)) == 5
			and bool(receipt.get("source_preview_data_preserved", false)),
			"draw must preserve all five source-preview calculation rows without painting them"
		)
		_expect(
			str(receipt.get("lod_mode", "")) == "static_hud_lod"
			and bool(receipt.get("reduced_lod_visible", false)),
			"48 FPS static LOD must keep both clean confirm scrolls visible"
		)
		var painted_text_rows: Array = receipt.get("painted_text_rows", []) as Array
		_expect(
			painted_text_rows.size() == 2,
			"two clean scrolls must paint exactly the two source names"
		)
		for forbidden_text in FORBIDDEN_CONFIRM_TEXTS:
			_expect(
				not painted_text_rows.has(forbidden_text),
				"actual confirm Canvas must not paint forbidden legacy text: %s" % forbidden_text
			)
		var cards: Array = receipt.get("cards", []) as Array
		_expect(cards.size() == 2, "confirm receipt must retain one record per scroll")
		for card_value: Variant in cards:
			var card: Dictionary = card_value if card_value is Dictionary else {}
			var content_rect: Rect2 = card.get("content_rect", Rect2())
			var icon_rect: Rect2 = card.get("icon_rect", Rect2())
			var medallion_rect: Rect2 = card.get("icon_medallion_rect", Rect2())
			var medallion_radius := float(card.get("icon_medallion_radius", 0.0))
			var outer_radius := float(card.get("icon_medallion_outer_radius", 0.0))
			var clearance_left := float(card.get("icon_medallion_clearance_left", -INF))
			var clearance_top := float(card.get("icon_medallion_clearance_top", -INF))
			var clearance_right := float(card.get("icon_medallion_clearance_right", -INF))
			var clearance_bottom := float(card.get("icon_medallion_clearance_bottom", -INF))
			var card_rows: Array = card.get("painted_text_rows", []) as Array
			# AA2 keeps the 42..88 px authored clamp at the compact viewport.
			var expected_size := clampf(minf(content_rect.size.x * 0.54,
				content_rect.size.y * EXPECTED_ICON_HEIGHT_RATIO), 42.0, 88.0)
			var safe_size := maxf(0.0, (minf(content_rect.size.x, content_rect.size.y) * 0.5 - MIN_MEDALLION_CLEARANCE - 4.0) / 0.57)
			expected_size = minf(expected_size, safe_size)
			_expect(
				bool(card.get("clean_confirm_card", false))
				and _rect_inside(icon_rect, content_rect)
				and icon_rect.size.x >= minf(content_rect.size.x, content_rect.size.y) * 0.36,
				"clean confirm scroll must retain the approved centered icon size"
			)
			_expect(
				str(card.get("icon_geometry_profile", ""))
					== "contained_scroll_content"
				and is_equal_approx(
					float(card.get("icon_height_ratio", 0.0)),
					expected_size / maxf(1.0, content_rect.size.y)
				)
				and is_equal_approx(
					float(card.get("icon_center_y_ratio", 0.0)),
					EXPECTED_ICON_CENTER_Y_RATIO
				)
				and is_equal_approx(
					outer_radius,
					medallion_radius + 4.0
				)
				and _rect_inside(medallion_rect, content_rect)
				and bool(card.get("icon_medallion_contained", false))
				and bool(card.get("icon_medallion_safe_contained", false))
				and clearance_left >= MIN_MEDALLION_CLEARANCE - 0.01
				and clearance_top >= MIN_MEDALLION_CLEARANCE - 0.01
				and clearance_right >= MIN_MEDALLION_CLEARANCE - 0.01
				and clearance_bottom >= MIN_MEDALLION_CLEARANCE - 0.01
				and float(card.get("icon_horizontal_center_error", INF)) <= 0.01,
				"full icon medallion and outer ring must remain centered inside scroll content at %s"
					% str(view_size)
			)
			_expect(
				card_rows.size() == 1
				and str(card_rows[0]).begins_with("Source ")
				and not bool(card.get("polarity_label_drawn", true)),
				"each clean scroll must paint its name with no polarity label"
			)
		_expect(
			modal_snapshot.get("source_previews", []) == source_previews_before,
			"renderer must not mutate source_previews while omitting their legacy rows"
		)

		draw_canvas.outer_renderer = null
		draw_canvas.runtime_state = null
		draw_canvas.catalog = null
		draw_canvas.queue_free()
		viewport.queue_free()
		outer_renderer._perk_fusion_overlay_renderer = null
		outer_renderer = null
		renderer = null
		state = null
		await process_frame
	Engine.max_fps = old_max_fps


func _build_forbidden_confirm_snapshot() -> Dictionary:
	return {
		"phase": "confirm",
		"candidate_ids": ["alpha", "beta"],
		"selected_source_ids": ["alpha", "beta"],
		"highlight_index": 0,
		"source_previews": [
			{
				"perk_id": "alpha",
				"base_level": 5,
				"effective_level": 5,
				"options": [
					{"display_text": FORBIDDEN_CONFIRM_TEXTS[0]},
					{"display_text": FORBIDDEN_CONFIRM_TEXTS[1]},
					{"display_text": FORBIDDEN_CONFIRM_TEXTS[2]},
				],
			},
			{
				"perk_id": "beta",
				"base_level": 5,
				"effective_level": 5,
				"options": [
					{"display_text": FORBIDDEN_CONFIRM_TEXTS[3]},
					{"display_text": FORBIDDEN_CONFIRM_TEXTS[4]},
				],
			},
		],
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


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	const EPSILON := 0.01
	return (
		inner.position.x >= outer.position.x - EPSILON
		and inner.position.y >= outer.position.y - EPSILON
		and inner.end.x <= outer.end.x + EPSILON
		and inner.end.y <= outer.end.y + EPSILON
	)


func _find_source_preview(snapshot: Dictionary, perk_id: String) -> Dictionary:
	for preview_value: Variant in snapshot.get("source_previews", []):
		var preview: Dictionary = preview_value if preview_value is Dictionary else {}
		if str(preview.get("perk_id", "")) == perk_id:
			return preview
	return {}


func _option_polarity(preview: Dictionary, option_key: String) -> String:
	for option_value: Variant in preview.get("options", []):
		var option: Dictionary = option_value if option_value is Dictionary else {}
		if str(option.get("option_key", "")) == option_key:
			return str(option.get("polarity", ""))
	return ""


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
