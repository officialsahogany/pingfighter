extends SceneTree

const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2VariantBossRenderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PLAYFIELD_SCALE := 1246.0 / 750.0
const SCALED_GAME_SIZE := PLAYFIELD_SIZE * PLAYFIELD_SCALE
const GAME_OFFSET := Vector2((2020.0 - SCALED_GAME_SIZE.x) * 0.5, 0.0)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback16_s3_molewang_tunnel_2020x1246"
const SIMULATION_STEP := 1.0 / 60.0
const MAX_ADVANCE_STEPS := 360


class CaptureCanvas:
	extends Node2D
	var draw_callback: Callable

	func _init(callback: Callable) -> void:
		draw_callback = callback

	func _draw() -> void:
		draw_callback.call(self)


var _renderer: Object
var _state: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _runtime_context: Dictionary = {}
var _draw_context: Dictionary = {}
var _last_result: Dictionary = {}
var _saved_paths: Array[String] = []
var _capture_hashes: Dictionary = {}
var _capture_metadata: Dictionary = {}
var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback16 S3 Molewang tunnel visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback16 S3 Molewang tunnel visual QA requires a Vulkan rendering device")
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)) != OK:
		_fail("could not create the feedback16 S3 capture directory")
		return
	_renderer = Stage2VariantBossRenderer.new()
	_state = Stage2BossVariantState.new()
	_state.reset()
	_runtime_context = _build_base_context()
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(Callable(self, "_draw_capture"))
	_viewport.add_child(_canvas)

	# Route once through the production variant dispatcher before the narrowly
	# scoped QA prime. Only readiness resources are changed directly; every phase,
	# position, flag, mound, and particle below must come from update().
	_step_production(0.0)
	if str(_state.active_variant) != "molewang":
		_fail("production Stage2BossVariantState did not select Molewang")
		return
	var molewang_state: Object = _state.molewang_state
	molewang_state.tunnel_cooldown = 0.0
	var hit_result: Dictionary = _state.register_boss_hit(
		_as_vector2(_runtime_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO),
		_runtime_context,
		{}
	)
	if not bool(hit_result.get("molewang_tunnel_triggered", false)):
		_fail("production boss hit did not activate ready Molewang Tunnel Raid")
		return
	_step_production(0.0)
	if _failed:
		return
	if not bool(_runtime_context.get("stage2_molewang_tunnel_scripted_active", false)):
		_fail("production update did not acquire the scripted boss flag")
		return

	var timeline := [
		{"label": "01_dig_enter", "phase": "dig", "progress": 0.08, "active": true},
		{"label": "02_dig_submerged", "phase": "dig", "progress": 0.78, "active": true},
		{"label": "03_travel_depart", "phase": "travel", "progress": 0.20, "active": true},
		{"label": "04_travel_playerward", "phase": "travel", "progress": 0.72, "active": true},
		{"label": "05_emerge_impact", "phase": "emerge", "progress": 0.02, "active": true},
		{"label": "06_emerge_full", "phase": "emerge", "progress": 0.74, "active": true},
		{"label": "07_return_dive", "phase": "return", "progress": 0.16, "active": true},
		{"label": "08_return_homeward", "phase": "return", "progress": 0.55, "active": true},
		{"label": "09_home_released", "phase": "idle", "progress": 0.0, "active": false},
	]
	for frame_value in timeline:
		var frame: Dictionary = frame_value
		if not _advance_until_phase(
			str(frame.get("phase", "idle")),
			float(frame.get("progress", 0.0)),
			bool(frame.get("active", false))
		):
			return
		await _capture(str(frame.get("label", "frame")))
		if _failed:
			return
	if _saved_paths.size() != timeline.size():
		_fail("expected %d production tunnel captures, saved %d" % [timeline.size(), _saved_paths.size()])
		return
	var unique_hashes := {}
	for image_hash in _capture_hashes.values():
		unique_hashes[image_hash] = true
	if unique_hashes.size() != timeline.size():
		_fail("every production tunnel phase frame must produce distinct pixels")
		return
	if bool(_runtime_context.get("stage2_molewang_tunnel_scripted_active", true)):
		_fail("home capture retained the scripted boss flag")
		return
	var released_pos := _as_vector2(_runtime_context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	if not is_equal_approx(released_pos.y, float(_runtime_context.get("boss_y", 25.0))):
		_fail("home capture did not restore boss_pos.y to the home band")
		return
	print("[Feedback16S3MolewangTunnelVisualQA] route=Stage2BossVariantState.update renderer=vulkan resolution=%dx%d captures=%d" % [VIEW_SIZE.x, VIEW_SIZE.y, _saved_paths.size()])
	for path in _saved_paths:
		var label := path.get_file().get_basename()
		var metadata: Dictionary = _capture_metadata.get(label, {})
		print("[Feedback16S3MolewangTunnelVisualQA] phase=%s progress=%.3f boss_pos=%s evidence=%s" % [
			str(metadata.get("phase", "idle")),
			float(metadata.get("progress", 0.0)),
			str(metadata.get("boss_pos", Vector2.ZERO)),
			ProjectSettings.globalize_path(path),
		])
	print("feedback16_s3_molewang_tunnel_visual_qa: ok")
	quit(0)


func _advance_until_phase(expected_phase: String, minimum_progress: float, expected_active: bool) -> bool:
	for _step_index in range(MAX_ADVANCE_STEPS):
		var actor_context: Dictionary = _state.get_actor_draw_context()
		if (
			str(actor_context.get("molewang_tunnel_phase", "idle")) == expected_phase
			and bool(actor_context.get("molewang_tunnel_active", false)) == expected_active
			and float(actor_context.get("molewang_tunnel_progress", 0.0)) + 0.0001 >= minimum_progress
		):
			return true
		_step_production(SIMULATION_STEP)
		if _failed:
			return false
	_fail("production tunnel did not reach %s at %.2f" % [expected_phase, minimum_progress])
	return false


func _step_production(delta: float) -> void:
	_last_result = _state.update(delta, _runtime_context, {})
	if _last_result.has("boss_pos"):
		var result_pos := _as_vector2(_last_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
		_runtime_context["boss_pos"] = result_pos
		_runtime_context["boss_draw_pos"] = result_pos
	if _last_result.has("boss_vel"):
		_runtime_context["boss_vel"] = float(_last_result.get("boss_vel", 0.0))
	if _last_result.has("stage2_molewang_tunnel_scripted_active"):
		_runtime_context["stage2_molewang_tunnel_scripted_active"] = bool(
			_last_result.get("stage2_molewang_tunnel_scripted_active", false)
		)
	var actor_context: Dictionary = _state.get_actor_draw_context()
	if bool(actor_context.get("molewang_tunnel_active", false)):
		if not bool(_runtime_context.get("stage2_molewang_tunnel_scripted_active", false)):
			_fail("active production frame lost its scripted boss flag")
			return
		if not _last_result.has("boss_pos"):
			_fail("active production frame did not return boss_pos")
			return
		var scripted_pos := _as_vector2(actor_context.get("molewang_tunnel_scripted_boss_pos", Vector2.ZERO), Vector2.ZERO)
		var applied_pos := _as_vector2(_runtime_context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
		if not scripted_pos.is_equal_approx(applied_pos):
			_fail("production result boss_pos diverged from the draw contract")
			return
	_draw_context = _runtime_context.duplicate(true)
	_draw_context.merge(actor_context, true)
	_draw_context.merge(_state.get_boss_ai_context(), true)


func _capture(label: String) -> void:
	var actor_context: Dictionary = _state.get_actor_draw_context()
	_capture_metadata[label] = {
		"phase": actor_context.get("molewang_tunnel_phase", "idle"),
		"progress": actor_context.get("molewang_tunnel_progress", 0.0),
		"boss_pos": _runtime_context.get("boss_pos", Vector2.ZERO),
	}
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
	_saved_paths.append(output_path)


func _draw_capture(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("0b1017"), true)
	canvas.draw_rect(Rect2(GAME_OFFSET, SCALED_GAME_SIZE), Color("070b0f"), true)
	canvas.draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE * PLAYFIELD_SCALE)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color("18252b"), true)
	for line_index in range(1, 6):
		var y := float(line_index) * 125.0
		canvas.draw_line(Vector2(0.0, y), Vector2(PLAYFIELD_SIZE.x, y), Color(0.35, 0.47, 0.42, 0.08), 1.0)
	var player_pos := _as_vector2(_draw_context.get("player_pos", Vector2(302.5, 690.0)), Vector2(302.5, 690.0))
	var player_size := _as_vector2(_draw_context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	canvas.draw_rect(Rect2(player_pos, player_size), Color("315c62"), true)
	canvas.draw_line(player_pos, player_pos + Vector2(player_size.x, 0.0), Color("8cd1c5"), 3.0)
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
		# An off-center target makes player-relative underground travel visible in
		# the captured production-state route.
		"player_pos": Vector2(90.0, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(350.0, 420.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_size": 32.0,
		"play_left": 0.0,
		"play_right": PLAYFIELD_SIZE.x,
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
