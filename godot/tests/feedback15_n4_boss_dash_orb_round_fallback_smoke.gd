extends SceneTree

const PillarDashOrbBodyRenderer := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload(
	"res://scripts/hud/stage1_pillar_status_orb_context_builder.gd"
)

const ORB_RADIUS := 55.0
const FRAME_WIDTH := 10.0

var _failures: Array[String] = []


class FakeStaticLayerCache:
	extends RefCounted

	var texture: Texture2D
	var get_texture_calls := 0
	var request_build_calls := 0
	var draw_centered_calls := 0
	var cache_keys: Array[String] = []

	func _init() -> void:
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		texture = ImageTexture.create_from_image(image)

	func get_texture(key: String) -> Texture2D:
		get_texture_calls += 1
		cache_keys.append(key)
		return texture

	func is_pending(_key: String) -> bool:
		return false

	func request_build(_key: String, _ops: Array) -> Texture2D:
		request_build_calls += 1
		return null

	func draw_centered(_canvas: CanvasItem, _texture: Texture2D, _center: Vector2) -> void:
		draw_centered_calls += 1


func _init() -> void:
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var context: Dictionary = builder.build_boss_dash_orb_context({
		"pillar_hud_static_lod": true,
		"boss_dash_snapshot": {
			"tokens": 1,
			"max_tokens": 2,
		},
	}, null)
	_verify_live_boss_context(context)
	_verify_prewarm_materializes_the_round_procedural_frame(context)
	_verify_static_lod_prefers_the_prewarmed_one_blit(context)
	_verify_cached_and_immediate_geometry_use_analytic_circles(context)
	if _failures.is_empty():
		print("feedback15_n4_boss_dash_orb_round_fallback_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_live_boss_context(context: Dictionary) -> void:
	_expect(context.get("frame_texture", null) == null, "boss glide orb must retain the null-texture procedural fallback")
	_expect(bool(context.get("compact_fallback_frame", false)), "boss glide orb must route through the compact procedural frame")
	_expect(bool(context.get("pillar_hud_static_lod", false)), "test fixture must exercise the live static-HUD production path")


func _verify_prewarm_materializes_the_round_procedural_frame(context: Dictionary) -> void:
	var renderer := PillarStatusOrbRenderer.new()
	renderer.prewarm_caches([ORB_RADIUS])
	var body: Object = renderer.dash_renderer.body_renderer
	var cache_key: String = body._compact_frame_cache_key(
		ORB_RADIUS,
		FRAME_WIDTH,
		_get_context_color(context, "orb_metal_dark", Color(0.10, 0.06, 0.16, 1.0)),
		_get_context_color(context, "orb_metal_mid", Color(0.30, 0.20, 0.44, 1.0)),
		_get_context_color(context, "orb_metal_light", Color(0.62, 0.46, 0.78, 1.0)),
		_get_context_color(context, "orb_gem_core", Color(0.58, 0.20, 0.88, 1.0))
	)
	var cached_texture: Variant = body._static_layer_cache.get_texture(cache_key)
	_expect(cache_key.begins_with("compact_frame_round_v2|"), "round frame cache key must invalidate the old faceted bake")
	_expect(cached_texture is Texture2D, "status-orb prewarm must materialize the boss round frame before battle draw")


func _verify_static_lod_prefers_the_prewarmed_one_blit(context: Dictionary) -> void:
	var body := PillarDashOrbBodyRenderer.new()
	var fake_cache := FakeStaticLayerCache.new()
	body._static_layer_cache = fake_cache
	var canvas := Node2D.new()
	body._draw_compact_fallback_frame(
		canvas,
		Vector2(100.0, 100.0),
		ORB_RADIUS,
		FRAME_WIDTH,
		context
	)
	_expect(fake_cache.get_texture_calls == 1, "static boss HUD must query its prewarmed procedural frame")
	_expect(fake_cache.draw_centered_calls == 1, "static boss HUD must render the ready frame in one centered blit")
	_expect(fake_cache.request_build_calls == 0, "ready static HUD cache must not enqueue a hot-path rebuild")
	_expect(
		fake_cache.cache_keys.size() == 1
		and fake_cache.cache_keys[0].begins_with("compact_frame_round_v2|"),
		"static boss HUD must request only the versioned round-frame cache key"
	)
	canvas.free()


func _verify_cached_and_immediate_geometry_use_analytic_circles(context: Dictionary) -> void:
	var body := PillarDashOrbBodyRenderer.new()
	var metal_dark := _get_context_color(context, "orb_metal_dark", Color(0.10, 0.06, 0.16, 1.0))
	var metal_mid := _get_context_color(context, "orb_metal_mid", Color(0.30, 0.20, 0.44, 1.0))
	var metal_light := _get_context_color(context, "orb_metal_light", Color(0.62, 0.46, 0.78, 1.0))
	var gem_core := _get_context_color(context, "orb_gem_core", Color(0.58, 0.20, 0.88, 1.0))
	var ops: Array = body._build_compact_frame_ops(
		ORB_RADIUS,
		FRAME_WIDTH,
		metal_dark,
		metal_mid,
		metal_light,
		gem_core
	)
	_expect(
		PillarDashOrbBodyRenderer.COMPACT_FRAME_FULL_CIRCLE_LAYERS == 3,
		"budget seal must stay lockstep with the three analytic full-circle layers"
	)
	_expect(ops.size() == 16, "cached round frame must remain three circle layers, one highlight, and twelve bolt layers")
	for index in range(mini(PillarDashOrbBodyRenderer.COMPACT_FRAME_FULL_CIRCLE_LAYERS, ops.size())):
		var op: Dictionary = ops[index]
		_expect(str(op.get("kind", "")) == "circle", "cached full-circle layer %d must be analytic, not polygonal" % index)
		_expect(Vector2(op.get("center", Vector2.ONE)).is_equal_approx(Vector2.ZERO), "cached full-circle layer %d must stay concentric" % index)
	for op_value in ops:
		if not (op_value is Dictionary):
			continue
		var op: Dictionary = op_value
		if str(op.get("kind", "")) == "poly":
			var rings: Array = op.get("rings", [])
			_expect(rings.size() == 1, "compact frame must not rebuild any full ring from a faceted two-ring polygon")
	if ops.size() >= 3:
		_expect(is_equal_approx(float(ops[0].get("radius", 0.0)), 65.0), "outer analytic circle must preserve the r=65 frame extent")
		_expect(is_equal_approx(float(ops[1].get("radius", 0.0)), 60.9), "middle analytic circle must preserve the old outer-band thickness")
		_expect(is_equal_approx(float(ops[2].get("radius", 0.0)), 57.0), "inner analytic circle must preserve the old inner-band thickness")
	var immediate_ops: Array = body._build_compact_circle_ops(
		ORB_RADIUS,
		FRAME_WIDTH,
		metal_dark,
		metal_mid,
		0.86,
		0.38,
		0.68,
		0.18
	)
	_expect(
		immediate_ops.size() == PillarDashOrbBodyRenderer.COMPACT_FRAME_FULL_CIRCLE_LAYERS,
		"cache-pending static fallback must use the same bounded analytic-circle layer count"
	)
	for op_value in immediate_ops:
		var op: Dictionary = op_value
		_expect(str(op.get("kind", "")) == "circle", "cache-pending static fallback must never restore a faceted full arc")


func _get_context_color(context: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = context.get(key, fallback)
	if value is Color:
		return value
	return fallback


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
