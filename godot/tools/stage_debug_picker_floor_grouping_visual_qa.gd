extends SceneTree

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const Shortcuts := preload("res://scripts/core/battle_debug_menu_shortcut_router.gd")
const OverlayFrame := preload("res://scripts/core/battle_scene_overlay_frame_controller.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Titles := preload("res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd")
const VIEW_SIZE := Vector2(760.0, 750.0)


class Registry:
	extends RefCounted
	var picker := Picker.new()
	var gate := ModalGate.new()

	func get_instance(key: String) -> Object:
		if key == "stage_debug_picker":
			return picker
		if key == "battle_scene_modal_gate_controller":
			return gate
		return null


class Surface:
	extends Node2D
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""
	var registry: RefCounted
	var overlay := OverlayFrame.new()
	var draw_count := 0

	func _draw() -> void:
		overlay.draw(self, self, registry, registry.get_instance, VIEW_SIZE)
		draw_count += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("windowed Vulkan capture required")
		quit(1)
		return
	root.size = Vector2i(VIEW_SIZE)
	root.content_scale_size = Vector2i(VIEW_SIZE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var output_dir := "res://.godot/codex_captures/stage_debug_picker_%d" % OS.get_process_id()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.trim_prefix("--output-dir=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_dir))
	var registry := Registry.new()
	var surface := Surface.new()
	surface.registry = registry
	root.add_child(surface)
	var shortcuts := Shortcuts.new()
	for locale in ["ko", "en", "ja"]:
		Language.set_test_locale_override(locale)
		registry.picker.close()
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = KEY_F5
		if not shortcuts.handle_input(event, surface, registry.get_instance):
			push_error("F5 production shortcut did not handle input")
			quit(1)
			return
		if not registry.gate.is_stage_debug_picker_open(registry.get_instance):
			push_error("F5 production modal gate is not open")
			quit(1)
			return
		var panel: Rect2 = registry.picker._get_panel_rect(VIEW_SIZE)
		var list_rect: Rect2 = registry.picker._get_list_rect(panel)
		var last_rect: Rect2 = registry.picker._get_card_rect(registry.picker.stage_options.size() - 1, panel)
		if not list_rect.encloses(last_rect):
			push_error("Full F5 list is not visible")
			quit(1)
			return
		var draw_before: int = surface.draw_count
		surface.queue_redraw()
		for frame in range(4):
			await process_frame
		await RenderingServer.frame_post_draw
		if surface.draw_count <= draw_before:
			push_error("production overlay did not draw")
			quit(1)
			return
		var capture: Image = root.get_texture().get_image()
		var path := output_dir.path_join("f5_full_%s.png" % locale)
		if capture.save_png(path) != OK:
			push_error("capture save failed")
			quit(1)
			return
		print("stage_debug_picker_floor_grouping_visual_qa: locale=%s title=%s path=%s" % [locale, Titles.floor_title(1), path])
	Language.set_test_locale_override("")
	surface.queue_free()
	await process_frame
	print("stage_debug_picker_floor_grouping_visual_qa: captures=3 production_f5=3 overlay_draw=3")
	print("stage_debug_picker_floor_grouping_visual_qa: ok")
	quit(0)
