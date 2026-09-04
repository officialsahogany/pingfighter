extends SceneTree

# 22-9 rev1. 하네스의 검은 배경이 아니라 실제 스테이지 전투 중 좌측 필러의
# 페인티드 크롬 위에서 무공 발동 피크를 실창 Vulkan 으로 잡는다.
# 확인 대상은 두 가지다.
#   - GRT-057: 평면 헤일로가 그림틀 투명 여백에서 상자로 드러나지 않는가.
#     헤일로 경계 상자의 네 모서리가 네 변 중점보다 확연히 어두워야 방사형이다.
#   - 필러 밖(플레이필드 안)으로 빛이 새지 않는가.

const MainScene := preload("res://scenes/main.tscn")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload(
	"res://scripts/hud/runtime_perk_hud_strip_renderer.gd"
)
const RuntimePerkHudActivationFxHost := preload(
	"res://scripts/hud/runtime_perk_hud_activation_fx_host.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(760.0, 750.0)
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback22_ca_live_battle_pillar"
const TARGET_PERK_ID := "sensor"
const OWNED_LEVELS := {
	"sensor": 1,
	"item_caffeine": 1,
}
# 발동 직후 몇 프레임을 피크로 볼 것인가. 엔벨로프는 0.08 peak -> 0.10 settle
# -> 0.20 fade 이므로 초반 프레임이 가장 밝다.
const PEAK_SETTLE_FRAMES := 3
const LUMA_EPSILON := 0.02

var _failures: Array[String] = []
var _idle_image: Image = null
var _peak_image: Image = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback22 CA live pillar QA requires a windowed Vulkan renderer")
		call_deferred("_finish")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail(
			"feedback22 CA live pillar QA requires the mobile rendering method, got %s"
			% RenderingServer.get_current_rendering_method()
		)
		call_deferred("_finish")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))

	_prepare_selection_state(1)
	var main_node: Node = MainScene.instantiate()
	root.add_child(main_node)
	for _frame in range(3):
		await process_frame
	_set_view_geometry(VIEW_SIZE)
	for _frame in range(4):
		await process_frame
	_prepare_battle_scene(main_node, 1)
	for _frame in range(4):
		await process_frame

	var perk_state: Object = _get_module(main_node, "runtime_perk_state")
	_expect(perk_state != null, "production runtime_perk_state must be available in a live battle")
	if perk_state == null:
		main_node.queue_free()
		call_deferred("_finish")
		return
	perk_state.set("runtime_skill_levels", OWNED_LEVELS.duplicate(true))
	_request_redraw(main_node)
	for _frame in range(4):
		await process_frame

	# 실전투는 살아 움직인다. 씬 시뮬레이션을 얼려야 유휴↔피크 차분이 배경·보스
	# 애니메이션이 아니라 발동 이펙트만 담는다. 트윈은 씬트리가 돌리므로
	# main._process() 를 꺼도 엔벨로프는 그대로 진행한다.
	main_node.set_process(false)
	main_node.set_physics_process(false)
	for _frame in range(2):
		await process_frame

	_idle_image = await _capture(main_node, "feedback22_ca_live_pillar_idle_2020x1246.png")
	if _idle_image == null:
		main_node.queue_free()
		call_deferred("_finish")
		return

	if perk_state.has_method("notify_runtime_perk_activated"):
		perk_state.notify_runtime_perk_activated(TARGET_PERK_ID, "auto_dash_started")
	else:
		_fail("production perk state must expose notify_runtime_perk_activated")
	# 발동 이벤트는 드로어의 draw 경로에서 소비되므로 정착 구간에도 매 프레임
	# 리드로를 요청해 슬롯 레이아웃 동기화를 유지한다.
	for _frame in range(PEAK_SETTLE_FRAMES):
		_request_redraw(main_node)
		await process_frame
	_peak_image = await _capture(main_node, "feedback22_ca_live_pillar_peak_2020x1246.png")
	if _peak_image == null:
		main_node.queue_free()
		call_deferred("_finish")
		return

	var drawer: Object = _get_module(main_node, "battle_scene_drawer")
	var tier := ""
	if drawer != null and drawer.has_method("get_perk_hud_activation_fx_status_for_test"):
		var status: Dictionary = drawer.get_perk_hud_activation_fx_status_for_test()
		tier = str(status.get("intensity_tier", ""))
	_expect(
		tier == RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER,
		"live battle must run the shipped tier %s, got %s"
		% [RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER, tier]
	)

	_verify_live_pillar_geometry()
	main_node.queue_free()
	# 전투 초기화가 띄운 배경 지연 로드가 해체 뒤에 착지하지 않도록 넉넉히 정착시킨다.
	for _frame in range(45):
		await process_frame
	call_deferred("_finish")


func _verify_live_pillar_geometry() -> void:
	if _idle_image == null or _peak_image == null:
		return
	var game_layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE), GAME_SIZE.x, GAME_SIZE.y
	)
	var game_offset: Vector2 = game_layout.get("game_offset", Vector2.ZERO)
	var game_size: Vector2 = game_layout.get("game_size", Vector2.ZERO)
	var entry_rect := _target_rect(game_layout)
	_expect(entry_rect.has_area(), "live strip entry rect must resolve for %s" % TARGET_PERK_ID)
	if not entry_rect.has_area():
		return

	var lit := _collect_lit_pixels()
	var lit_count: int = int(lit.get("count", 0))
	_expect(lit_count > 0, "live activation must light pixels on the pillar")
	var lit_bounds: Rect2i = lit.get("bounds", Rect2i())

	# 필러 밖으로 새지 않는가. 플레이필드는 game_offset.x 부터다.
	#
	# ★ 전체 화면 차분으로는 이 질문에 답할 수 없다. 실전투는 main._process() 를
	# 꺼도 셰이더 TIME·AnimationPlayer·앰비언트 파티클이 계속 돌아서, 차분이
	# 이펙트가 아니라 씬 애니메이션을 잡는다(실측: 얼리기 전 15,013px / 얼린 뒤
	# 7,030px, 경계상자가 화면 거의 전체). 그래서 발광이 중심에서 오른쪽으로
	# 실제로 어디까지 이어지는지를 직접 잰다.
	var playfield_left := int(floor(game_offset.x))
	# 판정이 아니라 참고값이다. 아래 print 에서만 쓴다.
	var whole_frame_playfield_px := int(lit.get("playfield_spill", 0))
	var glow_right_edge := _measure_glow_right_edge(entry_rect)
	_expect(
		glow_right_edge < playfield_left,
		"activation glow must stop inside the left pillar: reaches x=%d, playfield starts at x=%d"
		% [glow_right_edge, playfield_left]
	)
	# 잔여 전체 화면 차분이 이펙트가 아니라 앰비언트임을 대조군으로 보인다.
	# 발동 행 밴드와 멀리 떨어진 대조 행 밴드가 플레이필드 안에서 비슷하면
	# 그 픽셀들은 발동과 무관하다.
	var effect_band_ambient := _mean_added_luma_band(
		int(entry_rect.get_center().y), playfield_left, _idle_image.get_width()
	)
	var control_band_ambient := _mean_added_luma_band(
		int(_idle_image.get_height() * 0.82), playfield_left, _idle_image.get_width()
	)
	_expect(
		effect_band_ambient <= maxf(control_band_ambient * 3.0, LUMA_EPSILON),
		"playfield residue in the activation row band must match ambient: effect=%.5f control=%.5f"
		% [effect_band_ambient, control_band_ambient]
	)

	# GRT-057 상자 판정. 헤일로 경계 상자의 네 모서리가 네 변 중점보다 어두워야 한다.
	var center := entry_rect.get_center()
	var base_extent := maxf(entry_rect.size.x, entry_rect.size.y)
	var contract: Dictionary = RuntimePerkHudActivationFxHost.get_visual_contract()
	var halo_radius := base_extent * float(contract.get("halo_diameter_ratio", 0.0)) * 0.5
	_expect(halo_radius > 0.0, "shipped tier must carry a halo layer for the box check")
	if halo_radius <= 0.0:
		return
	var edge_luma := _mean_added_luma([
		center + Vector2(halo_radius, 0.0),
		center + Vector2(-halo_radius, 0.0),
		center + Vector2(0.0, halo_radius),
		center + Vector2(0.0, -halo_radius),
	])
	var corner_luma := _mean_added_luma([
		center + Vector2(halo_radius, halo_radius),
		center + Vector2(-halo_radius, halo_radius),
		center + Vector2(halo_radius, -halo_radius),
		center + Vector2(-halo_radius, -halo_radius),
	])
	_expect(
		corner_luma <= edge_luma * 0.5,
		"halo must fall off radially, not as a box: corner=%.4f edge=%.4f" % [corner_luma, edge_luma]
	)
	_expect(
		corner_luma <= LUMA_EPSILON,
		"halo bounding-box corners must stay dark on the painted chrome, got %.4f" % corner_luma
	)

	# 페인티드 크롬(밝은 탄색) 위의 ADD 발광은 검은 하네스 배경보다 대비가 낮다.
	# 실사용 조건에서 얼마나 읽히는지 숫자로 남긴다(GRT-047 예산 확인용).
	var center_luma := _mean_added_luma([center])
	var entry_bounds := Rect2i(
		maxi(0, int(floor(entry_rect.position.x))),
		maxi(0, int(floor(entry_rect.position.y))),
		int(ceil(entry_rect.size.x)),
		int(ceil(entry_rect.size.y))
	)
	var entry_total := 0.0
	var entry_samples := 0
	var entry_peak := 0.0
	for y in range(entry_bounds.position.y, mini(_idle_image.get_height(), entry_bounds.end.y)):
		for x in range(entry_bounds.position.x, mini(_idle_image.get_width(), entry_bounds.end.x)):
			var sample := _added_luma(x, y)
			entry_total += sample
			entry_peak = maxf(entry_peak, sample)
			entry_samples += 1
	var entry_mean := (entry_total / float(entry_samples)) if entry_samples > 0 else 0.0
	print(
		"feedback22_ca_live_pillar: chrome_contrast entry_mean=%.4f entry_peak=%.4f center=%.4f"
		% [entry_mean, entry_peak, center_luma]
	)
	print(
		"feedback22_ca_live_pillar: glow_right_edge=%d playfield_left=%d margin=%d"
		% [glow_right_edge, playfield_left, playfield_left - glow_right_edge]
	)
	print(
		"feedback22_ca_live_pillar: ambient effect_band=%.5f control_band=%.5f"
		% [effect_band_ambient, control_band_ambient]
	)
	# 아래 두 값은 판정이 아니라 참고다. 실전투는 얼려도 셰이더/애니메이션이 돌아
	# 전체 화면 차분에는 발동과 무관한 픽셀이 섞인다.
	print(
		"feedback22_ca_live_pillar: whole_frame_diff(context only) lit=%d bounds=%s playfield_px=%d"
		% [lit_count, str(lit_bounds), whole_frame_playfield_px]
	)
	print(
		"feedback22_ca_live_pillar: halo_radius=%.1f edge_luma=%.4f corner_luma=%.4f ratio=%.3f"
		% [
			halo_radius,
			edge_luma,
			corner_luma,
			(corner_luma / edge_luma) if edge_luma > 0.0 else 0.0,
		]
	)
	print(
		"feedback22_ca_live_pillar: game_offset=%s game_size=%s entry_rect=%s"
		% [str(game_offset), str(game_size), str(entry_rect)]
	)


# 슬롯 중심에서 오른쪽으로 훑어, 발광이 끊기고 20px 이상 계속 어두우면 거기가
# 발광의 오른쪽 끝이다. 멀리 떨어진 앰비언트 애니메이션이 다시 밝아져도
# 이미 끊긴 뒤이므로 발광 폭으로 세지 않는다.
func _measure_glow_right_edge(entry_rect: Rect2) -> int:
	const DARK_RUN_TO_STOP := 20
	var center := entry_rect.get_center()
	var row_span := int(maxf(4.0, entry_rect.size.y * 0.5))
	var start_x := clampi(int(round(center.x)), 0, _idle_image.get_width() - 1)
	var right_edge := start_x
	var dark_run := 0
	for x in range(start_x, _idle_image.get_width()):
		var column_peak := 0.0
		for offset in range(-row_span, row_span + 1):
			var y := clampi(int(round(center.y)) + offset, 0, _idle_image.get_height() - 1)
			column_peak = maxf(column_peak, _added_luma(x, y))
		if column_peak > LUMA_EPSILON:
			right_edge = x
			dark_run = 0
		else:
			dark_run += 1
			if dark_run >= DARK_RUN_TO_STOP:
				break
	return right_edge


func _mean_added_luma_band(center_y: int, from_x: int, to_x: int) -> float:
	var row_span := 24
	var total := 0.0
	var samples := 0
	for offset in range(-row_span, row_span + 1):
		var y := clampi(center_y + offset, 0, _idle_image.get_height() - 1)
		for x in range(maxi(0, from_x), mini(_idle_image.get_width(), to_x)):
			total += _added_luma(x, y)
			samples += 1
	if samples == 0:
		return 0.0
	return total / float(samples)


func _collect_lit_pixels() -> Dictionary:
	var game_layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE), GAME_SIZE.x, GAME_SIZE.y
	)
	var game_offset: Vector2 = game_layout.get("game_offset", Vector2.ZERO)
	var playfield_left := int(floor(game_offset.x))
	var count := 0
	var spill := 0
	var min_x := VIEW_SIZE.x
	var min_y := VIEW_SIZE.y
	var max_x := -1
	var max_y := -1
	for y in range(_idle_image.get_height()):
		for x in range(_idle_image.get_width()):
			if _added_luma(x, y) <= LUMA_EPSILON:
				continue
			count += 1
			if x >= playfield_left:
				spill += 1
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	var bounds := Rect2i()
	if max_x >= 0:
		bounds = Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
	return {"count": count, "playfield_spill": spill, "bounds": bounds}


func _added_luma(x: int, y: int) -> float:
	var before := _idle_image.get_pixel(x, y)
	var after := _peak_image.get_pixel(x, y)
	return maxf(
		0.0,
		(after.r + after.g + after.b) / 3.0 - (before.r + before.g + before.b) / 3.0
	)


func _mean_added_luma(points: Array) -> float:
	var total := 0.0
	var samples := 0
	for point_value: Variant in points:
		var point: Vector2 = point_value
		var x := clampi(int(round(point.x)), 0, _idle_image.get_width() - 1)
		var y := clampi(int(round(point.y)), 0, _idle_image.get_height() - 1)
		total += _added_luma(x, y)
		samples += 1
	if samples == 0:
		return 0.0
	return total / float(samples)


func _target_rect(game_layout: Dictionary) -> Rect2:
	var catalog := RuntimePerkCatalog.new()
	var renderer := RuntimePerkHudStripRenderer.new()
	var entries := renderer.build_strip_entries(OWNED_LEVELS, catalog)
	var layout := renderer.get_strip_layout(
		entries.size(),
		game_layout.get("game_offset", Vector2.ZERO),
		game_layout.get("game_size", Vector2.ZERO)
	)
	for entry_index in range(entries.size()):
		if str((entries[entry_index] as Dictionary).get("id", "")) == TARGET_PERK_ID:
			return renderer.get_strip_entry_rect(layout, entry_index)
	return Rect2()


func _capture(main_node: Node, file_name: String) -> Image:
	if not await _enforce_view_geometry(VIEW_SIZE):
		_fail(
			"window geometry would not settle at %s before %s, got %s"
			% [str(VIEW_SIZE), file_name, str(DisplayServer.window_get_size())]
		)
		return null
	_request_redraw(main_node)
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("live pillar capture came back empty: %s" % file_name)
		return null
	if image.get_size() != VIEW_SIZE:
		_fail("live pillar capture must be %s, got %s" % [str(VIEW_SIZE), str(image.get_size())])
		return null
	image.convert(Image.FORMAT_RGBA8)
	var path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(file_name))
	if image.save_png(path) != OK:
		_fail("failed to save live pillar capture: %s" % path)
		return null
	return image


func _prepare_selection_state(stage: int) -> void:
	var selection_state := root.get_node_or_null("GameSelectionState")
	if selection_state == null:
		return
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "smasher",
			"runtime_id": "smasher",
			"name": "스매셔",
		})
	if selection_state.has_method("set_stage"):
		selection_state.set_stage(stage)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()


func _prepare_battle_scene(main_node: Node, stage: int) -> void:
	main_node.set("current_stage", stage)
	main_node.set("selected_character_type", "smasher")
	main_node.set("selected_runtime_character_id", "smasher")
	main_node.set("selected_character_id", "smasher")
	main_node.set("selected_character_name", "스매셔")
	if main_node.has_method("_initialize_battle"):
		main_node.call("_initialize_battle", false)
	if main_node.has_method("configure_player_character"):
		main_node.call("configure_player_character", "smasher")
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if flow != null:
		flow.set("_battle_initialized", true)
		flow.set("_stage_landing_intro_started", true)
		flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	var round_state: Object = _get_module(main_node, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	main_node.set("ball_active", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.set("player_pos", Vector2(310.0, 650.0))
	_request_redraw(main_node)


func _set_view_geometry(view_size: Vector2i) -> void:
	# 다른 세션의 창이 포커스를 뺏으면 창 모드가 풀스크린으로 튀어 캡처가
	# 데스크톱 해상도로 잡힌다(실측 3840x2160). 모드를 명시하고 실제로 적용될
	# 때까지 확인한다.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_size = view_size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = view_size
	DisplayServer.window_set_size(view_size)


func _enforce_view_geometry(view_size: Vector2i) -> bool:
	for _attempt in range(10):
		if DisplayServer.window_get_size() == view_size and root.size == view_size:
			return true
		_set_view_geometry(view_size)
		await process_frame
	return DisplayServer.window_get_size() == view_size


func _request_redraw(main_node: Node) -> void:
	# 이 도구는 상태 사이에서 main._process() 를 얼리므로 물리 쪽 더티 플래그를
	# 흘려보낼 프레임 종료 훅이 없다. 캡처 드라이버는 유휴 경로 호출자이므로
	# 즉시 리드로를 한 번 직접 요청해도 된다.
	if main_node.has_method("queue_redraw"):
		main_node.queue_redraw()


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	_idle_image = null
	_peak_image = null
	for _frame in range(4):
		await process_frame
	var code := 0
	if _failures.is_empty():
		print(
			"feedback22_ca_live_battle_pillar_visual_qa: captures=2 output_dir=%s"
			% ProjectSettings.globalize_path(OUTPUT_DIR)
		)
		print("feedback22_ca_live_battle_pillar_visual_qa: ok")
	else:
		for failure in _failures:
			push_error("feedback22_ca_live_battle_pillar_visual_qa: %s" % failure)
		code = 1
	# ★ 실전투 씬을 띄운 뒤 quit() 을 직접 부르면 배경 지연 로드가 해체 중에
	# 착지해 셰이더 preload 가 깨진다(실측: character_topdown_rim 외 3종).
	# 셰이더 파일은 전부 정상이며 단독 로드도 된다. 이 레포의 라이브 씬 QA 는
	# ApplicationQuitCoordinator 를 통해 정렬된 해체를 거친다.
	var quit_coordinator := root.get_node_or_null("ApplicationQuitCoordinator")
	if quit_coordinator != null and quit_coordinator.has_method("request_quit"):
		print("feedback22_ca_live_battle_pillar_visual_qa: graceful_quit_requested=1")
		quit_coordinator.call("request_quit", code)
		return
	push_error(
		"feedback22_ca_live_battle_pillar_visual_qa: ApplicationQuitCoordinator was unavailable"
	)
	quit(1)
