extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RightPillarPortraitRenderer := preload("res://scripts/hud/right_pillar_portrait_renderer.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Stage1PillarUiRenderer := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")

const VIEW_SIZE := Vector2(2020.0, 1246.0)
const SIX_OWNED_LEVELS := {
	"adversity_armor": 1,
	"common_bulk_up": 2,
	"common_swiftness": 3,
	"heavenly_cape": 1,
	"poseidon_trident": 1,
	"sacred_laurel": 1,
}

var _failures: Array[String] = []


class FakePerkState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}

	func _init(levels: Dictionary) -> void:
		runtime_skill_levels = levels.duplicate(true)

	func get_perk_fusion_display_projection() -> Dictionary:
		return {}


class RecordingIconRenderer:
	extends RefCounted

	var draw_ids: Array[String] = []
	var draw_rects: Array[Rect2] = []

	func reset() -> void:
		draw_ids.clear()
		draw_rects.clear()

	func draw_icon(
		canvas: CanvasItem,
		perk_id: String,
		rect: Rect2,
		_alpha: float = 1.0,
		_static_only: bool = true
	) -> bool:
		draw_ids.append(perk_id)
		draw_rects.append(rect)
		canvas.draw_rect(rect, Color(0.32, 0.72, 1.0, 0.88))
		return true


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class ProductionDrawHarness:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null
	var icon_recorder: RecordingIconRenderer = null

	func _draw() -> void:
		icon_recorder.reset()
		drawer.draw(self, registry, {"view_size": VIEW_SIZE})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var normal_receipt: Dictionary = await _draw_through_production(90)
	_verify_vertical_double_size_layout(normal_receipt)

	var capped_receipt: Dictionary = await _draw_through_production(48)
	_expect(BattleRenderQuality.is_fps_cap_lod_active(), "48 FPS fixture must force capped-frame static HUD LOD")
	_expect((capped_receipt.get("rects", []) as Array).size() == 6, "static HUD LOD must retain all six owned Mugong slots")

	var high_refresh_receipt: Dictionary = await _draw_through_production(144)
	_expect(BattleRenderQuality.is_high_refresh_lod_active(), "144 FPS fixture must force high-refresh LOD")
	_expect((high_refresh_receipt.get("rects", []) as Array).size() == 6, "high-refresh LOD must retain all six owned Mugong slots")
	Engine.max_fps = old_max_fps

	if _failures.is_empty():
		print("feedback16_t2_perk_hud_layout_smoke: ok")
		ProjectResourceLoader.clear_caches()
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	ProjectResourceLoader.clear_caches()
	quit(1)


func _draw_through_production(max_fps: int) -> Dictionary:
	Engine.max_fps = max_fps
	var icon_recorder := RecordingIconRenderer.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"battle_view_layout": BattleViewLayout.new(),
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_icon_renderer": icon_recorder,
		"runtime_perk_state": FakePerkState.new(SIX_OWNED_LEVELS),
	}
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := ProductionDrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	canvas.icon_recorder = icon_recorder
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var result := {
		"ids": icon_recorder.draw_ids.duplicate(),
		"rects": icon_recorder.draw_rects.duplicate(),
	}
	viewport.queue_free()
	await process_frame
	return result


func _verify_vertical_double_size_layout(receipt: Dictionary) -> void:
	var ids: Array = receipt.get("ids", []) as Array
	var icon_rects: Array = receipt.get("rects", []) as Array
	_expect(ids.size() == 6 and icon_rects.size() == 6, "UI-004 production drawer must render exactly six owned Mugong slots")
	_expect(ids.has("heavenly_cape"), "six-slot fixture must include 천문개결")
	if icon_rects.size() != 6:
		return

	var game_layout: Dictionary = BattleViewLayout.new().build_game_layout(VIEW_SIZE, 760.0, 750.0)
	var game_offset: Vector2 = game_layout.get("game_offset", Vector2.ZERO)
	var game_size: Vector2 = game_layout.get("game_size", Vector2.ZERO)
	var render_scale := float(game_layout.get("render_scale", 1.0))
	var expected_icon_size := RuntimePerkHudStripRenderer.LEGACY_ICON_SIZE_BASE * 2.0 * render_scale
	var expected_gap := RuntimePerkHudStripRenderer.GAP_BASE * render_scale
	var playfield_rect := Rect2(game_offset, game_size)
	var viewport_rect := Rect2(Vector2.ZERO, VIEW_SIZE)
	var strip_renderer := RuntimePerkHudStripRenderer.new()
	var strip_layout: Dictionary = strip_renderer.get_strip_layout(6, game_offset, game_size)
	var cell_rects: Array[Rect2] = []
	for index in range(6):
		cell_rects.append(strip_renderer.get_strip_entry_rect(strip_layout, index))
	for index in range(cell_rects.size()):
		var rect: Rect2 = cell_rects[index]
		var icon_rect: Rect2 = icon_rects[index]
		_expect(
			is_equal_approx(rect.size.x, expected_icon_size) and is_equal_approx(rect.size.y, expected_icon_size),
			"slot %d must be exactly 2x the legacy 26px icon at render scale" % index
		)
		_expect(
			icon_rect.is_equal_approx(rect.grow(-2.0 * render_scale)),
			"production icon draw %d must consume the matching 2x slot rect" % index
		)
		_expect(viewport_rect.encloses(rect), "slot %d must stay inside the viewport" % index)
		_expect(rect.position.x >= 0.0 and rect.end.x <= game_offset.x, "slot %d must stay inside the left letterbox" % index)
		_expect(not rect.intersects(playfield_rect), "slot %d must stay outside the live 760x750 playfield" % index)
		if index > 0:
			var previous: Rect2 = cell_rects[index - 1]
			_expect(is_equal_approx(rect.position.x, previous.position.x), "all owned Mugong slots must share one vertical column")
			_expect(
				is_equal_approx(rect.position.y - previous.position.y, expected_icon_size + expected_gap),
				"owned Mugong slot rows must use one icon-plus-gap stride"
			)

	_verify_sibling_clearance(cell_rects, game_offset, game_size)


func _verify_sibling_clearance(rects: Array, game_offset: Vector2, game_size: Vector2) -> void:
	var ui_layout_helper := Stage1PillarUiLayout.new()
	var ui_layout: Dictionary = ui_layout_helper.build_layout(game_offset, game_size, {"height": 750.0})
	var skill_context: Dictionary = ui_layout_helper.build_skill_orb_context({
		"selected_character_type": "smasher",
		"skill_config_snapshot": {
			"max_slots": 6,
			"equipped_skills": [],
			"skill_costs": {},
			"skill_colors": {},
			"cooldown_seconds": {},
		},
	}, null)
	var left_center: Vector2 = ui_layout.get("left_center", Vector2.ZERO)
	var right_center: Vector2 = ui_layout.get("right_center", Vector2.ZERO)
	var boss_right_top_center: Vector2 = ui_layout.get("boss_right_top_center", Vector2.ZERO)
	var orb_radius := float(ui_layout.get("orb_radius", 0.0))
	var scale_factor := float(ui_layout.get("scale_factor", 1.0))
	var six_chosik_cluster: Rect2 = SmasherSkillOrbRenderer.new().get_cluster_bounds(
		left_center,
		orb_radius,
		scale_factor,
		skill_context
	)
	var right_gauge_rect := Rect2(right_center - Vector2.ONE * orb_radius, Vector2.ONE * orb_radius * 2.0)
	var boss_gauge_rect := Rect2(boss_right_top_center - Vector2.ONE * orb_radius, Vector2.ONE * orb_radius * 2.0)
	var portrait_layout: Dictionary = RightPillarPortraitRenderer.new().compute_boxes(ui_layout)
	var sibling_rects: Array[Rect2] = [six_chosik_cluster, right_gauge_rect, boss_gauge_rect]
	if bool(portrait_layout.get("ok", false)):
		sibling_rects.append(portrait_layout.get("boss_rect", Rect2()))
		sibling_rects.append(portrait_layout.get("player_rect", Rect2()))
	var currency_layout: Dictionary = Stage1PillarUiRenderer.new().build_currency_hud_layout(game_offset, game_size, {
		"gold_hud_amount": 123456,
		"tower_muhon_hud_amount": 123,
		"tower_muhon_hud_visible": true,
	})
	sibling_rects.append(currency_layout.get("gold_rect", Rect2()))
	sibling_rects.append(currency_layout.get("muhon_rect", Rect2()))
	print(
		"feedback16_t2_perk_hud_layout_smoke: receipt slots=%d first=%s last=%s gold=%s muhon=%s six_chosik=%s"
		% [
			rects.size(),
			str(rects[0]) if not rects.is_empty() else "empty",
			str(rects[-1]) if not rects.is_empty() else "empty",
			str(currency_layout.get("gold_rect", Rect2())),
			str(currency_layout.get("muhon_rect", Rect2())),
			str(six_chosik_cluster),
		]
	)

	for index in range(rects.size()):
		var slot_rect: Rect2 = rects[index]
		for sibling_rect in sibling_rects:
			if sibling_rect.size == Vector2.ZERO:
				continue
			_expect(
				not slot_rect.intersects(sibling_rect),
				"slot %d must not overlap portrait, gauge, six-Chosik, or currency sibling geometry" % index
			)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("feedback16_t2_perk_hud_layout_smoke FAIL: " + message)
