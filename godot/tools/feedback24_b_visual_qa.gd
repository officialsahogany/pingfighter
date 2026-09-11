extends SceneTree

const Contract := preload("res://tests/feedback24_b_bugfix_smoke.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Orbs := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")

class SoulFactory:
	extends "res://tests/feedback12_r5_soul_slot_state_contract_smoke.gd"
	func _init() -> void:
		pass

class RewardFactory:
	extends "res://tools/tower_reward_pick_visual_qa.gd"
	func _init() -> void:
		pass

class CaptureCanvas:
	extends Node2D
	var mode := "route"
	var fixture: Object
	var registry: Object
	var flow: Object
	var loot: Object
	var orb_context: Dictionary = {}
	var mini := Mini.new()
	var orbs := Orbs.new()
	var size := Vector2(760, 750)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.055, 0.065))
		if mode == "route":
			draw_line(Vector2(380, 670), Vector2(380, 110), Color(0.3, 0.5, 0.55), 3.0)
			draw_circle(Vector2(380, 110), 24.0, Color(0.36, 0.2, 0.12))
			if not flow._route_pickup_state.get_pickups().is_empty():
				draw_circle(Vector2(380, 650), 12.0, Color(0.2, 0.6, 1.0))
			draw_circle(flow._route_serve_runtime._fixture_ball_position, 8.0, Color.WHITE)
			mini.draw(self, {"width": 760.0}, fixture.registry, {}, Vector2(50, 95), Vector2(660, 650), 0.0)
		elif mode == "soul":
			orbs.draw_orbs(self, Vector2(380, 570), 55.0, 1.0, 3.0, orb_context)
		else:
			var layout: Dictionary = ViewLayout.new().build_game_layout(size, 760.0, 750.0)
			mini.draw(self, {"width": 760.0}, registry, {}, layout.game_offset, layout.game_size, 0.0)
			loot.draw_reward_pick(self, size)

var output := ""
var viewport: SubViewport
var canvas: CaptureCanvas

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("Feedback24 B requires windowed Vulkan")
		quit(1)
		return
	output = ProjectSettings.globalize_path("res://.godot/codex_captures/feedback24_b")
	DirAccess.make_dir_recursive_absolute(output)
	Cache.prewarm()
	Presentation.prewarm_banner_chrome()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		if Loader.load_texture(path) == null:
			push_error("Required mini-board texture missing: " + path)
			quit(1)
			return
	viewport = SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	canvas = CaptureCanvas.new()
	viewport.add_child(canvas)
	var route := Contract.make_route_fixture()
	canvas.fixture = route.fixture
	canvas.flow = route.flow
	canvas.fixture.registry.entries.scoreboard_renderer = Board.new()
	Presentation.clear(0)
	var route_before: Image = await _capture("b1_route_before.png")
	canvas.flow._update_route_serve(1.0 / 60.0)
	var route_after: Image = await _capture("b1_route_after.png")
	var changed_top_pixels := 0
	for y in range(110):
		for x in range(760):
			if route_before.get_pixel(x, y) != route_after.get_pixel(x, y):
				changed_top_pixels += 1
	print("feedback24_b1_pixels: changed_top_pixels=%d" % changed_top_pixels)
	if changed_top_pixels == 0:
		push_error("B1 top row pixels did not update after the route pickup")
		quit(1)
		return
	if canvas.fixture.ember.player_current != 5:
		push_error("B1 captured production pickup must publish five embers")
		quit(1)
		return
	canvas.fixture.registry.entries.scoreboard_renderer.set_top_mini_visible(canvas, false)
	canvas.mode = "soul"
	var soul_factory := SoulFactory.new()
	var soul := soul_factory._make_stowed_runtime_fixture(0.6)
	canvas.orb_context = soul_factory._capture_production_soul_slot_context(soul.runtime, soul.registry)
	await _capture("b4_stowed.png")
	soul_factory._send_ctrl_toggle(soul.runtime, soul.owner, soul.registry)
	soul.runtime.update(0.6, soul.owner, soul.registry)
	soul.runtime.update(6.1, soul.owner, soul.registry)
	canvas.orb_context = soul_factory._capture_production_soul_slot_context(soul.runtime, soul.registry)
	await _capture("b4_summoned.png")
	if not bool(canvas.orb_context.get("duration_fill_active", false)):
		push_error("B4 captured production summon must use active life shadow")
		quit(1)
		return
	soul_factory._cleanup_runtime(soul.runtime)
	soul_factory.free()
	canvas.mode = "reward"
	canvas.size = Vector2(2020, 1246)
	viewport.size = Vector2i(2020, 1246)
	var reward_factory := RewardFactory.new()
	var reward := reward_factory._build_z16_capture_fixture(reward_factory._build_general_choices(), {"megingjord": 1})
	canvas.registry = reward.registry
	canvas.registry.instances.scoreboard_renderer = Board.new()
	canvas.registry.instances.match_score_state = canvas.fixture.score
	canvas.registry.instances.ember_run_life_state = canvas.fixture.ember
	canvas.loot = Loot.new()
	canvas.loot.active = true
	canvas.loot._reward_pick_state = reward.reward_state
	canvas.registry.instances.victory_loot_phase_state = canvas.loot
	await _capture("b5_victory_reward_2020x1246.png")
	var host: Object = canvas.get_node_or_null(Board.TOP_MINI_RETAINED_HOST_NAME)
	if host != null and host.is_presentation_visible():
		push_error("B5 reward capture leaked top mini")
		quit(1)
		return
	canvas.loot.reset()
	reward_factory.free()
	print("feedback24_b_visual_qa: captures=5 production_route_pickup=1 production_summon=1 victory_reward_mini_hidden=1")
	print("feedback24_b_visual_qa: ok")
	viewport.queue_free()
	await process_frame
	quit(0)

func _capture(file_name: String) -> Image:
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var result := image.save_png(output.path_join(file_name))
	if result != OK:
		push_error("Capture save failed: " + file_name)
		quit(1)
	print("feedback24_b_capture: " + file_name)
	return image
