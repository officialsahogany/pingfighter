extends SceneTree

const Arena := preload("res://scripts/stages/stage1/stage1_watercolor_arena.gd")
const Legacy := preload("res://tests/stage1_playfield_direct_floor_smoke.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
var failures: Array[String] = []


func _init() -> void:
	var renderer: Object = _adapt("res://scripts/stages/stage1/stage1_playfield_renderer.gd").new()
	_expect(renderer.get_floor_texture() == null, "cold floor lookup never loads")
	renderer.prewarm_runtime_assets()
	var texture: Texture2D = renderer.watercolor_arena.texture
	_expect(texture is CompressedTexture2D, "watercolor arena uses a materialized Godot import")
	_expect(texture == renderer.get_floor_texture(), "production and entry preview share the prewarmed floor")
	_expect(texture == Loader.get_cached_texture(Arena.PATH), "prewarm uses the resource owner cache")
	if texture == null:
		_finish()
		return
	_expect(texture.get_width() <= 2048 and texture.get_height() <= 2048, "background import has a bounded source size")
	var context := {"width": 1334.0, "height": 750.0, "game_offset": Vector2(0, 50), "render_scale": 1.0}
	var canvas := Legacy.Recorder.new()
	var cache_before: Dictionary = renderer.floor_texture_cache.get_snapshot()
	renderer.draw(canvas, context, Vector2.ZERO)
	_expect(_texture_count(canvas, texture) == 3, "wide arena draws one source plus two vertical edge bands")
	_verify_floor_modulate(canvas, texture)
	_expect(canvas.calls[0].rect == Rect2(0, 0, 1334, 750), "entire image fills the existing playing field")
	_expect(canvas.calls[1].rect == Rect2(0, -50, 1334, -50) and canvas.calls[2].rect == Rect2(0, 750, 1334, -50), "letterbox keeps mirrored vertical-edge contract")
	_verify_marks(canvas)
	_expect(renderer.floor_texture_cache.get_snapshot() == cache_before, "painted draw never builds a floor cache")
	var cold_blue := 0
	for call: Dictionary in canvas.calls:
		if call.kind == "circle" and call.color.b > call.color.r * 1.4:
			cold_blue += 1
	_expect(cold_blue == 0, "painted courtyard excludes the decorative electric grid particles")
	var no_band := Legacy.Recorder.new()
	renderer.draw(no_band, {"width": 1334.0, "height": 750.0}, Vector2.ZERO)
	_expect(_texture_count(no_band, texture) == 1, "no unnecessary band when the viewport has none")
	var event_floor := Legacy.Recorder.new()
	renderer._draw_floor(event_floor, {"sanjeok_map_active": true}, 1334.0, 750.0)
	_expect(_texture_count(event_floor, texture) == 0, "Sanjeok event floor never receives the Stage 1 watercolor")
	# Missing art must use the already-prewarmed floor, without loading in draw.
	renderer.watercolor_arena.texture = null
	Loader.evict_cached_texture(Arena.PATH)
	var fallback := Legacy.Recorder.new()
	renderer.draw(fallback, context, Vector2.ZERO)
	_expect(_texture_count(fallback, texture) == 0, "missing watercolor selects legacy fallback")
	_expect(Loader.get_cached_texture(Arena.PATH) == null, "missing-art draw performs no lazy resource load")
	_expect(renderer.get_floor_texture() == renderer.floor_texture_cache.peek_floor_texture(1334, 750), "missing-art preview shares the fallback")
	renderer.watercolor_arena.texture = texture
	var restored := Legacy.Recorder.new()
	renderer.draw(restored, context, Vector2.ZERO)
	_expect(_texture_count(restored, texture) == 3, "same texture restores the painted floor and both bands")
	var legacy := Legacy.Recorder.new()
	renderer.draw(legacy, {"width": 760.0, "height": 750.0}, Vector2.ZERO)
	_expect(_texture_count(legacy, texture) == 0, "legacy 760 route retains its established framing")
	var intro: Object = _adapt("res://scripts/core/stage_landing_intro.gd").new()
	var actor := Legacy.ActorStub.new()
	actor.playfield_renderer = renderer
	var registry := Legacy.IntroRegistry.new()
	registry.actor_renderer = actor
	intro.current_stage = 1
	intro.game_width = 1334.0
	var preview := Legacy.Recorder.new()
	intro._draw_playfield_snapshot(preview, Legacy.IntroOwner.new(), registry)
	_expect(_texture_count(preview, texture) == 1 and registry.instantiations == 0, "entry preview reuses the same source without creating renderers")
	_verify_floor_modulate(preview, texture)
	_verify_marks(preview)
	_finish()


func _verify_floor_modulate(canvas: RefCounted, texture: Texture2D) -> void:
	for call: Dictionary in canvas.calls:
		if call.kind in ["texture", "texture_region"] and call.texture == texture:
			_expect(call.color.is_equal_approx(Color(0.85, 0.85, 0.85, 1.0)), "floor, edge bands and entry preview share the 15 percent brightness reduction")


func _verify_marks(canvas: RefCounted) -> void:
	var lines := 0
	var rings := 0
	var dots := 0
	for call: Dictionary in canvas.calls:
		if call.get("color", Color.TRANSPARENT) != Arena.MARK_COLOR:
			continue
		if call.kind == "line":
			lines += 1
			_expect(call.from.y == 375.0 and call.to.y == 375.0, "cream line retains center y")
			_expect(call.to.x <= 579.0 or call.from.x >= 755.0, "center line stops at the preserved ring")
		elif call.kind == "arc":
			rings += 1
			_expect(call.pos == Vector2(667, 375) and call.radius == 88.0, "ring position and radius remain unchanged")
		elif call.kind == "circle":
			dots += 1
			_expect(call.pos == Vector2(667, 375) and call.radius == 4.0, "center dot remains unchanged")
	_expect(lines == 2 and rings == 1 and dots == 1, "painted floor preserves all four cream marking primitives")


func _texture_count(canvas: RefCounted, texture: Texture2D) -> int:
	var count := 0
	for call: Dictionary in canvas.calls:
		if call.kind in ["texture", "texture_region"] and call.texture == texture:
			count += 1
	return count


func _adapt(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas")
	_expect(script.reload() == OK, "production canvas adapter compiles")
	return script


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	for failure in failures:
		push_error(failure)
	print("stage1_watercolor_arena_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)
