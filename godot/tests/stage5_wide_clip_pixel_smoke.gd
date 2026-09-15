extends SceneTree

const Charge := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd")
const Trail := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd")
const Burst := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_burst_fx_host.gd")
var _failed := false
var _rows: Array = []
var _view := Vector2i(1920, 1080)
var _output := "res://.godot/pw9_stage5/clip"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("stage5_wide_clip_pixel_smoke: ok pixel=NOT_RUN headless; use Vulkan wrapper")
		quit(0)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
	root.size = _view
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = _view / 2
	RenderingServer.set_default_clear_color(Color.BLACK)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	await process_frame
	_expect(RenderingServer.get_rendering_device() != null, "real Vulkan device")
	var canvas_size := root.get_visible_rect().size
	var scale_factor := (canvas_size.y - 120.0) / 750.0
	var clip := Rect2((canvas_size - Vector2(1334.0, 750.0) * scale_factor) * 0.5, Vector2(1334.0, 750.0) * scale_factor)
	for phase in ["charge", "trail", "burst"]:
		for side in ["left", "right"]:
			var host: Node2D = Charge.new() if phase == "charge" else Trail.new() if phase == "trail" else Burst.new()
			root.add_child(host)
			var pos := Vector2(clip.position.x if side == "left" else clip.end.x, clip.get_center().y)
			var state := {"phase_active": true, "ball_pos": pos, "head_pos": pos, "charge_ratio": 0.85, "trail_elapsed_sec": 3.0, "render_scale": scale_factor, "quality_scale": 1.0}
			if phase == "burst":
				host.trigger_burst(pos, true, 1.0, scale_factor)
				host._kill_active_tween()
				host._apply_intensity(0.9)
			else:
				host.sync_state(state, true)
			host.set_process(false)
			var particles: GPUParticles2D = host.get("_ember_particles")
			particles.seed = 52916
			particles.use_fixed_seed = true
			var mats: Array = [host.get("_heat_material") if phase == "charge" else host.get("_head_material") if phase == "trail" else host.get("_core_material"), host.get("_ring_material") if phase == "burst" else host.get("_dragon_ring_material"), host.get("_additive_material")]
			var transform := root.get_final_transform() * host.get_canvas_transform()
			var pixel_rect := Rect2(transform * clip.position, (transform * clip.end) - transform * clip.position)
			var row := {"phase": phase, "side": side, "view": str(_view), "clip_pixels": str(pixel_rect), "canvas_to_pixel_scale": str(transform.get_scale())}
			for enabled in [false, true]:
				host._apply_playfield_clip({"playfield_clip_rect": clip if enabled else Rect2()}, mats)
				for frame in range(8):
					await process_frame
				await RenderingServer.frame_post_draw
				var capture := root.get_texture().get_image()
				var counts := _count(capture, pixel_rect)
				row["on" if enabled else "off"] = counts
				_expect(counts.inside > 50, "visible FX inside field")
				_expect(counts.outside == 0 if enabled else counts.outside > 50, "clip ON zero / OFF positive outside pixels")
				capture.save_png(ProjectSettings.globalize_path(_output.path_join("%s_%s_%dx%d_%s.png" % [phase, side, _view.x, _view.y, "on" if enabled else "off"])))
			_rows.append(row)
			print("PW9_STAGE5_CLIP ", JSON.stringify(row))
			host.tear_down()
			host.queue_free()
			await process_frame
	var file := FileAccess.open(_output.path_join("pixels_%dx%d.json" % [_view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(_rows, "\t"))
	if not _failed:
		print("stage5_wide_clip_pixel_smoke: ok Vulkan ON=0 OFF>0 six cases")
	quit(1 if _failed else 0)

func _count(capture: Image, rect: Rect2) -> Dictionary:
	var inside := 0
	var outside := 0
	# Scan every pixel. A bright pixel beyond any of the four field edges fails.
	for y in range(capture.get_height()):
		for x in range(capture.get_width()):
			var color := capture.get_pixel(x, y)
			if maxf(color.r, maxf(color.g, color.b)) < 0.04:
				continue
			if rect.has_point(Vector2(x + 0.5, y + 0.5)):
				inside += 1
			else:
				outside += 1
	return {"inside": inside, "outside": outside}

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
