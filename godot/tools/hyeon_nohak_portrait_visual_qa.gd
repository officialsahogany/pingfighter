extends SceneTree

const Fixture := preload("res://tests/tower_feedback13_question_node_qa_fixture.gd")
const ExistingQa := preload("res://tools/tower_feedback13_question_node_visual_qa.gd")
const Drawer := preload("res://scripts/core/battle_scene_drawer.gd")
const PortraitArt := preload("res://scripts/tower_ascent/tower_taiji_elder_portrait_art.gd")
const EXPECTED := ["nostalgic", "wistful", "curious", "trusting", "crafty", "proposal"]
const OUTPUT := "res://.godot/codex_artifacts/hyeon_nohak_v1"
var _failures: Array[String] = []
var _captures := 0
var _controller_calls := 0
var _source_preview := false
var _source_textures: Array[Texture2D] = []

class Canvas:
	extends Control
	var flow: Object
	var registry: Object
	var drawer: Object = Drawer.new()
	var current_stage := 4
	var stage_boss_variant := ""
	var stage3_alice_mirror_active := false
	var battle_textures: Dictionary = {}
	var selected_character_type := "smasher"

	func _init(bundle: Dictionary, dimensions: Vector2i) -> void:
		flow = bundle["flow"]
		registry = ExistingQa.CaptureRegistry.new(flow)
		size = Vector2(dimensions)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("03070c"))
		drawer.draw(self, registry, {
			"width": 760.0, "height": 750.0, "pillar_width": 80.0,
			"view_size": size, "context_owner": self,
		})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_source_preview = "--source-preview" in OS.get_cmdline_user_args()
	if _source_preview:
		# QA-only: inspect layout while the owning editor has not imported yet.
		# This materializes no import cache and cannot claim shipping texture QA.
		for pose in EXPECTED + ["background"]:
			var path: String = PortraitArt.ASSET_ROOT + "hyeon_nohak_%s_imagegen_v1.png" % pose
			var source := Image.load_from_file(ProjectSettings.globalize_path(path))
			var texture := ImageTexture.create_from_image(source)
			texture.take_over_path(path)
			_source_textures.append(texture)
	var fixture := Fixture.new()
	var token := fixture.begin_contract()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	_verify_source_alpha_and_imports()
	for dimensions in [Vector2i(760, 750), Vector2i(2020, 1246)]:
		await _capture_sequence(fixture, dimensions)
	fixture.end_contract(token)
	_source_textures.clear()
	await process_frame
	await process_frame
	for failure in _failures:
		push_error(failure)
	if not _failures.is_empty():
		quit(1)
		return
	var prefix := "hyeon_nohak_source_preview" if _source_preview else "hyeon_nohak_portrait_visual_qa"
	print("%s: captures=%d production_controller_calls=%d resolutions=2 poses=6 results=2 missing_portrait=2" % [prefix, _captures, _controller_calls])
	print("%s: ok" % prefix)
	quit(0)


func _capture_sequence(fixture: Object, dimensions: Vector2i) -> void:
	var bundle: Dictionary = fixture.build_arrived_taiji_flow("hyeon-nohak-%d" % dimensions.x)
	if not bool(bundle.get("arrived", false)):
		_failures.append("production route did not arrive")
		return
	var flow: Object = bundle["flow"]
	flow.update_selective(0.28, bundle["owner"])
	var prior: Image = null
	for index in range(6):
		var model: Dictionary = fixture.presentation(flow)
		_expect(model.get("portrait_pose", "") == EXPECTED[index], "production line pose %d" % index)
		if bool((model.get("rpg_dialogue", {}) as Dictionary).get("typing", false)):
			fixture.send_pointer_pair(bundle, Vector2(380, 590))
		var captured: Image = await _capture(bundle, dimensions, "%02d_%s" % [index + 1, EXPECTED[index]], EXPECTED[index])
		if prior != null and captured != null:
			_expect(_portrait_pixel_delta(prior, captured, dimensions) > 300, "neighboring poses must change visible portrait pixels")
		prior = captured
		fixture.send_pointer_pair(bundle, Vector2(380, 590))
	_expect(fixture.presentation(flow).get("phase", "") == "decision", "six lines must reach decision through production input")
	await _capture(bundle, dimensions, "07_decision", "proposal")
	fixture.send_pointer_pair(bundle, Vector2(504, 614))
	_expect(fixture.presentation(flow).get("phase", "") == "result", "decline input must reach result")
	await _capture(bundle, dimensions, "08_declined", "wistful")
	_controller_calls += int(bundle["production_controller_call_count"])
	var accepted: Dictionary = fixture.build_arrived_taiji_flow("hyeon-nohak-accept-%d" % dimensions.x)
	var accepted_flow: Object = accepted["flow"]
	accepted_flow.update_selective(0.28, accepted["owner"])
	_expect(fixture.advance_dialogue_to_decision(accepted), "accept fixture must reach decision")
	fixture.send_pointer_pair(accepted, Vector2(256, 614))
	_expect(fixture.presentation(accepted_flow).get("phase", "") == "result", "accept input must reach result")
	var positive: Image = await _capture(accepted, dimensions, "09_accepted", "trusting")
	var event_renderer: Object = (accepted["renderer"] as Object).get("_event_presentation")
	var original_art: Object = event_renderer.get("_taiji_portrait_art")
	var missing := PortraitArt.new(func(_path: String) -> Texture2D: return null)
	for _index in range(6):
		missing.prewarm_step()
	event_renderer.set("_taiji_portrait_art", missing)
	var negative: Image = await _capture(accepted, dimensions, "10_missing_portrait", "trusting", false)
	event_renderer.set("_taiji_portrait_art", original_art)
	if positive != null and negative != null:
		_expect(_portrait_pixel_delta(positive, negative, dimensions) > 3000, "missing portrait must change real pixels and retain procedural fallback")
	_controller_calls += int(accepted["production_controller_call_count"])
	_release_bundle(bundle)
	_release_bundle(accepted)
	await process_frame


func _release_bundle(bundle: Dictionary) -> void:
	var registry: Object = bundle.get("registry", null)
	if registry != null:
		var instances: Dictionary = registry.get("instances")
		instances.clear()
	bundle.clear()


func _capture(bundle: Dictionary, dimensions: Vector2i, label: String, expected_pose: String, expect_bitmap: bool = true) -> Image:
	var viewport := SubViewport.new()
	viewport.size = dimensions
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := Canvas.new(bundle, dimensions)
	get_root().add_child(viewport)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var receipt: Dictionary = (bundle["renderer"] as Object).get_last_rpg_dialogue_draw_receipt()
	if label != "07_decision":
		_expect(receipt.get("portrait_pose", "") == expected_pose, "actual draw receipt must select %s" % expected_pose)
		_expect(int(receipt.get("portrait_bitmap_draw_count", -1)) == (1 if expect_bitmap else 0), "actual portrait draw count for %s" % label)
		_expect(receipt.get("portrait_rect", Rect2()) == PortraitArt.portrait_rect(Vector2(dimensions)), "portrait transform must stay fixed")
	var captured := viewport.get_texture().get_image()
	_expect(captured != null and not captured.is_empty(), "Vulkan must produce nonempty pixels")
	if captured != null:
		var mode := "source_preview_" if _source_preview else ""
		var path := "%s/%s%dx%d_%s.png" % [OUTPUT, mode, dimensions.x, dimensions.y, label]
		_expect(captured.save_png(path) == OK, "capture must save")
		_captures += 1
	canvas.registry.set("flow", null)
	canvas.registry.set("view_layout", null)
	canvas.flow = null
	canvas.registry = null
	canvas.drawer = null
	viewport.queue_free()
	await process_frame
	return captured


func _portrait_pixel_delta(first: Image, second: Image, dimensions: Vector2i) -> int:
	var scale_value := minf(float(dimensions.x) / 760.0, float(dimensions.y) / 750.0)
	var region := Rect2i(int(60 * scale_value), int(95 * scale_value), int(420 * scale_value), int(365 * scale_value))
	var changed := 0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.15:
				changed += 1
	print("hyeon_nohak_pixel_delta: %dx%d changed=%d" % [dimensions.x, dimensions.y, changed])
	return changed


func _verify_source_alpha_and_imports() -> void:
	var cache := PortraitArt.new()
	for _index in range(6):
		cache.prewarm_step()
	_expect(int(cache.get_debug_state().get("ready_count", 0)) == 6, "all six production imports must load")
	var hashes: Dictionary = {}
	for pose in EXPECTED:
		var path := PortraitArt.path_for_pose(pose)
		var source := Image.load_from_file(ProjectSettings.globalize_path(path))
		if source == null:
			_expect(false, "missing source " + pose)
			continue
		_expect(source.get_size() == PortraitArt.PORTRAIT_SIZE and source.get_format() == Image.FORMAT_RGBA8, "portrait must keep declared RGBA geometry")
		for x in range(source.get_width()):
			# One alpha quantization step is below a visible silhouette; generated
			# sources contain at most 16 such side pixels, with alpha exactly 1/255.
			if source.get_pixel(x, 0).a > 1.0 / 255.0 + 0.00001 or source.get_pixel(x, source.get_height() - 1).a > 1.0 / 255.0 + 0.00001:
				_expect(false, "portrait must not touch top/bottom edge " + pose)
				break
		for y in range(source.get_height()):
			if source.get_pixel(0, y).a > 1.0 / 255.0 + 0.00001 or source.get_pixel(source.get_width() - 1, y).a > 1.0 / 255.0 + 0.00001:
				_expect(false, "portrait must not touch side edge " + pose)
				break
		var digest := FileAccess.get_sha256(path)
		_expect(not hashes.has(digest), "every pose must have distinct authored source pixels")
		hashes[digest] = true
		var config := ConfigFile.new()
		_expect(config.load(path + ".import") == OK and int(config.get_value("params", "compress/mode", -1)) == 2 and bool(config.get_value("params", "compress/high_quality", false)), "portrait must use high-quality VRAM compression")


func _expect(condition: bool, message: String) -> void:
	if not condition and not _failures.has(message):
		_failures.append(message)
