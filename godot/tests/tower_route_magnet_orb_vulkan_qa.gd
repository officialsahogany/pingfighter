extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 오색 영기 구슬(무지개 자석 구체) 실화면 QA (사용자 2026-10-05).
# 실제 main.tscn 부팅 → 실제 탑 전투 승리 → ROUTE_AIM(확률 덮어쓰기로 구슬 등장) → 생산 접촉 소유자로 구슬 접촉 →
# 생산 경로 틱(update_selective)으로 끌림을 돌리며 시점별 Vulkan 캡처. 지급·종료·도착 섬광 보류도 함께 단언한다.
# 실행: tools/run_tower_route_magnet_orb_vulkan_qa.ps1

const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const PickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const MagnetState := preload("res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd")
const WindPolicy := preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd")

const TICK := 1.0 / 60.0
const CAPTURE_TIMES := [0.08, 0.22, 0.45, 1.00, 1.80, 2.60, 3.40, 4.20, 4.75]


func _run() -> void:
	_full_bleed = true
	_output = "res://.godot/magnet_orb_qa/captures"
	_view = Vector2i(1920, 1080)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		if arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan required")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(false)
	_map_seed = Arrival.find_initial_route_seed("guardian_spring")
	var slots: Array = BossRegistry.new().get_seeded_floor_slots(1, _map_seed)
	_variant = str(slots[0].get("variant", "dalji"))
	var selection := root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
	selection.set_stage1_boss_variant(_variant)
	selection.debug_set_tower_map_seed(_map_seed)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		if _main._is_boot_warmup_finished() and _main._is_battle_initialized():
			ready = true
			break
	_expect(ready, "real main scene boot")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro := _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var scene_flow := _module("battle_scene_flow_controller")
	scene_flow.set("_battle_initialized", true)
	scene_flow.set("_stage_landing_intro_started", true)
	scene_flow.set("_ball_spawn_intro_started", true)
	var registry: Object = _main.get("gameplay_modules")
	var tower := _module("tower_ascent_flow_owner")
	Flags.debug_set_vertical_slice_enabled(true)
	tower._reset_runtime_state(true)
	tower.debug_set_route_magnet_orb_chance(1.0)
	_expect(tower.prepare_vertical_slice_combat(_main, {"registry": registry, "current_stage": _stage, "map_seed": _map_seed}), "prepare real Tower combat")
	_expect(tower.configure_ember_battle(registry, _main), "configure actual score rules")
	var score := _module("match_score_state")
	_main.set("player_pos", Vector2(Policy.get_width(_main) * 0.5 - 77.5, 700))
	for point in range(score.get_win_goal()):
		_module("battle_scene_match_event_driver").handle_score_event("player", _main, registry)
	_expect(score.is_match_won(), "accepted scoring reaches victory")
	_module("battle_scene_match_flow_driver")._continue_after_victory_presentation(registry, Callable(), _main)
	_expect(tower.get_phase_name() == "ROUTE_AIM", "real victory handoff enters route")
	var route: Object = tower.get("_route_serve_runtime")
	route.set("_wind_model", WindPolicy.calm_model())
	route._sync_wind_visual_profile()
	var pickups: Array[Dictionary] = tower.get_route_pickups()
	var orb := {}
	var gold_total := 0
	var muhon_total := 0
	var ember_total := 0
	for pickup in pickups:
		match str(pickup.get("kind", "")):
			PickupState.KIND_MAGNET_ORB:
				orb = pickup
			PickupState.KIND_GOLD:
				gold_total += 1
			PickupState.KIND_MUHON:
				muhon_total += 1
			PickupState.KIND_EMBER:
				ember_total += 1
	_expect(not orb.is_empty(), "a forced chance places the orb on the real route")
	if orb.is_empty():
		await _finish()
		return
	# 떠 있는 구슬: 정지 프레임 두 장(시계가 도는지·그림이 바뀌는지).
	for frame in range(18):
		tower.update_selective(TICK, _main)
	var idle_a := await _capture("orb_idle_a")
	for frame in range(40):
		tower.update_selective(TICK, _main)
	var idle_b := await _capture("orb_idle_b")
	_expect(idle_a != null and idle_b != null and idle_a.get_data() != idle_b.get_data(), "the floating orb animates on the route clock")
	var host: Node = tower.get("_renderer").get("_route_presentation").get_route_collision_fx_host()
	_expect(host != null and host.visible and int(host.get_debug_status().get("orb_last_drawn", 0)) == 1, "the real route host draws the orb body with its shader layer (%s)" % (str(host.get_debug_status()) if host != null else "no host"))
	var economy_before: Dictionary = tower.get_run_state_snapshot()
	tower._collect_route_pickup_contacts([str(orb.get("id", ""))])
	_expect(tower.is_route_magnet_active(), "the production contact owner starts the pull")
	var elapsed := 0.0
	var capture_index := 0
	var ticks := 0
	while tower.is_route_magnet_active() and ticks < int(6.0 / TICK):
		tower.update_selective(TICK, _main)
		elapsed += TICK
		ticks += 1
		if capture_index < CAPTURE_TIMES.size() and elapsed >= float(CAPTURE_TIMES[capture_index]) - TICK * 0.5:
			await _capture("pull_%03dms" % int(round(float(CAPTURE_TIMES[capture_index]) * 1000.0)))
			capture_index += 1
	_expect(not tower.is_route_magnet_active() and absf(elapsed - MagnetState.TOTAL_SEC) <= TICK * 2.0, "the real pull lasts about five seconds (%.3f)" % elapsed)
	var economy: Dictionary = tower.get_run_state_snapshot()
	_expect(
		int(economy.get("gold", 0)) - int(economy_before.get("gold", 0)) == gold_total * 100
		and int(economy.get("muhon", 0)) - int(economy_before.get("muhon", 0)) == muhon_total,
		"the real pull credits every route currency (%s -> %s)" % [str(economy_before), str(economy)]
	)
	await _capture("pull_done")
	print("MAGNET_ORB_VULKAN stage=%d orb=%s gold=%d muhon=%d ember=%d elapsed=%.3f captures=%d" % [_stage, str(orb.get("position", Vector2.ZERO)), gold_total, muhon_total, ember_total, elapsed, capture_index])
	await _finish()
