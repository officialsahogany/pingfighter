extends SceneTree

# 화염 지대 호스트 단독 실창 캡처(빠른 반복용). 생산 전투 부팅 없이 호스트만
# 모래(1층 바닥 실측색) / 어두운 무대 두 배경 위에 세워 같은 프레임을 찍는다.
# 최종 판정은 tools/molotov_fire_zone_visual_qa.gd(생산 전투 관통)가 맡는다.

const MolotovFxHost := preload("res://scripts/items/active_item_molotov_fx_host.gd")

const VIEW_SIZE := Vector2i(900, 520)
const RENDER_SCALE := 1.514
const SAND := Color(178.0 / 255.0, 128.0 / 255.0, 83.0 / 255.0)
const DARK := Color(0.028, 0.012, 0.020)
const CAPTURE_FRAMES := [3, 12, 40, 90, 125, 145]
const DURATION_FRAMES := 150.0

var _output_dir := ""
var _failure := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_finish("requires a real window")
		return
	_output_dir = _resolve_output_dir()
	DirAccess.make_dir_recursive_absolute(_output_dir)
	_geometry()
	MolotovFxHost.prewarm_assets()
	await _capture_variant("sand", SAND, Vector2(150.0, 60.0), Vector2(380.0, 45.0))
	await _capture_variant("dark", DARK, Vector2(150.0, 60.0), Vector2(380.0, 45.0))
	await _capture_variant("dragon_mid", SAND, Vector2(135.0, 67.5), Vector2(380.0, 300.0))
	_finish("")


func _capture_variant(tag: String, backdrop_color: Color, zone_size: Vector2, zone_game_pos: Vector2) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = backdrop_color
	backdrop.size = Vector2(VIEW_SIZE)
	backdrop.z_as_relative = false
	backdrop.z_index = -100
	root.add_child(backdrop)
	var host: Node2D = MolotovFxHost.new()
	root.add_child(host)
	await process_frame
	# 화면 중앙에 지대 중심. 클립 rect 는 지대 중심이 게임 y 에 오도록 배치한다.
	var zone_screen := Vector2(VIEW_SIZE.x * 0.5, VIEW_SIZE.y * 0.62)
	var game_offset := zone_screen - zone_game_pos * RENDER_SCALE
	var clip_rect := Rect2(game_offset, Vector2(760.0, 750.0) * RENDER_SCALE)
	for frame in range(150):
		_geometry()
		var life_ratio: float = clamp((DURATION_FRAMES - float(frame)) / DURATION_FRAMES, 0.0, 1.0)
		host.sync_state({
			"zone_pos": zone_screen,
			"zone_game_pos": zone_game_pos,
			"playfield_clip_rect": clip_rect,
			"width": zone_size.x,
			"height": zone_size.y,
			"life_ratio": life_ratio,
			"age_frames": float(frame),
			"render_scale": RENDER_SCALE,
			"quality_scale": 1.0,
		}, life_ratio > 0.0)
		if frame == 0:
			host.trigger_explosion_burst()
		await process_frame
		await RenderingServer.frame_post_draw
		if CAPTURE_FRAMES.has(frame):
			var image: Image = root.get_texture().get_image()
			if image == null or image.get_size() != VIEW_SIZE:
				_failure = "bad capture size %s" % [image.get_size() if image != null else Vector2i.ZERO]
				break
			var path := _output_dir.path_join("%s_frame_%03d.png" % [tag, frame])
			image.save_png(path)
			print("[MOLOTOV_ITER] %s frame=%d life=%.2f status=%s" % [tag, frame, life_ratio, host.get_debug_status()])
	host.tear_down(true)
	backdrop.queue_free()
	await process_frame
	await process_frame


func _geometry() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = VIEW_SIZE
	DisplayServer.window_set_size(VIEW_SIZE)


func _finish(message: String) -> void:
	if message != "":
		_failure = message
	for _frame in range(4):
		await process_frame
	if _failure == "":
		print("molotov_fire_zone_host_iter_capture: ok")
	else:
		push_error(_failure)
	quit(0 if _failure == "" else 1)


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/molotov_fire_zone_iter")
