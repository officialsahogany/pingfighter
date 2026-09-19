extends SceneTree

# 피드백29-7 운폭낙하 구름 장막 Vulkan 캡처: 실제 구름 텍스처(액터 렌더러 프리웜)와 표현기로 0.1/0.3/0.5/0.8/1.5/1.8초 시점을
# 한 장(1920x1080, 세 줄 두 칸)에 담는다. 판정 조각(노랑)과 반사 가상 패들(빨강)도 테두리로 같이 그려 "구름 = 판정" 관계를 본다.
const ActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const Presentation := preload("res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")

const VIEW_SIZE := Vector2i(1920, 1080)
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_captures/feedback29_cloud_drop_1920x1080"
const BACKGROUND_COLOR := Color("1a2f2a")
const PADDLE := Vector2(155.0, 50.0)
const AGES := [100, 300, 500, 800, 1500, 1800]
const CELL := Vector2(960.0, 360.0)


class CaptureCanvas:
	extends Node2D

	var presentation: Object
	var texture: Texture2D
	var state: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND_COLOR, true)
		for index in range(AGES.size()):
			var origin := Vector2(float(index % 2) * CELL.x, float(index / 2) * CELL.y)
			var center_x := origin.x + CELL.x * 0.5
			var floor_y := origin.y + CELL.y * 0.72
			state._wave_clock_msec = 10000 + int(AGES[index])
			state._wave_center_x = center_x
			state._wave_floor_y = floor_y
			var puff: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
			draw_rect(Rect2(origin + Vector2(8.0, 8.0), CELL - Vector2(16.0, 16.0)), Color(0.0, 0.0, 0.0, 0.18), true)
			# 패들 자리(착지 지점) 표시.
			draw_rect(Rect2(Vector2(center_x - PADDLE.x * 0.5, floor_y), PADDLE), Color(0.35, 0.28, 0.22, 0.9), true)
			presentation.draw(self, texture, puff, Vector2.ZERO)
			# 반사 가상 패들(보이는 구름 x 합집합 × 바닥띠)은 붉은 테두리, 실제 판정 조각(앞 겹 조각별 2D 내접 사각)은 노란 테두리.
			draw_rect(Rect2(puff["rect"]), Color(1.0, 0.35, 0.3, 0.5), false, 1.0)
			var entries: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
			for entry in entries:
				draw_rect(Rect2(entry["rect"]), Color(1.0, 0.9, 0.2, 0.9), false, 2.0)
			draw_string(ThemeDB.fallback_font, origin + Vector2(24.0, 40.0), "%d ms  alpha %.2f  bounce width %.0f  segments %d" % [int(AGES[index]), float(puff["alpha"]), Rect2(puff["rect"]).size.x, entries.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.95, 0.9))


var _output_dir := DEFAULT_OUTPUT_DIR


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("cloud drop visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("cloud drop visual QA requires Vulkan")
		return
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--output-dir="):
			_output_dir = str(argument).substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir)) != OK:
		_fail("could not create capture directory")
		return
	var texture: Texture2D = ActorRenderer.prewarm_nimbus_cloud_texture()
	if texture == null:
		_fail("nimbus cloud texture did not prewarm")
		return
	var state: Object = Nimbus.new()
	state._paddle_size = PADDLE
	state._wave_spawn_msec = 10000
	state._wave_active_until_msec = 10000 + Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC
	state._wave_hit_available = true
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.presentation = Presentation.new()
	canvas.texture = texture
	canvas.state = state
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("visual QA did not produce a 1920x1080 framebuffer")
		return
	var full_path := _output_dir.path_join("feedback29_cloud_drop_ages_1920x1080.png")
	if image.save_png(full_path) != OK:
		_fail("could not save capture")
		return
	print("[Feedback29CloudDropVisualQA] capture=%s" % ProjectSettings.globalize_path(full_path))
	print("feedback29_cloud_drop_visual_qa: ok")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
