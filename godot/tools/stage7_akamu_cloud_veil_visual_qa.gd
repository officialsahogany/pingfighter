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
#   5) lane — 실전 착지 기하(플레이어 열, 1334x750). 위 넷은 지면선이 화면 안에
#      있는 중간 착지를 재지만 실전 연막은 늘 플레이어 열에 착지해 지면선이 필드
#      바닥 아래로 내려간다. 플레이어 본체 대역에 전폭 미끼를 깔고 연막 유/무
#      캡처 차이로 투과율 지도를 뽑아, 중앙 대역은 바닥 행까지 불투명해야 하고
#      바닥 행의 본체 반폭이 윗행보다 좁아지면 안 된다(비껴 선 플레이어의 하단이
#      상단보다 더 비친다 — 사용자 실플레이 2026-09-22). 본체 반폭은 가로 배율
#      (사용자 2026-10-04 "가로 넓이를 20% 더 길게")을 반영한 하한도 넘어야 한다.
#   6) soles — 반투명 위상(4.0s·5.0s)의 발바닥 계약. 캐릭터 기둥마다 발바닥 행이
#      몸통 행보다 더 비치면 RED(사용자 2026-10-04 "플레이어캐릭터의 발바닥쪽이
#      보임"). 연막 본체가 지면 위에 떠 있으면 겹침 가림의 아랫변이 발바닥 위로
#      올라가, 비껴 선 캐릭터의 발바닥이 몸통보다 먼저 비친다.
#
# 헤드리스 스모크는 노드/유니폼/생명주기 계약만 본다. 픽셀 판정은 여기다.

const PlayfieldRenderer := preload(
	"res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd"
)
const CloudVeilFxHost := preload(
	"res://scripts/stages/stage7/stage7_akamu_cloud_veil_fx_host.gd"
)
const CloudState := preload("res://scripts/stages/stage7/stage7_akamu_cloud_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const CLOUD_VEIL_FX_HOST_NAME := "Stage7AkamuCloudVeilFxHost"
# 셰이더 시드. 생산 호스트는 인스턴스 id 로 시드를 뽑아 실행마다 결이 달라지고, 그
# 결이 지면 접촉 요철·침식 자락을 흔들어 지표가 실행마다 1~3% 씩 움직였다. 캡처
# 직전에 고정해 실행 간 판정을 결정적으로 만든다(시계는 FIXED_ELAPSED).
const FIXED_SEED := 0.37

# 플레이필드 = 풀 캔버스 760x750. 레거시 80px 인셋을 넣지 않는다.
const VIEW_SIZE := Vector2i(760, 750)
# 플레이어 열 레그. 실전 연막은 항상 플레이어 열에 착지한다(착지 중심 = 플레이어
# 중심 - 40 + 80). 위 레그들은 지면선이 화면 안에 있는 중간 착지를 재고, 이 레그는
# 풀블리드 데스크톱 전장(1334x750, 플레이어 열 688)에서 착지선(781)이 필드 바닥
# 아래로 내려간 실전 기하를 생산 클라우드 상태 그대로 재현해, 플레이어 본체 대역이
# 바닥 행까지 가려지는지 잰다. 미끼 없이/있이 두 캡처(같은 호스트·시드·시계)의
# 차이로 투과율(1-alpha)을 직접 뽑는다 — luma 문턱(OCCLUDED_LUMA_MAX)은 살짝
# 비치는 띠(투과 10~20%)를 못 잡는다(사용자 실플레이 2026-09-22 "캐릭터 하단이
# 살짝 보임"이 바로 그 띠였다).
const LANE_VIEW_SIZE := Vector2i(1334, 750)
const PLAYER_PADDLE_SIZE := Vector2(155.0, 50.0)
# 플레이어 본체 스프라이트 rect 는 패들 아랫변보다 12px 더 내려온다
# (stage1_player_actor_renderer 의 player_visual_rect). 풀블리드 열에서는 그 끝이
# 정확히 필드 바닥(750)이다.
const PLAYER_SPRITE_OVERHANG_PX := 12.0
# 행 평균 투과율 상한(중앙 대역). 바닥 행까지 전부 이 아래여야 한다.
const LANE_ROW_TRANSMISSION_MAX := 0.03
# 바닥 행 본체 반폭 / 윗행 본체 반폭 하한. 지면 쪽으로 좁아지는 돔(종전 0.92 안팎)이면
# 비껴 선 플레이어의 바닥 행이 윗행보다 더 비친다. 자락이 바닥까지 퍼지면 1.0 이상.
const LANE_CORE_BOTTOM_RATIO_MIN := 0.98
# 표본 위생: 미끼가 실제로 찍히고(맨 미끼 luma), 연막이 그 대역 위에 실제로 있다.
const LANE_BARE_DECOY_LUMA_MIN := 0.85
const LANE_VEIL_PRESENCE_MIN := 0.05
# 프로파일 행 폭(윗행/바닥행 평균)과 x 대역(플레이어 중심 - 연막 중심, px).
const LANE_PROFILE_ROWS := 12
const LANE_PROFILE_DX: Array[int] = [-320, -240, -160, -80, 0, 80, 160, 240, 320]
# 본체 반폭(투과 < 0.5 연속, 윗행·바닥행 각각) 하한. 가로 배율 1.0 판본은 273/281px 였고 1.2 배 판본은 330 안팎이다.
const LANE_CORE_HALF_WIDTH_MIN := 320.0
# 발바닥 레그. 반투명 위상 두 곳(필드 경과 초)에서 캐릭터 기둥별 몸통 행 대 발바닥 행 투과율을 잰다.
# 미끼는 몸통 윗부분(640)부터 스프라이트 rect 아랫변(필드 바닥)까지 전폭으로 깐다.
const SEMI_PHASE_SEC: Array[float] = [4.0, 5.0]
const SEMI_PROFILE_DX: Array[int] = [0, -120, 120, -200, 200, -240, 240]
const BODY_DECOY_TOP := 640.0
const BODY_TORSO_ROWS := Vector2(650.0, 700.0)
# 캐릭터 기둥 반폭. 패들 폭(155)이 아니라 스프라이트 본체 폭이다(한미량 ±38, 세린 ±25 실측).
const BODY_COLUMN_HALF_WIDTH := 40.0
# 발바닥 행 투과율 - 몸통 행 투과율 상한. 본체가 떠 있던 판본은 dx=±200·±240 에서 +0.07~+0.09 였다.
const SOLE_OVER_TORSO_MAX := 0.03
const CLOUD_CENTER := Vector2(380.0, 300.0)
# 아카무 무대의 어두운 바닥. 연막 판정은 이 위에서 한다.
const DARK_STAGE := Color(0.031, 0.027, 0.055)
const FIXED_ELAPSED := 2.75
const LOGICAL_SIZE := Vector2(235.0, 56.0)
# 지면선 바로 아래는 페더 구간이라 몇 px 여유를 두고 센다. 그 아래로는 0 이어야
# 한다 — "바닥 아래로도 형성된다"는 사용자 실플레이 지적을 픽셀로 봉인한다.
const GROUND_LEAK_MARGIN_PX := 2
# 연막이 덮어야 할 보스 몸 영역(은신 계약 판정 창).
# ⚠ 지면선(렌더러 프로필 ground_y = 착지 중심 + 가라앉힘 + LOGICAL_SIZE.y*0.5 = 368)
# **위**에 둔다. 보스는 지면에 서 있으므로 몸이 지면 아래로 내려가지 않는다. 1차
# 판본은 이 창이 지면선을 걸치고 있어서, 지면 아래를 끊는 정상 동작이 "은신
# 실패"로 잡혔다.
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
	# 플레이어 열 레그는 창 크기를 바꾸므로 760 레그들 뒤에 둔다.
	await _capture_lane_transmission(output_dir)
	await _capture_lane_semi_soles(output_dir)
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
	_pin_veil_seed(probe)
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
		_pin_veil_seed(probe)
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


# 플레이어 열 레그. 생산 클라우드 상태(try_start → pre → down 착지 → 전개 완료)가
# 낸 draw_context 를 그대로 렌더러에 먹여 실전 착지 기하를 만든다. 세 캡처:
#   veiled       — 연막만(미끼 숨김)
#   veiled_decoy — 연막 + 미끼. 같은 프로브·호스트·시드·시계라 연막 픽셀은 동일하고
#                  차이는 오직 미끼가 비친 만큼이다.
#   bare_decoy   — 미끼만(프로브 숨김). 표본 위생.
# 미끼는 플레이어 본체 대역(패들 윗변 ~ 스프라이트 rect 아랫변 = 필드 바닥)을 전폭으로
# 덮는 띠다. 한 쌍의 캡처에서 투과율 지도를 뽑고, 플레이어가 설 수 있는 x 대역마다
# 행 프로파일(윗행 vs 바닥행)을 본다 — 타원 자락이 바닥 쪽에서 좁아지면 바닥행
# 투과율이 윗행보다 커진다.
func _capture_lane_transmission(output_dir: String) -> void:
	var root_window: Window = get_root()
	root_window.content_scale_size = LANE_VIEW_SIZE
	root_window.size = LANE_VIEW_SIZE
	for _index in range(2):
		await process_frame

	var field := Vector2(LANE_VIEW_SIZE)
	var lane_y: float = WidthPolicy.get_player_lane_y(field.x, PLAYER_PADDLE_SIZE.y)
	var player_pos := Vector2(field.x * 0.5 - PLAYER_PADDLE_SIZE.x * 0.5, lane_y)
	var band_rect := Rect2(
		Vector2(0.0, lane_y),
		Vector2(field.x, PLAYER_PADDLE_SIZE.y + PLAYER_SPRITE_OVERHANG_PX)
	)

	var backdrop := ColorRect.new()
	backdrop.color = DARK_STAGE
	backdrop.position = Vector2.ZERO
	backdrop.size = field
	get_root().add_child(backdrop)

	var decoy := ColorRect.new()
	decoy.color = DECOY_COLOR
	decoy.position = band_rect.position
	decoy.size = band_rect.size
	decoy.visible = false
	get_root().add_child(decoy)

	var renderer: Object = PlayfieldRenderer.new()
	renderer.prewarm_assets()
	var probe := CloudDrawProbe.new()
	probe.renderer = renderer
	probe.context = _build_lane_context(field, player_pos)
	get_root().add_child(probe)
	for _index in range(8):
		probe.queue_redraw()
		await process_frame
	_pin_veil_seed(probe)
	probe.queue_redraw()
	await process_frame

	var veiled: Image = await _grab()
	_verify_dark_backdrop(veiled, "lane_veiled")
	_save(veiled, "%s/cloud_veil_lane_veiled.png" % output_dir)
	decoy.visible = true
	probe.queue_redraw()
	await process_frame
	var veiled_decoy: Image = await _grab()
	_save(veiled_decoy, "%s/cloud_veil_lane_veiled_decoy.png" % output_dir)
	probe.visible = false
	await process_frame
	var bare: Image = await _grab()
	_save(bare, "%s/cloud_veil_lane_bare_decoy.png" % output_dir)

	var cloud: Dictionary = probe.context.get("stage7_akamu_cloud", {})
	var center: Vector2 = _as_vector2(cloud.get("center", Vector2.ZERO), Vector2.ZERO)
	var lane_profile: Dictionary = renderer.get_debug_cloud_draw_profile(cloud)
	var map: Dictionary = _measure_transmission_map(veiled, veiled_decoy, band_rect)
	var center_band := Rect2(player_pos, Vector2(PLAYER_PADDLE_SIZE.x, band_rect.size.y))
	var bare_luma: float = _mean_luma(bare, center_band)
	var veil_presence: float = _mean_backdrop_distance(veiled, center_band)
	_report.append(
		"lane: landing=%s ellipse_center=%s ellipse_size=%s ground_y=%.1f band=%s bare_luma=%.3f veil_presence=%.3f"
		% [
			str(center),
			str(lane_profile.get("ellipse_center", Vector2.ZERO)),
			str(lane_profile.get("ellipse_size", Vector2.ZERO)),
			float(lane_profile.get("ground_y", 0.0)),
			str(band_rect),
			bare_luma,
			veil_presence,
		]
	)
	# x 대역 프로파일. dx = 플레이어 중심 - 연막 중심. 폭은 패들 폭.
	var center_profile: Dictionary = {}
	for dx in LANE_PROFILE_DX:
		var profile: Dictionary = _band_row_profile(map, center.x + float(dx), PLAYER_PADDLE_SIZE.x * 0.5)
		if dx == 0:
			center_profile = profile
		_report.append(
			"lane dx=%+d: top=%.4f bottom=%.4f max_row=%.4f@y%d"
			% [
				dx,
				float(profile.get("top", 0.0)),
				float(profile.get("bottom", 0.0)),
				float(profile.get("max_row", 0.0)),
				int(profile.get("max_row_y", -1)),
			]
		)
	_metrics["lane"] = center_profile
	# 실루엣 폭. 중앙 열에서 바깥으로 걸어 투과율이 0.5 를 넘는 첫 열까지가 본체
	# 반폭이다. 위 행과 바닥 행의 반폭을 비교한다 — 지면 쪽으로 좁아지는 돔이면
	# 바닥 반폭이 위보다 좁다.
	var span_top: float = _band_core_half_width(map, center.x, 0, LANE_PROFILE_ROWS)
	var span_bottom: float = _band_core_half_width(
		map, center.x, int(map.get("h", 0)) - LANE_PROFILE_ROWS, int(map.get("h", 0))
	)
	_metrics["lane_core_half_width"] = {"top": span_top, "bottom": span_bottom}
	_report.append(
		"lane core half-width (px, t<0.5 contiguous from center): top rows=%.1f bottom rows=%.1f"
		% [span_top, span_bottom]
	)

	# 표본 위생 둘. 미끼가 안 찍히거나 연막이 그 대역에 없으면 투과율 0 은 공허하다.
	_expect(
		bare_luma >= LANE_BARE_DECOY_LUMA_MIN,
		"lane: bare decoy must be visible before the veil is judged (sanity: luma=%.3f)" % bare_luma
	)
	_expect(
		veil_presence >= LANE_VEIL_PRESENCE_MIN,
		"lane: the veil must actually cover the player band (sanity: presence=%.3f)" % veil_presence
	)
	# 은신 계약(플레이어 열, 중앙). 본체 대역의 어느 행도 바닥까지 비치면 안 된다.
	_expect(
		float(center_profile.get("max_row", 1.0)) <= LANE_ROW_TRANSMISSION_MAX,
		"lane: the veil must stay opaque down to the field bottom over the player band (row y=%d transmits %.4f > %.2f; the player's feet show through)"
			% [
				int(center_profile.get("max_row_y", -1)),
				float(center_profile.get("max_row", 1.0)),
				LANE_ROW_TRANSMISSION_MAX,
			]
	)
	# 착지 자락 계약. 바닥 행의 본체 반폭이 윗행보다 좁으면(지면 쪽으로 좁아지는 돔)
	# 중앙에서 비껴 선 플레이어의 하단이 상단보다 더 비친다 — 사용자 실플레이
	# 2026-09-22 "캐릭터 하단이 살짝 보임". 자락이 바닥까지 퍼져야 한다.
	_expect(
		span_bottom >= span_top * LANE_CORE_BOTTOM_RATIO_MIN,
		"lane: the veil must reach the floor as wide as it stands above it (core half-width bottom rows %.1f < top rows %.1f x %.2f; the sides lift off the floor and show an off-center player's lower body)"
			% [span_bottom, span_top, LANE_CORE_BOTTOM_RATIO_MIN]
	)
	# 폭 계약(사용자 2026-10-04 "가로 넓이를 20% 더 길게"). 가로 배율이 빠지면 273/281px 로 돌아간다.
	_expect(
		minf(span_top, span_bottom) >= LANE_CORE_HALF_WIDTH_MIN,
		"lane: the veil must keep its widened footprint over the player row (core half-width top %.1f / bottom %.1f < %.0f px)"
			% [span_top, span_bottom, LANE_CORE_HALF_WIDTH_MIN]
	)

	if renderer.has_method("reset"):
		renderer.reset()
	probe.queue_free()
	decoy.queue_free()
	backdrop.queue_free()
	await process_frame


# 발바닥 레그. 반투명 위상(SEMI_PHASE_SEC)마다 플레이어 열 생산 착지를 다시 만들고, 몸통 윗부분부터 필드
# 바닥까지 전폭 미끼를 깐 연막 유/무 캡처 차이로 투과율 지도를 뽑는다. 캐릭터 기둥(dx)마다 몸통 행 평균과
# 바닥 LANE_PROFILE_ROWS 행(발바닥) 평균을 비교한다. 고체 위상은 lane 레그가 맡는다.
func _capture_lane_semi_soles(output_dir: String) -> void:
	var field := Vector2(LANE_VIEW_SIZE)
	var lane_y: float = WidthPolicy.get_player_lane_y(field.x, PLAYER_PADDLE_SIZE.y)
	var player_pos := Vector2(field.x * 0.5 - PLAYER_PADDLE_SIZE.x * 0.5, lane_y)
	var floor_y: float = lane_y + PLAYER_PADDLE_SIZE.y + PLAYER_SPRITE_OVERHANG_PX
	var band_rect := Rect2(Vector2(0.0, BODY_DECOY_TOP), Vector2(field.x, floor_y - BODY_DECOY_TOP))
	for phase_sec in SEMI_PHASE_SEC:
		var label := "soles_t%.1f" % phase_sec
		var backdrop := ColorRect.new()
		backdrop.color = DARK_STAGE
		backdrop.position = Vector2.ZERO
		backdrop.size = field
		get_root().add_child(backdrop)

		var decoy := ColorRect.new()
		decoy.color = DECOY_COLOR
		decoy.position = band_rect.position
		decoy.size = band_rect.size
		decoy.visible = false
		get_root().add_child(decoy)

		var renderer: Object = PlayfieldRenderer.new()
		renderer.prewarm_assets()
		var probe := CloudDrawProbe.new()
		probe.renderer = renderer
		probe.context = _build_lane_context(field, player_pos, phase_sec)
		get_root().add_child(probe)
		for _index in range(8):
			probe.queue_redraw()
			await process_frame
		_pin_veil_seed(probe)
		probe.queue_redraw()
		await process_frame

		var veiled: Image = await _grab()
		_verify_dark_backdrop(veiled, label)
		_save(veiled, "%s/cloud_veil_%s_veiled.png" % [output_dir, label])
		decoy.visible = true
		probe.queue_redraw()
		await process_frame
		var veiled_decoy: Image = await _grab()
		_save(veiled_decoy, "%s/cloud_veil_%s_veiled_decoy.png" % [output_dir, label])
		probe.visible = false
		await process_frame
		var bare: Image = await _grab()

		var cloud: Dictionary = probe.context.get("stage7_akamu_cloud", {})
		var center: Vector2 = _as_vector2(cloud.get("center", Vector2.ZERO), Vector2.ZERO)
		var map: Dictionary = _measure_transmission_map(veiled, veiled_decoy, band_rect)
		var map_y0: int = int(map.get("y0", 0))
		var torso_row0: int = clampi(int(BODY_TORSO_ROWS.x) - map_y0, 0, int(map.get("h", 0)))
		var torso_row1: int = clampi(int(BODY_TORSO_ROWS.y) - map_y0, 0, int(map.get("h", 0)))
		var center_column := Rect2(
			Vector2(center.x - BODY_COLUMN_HALF_WIDTH, BODY_DECOY_TOP),
			Vector2(BODY_COLUMN_HALF_WIDTH * 2.0, band_rect.size.y)
		)
		var bare_luma: float = _mean_luma(bare, center_column)
		_report.append(
			"%s: alpha=%.3f band=%s bare_luma=%.3f"
			% [label, float(cloud.get("alpha", -1.0)), str(band_rect), bare_luma]
		)
		var worst_dx: int = 0
		var worst_excess: float = -1.0
		var center_torso: float = -1.0
		for dx in SEMI_PROFILE_DX:
			var profile: Dictionary = _band_row_profile(map, center.x + float(dx), BODY_COLUMN_HALF_WIDTH)
			var rows: Array = profile.get("rows", [])
			var torso_sum: float = 0.0
			for row in range(torso_row0, mini(torso_row1, rows.size())):
				torso_sum += float(rows[row])
			var torso: float = torso_sum / maxf(1.0, float(mini(torso_row1, rows.size()) - torso_row0))
			var sole: float = float(profile.get("bottom", 0.0))
			if dx == 0:
				center_torso = torso
			if sole - torso > worst_excess:
				worst_excess = sole - torso
				worst_dx = dx
			_report.append("%s dx=%+d: torso=%.4f sole=%.4f" % [label, dx, torso, sole])
		_metrics[label] = {"worst_excess": worst_excess, "worst_dx": worst_dx, "center_torso": center_torso}

		# 표본 위생 둘. 미끼가 찍히고, 반투명 연막이 실제로 그 위에 있어야(전부 투과도 전부 가림도 아님) 비교가 뜻을 갖는다.
		_expect(
			bare_luma >= LANE_BARE_DECOY_LUMA_MIN,
			"%s: bare decoy must be visible before the veil is judged (sanity: luma=%.3f)" % [label, bare_luma]
		)
		_expect(
			center_torso > 0.02 and center_torso < 0.98,
			"%s: the semi-transparent veil must sit over the player column (sanity: center torso transmission=%.4f)"
				% [label, center_torso]
		)
		_expect(
			worst_excess <= SOLE_OVER_TORSO_MAX,
			"%s: a player's soles must not show through more than the torso (dx=%+d sole-torso=%+.4f > %.2f; the veil body floats above the floor)"
				% [label, worst_dx, worst_excess, SOLE_OVER_TORSO_MAX]
		)

		if renderer.has_method("reset"):
			renderer.reset()
		probe.queue_free()
		decoy.queue_free()
		backdrop.queue_free()
		await process_frame


# 생산 착지 기하. 보스 열의 보스가 플레이어 열로 대시해 착지하면 연막 중심은
# (전장 중심 x, 플레이어 중심 y - 40 + 80) 이다. 상태 머신을 실제로 굴려 뽑는다.
# field_elapsed 는 착지 뒤 필드 경과 초다. 기본 1.0 은 고체 위상(alpha 1.0, 3초까지) 안이다.
func _build_lane_context(field: Vector2, player_pos: Vector2, field_elapsed: float = 1.0) -> Dictionary:
	var cloud_state: Object = CloudState.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var boss_size := Vector2(100.0, 40.0)
	var boss_pos := Vector2(field.x * 0.5 - boss_size.x * 0.5, WidthPolicy.get_boss_lane_y(field.x))
	var context := {
		"width": field.x,
		"height": field.y,
		"boss_pos": boss_pos,
		"boss_paddle_size": boss_size,
		"player_pos": player_pos,
		"player_paddle_size": PLAYER_PADDLE_SIZE,
	}
	var started: Dictionary = cloud_state.try_start(context, 500.0, true, true, true, false, rng)
	if started.is_empty():
		_failures.append("lane: the production cloud state refused to start")
		return {}
	cloud_state.advance(CloudState.PRECAST_SEC + 0.001)
	cloud_state.advance(CloudState.DASH_SEC + 0.001)
	# 전개(0.28s) 완료 뒤. 위상 알파는 상태 머신의 봉투가 그대로 정한다.
	cloud_state.advance(field_elapsed)
	var cloud: Dictionary = (cloud_state.draw_context as Dictionary).duplicate()
	if not bool(cloud.get("active", false)):
		_failures.append("lane: the cloud field must be active after the landing dash")
		return {}
	# 결·알갱이 시계는 다른 레그와 같은 고정값. 두 캡처 사이에 변하지만 않으면 된다.
	cloud["elapsed_sec"] = FIXED_ELAPSED
	return {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"current_stage": 7,
		"width": field.x,
		"height": field.y,
		"boss_pos": boss_pos,
		"boss_paddle_size": boss_size,
		"player_pos": player_pos,
		"player_paddle_size": PLAYER_PADDLE_SIZE,
		"stage7_akamu_cloud": cloud,
	}


# 미끼 없이/있이 두 캡처의 차이에서 투과율(1-alpha) 지도를 뽑는다. MIX 합성이라
# with - without = (1-a) * (미끼색 - 바닥색) 이 성립한다.
func _measure_transmission_map(without_decoy: Image, with_decoy: Image, rect: Rect2) -> Dictionary:
	var x0: int = int(rect.position.x)
	var x1: int = mini(int(rect.end.x), with_decoy.get_width())
	var y0: int = int(rect.position.y) + 1
	var y1: int = mini(int(rect.end.y), with_decoy.get_height())
	var span := Vector3(
		DECOY_COLOR.r - DARK_STAGE.r,
		DECOY_COLOR.g - DARK_STAGE.g,
		DECOY_COLOR.b - DARK_STAGE.b
	)
	var w: int = maxi(0, x1 - x0)
	var h: int = maxi(0, y1 - y0)
	var values := PackedFloat32Array()
	values.resize(w * h)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var a: Color = without_decoy.get_pixel(x, y)
			var b: Color = with_decoy.get_pixel(x, y)
			var t: float = (
				(b.r - a.r) / span.x + (b.g - a.g) / span.y + (b.b - a.b) / span.z
			) / 3.0
			values[(y - y0) * w + (x - x0)] = clampf(t, 0.0, 1.0)
	return {"x0": x0, "y0": y0, "w": w, "h": h, "values": values}


# x 대역 [cx-half_w, cx+half_w] 의 행 평균 프로파일. top/bottom 은 위·아래
# LANE_PROFILE_ROWS 행 평균, max_row 는 최악 행.
func _band_row_profile(map: Dictionary, cx: float, half_w: float) -> Dictionary:
	var x0: int = int(map.get("x0", 0))
	var w: int = int(map.get("w", 0))
	var h: int = int(map.get("h", 0))
	var y0: int = int(map.get("y0", 0))
	var values: PackedFloat32Array = map.get("values", PackedFloat32Array())
	var bx0: int = clampi(int(cx - half_w) - x0, 0, w)
	var bx1: int = clampi(int(cx + half_w) - x0, 0, w)
	var rows: Array[float] = []
	var max_row: float = 0.0
	var max_row_y: int = -1
	for row in range(h):
		var sum: float = 0.0
		for x in range(bx0, bx1):
			sum += values[row * w + x]
		var mean: float = sum / maxf(1.0, float(bx1 - bx0))
		rows.append(mean)
		if mean > max_row:
			max_row = mean
			max_row_y = y0 + row
	var top: float = 0.0
	var bottom: float = 0.0
	var edge_rows: int = mini(LANE_PROFILE_ROWS, rows.size())
	for index in range(edge_rows):
		top += rows[index]
		bottom += rows[rows.size() - 1 - index]
	return {
		"rows": rows,
		"top": top / maxf(1.0, float(edge_rows)),
		"bottom": bottom / maxf(1.0, float(edge_rows)),
		"max_row": max_row,
		"max_row_y": max_row_y,
	}


# 행 구간 [row0, row1) 에서 중앙 열 cx 로부터 좌우로 걸어 투과율 < 0.5 가 이어지는
# 반폭(px)의 평균. 좌우 평균.
func _band_core_half_width(map: Dictionary, cx: float, row0: int, row1: int) -> float:
	var x0: int = int(map.get("x0", 0))
	var w: int = int(map.get("w", 0))
	var values: PackedFloat32Array = map.get("values", PackedFloat32Array())
	var center_col: int = clampi(int(cx) - x0, 0, maxi(0, w - 1))
	var sum: float = 0.0
	var n: int = 0
	for row in range(maxi(0, row0), mini(row1, int(map.get("h", 0)))):
		var base: int = row * w
		var left: int = center_col
		while left > 0 and values[base + left - 1] < 0.5:
			left -= 1
		var right: int = center_col
		while right < w - 1 and values[base + right + 1] < 0.5:
			right += 1
		sum += float(right - left) * 0.5
		n += 1
	return sum / maxf(1.0, float(n))


func _mean_luma(image: Image, rect: Rect2) -> float:
	var sum: float = 0.0
	var n: int = 0
	for y in range(int(rect.position.y) + 1, mini(int(rect.end.y), image.get_height())):
		for x in range(int(rect.position.x) + 1, mini(int(rect.end.x) - 1, image.get_width())):
			sum += _luma(image.get_pixel(x, y))
			n += 1
	return sum / maxf(1.0, float(n))


func _mean_backdrop_distance(image: Image, rect: Rect2) -> float:
	var sum: float = 0.0
	var n: int = 0
	for y in range(int(rect.position.y) + 1, mini(int(rect.end.y), image.get_height())):
		for x in range(int(rect.position.x) + 1, mini(int(rect.end.x) - 1, image.get_width())):
			sum += _distance_from_backdrop(image.get_pixel(x, y))
			n += 1
	return sum / maxf(1.0, float(n))

func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


# 프로브에 붙은 셰이더 호스트의 시드를 고정한다. 호스트는 지연 부착이라 워밍 프레임
# 뒤에 부른다. 폴백(절차) 레그에는 호스트가 없다.
func _pin_veil_seed(probe: Node) -> void:
	var host: Node = BattleFxRegistry.find_host(probe, CLOUD_VEIL_FX_HOST_NAME)
	if host != null and host.has_method("debug_set_seed"):
		host.debug_set_seed(FIXED_SEED)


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
	# 지속 위상의 공칭 타원과 지면선은 렌더러 프로필이 정본이다(가라앉힘·가로 배율 포함).
	var profile: Dictionary = PlayfieldRenderer.new().get_debug_cloud_draw_profile(
		_build_context().get("stage7_akamu_cloud", {})
	)
	var center: Vector2 = _as_vector2(profile.get("ellipse_center", CLOUD_CENTER), CLOUD_CENTER)
	var radii: Vector2 = _as_vector2(profile.get("ellipse_size", Vector2.ZERO), Vector2.ZERO) * 0.5

	var ground_line_y: float = float(profile.get("ground_y", CLOUD_CENTER.y + LOGICAL_SIZE.y * 0.5))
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
