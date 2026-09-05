extends SceneTree

const SmasherOverdriveMeteorFxHost := preload(
	"res://scripts/characters/smasher_overdrive_meteor_fx_host.gd"
)
const SmasherOverdriveState := preload("res://scripts/characters/smasher_overdrive_state.gd")

const VIEW_SIZE := Vector2i(1180, 720)
const GAME_OFFSET := Vector2(271.0, 45.0)
const RENDER_SCALE := 0.84
const GAME_SIZE := Vector2(760.0, 750.0) * RENDER_SCALE
# 유성은 플레이어 발밑이 아니라 역꺾임 지점에 꽂힌다. 꺾임은 보스 인터셉트 라인
# (84.3) + BREAK_LEAD_FRAMES x 상승 속도라 y ≈ 180~260 구간이다.
const IMPACT_PLAYFIELD_POS := Vector2(316.0, 214.0)
const APPROACH_DIR := Vector2(0.72, 0.69)
const BREAK_HEADING := Vector2(0.56, -0.83)
const DESCENT_CAPTURE_PATH := "res://.tmp/smasher_overdrive_meteor_descent_qa.png"
const IMPACT_CAPTURE_PATH := "res://.tmp/smasher_overdrive_meteor_impact_qa.png"
const LINGER_CAPTURE_PATH := "res://.tmp/smasher_overdrive_meteor_linger_qa.png"


class BackgroundProbe:
	extends Node2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.012, 0.018, 0.045), true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), Color(0.020, 0.035, 0.090), true)
		for line_index in range(10):
			var y: float = GAME_OFFSET.y + 56.0 + float(line_index) * 52.0
			draw_line(
				Vector2(GAME_OFFSET.x, y),
				Vector2(GAME_OFFSET.x + GAME_SIZE.x, y),
				Color(0.14, 0.31, 0.56, 0.18),
				1.0
			)
		var paddle_size := Vector2(155.0, 50.0) * RENDER_SCALE
		var paddle_pos := GAME_OFFSET + Vector2(280.0, 700.0) * RENDER_SCALE
		draw_rect(Rect2(paddle_pos, paddle_size), Color(0.16, 0.30, 0.52, 0.90), true)
		draw_rect(Rect2(paddle_pos, paddle_size), Color(0.72, 0.90, 1.0, 0.86), false, 2.0)
		# 타점 판정 기준선: 보스 패들과 인터셉트 라인. 유성이 이 근처 공중에서
		# 터지는지, 아니면 옛 바닥 좌표로 돌아갔는지 캡처만 보고 가릴 수 있어야 한다.
		var boss_pos := GAME_OFFSET + Vector2(330.0, 25.0) * RENDER_SCALE
		draw_rect(Rect2(boss_pos, Vector2(100.0, 40.0) * RENDER_SCALE), Color(0.52, 0.18, 0.26, 0.90), true)
		var intercept_y: float = GAME_OFFSET.y + 84.3 * RENDER_SCALE
		draw_line(
			Vector2(GAME_OFFSET.x, intercept_y),
			Vector2(GAME_OFFSET.x + GAME_SIZE.x, intercept_y),
			Color(0.95, 0.42, 0.42, 0.55),
			1.0
		)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), Color(0.45, 0.72, 1.0, 0.42), false, 2.0)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	SmasherOverdriveMeteorFxHost.prewarm_assets()
	var capture_viewport := SubViewport.new()
	capture_viewport.size = VIEW_SIZE
	capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	capture_viewport.transparent_bg = false
	get_root().add_child(capture_viewport)
	var background := BackgroundProbe.new()
	capture_viewport.add_child(background)
	var host := SmasherOverdriveMeteorFxHost.new()
	capture_viewport.add_child(host)
	await process_frame

	for capture in [
		{"phase": "descent", "progress": 0.58, "path": DESCENT_CAPTURE_PATH},
		{"phase": "impact", "progress": 0.18, "path": IMPACT_CAPTURE_PATH},
		{"phase": "linger", "progress": 0.42, "path": LINGER_CAPTURE_PATH},
	]:
		host.sync_state(_build_state(str(capture["phase"]), float(capture["progress"])), true)
		background.queue_redraw()
		for _frame_index in range(6):
			await process_frame
		if not _save_viewport(capture_viewport, str(capture["path"])):
			host.tear_down(true)
			capture_viewport.queue_free()
			quit(1)
			return

	host.tear_down(true)
	capture_viewport.queue_free()
	await process_frame
	print("smasher_overdrive_meteor_visual_qa: ok")
	print(ProjectSettings.globalize_path(DESCENT_CAPTURE_PATH))
	print(ProjectSettings.globalize_path(IMPACT_CAPTURE_PATH))
	print(ProjectSettings.globalize_path(LINGER_CAPTURE_PATH))
	quit(0)


func _build_state(phase: String, phase_progress: float) -> Dictionary:
	# 폭발 크기는 impact + linger 를 가로지르는 단조 진행도로 굴러간다.
	var burst_progress := 0.0
	if phase == "impact":
		burst_progress = (
			phase_progress
			* SmasherOverdriveState.METEOR_IMPACT_FRAMES
			/ (SmasherOverdriveState.METEOR_IMPACT_FRAMES + SmasherOverdriveState.METEOR_LINGER_FRAMES)
		)
	elif phase == "linger":
		burst_progress = (
			(
				SmasherOverdriveState.METEOR_IMPACT_FRAMES
				+ phase_progress * SmasherOverdriveState.METEOR_LINGER_FRAMES
			)
			/ (SmasherOverdriveState.METEOR_IMPACT_FRAMES + SmasherOverdriveState.METEOR_LINGER_FRAMES)
		)
	return {
		"active": true,
		"phase": phase,
		"phase_progress": phase_progress,
		"burst_progress": burst_progress,
		"impact_screen_pos": GAME_OFFSET + IMPACT_PLAYFIELD_POS * RENDER_SCALE,
		"clip_position": GAME_OFFSET,
		"clip_size": GAME_SIZE,
		"render_scale": RENDER_SCALE,
		"approach_dir": APPROACH_DIR.normalized(),
		"approach_travel": SmasherOverdriveState.METEOR_APPROACH_TRAVEL,
		"break_heading": BREAK_HEADING.normalized(),
		"serial": 11,
	}


func _save_viewport(viewport: SubViewport, path: String) -> bool:
	var texture := viewport.get_texture()
	if texture == null:
		push_error("Byeokryeok meteor visual QA renderer produced no viewport texture: %s" % path)
		return false
	var image := texture.get_image()
	if image == null or image.is_empty():
		push_error("Byeokryeok meteor visual QA renderer produced no capture image: %s" % path)
		return false
	var error := image.save_png(path)
	if error != OK:
		push_error("Failed to save Byeokryeok meteor visual QA capture: %s" % path)
		return false
	return true
