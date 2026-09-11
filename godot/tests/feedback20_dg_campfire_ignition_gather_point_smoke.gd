extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const OffsetCampfireRenderer := preload(
	"res://tests/fixtures/feedback20_dg_offset_campfire_renderer.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)
const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const FIRE_CENTER := Vector2(380.0, 318.0)
const GATHER_LAST_SAMPLE_SEC := 0.7166666667
const BLOOM_FIRST_FRAME_DELTA_SEC := 1.0 / 60.0
const MAX_ANCHOR_DISTANCE_PX := 2.0
const OFFSET_COPY_ENV := "FEEDBACK20_DG_USE_OFFSET_RENDERER_COPY"

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _probe: CampfireDrawProbe = null


class CampfireDrawProbe:
	extends Node2D

	var renderer: Object = null
	var model: Dictionary = {}
	var presentation: Dictionary = {}
	var render_context: Dictionary = {}

	func _draw() -> void:
		if renderer == null:
			return
		renderer.call(
			"_draw_campfire_presentation",
			self,
			model,
			presentation,
			render_context
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var bundle: Dictionary = catalog.prewarm_all()
	_expect(
		bool(bundle.get("ready", false)),
		"Feedback20 DG production campfire bitmap bundle must prewarm"
	)
	if not bool(bundle.get("ready", false)):
		_finish()
		return

	var use_offset_copy := (
		OS.get_environment(OFFSET_COPY_ENV).strip_edges() == "1"
	)
	var renderer: Object = TowerAscentFlowRenderer.new()
	if OS.get_environment("FEEDBACK24_B_REVERSE") == "B2":
		var copy := GDScript.new()
		copy.source_code = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd").replace(
			"CAMPFIRE_WISP_GATHER_HEIGHT_RATIO := 0.42", "CAMPFIRE_WISP_GATHER_HEIGHT_RATIO := 0.0")
		assert(copy.reload() == OK)
		renderer = copy.new()
	if use_offset_copy:
		renderer = OffsetCampfireRenderer.new()
	await _build_surface(renderer, bundle)

	var state := TowerCampfirePresentationState.new()
	state.configure(true)
	_expect(state.ignite(), "Feedback20 DG must traverse the production ignition path")
	state.advance(0.5)
	state.advance(GATHER_LAST_SAMPLE_SEC - 0.5)
	var gather: Dictionary = state.build_visual_model([])
	_expect(
		str(gather.get("ignition_stage", "")) == "gather",
		"Feedback20 DG last gather sample must remain in gather"
	)
	var gather_receipt := await _render_receipt(gather)

	state.advance(BLOOM_FIRST_FRAME_DELTA_SEC)
	var bloom: Dictionary = state.build_visual_model([])
	_expect(
		str(bloom.get("ignition_stage", "")) == "bloom",
		"Feedback20 DG next 60 Hz sample must enter bloom"
	)
	var bloom_receipt := await _render_receipt(bloom)

	var gather_target: Vector2 = gather_receipt.get(
		"wisp_gather_target",
		Vector2.INF
	)
	var bloom_anchor: Vector2 = bloom_receipt.get("flame_anchor", Vector2.INF)
	var flame_rect: Rect2 = bloom_receipt.get("flame_draw_rect", Rect2())
	var gather_flame_rect: Rect2 = gather_receipt.get("flame_draw_rect", Rect2())
	var expected_target := bloom_anchor - Vector2(0.0, gather_flame_rect.size.y * 0.42)
	var target_distance := gather_target.distance_to(expected_target)
	_expect(
		target_distance <= 0.01,
		"Feedback24 B2 gather target must be 42 percent of flame height above the anchor; distance=%.3fpx"
		% target_distance
	)
	_expect(
		flame_rect.has_area()
		and Vector2(
			flame_rect.get_center().x,
			flame_rect.end.y
		).distance_to(bloom_anchor) <= 0.01,
		"Feedback20 DG receipt anchor must be the bloom flame bottom-center"
	)

	var wisp_positions_value: Variant = gather_receipt.get("wisp_positions", [])
	var wisp_positions: Array = (
		wisp_positions_value as Array
		if wisp_positions_value is Array
		else []
	)
	_expect(
		wisp_positions.size() == 3,
		"Feedback20 DG gather end must draw exactly three wisps"
	)
	var max_wisp_distance := 0.0
	for position_value: Variant in wisp_positions:
		if not (position_value is Vector2):
			_expect(false, "Feedback20 DG wisp receipt positions must be Vector2")
			continue
		var distance := (position_value as Vector2).distance_to(expected_target)
		max_wisp_distance = maxf(max_wisp_distance, distance)
		_expect(
			distance <= MAX_ANCHOR_DISTANCE_PX,
			"Feedback20 DG gather-end wisp must be <=2px from bloom anchor; distance=%.3fpx"
			% distance
		)

	var legacy_center_distance := FIRE_CENTER.distance_to(bloom_anchor)
	if _failures.is_empty():
		print(
			"feedback20_dg_campfire_ignition_gather_point_seal: "
			+ "wisps=3 max_distance=%.3fpx limit=2.000px target_distance=%.3fpx"
			% [max_wisp_distance, target_distance]
		)
		print(
			"feedback20_dg_campfire_ignition_gather_point_diagnosis: "
			+ "legacy_endpoint=(%.3f,%.3f) bloom_anchor=(%.3f,%.3f) delta=%.3fpx"
			% [
				FIRE_CENTER.x,
				FIRE_CENTER.y,
				bloom_anchor.x,
				bloom_anchor.y,
				legacy_center_distance,
			]
		)
		print("feedback20_dg_campfire_ignition_gather_point_smoke: ok")
	await _dispose_surface()
	_finish()


func _build_surface(renderer: Object, bundle: Dictionary) -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_probe = CampfireDrawProbe.new()
	_probe.renderer = renderer
	_probe.model = {
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"title": "모닥불",
		"actions": [],
	}
	_probe.render_context = {
		"node_modal_static_hud_lod": false,
		"campfire_presentation_assets": bundle,
	}
	_viewport.add_child(_probe)
	await process_frame
	await process_frame


func _render_receipt(presentation: Dictionary) -> Dictionary:
	_probe.presentation = presentation
	_probe.queue_redraw()
	await process_frame
	await process_frame
	var value: Variant = _probe.renderer.call(
		"get_last_campfire_art_draw_receipt"
	)
	return value as Dictionary if value is Dictionary else {}


func _dispose_surface() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
		await process_frame
	_viewport = null
	_probe = null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)
