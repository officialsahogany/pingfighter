extends SceneTree

# 피드백22-18 / 배치 CE — 건곤환문 차원문 번쩍.
#
# 계약: 한미량이 벽을 통과한 그 순간, **통과한 쪽 문 하나만** 번쩍인다.
# 양쪽이 같이 번쩍이면 오답이다. 통과 판정은 wrap_player_position 의 기존
# 두 분기가 전부이며 새 판정을 만들지 않는다.
#
# 이 씰이 공허 GREEN 이 아님을 보이려면 생산 코드에서 아래 하나를 어긋내라:
#   * _spawn_entry_flash_portal(-1) 를 _spawn_wall_portal_pair(...) 로 되돌리면
#     "한 번의 통과는 포탈 하나만 낳는다" 단언이 RED.
#   * 섬광 kind 접두사를 바꾸면 호스트 엔벨로프 단언이 RED.

const WarpGateState := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const WarpGatePresentation := preload("res://scripts/characters/smasher_warp_gate_presentation.gd")
const WarpGateFxHost := preload("res://scripts/characters/smasher_warp_gate_fx_host.gd")
const WarpGateFlashTextureCache := preload("res://scripts/effects/warp_gate_flash_texture_cache.gd")

const FIELD_WIDTH := 760.0
const PADDLE_SIZE := Vector2(155.0, 50.0)

var _failures: Array[String] = []


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "warp_gate"

	func get_skill_cost(skill_name: String) -> float:
		return 100.0 if skill_name == "warp_gate" else 0.0

	func get_cooldown_seconds(skill_name: String) -> float:
		return 50.0 if skill_name == "warp_gate" else 0.0


class FakeSkillState:
	func get_configured_cooldown_remaining(_skill_name: String, _current_msec: int, _skill_config: Object) -> float:
		return 0.0

	func trigger_configured_cooldown(_skill_name: String, _current_msec: int, _skill_config: Object) -> void:
		pass


class FakeAudio:
	var loop_active := false

	func play_warp_gate_loop() -> void:
		loop_active = true

	func stop_warp_gate_loop() -> void:
		loop_active = false

	func sync_warp_gate_loop(active: bool) -> void:
		loop_active = active


class FakeFeedback:
	func set_screen_shake(_duration: float, _strength: float) -> void:
		pass

	func trigger_gauge_flash() -> void:
		pass


func _init() -> void:
	_verify_only_the_crossed_wall_flashes()
	_verify_flash_kind_carries_its_own_identity()
	_verify_host_flash_envelope_is_slot_local()
	_verify_cleanup_paths_drop_the_flash()
	_verify_flash_fragments_are_prewarm_baked()

	if _failures.is_empty():
		print("warp_gate_entry_flash_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _build_active_warp_gate() -> Object:
	var warp_gate: Object = WarpGateState.new()
	var deps := {
		"skill_config": FakeSkillConfig.new(),
		"skill_state": FakeSkillState.new(),
		"audio": FakeAudio.new(),
		"feedback": FakeFeedback.new(),
	}
	var config := {
		"paddle_width": PADDLE_SIZE.x,
		"paddle_height": PADDLE_SIZE.y,
		"play_left": 0.0,
		"play_right": FIELD_WIDTH,
	}
	warp_gate.update_input({"down_pressed": true}, 1000, 150.0, Vector2(300.0, 700.0), config, deps)
	var activation: Dictionary = warp_gate.update_input(
		{"down_pressed": true}, 1510, 150.0, Vector2(300.0, 700.0), config, deps
	)
	_expect(bool(activation.get("activated", false)), "fixture should activate the warp gate through the production input path")
	_expect(warp_gate.is_active(), "fixture warp gate should be active before wrapping")
	return warp_gate


func _count_kind(portals: Array, kind: String) -> int:
	var count := 0
	for portal in portals:
		if portal is Dictionary and str((portal as Dictionary).get("kind", "")) == kind:
			count += 1
	return count


func _verify_only_the_crossed_wall_flashes() -> void:
	var warp_gate: Object = _build_active_warp_gate()
	var deps := {"current_msec": 2000}

	var portals_after_open: int = warp_gate.portals.size()
	_expect(portals_after_open == 2, "activation should open both wall doors (that leg is unchanged)")

	# 왼쪽 벽 통과.
	var left_wrap: Dictionary = warp_gate.wrap_player_position(Vector2(-4.0, 700.0), PADDLE_SIZE, 80.0, deps)
	_expect(bool(left_wrap.get("wrapped", false)), "left-wall overshoot should still wrap the player")
	_expect(
		warp_gate.portals.size() == portals_after_open + 1,
		"one crossing must spawn exactly one portal, a pair would flash both doors"
	)
	_expect(_count_kind(warp_gate.portals, "entry_flash_left") == 1, "crossing the left wall should flash the left door")
	_expect(_count_kind(warp_gate.portals, "entry_flash_right") == 0, "crossing the left wall must not flash the right door")
	_expect(int(warp_gate.last_entry_flash_side) == -1, "left crossing should record the left door as the entered side")
	var left_flash: Dictionary = warp_gate.portals[warp_gate.portals.size() - 1]
	_expect(int(left_flash.get("side", 0)) == -1, "left entry flash should carry the left side sign")
	_expect(bool(left_flash.get("wall_anchor", false)), "entry flash should stay pinned to the wall it crossed")
	_expect(is_equal_approx(float(left_flash.get("center", Vector2.ZERO).x), 0.0), "left entry flash should sit on the left wall")
	_expect(
		int(left_flash.get("life_msec", 0)) == int(WarpGateState.ENTRY_FLASH_LIFE_MSEC),
		"entry flash should use its own short life, not the long portal life"
	)
	_expect(
		int(WarpGateState.ENTRY_FLASH_LIFE_MSEC) < int(WarpGateState.PORTAL_LIFE_MSEC),
		"the entry flash must stay shorter than a regular portal burst"
	)

	# 오른쪽 벽 통과.
	var before_right: int = warp_gate.portals.size()
	var right_wrap: Dictionary = warp_gate.wrap_player_position(Vector2(609.0, 700.0), PADDLE_SIZE, 37.0, deps)
	_expect(bool(right_wrap.get("wrapped", false)), "right-wall overshoot should still wrap the player")
	_expect(
		warp_gate.portals.size() == before_right + 1,
		"the right crossing must also spawn exactly one portal"
	)
	_expect(_count_kind(warp_gate.portals, "entry_flash_right") == 1, "crossing the right wall should flash the right door")
	_expect(_count_kind(warp_gate.portals, "entry_flash_left") == 1, "the earlier left flash should not be duplicated by a right crossing")
	_expect(int(warp_gate.last_entry_flash_side) == 1, "right crossing should record the right door as the entered side")
	var right_flash: Dictionary = warp_gate.portals[warp_gate.portals.size() - 1]
	_expect(int(right_flash.get("side", 0)) == 1, "right entry flash should carry the right side sign")
	_expect(is_equal_approx(float(right_flash.get("center", Vector2.ZERO).x), FIELD_WIDTH), "right entry flash should sit on the right wall")

	# 벽에 닿기만 한 프레임은 통과가 아니다. 섬광도 없다.
	var resting: int = warp_gate.portals.size()
	var boundary: Dictionary = warp_gate.wrap_player_position(Vector2(0.0, 700.0), PADDLE_SIZE, 42.0, deps)
	_expect(not bool(boundary.get("wrapped", false)), "resting on the boundary should not wrap")
	_expect(warp_gate.portals.size() == resting, "a non-wrapping frame must not spawn an entry flash")


func _verify_flash_kind_carries_its_own_identity() -> void:
	var presentation: Object = WarpGatePresentation.new()
	var layout := {"game_offset": Vector2(40.0, 12.0), "render_scale": 1.5}
	var flash_state: Dictionary = presentation.build_portal_projection_for_tests(
		Vector2(0.0, 400.0), 190.0, 1.0, -1, "entry_flash_left", 0.0, 1234, Vector2.ZERO, layout
	)
	var active_state: Dictionary = presentation.build_portal_projection_for_tests(
		Vector2(0.0, 400.0), 190.0, 1.0, -1, "active", 0.0, 1234, Vector2.ZERO, layout
	)
	_expect(str(flash_state.get("kind", "")) == "entry_flash_left", "projection should preserve the entry flash kind")
	_expect(int(flash_state.get("side", 0)) == -1, "projection should preserve the crossed side")
	var flash_tint: Color = flash_state.get("tint", Color.BLACK)
	var active_tint: Color = active_state.get("tint", Color.BLACK)
	_expect(not flash_tint.is_equal_approx(active_tint), "entry flash should not reuse the steady door tint")
	var flash_hot: Color = flash_state.get("hot", Color.BLACK)
	_expect(flash_hot.r > 0.9 and flash_hot.g > 0.85, "entry flash hot colour should read as white-hot")
	# "entry_flash_*" 가 "enter*" 분기에 잘못 먹히면 주황이 나온다.
	var enter_state: Dictionary = presentation.build_portal_projection_for_tests(
		Vector2(0.0, 400.0), 190.0, 1.0, -1, "enter_left", 0.0, 1234, Vector2.ZERO, layout
	)
	_expect(
		not flash_tint.is_equal_approx(enter_state.get("tint", Color.BLACK)),
		"entry flash must not fall through to the enter-portal branch"
	)


func _verify_host_flash_envelope_is_slot_local() -> void:
	var host: Node2D = WarpGateFxHost.new()
	get_root().add_child(host)
	host.sync_state([
		_build_state(Vector2(60.0, 400.0), 220.0, -1, "active", 1000),
		_build_state(Vector2(700.0, 400.0), 220.0, 1, "active", 1000),
		_build_state(Vector2(60.0, 400.0), 180.0, -1, "entry_flash_left", 5555),
	], true)

	_expect(host.visible, "host should be visible while a crossing flashes")
	# 점화 여부는 시간과 무관하게 판정한다. 엔벨로프는 상승 구간 시작점이라
	# 0 에서 출발하므로 그 값으로는 "떴다"를 물을 수 없다.
	_expect(host.is_entry_flash_armed_for_tests(2), "the crossed door slot should arm its flash")
	_expect(not host.is_entry_flash_armed_for_tests(0), "the steady left door must not arm a flash on its own")
	_expect(not host.is_entry_flash_armed_for_tests(1), "the opposite door must never arm a flash")
	_expect(host.is_entry_flash_emitting_for_tests(2), "the crossed door should fire its one-shot flash burst")
	_expect(not host.is_entry_flash_emitting_for_tests(0), "the steady left door should not fire a flash burst")
	_expect(not host.is_entry_flash_emitting_for_tests(1), "the opposite door should not fire a flash burst")

	# 엔벨로프 모양: 정점에서 강하고, 총 길이를 넘기면 완전히 꺼진다.
	host.seed_entry_flash_elapsed_for_tests(2, 0.055)
	_expect(host.get_entry_flash_for_tests(2) > 0.9, "the flash should peak right after the crossing")
	_expect(is_equal_approx(host.get_entry_flash_for_tests(0), 0.0), "seeding the crossed door must not light the steady door")
	_expect(is_equal_approx(host.get_entry_flash_for_tests(1), 0.0), "seeding the crossed door must not light the opposite door")
	host.seed_entry_flash_elapsed_for_tests(2, 0.200)
	var decayed: float = host.get_entry_flash_for_tests(2)
	_expect(decayed > 0.0 and decayed < 0.9, "the flash should still be decaying at 200ms (got %f)" % decayed)
	host.seed_entry_flash_elapsed_for_tests(2, 0.500)
	_expect(is_equal_approx(host.get_entry_flash_for_tests(2), 0.0), "the flash should be fully gone well inside half a second")

	host.sync_state([], false)
	host.queue_free()


func _verify_cleanup_paths_drop_the_flash() -> void:
	var warp_gate: Object = _build_active_warp_gate()
	warp_gate.wrap_player_position(Vector2(-4.0, 700.0), PADDLE_SIZE, 80.0, {"current_msec": 2000})
	_expect(_count_kind(warp_gate.portals, "entry_flash_left") == 1, "cleanup fixture should have a live flash first")

	# 득점 / 서브 대기 / 라운드 재시작은 전부 reset_round 로 내려온다.
	warp_gate.reset_round()
	_expect(warp_gate.portals.is_empty(), "round cleanup should drop every portal including the entry flash")
	_expect(int(warp_gate.last_entry_flash_side) == 0, "round cleanup should forget the entered side")

	warp_gate.wrap_player_position(Vector2(-4.0, 700.0), PADDLE_SIZE, 80.0, {"current_msec": 2600})
	_expect(warp_gate.portals.is_empty(), "an inactive warp gate must not flash a door")

	var warp_gate_reset: Object = _build_active_warp_gate()
	warp_gate_reset.wrap_player_position(Vector2(609.0, 700.0), PADDLE_SIZE, 37.0, {"current_msec": 2000})
	warp_gate_reset.reset()
	_expect(warp_gate_reset.portals.is_empty(), "reset / cancel / stage transition should drop the entry flash")
	_expect(int(warp_gate_reset.last_entry_flash_side) == 0, "reset should forget the entered side")

	var host: Node2D = WarpGateFxHost.new()
	get_root().add_child(host)
	host.sync_state([_build_state(Vector2(60.0, 400.0), 180.0, -1, "entry_flash_left", 7777)], true)
	host.seed_entry_flash_elapsed_for_tests(0, 0.055)
	_expect(host.is_entry_flash_armed_for_tests(0), "host fixture should hold a live flash before cleanup")
	_expect(host.get_entry_flash_for_tests(0) > 0.9, "host fixture flash should be at peak before cleanup")
	host.set_active(false)
	_expect(not host.is_entry_flash_armed_for_tests(0), "hiding the host should disarm the flash")
	_expect(is_equal_approx(host.get_entry_flash_for_tests(0), 0.0), "hiding the host should drop the flash envelope")
	_expect(not host.is_entry_flash_emitting_for_tests(0), "hiding the host should stop the one-shot flash burst")
	host.queue_free()


func _verify_flash_fragments_are_prewarm_baked() -> void:
	WarpGateFlashTextureCache.reset_for_test()
	_expect(not WarpGateFlashTextureCache.is_prewarmed(), "the flash cache should start cold after a reset")
	var steps := 0
	while not WarpGateFlashTextureCache.prewarm_step():
		steps += 1
		if steps > 8:
			break
	_expect(steps == 3, "each prewarm step should bake exactly one flash fragment")
	_expect(WarpGateFlashTextureCache.is_prewarmed(), "prewarm should leave every flash fragment baked")

	var seam: Texture2D = WarpGateFlashTextureCache.get_seam_texture()
	var streak: Texture2D = WarpGateFlashTextureCache.get_streak_texture()
	var crown: Texture2D = WarpGateFlashTextureCache.get_crown_texture()
	_expect(seam != null and seam.get_size() == Vector2(64.0, 256.0), "seam fragment should bake tall for the door slit")
	_expect(streak != null and streak.get_size() == Vector2(256.0, 64.0), "streak fragment should bake wide for the side blast")
	_expect(crown != null and crown.get_size() == Vector2(192.0, 192.0), "crown fragment should bake square for the spike ring")

	var presentation: Object = WarpGatePresentation.new()
	var prewarm_steps := 0
	while not presentation.prewarm_step():
		prewarm_steps += 1
		if prewarm_steps > 24:
			break
	_expect(prewarm_steps <= 24, "the warp gate prewarm chain should terminate")
	_expect(WarpGateFlashTextureCache.is_prewarmed(), "the presentation prewarm chain should include the flash fragments")


func _build_state(center: Vector2, size: float, side: int, kind: String, spawn_msec: int) -> Dictionary:
	return {
		"screen_center": center,
		"screen_size": size,
		"side": side,
		"kind": kind,
		"alpha": 1.0,
		"progress": 0.0,
		"spawn_msec": spawn_msec,
		"tint": Color(0.98, 0.62, 1.0, 0.96),
		"hot": Color(1.0, 0.94, 0.72),
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
