extends SceneTree

# 반전결(foul_whistle) 발동 연출 실창 Vulkan QA (2026-10-05). 제품 부트(한미량, 1층, 1920x1080 풀블리드)에서 불씨 규칙 HUD 를
# 세우고, 공을 플레이어 골라인 밖에 둔 채 실제 득점 입구(battle_scene_match_event_driver.handle_score_event)로 보스 득점을 낸다.
# 반전결은 100% 로 굴려 발동시키고, 그 뒤로는 제품 루프(process + physics)를 그대로 돌리며 연출 프레임별로 캡처한다.
# 판정(픽셀): 되감기 중 전장이 수묵으로 가라앉는다(채도 하락), 낙관 한가운데가 주홍이다, 재시작 뒤 바닥 색이 돌아온다.
# 캡처는 content_scale DISABLED, godot/.godot/foul_whistle_reversal_qa/ 아래. -View 3840x2160 -Stage 5 로 4K·어두운 층도 본다.

const MainScene := preload("res://scenes/main.tscn")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const OUTPUT := "res://.godot/foul_whistle_reversal_qa/"
const CAPTURE_FRAMES := [2.0, 8.0, 16.0, 26.0, 34.0, 40.0, 56.0, 72.0, 78.0, 86.0, 100.0, 122.0]

var _view := Vector2i(1920, 1080)
var _stage := 1
var _tag := ""
var _main: Node
var _registry: Object
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("FOUL-QA requires a real window")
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
	print("FOUL-QA production boot ready stage=%d" % _stage)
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
	_set_ember_hud_state(5, 7, 4, 4)
	# 반전결 100%: 아이템 경로(전환 플래그 OFF)로 굴림을 100 으로 장착한다. 발동 이후의 흐름은 퍽 경로와 같다.
	PerkConversionFlags.set_enabled(false)
	var mythic: Object = _module("mythic_item_runtime")
	_expect(bool(mythic.equip_item("foul_whistle", _main, _registry, {"negate_chance_pct": 100.0}, false)), "equip foul whistle at 100%")
	_module("battle_scene_effects_update_driver").update_effects(_main, _registry, 0.0)
	var width: float = float(_main.get("playfield_width"))
	# 랠리 한가운데: 공이 플레이어 쪽으로 내려오는 중(패들은 비켜 둔다).
	round_state.begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(width * 0.40, 600.0))
	_main.set("ball_vel", Vector2(2.6, 8.4))
	_main.set("player_pos", Vector2(width * 0.70, float(_main.get("player_pos").y)))
	for _frame in range(12):
		_geometry()
		_main.queue_redraw()
		await process_frame
	var layout: Dictionary = _module("battle_view_layout").build_game_layout(Vector2(_view), width, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(layout.get("render_scale", 1.0))
	# 판정 자리: 소용돌이에서 먼 전장 왼쪽(바닥 색만 보인다)과 낙관 한가운데(화면 가운데, 셰이크 무시).
	var field_probe := Rect2i(Vector2i(offset + Vector2(width * 0.08, 300.0) * scale), Vector2i(Vector2(40.0, 60.0) * scale))
	var seal_probe := Rect2i(Vector2i(offset + Vector2(width * 0.5 - 60.0, 340.0) * scale), Vector2i(Vector2(30.0, 22.0) * scale))
	var rally: Image = await _capture("00_rally")
	var rally_field := _mean(rally, field_probe)
	# 공이 골라인을 넘은 프레임: 제품 득점 입구로 보스 득점을 낸다(실점 파단 → 반전결 굴림 → 라운드 보류).
	_main.set("ball_pos", Vector2(width * 0.42, 762.0))
	_module("battle_scene_match_event_driver").handle_score_event("boss", _main, _registry)
	var whistle: Object = mythic.foul_whistle_state
	_expect(bool(whistle.animation_active), "foul whistle triggered through the production score entry")
	_expect(int(_module("match_score_state").get_snapshot().get("boss_score", -1)) >= 0, "score state readable")
	var started_msec := Time.get_ticks_msec()
	_main.set_process(true)
	_main.set_physics_process(true)
	var field_renderer: Object = mythic.field_effect_renderer
	for index in CAPTURE_FRAMES.size():
		var target: float = CAPTURE_FRAMES[index]
		var waited := 0
		while float(whistle.animation_frame) < target and bool(whistle.animation_active) and waited < 2400:
			await process_frame
			waited += 1
		var snapshot: Dictionary = round_state.get_snapshot()
		var host_status: Dictionary = {}
		if field_renderer != null and field_renderer.has_method("get_foul_whistle_pipeline_status"):
			host_status = field_renderer.get_foul_whistle_pipeline_status().get("host", {})
		print("FOUL-QA f=%.1f t=%.2f active=%s waiting=%s notice=%.2f presenter=%s ball_active=%s host_visible=%s grade=%.2f restore=%.0f seal=%s" % [
			float(whistle.animation_frame),
			float(Time.get_ticks_msec() - started_msec) / 1000.0,
			str(whistle.animation_active),
			str(round_state.is_waiting_for_serve()),
			float(snapshot.get("round_restart_notice_timer", 0.0)),
			str(snapshot.get("round_restart_notice_presenter", "")),
			str(_main.get("ball_active")),
			str(host_status.get("visible", false)),
			float(host_status.get("grade_amount", 0.0)),
			float(host_status.get("grade_restore_radius_px", 0.0)),
			str(host_status.get("seal_drawn", 0)),
		])
		var shot: Image = await _capture("%02d_f%03d" % [index + 1, int(target)])
		if shot == null:
			continue
		var field := _mean(shot, field_probe)
		if is_equal_approx(target, 16.0):
			print("FOUL-QA grade probe rally=%s graded=%s" % [str(rally_field), str(field)])
			# 색상 채도(HSV S)로 본다: 검은 막을 덮기만 한 옛 연출은 S 가 그대로라 여기서 걸린다.
			_expect(rally_field.s > 0.35 and field.s < 0.20, "the field turns to ink wash while rewinding (S %.3f -> %.3f)" % [rally_field.s, field.s])
		elif is_equal_approx(target, 40.0):
			var seal := _mean(shot, seal_probe)
			print("FOUL-QA seal probe=%s" % str(seal))
			_expect(seal.r > 0.50 and seal.r > seal.g + 0.25 and seal.r > seal.b + 0.25, "the vermilion seal is stamped at the center")
		elif is_equal_approx(target, 100.0):
			print("FOUL-QA restore probe=%s" % str(field))
			_expect(absf(field.s - rally_field.s) < 0.06, "color has flooded back after the restart beat (S %.3f vs %.3f)" % [field.s, rally_field.s])
	_main.set_process(false)
	_main.set_physics_process(false)
	await _finish()


func _set_ember_hud_state(player_current: int, player_max: int, boss_current: int, boss_max: int) -> void:
	var run: Object = _module("tower_ascent_run_state")
	if not run.has_started():
		run.begin("foul-qa", {"gold": 300, "muhon": 2})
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
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution for " + label)
	if image != null:
		var prefix := ("%s_" % _tag) if _tag != "" else ""
		var path := ProjectSettings.globalize_path(OUTPUT + "%s%dx%d_s%d_%s.png" % [prefix, _view.x, _view.y, _stage, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("FOUL-QA captured ", path)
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
	push_error("FOUL-QA FAIL: " + message)


func _finish() -> void:
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("foul_whistle_reversal_vulkan_qa: ok")
		quit(0)
	else:
		print("foul_whistle_reversal_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
