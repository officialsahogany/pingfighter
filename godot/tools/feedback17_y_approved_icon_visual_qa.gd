extends SceneTree

const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const CharacterInfoOverlayTextureDrawer := preload(
	"res://scripts/hud/character_info_overlay_texture_drawer.gd"
)
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)

const VIEW_SIZE := Vector2i(720, 300)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback17_y_approved_icons"
const OUTPUT_NAME := "banana_master_perk_grid_720x300.png"
const CELL_SIZE := 92.0
const CELL_GAP := 12.0
const CELL_START := Vector2(58.0, 104.0)


class TrackingIconRenderer:
	extends RefCounted

	var production: Object = RuntimePerkIconRenderer.new()
	var banana_calls := 0
	var banana_drawn := false

	func begin_frame() -> void:
		banana_calls = 0
		banana_drawn = false

	func draw_icon(
		canvas: CanvasItem,
		skill_id: String,
		rect: Rect2,
		alpha: float = 1.0,
		active: bool = true
	) -> bool:
		var drawn := bool(production.draw_icon(canvas, skill_id, rect, alpha, active))
		if skill_id == "banana_master":
			banana_calls += 1
			banana_drawn = drawn
		return drawn


class PerkGridCanvas:
	extends Node2D

	var icon_renderer := TrackingIconRenderer.new()
	var banana_rect := Rect2()
	var draw_count := 0
	var rim_pass_count := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.035, 0.045, 0.07))
		draw_rect(Rect2(26.0, 28.0, 668.0, 240.0), Color(0.075, 0.065, 0.055, 0.98))
		draw_rect(Rect2(34.0, 36.0, 652.0, 224.0), Color(0.055, 0.07, 0.09, 0.98))
		var cell_rects: Array[Rect2] = []
		var icon_rects: Array[Rect2] = []
		var centers: Array[float] = []
		var level_ys: Array[float] = []
		for index in range(6):
			var cell := Rect2(
				CELL_START + Vector2(float(index) * (CELL_SIZE + CELL_GAP), 0.0),
				Vector2.ONE * CELL_SIZE
			)
			cell_rects.append(cell)
			icon_rects.append(cell.grow(-3.0))
			centers.append(cell.get_center().x)
			level_ys.append(cell.end.y - 4.0)
		banana_rect = icon_rects[0]
		var visible_indices: Array[int] = [0, 1, 2, 3, 4, 5]
		var draw_ids: Array[String] = [
			"banana_master",
			"",
			"",
			"",
			"",
			"",
		]
		var draw_colors: Array[Color] = []
		var border_colors: Array[Color] = []
		var hover_colors: Array[Color] = []
		var empty_texts: Array[String] = []
		for index in range(6):
			draw_colors.append(Color(0.82, 0.68, 0.35))
			border_colors.append(Color(0.88, 0.68, 0.26, 0.95))
			hover_colors.append(Color(1.0, 0.84, 0.38, 1.0))
			empty_texts.append("")
		icon_renderer.begin_frame()
		CharacterInfoOverlayTextureDrawer.set_mugong_seal_rim_trace_enabled_for_tests(true)
		CharacterInfoOverlayPerkPresenter.draw_grid_cells(
			self,
			ThemeDB.fallback_font,
			{},
			visible_indices,
			-1,
			icon_renderer,
			true,
			cell_rects,
			icon_rects,
			centers,
			level_ys,
			draw_ids,
			draw_colors,
			border_colors,
			hover_colors,
			empty_texts,
			draw_colors,
			empty_texts,
			empty_texts,
			empty_texts,
			{},
			64,
			24,
			Color(0.065, 0.075, 0.085, 0.98),
			Callable(),
			Callable(),
			Callable(self, "_draw_text_centered_xy"),
			Callable()
		)
		rim_pass_count = (
			CharacterInfoOverlayTextureDrawer
			.get_mugong_seal_rim_draw_count_for_tests()
		)
		CharacterInfoOverlayTextureDrawer.set_mugong_seal_rim_trace_enabled_for_tests(false)
		draw_count += 1

	func _draw_text_centered_xy(
		canvas: CanvasItem,
		font: Font,
		text: String,
		center_x: float,
		center_y: float,
		size: int,
		color: Color
	) -> void:
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
		canvas.draw_string(
			font,
			Vector2(center_x - text_size.x * 0.5, center_y + text_size.y * 0.34),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			size,
			color
		)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := PerkGridCanvas.new()
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("perk grid capture was empty")
		return
	if canvas.draw_count <= 0:
		_fail("production perk-grid presenter was not invoked from CanvasItem._draw")
		return
	if canvas.icon_renderer.banana_calls != 1 or not canvas.icon_renderer.banana_drawn:
		_fail("Banana Master did not use its approved production PNG")
		return
	if canvas.rim_pass_count != 7:
		_fail("Banana Master must receive one underlay and one foreground rim")
		return
	var yellow_pixels := _count_band(image, canvas.banana_rect, 0.72, 1.0, 0.48, 1.0, 0.0, 0.42)
	var purple_pixels := _count_band(image, canvas.banana_rect, 0.24, 0.72, 0.02, 0.48, 0.30, 1.0)
	if yellow_pixels < 80 or purple_pixels < 260:
		_fail("captured Banana Master cell lost yellow/purple approved-art ink")
		return
	var output_path := output_dir.path_join(OUTPUT_NAME)
	if image.save_png(output_path) != OK:
		_fail("perk grid capture save failed")
		return
	print("feedback17_y_approved_icon_visual_qa: evidence=%s" % output_path)
	print("feedback17_y_approved_icon_visual_qa: banana_png=ok yellow=%d purple=%d" % [yellow_pixels, purple_pixels])
	print("feedback17_y_approved_icon_visual_qa: shared_gold_frame=underlay1+foreground1 baked_frame=0")
	print("feedback17_y_approved_icon_visual_qa: vulkan=ok")
	print("feedback17_y_approved_icon_visual_qa: ok")
	quit(0)


func _count_band(
	image: Image,
	rect: Rect2,
	r_min: float,
	r_max: float,
	g_min: float,
	g_max: float,
	b_min: float,
	b_max: float
) -> int:
	var count := 0
	var x0 := clampi(int(floor(rect.position.x)), 0, image.get_width() - 1)
	var y0 := clampi(int(floor(rect.position.y)), 0, image.get_height() - 1)
	var x1 := clampi(int(ceil(rect.end.x)), 0, image.get_width())
	var y1 := clampi(int(ceil(rect.end.y)), 0, image.get_height())
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel := image.get_pixel(x, y)
			if (
				pixel.a > 0.2
				and pixel.r >= r_min and pixel.r <= r_max
				and pixel.g >= g_min and pixel.g <= g_max
				and pixel.b >= b_min and pixel.b <= b_max
			):
				count += 1
	return count


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
