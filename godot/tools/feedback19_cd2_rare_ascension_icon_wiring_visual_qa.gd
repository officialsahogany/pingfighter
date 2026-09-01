extends SceneTree

const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const PerkFusionOverlayRenderer := preload("res://scripts/hud/perk_fusion_overlay_renderer.gd")
const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const StageClearResultRewardCardDrawHelper := preload(
	"res://scripts/ui/stage_clear_result_reward_card_draw_helper.gd"
)

const VIEW_SIZE := Vector2i(1180, 680)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback19_cd2_rare_ascension"
const NORMAL_CAPTURE_NAME := "rare_ascension_runtime_consumers_1180x680.png"
const STATIC_CAPTURE_NAME := "rare_ascension_static_lod_1180x680.png"
const FRAME_INTERVAL_MSEC := 250
const NORMAL_MAX_FPS := 90
const STATIC_LOD_MAX_FPS := 48
const PERK_IDS: Array[String] = [
	"core_stabilize",
	"limit_break",
	"dual_catalyst",
	"linked_arsenal",
	"returning_light_step",
	"spellbreaker_guard",
]
const DISPLAY_NAMES: Array[String] = [
	"합일 안정화",
	"한계 돌파",
	"이중 촉매",
	"연환병장",
	"회광환보",
	"파법호신결",
]


class TrackingIconRenderer:
	extends RefCounted

	var production := RuntimePerkIconRenderer.new()
	var calls: Dictionary = {}
	var drawn: Dictionary = {}

	func begin_frame() -> void:
		calls.clear()
		drawn.clear()

	func draw_icon(
		canvas: CanvasItem,
		skill_id: String,
		rect: Rect2,
		alpha: float = 1.0,
		active: bool = true
	) -> bool:
		calls[skill_id] = int(calls.get(skill_id, 0)) + 1
		var result := bool(production.draw_icon(canvas, skill_id, rect, alpha, active))
		drawn[skill_id] = bool(drawn.get(skill_id, false)) or result
		return result


class ConsumerCanvas:
	extends Node2D

	var icon_renderer := TrackingIconRenderer.new()
	var runtime_overlay := RuntimePerkOverlayRenderer.new()
	var fusion_overlay := PerkFusionOverlayRenderer.new()
	var ids: Array[String] = []
	var names: Array[String] = []
	var draw_count := 0
	var last_call_count := 0
	var last_all_drawn := false
	var frames_seen: Dictionary = {}

	func _process(_delta: float) -> void:
		var source: Dictionary = icon_renderer.production._get_icon_source(ids[0])
		var region: Rect2 = source.get("region", Rect2())
		var frame_index := int(round(region.position.x / maxf(1.0, region.size.x)))
		if not frames_seen.has(frame_index):
			frames_seen[frame_index] = true
			queue_redraw()

	func _draw() -> void:
		icon_renderer.begin_frame()
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("080b12"))
		var mode_label := "STATIC LOD / FRAME 0" if Engine.max_fps == STATIC_LOD_MAX_FPS else "LIVE / 250ms"
		draw_string(
			ThemeDB.fallback_font,
			Vector2(28.0, 38.0),
			"피드백19 CD-2 희귀 상승무공 프로덕션 배선",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			24,
			Color("f5d484")
		)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(902.0, 36.0),
			mode_label,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			15,
			Color("8fd8ff")
		)
		_draw_runtime_row()
		_draw_fusion_row()
		_draw_tab_row()
		_draw_result_row()
		last_call_count = 0
		last_all_drawn = true
		for perk_id in ids:
			last_call_count += int(icon_renderer.calls.get(perk_id, 0))
			last_all_drawn = last_all_drawn and bool(icon_renderer.drawn.get(perk_id, false))
		draw_count += 1

	func _draw_runtime_row() -> void:
		_draw_panel(Rect2(18.0, 54.0, 1144.0, 134.0), "보상 픽 / 전투 표시", "runtime_perk_overlay_renderer")
		for index in range(ids.size()):
			var icon_rect := Rect2(Vector2(220.0 + float(index) * 150.0, 82.0), Vector2(70.0, 70.0))
			runtime_overlay._draw_icon(self, icon_renderer, {"id": ids[index]}, icon_rect, 1.0)
			_draw_name(names[index], icon_rect.get_center().x, 171.0)

	func _draw_fusion_row() -> void:
		_draw_panel(Rect2(18.0, 196.0, 1144.0, 112.0), "합일 결과", "perk_fusion_overlay_renderer")
		for index in range(ids.size()):
			var icon_rect := Rect2(Vector2(226.0 + float(index) * 150.0, 221.0), Vector2(56.0, 56.0))
			fusion_overlay._draw_perk_icon(self, icon_renderer, ids[index], icon_rect)
			_draw_name(names[index], icon_rect.get_center().x, 296.0)

	func _draw_tab_row() -> void:
		_draw_panel(Rect2(18.0, 316.0, 1144.0, 168.0), "TAB / 도감", "character_info_overlay_perk_presenter")
		var cell_rects: Array[Rect2] = []
		var icon_rects: Array[Rect2] = []
		var centers: Array[float] = []
		var level_ys: Array[float] = []
		var colors: Array[Color] = []
		var borders: Array[Color] = []
		var level_texts: Array[String] = []
		var empty_texts: Array[String] = []
		var visible_indices: Array[int] = []
		for index in range(ids.size()):
			var cell := Rect2(Vector2(208.0 + float(index) * 154.0, 343.0), Vector2(92.0, 112.0))
			cell_rects.append(cell)
			icon_rects.append(Rect2(cell.position + Vector2(8.0, 4.0), Vector2(76.0, 76.0)))
			centers.append(cell.get_center().x)
			level_ys.append(cell.end.y - 5.0)
			colors.append(Color("f1cf72"))
			borders.append(Color("ba8a45"))
			level_texts.append("희귀")
			empty_texts.append("")
			visible_indices.append(index)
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
			ids,
			colors,
			borders,
			borders,
			level_texts,
			colors,
			empty_texts,
			empty_texts,
			empty_texts,
			{},
			64,
			24,
			Color("111821"),
			Callable(self, "_text_size"),
			Callable(self, "_draw_centered_with_size"),
			Callable(self, "_draw_centered"),
			Callable()
		)
		for index in range(ids.size()):
			_draw_name(names[index], cell_rects[index].get_center().x, 476.0)

	func _draw_result_row() -> void:
		_draw_panel(Rect2(18.0, 492.0, 1144.0, 170.0), "결과 카드", "stage_clear_result_reward_card_draw_helper")
		var reward_icon_cache: Dictionary = {}
		for index in range(ids.size()):
			var card_rect := Rect2(Vector2(204.0 + float(index) * 154.0, 519.0), Vector2(100.0, 112.0))
			draw_rect(card_rect, Color("121c27"))
			draw_rect(card_rect, Color("56728b"), false, 1.0)
			StageClearResultRewardCardDrawHelper.draw_reward_card_icon(
				self,
				{"type": "perk", "perk_id": ids[index]},
				Rect2(card_rect.position + Vector2(17.0, 8.0), Vector2(66.0, 66.0)),
				1.0,
				1.0,
				0.0,
				icon_renderer,
				reward_icon_cache
			)
			_draw_name(names[index], card_rect.get_center().x, 647.0)

	func _draw_panel(rect: Rect2, label: String, owner: String) -> void:
		draw_rect(rect, Color(0.055, 0.070, 0.10, 0.98))
		draw_rect(rect, Color(0.30, 0.48, 0.68, 0.72), false, 1.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(12.0, 29.0), label, HORIZONTAL_ALIGNMENT_LEFT, 174.0, 18, Color("e8edf5"))
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(12.0, 51.0), owner, HORIZONTAL_ALIGNMENT_LEFT, 180.0, 10, Color("8da0b7"))

	func _draw_name(text: String, center_x: float, y: float) -> void:
		_draw_centered(self, ThemeDB.fallback_font, text, center_x, y, 12, Color("dce6f2"))

	func _text_size(font: Font, text: String, size: int) -> Vector2:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)

	func _draw_centered_with_size(
		canvas: CanvasItem,
		font: Font,
		text: String,
		center_x: float,
		center_y: float,
		size: int,
		color: Color,
		text_size: Vector2
	) -> void:
		canvas.draw_string(font, Vector2(center_x - text_size.x * 0.5, center_y + text_size.y * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)

	func _draw_centered(
		canvas: CanvasItem,
		font: Font,
		text: String,
		center_x: float,
		center_y: float,
		size: int,
		color: Color
	) -> void:
		var text_size := _text_size(font, text, size)
		_draw_centered_with_size(canvas, font, text, center_x, center_y, size, color, text_size)


var _original_max_fps := 0
var _failed := false


func _init() -> void:
	_original_max_fps = int(Engine.max_fps)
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
	Engine.max_fps = NORMAL_MAX_FPS
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ConsumerCanvas.new()
	canvas.ids = PERK_IDS.duplicate()
	canvas.names = DISPLAY_NAMES.duplicate()
	viewport.add_child(canvas)
	canvas.queue_redraw()
	var live_deadline := Time.get_ticks_msec() + FRAME_INTERVAL_MSEC * 6
	while canvas.frames_seen.size() < 4 and Time.get_ticks_msec() < live_deadline:
		await process_frame
	await RenderingServer.frame_post_draw
	if canvas.frames_seen.size() < 4:
		_fail("production frame advancement did not expose four frames")
		return
	if canvas.draw_count <= 0 or not canvas.last_all_drawn or canvas.last_call_count != 24:
		_fail("all four production consumer routes must draw all six approved icons")
		return
	var normal_path := output_dir.path_join(NORMAL_CAPTURE_NAME)
	if not _save_capture(viewport, normal_path):
		return

	Engine.max_fps = STATIC_LOD_MAX_FPS
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	for perk_id in PERK_IDS:
		var source: Dictionary = canvas.icon_renderer.production._get_icon_source(perk_id)
		var region: Rect2 = source.get("region", Rect2())
		if region.position != Vector2.ZERO:
			_fail("%s did not hold frame zero under static LOD" % perk_id)
			return
	if canvas.last_call_count != 24:
		_fail("static LOD should keep all consumer routes visible")
		return
	var static_path := output_dir.path_join(STATIC_CAPTURE_NAME)
	if not _save_capture(viewport, static_path):
		return

	Engine.max_fps = _original_max_fps
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: consumers=4 icons=6 calls=24")
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: frame_advancement=ok frames_seen=%d cadence_msec=250" % canvas.frames_seen.size())
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: static_lod=ok frame=0")
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: vulkan=ok")
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: evidence_live=%s" % normal_path)
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: evidence_static=%s" % static_path)
	print("feedback19_cd2_rare_ascension_icon_wiring_visual_qa: ok")
	quit(0)


func _save_capture(viewport: SubViewport, path: String) -> bool:
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("Vulkan capture was empty")
		return false
	if image.save_png(path) != OK:
		_fail("Vulkan capture save failed: %s" % path)
		return false
	return true


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	Engine.max_fps = _original_max_fps
	push_error(message)
	quit(1)
