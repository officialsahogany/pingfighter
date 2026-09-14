extends SceneTree

# Seals for the loading-tip sand transition (LoadingTipSandHost):
#   - resolve_phase: out/in windows around each rotation boundary, opening
#     formation, and the no-transition negatives (single-tip rotation, static
#     ember line, period too short)
#   - the host owns the tip glyphs for the whole loading (shell alpha 0 while
#     hosted, 1 when the host is outside the tree): no crisp/baked crossfade,
#     so the settled text never re-renders or shifts (user real-play 2026-09-14)
#   - renderer integration: the host is created once per loading session,
#     bakes exactly the tips it needs (current + upcoming, re-baked on view
#     size / framebuffer scale change), animates the right grain set/mode per
#     window, and is released by hide_loading
#   - framebuffer-resolution bake: viewport size follows the canvas->framebuffer
#     scale, the glyph surface bakes at that scale, the text layer draws 1:1
#   - draw_minimal_chrome returns the drawn layout and honours tip_alpha
#   - grid multimesh: identity transforms, instance count = cols * rows, built
#     once and shared by both grain sets; host never registers _process

const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const LoadingTipSandHost := preload("res://scripts/core/loading_tip_sand_host.gd")
const BattleLoadingScreenRenderer := preload("res://scripts/core/battle_loading_screen_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const VIEW_SIZE := Vector2(1280.0, 720.0)

var _failures: Array[String] = []


class FakeStageNode:
	extends Node2D

	var current_stage := 3
	var selected_character_name := "세린"
	var selected_character_type := "viper"
	var ai_mode := "champion"


class LoadingDrawHarness:
	extends Node2D

	var renderer: Object = null
	var loading_owner: Object = null
	var view_size := Vector2(1280.0, 720.0)
	var context: Dictionary = {}

	func _draw() -> void:
		if renderer == null:
			return
		renderer.draw(self, loading_owner, Callable(self, "_get_module"), view_size, context)

	func _get_module(_key: String) -> Object:
		return null


# draw_minimal_chrome must run inside a real _draw; this probe records what
# each call returned for the given tip_alpha / pre-resolved text.
class LayoutProbeCanvas:
	extends Node2D

	var font: Font = null
	var results: Dictionary = {}

	func _draw() -> void:
		results["opaque"] = LoadingCameoCatalog.draw_minimal_chrome(
			self, font, Vector2(1280.0, 720.0), BattleLoadingTips.TIER_ADVANCED, "viper", 4.0, true, 0, "", {}, 1.0
		)
		results["hidden"] = LoadingCameoCatalog.draw_minimal_chrome(
			self, font, Vector2(1280.0, 720.0), BattleLoadingTips.TIER_ADVANCED, "viper", 4.0, true, 0, "", {}, 0.0
		)
		results["pre_resolved"] = LoadingCameoCatalog.draw_minimal_chrome(
			self, font, Vector2(1280.0, 720.0), BattleLoadingTips.TIER_ADVANCED, "viper", 4.0, true, 0, "", {}, 1.0, "도움말: 미리 계산한 문구"
		)
		results["no_tip"] = LoadingCameoCatalog.draw_minimal_chrome(self, font, Vector2(1280.0, 720.0), BattleLoadingTips.TIER_BASIC, "", 0.0, false)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_timing_constants()
	_verify_phase_mid_slot_is_idle()
	_verify_phase_out_window()
	_verify_phase_in_lead_targets_next_slot()
	_verify_phase_in_tail_forms_current_slot()
	_verify_phase_opening_formation()
	_verify_phase_no_transition_negatives()
	_verify_grid_multimesh_contract()
	_verify_uniform_font_sizes()
	await _verify_draw_minimal_chrome_layout_and_alpha()
	await _verify_renderer_session_lifecycle()
	await _verify_renderer_static_tip_has_no_transition()
	_verify_framebuffer_scale_bake()
	if _failures.is_empty():
		print("loading_tip_sand_host_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error("loading_tip_sand_host_smoke: %s" % failure)
	quit(1)


func _verify_uniform_font_sizes() -> void:
	var font: Font = ThemeDB.fallback_font
	var saved_override: String = LanguageSettings._test_locale_override
	for language in ["ko", "en", "ja", "zh", "es", "pt-BR", "ru", "ko"]:
		LanguageSettings.set_test_locale_override(language)
		for view in [Vector2(2020, 1246), Vector2(1920, 1080), Vector2(1280, 720), Vector2(760, 750)]:
			var reference: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, view, BattleLoadingTips.format_tip(0))
			var mismatch := false
			var overflow := false
			for index in range(BattleLoadingTips.get_tip_count()):
				for grip in ["", "space_arrows", "wasd_mouse", "gamepad"]:
					var layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, view, BattleLoadingTips.format_tip(index, grip))
					mismatch = mismatch or layout.body_font_size != reference.body_font_size or layout.label_font_size != reference.label_font_size or layout.label_pos != reference.label_pos
					# The minimum-size overflow at tiny legacy fixture canvases is
					# pre-existing; the production canvas must fit every sentence.
					if view.x >= 2020.0:
						overflow = overflow or float(layout.text_end_x) > float(layout.band_left) + float(layout.band_width) + 0.01
			_expect(not mismatch, "all localized/control tips keep body size, label size and baseline at %s/%s" % [language, view])
			_expect(not overflow, "uniform font keeps complete tip copy within the production band at %s/%s" % [language, view])
			for character in BattleLoadingTips.CHARACTER_TIPS_KO:
				var copy: String = BattleLoadingTips.format_rotation_tip(BattleLoadingTips.TIER_ADVANCED, str(character), BattleLoadingTips.get_tier_tip_count(BattleLoadingTips.TIER_ADVANCED))
				var layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, view, copy)
				_expect(layout.body_font_size == reference.body_font_size and layout.label_font_size == reference.label_font_size, "character tip shares the catalog font at %s/%s/%s" % [language, view, character])
	LanguageSettings.set_test_locale_override(saved_override)
	# A resize can change the common font, and restoring the size must restore
	# the original result instead of retaining the smaller cached value.
	var large: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(2020, 1246), BattleLoadingTips.format_tip(0))
	var small: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(1280, 720), BattleLoadingTips.format_tip(0))
	var restored: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(2020, 1246), BattleLoadingTips.format_tip(0))
	_expect(large.body_font_size > small.body_font_size and large.body_font_size == restored.body_font_size, "common font refreshes on resize in both directions")


func _verify_timing_constants() -> void:
	var period: float = BattleLoadingTips.TIP_ROTATE_SECONDS
	_expect(
		LoadingTipSandHost.OUT_LEAD + LoadingTipSandHost.IN_TAIL < period * 0.5,
		"scatter + gather must leave most of the rotation period as readable, settled text"
	)
	_expect(LoadingTipSandHost.OUT_DURATION < LoadingTipSandHost.OUT_LEAD, "the old tip must finish scattering before the slot flips")
	_expect(LoadingTipSandHost.IN_LEAD < LoadingTipSandHost.OUT_LEAD, "the new tip must start gathering only after the old one started scattering")
	_expect(LoadingTipSandHost.HOST_Z_INDEX < 2850, "sand grains must sit under the ink haze like the crisp text they replace")


func _verify_phase_mid_slot_is_idle() -> void:
	var phase: Dictionary = LoadingTipSandHost.resolve_phase(4.0, 8.0, true)
	_expect(int(phase.get("slot_index", -1)) == 0, "elapsed 4s of an 8s period is slot 0")
	_expect(float(phase.get("out_progress", 0.0)) < 0.0, "mid-slot has no scatter")
	_expect(float(phase.get("in_progress", 0.0)) < 0.0, "mid-slot has no gather")
	var late: Dictionary = LoadingTipSandHost.resolve_phase(12.0, 8.0, true)
	_expect(int(late.get("slot_index", -1)) == 1 and float(late.get("out_progress", 0.0)) < 0.0 and float(late.get("in_progress", 0.0)) < 0.0, "second slot mid-way is idle")


func _verify_phase_out_window() -> void:
	var start := 8.0 - LoadingTipSandHost.OUT_LEAD
	var just_started: Dictionary = LoadingTipSandHost.resolve_phase(start + 0.001, 8.0, true)
	_expect(float(just_started.get("out_progress", -1.0)) >= 0.0, "scatter begins OUT_LEAD before the boundary")
	_expect(float(just_started.get("in_progress", 0.0)) < 0.0, "gather has not begun at scatter start")
	var quarter: Dictionary = LoadingTipSandHost.resolve_phase(start + LoadingTipSandHost.OUT_DURATION * 0.25, 8.0, true)
	_expect(absf(float(quarter.get("out_progress", -1.0)) - 0.25) < 0.01, "scatter progress is linear across OUT_DURATION")
	var before: Dictionary = LoadingTipSandHost.resolve_phase(start - 0.05, 8.0, true)
	_expect(float(before.get("out_progress", 0.0)) < 0.0, "no scatter right before the scatter window")
	var finished: Dictionary = LoadingTipSandHost.resolve_phase(start + LoadingTipSandHost.OUT_DURATION + 0.01, 8.0, true)
	_expect(is_equal_approx(float(finished.get("out_progress", -1.0)), 1.0), "scatter clamps at 1 between OUT_DURATION and the boundary")


func _verify_phase_in_lead_targets_next_slot() -> void:
	var lead_start := 8.0 - LoadingTipSandHost.IN_LEAD
	var phase: Dictionary = LoadingTipSandHost.resolve_phase(lead_start + 0.1, 8.0, true)
	_expect(int(phase.get("slot_index", -1)) == 0, "during the lead the clock is still on the old slot")
	_expect(float(phase.get("in_progress", -1.0)) >= 0.0, "gather starts IN_LEAD before the boundary")
	_expect(not bool(phase.get("in_is_current", true)), "the gathering glyphs belong to the upcoming slot")
	_expect(float(phase.get("out_progress", -1.0)) >= 0.0, "scatter and gather overlap during the lead")


func _verify_phase_in_tail_forms_current_slot() -> void:
	var early: Dictionary = LoadingTipSandHost.resolve_phase(8.0 + 0.05, 8.0, true)
	_expect(int(early.get("slot_index", -1)) == 1, "after the boundary the clock is on the new slot")
	_expect(bool(early.get("in_is_current", false)), "after the boundary the gathering glyphs are the current slot")
	var expected := (0.05 + LoadingTipSandHost.IN_LEAD) / LoadingTipSandHost.IN_TOTAL
	_expect(absf(float(early.get("in_progress", -1.0)) - expected) < 0.01, "gather progress continues seamlessly across the boundary")
	_expect(float(early.get("out_progress", 0.0)) < 0.0, "old scatter is finished once the slot flips")
	var last: Dictionary = LoadingTipSandHost.resolve_phase(8.0 + LoadingTipSandHost.IN_TAIL - 0.001, 8.0, true)
	_expect(float(last.get("in_progress", -1.0)) > 0.99, "the gather reaches ~1 exactly at IN_TAIL so every cell has landed before the window closes")
	var done: Dictionary = LoadingTipSandHost.resolve_phase(8.0 + LoadingTipSandHost.IN_TAIL + 0.01, 8.0, true)
	_expect(float(done.get("in_progress", 0.0)) < 0.0, "gather ends IN_TAIL after the boundary")


func _verify_phase_opening_formation() -> void:
	var open: Dictionary = LoadingTipSandHost.resolve_phase(0.0, 8.0, true)
	if LoadingTipSandHost.FORM_ON_OPEN:
		_expect(is_equal_approx(float(open.get("in_progress", -1.0)), 0.0), "loading open starts the first tip's gather at 0")
		_expect(bool(open.get("in_is_current", false)), "the opening gather forms the first slot's tip")
		var settled: Dictionary = LoadingTipSandHost.resolve_phase(LoadingTipSandHost.IN_TOTAL + 0.01, 8.0, true)
		_expect(float(settled.get("in_progress", 0.0)) < 0.0, "first tip is settled once its gather ends")
		# Opening formation does not depend on a successor: single-tip rotations open the same way.
		var single: Dictionary = LoadingTipSandHost.resolve_phase(0.2, 8.0, false)
		_expect(float(single.get("in_progress", -1.0)) >= 0.0, "opening gather runs even without a next tip")
	else:
		_expect(float(open.get("in_progress", 0.0)) < 0.0, "without FORM_ON_OPEN the first tip is settled immediately")


func _verify_phase_no_transition_negatives() -> void:
	# No successor (single-tip rotation / static line): every window is idle.
	for elapsed in [7.0, 7.9, 8.05, 8.5]:
		var phase: Dictionary = LoadingTipSandHost.resolve_phase(float(elapsed), 8.0, false)
		_expect(float(phase.get("out_progress", 0.0)) < 0.0, "no successor: no scatter at %.2f" % float(elapsed))
		_expect(float(phase.get("in_progress", 0.0)) < 0.0, "no successor: no gather at %.2f" % float(elapsed))
	# Period too short to host a transition: idle.
	var short: Dictionary = LoadingTipSandHost.resolve_phase(1.4, 1.5, true)
	_expect(float(short.get("out_progress", 0.0)) < 0.0 and float(short.get("in_progress", 0.0)) < 0.0, "a period shorter than the transition never scatters")
	# Negative elapsed clamps to the opening state instead of wrapping.
	var negative: Dictionary = LoadingTipSandHost.resolve_phase(-3.0, 8.0, true)
	_expect(int(negative.get("slot_index", -1)) == 0, "negative elapsed clamps to slot 0")


func _verify_grid_multimesh_contract() -> void:
	LoadingTipSandHost.prewarm_assets()
	var multimesh: MultiMesh = LoadingTipSandHost._get_grain_multimesh()
	var dims: Vector2i = LoadingTipSandHost.get_grid_dimensions()
	_expect(multimesh != null, "prewarm builds the grain multimesh")
	if multimesh == null:
		return
	_expect(multimesh.instance_count == dims.x * dims.y, "instance count equals grid cols * rows")
	_expect(multimesh.transform_format == MultiMesh.TRANSFORM_2D, "grid uses 2D transforms")
	_expect(not multimesh.use_custom_data and not multimesh.use_colors, "grid carries no per-instance data; the shader derives homes from INSTANCE_ID")
	var buffer: PackedFloat32Array = multimesh.buffer
	_expect(buffer.size() == multimesh.instance_count * 8, "buffer holds exactly one 2D transform per instance")
	var identity_ok := true
	for index in [0, 1, dims.x, multimesh.instance_count - 1]:
		var xform: Transform2D = multimesh.get_instance_transform_2d(index)
		if not xform.is_equal_approx(Transform2D.IDENTITY):
			identity_ok = false
	_expect(identity_ok, "every sampled instance transform is identity (first, second, second row, last)")
	_expect(LoadingTipSandHost._get_grain_multimesh() == multimesh, "the multimesh is built once and shared")
	_expect(
		is_equal_approx(LoadingTipSandHost.GRID_REF_WIDTH, float(dims.x) * LoadingTipSandHost.CELL_REF_SIZE)
		and is_equal_approx(LoadingTipSandHost.GRID_REF_HEIGHT, float(dims.y) * LoadingTipSandHost.CELL_REF_SIZE),
		"grid reference size is exactly cols/rows * cell so texel homes map 1:1 onto the baked glyph viewport"
	)
	_expect(LoadingTipSandHost.GRID_REF_WIDTH >= 1280.0 - 150.0 - 92.0 - 48.0, "grid width covers the 16:9 tip band")


func _verify_draw_minimal_chrome_layout_and_alpha() -> void:
	var canvas := LayoutProbeCanvas.new()
	canvas.font = ThemeDB.fallback_font
	get_root().add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	var layout: Dictionary = canvas.results.get("opaque", {})
	_expect(not layout.is_empty(), "draw_minimal_chrome returns the drawn tip layout")
	_expect(bool(layout.get("drawn", false)), "tip_alpha 1 draws the crisp text")
	_expect(str(layout.get("text", "")) != "" and layout.get("font", null) != null, "layout carries the tip text and font")
	_expect(float(layout.get("text_end_x", 0.0)) > float(layout.get("band_left", 0.0)), "layout reports where the text ends")
	var expected_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", 4.0, 0, "", {})
	_expect(str(layout.get("text", "")) == expected_text, "layout text matches resolve_tip_text for the same clock")
	var hidden: Dictionary = canvas.results.get("hidden", {})
	_expect(not bool(hidden.get("drawn", true)), "tip_alpha 0 skips the crisp text draw (grains own the glyphs)")
	_expect(str(hidden.get("text", "")) == expected_text, "hidden layout still resolves the same text for the sand host")
	var pre_resolved: Dictionary = canvas.results.get("pre_resolved", {})
	_expect(str(pre_resolved.get("text", "")) == "도움말: 미리 계산한 문구", "a pre-resolved tip text bypasses the rotation lookup")
	_expect(str(pre_resolved.get("label_text", "")) == "도움말:" and str(pre_resolved.get("body_text", "")) == "미리 계산한 문구", "layout splits label and body")
	var no_tip: Dictionary = canvas.results.get("no_tip", {"unexpected": true})
	_expect(no_tip.is_empty(), "show_tip=false (boot flow) returns no layout")
	var next_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", 4.0 + BattleLoadingTips.TIP_ROTATE_SECONDS, 0, "", {})
	_expect(next_text != expected_text, "one period later resolves the following tip")
	_expect(LoadingCameoCatalog.is_tip_text_static({"ember_mode": true, "ember_intro": true}), "ember intro line is static")
	_expect(not LoadingCameoCatalog.is_tip_text_static({"ember_mode": true, "ember_intro": false}), "ember mode without intro still rotates")
	# The grid rect anchors on the band's left edge and covers the label ascent.
	var rect: Rect2 = LoadingTipSandHost.resolve_grid_rect(layout)
	_expect(is_equal_approx(rect.position.x, floor(float(layout.get("band_left", -1.0)))), "grid rect starts at the tip band's left edge")
	_expect(rect.position.y < float(layout.get("baseline_y", 0.0)) - float(layout.get("label_font_size", 0)) * 0.9, "grid rect top clears the label ascent")
	_expect(rect.end.y > float(layout.get("baseline_y", 0.0)) + 4.0, "grid rect bottom covers descenders")
	canvas.queue_free()


func _verify_renderer_session_lifecycle() -> void:
	var renderer := BattleLoadingScreenRenderer.new()
	var owner := FakeStageNode.new()
	var harness := LoadingDrawHarness.new()
	harness.renderer = renderer
	harness.loading_owner = owner
	get_root().add_child(harness)
	# The production owner (battle scene) is in the tree; the host only owns
	# the glyphs when its viewports can render, i.e. inside the tree.
	get_root().add_child(owner)
	renderer.prewarm_assets()
	renderer.prewarm_runtime_nodes(owner)
	_expect(owner.find_children(LoadingTipSandHost.HOST_NAME, "Node2D", true, false).size() == 1, "prewarm_runtime_nodes retains one sand host before the first loading draw")
	var prewarmed: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(int(prewarmed.get("viewport_count", 0)) == 2 and int(prewarmed.get("grain_node_count", 0)) == 2, "prewarm_runtime_nodes materializes the glyph viewports and grain sets before the first loading draw")
	_expect(not bool(prewarmed.get("visible", true)) and int(prewarmed.get("text_render_count", -1)) == 0, "prewarm creates nodes only: hidden, nothing baked")
	var period: float = BattleLoadingTips.TIP_ROTATE_SECONDS
	# Mid-slot: idle, opaque, nothing baked or visible.
	_set_elapsed(renderer, period * 0.5)
	harness.queue_redraw()
	await process_frame
	var idle: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(owner.find_children(LoadingTipSandHost.HOST_NAME, "Node2D", true, false).size() == 1, "loading draw reuses the retained sand host")
	_expect(bool(idle.get("visible", false)), "mid-slot keeps the sand host visible: it owns the settled glyphs")
	_expect(float(idle.get("text_alpha", 1.0)) <= 0.001, "mid-slot hands the shell alpha 0 so the crisp draw_string never competes with the baked glyphs")
	_expect(Array(idle.get("visible_sets", [0])).is_empty(), "mid-slot shows no grains")
	_expect(Array(idle.get("visible_text_layers", [])) == [0], "mid-slot shows the current set's baked glyph layer only")
	_expect(is_equal_approx(float(Array(idle.get("modes", [-1.0, -1.0]))[0]), LoadingTipSandHost.MODE_IN) and is_equal_approx(float(Array(idle.get("progresses", [-1.0, -1.0]))[0]), 1.0), "settled glyph layer runs the gather mask at progress 1 (every cell revealed)")
	_expect(int(idle.get("text_render_count", -1)) == 1, "mid-slot bakes the current tip once")
	# The headless root window carries the project's stretch transform, so the
	# expected bake scale is whatever canvas->framebuffer scale the host sees.
	var host_node: Node2D = renderer.loading_tip_sand_host
	var expected_scale: float = (host_node.get_viewport().get_final_transform() * host_node.get_canvas_transform()).get_scale().x
	_expect(absf(float(idle.get("bake_scale", 0.0)) - clampf(expected_scale, LoadingTipSandHost.BAKE_SCALE_MIN, LoadingTipSandHost.BAKE_SCALE_MAX)) < 0.001, "the bake follows the live canvas->framebuffer scale (expected %.3f, got %.3f)" % [expected_scale, float(idle.get("bake_scale", 0.0))])
	_expect(bool(idle.get("physics_interpolation_off", false)), "sand host disables physics interpolation")
	_expect(not bool(idle.get("processing", true)), "sand host never registers _process / _physics_process")
	# Scatter window: current set visible in OUT mode, current text baked once.
	_set_elapsed(renderer, period - LoadingTipSandHost.OUT_LEAD + 0.3)
	harness.queue_redraw()
	await process_frame
	var out_state: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(bool(out_state.get("visible", false)), "scatter window shows the sand host")
	_expect(Array(out_state.get("visible_sets", [])) == [0], "scatter animates only the current set (slot 0 -> set 0)")
	_expect(is_equal_approx(float(Array(out_state.get("modes", [-1.0, -1.0]))[0]), LoadingTipSandHost.MODE_OUT), "current set runs the scatter mode")
	_expect(float(Array(out_state.get("progresses", [-1.0, -1.0]))[0]) > 0.0, "scatter progress advanced with the clock")
	_expect(int(out_state.get("text_render_count", -1)) == 1, "scatter re-uses the glyphs baked at idle (still one bake)")
	_expect(float(out_state.get("text_alpha", 1.0)) <= 0.001, "scatter keeps the shell text hidden")
	_expect(Array(out_state.get("visible_text_layers", [])) == [0], "scatter erodes the current set's baked glyph layer")
	_expect(is_equal_approx(float(Array(out_state.get("text_layer_alphas", [0.0, 0.0]))[0]), 1.0), "baked glyph layer stays at full alpha; erosion is per cell, not a fade")
	var out_texts: Array = Array(out_state.get("rendered_text", []))
	var current_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", period - LoadingTipSandHost.OUT_LEAD + 0.3, int(renderer._tip_start_slot), renderer._resolve_tip_grip_style(owner), {})
	_expect(out_texts.size() == 2 and str(out_texts[0]) == current_text, "set 0 holds the current tip's glyphs")
	# Repeated frames inside the window must not re-bake.
	_set_elapsed(renderer, period - LoadingTipSandHost.OUT_LEAD + 0.4)
	harness.queue_redraw()
	await process_frame
	_expect(int(renderer.get_loading_tip_sand_debug_state().get("text_render_count", -1)) == 1, "a second scatter frame re-uses the baked glyphs")
	# Lead window: next set baked with the upcoming tip and gathering while set 0 still scatters.
	_set_elapsed(renderer, period - LoadingTipSandHost.IN_LEAD + 0.05)
	harness.queue_redraw()
	await process_frame
	var lead_state: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(Array(lead_state.get("visible_sets", [])) == [0, 1], "lead window animates both sets")
	_expect(Array(lead_state.get("visible_text_layers", [])) == [0, 1], "lead window shows both baked glyph layers (old eroding, new revealing)")
	_expect(is_equal_approx(float(Array(lead_state.get("modes", [-1.0, -1.0]))[1]), LoadingTipSandHost.MODE_IN), "next set runs the gather mode")
	_expect(int(lead_state.get("text_render_count", -1)) == 2, "lead window bakes the upcoming tip once")
	var next_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", period * 1.5, int(renderer._tip_start_slot), renderer._resolve_tip_grip_style(owner), {})
	_expect(str(Array(lead_state.get("rendered_text", ["", ""]))[1]) == next_text, "set 1 holds the upcoming tip's glyphs")
	_expect(next_text != current_text, "fixture rotation has more than one tip")
	# After the flip: set 1 keeps gathering as the current slot without re-baking; set 0 is done.
	_set_elapsed(renderer, period + 0.2)
	harness.queue_redraw()
	await process_frame
	var tail_state: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(Array(tail_state.get("visible_sets", [])) == [1], "after the flip only the gathering set is visible")
	_expect(int(tail_state.get("text_render_count", -1)) == 2, "the flip does not re-bake the tip that was already baked in the lead")
	_expect(float(tail_state.get("text_alpha", 1.0)) <= 0.001, "shell text stays hidden after the flip")
	# Settled: hidden host, opaque text.
	_set_elapsed(renderer, period + LoadingTipSandHost.IN_TAIL + 0.2)
	harness.queue_redraw()
	await process_frame
	var settled: Dictionary = renderer.get_loading_tip_sand_debug_state()
	_expect(bool(settled.get("visible", false)), "settled slot keeps the host visible with the new tip's glyph layer")
	_expect(Array(settled.get("visible_sets", [0])).is_empty(), "settled slot shows no grains")
	_expect(Array(settled.get("visible_text_layers", [])) == [1], "settled slot shows only the new set's baked glyph layer (no crossfade partner)")
	_expect(int(settled.get("text_layer_count", 0)) == 2, "host keeps one baked glyph layer per set")
	_expect(float(settled.get("text_alpha", 1.0)) <= 0.001, "settled slot keeps the shell alpha 0: the glyphs never swap renderers")
	_expect(int(settled.get("text_render_count", -1)) == 2, "settling does not re-bake")
	_expect(int(settled.get("viewport_count", 0)) == 2 and int(settled.get("grain_node_count", 0)) == 2, "host keeps two glyph viewports and two grain sets")
	_expect(int(settled.get("instance_count", 0)) == LoadingTipSandHost.GRID_INSTANCE_COUNT, "grain sets share the prewarmed grid")
	var released_host: Node = renderer.loading_tip_sand_host
	renderer.hide_loading()
	_expect(released_host == null or not is_instance_valid(released_host), "hide_loading frees the sand host")
	_expect(owner.find_children(LoadingTipSandHost.HOST_NAME, "Node2D", true, false).is_empty(), "hide_loading removes the sand host node")
	_expect(int(renderer.get_loading_tip_sand_debug_state().get("grain_node_count", -1)) == 0, "released renderer reports no grain sets")
	owner.queue_free()
	harness.queue_free()


func _verify_renderer_static_tip_has_no_transition() -> void:
	var renderer := BattleLoadingScreenRenderer.new()
	var owner := FakeStageNode.new()
	var harness := LoadingDrawHarness.new()
	harness.renderer = renderer
	harness.loading_owner = owner
	get_root().add_child(harness)
	renderer.prewarm_assets()
	var period: float = BattleLoadingTips.TIP_ROTATE_SECONDS
	# A static (ember intro) line cannot be produced through the null module
	# getter, so exercise the host contract directly: no successor => no windows.
	var host := LoadingTipSandHost.new()
	owner.add_child(host)
	get_root().add_child(owner)
	var alpha: float = host.prepare_frame(period - 0.5, period, "도움말: 고정 문구", "")
	_expect(alpha <= 0.001, "a hosted tip hands the shell alpha 0 even without a successor")
	var layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(ThemeDB.fallback_font, VIEW_SIZE, "도움말: 유일한 문구")
	host.prepare_frame(period - 0.5, period, "도움말: 유일한 문구", "도움말: 유일한 문구")
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 1.0)
	var state: Dictionary = host.get_debug_state()
	_expect(bool(state.get("visible", false)), "a single-tip rotation still shows its baked glyphs")
	_expect(Array(state.get("visible_sets", [0])).is_empty(), "a single-tip rotation (next == current) never scatters")
	_expect(Array(state.get("visible_text_layers", [])) == [0], "a single-tip rotation shows the settled glyph layer")
	_expect(int(state.get("text_render_count", -1)) == 1, "the settled glyphs are baked once")
	_expect(str(Array(state.get("rendered_text", [""]))[0]) == "도움말: 유일한 문구", "the baked text is the current tip")
	# Reverse leg: the same clock with a real successor scatters.
	host.prepare_frame(period - 0.5, period, "도움말: 유일한 문구", "도움말: 다음 문구")
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 1.0)
	_expect(Array(host.get_debug_state().get("visible_sets", [])) == [0], "with a successor the same clock scatters")
	_expect(int(host.get_debug_state().get("text_render_count", -1)) == 1, "scattering the same text does not re-bake it")
	# Completion fade drives both layers and can hide them entirely.
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 0.0)
	_expect(Array(host.get_debug_state().get("visible_sets", [0])).is_empty() and Array(host.get_debug_state().get("visible_text_layers", [0])).is_empty(), "a fully faded loading screen hides every grain set and glyph layer")
	# A host outside the tree cannot bake: the shell keeps drawing the text.
	var detached := LoadingTipSandHost.new()
	_expect(is_equal_approx(float(detached.prepare_frame(4.0, period, "도움말: 문구", "")), 1.0), "a detached host hands the shell alpha 1 (fallback to draw_string)")
	detached.free()
	host.tear_down()
	_expect(int(host.get_debug_state().get("grain_node_count", -1)) == 0, "tear_down drops the grain sets")
	owner.remove_child(host)
	host.free()
	renderer.hide_loading()
	owner.queue_free()
	harness.queue_free()


# The bake follows the canvas->framebuffer scale so the glyphs match the main
# viewport's oversampled text, and the layer origin snaps to framebuffer pixels.
func _verify_framebuffer_scale_bake() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1010, 623)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_root().add_child(viewport)
	var owner := FakeStageNode.new()
	viewport.add_child(owner)
	var host := LoadingTipSandHost.new()
	owner.add_child(host)
	# canvas_transform needs an attached canvas; set it after the first child.
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(0.5, 0.5))
	var layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(ThemeDB.fallback_font, VIEW_SIZE, "도움말: 배율 굽기")
	host.prepare_frame(4.0, 8.0, "도움말: 배율 굽기", "")
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 1.0)
	var state: Dictionary = host.get_debug_state()
	var rect: Rect2 = LoadingTipSandHost.resolve_grid_rect(layout)
	_expect(is_equal_approx(float(state.get("bake_scale", 0.0)), 0.5), "a half-scale canvas bakes at 0.5 framebuffer px per canvas unit")
	var sizes: Array = Array(state.get("viewport_sizes", []))
	_expect(sizes.size() == 2 and Vector2i(sizes[0]) == Vector2i(int(ceil(rect.size.x * 0.5)), int(ceil(rect.size.y * 0.5))), "glyph viewport is sized in framebuffer pixels (got %s)" % str(sizes))
	var origins: Array = Array(state.get("rendered_origin", []))
	var origin: Vector2 = Vector2(origins[0]) if origins.size() > 0 else Vector2.ZERO
	var framebuffer_origin: Vector2 = viewport.canvas_transform * origin
	_expect(framebuffer_origin.is_equal_approx(framebuffer_origin.round()), "layer origin snaps to whole framebuffer pixels (got %s)" % str(framebuffer_origin))
	_expect(origin.distance_to(rect.position) < 2.0, "snapping moves the origin by less than one framebuffer pixel in canvas units")
	var text_layer: Sprite2D = host.get_node_or_null(NodePath("TipSandText0")) as Sprite2D
	_expect(text_layer != null and text_layer.scale.is_equal_approx(Vector2(2.0, 2.0)), "text layer draws framebuffer texels 1:1 (scale = 1 / bake_scale)")
	var surface: Node2D = host.get_node_or_null(NodePath("TipGlyphViewport0/TipGlyphSurface")) as Node2D
	_expect(surface != null and surface.scale.is_equal_approx(Vector2(0.5, 0.5)), "glyph surface bakes at the framebuffer scale")
	# Changing the scale re-bakes with a new key; the same scale does not.
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 1.0)
	_expect(int(host.get_debug_state().get("text_render_count", -1)) == 1, "same text/scale does not re-bake")
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(0.75, 0.75))
	host.show_loading(VIEW_SIZE, ThemeDB.fallback_font, layout, 1.0)
	_expect(int(host.get_debug_state().get("text_render_count", -1)) == 2 and is_equal_approx(float(host.get_debug_state().get("bake_scale", 0.0)), 0.75), "a framebuffer scale change re-bakes at the new scale")
	host.tear_down()
	owner.remove_child(host)
	host.free()
	get_root().remove_child(viewport)
	viewport.free()


func _set_elapsed(renderer: Object, elapsed_seconds: float) -> void:
	# Pin the visible clock: the windows under test sit past process uptime.
	renderer.debug_visible_elapsed_override = elapsed_seconds


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
