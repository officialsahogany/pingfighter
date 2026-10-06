extends RefCounted

# Owns reward-upgrade layout, approved/fallback painting, stamps, receipts and success-host preparation/cleanup. Shares card, text, button and clock owners.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

var _labels: ChoiceLabels

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const OverlayButtons := preload("res://scripts/hud/runtime_perk_button_renderer.gd")

var _buttons: OverlayButtons

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const RuntimePerkDescriptionEmphasis := preload("res://scripts/hud/runtime_perk_description_emphasis.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)

const TowerRewardPickUpgradeLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd"
)

const TowerRewardUpgradeSuccessFxHost := preload(
	"res://scripts/hud/tower_reward_upgrade_success_fx_host.gd"
)

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

# 초식 소켓 강화 2~5단은 카드 비교 대신 "구슬 채우기" 화면을 카드 띠 자리에 그린다(chosik_socket.view == "forge").
const ChosikSocketForgeRenderer := preload("res://scripts/hud/chosik_socket_forge_renderer.gd")
# 종파 선택(1단)은 무공 카드 틀 대신 큰 초식 그림 + 아래 설명 화면을 카드 자리에 그린다(chosik_socket.view == "branch").
const ChosikSocketBranchPickRenderer := preload("res://scripts/hud/chosik_socket_branch_pick_renderer.gd")

const CARD_ICON_DRAW_SCALE = ChoiceCards.CARD_ICON_DRAW_SCALE

const CARD_MEDALLION_RADIUS_RATIO = ChoiceCards.CARD_MEDALLION_RADIUS_RATIO

const CARD_MEDALLION_RIM_PAD = ChoiceCards.CARD_MEDALLION_RIM_PAD

const CARD_NAMEPLATE_TOP_RATIO = ChoiceCards.CARD_NAMEPLATE_TOP_RATIO

const CARD_NAMEPLATE_HEIGHT_RATIO = ChoiceCards.CARD_NAMEPLATE_HEIGHT_RATIO

const TOWER_REWARD_UPGRADE_CHROME_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_chrome_imagegen_v1.png"
)

const TOWER_REWARD_UPGRADE_CHROME_SIZE := Vector2i(1536, 1024)

const TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_chrome_imagegen_v1_manifest.json"
)

const TOWER_REWARD_CURRENT_OWNED_STAMP_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_current_owned_stamp_imagegen_v1.png"
)

const TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE := Vector2i(64, 64)

# Upgraded-card hold (tower_reward_pick_state UPGRADE_SUCCESS_* timeline). Once the
# swap flash clears, the rank line reads "from > to" with the new rank larger in
# seal vermilion on a warm wash, and each stat delta rises in after it.
const TOWER_REWARD_UPGRADE_RANK_REVEAL_START_SEC := 0.98
const TOWER_REWARD_UPGRADE_RANK_REVEAL_SEC := 0.21
const TOWER_REWARD_UPGRADE_DELTA_REVEAL_START_SEC := 1.13
const TOWER_REWARD_UPGRADE_DELTA_STAGGER_SEC := 0.07
const TOWER_REWARD_UPGRADE_DELTA_REVEAL_SEC := 0.16
const TOWER_REWARD_UPGRADE_RANK_FROM_COLOR := Color(76.0 / 255.0, 50.0 / 255.0, 28.0 / 255.0, 0.62)
const TOWER_REWARD_UPGRADE_RANK_ARROW_COLOR := Color(150.0 / 255.0, 104.0 / 255.0, 38.0 / 255.0, 0.92)
const TOWER_REWARD_UPGRADE_RANK_TO_COLOR := Color(170.0 / 255.0, 38.0 / 255.0, 24.0 / 255.0)
const TOWER_REWARD_UPGRADE_HOLD_WASH_COLOR := Color(1.0, 0.70, 0.30)

var _tower_reward_upgrade_layout: Object = TowerRewardPickUpgradeLayout.new()

var _last_tower_reward_upgrade_lod_trace := ""

var _last_tower_reward_upgrade_lod_reason := ""

var _last_tower_reward_upgrade_draw_receipt: Dictionary = {}

var _tower_reward_upgrade_success_fx_host: Node2D = TowerRewardUpgradeSuccessFxHost.new()

var _tower_reward_upgrade_success_host_attachment_pending := false

var _tower_reward_upgrade_chrome_texture: Texture2D = null

var _tower_reward_current_owned_stamp_texture: Texture2D = null

var _last_tower_reward_upgrade_chrome_source := "none"

var _chosik_forge: ChosikSocketForgeRenderer = null

var _chosik_branch_pick: ChosikSocketBranchPickRenderer = null


func _init(text: OverlayTextRenderer, labels: ChoiceLabels, cards: ChoiceCards, buttons: OverlayButtons, clock: PresentationClock) -> void:
	_text = text
	_labels = labels
	_cards = cards
	_buttons = buttons
	_clock = clock
	_chosik_forge = ChosikSocketForgeRenderer.new(text)
	_chosik_branch_pick = ChosikSocketBranchPickRenderer.new(text)


func get_last_chosik_forge_receipt() -> Dictionary:
	return _chosik_forge.get_last_receipt() if _chosik_forge != null else {}


func _get_chosik_forge_model(modal_model: Dictionary) -> Dictionary:
	var chosik := _get_dict(modal_model.get("chosik_socket", {}))
	if str(chosik.get("view", "")) != "forge":
		return {}
	return _get_dict(chosik.get("forge", {}))


# 구슬 채우기 화면: 굽은 카드 띠를 덮고 그 자리에 큰 초식 그림·구슬·효과 칸을 그린다. 무혼 면제 띠는 채우는 동안만.
func _draw_chosik_forge(canvas: CanvasItem, forge: Dictionary, layout: Dictionary, icon_renderer: Object, reduced_lod: bool, cover_band: bool) -> void:
	var band_rect := _get_rect2(layout.get("card_band_rect", Rect2()))
	if cover_band:
		_draw_tower_reward_upgrade_dynamic_card_band(canvas, band_rect, reduced_lod)
	_chosik_forge.draw(canvas, forge, band_rect, icon_renderer, reduced_lod)
	var fill := _get_dict(forge.get("fill", {}))
	if bool(fill.get("active", false)):
		_draw_tower_reward_upgrade_muhon_waiver_feedback(
			canvas,
			{"muhon_waiver_text": str(fill.get("muhon_waiver_text", ""))},
			layout,
			reduced_lod
		)
	_last_tower_reward_upgrade_draw_receipt["mode"] = "chosik_forge"
	_last_tower_reward_upgrade_draw_receipt["normal_card_count"] = 0


func get_last_chosik_branch_pick_receipt() -> Dictionary:
	return _chosik_branch_pick.get_last_receipt() if _chosik_branch_pick != null else {}


func _is_chosik_branch_pick_view(modal_model: Dictionary) -> bool:
	return str(_get_dict(modal_model.get("chosik_socket", {})).get("view", "")) == "branch"


# 종파 선택: 굽은 카드 띠를 덮고 카드 자리마다 위쪽 큰 초식 그림·아래 한지 설명을 그린다(무공 카드 틀 없음).
func _draw_chosik_branch_pick(canvas: CanvasItem, modal_model: Dictionary, layout: Dictionary, icon_renderer: Object, reduced_lod: bool, cover_band: bool) -> void:
	if cover_band:
		_draw_tower_reward_upgrade_dynamic_card_band(canvas, _get_rect2(layout.get("card_band_rect", Rect2())), reduced_lod)
	_chosik_branch_pick.draw(
		canvas,
		_get_array(modal_model.get("cards", [])),
		_get_array(layout.get("card_rects", [])),
		icon_renderer,
		_cards._traditional_ornament_atlas_texture if _cards != null else null,
		_cards._traditional_card_paper_texture if _cards != null else null,
		reduced_lod,
		float(_get_dict(modal_model.get("chosik_socket", {})).get("time_sec", 0.0))
	)
	_last_tower_reward_upgrade_draw_receipt["mode"] = "chosik_branch_pick"
	_last_tower_reward_upgrade_draw_receipt["normal_card_count"] = 0


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		_tower_reward_upgrade_success_fx_host.queue_free()
	_tower_reward_upgrade_success_fx_host = null


func get_tower_reward_upgrade_chrome_status() -> Dictionary:
	var ready := _is_tower_reward_upgrade_chrome_ready()
	return {
		"path": TOWER_REWARD_UPGRADE_CHROME_PATH,
		"manifest_path": TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH,
		"source_size": TOWER_REWARD_UPGRADE_CHROME_SIZE,
		"placement": "uniform_aspect_fit",
		"approved_draw_policy": "bitmap_chrome_plus_live_content_only",
		"approved_chrome_promoted": ready,
		"source": "approved_imagegen_v1" if ready else "procedural_resource_load_fallback",
		"last_draw_source": _last_tower_reward_upgrade_chrome_source,
	}


func _is_tower_reward_upgrade_chrome_ready() -> bool:
	return (
		_tower_reward_upgrade_chrome_texture != null
		and Vector2i(_tower_reward_upgrade_chrome_texture.get_size())
		== TOWER_REWARD_UPGRADE_CHROME_SIZE
	)


func _is_tower_reward_current_owned_stamp_ready() -> bool:
	return (
		_tower_reward_current_owned_stamp_texture != null
		and _get_tower_reward_current_owned_stamp_source_size()
		== TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE
	)


func _get_tower_reward_current_owned_stamp_source_size() -> Vector2i:
	if _tower_reward_current_owned_stamp_texture == null:
		return Vector2i.ZERO
	return Vector2i(_tower_reward_current_owned_stamp_texture.get_size())


func prewarm_tower_reward_upgrade_success_fx() -> void:
	_ensure_tower_reward_upgrade_success_fx_host()
	_tower_reward_upgrade_success_fx_host.call("prewarm_node_pipeline")


func reset_tower_reward_upgrade_success_fx() -> void:
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		_tower_reward_upgrade_success_fx_host.call("reset_host")


func get_tower_reward_upgrade_success_fx_status() -> Dictionary:
	if (
		_tower_reward_upgrade_success_fx_host == null
		or not is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		return {}
	var status_value: Variant = _tower_reward_upgrade_success_fx_host.call(
		"get_pipeline_status"
	)
	return status_value as Dictionary if status_value is Dictionary else {}


func build_tower_reward_upgrade_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	var cards: Array = _get_array(modal_model.get("cards", []))
	var show_all_levels := bool(modal_model.get("show_all_levels", false))
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var card_count: int = cards.size()
	if show_all_levels:
		card_count = maxi(card_count, int(modal_model.get("max_level", 1)))
	else:
		card_count = maxi(card_count, 2 if has_next_level else 1)
	return _tower_reward_upgrade_layout.build_layout(
		view_size,
		card_count,
		show_all_levels,
		has_next_level,
		_is_tower_reward_upgrade_chrome_ready()
	)


func get_tower_reward_upgrade_action_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> String:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	return str(_tower_reward_upgrade_layout.action_at(layout, position))


func get_tower_reward_upgrade_card_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	return int(_tower_reward_upgrade_layout.get_card_index_at(layout, position))


func get_last_tower_reward_upgrade_lod_trace() -> String:
	return _last_tower_reward_upgrade_lod_trace


func get_last_tower_reward_upgrade_lod_reason() -> String:
	return _last_tower_reward_upgrade_lod_reason


func get_last_tower_reward_upgrade_draw_receipt() -> Dictionary:
	return _last_tower_reward_upgrade_draw_receipt.duplicate(true)


func build_tower_reward_upgrade_stat_rows(
	previous_text: String,
	current_text: String
) -> Array[Dictionary]:
	var previous_segments := _tower_reward_upgrade_stat_segments(previous_text)
	var current_segments := _tower_reward_upgrade_stat_segments(current_text)
	var rows: Array[Dictionary] = []
	for index in range(current_segments.size()):
		var current_segment := str(current_segments[index])
		var delta_labels: Array[String] = []
		if index < previous_segments.size():
			delta_labels = _tower_reward_numeric_delta_labels(
				str(previous_segments[index]),
				current_segment
			)
		rows.append({
			"text": current_segment,
			"delta": " ".join(delta_labels),
			"deltas": delta_labels,
		})
	return rows


func build_tower_reward_upgrade_card_content_layout(
	card_model: Dictionary,
	card_rect: Rect2
) -> Dictionary:
	var content_rect := Rect2(
		card_rect.position + Vector2(card_rect.size.x * 0.08, card_rect.size.y * 0.585),
		Vector2(card_rect.size.x * 0.84, card_rect.size.y * 0.35)
	)
	var preferred_font_size: int = clampi(int(round(card_rect.size.x * 0.046)), 10, 18)
	var font_size := preferred_font_size
	var packed_rows: Array[Dictionary] = []
	var capacity := 1
	while font_size >= 9:
		var line_height: float = float(font_size + 5)
		capacity = maxi(1, int(floor(content_rect.size.y / line_height)))
		packed_rows = _pack_tower_reward_upgrade_card_rows(
			card_model,
			content_rect.size.x,
			font_size
		)
		var fits_horizontal := _tower_reward_upgrade_rows_fit_width(
			packed_rows,
			content_rect.size.x,
			font_size
		)
		if (packed_rows.size() <= capacity and fits_horizontal) or font_size == 9:
			var baseline_y: float = content_rect.position.y + float(font_size)
			for row_index in range(packed_rows.size()):
				(packed_rows[row_index] as Dictionary)["baseline"] = Vector2(
					content_rect.position.x,
					baseline_y + float(row_index) * line_height
				)
			return {
				"content_rect": content_rect,
				"font_size": font_size,
				"line_height": line_height,
				"rows": packed_rows,
				"row_capacity": capacity,
				"fits": packed_rows.size() <= capacity and fits_horizontal,
				"fits_horizontal": fits_horizontal,
				"last_baseline_y": (
					baseline_y + float(maxi(0, packed_rows.size() - 1)) * line_height
				),
			}
		font_size -= 1
	return {}


func draw_tower_reward_upgrade_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	if canvas == null:
		return false
	var cards: Array = _get_array(modal_model.get("cards", []))
	if cards.is_empty():
		return false
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	var approved_chrome_ready := _is_tower_reward_upgrade_chrome_ready()
	var layout_uses_approved_chrome := (
		str(layout.get("layout_source", "")) == "approved_imagegen_v1"
	)
	if approved_chrome_ready != layout_uses_approved_chrome:
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	var panel_rect: Rect2 = _get_rect2(layout.get("panel_rect", Rect2()))
	if not panel_rect.has_area():
		return false
	var static_hud_lod := bool(modal_model.get("static_hud_lod", false))
	var high_refresh_lod := bool(modal_model.get("high_refresh_lod", false))
	var reduced_lod := static_hud_lod or high_refresh_lod
	_last_tower_reward_upgrade_lod_trace = "reduced-visible" if reduced_lod else "full"
	_last_tower_reward_upgrade_lod_reason = (
		"fps_cap"
		if static_hud_lod
		else ("high_refresh" if high_refresh_lod else "normal")
	)
	var card_rects: Array = _get_array(layout.get("card_rects", []))
	var upgrade_success := _get_dict(modal_model.get("upgrade_success", {}))
	var upgrade_success_active := bool(upgrade_success.get("active", false))
	var normal_card_count := 0 if upgrade_success_active else mini(cards.size(), card_rects.size())
	var transition_card_count := (
		1
		if (
			upgrade_success_active
			and not _get_dict(upgrade_success.get("display_card", {})).is_empty()
			and _get_rect2(upgrade_success.get("target_rect", Rect2())).has_area()
		)
		else 0
	)
	var current_highlight_count := 0
	var receipt_cards: Array = (
		[_get_dict(upgrade_success.get("display_card", {}))]
		if upgrade_success_active
		else cards
	)
	for receipt_card_value: Variant in receipt_cards:
		if (
			receipt_card_value is Dictionary
			and bool((receipt_card_value as Dictionary).get("is_current_level", false))
		):
			current_highlight_count += 1
	var baked_card_band_covered := (
		approved_chrome_ready
		and (
			upgrade_success_active
			or bool(layout.get("cover_baked_card_band", false))
		)
	)
	var card_shell_count := transition_card_count
	if not upgrade_success_active:
		card_shell_count = (
			normal_card_count
			if (
				not approved_chrome_ready
				or bool(layout.get("draw_card_shells", false))
			)
			else 0
		)
	var draw_mode := "compare"
	if upgrade_success_active:
		draw_mode = "transition_%s" % str(upgrade_success.get("display_stage", "current"))
	elif bool(modal_model.get("show_all_levels", false)):
		draw_mode = "show_all"
	elif not bool(modal_model.get("has_next_level", true)):
		draw_mode = "max_rank"
	_last_tower_reward_upgrade_draw_receipt = {
		"mode": draw_mode,
		"normal_card_count": normal_card_count,
		"transition_card_count": transition_card_count,
		"card_shell_count": card_shell_count,
		"baked_card_band_covered": baked_card_band_covered,
		"current_highlight_count": current_highlight_count,
		"current_owned_stamp_expected_count": current_highlight_count,
		"current_owned_stamp_draw_count": 0,
		"current_owned_stamp_approved_draw_count": 0,
		"current_owned_stamp_fallback_draw_count": 0,
		"current_owned_stamp_source": "none",
		"current_owned_stamp_rects": [],
		"current_owned_stamp_paints": [],
		"current_owned_stamp_asset_path": TOWER_REWARD_CURRENT_OWNED_STAMP_PATH,
		"current_owned_stamp_source_size": (
			_get_tower_reward_current_owned_stamp_source_size()
		),
		"current_owned_stamp_expected_source_size": TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE,
		"current_owned_stamp_asset_ready": _is_tower_reward_current_owned_stamp_ready(),
		"reduced_lod": reduced_lod,
		"current_owned_stamp_reduced_lod_visible": false,
		"muhon_waiver_feedback_expected": not str(
			upgrade_success.get("muhon_waiver_text", "")
		).is_empty(),
		"muhon_waiver_feedback_draw_count": 0,
		"muhon_waiver_feedback_reduced_lod_visible": false,
		"rank_transition_draw_count": 0,
		"rank_transition_from_text": "",
		"rank_transition_to_text": "",
		"rank_transition_alpha": 0.0,
		"delta_emphasis_count": 0,
	}
	if approved_chrome_ready:
		_draw_tower_reward_upgrade_approved_modal(
			canvas,
			modal_model,
			icon_renderer,
			layout,
			reduced_lod
		)
		_draw_tower_reward_upgrade_muhon_waiver_feedback(
			canvas,
			upgrade_success,
			layout,
			reduced_lod
		)
		_last_tower_reward_upgrade_chrome_source = "approved_imagegen_v1"
		_sync_tower_reward_upgrade_success_fx(canvas, modal_model)
		return true
	RuntimePerkTraditionalChrome.draw_backdrop(
		canvas,
		view_size,
		1.0,
		_cards._traditional_ornament_atlas_texture
	)
	_draw_tower_reward_upgrade_atmosphere(canvas, panel_rect, reduced_lod)
	RuntimePerkTraditionalChrome.draw_status_ledger(canvas, panel_rect, 1.0)
	_last_tower_reward_upgrade_chrome_source = "procedural_resource_load_fallback"
	var title := str(modal_model.get("title", ""))
	if not title.is_empty():
		var title_scale := float(layout.get("reference_scale", 1.0))
		RuntimePerkTraditionalChrome.draw_title_plaque(
			canvas,
			Rect2(
				panel_rect.position + Vector2(panel_rect.size.x * 0.22, 30.0 * title_scale),
				Vector2(panel_rect.size.x * 0.56, 78.0 * title_scale)
			),
			1.0
		)
		_text._draw_text_centered(
			canvas,
			title,
			panel_rect.position + Vector2(panel_rect.size.x * 0.5, 72.0 * float(layout.get("reference_scale", 1.0))),
			clampi(int(round(27.0 * float(layout.get("reference_scale", 1.0)))), 17, 30),
			Color(1.0, 225.0 / 255.0, 142.0 / 255.0)
		)
	_buttons._draw_tower_reward_modal_back_arrow(
		canvas,
		_get_rect2(layout.get("back_arrow_rect", Rect2())),
		str(modal_model.get("hover_action", "")) == "back_arrow",
		str(modal_model.get("pressed_action", "")) == "back_arrow"
	)
	var chosik_forge := _get_chosik_forge_model(modal_model)
	if not chosik_forge.is_empty():
		_draw_chosik_forge(canvas, chosik_forge, layout, icon_renderer, reduced_lod, true)
	elif _is_chosik_branch_pick_view(modal_model):
		_draw_chosik_branch_pick(canvas, modal_model, layout, icon_renderer, reduced_lod, false)
	elif upgrade_success_active:
		var display_card := _get_dict(upgrade_success.get("display_card", {}))
		var target_rect := _get_rect2(upgrade_success.get(
			"target_rect",
			layout.get("transition_card_rect", Rect2())
		))
		if not display_card.is_empty() and target_rect.has_area():
			_draw_tower_reward_upgrade_card(
				canvas,
				display_card,
				target_rect,
				icon_renderer,
				0,
				upgrade_success
			)
	else:
		for index in range(mini(cards.size(), card_rects.size())):
			if not (cards[index] is Dictionary) or not (card_rects[index] is Rect2):
				continue
			_draw_tower_reward_upgrade_card(
				canvas,
				cards[index] as Dictionary,
				card_rects[index] as Rect2,
				icon_renderer,
				index
			)
	var arrow_rect: Rect2 = _get_rect2(layout.get("arrow_rect", Rect2()))
	if arrow_rect.has_area() and not upgrade_success_active and _is_chosik_socket_arrow_visible(modal_model):
		_draw_tower_reward_upgrade_arrow(canvas, arrow_rect, reduced_lod)
	var chosik_procedural_notice := str(_get_dict(modal_model.get("chosik_socket", {})).get("notice", ""))
	if not chosik_procedural_notice.is_empty():
		_draw_chosik_socket_notice(canvas, _get_rect2(layout.get("checkbox_rect", Rect2())), chosik_procedural_notice, false, _get_rect2(layout.get("card_band_rect", Rect2())))
	else:
		_draw_tower_reward_upgrade_checkbox(
			canvas,
			_get_rect2(layout.get("checkbox_rect", Rect2())),
			bool(modal_model.get("show_all_levels", false)),
			str(modal_model.get(
				"show_all_text",
				TowerRewardPickLocalization.text("upgrade_show_all")
			)),
			str(modal_model.get("hover_action", "")) == "checkbox",
			str(modal_model.get("pressed_action", "")) == "checkbox"
		)
	_buttons._draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("back_button_rect", Rect2())),
		str(modal_model.get("back_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		false,
		"",
		str(modal_model.get("hover_action", "")) == "back",
		str(modal_model.get("pressed_action", "")) == "back",
		reduced_lod
	)
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var confirm_enabled := bool(modal_model.get(
		"confirm_enabled",
		modal_model.get("can_upgrade", true)
	))
	var confirm_text := str(modal_model.get(
		"confirm_text",
		TowerRewardPickLocalization.text("upgrade_confirm")
	))
	var secondary_text := ""
	if has_next_level:
		secondary_text = str(modal_model.get(
			"cost_text",
			TowerRewardPickLocalization.text(
				"upgrade_cost",
				{"amount": maxi(0, int(modal_model.get("cost", 0)))}
			)
		))
	else:
		confirm_text = str(modal_model.get(
			"max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		))
	_buttons._draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("confirm_button_rect", Rect2())),
		confirm_text,
		confirm_enabled,
		true,
		secondary_text,
		str(modal_model.get("hover_action", "")) == "confirm",
		str(modal_model.get("pressed_action", "")) == "confirm",
		reduced_lod
	)
	_draw_tower_reward_upgrade_muhon_waiver_feedback(
		canvas,
		upgrade_success,
		layout,
		reduced_lod
	)
	_sync_tower_reward_upgrade_success_fx(canvas, modal_model)
	return true


func _draw_tower_reward_upgrade_muhon_waiver_feedback(
	canvas: CanvasItem,
	upgrade_success: Dictionary,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	var text := str(upgrade_success.get("muhon_waiver_text", "")).strip_edges()
	if text.is_empty():
		return
	var panel_rect := _get_rect2(layout.get("panel_rect", Rect2()))
	var card_band_rect := _get_rect2(layout.get("card_band_rect", Rect2()))
	if not panel_rect.has_area() or not card_band_rect.has_area():
		return
	var scale := maxf(0.001, float(layout.get("reference_scale", 1.0)))
	var ribbon_size := Vector2(
		minf(panel_rect.size.x * 0.52, 560.0 * scale),
		38.0 * scale
	)
	var ribbon_rect := Rect2(
		Vector2(
			panel_rect.get_center().x - ribbon_size.x * 0.5,
			card_band_rect.position.y - ribbon_size.y - 5.0 * scale
		),
		ribbon_size
	)
	canvas.draw_rect(ribbon_rect, Color(0.025, 0.075, 0.095, 0.94), true)
	canvas.draw_rect(ribbon_rect, Color(0.38, 0.92, 0.91, 0.92), false, maxf(1.0, 1.5 * scale))
	_text._draw_text_centered_fitted(
		canvas,
		text,
		ribbon_rect.get_center() + Vector2(0.0, 5.0 * scale),
		clampi(int(round(18.0 * scale)), 13, 22),
		Color(0.78, 1.0, 0.94),
		ribbon_rect.size.x - 24.0 * scale,
		12
	)
	_last_tower_reward_upgrade_draw_receipt["muhon_waiver_feedback_draw_count"] = 1
	_last_tower_reward_upgrade_draw_receipt[
		"muhon_waiver_feedback_reduced_lod_visible"
	] = reduced_lod


func _draw_tower_reward_upgrade_approved_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	var chrome_rect: Rect2 = _get_rect2(layout.get("chrome_rect", Rect2()))
	if not chrome_rect.has_area():
		return
	canvas.draw_texture_rect(
		_tower_reward_upgrade_chrome_texture,
		chrome_rect,
		false
	)
	var scale := maxf(0.001, float(layout.get("reference_scale", 1.0)))
	var origin := _get_vector2(layout.get("reference_origin", Vector2.ZERO))
	var title := str(modal_model.get("title", ""))
	if not title.is_empty():
		_text._draw_text_centered_fitted(
			canvas,
			title,
			origin + Vector2(768.0, 90.0) * scale,
			clampi(int(round(30.0 * scale)), 18, 34),
			Color(1.0, 225.0 / 255.0, 142.0 / 255.0),
			620.0 * scale,
			14
		)
	var upgrade_success := _get_dict(modal_model.get("upgrade_success", {}))
	var upgrade_success_active := bool(upgrade_success.get("active", false))
	if upgrade_success_active or bool(layout.get("cover_baked_card_band", false)):
		_draw_tower_reward_upgrade_dynamic_card_band(
			canvas,
			_get_rect2(layout.get("card_band_rect", Rect2())),
			reduced_lod
		)
	_draw_tower_reward_approved_back_overlay(
		canvas,
		_get_rect2(layout.get("back_arrow_rect", Rect2())),
		str(modal_model.get("hover_action", "")) == "back_arrow",
		str(modal_model.get("pressed_action", "")) == "back_arrow"
	)
	var cards: Array = _get_array(modal_model.get("cards", []))
	var card_rects: Array = _get_array(layout.get("card_rects", []))
	var chosik_forge := _get_chosik_forge_model(modal_model)
	if not chosik_forge.is_empty():
		_draw_chosik_forge(
			canvas,
			chosik_forge,
			layout,
			icon_renderer,
			reduced_lod,
			not (upgrade_success_active or bool(layout.get("cover_baked_card_band", false)))
		)
	elif _is_chosik_branch_pick_view(modal_model):
		_draw_chosik_branch_pick(
			canvas,
			modal_model,
			layout,
			icon_renderer,
			reduced_lod,
			not (upgrade_success_active or bool(layout.get("cover_baked_card_band", false)))
		)
	elif upgrade_success_active:
		var display_card := _get_dict(upgrade_success.get("display_card", {}))
		var target_rect := _get_rect2(upgrade_success.get(
			"target_rect",
			layout.get("transition_card_rect", Rect2())
		))
		if not display_card.is_empty() and target_rect.has_area():
			_draw_tower_reward_upgrade_card(
				canvas,
				display_card,
				target_rect,
				icon_renderer,
				0,
				upgrade_success
			)
	else:
		var draw_card_shells := bool(layout.get("draw_card_shells", false))
		for index in range(mini(cards.size(), card_rects.size())):
			if not (cards[index] is Dictionary) or not (card_rects[index] is Rect2):
				continue
			if draw_card_shells:
				_draw_tower_reward_upgrade_card(
					canvas,
					cards[index] as Dictionary,
					card_rects[index] as Rect2,
					icon_renderer,
					index
				)
			else:
				_draw_tower_reward_upgrade_card_content_only(
					canvas,
					cards[index] as Dictionary,
					card_rects[index] as Rect2,
					icon_renderer
				)
	var arrow_rect := _get_rect2(layout.get("arrow_rect", Rect2()))
	if arrow_rect.has_area() and not upgrade_success_active and _is_chosik_socket_arrow_visible(modal_model):
		_draw_tower_reward_upgrade_arrow(canvas, arrow_rect, reduced_lod)
	var chosik_notice := str(_get_dict(modal_model.get("chosik_socket", {})).get("notice", ""))
	if not chosik_notice.is_empty():
		_draw_chosik_socket_notice(canvas, _get_rect2(layout.get("checkbox_rect", Rect2())), chosik_notice, true, _get_rect2(layout.get("card_band_rect", Rect2())), _get_rect2(layout.get("checkbox_box_rect", Rect2())))
	else:
		_draw_tower_reward_approved_checkbox_content(
			canvas,
			_get_rect2(layout.get("checkbox_rect", Rect2())),
			bool(modal_model.get("show_all_levels", false)),
			str(modal_model.get(
				"show_all_text",
				TowerRewardPickLocalization.text("upgrade_show_all")
			)),
			str(modal_model.get("hover_action", "")) == "checkbox",
			str(modal_model.get("pressed_action", "")) == "checkbox"
		)
	_draw_tower_reward_approved_button_content(
		canvas,
		_get_rect2(layout.get("back_button_rect", Rect2())),
		str(modal_model.get("back_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		"",
		str(modal_model.get("hover_action", "")) == "back",
		str(modal_model.get("pressed_action", "")) == "back",
		reduced_lod
	)
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var confirm_enabled := bool(modal_model.get(
		"confirm_enabled",
		modal_model.get("can_upgrade", true)
	))
	var confirm_text := str(modal_model.get(
		"confirm_text",
		TowerRewardPickLocalization.text("upgrade_confirm")
	))
	var secondary_text := ""
	if has_next_level:
		secondary_text = str(modal_model.get(
			"cost_text",
			TowerRewardPickLocalization.text(
				"upgrade_cost",
				{"amount": maxi(0, int(modal_model.get("cost", 0)))}
			)
		))
	else:
		confirm_text = str(modal_model.get(
			"max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		))
	_draw_tower_reward_approved_button_content(
		canvas,
		_get_rect2(layout.get("confirm_button_rect", Rect2())),
		confirm_text,
		confirm_enabled,
		secondary_text,
		str(modal_model.get("hover_action", "")) == "confirm",
		str(modal_model.get("pressed_action", "")) == "confirm",
		reduced_lod
	)


# 초식 소켓 강화 모달에는 화살표가 없다(종파 선택·5단 완성은 나란히 고르는 카드, 강화는 구슬 채우기 화면).
func _is_chosik_socket_arrow_visible(modal_model: Dictionary) -> bool:
	var chosik_modal := _get_dict(modal_model.get("chosik_socket", {}))
	return (
		chosik_modal.is_empty()
		or (str(chosik_modal.get("phase", "")) == "compare" and str(chosik_modal.get("view", "")) != "forge")
	)


# 초식 소켓 강화 모달의 체크박스 자리 안내(종파 선택·5단 완성·완성 뒤 보기). 비교 단계는 안내 없이
# 체크박스("모든 단계 보기")를 그대로 쓴다. 승인 크롬은 네모가 그림에 박혀 있어 그 안에 ◆ 를 찍어
# 글머리표로 쓰고(체크 표시 아님), 문구는 카드 띠 오른쪽 끝까지 쓸 수 있다. 절차 크롬은 가운데 정렬.
func _draw_chosik_socket_notice(canvas: CanvasItem, rect: Rect2, notice: String, approved_chrome: bool, band_rect: Rect2 = Rect2(), baked_box: Rect2 = Rect2()) -> void:
	if not rect.has_area() or notice.strip_edges().is_empty():
		return
	var font_size: int = clampi(int(round(rect.size.y * 0.34)), 12, 22)
	var text_color := Color(235.0 / 255.0, 219.0 / 255.0, 178.0 / 255.0)
	if not approved_chrome:
		_text._draw_text_centered_fitted(
			canvas,
			notice,
			rect.get_center(),
			font_size,
			text_color,
			band_rect.size.x - 24.0 if band_rect.has_area() else rect.size.x,
			10
		)
		return
	# 그림에 박힌 금테 네모의 실측 자리(레이아웃 checkbox_box_rect)에 ◆ 를 앉힌다. 없으면 예전 추정 자리.
	var box_size := minf(rect.size.y * 0.68, 32.0)
	var box := Rect2(Vector2(rect.position.x, rect.get_center().y - box_size * 0.5), Vector2.ONE * box_size)
	if baked_box.has_area():
		box = baked_box
		box_size = minf(baked_box.size.x, baked_box.size.y)
	_text._draw_text_centered(canvas, "\u25c6", box.get_center() + Vector2(0.0, box_size * 0.02), clampi(int(round(box_size * 0.56)), 10, 26), Color(1.0, 224.0 / 255.0, 132.0 / 255.0))
	_text._draw_text_fitted(
		canvas,
		notice,
		Vector2(box.end.x + 12.0, rect.get_center().y + 7.0),
		font_size,
		text_color,
		maxf(1.0, maxf(rect.end.x, band_rect.end.x - 12.0) - box.end.x - 12.0),
		10
	)


func _draw_tower_reward_upgrade_dynamic_card_band(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool
) -> void:
	if not rect.has_area():
		return
	var fill := Color(5.0 / 255.0, 13.0 / 255.0, 19.0 / 255.0, 0.985)
	canvas.draw_rect(rect.grow(5.0), fill, true)
	canvas.draw_rect(
		rect.grow(2.0),
		Color(128.0 / 255.0, 94.0 / 255.0, 47.0 / 255.0, 0.76),
		false,
		2.0
	)
	if reduced_lod:
		return
	var center_y := rect.get_center().y
	canvas.draw_line(
		Vector2(rect.position.x + 12.0, center_y),
		Vector2(rect.end.x - 12.0, center_y),
		Color(77.0 / 255.0, 133.0 / 255.0, 128.0 / 255.0, 0.12),
		1.0
	)


func _draw_tower_reward_upgrade_card_content_only(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	var choice: Dictionary = _get_dict(card_model.get("choice", card_model)).duplicate(true)
	var display_level := int(card_model.get(
		"display_level",
		card_model.get("level", choice.get("next_level", choice.get("level", 1)))
	))
	choice["next_level"] = display_level
	choice["level"] = display_level
	var compact := rect.size.y < 250.0
	if compact:
		var icon_size := clampf(minf(rect.size.x * 0.22, rect.size.y * 0.58), 36.0, 74.0)
		var icon_center := rect.position + Vector2(icon_size * 0.72, rect.size.y * 0.50)
		_cards._draw_icon(
			canvas,
			icon_renderer,
			choice,
			Rect2(icon_center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size),
			1.0
		)
		var name_center := Vector2(
			rect.position.x + rect.size.x * 0.64,
			rect.position.y + rect.size.y * 0.35
		)
		_text._draw_text_centered_fitted(
			canvas,
			str(choice.get("name", "")),
			name_center,
			clampi(int(round(rect.size.x * 0.055)), 12, 24),
			Color(48.0 / 255.0, 39.0 / 255.0, 29.0 / 255.0),
			rect.size.x * 0.62,
			10
		)
		_text._draw_text_centered(
			canvas,
			_labels._level_text(choice),
			Vector2(name_center.x, rect.position.y + rect.size.y * 0.56),
			clampi(int(round(rect.size.x * 0.045)), 11, 18),
			Color(112.0 / 255.0, 79.0 / 255.0, 38.0 / 255.0)
		)
	else:
		_draw_tower_reward_upgrade_card_identity(canvas, choice, rect, icon_renderer)
	if compact:
		_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)
		return
	var content_layout := build_tower_reward_upgrade_card_content_layout(card_model, rect)
	var content_rect: Rect2 = content_layout.get("content_rect", Rect2())
	var font_size := int(content_layout.get("font_size", 12))
	for row_value: Variant in _get_array(content_layout.get("rows", [])):
		var row: Dictionary = _get_dict(row_value)
		var baseline: Vector2 = row.get("baseline", Vector2.ZERO)
		var row_text := str(row.get("text", ""))
		var continuation := bool(row.get("continuation", false))
		_text._draw_text(
			canvas,
			row_text if continuation else "- %s" % row_text,
			baseline + (Vector2(_text._get_text_size(_text._get_font(), "- ", font_size).x, 0.0) if continuation else Vector2.ZERO),
			font_size,
			Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
		)
		var delta := str(row.get("delta", ""))
		if delta.is_empty():
			continue
		var delta_width := _text._get_text_size(_text._get_font(), delta, font_size).x
		_text._draw_text(
			canvas,
			delta,
			Vector2(maxf(baseline.x, content_rect.end.x - delta_width), baseline.y),
			font_size,
			Color(24.0 / 255.0, 112.0 / 255.0, 61.0 / 255.0)
		)
	_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)


func _draw_tower_reward_upgrade_card_identity(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	var icon_color := _get_color(choice.get(
		"icon_color",
		Color(100.0 / 255.0, 150.0 / 255.0, 1.0)
	))
	var rarity := str(choice.get("rarity", "common"))
	var is_premium := (
		bool(choice.get("is_unique", false))
		or rarity == "legendary"
		or rarity == "mythic"
	)
	var medallion := _cards.get_card_medallion_geometry(rect)
	var icon_size := float(medallion.get("icon_size", 56.0))
	var icon_center: Vector2 = medallion.get("center", rect.get_center())
	var medallion_radius := float(medallion.get(
		"radius",
		icon_size * CARD_MEDALLION_RADIUS_RATIO
	))
	canvas.draw_circle(
		icon_center,
		medallion_radius + CARD_MEDALLION_RIM_PAD,
		Color(44.0 / 255.0, 31.0 / 255.0, 20.0 / 255.0, 0.94)
	)
	canvas.draw_circle(
		icon_center,
		medallion_radius + 1.0,
		Color(17.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, 0.96)
	)
	canvas.draw_arc(
		icon_center,
		medallion_radius + 2.0,
		0.0,
		TAU,
		32,
		Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.90),
		2.0
	)
	canvas.draw_arc(
		icon_center,
		medallion_radius - 3.0,
		0.0,
		TAU,
		32,
		Color(icon_color.r, icon_color.g, icon_color.b, 0.48),
		1.2
	)
	var icon_draw_size := icon_size * CARD_ICON_DRAW_SCALE
	_cards._draw_icon(
		canvas,
		icon_renderer,
		choice,
		Rect2(
			icon_center - Vector2.ONE * icon_draw_size * 0.5,
			Vector2.ONE * icon_draw_size
		),
		1.0
	)
	RuntimePerkTraditionalChrome.draw_medallion_finish(
		canvas,
		icon_center,
		medallion_radius,
		bool(choice.get("is_gold_conversion", false)),
		1.0
	)
	var nameplate_h := clampf(rect.size.y * CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var nameplate_y := float(medallion.get(
		"nameplate_top",
		rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO
	))
	var nameplate := Rect2(
		Vector2(rect.position.x + 18.0, nameplate_y),
		Vector2(maxf(40.0, rect.size.x - 36.0), nameplate_h)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(
		canvas,
		nameplate,
		false,
		is_premium,
		1.0
	)
	var name_color := (
		Color(1.0, 218.0 / 255.0, 116.0 / 255.0)
		if is_premium
		else Color(235.0 / 255.0, 222.0 / 255.0, 188.0 / 255.0)
	)
	_text._draw_text_centered_fitted(
		canvas,
		str(choice.get("name", "")),
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(rect.size.x * 0.072)), 13, 24),
		name_color,
		nameplate.size.x - 16.0,
		11
	)
	var rank_y := nameplate.end.y + maxf(14.0, rect.size.y * 0.045)
	_text._draw_text_centered(
		canvas,
		_labels._level_text(choice),
		Vector2(rect.get_center().x, rank_y),
		clampi(int(round(rect.size.x * 0.057)), 11, 18),
		_labels._level_color(choice, is_premium, 1.0)
	)


func _draw_tower_reward_upgrade_current_highlight(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2
) -> void:
	if not bool(card_model.get("is_current_level", false)):
		return
	var border := rect.grow(-maxf(4.0, rect.size.x * 0.018))
	# Preserve the stamp anchor while confining current-state light to the icon ring.
	var radius := minf(rect.size.x, rect.size.y) * 0.23
	var center := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.23)
	canvas.draw_circle(center, radius, Color(1.0, 0.82, 0.36, 0.16))
	var stamp_receipt := _paint_tower_reward_current_owned_stamp(canvas, rect, border)
	if bool(stamp_receipt.get("drawn", false)):
		_record_tower_reward_current_owned_stamp_draw(stamp_receipt)


func _paint_tower_reward_current_owned_stamp(
	canvas: CanvasItem,
	card_rect: Rect2,
	border: Rect2
) -> Dictionary:
	var stamp_size := clampf(card_rect.size.x * 0.125, 26.0, 36.0)
	stamp_size = minf(stamp_size, minf(border.size.x, border.size.y))
	var stamp_half := stamp_size * 0.5
	var seal_center := border.position + Vector2(border.size.x * 0.10, border.size.y * 0.075)
	seal_center.x = clampf(
		seal_center.x,
		border.position.x + stamp_half + 2.0,
		border.end.x - stamp_half - 2.0
	)
	seal_center.y = clampf(
		seal_center.y,
		border.position.y + stamp_half + 2.0,
		border.end.y - stamp_half - 2.0
	)
	var stamp_rect := Rect2(
		seal_center - Vector2.ONE * stamp_half,
		Vector2.ONE * stamp_size
	)
	if _is_tower_reward_current_owned_stamp_ready():
		canvas.draw_texture_rect(
			_tower_reward_current_owned_stamp_texture,
			stamp_rect,
			false
		)
		return {
			"drawn": true,
			"source": "approved_imagegen_v1",
			"rect": stamp_rect,
			"card_rect": card_rect,
			"border_rect": border,
			"contained": border.grow(0.01).encloses(stamp_rect),
		}
	var seal_radius := clampf(card_rect.size.x * 0.026, 4.0, 9.0)
	canvas.draw_circle(seal_center, seal_radius + 3.0, Color(20.0 / 255.0, 39.0 / 255.0, 43.0 / 255.0, 0.94))
	canvas.draw_circle(seal_center, seal_radius, Color(1.0, 211.0 / 255.0, 101.0 / 255.0, 0.96))
	var fallback_rect := Rect2(
		seal_center - Vector2.ONE * (seal_radius + 3.0),
		Vector2.ONE * (seal_radius + 3.0) * 2.0
	)
	return {
		"drawn": true,
		"source": "procedural_fallback",
		"rect": fallback_rect,
		"card_rect": card_rect,
		"border_rect": border,
		"contained": border.grow(0.01).encloses(fallback_rect),
	}


func _record_tower_reward_current_owned_stamp_draw(stamp_receipt: Dictionary) -> void:
	if _last_tower_reward_upgrade_draw_receipt.is_empty():
		return
	var source := str(stamp_receipt.get("source", "none"))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_draw_count"] = (
		int(_last_tower_reward_upgrade_draw_receipt.get(
			"current_owned_stamp_draw_count",
			0
		)) + 1
	)
	if source == "approved_imagegen_v1":
		_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_approved_draw_count"] = (
			int(_last_tower_reward_upgrade_draw_receipt.get(
				"current_owned_stamp_approved_draw_count",
				0
			)) + 1
		)
	elif source == "procedural_fallback":
		_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_fallback_draw_count"] = (
			int(_last_tower_reward_upgrade_draw_receipt.get(
				"current_owned_stamp_fallback_draw_count",
				0
			)) + 1
		)
	var previous_source := str(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_source",
		"none"
	))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_source"] = (
		source
		if previous_source in ["none", source]
		else "mixed"
	)
	var stamp_rects: Array = _get_array(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_rects",
		[]
	))
	stamp_rects.append(_get_rect2(stamp_receipt.get("rect", Rect2())))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_rects"] = stamp_rects
	var stamp_paints: Array = _get_array(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_paints",
		[]
	))
	stamp_paints.append(stamp_receipt.duplicate(true))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_paints"] = stamp_paints
	if bool(_last_tower_reward_upgrade_draw_receipt.get("reduced_lod", false)):
		_last_tower_reward_upgrade_draw_receipt[
			"current_owned_stamp_reduced_lod_visible"
		] = true


func _draw_tower_reward_approved_back_overlay(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool,
	pressed: bool
) -> void:
	if not rect.has_area() or not (hovered or pressed):
		return
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.46
	canvas.draw_circle(
		center,
		radius,
		Color(0.20, 0.86, 0.80, 0.10 if hovered and not pressed else 0.18)
	)
	canvas.draw_arc(center, radius, 0.0, TAU, 36, Color(0.42, 0.96, 0.88, 0.72), 2.0)


func _draw_tower_reward_approved_checkbox_content(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool,
	pressed: bool
) -> void:
	if not rect.has_area():
		return
	if hovered or pressed:
		canvas.draw_rect(
			rect.grow(3.0),
			Color(0.18, 0.78, 0.72, 0.08 if hovered and not pressed else 0.14),
			true
		)
	var box_size := minf(rect.size.y * 0.68, 32.0)
	var box := Rect2(
		Vector2(rect.position.x, rect.get_center().y - box_size * 0.5),
		Vector2.ONE * box_size
	)
	if checked:
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.18, box.size.y * 0.54),
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			box.position + Vector2(box.size.x * 0.84, box.size.y * 0.18),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
	_text._draw_text_fitted(
		canvas,
		label,
		Vector2(box.end.x + 12.0, rect.get_center().y + 7.0),
		clampi(int(round(rect.size.y * 0.34)), 12, 22),
		Color(235.0 / 255.0, 219.0 / 255.0, 178.0 / 255.0),
		maxf(1.0, rect.end.x - box.end.x - 12.0),
		10
	)


func _draw_tower_reward_approved_button_content(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	secondary: String,
	hovered: bool,
	pressed: bool,
	reduced_lod: bool
) -> void:
	if not rect.has_area():
		return
	var overlay_rect := rect.grow(-6.0 if pressed else -3.0)
	if hovered and enabled:
		canvas.draw_rect(
			overlay_rect,
			Color(0.35, 0.96, 0.86, 0.08 if reduced_lod else 0.13),
			true
		)
	elif pressed and enabled:
		canvas.draw_rect(overlay_rect, Color(0.01, 0.03, 0.04, 0.24), true)
	elif not enabled:
		canvas.draw_rect(overlay_rect, Color(0.02, 0.03, 0.04, 0.38), true)
	var label_center := rect.get_center() + Vector2(0.0, -7.0 if not secondary.is_empty() else 1.0)
	_text._draw_text_centered_fitted(
		canvas,
		label,
		label_center,
		clampi(int(round(rect.size.y * 0.27)), 13, 25),
		Color(247.0 / 255.0, 234.0 / 255.0, 198.0 / 255.0, 1.0 if enabled else 0.55),
		rect.size.x - 32.0,
		11
	)
	if not secondary.is_empty():
		_text._draw_text_centered_fitted(
			canvas,
			secondary,
			rect.get_center() + Vector2(0.0, rect.size.y * 0.22),
			clampi(int(round(rect.size.y * 0.15)), 9, 14),
			Color(230.0 / 255.0, 205.0 / 255.0, 143.0 / 255.0, 0.92),
			rect.size.x - 30.0,
			8
		)


func _sync_tower_reward_upgrade_success_fx(
	canvas: CanvasItem,
	modal_model: Dictionary
) -> void:
	var success_value: Variant = modal_model.get("upgrade_success", {})
	var success_model: Dictionary = (
		success_value as Dictionary
		if success_value is Dictionary
		else {}
	)
	if success_model.is_empty() or not bool(success_model.get("active", false)):
		reset_tower_reward_upgrade_success_fx()
		return
	_ensure_tower_reward_upgrade_success_fx_host()
	if (
		_tower_reward_upgrade_success_fx_host.get_parent() == null
		and not _tower_reward_upgrade_success_host_attachment_pending
	):
		_tower_reward_upgrade_success_host_attachment_pending = true
		canvas.call_deferred("add_child", _tower_reward_upgrade_success_fx_host)
	_tower_reward_upgrade_success_fx_host.call("sync_effect", success_model)


func _ensure_tower_reward_upgrade_success_fx_host() -> void:
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		return
	_tower_reward_upgrade_success_fx_host = TowerRewardUpgradeSuccessFxHost.new()
	_tower_reward_upgrade_success_host_attachment_pending = false


func _draw_tower_reward_upgrade_atmosphere(
	canvas: CanvasItem,
	panel_rect: Rect2,
	reduced_lod: bool
) -> void:
	var mist_count := 2 if reduced_lod else 5
	for mist_index in range(mist_count):
		var ratio := (float(mist_index) + 0.5) / float(mist_count)
		var mist_y := panel_rect.position.y + panel_rect.size.y * (0.18 + ratio * 0.62)
		var half_width := panel_rect.size.x * (0.22 + 0.055 * float(mist_index % 3))
		canvas.draw_line(
			Vector2(panel_rect.get_center().x - half_width, mist_y),
			Vector2(panel_rect.get_center().x + half_width, mist_y + 5.0),
			Color(0.46, 0.73, 0.76, 0.025 if reduced_lod else 0.045),
			12.0 if reduced_lod else 18.0
		)
	var star_count := 4 if reduced_lod else 10
	for star_index in range(star_count):
		var side := -1.0 if star_index % 2 == 0 else 1.0
		var tier := float(star_index / 2)
		var center := panel_rect.get_center() + Vector2(
			side * (panel_rect.size.x * 0.42 - fmod(tier * 19.0, 48.0)),
			-panel_rect.size.y * 0.34 + tier * 48.0
		)
		var radius := 2.0 + float(star_index % 3)
		canvas.draw_line(center - Vector2(radius, 0.0), center + Vector2(radius, 0.0), Color(1.0, 0.78, 0.35, 0.42), 1.0)
		canvas.draw_line(center - Vector2(0.0, radius), center + Vector2(0.0, radius), Color(1.0, 0.91, 0.62, 0.52), 1.0)


func _tower_reward_upgrade_stat_segments(text: String) -> Array[String]:
	var normalized := text.replace("\r\n", "\n").replace("\r", "\n")
	var result: Array[String] = []
	for line_value: Variant in normalized.split("\n", false):
		for segment_value: Variant in str(line_value).split(",", false):
			var segment := str(segment_value).strip_edges()
			if not segment.is_empty():
				result.append(segment)
	return result


func _tower_reward_numeric_delta_labels(
	previous_text: String,
	current_text: String
) -> Array[String]:
	var previous_tokens: Array[Dictionary] = RuntimePerkDescriptionEmphasis.numeric_tokens(
		previous_text
	)
	var current_tokens: Array[Dictionary] = RuntimePerkDescriptionEmphasis.numeric_tokens(
		current_text
	)
	var labels: Array[String] = []
	for token_index in range(mini(previous_tokens.size(), current_tokens.size())):
		var previous_token: Dictionary = previous_tokens[token_index]
		var current_token: Dictionary = current_tokens[token_index]
		if str(previous_token.get("unit_key", "")) != str(current_token.get("unit_key", "")):
			continue
		var delta := absf(
			float(current_token.get("value", 0.0))
			- float(previous_token.get("value", 0.0))
		)
		if delta <= 0.0001:
			continue
		labels.append("(▲%s%s)" % [
			_tower_reward_delta_number(delta),
			str(current_token.get("unit", "")),
		])
	return labels


func _tower_reward_delta_number(delta: float) -> String:
	if is_equal_approx(delta, round(delta)):
		return str(int(round(delta)))
	return ("%.2f" % delta).trim_suffix("0").trim_suffix(".")


# The stat rows a card lists before wrapping. Drawing and the upgrade sound both
# read this one source, so a card rings exactly one delta ping per delta it shows.
func _tower_reward_upgrade_card_source_rows(card_model: Dictionary) -> Array:
	var source_rows: Array = _get_array(card_model.get("stat_rows", []))
	if source_rows.is_empty():
		var choice: Dictionary = _get_dict(card_model.get("choice", card_model))
		var description := str(card_model.get(
			"description",
			choice.get("description", "")
		))
		var previous_description := str(card_model.get("previous_description", ""))
		if not previous_description.is_empty():
			source_rows = build_tower_reward_upgrade_stat_rows(
				previous_description,
				description
			)
		else:
			for segment: String in _tower_reward_upgrade_stat_segments(description):
				source_rows.append({"text": segment, "delta": ""})
	return source_rows


func count_tower_reward_upgrade_card_deltas(card_model: Dictionary) -> int:
	var count := 0
	for source_value: Variant in _tower_reward_upgrade_card_source_rows(card_model):
		if not str(_get_dict(source_value).get("delta", "")).strip_edges().is_empty():
			count += 1
	return count


func _pack_tower_reward_upgrade_card_rows(
	card_model: Dictionary,
	max_width: float,
	font_size: int
) -> Array[Dictionary]:
	var source_rows := _tower_reward_upgrade_card_source_rows(card_model)
	var packed: Array[Dictionary] = []
	for source_value: Variant in source_rows:
		var source: Dictionary = _get_dict(source_value)
		var text := str(source.get("text", "")).strip_edges()
		var delta := str(source.get("delta", "")).strip_edges()
		if text.is_empty() and delta.is_empty():
			continue
		var prefix_width := _text._get_text_size(_text._get_font(), "• ", font_size).x
		var delta_width := _text._get_text_size(_text._get_font(), delta, font_size).x
		var delta_gap := (
			_text._get_text_size(_text._get_font(), "  ", font_size).x
			if not delta.is_empty()
			else 0.0
		)
		var text_width := maxf(
			1.0,
			max_width - prefix_width - delta_width - delta_gap
		)
		var wrapped: Array = _text._wrap_text_px(text, font_size, text_width, 12)
		if wrapped.is_empty() and not text.is_empty():
			wrapped.append(text)
		for line_index in range(wrapped.size()):
			packed.append({
				"text": str(wrapped[line_index]),
				"delta": delta if line_index == wrapped.size() - 1 else "",
				"continuation": line_index > 0,
			})
		if wrapped.is_empty() and not delta.is_empty():
			packed.append({"text": "", "delta": delta})
	return packed


func _tower_reward_upgrade_rows_fit_width(
	rows: Array[Dictionary],
	max_width: float,
	font_size: int
) -> bool:
	var font := _text._get_font()
	for row: Dictionary in rows:
		var line := "• %s" % str(row.get("text", ""))
		var delta := str(row.get("delta", ""))
		if not delta.is_empty():
			line += "  %s" % delta
		if _text._get_text_size(font, line, font_size).x > max_width + 0.5:
			return false
	return true


func _draw_tower_reward_upgrade_card(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	paper_variant: int,
	upgrade_success: Dictionary = {}
) -> void:
	var choice: Dictionary = _get_dict(card_model.get("choice", card_model)).duplicate(true)
	var display_level: int = int(card_model.get(
		"display_level",
		card_model.get("level", choice.get("next_level", choice.get("level", 1)))
	))
	# While the upgraded card holds, its rank line spells out the climb instead.
	var rank_from_text := ""
	var rank_to_text := ""
	var hold_elapsed := -1.0
	if str(upgrade_success.get("display_stage", "")) == "upgraded":
		choice["next_level"] = int(upgrade_success.get("display_level_from", display_level))
		rank_from_text = _labels._level_text(choice)
		choice["next_level"] = int(upgrade_success.get("display_level_to", display_level))
		rank_to_text = _labels._level_text(choice)
		if (
			not rank_from_text.is_empty()
			and not rank_to_text.is_empty()
			and rank_from_text != rank_to_text
		):
			hold_elapsed = float(upgrade_success.get("elapsed", 0.0))
			choice["hide_level_text"] = true
	choice["next_level"] = display_level
	choice["level"] = display_level
	var role := str(card_model.get("role", "level"))
	var cool_tone: bool = role == "next" or bool(card_model.get("cool_tone", false))
	# 초식 모달의 고르는 카드는 hover·누름에 살짝 들리고 밝아진다(hover_blend, 실루엣 안쪽 표시 UI-008).
	_cards._draw_card(canvas, choice, rect, bool(card_model.get("selected", false)), 1.0, icon_renderer, clampf(float(card_model.get("hover_blend", 0.0)), 0.0, 1.0), paper_variant)
	if cool_tone:
		canvas.draw_rect(
			rect.grow(-7.0),
			Color(120.0 / 255.0, 195.0 / 255.0, 220.0 / 255.0, 0.12),
			true
		)
		canvas.draw_rect(
			rect.grow(-5.0),
			Color(112.0 / 255.0, 196.0 / 255.0, 225.0 / 255.0, 0.88),
			false,
			2.0
		)
	var content_layout := build_tower_reward_upgrade_card_content_layout(card_model, rect)
	var content_rect: Rect2 = content_layout.get("content_rect", Rect2())
	var font_size: int = int(content_layout.get("font_size", 12))
	var text_color := (
		Color(22.0 / 255.0, 54.0 / 255.0, 65.0 / 255.0)
		if cool_tone
		else Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
	)
	var delta_index := 0
	for row_value: Variant in _get_array(content_layout.get("rows", [])):
		var row: Dictionary = _get_dict(row_value)
		var baseline: Vector2 = row.get("baseline", Vector2.ZERO)
		var row_text := str(row.get("text", ""))
		if bool(row.get("continuation", false)):
			_text._draw_text(canvas, row_text, baseline + Vector2(_text._get_text_size(_text._get_font(), "• ", font_size).x, 0.0), font_size, text_color)
		else:
			_text._draw_text(canvas, "• %s" % row_text, baseline, font_size, text_color)
		var delta := str(row.get("delta", ""))
		if delta.is_empty():
			continue
		var delta_width := _text._get_text_size(_text._get_font(), delta, font_size).x
		var delta_position := Vector2(maxf(baseline.x, content_rect.end.x - delta_width), baseline.y)
		var delta_color := Color(24.0 / 255.0, 112.0 / 255.0, 61.0 / 255.0)
		if hold_elapsed < 0.0:
			_text._draw_text(canvas, delta, delta_position, font_size, delta_color)
			continue
		_draw_tower_reward_upgrade_hold_delta(
			canvas,
			delta,
			delta_position,
			delta_width,
			font_size,
			delta_color,
			hold_elapsed - (
				TOWER_REWARD_UPGRADE_DELTA_REVEAL_START_SEC
				+ TOWER_REWARD_UPGRADE_DELTA_STAGGER_SEC * float(delta_index)
			)
		)
		delta_index += 1
	if hold_elapsed >= 0.0:
		_draw_tower_reward_upgrade_rank_transition(
			canvas,
			rect,
			rank_from_text,
			rank_to_text,
			hold_elapsed
		)
	_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)


# The old rank stays as a muted reference, a brass arrow slides in, then the new
# rank rises into place larger in seal vermilion with a warm wash flaring behind.
func _draw_tower_reward_upgrade_rank_transition(
	canvas: CanvasItem,
	rect: Rect2,
	from_text: String,
	to_text: String,
	elapsed: float
) -> void:
	var t := clampf(
		(elapsed - TOWER_REWARD_UPGRADE_RANK_REVEAL_START_SEC)
		/ TOWER_REWARD_UPGRADE_RANK_REVEAL_SEC,
		0.0,
		1.0
	)
	var font: Font = _text._get_font()
	if t <= 0.0 or font == null:
		return
	var from_size: int = clampi(int(round(rect.size.x * 0.057)), 11, 18)
	var to_size: int = clampi(int(round(float(from_size) * 1.35)), 13, 24)
	var nameplate_h := clampf(rect.size.y * CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var rank_y := (
		rect.position.y
		+ rect.size.y * CARD_NAMEPLATE_TOP_RATIO
		+ nameplate_h
		+ maxf(14.0, rect.size.y * 0.045)
	)
	var from_width := _text._get_text_size(font, from_text, from_size).x
	var to_width := _text._get_text_size(font, to_text, to_size).x
	var arrow_width := float(from_size) * 0.55
	var gap := float(from_size) * 0.45
	var left := rect.get_center().x - (from_width + gap + arrow_width + gap + to_width) * 0.5
	var from_alpha := smoothstep(0.0, 0.45, t)
	var arrow_alpha := smoothstep(0.2, 0.6, t)
	var to_alpha := smoothstep(0.35, 1.0, t)
	var to_center := Vector2(
		left + from_width + gap + arrow_width + gap + to_width * 0.5,
		rank_y + (1.0 - to_alpha) * float(to_size) * 0.35
	)
	var flare := exp(-pow(
		(elapsed - TOWER_REWARD_UPGRADE_RANK_REVEAL_START_SEC - TOWER_REWARD_UPGRADE_RANK_REVEAL_SEC * 0.8)
		/ 0.085,
		2.0
	))
	_draw_tower_reward_upgrade_hold_wash(
		canvas,
		Vector2(to_center.x, rank_y),
		Vector2(to_width + float(to_size) * 2.2, float(to_size) * 2.1),
		0.5 * flare + 0.3 * to_alpha
	)
	_text._draw_text_centered(
		canvas,
		from_text,
		Vector2(left + from_width * 0.5, rank_y),
		from_size,
		Color(
			TOWER_REWARD_UPGRADE_RANK_FROM_COLOR,
			TOWER_REWARD_UPGRADE_RANK_FROM_COLOR.a * from_alpha
		)
	)
	var arrow_x := left + from_width + gap - (1.0 - arrow_alpha) * 4.0
	var arrow_half_height := float(from_size) * 0.31
	canvas.draw_colored_polygon(
		PackedVector2Array([
			Vector2(arrow_x, rank_y - arrow_half_height),
			Vector2(arrow_x + arrow_width, rank_y),
			Vector2(arrow_x, rank_y + arrow_half_height),
		]),
		Color(
			TOWER_REWARD_UPGRADE_RANK_ARROW_COLOR,
			TOWER_REWARD_UPGRADE_RANK_ARROW_COLOR.a * arrow_alpha
		)
	)
	_draw_tower_reward_upgrade_bold_text_centered(
		canvas,
		font,
		to_text,
		to_center,
		to_size,
		Color(TOWER_REWARD_UPGRADE_RANK_TO_COLOR, to_alpha)
	)
	_last_tower_reward_upgrade_draw_receipt["rank_transition_draw_count"] = (
		int(_last_tower_reward_upgrade_draw_receipt.get("rank_transition_draw_count", 0)) + 1
	)
	_last_tower_reward_upgrade_draw_receipt["rank_transition_from_text"] = from_text
	_last_tower_reward_upgrade_draw_receipt["rank_transition_to_text"] = to_text
	_last_tower_reward_upgrade_draw_receipt["rank_transition_alpha"] = to_alpha


# A stat delta on the held card rises in on its turn (delay_elapsed counts from
# it), bolder, with a warm wash that flares as it lands and then settles.
func _draw_tower_reward_upgrade_hold_delta(
	canvas: CanvasItem,
	delta: String,
	position: Vector2,
	width: float,
	font_size: int,
	color: Color,
	delay_elapsed: float
) -> void:
	var t := clampf(delay_elapsed / TOWER_REWARD_UPGRADE_DELTA_REVEAL_SEC, 0.0, 1.0)
	var font: Font = _text._get_font()
	if t <= 0.0 or font == null:
		return
	var reveal := smoothstep(0.0, 1.0, t)
	var flare := exp(-pow((delay_elapsed - TOWER_REWARD_UPGRADE_DELTA_REVEAL_SEC) / 0.13, 2.0))
	var line_center := position + Vector2(width * 0.5, -float(font_size) * 0.35)
	_draw_tower_reward_upgrade_hold_wash(
		canvas,
		line_center,
		Vector2(width + float(font_size) * 1.6, float(font_size) * 1.9),
		0.45 * flare + 0.14 * reveal
	)
	var baseline := position + Vector2(0.0, (1.0 - reveal) * float(font_size) * 0.45)
	var fill := Color(color, reveal)
	var shown := LanguageSettings.translate_text(delta)
	canvas.draw_string_outline(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 1, fill)
	canvas.draw_string(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, fill)
	_last_tower_reward_upgrade_draw_receipt["delta_emphasis_count"] = (
		int(_last_tower_reward_upgrade_draw_receipt.get("delta_emphasis_count", 0)) + 1
	)


func _draw_tower_reward_upgrade_hold_wash(
	canvas: CanvasItem,
	center: Vector2,
	size: Vector2,
	alpha: float
) -> void:
	var glow := TowerRewardUpgradeSuccessFxHost.glow_texture()
	if glow == null or alpha <= 0.01:
		return
	canvas.draw_texture_rect(
		glow,
		Rect2(center - size * 0.5, size),
		false,
		Color(TOWER_REWARD_UPGRADE_HOLD_WASH_COLOR, clampf(alpha, 0.0, 1.0))
	)


func _draw_tower_reward_upgrade_bold_text_centered(
	canvas: CanvasItem,
	font: Font,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color
) -> void:
	var shown := LanguageSettings.translate_text(text)
	var size := _text._get_text_size(font, shown, font_size)
	var baseline := center - Vector2(size.x * 0.5, -size.y * 0.35)
	canvas.draw_string_outline(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 2, color)
	canvas.draw_string(font, baseline, shown, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_tower_reward_upgrade_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool = false
) -> void:
	var center := rect.get_center()
	var pulse := 0.55 if reduced_lod else 0.5 + 0.5 * sin(float(_clock._get_draw_msec()) * 0.007)
	var color := Color(1.0, 194.0 / 255.0, 62.0 / 255.0, 0.82 + 0.18 * pulse)
	var tail_left := Vector2(rect.position.x, center.y)
	var head_base_x: float = rect.position.x + rect.size.x * 0.56
	canvas.draw_line(tail_left, Vector2(head_base_x, center.y), color, maxf(3.0, rect.size.y * 0.09))
	var points := PackedVector2Array([
		Vector2(head_base_x, rect.position.y + rect.size.y * 0.18),
		Vector2(rect.end.x, center.y),
		Vector2(head_base_x, rect.end.y - rect.size.y * 0.18),
	])
	canvas.draw_colored_polygon(points, color)


func _draw_tower_reward_upgrade_checkbox(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	if not rect.has_area():
		return
	var box_size: float = minf(rect.size.y * 0.52, 28.0)
	var box := Rect2(
		Vector2(rect.position.x, rect.get_center().y - box_size * 0.5),
		Vector2.ONE * box_size
	)
	if pressed:
		box = box.grow(-2.0)
	var box_fill := Color(8.0 / 255.0, 16.0 / 255.0, 25.0 / 255.0, 0.94)
	if hovered:
		box_fill = Color(20.0 / 255.0, 55.0 / 255.0, 61.0 / 255.0, 0.98)
	canvas.draw_rect(box.grow(3.0) if hovered and not pressed else box, Color(0.35, 0.86, 0.82, 0.13), true)
	canvas.draw_rect(box, box_fill)
	canvas.draw_rect(box, Color(1.0, 211.0 / 255.0, 101.0 / 255.0, 1.0 if hovered else 0.90), false, 2.5 if hovered else 2.0)
	if checked:
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.18, box.size.y * 0.54),
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			box.position + Vector2(box.size.x * 0.84, box.size.y * 0.18),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
	_text._draw_text_fitted(
		canvas,
		label,
		Vector2(box.end.x + 12.0, rect.get_center().y + 7.0),
		clampi(int(round(rect.size.y * 0.34)), 12, 22),
		Color(235.0 / 255.0, 219.0 / 255.0, 178.0 / 255.0),
		maxf(1.0, rect.end.x - box.end.x - 12.0),
		10
	)


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()
