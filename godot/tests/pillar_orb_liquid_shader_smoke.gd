extends SceneTree

# 피드백23-E1 씰: 구슬 내부 액체 셰이더 경로.
#
# 검사 축
#   1) 실측 소켓 상수와 라이브 창 반경 (이중 인셋 제거가 실제로 반영됐는가)
#   2) 실제 pillar 렌더러를 관통한 route receipt — shader / fallback 이 각각
#      도달 가능하고, 어느 쪽으로 갔는지 생산 코드가 기록하는가 (GRT-040)
#   3) 채움 0 / 0.5 / 1 에서 창 경계 픽셀 (비헤드리스 Vulkan):
#      소켓 밖 lit = 0, 소켓 안 액체 기둥 lit > 0
#   4) 정적 HUD LOD 분기가 디테일을 0 으로 낮추되 액체 자체는 유지
#   5) 출렁임이 0.4초 안에 끝나는가
#   6) 역방향: 셰이더 경로를 끊으면 receipt 가 fallback 으로 RED

const PillarOrbLiquidFxHost := preload("res://scripts/hud/pillar_orb_liquid_fx_host.gd")
const PillarOrbLiquidRouteReceipt := preload("res://scripts/hud/pillar_orb_liquid_route_receipt.gd")
const PillarOrbLiquidDetail := preload("res://scripts/hud/pillar_orb_liquid_detail.gd")
const PillarDashOrbBodyRenderer := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const PillarDashOrbRenderer := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const PillarGaugeOrbRenderer := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const PillarGaugeOrbFillRenderer := preload("res://scripts/hud/pillar_gauge_orb_fill_renderer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const VIEW_SIZE := Vector2i(360, 360)
const PROBE_CENTER := Vector2(180.0, 180.0)
const PROBE_ORB_RADIUS := 120.0

var _failures: Array[String] = []


# 실제 pillar 드로우를 CanvasItem `_draw` 콜백 안에서 돌리는 프로브. 헬퍼를
# 직접 부르면 draw 컨텍스트 밖이라 캔버스 커맨드가 조용히 버려진다.
class LiquidProbeCanvas:
	extends Node2D

	var dash_renderer: Object = null
	var gauge_renderer: Object = null
	var pillar_drawer: Object = null
	var liquid_host: Node = null
	var dash_context: Dictionary = {}
	var gauge_context: Dictionary = {}
	var orb_radius := 120.0
	var draw_center := Vector2(180.0, 180.0)
	var completed := false

	func _draw() -> void:
		# 생산 경로와 같은 프레임 괄호. stage1_pillar_ui_renderer 가 매 프레임
		# begin/end 로 감싸므로 프로브도 그래야 슬롯 인덱스가 리드로우마다
		# 누적되지 않는다.
		if liquid_host != null and liquid_host.has_method("begin_frame"):
			liquid_host.begin_frame()
		if dash_renderer != null:
			dash_renderer.draw(self, draw_center, orb_radius, 1.0, orb_radius / 55.0, dash_context)
		if gauge_renderer != null:
			gauge_renderer.draw(self, draw_center, orb_radius, 1.0, orb_radius / 55.0, gauge_context)
		if liquid_host != null and liquid_host.has_method("end_frame"):
			liquid_host.end_frame()
		completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_measured_window_contract()
	_verify_detail_lod_ladder()
	await _verify_slosh_window()
	await _verify_live_route_receipt()
	await _verify_window_boundary_pixels()
	await _verify_reverse_leg_records_fallback()
	await _verify_shader_path_does_not_occlude_chrome()
	await _verify_slot_index_stability()
	if _failures.is_empty():
		print("pillar_orb_liquid_shader_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# ---- 1) 실측 소켓 상수와 라이브 창 반경 -------------------------------------
func _verify_measured_window_contract() -> void:
	var renderer := PillarDashOrbRenderer.new()
	var atlas_window: float = renderer.get_orb_token_window_radius(55.0, null, true)
	var legacy_window: float = (
		renderer.get_orb_content_radius(55.0, null, true)
		* PillarDashOrbRenderer.TOKEN_INNER_RADIUS_RATIO
	)
	_expect(
		atlas_window > legacy_window,
		"FB23-E1 atlas token window must exceed the legacy double inset (%.4f vs %.4f)" % [atlas_window, legacy_window]
	)
	var ring_inner: float = (
		55.0
		* PillarDashOrbBodyRenderer.STATE_ATLAS_RING_INNER_SOURCE_RADIUS_PX
		/ (float(PillarDashOrbBodyRenderer.STATE_ATLAS_CELL_SIZE.x) * 0.5)
		* PillarDashOrbBodyRenderer.STATE_ATLAS_DRAW_DIAMETER_RATIO
	)
	_expect(
		atlas_window <= ring_inner,
		"FB23-E1 atlas token window must stay inside the ring inner edge (%.4f vs %.4f)" % [atlas_window, ring_inner]
	)
	# The non-atlas socket: content radius minus a half-pixel guard, not 5px.
	var frame_texture: Texture2D = ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_TOKEN_FRAME_TEXTURE_PATH,
		"Missing dash token frame at %s",
		"Failed to load dash token frame at %s"
	)
	if frame_texture != null:
		var textured_window: float = renderer.get_orb_token_window_radius(55.0, frame_texture, false)
		_expect(
			textured_window > 55.0 * PillarDashOrbRenderer.TEXTURED_FRAME_CONTENT_RADIUS_RATIO - 1.0,
			"FB23-E1 textured socket window should sit within 1px of the content radius (got %.4f)" % textured_window
		)
	# Ki gauge: the old inset left 5px of bare background between rim and liquid.
	_expect(
		is_equal_approx(PillarGaugeOrbFillRenderer.SOCKET_GUARD_BASE_PX, 0.5),
		"FB23-E1 ki gauge socket guard should stay 0.5px"
	)


# ---- 4) LOD 사다리 ----------------------------------------------------------
func _verify_detail_lod_ladder() -> void:
	_expect(
		is_equal_approx(PillarOrbLiquidDetail.detail_scale({"pillar_hud_static_lod": true}), 0.0),
		"static HUD LOD should drop the liquid detail knob to 0"
	)
	# BattleRenderQuality reports 0.58 on every stock FPS cap, so this is the
	# tier the player actually sees.
	_expect(
		PillarOrbLiquidDetail.detail_scale({"hud_lod_scale": 0.58}) > 0.0,
		"fast LOD must keep animated liquid detail above zero"
	)
	_expect(
		PillarOrbLiquidDetail.detail_scale({"hud_lod_scale": 0.58}) < PillarOrbLiquidDetail.DETAIL_FULL,
		"fast LOD must spend less detail than the full tier"
	)
	_expect(
		is_equal_approx(PillarOrbLiquidDetail.detail_scale({"hud_lod_scale": 1.0}), PillarOrbLiquidDetail.DETAIL_FULL),
		"full quality should request the full liquid detail"
	)


# ---- 5) 출렁임 0.4초 종료 ---------------------------------------------------
func _verify_slosh_window() -> void:
	var host: Node2D = PillarOrbLiquidFxHost.new()
	root.add_child(host)
	var palette := {"top": Color.RED, "bottom": Color.DARK_RED, "glow": Color.WHITE}
	host.begin_frame()
	var _claimed_a: bool = host.sync_slot("probe", Vector2.ZERO, 40.0, 1.0, 0.0, palette, 1.0)
	host.end_frame()
	# A full token drop should ignite the slosh.
	host.begin_frame()
	var _claimed_b: bool = host.sync_slot("probe", Vector2.ZERO, 40.0, 0.5, 0.05, palette, 1.0)
	host.end_frame()
	var mid: Dictionary = host.get_slot_debug_state("probe")
	_expect(
		is_equal_approx(float(mid.get("slosh_start", -1.0)), 0.05),
		"a token drop should start the slosh at that frame's clock"
	)
	# Independent keys must not inherit each other's slosh.
	host.begin_frame()
	var _claimed_c: bool = host.sync_slot("other", Vector2.ZERO, 40.0, 1.0, 0.05, palette, 1.0)
	host.end_frame()
	var other: Dictionary = host.get_slot_debug_state("other")
	_expect(
		float(other.get("slosh_start", 0.0)) < 0.0,
		"a second orb must not inherit the first orb's slosh"
	)
	_expect(
		is_equal_approx(PillarOrbLiquidFxHost.SLOSH_DURATION_SEC, 0.4),
		"FB23-E1 slosh should stay a 0.4s presentation window"
	)
	host.tear_down()
	await process_frame


# ---- 8) 슬롯 인덱스 안정성 (GRT-030) ----------------------------------------
# 오프스크린 슬롯을 청구 순서로 배정하면, 비어 있는 구슬이 한 프레임 청구를
# 건너뛸 때 다음 구슬이 그 인덱스를 물려받는다. 오프스크린은 캔버스 블릿보다
# 먼저 렌더되므로 그 프레임에 남의 액체가 그려진다. 키-인덱스 고정을 못박는다.
func _verify_slot_index_stability() -> void:
	var host: Node2D = PillarOrbLiquidFxHost.new()
	root.add_child(host)
	var palette := {"top": Color.RED, "bottom": Color.DARK_RED, "glow": Color.WHITE}
	host.begin_frame()
	var _a: bool = host.sync_slot("ki_gauge", Vector2.ZERO, 40.0, 1.0, 0.0, palette, 1.0)
	var _b: bool = host.sync_slot("player_dash", Vector2.ZERO, 40.0, 1.0, 0.0, palette, 1.0)
	var _c: bool = host.sync_slot("boss_dash", Vector2.ZERO, 40.0, 1.0, 0.0, palette, 1.0)
	host.end_frame()
	# 관측값은 블릿에 실제로 넘어가는 소스 사각형이다. 장부(slot_index_by_key)를
	# 자기 자신과 비교하면 수정본에서는 언제나 일관돼 반증이 되지 않는다.
	var first_regions: Dictionary = {}
	for key: String in ["ki_gauge", "player_dash", "boss_dash"]:
		var spec: Dictionary = host.get_slot_draw_spec(key)
		_expect(not spec.is_empty(), "orb %s should receive a blit spec" % key)
		if not spec.is_empty():
			first_regions[key] = (spec["region"] as Rect2).position.x
	_expect(
		first_regions.size() == 3,
		"three orbs should each own an offscreen slot, got %s" % first_regions
	)
	var distinct: Dictionary = {}
	for value in first_regions.values():
		distinct[value] = true
	_expect(
		distinct.size() == 3,
		"each orb must own a distinct offscreen slot, got %s" % first_regions
	)
	# 다음 프레임: 플레이어 구슬이 비어 청구를 건너뛴다.
	host.begin_frame()
	var _d: bool = host.sync_slot("ki_gauge", Vector2.ZERO, 40.0, 1.0, 0.1, palette, 1.0)
	var _e: bool = host.sync_slot("boss_dash", Vector2.ZERO, 40.0, 1.0, 0.1, palette, 1.0)
	host.end_frame()
	for key: String in ["ki_gauge", "boss_dash"]:
		var spec2: Dictionary = host.get_slot_draw_spec(key)
		_expect(not spec2.is_empty(), "orb %s should still receive a blit spec" % key)
		if spec2.is_empty():
			continue
		var now_x: float = (spec2["region"] as Rect2).position.x
		_expect(
			is_equal_approx(now_x, float(first_regions.get(key, -1.0))),
			"GRT-030: skipping an orb must not move %s blit source (was %s, now %.1f)" % [
				key,
				first_regions.get(key, "<none>"),
				now_x,
			]
		)
	# 건너뛴 키의 슬롯은 숨겨져야 한다 (남은 그림이 다음 블릿에 새지 않게).
	var regions: Dictionary = host.get_offscreen_debug_state()
	_expect(
		int(regions.get("claimed_this_frame", -1)) == 2,
		"only the two synced orbs should count as claimed, got %s" % regions.get("claimed_this_frame", "<none>")
	)
	host.tear_down()
	await process_frame


# ---- 2) 라이브 렌더러 관통 route receipt ------------------------------------
func _verify_live_route_receipt() -> void:
	PillarOrbLiquidRouteReceipt.reset()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	var host: Node2D = PillarOrbLiquidFxHost.new()
	viewport.add_child(host)
	var probe := _build_probe(host, 1.0, 1.0)
	viewport.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame

	_expect(probe.completed, "the probe must traverse the live CanvasItem draw callback")
	var receipt: Dictionary = PillarOrbLiquidRouteReceipt.build_receipt()
	var routes: Dictionary = receipt.get("routes", {})
	# 오프스크린 구조: 액체는 SubViewport 슬롯에 그려지고 렌더러가 원래 자리에
	# 블릿한다. 호스트가 캔버스 드로우 순서에 z 로 끼어들지 않는다는 계약이다.
	var offscreen: Dictionary = host.get_offscreen_debug_state()
	_expect(
		bool(offscreen.get("viewport_ready", false)),
		"the liquid host must own an offscreen render target"
	)
	# 헤드리스에는 렌더 타깃이 없을 수 있다. 그때는 셰이더 경로가 아니라
	# 폴백으로 가는 것이 옳고, 씰은 "영수증이 환경과 일치하는가" 를 본다.
	# 어느 쪽이든 라우트가 비어 있으면 RED — 그게 공허 GREEN 을 막는다.
	var offscreen_ready: bool = not host.get_slot_draw_spec("player_dash").is_empty()
	var expect_shader: bool = PillarOrbLiquidFxHost.is_shader_ready() and offscreen_ready
	for slot_key: String in ["player_dash", "ki_gauge"]:
		var route: String = str(routes.get(slot_key, ""))
		_expect(
			route == PillarOrbLiquidRouteReceipt.ROUTE_SHADER
				or route == PillarOrbLiquidRouteReceipt.ROUTE_FALLBACK,
			"the live %s must record a route, got %s" % [slot_key, route if route != "" else "<none>"]
		)
		if expect_shader:
			_expect(
				route == PillarOrbLiquidRouteReceipt.ROUTE_SHADER,
				"the live %s should record the shader route, got %s (reason %s)" % [
					slot_key,
					route,
					PillarOrbLiquidRouteReceipt.get_reason(slot_key),
				]
			)
		elif route == PillarOrbLiquidRouteReceipt.ROUTE_FALLBACK:
			_expect(
				PillarOrbLiquidRouteReceipt.get_reason(slot_key) != "",
				"a fallback route must name its reason so the default is never silent"
			)
	if expect_shader:
		_expect(
			int(receipt.get("shader_calls", 0)) >= 2,
			"both orbs should have claimed a shader slot in one frame"
		)
		_expect(
			int(offscreen.get("claimed_this_frame", 0)) >= 2,
			"both orbs should have claimed an offscreen slot, got %d" % int(offscreen.get("claimed_this_frame", -1))
		)
	if not _is_headless():
		_expect(
			offscreen_ready,
			"a windowed run must produce an offscreen blit spec for the dash orb"
		)
	var status: Dictionary = PillarStatusOrbRenderer.new().get_orb_liquid_fx_host_pipeline_status()
	_expect(
		bool(status.get("pillar_orb_liquid_shader_ready", false)),
		"the boot prewarm owner should report the liquid shader ready"
	)
	print("pillar_orb_liquid_shader_smoke: expect_shader=%s routes=%s" % [expect_shader, routes])
	probe.queue_free()
	host.tear_down()
	viewport.queue_free()
	await process_frame


# ---- 3) 창 경계 픽셀 (비헤드리스) -------------------------------------------
# 아틀라스 셀은 소켓 바깥까지 불투명하다. 그래서 "합성 알파"로는 액체가 어디까지
# 칠했는지 알 수 없다 (셀이 이미 alpha=1). 채움만 바꾼 두 장을 찍어 차분을 본다:
#   소켓 안  -> 채움에 따라 픽셀이 바뀐다 (액체가 실제로 칠했다)
#   소켓 밖  -> 두 장이 완전히 동일하다 (액체가 링을 넘지 않았다)
func _verify_window_boundary_pixels() -> void:
	if _is_headless():
		return
	var window_radius: float = PillarDashOrbRenderer.new().get_orb_token_window_radius(
		PROBE_ORB_RADIUS, null, true
	)
	var empty_image: Image = await _capture_probe_image(0.0)
	if empty_image == null:
		_expect(false, "windowed liquid QA should capture the empty-orb reference")
		return
	for fill_ratio: float in [0.5, 1.0]:
		var filled: Image = await _capture_probe_image(fill_ratio)
		_expect(filled != null, "windowed liquid QA should capture fill %.2f" % fill_ratio)
		if filled == null:
			continue
		# 소켓 안: 수면 아래 한 점이 빈 구슬과 달라야 한다.
		var column_top_y: float = PROBE_CENTER.y + window_radius - window_radius * 2.0 * fill_ratio
		var inside := Vector2i(Vector2(PROBE_CENTER.x, column_top_y + window_radius * 0.25))
		_expect(
			_pixel_delta(empty_image, filled, inside) > 0.02,
			"liquid must paint inside the socket at fill %.2f (sample %s, delta %.4f)" % [
				fill_ratio,
				inside,
				_pixel_delta(empty_image, filled, inside),
			]
		)
		# 소켓 밖: 링과 베젤 위 8방향 표본이 빈 구슬과 완전히 같아야 한다.
		for step: int in range(8):
			var angle: float = TAU * float(step) / 8.0
			var outside := Vector2i(
				PROBE_CENTER + Vector2(cos(angle), sin(angle)) * (window_radius + 6.0)
			)
			_expect(
				_pixel_delta(empty_image, filled, outside) <= 0.004,
				"liquid must not cross the socket at fill %.2f (sample %s, delta %.4f)" % [
					fill_ratio,
					outside,
					_pixel_delta(empty_image, filled, outside),
				]
			)


func _capture_probe_image(fill_ratio: float) -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var host: Node2D = PillarOrbLiquidFxHost.new()
	viewport.add_child(host)
	var probe := _build_probe(host, fill_ratio, 1.0, false)
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame: int in range(5):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	if image != null and not image.is_empty() and image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	probe.queue_free()
	host.tear_down()
	viewport.queue_free()
	await process_frame
	return image if image != null and not image.is_empty() else null


func _pixel_delta(a: Image, b: Image, point: Vector2i) -> float:
	if a == null or b == null:
		return 0.0
	var clamped := Vector2i(
		clampi(point.x, 0, a.get_width() - 1),
		clampi(point.y, 0, a.get_height() - 1)
	)
	var pa := a.get_pixelv(clamped)
	var pb := b.get_pixelv(clamped)
	return (
		absf(pa.r - pb.r) + absf(pa.g - pb.g) + absf(pa.b - pb.b) + absf(pa.a - pb.a)
	)


# ---- 6) 역방향: 셰이더 경로 제거 -> receipt fallback -------------------------
func _verify_reverse_leg_records_fallback() -> void:
	PillarOrbLiquidRouteReceipt.reset()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	# No host in the context: the production path must fall back and say so.
	var probe := _build_probe(null, 1.0, 1.0)
	viewport.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.completed, "the fallback probe must traverse the live draw callback")
	_expect(
		PillarOrbLiquidRouteReceipt.get_route("player_dash") == PillarOrbLiquidRouteReceipt.ROUTE_FALLBACK,
		"removing the shader host must record the fallback route, got %s" % PillarOrbLiquidRouteReceipt.get_route("player_dash")
	)
	_expect(
		PillarOrbLiquidRouteReceipt.get_reason("player_dash") == "no_host",
		"the fallback receipt must name why it fell back, got %s" % PillarOrbLiquidRouteReceipt.get_reason("player_dash")
	)
	_expect(
		int(PillarOrbLiquidRouteReceipt.build_receipt().get("shader_calls", -1)) == 0,
		"the reverse leg must not report any shader claim"
	)
	probe.queue_free()
	viewport.queue_free()
	await process_frame


# ---- 7) 셰이더 경로가 위 크롬을 가리지 않는가 -------------------------------
# 액체는 캔버스 즉시 드로우의 중간 단계다 (아틀라스 위, 유리 / 종 / 개수 글자
# 아래). 셰이더 호스트는 별도 노드라 z 하나로 그 사이에 끼울 수 없다. 같은
# 캔버스가 아틀라스와 글자를 모두 그리기 때문이다. 그래서 "셰이더 경로에서도
# 개수 글자가 남아 있는가" 를 픽셀로 직접 못박는다. 이 레그가 RED 면 액체가
# 위 크롬을 덮은 것이고, 그건 배선 결함이지 취향 문제가 아니다.
func _verify_shader_path_does_not_occlude_chrome() -> void:
	if _is_headless():
		return
	var cpu_white: int = await _count_chrome_pixels(false)
	var shader_white: int = await _count_chrome_pixels(true)
	_expect(
		cpu_white > 0,
		"the CPU liquid reference must still render the dash count text (got %d lit glyph pixels)" % cpu_white
	)
	_expect(
		shader_white >= int(float(cpu_white) * 0.6),
		(
			"the shader liquid must not occlude the count text drawn above it "
			+ "(cpu %d glyph pixels vs shader %d)"
		) % [cpu_white, shader_white]
	)


# 중심 글자 상자 안의 밝은(글리프) 픽셀 수. 개수 글자는 검은 외곽선을 두른
# 흰 글자라 액체 위에서도 밝기로 분리된다.
func _count_chrome_pixels(with_shader_host: bool) -> int:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var host: Node2D = null
	if with_shader_host:
		host = PillarOrbLiquidFxHost.new()
		viewport.add_child(host)
	var probe := _build_probe(host, 1.0, 1.0, false)
	probe.dash_context["show_count_text"] = true
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame: int in range(5):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var lit := 0
	if image != null and not image.is_empty():
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		var box := 34
		for y: int in range(int(PROBE_CENTER.y) - box, int(PROBE_CENTER.y) + box):
			for x: int in range(int(PROBE_CENTER.x) - box, int(PROBE_CENTER.x) + box):
				if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
					continue
				var c := image.get_pixel(x, y)
				if c.r > 0.86 and c.g > 0.86 and c.b > 0.86:
					lit += 1
	probe.queue_free()
	if host != null:
		host.tear_down()
	viewport.queue_free()
	await process_frame
	return lit


func _build_probe(
	host: Node,
	fill_ratio: float,
	hud_lod_scale: float,
	include_gauge: bool = true
) -> LiquidProbeCanvas:
	var probe := LiquidProbeCanvas.new()
	probe.dash_renderer = PillarDashOrbRenderer.new()
	# 픽셀 차분 레그는 대쉬 오브만 찍는다. 기력 게이지는 같은 중심에 겹치는 데다
	# 표시 비율이 프레임마다 램프되어 두 캡처를 비교 불가능하게 만든다.
	probe.gauge_renderer = PillarGaugeOrbRenderer.new() if include_gauge else null
	probe.pillar_drawer = PillarOrbDrawer.new()
	probe.orb_radius = PROBE_ORB_RADIUS
	probe.draw_center = PROBE_CENTER
	probe.liquid_host = host
	var atlas_texture: Texture2D = ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH,
		"Missing dash-orb state atlas at %s",
		"Failed to load dash-orb state atlas at %s"
	)
	probe.dash_context = {
		"pillar_drawer": probe.pillar_drawer,
		"frame_width_base": 10.0,
		# 아틀라스 열은 tokens 로 결정된다 (ready / exhausted). 채움만 바꿔 찍는
		# 차분 레그가 서로 다른 셀 아트를 비교하지 않도록 tokens 를 0 으로 고정하고
		# 충전 진행도로만 채움을 만든다.
		"tokens": 0,
		"max_tokens": 1,
		"charge_progress": fill_ratio,
		"state_atlas_texture": atlas_texture,
		"state_atlas_row": 0,
		"orb_liquid_fx_host": host,
		"orb_liquid_slot_key": "player_dash",
		"hud_lod_scale": hud_lod_scale,
		"show_count_text": false,
		"show_half_label": false,
		# Force the animated liquid path instead of the baked compact token.
		"dash_active": true,
	}
	probe.gauge_context = {
		"pillar_drawer": probe.pillar_drawer,
		"frame_width_base": 10.0,
		"gauge_value": 500.0 * fill_ratio,
		"gauge_max": 500.0,
		"orb_liquid_fx_host": host,
		"hud_lod_scale": hud_lod_scale,
	}
	return probe


func _is_headless() -> bool:
	return (
		OS.get_cmdline_args().has("--headless")
		or DisplayServer.get_name().to_lower().find("headless") >= 0
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
