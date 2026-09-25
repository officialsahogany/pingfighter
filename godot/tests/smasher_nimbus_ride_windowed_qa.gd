extends SceneTree

const Controller := preload("res://scripts/characters/smasher_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const FrameMotion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const OrbSlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const LaunchPresentation := preload("res://scripts/characters/smasher_nimbus_launch_fx_presentation.gd")
const CloudSource := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")
const Gauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")
const NR8_OUTPUT := "res://../docs/qa/smasher_nimbus_ride_nr8_20260916/"
const OUTPUT := "res://../docs/qa/smasher_nimbus_ride_20260914/"

class Reader:
	extends RefCounted
	var snapshot: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return snapshot

class ShadowProbe:
	extends "res://scripts/hud/pillar_shape_helper.gd"
	var enabled := false
	var last_rect := Rect2()
	func draw_soft_shadow_ellipse(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
		last_rect = rect
		if enabled:
			super.draw_soft_shadow_ellipse(canvas, rect, color)

class LockOverlay:
	extends Node2D
	var skill_ids: Array[String] = ["plasma", "warp_gate"]
	var config: Object
	var battle: Object
	var registry: Object
	var renderer := Tooltip.new()
	func _draw() -> void:
		var view_size := Vector2(760.0, 750.0)
		var scene_context: Dictionary = registry.get_instance("battle_draw_context").build_pillar_scene_context(battle, view_size, {}, 0.0)
		var hover: Dictionary = renderer._build_hover_context(self, registry, view_size, {}, scene_context)
		for index in range(skill_ids.size()):
			var skill_id := skill_ids[index]
			hover["game_offset"] = Vector2(20.0 + index * 370.0, 0.0)
			hover["mouse_pos"] = Vector2(0.0, 380.0)
			renderer._draw_tooltip(self, hover, config.get_skill_data(skill_id))

class IconOverlay:
	extends Node2D
	var mini := IconRenderer.new()
	var orb := OrbSlotRenderer.new()
	var icons: Dictionary
	func prepare() -> void:
		icons = Resources.new()._load_skill_icon_map({"nimbus_ride": "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png"})
		mini._get_icon_source("nimbus_ride")
		mini._get_icon_source("unlock_nimbus_ride")
	func _draw() -> void:
		draw_rect(Rect2(28, 116, 190, 142), Color(0.02, 0.04, 0.09, 0.94))
		draw_string(ThemeDB.fallback_font, Vector2(38, 136), "Nimbus: orb / mini / unlock", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var positions: Array[Vector2] = [Vector2(55, 172)]
		orb.draw(self, Vector2.ZERO, 16.0, positions, 0.0, 1.0, {"equipped_skills": ["nimbus_ride"], "skill_icons": icons, "special_gauge": 500.0})
		mini.draw_icon(self, "nimbus_ride", Rect2(92, 156, 32, 32))
		mini.draw_icon(self, "unlock_nimbus_ride", Rect2(138, 147, 64, 64))
		draw_string(ThemeDB.fallback_font, Vector2(39, 237), "32px       32px       64px", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)


var battle: Node
var registry: Object
var state: Object
var config: Object
var deps: Dictionary
var reader := Reader.new()
var controller := Controller.new()
var applier := ResultApplier.new()
var frame := 0
var controls := {"ball_active": true, "paddle_width": 155.0, "paddle_height": 50.0,
	"play_left": 0.0, "play_right": 760.0, "paddle_max_speed": 6.0,
	"paddle_max_speed_multiplier": 1.0, "paddle_accel": 0.5, "paddle_decel": 0.3, "paddle_turn_decel": 1.0}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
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
	print("NR-QA production boot ready")
	# Stop autonomous play only in this QA-owned scene. Production controller/results
	# and the full main-scene render remain the owners of the staged frames.
	battle.set_process(false)
	battle.set_physics_process(false)
	registry = battle.get("gameplay_modules")
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	state = registry.get_instance("smasher_nimbus_ride_state")
	config = registry.get_instance("smasher_skill_config")
	config.equipped_skills = ["nimbus_ride", "plasma", "warp_gate", "cleanse", "void_phantom"]
	state.reset_round()
	deps = DepsBuilder.new().build_deps(registry, "smasher")
	deps["input_reader"] = reader
	deps["dash_input_reader"] = reader
	deps["paddle_bounce_controller"] = registry.get_instance("paddle_bounce_controller")
	deps["paddle_bounce_state"] = registry.get_instance("paddle_bounce_state")
	deps["ball_physics"] = registry.get_instance("ball_physics")
	battle.set("player_pos", Vector2(270.0, 700.0))
	battle.set("player_paddle_width", 155.0)
	battle.set("player_paddle_height", 50.0)
	battle.set("player_paddle_size", Vector2(155.0, 50.0))
	battle.set("special_gauge", 500.0)
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(600.0, 220.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = Vector2i(760, 750)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if "--nimbus-nr8" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(NR8_OUTPUT))
		await _run_nr8()
		return
	if "--nimbus-copy-rev2" in OS.get_cmdline_user_args():
		await _run_copy_rev2()
		return
	if "--nimbus-mystic-glide" in OS.get_cmdline_user_args():
		await _run_mystic_glide()
		return
	if "--nimbus-void-hold" in OS.get_cmdline_user_args():
		await _run_void_hold()
		return
	if "--nimbus-throw" in OS.get_cmdline_user_args():
		await _run_throw()
		return
	if "--cloud-rev4" in OS.get_cmdline_user_args():
		await call("_run_cloud_rev4")
		return
	if "--nimbus-shadow" in OS.get_cmdline_user_args():
		await _run_shadow()
		return
	if "--nimbus-seal" in OS.get_cmdline_user_args():
		await _run_seal()
		return
	if "--nimbus-speed" in OS.get_cmdline_user_args():
		await _run_speed()
		return
	if "--nimbus-rev1" in OS.get_cmdline_user_args():
		await _run_rev1()
		return
	if "--nimbus-fx1" in OS.get_cmdline_user_args():
		await _run_fx1()
		return
	if "--nimbus-fx2" in OS.get_cmdline_user_args():
		await _run_fx2()
		return
	await _double_tap()
	for index in range(23):
		await _tick({"direction": 1.0, "right_pressed": true})
	await _capture("01_launch_0400ms")
	for index in range(24):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	await _capture("02_fly_350")
	for index in range(40):
		await _tick({"direction": -1.0, "left_pressed": true})
	await _capture("03_moving_trail")
	var collision_context: Dictionary = state.get_ball_collision_context().duplicate()
	var entries: Array = collision_context["warp_gate_afterimage_rects"]
	if entries.is_empty():
		_fail("production flight did not leave trail entries")
		return
	var ball_center: Vector2 = entries[0]["rect"].get_center()
	collision_context.merge({"player_pos": battle.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0),
		"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0,
		"selected_character_type": "smasher", "ball_size": 28.0}, true)
	var hit: Dictionary = Detector.new().check_paddles(ball_center, Vector2(0.0, 12.0), 28.0, collision_context)
	hit["is_player"] = true
	var ball_scene := {"ball_pos": ball_center, "ball_vel": Vector2(0.0, 12.0), "special_gauge": 100.0, "ball_impact_boost": 1.0}
	Processor.new()._process_paddle(hit, ball_scene, collision_context, deps, {})
	battle.set("ball_pos", ball_scene["ball_pos"])
	battle.set("ball_vel", ball_scene["ball_vel"])
	print("NR-QA reflection source=%s vy=%s gauge=%s samples=%s smoke=%s" % [hit.get("warp_gate_afterimage_source"), ball_scene["ball_vel"].y, ball_scene["special_gauge"], state.afterimage.get_sample_count(), state.afterimage.get_smoke_puffs().size()])
	await _capture("04_trail_reflection")
	await _double_tap()
	for index in range(10):
		await _tick({"direction": 1.0, "right_pressed": true})
	await _capture("05_landing")
	var overlay := LockOverlay.new()
	overlay.config = config
	overlay.battle = battle
	overlay.registry = registry
	get_root().add_child(overlay)
	overlay.z_index = 100
	overlay.queue_redraw()
	await _capture("06_both_sealed_tooltips")
	overlay.queue_free()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=6 root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_nr8() -> void:
	Gauge.receipts_enabled = true
	Gauge.receipts.clear()
	await _double_tap()
	if state.get_flight_remaining_seconds() != 12.0 or battle.get("special_gauge") != 300.0:
		_fail("NR8 launch must start at12 and spend200 through controller/result applier")
		return
	for index in range(360):
		await _tick({"up_pressed": true})
	var capture := await _capture("01_flight_remaining_6s")
	var receipt: Dictionary = Gauge.receipts.get(&"nimbus_ride", {})
	var stack: Object = registry.get_instance("horizontal_timer_gauge_stack")
	if capture == null or receipt.is_empty() or not is_equal_approx(receipt.get("ratio", -1.0), 0.5) or receipt.get("icon_draws") != 1 or receipt.get("chrome_draws") != 2 or stack.get_index("nimbus_ride") != 0:
		_fail("NR8 production renderer must show half bar, shared anchor/chrome and Nimbus icon")
		return
	# PW-8 uses a 1334-unit Stage 1 field even in a 760px window.
	# Convert the production canvas receipt to framebuffer pixels for sampling.
	var draw_context: Dictionary = registry.get_instance("battle_draw_context").build_scene_context(battle, Vector2.ZERO, registry)
	var scale: float = draw_context["render_scale"]
	var field_fill: Rect2 = receipt["fill_rect"]
	var fill := Rect2(draw_context["game_offset"] + field_fill.position * scale, field_fill.size * scale)
	fill = fill.intersection(Rect2(Vector2.ZERO, Vector2(capture.get_size())))
	var cyan_pixels := 0
	for y in range(int(ceilf(fill.position.y + 1)), int(floorf(fill.end.y))):
		for x in range(int(ceilf(fill.position.x + 1)), int(floorf(fill.end.x - 1))):
			var pixel := capture.get_pixel(x, y)
			if pixel.b > 0.7 and pixel.g > 0.5 and pixel.r < 0.6:
				cyan_pixels += 1
	if cyan_pixels < 20:
		_fail("NR8 timer fill must exist in captured framebuffer pixels")
		return
	print("NR8 Vulkan receipt=%s remaining=%s gauge=%s cyan_pixels=%s pixel_fill=%s scale=%s" % [receipt, state.get_flight_remaining_seconds(), battle.get("special_gauge"), cyan_pixels, fill, scale])
	for index in range(360):
		await _tick()
	Gauge.receipts.clear()
	await _tick()
	if state.get_flight_remaining_seconds() != 0.0 or stack.get_index("nimbus_ride") != -1 or Gauge.receipts.has(&"nimbus_ride"):
		_fail("NR8 expiry must remove timer from production stack")
		return
	Gauge.receipts_enabled = false
	Gauge.receipts.clear()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 nr8")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_copy_rev2() -> void:
	var overlay := LockOverlay.new()
	overlay.skill_ids = ["nimbus_ride"]
	overlay.config = config
	overlay.battle = battle
	overlay.registry = registry
	get_root().add_child(overlay)
	var data: Dictionary = config.get_skill_data("nimbus_ride")
	var metrics: Dictionary = overlay.renderer._build_tooltip_metrics({"selected_character_type": "smasher", "scale_factor": 1.0}, data)
	var description := str(data["description"])
	var lines: Array[String] = overlay.renderer._wrap_text(description, metrics["font"], metrics["normal_size"], metrics["tooltip_width"] - metrics["padding"] * 2.0, 100)
	if data["description_max_lines"] != 8 or lines.size() > 8 or "".join(metrics["desc_lines"]) != description:
		_fail("copy rev2 tooltip must show the complete description within eight lines")
		return
	print("NR-COPY-REV2 tooltip_width=%s padding=%s font_size=%s lines=%s budget=8 untruncated=true" % [metrics["tooltip_width"], metrics["padding"], metrics["normal_size"], lines.size()])
	await _capture("23_copy_rev2_tooltip")
	overlay.queue_free()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 copy_rev2 root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_mystic_glide() -> void:
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	await _double_tap()
	if state.state != 0 or battle.get("player_pos") != Vector2(302.5, 700.0):
		_fail("mystic landing must immediately place the physical paddle at floor center")
		return
	var host: Node = LaunchPresentation.find_host(battle)
	if host != null and host.visible:
		_fail("mystic landing must tear down the launch FX host")
		return
	var landed: int = state._wave_spawn_msec
	# Stage the owner's clock at named frames; rendering stays on the production scene.
	state.finalize_position(landed + 117, battle.get("player_pos"))
	await _capture("19_mystic_wave_expand")
	state.finalize_position(landed + 250, battle.get("player_pos"))
	var context := {"selected_character_type": "smasher", "player_pos": battle.get("player_pos"),
		"player_paddle_size": Vector2(155, 50), "player_collision_cooldown": 0.0,
		"gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "ball_size": 28.0, "hitbox_padding": 0.0}
	context = BallUpdate.new()._build_frame_context(context, deps)
	var ball := Vector2(580, 710)
	var collision: Dictionary = Detector.new().check_paddles(ball, Vector2(0, 12), 28.0, context)
	collision["is_player"] = true
	var before := float(battle.get("special_gauge"))
	var gold_before := int(battle.get("runtime_perk_gold"))
	var scene := {"ball_pos": ball, "ball_vel": Vector2(0, 12), "special_gauge": before, "ball_impact_boost": 1.0, "runtime_perk_gold": gold_before}
	Processor.new()._process_paddle(collision, scene, context, deps, {})
	# 사용자 2026-09-25: 장막은 맞은 곳 둘레만 흩어지고 남은 장막은 계속 받아친다(판정 유지 + 흩어진 조각 표식).
	if collision.get("warp_gate_afterimage_source") != "nimbus_wave" or scene["ball_vel"].y >= 0.0 or scene["special_gauge"] != before or scene["runtime_perk_gold"] != gold_before or not state._wave_hit_available or state.get_wave_consumed_count() == 0:
		_fail("wave must reflect with no energy reward, scatter only the struck pieces and keep the rest")
		return
	battle.set("ball_pos", scene["ball_pos"])
	battle.set("ball_vel", scene["ball_vel"])
	battle.set("special_gauge", scene["special_gauge"])
	print("NR-QA wave source=%s velocity=%s gauge=%s -> %s gold=%s available=%s" % [collision.get("warp_gate_afterimage_source"), scene["ball_vel"], before, scene["special_gauge"], scene.get("runtime_perk_gold"), state._wave_hit_available])
	await _capture("20_mystic_wave_reflect")
	state.finalize_position(landed + 1700, battle.get("player_pos"))
	var overlay := LockOverlay.new()
	overlay.skill_ids = ["nimbus_ride"]
	overlay.config = config
	overlay.battle = battle
	overlay.registry = registry
	get_root().add_child(overlay)
	await _capture("21_mystic_wave_fade_cooldown30")
	overlay.queue_free()
	state.reset_round()
	registry.get_instance("smasher_skill_state").cooldowns.clear()
	deps["dash_state"].refill_tokens()
	battle.set("player_pos", Vector2(100, 700))
	battle.set("player_speed", 0.0)
	battle.set("special_gauge", 500.0)
	await _tick()
	await _double_tap()
	for index in range(47):
		await _tick()
	var glide_tokens_before: int = deps["dash_state"].token_state.dash_tokens
	await _tick({"right_pressed": true})
	await _tick()
	await create_timer(0.12).timeout
	print("NR-QA glide input phase=%s gap=%s tokens=%s" % [state.state, Time.get_ticks_msec() - state._first_tap_msec_right, deps["dash_state"].token_state.get_snapshot()])
	await _tick({"right_pressed": true})
	for index in range(8):
		await _tick({"left_pressed": true, "direction": -1.0, "up_pressed": true})
		await create_timer(0.017).timeout
	if state._glide_speed <= 0.0 or deps["dash_state"].token_state.dash_tokens != glide_tokens_before - 1:
		_fail("glide must keep sliding against opposite input after consuming one token: phase=%s pos=%s speed=%s token=%s" % [state.state, battle.get("player_pos"), state._glide_speed, deps["dash_state"].token_state.get_snapshot()])
		return
	print("NR-QA glide pos=%s speed=%s token=%s samples=%s" % [battle.get("player_pos"), state._glide_speed, deps["dash_state"].token_state.dash_tokens, state.afterimage.get_sample_count()])
	await _capture("22_glide_slide")
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=4 mystic_glide root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_void_hold() -> void:
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var void_state: Object = deps["smasher_void_phantom_state"]
	reader.snapshot = {"down_pressed": true, "action_pressed": true, "mouse_left_pressed": true}
	var context := {"current_msec": Time.get_ticks_msec(), "special_gauge": battle.get("special_gauge"),
		"ball_active": true, "waiting_for_serve": false, "selected_character_type": "smasher",
		"player_pos": battle.get("player_pos"), "player_paddle_size": Vector2(155, 50),
		"ball_size": 28.0, "ball_pos": battle.get("ball_pos")}
	var scene: Dictionary = void_state.try_launch_on_player_hit(Vector2(5, -16), context, deps)
	if not bool(scene.get("launched", false)) or not void_state.is_player_control_locked():
		_fail("production Void Phantom must enter the charge control lock")
		return
	battle.set("special_gauge", scene["special_gauge"])
	var before := float(battle.get("special_gauge"))
	var motion := FrameMotion.new()
	for index in range(20):
		await _tick({"up_pressed": index % 2 == 0, "down_pressed": index % 2 != 0})
		if not void_state.is_player_control_locked() or not state.is_flying() or state.offset_y != 350.0 or battle.get("player_pos").y != 350.0:
			_fail("Void Phantom charge must keep FLY350 on every locked frame")
			return
		motion.apply_smasher_void_phantom_charge(scene, 1.0, context, deps)
		battle.set("ball_pos", scene["ball_pos"])
		battle.set("ball_vel", scene["ball_vel"])
		await create_timer(0.017).timeout
	var drain := before - float(battle.get("special_gauge"))
	if not is_zero_approx(drain):
		_fail("Void Phantom charge must preserve flight gauge")
		return
	print("NR-QA void_hold lock=%s phase=%s offset=%s drain20=%s" % [void_state.is_player_control_locked(), state.state, state.offset_y, drain])
	await _capture("18_fly_void_charge_hold")
	void_state.apply_charge_ball_motion(40.0, context, deps)
	void_state.reset()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 void_hold root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_throw() -> void:
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	var runtime: Object = registry.get_instance("active_item_runtime")
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	battle.set("active_item_slots", [runtime.item_catalog.build_item_by_name("grenade")])
	if not runtime.use_slot(0, battle, registry) or not runtime.is_player_control_locked():
		_fail("production grenade slot must enter the throw control lock")
		return
	var before := float(battle.get("special_gauge"))
	for index in range(12):
		await _tick({"up_pressed": true})
		if not runtime.is_player_control_locked() or not state.is_flying() or state.offset_y != 350.0 or battle.get("player_pos").y != 350.0:
			_fail("throw pose must keep FLY350 on every locked frame")
			return
		await create_timer(0.017).timeout
	var drain := before - float(battle.get("special_gauge"))
	if not is_zero_approx(drain):
		_fail("throw pose must preserve flight gauge")
		return
	var pose: Dictionary = runtime.throw_controller.get_actor_draw_context()
	print("NR-QA throw slot_used=true lock=%s phase=%s offset=%s drain12=%s pose_active=%s progress=%s" %
		[runtime.is_player_control_locked(), state.state, state.offset_y, drain, pose.get("active_item_throw_windup_active"), pose.get("active_item_throw_windup_progress")])
	await _capture("17_fly_throw_hold")
	runtime.throw_controller.pending_throws.clear()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 throw root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_shadow() -> void:
	# Keep the floor shadow away from the centered bottom item slots.
	battle.set("player_pos", Vector2(500.0, 700.0))
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	if not state.is_flying() or state.offset_y != 350.0 or battle.get("player_pos").y != 350.0:
		_fail("ground shadow capture requires physical FLY350")
		return
	var drawer: Object = registry.get_instance("pillar_orb_drawer")
	var original_helper: Object = drawer.shape_helper
	var probe := ShadowProbe.new()
	drawer.shape_helper = probe
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var shadow_off := get_root().get_texture().get_image()
	probe.enabled = true
	await _capture("14_fly_ground_shadow")
	var shadow_on := get_root().get_texture().get_image()
	var darker_pixels := 0
	var pixel_bounds := Rect2i()
	for pixel_y in range(665, 706):
		for pixel_x in range(465, 640):
			var before := shadow_off.get_pixel(pixel_x, pixel_y)
			var after := shadow_on.get_pixel(pixel_x, pixel_y)
			if before.r - after.r > 0.002 and before.g - after.g > 0.002 and before.b - after.b > 0.002:
				var pixel := Rect2i(pixel_x, pixel_y, 1, 1)
				pixel_bounds = pixel if darker_pixels == 0 else pixel_bounds.merge(pixel)
				darker_pixels += 1
	print("NR-QA shadow rect=%s darker_pixels=%s screen_bounds=%s" % [probe.last_rect, darker_pixels, pixel_bounds])
	drawer.shape_helper = original_helper
	if darker_pixels == 0 or not is_equal_approx(probe.last_rect.position.y, 744.0):
		_fail("floor shadow must reach the real framebuffer at floor y=744")
		return
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 shadow root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_seal() -> void:
	var plasma: Object = registry.get_instance("smasher_plasma_state")
	for index in range(61):
		await _tick({"up_pressed": true})
	if state.is_airborne() or not plasma.is_charging() or float(battle.get("special_gauge")) >= 500.0:
		_fail("ground plasma charge must work while Nimbus is equipped")
		return
	var overlay := LockOverlay.new()
	overlay.config = config
	overlay.battle = battle
	overlay.registry = registry
	overlay.z_index = 100
	get_root().add_child(overlay)
	print("NR-QA seal ground plasma_charging=%s charge_frames=%s" % [plasma.is_charging(), plasma.charge_time_frames])
	await _capture("12_ground_plasma_unsealed")
	plasma.reset()
	battle.set("special_gauge", 500.0)
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	if not state.is_flying() or plasma.is_charging():
		_fail("FLY must seal plasma")
		return
	overlay.queue_redraw()
	print("NR-QA seal fly airborne=%s plasma_charging=%s" % [state.is_airborne(), plasma.is_charging()])
	await _capture("13_fly_skills_sealed")
	overlay.queue_free()
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=2 seal root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_speed() -> void:
	battle.set("player_pos", Vector2(0.0, 700.0))
	battle.set("player_speed", 0.0)
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	var last_step := 0.0
	for index in range(80):
		if float(battle.get("player_pos").x) >= 520.0:
			break
		var old_x := float(battle.get("player_pos").x)
		await _tick({"direction": 1.0, "right_pressed": true})
		last_step = float(battle.get("player_pos").x) - old_x
		await create_timer(1.0 / 60.0).timeout
	if not state.is_flying() or float(battle.get("player_pos").x) < 520.0 or not is_equal_approx(last_step, 10.8) or state.afterimage.get_sample_count() != 4:
		_fail("speed flight must move 10.8px/frame with four trail samples")
		return
	print("NR-QA speed last_step=%.6f velocity=%s trail_samples=%s" % [last_step, battle.get("player_speed"), state.afterimage.get_sample_count()])
	await _capture("09_fly_speed_80_trail4")
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=1 speed root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _run_rev1() -> void:
	config.equipped_skills = ["nimbus_ride", "smasher_wheel", "plasma", "warp_gate", "cleanse"]
	await _double_tap()
	for index in range(47):
		await _tick()
	for index in range(10):
		await _tick({"up_pressed": true})
	await _tick({"left_pressed": true, "direction": -1.0})
	await _tick({"up_pressed": true})
	await _tick({"right_pressed": true, "direction": 1.0})
	var wheel: Object = registry.get_instance("smasher_wheel_state")
	if not wheel.is_active() or state.offset_y < 200.0:
		_fail("airborne wheel command failed")
		return
	print("NR-QA rev1 wheel_active=%s offset=%s physical_y=%s" % [wheel.is_active(), state.offset_y, battle.get("player_pos").y])
	var power: Object = deps["power_state"]
	if not power.is_freeze_active():
		_fail("real wheel cinematic freeze did not start")
		return
	# Advance the production freeze/effect owners while gameplay remains frozen.
	# Capture the airborne spin immediately after the cut-in, with physical y held.
	for index in range(100):
		power.update_freeze(1.0 / 60.0, 1.65)
		power.update_effects(1.0, battle.get("ball_pos"), true, 28.0)
		battle.request_battle_redraw()
		battle._flush_battle_redraw_request()
		await process_frame
	if power.is_freeze_active() or power.is_parabola_active():
		_fail("cinematic expiry must not launch power smash")
		return
	var icon_overlay := IconOverlay.new()
	icon_overlay.prepare()
	icon_overlay.z_index = 100
	get_root().add_child(icon_overlay)
	await _capture("07_airborne_wheel")
	icon_overlay.queue_free()
	wheel.reset_round()
	battle.set("special_gauge", 500.0)
	for index in range(37):
		await _tick({"up_pressed": true})
	var status: Object = registry.get_instance("status_effect_state")
	status.apply_status("player", "stun", 120.0, {}, "nimbus_rev1_qa")
	for index in range(3):
		await _tick()
	if int(state.state) != 3 or not is_equal_approx(float(battle.get("player_pos").y), 422.0):
		_fail("stun must be falling at y=422 after three frames")
		return
	print("NR-QA rev1 shared_stun=%s land_frame=3 physical_y=%s" % [status.has_status("player", "stun"), battle.get("player_pos").y])
	await _capture("08_airborne_stun_fall")
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=2 rev1 root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)

# NR-FX-1 (2026-09-14): 잔상이 캐릭터 분신이 아니라 구름 퍼프 궤적으로 남는지 실창
# 2장 — FLY 횡이동 중 궤적 / 반사 직후 소비 연기. 프리웜 캐시 여부도 값으로 남긴다.
func _run_fx1() -> void:
	var cloud_cached: bool = ActorRenderer._nimbus_cloud_texture != null
	var load_count_before: int = CloudSource.get_cloud_texture_load_count_for_tests()
	print("NR-FX1 boot cloud_texture_cached=%s load_count=%d" % [cloud_cached, load_count_before])
	if not cloud_cached:
		_fail("boot prewarm did not cache the nimbus cloud trail texture")
		return
	await _double_tap()
	for index in range(23):
		await _tick({"direction": 1.0, "right_pressed": true})
	for index in range(24):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	for index in range(40):
		await _tick({"direction": -1.0, "left_pressed": true})
	await _capture("10_fx1_cloud_trail_moving")
	var collision_context: Dictionary = state.get_ball_collision_context().duplicate()
	var entries: Array = collision_context["warp_gate_afterimage_rects"]
	if entries.is_empty():
		_fail("fx1 flight did not leave trail entries")
		return
	var ball_center: Vector2 = entries[0]["rect"].get_center()
	collision_context.merge({"player_pos": battle.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0),
		"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0,
		"selected_character_type": "smasher", "ball_size": 28.0}, true)
	var hit: Dictionary = Detector.new().check_paddles(ball_center, Vector2(0.0, 12.0), 28.0, collision_context)
	hit["is_player"] = true
	var ball_scene := {"ball_pos": ball_center, "ball_vel": Vector2(0.0, 12.0), "special_gauge": 100.0, "ball_impact_boost": 1.0}
	Processor.new()._process_paddle(hit, ball_scene, collision_context, deps, {})
	battle.set("ball_pos", ball_scene["ball_pos"])
	battle.set("ball_vel", ball_scene["ball_vel"])
	print("NR-FX1 reflection source=%s vy=%s samples=%s smoke=%s" % [hit.get("warp_gate_afterimage_source"), ball_scene["ball_vel"].y, state.afterimage.get_sample_count(), state.afterimage.get_smoke_puffs().size()])
	await _capture("11_fx1_reflection_smoke")
	var load_count_after: int = CloudSource.get_cloud_texture_load_count_for_tests()
	print("NR-FX1 flight load_count_before=%d after=%d" % [load_count_before, load_count_after])
	if load_count_after != load_count_before:
		_fail("cloud trail texture was loaded during flight frames")
		return
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=2 fx1 root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)

# NR-FX-2 rev1 (2026-09-14): 도약 3막 실창 3장 — 흡입 0.15초 / 버스트 0.35초 / 잔여
# 0.7초. 부트가 붙인 host 를 값으로 확인하고, 각 캡처는 host modulate 알파 0 으로
# 같은 프레임의 OFF 판을 찍어 강한 임계(휘도 ≥ 0.62) 픽셀 델타를 단언한다(GRT-047).
# LAUNCH 틱마다 host.sync 비용(usec)을 모아 콜드 1프레임 제외 최대/평균을 보고한다.
const FX2_STRONG_LUMA := 0.62
# 실측(2026-09-14, 격리 게이트 트리 Vulkan, 3회): 235 / 1620~1657 / 1116~1129. 하한은 실측의 약 절반.
const FX2_MIN_DELTA := {"14_fx2_intake_0150ms": 120, "15_fx2_burst_0350ms": 700, "16_fx2_residue_0700ms": 500}
const FX2_MAX_SYNC_USEC := 100

func _run_fx2() -> void:
	var host: Node = LaunchPresentation.find_host(battle)
	if host == null or not host.has_method("get_debug_status") or not bool(host.get_debug_status().get("children_built", false)):
		_fail("boot prewarm did not attach a built nimbus launch fx host")
		return
	var boot_status: Dictionary = host.get_debug_status()
	print("NR-FX2 boot host=%s built=%s clip_ok=%s interp_off=%s intake=%d burst=%d material_build_count=%d visible=%s" % [host.name, boot_status["children_built"], boot_status["playfield_clip_ok"], boot_status["interpolation_off"], boot_status["intake_amount"], boot_status["burst_amount"], host.get_script().get_material_build_count_for_tests(), host.visible])
	if not bool(boot_status["playfield_clip_ok"]) or not bool(boot_status["interpolation_off"]) or host.visible:
		_fail("launch fx host boot contract (clip / interpolation / hidden) failed")
		return
	var sync_usecs: Array[int] = []
	var build_count_before: int = host.get_script().get_material_build_count_for_tests()
	# 서브 표시 글로우(중앙 하단, 맥동)가 ROI 에 들어오지 않게 왼쪽에서 도약한다.
	battle.set("player_pos", Vector2(100.0, 700.0))
	battle.set("player_speed", 0.0)
	await _double_tap()
	if int(state.state) != 1:
		_fail("double tap did not enter LAUNCH")
		return
	var launch_ticks := 0
	# 상태(launch_t)는 틱 단위, GPU 파티클은 실시간이다. QA 틱은 프레임당 1회라 프레임
	# 페이싱이 흔들리면 두 시계가 벌어진다(GRT-002). 캡처 시점은 틱 상한 + 실시간
	# 하한으로 잡는다: 흡입 = 도약 뒤 ≥0.12초(단 launch_t < 0.25 안), 버스트 = 발화 뒤
	# ≥0.13초, 잔여 = 발화 뒤 ≥0.44초(단 LAUNCH 안).
	var launch_started_msec: int = Time.get_ticks_msec()
	var burst_fired_msec: int = -1
	var plan: Array = [
		{"label": "14_fx2_intake_0150ms", "min_real_msec": 120, "max_ticks": 11, "since": "launch"},
		{"label": "15_fx2_burst_0350ms", "min_real_msec": 130, "max_ticks": 46, "since": "burst"},
		{"label": "16_fx2_residue_0700ms", "min_real_msec": 440, "max_ticks": 46, "since": "burst"},
	]
	for step in plan:
		while true:
			var since_msec: int = launch_started_msec
			if str(step["since"]) == "burst":
				if burst_fired_msec < 0:
					await _tick()
					launch_ticks += 1
					sync_usecs.append(int(host.get_debug_status()["last_sync_usec"]))
					if int(host.get_debug_status()["burst_restart_count"]) >= 1:
						burst_fired_msec = Time.get_ticks_msec()
					continue
				since_msec = burst_fired_msec
			if launch_ticks >= int(step["max_ticks"]) or Time.get_ticks_msec() - since_msec >= int(step["min_real_msec"]):
				break
			await _tick()
			launch_ticks += 1
			sync_usecs.append(int(host.get_debug_status()["last_sync_usec"]))
		var status: Dictionary = host.get_debug_status()
		var real_since_launch: int = Time.get_ticks_msec() - launch_started_msec
		var real_since_burst: int = (Time.get_ticks_msec() - burst_fired_msec) if burst_fired_msec >= 0 else -1
		print("NR-FX2 %s ticks=%d real_since_launch=%dms real_since_burst=%dms launch_t=%.3f offset=%.1f host_visible=%s intake_emitting=%s burst_emitting=%s burst_restarts=%d anchor_y=%.1f intake_anchor=%s burst_anchor=%s" % [step["label"], launch_ticks, real_since_launch, real_since_burst, state.launch_t, state.offset_y, host.visible, status["intake_emitting"], status["burst_emitting"], status["burst_restart_count"], status["anchor_y"], status["intake_anchor"], status["burst_anchor"]])
		if not host.visible:
			_fail("launch fx host must be visible during LAUNCH at %s" % step["label"])
			return
		if not await _capture_fx2_delta(str(step["label"]), host):
			return
	var status_after: Dictionary = host.get_debug_status()
	if int(status_after["burst_restart_count"]) != 1 or bool(status_after["intake_emitting"]):
		_fail("burst must fire exactly once and intake must be off at 0.7s (restarts=%d intake=%s)" % [status_after["burst_restart_count"], status_after["intake_emitting"]])
		return
	while int(state.state) == 1:
		await _tick()
		launch_ticks += 1
		sync_usecs.append(int(host.get_debug_status()["last_sync_usec"]))
	if host.visible or int(host.get_debug_status()["burst_restart_count"]) != 1:
		_fail("host must hide after LAUNCH with a single burst (visible=%s)" % host.visible)
		return
	var max_usec := 0
	var sum_usec := 0
	for index in range(1, sync_usecs.size()):
		max_usec = maxi(max_usec, sync_usecs[index])
		sum_usec += sync_usecs[index]
	var avg_usec: float = float(sum_usec) / maxf(1.0, float(sync_usecs.size() - 1))
	print("NR-FX2 sync_cost launch_ticks=%d cold_first=%dus max=%dus avg=%.1fus material_build_delta=%d" % [launch_ticks, sync_usecs[0] if not sync_usecs.is_empty() else -1, max_usec, avg_usec, host.get_script().get_material_build_count_for_tests() - build_count_before])
	if max_usec > FX2_MAX_SYNC_USEC or host.get_script().get_material_build_count_for_tests() != build_count_before:
		_fail("launch fx sync cost / material build contract failed (max=%dus)" % max_usec)
		return
	state.reset_round()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_nimbus_ride_windowed_qa: ok captures=3 fx2 root=760x750 content_scale=DISABLED")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)

func _capture_fx2_delta(label: String, host: Node) -> bool:
	var on_image: Image = await _capture(label)
	if on_image == null:
		return false
	host.modulate = Color(1.0, 1.0, 1.0, 0.0)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var off_image: Image = get_root().get_texture().get_image()
	host.modulate = Color.WHITE
	if off_image == null or off_image.save_png(OUTPUT + label + "_off.png") != OK:
		_fail("off capture failed: " + label)
		return false
	var anchor: Vector2 = state.get_actor_draw_context()["cloud_anchor"]
	var floor_y: float = anchor.y + state.offset_y
	var roi_game := Rect2(anchor.x - 120.0, floor_y - 130.0, 240.0, 132.0)
	var render_scale: float = host.scale.x
	var roi := Rect2(host.position + roi_game.position * render_scale, roi_game.size * render_scale)
	var on_count: int = _count_strong_pixels(on_image, roi)
	var off_count: int = _count_strong_pixels(off_image, roi)
	var delta: int = on_count - off_count
	print("NR-FX2 delta %s roi=%s strong_on=%d strong_off=%d delta=%d min=%d" % [label, roi, on_count, off_count, delta, FX2_MIN_DELTA[label]])
	if delta < int(FX2_MIN_DELTA[label]):
		_fail("strong pixel delta below threshold at %s (delta=%d)" % [label, delta])
		return false
	return true

func _count_strong_pixels(image: Image, roi: Rect2) -> int:
	var count := 0
	var x0: int = maxi(0, int(floor(roi.position.x)))
	var y0: int = maxi(0, int(floor(roi.position.y)))
	var x1: int = mini(image.get_width(), int(ceil(roi.end.x)))
	var y1: int = mini(image.get_height(), int(ceil(roi.end.y)))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c: Color = image.get_pixel(x, y)
			if c.get_luminance() >= FX2_STRONG_LUMA:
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
	await create_timer(0.12).timeout
	await _tick({"down_pressed": true})

func _capture(label: String) -> Image:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	var output := NR8_OUTPUT if "--nimbus-nr8" in OS.get_cmdline_user_args() else OUTPUT
	if capture.get_size() != Vector2i(760, 750) or capture.save_png(output + label + ".png") != OK:
		_fail("capture size/save failed: " + label)
		return null
	print("NR-QA %s physical_pos=%s offset=%s state=%s gauge=%s samples=%s" % [label, battle.get("player_pos"), state.offset_y, state.state, battle.get("special_gauge"), state.afterimage.get_sample_count()])
	return capture

func _fail(message: String) -> void:
	push_error("NR-QA " + message)
	quit(1)
