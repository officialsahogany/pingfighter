extends SceneTree

const Controller := preload("res://scripts/characters/smasher_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const OrbSlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const CloudSource := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")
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
	var config: Object
	var battle: Object
	var registry: Object
	var renderer := Tooltip.new()
	func _draw() -> void:
		var view_size := Vector2(760.0, 750.0)
		var scene_context: Dictionary = registry.get_instance("battle_draw_context").build_pillar_scene_context(battle, view_size, {}, 0.0)
		var hover: Dictionary = renderer._build_hover_context(self, registry, view_size, {}, scene_context)
		for index in range(2):
			var skill_id := "plasma" if index == 0 else "warp_gate"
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
	if "--cloud-rev4" in OS.get_cmdline_user_args():
		await call("_run_cloud_rev4")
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

func _capture(label: String) -> void:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != Vector2i(760, 750) or capture.save_png(OUTPUT + label + ".png") != OK:
		_fail("capture size/save failed: " + label)
		return
	print("NR-QA %s physical_pos=%s offset=%s state=%s gauge=%s samples=%s" % [label, battle.get("player_pos"), state.offset_y, state.state, battle.get("special_gauge"), state.afterimage.get_sample_count()])

func _fail(message: String) -> void:
	push_error("NR-QA " + message)
	quit(1)
