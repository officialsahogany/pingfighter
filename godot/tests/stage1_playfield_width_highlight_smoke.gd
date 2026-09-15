extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Capture := preload("res://scripts/core/victory_highlight_frame_capture_state.gd")
const FrameRenderer := preload("res://scripts/core/victory_highlight_frame_renderer.gd")
const Playback := preload("res://scripts/core/victory_highlight_playback_state.gd")
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var owner := Fixture.BattleOwner.new()
	root.add_child(owner)
	var registry := Fixture.Registry.new()
	var capture := Capture.new()
	var renderer := FrameRenderer.new()
	registry.modules["victory_highlight_frame_renderer"] = renderer
	for width in [int(Policy.STAGE1_PLAYFIELD_WIDTH), 760]:
		owner.set("playfield_width", float(width))
		capture.set("_forced_startup_failure", true)
		capture.prewarm_step(owner)
		_expect(capture.get_capture_size() == Vector2i(width, 750), "capture width snapshot")
		_expect(int(capture.get("_capture_byte_count")) == width * 750 * 4, "readback byte count")
		var img := Image.create(width, 750, false, Image.FORMAT_RGBA8)
		img.fill(Color.BLACK)
		img.set_pixel(width - 1, 375, Color.MAGENTA)
		var payloads: Dictionary = {9: {"frames": [img.get_data()]}}
		capture.set("_frame_clips_by_id", payloads)
		var clips: Array[Dictionary] = [{"id": 9, "duration_sec": 1.0, "goal_t_sec": 0.8}]
		_expect(capture.attach_frame_payloads(clips), "attach captured payload")
		_expect(clips[0].frame_size == Vector2i(width, 750), "clip records captured size")
		# Playback must use recorded geometry even after the live owner demotes.
		owner.set("playfield_width", 760.0)
		var playback := Playback.new()
		_expect(playback.start(owner, registry, clips, Callable()), "production playback starts")
		_expect(Vector2(playback.get("_playfield_clip").size) == Vector2(width, 750), "playback clipping host width")
		_expect(Vector2(playback.get("_frame_content_draw_bridge").size) == Vector2(width, 750), "frame bridge width")
		_expect(Rect2(renderer.get("_game_rect")).size == Vector2(width, 750), "draw destination width")
		var uploaded: Image = renderer.get("_image")
		_expect(uploaded.get_width() == width and uploaded.get_pixel(width - 1, 375).is_equal_approx(Color.MAGENTA), "rightmost recorded pixel survives upload")
		var short_bytes := PackedByteArray()
		short_bytes.resize((width - 1) * 750 * 4)
		clips[0]["frame_frames"] = [short_bytes]
		clips[0]["id"] = 10
		# A new ID forces validation instead of reusing an uploaded frame.
		playback.set("_clips", clips)
		_expect(not renderer.prepare_playback_frame(playback), "truncated payload rejected")
		playback.reset()
		capture.reset()
		await process_frame
	owner.queue_free()
	await process_frame
	if _failures.is_empty():
		print("stage1_playfield_width_highlight_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
