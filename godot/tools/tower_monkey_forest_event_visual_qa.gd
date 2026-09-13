extends "res://tools/tower_ascent_boss_entry_visual_qa.gd"

const Language := preload("res://scripts/core/language_settings.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const MonkeyFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
var _failures: Array[String] = []
var _output := ""
var _main: Node2D


class PortraitProbe:
	extends RefCounted
	var cache: Object
	var requests := 0
	func get_cached_texture(kind: String, pose: String) -> Texture2D:
		requests += 1
		return cache.get_cached_texture(kind, pose)
	func prewarm_step() -> bool:
		return cache.prewarm_step()


func _run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("MF-A requires a real Vulkan window")
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--mf-a-evidence="):
			_output = argument.trim_prefix("--mf-a-evidence=")
	if _output.is_empty():
		_fail("MF-A requires a unique evidence directory")
		return
	Engine.max_fps = 60
	Language.set_test_locale_override("ko")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(2020, 1246)
	DisplayServer.window_set_size(root.size)
	DisplayServer.window_set_title("MF-A 원숭이 이벤트 Vulkan QA")
	if not _prepare_selection_state(1, "dalji"):
		_fail("MF-A selection owner unavailable")
		return
	_main = MainScene.instantiate()
	root.add_child(_main)
	var frames := 0
	while not bool(_main.call("_is_boot_warmup_finished")) and frames < TRANSITION_TIMEOUT_FRAMES:
		await process_frame
		frames += 1
		if frames % 180 == 0: print("MF_A_BOOT frames=%d" % frames)
	if not bool(_main.call("_is_boot_warmup_finished")):
		_fail("MF-A production boot did not finish")
		return
	_prepare_battle_scene(_main)
	_main.set_process(false)
	_main.set_physics_process(false)
	# Boot applies the saved display mode; acceptance dimensions belong after it.
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(2020, 1246)
	DisplayServer.window_set_size(root.size)
	await process_frame
	await process_frame
	var registry: Object = _main.get("gameplay_modules")
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	var renderer: Object = flow.get("_renderer")
	var cache: Object = renderer.get("_sanjeok_portrait_art")
	var probe := PortraitProbe.new()
	probe.cache = cache
	renderer.set("_sanjeok_portrait_art", probe)
	var items: Object = registry.get_instance("active_item_runtime")
	_main.set("active_item_slots", [])
	_expect(Loader.load_texture("res://assets/sprites/items/banana_icon_hq_v1.png") != null, "banana HUD icon prewarmed")
	# The shipped F5 route uses the production arrival, modal, transaction and
	# battle renderer. Natural no-guardian selection is sealed by the smoke.
	_expect(flow.debug_open_npc_node("scripted_event", "monkey_forest", _main, registry), "production F5 arrival opens authored monkey")
	var arrival_frames := 0
	while flow.get_phase_name() != "NODE_MODAL" and arrival_frames < 600:
		flow.update_selective(1.0 / 60.0, _main)
		await process_frame
		arrival_frames += 1
	_expect(flow.get_phase_name() == "NODE_MODAL", "production arrival completes after modal prewarm")
	for frame in range(60):
		flow.update_selective(1.0 / 60.0, _main)
		await process_frame
	var warm: Dictionary = cache.get_debug_state()
	var backgrounds: Object = flow.get("_noncombat_node_background_catalog")
	var background_warm: Dictionary = backgrounds.get_debug_state()
	var modal: Object = flow.get("_node_modal_state")
	modal.advance_scripted_event_typing(20.0)
	var intro := await _capture_event("monkey_intro_missing_art.png")
	_expect(cache.get_debug_state() == warm, "first visible frame performs no portrait probes or loads")
	var background_after: Dictionary = backgrounds.get_debug_state()
	for key in ["filesystem_probe_count", "resource_load_count"]:
		_expect(background_after[key] == background_warm[key], "first visible frame performs no background I/O")
	MonkeyFixture.drain(flow)
	var choice: Dictionary = flow.execute_node_action("scripted_event:monkey_forest:dance", "mf-a-visual-dance")
	print("MF_A_DANCE result=%s" % JSON.stringify(choice))
	_expect(registry.get_cached_instance("active_item_runtime") == items, "grant uses existing production runtime")
	_expect(choice.get("applied", false) and choice.get("record", {}).get("items_granted", -1) == 3, "production dance grants three")
	for index in range(2):
		modal.advance_scripted_event_typing(20.0)
		modal.advance_scripted_event_dialogue()
	_expect(modal.get_scripted_event_presentation_debug_state().portrait_pose == "absent", "dance disappearance pose reached")
	modal.advance_scripted_event_typing(20.0)
	probe.requests = 0
	await _capture_event("monkey_dance_absent.png")
	_expect(probe.requests == 0, "real renderer makes zero absent texture requests")
	MonkeyFixture.drain(flow)
	_expect(flow.debug_close_npc_node(), "production modal closes after dance")
	var slots: Array = _main.get("active_item_slots")
	_expect(slots.size() == 3, "awarded inventory survives modal close")
	for slot: Dictionary in slots:
		_expect(slot.name == "banana", "all three runtime slots are banana")
	await _capture_event("monkey_dance_three_bananas.png")
	# The same production HUD with empty inventory supplies a pixel counterproof.
	_main.set("active_item_slots", [])
	await _capture_event("monkey_dance_empty_slots_reverse.png")
	_main.set("active_item_slots", slots)
	var report := {"size": [2020, 1246], "production_boot": true,
		"production_f5_arrival": true, "production_battle_renderer": true,
		"portrait_cache_before": warm, "portrait_cache_after": cache.get_debug_state(),
		"absent_texture_requests": probe.requests, "items_granted": choice.get("record", {}).get("items_granted", -1),
		"intro_image_ready": intro != null, "failures": _failures}
	var file := FileAccess.open(_output.path_join("receipt.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	renderer.set("_sanjeok_portrait_art", cache)
	var recorder: Object = registry.get_instance("victory_highlight_recorder")
	if recorder != null: recorder.release_match_clips()
	flow.call("_reset_runtime_state")
	await process_frame
	registry.clear_all()
	_main.set_script(null)
	_main.queue_free()
	Language.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	for frame in range(3): await process_frame
	for failure in _failures: push_error(failure)
	print("tower_monkey_forest_event_visual_qa: %s size=2020x1246 production_battle_renderer=1 dance_items=3 absent_requests=0" % ("ok" if _failures.is_empty() else "FAILED"))
	quit(0 if _failures.is_empty() else 1)


func _capture_event(filename: String) -> Image:
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var captured := root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == Vector2i(2020, 1246), "capture size " + filename)
	if captured != null:
		_expect(captured.save_png(_output.path_join(filename)) == OK, "capture saved " + filename)
	return captured


func _expect(condition: bool, label: String) -> void:
	if not condition: _failures.append(label)
