extends SceneTree

const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemThrowRenderer := preload("res://scripts/items/active_item_throw_renderer.gd")
const ActiveItemThrowSpiderMine := preload("res://scripts/items/active_item_throw_spider_mine.gd")

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 680.0)
	var player_paddle_width := 155.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0


class FakeOwnerWithModules:
	extends FakeOwner

	var gameplay_modules: Object


class FakeObstacleCache:
	extends RefCounted

	var obstacles: Array[Dictionary] = []
	var calls := 0

	func get_obstacles(_owner: Object, _width: float, _height: float = 750.0) -> Array[Dictionary]:
		calls += 1
		return obstacles


class FakeWideRegistry:
	extends RefCounted

	var cache := FakeObstacleCache.new()

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(key: String) -> Object:
		if key == "hud_obstacle_frame_cache":
			return cache
		return null


class FakeAudio:
	extends RefCounted

	var calls: Array[String] = []

	func play_throw() -> void:
		calls.append("play_throw")

	func play_grenade_explosion() -> void:
		calls.append("play_grenade_explosion")

	func play_spider_mine_setup() -> void:
		calls.append("play_spider_mine_setup")

	func sync_spider_mine_walk_loop(active: bool) -> void:
		calls.append("sync_walk:%s" % str(active))


class FakeFeedback:
	extends RefCounted

	var shakes: Array[Vector2] = []

	func max_screen_shake(amount: float, intensity: float) -> void:
		shakes.append(Vector2(amount, intensity))


class FakeRegistry:
	extends RefCounted

	var audio := FakeAudio.new()
	var feedback := FakeFeedback.new()

	func get_instance(key: String) -> Object:
		if key == "game_audio":
			return audio
		if key == "battle_feedback_state":
			return feedback
		return null


func _init() -> void:
	_verify_helper_deploys_spider_mine()
	_verify_controller_windup_release_delegates_spider_mine()
	_verify_mine_state_updates_and_walk_audio()
	_verify_wall_mine_climbs_to_ceiling()
	_verify_ceiling_mine_crawls_inward_then_embeds()
	_verify_ceiling_mine_triggers_under_boss_lane()
	_verify_wide_field_deploy_targets_ceiling_inset()
	_verify_wide_field_deploy_hugs_hud_obstacles()
	_verify_boss_explosion_applies_effects()
	_verify_particles_and_slow_decay()
	_verify_renderer_uses_spider_mine_sheets()

	if _failures.is_empty():
		print("active_item_throw_spider_mine_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_helper_deploys_spider_mine() -> void:
	var helper: Object = ActiveItemThrowSpiderMine.new()
	var controller: Object = ActiveItemThrowController.new()
	var owner := FakeOwner.new()

	helper.deploy_mine(controller, owner)

	_expect(controller.get_spider_mines().size() == 1, "spider mine helper should append one mine")
	var mine: Dictionary = controller.get_spider_mines()[0]
	_expect(str(mine.get("state", "")) == "spawn", "spider mine helper should start in spawn state")
	_expect(str(mine.get("side", "")) == "left", "spider mine helper should choose player side")
	_expect(_get_vector2(mine, "position") == Vector2(264.0, 719.0), "spider mine helper should preserve legacy spawn position")
	_expect(is_equal_approx(float(mine.get("wall_x", 0.0)), 31.0), "spider mine helper should preserve wall target")
	_expect(is_equal_approx(float(mine.get("ceiling_y", 0.0)), 31.0), "spider mine helper should target the ceiling row at the wall inset")
	_expect(is_equal_approx(float(mine.get("ceiling_x", 0.0)), 760.0 * controller.SPIDER_MINE_CEILING_INSET_RATIO), "left-side spider mine should target the left ceiling inset")
	_expect(str(mine.get("mount", "")) == "floor", "spider mine helper should start mounted on the floor")
	_expect(not mine.has("corner_y"), "spider mine helper should no longer emit the side-wall corner target")
	_expect(is_equal_approx(float(mine.get("boss_width", 0.0)), 100.0), "spider mine helper should store boss width")


func _verify_controller_windup_release_delegates_spider_mine() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	var now_msec: int = Time.get_ticks_msec()
	var pending_throws: Array[Dictionary] = [{
		"item_name": "spider_mine",
		"start_msec": now_msec - 1000,
		"release_msec": now_msec - 1,
		"start_position": Vector2(300.0, 680.0),
		"target_position": Vector2(330.0, 45.0),
	}]
	controller.pending_throws = pending_throws

	controller._update_throw_windups(FakeOwner.new(), registry)

	_expect(controller.get_pending_throws().is_empty(), "spider mine windup release should clear pending queue")
	_expect(controller.get_spider_mines().size() == 1, "spider mine windup release should deploy one mine")
	_expect(registry.audio.calls == ["play_throw"], "spider mine windup release should play throw audio")


func _verify_mine_state_updates_and_walk_audio() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	var mines: Array[Dictionary] = [{
		"position": Vector2(40.0, 719.0),
		"wall_x": 31.0,
		"floor_y": 719.0,
		"ceiling_x": 190.0,
		"ceiling_y": 31.0,
		"mount": "floor",
		"state": "floor",
		"delay_timer": 0.0,
		"flash_timer": 0.0,
		"side": "left",
		"size": controller.SPIDER_MINE_SIZE,
		"glow_phase": 0.0,
		"armed_elapsed": 0.0,
		"step_phase": 0.0,
		"embed_timer": 0.0,
		"embed_depth": 0.0,
		"embed_slam_timer": 0.0,
		"boss_width": 100.0,
	}]
	controller.spider_mines = mines

	controller._update_spider_mines(FakeOwner.new(), registry, 1.0 / 60.0)

	_expect(str(controller.get_spider_mines()[0].get("state", "")) == "wall", "floor spider mine should reach wall when close enough")
	_expect(_get_vector2(controller.get_spider_mines()[0], "position") == Vector2(31.0, 719.0), "floor spider mine should snap to wall target")
	_expect(str(controller.get_spider_mines()[0].get("mount", "")) == "wall", "spider mine reaching the wall should record the wall mount")
	_expect(registry.audio.calls == ["sync_walk:true"], "walking spider mine should sync walk loop active")


func _make_mine(position: Vector2, state: String, mount: String, extras: Dictionary = {}) -> Dictionary:
	var mine := {
		"position": position,
		"wall_x": 31.0,
		"floor_y": 719.0,
		"ceiling_x": 190.0,
		"ceiling_y": 31.0,
		"mount": mount,
		"state": state,
		"delay_timer": 0.0,
		"flash_timer": 0.0,
		"side": "left",
		"size": ActiveItemThrowController.SPIDER_MINE_SIZE,
		"glow_phase": 0.0,
		"armed_elapsed": 0.0,
		"step_phase": 0.0,
		"embed_timer": 0.0,
		"embed_depth": 0.0,
		"embed_slam_timer": 0.0,
		"boss_width": 100.0,
	}
	mine.merge(extras, true)
	return mine


func _verify_wall_mine_climbs_to_ceiling() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	var mines: Array[Dictionary] = [
		_make_mine(Vector2(31.0, 38.0), "wall", "wall"),
		_make_mine(Vector2(31.0, 400.0), "wall", "wall"),
	]
	controller.spider_mines = mines

	controller._update_spider_mines(FakeOwner.new(), registry, 1.0 / 60.0)

	var reached: Dictionary = controller.get_spider_mines()[0]
	_expect(str(reached.get("state", "")) == "ceiling", "wall spider mine reaching the ceiling row should start crawling along the ceiling instead of embedding on the side wall")
	_expect(str(reached.get("mount", "")) == "ceiling", "spider mine reaching the ceiling row should record the ceiling mount")
	_expect(_get_vector2(reached, "position") == Vector2(31.0, 31.0), "wall spider mine should snap to the top corner")
	var climbing: Dictionary = controller.get_spider_mines()[1]
	_expect(str(climbing.get("state", "")) == "wall", "wall spider mine far from the ceiling should keep climbing")
	_expect(is_equal_approx(_get_vector2(climbing, "position").y, 400.0 - controller.SPIDER_MINE_CLIMB_SPEED), "wall spider mine should climb by the climb speed per frame")
	_expect(is_equal_approx(_get_vector2(climbing, "position").x, 31.0), "wall spider mine should stay glued to the wall x while climbing")
	_expect(registry.audio.calls == ["sync_walk:true"], "ceiling-bound spider mines should keep the walk loop active")


func _verify_ceiling_mine_crawls_inward_then_embeds() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	var mines: Array[Dictionary] = [
		_make_mine(Vector2(185.0, 31.0), "ceiling", "ceiling"),
		_make_mine(Vector2(100.0, 34.0), "ceiling", "ceiling"),
	]
	controller.spider_mines = mines

	controller._update_spider_mines(FakeOwner.new(), registry, 1.0 / 60.0)

	var embedding: Dictionary = controller.get_spider_mines()[0]
	_expect(str(embedding.get("state", "")) == "embedding", "ceiling spider mine reaching the ceiling inset should start embedding")
	_expect(_get_vector2(embedding, "position") == Vector2(190.0, 31.0), "ceiling spider mine should snap to the ceiling inset target")
	_expect(is_equal_approx(float(embedding.get("embed_timer", 0.0)), controller.SPIDER_MINE_EMBED_DELAY_FRAMES), "ceiling embed should start the full embed delay")
	var crawling: Dictionary = controller.get_spider_mines()[1]
	_expect(str(crawling.get("state", "")) == "ceiling", "ceiling spider mine far from the inset should keep crawling")
	_expect(_get_vector2(crawling, "position") == Vector2(100.0 + controller.SPIDER_MINE_TRAVEL_SPEED, 31.0), "ceiling spider mine should crawl inward at travel speed on the ceiling row")

	var embedding_mines: Array[Dictionary] = [_make_mine(Vector2(190.0, 31.0), "embedding", "ceiling", {"embed_timer": 0.5})]
	controller.spider_mines = embedding_mines
	controller._update_spider_mines(FakeOwner.new(), registry, 1.0 / 60.0)
	var armed: Dictionary = controller.get_spider_mines()[0]
	_expect(str(armed.get("state", "")) == "armed", "ceiling embed timer expiry should arm the mine")
	_expect(_get_vector2(armed, "position") == Vector2(190.0, 31.0), "armed ceiling spider mine should hold the ceiling inset position")
	_expect(is_equal_approx(float(armed.get("embed_depth", 0.0)), controller.SPIDER_MINE_MAX_EMBED_DEPTH), "ceiling arm should slam to max embed depth")
	_expect(ActiveItemThrowSpiderMine.get_embed_offset(armed) == Vector2(0.0, -controller.SPIDER_MINE_MAX_EMBED_DEPTH), "ceiling embed offset should push up into the ceiling")
	_expect(ActiveItemThrowSpiderMine.get_embed_offset({"mount": "wall", "embed_depth": 6.0}) == Vector2(0.0, 6.0), "wall embed offset should keep the legacy downward slam")
	_expect(ActiveItemThrowSpiderMine.get_embed_offset({"state": "armed", "embed_depth": 6.0}) == Vector2(0.0, 6.0), "legacy armed dictionaries without a mount should infer the side wall")
	_expect(registry.audio.calls.has("play_spider_mine_setup"), "ceiling arm should play the setup cue")


func _verify_ceiling_mine_triggers_under_boss_lane() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var registry := FakeRegistry.new()
	var owner := FakeOwner.new()
	owner.boss_pos = Vector2(150.0, 49.0)
	var armed_mine: Dictionary = _make_mine(Vector2(190.0, 31.0), "armed", "ceiling", {"embed_depth": 6.0})
	var trigger_rect: Rect2 = controller._get_spider_mine_trigger_rect(armed_mine)
	var body_rect: Rect2 = controller._get_spider_mine_rect(armed_mine)
	_expect(body_rect == Rect2(177.0, 12.0, 26.0, 26.0), "ceiling mine body rect should sit at the embedded ceiling row")
	_expect(trigger_rect.position == body_rect.position and trigger_rect.size == Vector2(26.0, 26.0 + controller.SPIDER_MINE_CEILING_TRIGGER_REACH), "ceiling mine trigger rect should extend downward toward the boss lane")
	_expect(not body_rect.intersects(Rect2(150.0, 49.0, 100.0, 40.0)), "ceiling mine body rect alone should not reach the full-bleed boss lane (this is why the trigger reach exists)")

	var armed_mines: Array[Dictionary] = [armed_mine.duplicate(true)]
	controller.spider_mines = armed_mines
	controller._update_spider_mines(owner, registry, 1.0 / 60.0)
	_expect(str(controller.get_spider_mines()[0].get("state", "")) == "exploding", "boss passing under an armed ceiling mine should trigger it")
	# update_mines 는 같은 프레임 말미에 update_slow 로 1프레임 감쇠시키므로 180 이 아니라 179 가 정상.
	_expect(is_equal_approx(controller.spider_mine_slow_timer_frames, controller.SPIDER_MINE_SLOW_DURATION_FRAMES - 1.0), "ceiling mine boss trigger should apply the slow (decayed once by the same-frame slow tick)")
	_expect(is_equal_approx(controller.grenade_boss_knockback_vel, controller.SPIDER_MINE_BOSS_KNOCKBACK_POWER), "mine left of the boss center should knock the boss to the right")

	var far_controller: Object = ActiveItemThrowController.new()
	var far_owner := FakeOwner.new()
	far_owner.boss_pos = Vector2(400.0, 49.0)
	var far_mines: Array[Dictionary] = [armed_mine.duplicate(true)]
	far_controller.spider_mines = far_mines
	far_controller._update_spider_mines(far_owner, FakeRegistry.new(), 1.0 / 60.0)
	_expect(str(far_controller.get_spider_mines()[0].get("state", "")) == "armed", "boss away from the ceiling inset should leave the mine armed")

	var legacy_controller: Object = ActiveItemThrowController.new()
	var legacy_owner := FakeOwner.new()
	legacy_owner.boss_pos = Vector2(150.0, 60.0)
	var legacy_mines: Array[Dictionary] = [_make_mine(Vector2(190.0, 31.0), "armed", "wall", {"embed_depth": 6.0})]
	legacy_controller.spider_mines = legacy_mines
	legacy_controller._update_spider_mines(legacy_owner, FakeRegistry.new(), 1.0 / 60.0)
	_expect(str(legacy_controller.get_spider_mines()[0].get("state", "")) == "armed", "wall-mounted mines should keep the body-only trigger (no downward reach)")


func _verify_wide_field_deploy_targets_ceiling_inset() -> void:
	var helper: Object = ActiveItemThrowSpiderMine.new()
	var controller: Object = ActiveItemThrowController.new()
	controller.field_width = 1334.0
	var owner := FakeOwner.new()
	owner.player_pos = Vector2(1000.0, 680.0)

	helper.deploy_mine(controller, owner)

	var mine: Dictionary = controller.get_spider_mines()[0]
	_expect(str(mine.get("side", "")) == "right", "right-side player on the wide field should send the mine right")
	_expect(is_equal_approx(float(mine.get("wall_x", 0.0)), 1334.0 - 31.0), "wide-field right mine should climb the right wall")
	_expect(is_equal_approx(float(mine.get("ceiling_x", 0.0)), 1334.0 * (1.0 - controller.SPIDER_MINE_CEILING_INSET_RATIO)), "wide-field right mine without an obstacle cache should fall back to the ratio ceiling inset")
	_expect(is_equal_approx(float(mine.get("ceiling_y", 0.0)), 31.0), "wide-field mine should use the same ceiling row")
	_expect(float(mine.get("ceiling_x", 0.0)) < float(mine.get("wall_x", 0.0)) - 300.0, "wide-field ceiling inset should sit well inside the boss's reach")


# 사용자 피드백 2026-09-21: 천장 설치 지점이 너무 안쪽 → 보스 레인 띠와 겹치는 HUD 장애물(좌 스킬카드 레일 x 24~162 ·
# 우 활주구슬 중심 (1243,104) r55 → x 1188~1298) 의 x 전폭 바로 안쪽 + 여유 30 에 둔다. 띠 밖 장애물(아이템 슬롯·하단 구슬)은 무시.
func _verify_wide_field_deploy_hugs_hud_obstacles() -> void:
	var obstacles: Array[Dictionary] = [
		{"id": "boss_card_0", "shape": "rect", "rect": Rect2(24.0, 52.0, 138.0, 36.0)},
		{"id": "boss_tray_cap_bottom", "shape": "rect", "rect": Rect2(24.0, 88.0, 138.0, 84.0)},
		{"id": "boss_orb", "shape": "circle", "center": Vector2(1243.0, 104.0), "radius": 55.0},
		{"id": "item_slot_0", "shape": "rect", "rect": Rect2(1254.0, 325.0, 42.0, 42.0)},
		{"id": "player_gauge", "shape": "circle", "center": Vector2(147.0, 650.0), "radius": 55.0},
		{"id": "player_dash", "shape": "circle", "center": Vector2(1243.0, 653.0), "radius": 55.0},
	]
	var band := Rect2(0.0, 25.0, 1334.0, 40.0)
	var bounds: Vector2 = ActiveItemThrowSpiderMine.resolve_ceiling_hud_bounds(obstacles, band, 1334.0)
	_expect(bounds == Vector2(162.0, 1188.0), "boss-band HUD bounds should be the card rail right edge and the dash orb full-extent left edge (got %s)" % str(bounds))
	var off_band: Vector2 = ActiveItemThrowSpiderMine.resolve_ceiling_hud_bounds(obstacles.slice(3), band, 1334.0)
	_expect(off_band == Vector2(-INF, INF), "obstacles outside the boss band should not bound the ceiling embed (got %s)" % str(off_band))
	var clearance: float = ActiveItemThrowController.SPIDER_MINE_CEILING_HUD_CLEARANCE
	_expect(is_equal_approx(clearance, 30.0), "ceiling HUD clearance should be the documented 30px")

	# 우측 플레이어: 활주구슬 왼쪽 끝(1188) - 30 = 1158. 레지스트리를 직접 넘기는 투척 경로.
	var helper: Object = ActiveItemThrowSpiderMine.new()
	var right_controller: Object = ActiveItemThrowController.new()
	right_controller.field_width = 1334.0
	var right_owner := FakeOwner.new()
	right_owner.player_pos = Vector2(1000.0, 680.0)
	var right_registry := FakeWideRegistry.new()
	right_registry.cache.obstacles = obstacles
	helper.deploy_mine(right_controller, right_owner, Vector2.ZERO, right_registry)
	var right_mine: Dictionary = right_controller.get_spider_mines()[0]
	_expect(is_equal_approx(float(right_mine.get("ceiling_x", 0.0)), 1188.0 - clearance), "right mine should embed just inside the dash orb (got %s)" % str(right_mine.get("ceiling_x", 0.0)))
	_expect(is_equal_approx(float(right_mine.get("wall_x", 0.0)), 1334.0 - 31.0), "right mine should still climb the right wall")
	_expect(is_equal_approx(float(right_mine.get("ceiling_y", 0.0)), 31.0), "right mine should keep the ceiling row")
	_expect(right_registry.cache.calls == 1, "wide deploy should consult the shared obstacle cache exactly once")

	# 좌측 플레이어: 카드 레일 오른쪽 끝(162) + 30 = 192. 레지스트리는 소유자의 gameplay_modules 로(활성화 콜백 경로).
	var left_controller: Object = ActiveItemThrowController.new()
	left_controller.field_width = 1334.0
	var left_owner := FakeOwnerWithModules.new()
	left_owner.player_pos = Vector2(200.0, 680.0)
	var left_registry := FakeWideRegistry.new()
	left_registry.cache.obstacles = obstacles
	left_owner.gameplay_modules = left_registry
	left_controller._deploy_spider_mine(left_owner)
	var left_mine: Dictionary = left_controller.get_spider_mines()[0]
	_expect(str(left_mine.get("side", "")) == "left", "left-side player should send the mine left")
	_expect(is_equal_approx(float(left_mine.get("ceiling_x", 0.0)), 162.0 + clearance), "left mine should embed just inside the card rail via the owner's module registry (got %s)" % str(left_mine.get("ceiling_x", 0.0)))
	_expect(left_registry.cache.calls == 1, "owner-registry deploy should consult the shared obstacle cache exactly once")

	# 보스가 로프 끝(구슬 현 1204 - 패들 100 = x 1104)에 있어도 구슬 안쪽 귀주뢰(1158, 몸통 1145~1171)에 닿아 터진다.
	var trigger_controller: Object = ActiveItemThrowController.new()
	trigger_controller.field_width = 1334.0
	var trigger_owner := FakeOwner.new()
	trigger_owner.boss_pos = Vector2(1104.0, 25.0)
	var armed: Array[Dictionary] = [_make_mine(Vector2(1158.0, 31.0), "armed", "ceiling", {"embed_depth": 6.0, "ceiling_x": 1158.0, "side": "right", "wall_x": 1303.0})]
	trigger_controller.spider_mines = armed
	trigger_controller._update_spider_mines(trigger_owner, FakeRegistry.new(), 1.0 / 60.0)
	_expect(str(trigger_controller.get_spider_mines()[0].get("state", "")) == "exploding", "boss parked at its right rope limit should still trigger the orb-side ceiling mine")

	# 음성 1: 760 레거시는 캐시가 있어도 조회하지 않고 비율 지점(190) 그대로.
	var legacy_controller: Object = ActiveItemThrowController.new()
	var legacy_owner := FakeOwner.new()
	var legacy_registry := FakeWideRegistry.new()
	legacy_registry.cache.obstacles = obstacles
	helper.deploy_mine(legacy_controller, legacy_owner, Vector2.ZERO, legacy_registry)
	_expect(is_equal_approx(float(legacy_controller.get_spider_mines()[0].get("ceiling_x", 0.0)), 760.0 * ActiveItemThrowController.SPIDER_MINE_CEILING_INSET_RATIO), "760 field should keep the ratio ceiling inset")
	_expect(legacy_registry.cache.calls == 0, "760 field should never consult the HUD obstacle cache")

	# 음성 2: 띠 밖 장애물만 있으면 1334 에서도 비율 지점.
	var empty_controller: Object = ActiveItemThrowController.new()
	empty_controller.field_width = 1334.0
	var empty_registry := FakeWideRegistry.new()
	empty_registry.cache.obstacles = obstacles.slice(3)
	helper.deploy_mine(empty_controller, right_owner, Vector2.ZERO, empty_registry)
	_expect(is_equal_approx(float(empty_controller.get_spider_mines()[0].get("ceiling_x", 0.0)), 1334.0 * (1.0 - ActiveItemThrowController.SPIDER_MINE_CEILING_INSET_RATIO)), "wide field with no boss-band obstacles should fall back to the ratio ceiling inset")


func _verify_boss_explosion_applies_effects() -> void:
	var controller: Object = ActiveItemThrowController.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var mine := {
		"position": Vector2(380.0, 50.0),
		"state": "armed",
		"embed_depth": 0.0,
		"size": controller.SPIDER_MINE_SIZE,
	}

	controller._trigger_spider_mine_explosion(owner, registry, mine, "boss")

	_expect(str(mine.get("state", "")) == "exploding", "boss spider mine hit should enter exploding state")
	_expect(is_equal_approx(float(mine.get("explosion_timer", 0.0)), controller.SPIDER_MINE_EXPLOSION_DURATION_FRAMES), "spider mine explosion should start full timer")
	_expect(controller.get_spider_mine_particles().size() == controller.SPIDER_MINE_PARTICLE_COUNT, "spider mine explosion should spawn particles")
	_expect(is_equal_approx(controller.grenade_boss_stun_timer_frames, controller.SPIDER_MINE_BOSS_STUN_FRAMES), "spider mine boss hit should stun boss")
	_expect(is_equal_approx(controller.grenade_boss_knockback_vel, -controller.SPIDER_MINE_BOSS_KNOCKBACK_POWER), "spider mine boss hit should apply legacy knockback direction")
	_expect(is_equal_approx(controller.spider_mine_slow_timer_frames, controller.SPIDER_MINE_SLOW_DURATION_FRAMES), "spider mine boss hit should apply slow timer")
	_expect(registry.feedback.shakes == [Vector2(0.18, 5.0)], "boss spider mine hit should request boss impact shake")
	_expect(registry.audio.calls == ["play_grenade_explosion"], "boss spider mine hit should play explosion audio")


func _verify_particles_and_slow_decay() -> void:
	var controller: Object = ActiveItemThrowController.new()
	controller._spawn_spider_mine_particles(Vector2(380.0, 50.0))
	var first_particle: Dictionary = controller.get_spider_mine_particles()[0]
	var first_life: float = float(first_particle.get("life_frames", 0.0))

	controller._update_spider_mine_particles(1.0 / 60.0)

	_expect(controller.get_spider_mine_particles().size() == controller.SPIDER_MINE_PARTICLE_COUNT, "fresh spider mine particles should remain after one frame")
	_expect(float(controller.get_spider_mine_particles()[0].get("life_frames", 0.0)) < first_life, "spider mine particles should age")

	controller.spider_mine_slow_timer_frames = 2.0
	controller.spider_mine_slow_text_timer_frames = 2.0
	controller._update_spider_mine_slow(1.0 / 60.0)

	_expect(is_equal_approx(controller.spider_mine_slow_timer_frames, 1.0), "spider mine slow timer should decay by one frame")
	_expect(is_equal_approx(controller.spider_mine_slow_text_timer_frames, 1.0), "spider mine slow text timer should decay by one frame")


func _verify_renderer_uses_spider_mine_sheets() -> void:
	var spider_source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_spider_mine_renderer.gd")
	var throw_source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_renderer.gd")
	_expect(spider_source.find("func prewarm_assets_step()") >= 0, "spider mine renderer should expose staged sheet prewarm")
	_expect(throw_source.find("_spider_mine_renderer.prewarm_assets_step()") >= 0, "throw renderer should advance spider mine sheets through staged prewarm")
	var renderer := ActiveItemThrowRenderer.new()
	renderer.prewarm_assets()
	var status: Dictionary = renderer.get_spider_mine_asset_status()
	_expect(bool(status.get("crawl_sheet_loaded", false)), "spider mine crawl sheet should prewarm")
	_expect(bool(status.get("installed_idle_sheet_loaded", false)), "spider mine installed idle sheet should prewarm")
	_expect(bool(status.get("deploy_sheet_loaded", false)), "spider mine deploy sheet should prewarm")
	_expect(int(status.get("sheet_columns", 0)) == 4, "spider mine sheets should use a 4-column grid")
	_expect(int(status.get("sheet_frame_count", 0)) == 16, "spider mine sheets should expose sixteen frames")
	_expect(is_equal_approx(float(status.get("sheet_draw_size", 0.0)), 44.0), "spider mine sheet draw size should stay compact")
	_verify_alpha_png_asset(str(status.get("crawl_sheet_path", "")), Vector2i(2048, 2048), "spider mine crawl sheet")
	_verify_alpha_png_asset(str(status.get("installed_idle_sheet_path", "")), Vector2i(2048, 2048), "spider mine installed idle sheet")
	_verify_alpha_png_asset(str(status.get("deploy_sheet_path", "")), Vector2i(2048, 2048), "spider mine deploy sheet")
	_expect(renderer._get_spider_mine_sheet_texture_for_state("spawn") == renderer._get_spider_mine_deploy_sheet_texture(), "spawn spider mines should use the deploy sheet")
	_expect(renderer._get_spider_mine_sheet_texture_for_state("floor") == renderer._get_spider_mine_crawl_sheet_texture(), "floor spider mines should use the crawl sheet")
	_expect(renderer._get_spider_mine_sheet_texture_for_state("wall") == renderer._get_spider_mine_crawl_sheet_texture(), "wall spider mines should use the crawl sheet")
	_expect(renderer._get_spider_mine_sheet_texture_for_state("armed") == renderer._get_spider_mine_installed_idle_sheet_texture(), "armed spider mines should use the installed idle sheet")
	_expect(renderer._get_spider_mine_sheet_frame({"delay_timer": 60.0}, "spawn") == 0, "fresh spawn spider mine should start at deploy frame 0")
	_expect(renderer._get_spider_mine_sheet_frame({"delay_timer": 0.0}, "spawn") == 15, "finished spawn delay should reach the final deploy frame")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left"}, "wall"), 90.0), "left-wall spider mines should point their legs into the left wall")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "right"}, "wall"), -90.0), "right-wall spider mines should point their legs into the right wall")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left"}, "embedding"), 90.0), "embedding spider mines should keep their left-wall leg contact")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "right"}, "armed"), -90.0), "armed spider mines should keep their right-wall leg contact")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left"}, "floor"), 0.0), "floor spider mines should remain upright before reaching a wall")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left", "mount": "ceiling"}, "armed"), 180.0), "ceiling-mounted armed spider mines should hang legs-up from the boss's back wall")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "right", "mount": "ceiling"}, "embedding"), 180.0), "ceiling-mounted embedding spider mines should keep the ceiling contact")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left"}, "ceiling"), 180.0), "ceiling-crawl state should infer the ceiling contact without a mount key")
	_expect(is_equal_approx(renderer._get_spider_mine_sheet_angle_degrees({"side": "left", "mount": "wall"}, "wall"), 90.0), "explicit wall mount should keep the side-wall contact")
	_expect(renderer._get_spider_mine_sheet_texture_for_state("ceiling") == renderer._get_spider_mine_crawl_sheet_texture(), "ceiling spider mines should use the crawl sheet")
	_expect(renderer._get_spider_mine_render_center(Vector2(190.0, 31.0), {"side": "left", "mount": "ceiling"}, "armed") == Vector2(190.0, 13.0), "ceiling spider mines should visually tuck up into the back wall")
	_expect(renderer._get_spider_mine_render_center(Vector2(190.0, 31.0), {"side": "left", "mount": "ceiling", "position": Vector2(190.0, 31.0), "wall_x": 31.0}, "exploding") == Vector2(190.0, 13.0), "exploding ceiling spider mines should keep the ceiling tuck")
	_expect(renderer._get_spider_mine_render_center(Vector2(31.0, 50.0), {"side": "left"}, "wall") == Vector2(13.0, 50.0), "left-wall spider mines should visually tuck into the wall")
	_expect(renderer._get_spider_mine_render_center(Vector2(729.0, 50.0), {"side": "right"}, "wall") == Vector2(747.0, 50.0), "right-wall spider mines should visually tuck into the wall")
	_expect(renderer._get_spider_mine_render_center(Vector2(31.0, 719.0), {"side": "left"}, "floor") == Vector2(31.0, 719.0), "floor spider mines should not tuck before reaching a wall")
	var crawl_source: Rect2 = renderer._get_spider_mine_sheet_source_rect(renderer._get_spider_mine_crawl_sheet_texture(), 15)
	_expect(crawl_source.position == Vector2(1536.0, 1536.0), "spider mine frame 15 should resolve to the bottom-right 4x4 cell")
	_expect(crawl_source.size == Vector2(512.0, 512.0), "spider mine 2048 sheet cells should be 512x512")


func _verify_alpha_png_asset(path: String, expected_size: Vector2i, label: String) -> void:
	_expect(FileAccess.file_exists(path), "%s PNG should exist" % label)
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null and not image.is_empty(), "%s PNG should load as an image" % label)
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == expected_size, "%s should keep expected size %s" % [label, str(expected_size)])
	var size: Vector2i = image.get_size()
	var corner_alpha := [
		image.get_pixel(0, 0).a,
		image.get_pixel(size.x - 1, 0).a,
		image.get_pixel(0, size.y - 1).a,
		image.get_pixel(size.x - 1, size.y - 1).a,
	]
	for alpha in corner_alpha:
		_expect(alpha <= 0.01, "%s corners should stay transparent" % label)


func _get_vector2(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	if value is Vector2:
		return value
	return Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
