extends SceneTree

# 1층 포도대장 칠한 치비 고프레임 실창 QA (2026-10-08, docs/sprites/stage1_pododaejang.md).
# Vulkan 1920x1080 에서 15장 모든 칸, 모션 개요, 실제 1층 보스 렌더러로 1층 바닥 위 정지·포승줄 던지기·
# 포승줄 당기기·포졸 부르기·스턴·승리 웃음을 게임 배율과 4배 확대로 찍는다.
# 실행: ./tools/run_stage1_pododaejang_sprite_visual_qa.ps1

const Highframe := preload("res://scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd")
const BossRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const FIELD_TEXTURE_PATH := "res://assets/sprites/stage1/stage1_center_background_araul_flat_v2.png"
const VIEW_SIZE := Vector2i(1920, 1080)
const GAME_SCALE := 1080.0 / 750.0
const FIELD_WIDTH := 1334.0
# Overview cell per motion, as progress through that sheet's declared cells.
const OVERVIEW_PROGRESS := {
	"hit": 0.4, "rope_throw": 0.55, "rope_haul": 0.4, "summon": 0.4, "dash_left": 0.5, "dash_right": 0.5,
	"turn": 0.5, "victory": 0.9, "defeat": 0.5, "defeat_slump": 0.99, "defeat_loop": 0.5, "victory_loop": 0.5,
	"stun": 0.3,
}
const BATTLE_POSES := ["idle", "rope_throw", "rope_haul", "summon", "stun", "victory"]

class CaptureCanvas:
	extends Node2D
	var callback: Callable
	func _draw() -> void:
		callback.call(self)

var _renderer: Highframe
var _boss: BossRenderer
var _field: Texture2D
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _mode := "overview"
var _output_dir := ""
var _motion := "idle"
var _textures: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("Pododaejang QA requires a real Vulkan window")
		return
	_output_dir = "res://.godot/codex_captures/pododaejang_sprite_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))
	_renderer = Highframe.new()
	var started := Time.get_ticks_usec()
	var step := 0
	while not _renderer.prewarm_assets_step() and step < 64:
		step += 1
		await process_frame
	_textures = (_renderer.get("_textures") as Dictionary).duplicate()
	if _textures.size() != Highframe.POSE_KEYS.size():
		_fail("production sheet prewarm incomplete")
		return
	var imported := 0
	for texture in _textures.values():
		if texture is CompressedTexture2D:
			imported += 1
	print("[PododaejangSprite] cold_prewarm_usec=%d imported=%d/%d" % [Time.get_ticks_usec() - started, imported, _textures.size()])
	if imported != _textures.size():
		_fail("every Pododaejang sheet should be the imported BPTC texture")
		return
	_boss = BossRenderer.new()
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
	var saved := _textures
	_textures = {}
	var fallback := await _capture("02_missing_texture_reverse.png")
	_textures = saved
	var changed := _different_pixels(positive, fallback)
	print("[PododaejangSprite] bitmap_vs_missing_changed_pixels=%d" % changed)
	if changed < 6000:
		_fail("the overview did not draw the motion bitmaps")
		return
	_mode = "frames"
	var total_cells := 0
	for motion in Highframe.POSE_KEYS:
		_motion = str(motion)
		var grid: Vector3i = Highframe.MOTION_GRIDS[_motion]
		total_cells += grid.z
		await _capture("frames_" + _motion + ".png")
	for pose in BATTLE_POSES:
		_mode = "battle_" + str(pose)
		await _capture("03_battle_%s.png" % str(pose))
	print("[PododaejangSprite] renderer=vulkan resolution=1920x1080 motions=%d cells=%d" % [Highframe.POSE_KEYS.size(), total_cells])
	print("[PododaejangSprite] captures=" + ProjectSettings.globalize_path(_output_dir))
	print("stage1_pododaejang_sprite_visual_qa: ok")
	_renderer = null
	_boss = null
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


func _battle_context(pose: String) -> Dictionary:
	var context := {
		"current_stage": 1, "stage1_boss_variant": "podo",
		"width": FIELD_WIDTH, "height": 750.0,
		"boss_pos": Vector2(FIELD_WIDTH * 0.5 - 50.0, Policy.get_boss_lane_y(FIELD_WIDTH)),
		"boss_paddle_size": Vector2(100, 40), "boss_hitbox_height": 40.0,
		"boss_sprite_draw_size": Highframe.DRAW_SIZE, "boss_visual_center_y_offset": Highframe.VISUAL_CENTER_Y_OFFSET,
	}
	match pose:
		"rope_throw":
			context["stage1_pododaejang_arrest_rope_active"] = true
			context["stage1_pododaejang_arrest_rope_throw_progress"] = 0.4
		"rope_haul":
			context["stage1_pododaejang_arrest_rope_bound_visual_active"] = true
		"summon":
			context["boss_patrol_guards_summon_active"] = true
			context["boss_patrol_guards_summon_progress"] = 0.5
		"stun":
			context["active_item_boss_stun_active"] = true
		"victory":
			context["boss_victory_active"] = true
			context["boss_result_elapsed"] = 2.0
	return context


func _draw_capture(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color8(30, 26, 34))
	if _mode.begins_with("battle_"):
		var pose := _mode.trim_prefix("battle_")
		var context := _battle_context(pose)
		# The desktop Stage 1 field at 1920x1080: 1334x750 game px scaled to the window height.
		var offset := Vector2((1920.0 - FIELD_WIDTH * GAME_SCALE) * 0.5, 0.0)
		canvas.draw_set_transform(offset, 0.0, Vector2.ONE * GAME_SCALE)
		if _field != null:
			canvas.draw_texture_rect(_field, Rect2(Vector2.ZERO, Vector2(FIELD_WIDTH, 750.0)), false)
		_boss.draw(canvas, context, Vector2.ZERO)
		# The same production body at inspection zoom in the lower part of the frame.
		canvas.draw_set_transform(Vector2(-1720, 380), 0.0, Vector2.ONE * 4.0)
		_boss.draw(canvas, context, Vector2.ZERO)
	else:
		var overview := _mode == "overview"
		var keys: Array = Highframe.POSE_KEYS
		var motion_grid: Vector3i = Highframe.MOTION_GRIDS[_motion]
		var count: int = keys.size() if overview else motion_grid.z
		var columns := 8 if overview else 9
		var column_width := 236.0 if overview else 210.0
		var row_height := 520.0 if overview else 200.0
		for index in range(count):
			var row := floori(float(index) / float(columns))
			var offset := Vector2(20.0 + float(index % columns) * column_width, 30.0 + float(row) * row_height)
			canvas.draw_set_transform(offset, 0.0, Vector2.ONE * (1.7 if overview else 1.25))
			var motion: String = str(keys[index]) if overview else _motion
			var frame := index
			if overview:
				var cells: int = (Highframe.MOTION_GRIDS[motion] as Vector3i).z
				frame = mini(cells - 1, int(float(OVERVIEW_PROGRESS.get(motion, 0.34)) * cells))
			var feet := Vector2(70.0, 140.0)
			var texture: Texture2D = _textures.get(motion, null)
			if texture == null:
				canvas.draw_rect(Rect2(feet - Vector2(40.0, 100.0), Vector2(80.0, 100.0)), Color(0.47, 0.67, 1.0, 0.92))
			else:
				canvas.draw_texture_rect_region(texture, Highframe.cell_target_rect(feet), _renderer.call("_get_cell_rect", motion, frame))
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
	_boss = null
	quit(1)
