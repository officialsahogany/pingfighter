extends SceneTree

const Stage3ActorRenderer := preload(
	"res://scripts/stages/stage3/stage3_actor_renderer.gd"
)
const Stage3AliceBossState := preload(
	"res://scripts/stages/stage3/stage3_alice_boss_state.gd"
)
const Stage3TeddyBearBossState := preload(
	"res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd"
)

const VIEW_SIZE := Vector2i(1920, 1080)
const GAME_SIZE := Vector2(760.0, 750.0)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback22_kuromi_variants"
const VARIANT_SPECS := [
	{"id": "alice", "state": Stage3AliceBossState},
	{"id": "teddy_bear", "state": Stage3TeddyBearBossState},
]


class NullRenderer:
	extends RefCounted

	func draw(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		pass

	func reset() -> void:
		pass


class NullAliceMirrorPresentation:
	extends RefCounted

	func draw_background(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass

	func draw_boss_glow(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2,
		_after_boss: bool
	) -> void:
		pass

	func reset() -> void:
		pass


class CaptureCanvas:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("11131d"), true)
		var scale_factor := minf(
			(float(VIEW_SIZE.x) - 120.0) / GAME_SIZE.x,
			(float(VIEW_SIZE.y) - 80.0) / GAME_SIZE.y
		)
		var game_offset := (Vector2(VIEW_SIZE) - GAME_SIZE * scale_factor) * 0.5
		draw_rect(
			Rect2(game_offset - Vector2(18.0, 18.0), GAME_SIZE * scale_factor + Vector2(36.0, 36.0)),
			Color("5b3a50"),
			true
		)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * scale_factor)
		renderer.draw(self, context)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback22_stage3_kuromi_variants_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback22_stage3_kuromi_variants_visual_qa requires a Vulkan rendering device")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create Feedback22 Kuromi visual QA output directory")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	viewport.add_child(canvas)
	var actor_renderer := Stage3ActorRenderer.new()
	actor_renderer.player_renderer = NullRenderer.new()
	actor_renderer.boss_renderer = NullRenderer.new()
	actor_renderer.skill_effect_renderer = NullRenderer.new()
	actor_renderer.commando_firearm_renderer = NullRenderer.new()
	actor_renderer.alice_mirror_presentation = NullAliceMirrorPresentation.new()
	canvas.renderer = actor_renderer
	for spec_value in VARIANT_SPECS:
		var spec: Dictionary = spec_value
		var variant_id := str(spec.get("id", ""))
		var state_script: Script = spec.get("state", null)
		var state: Object = state_script.new()
		var update_context := {
			"current_stage": 3,
			"stage_boss_variant": variant_id,
			"player_score": 3,
			"player_pos": Vector2(302.0, 650.0),
			"player_paddle_size": Vector2(155.0, 50.0),
			"boss_draw_pos": Vector2(330.0, 30.0),
			"boss_pos": Vector2(330.0, 30.0),
			"boss_paddle_size": Vector2(100.0, 40.0),
			"boss_hitbox_height": 40.0,
		}
		state.handle_score_event("player", {"player_score": 3, "boss_score": 0}, {})
		for _step_index in range(30):
			state.update(0.05, update_context, {})
		var active_context: Dictionary = state.get_actor_draw_context(true)
		active_context.merge(update_context, false)
		active_context.merge({
			"width": GAME_SIZE.x,
			"height": GAME_SIZE.y,
			"stage3_emotional_phase": 2,
		}, true)
		if (
			not bool(active_context.get("stage3_kuromi_awakening", false))
			or not bool(active_context.get("stage3_kuromi_petrified", false))
			or float(active_context.get("stage3_kuromi_awakening_progress", 0.0)) < 0.45
		):
			_fail("%s did not produce the shared mid-awakening production context" % variant_id)
			return
		actor_renderer.reset()
		canvas.context = active_context
		var active_image := await _capture(viewport, canvas)
		var active_path := output_dir.path_join("%s_kuromi_awakening.png" % variant_id)
		if not _save_image(active_image, active_path):
			_fail("%s awakening capture failed" % variant_id)
			return
		print("[Feedback22KuromiVariantsVisualQA] evidence=%s" % active_path)
		state.reset()
		var reset_context: Dictionary = state.get_actor_draw_context(true)
		reset_context.merge(update_context, false)
		reset_context.merge({
			"width": GAME_SIZE.x,
			"height": GAME_SIZE.y,
			"stage3_emotional_phase": 2,
		}, true)
		if (
			bool(reset_context.get("stage3_kuromi_awakening", true))
			or bool(reset_context.get("stage3_kuromi_awakened", true))
			or not (reset_context.get("stage3_kuromi_crack_particles", []) as Array).is_empty()
		):
			_fail("%s reset left Kuromi awakening residue" % variant_id)
			return
		actor_renderer.reset()
		canvas.context = reset_context
		var reset_image := await _capture(viewport, canvas)
		var reset_path := output_dir.path_join("%s_after_match_reset.png" % variant_id)
		if not _save_image(reset_image, reset_path):
			_fail("%s reset capture failed" % variant_id)
			return
		print("[Feedback22KuromiVariantsVisualQA] evidence=%s" % reset_path)
		var delta := _image_difference(active_image, reset_image)
		print("feedback22_kuromi_pixel_delta: variant=%s awakening_vs_reset=%.6f" % [
			variant_id,
			delta,
		])
		if delta < 0.035:
			_fail("%s awakening frame was not materially distinct from reset" % variant_id)
			return
	print("feedback22_stage3_kuromi_variants_visual_qa: variants=alice,teddy_bear route=stage3_actor_renderer")
	print("feedback22_stage3_kuromi_variants_visual_qa: ok")
	actor_renderer.reset()
	canvas.renderer = null
	canvas.context.clear()
	get_root().remove_child(viewport)
	viewport.free()
	actor_renderer = null
	canvas = null
	await process_frame
	await process_frame
	quit(0)


func _capture(viewport: SubViewport, canvas: CanvasItem) -> Image:
	canvas.queue_redraw()
	for _frame_index in range(5):
		await process_frame
	return viewport.get_texture().get_image()


func _save_image(image: Image, path: String) -> bool:
	return (
		image != null
		and not image.is_empty()
		and image.get_size() == VIEW_SIZE
		and image.save_png(path) == OK
	)


func _image_difference(first: Image, second: Image) -> float:
	if first == null or second == null or first.get_size() != second.get_size():
		return 1.0
	var total := 0.0
	var samples := 0
	for y in range(0, first.get_height(), 8):
		for x in range(0, first.get_width(), 8):
			var left := first.get_pixel(x, y)
			var right := second.get_pixel(x, y)
			total += absf(left.r - right.r)
			total += absf(left.g - right.g)
			total += absf(left.b - right.b)
			samples += 3
	return total / float(maxi(1, samples))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
