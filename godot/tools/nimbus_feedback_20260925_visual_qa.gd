extends SceneTree

# 사용자 2026-09-25 근두운 7건 실창(Vulkan) 캡처. 실제 main.tscn 전투(한미량, 1층)를 띄워 생산 컨트롤러·결과 적용기·볼 경로
# 처리기·액터/기둥 HUD 렌더러를 그대로 지나간다(자율 진행만 멈춘다).
#   --hud  (2020x1246): 이륙 부유 중 카드 4장 쿨 링 → 비행에서 풀림.
#   기본   (760x750, 전장 1:1): 활주 촘촘 궤적 · 궤적 구름 1개 소비 · 운폭낙하 장막 흩어짐 2회(구멍 픽셀 대조).
#   --card-tooltips (1300x420): 리뷰 P2(2026-09-26) 비행 카드 4장 툴팁을 비한국어 6개 언어로 실제 툴팁 렌더러에 그려
#                   글자가 틀 밖으로 넘치지 않는지 본다(패널 바깥 여백 픽셀 = 배경색 단언).
const Controller := preload("res://scripts/characters/smasher_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const Runtime := preload("res://scripts/characters/smasher_nimbus_skill_runtime.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const OUTPUT := "res://.godot/claude_captures/nimbus_feedback_20260925/"
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Locale := preload("res://scripts/core/language_settings.gd")
const TOOLTIP_BG := Color(0.03, 0.04, 0.05)
const TOOLTIP_VIEW := Vector2i(1300, 420)
const TOOLTIP_CELLS: Array[Vector2] = [Vector2(20.0, 30.0), Vector2(340.0, 30.0), Vector2(660.0, 30.0), Vector2(980.0, 30.0)]


class CardTooltipSheet:
	extends Node2D
	var renderer := Tooltip.new()
	var cards: Dictionary = {}
	var language := ""
	var panel_rects: Array[Rect2] = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(TOOLTIP_VIEW)), TOOLTIP_BG, true)
		panel_rects.clear()
		var hover := {"selected_character_type": "smasher", "scale_factor": 1.0, "view_size": Vector2(TOOLTIP_VIEW), "mouse_pos": Vector2(TOOLTIP_VIEW) * 0.5, "special_gauge": 500.0}
		for index in range(Runtime.CARD_ORDER.size()):
			var data: Dictionary = cards.skill_data[Runtime.CARD_ORDER[index]]
			var metrics: Dictionary = renderer._build_tooltip_metrics(hover, data)
			var size := Vector2(float(metrics.tooltip_width), float(metrics.tooltip_height))
			var natural: Vector2 = renderer._get_tooltip_position(hover, size.x, size.y, 1.0)
			var cell: Vector2 = TOOLTIP_CELLS[index]
			panel_rects.append(Rect2(cell, size))
			draw_set_transform(cell - natural)
			renderer._draw_tooltip(self, hover, data)
			draw_set_transform(Vector2.ZERO)
		draw_string(ThemeDB.fallback_font, Vector2(8.0, 18.0), language, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.9, 0.8))

class Reader:
	extends RefCounted
	var snapshot: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return snapshot

var battle: Node
var registry: Object
var state: Object
var runtime: Object
var deps: Dictionary
var reader := Reader.new()
var controller := Controller.new()
var applier := ResultApplier.new()
var frame := 0
var hud_route := false
var controls := {"ball_active": true, "paddle_width": 155.0, "paddle_height": 50.0,
	"play_left": 0.0, "play_right": 760.0, "paddle_max_speed": 6.0,
	"paddle_max_speed_multiplier": 1.0, "paddle_accel": 0.5, "paddle_decel": 0.3, "paddle_turn_decel": 1.0}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	hud_route = "--hud" in OS.get_cmdline_user_args()
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("needs a real Vulkan window")
		return
	if "--card-tooltips" in OS.get_cmdline_user_args():
		await _run_card_tooltips()
		return
	if not hud_route:
		get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_root().content_scale_size = Vector2i.ZERO
		get_root().size = Vector2i(760, 750)
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_boot_warmup_finished") and battle._is_boot_warmup_finished() and battle._is_battle_initialized() and battle._is_mobile_touch_scene_ready():
			break
		await process_frame
	if battle == null or not battle._is_boot_warmup_finished():
		_fail("production boot did not finish")
		return
	battle.set_process(false)
	battle.set_physics_process(false)
	registry = battle.get("gameplay_modules")
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	state = registry.get_instance("smasher_nimbus_ride_state")
	runtime = registry.get_instance("smasher_nimbus_skill_runtime")
	var config: Object = registry.get_instance("smasher_skill_config")
	config.equipped_skills = ["nimbus_ride", "plasma", "warp_gate", "cleanse", "void_phantom"]
	state.reset_round()
	deps = DepsBuilder.new().build_deps(registry, "smasher")
	deps["input_reader"] = reader
	deps["dash_input_reader"] = reader
	deps["paddle_bounce_controller"] = registry.get_instance("paddle_bounce_controller")
	deps["paddle_bounce_state"] = registry.get_instance("paddle_bounce_state")
	deps["ball_physics"] = registry.get_instance("ball_physics")
	battle.set("player_pos", Vector2(60.0, 700.0))
	battle.set("player_paddle_width", 155.0)
	battle.set("player_paddle_height", 50.0)
	battle.set("player_paddle_size", Vector2(155.0, 50.0))
	battle.set("special_gauge", 500.0)
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(600.0, 160.0))
	battle.set("ball_vel", Vector2.ZERO)
	if not hud_route:
		# 부팅이 창을 기본 크기로 되돌린다 → 1:1 전장(게임 좌표 = 캡처 픽셀)을 부팅 뒤에 다시 건다(캡처가 크기를 단언).
		get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_root().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		get_root().content_scale_size = Vector2i.ZERO
		get_root().size = Vector2i(760, 750)
	var field_width: float = PlayfieldWidthPolicy.get_width(battle)
	controls["width"] = field_width
	controls["play_right"] = field_width
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if hud_route:
		await _run_hud()
	else:
		await _run_field()


# 이륙 부유(LAUNCH) 동안 카드 4장이 남은 이륙만큼 링을 돌리고 준비되지 않는다 → 비행(FLY)에서 링이 사라지고 준비된다.
func _run_hud() -> void:
	await _double_tap()
	for index in range(22):
		await _tick()
	var ratios: Dictionary = runtime.get_hud_cooldown_ratios(Time.get_ticks_msec())
	var ready: Dictionary = runtime.get_hud_ready_overrides(Time.get_ticks_msec(), float(battle.get("special_gauge")), true)
	var showing: bool = runtime.is_hud_showing_cards(Time.get_ticks_msec())
	var ringing: bool = showing and int(state.state) == 1
	for card in Runtime.CARD_ORDER:
		ringing = ringing and float(ratios[card]) > 0.2 and not bool(ready[card])
	print("NIMBUS-QA launch showing=%s phase=%s ratios=%s ready=%s" % [showing, state.state, ratios, ready])
	if not ringing:
		_fail("launch float must show four ringing, unready cards")
		return
	await _capture("01_launch_card_rings")
	for index in range(40):
		await _tick()
	ratios = runtime.get_hud_cooldown_ratios(Time.get_ticks_msec())
	var cleared: bool = int(state.state) == 2
	for card in Runtime.CARD_ORDER:
		cleared = cleared and float(ratios[card]) == 0.0
	print("NIMBUS-QA fly phase=%s ratios=%s" % [state.state, ratios])
	if not cleared:
		_fail("flight must clear the launch rings")
		return
	await _capture("02_fly_cards_ready")
	_finish("hud", 2)


func _run_field() -> void:
	await _double_tap()
	for index in range(50):
		await _tick({"up_pressed": index < 20})
	if state.state != 2:
		_fail("flight did not start")
		return
	# 근두운활주: 왼쪽에서 D D → 촘촘한 궤적.
	await _tick({"right_pressed": true, "direction": 1.0})
	await _tick()
	await create_timer(0.1).timeout
	await _tick({"right_pressed": true, "direction": 1.0})
	for index in range(10):
		await _tick()
	var glide_samples: int = state.afterimage.get_sample_count()
	# 촘촘한 궤적 = 지나온 거리 36px 마다 한 개(평소 120ms 간격이면 이 활주에 1~2개).
	var expected_min: int = int((float(battle.get("player_pos").x) - 60.0) / 36.0) - 1
	print("NIMBUS-QA glide x=%s speed=%.2f samples=%d expected_min=%d" % [battle.get("player_pos").x, state._glide_speed, glide_samples, expected_min])
	if glide_samples < maxi(6, expected_min):
		_fail("glide must leave a dense cloud trail (samples=%d)" % glide_samples)
		return
	await _capture("03_glide_dense_trail")
	for index in range(40):
		await _tick()
	# 평소 비행 궤적: 왼쪽으로 움직여 구름을 깔고 하나만 맞힌다.
	for index in range(40):
		await _tick({"left_pressed": true, "direction": -1.0})
	var entries: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
	if entries.size() < 3:
		_fail("flight trail too short for the single-hit capture (%d)" % entries.size())
		return
	var before_count: int = entries.size()
	# 본체 패들이 먼저 판정을 가져가지 않도록 캐릭터에서 가장 먼 궤적 구름을 맞힌다.
	var player_center_x: float = float(battle.get("player_pos").x) + 77.5
	var target: Rect2 = entries[0]["rect"]
	for entry in entries:
		if absf(Rect2(entry["rect"]).get_center().x - player_center_x) > absf(target.get_center().x - player_center_x):
			target = entry["rect"]
	# 궤적은 캐릭터 바로 뒤라 본체 패들이 먼저 판정을 가져갈 수 있다(검출기 계약: 본체 우선). 이 캡처만 본체 가드를 끄고
	# 같은 검출기 → 볼 경로로 궤적 구름 하나를 맞힌다.
	print("NIMBUS-QA trail target=%s player=%s entries=%s" % [target, battle.get("player_pos"), entries.size()])
	var trail_hit := _hit_ball(Vector2(target.get_center().x, target.position.y + 4.0), false)
	var after_count: int = state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).size()
	print("NIMBUS-QA trail hit source=%s samples=%d->%d" % [trail_hit, before_count, after_count])
	if trail_hit != "nimbus_ride" or after_count != before_count - 1:
		_fail("only the struck trail cloud may scatter")
		return
	await _capture("04_trail_single_hit")
	# 운폭낙하: 비행 중 S S → 장막. 완전히 퍼진 뒤 두 곳을 맞힌다.
	await _double_tap()
	var landed: int = state._wave_spawn_msec
	var player: Vector2 = battle.get("player_pos")
	var center_x: float = state._wave_center_x
	state.finalize_position(landed + 600, player)
	await _capture("05_wave_full")
	# 구멍 ROI(맞힌 곳) 와 대조 ROI(안 맞힌 곳): 흩어진 뒤 구멍만 어두워지고 대조 구역 구름은 남아야 한다.
	# 게임 좌표 → 캡처 픽셀은 전투가 그릴 때 쓰는 레이아웃(game_offset + 게임 × render_scale)으로 환산한다(넓은 전장·모바일 배치).
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(get_root().size), PlayfieldWidthPolicy.get_width(battle), 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(layout.get("render_scale", 1.0))
	var roi := Rect2(offset + Vector2(center_x + 138.0, 702.0) * scale, Vector2(24.0, 36.0) * scale)
	var control_roi := Rect2(offset + Vector2(center_x + 238.0, 702.0) * scale, Vector2(24.0, 36.0) * scale)
	print("NIMBUS-QA layout offset=%s scale=%.4f center_x=%.1f roi=%s control=%s" % [offset, scale, center_x, roi, control_roi])
	var before_img := await _capture_image()
	var first := _hit_ball(Vector2(center_x + 150.0, 722.0))
	state.finalize_position(landed + 680, player)
	await _capture("06_wave_scatter_first_hit")
	# 흩어짐(420ms)이 막 끝난 시점. 장막 자체의 페이드(마지막 0.9초)가 거의 없을 때 잰다.
	state.finalize_position(landed + 1030, player)
	var hole_img := await _capture_image()
	var second := _hit_ball(Vector2(center_x - 170.0, 722.0))
	state.finalize_position(landed + 1180, player)
	await _capture("07_wave_second_hit_elsewhere")
	var lit_before := _count_bright(before_img, roi)
	var lit_hole := _count_bright(hole_img, roi)
	var control_before := _count_bright(before_img, control_roi)
	var control_after := _count_bright(hole_img, control_roi)
	print("NIMBUS-QA wave hits=%s/%s consumed=%d available=%s hole=%d->%d control=%d->%d" % [first, second, state.get_wave_consumed_count(), state._wave_hit_available, lit_before, lit_hole, control_before, control_after])
	# 구멍: 거의 다 사라진다(≤ 1/4). 대조: 안 맞은 곳 구름은 남는다(≥ 1/2, 구멍보다 밝다). 맞기 전 두 곳 다 구름이 있어야 한다(공허 방지).
	if first != "nimbus_wave" or second != "nimbus_wave" or not state._wave_hit_available or lit_before < 20 or control_before < 20 \
			or lit_hole * 4 > lit_before or control_after * 2 < control_before or control_after <= lit_hole:
		_fail("wave must keep returning and leave a visible hole only where it was struck")
		return
	_finish("field", 5)


# 비한국어 6개 언어 × 카드 4장 툴팁. 패널 사각 바로 바깥 띠(4px)가 배경색 그대로여야 한다(글자·행이 틀을 넘지 않음).
func _run_card_tooltips() -> void:
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = TOOLTIP_VIEW
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var sheet := CardTooltipSheet.new()
	get_root().add_child(sheet)
	var captures := 0
	for language in ["en", "zh", "ja", "es", "pt-BR", "ru"]:
		Locale.set_test_locale_override(language)
		sheet.language = language
		sheet.cards = Runtime.new().build_hud_snapshot({"equipped_skills": ["nimbus_ride"], "max_slots": 5})
		sheet.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_root().get_texture().get_image()
		if image == null or image.get_size() != TOOLTIP_VIEW or image.save_png(OUTPUT + "08_card_tooltips_%s.png" % language) != OK:
			_fail("tooltip capture failed for %s" % language)
			return
		var overflow := 0
		for rect in sheet.panel_rects:
			overflow += _count_outside_band(image, rect)
		print("NIMBUS-QA card tooltips %s panels=%s overflow_px=%d" % [language, sheet.panel_rects, overflow])
		if sheet.panel_rects.size() != 4 or overflow > 0:
			_fail("card tooltip content spills outside its panel in %s (%d px)" % [language, overflow])
			return
		captures += 1
	Locale.set_test_locale_override("")
	sheet.queue_free()
	print("nimbus_feedback_20260925_visual_qa: ok route=card_tooltips captures=%d" % captures)
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


# 패널 바깥 4px 띠에서 배경과 확연히 다른(글자) 픽셀 수. 모서리 둥근 테두리 안티앨리어싱은 띠 안쪽 1px 를 비워 피한다.
func _count_outside_band(image: Image, rect: Rect2) -> int:
	var count := 0
	var outer := rect.grow(5.0)
	var inner := rect.grow(1.0)
	for y in range(maxi(0, int(outer.position.y)), mini(image.get_height(), int(outer.end.y))):
		for x in range(maxi(0, int(outer.position.x)), mini(image.get_width(), int(outer.end.x))):
			if inner.has_point(Vector2(x, y)):
				continue
			var color := image.get_pixel(x, y)
			if absf(color.r - TOOLTIP_BG.r) + absf(color.g - TOOLTIP_BG.g) + absf(color.b - TOOLTIP_BG.b) > 0.25:
				count += 1
	return count


func _hit_ball(ball: Vector2, player_guard: bool = true) -> String:
	var context: Dictionary = {"selected_character_type": "smasher", "player_pos": battle.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0),
		"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "ball_size": 28.0, "player_guard_available": player_guard}
	context = BallUpdate.new()._build_frame_context(context, deps)
	var hit: Dictionary = Detector.new().check_paddles(ball, Vector2(0.0, 12.0), 28.0, context)
	var source := str(hit.get("warp_gate_afterimage_source", hit.get("event", "none")))
	if hit.is_empty():
		return "none"
	hit["is_player"] = true
	var scene := {"ball_pos": ball, "ball_vel": Vector2(0.0, 12.0), "special_gauge": float(battle.get("special_gauge")), "ball_impact_boost": 1.0}
	Processor.new()._process_paddle(hit, scene, context, deps, {})
	# 공은 치운다(구멍 ROI 픽셀을 공이 덮지 않게). 반사 자체는 볼 경로 결과로 이미 확인했다.
	battle.set("ball_pos", Vector2(600.0, 160.0))
	battle.set("ball_vel", Vector2.ZERO)
	return source if Vector2(scene["ball_vel"]).y < 0.0 else "no_reflect"


func _count_bright(image: Image, roi: Rect2) -> int:
	var count := 0
	for y in range(int(roi.position.y), int(roi.end.y)):
		for x in range(int(roi.position.x), int(roi.end.x)):
			var color := image.get_pixel(x, y)
			if color.r > 0.8 and color.g > 0.85 and color.b > 0.9:
				count += 1
	return count


func _tick(input: Dictionary = {}) -> void:
	reader.snapshot = input
	controls["special_gauge"] = battle.get("special_gauge")
	var result: Dictionary = controller.update(1.0 / 60.0, frame, battle.get("player_pos"), float(battle.get("player_speed")), controls, deps)
	frame += 1
	applier.apply_player_result(battle, registry, result)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame


func _double_tap() -> void:
	await _tick({"down_pressed": true})
	await _tick()
	await create_timer(0.1).timeout
	await _tick({"down_pressed": true})


func _capture_image() -> Image:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	return get_root().get_texture().get_image()


func _capture(label: String) -> Image:
	var capture := await _capture_image()
	if capture == null or (not hud_route and capture.get_size() != Vector2i(760, 750)) or capture.save_png(OUTPUT + label + ".png") != OK:
		_fail("capture size/save failed: %s size=%s" % [label, capture.get_size() if capture != null else Vector2i.ZERO])
		return null
	print("NIMBUS-QA capture %s size=%s pos=%s phase=%s samples=%d" % [label, capture.get_size(), battle.get("player_pos"), state.state, state.afterimage.get_sample_count()])
	return capture


func _finish(route: String, captures: int) -> void:
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	runtime = null
	battle = null
	print("nimbus_feedback_20260925_visual_qa: ok route=%s captures=%d" % [route, captures])
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _fail(message: String) -> void:
	push_error("NIMBUS-QA " + message)
	quit(1)
