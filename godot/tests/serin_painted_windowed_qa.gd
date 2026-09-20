extends SceneTree

# Serin (viper runtime) painted realign windowed QA (2026-09-19).
# Boots the real Stage 1 battle at 760x750 with Serin selected, then captures
# the production render for idle, both walk directions, hit poses, hover and the
# marshal / blade-motion skill poses, plus a left/right/center
# hit so the painted sheets are judged in the actual Vulkan frame, not a montage.
# Env: SERIN_PAINTED_QA_OUTPUT = absolute output directory.

const Controller := preload("res://scripts/characters/viper_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")

class Reader:
	extends RefCounted
	var snapshot: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return snapshot


var battle: Node
var registry: Object
var reader := Reader.new()
var controller := Controller.new()
var applier := ResultApplier.new()
var deps: Dictionary
var controls: Dictionary
var frame := 0
var _output: String = OS.get_environment("SERIN_PAINTED_QA_OUTPUT")
var _records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("SERIN_PAINTED_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = Vector2i(760, 750)
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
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
	deps = DepsBuilder.new().build_deps(registry, "viper")
	deps["input_reader"] = reader
	deps["dash_input_reader"] = reader
	controls = DepsBuilder.new().build_config("viper", battle)
	battle.set("player_pos", Vector2(float(battle.get("playfield_width")) * 0.5 - 77.5, float(battle.get("player_pos").y)))
	battle.set("player_speed", 0.0)
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(600.0, 220.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().size = Vector2i(760, 750)
	for index in range(12):
		await _tick()
	if not await _capture("idle"):
		return
	for index in range(14):
		await _tick({"direction": -1.0, "left_pressed": true})
	if not await _capture("run_left"):
		return
	for index in range(28):
		await _tick({"direction": 1.0, "right_pressed": true})
	if not await _capture("run_right"):
		return
	for index in range(10):
		await _tick()
	# Force a left-side hit pose through the production animation state.
	var animation: Object = registry.get_instance("actor_animation_state")
	if animation == null or not animation.has_method("trigger_player_hit"):
		_fail("actor_animation_state missing trigger_player_hit")
		return
	animation.player_state.trigger_hit(-0.8, true, 0.36, 1.0, 3, 8)
	await _tick()
	if not await _capture("attack_left"):
		return
	animation.reset()
	animation.player_state.trigger_hit(0.8, true, 0.36, 1.0, 3, 8)
	await _tick()
	if not await _capture("attack_right"):
		return
	animation.reset()
	# Skill pass (2026-09-19): hover through the production jetpack input, then the
	# marshal / blade-motion phases the context builder maps to wall cling, flying
	# kick, tumble and blade fire. The phases are poked on the production runtime so
	# the draw path (context builder -> sprite renderer) is the real one.
	for index in range(18):
		await _tick({"jetpack_pressed": true})
	if not await _capture("hover"):
		return
	# Feedback 2026-09-20: hovering while moving left must draw the LEFT hover
	# sheet (the v1 left sheet faced right, so the picker looked broken).
	for index in range(6):
		await _tick({"jetpack_pressed": true, "direction": -1.0, "left_pressed": true})
	if not await _capture("hover_left", "serin_rear_hover_left_"):
		return
	for index in range(6):
		await _tick({"jetpack_pressed": true, "direction": 1.0, "right_pressed": true})
	if not await _capture("hover_right", "serin_rear_hover_right_"):
		return
	for index in range(40):
		await _tick()
	var skill_runtime: Object = registry.get_instance("viper_skill_runtime")
	if skill_runtime == null:
		_fail("viper_skill_runtime missing")
		return
	# The marshal / blade arcs own the drawn position; anchor them on the live
	# player position so the poses render inside the playfield.
	var anchor_pos: Vector2 = battle.get("player_pos")
	skill_runtime.marshal_start_pos = anchor_pos
	skill_runtime.marshal_visual_pos = anchor_pos
	skill_runtime.marshal_wall_pos = anchor_pos
	skill_runtime.blade_motion_pos = anchor_pos
	skill_runtime.marshal_active = true
	skill_runtime.marshal_wall_side = -1
	skill_runtime.marshal_phase = 1
	await _tick()
	battle.set("player_pos", anchor_pos)
	if not await _capture("wall_cling"):
		return
	# Phase 2 (kick) resolves within a controller tick when no kick target exists,
	# so the kick pose is captured straight from the poked state (draw only).
	skill_runtime.marshal_active = true
	skill_runtime.marshal_wall_side = -1
	skill_runtime.marshal_phase = 2
	if not await _capture("flying_kick"):
		return
	skill_runtime.marshal_active = true
	skill_runtime.marshal_wall_side = -1
	skill_runtime.marshal_phase = 0
	skill_runtime.marshal_visual_pos = anchor_pos
	await _tick()
	battle.set("player_pos", anchor_pos)
	if not await _capture("wall_flight"):
		return
	skill_runtime.marshal_active = false
	skill_runtime.marshal_phase = 0
	skill_runtime.marshal_wall_side = 0
	battle.set("player_pos", anchor_pos)
	skill_runtime.blade_motion_active = true
	skill_runtime.blade_motion_phase = 0
	skill_runtime.blade_motion_pos = anchor_pos
	await _tick()
	battle.set("player_pos", anchor_pos)
	# The runtime spins the tumble sprite itself (player_sprite_rotation_degrees =
	# blade_spin_angle), so the sheet must be a stable centered ball and the
	# production draw must actually carry the angle (feedback 2026-09-20 v3).
	skill_runtime.blade_motion_active = true
	skill_runtime.blade_motion_phase = 0
	skill_runtime.blade_spin_angle = PI / 3.0
	if not await _capture("tumble"):
		return
	var tumble_angle: float = float(_records[_records.size() - 1].get("angle_degrees", 0.0))
	if absf(tumble_angle - 60.0) > 0.5:
		_fail("tumble draw did not carry the runtime spin angle: %.2f" % tumble_angle)
		return
	skill_runtime.blade_motion_phase = 2
	skill_runtime.blade_motion_pos = anchor_pos
	await _tick()
	battle.set("player_pos", anchor_pos)
	if not await _capture("blade_fire"):
		return
	skill_runtime.blade_motion_active = false
	skill_runtime.blade_motion_phase = 0
	battle.set("player_pos", anchor_pos)
	await _tick()
	# 월담야습 좌클릭 검기 = 칼 휘두르기 시트(발차기 아님, 2026-09-20). 포즈만 포크해 그린다.
	var wall_leap: Object = skill_runtime.wall_leap_state
	wall_leap.state = wall_leap.STATE_SLASH
	wall_leap.current_pos = anchor_pos
	wall_leap.facing_dir = -1
	wall_leap.slash_presentation_active = true
	wall_leap.slash_animation_elapsed_seconds = wall_leap.SLASH_FRAME_SECONDS * 3.0
	if not await _capture("wall_leap_slash_left", "serin_rear_slash_left_"):
		return
	wall_leap.facing_dir = 1
	if not await _capture("wall_leap_slash_right", "serin_rear_slash_right_"):
		return
	wall_leap.reset()
	battle.set("player_pos", anchor_pos)
	await _tick()
	# 활주 = 슬라이딩 태클 시트(2026-09-20). 공용 대시 상태를 포크해 진입(0%)과 홀드(80%)를 그린다.
	var dash_facade: Object = registry.get_instance("smasher_dash_state")
	if dash_facade == null:
		_fail("smasher_dash_state (shared dash state) missing")
		return
	var dash_state: Object = dash_facade.motion_state
	dash_state.dash_active = true
	dash_state.dash_direction = -1.0
	dash_state.dash_timer = 15.0
	dash_state.dash_elapsed_frames = 0.0
	battle.set("player_speed", -6.0)
	if not await _capture("dash_slide_left_entry", "serin_rear_dash_slide_left_"):
		return
	dash_state.dash_timer = 3.0
	dash_state.dash_elapsed_frames = 12.0
	if not await _capture("dash_slide_left_hold", "serin_rear_dash_slide_left_"):
		return
	var hold_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not hold_region.begins_with("[P: (480.0, 160.0)"):
		_fail("late dash must hold the final slide cell (480,160), got %s" % hold_region)
		return
	dash_state.dash_direction = 1.0
	battle.set("player_speed", 6.0)
	if not await _capture("dash_slide_right_hold", "serin_rear_dash_slide_right_"):
		return
	# 활주 후딜 복귀(2026-09-20): 후딜 동안 전용 복귀 시트(태클 홀드 → 서기)를 0→7 순재생한다.
	# 후딜 진행 0 / 0.4 / 0.9 에서 0 셀 / 중간 셀 / 마지막 셀(480,160).
	dash_state.dash_active = false
	dash_state.dash_timer = 0.0
	dash_state.dash_elapsed_frames = 0.0
	dash_state.dash_recovery_total_frames = 42.0
	dash_state.dash_stun_timer = 42.0
	battle.set("player_speed", 0.0)
	if not await _capture("dash_recovery_start", "serin_rear_dash_recover_right_"):
		return
	var recovery_start_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not recovery_start_region.begins_with("[P: (0.0, 0.0)"):
		_fail("recovery must start at the recover sheet's first cell (0,0), got %s" % recovery_start_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.6
	if not await _capture("dash_recovery_mid", "serin_rear_dash_recover_right_"):
		return
	var recovery_mid_region: String = str(_records[_records.size() - 1].get("region", ""))
	if recovery_mid_region.begins_with("[P: (480.0, 160.0)") or recovery_mid_region.begins_with("[P: (0.0, 0.0)"):
		_fail("mid recovery must show an intermediate recover cell, got %s" % recovery_mid_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.1
	if not await _capture("dash_recovery_end", "serin_rear_dash_recover_right_"):
		return
	var recovery_end_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not recovery_end_region.begins_with("[P: (480.0, 160.0)"):
		_fail("late recovery must hold the recover sheet's last cell (480,160), got %s" % recovery_end_region)
		return
	dash_facade.reset_round()
	battle.set("player_speed", 0.0)
	await _tick()
	var file := FileAccess.open(_output.path_join("runtime_frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_records, "\t"))
	file.close()
	deps.clear()
	registry = null
	battle = null
	print("serin_painted_windowed_qa: ok captures=%d root=760x750" % _records.size())
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _tick(input: Dictionary = {}) -> void:
	reader.snapshot = input
	var result: Dictionary = controller.update(1.0 / 60.0, frame, battle.get("player_pos"), float(battle.get("player_speed")), controls, deps)
	frame += 1
	applier.apply_player_result(battle, registry, result)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame


func _capture(label: String, expected_prefix: String = "serin_rear_") -> bool:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var drawn: Dictionary = actor.player_renderer.sprite_renderer.get_last_drawn_sprite()
	var texture: Texture2D = drawn.get("texture")
	var path: String = texture.resource_path if texture != null else ""
	if not path.get_file().begins_with(expected_prefix):
		_fail("production rendered the wrong sheet for %s: %s (expected %s*)" % [label, path, expected_prefix])
		return false
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != Vector2i(760, 750) or capture.save_png(_output.path_join(label + ".png")) != OK:
		_fail("capture failed: " + label)
		return false
	_records.append({"leg": label, "source": path, "region": str(drawn.get("region")), "dest": str(drawn.get("dest_rect")), "angle_degrees": float(drawn.get("angle_degrees", 0.0))})
	print("SERIN_CAPTURE %s source=%s" % [label, path.get_file()])
	return true


func _fail(message: String) -> void:
	push_error("SERIN-QA " + message)
	quit(1)
