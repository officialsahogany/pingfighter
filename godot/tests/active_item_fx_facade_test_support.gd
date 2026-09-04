extends RefCounted

const EffectRenderer := preload("res://scripts/items/active_item_effect_renderer.gd")


class DrawSpy extends RefCounted:
	var calls := 0
	func draw(_canvas: CanvasItem, _context: Dictionary, _particles: Array = [], _shake: Vector2 = Vector2.ZERO) -> void:
		calls += 1


class FeatherSpy extends EffectRenderer:
	var feather_calls := 0
	func _draw_gyeongsinhwan_feather_particle(_canvas: CanvasItem, _particle: Dictionary, _shake: Vector2) -> void:
		feather_calls += 1


# Invoke the shipped field dispatcher. The focused seals must fail if a
# delegation disappears even when its renderer module still works alone.
static func delegation_calls(key: String) -> int:
	var facade := FeatherSpy.new()
	var spy := DrawSpy.new()
	if key != "gyeongsinhwan":
		facade.set("_%s_renderer" % key, spy)
	var canvas := Node2D.new()
	facade.draw_field_effects(canvas, [], [], [], {}, {}, [], {}, [], {}, {}, {"particles": [{"alpha": 1.0}]}, {}, {}, [])
	canvas.free()
	return facade.feather_calls if key == "gyeongsinhwan" else spy.calls


# Read fields directly: a lazy getter here could hide a missing prewarm call.
static func field_asset_snapshot(facade: Object) -> Dictionary:
	return {
		"chukjibu": facade._chukjibu_renderer.ground_seal_texture != null,
		"yosul_pocket_watch": facade._yosul_pocket_watch_renderer._icon_texture != null,
		"heupinjin": facade._heupinjin_renderer._icon_texture != null,
		"geumgang_barrier": facade._geumgang_barrier_renderer.seal_texture != null,
		"campfire": facade._campfire_renderer.campfire_texture != null,
	}


static func all_assets_ready(facade: Object) -> bool:
	return not field_asset_snapshot(facade).values().has(false)
