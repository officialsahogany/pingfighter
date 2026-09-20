extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Config := preload("res://scripts/core/battle_scene_config.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")
const Round := preload("res://scripts/ball/ball_round_controller.gd")
const Ai := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Effects := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd")
const DrawContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")
const Pillar := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const Cards := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Spawn := preload("res://scripts/core/stage_ball_spawn_intro.gd")
const Phantom := preload("res://scripts/characters/smasher_void_phantom_state.gd")
var _failures: Array[String] = []

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	var registry := Fixture.Registry.new()
	var ball := BallContext.new()
	_expect(not Policy.is_full_bleed(760.000061035156) and Policy.get_boss_lane_y(760.000061035156) == 25.0, "760 screen-rounding remains legacy")
	# 2026-09-20 사용자 결정: 풀블리드 프레임이 상단 바를 전장 밖으로 올린 뒤 PW-6 A 의 24px 하강을 되돌려 보스 열은
	# 레거시와 같은 25, 활주구슬은 열 + 79 = 104. 정책 값 자체를 봉인해 상수 되돌림(49/128)을 RED 로 잡는다.
	_expect(Policy.FULL_BLEED_BOSS_LANE_OFFSET == 0.0 and Policy.get_boss_lane_y(1334.0) == 25.0, "full bleed boss row returns to the legacy 25 lane")
	_expect(Policy.get_boss_orb_y(1334.0) == 104.0 and Policy.get_boss_orb_y(1334.0) - Policy.get_boss_lane_y(1334.0) == 79.0, "full bleed orb keeps the +79 lane gap (rope chord)")
	# Both transition directions start from the previous row; reset must use the destination policy.
	for width: float in [1334.0, 760.0, 1334.0]:
		owner.set("playfield_width", width)
		var expected := Policy.get_boss_lane_y(width)
		_expect(Config.new().build_startup_context(owner).boss_y == expected, "startup row")
		var reset := Round.new().reset_ball(ball.build_reset_config(owner), {}, {})
		owner.set("boss_pos", reset.boss_pos)
		_expect(reset.boss_pos.y == expected, "actual round reset row including 760 reverse")
		_expect(ball.build_update_context(owner).boss_y == expected, "ball collision context row")
		_expect(ball.build_serve_config(owner).boss_y == expected, "serve context row")
		_expect(Ai.new().build_context(owner, registry).boss_y == expected, "AI prediction row")
		_expect(Effects.new().build_context(owner, registry, "smasher", {}).boss_y == expected, "stage skill/effects row")
		_expect(DrawContext.new().build(owner, Vector2.ZERO, registry).boss_y == expected, "sprite/draw context row")
		var spawn := Spawn.new()
		spawn.player_serves = false
		_expect(is_equal_approx(spawn._get_serve_target(owner).y, expected + Spawn.BOSS_HITBOX_HEIGHT + Spawn.BALL_RENDER_RADIUS), "boss intro target follows owner")
		var phantom := Phantom.new()
		var context := {"width": width, "boss_y": expected, "ball_pos": Vector2(400, 400), "ball_vel": Vector2(0, -10)}
		phantom.apply_ball_path_tick(0.0, context)
		_expect(phantom.get("_boss_lane_y") == expected, "phantom expiry row")
		_expect(is_equal_approx(phantom._get_real_ball_frames_to_intercept(context), (400.0 - expected - 59.3) / 10.0), "phantom AI reveal intercept row")
		if width == 760.0:
			var legacy := Hud.new().build_layout(Vector2(260, 25), Vector2(760, 750), {"height": 750.0})
			_expect(legacy.boss_right_top_center.y == 95.0, "760 orb stays at offset + 70")
		else:
			_expect(Hud.get_field_anchors(width, 750, "smasher").boss_orb_center.y == Policy.get_boss_orb_y(width), "full bleed orb row")
	for size in [Vector2(1920, 1080), Vector2(2560, 1600), Vector2(3838, 2157), Vector2(3840, 2160)]:
		var layout := View.new().build_game_layout(size, 1334, 750)
		var context := {"view_size": size, "game_offset": layout.game_offset, "game_size": layout.game_size, "height": 750.0, "selected_character_type": "smasher", "runtime_skill_levels": {"sensor": 5, "dashgear": 5}, "stage1_dalji_boss_skill_hud_active": true, "stage1_dalji_boss_skill_hud_skills": [{"id": "probe", "status": "ready"}]}
		Pillar.new()._sync_boss_card_avoid_rect_for_boss_hud(context, registry, layout.game_offset, layout.game_size)
		var cards := Cards.new().build_card_layout(context)
		var tray := Spec.get_tray_rect(cards.stack_rect, context)
		_expect(is_equal_approx((tray.position.y - layout.game_offset.y) / layout.render_scale, 52.0), "tray top is field y52")
		_expect(not context.boss_skill_card_owned_strip_rect.has_area(), "owned perks reserve no card height")
		_expect(tray.position.y >= context.boss_skill_card_top_limit, "tray clears top band")
	print("PW6_BOSS_ROW wide=%d orb=%d tray=52 legacy=25 legacy_orb=70 transitions=3 resolutions=4" % [int(Policy.get_boss_lane_y(1334.0)), int(Policy.get_boss_orb_y(1334.0))])
	if _failures.is_empty():
		print("stage1_wide_boss_row_smoke: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
