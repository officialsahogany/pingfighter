extends SceneTree

# PW-11-b(2026-09-16) 씰: HUD 장애물(구슬 링 로프/범퍼) 목록의 프레임당 1회 공유 빌드.
# 플레이어 조작 config·공 update_context·보스 AI context 가 같은 물리 프레임에 같은 인스턴스를
# 나눠 쓰고, 컨텍스트 키는 프레임당 최대 1회만 평가되며, 변경 감지 의미(모듈 교체 → 재빌드)와
# 픽스처 폴백(레지스트리에 캐시가 없으면 로컬 빌더)이 종전과 같다.
const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const FrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")
const ConfigBuilder := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const AiBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
var _failures: Array[String] = []

class SixSlots extends RefCounted:
	func get_max_skill_slots() -> int:
		return 6


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _check_shared_frame_build()
	await _check_fallback_without_module()
	_check_registry_and_prewarm()
	_finish()


func _check_shared_frame_build() -> void:
	var fixture := Fixture.new()
	var cache := FrameCache.new()
	fixture.registry.modules["hud_obstacle_frame_cache"] = cache
	fixture.owner.set("current_stage", 1)
	fixture.owner.set("player_paddle_width", 155.0)
	fixture.owner.set("player_paddle_height", 50.0)
	# 풀블리드 보스 열(정책 lane): 보스 밴드가 보스 오브(lane + 79, r55)와 만나야 보스 로프가 생긴다.
	fixture.owner.set("boss_pos", Vector2(617.0, Policy.get_boss_lane_y(1334.0)))
	await physics_frame
	var ball_builder := BallContext.new()
	var config_builder := ConfigBuilder.new()
	var ai_builder := AiBuilder.new()
	# 같은 물리 프레임: 공 → 플레이어 조작 → 보스 AI 순으로 세 소비자가 빌드한다.
	var ball_context: Dictionary = ball_builder.build_update_context(fixture.owner)
	var config := {"paddle_width": 155.0, "paddle_height": 50.0}
	config_builder.rope_context.apply(config, fixture.owner, fixture.registry, false)
	var ai_context: Dictionary = ai_builder.build_context(fixture.owner, fixture.registry)
	var obstacles: Array = ball_context.get("hud_obstacles", [])
	var base_count := obstacles.size()
	_expect(base_count > 0, "wide court publishes bumpers")
	_expect(cache.resolve_count == 1, "three consumers in one physics frame evaluate the context key once (%d)" % cache.resolve_count)
	_expect(cache.context_builder.build_count == 1 and cache.layout.build_count == 1, "first frame builds context and layout once")
	_expect(is_same(obstacles, cache.get_obstacles(fixture.owner, 1334.0, 750.0)), "ball context publishes the shared obstacle array instance")
	_expect(is_same(ball_builder.hud_obstacle_layout, cache.layout), "ball builder rebinds its layout to the shared one (HUD feedback drawer reads get_cached_obstacles)")
	_expect(is_same(ball_builder.hud_obstacle_layout.get_cached_obstacles(), obstacles), "drawer-side cached obstacles are the physics list")
	_expect(_ropes_from(config.get("hud_ropes", []), obstacles), "player ropes are instances from the shared obstacle list")
	_expect(_ropes_from(ai_context.get("hud_ropes", []), obstacles), "boss ropes are instances from the shared obstacle list")
	_expect(config_builder.rope_context.layout.build_count == 0 and ai_builder.rope_context.layout.build_count == 0, "shared path never builds the rope contexts' local layouts")
	_expect(float(config.get("player_rope_left", -1.0)) > 0.0 and float(ai_context.get("boss_rope_right", -1.0)) < 1334.0, "rope bounds still resolve through the shared list")
	# 같은 프레임 재호출: 키를 다시 평가하지 않고 같은 인스턴스.
	var again: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(cache.resolve_count == 1 and is_same(again.hud_obstacles, obstacles), "same-frame rebuild is a pure cache hit")
	# 다음 물리 프레임: 키는 1회 재평가하되 내용이 같으면 인스턴스를 유지한다.
	await physics_frame
	var next: Dictionary = ball_builder.build_update_context(fixture.owner)
	config_builder.rope_context.apply(config, fixture.owner, fixture.registry, false)
	ai_builder.build_context(fixture.owner, fixture.registry)
	_expect(cache.resolve_count == 2, "next physics frame evaluates the key exactly once more (%d)" % cache.resolve_count)
	_expect(cache.context_builder.build_count == 1 and cache.layout.build_count == 1, "unchanged HUD keeps the built context/layout")
	_expect(is_same(next.hud_obstacles, obstacles), "unchanged HUD keeps the obstacle array instance across frames")
	# 변경 감지 의미 유지: 슬롯 수가 바뀌면(모듈 교체) 다음 프레임 평가에서 목록이 바뀐다.
	fixture.registry.modules["smasher_skill_config"] = SixSlots.new()
	var stale: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(is_same(stale.hud_obstacles, obstacles), "same-frame module swap is not re-evaluated until the next physics frame (frame gate contract)")
	cache.invalidate()
	var forced: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(forced.hud_obstacles.size() == base_count + 1 and not is_same(forced.hud_obstacles, obstacles), "invalidate() forces a same-frame re-evaluation that sees the swapped module (%d)" % forced.hud_obstacles.size())
	await physics_frame
	var expanded: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(expanded.hud_obstacles.size() == base_count + 1, "next-frame evaluation carries the six-slot layout (%d)" % expanded.hud_obstacles.size())
	_expect(cache.context_builder.build_count == 2 and cache.layout.build_count == 2, "swapped module rebuilt context and layout once each")
	config_builder.rope_context.apply(config, fixture.owner, fixture.registry, false)
	_expect(_ropes_from(config.get("hud_ropes", []), expanded.hud_obstacles), "player ropes follow the rebuilt shared list")
	# 층/폭이 바뀌면 같은 프레임이라도 키를 다시 평가한다.
	fixture.owner.set("current_stage", 3)
	var stage_switch: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(cache.resolve_count == 5 and cache.context_builder.build_count == 3, "stage change re-evaluates within the frame and rebuilds the context (%d/%d)" % [cache.resolve_count, cache.context_builder.build_count])
	_expect(cache.layout.build_count == 2 and is_same(stage_switch.hud_obstacles, expanded.hud_obstacles), "same geometry after a context rebuild keeps the layout instance (content key)")
	fixture.owner.set("current_stage", 1)
	fixture.owner.set("playfield_width", 760.0)
	var legacy: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(not legacy.has("hud_obstacles"), "760 legacy court still publishes no bumpers")
	config = {"paddle_width": 155.0, "paddle_height": 50.0}
	config_builder.rope_context.apply(config, fixture.owner, fixture.registry, false)
	_expect(not config.has("hud_ropes"), "760 legacy court still publishes no ropes")


func _check_fallback_without_module() -> void:
	var fixture := Fixture.new()
	await physics_frame
	var ball_builder := BallContext.new()
	var config_builder := ConfigBuilder.new()
	var ball_context: Dictionary = ball_builder.build_update_context(fixture.owner)
	var config := {"paddle_width": 155.0, "paddle_height": 50.0}
	config_builder.rope_context.apply(config, fixture.owner, fixture.registry, false)
	var base_count: int = ball_context.get("hud_obstacles", []).size()
	_expect(base_count > 0, "fixture registry without the cache keeps the local obstacle build")
	_expect(ball_builder.hud_obstacle_layout.build_count == 1 and config_builder.rope_context.layout.build_count == 1, "each consumer builds its own local layout when no shared cache exists")
	_expect(not is_same(ball_context.hud_obstacles, config_builder.rope_context.layout.get_cached_obstacles()), "local fallback arrays are separate instances (pre-PW-11-b behaviour)")
	fixture.registry.modules["smasher_skill_config"] = SixSlots.new()
	var expanded: Dictionary = ball_builder.build_update_context(fixture.owner)
	_expect(expanded.hud_obstacles.size() == base_count + 1, "local fallback still re-evaluates every call (same-frame module swap seen)")


func _check_registry_and_prewarm() -> void:
	var registry := GameplayModuleRegistry.new()
	_expect(registry.get_cached_instance("hud_obstacle_frame_cache") == null, "cache-only lookup does not instantiate the module (no hot-path lazy init)")
	var module: Object = registry.get_instance("hud_obstacle_frame_cache")
	_expect(module != null and module.has_method("get_obstacles") and module.has_method("get_context"), "HUD module catalog registers hud_obstacle_frame_cache")
	_expect(is_same(FrameCache.resolve_shared(registry), module), "resolve_shared returns the registry module once it exists")
	var ball_group: Array = BattleBootWarmupPlan.MODULE_GROUPS.get("ball_runtime", [])
	_expect(ball_group.has("hud_obstacle_frame_cache"), "boot warmup ball_runtime group prewarms the frame cache")
	_expect(ball_group.find("hud_obstacle_frame_cache") > ball_group.find("hud_obstacle_hit_state"), "frame cache prewarms alongside the bumper hit state")


func _ropes_from(ropes: Array, obstacles: Array) -> bool:
	if ropes.is_empty():
		return false
	for rope in ropes:
		var found := false
		for obstacle in obstacles:
			if is_same(rope, obstacle):
				found = true
				break
		if not found:
			return false
	return true


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error(label)


func _finish() -> void:
	if _failures.is_empty():
		print("hud_obstacle_frame_cache_smoke: ok")
		quit(0)
		return
	print("hud_obstacle_frame_cache_smoke: FAILED (%d)" % _failures.size())
	quit(1)
