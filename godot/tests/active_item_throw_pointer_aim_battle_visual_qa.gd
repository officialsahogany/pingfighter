extends SceneTree

# 투척류 포인터 조준 실창 Vulkan QA (사용자 결정 2026-09-21).
# 실제 main.tscn 부트(세이브 격리) → 폭화탄 슬롯 사용 → 조준 홀드(머리 위 부채꼴+화살표, 제어 잠금 없음)
# → 프로덕션 입력 컨트롤러(_unhandled_input)로 좌클릭 확정 → 릴리즈 포즈 → 실제 비행까지를
# 프로덕션 드로어로 캡처한다. 게이지 픽셀은 홀드 전/후 캡처의 게이지 영역 차분으로 판정한다.

const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const ActiveItemThrowAim := preload("res://scripts/items/active_item_throw_aim.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ThrowAimSettings := preload("res://scripts/core/throw_aim_settings.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAUGE_REGION_HALF := Vector2(90.0, 100.0)
const GAUGE_PIXEL_DELTA_MIN := 400

var failures: Array[String] = []
var output_directory := "res://.tmp/throw_pointer_aim_qa"
var _saved_throw_aim_mode := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var before := Isolation.canonical_hashes()
	print("throw aim save SHA256 before=%s" % before)
	_expect(DisplayServer.get_name() != "headless", "full-path capture requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "full-path capture requires Vulkan")
	var run_id := "battle_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	output_directory = output_directory.path_join(run_id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	TowerFixture.begin_legacy_campaign()
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var owner: Node = packed.instantiate()
	var paths := Isolation.install(owner, run_id)
	if paths.is_empty():
		owner.free()
		push_error("save isolation failed before scene entry")
		quit(1)
		return
	root.add_child(owner)
	current_scene = owner
	print("throw aim entry scene=%s isolated_paths=%s" % [owner.scene_file_path, paths])
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "main.tscn must finish actual battle startup")
	owner.set_process(false)
	owner.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	var registry: Object = owner.get("gameplay_modules")
	var field_width: float = PlayfieldWidthPolicy.get_width(owner)
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(VIEW_SIZE), field_width, 750.0)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	print("throw aim viewport=%s field_width=%s layout=%s" % [VIEW_SIZE, field_width, layout])
	owner.set("ball_active", false)
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var runtime: Object = registry.get_instance("active_item_runtime")
	var controller: Object = runtime.throw_controller
	# ESC → 설정 → 게임 탭 값은 플레이어 것이다: 씰 동안만 수동으로 두고 끝에 되돌린다.
	_saved_throw_aim_mode = ThrowAimSettings.get_throw_aim_mode()
	ThrowAimSettings.set_throw_aim_mode(ThrowAimSettings.THROW_AIM_MODE_MANUAL)
	var before_image: Image = await _capture(owner, "00_before_arm")

	# --- 무장: 실제 데스크톱 가용성(창·비헤드리스·패드 미사용)으로 홀드가 잡힌다.
	_expect(runtime.grant_item_to_slot("grenade", owner, registry), "real active-item grant must succeed")
	_expect(runtime.use_slot(0, owner, registry), "slot use must arm the grenade")
	_expect(runtime.has_throw_aim_hold(), "desktop slot use must arm a pointer-aim hold (not an immediate windup)")
	_expect(not runtime.is_player_control_locked(), "aiming must not lock player control")
	var player_pos: Vector2 = owner.get("player_pos")
	var start := Vector2(player_pos.x + 155.0 * 0.5, player_pos.y + 25.0)
	var origin: Vector2 = ActiveItemThrowAim.gauge_origin(start, player_pos)
	var aim_pointer: Vector2 = origin + Vector2(220.0, -420.0)
	controller.pointer_aim_override = {"available": true, "position": aim_pointer}
	controller.update(owner, registry, 1.0 / 60.0)
	var hold: Dictionary = controller.get_aim_hold()
	var expected_angle: float = ActiveItemThrowAim.angle_toward(origin, aim_pointer)
	_expect(is_equal_approx(float(hold.get(ActiveItemThrowAim.ANGLE_KEY, -999.0)), expected_angle), "hold arrow must follow the (overridden) pointer")
	var hold_image: Image = await _capture(owner, "01_aim_hold")
	var gauge_region := Rect2i(
		Vector2i(game_offset + (origin - GAUGE_REGION_HALF) * render_scale),
		Vector2i(GAUGE_REGION_HALF * 2.0 * render_scale)
	)
	var gauge_delta: int = _count_changed_pixels(before_image, hold_image, gauge_region)
	print("throw aim gauge region=%s changed_pixels=%d" % [gauge_region, gauge_delta])
	_expect(gauge_delta >= GAUGE_PIXEL_DELTA_MIN, "aim gauge (fan + arrow) must light the region above the player: changed=%d" % gauge_delta)

	# --- 확정: 프로덕션 입력 컨트롤러 경로(셸 _unhandled_input → 조준 라우터)로 좌클릭.
	controller.pointer_aim_override = {}
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = game_offset + aim_pointer * render_scale
	press.global_position = press.position
	owner._unhandled_input(press)
	_expect(not runtime.has_throw_aim_hold(), "left press through the production input controller must confirm the hold")
	_expect(runtime.is_player_control_locked(), "release phase must lock player control")
	_expect(controller.pending_throws.size() == 1, "confirm keeps one pending throw")
	var landing_y: float = float(owner.get("boss_pos").y) + 20.0
	var target: Vector2 = Vector2.ZERO
	if not controller.pending_throws.is_empty():
		var confirmed: Dictionary = controller.pending_throws[0]
		target = confirmed.get("target_position", Vector2.ZERO)
		var confirmed_angle: float = float(confirmed.get(ActiveItemThrowAim.ANGLE_KEY, -999.0))
		var error_degrees: float = ActiveItemThrowAim.pointer_aim_error_degrees(controller, "grenade")
		_expect(absf(confirmed_angle - expected_angle) <= error_degrees + 0.0001, "confirmed angle must be the pointer angle within the aim error (%f): pointer %f confirmed %f" % [error_degrees, expected_angle, confirmed_angle])
		var expected_x: float = ActiveItemThrowAim.landing_x(start, confirmed_angle, landing_y)
		var margin: float = minf(field_width * 0.5, 190.0)
		expected_x = clampf(expected_x, margin, field_width - margin)
		_expect(is_equal_approx(target.y, landing_y), "confirmed target keeps the grenade landing row, got %f" % target.y)
		_expect(absf(target.x - expected_x) <= 32.0, "confirmed target x must follow the error-adjusted aim line (HUD obstacle clearance aside): expected %f got %f" % [expected_x, target.x])
	await _capture(owner, "02_release_pose")
	var release_deadline := Time.get_ticks_msec() + 3000
	while controller.grenades.is_empty() and Time.get_ticks_msec() < release_deadline:
		controller.update(owner, registry, 1.0 / 60.0)
		await process_frame
	_expect(controller.grenades.size() == 1, "release phase must spawn the real grenade")
	if not controller.grenades.is_empty():
		var velocity: Vector2 = controller.grenades[0].get("velocity", Vector2.ZERO)
		var deviation: float = rad_to_deg(velocity.normalized().angle_to((target - start).normalized()))
		_expect(absf(deviation) < 0.01, "aimed grenade flies exactly along the aim line, deviation %f" % deviation)
	for _frame in range(8):
		controller.update(owner, registry, 1.0 / 60.0)
		owner.request_battle_redraw()
		owner._flush_battle_redraw_request()
		await process_frame
	await _capture(owner, "03_flight")
	_expect(not runtime.is_player_control_locked(), "control lock ends with the release")

	# --- 취소: 다시 무장 → 취소 → 아이템 복귀.
	for _frame in range(120):
		controller.update(owner, registry, 1.0 / 60.0)
	# 두 번째 폭화탄은 첫 사용의 전역 쿨다운을 물려받는다 — 앵커를 먼저 되감고, 물려받은 값도 지운다.
	runtime.slot_controller.last_item_use_msec = -1000000
	_expect(runtime.grant_item_to_slot("grenade", owner, registry), "second grant must succeed")
	var granted: Array = owner.get("active_item_slots")
	if not granted.is_empty():
		granted[0]["last_use_msec"] = -1000000
	_expect(runtime.use_slot(0, owner, registry), "second slot use must arm")
	_expect(runtime.has_throw_aim_hold(), "second arm is a hold")
	_expect(runtime.cancel_throw_aim_hold(owner, registry), "cancel must succeed")
	_expect(not runtime.has_throw_aim_hold(), "cancel clears the hold")
	var slots: Array = owner.get("active_item_slots")
	_expect(slots.size() == 1 and str(slots[0].get("name", "")) == "grenade", "cancel restores the grenade to its slot")
	await _capture(owner, "04_cancelled_restored")

	# --- 자동 조준 설정: 같은 슬롯 사용이 홀드 없이 종전 즉시 와인드업(보스 자동 목표)으로 간다.
	ThrowAimSettings.set_throw_aim_mode(ThrowAimSettings.THROW_AIM_MODE_AUTO)
	runtime.slot_controller.last_item_use_msec = -1000000
	var auto_slots: Array = owner.get("active_item_slots")
	if not auto_slots.is_empty():
		auto_slots[0]["last_use_msec"] = -1000000
	_expect(runtime.use_slot(0, owner, registry), "auto-aim slot use must arm")
	_expect(not runtime.has_throw_aim_hold(), "auto-aim setting must skip the pointer hold")
	_expect(controller.pending_throws.size() == 1 and runtime.is_player_control_locked(), "auto-aim setting must queue the classic immediate windup (control locked)")
	if not controller.pending_throws.is_empty():
		var auto_target: Vector2 = controller.pending_throws[0].get("target_position", Vector2.ZERO)
		var boss_center_x: float = float(owner.get("boss_pos").x) + 50.0
		_expect(absf(auto_target.x - boss_center_x) <= 30.0 + 190.0, "auto-aim target must come from the boss auto-target path, got x=%f boss=%f" % [auto_target.x, boss_center_x])
	await _capture(owner, "05_auto_mode_windup")
	var grenades_before_auto: int = controller.grenades.size()
	var auto_deadline := Time.get_ticks_msec() + 3000
	while not controller.pending_throws.is_empty() and Time.get_ticks_msec() < auto_deadline:
		controller.update(owner, registry, 1.0 / 60.0)
		await process_frame
	_expect(controller.pending_throws.is_empty() and controller.grenades.size() == grenades_before_auto + 1, "auto-aim windup must release by the clock into a real grenade")
	_expect(FileAccess.file_exists(paths.plaza), "scene startup must materialize its isolated plaza save")
	await _finish(owner, before)


func _capture(owner: Node, label: String) -> Image:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == VIEW_SIZE, "capture must preserve the acceptance viewport %s" % str(VIEW_SIZE))
	if captured != null:
		var path := output_directory.path_join(label + ".png")
		_expect(captured.save_png(path) == OK, "capture must save successfully")
		print("throw aim capture=%s size=%s" % [ProjectSettings.globalize_path(path), captured.get_size()])
	return captured


func _count_changed_pixels(before: Image, after: Image, region: Rect2i) -> int:
	if before == null or after == null:
		return 0
	var clipped: Rect2i = region.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.16:
				changed += 1
	return changed


func _finish(owner: Node, before: Dictionary) -> void:
	if not _saved_throw_aim_mode.is_empty():
		ThrowAimSettings.set_throw_aim_mode(_saved_throw_aim_mode)
	var registry: Object = owner.get("gameplay_modules")
	var mythic: Object = registry.get_cached_instance("mythic_item_runtime")
	if mythic != null:
		mythic.tear_down_venom_mist_fx(true)
	current_scene = null
	owner.queue_free()
	for _frame in range(6):
		await process_frame
	TowerFixture.end_feature_flag_scope()
	var after := Isolation.canonical_hashes()
	_expect(before == after, "canonical saves must have identical SHA256 after the QA")
	print("throw aim save SHA256 after=%s unchanged=%s" % [after, before == after])
	if failures.is_empty():
		print("active_item_throw_pointer_aim_battle_visual_qa: ok")
	else:
		for failure in failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
