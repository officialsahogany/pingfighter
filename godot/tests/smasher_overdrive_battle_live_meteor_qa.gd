extends SceneTree

const CAPTURE_PATH := "res://.tmp/smasher_overdrive_battle_live_meteor_qa.png"


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"secondary_action_pressed": true, "power_smash_direction": 1}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var selection_state: Node = get_root().get_node_or_null("GameSelectionState")
	if selection_state != null:
		selection_state.set_character({
			"id": "ufo_player",
			"runtime_id": "smasher",
			"name": "스매셔",
		})
		selection_state.set_stage(1)
		selection_state.set_league_mode("champion")
		selection_state.request_skip_battle_logo_once()
	var scene_error: Error = change_scene_to_file("res://scenes/main.tscn")
	if scene_error != OK:
		_fail("failed to open the live battle scene")
		return
	var owner: Node = await _wait_for_live_battle()
	if owner == null:
		_fail("live battle did not become ready for the meteor probe")
		return
	var registry: Object = owner.get("gameplay_modules")
	var skill_config: Object = registry.get_instance("smasher_skill_config")
	if not skill_config.equipped_skills.has("smasher_overdrive"):
		skill_config.equipped_skills.append("smasher_overdrive")
	var overdrive_state: Object = registry.get_instance("smasher_overdrive_state")
	var power_state: Object = registry.get_instance("smasher_power_smash_state")
	power_state.reset()
	overdrive_state.reset_round()
	# 유성은 보스 라인 접근 구간에서만 뜬다. 상태만 발동시키고 실제 공을 그대로
	# 두면 예고 창에 영영 들어가지 못한다(BattleSceneState 가 ball_pos / ball_vel
	# 을 선언하고 있으므로 셸의 _set 스키마를 통과한다). 전투 진입 직후엔 공이
	# 서브 대기(중앙 정지)라 viper_practice_mode._stage_held_ball 과 같은 방식으로
	# 비활성인 동안만 반복 스테이징한 뒤, **실제로 날기 시작한 다음** 발동한다 —
	# 안전 백스톱이 5초뿐이라 정지 상태에서 발동하면 그대로 만료된다.
	var stage_deadline_msec: int = Time.get_ticks_msec() + 10000
	var live_vel := Vector2(4.0, -12.0)
	while Time.get_ticks_msec() < stage_deadline_msec:
		if not bool(owner.get("ball_active")):
			owner.set("ball_pos", Vector2(380.0, 640.0))
			owner.set("ball_vel", live_vel)
			owner.set("ball_impact_boost", 1.0)
			owner.set("ball_active", true)
		elif _vec(owner.get("ball_vel")).length() < 0.5:
			owner.set("ball_pos", Vector2(380.0, 640.0))
			owner.set("ball_vel", live_vel)
		else:
			var staged_pos: Vector2 = _vec(owner.get("ball_pos"))
			if staged_pos.y < 620.0 and staged_pos.y > 200.0:
				live_vel = _vec(owner.get("ball_vel"))
				break
		await process_frame
	if not bool(owner.get("ball_active")) or live_vel.y >= 0.0:
		_fail(
			"live battle never put the ball into an ascending rally (active=%s pos=%s vel=%s)"
			% [str(owner.get("ball_active")), str(owner.get("ball_pos")), str(owner.get("ball_vel"))]
		)
		return
	var launch_result: Dictionary = overdrive_state.try_launch_on_player_hit(
		live_vel,
		{
			"ball_active": true,
			"special_gauge": 500.0,
			"current_msec": Time.get_ticks_msec(),
			"selected_character_type": "smasher",
			"player_pos": owner.get("player_pos"),
			"player_paddle_size": owner.get("player_paddle_size"),
		},
		{
			"input_reader": FakeInputReader.new(),
			"skill_config": skill_config,
			"skill_state": registry.get_instance("smasher_skill_state"),
			"power_state": power_state,
			"audio": registry.get_instance("game_audio"),
			"smasher_magnum_grip_state": registry.get_instance("smasher_magnum_grip_state"),
			"smasher_wheel_state": registry.get_instance("smasher_wheel_state"),
		}
	)
	if not bool(launch_result.get("launched", false)):
		_fail("live battle setup failed to launch Smasher Overdrive")
		return
	if overdrive_state.has_visible_effects():
		_fail("live battle launch edge must not spawn the meteor -- it belongs to the reversal point")
		return
	# 유성은 보스 라인 접근 구간(역꺾임 예고 창)에서만 뜬다. 실전 볼-패스가 궤도를
	# 굴려 그 창에 들어올 때까지 기다린 뒤 강하 중간을 잡는다.
	var deadline_msec: int = Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline_msec:
		var snapshot: Dictionary = overdrive_state.get_meteor_fx_snapshot()
		if (
			overdrive_state.has_visible_effects()
			and (
				str(snapshot.get("phase", "")) != "descent"
				or float(snapshot.get("phase_progress", 0.0)) >= 0.45
			)
		):
			break
		await process_frame
	if not overdrive_state.has_visible_effects():
		_fail(
			"live ball path never drove the trajectory into the meteor telegraph window (active=%s ball_pos=%s ball_vel=%s)"
			% [
				str(overdrive_state.is_active()),
				str(owner.get("ball_pos")),
				str(owner.get("ball_vel")),
			]
		)
		return
	owner.queue_redraw()
	for _frame_index in range(3):
		await process_frame
	var host: Node = overdrive_state.get_meteor_fx_host_for_tests()
	if host == null or not bool(host.get_debug_status().get("active", false)):
		_fail("live playfield drawer did not activate the meteor FX host")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(CAPTURE_PATH) != OK:
		_fail("failed to save the live-battle meteor capture")
		return
	var snapshot: Dictionary = overdrive_state.get_meteor_fx_snapshot()
	print("live meteor diagnostics: phase=%s progress=%.3f impact=%s host=%s" % [
		str(snapshot.get("phase", "")),
		float(snapshot.get("phase_progress", 0.0)),
		str(snapshot.get("impact_pos", Vector2.ZERO)),
		str(host.get_debug_status()),
	])
	print("smasher_overdrive_battle_live_meteor_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	overdrive_state.reset_round()
	power_state.reset()
	owner.queue_free()
	image = null
	await process_frame
	registry = null
	skill_config = null
	overdrive_state = null
	power_state = null
	host = null
	owner = null
	selection_state = null
	call_deferred("_quit_successfully")


func _quit_successfully() -> void:
	for _frame_index in range(5):
		await process_frame
	await create_timer(0.10).timeout
	quit(0)


func _wait_for_live_battle() -> Node:
	# 전투 진입 부팅(프리웜 + 스테이지 에셋)은 콜드 캐시에서 90초를 넘길 수 있다.
	var deadline_msec: int = Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline_msec:
		var owner: Node = current_scene
		if (
			owner != null
			and owner.has_method("_is_boot_warmup_finished")
			and bool(owner._is_boot_warmup_finished())
			and owner.has_method("_is_battle_initialized")
			and bool(owner._is_battle_initialized())
			and owner.has_method("_is_mobile_touch_scene_ready")
			and bool(owner._is_mobile_touch_scene_ready())
		):
			return owner
		await process_frame
	return null


func _vec(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
