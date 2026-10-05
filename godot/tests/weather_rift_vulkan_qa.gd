extends SceneTree

# 혼란의 틈 실창 Vulkan QA (2026-10-05). 제품 부트(한미량, 1층, 1920x1080 풀블리드)에서 불씨 규칙 HUD 를 세우고
# 디버그 강제로 틈을 연 뒤 생산 경로(날씨 드라이버 → 다리 → 틈 상태)로 공을 쏘고 놓치게 해 캡처한다.
#   00 무날씨 / 01 틈 열림 / 02 첫 발사 섬광 / 03 공 셋이 나는 중(틈은 닫힘) / 04 본 공 자리 공(본 공 렌더러 + 틈 표지) /
#   05 즉시 차감(상단 불씨·실점 파단) / 06·07 전광판 소멸
# 판정: 틈 자리가 보랏빛으로 밝아지고 가운데 공허가 어둡다, 공을 다 뱉고 나면 틈 자리의 공허와 보랏빛이 사라진다,
# 세 공 자리에 밝은 본 공 코어, 본 공 자리 공은 실제 본 공으로 그려지고 둘레에 옥빛 혼불이 돈다, 즉시 차감 뒤 상단
# 투영이 줄고 전광판은 라운드 요약을 싣는다, 필드 밖 레터박스는 틈 연출로 변하지 않는다. 캡처는 content_scale DISABLED.

const MainScene := preload("res://scenes/main.tscn")
const WeatherRiftState := preload("res://scripts/stages/common/weather_rift_state.gd")
const OUTPUT := "res://.godot/weather_rift_qa/"
const TICK := 1.0 / 60.0

var _view := Vector2i(1920, 1080)
var _main: Node
var _registry: Object
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("RIFT-QA requires a real window")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	current_scene = _main
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
	if not ready:
		_fail("production prewarm did not finish")
		await _finish()
		return
	print("RIFT-QA production boot ready")
	_main.set_process(false)
	_main.set_physics_process(false)
	_registry = _main.get("gameplay_modules")
	# 로딩 화면·인트로를 닫고 서브 직전 전투 화면을 세운다(stage2_wide_vulkan_qa 와 같은 순서).
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var tower: Object = _module("tower_ascent_flow_owner")
	if tower != null:
		tower.set("_map_overlay_active", false)
		tower.set("_map_overlay_closing", false)
		tower.set("_active", false)
		tower.set("_phase", 0)
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _registry)
	_set_ember_hud_state(5, 7, 4, 4)
	_module("battle_scene_effects_update_driver").update_effects(_main, _registry, 0.0)
	for _frame in range(20):
		_geometry()
		_main.queue_redraw()
		await process_frame
	var weather: Object = _module("weather_event_state")
	var driver: Object = _module("battle_scene_weather_update_driver")
	var width: float = float(_main.get("playfield_width"))
	var layout: Dictionary = _module("battle_view_layout").build_game_layout(Vector2(_view), width, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(layout.get("render_scale", 1.0))
	print("RIFT-QA field width=%.0f offset=%s scale=%.3f" % [width, str(offset), scale])
	var before: Image = await _capture("00_no_weather")
	# 01 틈 열림: 디버그 강제 = 제품 F6 경로(드라이버).
	var started: Dictionary = driver.debug_force_weather_event("rift", _main, _registry)
	_expect(bool(started.get("started", false)) and weather.is_rift_open(), "rift opens through the production debug driver")
	# 날씨 틱(배너 페이드인)만 돌린다. 물리는 꺼져 있으므로 직접 부른다.
	for _frame in 50:
		weather.update(_main, _registry, TICK)
	await create_timer(0.75).timeout
	var open: Image = await _capture("01_rift_open")
	var center_screen := offset + Vector2(width * 0.5, 375.0) * scale
	var box := Rect2i(Vector2i(center_screen - Vector2(70.0, 110.0) * scale), Vector2i(Vector2(140.0, 220.0) * scale))
	var before_box := _mean(before, box)
	var open_box := _mean(open, box)
	var bright_rim := _count(open, box, func(c: Color) -> bool: return c.get_luminance() > 0.72 and c.b > c.g)
	var dark_core := _count(open, Rect2i(Vector2i(center_screen - Vector2(6.0, 40.0) * scale), Vector2i(Vector2(12.0, 80.0) * scale)),
		func(c: Color) -> bool: return c.get_luminance() < 0.22 and c.b >= c.g)
	print("RIFT-QA open box before=%s open=%s rim=%d core=%d" % [before_box, open_box, bright_rim, dark_core])
	_expect(open_box.b - open_box.g > before_box.b - before_box.g + 0.03, "rift tints its area violet")
	_expect(bright_rim > 40, "rift rim and wisps glow (bright violet pixels %d)" % bright_rim)
	_expect(dark_core > 20, "the tear keeps a dark void at its heart (%d)" % dark_core)
	if offset.y >= 8.0:
		var margin_before := _mean(before, Rect2i(0, 0, _view.x, int(offset.y) - 4))
		var margin_open := _mean(open, Rect2i(0, 0, _view.x, int(offset.y) - 4))
		_expect(absf(margin_open.get_luminance() - margin_before.get_luminance()) < 0.02, "letterbox above the field stays untouched")
	# 02 첫 발사: 생산 서브 경로(드라이버 → 다리)로 발사를 시작하고 공 틱을 돌린다.
	_expect(bool(driver.try_begin_rift_serve(_main, _registry)), "serve hands the round to the rift")
	_expect(not bool(_main.get("ball_active")), "main ball is parked during the barrage")
	var rift: Object = weather.get_rift_state()
	for _frame in int(WeatherRiftState.FIRST_LAUNCH_DELAY_FRAMES) + 2:
		driver.update_rift_balls(_main, _registry, TICK)
	_expect(rift.launched_count == 1, "first rift ball launched")
	await _capture("02_first_launch")
	# 03 공 셋 + 틈 닫힘: 세 공을 다 뱉은 뒤 틈은 닫히고 공만 난다(사용자 "공만 뱉고 다시 사라져야").
	# 자리를 정해 띄우고 몇 틱 날려 꼬리를 만든다(패들은 비켜 두고, 플레이어 쪽으로 급히 내려오는 공은 두지 않는다).
	_main.set("player_pos", Vector2(-4000.0, 688.0))
	_main.set("boss_pos", Vector2(-4000.0, 25.0))
	var flights := [
		[Vector2(width * 0.30, 260.0), Vector2(3.0, -5.6)],
		[Vector2(width * 0.62, 470.0), Vector2(-3.0, -2.0)],
		[Vector2(width * 0.75, 330.0), Vector2(-2.5, -6.0)],
	]
	for index in 3:
		var slot: Dictionary = rift.balls[index]
		slot.state = WeatherRiftState.SLOT_FLYING
		slot.serial = 100 + index
		slot.pos = flights[index][0]
		slot.vel = flights[index][1]
		slot.speed = Vector2(flights[index][1]).length()
		slot.launched_msec = Time.get_ticks_msec() - 1000
		slot.trail_count = 0
		slot.trail_head = 0
	rift.launched_count = WeatherRiftState.BALL_COUNT
	rift.mouth_closing_msec = Time.get_ticks_msec()
	await create_timer(0.85).timeout
	for _frame in WeatherRiftState.TRAIL_LENGTH:
		driver.update_rift_balls(_main, _registry, TICK)
	_expect(int(rift.main_index) < 0, "no rift ball heads for the player yet (all on rift physics)")
	var three: Image = await _capture("03_three_balls")
	var lit_cores := 0
	for slot: Dictionary in rift.balls:
		var screen := offset + Vector2(slot.pos) * scale
		var core: Color = three.get_pixelv(Vector2i(screen))
		print("RIFT-QA ball at %s core=%s" % [str(screen), str(core)])
		if core.get_luminance() > 0.78:
			lit_cores += 1
	_expect(lit_cores == 3, "all three rift balls show a bright energy core (%d)" % lit_cores)
	var closed_box := _mean(three, box)
	var closed_core := _count(three, Rect2i(Vector2i(center_screen - Vector2(6.0, 40.0) * scale), Vector2i(Vector2(12.0, 80.0) * scale)),
		func(c: Color) -> bool: return c.get_luminance() < 0.22 and c.b >= c.g)
	print("RIFT-QA closed box=%s core=%d" % [closed_box, closed_core])
	_expect(closed_core <= 2, "after the last launch the tear's dark void is gone (%d)" % closed_core)
	_expect(closed_box.b - closed_box.g < open_box.b - open_box.g - 0.02, "the rift's violet is gone once it has spat all balls")
	# 04 본 공 자리: 플레이어 쪽으로 내려오는 공이 본 공 자리를 넘겨받아 실제 본 공으로 그려진다.
	var handed: Dictionary = rift.balls[1]
	handed.pos = Vector2(width * 0.55, 560.0)
	handed.vel = Vector2(-1.0, 5.0)
	driver.update_rift_balls(_main, _registry, TICK)
	_expect(int(rift.main_index) == 1 and bool(_main.get("ball_active")), "the descending rift ball takes the main-ball slot")
	var main_image: Image = await _capture("04_main_slot")
	var main_screen := offset + Vector2(_main.get("ball_pos")) * scale
	var main_core: Color = main_image.get_pixelv(Vector2i(main_screen))
	# 옥빛 혼불은 초록이 파랑보다 강하다(본 공 코어는 파랑이 더 강하다). 넘김 전 같은 자리와 견준다.
	var mark_box := Rect2i(Vector2i(main_screen - Vector2(48.0, 48.0) * scale), Vector2i(Vector2(96.0, 96.0) * scale))
	var jade_test := func(c: Color) -> bool: return c.g > 0.70 and c.g > c.b + 0.03 and c.g > c.r + 0.12
	var jade := _count(main_image, mark_box, jade_test)
	var jade_before := _count(three, mark_box, jade_test)
	print("RIFT-QA main slot at %s core=%s jade=%d before=%d" % [str(main_screen), str(main_core), jade, jade_before])
	_expect(main_core.get_luminance() > 0.78, "the main-slot ball is drawn by the main ball renderer")
	_expect(jade - jade_before > 12, "the main-slot ball carries the jade rift mark (%d vs %d)" % [jade, jade_before])
	# 05 즉시 차감: 본 공 자리 공을 아래 골라인 밖으로 보내고 본 공 득점 콜백 입구(드라이버)로 넘긴다 → 플레이어가 놓친 것.
	var ember: Object = _module("ember_run_life_state")
	var player_before := int(ember.player_current)
	_main.set("ball_pos", Vector2(width * 0.55, 760.0))
	_expect(bool(driver.try_route_rift_ball_score("boss", _main, _registry)), "the main-slot ball's goal routes through the rift bridge")
	_expect(int(ember.player_current) == player_before - 1, "top HUD projection drops one ember immediately")
	_expect(not _module("scoreboard_state").is_active(), "no scoreboard while rift balls remain")
	_expect(not bool(_main.get("ball_active")), "the main ball is parked after the immediate deduction")
	await create_timer(0.30).timeout
	await _capture("05_live_deduction")
	# 06·07 전광판: 남은 두 공을 보스 쪽 골라인 위로 보내 마지막 공에서 평소 득점 경로가 선다.
	for index in [0, 2]:
		var slot: Dictionary = rift.balls[index]
		slot.pos = Vector2(Vector2(slot.pos).x, 6.0)
		slot.vel = Vector2(0.0, -6.0)
	for _frame in 4:
		driver.update_rift_balls(_main, _registry, TICK)
	var board: Object = _module("scoreboard_state")
	_expect(board.is_active(), "last rift ball opens the scoreboard")
	print("RIFT-QA scoreboard burns=%s count=%d duration=%.2f" % [str(board.get_ember_round_burns()), board.get_ember_burn_count(), board.get_total_duration()])
	_expect(not board.get_ember_round_burns().is_empty(), "scoreboard carries the round summary")
	_main.set_process(true)
	await create_timer(1.15).timeout
	await _capture("06_scoreboard_burn")
	await create_timer(0.45).timeout
	await _capture("07_scoreboard_burn_late")
	_main.set_process(false)
	await _finish()


func _set_ember_hud_state(player_current: int, player_max: int, boss_current: int, boss_max: int) -> void:
	var run: Object = _module("tower_ascent_run_state")
	if not run.has_started():
		run.begin("rift-qa", {"gold": 300, "muhon": 2})
	run.ember_current = player_current
	run.ember_max = player_max
	run.ember_intro_seen = true
	var score: Object = _module("match_score_state")
	score.configure_ember_goal(player_current, boss_max)
	score.player_score = boss_max - boss_current
	var ember: Object = _module("ember_run_life_state")
	ember.begin_battle(run, score)
	ember.battle_started_msec = 0
	ember.sync()
	_module("scoreboard_state").sync_score_rules(score, ember)


func _module(key: String) -> Object:
	return _main.call("_get_module", key)


func _geometry() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	DisplayServer.window_set_size(_view)


func _capture(label: String) -> Image:
	_geometry()
	for _frame in range(4):
		_main.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution for " + label)
	if image != null:
		var path := ProjectSettings.globalize_path(OUTPUT + "%dx%d_%s.png" % [_view.x, _view.y, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("RIFT-QA captured ", path)
	return image


func _mean(image: Image, box: Rect2i) -> Color:
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	var clipped := box.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(clipped.position.y, clipped.end.y, 2):
		for x in range(clipped.position.x, clipped.end.x, 2):
			sum += image.get_pixel(x, y)
			count += 1
	return sum / float(maxi(1, count))


func _count(image: Image, box: Rect2i, predicate: Callable) -> int:
	var total := 0
	var clipped := box.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			if bool(predicate.call(image.get_pixel(x, y))):
				total += 1
	return total


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	if _main != null:
		_main.call("_exit_tree")
		_main.set("gameplay_modules", null)
		_main.queue_free()
	for _frame in range(45):
		await process_frame
	for failure in _failures:
		push_error("RIFT-QA " + failure)
	if _failures.is_empty():
		print("weather_rift_vulkan_qa: ok captures=8")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if _failures.is_empty() else 1)
