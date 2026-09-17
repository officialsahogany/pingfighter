extends SceneTree

const GrenadeExplosionDrawer := preload("res://scripts/effects/grenade_explosion_drawer.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_throw_renderer_delegates_grenade_explosion()
	_verify_shared_grenade_explosion_budget()

	if _failures.is_empty():
		print("active_item_throw_explosion_budget_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_throw_renderer_delegates_grenade_explosion() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_renderer.gd")
	var grenade_source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_grenade_renderer.gd")
	var body := _function_body(grenade_source, "func draw_explosion_zones")
	_expect(source.find("_grenade_renderer.draw_explosion_zones") >= 0, "throw renderer should delegate grenade explosion zones to the grenade renderer")
	_expect(grenade_source.find("const GrenadeExplosionDrawer := preload(\"res://scripts/effects/grenade_explosion_drawer.gd\")") >= 0, "grenade renderer should preload shared grenade explosion drawer")
	_expect(body.find("GrenadeExplosionDrawer.draw_zone") >= 0, "grenade renderer should delegate grenade explosion zones to the shared drawer")
	_expect(body.find("for step in range(0, 12)") < 0, "throw renderer should not keep the old dense explosion rings inline")
	_expect(body.find("for j in range(6)") < 0, "throw renderer should not keep the old dense smoke puffs inline")
	_expect(body.find("for k in range(10)") < 0, "throw renderer should not keep the old dense sparks inline")


func _verify_shared_grenade_explosion_budget() -> void:
	_expect(GrenadeExplosionDrawer.GRENADE_EXPLOSION_FIRE_RINGS <= 5, "shared grenade explosion should cap fire rings")
	_expect(GrenadeExplosionDrawer.GRENADE_EXPLOSION_SMOKE_PUFFS <= 3, "shared grenade explosion should cap smoke puffs")
	_expect(GrenadeExplosionDrawer.GRENADE_EXPLOSION_SPARKS <= 4, "shared grenade explosion should cap sparks")
	_expect(
		GrenadeExplosionDrawer.get_texture_layer_count({"source": "grenade", "explosion_style": GrenadeExplosionDrawer.POKHWATAN_EXPLOSION_STYLE}) == 1,
		"live Pokhwatan explosions should add exactly one impact-stamp texture layer"
	)
	_expect(GrenadeExplosionDrawer.JINROE_TAN_EXPLOSION_STYLE == GrenadeExplosionDrawer.POKHWATAN_EXPLOSION_STYLE, "Pokhwatan rebrand should preserve the saved explosion-style value")
	_expect(GrenadeExplosionDrawer.are_texture_assets_ready(), "shared grenade texture readiness should include the Pokhwatan impact stamp")
	_expect(GrenadeExplosionDrawer.get_texture_layer_count({"weapon_id": "fire_support", "kind": "grenade_explosion"}) == GrenadeExplosionDrawer.FIRE_SUPPORT_TEXTURE_LAYER_COUNT, "fire-support airstrike explosions should expose their texture layer budget separately")
	_expect(GrenadeExplosionDrawer.FIRE_SUPPORT_SMOKE_PUFFS <= 10, "fire-support airstrike smoke should stay capped")
	_expect(GrenadeExplosionDrawer.FIRE_SUPPORT_SPARKS <= 16, "fire-support airstrike sparks should stay capped")
	_expect(GrenadeExplosionDrawer.FIRE_SUPPORT_DEBRIS_CHUNKS <= 14, "fire-support airstrike debris chunks should stay capped")
	_expect(GrenadeExplosionDrawer.FIRE_SUPPORT_MUSHROOM_PUFFS <= 6, "fire-support airstrike mushroom cap puffs should stay capped")
	_expect(GrenadeExplosionDrawer.FIRE_SUPPORT_EXPLOSION_DURATION_FRAMES <= 60.0, "fire-support airstrike duration should stay capped so multiple bombs do not stack draw cost forever")
	var source := FileAccess.get_file_as_string("res://scripts/effects/grenade_explosion_drawer.gd")
	_expect(source.find("draw_arc(center, shockwave_radius, 0.0, TAU, 28") >= 0, "shared grenade explosion shockwave should use the reduced point count")
	_expect(source.find("_jinroe_tan_impact_stamp_load_attempted") >= 0, "the retained impact stamp should latch failed loads outside the draw hot path")
	_expect(source.find("min(1.0, (elapsed + 1.0) / 3.0)") >= 0, "the retained impact stamp should fade in instead of popping at full alpha")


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
