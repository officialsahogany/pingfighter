extends SceneTree

# 지굴왕 땅굴파기 → 땅굴 자리에서 바위가 보스 벽쪽으로 튀어나가 흩어지고 5초 뒤
# 하나씩 부서지는 실창 Vulkan 캡처. 생산 변형 디스패처 + 실제 Stage2 필라 배경을
# 관통하며 상단 띠(보스 사각형 제외)의 점등 픽셀로 바위 유무를 판정한다.
# 바위는 좀더 미리 흩뿌려진다(사용자 2026-09-22): 03 캡처는 굴 파기가 끝나는 틱(TUNNEL_DIG_SEC)에
# 찍으며 그 시점에 8개 전부가 착지해 벽으로 서 있어야 한다.

const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2VariantBossRenderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")
const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Stage2RockLifecycleCoordinator := preload("res://scripts/stages/stage2/stage2_rock_lifecycle_coordinator.gd")
const Stage2MolewangBossState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PLAYFIELD_SCALE := 1246.0 / 750.0
const SCALED_GAME_SIZE := PLAYFIELD_SIZE * PLAYFIELD_SCALE
const GAME_OFFSET := Vector2((2020.0 - SCALED_GAME_SIZE.x) * 0.5, 0.0)
const OUTPUT_DIR := "res://.godot/codex_captures/molewang_tunnel_burst_rocks_2020x1246"
const SIMULATION_STEP := 1.0 / 72.0
const FIELD_COLOR := Color("18252b")
const BAND_RECT := Rect2(0.0, 0.0, 760.0, 80.0)
const BOSS_EXCLUDE_MARGIN := 14.0


class CaptureCanvas:
	extends Node2D
	var draw_callback: Callable

	func _init(callback: Callable) -> void:
		draw_callback = callback

	func _draw() -> void:
		draw_callback.call(self)


var _renderer: Object
var _state: Object
var _background: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _runtime_context: Dictionary = {}
var _draw_context: Dictionary = {}
var _deps: Dictionary = {}
var _elapsed := 0.0
var _saved_paths: Array[String] = []
var _capture_hashes: Dictionary = {}
var _band_lit: Dictionary = {}
var _rock_counts: Dictionary = {}
var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Molewang tunnel burst rocks visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Molewang tunnel burst rocks visual QA requires a Vulkan rendering device")
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)) != OK:
		_fail("could not create the capture directory")
		return
	_renderer = Stage2VariantBossRenderer.new()
	_state = Stage2BossVariantState.new()
	_state.reset()
	_background = Stage2PillarBackground.new()
	_background.prewarm_assets(Vector2(VIEW_SIZE), GAME_OFFSET, PLAYFIELD_SIZE)
	_deps = {"stage_background": _background}
	_runtime_context = _build_base_context()
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(Callable(self, "_draw_capture"))
	_viewport.add_child(_canvas)

	_step_production(0.0)
	if str(_state.active_variant) != "molewang":
		_fail("production Stage2BossVariantState did not select Molewang")
		return
	await _capture("00_before_dig")
	if _failed:
		return
	_state.molewang_state.tunnel_cooldown = 0.0
	# Tunnel Raid auto-starts from the production update owner once ready.
	_step_production(0.0)
	if _failed:
		return
	if not _state.molewang_state.tunnel_active:
		_fail("production update did not auto-start ready Molewang Tunnel Raid")
		return
	var burst_count: int = int(_state.molewang_state.tunnel_burst_rock_count)
	var expected_burst: int = Stage2RockLifecycleCoordinator.TUNNEL_BURST_ROCK_COUNT_MAX
	if burst_count != expected_burst:
		_fail("tunnel dig threw %d rocks through the production route (expected %d, feedback28 B6)" % [burst_count, expected_burst])
		return
	_elapsed = 0.0
	var dig_end: float = Stage2MolewangBossState.TUNNEL_DIG_SEC
	var timeline := [
		{"label": "01_burst_launch", "until": 0.10},
		{"label": "02_burst_apex", "until": 0.24},
		{"label": "03_wall_settled", "until": dig_end},
		{"label": "04_hold_before_crumble", "until": 4.85},
	]
	for frame_value in timeline:
		var frame: Dictionary = frame_value
		_advance_until(float(frame.get("until", 0.0)))
		if _failed:
			return
		if str(frame.get("label", "")) == "03_wall_settled":
			var landed := 0
			for rock_value in _background.rocks:
				if _background.rock_query.is_landed(rock_value as Dictionary):
					landed += 1
			if landed != burst_count:
				_fail("every burst rock must stand as a wall when the dig ends (%.2fs): landed %d/%d" % [dig_end, landed, burst_count])
				return
		await _capture(str(frame.get("label", "frame")))
		if _failed:
			return
	if int(_rock_counts.get("04_hold_before_crumble", -1)) != burst_count:
		_fail("all %d rocks must still stand at 4.85s, got %d" % [burst_count, int(_rock_counts.get("04_hold_before_crumble", -1))])
		return
	# First natural crumble: capture the frame right after the count drops.
	var crumble_deadline := 5.4
	while _background.get_rock_count() == burst_count and _elapsed < crumble_deadline:
		_step_production(SIMULATION_STEP)
		if _failed:
			return
	if _background.get_rock_count() != burst_count - 1:
		_fail("first crumble did not remove exactly one rock by %.2fs (live=%d)" % [_elapsed, _background.get_rock_count()])
		return
	if _background.get_rock_fragment_count() <= 0:
		_fail("first natural crumble produced no rock fragments")
		return
	await _capture("05_first_crumble")
	if _failed:
		return
	_advance_until(11.0)
	if _failed:
		return
	if _background.get_rock_count() != 0:
		_fail("burst rocks must all be gone by 11s, live=%d" % _background.get_rock_count())
		return
	await _capture("06_all_crumbled")
	if _failed:
		return

	var before_lit: int = int(_band_lit.get("00_before_dig", 0))
	var settled_lit: int = int(_band_lit.get("03_wall_settled", 0))
	var gone_lit: int = int(_band_lit.get("06_all_crumbled", 0))
	if settled_lit < before_lit + 4000:
		_fail("settled wall rocks must light the boss band (before=%d settled=%d)" % [before_lit, settled_lit])
		return
	if gone_lit > before_lit + settled_lit / 4:
		_fail("crumbled band must return near the pre-dig level (before=%d gone=%d settled=%d)" % [before_lit, gone_lit, settled_lit])
		return
	if int(_rock_counts.get("03_wall_settled", -1)) != burst_count:
		_fail("settled capture must hold every burst rock")
		return
	# 00 (home, no rocks) and 06 (home again, everything crumbled) may legitimately
	# match pixel-for-pixel; the burst/wall/crumble frames themselves must differ.
	var unique_hashes := {}
	var motion_labels := ["01_burst_launch", "02_burst_apex", "03_wall_settled", "04_hold_before_crumble", "05_first_crumble"]
	for label in motion_labels:
		unique_hashes[_capture_hashes.get(label, 0)] = true
	if unique_hashes.size() != motion_labels.size():
		_fail("burst, wall, and crumble captures must produce distinct pixels")
		return
	if int(_capture_hashes.get("03_wall_settled", 0)) == int(_capture_hashes.get("00_before_dig", 1)):
		_fail("the settled wall capture must differ from the pre-dig capture")
		return
	print("[MolewangTunnelBurstRocksVisualQA] route=Stage2BossVariantState+Stage2PillarBackground renderer=vulkan resolution=%dx%d burst=%d captures=%d" % [VIEW_SIZE.x, VIEW_SIZE.y, burst_count, _saved_paths.size()])
	for path in _saved_paths:
		var label := path.get_file().get_basename()
		print("[MolewangTunnelBurstRocksVisualQA] label=%s rocks=%d band_lit=%d evidence=%s" % [
			label,
			int(_rock_counts.get(label, -1)),
			int(_band_lit.get(label, -1)),
			ProjectSettings.globalize_path(path),
		])
	print("molewang_tunnel_burst_rocks_visual_qa: ok")
	quit(0)


func _advance_until(target_elapsed: float) -> void:
	while _elapsed + 0.00001 < target_elapsed:
		_step_production(SIMULATION_STEP)
		if _failed:
			return


func _step_production(delta: float) -> void:
	var result: Dictionary = _state.update(delta, _runtime_context, _deps)
	if result.has("boss_pos"):
		var result_pos := _as_vector2(result.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
		_runtime_context["boss_pos"] = result_pos
		_runtime_context["boss_draw_pos"] = result_pos
	if result.has("boss_vel"):
		_runtime_context["boss_vel"] = float(result.get("boss_vel", 0.0))
	if result.has("stage2_molewang_tunnel_scripted_active"):
		_runtime_context["stage2_molewang_tunnel_scripted_active"] = bool(
			result.get("stage2_molewang_tunnel_scripted_active", false)
		)
	_background.update(delta, _runtime_context, _deps)
	_elapsed += delta
	_draw_context = _runtime_context.duplicate(true)
	_draw_context.merge(_state.get_actor_draw_context(), true)
	_draw_context.merge(_state.get_boss_ai_context(), true)


func _capture(label: String) -> void:
	_canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("%s did not produce a 2020x1246 framebuffer" % label)
		return
	var output_path := OUTPUT_DIR.path_join("%s.png" % label)
	if image.save_png(output_path) != OK:
		_fail("could not save %s" % output_path)
		return
	_capture_hashes[label] = hash(image.get_data())
	_rock_counts[label] = _background.get_rock_count()
	_band_lit[label] = _count_band_lit(image)
	_saved_paths.append(output_path)


func _count_band_lit(image: Image) -> int:
	var boss_pos := _as_vector2(_runtime_context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_size := Vector2(
		float(_runtime_context.get("boss_paddle_width", 100.0)),
		float(_runtime_context.get("boss_hitbox_height", 40.0))
	)
	var exclude := Rect2(boss_pos - Vector2.ONE * BOSS_EXCLUDE_MARGIN, boss_size + Vector2.ONE * BOSS_EXCLUDE_MARGIN * 2.0)
	var lit := 0
	var x0 := int(GAME_OFFSET.x + BAND_RECT.position.x * PLAYFIELD_SCALE)
	var x1 := int(GAME_OFFSET.x + BAND_RECT.end.x * PLAYFIELD_SCALE)
	var y0 := int(GAME_OFFSET.y + BAND_RECT.position.y * PLAYFIELD_SCALE)
	var y1 := int(GAME_OFFSET.y + BAND_RECT.end.y * PLAYFIELD_SCALE)
	for y in range(maxi(0, y0), mini(VIEW_SIZE.y, y1)):
		for x in range(maxi(0, x0), mini(VIEW_SIZE.x, x1)):
			var game_point := (Vector2(x, y) - GAME_OFFSET) / PLAYFIELD_SCALE
			if exclude.has_point(game_point):
				continue
			var color := image.get_pixel(x, y)
			if absf(color.r - FIELD_COLOR.r) + absf(color.g - FIELD_COLOR.g) + absf(color.b - FIELD_COLOR.b) > 0.12:
				lit += 1
	return lit


func _draw_capture(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("0b1017"), true)
	canvas.draw_rect(Rect2(GAME_OFFSET, SCALED_GAME_SIZE), Color("070b0f"), true)
	canvas.draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE * PLAYFIELD_SCALE)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), FIELD_COLOR, true)
	var player_pos := _as_vector2(_draw_context.get("player_pos", Vector2(302.5, 690.0)), Vector2(302.5, 690.0))
	var player_size := _as_vector2(_draw_context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	canvas.draw_rect(Rect2(player_pos, player_size), Color("315c62"), true)
	_background.draw_playfield_obstacles(canvas, _draw_context)
	_renderer.draw(canvas, _draw_context)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _build_base_context() -> Dictionary:
	return {
		"current_stage": 2,
		"stage_boss_variant": "molewang",
		"boss_pos": Vector2(330.0, 25.0),
		"boss_draw_pos": Vector2(330.0, 25.0),
		"boss_vel": 0.0,
		"boss_y": 25.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"boss_paddle_size": Vector2(100.0, 40.0),
		"player_pos": Vector2(90.0, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(350.0, 420.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_size": 32.0,
		"play_left": 0.0,
		"play_right": PLAYFIELD_SIZE.x,
		"width": PLAYFIELD_SIZE.x,
		"height": PLAYFIELD_SIZE.y,
		"stage2_molewang_tunnel_scripted_active": false,
		"lingpet_puppet_grab_active": false,
	}


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value as Vector2 if value is Vector2 else fallback


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
