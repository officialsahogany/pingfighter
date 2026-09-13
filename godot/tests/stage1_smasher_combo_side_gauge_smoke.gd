extends SceneTree

# 한미량 콤보 게이지의 필러 → 캐릭터 옆 세로 바 이전 씰.
# (1) 상태 → actor 컨텍스트 평면 키 기록(가시/비가시·유예·색),
# (2) 세로 바 가시 판정(스매셔 전용·플래그 기반),
# (3) 세로 바가 대시 게이지와 같은 1차 슬롯에 앉고, 둘 다 보일 때 대시
#     게이지가 한 칸 왼쪽으로 비켜서 겹치지 않는다(바이퍼 페어링과 대칭),
# (4) 필러 UI 렌더러는 더 이상 콤보 게이지를 그리지 않는다(소스 씰).

const SmasherComboState := preload("res://scripts/characters/smasher_combo_state.gd")
const Stage1SmasherComboSideGaugeRenderer := preload("res://scripts/stages/stage1/stage1_smasher_combo_side_gauge_renderer.gd")
const Stage1DashSideGaugeRenderer := preload("res://scripts/stages/stage1/stage1_dash_side_gauge_renderer.gd")
const PILLAR_UI_RENDERER_PATH := "res://scripts/hud/stage1_pillar_ui_renderer.gd"
const PLAYER_ACTOR_RENDERER_PATH := "res://scripts/stages/stage1/stage1_player_actor_renderer.gd"
const BASE_PADDLE_WIDTH := 155.0

var _failures: Array[String] = []
var _probe: DrawProbe = null


# 즉시모드 draw 는 _draw 안에서만 합법이다.
class DrawProbe:
	extends Node2D

	var pending: Array = []
	var executed: int = 0

	func _draw() -> void:
		for request in pending:
			(request as Callable).call(self)
			executed += 1
		pending.clear()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_context_writer_hidden_when_idle()
	_verify_context_writer_live_combo()
	_verify_context_writer_grace()
	_verify_visibility_is_smasher_only()
	_verify_anchor_shares_primary_slot_and_pairs_with_dash()
	_verify_bar_lifted_above_dash_gauge()
	_verify_pillar_no_longer_draws_combo()
	await _verify_draw_paths_do_not_crash()

	if _failures.is_empty():
		print("stage1_smasher_combo_side_gauge_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_context_writer_hidden_when_idle() -> void:
	var state: Object = SmasherComboState.new()
	var target: Dictionary = {"smasher_combo_display_count": 99}
	state.write_side_gauge_draw_context(target)
	_expect(
		not bool(target.get("smasher_combo_side_gauge_visible", true)),
		"idle combo state (count 0, gauge 0) must write visible=false"
	)
	_expect(
		int(target.get("smasher_combo_display_count", 0)) == 99,
		"hidden writer must not touch the payload keys (early return keeps prior value)"
	)


func _verify_context_writer_live_combo() -> void:
	var state: Object = SmasherComboState.new()
	for _i in range(3):
		state.register_hit(Vector2.ZERO)
	# 게이지 잔량이 목표(3/6)로 붙도록 타이머를 충분히 돌린다.
	for _i in range(120):
		state.update_timers(1.0)
	var target: Dictionary = {}
	state.write_side_gauge_draw_context(target)
	_expect(bool(target.get("smasher_combo_side_gauge_visible", false)), "3-hit combo must be visible")
	_expect(int(target.get("smasher_combo_display_count", 0)) == 3, "display count should be 3, got %s" % [str(target.get("smasher_combo_display_count"))])
	_expect(not bool(target.get("smasher_combo_in_grace", true)), "live combo must not be in grace")
	_expect(is_equal_approx(float(target.get("smasher_combo_grace_ratio", 0.0)), 1.0), "live combo grace ratio should be 1.0")
	_expect(is_equal_approx(float(target.get("smasher_combo_gauge_progress", 0.0)), 0.5), "gauge progress should settle at 3/6 = 0.5, got %s" % [str(target.get("smasher_combo_gauge_progress"))])
	_expect(int(target.get("smasher_combo_gauge_max_count", 0)) == 6, "gauge max count should be 6")
	_expect(target.get("smasher_combo_color", null) is Color, "combo color must be a Color")
	_expect(target.get("smasher_combo_glow_color", null) is Color, "combo glow color must be a Color")
	_expect(
		target.get("smasher_combo_color", Color.WHITE) == state.get_combo_color(3),
		"combo color must match state.get_combo_color(display_count)"
	)


func _verify_context_writer_grace() -> void:
	var state: Object = SmasherComboState.new()
	for _i in range(4):
		state.register_hit(Vector2.ZERO)
	state.start_dash_combo_grace()
	# 유예 타이머 절반 소진.
	for _i in range(20):
		state.update_timers(1.0)
	var target: Dictionary = {}
	state.write_side_gauge_draw_context(target)
	_expect(bool(target.get("smasher_combo_side_gauge_visible", false)), "dash grace combo must stay visible")
	_expect(bool(target.get("smasher_combo_in_grace", false)), "dash grace must set in_grace=true")
	_expect(int(target.get("smasher_combo_display_count", 0)) == 4, "grace display count should carry the pre-dash combo (4)")
	var ratio: float = float(target.get("smasher_combo_grace_ratio", -1.0))
	_expect(ratio > 0.0 and ratio < 1.0, "grace ratio mid-timer should be strictly between 0 and 1, got %.3f" % ratio)
	# 유예 만료 후 게이지가 빠질 때까지 돌리면 결국 숨는다.
	for _i in range(400):
		state.update_timers(1.0)
	state.write_side_gauge_draw_context(target)
	_expect(
		not bool(target.get("smasher_combo_side_gauge_visible", true)),
		"after grace expiry and gauge drain the bar must hide again"
	)


func _verify_visibility_is_smasher_only() -> void:
	_expect(
		Stage1SmasherComboSideGaugeRenderer.is_gauge_visible({"selected_character_type": "smasher", "smasher_combo_side_gauge_visible": true}),
		"smasher with the visible flag should show the combo side bar"
	)
	_expect(
		not Stage1SmasherComboSideGaugeRenderer.is_gauge_visible({"selected_character_type": "smasher", "smasher_combo_side_gauge_visible": false}),
		"smasher without the visible flag must hide the combo side bar"
	)
	_expect(
		not Stage1SmasherComboSideGaugeRenderer.is_gauge_visible({"selected_character_type": "smasher"}),
		"missing flag must default to hidden"
	)
	for other in ["viper", "soldier", "optimus", "blacksmith"]:
		_expect(
			not Stage1SmasherComboSideGaugeRenderer.is_gauge_visible({"selected_character_type": other, "smasher_combo_side_gauge_visible": true}),
			"%s must never show the smasher combo side bar even with the flag" % other
		)


func _geo(scale: float, char_type: String, extra: Dictionary = {}) -> Dictionary:
	var context: Dictionary = {
		"selected_character_type": char_type,
		"player_paddle_scale": scale,
	}
	for key in extra:
		context[key] = extra[key]
	return {
		"context": context,
		"player_pos": Vector2(300.0, 700.0),
		"paddle_size": Vector2(BASE_PADDLE_WIDTH * scale, 50.0),
		"shake": Vector2.ZERO,
	}


func _verify_anchor_shares_primary_slot_and_pairs_with_dash() -> void:
	var combo_renderer: Object = Stage1SmasherComboSideGaugeRenderer.new()
	var dash_renderer: Object = Stage1DashSideGaugeRenderer.new()
	var combo_width: float = float(Stage1SmasherComboSideGaugeRenderer.BAR_WIDTH)
	var dash_width: float = float(Stage1DashSideGaugeRenderer.BAR_WIDTH)
	var shift: float = float(Stage1DashSideGaugeRenderer.SMASHER_COMBO_PAIR_SHIFT)
	for scale in [0.5, 1.0, 2.0]:
		var paired: Dictionary = _geo(scale, "smasher", {"smasher_combo_side_gauge_visible": true})
		var combo_x: float = combo_renderer.get_bar_anchor_x(paired.context, paired.player_pos, paired.paddle_size, paired.shake)
		var primary_x: float = dash_renderer.get_primary_bar_anchor_x(paired.context, paired.player_pos, paired.paddle_size, paired.shake)
		var dash_x: float = dash_renderer.get_bar_anchor_x(paired.context, paired.player_pos, paired.paddle_size, paired.shake)
		_expect(
			is_equal_approx(combo_x, primary_x),
			"combo side bar must sit on the shared primary slot at scale %.2f (combo %.2f vs primary %.2f)" % [scale, combo_x, primary_x]
		)
		_expect(
			is_equal_approx(dash_x, primary_x + shift),
			"dash gauge must slide one pair-shift left when the combo bar is visible at scale %.2f (dash %.2f vs primary %.2f shift %.1f)" % [scale, dash_x, primary_x, shift]
		)
		_expect(
			dash_x + dash_width <= combo_x,
			"dash gauge and combo bar must not overlap when paired at scale %.2f (dash_right %.2f vs combo_left %.2f)" % [scale, dash_x + dash_width, combo_x]
		)
		_expect(
			combo_x - (dash_x + dash_width) < combo_width,
			"paired gap should stay tight (< one combo bar width) at scale %.2f" % scale
		)
	# 콤보 바가 숨으면 대시 게이지는 1차 슬롯으로 돌아온다.
	var solo: Dictionary = _geo(1.0, "smasher", {"smasher_combo_side_gauge_visible": false})
	_expect(
		is_equal_approx(
			dash_renderer.get_bar_anchor_x(solo.context, solo.player_pos, solo.paddle_size, solo.shake),
			dash_renderer.get_primary_bar_anchor_x(solo.context, solo.player_pos, solo.paddle_size, solo.shake)
		),
		"dash gauge must return to the primary slot when the combo bar is hidden"
	)
	# 바이퍼 페어링은 그대로: 콤보 플래그가 새어 들어와도 바이퍼 시프트(-6)만 적용.
	var viper: Dictionary = _geo(1.0, "viper", {"viper_jetpack_hold_ratio": 0.5, "smasher_combo_side_gauge_visible": true})
	_expect(
		is_equal_approx(
			dash_renderer.get_bar_anchor_x(viper.context, viper.player_pos, viper.paddle_size, viper.shake),
			dash_renderer.get_primary_bar_anchor_x(viper.context, viper.player_pos, viper.paddle_size, viper.shake) + float(Stage1DashSideGaugeRenderer.VIPER_JETPACK_PAIR_SHIFT)
		),
		"viper pairing must keep its own shift and ignore the smasher combo flag"
	)


# 콤보 바는 패들 중심 세로 정렬보다 BAR_BODY_LIFT * 패들 배율만큼 위에 앉는다(몸통
# 높이). 한미량의 대시 충전 게이지도 같은 높이(top y 일치); 다른 캐릭터의 대시
# 게이지는 패들 중심 정렬 그대로. 셰이크 y 는 그대로 더해진다.
func _verify_bar_lifted_above_dash_gauge() -> void:
	var lift: float = float(Stage1SmasherComboSideGaugeRenderer.BAR_BODY_LIFT)
	var bar_h: float = float(Stage1SmasherComboSideGaugeRenderer.BAR_HEIGHT)
	var dash_renderer: Object = Stage1DashSideGaugeRenderer.new()
	_expect(lift >= 30.0, "combo bar lift must be a real lift (>= 30px at scale 1), got %.1f" % lift)
	_expect(
		is_equal_approx(lift, float(Stage1DashSideGaugeRenderer.SMASHER_SIDE_BAR_LIFT)),
		"combo bar lift and dash gauge smasher lift must be one constant"
	)
	for scale in [0.5, 1.0, 2.0]:
		var geo: Dictionary = _geo(scale, "smasher", {"smasher_combo_side_gauge_visible": true})
		var centered_top: float = geo.player_pos.y + geo.paddle_size.y * 0.5 - bar_h * 0.5
		var combo_top: float = Stage1SmasherComboSideGaugeRenderer.get_bar_top_y(geo.context, geo.player_pos, geo.paddle_size, geo.shake)
		var dash_top: float = dash_renderer.get_bar_top_y(geo.context, geo.player_pos, geo.paddle_size, geo.shake)
		_expect(
			is_equal_approx(centered_top - combo_top, lift * scale),
			"combo bar top must sit lift*scale above the paddle-centered slot at scale %.2f (centered %.2f combo %.2f)" % [scale, centered_top, combo_top]
		)
		_expect(
			is_equal_approx(dash_top, combo_top),
			"smasher dash gauge top must match the combo bar top at scale %.2f (dash %.2f combo %.2f)" % [scale, dash_top, combo_top]
		)
		var viper: Dictionary = _geo(scale, "viper")
		var viper_dash_top: float = dash_renderer.get_bar_top_y(viper.context, viper.player_pos, viper.paddle_size, viper.shake)
		_expect(
			is_equal_approx(viper_dash_top, centered_top),
			"non-smasher dash gauge must keep the paddle-centered slot at scale %.2f (got %.2f expected %.2f)" % [scale, viper_dash_top, centered_top]
		)
	var geo1: Dictionary = _geo(1.0, "smasher", {"smasher_combo_side_gauge_visible": true})
	var no_shake: float = Stage1SmasherComboSideGaugeRenderer.get_bar_top_y(geo1.context, geo1.player_pos, geo1.paddle_size, Vector2.ZERO)
	var shaken: float = Stage1SmasherComboSideGaugeRenderer.get_bar_top_y(geo1.context, geo1.player_pos, geo1.paddle_size, Vector2(0.0, -7.0))
	_expect(is_equal_approx(shaken, no_shake - 7.0), "shake y must be added to the combo bar top")


func _verify_pillar_no_longer_draws_combo() -> void:
	var pillar_source: String = FileAccess.get_file_as_string(PILLAR_UI_RENDERER_PATH)
	_expect(pillar_source != "", "pillar UI renderer source must load")
	_expect(
		not pillar_source.contains("build_combo_rect(") and not pillar_source.contains("\"draw_hud\""),
		"stage1_pillar_ui_renderer.gd must no longer dispatch the pillar combo gauge"
	)
	var actor_source: String = FileAccess.get_file_as_string(PLAYER_ACTOR_RENDERER_PATH)
	_expect(actor_source != "", "player actor renderer source must load")
	var draw_calls: int = actor_source.count("smasher_combo_side_gauge_renderer.draw(")
	_expect(
		draw_calls == 2,
		"player actor renderer must draw the combo side bar on both the normal and hologram-flicker paths (found %d)" % draw_calls
	)


func _verify_draw_paths_do_not_crash() -> void:
	_probe = DrawProbe.new()
	get_root().add_child(_probe)
	var renderer: Object = Stage1SmasherComboSideGaugeRenderer.new()
	var state: Object = SmasherComboState.new()
	for _i in range(6):
		state.register_hit(Vector2.ZERO)
	for _i in range(60):
		state.update_timers(1.0)
	var full_context: Dictionary = {"selected_character_type": "smasher", "player_paddle_scale": 1.0}
	state.write_side_gauge_draw_context(full_context)
	var grace_context: Dictionary = {"selected_character_type": "smasher", "player_paddle_scale": 1.0}
	state.start_dash_combo_grace()
	state.update_timers(1.0)
	state.write_side_gauge_draw_context(grace_context)
	_probe.pending.append(func(canvas: CanvasItem) -> void:
		# 만충(6/6) 경로: 채움·눈금·맥동·숫자 라벨 전부.
		renderer.draw(canvas, full_context, Vector2(300.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
		# 유예 경로 + 셰이크.
		renderer.draw(canvas, grace_context, Vector2(300.0, 700.0), Vector2(155.0, 50.0), Vector2(3.0, -2.0))
		# 플래그 없음 = 조기 반환.
		renderer.draw(canvas, {"selected_character_type": "smasher"}, Vector2(300.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	)
	_probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(_probe.executed == 1, "draw probe must have executed the combo side bar draw request once (got %d)" % _probe.executed)
	# null 캔버스는 드로우 없이 조기 반환.
	renderer.draw(null, full_context, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	_probe.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
