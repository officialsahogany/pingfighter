extends SceneTree

const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const Twin := preload("res://scripts/characters/perk_fusion_spectral_twin_throw_state.gd")
const Policy := preload("res://scripts/items/active_item_throw_policy.gd")
const PerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
# The production perk HUD lives in the letterbox. Preserve a 760x750 playfield
# plus 150px on each side and production 55px top/bottom margins.
const VIEW_SIZE := Vector2i(1060, 860)
const RNG_SEED := 0x510925

var failures: Array[String] = []
var output_directory := "res://.tmp/spectral_twin_rev1"


class MeasuredBoomerang:
	extends "res://scripts/items/active_item_throw_boomerang.gd"
	var frame := 0
	var events: Array[Dictionary] = []

	func throw_boomerang(controller: Object, owner: Object, pending: Dictionary, registry: Object) -> void:
		_measure("spawn", pending, func() -> void: super.throw_boomerang(controller, owner, pending, registry))

	func spawn_trail_particle(controller: Object, pos: Vector2, gauntlet: bool = false, source: Dictionary = {}) -> void:
		_measure("flight", source, func() -> void: super.spawn_trail_particle(controller, pos, gauntlet, source))

	func spawn_break_particles(controller: Object, pos: Vector2, source: Dictionary = {}) -> void:
		_measure("impact", source, func() -> void: super.spawn_break_particles(controller, pos, source))

	func _measure(phase: String, source: Dictionary, action: Callable) -> void:
		# Deterministic QA instrumentation around a real production super call.
		# The global engine RNG has no exported state getter. Exact continuation
		# lookup counts consumed randf samples; the existing gameplay seal uses
		# the same probe. No fake registry, projectile or render owner is used.
		seed(RNG_SEED)
		var reference: Array[float] = []
		for _index in range(2049):
			reference.append(randf())
		seed(RNG_SEED)
		action.call()
		var next := randf()
		var draws := reference.find(next)
		var spectral := source.get(Policy.CLONE_RNG_KEY) is RandomNumberGenerator
		events.append({"frame": frame, "phase": phase, "spectral": spectral, "draws": draws})
		print("battle RNG frame=%d phase=%s spectral=%s draws=%d" % [frame, phase, spectral, draws])


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var before := Isolation.canonical_hashes()
	print("battle save SHA256 before=%s" % before)
	_expect(DisplayServer.get_name() != "headless", "full-path capture requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "full-path capture requires Vulkan")
	var run_id := "battle_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	output_directory = output_directory.path_join(run_id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	TowerFixture.begin_legacy_campaign()
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var owner: Node = packed.instantiate()
	var paths := Isolation.install(owner, run_id)
	if paths.is_empty():
		owner.free()
		push_error("save isolation failed before scene entry")
		quit(1)
		return
	root.add_child(owner)
	current_scene = owner
	print("battle entry scene=%s isolated_paths=%s" % [owner.scene_file_path, paths])
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "main.tscn must finish actual battle startup")
	# Keep the actual scene, registry, states and draw graph. Advance the throw
	# owner at fixed 60 Hz so screenshots land on reproducible flight/impact
	# frames without a human timing a keypress or affecting a user's game.
	owner.set_process(false)
	owner.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	var layout: Dictionary = ViewLayout.new().build_game_layout(Vector2(VIEW_SIZE), 760.0, 750.0)
	_expect(is_equal_approx(float(layout.get("render_scale", 0.0)), 1.0), "playfield must render at its native 760x750 size")
	print("battle viewport=%s native_playfield=760x750 layout=%s" % [VIEW_SIZE, layout])
	owner.set("ball_active", false)
	var registry: Object = owner.get("gameplay_modules")
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var perks: Object = registry.get_instance("runtime_perk_state")
	var catalog := PerkCatalog.new()
	var owned_before: bool = perks.has_perk_fusion_byproduct(Twin.BYPRODUCT_ID)
	perks.runtime_skill_levels.merge({
		"item_luck": int(catalog.get_perk_data("item_luck").get("max_level", 0)),
		"common_bulk_up": int(catalog.get_perk_data("common_bulk_up").get("max_level", 0)),
	}, true)
	var record: Dictionary = perks.commit_perk_fusion(["item_luck", "common_bulk_up"], {
		"outcome": "byproduct", "byproducts": [Twin.BYPRODUCT_ID],
	}, catalog)
	var owned_after: bool = perks.has_perk_fusion_byproduct(Twin.BYPRODUCT_ID)
	_expect(not owned_before and not record.is_empty() and owned_after, "real fusion commit must acquire the unowned byproduct")
	print("battle acquisition owned_before=%s committed=%s owned_after=%s" % [owned_before, not record.is_empty(), owned_after])
	var runtime: Object = registry.get_instance("active_item_runtime")
	_expect(runtime.grant_item_to_slot("boomerang", owner, registry), "real active-item grant must succeed")
	var controller: Object = runtime.throw_controller
	var measured := MeasuredBoomerang.new()
	controller.throw_boomerang = measured
	_expect(runtime.use_slot(0, owner, registry), "real active-item slot use must queue its windup")
	_expect(controller.pending_throws.size() == 1, "slot use must produce one real pending throw")
	if controller.pending_throws.is_empty():
		await _finish(owner, before)
		return
	controller.pending_throws[0][Twin.FORCED_ROLL_KEY] = 0.0
	# Let the production wall-clock windup expire; its normal update releases
	# the throw and invokes the production fusion clone builder.
	var release_deadline := Time.get_ticks_msec() + 3000
	while controller.boomerangs.is_empty() and Time.get_ticks_msec() < release_deadline:
		controller.update(owner, registry, 1.0 / 60.0)
		await process_frame
	_expect(controller.boomerangs.size() == 2, "one active item must create one real and one spectral projectile")
	print("battle spawn count=%d real=%d spectral=%d" % [controller.boomerangs.size(), _count_role(controller.boomerangs, false), _count_role(controller.boomerangs, true)])
	for frame in range(1, 23):
		measured.frame = frame
		controller.update(owner, registry, 1.0 / 60.0)
		owner.request_battle_redraw()
		owner._flush_battle_redraw_request()
		await process_frame
	_expect(controller.boomerangs.size() == 2, "flight capture must still contain both projectiles")
	await _capture(owner, "01_flight")
	# Stage the actual ball collision geometry at each live projectile. The
	# production update detects contact and creates the normal break particles.
	owner.set("ball_active", true)
	for contact in range(2):
		if controller.boomerangs.is_empty():
			break
		measured.frame = 23 + contact
		owner.set("ball_pos", controller.boomerangs[0].position)
		controller.update(owner, registry, 1.0 / 60.0)
	_expect(controller.boomerangs.is_empty() and controller.boomerang_particles.size() > 0, "real collision path must remove projectiles and emit impact particles")
	await _capture(owner, "02_impact")
	owner.set("ball_active", false)
	for frame in range(25, 100):
		measured.frame = frame
		controller.update(owner, registry, 1.0 / 60.0)
	await _capture(owner, "03_result_hud")
	for phase in ["spawn", "flight", "impact"]:
		var real_draws := 0
		var clone_draws := 0
		var real_calls := 0
		var clone_calls := 0
		for event in measured.events:
			if event.phase != phase:
				continue
			_expect(event.draws >= 0, "RNG measurement must stay within its calibrated window")
			if event.spectral:
				clone_draws += int(event.draws)
				clone_calls += 1
			else:
				real_draws += int(event.draws)
				real_calls += 1
		print("battle phase=%s spectral clone=%d real=%d clone_calls=%d real_calls=%d" % [phase, clone_draws, real_draws, clone_calls, real_calls])
		_expect(clone_calls > 0 and real_calls > 0 and clone_draws == 0 and real_draws > 0, "full battle %s must reach both roles with clone=0 and real>0" % phase)
	_expect(FileAccess.file_exists(paths.plaza), "scene startup must materialize its isolated plaza save")
	await _finish(owner, before)


func _capture(owner: Node, label: String) -> void:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == VIEW_SIZE, "capture must preserve the native playfield and production pillar HUD")
	if captured != null:
		var path := output_directory.path_join(label + ".png")
		_expect(captured.save_png(path) == OK, "capture must save successfully")
		print("battle capture=%s size=%s" % [ProjectSettings.globalize_path(path), captured.get_size()])


func _count_role(projectiles: Array, spectral: bool) -> int:
	var count := 0
	for projectile: Dictionary in projectiles:
		if (projectile.get(Policy.CLONE_RNG_KEY) is RandomNumberGenerator) == spectral:
			count += 1
	return count


func _finish(owner: Node, before: Dictionary) -> void:
	# This isolated run prewarms every item but never equips venom mist. Its
	# baseline host stays unparented, so the canvas-owned teardown registry
	# cannot discover it. Retire that fixture resource through its existing
	# owner API; do not change the unrelated production VFX lifecycle here.
	var registry: Object = owner.get("gameplay_modules")
	var mythic: Object = registry.get_cached_instance("mythic_item_runtime")
	if mythic != null:
		var prior: Dictionary = mythic.get_venom_mist_fx_pipeline_status()
		mythic.tear_down_venom_mist_fx(true)
		var retired: Dictionary = mythic.get_venom_mist_fx_pipeline_status()
		print("battle QA prewarm host cleanup: before=%s after=%s" % [prior, retired])
		_expect(not bool(retired.get("host_prewarmed", true)), "QA must release its prewarmed venom host")
	current_scene = null
	owner.queue_free()
	for _frame in range(6):
		await process_frame
	TowerFixture.end_feature_flag_scope()
	var after := Isolation.canonical_hashes()
	_expect(before == after, "canonical saves must have identical SHA256 after the full battle and teardown")
	print("battle save SHA256 after=%s unchanged=%s" % [after, before == after])
	if failures.is_empty():
		print("spectral_twin_throw_battle_visual_qa: ok")
	else:
		for failure in failures:
			push_error(failure)
	# Let _run return and release its local registry/runtime references before
	# the application's production audio/cache drain performs the final quit.
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
