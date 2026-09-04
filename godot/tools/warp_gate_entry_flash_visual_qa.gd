extends SceneTree

# 피드백22-18 / 배치 CE — 건곤환문 차원문 번쩍 실창 Vulkan 픽셀 QA.
#
# 판정: 통과한 쪽 벽문만 밝아진다.
#
# 짝 비교로 재야 한다. 상시 파티클은 방출을 켠 뒤 수명만큼 채워지므로,
# 슬롯 구성이 다른 두 장을 비교하면 섬광과 무관한 밝기 표류가 섞인다.
# 그래서 섬광 슬롯을 **켠 채로 두고 엔벨로프만** 0 / 정점 / 감쇠로 바꾼다.
#   A 왼쪽 슬롯, 엔벨로프 0      (통과 전 기준선)
#   B 왼쪽 슬롯, 정점 55ms
#   C 왼쪽 슬롯, 감쇠 200ms
#   D 오른쪽 슬롯, 엔벨로프 0    (거울 기준선)
#   E 오른쪽 슬롯, 정점 55ms
# 좌/우 벽 띠 휘도를 같은 짝의 기준선 대비로 본다. 통과하지 않은 쪽이 같이
# 밝아지면 "양쪽 다 번쩍" 오답이므로 RED 다.

const WarpGatePresentation := preload("res://scripts/characters/smasher_warp_gate_presentation.gd")
const Stage1PillarBackground := preload("res://scripts/stages/stage1/stage1_pillar_background.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(760.0, 750.0)
const DOOR_Y := 392.0
const PEAK_ELAPSED_SEC := 0.055
const DECAY_ELAPSED_SEC := 0.200
const FLASH_RENDER_AGE_MSEC := 120
# 엔벨로프 총 길이(355ms)를 넘긴 값 — 섬광이 완전히 꺼진 기준선.
const OFF_ELAPSED_SEC := 0.900
const SETTLE_FRAMES := 72
# 벽 띠 표본 폭(게임 좌표). 문 지름보다 넉넉히 잡아 겹 전체를 담는다.
const WALL_SAMPLE_WIDTH := 190.0
const CROSSED_DOOR_MIN_GAIN := 1.25
const OPPOSITE_DOOR_MAX_GAIN := 1.06

class CaptureCanvas:
	extends Node2D

	var render_scale := 1.0
	var game_offset := Vector2.ZERO
	var presentation: Object = null
	var stage_background: Object = null
	var painted_background_texture: Texture2D = null
	var flash_side := -1
	var flash_spawn_msec := 4242
	var flash_elapsed_sec := OFF_ELAPSED_SEC

	func configure_flash(side: int, spawn_msec: int) -> void:
		flash_side = -1 if side < 0 else 1
		flash_spawn_msec = spawn_msec

	func _draw() -> void:
		var viewport_size: Vector2 = get_viewport_rect().size
		var rendered_game_size := GAME_SIZE * render_scale
		if painted_background_texture != null:
			draw_texture_rect(
				painted_background_texture,
				Rect2(Vector2.ZERO, viewport_size),
				false
			)
		else:
			draw_rect(Rect2(Vector2.ZERO, viewport_size), Color(0.006, 0.010, 0.022), true)
			if stage_background != null:
				stage_background.draw(
					self,
					viewport_size,
					game_offset,
					rendered_game_size,
					GAME_SIZE.x
				)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		# 실제 배틀 플레이필드에 가까운 어두운 바닥. ADD 발광 예산을 재려면
		# 흰 배경이 아니라 어두운 판 위에서 봐야 한다(GRT-047).
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.020, 0.030, 0.056), true)
		for row in range(9):
			var y: float = 70.0 + float(row) * 72.0
			draw_line(Vector2(0.0, y), Vector2(GAME_SIZE.x, y), Color(0.16, 0.42, 0.68, 0.07), 1.0)
		# 한미량 패들 자리 표식.
		draw_rect(Rect2(302.0, 668.0, 155.0, 50.0), Color(0.20, 0.44, 0.66, 0.55), true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if presentation == null:
			return
		var flash_kind := "entry_flash_left" if flash_side < 0 else "entry_flash_right"
		var portals: Array[Dictionary] = [{
			"center": Vector2(0.0 if flash_side < 0 else GAME_SIZE.x, DOOR_Y),
			"side": flash_side,
			"kind": flash_kind,
			"spawn_msec": flash_spawn_msec,
			"life_msec": 620,
			"wall_anchor": true,
		}]
		var afterimage_smoke_puffs: Array[Dictionary] = []
		var visual_msec := flash_spawn_msec + FLASH_RENDER_AGE_MSEC
		presentation.draw(
			self,
			Vector2.ZERO,
			{
				"game_offset": game_offset,
				"render_scale": render_scale,
			},
			null,
			visual_msec,
			true,
			visual_msec - 1000,
			visual_msec + 9000,
			10000,
			0.0,
			Vector2(302.0, DOOR_Y + 17.0),
			Vector2(155.0, 50.0),
			portals,
			afterimage_smoke_puffs
		)
		var fx_host: Node2D = presentation.get_fx_host_for_tests()
		if fx_host != null and fx_host.is_inside_tree():
			# Freeze only QA clocks; all portal/flash rendering still executes the
			# production slot path. Otherwise PNG saving advances the breath and
			# orbital phase between paired images and masks the decay envelope.
			fx_host.seed_entry_flash_elapsed_for_tests(2, flash_elapsed_sec)
			fx_host.set("elapsed_sec", 5.0)
			fx_host.set("pulse_value", 0.5)
			fx_host.set("breath_value", 0.5)
			fx_host.call("_apply_portal_slots")


var _failures: Array[String] = []
var _canvas: CaptureCanvas = null
var _host: Node2D = null
var _presentation: Object = null
var _stage_background: Object = null
var _render_scale := 1.0
var _game_offset := Vector2.ZERO
var _background_reference: Image = null
var _outside_initial := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	root_window.size = VIEW_SIZE
	await process_frame
	if "--live-battle" in OS.get_cmdline_user_args():
		await _run_live_battle()
		return

	var viewport_size: Vector2 = Vector2(VIEW_SIZE)
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		viewport_size, GAME_SIZE.x, GAME_SIZE.y
	)
	_render_scale = float(layout["render_scale"])
	_game_offset = layout["game_offset"]

	_presentation = WarpGatePresentation.new()
	while not _presentation.prewarm_step():
		pass
	_stage_background = Stage1PillarBackground.new()
	_stage_background.prewarm_assets(
		viewport_size,
		_game_offset,
		GAME_SIZE * _render_scale
	)

	_canvas = CaptureCanvas.new()
	_canvas.name = "WarpGateProductionBattleCanvas"
	_canvas.render_scale = _render_scale
	_canvas.game_offset = _game_offset
	_canvas.stage_background = _stage_background
	root_window.add_child(_canvas)
	# The production pillar owns subtle real-time neon motion. Freeze one real
	# painted frame so paired before/after captures can require byte-exact pixels
	# outside the playfield instead of tolerating unrelated background motion.
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var painted_background: Image = get_root().get_texture().get_image()
	if painted_background == null or painted_background.is_empty():
		_failures.append("could not freeze the painted production pillar background")
		_finish()
		return
	_canvas.painted_background_texture = ImageTexture.create_from_image(painted_background)
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	_background_reference = get_root().get_texture().get_image()
	_canvas.presentation = _presentation
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	_outside_initial = _count_outside_changed_pixels(
		_background_reference, get_root().get_texture().get_image()
	)
	for _frame in range(3):
		_canvas.queue_redraw()
		await process_frame
	_host = _presentation.get_fx_host_for_tests() as Node2D
	if _host == null:
		_failures.append("production warp-gate presentation did not attach its FX host")
		_finish()
		return
	for tween_key in ["_pulse_tween", "_breath_tween"]:
		var tween: Tween = _host.get(tween_key)
		if tween != null:
			tween.pause()
	print(
		"warp_gate_entry_flash_visual_qa: production_node_tree=%s>%s>%s"
		% [_canvas.name, _host.get_parent().name, _host.name]
	)

	var output_dir: String = _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_failures.append("could not create output directory: %s" % output_dir)
		_finish()
		return

	# 왼쪽 통과 짝. 슬롯 구성을 고정한 뒤 상시 파티클이 정상 밀도에 이를
	# 때까지 재우고, 그 다음부터는 엔벨로프만 갈아 끼운다.
	await _settle(-1, 4242)
	var left_base: Image = await _capture("a_before", output_dir, -1, 4242, OFF_ELAPSED_SEC)
	var left_peak: Image = await _capture("b_left_entry_peak", output_dir, -1, 4242, PEAK_ELAPSED_SEC)
	var left_decay: Image = await _capture("c_left_entry_decay", output_dir, -1, 4242, DECAY_ELAPSED_SEC)

	# 오른쪽 통과 짝. 섬광 슬롯만 반대 벽으로 옮기고 같은 절차를 반복한다.
	await _settle(1, 4244)
	var right_base: Image = await _capture("d_before_right", output_dir, 1, 4244, OFF_ELAPSED_SEC)
	var right_peak: Image = await _capture("e_right_entry_peak", output_dir, 1, 4244, PEAK_ELAPSED_SEC)

	_verify(left_base, left_peak, left_decay, right_base, right_peak)
	_finish()


# 상시 파티클(수명 최대 0.72s)이 정상 밀도에 이를 때까지 돌린다. 여기서
# 재우지 않으면 첫 장만 어두워 모든 후속 장이 밝아 보인다.
func _settle(side: int, spawn_msec: int) -> void:
	_canvas.configure_flash(side, spawn_msec)
	_canvas.flash_elapsed_sec = OFF_ELAPSED_SEC
	_set_particle_speed(1.0)
	for _frame in range(SETTLE_FRAMES):
		_canvas.queue_redraw()
		await process_frame
		_host.seed_entry_flash_elapsed_for_tests(2, OFF_ELAPSED_SEC)
	_set_particle_speed(0.0)


func _set_particle_speed(speed: float) -> void:
	for child in _host.get_children():
		if child is GPUParticles2D:
			(child as GPUParticles2D).speed_scale = speed


func _capture(
	capture_name: String,
	output_dir: String,
	side: int,
	spawn_msec: int,
	flash_elapsed_sec: float
) -> Image:
	_canvas.configure_flash(side, spawn_msec)
	_canvas.flash_elapsed_sec = flash_elapsed_sec
	_host.seed_entry_flash_elapsed_for_tests(2, flash_elapsed_sec)
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw

	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_failures.append("%s capture was empty" % capture_name)
		return null
	if image.get_size() != VIEW_SIZE:
		_failures.append("%s expected %s, got %s" % [capture_name, VIEW_SIZE, image.get_size()])
	var output_path: String = output_dir.path_join(
		"warp_gate_entry_flash_%s_%dx%d.png" % [capture_name, VIEW_SIZE.x, VIEW_SIZE.y]
	)
	if image.save_png(output_path) != OK:
		_failures.append("%s capture save failed: %s" % [capture_name, output_path])
	else:
		print("warp_gate_entry_flash_visual_qa: saved %s" % output_path)
	return image


func _wall_luma(image: Image, side: int) -> float:
	if image == null:
		return 0.0
	var left_game_x: float = 0.0 if side < 0 else GAME_SIZE.x - WALL_SAMPLE_WIDTH
	var origin := Vector2i(_game_offset + Vector2(left_game_x, DOOR_Y - 190.0) * _render_scale)
	var span := Vector2i(Vector2(WALL_SAMPLE_WIDTH, 380.0) * _render_scale)
	var total := 0.0
	var y := 0
	# 2픽셀 스텝 — 판정에 필요한 밝기 합만 뽑고 QA 시간을 아낀다.
	while y < span.y:
		var x := 0
		while x < span.x:
			var probe := origin + Vector2i(x, y)
			if probe.x >= 0 and probe.y >= 0 and probe.x < image.get_width() and probe.y < image.get_height():
				var color: Color = image.get_pixelv(probe)
				total += color.r * 0.30 + color.g * 0.59 + color.b * 0.11
			x += 2
		y += 2
	return total


func _verify(
	left_base: Image,
	left_peak: Image,
	left_decay: Image,
	right_base: Image,
	right_peak: Image
) -> void:
	if left_base == null or left_peak == null or left_decay == null:
		return
	if right_base == null or right_peak == null:
		return
	var left_pair_left: float = _wall_luma(left_base, -1)
	var left_pair_right: float = _wall_luma(left_base, 1)
	var right_pair_left: float = _wall_luma(right_base, -1)
	var right_pair_right: float = _wall_luma(right_base, 1)
	if left_pair_left <= 0.0 or left_pair_right <= 0.0 or right_pair_left <= 0.0 or right_pair_right <= 0.0:
		_failures.append("baseline doors did not render any light")
		return

	var crossed_left: float = _wall_luma(left_peak, -1) / left_pair_left
	var opposite_right: float = _wall_luma(left_peak, 1) / left_pair_right
	var decay_left: float = _wall_luma(left_decay, -1) / left_pair_left
	var crossed_right: float = _wall_luma(right_peak, 1) / right_pair_right
	var opposite_left: float = _wall_luma(right_peak, -1) / right_pair_left
	var outside_changed_left := _count_outside_changed_pixels(left_base, left_peak)
	var outside_changed_right := _count_outside_changed_pixels(right_base, right_peak)
	var outside_steady := maxi(
		_count_outside_changed_pixels(_background_reference, left_base),
		_count_outside_changed_pixels(_background_reference, right_base)
	)

	print(
		"warp_gate_entry_flash_visual_qa: crossed_left=%.3f opposite_right=%.3f decay_left=%.3f crossed_right=%.3f opposite_left=%.3f"
		% [crossed_left, opposite_right, decay_left, crossed_right, opposite_left]
	)
	print(
		"warp_gate_entry_flash_visual_qa: outside_changed_left=%d outside_changed_right=%d outside_steady=%d outside_initial=%d"
		% [outside_changed_left, outside_changed_right, outside_steady, _outside_initial]
	)

	if crossed_left < CROSSED_DOOR_MIN_GAIN:
		_failures.append("the crossed left door did not visibly flash (gain %.3f)" % crossed_left)
	if opposite_right > OPPOSITE_DOOR_MAX_GAIN:
		_failures.append("the opposite right door brightened during a left crossing (gain %.3f)" % opposite_right)
	if crossed_right < CROSSED_DOOR_MIN_GAIN:
		_failures.append("the crossed right door did not visibly flash (gain %.3f)" % crossed_right)
	if opposite_left > OPPOSITE_DOOR_MAX_GAIN:
		_failures.append("the opposite left door brightened during a right crossing (gain %.3f)" % opposite_left)
	# 결정적 판정: 통과한 문의 증가분이 반대쪽 증가분보다 압도적이어야 한다.
	# 양쪽이 같이 번쩍이면 두 값이 붙어 이 단언이 RED 가 된다.
	if (crossed_left - 1.0) <= (opposite_right - 1.0) * 4.0:
		_failures.append(
			"left crossing did not favour the crossed door (crossed %.3f vs opposite %.3f)"
			% [crossed_left, opposite_right]
		)
	if (crossed_right - 1.0) <= (opposite_left - 1.0) * 4.0:
		_failures.append(
			"right crossing did not favour the crossed door (crossed %.3f vs opposite %.3f)"
			% [crossed_right, opposite_left]
		)
	if decay_left >= crossed_left:
		_failures.append("the flash did not decay (peak %.3f vs decay %.3f)" % [crossed_left, decay_left])
	if decay_left <= 1.0:
		_failures.append("the flash vanished before its decay tail (gain %.3f)" % decay_left)
	if outside_changed_left != 0:
		_failures.append(
			"left entry flash changed %d pixels outside the 760x750 playfield (expected 0)"
			% outside_changed_left
		)
	if outside_changed_right != 0:
		_failures.append(
			"right entry flash changed %d pixels outside the 760x750 playfield (expected 0)"
			% outside_changed_right
		)
	if outside_steady != 0:
		_failures.append(
			"steady portals changed %d pixels outside the 760x750 playfield (expected 0)"
			% outside_steady
		)
	if _outside_initial != 0:
		_failures.append(
			"initial portal frame changed %d pixels outside the 760x750 playfield (expected 0)"
			% _outside_initial
		)


func _run_live_battle() -> void:
	var selection: Node = root.get_node_or_null("GameSelectionState")
	if selection == null:
		_failures.append("live battle requires GameSelectionState")
		_finish()
		return
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_league_mode("champion")
	selection.set_stage(1)
	selection.request_skip_battle_logo_once()
	AudioServer.set_bus_mute(0, true)
	var tower_flags: Script = load("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
	tower_flags.debug_set_vertical_slice_enabled(false)
	var packed: PackedScene = load("res://scenes/main.tscn")
	print("warp_gate_entry_flash_visual_qa: live_phase=scene_loaded")
	var battle: Node2D = packed.instantiate()
	var prologue: Object = battle.call("_get_module", "stage1_han_miryang_prologue_presentation")
	prologue.set_entry_request_override_for_test(false)
	root.add_child(battle)
	print("warp_gate_entry_flash_visual_qa: live_phase=scene_ready")
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	# Use the real scene/draw chain with a controlled Stage 1 battle snapshot.
	# Full boot/performance acceptance is separate from these render captures.
	battle.set_process(false)
	battle.set_physics_process(false)
	battle.visible = false
	var loader: Script = load("res://scripts/resources/project_resource_loader.gd")
	var resources: Object = battle.call("_get_module", "battle_resources")
	var resource_context := {
		"selected_character_type": "smasher", "current_stage": 1,
		"include_result_sheets": false, "include_all_characters": false,
		"include_all_stages": false,
	}
	var resource_deadline := Time.get_ticks_msec() + 90000
	print("warp_gate_entry_flash_visual_qa: live_phase=battle_textures")
	while not bool(resources.prewarm_transition_textures_step(resource_context)):
		loader.poll_detached_threaded_texture_results()
		if Time.get_ticks_msec() > resource_deadline:
			_failures.append("live battle texture prewarm timed out")
			battle.queue_free()
			_finish()
			return
		await process_frame
	battle.set("battle_textures", resources.get_resource_cache())
	battle.call("configure_player_character", "smasher")
	var warmup: Object = battle.call("_get_module", "battle_boot_warmup_controller")
	warmup.set("boot_warmup_finished", true)
	warmup.set("boot_warmup_step", 999)
	var flow: Object = battle.call("_get_module", "battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	for key in ["stage1_pillar_background", "stage1_actor_renderer", "stage1_pillar_ui_renderer", "stage1_dalji_boss_skill_hud_renderer"]:
		print("warp_gate_entry_flash_visual_qa: live_phase=prewarm_%s" % key)
		var renderer: Object = battle.call("_get_module", key)
		if renderer != null and renderer.has_method("prewarm_assets_step"):
			var deadline := Time.get_ticks_msec() + 90000
			while not bool(renderer.prewarm_assets_step()):
				if Time.get_ticks_msec() > deadline:
					_failures.append("live battle owner prewarm timed out: %s" % key)
					battle.queue_free()
					_finish()
					return
				await process_frame
		elif renderer != null and renderer.has_method("prewarm_assets"):
			renderer.prewarm_assets()
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = battle.call("_get_module", key)
		if intro != null:
			intro.set("active", false)
			if key == "stage_ball_spawn_intro":
				intro.set("overlay_active", false)
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(380.0, 330.0))
	battle.set("ball_vel", Vector2.ZERO)
	battle.set("boss_pos", Vector2(330.0, 25.0))
	var round_flow: Object = battle.call("_get_module", "round_flow_state")
	round_flow.set("waiting_for_serve", false)
	var state: Object = battle.call("_get_module", "smasher_warp_gate_state")
	state.prewarm_assets()
	state.active = true
	state.start_msec = Time.get_ticks_msec() - 1000
	state.end_msec = Time.get_ticks_msec() + 60000
	state.total_duration_msec = 61000
	state.set("_last_player_pos", Vector2(302.0, 650.0))
	battle.visible = true
	print("warp_gate_entry_flash_visual_qa: live_phase=capture")
	var output_dir := _resolve_output_dir()
	DirAccess.make_dir_recursive_absolute(output_dir)
	for side in [-1, 1]:
		state.portals.clear()
		for _frame in range(72):
			battle.queue_redraw()
			await process_frame
		var presentation: Object = state.get("_presentation")
		var host: Node2D = presentation.get_fx_host_for_tests()
		if host == null:
			_failures.append("live battle draw chain did not attach warp-gate FX")
			break
		print("warp_gate_entry_flash_visual_qa: live_node_tree=%s" % host.get_path())
		var crossing_x := -1.0 if side < 0 else 606.0
		var result: Dictionary = state.wrap_player_position(
			Vector2(crossing_x, 650.0), Vector2(155.0, 50.0), 1000.0
		)
		if not bool(result.get("wrapped", false)):
			_failures.append("live battle crossing did not wrap")
			break
		battle.set("player_pos", result["player_pos"])
		battle.queue_redraw()
		await process_frame
		host.seed_entry_flash_elapsed_for_tests(2, PEAK_ELAPSED_SEC)
		battle.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var capture: Image = root.get_texture().get_image()
		var side_name := "left" if side < 0 else "right"
		var output := output_dir.path_join("live_battle_%s_peak_2020x1246.png" % side_name)
		if capture == null or capture.get_size() != VIEW_SIZE or capture.save_png(output) != OK:
			_failures.append("could not save live battle %s peak" % side_name)
		else:
			print("warp_gate_entry_flash_visual_qa: saved %s" % output)
	state.reset()
	battle.queue_free()
	await process_frame
	_finish()


func _count_outside_changed_pixels(before: Image, after: Image) -> int:
	if before == null or after == null or before.get_size() != after.get_size():
		return -1
	var playfield_min_x := _game_offset.x
	var playfield_max_x := _game_offset.x + GAME_SIZE.x * _render_scale
	var changed := 0
	for y in range(before.get_height()):
		for x in range(before.get_width()):
			var pixel_center_x := float(x) + 0.5
			if pixel_center_x >= playfield_min_x and pixel_center_x <= playfield_max_x:
				continue
			var before_pixel: Color = before.get_pixel(x, y)
			var after_pixel: Color = after.get_pixel(x, y)
			var rgb_delta := (
				absf(before_pixel.r - after_pixel.r)
				+ absf(before_pixel.g - after_pixel.g)
				+ absf(before_pixel.b - after_pixel.b)
			)
			if rgb_delta > 0.0:
				changed += 1
	return changed


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		var text: String = str(argument)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/warp_gate_entry_flash")


func _finish() -> void:
	if _host != null:
		_host.tear_down(true)
	if _canvas != null:
		_canvas.queue_free()
	_presentation = null
	_stage_background = null
	await process_frame
	if _failures.is_empty():
		print("warp_gate_entry_flash_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
