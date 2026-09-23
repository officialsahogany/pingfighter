extends SceneTree

# 노드 도착 구름 걷힘 실창 픽셀 QA (화면 전환 연출 조사 2026-09-23 §5-1).
#
# 헤드리스 스모크는 시계, 곡선, 생산 경로 영수증을 봉인한다. 이 QA 는 생산 BattleSceneDrawer 가
# 같은 시계로 실제 화면을 어떻게 바꾸는지 본다. 시점 t 마다 두 장을 찍는다.
#   R(t) = 도착 연출이 그린 프레임,  B(t) = 같은 순간 연출만 끈 밑 장면(시계를 되돌려 복원).
#   A. 첫 프레임은 지도 페이드아웃과 이어지는 검정이다(99% 이상).
#   B. 검은 막이 걷힌 뒤 가림(밑 장면과 48단계 이상 다른 화소 비율)은 단조롭게 줄고,
#      종전 가림이 끝나던 0.25초에 가운데 60% 띠는 트여 있다.
#   C. 0.12초: 위 띠는 구름이다. 텍스처가 없을 때 떨어지는 종전 검은 막(같은 시점)과 크게 다르다.
#      같은 시점 종전 검은 막은 가운데 띠를 아직 절반쯤 어둡게 누르는데 구름 걷힘은 이미 밝다.
#   D. 꼬리가 끝난 뒤(0.65초)는 밑 장면과 같다(잔여는 주변 애니메이션 잡음 이하).
# 반증 기준: 같은 밑 장면을 연속으로 두 번 찍은 변화(주변 애니메이션 잡음)를 먼저 잰다.

const Fixture := preload("res://tests/support/ember_top_bar_over_surface_fixture.gd")
const Reveal := preload("res://scripts/tower_ascent/tower_node_arrival_cloud_reveal.gd")
const Language := preload("res://scripts/core/language_settings.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/tower_node_arrival_cloud_reveal"
const COVER_DELTA := 48.0
const NOISE_DELTA := 12.0
const TIMES: Array[float] = [0.04, 0.08, 0.12, 0.18, 0.25, 0.40]
const MONOTONIC_FROM := 0.08
const SIZES: Array[Vector2i] = [Vector2i(1334, 750), Vector2i(760, 750)]

var _failures: Array[String] = []
var _metrics: Array[String] = []
var _sizes_completed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_expect(false, "capture requires a real Vulkan window")
		_finish()
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	for size in SIZES:
		await _run_size(size)
	_expect(_sizes_completed == SIZES.size(), "every resolution leg reached its end (%d/%d)" % [_sizes_completed, SIZES.size()])
	_finish()


func _run_size(size: Vector2i) -> void:
	var tag := "%dx%d" % [size.x, size.y]
	var fixture := Fixture.new()
	var flow: Object = fixture.flow
	var prewarm: Dictionary = flow.call("_prewarm_map_scroll_assets")
	_expect(bool(prewarm.get("ready", false)), tag + ": tower map cloud textures prewarm")
	flow.call("prewarm_rpg_dialogue_chrome_assets")
	var background: Dictionary = flow.call("_prewarm_noncombat_node_background", "shop")
	_expect(background.get("texture", null) is Texture2D, tag + ": production shop background bitmap")
	fixture.open_modal("shop", 1.0, "qa:arrival-" + tag)
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := Fixture.ScreenCanvas.new()
	canvas.fixture = fixture
	canvas.view_size = Vector2(size)
	viewport.add_child(canvas)
	for _step in range(20):
		flow.update_selective(0.05)
	var full := Rect2i(Vector2i.ZERO, size)
	var base_a := await _capture(viewport, canvas, tag + "_base", true)
	var base_b := await _capture(viewport, canvas, tag + "_base_repeat", false)
	var noise := _count(base_a, base_b, NOISE_DELTA, full)
	_metrics.append("%s ambient noise=%d" % [tag, noise])

	var fade_state: Object = flow.get("_transition_fade_state")
	fade_state.begin_node_modal_fade()
	var first := await _capture(viewport, canvas, tag + "_t000", true)
	var black := _black_ratio(first, full)
	_metrics.append("%s t=0.00 black=%.4f" % [tag, black])
	_expect(black >= 0.99, "%s: the arrival frame continues the map fade-out black (%.4f)" % [tag, black])

	var elapsed := 0.0
	var previous_cover := 2.0
	var center_band := Rect2i(0, int(size.y * 0.2), size.x, int(size.y * 0.6))
	var top_band := Rect2i(0, 0, size.x, int(size.y * 0.10))
	var middle_band := Rect2i(0, int(size.y * 0.40), size.x, int(size.y * 0.20))
	for t in TIMES:
		flow.update_selective(t - elapsed)
		elapsed = t
		var label := "%s_t%03d" % [tag, int(round(t * 100.0))]
		var serial_before := int(Reveal.get_last_draw_receipt().get("serial", 0))
		var revealed := await _capture(viewport, canvas, label, true)
		_expect(
			int(Reveal.get_last_draw_receipt().get("serial", 0)) > serial_before
			and fade_state.get_node_arrival_textures().size() == Reveal.TEXTURE_KEYS.size(),
			"%s: t=%.2f frame is drawn by the cloud reveal with all five textures" % [tag, t]
		)
		var old_fade: Image = null
		if is_equal_approx(t, 0.12):
			# 반증 프레임: 같은 시점에 텍스처가 없으면 떨어지는 종전 검은 막. 밑 장면보다 먼저 찍는다.
			# 밑 장면 캡처가 정착으로 돌리며 받아 둔 텍스처를 비우므로 다음 그리기가 새로 받는다.
			fade_state.capture_node_arrival_textures({})
			old_fade = await _capture(viewport, canvas, label + "_old_black_fade", true)
		var underneath := await _capture_without_reveal(viewport, canvas, fade_state, label + "_base")
		var cover := _ratio(revealed, underneath, COVER_DELTA, full)
		_metrics.append("%s t=%.2f cover=%.4f" % [tag, t, cover])
		if t >= MONOTONIC_FROM - 0.001:
			_expect(cover < previous_cover, "%s: cover shrinks monotonically after the veil (t=%.2f %.4f < %.4f)" % [tag, t, cover, previous_cover])
			previous_cover = cover
		if old_fade != null:
			var cloud_vs_old := _ratio(revealed, old_fade, COVER_DELTA, top_band)
			var middle_revealed := _mean_luma(revealed, middle_band)
			var middle_old := _mean_luma(old_fade, middle_band)
			var middle_base := _mean_luma(underneath, middle_band)
			_metrics.append("%s t=0.12 top cloud_vs_old=%.4f middle luma reveal=%.1f old=%.1f base=%.1f" % [tag, cloud_vs_old, middle_revealed, middle_old, middle_base])
			_expect(cloud_vs_old >= 0.5, "%s: the top band is cloud, not the old dimmed scene (%.4f)" % [tag, cloud_vs_old])
			_expect(middle_revealed >= middle_base * 0.95, "%s: the reveal already shows the middle band at full brightness (%.1f vs %.1f)" % [tag, middle_revealed, middle_base])
			_expect(middle_old <= middle_base * 0.6, "%s: counterproof, the old black fade still darkens the middle band (%.1f vs %.1f)" % [tag, middle_old, middle_base])
		if is_equal_approx(t, 0.25):
			var center_cover := _ratio(revealed, underneath, COVER_DELTA, center_band)
			_metrics.append("%s t=0.25 center_cover=%.4f" % [tag, center_cover])
			_expect(center_cover <= 0.01, "%s: by the old 0.25s cover end the center 60%% band is open (%.4f)" % [tag, center_cover])

	flow.update_selective(0.65 - elapsed)
	_expect(not Reveal.is_running(float(fade_state.get_node_arrival_elapsed_sec())), tag + ": the tail has ended on the production tick")
	var ended := await _capture(viewport, canvas, tag + "_t065", true)
	var ended_base := await _capture(viewport, canvas, tag + "_t065_repeat", false)
	var residue := _count(ended, ended_base, NOISE_DELTA, full)
	_metrics.append("%s t=0.65 residue=%d" % [tag, residue])
	_expect(residue <= noise, "%s: nothing of the reveal remains after the tail (%d <= noise %d)" % [tag, residue, noise])
	fixture.close()
	canvas.queue_free()
	viewport.queue_free()
	await process_frame
	await process_frame
	_sizes_completed += 1


# 같은 순간의 밑 장면: 두 시계를 정착으로 돌려 찍은 뒤 원래 값으로 되돌린다(틱은 흐르지 않는다).
func _capture_without_reveal(viewport: SubViewport, canvas: Node2D, fade_state: Object, label: String) -> Image:
	var saved_progress := float(fade_state.get("_node_modal_fade_progress"))
	var saved_elapsed := float(fade_state.get("_node_arrival_elapsed_sec"))
	fade_state.set_node_modal_fade_progress_for_qa(1.0)
	var image := await _capture(viewport, canvas, label, false)
	fade_state.set("_node_modal_fade_progress", saved_progress)
	fade_state.set("_node_arrival_elapsed_sec", saved_elapsed)
	return image


func _capture(viewport: SubViewport, canvas: Node2D, label: String, save: bool) -> Image:
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
		if save:
			image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUTPUT_DIR, label]))
	return image


func _count(before: Image, after: Image, delta: float, region: Rect2i) -> int:
	if before == null or after == null:
		return -1
	var count := 0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			if _channel_delta(before.get_pixel(x, y), after.get_pixel(x, y)) >= delta:
				count += 1
	return count


func _ratio(before: Image, after: Image, delta: float, region: Rect2i) -> float:
	var samples := _sample_count(region)
	if samples <= 0:
		return 1.0
	var count := _count(before, after, delta, region)
	return 1.0 if count < 0 else float(count) / float(samples)


func _black_ratio(image: Image, region: Rect2i) -> float:
	var samples := _sample_count(region)
	if image == null or samples <= 0:
		return 0.0
	var count := 0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			var color := image.get_pixel(x, y)
			if 255.0 * maxf(maxf(color.r, color.g), color.b) <= 10.0:
				count += 1
	return float(count) / float(samples)


func _mean_luma(image: Image, region: Rect2i) -> float:
	var samples := _sample_count(region)
	if image == null or samples <= 0:
		return 0.0
	var total := 0.0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			var color := image.get_pixel(x, y)
			total += 255.0 * (0.299 * color.r + 0.587 * color.g + 0.114 * color.b)
	return total / float(samples)


func _sample_count(region: Rect2i) -> int:
	return int(ceil(float(region.size.x) / 2.0)) * int(ceil(float(region.size.y) / 2.0))


func _channel_delta(a: Color, b: Color) -> float:
	return 255.0 * maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


func _finish() -> void:
	for line in _metrics:
		print("tower_node_arrival_cloud_reveal_vulkan_qa: " + line)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_node_arrival_cloud_reveal_vulkan_qa: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("tower_node_arrival_cloud_reveal_vulkan_qa: " + label)
