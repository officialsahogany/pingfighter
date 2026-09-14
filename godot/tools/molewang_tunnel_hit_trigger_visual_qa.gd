extends SceneTree

const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2VariantBossRenderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")
const Stage2BossSkillHudRenderer := preload("res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PLAYFIELD_SCALE := 1246.0 / 750.0
const SCALED_GAME_SIZE := PLAYFIELD_SIZE * PLAYFIELD_SCALE
const GAME_OFFSET := Vector2((2020.0 - SCALED_GAME_SIZE.x) * 0.5, 0.0)
const OUTPUT_DIR := "res://.godot/codex_captures/molewang_tunnel_auto_trigger_20260914"
const READY_CAPTURE := "01_pre_start_frame_card_charging.png"
const CASTING_CAPTURE := "02_auto_start_frame_tunnel_dig_mound.png"


class CaptureCanvas:
	extends Node2D
	var draw_callback: Callable

	func _init(callback: Callable) -> void:
		draw_callback = callback

	func _draw() -> void:
		draw_callback.call(self)


var _state: Object
var _variant_renderer: Object
var _hud_renderer: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _runtime_context: Dictionary = {}
var _draw_context: Dictionary = {}
var _capture_hashes: Dictionary = {}
var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Molewang tunnel hit-trigger visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Molewang tunnel hit-trigger visual QA requires a Vulkan rendering device")
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)) != OK:
		_fail("could not create the Molewang hit-trigger capture directory")
		return

	_state = Stage2BossVariantState.new()
	_state.reset()
	_variant_renderer = Stage2VariantBossRenderer.new()
	_hud_renderer = Stage2BossSkillHudRenderer.new()
	_hud_renderer.prewarm_assets()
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
	# Auto trigger (user decision 2026-09-14): hold the reload one frame short
	# of ready so the first capture is the last charging frame, then let a
	# single production update expire the cooldown and start the dig by itself.
	# No boss contact is issued anywhere in this route.
	_state.molewang_state.tunnel_cooldown = 1.0 / 60.0
	_state.molewang_state.spinning_claw_cooldown = 0.0
	_step_production(0.0)
	var charging_card := _find_tunnel_card()
	if not (
		not bool(charging_card.get("ready", true))
		and str(charging_card.get("status", "")) == "charging"
		and str(charging_card.get("trigger_type", "")) == BossSkillTriggerClass.TRIGGER_INSTANT
		and not _state.molewang_state.tunnel_active
	):
		_fail("pre-start capture did not preserve the production instant-card charging predicate")
		return
	await _capture(READY_CAPTURE)
	if _failed:
		return

	_runtime_context["ball_pos"] = _as_vector2(
		_runtime_context.get("ball_pos", Vector2.ZERO),
		Vector2.ZERO
	) + _as_vector2(_runtime_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	_step_production(1.0 / 60.0)
	if not (
		_state.molewang_state.tunnel_active
		and _state.molewang_state.spinning_claw_timer <= 0.0
		and is_zero_approx(_state.molewang_state.spinning_claw_cooldown)
	):
		_fail("production update did not auto-start Tunnel Raid while leaving the ready Spinning Claw untouched")
		return
	var casting_card := _find_tunnel_card()
	var actor_context: Dictionary = _state.get_actor_draw_context()
	if not (
		str(casting_card.get("status", "")) == "casting"
		and not bool(casting_card.get("ready", true))
		and bool(actor_context.get("molewang_tunnel_active", false))
		and str(actor_context.get("molewang_tunnel_phase", "")) == "dig"
		and not (actor_context.get("molewang_tunnel_mounds", []) as Array).is_empty()
	):
		_fail("auto-start frame capture did not expose casting, dig, and the first mound")
		return
	await _capture(CASTING_CAPTURE)
	if _failed:
		return
	if _capture_hashes.size() != 2:
		_fail("expected exactly two Molewang hit-trigger captures")
		return
	if int(_capture_hashes.get(READY_CAPTURE, 0)) == int(_capture_hashes.get(CASTING_CAPTURE, 0)):
		_fail("pre-start and auto-start tunnel captures must have different pixels")
		return

	print(
		"[MolewangTunnelHitTriggerVisualQA] renderer=%s device=%s resolution=%dx%d captures=2"
		% [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
			VIEW_SIZE.x,
			VIEW_SIZE.y,
		]
	)
	print("[MolewangTunnelHitTriggerVisualQA] pre_start_frame=card_charging trigger=instant boss_hit=none evidence=%s" % ProjectSettings.globalize_path(OUTPUT_DIR.path_join(READY_CAPTURE)))
	print("[MolewangTunnelHitTriggerVisualQA] auto_start_frame=casting phase=dig mound=true owner=update evidence=%s" % ProjectSettings.globalize_path(OUTPUT_DIR.path_join(CASTING_CAPTURE)))
	print("molewang_tunnel_hit_trigger_visual_qa: ok")
	quit(0)


func _step_production(delta: float) -> void:
	var result: Dictionary = _state.update(delta, _runtime_context, {})
	if result.has("boss_pos"):
		_runtime_context["boss_pos"] = result.get("boss_pos", _runtime_context.get("boss_pos", Vector2.ZERO))
		_runtime_context["boss_draw_pos"] = _runtime_context["boss_pos"]
	if result.has("boss_vel"):
		_runtime_context["boss_vel"] = float(result.get("boss_vel", 0.0))
	if result.has("stage2_molewang_tunnel_scripted_active"):
		_runtime_context["stage2_molewang_tunnel_scripted_active"] = bool(
			result.get("stage2_molewang_tunnel_scripted_active", false)
		)
	_draw_context = _runtime_context.duplicate(true)
	_draw_context.merge(_state.get_actor_draw_context(), true)
	_draw_context.merge(_state.get_hud_context(null, _runtime_context), true)


func _find_tunnel_card() -> Dictionary:
	for value in _draw_context.get("stage2_boss_skill_hud_skills", []):
		if value is Dictionary and str((value as Dictionary).get("id", "")) == "tunnel_raid":
			return value as Dictionary
	return {}


func _capture(file_name: String) -> void:
	_canvas.queue_redraw()
	for _frame in range(5):
		await process_frame
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("%s did not produce a 2020x1246 framebuffer" % file_name)
		return
	var output_path := OUTPUT_DIR.path_join(file_name)
	if image.save_png(output_path) != OK:
		_fail("could not save %s" % output_path)
		return
	_capture_hashes[file_name] = hash(image.get_data())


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
	var ball_pos := _as_vector2(_draw_context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	var ball_size := float(_draw_context.get("ball_size", 32.0))
	canvas.draw_circle(ball_pos + Vector2.ONE * ball_size * 0.5, ball_size * 0.5, Color("f6e6b0"))
	_variant_renderer.draw(canvas, _draw_context)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_hud_renderer.draw(canvas, _draw_context)


func _build_base_context() -> Dictionary:
	return {
		"current_stage": 2,
		"stage_boss_variant": "molewang",
		"boss_pos": Vector2(318.0, 25.0),
		"boss_draw_pos": Vector2(318.0, 25.0),
		"boss_vel": 0.0,
		"boss_y": 25.0,
		"boss_paddle_width": 124.0,
		"boss_hitbox_height": 40.0,
		"boss_paddle_size": Vector2(124.0, 40.0),
		"player_pos": Vector2(302.5, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(364.0, 65.0),
		"ball_vel": Vector2(0.0, 8.0),
		"ball_size": 32.0,
		"play_left": 0.0,
		"play_right": PLAYFIELD_SIZE.x,
		"height": PLAYFIELD_SIZE.y,
		"view_size": Vector2(VIEW_SIZE),
		"game_offset": GAME_OFFSET,
		"game_size": SCALED_GAME_SIZE,
		"commando_firearm_panel_rect": Rect2(),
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
