extends SceneTree

const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
const Transition := preload("res://scripts/ui/main_menu_character_ink_transition.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Ink.clear_menu_handoff()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var menu := current_scene
	menu.set_process(false)
	menu.transitioning = true
	menu._start_character_select_entry_transition()
	var cover: Control = menu.start_transition_layer
	cover.set_process(false)
	cover._process(0.8)
	_expect(cover.elapsed <= Ink.MAX_VISUAL_STEP_SECONDS + 0.00001, "cover must absorb a stall instead of jumping toward black")
	while not cover.covered:
		cover._process(1.0 / 60.0)
	var before: Dictionary = cover.ink_haze_host.get_debug_state()
	var old_host_id: int = cover.ink_haze_host.get_instance_id()
	var cached_body := Loader.get_cached_texture(Ink.INK_BODY_PATH)
	_expect(float(before["pending_visual_seconds"]) > 0.01, "handoff must exercise a pending visual backlog")
	if OS.get_environment("MT_D_REMOVE_HANDOFF") == "1":
		menu.tree_exiting.connect(Ink.clear_menu_handoff)
	menu._change_to_character_select()
	await scene_changed
	var receiver: Control = current_scene.get_node("EntryInkReveal")
	receiver.set_process(false)
	var after: Dictionary = receiver.first_frame_debug
	print("MT-D phase: before=%.6f after=%.6f" % [float(before["visual_elapsed_seconds"]), float(after.get("visual_elapsed_seconds", 0.0))])
	_expect(after.get("visual_elapsed_seconds", 0.0) == before["visual_elapsed_seconds"], "missing handoff resets the receiving phase to 0 (RED)")
	_expect(not is_instance_id_valid(old_host_id), "outgoing host must be freed before receiver construction")
	_expect(_count_hosts(root) == 1, "exactly one receiving host must remain")
	_expect(Ink.consume_menu_handoff().is_empty(), "handoff must be consumed once")
	_expect(Loader.get_cached_texture(Ink.INK_BODY_PATH) == cached_body, "receiver must reuse the prewarmed texture")
	for key in ["last_source_elapsed_seconds", "pending_visual_seconds", "absorbed_stall_seconds", "resolved_view_size", "composition_scale", "protection_y", "clip_max_framebuffer_y", "boot_lightweight", "physics_interpolation_off", "fade_alpha", "stage", "l1_scroll_y", "l1_source_scroll_y", "l1_shader_elapsed", "l1_source_shader_elapsed", "l1_alpha", "l1_source_alpha"]:
		_expect(after.get(key) == before.get(key), "receiving frame must retain %s" % key)
	if receiver.active:
		var selected_before: int = current_scene.selected_index
		var right := InputEventKey.new()
		right.keycode = KEY_RIGHT
		right.pressed = true
		root.push_input(right)
		_expect(current_scene.selected_index == selected_before, "entry cover must intercept real navigation input")
		receiver._process(0.0)
		receiver._process(0.8)
		_expect(receiver.elapsed <= Ink.MAX_VISUAL_STEP_SECONDS + 0.00001, "receiver must absorb first visible-frame stall")
		while receiver.active:
			receiver._process(1.0 / 60.0)
		_expect(not receiver.visible and receiver.mouse_filter == Control.MOUSE_FILTER_IGNORE, "completion must release drawing and input")
		_expect(_count_hosts(root) == 0, "completion must synchronously release the host")
	# Reverse route: entering character selection without a menu handoff must
	# preserve existing immediate-entry behavior, with no stale replay.
	change_scene_to_file("res://scenes/character_select.tscn")
	await scene_changed
	_expect(not current_scene.get_node("EntryInkReveal").active, "direct/repeated entry must not replay consumed handoff")
	_expect(_count_hosts(root) == 0, "direct entry must not allocate a smoke host")
	var canceled := Transition.new()
	current_scene.add_child(canceled)
	canceled.begin_cover()
	canceled._process(0.2)
	canceled.free()
	_expect(_count_hosts(root) == 0 and Ink.consume_menu_handoff().is_empty(), "cancel must release host without publishing stale handoff")
	var source := FileAccess.get_file_as_string("res://scripts/ui/main_menu_scene.gd")
	_expect(not source.contains("MainMenuGateTransitionProjection") and not source.contains("_draw_gate_"), "production menu must not retain gate doors, spirit beams or whitewash")
	current_scene.queue_free()
	current_scene = null
	await process_frame
	await process_frame
	cached_body = null
	Loader.clear_caches()
	OS.delay_msec(250)
	if failures == 0:
		print("main_menu_character_ink_handoff_smoke: ok")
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
