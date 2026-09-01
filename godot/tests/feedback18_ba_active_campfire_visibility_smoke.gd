extends SceneTree

const ActiveItemCampfireRenderer := preload(
	"res://scripts/items/active_item_campfire_renderer.gd"
)
const ActiveItemEffectController := preload(
	"res://scripts/items/active_item_effect_controller.gd"
)
const ActiveItemEffectRenderer := preload(
	"res://scripts/items/active_item_effect_renderer.gd"
)
const ActiveItemRuntimeRenderFacade := preload(
	"res://scripts/items/active_item_runtime_render_facade.gd"
)

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(302.5, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var special_gauge := 100.0
	var special_gauge_max := 500.0


class EffectRendererSpy:
	extends RefCounted

	var campfire_draw_calls := 0
	var campfire_count := 0

	func draw_campfire_effect(
		_canvas: CanvasItem,
		context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO
	) -> void:
		campfire_draw_calls += 1
		campfire_count = (context.get("campfires", []) as Array).size()

	func draw_field_effects(
		_canvas: CanvasItem,
		_pickup_particles: Array,
		_regeneration_rings: Array,
		_regeneration_particles: Array,
		_long_boost_context: Dictionary,
		_shake_offset: Vector2
	) -> void:
		pass


func _init() -> void:
	_verify_existing_bitmap_contract()
	_verify_production_context_and_facade_route()
	if _failures.is_empty():
		print(
			"feedback18_ba_active_campfire_visibility_smoke: "
			+ "asset=approved_256 context=live facade=production route=enabled "
			+ "cleanup=empty"
		)
		print("feedback18_ba_active_campfire_visibility_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_existing_bitmap_contract() -> void:
	_expect(
		ActiveItemCampfireRenderer.CAMPFIRE_TEXTURE_PATH
		== "res://assets/sprites/items/campfire_icon_hq_v1.png",
		"BA-3 must route the installed object to the existing approved campfire bitmap"
	)
	_expect(
		FileAccess.file_exists(ActiveItemCampfireRenderer.CAMPFIRE_TEXTURE_PATH),
		"BA-3 installed campfire bitmap must exist"
	)
	var image := Image.load_from_file(ProjectSettings.globalize_path(
		ActiveItemCampfireRenderer.CAMPFIRE_TEXTURE_PATH
	))
	_expect(
		image != null
		and not image.is_empty()
		and image.get_size() == Vector2i(256, 256),
		"BA-3 installed campfire bitmap must retain the approved 256px source"
	)
	_expect(
		is_equal_approx(
			ActiveItemCampfireRenderer.CAMPFIRE_TEXTURE_BOTTOM_INSET_RATIO,
			38.0 / 256.0
		),
		"BA-3 floor anchor must retain the measured 38px transparent bottom inset"
	)


func _verify_production_context_and_facade_route() -> void:
	var controller := ActiveItemEffectController.new()
	var owner := FakeOwner.new()
	controller.activate_campfire(owner, null)
	_expect(controller.campfires.size() == 1, "BA-3 use must create one campfire")
	_expect(
		controller.has_field_effects(),
		"BA-3 live campfire must arm the production field-effect draw gate"
	)
	var draw_context: Dictionary = controller.get_field_effect_draw_context()
	var campfire_context_value: Variant = draw_context.get("campfire_context", {})
	_expect(
		campfire_context_value is Dictionary
		and ((campfire_context_value as Dictionary).get("campfires", []) as Array).size() == 1,
		"BA-3 field context must expose the live campfire to the renderer"
	)

	var real_renderer := ActiveItemEffectRenderer.new()
	_expect(
		real_renderer.has_method("draw_campfire_effect")
		and real_renderer.is_campfire_render_route_enabled(),
		"BA-3 production effect renderer must retain its campfire route; removal must RED"
	)

	var facade := ActiveItemRuntimeRenderFacade.new()
	var spy := EffectRendererSpy.new()
	facade.effect_renderer = spy
	var canvas := Node2D.new()
	facade.draw_field_items(canvas, null, null, null, controller)
	_expect(
		spy.campfire_draw_calls == 1 and spy.campfire_count == 1,
		"BA-3 production render facade must forward exactly one live campfire"
	)
	canvas.free()

	controller.reset()
	_expect(
		not controller.has_field_effects()
		and controller.get_field_effect_draw_context().get("campfire_context", {}).is_empty(),
		"BA-3 lifecycle cleanup must remove the campfire draw context"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
