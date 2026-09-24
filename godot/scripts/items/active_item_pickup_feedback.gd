extends RefCounted

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const PassiveItemQuality := preload("res://scripts/items/passive_item_quality.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const DEFAULT_ITEM_COLOR := Color(200.0 / 255.0, 200.0 / 255.0, 200.0 / 255.0)
const ACTIVE_USE_HINT_FORMAT := "%d번 키로 사용"
const ITEM_NAME_KO := {
	"aipill": "신령환",
	"banana": "바나나",
	"boomerang": "회선표",
	"dynamite": "폭렬화통",
	"flare": "환광탄",
	"tear_gas": "매운연기통",
	"gauge_charge": "탕약",
	"grenade": "폭화탄",
	"holy_barrier": "금강결계",
	"long_boost": "거신단",
	"vitamin_pill": "경신단",
	"magnet_field": "흡인진",
	"molotov": "열화병",
	"pandora_box": "도깨비 보따리",
	"regeneration_potion": "원기탕",
	"soap": "비누",
	"spider_mine": "귀주뢰",
	"stopwatch": "요술 회중시계",
	"dash_boost": "축지부",
	"wall": "토벽패",
}

var item_catalog: Object = ActiveItemCatalog.new()


func trigger_pickup_effect(field_item: Dictionary, effect_controller: Object, registry: Object) -> void:
	if effect_controller == null or not effect_controller.has_method("trigger_pickup_effect"):
		return

	var item_data: Dictionary = _get_dictionary(field_item, "item_data").duplicate(true)
	var item_name: String = str(item_data.get("name", ""))
	var display_name: String = str(item_data.get("display_name", ""))
	_apply_active_item_use_hint(field_item, item_data)
	effect_controller.trigger_pickup_effect(
		field_item,
		LanguageSettings.translate_text(display_name) if display_name != "" else _get_item_display_name(item_name),
		_get_item_color(item_data),
		registry
	)


func _get_item_display_name(item_name: String) -> String:
	return str(ITEM_NAME_KO.get(item_name, item_catalog.get_display_name(item_name))) if LanguageSettings.get_language() == LanguageSettings.LANGUAGE_KOREAN else item_catalog.get_display_name(item_name)


func _get_item_color(item_data: Dictionary) -> Color:
	if _is_passive_or_mythic_item(item_data):
		return PassiveItemQuality.get_item_quality_color(item_data, _get_color(item_data.get("color", DEFAULT_ITEM_COLOR), DEFAULT_ITEM_COLOR))
	return _get_color(item_data.get("color", DEFAULT_ITEM_COLOR), DEFAULT_ITEM_COLOR)


func _is_passive_or_mythic_item(item_data: Dictionary) -> bool:
	var item_type: String = str(item_data.get("type", "")).to_lower()
	var rarity: String = str(item_data.get("rarity", "")).to_lower()
	if item_type == "active":
		return false
	return item_type == "passive" or rarity == "passive" or item_type == "mythic" or rarity == "mythic" or item_type == "legendary" or rarity == "legendary"


func _apply_active_item_use_hint(field_item: Dictionary, item_data: Dictionary) -> void:
	field_item.erase("pickup_use_hint_text")
	if _is_passive_or_mythic_item(item_data):
		return
	var slot_index: int = _get_active_slot_index(field_item)
	if slot_index < 0:
		return
	field_item["pickup_use_hint_text"] = ACTIVE_USE_HINT_FORMAT % [slot_index + 1]


func _get_active_slot_index(field_item: Dictionary) -> int:
	var slot_index_value: Variant = field_item.get("stored_active_slot_index", -1)
	if typeof(slot_index_value) == TYPE_INT:
		return int(slot_index_value)
	if typeof(slot_index_value) == TYPE_FLOAT:
		return int(slot_index_value)
	return -1


func _get_color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	if value is Array and value.size() >= 3:
		return Color(float(value[0]) / 255.0, float(value[1]) / 255.0, float(value[2]) / 255.0, 1.0)
	return fallback


func _get_dictionary(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	if value is Dictionary:
		return value
	return {}
