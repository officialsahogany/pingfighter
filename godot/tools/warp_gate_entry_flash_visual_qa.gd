extends SceneTree

# 피드백22-18 / 배치 CE — 건곤환문 차원문 번쩍 실창 Vulkan 픽셀 QA.
#
# 판정: 통과한 쪽 벽문만 밝아진다.
#
# 짝 비교로 재야 한다. 상시 파티클은 방출을 켠 뒤 수명만큼 채워지므로,
# 슬롯 구성이 다른 두 장을 비교하면 섬광과 무관한 밝기 표류가 섞인다.
# 그래서 섬광 슬롯을 **켠 채로 두고 엔벨로프만** 0 / 정점 / 감쇠로 바꾼다.
#   A 왼쪽 슬롯, 엔벨로프 0      (통과 전 기준선)
#   B 왼쪽 슬롯, 정점 55ms
#   C 왼쪽 슬롯, 감쇠 200ms
#   D 오른쪽 슬롯, 엔벨로프 0    (거울 기준선)
#   E 오른쪽 슬롯, 정점 55ms
# 좌/우 벽 띠 휘도를 같은 짝의 기준선 대비로 본다. 통과하지 않은 쪽이 같이
# 밝아지면 "양쪽 다 번쩍" 오답이므로 RED 다.

const WarpGateFxHost := preload("res://scripts/characters/smasher_warp_gate_fx_host.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(760.0, 750.0)
const DOOR_Y := 392.0
const DOOR_SIZE := 236.0
const FLASH_SIZE := 196.0
const PEAK_ELAPSED_SEC := 0.055
const DECAY_ELAPSED_SEC := 0.200
# 엔벨로프 총 길이(355ms)를 넘긴 값 — 섬광이 완전히 꺼진 기준선.
const OFF_ELAPSED_SEC := 0.900
const SETTLE_FRAMES := 72
# 벽 띠 표본 폭(게임 좌표). 문 지름보다 넉넉히 잡아 겹 전체를 담는다.
const WALL_SAMPLE_WIDTH := 190.0

class CaptureCanvas:
	extends Node2D

	var render_scale := 1.0
	var game_offset := Vector2.ZERO

	func _draw() -> void:
		var viewport_size: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, viewport_size), Color(0.006, 0.010, 0.022), true)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		# 실제 배틀 플레이필드에 가까운 어두운 바닥. ADD 발광 예산을 재려면
		# 흰 배경이 아니라 어두운 판 위에서 봐야 한다(GRT-047).
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.020, 0.030, 0.056), true)
		for row in range(9):
			var y: float = 70.0 + float(row) * 72.0
			draw_line(Vector2(0.0, y), Vector2(GAME_SIZE.x, y), Color(0.16, 0.42, 0.68, 0.07), 1.0)
		# 한미량 패들 자리 표식.
		draw_rect(Rect2(302.0, 668.0, 155.0, 50.0), Color(0.20, 0.44, 0.66, 0.55), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _failures: Array[String] = []
var _canvas: CaptureCanvas = null
var _host: Node2D = null
var _render_scale := 1.0
var _game_offset := Vector2.ZERO


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	root_window.size = VIEW_SIZE
	await process_frame

	var viewport_size: Vector2 = Vector2(VIEW_SIZE)
	_render_scale = minf(viewport_size.x / GAME_SIZE.x, viewport_size.y / GAME_SIZE.y)
	_game_offset = (viewport_size - GAME_SIZE * _render_scale) * 0.5

	_canvas = CaptureCanvas.new()
	_canvas.render_scale = _render_scale
	_canvas.game_offset = _game_offset
	root_window.add_child(_canvas)

	WarpGateFxHost.prewarm_assets()
	_host = WarpGateFxHost.new()
	_canvas.add_child(_host)
	await process_frame

	var output_dir: String = _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_failures.append("could not create output directory: %s" % output_dir)
		_finish()
		return

	# 왼쪽 통과 짝. 슬롯 구성을 고정한 뒤 상시 파티클이 정상 밀도에 이를
	# 때까지 재우고, 그 다음부터는 엔벨로프만 갈아 끼운다.
	var left_states: Array = [_steady_left(), _steady_right(), _flash(-1, 4242)]
	await _settle(left_states)
	var left_base: Image = await _capture("a_before", output_dir, left_states, 2, OFF_ELAPSED_SEC)
	var left_peak: Image = await _capture("b_left_entry_peak", output_dir, left_states, 2, PEAK_ELAPSED_SEC)
	var left_decay: Image = await _capture("c_left_entry_decay", output_dir, left_states, 2, DECAY_ELAPSED_SEC)

	# 오른쪽 통과 짝. 섬광 슬롯만 반대 벽으로 옮기고 같은 절차를 반복한다.
	var right_states: Array = [_steady_left(), _steady_right(), _flash(1, 4244)]
	await _settle(right_states)
	var right_base: Image = await _capture("d_before_right", output_dir, right_states, 2, OFF_ELAPSED_SEC)
	var right_peak: Image = await _capture("e_right_entry_peak", output_dir, right_states, 2, PEAK_ELAPSED_SEC)

	_verify(left_base, left_peak, left_decay, right_base, right_peak)
	_finish()


# 상시 파티클(수명 최대 0.72s)이 정상 밀도에 이를 때까지 돌린다. 여기서
# 재우지 않으면 첫 장만 어두워 모든 후속 장이 밝아 보인다.
func _settle(states: Array) -> void:
	_host.sync_state(states, true)
	_host.seed_entry_flash_elapsed_for_tests(2, OFF_ELAPSED_SEC)
	for _frame in range(SETTLE_FRAMES):
		_host.sync_state(states, true)
		_host.seed_entry_flash_elapsed_for_tests(2, OFF_ELAPSED_SEC)
		_canvas.queue_redraw()
		await process_frame


func _steady_left() -> Dictionary:
	return _state(Vector2(_wall_center_x(-1, DOOR_SIZE), DOOR_Y), DOOR_SIZE, -1, "active", 1000)


func _steady_right() -> Dictionary:
	return _state(Vector2(_wall_center_x(1, DOOR_SIZE), DOOR_Y), DOOR_SIZE, 1, "active", 1000)


func _flash(side: int, spawn_msec: int) -> Dictionary:
	# 캡처마다 spawn_msec 을 달리해 슬롯이 실제로 재점화되게 한다. 그래야
	# open_brightness 조건이 B / C / D 에서 같아져 섬광 엔벨로프만 비교된다.
	var kind: String = "entry_flash_left" if side < 0 else "entry_flash_right"
	return _state(Vector2(_wall_center_x(side, FLASH_SIZE), DOOR_Y), FLASH_SIZE, side, kind, spawn_msec)


func _wall_center_x(side: int, size: float) -> float:
	var radius_x: float = maxf(1.0, size * 0.24)
	var center_offset: float = radius_x * 0.34
	if side < 0:
		return center_offset
	return GAME_SIZE.x - center_offset


func _state(center: Vector2, size: float, side: int, kind: String, spawn_msec: int) -> Dictionary:
	var tint := Color(0.92, 0.45, 1.0, 0.88)
	var hot := Color(1.0, 0.84, 0.36)
	if kind.begins_with("entry_flash"):
		tint = Color(0.98, 0.62, 1.0, 0.96)
		hot = Color(1.0, 0.94, 0.72)
	return {
		"screen_center": _game_offset + center * _render_scale,
		"screen_size": size * _render_scale,
		"side": side,
		"kind": kind,
		"alpha": 1.0,
		"progress": 0.0,
		"spawn_msec": spawn_msec,
		"tint": tint,
		"hot": hot,
	}


func _capture(
	capture_name: String,
	output_dir: String,
	states: Array,
	flash_slot: int,
	flash_elapsed_sec: float
) -> Image:
	_host.sync_state(states, true)
	if flash_slot >= 0:
		_host.seed_entry_flash_elapsed_for_tests(flash_slot, flash_elapsed_sec)
		# 씨앗을 심은 뒤 유니폼과 즉시모드 겹을 같은 값으로 다시 굽는다.
		# spawn_msec 이 그대로라 재점화되지 않으므로 씨앗은 살아남는다.
		_host.sync_state(states, true)
	_canvas.queue_redraw()
	await process_frame
	await process_frame

	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_failures.append("%s capture was empty" % capture_name)
		return null
	if image.get_size() != VIEW_SIZE:
		_failures.append("%s expected %s, got %s" % [capture_name, VIEW_SIZE, image.get_size()])
	var output_path: String = output_dir.path_join(
		"warp_gate_entry_flash_%s_%dx%d.png" % [capture_name, VIEW_SIZE.x, VIEW_SIZE.y]
	)
	if image.save_png(output_path) != OK:
		_failures.append("%s capture save failed: %s" % [capture_name, output_path])
	else:
		print("warp_gate_entry_flash_visual_qa: saved %s" % output_path)
	return image


func _wall_luma(image: Image, side: int) -> float:
	if image == null:
		return 0.0
	var left_game_x: float = 0.0 if side < 0 else GAME_SIZE.x - WALL_SAMPLE_WIDTH
	var origin := Vector2i(_game_offset + Vector2(left_game_x, DOOR_Y - 190.0) * _render_scale)
	var span := Vector2i(Vector2(WALL_SAMPLE_WIDTH, 380.0) * _render_scale)
	var total := 0.0
	var y := 0
	# 2픽셀 스텝 — 판정에 필요한 밝기 합만 뽑고 QA 시간을 아낀다.
	while y < span.y:
		var x := 0
		while x < span.x:
			var probe := origin + Vector2i(x, y)
			if probe.x >= 0 and probe.y >= 0 and probe.x < image.get_width() and probe.y < image.get_height():
				var color: Color = image.get_pixelv(probe)
				total += color.r * 0.30 + color.g * 0.59 + color.b * 0.11
			x += 2
		y += 2
	return total


func _verify(
	left_base: Image,
	left_peak: Image,
	left_decay: Image,
	right_base: Image,
	right_peak: Image
) -> void:
	if left_base == null or left_peak == null or left_decay == null:
		return
	if right_base == null or right_peak == null:
		return
	var left_pair_left: float = _wall_luma(left_base, -1)
	var left_pair_right: float = _wall_luma(left_base, 1)
	var right_pair_left: float = _wall_luma(right_base, -1)
	var right_pair_right: float = _wall_luma(right_base, 1)
	if left_pair_left <= 0.0 or left_pair_right <= 0.0 or right_pair_left <= 0.0 or right_pair_right <= 0.0:
		_failures.append("baseline doors did not render any light")
		return

	var crossed_left: float = _wall_luma(left_peak, -1) / left_pair_left
	var opposite_right: float = _wall_luma(left_peak, 1) / left_pair_right
	var decay_left: float = _wall_luma(left_decay, -1) / left_pair_left
	var crossed_right: float = _wall_luma(right_peak, 1) / right_pair_right
	var opposite_left: float = _wall_luma(right_peak, -1) / right_pair_left

	print(
		"warp_gate_entry_flash_visual_qa: crossed_left=%.3f opposite_right=%.3f decay_left=%.3f crossed_right=%.3f opposite_left=%.3f"
		% [crossed_left, opposite_right, decay_left, crossed_right, opposite_left]
	)

	if crossed_left < 1.25:
		_failures.append("the crossed left door did not visibly flash (gain %.3f)" % crossed_left)
	if opposite_right > 1.06:
		_failures.append("the opposite right door brightened during a left crossing (gain %.3f)" % opposite_right)
	if crossed_right < 1.25:
		_failures.append("the crossed right door did not visibly flash (gain %.3f)" % crossed_right)
	if opposite_left > 1.06:
		_failures.append("the opposite left door brightened during a right crossing (gain %.3f)" % opposite_left)
	# 결정적 판정: 통과한 문의 증가분이 반대쪽 증가분보다 압도적이어야 한다.
	# 양쪽이 같이 번쩍이면 두 값이 붙어 이 단언이 RED 가 된다.
	if (crossed_left - 1.0) <= (opposite_right - 1.0) * 4.0:
		_failures.append(
			"left crossing did not favour the crossed door (crossed %.3f vs opposite %.3f)"
			% [crossed_left, opposite_right]
		)
	if (crossed_right - 1.0) <= (opposite_left - 1.0) * 4.0:
		_failures.append(
			"right crossing did not favour the crossed door (crossed %.3f vs opposite %.3f)"
			% [crossed_right, opposite_left]
		)
	if decay_left >= crossed_left:
		_failures.append("the flash did not decay (peak %.3f vs decay %.3f)" % [crossed_left, decay_left])
	if decay_left <= 1.0:
		_failures.append("the flash vanished before its decay tail (gain %.3f)" % decay_left)


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		var text: String = str(argument)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/warp_gate_entry_flash")


func _finish() -> void:
	if _host != null:
		_host.tear_down(true)
	if _canvas != null:
		_canvas.queue_free()
	await process_frame
	if _failures.is_empty():
		print("warp_gate_entry_flash_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
