extends SceneTree

const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const PillarDashOrbBodyRenderer := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const PillarDashOrbRenderer := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload(
	"res://scripts/hud/stage1_pillar_status_orb_context_builder.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

const ATLAS_PATH := "res://assets/sprites/orbs/dash_orb_hud_state_atlas_painterly_imagegen_v3.png"
const LEGACY_FRAME_PATH := "res://assets/sprites/orbs/dash_token_frame_imagegen_v3.png"
const EXPECTED_REGIONS := [
	Rect2i(0, 0, 512, 512),
	Rect2i(512, 0, 512, 512),
	Rect2i(1024, 0, 512, 512),
	Rect2i(0, 512, 512, 512),
	Rect2i(512, 512, 512, 512),
	Rect2i(1024, 512, 512, 512),
]

var _failures: Array[String] = []
var _atlas_texture: Texture2D = null


class FakeBackgroundCache:
	extends RefCounted

	var draw_calls := 0

	func draw_radial_background(
		_canvas: CanvasItem,
		_center: Vector2,
		_radius: float,
		_outer_color: Color,
		_inner_color: Color
	) -> void:
		draw_calls += 1


class FakePillarDrawer:
	extends RefCounted

	var fallback_frame_calls := 0

	func draw_pillar_orb_frame(
		_canvas: CanvasItem,
		_center: Vector2,
		_radius: float,
		_frame_width: float,
		_metal_dark: Color,
		_metal_mid: Color,
		_metal_light: Color,
		_gem_core: Color,
		_gem_highlight: Color
	) -> void:
		fallback_frame_calls += 1


class FallbackProbeCanvas:
	extends Node2D

	var body: Object
	var pillar_drawer: Object
	var fallback_context: Dictionary
	var atlas_drawn := true
	var completed := false

	func _draw() -> void:
		atlas_drawn = body.draw(
			self,
			pillar_drawer,
			Vector2(100.0, 100.0),
			55.0,
			10.0,
			0.0,
			0,
			1,
			0.0,
			1.0,
			null,
			fallback_context,
			55.0
		)
		completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_asset_contract()
	_verify_measured_window_and_visual_diameter()
	_verify_resource_and_prewarm_route()
	_verify_six_state_mapping()
	_verify_atlas_owns_blocked_state_without_duplicate_tint()
	await _verify_procedural_fallback_is_reachable()
	_verify_radius_and_anchor_contract()
	if _failures.is_empty():
		print("backlog_ei2_dash_orb_state_atlas_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_asset_contract() -> void:
	_expect(FileAccess.file_exists(ATLAS_PATH), "EI-2 runtime atlas should exist")
	var image := Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	_expect(image != null and not image.is_empty(), "EI-2 runtime atlas should decode")
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == Vector2i(1536, 1024), "reference atlas should be exactly 1536x1024")
	_expect(PillarDashOrbBodyRenderer.STATE_ATLAS_COLUMNS == 3, "EI-2 atlas should declare 3 columns")
	_expect(PillarDashOrbBodyRenderer.STATE_ATLAS_ROWS == 2, "EI-2 atlas should declare 2 rows")
	_expect(PillarDashOrbBodyRenderer.STATE_ATLAS_FRAMES == 6, "EI-2 atlas should declare 6 frames")
	_expect(
		PillarDashOrbBodyRenderer.STATE_ATLAS_CELL_SIZE == Vector2i(512, 512),
		"reference atlas should declare 512px cells"
	)
	_expect(_corner_alpha_max(image) <= 0.01, "EI-2 atlas should keep transparent outer corners")
	for region in EXPECTED_REGIONS:
		var cell := image.get_region(region)
		_expect(cell.get_used_rect().has_area(), "EI-2 cell %s should contain visible pixels" % [region])
		_expect(_corner_alpha_max(cell) <= 0.01, "EI-2 cell %s should keep transparent corners" % [region])
	_atlas_texture = ImageTexture.create_from_image(image)


func _verify_resource_and_prewarm_route() -> void:
	_expect(
		BattleCoreTexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH == ATLAS_PATH,
		"battle core texture paths should own the EI-2 runtime path"
	)
	var matching_specs := 0
	for spec_value: Variant in BattleResources.new()._get_core_texture_specs():
		if not (spec_value is Dictionary):
			continue
		var spec: Dictionary = spec_value
		if str(spec.get("path", "")) != ATLAS_PATH:
			continue
		matching_specs += 1
		_expect(
			(spec.get("keys", []) as Array).has("dash_orb_state_atlas_texture"),
			"EI-2 core texture spec should publish the runtime context key"
		)
		_expect(bool(spec.get("prefer_imported", false)), "EI-2 core texture spec should prefer the imported texture")
	_expect(matching_specs == 1, "EI-2 atlas should appear exactly once in the core texture prewarm list")
	var status_renderer := PillarStatusOrbRenderer.new()
	status_renderer.prewarm_caches([55.0])
	_expect(
		status_renderer._dash_orb_state_atlas_texture is Texture2D,
		"status-orb prewarm should load the EI-2 atlas before the first visible battle frame"
	)


func _verify_six_state_mapping() -> void:
	if _atlas_texture == null:
		return
	var body := PillarDashOrbBodyRenderer.new()
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var shared := {"dash_orb_state_atlas_texture": _atlas_texture}
	var player_ready: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), null)
	var player_exhausted: Dictionary = builder.build_dash_orb_context(shared.merged({
		"dash_snapshot": {"tokens": 0, "max_tokens": 1},
	}), null)
	var player_blocked: Dictionary = builder.build_dash_orb_context(shared.merged({
		"player_dash_blocked": true,
		"dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), null)
	var boss_ready: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}), null)
	var boss_exhausted: Dictionary = builder.build_boss_dash_orb_context(shared.merged({
		"boss_dash_snapshot": {"tokens": 0, "max_tokens": 1},
	}), null)
	var boss_blocked: Dictionary = boss_ready.duplicate(true)
	boss_blocked["dash_blocked"] = true
	var contexts := [
		player_ready,
		player_exhausted,
		player_blocked,
		boss_ready,
		boss_exhausted,
		boss_blocked,
	]
	for index in range(contexts.size()):
		var context: Dictionary = contexts[index]
		var selection: Dictionary = body.get_state_atlas_selection(
			int(context.get("tokens", 0)),
			int(context.get("max_tokens", 1)),
			context
		)
		_expect(bool(selection.get("uses_atlas", false)), "EI-2 state %d should select the approved atlas" % index)
		_expect(
			selection.get("source_rect", Rect2i()) == EXPECTED_REGIONS[index],
			"EI-2 state %d mapped to %s instead of %s" % [
				index,
				selection.get("source_rect", Rect2i()),
				EXPECTED_REGIONS[index],
			]
		)


func _verify_atlas_owns_blocked_state_without_duplicate_tint() -> void:
	if _atlas_texture == null:
		return
	var renderer := PillarDashOrbRenderer.new()
	var blocked_context := {
		"state_atlas_texture": _atlas_texture,
		"state_atlas_row": PillarDashOrbBodyRenderer.STATE_ATLAS_PLAYER_ROW,
		"tokens": 1,
		"max_tokens": 1,
		"dash_blocked": true,
	}
	_expect(
		is_zero_approx(renderer.get_dash_block_tint_alpha(blocked_context)),
		"approved blocked atlas cell should suppress the legacy 0.64 tint"
	)
	_expect(
		not renderer.should_draw_token_layers(blocked_context, true),
		"blocked atlas X should not be covered by the live liquid token body"
	)
	_expect(
		not renderer.should_draw_legacy_frame(_atlas_texture, true),
		"approved EI-2 body should not mix the legacy frame over the atlas"
	)
	_expect(
		is_equal_approx(
			renderer.get_orb_content_radius(55.0, null, true),
			55.0 * PillarDashOrbBodyRenderer.STATE_ATLAS_INNER_WINDOW_RATIO
		),
		"EI-2 atlas content must stay inside the measured inner window"
	)
	# FB23-E1: the token window is no longer content_radius * TOKEN_INNER_RADIUS_RATIO,
	# so this leg reads the live production accessor the draw path uses. Recomputing
	# the old expression here would have stayed green through the change (GRT-031).
	var token_radius := renderer.get_orb_token_window_radius(55.0, null, true)
	var ring_inner_draw_radius := (
		55.0
		* PillarDashOrbBodyRenderer.STATE_ATLAS_RING_INNER_SOURCE_RADIUS_PX
		/ (float(PillarDashOrbBodyRenderer.STATE_ATLAS_CELL_SIZE.x) * 0.5)
		* PillarDashOrbBodyRenderer.STATE_ATLAS_DRAW_DIAMETER_RATIO
	)
	_expect(
		token_radius <= ring_inner_draw_radius,
		"EI-2 liquid and divider radius must not cross the measured ring inner edge (got %.4f, ring %.4f)" % [
			token_radius,
			ring_inner_draw_radius,
		]
	)
	# The FB23-E1 fill must also actually be wider than the old double inset,
	# otherwise the "fills the socket" landing is a no-op that still passes the
	# containment leg above.
	var legacy_token_radius := (
		renderer.get_orb_content_radius(55.0, null, true)
		* PillarDashOrbRenderer.TOKEN_INNER_RADIUS_RATIO
	)
	_expect(
		token_radius > legacy_token_radius + 4.0,
		"FB23-E1 token window should reclaim the double-inset gap (got %.4f, legacy %.4f)" % [
			token_radius,
			legacy_token_radius,
		]
	)


func _verify_procedural_fallback_is_reachable() -> void:
	var body := PillarDashOrbBodyRenderer.new()
	var background_cache := FakeBackgroundCache.new()
	var pillar_drawer := FakePillarDrawer.new()
	body.background_cache = background_cache
	var fallback_context := {
		"pillar_hud_static_lod": true,
		"state_atlas_texture": null,
		"dash_blocked": true,
		"tokens": 0,
		"max_tokens": 1,
	}
	var canvas := FallbackProbeCanvas.new()
	canvas.body = body
	canvas.pillar_drawer = pillar_drawer
	canvas.fallback_context = fallback_context
	get_root().add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.completed, "missing texture fixture should traverse the live CanvasItem draw callback")
	_expect(not canvas.atlas_drawn, "missing texture fixture should reject the EI-2 atlas path")
	_expect(pillar_drawer.fallback_frame_calls == 1, "missing texture fixture should invoke the procedural frame")
	_expect(background_cache.draw_calls == 1, "missing texture fixture should invoke the procedural background")
	var renderer := PillarDashOrbRenderer.new()
	_expect(
		renderer.get_dash_block_tint_alpha(fallback_context) >= 0.60,
		"missing texture fixture should retain the reachable legacy blocked tint"
	)
	_expect(
		renderer.should_draw_token_layers(fallback_context, false),
		"missing texture fixture should retain the live token layers"
	)
	_expect(
		renderer.should_draw_legacy_frame(_atlas_texture, false),
		"missing state-atlas fixture should retain an available legacy frame"
	)
	canvas.queue_free()
	await process_frame


func _verify_radius_and_anchor_contract() -> void:
	_expect(PillarDashOrbBodyRenderer.ORB_RADIUS_BASE == 55.0, "body renderer ORB_RADIUS_BASE should stay 55")
	_expect(Stage1PillarUiLayout.PILLAR_ORB_RADIUS_BASE == 55.0, "pillar layout ORB_RADIUS_BASE should stay 55")
	var layout: Dictionary = Stage1PillarUiLayout.new().build_layout(
		Vector2(580.0, 165.0),
		Vector2(760.0, 750.0),
		{"height": 750.0}
	)
	var column_x := 580.0 + 760.0 + Stage1PillarUiLayout.PILLAR_UI_SIDE_MARGIN + Stage1PillarUiLayout.PILLAR_ORB_RADIUS_BASE
	_expect(layout.get("right_center", Vector2.ZERO) == Vector2(column_x, 835.0), "player dash-orb anchor must follow the shared pillar layout")
	_expect(layout.get("boss_right_top_center", Vector2.ZERO) == Vector2(column_x, 235.0), "boss dash-orb anchor must follow the shared pillar layout")
	_expect(is_equal_approx(float(layout.get("orb_radius", 0.0)), 55.0), "live dash-orb radius should stay 55px")


func _verify_measured_window_and_visual_diameter() -> void:
	_expect(
		is_equal_approx(PillarDashOrbBodyRenderer.STATE_ATLAS_RING_INNER_SOURCE_RADIUS_PX, 129.0),
		"reference measured clear-face radius should stay 129px"
	)
	_expect(
		is_equal_approx(PillarDashOrbBodyRenderer.STATE_ATLAS_INNER_WINDOW_SOURCE_RADIUS_PX, 124.0),
		"reference guarded source-window radius should stay 124px"
	)
	_expect(
		is_equal_approx(PillarDashOrbBodyRenderer.STATE_ATLAS_DRAW_DIAMETER_BASE, 186.0),
		"EI-2 atlas draw diameter should retain the measured v3-frame match"
	)
	_expect(
		PillarDashOrbBodyRenderer.STATE_ATLAS_INNER_WINDOW_RATIO < 1.0,
		"EI-2 inner-window ratio must be smaller than the full layout radius"
	)
	# Reference atlas liquid stays inside the coloured rim of all live cells.
	_expect(
		is_equal_approx(PillarDashOrbBodyRenderer.STATE_ATLAS_LIQUID_WINDOW_SOURCE_RADIUS_PX, 127.0),
		"reference liquid window should stay 127px source"
	)
	_expect(
		(
			PillarDashOrbBodyRenderer.STATE_ATLAS_LIQUID_WINDOW_SOURCE_RADIUS_PX
			< PillarDashOrbBodyRenderer.STATE_ATLAS_RING_INNER_SOURCE_RADIUS_PX
		),
		"FB23-E1 liquid window must stay inside the measured ring inner radius"
	)
	_expect(
		(
			PillarDashOrbBodyRenderer.STATE_ATLAS_LIQUID_WINDOW_RATIO
			> PillarDashOrbBodyRenderer.STATE_ATLAS_INNER_WINDOW_RATIO
		),
		"FB23-E1 liquid window should be wider than the glass-guarded content window"
	)
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	var legacy_frame := Image.load_from_file(ProjectSettings.globalize_path(LEGACY_FRAME_PATH))
	_expect(atlas != null and not atlas.is_empty(), "EI-2 atlas must decode for measured geometry")
	_expect(legacy_frame != null and not legacy_frame.is_empty(), "legacy v3 frame must decode for diameter comparison")
	if atlas == null or atlas.is_empty() or legacy_frame == null or legacy_frame.is_empty():
		return
	# Compare both source silhouettes at the same alpha threshold; otherwise
	# near-transparent legacy padding is counted only on one side.
	var legacy_bbox := _visible_bounds(legacy_frame).size
	var legacy_visible_diameter := (
		(float(legacy_bbox.x) + float(legacy_bbox.y)) * 0.5
		* 196.0
		/ 240.0
	)
	var atlas_draw_diameter := PillarDashOrbBodyRenderer.new().get_state_atlas_draw_diameter(55.0)
	for index in range(EXPECTED_REGIONS.size()):
		var cell := atlas.get_region(EXPECTED_REGIONS[index])
		var bbox := _visible_bounds(cell).size
		var visible_diameter := (
			(float(bbox.x) + float(bbox.y)) * 0.5
			* atlas_draw_diameter
			/ float(PillarDashOrbBodyRenderer.STATE_ATLAS_CELL_SIZE.x)
		)
		_expect(
			absf(visible_diameter - legacy_visible_diameter) <= 2.0,
			"EI-2 cell %d visible diameter %.2f must match legacy %.2f within 2px" % [
				index,
				visible_diameter,
				legacy_visible_diameter,
			]
		)


func _visible_bounds(image: Image) -> Rect2i:
	var bounds := Rect2i()
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a > 16.0 / 255.0:
				var pixel := Rect2i(x, y, 1, 1)
				bounds = bounds.merge(pixel) if bounds.has_area() else pixel
	return bounds


func _corner_alpha_max(image: Image) -> float:
	if image == null or image.is_empty():
		return 1.0
	var max_alpha := 0.0
	for point in [
		Vector2i(0, 0),
		Vector2i(image.get_width() - 1, 0),
		Vector2i(0, image.get_height() - 1),
		Vector2i(image.get_width() - 1, image.get_height() - 1),
	]:
		max_alpha = maxf(max_alpha, image.get_pixelv(point).a)
	return max_alpha


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
