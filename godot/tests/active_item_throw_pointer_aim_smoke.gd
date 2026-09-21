extends SceneTree

# 투척류 포인터 조준 홀드 씰 (사용자 결정 2026-09-21).
# 계약: (1) 포인터가 없으면 종전처럼 즉시 와인드업(자동 목표) — 픽스처·헤드리스 무변.
# (2) 포인터가 있으면 투척류는 무장 홀드로 남고 시계로 릴리즈되지 않으며 플레이어 제어를 잠그지 않는다.
# (3) 홀드 중 화살표는 포인터를 따르고 부채꼴(±55°) 밖으로 접힌다.
# (4) 좌클릭 확정 = (포인터 각 ± 조준 오차) 방향선 × 착지 줄 교점이 목표, 종전 와인드업(준비동작 전체) 동안만 잠금.
#     오차는 확정 때 한 번(아이템 오차 × 0.4), 릴리즈 시 무작위 오차는 0 — 목표까지는 정확히 날아간다.
# (5) 같은 번호키 재입력 = 취소 + 아이템·쿨다운 앵커·기력 보너스 복구.
# (6) 입력 라우터는 좌클릭 press 만 받고 캐릭터 입력 리더의 주 포인터를 억제한다.
# (7) 부메랑·귀주뢰는 포인터가 있어도 종전 즉시 경로.

const ActiveItemThrowAim := preload("res://scripts/items/active_item_throw_aim.gd")
const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const ThrowAimInputRouter := preload("res://scripts/core/battle_active_item_throw_aim_input_router.gd")
const AimGaugeDrawer := preload("res://scripts/hud/aim_gauge_drawer.gd")

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var active_item_slots: Array = []
	var player_pos := Vector2(300.0, 700.0)
	var boss_pos := Vector2(330.0, 25.0)
	var special_gauge := 0.0
	var special_gauge_max := 500.0
	var playfield_width := 760.0
	var selected_character_type := "smasher"
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class FakeAudio:
	extends RefCounted

	var calls: Array[String] = []

	func play_throw_before() -> void:
		calls.append("play_throw_before")

	func play_active_item() -> void:
		calls.append("play_active_item")

	func play_throw() -> void:
		calls.append("play_throw")


class FakeHudState:
	extends RefCounted

	var selected_index := 0

	func set_selected_index(index: int) -> void:
		selected_index = index

	func get_selected_index() -> int:
		return selected_index


class FakePerkState:
	extends RefCounted

	var gauge_bonus := 40.0

	func get_active_item_use_gauge_bonus() -> float:
		return gauge_bonus


class FakeInputReader:
	extends RefCounted

	var suppress_calls := 0

	func suppress_primary_pointer_until_release() -> void:
		suppress_calls += 1


class FakeTower:
	extends RefCounted

	var recorded: Array[String] = []
	var refunded: Array[String] = []

	func record_active_item_use(item_id: String) -> void:
		recorded.append(item_id)

	func refund_active_item_use(item_id: String) -> void:
		refunded.append(item_id)


class FakeRegistry:
	extends RefCounted

	var audio := FakeAudio.new()
	var hud_state := FakeHudState.new()
	var perk_state := FakePerkState.new()
	var input_reader := FakeInputReader.new()
	var tower := FakeTower.new()
	var active_item_runtime: Object = null

	func get_instance(key: String) -> Object:
		match key:
			"game_audio":
				return audio
			"active_item_hud_state":
				return hud_state
			"runtime_perk_state":
				return perk_state
			"smasher_input_reader":
				return input_reader
			"tower_ascent_flow_owner":
				return tower
			"active_item_runtime":
				return active_item_runtime
		return null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FakeLayoutModule:
	extends RefCounted

	func build_game_layout(_view_size: Vector2, _game_width: float, _game_height: float) -> Dictionary:
		return {"game_offset": Vector2(150.0, 55.0), "game_size": Vector2(1520.0, 1500.0), "render_scale": 2.0}


class FakeLayoutRegistry:
	extends RefCounted

	var layout := FakeLayoutModule.new()

	func get_cached_instance(key: String) -> Object:
		if key == "battle_view_layout":
			return layout
		return null


class ProbeCanvas:
	extends Node2D

	var draw_calls := 0

	func _draw() -> void:
		draw_calls += 1
		AimGaugeDrawer.draw(self, Vector2(300.0, 600.0), 20.0)
		AimGaugeDrawer.draw(self, Vector2(300.0, 600.0), -70.0, 58.0, null, null)


func _init() -> void:
	_verify_fixture_without_pointer_keeps_immediate_windup()
	_verify_pointer_arms_hold_without_time_release_or_control_lock()
	_verify_hold_tracks_pointer_and_clamps_to_fan()
	_verify_click_confirms_direction_landing_row_and_release_phase()
	_verify_confirmed_release_flies_exactly_along_aim()
	_verify_confirm_aim_error_varies_and_stays_bounded()
	_verify_boomerang_and_spider_mine_skip_pointer_aim()
	_verify_runtime_cancel_restores_item_cooldown_and_gauge()
	_verify_same_slot_key_cancels_before_slot_controller_reads_it()
	_verify_input_router_confirms_left_press_and_suppresses_reader()
	_verify_aim_helpers()
	_verify_gauge_drawer_draws_textured_and_procedural()


func _finish() -> void:
	if _failures.is_empty():
		print("active_item_throw_pointer_aim_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _make_controller() -> Object:
	var controller: Object = ActiveItemThrowController.new()
	controller.field_width = 760.0
	return controller


func _verify_fixture_without_pointer_keeps_immediate_windup() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var before_msec: int = Time.get_ticks_msec()
	_expect(controller.activate_grenade(owner, registry), "grenade activation should queue without a pointer")
	_expect(controller.pending_throws.size() == 1, "fixture activation should queue exactly one pending throw")
	if controller.pending_throws.is_empty():
		return
	var pending: Dictionary = controller.pending_throws[0]
	_expect(not ActiveItemThrowAim.is_hold(pending), "no pointer (RefCounted fixture) must keep the immediate windup path")
	_expect(not pending.has(ActiveItemThrowAim.AIM_ERROR_SCALE_KEY), "immediate windup must keep the random aim error")
	var release_delta: int = int(pending.get("release_msec", 0)) - before_msec
	_expect(release_delta >= 600 and release_delta <= 700, "immediate windup keeps its 600ms wall-clock release, got %d" % release_delta)
	_expect(controller.is_player_control_locked(), "immediate windup keeps the player control lock")
	_expect(registry.audio.calls.has("play_throw_before"), "immediate windup plays the throw-before cue at activation")


func _verify_pointer_arms_hold_without_time_release_or_control_lock() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	controller.pointer_aim_override = {"available": true, "position": Vector2(500.0, 300.0)}
	_expect(controller.activate_grenade(owner, registry), "grenade activation should arm a pointer-aim hold")
	_expect(controller.pending_throws.size() == 1, "pointer activation should queue exactly one pending throw")
	if controller.pending_throws.is_empty():
		return
	var pending: Dictionary = controller.pending_throws[0]
	_expect(ActiveItemThrowAim.is_hold(pending), "pointer activation must arm a hold")
	_expect(controller.has_aim_hold(), "controller should report the armed hold")
	_expect(int(pending.get("release_msec", 0)) == ActiveItemThrowAim.HOLD_RELEASE_SENTINEL_MSEC, "hold must not carry a wall-clock release")
	_expect(is_zero_approx(float(pending.get(ActiveItemThrowAim.AIM_ERROR_SCALE_KEY, 1.0))), "pointer-aimed throw must zero the random aim error")
	_expect(is_equal_approx(float(pending.get(ActiveItemThrowAim.LANDING_Y_KEY, -1.0)), owner.boss_pos.y + 20.0), "hold keeps the grenade landing row (boss y + 20)")
	_expect(controller.is_throw_windup_active(), "hold counts as an active windup (blocks a second throwable, keeps the refund backup)")
	_expect(not controller.is_player_control_locked(), "hold must NOT lock player control (move/skills stay free while aiming)")
	_expect(not registry.audio.calls.has("play_throw_before"), "hold defers the throw-before cue to the click")
	_expect(not controller.activate_flare(owner, registry), "second throwable must be refused while a hold is armed")
	_expect(controller.pending_throws.size() == 1, "refused second throwable must not enqueue")
	# 시계로는 절대 릴리즈되지 않는다.
	for _tick in range(5):
		controller.update(owner, registry, 1.0 / 60.0)
	_expect(controller.pending_throws.size() == 1 and controller.grenades.is_empty(), "hold must survive physics ticks without releasing")
	var context: Dictionary = controller.get_actor_draw_context()
	_expect(not bool(context.get("active_item_throw_windup_active", false)), "hold must not tilt the player sprite (no windup pose while aiming)")


func _verify_hold_tracks_pointer_and_clamps_to_fan() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	controller.pointer_aim_override = {"available": true, "position": Vector2(700.0, 300.0)}
	_expect(controller.activate_tear_gas(owner, registry), "tear gas should arm a hold")
	controller.update(owner, registry, 1.0 / 60.0)
	var hold: Dictionary = controller.get_aim_hold()
	var origin: Vector2 = hold.get(ActiveItemThrowAim.ORIGIN_KEY, Vector2.ZERO)
	_expect(is_equal_approx(origin.x, owner.player_pos.x + 155.0 * 0.5), "gauge origin x should sit at the paddle center")
	_expect(is_equal_approx(origin.y, owner.player_pos.y - ActiveItemThrowAim.GAUGE_PLAYER_GAP), "gauge origin y should sit GAUGE_PLAYER_GAP above the paddle")
	var right_angle: float = float(hold.get(ActiveItemThrowAim.ANGLE_KEY, 0.0))
	_expect(right_angle > 0.0, "pointer to the right must turn the arrow right (positive), got %f" % right_angle)
	controller.pointer_aim_override = {"available": true, "position": Vector2(0.0, 300.0)}
	controller.update(owner, registry, 1.0 / 60.0)
	var left_angle: float = float(controller.get_aim_hold().get(ActiveItemThrowAim.ANGLE_KEY, 0.0))
	_expect(left_angle < 0.0, "pointer to the left must turn the arrow left (negative), got %f" % left_angle)
	controller.pointer_aim_override = {"available": true, "position": Vector2(2000.0, origin.y + 5.0)}
	controller.update(owner, registry, 1.0 / 60.0)
	var clamped: float = float(controller.get_aim_hold().get(ActiveItemThrowAim.ANGLE_KEY, 0.0))
	_expect(is_equal_approx(clamped, ActiveItemThrowAim.MAX_ANGLE_DEGREES), "pointer below/aside must clamp to the fan edge (+55), got %f" % clamped)
	# 플레이어가 움직이면 손·원점이 따라간다.
	owner.player_pos.x = 100.0
	controller.update(owner, registry, 1.0 / 60.0)
	var moved: Dictionary = controller.get_aim_hold()
	_expect(is_equal_approx((moved.get("start_position", Vector2.ZERO) as Vector2).x, 100.0 + 155.0 * 0.5), "hold start position must follow the player")
	_expect(is_equal_approx((moved.get(ActiveItemThrowAim.ORIGIN_KEY, Vector2.ZERO) as Vector2).x, 100.0 + 155.0 * 0.5), "gauge origin must follow the player")


func _verify_click_confirms_direction_landing_row_and_release_phase() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	controller.pointer_aim_override = {"available": true, "position": Vector2(380.0, 300.0)}
	_expect(controller.activate_grenade(owner, registry), "grenade should arm a hold")
	controller.update(owner, registry, 1.0 / 60.0)
	var start: Vector2 = Vector2(owner.player_pos.x + 77.5, owner.player_pos.y + 25.0)
	var origin: Vector2 = ActiveItemThrowAim.gauge_origin(start, owner.player_pos)
	var pointer := Vector2(origin.x + 200.0, origin.y - 300.0)
	var before_msec: int = Time.get_ticks_msec()
	_expect(controller.confirm_aim_hold(pointer, owner, registry), "click must confirm the armed hold")
	_expect(not controller.has_aim_hold(), "confirmed throw is no longer a hold")
	_expect(controller.pending_throws.size() == 1, "confirm keeps the single pending throw")
	if controller.pending_throws.is_empty():
		return
	var pending: Dictionary = controller.pending_throws[0]
	var pointer_angle: float = ActiveItemThrowAim.angle_toward(origin, pointer)
	var error_degrees: float = ActiveItemThrowAim.pointer_aim_error_degrees(controller, "grenade")
	_expect(is_equal_approx(error_degrees, 15.0 * ActiveItemThrowAim.POINTER_AIM_ERROR_SCALE), "grenade pointer aim error = GRENADE_AIM_ERROR_DEGREES x scale, got %f" % error_degrees)
	_expect(is_equal_approx(float(pending.get(ActiveItemThrowAim.POINTER_ANGLE_KEY, -999.0)), pointer_angle), "confirm keeps the raw pointer angle")
	var angle: float = float(pending.get(ActiveItemThrowAim.ANGLE_KEY, -999.0))
	_expect(absf(angle - pointer_angle) <= error_degrees + 0.0001, "confirmed angle must stay within the pointer aim error (%f deg): pointer %f confirmed %f" % [error_degrees, pointer_angle, angle])
	var landing_y: float = owner.boss_pos.y + 20.0
	var expected_x: float = clampf(ActiveItemThrowAim.landing_x(start, angle, landing_y), 190.0, 760.0 - 190.0)
	var target: Vector2 = pending.get("target_position", Vector2.ZERO)
	_expect(is_equal_approx(target.y, landing_y), "confirmed target keeps the item landing row, got %f" % target.y)
	_expect(is_equal_approx(target.x, expected_x), "confirmed target x must be the (error-adjusted) aim line at the landing row (radial-clamped): expected %f got %f" % [expected_x, target.x])
	var windup: int = int(pending.get("windup_msec", 0))
	var release_msec: int = int(pending.get("release_msec", 0))
	var start_msec: int = int(pending.get("start_msec", 0))
	_expect(release_msec - start_msec == windup, "confirm must keep the full windup span")
	var release_delta: int = release_msec - before_msec
	_expect(release_delta >= windup - 1 and release_delta <= windup + 40, "confirm must replay the whole classic windup (%d ms) so the throw preparation motion is kept, got %d" % [windup, release_delta])
	_expect(controller.is_player_control_locked(), "the windup after the click locks player control like the classic throw")
	_expect(registry.audio.calls.has("play_throw_before"), "confirm plays the throw-before cue")
	var context: Dictionary = controller.get_actor_draw_context()
	_expect(bool(context.get("active_item_throw_windup_active", false)), "the windup after the click drives the player throw pose")
	_expect(float(context.get("active_item_throw_windup_progress", 1.0)) <= 0.1, "pose progress must start from the raise phase (0) so the preparation motion plays, got %f" % float(context.get("active_item_throw_windup_progress", 1.0)))
	_expect(not controller.confirm_aim_hold(pointer, owner, registry), "a second click has nothing to confirm")


func _verify_confirmed_release_flies_exactly_along_aim() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	controller.pointer_aim_override = {"available": true, "position": Vector2(380.0, 300.0)}
	_expect(controller.activate_grenade(owner, registry), "grenade should arm a hold")
	controller.update(owner, registry, 1.0 / 60.0)
	var start: Vector2 = Vector2(owner.player_pos.x + 77.5, owner.player_pos.y + 25.0)
	var origin: Vector2 = ActiveItemThrowAim.gauge_origin(start, owner.player_pos)
	var pointer := Vector2(origin.x - 60.0, origin.y - 400.0)
	_expect(controller.confirm_aim_hold(pointer, owner, registry), "click must confirm")
	if controller.pending_throws.is_empty():
		return
	var target: Vector2 = controller.pending_throws[0].get("target_position", Vector2.ZERO)
	# 릴리즈 시계를 과거로 당겨 프로덕션 릴리즈 경로를 관통시킨다.
	controller.pending_throws[0]["release_msec"] = Time.get_ticks_msec() - 1
	controller.update(owner, registry, 1.0 / 60.0)
	_expect(controller.pending_throws.is_empty(), "past release clock must release the confirmed throw")
	_expect(controller.grenades.size() == 1, "release must spawn one grenade")
	if controller.grenades.is_empty():
		return
	var grenade: Dictionary = controller.grenades[0]
	var velocity: Vector2 = grenade.get("velocity", Vector2.ZERO)
	var expected_direction: Vector2 = (target - start).normalized()
	var deviation_degrees: float = rad_to_deg(velocity.normalized().angle_to(expected_direction))
	_expect(absf(deviation_degrees) < 0.01, "pointer-aimed grenade must fly exactly toward its confirmed target (release adds no second error), deviation %f deg" % deviation_degrees)
	_expect((grenade.get("target_position", Vector2.ZERO) as Vector2).is_equal_approx(target), "spawned grenade keeps the confirmed target")


func _verify_confirm_aim_error_varies_and_stays_bounded() -> void:
	# 같은 포인터로 여러 번 확정하면 오차가 실제로 퍼지고(0 이 아님) 반폭을 넘지 않으며 부채꼴 안에 머문다.
	seed(0x41A1)
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var start: Vector2 = Vector2(owner.player_pos.x + 77.5, owner.player_pos.y + 25.0)
	var origin: Vector2 = ActiveItemThrowAim.gauge_origin(start, owner.player_pos)
	var pointer := Vector2(origin.x + 30.0, origin.y - 400.0)
	var pointer_angle: float = ActiveItemThrowAim.angle_toward(origin, pointer)
	var max_abs_deviation := 0.0
	var distinct_angles: Dictionary = {}
	for _sample in range(24):
		var controller: Object = _make_controller()
		controller.pointer_aim_override = {"available": true, "position": pointer}
		_expect(controller.activate_tear_gas(owner, registry), "tear gas should arm for the aim error sample")
		_expect(controller.confirm_aim_hold(pointer, owner, registry), "sample click must confirm")
		if controller.pending_throws.is_empty():
			continue
		var angle: float = float(controller.pending_throws[0].get(ActiveItemThrowAim.ANGLE_KEY, 0.0))
		distinct_angles[snappedf(angle, 0.001)] = true
		max_abs_deviation = maxf(max_abs_deviation, absf(angle - pointer_angle))
		_expect(absf(angle) <= ActiveItemThrowAim.MAX_ANGLE_DEGREES + 0.0001, "error-adjusted angle must stay inside the fan")
	var tear_gas_error: float = ActiveItemThrowAim.pointer_aim_error_degrees(_make_controller(), "tear_gas")
	_expect(is_equal_approx(tear_gas_error, 12.0 * ActiveItemThrowAim.POINTER_AIM_ERROR_SCALE), "tear gas pointer aim error = TEAR_GAS_AIM_ERROR_DEGREES x scale, got %f" % tear_gas_error)
	_expect(distinct_angles.size() >= 8, "confirm-time aim error must actually vary between throws (distinct angles %d)" % distinct_angles.size())
	_expect(max_abs_deviation > 0.5, "confirm-time aim error must be non-trivial, max deviation %f" % max_abs_deviation)
	_expect(max_abs_deviation <= tear_gas_error + 0.0001, "confirm-time aim error must never exceed its half-width %f, got %f" % [tear_gas_error, max_abs_deviation])
	_expect(is_equal_approx(ActiveItemThrowAim.pointer_aim_error_degrees(_make_controller(), "banana"), ActiveItemThrowAim.POINTER_AIM_DEFAULT_ERROR_DEGREES * ActiveItemThrowAim.POINTER_AIM_ERROR_SCALE), "items without an aim-error constant use the default x scale")


func _verify_boomerang_and_spider_mine_skip_pointer_aim() -> void:
	var controller: Object = _make_controller()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	controller.pointer_aim_override = {"available": true, "position": Vector2(380.0, 300.0)}
	_expect(controller.activate_boomerang(owner, registry), "boomerang should activate")
	_expect(controller.pending_throws.size() == 1 and not ActiveItemThrowAim.is_hold(controller.pending_throws[0]), "boomerang (homing) must keep the immediate windup even with a pointer")
	_expect(controller.is_player_control_locked(), "boomerang windup keeps the classic control lock")
	_expect(not ActiveItemThrowAim.is_pointer_aim_item("spider_mine"), "spider mine (deploy) is not a pointer-aim item")
	for item_name in ["grenade", "flare", "tear_gas", "dynamite", "molotov", "banana", "soap"]:
		_expect(ActiveItemThrowAim.is_pointer_aim_item(item_name), "%s must be a pointer-aim item" % item_name)


func _make_runtime(owner: FakeOwner, registry: FakeRegistry, item_name: String) -> Object:
	var runtime: Object = ActiveItemRuntime.new()
	var guard := 0
	while not bool(runtime.prewarm_initialization_step()):
		guard += 1
		if guard > 64:
			_failures.append("active item runtime staged initialization did not finish")
			break
	registry.active_item_runtime = runtime
	owner.active_item_slots = [runtime.item_catalog.build_item_by_name(item_name)]
	runtime.throw_controller.pointer_aim_override = {"available": true, "position": Vector2(380.0, 300.0)}
	return runtime


func _verify_runtime_cancel_restores_item_cooldown_and_gauge() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = _make_runtime(owner, registry, "molotov")
	var prior_anchor: int = int(runtime.slot_controller.last_item_use_msec)
	_expect(runtime.use_slot(0, owner, registry), "slot use should arm the molotov hold")
	_expect(owner.active_item_slots.is_empty(), "armed hold consumes the slot until it is thrown or cancelled")
	_expect(runtime.has_throw_aim_hold(), "runtime should report the armed hold")
	_expect(runtime.pending_throw_recovery.has_pending_backup(), "armed hold must keep the refund backup")
	_expect(is_equal_approx(owner.special_gauge, 40.0), "item use gauge bonus applies at arm time")
	_expect(registry.tower.recorded == ["molotov"], "tower use record fires at arm time")
	_expect(not runtime.is_player_control_locked(), "runtime lock must stay open while aiming")
	_expect(runtime.cancel_throw_aim_hold(owner, registry), "cancel must succeed while a hold is armed")
	_expect(not runtime.has_throw_aim_hold() and runtime.throw_controller.pending_throws.is_empty(), "cancel clears the hold")
	_expect(owner.active_item_slots.size() == 1 and str(owner.active_item_slots[0].get("name", "")) == "molotov", "cancel restores the molotov to its slot")
	_expect(int(runtime.slot_controller.last_item_use_msec) == prior_anchor, "cancel restores the global cooldown anchor")
	_expect(is_zero_approx(owner.special_gauge), "cancel refunds the item use gauge bonus")
	_expect(registry.tower.refunded == ["molotov"], "cancel refunds the tower use record")
	_expect(not runtime.pending_throw_recovery.has_pending_backup(), "cancel consumes the refund backup")
	_expect(not runtime.cancel_throw_aim_hold(owner, registry), "cancel without a hold is a no-op")
	_expect(owner.redraw_requests > 0, "cancel requests a battle redraw")


func _verify_same_slot_key_cancels_before_slot_controller_reads_it() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = _make_runtime(owner, registry, "banana")
	_expect(runtime.use_slot(0, owner, registry), "slot use should arm the banana hold")
	_expect(runtime.has_throw_aim_hold(), "banana hold armed")
	# 같은 번호키(슬롯 0 = KEY_1) 에지를 실제 Input 상태로 만든다.
	var key_event := InputEventKey.new()
	key_event.keycode = KEY_1
	key_event.physical_keycode = KEY_1
	key_event.pressed = true
	Input.parse_input_event(key_event)
	Input.flush_buffered_events()
	if not Input.is_key_pressed(KEY_1):
		_failures.append("headless Input must register the synthesized KEY_1 press for the cancel gesture leg")
		return
	runtime.update(owner, registry, 1.0 / 60.0)
	_expect(not runtime.has_throw_aim_hold(), "same slot key press must cancel the hold")
	_expect(owner.active_item_slots.size() == 1 and str(owner.active_item_slots[0].get("name", "")) == "banana", "cancel gesture restores the banana; the slot controller must not re-use it on the same edge")
	_expect(bool(runtime.slot_controller.slot_key_pressed.get(0, false)), "cancel gesture records the key as pressed so the slot controller sees no fresh edge")
	var release_event := InputEventKey.new()
	release_event.keycode = KEY_1
	release_event.physical_keycode = KEY_1
	release_event.pressed = false
	Input.parse_input_event(release_event)
	Input.flush_buffered_events()
	runtime.update(owner, registry, 1.0 / 60.0)
	_expect(owner.active_item_slots.size() == 1, "key release frame must not use the restored banana")


func _verify_input_router_confirms_left_press_and_suppresses_reader() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var runtime: Object = _make_runtime(owner, registry, "grenade")
	var router: Object = ThrowAimInputRouter.new()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(500.0, 200.0)
	_expect(not router.handle_input(press, owner, registry), "left press without a hold must pass through")
	_expect(runtime.use_slot(0, owner, registry), "slot use should arm the grenade hold")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	_expect(not router.handle_input(right, owner, registry), "right press must not confirm a hold")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	_expect(not router.handle_input(release, owner, registry), "left release must not confirm a hold")
	_expect(runtime.has_throw_aim_hold(), "non-confirming events leave the hold armed")
	_expect(router.handle_input(press, owner, registry), "left press must confirm the armed hold")
	_expect(not runtime.has_throw_aim_hold(), "router confirm releases the hold into its release phase")
	_expect(registry.input_reader.suppress_calls == 1, "router must suppress the character input reader primary pointer once")
	var pending: Dictionary = runtime.throw_controller.pending_throws[0] if not runtime.throw_controller.pending_throws.is_empty() else {}
	var start := Vector2(owner.player_pos.x + 77.5, owner.player_pos.y + 25.0)
	var origin: Vector2 = ActiveItemThrowAim.gauge_origin(start, owner.player_pos)
	# 픽스처 오너에는 뷰포트가 없어 레이아웃 폴백(중앙 정렬·배율 1)이 이벤트 좌표를 그대로 전장 좌표로 쓴다.
	var expected_angle: float = ActiveItemThrowAim.angle_toward(origin, press.position)
	_expect(is_equal_approx(float(pending.get(ActiveItemThrowAim.POINTER_ANGLE_KEY, -999.0)), expected_angle), "router must aim from the event position")
	_expect(not router.handle_input(press, owner, registry), "a second press after confirm passes through (nothing armed)")


func _verify_aim_helpers() -> void:
	var origin := Vector2(300.0, 600.0)
	_expect(is_zero_approx(ActiveItemThrowAim.angle_toward(origin, origin + Vector2(0.0, -100.0))), "straight up is 0 degrees")
	_expect(is_equal_approx(ActiveItemThrowAim.angle_toward(origin, origin + Vector2(100.0, -100.0)), 45.0), "up-right is +45 degrees")
	_expect(is_equal_approx(ActiveItemThrowAim.angle_toward(origin, origin + Vector2(-100.0, -100.0)), -45.0), "up-left is -45 degrees")
	_expect(is_equal_approx(ActiveItemThrowAim.angle_toward(origin, origin + Vector2(-100.0, 100.0)), -55.0), "down-left clamps to -55")
	_expect(is_zero_approx(ActiveItemThrowAim.angle_toward(origin, origin)), "pointer on the origin keeps the arrow up")
	var start := Vector2(377.5, 725.0)
	_expect(is_equal_approx(ActiveItemThrowAim.landing_x(start, 0.0, 45.0), 377.5), "0 degrees lands straight above")
	_expect(is_equal_approx(ActiveItemThrowAim.landing_x(start, 45.0, 45.0), 377.5 + 680.0), "45 degrees lands rise px to the right")
	_expect(is_equal_approx(ActiveItemThrowAim.landing_x(start, -45.0, 45.0), 377.5 - 680.0), "-45 degrees lands rise px to the left")
	var direction: Vector2 = ActiveItemThrowAim.direction_from_angle(45.0)
	_expect(direction.is_equal_approx(Vector2(1.0, -1.0).normalized()), "direction_from_angle matches the angle convention")
	# 뷰포트 → 전장: 레이아웃 모듈이 있으면 그 오프셋·배율을 쓴다.
	var layout_registry := FakeLayoutRegistry.new()
	var playfield: Vector2 = ActiveItemThrowAim.viewport_to_playfield(Vector2(150.0 + 380.0 * 2.0, 55.0 + 100.0 * 2.0), Vector2(2000.0, 1500.0), null, layout_registry)
	_expect(playfield.is_equal_approx(Vector2(380.0, 100.0)), "viewport_to_playfield must undo the layout offset and scale, got %s" % str(playfield))
	_expect(not ActiveItemThrowAim.is_pointer_aim_available(FakeOwner.new()), "RefCounted fixture owner has no pointer")
	_expect(ActiveItemThrowAim.is_pointer_aim_available(FakeOwner.new(), {"available": true}), "override can force pointer availability")


func _verify_gauge_drawer_draws_textured_and_procedural() -> void:
	_expect(AimGaugeDrawer.FAN_TEXTURE != null and AimGaugeDrawer.ARROW_TEXTURE != null, "gauge textures must preload")
	var probe := ProbeCanvas.new()
	root.add_child(probe)
	probe.queue_redraw()
	var callback := Callable(self, "_finish_after_probe").bind(probe)
	callback.call_deferred()


func _finish_after_probe(probe: Node2D) -> void:
	# 트리에 붙은 CanvasItem 의 실제 _draw 를 기다린다(드로우 관통, GRT-051 계열).
	var frames := 0
	while probe.draw_calls == 0 and frames < 30:
		await process_frame
		frames += 1
	_expect(probe.draw_calls > 0, "gauge drawer must survive a real _draw pass (textured + procedural fallback)")
	probe.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
