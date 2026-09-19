extends SceneTree

# 피드백29-1/10/11/12 활주 구슬 읽기 Vulkan 캡처: 0/2 충전 중 · 1/2 · 2/2 · 차단 · 보스 1/1 · 방울 흔들림 프레임을
# FHD 라이브 반경(79.2)으로 한 장에 담는다. 정적 LOD 를 끄고 그려 광륜까지 실제 조합으로 본다.
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const VIEW_SIZE := Vector2i(1920, 1080)
const ORB_RADIUS := 79.2
const DEFAULT_OUTPUT_DIR := "res://.godot/codex_captures/feedback29_dash_orb_1920x1080"
const BACKGROUND_COLOR := Color("0d1a1d")
const LABELS := ["0/2 charging 45%", "1/2", "2/2", "blocked", "boss 1/1", "2/2 bell wobble", "2/2 bell wobble after flash"]
const ORB_CENTERS := [
	Vector2(240.0, 300.0),
	Vector2(720.0, 300.0),
	Vector2(1200.0, 300.0),
	Vector2(1680.0, 300.0),
	Vector2(240.0, 760.0),
	Vector2(720.0, 760.0),
	Vector2(1200.0, 760.0),
	Vector2(1680.0, 760.0),
]


class CaptureCanvas:
	extends Node2D

	var status_renderer: Object
	var contexts: Array[Dictionary] = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND_COLOR, true)
		for index in range(contexts.size()):
			var center: Vector2 = ORB_CENTERS[index]
			draw_rect(Rect2(center - Vector2(232.0, 200.0), Vector2(464.0, 400.0)), Color("142428"), true)
			status_renderer.draw_dash_orb(self, center, ORB_RADIUS, 0.75, ORB_RADIUS / 55.0, contexts[index])
			draw_string(ThemeDB.fallback_font, center + Vector2(-200.0, 185.0), LABELS[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 0.85))


var _output_dir := DEFAULT_OUTPUT_DIR


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback29 dash-orb visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback29 dash-orb visual QA requires Vulkan")
		return
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--output-dir="):
			_output_dir = str(argument).substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir)) != OK:
		_fail("could not create capture directory")
		return
	var atlas_texture := ProjectResourceLoader.load_imported_texture(BattleCoreTexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH, "Missing dash-orb atlas at %s", "Failed to load dash-orb atlas at %s")
	var bell_texture := ProjectResourceLoader.load_imported_texture(BattleCoreTexturePaths.DASH_TOKEN_BELL_CELL_TEXTURE_PATH, "Missing dash-orb bell at %s", "Failed to load dash-orb bell at %s")
	if atlas_texture == null or bell_texture == null:
		_fail("production loader did not resolve the atlas and bell")
		return
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var orb_drawer := PillarOrbDrawer.new()
	var shared := {
		"dash_orb_state_atlas_texture": atlas_texture,
		"dash_token_bell_cell_texture": bell_texture,
		"pillar_hud_static_lod": false,
	}
	var charging: Dictionary = builder.build_dash_orb_context(shared.merged({"dash_snapshot": {"tokens": 0, "max_tokens": 2, "charge_timer": 165.0, "recharge_frames": 300.0}}), orb_drawer)
	var half: Dictionary = builder.build_dash_orb_context(shared.merged({"dash_snapshot": {"tokens": 1, "max_tokens": 2, "charge_timer": 240.0, "recharge_frames": 300.0}}), orb_drawer)
	var full: Dictionary = builder.build_dash_orb_context(shared.merged({"dash_snapshot": {"tokens": 2, "max_tokens": 2}}), orb_drawer)
	var blocked: Dictionary = builder.build_dash_orb_context(shared.merged({"player_dash_blocked": true, "dash_snapshot": {"tokens": 2, "max_tokens": 2}}), orb_drawer)
	var boss: Dictionary = builder.build_boss_dash_orb_context(shared.merged({"boss_dash_snapshot": {"tokens": 1, "max_tokens": 1, "charge_progress": 1.0}}), orb_drawer)
	var wobble: Dictionary = builder.build_dash_orb_context(shared.merged({"dash_flash_timer": 0.49, "dash_flash_duration": 0.55, "dash_bell_wobble_timer": 0.94, "dash_bell_wobble_duration": 1.0, "dash_snapshot": {"tokens": 2, "max_tokens": 2}}), orb_drawer)
	# 피드백29-1 보강: 플래시가 꺼진 뒤(0.56초 경과, 진자 마루 근처)에도 방울이 흔들린다.
	var wobble_after_flash: Dictionary = builder.build_dash_orb_context(shared.merged({"dash_flash_timer": 0.0, "dash_flash_duration": 0.55, "dash_bell_wobble_timer": 0.44, "dash_bell_wobble_duration": 1.0, "dash_snapshot": {"tokens": 2, "max_tokens": 2}}), orb_drawer)
	var contexts: Array[Dictionary] = [charging, half, full, blocked, boss, wobble, wobble_after_flash]
	for context in contexts:
		context["show_half_label"] = false
	var status_renderer := PillarStatusOrbRenderer.new()
	status_renderer.prewarm_caches([ORB_RADIUS])
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.status_renderer = status_renderer
	canvas.contexts = contexts
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("visual QA did not produce a 1920x1080 framebuffer")
		return
	var full_path := _output_dir.path_join("feedback29_dash_orb_states_1920x1080.png")
	if image.save_png(full_path) != OK:
		_fail("could not save capture")
		return
	# 읽기 지표: 1/2 의 오른쪽 반(토큰) vs 왼쪽 반(빈 칸) 평균 밝기, 0/2 빈 칸 vs 옛 EXHAUSTED 원판.
	var half_center: Vector2 = ORB_CENTERS[1]
	var right_luma := _average_half_luminance(image, half_center, 40.0, 1.0)
	var left_luma := _average_half_luminance(image, half_center, 40.0, -1.0)
	var empty_luma := _average_half_luminance(image, ORB_CENTERS[0], 40.0, 1.0)
	var glow_luma := _ring_luminance(image, ORB_CENTERS[2], ORB_RADIUS * 1.75, ORB_RADIUS * 2.0)
	var empty_glow_luma := _ring_luminance(image, ORB_CENTERS[0], ORB_RADIUS * 1.75, ORB_RADIUS * 2.0)
	print("[Feedback29DashOrbVisualQA] half_token_luma=%.4f half_empty_luma=%.4f empty_luma=%.4f" % [right_luma, left_luma, empty_luma])
	print("[Feedback29DashOrbVisualQA] full_halo_luma=%.4f empty_halo_luma=%.4f" % [glow_luma, empty_glow_luma])
	print("[Feedback29DashOrbVisualQA] capture=%s" % ProjectSettings.globalize_path(full_path))
	if right_luma <= left_luma * 1.35:
		_fail("1/2 token half is not clearly brighter than the empty half")
		return
	if glow_luma <= empty_glow_luma * 1.08:
		_fail("ready halo is not visible outside the frame")
		return
	print("feedback29_dash_orb_visual_qa: ok")
	quit(0)


func _average_half_luminance(image: Image, center: Vector2, radius: float, side: float) -> float:
	var total := 0.0
	var count := 0
	var r := ceili(radius)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if float(x) * side < 6.0 or Vector2(x, y).length() > radius or absf(float(y)) < 12.0:
				continue
			total += image.get_pixel(int(center.x) + x, int(center.y) + y).get_luminance()
			count += 1
	return total / maxf(1.0, float(count))


func _ring_luminance(image: Image, center: Vector2, inner: float, outer: float) -> float:
	var total := 0.0
	var count := 0
	var r := ceili(outer)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var d := Vector2(x, y).length()
			if d < inner or d > outer:
				continue
			total += image.get_pixel(int(center.x) + x, int(center.y) + y).get_luminance()
			count += 1
	return total / maxf(1.0, float(count))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
