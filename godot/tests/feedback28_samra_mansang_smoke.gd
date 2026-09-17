extends SceneTree

# 피드백28 D1(2026-09-17): 절세무공 '삼라만상' — 노드 선택 경로 공 발사로 흩뿌려진 무혼·금화·불씨 양 +300%(4배).
# 카탈로그(절세무공 명단 15, 1레벨, 유효경지 면제)·값표(route_scatter_bonus_pct 300)·현지화 6개 언어·
# 승리 보상 픽 절세무공 후보(supreme lane)·실제 경로 보상 계산(_resolve_route_currency_contact_award: 금화/무혼 4배,
# 종류별 접촉 보너스 뒤에 곱함)·불씨 픽업(apply_ember_delta 4)·미보유 무변. 전용 아이콘은 비트맵 레인(코덱스) 대기라
# 아이콘 경로를 등록하지 않는다(카드는 절차 폴백).
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Values := preload("res://scripts/characters/perk_conversion_values.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const RouteOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")

const PERK_ID := "samra_mansang"
var _failures: Array[String] = []


class Registry extends RefCounted:
	var state: Object
	func get_instance(key: String) -> Object:
		return state if key == "runtime_perk_state" else null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	_catalog_contract()
	_localization()
	_route_amounts()
	_ember_pickup()
	LanguageSettings.set_test_locale_override("")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_samra_mansang_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _catalog_contract() -> void:
	var data: Dictionary = Catalog.CONVERTED_MYTHIC_PERKS.get(PERK_ID, {})
	_expect(not data.is_empty() and str(data.name) == "삼라만상" and int(data.max_level) == 1 and str(data.rarity) == "mythic" and str(data.tree) == "mythic" and bool(data.effective_level_exempt) and str(data.conversion_source) == PERK_ID, "삼라만상 is a one-level peerless art in the mythic roster (%s)" % [data])
	_expect(Catalog.CONVERTED_MYTHIC_PERKS.size() == 15, "roster grows to 15 (%d)" % Catalog.CONVERTED_MYTHIC_PERKS.size())
	_expect(str(data.get("descriptions", {}).get(1, "")).contains("300%") and str(data.get("detail", "")).contains("4배"), "copy states +300% / 4배")
	var catalog := Catalog.new()
	var resolved: Dictionary = catalog.get_perk_data(PERK_ID)
	_expect(str(resolved.get("id", "")) == PERK_ID and str(resolved.get("name", "")) == "삼라만상", "get_perk_data resolves the perk")
	_expect(is_equal_approx(Values.get_mythic_value(PERK_ID, "route_scatter_bonus_pct"), 300.0) and Values.has_perk(PERK_ID), "value table: route_scatter_bonus_pct 300")
	_expect(str(Values.CONVERSION_SOURCE_TO_PERK.get(PERK_ID, "")) == PERK_ID, "the peerless roster maps the art to itself in the conversion source map")
	# 아이콘 미등록 = 절차 폴백(draw_icon false) — 비트맵 레인이 채우면 경로가 붙는다.
	_expect(not IconRenderer.PERK_ICON_PATHS.has(PERK_ID) and not IconRenderer.PERK_SHEET_PATHS.has(PERK_ID), "icon paths are left for the bitmap lane (procedural fallback until then)")
	# 승리 보상 픽 절세무공 후보: 미보유 상태에서 후보 목록에 든다.
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
	_expect(source.contains("RuntimePerkCatalog.CONVERTED_MYTHIC_PERKS.keys()"), "supreme lane enumerates the mythic roster (so the new art is offered)")


func _localization() -> void:
	var catalog := Catalog.new()
	for locale in ["en", "zh", "ja", "es", "pt_BR", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		var data: Dictionary = catalog.get_perk_data(PERK_ID)
		var name := str(data.get("name", ""))
		var detail := str(data.get("detail", ""))
		var hangul := RegEx.new()
		hangul.compile("[가-힣]")
		_expect(not name.is_empty() and hangul.search(name) == null and hangul.search(detail) == null and detail.contains("300%"), "%s: localized name/summary without Korean leak (%s / %s)" % [locale, name, detail])
	LanguageSettings.set_test_locale_override("ko")


func _route_amounts() -> void:
	var registry := Registry.new()
	var runtime := RuntimeState.new()
	registry.state = runtime
	var route := RouteOwner.new()
	route._active_registry = registry
	runtime.runtime_skill_levels = {}
	_expect(int(route._resolve_route_currency_contact_award("gold", 100, "d1-none")["amount"]) == 100 and int(route._resolve_route_currency_contact_award("muhon", 1, "d1-none-m")["amount"]) == 1, "without the art the route amounts are unchanged")
	runtime.runtime_skill_levels = {PERK_ID: 1}
	_expect(is_equal_approx(route._route_scatter_scale(), 4.0), "owned: scale 4.0 (%s)" % route._route_scatter_scale())
	var gold: Dictionary = route._resolve_route_currency_contact_award("gold", 100, "d1-gold")
	var muhon: Dictionary = route._resolve_route_currency_contact_award("muhon", 1, "d1-muhon")
	_expect(int(gold["amount"]) == 400 and int(muhon["amount"]) == 4, "owned: gold 100 → 400, muhon 1 → 4 (%s / %s)" % [gold.amount, muhon.amount])
	_expect(int(route._resolve_route_currency_contact_award("gold", 0, "d1-zero")["amount"]) == 0, "zero stays zero")
	# 금광(금화 접촉 보너스)과 겹치면 곱한다: 100 × 1.4 × 4 = 560.
	runtime.runtime_skill_levels = {PERK_ID: 1, "gold_digger": 1}
	var stacked: Dictionary = route._resolve_route_currency_contact_award("gold", 100, "d1-stack")
	_expect(int(stacked["amount"]) == 560 and is_equal_approx(float(stacked["bonus_pct"]), 40.0), "stacks multiplicatively with the gold contact bonus (%s)" % stacked.amount)


func _ember_pickup() -> void:
	var registry := Registry.new()
	var runtime := RuntimeState.new()
	registry.state = runtime
	var route := RouteOwner.new()
	route._active_registry = registry
	runtime.runtime_skill_levels = {PERK_ID: 1}
	_expect(route._scale_route_scatter_amount(1) == 4, "an ember pickup grants 4 embers (before the life cap)")
	runtime.runtime_skill_levels = {}
	_expect(route._scale_route_scatter_amount(1) == 1, "without the art an ember pickup grants 1")
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(source.contains("_run_state.apply_ember_delta(_scale_route_scatter_amount(1), \"pickup\")"), "the ember pickup branch applies the scaled delta")
