extends SceneTree

const Paths := preload("res://scripts/resources/battle_skill_cutin_paths.gd")
const Prewarm := preload("res://scripts/resources/battle_skill_cutin_prewarm.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Host := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const Menu := preload("res://scripts/ui/battle_entry_background_prewarm.gd")
const SmasherState := preload("res://scripts/characters/smasher_power_smash_cutin_state.gd")
const ViperState := preload("res://scripts/characters/viper_phantom_kick_cutin_state.gd")
const Boot := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")

class FinalGateOwner:
	extends RefCounted
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var selected_character_type := "viper"

class FinalGateConfig:
	extends RefCounted
	var equipped_skills := ["phantom_kick"]

class FinalGateBoot:
	extends "res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	# Earlier stage resources are already ready; exercise the real final gate.
	func prewarm_victory_highlight_frame_lane_step(_owner: Object, _getter: Callable) -> bool:
		return true
	func _run_stage_runtime_prewarm_step(_owner: Object, _getter: Callable, _stage: int, _index: int, _logger: Object = null) -> bool:
		return true

class ColdHost:
	extends "res://scripts/hud/skill_cutin_overlay_host.gd"
	var sync_calls := 0
	func _load_cutin_sheet_texture(_path: String, _label: String) -> Texture2D:
		sync_calls += 1
		return null

class DrawProbe:
	extends Node2D
	var host: Object
	var cutin: Object
	var drawn := 0
	func _draw() -> void:
		host.draw(self, cutin, Vector2(1334, 750))
		drawn += 1

var failures: Array[String] = []
var assertions := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var menu := Menu.new()
	var host := Host.new()
	for character: String in ["smasher", "viper"]:
		var defaults := Prewarm.default_equipped(character)
		var menu_paths: Array = menu._get_stage_runtime_threaded_paths(character, 2)
		var boot_paths: Array[String] = []
		for step: Dictionary in host._build_asset_prewarm_steps(character, defaults):
			if step.has("path"): boot_paths.append(str(step.path))
		for skill: String in ["power_smashing", "ghost_shot", "void_phantom", "smasher_wheel", "phantom_kick"]:
			var equipped := defaults.has(skill)
			check(host._get_cutin_profile(skill).get("sheet_paths", []) == Paths.get_skill_sheet_paths(skill), "renderer and loading share page identity " + skill)
			for path: String in Paths.get_skill_sheet_paths(skill):
				check(menu_paths.has(path) == equipped, "menu default membership " + character + ":" + skill)
				check(boot_paths.has(path) == equipped, "boot default membership " + character + ":" + skill)
			var fallback: String = str(Paths.get_skill_sheet_profile(skill).sheet_path)
			check(not menu_paths.has(fallback) and not boot_paths.has(fallback), "multipage fallback excluded " + skill)
		for path: String in Paths.get_asset_prewarm_paths(character, defaults):
			check(menu_paths.has(path) and boot_paths.has(path), "shared asset manifest " + path)
	check(Paths.get_equipped_sheet_paths("viper", []).is_empty(), "explicit empty equipment does not become default")
	check(Paths.get_equipped_sheet_paths("smasher", ["phantom_kick"]).is_empty(), "foreign character skill excluded")
	check(Paths.get_equipped_sheet_paths("viper", ["phantom_kick", "phantom_kick"]).size() == 4, "equipped pages deduplicated")
	check(Prewarm.loadout_key("smasher", ["ghost_shot", "drive"]) == Prewarm.loadout_key("smasher", ["drive", "ghost_shot"]), "order independent loadout identity")
	check(host.prewarm_assets_for_loadout_step("viper", []), "empty Viper loadout finishes")
	check(not host.prewarm_assets_for_loadout_step("viper", ["phantom_kick"]), "same-character new equipment invalidates completed loading")
	var final_owner := FinalGateOwner.new()
	var final_config := FinalGateConfig.new()
	var final_boot := FinalGateBoot.new()
	var getter := func(key: String) -> Object:
		if key == "skill_cutin_overlay_host": return host
		if key == "viper_skill_config": return final_config
		return null
	var stage_key := final_boot._get_stage_runtime_prewarm_key(final_owner, 1)
	final_boot.stage_runtime_prewarm_step_key = stage_key
	final_boot.stage_runtime_prewarm_step_index = Boot.STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT + final_boot._get_stage_specific_runtime_prewarm_step_count(final_owner, 1) - 1
	check(not final_boot.prewarm_stage_runtime_resources_step(final_owner, getter, false), "final stage gate holds equipment changed after character phase")
	check(final_boot.stage_runtime_resources_prewarmed_for_key != stage_key, "incomplete equipment cannot seal stage readiness")

	# This spy is deliberately at the old blocking seam. Reinstating the old
	# getter's sync load must fail, even when the asset is absent or OS-cached.
	var cold := ColdHost.new()
	var path: String = Paths.get_skill_sheet_paths("ghost_shot")[0]
	check(cold._get_cutin_sheet_texture(path) == null, "cold getter stays nonblocking")
	check(cold.sync_calls == 0, "cold getter never invokes synchronous loader")
	# Keep the draw assertion independent of the direct getter probe above.
	cold.sync_calls = 0
	var canvas := Node2D.new()
	root.add_child(canvas)
	var state := SmasherState.new()
	state.begin(1.0, "ghost_shot")
	cold.draw(canvas, state, Vector2(1334, 750))
	check(state.is_active() and state.is_presentation_suppressed(), "cold draw suppresses presentation only")
	check(cold.sync_calls == 0, "cold draw never synchronously loads")
	state.update(0.25)
	check(is_equal_approx(state.get_progress(), 0.25), "suppression preserves cast clock")
	state.update(1.0)
	check(not state.is_active(), "suppressed cast still finishes")
	state.begin(1.0, "ghost_shot")
	check(not state.is_presentation_suppressed(), "next cast retries readiness")
	# Until the requested pages land, every cast is skipped again: readiness is
	# per page load, not "one skipped cast". No frame has run since the request.
	cold.draw(canvas, state, Vector2(1334, 750))
	check(state.is_presentation_suppressed() and cold.sync_calls == 0, "casts before the pages land keep skipping without sync loads")
	state.suppress_presentation()
	state.reset()
	check(not state.is_presentation_suppressed(), "score/reset clears suppression")
	var viper := ViperState.new()
	viper.suppress_presentation()
	viper.reset()
	check(not viper.is_presentation_suppressed(), "Viper reset clears suppression")
	canvas.free()
	# Finish only requests this test actually launched; no cache clearing under
	# an in-flight engine loader, and no synchronous cleanup/drain.
	var deadline := Time.get_ticks_msec() + 120000
	while not Prewarm.get_request_snapshot().pending.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(Prewarm.get_request_snapshot().pending.is_empty(), "asynchronous requests settle")
	# No loading barrier: once requested (here by the cold draw above, through
	# the same CutinPrewarm.request_skill the unlock routes call), the background
	# pump alone must make the pages drawable, and the next cast draws through a
	# real draw notification from the shared cache, never the synchronous loader.
	# Scope: this starts from the draw-time request, not from an unlock call. The
	# unlock routes' own requests are sealed in battle_skill_cutin_unlock_resume_smoke;
	# unlock -> cast without a barrier is not one integrated test here.
	check(cold.is_cutin_ready_for_skill("ghost_shot"), "no-barrier pump makes requested pages ready")
	var probe := DrawProbe.new()
	probe.host = cold
	probe.cutin = SmasherState.new()
	probe.cutin.begin(1.0, "ghost_shot")
	probe.cutin.update(0.38)
	root.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	check(probe.drawn > 0 and not probe.cutin.is_presentation_suppressed() and cold.sync_calls == 0, "first cast after the no-barrier pump draws its cutin without a sync load")
	probe.free()
	deadline = Time.get_ticks_msec() + 120000
	while not final_boot.prewarm_stage_runtime_resources_step(final_owner, getter, false) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(final_boot.stage_runtime_resources_prewarmed_for_key == stage_key and host.is_cutin_ready_for_skill("phantom_kick"), "final stage gate releases only after current cutin pages are ready")
	check(not Loader.has_threaded_prewarm_in_flight(), "owned requests settle before failure fixture")
	if not Loader.has_threaded_prewarm_in_flight():
		# An unrelated worker must not turn a genuinely missing asset into an
		# endless foreign-slot wait. Use the loader's existing owner-seal fixture.
		var missing := "res://assets/ui/skill_cutin/missing_equipped_probe.png"
		Loader.force_threaded_texture_prewarm_in_progress_for_tests("res://cutin_foreign_owner_fixture.png")
		var waiting := Loader.prewarm_texture_threaded_step(str(Paths.get_skill_sheet_paths("power_smashing")[0]), "", "", 30000, 1, false, true, false)
		check(str(waiting.get("phase", "")) == "foreign_slot_wait", "no-sync foreign timeout identifies pending ownership rather than a missing asset")
		Prewarm.request_paths([missing])
		Prewarm._pump_pending()
		check(Prewarm.get_request_snapshot().pending.is_empty() and Prewarm.get_request_snapshot().failed.has(missing), "missing page settles despite unrelated in-flight owner")
		check(Loader.get_threaded_texture_prewarm_path_for_tests() == "res://cutin_foreign_owner_fixture.png", "missing page does not consume foreign owner")
		Loader.clear_caches()
	print("CUTIN_EQUIPPED_CHECKS assertions=%d failures=%s" % [assertions, JSON.stringify(failures)])
	if failures.is_empty(): print("battle_skill_cutin_equipped_prewarm_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(message)
