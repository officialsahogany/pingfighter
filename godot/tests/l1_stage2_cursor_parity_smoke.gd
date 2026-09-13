extends SceneTree

const Flare := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const Orb := preload("res://scripts/hud/pillar_orb_static_layer_cache.gd")
const Monkey := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const SharedHud := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const Plaza := preload("res://scripts/plaza/plaza_save_store.gd")
var failed := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# These compare bytes and gameplay-facing climb geometry with the original
	# synchronous algorithms; elapsed time belongs to the cold Vulkan harness.
	Flare.reset_for_test()
	var expected := [Flare.get_glow_texture().get_image().get_data(),
		Flare.get_burst_texture().get_image().get_data(), Flare.get_sparkle_texture().get_image().get_data()]
	Flare.reset_for_test()
	var calls := 0
	while not Flare.prewarm_step() and calls < 1000:
		calls += 1
		await process_frame
	_check(calls > 3 and calls < 1000, "flare must yield between raster and upload and terminate")
	var actual := [Flare.get_glow_texture().get_image().get_data(),
		Flare.get_burst_texture().get_image().get_data(), Flare.get_sparkle_texture().get_image().get_data()]
	_check(expected == actual, "all three flare textures must remain byte identical")
	var ops: Array = [Orb.make_circle(Vector2.ZERO, 48.0, Color(0.2, 0.3, 0.4, 0.6)),
		Orb.make_arc_band_aa(Vector2.ZERO, 45.0, 0.0, PI, 3.0, Color.WHITE)]
	var original := Orb.new()
	var original_texture := original.build_now("orb", ops)
	var sliced := Orb.new()
	calls = 0
	while not sliced.prewarm_build_step("orb", ops, 100) and calls < 1000:
		calls += 1
		await process_frame
	_check(calls > 0 and calls < 1000, "orb cursor must yield and terminate")
	_check(original_texture.get_image().get_data() == sliced.get_texture("orb").get_image().get_data(), "orb bytes must match synchronous bake")
	var monkey := Monkey.new()
	# A deterministic alpha field exercises median, holes, and previous-x
	# fallback without GPU readback or changing the accepted tree source asset.
	var tree_image := Image.create(1536, 1024, false, Image.FORMAT_RGBA8)
	tree_image.fill(Color.TRANSPARENT)
	for rect in [Monkey.TREE_LEFT_SOURCE_REGION, Monkey.TREE_RIGHT_SOURCE_REGION]:
		for y in range(int(rect.position.y), int(rect.end.y)):
			if y % 43 < 19:
				continue
			var x := int(rect.position.x) + 110 + y % 27
			tree_image.fill_rect(Rect2i(x, y, 23, 1), Color.WHITE)
	monkey.tree_source_image = tree_image
	monkey.tree_source_image_load_attempted = true
	var rng_before := [monkey.rng.state, monkey.golden_rng.state, monkey.presentation_rng.state]
	for side in ["left", "right"]:
		var rect: Rect2 = monkey._get_tree_source_rect(side)
		var old_points: Array = monkey._get_tree_source_path_points(side, rect).duplicate()
		monkey.tree_source_path_cache.erase(side)
		calls = 0
		while not monkey._tree_path_cursor_step(side, rect) and calls < 1000:
			calls += 1
			await process_frame
		_check(calls < 1000, "tree cursor must terminate")
		_check(old_points == monkey.tree_source_path_cache[side], "tree median path must match: " + side)
	_check(rng_before == [monkey.rng.state, monkey.golden_rng.state, monkey.presentation_rng.state], "prewarm must not consume any monkey RNG")
	monkey = null
	var save_path := "user://l1_gold_cursor_%d.cfg" % OS.get_process_id()
	var config := ConfigFile.new()
	config.set_value(Plaza.META_SECTION, Plaza.META_SCHEMA_VERSION_KEY, Plaza.SAVE_SCHEMA_VERSION)
	var shared := SharedHud.new()
	shared.set_plaza_gold_store_save_path_for_test(save_path)
	for gold in [37, 91]:
		config.set_value(Plaza.WALLET_SECTION, Plaza.PLAZA_GOLD_KEY, gold)
		_check(config.save(save_path) == OK, "isolated plaza fixture must save")
		shared.reset_prewarm_cache()
		_check(not shared._prewarm_plaza_gold_read_step(), "gold read must yield on admission")
		calls = 0
		while not shared._prewarm_plaza_gold_read_step() and calls < 1000:
			calls += 1
			await process_frame
		_check(calls < 1000 and shared._plaza_gold_cache_value == gold, "gold read must publish fresh disk value after completion")
	shared = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	await process_frame
	if not failed:
		print("l1_stage2_cursor_parity_smoke: ok")
	quit(1 if failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
