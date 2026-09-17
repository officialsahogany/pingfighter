extends SceneTree

const FacadeTestSupport := preload("res://tests/active_item_fx_facade_test_support.gd")

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const ActiveItemHudVisuals := preload("res://scripts/hud/active_item_hud_visuals.gd")
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_runtime_prewarm_loads_item_draw_assets()

	if _failures.is_empty():
		print("active_item_runtime_prewarm_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_runtime_prewarm_loads_item_draw_assets() -> void:
	var runtime: Object = ActiveItemRuntime.new()
	var visuals: Object = ActiveItemHudVisuals.new()

	runtime.prewarm_assets(visuals)
	_expect(FacadeTestSupport.all_assets_ready(runtime.render_facade.effect_renderer), "runtime prewarm must populate all five delegated field renderer caches before draw")
	_expect(visuals.texture_cache.size() >= 7, "active item prewarm should cache installed field item icons")
	var mythic_catalog: Object = MythicItemCatalog.new()
	_expect(_has_cached_catalog_icon(visuals, mythic_catalog, "dowsing_pendulum"), "active item prewarm should cache passive field item icons")
	_expect(_has_cached_catalog_icon(visuals, mythic_catalog, "megingjord"), "active item prewarm should cache mythic field item icons")
	_expect(runtime.render_facade.field_renderer.portal_sheet_texture != null, "field prewarm should load portal sheet")
	_expect(runtime.render_facade.field_renderer.unknown_item_sheet_texture != null, "field prewarm should load unknown item sheet")
	# 투척 아이템 정체성(폭화탄/환광탄/폭렬화통): 투사체는 카탈로그 아이콘 그 자체이고 폭렬화통 폭발 스탬프도 프리웜된다.
	_expect(_is_catalog_icon(runtime.render_facade.throw_renderer.grenade_projectile_texture, ActiveItemCatalog.GRENADE_ICON_PATH), "throw prewarm should use the Pokhwatan catalog icon as its projectile")
	_expect(_is_catalog_icon(runtime.render_facade.throw_renderer.flare_projectile_sheet_texture, ActiveItemCatalog.FLARE_ICON_PATH), "throw prewarm should use the Hwangwang Bomb catalog icon as its projectile")
	_expect(_is_catalog_icon(runtime.render_facade.throw_renderer.dynamite_projectile_sheet_texture, ActiveItemCatalog.DYNAMITE_ICON_PATH), "throw prewarm should use the Pokryeol Hwatong catalog icon as its projectile")
	_expect(runtime.render_facade.throw_renderer.dynamite_blast_stamp_texture != null, "throw prewarm should load the Pokryeol Hwatong explosion stamp")
	_expect(runtime.render_facade.throw_renderer.spider_mine_crawl_sheet_texture != null, "throw prewarm should load spider mine crawl sheet")
	_expect(runtime.render_facade.throw_renderer.spider_mine_installed_idle_sheet_texture != null, "throw prewarm should load spider mine installed idle sheet")
	_expect(runtime.render_facade.throw_renderer.spider_mine_deploy_sheet_texture != null, "throw prewarm should load spider mine deploy sheet")
	_expect(_is_spider_mine_sheet(runtime.render_facade.throw_renderer.spider_mine_crawl_sheet_texture), "spider mine crawl sheet should be a 4x4 512px-cell sheet")
	_expect(_is_spider_mine_sheet(runtime.render_facade.throw_renderer.spider_mine_installed_idle_sheet_texture), "spider mine installed idle sheet should be a 4x4 512px-cell sheet")
	_expect(_is_spider_mine_sheet(runtime.render_facade.throw_renderer.spider_mine_deploy_sheet_texture), "spider mine deploy sheet should be a 4x4 512px-cell sheet")
	_expect(runtime.render_facade.effect_renderer.long_boost_icon_texture != null, "effect prewarm should load timer icons")
	_expect(runtime.render_facade.effect_renderer.brick_wall_variant_sheet_texture != null, "effect prewarm should load Brick Wall variant sheet")


func _is_spider_mine_sheet(texture: Texture2D) -> bool:
	return texture != null and texture.get_width() == 2048 and texture.get_height() == 2048


func _has_cached_catalog_icon(visuals: Object, catalog: Object, item_name: String) -> bool:
	var item_data: Dictionary = catalog.build_item_by_name(item_name)
	var path: String = str(item_data.get("icon_path", ""))
	return path != "" and visuals.texture_cache.has(path)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _is_catalog_icon(texture: Texture2D, expected_path: String) -> bool:
	return texture != null and texture.resource_path == expected_path and texture.get_size() == Vector2(256.0, 256.0)
