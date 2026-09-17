extends SceneTree

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const ActiveItemPickupFeedback := preload("res://scripts/items/active_item_pickup_feedback.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const EXPECTED_DISPLAY_NAMES := {
	"gauge_charge": "탕약",
	"life_elixir": "오색약수",
	"ammo_box": "탄약상자",
	"doping_potion": "도핑주사기",
	"vitamin_pill": "경신단",
	"aipill": "신령환",
	"pandora_box": "도깨비 보따리",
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
	"boomerang": "부메랑",
	"banana": "바나나",
	"soap": "비누",
	"spider_mine": "귀주뢰",
	"elixir_of_mastery": "대성영단",
	"milk_bottle": "우유병",
	"cheddar_cheese": "체다치즈",
	"camembert_cheese": "까망베르치즈",
	"emmental_cheese": "에멘탈치즈",
}

var _failures: Array[String] = []
var _language_settings_snapshot: Dictionary = {}


func _init() -> void:
	_language_settings_snapshot = _snapshot_settings_file(LanguageSettings.SETTINGS_PATH)
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)
	_verify_catalog_display_names()
	_verify_geosindan_icon_contract()
	_verify_geumgang_barrier_icon_contract()
	_verify_daeseong_yeongdan_icon_contract()
	_verify_catalog_descriptions()
	_verify_pickup_fallback_names()
	_verify_english_catalog_display_names()
	_verify_chinese_catalog_display_names()
	_verify_japanese_catalog_display_names()
	_verify_spanish_catalog_display_names()
	_verify_portuguese_brazil_catalog_display_names()
	_verify_russian_catalog_display_names()
	_verify_duplicate_active_item_descriptions()
	_restore_language_settings_snapshot()

	if _failures.is_empty():
		print("active_item_catalog_korean_names_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_catalog_display_names() -> void:
	var catalog := ActiveItemCatalog.new()
	for item_name in EXPECTED_DISPLAY_NAMES.keys():
		var expected_name: String = str(EXPECTED_DISPLAY_NAMES[item_name])
		var item_data: Dictionary = catalog.build_item_by_name(str(item_name))
		_expect(not item_data.is_empty(), "%s should build from the active item catalog" % item_name)
		_expect(str(item_data.get("display_name", "")) == expected_name, "%s should use Korean display text" % item_name)
		_expect(catalog.get_display_name(str(item_name)) == expected_name, "%s get_display_name should use Korean display text" % item_name)


func _verify_geosindan_icon_contract() -> void:
	const EXPECTED_ICON_PATH := "res://assets/sprites/items/long_boost_icon_hq_v1.png"
	_expect(ActiveItemCatalog.LONG_BOOST_ICON_PATH == EXPECTED_ICON_PATH, "Geosindan should use its dedicated generated icon")
	var icon: Texture2D = load(EXPECTED_ICON_PATH) as Texture2D
	_expect(icon != null, "Geosindan generated icon should load")
	if icon != null:
		_expect(icon.get_size() == Vector2(256.0, 256.0), "Geosindan icon should use the 256px HQ contract")
	var overlay_source := FileAccess.get_file_as_string("res://scripts/hud/character_info_overlay_support.gd")
	_expect(
		overlay_source.find("\"long_boost\": \"res://assets/sprites/items/long_boost_icon_hq_v1.png\"") >= 0,
		"Geosindan TAB breakdown should share the generated icon path"
	)


func _verify_geumgang_barrier_icon_contract() -> void:
	const EXPECTED_ICON_PATH := "res://assets/sprites/items/holy_barrier_icon_hq_v1.png"
	_expect(ActiveItemCatalog.HOLY_BARRIER_ICON_PATH == EXPECTED_ICON_PATH, "Geumgang Barrier should use its dedicated generated icon")
	var icon: Texture2D = load(EXPECTED_ICON_PATH) as Texture2D
	_expect(icon != null, "Geumgang Barrier generated icon should load")
	if icon != null:
		_expect(icon.get_size() == Vector2(256.0, 256.0), "Geumgang Barrier icon should use the 256px HQ contract")


func _verify_daeseong_yeongdan_icon_contract() -> void:
	const EXPECTED_ICON_PATH := "res://assets/sprites/items/elixir_of_mastery_icon_hq_v1.png"
	_expect(ActiveItemCatalog.ELIXIR_OF_MASTERY_ICON_PATH == EXPECTED_ICON_PATH, "Daeseong Yeongdan should use its dedicated generated icon")
	var icon: Texture2D = load(EXPECTED_ICON_PATH) as Texture2D
	_expect(icon != null, "Daeseong Yeongdan generated icon should load")
	if icon != null:
		_expect(icon.get_size() == Vector2(256.0, 256.0), "Daeseong Yeongdan icon should use the 256px HQ contract")


func _verify_catalog_descriptions() -> void:
	var catalog := ActiveItemCatalog.new()
	var description_items: Array = EXPECTED_DISPLAY_NAMES.keys()
	for item_name in description_items:
		var item_data: Dictionary = catalog.build_item_by_name(str(item_name))
		_expect(str(item_data.get("description", "")).strip_edges() != "", "%s should expose a tooltip description" % item_name)
	_expect(
		str(catalog.build_item_by_name("regeneration_potion").get("description", "")).find("초식 쿨타임") >= 0,
		"regeneration potion description should explain cooldown recovery"
	)


func _verify_duplicate_active_item_descriptions() -> void:
	var catalog := ActiveItemCatalog.new()
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_ENGLISH)
	_expect(
		str(catalog.build_item_by_name("elixir_of_mastery").get("description", "")) == str(LanguageSettings.ACTIVE_ITEM_DESCRIPTION_EN["elixir_of_mastery"]),
		"English active catalog should use the active elixir description"
	)
	_expect(
		str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.ACTIVE_ITEM_DESCRIPTION_EN["milk_bottle"]),
		"English active catalog should use the active milk-bottle description"
	)
	_expect(str(catalog.build_item_by_name("cheddar_cheese").get("description", "")) == str(LanguageSettings.ACTIVE_ITEM_DESCRIPTION_EN["cheddar_cheese"]), "English active catalog should use the active Cheddar Cheese description")
	_expect(str(catalog.build_item_by_name("camembert_cheese").get("description", "")) == str(LanguageSettings.ACTIVE_ITEM_DESCRIPTION_EN["camembert_cheese"]), "English active catalog should use the active Camembert Cheese description")
	_expect(str(catalog.build_item_by_name("emmental_cheese").get("description", "")) == str(LanguageSettings.ACTIVE_ITEM_DESCRIPTION_EN["emmental_cheese"]), "English active catalog should use the active Emmental Cheese description")

	LanguageSettings.set_language(LanguageSettings.LANGUAGE_CHINESE)
	_expect(str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_ZH["milk_bottle"]), "Chinese active catalog should keep the localized milk-bottle description")
	_expect(str(catalog.build_item_by_name("cheddar_cheese").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_ZH["cheddar_cheese"]), "Chinese active catalog should keep the localized Cheddar Cheese description")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_JAPANESE)
	_expect(str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_JA["milk_bottle"]), "Japanese active catalog should keep the localized milk-bottle description")
	_expect(str(catalog.build_item_by_name("camembert_cheese").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_JA["camembert_cheese"]), "Japanese active catalog should keep the localized Camembert Cheese description")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_SPANISH)
	_expect(str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_ES["milk_bottle"]), "Spanish active catalog should keep the localized milk-bottle description")
	_expect(str(catalog.build_item_by_name("emmental_cheese").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_ES["emmental_cheese"]), "Spanish active catalog should keep the localized Emmental Cheese description")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL)
	_expect(str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_PT_BR["milk_bottle"]), "Brazilian Portuguese active catalog should keep the localized milk-bottle description")
	_expect(str(catalog.build_item_by_name("cheddar_cheese").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_PT_BR["cheddar_cheese"]), "Brazilian Portuguese active catalog should keep the localized Cheddar Cheese description")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_RUSSIAN)
	_expect(str(catalog.build_item_by_name("milk_bottle").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_RU["milk_bottle"]), "Russian active catalog should keep the localized milk-bottle description")
	_expect(str(catalog.build_item_by_name("emmental_cheese").get("description", "")) == str(LanguageSettings.MYTHIC_DESCRIPTION_RU["emmental_cheese"]), "Russian active catalog should keep the localized Emmental Cheese description")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_pickup_fallback_names() -> void:
	var feedback := ActiveItemPickupFeedback.new()
	for item_name in EXPECTED_DISPLAY_NAMES.keys():
		if item_name == "ammo_box" or item_name == "doping_potion":
			continue
		var expected_name: String = str(EXPECTED_DISPLAY_NAMES[item_name])
		_expect(str(feedback._get_item_display_name(str(item_name))) == expected_name, "%s pickup fallback should use Korean display text" % item_name)


func _verify_english_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_ENGLISH)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "Herbal Decoction", "English active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "Doping Injector", "English active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "Five-Color Springwater", "English active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "Five-Color Springwater", "English exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "Gunpowder Bomb", "English active item catalog should localize Pokhwatan")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "Hwangwang Bomb", "English active item catalog should localize Hwangwang Bomb")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "Pokryeol Hwatong", "English active item catalog should localize Pokryeol Hwatong")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "Gyeongsindan", "English active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "Geosindan", "English active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "Vajra Barrier", "English active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "Chukji Talisman", "English active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "Gyeongsindan", "English exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "Geosindan", "English exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "Vajra Barrier", "English exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "Chukji Talisman", "English exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "Daeseong Spirit Pill", "English active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "Daeseong Spirit Pill", "English exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "Milk Bottle", "English active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("cheddar_cheese").get("display_name", "")) == "Cheddar Cheese", "English active item catalog should localize Cheddar Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_chinese_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_CHINESE)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "汤药", "Chinese active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "兴奋剂注射器", "Chinese active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "五色药泉", "Chinese active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "五色药泉", "Chinese exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "爆火弹", "Chinese active item catalog should localize Pokhwatan")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "幻光弹", "Chinese active item catalog should localize Hwangwang Bomb")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "爆裂火筒", "Chinese active item catalog should localize Pokryeol Hwatong")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "轻身丹", "Chinese active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "巨神丹", "Chinese active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "金刚结界", "Chinese active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "缩地符", "Chinese active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "轻身丹", "Chinese exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "巨神丹", "Chinese exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "金刚结界", "Chinese exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "缩地符", "Chinese exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "大成灵丹", "Chinese active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "大成灵丹", "Chinese exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "牛奶瓶", "Chinese active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("camembert_cheese").get("display_name", "")) == "卡芒贝尔奶酪", "Chinese active item catalog should localize Camembert Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_japanese_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_JAPANESE)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "湯薬", "Japanese active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "ドーピング注射器", "Japanese active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "五色の薬水", "Japanese active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "五色の薬水", "Japanese exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "爆火弾", "Japanese active item catalog should localize Pokhwatan")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "幻光弾", "Japanese active item catalog should localize Hwangwang Bomb")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "爆裂火筒", "Japanese active item catalog should localize Pokryeol Hwatong")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "軽身丹", "Japanese active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "巨神丹", "Japanese active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "金剛結界", "Japanese active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "縮地符", "Japanese active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "軽身丹", "Japanese exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "巨神丹", "Japanese exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "金剛結界", "Japanese exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "縮地符", "Japanese exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "大成霊丹", "Japanese active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "大成霊丹", "Japanese exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "ミルクボトル", "Japanese active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("emmental_cheese").get("display_name", "")) == "エメンタールチーズ", "Japanese active item catalog should localize Emmental Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_spanish_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_SPANISH)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "Decocción herbal", "Spanish active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "Inyector estimulante", "Spanish active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "Agua medicinal de cinco colores", "Spanish active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "Agua medicinal de cinco colores", "Spanish exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "Bomba de pólvora", "Spanish active item catalog should localize Pokhwatan")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "Bomba Hwangwang", "Spanish active item catalog should localize Hwangwang Bomb")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "Hwatong explosivo", "Spanish active item catalog should localize Pokryeol Hwatong")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "Píldora Gyeongsindan", "Spanish active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "Píldora Geosindan", "Spanish active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "Barrera Vajra", "Spanish active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "Talismán Chukji", "Spanish active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "Píldora Gyeongsindan", "Spanish exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "Píldora Geosindan", "Spanish exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "Barrera Vajra", "Spanish exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "Talismán Chukji", "Spanish exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "Píldora espiritual Daeseong", "Spanish active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "Píldora espiritual Daeseong", "Spanish exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "Botella de leche", "Spanish active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("cheddar_cheese").get("display_name", "")) == "Queso cheddar", "Spanish active item catalog should localize Cheddar Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_portuguese_brazil_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "Decocção Herbal", "Brazilian Portuguese active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "Injetor Estimulante", "Brazilian Portuguese active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "Água Medicinal das Cinco Cores", "Brazilian Portuguese active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "Água Medicinal das Cinco Cores", "Brazilian Portuguese exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "Bomba de pólvora", "Brazilian Portuguese active item catalog should localize Pokhwatan")
	_expect(LanguageSettings.translate_text("폭화탄") == "Bomba de pólvora", "Brazilian Portuguese exact-text lane should localize Pokhwatan feedback")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "Bomba Hwangwang", "Brazilian Portuguese active item catalog should localize Hwangwang Bomb")
	_expect(LanguageSettings.translate_text("환광탄") == "Bomba Hwangwang", "Brazilian Portuguese exact-text lane should localize Hwangwang Bomb feedback")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "Hwatong Explosivo", "Brazilian Portuguese active item catalog should localize Pokryeol Hwatong")
	_expect(LanguageSettings.translate_text("폭렬화통") == "Hwatong Explosivo", "Brazilian Portuguese exact-text lane should localize Pokryeol Hwatong feedback")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "Pílula Gyeongsindan", "Brazilian Portuguese active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "Pílula Geosindan", "Brazilian Portuguese active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "Barreira Vajra", "Brazilian Portuguese active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "Talismã Chukji", "Brazilian Portuguese active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "Pílula Gyeongsindan", "Brazilian Portuguese exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "Pílula Geosindan", "Brazilian Portuguese exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "Barreira Vajra", "Brazilian Portuguese exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "Talismã Chukji", "Brazilian Portuguese exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "Pílula Espiritual Daeseong", "Brazilian Portuguese active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "Pílula Espiritual Daeseong", "Brazilian Portuguese exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "Garrafa de leite", "Brazilian Portuguese active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("camembert_cheese").get("display_name", "")) == "Queijo Camembert", "Brazilian Portuguese active item catalog should localize Camembert Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_russian_catalog_display_names() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_RUSSIAN)
	var catalog := ActiveItemCatalog.new()
	_expect(str(catalog.build_item_by_name("gauge_charge").get("display_name", "")) == "Травяной отвар", "Russian active item catalog should localize Tangyak")
	_expect(str(catalog.build_item_by_name("doping_potion").get("display_name", "")) == "Стимулятор", "Russian active item catalog should retain Doping Injector")
	_expect(str(catalog.build_item_by_name("life_elixir").get("display_name", "")) == "Пятицветная целебная вода", "Russian active item catalog should localize Osaek Yaksu")
	_expect(LanguageSettings.translate_text("오색약수") == "Пятицветная целебная вода", "Russian exact-text lane should localize Osaek Yaksu feedback")
	_expect(str(catalog.build_item_by_name("grenade").get("display_name", "")) == "Пороховая бомба", "Russian active item catalog should localize Pokhwatan")
	_expect(LanguageSettings.translate_text("폭화탄") == "Пороховая бомба", "Russian exact-text lane should localize Pokhwatan feedback")
	_expect(str(catalog.build_item_by_name("flare").get("display_name", "")) == "Бомба «Хвангван»", "Russian active item catalog should localize Hwangwang Bomb")
	_expect(LanguageSettings.translate_text("환광탄") == "Бомба «Хвангван»", "Russian exact-text lane should localize Hwangwang Bomb feedback")
	_expect(str(catalog.build_item_by_name("dynamite").get("display_name", "")) == "Хватхон «Покрёль»", "Russian active item catalog should localize Pokryeol Hwatong")
	_expect(LanguageSettings.translate_text("폭렬화통") == "Хватхон «Покрёль»", "Russian exact-text lane should localize Pokryeol Hwatong feedback")
	_expect(str(catalog.build_item_by_name("vitamin_pill").get("display_name", "")) == "Пилюля «Кёнсиндан»", "Russian active item catalog should localize Gyeongsindan through the vitamin item")
	_expect(str(catalog.build_item_by_name("long_boost").get("display_name", "")) == "Пилюля «Косиндан»", "Russian active item catalog should localize Geosindan through the long boost item")
	_expect(str(catalog.build_item_by_name("holy_barrier").get("display_name", "")) == "Барьер Ваджры", "Russian active item catalog should localize Geumgang Barrier")
	_expect(str(catalog.build_item_by_name("dash_boost").get("display_name", "")) == "Талисман сжатия земли", "Russian active item catalog should localize Chukjibu")
	_expect(LanguageSettings.translate_text("경신단") == "Пилюля «Кёнсиндан»", "Russian exact-text lane should localize Gyeongsindan feedback")
	_expect(LanguageSettings.translate_text("거신단") == "Пилюля «Косиндан»", "Russian exact-text lane should localize Geosindan feedback")
	_expect(LanguageSettings.translate_text("금강결계") == "Барьер Ваджры", "Russian exact-text lane should localize Geumgang Barrier feedback")
	_expect(LanguageSettings.translate_text("축지부") == "Талисман сжатия земли", "Russian exact-text lane should localize Chukjibu feedback")
	_expect(str(catalog.build_item_by_name("elixir_of_mastery").get("display_name", "")) == "Духовная пилюля «Тэсон»", "Russian active item catalog should localize Daeseong Yeongdan")
	_expect(LanguageSettings.translate_text("대성영단") == "Духовная пилюля «Тэсон»", "Russian exact-text lane should localize Daeseong Yeongdan feedback")
	_expect(str(catalog.build_item_by_name("milk_bottle").get("display_name", "")) == "Бутылка молока", "Russian active item catalog should localize Milk Bottle")
	_expect(str(catalog.build_item_by_name("emmental_cheese").get("display_name", "")) == "Сыр эмменталь", "Russian active item catalog should localize Emmental Cheese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _snapshot_settings_file(path: String) -> Dictionary:
	var had_original := FileAccess.file_exists(path)
	var original_bytes := PackedByteArray()
	if had_original:
		original_bytes = FileAccess.get_file_as_bytes(path)
	return {
		"had": had_original,
		"bytes": original_bytes,
	}


func _restore_language_settings_snapshot() -> void:
	if _language_settings_snapshot.is_empty():
		return
	if bool(_language_settings_snapshot.get("had", false)):
		var file := FileAccess.open(LanguageSettings.SETTINGS_PATH, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_language_settings_snapshot.get("bytes", PackedByteArray()))
			file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LanguageSettings.SETTINGS_PATH))
	LanguageSettings.reset_cache_for_tests()
	LanguageSettings.apply_saved_language()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
