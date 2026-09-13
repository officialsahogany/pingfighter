extends SceneTree

const Fixture := preload("res://tests/support/ember_top_bar_over_surface_fixture.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const MiniHost := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Tooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var saved_env := OS.get_environment(Retained.ENABLE_ENV)
	var had_env := OS.has_environment(Retained.ENABLE_ENV)
	Pieces.prewarm()
	check(Loader.load_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) != null, "authored top bar is prepared")
	var disable_late := "--disable-late-pass" in OS.get_cmdline_user_args()
	var restore_early := "--restore-early-pass" in OS.get_cmdline_user_args()
	for leg: String in ["default_unset", "retained_inline", "retained_no_host"]:
		if leg == "default_unset":
			OS.unset_environment(Retained.ENABLE_ENV)
		else:
			OS.set_environment(Retained.ENABLE_ENV, "1")
		Retained._enabled = null
		Tooltip.reset_for_test()
		var fixture := Fixture.new()
		fixture.open_modal("shop")
		var canvas := Fixture.ScreenCanvas.new()
		canvas.fixture = fixture
		canvas.battle = Fixture.BattleProbe.new()
		canvas.battle.disable_late_pass = disable_late
		fixture.pillar.restore_early_pass = restore_early
		root.add_child(canvas)
		var host: Node2D = Retained.prepare(canvas) if leg != "retained_no_host" else null
		# A previously visible child must also be suppressed by the explicit
		# immediate entry point, including the opt-in/no-pillar-host leg.
		var old_mini_host := MiniHost.new()
		canvas.add_child(old_mini_host)
		await render(canvas)
		var row: Dictionary = fixture.trace.receipt()
		check(bool(Retained.is_enabled()) == (leg != "default_unset"), leg + " actual env routing")
		check(host != null and host.frame_immediate if leg == "retained_inline" else host == null,
			leg + " actual begin_scene_frame inline policy")
		check(not old_mini_host.visible, leg + " no retained child above fade")
		check(row.late_calls == 1 and row.top_bar_commands > 0, leg + " visible late producer")
		check(row.pillar_calls == 0 and row.total_calls == 1 and row.samples == 1, leg + " exactly one band sample")
		var labels: Array = row.labels
		check(labels.find("draw.scene.tower_fullscreen_map") < labels.find("draw.scene.top_bar_over_surface")
			and labels.find("draw.scene.top_bar_over_surface") < labels.find("draw.scene.tower_fullscreen_fade"),
			leg + " fullscreen -> band -> fade order")
		if disable_late:
			print("NODE_MODAL_COUNTERPROOF_RED missing_late leg=%s late_commands=%d" % [leg, row.top_bar_commands])
		elif restore_early:
			print("NODE_MODAL_COUNTERPROOF_RED duplicate_early leg=%s band_calls=%d samples=%d" % [leg, row.total_calls, row.samples])
		elif row.pillar_calls == 0 and row.late_calls == 1 and row.samples == 1 and row.top_bar_commands > 0:
			print("NODE_MODAL_OVER_SURFACE_GREEN leg=%s pillar=%d late=%d samples=%d commands=%d" %
				[leg, row.pillar_calls, row.late_calls, row.samples, row.top_bar_commands])
		if not disable_late and not restore_early:
			for kind: String in [Tooltip.KIND_GOLD, Tooltip.KIND_MUHON, Tooltip.KIND_EMBER_PLAYER]:
				var anchor: Rect2 = fixture.board.get_top_bar_tooltip_hit_rect(kind)
				check(anchor.has_area(), leg + " tooltip anchor " + kind)
				fixture.board.debug_map_hint_pointer_override = anchor.get_center()
				await render(canvas)
				row = fixture.trace.receipt()
				check(row.early_tooltip_calls == 0 and row.tooltip_calls == 1 and row.tooltip_panels == 1
					and row.tooltip_commands > 0, leg + " exactly one post-surface tooltip " + kind)
				check(fixture.board.get_top_bar_tooltip_kind() == kind, leg + " tooltip same-frame kind " + kind)
				if row.early_tooltip_calls == 0 and row.tooltip_calls == 1 and row.tooltip_panels == 1 and row.tooltip_commands > 0:
					print("NODE_MODAL_TOOLTIP_GREEN leg=%s kind=%s early=%d calls=%d panels=%d last_top_bar_tooltip_draw_count=%d" %
						[leg, kind, row.early_tooltip_calls, row.tooltip_calls, row.tooltip_panels, row.tooltip_commands])
			fixture.board.debug_map_hint_pointer_override = Vector2(-1000, -1000)
			for fade: float in [0.0, 0.5, 1.0]:
				fixture.flow.set_node_modal_fade_progress_for_qa(fade)
				await render(canvas)
				check(fixture.trace.late_calls == 1 and fixture.trace.late_commands > 0, leg + " modal fade never gates band")
			for size: Vector2 in [Vector2(760, 750), Vector2(1920, 1080)]:
				canvas.view_size = size
				await render(canvas)
				check(fixture.hud.calls == 1 and fixture.trace.late_commands > 0, leg + " one inside/plaque currency draw")
			var choices := Fixture.Choices.new()
			for owner_key: String in ["victory_loot_phase_state", "runtime_perk_state"]:
				fixture.base.registry.entries[owner_key] = choices
				choices.active = true
				await render(canvas)
				check(fixture.mini.calls == 0 and fixture.hud.calls == 0 and fixture.board.tooltip_panels == 0,
					leg + " choice hides band, currency and tooltip " + owner_key)
				choices.active = false
				fixture.base.registry.entries.erase(owner_key)
			fixture.board.set_top_mini_visible(canvas, false)
			await render(canvas)
			check(fixture.mini.calls == 0 and fixture.hud.calls == 0, leg + " external hide composed")
			fixture.board.set_top_mini_visible(canvas, true)
			await render(canvas)
			check(fixture.mini.calls == 1 and fixture.hud.calls == 1, leg + " presentation restore")
			# Test the new pass itself in excluded phases; the existing map/route
			# presentation is outside F1 and is not changed to make this pass run.
			for phase: String in ["MAP_OVERLAY", "MAP_TRANSITION", "ROUTE_AIM"]:
				fixture.flow.set("_phase", phase)
				fixture.trace.reset()
				canvas.battle._draw_top_bar_over_screen_space_surface(canvas, fixture.base.registry,
					canvas.view_size, Fixture.Layout.new().build_game_layout(canvas.view_size, 760, 750))
				check(fixture.mini.calls == 0, leg + " excluded phase " + phase)
			fixture.flow.set("_phase", "NODE_MODAL")
			fixture.flow.set("_active", false)
			fixture.trace.reset()
			canvas.battle._draw_top_bar_over_screen_space_surface(canvas, fixture.base.registry,
				canvas.view_size, Fixture.Layout.new().build_game_layout(canvas.view_size, 760, 750))
			check(fixture.mini.calls == 0, leg + " inactive flow excluded")
		fixture.close()
		canvas.free()
	if had_env:
		OS.set_environment(Retained.ENABLE_ENV, saved_env)
	else:
		OS.unset_environment(Retained.ENABLE_ENV)
	Retained._enabled = null
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_node_modal_over_surface_smoke: %s checks=%d failures=%d" %
		["ok" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
