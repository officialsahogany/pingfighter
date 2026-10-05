extends SceneTree

const BossRenderer := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
const FIELD_TEXTURE_PATH := "res://assets/sprites/hud/stage7_mukseon_center_field_hwangyeok_v1.png"
const VIEW_SIZE := Vector2i(1920, 1080)
const GAME_SCALE := 1080.0 / 750.0
const FIELD_WIDTH := 1334.0
# Overview cell per motion, as progress through that sheet's declared cells.
const OVERVIEW_PROGRESS := {
	"hit": 0.48, "cast_shuriken": 0.5, "cast_clone": 0.4, "dash_left": 0.5, "dash_right": 0.5,
	"turn": 0.45, "victory": 0.9, "defeat": 0.8, "defeat_slump": 0.99, "defeat_loop": 0.5,
	"victory_loop": 0.5, "stun": 0.3,
}

class CaptureCanvas:
	extends Node2D
	var callback: Callable
	func _draw() -> void:
		callback.call(self)

var _renderer: Object
var _field: Texture2D
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _mode := "overview"
var _output_dir := ""
var _motion := "idle"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("Mukseon QA requires a real Vulkan window")
		return
	_output_dir = "res://.godot/codex_captures/mukseon_sprite_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))
	_renderer = BossRenderer.new()
	var started := Time.get_ticks_usec()
	var step := 0
	while not _renderer.prewarm_assets_step() and step < 64:
		step += 1
		await process_frame
	var prepared: Dictionary = (_renderer.get("_textures") as Dictionary).duplicate()
	if prepared.size() != BossRenderer.PREWARM_TEXTURE_KEYS.size():
		_fail("production sheet prewarm incomplete")
		return
	var imported := 0
	for texture in prepared.values():
		if texture is CompressedTexture2D:
			imported += 1
	print("[MukseonSprite] cold_prewarm_usec=%d imported=%d/%d" % [Time.get_ticks_usec() - started, imported, prepared.size()])
	if imported != prepared.size():
		_fail("every Mukseon sheet should be the imported BPTC texture")
		return
	_field = load(FIELD_TEXTURE_PATH) as Texture2D
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_canvas.callback = Callable(self, "_draw_capture")
	_viewport.add_child(_canvas)
	var screen := TextureRect.new()
	screen.texture = _viewport.get_texture()
	screen.size = Vector2(VIEW_SIZE)
	get_root().add_child(screen)
	var positive := await _capture("01_motion_overview.png")
	_renderer.set("_textures", {})
	var fallback := await _capture("02_missing_texture_reverse.png")
	var changed := _different_pixels(positive, fallback)
	print("[MukseonSprite] bitmap_vs_missing_changed_pixels=%d" % changed)
	if changed < 6000:
		_fail("the overview did not draw the motion bitmaps")
		return
	_renderer.set("_textures", prepared)
	_mode = "frames"
	var total_cells := 0
	for motion in BossRenderer.PREWARM_TEXTURE_KEYS:
		_motion = str(motion)
		var grid: Vector3i = BossRenderer.MOTION_GRIDS[_motion]
		total_cells += grid.z
		await _capture("frames_" + _motion + ".png")
	_mode = "battle"
	await _capture("03_battle_home_scale.png")
	_mode = "battle_stun"
	await _capture("04_battle_home_stun.png")
	print("[MukseonSprite] renderer=vulkan resolution=1920x1080 motions=%d cells=%d" % [BossRenderer.PREWARM_TEXTURE_KEYS.size(), total_cells])
	print("[MukseonSprite] captures=" + ProjectSettings.globalize_path(_output_dir))
	print("stage7_mukseon_sprite_visual_qa: ok")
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
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color8(30, 26, 34))
	if _mode in ["battle", "battle_stun"]:
		# The desktop Stage 7 field at 1920x1080: 1334x750 game px scaled to the window height.
		var offset := Vector2((1920.0 - FIELD_WIDTH * GAME_SCALE) * 0.5, 0.0)
		canvas.draw_set_transform(offset, 0.0, Vector2.ONE * GAME_SCALE)
		if _field != null:
			canvas.draw_texture_rect(_field, Rect2(Vector2.ZERO, Vector2(FIELD_WIDTH, 750.0)), false)
		var context := {"width": FIELD_WIDTH, "boss_pos": Vector2(FIELD_WIDTH * 0.5 - 50.0, 25.0), "boss_paddle_size": Vector2(100, 40)}
		if _mode == "battle_stun":
			context["active_item_boss_stun_active"] = true
		_renderer.draw(canvas, context, Vector2.ZERO)
		# The same production body at inspection zoom in the lower part of the frame.
		canvas.draw_set_transform(Vector2(-1168, 372), 0.0, Vector2.ONE * 4.0)
		_renderer.draw(canvas, context, Vector2.ZERO)
	else:
		var overview := _mode == "overview"
		var keys: Array = BossRenderer.PREWARM_TEXTURE_KEYS
		var motion_grid: Vector3i = BossRenderer.MOTION_GRIDS[_motion]
		var count: int = keys.size() if overview else motion_grid.z
		var columns := 7 if overview else 9
		var column_width := 270.0 if overview else 210.0
		var row_height := 520.0 if overview else 200.0
		for index in range(count):
			var row := floori(float(index) / float(columns))
			var offset := Vector2(20.0 + float(index % columns) * column_width, 30.0 + float(row) * row_height)
			canvas.draw_set_transform(offset, 0.0, Vector2.ONE * (1.9 if overview else 1.25))
			var motion: String = str(keys[index]) if overview else _motion
			var frame := index
			if overview:
				var cell_grid: Vector3i = BossRenderer.MOTION_GRIDS[motion]
				var cells := cell_grid.z
				frame = mini(cells - 1, int(float(OVERVIEW_PROGRESS.get(motion, 0.34)) * cells))
			var centre := Vector2(70.0, 120.0)
			_renderer.call("_draw_sprite_pose", canvas, {"key": motion, "frame": frame}, {}, centre, BossRenderer.DRAW_SIZE)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
