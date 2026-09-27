extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const ChoiceLayout := preload("res://scripts/characters/runtime_perk_choice_layout.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const FIXTURE := "res://tests/fixtures/mugong_card_copy_20260912.json"
const FORBIDDEN := ["—", "Godot", "포트", "초월자의 왕관", "점화", "스매셔", "바이퍼", "레이저", "제트팩", "보스"]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var raw := {}
	for pool: Dictionary in [Catalog.COMMON_PERKS, Catalog.SMASHER_PERKS, Catalog.VIPER_PERKS, Catalog.SOLDIER_PERKS, Catalog.CONVERTED_PERKS, Catalog.CONVERTED_MYTHIC_PERKS, Catalog.ACQUISITION_ONLY_PERKS, Catalog.INSTANT_PERKS]:
		raw.merge(pool.duplicate(true))
	raw["gold_choice"] = Catalog.GOLD_CHOICE.duplicate(true)
	if OS.get_environment("MC_COPY_REVERSE") == "1":
		raw["item_luck"]["detail"] = "인보결로 필드 아이템 스폰 시간을 단축합니다."
	var fixtures: Array = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)) as Array
	_expect(fixtures.size() == 96, "approved table must contain 96 details")
	var accepted := 0
	var fine_count := 0
	var catalog := Catalog.new()
	var renderer := Renderer.new()
	var layout: Dictionary = ChoiceLayout.new().build_layout(Vector2(2020, 1246), 3, true)
	var card_size: Vector2 = layout.get("card_size", Vector2.ZERO)
	for entry: Dictionary in fixtures:
		var perk_id := str(entry["id"])
		var data: Dictionary = raw.get(perk_id, {})
		var detail := str(data.get("detail", ""))
		_expect(detail == str(entry["detail"]), "%s must match the approved new body verbatim" % perk_id)
		_expect(detail != str(entry["baseline_detail"]), "%s must remove the old body" % perk_id)
		_expect(str(data.get("fine_print", "")) == str(entry["fine_print"]), "%s fine_print must match the approved table" % perk_id)
		if not bool(entry["accepted"]):
			continue
		accepted += 1
		_expect(not detail.begins_with(str(data.get("name", ""))), "%s must not repeat its name at the beginning" % perk_id)
		for token: String in FORBIDDEN:
			_expect(not detail.contains(token), "%s contains forbidden token %s" % [perk_id, token])
			_expect(not str(data.get("fine_print", "")).contains(token), "%s fine_print contains forbidden token %s" % [perk_id, token])
		_expect(_terminal_count(detail) <= 3, "%s has too many sentence terminals" % perk_id)
		if not str(entry["fine_print"]).is_empty():
			fine_count += 1
			_expect(not str(data.get("fine_print", "")).is_empty(), "%s requires fine_print" % perk_id)
		var choice := catalog.get_perk_data(perk_id).duplicate(true)
		var descriptions: Dictionary = choice.get("descriptions", {})
		choice["next_level"] = 1
		choice["description"] = str(descriptions.get(1, ""))
		renderer._ensure_card_desc_cache([choice], card_size.x, null, card_size.y * ChoiceLayout.CARD_DESCRIPTION_HEIGHT_RATIO)
		var cached: Dictionary = renderer._card_desc_cache[0]
		_expect(int(cached.get("discarded_line_count", -1)) == 0, "%s approved card must discard zero rows" % perk_id)
		# MC-D: fine_print never touches the rest face; it only lives in the hover
		# variant, so compare the entry with the hover variant masked out.
		var with_fine: Dictionary = cached.duplicate(true)
		var with_fine_hover: Dictionary = with_fine.get("hover", {})
		with_fine.erase("hover")
		choice.erase("fine_print")
		renderer._ensure_card_desc_cache([choice], card_size.x, null, card_size.y * ChoiceLayout.CARD_DESCRIPTION_HEIGHT_RATIO)
		var without_fine: Dictionary = (renderer._card_desc_cache[0] as Dictionary).duplicate(true)
		var without_fine_hover: Dictionary = without_fine.get("hover", {})
		without_fine.erase("hover")
		_expect(with_fine == without_fine, "%s fine_print must not affect the card face at rest" % perk_id)
		if not str(data.get("fine_print", "")).is_empty():
			_expect(int(with_fine_hover.get("fine_print_line_count", 0)) > 0 or bool(with_fine_hover.get("fine_print_omitted", false)), "%s hover variant must carry fine_print rows unless the budget omits them whole" % perk_id)
			_expect(int(without_fine_hover.get("fine_print_line_count", 0)) == 0, "%s hover variant without fine_print must carry no fine_print rows" % perk_id)
	_expect(accepted == 81, "style acceptance scope must contain 81 cards")
	_expect(fine_count == 26, "26 accepted cards require fine_print after c7f756a369 adds the blade cost floor")
	_expect(str(raw["megingjord"]["detail"]).contains("{chance}"), "Samjaegaemun must preserve its chance placeholder")
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		for entry: Dictionary in fixtures:
			var localized := LanguageSettings.localize_perk_data((raw[str(entry["id"])] as Dictionary).merged({"id": str(entry["id"])}))
			if locale != "ko":
				_expect(not localized.has("fine_print"), "%s must erase Korean fine_print in %s" % [entry["id"], locale])
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("mugong_card_copy_style_smoke: ok (details=96 accepted=81 fine_print=26 discarded=0)")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _terminal_count(value: String) -> int:
	var count := 0
	for index in value.length():
		if value[index] not in [".", "!", "?"]:
			continue
		if value[index] == "." and index > 0 and index + 1 < value.length() and value[index - 1].is_valid_int() and value[index + 1].is_valid_int():
			continue
		count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
