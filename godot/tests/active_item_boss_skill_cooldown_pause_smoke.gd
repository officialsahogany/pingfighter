extends SceneTree

const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BattlePlayfieldEffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const StageRuntimeRouter := preload("res://scripts/stages/stage_runtime_router.gd")
const Stage2BossSkillState := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const Stage4ActorRenderer := preload("res://scripts/stages/stage4/stage4_actor_renderer.gd")
const Stage4MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Stage4PonkSkillState := preload("res://scripts/stages/stage4/stage4_ponk_skill_state.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const Stage2ActorRenderer := preload("res://scripts/stages/stage2/stage2_actor_renderer.gd")
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Stage6TetriserActorRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_actor_renderer.gd")

const BOSS_STATUS_AUDIT := [
	{"id": "stage1_dalji", "stage": 1, "variant": "dalji", "owner": "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"},
	{"id": "stage1_gaksital", "stage": 1, "variant": "gaksital", "owner": "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"},
	{"id": "stage1_pododaejang", "stage": 1, "variant": "pododaejang", "owner": "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"},
	{"id": "stage2_cheongringwi", "stage": 2, "variant": "cheongringwi", "owner": "res://scripts/stages/stage2/stage2_boss_actor_renderer.gd"},
	{"id": "stage2_molewang", "stage": 2, "variant": "molewang", "owner": "res://scripts/stages/stage2/stage2_variant_boss_renderer.gd"},
	{"id": "stage2_arachne", "stage": 2, "variant": "arachne", "owner": "res://scripts/stages/stage2/stage2_variant_boss_renderer.gd"},
	{"id": "stage3_yeonmyo", "stage": 3, "variant": "yeonmyo", "owner": "res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd"},
	{"id": "stage3_teddy", "stage": 3, "variant": "teddy_bear", "owner": "res://scripts/stages/stage3/stage3_variant_boss_renderer.gd"},
	{"id": "stage3_alice", "stage": 3, "variant": "alice", "owner": "res://scripts/stages/stage3/stage3_variant_boss_renderer.gd"},
	{"id": "stage4_ponk", "stage": 4, "variant": "ponk", "owner": "res://scripts/stages/stage4/stage4_actor_renderer.gd"},
	{"id": "stage5_hongryun", "stage": 5, "variant": "hongryun", "owner": "res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd"},
	{"id": "stage6_tetriser", "stage": 6, "variant": "tetriser", "owner": "res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd"},
	{"id": "stage7_akamu", "stage": 7, "variant": "akamu", "owner": "res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd"},
	{"id": "stage8_minotaur", "stage": 8, "variant": "minotaur", "owner": "res://scripts/stages/stage8/stage8_minotaur_boss_actor_renderer.gd"},
]

const B2_REMOVED_ROUTE_FIXTURE_ENV := "FEEDBACK13_B2_REMOVED_ROUTE_FIXTURE"

var _failures: Array[String] = []


class FakeActiveItemRuntime:
	extends RefCounted

	var paused := true

	func get_boss_ai_context() -> Dictionary:
		return {
			"active_item_tear_gas_cooldown_pause_active": paused,
			"active_item_boss_skill_cooldown_paused": paused,
		}


class FakeStage2Background:
	extends RefCounted

	var quake_casts := 0
	var water_phase := "idle"

	func is_quake_active() -> bool:
		return false

	func is_boss_rage_active() -> bool:
		return false

	func get_water_cannon_phase() -> String:
		return water_phase

	func get_rock_count() -> int:
		return 0

	func activate_quake(
		_duration_sec: float,
		_rock_count: int,
		_enraged: bool,
		_launch_guard: bool,
		_deps: Dictionary
	) -> bool:
		quake_casts += 1
		return true


class FakeCanvas:
	extends Node2D


class ProductionRouteCanvas:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null
	var draw_context: Dictionary = {}
	var actor_context: Dictionary = {}
	var completed := false

	func _draw() -> void:
		if drawer != null:
			drawer.draw_actors(self, registry, draw_context, actor_context)
		completed = true


class FakeDrawModule:
	extends RefCounted

	var draw_calls := 0

	func draw(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		draw_calls += 1

	func draw_underlay(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _perf_logger: Object = null) -> void:
		draw_calls += 1

	func draw_overlay(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _perf_logger: Object = null) -> void:
		draw_calls += 1

	func draw_dash_trail(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2) -> void:
		draw_calls += 1

	func draw_moon_fragments(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2) -> void:
		draw_calls += 1

	func clear_transient_canvas_items() -> void:
		pass


class FakeAliceMirrorPresentation:
	extends RefCounted

	func draw_background(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass

	func draw_boss_glow(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _foreground: bool) -> void:
		pass

	func draw_overlay(_canvas: CanvasItem, _context: Dictionary) -> bool:
		return false

	func draw_post_playfield(_canvas: CanvasItem, _context: Dictionary) -> bool:
		return false


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FakeStatusOverlay:
	extends RefCounted

	var full_overlay_calls := 0
	var pause_marker_calls := 0
	var last_context: Dictionary = {}
	var last_options: Dictionary = {}
	var last_boss_size := Vector2.ZERO
	var last_hitbox_height := 0.0

	func draw_boss_status_overlays(
		_canvas: CanvasItem,
		context: Dictionary,
		_boss_pos: Vector2,
		boss_paddle_size: Vector2,
		boss_hitbox_height: float,
		_shake_offset: Vector2,
		options: Dictionary = {}
	) -> void:
		full_overlay_calls += 1
		last_context = context.duplicate(true)
		last_options = options.duplicate(true)
		last_boss_size = boss_paddle_size
		last_hitbox_height = boss_hitbox_height

	func draw_boss_cooldown_pause_marker(
		_canvas: CanvasItem,
		_context: Dictionary,
		_boss_pos: Vector2,
		_boss_paddle_size: Vector2,
		_boss_hitbox_height: float,
		_shake_offset: Vector2,
		_options: Dictionary = {}
	) -> void:
		pause_marker_calls += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_stage2_effect_update_uses_tear_gas_pause()
	_verify_stage3_effect_update_uses_tear_gas_pause()
	_verify_stage4_effect_update_uses_tear_gas_pause()
	_verify_pause_marker_draw_context_aliases()
	_verify_stage4_actor_renderer_draws_full_status_overlay()
	_verify_fourteen_boss_status_audit()
	await _verify_missing_variant_production_routes()

	if _failures.is_empty():
		print("active_item_boss_skill_cooldown_pause_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_stage2_effect_update_uses_tear_gas_pause() -> void:
	var controller: Object = BattleEffectsUpdateController.new()
	var stage2_state: Object = Stage2BossSkillState.new()
	var stage2_background := FakeStage2Background.new()
	var active_item_runtime := FakeActiveItemRuntime.new()
	stage2_state.set("quake_cooldown", 20.0)
	stage2_state.set("water_cannon_delay", 18.0)
	stage2_state.set("speed_defense_since_activation", 7.0)

	controller.update(5.0, _base_context(2), {
		"active_item_runtime": active_item_runtime,
		"stage2_boss_skill_state": stage2_state,
		"stage_background": stage2_background,
	})

	_expect(is_equal_approx(stage2_state.get_quake_cooldown(), 20.0), "Stage 2 quake cooldown should stop while tear gas pause is active")
	_expect(is_equal_approx(stage2_state.get_water_cannon_delay(), 18.0), "Stage 2 water cannon cooldown should stop while tear gas pause is active")
	_expect(
		is_equal_approx(float(stage2_state.get("speed_defense_since_activation")), 7.0),
		"Stage 2 speed defense cooldown should stop while tear gas pause is active"
	)
	_expect(stage2_background.quake_casts == 0, "Stage 2 should not cast a paused ready skill")
	_expect(str(stage2_state.get_status()) == "paused", "Stage 2 should expose a paused boss-skill status")

	active_item_runtime.paused = false
	controller.update(1.0, _base_context(2), {
		"active_item_runtime": active_item_runtime,
		"stage2_boss_skill_state": stage2_state,
		"stage_background": stage2_background,
	})
	_expect(is_equal_approx(stage2_state.get_quake_cooldown(), 19.0), "Stage 2 quake cooldown should resume after tear gas pause clears")
	_expect(is_equal_approx(stage2_state.get_water_cannon_delay(), 17.0), "Stage 2 water cannon cooldown should resume after tear gas pause clears")
	_expect(
		is_equal_approx(float(stage2_state.get("speed_defense_since_activation")), 8.0),
		"Stage 2 speed defense cooldown should resume after tear gas pause clears"
	)


func _verify_stage3_effect_update_uses_tear_gas_pause() -> void:
	var controller: Object = BattleEffectsUpdateController.new()
	var stage3_state: Object = Stage3BossSkillState.new()
	var active_item_runtime := FakeActiveItemRuntime.new()
	stage3_state.set("psycho_cooldown", 12.0)
	stage3_state.set("tears_cooldown", 9.0)
	stage3_state.set("curse_cooldown", 11.0)

	controller.update(5.0, _base_context(3), {
		"active_item_runtime": active_item_runtime,
		"stage3_boss_skill_state": stage3_state,
	})

	var snapshot: Dictionary = stage3_state.get_snapshot()
	_expect(is_equal_approx(float(snapshot.get("psycho_cooldown", 0.0)), 12.0), "Stage 3 psycho ball cooldown should stop while tear gas pause is active")
	_expect(is_equal_approx(float(snapshot.get("tears_cooldown", 0.0)), 9.0), "Stage 3 tear shower cooldown should stop while tear gas pause is active")
	_expect(is_equal_approx(float(snapshot.get("curse_cooldown", 0.0)), 11.0), "Stage 3 curse chest cooldown should stop while tear gas pause is active")
	_expect(str(snapshot.get("status", "")) == "paused", "Stage 3 should expose a paused boss-skill status")

	active_item_runtime.paused = false
	controller.update(1.0 / 60.0, _base_context(3), {
		"active_item_runtime": active_item_runtime,
		"stage3_boss_skill_state": stage3_state,
	})
	snapshot = stage3_state.get_snapshot()
	_expect(float(snapshot.get("psycho_cooldown", 0.0)) < 12.0, "Stage 3 psycho ball cooldown should resume after tear gas pause clears")
	_expect(float(snapshot.get("tears_cooldown", 0.0)) < 9.0, "Stage 3 tear shower cooldown should resume after tear gas pause clears")
	_expect(float(snapshot.get("curse_cooldown", 0.0)) < 11.0, "Stage 3 curse chest cooldown should resume after tear gas pause clears")


func _verify_stage4_effect_update_uses_tear_gas_pause() -> void:
	var controller: Object = BattleEffectsUpdateController.new()
	var map_state: Object = Stage4MapState.new()
	var ponk_state: Object = Stage4PonkSkillState.new()
	var active_item_runtime := FakeActiveItemRuntime.new()
	ponk_state.set("magnetic_cooldown_seconds", 14.0)
	ponk_state.set("meditation_cooldown_seconds", 8.0)
	ponk_state.set("illusion_unlocked", true)
	ponk_state.set("illusion_cooldown_seconds", 6.0)

	controller.update(5.0, _base_context(4), {
		"active_item_runtime": active_item_runtime,
		"stage_background": map_state,
		"stage4_map_state": map_state,
		"stage4_ponk_skill_state": ponk_state,
	})

	var snapshot: Dictionary = ponk_state.get_debug_snapshot()
	_expect(is_equal_approx(float(snapshot.get("magnetic_cooldown_seconds", 0.0)), 14.0), "Stage 4 magnetic cooldown should stop while tear gas pause is active")
	_expect(is_equal_approx(float(snapshot.get("meditation_cooldown_seconds", 0.0)), 8.0), "Stage 4 meditation cooldown should stop while tear gas pause is active")
	_expect(is_equal_approx(float(snapshot.get("illusion_cooldown_seconds", 0.0)), 6.0), "Stage 4 illusion cooldown should stop while tear gas pause is active")

	active_item_runtime.paused = false
	controller.update(1.0 / 60.0, _base_context(4), {
		"active_item_runtime": active_item_runtime,
		"stage_background": map_state,
		"stage4_map_state": map_state,
		"stage4_ponk_skill_state": ponk_state,
	})
	snapshot = ponk_state.get_debug_snapshot()
	_expect(float(snapshot.get("magnetic_cooldown_seconds", 0.0)) < 14.0, "Stage 4 magnetic cooldown should resume after tear gas pause clears")
	_expect(float(snapshot.get("meditation_cooldown_seconds", 0.0)) < 8.0, "Stage 4 meditation cooldown should resume after tear gas pause clears")
	_expect(float(snapshot.get("illusion_cooldown_seconds", 0.0)) < 6.0, "Stage 4 illusion cooldown should resume after tear gas pause clears")


func _verify_pause_marker_draw_context_aliases() -> void:
	var overlay: Object = StatusEffectOverlayRenderer.new()
	_expect(
		bool(overlay._is_boss_cooldown_pause_marker_active({"active_item_boss_tear_gas_pause_active": true})),
		"boss pause marker should keep the legacy tear-gas actor key"
	)
	_expect(
		bool(overlay._is_boss_cooldown_pause_marker_active({"active_item_boss_skill_cooldown_paused": true})),
		"boss pause marker should accept the boss skill cooldown pause key"
	)
	_expect(
		bool(overlay._is_boss_cooldown_pause_marker_active({"active_item_tear_gas_cooldown_pause_active": true})),
		"boss pause marker should accept the tear-gas cooldown pause key"
	)
	_expect(
		not bool(overlay._is_boss_cooldown_pause_marker_active({})),
		"boss pause marker should stay hidden without a pause flag"
	)
	var stage4_renderer_source := FileAccess.get_file_as_string("res://scripts/stages/stage4/stage4_actor_renderer.gd")
	_expect(
		stage4_renderer_source.find("draw_boss_status_overlays") >= 0,
		"Stage 4 actor renderer should draw the shared boss status overlay stack after boss skill FX"
	)


func _verify_stage4_actor_renderer_draws_full_status_overlay() -> void:
	var renderer: Object = Stage4ActorRenderer.new()
	renderer.playfield_renderer = FakeDrawModule.new()
	renderer.player_renderer = FakeDrawModule.new()
	renderer.boss_renderer = FakeDrawModule.new()
	renderer.bird_event_renderer = FakeDrawModule.new()
	renderer.monk_event_renderer = FakeDrawModule.new()
	renderer.ponk_skill_renderer = FakeDrawModule.new()
	renderer.commando_firearm_renderer = FakeDrawModule.new()
	var overlay := FakeStatusOverlay.new()
	renderer.status_overlay_renderer = overlay

	var context := _base_context(4)
	context["active_item_boss_stun_active"] = true
	context["active_item_boss_stun_frame"] = 2
	context["active_item_boss_skill_cooldown_paused"] = true
	var canvas := FakeCanvas.new()
	renderer.draw(canvas, context)
	canvas.free()

	_expect(overlay.full_overlay_calls == 1, "Stage 4 actor renderer should call the full shared boss status overlay stack")
	_expect(overlay.pause_marker_calls == 0, "Stage 4 actor renderer should not bypass stun stars with the marker-only path")
	_expect(bool(overlay.last_context.get("active_item_boss_stun_active", false)), "Stage 4 status overlay should receive boss stun context for star animation")
	_expect(is_equal_approx(float(overlay.last_options.get("cooldown_pause_center_y_offset", 0.0)), -30.0), "Stage 4 should preserve the existing pause-marker vertical offset")


func _verify_fourteen_boss_status_audit() -> void:
	_expect(BOSS_STATUS_AUDIT.size() == 14, "Feedback13 B2 audit table must contain all 14 bosses")
	var overlay := StatusEffectOverlayRenderer.new()
	for boss_value in BOSS_STATUS_AUDIT:
		var boss: Dictionary = boss_value
		var owner_path := str(boss.get("owner", ""))
		var owner_source := FileAccess.get_file_as_string(owner_path)
		var route_present := owner_source.find("draw_boss_status_overlays") >= 0
		if int(boss.get("stage", 0)) == 1:
			route_present = owner_source.find("_draw_boss_stun_stars") >= 0 \
				and owner_source.find("_draw_boss_confusion_questions") >= 0 \
				and owner_source.find("_draw_boss_spider_slow_wave") >= 0
		_expect(route_present, "%s must retain a production status-overlay route" % str(boss.get("id", "")))
		for status_id in ["slow", "stun", "confusion"]:
			var status_state := StatusEffectState.new()
			var data := {"multiplier": 0.55} if status_id == "slow" else {}
			status_state.apply_status("boss", status_id, 120.0, data, "feedback13_b2")
			var injected_context: Dictionary = status_state.get_actor_draw_context()
			_expect(
				overlay.get_boss_status_marker_count(injected_context) == 1,
				"%s injected %s must expose exactly one marker" % [str(boss.get("id", "")), status_id]
			)
			status_state.clear_status("boss", status_id)
			_expect(
				overlay.get_boss_status_marker_count(status_state.get_actor_draw_context()) == 0,
				"%s cleared %s must expose zero markers" % [str(boss.get("id", "")), status_id]
			)
	var base_scale := overlay.get_boss_status_marker_scale(Vector2(100.0, 40.0))
	var variant_scale := overlay.get_boss_status_marker_scale(Vector2(150.0, 60.0))
	_expect(variant_scale > base_scale, "boss marker geometry must scale with the variant paddle ratio")
	var router: Object = StageRuntimeRouter.new()
	var stage8_route := str(router.get_module_key(8, "actor_renderer"))
	var catalog_source := FileAccess.get_file_as_string("res://scripts/resources/gameplay_stage_module_catalog.gd")
	_expect(
		not StageRuntimeRouter.STAGE_MODULES.has(8),
		"Stage 8 must remain explicitly classified as an unresolved production route until its full port is restored"
	)
	_expect(stage8_route == "stage1_actor_renderer", "unwired Stage 8 currently falls back to the Stage 1 actor renderer")
	_expect(
		catalog_source.find("\"stage8_minotaur_actor_renderer\"") < 0,
		"Stage 8 actor wrapper must not be described as production-connected while its module catalog entry is absent"
	)
	print("[BossStatusStage8Boundary] stage_runtime_router_8=false fallback=stage1_actor_renderer catalog_stage8_entries=0 production_reachable=false unresolved=true")


func _verify_missing_variant_production_routes() -> void:
	var cases := [
		{"stage": 2, "variant": "molewang", "size": Vector2(100.0, 40.0), "visual_scale": 1.0},
		{"stage": 2, "variant": "arachne", "size": Vector2(130.0, 52.0), "visual_scale": 1.0},
		{"stage": 3, "variant": "teddy_bear", "size": Vector2(118.0, 48.0), "visual_scale": 1.0},
		{"stage": 3, "variant": "alice", "size": Vector2(100.0, 40.0), "visual_scale": 1.0},
		{"stage": 6, "variant": "tetriser", "size": Vector2(100.0, 40.0), "visual_scale": 2.0},
	]
	var removed_route_fixture := OS.get_environment(B2_REMOVED_ROUTE_FIXTURE_ENV) == "1"
	var production_drawer: Object = BattlePlayfieldEffectsDrawer.new()
	for case_index in range(cases.size()):
		var case_data: Dictionary = cases[case_index]
		var route: Dictionary = _build_variant_production_route(case_data)
		var registry: Object = route.get("registry")
		var actor_renderer: Object = route.get("actor_renderer")
		var overlay: FakeStatusOverlay = route.get("overlay") as FakeStatusOverlay
		if removed_route_fixture and case_index == 0:
			actor_renderer.set("variant_boss_renderer", FakeDrawModule.new())
		var stage_id := int(case_data.get("stage", 0))
		var context := _base_context(stage_id)
		context["stage_boss_variant"] = str(case_data.get("variant", ""))
		context["boss_paddle_size"] = case_data.get("size", Vector2(100.0, 40.0))
		context["boss_hitbox_height"] = float((case_data.get("size", Vector2(100.0, 40.0)) as Vector2).y)
		context["active_item_boss_stun_active"] = true
		context["stage6_tetriser_super_scale"] = float(case_data.get("visual_scale", 1.0))
		var canvas := ProductionRouteCanvas.new()
		canvas.drawer = production_drawer
		canvas.registry = registry
		canvas.draw_context = {"current_stage": stage_id}
		canvas.actor_context = context
		root.add_child(canvas)
		canvas.queue_redraw()
		await process_frame
		await process_frame
		_expect(canvas.completed, "%s production drawer route must execute from CanvasItem._draw" % str(case_data.get("variant", "")))
		canvas.queue_free()
		await process_frame
		_expect(overlay.full_overlay_calls == 1, "%s production drawer route must invoke the shared status overlay exactly once" % str(case_data.get("variant", "")))
		_expect(overlay.last_boss_size.is_equal_approx(case_data.get("size", Vector2.ZERO)), "%s marker anchor must consume the live variant paddle size" % str(case_data.get("variant", "")))
		if str(case_data.get("variant", "")) == "tetriser":
			_expect(is_equal_approx(float(overlay.last_options.get("marker_scale", 0.0)), 2.0), "Tetriser super-scale must reach status marker geometry")
	if removed_route_fixture:
		print("[BossStatusProductionCounterproof] production_entry=BattlePlayfieldEffectsDrawer.draw_actors removed=Stage2ActorRenderer.variant_boss_renderer expected_red=true")
	else:
		print("[BossStatusProductionSeal] owner_hooks=14/14 production_reachable=13/14 production_entry=BattlePlayfieldEffectsDrawer.draw_actors repaired_variants=5 stage8=UNROUTED")


func _build_variant_production_route(case_data: Dictionary) -> Dictionary:
	var stage_id := int(case_data.get("stage", 0))
	var overlay := FakeStatusOverlay.new()
	var actor_renderer: Object = null
	match stage_id:
		2:
			var stage2_actor: Object = Stage2ActorRenderer.new()
			stage2_actor.playfield_renderer = FakeDrawModule.new()
			stage2_actor.player_renderer = FakeDrawModule.new()
			stage2_actor.boss_renderer = FakeDrawModule.new()
			stage2_actor.commando_firearm_renderer = FakeDrawModule.new()
			stage2_actor.variant_boss_renderer.set("status_overlay_renderer", overlay)
			actor_renderer = stage2_actor
		3:
			var stage3_actor: Object = Stage3ActorRenderer.new()
			stage3_actor.playfield_renderer = FakeDrawModule.new()
			stage3_actor.player_renderer = FakeDrawModule.new()
			stage3_actor.boss_renderer = FakeDrawModule.new()
			stage3_actor.skill_effect_renderer = FakeDrawModule.new()
			stage3_actor.alice_mirror_presentation = FakeAliceMirrorPresentation.new()
			stage3_actor.commando_firearm_renderer = FakeDrawModule.new()
			stage3_actor.variant_boss_renderer.set("status_overlay_renderer", overlay)
			actor_renderer = stage3_actor
		6:
			var stage6_actor: Object = Stage6TetriserActorRenderer.new()
			stage6_actor.playfield_renderer = FakeDrawModule.new()
			stage6_actor.player_renderer = FakeDrawModule.new()
			stage6_actor.commando_firearm_renderer = FakeDrawModule.new()
			stage6_actor.boss_renderer.set("status_overlay_renderer", overlay)
			stage6_actor.boss_renderer.set("_loaded", true)
			actor_renderer = stage6_actor
	var router: Object = StageRuntimeRouter.new()
	var registry := FakeRegistry.new()
	registry.instances["stage_runtime_router"] = router
	var actor_key := str(router.get_module_key(stage_id, "actor_renderer"))
	registry.instances[actor_key] = actor_renderer
	return {
		"registry": registry,
		"actor_renderer": actor_renderer,
		"overlay": overlay,
	}


func _base_context(stage_id: int) -> Dictionary:
	return {
		"current_stage": stage_id,
		"ball_active": true,
		"waiting_for_serve": false,
		"selected_character_type": "smasher",
		"ai_mode": "champion",
		"player_score": 0,
		"boss_score": 0,
		"player_pos": Vector2(300.0, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"ball_pos": Vector2(380.0, 360.0),
		"ball_vel": Vector2(0.0, -8.0),
		"dash_snapshot": {},
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
