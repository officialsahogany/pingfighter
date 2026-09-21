extends SceneTree

# 최종 승리 점수판 뒤 진달래 꽃잎 벽 씰 (사용자 결정 2026-09-20).
#   1. 부트 프리웜 소유자: overlay_nodes.7 → scoreboard_renderer.prewarm_victory_petals (GRT-063).
#   2. 타임라인: 박 열림(0.62s) 전에는 0장, 진입 종료 후 배제 밖 전부 가시.
#   3. 배치: 결정적(두 번 조회 동일)·승자 타원 안 0장·가장자리 4분면 커버·세로 띠 확장.
#   4. 드로우 경로: 승리 → draw_primitive 호출 수 > 0, 패배 → 0, 프리웜 해제 → 0 (반증).
#   5. 소스 계약: 그림자 다음·빛줄기 이전 순서, draw 경로 무할당·무로드·무 draw_set_transform.

const Petals := preload("res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd")
const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const Timeline := preload("res://scripts/hud/victory_azalea_timeline.gd")

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const VIEW_SIZE := Vector2i(760, 750)
const PLAYER_EXCLUSION := Rect2(Vector2(302.5 + 77.5 - 119.0, 700.0 + 50.0 - 76.8 + 12.0 - 95.0), Vector2(238.0, 190.0))

var _failures: Array[String] = []


class VictoryCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var state: Object = ScoreboardState.new()
	var timer := 1.5

	func _draw() -> void:
		state.timer = timer
		renderer.draw(
			self,
			state,
			760.0,
			750.0,
			7,
			ScoreboardState.SCOREBOARD_FADE_IN_DURATION,
			{
				"selected_character_type": "smasher",
				"selected_character_name": "한미량",
				"current_stage": 1,
				"textures": {},
				"player_pos": Vector2(302.5, 700.0),
				"player_paddle_size": Vector2(155.0, 50.0),
				"boss_pos": Vector2(330.0, 25.0),
				"boss_paddle_size": Vector2(100.0, 40.0),
			},
			null
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_prewarm_owner()
	_verify_timeline_and_layout()
	_verify_sway_and_reward_exit()
	_verify_source_contracts()
	await _verify_draw_path()
	if _failures.is_empty():
		var status: Dictionary = Petals.get_asset_status()
		print("scoreboard_victory_azalea_petals_smoke: source=%s cells=%d" % [str(status.get("source", "")), int(status.get("cells", 0))])
		print("scoreboard_victory_azalea_petals_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_prewarm_owner() -> void:
	Petals.release_assets_for_tests()
	var before: Dictionary = Petals.get_asset_status()
	_expect(not bool(before.get("ready", true)), "petal assets start unprepared")
	_expect(Petals.prewarm_assets(), "petal prewarm succeeds (imagegen atlas or procedural bake)")
	var status: Dictionary = Petals.get_asset_status()
	_expect(bool(status.get("ready", false)), "petal assets are ready after prewarm")
	_expect(int(status.get("cells", 0)) == Petals.CELL_COUNT, "petal atlas exposes %d cells" % Petals.CELL_COUNT)
	_expect(str(status.get("source", "")) in ["imagegen", "procedural"], "petal atlas source is imagegen or procedural")
	_expect(Petals.prewarm_assets(), "petal prewarm is idempotent")
	# 부트 프리웜 소유자 (GRT-063): step 7 이 scoreboard_renderer 를 통해 프리웜한다.
	var boot_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	_expect(boot_source.find("_perk_overlay_node_prewarm_step < 8") >= 0, "boot overlay node prewarm advances through step 7")
	_expect(boot_source.find("scoreboard_renderer.prewarm_victory_petals()") >= 0, "boot step 7 prewarms the victory petals through the scoreboard renderer")
	_expect(boot_source.find("\"victory_azalea_petals\"") >= 0, "boot step 7 reports the victory petal label")
	var scoreboard_source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_renderer.gd")
	_expect(scoreboard_source.find("func prewarm_victory_petals() -> bool:") >= 0, "scoreboard renderer forwards the petal prewarm")


func _verify_timeline_and_layout() -> void:
	var renderer: Object = Petals.new()
	var before: Array[Dictionary] = renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, 0.5, PLAYER_EXCLUSION)
	_expect(_count_visible(before) == 0, "no petal is visible before the bak opens (0.5s)")
	var at_open: Array[Dictionary] = renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, Petals.ENTRY_START + 0.05, PLAYER_EXCLUSION)
	var open_visible: int = _count_visible(at_open)
	_expect(open_visible > 0 and open_visible < at_open.size(), "petals stagger in right after the bak opens (visible=%d of %d)" % [open_visible, at_open.size()])
	var settle_time: float = Petals.ENTRY_START + Petals.ENTRY_STAGGER + Petals.ENTRY_DURATION + 0.01
	var settled: Array[Dictionary] = renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, settle_time, PLAYER_EXCLUSION)
	var excluded := 0
	var fully_entered := 0
	var quadrants := [0, 0, 0, 0]
	var top_band := 0
	for petal in settled:
		if bool(petal["excluded"]):
			excluded += 1
			var rest: Vector2 = petal["rest"]
			var center: Vector2 = PLAYER_EXCLUSION.get_center()
			_expect(rest.distance_to(center) < 260.0, "excluded petals sit near the winner spotlight")
			continue
		if float(petal["progress"]) >= 1.0:
			fully_entered += 1
		var rest: Vector2 = petal["rest"]
		var quadrant: int = (1 if rest.x >= 380.0 else 0) + (2 if rest.y >= 375.0 else 0)
		quadrants[quadrant] += 1
		if rest.y < 75.0:
			top_band += 1
	_expect(excluded >= 1, "the winner spotlight excludes at least one petal (excluded=%d)" % excluded)
	_expect(fully_entered == settled.size() - excluded, "every non-excluded petal has fully entered after the stagger window")
	for quadrant in range(4):
		_expect(quadrants[quadrant] >= 4, "quadrant %d keeps at least 4 petals (got %d)" % [quadrant, quadrants[quadrant]])
	_expect(top_band >= 3, "the top band keeps at least 3 petals (got %d)" % top_band)
	# 결정성: 같은 입력 → 같은 배치 (RNG 없음).
	var again: Array[Dictionary] = renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, settle_time, PLAYER_EXCLUSION)
	_expect(again.size() == settled.size(), "layout size is deterministic")
	for index in range(mini(again.size(), settled.size())):
		var a: Vector2 = again[index]["rest"]
		var b: Vector2 = settled[index]["rest"]
		if not a.is_equal_approx(b):
			_failures.append("layout rest position differs across calls at %d" % index)
			break
	# 승자 타원 없음(빈 rect) → 배제 0.
	var no_exclusion: Array[Dictionary] = renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, settle_time, Rect2())
	var none_excluded := true
	for petal in no_exclusion:
		if bool(petal["excluded"]):
			none_excluded = false
	_expect(none_excluded, "an empty exclusion rect excludes nothing")
	# 와이드 세로 띠: band 만큼 위/아래로 배치가 확장된다.
	var banded: Array[Dictionary] = renderer.resolve_layout_for_tests(1334.0, 750.0, 60.0, settle_time, Rect2())
	var min_y := INF
	var max_y := -INF
	for petal in banded:
		var rest: Vector2 = petal["rest"]
		min_y = minf(min_y, rest.y)
		max_y = maxf(max_y, rest.y)
	_expect(min_y < -30.0, "letterbox band extends petals above the field (min_y=%.1f)" % min_y)
	_expect(max_y > 780.0, "letterbox band extends petals below the field (max_y=%.1f)" % max_y)



func _verify_sway_and_reward_exit() -> void:
	var renderer := Petals.new()
	var state := ScoreboardState.new()
	state.start(7, 3, true, "player")
	state.update_scoreboard(3.0)
	var finished := [0]
	_expect(state.start_victory_margin_transform(null, 4, func() -> void: finished[0] += 1), "reward starts from the production scoreboard handoff")
	var first := renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time())
	state.update_victory_margin_transform(0.75)
	var second := renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time())
	_expect(first.size() == 100 and second.size() == 100, "restore original 36 back + 64 front slots")
	_expect(Petals.FRONT_SIZE_RATIO == 0.34 and Petals.BACK_SIZE_RATIO == 0.22, "restore landed petal sizes")
	var moved := 0
	var rotated := 0
	for i in range(first.size()):
		_expect(first[i]["rest"] == second[i]["rest"], "ambient sway preserves the original grid anchor")
		_expect(first[i]["half"] == second[i]["half"], "ambient sway preserves the original petal size")
		_expect(first[i]["visible"] == second[i]["visible"], "ambient sway never toggles winner exclusion")
		if not first[i]["visible"]:
			continue
		var distance: float = (first[i]["center"] as Vector2).distance_to(second[i]["center"])
		if distance > 0.15:
			moved += 1
		if absf(float(first[i]["rotation"]) - float(second[i]["rotation"])) > 0.002:
			rotated += 1
		_expect(distance < 10.0, "holding motion stays gentle")
	_expect(moved >= 70 and rotated >= 70, "most visible petals drift and rotate during reward hold")
	_expect(second == renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time()), "both clocks sample deterministic geometry")
	seed(4291)
	var expected: float = randf()
	seed(4291)
	renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, 1.7, PLAYER_EXCLUSION, 15.0)
	_expect(is_equal_approx(randf(), expected), "sway leaves gameplay RNG untouched")
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_SPACE
	var before_skip: float = state.get_victory_petal_motion_time()
	state.handle_victory_margin_input(press)
	_expect(is_equal_approx(state.get_victory_petal_motion_time(), before_skip), "reward skip does not jump ambient motion")
	state.update_victory_margin_transform(ScoreboardState.VICTORY_MARGIN_TOTAL_DURATION - state.get_victory_margin_elapsed())
	_expect(state.is_victory_petal_exit_active() and finished[0] == 0, "Muhon completion starts exit before replay")
	var start := renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time())
	state.update_victory_margin_transform(0.65)
	var leaving := renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time())
	# 빛에 녹는 퇴장 (사용자 결정 2026-09-21): 제자리에서 달아오르고(glow↑) 부풀며(half↑) 꺼진다(alpha↓). 밀려나지 않는다.
	var melting := 0
	var displaced := 0
	for i in range(start.size()):
		if not start[i]["visible"]:
			continue
		if (leaving[i]["center"] as Vector2).distance_to(start[i]["center"]) > 60.0:
			displaced += 1
		var glow_up: bool = float(leaving[i]["glow"]) > float(start[i]["glow"]) + 0.3
		var swell: bool = (leaving[i]["half"] as Vector2).x > (start[i]["half"] as Vector2).x * 1.05
		var fading: bool = float(leaving[i]["alpha"]) < float(start[i]["alpha"]) - 0.05
		if glow_up and swell and fading:
			melting += 1
	_expect(melting >= 70 and displaced == 0 and finished[0] == 0, "petals melt into light in place (glow up, swell, fade) while replay waits (melting=%d displaced=%d)" % [melting, displaced])
	_expect(float(leaving[0]["exit"]) > 0.3 and is_zero_approx(float(first[0]["exit"])), "exit progress is exposed only during the reward exit")
	state.update_victory_margin_transform(Timeline.EXIT_DURATION - 0.65)
	_expect(_count_visible(renderer.resolve_layout_for_tests(760.0, 750.0, 0.0, state.get_victory_petal_timer(), PLAYER_EXCLUSION, state.get_victory_petal_motion_time())) == 0, "last petals disappear before continuation")
	_expect(finished[0] == 1, "continuation follows petal exit exactly once")
	state.reset()
	_expect(is_zero_approx(state.get_victory_petal_motion_time()), "reset cancels ambient motion")
	state.start(1, 0, false, "player")
	_expect(is_zero_approx(state.get_victory_petal_motion_time()), "new scoreboard starts the ambient clock at zero")
	_expect(_count_visible(renderer.resolve_layout_for_tests(420.0, 560.0, 0.0, 1.7, Rect2(), 4.0)) == 100, "narrow viewport preserves all original slots")


func _verify_source_contracts() -> void:
	var overlay_source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_renderer.gd")
	var shadow_index: int = overlay_source.find("\"scoreboard.overlay.shadow\"")
	var petal_index: int = overlay_source.find("petal_renderer.draw(")
	var petal_label_index: int = overlay_source.find("\"scoreboard.overlay.petals\"")
	var light_index: int = overlay_source.find("\"scoreboard.overlay.light\"")
	var celebration_index: int = overlay_source.find("draw_celebration_back(")
	_expect(shadow_index >= 0 and petal_index > shadow_index, "petals draw after the shadow dim")
	_expect(petal_label_index > petal_index, "petals own one perf label")
	_expect(light_index > petal_label_index, "petals draw before the stage light beams")
	_expect(celebration_index > light_index, "bak and confetti draw after the petals")
	_expect(overlay_source.find("if alpha > 0.001 and player_stage_clear:\n\t\tpetal_renderer.draw(") >= 0, "petals are gated on the player stage clear")
	_expect(overlay_source.find("func prewarm_victory_petals() -> bool:") >= 0, "overlay renderer owns the petal prewarm entry")

	var petal_source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd")
	for signature in ["func draw(", "func _draw_layer(", "func _sample_petal(", "func _draw_petal(", "func _draw_soft_quad(", "func _draw_exit_halo(", "func _draw_exit_motes("]:
		var body: String = SourceContractFunctionBody.extract(petal_source, signature)
		_expect(body != "", "petal draw body %s is readable" % signature)
		for forbidden in ["load_texture", "ResourceLoader", "Image.", "ImageTexture", "get_image(", "draw_set_transform", "PackedVector2Array(", "PackedColorArray(", ".new("]:
			_expect(body.find(forbidden) < 0, "petal %s must not contain %s" % [signature, forbidden])
	_expect(petal_source.find("RandomNumberGenerator") < 0 and petal_source.find("randf") < 0, "petal layout uses no RNG")
	_expect(petal_source.find("draw_primitive(") >= 0, "petal quads use draw_primitive (GRT-066)")
	_expect(petal_source.find("_bake_procedural_atlas") >= 0 and SourceContractFunctionBody.extract(petal_source, "func prewarm_assets(").find("_bake_procedural_atlas()") >= 0, "procedural bake only runs inside prewarm")


class ExitProbeCanvas:
	extends Node2D
	var renderer: Object = Petals.new()
	var timer := 0.0
	func _draw() -> void:
		renderer.draw(self, 760.0, 750.0, 0.0, 1.0, timer, PLAYER_EXCLUSION, 5.0)


# 고퀄 퇴장 겹: 퇴장 중에만 halo/mote 추가 드로우가 생기고, 유지 중에는 0 이다.
func _verify_exit_extra_layers(viewport: SubViewport) -> void:
	var probe := ExitProbeCanvas.new()
	viewport.add_child(probe)
	probe.timer = Timeline.HOLD_TIME - 0.05
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(probe.renderer.last_exit_extra_count) == 0 and int(probe.renderer.last_draw_count) > 40, "holding petals draw no halo or motes")
	probe.timer = Timeline.HOLD_TIME + 0.55
	probe.queue_redraw()
	await process_frame
	await process_frame
	var extras: int = int(probe.renderer.last_exit_extra_count)
	_expect(extras > int(probe.renderer.last_draw_count), "melting petals add halo and mote draws (extras=%d petals=%d)" % [extras, int(probe.renderer.last_draw_count)])
	_expect(extras <= int(probe.renderer.last_draw_count) * (1 + Petals.EXIT_MOTES_PER_PETAL), "exit extras stay within the halo plus mote budget")
	probe.timer = Timeline.END_TIME + 0.01
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(probe.renderer.last_exit_extra_count) == 0 and int(probe.renderer.last_draw_count) == 0, "after END_TIME nothing is drawn")
	probe.free()


func _verify_draw_path() -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := VictoryCanvas.new()
	viewport.add_child(canvas)

	# 승리: 꽃잎이 그려진다.
	canvas.state.start(9, 7, true, "player", 7, true, 9)
	canvas.timer = 1.5
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var petal_renderer: Object = canvas.renderer.petal_renderer
	var victory_count: int = int(petal_renderer.last_draw_count)
	_expect(victory_count >= 40, "final victory draws a petal wall (count=%d)" % victory_count)

	# 보상 대기 중에는 기존 꽃잎이 유지된다.
	canvas.timer = 3.0
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == victory_count, "reward handoff retains original petal count")
	canvas.state.update_scoreboard(0.0)
	_expect(canvas.state.start_victory_margin_transform(null, 2, Callable()), "draw fixture starts the real reward hold")
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var first_center: Vector2 = petal_renderer.get("_sample_center")
	canvas.state.update_victory_margin_transform(0.75)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var second_center: Vector2 = petal_renderer.get("_sample_center")
	_expect(first_center.distance_to(second_center) > 0.2, "production overlay forwards the advancing motion clock while its scoreboard timer is held")
	canvas.state.reset()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == 0, "reset clears stale draw diagnostics")
	canvas.state.start(1, 0, false, "player")
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == 0, "ordinary score does not draw final-victory petals")
	canvas.state.start(9, 7, true, "player", 7, true, 9)

	# 박 열림 전: 0장.
	canvas.timer = 0.5
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == 0, "no petal draws before the bak opens")

	# 패배: 0장 (반증 1).
	canvas.state.start(7, 9, true, "boss", 7, true, 9)
	canvas.timer = 1.5
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == 0, "a lost match draws no petals")

	# 프리웜 해제: 0장, 오류 없음 (반증 2, GRT-003 게이트).
	canvas.state.start(9, 7, true, "player", 7, true, 9)
	Petals.release_assets_for_tests()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == 0, "an unprepared atlas draws nothing instead of loading in draw")
	_expect(Petals.prewarm_assets(), "petal prewarm restores after release")
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(int(petal_renderer.last_draw_count) == victory_count, "re-prewarmed petals draw the same count (%d)" % victory_count)

	canvas.free()
	await _verify_exit_extra_layers(viewport)
	viewport.free()
	await process_frame


func _count_visible(layout: Array[Dictionary]) -> int:
	var count := 0
	for petal in layout:
		if bool(petal["visible"]):
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
