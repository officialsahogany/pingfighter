extends SceneTree

# 한미량 구름 서핑 활주 windowed QA (2026-09-20).
# Boots the real Stage 1 battle at 760x750 with 한미량 selected, then forks the
# shared dash state (smasher_dash_state.motion_state) so the production draw path
# (draw ctx -> stage1_player_sprite_renderer) renders the surf-dash entry (0%)
# and hold (80%) cells for both directions in the actual Vulkan frame.
# Env: SMASHER_SURF_DASH_QA_OUTPUT = absolute output directory.

var battle: Node
var registry: Object
var _output: String = OS.get_environment("SMASHER_SURF_DASH_QA_OUTPUT")
var _records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("SMASHER_SURF_DASH_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = Vector2i(760, 750)
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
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
	battle.set("player_pos", Vector2(float(battle.get("playfield_width")) * 0.5 - 77.5, float(battle.get("player_pos").y)))
	battle.set("player_speed", 0.0)
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(600.0, 220.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().size = Vector2i(760, 750)
	for index in range(12):
		await process_frame
	if not await _capture("idle", "hanmiryang_rear_cloud_idle_"):
		return
	var dash_facade: Object = registry.get_instance("smasher_dash_state")
	if dash_facade == null:
		_fail("smasher_dash_state missing")
		return
	var dash_state: Object = dash_facade.motion_state
	dash_state.dash_active = true
	dash_state.dash_direction = -1.0
	dash_state.dash_timer = 15.0
	dash_state.dash_elapsed_frames = 0.0
	battle.set("player_speed", -6.0)
	if not await _capture("dash_surf_left_entry", "hanmiryang_rear_cloud_dash_surf_left_"):
		return
	dash_state.dash_timer = 3.0
	dash_state.dash_elapsed_frames = 12.0
	if not await _capture("dash_surf_left_hold", "hanmiryang_rear_cloud_dash_surf_left_"):
		return
	if not _last_region_is_final_cell("left"):
		return
	dash_state.dash_direction = 1.0
	dash_state.dash_timer = 15.0
	dash_state.dash_elapsed_frames = 0.0
	battle.set("player_speed", 6.0)
	if not await _capture("dash_surf_right_entry", "hanmiryang_rear_cloud_dash_surf_right_"):
		return
	dash_state.dash_timer = 3.0
	dash_state.dash_elapsed_frames = 12.0
	if not await _capture("dash_surf_right_hold", "hanmiryang_rear_cloud_dash_surf_right_"):
		return
	if not _last_region_is_final_cell("right"):
		return
	# 활주 후딜 복귀(2026-09-20): 활주가 끝나고 후딜이 도는 동안 전용 복귀 시트(서핑 홀드 →
	# 정면 서기)를 0→7 순재생한다. 후딜 진행 0 / 0.4 / 0.9 에서 각각 0 셀 / 중간 셀 / 마지막 셀(480,160).
	dash_state.dash_active = false
	dash_state.dash_timer = 0.0
	dash_state.dash_elapsed_frames = 0.0
	dash_state.dash_recovery_total_frames = 42.0
	dash_state.dash_stun_timer = 42.0
	battle.set("player_speed", 0.0)
	if not await _capture("dash_recovery_start", "hanmiryang_rear_cloud_dash_recover_right_"):
		return
	var start_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not start_region.begins_with("[P: (0.0, 0.0)"):
		_fail("recovery must start at the recover sheet's first cell (0,0), got %s" % start_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.6
	if not await _capture("dash_recovery_mid", "hanmiryang_rear_cloud_dash_recover_right_"):
		return
	var mid_region: String = str(_records[_records.size() - 1].get("region", ""))
	if mid_region.begins_with("[P: (480.0, 160.0)") or mid_region.begins_with("[P: (0.0, 0.0)"):
		_fail("mid recovery must show an intermediate recover cell, got %s" % mid_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.1
	if not await _capture("dash_recovery_end", "hanmiryang_rear_cloud_dash_recover_right_"):
		return
	if not _last_region_is_final_cell("recovery-end"):
		return
	dash_facade.reset_round()
	battle.set("player_speed", 0.0)
	if not await _capture("idle_after_dash", "hanmiryang_rear_cloud_idle_"):
		return
	var file := FileAccess.open(_output.path_join("runtime_frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_records, "\t"))
	file.close()
	registry = null
	battle = null
	print("smasher_surf_dash_windowed_qa: ok captures=%d root=760x750" % _records.size())
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _last_region_is_final_cell(direction: String) -> bool:
	var hold_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not hold_region.begins_with("[P: (480.0, 160.0)"):
		_fail("late %s dash must hold the final surf cell (480,160), got %s" % [direction, hold_region])
		return false
	return true


func _capture(label: String, expected_prefix: String) -> bool:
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
	_records.append({"leg": label, "source": path, "region": str(drawn.get("region")), "dest": str(drawn.get("dest_rect"))})
	print("SMASHER_SURF_CAPTURE %s source=%s region=%s" % [label, path.get_file(), str(drawn.get("region"))])
	return true


func _fail(message: String) -> void:
	push_error("SMASHER-SURF-QA " + message)
	quit(1)
