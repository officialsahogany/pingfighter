extends "res://tests/battle_skill_cutin_unlock_resume_smoke.gd"

const VIEW := Vector2i(1334, 750)

class CutinCanvas:
	extends Node2D
	var cutin_host: Object
	var cutin: Object
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW)), Color(0.07, 0.09, 0.12))
		if cutin != null: cutin_host.draw(self, cutin, Vector2(VIEW))


func _run() -> void:
	check(OS.get_user_data_dir().get_file().begins_with("cutin_equipped_visual_"), "private visual user directory")
	check(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_driver_name() == "vulkan", "real windowed Vulkan")
	if not failures.is_empty(): finish_visual(); return
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW
	root.content_scale_size = VIEW
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	character = "smasher"
	prepare()
	check(not host.is_cutin_ready_for_skill("ghost_shot"), "fresh process starts without learned cutin")
	check(bool(apply_choice("unlock_ghost_shot").get("accepted", false)), "real unlock-choice path accepts ghost")
	check(queued("ghost_shot"), "unlock immediately requests all pages")
	await finish_loading("ghost_shot")
	var power: Object = registry.get_instance("smasher_power_smash_state")
	check(int(power.get("_activation_serial")) == 0, "no earlier cast warmed the cutin")
	# The production activation state owns the cutin clock. Freeze this first
	# cast at a visible frame; the real overlay/renderer draws its accepted page.
	power.begin_activation(1, 0.5, 0, 48.0, true, Time.get_ticks_msec(), 1.0)
	check(power.is_cutin_active() and power.cutin_state.get_skill_name() == "ghost_shot", "first actual ghost activation")
	power.cutin_state.update(0.38)
	var canvas := CutinCanvas.new()
	canvas.cutin_host = host
	canvas.cutin = power.cutin_state
	root.add_child(canvas)
	for frame in range(5):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var capture := OS.get_environment("CUTIN_EQUIPPED_CAPTURE")
	check(not power.cutin_state.is_presentation_suppressed(), "first cutin renders without readiness suppression")
	check(picture != null and picture.get_size() == VIEW and picture.save_png(capture) == OK, "first cast framebuffer saved")
	print("CUTIN_VULKAN skill=ghost_shot first_cast=true resolution=%s capture=%s" % [VIEW, capture])
	await process_frame
	power.reset()
	canvas.free()
	cleanup()
	finish_visual()


func finish_visual() -> void:
	print("CUTIN_VULKAN_CHECKS assertions=%d failures=%s" % [assertions, JSON.stringify(failures)])
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)
