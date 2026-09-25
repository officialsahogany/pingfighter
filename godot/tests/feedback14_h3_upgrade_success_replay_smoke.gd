extends SceneTree

const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const REPLAY_COUNT := 3

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	var fixture_ready := fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(fixture_ready, "production reward-pick fixture must start")
	if fixture_ready:
		await _verify_three_modal_reentry_replays(fixture)
	fixture.dispose()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print(
			"feedback14_h3_upgrade_success_replay_seal: "
			+ "replays=3 activation_tweens=3 burst_restarts=3"
		)
		print("feedback14_h3_upgrade_success_replay_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_three_modal_reentry_replays(fixture: Object) -> void:
	var prewarm_status: Dictionary = _fx_status(fixture)
	_expect(
		bool(prewarm_status.get("assets_prewarmed", false))
		and bool(prewarm_status.get("children_built", false)),
		"reward-pick start must prewarm the retained success host before activation"
	)
	for cycle in range(REPLAY_COUNT):
		var replay_number := cycle + 1
		var expected_lod := "fps_cap" if cycle % 2 == 0 else "high_refresh"
		Engine.max_fps = 48 if cycle % 2 == 0 else 144
		_expect(
			fixture.open_upgrade_via_production_input("common_swiftness"),
			"replay %d must reopen through production input" % replay_number
		)
		var confirm_center: Vector2 = fixture.get_action_center("confirm")
		fixture.route_mouse_motion(confirm_center)
		fixture.route_mouse_button(confirm_center, true)
		fixture.route_mouse_button(confirm_center, false)
		var success := _success_model(fixture)
		_expect(
			fixture.flow.upgrade_calls == replay_number
			and bool(success.get("active", false))
			and int(success.get("serial", -1)) == 1,
			(
				"replay %d must commit once and reuse state-local serial 1 after modal close"
				% replay_number
			)
		)
		_expect(
			int(fixture.runtime_state.runtime_skill_levels.get("common_swiftness", 0))
			== replay_number + 2,
			"replay %d must apply the production upgrade outcome" % replay_number
		)

		fixture.reward_state.update(0.08)
		await _draw_production_host(fixture)
		await create_timer(0.04).timeout
		var ignition_status := _fx_status(fixture)
		_expect(
			bool(ignition_status.get("active", false))
			and bool(ignition_status.get("visible", false))
			and bool(ignition_status.get("inside_tree", false))
			and str(ignition_status.get("parent_name", "")) == str(fixture.owner.name)
			and str(ignition_status.get("cut", "")) == "ignition"
			and not (ignition_status.get("visible_piece_roles", []) as Array).is_empty(),
			"replay %d must reach a visible production-host ignition" % replay_number
		)
		_expect(
			int(ignition_status.get("activation_tween_start_count", -1))
			== replay_number
			and float(ignition_status.get("envelope", 0.0)) > 0.0,
			"replay %d must start a fresh live activation tween" % replay_number
		)
		_expect(
			str(ignition_status.get("lod_reason", "")) == expected_lod
			and int(ignition_status.get("particle_amount", 0)) == 14,
			"replay %d LOD must reduce density without hiding the host" % replay_number
		)

		await _draw_production_host(fixture)
		var repeated_ignition_status := _fx_status(fixture)
		_expect(
			int(repeated_ignition_status.get("activation_tween_start_count", -1))
			== replay_number,
			"repeated draws of replay %d must not restart its activation tween"
			% replay_number
		)

		fixture.reward_state.update(1.45)
		await _draw_production_host(fixture)
		var burst_status := _fx_status(fixture)
		_expect(
			str(burst_status.get("cut", "")) == "burst"
			and int(burst_status.get("burst_restart_count", -1)) == replay_number,
			"replay %d must restart the one-shot burst exactly once" % replay_number
		)
		await _draw_production_host(fixture)
		var repeated_burst_status := _fx_status(fixture)
		_expect(
			int(repeated_burst_status.get("burst_restart_count", -1)) == replay_number,
			"repeated burst draws of replay %d must remain idempotent" % replay_number
		)

		fixture.reward_state.update(_remaining_success_sec(fixture) + 0.01)
		await _draw_production_host(fixture)
		var reset_status := _fx_status(fixture)
		_expect(
			_success_model(fixture).is_empty()
			and not bool(reset_status.get("active", true))
			and not bool(reset_status.get("visible", true))
			and int(reset_status.get("activation_tween_start_count", -1))
			== replay_number
			and int(reset_status.get("burst_restart_count", -1)) == replay_number,
			"replay %d completion must reset and hide the retained host" % replay_number
		)
		fixture.route_key(KEY_ESCAPE)
		_expect(
			fixture.get_modal().is_empty(),
			"replay %d must close through production input before reentry" % replay_number
		)


func _draw_production_host(fixture: Object) -> void:
	fixture.owner.queue_redraw()
	await process_frame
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


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
