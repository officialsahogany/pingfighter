extends SceneTree

const BattlePlayfieldSceneDrawer := preload(
	"res://scripts/core/battle_playfield_scene_drawer.gd"
)
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRecordStore := preload(
	"res://scripts/tower_ascent/tower_ascent_record_store.gd"
)

const GAME_SIZE := Vector2i(760, 750)
const DashboardFixture := preload("res://tests/support/tower_settlement_dashboard_fixture.gd")
const OUTPUT_DIR := "res://.godot/codex_captures/tower_ascent_phase_d"
const HEADER_VISIBILITY_ROI := Rect2i(20, 30, 120, 90)

var _save_paths: Array[String] = []


class FakeScoreboard:
	extends RefCounted
	func is_active() -> bool:
		return false
	func get_player_points() -> int:
		return 0
	func get_boss_points() -> int:
		return MatchScoreState.WIN_GOAL
	func get_win_goal() -> int:
		return MatchScoreState.WIN_GOAL
	func get_last_scoring_side() -> String:
		return "boss"


class FakeRuntimeState:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass
	func _resume_skill_cooldowns_for_choice() -> void:
		pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class CaptureOwner:
	extends RefCounted
	var current_stage := 9
	var chance_gems_count := 0
	var chance_gems_max := 0
	func request_battle_redraw() -> void:
		pass


class CaptureRegistry:
	extends RefCounted
	var flow_owner: Object
	var scoreboard := FakeScoreboard.new()
	var runtime := FakeRuntimeState.new()
	var guardian_icons: Object
	func _init(new_flow_owner: Object = null) -> void:
		flow_owner = new_flow_owner
	func get_instance(key: String) -> Variant:
		if key == "runtime_perk_icon_renderer":
			return guardian_icons
		if key == "tower_ascent_flow_owner":
			return flow_owner
		if key == "scoreboard_state":
			return scoreboard
		if key == "runtime_perk_state":
			return runtime
		return null
	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


class ProductionPlayfieldCanvas:
	extends Node2D
	var registry: Object
	var drawer: Object = BattlePlayfieldSceneDrawer.new()
	var ball_active := false
	var ball_visual_type := "pingpong"
	func _init(new_registry: Object) -> void:
		registry = new_registry
	func _draw() -> void:
		drawer.draw(self, registry, Vector2.ZERO, 760.0, 750.0, 0.0)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("tower_ascent_phase_d_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("tower_ascent_phase_d_visual_qa requires a Vulkan rendering device")
		return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	# Keep reviewed captures intact when comparing successive polish candidates.
	var capture_tag := OS.get_environment("TOWER_SETTLEMENT_QA_CAPTURE_TAG").strip_edges()
	if not capture_tag.is_empty():
		if not capture_tag.is_valid_identifier():
			_fail("capture tag must be a directory-safe identifier")
			return
		output_dir = output_dir.path_join(capture_tag)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(output_dir)
	if mkdir_error != OK:
		_fail("tower-ascent Phase-D capture directory creation failed: %d" % mkdir_error)
		return
	var fixtures := [
		{"name": "01_fake_ending_teaser.png", "flow": _build_teaser_flow()},
		{"name": "02_reclear_choice.png", "flow": _build_choice_flow()},
		{"name": "03_clear_settlement.png", "flow": _build_clear_settlement_flow()},
		{"name": "04_defeat_settlement.png", "flow": _build_defeat_settlement_flow()},
		{"name": "05_gauntlet_transition.png", "flow": _build_gauntlet_transition_flow()},
		{"name": "06_true_ending_settlement.png", "flow": _build_true_ending_flow()},
		{"name": "07_zero_settlement.png", "flow": _build_defeat_settlement_flow(false)},
		{"name": "08_static_settlement.png", "flow": _build_defeat_settlement_flow(), "static": true},
		{"name": "09_record_hover.png", "flow": _build_defeat_settlement_flow(), "static": true, "hover": true},
		{"name": "10_record_touch.png", "flow": _build_defeat_settlement_flow(), "static": true, "touch": true},
		{"name": "11_guardian_hover.png", "flow": _build_defeat_settlement_flow(), "static": true, "guardian_hover": true},
	]
	for fixture_variant in fixtures:
		var fixture: Dictionary = fixture_variant
		var flow: Object = fixture.get("flow", null)
		if flow == null or not flow.is_active():
			_fail("visual fixture failed: %s" % str(fixture.get("name", "")))
			return
		if flow.get_phase_name() == "RUN_SETTLEMENT":
			flow._renderer.get_settlement_renderer().set_static_hud_lod(bool(fixture.get("static", false)))
			flow.update_selective(1.2)
			if bool(fixture.get("guardian_hover", false)):
				var mouse := InputEventMouseMotion.new()
				mouse.position = flow._renderer.get_settlement_renderer().get_debug_state().layout.guardian_tag.get_center()
				flow.handle_input(mouse)
			if bool(fixture.get("hover", false)):
				var mouse := InputEventMouseMotion.new()
				mouse.position = flow._renderer.get_settlement_renderer().get_debug_state().layout.run_record_icon_0.get_center()
				flow.handle_input(mouse)
			if bool(fixture.get("touch", false)):
				var touch := InputEventScreenTouch.new()
				touch.position = flow._renderer.get_settlement_renderer().get_debug_state().layout.run_record_icon_0.get_center()
				touch.pressed = true
				flow.handle_input(touch)
				if not flow.is_active():
					_fail("record touch unexpectedly confirmed settlement")
					return
		if not await _capture(flow, str(fixture.get("name", "")), output_dir):
			return
	_cleanup_save_paths()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	print("tower_ascent_phase_d_visual_qa: evidence=%s" % output_dir)
	print("tower_ascent_phase_d_visual_qa: captures=%d" % fixtures.size())
	print("tower_ascent_phase_d_visual_qa: ok")
	quit(0)


func _build_teaser_flow() -> Object:
	var path := _new_save_path("teaser")
	var flow := _begin_flow(path, "qa-teaser", 9)
	if flow != null:
		flow.begin_floor_nine_resolution("qa-teaser:floor09")
	return flow


func _build_choice_flow() -> Object:
	var path := _new_save_path("choice")
	_seed_fake_clear(path, "qa-choice:seed")
	var flow := _begin_flow(path, "qa-choice", 9)
	if flow != null:
		flow.begin_floor_nine_resolution("qa-choice:floor09")
	return flow


func _build_clear_settlement_flow() -> Object:
	var path := _new_save_path("clear")
	var flow := _begin_flow(path, "qa-clear", 9)
	if flow == null:
		return null
	DashboardFixture.seed_flow(flow)
	flow.begin_floor_nine_resolution("qa-clear:floor09")
	_confirm_flow(flow)
	return flow


func _build_defeat_settlement_flow(rich: bool = true) -> Object:
	var path := _new_save_path("defeat")
	var owner := CaptureOwner.new()
	owner.current_stage = 3
	if rich:
		var records := TowerAscentRecordStore.new()
		records.set_save_path(path)
		records.record_floor_reached(7, "qa-defeat:best", "akamu_rigo", "아카무 리고")
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(path)
	var registry := CaptureRegistry.new()
	if rich:
		# Fixture acquisition prewarm, before settlement entry, using the same
		# registry instance that production Spring cards/cut-ins already warmed.
		registry.guardian_icons = preload("res://scripts/hud/runtime_perk_icon_renderer.gd").new()
		registry.guardian_icons._get_texture(registry.guardian_icons.get_guardian_portrait_path("rabi"))
	if not flow.prepare_vertical_slice_combat(owner, {
		"run_id": "qa-defeat",
		"current_stage": owner.current_stage,
		"map_seed": 4808,
		"run_state": {"chance_gems": 0},
		"registry": registry,
	}):
		return null
	if not flow.begin_vertical_slice(owner, Callable(), {"registry": registry}):
		return null
	if rich:
		DashboardFixture.seed_flow(flow)
		flow._guardian_spring_node.restore_state(DashboardFixture.guardian_source())
		flow._codex_discoveries.append({"pet_id": "baekrin", "display_name": "백린"})
	DashboardFixture.seed_record_victories(flow, 2 if rich else 0)
	if not flow.resolve_defeat(registry, owner, Callable(), Callable()):
		return null
	return flow


func _build_gauntlet_transition_flow() -> Object:
	var path := _new_save_path("gauntlet")
	var flow := _begin_flow(path, "qa-gauntlet", 11)
	if flow == null:
		return null
	# The current map streams its second graph; floor 11 is not in phase 0.
	if not bool(flow.call("_activate_graph_phase", 1)):
		return null
	if not bool(flow.begin_floor_eleven_gauntlet().get("accepted", false)):
		return null
	var victory: Dictionary = flow.resolve_gauntlet_victory(
		Callable(),
		null,
		null,
		"qa-gauntlet:encounter:0:victory"
	)
	return flow if bool(victory.get("accepted", false)) else null


func _build_true_ending_flow() -> Object:
	var path := _new_save_path("true")
	_seed_fake_clear(path, "qa-true:seed")
	var flow := _begin_flow(path, "qa-true", 9)
	if flow == null:
		return null
	DashboardFixture.seed_flow(flow)
	flow.begin_floor_nine_resolution("qa-true:floor09")
	if not bool(flow.choose_ending_route("continue").get("accepted", false)):
		return null
	if not bool(flow.call("_activate_graph_phase", 1)):
		return null
	if not bool(flow.begin_floor_eleven_gauntlet().get("accepted", false)):
		return null
	for index in range(4):
		var victory: Dictionary = flow.resolve_gauntlet_victory(
			Callable(),
			null,
			null,
			"qa-true:encounter:%d:victory" % index
		)
		if not bool(victory.get("accepted", false)):
			return null
		if index < 3:
			_confirm_flow(flow)
	# The graph swap rebuilds lookup caches; insert historical fixtures afterwards.
	DashboardFixture.seed_record_victories(flow, 8)
	flow._codex_discoveries.append({"pet_id": "baekrin", "display_name": "백린"})
	var ending: Dictionary = flow.begin_floor_twelve_true_ending("qa-true:floor12")
	return flow if bool(ending.get("accepted", false)) else null


func _begin_flow(save_path: String, run_id: String, stage: int) -> Object:
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(save_path)
	if not flow.prepare_vertical_slice_combat(null, {
		"run_id": run_id,
		"current_stage": stage,
		"map_seed": 81000 + stage,
	}):
		return null
	if not flow.begin_vertical_slice(null, Callable()):
		return null
	return flow


func _seed_fake_clear(save_path: String, event_id: String) -> void:
	var store := TowerAscentRecordStore.new()
	store.set_save_path(save_path)
	store.record_clear(9, TowerAscentRecordStore.ENDING_STANDARD, false, event_id)


func _confirm_flow(flow: Object) -> void:
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_SPACE
	flow.handle_input(confirm)


func _capture(flow: Object, output_name: String, output_dir: String) -> bool:
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ProductionPlayfieldCanvas.new(CaptureRegistry.new(flow))
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(6):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join(output_name)
	if image == null or image.is_empty() or image.get_size() != GAME_SIZE or image.save_png(output_path) != OK:
		_fail("tower-ascent Phase-D capture failed: %s" % output_path)
		return false
	print("[TowerAscentPhaseDVisualQA] %s" % output_path)
	if flow.get_phase_name() == "RUN_SETTLEMENT":
		var debug: Dictionary = flow._renderer.get_settlement_renderer().get_debug_state()
		if int(debug.texts.run_record_value.size) != 26:
			_fail("record capture font must remain 26px: %s" % output_name)
			return false
		var expected_counts := {"04_defeat_settlement.png": 2, "06_true_ending_settlement.png": 12,
			"07_zero_settlement.png": 0, "08_static_settlement.png": 2, "09_record_hover.png": 2, "10_record_touch.png": 2}
		if expected_counts.has(output_name) and int(debug.draw.run_record_icon_count) != int(expected_counts[output_name]):
			_fail("record capture icon count mismatch: %s" % output_name)
			return false
		if output_name in ["09_record_hover.png", "10_record_touch.png"] and str(debug.draw.tooltip.get("text", "")) != "1층 - 달지":
			_fail("record capture missing hover tooltip")
			return false
		if output_name in ["04_defeat_settlement.png", "11_guardian_hover.png"] and not bool(debug.draw.guardian.get("portrait", false)):
			_fail("guardian capture must draw the shared cached portrait")
			return false
		if output_name == "07_zero_settlement.png" and debug.draw.guardian_tag_draws != 0:
			_fail("absent guardian capture must not draw a tag")
			return false
		if output_name == "11_guardian_hover.png" and int(debug.draw.tooltip.get("lines", 0)) != 3:
			_fail("guardian hover capture must contain three lines")
			return false
		var saturation_sum := 0.0
		for y in range(HEADER_VISIBILITY_ROI.position.y, HEADER_VISIBILITY_ROI.end.y):
			for x in range(HEADER_VISIBILITY_ROI.position.x, HEADER_VISIBILITY_ROI.end.x):
				saturation_sum += image.get_pixel(x, y).s
		var mean_saturation := saturation_sum / float(HEADER_VISIBILITY_ROI.get_area())
		var metrics := FileAccess.open(output_path + ".json", FileAccess.WRITE)
		if metrics == null:
			_fail("header visibility receipt could not be written")
			return false
		metrics.store_string(JSON.stringify({"roi": [20, 30, 120, 90], "mean_hsv_saturation": mean_saturation,
			"capture_sha256": FileAccess.get_sha256(output_path), "run_record": debug.model.run_record,
			"icon_count": debug.draw.run_record_icon_count, "tooltip": debug.draw.tooltip,
			"record_value_font_size": debug.texts.run_record_value.size,
			"guardian": debug.model.guardian, "guardian_draw": debug.draw.guardian,
			"medal_badge_text": debug.texts.get("medal_text", {}).get("text", ""),
			"discovery_omitted": debug.draw.discovery_omitted}, "\t"))
		metrics.close()
		print("HEADER_VISIBILITY file=%s roi=20,30,120,90 mean_hsv_saturation=%.9f" % [output_name, mean_saturation])
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
	return true


func _new_save_path(label: String) -> String:
	var path := "user://tower_ascent_phase_d_visual_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	_save_paths.append(path)
	return path


func _cleanup_save_paths() -> void:
	for path in _save_paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_save_paths.clear()


func _fail(message: String) -> void:
	_cleanup_save_paths()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	push_error(message)
	quit(1)
