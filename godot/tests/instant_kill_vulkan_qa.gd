extends SceneTree

# 즉살 연출 실창 Vulkan QA (2026-10-05). 제품 부트(한미량, 1층, 1920x1080 풀블리드)에서 불씨 규칙 HUD 를 세우고, 보스가 방금
# 공을 친 직후(보스 재충돌 잠금 10 프레임)처럼 둔 뒤 제품 루프(process + physics)를 그대로 돌린다.
#   --scenario=shield(기본): 보스 바로 아래로 내려오는 공 위에 실제 회천비륜 방패를 띄워 둔다. 방패가 공을 쳐 올린다.
#   --scenario=rock: 보스 바로 앞에 실제 지맥진동 바위를 놓고 보스가 친 공이 그 바위로 내려온다. 바위가 공을 되튀긴다.
# 어느 쪽이든 공은 보스를 그대로 지나 골라인을 넘고(실제 관통·득점 판정), 득점 초크 포인트가 즉살 연출을 건다.
# 판정(픽셀): 일획 박자에 보스 둘레가 달라진다(가름·질림), 이름판 낙관 한가운데가 주홍이다, 연출 동안 득점판 두루마리가 아직
# 덮지 않는다, 연출 뒤 두루마리가 이어 받는다.
# 캡처는 content_scale DISABLED, godot/.godot/instant_kill_qa/ 아래. -View 3840x2160 -Stage 5 로 4K·어두운 층도 본다.

const MainScene := preload("res://scenes/main.tscn")
const Renderer := preload("res://scripts/effects/instant_kill_renderer.gd")
const OUTPUT := "res://.godot/instant_kill_qa/"
const CAPTURE_FRAMES := [1.0, 3.0, 6.0, 10.0, 13.0, 18.0, 26.0, 34.0, 42.0, 50.0]

var _view := Vector2i(1920, 1080)
var _stage := 1
var _tag := ""
var _scenario := "shield"
var _final := false
var _main: Node
var _registry: Object
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("KILL-QA requires a real window")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--scenario="):
			_scenario = arg.trim_prefix("--scenario=")
		elif arg == "--final=1":
			_final = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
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
	print("KILL-QA production boot ready stage=%d" % _stage)
	# 사용자 저장 화면 설정이 전체화면이면 제품 부트가 건 전체화면 복구 확인이 뒤늦게 창을 다시 전체화면으로 돌린다.
	# 제품 경로로 창 모드를 한 번 요청해 그 확인을 물린다(요청 번호만 바뀌고 설정 파일은 저장하지 않는다).
	_module("battle_view_layout").apply_display_mode(root, "windowed")
	_geometry()
	_main.set_process(false)
	_main.set_physics_process(false)
	_registry = _main.get("gameplay_modules")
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
	# --final=1: 보스 불씨가 하나 남아 이번 즉살이 결승점이다.
	_set_ember_hud_state(5, 7, 1 if _final else 4, 4)
	var kill: Object = _registry.get_cached_instance("instant_kill_state")
	_expect(kill != null, "smasher boot prewarm created the instant kill presentation module")
	if kill != null:
		var pipeline: Dictionary = kill.get_pipeline_status()
		print("KILL-QA pipeline %s" % str(pipeline))
		_expect(bool(pipeline.get("host_prewarmed", false)), "boot prewarm built the host")
	_module("battle_scene_effects_update_driver").update_effects(_main, _registry, 0.0)
	var width: float = float(_main.get("playfield_width"))
	round_state.begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("player_pos", Vector2(width * 0.15, float(_main.get("player_pos").y)))
	for _frame in range(12):
		_geometry()
		_main.queue_redraw()
		await process_frame
	var boss_pos: Vector2 = _main.get("boss_pos")
	var boss_size := Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height")))
	var layout: Dictionary = _module("battle_view_layout").build_game_layout(Vector2(_view), width, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(layout.get("render_scale", 1.0))
	var boss_center := boss_pos + boss_size * 0.5 + Vector2(0.0, 25.0)
	var boss_probe := Rect2i(Vector2i(offset + (boss_center - Vector2(48.0, 50.0)) * scale), Vector2i(Vector2(96.0, 100.0) * scale))
	var rally: Image = await _capture("00_rally")
	var rally_boss := _mean(rally, boss_probe)
	# PNG 저장으로 길어진 프레임을 흘려보내 물리를 켤 때 따라잡기 틱이 몰리지 않게 한다.
	for _frame in range(3):
		await process_frame
	# 보스가 방금 친 공: 보스 바로 아래로 내려오는 중, 보스 재충돌 잠금이 막 걸렸다.
	var ball_center := Vector2(boss_pos.x + boss_size.x * 0.5 + 10.0, boss_pos.y + boss_size.y + 26.0)
	var ball_vel := Vector2(0.6, 12.0)
	if _scenario == "rock":
		# 실제 지맥진동 바위: 보스 바로 앞에 내려앉은 바위 하나. 공은 그 바위 바로 위에서 보스 쪽으로부터 내려온다.
		var vision: Object = _module("cheongringwi_vision_chosik_state")
		var built: Array = vision._build_rocks({"width": width, "height": 750.0})
		var rock: Dictionary = built[0]
		var rock_pos := Vector2(boss_pos.x + boss_size.x * 0.5 + 6.0, boss_pos.y + boss_size.y + 66.0)
		for key in ["pos", "start_pos", "target_pos"]:
			rock[key] = rock_pos
		rock["falling"] = false
		rock["drop_delay"] = 0.0
		rock["fall_progress"] = 1.0
		rock["collision_cooldown"] = 0.0
		rock["life_remaining"] = 8.0
		vision.rocks = [rock]
		ball_center = rock_pos + Vector2(2.0, -(float(rock.get("radius", 30.0)) + 14.3 + 4.0))
		ball_vel = Vector2(0.3, 12.0)
		print("KILL-QA rock scenario rock=%s radius=%.1f ball=%s" % [str(rock_pos), float(rock.get("radius", 0.0)), str(ball_center)])
	_main.set("ball_pos", ball_center)
	_main.set("ball_vel", ball_vel)
	_main.set("boss_collision_cooldown", 10.0)
	var intensity: Object = _registry.get_cached_instance("ball_intensity")
	if intensity != null:
		intensity.register_hit("boss")
	if _scenario != "rock":
		# 실제 회천비륜 방패: 공 자리에서 바로 맞도록 날아온 상태로 둔다(제품 update_and_collide 가 다음 물리 틱에 공을 친다).
		var shield: Object = _module("smasher_shield_kiting_state")
		var now := Time.get_ticks_msec()
		var projectile: Dictionary = shield._build_projectile(ball_center, now - 2000, {"ball_pos": ball_center, "ball_vel": ball_vel})
		projectile["state"] = "outbound"
		projectile["start_position"] = ball_center
		projectile["launch_target"] = ball_center
		projectile["curve_strength"] = 0.0
		projectile["homing_strength"] = 0.0
		projectile["outbound_progress"] = 0.2
		projectile["outbound_duration_msec"] = 5000
		projectile["outbound_started_msec"] = now
		projectile["last_update_msec"] = now
		projectile["gold_awarded"] = true
		shield.projectile = projectile
	var score: Object = _module("match_score_state")
	var player_score_before := int(score.get("player_score"))
	var started_msec := Time.get_ticks_msec()
	_main.set_process(true)
	_main.set_physics_process(true)
	var waited := 0
	while kill != null and not bool(kill.active) and waited < 600:
		await process_frame
		waited += 1
	_expect(kill != null and bool(kill.active), "the %s bounce carried the ball through the boss into a real score and 즉살 fired" % _scenario)
	_expect(int(score.get("player_score")) == player_score_before + 1, "the player scored through the production path")
	if kill == null or not bool(kill.active):
		await _finish()
		return
	print("KILL-QA fired after %d frames source=%s" % [waited, str(kill.source)])
	print("KILL-QA geometry boss_pos_now=%s boss_center=%s pierce=%s start=%s end=%s title=%s offset=%s scale=%.4f hit=%s" % [
		str(_main.get("boss_pos")), str(kill.boss_center), str(kill.pierce), str(kill.stroke_start), str(kill.stroke_end),
		str(kill.title_center), str(offset), scale, str(kill.hit_pos)])
	var scoreboard: Object = _module("scoreboard_state")
	# 이름판 낙관 자리: 렌더러의 배치 함수 그대로(화면 좌표, 셰이크 무시).
	var title_screen: Vector2 = offset + (kill.title_center as Vector2) * scale
	var metrics: Array = Renderer.title_metrics(Renderer.InkTextures.peek_brush_font(), str(Renderer.resolve_texts().get("kill", "")), scale, width)
	var seal_center: Vector2 = Renderer.seal_anchor(title_screen, float(metrics[0]), Renderer.BAND_HEIGHT * scale)
	var seal_probe := Rect2i(Vector2i(seal_center + Vector2(-8.0, -26.0) * scale), Vector2i(Vector2(16.0, 10.0) * scale))
	var cut_seen := false
	for index in CAPTURE_FRAMES.size():
		var target: float = CAPTURE_FRAMES[index]
		var frames_waited := 0
		while float(kill.frame) < target and bool(kill.active) and frames_waited < 2400:
			await process_frame
			frames_waited += 1
		# 앞 캡처로 세웠던 물리가 다시 흘러 호스트가 정지 숨김에서 풀린 뒤 찍는다.
		for _settle in range(2):
			await process_frame
		var host: Object = kill.get_fx_host()
		var host_status: Dictionary = host.get_debug_status() if host != null else {}
		print("KILL-QA f=%.1f t=%.2f active=%s host_visible=%s cut=%.2f flash=%.2f ink=%s title=%s scoreboard_timer=%.3f hold=%.3f" % [
			float(kill.frame),
			float(Time.get_ticks_msec() - started_msec) / 1000.0,
			str(kill.active),
			str(host_status.get("visible", false)),
			float(host_status.get("cut_shift_px", 0.0)),
			float(host_status.get("cut_flash", 0.0)),
			str(host_status.get("ink_drawn", 0)),
			str(host_status.get("title_drawn", 0)),
			float(scoreboard.get_timer()),
			float(scoreboard.get_impact_hold_remaining()),
		])
		if bool(host_status.get("cut_visible", false)):
			var cut_rect: Rect2 = host_status.get("cut_rect_global", Rect2())
			_expect(cut_rect.position.y >= offset.y - 0.5, "the cut never reaches the top HUD scoreboard above the field (%s, field top %.1f)" % [str(cut_rect), offset.y])
		var shot: Image = await _capture("%02d_f%03d" % [index + 1, int(target)])
		if shot == null:
			continue
		if bool(kill.active):
			_expect(is_zero_approx(float(scoreboard.get_timer())), "the scroll waits while 즉살 plays (f=%.1f)" % float(kill.frame))
		if target <= 6.0:
			var boss := _mean(shot, boss_probe)
			var delta := absf(boss.r - rally_boss.r) + absf(boss.g - rally_boss.g) + absf(boss.b - rally_boss.b)
			print("KILL-QA boss probe rally=%s now=%s delta=%.3f" % [str(rally_boss), str(boss), delta])
			if delta > 0.06:
				cut_seen = true
		elif is_equal_approx(target, 18.0):
			var seal := _mean(shot, seal_probe)
			print("KILL-QA seal probe=%s" % str(seal))
			_expect(seal.r > 0.50 and seal.r > seal.g + 0.25 and seal.r > seal.b + 0.25, "the vermilion seal is stamped on the name plate")
	_expect(cut_seen, "the boss region visibly changes on the slash beat")
	_expect(bool(kill.match_finished) == _final, "the trigger knows whether this was the match point")
	await _follow_after_kill(kill, scoreboard, started_msec)
	_main.set_process(false)
	_main.set_physics_process(false)
	await _finish()



# 연출이 끝난 뒤: 전광판(두루마리)이 이어 받아 제 길이를 끝까지 돌고, 다음 서브(결승점이면 실제 승리 연출)로 넘어간다.
# 각 단계는 상태 플래그가 아니라 일어난 일로 판정한다(Codex 리뷰 2026-10-05: 92% 지점만 보던 완주 검사와 승리 진입 미확인).
#   완주: 끝나기 직전 관측한 전광판 시계 + 그 프레임에 더해질 process delta 가 끝 시각에 닿는다(허용치 = 마지막 한 프레임).
#   다음 서브: 서브 대기 플래그가 아니라 실제 서브 시작(round_start_time_msec 갱신, 전광판이 끝난 뒤).
#   승리: 전광판 승리 전환·보스 혼 승천·승리 하이라이트·전리품 단계 가운데 하나가 실제로 켜졌다. 전광판 전과 전광판이 도는
#   매 프레임에는 꺼져 있어야 한다(Codex 재리뷰 2026-10-06: 시작 전·종료 후만 보면 도중의 조기 진입을 놓친다).
func _follow_after_kill(kill: Object, scoreboard: Object, started_msec: int) -> void:
	var after_wait := 0
	while bool(kill.active) and after_wait < 600:
		await process_frame
		after_wait += 1
	_expect(not bool(kill.active), "the presentation retires")
	var kill_end_sec := float(Time.get_ticks_msec() - started_msec) / 1000.0
	var round_state: Object = _module("round_flow_state")
	var serve_msec_before := int(round_state.get("round_start_time_msec"))
	_expect(_victory_entered() == "", "no victory presentation runs before the scoreboard")
	var board_total: float = float(scoreboard.get_total_duration())
	var board_marks: Array[float] = [0.10, 0.40, 0.90, 1.40, board_total * 0.92]
	var mark_index := 0
	var board_started_sec := -1.0
	var board_ended_sec := -1.0
	var board_end_msec := -1
	var max_board_timer := 0.0
	var predicted_end := 0.0
	var early_victory := ""
	var early_victory_timer := -1.0
	var follow := 0
	while follow < 1800:
		var board_timer := float(scoreboard.get_timer())
		max_board_timer = maxf(max_board_timer, board_timer)
		if board_started_sec < 0.0 and board_timer > 0.0:
			board_started_sec = float(Time.get_ticks_msec() - started_msec) / 1000.0
		if mark_index < board_marks.size() and board_timer >= board_marks[mark_index]:
			print("KILL-QA board t=%.2f timer=%.3f/%.3f alpha=%.2f active=%s" % [
				float(Time.get_ticks_msec() - started_msec) / 1000.0, board_timer, board_total,
				float(scoreboard.get_overlay_alpha()), str(scoreboard.is_active())])
			await _capture("9%d_board_%03d" % [mark_index, int(board_marks[mark_index] * 100.0)])
			mark_index += 1
		# 결승점: 끝난 두루마리는 다음 물리 틱에 승리 흐름이 넘겨받는다(대기 표시 → 승리 전환 또는 놓아줌). 어느 쪽이든 여기서 끝이다.
		var handoff := _final and (bool(scoreboard.is_final_victory_handoff_pending()) or bool(scoreboard.is_victory_margin_transform_active()))
		if (not bool(scoreboard.is_active()) and board_started_sec >= 0.0) or handoff:
			board_ended_sec = float(Time.get_ticks_msec() - started_msec) / 1000.0
			board_end_msec = Time.get_ticks_msec()
			break
		# 아직 끝나지 않은 전광판 위에서 승리 연출이 먼저 켜지면 순서가 깨진 것이다(끝 판정 뒤에 본다: 결승점의 전광판 승리 전환은 끝이다).
		var running_victory := _victory_entered()
		if running_victory != "" and early_victory == "":
			early_victory = running_victory
			early_victory_timer = board_timer
		# process_frame 은 같은 프레임 _process 앞에 온다: 이번 프레임 전광판 갱신이 더할 시간 = 지금의 process delta.
		predicted_end = float(scoreboard.get_timer()) + float(_main.get_process_delta_time())
		await process_frame
		follow += 1
	print("KILL-QA timeline kill_end=%.2fs board_start=%.2fs board_end=%.2fs board_total=%.3f max_timer=%.3f predicted_end=%.3f marks=%d final=%s" % [
		kill_end_sec, board_started_sec, board_ended_sec, board_total, max_board_timer, predicted_end, mark_index, str(_final)])
	_expect(board_started_sec >= 0.0 and board_started_sec >= kill_end_sec - 0.05, "the scoreboard starts only after 즉살 ends")
	_expect(mark_index == board_marks.size(), "the scoreboard passes every capture mark (%d/%d)" % [mark_index, board_marks.size()])
	_expect(board_ended_sec > board_started_sec, "the scoreboard reaches its end")
	_expect(early_victory == "", "no victory presentation starts while the scoreboard is still running (%s at %.3f)" % [early_victory, early_victory_timer])
	_expect(predicted_end >= board_total - 0.002, "the scoreboard runs its full length (last frame reaches %.3f of %.3f)" % [predicted_end, board_total])
	if _final:
		var victory := ""
		var victory_wait := 0
		while victory == "" and victory_wait < 900:
			victory = _victory_entered()
			if victory == "":
				await process_frame
				victory_wait += 1
		print("KILL-QA victory entered=%s after %d frames" % [victory, victory_wait])
		_expect(victory != "", "the match point enters a real victory presentation after the scoreboard")
		# 승리 연출이 화면에 드러나도록 조금 흘려보낸 뒤 찍는다(판정은 위의 상태 진입).
		for _frame in range(45):
			await process_frame
		await _capture("98_victory")
	else:
		var serve_wait := 0
		while serve_wait < 900 and int(round_state.get("round_start_time_msec")) == serve_msec_before:
			await process_frame
			serve_wait += 1
		var served_msec := int(round_state.get("round_start_time_msec"))
		print("KILL-QA next serve started_msec=%d board_end_msec=%d after %d frames" % [served_msec, board_end_msec, serve_wait])
		_expect(served_msec != serve_msec_before and served_msec >= board_end_msec, "the next serve actually starts after the scoreboard")
		await _capture("98_next_serve")


# 실제 승리 연출 소유자 가운데 켜진 것의 이름(없으면 ""). 생산 흐름 battle_scene_match_flow_driver._try_start_victory_presentation 순서.
func _victory_entered() -> String:
	var scoreboard: Object = _module("scoreboard_state")
	if scoreboard != null and bool(scoreboard.is_victory_margin_transform_active()):
		return "scoreboard_victory_transform"
	for key in ["boss_soul_ascension_state", "victory_highlight_playback_state", "victory_loot_phase_state"]:
		var state: Object = _registry.get_cached_instance(key)
		if state != null and state.has_method("is_active") and bool(state.is_active()):
			return key
	return ""

func _set_ember_hud_state(player_current: int, player_max: int, boss_current: int, boss_max: int) -> void:
	var run: Object = _module("tower_ascent_run_state")
	if not run.has_started():
		run.begin("kill-qa", {"gold": 300, "muhon": 2})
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
	await RenderingServer.frame_post_draw
	# 프레임 정확도: PNG 저장이 수백 ms 걸리므로 그동안 물리를 세워 다음 박자가 따라잡기로 건너뛰지 않게 한다.
	# 두루마리 대기(process 시간)도 같이 세운다: 연출 시계(물리)와 함께 멈춰야 둘의 박자가 캡처 사이에 어긋나지 않는다.
	var physics_was_on: bool = _main != null and _main.is_physics_processing()
	if physics_was_on:
		_main.set_physics_process(false)
		_main.set_process(false)
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution for " + label)
	if image != null:
		var prefix := ("%s_" % _tag) if _tag != "" else ""
		var path := ProjectSettings.globalize_path(OUTPUT + "%s%s%s_%dx%d_s%d_%s.png" % [prefix, _scenario, "_final" if _final else "", _view.x, _view.y, _stage, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("KILL-QA captured ", path)
	if physics_was_on:
		# 저장으로 길어진 프레임의 따라잡기 물리 틱은 세운 채로 흘려보낸 뒤 다시 켠다.
		await process_frame
		_main.set_process(true)
		_main.set_physics_process(true)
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


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	push_error("KILL-QA FAIL: " + message)


func _finish() -> void:
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("instant_kill_vulkan_qa: ok")
		quit(0)
	else:
		print("instant_kill_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
