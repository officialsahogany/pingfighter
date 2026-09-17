extends RefCounted

# Owns perk ledger slots, hover projection/cache, badges and tooltips. Receives shared text, labels, cards and sampled time; absorption receipts are passed per draw.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

var _labels: ChoiceLabels

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")

var _clock: PresentationClock
const StatsPanelRenderer := preload("res://scripts/hud/runtime_perk_stats_panel_renderer.gd")

const Fb24Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")

const Fb24RewardPanel := preload("res://scripts/ui/fb24_reward_panel_drawer.gd")

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const CharacterInfoOverlayPerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")

const CharacterInfoOverlayTooltipPresenter := preload("res://scripts/hud/character_info_overlay_tooltip_presenter.gd")

const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")

const RuntimePerkEffectiveLevels := preload("res://scripts/characters/runtime_perk_effective_levels.gd")

const RuntimePerkEffectiveStatQuerySurface := preload(
	"res://scripts/characters/runtime_perk_effective_stat_query_surface.gd"
)

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)

const STATUS_BADGE_TAG_TREES := ["fusion"]

const STATUS_DEFAULT_HEADING := "◆ 현재 무공"

const STATUS_BADGE_FONT_RATIO := 0.19

const STATUS_BADGE_MIN_FONT := 9

const STATUS_BADGE_VERTICAL_PADDING := 3.0

const STATUS_BADGE_HORIZONTAL_PADDING := 4.0

const STATUS_BADGE_BOTTOM_MARGIN_RATIO := 0.045

const STATUS_BADGE_BOTTOM_MARGIN_MIN := 4.0

const TEXT_CENTER_BASELINE_RATIO := 0.35

var _fb24_reward_panel := Fb24RewardPanel.new()

var _tower_reward_slot_session_id := -1

var _tower_reward_slot_keys: Array[String] = []

var _tower_reward_slot_highlight_keys: Array[String] = []

var _tower_reward_hover_preview_signature := 0

var _tower_reward_hover_preview_cache_valid := false

var _tower_reward_hover_preview_model: Dictionary = {}

var _tower_reward_hover_preview_build_count := 0

var _tower_reward_hover_grid_signature := 0

var _tower_reward_hover_grid_cache_valid := false

var _tower_reward_hover_grid_entries: Array = []

var _tower_reward_hover_grid_build_count := 0

var _tower_reward_hover_effective_levels: Object = RuntimePerkEffectiveLevels.new()

var _tower_reward_hover_effective_query_surface: Object = RuntimePerkEffectiveStatQuerySurface.new()

var _tower_reward_hover_landing_projection_count := 0

var _tower_reward_landing_draw_count := 0

var _tower_reward_material_draw_count := 0

var _last_tower_reward_status_badge_draw_receipt: Dictionary = {}

var _last_perk_tooltip_copy_rows: Dictionary = {}


func _init(text: OverlayTextRenderer, labels: ChoiceLabels, cards: ChoiceCards, clock: PresentationClock) -> void:
	_text = text
	_labels = labels
	_cards = cards
	_clock = clock


func _build_perk_status_tooltip_layout(
	skill: Dictionary, anchor_rect: Rect2, view_size: Vector2,
	runtime_state: Object = null, action_hint: String = ""
) -> Dictionary:
	var detail := str(skill.get("detail", ""))
	var stats := _labels._perk_stats_for_level(skill, runtime_state)
	var left_body := detail if not detail.is_empty() else stats
	var level_text := str(skill.get("_level_text", ""))
	if level_text.is_empty():
		level_text = LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	var stat_entries: Array = _labels._perk_status_tooltip_stat_entries(skill, runtime_state)
	var pad := 12.0
	var gap := 10.0
	var line_h := 20.0
	var left_w := minf(320.0, view_size.x * 0.44)
	var title_lines: Array = _text._wrap_text_px(str(skill.get("name", "")), 16, left_w - pad * 2.0, 4)
	var action_height := 30.0 if not action_hint.is_empty() else 0.0
	# 제목이 두 줄로 감기면 고정 높이도 함께 늘어난다(본 트리 툴팁 레이아웃 WIP 규칙과 동기).
	var fixed_h := 28.0 + float(title_lines.size()) * 22.0 + (19.0 if level_text != "" else 2.0) + action_height
	var body_limit := maxi(6, int(floor((view_size.y - 46.0 - fixed_h) / line_h)))
	var copy_rows := _labels._perk_tooltip_body_rows(left_body, str(skill.get("fine_print", "")), left_w - pad * 2.0, body_limit)
	var body_lines: Array = copy_rows.get("lines", []) as Array
	var left_h := fixed_h + float(body_lines.size()) * line_h
	var has_right := not stat_entries.is_empty()
	var right_w := minf(360.0, view_size.x - left_w - gap - 20.0)
	var right_rows: Array = []
	for entry_value in stat_entries:
		var entry := _get_dict(entry_value)
		var text := str(entry.get("text", ""))
		var wrap_limit := 34
		for wrapped in _text._wrap_text_px(text, 14, right_w - pad * 2.0, wrap_limit):
			right_rows.append({
				"text": str(wrapped),
				"color": _get_color(entry.get("color", Color(0.72, 0.86, 1.0))),
				"strikethrough": bool(entry.get("strikethrough", false)),
			})
	var right_h := 52.0 + float(right_rows.size()) * line_h
	var total_size := Vector2(left_w + (gap + right_w if has_right else 0.0), maxf(left_h, right_h if has_right else 0.0))
	var position := Vector2(anchor_rect.position.x - 6.0, anchor_rect.position.y - total_size.y - 12.0)
	if position.y < 8.0:
		position.y = anchor_rect.end.y + 12.0
	position.x = clampf(position.x, 8.0, maxf(8.0, view_size.x - total_size.x - 8.0))
	position.y = clampf(position.y, 8.0, maxf(8.0, view_size.y - total_size.y - 8.0))
	return {
		"skill": skill, "anchor_rect": anchor_rect, "view_size": view_size,
		"left_rect": Rect2(position, Vector2(left_w, left_h)),
		"right_rect": Rect2(position + Vector2(left_w + gap, 0.0), Vector2(right_w, right_h)) if has_right else Rect2(),
		"tooltip_rect": Rect2(position, total_size), "copy_rows": copy_rows,
		"body_lines": body_lines, "right_rows": right_rows, "rank_entries": stat_entries,
		"title_lines": title_lines,
	}


func build_tower_reward_status_interaction_model(
	runtime_state: Object,
	catalog: Object,
	snapshot: Dictionary,
	panel_rect: Rect2,
	reward_hover_preview: Dictionary = {},
	owner_raw_projection: bool = false
) -> Dictionary:
	var levels: Dictionary = _get_dict(snapshot.get("runtime_skill_levels", {}))
	var slot_status: Dictionary = _get_dict(snapshot.get("perk_slot_status", {}))
	if (
		slot_status.is_empty()
		and not bool(snapshot.get("perk_slot_status_cached", false))
		and catalog != null
		and catalog.has_method("get_perk_slot_status")
	):
		# Keep the runtime state in the slot context so fusion refunds and other
		# projection-owned adjustments stay identical to the painted ledger.
		slot_status = _get_dict(catalog.call(
			"get_perk_slot_status",
			levels,
			runtime_state
		))
	# owner_raw_projection=true is the REWARD mutation surface only (강화 선택면·
	# 비교 모달): painted rank must match raw upgrade eligibility/cost/commit.
	# The default (false) keeps effective-level projection for every other
	# consumer of this shared builder — notably the in-battle perk-choice
	# overlay's `_draw_status_panel` fallback path (GRT-041: 전투/TAB=투영 정본).
	var acquired: Array = _build_acquired_perks_for_snapshot(
		levels,
		catalog,
		runtime_state,
		snapshot,
		owner_raw_projection
	)
	var slot_limit: int = max(1, int(slot_status.get("limit", 6)))
	var grid_entries: Array = _build_status_slot_grid(
		acquired,
		slot_limit,
		reward_hover_preview
	)
	var display_slots: int = max(1, grid_entries.size())
	var cells: Array[Dictionary] = []
	for index in range(display_slots):
		var entry: Dictionary = _get_dict(grid_entries[index])
		var is_empty := bool(entry.get("_empty_slot", false))
		var canonical_id := str(entry.get("_sort_id", entry.get("id", "")))
		var tree := str(entry.get("tree", "")).to_lower()
		var base_level: int = int(entry.get(
			"base_level",
			levels.get(canonical_id, entry.get("level", 0))
		))
		var effective_level: int = int(entry.get("level", base_level))
		var max_level: int = maxi(1, int(entry.get("max_level", 1)))
		var slot_cell_index: int = int(entry.get(
			"_slot_cell_index",
			entry.get("slot_cell_index", 0)
		))
		var is_projected_non_mugong := tree in ["fusion", "mystic_dice"]
		var upgrade_inspectable := (
			not is_empty
			and not canonical_id.is_empty()
			and levels.has(canonical_id)
			and not is_projected_non_mugong
		)
		var upgrade_read_only_reason := (
			RuntimePerkCatalog.get_tower_upgrade_read_only_reason(entry)
			if upgrade_inspectable
			else ""
		)
		var upgrade_read_only_reason_text := ""
		if not upgrade_read_only_reason.is_empty():
			upgrade_read_only_reason_text = TowerRewardPickLocalization.text(
				"upgrade_%s_read_only" % upgrade_read_only_reason
			)
		var target_key := ""
		if not canonical_id.is_empty():
			target_key = "fusion:%s" % canonical_id if tree == "fusion" else (
				"perk:%s:cell:%d" % [canonical_id, slot_cell_index]
			)
		cells.append({
			"index": index,
			"rect": _get_status_slot_rect(panel_rect, index, display_slots),
			"entry": entry,
			"draw_key": str(entry.get("id", entry.get("_draw_id", ""))),
			"canonical_id": canonical_id,
			"target_key": target_key,
			"base_level": base_level,
			"effective_level": effective_level,
			"max_level": max_level,
			"slot_cell_index": slot_cell_index,
			"is_empty": is_empty,
			"upgrade_inspectable": upgrade_inspectable,
			"can_upgrade": (
				upgrade_inspectable
				and upgrade_read_only_reason.is_empty()
				and base_level < max_level
			),
			"upgrade_read_only_reason": upgrade_read_only_reason,
			"upgrade_read_only_reason_text": upgrade_read_only_reason_text,
			"replacement_eligible": (
				not is_empty
				and not bool(entry.get("_slot_free_cell", false))
				and not canonical_id.is_empty()
			),
		})
	return {
		"panel_rect": panel_rect,
		"levels": levels,
		"slot_status": slot_status,
		"slot_limit": slot_limit,
		"acquired": acquired,
		"grid_entries": grid_entries,
		"display_slots": display_slots,
		"cells": cells,
	}


func get_tower_reward_status_cell_at(
	interaction_model: Dictionary,
	position: Vector2,
	require_upgrade_inspectable: bool = true
) -> Dictionary:
	for cell_value: Variant in _get_array(interaction_model.get("cells", [])):
		var cell: Dictionary = _get_dict(cell_value)
		if require_upgrade_inspectable and not bool(cell.get("upgrade_inspectable", false)):
			continue
		var rect: Rect2 = _get_rect2(cell.get("rect", Rect2()))
		if rect.has_point(position):
			return cell.duplicate(true)
	return {}


func _draw_status_panel(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	catalog: Object,
	rect: Rect2,
	icon_renderer: Object,
	view_size: Vector2 = Vector2.ZERO,
	mouse_pos_override: Variant = null,
	reward_session_id: int = -1,
	reward_hover_preview: Dictionary = {},
	interaction_model: Dictionary = {},
	title_text: String = "",
	upgrade_cta_text: String = "",
	max_rank_text: String = "",
	absorption_target_keys: Dictionary = {},
	owner_raw_projection: bool = false,
	absorption_draw_receipt: Dictionary = {}
) -> void:
	var fb24_panel := owner_raw_projection and _fb24_reward_panel.draw(canvas, rect)
	if not fb24_panel:
		RuntimePerkTraditionalChrome.draw_status_ledger(canvas, rect)

	# The shared interaction builder is now the sole owner of
	# `_build_status_slot_grid(...)`; its cells preserve the assembler's
	# `_empty_slot` flag for both drawing and hit testing.
	var status_model := interaction_model
	var used_fallback := status_model.is_empty()
	if status_model.is_empty():
		status_model = build_tower_reward_status_interaction_model(
			runtime_state,
			catalog,
			snapshot,
			rect,
			reward_hover_preview,
			owner_raw_projection
		)
	_last_tower_reward_status_badge_draw_receipt = {
		"used_fallback": used_fallback,
		"owner_raw_projection": owner_raw_projection,
		"status_counter_text_count": 0,
		"badges": [],
	}
	var levels: Dictionary = _get_dict(status_model.get("levels", {}))
	var pending: int = int(snapshot.get("pending_skill_choices", 0))
	var gold: int = int(snapshot.get("gold_from_perks", 0))
	# 배율 기준값은 RuntimePerkChoiceLayout의 원장 기준 높이(142)와 짝이다 --
	# 한쪽만 옮기면 원장 글자 크기가 통째로 달라진다.
	var status_scale: float = clamp(rect.size.y / 142.0, 0.72, 1.32)
	var status_font_size: int = clampi(int(round(13.0 * status_scale)), 11, 17)

	var resolved_heading := (
		"◆ %s" % title_text
		if not title_text.is_empty()
		else STATUS_DEFAULT_HEADING
	)
	var heading_position := rect.position + Vector2(17.0 * status_scale, 28.0 * status_scale)
	if fb24_panel:
		var label_rect := _fb24_reward_panel.title_rect(rect)
		heading_position = label_rect.position + Vector2(4.0, label_rect.size.y * 0.74)
	_text._draw_text(canvas, resolved_heading, heading_position, clampi(int(round(16.0 * status_scale)), 13, 21), Color(220.0 / 255.0, 185.0 / 255.0, 105.0 / 255.0))
	var counter_rect: Rect2 = _get_status_counter_rect(rect)
	if fb24_panel:
		counter_rect = _fb24_reward_panel.information_rect(rect)
	else:
		RuntimePerkTraditionalChrome.draw_status_counter_board(canvas, counter_rect)
	# Keep the bitmap information well empty on rewards. The ordinary choice
	# overlay retains its counters; full-slot rejection remains on reward cards.
	if not fb24_panel:
		var counter_x: float = counter_rect.end.x - 10.0 * status_scale
		var counter_step: float = counter_rect.size.y / 4.0
		_text._draw_text_right(canvas, "선택 대기: %d" % pending, Vector2(counter_x, counter_rect.position.y + counter_step), status_font_size, Color(214.0 / 255.0, 209.0 / 255.0, 185.0 / 255.0))
		_text._draw_text_right(canvas, "무공 골드: %d" % gold, Vector2(counter_x, counter_rect.position.y + counter_step * 2.0), status_font_size, Color(229.0 / 255.0, 192.0 / 255.0, 107.0 / 255.0))
		_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] = 2
		var slot_status: Dictionary = _get_dict(status_model.get("slot_status", {}))
		if not slot_status.is_empty():
			var slot_count: int = int(slot_status.get("count", 0))
			var slot_limit: int = int(slot_status.get("limit", 0))
			if slot_limit > 0:
				var slot_color := Color(151.0 / 255.0, 190.0 / 255.0, 170.0 / 255.0, 0.95)
				if slot_count >= slot_limit:
					slot_color = Color(205.0 / 255.0, 145.0 / 255.0, 82.0 / 255.0, 0.98)
				_text._draw_text_right(canvas, "슬롯 %d/%d" % [slot_count, slot_limit], Vector2(counter_x, counter_rect.position.y + counter_step * 3.0), status_font_size, slot_color)
				_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] += 1
				if slot_count >= slot_limit:
					_text._draw_text_right(canvas, get_full_slot_hint(), Vector2(counter_x, counter_rect.end.y - 7.0), max(9, status_font_size - 2), Color(218.0 / 255.0, 177.0 / 255.0, 111.0 / 255.0, 0.90))
					_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] += 1

	# Owned perks EXCLUDE active-skill unlocks (fold 후처리에서 제외); they
	# live in the 5-orb skill HUD and do not consume a perk slot. 실경로 fold:
	# 스냅샷의 융합 projection을 소비하는 4인자 빌더가 정본 — 융합 소스 퍽은
	# 개별 아이콘으로 재등장하지 않고 재료쌍 합성 셀 하나로 접힌다.
	var acquired: Array = _get_array(status_model.get("acquired", []))
	var reward_highlight_keys: Array[String] = []
	if reward_session_id >= 0:
		var current_slot_keys := _collect_perk_slot_keys(acquired)
		if reward_session_id != _tower_reward_slot_session_id:
			_tower_reward_slot_session_id = reward_session_id
			_tower_reward_slot_keys = current_slot_keys.duplicate()
			_tower_reward_slot_highlight_keys.clear()
		elif current_slot_keys != _tower_reward_slot_keys:
			_tower_reward_slot_highlight_keys.assign(
				resolve_tower_reward_slot_highlight_keys(
					_tower_reward_slot_keys,
					current_slot_keys
				)
			)
			_tower_reward_slot_keys = current_slot_keys.duplicate()
		reward_highlight_keys = _tower_reward_slot_highlight_keys
	# Full perk-slot grid like the character-info panel (2026-07-09 request): one cell per
	# perk-slot-limit, owned perks filled, the rest drawn as empty slots. 빈칸 산정은
	# acquired.size()가 아니라 프레젠터 공용 조립기를 관통한다 — 슬롯 비소모
	# 퍽(_slot_free_cell)이 빈칸을 잠식하면 카운터(5/7)와 그리드 빈칸 수가
	# 어긋난다(코덱스 v1 P1).
	var grid_entries: Array = _get_array(status_model.get("grid_entries", []))
	var cells: Array = _get_array(status_model.get("cells", []))
	var display_slots: int = max(1, int(status_model.get(
		"display_slots",
		grid_entries.size()
	)))
	var reward_hover_material_keys: Dictionary = _get_dict(
		reward_hover_preview.get("material_keys", {})
	)
	var reward_hover_fade := (
		StatsPanelRenderer.training_stat_preview_alpha_at(_clock._get_draw_msec())
		if not reward_hover_preview.is_empty()
		else 0.0
	)

	var mouse_pos: Vector2 = Vector2(-1.0, -1.0)
	if mouse_pos_override is Vector2:
		mouse_pos = mouse_pos_override as Vector2
	elif runtime_state != null and runtime_state.has_method("get_status_hover_mouse_pos"):
		mouse_pos = runtime_state.get_status_hover_mouse_pos()
	var hovered_skill: Dictionary = {}
	var hovered_icon_rect := Rect2()
	var hovered_skill_key := ""
	var hovered_cell: Dictionary = {}

	for idx in range(display_slots):
		var cell: Dictionary = _get_dict(cells[idx]) if idx < cells.size() else {}
		var slot_rect: Rect2 = _get_rect2(
			cell.get("rect", _get_status_slot_rect(rect, idx, display_slots))
		)
		var skill: Dictionary = _get_dict(
			cell.get("entry", grid_entries[idx] if idx < grid_entries.size() else {})
		)
		var absorption_target_key := str(cell.get("target_key", ""))
		var is_absorption_destination := (
			not absorption_target_key.is_empty()
			and bool(absorption_target_keys.get(absorption_target_key, false))
		)
		if bool(skill.get("_empty_slot", false)) or is_absorption_destination:
			# Empty slot: a recessed talisman board and seal, not a modern plus button.
			Fb24Sockets.draw_reward(canvas, slot_rect)
			if is_absorption_destination:
				absorption_draw_receipt["blanked_target_count"] = (
					int(absorption_draw_receipt.get(
						"blanked_target_count",
						0
					)) + 1
				)
				var blanked_keys: Array = _get_array(
					absorption_draw_receipt.get(
						"blanked_target_keys",
						[]
					)
				)
				blanked_keys.append(absorption_target_key)
				absorption_draw_receipt["blanked_target_keys"] = (
					blanked_keys
				)
			if bool(skill.get("_reward_hover_landing_slot", false)):
				_draw_tower_reward_landing_preview(canvas, slot_rect, reward_hover_fade)
			continue
		var is_mythic: bool = str(skill.get("rarity", "")).to_lower() == "mythic"
		var skill_key := _get_perk_slot_key(skill)
		if slot_rect.has_point(mouse_pos):
			hovered_skill = skill
			hovered_icon_rect = slot_rect
			hovered_skill_key = skill_key
			hovered_cell = cell
		var color: Color = _get_color(skill.get("icon_color", Color(100.0 / 255.0, 150.0 / 255.0, 1.0)))
		var socket_strength := 1.0 if reward_highlight_keys.has(skill_key) or slot_rect.has_point(mouse_pos) else (0.45 if is_mythic else 0.0)
		Fb24Sockets.draw_reward(canvas, slot_rect, color, socket_strength)
		var icon_rect := Fb24Sockets.icon_rect(slot_rect)
		_cards._draw_icon(canvas, icon_renderer, skill, icon_rect, 1.0)
		var badge_text: String = get_status_badge_text(skill)
		if badge_text != "":
			var badge_draws: Array = _get_array(
				_last_tower_reward_status_badge_draw_receipt.get("badges", [])
			)
			badge_draws.append({
				"canonical_id": str(cell.get("canonical_id", skill.get("id", ""))),
				"badge_text": badge_text,
				"base_level": int(cell.get("base_level", skill.get("base_level", 0))),
				"effective_level": int(cell.get("effective_level", skill.get("level", 0))),
			})
			_last_tower_reward_status_badge_draw_receipt["badges"] = badge_draws
			var badge_rect := Fb24Sockets.draw_badge_plate(canvas, slot_rect)
			_text._draw_text_centered_fitted(
				canvas,
				badge_text,
				badge_rect.get_center(),
				14,
				Color(0.94, 0.84, 0.55),
				badge_rect.size.x,
				8
			)
		if reward_hover_material_keys.has(skill_key):
			_draw_tower_reward_material_preview(canvas, slot_rect, reward_hover_fade)

	# Owned-perk hover tooltip (2026-07-09 request): mirrors the character-info perk
	# tooltip -- left = friendly detail, right = "능력치" numeric breakdown. Drawn last
	# so it sits on top of the status row.
	if (
		not hovered_skill.is_empty()
		and _get_perk_slot_key(hovered_skill) == hovered_skill_key
		and view_size.x > 0.0
	):
		var action_hint := get_tower_reward_status_action_hint(
			hovered_cell,
			upgrade_cta_text,
			max_rank_text
		)
		_draw_perk_status_tooltip(
			canvas,
			hovered_skill,
			hovered_icon_rect,
			view_size,
			runtime_state,
			icon_renderer,
			action_hint
		)


static func get_tower_reward_status_action_hint(
	status_cell: Dictionary,
	upgrade_cta_text: String,
	max_rank_text: String
) -> String:
	if not bool(status_cell.get("upgrade_inspectable", false)):
		return ""
	if bool(status_cell.get("can_upgrade", false)):
		return upgrade_cta_text
	var read_only_reason_text := str(
		status_cell.get("upgrade_read_only_reason_text", "")
	).strip_edges()
	return read_only_reason_text if not read_only_reason_text.is_empty() else max_rank_text


static func resolve_tower_reward_slot_highlight_keys(
	previous_keys: Array,
	current_keys: Array
) -> Array:
	var previous_set: Dictionary = {}
	for key_value: Variant in previous_keys:
		var key := str(key_value)
		if not key.is_empty():
			previous_set[key] = true
	var result: Array = []
	for key_value: Variant in current_keys:
		var key := str(key_value)
		if not key.is_empty() and not previous_set.has(key) and not result.has(key):
			result.append(key)
	return result


func _resolve_tower_reward_hover_preview(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2,
	snapshot: Dictionary
) -> Dictionary:
	var hovered_choice: Dictionary = hovered_tower_reward_preview_choice(
		choices,
		card_rects,
		mouse_pos
	)
	# GRT-043: an idle reward board must stop before even reading the cached slot
	# snapshot. The previous model may remain cached, but it is never drawn after
	# the pointer leaves an eligible card.
	if hovered_choice.is_empty():
		return {}
	var slot_status: Dictionary = _get_dict(snapshot.get("perk_slot_status", {}))
	# Hash the cheap snapshot inputs first. The effective-level projection belongs
	# strictly behind this cache gate, not on every fade-only redraw.
	var signature := hash([
		hovered_choice,
		slot_status,
		_get_dict(snapshot.get("runtime_skill_levels", {})),
		_get_dict(snapshot.get("effective_runtime_skill_levels", {})),
		maxi(0, int(snapshot.get("item_perk_level_bonus", 0))),
		bool(snapshot.get("viper_ignition_aura_active", false)),
	])
	if (
		not _tower_reward_hover_preview_cache_valid
		or signature != _tower_reward_hover_preview_signature
	):
		var landing_level := _resolve_tower_reward_hover_landing_level(
			hovered_choice,
			snapshot
		)
		_tower_reward_hover_preview_cache_valid = true
		_tower_reward_hover_preview_signature = signature
		_tower_reward_hover_preview_build_count += 1
		_tower_reward_hover_preview_model = build_tower_reward_hover_preview(
			hovered_choice,
			slot_status,
			landing_level
		)
	return _tower_reward_hover_preview_model


func _resolve_tower_reward_hover_landing_level(
	hovered_choice: Dictionary,
	snapshot: Dictionary
) -> int:
	var perk_id := str(hovered_choice.get("id", "")).strip_edges()
	var current_level := int(hovered_choice.get("current_level", 0))
	var next_level := int(hovered_choice.get("next_level", current_level + 1))
	if perk_id.is_empty() or next_level <= current_level:
		return next_level
	# Reuse the same pure effective-level projection as the purchased ledger. The
	# reward snapshot already owns every input, so hover adds no catalog/runtime
	# lookup to the draw path.
	var projected_base_levels: Dictionary = _get_dict(
		snapshot.get("runtime_skill_levels", {})
	).duplicate(true)
	projected_base_levels[perk_id] = next_level
	_tower_reward_hover_landing_projection_count += 1
	return maxi(
		0,
		int(_tower_reward_hover_effective_query_surface.project_runtime_skill_level_from_snapshot(
			_tower_reward_hover_effective_levels,
			_get_dict(snapshot.get("runtime_skill_levels", {})),
			_get_dict(snapshot.get("effective_runtime_skill_levels", {})),
			projected_base_levels,
			maxi(0, int(snapshot.get("item_perk_level_bonus", 0))),
			bool(snapshot.get("viper_ignition_aura_active", false)),
			perk_id
		))
	)


static func _tower_reward_hover_slot_cost_increase(choice: Dictionary) -> int:
	var current_level := int(choice.get("current_level", 0))
	var next_level := int(choice.get("next_level", current_level + 1))
	if next_level <= current_level:
		return 0
	return maxi(
		0,
		RuntimePerkCatalog.get_slot_cost_for_level(choice, next_level)
		- RuntimePerkCatalog.get_slot_cost_for_level(choice, current_level)
	)


static func hovered_tower_reward_preview_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	for index in range(mini(choices.size(), card_rects.size())):
		var choice_value: Variant = choices[index]
		var rect_value: Variant = card_rects[index]
		if not (choice_value is Dictionary) or not (rect_value is Rect2):
			continue
		if not (rect_value as Rect2).has_point(mouse_pos):
			continue
		var choice := choice_value as Dictionary
		if (
			bool(choice.get("reward_pick_spent", false))
			or not bool(choice.get("reward_pick_enabled", true))
		):
			return {}
		var reward_kind := str(choice.get("reward_pick_kind", ""))
		if reward_kind == "fusion":
			return choice
		if reward_kind != "mugong" and reward_kind != "supreme":
			return {}
		# Most owned upgrades reuse their cells. dash_amplification is the explicit
		# count-per-slot exception, so the hover gate follows canonical slot-cost
		# growth instead of assuming every current_level > 0 choice is slot-neutral.
		if _tower_reward_hover_slot_cost_increase(choice) <= 0:
			return {}
		return choice
	return {}


static func build_tower_reward_hover_preview(
	hovered_choice: Dictionary,
	perk_slot_status: Dictionary,
	landing_level: int = -1
) -> Dictionary:
	var material_keys: Dictionary = {}
	var landing_key_levels: Dictionary = {}
	var reward_kind := str(hovered_choice.get("reward_pick_kind", ""))
	if reward_kind == "fusion":
		var source_value: Variant = hovered_choice.get("eligible_sources", [])
		if source_value is Array:
			for source_id_value: Variant in source_value as Array:
				var source_id := str(source_id_value)
				if not source_id.is_empty():
					material_keys[source_id] = true
		return {
			"material_keys": material_keys,
			"landing_key_levels": landing_key_levels,
			"empty_slot_requests": 0,
			"slot_full": false,
		}
	if reward_kind != "mugong" and reward_kind != "supreme":
		return {}
	var current_level := int(hovered_choice.get("current_level", 0))
	var next_level := int(hovered_choice.get("next_level", current_level + 1))
	var perk_id := str(hovered_choice.get("id", ""))
	var slot_cost_increase := _tower_reward_hover_slot_cost_increase(hovered_choice)
	if perk_id.is_empty() or slot_cost_increase <= 0:
		return {}
	var slot_limit := int(perk_slot_status.get("limit", 0))
	var slot_count := int(perk_slot_status.get("count", 0))
	var slot_full := bool(perk_slot_status.get("is_full", false))
	if slot_limit > 0 and slot_count + slot_cost_increase > slot_limit:
		slot_full = true
	if slot_limit <= 0:
		return {}
	if slot_full:
		# W1 owns the disabled/full explanation. This preview deliberately adds no
		# second warning treatment and leaves the existing ledger hint untouched.
		return {
			"material_keys": material_keys,
			"landing_key_levels": landing_key_levels,
			"empty_slot_requests": 0,
			"slot_full": true,
		}
	landing_key_levels[perk_id] = next_level if landing_level < 0 else landing_level
	return {
		"material_keys": material_keys,
		"landing_key_levels": landing_key_levels,
		"empty_slot_requests": slot_cost_increase,
		"slot_full": false,
	}


static func build_tower_reward_hover_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary
) -> Array:
	var request_count := maxi(0, int(hover_preview.get("empty_slot_requests", 0)))
	var landing_value: Variant = hover_preview.get("landing_key_levels", {})
	if request_count <= 0 or not (landing_value is Dictionary):
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			maxi(1, slot_limit)
		)
	var landing_key_levels := landing_value as Dictionary
	# The production interpreter emits one landing identity whose request_count
	# may span multiple cells (dash_amplification). Multiple identities have no
	# defined allocation contract, so fail closed instead of letting the first
	# sorted key starve every later key.
	if landing_key_levels.size() != 1:
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			maxi(1, slot_limit)
		)
	var existing_keys: Dictionary = {}
	# This cache survives draw frames, so it must not retain aliases to the
	# caller's live acquired-entry dictionaries. The preview updates matching
	# cells to their projected level in place, but it must preserve the non-hover
	# display order. New destination cells follow the owned slot-consuming cells
	# so hovering another reward card never moves the player's current Mugong.
	var preview_acquired: Array = acquired.duplicate(true)
	for entry_value: Variant in acquired:
		if not (entry_value is Dictionary):
			continue
		var entry := entry_value as Dictionary
		var entry_key := str(entry.get("_sort_id", entry.get("id", entry.get("skill_id", ""))))
		if not entry_key.is_empty():
			existing_keys[entry_key] = int(existing_keys.get(entry_key, 0)) + 1
	var landing_keys: Array = landing_key_levels.keys()
	landing_keys.sort()
	var inserted_count := 0
	for key_value: Variant in landing_keys:
		if inserted_count >= request_count:
			break
		var landing_key := str(key_value)
		if landing_key.is_empty():
			continue
		var projected_level := int(landing_key_levels.get(key_value, 1))
		var existing_count := int(existing_keys.get(landing_key, 0))
		var matching_cell_index := 0
		for preview_entry_value: Variant in preview_acquired:
			if not (preview_entry_value is Dictionary):
				continue
			var preview_entry := preview_entry_value as Dictionary
			var preview_key := str(
				preview_entry.get("_sort_id", preview_entry.get("id", preview_entry.get("skill_id", "")))
			)
			if preview_key != landing_key:
				continue
			preview_entry["level"] = projected_level
			preview_entry["_slot_cell_index"] = matching_cell_index
			matching_cell_index += 1
		while inserted_count < request_count:
			preview_acquired.append({
				"id": landing_key,
				"_sort_id": landing_key,
				"level": projected_level,
				"_slot_cell_index": existing_count + inserted_count,
				"_empty_slot": true,
				"_reward_hover_landing_slot": true,
			})
			inserted_count += 1
	return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
		preview_acquired,
		maxi(1, slot_limit)
	)


func get_tower_reward_hover_preview_build_count_for_tests() -> int:
	return _tower_reward_hover_preview_build_count


func get_tower_reward_hover_grid_build_count_for_tests() -> int:
	return _tower_reward_hover_grid_build_count


func get_tower_reward_hover_landing_projection_count_for_tests() -> int:
	return _tower_reward_hover_landing_projection_count


func get_tower_reward_landing_draw_count_for_tests() -> int:
	return _tower_reward_landing_draw_count


func get_tower_reward_material_draw_count_for_tests() -> int:
	return _tower_reward_material_draw_count


func _draw_tower_reward_landing_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	if fade <= 0.0:
		return
	Fb24Sockets.draw_reward(canvas, slot_rect, Color(0.22, 0.88, 1.0), fade)
	_tower_reward_landing_draw_count += 1


func _draw_tower_reward_material_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	if fade <= 0.0:
		return
	Fb24Sockets.draw_reward(canvas, slot_rect, Color(1.0, 0.32, 0.46), fade)
	_tower_reward_material_draw_count += 1


func _collect_perk_slot_keys(acquired: Array) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in acquired:
		var skill := _get_dict(value)
		var key := _get_perk_slot_key(skill)
		if not key.is_empty():
			result.append(key)
	return result


func _get_perk_slot_key(skill: Dictionary) -> String:
	return str(skill.get("id", skill.get("skill_id", "")))


func get_status_badge_text(skill: Dictionary) -> String:
	if str(skill.get("rank_tag", "")).strip_edges() != "":
		return LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	if bool(skill.get("is_slot_cell", false)) or bool(skill.get("_is_slot_cell", false)):
		return ""
	if STATUS_BADGE_TAG_TREES.has(str(skill.get("tree", ""))):
		return str(skill.get("_level_text", "")).strip_edges()
	if int(skill.get("max_level", 1)) <= 1:
		if str(skill.get("rarity", "")).strip_edges().to_lower() == "mythic":
			return LanguageSettings.format_mugong_rank(
				skill,
				int(skill.get("level", 1))
			)
		return ""
	return LanguageSettings.format_mugong_level(
		mini(int(skill.get("level", 1)), int(skill.get("max_level", 1))),
		int(skill.get("max_level", 1))
	)


func get_status_badge_geometry(slot_rect: Rect2, badge_text: String) -> Dictionary:
	var font_size: int = max(STATUS_BADGE_MIN_FONT, int(round(slot_rect.size.x * STATUS_BADGE_FONT_RATIO)))
	var metrics: Dictionary = _get_boxed_text_metrics(badge_text, font_size)
	var line_height: float = float(metrics.get("line_height", float(font_size)))
	var badge_h: float = line_height + STATUS_BADGE_VERTICAL_PADDING * 2.0
	var badge_w: float = float(metrics.get("width", 0.0)) + STATUS_BADGE_HORIZONTAL_PADDING * 2.0
	var badge_bottom: float = slot_rect.end.y - max(
		STATUS_BADGE_BOTTOM_MARGIN_MIN,
		slot_rect.size.y * STATUS_BADGE_BOTTOM_MARGIN_RATIO
	)
	var rect := Rect2(
		Vector2(slot_rect.get_center().x - badge_w * 0.5, badge_bottom - badge_h),
		Vector2(badge_w, badge_h)
	)
	return {
		"rect": rect,
		"font_size": font_size,
		"line_height": line_height,
		"text_center": Vector2(rect.get_center().x, rect.get_center().y - float(metrics.get("ink_offset", 0.0))),
	}


func _get_boxed_text_metrics(text: String, font_size: int) -> Dictionary:
	var font: Font = _text._get_font()
	if font == null:
		return {"width": 0.0, "line_height": float(font_size), "ink_offset": 0.0}
	var translated: String = LanguageSettings.translate_text(text)
	var measured: Vector2 = _text._get_text_size(font, translated, font_size)
	var ascent: float = font.get_ascent(font_size)
	var descent: float = font.get_descent(font_size)
	return {
		"width": measured.x,
		"line_height": max(measured.y, ascent + descent),
		"ink_offset": measured.y * TEXT_CENTER_BASELINE_RATIO - (ascent - descent) * 0.5,
	}


func _get_status_slot_rect(panel_rect: Rect2, index: int, display_slots: int) -> Rect2:
	var safe_slots: int = max(1, display_slots)
	var icons_left: float = panel_rect.position.x + 18.0
	var counter_width: float = clamp(panel_rect.size.x * 0.20, 136.0, 246.0)
	var counter_col_left: float = panel_rect.end.x - counter_width
	var avail_w: float = max(60.0, counter_col_left - icons_left - 8.0)
	var minimum_gap: float = clamp(panel_rect.size.x * 0.009, 6.0, 10.0)
	var fit_width: float = (avail_w - minimum_gap * float(max(0, safe_slots - 1))) / float(safe_slots)
	# 셀 상한 116 -> 96 (2026-08-06 "퍽 슬롯도 좀더 작게"). 원장 높이가 함께
	# 내려갔으므로 높이 비율은 0.60 -> 0.62로 올려 셀이 원장 안에서 갖는 비중을
	# 유지한다.
	var slot_width_limit: float = minf(96.0, panel_rect.size.y * 0.62)
	var slot_width: float = clamp(fit_width, 34.0, slot_width_limit)
	var gap: float = minimum_gap
	if safe_slots > 1:
		gap = clamp((avail_w - slot_width * float(safe_slots)) / float(safe_slots - 1), minimum_gap, 34.0)
	var row_width: float = slot_width * float(safe_slots) + gap * float(max(0, safe_slots - 1))
	var row_left: float = icons_left + max(0.0, (avail_w - row_width) * 0.5)
	var row_offset: float = clamp(panel_rect.size.y * 0.235, 40.0, 54.0)
	var slot_height: float = clamp(min(panel_rect.size.y - row_offset - 18.0, slot_width * 1.24), 34.0, 124.0)
	var row_y: float = panel_rect.position.y + row_offset
	return Rect2(
		Vector2(row_left + float(index) * (slot_width + gap), row_y),
		Vector2(slot_width, slot_height)
	)


func _get_status_counter_rect(panel_rect: Rect2) -> Rect2:
	var scale: float = clamp(panel_rect.size.y / 142.0, 0.72, 1.32)
	var width: float = clamp(panel_rect.size.x * 0.20 - 16.0, 120.0, 228.0)
	var height: float = clamp(panel_rect.size.y - 30.0 * scale, 86.0, 150.0)
	return Rect2(
		Vector2(panel_rect.end.x - width - 12.0 * scale, panel_rect.position.y + 14.0 * scale),
		Vector2(width, height)
	)


func _build_status_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary = {}
) -> Array:
	var normalized_slot_limit: int = max(1, slot_limit)
	if hover_preview.is_empty():
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			normalized_slot_limit
		)
	var signature := hash([
		hash(hover_preview),
		hash(acquired),
		normalized_slot_limit,
	])
	if (
		not _tower_reward_hover_grid_cache_valid
		or signature != _tower_reward_hover_grid_signature
	):
		_tower_reward_hover_grid_cache_valid = true
		_tower_reward_hover_grid_signature = signature
		_tower_reward_hover_grid_build_count += 1
		_tower_reward_hover_grid_entries = build_tower_reward_hover_slot_grid(
			acquired,
			normalized_slot_limit,
			hover_preview
		)
	return _tower_reward_hover_grid_entries


func _draw_perk_status_tooltip(
	canvas: CanvasItem,
	skill: Dictionary,
	anchor_rect: Rect2,
	view_size: Vector2,
	runtime_state: Object = null,
	icon_renderer_override: Object = null,
	action_hint: String = "",
	tooltip_layout: Dictionary = {}
) -> void:
	var name := str(skill.get("name", ""))
	var accent: Color = _get_color(skill.get("icon_color", Color(0.55, 0.72, 1.0)))
	# 단일/카운트형 무공은 성장 경지 대신 "절세무공"/"고유" 태그를 쓴다. 융합/주사위
	# projection 엔트리는 자기 라벨(_level_text: "융합" 등)을
	# 이미 실어 오므로 그것을 우선한다.
	var level_text := str(skill.get("_level_text", ""))
	if level_text == "":
		level_text = LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	var fusion_sections: Array = skill.get("fusion_sections", []) as Array
	if str(skill.get("tree", "")) == "fusion" and fusion_sections.size() == 3:
		CharacterInfoOverlayTooltipPresenter.draw_fusion_tooltip(
			canvas,
			{
				"anchor_rect": anchor_rect,
				"tooltip_kind": "fusion",
			},
			anchor_rect.get_center(),
			view_size,
			_text._get_font(),
			accent,
			name,
			level_text,
			fusion_sections,
			Color(0.86, 0.91, 0.98),
			Color(12.0 / 255.0, 16.0 / 255.0, 28.0 / 255.0, 0.97),
			Callable(self, "_draw_status_fusion_text"),
			Callable(self, "_wrap_status_fusion_text"),
			Callable(self, "_status_fusion_subtitle_color"),
			Callable(self, "_draw_status_fusion_icon").bind(icon_renderer_override)
		)
		return

	var layout := tooltip_layout if not tooltip_layout.is_empty() else _build_perk_status_tooltip_layout(skill, anchor_rect, view_size, runtime_state, action_hint)
	var pad := 12.0
	var line_h := 20.0
	var left_rect: Rect2 = layout["left_rect"]
	var right_rect: Rect2 = layout["right_rect"]
	var px := left_rect.position.x
	var py := left_rect.position.y
	var body_lines: Array = layout["body_lines"]
	var right_rows: Array = layout["right_rows"]
	var has_right := right_rect.size != Vector2.ZERO
	_last_perk_tooltip_copy_rows = layout["copy_rows"]
	var title_lines: Array = layout.get("title_lines", [name])
	canvas.draw_rect(left_rect, Color(12.0 / 255.0, 16.0 / 255.0, 28.0 / 255.0, 0.97))
	canvas.draw_rect(left_rect, Color(accent.r, accent.g, accent.b, 0.85), false, 2.0)
	var tx: float = px + pad
	var ty: float = py + 24.0
	for title_line in title_lines:
		_text._draw_text(canvas, str(title_line), Vector2(tx, ty), 16, Color(1.0, 1.0, 1.0))
		ty += 22.0
	if level_text != "":
		_text._draw_text(canvas, level_text, Vector2(tx, ty), 13, Color(1.0, 0.84, 0.5))
		ty += 19.0
	else:
		ty += 2.0
	var drawn_body_rows := 0
	for line in body_lines:
		_text._draw_text(canvas, str(line), Vector2(tx, ty), 15, Color(0.86, 0.91, 0.98))
		ty += line_h
		drawn_body_rows += 1
	_last_perk_tooltip_copy_rows["drawn_line_count"] = drawn_body_rows
	assert(drawn_body_rows == int(_last_perk_tooltip_copy_rows.get("appended_line_count", -1)))
	if not action_hint.is_empty():
		var action_y: float = left_rect.end.y - 25.0
		canvas.draw_line(
			Vector2(left_rect.position.x + pad, action_y - 12.0),
			Vector2(left_rect.end.x - pad, action_y - 12.0),
			Color(accent.r, accent.g, accent.b, 0.46),
			1.0
		)
		_text._draw_text_centered_fitted(
			canvas,
			action_hint,
			Vector2(left_rect.get_center().x, action_y),
			14,
			Color(1.0, 218.0 / 255.0, 116.0 / 255.0),
			left_rect.size.x - pad * 2.0,
			10
		)

	if not has_right:
		return

	# Right panel: "능력치" numeric breakdown.
	var rx: float = right_rect.position.x
	canvas.draw_rect(right_rect, Color(18.0 / 255.0, 22.0 / 255.0, 40.0 / 255.0, 0.97))
	canvas.draw_rect(right_rect, Color(1.0, 140.0 / 255.0, 70.0 / 255.0, 0.85), false, 2.0)
	_text._draw_text(canvas, "능력치", Vector2(rx + pad, py + 24.0), 14, Color(1.0, 215.0 / 255.0, 85.0 / 255.0))
	var ry: float = py + 24.0 + 22.0
	for row_value in right_rows:
		var row: Dictionary = _get_dict(row_value)
		var row_color: Color = _get_color(row.get("color", Color(0.72, 0.86, 1.0)))
		var row_text := str(row.get("text", ""))
		_text._draw_text(canvas, row_text, Vector2(rx + pad, ry), 14, row_color)
		if bool(row.get("strikethrough", false)):
			# 융합 삭제 옵션 취소선(TAB 툴팁과 동일 메타 보존).
			var strike_w: float = _text._get_text_size(_text._get_font(), row_text, 14).x
			canvas.draw_line(Vector2(rx + pad, ry - 4.0), Vector2(rx + pad + strike_w, ry - 4.0), Color(row_color.r, row_color.g, row_color.b, 0.85), 1.2)
		ry += line_h


func _draw_status_fusion_text(
	canvas: CanvasItem,
	_font: Font,
	text: String,
	baseline_x: float,
	baseline_y: float,
	size: int,
	color: Color
) -> void:
	_text._draw_text(canvas, text, Vector2(baseline_x, baseline_y), size, color)


func _wrap_status_fusion_text(
	_font: Font,
	text: String,
	size: int,
	max_width: float,
	max_lines: int
) -> Array:
	var result: Array = []
	for paragraph_value: Variant in text.split("\n"):
		var remaining := max_lines - result.size()
		if remaining <= 0:
			break
		result.append_array(_text._wrap_text_px(str(paragraph_value), size, max_width, remaining))
	return result


func _status_fusion_subtitle_color(color: Color) -> Color:
	return Color(color.r, color.g, color.b, 0.95)


func _draw_status_fusion_icon(
	canvas: CanvasItem,
	icon_id: String,
	rect: Rect2,
	icon_renderer_override: Object
) -> bool:
	if icon_renderer_override == null or not icon_renderer_override.has_method("draw_icon"):
		return false
	return bool(icon_renderer_override.draw_icon(canvas, icon_id, rect, 1.0, true))


func _build_acquired_perks_for_snapshot(
	levels: Dictionary,
	catalog: Object,
	runtime_state: Object,
	snapshot: Dictionary,
	owner_raw_projection: bool = false
) -> Array:
	var entries: Array = CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		levels,
		catalog,
		runtime_state,
		snapshot,
		{},
		[],
		Color.WHITE,
		Color.WHITE,
		owner_raw_projection
	)
	# 상태 패널의 아이콘 라우팅은 엔트리 id를 그대로 아이콘 키로 쓴다 —
	# 융합 셀은 재료쌍 합성 키(리비전 포함)로 승격한다(TAB은 id=fusion_id와
	# _draw_id를 분리 유지하는 것과 대비되는 소비자별 계약).
	var filtered: Array = []
	for entry_value: Variant in entries:
		if not (entry_value is Dictionary):
			filtered.append(entry_value)
			continue
		var entry: Dictionary = entry_value as Dictionary
		# 오버레이 "현재 퍽" 계약: 액티브 스킬 해금 퍽(unlocks_skill)은 5-orb
		# 스킬 HUD 소유라 무조건 제외한다 — TAB 프레젠터의 "장착된 해금만
		# 숨김"(equipped lookup) 계약과 다른 소비자별 규칙.
		if str(entry.get("unlocks_skill", "")).strip_edges() != "":
			continue
		# The presenter has already applied the canonical level-desc/id-asc order.
		# Keep that original identity before the status consumer swaps a fusion id
		# for its composite icon key; hover projection uses it to match and update
		# the same owned cell without changing that cell's display position.
		var sort_id := str(entry.get("_sort_id", entry.get("id", "")))
		if not sort_id.is_empty():
			entry["_sort_id"] = sort_id
		var draw_id := str(entry.get("_draw_id", ""))
		if draw_id.begins_with("perk_fusion_pair:"):
			entry["id"] = draw_id
		# 오버레이 상태 패널 계약(dash-token 슬롯 셀 스모크): 셀 플래그를
		# 평면 키(is_slot_cell)로 미러한다 — TAB 프레젠터는 _프리픽스 내부
		# 키(_is_slot_cell)를 쓰는 소비자별 계약.
		if bool(entry.get("_is_slot_cell", false)):
			entry["is_slot_cell"] = true
			entry["slot_cell_index"] = int(entry.get("_slot_cell_index", 0))
			entry["slot_cell_total"] = int(entry.get("_slot_cell_total", 1))
		filtered.append(entry)
	return filtered


func _build_acquired_perks(levels: Dictionary, catalog: Object, runtime_state: Object = null) -> Array:
	return _build_acquired_perks_for_snapshot(levels, catalog, runtime_state, {})


static func get_full_slot_hint() -> String:
	# 가득 시 실제 규칙은 '새 슬롯-소모 퍽만 제외'다: flag ON에서는 보유
	# 강화에 더해 비소모 후보(슬롯 확장·해금·즉시·골드·수호령)가 전부 계속
	# 나온다 — 특정 부류만 콕 집는 문구는 실제 후보와 다시 어긋난다.
	if PerkConversionFlags.is_enabled():
		return LanguageSettings.translate_text("강화·비소모 퍽만")
	return LanguageSettings.translate_text("보유 퍽 강화만")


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


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()
