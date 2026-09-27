extends SceneTree

const VariantRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")
const SpriteRenderer := preload("res://scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd")
const VIEW_SIZE := Vector2i(1920, 1080)
const GAME_SCALE := 1080.0 / 750.0
# Overview pose per motion, as progress through that sheet's declared cells.
const OVERVIEW_PROGRESS := {
	"hit": 0.53, "mirror_cast": 0.5, "rabbit_cast": 0.9, "turn": 0.3, "victory": 0.7,
	"defeat": 0.6, "defeat_slump": 0.99, "defeat_loop": 0.5, "victory_loop": 0.5,
}

class CaptureCanvas:
	extends Node2D
	var callback: Callable
	func _draw() -> void:
		callback.call(self)

var _renderer: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _mode := "overview"
var _output_dir := ""
var _motion := "idle"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("Oktoseonja QA requires a real Vulkan window")
		return
	_output_dir = "res://.godot/codex_captures/oktoseonja_sprite_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))
	_renderer = VariantRenderer.new()
	var step := 0
	while not _renderer.prewarm_assets_step() and step < 256:
		step += 1
		await process_frame
	var sprite: Object = _renderer.oktoseonja_sprite_renderer
	var prepared: Dictionary = sprite.textures.duplicate()
	if prepared.size() != SpriteRenderer.MOTIONS.size() or not sprite.is_ready():
		_fail("production sheet prewarm incomplete")
		return
	var imported := 0
	for texture in prepared.values():
		if texture is CompressedTexture2D:
			imported += 1
	print("[OktoseonjaSprite] cold_prewarm_usec=%d imported=%d/%d" % [sprite.prewarm_usec, imported, prepared.size()])
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_canvas.callback = Callable(self, "_draw_capture")
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_viewport.add_child(_canvas)
	var screen := TextureRect.new()
	screen.texture = _viewport.get_texture()
	screen.size = Vector2(VIEW_SIZE)
	get_root().add_child(screen)
	if OS.get_cmdline_user_args().has("--oktoseonja-sprite-revert-fixture"):
		sprite.textures = {}
	var positive := await _capture("01_motion_production_overview.png")
	sprite.textures = {}
	var fallback := await _capture("02_missing_texture_fallback.png")
	var changed := _different_pixels(positive, fallback)
	print("[OktoseonjaSprite] bitmap_vs_fallback_changed_pixels=%d" % changed)
	if changed < 6000:
		_fail("production facade did not draw the motion bitmaps")
		return
	sprite.textures = prepared
	_mode = "frames"
	for motion in SpriteRenderer.MOTIONS:
		_motion = motion
		await _capture("frames_" + motion + ".png")
	_mode = "battle"
	await _capture("03_battle_home_scale.png")
	_mode = "battle_stun"
	await _capture("05_battle_home_stun.png")
	_mode = "soul"
	await _capture("04_soul_body_route.png")
	var total_frames := 0
	for motion in SpriteRenderer.MOTIONS:
		total_frames += int(sprite.frame_count(motion))
	print("[OktoseonjaSprite] renderer=vulkan resolution=1920x1080 motions=%d frames=%d" % [SpriteRenderer.MOTIONS.size(), total_frames])
	print("[OktoseonjaSprite] captures=" + ProjectSettings.globalize_path(_output_dir))
	print("stage3_oktoseonja_sprite_visual_qa: ok")
	_renderer = null
	quit(0)


func _capture(filename: String) -> Image:
	_canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var captured := _viewport.get_texture().get_image()
	if captured == null or captured.get_size() != VIEW_SIZE:
		_fail("missing 1920x1080 framebuffer")
		return Image.new()
	if captured.save_png(_output_dir.path_join(filename)) != OK:
		_fail("could not save " + filename)
	return captured


func _draw_capture(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color8(25, 39, 43))
	if _mode in ["battle", "battle_stun", "soul"]:
		var offset := Vector2((1920.0 - 760.0 * GAME_SCALE) * 0.5, 0.0)
		canvas.draw_set_transform(offset, 0.0, Vector2.ONE * GAME_SCALE)
		var context := _context("stun" if _mode == "battle_stun" else "idle", 2, Vector2(330, 25))
		context["boss_soul_snapshot"] = _mode == "soul"
		_renderer.draw(canvas, context)
		# The same production body at inspection zoom, below the playfield home band.
		canvas.draw_set_transform(Vector2(-560, 300), 0.0, Vector2.ONE * 4.0)
		_renderer.draw(canvas, context)
	else:
		var overview := _mode == "overview"
		var sprite: Object = _renderer.oktoseonja_sprite_renderer
		var count: int = SpriteRenderer.MOTIONS.size() if overview else int(sprite.frame_count(_motion))
		# 14 motions in two overview rows; up to 40 cells in five frame rows.
		var columns := 7 if overview else 8
		var column_width := 270.0 if overview else 238.0
		for index in range(count):
			var row := floori(float(index) / float(columns))
			var offset := Vector2(20.0 + float(index % columns) * column_width, 20.0 + float(row) * (520.0 if overview else 212.0))
			canvas.draw_set_transform(offset, 0.0, Vector2.ONE * (1.9 if overview else 1.4))
			var motion: String = SpriteRenderer.MOTIONS[index] if overview else _motion
			var frame := index
			if overview:
				var cells := int(sprite.frame_count(motion))
				frame = mini(cells - 1, int(float(OVERVIEW_PROGRESS.get(motion, 0.34)) * cells))
			_renderer.draw(canvas, _context(motion, frame, Vector2(30, 25)))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _context(motion: String, frame: int, pos: Vector2) -> Dictionary:
	# Select one declared cell through the same elapsed-time / progress keys the
	# production owners publish, so every cell of every sheet is reachable.
	var cells := int(SpriteRenderer.MOTION_GRIDS[motion].z)
	var progress := (float(frame) + 0.25) / float(cells)
	var cycle := float(SpriteRenderer.LOOP_CYCLE_SEC.get(motion, 1.0))
	var loop_elapsed := (float(frame) + 0.5) / float(cells) * cycle
	var once_sec: Dictionary = SpriteRenderer.ONCE_SEC
	var once := float(once_sec.get(motion, once_sec["victory"]))
	var burst := float(once_sec["victory"])
	var sit := float(once_sec["defeat_slump"])
	var slump := float(SpriteRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC)
	var context := {"current_stage": 3, "stage_boss_variant": "alice", "boss_pos": pos,
		"boss_draw_pos": pos, "boss_paddle_size": Vector2(100, 40),
		"oktoseonja_loop_motion": motion, "oktoseonja_loop_elapsed": loop_elapsed}
	match motion:
		"victory":
			context["boss_victory_active"] = true
			context["boss_result_elapsed"] = progress * once
		"victory_loop":
			context["boss_victory_active"] = true
			context["boss_result_elapsed"] = burst + loop_elapsed
		"defeat":
			context["boss_defeat_active"] = true
			context["boss_result_elapsed"] = progress * once
		"defeat_slump":
			context["boss_defeat_active"] = true
			context["boss_result_elapsed"] = slump + progress * once
		"defeat_loop":
			context["boss_defeat_active"] = true
			context["boss_result_elapsed"] = slump + sit + loop_elapsed
		"dash_left", "dash_right":
			context["boss_dash_active"] = true
			context["boss_dash_direction"] = -1 if motion == "dash_left" else 1
			context["boss_dash_progress"] = progress
		"walk":
			context["oktoseonja_loop_motion"] = "walk_right"
		"hit":
			context["boss_hit_active"] = true
			context["boss_hit_progress"] = progress
		"turn":
			context["oktoseonja_turn_active"] = true
			context["oktoseonja_turn_progress"] = progress
		"mirror_cast":
			context["oktoseonja_mirror_cast_progress"] = progress
		"rabbit_cast":
			context["stage3_alice_rabbit_windup_ratio"] = 1.0 - progress
		"stun":
			context["active_item_boss_stun_active"] = true
			context["oktoseonja_stun_elapsed"] = loop_elapsed
			# The reverse pixel comparison excludes time-dependent status decoration.
			context["active_item_boss_stun_stars_suppressed"] = _mode == "overview"
	return context


func _different_pixels(first: Image, second: Image) -> int:
	if first.get_size() != second.get_size():
		return 0
	var changed := 0
	var first_bytes := first.get_data()
	var second_bytes := second.get_data()
	var channels := int(float(first_bytes.size()) / float(VIEW_SIZE.x * VIEW_SIZE.y))
	for offset in range(0, first_bytes.size(), channels):
		if first_bytes[offset] != second_bytes[offset] or first_bytes[offset + 1] != second_bytes[offset + 1] or first_bytes[offset + 2] != second_bytes[offset + 2]:
			changed += 1
	return changed


func _fail(message: String) -> void:
	push_error(message)
	_renderer = null
	quit(1)
