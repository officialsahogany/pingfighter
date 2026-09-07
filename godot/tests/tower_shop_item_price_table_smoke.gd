extends SceneTree

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const TowerAscentShopShelfBuilder := preload(
	"res://scripts/tower_ascent/tower_ascent_shop_shelf_builder.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowEconomyProgress := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_economy_progress.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentShopInventory := preload(
	"res://scripts/tower_ascent/tower_ascent_shop_inventory.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const GUARDIAN_EGG_APPROVED_GOLD_PRICE := 1000
const EXPECTED_ACTIVE_ITEM_PRICES := {
	"gauge_charge": 200,
	"life_elixir": 400,
	"vitamin_pill": 300,
	"lingpet_spirit_water": 500,
	"lingpet_egg": GUARDIAN_EGG_APPROVED_GOLD_PRICE,
	"aipill": 300,
	"pandora_box": 800,
	"mystic_dice": 500,
	"grenade": 250,
	"flare": 300,
	"tear_gas": 200,
	"dynamite": 400,
	"molotov": 300,
	"stopwatch": 350,
	"magnet_field": 300,
	"long_boost": 250,
	"regeneration_potion": 350,
	"holy_barrier": 400,
	"dash_boost": 300,
	"wall": 200,
	"trampoline": 300,
	"campfire": 150,
	"boomerang": 250,
	"banana": 300,
	"soap": 250,
	"spider_mine": 300,
	"elixir_of_mastery": 1500,
}
const EXPECTED_DISPLAY_NAMES_BY_ID := {
	"gauge_charge": "탕약",
	"life_elixir": "오색약수",
	"vitamin_pill": "경신단",
	"lingpet_spirit_water": "심령수",
	"lingpet_egg": "수호령 알",
	"aipill": "신령환",
	"pandora_box": "도깨비 보따리",
	"mystic_dice": "팔자윷",
	"grenade": "폭화탄",
	"flare": "환광탄",
	"tear_gas": "최루탄",
	"dynamite": "폭렬화통",
	"molotov": "열화병",
	"stopwatch": "요술 회중시계",
	"magnet_field": "흡인진",
	"long_boost": "거신단",
	"regeneration_potion": "원기탕",
	"holy_barrier": "금강결계",
	"dash_boost": "축지부",
	"wall": "토벽패",
	"trampoline": "널뛰기",
	"campfire": "모닥불",
	"boomerang": "부메랑",
	"banana": "바나나",
	"soap": "비누",
	"spider_mine": "귀주뢰",
	"elixir_of_mastery": "대성영단",
}
const REGULAR_FILLER_IDS := [
	"gauge_charge",
	"life_elixir",
	"vitamin_pill",
	"aipill",
	"grenade",
	"flare",
]

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var selected_character_type := "soldier"
	var ai_mode := "champion"
	var current_stage := 4
	var active_item_slots: Array = []
	var passive_item_inventory: Array = []
	var equipment_slots: Dictionary = {}
	var chance_gems_count := 0
	var chance_gems_max := 3

	func request_battle_redraw() -> void:
		pass


class FakeUnlockStore:
	extends RefCounted

	var egg_unlocked := true

	func is_unlocked(_content_type: String, content_id: String) -> bool:
		return egg_unlocked or content_id != "lingpet_egg"


class FakePerkState:
	extends RefCounted

	var soul_summoning_owned := false

	func get_runtime_skill_level(skill_id: String) -> int:
		return int(soul_summoning_owned and skill_id == CommonSkillCatalog.SOUL_SUMMON_ART_ID)


class FakeActiveItemRuntime:
	extends RefCounted

	var granted_item_names: Array[String] = []

	func grant_item_to_slot(
		item_name: String,
		owner: Object,
		_registry: Object,
		_allow_overflow: bool = false
	) -> bool:
		if owner == null:
			return false
		granted_item_names.append(item_name)
		var slots: Array = owner.get("active_item_slots")
		slots.append({"name": item_name})
		owner.set("active_item_slots", slots)
		return true

	func debug_remove_item_from_slot(item_name: String, owner: Object, _registry: Object) -> void:
		if owner == null:
			return
		var slots: Array = owner.get("active_item_slots")
		for slot_index in range(slots.size() - 1, -1, -1):
			if str((slots[slot_index] as Dictionary).get("name", "")) == item_name:
				slots.remove_at(slot_index)
				break
		owner.set("active_item_slots", slots)


class FakeRegistry:
	extends RefCounted

	var unlock_store := FakeUnlockStore.new()
	var active_item_runtime := FakeActiveItemRuntime.new()
	var runtime_perk_state := FakePerkState.new()
	var lingpet_egg_runtime: Object = null

	func get_instance(key: String) -> Variant:
		match key:
			"tower_ascent_unlock_store":
				return unlock_store
			"active_item_runtime":
				return active_item_runtime
			"runtime_perk_state":
				return runtime_perk_state
			"lingpet_egg_runtime":
				return lingpet_egg_runtime
		return null

	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


class SingleItemShelfBuilder:
	extends RefCounted

	var target_item_name := ""
	var catalog := ActiveItemCatalog.new()

	func _init(item_name: String) -> void:
		target_item_name = item_name

	func build_candidate_shelves(_registry: Object = null, _owner: Object = null) -> Dictionary:
		var regular_ids: Array[String] = [target_item_name]
		for filler_id_value in REGULAR_FILLER_IDS:
			var filler_id := str(filler_id_value)
			if regular_ids.size() >= TowerAscentShopInventory.REGULAR_STOCK_COUNT:
				break
			if not regular_ids.has(filler_id):
				regular_ids.append(filler_id)
		var regular: Array[Dictionary] = []
		for item_name in regular_ids:
			regular.append(catalog.build_item_by_name(item_name))
		return {
			"regular": regular,
			"premium": [catalog.build_item_by_name("elixir_of_mastery")],
		}


class MissingPriceShelfBuilder:
	extends RefCounted

	var catalog := ActiveItemCatalog.new()

	func build_candidate_shelves(_registry: Object = null, _owner: Object = null) -> Dictionary:
		var regular: Array[Dictionary] = []
		for item_name_value in REGULAR_FILLER_IDS:
			regular.append(catalog.build_item_by_name(str(item_name_value)))
		regular.append({
			"name": "unpriced_probe",
			"display_name": "미등재 가격 표본",
			"type": "active",
			"rarity": "common",
			"chance": 1.0,
		})
		return {
			"regular": regular,
			"premium": [catalog.build_item_by_name("elixir_of_mastery")],
		}


class MissingPriceCapsuleCatalog:
	extends RefCounted

	var catalog := ActiveItemCatalog.new()

	func build_item_by_name(item_name: String) -> Dictionary:
		if item_name == "gauge_charge":
			return {
				"name": "unpriced_capsule_probe",
				"display_name": "unpriced capsule probe",
				"type": "active",
				"rarity": "common",
				"chance": 1.0,
			}
		return catalog.build_item_by_name(item_name)


class SupplyOnlyCapsuleCatalog:
	extends RefCounted

	var catalog := ActiveItemCatalog.new()

	func build_item_by_name(item_name: String) -> Dictionary:
		if item_name == "gauge_charge":
			return {
				"name": "supply_only_capsule_probe",
				"display_name": "supply-only capsule probe",
				"type": "active",
				"rarity": "common",
				"chance": 1.0,
				"supply_drop_only": true,
			}
		return catalog.build_item_by_name(item_name)


func _init() -> void:
	# Preserve this seven-point/gem economy fixture; ember rules have a separate seal.
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_guardian_egg_price_constant()
	_verify_guardian_egg_shop_display_price_and_locales()
	_verify_guardian_egg_purchase_debit()
	_verify_guardian_egg_affordability_boundary()
	_verify_guardian_egg_normal_offer_route()
	_verify_guardian_egg_cached_price_refresh()
	_verify_all_twenty_seven_prices_reach_generated_stock()
	_verify_unpriced_sale_candidate_fails_closed()
	_verify_unpriced_capsule_candidate_fails_closed()
	_verify_supply_only_capsule_candidate_is_filtered()
	_verify_mystic_dice_debits_five_hundred_gold_on_real_transaction_owner()
	_verify_restored_unpriced_stock_closes_before_purchase()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_shop_item_price_table_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_guardian_egg_price_constant() -> void:
	var failures_before := _failures.size()
	_expect(
		int(TowerAscentTuning.SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID.get("lingpet_egg", -1))
		== GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"guardian egg canonical shop price must be exactly 1000 gold"
	)
	_expect(
		TowerAscentTuning.get_shop_active_item_gold_price("lingpet_egg")
		== GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"guardian egg price lookup must return the canonical 1000-gold value"
	)
	_report_egg_leg("constant", failures_before)


func _verify_guardian_egg_shop_display_price_and_locales() -> void:
	var failures_before := _failures.size()
	var inventory := _build_guardian_egg_inventory("guardian-egg-display")
	_expect(bool(inventory.get("accepted", false)), "guardian egg display fixture must build production shop inventory")
	var egg_stock := _find_stock(inventory.get("stock", []), "lingpet_egg", "regular")
	_expect(not egg_stock.is_empty(), "guardian egg must reach a real regular shop stock card")
	_expect(
		int(egg_stock.get("base_price", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE
		and int(egg_stock.get("price", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"floor-1 guardian egg card must display the canonical 1000-gold price"
	)
	var locale_count := 0
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		var locale_table: Dictionary = TowerAscentNodeModalLocalization.TEXT_BY_LOCALE.get(locale, {})
		_expect(
			str(locale_table.get(TowerAscentNodeModalLocalization.KEY_COST_GOLD, "")).contains("{amount}")
			and str(locale_table.get(TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_GOLD, "")).contains("{required}")
			and str(locale_table.get(TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_GOLD, "")).contains("{shortfall}")
			and str(locale_table.get(TowerAscentNodeModalLocalization.KEY_SHOP_PURCHASED, "")).contains("{name}"),
			"%s must own all shop price/purchase formats without a Korean fallback or price literal" % locale
		)
		var localized_item := ActiveItemCatalog.new().build_item_by_name("lingpet_egg")
		var fixture := _build_guardian_egg_purchase_fixture(
			GUARDIAN_EGG_APPROVED_GOLD_PRICE, "guardian-egg-display-%s" % locale
		)
		var economy: Object = fixture.get("economy")
		var action := _find_egg_action(economy.call("_build_shop_actions"))
		var price_text := str(action.get("cost_text", ""))
		_expect(
			not str(localized_item.get("display_name", "")).is_empty()
			and str(action.get("label", "")) == str(localized_item.get("display_name", ""))
			and int(action.get("cost_gold", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE
			and price_text == TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_COST_GOLD,
				{"amount": GUARDIAN_EGG_APPROVED_GOLD_PRICE}
			)
			and not price_text.contains("{") and bool(action.get("enabled", false)),
			"%s guardian egg shop card must localize its name and formatted canonical price" % locale
		)
		var poor_fixture := _build_guardian_egg_purchase_fixture(
			GUARDIAN_EGG_APPROVED_GOLD_PRICE - 1, "guardian-egg-display-poor-%s" % locale
		)
		var poor_economy: Object = poor_fixture.get("economy")
		var poor_action := _find_egg_action(poor_economy.call("_build_shop_actions"))
		var shortage_text := str(poor_action.get("unavailable_reason", ""))
		_expect(
			not bool(poor_action.get("enabled", true))
			and shortage_text == TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_INSUFFICIENT_GOLD,
				{"required": GUARDIAN_EGG_APPROVED_GOLD_PRICE, "shortfall": 1}
			)
			and not shortage_text.contains("{"),
			"%s actual disabled action must format required gold and shortfall" % locale
		)
		var purchase: Dictionary = economy.call(
			"_execute_shop_purchase", str(fixture.get("stock_id", "")), "locale-%s" % locale
		)
		var purchase_text := str(purchase.get("message", ""))
		_expect(
			bool(purchase.get("accepted", false))
			and purchase_text.contains(str(localized_item.get("display_name", "")))
			and not purchase_text.contains("{"),
			"%s actual purchase confirmation must format the localized item name" % locale
		)
		if locale == LanguageSettings.LANGUAGE_KOREAN:
			_expect(
				not (price_text + shortage_text + purchase_text).contains("—"),
				"Korean guardian egg price copy must not use an em dash"
			)
		print("fb3b_egg_locale: %s cost=%s shortage=%s purchased=%s" % [
			locale, price_text, shortage_text, purchase_text,
		])
		locale_count += 1
	LanguageSettings.set_test_locale_override("")
	_expect(locale_count == 7, "guardian egg price copy seal must traverse all seven supported locales")
	_report_egg_leg("display_7_locales", failures_before)


func _verify_guardian_egg_purchase_debit() -> void:
	var failures_before := _failures.size()
	var fixture := _build_guardian_egg_purchase_fixture(
		GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"guardian-egg-debit"
	)
	var economy: Object = fixture.get("economy")
	var result: Dictionary = economy.call(
		"_execute_shop_purchase",
		str(fixture.get("stock_id", "")),
		"guardian-egg-debit:purchase"
	)
	_expect(
		bool(result.get("accepted", false)) and bool(result.get("applied", false)),
		"guardian egg purchase must commit through the real shop transaction owner"
	)
	_expect(
		int(economy.get_run_state_snapshot().get("gold", -1)) == 0
		and int(result.get("purchase", {}).get("price", -1))
		== GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"guardian egg purchase must debit the canonical 1000 gold exactly once"
	)
	_report_egg_leg("debit", failures_before)


func _verify_guardian_egg_affordability_boundary() -> void:
	var failures_before := _failures.size()
	var poor_fixture := _build_guardian_egg_purchase_fixture(
		GUARDIAN_EGG_APPROVED_GOLD_PRICE - 1,
		"guardian-egg-poor"
	)
	var poor_economy: Object = poor_fixture.get("economy")
	var poor_registry: FakeRegistry = poor_fixture.get("registry")
	var poor_result: Dictionary = poor_economy.call(
		"_execute_shop_purchase",
		str(poor_fixture.get("stock_id", "")),
		"guardian-egg-poor:purchase"
	)
	_expect(
		not bool(poor_result.get("accepted", true))
		and str(poor_result.get("reason", "")) == "insufficient_gold"
		and int(poor_economy.get_run_state_snapshot().get("gold", -1))
		== GUARDIAN_EGG_APPROVED_GOLD_PRICE - 1
		and poor_registry.active_item_runtime.granted_item_names.is_empty(),
		"999 gold must reject guardian egg purchase without a debit or grant"
	)

	var exact_fixture := _build_guardian_egg_purchase_fixture(
		GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"guardian-egg-exact"
	)
	var exact_economy: Object = exact_fixture.get("economy")
	var exact_registry: FakeRegistry = exact_fixture.get("registry")
	var exact_result: Dictionary = exact_economy.call(
		"_execute_shop_purchase",
		str(exact_fixture.get("stock_id", "")),
		"guardian-egg-exact:purchase"
	)
	_expect(
		bool(exact_result.get("accepted", false))
		and bool(exact_result.get("applied", false))
		and int(exact_economy.get_run_state_snapshot().get("gold", -1)) == 0
		and exact_registry.active_item_runtime.granted_item_names == ["lingpet_egg"],
		"1000 gold must purchase and grant exactly one guardian egg"
	)
	_report_egg_leg("boundary_999_reject_1000_accept", failures_before)


func _verify_guardian_egg_normal_offer_route() -> void:
	var failures_before := _failures.size()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var shelves := TowerAscentShopShelfBuilder.new()
	_expect(not _shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf must exclude an egg without Soul Summoning Art")
	registry.runtime_perk_state.soul_summoning_owned = true
	_expect(_shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf static fallback must include an accessible egg")
	var runtime := LingpetEggRuntime.new()
	registry.lingpet_egg_runtime = runtime
	_expect(_shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf must include the egg through the real cached runtime gate")
	registry.unlock_store.egg_unlocked = false
	_expect(not _shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf must respect the item unlock gate")
	registry.unlock_store.egg_unlocked = true
	owner.ai_mode = "junior"
	_expect(not _shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf must exclude the junior auto-present egg")
	owner.ai_mode = "champion"
	runtime.set("_state", LingpetEggRuntime.STATE_EGG)
	_expect(not _shelf_has_egg(shelves.build_candidate_shelves(registry, owner)),
		"normal shelf must exclude an already incubating egg")
	runtime.set("_state", LingpetEggRuntime.STATE_NONE)
	var builder := TowerAscentShopInventory.new()
	# Do not inject a shelf: measure real candidate filtering and seeded five-card draws.
	for floor_number: int in [1, 2, 5]:
		var found := false
		for map_seed in range(256):
			var inventory := builder.build_inventory("fb3b-normal-shop", map_seed, owner, registry, floor_number)
			var stock := _find_stock(inventory.get("stock", []), "lingpet_egg", "regular")
			if stock.is_empty():
				continue
			found = true
			_expect(int(stock.get("base_price", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE
				and int(stock.get("price", -1)) == TowerAscentTuning.shop_purchase_price_gold(
					GUARDIAN_EGG_APPROVED_GOLD_PRICE, floor_number),
				"normal egg draw must preserve the canonical base and existing floor markup")
			print("fb3b_egg_route: normal_shelf floor=%d seed=%d stock=%s base=%d price=%d" % [
				floor_number, map_seed, stock.get("stock_id"), stock.get("base_price"), stock.get("price"),
			])
			break
		_expect(found, "normal unforced shelf must actually draw an egg on floor %d" % floor_number)
	_report_egg_leg("normal_offer_route", failures_before)


func _verify_guardian_egg_cached_price_refresh() -> void:
	var failures_before := _failures.size()
	var fixture := _build_guardian_egg_purchase_fixture(GUARDIAN_EGG_APPROVED_GOLD_PRICE, "egg-cache")
	var economy: Object = fixture.get("economy")
	var inventories: Array[Dictionary] = economy.get_generated_shop_inventory()
	var old_egg := _find_stock(inventories[0].get("stock", []), "lingpet_egg", "regular")
	# Historical saved payload, not a second price authority. Keep the current schema/RNG.
	old_egg["base_price"] = 700
	old_egg["price"] = 700
	economy.set("_generated_shop_inventory", inventories)
	var action := _find_egg_action(economy.call("_build_shop_actions"))
	_expect(int(action.get("cost_gold", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"same-version cached egg stock must reprice before display without rerolling")
	var purchase: Dictionary = economy.call("_execute_shop_purchase", fixture.get("stock_id"), "egg-cache-buy")
	_expect(bool(purchase.get("accepted", false))
		and int(purchase.get("purchase", {}).get("price", -1)) == GUARDIAN_EGG_APPROVED_GOLD_PRICE,
		"same-version cached egg stock must reprice before debit")
	_report_egg_leg("cached_price_refresh", failures_before)


func _shelf_has_egg(shelves: Dictionary) -> bool:
	for item: Dictionary in shelves.get("regular", []):
		if str(item.get("name", "")) == "lingpet_egg":
			return true
	return false


func _find_egg_action(actions: Array) -> Dictionary:
	for action: Dictionary in actions:
		if str(action.get("payload", {}).get("choice", {}).get("id", "")) == "lingpet_egg":
			return action
	return {}


func _report_egg_leg(leg: String, failures_before: int) -> void:
	print("fb3b_egg_seal: %s %s" % [leg, "PASS" if failures_before == _failures.size() else "FAIL"])


func _verify_all_twenty_seven_prices_reach_generated_stock() -> void:
	_expect(EXPECTED_ACTIVE_ITEM_PRICES.size() == 27, "approved active-item price table must contain exactly 27 entries")
	var approved_ids: Array[String] = []
	for item_name_value in EXPECTED_ACTIVE_ITEM_PRICES.keys():
		approved_ids.append(str(item_name_value))
	approved_ids.sort()
	var field_spawn_ids: Array[String] = []
	for item_name_value in ActiveItemCatalog.FIELD_SPAWN_ORDER:
		field_spawn_ids.append(str(item_name_value))
	field_spawn_ids.sort()
	_expect(
		field_spawn_ids == approved_ids,
		"the complete field-active catalog and approved 27-entry price table must have identical ids"
	)
	_expect(
		TowerAscentTuning.SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID == EXPECTED_ACTIVE_ITEM_PRICES,
		"production tuning data must match the approved 27-entry table with no missing or extra ids"
	)
	var catalog := ActiveItemCatalog.new()
	var registry := FakeRegistry.new()
	var owner := FakeOwner.new()
	for item_name_value in EXPECTED_ACTIVE_ITEM_PRICES.keys():
		var item_name := str(item_name_value)
		var item_data: Dictionary = catalog.build_item_by_name(item_name)
		_expect(not item_data.is_empty(), "approved shop id must resolve through the active catalog: %s" % item_name)
		_expect(
			str(item_data.get("display_name", "")) == str(EXPECTED_DISPLAY_NAMES_BY_ID[item_name]),
			"approved Korean display name must map to %s through the active catalog" % item_name
		)
		var inventory_builder := TowerAscentShopInventory.new()
		inventory_builder.set("_shelf_builder", SingleItemShelfBuilder.new(item_name))
		var inventory: Dictionary = inventory_builder.build_inventory(
			"price-table-%s" % item_name,
			20260830,
			owner,
			registry
		)
		_expect(bool(inventory.get("accepted", false)), "priced fixture must generate for %s" % item_name)
		var stock := _find_stock(inventory.get("stock", []), item_name, "regular")
		_expect(not stock.is_empty(), "priced fixture must place %s on a real regular stock card" % item_name)
		_expect(
			int(stock.get("price", -1)) == int(EXPECTED_ACTIVE_ITEM_PRICES[item_name]),
			"%s must cost exactly %d gold, got %d" % [
				item_name,
				int(EXPECTED_ACTIVE_ITEM_PRICES[item_name]),
				int(stock.get("price", -1)),
			]
		)


func _verify_unpriced_sale_candidate_fails_closed() -> void:
	var inventory_builder := TowerAscentShopInventory.new()
	inventory_builder.set("_shelf_builder", MissingPriceShelfBuilder.new())
	var inventory: Dictionary = inventory_builder.build_inventory(
		"missing-price",
		20260830,
		FakeOwner.new(),
		FakeRegistry.new()
	)
	_expect(not bool(inventory.get("accepted", true)), "an unpriced sale candidate must close the whole inventory")
	_expect(str(inventory.get("reason", "")) == "missing_active_item_price", "unpriced candidate rejection must publish its stable reason")
	_expect(
		(inventory.get("missing_item_names", []) as Array) == ["unpriced_probe"],
		"fail-closed result must report the complete deterministic missing-id list"
	)
	_expect((inventory.get("stock", []) as Array).is_empty(), "fail-closed inventory must expose zero stock")


func _verify_unpriced_capsule_candidate_fails_closed() -> void:
	var inventory_builder := TowerAscentShopInventory.new()
	inventory_builder.set("_shelf_builder", SingleItemShelfBuilder.new("gauge_charge"))
	inventory_builder.set("_catalog", MissingPriceCapsuleCatalog.new())
	var inventory: Dictionary = inventory_builder.build_inventory(
		"missing-capsule-price",
		20260830,
		FakeOwner.new(),
		FakeRegistry.new()
	)
	_expect(not bool(inventory.get("accepted", true)), "an unpriced capsule candidate must close the whole inventory")
	_expect(str(inventory.get("reason", "")) == "missing_active_item_price", "an unpriced capsule must publish the common fail-closed reason")
	_expect(
		(inventory.get("missing_item_names", []) as Array) == ["unpriced_capsule_probe"],
		"capsule membership validation must report its deterministic missing id"
	)
	_expect((inventory.get("stock", []) as Array).is_empty(), "an unpriced capsule candidate must expose zero stock")


func _verify_supply_only_capsule_candidate_is_filtered() -> void:
	var inventory_builder := TowerAscentShopInventory.new()
	inventory_builder.set("_catalog", SupplyOnlyCapsuleCatalog.new())
	var capsule_candidates: Array = inventory_builder.call(
		"_build_capsule_candidates",
		FakeOwner.new(),
		FakeRegistry.new()
	)
	var candidate_ids: Array[String] = []
	for candidate_value in capsule_candidates:
		if candidate_value is Dictionary:
			candidate_ids.append(str((candidate_value as Dictionary).get("name", "")))
	_expect(
		not candidate_ids.has("supply_only_capsule_probe"),
		"the concealed shop capsule pool must honor supply_drop_only before its roll"
	)


func _verify_mystic_dice_debits_five_hundred_gold_on_real_transaction_owner() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var inventory_builder := TowerAscentShopInventory.new()
	inventory_builder.set("_shelf_builder", SingleItemShelfBuilder.new("mystic_dice"))
	var inventory: Dictionary = inventory_builder.build_inventory(
		"mystic-price-shop",
		20260830,
		owner,
		registry
	)
	var mystic_stock := _find_stock(inventory.get("stock", []), "mystic_dice", "regular")
	_expect(int(mystic_stock.get("price", -1)) == 500, "mystic dice production stock must carry the approved 500-gold price")
	if mystic_stock.is_empty():
		return

	var economy := TowerAscentFlowEconomyProgress.new()
	economy.set("_active_owner", owner)
	economy.set("_active_registry", registry)
	economy.set("_current_node_id", "mystic-price-shop")
	economy.set("_node_modal_kind", "shop")
	_expect(economy.ensure_run_started(owner, {
		"run_id": "mystic-price-transaction",
		"run_state": {"gold": 1000, "chance_gems": 0},
	}), "mystic dice transaction fixture must start a real Tower run state")
	var restored_inventory := inventory.duplicate(true)
	restored_inventory["inventory_version"] = "tower_shop_inventory_v3"
	var restored_mystic_stock := _find_stock(
		restored_inventory.get("stock", []),
		"mystic_dice",
		"regular"
	)
	restored_mystic_stock["price"] = 60
	_expect(
		int(restored_mystic_stock.get("price", -1)) == 60,
		"the restore fixture must begin with the legacy 60-gold mystic price"
	)
	var restored_inventories: Array[Dictionary] = [restored_inventory]
	economy.set("_generated_shop_inventory", restored_inventories)
	var result: Dictionary = economy.call(
		"_execute_shop_purchase",
		str(mystic_stock.get("stock_id", "")),
		"mystic-price-transaction:purchase"
	)
	_expect(
		bool(result.get("accepted", false)) and bool(result.get("applied", false)),
		"mystic dice purchase must commit through the real shop transaction owner"
	)
	_expect(
		int(economy.get_run_state_snapshot().get("gold", -1)) == 500,
		"mystic dice purchase must debit exactly 500 gold from the 1000-gold run balance, got balance=%s source=%s restored=%s inventories=%s result=%s" % [
			economy.get_run_state_snapshot(),
			mystic_stock,
			restored_mystic_stock,
			economy.get_generated_shop_inventory(),
			result,
		]
	)
	_expect(
		registry.active_item_runtime.granted_item_names.size() == 1
		and registry.active_item_runtime.granted_item_names[0] == "mystic_dice"
		and owner.active_item_slots.size() == 1,
		"restored mystic dice transaction must reprice 60 to 500 and grant exactly one slot entry: grants=%s slots=%s" % [
			registry.active_item_runtime.granted_item_names,
			owner.active_item_slots,
		]
	)


func _verify_restored_unpriced_stock_closes_before_purchase() -> void:
	for stock_kind in ["regular", "capsule"]:
		var owner := FakeOwner.new()
		var registry := FakeRegistry.new()
		var economy := TowerAscentFlowEconomyProgress.new()
		var item_name := "unpriced_%s_probe" % stock_kind
		var node_id := "restored-unpriced-%s-shop" % stock_kind
		var stock_id := "unpriced_%s_1" % stock_kind
		economy.set("_active_owner", owner)
		economy.set("_active_registry", registry)
		economy.set("_current_node_id", node_id)
		economy.set("_node_modal_kind", "shop")
		_expect(economy.ensure_run_started(owner, {
			"run_id": "restored-unpriced-%s-transaction" % stock_kind,
			"run_state": {"gold": 1000, "chance_gems": 0},
		}), "restored unpriced %s fixture must start a real Tower run state" % stock_kind)
		var restored_inventories: Array[Dictionary] = [{
			"accepted": true,
			"inventory_version": "tower_shop_inventory_v3",
			"node_id": node_id,
			"stock": [{
				"stock_id": stock_id,
				"kind": stock_kind,
				"item_name": item_name,
				"display_name": "unpriced restore probe",
				"price": 1,
				"sold": false,
			}],
		}]
		economy.set("_generated_shop_inventory", restored_inventories)
		var result: Dictionary = economy.call(
			"_execute_shop_purchase",
			stock_id,
			"restored-unpriced-%s-transaction:purchase" % stock_kind
		)
		_expect(not bool(result.get("accepted", true)), "restored unpriced %s stock must close before its sale attempt" % stock_kind)
		_expect(str(result.get("reason", "")) == "missing_active_item_price", "restored unpriced %s stock must preserve the fail-closed reason" % stock_kind)
		_expect(
			(result.get("missing_item_names", []) as Array) == [item_name],
			"restored unpriced %s stock must report its missing id" % stock_kind
		)
		_expect(int(economy.get_run_state_snapshot().get("gold", -1)) == 1000, "closed restored %s stock must debit zero gold" % stock_kind)
		_expect(
			registry.active_item_runtime.granted_item_names.is_empty()
			and owner.active_item_slots.is_empty(),
			"closed restored %s stock must grant no active item" % stock_kind
		)
		var closed_inventories := economy.get_generated_shop_inventory()
		var closed_inventory: Dictionary = (
			closed_inventories[0]
			if closed_inventories.size() == 1
			else {}
		)
		_expect(
			not bool(closed_inventory.get("accepted", true))
			and str(closed_inventory.get("reason", "")) == "missing_active_item_price"
			and (closed_inventory.get("missing_item_names", []) as Array) == [item_name]
			and (closed_inventory.get("stock", []) as Array).is_empty(),
			"closed restored %s inventory must persist its stable reason, missing id, and zero stock" % stock_kind
		)


func _build_guardian_egg_inventory(node_id: String) -> Dictionary:
	var inventory_builder := TowerAscentShopInventory.new()
	inventory_builder.set("_shelf_builder", SingleItemShelfBuilder.new("lingpet_egg"))
	return inventory_builder.build_inventory(
		node_id,
		20260905,
		FakeOwner.new(),
		FakeRegistry.new()
	)


func _build_guardian_egg_purchase_fixture(starting_gold: int, node_id: String) -> Dictionary:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var economy := TowerAscentFlowEconomyProgress.new()
	economy.set("_active_owner", owner)
	economy.set("_active_registry", registry)
	economy.set("_current_node_id", node_id)
	economy.set("_node_modal_kind", "shop")
	_expect(economy.ensure_run_started(owner, {
		"run_id": "%s-run" % node_id,
		"run_state": {"gold": starting_gold, "chance_gems": 0},
	}), "%s fixture must start a real Tower run state" % node_id)
	var inventory := _build_guardian_egg_inventory(node_id)
	var egg_stock := _find_stock(inventory.get("stock", []), "lingpet_egg", "regular")
	var inventories: Array[Dictionary] = [inventory]
	economy.set("_generated_shop_inventory", inventories)
	return {
		"economy": economy,
		"owner": owner,
		"registry": registry,
		"stock_id": str(egg_stock.get("stock_id", "")),
	}


func _find_stock(stock_values: Variant, item_name: String, kind: String) -> Dictionary:
	if not (stock_values is Array):
		return {}
	for stock_value in stock_values as Array:
		if not (stock_value is Dictionary):
			continue
		var stock := stock_value as Dictionary
		if str(stock.get("item_name", "")) == item_name and str(stock.get("kind", "")) == kind:
			return stock
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
