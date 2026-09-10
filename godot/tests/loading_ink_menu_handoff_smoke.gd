extends SceneTree

const BootScene := preload("res://scenes/boot_flow.tscn")
const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Reveal := preload("res://scripts/ui/main_menu_reveal_effect.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var boot := BootScene.instantiate()
	root.add_child(boot)
	current_scene = boot
	boot.set_process(false)
	boot._begin_character_select_loading()
	boot.character_select_prewarm.cancel_and_drain_current_request()
	boot._prewarm_main_menu()
	_expect(boot.prewarmed_menu_scene != null, "boot must prewarm menu scene dependencies before handoff")
	var body := Loader.get_cached_texture(Ink.INK_BODY_PATH)
	_expect(body != null, "boot menu prewarm must cache ink before scene entry")
	boot.loading_elapsed = 8.6
	boot.loading_cover_elapsed = boot.MENU_INK_COVER_SECONDS
	var old_host: Node2D = boot._ensure_loading_ink_haze_host()
	old_host.show_loading(boot.size, 8.0, false, true, 1.0, Ink.MENU_PREFER_LIVE_VIEWPORT)
	old_host.show_loading(boot.size, boot.loading_elapsed, false, true, 1.0, Ink.MENU_PREFER_LIVE_VIEWPORT)
	var before: Dictionary = old_host.get_debug_state()
	_expect(float(before["pending_visual_seconds"]) > 0.5, "test must carry a real absorbed stall backlog")
	# Actual boot terminal route -> change_scene_to_file -> RevealLayer._ready.
	boot._finish_menu_cover_after_draw()
	await scene_changed
	var menu := current_scene
	var reveal := menu.get_node("RevealLayer")
	var after: Dictionary = reveal.first_frame_debug
	var phase_after := float(after.get("visual_elapsed_seconds", 0.0))
	print("MT-A seam: before=%.6f after=%.6f" % [float(before["visual_elapsed_seconds"]), phase_after])
	_expect(is_equal_approx(phase_after, float(before["visual_elapsed_seconds"])), "handoff phase continuity: missing handoff resets phase to 0 (RED)")
	_expect(not is_instance_valid(old_host), "outgoing boot host must be freed before menu host draws")
	_expect(_count_hosts(root) == 1, "exactly one ink host must survive scene change")
	for key in ["last_source_elapsed_seconds", "pending_visual_seconds", "absorbed_stall_seconds", "resolved_view_size", "protection_y", "composition_scale", "composition_terminal_y", "clip_max_framebuffer_y", "canvas_to_framebuffer_scale", "boot_lightweight", "physics_interpolation_off", "fade_alpha", "stage"]:
		_expect(after.get(key) == before.get(key), "first menu frame must preserve %s" % key)
	_expect(Loader.get_cached_texture(Ink.INK_BODY_PATH) == body, "menu handoff must reuse prewarmed ink texture")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json"))
	var target: Array = manifest["ink_cloud"]["target_rect"]
	var source_size := Vector2(manifest["canvas_size"][0], manifest["canvas_size"][1])
	var source_rect := Rect2(target[0], target[1], target[2], target[3])
	_expect(Reveal.mask_canvas_rect(source_size) == source_rect, "baker resource and runtime placement must derive from manifest target_rect")
	var mask_path := str(Reveal.InkCloudData.get_meta("mask_path"))
	_expect(reveal._mask_texture == Loader.get_cached_texture(mask_path), "mask must reuse boot prewarm, never decode at menu entry")
	_expect(str(Reveal.InkCloudData.get_meta("source_sha256")) == manifest["ink_cloud"]["sha256"], "runtime mask must retain landed source identity")
	for key in ["l1_scroll_y", "l1_source_scroll_y", "l1_shader_elapsed", "l1_source_shader_elapsed", "l1_alpha", "l1_source_alpha"]:
		_expect(after.get(key) == before.get(key), "rendered layer must preserve %s" % key)
	_expect(menu.intro_reveal_active, "ink reveal must retain menu input gate")
	if reveal.ink_haze_host != null:
		reveal.set_process(false)
		reveal._process(0.8)
		var stalled: Dictionary = reveal.ink_haze_host.get_debug_state()
		_expect(float(stalled["visual_elapsed_seconds"]) - phase_after <= Ink.MAX_VISUAL_STEP_SECONDS + 0.00001, "first menu stall must remain capped")
		_expect(float(stalled["fade_alpha"]) > 0.99, "first stalled frame must not skip the fade")
		while reveal.elapsed < Reveal.TOTAL_DURATION_SEC * Reveal.MASK_CROSSFADE_FRACTION:
			reveal._process(1.0 / 60.0)
		var middle: Dictionary = reveal.ink_haze_host.get_debug_state()
		_expect(float(middle["menu_mask_outside_alpha"]) == 0.0, "outside smoke must clear before retained silhouette crossfade")
		_expect(float(middle["menu_mask_inside_alpha"]) > 0.85, "inside smoke must survive the outside clear (uniform fade RED)")
		_expect(menu.intro_reveal_active, "mask crossfade must retain the input gate")
		var material: ShaderMaterial = reveal.ink_haze_host._l1_material
		_expect(bool(material.get_shader_parameter("haze_mask_enabled")), "actual production clipped material must enable mask")
		_expect(material.get_shader_parameter("haze_mask") == reveal._mask_texture, "actual shader must receive prewarmed alpha mask")
		for _frame in range(180):
			reveal._process(1.0 / 60.0)
		_expect(reveal._title_started and reveal.is_reveal_active(), "ink fade must hand off to the still-active title reveal")
		_expect(menu.intro_reveal_active, "MT-C must retain input and glint gates after the cloud settles")
		var title := menu.get_node("TitleLayer")
		title.set_process(false)
		for _frame in range(90):
			title._process(1.0 / 60.0)
		_expect(not menu.intro_reveal_active, "title finish signal must release input and ambient gate")
		_expect(_count_hosts(root) == 0, "fade completion must free the ink host")
		_expect(not reveal.visible and reveal._mask_texture == null, "completion must leave only the already baked plate, with no second motif")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	_expect(not current_scene.get_node("RevealLayer").is_reveal_active(), "direct menu reentry must not replay stale handoff or cream reveal")
	_expect(_count_hosts(root) == 0, "direct menu reentry must have no residual ink host")
	current_scene.queue_free()
	current_scene = null
	await process_frame
	await process_frame
	body = null
	Loader.clear_caches()
	OS.delay_msec(250)
	await process_frame
	if failures == 0:
		print("loading_ink_menu_handoff_smoke: ok")
	quit(0 if failures == 0 else 1)


func _count_hosts(node: Node) -> int:
	var count := 1 if node.get_script() == Ink else 0
	for child in node.get_children():
		count += _count_hosts(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
