extends SceneTree

const Fixture := preload("res://tests/support/ember_top_bar_noncombat_fixture.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const InputController := preload("res://scripts/core/battle_scene_input_controller.gd")

var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var renderer := Fixture.RewardRenderer.new()
	if not renderer.has_method("draw_tower_reward_top_bar_absorptions"):
		push_error("reward renderer must preserve the production top-bar absorption entry point")
		print("ember_top_bar_noncombat_surfaces_smoke: FAILED missing_top_bar_absorption")
		quit(1)
		return
	Pieces.prewarm()
	Loader.load_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
	Fixture.MapHint.prewarm()
	Fixture.InfoHint.prewarm()
	for leg: String in ["default_unset", "retained_inline"]:
		if leg == "default_unset": OS.unset_environment(Retained.ENABLE_ENV)
		else: OS.set_environment(Retained.ENABLE_ENV, "1")
		Retained._enabled = null
		var fixture := Fixture.new()
		check(fixture.graph_ready and fixture.flow.get_graph_nodes().size() > 25, "real route graph prepared")
		var canvas := Fixture.SurfaceCanvas.new()
		canvas.fixture = fixture
		root.add_child(canvas)
		var host: Node2D = Retained.prepare(canvas)
		for surface: String in ["reward", "overlay", "transition", "route"]:
			fixture.set_surface(surface)
			for sample in range(3):
				canvas.queue_redraw()
				await process_frame
				await process_frame
				var row := fixture.surface_receipt()
				var good: bool = row.pillar_calls == 0 and row.late_calls == 1 and row.total_calls == 1 \
					and row.samples == 1 and row.top_bar_commands > 0 and row.gold_fallback_calls == 0 and row.ember_mode
				check(good, "%s %s sample=%d single band %s" % [leg, surface, sample, row])
				check(row.boss == (3 if surface in ["reward", "overlay"] else -1), surface + " battle/run projection priority")
				check(row.player == 4, surface + " current Ember preserved")
				if surface == "route": check(row.normal_calls == 0, "route no legacy renderer")
				if surface == "reward":
					check(row.balance_calls == 0, "no duplicate reward balance")
					var title_rect: Rect2 = fixture.reward_renderer.title_bounds
					var board_rect: Rect2 = fixture.board.get_top_bar_layout().get("board_rect", Rect2())
					check(title_rect.has_area() and title_rect.position.y >= board_rect.end.y, "actual title paints below the top bar")
				check(not row.info_hit, surface + " TAB unavailable")
				check(row.map_hit == (surface in ["reward", "route"]), surface + " M matches input route")
				if sample == 2:
					print("NONCOMBAT_SURFACE_%s leg=%s surface=%s samples=3 pillar=%d late=%d commands=%d normal=%d gold_fallback=%d player=%d boss=%d" %
						["GREEN" if good else "RED", leg, surface, row.pillar_calls, row.late_calls, row.top_bar_commands,
						row.normal_calls, row.gold_fallback_calls, row.player, row.boss])
		check(host == null if leg == "default_unset" else host != null and host.frame_immediate, leg + " actual inline policy")
		var input_failures := failures.size()
		var input := InputController.new()
		var modules := Callable(fixture.base.registry, "get_instance")
		fixture.set_surface("reward")
		fixture.reward.force_external_modal_active = true
		canvas.queue_redraw()
		await process_frame
		await process_frame
		check(not fixture.board.get_map_hint_hit_rect().has_area(), "nested reward modal disables M hint")
		check(not input._handle_victory_loot_input(key(KEY_M), null, fixture.base.registry, modules), "nested reward modal owns M input")
		fixture.reward.force_external_modal_active = false
		check(input._handle_victory_loot_input(key(KEY_M), null, fixture.base.registry, modules), "reward M reaches existing router")
		check(fixture.flow.is_map_overlay_active() and fixture.flow.is_map_overlay_read_only(), "reward M opens read-only preview")
		fixture.flow.close_map_overlay()
		fixture.flow._finish_map_overlay_close()
		fixture.set_surface("route")
		canvas.queue_redraw()
		await process_frame
		await process_frame
		var hint: Rect2 = fixture.board.get_map_hint_hit_rect()
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = hint.get_center()
		mouse.pressed = true
		check(input._handle_tower_ascent_flow_input(mouse, null, fixture.base.registry, modules, {}), "route hint press consumed")
		check(not fixture.flow.is_map_overlay_active(), "route hint opens on release only")
		mouse.pressed = false
		check(input._handle_tower_ascent_flow_input(mouse, null, fixture.base.registry, modules, {}), "route hint release consumed")
		check(fixture.flow.is_map_overlay_active() and not fixture.flow.is_map_overlay_read_only(), "route hint shares M open_map_overlay")
		check(input._handle_tower_ascent_flow_input(key(KEY_M), null, fixture.base.registry, modules, {}), "map M close remains on flow router")
		check(fixture.flow.is_map_overlay_closing() and not fixture.flow.is_map_overlay_active(), "map M begins closing")
		canvas.queue_redraw()
		await process_frame
		await process_frame
		var closing := fixture.surface_receipt()
		check(closing.total_calls == 1 and closing.pillar_calls == 0 and closing.late_calls == 1 \
			and closing.top_bar_commands > 0 and not closing.map_hit and not closing.info_hit, "closing keeps one late band and disabled hints")
		fixture.flow._finish_map_overlay_close()
		check(input._handle_tower_ascent_flow_input(key(KEY_TAB), null, fixture.base.registry, modules, {}), "route TAB consumed by flow")
		check(fixture.flow.get_phase_name() == "ROUTE_AIM", "disabled TAB leaves route unchanged")
		print("NONCOMBAT_INPUT_%s leg=%s reward_M=read_only route_M=press_release TAB=disabled map_hints=disabled" %
			["GREEN" if failures.size() == input_failures else "RED", leg])
		fixture.set_surface("reward")
		canvas.queue_redraw()
		await process_frame
		await process_frame
		fixture.reward._purchase(0, canvas.view_size)
		check(fixture.reward.purchase_absorption_effects.size() == 1, "real reward purchase starts absorption")
		for progress: float in [0.05, 0.55, 0.98]:
			if fixture.reward.purchase_absorption_effects.is_empty(): break
			fixture.reward.purchase_absorption_effects[0]["elapsed"] = progress * float(fixture.reward.purchase_absorption_effects[0].duration)
			canvas.queue_redraw()
			await process_frame
			await process_frame
			var draws: Array = fixture.reward_renderer._selection_effects.draws
			check(draws.size() == 1 and draws[0].destination_kind == "top_bar_muhon"
				and draws[0].band_calls == 1, "reward absorption paints exactly once after the live top bar")
		fixture.reward.reset()
		canvas.queue_redraw()
		await process_frame
		await process_frame
		check(fixture.reward_renderer._selection_effects.draws.is_empty(), "reset removes the late absorption")
		input = null
		fixture.close()
		canvas.free()
	for failure: String in failures: push_error(failure)
	print("ember_top_bar_noncombat_surfaces_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)

func check(condition: bool, message: String) -> void:
	if not condition: failures.append(message)

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event
