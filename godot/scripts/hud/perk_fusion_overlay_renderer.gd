extends RefCounted

const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const PerkFusionIconKey := preload("res://scripts/characters/perk_fusion_icon_key.gd")
const PerkFusionOutcomeRules := preload("res://scripts/characters/perk_fusion_outcome_rules.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const KOREAN_UI_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")

const PHASE_MATERIALS := "materials"
const PHASE_CONFIRM := "confirm"
const PHASE_ANIMATION := "animation"
const PHASE_REVEAL := "reveal"
const PerkFusionColdBootTimelineState := preload("res://scripts/characters/perk_fusion_cold_boot_timeline_state.gd")
# 콜드부트 타임라인이 단일 권위 — modal flow의 같은 이름 상수와 동일 파생
# (이중 duration 상수 트랩 봉인).
const DEFAULT_ANIMATION_DURATION := PerkFusionColdBootTimelineState.TOTAL_ANIMATION_DURATION
const MAX_RESULT_LINES := 8
const MAX_LINE_CHARS := 48
const ASCENSION_SLOT_COUNT := 3
const ASCENSION_TITLE_FONT_SIZE := 36
const ASCENSION_SUBTITLE_FONT_SIZE := 18
const ASCENSION_PAIR_NAME_FONT_SIZE := 26
const ASCENSION_HEADER_FONT_SIZE := 19
const ASCENSION_SLOT_NAME_FONT_SIZE := 17
const ASCENSION_DESCRIPTION_FONT_SIZE := 16
const ASCENSION_DESCRIPTION_MIN_FONT_SIZE := 13
const ASCENSION_MAIN_PAIR_MIN_GAP := 14.0
const ASCENSION_PAIR_HEADER_MIN_GAP := 12.0
const LEGACY_REVEAL_ICON_MIN_SIZE := 48.0
const LEGACY_REVEAL_ICON_MAX_SIZE := 76.0

const ASSET_DIR := "res://assets/ui/perk_fusion_modal/"
const TEXTURE_MANIFEST := {
	"backdrop": ASSET_DIR + "fusion_modal_backdrop.png",
	"scroll_left": ASSET_DIR + "fusion_modal_scroll_left.png",
	"scroll_right": ASSET_DIR + "fusion_modal_scroll_right.png",
	"medallion_stable": ASSET_DIR + "fusion_modal_medallion_stable.png",
	"medallion_side": ASSET_DIR + "fusion_modal_medallion_side.png",
	"medallion_byproduct": ASSET_DIR + "fusion_modal_medallion_byproduct.png",
	"button_plate": ASSET_DIR + "fusion_modal_button_plate.png",
	"button_primary": ASSET_DIR + "fusion_modal_button_primary.png",
}

const BACKDROP_COLOR := Color(0.022, 0.014, 0.009, 0.78)
const PANEL_COLOR := Color(0.085, 0.062, 0.042, 0.985)
const PANEL_BORDER_COLOR := Color(0.80, 0.63, 0.31, 0.88)
const ACCENT_COLOR := Color(0.30, 0.84, 0.74, 1.0)
const GOLD_COLOR := Color(1.0, 0.79, 0.27, 1.0)
const FAULT_COLOR := Color(0.90, 0.32, 0.22, 1.0)
const MUTED_COLOR := Color(0.84, 0.78, 0.66, 1.0)
const SCROLL_TITLE_INK_COLOR := Color(0.17, 0.10, 0.055, 1.0)
const SCROLL_DETAIL_INK_COLOR := Color(0.29, 0.18, 0.10, 0.96)
const SCROLL_OPTION_INK_COLOR := Color(0.21, 0.125, 0.065, 1.0)
const CONFIRM_SCROLL_ICON_WIDTH_RATIO := 0.54
const CONFIRM_SCROLL_ICON_HEIGHT_RATIO := 0.36
const CONFIRM_SCROLL_ICON_CENTER_Y_RATIO := 0.50
const CONFIRM_SCROLL_MEDALLION_RADIUS_RATIO := 0.57
const CONFIRM_SCROLL_MEDALLION_OUTER_PADDING := 4.0
const CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE := 2.0

# §10.2 헤딩 위계: 타이틀 실측 폭에서 시작하는 좌우 놋쇠 괘선, 추상
# 주사 낙관, 단일 그림자. 기존 본문/부제 레이아웃은 유지한다.
const HEADING_TITLE_FONT_SIZE := 24
const HEADING_RULE_SEGMENTS := 3
const HEADING_RULE_MARGIN := 24.0
const HEADING_RULE_GAP := 14.0
const HEADING_RULE_MIN_LENGTH := 18.0
const HEADING_RULE_ALPHAS := [0.62, 0.36, 0.16]
const HEADING_STAMP_SIZE := 18.0
const HEADING_STAMP_GAP := 9.0
const HEADING_TITLE_CENTER_Y := 76.0
const HEADING_SUBTITLE_CENTER_Y := 126.0
const HEADING_TITLE_CENTER_Y_FRAC := 0.110
const HEADING_SUBTITLE_CENTER_Y_FRAC := 0.183
const HEADING_CLEAR_WIDTH_FRAC := 0.66
const PROBABILITY_COLUMN_COUNT := PerkFusionModalLayout.OUTCOME_MEDALLION_COUNT

var _layout_helper: Object = PerkFusionModalLayout.new()
var _fallback_font: Font = null
var _assets_prewarmed := false
var _textures: Dictionary = {}
var _prewarm_asset_index := 0
var _ascension_slots: Array[Dictionary] = []
var _ascension_slot_draw_models: Array[Dictionary] = []
var _ascension_cached_layout: Dictionary = {}
var _ascension_cached_receipt: Dictionary = {}
var _ascension_model_bound := false
var _ascension_bound_record_hash := 0
var _ascension_bound_locale := ""
var _ascension_bound_catalog_id := 0
var _ascension_layout_view_size := Vector2(-1.0, -1.0)
var _ascension_fusion_name := ""
var _ascension_pair_icon_key := ""
var _ascension_heading_title := ""
var _ascension_empty_text_draw_count := 0
var _ascension_legacy_summary_draw_count := 0
var _last_reveal_draw_receipt: Dictionary = {}
var _last_material_card_draw_receipt: Dictionary = {}
var _last_confirm_draw_receipt: Dictionary = {}
var _last_outcome_hover_draw_receipt: Dictionary = {}
var _last_unified_button_chrome_receipt: Dictionary = {}


func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	for texture_key: String in TEXTURE_MANIFEST.keys():
		var path := str(TEXTURE_MANIFEST[texture_key])
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
			continue
		var texture: Variant = ProjectResourceLoader.load_imported_texture(path)
		if texture is Texture2D:
			_textures[texture_key] = texture
	_assets_prewarmed = true


func prewarm_assets_step() -> bool:
	if _assets_prewarmed:
		return true
	var texture_keys: Array = TEXTURE_MANIFEST.keys()
	if _prewarm_asset_index < texture_keys.size():
		var texture_key := str(texture_keys[_prewarm_asset_index])
		var path := str(TEXTURE_MANIFEST[texture_key])
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
			_prewarm_asset_index += 1
			return false
		var result := ProjectResourceLoader.prewarm_texture_threaded_step(path, "", "", ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC, ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS, false, true)
		if not bool(result.get("done", false)):
			return false
		var texture := result.get("texture", null) as Texture2D
		if texture != null:
			_textures[texture_key] = texture
		_prewarm_asset_index += 1
		return false
	_assets_prewarmed = true
	_prewarm_asset_index = 0
	return true


func _texture(texture_key: String) -> Texture2D:
	var value: Variant = _textures.get(texture_key)
	return value if value is Texture2D else null


func reset() -> void:
	_ascension_slots.clear()
	_ascension_slot_draw_models.clear()
	_ascension_cached_layout.clear()
	_ascension_cached_receipt.clear()
	_ascension_model_bound = false
	_ascension_bound_record_hash = 0
	_ascension_bound_locale = ""
	_ascension_bound_catalog_id = 0
	_ascension_layout_view_size = Vector2(-1.0, -1.0)
	_ascension_fusion_name = ""
	_ascension_heading_title = ""
	_ascension_pair_icon_key = ""
	_ascension_empty_text_draw_count = 0
	_ascension_legacy_summary_draw_count = 0
	_last_reveal_draw_receipt = {}
	_last_material_card_draw_receipt.clear()
	_last_confirm_draw_receipt.clear()
	_last_outcome_hover_draw_receipt.clear()
	_last_unified_button_chrome_receipt.clear()


# 절차 드로우 화면의 Control.set_* 대응 seam. null을 주면 카드 셸과 설명
# 박스는 그대로 두고 모든 콘텐츠만 비운다.
func set_ascension_slot(
	index: int,
	name: Variant = null,
	icon: Variant = null,
	desc: Variant = null
) -> void:
	while _ascension_slots.size() < ASCENSION_SLOT_COUNT:
		_ascension_slots.append(_empty_ascension_slot(_ascension_slots.size()))
	if index < 0 or index >= ASCENSION_SLOT_COUNT:
		return
	var icon_id := "" if icon == null else str(icon).strip_edges()
	var occupied := not icon_id.is_empty()
	_ascension_slots[index] = {
		"index": index,
		"occupied": occupied,
		"name": "" if name == null or not occupied else str(name),
		"icon_id": icon_id if occupied else "",
		"description": "" if desc == null or not occupied else str(desc),
	}
	_invalidate_ascension_layout_cache()


func bind_ascension_slots(record: Dictionary, catalog: Object = null) -> Array[Dictionary]:
	_bind_ascension_slots(record, catalog)
	return get_ascension_slots_snapshot()


func _bind_ascension_slots(record: Dictionary, catalog: Object) -> void:
	_ascension_slots.clear()
	for slot_index in range(ASCENSION_SLOT_COUNT):
		set_ascension_slot(slot_index, null, null, null)
	var source_labels := _record_source_labels(record, catalog)
	var payloads := _as_dict(record.get("byproduct_payloads", {}))
	var byproduct_ids := _record_byproduct_ids(record)
	for slot_index in range(mini(ASCENSION_SLOT_COUNT, byproduct_ids.size())):
		var byproduct_id := byproduct_ids[slot_index]
		set_ascension_slot(
			slot_index,
			PerkFusionLocalization.byproduct_name(byproduct_id),
			byproduct_id,
			PerkFusionLocalization.byproduct_detail(
				byproduct_id,
				_as_dict(payloads.get(byproduct_id, {})),
				source_labels
			)
		)
	_ascension_model_bound = true
	_ascension_bound_record_hash = hash(record)
	_ascension_bound_locale = LanguageSettings.get_language()
	_ascension_bound_catalog_id = _catalog_cache_id(catalog)


func get_ascension_slots_snapshot() -> Array[Dictionary]:
	return _ascension_slots.duplicate(true)


func get_last_reveal_draw_receipt() -> Dictionary:
	return _last_reveal_draw_receipt.duplicate(true)


func get_last_material_card_draw_receipt() -> Dictionary:
	return _last_material_card_draw_receipt.duplicate(true)


func get_last_confirm_draw_receipt() -> Dictionary:
	return _last_confirm_draw_receipt.duplicate(true)


func get_last_outcome_hover_draw_receipt() -> Dictionary:
	return _last_outcome_hover_draw_receipt.duplicate(true)


func draw(
	canvas: CanvasItem,
	fusion_snapshot: Dictionary,
	catalog: Object,
	view_size: Vector2,
	icon_renderer: Object = null,
	card_renderer: Object = null,
	button_drawer: Object = null
) -> void:
	_last_material_card_draw_receipt.clear()
	_last_confirm_draw_receipt.clear()
	_last_outcome_hover_draw_receipt.clear()
	if canvas == null or fusion_snapshot.is_empty() or view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var phase: String = str(fusion_snapshot.get("phase", ""))
	if phase not in [PHASE_MATERIALS, PHASE_CONFIRM, PHASE_ANIMATION, PHASE_REVEAL]:
		return
	if phase != PHASE_REVEAL:
		if not _last_reveal_draw_receipt.is_empty():
			_last_reveal_draw_receipt = {}
	var committed_record := _record(fusion_snapshot)
	var is_ascension_result := (
		phase in [PHASE_ANIMATION, PHASE_REVEAL]
		and str(committed_record.get("outcome", "")) == "byproduct"
	)
	var layout: Dictionary
	if is_ascension_result and phase == PHASE_REVEAL:
		# Production reaches this branch with the model already prepared during
		# animation. Direct-reveal fixtures build it once here. Either way, steady
		# reveal frames reuse the cached layout instead of rebuilding arrays and
		# dictionaries inside CanvasItem._draw().
		_ensure_ascension_reveal_model(committed_record, catalog, view_size)
		layout = _ascension_cached_layout
	else:
		layout = _layout_helper.build_layout(fusion_snapshot, view_size)
	if is_ascension_result and phase == PHASE_ANIMATION:
		# The committed result exists throughout animation. Prepare the immutable
		# reveal model there so the first reveal frame only issues draw calls.
		_ensure_ascension_reveal_model(committed_record, catalog, view_size)
	_draw_shell(canvas, layout, view_size)
	match phase:
		PHASE_MATERIALS:
			_draw_materials(
				canvas,
				fusion_snapshot,
				catalog,
				layout,
				icon_renderer,
				card_renderer,
				button_drawer
			)
		PHASE_CONFIRM:
			_draw_confirm(
				canvas,
				fusion_snapshot,
				catalog,
				layout,
				icon_renderer,
				button_drawer
			)
		PHASE_ANIMATION:
			_draw_animation(canvas, fusion_snapshot, catalog, layout)
		PHASE_REVEAL:
			_draw_reveal(canvas, fusion_snapshot, catalog, layout, icon_renderer)


func _draw_shell(canvas: CanvasItem, layout: Dictionary, view_size: Vector2) -> void:
	var panel_rect: Rect2 = _as_rect2(layout.get("panel_rect", Rect2()))
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), BACKDROP_COLOR, true)
	var backdrop_texture: Texture2D = _texture("backdrop")
	if backdrop_texture != null:
		canvas.draw_texture_rect(backdrop_texture, panel_rect, false)
		return
	canvas.draw_rect(panel_rect, PANEL_COLOR, true)
	canvas.draw_rect(panel_rect.grow(4.0), Color(0.55, 0.32, 0.12, 0.24), false, 3.0)
	canvas.draw_rect(panel_rect, PANEL_BORDER_COLOR, false, 2.0)


func _draw_materials(
	canvas: CanvasItem,
	snapshot: Dictionary,
	catalog: Object,
	layout: Dictionary,
	icon_renderer: Object,
	card_renderer: Object = null,
	button_drawer: Object = null
) -> void:
	var panel_rect: Rect2 = _as_rect2(layout.get("panel_rect", Rect2()))
	_draw_heading(canvas, panel_rect, PerkFusionLocalization.text("materials_title"), PerkFusionLocalization.text("materials_subtitle"))
	var candidate_ids: Array = _as_array(snapshot.get("candidate_ids", []))
	var selected_sources: Array = _selected_sources(snapshot)
	var pointer_visual_state := _as_dict(snapshot.get("pointer_visual_state", {}))
	var highlight_index := int(snapshot.get("highlight_index", -1))
	var navigation_focus_active := bool(snapshot.get("navigation_focus_active", true))
	var hover_candidate_index := int(pointer_visual_state.get("hover_candidate_index", -1))
	var pressed_candidate_index := int(pointer_visual_state.get("pressed_candidate_index", -1))
	var candidate_rects: Array = _as_array(layout.get("candidate_rects", []))
	var visible_indices: Array = _as_array(layout.get("visible_candidate_indices", []))
	var card_receipts: Array[Dictionary] = []
	var canonical_card_count := 0
	var fallback_card_count := 0
	var lod_contract := _material_card_lod_contract()
	for index_value in visible_indices:
		var candidate_index: int = int(index_value)
		if candidate_index < 0 or candidate_index >= candidate_ids.size() or candidate_index >= candidate_rects.size():
			continue
		var perk_id: String = str(candidate_ids[candidate_index])
		var selected_order: int = selected_sources.find(perk_id)
		var card_receipt := _draw_material_candidate_card(
			canvas,
			perk_id,
			_as_rect2(candidate_rects[candidate_index]),
			candidate_index == hover_candidate_index,
			navigation_focus_active and candidate_index == highlight_index,
			candidate_index == pressed_candidate_index,
			selected_order,
			catalog,
			icon_renderer,
			card_renderer,
			candidate_index,
			lod_contract
		)
		card_receipts.append(card_receipt)
		if bool(card_receipt.get("canonical_reward_card_spec", false)):
			canonical_card_count += 1
		else:
			fallback_card_count += 1
	_last_material_card_draw_receipt = {
		"layout_source": str(layout.get("candidate_card_spec", "")),
		"card_count": card_receipts.size(),
		"canonical_card_count": canonical_card_count,
		"fallback_card_count": fallback_card_count,
		"cards": card_receipts,
		"highlight_index": highlight_index,
		"navigation_focus_active": navigation_focus_active,
		"pointer_visual_state": pointer_visual_state.duplicate(true),
		"lod_mode": str(lod_contract.get("mode", "normal")),
		"reduced_lod_visible": bool(lod_contract.get("reduced", false)),
	}
	var page_count: int = int(layout.get("page_count", 1))
	if page_count > 1:
		var grid_rect: Rect2 = _as_rect2(layout.get("grid_rect", Rect2()))
		_draw_text_centered(
			canvas,
			PerkFusionLocalization.format("page", [int(layout.get("page_index", 0)) + 1, page_count]),
			Vector2(grid_rect.get_center().x, grid_rect.end.y - 6.0),
			12,
			MUTED_COLOR
		)
	var hover_action := str(pointer_visual_state.get("hover_action", ""))
	var pressed_action := str(pointer_visual_state.get("pressed_action", ""))
	var back_receipt := _draw_button(
		canvas,
		_as_rect2(layout.get("back_rect", Rect2())),
		PerkFusionLocalization.text("cancel"),
		true,
		false,
		"back",
		button_drawer,
		hover_action == "back",
		pressed_action == "back",
		bool(lod_contract.get("reduced", false))
	)
	var confirm_receipt := _draw_button(
		canvas,
		_as_rect2(layout.get("confirm_rect", Rect2())),
		PerkFusionLocalization.text("confirm") if selected_sources.size() == 2 else PerkFusionLocalization.format("selected", [selected_sources.size()]),
		selected_sources.size() == 2,
		true,
		"confirm",
		button_drawer,
		hover_action == "confirm",
		pressed_action == "confirm",
		bool(lod_contract.get("reduced", false))
	)
	_last_material_card_draw_receipt["button_receipts"] = [back_receipt, confirm_receipt]
	var unified_button_route_count := (
		int(bool(back_receipt.get("unified_button_route", false)))
		+ int(bool(confirm_receipt.get("unified_button_route", false)))
	)
	_last_material_card_draw_receipt["unified_button_route_count"] = unified_button_route_count
	# Transitional receipt alias for feedback15 focused seals. Production drawing
	# no longer calls RuntimePerkOverlayRenderer's private button method.
	_last_material_card_draw_receipt["premium_button_route_count"] = unified_button_route_count


func _draw_material_candidate_card(
	canvas: CanvasItem,
	perk_id: String,
	rect: Rect2,
	hovered: bool,
	navigation_focused: bool,
	pressed: bool,
	selected_order: int,
	catalog: Object,
	icon_renderer: Object,
	card_renderer: Object,
	candidate_index: int,
	lod_contract: Dictionary
) -> Dictionary:
	var focus_visible := hovered or navigation_focused
	if card_renderer != null and card_renderer.has_method("draw_tower_node_card"):
		var visual_state := {
			"canonical_reward_card_spec": true,
			"hover_blend": 1.0 if focus_visible else 0.0,
			"pressed": pressed,
			"node_accent": GOLD_COLOR if selected_order >= 0 else ACCENT_COLOR,
			"static_hud_lod": bool(lod_contract.get("static_hud_lod", false)),
			"high_refresh_lod": bool(lod_contract.get("high_refresh_lod", false)),
		}
		var receipt_value: Variant = card_renderer.call(
			"draw_tower_node_card",
			canvas,
			_build_material_card_action(perk_id, catalog),
			rect,
			selected_order >= 0,
			icon_renderer,
			0,
			null,
			visual_state
		)
		if receipt_value is Dictionary:
			var canonical_receipt: Dictionary = (receipt_value as Dictionary).duplicate(true)
			if bool(canonical_receipt.get("canonical_reward_card_spec", false)):
				canonical_receipt["candidate_index"] = candidate_index
				canonical_receipt["perk_id"] = perk_id
				canonical_receipt["card_rect"] = rect
				canonical_receipt["card_renderer_routed"] = true
				canonical_receipt["hovered"] = hovered
				canonical_receipt["navigation_focused"] = navigation_focused
				canonical_receipt["focus_visible"] = focus_visible
				canonical_receipt["pressed"] = pressed
				canonical_receipt["lod_mode"] = str(lod_contract.get("mode", "normal"))
				_draw_selected_order_badge(canvas, rect, selected_order)
				return canonical_receipt

	# Missing or deliberately removed canonical painter remains crash-safe, but
	# the receipt is non-canonical so the focused production seal turns RED.
	_draw_candidate_card(
		canvas,
		perk_id,
		rect,
		focus_visible,
		selected_order,
		catalog,
		icon_renderer,
		{}
	)
	if pressed:
		canvas.draw_rect(rect.grow(-4.0), Color(ACCENT_COLOR, 0.82), false, 3.0)
	return {
		"canonical_reward_card_spec": false,
		"candidate_index": candidate_index,
		"perk_id": perk_id,
		"card_rect": rect,
		"card_renderer_routed": false,
		"hovered": hovered,
		"navigation_focused": navigation_focused,
		"focus_visible": focus_visible,
		"pressed": pressed,
		"lod_mode": str(lod_contract.get("mode", "normal")),
	}


func _build_material_card_action(perk_id: String, catalog: Object) -> Dictionary:
	var choice: Dictionary = {}
	if catalog != null and catalog.has_method("get_perk_data"):
		var data_value: Variant = catalog.call("get_perk_data", perk_id)
		if data_value is Dictionary:
			choice = (data_value as Dictionary).duplicate(true)
	choice["id"] = perk_id
	choice["icon_id"] = perk_id
	choice["name"] = _perk_name(catalog, perk_id)
	var max_level := maxi(1, int(choice.get("max_level", 1)))
	var descriptions_value: Variant = choice.get("descriptions", {})
	var descriptions: Dictionary = (
		descriptions_value as Dictionary
		if descriptions_value is Dictionary
		else {}
	)
	var max_description := str(descriptions.get(
		max_level,
		descriptions.get(str(max_level), "")
	)).strip_edges()
	if max_description.is_empty():
		# Compatibility data without a per-level table still keeps its localized
		# catalog summary. Production perks use descriptions[max_level].
		max_description = str(choice.get("description", "")).strip_edges()
	choice["max_level"] = max_level
	choice["description"] = max_description
	choice["detail"] = ""
	choice["level_text"] = PerkFusionLocalization.text("max_level")
	choice["hide_hover_detail"] = true
	choice["tower_node_strict_text_budget"] = true
	return {
		"id": "perk_fusion:material:%s" % perk_id,
		"label": str(choice.get("name", perk_id)),
		"enabled": true,
		"cost_text": "",
		"payload": {"choice": choice},
	}


func _material_card_lod_contract() -> Dictionary:
	var static_hud_lod := BattleRenderQuality.is_fps_cap_lod_active()
	var high_refresh_lod := BattleRenderQuality.is_high_refresh_lod_active()
	return {
		"mode": (
			"static_hud_lod"
			if static_hud_lod
			else ("high_refresh_lod" if high_refresh_lod else "normal")
		),
		"static_hud_lod": static_hud_lod,
		"high_refresh_lod": high_refresh_lod,
		"reduced": static_hud_lod or high_refresh_lod,
	}


func _draw_confirm(
	canvas: CanvasItem,
	snapshot: Dictionary,
	catalog: Object,
	layout: Dictionary,
	icon_renderer: Object,
	button_drawer: Object = null
) -> void:
	var panel_rect: Rect2 = _as_rect2(layout.get("panel_rect", Rect2()))
	_draw_heading(canvas, panel_rect, PerkFusionLocalization.text("confirm_title"), PerkFusionLocalization.text("confirm_subtitle"))
	var selected_sources: Array = _selected_sources(snapshot)
	var source_previews: Array = _as_array(snapshot.get("source_previews", []))
	var pair_rects: Array = _as_array(layout.get("pair_rects", []))
	var card_receipts: Array[Dictionary] = []
	var painted_text_rows: Array[String] = []
	var legacy_option_row_count := 0
	var legacy_description_row_count := 0
	var clean_card_count := 0
	var preserved_preview_option_count := 0
	var lod_contract := _material_card_lod_contract()
	var pointer_visual_state := _as_dict(snapshot.get("pointer_visual_state", {}))
	for pair_index in range(mini(2, mini(selected_sources.size(), pair_rects.size()))):
		var source_id := str(selected_sources[pair_index])
		var source_preview := _find_source_preview(source_previews, source_id)
		var card_receipt := _draw_confirm_source_scroll(
			canvas,
			source_id,
			_as_rect2(pair_rects[pair_index]),
			pair_index,
			catalog,
			icon_renderer,
			source_preview,
			"scroll_left" if pair_index == 0 else "scroll_right",
			lod_contract
		)
		card_receipts.append(card_receipt)
		if bool(card_receipt.get("clean_confirm_card", false)):
			clean_card_count += 1
		legacy_option_row_count += int(card_receipt.get("legacy_option_row_count", 0))
		legacy_description_row_count += int(card_receipt.get("legacy_description_row_count", 0))
		preserved_preview_option_count += int(card_receipt.get("source_preview_option_count", 0))
		for row_value in _as_array(card_receipt.get("painted_text_rows", [])):
			painted_text_rows.append(str(row_value))
	_last_confirm_draw_receipt = {
		"route": "clean_confirm_scrolls" if clean_card_count == card_receipts.size() else "legacy_confirm_preview",
		"card_count": card_receipts.size(),
		"clean_card_count": clean_card_count,
		"cards": card_receipts,
		"painted_text_rows": painted_text_rows,
		"painted_text_row_count": painted_text_rows.size(),
		"legacy_option_row_count": legacy_option_row_count,
		"legacy_description_row_count": legacy_description_row_count,
		"source_preview_count": source_previews.size(),
		"source_preview_option_count": preserved_preview_option_count,
		"source_preview_data_preserved": source_previews.size() >= card_receipts.size(),
		"pointer_visual_state": pointer_visual_state.duplicate(true),
		"lod_mode": str(lod_contract.get("mode", "normal")),
		"reduced_lod_visible": bool(lod_contract.get("reduced", false)),
	}
	var probability_rect: Rect2 = _as_rect2(layout.get("probability_rect", Rect2()))
	_draw_probabilities(canvas, probability_rect, snapshot, layout)
	_draw_text_centered(
		canvas,
		PerkFusionLocalization.text("irreversible"),
		Vector2(
			probability_rect.get_center().x,
			_as_rect2(layout.get("back_rect", Rect2())).position.y - 24.0
		),
		13,
		Color(0.90, 0.32, 0.22, 1.0)
	)
	var hover_action := str(pointer_visual_state.get("hover_action", ""))
	var pressed_action := str(pointer_visual_state.get("pressed_action", ""))
	var back_receipt := _draw_button(
		canvas,
		_as_rect2(layout.get("back_rect", Rect2())),
		PerkFusionLocalization.text("reselect"),
		true,
		false,
		"back",
		button_drawer,
		hover_action == "back",
		pressed_action == "back",
		bool(lod_contract.get("reduced", false))
	)
	var confirm_receipt := _draw_button(
		canvas,
		_as_rect2(layout.get("confirm_rect", Rect2())),
		PerkFusionLocalization.text("commit"),
		true,
		true,
		"confirm",
		button_drawer,
		hover_action == "confirm",
		pressed_action == "confirm",
		bool(lod_contract.get("reduced", false))
	)
	_last_confirm_draw_receipt["button_receipts"] = [back_receipt, confirm_receipt]
	var unified_button_route_count := (
		int(bool(back_receipt.get("unified_button_route", false)))
		+ int(bool(confirm_receipt.get("unified_button_route", false)))
	)
	_last_confirm_draw_receipt["unified_button_route_count"] = unified_button_route_count
	_last_confirm_draw_receipt["premium_button_route_count"] = unified_button_route_count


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
	if not rect.has_area():
		return {}
	var frame_texture: Texture2D = _texture(frame_texture_key)
	if frame_texture != null:
		canvas.draw_texture_rect(frame_texture, rect, false)
	else:
		canvas.draw_rect(rect, Color(0.91, 0.79, 0.57, 0.98), true)
		canvas.draw_rect(rect, Color(0.38, 0.24, 0.11, 0.92), false, 2.0)
	var content_rect := _scroll_content_rect(rect, frame_texture_key)
	var icon_geometry := _build_confirm_scroll_icon_geometry(content_rect)
	var icon_center: Vector2 = icon_geometry.get("icon_center", content_rect.get_center())
	var medallion_radius := float(icon_geometry.get("icon_medallion_radius", 0.0))
	var outer_radius := float(icon_geometry.get("icon_medallion_outer_radius", 0.0))
	canvas.draw_circle(icon_center, outer_radius, Color(0.16, 0.09, 0.04, 0.96))
	canvas.draw_circle(icon_center, medallion_radius, Color(0.035, 0.025, 0.018, 0.98))
	canvas.draw_arc(icon_center, medallion_radius + 1.0, 0.0, TAU, 36, Color(0.49, 0.31, 0.12, 0.94), 2.0)
	var icon_rect: Rect2 = icon_geometry.get("icon_rect", Rect2())
	_draw_perk_icon(canvas, icon_renderer, perk_id, icon_rect)
	var name := _perk_name(catalog, perk_id)
	_draw_text_fitted_centered(
		canvas,
		name,
		Vector2(content_rect.get_center().x, content_rect.position.y + content_rect.size.y * 0.82),
		17,
		SCROLL_TITLE_INK_COLOR,
		maxf(8.0, content_rect.size.x - 16.0),
		10
	)
	var receipt := {
		"route": "clean_confirm_scroll",
		"clean_confirm_card": true,
		"pair_index": pair_index,
		"perk_id": perk_id,
		"card_rect": rect,
		"content_rect": content_rect,
		"painted_text_rows": [name],
		"painted_text_row_count": 1,
		"polarity_label_drawn": false,
		"scroll_content_center": content_rect.get_center(),
		"legacy_option_row_count": 0,
		"legacy_description_row_count": 0,
		"source_preview_present": not preview.is_empty(),
		"source_preview_option_count": _as_array(preview.get("options", [])).size(),
		"lod_mode": str(lod_contract.get("mode", "normal")),
		"static_hud_lod": bool(lod_contract.get("static_hud_lod", false)),
	}
	receipt.merge(icon_geometry, true)
	return receipt


func _draw_probabilities(
	canvas: CanvasItem,
	rect: Rect2,
	snapshot: Dictionary,
	layout: Dictionary
) -> void:
	var probabilities: Dictionary = _get_probabilities(snapshot)
	var preview: Dictionary = _as_dict(snapshot.get("outcome_preview", {}))
	var core_stabilize_armed := bool(preview.get("core_stabilize_armed", false))
	var column_width := rect.size.x / float(PROBABILITY_COLUMN_COUNT)
	var label_y := rect.position.y + minf(18.0, rect.size.y * 0.10)
	var percent_y := rect.end.y - minf(22.0, rect.size.y * 0.10)
	var display_outcomes: Array[String] = [
		PerkFusionOutcomeRules.OUTCOME_STABLE if core_stabilize_armed else PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		PerkFusionOutcomeRules.OUTCOME_SUCCESS,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT,
	]
	var byproduct_counts: Array[int] = [0, 0, 1, 2, 3]
	var labels: Array[String] = []
	var tooltip_texts: Array[String] = []
	for column in range(PROBABILITY_COLUMN_COUNT):
		labels.append(PerkFusionLocalization.result_grade_display_name(
			display_outcomes[column],
			byproduct_counts[column]
		))
		tooltip_texts.append(PerkFusionLocalization.result_grade_tooltip(
			display_outcomes[column],
			byproduct_counts[column]
		))
	if core_stabilize_armed:
		# The armed core replaces the side-effect lane; it is not the ordinary
		# equanimity grade. Keep the established preview copy and describe the
		# stabilizer itself instead of reusing the equanimity tooltip.
		labels[0] = PerkFusionLocalization.text("prob_core_stable")
		tooltip_texts[0] = PerkFusionLocalization.byproduct_detail("core_stabilize")
	var keys: Array[String] = [
		PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT,
		PerkFusionOutcomeRules.OUTCOME_SUCCESS,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2,
		PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3,
	]
	var side_color := Color(0.52, 0.92, 0.82) if core_stabilize_armed else Color(0.90, 0.32, 0.22)
	var colors: Array[Color] = [side_color, Color(0.34, 0.86, 0.70), GOLD_COLOR, GOLD_COLOR, GOLD_COLOR]
	var texture_keys: Array[String] = [
		"medallion_stable" if core_stabilize_armed else "medallion_side",
		"medallion_stable",
		"medallion_byproduct",
		"medallion_byproduct",
		"medallion_byproduct",
	]
	var medallion_rects: Array = _as_array(layout.get("outcome_medallion_rects", []))
	if medallion_rects.size() != PROBABILITY_COLUMN_COUNT:
		medallion_rects = PerkFusionModalLayout.build_outcome_medallion_rects(rect)
	var hover_index := int(snapshot.get("outcome_hover_index", -1))
	if hover_index < 0 or hover_index >= PROBABILITY_COLUMN_COUNT:
		hover_index = -1
	var outcome_receipts: Array[Dictionary] = []
	var probability_values: Array[float] = []
	var rare_slot_labels: Array[String] = []
	var hovered_medallion_rect := Rect2()
	var hovered_color := Color.WHITE
	for column in range(PROBABILITY_COLUMN_COUNT):
		var percent: float = _as_percent(float(probabilities.get(keys[column], 0.0)))
		probability_values.append(percent)
		var medallion_rect := (
			_as_rect2(medallion_rects[column])
			if column < medallion_rects.size()
			else Rect2()
		)
		var center_x := medallion_rect.get_center().x
		var hovered := column == hover_index
		_draw_text_fitted_centered(
			canvas,
			labels[column],
			Vector2(center_x, label_y),
			14,
			colors[column],
			maxf(1.0, column_width - 4.0),
			9
		)
		if column >= 2:
			var rare_slot_label := _rare_slot_probability_label(preview, column - 1)
			rare_slot_labels.append(rare_slot_label)
			if not rare_slot_label.is_empty():
				_draw_text_fitted_centered(
					canvas,
					rare_slot_label,
					Vector2(center_x, label_y + 15.0),
					11,
					Color(0.95, 0.83, 0.48),
					maxf(1.0, column_width - 4.0),
					7
				)
		else:
			rare_slot_labels.append("")
		var medallion_texture: Texture2D = _texture(texture_keys[column])
		if medallion_texture != null:
			canvas.draw_texture_rect(
				medallion_texture,
				medallion_rect,
				false,
				Color(1.18, 1.12, 0.96, 1.0) if hovered else Color.WHITE
			)
		else:
			_draw_probability_medallion_fallback(
				canvas,
				medallion_rect,
				colors[column].lightened(0.22) if hovered else colors[column]
			)
		_draw_text_centered(
			canvas,
			"%d%%" % int(round(percent)),
			Vector2(center_x, percent_y),
			clampi(int(round(column_width * 0.22)), 15, 22),
			Color.WHITE
		)
		outcome_receipts.append({
			"index": column,
			"internal_probability_key": keys[column],
			"display_outcome": display_outcomes[column],
			"byproduct_count": byproduct_counts[column],
			"display_name": labels[column],
			"tooltip_text": tooltip_texts[column],
			"medallion_rect": medallion_rect,
			"percent": percent,
			"rare_slot_label": rare_slot_labels[column],
			"hovered": hovered,
		})
		if hovered:
			hovered_medallion_rect = medallion_rect
			hovered_color = colors[column]
	var lod_contract := _material_card_lod_contract()
	var hover_receipt: Dictionary = {}
	if hover_index >= 0:
		hover_receipt = _draw_outcome_hover_feedback(
			canvas,
			hovered_medallion_rect,
			rect,
			labels[hover_index],
			tooltip_texts[hover_index],
			hovered_color,
			lod_contract
		)
	_last_outcome_hover_draw_receipt = {
		"route": "layout_outcome_medallions",
		"hit_rect_source": "perk_fusion_modal_layout",
		"medallion_count": medallion_rects.size(),
		"medallion_rects": medallion_rects,
		"outcomes": outcome_receipts,
		"internal_probability_keys": keys,
		"probability_values": probability_values,
		"rare_slot_labels": rare_slot_labels,
		"display_names": labels,
		"hover_index": hover_index,
		"hover_brightness_visible": hover_index >= 0,
		"hover_border_visible": bool(hover_receipt.get("hover_border_visible", false)),
		"hover_internal_glow_visible": bool(hover_receipt.get("hover_internal_glow_visible", false)),
		"tooltip_visible": bool(hover_receipt.get("tooltip_visible", false)),
		"tooltip_text": str(hover_receipt.get("tooltip_text", "")),
		"tooltip_rows": _as_array(hover_receipt.get("tooltip_rows", [])),
		"tooltip_rect": _as_rect2(hover_receipt.get("tooltip_rect", Rect2())),
		"lod_mode": str(lod_contract.get("mode", "normal")),
		"reduced_lod_visible": bool(lod_contract.get("reduced", false)),
	}


func _draw_outcome_hover_feedback(
	canvas: CanvasItem,
	medallion_rect: Rect2,
	probability_rect: Rect2,
	_display_name: String,
	tooltip_text: String,
	accent: Color,
	lod_contract: Dictionary
) -> Dictionary:
	if not medallion_rect.has_area() or tooltip_text.is_empty():
		return {}
	# UI-008: pointer feedback stays inside the medallion silhouette. The former
	# rectangular outlines leaked into transparent corners and read as a debug
	# focus box in the live capture.
	var glow_center := medallion_rect.get_center()
	var glow_radius := minf(medallion_rect.size.x, medallion_rect.size.y) * 0.34
	canvas.draw_circle(glow_center, glow_radius, Color(accent, 0.13))
	canvas.draw_circle(glow_center, glow_radius * 0.62, Color(1.0, 0.94, 0.70, 0.10))
	var tooltip_layout := _build_outcome_tooltip_layout(
		tooltip_text,
		probability_rect,
		medallion_rect.get_center().x
	)
	var tooltip_rect: Rect2 = tooltip_layout.get("rect", Rect2())
	var tooltip_rows: Array = _as_array(tooltip_layout.get("rows", []))
	var font_size := int(tooltip_layout.get("font_size", 11))
	canvas.draw_rect(tooltip_rect, Color(0.035, 0.023, 0.015, 0.98), true)
	canvas.draw_rect(tooltip_rect, Color(accent, 0.92), false, 2.0)
	for row_index in range(tooltip_rows.size()):
		_draw_text_fitted_centered(
			canvas,
			str(tooltip_rows[row_index]),
			Vector2(
				tooltip_rect.get_center().x,
				tooltip_rect.position.y + 15.0 + float(row_index) * 15.0
			),
			font_size,
			Color(0.96, 0.91, 0.81, 1.0),
			maxf(8.0, tooltip_rect.size.x - 20.0),
			9
		)
	return {
		"tooltip_visible": true,
		"hover_border_visible": false,
		"hover_internal_glow_visible": true,
		"hover_internal_glow_rect": Rect2(
			glow_center - Vector2.ONE * glow_radius,
			Vector2.ONE * glow_radius * 2.0
		),
		"tooltip_text": tooltip_text,
		"tooltip_rows": tooltip_rows,
		"tooltip_rect": tooltip_rect,
		"static_hud_lod": bool(lod_contract.get("static_hud_lod", false)),
	}


func _build_outcome_tooltip_layout(
	tooltip_text: String,
	probability_rect: Rect2,
	anchor_x: float
) -> Dictionary:
	var tooltip_width := minf(420.0, maxf(180.0, probability_rect.size.x - 8.0))
	var font_size := 12
	var rows := _wrap_outcome_tooltip_rows(
		tooltip_text,
		font_size,
		maxf(8.0, tooltip_width - 20.0)
	)
	while rows.size() > 4 and font_size > 9:
		font_size -= 1
		rows = _wrap_outcome_tooltip_rows(
			tooltip_text,
			font_size,
			maxf(8.0, tooltip_width - 20.0)
		)
	var tooltip_height := maxf(36.0, 14.0 + float(rows.size()) * 15.0)
	var tooltip_x := clampf(
		anchor_x - tooltip_width * 0.5,
		probability_rect.position.x,
		probability_rect.end.x - tooltip_width
	)
	return {
		"rect": Rect2(
			Vector2(
				tooltip_x,
				maxf(8.0, probability_rect.position.y - tooltip_height - 8.0)
			),
			Vector2(tooltip_width, tooltip_height)
		),
		"rows": rows,
		"font_size": font_size,
	}


func _wrap_outcome_tooltip_rows(
	text_value: String,
	font_size: int,
	max_width: float
) -> Array[String]:
	var result: Array[String] = []
	var words := text_value.split(" ", false)
	var current := ""
	var font := _get_font()
	for word_value in words:
		var word := str(word_value)
		var candidate := word if current.is_empty() else "%s %s" % [current, word]
		if (
			current.is_empty()
			or font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x <= max_width
		):
			current = candidate
			continue
		result.append(current)
		current = word
	if not current.is_empty():
		result.append(current)
	if result.is_empty() and not text_value.is_empty():
		result.append(text_value)
	return result


func _draw_probability_medallion_fallback(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.42
	canvas.draw_circle(center, radius, Color(0.035, 0.023, 0.015, 0.92))
	canvas.draw_arc(center, radius, 0.0, TAU, 48, Color(color, 0.82), 2.4)
	canvas.draw_arc(center, radius * 0.68, 0.0, TAU, 40, Color(color, 0.48), 1.4)


# CB3 degraded 폴백 계약: 콜드부트 호스트가 트리에서 부팅 중이면 비주얼은
# 호스트가 그리고(같은 프레임 이중 드로 방지), 여기 즉시모드는 호스트
# 부재/미프리웜에서만 그린다 — 무크래시 폴백.
func _draw_animation(
	canvas: CanvasItem,
	snapshot: Dictionary,
	catalog: Object,
	layout: Dictionary
) -> void:
	var panel_rect: Rect2 = _as_rect2(layout.get("panel_rect", Rect2()))
	_draw_heading(canvas, panel_rect, PerkFusionLocalization.text("animation_title"), PerkFusionLocalization.text("animation_subtitle"))
	if bool(snapshot.get("cold_boot_host_live", false)):
		return
	var result_rect: Rect2 = _as_rect2(layout.get("result_rect", Rect2()))
	var center: Vector2 = result_rect.get_center()
	var progress: float = _animation_progress(snapshot)
	var orbit_radius: float = minf(result_rect.size.x, result_rect.size.y) * 0.22 * (1.0 - progress)
	var selected_sources: Array = _selected_sources(snapshot)
	var left_name: String = _perk_name(catalog, str(selected_sources[0]) if selected_sources.size() > 0 else PerkFusionLocalization.text("material_a"))
	var right_name: String = _perk_name(catalog, str(selected_sources[1]) if selected_sources.size() > 1 else PerkFusionLocalization.text("material_b"))
	var left_center := center + Vector2(-orbit_radius, 0.0)
	var right_center := center + Vector2(orbit_radius, 0.0)
	var pulse: float = 0.5 + 0.5 * sin(progress * TAU * 4.0)
	canvas.draw_line(left_center, right_center, Color(0.30, 0.84, 0.74, 0.35 + 0.35 * progress), 3.0)
	canvas.draw_circle(left_center, 28.0 + 5.0 * pulse, Color(0.30, 0.84, 0.74, 0.75))
	canvas.draw_circle(right_center, 28.0 + 5.0 * (1.0 - pulse), Color(1.0, 0.79, 0.27, 0.75))
	for ring_index in range(3):
		var ring_radius: float = 42.0 + float(ring_index) * 22.0 + progress * 24.0
		canvas.draw_arc(
			center,
			ring_radius,
			-progress * TAU * (1.0 + float(ring_index) * 0.25),
			-progress * TAU * (1.0 + float(ring_index) * 0.25) + PI * 1.35,
			28,
			Color(0.30 + 0.08 * float(ring_index), 0.84, 0.74, 0.68 - float(ring_index) * 0.12),
			2.0
		)
	for spark_index in range(8):
		var angle: float = TAU * float(spark_index) / 8.0 + progress * TAU * 1.7
		var spark_pos: Vector2 = center + Vector2.from_angle(angle) * (62.0 + 26.0 * pulse)
		canvas.draw_circle(spark_pos, 2.0 + float(spark_index % 3), Color(0.74, 0.96, 0.86, 0.86))
	_draw_text_centered(canvas, left_name, center + Vector2(-145.0, 118.0), 14, MUTED_COLOR)
	_draw_text_centered(canvas, right_name, center + Vector2(145.0, 118.0), 14, MUTED_COLOR)
	_draw_text_centered(canvas, "%d%%" % int(round(progress * 100.0)), center + Vector2(0.0, 154.0), 18, Color.WHITE)
	_draw_text_centered(
		canvas,
		PerkFusionLocalization.text("skip"),
		_as_rect2(layout.get("confirm_rect", Rect2())).get_center(),
		13,
		MUTED_COLOR
	)


func _draw_reveal(
	canvas: CanvasItem,
	snapshot: Dictionary,
	catalog: Object,
	layout: Dictionary,
	icon_renderer: Object
) -> void:
	var record: Dictionary = _record(snapshot)
	var outcome: String = str(record.get("outcome", "success"))
	if outcome == "byproduct":
		_draw_ascension_reveal(canvas, record, catalog, layout, icon_renderer)
		return
	_draw_standard_reveal(canvas, record, outcome, catalog, layout, icon_renderer)


func _draw_standard_reveal(
	canvas: CanvasItem,
	record: Dictionary,
	outcome: String,
	catalog: Object,
	layout: Dictionary,
	icon_renderer: Object
) -> void:
	var panel_rect: Rect2 = _as_rect2(layout.get("panel_rect", Rect2()))
	var outcome_title: String = _outcome_title(
		outcome,
		_record_byproduct_ids(record).size()
	)
	var subtitle: String = PerkFusionLocalization.text("reveal_subtitle")
	if outcome == "stable":
		subtitle = PerkFusionLocalization.text("stable_subtitle")
	_draw_heading(canvas, panel_rect, outcome_title, subtitle)
	if str(_last_reveal_draw_receipt.get("mode", "")) != "standard":
		_last_reveal_draw_receipt = {
			"phase": PHASE_REVEAL,
			"mode": "standard",
			"slot_count": 0,
			"slots": [],
		}

	var result_rect: Rect2 = _as_rect2(layout.get("result_rect", Rect2()))
	var sources: Array = _as_array(record.get("sources", []))
	var source_names: Array[String] = []
	for source_value in sources.slice(0, mini(2, sources.size())):
		source_names.append(_perk_name(catalog, str(source_value)))
	var pair_text: String = " + ".join(source_names) if not source_names.is_empty() else PerkFusionLocalization.text("fusion_default")
	var icon_size := clampf(minf(result_rect.size.x, result_rect.size.y) * 0.16, 48.0, 76.0)
	var icon_rect := Rect2(
		Vector2(result_rect.get_center().x - icon_size * 0.5, result_rect.position.y + 10.0),
		Vector2(icon_size, icon_size)
	)
	canvas.draw_rect(icon_rect.grow(4.0), Color(0.045, 0.028, 0.018, 0.96), true)
	canvas.draw_rect(icon_rect.grow(4.0), GOLD_COLOR, false, 2.0)
	_draw_perk_icon(
		canvas,
		icon_renderer,
		PerkFusionIconKey.build(
			str(record.get("fusion_id", "")),
			int(record.get("created_revision", 0)),
			sources
		),
		icon_rect
	)
	_draw_text_centered(canvas, pair_text, Vector2(result_rect.get_center().x, icon_rect.end.y + 25.0), 21, Color.WHITE)

	var line_y: float = icon_rect.end.y + 55.0
	var byproduct_ids := _record_byproduct_ids(record)
	if not byproduct_ids.is_empty():
		var byproduct_row_y := icon_rect.end.y + 37.0
		line_y = maxf(
			line_y,
			byproduct_row_y + _draw_byproduct_icon_row(
				canvas,
				icon_renderer,
				byproduct_ids,
				result_rect,
				byproduct_row_y
			)
		)
	var lines: Array[String] = _result_lines(record, outcome, catalog)
	var max_visible_lines := mini(
		MAX_RESULT_LINES,
		maxi(1, int(floor((result_rect.end.y - line_y - 8.0) / 25.0)))
	)
	for line_index in range(mini(max_visible_lines, lines.size())):
		_draw_text_centered(
			canvas,
			_limit_line(lines[line_index], MAX_LINE_CHARS),
			Vector2(result_rect.get_center().x, line_y + float(line_index) * 25.0),
			15,
			GOLD_COLOR if lines[line_index].begins_with(PerkFusionLocalization.text("prob_byproduct")) else MUTED_COLOR
		)
	_draw_text_centered(
		canvas,
		PerkFusionLocalization.text("continue"),
		_as_rect2(layout.get("confirm_rect", Rect2())).get_center(),
		14,
		Color(0.94, 0.88, 0.74, 1.0)
	)


func _ensure_ascension_reveal_model(
	record: Dictionary,
	catalog: Object,
	view_size: Vector2,
	provided_layout: Dictionary = {}
) -> void:
	var record_hash := hash(record)
	var locale := LanguageSettings.get_language()
	var catalog_id := _catalog_cache_id(catalog)
	var model_changed := (
		not _ascension_model_bound
		or record_hash != _ascension_bound_record_hash
		or locale != _ascension_bound_locale
		or catalog_id != _ascension_bound_catalog_id
	)
	if model_changed:
		_bind_ascension_slots(record, catalog)
		var sources := _as_array(record.get("sources", []))
		var source_names: Array[String] = []
		for source_value in sources.slice(0, mini(2, sources.size())):
			source_names.append(_perk_name(catalog, str(source_value)))
		_ascension_fusion_name = (
			" + ".join(source_names)
			if not source_names.is_empty()
			else PerkFusionLocalization.text("fusion_default")
		)
		_ascension_heading_title = _outcome_title(
			str(record.get("outcome", "byproduct")),
			_record_byproduct_ids(record).size()
		)
		_ascension_pair_icon_key = PerkFusionIconKey.build(
			str(record.get("fusion_id", "")),
			int(record.get("created_revision", 0)),
			sources
		)
	if (
		not model_changed
		and not _ascension_cached_layout.is_empty()
		and _ascension_layout_view_size == view_size
	):
		return
	var reveal_layout := provided_layout
	if not reveal_layout.has("ascension_card_band_rect"):
		reveal_layout = _layout_helper.build_layout(
			{
				"phase": PHASE_REVEAL,
				"committed_record": record,
			},
			view_size
		)
	_prepare_ascension_layout_cache(reveal_layout, view_size)


func _prepare_ascension_layout_cache(layout: Dictionary, view_size: Vector2) -> void:
	var panel_rect := _as_rect2(layout.get("panel_rect", Rect2()))
	var main_icon_rect := _as_rect2(layout.get("ascension_main_icon_rect", Rect2()))
	var slot_row_rect := _as_rect2(layout.get("ascension_card_band_rect", Rect2()))
	var continue_rect := _as_rect2(layout.get("ascension_continue_rect", Rect2()))
	var source_slot_rects := _as_array(layout.get("ascension_slot_rects", []))
	var source_slot_sections := _as_array(layout.get("ascension_slot_sections", []))
	var slot_rects: Array[Rect2] = []
	var slot_sections: Array[Dictionary] = []
	var slot_receipts: Array[Dictionary] = []
	var filled_count := 0
	var slot_ids: Array[String] = []
	_ascension_slot_draw_models.clear()
	for slot_index in range(ASCENSION_SLOT_COUNT):
		var slot := (
			_ascension_slots[slot_index]
			if slot_index < _ascension_slots.size()
			else _empty_ascension_slot(slot_index)
		)
		var card_rect := (
			_as_rect2(source_slot_rects[slot_index])
			if slot_index < source_slot_rects.size()
			else Rect2()
		)
		var sections := (
			_as_dict(source_slot_sections[slot_index])
			if slot_index < source_slot_sections.size()
			else {}
		)
		var name_rect := _as_rect2(sections.get("name_rect", Rect2()))
		var icon_rect := _as_rect2(sections.get("icon_rect", Rect2()))
		var description_rect := _as_rect2(sections.get("description_rect", Rect2()))
		var description_layout := _build_ascension_description_layout(
			str(slot.get("description", "")),
			description_rect.grow(-9.0)
		)
		var slot_draw_model := {
			"name_fit": _fit_text_layout(
				str(slot.get("name", "")),
				ASCENSION_SLOT_NAME_FONT_SIZE,
				maxf(1.0, name_rect.size.x - 12.0),
				13
			),
			"description_layout": description_layout,
		}
		_ascension_slot_draw_models.append(slot_draw_model)
		slot_rects.append(card_rect)
		slot_sections.append({
			"name_rect": name_rect,
			"icon_rect": icon_rect,
			"description_rect": description_rect,
		})
		var receipt := slot.duplicate(true)
		receipt["card_rect"] = card_rect
		receipt["name_rect"] = name_rect
		receipt["icon_rect"] = icon_rect
		receipt["description_rect"] = description_rect
		receipt["description_fits"] = bool(description_layout.get("fits", true))
		receipt["description_line_count"] = int(description_layout.get("line_count", 0))
		receipt["description_drawn_line_count"] = int(description_layout.get("drawn_line_count", 0))
		receipt["description_font_size"] = int(description_layout.get("font_size", ASCENSION_DESCRIPTION_FONT_SIZE))
		slot_receipts.append(receipt)
		if bool(slot.get("occupied", false)):
			filled_count += 1
			slot_ids.append(str(slot.get("icon_id", "")))

	var heading_title := (
		_ascension_heading_title
		if not _ascension_heading_title.is_empty()
		else PerkFusionLocalization.text("outcome_byproduct")
	)
	var heading_subtitle := PerkFusionLocalization.text("reveal_subtitle")
	var result_rect := _as_rect2(layout.get("result_rect", Rect2()))
	var legacy_icon_size := clampf(
		minf(result_rect.size.x, result_rect.size.y) * 0.16,
		LEGACY_REVEAL_ICON_MIN_SIZE,
		LEGACY_REVEAL_ICON_MAX_SIZE
	)
	var header_icon_rect := _as_rect2(layout.get("ascension_header_icon_rect", Rect2()))
	var glyph_center := header_icon_rect.get_center()
	var glyph_radius := minf(header_icon_rect.size.x, header_icon_rect.size.y) * 0.46
	var glyph_diamond_radius := glyph_radius * 0.38
	var glyph_diamond := PackedVector2Array([
		glyph_center + Vector2(0.0, -glyph_diamond_radius),
		glyph_center + Vector2(glyph_diamond_radius, 0.0),
		glyph_center + Vector2(0.0, glyph_diamond_radius),
		glyph_center + Vector2(-glyph_diamond_radius, 0.0),
	])
	var glyph_outline := PackedVector2Array([
		glyph_diamond[0], glyph_diamond[1], glyph_diamond[2],
		glyph_diamond[3], glyph_diamond[0],
	])
	var fusion_name_fit := _fit_text_layout(
		_ascension_fusion_name,
		ASCENSION_PAIR_NAME_FONT_SIZE,
		panel_rect.size.x * 0.76,
		18
	)
	var header_text_fit := _fit_text_layout(
		PerkFusionLocalization.text("result_byproduct"),
		ASCENSION_HEADER_FONT_SIZE,
		panel_rect.size.x * 0.38,
		14
	)
	var pair_name_center := (
		layout.get("ascension_pair_name_center", panel_rect.get_center()) as Vector2
	)
	var header_text_center := (
		layout.get("ascension_header_text_center", panel_rect.get_center()) as Vector2
	)
	var header_glyph_outer_radius := glyph_radius * 1.12
	var header_glyph_bounds := Rect2(
		glyph_center - Vector2.ONE * header_glyph_outer_radius,
		Vector2.ONE * header_glyph_outer_radius * 2.0
	)
	var header_text_bounds := _fitted_text_draw_bounds(header_text_fit, header_text_center)
	var header_content_bounds := header_glyph_bounds.merge(header_text_bounds)
	var initial_pair_bounds := _fitted_text_draw_bounds(fusion_name_fit, pair_name_center)
	var pair_top_offset := initial_pair_bounds.position.y - pair_name_center.y
	var pair_bottom_offset := initial_pair_bounds.end.y - pair_name_center.y
	var minimum_pair_center_y := (
		main_icon_rect.end.y + ASCENSION_MAIN_PAIR_MIN_GAP - pair_top_offset
	)
	var maximum_pair_center_y := (
		header_content_bounds.position.y - ASCENSION_PAIR_HEADER_MIN_GAP - pair_bottom_offset
	)
	pair_name_center.y = (
		clampf(pair_name_center.y, minimum_pair_center_y, maximum_pair_center_y)
		if minimum_pair_center_y <= maximum_pair_center_y
		else maximum_pair_center_y
	)
	var pair_name_bounds := _fitted_text_draw_bounds(fusion_name_fit, pair_name_center)
	var pair_header_vertical_gap := header_content_bounds.position.y - pair_name_bounds.end.y
	var heading_subtitle_fit := _fit_text_layout(
		heading_subtitle,
		ASCENSION_SUBTITLE_FONT_SIZE,
		panel_rect.size.x * 0.72,
		maxi(9, ASCENSION_SUBTITLE_FONT_SIZE - 6)
	)
	var heading_subtitle_center := Vector2(
		panel_rect.get_center().x,
		panel_rect.position.y + minf(
			HEADING_SUBTITLE_CENTER_Y,
			panel_rect.size.y * HEADING_SUBTITLE_CENTER_Y_FRAC
		)
	)
	var heading_subtitle_bounds := _fitted_text_draw_bounds(
		heading_subtitle_fit,
		heading_subtitle_center
	)
	var subtitle_icon_vertical_gap := main_icon_rect.position.y - heading_subtitle_bounds.end.y
	var icon_pair_vertical_gap := pair_name_bounds.position.y - main_icon_rect.end.y
	_ascension_cached_layout = {
		"panel_rect": panel_rect,
		"heading_layout": _heading_layout(panel_rect, heading_title, ASCENSION_TITLE_FONT_SIZE),
		"heading_subtitle_fit": heading_subtitle_fit,
		"heading_subtitle_bounds": heading_subtitle_bounds,
		"main_icon_rect": main_icon_rect,
		"pair_name_center": pair_name_center,
		"pair_name_bounds": pair_name_bounds,
		"subtitle_icon_vertical_gap": subtitle_icon_vertical_gap,
		"icon_pair_vertical_gap": icon_pair_vertical_gap,
		"fusion_name_fit": fusion_name_fit,
		"header_icon_rect": header_icon_rect,
		"header_glyph_bounds": header_glyph_bounds,
		"header_glyph_diamond": glyph_diamond,
		"header_glyph_outline": glyph_outline,
		"header_text_center": header_text_center,
		"header_text_bounds": header_text_bounds,
		"header_text_fit": header_text_fit,
		"slot_row_rect": slot_row_rect,
		"slot_rects": slot_rects,
		"slot_sections": slot_sections,
		"continue_rect": continue_rect,
		"continue_text_fit": _fit_text_layout(
			PerkFusionLocalization.text("continue"),
			16,
			maxf(20.0, continue_rect.size.x - 12.0),
			12
		),
	}
	_ascension_cached_receipt = {
		"phase": PHASE_REVEAL,
		"mode": "ascension",
		"fusion_name": _ascension_fusion_name,
		"panel_rect": panel_rect,
		"result_icon_rect": main_icon_rect,
		"pair_name_bounds": pair_name_bounds,
		"heading_subtitle_bounds": heading_subtitle_bounds,
		"subtitle_icon_vertical_gap": subtitle_icon_vertical_gap,
		"icon_pair_vertical_gap": icon_pair_vertical_gap,
		"header_glyph_bounds": header_glyph_bounds,
		"header_text_bounds": header_text_bounds,
		"pair_header_vertical_gap": pair_header_vertical_gap,
		"slot_row_rect": slot_row_rect,
		"continue_rect": continue_rect,
		"slots": slot_receipts,
		"slot_count": ASCENSION_SLOT_COUNT,
		"filled_count": filled_count,
		"empty_count": ASCENSION_SLOT_COUNT - filled_count,
		"empty_text_draw_count": 0,
		"legacy_summary_draw_count": 0,
		"metrics_source": "draw_helper_counters",
		"legacy_summary_route": "excluded_by_ascension_branch",
		"slot_ids": slot_ids,
		# The game-coordinate screen is the canonical 760-wide playfield; outer
		# pillar/letterbox space in a 2020-wide window is not part of this modal.
		"card_band_width_ratio": slot_row_rect.size.x / 760.0,
		"card_band_view_width_ratio": (
			slot_row_rect.size.x / view_size.x if view_size.x > 0.0 else 0.0
		),
		"card_band_panel_width_ratio": (
			slot_row_rect.size.x / panel_rect.size.x
			if panel_rect.size.x > 0.0
			else 0.0
		),
		"main_icon_scale_vs_legacy": (
			minf(main_icon_rect.size.x, main_icon_rect.size.y) / legacy_icon_size
			if legacy_icon_size > 0.0
			else 0.0
		),
	}
	_ascension_layout_view_size = view_size


func _build_ascension_description_layout(text: String, rect: Rect2) -> Dictionary:
	if text.is_empty() or not rect.has_area():
		return {
			"draw_lines": [],
			"draw_entries": [],
			"font_size": ASCENSION_DESCRIPTION_FONT_SIZE,
			"line_height": float(ASCENSION_DESCRIPTION_FONT_SIZE + 2),
			"line_count": 0,
			"drawn_line_count": 0,
			"fits": true,
		}
	var font := _get_font()
	var chosen_font_size := ASCENSION_DESCRIPTION_MIN_FONT_SIZE
	var chosen_lines: Array[String] = []
	var chosen_line_height := maxf(
		font.get_height(ASCENSION_DESCRIPTION_MIN_FONT_SIZE) + 2.0,
		float(ASCENSION_DESCRIPTION_MIN_FONT_SIZE + 2)
	)
	var fits := false
	for candidate_font_size in range(
		ASCENSION_DESCRIPTION_FONT_SIZE,
		ASCENSION_DESCRIPTION_MIN_FONT_SIZE - 1,
		-1
	):
		var candidate_lines := _wrap_text_pixels(text, candidate_font_size, rect.size.x)
		var candidate_line_height := maxf(
			font.get_height(candidate_font_size) + 2.0,
			float(candidate_font_size + 2)
		)
		var width_fits := true
		for line: String in candidate_lines:
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, candidate_font_size).x > rect.size.x + 0.5:
				width_fits = false
				break
		chosen_font_size = candidate_font_size
		chosen_lines = candidate_lines
		chosen_line_height = candidate_line_height
		if width_fits and float(candidate_lines.size()) * candidate_line_height <= rect.size.y + 0.5:
			fits = true
			break
	var draw_lines: Array[String] = chosen_lines.duplicate()
	if not fits:
		var max_draw_lines := maxi(0, int(floor((rect.size.y + 0.5) / chosen_line_height)))
		if draw_lines.size() > max_draw_lines:
			draw_lines.resize(max_draw_lines)
	var draw_entries: Array[Dictionary] = []
	var block_height := float(draw_lines.size()) * chosen_line_height
	var first_line_top := rect.position.y + maxf(0.0, (rect.size.y - block_height) * 0.5)
	for line_index in range(draw_lines.size()):
		var line := draw_lines[line_index]
		var line_size := font.get_string_size(
			line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, chosen_font_size
		)
		var line_top := first_line_top + float(line_index) * chosen_line_height
		var baseline := Vector2(
			rect.get_center().x - line_size.x * 0.5,
			line_top + maxf(0.0, (chosen_line_height - font.get_height(chosen_font_size)) * 0.5)
			+ font.get_ascent(chosen_font_size)
		)
		if (
			line_size.x <= rect.size.x + 0.5
			and baseline.y + font.get_descent(chosen_font_size) <= rect.end.y + 0.5
		):
			draw_entries.append({"text": line, "baseline": baseline})
	return {
		"draw_lines": draw_lines,
		"draw_entries": draw_entries,
		"font_size": chosen_font_size,
		"line_height": chosen_line_height,
		"line_count": chosen_lines.size(),
		"drawn_line_count": draw_entries.size(),
		"fits": fits,
	}


func _invalidate_ascension_layout_cache() -> void:
	_ascension_slot_draw_models.clear()
	_ascension_cached_layout.clear()
	_ascension_cached_receipt.clear()
	_ascension_layout_view_size = Vector2(-1.0, -1.0)
	if str(_last_reveal_draw_receipt.get("mode", "")) == "ascension":
		_last_reveal_draw_receipt = {}


func _catalog_cache_id(catalog: Object) -> int:
	return catalog.get_instance_id() if catalog != null else 0


func _draw_ascension_reveal(
	canvas: CanvasItem,
	record: Dictionary,
	catalog: Object,
	layout: Dictionary,
	icon_renderer: Object
) -> void:
	if _ascension_cached_layout.is_empty():
		var panel_fallback := _as_rect2(layout.get("panel_rect", Rect2()))
		_ensure_ascension_reveal_model(
			record,
			catalog,
			Vector2(
				panel_fallback.size.x + panel_fallback.position.x * 2.0,
				panel_fallback.size.y + panel_fallback.position.y * 2.0
			),
			layout
		)
	var cached_layout := _ascension_cached_layout
	var panel_rect := _as_rect2(cached_layout.get("panel_rect", Rect2()))
	_draw_heading_prepared(
		canvas,
		panel_rect,
		cached_layout["heading_layout"] as Dictionary,
		cached_layout["heading_subtitle_fit"] as Dictionary
	)
	var main_icon_rect := _as_rect2(cached_layout.get("main_icon_rect", Rect2()))
	for glow_step in range(3, 0, -1):
		canvas.draw_rect(
			main_icon_rect.grow(float(glow_step) * 4.0),
			Color(GOLD_COLOR, 0.025 + float(4 - glow_step) * 0.018),
			false,
			2.0
		)
	canvas.draw_rect(main_icon_rect.grow(5.0), Color(0.045, 0.028, 0.018, 0.97), true)
	canvas.draw_rect(main_icon_rect.grow(5.0), Color(GOLD_COLOR, 0.92), false, 2.2)
	_draw_perk_icon(
		canvas,
		icon_renderer,
		_ascension_pair_icon_key,
		main_icon_rect
	)
	_draw_fitted_layout_centered(
		canvas,
		cached_layout["fusion_name_fit"] as Dictionary,
		cached_layout.get("pair_name_center", panel_rect.get_center()) as Vector2,
		Color(0.98, 0.93, 0.82, 1.0)
	)

	var header_icon_rect := _as_rect2(cached_layout.get("header_icon_rect", Rect2()))
	_draw_ascension_glyph(
		canvas,
		header_icon_rect,
		cached_layout["header_glyph_diamond"] as PackedVector2Array,
		cached_layout["header_glyph_outline"] as PackedVector2Array
	)
	_draw_fitted_layout_centered(
		canvas,
		cached_layout["header_text_fit"] as Dictionary,
		cached_layout.get("header_text_center", panel_rect.get_center()) as Vector2,
		Color(0.93, 0.87, 0.75, 1.0)
	)

	var slot_rects: Array = cached_layout["slot_rects"]
	var slot_sections: Array = cached_layout["slot_sections"]
	_ascension_empty_text_draw_count = 0
	_ascension_legacy_summary_draw_count = 0
	for slot_index in range(ASCENSION_SLOT_COUNT):
		var slot: Dictionary = _ascension_slots[slot_index]
		var draw_model: Dictionary = _ascension_slot_draw_models[slot_index]
		var card_rect := _as_rect2(slot_rects[slot_index])
		var sections: Dictionary = slot_sections[slot_index]
		var slot_text_draw_count := _draw_ascension_slot(
			canvas,
			slot,
			draw_model,
			card_rect,
			sections,
			icon_renderer
		)
		if not bool(slot.get("occupied", false)):
			_ascension_empty_text_draw_count += slot_text_draw_count

	var continue_rect := _as_rect2(cached_layout.get("continue_rect", Rect2()))
	_draw_fitted_layout_centered(
		canvas,
		cached_layout["continue_text_fit"] as Dictionary,
		continue_rect.get_center(),
		Color(0.94, 0.88, 0.74, 1.0)
	)
	# These values come from the actual draw helpers above. The cached receipt
	# itself is only constructed when the model or layout key changes.
	_ascension_cached_receipt["empty_text_draw_count"] = _ascension_empty_text_draw_count
	_ascension_cached_receipt["legacy_summary_draw_count"] = _ascension_legacy_summary_draw_count
	_last_reveal_draw_receipt = _ascension_cached_receipt


func _draw_ascension_glyph(
	canvas: CanvasItem,
	rect: Rect2,
	diamond: PackedVector2Array,
	outline: PackedVector2Array
) -> void:
	if not rect.has_area():
		return
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.46
	var blue := Color(0.43, 0.64, 1.0, 0.82)
	canvas.draw_circle(center, radius * 1.12, Color(0.018, 0.038, 0.09, 0.92))
	canvas.draw_arc(center, radius, 0.0, TAU, 32, blue, 1.5)
	canvas.draw_arc(center, radius * 0.63, -PI * 0.78, PI * 0.22, 18, Color(0.58, 0.74, 1.0, 0.76), 1.35)
	canvas.draw_colored_polygon(diamond, Color(0.20, 0.38, 0.78, 0.54))
	canvas.draw_polyline(outline, Color(0.68, 0.80, 1.0, 0.88), 1.15)
	canvas.draw_circle(center, maxf(1.25, radius * 0.10), Color(0.78, 0.87, 1.0, 0.92))


func _draw_ascension_slot(
	canvas: CanvasItem,
	slot: Dictionary,
	draw_model: Dictionary,
	card_rect: Rect2,
	sections: Dictionary,
	icon_renderer: Object
) -> int:
	if not card_rect.has_area():
		return 0
	var occupied := bool(slot.get("occupied", false))
	var border_color := Color(0.91, 0.69, 0.27, 0.94) if occupied else Color(0.31, 0.27, 0.22, 0.72)
	var fill_color := Color(0.052, 0.035, 0.024, 0.965) if occupied else Color(0.034, 0.031, 0.028, 0.94)
	if occupied:
		canvas.draw_rect(card_rect.grow(5.0), Color(GOLD_COLOR, 0.085), false, 4.0)
		canvas.draw_rect(card_rect.grow(2.5), Color(GOLD_COLOR, 0.12), false, 2.5)
	canvas.draw_rect(card_rect, fill_color, true)
	canvas.draw_rect(card_rect, border_color, false, 1.8 if occupied else 1.2)
	var name_rect := _as_rect2(sections.get("name_rect", Rect2()))
	var icon_area_rect := _as_rect2(sections.get("icon_rect", Rect2()))
	var description_rect := _as_rect2(sections.get("description_rect", Rect2()))
	canvas.draw_line(
		Vector2(card_rect.position.x, name_rect.end.y),
		Vector2(card_rect.end.x, name_rect.end.y),
		Color(border_color, 0.62),
		1.0
	)
	canvas.draw_rect(
		description_rect,
		Color(0.024, 0.021, 0.018, 0.96) if occupied else Color(0.023, 0.022, 0.021, 0.92),
		true
	)
	canvas.draw_rect(description_rect, Color(border_color, 0.68), false, 1.0)
	if not occupied:
		return 0
	var text_draw_count := 0
	var name_fit: Dictionary = draw_model["name_fit"]
	if not str(name_fit.get("text", "")).is_empty():
		_draw_fitted_layout_centered(
			canvas,
			name_fit,
			name_rect.get_center(),
			Color(1.0, 0.87, 0.55, 1.0)
		)
		text_draw_count += 1
	var icon_size := minf(
		82.0,
		minf(icon_area_rect.size.x * 0.62, icon_area_rect.size.y * 0.74)
	)
	var icon_rect := Rect2(
		icon_area_rect.get_center() - Vector2.ONE * icon_size * 0.5,
		Vector2.ONE * icon_size
	)
	canvas.draw_circle(icon_rect.get_center(), icon_size * 0.49, Color(0.032, 0.044, 0.075, 0.94))
	canvas.draw_circle(icon_rect.get_center(), icon_size * 0.50, Color(GOLD_COLOR, 0.52), false, 1.4)
	_draw_perk_icon(canvas, icon_renderer, str(slot.get("icon_id", "")), icon_rect)
	text_draw_count += _draw_cached_ascension_description(
		canvas,
		draw_model["description_layout"] as Dictionary,
		description_rect.grow(-9.0),
		Color(0.90, 0.84, 0.72, 1.0)
	)
	return text_draw_count


func _draw_cached_ascension_description(
	canvas: CanvasItem,
	description_layout: Dictionary,
	rect: Rect2,
	color: Color
) -> int:
	var entries: Array = description_layout["draw_entries"]
	if entries.is_empty() or not rect.has_area():
		return 0
	var font_size := int(description_layout.get("font_size", ASCENSION_DESCRIPTION_MIN_FONT_SIZE))
	var font := _get_font()
	var draw_count := 0
	for entry_value: Variant in entries:
		var entry: Dictionary = entry_value
		canvas.draw_string(
			font,
			entry["baseline"] as Vector2,
			str(entry["text"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			color
		)
		draw_count += 1
	return draw_count


func _wrap_text_pixels(text: String, font_size: int, max_width: float) -> Array[String]:
	var result: Array[String] = []
	var font := _get_font()
	for paragraph_value in text.split("\n", true):
		var paragraph := str(paragraph_value).replace("\t", " ").strip_edges()
		if paragraph.is_empty():
			result.append("")
			continue
		# Prefer authored word boundaries. Besides producing calmer Korean copy,
		# this keeps signed values and their units together (`-30%`, `+70%`) and
		# prevents martial terms such as `주화입마` from being split mid-word.
		var current := ""
		for word_value: String in paragraph.split(" ", false):
			var word := str(word_value).strip_edges()
			if word.is_empty():
				continue
			var candidate := word if current.is_empty() else current + " " + word
			if font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x <= max_width:
				current = candidate
				continue
			if not current.is_empty():
				result.append(current)
				current = ""
			if font.get_string_size(
				word,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x <= max_width:
				current = word
				continue
			# A long authored enumeration first splits after its middle dots, which
			# are semantic boundaries without being whitespace. Numeric/unit and
			# ordinary Korean tokens remain atomic at the production card width.
			var chunks := _split_oversized_wrap_token(word, font_size, max_width)
			for chunk_index in range(chunks.size()):
				if chunk_index + 1 < chunks.size():
					result.append(chunks[chunk_index])
				else:
					current = chunks[chunk_index]
		if not current.is_empty():
			result.append(current)
	return result


func _split_oversized_wrap_token(token: String, font_size: int, max_width: float) -> Array[String]:
	var chunks: Array[String] = []
	var font := _get_font()
	var semantic_segments: Array[String] = []
	var segment := ""
	for character_index in range(token.length()):
		var character := token.substr(character_index, 1)
		segment += character
		if character == "·":
			semantic_segments.append(segment)
			segment = ""
	if not segment.is_empty():
		semantic_segments.append(segment)
	if semantic_segments.size() <= 1:
		return _split_wrap_segment_by_pixels(token, font_size, max_width)
	var current := ""
	for semantic_segment: String in semantic_segments:
		var candidate := current + semantic_segment
		if (
			not current.is_empty()
			and font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x > max_width
		):
			chunks.append(current)
			current = ""
		if font.get_string_size(
			semantic_segment,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size
		).x > max_width:
			chunks.append_array(
				_split_wrap_segment_by_pixels(semantic_segment, font_size, max_width)
			)
		else:
			current += semantic_segment
	if not current.is_empty():
		chunks.append(current)
	return chunks


func _split_wrap_segment_by_pixels(segment: String, font_size: int, max_width: float) -> Array[String]:
	var chunks: Array[String] = []
	var font := _get_font()
	var current := ""
	for character_index in range(segment.length()):
		var character := segment.substr(character_index, 1)
		var candidate := current + character
		if (
			not current.is_empty()
			and font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x > max_width
		):
			chunks.append(current)
			current = character
		else:
			current = candidate
	if not current.is_empty():
		chunks.append(current)
	return chunks


func _draw_candidate_card(
	canvas: CanvasItem,
	perk_id: String,
	rect: Rect2,
	highlighted: bool,
	selected_order: int,
	catalog: Object,
	icon_renderer: Object,
	preview: Dictionary = {},
	frame_texture_key: String = "",
	show_state_border: bool = true
) -> Dictionary:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return {}
	var selected: bool = selected_order >= 0
	var decorated_selected := selected and show_state_border
	var decorated_highlighted := highlighted and show_state_border
	var border_color: Color = GOLD_COLOR if decorated_selected else (ACCENT_COLOR if decorated_highlighted else Color(0.38, 0.29, 0.17, 0.9))
	var background_color := Color(0.13, 0.09, 0.055, 0.98) if decorated_highlighted else Color(0.08, 0.052, 0.031, 0.98)
	var frame_texture: Texture2D = _texture(frame_texture_key)
	if frame_texture != null:
		canvas.draw_texture_rect(frame_texture, rect, false)
		if _candidate_state_border_visible(highlighted, selected_order, show_state_border):
			canvas.draw_rect(rect.grow(-3.0), Color(border_color, 0.72), false, 2.0)
	else:
		canvas.draw_rect(rect, background_color, true)
		if _candidate_state_border_visible(highlighted, selected_order, show_state_border):
			canvas.draw_rect(rect.grow(4.0), Color(border_color.r, border_color.g, border_color.b, 0.20), false, 3.0)
		canvas.draw_rect(rect, border_color, false, 2.5 if decorated_highlighted or decorated_selected else 1.4)
	if not preview.is_empty():
		return _draw_candidate_preview(
			canvas,
			perk_id,
			_scroll_content_rect(rect, frame_texture_key),
			preview,
			catalog,
			icon_renderer,
			frame_texture != null
		)
	var icon_size: float = clampf(minf(rect.size.y - 30.0, rect.size.x * 0.34), 24.0, 60.0)
	var icon_rect := Rect2(rect.position + Vector2(12.0, maxf(8.0, (rect.size.y - icon_size) * 0.5)), Vector2(icon_size, icon_size))
	canvas.draw_rect(icon_rect, Color(0.045, 0.028, 0.018, 0.96), true)
	canvas.draw_rect(icon_rect, Color(0.30, 0.84, 0.74, 0.65), false, 1.5)
	_draw_perk_icon(canvas, icon_renderer, perk_id, icon_rect.grow(-4.0))
	var name_x: float = icon_rect.end.x + 10.0
	var max_name_width: float = maxf(8.0, rect.end.x - name_x - 10.0)
	_draw_text_fitted(canvas, _perk_name(catalog, perk_id), Vector2(name_x, rect.position.y + rect.size.y * 0.49), 17, Color.WHITE, max_name_width)
	_draw_text_fitted(canvas, PerkFusionLocalization.text("max_level"), Vector2(name_x, rect.position.y + rect.size.y * 0.72), 12, MUTED_COLOR, max_name_width)
	_draw_selected_order_badge(canvas, rect, selected_order)
	return {
		"route": "compact_candidate_card",
		"perk_id": perk_id,
		"card_rect": rect,
		"painted_text_rows": [
			_perk_name(catalog, perk_id),
			PerkFusionLocalization.text("max_level"),
		],
	}


func _draw_selected_order_badge(
	canvas: CanvasItem,
	rect: Rect2,
	selected_order: int
) -> void:
	if selected_order < 0:
		return
	var badge_center := rect.position + Vector2(rect.size.x - 17.0, 17.0)
	canvas.draw_circle(badge_center, 12.0, GOLD_COLOR)
	_draw_text_centered(
		canvas,
		str(selected_order + 1),
		badge_center + Vector2(0.0, -1.0),
		13,
		Color(0.10, 0.08, 0.02, 1.0)
	)


func _candidate_state_border_visible(highlighted: bool, selected_order: int, enabled: bool) -> bool:
	return enabled and (highlighted or selected_order >= 0)


func _scroll_content_rect(rect: Rect2, frame_texture_key: String) -> Rect2:
	# UI-009: 실측 양피지 내부 창 기준 — 두루마리 텍스처(460px)의 롤러 밴드는
	# 좌우 31/28px로 거의 대칭이다. 구 39/12 비대칭 상수는 이전 자산 기준이라
	# 내용 중심이 안쪽으로 ~13.5px 쏠려 아이콘·글자가 치우쳐 보였다(9/1 신고).
	if frame_texture_key == "scroll_left":
		var outer_inset := rect.size.x * (31.0 / 460.0)
		var inner_inset := rect.size.x * (28.0 / 460.0)
		return Rect2(
			rect.position + Vector2(outer_inset, 12.0),
			Vector2(rect.size.x - outer_inset - inner_inset, rect.size.y - 24.0)
		)
	if frame_texture_key == "scroll_right":
		var outer_inset := rect.size.x * (31.0 / 460.0)
		var inner_inset := rect.size.x * (28.0 / 460.0)
		return Rect2(
			rect.position + Vector2(inner_inset, 12.0),
			Vector2(rect.size.x - outer_inset - inner_inset, rect.size.y - 24.0)
		)
	return rect


func _build_confirm_scroll_icon_geometry(content_rect: Rect2) -> Dictionary:
	return _compute_confirm_scroll_icon_geometry(
		content_rect,
		CONFIRM_SCROLL_ICON_HEIGHT_RATIO,
		CONFIRM_SCROLL_ICON_CENTER_Y_RATIO,
		true
	)


func _compute_confirm_scroll_icon_geometry(
	content_rect: Rect2,
	icon_height_ratio: float,
	center_y_ratio: float,
	enforce_safe_containment: bool
) -> Dictionary:
	var icon_center := Vector2(
		content_rect.get_center().x,
		content_rect.position.y + content_rect.size.y * center_y_ratio
	)
	var icon_size := clampf(
		minf(
			content_rect.size.x * CONFIRM_SCROLL_ICON_WIDTH_RATIO,
			content_rect.size.y * icon_height_ratio
		),
		42.0,
		88.0
	)
	icon_size = minf(icon_size, minf(content_rect.size.x, content_rect.size.y))
	if enforce_safe_containment:
		var nearest_content_edge := minf(
			minf(
				icon_center.x - content_rect.position.x,
				content_rect.end.x - icon_center.x
			),
			minf(
				icon_center.y - content_rect.position.y,
				content_rect.end.y - icon_center.y
			)
		)
		var max_contained_icon_size := maxf(
			0.0,
			(
				nearest_content_edge
				- CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE
				- CONFIRM_SCROLL_MEDALLION_OUTER_PADDING
			) / CONFIRM_SCROLL_MEDALLION_RADIUS_RATIO
		)
		icon_size = minf(icon_size, max_contained_icon_size)
	var medallion_radius := icon_size * CONFIRM_SCROLL_MEDALLION_RADIUS_RATIO
	var outer_radius := medallion_radius + CONFIRM_SCROLL_MEDALLION_OUTER_PADDING
	var medallion_rect := Rect2(
		icon_center - Vector2.ONE * outer_radius,
		Vector2.ONE * outer_radius * 2.0
	)
	var clearance_left := medallion_rect.position.x - content_rect.position.x
	var clearance_top := medallion_rect.position.y - content_rect.position.y
	var clearance_right := content_rect.end.x - medallion_rect.end.x
	var clearance_bottom := content_rect.end.y - medallion_rect.end.y
	var contained := (
		clearance_left >= -0.01
		and clearance_top >= -0.01
		and clearance_right >= -0.01
		and clearance_bottom >= -0.01
	)
	var safe_contained := (
		clearance_left >= CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE - 0.01
		and clearance_top >= CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE - 0.01
		and clearance_right >= CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE - 0.01
		and clearance_bottom >= CONFIRM_SCROLL_MEDALLION_SAFE_CLEARANCE - 0.01
	)
	return {
		"icon_geometry_profile": (
			"contained_scroll_content"
			if enforce_safe_containment
			else "unconstrained_scroll_content"
		),
		"icon_center": icon_center,
		"icon_size": icon_size,
		"icon_rect": Rect2(
			icon_center - Vector2.ONE * icon_size * 0.5,
			Vector2.ONE * icon_size
		),
		"icon_height_ratio": icon_size / maxf(1.0, content_rect.size.y),
		"icon_center_y_ratio": (
			(icon_center.y - content_rect.position.y)
			/ maxf(1.0, content_rect.size.y)
		),
		"icon_medallion_radius": medallion_radius,
		"icon_medallion_outer_radius": outer_radius,
		"icon_medallion_rect": medallion_rect,
		"icon_medallion_clearance_left": clearance_left,
		"icon_medallion_clearance_top": clearance_top,
		"icon_medallion_clearance_right": clearance_right,
		"icon_medallion_clearance_bottom": clearance_bottom,
		"icon_horizontal_center_error": absf(
			icon_center.x - content_rect.get_center().x
		),
		"icon_medallion_contained": contained,
		"icon_medallion_safe_contained": safe_contained,
	}


func _draw_candidate_preview(
	canvas: CanvasItem,
	perk_id: String,
	rect: Rect2,
	preview: Dictionary,
	catalog: Object,
	icon_renderer: Object,
	painted_scroll: bool = false
) -> Dictionary:
	var colors := _candidate_preview_colors(painted_scroll)
	var icon_size := clampf(rect.size.y * 0.27, 32.0, 46.0)
	var icon_rect := Rect2(rect.position + Vector2(12.0, 10.0), Vector2(icon_size, icon_size))
	canvas.draw_rect(icon_rect, Color(0.045, 0.028, 0.018, 0.96), true)
	_draw_perk_icon(canvas, icon_renderer, perk_id, icon_rect.grow(-3.0))
	var name_x := icon_rect.end.x + 8.0
	_draw_text_fitted(canvas, _perk_name(catalog, perk_id), Vector2(name_x, rect.position.y + 28.0), 15, colors["title"], rect.end.x - name_x - 10.0, 9)
	var base_level := int(preview.get("base_level", 0))
	var effective_level := int(preview.get("effective_level", base_level))
	# 합일 재료는 기본 경지가 이미 저작 최대치이므로 base_level 자체가 극성 기준이다.
	var level_label := LanguageSettings.format_mugong_level(base_level, base_level)
	if effective_level != base_level:
		level_label += " → " + LanguageSettings.format_mugong_level(effective_level, base_level)
	_draw_text_fitted(canvas, level_label, Vector2(name_x, rect.position.y + 48.0), 11, colors["detail"], rect.end.x - name_x - 10.0, 8)

	var option_lines: Array[String] = []
	for option_value: Variant in _as_array(preview.get("options", [])):
		var option: Dictionary = _as_dict(option_value)
		var display_text := str(option.get("display_text", "")).strip_edges()
		if not display_text.is_empty():
			option_lines.append(display_text)
			continue
		var option_key := str(option.get("option_key", option.get("key", ""))).strip_edges()
		if option_key.is_empty():
			continue
		option_lines.append(PerkFusionLocalization.option_preview(
			option_key,
			option.get("value", 0.0),
			str(option.get("polarity", "forward"))
		))
	if option_lines.is_empty():
		var description := str(preview.get("description", "")).strip_edges()
		if not description.is_empty():
			option_lines.append(description)
	var line_y := rect.position.y + 76.0
	var option_step := 17.0 if painted_scroll else 16.0
	var option_font_size := 12 if painted_scroll else 11
	var max_lines := maxi(1, int(floor((rect.end.y - line_y - 8.0) / option_step)))
	var visible_option_count := mini(max_lines, option_lines.size())
	var painted_text_rows: Array[String] = [
		_perk_name(catalog, perk_id),
		level_label,
	]
	for line_index in range(visible_option_count):
		painted_text_rows.append(option_lines[line_index])
		_draw_text_fitted(
			canvas,
			option_lines[line_index],
			Vector2(rect.position.x + 12.0, line_y + float(line_index) * option_step),
			option_font_size,
			colors["option"],
			rect.size.x - 24.0,
			8
		)
	return {
		"route": "legacy_confirm_preview",
		"clean_confirm_card": false,
		"perk_id": perk_id,
		"card_rect": rect,
		"icon_rect": icon_rect,
		"painted_text_rows": painted_text_rows,
		"painted_text_row_count": painted_text_rows.size(),
		"legacy_option_row_count": visible_option_count if not _as_array(preview.get("options", [])).is_empty() else 0,
		"legacy_description_row_count": visible_option_count if _as_array(preview.get("options", [])).is_empty() else 0,
		"source_preview_present": true,
		"source_preview_option_count": _as_array(preview.get("options", [])).size(),
	}


func _candidate_preview_colors(painted_scroll: bool) -> Dictionary:
	if painted_scroll:
		return {
			"title": SCROLL_TITLE_INK_COLOR,
			"detail": SCROLL_DETAIL_INK_COLOR,
			"option": SCROLL_OPTION_INK_COLOR,
		}
	return {
		"title": Color.WHITE,
		"detail": MUTED_COLOR,
		"option": MUTED_COLOR,
	}


func _find_source_preview(previews: Array, source_id: String) -> Dictionary:
	for preview_value: Variant in previews:
		var preview: Dictionary = _as_dict(preview_value)
		if str(preview.get("perk_id", "")) == source_id:
			return preview
	return {}


func _draw_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	action: String,
	button_drawer: Object = null,
	hovered: bool = false,
	pressed: bool = false,
	reduced_lod: bool = false
) -> Dictionary:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return {}
	var premium_button_route := _paint_premium_button(
		canvas,
		rect,
		label,
		enabled,
		primary,
		button_drawer,
		hovered,
		pressed,
		reduced_lod
	)
	if premium_button_route:
		var chrome_receipt := _last_unified_button_chrome_receipt
		var label_rect: Rect2 = _as_rect2(chrome_receipt.get("label_rect", Rect2()))
		if not label_rect.has_area():
			label_rect = _button_label_rect(rect, pressed and enabled)
		_draw_text_fitted_centered(
			canvas,
			label,
			label_rect.get_center(),
			14,
			Color.WHITE if enabled or not primary else MUTED_COLOR,
			maxf(20.0, label_rect.size.x),
			10
		)
		var route := str(chrome_receipt.get("route", ""))
		var unified_button_route := route not in ["", "invalid", "removed"]
		chrome_receipt["action"] = action
		chrome_receipt["label"] = label
		chrome_receipt["live_text"] = true
		chrome_receipt["enabled"] = enabled
		chrome_receipt["hovered"] = hovered
		chrome_receipt["pressed"] = pressed
		chrome_receipt["unified_button_route"] = unified_button_route
		chrome_receipt["premium_button_route"] = unified_button_route
		return chrome_receipt
	# Legacy direct-render/capture fallback. Production supplies the explicit
	# shared drawer; this branch remains zero-load and preserves live labels.
	var paint_rect := rect
	var fill: Color = Color(0.11, 0.075, 0.045, 0.98)
	var border: Color = Color(0.56, 0.43, 0.23, 0.82)
	if primary:
		fill = Color(0.12, 0.22, 0.18, 0.98) if enabled else Color(0.075, 0.05, 0.035, 0.96)
		border = ACCENT_COLOR if enabled else Color(0.34, 0.27, 0.18, 0.7)
	if hovered and enabled:
		fill = fill.lightened(0.14)
		border = border.lightened(0.10)
	if pressed and enabled:
		fill = fill.darkened(0.10)
	var button_texture: Texture2D = _texture("button_primary" if primary else "button_plate")
	if button_texture != null:
		var modulate := Color.WHITE if enabled or not primary else Color(0.46, 0.42, 0.35, 0.80)
		if hovered and enabled:
			modulate = Color(1.12, 1.08, 0.96, modulate.a)
		if pressed and enabled:
			modulate = Color(0.86, 0.84, 0.78, modulate.a)
		canvas.draw_texture_rect(button_texture, paint_rect, false, modulate)
		canvas.draw_rect(
			paint_rect,
			Color(border, 1.0 if hovered and enabled else border.a),
			false,
			3.0 if hovered and enabled else 2.0
		)
	else:
		canvas.draw_rect(paint_rect, fill, true)
		canvas.draw_rect(
			paint_rect,
			border,
			false,
			3.0 if hovered and enabled else 2.0
		)
	_draw_text_fitted_centered(
		canvas,
		label,
		paint_rect.get_center() + (Vector2(0.0, 2.0) if pressed and enabled else Vector2.ZERO),
		14,
		Color.WHITE if enabled or not primary else MUTED_COLOR,
		maxf(20.0, paint_rect.size.x - 30.0),
		10
	)
	return {
		"action": action,
		"label": label,
		"live_text": true,
		"enabled": enabled,
		"hovered": hovered,
		"pressed": pressed,
		"unified_button_route": false,
		"premium_button_route": false,
		"reduced_lod": reduced_lod,
	}


func _paint_premium_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	button_drawer: Object,
	hovered: bool,
	pressed: bool,
	reduced_lod: bool
) -> bool:
	_last_unified_button_chrome_receipt = {}
	if (
		button_drawer == null
		or not button_drawer.has_method("draw_chrome")
	):
		return false
	var receipt_value: Variant = button_drawer.draw_chrome(
		canvas,
		rect,
		enabled,
		primary,
		hovered,
		pressed,
		reduced_lod
	)
	if not receipt_value is Dictionary:
		return false
	_last_unified_button_chrome_receipt = receipt_value
	return not _last_unified_button_chrome_receipt.is_empty()


func _button_label_rect(rect: Rect2, pressed: bool) -> Rect2:
	var label_rect := Rect2(
		rect.position + Vector2(15.0, 7.0),
		Vector2(maxf(0.0, rect.size.x - 30.0), maxf(0.0, rect.size.y - 14.0))
	)
	if pressed:
		label_rect.position += Vector2(0.0, 2.0)
	return label_rect


func _draw_heading(
	canvas: CanvasItem,
	panel_rect: Rect2,
	title: String,
	subtitle: String,
	title_font_size: int = HEADING_TITLE_FONT_SIZE,
	subtitle_font_size: int = 13
) -> void:
	var layout := _heading_layout(panel_rect, title, title_font_size)
	var subtitle_fit := _fit_text_layout(
		subtitle,
		subtitle_font_size,
		panel_rect.size.x * 0.72,
		maxi(9, subtitle_font_size - 6)
	)
	_draw_heading_prepared(canvas, panel_rect, layout, subtitle_fit)


func _draw_heading_prepared(
	canvas: CanvasItem,
	panel_rect: Rect2,
	layout: Dictionary,
	subtitle_fit: Dictionary
) -> void:
	var title_center: Vector2 = layout.get("title_center", panel_rect.get_center()) as Vector2
	if _texture("backdrop") == null:
		_draw_heading_rule_segments(
			canvas,
			float(layout.get("left_rule_inner_x", title_center.x)),
			float(layout.get("left_rule_outer_x", title_center.x)),
			title_center.y
		)
		_draw_heading_rule_segments(
			canvas,
			float(layout.get("right_rule_inner_x", title_center.x)),
			float(layout.get("right_rule_outer_x", title_center.x)),
			title_center.y
		)
		if bool(layout.get("stamp_visible", false)):
			_draw_heading_stamp(canvas, layout.get("stamp_rect", Rect2()) as Rect2)
	var title_fit: Dictionary = layout.get("title_fit", {}) as Dictionary
	_draw_fitted_layout_centered(canvas, title_fit, title_center + Vector2(1.5, 2.0), Color(0.018, 0.010, 0.006, 0.92))
	_draw_fitted_layout_centered(canvas, title_fit, title_center, Color(0.94, 0.88, 0.74, 1.0))
	_draw_fitted_layout_centered(
		canvas,
		subtitle_fit,
		panel_rect.position + Vector2(
			panel_rect.size.x * 0.5,
			minf(HEADING_SUBTITLE_CENTER_Y, panel_rect.size.y * HEADING_SUBTITLE_CENTER_Y_FRAC)
		),
		MUTED_COLOR
	)


func _heading_layout(
	panel_rect: Rect2,
	title: String,
	title_font_size: int = HEADING_TITLE_FONT_SIZE
) -> Dictionary:
	var title_center := panel_rect.position + Vector2(
		panel_rect.size.x * 0.5,
		minf(HEADING_TITLE_CENTER_Y, panel_rect.size.y * HEADING_TITLE_CENTER_Y_FRAC)
	)
	var title_max_width := panel_rect.size.x * HEADING_CLEAR_WIDTH_FRAC
	var title_fit := _fit_text_layout(title, title_font_size, title_max_width, 14)
	var title_size: Vector2 = title_fit.get("size", Vector2.ZERO) as Vector2
	var title_left := title_center.x - title_size.x * 0.5
	var title_right := title_center.x + title_size.x * 0.5
	var left_outer := panel_rect.position.x + HEADING_RULE_MARGIN
	var right_outer := panel_rect.end.x - HEADING_RULE_MARGIN
	var stamp_rect := Rect2(
		Vector2(title_right + HEADING_STAMP_GAP, title_center.y - HEADING_STAMP_SIZE * 0.5),
		Vector2.ONE * HEADING_STAMP_SIZE
	)
	var stamp_visible := stamp_rect.end.x + HEADING_RULE_GAP <= right_outer
	var right_inner := (
		stamp_rect.end.x + HEADING_RULE_GAP
		if stamp_visible
		else title_right + HEADING_RULE_GAP
	)
	return {
		"title_center": title_center,
		"title_fit": title_fit,
		"title_max_width": title_max_width,
		"title_rect": Rect2(
			Vector2(title_left, title_center.y - title_size.y * 0.5),
			title_size
		),
		"left_rule_outer_x": left_outer,
		"left_rule_inner_x": title_left - HEADING_RULE_GAP,
		"right_rule_inner_x": right_inner,
		"right_rule_outer_x": right_outer,
		"stamp_rect": stamp_rect,
		"stamp_visible": stamp_visible,
	}


func _draw_heading_rule_segments(canvas: CanvasItem, inner_x: float, outer_x: float, y: float) -> void:
	if absf(outer_x - inner_x) < HEADING_RULE_MIN_LENGTH:
		return
	for segment_index in range(HEADING_RULE_SEGMENTS):
		var t0 := float(segment_index) / float(HEADING_RULE_SEGMENTS)
		var t1 := float(segment_index + 1) / float(HEADING_RULE_SEGMENTS)
		var segment_alpha := float(HEADING_RULE_ALPHAS[segment_index])
		canvas.draw_line(
			Vector2(lerpf(inner_x, outer_x, t0), y),
			Vector2(lerpf(inner_x, outer_x, t1), y),
			Color(GOLD_COLOR, segment_alpha),
			1.25
		)


func _draw_heading_stamp(canvas: CanvasItem, stamp_rect: Rect2) -> void:
	var ink := Color(FAULT_COLOR, 0.90)
	canvas.draw_rect(stamp_rect, ink, false, 1.4)
	canvas.draw_line(stamp_rect.position + Vector2(5.0, 4.0), stamp_rect.position + Vector2(6.0, 14.0), ink, 1.2)
	canvas.draw_line(stamp_rect.position + Vector2(4.0, 6.0), stamp_rect.position + Vector2(14.0, 10.0), ink, 1.2)
	canvas.draw_line(stamp_rect.position + Vector2(7.0, 13.0), stamp_rect.position + Vector2(14.0, 13.0), ink, 1.2)


func _get_probabilities(snapshot: Dictionary) -> Dictionary:
	var preview := _as_dict(snapshot.get("outcome_preview", {}))
	var weights := _as_dict(preview.get("weights", {}))
	if weights.is_empty():
		weights = PerkFusionOutcomeRules.build_final_outcome_weights(false)
	var byproduct_percent := float(weights.get(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT, 0.0))
	var count_weights := PerkFusionOutcomeRules.build_byproduct_count_weights(byproduct_percent)
	return {
		"success": weights.get(PerkFusionOutcomeRules.OUTCOME_SUCCESS, 0.0),
		"side_effect": weights.get(PerkFusionOutcomeRules.OUTCOME_SIDE_EFFECT, 0.0),
		"byproduct": weights.get(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT, 0.0),
		"byproduct_count_1": weights.get(
			PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1,
			count_weights.get(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_1, 0.0)
		),
		"byproduct_count_2": weights.get(
			PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2,
			count_weights.get(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_2, 0.0)
		),
		"byproduct_count_3": weights.get(
			PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3,
			count_weights.get(PerkFusionOutcomeRules.OUTCOME_BYPRODUCT_COUNT_3, 0.0)
		),
	}


func _rare_slot_probability_label(preview: Dictionary, byproduct_count: int) -> String:
	var rare_by_count := _as_dict(preview.get("rare_slot_chance_percent_by_count", {}))
	var chance_value: Variant = rare_by_count.get(
		byproduct_count,
		rare_by_count.get(str(byproduct_count), null)
	)
	if chance_value == null:
		return ""
	return PerkFusionLocalization.format(
		"prob_rare_slot",
		[int(round(float(chance_value)))]
	)


func _animation_progress(snapshot: Dictionary) -> float:
	return clampf(
		1.0 - float(snapshot.get("animation_remaining", DEFAULT_ANIMATION_DURATION)) / DEFAULT_ANIMATION_DURATION,
		0.0,
		1.0
	)


func _selected_sources(snapshot: Dictionary) -> Array:
	var sources: Array = _as_array(snapshot.get("selected_source_ids", []))
	return sources.duplicate()


func _record(snapshot: Dictionary) -> Dictionary:
	return _as_dict(snapshot.get("committed_record", {}))


func _empty_ascension_slot(index: int) -> Dictionary:
	return {
		"index": index,
		"occupied": false,
		"name": "",
		"icon_id": "",
		"description": "",
	}


func _record_source_labels(record: Dictionary, catalog: Object) -> Dictionary:
	var labels: Dictionary = {}
	for source_value: Variant in _as_array(record.get("sources", [])):
		var source_id := str(source_value)
		labels[source_id] = _perk_name(catalog, source_id)
	return labels


func _record_byproduct_ids(record: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for byproduct_value: Variant in _as_array(record.get("byproducts", [])):
		var byproduct_id := str(byproduct_value.get("id", "")) if byproduct_value is Dictionary else str(byproduct_value)
		byproduct_id = byproduct_id.strip_edges()
		if not byproduct_id.is_empty() and byproduct_id not in result:
			result.append(byproduct_id)
	return result


# 결과 공개 카드의 획득 부산물을 26px 구슬로 즉시 보여준다. 재료쌍 아이콘은
# 합일 정체성으로 유지하고, 부산물 행은 별도 시각 보상으로 그 아래에 놓는다.
func _draw_byproduct_icon_row(
	canvas: CanvasItem,
	icon_renderer: Object,
	byproduct_ids: Array[String],
	result_rect: Rect2,
	top_y: float
) -> float:
	var visible_count := mini(4, byproduct_ids.size())
	if visible_count <= 0:
		return 0.0
	var icon_size := 26.0
	var gap := 7.0
	var total_width := icon_size * float(visible_count) + gap * float(maxi(0, visible_count - 1))
	var start_x := result_rect.get_center().x - total_width * 0.5
	for index in range(visible_count):
		var icon_rect := Rect2(Vector2(start_x + float(index) * (icon_size + gap), top_y), Vector2(icon_size, icon_size))
		canvas.draw_circle(icon_rect.get_center(), icon_size * 0.52, Color(0.035, 0.024, 0.020, 0.92))
		_draw_perk_icon(canvas, icon_renderer, byproduct_ids[index], icon_rect)
	return icon_size + 9.0


func _result_lines(record: Dictionary, outcome: String, catalog: Object = null) -> Array[String]:
	var lines: Array[String] = []
	match outcome:
		"stable":
			lines.append(PerkFusionLocalization.text("result_stable"))
		"success":
			lines.append(PerkFusionLocalization.text("result_success"))
		"side_effect":
			lines.append(PerkFusionLocalization.text("result_side"))
		"byproduct":
			lines.append(PerkFusionLocalization.text("result_byproduct"))
	var source_labels: Dictionary = {}
	for source_value: Variant in _as_array(record.get("sources", [])):
		var source_id := str(source_value)
		source_labels[source_id] = _perk_name(catalog, source_id)
	lines.append_array(PerkFusionLocalization.record_detail_lines(record, source_labels))
	if lines.is_empty():
		lines.append(PerkFusionLocalization.text("result_fallback"))
	return lines


func _outcome_title(outcome: String, byproduct_count: int = 0) -> String:
	return PerkFusionLocalization.result_grade_display_name(outcome, byproduct_count)


func _perk_name(catalog: Object, perk_id: String) -> String:
	if catalog != null and catalog.has_method("get_perk_data"):
		var value: Variant = catalog.get_perk_data(perk_id)
		if value is Dictionary:
			var data: Dictionary = value
			var display_name: String = str(data.get("name", data.get("korean", ""))).strip_edges()
			if not display_name.is_empty():
				return display_name
	return perk_id if not perk_id.is_empty() else PerkFusionLocalization.text("unknown_perk")


func _draw_perk_icon(canvas: CanvasItem, icon_renderer: Object, perk_id: String, rect: Rect2) -> void:
	var drew_icon := false
	if icon_renderer != null and icon_renderer.has_method("draw_icon"):
		drew_icon = bool(icon_renderer.draw_icon(canvas, perk_id, rect, 1.0, true))
	if not drew_icon:
		canvas.draw_circle(rect.get_center(), minf(rect.size.x, rect.size.y) * 0.32, Color(0.30, 0.84, 0.74, 0.86))
		canvas.draw_circle(rect.get_center(), minf(rect.size.x, rect.size.y) * 0.15, Color(0.74, 0.96, 0.86, 0.96))


func _fit_text_layout(text: String, font_size: int, max_width: float, min_font_size: int) -> Dictionary:
	var fitted_text := text
	var fitted_size := font_size
	var font := _get_font()
	while fitted_size > min_font_size and font.get_string_size(
		fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size
	).x > max_width:
		fitted_size -= 1
	if font.get_string_size(fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size).x > max_width:
		fitted_text = _ellipsize(fitted_text, fitted_size, max_width)
	return {
		"text": fitted_text,
		"font_size": fitted_size,
		"size": font.get_string_size(fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size),
	}


func _fitted_text_draw_bounds(fit: Dictionary, center: Vector2) -> Rect2:
	var text := str(fit.get("text", ""))
	if text.is_empty():
		return Rect2(center, Vector2.ZERO)
	var font_size := int(fit.get("font_size", 10))
	var size: Vector2 = fit.get("size", Vector2.ZERO) as Vector2
	var font := _get_font()
	# Keep this baseline formula exactly aligned with
	# _draw_fitted_layout_centered(), then derive the actual ascent/descent box.
	var baseline_y := center.y + size.y * 0.34
	return Rect2(
		Vector2(center.x - size.x * 0.5, baseline_y - font.get_ascent(font_size)),
		Vector2(size.x, font.get_ascent(font_size) + font.get_descent(font_size))
	)


func _draw_fitted_layout_centered(
	canvas: CanvasItem,
	fit: Dictionary,
	center: Vector2,
	color: Color
) -> void:
	var text := str(fit.get("text", ""))
	if text.is_empty():
		return
	var font_size := int(fit.get("font_size", 10))
	var size: Vector2 = fit.get("size", Vector2.ZERO) as Vector2
	canvas.draw_string(
		_get_font(),
		center - Vector2(size.x * 0.5, -size.y * 0.34),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		color
	)


func _draw_text_fitted_centered(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	if text.is_empty() or max_width <= 1.0:
		return
	_draw_fitted_layout_centered(
		canvas,
		_fit_text_layout(text, font_size, max_width, min_font_size),
		center,
		color
	)


func _draw_text_fitted(
	canvas: CanvasItem,
	text: String,
	baseline: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	if text.is_empty() or max_width <= 1.0:
		return
	var fitted_text: String = text
	var fitted_size: int = font_size
	var font := _get_font()
	while fitted_size > min_font_size and font.get_string_size(fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size).x > max_width:
		fitted_size -= 1
	if font.get_string_size(fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size).x > max_width:
		fitted_text = _ellipsize(fitted_text, fitted_size, max_width)
	canvas.draw_string(font, baseline, fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size, color)


func _draw_text_centered(canvas: CanvasItem, text: String, center: Vector2, font_size: int, color: Color) -> void:
	if text.is_empty():
		return
	var font := _get_font()
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	canvas.draw_string(font, center - Vector2(size.x * 0.5, -size.y * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _ellipsize(text: String, font_size: int, max_width: float) -> String:
	var suffix := ".."
	var output: String = text
	var font := _get_font()
	while not output.is_empty():
		if font.get_string_size(output + suffix, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width:
			return output + suffix
		output = output.left(output.length() - 1)
	return suffix


func _get_font() -> Font:
	if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_KOREAN:
		return KOREAN_UI_FONT
	if _fallback_font == null:
		_fallback_font = ThemeDB.fallback_font
	return _fallback_font if _fallback_font != null else KOREAN_UI_FONT


func _limit_line(text: String, max_chars: int) -> String:
	if text.length() <= max_chars:
		return text
	return text.left(maxi(1, max_chars - 2)) + ".."


func _as_percent(value: float) -> float:
	return value * 100.0 if value >= 0.0 and value <= 1.0 else value


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _as_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _as_rect2(value: Variant) -> Rect2:
	return value if value is Rect2 else Rect2()
