extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PhysiqueTrainingCatalog := preload(
	"res://scripts/characters/physique_training_catalog.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)

var _failures: Array[String] = []
var _remove_accumulated_copy := false


func _init() -> void:
	_remove_accumulated_copy = (
		OS.get_environment("TRAINING_CARD_ACCUMULATED_COPY_REMOVED") == "1"
	)
	var original_language := LanguageSettings.get_language()
	var catalog := PhysiqueTrainingCatalog.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var card_rect := _production_training_card_rect()
	_expect(
		is_equal_approx(card_rect.size.x, 245.0),
		"the copy seal must use the production 245px training-card width"
	)
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		_verify_accumulated_copy(locale, catalog, renderer, card_rect)
		_verify_card_body_width(locale, catalog, renderer, card_rect)
	LanguageSettings.set_test_locale_override(original_language)
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print(
			"training_card_accumulated_copy_seal: "
			+ "locales=7 body=per_level hover=count_and_accumulated "
			+ "production_width=245 clipped_rows=0"
		)
		print("training_card_accumulated_copy_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_accumulated_copy(
	locale: String,
	catalog: Object,
	renderer: Object,
	card_rect: Rect2
) -> void:
	var card: Dictionary = catalog.build_card("physique_dash_recharge", 1)
	if _remove_accumulated_copy:
		card.erase("training_accumulated_tooltip")
	var description := str(card.get("description", ""))
	var accumulated_tooltip := str(card.get("training_accumulated_tooltip", ""))
	var accumulated_labels := {
		LanguageSettings.LANGUAGE_KOREAN: "누적",
		LanguageSettings.LANGUAGE_ENGLISH: "cumulative",
		LanguageSettings.LANGUAGE_CHINESE: "累计",
		LanguageSettings.LANGUAGE_JAPANESE: "累計",
		LanguageSettings.LANGUAGE_SPANISH: "acumulada",
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL: "acumulada",
		LanguageSettings.LANGUAGE_RUSSIAN: "суммарное",
	}
	_expect(
		not description.contains("12%")
		and not description.contains(str(accumulated_labels.get(locale, ""))),
		"%s compact card body must omit cumulative copy: %s" % [locale, description]
	)
	_expect(
		accumulated_tooltip.contains("-12%")
		and accumulated_tooltip.contains(str(accumulated_labels.get(locale, ""))),
		"%s hover copy must localize and sign the accumulated value: %s"
		% [locale, accumulated_tooltip]
	)
	if locale == LanguageSettings.LANGUAGE_KOREAN:
		_expect(
			description == "활주 재충전 시간 6% 감소",
			"Korean card body must keep only the per-level effect: %s" % description
		)
		_expect(
			accumulated_tooltip == "총 2회, 누적 -12% 감소",
			"Korean hover must state count and accumulated effect: %s"
			% accumulated_tooltip
		)
		_expect(
			not description.contains("—") and not accumulated_tooltip.contains("—"),
			"Korean training copy must not use an em dash"
		)
	else:
		_expect(
			description.contains("-6%") and not description.contains("-12%"),
			"%s body must sign only the per-level value: %s" % [locale, description]
		)

	var action := {
		"id": "training_stat:physique_dash_recharge",
		"label": str(card.get("name", "")),
		"cost_text": "10",
		"enabled": true,
		"payload": {
			"choice": card,
			"presentation": {"target": str(card.get("name", ""))},
		},
	}
	var hover_layout: Dictionary = renderer.build_tower_node_hover_detail_layout(
		action,
		card_rect
	)
	var hover_rows: Array = hover_layout.get("rows", [])
	var rendered_hover := " ".join(hover_rows)
	_expect(
		_strip_layout_whitespace(rendered_hover).contains(
			_strip_layout_whitespace(accumulated_tooltip)
		),
		"%s production hover rows must retain the complete cumulative copy: %s"
		% [locale, hover_rows]
	)
	_expect(
		not rendered_hover.contains("..."),
		"%s production hover must not clip cumulative copy: %s" % [locale, hover_rows]
	)


func _verify_card_body_width(
	locale: String,
	catalog: Object,
	renderer: Object,
	card_rect: Rect2
) -> void:
	for training_id: String in PhysiqueTrainingCatalog.TRAINING_IDS:
		var card: Dictionary = catalog.build_card(training_id, 1)
		var action := {
			"id": "training_stat:%s" % training_id,
			"enabled": true,
			"payload": {"choice": card},
		}
		var layout: Dictionary = renderer.build_tower_node_card_text_layout(
			action,
			card_rect,
			{"training_c01_chrome": true}
		)
		var rows: Array = layout.get("description_rows", [])
		var source_row_count := int(layout.get("source_description_row_count", -1))
		var appended_row_count := int(layout.get("appended_description_row_count", -1))
		_expect(
			bool(layout.get("compact_card", false)),
			"%s %s must use the compact production-card layout" % [locale, training_id]
		)
		_expect(
			not rows.is_empty()
			and source_row_count == appended_row_count
			and not " ".join(rows).contains("..."),
			"%s %s body must fit without discarded rows: source=%d appended=%d rows=%s"
			% [locale, training_id, source_row_count, appended_row_count, rows]
		)
		var font_value: Variant = layout.get("text_font", null)
		var font: Font = font_value as Font if font_value is Font else null
		var font_size := int(layout.get("description_font_size", 0))
		var text_width := float(layout.get("text_width", 0.0))
		_expect(font != null, "%s %s body seal requires the production font" % [locale, training_id])
		if font == null:
			continue
		for row_value: Variant in rows:
			var row := str(row_value)
			_expect(
				font.get_string_size(
					row,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1.0,
					font_size
				).x <= text_width + 0.1,
				"%s %s body row exceeds its %.1fpx lane: %s"
				% [locale, training_id, text_width, row]
			)


func _production_training_card_rect() -> Rect2:
	var grid: Rect2 = TowerAscentNodeModalState.TRAINING_CARD_GRID_RECT
	var rows := maxi(1, TowerAscentNodeModalState.TRAINING_CARD_GRID_ROWS)
	var row_height := (
		grid.size.y
		- TowerAscentNodeModalState.TRAINING_GRID_ROW_GAP * float(rows - 1)
	) / float(rows)
	return Rect2(grid.position, Vector2(grid.size.x, row_height))


func _strip_layout_whitespace(value: String) -> String:
	return value.replace(" ", "").replace("\t", "").replace("\r", "").replace("\n", "")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
