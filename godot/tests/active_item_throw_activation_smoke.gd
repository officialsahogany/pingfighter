extends SceneTree

const ActiveItemThrowActivation := preload("res://scripts/items/active_item_throw_activation.gd")
const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 680.0)
	var boss_pos := Vector2(330.0, 55.0)


class FakeAudio:
	extends RefCounted

	var calls: Array[String] = []

	func play_throw_before() -> void:
		calls.append("play_throw_before")

	func play_active_item() -> void:
		calls.append("play_active_item")


class FakeRuntime:
	extends RefCounted

	func is_reinforced_boomerang_gauntlet_equipped() -> bool:
		return true

	func get_boomerang_launch_speed_multiplier() -> float:
		return 1.4

	func get_boomerang_homing_multiplier() -> float:
		return 1.3

	func get_boomerang_knockback_multiplier() -> float:
		return 1.2

	func get_boomerang_stun_multiplier() -> float:
		return 1.1


class FakeRoundState:
	extends RefCounted

	var round_start_msec := 0

	func _init(start_msec: int) -> void:
		round_start_msec = start_msec

	func get_round_start_time_msec() -> int:
		return round_start_msec


class FakeRegistry:
	extends RefCounted

	var audio := FakeAudio.new()
	var runtime: Object
	var round_state: Object

	func _init(mythic_runtime: Object = null, round_flow_state: Object = null) -> void:
		runtime = mythic_runtime
		round_state = round_flow_state

	func get_instance(key: String) -> Object:
		if key == "game_audio":
			return audio
		if key == "mythic_item_runtime":
			return runtime
		if key == "round_flow_state":
			return round_state
		return null


class FakeObstacleCache:
	extends RefCounted

	var obstacles: Array[Dictionary] = []
	var calls := 0

	func get_obstacles(_owner: Object, _width: float, _height: float = 750.0) -> Array[Dictionary]:
		calls += 1
		return obstacles


class FakeWideRegistry:
	extends RefCounted

	var audio := FakeAudio.new()
	var cache := FakeObstacleCache.new()

	func get_instance(key: String) -> Object:
		if key == "game_audio":
			return audio
		return null

	func get_cached_instance(key: String) -> Object:
		if key == "hud_obstacle_frame_cache":
			return cache
		return null


func _init() -> void:
	_verify_activation_helper_queues_pending_throw()
	_verify_wide_field_targets_stay_inside_hud_obstacles()
	_verify_activation_helper_owns_item_targets_and_blockers()
	_verify_radial_throw_targets_stay_inside_effect_bounds()
	_verify_molotov_target_stays_inside_fire_zone_bounds()
	_verify_controller_delegates_pending_throw_activation()
	_verify_controller_delegates_spider_mine_audio()

	if _failures.is_empty():
		print("active_item_throw_activation_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_activation_helper_queues_pending_throw() -> void:
	var activation: Object = ActiveItemThrowActivation.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var pending_throws: Array[Dictionary] = []
	var target := Vector2(380.0, 120.0)

	activation.queue_pending_throw(
		pending_throws,
		owner,
		registry,
		"molotov",
		600,
		target,
		true,
		{"custom_flag": true}
	)

	_expect(pending_throws.size() == 1, "activation helper should append one pending throw")
	var pending: Dictionary = pending_throws[0]
	_expect(str(pending.get("item_name", "")) == "molotov", "activation helper should preserve item name")
	_expect(_get_vector2(pending, "start_position") == Vector2(377.5, 705.0), "activation helper should preserve legacy throw start center")
	_expect(_get_vector2(pending, "target_position") == target, "activation helper should preserve target position")
	_expect(bool(pending.get("custom_flag", false)), "activation helper should copy extra fields")
	_expect(int(pending.get("release_msec", 0)) > int(pending.get("start_msec", 0)), "activation helper should set release time after start")
	_expect(registry.audio.calls == ["play_throw_before", "play_active_item"], "activation helper should play windup and active audio")


func _verify_activation_helper_owns_item_targets_and_blockers() -> void:
	var activation: Object = ActiveItemThrowActivation.new()
	var owner := FakeOwner.new()

	_expect_activation_target_y(
		Callable(activation, "activate_flare"),
		owner,
		"flare",
		135.0,
		["play_throw_before"]
	)
	_expect_activation_target_y(
		Callable(activation, "activate_tear_gas"),
		owner,
		"tear_gas",
		125.0,  # boss_pos.y(55) + 40 + TEAR_GAS_TARGET_BELOW_BOSS(30) — aim lowered so the cloud envelops the boss
		["play_throw_before", "play_active_item"]
	)
	_expect_activation_target_y(
		Callable(activation, "activate_dynamite"),
		owner,
		"dynamite",
		120.0,
		["play_throw_before", "play_active_item"]
	)
	_expect_activation_target_y(
		Callable(activation, "activate_molotov"),
		owner,
		"molotov",
		45.0,
		["play_throw_before", "play_active_item"]
	)
	var high_boss_owner := FakeOwner.new()
	high_boss_owner.boss_pos = Vector2(330.0, 25.0)
	_expect_activation_target_y(
		Callable(activation, "activate_molotov"),
		high_boss_owner,
		"molotov",
		45.0,
		["play_throw_before", "play_active_item"]
	)
	_expect_activation_target_y(
		Callable(activation, "activate_banana"),
		owner,
		"banana",
		45.0,
		["play_throw_before", "play_active_item"]
	)
	_expect_activation_target_y(
		Callable(activation, "activate_soap"),
		owner,
		"soap",
		45.0,
		["play_throw_before", "play_active_item"]
	)

	var round_start_controller: Object = ActiveItemThrowController.new()
	var round_start_registry := FakeRegistry.new(null, FakeRoundState.new(Time.get_ticks_msec()))
	_expect(
		activation.activate_grenade(round_start_controller, owner, round_start_registry),
		"activation helper should allow throws immediately after serve"
	)
	_expect(round_start_controller.get_pending_throws().size() == 1, "immediate post-serve throw should queue a pending throw")
	_expect(round_start_registry.audio.calls == ["play_throw_before"], "immediate post-serve throw should play the normal throw windup audio")

	var windup_controller: Object = ActiveItemThrowController.new()
	var windup_registry := FakeRegistry.new()
	_expect(activation.activate_flare(windup_controller, owner, windup_registry), "activation helper should seed windup blocker setup")
	_expect(
		not activation.activate_soap(windup_controller, owner, windup_registry),
		"activation helper should block a second throw while windup is active"
	)
	_expect(windup_controller.get_pending_throws().size() == 1, "windup blocker should keep only the first pending throw")


func _verify_radial_throw_targets_stay_inside_effect_bounds() -> void:
	var activation: Object = ActiveItemThrowActivation.new()
	var owner := FakeOwner.new()
	owner.boss_pos = Vector2(-120.0, 55.0)

	var grenade_controller: Object = ActiveItemThrowController.new()
	var grenade_registry := FakeRegistry.new()
	_expect(activation.activate_grenade(grenade_controller, owner, grenade_registry), "grenade activation should succeed near the left edge")
	_expect(
		_get_vector2(grenade_controller.get_pending_throws()[0], "target_position").x >= grenade_controller.GRENADE_EXPLOSION_RADIUS,
		"grenade target should stay far enough from the left pillar for its explosion radius"
	)

	var flare_controller: Object = ActiveItemThrowController.new()
	var flare_registry := FakeRegistry.new()
	_expect(activation.activate_flare(flare_controller, owner, flare_registry), "flare activation should succeed near the left edge")
	_expect(
		_get_vector2(flare_controller.get_pending_throws()[0], "target_position").x >= flare_controller.FLARE_RADIUS,
		"flare target should stay far enough from the left pillar for its flash radius"
	)

	var gas_controller: Object = ActiveItemThrowController.new()
	var gas_registry := FakeRegistry.new()
	_expect(activation.activate_tear_gas(gas_controller, owner, gas_registry), "tear gas activation should succeed near the left edge")
	_expect(
		_get_vector2(gas_controller.get_pending_throws()[0], "target_position").x >= min(gas_controller.FIELD_WIDTH * 0.5, gas_controller.TEAR_GAS_MAX_RADIUS_X),
		"tear gas target should stay far enough from the left pillar for its full smoke width"
	)


# 1334 풀블리드 HUD 장애물(좌측 보스 스킬카드 레일 x 24~162·y 77~197, 우측 활주구슬 중심 (1243,128) r55) 안쪽으로
# 착지점을 들여오는 계약(조사 2026-09-20). 보스가 로프 끝이나 넉백으로 로프 밖에 있어도 착지 중심은 장애물 밖.
func _verify_wide_field_targets_stay_inside_hud_obstacles() -> void:
	var card_rect := Rect2(24.0, 77.0, 138.0, 120.0)
	var obstacles: Array[Dictionary] = [
		{"id": "boss_card_0", "shape": "rect", "rect": card_rect},
		{"id": "boss_orb", "shape": "circle", "center": Vector2(1243.0, 128.0), "radius": 55.0},
	]
	var clearance: float = ActiveItemThrowActivation.HUD_OBSTACLE_TARGET_CLEARANCE
	_expect(is_equal_approx(clearance, 16.0), "HUD obstacle target clearance should be the documented 16px")

	# 순수 기하: 카드 안쪽 점은 오른쪽 끝 + 여유로, 구슬 안쪽 점은 현(chord) 왼쪽 끝 - 여유로 밀려난다.
	var pushed_left: Vector2 = ActiveItemThrowActivation.clamp_target_x_between_obstacles(Vector2(157.0, 119.0), obstacles, 1334.0, clearance)
	_expect(pushed_left == Vector2(178.0, 119.0), "landing point inside the boss card rail should be pushed to its right edge plus clearance (got %s)" % str(pushed_left))
	var pushed_right: Vector2 = ActiveItemThrowActivation.clamp_target_x_between_obstacles(Vector2(1209.0, 119.0), obstacles, 1334.0, clearance)
	_expect(pushed_right == Vector2(1172.0, 119.0), "landing point inside the boss dash orb should be pushed to the chord's left edge minus clearance (got %s)" % str(pushed_right))
	var untouched_mid: Vector2 = ActiveItemThrowActivation.clamp_target_x_between_obstacles(Vector2(700.0, 119.0), obstacles, 1334.0, clearance)
	_expect(untouched_mid == Vector2(700.0, 119.0), "mid-field landing point should not move")
	var untouched_high: Vector2 = ActiveItemThrowActivation.clamp_target_x_between_obstacles(Vector2(1209.0, 45.0), obstacles, 1334.0, clearance)
	_expect(untouched_high == Vector2(1209.0, 45.0), "landing band above both obstacles (y 45) should not be clamped")
	var folded: Vector2 = ActiveItemThrowActivation.clamp_target_x_between_obstacles(
		Vector2(650.0, 100.0),
		[{"id": "l", "shape": "rect", "rect": Rect2(600.0, 80.0, 100.0, 40.0)}, {"id": "r", "shape": "rect", "rect": Rect2(720.0, 80.0, 100.0, 40.0)}],
		1334.0, clearance
	)
	_expect(folded == Vector2(710.0, 100.0), "inverted inner range should fold to its midpoint (got %s)" % str(folded))

	# 생산 경로: 다이너마이트(반경 클램프 없음, y 120)는 보스가 우측 로프 끝에 있으면 ±30 난수가 구슬 현에 닿을 수 있다.
	var activation: Object = ActiveItemThrowActivation.new()
	for sample in range(8):
		var owner := FakeOwner.new()
		owner.boss_pos = Vector2(1104.0, 49.0)
		var controller: Object = ActiveItemThrowController.new()
		controller.field_width = 1334.0
		var registry := FakeWideRegistry.new()
		registry.cache.obstacles = obstacles
		_expect(activation.activate_dynamite(controller, owner, registry), "wide dynamite activation should succeed")
		var target: Vector2 = _get_vector2(controller.get_pending_throws()[0], "target_position")
		_expect(target.x <= 1172.0 + 0.001, "dynamite landing next to the right rope should stay left of the dash orb chord (sample %d got %s)" % [sample, str(target)])
		_expect(is_equal_approx(target.y, controller.DYNAMITE_LAND_Y), "dynamite landing y should be unchanged by the HUD clamp")
		_expect(registry.cache.calls == 1, "wide activation should consult the shared obstacle frame cache exactly once")

	# 넉백/대시로 보스가 로프 밖(구슬 뒤)에 있어도 착지 중심은 구슬 밖.
	var knocked_owner := FakeOwner.new()
	knocked_owner.boss_pos = Vector2(1250.0, 49.0)
	var knocked_controller: Object = ActiveItemThrowController.new()
	knocked_controller.field_width = 1334.0
	var knocked_registry := FakeWideRegistry.new()
	knocked_registry.cache.obstacles = obstacles
	_expect(activation.activate_dynamite(knocked_controller, knocked_owner, knocked_registry), "knocked-back dynamite activation should succeed")
	_expect(_get_vector2(knocked_controller.get_pending_throws()[0], "target_position").x <= 1172.0 + 0.001, "dynamite aimed at a boss behind the dash orb should land in front of the orb")
	var knocked_flare_controller: Object = ActiveItemThrowController.new()
	knocked_flare_controller.field_width = 1334.0
	_expect(activation.activate_flare(knocked_flare_controller, knocked_owner, knocked_registry), "knocked-back flare activation should succeed")
	_expect(_get_vector2(knocked_flare_controller.get_pending_throws()[0], "target_position").x <= 1172.0 + 0.001, "flare aimed at a boss behind the dash orb should land in front of the orb")

	# 좌측: 보스가 카드 레일 앞(중심 30)에 있으면 착지 중심은 카드 오른쪽 끝 + 여유 이상.
	var left_owner := FakeOwner.new()
	left_owner.boss_pos = Vector2(-20.0, 49.0)
	var left_controller: Object = ActiveItemThrowController.new()
	left_controller.field_width = 1334.0
	var left_registry := FakeWideRegistry.new()
	left_registry.cache.obstacles = obstacles
	_expect(activation.activate_dynamite(left_controller, left_owner, left_registry), "left-rail dynamite activation should succeed")
	_expect(_get_vector2(left_controller.get_pending_throws()[0], "target_position").x >= 178.0 - 0.001, "dynamite aimed at a boss over the card rail should land right of the rail plus clearance")

	# 음성 레그 1: 760 레거시 전장은 장애물이 없으므로 캐시를 조회하지 않고 착지가 그대로다(중심 30 ± 30 < 178).
	var legacy_controller: Object = ActiveItemThrowController.new()
	var legacy_registry := FakeWideRegistry.new()
	legacy_registry.cache.obstacles = obstacles
	_expect(activation.activate_dynamite(legacy_controller, left_owner, legacy_registry), "legacy dynamite activation should succeed")
	_expect(legacy_registry.cache.calls == 0, "760 field should never consult the HUD obstacle cache")
	_expect(_get_vector2(legacy_controller.get_pending_throws()[0], "target_position").x < 178.0, "760 field landing should stay boss-relative (no HUD clamp)")

	# 음성 레그 2: 프레임 캐시가 없는 레지스트리(픽스처 경로)는 1334 에서도 무변.
	var no_cache_controller: Object = ActiveItemThrowController.new()
	no_cache_controller.field_width = 1334.0
	_expect(activation.activate_dynamite(no_cache_controller, left_owner, FakeRegistry.new()), "wide dynamite without obstacle cache should succeed")
	_expect(_get_vector2(no_cache_controller.get_pending_throws()[0], "target_position").x < 178.0, "wide field without the obstacle cache should keep the boss-relative landing")


func _verify_molotov_target_stays_inside_fire_zone_bounds() -> void:
	var activation: Object = ActiveItemThrowActivation.new()
	var owner := FakeOwner.new()
	owner.boss_pos = Vector2(-90.0, 55.0)
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()

	_expect(activation.activate_molotov(controller, owner, registry), "molotov activation should succeed near the left edge")
	_expect(controller.get_pending_throws().size() == 1, "left-edge molotov activation should queue one pending throw")
	var pending: Dictionary = controller.get_pending_throws()[0]
	_expect(
		_get_vector2(pending, "target_position").x >= controller.MOLOTOV_FIRE_WIDTH * 0.5,
		"molotov target should stay far enough from the left pillar for its full fire zone"
	)


func _verify_controller_delegates_pending_throw_activation() -> void:
	var owner := FakeOwner.new()

	var grenade_controller: Object = ActiveItemThrowController.new()
	var grenade_registry := FakeRegistry.new()
	_expect(grenade_controller.activate_grenade(owner, grenade_registry), "grenade activation should succeed")
	_expect(grenade_controller.get_pending_throws().size() == 1, "grenade activation should queue a pending throw")
	var grenade_pending: Dictionary = grenade_controller.get_pending_throws()[0]
	_expect(str(grenade_pending.get("item_name", "")) == "grenade", "grenade activation should preserve pending item name")
	_expect(_get_vector2(grenade_pending, "start_position") == Vector2(377.5, 705.0), "grenade activation should preserve legacy start center")
	_expect(grenade_registry.audio.calls == ["play_throw_before"], "grenade activation should only play throw-before audio")

	var boomerang_controller: Object = ActiveItemThrowController.new()
	var boomerang_registry := FakeRegistry.new(FakeRuntime.new())
	_expect(boomerang_controller.activate_boomerang(owner, boomerang_registry), "boomerang activation should succeed")
	_expect(boomerang_controller.get_pending_throws().size() == 1, "boomerang activation should queue a pending throw")
	var boomerang_pending: Dictionary = boomerang_controller.get_pending_throws()[0]
	_expect(str(boomerang_pending.get("item_name", "")) == "boomerang", "boomerang activation should preserve pending item name")
	_expect(bool(boomerang_pending.get("gauntlet_equipped", false)), "boomerang activation should preserve gauntlet extra field")
	_expect(boomerang_registry.audio.calls == ["play_throw_before", "play_active_item"], "boomerang activation should preserve audio order")


func _verify_controller_delegates_spider_mine_audio() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	_expect(controller.activate_spider_mine(FakeOwner.new(), registry), "spider mine activation should succeed")
	_expect(controller.get_pending_throws().is_empty(), "spider mine should not create a pending throw")
	_expect(controller.get_spider_mines().size() == 1, "spider mine should deploy immediately")
	_expect(registry.audio.calls == ["play_active_item"], "spider mine activation should play active-item audio")


func _get_vector2(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	if value is Vector2:
		return value
	return Vector2.ZERO


func _expect_activation_target_y(
	activation_callable: Callable,
	owner: Object,
	item_name: String,
	expected_y: float,
	expected_audio_calls: Array[String]
) -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()

	_expect(bool(activation_callable.call(controller, owner, registry)), "%s helper activation should succeed" % item_name)
	_expect(controller.get_pending_throws().size() == 1, "%s helper activation should queue one pending throw" % item_name)
	var pending: Dictionary = controller.get_pending_throws()[0]
	_expect(str(pending.get("item_name", "")) == item_name, "%s helper activation should preserve item name" % item_name)
	_expect(
		is_equal_approx(_get_vector2(pending, "target_position").y, expected_y),
		"%s helper activation should preserve target y" % item_name
	)
	_expect(registry.audio.calls == expected_audio_calls, "%s helper activation should preserve audio order" % item_name)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
