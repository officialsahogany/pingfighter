extends SceneTree

const Fixture := preload("res://tests/tower_ascent_guardian_spring_node_smoke.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimeCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SmasherConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const Portraits := preload("res://scripts/characters/player_character_portrait_catalog.gd")
const VIEW := Vector2(2020, 1246)
const OUTPUT := "res://.godot/codex_captures/spring_prayer_result"
var _failures: Array[String] = []
var _records: Array[Dictionary] = []
var _canvas: PrayerCanvas
var _seed := Arrival.find_initial_route_seed("guardian_spring")


class PrayerCanvas:
	extends Node2D
	var flow: Object
	var model: Dictionary = {}
	var context: Dictionary = {}
	func _draw() -> void:
		if flow == null:
			return
		var renderer: Object = flow.get("_renderer")
		renderer.call("_draw_guardian_spring_presentation", self, model,
			model.get("guardian_spring_presentation", {}), context)


func _initialize() -> void:
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	Flags.debug_set_vertical_slice_enabled(true)
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("SP1 visual QA requires a real Vulkan window")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(VIEW)
	var clip := Control.new()
	clip.size = VIEW
	clip.clip_contents = true
	root.add_child(clip)
	_canvas = PrayerCanvas.new()
	clip.add_child(_canvas)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for character in ["smasher", "viper", "yeonhwa", "soldier", "blacksmith", "optimus"]:
		await _capture_character(character)
	_expect(_records.size() == 12, "all twelve production captures completed")
	var file := FileAccess.open(OUTPUT + "/manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"resolution": VIEW, "captures": _records, "failures": _failures}, "\t"))
	file.close()
	Flags.debug_clear_vertical_slice_override()
	_canvas.flow = null
	_canvas.model.clear()
	_canvas.context.clear()
	await process_frame
	await process_frame
	if _failures.is_empty():
		print("SP1 Vulkan captures=%d resolution=2020x1246 failures=0" % _records.size())
		print("tower_guardian_spring_prayer_result_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _capture_character(character: String) -> void:
	var owner := Fixture.FakeOwner.new()
	owner.selected_character_type = character
	var registry := Fixture.FakeRegistry.new()
	registry.instances = {"runtime_perk_state": RuntimeState.new(), "runtime_perk_catalog": RuntimeCatalog.new(), "smasher_skill_config": SmasherConfig.new()}
	var flow := Flow.new()
	registry.instances["tower_ascent_flow_owner"] = flow
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "sp1-pixels-" + character, "map_seed": _seed, "node_modal_kind": "guardian_spring",
		"run_state": {"muhon": 10}, "registry": registry,
	}), character + " Tower entry")
	_expect(Arrival.advance_to_node_modal(flow, "guardian_spring", owner), character + " spring arrival")
	flow.call("_reveal_guardian_spring_menu")
	for action: Dictionary in flow.get_node_modal_view_model().get("actions", []):
		if str(action.get("payload", {}).get("operation", "")) == "prayer":
			flow.call("_confirm_node_modal_action", action)
			break
	flow.update_selective(2.0, owner)
	var modal: Object = flow.get("_node_modal_state")
	var state: Object = modal.get("_guardian_spring_presentation")
	_expect(state.is_prayer_result_active(), character + " real ritual enters result")
	var cached_portrait: Texture2D = state.get_prewarmed_prayer_portrait()
	_expect(cached_portrait != null and cached_portrait.resource_path == Portraits.get_portrait_path(character), character + " entry prewarms exact canonical portrait")
	_canvas.flow = flow
	_canvas.context = flow.get_node_modal_render_context()
	var previous_t := 0.0
	var charge_luminance := 0.0
	for t: float in ([0.3, 1.0, 1.45, 2.4] if character in ["smasher", "viper"] else [2.4]):
		var remaining := t - previous_t
		while remaining > 0.00001:
			var step := minf(1.0 / 60.0, remaining)
			flow.update_selective(step, owner)
			_canvas.model = flow.get_node_modal_view_model(VIEW)
			_canvas.queue_redraw()
			await create_timer(step).timeout
			remaining -= step
		previous_t = t
		_canvas.model = flow.get_node_modal_view_model(VIEW)
		_canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var host: Node2D = state.get_ritual_fx_host()
		# Freeze the existing FX tweens during the paired capture; presentation t
		# remains the production state clock and has already crossed the burst.
		host.process_mode = Node.PROCESS_MODE_DISABLED
		await RenderingServer.frame_post_draw
		var actual := root.get_texture().get_image()
		var result: Dictionary = _canvas.model.guardian_spring_presentation.prayer_result
		var rect: Rect2 = result.portrait_rect
		var dialogue: Dictionary = result.rpg_dialogue
		var path := "%s/%s_%.2f.png" % [OUTPUT, character, t]
		_expect(actual.save_png(path) == OK, "save " + path)
		host.visible = false
		await RenderingServer.frame_post_draw
		var baseline := root.get_texture().get_image()
		var clip_rect: Rect2 = dialogue.dialogue_chrome_rect
		var clip_bounds := Rect2i(clip_rect).intersection(Rect2i(Vector2i.ZERO, actual.get_size()))
		# Use ceil/floor for fragment centers strictly inside the exclusion rect.
		clip_bounds.position = Vector2i(ceil(clip_rect.position.x), ceil(clip_rect.position.y))
		clip_bounds.size = Vector2i(floor(clip_rect.end.x), floor(clip_rect.end.y)) - clip_bounds.position
		clip_bounds = clip_bounds.intersection(Rect2i(Vector2i.ZERO, actual.get_size()))
		var clip_equal := true
		if bool(dialogue.enabled):
			clip_equal = actual.get_region(clip_bounds).get_data() == baseline.get_region(clip_bounds).get_data()
			_expect(clip_equal, character + " dialogue chrome has zero host pixels at " + str(t))
		var metrics := _portrait_metrics(actual, baseline, Rect2i(rect))
		_expect(int(metrics.lit) > 0, character + " portrait has strongly lit pixels")
		if is_equal_approx(t, 1.0):
			charge_luminance = float(metrics.luminance)
		if is_equal_approx(t, 1.45):
			_expect(float(metrics.luminance) > charge_luminance, character + " burst is brighter than charge")
		_expect(actual.get_size() == Vector2i(VIEW), "acceptance resolution")
		if is_equal_approx(t, 2.4):
			_expect(not bool(dialogue.typing), character + " dialogue complete by 2.4")
		var outside_clip_equal := await _verify_letterbox_containment(host)
		_expect(outside_clip_equal, character + " has zero host pixels outside clipping host")
		var record := {"character": character, "t": result.t, "stage": result.stage, "path": path,
			"portrait_rect": rect, "source": Portraits.get_portrait_path(character), "local_y_offset": 0,
			"lit_pixels": metrics.lit, "portrait_luminance": metrics.luminance, "dialogue_clip_equal": clip_equal,
			"portrait_prewarm_usec": state.get_debug_state().prayer_portrait_prewarm_usec,
			"outside_clip_equal": outside_clip_equal}
		_records.append(record)
		print("SP1_PIXEL " + JSON.stringify(record))
		host.visible = true
		host.process_mode = Node.PROCESS_MODE_INHERIT
	state.dismiss_prayer_result()
	var status: Dictionary = state.get_ritual_fx_status()
	_expect(not status.active and not status.visible and not status.prayer_portrait_present and not status.tween_active, character + " result retirement")
	modal.close()
	_canvas.model.clear()
	_canvas.context.clear()
	_canvas.flow = null
	registry.instances.clear()
	await process_frame


func _portrait_metrics(actual: Image, baseline: Image, rect: Rect2i) -> Dictionary:
	var bounds := rect.intersection(Rect2i(Vector2i.ZERO, actual.get_size()))
	var total := 0.0
	var lit := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var a := actual.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			var luminance := a.r * 0.2126 + a.g * 0.7152 + a.b * 0.0722
			total += luminance
			if luminance > 0.65 and luminance - (b.r * 0.2126 + b.g * 0.7152 + b.b * 0.0722) > 0.16:
				lit += 1
	return {"lit": lit, "luminance": total / maxf(1, bounds.get_area())}


func _verify_letterbox_containment(host: Node2D) -> bool:
	# Exercise the real canvas/FX parent with visible 24px letterbox strips.
	# Keep canvas coordinates fixed while reducing its clipping parent.
	var clip: Control = _canvas.get_parent()
	clip.position = Vector2(24, 24)
	clip.size = VIEW - Vector2(48, 48)
	_canvas.position = -clip.position
	host.visible = true
	await RenderingServer.frame_post_draw
	var on := root.get_texture().get_image()
	host.visible = false
	await RenderingServer.frame_post_draw
	var off := root.get_texture().get_image()
	var equal := true
	for strip in [Rect2i(0, 0, 2020, 24), Rect2i(0, 1222, 2020, 24), Rect2i(0, 24, 24, 1198), Rect2i(1996, 24, 24, 1198)]:
		equal = equal and on.get_region(strip).get_data() == off.get_region(strip).get_data()
	clip.position = Vector2.ZERO
	clip.size = VIEW
	_canvas.position = Vector2.ZERO
	return equal


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
