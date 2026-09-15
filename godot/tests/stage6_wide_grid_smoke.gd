extends SceneTree

const State := preload("res://scripts/stages/stage6/stage6_tetriser_state.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Renderer := preload("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const OwnerFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Cards := preload("res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd")
const CardSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BossRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd")
var failures: Array[String] = []

func _init() -> void:
	for width in [760.0, 1334.0]:
		_check_field(width)
	if failures.is_empty():
		print("stage6_wide_grid_smoke: ok")
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _check_field(width: float) -> void:
	var state := State.new()
	state.debug_set_rng_seed(20260916)
	state.reset()
	var owner := OwnerFixture.SelectionOwner.new()
	owner.set("playfield_width", width)
	RoundCleanup.new().reset_actor_round_state({"owner": owner, "stage6_tetriser_state": state})
	_expect(state.get_actor_draw_context().stage6_tetriser_cube.center == Vector2(width * 0.5, 375), "round entry configures cube before effects tick")
	var context := {"current_stage": 6, "width": width, "height": 750.0,
		"selected_character_type": "smasher", "ball_active": false, "waiting_for_serve": true,
		"boss_pos": Vector2(width * 0.82 - 50.0, Policy.get_boss_lane_y(width)),
		"boss_paddle_size": Vector2(100, 40), "ball_pos": Vector2(width * 0.5, 650),
		"player_pos": Vector2(width * 0.5 - 77.5, Policy.get_player_lane_y(width)),
		"player_paddle_size": Vector2(155, 50)}
	# Exercise the production effects -> stage facade -> owners, including serve pause.
	var boss_renderer := BossRenderer.new()
	for scale in [1.0, 2.0]:
		context.stage6_tetriser_super_scale = scale
		var body := boss_renderer.get_visual_rect(context, Vector2(0, -8))
		_expect(body.size == Vector2(128, 128) * scale, "boss sprite keeps normal and super size")
		if Policy.is_full_bleed(width):
			_expect(body.position.y >= Policy.get_boss_lane_y(width), "whole boss sprite clears top strip even with shake")
		else:
			_expect(body.get_center().y == 25 + 20 + 16 - 8, "mobile sprite center unchanged")
	context.erase("stage6_tetriser_super_scale")
	Effects.new().update(0.0, context, {"stage6_tetriser_state": state})
	if width > 760 and OS.get_environment("PW9_STAGE6_REVERSE") == "cube":
		state.get("_cube_state").field_width = 760.0
	var cube: Object = state.get("_cube_state")
	_expect(cube.get_draw_data().center == Vector2(width * 0.5, 375), "cube follows production width even during serve")
	var before: float = cube.get_draw_data().hit_progress
	cube.update(0.0, Vector2(width * 0.5, 375))
	_expect(cube.get_draw_data().hit_progress > before, "cube collision agrees with its new center")
	if width > 760:
		before = cube.get_draw_data().hit_progress
		cube.update(0.0, Vector2(380, 375))
		_expect(cube.get_draw_data().hit_progress == before, "old center does not touch wide cube")
	if width > 760 and OS.get_environment("PW9_STAGE6_REVERSE") == "edge":
		state.get("_wall_state").field_width = 760.0
	state.debug_force_spawn_wall(55)
	var walls: Object = state.get("_wall_state")
	walls.update_lifetime(1.1)
	var max_wall_x := 0.0
	for cell: Dictionary in walls.get_draw_list():
		max_wall_x = maxf(max_wall_x, cell.origin.x + 20.0)
	_expect(is_equal_approx(max_wall_x, width), "right wall reaches policy edge with unchanged 20px cells")
	var installed: Array = walls.get_installed_cell_rects()
	_expect(not installed.is_empty(), "wall production install transition")
	for rect: Rect2 in installed:
		_expect(rect.size == Vector2(20, 20) and rect.end.x <= width, "wall collision cells keep size and bounds")
	state.debug_set_gauge(200)
	state.debug_force_spawn_guard(context)
	var guards: Object = state.get("_guard_state")
	guards.update_motion(1.1)
	guards.update_motion(1.0)
	var right_guard := false
	for guard: Dictionary in guards.get_draw_list():
		if guard.origin.x > width * 0.8:
			right_guard = true
		_expect(guard.origin.x + 80 <= width, "guard fits actual right edge")
		if width > 760.0:
			_expect(guard.origin.y >= Policy.get_boss_lane_y(width), "guard clears full-bleed top strip")
	_expect(right_guard, "guard remains next to boss on right side")
	state.debug_force_spawn_tetromino(context)
	var tetros: Object = state.get("_tetromino_state")
	var spawned: Dictionary = tetros.get_draw_list()[0]
	_expect(spawned.cell_size == 20.0 and spawned.origin.x > width * 0.70, "drop follows right boss without old width clamp")
	_expect(spawned.origin.y == 92.0 + Policy.get_boss_lane_y(width) - Policy.DEFAULT_BOSS_LANE_Y, "drop row follows boss lane offset")
	tetros.clear_blocks()
	tetros.debug_spawn_at(Vector2(width - 100, 250), "O")
	tetros.debug_configure_first_motion({"drift_cells_remaining": 1, "drift_start_delay": 0.0})
	tetros.update_lifecycle(0.12, [])
	_expect(tetros.debug_get_first_origin().x == width - 80, "falling drift works in new right region")
	tetros.clear_blocks()
	tetros.debug_spawn_at(Vector2(width - 40, 250), "O")
	tetros.debug_configure_first_motion({"drift_cells_remaining": 1, "drift_start_delay": 0.0})
	tetros.update_lifecycle(0.12, [])
	_expect(tetros.debug_get_first_origin().x == width - 40, "drift cannot leave actual right edge")
	state.debug_spawn_starpoint_drop_at(Vector2(width - 60, 400))
	state.get("_starpoint_state").update(1.0, context, {})
	_expect(state.debug_get_starpoint_drops_snapshot()[0].pos.x > width - 100, "starpoint does not teleport to legacy edge")
	var shield: Object = state.get("_crystal_shield")
	shield.debug_force_pending()
	shield.update(0.0, context)
	var source: Vector2 = shield.shield_blocks[1].source
	_expect(is_equal_approx(source.x / width, 726.0 / 760.0), "crystal source lane uses normalized width")
	_expect(shield.ORBIT_RADIUS == 165.0 and shield.COLLISION_SIZE == 40.0, "crystal radius and contact thickness unchanged")
	# Explosion and laser consumers must share the cube owner center.
	cube.debug_force_solve_pending()
	state.get("_event_coordinator").update_cube(1.1, Vector2.ZERO)
	var draw := state.get_actor_draw_context()
	_expect(draw.stage6_tetriser_emp[-1].center == Vector2(width * 0.5, 375), "EMP uses cube owner center")
	_expect(state.debug_get_starpoint_drops_snapshot()[-1].pos == Vector2(width * 0.5, 375), "cube reward uses owner center")
	cube.reset()
	state.get("_super_state").update_super(0.0, 500.0)
	state.get("_event_coordinator").update_laser(0.0)
	_expect(state.get_actor_draw_context().stage6_tetriser_laser.target == Vector2(width * 0.5, 375), "laser aims at logical cube")
	var clip := Renderer.new()._clip_state({"width": width, "render_scale": 2.876})
	_expect((clip.clip_size as Vector2).is_equal_approx(Vector2(width, 750) * 2.876), "reduced renderer context uses scaled policy clip")
	state.reset_round()
	_expect(state.debug_get_tetromino_count() == 0 and state.debug_get_wall_piece_count() == 0, "round cleanup remains effective")
	context.width = 760.0
	state.update(0.0, context)
	_expect(state.get_actor_draw_context().stage6_tetriser_cube.center == Vector2(380, 375), "width transition returns to mobile center")
	var hud_context := state.get_hud_context()
	hud_context.merge({"view_size": Vector2(1920, 1080), "game_offset": Vector2.ZERO, "game_size": Vector2(1334, 750)})
	var cards := Cards.new().build_card_layout(hud_context)
	_expect(cards.get("rects", []).size() == 4, "all four boss cards survive zero pillar")
	if cards.has("stack_rect"):
		var tray := CardSpec.get_tray_rect(cards.stack_rect, hud_context)
		_expect(Rect2(0, 0, 1334, 750).encloses(tray) and tray.position.y >= 48, "wide card tray inside field below currency")
	print("PW9_STAGE6_GRID width=", width, " right_wall=", max_wall_x, " shield_source=", source.x)

func _expect(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
