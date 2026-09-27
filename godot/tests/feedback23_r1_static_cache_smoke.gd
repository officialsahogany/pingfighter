extends SceneTree

const Generator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const Audition := preload("res://scripts/tower_ascent/tower_audition_build_config.gd")
const TextCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const Fixture := preload("res://tests/tower_ascent_vertical_slice_smoke.gd")
# 91f719e5e's synchronous algorithm still matches all 12 cache cases with the
# landed roster (f9255d5bc7, 2a5d475cc0, 5a5e7a39e5) and 3788b89d0d NPC label.
const REFERENCE_HASHES := [
	"de8c40ca78ccacd60c1f19b512e67d467cfdd185ed94cc6afcfe765ed7e2869f",
	"4b716904755084b331ce0f1039c78ff6f1012ae89aa4577f948732115d52b660",
	"a2a0bf7414a063893d8f44b4adb1915ec91e8f3ff9e9f0edfe61902fe23fa932",
	"71ff46ad7fedbe09c29602e3d5412436209d17cec53222333e23d801850fdff1",
	"3713fbd92beece6cd13a347fbba5fd66cb2c459725c1083e8a37db8ebd8de0df",
	"387d2437610526bb3c70d3fa6f44158b29e2ef0da9c98044f9254824796a76f2",
]
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var previous_ember_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	var generator := Generator.new()
	var reference_index := 0
	var cases := 0
	for audition in [false, true]:
		Audition.debug_set_enabled(audition)
		for map_seed in [59001, 83521, 13579]:
			for skipped: Array in [[], ["dalji"]]:
				seed(89271)
				var expected_random := randi()
				seed(89271)
				var steps := 1
				while not generator.prewarm_tower_step(map_seed, skipped) and steps < 20:
					steps += 1
				_expect(steps == 7, "cooperative graph requires seven bounded owner stages")
				var graph := generator.generate_tower(map_seed, skipped)
				_expect(randi() == expected_random, "presentation generation preserves global RNG")
				_expect(_hash(graph) == REFERENCE_HASHES[reference_index], "91f719e5e graph parity %d" % cases)
				var builds := int(generator.get_tower_generation_receipt().build_count)
				graph.phases.clear()
				var repeated := generator.generate_tower(map_seed, skipped)
				_expect(_hash(repeated) == REFERENCE_HASHES[reference_index], "mutable consumer cannot poison blueprint")
				_expect(int(generator.get_tower_generation_receipt().build_count) == builds, "same graph key never rebuilds")
				cases += 1
			reference_index += 1
	Audition.debug_clear_enabled_override()
	_test_text_cache()
	_test_loading_geometry()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_test_ember_blueprint()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember_flag)
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("feedback23_r1_static_cache_smoke: ok graph_cases=", cases, " cache_hits=12 rng=12 mutation_isolation=12 font_invalidation=ok")
	quit(0)

func _hash(graph: Dictionary) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(graph))
	return context.finish().hex_encode()

func _test_ember_blueprint() -> void:
	var generator := Generator.new()
	var map_seed := 59001
	for flag in ["1", "0", "1"]:
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", flag)
		_expect(not generator.is_tower_generation_cached(map_seed), "ember flag change invalidates same-seed blueprint")
		for step in range(6):
			_expect(not generator.prewarm_tower_step(map_seed), "ember blueprint remains unpublished before final stage")
			_expect(not generator.is_tower_generation_cached(map_seed), "partial blueprint never enters ready cache")
		_expect(generator.prewarm_tower_step(map_seed), "ember assignment completes in seventh R1 stage")
		var graph := generator.generate_tower(map_seed)
		var expected := _hash(graph)
		var count := 0
		for phase in graph.get("phases", []):
			for node in phase.get("nodes", []):
				if str(node.get("kind", "")) not in ["boss", "combat"]:
					continue
				_expect(node.has("boss_ember") == (flag == "1"), "ember node fields follow blueprint flag")
				if flag == "1":
					var limits := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd").ember_range_for_node(node)
					_expect(int(node.boss_ember) >= limits.x and int(node.boss_ember) <= limits.y, "cached life uses post-split gameplay floor")
					node.boss_ember = 99
				count += 1
		var builds := int(generator.get_tower_generation_receipt().build_count)
		_expect(count > 0 and _hash(generator.generate_tower(map_seed)) == expected, "ember consumer mutation cannot poison seeded blueprint")
		_expect(int(generator.get_tower_generation_receipt().build_count) == builds, "ember cache delivery never regenerates")
		_expect(_hash(Generator.new().generate_tower(map_seed)) == expected, "ember blueprint is deterministic across generators")
	print("EMBER_BLUEPRINT seven_stages=1 flag_roundtrip=on_off_on immutable=1 seeded_once=1")


func _test_text_cache() -> void:
	var cache := TextCache.new()
	var font: Font = ThemeDB.fallback_font
	var alternate := FontVariation.new()
	alternate.base_font = font
	for text in ["제 2층", "Choose an existing technique", "Название приема", "新しい技を選択"]:
		for width in [91.25, 188.0, 300.0]:
			var expected := 24
			while expected > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, expected).x > width:
				expected -= 1
			_expect(cache.fit_size(font, text, 24, width, INF, 9) == expected, "native fitting parity")
			var layout := cache.two_line_layout(font, text, 24, width, true)
			cache.measure(alternate, text, 24)
			var before := cache.get_status()
			_expect(cache.two_line_layout(font, text, 24, width, true) == layout, "alternating-font layout retained")
			_expect(cache.get_status() == before, "warm text hit has no new measurements or layout")
	var before_change := int(cache.get_status().measurement_count)
	alternate.emit_changed()
	cache.measure(font, "제 2층", 24)
	_expect(int(cache.get_status().measurement_count) == before_change + 1, "Font.changed invalidates cached metrics")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _test_loading_geometry() -> void:
	var flow := FlowOwner.new()
	var owner := Fixture.FakeOwner.new()
	var context := {"current_stage": 4, "map_seed": 59001}
	var steps := 1
	while not flow.prepare_new_run_map_step(owner, context) and steps < 512:
		steps += 1
	_expect(steps > 7 and steps < 512 and flow.has_pending_new_run_map(), "C production preparation yields graph and asset jobs")
	var synchronous := Renderer.new(false)
	var cooperative := Renderer.new(false)
	for size in [Vector2(760, 750), Vector2(2020, 1246), Vector2(3840, 2160)]:
		var viewport := Rect2(Vector2.ZERO, size)
		var expected: Dictionary = synchronous.build_fullscreen_map_model(flow, viewport)
		var actual: Dictionary = {}
		var geometry_steps := 0
		while actual.is_empty() and geometry_steps < 512:
			actual = cooperative.build_fullscreen_map_model(flow, viewport, true)
			geometry_steps += 1
		_expect(geometry_steps > 2 and geometry_steps < 512, "geometry yields between curves, dots and brush batches")
		_expect(actual == expected, "cooperative geometry and camera equal synchronous production model at %s" % size)
		var before: Dictionary = cooperative.get_render_cache_debug_state()
		cooperative.build_fullscreen_map_model(flow, viewport)
		_expect(cooperative.get_render_cache_debug_state() == before, "first draw reuses loading geometry")
		flow.set("_map_render_revision", int(flow.get("_map_render_revision")) + 1)
		var refreshed: Dictionary = cooperative.build_fullscreen_map_model(flow, viewport)
		_expect(refreshed == actual, "revision-only refresh preserves all geometry and camera values")
		var after: Dictionary = cooperative.get_render_cache_debug_state()
		_expect(after.route_geometry_build_count == before.route_geometry_build_count and after.route_geometry_hit_count == before.route_geometry_hit_count + 1, "revision-only refresh reuses pure route geometry")
	flow.call("_reset_runtime_state")
	_expect(flow.get_map_scroll_asset_debug_state().get("entry_count", 0) == 0, "full reset releases map asset catalog")
	print("feedback23_r1_static_cache_smoke: loading_steps=", steps, " geometry_parity_resolutions=3")
