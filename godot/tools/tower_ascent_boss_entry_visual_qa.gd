extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const ResultScene := preload("res://scenes/stage_clear_result.tscn")
const ResultConfig := preload("res://scripts/core/stage_clear_result_scene_config_builder.gd")
const ResultHandler := preload("res://scripts/ui/stage_clear_result_config_scene_handler.gd")
const TowerAscentBossRegistry := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_registry.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const OUTPUT_DIR := "res://.godot/codex_captures/tower_boss_integration"
const TRANSITION_TIMEOUT_FRAMES := 3600
const SUPPORTED_SLOT_IDS := [
	"floor_02_molewang",
	"floor_02_arachne",
	"floor_03_teddy_bear",
	"floor_03_alice",
	"floor_05_danhong",
	"floor_05_mukhyeon",
	"floor_04_biyeon",
	"floor_04_ure",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("tower boss entry visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("tower boss entry visual QA requires a Vulkan rendering device")
		return
	var slot_id := _get_slot_argument()
	if slot_id not in SUPPORTED_SLOT_IDS:
		_fail("unsupported tower boss slot: %s" % slot_id)
		return
	var registry := TowerAscentBossRegistry.new()
	var slot := registry.get_slot(slot_id)
	var encounter := registry.resolve_battle_encounter(slot_id)
	if str(slot.get("status", "")) != TowerAscentBossRegistry.STATUS_PORTED:
		_fail("tower boss slot is not ported: %s" % slot_id)
		return
	var stage_id := int(encounter.get("stage", 0))
	var variant := str(encounter.get("variant", ""))
	if stage_id not in [2, 3, 4, 5] or variant.is_empty():
		_fail("tower boss slot has no live battle route: %s" % slot_id)
		return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_title("승천탑 보스 전투 진입 QA · %s" % slot_id)
	# Stage 5 validates a Hongryun -> Danhong handoff in the same real field,
	# without making this slice depend on Stage 1's unrelated asset pipeline.
	var boot_stage := stage_id if stage_id in [4, 5] else 1
	var boot_variant := "ponk" if stage_id == 4 else ("hongryun" if stage_id == 5 else "dalji")
	if not _prepare_selection_state(boot_stage, boot_variant):
		_fail("GameSelectionState was unavailable for tower battle entry")
		return
	var main_node: Node = MainScene.instantiate()
	get_root().add_child(main_node)
	# The incremental resource loader needs frame boundaries to harvest its
	# requests. Calling _initialize_battle after an arbitrary 12 frames can
	# enter the legacy synchronous load_all loop before the cache is ready.
	var boot_frames := 0
	while not bool(main_node.call("_is_boot_warmup_finished")) and boot_frames < TRANSITION_TIMEOUT_FRAMES:
		await process_frame
		boot_frames += 1
		if boot_frames % 180 == 0:
			print("[TowerBossEntryVisualQA] boot_frames=%d" % boot_frames)
	if not bool(main_node.call("_is_boot_warmup_finished")):
		_fail("production boot prewarm timed out")
		return
	print("[TowerBossEntryVisualQA] boot_ready frames=%d" % boot_frames)
	_prepare_battle_scene(main_node)
	var gameplay_modules: Object = main_node.get("gameplay_modules")
	var flow_driver: Object = _get_module(main_node, "battle_scene_match_flow_driver")
	var event_driver: Object = _get_module(main_node, "battle_scene_match_event_driver")
	var runtime_prewarm: Object = _get_module(main_node, "battle_boot_resource_prewarm_controller")
	if gameplay_modules == null or flow_driver == null or event_driver == null:
		_fail("tower boss production transition modules were unavailable")
		return
	flow_driver.call(
		"_finish_tower_boss_route",
		encounter,
		gameplay_modules,
		main_node,
		Callable()
	)
	if not bool(event_driver.call("is_stage_transition_loading_active")):
		_fail("tower boss route did not enter the production stage-transition loader")
		return
	var transition_frames := 0
	while (
		bool(event_driver.call("is_stage_transition_loading_active"))
		and transition_frames < TRANSITION_TIMEOUT_FRAMES
	):
		main_node.queue_redraw()
		await process_frame
		transition_frames += 1
		if transition_frames % 180 == 0:
			var runtime_label := "unavailable"
			if runtime_prewarm != null and runtime_prewarm.has_method("get_stage_runtime_prewarm_debug_label"):
				runtime_label = str(runtime_prewarm.get_stage_runtime_prewarm_debug_label(main_node))
			print("[TowerBossEntryVisualQA] transition frame=%d step=%d work_done=%s elapsed=%.3f drawn=%s runtime=%s" % [
				transition_frames,
				int(event_driver.get("_stage_transition_loading_work_step")),
				str(event_driver.get("_stage_transition_loading_work_done")),
				float(event_driver.get("_stage_transition_loading_elapsed_sec")),
				str(event_driver.get("_stage_transition_loading_drawn_once")),
				runtime_label,
			])
	if bool(event_driver.call("is_stage_transition_loading_active")):
		_fail("tower boss production stage-transition loader timed out")
		return
	if int(main_node.get("current_stage")) != stage_id:
		_fail("battle scene did not consume the tower stage route")
		return
	if str(main_node.get("stage_boss_variant")) != variant:
		_fail("battle scene did not consume the tower boss variant route")
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_prepare_battle_scene(main_node)
	for _frame in range(10):
		main_node.queue_redraw()
		await process_frame
	var image := get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("tower boss battle-entry capture was empty")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create tower boss capture directory")
		return
	var output_path := output_dir.path_join("%s_battle_entry.png" % slot_id)
	if image.save_png(output_path) != OK:
		_fail("could not save tower boss battle-entry capture: %s" % output_path)
		return
	print("[TowerBossEntryVisualQA] flag=ON slot=%s boss=%s stage=%d variant=%s transition_frames=%d evidence=%s" % [
		slot_id,
		str(encounter.get("boss_id", "")),
		stage_id,
		variant,
		transition_frames,
		output_path,
	])
	if variant == "mukhyeon":
		await _capture_mukhyeon_skills(main_node, output_dir)
		await _capture_mukhyeon_result(main_node, output_dir)
	elif variant == "danhong":
		await _capture_danhong_skills(main_node, output_dir)
		await _capture_danhong_result(main_node, output_dir)
	elif variant == "biyeon":
		await _capture_biyeon_skills(main_node, output_dir)
		await _capture_biyeon_result(main_node, output_dir)
	elif variant == "ure":
		await _capture_ure_skills(main_node, output_dir)
		await _capture_ure_result(main_node, output_dir)
	print("tower_ascent_boss_entry_visual_qa: ok")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	# This standalone capture does not transition to another shipped scene. Tear
	# down its detached frame-capture host while the battle tree is still stable,
	# then detach the shell script so SceneTree shutdown does not re-enter the
	# production menu-return cache-retention path.
	var recorder: Object = _get_module(main_node, "victory_highlight_recorder")
	if recorder != null and recorder.has_method("release_match_clips"):
		recorder.release_match_clips()
	await process_frame
	if gameplay_modules != null and gameplay_modules.has_method("clear_all"):
		gameplay_modules.clear_all()
	main_node.set_script(null)
	main_node.queue_free()
	for _frame in range(3):
		await process_frame
	quit(0)


func _capture_danhong_skills(main_node: Node, output_dir: String) -> void:
	main_node.set_process(false)
	main_node.set_physics_process(false)
	main_node.set("ball_pos", Vector2(380.0, 410.0))
	main_node.set("ball_vel", Vector2(0.0, -8.0))
	var state: Object = _get_module(main_node, "stage5_hongryun_state")
	state.set_variant("danhong")
	state.reset()
	var context := {"current_stage": 5, "stage_boss_variant": "danhong", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 410.0), "ball_vel": Vector2(0.0, -8.0), "player_pos": main_node.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0)}
	state.danhong.barrier_cooldown = 0.0
	state.danhong.mark_cooldown = 999.0
	state.update(0.0, context, {})
	await _save_danhong_frame(main_node, output_dir, "barrier")
	state.danhong.mark_cooldown = 0.0
	for index in range(7):
		state.update(0.1, context, {})
	await _save_danhong_frame(main_node, output_dir, "warning")
	for index in range(5):
		state.update(0.1, context, {})
	await _save_danhong_frame(main_node, output_dir, "flame")
	state.reset()
	state.danhong.barrier_cooldown = 0.0
	state.danhong.mark_cooldown = 999.0
	state.update(0.0, context, {})
	for index in range(3):
		var x := 760.0 * (0.24 + float(index) * 0.26)
		var hit: Dictionary = state.query_talisman_collision(Vector2(x, 400.0), Vector2(x, 0.0), Vector2(0.0, -400.0), 28.6)
		assert(state.commit_talisman_hit(hit), "Danhong QA must break each actual talisman")
	await _save_danhong_frame(main_node, output_dir, "ritual_broken")
	state.reset_round()
	await _save_danhong_frame(main_node, output_dir, "cleaned")
	var renderer: Object = _get_module(main_node, "stage5_hongryun_actor_renderer")
	renderer.clear_transient_canvas_items()
	assert(not renderer.danhong_renderer.fx_host.visible, "Danhong FX cleanup must hide its host")
	print("[DanhongVisualQA] phases=barrier,warning,flame,ritual_broken,cleaned size=1280x720 renderer=Vulkan")


func _save_danhong_frame(main_node: Node, output_dir: String, phase: String) -> void:
	for frame in range(5):
		main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	assert(capture.save_png(output_dir.path_join("danhong_%s.png" % phase)) == OK)
	print("[DanhongVisualQA] phase=%s capture_size=%s" % [phase, capture.get_size()])


func _capture_danhong_result(main_node: Node, output_dir: String) -> void:
	main_node.set("ball_active", false)
	var loot: Object = _get_module(main_node, "victory_loot_phase_state")
	loot.set("active", true)
	loot.set("elapsed_sec", 2.0)
	loot.set("_current_stage", 5)
	await _save_danhong_frame(main_node, output_dir, "defeat")
	var result_scene: Control = ResultScene.instantiate()
	var data := ResultConfig.new().build_config(7, 0, 5, "viper", {}, {}, main_node, null)
	assert(str(data.get("stage_boss_variant", "")) == "danhong")
	ResultHandler.configure(result_scene, data, Callable())
	main_node.add_child(result_scene)
	result_scene.set("_scroll_phase", "visible")
	result_scene.set("_scroll_timer", 2.0)
	result_scene.set("timer", 2.0)
	result_scene.queue_redraw()
	await _save_danhong_frame(main_node, output_dir, "result")
	assert(str(result_scene.get_meta("stage_boss_variant", "")) == "danhong")
	result_scene.queue_free()
	loot.set("active", false)
	await process_frame


func _capture_biyeon_skills(main_node: Node, output_dir: String) -> void:
	main_node.set_process(false)
	main_node.set_physics_process(false)
	main_node.set("ball_active", true)
	main_node.set("ball_pos", Vector2(380.0, 410.0))
	main_node.set("ball_vel", Vector2(0.0, -8.0))
	var state: Object = _get_module(main_node, "stage4_ponk_skill_state")
	state.set_variant("biyeon")
	state.reset()
	var context := {"current_stage": 4, "stage_boss_variant": "biyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 410.0), "ball_vel": Vector2(0.0, -8.0), "player_pos": main_node.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": main_node.get("boss_pos"), "boss_paddle_size": Vector2(float(main_node.get("boss_paddle_width")), float(main_node.get("boss_hitbox_height")))}
	state.biyeon.wind_cooldown = 0.0
	state.biyeon.blades_cooldown = 999.0
	state.update(0.0, context, {})
	await _save_biyeon_frame(main_node, output_dir, "wind_warning")
	for index in range(11):
		state.update(0.1, context, {})
	await _save_biyeon_frame(main_node, output_dir, "wind_active")
	state.biyeon.blades_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_biyeon_frame(main_node, output_dir, "blade_warning")
	for index in range(17):
		state.update(0.1, context, {})
	await _save_biyeon_frame(main_node, output_dir, "blades")
	state.biyeon.slash_cooldown = 0.0
	state.register_boss_hit(Vector2(0.0, 8.0), context, {})
	await _save_biyeon_frame(main_node, output_dir, "strike")
	state.reset_round()
	await _save_biyeon_frame(main_node, output_dir, "cleaned")
	var renderer: Object = _get_module(main_node, "stage4_actor_renderer")
	renderer.clear_transient_canvas_items()
	assert(not renderer.biyeon_renderer.fx_host.visible)
	print("[BiyeonVisualQA] phases=wind_warning,wind_active,blade_warning,blades,strike,cleaned size=1280x720 renderer=Vulkan")


func _save_biyeon_frame(main_node: Node, output_dir: String, phase: String) -> void:
	for frame in range(5):
		main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	assert(capture.save_png(output_dir.path_join("biyeon_%s.png" % phase)) == OK)
	print("[BiyeonVisualQA] phase=%s capture_size=%s" % [phase, capture.get_size()])


func _capture_biyeon_result(main_node: Node, output_dir: String) -> void:
	main_node.set("ball_active", false)
	var loot: Object = _get_module(main_node, "victory_loot_phase_state")
	loot.set("active", true)
	loot.set("elapsed_sec", 2.0)
	loot.set("_current_stage", 4)
	await _save_biyeon_frame(main_node, output_dir, "defeat")
	var result_scene: Control = ResultScene.instantiate()
	var data := ResultConfig.new().build_config(7, 0, 4, "viper", {}, {}, main_node, null)
	assert(str(data.get("stage_boss_variant", "")) == "biyeon")
	ResultHandler.configure(result_scene, data, Callable())
	main_node.add_child(result_scene)
	result_scene.set("_scroll_phase", "visible")
	result_scene.set("_scroll_timer", 2.0)
	result_scene.set("timer", 2.0)
	result_scene.queue_redraw()
	await _save_biyeon_frame(main_node, output_dir, "result")
	assert(str(result_scene.get_meta("stage_boss_variant", "")) == "biyeon")
	result_scene.queue_free()
	loot.set("active", false)
	await process_frame


func _capture_ure_skills(main_node: Node, output_dir: String) -> void:
	main_node.set_process(false)
	main_node.set_physics_process(false)
	main_node.set("ball_active", true)
	main_node.set("ball_pos", Vector2(380.0, 410.0))
	main_node.set("ball_vel", Vector2(0.0, -8.0))
	var state: Object = _get_module(main_node, "stage4_ponk_skill_state")
	state.set_variant("ure")
	state.reset()
	var context := {"current_stage": 4, "stage_boss_variant": "ure", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 410.0), "ball_vel": Vector2(0.0, -8.0), "player_pos": main_node.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": main_node.get("boss_pos"), "boss_paddle_size": Vector2(float(main_node.get("boss_paddle_width")), float(main_node.get("boss_hitbox_height")))}
	state.ure.thunder_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_ure_frame(main_node, output_dir, "thunder_warning")
	for index in range(21):
		state.update(0.05, context, {})
	await _save_ure_frame(main_node, output_dir, "thunder_strike")
	assert(state.ure.strikes[0]["fired"])
	state.reset_round()
	state.ure.wave_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_ure_frame(main_node, output_dir, "wave_warning")
	for index in range(38):
		state.update(0.05, context, {})
	await _save_ure_frame(main_node, output_dir, "wave_active")
	var hit: Dictionary = state.query_ure_wave_collision(Vector2(380.0, 700.0), Vector2(380.0, 100.0), Vector2(0.0, -8.0), 16.0)
	assert(state.commit_ure_wave_collision(hit))
	await _save_ure_frame(main_node, output_dir, "wave_blocked")
	state.reset_round()
	state.ure.counter_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_ure_frame(main_node, output_dir, "counter_stance")
	state.register_boss_hit(Vector2(0.0, 8.0), context, {})
	await _save_ure_frame(main_node, output_dir, "counter_warning")
	assert(state.ure.strikes.size() == 1)
	state.reset_round()
	state.ure.counter_cooldown = 0.0
	state.update(0.0, context, {})
	for index in range(49):
		state.update(0.05, context, {})
	await _save_ure_frame(main_node, output_dir, "counter_opening")
	assert(state.ure.weakness_remaining > 0.0)
	state.reset_round()
	await _save_ure_frame(main_node, output_dir, "cleaned")
	var renderer: Object = _get_module(main_node, "stage4_actor_renderer")
	renderer.clear_transient_canvas_items()
	assert(not renderer.ure_renderer.fx_host.visible)
	print("[UreVisualQA] skills=3 counterplay=wave_block,avoid_counter cleanup=cleared size=1280x720 renderer=Vulkan")


func _save_ure_frame(main_node: Node, output_dir: String, phase: String) -> void:
	for frame in range(5):
		main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	assert(capture.save_png(output_dir.path_join("ure_%s.png" % phase)) == OK)
	print("[UreVisualQA] phase=%s capture_size=%s" % [phase, capture.get_size()])


func _capture_ure_result(main_node: Node, output_dir: String) -> void:
	main_node.set("ball_active", false)
	var loot: Object = _get_module(main_node, "victory_loot_phase_state")
	loot.set("active", true)
	loot.set("elapsed_sec", 2.0)
	loot.set("_current_stage", 4)
	await _save_ure_frame(main_node, output_dir, "defeat")
	var result_scene: Control = ResultScene.instantiate()
	var data := ResultConfig.new().build_config(7, 0, 4, "viper", {}, {}, main_node, null)
	assert(str(data.get("stage_boss_variant", "")) == "ure")
	ResultHandler.configure(result_scene, data, Callable())
	main_node.add_child(result_scene)
	result_scene.set("_scroll_phase", "visible")
	result_scene.set("_scroll_timer", 2.0)
	result_scene.set("timer", 2.0)
	result_scene.queue_redraw()
	await _save_ure_frame(main_node, output_dir, "result")
	assert(str(result_scene.get_meta("stage_boss_variant", "")) == "ure")
	result_scene.queue_free()
	loot.set("active", false)
	await process_frame


func _capture_mukhyeon_skills(main_node: Node, output_dir: String) -> void:
	main_node.set_process(false)
	main_node.set_physics_process(false)
	main_node.set("ball_active", true)
	main_node.set("ball_pos", Vector2(380.0, 410.0))
	main_node.set("ball_vel", Vector2(0.0, -8.0))
	var state: Object = _get_module(main_node, "stage5_hongryun_state")
	state.set_variant("mukhyeon")
	state.reset()
	var context := {"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 410.0), "ball_vel": Vector2(0.0, -8.0), "player_pos": main_node.get("player_pos"), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": main_node.get("boss_pos"), "boss_paddle_size": Vector2(float(main_node.get("boss_paddle_width")), float(main_node.get("boss_hitbox_height")))}
	state.mukhyeon.portal_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_mukhyeon_frame(main_node, output_dir, "portal_warning")
	for index in range(11):
		state.update(0.1, context, {})
	await _save_mukhyeon_frame(main_node, output_dir, "portal_active")
	var hit: Dictionary = state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16)
	assert(state.commit_mukhyeon_collision(hit))
	main_node.set("ball_pos", hit["ball_pos"])
	await _save_mukhyeon_frame(main_node, output_dir, "portal_used")
	state.reset_round()
	state.mukhyeon.shard_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_mukhyeon_frame(main_node, output_dir, "shard_warning")
	for index in range(19):
		state.update(0.1, context, {})
	await _save_mukhyeon_frame(main_node, output_dir, "shard_active")
	hit = state.query_mukhyeon_collision(Vector2(380, 600), Vector2(380, 100), Vector2(0, -600), 16)
	assert(state.commit_mukhyeon_collision(hit))
	await _save_mukhyeon_frame(main_node, output_dir, "shard_blocked")
	state.reset_round()
	state.mukhyeon.charge_cooldown = 0.0
	state.update(0.0, context, {})
	await _save_mukhyeon_frame(main_node, output_dir, "charge_ready")
	var contact: Dictionary = state.register_boss_paddle_contact(Vector2(0, 10), {}, context)
	assert(is_equal_approx(float(contact.get("stage5_mukhyeon_contact_multiplier", 0.0)), 1.18))
	main_node.set("ball_pos", Vector2(380, 160))
	await _save_mukhyeon_frame(main_node, output_dir, "charged_hit")
	state.reset_round()
	await _save_mukhyeon_frame(main_node, output_dir, "cleaned")
	var renderer: Object = _get_module(main_node, "stage5_hongryun_actor_renderer")
	renderer.clear_transient_canvas_items()
	assert(not renderer.mukhyeon_renderer.fx_host.visible)
	print("[MukhyeonVisualQA] phases=portal_warning,portal_active,portal_used,shard_warning,shard_active,shard_blocked,charge_ready,charged_hit,cleaned size=1280x720 renderer=Vulkan")

func _save_mukhyeon_frame(main_node: Node, output_dir: String, phase: String) -> void:
	for frame in range(5):
		main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	assert(capture.save_png(output_dir.path_join("mukhyeon_%s.png" % phase)) == OK)
	print("[MukhyeonVisualQA] phase=%s capture_size=%s" % [phase, capture.get_size()])


func _capture_mukhyeon_result(main_node: Node, output_dir: String) -> void:
	main_node.set("ball_active", false)
	var loot: Object = _get_module(main_node, "victory_loot_phase_state")
	loot.set("active", true)
	loot.set("elapsed_sec", 2.0)
	loot.set("_current_stage", 5)
	await _save_mukhyeon_frame(main_node, output_dir, "defeat")
	var result_scene: Control = ResultScene.instantiate()
	var data := ResultConfig.new().build_config(7, 0, 5, "viper", {}, {}, main_node, null)
	assert(str(data.get("stage_boss_variant", "")) == "mukhyeon")
	ResultHandler.configure(result_scene, data, Callable())
	main_node.add_child(result_scene)
	result_scene.set("_scroll_phase", "visible")
	result_scene.set("_scroll_timer", 2.0)
	result_scene.set("timer", 2.0)
	result_scene.queue_redraw()
	await _save_mukhyeon_frame(main_node, output_dir, "result")
	assert(str(result_scene.get_meta("stage_boss_variant", "")) == "mukhyeon")
	result_scene.queue_free()
	loot.set("active", false)
	await process_frame


func _prepare_selection_state(stage_id: int, variant: String) -> bool:
	var selection_state := get_root().get_node_or_null("GameSelectionState")
	if selection_state == null or not selection_state.has_method("set_stage"):
		return false
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "viper",
			"runtime_id": "viper",
			"name": "세린",
		})
	selection_state.set_stage(stage_id, "dalji", false, variant)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()
	return true


func _prepare_battle_scene(main_node: Node) -> void:
	if main_node.has_method("_initialize_battle"):
		main_node.call("_initialize_battle", false)
	if main_node.has_method("configure_player_character"):
		main_node.call("configure_player_character", "viper")
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if flow != null:
		flow.set("_battle_initialized", true)
		flow.set("_stage_landing_intro_started", true)
		flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	var round_state: Object = _get_module(main_node, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	main_node.set("ball_active", true)
	main_node.set("waiting_for_serve", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.set("player_pos", Vector2(310.0, 650.0))
	main_node.queue_redraw()


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _get_slot_argument() -> String:
	for argument in OS.get_cmdline_user_args():
		var value := str(argument)
		if value.begins_with("--tower-boss-slot="):
			return value.trim_prefix("--tower-boss-slot=").strip_edges().to_lower()
	return "floor_02_molewang"


func _fail(message: String) -> void:
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	push_error(message)
	quit(1)
