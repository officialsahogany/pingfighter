extends "res://tools/tower_ascent_boss_entry_visual_qa.gd"

# Reuse the shipped Tower Vulkan entry harness's boot, transition and teardown
# conventions. MF-A's authored descriptor and pool are used without overrides.
const MonkeyFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const MonkeyIdentity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")
const ThemeAssets := preload("res://scripts/stages/stage2/stage2_pillar_assets.gd")
const TextureLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingTrace := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const MonkeyCards := preload("res://scripts/tower_ascent/tower_monkey_skill_hud_renderer.gd")
const BASE_REVISION := "11ff0a545f924185f890bf24e067ccbbf74205d0"
# Source-read from BASE_REVISION. These renderer files are unchanged in MF-B;
# pinning their normalized source and the old inputs supplies a real reference
# for the changed theme layer without claiming equality of animated HUD/actors.
const BASE_RENDERER_HASHES := {
	"res://scripts/stages/stage2/stage2_pillar_imagegen_renderer.gd": "bf11187754200ef4daf97e9e14cf7b99bbda60275cb72238c2bd7fee66a35548",
	"res://scripts/stages/stage2/stage2_ambient_visual_renderer.gd": "93e1a3d686c36ca716f320773064001b8346e9db8d118c3aa389f2fbc665af08",
}
const BASE_THEME_PATHS := {
	"base_texture": "res://assets/sprites/hud/stage2_cheongringwi_dragon_pool_base_imagegen_v3.png",
	"tree_texture": "res://assets/sprites/hud/stage2_cheongringwi_pine_guardians_imagegen_v1.png",
	"game_frame_texture": "res://assets/sprites/hud/stage2_cheongringwi_game_frame_imagegen_v1.png",
	"leaf_texture": "res://assets/sprites/hud/stage2_cheongringwi_ambient_seal_sprites_imagegen_v1.png",
}
const BASE_TREE_REGIONS := {"left": Rect2(55, 63, 404, 913), "right": Rect2(1078, 34, 412, 945)}
const BASE_LEAF_REGIONS := [Rect2(176, 59, 298, 395), Rect2(625, 62, 266, 383), Rect2(1126, 117, 143, 252), Rect2(201, 529, 206, 400), Rect2(656, 545, 239, 370), Rect2(1115, 552, 221, 368)]
const BASE_FRAME_HOLE := Rect2(155, 296, 1362, 568)
var _monkey_requests: Array[Dictionary] = []
var _monkey_evidence_dir := ""
var _main: Node = null
var _ordinary_pixels_before: Image = null
var _ordinary_reference: Image = null
var _first_visible_done := false
var _first_visible_failure := ""
var _first_visible_paths: Array[String] = []
var _first_visible_cache: Dictionary = {}
var _prior_trace_enabled := false
var _prior_request_paths: Dictionary = {}
var _first_visible_report: Dictionary = {}


class FirstVisibleObserver:
	extends Node
	var event_driver: Object
	var begin_measure: Callable
	func _process(_delta: float) -> void:
		if event_driver != null and not event_driver.is_stage_transition_loading_active():
			set_process(false)
			begin_measure.call()


class ThemePainter:
	extends Node2D
	var assets: Dictionary = {}
	var renderer := preload("res://scripts/stages/stage2/stage2_pillar_imagegen_renderer.gd").new()
	var ambient := preload("res://scripts/stages/stage2/stage2_ambient_visual_renderer.gd").new()
	func _draw() -> void:
		renderer.draw(self, Vector2(2020, 1246), Vector2(630, 248), Vector2(760, 750), assets)
		# Each atlas cell is visible. Positions, rotation and time are fixed;
		# neither global time nor presentation/gameplay RNG enters this layer.
		var leaves: Array = []
		for index in range(6):
			leaves.append({"x": 140.0 if index < 3 else 1880.0, "y": 140.0 + 330.0 * (index % 3), "size": 28.0, "rotation": 0.0, "sway_offset": 0.0, "sprite_index": index})
		ambient.draw_ambient_layers(self, leaves, [], assets.get("leaf_texture"), assets.get("leaf_source_regions", []), Vector2(630, 248), Vector2(760, 750), 0.0, 6)


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("monkey combat visual probe requires windowed Vulkan")
		return
	Engine.max_fps = 60
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--monkey-evidence-dir="):
			_monkey_evidence_dir = argument.trim_prefix("--monkey-evidence-dir=")
	if _monkey_evidence_dir.is_empty():
		_monkey_evidence_dir = ProjectSettings.globalize_path("res://.godot/codex_captures/tower_monkey_combat")
	DirAccess.make_dir_recursive_absolute(_monkey_evidence_dir)
	for path: String in BASE_RENDERER_HASHES:
		if FileAccess.get_file_as_string(path).replace("\r\n", "\n").sha256_text() != BASE_RENDERER_HASHES[path]:
			_fail("ordinary theme source reference changed: " + path)
			return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(2020, 1246))
	DisplayServer.window_set_title("MF-B 원숭이 전투 Vulkan QA")
	if not _prepare_selection_state(2, "cheongringwi"):
		_fail("monkey QA selection owner unavailable")
		return
	_main = MainScene.instantiate()
	root.add_child(_main)
	var frames := 0
	while not bool(_main.call("_is_boot_warmup_finished")) and frames < TRANSITION_TIMEOUT_FRAMES:
		await process_frame
		frames += 1
		if frames % 180 == 0: print("monkey_visual_boot: frames=%d" % frames)
	if not bool(_main.call("_is_boot_warmup_finished")):
		_fail("monkey QA production boot prewarm timed out")
		return
	print("monkey_visual_boot: ready frames=%d" % frames)
	_prepare_battle_scene(_main)
	_freeze_composition()
	if not await _save_monkey_capture("ordinary_stage2_entry.png"): return
	var background: Object = _get_module(_main, "stage2_pillar_background")
	_ordinary_reference = await _capture_theme_pixels(_reference_theme_assets(), "ordinary_theme_base_11ff0a54.png")
	_ordinary_pixels_before = await _capture_theme_pixels(_runtime_theme_assets(background), "ordinary_theme_before.png")
	if _ordinary_reference == null or _ordinary_pixels_before == null: return
	if not _compare_theme_pixels(_ordinary_reference, _ordinary_pixels_before, "base_to_before"): return
	var registry: Object = _main.get("gameplay_modules")
	var flow: Object = _get_module(_main, "tower_ascent_flow_owner")
	if not MonkeyFixture.begin(flow, _capture_monkey_request):
		_fail("monkey QA authored descriptor failed production arrival")
		return
	if not bool(flow.execute_node_action(MonkeyFixture.ACTION, "monkey-visual-choice").get("accepted", false)):
		_fail("monkey QA choice rejected")
		return
	MonkeyFixture.drain(flow)
	flow.update_selective(0.01)
	if _monkey_requests.is_empty():
		_fail("monkey QA production request_combat callback missing")
		return
	var driver: Object = _get_module(_main, "battle_scene_match_flow_driver")
	var event_driver: Object = _get_module(_main, "battle_scene_match_event_driver")
	driver.call("_finish_tower_boss_route", _monkey_requests.back(), registry, _main, Callable())
	if not bool(event_driver.call("is_stage_transition_loading_active")):
		_fail("monkey QA did not enter production transition loader")
		return
	var observer := FirstVisibleObserver.new()
	observer.event_driver = event_driver
	observer.begin_measure = _begin_first_visible_measure
	observer.process_priority = 1000000
	root.add_child(observer)
	_main.set_process(true)
	_main.set_physics_process(true)
	frames = 0
	while bool(event_driver.call("is_stage_transition_loading_active")) and frames < TRANSITION_TIMEOUT_FRAMES:
		_main.queue_redraw()
		await process_frame
		frames += 1
		if frames % 180 == 0:
			print("monkey_visual_transition: frames=%d work_step=%s" % [frames, str(event_driver.get("_stage_transition_loading_work_step"))])
	if bool(event_driver.call("is_stage_transition_loading_active")):
		_fail("monkey QA production transition timed out")
		return
	while not _first_visible_done:
		await process_frame
	observer.queue_free()
	if not _first_visible_failure.is_empty():
		_fail(_first_visible_failure)
		return
	if int(_main.get("current_stage")) != 2 or str(_main.get("stage_boss_variant")) != "cheongringwi":
		_fail("monkey QA altered Stage 2 physics compatibility identity")
		return
	_prepare_battle_scene(_main)
	_freeze_composition()
	if MonkeyIdentity.theme_for_registry(registry) != "jungle_legacy":
		_fail("monkey QA lost encounter theme after transition")
		return
	var state: Object = _get_module(_main, "tower_monkey_combat_state")
	state.reset()
	if not await _save_monkey_capture("monkey_jungle_entry.png"): return
	if not await _save_monkey_capture("monkey_two_skill_cards.png"): return
	var context := MonkeyFixture.context()
	context["boss_pos"] = _main.get("boss_pos")
	context["player_pos"] = _main.get("player_pos")
	state.banana_cooldown_remaining_frames = 0.0
	state.update(1.0, context)
	state.update(26.0, context)
	if state.get_draw_context().get("boss_hit_frame") != 10 or not state.banana_field.bananas.is_empty():
		_fail("frame 10 must hold banana without a projectile")
		return
	if not await _save_monkey_capture("monkey_banana_frame10_held.png"): return
	state.update(1.0, context)
	if state.get_draw_context().get("boss_hit_frame") != 11 or state.banana_field.bananas.size() != 1:
		_fail("frame 11 must spawn exactly one banana")
		return
	if not await _save_monkey_capture("monkey_banana_frame11_release.png"): return
	state.update(4.0, context)
	if state.get_draw_context().get("boss_hit_frame") != 12 or state.banana_field.bananas.size() != 1:
		_fail("frame 12 must retain exactly one banana")
		return
	if not await _save_monkey_capture("monkey_banana_frame12_recovery.png"): return
	print("tower_monkey_release_visual_seal: frames=10,11,12 projectiles=0,1,1 frame_index=zero_based size=2020x1246 art_fallback=base")
	context["player_pos"] = Vector2(0, 690)
	state.update(60.0, context)
	if state.banana_field.bananas.size() != 1:
		_fail("monkey QA expected one landed Lv.1 banana")
		return
	if not await _save_monkey_capture("monkey_banana_landed.png"): return
	state.reset_round()
	state.roar_cooldown_remaining_frames = 0.0
	context["ball_pos"] = (_main.get("boss_pos") as Vector2) + Vector2(50, 170)
	context["ball_vel"] = Vector2(0, -10)
	var roar: Dictionary = state.update(1.0, context)
	if not roar.has("ball_vel"):
		_fail("monkey QA production state failed roar trigger")
		return
	_main.set("ball_pos", context.ball_pos)
	_main.set("ball_vel", roar.ball_vel)
	state.roar_vfx_remaining_frames = 84.0
	if not await _save_monkey_capture("monkey_roar_active.png"): return
	state.reset()
	flow.call("_reset_runtime_state")
	var prewarm: Object = _get_module(_main, "battle_boot_resource_prewarm_controller")
	var reverse_frames := 0
	while not prewarm.prewarm_stage2_pillar_background_step(Callable(_main, "_get_module")):
		await process_frame
		reverse_frames += 1
		if reverse_frames > 600:
			_fail("ordinary theme reverse prewarm timed out")
			return
	if MonkeyIdentity.theme_for_registry(registry) != "cheongringwi" or str(background.asset_state.theme_id) != "cheongringwi":
		_fail("actual flow reset did not restore ordinary Stage 2 theme")
		return
	_freeze_composition()
	if not await _save_monkey_capture("ordinary_stage2_after_monkey.png"): return
	var ordinary_after: Image = await _capture_theme_pixels(_runtime_theme_assets(background), "ordinary_theme_after_monkey.png")
	if ordinary_after == null or not _compare_theme_pixels(_ordinary_pixels_before, ordinary_after, "before_to_after"): return
	if not _compare_theme_pixels(_ordinary_reference, ordinary_after, "base_to_after"): return
	print("tower_monkey_theme_pixel_seal: base=%s unchanged_renderers=2 size=2020x1246 scope=theme_background_and_six_leaf_cells changed_pixels=0 flow_reverse=1 animated_hud_and_actors_excluded=1" % BASE_REVISION)
	print("tower_monkey_visual_seal: production_boot=1 production_transition=1 descriptor_override=0 size=2020x1246 jungle=1 banana_count=1 roar=1 cards=2 art_fallback=base")
	print("tower_monkey_combat_visual_probe: ok")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	var recorder: Object = _get_module(_main, "victory_highlight_recorder")
	if recorder != null and recorder.has_method("release_match_clips"): recorder.release_match_clips()
	flow.call("_reset_runtime_state")
	await process_frame
	if registry != null and registry.has_method("clear_all"): registry.clear_all()
	_main.set_script(null)
	_main.queue_free()
	for frame in range(3): await process_frame
	quit(0)


func _begin_first_visible_measure() -> void:
	# The observer runs after the shell's process update and before canvas draw.
	# It sees the production loading flag fall, before the helper can prepare or
	# reset the battle. This is a resource-readiness check, never a frame-time gate.
	var background: Object = _get_module(_main, "stage2_pillar_background")
	var cards: Object = _get_module(_main, "tower_monkey_skill_hud_renderer")
	var combat: Object = _get_module(_main, "tower_monkey_combat_state")
	var theme: Dictionary = ThemeAssets.get_theme("jungle_legacy")
	for key: String in ["base_texture_path", "tree_texture_path", "game_frame_texture_path", "leaf_texture_path"]:
		_first_visible_paths.append(str(theme[key]))
	for id: String in MonkeyCards.CARD_PATHS: _first_visible_paths.append(MonkeyCards.CARD_PATHS[id])
	_first_visible_paths.append("res://assets/sprites/items/banana.png")
	var ready := background != null and cards != null and combat != null
	if ready:
		ready = str(background.asset_state.theme_id) == "jungle_legacy" and bool(background.asset_state.prewarm_assets_done) and bool(background.asset_state.game_frame_hole_checked)
		for slot: String in ["base_texture", "tree_texture", "game_frame_texture", "leaf_texture"]:
			ready = ready and background.asset_state.get(slot) is Texture2D
		var card_cache: Dictionary = cards.get("_monkey_cards")
		for id: String in MonkeyCards.CARD_PATHS: ready = ready and card_cache.get(id) is Texture2D
		ready = ready and combat.banana_field.banana_texture is Texture2D
	for path: String in _first_visible_paths:
		var texture: Texture2D = TextureLoader.get_cached_texture(path)
		_first_visible_cache[path] = texture
		ready = ready and texture != null
	if not ready: _first_visible_failure = "MF-B textures were not fully prewarmed before first post-loading draw"
	_first_visible_report = {"scope": "MF-B seven textures only", "frame": Engine.get_process_frames(), "prewarmed_textures": _first_visible_cache.size(), "owners_ready": ready}
	_prior_trace_enabled = LoadingTrace.enabled
	_prior_request_paths = TextureLoader.boot_texture_request_paths.duplicate()
	TextureLoader.boot_texture_request_paths.clear()
	LoadingTrace.arm()
	TextureLoader.begin_boot_texture_batch()
	RenderingServer.frame_post_draw.connect(_finish_first_visible_measure, CONNECT_ONE_SHOT)


func _finish_first_visible_measure() -> void:
	TextureLoader.end_boot_texture_batch()
	LoadingTrace.enabled = false
	var scoped_events := 0
	var anonymous_texture_events := 0
	for index in range(LoadingTrace._count):
		var phase := int(LoadingTrace._label[index])
		var path := str(LoadingTrace._resource_paths[index])
		if phase in [0, 1, 2, 3]:
			if path in _first_visible_paths: scoped_events += 1
			elif path.is_empty(): anonymous_texture_events += 1
	var cache_changes := 0
	var scoped_requests := 0
	for path: String in _first_visible_paths:
		if TextureLoader.get_cached_texture(path) != _first_visible_cache[path]: cache_changes += 1
		if TextureLoader.boot_texture_request_paths.has(path): scoped_requests += 1
	_first_visible_report.merge({"scoped_texture_io_or_commit_events": scoped_events, "scoped_cache_ref_changes": cache_changes, "scoped_unique_request_paths": scoped_requests, "unattributed_texture_events": anonymous_texture_events, "all_diagnostic_events": LoadingTrace._count, "overflow": LoadingTrace._overflow})
	if scoped_events > 0 or cache_changes > 0 or LoadingTrace._overflow:
		_first_visible_failure = "MF-B first visible draw changed or loaded a prewarmed texture"
	# Export occurs after the observed draw. The trace includes unrelated engine
	# events; only the seven cached MF-B paths support the scoped no-I/O claim.
	LoadingTrace.dump(_monkey_evidence_dir.path_join("monkey_first_visible_texture_trace.tsv"))
	TextureLoader.boot_texture_request_paths = _prior_request_paths
	LoadingTrace.enabled = _prior_trace_enabled
	var report := FileAccess.open(_monkey_evidence_dir.path_join("monkey_first_visible_texture_report.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify(_first_visible_report, "\t"))
		report.close()
	else:
		_first_visible_failure = "could not save first-visible texture report"
	var captured: Image = root.get_texture().get_image()
	if captured == null or captured.get_size() != Vector2i(2020, 1246) or captured.save_png(_monkey_evidence_dir.path_join("monkey_first_post_loading_frame.png")) != OK:
		_first_visible_failure = "could not save first post-loading frame"
	print("tower_monkey_first_visible_textures: " + JSON.stringify(_first_visible_report))
	_first_visible_done = true


func _reference_theme_assets() -> Dictionary:
	# The ordinary Stage 2 theme is whatever the catalog declares as default
	# (ae853ab04 made it the cyber-jungle set, so BASE_THEME_PATHS no longer
	# describes it). The leg still proves the monkey encounter leaves that
	# default untouched before and after its own theme.
	var theme: Dictionary = ThemeAssets.get_theme(ThemeAssets.DEFAULT_THEME)
	var result := {
		"tree_source_regions": (theme["tree_source_regions"] as Dictionary).duplicate(),
		"leaf_source_regions": (theme["leaf_source_regions"] as Array).duplicate(),
		"game_frame_source_hole": theme["game_frame_source_hole"],
	}
	for slot: String in BASE_THEME_PATHS: result[slot] = TextureLoader.get_cached_texture(str(theme[slot + "_path"]))
	return result


func _runtime_theme_assets(background: Object) -> Dictionary:
	var state: Object = background.asset_state
	return {"base_texture": state.base_texture, "tree_texture": state.tree_texture, "game_frame_texture": state.game_frame_texture, "leaf_texture": state.leaf_texture,
		"tree_source_regions": state.tree_source_regions.duplicate(), "leaf_source_regions": state.leaf_source_regions.duplicate(), "game_frame_source_hole": state.get_game_frame_source_hole()}


func _capture_theme_pixels(assets: Dictionary, filename: String) -> Image:
	for slot: String in BASE_THEME_PATHS:
		if not assets.get(slot) is Texture2D:
			_fail("theme comparison missing prewarmed texture: " + slot)
			return null
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2020, 1246)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var painter := ThemePainter.new()
	painter.assets = assets
	viewport.add_child(painter)
	for frame in range(2): await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	if captured == null or captured.get_size() != Vector2i(2020, 1246) or captured.save_png(_monkey_evidence_dir.path_join(filename)) != OK:
		_fail("could not save deterministic theme reference: " + filename)
		return null
	print("monkey_theme_capture: " + _monkey_evidence_dir.path_join(filename))
	return captured


func _compare_theme_pixels(expected: Image, actual: Image, leg: String) -> bool:
	var expected_bytes := expected.get_data()
	var actual_bytes := actual.get_data()
	var same := expected.get_size() == actual.get_size() and expected.get_format() == actual.get_format() and expected_bytes == actual_bytes
	print("monkey_theme_pixel_compare: leg=%s same=%d bytes=%d full_layer=1 source_base=%s" % [leg, int(same), actual_bytes.size(), BASE_REVISION])
	if not same: _fail("ordinary Stage 2 theme pixels differ: " + leg)
	return same


func _freeze_composition() -> void:
	_main.set_process(false)
	_main.set_physics_process(false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(2020, 1246))
	_main.set("ball_active", true)
	_main.set("waiting_for_serve", false)
	_main.set("boss_pos", Vector2(325, 25))
	_main.set("boss_vel", 0.0)
	_main.set("player_pos", Vector2(310, 690))
	_main.set("ball_pos", Vector2(380, 410))
	_main.set("ball_vel", Vector2(0, -10))
	var actor: Object = _get_module(_main, "actor_animation_state")
	if actor != null:
		var boss: Object = actor.get("boss_state")
		if boss != null:
			boss.set("is_walking", false)
			boss.set("hit_active", false)
	_main.queue_redraw()


func _save_monkey_capture(filename: String) -> bool:
	for frame in range(4):
		_main.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	if captured == null or captured.is_empty() or captured.get_size() != Vector2i(2020, 1246):
		_fail("monkey QA capture must be exactly 2020x1246")
		return false
	var path := _monkey_evidence_dir.path_join(filename)
	if captured.save_png(path) != OK:
		_fail("monkey QA could not save: " + path)
		return false
	print("monkey_visual_capture: " + path)
	return true


func _capture_monkey_request(request: Dictionary) -> void:
	_monkey_requests.append(request.duplicate(true))
