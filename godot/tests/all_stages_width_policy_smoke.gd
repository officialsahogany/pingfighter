extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")
const RopeContext := preload("res://scripts/hud/hud_rope_context.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Route := preload("res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd")

class RouteController extends RefCounted:
	var motion_event_processor: Object

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var owner := Fixture.BattleOwner.new()
	root.add_child(owner)
	var registry := Fixture.Registry.new()
	owner.gameplay_modules = registry
	var ball := BallContext.new()
	registry.modules["ball_update_context"] = ball
	registry.modules["ball_update_controller"] = RouteController.new()
	var rope := RopeContext.new()
	var stage1_hud := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd").new()
	for stage in range(1, 8):
		owner.current_stage = stage
		_expect(Policy.width_for_stage(stage) == 1334.0, "desktop stage %d" % stage)
		_expect(Policy.width_for_stage(stage, true) == 760.0, "mobile stage %d" % stage)
		_expect(Policy.apply_stage_entry(owner) == 1334.0, "stage entry %d" % stage)
		owner.boss_pos.y = Policy.get_boss_lane_y(owner.playfield_width)
		owner.player_pos.y = Policy.get_player_lane_y(owner.playfield_width)
		_expect(owner.boss_pos.y == 25.0 and owner.player_pos.y == 688.0, "rows %d" % stage)
		var context := ball.build_update_context(owner)
		if stage != 1:
			_expect(stage1_hud.build_hud_obstacle_cards({"current_stage": stage}, registry).is_empty(), "no invisible Stage 1 cards on stage %d" % stage)
		_expect(context.has("hud_obstacles") and not context.hud_obstacles.is_empty(), "HUD bumpers stage %d" % stage)
		var route := Route.new()
		route._owner = owner
		route._registry = registry
		route._configure_hud_bumpers()
		_expect(route._hud_context.get("width") == 1334.0 and route._hud_context.get("current_stage") == stage, "route reduced width and stage %d" % stage)
		_expect(not route._hud_context.get("combat_phase_active", true), "route phase %d" % stage)
		_expect(not route._hud_context.get("hud_obstacles", []).is_empty(), "route bumpers %d" % stage)
		for obstacle: Dictionary in route._hud_context.get("hud_obstacles", []):
			_expect(not str(obstacle.get("id", "")).begins_with("boss_card_"), "route hides boss cards %d" % stage)
		route.cancel()
		for boss in [false, true]:
			var motion: Dictionary = {}
			rope.apply(motion, owner, registry, boss)
			_expect(motion.has("hud_ropes") and not motion.hud_ropes.is_empty(), "HUD ropes stage %d boss=%s" % [stage, boss])
		var layout := Layout.new().build_game_layout(Vector2(1920, 1080), 1334.0, 750.0)
		# 프레임 레이아웃(2026-09-18): 화면 px 여백은 0 이지만 전장 단위 예약(상단 44·하단 0, 하단은 2026-10-04 에 8 → 0)이 배율로 커져 전장 위에 상단 바 띠가 선다.
		var reserve: Dictionary = Policy.get_frame_reserve(1334.0)
		_expect(Policy.get_layout_margins_y(1334.0) == Vector2.ZERO and is_equal_approx(float(layout.game_offset.y), float(reserve.top) * float(layout.render_scale)), "top HUD band reserved above the field stage %d (%.2f)" % [stage, layout.game_offset.y])
		owner.playfield_width = Policy.width_for_stage(stage, true)
		context = ball.build_update_context(owner)
		_expect(not context.has("hud_obstacles"), "760 bumper negative stage %d" % stage)
		var legacy: Dictionary = {}
		rope.apply(legacy, owner, registry, false)
		_expect(legacy.is_empty(), "760 rope negative stage %d" % stage)
		route._owner = owner
		route._registry = registry
		route._configure_hud_bumpers()
		_expect(route._hud_context.is_empty(), "760 route negative stage %d" % stage)
		route.cancel()
	for stage in [-1, 0, 8, 50, 99]:
		_expect(Policy.width_for_stage(stage) == 760.0, "special/unreleased stage %d unchanged" % stage)
	owner.free()
	_finish()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("all_stages_width_policy_smoke: ok desktop=7 mobile=7 HUD=7 special=5")
	quit(0 if _failures.is_empty() else 1)
