extends RefCounted

const Catalog := preload("res://scripts/items/active_item_catalog.gd")
const FieldPool := preload("res://scripts/items/active_item_field_spawn_pool.gd")
const Pandora := preload("res://scripts/items/pandora_legacy_pool_builder.gd")
const Gacha := preload("res://scripts/plaza/plaza_gacha_transactions.gd")
const DebugMenu := preload("res://scripts/items/active_item_debug_spawn_menu.gd")
const Runtime := preload("res://scripts/items/active_item_runtime.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")
const Shop := preload("res://scripts/tower_ascent/tower_ascent_shop_inventory.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

class Owner:
	extends Node
	var active_item_slots: Array = []
	func request_battle_redraw() -> void:
		pass


static func verify() -> Array[String]:
	var failures: Array[String] = []
	if not Catalog.new().build_item_by_name("mystic_dice").is_empty():
		failures.append("A6 catalog must deny retired dice")
	if "mystic_dice" not in Catalog.CATALOG_ORDER:
		failures.append("A6 catalog compatibility order remains")
	if "mystic_dice" in DebugMenu.DEBUG_ENTRY_ORDER or "mystic_dice" in Gacha.new()._get_gacha_item_names():
		failures.append("A6 debug and gacha acquisition retired")
	for pool in [FieldPool.new().build_spawn_candidates(), Pandora.new().build_active_pool()]:
		for item in pool:
			if str(item.get("name", "")) == "mystic_dice":
				failures.append("A6 field/Pandora pool must not grant dice")
	if Tuning.get_shop_active_item_gold_price("mystic_dice") >= 0:
		failures.append("A6 no shop price")
	var stock := {"accepted": true, "stock": [
		{"kind": "regular", "item_name": "mystic_dice", "price": 500},
		{"kind": "capsule", "item_name": "mystic_dice", "price": 60},
		{"kind": "regular", "item_name": "banana", "price": 100}]}
	var result := Shop.new().normalize_existing_inventory_prices(stock)
	if not bool(result.get("accepted", false)) or stock.stock.is_empty() or stock.stock[0].item_name != "banana":
		failures.append("A6 saved regular/capsule dice removed without blocking other stock")
	for item in stock.stock:
		if str(item.get("item_name", "")) == "mystic_dice":
			failures.append("A6 no retired item in restored stock")
	var owner := Owner.new()
	var original := {"version": 1, "active_item_slots": [{"name": "banana"}, {"name": "mystic_dice"}, {"name": "soap"}],
		"selection": {"captured": false}}
	var restored := Runtime.new().restore_tower_inventory_snapshot(original, owner)
	if not bool(restored.get("restored", false)) or owner.active_item_slots != [{"name": "banana"}, {}, {"name": "soap"}]:
		failures.append("A6 saved dice leaves empty slot and preserves neighbors")
	if original.active_item_slots[1].name != "mystic_dice":
		failures.append("A6 restore must not mutate source save")
	var perks := Perks.new()
	if perks.begin_mystic_dice_active_item(owner, null) or perks.is_mystic_dice_modal_active():
		failures.append("A6 restored active item cannot open modal")
	if perks._begin_mystic_dice_modal({"is_mystic_dice": true}, null):
		failures.append("A6 legacy reward choice cannot open modal")
	owner.free()
	return failures
