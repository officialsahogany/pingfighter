extends SceneTree

# 스테이지7 아카무 "구름장막" 연막 실창(Vulkan) 픽셀 QA.
#
# 같은 컨텍스트를 두 번 캡처한다. 기하·중심·알파 봉투가 완전히 같으므로 두
# 캡처의 차이는 오직 그리는 방식의 차이다.
#   before — 호스트 파이프라인을 내려 렌더러의 절차 폴백이 그린다
#            (채운 타원 1 + 나선 배치 채움 원 50~60).
#   after  — 착지 상태 그대로(전용 연막 셰이더 쿼드).
#
# 판정 축 셋
#   1) coverage — 은신 계약. 연막은 보스를 가려야 한다. after 가 before 보다
#      크게 얇아지면 RED. 셰이더가 예쁘지만 안 가리면 스킬이 죽는다.
#   2) edge_soft — 실루엣이 매끈한 타원이 아니라 찢어진 자락이어야 한다.
#      경계 밴드에서 부분 알파 비율. 폴백은 하드 타원 채움이라 낮다.
#   3) interior_std — 본체 안 구조. 평평한 채움이 아니라 밀도 결·자기 그림자·
#      산란이 있어야 한다.
#   4) occlusion — 은신 계약의 **진짜** 축. coverage 는 "연기가 닿았는가"만 세서
#      반투명 연기도 GREEN 이었다(공허 GREEN — 사용자 실플레이에서 "반투명이라
#      캐릭터가 그대로 보인다"로 잡혔다). 연막 아래에 밝은 미끼 사각을 깔고
#      그 미끼가 얼마나 **안 비치는가**를 센다. 고체 위상(alpha=1.0)에서는
#      미끼가 사실상 전부 가려져야 한다.
#
# 헤드리스 스모크는 노드/유니폼/생명주기 계약만 본다. 픽셀 판정은 여기다.

const PlayfieldRenderer := preload(
	"res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd"
)
const CloudVeilFxHost := preload(
	"res://scripts/stages/stage7/stage7_akamu_cloud_veil_fx_host.gd"
)

# 플레이필드 = 풀 캔버스 760x750. 레거시 80px 인셋을 넣지 않는다.
const VIEW_SIZE := Vector2i(760, 750)
const CLOUD_CENTER := Vector2(380.0, 300.0)
# 아카무 무대의 어두운 바닥. 연막 판정은 이 위에서 한다.
const DARK_STAGE := Color(0.031, 0.027, 0.055)
const FIXED_ELAPSED := 2.75
const LOGICAL_SIZE := Vector2(235.0, 56.0)
# 지면선 바로 아래는 페더 구간이라 몇 px 여유를 두고 센다. 그 아래로는 0 이어야
# 한다 — "바닥 아래로도 형성된다"는 사용자 실플레이 지적을 픽셀로 봉인한다.
const GROUND_LEAK_MARGIN_PX := 2
# 연막이 덮어야 할 보스 몸 영역(은신 계약 판정 창).
# ⚠ 지면선(center.y + LOGICAL_SIZE.y*0.5 = 328) **위**에 둔다. 보스는 지면에
# 서 있으므로 몸이 지면 아래로 내려가지 않는다. 1차 판본은 이 창이 지면선을
# 걸치고 있어서, 지면 아래를 끊는 정상 동작이 "은신 실패"로 잡혔다.
const BOSS_RECT := Rect2(280.0, 224.0, 200.0, 96.0)
# 은신 미끼. 연막이 가려야 할 자리에 까는 밝은 사각(플레이어 캐릭터 대역).
# 연막 본체 색(luma 0.1~0.3)과 멀리 떨어진 밝기라 비치면 바로 잡힌다.
const DECOY_COLOR := Color(0.92, 0.94, 0.90)
# 이 luma 아래면 "가려졌다". 불투명 연막 위 밝은 정기 알갱이·차크라 산란은
# 국소이고 드물어서 비율 상한으로 흡수한다. 반투명(alpha 0.5) 연막은 미끼 위에서
# luma 0.55+ 로 올라와 이 문턱을 넘는다.
const OCCLUDED_LUMA_MAX := 0.45
const OCCLUSION_MIN := 0.97

var _failures: Array[String] = []
var _report: Array[String] = []
var _metrics: Dictionary = {}


class CloudDrawProbe:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}

	func _draw() -> void:
		if renderer != null:
			renderer.draw_overlay(self, context, Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	# 프로젝트는 논리 2020x1246 에 stretch "canvas_items" 다. 그대로 두면 760x750
	# 창에서 캔버스가 0.376 배로 축소돼 연막이 좌상단에 조그맣게 찍히고 배경도
	# 화면 일부만 덮어 측정이 무의미해진다(V5 가 겪은 공허 GREEN).
	root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root_window.content_scale_size = VIEW_SIZE
	root_window.size = VIEW_SIZE

	var output_dir: String = _resolve_output_dir()
	DirAccess.make_dir_recursive_absolute(output_dir)

	await _capture_phase("before", output_dir)
	await _capture_phase("after", output_dir)
	# 은신 축. 미끼는 coverage/interior 지표를 오염시키므로 별도 캡처로 잰다.
	await _capture_occlusion("decoy_bare", output_dir, false)
	await _capture_occlusion("decoy_veiled", output_dir, true)
	_compare_phases()
	_finish()


func _capture_phase(phase: String, output_dir: String) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = DARK_STAGE
	backdrop.position = Vector2.ZERO
	backdrop.size = Vector2(VIEW_SIZE)
	get_root().add_child(backdrop)

	var renderer: Object = PlayfieldRenderer.new()
	if phase == "after":
		renderer.prewarm_assets()
	else:
		# 폴백 레그. 파이프라인을 내려 두면 렌더러가 절차 경로로 그린다.
		CloudVeilFxHost.debug_reset_static_cache()

	var probe := CloudDrawProbe.new()
	probe.renderer = renderer
	probe.context = _build_context()
	get_root().add_child(probe)

	# 호스트가 call_deferred 로 붙고 노드 풀을 만들 시간을 준다.
	for _index in range(8):
		probe.queue_redraw()
		await process_frame

	var image: Image = await _grab()
	_verify_dark_backdrop(image, phase)
	_save(image, "%s/cloud_veil_%s.png" % [output_dir, phase])
	_metrics[phase] = _measure(image)
	_report.append(
		"%s: coverage=%.4f edge_soft=%.4f interior_std=%.4f"
		% [
			phase,
			float(_metrics[phase].get("coverage", 0.0)),
			float(_metrics[phase].get("edge_soft", 0.0)),
			float(_metrics[phase].get("interior_std", 0.0)),
		]
	)

	if renderer.has_method("reset"):
		renderer.reset()
	probe.queue_free()
	backdrop.queue_free()
	await process_frame


# 은신 캡처. 밝은 미끼 사각을 연막 아래에 깔고, with_veil 이면 착지 셰이더
# 연막(alpha=1.0 고체 위상)을 그 위에 그린다. bare 레그는 미끼가 실제로 찍히는지
# 증명하는 표본 위생(공허 GREEN 차단)이다.
func _capture_occlusion(phase: String, output_dir: String, with_veil: bool) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = DARK_STAGE
	backdrop.position = Vector2.ZERO
	backdrop.size = Vector2(VIEW_SIZE)
	get_root().add_child(backdrop)

	var decoy := ColorRect.new()
	decoy.color = DECOY_COLOR
	decoy.position = BOSS_RECT.position
	decoy.size = BOSS_RECT.size
	get_root().add_child(decoy)

	var renderer: Object = null
	var probe: CloudDrawProbe = null
	if with_veil:
		renderer = PlayfieldRenderer.new()
		renderer.prewarm_assets()
		probe = CloudDrawProbe.new()
		probe.renderer = renderer
		probe.context = _build_context()
		get_root().add_child(probe)
		for _index in range(8):
			probe.queue_redraw()
			await process_frame
	else:
		for _index in range(2):
			await process_frame

	var image: Image = await _grab()
	_verify_dark_backdrop(image, phase)
	_save(image, "%s/cloud_veil_%s.png" % [output_dir, phase])
	_metrics[phase] = _measure_occlusion(image)
	_report.append(
		"%s: occlusion=%.4f (decoy px hidden %d / %d, mean luma %.4f)"
		% [
			phase,
			float(_metrics[phase].get("occlusion", 0.0)),
			int(_metrics[phase].get("hidden", 0)),
			int(_metrics[phase].get("total", 0)),
			float(_metrics[phase].get("mean_luma", 0.0)),
		]
	)

	if renderer != null and renderer.has_method("reset"):
		renderer.reset()
	if probe != null:
		probe.queue_free()
	decoy.queue_free()
	backdrop.queue_free()
	await process_frame


# 미끼 사각 안에서 luma 가 문턱 아래인 픽셀 비율 = 가려진 비율.
func _measure_occlusion(image: Image) -> Dictionary:
	var hidden: int = 0
	var total: int = 0
	var luma_sum: float = 0.0
	var x0: int = int(BOSS_RECT.position.x) + 1
	var y0: int = int(BOSS_RECT.position.y) + 1
	var x1: int = int(BOSS_RECT.end.x) - 1
	var y1: int = int(BOSS_RECT.end.y) - 1
	for y in range(y0, y1):
		for x in range(x0, x1):
			var luma: float = _luma(image.get_pixel(x, y))
			total += 1
			luma_sum += luma
			if luma < OCCLUDED_LUMA_MAX:
				hidden += 1
	return {
		"occlusion": float(hidden) / maxf(1.0, float(total)),
		"hidden": hidden,
		"total": total,
		"mean_luma": luma_sum / maxf(1.0, float(total)),
	}


func _build_context() -> Dictionary:
	return {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"current_stage": 7,
		"boss_pos": Vector2(BOSS_RECT.position.x, BOSS_RECT.position.y),
		"boss_paddle_size": Vector2(BOSS_RECT.size.x, 40.0),
		"stage7_akamu_cloud": {
			"active": true,
			"alpha": 1.0,
			"elapsed_sec": FIXED_ELAPSED,
			"expand_progress": 1.0,
			"center": CLOUD_CENTER,
			"logical_size": Vector2(235.0, 56.0),
		},
	}


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var texture: ViewportTexture = get_root().get_texture()
	return texture.get_image()


func _save(image: Image, path: String) -> void:
	var err: int = image.save_png(path)
	if err != OK:
		_failures.append("failed to save capture: %s (err=%d)" % [path, err])


# 세 축을 한 번에 잰다.
func _measure(image: Image) -> Dictionary:
	var w: int = image.get_width()
	var h: int = image.get_height()
	var center := CLOUD_CENTER
	# 지속 위상의 공칭 반지름(_resolve_cloud_draw_profile 과 같은 식).
	var full := Vector2(235.0, 56.0) + Vector2(253.0 * 2.0, 253.0 * 2.0 + 138.0)
	var radii := Vector2(full.x * 0.85, full.y * 0.65) * 0.5

	var ground_line_y: float = center.y + LOGICAL_SIZE.y * 0.5
	var boss_covered: int = 0
	var boss_total: int = 0
	var edge_partial: int = 0
	var edge_total: int = 0
	var interior_sum: float = 0.0
	var interior_sq: float = 0.0
	var interior_n: int = 0

	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var px := Vector2(float(x), float(y))
			var col: Color = image.get_pixel(x, y)
			var delta: float = _distance_from_backdrop(col)
			var covered: bool = delta > 0.02

			if BOSS_RECT.has_point(px):
				boss_total += 1
				if covered:
					boss_covered += 1

			var nx: float = (px.x - center.x) / maxf(1.0, radii.x)
			var ny: float = (px.y - center.y) / maxf(1.0, radii.y)
			var r: float = sqrt(nx * nx + ny * ny)
			# 경계 밴드. 하드 타원 채움은 여기서 0/1 로만 갈리고, 침식된
			# 실루엣은 부분 알파가 넓게 퍼진다.
			# ⚠ 지면 접촉면은 침식 지표에서 뺀다. 착지한 연막의 바닥은 **하드
			# 라인이 정답**이라 여기를 포함하면 올바른 지면 절단이 "덜 침식됨"
			# 으로 잡힌다. 자유 실루엣(공중 자락)만 재는 것이 이 지표의 뜻이다.
			if r >= 0.82 and r <= 1.18 and px.y < ground_line_y:
				edge_total += 1
				if delta > 0.015 and delta < 0.30:
					edge_partial += 1
			elif r < 0.70 and covered:
				var luma: float = _luma(col)
				interior_sum += luma
				interior_sq += luma * luma
				interior_n += 1

	var interior_std: float = 0.0
	if interior_n > 1:
		var mean: float = interior_sum / float(interior_n)
		var variance: float = maxf(0.0, interior_sq / float(interior_n) - mean * mean)
		interior_std = sqrt(variance)

	# 지면선 아래 누출. 착지한 연막이므로 지면 아래에는 아무것도 없어야 한다.
	# 구조 단언으로는 안 잡힌다(GRT-045 계열) — 픽셀에서 직접 센다.
	var ground_y: float = ground_line_y
	var below_lit: int = 0
	var below_total: int = 0
	for y in range(int(ground_y) + GROUND_LEAK_MARGIN_PX, h, 2):
		for x in range(0, w, 2):
			below_total += 1
			if _distance_from_backdrop(image.get_pixel(x, y)) > 0.02:
				below_lit += 1

	return {
		"coverage": float(boss_covered) / maxf(1.0, float(boss_total)),
		"edge_soft": float(edge_partial) / maxf(1.0, float(edge_total)),
		"interior_std": interior_std,
		"below_ground_lit": below_lit,
		"below_ground_total": below_total,
	}


func _compare_phases() -> void:
	var before: Dictionary = _metrics.get("before", {})
	var after: Dictionary = _metrics.get("after", {})
	if before.is_empty() or after.is_empty():
		_failures.append("both phases must produce metrics")
		return

	var cov_before: float = float(before.get("coverage", 0.0))
	var cov_after: float = float(after.get("coverage", 0.0))
	# 은신 계약이 미학보다 우선한다. 예뻐도 안 가리면 스킬이 죽는다.
	_expect(
		cov_after >= 0.80,
		"veil must conceal the boss body (after coverage=%.4f < 0.80)" % cov_after
	)
	_expect(
		cov_after >= cov_before - 0.08,
		"shader veil must not conceal materially less than the fallback (%.4f vs %.4f)"
			% [cov_after, cov_before]
	)

	var edge_before: float = float(before.get("edge_soft", 0.0))
	var edge_after: float = float(after.get("edge_soft", 0.0))
	_expect(
		edge_after > edge_before,
		"eroded silhouette must feather more than the hard ellipse fill (%.4f vs %.4f)"
			% [edge_after, edge_before]
	)

	var std_before: float = float(before.get("interior_std", 0.0))
	var std_after: float = float(after.get("interior_std", 0.0))
	_expect(
		std_after > std_before * 0.9,
		"veil interior must keep at least the fallback's structure (%.4f vs %.4f)"
			% [std_after, std_before]
	)

	# 착지 계약. 지면선 아래에는 연막이 없어야 한다.
	var leak_after: int = int(after.get("below_ground_lit", -1))
	_expect(
		leak_after == 0,
		"landed veil must not form below the ground line (after leak=%d / %d px sampled)"
			% [leak_after, int(after.get("below_ground_total", 0))]
	)
	# 폴백은 중심 대칭 타원이라 새는 것이 정상이다. 그 대비가 곧 이 단언이
	# 실제로 무는 축이라는 증거다 — before 에서 0 이 나오면 표본이 잘못된 것이다.
	_expect(
		int(before.get("below_ground_lit", 0)) > 0,
		"the symmetric fallback should leak below the ground line (sanity: the probe can see it)"
	)

	# 은신 계약(진짜 축). 고체 위상의 연막 아래 미끼는 비치면 안 된다.
	var bare: Dictionary = _metrics.get("decoy_bare", {})
	var veiled: Dictionary = _metrics.get("decoy_veiled", {})
	if bare.is_empty() or veiled.is_empty():
		_failures.append("both occlusion legs must produce metrics")
		return
	var occ_bare: float = float(bare.get("occlusion", 1.0))
	var occ_veiled: float = float(veiled.get("occlusion", 0.0))
	# 표본 위생. 미끼가 실제로 찍히지 않으면 veiled 가 공허하게 GREEN 이 된다.
	_expect(
		occ_bare < 0.05,
		"bare decoy must be visible before the veil is drawn (sanity: occlusion=%.4f)" % occ_bare
	)
	_expect(
		occ_veiled >= OCCLUSION_MIN,
		"solid-phase veil must actually hide what is under it (occlusion=%.4f < %.2f; a translucent body shows the character through)"
			% [occ_veiled, OCCLUSION_MIN]
	)


func _verify_dark_backdrop(image: Image, phase: String) -> void:
	# 배경 위생. 캔버스가 화면 일부만 덮으면 측정이 통째로 무의미해진다.
	var corners := [
		Vector2i(2, 2),
		Vector2i(image.get_width() - 3, 2),
		Vector2i(2, image.get_height() - 3),
		Vector2i(image.get_width() - 3, image.get_height() - 3),
	]
	for corner in corners:
		var col: Color = image.get_pixel(corner.x, corner.y)
		if _distance_from_backdrop(col) > 0.06:
			_failures.append(
				"%s: backdrop must cover the whole capture (corner %s = %s)"
					% [phase, str(corner), str(col)]
			)
			return


func _distance_from_backdrop(col: Color) -> float:
	return (
		absf(col.r - DARK_STAGE.r)
		+ absf(col.g - DARK_STAGE.g)
		+ absf(col.b - DARK_STAGE.b)
	) / 3.0


func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722


func _resolve_output_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/stage7_cloud_veil")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	for line in _report:
		print("stage7_akamu_cloud_veil_visual_qa: %s" % line)
	if _failures.is_empty():
		print("stage7_akamu_cloud_veil_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
