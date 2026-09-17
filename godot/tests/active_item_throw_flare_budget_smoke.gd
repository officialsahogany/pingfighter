extends SceneTree

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const ActiveItemThrowFlareRenderer := preload("res://scripts/items/active_item_throw_flare_renderer.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_flare_zone_draw_budget()
	_verify_hwangwangtan_icon_identity_contract()

	if _failures.is_empty():
		print("active_item_throw_flare_budget_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_flare_zone_draw_budget() -> void:
	_expect(ActiveItemThrowFlareRenderer.FLARE_FLASH_LAYERS <= 1, "flare flash should cap bright ring layers")
	_expect(ActiveItemThrowFlareRenderer.FLARE_GLOW_LAYERS <= 1, "flare glow should cap ambient ring layers")
	var source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_flare_renderer.gd")
	var body := _function_body(source, "func draw_flare_zones")
	_expect(body.find("for i in range(FLARE_FLASH_LAYERS)") >= 0, "flare flash should use the named budget constant")
	_expect(body.find("for i in range(FLARE_GLOW_LAYERS)") >= 0, "flare glow should use the named budget constant")
	_expect(body.find("for i in range(5)") < 0, "flare flash should not regress to five bright rings")
	_expect(body.find("for i in range(3)") < 0, "flare glow should not regress to three ambient rings")
	_expect(body.find("if intensity > 0.85") >= 0, "flare cross flash should stay gated to high intensity")


func _verify_hwangwangtan_icon_identity_contract() -> void:
	_expect(
		ActiveItemThrowFlareRenderer.HWANGWANGTAN_PROJECTILE_SHEET_PATH == ActiveItemCatalog.FLARE_ICON_PATH,
		"Hwangwang Bomb projectile compatibility path should resolve to its catalog icon"
	)
	var renderer: Object = ActiveItemThrowFlareRenderer.new()
	var icon_texture: Texture2D = renderer.get_flare_icon_texture()
	var projectile_texture: Texture2D = renderer.get_flare_projectile_sheet_texture()
	_expect(icon_texture != null, "Hwangwang Bomb catalog icon should load")
	_expect(projectile_texture == icon_texture, "Hwangwang Bomb live projectile should reuse the exact catalog icon texture")
	if projectile_texture != null:
		_expect(projectile_texture.get_size() == Vector2(256.0, 256.0), "Hwangwang Bomb live projectile should keep the 256px high-quality source")
	var source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_flare_renderer.gd")
	var draw_body := _function_body(source, "func draw_flares")
	_expect(draw_body.find("get_flare_icon_texture") >= 0, "Hwangwang Bomb should draw the catalog icon while flying and armed")
	_expect(draw_body.find("get_hwangwangtan_projectile_frame") < 0, "Hwangwang Bomb should not crop the catalog icon as a legacy projectile sheet")
	_expect(source.find("hwangwangtan_projectile_sheet_imagegen_v1.png") < 0, "Hwangwang Bomb runtime should not reference its former low-resolution sheet")


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nfunc ", start + signature.length())
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
