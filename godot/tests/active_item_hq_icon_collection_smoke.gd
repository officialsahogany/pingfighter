extends SceneTree

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const MythicItemCatalogIconMetadata := preload("res://scripts/items/mythic_item_catalog_icon_metadata.gd")
const MythicItemRuntimeConstants := preload("res://scripts/items/mythic_item_runtime_constants.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const LingpetMilkProductionSkill := preload("res://scripts/lingpet/lingpet_milk_production_skill.gd")

const MANIFEST_PATH := "res://assets/sprites/items/active_item_hq_collection_manifest.json"
const EXPECTED_SIZE := Vector2i(256, 256)
const HWANGYEOK_ICON_PATHS := {
	"doping_potion": "res://assets/sprites/items/doping_potion_icon_hwangyeok_v1.png",
	"boomerang": "res://assets/sprites/items/boomerang_icon_hwangyeok_v1.png",
	"boomerang_metal": "res://assets/sprites/items/boomerang_metal_icon_hwangyeok_v1.png",
	"milk_bottle": "res://assets/sprites/items/milk_bottle_icon_hwangyeok_v1.png",
	"milk_bottle_field": "res://assets/sprites/items/milk_bottle_field_hwangyeok_v1.png",
	"cheddar_cheese": "res://assets/sprites/items/cheddar_cheese_icon_hwangyeok_v1.png",
	"camembert_cheese": "res://assets/sprites/items/camembert_cheese_icon_hwangyeok_v1.png",
	"emmental_cheese": "res://assets/sprites/items/emmental_cheese_icon_hwangyeok_v1.png",
	"stopwatch": "res://assets/sprites/items/stopwatch_icon_hwangyeok_v1.png",
	"magnet_field": "res://assets/sprites/items/magnet_field_icon_hwangyeok_v1.png",
	"dynamite": "res://assets/sprites/items/dynamite_icon_hwangyeok_v1.png",
	"molotov": "res://assets/sprites/items/molotov_icon_hwangyeok_v1.png",
}
const EXPECTED_IDS: Array[String] = [
	"gauge_charge",
	"lingpet_spirit_water",
	"lingpet_egg",
	"life_elixir",
	"ammo_box",
	"doping_potion",
	"vitamin_pill",
	"aipill",
	"pandora_box",
	"mystic_dice",
	"lucky_pouch",
	"flare",
	"tear_gas",
	"dynamite",
	"molotov",
	"stopwatch",
	"magnet_field",
	"long_boost",
	"regeneration_potion",
	"holy_barrier",
	"dash_boost",
	"wall",
	"trampoline",
	"campfire",
	"boomerang",
	"boomerang_metal",
	"banana",
	"soap",
	"spider_mine",
	"elixir_of_mastery",
	"milk_bottle",
	"cheddar_cheese",
	"camembert_cheese",
	"emmental_cheese",
]

var _failures: Array[String] = []
var _manifest: Dictionary = {}


func _init() -> void:
	_verify_manifest()
	_verify_catalog_and_assets()
	_verify_duplicate_consumers()
	_verify_retired_reverse_leg()
	_verify_inventory_boundary()

	if _failures.is_empty():
		print("active_item_hq_icon_collection_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_manifest() -> void:
	_expect(FileAccess.file_exists(MANIFEST_PATH), "HQ collection manifest should ship")
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	_expect(parsed is Dictionary, "HQ collection manifest should parse as a dictionary")
	if not (parsed is Dictionary):
		return
	_manifest = parsed
	var manifest := _manifest
	var manifest_items: Array = manifest.get("items", [])
	_expect(manifest_items.size() == EXPECTED_IDS.size(), "manifest should register every landed HQ asset exactly once")
	for item_id: String in EXPECTED_IDS:
		_expect(manifest_items.count(item_id) == 1, "manifest should list %s exactly once" % item_id)
	var production_size: Array = manifest.get("production_size", [])
	_expect(
		production_size.size() == 2
		and Vector2i(int(production_size[0]), int(production_size[1])) == EXPECTED_SIZE,
		"manifest should pin the 256px production contract"
	)
	_expect(str(manifest.get("alpha_contract", "")).contains("transparent"), "manifest should pin transparent outer corners")
	_expect(str(manifest.get("style", "")).contains("without a shared tray or border"), "manifest should pin the frameless active-item contract")
	_expect(manifest.get("hwangyeok_bitmap_d_20260925", {}) == HWANGYEOK_ICON_PATHS, "manifest should pin the twelve Hwangyeok bitmap D routes")
	var exceptions: Dictionary = manifest.get("production_size_exceptions", {})
	_expect(exceptions.size() == 1 and exceptions.has("mystic_dice"), "only the landed Fate Yut size exception should be declared")
	_expect(_production_size("mystic_dice") == Vector2i(32, 32), "manifest should preserve the landed Fate Yut 32px decision")
	var fate_yut: Dictionary = exceptions.get("mystic_dice", {})
	_expect(not str(fate_yut.get("decision_commit", "")).is_empty(), "size exception should retain its landed decision provenance")
	_expect(not str(fate_yut.get("reason", "")).is_empty(), "size exception should explain its authority")
	var non_active: Dictionary = manifest.get("non_active_assets", {})
	_expect(non_active.size() == 1 and non_active.has("lucky_pouch"), "lucky pouch should be registered as a shop asset")
	_expect(_production_size("lucky_pouch") == EXPECTED_SIZE, "shop registration should preserve the 256px source contract")
	for item_id: String in non_active:
		_expect(manifest_items.has(item_id), "%s shop asset must also be registered in items" % item_id)
		var metadata: Dictionary = non_active[item_id]
		_expect(FileAccess.file_exists(str(metadata.get("owner", ""))), "%s should identify an existing runtime owner" % item_id)
		_expect(FileAccess.file_exists(str(metadata.get("verification", ""))), "%s should identify its production wiring test" % item_id)


func _production_size(item_id: String) -> Vector2i:
	var exceptions: Dictionary = _manifest.get("production_size_exceptions", {})
	var specification: Dictionary = exceptions.get(item_id, _manifest)
	var dimensions: Array = specification.get("production_size", [])
	if dimensions.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(dimensions[0]), int(dimensions[1]))


func _verify_catalog_and_assets() -> void:
	var catalog := ActiveItemCatalog.new()
	var observed_paths: Dictionary = {}
	for item_id: String in EXPECTED_IDS:
		var expected_path: String = str(HWANGYEOK_ICON_PATHS.get(item_id, "res://assets/sprites/items/%s_icon_hq_v1.png" % item_id))
		var actual_path := expected_path
		if item_id == "lucky_pouch":
			actual_path = RuntimePerkOverlayRenderer.SHOP_LUCKY_POUCH_ICON_PATH
			_expect(catalog.build_item_by_name(item_id).is_empty(), "shop-only registration must not create an active inventory item")
		elif item_id == "mystic_dice":
			actual_path = ActiveItemCatalog.MYSTIC_DICE_ICON_PATH
			_expect(catalog.build_item_by_name(item_id).is_empty(), "retired dice keeps its icon but cannot be acquired")
		elif item_id == "boomerang_metal":
			actual_path = ActiveItemCatalog.BOOMERANG_METAL_ICON_PATH
		else:
			var item_data: Dictionary = catalog.build_item_by_name(item_id)
			_expect(not item_data.is_empty(), "%s should remain registered" % item_id)
			actual_path = str(item_data.get("icon_path", ""))
		_expect(actual_path == expected_path, "%s should route to its registered icon" % item_id)
		_expect(not observed_paths.has(actual_path), "%s should have a distinct production icon path" % item_id)
		observed_paths[actual_path] = true
		_verify_asset(actual_path, item_id)
	_expect(observed_paths.size() == EXPECTED_IDS.size(), "all 34 landed HQ assets should have distinct paths")
	var milk: Dictionary = catalog.build_item_by_name("milk_bottle")
	var field_path: String = str(HWANGYEOK_ICON_PATHS["milk_bottle_field"])
	_expect(str(milk.get("field_icon_path", "")) == field_path, "milk field icon should use the Hwangyeok route")
	_verify_asset(field_path, "milk_bottle_field")


func _verify_asset(path: String, item_id: String) -> void:
	_expect(FileAccess.file_exists(path), "%s HQ icon should exist" % item_id)
	if not FileAccess.file_exists(path):
		return
	var image := Image.new()
	var load_error := image.load(ProjectSettings.globalize_path(path))
	_expect(load_error == OK, "%s HQ icon should decode" % item_id)
	if load_error != OK:
		return
	var expected_size := _production_size(item_id)
	_expect(image.get_size() == expected_size, "%s source size %s must match manifest size %s" % [item_id, image.get_size(), expected_size])
	_expect(image.get_used_rect().has_area(), "%s HQ icon should contain visible pixels" % item_id)
	var last_pixel := image.get_size() - Vector2i.ONE
	for corner: Vector2i in [Vector2i.ZERO, Vector2i(last_pixel.x, 0), Vector2i(0, last_pixel.y), last_pixel]:
		_expect(image.get_pixelv(corner).a <= 0.001, "%s HQ icon should keep transparent outer corners" % item_id)


func _verify_inventory_boundary() -> void:
	var registered: Array = _manifest.get("items", [])
	var candidates: Dictionary = _manifest.get("unlanded_candidates", {})
	_expect(candidates.size() == 1 and candidates.has("grenade"), "grenade HQ should remain an explicitly unlanded candidate")
	var grenade: Dictionary = candidates.get("grenade", {})
	_expect(not registered.has("grenade"), "unlanded grenade HQ must not enter the production collection")
	_expect(str(grenade.get("runtime_path", "")) == ActiveItemCatalog.GRENADE_ICON_PATH, "grenade should retain its landed Pokhwatan catalog path")
	_expect(str(grenade.get("candidate_path", "")) != ActiveItemCatalog.GRENADE_ICON_PATH, "candidate art must not replace the landed grenade icon")
	var scanned := 0
	for file_name: String in DirAccess.get_files_at("res://assets/sprites/items"):
		if not file_name.ends_with("_icon_hq_v1.png"):
			continue
		scanned += 1
		var item_id := file_name.trim_suffix("_icon_hq_v1.png")
		_expect(registered.has(item_id) or candidates.has(item_id), "%s must be registered or explicitly identified as an unlanded candidate" % file_name)
	_expect(scanned >= EXPECTED_IDS.size(), "inventory scan should observe the HQ icon directory")


func _verify_duplicate_consumers() -> void:
	_expect(
		str(RuntimePerkIconRenderer.PERK_ICON_PATHS.get("mystic_dice", "")) == ActiveItemCatalog.MYSTIC_DICE_ICON_PATH,
		"mystic-dice attribution should use the HQ active-item icon"
	)
	_expect(
		str(MythicItemCatalogIconMetadata.ITEM_ICON_PATHS.get("elixir_of_mastery", "")) == ActiveItemCatalog.ELIXIR_OF_MASTERY_ICON_PATH,
		"mythic metadata should use the HQ mastery elixir icon"
	)
	_expect(MythicItemRuntimeConstants.BOOMERANG_ICON_PATH == ActiveItemCatalog.BOOMERANG_ICON_PATH, "normal boomerang consumers should share the HQ path")
	_expect(MythicItemRuntimeConstants.BOOMERANG_METAL_ICON_PATH == ActiveItemCatalog.BOOMERANG_METAL_ICON_PATH, "metal boomerang consumers should share the HQ path")
	_expect(LingpetMilkProductionSkill.SLOT_ICON_PATH == ActiveItemCatalog.MILK_BOTTLE_ICON_PATH, "milk production should use the HQ slot icon")
	_expect(LingpetMilkProductionSkill.CHEDDAR_CHEESE_ICON_PATH == ActiveItemCatalog.CHEDDAR_CHEESE_ICON_PATH, "cheddar generation should use the HQ icon")
	_expect(LingpetMilkProductionSkill.CAMEMBERT_CHEESE_ICON_PATH == ActiveItemCatalog.CAMEMBERT_CHEESE_ICON_PATH, "camembert generation should use the HQ icon")
	_expect(LingpetMilkProductionSkill.EMMENTAL_CHEESE_ICON_PATH == ActiveItemCatalog.EMMENTAL_CHEESE_ICON_PATH, "emmental generation should use the HQ icon")


func _verify_retired_reverse_leg() -> void:
	var catalog := ActiveItemCatalog.new()
	_expect(catalog.build_item_by_name("strange_vial").is_empty(), "retired strange_vial should remain unavailable")
	_expect(not EXPECTED_IDS.has("strange_vial"), "retired strange_vial should stay outside the HQ production set")
	_expect(ActiveItemCatalog.STRANGE_VIAL_ICON_PATH.ends_with("strange_vial.png"), "retired compatibility art should remain untouched")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
