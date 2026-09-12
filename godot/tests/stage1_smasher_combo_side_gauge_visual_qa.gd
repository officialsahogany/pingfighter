extends SceneTree

# 한미량 세로 콤보 바 비헤드리스 캡처. 실 아이들 시트 셀 + 실 렌더러 두 개
# (콤보 바·대시 게이지)를 게임 좌표 1:1 로 그린다. 왼쪽 패널=콤보 3/6 단독,
# 가운데=콤보 6/6 + 활주구슬 소진 충전 게이지 페어링, 오른쪽=대시 유예(grace).
# 실행: 비헤드리스(--windowed 아님, --headless 금지).

const Stage1SmasherComboSideGaugeRenderer := preload("res://scripts/stages/stage1/stage1_smasher_combo_side_gauge_renderer.gd")
const Stage1DashSideGaugeRenderer := preload("res://scripts/stages/stage1/stage1_dash_side_gauge_renderer.gd")
const SmasherComboState := preload("res://scripts/characters/smasher_combo_state.gd")
const SMASHER_IDLE_SHEET_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_idle_v1_4x2_160.png"

const VIEW_SIZE := Vector2i(720, 260)
const CAPTURE_PATH := "res://.tmp/stage1_smasher_combo_side_gauge_qa.png"
const PADDLE_SIZE := Vector2(155.0, 50.0)


class Probe:
	extends Node2D

	var combo_renderer: Object = null
	var dash_renderer: Object = null
	var idle_sheet: Texture2D = null
	var panels: Array = []
	var drawn := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.05, 0.07, 0.11), true)
		for panel in panels:
			var origin: Vector2 = panel["origin"]
			var context: Dictionary = panel["context"]
			var player_pos: Vector2 = origin + Vector2(40.0, 150.0)
			draw_rect(Rect2(origin, Vector2(240.0, 260.0)), Color(0.09, 0.11, 0.16), true)
			# 바닥선 + 히트박스 가이드(연한 선): 패들 rect 를 눈으로 확인.
			draw_rect(Rect2(player_pos, PADDLE_SIZE), Color(1.0, 1.0, 1.0, 0.06), true)
			if idle_sheet != null:
				var cell := Rect2(Vector2.ZERO, Vector2(160.0, 160.0))
				var visual := Rect2(
					player_pos.x + PADDLE_SIZE.x * 0.5 - 80.0,
					player_pos.y + PADDLE_SIZE.y - 160.0 + 12.0,
					160.0,
					160.0
				)
				draw_texture_rect_region(idle_sheet, visual, cell)
			combo_renderer.draw(self, context, player_pos, PADDLE_SIZE, Vector2.ZERO)
			dash_renderer.draw(self, context, player_pos, PADDLE_SIZE, Vector2.ZERO)
			draw_string(ThemeDB.fallback_font, origin + Vector2(8.0, 18.0), str(panel["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(0.85, 0.85, 0.85))
		drawn += 1


func _init() -> void:
	call_deferred("_run")


func _base_context(dash_tokens: int, charge_timer: float) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"player_paddle_scale": 1.0,
		"dash_max_tokens": 3,
		"dash_tokens": dash_tokens,
		"dash_charge_timer": charge_timer,
		"dash_recharge_frames": 300.0,
	}


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	var probe := Probe.new()
	probe.combo_renderer = Stage1SmasherComboSideGaugeRenderer.new()
	probe.dash_renderer = Stage1DashSideGaugeRenderer.new()
	if ResourceLoader.exists(SMASHER_IDLE_SHEET_PATH):
		probe.idle_sheet = load(SMASHER_IDLE_SHEET_PATH)

	var combo3 := SmasherComboState.new()
	for _i in range(3):
		combo3.register_hit(Vector2.ZERO)
	for _i in range(120):
		combo3.update_timers(1.0)
	var ctx3: Dictionary = _base_context(3, 0.0)
	combo3.write_side_gauge_draw_context(ctx3)

	var combo6 := SmasherComboState.new()
	for _i in range(6):
		combo6.register_hit(Vector2.ZERO)
	for _i in range(120):
		combo6.update_timers(1.0)
	var ctx6: Dictionary = _base_context(0, 150.0)
	combo6.write_side_gauge_draw_context(ctx6)

	var grace := SmasherComboState.new()
	for _i in range(4):
		grace.register_hit(Vector2.ZERO)
	grace.start_dash_combo_grace()
	for _i in range(15):
		grace.update_timers(1.0)
	var ctx_grace: Dictionary = _base_context(2, 60.0)
	grace.write_side_gauge_draw_context(ctx_grace)

	probe.panels = [
		{"origin": Vector2(0.0, 0.0), "context": ctx3, "label": "combo 3/6"},
		{"origin": Vector2(240.0, 0.0), "context": ctx6, "label": "combo 6/6 + dash recharge"},
		{"origin": Vector2(480.0, 0.0), "context": ctx_grace, "label": "dash grace (4)"},
	]

	var capture_viewport := SubViewport.new()
	capture_viewport.size = VIEW_SIZE
	capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	capture_viewport.transparent_bg = false
	get_root().add_child(capture_viewport)
	capture_viewport.add_child(probe)
	probe.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if probe.drawn <= 0:
		push_error("combo side gauge visual QA probe never drew")
		quit(1)
		return
	var image: Image = capture_viewport.get_texture().get_image()
	var error: Error = image.save_png(CAPTURE_PATH)
	if error != OK:
		push_error("Failed to save combo side gauge visual QA capture")
		quit(1)
		return
	probe.queue_free()
	capture_viewport.queue_free()
	await process_frame
	print("stage1_smasher_combo_side_gauge_visual_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	quit(0)
