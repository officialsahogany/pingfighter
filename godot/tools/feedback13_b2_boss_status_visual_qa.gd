extends SceneTree

const BattlePlayfieldEffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const StageRuntimeRouter := preload("res://scripts/stages/stage_runtime_router.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const Stage1ActorRenderer := preload("res://scripts/stages/stage1/stage1_actor_renderer.gd")
const Stage2ActorRenderer := preload("res://scripts/stages/stage2/stage2_actor_renderer.gd")
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Stage4ActorRenderer := preload("res://scripts/stages/stage4/stage4_actor_renderer.gd")
const Stage5HongryunActorRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_actor_renderer.gd")
const Stage6TetriserActorRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_actor_renderer.gd")
const Stage7AkamuActorRenderer := preload("res://scripts/stages/stage7/stage7_akamu_actor_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GRID_ORIGIN := Vector2(110.0, 170.0)
const CELL_SIZE := Vector2(360.0, 330.0)
const BOSS_CASES := [
	{"id": "S1-Dalji", "stage": 1, "variant": "dalji", "size": Vector2(100.0, 40.0), "status": "slow"},
	{"id": "S1-Gaksital", "stage": 1, "variant": "gaksital", "size": Vector2(110.0, 42.0), "status": "stun"},
	{"id": "S1-Podo", "stage": 1, "variant": "pododaejang", "size": Vector2(118.0, 44.0), "status": "confusion"},
	{"id": "S2-Cheongringwi", "stage": 2, "variant": "cheongringwi", "size": Vector2(110.0, 40.0), "status": "slow"},
	{"id": "S2-Molewang", "stage": 2, "variant": "molewang", "size": Vector2(100.0, 40.0), "status": "stun"},
	{"id": "S2-Arachne", "stage": 2, "variant": "arachne", "size": Vector2(130.0, 52.0), "status": "confusion"},
	{"id": "S3-Yeonmyo", "stage": 3, "variant": "yeonmyo", "size": Vector2(110.0, 40.0), "status": "slow"},
	{"id": "S3-Teddy", "stage": 3, "variant": "teddy_bear", "size": Vector2(118.0, 48.0), "status": "stun"},
	{"id": "S3-Alice", "stage": 3, "variant": "alice", "size": Vector2(100.0, 40.0), "status": "confusion"},
	{"id": "S4-Ponk", "stage": 4, "variant": "ponk", "size": Vector2(120.0, 46.0), "status": "slow"},
	{"id": "S5-Hongryun", "stage": 5, "variant": "hongryun", "size": Vector2(125.0, 48.0), "status": "stun"},
	{"id": "S6-Tetriser", "stage": 6, "variant": "tetriser", "size": Vector2(180.0, 72.0), "status": "confusion"},
	{"id": "S7-Akamu", "stage": 7, "variant": "akamu", "size": Vector2(135.0, 54.0), "status": "slow"},
	{"id": "S8-Minotaur", "stage": 8, "variant": "minotaur", "size": Vector2(150.0, 60.0), "status": "stun", "production_reachable": false},
]


class NoOpDrawModule:
	extends RefCounted

	func draw(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		pass

	func draw_underlay(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _perf_logger: Object = null) -> void:
		pass

	func draw_overlay(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _perf_logger: Object = null) -> void:
		pass

	func draw_dash_trail(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2) -> void:
		pass

	func draw_moon_fragments(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2) -> void:
		pass

	func clear_transient_canvas_items() -> void:
		pass


class NoOpAliceMirrorPresentation:
	extends RefCounted

	func draw_background(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass

	func draw_boss_glow(_canvas: CanvasItem, _context: Dictionary, _shake_offset: Vector2, _foreground: bool) -> void:
		pass

	func draw_overlay(_canvas: CanvasItem, _context: Dictionary) -> bool:
		return false

	func draw_post_playfield(_canvas: CanvasItem, _context: Dictionary) -> bool:
		return false


class CountingStatusOverlay:
	extends RefCounted

	var calls := 0
	var delegate: Object = StatusEffectOverlayRenderer.new()

	func draw_boss_status_overlays(
		canvas: CanvasItem,
		context: Dictionary,
		boss_pos: Vector2,
		boss_paddle_size: Vector2,
		boss_hitbox_height: float,
		shake_offset: Vector2,
		options: Dictionary = {}
	) -> void:
		calls += 1
		delegate.draw_boss_status_overlays(
			canvas,
			context,
			boss_pos,
			boss_paddle_size,
			boss_hitbox_height,
			shake_offset,
			options
		)


class CaptureRegistry:
	extends RefCounted

	var instances: Dictionary = {}
	var status_overlays: Array[CountingStatusOverlay] = []

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		if value is Object:
			return value as Object
		return null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)

	func make_status_overlay() -> Object:
		var overlay := CountingStatusOverlay.new()
		status_overlays.append(overlay)
		return overlay

	func reset_status_overlay_calls() -> void:
		for overlay in status_overlays:
			overlay.calls = 0

	func get_status_overlay_call_count() -> int:
		var total := 0
		for overlay in status_overlays:
			total += overlay.calls
		return total


class CaptureCanvas:
	extends Node2D

	var static_hud_lod := false
	var status_enabled := true
	var production_drawer: Object = null
	var registry: Object = null
	var shared_overlay_calls := 0

	func _draw() -> void:
		registry.reset_status_overlay_calls()
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.018, 0.025, 0.043), true)
		for row in range(3):
			for col in range(5):
				var rect := Rect2(
					GRID_ORIGIN + Vector2(col, row) * CELL_SIZE - Vector2(55.0, 115.0),
					CELL_SIZE - Vector2(22.0, 22.0)
				)
				draw_rect(rect, Color(0.035, 0.052, 0.082, 0.92), true)
				draw_rect(rect, Color(0.18, 0.28, 0.42, 0.7), false, 2.0)
		for index in range(BOSS_CASES.size()):
			var spec: Dictionary = BOSS_CASES[index]
			var col := index % 5
			var row := int(index / 5)
			var cell_anchor := GRID_ORIGIN + Vector2(float(col), float(row)) * CELL_SIZE
			var boss_size: Vector2 = spec.get("size", Vector2(100.0, 40.0))
			var boss_pos := cell_anchor + Vector2(110.0 - boss_size.x * 0.5, 100.0)
			if bool(spec.get("production_reachable", true)):
				draw_rect(Rect2(boss_pos, boss_size), Color(0.28, 0.28, 0.30, 0.88), true)
				var stage_id := int(spec.get("stage", 0))
				production_drawer.draw_actors(
					self,
					registry,
					{"current_stage": stage_id},
					_build_actor_context(spec, boss_pos, boss_size)
				)
			else:
				_draw_deferred_stage8(boss_pos, boss_size)
			var font := ThemeDB.fallback_font
			if font != null:
				var label_color := Color(0.95, 0.52, 0.46) if not bool(spec.get("production_reachable", true)) else Color(0.78, 0.86, 0.97)
				draw_string(
					font,
					cell_anchor + Vector2(32.0, 205.0),
					str(spec.get("id", "")),
					HORIZONTAL_ALIGNMENT_CENTER,
					156.0,
					20,
					label_color
				)
		shared_overlay_calls = registry.get_status_overlay_call_count()

	func _build_actor_context(spec: Dictionary, boss_pos: Vector2, boss_size: Vector2) -> Dictionary:
		var context := {
			"current_stage": int(spec.get("stage", 0)),
			"stage_boss_variant": str(spec.get("variant", "")),
			"stage1_boss_variant": str(spec.get("variant", "")),
			"shake_offset": Vector2.ZERO,
			"width": float(VIEW_SIZE.x),
			"height": float(VIEW_SIZE.y),
			"boss_pos": boss_pos,
			"boss_draw_pos": boss_pos,
			"boss_paddle_size": boss_size,
			"boss_hitbox_height": boss_size.y,
			"boss_health": 100.0,
			"boss_max_health": 100.0,
			"boss_color": Color(0.36, 0.52, 0.76),
			"boss_color_light": Color(0.62, 0.78, 0.96),
			"selected_character_type": "smasher",
			"pillar_hud_static_lod": static_hud_lod,
			"stage8_pillar_hud_static_lod": static_hud_lod,
			"stage6_tetriser_super_scale": 2.0 if int(spec.get("stage", 0)) == 6 else 1.0,
		}
		if not status_enabled:
			return context
		match str(spec.get("status", "")):
			"slow":
				context["active_item_boss_spider_slow_active"] = true
				context["active_item_boss_spider_slow_ratio"] = 0.55
			"stun":
				context["active_item_boss_stun_active"] = true
			"confusion":
				context["active_item_boss_confusion_active"] = true
		return context

	func _draw_deferred_stage8(boss_pos: Vector2, boss_size: Vector2) -> void:
		var rect := Rect2(boss_pos, boss_size)
		draw_rect(rect, Color(0.16, 0.17, 0.20, 0.96), true)
		draw_rect(rect, Color(0.82, 0.28, 0.24, 0.94), false, 3.0)
		draw_line(rect.position, rect.end, Color(0.92, 0.32, 0.27, 0.92), 4.0)
		draw_line(
			Vector2(rect.end.x, rect.position.y),
			Vector2(rect.position.x, rect.end.y),
			Color(0.92, 0.32, 0.27, 0.92),
			4.0
		)
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(
				font,
				boss_pos + Vector2(-5.0, -18.0),
				"UNROUTED",
				HORIZONTAL_ALIGNMENT_CENTER,
				boss_size.x + 10.0,
				16,
				Color(1.0, 0.48, 0.40)
			)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback13 B2 visual QA requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback13 B2 visual QA requires Vulkan")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path("res://.godot/codex_artifacts/feedback13_b2_boss_status")
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--output-dir="):
			output_dir = str(argument).substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create B2 capture directory: %s" % output_dir)
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var production_drawer: Object = BattlePlayfieldEffectsDrawer.new()
	var registry: Object = _build_capture_registry()
	var original_max_fps := Engine.max_fps
	var static_baseline: Dictionary = await _capture(viewport, production_drawer, registry, true, 60, false)
	var static_active: Dictionary = await _capture(viewport, production_drawer, registry, true, 60, true)
	var high_baseline: Dictionary = await _capture(viewport, production_drawer, registry, false, 144, false)
	var high_active: Dictionary = await _capture(viewport, production_drawer, registry, false, 144, true)
	Engine.max_fps = original_max_fps
	var static_image: Image = static_active.get("image", null) as Image
	var high_refresh_image: Image = high_active.get("image", null) as Image
	if static_image == null or high_refresh_image == null:
		quit(1)
		return
	var static_path := output_dir.path_join("feedback13_b2_13_live_bosses_1_stage8_deferred_static_hud_lod_2020x1246.png")
	var high_path := output_dir.path_join("feedback13_b2_13_live_bosses_1_stage8_deferred_high_refresh_lod_2020x1246.png")
	if static_image.save_png(static_path) != OK or high_refresh_image.save_png(high_path) != OK:
		push_error("failed to save B2 status captures")
		quit(1)
		return
	var static_delta: Dictionary = _count_marker_delta_cells(
		static_image,
		static_baseline.get("image", null) as Image
	)
	var high_delta: Dictionary = _count_marker_delta_cells(
		high_refresh_image,
		high_baseline.get("image", null) as Image
	)
	var static_cells := int(static_delta.get("cells", 0))
	var high_cells := int(high_delta.get("cells", 0))
	if static_cells != 13 or high_cells != 13:
		push_error("all 13 production-connected boss cells must change against status-off baselines under both LOD modes: %d/%d" % [static_cells, high_cells])
		quit(1)
		return
	var overlay_call_counts := [
		int(static_baseline.get("shared_overlay_calls", 0)),
		int(static_active.get("shared_overlay_calls", 0)),
		int(high_baseline.get("shared_overlay_calls", 0)),
		int(high_active.get("shared_overlay_calls", 0)),
	]
	if overlay_call_counts != [10, 10, 10, 10]:
		push_error("shared status owners must be entered for all 10 Stage 2-7 boss cases on every production capture: %s" % str(overlay_call_counts))
		quit(1)
		return
	print("feedback13_b2_boss_status_visual_qa: production_delta_cells=13/13 shared_overlay_calls=10/10 stage8_unrouted=1 production_entry=BattlePlayfieldEffectsDrawer.draw_actors static_hud_lod=forced high_refresh_lod=forced")
	print("feedback13_b2_boss_status_visual_qa: static_delta_pixels=%s high_refresh_delta_pixels=%s" % [str(static_delta.get("pixels", [])), str(high_delta.get("pixels", []))])
	print("feedback13_b2_boss_status_visual_qa: captures=2")
	print("feedback13_b2_boss_status_visual_qa: output_dir=%s" % output_dir)
	print("feedback13_b2_boss_status_visual_qa: ok")
	quit(0)


func _capture(
	viewport: SubViewport,
	production_drawer: Object,
	registry: Object,
	static_hud_lod: bool,
	max_fps: int,
	status_enabled: bool
) -> Dictionary:
	Engine.max_fps = max_fps
	var canvas := CaptureCanvas.new()
	canvas.static_hud_lod = static_hud_lod
	canvas.status_enabled = status_enabled
	canvas.production_drawer = production_drawer
	canvas.registry = registry
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var shared_overlay_calls := canvas.shared_overlay_calls
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return {
		"image": image,
		"shared_overlay_calls": shared_overlay_calls,
	}


func _count_marker_delta_cells(active_image: Image, baseline_image: Image) -> Dictionary:
	var cells := 0
	var changed_pixels: Array[int] = []
	if active_image == null or baseline_image == null:
		return {"cells": 0, "pixels": changed_pixels}
	for index in range(BOSS_CASES.size()):
		if not bool(BOSS_CASES[index].get("production_reachable", true)):
			continue
		var col := index % 5
		var row := int(index / 5)
		var origin := GRID_ORIGIN + Vector2(float(col), float(row)) * CELL_SIZE
		var changed := 0
		for y in range(int(origin.y - 30.0), int(origin.y + 110.0)):
			for x in range(int(origin.x + 10.0), int(origin.x + 210.0)):
				var active := active_image.get_pixel(x, y)
				var baseline := baseline_image.get_pixel(x, y)
				var red_delta := absf(active.r - baseline.r)
				var green_delta := absf(active.g - baseline.g)
				var blue_delta := absf(active.b - baseline.b)
				if maxf(red_delta, maxf(green_delta, blue_delta)) >= 0.08 \
					and red_delta + green_delta + blue_delta >= 0.16:
					changed += 1
		changed_pixels.append(changed)
		if changed >= 20:
			cells += 1
	return {"cells": cells, "pixels": changed_pixels}


func _build_capture_registry() -> Object:
	var registry := CaptureRegistry.new()
	var router: Object = StageRuntimeRouter.new()
	registry.instances["stage_runtime_router"] = router

	var stage1_actor: Object = Stage1ActorRenderer.new()
	stage1_actor.playfield_renderer = NoOpDrawModule.new()
	stage1_actor.player_renderer = NoOpDrawModule.new()
	stage1_actor.commando_firearm_renderer = NoOpDrawModule.new()
	registry.instances[str(router.get_module_key(1, "actor_renderer"))] = stage1_actor

	var stage2_actor: Object = Stage2ActorRenderer.new()
	stage2_actor.playfield_renderer = NoOpDrawModule.new()
	stage2_actor.player_renderer = NoOpDrawModule.new()
	stage2_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage2_actor.boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	stage2_actor.variant_boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	registry.instances[str(router.get_module_key(2, "actor_renderer"))] = stage2_actor

	var stage3_actor: Object = Stage3ActorRenderer.new()
	stage3_actor.playfield_renderer = NoOpDrawModule.new()
	stage3_actor.player_renderer = NoOpDrawModule.new()
	stage3_actor.skill_effect_renderer = NoOpDrawModule.new()
	stage3_actor.alice_mirror_presentation = NoOpAliceMirrorPresentation.new()
	stage3_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage3_actor.boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	stage3_actor.variant_boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	stage3_actor.boss_renderer.set("_assets_prewarmed", true)
	stage3_actor.boss_renderer.set("_textures", {
		"walk": null,
		"attack": null,
		"dash": null,
		"turn": null,
		"victory": null,
		"defeat": null,
	})
	stage3_actor.boss_renderer.set("_frame_sources", {
		"walk": [],
		"attack": [],
		"dash": [],
		"turn": [],
		"victory": [],
		"defeat": [],
	})
	registry.instances[str(router.get_module_key(3, "actor_renderer"))] = stage3_actor

	var stage4_actor: Object = Stage4ActorRenderer.new()
	stage4_actor.playfield_renderer = NoOpDrawModule.new()
	stage4_actor.player_renderer = NoOpDrawModule.new()
	stage4_actor.boss_renderer = NoOpDrawModule.new()
	stage4_actor.bird_event_renderer = NoOpDrawModule.new()
	stage4_actor.monk_event_renderer = NoOpDrawModule.new()
	stage4_actor.ponk_skill_renderer = NoOpDrawModule.new()
	stage4_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage4_actor.status_overlay_renderer = registry.make_status_overlay()
	registry.instances[str(router.get_module_key(4, "actor_renderer"))] = stage4_actor

	var stage5_actor: Object = Stage5HongryunActorRenderer.new()
	stage5_actor.playfield_renderer = NoOpDrawModule.new()
	stage5_actor.player_renderer = NoOpDrawModule.new()
	stage5_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage5_actor.boss_renderer.set("textures_loaded", true)
	stage5_actor.boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	registry.instances[str(router.get_module_key(5, "actor_renderer"))] = stage5_actor

	var stage6_actor: Object = Stage6TetriserActorRenderer.new()
	stage6_actor.playfield_renderer = NoOpDrawModule.new()
	stage6_actor.player_renderer = NoOpDrawModule.new()
	stage6_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage6_actor.boss_renderer.set("_loaded", true)
	stage6_actor.boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	registry.instances[str(router.get_module_key(6, "actor_renderer"))] = stage6_actor

	var stage7_actor: Object = Stage7AkamuActorRenderer.new()
	stage7_actor.playfield_renderer = NoOpDrawModule.new()
	stage7_actor.player_renderer = NoOpDrawModule.new()
	stage7_actor.commando_firearm_renderer = NoOpDrawModule.new()
	stage7_actor.boss_renderer.set("status_overlay_renderer", registry.make_status_overlay())
	registry.instances[str(router.get_module_key(7, "actor_renderer"))] = stage7_actor
	return registry
