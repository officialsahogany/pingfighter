extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const DEFAULT_OUTPUT_DIR := (
	"res://.godot/codex_artifacts/feedback14_h3_upgrade_success_replay"
)
const IGNITION_CAPTURE_NAME := (
	"feedback14_h3_second_activation_ignition_1400x1050.png"
)
const BURST_CAPTURE_NAME := (
	"feedback14_h3_second_activation_burst_1400x1050.png"
)
const STATUS_NAME := "feedback14_h3_second_activation_status.json"

var _failures: Array[String] = []
var _original_max_fps := 0
var _fixture: Object = null
var _viewport: SubViewport = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_original_max_fps = int(Engine.max_fps)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback14 H3 replay visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback14 H3 replay visual QA requires Vulkan")
		return
	LanguageSettings.set_test_locale_override("ko")
	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create H3 replay capture directory: %s" % output_dir)
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_fixture = UpgradeFixture.new()
	if not _fixture.build(_viewport, Vector2(VIEW_SIZE)):
		_fail("production reward-pick fixture could not start")
		return

	var first_burst_status := await _consume_first_activation(_fixture)
	if first_burst_status.is_empty():
		_fail("first activation could not establish the stale-serial replay boundary")
		return
	var second_result := await _capture_second_activation(
		_fixture,
		_viewport,
		output_dir
	)
	if second_result.is_empty():
		_fail("second activation replay capture did not complete")
		return

	var ignition_status: Dictionary = second_result.get("ignition_status", {})
	var burst_status: Dictionary = second_result.get("burst_status", {})
	var ignition_path := output_dir.path_join(IGNITION_CAPTURE_NAME)
	var burst_path := output_dir.path_join(BURST_CAPTURE_NAME)
	var status_path := output_dir.path_join(STATUS_NAME)
	var route_status: Dictionary = _fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 5
		and int(route_status.get("battle_scene_input_event_count", 0)) >= 9
		and str(route_status.get("success_fx_parent_name", ""))
		== str(_fixture.owner.name),
		"two activations must traverse production input and BattleSceneDrawer"
	)
	var report := {
		"qa_id": "feedback14_h3_upgrade_success_replay",
		"view_size": [VIEW_SIZE.x, VIEW_SIZE.y],
		"production_fixture": (
			"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
		),
		"captured_activation": 2,
		"state_serial_reused": int(_success_model(_fixture).get("serial", -1)),
		"flow_upgrade_calls": int(_fixture.flow.upgrade_calls),
		"runtime_common_swiftness_level": int(
			_fixture.runtime_state.runtime_skill_levels.get("common_swiftness", 0)
		),
		"first_activation_burst": first_burst_status,
		"second_activation_ignition": ignition_status,
		"second_activation_burst": burst_status,
		"captures": [ignition_path, burst_path],
		"production_route": {
			"battle_scene_draw_count": int(route_status.get("battle_scene_draw_count", 0)),
			"battle_scene_input_event_count": int(
				route_status.get("battle_scene_input_event_count", 0)
			),
			"success_fx_parent_name": str(
				route_status.get("success_fx_parent_name", "")
			),
		},
	}
	if not _write_status(status_path, report):
		_expect(false, "second-activation JSON status must save")
	if not _failures.is_empty():
		_fail("feedback14 H3 replay visual assertions failed")
		return

	_cleanup()
	await process_frame
	print(
		"feedback14_h3_upgrade_success_replay_visual_qa: "
		+ "activation_sequence=first:1/1 second:2/2 serial=1"
	)
	print(
		"feedback14_h3_upgrade_success_replay_visual_qa: "
		+ "production_drawer=true production_input=true"
	)
	print(
		"feedback14_h3_upgrade_success_replay_visual_qa: "
		+ "captures=2 status_json=1 replay=second_activation"
	)
	print("feedback14_h3_upgrade_success_replay_visual_qa: output_dir=%s" % output_dir)
	print("feedback14_h3_upgrade_success_replay_visual_qa: ok")
	quit(0)


func _consume_first_activation(fixture: Object) -> Dictionary:
	Engine.max_fps = 48
	var success := _start_upgrade(fixture, 1)
	if success.is_empty():
		return {}
	fixture.reward_state.update(0.10)
	await _draw_production_frames(fixture)
	var ignition_status := _fx_status(fixture)
	_expect(
		str(ignition_status.get("cut", "")) == "ignition"
		and int(ignition_status.get("activation_tween_start_count", -1)) == 1,
		"first activation must start the retained host before reentry"
	)
	fixture.reward_state.update(0.88)
	await _draw_production_frames(fixture)
	var burst_status := _fx_status(fixture)
	_expect(
		str(burst_status.get("cut", "")) == "burst"
		and int(burst_status.get("activation_tween_start_count", -1)) == 1
		and int(burst_status.get("burst_restart_count", -1)) == 1,
		"first activation must consume serial 1 and its burst guard"
	)
	fixture.reward_state.update(_remaining_success_sec(fixture) + 0.01)
	await _draw_production_frames(fixture)
	var reset_status := _fx_status(fixture)
	_expect(
		_success_model(fixture).is_empty()
		and not bool(reset_status.get("active", true))
		and not bool(reset_status.get("visible", true))
		and int(reset_status.get("activation_tween_start_count", -1)) == 1
		and int(reset_status.get("burst_restart_count", -1)) == 1,
		"first activation must complete and reset the retained host"
	)
	fixture.route_key(KEY_ESCAPE)
	_expect(
		fixture.get_modal().is_empty(),
		"first upgrade modal must close through production input"
	)
	return _status_snapshot(burst_status)


func _capture_second_activation(
	fixture: Object,
	viewport: SubViewport,
	output_dir: String
) -> Dictionary:
	Engine.max_fps = 48
	var success := _start_upgrade(fixture, 2)
	if success.is_empty():
		return {}
	_expect(
		int(success.get("serial", -1)) == 1,
		"second activation must reuse state-local serial 1 after modal close"
	)
	fixture.reward_state.update(0.15)
	var ignition_status := await _capture(
		fixture,
		viewport,
		output_dir.path_join(IGNITION_CAPTURE_NAME),
		"ignition",
		"fps_cap",
		2,
		1
	)
	Engine.max_fps = 144
	fixture.reward_state.update(0.79)
	var burst_status := await _capture(
		fixture,
		viewport,
		output_dir.path_join(BURST_CAPTURE_NAME),
		"burst",
		"high_refresh",
		2,
		2
	)
	return {
		"ignition_status": ignition_status,
		"burst_status": burst_status,
	}


func _start_upgrade(fixture: Object, expected_upgrade_calls: int) -> Dictionary:
	if not fixture.open_upgrade_via_production_input("common_swiftness"):
		_expect(false, "activation %d must open through production input" % expected_upgrade_calls)
		return {}
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	var success := _success_model(fixture)
	_expect(
		fixture.flow.upgrade_calls == expected_upgrade_calls
		and bool(success.get("active", false)),
		"activation %d must commit exactly one production upgrade" % expected_upgrade_calls
	)
	return success


func _capture(
	fixture: Object,
	viewport: SubViewport,
	output_path: String,
	expected_cut: String,
	expected_lod: String,
	expected_activation_count: int,
	expected_burst_count: int
) -> Dictionary:
	await _draw_production_frames(fixture)
	var status := _fx_status(fixture)
	# The card forge draws the card itself; the burst capture must sit in the
	# whiteout that hides the card swap.
	var roles: Array = status.get("visible_piece_roles", []) as Array
	var expected_layer := "flash" if expected_cut == "burst" else "card_forge"
	_expect(
		bool(status.get("active", false))
		and bool(status.get("visible", false))
		and bool(status.get("inside_tree", false))
		and str(status.get("parent_name", "")) == str(fixture.owner.name)
		and str(status.get("cut", "")) == expected_cut
		and str(status.get("lod_reason", "")) == expected_lod
		and str(status.get("texture_piece_source", "")) == "procedural_card_forge_v1"
		and roles.has("card_forge")
		and roles.has(expected_layer),
		"second activation %s capture must show the production card forge"
		% expected_cut
	)
	_expect(
		int(status.get("activation_tween_start_count", -1))
		== expected_activation_count
		and int(status.get("burst_restart_count", -1)) == expected_burst_count
		and float(status.get("envelope", 0.0)) > 0.0,
		"second activation %s capture must prove live replay counters"
		% expected_cut
	)
	var image: Image = viewport.get_texture().get_image()
	_expect(
		image != null
		and not image.is_empty()
		and image.get_size() == VIEW_SIZE,
		"second activation %s capture must read a 1400x1050 Vulkan frame"
		% expected_cut
	)
	if image != null and not image.is_empty():
		_expect(
			image.save_png(output_path) == OK,
			"second activation %s PNG must save" % expected_cut
		)
	print(
		"feedback14_h3_upgrade_success_replay_capture: "
		+ "%s cut=%s lod=%s activation=%d burst=%d"
		% [
			output_path,
			expected_cut,
			expected_lod,
			expected_activation_count,
			expected_burst_count,
		]
	)
	return _status_snapshot(status)


func _draw_production_frames(fixture: Object) -> void:
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame


func _success_model(fixture: Object) -> Dictionary:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	return (
		(success_value as Dictionary).duplicate(true)
		if success_value is Dictionary
		else {}
	)


# Seconds left on the success presentation clock (it now holds the upgraded card).
func _remaining_success_sec(fixture: Object) -> float:
	var success := _success_model(fixture)
	return float(success.get("duration", 0.0)) - float(success.get("elapsed", 0.0))


func _fx_status(fixture: Object) -> Dictionary:
	return fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()


func _status_snapshot(status: Dictionary) -> Dictionary:
	return {
		"active": bool(status.get("active", false)),
		"visible": bool(status.get("visible", false)),
		"serial": int(status.get("serial", -1)),
		"cut": str(status.get("cut", "")),
		"envelope": float(status.get("envelope", 0.0)),
		"activation_tween_start_count": int(
			status.get("activation_tween_start_count", -1)
		),
		"burst_restart_count": int(status.get("burst_restart_count", -1)),
		"particle_amount": int(status.get("particle_amount", 0)),
		"lod_reason": str(status.get("lod_reason", "")),
		"inside_tree": bool(status.get("inside_tree", false)),
		"parent_name": str(status.get("parent_name", "")),
		"visible_piece_roles": (
			status.get("visible_piece_roles", []) as Array
		).duplicate(),
		"approved_flame_texture_promoted": bool(
			status.get("approved_flame_texture_promoted", false)
		),
		"texture_piece_source": str(status.get("texture_piece_source", "")),
	}


func _write_status(path: String, report: Dictionary) -> bool:
	var status_file := FileAccess.open(path, FileAccess.WRITE)
	if status_file == null:
		return false
	status_file.store_string(JSON.stringify(report, "  ") + "\n")
	status_file.close()
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _cleanup() -> void:
	if _fixture != null:
		_fixture.dispose()
		_fixture = null
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
		_viewport = null
	Engine.max_fps = _original_max_fps
	LanguageSettings.set_test_locale_override("")


func _fail(message: String) -> void:
	for failure in _failures:
		push_error(failure)
	_cleanup()
	push_error(message)
	quit(1)
