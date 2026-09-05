extends SceneTree

# expect-zero-object-leaks
const Renderer := preload("res://scripts/items/active_item_throw_molotov_renderer.gd")
const Policy := preload("res://scripts/items/active_item_throw_policy.gd")
const GlowCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const GLOBAL_SEED := 0x61952026
const FLAMES := 128

var failures: Array[String] = []


class CountedRenderer:
	extends "res://scripts/items/active_item_throw_molotov_renderer.gd"
	var glow_draws := 0

	func _draw_flame_glow(canvas: CanvasItem, glow: Texture2D, center: Vector2, size_px: float, color: Color) -> void:
		glow_draws += 1
		super._draw_flame_glow(canvas, glow, center, size_px, color)


class DrawProbe:
	extends Node2D
	var renderer := CountedRenderer.new()
	var flame: Dictionary = {}
	var clone_rng := RandomNumberGenerator.new()
	var result: Dictionary = {}

	func _draw() -> void:
		if not result.is_empty():
			return
		# GDScript exposes no global RNG state getter. Compare a seeded 16-word
		# exact continuation within this synchronous draw callback (no awaits or
		# other owners between seed, production invocation and observation).
		seed(GLOBAL_SEED)
		var expected := PackedInt64Array()
		for _word in range(16):
			expected.append(randi())
		seed(GLOBAL_SEED)
		var spark_seed: int = renderer._spark_rng.seed
		var spark_before: int = renderer._spark_rng.state
		var clone_seed: int = clone_rng.seed
		var clone_before: int = clone_rng.state
		for _index in range(FLAMES):
			renderer._draw_molotov_flame(self, flame, Vector2.ZERO, 1.0)
		var actual := PackedInt64Array()
		for _word in range(16):
			actual.append(randi())
		result = {
			"spectral": flame.get("spectral_clone", false),
			"calls": FLAMES,
			"glow_draws": renderer.glow_draws,
			"sparks": renderer.glow_draws - FLAMES * 6,
			"spark_seed_unchanged": spark_seed == renderer._spark_rng.seed,
			"spark_state_advanced": spark_before != renderer._spark_rng.state,
			"global_continuation_unchanged": expected == actual,
			"clone_seed_unchanged": clone_seed == clone_rng.seed,
			"clone_state_unchanged": clone_before == clone_rng.state,
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	GlowCache.prewarm()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for spectral in [true, false]:
		var probe := DrawProbe.new()
		probe.clone_rng.seed = 992601
		probe.flame = {
			"position": Vector2(64, 64), "size": 12.0,
			"lifetime_frames": 40.0, "max_lifetime_frames": 40.0,
			"color_phase": 0.25, "spectral_clone": spectral,
		}
		if spectral:
			probe.flame[Policy.CLONE_RNG_KEY] = probe.clone_rng
		viewport.add_child(probe)
		probe.queue_redraw()
		for _frame in range(6):
			await process_frame
		var result := probe.result
		print("molotov actual draw: %s" % result)
		_expect(not result.is_empty(), "real CanvasItem draw callback must execute")
		_expect(int(result.get("sparks", 0)) > 0, "actual bright spark branch must draw at least one glow")
		_expect(bool(result.get("spark_state_advanced", false)), "production spark RNG must advance during draw")
		_expect(bool(result.get("spark_seed_unchanged", false)), "draw must not reseed its presentation RNG")
		_expect(bool(result.get("global_continuation_unchanged", false)), "actual flame draw changed the global RNG continuation")
		_expect(bool(result.get("clone_seed_unchanged", false)) and bool(result.get("clone_state_unchanged", false)), "actual flame draw changed clone authority seed/state")
		_expect(int(result.get("glow_draws", 0)) > 0, "spectral and real flame paths must both draw")
		probe.free()
	viewport.free()
	await process_frame
	if failures.is_empty():
		print("active_item_throw_molotov_draw_rng_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
