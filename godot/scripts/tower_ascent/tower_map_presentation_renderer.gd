extends RefCounted

# Owns fullscreen/legacy map painting, floor-title chrome and draw receipts. Shares prepared model, geometry, iconography and cloud owners without a facade back-reference.

const MapRenderModel := preload("res://scripts/tower_ascent/tower_map_render_model.gd")

var _model: MapRenderModel

const MapRouteGeometry := preload("res://scripts/tower_ascent/tower_map_route_geometry.gd")

var _routes: MapRouteGeometry

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")

var _buttons: NodeButtons

const TowerAscentMapIconography := preload("res://scripts/tower_ascent/tower_ascent_map_iconography.gd")

var _map_iconography: TowerAscentMapIconography

const TowerAscentMapCloudLayer := preload("res://scripts/tower_ascent/tower_ascent_map_cloud_layer.gd")

var _map_cloud_layer: TowerAscentMapCloudLayer
const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const FloorEmberBadge := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd")
# 피드백25 B: 다음 층 명패 배지 모델·스크린 앵커 영수증(플로우 렌더러가 forwarding 프로퍼티로 노출).
var last_floor_ember_badge_anchor := {"floor": 0, "center": Vector2.ZERO, "plaque_rect": Rect2()}
var _floor_ember_badge_model: Dictionary = {}

const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")

const TowerAscentEmberMapHudRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd"
)

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)

const TowerAscentFloorRevealPresentation := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_reveal_presentation.gd"
)

const TowerAscentFloorTitleCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd"
)

const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)

const PLAYFIELD_SIZE := Vector2(760.0, 750.0)

const MAP_RECT = MapRenderModel.MAP_RECT

const MAP_SCROLL_PLAQUE_SIZE = MapRenderModel.MAP_SCROLL_PLAQUE_SIZE

const MAP_NODE_RADIUS := 6.0

const ACTIVE_NODE_RADIUS := 13.0

const INK := Color("30271f")

const INK_SOFT := Color("665343")
# 피드백28 C1~C5(2026-09-18): 층 팻말 글자는 "N층"(한글)이고, 나무색 팻말 위에서는 한지색(PAPER) + 먹 그림자로 읽힌다.
const FLOOR_LABEL_FORMAT := "%d층"
const PLAQUE_TEXT := PAPER
const PLAQUE_TEXT_SHADOW := Color("30271f", 0.85)

const PAPER := Color("f1dfb8")

const PAPER_DEEP := Color("d7bd88")

const CINNABAR := Color("9e352d")

const CINNABAR_DARK := Color("63241f")

const GOLD := Color("bd8c35")

const SEALED := Color("5e5145")

const MAP_SCROLL_EDGE_INK_SCREEN_PX := 6.0

const MAP_SCROLL_EDGE_GAP_RATIO := 0.08

var _floor_title_chrome := FloorTitleChrome.new()

var _map_icon_bitmap_draw_count_by_kind: Dictionary = {}

var _map_icon_fallback_draw_count_by_kind: Dictionary = {}

var _floor_reveal_presentation := TowerAscentFloorRevealPresentation.new()


func _init(model: MapRenderModel, routes: MapRouteGeometry, buttons: NodeButtons, map_iconography: TowerAscentMapIconography, map_cloud_layer: TowerAscentMapCloudLayer) -> void:
	_model = model
	_routes = routes
	_buttons = buttons
	_map_iconography = map_iconography
	_map_cloud_layer = map_cloud_layer


func build_map_icon_presentation(node: Dictionary) -> Dictionary:
	var node_kind := str(node.get("kind", ""))
	var fallback_label := str(node.get("label", ""))
	var boss_id := ""
	if not (node_kind in TowerAscentMapIconography.COMBAT_NODE_KINDS):
		fallback_label = TowerAscentMapOverlayLocalization.node_kind_label(
			node_kind,
			bool(node.get("enraged", false))
		)
	else:
		boss_id = _map_iconography.resolve_boss_id_for_node(node)
	return _map_iconography.resolve_presentation(
		node_kind,
		boss_id,
		fallback_label
	)


func _draw_fullscreen_map_model(
	canvas: CanvasItem,
	flow: Object,
	model: Dictionary,
	walker_model: Dictionary = {}
) -> void:
	var part_start := MetaPerf.begin()
	_floor_ember_badge_model = model
	last_floor_ember_badge_anchor.floor = 0
	var viewport_rect: Rect2 = model.get("viewport_rect", Rect2())
	var panel_rect: Rect2 = model.get("panel_rect", Rect2())
	var content_rect: Rect2 = model.get("content_rect", Rect2())
	var camera_view_rect: Rect2 = model.get("camera_view_rect", viewport_rect)
	var world_rect: Rect2 = model.get("world_rect", content_rect)
	var camera_model: Dictionary = model.get("camera", {})
	var realm_kind := str(model.get("realm_kind", "human_realm"))
	var immortal_realm := realm_kind == "immortal_realm"
	var subcover_active := bool(model.get("subcover_active", false))
	var surround_color: Color = model.get(
		"surround_color",
		_model.surround_color_for_realm(realm_kind)
	)
	canvas.draw_rect(viewport_rect, surround_color, true)
	if not subcover_active:
		canvas.draw_rect(panel_rect, Color("dce3da") if immortal_realm else PAPER, true)
		canvas.draw_rect(panel_rect, CINNABAR_DARK, false, 5.0)
		canvas.draw_rect(panel_rect.grow(-10.0), GOLD, false, 1.5)
	var scroll_background_value: Variant = model.get("scroll_background", {})
	var scroll_background: Dictionary = (
		scroll_background_value as Dictionary
		if scroll_background_value is Dictionary
		else {}
	)
	var scroll_background_ready := bool(scroll_background.get("ready", false))
	if scroll_background_ready:
		_draw_scroll_background_model(canvas, scroll_background, camera_view_rect, camera_model)
		if subcover_active:
			_draw_subcover_scroll_edge_treatment(
				canvas,
				camera_view_rect,
				model.get("camera_world_rect", Rect2()),
				camera_model
			)
	else:
		if immortal_realm:
			_draw_immortal_realm_backdrop(canvas, camera_view_rect)
		_draw_fullscreen_castle(
			canvas,
			camera_view_rect,
			world_rect,
			model.get("floor_bands", []),
			realm_kind,
			camera_model
		)
	MetaPerf.finish("background", part_start)
	part_start = MetaPerf.begin()
	for edge_variant in model.get("edges", []):
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		var brush_asset_key := _routes.resolve_route_brush_asset_key(
			edge,
			model.get("route_history", []),
			model.get("active_candidate_ids", []),
			str(model.get("current_node_id", ""))
		)
		if not _routes.should_draw_route_edge_in_view(
			edge,
			brush_asset_key,
			camera_view_rect,
			camera_model
		):
			continue
		var brush_texture := _cached_map_scroll_texture(
			model.get("map_scroll_assets", {}),
			brush_asset_key
		)
		if brush_texture != null:
			_draw_route_brush_strip(
				canvas,
				_routes._route_brush_quads_for_asset(edge, brush_asset_key),
				brush_texture,
				camera_view_rect,
				camera_model
			)
		else:
			_draw_fullscreen_procedural_dotted_edge(
				canvas,
				edge,
				camera_view_rect,
				camera_model,
				float(model.get("art_size", 0.0))
			)
	MetaPerf.finish("routes", part_start)
	part_start = MetaPerf.begin()
	if scroll_background_ready:
		_draw_fullscreen_floor_guides(
			canvas,
			camera_view_rect,
			model.get("floor_bands", []),
			camera_model,
			model.get("map_scroll_assets", {}),
			float(model.get("map_scale", 1.0))
		)
	MetaPerf.finish("floor_guides", part_start)
	part_start = MetaPerf.begin()
	var active_candidate_ids: Array = model.get("active_candidate_ids", [])
	var current_node_id := str(model.get("current_node_id", ""))
	var selected_target_id := str(model.get("selected_target_id", ""))
	var pointer_selected_node_id := str(model.get("pointer_selected_node_id", ""))
	for node_variant in model.get("nodes", []):
		if (
			node_variant is Dictionary
			and not bool((node_variant as Dictionary).get("overview_hidden", false))
		):
			_draw_fullscreen_map_node(
				canvas,
				node_variant as Dictionary,
				active_candidate_ids,
				current_node_id,
				selected_target_id,
				pointer_selected_node_id,
				camera_view_rect,
				camera_model
			)
	_draw_fullscreen_transition_marker(
		canvas,
		model.get("transition_marker", {}),
		walker_model,
		float(model.get("art_size", 24.0)),
		camera_model
	)
	# Clouds own spatial disclosure inside the camera. The locked-phase hint is a
	# single status badge in fixed screen chrome and is drawn later, so the two
	# roles never stack text or outlines over an obscured floor.
	MetaPerf.finish("nodes_marker", part_start)
	part_start = MetaPerf.begin()
	_map_cloud_layer.draw(
		canvas,
		model.get("cloud_layer", {}),
		camera_model,
		model.get("floor_reveal_visual", {})
	)
	MetaPerf.finish("map_clouds", part_start)
	var title_visual: Dictionary = model.get("floor_reveal_visual", {})
	if not bool(title_visual.get("active", false)):
		# 피드백2 9항 보강: 걷힘이 없는 최초 1층 진입은 런 시작 인트로
		# 모델이 타이틀을 공급한다(구름은 걷힘 모델만 소비).
		title_visual = model.get("run_intro_title_visual", {})
	# 불씨 상단 표시 + 전투 노드 배지는 층 제목 크롬 **앞**(아래 겹)에서 낸다.
	# 배치 1 미착지 트리에서는 통째로 draw 0 이다.
	TowerAscentEmberMapHudRenderer.draw(canvas, model, flow, TowerAscentTuning)
	_draw_floor_reveal_title(
		canvas,
		camera_view_rect,
		title_visual
	)
	var font := ThemeDB.fallback_font
	var chrome_ink := PAPER if subcover_active else INK
	var chrome_ink_soft := PAPER_DEEP if subcover_active else INK_SOFT
	canvas.draw_string(
		font,
		panel_rect.position + Vector2(34.0, 48.0),
		"%s · %s" % [
			TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_TITLE),
			TowerAscentMapOverlayLocalization.realm_label(realm_kind),
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		panel_rect.size.x * 0.48,
		30,
		chrome_ink
	)
	canvas.draw_string(
		font,
		panel_rect.position + Vector2(34.0, 72.0),
		flow.get_header_subtitle(),
		HORIZONTAL_ALIGNMENT_LEFT,
		panel_rect.size.x * 0.58,
		14,
		chrome_ink_soft
	)
	_draw_locked_phase_hints(canvas, panel_rect, model.get("locked_phase_hints", []))
	var transition_marker_value: Variant = model.get("transition_marker", {})
	if (
		transition_marker_value is Dictionary
		and bool((transition_marker_value as Dictionary).get("phase_entry", false))
	):
		var banner_rect := Rect2(
			panel_rect.get_center() - Vector2(150.0, 27.0),
			Vector2(300.0, 54.0)
		)
		canvas.draw_rect(banner_rect, Color(0.08, 0.12, 0.14, 0.92), true)
		canvas.draw_rect(banner_rect, GOLD, false, 2.0)
		canvas.draw_string(
			font,
			banner_rect.position + Vector2(0.0, 35.0),
			TowerAscentMapOverlayLocalization.text(
				TowerAscentMapOverlayLocalization.KEY_ENTER_IMMORTAL
			),
			HORIZONTAL_ALIGNMENT_CENTER,
			banner_rect.size.x,
			22,
			PAPER
		)
	_draw_fullscreen_map_footer(canvas, panel_rect, font, chrome_ink_soft)


func _draw_fullscreen_map_footer(
	canvas: Object,
	panel_rect: Rect2,
	font: Font,
	text_color: Color
) -> void:
	canvas.draw_string(
		font,
		Vector2(panel_rect.end.x - 230.0, panel_rect.position.y + 48.0),
		TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_CLOSE_HINT),
		HORIZONTAL_ALIGNMENT_RIGHT,
		196.0,
		14,
		text_color
	)


func _draw_subcover_scroll_edge_treatment(
	canvas: CanvasItem,
	view_rect: Rect2,
	map_world_rect: Rect2,
	camera_model: Dictionary
) -> void:
	var projected_rect := _camera_world_rect_to_screen(camera_model, map_world_rect)
	if projected_rect.size.x <= 0.0 or projected_rect.size.y <= 0.0:
		return
	var visible_rect := projected_rect.intersection(view_rect)
	if visible_rect.size.x <= 0.0 or visible_rect.size.y <= 0.0:
		return
	var edge_ink := Color(INK, 0.68)
	var horizontal_gap := projected_rect.size.x * MAP_SCROLL_EDGE_GAP_RATIO
	var vertical_gap := projected_rect.size.y * MAP_SCROLL_EDGE_GAP_RATIO
	var horizontal_length := maxf(
		0.0,
		projected_rect.size.x - horizontal_gap * 2.0
	)
	var vertical_length := maxf(
		0.0,
		projected_rect.size.y - vertical_gap * 2.0
	)
	# Four disconnected filled washes darken the scroll's own edge without
	# introducing the repository-forbidden closed or dotted perimeter silhouette.
	canvas.draw_rect(Rect2(
		Vector2(projected_rect.position.x + horizontal_gap, projected_rect.position.y),
		Vector2(horizontal_length, MAP_SCROLL_EDGE_INK_SCREEN_PX)
	).intersection(view_rect), edge_ink, true)
	canvas.draw_rect(Rect2(
		Vector2(
			projected_rect.position.x + horizontal_gap,
			projected_rect.end.y - MAP_SCROLL_EDGE_INK_SCREEN_PX
		),
		Vector2(horizontal_length, MAP_SCROLL_EDGE_INK_SCREEN_PX)
	).intersection(view_rect), edge_ink, true)
	canvas.draw_rect(Rect2(
		Vector2(projected_rect.position.x, projected_rect.position.y + vertical_gap),
		Vector2(MAP_SCROLL_EDGE_INK_SCREEN_PX, vertical_length)
	).intersection(view_rect), edge_ink, true)
	canvas.draw_rect(Rect2(
		Vector2(
			projected_rect.end.x - MAP_SCROLL_EDGE_INK_SCREEN_PX,
			projected_rect.position.y + vertical_gap
		),
		Vector2(MAP_SCROLL_EDGE_INK_SCREEN_PX, vertical_length)
	).intersection(view_rect), edge_ink, true)


func _draw_fullscreen_castle(
	canvas: CanvasItem,
	content_rect: Rect2,
	world_rect: Rect2,
	floor_bands_value: Variant,
	realm_kind: String = "human_realm",
	camera_model: Dictionary = {}
) -> void:
	var tower_rect := Rect2(
		content_rect.get_center().x - content_rect.size.x * 0.27,
		content_rect.position.y - 6.0,
		content_rect.size.x * 0.54,
		content_rect.size.y + 12.0
	)
	var immortal_realm := realm_kind == "immortal_realm"
	canvas.draw_rect(
		tower_rect,
		Color(0.45, 0.5, 0.48, 0.28) if immortal_realm else Color(PAPER_DEEP, 0.28),
		true
	)
	canvas.draw_rect(tower_rect, Color(GOLD, 0.5), false, 2.0)
	var roof_y := _camera_world_to_screen(
		camera_model,
		Vector2(world_rect.get_center().x, world_rect.position.y - 9.0)
	).y
	if roof_y >= content_rect.position.y - 38.0 and roof_y <= content_rect.end.y + 12.0:
		canvas.draw_colored_polygon(
			PackedVector2Array([
				Vector2(tower_rect.position.x - 24.0, roof_y),
				Vector2(tower_rect.get_center().x, roof_y - 30.0),
				Vector2(tower_rect.end.x + 24.0, roof_y),
				Vector2(tower_rect.end.x, roof_y + 10.0),
				Vector2(tower_rect.position.x, roof_y + 10.0),
			]),
			CINNABAR_DARK
		)
	var floor_bands: Array = floor_bands_value if floor_bands_value is Array else []
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		var band_rect: Rect2 = band.get("rect", Rect2())
		var projected_y := _camera_world_to_screen(
			camera_model,
			Vector2(band_rect.get_center().x, float(band.get("y", band_rect.get_center().y)))
		).y
		var projected_rect := _camera_world_rect_to_screen(
			camera_model,
			band_rect
		).intersection(content_rect)
		if projected_rect.size.x <= 0.0 or projected_rect.size.y <= 0.0:
			continue
		canvas.draw_rect(projected_rect, Color(PAPER_DEEP, 0.31), true)
		canvas.draw_line(
			Vector2(projected_rect.position.x, projected_y),
			Vector2(projected_rect.end.x, projected_y),
			Color(GOLD, 0.5),
			1.0
		)
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(content_rect.position.x - 58.0, projected_y + 4.0),
			FLOOR_LABEL_FORMAT % int(band.get("floor", 0)),
			HORIZONTAL_ALIGNMENT_RIGHT,
			44.0,
			11,
			INK_SOFT
		)


func _draw_fullscreen_floor_guides(
	canvas: CanvasItem,
	content_rect: Rect2,
	floor_bands_value: Variant,
	camera_model: Dictionary,
	resolution_by_key_value: Variant,
	map_scale: float = 1.0
) -> void:
	var floor_bands: Array = floor_bands_value if floor_bands_value is Array else []
	var plaque_texture := _cached_map_scroll_texture(
		resolution_by_key_value,
		TowerMapScrollAssetCatalog.FLOOR_GATE_PLAQUE
	)
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		var band_rect: Rect2 = band.get("rect", Rect2())
		var projected_y := _camera_world_to_screen(
			camera_model,
			Vector2(band_rect.get_center().x, float(band.get("y", band_rect.get_center().y)))
		).y
		if projected_y < content_rect.position.y or projected_y > content_rect.end.y:
			continue
		if plaque_texture != null:
			var plaque_world_rect := build_floor_plaque_target_rect(
				Vector2(
					band_rect.get_center().x,
					float(band.get("y", band_rect.get_center().y))
				),
				map_scale
			)
			var plaque_rect := _camera_world_rect_to_screen(camera_model, plaque_world_rect)
			_draw_floor_plaque(
				canvas,
				plaque_texture,
				plaque_rect,
				content_rect,
				int(band.get("floor", 0)), true
			)
		else:
			canvas.draw_line(
				Vector2(content_rect.position.x, projected_y),
				Vector2(content_rect.end.x, projected_y),
				Color(GOLD, 0.28),
				1.0
			)
			canvas.draw_string(
				ThemeDB.fallback_font,
				Vector2(content_rect.position.x + 8.0, projected_y + 4.0),
				FLOOR_LABEL_FORMAT % int(band.get("floor", 0)),
				HORIZONTAL_ALIGNMENT_LEFT,
				44.0,
				11,
				INK_SOFT
			)


func _draw_immortal_realm_backdrop(canvas: CanvasItem, content_rect: Rect2) -> void:
	var cloud_color := Color(0.86, 0.9, 0.87, 0.78)
	for cloud_spec in [
		[0.12, 0.2, 0.13],
		[0.82, 0.34, 0.16],
		[0.2, 0.74, 0.18],
		[0.76, 0.88, 0.12],
	]:
		var center := content_rect.position + Vector2(
			content_rect.size.x * float(cloud_spec[0]),
			content_rect.size.y * float(cloud_spec[1])
		)
		var radius := content_rect.size.x * float(cloud_spec[2])
		canvas.draw_circle(center, radius, cloud_color)
		canvas.draw_circle(center + Vector2(radius * 0.65, radius * 0.08), radius * 0.72, cloud_color)
	var cliff_color := Color(0.25, 0.29, 0.28, 0.5)
	canvas.draw_colored_polygon(PackedVector2Array([
		content_rect.position + Vector2(0.0, content_rect.size.y * 0.42),
		content_rect.position + Vector2(content_rect.size.x * 0.22, content_rect.size.y * 0.24),
		content_rect.position + Vector2(content_rect.size.x * 0.3, content_rect.size.y),
		content_rect.position + Vector2(0.0, content_rect.size.y),
	]), cliff_color)
	canvas.draw_colored_polygon(PackedVector2Array([
		content_rect.position + Vector2(content_rect.size.x, content_rect.size.y * 0.52),
		content_rect.position + Vector2(content_rect.size.x * 0.78, content_rect.size.y * 0.3),
		content_rect.position + Vector2(content_rect.size.x * 0.7, content_rect.size.y),
		content_rect.end,
	]), cliff_color)


func _draw_locked_phase_hints(
	canvas: CanvasItem,
	panel_rect: Rect2,
	hints_value: Variant
) -> void:
	var hints: Array = hints_value if hints_value is Array else []
	for hint_variant in hints:
		if not (hint_variant is Dictionary) or not bool((hint_variant as Dictionary).get("locked", false)):
			continue
		var hint_text := TowerAscentMapOverlayLocalization.text(
			TowerAscentMapOverlayLocalization.KEY_REALM_IMMORTAL_LOCKED
		)
		var hint_width := minf(panel_rect.size.x - 68.0, maxf(
			244.0, _buttons._node_modal_text_size(ThemeDB.fallback_font, hint_text, 13).x + 24.0
		))
		var hint_rect := Rect2(
			panel_rect.end.x - 34.0 - hint_width,
			panel_rect.position.y + 78.0,
			hint_width,
			34.0
		)
		canvas.draw_rect(hint_rect, Color(SEALED, 0.78), true)
		canvas.draw_rect(hint_rect, GOLD, false, 1.0)
		canvas.draw_string(
			ThemeDB.fallback_font,
			hint_rect.position + Vector2(0.0, 23.0),
			hint_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			hint_rect.size.x,
			13,
			PAPER
		)


func _draw_floor_reveal_title(
	canvas: CanvasItem,
	view_rect: Rect2,
	reveal_visual: Dictionary
) -> void:
	# 피드백23-E2: 배치 D 크롬(명판 / 인장 / 구름 / 글자) 앞뒤로 모션을 건다.
	#   backdrop(먹 번짐 · 금박 원호 · 십자 광선) -> D 크롬 -> overlay(구름 드리프트 · 스윕)
	# 앵커는 D 의 batch_e_anchors 를 그대로 쓴다 — 명판 폭이 로케일별 최장 제목에서
	# 나오므로 여기서 다시 계산하면 7개 로케일에서 갈라진다.
	var anchors: Dictionary = _build_floor_reveal_motion_anchors(view_rect, reveal_visual)
	var reduced_lod := (
		BattleRenderQuality.is_fps_cap_lod_active()
		or BattleRenderQuality.is_high_refresh_lod_active()
	)
	var progress := clampf(float(reveal_visual.get("progress", 0.0)), 0.0, 1.0)
	var part_start := MetaPerf.begin()
	if not anchors.is_empty():
		_floor_reveal_presentation.draw_backdrop(canvas, anchors, progress, reduced_lod)
	MetaPerf.finish("floor_title.e_backdrop", part_start)
	part_start = MetaPerf.begin()
	_floor_title_chrome.draw(canvas, view_rect, reveal_visual)
	MetaPerf.finish("floor_title.d_chrome", part_start)
	part_start = MetaPerf.begin()
	if not anchors.is_empty():
		_floor_reveal_presentation.draw_overlay(canvas, anchors, progress, reduced_lod)
	MetaPerf.finish("floor_title.e_overlay", part_start)


func _build_floor_reveal_motion_anchors(
	view_rect: Rect2,
	reveal_visual: Dictionary
) -> Dictionary:
	if not bool(reveal_visual.get("active", false)):
		return {}
	var floor_number := int(reveal_visual.get("target_floor", 0))
	if TowerAscentFloorTitleCatalog.floor_title(floor_number).is_empty():
		return {}
	if TowerAscentFloorTitleCatalog.title_alpha(
		float(reveal_visual.get("progress", 0.0))
	) <= 0.001:
		return {}
	return TowerAscentFloorRevealPresentation.anchors_from_chrome_layout(
		_floor_title_chrome.build_layout(view_rect, floor_number)
	)


func get_floor_title_chrome_receipt() -> Dictionary:
	return _floor_title_chrome.last_receipt.duplicate(true)


func _draw_fullscreen_transition_marker(
	canvas: CanvasItem,
	marker_value: Variant,
	walker_model: Dictionary = {},
	art_size: float = 24.0,
	camera_model: Dictionary = {}
) -> void:
	if not (marker_value is Dictionary) or (marker_value as Dictionary).is_empty():
		return
	var marker := marker_value as Dictionary
	var progress := clampf(float(marker.get("progress", 0.0)), 0.0, 1.0)
	var from_position := _vector2(marker.get("from_position", Vector2.ZERO))
	var to_position := _vector2(marker.get("to_position", Vector2.ZERO))
	var position := _camera_world_to_screen(
		camera_model,
		_vector2(marker.get("world_position", from_position.lerp(to_position, progress)))
	)
	var camera_zoom_multiplier := _camera_render_zoom(camera_model)
	var marker_scale := clampf(float(marker.get("scale", 1.0)), 0.0, 1.0)
	var marker_alpha := clampf(float(marker.get("alpha", 1.0)), 0.0, 1.0)
	if marker_alpha <= 0.001 or marker_scale <= 0.001:
		return
	if _draw_fullscreen_walker(
		canvas,
		walker_model,
		position,
		bool(marker.get("facing_right", to_position.x >= from_position.x)),
		progress,
		art_size * camera_zoom_multiplier,
		marker_scale,
		marker_alpha
	):
		return
	canvas.draw_circle(
		position,
		(13.0 + 2.0 * sin(progress * PI)) * marker_scale,
		Color(CINNABAR, marker_alpha)
	)
	canvas.draw_circle(
		position,
		19.0 * marker_scale,
		Color(GOLD, marker_alpha),
		false,
		3.0 * marker_scale
	)


func _draw_fullscreen_walker(
	canvas: CanvasItem,
	walker_model: Dictionary,
	position: Vector2,
	facing_right: bool,
	travel_progress: float,
	art_size: float,
	marker_scale: float,
	marker_alpha: float
) -> bool:
	var preferred_key := "right_texture" if facing_right else "left_texture"
	var fallback_key := "left_texture" if facing_right else "right_texture"
	var texture_value: Variant = walker_model.get(preferred_key, null)
	var mirror_x := false
	if not (texture_value is Texture2D):
		texture_value = walker_model.get(fallback_key, null)
		mirror_x = texture_value is Texture2D
	if not (texture_value is Texture2D):
		return false
	var texture := texture_value as Texture2D
	var grid_cols := maxi(1, int(walker_model.get("grid_cols", 4)))
	var grid_rows := maxi(1, int(walker_model.get("grid_rows", 2)))
	var frame_count := clampi(int(walker_model.get("frame_count", 8)), 1, grid_cols * grid_rows)
	var frame_index := int(floor(travel_progress * float(frame_count) * 3.0)) % frame_count
	var frame_col := frame_index % grid_cols
	var frame_row := frame_index / grid_cols
	var uv_min := Vector2(float(frame_col) / float(grid_cols), float(frame_row) / float(grid_rows))
	var uv_max := Vector2(float(frame_col + 1) / float(grid_cols), float(frame_row + 1) / float(grid_rows))
	if mirror_x:
		var swap_x := uv_min.x
		uv_min.x = uv_max.x
		uv_max.x = swap_x
	var draw_size := Vector2.ONE * maxf(28.0, art_size * 1.9) * marker_scale
	var half := draw_size * 0.5
	var points := PackedVector2Array([
		position + Vector2(-half.x, -half.y),
		position + Vector2(half.x, -half.y),
		position + Vector2(half.x, half.y),
		position + Vector2(-half.x, half.y),
	])
	var uvs := PackedVector2Array([
		Vector2(uv_min.x, uv_min.y),
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_max.x, uv_max.y),
		Vector2(uv_min.x, uv_max.y),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([Color(1.0, 1.0, 1.0, marker_alpha)]),
		uvs,
		texture
	)
	return true


func _draw_fullscreen_map_node(
	canvas: CanvasItem,
	node: Dictionary,
	active_candidate_ids: Array,
	current_node_id: String,
	selected_target_id: String,
	pointer_selected_node_id: String,
	content_rect: Rect2,
	camera_model: Dictionary = {}
) -> void:
	var node_id := str(node.get("id", ""))
	var world_art_rect: Rect2 = node.get("world_art_rect", Rect2())
	var art_rect := _camera_world_rect_to_screen(camera_model, world_art_rect)
	var screen_position := _camera_world_to_screen(
		camera_model,
		_vector2(node.get("world_position", world_art_rect.get_center()))
	)
	if not content_rect.grow(-3.0).encloses(art_rect.grow(3.0)):
		return
	var current := node_id == current_node_id
	var active := active_candidate_ids.has(node_id)
	var selected := not selected_target_id.is_empty() and node_id == selected_target_id
	var pointer_selected := (
		not pointer_selected_node_id.is_empty()
		and node_id == pointer_selected_node_id
	)
	var completed := bool(node.get("completed", false))
	var skipped := bool(node.get("skipped", false))
	var route_locked := bool(node.get("route_locked", false))
	var enraged := bool(node.get("enraged", false))
	var frame_color := CINNABAR if current or selected else GOLD if active else INK
	if enraged:
		frame_color = CINNABAR
	if route_locked or skipped:
		frame_color = SEALED
	var medal_radius := art_rect.size.x * 0.5
	var medal_fill := GOLD if completed or current else PAPER_DEEP
	if route_locked or skipped:
		medal_fill = SEALED
	elif enraged:
		medal_fill = CINNABAR_DARK
	elif active:
		medal_fill = Color("e6c15c")
	if selected:
		medal_fill = CINNABAR
	canvas.draw_circle(screen_position, medal_radius, medal_fill)
	canvas.draw_circle(
		screen_position,
		medal_radius,
		frame_color,
		false,
		2.0 if current or active or selected else 1.0
	)
	if pointer_selected:
		canvas.draw_circle(
			screen_position,
			medal_radius + maxf(3.0, art_rect.size.x * 0.08),
			GOLD,
			false,
			3.0
		)
	var icon_presentation := build_map_icon_presentation(node)
	var icon_texture_value: Variant = icon_presentation.get("icon_texture", null)
	_record_map_icon_draw(node, icon_presentation, icon_texture_value is Texture2D)
	if icon_texture_value is Texture2D:
		var icon_inset := art_rect.size.x * 0.08
		canvas.draw_texture_rect(
			icon_texture_value as Texture2D,
			art_rect.grow(-icon_inset),
			false,
			_map_icon_modulate(route_locked, skipped, completed, current)
		)
	if current:
		canvas.draw_circle(screen_position, art_rect.size.x * 0.72, CINNABAR, false, 3.0)
	if skipped:
		canvas.draw_line(art_rect.position, art_rect.end, PAPER, 2.0)
		canvas.draw_line(
			Vector2(art_rect.end.x, art_rect.position.y),
			Vector2(art_rect.position.x, art_rect.end.y),
			PAPER,
			2.0
		)
	var display_label := str(icon_presentation.get("fallback_label", ""))
	var left_lane := screen_position.x < content_rect.get_center().x - 1.0
	var label_width := clampf(content_rect.size.x * 0.22, 76.0, 170.0)
	var label_x := art_rect.position.x - label_width - 9.0 if left_lane else art_rect.end.x + 9.0
	var alignment := HORIZONTAL_ALIGNMENT_RIGHT if left_lane else HORIZONTAL_ALIGNMENT_LEFT
	if not display_label.is_empty():
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(label_x, screen_position.y + 4.0),
			display_label,
			alignment,
			label_width,
			10,
			INK
		)
	var state_label := TowerAscentMapOverlayLocalization.node_state_label(
		current,
		completed,
		skipped,
		route_locked
	)
	if not state_label.is_empty():
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(label_x, screen_position.y + 14.0),
			state_label,
			alignment,
			label_width,
			8,
			CINNABAR_DARK if current else INK_SOFT
		)


func _draw_map_surface(
	canvas: CanvasItem,
	flow: Object,
	map_overlay: bool = false
) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.035, 0.025, 0.02, 0.92), true)
	var render_model := _model.build_render_model(flow)
	var scroll_background_value: Variant = render_model.get("legacy_scroll_background", {})
	var scroll_background: Dictionary = (
		scroll_background_value as Dictionary
		if scroll_background_value is Dictionary
		else {}
	)
	if bool(scroll_background.get("ready", false)):
		_draw_scroll_background_model(canvas, scroll_background, MAP_RECT)
	else:
		canvas.draw_rect(MAP_RECT, PAPER, true)
	canvas.draw_rect(MAP_RECT, INK, false, 4.0)
	canvas.draw_rect(MAP_RECT.grow(-8.0), PAPER_DEEP, false, 1.5)
	_draw_title(canvas, flow, map_overlay)
	_draw_route_map(canvas, flow, map_overlay)


func _cached_map_scroll_texture(
	resolution_by_key_value: Variant,
	asset_key: String
) -> Texture2D:
	var resolution_by_key: Dictionary = (
		resolution_by_key_value as Dictionary
		if resolution_by_key_value is Dictionary
		else {}
	)
	var resolution: Dictionary = resolution_by_key.get(asset_key, {})
	if not bool(resolution.get("ready", false)):
		return null
	return resolution.get("texture", null) as Texture2D


func _draw_route_brush_strip(
	canvas: CanvasItem,
	brush_quads_value: Variant,
	texture: Texture2D,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> void:
	var brush_quads: Array = brush_quads_value if brush_quads_value is Array else []
	for quad_variant in brush_quads:
		if not (quad_variant is Dictionary):
			continue
		var quad := quad_variant as Dictionary
		var world_points: PackedVector2Array = quad.get("points", PackedVector2Array())
		var screen_points := PackedVector2Array()
		for point in world_points:
			screen_points.append(_camera_world_to_screen(camera_model, point))
		if not _routes._packed_points_bounds(screen_points).intersects(clip_rect):
			continue
		canvas.draw_polygon(
			screen_points,
			PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
			quad.get("uvs", PackedVector2Array()),
			texture
		)


func _draw_fullscreen_procedural_dotted_edge(
	canvas: CanvasItem,
	edge: Dictionary,
	content_rect: Rect2,
	camera_model: Dictionary,
	art_size: float
) -> void:
	var outer_radius := art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_OUTER_RADIUS_ART_RATIO
	var inner_radius := art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_INNER_RADIUS_ART_RATIO
	var camera_zoom := _camera_render_zoom(camera_model)
	for dot_variant in edge.get("dots", []):
		if not (dot_variant is Dictionary):
			continue
		var center := _camera_world_to_screen(
			camera_model,
			(dot_variant as Dictionary).get("center", Vector2.ZERO)
		)
		if not content_rect.has_point(center):
			continue
		canvas.draw_circle(center, outer_radius * camera_zoom, Color(CINNABAR_DARK, 0.72))
		canvas.draw_circle(center, inner_radius * camera_zoom, Color(GOLD, 0.94))


func _draw_scroll_background_model(
	canvas: CanvasItem,
	model: Dictionary,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> void:
	if not bool(model.get("ready", false)):
		return
	# Render every native-scale paper underlay before any band artwork. Same-art
	# chunks meet directly on the tileable bitmap phase. Only an asset change owns
	# a forward 16px entry, whose final texel is also the full body's first texel.
	# The repeat-enabled body carries that phase without a reflected tail.
	for tile_variant in model.get("draw_chunks", model.get("tiles", [])):
		if not (tile_variant is Dictionary):
			continue
		var tile := tile_variant as Dictionary
		var world_target: Rect2 = tile.get("paper_rect", tile.get("rect", Rect2()))
		_draw_scroll_texture_region(
			canvas,
			tile.get("paper_texture", null) as Texture2D,
			world_target,
			clip_rect,
			camera_model,
			tile.get("paper_source_rect", Rect2(0.0, 0.0, 1.0, 1.0))
		)
	for tile_variant in model.get("draw_chunks", model.get("tiles", [])):
		if not (tile_variant is Dictionary):
			continue
		var tile := tile_variant as Dictionary
		# rev2 rejected green-key matte extraction, not runtime vertex alpha.
		# This remains one art draw: a direct body for same-art butt joints, or
		# one polygon containing the forward entry and phase-continuous body.
		_draw_scroll_texture_phase(canvas, tile, clip_rect, camera_model)


func _draw_scroll_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	world_target: Rect2,
	clip_rect: Rect2,
	camera_model: Dictionary,
	normalized_source_rect: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
) -> void:
	if texture == null or world_target.size.x <= 0.0 or world_target.size.y <= 0.0:
		return
	var projected_target := _camera_world_rect_to_screen(camera_model, world_target)
	var visible_target := projected_target.intersection(clip_rect)
	if visible_target.size.x <= 0.0 or visible_target.size.y <= 0.0:
		return
	var texture_size := texture.get_size()
	var relative_position := (visible_target.position - projected_target.position) / projected_target.size
	var relative_size := visible_target.size / projected_target.size
	var normalized_source_size := normalized_source_rect.size
	var source_rect := Rect2(
		texture_size * (
			normalized_source_rect.position
			+ normalized_source_size * relative_position
		),
		texture_size * normalized_source_size * relative_size
	)
	visible_target = snap_scroll_background_rect(visible_target)
	source_rect = snap_scroll_background_rect(source_rect)
	if not visible_target.has_area() or not source_rect.has_area():
		return
	canvas.draw_texture_rect_region(
		texture,
		visible_target,
		source_rect,
		Color.WHITE,
		false,
		true
	)


func resolve_scroll_texture_phase_sample(
	point_y: float,
	has_entry: bool,
	projected_entry: Rect2,
	projected_body: Rect2,
	entry_source_rect: Rect2,
	body_source_rect: Rect2
) -> Vector2:
	# Keep the forward entry and body phase in one production-called pure helper.
	# The focused contract can exercise its endpoints directly: a reflected entry
	# or row-zero body rewind then changes behavior, not merely source spelling.
	if has_entry and point_y <= projected_entry.end.y + 0.001:
		var entry_t := clampf(
			(point_y - projected_entry.position.y) / projected_entry.size.y,
			0.0,
			1.0
		)
		return Vector2(
			entry_source_rect.position.y + entry_source_rect.size.y * entry_t,
			entry_t
		)
	var body_t := clampf(
		(point_y - projected_body.position.y) / projected_body.size.y,
		0.0,
		1.0
	)
	return Vector2(
		body_source_rect.position.y + body_source_rect.size.y * body_t,
		1.0
	)


func _draw_scroll_texture_phase(
	canvas: CanvasItem,
	tile: Dictionary,
	clip_rect: Rect2,
	camera_model: Dictionary
) -> void:
	var texture := tile.get("texture", null) as Texture2D
	var body_rect: Rect2 = tile.get("rect", Rect2())
	var body_source_rect: Rect2 = tile.get(
		"normalized_source_rect",
		Rect2(0.0, 0.0, 1.0, 1.0)
	)
	var entry_rect: Rect2 = tile.get("seam_entry_rect", Rect2())
	var entry_source_rect: Rect2 = tile.get("seam_entry_source_rect", Rect2())
	if texture == null or not body_rect.has_area():
		return
	var has_entry := entry_rect.has_area()
	var world_target := entry_rect.merge(body_rect) if has_entry else body_rect
	var projected_target := snap_scroll_background_rect(
		_camera_world_rect_to_screen(camera_model, world_target)
	)
	var visible_target := snap_scroll_background_rect(
		projected_target.intersection(clip_rect)
	)
	if visible_target.size.x <= 0.0 or visible_target.size.y <= 0.0:
		return
	var projected_entry := (
		snap_scroll_background_rect(_camera_world_rect_to_screen(camera_model, entry_rect))
		if has_entry
		else Rect2()
	)
	var projected_body := snap_scroll_background_rect(
		_camera_world_rect_to_screen(camera_model, body_rect)
	)
	var row_y: Array[float] = [visible_target.position.y]
	if has_entry and projected_entry.end.y > visible_target.position.y + 0.001 and projected_entry.end.y < visible_target.end.y - 0.001:
		row_y.append(projected_entry.end.y)
	row_y.append(visible_target.end.y)
	var polygon_points := PackedVector2Array()
	for y in row_y:
		polygon_points.append(Vector2(visible_target.position.x, y))
	for row_index in range(row_y.size() - 1, -1, -1):
		polygon_points.append(Vector2(visible_target.end.x, row_y[row_index]))
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var half_source_texel_u := 0.5 / maxf(float(texture.get_width()), 1.0)
	for point in polygon_points:
		var relative_x := (
			(point.x - projected_target.position.x) / projected_target.size.x
		)
		var phase_sample := resolve_scroll_texture_phase_sample(
			point.y,
			has_entry,
			projected_entry,
			projected_body,
			entry_source_rect,
			body_source_rect
		)
		colors.append(Color(1.0, 1.0, 1.0, phase_sample.y))
		uvs.append(Vector2(
			clampf(
				body_source_rect.position.x + body_source_rect.size.x * relative_x,
				half_source_texel_u,
				1.0 - half_source_texel_u
			),
			phase_sample.x
		))
	canvas.draw_polygon(polygon_points, colors, uvs, texture)


func _draw_title(canvas: CanvasItem, flow: Object, map_overlay: bool = false) -> void:
	var font := ThemeDB.fallback_font
	var title := (
		TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_TITLE)
		if map_overlay
		else "승천탑 행로"
	)
	canvas.draw_string(font, Vector2(62.0, 70.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, INK)
	canvas.draw_string(
		font,
		Vector2(62.0, 98.0),
		flow.get_header_subtitle(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		15,
		INK_SOFT
	)
	canvas.draw_circle(Vector2(683.0, 71.0), 24.0, CINNABAR)
	canvas.draw_circle(Vector2(683.0, 71.0), 18.0, PAPER, false, 2.0)
	canvas.draw_string(font, Vector2(670.0, 79.0), "塔", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, PAPER)
	if map_overlay:
		canvas.draw_string(
			font,
			Vector2(452.0, 101.0),
			TowerAscentMapOverlayLocalization.text(
				TowerAscentMapOverlayLocalization.KEY_CLOSE_HINT
			),
			HORIZONTAL_ALIGNMENT_RIGHT,
			184.0,
			13,
			INK_SOFT
		)


func _draw_route_map(canvas: CanvasItem, flow: Object, map_overlay: bool = false) -> void:
	var render_model := _model.build_render_model(flow)
	var nodes: Array = render_model.get("nodes", [])
	var edges: Array = render_model.get("legacy_route_edges", [])
	if nodes.is_empty():
		return
	var floors: Array = render_model.get("floors", [])
	var active_candidate_ids: Array = render_model.get("active_candidate_ids", [])
	var current_node_id := str(render_model.get("current_node_id", ""))
	var selected_target_id := str(render_model.get("selected_target_id", ""))
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		var brush_asset_key := _routes.resolve_route_brush_asset_key(
			edge,
			render_model.get("route_history", []),
			active_candidate_ids,
			current_node_id
		)
		if not _routes.should_draw_route_edge_in_view(
			edge,
			brush_asset_key,
			MAP_RECT
		):
			continue
		var brush_texture := _cached_map_scroll_texture(
			render_model.get("map_scroll_assets", {}),
			brush_asset_key
		)
		if brush_texture != null:
			_draw_route_brush_strip(
				canvas,
				_routes._route_brush_quads_for_asset(edge, brush_asset_key),
				brush_texture,
				MAP_RECT
			)
		else:
			canvas.draw_line(
				edge.get("from_position", Vector2.ZERO),
				edge.get("to_position", Vector2.ZERO),
				Color(INK_SOFT, 0.46),
				1.5
			)
	_draw_floor_bands(
		canvas,
		floors,
		nodes,
		render_model.get("map_scroll_assets", {})
	)
	for node_variant in nodes:
		var node: Dictionary = node_variant
		_draw_map_node(
			canvas,
			node,
			active_candidate_ids,
			current_node_id,
			selected_target_id,
			map_overlay
		)


func _draw_floor_bands(
	canvas: CanvasItem,
	floors: Array,
	nodes: Array,
	resolution_by_key_value: Variant = {}
) -> void:
	var font := ThemeDB.fallback_font
	var plaque_texture := _cached_map_scroll_texture(
		resolution_by_key_value,
		TowerMapScrollAssetCatalog.FLOOR_GATE_PLAQUE
	)
	for floor_variant in floors:
		if not (floor_variant is Dictionary):
			continue
		var floor_data := floor_variant as Dictionary
		var rows: Array = floor_data.get("rows", [])
		if rows.is_empty() or not (rows[rows.size() - 1] is Dictionary):
			continue
		var gate_ids: Array = (rows[rows.size() - 1] as Dictionary).get("node_ids", [])
		if gate_ids.is_empty():
			continue
		var gate_position := _find_node_position(nodes, str(gate_ids[0]))
		if plaque_texture != null:
			_draw_floor_plaque(
				canvas,
				plaque_texture,
				build_floor_plaque_target_rect(gate_position),
				MAP_RECT,
				int(floor_data.get("floor", 0))
			)
		else:
			canvas.draw_line(Vector2(86.0, gate_position.y), Vector2(674.0, gate_position.y), Color(GOLD, 0.18), 1.0)
			canvas.draw_string(font, Vector2(53.0, gate_position.y + 4.0), FLOOR_LABEL_FORMAT % int(floor_data.get("floor", 0)), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 11, INK_SOFT)


func _draw_floor_plaque(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	clip_rect: Rect2,
	floor_number: int, fullscreen: bool = false
) -> void:
	_draw_horizontal_three_slice(canvas, texture, target_rect, clip_rect)
	var font_size := maxi(12, int(round(target_rect.size.y * 0.42)))
	var baseline_y := target_rect.get_center().y + float(font_size) * 0.34
	var number_column_width := minf(
		target_rect.size.x * 0.2,
		maxf(72.0, target_rect.size.y * 2.4)
	)
	var number_column_x := target_rect.position.x + target_rect.size.y * 0.75
	var label := FLOOR_LABEL_FORMAT % floor_number
	# C2: 먹색(INK)은 나무 팻말에 묻혔다 → 한지색 글자 + 1px 먹 그림자.
	canvas.draw_string(ThemeDB.fallback_font, Vector2(number_column_x + 1.0, baseline_y + 1.0), label,
		HORIZONTAL_ALIGNMENT_CENTER, number_column_width, font_size, PLAQUE_TEXT_SHADOW)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(number_column_x, baseline_y),
		label,
		HORIZONTAL_ALIGNMENT_CENTER,
		number_column_width,
		font_size,
		PLAQUE_TEXT
	)
	if fullscreen:
		FloorEmberBadge.draw(canvas, target_rect, clip_rect, floor_number, _floor_ember_badge_model, last_floor_ember_badge_anchor)


func build_floor_plaque_target_rect(center: Vector2, map_scale: float = 1.0) -> Rect2:
	var target_size := MAP_SCROLL_PLAQUE_SIZE * maxf(0.001, map_scale)
	return Rect2(center - target_size * 0.5, target_size)


func build_horizontal_three_slice_model(
	texture_size: Vector2,
	target_rect: Rect2
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return result
	if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		return result
	var source_cap := minf(texture_size.y, texture_size.x * 0.5)
	var target_cap := minf(target_rect.size.y, target_rect.size.x * 0.5)
	var source_middle_width := maxf(0.0, texture_size.x - source_cap * 2.0)
	var target_middle_width := maxf(0.0, target_rect.size.x - target_cap * 2.0)
	result.append({
		"source_rect": Rect2(0.0, 0.0, source_cap, texture_size.y),
		"target_rect": Rect2(target_rect.position, Vector2(target_cap, target_rect.size.y)),
	})
	result.append({
		"source_rect": Rect2(source_cap, 0.0, source_middle_width, texture_size.y),
		"target_rect": Rect2(
			target_rect.position + Vector2(target_cap, 0.0),
			Vector2(target_middle_width, target_rect.size.y)
		),
	})
	result.append({
		"source_rect": Rect2(texture_size.x - source_cap, 0.0, source_cap, texture_size.y),
		"target_rect": Rect2(
			Vector2(target_rect.end.x - target_cap, target_rect.position.y),
			Vector2(target_cap, target_rect.size.y)
		),
	})
	return result


func _draw_horizontal_three_slice(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	clip_rect: Rect2
) -> void:
	if texture == null:
		return
	for slice in build_horizontal_three_slice_model(texture.get_size(), target_rect):
		_draw_clipped_screen_texture_region(
			canvas,
			texture,
			slice.get("target_rect", Rect2()),
			slice.get("source_rect", Rect2()),
			clip_rect
		)


func _draw_clipped_screen_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	source_rect: Rect2,
	clip_rect: Rect2
) -> void:
	if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
		return
	var visible_target := target_rect.intersection(clip_rect)
	if visible_target.size.x <= 0.0 or visible_target.size.y <= 0.0:
		return
	var relative_position := (visible_target.position - target_rect.position) / target_rect.size
	var relative_size := visible_target.size / target_rect.size
	var visible_source := Rect2(
		source_rect.position + source_rect.size * relative_position,
		source_rect.size * relative_size
	)
	canvas.draw_texture_rect_region(
		texture,
		visible_target,
		visible_source,
		Color.WHITE,
		false,
		true
	)


func _draw_map_node(
	canvas: CanvasItem,
	node: Dictionary,
	active_candidate_ids: Array,
	current_node_id: String,
	selected_target_id: String,
	map_overlay: bool = false
) -> void:
	var position := _vector2(node.get("position", Vector2.ZERO))
	var node_id := str(node.get("id", ""))
	var completed := bool(node.get("completed", false))
	var active := active_candidate_ids.has(node_id)
	var current := node_id == current_node_id
	var selected := node_id == selected_target_id and not selected_target_id.is_empty()
	var skipped := bool(node.get("skipped", false))
	var route_locked := bool(node.get("route_locked", false))
	var enraged := bool(node.get("enraged", false))
	var radius := (
		TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_RADIUS
		if map_overlay
		else ACTIVE_NODE_RADIUS if active or current or selected else MAP_NODE_RADIUS
	)
	var fill := GOLD if completed or current else PAPER_DEEP
	if route_locked or skipped:
		fill = SEALED
	elif enraged:
		fill = CINNABAR_DARK
	elif active:
		fill = Color("e6c15c")
	if selected:
		fill = CINNABAR
	canvas.draw_circle(position, radius, fill)
	canvas.draw_circle(position, radius, CINNABAR_DARK if active or selected else INK, false, 2.0 if active or current or selected else 1.0)
	var icon_presentation := build_map_icon_presentation(node)
	var icon_texture_value: Variant = icon_presentation.get("icon_texture", null)
	_record_map_icon_draw(node, icon_presentation, icon_texture_value is Texture2D)
	if icon_texture_value is Texture2D:
		var icon_size := Vector2.ONE * radius * 1.55
		canvas.draw_texture_rect(
			icon_texture_value as Texture2D,
			Rect2(position - icon_size * 0.5, icon_size),
			false,
			_map_icon_modulate(route_locked, skipped, completed, current)
		)
	if map_overlay and current:
		canvas.draw_circle(
			position,
			TowerAscentTuning.TEMP_MAP_OVERLAY_CURRENT_RING_RADIUS,
			CINNABAR,
			false,
			3.0
		)
	if enraged:
		canvas.draw_circle(position, radius + 3.0, CINNABAR, false, 1.5)
	if skipped:
		canvas.draw_line(position + Vector2(-5.0, -5.0), position + Vector2(5.0, 5.0), PAPER, 1.5)
		canvas.draw_line(position + Vector2(5.0, -5.0), position + Vector2(-5.0, 5.0), PAPER, 1.5)
	var label := str(icon_presentation.get("fallback_label", ""))
	var text_color := PAPER if selected else INK
	if map_overlay:
		if not label.is_empty():
			canvas.draw_string(
				ThemeDB.fallback_font,
				position + Vector2(
					TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_LABEL_OFFSET_X,
					3.0
				),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_LABEL_WIDTH,
				TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_LABEL_FONT_SIZE,
				INK
			)
		var state_label := TowerAscentMapOverlayLocalization.node_state_label(
			current,
			completed,
			skipped,
			route_locked
		)
		if not state_label.is_empty():
			canvas.draw_string(
				ThemeDB.fallback_font,
				position + Vector2(
					-TowerAscentTuning.TEMP_MAP_OVERLAY_STATE_LABEL_WIDTH - 11.0,
					3.0
				),
				state_label,
				HORIZONTAL_ALIGNMENT_RIGHT,
				TowerAscentTuning.TEMP_MAP_OVERLAY_STATE_LABEL_WIDTH,
				TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_LABEL_FONT_SIZE,
				CINNABAR_DARK if current else INK_SOFT
			)
	elif (active or selected) and not label.is_empty():
		canvas.draw_string(
			ThemeDB.fallback_font,
			position + Vector2(-70.0, -17.0),
			label,
			HORIZONTAL_ALIGNMENT_CENTER,
			140.0,
			12,
			text_color
		)


func _record_map_icon_draw(
	node: Dictionary,
	presentation: Dictionary,
	drew_bitmap: bool
) -> void:
	var kind := str(node.get("kind", "unknown"))
	if drew_bitmap:
		_increment_draw_count(_map_icon_bitmap_draw_count_by_kind, kind)
	elif not str(presentation.get("fallback_label", "")).is_empty():
		_increment_draw_count(_map_icon_fallback_draw_count_by_kind, kind)


func _increment_draw_count(counts: Dictionary, key: String) -> void:
	counts[key] = int(counts.get(key, 0)) + 1


func _map_icon_modulate(
	route_locked: bool,
	skipped: bool,
	completed: bool,
	current: bool
) -> Color:
	if route_locked or skipped:
		return Color(0.45, 0.42, 0.38, 0.72)
	if completed and not current:
		return Color(0.72, 0.66, 0.54, 0.82)
	return Color.WHITE


func snap_scroll_background_rect(rect: Rect2) -> Rect2:
	if not rect.has_area():
		return Rect2()
	# Keep the bitmap sampling grid stable while the non-integer camera zoom
	# advances. Nodes, route strokes, and the walker stay on the unsnapped camera
	# transform so their shared geometry and smooth motion are not quantized.
	var snapped_position := rect.position.round()
	var snapped_end := rect.end.round()
	return Rect2(snapped_position, snapped_end - snapped_position)


func _find_node_position(nodes: Array, node_id: String) -> Vector2:
	for node_variant in nodes:
		var node: Dictionary = node_variant
		if str(node.get("id", "")) == node_id:
			return _vector2(node.get("position", Vector2.ZERO))
	return Vector2.ZERO


func _camera_world_to_screen(camera_model: Dictionary, point: Vector2) -> Vector2:
	return _screen_point(
		point,
		_camera_render_zoom(camera_model),
		_vector2(camera_model.get("offset", Vector2.ZERO))
	)


func _camera_world_rect_to_screen(camera_model: Dictionary, rect: Rect2) -> Rect2:
	return _screen_rect(
		rect,
		_camera_render_zoom(camera_model),
		_vector2(camera_model.get("offset", Vector2.ZERO))
	)


func _camera_render_zoom(camera_model: Dictionary) -> float:
	return maxf(
		0.001,
		float(camera_model.get(
			"render_zoom_multiplier",
			camera_model.get("zoom_multiplier", 1.0)
		))
	)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO
