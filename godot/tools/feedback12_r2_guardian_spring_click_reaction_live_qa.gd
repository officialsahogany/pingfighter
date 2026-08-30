extends Node

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const BattleSceneOwnerReader := preload(
	"res://scripts/core/battle_scene_owner_reader.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_NAME := "feedback12_r2_guardian_spring_click_reaction_live_2020x1246.png"
const DEFAULT_OUTPUT_DIR := (
	"res://.godot/codex_artifacts/feedback12_r2_guardian_spring_click_reaction_live"
)
const INITIAL_PLAYER_POS := Vector2(230.0, 680.0)
const SPRING_KIND := "guardian_spring"
const COMPANION_ID := "maribo"
const ROUTE_STEP_SECONDS := 1.0 / 60.0
const MAX_ROUTE_FLIGHT_STEPS := 240
const CLICK_REACTION_VISUAL_ADVANCE_SECONDS := 0.22
const PIXEL_COMPARE_PLAYFIELD_RADIUS := 96.0
const PIXEL_CHANNEL_DELTA := 0.075
const MIN_REACTION_DELTA_PIXELS := 180

var _main_node: Node = null
var _capture_surface: Node2D = null
var _shell_dispatch_count := 0
var _last_shell_event_snapshot: Dictionary = {}


class SpringLingpetCaptureSurface extends Node2D:
	var _registry: Object = null
	var _scene_drawer: Object = null
	var _lingpet_runtime: Object = null
	var _layout: Dictionary = {}


	func configure(
		registry: Object,
		scene_drawer: Object,
		lingpet_runtime: Object,
		layout: Dictionary
	) -> void:
		_registry = registry
		_scene_drawer = scene_drawer
		_lingpet_runtime = lingpet_runtime
		_layout = layout.duplicate(true)
		queue_redraw()


	func release_sources() -> void:
		_registry = null
		_scene_drawer = null
		_lingpet_runtime = null
		_layout.clear()


	func _draw() -> void:
		if _registry == null or _scene_drawer == null or _lingpet_runtime == null:
			return
		var view_size := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, view_size), Color("071019"))
		# This is the exact production BattleSceneDrawer retained-background seam,
		# isolated from the unrelated Stage 4 combat/pillar passes. The hidden
		# MainScene remains the live input/registry/flow owner.
		_scene_drawer.call(
			"_draw_tower_noncombat_node_background",
			self,
			_registry,
			view_size
		)
		var game_offset: Vector2 = _layout.get("game_offset", Vector2.ZERO)
		var render_scale := maxf(0.001, float(_layout.get("render_scale", 1.0)))
		draw_set_transform(
			game_offset,
			0.0,
			Vector2(render_scale, render_scale)
		)
		_lingpet_runtime.draw_lingpet_body_behind_actors(self)
		_lingpet_runtime.draw(self)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("a real window is required")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("a Vulkan rendering device is required")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("the mobile rendering method is required")
		return

	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_release_test_input(Vector2(40.0, 40.0))
	DisplayServer.window_set_size(VIEW_SIZE)
	DisplayServer.window_set_title("Feedback12 R2 Guardian Spring reaction live QA")
	if not _prepare_selection_state():
		_fail("GameSelectionState was unavailable")
		return

	# Keep the production scene graph out of this long-lived SceneTree script's
	# const table so standalone shutdown can release its full resource graph.
	var main_scene_resource: PackedScene = load("res://scenes/main.tscn")
	if main_scene_resource == null:
		_fail("MainScene resource was unavailable")
		return
	_main_node = main_scene_resource.instantiate()
	main_scene_resource = null
	# Freeze the shell before it enters the tree so the first idle frames cannot
	# run the ordinary incremental boot warmup. _ready still establishes the
	# production registry/layout/input shell synchronously on add_child().
	_main_node.set_process(false)
	_main_node.set_physics_process(false)
	# The SceneTree script harness does not naturally deliver parsed events to a
	# nested scene's unhandled-input callback. Disable automatic delivery so each
	# parsed event can be instrumented through the real shell exactly once.
	_main_node.set_process_unhandled_input(false)
	# Keep the real shell/registry alive while suppressing the unrelated full
	# Stage 4 draw graph.
	_main_node.set("visible", false)
	get_tree().root.add_child(_main_node)
	# Entering the tree auto-enables callbacks for overridden virtual methods;
	# disable again after _ready so parse + instrumented shell dispatch stays 1x.
	_main_node.set_process_unhandled_input(false)
	_prepare_battle_scene(_main_node)
	for _frame in range(2):
		await get_tree().process_frame

	var registry: Object = _main_node.get("gameplay_modules")
	var tower_flow: Object = _get_module(_main_node, "tower_ascent_flow_owner")
	var scene_input_controller: Object = _get_module(
		_main_node,
		"battle_scene_input_controller"
	)
	var lingpet_runtime: Object = _get_module(_main_node, "lingpet_egg_runtime")
	var scene_drawer: Object = _get_module(_main_node, "battle_scene_drawer")
	if (
		registry == null
		or tower_flow == null
		or scene_input_controller == null
		or lingpet_runtime == null
		or scene_drawer == null
	):
		_fail("MainScene did not expose the production registry/input/flow/lingpet modules")
		return
	if not registry.has_method("get_instance"):
		_fail("the production gameplay registry did not expose get_instance")
		return
	if not scene_drawer.has_method("_draw_tower_noncombat_node_background"):
		_fail("the production scene drawer exposed no retained-background seam")
		return

	var map_seed := TowerAscentNodeArrivalTestFixture.find_initial_route_seed_with_combat_exit(
		SPRING_KIND
	)
	if map_seed <= 0:
		_fail("the node-arrival fixture found no Guardian Spring with a combat exit")
		return
	if not bool(tower_flow.begin_vertical_slice(
		_main_node,
		Callable(),
		{
			"registry": registry,
			"run_id": "feedback12-r2-guardian-spring-live-qa",
			"current_stage": 4,
			"map_seed": map_seed,
		}
	)):
		_fail("the production Tower flow could not enter ROUTE_AIM")
		return
	if str(tower_flow.get_phase_name()) != "ROUTE_AIM":
		_fail("the production Tower flow did not remain in ROUTE_AIM")
		return

	var layout: Dictionary = _build_game_layout(
		_main_node,
		scene_input_controller
	)
	if layout.is_empty():
		_fail("the production battle view layout was unavailable")
		return
	var setup_click_position := _playfield_to_viewport(Vector2(40.0, 80.0), layout)
	var arrival_result: Dictionary = await _arrive_at_guardian_spring(
		_main_node,
		tower_flow,
		setup_click_position
	)
	if not bool(arrival_result.get("ok", false)):
		_fail("Guardian Spring production arrival failed: %s" % arrival_result)
		return
	if (
		str(tower_flow.get_phase_name()) != "NODE_MODAL"
		or str(tower_flow.get_node_modal_kind()) != SPRING_KIND
		or str(tower_flow.get_retained_noncombat_node_background_kind()) != SPRING_KIND
		or not bool(tower_flow.has_renderable_retained_noncombat_node_background())
	):
		_fail("Guardian Spring NODE_MODAL did not publish its retained background")
		return

	tower_flow.debug_advance_to_route_aim()
	if (
		str(tower_flow.get_phase_name()) != "ROUTE_AIM"
		or str(tower_flow.get_retained_noncombat_node_background_kind()) != SPRING_KIND
		or not bool(tower_flow.has_renderable_retained_noncombat_node_background())
	):
		_fail("closing the Spring modal did not retain its background in ROUTE_AIM")
		return
	var route_runtime: Object = _get_route_runtime(tower_flow)
	if route_runtime == null or not route_runtime.has_method("get_serve_attempt_count"):
		_fail("the production Tower route-serve runtime was unavailable")
		return
	if not _route_untouched(_main_node, tower_flow, route_runtime):
		_fail("the returned Spring route did not begin with an untouched serve")
		return

	if not bool(lingpet_runtime.debug_grant_and_activate_pet(
		COMPANION_ID,
		_main_node,
		false,
		"",
		"",
		registry
	)):
		_fail("the real Lingpet runtime could not activate Maribo")
		return
	for _prewarm_step in range(12):
		lingpet_runtime.update(0.0, _main_node, registry)
		await get_tree().process_frame

	var companion_pos := _get_live_companion_position(_main_node, lingpet_runtime)
	if companion_pos == Vector2.ZERO:
		_fail("the production Lingpet runtime published no companion position")
		return
	var companion_viewport_pos := _playfield_to_viewport(companion_pos, layout)
	var click_preconditions := _inspect_companion_click_preconditions(
		lingpet_runtime,
		companion_pos
	)
	print(
		"feedback12_r2_guardian_spring_click_reaction_live_qa: companion_input_probe=%s"
		% {
			"playfield_pos": companion_pos,
			"viewport_pos": companion_viewport_pos,
			"game_offset": layout.get("game_offset", Vector2.ZERO),
			"render_scale": layout.get("render_scale", 1.0),
			"root_visible_size": get_tree().root.get_visible_rect().size,
			"owner_viewport_size": _main_node.get_viewport_rect().size,
			"inside_game_rect": Rect2(
				layout.get("game_offset", Vector2.ZERO),
				layout.get("game_size", Vector2.ZERO)
			).has_point(companion_viewport_pos),
			"shell_unhandled_method": _main_node.has_method("_unhandled_input"),
			"automatic_unhandled_enabled": _main_node.is_processing_unhandled_input(),
			"instrumented_dispatch": true,
			"tower_active": tower_flow.is_active(),
			"cached_flow_same": registry.get_cached_instance(
				"tower_ascent_flow_owner"
			) == tower_flow,
			"selected_character_type": str(_main_node.get("selected_character_type")),
			"preconditions": click_preconditions,
		}
	)
	if not bool(click_preconditions.get("all_ready", false)):
		_fail("the live companion click preconditions were not ready: %s" % click_preconditions)
		return

	_capture_surface = SpringLingpetCaptureSurface.new()
	_capture_surface.name = "Feedback12R2SpringLingpetCaptureSurface"
	get_tree().root.add_child(_capture_surface)
	_capture_surface.configure(registry, scene_drawer, lingpet_runtime, layout)
	var baseline_image: Image = await _capture_current_frame(_capture_surface)
	if baseline_image == null or baseline_image.is_empty():
		_fail("the focused production-renderer baseline frame could not be captured")
		return

	# Start-click exclusivity: the same parsed event reaches the real shell and
	# Input singleton. The controller must start the reaction and suppress the
	# route reader before update_selective can launch its ball.
	await _publish_mouse_button(true, companion_viewport_pos)
	print(
		"feedback12_r2_guardian_spring_click_reaction_live_qa: start_input_probe=%s"
		% {
			"raw_lmb": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
			"viewport_handled": get_tree().root.is_input_handled(),
			"reaction_started": lingpet_runtime.is_companion_click_reaction_active(),
			"shell_dispatch_count": _shell_dispatch_count,
			"shell_event": _last_shell_event_snapshot,
		}
	)
	if not bool(lingpet_runtime.is_companion_click_reaction_active()):
		_fail("the MainScene companion hit did not start the click reaction")
		return
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	if not _route_untouched(_main_node, tower_flow, route_runtime):
		_fail("the reaction start click leaked into route selection or serve")
		return
	await _publish_mouse_button(false, companion_viewport_pos)
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	lingpet_runtime.update(CLICK_REACTION_VISUAL_ADVANCE_SECONDS, _main_node, registry)
	if not bool(lingpet_runtime.is_companion_click_reaction_active()):
		_fail("the click reaction ended before its evidence frame")
		return
	companion_pos = _get_live_companion_position(_main_node, lingpet_runtime)
	companion_viewport_pos = _playfield_to_viewport(companion_pos, layout)
	var reaction_image: Image = await _capture_current_frame(_capture_surface)
	if reaction_image == null or reaction_image.is_empty():
		_fail("the focused production-renderer reaction frame could not be captured")
		return

	var output_dir := _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create the capture directory: %s" % output_dir)
		return
	var output_path := output_dir.path_join(OUTPUT_NAME)
	if reaction_image.save_png(output_path) != OK:
		_fail("could not save the click-reaction capture: %s" % output_path)
		return
	var pixel_result := _measure_reaction_delta(
		baseline_image,
		reaction_image,
		_capture_surface,
		companion_viewport_pos,
		float(layout.get("render_scale", 1.0))
	)
	var reaction_delta_pixels := int(pixel_result.get("delta_pixels", 0))
	if reaction_delta_pixels < MIN_REACTION_DELTA_PIXELS:
		_fail(
			"the reaction frame missed the companion ROI pixel-delta seal: %s"
			% pixel_result
		)
		return

	# An in-reaction click owns the skip and the press. It must not reach the
	# route serve reader even though Input.parse_input_event also holds raw LMB.
	await _publish_mouse_button(true, companion_viewport_pos)
	if bool(lingpet_runtime.is_companion_click_reaction_active()):
		_fail("an in-reaction click did not skip the reaction")
		return
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	if not _route_untouched(_main_node, tower_flow, route_runtime):
		_fail("an in-reaction click leaked into route selection or serve")
		return
	await _publish_mouse_button(false, companion_viewport_pos)
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)

	# Start a second real reaction, release its pointer suppression, then prove
	# ESC is also reaction-owned rather than opening pause or touching Tower.
	companion_pos = _get_live_companion_position(_main_node, lingpet_runtime)
	companion_viewport_pos = _playfield_to_viewport(companion_pos, layout)
	await _publish_mouse_button(true, companion_viewport_pos)
	if not bool(lingpet_runtime.is_companion_click_reaction_active()):
		_fail("the second MainScene companion hit did not start a reaction")
		return
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	if not _route_untouched(_main_node, tower_flow, route_runtime):
		_fail("the second reaction start click leaked into Tower")
		return
	await _publish_mouse_button(false, companion_viewport_pos)
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	await _publish_escape(true)
	if bool(lingpet_runtime.is_companion_click_reaction_active()):
		_fail("ESC did not skip the active companion reaction")
		return
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	if not _route_untouched(_main_node, tower_flow, route_runtime):
		_fail("reaction-owned ESC touched route selection or serve")
		return
	await _publish_escape(false)

	# The first fresh non-guardian press after release must immediately return to
	# normal route input. This also proves suppression is not stuck after skip.
	var normal_playfield_pos := _choose_non_guardian_point(companion_pos)
	var normal_viewport_pos := _playfield_to_viewport(normal_playfield_pos, layout)
	await _publish_mouse_button(true, normal_viewport_pos)
	tower_flow.update_selective(ROUTE_STEP_SECONDS, _main_node)
	var post_release_attempts := int(route_runtime.get_serve_attempt_count())
	var post_release_ball_active := bool(BattleSceneOwnerReader.get_value(
		_main_node,
		"ball_active",
		false
	))
	if post_release_attempts != 1 or not post_release_ball_active:
		_fail(
			"the first post-release non-guardian click did not launch normally: "
			+ "attempts=%d ball_active=%s"
			% [post_release_attempts, post_release_ball_active]
		)
		return
	await _publish_mouse_button(false, normal_viewport_pos)

	print("feedback12_r2_guardian_spring_click_reaction_live_qa: evidence_class=instrumented_main_scene_production_path")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: production_path=MainScene>battle_scene_shell>battle_scene_input_controller>lingpet_runtime+tower_flow")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: input_dispatch=Input.parse_input_event+instrumented_MainScene._unhandled_input>battle_scene_input_controller")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: visual_path=battle_scene_drawer.retained_noncombat_background+lingpet_runtime.draw")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: spring_retained_background=1")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: start_click_ball=0 serve=0")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: reaction_clicks=1 esc=1 ball=0 serve=0")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: post_release_first_click_ball=1 serve=1")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: reaction_pixel_delta=%d roi=%s" % [reaction_delta_pixels, pixel_result.get("roi", Rect2i())])
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: captures=1")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: capture=%s" % output_path)
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: fixture_boundary=seed_and_arrival_contract_debug_injected")
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: ok")
	_capture_surface.release_sources()
	_cleanup(true)
	baseline_image = null
	reaction_image = null
	route_runtime = null
	lingpet_runtime = null
	scene_drawer = null
	scene_input_controller = null
	tower_flow = null
	registry = null
	for _settle_frame in range(3):
		await get_tree().process_frame
	var quit_coordinator := get_tree().root.get_node_or_null("ApplicationQuitCoordinator")
	if quit_coordinator == null or not quit_coordinator.has_method("request_quit"):
		_fail("ApplicationQuitCoordinator was unavailable for strict teardown")
		return
	print("feedback12_r2_guardian_spring_click_reaction_live_qa: graceful_quit_requested=1")
	quit_coordinator.call("request_quit", 0)


func _arrive_at_guardian_spring(
	main_node: Node,
	tower_flow: Object,
	setup_click_position: Vector2
) -> Dictionary:
	var target: Dictionary = _find_route_target(tower_flow.get_route_aim_targets(), SPRING_KIND)
	if target.is_empty():
		return {"ok": false, "reason": "spring_target_missing"}
	var route_runtime: Object = _get_route_runtime(tower_flow)
	if route_runtime == null:
		return {"ok": false, "reason": "route_runtime_missing"}

	# Reuse the node-arrival fixture's seed and flight contract, but launch this
	# setup leg through MainScene input + the production route serve owner.
	tower_flow.update_selective(TowerAscentTuning.TEMP_ROUTE_AIM_ENTRY_ARM_SECONDS, main_node)
	await _publish_mouse_button(true, setup_click_position, false)
	tower_flow.update_selective(ROUTE_STEP_SECONDS, main_node)
	await _publish_mouse_button(false, setup_click_position, false)
	if (
		int(route_runtime.get_serve_attempt_count()) != 1
		or not bool(BattleSceneOwnerReader.get_value(main_node, "ball_active", false))
	):
		return {"ok": false, "reason": "production_setup_serve_failed"}
	var ball_pos := BattleSceneOwnerReader.get_vector2(main_node, "ball_pos", Vector2.ZERO)
	var target_pos: Vector2 = target.get("position", Vector2.ZERO)
	var direction := (target_pos - ball_pos).normalized()
	if direction == Vector2.ZERO:
		return {"ok": false, "reason": "spring_target_direction_zero"}
	main_node.set(
		"ball_vel",
		direction * (
			TowerAscentNodeArrivalTestFixture.REFERENCE_SERVE_SPEED_PER_SECOND / 60.0
		)
	)
	main_node.set("ball_pos_prev", ball_pos)
	for _step in range(MAX_ROUTE_FLIGHT_STEPS):
		tower_flow.update_selective(ROUTE_STEP_SECONDS, main_node)
		if str(tower_flow.get_phase_name()) == "MAP_TRANSITION":
			break
	if str(tower_flow.get_phase_name()) != "MAP_TRANSITION":
		return {
			"ok": false,
			"reason": "spring_target_not_reached",
			"ball_pos": BattleSceneOwnerReader.get_vector2(main_node, "ball_pos", Vector2.ZERO),
		}
	# Match the canonical node-arrival fixture exactly. A >=1 second selective
	# gap is the production suspend/resume fast-forward contract: it completes
	# the six-beat transition and defensively cancels a pending floor reveal.
	tower_flow.update_selective(1.0, main_node)
	return {
		"ok": (
			str(tower_flow.get_phase_name()) == "NODE_MODAL"
			and str(tower_flow.get_node_modal_kind()) == SPRING_KIND
		),
		"phase": str(tower_flow.get_phase_name()),
		"kind": str(tower_flow.get_node_modal_kind()),
	}


func _prepare_selection_state() -> bool:
	var selection_state := get_tree().root.get_node_or_null("GameSelectionState")
	if selection_state == null or not selection_state.has_method("set_stage"):
		return false
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "smasher",
			"runtime_id": "smasher",
			"name": "Smasher",
		})
	selection_state.set_stage(4)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()
	return true


func _prepare_battle_scene(main_node: Node) -> void:
	# Do not run the unrelated full combat lifecycle in this instrumented Tower
	# capture. The production shell/registry/input modules are already live from
	# _ready; the focused owner state below supplies the same route contracts
	# without starting the all-stage boot/resource warmup.
	# BattleSceneState and the selection startup lifecycle already publish the
	# Smasher owner fields. Calling configure_player_character here would enter
	# the unrelated full runtime-perk graph and invalidate this focused capture.
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var battle_flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if battle_flow != null:
		battle_flow.set("_battle_initialized", true)
		battle_flow.set("_stage_landing_intro_started", true)
		battle_flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	main_node.set("player_pos", INITIAL_PLAYER_POS)
	main_node.set("player_speed", 0.0)
	main_node.set("ball_pos", Vector2(307.5, 650.0))
	main_node.set("ball_pos_prev", Vector2(307.5, 650.0))
	main_node.set("ball_vel", Vector2.ZERO)
	main_node.set("ball_active", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.queue_redraw()


func _build_game_layout(
	main_node: Node,
	scene_input_controller: Object = null
) -> Dictionary:
	# Reuse the production Lingpet router's own layout builder so an instrumented
	# shell dispatch receives the exact coordinate space it would see naturally.
	var lingpet_input_router := _get_object_property(
		scene_input_controller,
		"_lingpet_input_router"
	)
	if (
		lingpet_input_router != null
		and lingpet_input_router.has_method("_build_input_game_layout")
	):
		var routed_layout: Variant = lingpet_input_router.call(
			"_build_input_game_layout",
			main_node,
			Callable(main_node, "_get_module")
		)
		if routed_layout is Dictionary and not (routed_layout as Dictionary).is_empty():
			return (routed_layout as Dictionary).duplicate(true)
	var layout_module: Object = _get_module(main_node, "battle_view_layout")
	if layout_module == null or not layout_module.has_method("build_game_layout"):
		return {}
	return layout_module.build_game_layout(
		main_node.get_viewport_rect().size,
		BattleSceneConfig.WIDTH,
		BattleSceneConfig.HEIGHT
	)


func _playfield_to_viewport(playfield_pos: Vector2, layout: Dictionary) -> Vector2:
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale := maxf(0.001, float(layout.get("render_scale", 1.0)))
	return game_offset + playfield_pos * render_scale


func _find_route_target(targets: Array, kind: String) -> Dictionary:
	for target_variant in targets:
		if target_variant is Dictionary:
			var target := target_variant as Dictionary
			if str(target.get("kind", "")) == kind:
				return target
	return {}


func _get_route_runtime(tower_flow: Object) -> Object:
	if tower_flow == null:
		return null
	var value: Variant = tower_flow.get("_route_serve_runtime")
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _route_untouched(
	main_node: Node,
	tower_flow: Object,
	route_runtime: Object
) -> bool:
	return (
		int(route_runtime.get_serve_attempt_count()) == 0
		and not bool(BattleSceneOwnerReader.get_value(main_node, "ball_active", false))
		and not bool(tower_flow.is_selector_launched())
		and str(tower_flow.get_selected_target_id()).is_empty()
	)


func _get_live_companion_position(main_node: Node, lingpet_runtime: Object) -> Vector2:
	var owner_pos := BattleSceneOwnerReader.get_vector2(
		main_node,
		"lingpet_companion_pos",
		Vector2.ZERO
	)
	var snapshot: Dictionary = lingpet_runtime.get_snapshot()
	var snapshot_value: Variant = snapshot.get("companion_pos", Vector2.ZERO)
	var snapshot_pos := (
		snapshot_value as Vector2
		if snapshot_value is Vector2
		else Vector2.ZERO
	)
	if owner_pos != Vector2.ZERO and snapshot_pos != Vector2.ZERO:
		if owner_pos.distance_to(snapshot_pos) > 0.1:
			return Vector2.ZERO
		return owner_pos
	return snapshot_pos if snapshot_pos != Vector2.ZERO else owner_pos


func _choose_non_guardian_point(companion_pos: Vector2) -> Vector2:
	var candidate := Vector2(40.0, 80.0)
	if absf(candidate.x - companion_pos.x) <= 90.0 and absf(candidate.y - companion_pos.y) <= 80.0:
		candidate = Vector2(BattleSceneConfig.WIDTH - 40.0, 80.0)
	return candidate


func _capture_current_frame(capture_surface: CanvasItem) -> Image:
	capture_surface.queue_redraw()
	for _frame in range(6):
		await get_tree().process_frame
		capture_surface.queue_redraw()
	await RenderingServer.frame_post_draw
	return get_tree().root.get_texture().get_image()


func _measure_reaction_delta(
	baseline: Image,
	reaction: Image,
	capture_surface: CanvasItem,
	companion_viewport_pos: Vector2,
	render_scale: float
) -> Dictionary:
	if baseline.get_size() != reaction.get_size():
		return {"delta_pixels": 0, "roi": Rect2i()}
	var radius := PIXEL_COMPARE_PLAYFIELD_RADIUS * maxf(0.001, render_scale)
	var canvas_rect := Rect2(
		companion_viewport_pos - Vector2(radius, radius),
		Vector2(radius * 2.0, radius * 2.0)
	)
	var canvas_to_capture: Transform2D = (
		get_tree().root.get_final_transform()
		* capture_surface.get_canvas_transform()
	)
	var capture_rect := canvas_to_capture * canvas_rect
	var roi := Rect2i(capture_rect).intersection(
		Rect2i(Vector2i.ZERO, baseline.get_size())
	)
	var delta_pixels := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			var before := baseline.get_pixel(x, y)
			var after := reaction.get_pixel(x, y)
			var channel_delta := (
				absf(after.r - before.r)
				+ absf(after.g - before.g)
				+ absf(after.b - before.b)
				+ absf(after.a - before.a)
			)
			if channel_delta >= PIXEL_CHANNEL_DELTA:
				delta_pixels += 1
	return {"delta_pixels": delta_pixels, "roi": roi}


func _inspect_companion_click_preconditions(
	lingpet_runtime: Object,
	companion_pos: Vector2
) -> Dictionary:
	var mount_state := _get_object_property(lingpet_runtime, "_mount_state")
	var presence_resolver := _get_object_property(
		lingpet_runtime,
		"_companion_body_presence_resolver"
	)
	var motion_state := _get_object_property(
		lingpet_runtime,
		"_companion_motion_state"
	)
	var ring_dash_state := _get_object_property(lingpet_runtime, "_ring_dash_state")
	var click_state := _get_object_property(
		lingpet_runtime,
		"_companion_click_reaction_state"
	)
	var profile := _get_object_property(lingpet_runtime, "_current_profile")
	var summoned := (
		lingpet_runtime.has_method("_is_guardian_summoned")
		and bool(lingpet_runtime.call("_is_guardian_summoned"))
	)
	var mounted := (
		mount_state != null
		and mount_state.has_method("is_mounted")
		and bool(mount_state.call("is_mounted"))
	)
	var body_available := (
		presence_resolver != null
		and presence_resolver.has_method("can_begin_click_reaction")
		and motion_state != null
		and ring_dash_state != null
		and bool(presence_resolver.call(
			"can_begin_click_reaction",
			motion_state,
			ring_dash_state
		))
	)
	var center_hit := (
		click_state != null
		and click_state.has_method("can_start_at")
		and bool(click_state.call("can_start_at", companion_pos, companion_pos))
	)
	var ready_texture: Object = null
	if (
		click_state != null
		and click_state.has_method("get_ready_texture")
		and profile != null
	):
		var texture_value: Variant = click_state.call("get_ready_texture", profile)
		if typeof(texture_value) == TYPE_OBJECT and is_instance_valid(texture_value):
			ready_texture = texture_value as Object
	return {
		"state": str(lingpet_runtime.get("_state")),
		"summoned": summoned,
		"mounted": mounted,
		"body_available": body_available,
		"center_hit": center_hit,
		"ready_texture": ready_texture != null,
		"all_ready": (
			summoned
			and not mounted
			and body_available
			and companion_pos != Vector2.ZERO
			and center_hit
			and ready_texture != null
		),
	}


func _get_object_property(target: Object, key: String) -> Object:
	if target == null:
		return null
	var value: Variant = target.get(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _publish_mouse_button(
	pressed: bool,
	position: Vector2,
	dispatch_to_shell: bool = true
) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = position
	event.global_position = position
	var shell_event := event.duplicate() as InputEventMouseButton
	Input.parse_input_event(event)
	if dispatch_to_shell:
		_dispatch_to_main_scene_shell(shell_event)
	await get_tree().process_frame


func _publish_escape(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = pressed
	event.echo = false
	var shell_event := event.duplicate() as InputEventKey
	Input.parse_input_event(event)
	_dispatch_to_main_scene_shell(shell_event)
	await get_tree().process_frame


func _dispatch_to_main_scene_shell(event: InputEvent) -> void:
	if (
		_main_node == null
		or not is_instance_valid(_main_node)
		or not _main_node.has_method("_unhandled_input")
	):
		return
	_last_shell_event_snapshot = {
		"class": event.get_class(),
		"pressed": event.is_pressed(),
	}
	if event is InputEventMouseButton:
		_last_shell_event_snapshot["button_index"] = event.button_index
		_last_shell_event_snapshot["position"] = event.position
	elif event is InputEventKey:
		_last_shell_event_snapshot["keycode"] = event.keycode
	_shell_dispatch_count += 1
	_main_node.call("_unhandled_input", event)


func _resolve_output_dir() -> String:
	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	return output_dir


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _release_test_input(position: Vector2) -> void:
	var mouse_release := InputEventMouseButton.new()
	mouse_release.button_index = MOUSE_BUTTON_LEFT
	mouse_release.pressed = false
	mouse_release.button_mask = 0
	mouse_release.position = position
	mouse_release.global_position = position
	Input.parse_input_event(mouse_release)
	var escape_release := InputEventKey.new()
	escape_release.keycode = KEY_ESCAPE
	escape_release.physical_keycode = KEY_ESCAPE
	escape_release.pressed = false
	Input.parse_input_event(escape_release)


func _cleanup(clear_main_registry: bool = false) -> void:
	_release_test_input(Vector2(40.0, 40.0))
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _capture_surface != null and is_instance_valid(_capture_surface):
		_capture_surface.queue_free()
	if _main_node != null and is_instance_valid(_main_node):
		if clear_main_registry:
			var gameplay_modules: Variant = _main_node.get("gameplay_modules")
			if gameplay_modules != null and gameplay_modules.has_method("clear_all"):
				gameplay_modules.clear_all()
		_main_node.queue_free()


func _fail(message: String) -> void:
	print("[Feedback12R2GuardianSpringClickReactionLiveQA] FAILURE: %s" % message)
	push_error(message)
	_cleanup()
	get_tree().quit(1)
