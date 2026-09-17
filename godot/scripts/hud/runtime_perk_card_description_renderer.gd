extends RefCounted

# Owns card description/hover models, fitting and rendering. No facade reference.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

var _labels: ChoiceLabels
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const RuntimePerkOverflowDescriptions := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")

const RuntimePerkDescriptionEmphasis := preload("res://scripts/hud/runtime_perk_description_emphasis.gd")

const CARD_DESCRIPTION_BODY_COLOR := Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)

const CARD_DESCRIPTION_EMPHASIS_COLOR := Color(96.0 / 255.0, 55.0 / 255.0, 26.0 / 255.0)

const CARD_HOVER_FINE_PRINT_GAP := 6.0

var _card_desc_cache_signature := 0

var _card_desc_cache: Array = []

var _last_card_desc_hovered_index := -1


func _init(text: OverlayTextRenderer, labels: ChoiceLabels) -> void:
	_text = text
	_labels = labels


func _draw_per_card_descriptions(canvas: CanvasItem, runtime_state: Object, choices: Array, selected_index: int, layout: Dictionary, animation_time: float, hovered_index: int = -1) -> void:
	if choices.is_empty():
		return
	var alpha: float = clamp(animation_time / 0.3, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var card_size: Vector2 = _get_vector2(layout.get("card_size", Vector2(250.0, 126.0)))
	var cards_start: Vector2 = _get_vector2(layout.get("cards_start", Vector2.ZERO))
	var card_gap: float = float(layout.get("card_gap", 16.0))
	var desc_rect: Rect2 = _get_rect2(layout.get("desc_rect", Rect2()))
	if card_size.x <= 0.0 or desc_rect.size.y <= 0.0:
		return
	_ensure_card_desc_cache(choices, card_size.x, runtime_state, desc_rect.size.y)
	_last_card_desc_hovered_index = -1
	for i in range(min(choices.size(), _card_desc_cache.size())):
		var choice: Dictionary = _get_dict(choices[i])
		if bool(choice.get("reward_pick_spent", false)) or bool(choice.get("start_card_absorbing", false)):
			continue
		var col_x: float = cards_start.x + float(i) * (card_size.x + card_gap)
		var block := Rect2(Vector2(col_x, desc_rect.position.y), Vector2(card_size.x, desc_rect.size.y))
		var hovered := i == hovered_index and _card_desc_hover_swaps(_get_dict(_card_desc_cache[i]))
		if hovered:
			_last_card_desc_hovered_index = i
		_draw_card_description_block(canvas, choice, _get_dict(_card_desc_cache[i]), block, i == selected_index, alpha, hovered)


func _hovered_card_index(view_model: Dictionary, mouse_pos: Vector2) -> int:
	var choices := _get_array(view_model.get("choices", []))
	var rects := _get_array(view_model.get("card_rects", []))
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		if not _get_rect2(rects[index]).has_point(mouse_pos):
			continue
		var choice := _get_dict(choices[index])
		if bool(choice.get("reward_pick_spent", false)) or bool(choice.get("reward_pick_absorbing", false)) or bool(choice.get("start_card_absorbing", false)):
			return -1
		return index
	return -1


static func _card_desc_hover_swaps(cached: Dictionary) -> bool:
	var hover_value: Variant = cached.get("hover", {})
	return hover_value is Dictionary and bool((hover_value as Dictionary).get("swaps", false))


func _draw_card_description_block(canvas: CanvasItem, choice: Dictionary, cached: Dictionary, rect: Rect2, selected: bool, alpha: float, hovered: bool = false) -> void:
	var icon_color: Color = _get_color(choice.get("icon_color", Color.WHITE))
	var accent_lines: Array = _get_array(cached.get("accent_lines", []))
	var body_lines: Array = _get_array(cached.get("body_lines", []))
	var accent_segment_lines: Array = _get_array(cached.get("accent_segment_lines", []))
	var body_segment_lines: Array = _get_array(cached.get("body_segment_lines", []))
	var font_size: int = int(cached.get("font_size", 14))
	var fine_print_gap_index := -1
	if hovered and _card_desc_hover_swaps(cached):
		var hover: Dictionary = _get_dict(cached.get("hover", {}))
		accent_lines = []
		accent_segment_lines = []
		body_lines = _get_array(hover.get("lines", []))
		body_segment_lines = _get_array(hover.get("segment_lines", []))
		font_size = int(hover.get("font_size", font_size))
		fine_print_gap_index = int(hover.get("fine_print_gap_index", -1))
	var line_h: float = float(font_size + 4)
	var box := Rect2(rect.position + Vector2(14.0, 3.0), rect.size - Vector2(28.0, 6.0))
	if selected:
		canvas.draw_rect(box, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.055 * alpha))
	var rule_color := Color(94.0 / 255.0, 70.0 / 255.0, 42.0 / 255.0, (0.56 if selected else 0.34) * alpha)
	canvas.draw_line(box.position, Vector2(box.end.x, box.position.y), rule_color, 1.0)
	var seal_center := box.position + Vector2(4.0, 7.0)
	canvas.draw_circle(seal_center, 2.3, Color(icon_color.r, icon_color.g, icon_color.b, 0.60 * alpha))

	var text_x: float = box.position.x + 8.0
	var y: float = box.position.y + float(font_size) + 8.0

	var body_color := Color(CARD_DESCRIPTION_BODY_COLOR.r, CARD_DESCRIPTION_BODY_COLOR.g, CARD_DESCRIPTION_BODY_COLOR.b, 0.96 * alpha)
	var emphasis_color := Color(CARD_DESCRIPTION_EMPHASIS_COLOR.r, CARD_DESCRIPTION_EMPHASIS_COLOR.g, CARD_DESCRIPTION_EMPHASIS_COLOR.b, alpha)
	for line_index in range(accent_lines.size()):
		var segments: Array = (
			_get_array(accent_segment_lines[line_index])
			if line_index < accent_segment_lines.size()
			else RuntimePerkDescriptionEmphasis.split_segments(str(accent_lines[line_index]))
		)
		_draw_card_description_segments(canvas, segments, Vector2(text_x, y), font_size, body_color, emphasis_color)
		y += line_h

	if not body_lines.is_empty():
		if not accent_lines.is_empty():
			y += 2.0
		for line_index in range(body_lines.size()):
			if line_index == fine_print_gap_index:
				y += CARD_HOVER_FINE_PRINT_GAP
			var segments: Array = (
				_get_array(body_segment_lines[line_index])
				if line_index < body_segment_lines.size()
				else RuntimePerkDescriptionEmphasis.split_segments(str(body_lines[line_index]))
			)
			_draw_card_description_segments(canvas, segments, Vector2(text_x, y), font_size, body_color, emphasis_color)
			y += line_h


func _draw_card_description_segments(
	canvas: CanvasItem,
	segments: Array,
	baseline: Vector2,
	font_size: int,
	body_color: Color,
	emphasis_color: Color
) -> void:
	var font := _text._get_font()
	if font == null:
		return
	var x := baseline.x
	for segment_value in segments:
		if not (segment_value is Dictionary):
			continue
		var segment := segment_value as Dictionary
		var text := str(segment.get("text", ""))
		if text == "":
			continue
		var color := emphasis_color if bool(segment.get("emphasized", false)) else body_color
		canvas.draw_string(font, Vector2(x, baseline.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
		x += _text._get_text_size(font, text, font_size).x


# Rebuilds the wrapped description lines only when the choice set or card width
# changes; the per-frame draw path then just blits the cached lines.
#
# Layout intent (2026-07-09 readability pass): the card already shows the name and
	# the 경지/비급/즉시/골드 tag, so the description column does NOT repeat them. It shows
# at most two tiers:
#  - accent = the numeric effect (`description`), highlighted, ONLY for scaling perks
	#    where the number is the point (성급-tagged). Unlock/instant/gold perks skip it


func _ensure_card_desc_cache(
	choices: Array,
	card_width: float,
	runtime_state: Object = null,
	description_height: float = -1.0
) -> void:
	var signature: int = hash([
		hash(choices),
		int(round(card_width)),
		int(round(description_height)),
		_perk_polish_cache_signature(runtime_state),
	])
	if signature == _card_desc_cache_signature and not _card_desc_cache.is_empty():
		return
	_card_desc_cache_signature = signature
	_card_desc_cache = []
	var inner_width: float = max(20.0, card_width - 44.0)
	var compact_many_cards: bool = choices.size() >= 5 and card_width < 160.0
	# S2 keeps the normal 18px target, but a single exhaustive mechanics card
	# (사독귀일) needs the established compact-card 10px floor to retain every row.
	# The catalog seal records which entries reach this floor across all locales.
	var minimum_font_size := 10
	var description_font_size: int = clampi(int(round(card_width / 16.4)), minimum_font_size, 18)
	var legacy_body_line_limit := 2 if compact_many_cards else 3
	for choice_value in choices:
		var choice: Dictionary = _get_dict(choice_value)
		var description := str(choice.get("description", ""))
		description = LanguageSettings.translate_text(description)
		description = RuntimePerkOverflowDescriptions.append_polish_delta(
			description,
			str(choice.get("id", "")),
			int(choice.get("next_level", choice.get("level", 1))),
			runtime_state
		)
		var detail := LanguageSettings.translate_text(str(choice.get("detail", "")))
		var has_distinct_detail: bool = detail != "" and detail.strip_edges() != description.strip_edges()
		# Training has no Mugong level by contract, but its repeatable stat delta is
		# still the primary card information and must retain the numeric accent.
		var is_training: bool = bool(choice.get("is_physique_training", false))
		var is_scaling: bool = _labels._is_scaling_perk_choice(choice)
		var accent_text := ""
		var body_text := ""
		if is_training and has_distinct_detail:
			accent_text = description
			body_text = detail
		elif has_distinct_detail:
			# MC-D: 성급 무공의 수치 줄은 카드 면(평소)에서 빠지고 호버 변형으로 간다.
			body_text = detail
		else:
			body_text = description
		var fitted: Dictionary = _fit_card_description_text(
			accent_text,
			body_text,
			description_font_size,
			minimum_font_size,
			inner_width,
			description_height,
			legacy_body_line_limit
		)
		var accent_wrap: Dictionary = fitted.get("accent_wrap", _text._empty_wrap_result())
		var body_wrap: Dictionary = fitted.get("body_wrap", _text._empty_wrap_result())
		# Collapsed summaries (non-Korean fallback: description == detail) carry no
		# distinct rank text, so they never swap into a rank list.
		var hover: Dictionary = _build_card_hover_variant(
			choice,
			runtime_state,
			is_scaling and not is_training and has_distinct_detail,
			description,
			body_text,
			description_font_size,
			minimum_font_size,
			inner_width,
			description_height
		)
		_card_desc_cache.append({
			"font_size": int(fitted.get("font_size", description_font_size)),
			"accent_lines": accent_wrap.get("lines", []),
			"body_lines": body_wrap.get("lines", []),
			"accent_segment_lines": RuntimePerkDescriptionEmphasis.split_lines(accent_wrap.get("lines", [])),
			"body_segment_lines": RuntimePerkDescriptionEmphasis.split_lines(body_wrap.get("lines", [])),
			"source_line_count": int(accent_wrap.get("source_line_count", 0)) + int(body_wrap.get("source_line_count", 0)),
			"appended_line_count": int(accent_wrap.get("appended_line_count", 0)) + int(body_wrap.get("appended_line_count", 0)),
			"discarded_line_count": int(accent_wrap.get("discarded_line_count", 0)) + int(body_wrap.get("discarded_line_count", 0)),
			"discarded_character_count": int(accent_wrap.get("discarded_character_count", 0)) + int(body_wrap.get("discarded_character_count", 0)),
			"required_text_height": float(fitted.get("required_text_height", 0.0)),
			"available_text_height": float(fitted.get("available_text_height", 0.0)),
			"fits_height": bool(fitted.get("fits_height", true)),
			"hover": hover,
		})


func _build_card_hover_variant(
	choice: Dictionary,
	runtime_state: Object,
	is_scaling_mugong: bool,
	offered_description: String,
	rest_body_text: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float
) -> Dictionary:
	var fine_print := LanguageSettings.translate_text(str(choice.get("fine_print", ""))).strip_edges()
	var rows: Array = []  # [{text, offered}]
	var rank_row_count := 0
	if is_scaling_mugong:
		var perk_id := str(choice.get("id", ""))
		var descriptions: Dictionary = _get_dict(choice.get("descriptions", {}))
		var max_level := maxi(1, int(choice.get("max_level", 1)))
		var offered := maxi(1, int(choice.get("next_level", choice.get("level", 1))))
		var top_rank := maxi(max_level, offered)
		for rank in range(1, top_rank + 1):
			var text := ""
			if rank == offered and offered_description.strip_edges() != "":
				text = offered_description
			else:
				text = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(perk_id, descriptions, rank, runtime_state)
			if text.strip_edges() == "":
				continue
			rows.append({
				"text": "%s: %s" % [LanguageSettings.format_mugong_level(rank, max_level), text],
				"offered": rank == offered,
			})
		rank_row_count = rows.size()
	else:
		if fine_print == "":
			return {"swaps": false, "lines": [], "segment_lines": [], "rank_row_count": 0, "fine_print_line_count": 0, "fine_print_omitted": false, "fits_height": true, "font_size": preferred_font_size}
		if rest_body_text.strip_edges() != "":
			rows.append({"text": rest_body_text, "offered": false})
	if rows.is_empty() and fine_print == "":
		return {"swaps": false, "lines": [], "segment_lines": [], "rank_row_count": 0, "fine_print_line_count": 0, "fine_print_omitted": false, "fits_height": true, "font_size": preferred_font_size}
	var fitted := _fit_card_hover_text(rows, fine_print, preferred_font_size, minimum_font_size, inner_width, description_height)
	var lines: Array = []
	var segment_lines: Array = []
	var offered_line_indices: Array = []
	var row_wraps: Array = fitted.get("row_wraps", [])
	for row_index in range(row_wraps.size()):
		var wrap: Dictionary = _get_dict(row_wraps[row_index])
		var offered := bool(_get_dict(rows[row_index]).get("offered", false))
		for line_value in _get_array(wrap.get("lines", [])):
			var line := str(line_value)
			var segments: Array = RuntimePerkDescriptionEmphasis.split_segments(line)
			if offered:
				# 제공 성급 행은 줄 전체를 강조색으로. 토큰 분할은 유지해 공용 강조 소유자의
				# 수치 세그먼트 계약(S3 씰)이 그대로 관통한다.
				offered_line_indices.append(lines.size())
				var emphasized: Array = []
				for segment_value in segments:
					var segment: Dictionary = _get_dict(segment_value).duplicate()
					segment["emphasized"] = true
					emphasized.append(segment)
				segments = emphasized
			segment_lines.append(segments)
			lines.append(line)
	var fine_wrap: Dictionary = _get_dict(fitted.get("fine_wrap", _text._empty_wrap_result()))
	var fine_lines: Array = _get_array(fine_wrap.get("lines", []))
	var rank_line_count := lines.size()
	if not fine_lines.is_empty():
		for line_value in fine_lines:
			segment_lines.append(RuntimePerkDescriptionEmphasis.split_segments(str(line_value)))
			lines.append(str(line_value))
	return {
		"swaps": true,
		"font_size": int(fitted.get("font_size", preferred_font_size)),
		"lines": lines,
		"segment_lines": segment_lines,
		"rank_row_count": rank_row_count,
		"rank_line_count": rank_line_count,
		"offered_line_indices": offered_line_indices,
		"fine_print_line_count": fine_lines.size(),
		"fine_print_omitted": bool(fitted.get("fine_print_omitted", false)),
		"fine_print_gap_index": rank_line_count if not fine_lines.is_empty() and rank_line_count > 0 else -1,
		"appended_line_count": lines.size(),
		"discarded_line_count": int(fitted.get("discarded_line_count", 0)),
		"required_text_height": float(fitted.get("required_text_height", 0.0)),
		"available_text_height": float(fitted.get("available_text_height", 0.0)),
		"fits_height": bool(fitted.get("fits_height", true)),
	}


func _fit_card_hover_text(
	rows: Array,
	fine_print: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float
) -> Dictionary:
	var available_text_height := INF if description_height <= 0.0 else maxf(0.0, description_height - 6.0)
	var attempts: Array = [true, false] if fine_print != "" else [false]
	var last: Dictionary = {}
	for with_fine in attempts:
		for candidate_font_size in range(preferred_font_size, minimum_font_size - 1, -1):
			var row_wraps: Array = []
			var row_line_count := 0
			var discarded := 0
			for row_value in rows:
				var wrap := _text._wrap_text_px_with_budget(str(_get_dict(row_value).get("text", "")), candidate_font_size, inner_width, 10000)
				row_wraps.append(wrap)
				row_line_count += int(wrap.get("appended_line_count", 0))
				discarded += int(wrap.get("discarded_line_count", 0))
			var fine_wrap: Dictionary = _text._wrap_text_px_with_budget(fine_print, candidate_font_size, inner_width, 10000) if with_fine else _text._empty_wrap_result()
			var fine_line_count := int(fine_wrap.get("appended_line_count", 0))
			discarded += int(fine_wrap.get("discarded_line_count", 0))
			var line_count := row_line_count + fine_line_count
			var required := 0.0
			if line_count > 0:
				required = float(candidate_font_size + 8) + float(line_count) * float(candidate_font_size + 4)
				if row_line_count > 0 and fine_line_count > 0:
					required += CARD_HOVER_FINE_PRINT_GAP
			last = {
				"font_size": candidate_font_size,
				"row_wraps": row_wraps,
				"fine_wrap": fine_wrap,
				"fine_print_omitted": fine_print != "" and not with_fine,
				"discarded_line_count": discarded,
				"required_text_height": required,
				"available_text_height": available_text_height,
				"fits_height": required <= available_text_height,
			}
			if required <= available_text_height:
				return last
	return last


func _fit_card_description_text(
	accent_text: String,
	body_text: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float,
	legacy_body_line_limit: int
) -> Dictionary:
	# Direct helper callers predating S2 do not know the layout rect. Preserve their
	# explicit max-line contract; the production start/reward path always passes it.
	if description_height <= 0.0:
		var legacy_accent := _text._wrap_text_px_with_budget(accent_text, preferred_font_size, inner_width, 2) if accent_text != "" else _text._empty_wrap_result()
		var legacy_body := _text._wrap_text_px_with_budget(body_text, preferred_font_size, inner_width, legacy_body_line_limit)
		return {
			"font_size": preferred_font_size,
			"accent_wrap": legacy_accent,
			"body_wrap": legacy_body,
			"required_text_height": _description_text_height(preferred_font_size, legacy_accent, legacy_body),
			"available_text_height": INF,
			"fits_height": true,
		}
	var available_text_height := maxf(0.0, description_height - 6.0)
	for candidate_font_size in range(preferred_font_size, minimum_font_size - 1, -1):
		var accent_wrap := _text._wrap_text_px_with_budget(accent_text, candidate_font_size, inner_width, 10000) if accent_text != "" else _text._empty_wrap_result()
		var body_wrap := _text._wrap_text_px_with_budget(body_text, candidate_font_size, inner_width, 10000)
		var required_text_height := _description_text_height(candidate_font_size, accent_wrap, body_wrap)
		if required_text_height <= available_text_height:
			return {
				"font_size": candidate_font_size,
				"accent_wrap": accent_wrap,
				"body_wrap": body_wrap,
				"required_text_height": required_text_height,
				"available_text_height": available_text_height,
				"fits_height": true,
			}
	# Keep the full wrapped copy in the cache even when authored text cannot fit at
	# the readability floor. The structural seal will fail on fits_height instead
	# of allowing a silent ellipsis to turn the layout RED into a visual GREEN.
	var floor_accent := _text._wrap_text_px_with_budget(accent_text, minimum_font_size, inner_width, 10000) if accent_text != "" else _text._empty_wrap_result()
	var floor_body := _text._wrap_text_px_with_budget(body_text, minimum_font_size, inner_width, 10000)
	return {
		"font_size": minimum_font_size,
		"accent_wrap": floor_accent,
		"body_wrap": floor_body,
		"required_text_height": _description_text_height(minimum_font_size, floor_accent, floor_body),
		"available_text_height": available_text_height,
		"fits_height": false,
	}


func _description_text_height(font_size: int, accent_wrap: Dictionary, body_wrap: Dictionary) -> float:
	var accent_count := int(accent_wrap.get("appended_line_count", 0))
	var body_count := int(body_wrap.get("appended_line_count", 0))
	if accent_count + body_count <= 0:
		return 0.0
	return (
		float(font_size + 8)
		+ float(accent_count + body_count) * float(font_size + 4)
		+ (2.0 if accent_count > 0 and body_count > 0 else 0.0)
	)


func _perk_polish_cache_signature(runtime_state: Object) -> int:
	if runtime_state == null:
		return 0
	if runtime_state.has_method("get_perk_amplify_multiplier"):
		return int(round(float(runtime_state.call("get_perk_amplify_multiplier", "common_swiftness")) * 10000.0))
	if runtime_state.has_method("_get_perk_amplify_multiplier"):
		return int(round(float(runtime_state.call("_get_perk_amplify_multiplier", "common_swiftness")) * 10000.0))
	return 0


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
