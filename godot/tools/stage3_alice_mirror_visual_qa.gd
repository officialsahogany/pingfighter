extends SceneTree

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/stage3_alice_mirror_al1"
const BACKGROUND := Color("11151f")
const CAPTURE_SPECS := [
	{"name": "off_before", "active": false, "ratio": 0.0, "phase": 0.0, "banner": 0.0, "speech": 0.0},
	{"name": "00_activation_moment", "active": true, "ratio": 0.06, "phase": 1.8, "banner": 0.82, "speech": 1.97},
	{"name": "01_just_after", "active": true, "ratio": 0.50, "phase": 15.0, "banner": 0.60, "speech": 1.75},
	{"name": "02_sustain", "active": true, "ratio": 1.0, "phase": 90.0, "banner": 0.0, "speech": 0.50},
	{"name": "control_glow_off", "active": true, "ratio": 1.0, "phase": 90.0, "banner": 0.0, "speech": 0.50, "suppress_glow": true},
	{"name": "03_pre_release", "active": true, "ratio": 0.06, "phase": 178.2, "banner": 0.0, "speech": 0.0},
	{"name": "off_after_expiry", "active": false, "ratio": 0.0, "phase": 180.0, "banner": 0.0, "speech": 0.0},
]


class NoopRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2 = Vector2.ZERO, _perf_logger: Object = null) -> void:
		pass


class AliceQaPlayfieldRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2 = Vector2.ZERO, _perf_logger: Object = null) -> void:
		canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("182335"), true)
		canvas.draw_rect(Rect2(36.0, 158.0, 74.0, 118.0), Color("d75d70"), true)
		canvas.draw_circle(Vector2(610.0, 570.0), 42.0, Color("5b8fd8"))
		canvas.draw_rect(Rect2(118.0, 638.0, 230.0, 20.0), Color("28445e"), true)


class AliceQaPlayerRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
		var pos: Vector2 = context.get("player_pos", Vector2(302.5, 680.0))
		var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
		canvas.draw_rect(Rect2(pos + shake_offset, size), Color("a8e6ff"), true)


class MirrorOwner:
	extends RefCounted

	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := false


class MirrorCaptureCanvas:
	extends Node2D

	var renderer: Object
	var mirror_owner := MirrorOwner.new()
	var suppress_glow := false
	var context: Dictionary = {}
	var surface: Dictionary = {
		"width": 760.0,
		"height": 750.0,
		"render_scale": 1.0,
		"game_offset": Vector2.ZERO,
		"shake_offset": Vector2.ZERO,
	}

	func _init(value: Object) -> void:
		renderer = value

	func sync_spec(spec: Dictionary) -> void:
		mirror_owner.stage3_alice_mirror_active = bool(spec.get("active", false))
		suppress_glow = bool(spec.get("suppress_glow", false))
		context = {
			"current_stage": 3,
			"stage_boss_variant": "alice",
			"stage3_alice_mirror_active": mirror_owner.stage3_alice_mirror_active,
			"stage3_alice_mirror_ratio": float(spec.get("ratio", 0.0)),
			"stage3_alice_mirror_phase": float(spec.get("phase", 0.0)),
			"stage3_alice_mirror_banner_timer": float(spec.get("banner", 0.0)),
			"stage3_alice_mirror_speech_timer": float(spec.get("speech", 0.0)),
			"stage3_alice_mirror_activation_serial": 1,
			"stage3_alice_mirror_dialogue_index": 0,
			"stage3_alice_mirror_banner_text": "경화수월!",
			"stage3_alice_mirror_speech_text": "경화수월의 경지로 들라..",
			"width": 760.0,
			"height": 750.0,
			"game_offset": Vector2.ZERO,
			"render_scale": 1.0,
			"shake_offset": Vector2.ZERO,
			"boss_pos": Vector2(330.0, 25.0),
			"boss_draw_pos": Vector2(330.0, 25.0),
			"boss_paddle_size": Vector2(100.0, 40.0),
			"boss_paddle_width": 100.0,
			"boss_hitbox_height": 40.0,
			"player_pos": Vector2(96.0, 580.0),
			"player_paddle_size": Vector2(155.0, 50.0),
			"ball_pos": Vector2(445.0, 430.0),
			"ball_size": 28.6,
		}
		surface["context_owner"] = mirror_owner
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
		var transform: Dictionary = BattleSceneDrawer.new()._resolve_playfield_transform(surface)
		draw_set_transform(
			transform.get("origin", Vector2.ZERO),
			0.0,
			transform.get("scale", Vector2.ONE)
		)
		if suppress_glow:
			renderer.playfield_renderer.draw(self, context, Vector2.ZERO)
			renderer.alice_mirror_presentation.draw_background(self, context)
			renderer.skill_effect_renderer.draw(self, context, Vector2.ZERO)
			renderer.player_renderer.draw(self, context, Vector2.ZERO)
			renderer.variant_boss_renderer.draw(self, context, Vector2.ZERO)
			renderer.commando_firearm_renderer.draw(self, context, Vector2.ZERO)
		else:
			renderer.draw(self, context)
		renderer.draw_stage_foreground_overlay(self, context)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		renderer.draw_stage_post_playfield(self, context, surface)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("stage3_alice_mirror_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("stage3_alice_mirror_visual_qa requires a Vulkan rendering device")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create Alice mirror visual QA output directory")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var renderer := Stage3ActorRenderer.new()
	renderer.playfield_renderer = AliceQaPlayfieldRenderer.new()
	renderer.player_renderer = AliceQaPlayerRenderer.new()
	renderer.boss_renderer = NoopRenderer.new()
	renderer.skill_effect_renderer = NoopRenderer.new()
	renderer.commando_firearm_renderer = NoopRenderer.new()
	renderer.prewarm_assets()
	var canvas := MirrorCaptureCanvas.new(renderer)
	viewport.add_child(canvas)
	var images: Dictionary = {}
	for spec_value in CAPTURE_SPECS:
		var spec: Dictionary = spec_value
		canvas.sync_spec(spec)
		for _frame_index in range(4):
			await process_frame
		var image := viewport.get_texture().get_image()
		var name := str(spec.get("name", "capture"))
		var output_path := output_dir.path_join("%s.png" % name)
		if image == null or image.is_empty() or image.save_png(output_path) != OK:
			_fail("Alice mirror visual QA capture failed: %s" % output_path)
			return
		images[name] = image
		print("[Stage3AliceMirrorVisualQA] evidence=%s" % output_path)
	if _image_difference(images["off_before"], images["02_sustain"]) < 0.10:
		_fail("active mirror background/overlay did not materially replace the off frame")
		return
	if _image_difference(images["off_before"], images["off_after_expiry"]) > 0.004:
		_fail("Alice mirror background or overlay remained after expiry")
		return
	var sustain_luma := _average_luma(images["02_sustain"])
	var activation_luma := _average_luma(images["00_activation_moment"])
	var just_after_luma := _average_luma(images["01_just_after"])
	var pre_release_luma := _average_luma(images["03_pre_release"])
	if (
		activation_luma <= just_after_luma + 0.08
		or just_after_luma <= sustain_luma + 0.08
	):
		_fail("entry ratio did not produce a monotonic 0.5-second white/cyan flip fade")
		return
	if pre_release_luma <= sustain_luma + 0.08:
		_fail("release ratio did not produce the expected white/cyan flip cover")
		return
	if absf(pre_release_luma - activation_luma) > 0.08:
		_fail("entry and pre-release snapshots at equal ratio must read as equivalent flip flashes")
		return
	var paddle_color := Color("a8e6ff")
	var off_paddle_x := _color_centroid_x(images["off_before"], paddle_color)
	var active_paddle_x := _color_centroid_x(images["02_sustain"], paddle_color)
	if off_paddle_x >= VIEW_SIZE.x * 0.5 or active_paddle_x <= VIEW_SIZE.x * 0.5:
		_fail("production playfield transform did not visibly move the asymmetric paddle across the mirror axis")
		return
	var boss_roi := Rect2i(290, 0, 180, 180)
	if _average_luma_roi(images["02_sustain"], boss_roi) <= _average_luma_roi(images["control_glow_off"], boss_roi) + 0.006:
		_fail("active Alice boss did not gain the white 40..80 glow pulse")
		return
	print("stage3_alice_mirror_visual_qa: ok")
	quit(0)


func _image_difference(a: Image, b: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(0, VIEW_SIZE.y, 5):
		for x in range(0, VIEW_SIZE.x, 5):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			samples += 3
	return total / maxf(1.0, float(samples))


func _average_luma(image: Image) -> float:
	return _average_luma_roi(image, Rect2i(Vector2i.ZERO, VIEW_SIZE))


func _average_luma_roi(image: Image, roi: Rect2i) -> float:
	var total := 0.0
	var samples := 0
	for y in range(roi.position.y, roi.end.y, 4):
		for x in range(roi.position.x, roi.end.x, 4):
			var color := image.get_pixel(x, y)
			total += color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
			samples += 1
	return total / maxf(1.0, float(samples))


func _color_centroid_x(image: Image, target: Color) -> float:
	var total_x := 0.0
	var samples := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var color := image.get_pixel(x, y)
			if (
				absf(color.r - target.r) <= 0.04
				and absf(color.g - target.g) <= 0.04
				and absf(color.b - target.b) <= 0.04
			):
				total_x += float(x)
				samples += 1
	if samples <= 0:
		return -1.0
	return total_x / float(samples)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
