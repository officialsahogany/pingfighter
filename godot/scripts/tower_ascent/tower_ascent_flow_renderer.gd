extends RefCounted
const FloorEmberBadge := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd")
var last_floor_ember_badge_anchor := {"floor": 0, "center": Vector2.ZERO, "plaque_rect": Rect2()}
var _floor_ember_badge_model: Dictionary = {}

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const TextLayoutCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
static var _node_button_text_cache := TextLayoutCache.new()
const FBootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")
const TowerAscentEmberMapHudRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd"
)
const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)
var _floor_title_chrome := FloorTitleChrome.new()

const CharacterInfoOverlayTextUtils := preload(
	"res://scripts/hud/character_info_overlay_text_utils.gd"
)
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)
const PlazaInteriorRoomRenderer := preload(
	"res://scripts/plaza/plaza_interior_room_renderer.gd"
)
const CommonStarpointVisualHost := preload(
	"res://scripts/effects/common_starpoint_visual_host.gd"
)
const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")
const TowerAscentMapIconography := preload(
	"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
)
const TowerAscentMapCameraModel := preload(
	"res://scripts/tower_ascent/tower_ascent_map_camera_model.gd"
)
const TowerAscentRouteWindPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd"
)
const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)
const TowerAscentRoutePickupFeedbackState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_feedback_state.gd"
)
const TowerAscentRouteCollisionFxRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd"
)
const TowerAscentMapPathGeometry := preload(
	"res://scripts/tower_ascent/tower_ascent_map_path_geometry.gd"
)
const TowerAscentMapCloudLayer := preload(
	"res://scripts/tower_ascent/tower_ascent_map_cloud_layer.gd"
)
const TowerAscentFloorRevealPresentation := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_reveal_presentation.gd"
)
const TowerAscentFloorTitleCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd"
)
const CharacterInfoOverlayTextureDrawer := preload(
	"res://scripts/hud/character_info_overlay_texture_drawer.gd"
)
const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const SpringPrayerResultRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd")
const TowerTrainingUiArtCatalog := preload(
	"res://scripts/tower_ascent/tower_training_ui_art_catalog.gd"
)
const WeatherEventRenderer := preload(
	"res://scripts/stages/common/weather_event_renderer.gd"
)
const TowerShopNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)
const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)
const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)
const HwangyeokUnifiedButtonDrawer := preload(
	"res://scripts/ui/hwangyeok_unified_button_drawer.gd"
)
const SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH := (
	"res://assets/sprites/perks/convert_to_gold_perk_icon.png"
)
const SHOP_GOLD_FLOAT_ICON_TEXTURE := preload(
	"res://assets/sprites/perks/convert_to_gold_perk_icon.png"
)

const ROUTE_AIM_GAUGE_FAN_PATH := (
	"res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png"
)
const ROUTE_AIM_GAUGE_ARROW_PATH := (
	"res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png"
)
const ROUTE_AIM_GAUGE_FAN_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png"
)
const ROUTE_AIM_GAUGE_ARROW_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png"
)
const ROUTE_WIND_VANE_ATLAS_PATH := (
	"res://assets/sprites/tower/route_wind_vane_imagegen_v4b_atlas.png"
)
const ROUTE_WIND_VANE_ATLAS_COLS := 7
const ROUTE_WIND_VANE_ATLAS_ROWS := 1
const ROUTE_WIND_VANE_ATLAS_FRAMES := 7
const ROUTE_WIND_VANE_FRAME_SIZE := Vector2i(112, 36)
const ROUTE_WIND_VANE_FRAME_CALM := 0
const ROUTE_WIND_VANE_FRAME_LEFT_WEAK := 1
const ROUTE_WIND_VANE_FRAME_LEFT_MEDIUM := 2
const ROUTE_WIND_VANE_FRAME_LEFT_STRONG := 3
const ROUTE_WIND_VANE_FRAME_RIGHT_WEAK := 4
const ROUTE_WIND_VANE_FRAME_RIGHT_MEDIUM := 5
const ROUTE_WIND_VANE_FRAME_RIGHT_STRONG := 6
const ROUTE_PICKUP_BAG_TEXTURE := preload(
	"res://assets/sprites/perks/item_bag_expansion_perk_icon.png"
)
const TRAINING_DUMMY_TEXTURE_PATH := (
	"res://assets/sprites/tower/noncombat/training_dummy_imagegen_v1.png"
)
const TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH := (
	"res://assets/ui/tower_training_gauge/tower_training_gauge_frame_imagegen_v1.png"
)
const TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH := (
	"res://assets/ui/tower_training_gauge/tower_training_gauge_pointer_imagegen_v2.png"
)
# 피드백2 10항: 수련장 모달 크롬을 캐릭터 정보창의 한지+족자 액자 계열로.
# 자산은 정보창 정본 경로를 그대로 공유하고(GRT-042: 무거운 오버레이 코어를
# 콜드 생성하지 않고 텍스처만 직접 로드), static setter 주입식 공용 드로어를
# 재사용한다.
const TRAINING_HANJI_SURFACE_TEXTURE_PATH := (
	"res://assets/sprites/hud/stage1_layered_cyber_hanji_base_imagegen_v1.png"
)
const TRAINING_LEDGER_FRAME_TEXTURE_PATH := (
	"res://assets/ui/character_select_chrome/hwangyeokjeon/scroll_frame_9p.png"
)
const TRAINING_DUMMY_TEXTURE_SIZE := Vector2i(256, 256)
const TRAINING_DUMMY_TEXTURE_PIVOT := Vector2(128.0, 236.0)
const TRAINING_DUMMY_VISIBLE_BOUNDS := Rect2i(54, 64, 148, 172)
const TRAINING_DUMMY_FLOOR_OFFSET_PX := 13.0
const TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE := Vector2(1593.0, 156.0)
const TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT := 174.0
const TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP := 60.0
const TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT := 173.0
const TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM := 51.0
const TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE := Vector2(218.0, 918.0)
const TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO := 43.0 / 29.0

const NODE_ART_PATHS := {
	"boss": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"combat": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"enraged": "res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png",
	"shop": "res://assets/ui/plaza/interior/plaza_shop_strewn_coin_pile_autosprite_static_v1.png",
	"training": "res://assets/sprites/perks/common_training_perk_icon.png",
	"fallen_monk": "res://assets/sprites/perks/soul_summon_art_manual_icon.png",
	"guardian_spring": "res://assets/sprites/lingpet/guardian_spirit_egg_traditional_item_icon_v1.png",
	"rest": "res://assets/sprites/items/campfire_icon_hq_v1.png",
}
const NODE_ART_TEXTURES := {
	"boss": preload("res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png"),
	"combat": preload("res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png"),
	"enraged": preload("res://assets/sprites/stage1/dalji/dalji_boss_portrait_2x2.png"),
	"shop": preload("res://assets/ui/plaza/interior/plaza_shop_strewn_coin_pile_autosprite_static_v1.png"),
	"training": preload("res://assets/sprites/perks/common_training_perk_icon.png"),
	"fallen_monk": preload("res://assets/sprites/perks/soul_summon_art_manual_icon.png"),
	"guardian_spring": preload("res://assets/sprites/lingpet/guardian_spirit_egg_traditional_item_icon_v1.png"),
	"rest": preload("res://assets/sprites/items/campfire_icon_hq_v1.png"),
}
const BOSS_ART_GRID := Vector2i(2, 2)

const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const MAP_RECT := Rect2(34.0, 24.0, 692.0, 702.0)
const MAP_SCROLL_TILE_SIZE := Vector2(692.0, 320.0)
const MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX := 16.0
const MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX := 0.0
const MAP_SCROLL_ROW_PITCH := 160.0
const MAP_SCROLL_NODE_ART_SIZE := 32.0
const MAP_SCROLL_ROUTE_BRUSH_WIDTH := 18.0
const MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH := (
	MAP_SCROLL_ROUTE_BRUSH_WIDTH * 320.0 / 72.0
)
const MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE := 28.0
const MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO := 0.42
const MAP_SCROLL_PLAQUE_SIZE := Vector2(184.0, 24.0)
const MODAL_RECT := Rect2(24.0, 28.0, 712.0, 694.0)
const MAP_NODE_RADIUS := 6.0
const ACTIVE_NODE_RADIUS := 13.0
const BALANCE_ROW_RECT := Rect2(170.0, 106.0, 420.0, 34.0)
const BALANCE_ENTRY_GAP := 36.0
const BALANCE_ICON_SIZE := 20.0
const BALANCE_ICON_LEFT_PAD := 12.0
const BALANCE_TEXT_GAP := 10.0
const BALANCE_FONT_SIZE := 18.0
const BALANCE_TEXT_OUTLINE_SIZE := 2.0
const LAYOUT_FLAG_TRAINING_STAGE := "training_stage"
const LAYOUT_FLAG_SHOP_STACKED := "shop_stacked"
const LAYOUT_FLAG_HERO_CARD := "hero_card"
const LAYOUT_FLAG_PAGE_CONTROLS := "page_controls"
const TOWER_SHOP_FRAME_DRAW_OP_CEILING := 180
const CAMPFIRE_BODY_DRAW_SIZE := Vector2(190.0, 190.0)
const CAMPFIRE_WISP_DRAW_SIZE := Vector2(72.0, 72.0)
const CAMPFIRE_FLAME_DRAW_SIZE := Vector2(104.0, 104.0)
const CAMPFIRE_WISP_GATHER_HEIGHT_RATIO := 0.42
# UI-009 measured sockets in the 512px dormant-hearth source.  The dark
# ellipse is the bowl's usable inner window; the narrow band immediately
# below it is the painted inner rim where the flame sprite must terminate.
const CAMPFIRE_BODY_SOURCE_SIZE := Vector2(512.0, 512.0)
const CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT := Rect2(108.0, 160.0, 296.0, 45.0)
const CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT := Rect2(108.0, 205.0, 296.0, 15.0)
const CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y := 260.0
const FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV := "FEEDBACK18_BA_USE_LEGACY_FLAME_ANCHOR"
const CAMPFIRE_WISP_STARTS := {
	"wisp_cyan": Vector2(220.0, 330.0),
	"wisp_violet": Vector2(545.0, 320.0),
	"wisp_jade": Vector2(380.0, 160.0),
}

const INK := Color("30271f")
const INK_SOFT := Color("665343")
const PAPER := Color("f1dfb8")
const PAPER_DEEP := Color("d7bd88")
const CINNABAR := Color("9e352d")
const CINNABAR_DARK := Color("63241f")
const GOLD := Color("bd8c35")
const SEALED := Color("5e5145")
const SCRIPTED_EVENT_NORMAL_TEXT_COLOR := Color("fff8e2")
const SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR := Color("a9adb5")
const SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR := Color("272832")
const SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR := Color("bfb49e")
const MAP_SURROUND_HUMAN := Color(0.018, 0.012, 0.01, 1.0)
const MAP_SURROUND_IMMORTAL := Color(0.018, 0.03, 0.035, 1.0)
const MAP_SCROLL_EDGE_INK_SCREEN_PX := 6.0
const MAP_SCROLL_EDGE_GAP_RATIO := 0.08
const SUBCOVER_ZOOM_EPSILON := 0.0001

# Fixed base geometry is prepared at construction, never allocated or mutated in draw.
var _scripted_event_portrait_robe_points := PackedVector2Array([
	Vector2(110.0, 141.6), Vector2(44.0, 346.0), Vector2(176.0, 346.0),
])
var _scripted_event_shadow_body_points := PackedVector2Array([
	Vector2(96.0, 120.0), Vector2(124.0, 120.0),
	Vector2(124.0, 144.0), Vector2(153.0, 156.0),
	Vector2(195.0, 245.0), Vector2(173.0, 255.0),
	Vector2(149.0, 208.0), Vector2(142.0, 248.0),
	Vector2(176.0, 346.0), Vector2(44.0, 346.0),
	Vector2(78.0, 248.0), Vector2(71.0, 208.0),
	Vector2(47.0, 255.0), Vector2(25.0, 245.0),
	Vector2(67.0, 156.0), Vector2(96.0, 144.0),
])
var _cached_graph_key := ""
var _cached_render_model: Dictionary = {}
var _cached_fullscreen_key := ""
var _fullscreen_geometry_prewarm: Dictionary = {}
var _route_geometry_cache: Dictionary = {}
var _route_geometry_hit_count := 0
var _route_geometry_build_count := 0
var _cached_fullscreen_model: Dictionary = {}
var _last_fullscreen_model: Dictionary = {}
var _graph_cache_build_count := 0
var _fullscreen_cache_build_count := 0
var _path_cache_build_count := 0
var _tower_shop_draw_debug_state: Dictionary = {}
var _path_cached_dot_count := 0
var _path_cached_dot_gap := 0.0
var _path_cached_brush_segment_count := 0
var _map_iconography := TowerAscentMapIconography.new()
var _map_icon_bitmap_draw_count_by_kind: Dictionary = {}
var _map_icon_fallback_draw_count_by_kind: Dictionary = {}
var _noncombat_bitmap_draw_count_by_kind: Dictionary = {}
var _noncombat_procedural_draw_count_by_kind: Dictionary = {}
var _last_rpg_dialogue_draw_receipt: Dictionary = {}
var _campfire_unified_button_drawer: Object = HwangyeokUnifiedButtonDrawer.new()
var _last_campfire_button_draw_receipts: Array[Dictionary] = []
var _last_node_modal_button_draw_receipts: Array[Dictionary] = []
var _last_scripted_event_question_layout: Dictionary = {}
var _last_campfire_art_draw_receipt: Dictionary = {}
var _guardian_spring_capsule_draw_observer_for_tests := Callable()
var _map_cloud_layer := TowerAscentMapCloudLayer.new()
var _floor_reveal_presentation := TowerAscentFloorRevealPresentation.new()
var _route_wind_vane_atlas_texture: Texture2D = null
var _training_dummy_texture: Texture2D = null
var _training_timing_gauge_frame_texture: Texture2D = null
var _training_timing_gauge_pointer_texture: Texture2D = null
var _training_hanji_surface_texture: Texture2D = null
var _training_ledger_frame_texture: Texture2D = null
var _training_ui_art_catalog: Object = TowerTrainingUiArtCatalog.new()
var _scripted_event_catalog: Object = TowerScriptedEventCatalog.new()
const TowerSanjeokPortraitArt := preload("res://scripts/tower_ascent/tower_sanjeok_portrait_art.gd")
const TowerScriptedPortraitArtCatalog := preload("res://scripts/tower_ascent/tower_scripted_portrait_art_catalog.gd")
var _sanjeok_portrait_art: Object = TowerScriptedPortraitArtCatalog.new()
var _training_ui_c01_last_draw_receipt: Dictionary = {}
var _route_wind_effect_renderer: Object = WeatherEventRenderer.new()
var _route_collision_fx_renderer: Object = TowerAscentRouteCollisionFxRenderer.new()
var _ember_pickup_drawer: Script = null
var _boot_asset_step := 0
var _boot_assets_prewarmed := false
var _settlement_renderer := preload("res://scripts/tower_ascent/tower_ascent_settlement_renderer.gd").new()


func _init(prewarm_assets: bool = true) -> void:
	# Direct callers retain eager readiness. The boot owner explicitly drains
	# the same jobs through its cooperative loading stage before display.
	if prewarm_assets:
		while not prewarm_boot_assets_step():
			pass


func prewarm_boot_assets_step() -> bool:
	if _boot_assets_prewarmed:
		return true
	var phase := _boot_asset_step
	var trace_start := FBootTrace.begin()
	var phase_done := true
	match phase:
		0:
			_route_wind_vane_atlas_texture = ProjectResourceLoader.load_imported_texture(
				ROUTE_WIND_VANE_ATLAS_PATH,
				"Tower route wind-vane atlas is missing; using the procedural fallback",
				"Tower route wind-vane atlas failed to load; using the procedural fallback"
			)
		1:
			_route_wind_effect_renderer.prewarm_wind_assets()
		2:
			prewarm_training_dummy_asset()
		3:
			prewarm_training_timing_gauge_assets()
		4:
			prewarm_training_hanji_chrome_assets()
		5:
			_campfire_unified_button_drawer.prewarm_assets()
		6:
			prewarm_training_ui_art_assets()
		7:
			_floor_title_chrome.prewarm_assets()
		8:
			TowerAscentFloorRevealPresentation.prewarm_assets()
		9:
			# Preserve the landed map-side Ember owner, sharing the battle cache.
			_ember_pickup_drawer = EmberPresentationTextureCache
			phase_done = EmberPresentationTextureCache.prewarm_step()
		10:
			phase_done = prewarm_sanjeok_portrait_assets_step()
		11:
			phase_done = _settlement_renderer.prewarm_step()
	if trace_start > 0:
		FBootTrace.finish("boot.tower.renderer_step.%d" % phase, trace_start)
	if not phase_done:
		return false
	_boot_asset_step += 1
	_boot_assets_prewarmed = _boot_asset_step >= 12
	return _boot_assets_prewarmed


func prewarm_sanjeok_portrait_assets_step() -> bool:
	return _sanjeok_portrait_art.prewarm_step()


func prewarm_training_ui_art_assets() -> Dictionary:
	return _training_ui_art_catalog.prewarm_all()


func get_training_ui_art_debug_state() -> Dictionary:
	return _training_ui_art_catalog.get_debug_state()


func get_training_ui_c01_last_draw_receipt() -> Dictionary:
	return _training_ui_c01_last_draw_receipt.duplicate(true)


func prewarm_training_hanji_chrome_assets() -> void:
	# Flow state owns this renderer before a node modal can draw, so the hanji
	# chrome textures resolve here (GRT-028: no draw-frame prep) and feed the
	# shared static drawer used by the character info overlay.
	_training_hanji_surface_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_HANJI_SURFACE_TEXTURE_PATH,
		"Training hanji surface texture is missing; keeping the flat modal chrome",
		"Training hanji surface texture failed to load; keeping the flat modal chrome"
	)
	_training_ledger_frame_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_LEDGER_FRAME_TEXTURE_PATH,
		"Training ledger frame texture is missing; keeping the flat modal chrome",
		"Training ledger frame texture failed to load; keeping the flat modal chrome"
	)
	CharacterInfoOverlayTextureDrawer.set_hanji_surface_texture(
		_training_hanji_surface_texture
	)
	CharacterInfoOverlayTextureDrawer.set_ornate_ledger_frame_texture(
		_training_ledger_frame_texture
	)


func get_training_hanji_chrome_debug_state() -> Dictionary:
	return {
		"surface_loaded": _training_hanji_surface_texture != null,
		"frame_loaded": _training_ledger_frame_texture != null,
		"render_mode": (
			"hanji"
			if _training_hanji_surface_texture != null
				and _training_ledger_frame_texture != null
			else "flat_fallback"
		),
	}


func prewarm_training_dummy_asset() -> void:
	# Flow state owns this renderer before a node modal can draw. Resolve the
	# approved bitmap here so neither the idle modal nor a strike frame performs
	# file lookup, decoding, or cache insertion.
	_training_dummy_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_DUMMY_TEXTURE_PATH,
		"Tower training dummy bitmap is missing; using the procedural fallback",
		"Tower training dummy bitmap failed to load; using the procedural fallback"
	)


func get_training_dummy_asset_paths() -> PackedStringArray:
	return PackedStringArray([TRAINING_DUMMY_TEXTURE_PATH])


func get_training_dummy_asset_contract() -> Dictionary:
	return {
		"path": TRAINING_DUMMY_TEXTURE_PATH,
		"texture_size": TRAINING_DUMMY_TEXTURE_SIZE,
		"pivot": TRAINING_DUMMY_TEXTURE_PIVOT,
		"visible_bounds": TRAINING_DUMMY_VISIBLE_BOUNDS,
		"floor_offset_px": TRAINING_DUMMY_FLOOR_OFFSET_PX,
	}


func get_training_dummy_asset_debug_state() -> Dictionary:
	return {
		"loaded": _training_dummy_texture != null,
		"render_mode": "bitmap" if _training_dummy_texture != null else "procedural_fallback",
		"texture_size": (
			Vector2i(_training_dummy_texture.get_size())
			if _training_dummy_texture != null
			else Vector2i.ZERO
		),
		"texture_class": (
			_training_dummy_texture.get_class()
			if _training_dummy_texture != null
			else ""
		),
	}


func debug_set_training_dummy_texture(texture: Variant) -> void:
	_training_dummy_texture = texture as Texture2D if texture is Texture2D else null


func prewarm_training_timing_gauge_assets() -> void:
	# The flow state constructs this renderer before the training modal can draw.
	# Resolve the approved frame and moving pointer here so the active gauge only consumes
	# cached textures and never performs file lookup or decoding in _draw.
	_training_timing_gauge_frame_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH,
		"Tower training timing-gauge frame is missing; using the procedural fallback",
		"Tower training timing-gauge frame failed to load; using the procedural fallback"
	)
	_training_timing_gauge_pointer_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH,
		"Tower training timing-gauge pointer is missing; using the procedural fallback",
		"Tower training timing-gauge pointer failed to load; using the procedural fallback"
	)


func get_training_timing_gauge_asset_paths() -> PackedStringArray:
	return PackedStringArray([
		TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH,
		TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH,
	])


func get_training_timing_gauge_asset_contract() -> Dictionary:
	return {
		"frame_source_size": Vector2i(TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE),
		"frame_slice_margins": Vector4(
			TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
		),
		"pointer_source_size": Vector2i(TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE),
		"runtime_gauge_size": Vector2i(357, 29),
		"pointer_height_ratio": TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO,
	}


func get_training_timing_gauge_asset_debug_state() -> Dictionary:
	return {
		"loaded": _has_training_timing_gauge_assets(),
		"render_mode": (
			"bitmap"
			if _has_training_timing_gauge_assets()
			else "procedural_fallback"
		),
		"frame_loaded": _training_timing_gauge_frame_texture != null,
		"pointer_loaded": _training_timing_gauge_pointer_texture != null,
		"frame_size": _texture_size(_training_timing_gauge_frame_texture),
		"pointer_size": _texture_size(_training_timing_gauge_pointer_texture),
	}


func debug_set_training_timing_gauge_textures(
	frame_texture: Variant,
	pointer_texture: Variant
) -> void:
	_training_timing_gauge_frame_texture = (
		frame_texture as Texture2D if frame_texture is Texture2D else null
	)
	_training_timing_gauge_pointer_texture = (
		pointer_texture as Texture2D if pointer_texture is Texture2D else null
	)


func _has_training_timing_gauge_assets() -> bool:
	return (
		_training_timing_gauge_frame_texture != null
		and _training_timing_gauge_pointer_texture != null
	)


static func _texture_size(texture: Texture2D) -> Vector2i:
	return Vector2i(texture.get_size()) if texture != null else Vector2i.ZERO


static func build_training_timing_gauge_track_rect(gauge_rect: Rect2) -> Rect2:
	# The authored frame's transparent opening is exactly its nine-patch center.
	# Reuse that destination rect for the live track so zone pixels cannot show
	# through transparent parts of the top/bottom rails (feedback5 1, GRT-018).
	if not gauge_rect.has_area():
		return Rect2(gauge_rect.position, Vector2.ZERO)
	var frame_scale := gauge_rect.size.y / TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
	var left_width := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT * frame_scale,
		gauge_rect.size.x * 0.45
	)
	var right_width := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT * frame_scale,
		gauge_rect.size.x * 0.45
	)
	var top_height := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP * frame_scale,
		gauge_rect.size.y * 0.45
	)
	var bottom_height := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM * frame_scale,
		gauge_rect.size.y * 0.45
	)
	return Rect2(
		gauge_rect.position + Vector2(left_width, top_height),
		Vector2(
			maxf(0.0, gauge_rect.size.x - left_width - right_width),
			maxf(0.0, gauge_rect.size.y - top_height - bottom_height)
		)
	)


static func build_training_timing_gauge_zone_layout(
	track_rect: Rect2,
	great_left_start: float,
	critical_start: float,
	critical_end: float,
	great_right_end: float,
	erosion_px: float
) -> Dictionary:
	# GRT-018: project only the state-owned zone boundaries. The renderer must
	# neither recompute judgment widths nor let any fill escape the live track.
	if not track_rect.has_area():
		return {"zone_rects": [], "inset_zone_rects": []}
	var safe_great_left_start := clampf(great_left_start, 0.0, 1.0)
	var safe_critical_start := clampf(critical_start, safe_great_left_start, 1.0)
	var safe_critical_end := clampf(critical_end, safe_critical_start, 1.0)
	var safe_great_right_end := clampf(great_right_end, safe_critical_end, 1.0)
	var zone_rects: Array[Rect2] = [
		_training_timing_segment_rect(
			track_rect,
			safe_great_left_start,
			safe_critical_start
		),
		_training_timing_segment_rect(track_rect, safe_critical_start, safe_critical_end),
		_training_timing_segment_rect(track_rect, safe_critical_end, safe_great_right_end),
	]
	var inset_zone_rects: Array[Rect2] = []
	for zone_rect in zone_rects:
		inset_zone_rects.append(_training_timing_eroded_rect(zone_rect, erosion_px))
	return {
		"zone_rects": zone_rects,
		"inset_zone_rects": inset_zone_rects,
	}


func get_route_aim_gauge_asset_paths() -> PackedStringArray:
	return PackedStringArray([
		ROUTE_AIM_GAUGE_FAN_PATH,
		ROUTE_AIM_GAUGE_ARROW_PATH,
	])


static func surround_color_for_realm(realm_kind: String) -> Color:
	return MAP_SURROUND_IMMORTAL if realm_kind == "immortal_realm" else MAP_SURROUND_HUMAN


func get_route_wind_vane_asset_paths() -> PackedStringArray:
	return PackedStringArray([ROUTE_WIND_VANE_ATLAS_PATH])


func get_route_wind_vane_asset_contract() -> Dictionary:
	return {
		"path": ROUTE_WIND_VANE_ATLAS_PATH,
		"cols": ROUTE_WIND_VANE_ATLAS_COLS,
		"rows": ROUTE_WIND_VANE_ATLAS_ROWS,
		"frames": ROUTE_WIND_VANE_ATLAS_FRAMES,
		"frame_size": ROUTE_WIND_VANE_FRAME_SIZE,
		"texture_size": Vector2i(
			ROUTE_WIND_VANE_FRAME_SIZE.x * ROUTE_WIND_VANE_ATLAS_COLS,
			ROUTE_WIND_VANE_FRAME_SIZE.y * ROUTE_WIND_VANE_ATLAS_ROWS
		),
		"frame_order": PackedStringArray([
			"calm",
			"left_weak",
			"left_medium",
			"left_strong",
			"right_weak",
			"right_medium",
			"right_strong",
		]),
	}


func get_route_wind_vane_asset_debug_state() -> Dictionary:
	return {
		"loaded": _route_wind_vane_atlas_texture != null,
		"texture_size": (
			Vector2i(_route_wind_vane_atlas_texture.get_size())
			if _route_wind_vane_atlas_texture != null
			else Vector2i.ZERO
		),
		"texture_class": (
			_route_wind_vane_atlas_texture.get_class()
			if _route_wind_vane_atlas_texture != null
			else ""
		),
	}


func debug_set_route_wind_vane_atlas_texture(texture: Variant) -> void:
	_route_wind_vane_atlas_texture = texture as Texture2D if texture is Texture2D else null


func draw(canvas: CanvasItem, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	if canvas == null or flow == null or not flow.has_method("is_active") or not bool(flow.is_active()):
		return
	var phase_name := str(flow.get_phase_name())
	if phase_name == "NODE_MODAL":
		_draw_node_modal(canvas, flow)
		return
	if phase_name == "ROUTE_AIM":
		_draw_route_aim(canvas, flow, width, height)
		return
	if phase_name == "MAP_OVERLAY":
		_draw_map_surface(canvas, flow, true)
		return
	if phase_name == "MAP_TRANSITION":
		_draw_map_surface(canvas, flow)
		_draw_map_transition(canvas, flow)
		return
	if phase_name == "FAKE_ENDING_TEASER":
		_draw_fake_ending_teaser(canvas, flow)
	elif phase_name == "ENDING_CHOICE":
		_draw_ending_choice(canvas, flow)
	elif phase_name == "RUN_SETTLEMENT":
		_draw_run_settlement(canvas, flow)
	elif phase_name == "GAUNTLET_TRANSITION":
		_draw_gauntlet_transition(canvas, flow)


func draw_fullscreen_map(
	canvas: CanvasItem,
	flow: Object,
	fallback_rect: Rect2 = Rect2(),
	walker_model: Dictionary = {}
) -> void:
	if canvas == null or flow == null:
		return
	if flow.has_method("should_draw_fullscreen_map") and not bool(flow.should_draw_fullscreen_map()):
		return
	var viewport_rect := resolve_fullscreen_rect(canvas, fallback_rect)
	if viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0:
		return
	var model_start := MetaPerf.begin()
	var model := build_fullscreen_map_model(flow, viewport_rect)
	MetaPerf.finish("model", model_start)
	if model.is_empty():
		return
	# FB23-C: the first-floor clock starts only when a real map model is drawn.
	if flow.has_method("_mark_new_run_map_visible"):
		flow.call("_mark_new_run_map_visible")
	_draw_fullscreen_map_model(canvas, flow, model, walker_model)


func draw_fullscreen_surface(
	canvas: CanvasItem,
	flow: Object,
	fallback_rect: Rect2 = Rect2(),
	walker_model: Dictionary = {}
) -> void:
	if flow == null or not flow.has_method("get_phase_name"):
		return
	if str(flow.get_phase_name()) == "NODE_MODAL":
		# 상단 띠가 모달 위에 후행 패스로 얹히므로(F1) 모달 제목이 띠 아래로 내려갈 수 있게 예약 하단을 넘긴다.
		draw_fullscreen_node_modal(canvas, flow, fallback_rect, float(walker_model.get("top_bar_reserved_bottom", 0.0)))
		return
	draw_fullscreen_map(canvas, flow, fallback_rect, walker_model)


func draw_fullscreen_node_modal(
	canvas: CanvasItem,
	flow: Object,
	fallback_rect: Rect2 = Rect2(),
	top_bar_reserved_bottom: float = 0.0
) -> void:
	_last_rpg_dialogue_draw_receipt = {}
	_last_node_modal_button_draw_receipts.clear()
	_last_scripted_event_question_layout.clear()
	if canvas == null or flow == null:
		return
	if (
		flow.has_method("is_node_modal_render_context_ready")
		and not bool(flow.call("is_node_modal_render_context_ready"))
	):
		return
	var viewport_rect := resolve_fullscreen_rect(canvas, fallback_rect)
	if viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0:
		return
	var model: Dictionary = (
		flow.get_node_modal_view_model(viewport_rect.size)
		if flow.has_method("get_node_modal_view_model")
		else {}
	)
	if model.is_empty():
		return
	var node_kind := str(model.get(
		"node_kind",
		flow.get_node_modal_kind() if flow.has_method("get_node_modal_kind") else "common_shell"
	))
	var owns_background_contract := flow.has_method(
		"get_retained_noncombat_node_background_resolution"
	)
	var render_context: Dictionary = (
		flow.get_node_modal_render_context()
		if flow.has_method("get_node_modal_render_context")
		else {}
	)
	var background_model := build_noncombat_node_background_model(flow, viewport_rect)
	if background_model.is_empty():
		# Compatibility fixtures without the S4 owner keep R4's procedural shell.
		# Production fallback deliberately draws nothing here so the stage-owned
		# background below remains visible when an approved bitmap is unavailable.
		if not owns_background_contract:
			_draw_node_modal_backdrop(canvas, viewport_rect, node_kind)
	else:
		_draw_noncombat_node_background_model(canvas, background_model)
	render_context["taiji_elder_scene_bitmap_ready"] = (
		node_kind == "taiji_elder"
		and str(background_model.get("source", "")) == "bitmap"
		and background_model.get("texture", null) is Texture2D
	)
	model["render_context"] = render_context
	model["top_bar_reserved_bottom"] = top_bar_reserved_bottom
	_draw_node_modal(canvas, model)


func draw_retained_noncombat_node_background(
	canvas: CanvasItem,
	flow: Object,
	fallback_rect: Rect2 = Rect2()
) -> void:
	if canvas == null or flow == null:
		return
	# NODE_MODAL owns its opaque screen-space draw later in the frame. This early
	# pass exists for ROUTE_AIM and departure transitions so actors stay above it.
	if flow.has_method("get_phase_name") and str(flow.get_phase_name()) == "NODE_MODAL":
		return
	var viewport_rect := resolve_fullscreen_rect(canvas, fallback_rect)
	var model := build_noncombat_node_background_model(flow, viewport_rect)
	if not model.is_empty():
		_draw_noncombat_node_background_model(canvas, model)


func build_noncombat_node_background_model(
	flow: Object,
	viewport_rect: Rect2
) -> Dictionary:
	if (
		flow == null
		or viewport_rect.size.x <= 0.0
		or viewport_rect.size.y <= 0.0
		or not flow.has_method("get_retained_noncombat_node_background_resolution")
	):
		return {}
	var resolution: Dictionary = flow.get_retained_noncombat_node_background_resolution()
	if resolution.is_empty() or bool(resolution.get("fallback_to_stage_background", false)):
		return {}
	var kind := str(resolution.get("kind", ""))
	var source := str(resolution.get("source", ""))
	if source == "bitmap":
		var texture := resolution.get("texture", null) as Texture2D
		if texture == null:
			return {}
		var source_rect := _texture_cover_source_rect(texture, viewport_rect)
		if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
			return {}
		return {
			"kind": kind,
			"source": source,
			"texture": texture,
			"target_rect": viewport_rect,
			"source_rect": source_rect,
		}
	if source == "procedural":
		return {
			"kind": kind,
			"source": source,
			"target_rect": viewport_rect,
		}
	return {}


func resolve_fullscreen_rect(canvas: CanvasItem, fallback_rect: Rect2) -> Rect2:
	# GRT-044: a fullscreen surface trusts the live viewport first. The tree
	# guard keeps headless/source fixtures from emitting get_viewport_rect errors.
	if canvas != null and canvas.is_inside_tree():
		return canvas.get_viewport_rect()
	return fallback_rect


func _draw_noncombat_node_background_model(
	canvas: CanvasItem,
	model: Dictionary
) -> void:
	var target_rect: Rect2 = model.get("target_rect", Rect2())
	if str(model.get("source", "")) == "bitmap":
		var texture := model.get("texture", null) as Texture2D
		var source_rect: Rect2 = model.get("source_rect", Rect2())
		if texture != null and target_rect.size.x > 0.0 and target_rect.size.y > 0.0:
			_increment_draw_count(
				_noncombat_bitmap_draw_count_by_kind,
				str(model.get("kind", "unknown"))
			)
			canvas.draw_texture_rect_region(
				texture,
				target_rect,
				source_rect,
				Color.WHITE,
				false,
				true
			)
		return
	if str(model.get("source", "")) == "procedural":
		_increment_draw_count(
			_noncombat_procedural_draw_count_by_kind,
			str(model.get("kind", "unknown"))
		)
		_draw_node_modal_backdrop(
			canvas,
			target_rect,
			str(model.get("kind", "rest"))
		)


func _texture_cover_source_rect(texture: Texture2D, target_rect: Rect2) -> Rect2:
	var texture_size := texture.get_size()
	if (
		texture_size.x <= 0.0
		or texture_size.y <= 0.0
		or target_rect.size.x <= 0.0
		or target_rect.size.y <= 0.0
	):
		return Rect2()
	var scale := maxf(
		target_rect.size.x / texture_size.x,
		target_rect.size.y / texture_size.y
	)
	var source_size := target_rect.size / maxf(0.001, scale)
	return Rect2((texture_size - source_size) * 0.5, source_size)


func prewarm_floor_title_text(viewport_rect: Rect2, floor_number: int) -> void:
	_floor_title_chrome.prewarm_text_for_floor(viewport_rect, floor_number)


func prewarm_map_chrome_text(flow: Object) -> void:
	var font := ThemeDB.fallback_font
	var canvas_rid := RenderingServer.canvas_item_create()
	for realm in ["human_realm", "immortal_realm"]:
		var title := "%s · %s" % [TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_TITLE), TowerAscentMapOverlayLocalization.realm_label(realm)]
		font.draw_string(canvas_rid, Vector2.ZERO, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	font.draw_string(canvas_rid, Vector2.ZERO, str(flow.get_header_subtitle()), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	font.draw_string(canvas_rid, Vector2.ZERO, TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_CLOSE_HINT), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	font.draw_string(canvas_rid, Vector2.ZERO, TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_ENTER_IMMORTAL), HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	font.draw_string(canvas_rid, Vector2.ZERO, TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_REALM_IMMORTAL_LOCKED), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	RenderingServer.free_rid(canvas_rid)


func build_fullscreen_map_model(flow: Object, viewport_rect: Rect2, allow_yield: bool = false) -> Dictionary:
	var base := build_render_model(flow)
	if base.is_empty() or viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0:
		_last_fullscreen_model = {}
		return {}
	var fit_content_width := str(flow.get_phase_name()) != "MAP_TRANSITION"
	var fullscreen_key := "%s:%0.3f:%0.3f:%s" % [
		_cached_graph_key,
		viewport_rect.size.x,
		viewport_rect.size.y,
		"overview_fit" if fit_content_width else "walking_source",
	]
	if fullscreen_key != _cached_fullscreen_key:
		var static_base := _build_full_tower_overview_base(flow, base) if fit_content_width else base
		var prepared_model := _build_static_fullscreen_map_model(
			static_base,
			viewport_rect,
			fit_content_width,
			fullscreen_key,
			allow_yield
		)
		if prepared_model.is_empty():
			return {}
		_cached_fullscreen_key = fullscreen_key
		_cached_fullscreen_model = prepared_model
		_fullscreen_cache_build_count += 1
	if _cached_fullscreen_model.is_empty():
		return {}
	var model := _cached_fullscreen_model.duplicate(false)
	model["floor_ember_preview"] = flow.get_pending_floor_ember_preview() if flow.has_method("get_pending_floor_ember_preview") else {}
	model["active_candidate_ids"] = base.get("active_candidate_ids", [])
	model["current_node_id"] = str(base.get("current_node_id", ""))
	model["selected_target_id"] = str(base.get("selected_target_id", ""))
	model["pointer_selected_node_id"] = (
		str(flow.get_map_pointer_selected_node_id())
		if flow.has_method("get_map_pointer_selected_node_id")
		else ""
	)
	model["route_history"] = base.get("route_history", [])
	model["floor_reveal_visual"] = (
		flow.get_floor_reveal_visual_model()
		if flow.has_method("get_floor_reveal_visual_model")
		else {"revealed_floor": 0}
	)
	model["run_intro_title_visual"] = (
		flow.get_run_intro_title_visual_model()
		if flow.has_method("get_run_intro_title_visual_model")
		else {}
	)
	model["transition_marker"] = _build_fullscreen_transition_marker(
		flow,
		base,
		model.get("world_rect", Rect2()),
		model.get("position_by_id", {}),
		model.get("edges", [])
	)
	var transition_marker: Dictionary = model.get("transition_marker", {})
	var focus_world_position: Vector2 = (
		transition_marker.get("world_position", Vector2.ZERO)
		if not transition_marker.is_empty()
		else model.get("position_by_id", {}).get(
			str(base.get("current_node_id", "")),
			(model.get("world_rect", Rect2()) as Rect2).end
		)
	)
	var camera_intro_multiplier := maxf(
		1.0,
		float(transition_marker.get("camera_zoom_multiplier", 1.0))
	)
	var minimum_cover_zoom := float(model.get("minimum_cover_zoom", 1.0))
	var minimum_fit_all_zoom := float(model.get("minimum_fit_all_zoom", 1.0))
	var default_camera_base_multiplier := clampf(
		minimum_cover_zoom / TowerAscentTuning.TEMP_MAP_DEFAULT_ZOOMOUT_DIVISOR,
		minimum_fit_all_zoom,
		minimum_cover_zoom
	)
	var camera_base_multiplier := lerpf(
		default_camera_base_multiplier,
		float(model.get("preferred_camera_zoom", minimum_cover_zoom)),
		float(transition_marker.get("camera_zoom_progress", 0.0))
	)
	var camera_render_multiplier := camera_base_multiplier * camera_intro_multiplier
	var camera_focus_x_blend := clampf(
		inverse_lerp(
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER,
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER,
			camera_intro_multiplier
		),
		0.0,
		1.0
	)
	var has_manual_zoom := (
		flow.has_method("has_map_camera_manual_zoom_override")
		and bool(flow.has_map_camera_manual_zoom_override())
		and flow.has_method("get_map_camera_manual_zoom_multiplier")
	)
	if has_manual_zoom:
		camera_render_multiplier = clampf(
			float(flow.get_map_camera_manual_zoom_multiplier()),
			float(model.get("minimum_fit_all_zoom", 1.0)),
			maxf(
				float(model.get("minimum_cover_zoom", 1.0)),
				TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_MAX
			)
		)
	var subcover_active := (
		camera_render_multiplier + SUBCOVER_ZOOM_EPSILON < minimum_cover_zoom
	)
	var camera_world_rect: Rect2 = (
		model.get("fit_all_camera_world_rect", model.get("camera_world_rect", Rect2()))
		if subcover_active
		else model.get("camera_world_rect", Rect2())
	)
	model["camera_world_rect"] = camera_world_rect
	if subcover_active:
		model["nodes"] = model.get("overview_nodes", model.get("nodes", []))
		model["edges"] = model.get("overview_edges", model.get("edges", []))
		model["floor_bands"] = model.get(
			"overview_floor_bands",
			model.get("floor_bands", [])
		)
		model["scroll_background"] = model.get(
			"overview_scroll_background",
			model.get("scroll_background", {})
		)
		model["position_by_id"] = model.get(
			"overview_position_by_id",
			model.get("position_by_id", {})
		)
	var camera_model := TowerAscentMapCameraModel.build(
		model.get("camera_view_rect", Rect2()),
		camera_world_rect,
		focus_world_position,
		0.0,
		TowerAscentTuning.TEMP_MAP_CAMERA_FOCUS_Y_RATIO,
		camera_render_multiplier,
		camera_focus_x_blend
	)
	if (
		flow.has_method("has_map_camera_manual_override")
		and bool(flow.has_map_camera_manual_override())
		and flow.has_method("get_map_camera_manual_offset")
	):
		var manual_camera_offset: Vector2 = flow.get_map_camera_manual_offset()
		var previous_camera: Dictionary = _last_fullscreen_model.get("camera", {})
		if (
			not has_manual_zoom
			and not previous_camera.is_empty()
			and flow.has_method("reanchor_map_camera_manual_offset")
		):
			var previous_zoom := float(previous_camera.get(
				"render_zoom_multiplier",
				previous_camera.get("zoom_multiplier", camera_render_multiplier)
			))
			if not is_equal_approx(previous_zoom, camera_render_multiplier):
				var previous_view_rect: Rect2 = previous_camera.get(
					"view_rect",
					model.get("camera_view_rect", Rect2())
				)
				var previous_manual_camera_offset: Vector2 = previous_camera.get(
					"manual_camera_offset",
					manual_camera_offset
				)
				manual_camera_offset = flow.reanchor_map_camera_manual_offset(
					previous_view_rect.get_center(),
					previous_camera.get("offset", manual_camera_offset),
					previous_manual_camera_offset,
					previous_zoom,
					camera_render_multiplier
				)
		TowerAscentMapCameraModel.apply_offset_override(
			camera_model,
			manual_camera_offset
		)
		# Keep the last requested offset beside the clamped presentation offset.
		# The next zoom step may carry only pointer movement accumulated since this
		# frame; fitted-axis overflow must not become a latent pan when cover opens.
		camera_model["manual_camera_offset"] = manual_camera_offset
	camera_model["base_zoom_multiplier"] = camera_base_multiplier
	camera_model["render_zoom_multiplier"] = camera_render_multiplier
	# Keep the established intro-only diagnostic field stable; all drawing and
	# hit testing read render_zoom_multiplier.
	camera_model["zoom_multiplier"] = camera_intro_multiplier
	camera_model["minimum_cover_zoom"] = float(model.get("minimum_cover_zoom", 1.0))
	camera_model["minimum_fit_all_zoom"] = float(model.get("minimum_fit_all_zoom", 1.0))
	camera_model["maximum_zoom"] = maxf(
		float(model.get("minimum_cover_zoom", 1.0)),
		TowerAscentTuning.TEMP_MAP_WHEEL_ZOOM_MAX
	)
	model["subcover_active"] = subcover_active
	model["surround_color"] = surround_color_for_realm(str(model.get(
		"realm_kind",
		"human_realm"
	)))
	model["camera"] = camera_model
	_last_fullscreen_model = model
	return model


func _build_full_tower_overview_base(flow: Object, active_base: Dictionary) -> Dictionary:
	if not flow.has_method("get_graph_phases"):
		return active_base
	var phases: Array = flow.get_graph_phases()
	if phases.size() <= 1:
		return active_base
	var overview := active_base.duplicate(false)
	var floors: Array[Dictionary] = []
	var nodes: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var active_phase: Dictionary = active_base.get("phase", {})
	var active_phase_id := str(active_phase.get("id", ""))
	for phase_variant in phases:
		if not (phase_variant is Dictionary):
			continue
		var phase := phase_variant as Dictionary
		var realm_kind := str(phase.get("realm_kind", "human_realm"))
		var phase_is_active := str(phase.get("id", "")) == active_phase_id
		for floor_variant in phase.get("floors", []):
			if not (floor_variant is Dictionary):
				continue
			var floor_data := (floor_variant as Dictionary).duplicate(true)
			floor_data["realm_kind"] = realm_kind
			floor_data["overview_active_phase"] = phase_is_active
			floors.append(floor_data)
		for node_variant in phase.get("nodes", []):
			if not (node_variant is Dictionary):
				continue
			var node := (node_variant as Dictionary).duplicate(true)
			node["realm_kind"] = realm_kind
			node["overview_active_phase"] = phase_is_active
			# Locked registry-only data contributes layout and cloud bounds, but it
			# is neither rendered nor hittable until the gameplay content unlocks.
			node["overview_hidden"] = str(node.get(
				"content_state",
				"generated"
			)) != "generated"
			nodes.append(node)
		for edge_variant in phase.get("edges", []):
			if edge_variant is Dictionary:
				edges.append((edge_variant as Dictionary).duplicate(true))
	if floors.is_empty() or nodes.is_empty():
		return active_base
	overview["floors"] = floors
	overview["nodes"] = nodes
	overview["edges"] = edges
	overview["full_tower_overview"] = true
	return overview


func _build_static_fullscreen_map_model(
	base: Dictionary,
	viewport_rect: Rect2,
	fit_content_width: bool = true,
	_prewarm_key: String = "",
	allow_yield: bool = false
) -> Dictionary:
	var outer_margin := minf(viewport_rect.size.x, viewport_rect.size.y) * TowerAscentTuning.TEMP_MAP_OUTER_MARGIN_RATIO
	var safe_content_bounds := viewport_rect.grow(-outer_margin)
	var panel_rect := viewport_rect
	var side_gutter := safe_content_bounds.size.x * TowerAscentTuning.TEMP_MAP_SIDE_GUTTER_RATIO
	var top_inset := viewport_rect.size.y * TowerAscentTuning.TEMP_MAP_CONTENT_TOP_RATIO
	var bottom_inset := viewport_rect.size.y * TowerAscentTuning.TEMP_MAP_CONTENT_BOTTOM_RATIO
	var content_rect := Rect2(
		safe_content_bounds.position + Vector2(side_gutter, top_inset),
		Vector2(
			maxf(1.0, safe_content_bounds.size.x - side_gutter * 2.0),
			maxf(1.0, safe_content_bounds.size.y - top_inset - bottom_inset)
		)
	)
	var map_scale := (
		maxf(0.001, content_rect.size.x / MAP_SCROLL_TILE_SIZE.x)
		if fit_content_width
		else 1.0
	)
	var scaled_tile_size := MAP_SCROLL_TILE_SIZE * map_scale
	var scaled_row_pitch := MAP_SCROLL_ROW_PITCH * map_scale
	var nodes: Array = base.get("nodes", [])
	var source_min_x := INF
	var source_max_x := -INF
	var source_min_y := INF
	var source_max_y := -INF
	var unique_rows: Dictionary = {}
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var source_position := _vector2((node_variant as Dictionary).get("position", Vector2.ZERO))
		source_min_x = minf(source_min_x, source_position.x)
		source_max_x = maxf(source_max_x, source_position.x)
		source_min_y = minf(source_min_y, source_position.y)
		source_max_y = maxf(source_max_y, source_position.y)
		unique_rows[int(round(source_position.y))] = true
	if not is_finite(source_min_y) or not is_finite(source_max_y):
		return {}
	var sorted_source_rows: Array = unique_rows.keys()
	sorted_source_rows.sort()
	var row_index_by_source_y: Dictionary = {}
	for row_index in range(sorted_source_rows.size()):
		row_index_by_source_y[int(sorted_source_rows[row_index])] = row_index
	var active_first_row_index := 0
	var found_active_row := false
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var node := node_variant as Dictionary
		if not bool(node.get("overview_active_phase", true)):
			continue
		var source_position := _vector2(node.get("position", Vector2.ZERO))
		var source_row_index := int(row_index_by_source_y.get(
			int(round(source_position.y)),
			0
		))
		active_first_row_index = (
			mini(active_first_row_index, source_row_index)
			if found_active_row
			else source_row_index
		)
		found_active_row = true
	var world_rect := Rect2(
		Vector2(
			content_rect.get_center().x - scaled_tile_size.x * 0.5,
			content_rect.position.y - float(active_first_row_index) * scaled_row_pitch
		),
		Vector2(
			scaled_tile_size.x,
			maxf(
				scaled_row_pitch,
				float(maxi(0, sorted_source_rows.size() - 1)) * scaled_row_pitch
			)
		)
	)
	var art_size := MAP_SCROLL_NODE_ART_SIZE * map_scale
	var lane_span := world_rect.size.x * TowerAscentTuning.TEMP_MAP_LANE_SPAN_RATIO
	var center_x := world_rect.get_center().x
	var position_by_id: Dictionary = {}
	var projected_node_by_id: Dictionary = {}
	var projected_nodes: Array[Dictionary] = []
	for node_variant in nodes:
		if not (node_variant is Dictionary):
			continue
		var node := (node_variant as Dictionary).duplicate(true)
		var source_position := _vector2(node.get("position", Vector2.ZERO))
		var source_x_ratio := (
			lerpf(-1.0, 1.0, inverse_lerp(source_min_x, source_max_x, source_position.x))
			if not is_equal_approx(source_min_x, source_max_x)
			else 0.0
		)
		var source_row_index := int(row_index_by_source_y.get(int(round(source_position.y)), 0))
		var screen_position := Vector2(
			center_x + source_x_ratio * lane_span,
			world_rect.position.y
				+ float(source_row_index) * scaled_row_pitch
		)
		var node_kind := str(node.get("kind", ""))
		node["world_position"] = screen_position
		node["world_art_rect"] = Rect2(
			screen_position - Vector2.ONE * art_size * 0.5,
			Vector2.ONE * art_size
		)
		node["art_path"] = str(NODE_ART_PATHS.get(node_kind, NODE_ART_PATHS["combat"]))
		var node_id := str(node.get("id", ""))
		position_by_id[node_id] = screen_position
		projected_node_by_id[node_id] = node
		projected_nodes.append(node)
	var node_hit_cell_size := maxf(1.0, art_size)
	var node_hit_ids_by_cell: Dictionary = {}
	for node in projected_nodes:
		if bool(node.get("overview_hidden", false)):
			continue
		var hit_node_id := str(node.get("id", ""))
		var hit_rect: Rect2 = node.get("world_art_rect", Rect2())
		var minimum_cell := Vector2i(
			floori(hit_rect.position.x / node_hit_cell_size),
			floori(hit_rect.position.y / node_hit_cell_size)
		)
		var maximum_cell := Vector2i(
			floori((hit_rect.end.x - 0.001) / node_hit_cell_size),
			floori((hit_rect.end.y - 0.001) / node_hit_cell_size)
		)
		for cell_y in range(minimum_cell.y, maximum_cell.y + 1):
			for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
				var cell := Vector2i(cell_x, cell_y)
				if not node_hit_ids_by_cell.has(cell):
					node_hit_ids_by_cell[cell] = []
				(node_hit_ids_by_cell[cell] as Array).append(hit_node_id)
	var straight_edges: Array[Dictionary] = []
	for edge_variant in base.get("edges", []):
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		var from_id := str(edge.get("from", ""))
		var to_id := str(edge.get("to", ""))
		if not position_by_id.has(from_id) or not position_by_id.has(to_id):
			continue
		if (
			bool((projected_node_by_id.get(from_id, {}) as Dictionary).get(
				"overview_hidden",
				false
			))
			or bool((projected_node_by_id.get(to_id, {}) as Dictionary).get(
				"overview_hidden",
				false
			))
		):
			continue
		straight_edges.append({
			"from": from_id,
			"to": to_id,
			"from_position": position_by_id[from_id],
			"to_position": position_by_id[to_id],
		})
	# Graph revisions can update completion/selection without changing paths.
	# Cache only pure route geometry, never node visibility or camera state.
	var geometry_key := var_to_bytes([straight_edges, int(base.get("map_seed", 0)),
		art_size, map_scale, TowerAscentMapCloudLayer.estimate_draw_calls(projected_nodes, art_size, map_scale)]).hex_encode().sha256_text()
	var prepared_geometry: Dictionary = _route_geometry_cache.get(geometry_key, {})
	if prepared_geometry.is_empty():
		# The exact geometry algorithms and edge order are shared by synchronous
		# callers and the loading owner. Loading yields between stages and after
		# eight brush edges; no route, sample, polygon or texture is removed.
		if geometry_key.is_empty() or str(_fullscreen_geometry_prewarm.get("key", "")) != geometry_key:
			_fullscreen_geometry_prewarm = {"key": geometry_key}
		if not _fullscreen_geometry_prewarm.has("curves"):
			var geometry_start := MetaPerf.begin()
			var curved_edges := TowerAscentMapPathGeometry.build(
				straight_edges,
				int(base.get("map_seed", 0)),
				art_size,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_MIN_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_MAX_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_CURVE_SKEW_RATIO,
				MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO,
				TowerAscentTuning.TEMP_MAP_PATH_SAMPLE_MIN,
				TowerAscentTuning.TEMP_MAP_PATH_SAMPLE_MAX
			)
			MetaPerf.finish("geometry.curves", geometry_start)
			_fullscreen_geometry_prewarm["curves"] = curved_edges
			if allow_yield:
				return {}
		var curved_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["curves"]
		if not _fullscreen_geometry_prewarm.has("dots"):
			var geometry_start := MetaPerf.begin()
			var dot_gap := art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_GAP_ART_RATIO
			var dotted_edges: Array[Dictionary] = []
			var cloud_draw_call_reserve := TowerAscentMapCloudLayer.estimate_draw_calls(
				projected_nodes,
				art_size,
				map_scale
			)
			var route_draw_call_budget := maxi(
				2,
				TowerAscentTuning.TEMP_MAP_PATH_DRAW_CALL_BUDGET - cloud_draw_call_reserve - FloorTitleChrome.BITMAP_DRAW_BUDGET
			)
			# This loop runs only while rebuilding the cached graph projection. If a
			# wider v7 graph exceeds the draw budget, it keeps every route and expresses
			# the same paths with wider dot spacing instead of clipping connections.
			for _budget_attempt in range(4):
				dotted_edges = TowerAscentMapPathGeometry.attach_dots(
					curved_edges,
					dot_gap,
					art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_OUTER_RADIUS_ART_RATIO,
					art_size * TowerAscentTuning.TEMP_MAP_PATH_DOT_INNER_RADIUS_ART_RATIO,
					TowerAscentTuning.TEMP_MAP_PATH_DOT_CIRCLE_SEGMENTS
				)
				var draw_call_count := TowerAscentMapPathGeometry.dot_count(dotted_edges) * 2
				if draw_call_count <= route_draw_call_budget:
					break
				dot_gap *= maxf(
					1.05,
					float(draw_call_count) / float(route_draw_call_budget)
				)
			MetaPerf.finish("geometry.dots", geometry_start)
			_fullscreen_geometry_prewarm["dots"] = dotted_edges
			_fullscreen_geometry_prewarm["dot_gap"] = dot_gap
			_fullscreen_geometry_prewarm["brushes"] = [] as Array[Dictionary]
			if allow_yield:
				return {}
		var dotted_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["dots"]
		var dot_gap := float(_fullscreen_geometry_prewarm["dot_gap"])
		var projected_edges: Array[Dictionary] = _fullscreen_geometry_prewarm["brushes"]
		var geometry_start := MetaPerf.begin()
		var edge_end := mini(dotted_edges.size(), projected_edges.size() + 8) if allow_yield else dotted_edges.size()
		for edge_index in range(projected_edges.size(), edge_end):
			projected_edges.append_array(_attach_route_brush_strips([dotted_edges[edge_index]], map_scale))
		MetaPerf.finish("geometry.brush_strips", geometry_start)
		if projected_edges.size() < dotted_edges.size():
			return {}
		_fullscreen_geometry_prewarm.clear()
		prepared_geometry = {"edges": projected_edges, "dot_gap": dot_gap}
		if _route_geometry_cache.size() >= 2:
			_route_geometry_cache.clear()
		_route_geometry_cache[geometry_key] = prepared_geometry
		_route_geometry_build_count += 1
	else:
		_route_geometry_hit_count += 1
	var projected_edges: Array[Dictionary] = prepared_geometry["edges"]
	var dot_gap := float(prepared_geometry["dot_gap"])
	var active_projected_nodes: Array[Dictionary] = []
	var active_position_by_id: Dictionary = {}
	for node in projected_nodes:
		if not bool(node.get("overview_active_phase", true)):
			continue
		active_projected_nodes.append(node)
		var active_node_id := str(node.get("id", ""))
		active_position_by_id[active_node_id] = node.get("world_position", Vector2.ZERO)
	var active_projected_edges: Array[Dictionary] = []
	for edge in projected_edges:
		if (
			active_position_by_id.has(str(edge.get("from", "")))
			and active_position_by_id.has(str(edge.get("to", "")))
		):
			active_projected_edges.append(edge)
	_path_cache_build_count += 1
	_path_cached_dot_count = TowerAscentMapPathGeometry.dot_count(projected_edges)
	_path_cached_dot_gap = dot_gap
	_path_cached_brush_segment_count = _route_brush_segment_count(projected_edges)
	var segment_y_bounds: Dictionary = {}
	for node in projected_nodes:
		var segment_floor := int(node.get("segment_floor", node.get("floor", 0)))
		if segment_floor <= 0:
			continue
		var node_y := float((node.get("world_position", Vector2.ZERO) as Vector2).y)
		var y_bounds: Vector2 = segment_y_bounds.get(
			segment_floor,
			Vector2(node_y, node_y)
		)
		y_bounds.x = minf(y_bounds.x, node_y)
		y_bounds.y = maxf(y_bounds.y, node_y)
		segment_y_bounds[segment_floor] = y_bounds
	var floor_bands: Array[Dictionary] = []
	for floor_variant in base.get("floors", []):
		if not (floor_variant is Dictionary):
			continue
		var floor_data := floor_variant as Dictionary
		var rows: Array = floor_data.get("rows", [])
		if rows.is_empty() or not (rows[rows.size() - 1] is Dictionary):
			continue
		var gate_ids: Array = (rows[rows.size() - 1] as Dictionary).get("node_ids", [])
		if gate_ids.is_empty() or not position_by_id.has(str(gate_ids[0])):
			continue
		var floor_number := int(floor_data.get("floor", 0))
		var band_y := float((position_by_id[str(gate_ids[0])] as Vector2).y)
		var segment_bounds: Vector2 = segment_y_bounds.get(
			floor_number,
			Vector2(band_y, band_y)
		)
		# Segment ownership is half-open at the midpoint between adjacent
		# rows. A normal two-row floor remains one native 320px band, while
		# the expanded first-floor segment grows from its actual row extent.
		var band_rect := Rect2(
			world_rect.position.x,
			segment_bounds.x - scaled_row_pitch * 0.5,
			scaled_tile_size.x,
			segment_bounds.y - segment_bounds.x + scaled_row_pitch
		)
		floor_bands.append({
			"floor": floor_number,
			"segment_floor": floor_number,
			"realm_kind": str(floor_data.get(
				"realm_kind",
				base.get("realm_kind", "human_realm")
			)),
			"overview_active_phase": bool(floor_data.get(
				"overview_active_phase",
				true
			)),
			"y": band_y,
			# `rect` remains the approved 692:320 art tile contract.
			# `segment_rect` is the authoritative half-open ownership band and
			# may span multiple native tiles when a floor gains more rows.
			"rect": Rect2(
				world_rect.position.x,
				band_y - scaled_tile_size.y * 0.5,
				scaled_tile_size.x,
				scaled_tile_size.y
			),
			"segment_rect": band_rect,
		})
	var active_floor_bands: Array[Dictionary] = []
	var active_camera_world_rect := Rect2()
	var has_active_camera_world_rect := false
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		if not bool(band.get("overview_active_phase", true)):
			continue
		active_floor_bands.append(band)
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2()))
		active_camera_world_rect = (
			active_camera_world_rect.merge(band_rect)
			if has_active_camera_world_rect
			else band_rect
		)
		has_active_camera_world_rect = true
	var scroll_background := build_scroll_background_model(
		active_floor_bands,
		world_rect,
		str(base.get("realm_kind", "human_realm")),
		base.get("map_scroll_assets", {}),
		scaled_tile_size
	)
	var overview_scroll_background := build_scroll_background_model(
		floor_bands,
		world_rect,
		str(base.get("realm_kind", "human_realm")),
		base.get("map_scroll_assets", {}),
		scaled_tile_size
	)
	# The node layout keeps the established safe gutters, while the camera and
	# scroll artwork own the whole screen. `world_rect` is the exact opaque
	# map-art extent, so clamping against it cannot reveal the paper panel when a
	# cover crop tracks near an edge.
	var camera_view_rect := viewport_rect
	var fit_all_camera_world_rect: Rect2 = overview_scroll_background.get(
		"world_rect",
		Rect2(
			Vector2(world_rect.position.x, world_rect.position.y - scaled_tile_size.y * 0.5),
			Vector2(world_rect.size.x, world_rect.size.y + scaled_tile_size.y)
		)
	)
	var camera_world_rect: Rect2 = scroll_background.get(
		"world_rect",
		active_camera_world_rect
		if has_active_camera_world_rect
		else fit_all_camera_world_rect
	)
	var minimum_cover_zoom := TowerAscentMapCameraModel.minimum_cover_zoom(
		camera_view_rect,
		camera_world_rect
	)
	var minimum_fit_all_zoom := TowerAscentMapCameraModel.minimum_fit_all_zoom(
		camera_view_rect,
		fit_all_camera_world_rect
	)
	var preferred_camera_zoom := maxf(
		minimum_cover_zoom,
		TowerAscentTuning.TEMP_MAP_CAMERA_ZOOM if not fit_content_width else 1.0
	)
	var cloud_layer_model := _map_cloud_layer.build(
		projected_nodes,
		fit_all_camera_world_rect,
		int(base.get("map_seed", 0)),
		art_size,
		base.get("map_scroll_assets", {}),
		map_scale
	)
	return {
		"viewport_rect": viewport_rect,
		"panel_rect": panel_rect,
		"safe_content_bounds": safe_content_bounds,
		"content_rect": content_rect,
		"world_rect": world_rect,
		"camera_view_rect": camera_view_rect,
		"camera_world_rect": camera_world_rect,
		"fit_all_camera_world_rect": fit_all_camera_world_rect,
		"minimum_cover_zoom": minimum_cover_zoom,
		"minimum_fit_all_zoom": minimum_fit_all_zoom,
		"preferred_camera_zoom": preferred_camera_zoom,
		"cloud_layer": cloud_layer_model,
		"map_scale": map_scale,
		"plaque_size": MAP_SCROLL_PLAQUE_SIZE * map_scale,
		"nodes": active_projected_nodes,
		"edges": active_projected_edges,
		"floor_bands": active_floor_bands,
		"overview_nodes": projected_nodes,
		"overview_edges": projected_edges,
		"overview_floor_bands": floor_bands,
		"scroll_background": scroll_background,
		"overview_scroll_background": overview_scroll_background,
		"map_scroll_assets": base.get("map_scroll_assets", {}),
		"position_by_id": active_position_by_id,
		"overview_position_by_id": position_by_id,
		"node_by_id": projected_node_by_id,
		"node_hit_cell_size": node_hit_cell_size,
		"node_hit_ids_by_cell": node_hit_ids_by_cell,
		"art_size": art_size,
		"map_seed": int(base.get("map_seed", 0)),
		"phase": base.get("phase", {}),
		"realm_kind": str(base.get("realm_kind", "human_realm")),
		"locked_phase_hints": base.get("locked_phase_hints", []),
		"full_tower_overview": bool(base.get("full_tower_overview", false)),
	}


func _build_fullscreen_transition_marker(
	flow: Object,
	base: Dictionary,
	world_rect: Rect2,
	position_by_id: Dictionary,
	edges_value: Variant
) -> Dictionary:
	if str(flow.get_phase_name()) != "MAP_TRANSITION":
		return {}
	var source_id := str(flow.get_route_source_node_id())
	var target_id := str(base.get("selected_target_id", ""))
	var target_position: Vector2 = position_by_id.get(
		target_id,
		world_rect.position + Vector2(world_rect.size.x * 0.5, world_rect.size.y * 0.12)
	)
	var visual_model: Dictionary = (
		flow.get_map_transition_visual_model()
		if flow.has_method("get_map_transition_visual_model")
		else {"travel_progress": flow.get_map_transition_progress(), "marker_scale": 1.0, "marker_alpha": 1.0}
	)
	var route_edge: Dictionary = {}
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := edge_variant as Dictionary
		if str(edge.get("from", "")) == source_id and str(edge.get("to", "")) == target_id:
			route_edge = edge
			break
	var travel_progress := float(visual_model.get("travel_progress", 0.0))
	var from_position: Vector2 = position_by_id.get(
		source_id,
		Vector2(world_rect.get_center().x, world_rect.end.y)
	)
	var world_position := (
		TowerAscentMapPathGeometry.sample_travel_position(route_edge, travel_progress)
		if not route_edge.is_empty()
		else from_position.lerp(target_position, travel_progress)
	)
	var facing_probe := (
		TowerAscentMapPathGeometry.sample_travel_position(
			route_edge,
			minf(1.0, travel_progress + 0.015)
		)
		if not route_edge.is_empty()
		else target_position
	)
	return {
		"from_position": from_position,
		"to_position": target_position,
		"world_position": world_position,
		"facing_right": facing_probe.x >= world_position.x,
		"progress": travel_progress,
		"scale": float(visual_model.get("marker_scale", 1.0)),
		"alpha": float(visual_model.get("marker_alpha", 1.0)),
		"camera_zoom_multiplier": float(
			visual_model.get("camera_zoom_multiplier", 1.0)
		),
		"camera_zoom_progress": float(
			visual_model.get("camera_zoom_progress", 0.0)
		),
		"segment": str(visual_model.get("segment", "")),
		"phase_entry": bool(flow.is_phase_entry_transition()),
	}


func get_node_art_asset_paths() -> Array[String]:
	var result: Array[String] = []
	for path_value in NODE_ART_PATHS.values():
		var path := str(path_value)
		if not result.has(path):
			result.append(path)
	return result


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


func get_map_icon_cache_debug_state() -> Dictionary:
	var state: Dictionary = _map_iconography.get_debug_state()
	state["bitmap_draw_count_by_kind"] = (
		_map_icon_bitmap_draw_count_by_kind.duplicate(true)
	)
	state["fallback_draw_count_by_kind"] = (
		_map_icon_fallback_draw_count_by_kind.duplicate(true)
	)
	return state


func get_noncombat_background_draw_debug_state() -> Dictionary:
	return {
		"bitmap_draw_count_by_kind": _noncombat_bitmap_draw_count_by_kind.duplicate(true),
		"procedural_draw_count_by_kind": (
			_noncombat_procedural_draw_count_by_kind.duplicate(true)
		),
	}


func get_last_rpg_dialogue_draw_receipt() -> Dictionary:
	return _last_rpg_dialogue_draw_receipt.duplicate(true)


func get_last_campfire_button_draw_receipts() -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	for receipt: Dictionary in _last_campfire_button_draw_receipts:
		receipts.append(receipt.duplicate(true))
	return receipts


func get_last_campfire_art_draw_receipt() -> Dictionary:
	return _last_campfire_art_draw_receipt.duplicate(true)


func get_last_node_modal_button_draw_receipts() -> Array[Dictionary]:
	return _last_node_modal_button_draw_receipts.duplicate(true)


func get_last_scripted_event_question_layout() -> Dictionary:
	return _last_scripted_event_question_layout.duplicate(true)


func set_guardian_spring_capsule_draw_observer_for_tests(observer: Callable) -> void:
	_guardian_spring_capsule_draw_observer_for_tests = observer


static func _rpg_dialogue_chrome_bundle(render_context: Dictionary) -> Dictionary:
	var bundle_value: Variant = render_context.get("rpg_dialogue_chrome_assets", {})
	return bundle_value as Dictionary if bundle_value is Dictionary else {}


func clear_map_icon_cache() -> void:
	_map_iconography.clear_cache()
	_map_icon_bitmap_draw_count_by_kind.clear()
	_map_icon_fallback_draw_count_by_kind.clear()


func invalidate_map_icon_node_cache(node_id: String = "") -> void:
	_map_iconography.invalidate_boss_node_cache(node_id)


func get_last_fullscreen_camera_offset() -> Vector2:
	if _last_fullscreen_model.is_empty():
		return Vector2.ZERO
	var camera: Dictionary = _last_fullscreen_model.get("camera", {})
	return camera.get("offset", Vector2.ZERO)


func get_last_fullscreen_camera_model() -> Dictionary:
	if _last_fullscreen_model.is_empty():
		return {}
	var camera_value: Variant = _last_fullscreen_model.get("camera", {})
	return (camera_value as Dictionary).duplicate(true) if camera_value is Dictionary else {}


func resolve_fullscreen_node_id_at_screen_position(
	screen_position: Vector2
) -> String:
	if _last_fullscreen_model.is_empty():
		return ""
	var view_rect: Rect2 = _last_fullscreen_model.get("camera_view_rect", Rect2())
	if not view_rect.has_point(screen_position):
		return ""
	var camera: Dictionary = _last_fullscreen_model.get("camera", {})
	var zoom := _camera_render_zoom(camera)
	var offset: Vector2 = camera.get("offset", Vector2.ZERO)
	var world_position := (screen_position - offset) / zoom
	var cell_size := float(_last_fullscreen_model.get("node_hit_cell_size", 0.0))
	if cell_size <= 0.0:
		return ""
	var cell := Vector2i(
		floori(world_position.x / cell_size),
		floori(world_position.y / cell_size)
	)
	var hit_index: Dictionary = _last_fullscreen_model.get(
		"node_hit_ids_by_cell",
		{}
	)
	if not hit_index.has(cell):
		return ""
	var node_by_id: Dictionary = _last_fullscreen_model.get("node_by_id", {})
	var nearest_node_id := ""
	var nearest_distance_squared := INF
	for node_id_value in hit_index[cell] as Array:
		var node_id := str(node_id_value)
		var node_value: Variant = node_by_id.get(node_id, null)
		if not (node_value is Dictionary):
			continue
		var world_art_rect: Rect2 = (node_value as Dictionary).get(
			"world_art_rect",
			Rect2()
		)
		if not world_art_rect.has_point(world_position):
			continue
		var distance_squared := world_art_rect.get_center().distance_squared_to(
			world_position
		)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			nearest_node_id = node_id
	return nearest_node_id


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
		surround_color_for_realm(realm_kind)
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
		var brush_asset_key := resolve_route_brush_asset_key(
			edge,
			model.get("route_history", []),
			model.get("active_candidate_ids", []),
			str(model.get("current_node_id", ""))
		)
		if not should_draw_route_edge_in_view(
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
				_route_brush_quads_for_asset(edge, brush_asset_key),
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
	var header_offset := panel_rect.position
	var reserved_bottom := float(walker_model.get("top_bar_reserved_bottom", 0.0))
	if reserved_bottom > 0.0:
		# Keep the map/camera fixed; only its two header lines clear the live band.
		header_offset.y = maxf(header_offset.y, reserved_bottom + 12.0 + font.get_ascent(30) - 48.0)
	canvas.draw_string(
		font,
		header_offset + Vector2(34.0, 48.0),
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
		header_offset + Vector2(34.0, 72.0),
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
			"%dF" % int(band.get("floor", 0)),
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
				"%dF" % int(band.get("floor", 0)),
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
			244.0, _node_modal_text_size(ThemeDB.fallback_font, hint_text, 13).x + 24.0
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


# 모션 앵커는 D 의 레이아웃에서만 나온다. 크롬이 그리지 않는 프레임
# (비활성 / 알파 0 / 자산 미로드) 에서는 빈 사전을 돌려 모션도 함께 쉰다.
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
	var render_model := build_render_model(flow)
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


func build_render_model(flow: Object) -> Dictionary:
	if flow == null:
		return {}
	var revision := int(flow.get_map_render_revision()) if flow.has_method("get_map_render_revision") else 0
	var phase_index := int(flow.get_active_graph_phase_index()) if flow.has_method("get_active_graph_phase_index") else 0
	var graph_key := "%d:%d:%d" % [flow.get_instance_id(), phase_index, revision]
	if graph_key != _cached_graph_key:
		_map_iconography.invalidate_boss_node_cache()
		var nodes: Array = flow.get_graph_nodes() if flow.has_method("get_graph_nodes") else []
		if nodes.is_empty():
			return {}
		var phase: Dictionary = (
			flow.peek_active_graph_phase()
			if flow.has_method("peek_active_graph_phase")
			else flow.get_active_graph_phase()
			if flow.has_method("get_active_graph_phase")
			else {}
		)
		_cached_graph_key = graph_key
		_cached_render_model = {
			"floors": flow.get_graph_floors() if flow.has_method("get_graph_floors") else [],
			"nodes": nodes,
			"edges": flow.get_graph_edges() if flow.has_method("get_graph_edges") else [],
			"phase": phase,
			"realm_kind": str(phase.get("realm_kind", "human_realm")),
			"locked_phase_hints": phase.get("locked_phase_hints", []),
			"map_seed": flow.get_map_seed() if flow.has_method("get_map_seed") else 0,
			"map_scroll_assets": _collect_map_scroll_asset_resolutions(flow),
		}
		_cached_render_model["legacy_route_edges"] = _build_legacy_route_edges(
			_cached_render_model.get("edges", []),
			nodes
		)
		_cached_render_model["legacy_scroll_background"] = build_scroll_background_model(
			_build_legacy_floor_band_markers(
				_cached_render_model.get("floors", []),
				nodes
			),
			MAP_RECT,
			str(_cached_render_model.get("realm_kind", "human_realm")),
			_cached_render_model.get("map_scroll_assets", {})
		)
		_cached_fullscreen_key = ""
		_cached_fullscreen_model.clear()
		_graph_cache_build_count += 1
	var result := _cached_render_model.duplicate(false)
	result["active_candidate_ids"] = flow.get_route_target_ids() if flow.has_method("get_route_target_ids") else []
	result["current_node_id"] = str(flow.get_current_node_id()) if flow.has_method("get_current_node_id") else ""
	result["selected_target_id"] = str(flow.get_selected_target_id()) if flow.has_method("get_selected_target_id") else ""
	result["route_history"] = flow.get_route_history() if flow.has_method("get_route_history") else []
	return result


func build_scroll_background_model(
	floor_bands_value: Variant,
	world_rect: Rect2,
	realm_kind: String,
	resolution_by_key_value: Variant,
	tile_size: Vector2 = MAP_SCROLL_TILE_SIZE
) -> Dictionary:
	if world_rect.size.x <= 0.0 or world_rect.size.y <= 0.0:
		return {"ready": false, "reason": "invalid_world_rect", "tiles": []}
	var floor_bands: Array = floor_bands_value.duplicate(true) if floor_bands_value is Array else []
	if floor_bands.is_empty():
		return {"ready": false, "reason": "missing_floor_bands", "tiles": []}
	floor_bands.sort_custom(func(a: Variant, b: Variant) -> bool:
		return float((a as Dictionary).get("y", 0.0)) < float((b as Dictionary).get("y", 0.0))
	)
	var resolution_by_key: Dictionary = (
		resolution_by_key_value as Dictionary
		if resolution_by_key_value is Dictionary
		else {}
	)
	var paper_resolution: Dictionary = resolution_by_key.get(
		TowerMapScrollAssetCatalog.COMMON_HANJI_PAPER,
		{}
	)
	var paper_texture := paper_resolution.get("texture", null) as Texture2D
	if not bool(paper_resolution.get("ready", false)) or paper_texture == null:
		return {"ready": false, "reason": "paper_unavailable", "tiles": []}
	var tiles: Array[Dictionary] = []
	var draw_chunks: Array[Dictionary] = []
	var seam_overlap_world_px := (
		MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX
		* tile_size.y
		/ MAP_SCROLL_TILE_SIZE.y
	)
	var previous_asset_key := ""
	for index in range(floor_bands.size()):
		var band := floor_bands[index] as Dictionary
		var floor_number := int(band.get("segment_floor", band.get("floor", 0)))
		var band_realm_kind := str(band.get("realm_kind", realm_kind))
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2(
			Vector2(
				world_rect.position.x,
				float(band.get("y", world_rect.get_center().y)) - tile_size.y * 0.5
			),
			tile_size
		)))
		if not band_rect.has_area():
			continue
		# Variant ownership is per rendered floor, not per native-size draw
		# chunk. Expanded three-row floors need one full chunk plus a cropped
		# half chunk, but both chunks must repeat the floor's selected artwork;
		# otherwise the trailing chunk perturbs the next floor's selection.
		var asset_key := TowerMapScrollAssetCatalog.resolve_band_asset_key(
			band_realm_kind,
			floor_number,
			previous_asset_key
		)
		var resolution: Dictionary = resolution_by_key.get(asset_key, {})
		var texture := resolution.get("texture", null) as Texture2D
		if not bool(resolution.get("ready", false)) or texture == null:
			return {
				"ready": false,
				"reason": "band_unavailable",
				"missing_asset_key": asset_key,
				"tiles": [],
			}
		var repeat_texture := resolution.get("repeat_texture", null) as CanvasTexture
		if (
			repeat_texture == null
			or repeat_texture.diffuse_texture != texture
			or repeat_texture.texture_repeat != CanvasItem.TEXTURE_REPEAT_ENABLED
		):
			return {
				"ready": false,
				"reason": "band_repeat_texture_unavailable",
				"missing_asset_key": asset_key,
				"tiles": [],
			}
		var chunk_y := band_rect.position.y
		while chunk_y < band_rect.end.y - 0.001:
			var chunk_height := minf(tile_size.y, band_rect.end.y - chunk_y)
			var paper_rect := Rect2(
				Vector2(world_rect.position.x, chunk_y),
				Vector2(tile_size.x, chunk_height)
			)
			var seam_kind := "map_top"
			var alpha_ramp_world_px := 0.0
			var body_source_phase_world_px := 0.0
			if not draw_chunks.is_empty():
				var previous_chunk := draw_chunks[-1] as Dictionary
				var previous_chunk_key := str(previous_chunk.get("asset_key", ""))
				if previous_chunk_key == asset_key:
					seam_kind = "same_asset_butt"
					var previous_paper_rect: Rect2 = previous_chunk.get(
						"paper_rect",
						Rect2()
					)
					body_source_phase_world_px = fposmod(
						float(previous_chunk.get("body_source_phase_world_px", 0.0))
							+ previous_paper_rect.size.y,
						tile_size.y
					)
				else:
					seam_kind = "cross_asset_forward"
					alpha_ramp_world_px = minf(
						seam_overlap_world_px,
						chunk_height * 0.25
					)
					body_source_phase_world_px = alpha_ramp_world_px
			var paper_source_rect := Rect2(
				Vector2.ZERO,
				Vector2(1.0, chunk_height / tile_size.y)
			)
			# A different-art entry consumes [0, r]. The full native-scale body then
			# starts at r and wraps vertically, so it never rewinds or needs a tail.
			# Same-art chunks carry the preceding modulo phase and meet as a butt joint.
			var normalized_source_rect := Rect2(
				Vector2(0.0, body_source_phase_world_px / tile_size.y),
				paper_source_rect.size
			)
			var seam_entry_rect := Rect2()
			var seam_entry_source_rect := Rect2()
			if seam_kind == "cross_asset_forward":
				var normalized_ramp := alpha_ramp_world_px / tile_size.y
				seam_entry_rect = Rect2(
					Vector2(world_rect.position.x, paper_rect.position.y - alpha_ramp_world_px),
					Vector2(tile_size.x, alpha_ramp_world_px)
				)
				seam_entry_source_rect = Rect2(
					Vector2.ZERO,
					Vector2(1.0, normalized_ramp)
				)
			draw_chunks.append({
				"floor": floor_number,
				"realm_kind": band_realm_kind,
				"asset_key": asset_key,
				"paper_rect": paper_rect,
				"paper_source_rect": paper_source_rect,
				"rect": paper_rect,
				"seam_kind": seam_kind,
				"alpha_ramp_world_px": alpha_ramp_world_px,
				"forward_dissolve_world_px": alpha_ramp_world_px,
				"source_edge_guard_world_px": 0.0,
				"body_source_phase_world_px": body_source_phase_world_px,
				"normalized_source_rect": normalized_source_rect,
				"seam_entry_rect": seam_entry_rect,
				"seam_entry_source_rect": seam_entry_source_rect,
				"paper_texture": paper_texture,
				"source_texture": texture,
				"texture": repeat_texture,
			})
			chunk_y += chunk_height
		previous_asset_key = asset_key
		tiles.append({
			"floor": floor_number,
			"realm_kind": band_realm_kind,
			"asset_key": asset_key,
			# `tiles` remains the one-approved-art-per-floor contract used
			# by content-scale seals. Rendering consumes draw_chunks so an
			# expanded segment repeats/crops art instead of stretching it.
			"rect": Rect2(
				Vector2(
					world_rect.position.x,
					float(band.get("y", band_rect.get_center().y))
						- tile_size.y * 0.5
				),
				tile_size
			),
			"band_rect": band_rect,
			"paper_texture": paper_texture,
			"texture": texture,
		})
	if tiles.is_empty() or draw_chunks.is_empty():
		return {"ready": false, "reason": "missing_band_tiles", "tiles": []}
	var first_tile_rect: Rect2 = (draw_chunks[0] as Dictionary).get("paper_rect", Rect2())
	var last_tile_rect: Rect2 = (draw_chunks[-1] as Dictionary).get("paper_rect", Rect2())
	var tile_world_rect := Rect2(
		Vector2(world_rect.position.x, first_tile_rect.position.y),
		Vector2(tile_size.x, last_tile_rect.end.y - first_tile_rect.position.y)
	)
	return {
		"ready": true,
		"reason": "approved_tiles_ready",
		"world_rect": tile_world_rect,
		"realm_kind": realm_kind,
		"tiles": tiles,
		"draw_chunks": draw_chunks,
		# One native paper draw and one phase-mapped art draw per existing chunk.
		"draw_call_count": draw_chunks.size() * 2,
	}


func get_map_scroll_band_seam_overlap_world_px() -> float:
	return MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX


func get_map_scroll_band_source_edge_guard_world_px() -> float:
	return MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX


func resolve_segment_floor_for_world_y(
	floor_bands_value: Variant,
	world_y: float
) -> int:
	var floor_bands: Array = (
		floor_bands_value as Array
		if floor_bands_value is Array
		else []
	)
	var boundary_epsilon := 0.01
	var maximum_bottom := -INF
	for band_variant in floor_bands:
		if band_variant is Dictionary:
			var band_rect: Rect2 = (band_variant as Dictionary).get(
				"segment_rect",
				(band_variant as Dictionary).get("rect", Rect2())
			)
			maximum_bottom = maxf(maximum_bottom, band_rect.end.y)
	for band_variant in floor_bands:
		if not (band_variant is Dictionary):
			continue
		var band := band_variant as Dictionary
		var band_rect: Rect2 = band.get("segment_rect", band.get("rect", Rect2()))
		if not band_rect.has_area():
			continue
		var inside_half_open := (
			world_y >= band_rect.position.y - boundary_epsilon
			and world_y < band_rect.end.y - boundary_epsilon
		)
		var closes_outer_bottom := (
			is_equal_approx(band_rect.end.y, maximum_bottom)
			and is_equal_approx(world_y, band_rect.end.y)
		)
		if inside_half_open or closes_outer_bottom:
			return int(band.get("segment_floor", band.get("floor", 0)))
	return 0


func _collect_map_scroll_asset_resolutions(flow: Object) -> Dictionary:
	var result: Dictionary = {}
	if flow == null or not flow.has_method("get_map_scroll_asset_resolution"):
		return result
	for asset_key in TowerMapScrollAssetCatalog.ASSET_SPECS.keys():
		result[str(asset_key)] = flow.get_map_scroll_asset_resolution(str(asset_key))
	return result


func _build_legacy_floor_band_markers(floors_value: Variant, nodes: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var floors: Array = floors_value if floors_value is Array else []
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
		result.append({
			"floor": int(floor_data.get("floor", 0)),
			"y": _find_node_position(nodes, str(gate_ids[0])).y,
		})
	return result


func _build_legacy_route_edges(edges_value: Variant, nodes: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := (edge_variant as Dictionary).duplicate(true)
		var from_position := _find_node_position(nodes, str(edge.get("from", "")))
		var to_position := _find_node_position(nodes, str(edge.get("to", "")))
		edge["from_position"] = from_position
		edge["to_position"] = to_position
		var route_points := PackedVector2Array([from_position, to_position])
		edge["brush_quads"] = build_route_brush_strip(route_points)
		edge["completed_brush_quads"] = build_completed_route_brush_strip(
			route_points
		)
		result.append(edge)
	return result


func resolve_route_brush_asset_key(
	edge: Dictionary,
	route_history_value: Variant,
	active_candidate_ids_value: Variant,
	current_node_id: String
) -> String:
	var from_id := str(edge.get("from", ""))
	var to_id := str(edge.get("to", ""))
	var route_history: Array = route_history_value if route_history_value is Array else []
	for route_variant in route_history:
		if not (route_variant is Dictionary):
			continue
		var route := route_variant as Dictionary
		if str(route.get("from", "")) == from_id and str(route.get("to", "")) == to_id:
			return TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD
	var active_candidate_ids: Array = (
		active_candidate_ids_value
		if active_candidate_ids_value is Array
		else []
	)
	if from_id == current_node_id and active_candidate_ids.has(to_id):
		return TowerMapScrollAssetCatalog.ROUTE_BRUSH_AVAILABLE
	return TowerMapScrollAssetCatalog.ROUTE_BRUSH_UNSELECTED


func should_draw_route_edge_in_view(
	edge: Dictionary,
	asset_key: String,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> bool:
	if asset_key == TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD:
		return true
	var from_screen := _camera_world_to_screen(
		camera_model,
		edge.get("from_position", Vector2.ZERO) as Vector2
	)
	var to_screen := _camera_world_to_screen(
		camera_model,
		edge.get("to_position", Vector2.ZERO) as Vector2
	)
	return _segment_intersects_rect(from_screen, to_screen, clip_rect)


func _segment_intersects_rect(from_pos: Vector2, to_pos: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from_pos) or rect.has_point(to_pos):
		return true
	var top_left: Vector2 = rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right: Vector2 = rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	return (
		Geometry2D.segment_intersects_segment(from_pos, to_pos, top_left, top_right) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, top_right, bottom_right) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, bottom_right, bottom_left) != null
		or Geometry2D.segment_intersects_segment(from_pos, to_pos, bottom_left, top_left) != null
	)


func build_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var cumulative_distances := PackedFloat32Array([0.0])
	var total_distance := 0.0
	for index in range(1, points.size()):
		total_distance += points[index - 1].distance_to(points[index])
		cumulative_distances.append(total_distance)
	if total_distance <= 0.001:
		return result
	var safe_scale := maxf(0.001, map_scale)
	var target_width := MAP_SCROLL_ROUTE_BRUSH_WIDTH * safe_scale
	var tile_length := MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH * safe_scale
	var tile_stride := MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE * safe_scale
	var half_width := target_width * 0.5
	var tile_start_distance := 0.0
	var tile_index := 0
	while tile_start_distance < total_distance - 0.001:
		var tile_end_distance := minf(
			tile_start_distance + tile_length,
			total_distance
		)
		var start_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			tile_start_distance
		)
		var end_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			tile_end_distance
		)
		var path_direction := (end_point - start_point).normalized()
		if not path_direction.is_zero_approx():
			var path_normal := Vector2(-path_direction.y, path_direction.x)
			var quad := PackedVector2Array([
				start_point - path_normal * half_width,
				start_point + path_normal * half_width,
				end_point + path_normal * half_width,
				end_point - path_normal * half_width,
			])
			var end_v := clampf(
				(tile_end_distance - tile_start_distance)
					/ tile_length,
				0.0,
				1.0
			)
			result.append({
				"points": quad,
				"uvs": PackedVector2Array([
					Vector2(0.0, 0.0),
					Vector2(1.0, 0.0),
					Vector2(1.0, end_v),
					Vector2(0.0, end_v),
				]),
				"bounds": _packed_points_bounds(quad),
				"world_length": tile_end_distance - tile_start_distance,
				"target_width": target_width,
				"tile_index": tile_index,
				"tile_start_distance": tile_start_distance,
				"tile_stride": tile_stride,
				"path_direction": path_direction,
			})
		tile_start_distance += tile_stride
		tile_index += 1
	return result


func build_completed_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if points.size() < 2:
		return result
	var cumulative_distances := PackedFloat32Array([0.0])
	var total_distance := 0.0
	for index in range(1, points.size()):
		total_distance += points[index - 1].distance_to(points[index])
		cumulative_distances.append(total_distance)
	if total_distance <= 0.001:
		return result
	var break_distances := PackedFloat32Array([0.0])
	for index in range(1, cumulative_distances.size() - 1):
		break_distances.append(cumulative_distances[index])
	var safe_scale := maxf(0.001, map_scale)
	var target_width := MAP_SCROLL_ROUTE_BRUSH_WIDTH * safe_scale
	var tile_length := MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH * safe_scale
	var tile_boundary := tile_length
	while tile_boundary < total_distance - 0.001:
		break_distances.append(tile_boundary)
		tile_boundary += tile_length
	break_distances.append(total_distance)
	break_distances.sort()
	var half_width := target_width * 0.5
	for index in range(1, break_distances.size()):
		var start_distance := float(break_distances[index - 1])
		var end_distance := float(break_distances[index])
		if end_distance - start_distance <= 0.001:
			continue
		var start_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			start_distance
		)
		var end_point := _sample_polyline_at_distance(
			points,
			cumulative_distances,
			end_distance
		)
		var start_normal := _polyline_normal_at_distance(
			points,
			cumulative_distances,
			start_distance
		)
		var end_normal := _polyline_normal_at_distance(
			points,
			cumulative_distances,
			end_distance
		)
		var tile_start_distance := floorf(
			(start_distance + 0.001) / tile_length
		) * tile_length
		var start_v := clampf(
			(start_distance - tile_start_distance) / tile_length,
			0.0,
			1.0
		)
		var end_v := clampf(
			(end_distance - tile_start_distance) / tile_length,
			0.0,
			1.0
		)
		if is_zero_approx(end_v) or end_distance >= tile_start_distance + tile_length - 0.001:
			end_v = 1.0
		var quad := PackedVector2Array([
			start_point - start_normal * half_width,
			start_point + start_normal * half_width,
			end_point + end_normal * half_width,
			end_point - end_normal * half_width,
		])
		result.append({
			"points": quad,
			"uvs": PackedVector2Array([
				Vector2(0.0, start_v),
				Vector2(1.0, start_v),
				Vector2(1.0, end_v),
				Vector2(0.0, end_v),
			]),
			"bounds": _packed_points_bounds(quad),
			"world_length": end_distance - start_distance,
			"target_width": target_width,
		})
	return result


func _sample_polyline_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	var safe_distance := clampf(distance, 0.0, float(cumulative_distances[-1]))
	for index in range(1, cumulative_distances.size()):
		var segment_end := float(cumulative_distances[index])
		if safe_distance > segment_end and index < cumulative_distances.size() - 1:
			continue
		var segment_start := float(cumulative_distances[index - 1])
		var segment_length := maxf(0.001, segment_end - segment_start)
		return points[index - 1].lerp(
			points[index],
			clampf((safe_distance - segment_start) / segment_length, 0.0, 1.0)
		)
	return points[-1]


func _polyline_normal_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	var total_distance := float(cumulative_distances[-1])
	var sample_radius := minf(1.0, total_distance * 0.01)
	var before := _sample_polyline_at_distance(
		points,
		cumulative_distances,
		maxf(0.0, distance - sample_radius)
	)
	var after := _sample_polyline_at_distance(
		points,
		cumulative_distances,
		minf(total_distance, distance + sample_radius)
	)
	var tangent := (after - before).normalized()
	if tangent.is_zero_approx():
		tangent = Vector2.UP
	return Vector2(-tangent.y, tangent.x)


func _attach_route_brush_strips(
	edges_value: Variant,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if not (edge_variant is Dictionary):
			continue
		var edge := (edge_variant as Dictionary).duplicate(true)
		var points: PackedVector2Array = edge.get("path_points", PackedVector2Array())
		edge["brush_quads"] = build_route_brush_strip(points, map_scale)
		edge["completed_brush_quads"] = build_completed_route_brush_strip(
			points,
			map_scale
		)
		result.append(edge)
	return result


func _route_brush_quads_for_asset(edge: Dictionary, asset_key: String) -> Array:
	if asset_key == TowerMapScrollAssetCatalog.ROUTE_BRUSH_COMPLETED_GOLD:
		var completed_value: Variant = edge.get("completed_brush_quads", [])
		return completed_value if completed_value is Array else []
	var dense_value: Variant = edge.get("brush_quads", [])
	return dense_value if dense_value is Array else []


func _route_brush_segment_count(edges_value: Variant) -> int:
	var count := 0
	var edges: Array = edges_value if edges_value is Array else []
	for edge_variant in edges:
		if edge_variant is Dictionary:
			count += ((edge_variant as Dictionary).get("brush_quads", []) as Array).size()
	return count


func _packed_points_bounds(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2()
	var minimum := points[0]
	var maximum := points[0]
	for point in points:
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	return Rect2(minimum, maximum - minimum)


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
		if not _packed_points_bounds(screen_points).intersects(clip_rect):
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


func get_render_cache_debug_state() -> Dictionary:
	var cloud_model: Dictionary = _cached_fullscreen_model.get("cloud_layer", {})
	var cloud_draw_calls := int(cloud_model.get("draw_call_count", 0))
	return {
		"graph_key": _cached_graph_key,
		"route_geometry_build_count": _route_geometry_build_count,
		"route_geometry_hit_count": _route_geometry_hit_count,
		"route_geometry_entries": _route_geometry_cache.size(),
		"graph_build_count": _graph_cache_build_count,
		"fullscreen_key": _cached_fullscreen_key,
		"fullscreen_build_count": _fullscreen_cache_build_count,
		"path_build_count": _path_cache_build_count,
		"path_dot_count": _path_cached_dot_count,
		"path_dot_gap": _path_cached_dot_gap,
		"path_draw_call_budget": _path_cached_dot_count * 2,
		"cloud_draw_call_budget": cloud_draw_calls,
		"floor_title_bitmap_draw_call_budget": FloorTitleChrome.BITMAP_DRAW_BUDGET,
		"total_map_draw_call_budget": _path_cached_dot_count * 2 + cloud_draw_calls + FloorTitleChrome.BITMAP_DRAW_BUDGET,
		"path_brush_segment_count": _path_cached_brush_segment_count,
		"path_brush_draw_call_budget": _path_cached_brush_segment_count,
	}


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
	var render_model := build_render_model(flow)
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
		var brush_asset_key := resolve_route_brush_asset_key(
			edge,
			render_model.get("route_history", []),
			active_candidate_ids,
			current_node_id
		)
		if not should_draw_route_edge_in_view(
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
				_route_brush_quads_for_asset(edge, brush_asset_key),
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
			canvas.draw_string(font, Vector2(53.0, gate_position.y + 4.0), "%dF" % int(floor_data.get("floor", 0)), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 11, INK_SOFT)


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
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(number_column_x, baseline_y),
		"%dF" % floor_number,
		HORIZONTAL_ALIGNMENT_CENTER,
		number_column_width,
		font_size,
		INK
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


func _find_node_position(nodes: Array, node_id: String) -> Vector2:
	for node_variant in nodes:
		var node: Dictionary = node_variant
		if str(node.get("id", "")) == node_id:
			return _vector2(node.get("position", Vector2.ZERO))
	return Vector2.ZERO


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


func build_node_modal_backdrop_model(
	node_kind: String,
	viewport_rect: Rect2
) -> Dictionary:
	var kind := node_kind.strip_edges().to_lower()
	var palettes := {
		"shop": [Color("100f1d"), Color("2b1937"), Color("d99532")],
		"training": [Color("20150f"), Color("503125"), Color("d49b48")],
		"fallen_monk": [Color("11151b"), Color("2c3035"), Color("9e352d")],
		"guardian_spring": [Color("071c24"), Color("164c55"), Color("65c7ba")],
		"rest": [Color("08101f"), Color("192544"), Color("e5a94f")],
		"taiji_elder": [Color("080b13"), Color("2d3540"), Color("d8c77f")],
		"common_shell": [Color("17120f"), Color("3b2d24"), GOLD],
	}
	var scripted_descriptor: Dictionary = _scripted_event_catalog.get_descriptor_for_background(kind)
	if not scripted_descriptor.is_empty():
		var scripted_presentation_value: Variant = scripted_descriptor.get("presentation", {})
		var scripted_presentation: Dictionary = (
			scripted_presentation_value as Dictionary
			if scripted_presentation_value is Dictionary
			else {}
		)
		palettes[kind] = [
			Color(str(scripted_presentation.get("backdrop_top", "0b1017"))),
			Color(str(scripted_presentation.get("backdrop_bottom", "302b2a"))),
			Color(str(scripted_presentation.get("backdrop_accent", "c7aa70"))),
		]
	if not palettes.has(kind):
		kind = "common_shell"
	var palette: Array = palettes[kind]
	return {
		"kind": kind,
		"scripted_event": not scripted_descriptor.is_empty(),
		"rect": viewport_rect,
		"top_color": palette[0],
		"bottom_color": palette[1],
		"accent": palette[2],
	}


func _draw_node_modal_backdrop(
	canvas: CanvasItem,
	viewport_rect: Rect2,
	node_kind: String
) -> void:
	var model := build_node_modal_backdrop_model(node_kind, viewport_rect)
	var kind := str(model.get("kind", "common_shell"))
	var accent: Color = model.get("accent", GOLD)
	if kind == "shop" and viewport_rect.position == Vector2.ZERO:
		var room_scale := minf(
			viewport_rect.size.x / 1000.0,
			viewport_rect.size.y / 720.0
		)
		PlazaInteriorRoomRenderer.draw_room(
			canvas,
			ThemeDB.fallback_font,
			viewport_rect.size,
			maxf(0.1, room_scale),
			0.0,
			"shop",
			accent,
			null
		)
		return
	_draw_node_modal_gradient(canvas, model)
	if bool(model.get("scripted_event", false)):
		_draw_scripted_event_backdrop(canvas, viewport_rect, accent)
		return
	match kind:
		"training":
			_draw_training_backdrop(canvas, viewport_rect, accent)
		"fallen_monk":
			_draw_fallen_monk_backdrop(canvas, viewport_rect, accent)
		"guardian_spring":
			_draw_guardian_spring_backdrop(canvas, viewport_rect, accent)
		"rest":
			_draw_rest_backdrop(canvas, viewport_rect, accent)
		"taiji_elder":
			_draw_taiji_elder_backdrop(canvas, viewport_rect, accent)
		_:
			_draw_common_node_backdrop(canvas, viewport_rect, accent)


func _draw_node_modal_gradient(canvas: CanvasItem, model: Dictionary) -> void:
	var rect: Rect2 = model.get("rect", Rect2())
	var top_color: Color = model.get("top_color", Color.BLACK)
	var bottom_color: Color = model.get("bottom_color", Color.BLACK)
	for band_index in range(18):
		var progress := float(band_index) / 17.0
		var band_rect := Rect2(
			rect.position + Vector2(0.0, rect.size.y * progress),
			Vector2(rect.size.x, rect.size.y / 17.0 + 2.0)
		)
		canvas.draw_rect(band_rect, top_color.lerp(bottom_color, progress), true)


func _draw_training_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var horizon_y := rect.position.y + rect.size.y * 0.55
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.78, rect.size.y * 0.22),
		rect.size.y * 0.095,
		Color(accent, 0.24)
	)
	canvas.draw_rect(
		Rect2(Vector2(rect.position.x, horizon_y), Vector2(rect.size.x, rect.end.y - horizon_y)),
		Color("2b1d17"),
		true
	)
	for index in range(11):
		var y := lerpf(horizon_y, rect.end.y, float(index) / 10.0)
		canvas.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(accent, 0.12), 2.0)
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = rect.get_center().x + side * rect.size.x * 0.34
		canvas.draw_rect(Rect2(Vector2(x - 16.0, rect.position.y), Vector2(32.0, rect.size.y)), Color("3b2018"), true)
		canvas.draw_rect(Rect2(Vector2(x - 22.0, rect.position.y + rect.size.y * 0.16), Vector2(44.0, 16.0)), accent, true)


func _draw_fallen_monk_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.23, rect.size.y * 0.22),
		rect.size.y * 0.09,
		Color("b8b2a4")
	)
	for index in range(6):
		var x := rect.position.x + rect.size.x * (0.12 + float(index) * 0.15)
		var height := rect.size.y * (0.28 + float(index % 3) * 0.07)
		var ruin := Rect2(Vector2(x, rect.end.y - height), Vector2(rect.size.x * 0.065, height))
		canvas.draw_rect(ruin, Color("25282b"), true)
		canvas.draw_rect(ruin, Color(accent, 0.28), false, 2.0)
	for index in range(9):
		var rubble_center := rect.position + Vector2(
			rect.size.x * (0.08 + float(index) * 0.105),
			rect.size.y * (0.82 + float(index % 2) * 0.05)
		)
		canvas.draw_circle(rubble_center, rect.size.y * 0.018, Color("343539"))


func _draw_guardian_spring_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var water_rect := Rect2(
		rect.position + Vector2(0.0, rect.size.y * 0.48),
		Vector2(rect.size.x, rect.size.y * 0.52)
	)
	canvas.draw_rect(water_rect, Color("0b3540"), true)
	var spring_center := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.67)
	for index in range(8, 0, -1):
		canvas.draw_arc(
			spring_center,
			rect.size.y * (0.035 + float(index) * 0.035),
			0.0,
			TAU,
			64,
			Color(accent, 0.05 + float(8 - index) * 0.018),
			2.0
		)
	for index in range(7):
		var y := rect.position.y + rect.size.y * (0.20 + float(index) * 0.055)
		canvas.draw_arc(Vector2(rect.get_center().x, y), rect.size.x * 0.22, PI, TAU, 36, Color(0.82, 0.95, 0.91, 0.08), 7.0)


func _draw_rest_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	for index in range(36):
		var point := rect.position + Vector2(
			fposmod(float(index * 137), rect.size.x),
			fposmod(float(index * 71), rect.size.y * 0.56)
		)
		canvas.draw_circle(point, 1.5 + float(index % 3), Color(0.92, 0.88, 0.72, 0.34))
	var hill_points := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.70),
		rect.position + Vector2(rect.size.x * 0.28, rect.size.y * 0.58),
		rect.position + Vector2(rect.size.x * 0.52, rect.size.y * 0.74),
		rect.position + Vector2(rect.size.x * 0.76, rect.size.y * 0.61),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.72),
		rect.end,
	])
	canvas.draw_colored_polygon(hill_points, Color("111a24"))
	var fire_center := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.42)
	canvas.draw_circle(fire_center, rect.size.y * 0.09, Color(accent, 0.08))
	canvas.draw_circle(fire_center, rect.size.y * 0.035, Color(accent, 0.92))
	canvas.draw_circle(fire_center - Vector2(0.0, rect.size.y * 0.02), rect.size.y * 0.016, Color("fff1a6"))


func _draw_taiji_elder_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var moon_center := rect.position + Vector2(rect.size.x * 0.72, rect.size.y * 0.22)
	canvas.draw_circle(moon_center, rect.size.y * 0.105, Color(accent, 0.20))
	canvas.draw_circle(moon_center, rect.size.y * 0.075, Color("e8dfbe"))
	var distant_mountains := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.62),
		rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.38),
		rect.position + Vector2(rect.size.x * 0.33, rect.size.y * 0.66),
		rect.position + Vector2(rect.size.x * 0.51, rect.size.y * 0.44),
		rect.position + Vector2(rect.size.x * 0.69, rect.size.y * 0.63),
		rect.position + Vector2(rect.size.x * 0.84, rect.size.y * 0.46),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.60),
		rect.end,
	])
	canvas.draw_colored_polygon(distant_mountains, Color("171d25"))
	var foreground := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.80),
		rect.position + Vector2(rect.size.x * 0.25, rect.size.y * 0.68),
		rect.position + Vector2(rect.size.x * 0.48, rect.size.y * 0.84),
		rect.position + Vector2(rect.size.x * 0.75, rect.size.y * 0.70),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.78),
		rect.end,
	])
	canvas.draw_colored_polygon(foreground, Color("0c1119"))
	var seal_center := rect.position + Vector2(rect.size.x * 0.50, rect.size.y * 0.27)
	var seal_radius := rect.size.y * 0.070
	canvas.draw_circle(seal_center, seal_radius, Color(0.94, 0.91, 0.80, 0.16))
	canvas.draw_circle(seal_center - Vector2(0.0, seal_radius * 0.48), seal_radius * 0.48, Color(0.04, 0.05, 0.07, 0.78))
	canvas.draw_circle(seal_center + Vector2(0.0, seal_radius * 0.48), seal_radius * 0.48, Color(0.92, 0.88, 0.74, 0.72))
	canvas.draw_circle(seal_center - Vector2(0.0, seal_radius * 0.48), seal_radius * 0.13, Color(0.92, 0.88, 0.74, 0.84))
	canvas.draw_circle(seal_center + Vector2(0.0, seal_radius * 0.48), seal_radius * 0.13, Color(0.04, 0.05, 0.07, 0.88))
	canvas.draw_arc(seal_center, seal_radius, 0.0, TAU, 64, Color(accent, 0.74), 2.0)


func _draw_scripted_event_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var horizon_y := rect.position.y + rect.size.y * 0.64
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.76, rect.size.y * 0.20),
		rect.size.y * 0.11,
		Color(accent, 0.18)
	)
	canvas.draw_rect(
		Rect2(Vector2(rect.position.x, horizon_y), Vector2(rect.size.x, rect.end.y - horizon_y)),
		Color("171517"),
		true
	)
	for side_value in [-1.0, 1.0]:
		var side := float(side_value)
		var pillar_x := rect.get_center().x + side * rect.size.x * 0.39
		canvas.draw_rect(
			Rect2(Vector2(pillar_x - 18.0, rect.position.y), Vector2(36.0, rect.size.y)),
			Color("211c1d"),
			true
		)
		canvas.draw_line(
			Vector2(pillar_x, rect.position.y),
			Vector2(pillar_x, rect.end.y),
			Color(accent, 0.32),
			3.0
		)
	for index in range(7):
		var x := rect.position.x + rect.size.x * (0.10 + float(index) * 0.135)
		var y := horizon_y + float(index % 3) * rect.size.y * 0.045
		canvas.draw_circle(
			Vector2(x, y),
			7.0 + float(index % 2) * 4.0,
			Color(accent, 0.16)
		)


func _draw_campfire_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	_last_campfire_button_draw_receipts.clear()
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var font := ThemeDB.fallback_font
	var fire_rect: Rect2 = presentation.get("fire_rect", Rect2())
	var fire_center := fire_rect.get_center()
	var intensity := maxf(0.2, float(presentation.get("flame_intensity", 0.6)))
	var elapsed_sec := maxf(0.0, float(presentation.get("elapsed_sec", 0.0)))
	var title_baseline := _screen_point(Vector2(126.0, 70.0), content_scale, content_offset)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(32.0 * content_scale))),
		8,
		Color(0.02, 0.025, 0.06, 0.88)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(32.0 * content_scale))),
		Color("ffe6a0")
	)
	var campfire_bundle := _campfire_asset_bundle(render_context)
	if _campfire_bitmap_bundle_ready(campfire_bundle):
		_last_campfire_art_draw_receipt = _draw_campfire_bitmap_art(
			canvas,
			presentation,
			campfire_bundle,
			content_scale,
			content_offset,
			fire_center
		)
	else:
		_draw_campfire_procedural_art(
			canvas,
			presentation,
			content_scale,
			fire_rect,
			fire_center,
			intensity,
			elapsed_sec
		)
		_last_campfire_art_draw_receipt = {
			"render_mode": "procedural_fallback",
			"bundle_ready": false,
			"ignition_stage": str(presentation.get("ignition_stage", "dormant")),
			"body_bitmap_draw_count": 0,
			"wisp_bitmap_draw_count": 0,
			"flame_bitmap_draw_count": 0,
			"procedural_fire_draw_count": 1,
			"flame_frame_index": -1,
		}
	var rpg_dialogue_value: Variant = presentation.get("rpg_dialogue", {})
	if (
		rpg_dialogue_value is Dictionary
		and bool((rpg_dialogue_value as Dictionary).get("enabled", false))
	):
		_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
			canvas,
			rpg_dialogue_value as Dictionary,
			bool(render_context.get("node_modal_static_hud_lod", false)),
			false,
			_rpg_dialogue_chrome_bundle(render_context)
		)
		return
	var dialogue_text := str(presentation.get("dialogue_text", ""))
	if not dialogue_text.is_empty():
		var dialogue_rect := _screen_rect(
			Rect2(70.0, 405.0, 620.0, 64.0),
			content_scale,
			content_offset
		)
		canvas.draw_rect(dialogue_rect, Color(0.025, 0.035, 0.075, 0.90), true)
		canvas.draw_rect(dialogue_rect, Color("f1ba62"), false, 2.0 * content_scale)
		canvas.draw_string(
			font,
			dialogue_rect.position + Vector2(12.0, dialogue_rect.size.y * 0.64),
			dialogue_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			dialogue_rect.size.x - 24.0,
			maxi(11, int(round(19.0 * content_scale))),
			Color("fff5dc")
		)
	if bool(presentation.get("menu_visible", false)):
		var actions: Array = model.get("actions", [])
		var action_rects: Array = presentation.get("action_rects", [])
		var interaction_visuals: Array = model.get("interaction_visuals", [])
		var has_pointer_visuals := bool(model.get("has_pointer_visuals", false))
		var selected_index := int(model.get("selected_index", 0))
		for action_index in range(actions.size()):
			if not (actions[action_index] is Dictionary):
				continue
			var action := actions[action_index] as Dictionary
			if str(action.get("id", "")) == "end_work":
				continue
			var action_rect := (
				action_rects[action_index] as Rect2
				if action_index < action_rects.size()
				and action_rects[action_index] is Rect2
				else Rect2()
			)
			if action_rect.has_area():
				var visual_state: Dictionary = {}
				if (
					has_pointer_visuals
					and action_index < interaction_visuals.size()
					and interaction_visuals[action_index] is Dictionary
				):
					visual_state = (
						interaction_visuals[action_index] as Dictionary
					).duplicate(true)
					visual_state["node_accent"] = Color("f1ba62")
				_draw_campfire_action_row(
					canvas,
					action_rect,
					action,
					action_index == selected_index,
					content_scale,
					visual_state,
					bool(render_context.get("node_modal_static_hud_lod", false))
				)
		var status_text := str(model.get("status_text", ""))
		if not status_text.is_empty():
			canvas.draw_string(
				font,
				_screen_point(Vector2(126.0, 690.0), content_scale, content_offset),
				status_text,
				HORIZONTAL_ALIGNMENT_CENTER,
				508.0 * content_scale,
				maxi(10, int(round(14.0 * content_scale))),
				Color("ead9bd")
			)


static func _campfire_asset_bundle(render_context: Dictionary) -> Dictionary:
	var bundle_value: Variant = render_context.get("campfire_presentation_assets", {})
	return bundle_value as Dictionary if bundle_value is Dictionary else {}


static func _campfire_bitmap_bundle_ready(bundle: Dictionary) -> bool:
	if not bool(bundle.get("ready", false)):
		return false
	var textures_value: Variant = bundle.get("textures", {})
	var contract_value: Variant = bundle.get("runtime_contract", {})
	if not (textures_value is Dictionary) or not (contract_value is Dictionary):
		return false
	var textures := textures_value as Dictionary
	for asset_key in [
		"background",
		"body",
		"wisp_cyan",
		"wisp_violet",
		"wisp_jade",
		"flame",
	]:
		if not (textures.get(asset_key, null) is Texture2D):
			return false
	var contract := contract_value as Dictionary
	return (
		int(contract.get("flame_columns", 0)) == 4
		and int(contract.get("flame_rows", 0)) == 4
		and int(contract.get("flame_frame_count", 0)) == 16
		and contract.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256)
		and is_equal_approx(
			float(contract.get("flame_frame_interval_sec", 0.0)),
			0.08
		)
	)


func _draw_campfire_bitmap_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	bundle: Dictionary,
	content_scale: float,
	content_offset: Vector2,
	fire_center: Vector2
) -> Dictionary:
	var textures := bundle.get("textures", {}) as Dictionary
	var body := textures.get("body", null) as Texture2D
	var flame := textures.get("flame", null) as Texture2D
	var hovered := bool(presentation.get("fire_hovered", false))
	var pressed := bool(presentation.get("fire_pressed", false))
	var body_scale := 0.98 if pressed else (1.04 if hovered else 1.0)
	var body_layout := build_campfire_bitmap_layout(
		fire_center,
		content_scale,
		body_scale,
		1.0
	)
	var body_rect: Rect2 = body_layout.get("body_draw_rect", Rect2())
	var flame_anchor: Vector2 = body_layout.get("flame_anchor", fire_center)
	var wisp_gather_target := _campfire_wisp_gather_target(
		body_layout,
		fire_center
	)
	var body_modulate := (
		Color(1.08, 1.06, 1.0, 1.0)
		if hovered and not pressed
		else Color.WHITE
	)
	canvas.draw_texture_rect(
		body,
		body_rect,
		false,
		body_modulate
	)

	var stage := str(presentation.get("ignition_stage", "dormant"))
	var wisp_positions: Array[Vector2] = []
	var wisp_draw_count := 0
	var wisp_light_draw_count := 0
	if stage in ["gather", "bloom"]:
		var linear_progress := clampf(
			float(presentation.get("wisp_tween_progress", 0.0)),
			0.0,
			1.0
		)
		var tween_progress := float(Tween.interpolate_value(
			0.0,
			1.0,
			linear_progress,
			1.0,
			Tween.TRANS_QUAD,
			Tween.EASE_IN_OUT
		))
		var bloom_progress := clampf(
			float(presentation.get("ignition_bloom_progress", 0.0)),
			0.0,
			1.0
		)
		var wisp_alpha := 0.92 * (1.0 - bloom_progress)
		var wisp_scale := lerpf(1.0, 0.76, tween_progress)
		for wisp_key_value: Variant in CAMPFIRE_WISP_STARTS.keys():
			var wisp_key := str(wisp_key_value)
			var wisp := textures.get(wisp_key, null) as Texture2D
			var start_canvas: Vector2 = CAMPFIRE_WISP_STARTS[wisp_key]
			var start_screen := _screen_point(
				start_canvas,
				content_scale,
				content_offset
			)
			var wisp_center := start_screen.lerp(
				wisp_gather_target,
				tween_progress
			)
			var wisp_size := CAMPFIRE_WISP_DRAW_SIZE * content_scale * wisp_scale
			var glow_size := wisp_size * 1.34
			canvas.draw_texture_rect(
				wisp,
				Rect2(wisp_center - glow_size * 0.5, glow_size),
				false,
				Color(1.0, 1.0, 1.0, wisp_alpha * 0.18)
			)
			canvas.draw_texture_rect(
				wisp,
				Rect2(wisp_center - wisp_size * 0.5, wisp_size),
				false,
				Color(1.0, 1.0, 1.0, wisp_alpha)
			)
			wisp_positions.append(wisp_center)
			wisp_draw_count += 1
			wisp_light_draw_count += 1

	var flame_draw_count := 0
	var flame_frame_index := -1
	if stage in ["bloom", "loop"]:
		flame_frame_index = clampi(
			int(presentation.get("flame_frame_index", 0)),
			0,
			15
		)
		var bloom_progress := clampf(
			float(presentation.get("ignition_bloom_progress", 1.0)),
			0.0,
			1.0
		)
		var bloom_ease := float(Tween.interpolate_value(
			0.0,
			1.0,
			bloom_progress,
			1.0,
			Tween.TRANS_BACK,
			Tween.EASE_OUT
		))
		var flame_alpha := bloom_progress if stage == "bloom" else 1.0
		var flame_scale := lerpf(0.72, 1.0, bloom_ease)
		if bool(presentation.get("rainbow_glow", false)):
			flame_scale *= 1.08
		body_layout = build_campfire_bitmap_layout(
			fire_center,
			content_scale,
			body_scale,
			flame_scale
		)
		flame_anchor = body_layout.get("flame_anchor", fire_center)
		var flame_rect: Rect2 = body_layout.get("flame_draw_rect", Rect2())
		var source_position := Vector2(
			float(flame_frame_index % 4) * 256.0,
			float(floori(float(flame_frame_index) / 4.0)) * 256.0
		)
		canvas.draw_texture_rect_region(
			flame,
			flame_rect,
			Rect2(source_position, Vector2(256.0, 256.0)),
			Color(1.0, 1.0, 1.0, flame_alpha)
		)
		flame_draw_count = 1

	return {
		"render_mode": "bitmap",
		"bundle_ready": true,
		"ignition_stage": stage,
		"body_bitmap_draw_count": 1,
		"wisp_bitmap_draw_count": wisp_draw_count,
		"wisp_light_draw_count": wisp_light_draw_count,
		"wisp_positions": wisp_positions,
		"wisp_gather_target": wisp_gather_target,
		"flame_bitmap_draw_count": flame_draw_count,
		"procedural_fire_draw_count": 0,
		"flame_frame_index": flame_frame_index,
		"flame_grid": Vector2i(4, 4),
		"flame_frame_count": 16,
		"flame_cell_size": Vector2i(256, 256),
		"body_draw_rect": body_layout.get("body_draw_rect", Rect2()),
		"brazier_inner_window_rect": body_layout.get("brazier_inner_window_rect", Rect2()),
		"brazier_rim_band_rect": body_layout.get("brazier_rim_band_rect", Rect2()),
		"lower_log_top_y": body_layout.get("lower_log_top_y", 0.0),
		"flame_anchor": flame_anchor,
		"flame_draw_rect": body_layout.get("flame_draw_rect", Rect2()),
	}


func _campfire_wisp_gather_target(
	body_layout: Dictionary,
	fallback: Vector2
) -> Vector2:
	var anchor_value: Variant = body_layout.get("wisp_gather_target", fallback)
	return anchor_value as Vector2 if anchor_value is Vector2 else fallback


func build_campfire_bitmap_layout(
	fire_center: Vector2,
	content_scale: float = 1.0,
	body_scale: float = 1.0,
	flame_scale: float = 1.0
) -> Dictionary:
	var safe_content_scale := maxf(0.001, content_scale)
	var safe_body_scale := maxf(0.001, body_scale)
	var body_size := CAMPFIRE_BODY_DRAW_SIZE * safe_content_scale * safe_body_scale
	var body_rect := Rect2(fire_center - body_size * 0.5, body_size)
	var source_to_screen := body_rect.size / CAMPFIRE_BODY_SOURCE_SIZE
	var inner_window_rect := Rect2(
		body_rect.position
			+ CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT.position * source_to_screen,
		CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT.size * source_to_screen
	)
	var rim_band_rect := Rect2(
		body_rect.position
			+ CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT.position * source_to_screen,
		CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT.size * source_to_screen
	)
	var flame_size := (
		CAMPFIRE_FLAME_DRAW_SIZE
		* safe_content_scale
		* safe_body_scale
		* maxf(0.001, flame_scale)
	)
	var flame_bottom_y := rim_band_rect.get_center().y
	if OS.get_environment(FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV).strip_edges() == "1":
		flame_bottom_y = fire_center.y - 22.0 * safe_content_scale + flame_size.y * 0.5
	var flame_anchor := Vector2(inner_window_rect.get_center().x, flame_bottom_y)
	return {
		"body_source_size": CAMPFIRE_BODY_SOURCE_SIZE,
		"brazier_inner_window_source_rect": CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT,
		"brazier_rim_band_source_rect": CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT,
		"body_draw_rect": body_rect,
		"brazier_inner_window_rect": inner_window_rect,
		"brazier_rim_band_rect": rim_band_rect,
		"lower_log_top_y": (
			body_rect.position.y
			+ CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y * source_to_screen.y
		),
		"flame_anchor": flame_anchor,
		"wisp_gather_target": flame_anchor - Vector2(0.0, flame_size.y * CAMPFIRE_WISP_GATHER_HEIGHT_RATIO),
		"flame_draw_rect": Rect2(
			Vector2(flame_anchor.x - flame_size.x * 0.5, flame_anchor.y - flame_size.y),
			flame_size
		),
	}


func _draw_campfire_procedural_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	fire_rect: Rect2,
	fire_center: Vector2,
	intensity: float,
	elapsed_sec: float
) -> void:
	if bool(presentation.get("rainbow_glow", false)):
		var rainbow_colors := [
			Color("fa556f"),
			Color("f4a949"),
			Color("f7e36c"),
			Color("65d884"),
			Color("5ab8ed"),
			Color("9778e8"),
		]
		for rainbow_index in range(rainbow_colors.size()):
			var ring_color: Color = rainbow_colors[rainbow_index]
			ring_color.a = 0.34
			canvas.draw_arc(
				fire_center,
				fire_rect.size.x * (0.50 + float(rainbow_index) * 0.07),
				0.0,
				TAU,
				64,
				ring_color,
				maxf(2.0, 5.0 * content_scale)
			)
	canvas.draw_circle(
		fire_center,
		fire_rect.size.x * 0.46,
		Color(1.0, 0.68, 0.25, 0.08 + 0.05 * intensity)
	)
	var log_half := Vector2(39.0, 15.0) * content_scale
	canvas.draw_line(
		fire_center - Vector2(log_half.x, -log_half.y),
		fire_center + Vector2(log_half.x, -log_half.y),
		Color("6f351e"),
		maxf(7.0, 12.0 * content_scale)
	)
	canvas.draw_line(
		fire_center - Vector2(log_half.x, log_half.y),
		fire_center + Vector2(log_half.x, log_half.y),
		Color("4e2619"),
		maxf(7.0, 12.0 * content_scale)
	)
	for flame_index in range(3):
		var sway := sin(
			elapsed_sec * (4.1 + float(flame_index))
			+ float(flame_index) * 1.7
		)
		var flame_x := (
			fire_center.x + (float(flame_index) - 1.0) * 25.0 * content_scale
		)
		var flame_height := (
			(55.0 + float(flame_index % 2) * 26.0) * content_scale * intensity
		)
		var flame_width := (27.0 + float(flame_index % 2) * 7.0) * content_scale
		var flame_base_y := fire_center.y + 9.0 * content_scale
		var flame_points := PackedVector2Array([
			Vector2(flame_x - flame_width, flame_base_y),
			Vector2(flame_x + flame_width, flame_base_y),
			Vector2(
				flame_x + sway * 12.0 * content_scale,
				flame_base_y - flame_height
			),
		])
		canvas.draw_colored_polygon(
			flame_points,
			Color("ff7b36") if flame_index != 1 else Color("ffd35d")
		)
	canvas.draw_circle(
		fire_center - Vector2(0.0, 22.0 * content_scale),
		maxf(8.0, 16.0 * content_scale),
		Color("fff1ad")
	)
	if str(presentation.get("phase", "")) == "dormant":
		var interaction_color := (
			Color("fff3b0")
			if bool(presentation.get("fire_hovered", false))
			else Color(0.96, 0.67, 0.28, 0.58)
		)
		canvas.draw_arc(
			fire_center,
			fire_rect.size.x * 0.49,
			0.0,
			TAU,
			64,
			interaction_color,
			maxf(2.0, 4.0 * content_scale)
		)


func _draw_common_node_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	for index in range(9):
		var inset := rect.size.y * (0.04 + float(index) * 0.035)
		canvas.draw_rect(rect.grow(-inset), Color(accent, 0.08), false, 2.0)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func snap_scroll_background_rect(rect: Rect2) -> Rect2:
	if not rect.has_area():
		return Rect2()
	# Keep the bitmap sampling grid stable while the non-integer camera zoom
	# advances. Nodes, route strokes, and the walker stay on the unsnapped camera
	# transform so their shared geometry and smooth motion are not quantized.
	var snapped_position := rect.position.round()
	var snapped_end := rect.end.round()
	return Rect2(snapped_position, snapped_end - snapped_position)


func _screen_rect(rect: Rect2, scale_value: float, offset: Vector2) -> Rect2:
	return Rect2(_screen_point(rect.position, scale_value, offset), rect.size * scale_value)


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
func _draw_node_modal(
	canvas: CanvasItem,
	model_value: Variant,
	render_context: Dictionary = {}
) -> void:
	# The transformed playfield dispatcher still reaches this method so its
	# phase return remains explicit, but only the fullscreen pass supplies the
	# screen-layout model and is allowed to render it.
	if not (model_value is Dictionary):
		return
	var model := model_value as Dictionary
	var embedded_render_context: Variant = model.get("render_context", {})
	if render_context.is_empty() and embedded_render_context is Dictionary:
		render_context = embedded_render_context as Dictionary
	var scripted_presentation_value: Variant = model.get(
		"scripted_event_presentation",
		{}
	)
	if (
		scripted_presentation_value is Dictionary
		and bool((scripted_presentation_value as Dictionary).get("enabled", false))
	):
		_draw_scripted_event_presentation(
			canvas,
			model,
			scripted_presentation_value as Dictionary,
			render_context
		)
		return
	var taiji_presentation_value: Variant = model.get(
		"taiji_elder_presentation",
		{}
	)
	if (
		taiji_presentation_value is Dictionary
		and bool((taiji_presentation_value as Dictionary).get("enabled", false))
	):
		_draw_taiji_elder_presentation(
			canvas,
			model,
			taiji_presentation_value as Dictionary,
			render_context
		)
		return
	var guardian_presentation_value: Variant = model.get(
		"guardian_spring_presentation",
		{}
	)
	var guardian_assets_value: Variant = render_context.get(
		"guardian_spring_presentation_assets",
		{}
	)
	if (
		guardian_presentation_value is Dictionary
		and bool((guardian_presentation_value as Dictionary).get("enabled", false))
		and guardian_assets_value is Dictionary
		and bool((guardian_assets_value as Dictionary).get("ready", false))
	):
		_draw_guardian_spring_presentation(
			canvas,
			model,
			guardian_presentation_value as Dictionary,
			render_context
		)
		return
	var campfire_presentation_value: Variant = model.get(
		"campfire_presentation",
		{}
	)
	if (
		campfire_presentation_value is Dictionary
		and bool((campfire_presentation_value as Dictionary).get("enabled", false))
	):
		_draw_campfire_presentation(
			canvas,
			model,
			campfire_presentation_value as Dictionary,
			render_context
		)
		return
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var modal_rect: Rect2 = model.get("modal_rect", MODAL_RECT)
	var layout_flags_value: Variant = model.get("layout_flags", {})
	var layout_flags: Dictionary = (
		layout_flags_value as Dictionary
		if layout_flags_value is Dictionary
		else {}
	)
	var training_hanji_chrome := (
		bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
		and _training_hanji_surface_texture != null
		and _training_ledger_frame_texture != null
	)
	var uses_training_c01: bool = (
		bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
		and _training_ui_art_catalog.is_ready()
	)
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_training_ui_c01_last_draw_receipt = {
			"bundle_ready": uses_training_c01,
			"card_chrome_draw_count": 0,
			"card_content_windows": [],
			"stage_panel_draw_count": 0,
			"stats_panel_draw_count": 0,
			"stats_content_window": Rect2(),
			"stats_highlight": {},
			"button_receipt": {},
			"transparent_margin_flat_backing": false,
			"card_count_policy": "repeat_for_actual_action_count",
		}
	var uses_shop_stacked := bool(layout_flags.get(LAYOUT_FLAG_SHOP_STACKED, false))
	if uses_shop_stacked:
		_tower_shop_draw_debug_state = _draw_shop_stacked_screen(
			canvas,
			model,
			render_context
		)
	elif uses_training_c01:
		# C01's retained fullscreen bitmap owns the opaque paper and outer frame.
		# Drawing a modal-sized plane here would erase that approved composition.
		pass
	elif training_hanji_chrome:
		# 피드백2 10항: 수련장은 캐릭터 정보창과 같은 한지 표면 + 족자 액자
		# 크롬을 쓴다. 채움은 액자 실루엣 안쪽에만 깔린다(GRT-057).
		canvas.draw_rect(modal_rect, Color("f2e6c6"), true)
		CharacterInfoOverlayTextureDrawer.draw_hanji_surface(
			canvas,
			modal_rect.grow(-3.0 * content_scale),
			0.62
		)
		CharacterInfoOverlayTextureDrawer.draw_ornate_ledger_frame(
			canvas,
			modal_rect,
			31.0 * content_scale,
			11.0 * content_scale
		)
	else:
		canvas.draw_rect(modal_rect, Color("f7e9c8"), true)
		canvas.draw_rect(modal_rect, CINNABAR_DARK, false, 5.0 * content_scale)
		canvas.draw_rect(modal_rect.grow(-13.0 * content_scale), GOLD, false, 2.0 * content_scale)
	var font := ThemeDB.fallback_font
	if not uses_shop_stacked:
		# 상단 띠(후행 패스)가 제목을 덮지 않도록 헤더 세 줄(제목·구분선·설명)을 함께 내린다(2026-09-14).
		var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
		var title_glyph_top := _screen_point(Vector2(126.0, 64.0), content_scale, content_offset).y - 30.0 * content_scale * 0.85
		var header_shift := maxf(0.0, reserved_bottom + 10.0 * content_scale - title_glyph_top) if reserved_bottom > 0.0 else 0.0
		var header_offset := content_offset + Vector2(0.0, header_shift)
		canvas.draw_string(
			font,
			_screen_point(Vector2(126.0, 64.0), content_scale, header_offset),
			str(model.get("title", "행로 정비")),
			HORIZONTAL_ALIGNMENT_CENTER,
			508.0 * content_scale,
			maxi(12, int(round(30.0 * content_scale))),
			INK
		)
		canvas.draw_line(
			_screen_point(Vector2(126.0, 78.0), content_scale, header_offset),
			_screen_point(Vector2(634.0, 78.0), content_scale, header_offset),
			GOLD,
			2.0 * content_scale
		)
		canvas.draw_string(
			font,
			_screen_point(Vector2(126.0, 100.0), content_scale, header_offset),
			str(model.get("description", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			508.0 * content_scale,
			maxi(10, int(round(16.0 * content_scale))),
			INK_SOFT
		)
		# 공통 노드 셸(파계승 등)의 무혼·금화 잔액 행은 상단 띠가 같은 값을 상시 표시하므로
		# 그리지 않는다(사용자 결정 2026-09-13). build_balance_row_layout 계약은 포인터 씰용으로 유지.
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_draw_training_stage_layout(canvas, model, content_scale, render_context)
	var actions: Array = model.get("actions", [])
	var action_rects: Array = model.get("action_rects", [])
	var interaction_visuals: Array = model.get("interaction_visuals", [])
	var has_pointer_visuals := bool(model.get("has_pointer_visuals", false))
	var selected_index := int(model.get("selected_index", 0))
	var training_card_ordinal := 0
	var node_accent := GOLD
	if has_pointer_visuals:
		node_accent = build_node_modal_backdrop_model(
			str(model.get("node_kind", "common_shell")),
			Rect2(Vector2.ZERO, model.get("view_size", Vector2(760.0, 750.0)))
		).get("accent", GOLD)
	for index in range(actions.size()):
		if not (actions[index] is Dictionary):
			continue
		var row_rect := (
			action_rects[index] as Rect2
			if index < action_rects.size() and action_rects[index] is Rect2
			else _screen_rect(
				Rect2(126.0, 301.0 + float(index) * 43.0, 508.0, 38.0),
				content_scale,
				content_offset
			)
		)
		var action := actions[index] as Dictionary
		if uses_shop_stacked and str(action.get("id", "")) != "end_work":
			continue
		if (
			bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false))
			and str(action.get("id", "")) != "end_work"
		):
			training_card_ordinal += 1
			if uses_training_c01:
				if _draw_training_ui_art_texture(
					canvas,
					TowerTrainingUiArtCatalog.ROLE_CARD_CHROME,
					row_rect
				):
					_training_ui_c01_last_draw_receipt["card_chrome_draw_count"] = int(
						_training_ui_c01_last_draw_receipt.get("card_chrome_draw_count", 0)
					) + 1
			else:
				_draw_training_card_ordinal(
					canvas,
					row_rect,
					training_card_ordinal,
					content_scale
				)
		var card_renderer: Object = render_context.get("card_renderer", null)
		var icon_renderer: Object = render_context.get("icon_renderer", null)
		var draws_card := (
			str(model.get("node_kind", "")) in [
				"shop",
				"training",
				"fallen_monk",
				"guardian_spring",
				"rest",
			]
			and str(action.get("id", "")) != "end_work"
			and card_renderer != null
			and card_renderer.has_method("draw_tower_node_card")
		)
		var action_visual_state := build_tower_node_card_visual_state(
			str(model.get("node_kind", "")),
			bool(model.get("canonical_reward_card_spec", false)),
			interaction_visuals,
			index,
			has_pointer_visuals,
			node_accent
		)
		if uses_training_c01 and str(action.get("id", "")) != "end_work":
			action_visual_state["training_c01_chrome"] = true
			var card_content_windows := (
				TowerTrainingUiArtCatalog.get_card_content_windows(row_rect)
			)
			action_visual_state["training_c01_icon_content_rect"] = (
				card_content_windows.get("icon", Rect2())
			)
			action_visual_state["training_c01_cost_content_rect"] = (
				card_content_windows.get("cost", Rect2())
			)
			var content_window_receipts: Array = _training_ui_c01_last_draw_receipt.get(
				"card_content_windows",
				[]
			)
			content_window_receipts.append({
				"action_index": index,
				"card_rect": row_rect,
				"icon_rect": card_content_windows.get("icon", Rect2()),
				"cost_rect": card_content_windows.get("cost", Rect2()),
			})
			_training_ui_c01_last_draw_receipt["card_content_windows"] = (
				content_window_receipts
			)
		if draws_card:
			var uses_canonical_reward_card_spec := bool(
				model.get("canonical_reward_card_spec", false)
			)
			if has_pointer_visuals or uses_canonical_reward_card_spec or uses_training_c01:
				card_renderer.call(
					"draw_tower_node_card",
					canvas,
					action,
					row_rect,
					index == selected_index,
					icon_renderer,
					index,
					render_context.get("active_item_hud_visuals", null),
					action_visual_state
				)
			else:
				card_renderer.call(
					"draw_tower_node_card",
					canvas,
					action,
					row_rect,
					index == selected_index,
					icon_renderer,
					index,
					render_context.get("active_item_hud_visuals", null)
				)
		elif (
			uses_training_c01
			and str(action.get("id", "")) == "end_work"
			and card_renderer != null
			and card_renderer.has_method("draw_hwangyeok_unified_button")
		):
			var button_receipt_value: Variant = card_renderer.call(
				"draw_hwangyeok_unified_button",
				canvas,
				row_rect,
				str(action.get("label", "")),
				bool(action.get("enabled", true)),
				true,
				"",
				float(action_visual_state.get("hover_blend", 0.0)) > 0.0,
				bool(action_visual_state.get("pressed", false)),
				false
			)
			var button_receipt: Dictionary = (
				button_receipt_value as Dictionary
				if button_receipt_value is Dictionary
				else {}
			)
			_training_ui_c01_last_draw_receipt["button_receipt"] = button_receipt
		else:
			if not row_rect.has_area():
				continue
			_draw_modal_action_row(
				canvas,
				row_rect,
				action,
				index == selected_index,
				content_scale,
				action_visual_state,
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			if uses_shop_stacked:
				_tower_shop_draw_debug_state["draw_ops"] = int(
					_tower_shop_draw_debug_state.get("draw_ops", 0)
				) + int(_last_node_modal_button_draw_receipts.back().get("draw_ops", 0))
	if bool(layout_flags.get(LAYOUT_FLAG_TRAINING_STAGE, false)):
		_draw_training_stats_panel(canvas, model, render_context)
	if bool(layout_flags.get(LAYOUT_FLAG_PAGE_CONTROLS, false)):
		_draw_node_modal_page_controls(
			canvas, model, node_accent, content_scale,
			bool(render_context.get("node_modal_static_hud_lod", false))
		)
	var status_baseline: Vector2 = model.get(
		"status_baseline",
		_screen_point(Vector2(126.0, 680.0), content_scale, content_offset)
	)
	canvas.draw_string(
		font,
		status_baseline,
		str(model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(10, int(round(14.0 * content_scale))),
		INK_SOFT
	)
	if uses_shop_stacked:
		_tower_shop_draw_debug_state["draw_ops"] = int(
			_tower_shop_draw_debug_state.get("draw_ops", 0)
		) + 1
		_tower_shop_draw_debug_state["within_ceiling"] = (
			int(_tower_shop_draw_debug_state.get("draw_ops", 0))
			<= TOWER_SHOP_FRAME_DRAW_OP_CEILING
		)
		_draw_shop_item_tooltip(canvas, model, render_context)


static func build_tower_node_card_visual_state(
	node_kind: String,
	canonical_reward_card_spec: bool,
	interaction_visuals: Array,
	action_index: int,
	has_pointer_visuals: bool,
	node_accent: Color
) -> Dictionary:
	var result: Dictionary = {}
	if (
		has_pointer_visuals
		and action_index >= 0
		and action_index < interaction_visuals.size()
		and interaction_visuals[action_index] is Dictionary
	):
		result = (interaction_visuals[action_index] as Dictionary).duplicate(true)
	if has_pointer_visuals:
		result["node_accent"] = node_accent
	if canonical_reward_card_spec and node_kind in ["fallen_monk", "taiji_elder"]:
		result["canonical_reward_card_spec"] = true
		result["reward_card_spec"] = {
			"canonical_base_size": TowerRewardCardSpec.CANONICAL_BASE_SIZE,
			"node_card_size": TowerRewardCardSpec.NODE_CARD_SIZE,
		}
	return result


func get_tower_shop_draw_debug_state_for_tests() -> Dictionary:
	return _tower_shop_draw_debug_state.duplicate(true)


func build_tower_shop_header_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	# 상점 헤더의 금화·무혼 잔액은 상단 띠(F1/F2 착지)가 같은 값을 상시 표시하므로 그리지 않는다
	# (사용자 결정 2026-09-13). 레이아웃 계약(entries 키)은 유지하되 비워 둔다.
	var entry_sources: Array = []
	var entries: Array[Dictionary] = []
	for entry_source in entry_sources:
		var entry_rect := _screen_rect(
			entry_source.get("rect", Rect2()),
			safe_scale,
			content_offset
		)
		var icon_size := 18.0 * safe_scale
		var icon_center := Vector2(
			entry_rect.position.x + 10.0 * safe_scale + icon_size * 0.5,
			entry_rect.get_center().y
		)
		var text_left := icon_center.x + icon_size * 0.5 + 7.0 * safe_scale
		entries.append({
			"currency": str(entry_source.get("currency", "")),
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {
		"title_baseline": _screen_point(Vector2(36.0, 59.0), safe_scale, content_offset),
		"entries": entries,
	}


func _draw_shop_stacked_screen(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> Dictionary:
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var modal_rect: Rect2 = model.get("modal_rect", MODAL_RECT)
	var stock_panel: Rect2 = model.get("shop_stock_panel_rect", Rect2())
	var owned_panel: Rect2 = model.get("shop_owned_panel_rect", Rect2())
	var font := ThemeDB.fallback_font
	var draw_ops := 0
	# The retained noncombat arena bitmap remains visible through one dark ink wash.
	# Large horizontal bands carry the hierarchy; tiny closed ornamental outlines do not.
	canvas.draw_rect(modal_rect, Color(0.015, 0.011, 0.010, 0.88), true)
	canvas.draw_rect(modal_rect, Color(0.64, 0.43, 0.18, 0.72), false, 2.0 * content_scale)
	draw_ops += 2
	var header := build_tower_shop_header_layout(content_scale, content_offset)
	# 상단 띠(후행 패스)가 제목을 덮지 않도록 제목만 띠 하단 + 10px 아래로 내린다(2026-09-14).
	var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
	var title_baseline: Vector2 = header.get("title_baseline", modal_rect.position)
	var title_glyph_top := title_baseline.y - 27.0 * content_scale * 0.85
	if reserved_bottom > 0.0 and title_glyph_top < reserved_bottom + 10.0 * content_scale:
		title_baseline.y += reserved_bottom + 10.0 * content_scale - title_glyph_top
	canvas.draw_string(
		font,
		title_baseline,
		"←  %s" % str(model.get("title", "상점")),
		HORIZONTAL_ALIGNMENT_LEFT,
		330.0 * content_scale,
		maxi(16, int(round(27.0 * content_scale))),
		Color(0.97, 0.88, 0.68, 1.0)
	)
	canvas.draw_line(
		_screen_point(Vector2(30.0, 82.0), content_scale, content_offset),
		_screen_point(Vector2(730.0, 82.0), content_scale, content_offset),
		Color(0.82, 0.58, 0.24, 0.72),
		2.0 * content_scale
	)
	draw_ops += 2
	# 잔액 행은 상단 띠가 대신한다(build_tower_shop_header_layout 참조). 영수증 계수만 남긴다.
	var balance_entries: Array = header.get("entries", [])
	for panel_rect in [stock_panel, owned_panel]:
		if not panel_rect.has_area():
			continue
		canvas.draw_rect(panel_rect, Color(0.035, 0.025, 0.020, 0.84), true)
		canvas.draw_rect(panel_rect, Color(0.52, 0.36, 0.18, 0.78), false, 1.0 * content_scale)
		draw_ops += 2
	var shop_drag_value: Variant = model.get("shop_drag", {})
	var shop_drag: Dictionary = (
		shop_drag_value as Dictionary
		if shop_drag_value is Dictionary
		else {}
	)
	if not shop_drag.is_empty() and stock_panel.has_area():
		var drop_target_active := bool(shop_drag.get("drop_target_active", false))
		var drop_color := (
			Color(0.22, 0.74, 0.38, 0.18)
			if drop_target_active
			else Color(0.88, 0.66, 0.24, 0.10)
		)
		canvas.draw_rect(stock_panel, drop_color, true)
		canvas.draw_rect(
			stock_panel,
			Color(0.34, 0.95, 0.50, 0.92) if drop_target_active else Color(0.92, 0.72, 0.32, 0.72),
			false,
			3.0 * content_scale
		)
		draw_ops += 2
	canvas.draw_line(
		_screen_point(Vector2(76.0, 480.0), content_scale, content_offset),
		_screen_point(Vector2(684.0, 480.0), content_scale, content_offset),
		Color(0.82, 0.58, 0.24, 0.46),
		1.0 * content_scale
	)
	draw_ops += 1
	canvas.draw_string(
		font,
		stock_panel.position + Vector2(14.0, 27.0) * content_scale,
		str(model.get("shop_stock_label", "상점 상품")),
		HORIZONTAL_ALIGNMENT_LEFT,
		stock_panel.size.x - 28.0 * content_scale,
		maxi(11, int(round(17.0 * content_scale))),
		Color(0.94, 0.82, 0.59, 1.0)
	)
	canvas.draw_string(
		font,
		owned_panel.position + Vector2(14.0, 27.0) * content_scale,
		str(model.get("shop_player_label", "소지 아이템")),
		HORIZONTAL_ALIGNMENT_LEFT,
		owned_panel.size.x * 0.48,
		maxi(11, int(round(17.0 * content_scale))),
		Color(0.94, 0.82, 0.59, 1.0)
	)
	canvas.draw_string(
		font,
		owned_panel.position + Vector2(owned_panel.size.x * 0.50, 27.0 * content_scale),
		str(model.get(
			"shop_owned_read_only_text",
			TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_SHOP_OWNED_SALE_HINT
			)
		)),
		HORIZONTAL_ALIGNMENT_RIGHT,
		owned_panel.size.x * 0.46,
		maxi(9, int(round(12.0 * content_scale))),
		Color(0.63, 0.58, 0.51, 0.94)
	)
	draw_ops += 3
	var card_renderer: Object = render_context.get("card_renderer", null)
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	var active_visuals: Object = render_context.get("active_item_hud_visuals", null)
	var actions: Array = model.get("actions", [])
	var stock_rects: Array = model.get("shop_stock_card_rects", [])
	var selected_index := int(model.get("selected_index", -1))
	var hovered_index := int(model.get("hovered_index", -1))
	var stock_visible_index := 0
	var drawn_product_count := 0
	if card_renderer != null and card_renderer.has_method("draw_tower_shop_product_card"):
		for action_index in range(actions.size()):
			if not (actions[action_index] is Dictionary):
				continue
			var action := actions[action_index] as Dictionary
			if str(action.get("id", "")) == TowerShopNodeModalState.ACTION_END_WORK:
				continue
			if stock_visible_index >= stock_rects.size():
				break
			if not (stock_rects[stock_visible_index] is Rect2):
				stock_visible_index += 1
				continue
			var draw_result_value: Variant = card_renderer.call(
				"draw_tower_shop_product_card",
				canvas,
				action,
				stock_rects[stock_visible_index] as Rect2,
				action_index == selected_index,
				action_index == hovered_index,
				bool(action.get("enabled", true)),
				icon_renderer,
				active_visuals
			)
			if draw_result_value is Dictionary:
				draw_ops += int((draw_result_value as Dictionary).get("draw_ops", 0))
			drawn_product_count += 1
			stock_visible_index += 1
	var owned_items: Array = model.get("shop_owned_items", [])
	var owned_rects: Array = model.get("shop_owned_slot_rects", [])
	var hovered_owned_index := int(model.get("hovered_owned_index", -1))
	var drawn_owned_slot_count := 0
	if card_renderer != null and card_renderer.has_method("draw_tower_shop_owned_slot"):
		for slot_index in range(mini(owned_items.size(), owned_rects.size())):
			if not (owned_items[slot_index] is Dictionary) or not (owned_rects[slot_index] is Rect2):
				continue
			var draw_result_value: Variant = card_renderer.call(
				"draw_tower_shop_owned_slot",
				canvas,
				owned_items[slot_index] as Dictionary,
				owned_rects[slot_index] as Rect2,
				slot_index == hovered_owned_index,
				icon_renderer,
				active_visuals
			)
			if draw_result_value is Dictionary:
				draw_ops += int((draw_result_value as Dictionary).get("draw_ops", 0))
			drawn_owned_slot_count += 1
		if not shop_drag.is_empty():
			var lifted_choice_value: Variant = shop_drag.get("choice", {})
			var lifted_rect_value: Variant = shop_drag.get("lifted_rect", Rect2())
			if lifted_choice_value is Dictionary and lifted_rect_value is Rect2:
				var lifted_draw_result: Variant = card_renderer.call(
					"draw_tower_shop_owned_slot",
					canvas,
					lifted_choice_value as Dictionary,
					lifted_rect_value as Rect2,
					true,
					icon_renderer,
					active_visuals
				)
				if lifted_draw_result is Dictionary:
					draw_ops += int((lifted_draw_result as Dictionary).get("draw_ops", 0))
	var gold_float_visuals: Array = model.get("shop_gold_float_visuals", [])
	var gold_float_receipt := _draw_shop_gold_float_visuals(
		canvas,
		gold_float_visuals,
		content_scale
	)
	draw_ops += int(gold_float_receipt.get("draw_ops", 0))
	return {
		"draw_ops": draw_ops,
		"draw_op_ceiling": TOWER_SHOP_FRAME_DRAW_OP_CEILING,
		"product_count": drawn_product_count,
		"owned_slot_count": drawn_owned_slot_count,
		"currency_entry_count": balance_entries.size(),
		"drag_active": not shop_drag.is_empty(),
		"gold_float_count": gold_float_visuals.size(),
		"gold_float_number_draw_count": int(
			gold_float_receipt.get("number_draw_count", 0)
		),
		"gold_float_icon_texture_draw_count": int(
			gold_float_receipt.get("icon_texture_draw_count", 0)
		),
		"gold_float_icon_texture_path": str(
			gold_float_receipt.get("icon_texture_path", "")
		),
		"used_stacked_layout": true,
		"within_ceiling": draw_ops <= TOWER_SHOP_FRAME_DRAW_OP_CEILING,
	}


func _draw_shop_gold_float_visuals(
	canvas: CanvasItem,
	visuals: Array,
	content_scale: float
) -> Dictionary:
	var receipt := {
		"draw_ops": 0,
		"number_draw_count": 0,
		"icon_texture_draw_count": 0,
		"icon_texture_path": "",
	}
	if visuals.is_empty():
		return receipt
	var font := ThemeDB.fallback_font
	var font_size := maxi(11, int(round(18.0 * content_scale)))
	var outline_size := maxi(1, int(round(2.0 * content_scale)))
	for visual_value in visuals:
		if not (visual_value is Dictionary):
			continue
		var visual := visual_value as Dictionary
		var alpha := clampf(float(visual.get("alpha", 1.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var text := str(visual.get("text", ""))
		var baseline: Vector2 = visual.get("position", Vector2.ZERO)
		baseline += Vector2(0.0, 20.0 * content_scale)
		var color := (
			Color(0.20, 1.0, 0.39, alpha)
			if int(visual.get("gold_delta", 0)) > 0
			else Color(1.0, 0.31, 0.31, alpha)
		)
		canvas.draw_string_outline(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			outline_size,
			Color(0.0, 0.0, 0.0, 0.88 * alpha)
		)
		canvas.draw_string(
			font,
			baseline,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			color
		)
		var text_width := font.get_string_size(
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size
		).x
		var icon_size := maxf(12.0, 18.0 * content_scale)
		var icon_center_y := baseline.y - float(font_size) * 0.34
		var icon_rect := Rect2(
			Vector2(
				baseline.x + text_width + 4.0 * content_scale,
				icon_center_y - icon_size * 0.5
			),
			Vector2(icon_size, icon_size)
		)
		# GRT-038: the reused bitmap is explicitly scaled to the inline glyph box;
		# native-size TextureRect behavior would explode a 1280px source in this HUD.
		canvas.draw_texture_rect(
			SHOP_GOLD_FLOAT_ICON_TEXTURE,
			icon_rect,
			false,
			Color(1.0, 1.0, 1.0, alpha)
		)
		receipt["draw_ops"] = int(receipt["draw_ops"]) + 3
		receipt["number_draw_count"] = int(receipt["number_draw_count"]) + 1
		receipt["icon_texture_draw_count"] = (
			int(receipt["icon_texture_draw_count"]) + 1
		)
		receipt["icon_texture_path"] = SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH
	return receipt


func _draw_shop_item_tooltip(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var shop_drag_value: Variant = model.get("shop_drag", {})
	if shop_drag_value is Dictionary and not (shop_drag_value as Dictionary).is_empty():
		return
	var tooltip_overlay: Object = render_context.get("shop_item_tooltip_overlay", null)
	if (
		tooltip_overlay == null
		or not tooltip_overlay.has_method("_set_hover_data")
		or not tooltip_overlay.has_method("_draw_dual_item_tooltip")
	):
		return
	var choice: Dictionary = {}
	var action: Dictionary = {}
	var anchor_rect := Rect2()
	var entries: Array = []
	var right_header := ""
	var hovered_owned_index := int(model.get("hovered_owned_index", -1))
	if hovered_owned_index >= 0:
		var owned_items: Array = model.get("shop_owned_items", [])
		var owned_rects: Array = model.get("shop_owned_slot_rects", [])
		if hovered_owned_index >= owned_items.size() or hovered_owned_index >= owned_rects.size():
			return
		if not (owned_items[hovered_owned_index] is Dictionary):
			return
		choice = owned_items[hovered_owned_index] as Dictionary
		if choice.is_empty() or bool(choice.get("empty_slot", false)):
			return
		anchor_rect = owned_rects[hovered_owned_index] as Rect2
		entries = [{
			"text": (
				"판매가 %d 금화 · 원가의 50%%" % int(choice.get("sell_price", 0))
				if bool(choice.get("sellable", false))
				else str(choice.get(
					"unsellable_reason",
					"이 아이템은 판매할 수 없습니다."
				))
			)
		}]
		right_header = str(model.get("shop_player_label", "소지 아이템"))
	else:
		var hovered_index := int(model.get("hovered_index", -1))
		var actions: Array = model.get("actions", [])
		var action_rects: Array = model.get("action_rects", [])
		if hovered_index < 0 or hovered_index >= actions.size() or hovered_index >= action_rects.size():
			return
		if not (actions[hovered_index] is Dictionary) or not (action_rects[hovered_index] is Rect2):
			return
		action = actions[hovered_index] as Dictionary
		if str(action.get("id", "")) == TowerShopNodeModalState.ACTION_END_WORK:
			return
		var payload_value: Variant = action.get("payload", {})
		if not (payload_value is Dictionary):
			return
		var choice_value: Variant = (payload_value as Dictionary).get("choice", {})
		if not (choice_value is Dictionary):
			return
		choice = choice_value as Dictionary
		anchor_rect = action_rects[hovered_index] as Rect2
		entries.append({"text": str(action.get("cost_text", ""))})
		var reason := str(action.get("unavailable_reason", "")).strip_edges()
		entries.append({
			"text": reason if not reason.is_empty() else str(model.get(
				"shop_purchase_available_text",
				"구매 가능"
			))
		})
		right_header = str(model.get("shop_stock_label", "상점 상품"))
	if choice.is_empty() or not anchor_rect.has_area():
		return
	var body := str(choice.get("description", "")).strip_edges()
	if body.is_empty():
		body = "설명이 없습니다."
	var color_value: Variant = choice.get("icon_color", Color(0.78, 0.65, 0.42))
	var color: Color = color_value if color_value is Color else Color(0.78, 0.65, 0.42)
	var data_value: Variant = tooltip_overlay.call(
		"_set_hover_data",
		{},
		str(choice.get("name", action.get("label", ""))),
		str(choice.get("level_text", choice.get("rarity", ""))),
		body,
		color,
		Color.WHITE,
		anchor_rect,
		entries,
		right_header
	)
	if not (data_value is Dictionary):
		return
	tooltip_overlay.call(
		"_draw_dual_item_tooltip",
		canvas,
		data_value as Dictionary,
		model.get("pointer_position", anchor_rect.get_center()),
		model.get("view_size", Vector2(760.0, 750.0)),
		ThemeDB.fallback_font,
		color,
		str(choice.get("name", action.get("label", ""))),
		str(choice.get("level_text", choice.get("rarity", ""))),
		body,
		entries,
		render_context.get("icon_renderer", null)
	)


func _draw_scripted_event_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	var font := ThemeDB.fallback_font
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var scene_portrait := TowerScriptedEventCatalog.is_scene_portrait_kind(str(presentation.get("portrait_kind", "")))
	var title_baseline := _screen_point(
		Vector2(170.0, 68.0) if scene_portrait else Vector2(286.0, 78.0),
		content_scale, content_offset
	)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(presentation.get("title", model.get("title", ""))),
		HORIZONTAL_ALIGNMENT_CENTER,
		420.0 * content_scale,
		maxi(16, int(round(30.0 * content_scale))),
		7,
		Color(0.02, 0.02, 0.025, 0.94)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(presentation.get("title", model.get("title", ""))),
		HORIZONTAL_ALIGNMENT_CENTER,
		420.0 * content_scale,
		maxi(16, int(round(30.0 * content_scale))),
		Color("ead8ad")
	)
	_draw_scripted_event_portrait(canvas, presentation, content_scale)
	var phase := str(presentation.get("phase", ""))
	if phase in ["intro", "reply", "result"]:
		var dialogue_value: Variant = presentation.get("rpg_dialogue", {})
		if dialogue_value is Dictionary and bool(
			(dialogue_value as Dictionary).get("enabled", false)
		):
			var dialogue_model := dialogue_value as Dictionary
			var dialogue_text_color := (
				SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR
				if str(dialogue_model.get("style", "normal")) == "monologue"
				else SCRIPTED_EVENT_NORMAL_TEXT_COLOR
			)
			_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
				canvas,
				dialogue_model,
				bool(render_context.get("node_modal_static_hud_lod", false)),
				false,
				_rpg_dialogue_chrome_bundle(render_context),
				dialogue_text_color,
				# Scene portraits (including absent/missing art) own this whole slot.
				str(presentation.get("portrait_pose", "")) == "shadow"
				or TowerScriptedEventCatalog.is_scene_portrait_kind(str(presentation.get("portrait_kind", "")))
			)
		return
	if phase != "decision":
		return
	var question_rect: Rect2 = presentation.get("question_rect", Rect2())
	canvas.draw_rect(question_rect, Color(0.035, 0.04, 0.055, 0.88), true)
	canvas.draw_rect(question_rect, Color("bfa76e"), false, 2.0 * content_scale)
	var context_line := str(presentation.get("context_line", "")).strip_edges()
	var question_inner := question_rect.grow(-16.0 * content_scale)
	var context_size := maxi(12, int(round(16.0 * content_scale)))
	var question_size := maxi(13, int(round(19.0 * content_scale)))
	var question_top := question_inner.position
	question_top.y += font.get_ascent(context_size if not context_line.is_empty() else question_size)
	if not context_line.is_empty():
		canvas.draw_multiline_string(
			font,
			question_top,
			context_line,
			HORIZONTAL_ALIGNMENT_LEFT,
			question_rect.size.x - 32.0 * content_scale,
			context_size,
			-1,
			Color("c7bfae")
		)
		question_top.y += font.get_multiline_string_size(
			context_line, HORIZONTAL_ALIGNMENT_LEFT, question_inner.size.x, context_size
		).y + 6.0 * content_scale + font.get_ascent(question_size) - font.get_ascent(context_size)
	_last_scripted_event_question_layout = {
		"inner_rect": question_inner,
		"question_baseline": question_top,
		"question_font_size": question_size,
		"question_top": question_top.y - font.get_ascent(question_size),
	}
	canvas.draw_multiline_string(
		font,
		question_top,
		str(presentation.get("question", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		question_rect.size.x - 32.0 * content_scale,
		question_size,
		-1,
		Color("f4ecd8")
	)
	if bool(presentation.get("final_offer", false)) and not scene_portrait:
		var card_rect: Rect2 = presentation.get("final_card_rect", Rect2())
		canvas.draw_rect(card_rect, Color(0.10, 0.085, 0.08, 0.96), true)
		canvas.draw_rect(card_rect, Color("d0ad62"), false, 3.0 * content_scale)
		canvas.draw_circle(
			card_rect.position + Vector2(card_rect.size.x * 0.5, card_rect.size.y * 0.34),
			42.0 * content_scale,
			Color("8f4032")
		)
		canvas.draw_arc(
			card_rect.position + Vector2(card_rect.size.x * 0.5, card_rect.size.y * 0.34),
			50.0 * content_scale,
			0.0,
			TAU,
			48,
			Color("e1c17a"),
			3.0 * content_scale
		)
		canvas.draw_string(
			font,
			card_rect.position + Vector2(18.0, card_rect.size.y * 0.61),
			str(presentation.get("card_title", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			card_rect.size.x - 36.0,
			maxi(15, int(round(23.0 * content_scale))),
			Color("f2dfae")
		)
		canvas.draw_multiline_string(
			font,
			card_rect.position + Vector2(22.0, card_rect.size.y * 0.76),
			str(presentation.get("card_description", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			card_rect.size.x - 44.0,
			maxi(11, int(round(15.0 * content_scale))),
			3,
			Color("d8d0bd")
		)
	_draw_scripted_event_options(canvas, presentation, content_scale, model, render_context)


func _draw_scripted_event_portrait(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float
) -> void:
	if str(presentation.get("portrait_pose", "")) == "absent":
		return
	var rect: Rect2 = presentation.get("portrait_rect", Rect2())
	if not rect.has_area():
		return
	var shadow := str(presentation.get("portrait_pose", "")) == "shadow"
	var portrait_kind := str(presentation.get("portrait_kind", "generic_npc"))
	var scene_portrait := TowerScriptedEventCatalog.is_scene_portrait_kind(portrait_kind)
	if not scene_portrait:
		canvas.draw_rect(
			rect,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR if shadow else Color(0.025, 0.028, 0.035, 0.84),
			true
		)
		canvas.draw_rect(rect, Color("8f7e62"), false, 2.0 * content_scale)
	var portrait_texture: Texture2D = _sanjeok_portrait_art.get_cached_texture(
		str(presentation.get("portrait_kind", "generic_npc")),
		str(presentation.get("portrait_pose", "closed_sleeve"))
	)
	if portrait_kind == "monkey" and portrait_texture == null:
		return
	if portrait_texture != null:
		canvas.draw_texture_rect(
			portrait_texture,
			TowerSanjeokPortraitArt.contain_rect(rect, portrait_texture.get_size()),
			false
		)
	else:
		var center := rect.get_center()
		var head_center := Vector2(center.x, rect.position.y + rect.size.y * 0.27)
		canvas.draw_circle(
			head_center,
			rect.size.x * 0.17,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR if shadow else Color("c2aa8a")
		)
		if not shadow:
			canvas.draw_arc(
				head_center - Vector2(0.0, rect.size.y * 0.035),
				rect.size.x * 0.18,
				PI,
				TAU,
				24,
				Color("d8d0c2"),
				12.0 * content_scale
			)
		canvas.draw_set_transform(rect.position, 0.0, rect.size / Vector2(220.0, 354.0))
		canvas.draw_colored_polygon(
			_scripted_event_shadow_body_points if shadow else _scripted_event_portrait_robe_points,
			SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR if shadow else Color("554846")
		)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sleeve_raised := portrait_kind == "sanjeok" and str(presentation.get("portrait_pose", "")) == "sleeve_raised"
		var arm_y := rect.position.y + rect.size.y * (0.48 if sleeve_raised else 0.62)
		var arm_end_y := rect.position.y + rect.size.y * (0.39 if sleeve_raised else 0.70)
		if not shadow:
			canvas.draw_line(
				Vector2(center.x - rect.size.x * 0.10, arm_y),
				Vector2(rect.position.x + rect.size.x * 0.12, arm_end_y),
				Color("6f5b56"),
				18.0 * content_scale
			)
			canvas.draw_line(
				Vector2(center.x + rect.size.x * 0.10, arm_y),
				Vector2(rect.end.x - rect.size.x * 0.12, arm_end_y),
				Color("6f5b56"),
				18.0 * content_scale
			)
	var speaker := str(presentation.get("speaker", "")).strip_edges()
	if speaker.is_empty():
		return
	var nameplate_rect: Rect2 = presentation.get("nameplate_rect", Rect2())
	if not nameplate_rect.has_area():
		return
	canvas.draw_rect(nameplate_rect, Color(0.08, 0.065, 0.055, 0.96), true)
	canvas.draw_rect(nameplate_rect, Color("c6a966"), false, 2.0 * content_scale)
	canvas.draw_string(
		ThemeDB.fallback_font,
		nameplate_rect.position + Vector2(8.0, nameplate_rect.size.y * 0.68),
		speaker,
		HORIZONTAL_ALIGNMENT_CENTER,
		nameplate_rect.size.x - 16.0,
		maxi(12, int(round(18.0 * content_scale))),
		Color("f2e6c7")
	)


func _draw_scripted_event_options(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	model: Dictionary = {},
	render_context: Dictionary = {}
) -> void:
	var actions_value: Variant = presentation.get("actions", [])
	var rects_value: Variant = presentation.get("action_rects", [])
	if not (actions_value is Array) or not (rects_value is Array):
		return
	var actions := actions_value as Array
	var rects := rects_value as Array
	var selected_index := int(presentation.get("selected_index", 0))
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var action := actions[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		_draw_node_modal_unified_button(
			canvas, rect, action, selected, content_scale,
			_node_modal_button_visual(model, index),
			bool(render_context.get("node_modal_static_hud_lod", false)),
			true, "scripted_event"
		)


func _draw_taiji_elder_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	var font := ThemeDB.fallback_font
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var title_baseline := _screen_point(
		Vector2(126.0, 68.0),
		content_scale,
		content_offset
	)
	canvas.draw_string_outline(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(31.0 * content_scale))),
		7,
		Color(0.02, 0.025, 0.035, 0.92)
	)
	canvas.draw_string(
		font,
		title_baseline,
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		508.0 * content_scale,
		maxi(16, int(round(31.0 * content_scale))),
		Color("efe3b6")
	)
	var phase := str(presentation.get("phase", "dialogue"))
	if phase in ["dialogue", "result"]:
		var dialogue_value: Variant = presentation.get("rpg_dialogue", {})
		if (
			dialogue_value is Dictionary
			and bool((dialogue_value as Dictionary).get("enabled", false))
		):
			_last_rpg_dialogue_draw_receipt = TowerRpgDialogueRenderer.draw(
				canvas,
				dialogue_value as Dictionary,
				bool(render_context.get("node_modal_static_hud_lod", false)),
				bool(render_context.get("taiji_elder_scene_bitmap_ready", false)),
				_rpg_dialogue_chrome_bundle(render_context)
			)
		return
	var source_card_value: Variant = presentation.get("source_card", {})
	var target_card_value: Variant = presentation.get("target_card", {})
	var source_card: Dictionary = (
		source_card_value as Dictionary
		if source_card_value is Dictionary
		else {}
	)
	var target_card: Dictionary = (
		target_card_value as Dictionary
		if target_card_value is Dictionary
		else {}
	)
	var pointer_visuals_value: Variant = presentation.get("pointer_visuals", {})
	var pointer_visuals: Dictionary = (
		pointer_visuals_value as Dictionary
		if pointer_visuals_value is Dictionary
		else {}
	)
	_draw_taiji_elder_offer_card(
		canvas,
		source_card,
		presentation.get("source_card_rect", Rect2()),
		render_context,
		false,
		0,
		pointer_visuals.get("taiji_elder:source", {})
	)
	_draw_taiji_elder_offer_card(
		canvas,
		target_card,
		presentation.get("target_card_rect", Rect2()),
		render_context,
		true,
		1,
		pointer_visuals.get("taiji_elder:target", {})
	)
	_draw_taiji_elder_card_label(
		canvas,
		presentation.get("source_card_rect", Rect2()),
		str(presentation.get("source_card_label", "")),
		content_scale
	)
	_draw_taiji_elder_card_label(
		canvas,
		presentation.get("target_card_rect", Rect2()),
		str(presentation.get("target_card_label", "")),
		content_scale
	)
	var exchange_center := _screen_point(
		Vector2(380.0, 364.0),
		content_scale,
		content_offset
	)
	canvas.draw_circle(exchange_center, 23.0 * content_scale, Color(0.03, 0.04, 0.055, 0.94))
	canvas.draw_arc(
		exchange_center,
		23.0 * content_scale,
		0.0,
		TAU,
		32,
		Color("d8c77f"),
		2.0 * content_scale
	)
	canvas.draw_string(
		font,
		exchange_center + Vector2(-19.0, 7.0) * content_scale,
		"↔",
		HORIZONTAL_ALIGNMENT_CENTER,
		38.0 * content_scale,
		maxi(13, int(round(24.0 * content_scale))),
		Color("f4e7b4")
	)
	if phase == "decision":
		var question_rect: Rect2 = presentation.get("question_rect", Rect2())
		canvas.draw_rect(question_rect, Color(0.025, 0.035, 0.050, 0.93), true)
		canvas.draw_string(
			font,
			question_rect.position + Vector2(0.0, question_rect.size.y * 0.68),
			str(presentation.get("question", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			question_rect.size.x,
			maxi(11, int(round(20.0 * content_scale))),
			Color("fff7db")
		)
		var actions: Array = model.get("actions", [])
		var action_rects: Array = presentation.get("action_rects", [])
		var selected := int(presentation.get("selection", 1))
		for action_index in range(mini(actions.size(), action_rects.size())):
			if actions[action_index] is Dictionary and action_rects[action_index] is Rect2:
				var action := actions[action_index] as Dictionary
				var action_visual_value: Variant = pointer_visuals.get(
					str(action.get("id", "")),
					{}
				)
				var action_visual: Dictionary = (
					action_visual_value as Dictionary
					if action_visual_value is Dictionary
					else {}
				)
				_draw_taiji_elder_decision_button(
					canvas,
					action_rects[action_index] as Rect2,
					action,
					action_index == selected,
					content_scale,
					render_context,
					action_visual,
					action_index == 0
				)
		return
	var result_rect: Rect2 = presentation.get("result_rect", Rect2())
	canvas.draw_rect(result_rect, Color(0.025, 0.035, 0.050, 0.94), true)
	canvas.draw_rect(result_rect, Color("d8c77f"), false, 2.0 * content_scale)
	_draw_taiji_elder_wrapped_text(
		canvas,
		str(presentation.get("result_text", "")),
		result_rect.grow(-14.0 * content_scale),
		maxi(11, int(round(19.0 * content_scale))),
		Color("fff7db"),
		3
	)


func _draw_taiji_elder_card_label(
	canvas: CanvasItem,
	card_rect_value: Variant,
	label: String,
	content_scale: float
) -> Dictionary:
	var copy := label.strip_edges()
	if copy.is_empty() or not (card_rect_value is Rect2):
		return {}
	var card_rect := card_rect_value as Rect2
	if not card_rect.has_area():
		return {}
	var safe_scale := maxf(0.001, content_scale)
	var label_height := 28.0 * safe_scale
	var label_gap := 8.0 * safe_scale
	var label_rect := Rect2(
		Vector2(
			card_rect.position.x,
			card_rect.position.y - label_gap - label_height
		),
		Vector2(card_rect.size.x, label_height)
	)
	canvas.draw_rect(label_rect, Color(0.025, 0.035, 0.050, 0.94), true)
	canvas.draw_rect(
		label_rect,
		Color(0.85, 0.75, 0.45, 0.88),
		false,
		maxf(1.0, 1.5 * safe_scale)
	)
	var font := ThemeDB.fallback_font
	var font_size := maxi(10, int(round(15.0 * safe_scale)))
	var baseline := label_rect.position + Vector2(0.0, label_rect.size.y * 0.71)
	canvas.draw_string_outline(
		font,
		baseline,
		copy,
		HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x,
		font_size,
		maxi(2, int(round(3.0 * safe_scale))),
		Color(0.015, 0.020, 0.028, 0.96)
	)
	canvas.draw_string(
		font,
		baseline,
		copy,
		HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x,
		font_size,
		Color("fff1c2")
	)
	return {
		"text": copy,
		"rect": label_rect,
		"card_rect": card_rect,
	}


func _draw_taiji_elder_figure(
	canvas: CanvasItem,
	content_scale: float,
	content_offset: Vector2
) -> void:
	var center := _screen_point(Vector2(380.0, 310.0), content_scale, content_offset)
	canvas.draw_circle(center + Vector2(0.0, 112.0) * content_scale, 106.0 * content_scale, Color(0.86, 0.80, 0.61, 0.07))
	var robe := PackedVector2Array([
		center + Vector2(-112.0, 160.0) * content_scale,
		center + Vector2(-54.0, 6.0) * content_scale,
		center + Vector2(0.0, -22.0) * content_scale,
		center + Vector2(54.0, 6.0) * content_scale,
		center + Vector2(112.0, 160.0) * content_scale,
	])
	canvas.draw_colored_polygon(robe, Color("232a31"))
	canvas.draw_polyline(robe, Color("d8c77f"), 2.0 * content_scale)
	canvas.draw_circle(center - Vector2(0.0, 54.0) * content_scale, 43.0 * content_scale, Color("d1b789"))
	canvas.draw_arc(center - Vector2(0.0, 55.0) * content_scale, 45.0 * content_scale, PI, TAU, 24, Color("e9e4d3"), 10.0 * content_scale)
	canvas.draw_line(
		center + Vector2(-76.0, 12.0) * content_scale,
		center + Vector2(-105.0, 176.0) * content_scale,
		Color("80613b"),
		7.0 * content_scale
	)
	canvas.draw_arc(center + Vector2(0.0, -42.0) * content_scale, 30.0 * content_scale, 0.18, PI - 0.18, 20, Color("e7e0c7"), 4.0 * content_scale)


func _draw_taiji_elder_offer_card(
	canvas: CanvasItem,
	card: Dictionary,
	rect_value: Variant,
	render_context: Dictionary,
	mythic: bool,
	paper_variant: int,
	pointer_visual_state: Dictionary = {}
) -> void:
	if not (rect_value is Rect2) or not (rect_value as Rect2).has_area():
		return
	var rect := rect_value as Rect2
	var choice := card.duplicate(true)
	if mythic:
		choice["rarity"] = "mythic"
	var action := {
		"id": "taiji_elder:target" if mythic else "taiji_elder:source",
		"label": str(choice.get("name", choice.get("id", ""))),
		"enabled": true,
		"payload": {"choice": choice},
	}
	var card_renderer: Object = render_context.get("card_renderer", null)
	if card_renderer != null and card_renderer.has_method("draw_tower_node_card"):
		var visual_state := build_tower_node_card_visual_state(
			"taiji_elder",
			true,
			[pointer_visual_state],
			0,
			not pointer_visual_state.is_empty(),
			Color("d8c77f")
		)
		card_renderer.call(
			"draw_tower_node_card",
			canvas,
			action,
			rect,
			false,
			render_context.get("icon_renderer", null),
			paper_variant,
			render_context.get("active_item_hud_visuals", null),
			visual_state
		)
		return
	var hover_blend := clampf(float(pointer_visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(pointer_visual_state.get("pressed", false))
	var paint_rect := rect.grow(-3.0) if pressed else rect.grow(3.0 * hover_blend)
	var fill := Color("ead9b5") if mythic else Color("d8c79c")
	if hover_blend > 0.0:
		fill = fill.lightened(0.10 * hover_blend)
	if pressed:
		fill = fill.darkened(0.08)
	canvas.draw_rect(paint_rect, fill, true)
	canvas.draw_rect(
		paint_rect,
		Color("d8a945") if mythic else Color("4f4535"),
		false,
		3.0 + hover_blend
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		paint_rect.position + Vector2(10.0, 36.0),
		str(action.get("label", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		paint_rect.size.x - 20.0,
		16,
		INK
	)


func _draw_taiji_elder_decision_button(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float,
	render_context: Dictionary,
	pointer_visual_state: Dictionary,
	primary: bool
) -> void:
	var hover_blend := clampf(float(pointer_visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var hovered := hover_blend > 0.0
	var pressed := bool(pointer_visual_state.get("pressed", false))
	var card_renderer: Object = render_context.get("card_renderer", null)
	if (
		card_renderer != null
		and card_renderer.has_method("_draw_tower_reward_modal_button")
	):
		card_renderer.call(
			"_draw_tower_reward_modal_button",
			canvas,
			rect,
			str(action.get("label", "")),
			bool(action.get("enabled", true)),
			primary,
			"",
			hovered,
			pressed,
			bool(render_context.get("node_modal_static_hud_lod", false))
		)
		if selected and not hovered and not pressed:
			canvas.draw_rect(
				rect.grow(-5.0 * content_scale),
				Color(1.0, 0.86, 0.47, 0.82),
				false,
				1.5 * content_scale
			)
		return
	_draw_node_modal_unified_button(
		canvas, rect, action, primary, content_scale, pointer_visual_state,
		bool(render_context.get("node_modal_static_hud_lod", false)),
		true, "taiji_fallback"
	)


func _draw_taiji_elder_wrapped_text(
	canvas: CanvasItem,
	text_value: String,
	rect: Rect2,
	font_size: int,
	color: Color,
	max_lines: int
) -> void:
	if text_value.is_empty() or not rect.has_area():
		return
	var font := ThemeDB.fallback_font
	var lines: Array[String] = []
	var current := ""
	for word_value in text_value.split(" ", false):
		var word := str(word_value)
		var candidate := word if current.is_empty() else "%s %s" % [current, word]
		if (
			not current.is_empty()
			and font.get_string_size(
				candidate,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			).x > rect.size.x
		):
			lines.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty():
		lines.append(current)
	if lines.size() > max_lines:
		lines.resize(max_lines)
	var line_height := float(font_size) * 1.34
	var first_baseline := rect.get_center().y - line_height * float(lines.size() - 1) * 0.5 + float(font_size) * 0.36
	for line_index in range(lines.size()):
		canvas.draw_string(
			font,
			Vector2(rect.position.x, first_baseline + float(line_index) * line_height),
			lines[line_index],
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			font_size,
			color
		)


func _draw_guardian_spring_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	var asset_bundle: Dictionary = render_context.get(
		"guardian_spring_presentation_assets",
		{}
	)
	var textures: Dictionary = asset_bundle.get("textures", {})
	var background: Texture2D = textures.get("background", null) as Texture2D
	var statue: Texture2D = textures.get("statue", null) as Texture2D
	var glow: Texture2D = textures.get("glow", null) as Texture2D
	var capsule: Texture2D = textures.get("capsule", null) as Texture2D
	if background == null or statue == null or glow == null or capsule == null:
		return
	var view_size: Vector2 = model.get("view_size", Vector2(760.0, 750.0))
	var view_rect := Rect2(Vector2.ZERO, view_size)
	var background_source := _texture_cover_source_rect(background, view_rect)
	canvas.draw_texture_rect_region(
		background,
		view_rect,
		background_source,
		Color.WHITE,
		false,
		true
	)
	canvas.draw_rect(view_rect, Color(0.015, 0.055, 0.050, 0.18), true)
	_draw_guardian_spring_title(canvas, model)
	# 샘터의 금화·무혼 잔액 행은 상단 띠가 같은 값을 상시 표시하므로 그리지 않는다
	# (사용자 결정 2026-09-13). _draw_guardian_spring_balances/레이아웃 빌더는 씰 계약용으로 유지.
	var phase := str(presentation.get("phase", "statue"))
	if phase in ["ascend", "reveal", "confirm", "absorb", "impact", "prayer", "prayer_result"]:
		if phase == "impact":
			var impact_progress := float(presentation.get("phase_progress", 0.0))
			var impact_elapsed := float(presentation.get("phase_elapsed_sec", 0.0))
			var shake_strength := (1.0 - impact_progress) * 6.0
			canvas.draw_set_transform(
				Vector2(
					sin(impact_elapsed * 91.0),
					cos(impact_elapsed * 73.0)
				) * shake_strength,
				0.0,
				Vector2.ONE
			)
		_draw_guardian_spring_statue(canvas, statue, glow, presentation, true)
		_draw_guardian_spring_ritual(canvas, presentation, render_context)
		if phase == "impact":
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if phase == "confirm":
			_draw_guardian_spring_confirmation(
				canvas, presentation,
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
		return
	if bool(presentation.get("capsule_mode", false)):
		_draw_guardian_spring_capsules(
			canvas,
			model,
			presentation,
			capsule,
			render_context
		)
		return
	_draw_guardian_spring_statue(canvas, statue, glow, presentation, false)
	if phase == "menu":
		_draw_guardian_spring_dialogue(canvas, model, presentation)
		_draw_guardian_spring_menu_actions(canvas, model, render_context)
	else:
		_draw_guardian_spring_statue_prompt(canvas, model, presentation)


func _draw_guardian_spring_title(
	canvas: CanvasItem,
	model: Dictionary
) -> void:
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	var offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	# 상단 띠(후행 패스)가 제목을 덮지 않도록 띠 하단 + 10px 아래로 내린다(사용자 신고 2026-09-14).
	var reserved_bottom := float(model.get("top_bar_reserved_bottom", 0.0))
	var title_top := offset.y + 24.0 * scale_value
	if reserved_bottom > 0.0:
		title_top = maxf(title_top, reserved_bottom + 10.0 * scale_value)
	var title_rect := Rect2(
		Vector2(offset.x + 190.0 * scale_value, title_top),
		Vector2(380.0, 54.0) * scale_value
	)
	canvas.draw_rect(title_rect, Color(0.02, 0.09, 0.075, 0.78), true)
	canvas.draw_line(
		Vector2(title_rect.position.x + 18.0 * scale_value, title_rect.end.y),
		Vector2(title_rect.end.x - 18.0 * scale_value, title_rect.end.y),
		Color(0.82, 0.72, 0.42, 0.86),
		2.0 * scale_value
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(title_rect.position.x, title_rect.position.y + 37.0 * scale_value),
		str(model.get("title", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		title_rect.size.x,
		maxi(16, int(round(28.0 * scale_value))),
		Color(0.96, 0.91, 0.73)
	)


func build_guardian_spring_balance_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var entries: Array[Dictionary] = []
	for source in [
		{"currency": "gold", "rect": Rect2(28.0, 24.0, 140.0, 34.0)},
		{"currency": "muhon", "rect": Rect2(28.0, 62.0, 140.0, 34.0)},
	]:
		var entry_rect := _screen_rect(
			source.get("rect", Rect2()),
			safe_scale,
			content_offset
		)
		var icon_size := 18.0 * safe_scale
		var icon_center := Vector2(
			entry_rect.position.x + 10.0 * safe_scale + icon_size * 0.5,
			entry_rect.get_center().y
		)
		var text_left := icon_center.x + icon_size * 0.5 + 7.0 * safe_scale
		entries.append({
			"currency": str(source.get("currency", "")),
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {"entries": entries}


func _draw_guardian_spring_balances(canvas: CanvasItem, model: Dictionary) -> void:
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var layout := build_guardian_spring_balance_layout(
		content_scale,
		model.get("content_offset", Vector2.ZERO)
	)
	var entries: Array = layout.get("entries", [])
	if entries.size() != 2:
		return
	_draw_balance_entry(
		canvas,
		entries[0] as Dictionary,
		str(model.get("gold_text", "")),
		content_scale
	)
	_draw_balance_entry(
		canvas,
		entries[1] as Dictionary,
		str(model.get("muhon_text", "")),
		content_scale
	)


func _draw_guardian_spring_statue(
	canvas: CanvasItem,
	statue: Texture2D,
	glow: Texture2D,
	presentation: Dictionary,
	ritual: bool
) -> void:
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	if not statue_rect.has_area():
		return
	canvas.draw_texture_rect(statue, statue_rect, false, Color.WHITE)
	var glow_alpha := 0.0
	if ritual:
		var ritual_elapsed := float(presentation.get("ritual_elapsed_sec", 0.0))
		# Keep the approved filled core luminous without washing out the three
		# modular ritual pieces layered above it.
		glow_alpha = 0.44 + 0.16 * sin(ritual_elapsed * 7.0)
	elif bool(presentation.get("statue_hovered", false)):
		glow_alpha = 0.92
		if bool(presentation.get("statue_pressed", false)):
			glow_alpha = 1.0
	if glow_alpha > 0.0:
		# GRT-047/GRT-057: only the approved alpha-matched silhouette texture is
		# modulated. No rectangular halo is drawn behind transparent pixels.
		canvas.draw_texture_rect(
			glow,
			statue_rect,
			false,
			Color(1.0, 1.0, 1.0, glow_alpha)
		)


func _draw_guardian_spring_statue_prompt(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	var prompt_rect := Rect2(
		Vector2(statue_rect.position.x - 30.0, statue_rect.end.y + 10.0),
		Vector2(statue_rect.size.x + 60.0, 34.0)
	)
	canvas.draw_rect(prompt_rect, Color(0.02, 0.08, 0.07, 0.68), true)
	canvas.draw_string(
		ThemeDB.fallback_font,
		prompt_rect.position + Vector2(0.0, prompt_rect.size.y * 0.72),
		str(model.get("guardian_spring_prompt_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		prompt_rect.size.x,
		14,
		Color(0.91, 0.93, 0.78)
	)


func _draw_guardian_spring_dialogue(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var dialogue_rect: Rect2 = presentation.get("dialogue_rect", Rect2())
	if not dialogue_rect.has_area():
		return
	canvas.draw_rect(dialogue_rect, Color(0.02, 0.08, 0.07, 0.88), true)
	canvas.draw_rect(dialogue_rect, Color(0.77, 0.70, 0.43, 0.82), false, 2.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		dialogue_rect.position + Vector2(0.0, dialogue_rect.size.y * 0.67),
		str(model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		dialogue_rect.size.x,
		maxi(13, int(round(16.0 * float(model.get("content_scale", 1.0))))),
		Color(0.96, 0.93, 0.80)
	)


func _draw_guardian_spring_menu_actions(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var actions: Array = model.get("actions", [])
	var rects: Array = model.get("action_rects", [])
	var visuals: Array = model.get("interaction_visuals", [])
	var selected_index := int(model.get("selected_index", 0))
	var card_renderer: Object = render_context.get("card_renderer", null)
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var rect := rects[index] as Rect2
		if not rect.has_area():
			continue
		var action := actions[index] as Dictionary
		if str(action.get("id", "")) == "end_work":
			_draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			continue
		if card_renderer != null and card_renderer.has_method("draw_tower_node_card"):
			var visual_state: Dictionary = (
				(visuals[index] as Dictionary).duplicate(true)
				if index < visuals.size() and visuals[index] is Dictionary
				else {}
			)
			visual_state["node_accent"] = Color(0.34, 0.86, 0.68)
			card_renderer.call(
				"draw_tower_node_card",
				canvas,
				action,
				rect,
				index == selected_index,
				render_context.get("icon_renderer", null),
				index,
				render_context.get("active_item_hud_visuals", null),
				visual_state
			)
		else:
			_draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)


func _draw_guardian_spring_ritual(
	canvas: CanvasItem,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	if str(presentation.get("phase", "")) == "prayer_result":
		SpringPrayerResultRenderer.draw(canvas, presentation, render_context)
		return
	var statue_rect: Rect2 = presentation.get("statue_rect", Rect2())
	var center := statue_rect.position + Vector2(
		statue_rect.size.x * 0.50,
		statue_rect.size.y * 0.47
	)
	var progress := float(presentation.get("phase_progress", 0.0))
	var pulse := 0.72 + 0.28 * sin(float(presentation.get("ritual_elapsed_sec", 0.0)) * 3.4)
	# CF: 절차 FX 호스트(구운 조각 + 전용 셰이더 + GPUParticles2D + Tween)를 실제
	# 캔버스에 붙이고 이번 프레임 위상으로 동기화한다. 아래 즉시모드 겹은 그대로
	# 남는다 — 호스트는 그 위에 빛을 더하지 기존 겹을 대체하지 않는다.
	_sync_guardian_spring_ritual_fx(canvas, presentation, center)
	var asset_bundle: Dictionary = render_context.get("guardian_spring_presentation_assets", {})
	var textures: Dictionary = asset_bundle.get("textures", {})
	var backplate: Texture2D = textures.get("ritual_backplate", null) as Texture2D
	var ring: Texture2D = textures.get("ritual_ring", null) as Texture2D
	var shard: Texture2D = textures.get("soul_seal_shard", null) as Texture2D
	var ritual_rect := Rect2(center - Vector2(150.0, 150.0), Vector2(300.0, 300.0))
	if backplate != null:
		canvas.draw_texture_rect(backplate, ritual_rect, false, Color(1.0, 1.0, 1.0, 0.42 * pulse))
	if ring != null:
		canvas.draw_texture_rect(ring, ritual_rect.grow(18.0), false, Color(1.0, 1.0, 1.0, 0.76 * pulse))
	if shard != null:
		for shard_index in range(4):
			var shard_angle := float(shard_index) * TAU / 4.0 + 0.38
			var shard_center := center + Vector2(cos(shard_angle), sin(shard_angle)) * 126.0
			canvas.draw_texture_rect(
				shard,
				Rect2(shard_center - Vector2(24.0, 24.0), Vector2(48.0, 48.0)),
				false,
				Color(1.0, 1.0, 1.0, 0.58 + 0.18 * pulse)
			)
	# Deterministic motes keep presentation randomness out of authoritative RNG.
	var elapsed := float(presentation.get("ritual_elapsed_sec", 0.0))
	for point_index in range(8):
		var phase := elapsed * (1.4 + float(point_index % 3) * 0.18) + float(point_index) * 1.91
		var radius := 42.0 + float((point_index * 17) % 68)
		var point := center + Vector2(cos(phase), sin(phase * 0.83)) * radius
		canvas.draw_circle(
			point,
			2.2 + float(point_index % 3),
			Color(0.76, 1.0, 0.90, 0.34 + 0.28 * pulse)
		)
	if str(presentation.get("operation", "")) == "prayer":
		return
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	if icon_renderer == null or not icon_renderer.has_method("draw_icon"):
		return
	var icon_rect: Rect2 = presentation.get("ritual_icon_rect", Rect2())
	if bool(presentation.get("acquisition_started", false)):
		var source_rect: Rect2 = presentation.get("ritual_icon_source_rect", icon_rect)
		var effect := {
			"progress": float(presentation.get("acquisition_progress", 0.0)),
			"target_pos": presentation.get("acquisition_target_pos", Vector2(380.0, 690.0)),
			# Guardian Spring uses only the head glyph: one 16-op fallback instead
			# of the former three trail glyphs plus head (about 64 ops total).
			"trail_count": 0,
		}
		# Reuse the existing Tower Chosik card-to-slot absorption geometry and trail.
		var card_renderer: Object = render_context.get("card_renderer", null)
		if (
			card_renderer != null
			and card_renderer.has_method("draw_tower_acquisition_absorption")
			and card_renderer.has_method("build_tower_acquisition_absorbing_rect")
		):
			card_renderer.call(
				"draw_tower_acquisition_absorption",
				canvas,
				source_rect,
				effect
			)
			var animated_rect_value: Variant = card_renderer.call(
				"build_tower_acquisition_absorbing_rect",
				source_rect,
				effect
			)
			if animated_rect_value is Rect2:
				icon_rect = animated_rect_value as Rect2
	canvas.draw_circle(
		icon_rect.get_center(),
		maxf(4.0, minf(icon_rect.size.x, icon_rect.size.y) * 0.54),
		Color(0.04, 0.17, 0.14, 0.88)
	)
	icon_renderer.call(
		"draw_icon",
		canvas,
		"unlock_soul_summon_art",
		icon_rect,
		1.0,
		true
	)
	if str(presentation.get("phase", "")) == "impact":
		var impact_center: Vector2 = presentation.get(
			"acquisition_target_pos",
			Vector2(380.0, 690.0)
		)
		canvas.draw_circle(
			impact_center,
			lerpf(18.0, 62.0, progress),
			Color(0.76, 1.0, 0.88, (1.0 - progress) * 0.20)
		)
		canvas.draw_circle(
			impact_center,
			lerpf(10.0, 34.0, progress),
			Color(0.94, 1.0, 0.82, (1.0 - progress) * 0.34)
		)


# 호스트는 배틀 씬 캔버스의 자식으로 붙는다. 타워 풀스크린 서피스는 캔버스
# 변환 없이 화면 좌표로 그려지므로, 이미 스케일된 statue_rect 중심을 자식
# 노드 좌표로 그대로 쓸 수 있다.
func _sync_guardian_spring_ritual_fx(
	canvas: CanvasItem,
	presentation: Dictionary,
	center: Vector2
) -> bool:
	var host_value: Variant = presentation.get("ritual_fx_host", null)
	if not (host_value is Node2D):
		return false
	var host := host_value as Node2D
	if not is_instance_valid(host) or not host.has_method("sync_ritual"):
		return false
	return bool(host.call("sync_on_canvas", canvas, {
		"phase": str(presentation.get("phase", "")),
		"operation": str(presentation.get("operation", "")),
		"phase_progress": float(presentation.get("phase_progress", 0.0)),
		"ritual_elapsed_sec": float(presentation.get("ritual_elapsed_sec", 0.0)),
		"content_scale": float(presentation.get("content_scale", 1.0)),
		"center": center,
		"confirmation_panel_rect": presentation.get("confirmation_panel_rect", Rect2()),
		"acquisition_target_pos": presentation.get("acquisition_target_pos", center),
	}))


func _draw_guardian_spring_confirmation(
	canvas: CanvasItem,
	presentation: Dictionary,
	reduced_lod: bool = false
) -> void:
	var panel: Rect2 = presentation.get("confirmation_panel_rect", Rect2())
	var no_rect: Rect2 = presentation.get("confirmation_no_rect", Rect2())
	var yes_rect: Rect2 = presentation.get("confirmation_yes_rect", Rect2())
	if not panel.has_area():
		return
	canvas.draw_rect(panel, Color(0.015, 0.07, 0.06, 0.96), true)
	canvas.draw_rect(panel, Color(0.70, 0.91, 0.70, 0.88), false, 2.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		panel.position + Vector2(20.0, 60.0),
		str(presentation.get("confirmation_question", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		panel.size.x - 40.0,
		20,
		Color(0.95, 0.96, 0.82)
	)
	var selection := int(presentation.get("confirmation_selection", 0))
	for button_index in range(2):
		var rect := no_rect if button_index == 0 else yes_rect
		var selected := selection == button_index
		_draw_node_modal_unified_button(
			canvas, rect, {
				"id": "confirmation_no" if button_index == 0 else "confirmation_yes",
				"label": str(presentation.get(
					"confirmation_no_text" if button_index == 0 else "confirmation_yes_text", ""
				)),
			}, button_index == 1,
			maxf(0.001, float(presentation.get("content_scale", 1.0))),
			{"hover_blend": 1.0 if selected else 0.0}, reduced_lod,
			true, "guardian_spring_confirmation"
		)


func _draw_guardian_spring_capsules(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	capsule_texture: Texture2D,
	render_context: Dictionary
) -> void:
	var actions: Array = model.get("actions", [])
	var rects: Array = model.get("action_rects", [])
	var selected_index := int(model.get("selected_index", 0))
	var hovered_index := int(model.get("hovered_index", -1))
	var icon_renderer: Object = render_context.get("icon_renderer", null)
	for index in range(mini(actions.size(), rects.size())):
		if not (actions[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var action := actions[index] as Dictionary
		var rect := rects[index] as Rect2
		if not rect.has_area():
			continue
		var payload_value: Variant = action.get("payload", {})
		var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
		var operation := str(payload.get("operation", ""))
		if operation not in ["first_pick", "browse_candidate"]:
			_draw_modal_action_row(
				canvas,
				rect,
				action,
				index == selected_index,
				maxf(0.001, float(model.get("content_scale", 1.0))),
				_node_modal_button_visual(model, index),
				bool(render_context.get("node_modal_static_hud_lod", false))
			)
			continue
		var active := bool(action.get("enabled", true))
		var portrait_rect := Rect2(
			rect.position + Vector2(rect.size.x * 0.26, rect.size.y * 0.24),
			Vector2(rect.size.x * 0.48, rect.size.y * 0.52)
		)
		canvas.draw_circle(
			portrait_rect.get_center(),
			minf(portrait_rect.size.x, portrait_rect.size.y) * 0.54,
			Color(0.025, 0.11, 0.10, 0.88)
		)
		var pet_id := str(payload.get("pet_id", ""))
		var portrait_drawn := (
			icon_renderer != null
			and icon_renderer.has_method("draw_guardian_portrait")
			and bool(icon_renderer.call(
				"draw_guardian_portrait",
				canvas,
				pet_id,
				portrait_rect,
				1.0,
				active
			))
		)
		if _guardian_spring_capsule_draw_observer_for_tests.is_valid():
			_guardian_spring_capsule_draw_observer_for_tests.call(
				pet_id,
				icon_renderer == null,
				portrait_drawn,
				not portrait_drawn
			)
		if not portrait_drawn:
			canvas.draw_circle(
				portrait_rect.get_center(),
				minf(portrait_rect.size.x, portrait_rect.size.y) * 0.24,
				Color(0.34, 0.78, 0.65, 0.84 if active else 0.42)
			)
		canvas.draw_texture_rect(
			capsule_texture,
			rect,
			false,
			Color.WHITE if active else Color(0.56, 0.56, 0.56, 0.78)
		)
		if index == selected_index or index == hovered_index:
			canvas.draw_line(
				rect.position + Vector2(rect.size.x * 0.20, rect.size.y * 0.10),
				rect.position + Vector2(rect.size.x * 0.80, rect.size.y * 0.10),
				Color(1.0, 0.91, 0.55, 0.96),
				3.0
			)
		if operation == "browse_candidate":
			var cost_text := str(action.get("cost_text", "")).strip_edges()
			if not cost_text.is_empty():
				var price_rect := Rect2(
					rect.position + Vector2(rect.size.x * 0.19, rect.size.y * 0.14),
					Vector2(rect.size.x * 0.62, rect.size.y * 0.10)
				)
				canvas.draw_rect(price_rect, Color(0.035, 0.12, 0.105, 0.94), true)
				canvas.draw_rect(price_rect, Color(0.98, 0.76, 0.31, 0.92), false, 1.5)
				canvas.draw_string(
					ThemeDB.fallback_font,
					price_rect.position + Vector2(0.0, price_rect.size.y * 0.73),
					cost_text,
					HORIZONTAL_ALIGNMENT_CENTER,
					price_rect.size.x,
					12,
					Color(1.0, 0.88, 0.48) if active else Color(0.66, 0.61, 0.44)
				)
		var label_rect := Rect2(
			rect.position + Vector2(rect.size.x * 0.12, rect.size.y * 0.78),
			Vector2(rect.size.x * 0.76, rect.size.y * 0.13)
		)
		canvas.draw_rect(label_rect, Color(0.015, 0.07, 0.065, 0.78), true)
		canvas.draw_string(
			ThemeDB.fallback_font,
			label_rect.position + Vector2(0.0, label_rect.size.y * 0.70),
			str(action.get("label", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			label_rect.size.x,
			13,
			Color(0.96, 0.92, 0.77) if active else Color(0.60, 0.61, 0.58)
		)
	if hovered_index >= 0 and hovered_index < actions.size():
		var hovered_action_value: Variant = actions[hovered_index]
		if hovered_action_value is Dictionary:
			_draw_guardian_spring_capsule_tooltip(
				canvas,
				hovered_action_value as Dictionary,
				model,
				render_context
			)
	_draw_guardian_spring_capsule_status(canvas, model, presentation)


func _draw_guardian_spring_capsule_tooltip(
	canvas: CanvasItem,
	action: Dictionary,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var tooltip := build_guardian_spring_capsule_tooltip_model(action, model)
	if tooltip.is_empty():
		return
	var tooltip_rect: Rect2 = tooltip.get("rect", Rect2())
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	canvas.draw_rect(tooltip_rect, Color(0.015, 0.065, 0.058, 0.94), true)
	canvas.draw_rect(tooltip_rect, Color(0.82, 0.73, 0.44, 0.88), false, 2.0 * scale_value)
	var font := ThemeDB.fallback_font
	canvas.draw_string(
		font,
		tooltip_rect.position + Vector2(16.0, 26.0) * scale_value,
		str(tooltip.get("name", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		tooltip_rect.size.x - 32.0 * scale_value,
		maxi(12, int(round(17.0 * scale_value))),
		Color(0.98, 0.92, 0.72)
	)
	if bool(tooltip.get("name_only", false)):
		return
	var description_lines: Array = tooltip.get("detail_lines", [])
	for line_index in range(description_lines.size()):
		canvas.draw_string(
			font,
			tooltip_rect.position + Vector2(16.0, 52.0 + float(line_index) * 20.0) * scale_value,
			str(description_lines[line_index]),
			HORIZONTAL_ALIGNMENT_LEFT,
			tooltip_rect.size.x - 32.0 * scale_value,
			maxi(11, int(round(13.0 * scale_value))),
			Color(0.84, 0.91, 0.83)
		)
	canvas.draw_string(
		font,
		tooltip_rect.position + Vector2(16.0, tooltip_rect.size.y - 13.0 * scale_value),
		str(tooltip.get("cost_text", "")),
		HORIZONTAL_ALIGNMENT_RIGHT,
		tooltip_rect.size.x - 32.0 * scale_value,
		maxi(11, int(round(13.0 * scale_value))),
		Color(0.98, 0.78, 0.40)
	)
	var card_renderer: Object = render_context.get("card_renderer", null)
	if card_renderer != null and card_renderer.has_method("build_tower_node_hover_detail_layout"):
		# Consume the canonical semantic row builder even though the capsule owns
		# the visual chrome. First-pick blind/full-preview policy remains action data.
		card_renderer.call("build_tower_node_hover_detail_layout", action, tooltip_rect)


func build_guardian_spring_capsule_tooltip_model(
	action: Dictionary,
	model: Dictionary
) -> Dictionary:
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	var choice_value: Variant = payload.get("choice", {})
	var choice: Dictionary = choice_value as Dictionary if choice_value is Dictionary else {}
	var operation := str(payload.get("operation", ""))
	if operation not in ["first_pick", "browse_candidate"]:
		return {}
	var scale_value := maxf(0.001, float(model.get("content_scale", 1.0)))
	var offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var name_only := operation == "browse_candidate"
	var tooltip_rect := Rect2(
		offset + Vector2(74.0, 472.0) * scale_value,
		Vector2(612.0, 52.0 if name_only else 128.0) * scale_value
	)
	var description := str(choice.get("description", "")).strip_edges()
	var description_lines: Array = Array(description.split("\n", false))
	var max_description_lines := 1 if bool(choice.get("guardian_blind_preview", false)) else 3
	return {
		"rect": tooltip_rect,
		"name": str(choice.get("name", action.get("label", ""))),
		"name_only": name_only,
		"detail_lines": (
			[] if name_only
			else description_lines.slice(0, mini(max_description_lines, description_lines.size()))
		),
		"cost_text": "" if name_only else str(action.get("cost_text", "")),
	}


func _draw_guardian_spring_capsule_status(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	var dialogue_rect: Rect2 = presentation.get("dialogue_rect", Rect2())
	if not dialogue_rect.has_area():
		return
	canvas.draw_rect(dialogue_rect, Color(0.02, 0.08, 0.07, 0.82), true)
	canvas.draw_string(
		ThemeDB.fallback_font,
		dialogue_rect.position + Vector2(0.0, dialogue_rect.size.y * 0.68),
		str(model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		dialogue_rect.size.x,
		14,
		Color(0.94, 0.91, 0.77)
	)


func _draw_node_modal_page_controls(
	canvas: CanvasItem,
	model: Dictionary,
	_node_accent: Color,
	content_scale: float,
	reduced_lod: bool = false
) -> void:
	var page_count := maxi(1, int(model.get("page_count", 1)))
	if page_count <= 1:
		return
	var visible_page := clampi(int(model.get("visible_page", 0)), 0, page_count - 1)
	var hovered_direction := int(model.get("hovered_page_direction", 0))
	var pressed_direction := int(model.get("pressed_page_direction", 0))
	var font := ThemeDB.fallback_font
	for spec in [
		{
			"direction": -1,
			"rect": model.get("page_previous_rect", Rect2()),
			"label": "‹",
			"enabled": visible_page > 0,
		},
		{
			"direction": 1,
			"rect": model.get("page_next_rect", Rect2()),
			"label": "›",
			"enabled": visible_page < page_count - 1,
		},
	]:
		var rect: Rect2 = spec.get("rect", Rect2())
		if not rect.has_area():
			continue
		var direction := int(spec.get("direction", 0))
		var enabled := bool(spec.get("enabled", false))
		var hovered := direction == hovered_direction
		var pressed := direction == pressed_direction
		var visual_rect := Rect2(
			Vector2(rect.get_center().x - 20.0 * content_scale, rect.position.y),
			Vector2(40.0 * content_scale, rect.size.y)
		)
		var receipt: Dictionary = _campfire_unified_button_drawer.draw_chrome(
			canvas, visual_rect, enabled, false, hovered, pressed, reduced_lod
		)
		receipt.merge({
			"surface": "page_control", "action_id": "page_previous" if direction < 0 else "page_next",
			"hit_rect": rect, "visual_rect": visual_rect, "enabled": enabled,
			"glyph": str(spec.get("label", "")), "glyph_rect": rect,
		})
		_last_node_modal_button_draw_receipts.append(receipt)
		# The 40px Vulkan sample retains a legible centered icon. Arrow controls
		# deliberately use the glyph rect, not the text button's 34px side insets.
		canvas.draw_string(
			font,
			rect.position + Vector2(0.0, rect.size.y * 0.73 + (2.0 if pressed and enabled else 0.0)),
			str(spec.get("label", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			maxi(12, int(round(24.0 * content_scale))),
			PAPER if enabled else Color(SEALED, 0.86)
		)
	var label_rect: Rect2 = model.get("page_label_rect", Rect2())
	if label_rect.has_area():
		canvas.draw_string(
			font,
			label_rect.position + Vector2(0.0, label_rect.size.y * 0.70),
			"%d / %d" % [visible_page + 1, page_count],
			HORIZONTAL_ALIGNMENT_CENTER,
			label_rect.size.x,
			maxi(10, int(round(14.0 * content_scale))),
			INK_SOFT
		)
func _draw_training_stage_layout(
	canvas: CanvasItem,
	model: Dictionary,
	content_scale: float,
	render_context: Dictionary = {}
) -> void:
	var stage_rect: Rect2 = model.get("training_stage_rect", Rect2())
	if not stage_rect.has_area():
		return
	var presentation: Object = render_context.get("training_stage_presentation", null)
	var visual_model: Dictionary = (
		presentation.get_visual_model()
		if presentation != null and presentation.has_method("get_visual_model")
		else {}
	)
	var timing_presentation: Object = render_context.get(
		"training_timing_presentation",
		null
	)
	var timing_model: Dictionary = (
		timing_presentation.get_visual_model()
		if timing_presentation != null
		and timing_presentation.has_method("get_visual_model")
		else {}
	)
	var shake_offset: Vector2 = _vector2(
		visual_model.get("stage_shake_offset", Vector2.ZERO)
	) * content_scale
	var shaken_stage_rect := Rect2(stage_rect.position + shake_offset, stage_rect.size)
	var uses_training_c01: bool = _training_ui_art_catalog.is_ready()
	var stage_content_rect := shaken_stage_rect
	if uses_training_c01 and _draw_training_ui_art_texture(
		canvas,
		TowerTrainingUiArtCatalog.ROLE_STAGE_PANEL,
		shaken_stage_rect
	):
		# The promoted source has a 12px transparent perimeter. All plane fills stay
		# inside an even deeper inset so no rectangle can show through that margin.
		stage_content_rect = shaken_stage_rect.grow(-12.0 * content_scale)
		_training_ui_c01_last_draw_receipt["stage_panel_draw_count"] = 1
	# S3 remains inside the existing fullscreen renderer. There is no Node host,
	# so GRT-039 cannot acquire a (0,0) spawn transform or physics interpolation;
	# only the training-stage coordinates below receive the bounded shake offset.
	if not uses_training_c01:
		canvas.draw_rect(shaken_stage_rect, Color(0.12, 0.075, 0.052, 0.94), true)
		for band_index in range(4):
			var band_progress := float(band_index) / 3.0
			var band_rect := Rect2(
				shaken_stage_rect.position + Vector2(
					0.0,
					shaken_stage_rect.size.y * band_progress * 0.58
				),
				Vector2(shaken_stage_rect.size.x, shaken_stage_rect.size.y * 0.20 + 1.0)
			)
			canvas.draw_rect(
				band_rect,
				Color(0.36, 0.22, 0.13, 0.055 + band_progress * 0.025),
				true
			)
	var floor_rect := Rect2(
		stage_content_rect.position + Vector2(0.0, stage_content_rect.size.y * 0.61),
		Vector2(stage_content_rect.size.x, stage_content_rect.size.y * 0.39)
	)
	canvas.draw_rect(
		floor_rect,
		Color(0.23, 0.13, 0.075, 0.34 if uses_training_c01 else 0.90),
		true
	)
	var player_slot: Rect2 = model.get("training_player_slot_rect", Rect2())
	player_slot.position += shake_offset
	var dummy_slot: Rect2 = model.get("training_dummy_slot_rect", Rect2())
	dummy_slot.position += shake_offset
	_draw_training_slot_shadow(
		canvas,
		player_slot,
		stage_content_rect,
		content_scale
	)
	_draw_training_slot_shadow(
		canvas,
		dummy_slot,
		stage_content_rect,
		content_scale
	)
	if bool(visual_model.get("aura_active", false)):
		_draw_training_judgment_aura(
			canvas,
			player_slot,
			content_scale,
			str(visual_model.get("judgment_kind", "base")),
			float(visual_model.get("aura_progress", 0.0))
		)
	_draw_training_character(
		canvas,
		player_slot,
		stage_content_rect,
		content_scale,
		visual_model
	)
	var dummy_pivot := _draw_training_dummy(
		canvas,
		dummy_slot,
		stage_content_rect,
		content_scale,
		float(visual_model.get("dummy_rotation_radians", 0.0))
	)
	if bool(visual_model.get("impact_active", false)):
		_draw_training_impact_effect(
			canvas,
			dummy_pivot,
			content_scale,
			float(visual_model.get("impact_progress", 0.0)),
			float(visual_model.get("dummy_rotation_radians", 0.0)),
			visual_model.get("impact_directions", []),
			visual_model.get("impact_point_offsets", [])
		)
	if bool(visual_model.get("message_active", false)):
		_draw_training_judgment_message(
			canvas,
			stage_rect,
			content_scale,
			str(visual_model.get("message_text", "")),
			str(visual_model.get("judgment_kind", "base")),
			float(visual_model.get("message_progress", 0.0))
		)
	if bool(timing_model.get("visible", false)):
		_draw_training_timing_gauge(
			canvas,
			stage_rect,
			content_scale,
			timing_model
		)


func _draw_training_timing_gauge(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	model: Dictionary
) -> void:
	var gauge_rect := Rect2(
		stage_rect.position + Vector2(24.0, 11.0) * content_scale,
		Vector2(stage_rect.size.x - 48.0 * content_scale, 29.0 * content_scale)
	)
	if not gauge_rect.has_area():
		return
	var track_rect := build_training_timing_gauge_track_rect(gauge_rect)
	var use_bitmap_chrome := _has_training_timing_gauge_assets()
	if use_bitmap_chrome:
		canvas.draw_rect(track_rect, Color(0.055, 0.045, 0.038, 0.98), true)
	else:
		_draw_training_timing_gauge_procedural_frame(
			canvas,
			gauge_rect,
			track_rect,
			content_scale
		)
	# GRT-018 guard: consume the state's precomputed zone boundaries so the
	# three color blocks can never drift from the judgment math.
	var critical_start := clampf(
		float(model.get("critical_start", 0.5)), 0.0, 1.0
	)
	var critical_end := clampf(
		float(model.get("critical_end", critical_start)), critical_start, 1.0
	)
	var great_left_start := clampf(
		float(model.get("great_left_start", critical_start)), 0.0, critical_start
	)
	var great_right_end := clampf(
		float(model.get("great_right_end", critical_end)), critical_end, 1.0
	)
	var zone_layout := build_training_timing_gauge_zone_layout(
		track_rect,
		great_left_start,
		critical_start,
		critical_end,
		great_right_end,
		1.0 * content_scale
	)
	var zone_rects: Array = zone_layout.get("zone_rects", [])
	var inset_zone_rects: Array = zone_layout.get("inset_zone_rects", [])
	if zone_rects.size() != 3 or inset_zone_rects.size() != 3:
		return
	for zone_index in range(zone_rects.size()):
		var zone_rect: Rect2 = zone_rects[zone_index]
		var inset_zone_rect: Rect2 = inset_zone_rects[zone_index]
		var is_critical_zone := zone_index == 1
		canvas.draw_rect(
			zone_rect,
			Color(0.68, 0.045, 0.028, 0.94)
			if is_critical_zone
			else Color(0.13, 0.34, 0.54, 0.72),
			true
		)
		if inset_zone_rect.has_area():
			canvas.draw_rect(
				inset_zone_rect,
				Color(1.0, 0.20, 0.08, 0.24)
				if is_critical_zone
				else Color(0.30, 0.58, 0.76, 0.18),
				true
			)
	if use_bitmap_chrome:
		_draw_training_timing_gauge_bitmap_frame(canvas, gauge_rect)
	var pendulum_position := clampf(float(model.get("pendulum_position", 0.0)), 0.0, 1.0)
	var marker_x := track_rect.position.x + track_rect.size.x * pendulum_position
	var marker_color := Color(0.98, 0.91, 0.70, 1.0)
	var marker_modulate := Color.WHITE
	match str(model.get("judgment_kind", "")):
		"critical":
			marker_color = Color(1.0, 0.35, 0.16, 1.0)
			marker_modulate = marker_color
		"great":
			marker_color = Color(0.38, 0.78, 1.0, 1.0)
			marker_modulate = marker_color
	if use_bitmap_chrome:
		_draw_training_timing_gauge_bitmap_pointer(
			canvas,
			gauge_rect,
			marker_x,
			marker_modulate
		)
	else:
		_draw_training_timing_gauge_procedural_pointer(
			canvas,
			gauge_rect,
			track_rect,
			marker_x,
			marker_color,
			content_scale
		)


func _draw_training_timing_gauge_procedural_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	track_rect: Rect2,
	content_scale: float
) -> void:
	canvas.draw_rect(
		gauge_rect.grow(3.0 * content_scale),
		Color(0.03, 0.018, 0.012, 0.34),
		true
	)
	canvas.draw_rect(gauge_rect, Color(0.16, 0.095, 0.045, 0.98), true)
	canvas.draw_rect(track_rect, Color(0.055, 0.045, 0.038, 0.98), true)


func _draw_training_timing_gauge_bitmap_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2
) -> void:
	# Manual nine-patch keeps the ornamental caps and rail thickness stable while
	# only the approved quiet center spans stretch with the live gauge width.
	var destination_center_rect := build_training_timing_gauge_track_rect(gauge_rect)
	var left_width := destination_center_rect.position.x - gauge_rect.position.x
	var right_width := gauge_rect.end.x - destination_center_rect.end.x
	var top_height := destination_center_rect.position.y - gauge_rect.position.y
	var bottom_height := gauge_rect.end.y - destination_center_rect.end.y
	var center_width := destination_center_rect.size.x
	var center_height := destination_center_rect.size.y
	var source_center_width := (
		TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT
	)
	var source_center_height := (
		TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
	)
	var destination_center := destination_center_rect.position
	var source_center := Vector2(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
		TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(gauge_rect.position, Vector2(left_width, top_height)),
		Rect2(Vector2.ZERO, Vector2(
			TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
		))
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.position + Vector2(left_width, 0.0),
			Vector2(center_width, top_height)
		),
		Rect2(
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT, 0.0),
			Vector2(source_center_width, TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.end.x - right_width, gauge_rect.position.y),
			Vector2(right_width, top_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				0.0
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
			)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.position + Vector2(0.0, top_height),
			Vector2(left_width, center_height)
		),
		Rect2(
			Vector2(0.0, TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP),
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT, source_center_height)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(destination_center, Vector2(center_width, center_height)),
		Rect2(source_center, Vector2(source_center_width, source_center_height))
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.end.x - right_width, destination_center.y),
			Vector2(right_width, center_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
			),
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT, source_center_height)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.position.x, gauge_rect.end.y - bottom_height),
			Vector2(left_width, bottom_height)
		),
		Rect2(
			Vector2(
				0.0,
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(destination_center.x, gauge_rect.end.y - bottom_height),
			Vector2(center_width, bottom_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(source_center_width, TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.end - Vector2(right_width, bottom_height),
			Vector2(right_width, bottom_height)
		),
		Rect2(
			TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE - Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			)
		)
	)


func _draw_training_timing_gauge_frame_patch(
	canvas: CanvasItem,
	destination_rect: Rect2,
	source_rect: Rect2
) -> void:
	if not destination_rect.has_area() or not source_rect.has_area():
		return
	canvas.draw_texture_rect_region(
		_training_timing_gauge_frame_texture,
		destination_rect,
		source_rect
	)


func _draw_training_timing_gauge_bitmap_pointer(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	marker_x: float,
	marker_modulate: Color
) -> void:
	var draw_height := gauge_rect.size.y * TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO
	var draw_width := (
		draw_height
		* TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE.x
		/ TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE.y
	)
	canvas.draw_texture_rect(
		_training_timing_gauge_pointer_texture,
		Rect2(
			Vector2(
				marker_x - draw_width * 0.5,
				gauge_rect.get_center().y - draw_height * 0.5
			),
			Vector2(draw_width, draw_height)
		),
		false,
		marker_modulate
	)


func _draw_training_timing_gauge_procedural_pointer(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	track_rect: Rect2,
	marker_x: float,
	marker_color: Color,
	content_scale: float
) -> void:
	canvas.draw_line(
		Vector2(marker_x, track_rect.position.y - 3.0 * content_scale),
		Vector2(marker_x, track_rect.end.y + 3.0 * content_scale),
		Color(marker_color, 0.22),
		9.0 * content_scale
	)
	canvas.draw_line(
		Vector2(marker_x, track_rect.position.y - 4.0 * content_scale),
		Vector2(marker_x, track_rect.end.y + 4.0 * content_scale),
		marker_color,
		3.0 * content_scale
	)
	canvas.draw_circle(
		Vector2(marker_x, gauge_rect.get_center().y),
		4.5 * content_scale,
		marker_color
	)


static func _training_timing_segment_rect(
	track_rect: Rect2,
	start_ratio: float,
	end_ratio: float
) -> Rect2:
	var clamped_start := clampf(start_ratio, 0.0, 1.0)
	var clamped_end := clampf(end_ratio, clamped_start, 1.0)
	return Rect2(
		Vector2(
			track_rect.position.x + track_rect.size.x * clamped_start,
			track_rect.position.y
		),
		Vector2(track_rect.size.x * (clamped_end - clamped_start), track_rect.size.y)
	)


static func _training_timing_eroded_rect(rect: Rect2, erosion_px: float) -> Rect2:
	if not rect.has_area():
		return Rect2(rect.position, Vector2.ZERO)
	var safe_erosion := clampf(
		maxf(0.0, erosion_px),
		0.0,
		minf(rect.size.x, rect.size.y) * 0.5
	)
	return rect.grow(-safe_erosion)


func _draw_training_judgment_aura(
	canvas: CanvasItem,
	player_slot: Rect2,
	content_scale: float,
	judgment_kind: String,
	progress: float
) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var center := player_slot.get_center() + Vector2(8.0, 10.0) * content_scale
	var aura_color := (
		Color(0.96, 0.11, 0.055)
		if judgment_kind == "critical"
		else Color(0.12, 0.52, 0.95)
	)
	var bloom_radius := (20.0 + 58.0 * sin(t * PI)) * content_scale
	canvas.draw_circle(center, bloom_radius * 1.28, Color(aura_color, 0.035))
	canvas.draw_circle(center, bloom_radius * 0.86, Color(aura_color, 0.085))
	canvas.draw_circle(
		center + Vector2(-8.0, -10.0) * content_scale,
		bloom_radius * 0.44,
		Color(1.0, 0.78, 0.46, 0.10) if judgment_kind == "critical" else Color(0.56, 0.86, 1.0, 0.10)
	)
	for direction in [
		Vector2(-0.96, -0.26),
		Vector2(-0.62, -0.78),
		Vector2(0.15, -0.98),
		Vector2(0.82, -0.52),
		Vector2(0.94, 0.22),
	]:
		var ray_direction: Vector2 = direction
		var inner := center + ray_direction * (12.0 + 9.0 * t) * content_scale
		var outer := center + ray_direction * (42.0 + 38.0 * t) * content_scale
		canvas.draw_line(inner, outer, Color(aura_color, 0.02), 24.0 * content_scale)
		canvas.draw_line(inner, outer, Color(aura_color, 0.16 * (1.0 - t)), 7.0 * content_scale)
	for point_spec in [
		Vector2(-31.0, -21.0),
		Vector2(24.0, -34.0),
		Vector2(39.0, 12.0),
	]:
		var drift: Vector2 = point_spec
		canvas.draw_circle(
			center + drift * content_scale * (0.72 + t * 0.45),
			(3.0 - 1.2 * t) * content_scale,
			Color(aura_color.lightened(0.45), 0.78 * (1.0 - t))
		)


func _draw_training_judgment_message(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	message_text: String,
	judgment_kind: String,
	progress: float
) -> void:
	if message_text.is_empty():
		return
	var t := clampf(progress, 0.0, 1.0)
	# 피드백2 3항: the old bottom-band baseline sat straight on the dummy trunk
	# (orange copy on ochre wood). Float the copy in the upper stage clear of
	# the gauge band, and guarantee contrast with an ink outline.
	var rise := 12.0 * t * content_scale
	var baseline := Vector2(
		stage_rect.position.x,
		stage_rect.position.y + 80.0 * content_scale - rise
	)
	var color := Color(0.94, 0.84, 0.62, 1.0)
	if judgment_kind == "critical":
		color = Color(1.0, 0.38, 0.18, 1.0)
	elif judgment_kind == "great":
		color = Color(0.38, 0.78, 1.0, 1.0)
	var alpha := minf(1.0, t * 8.0) * (1.0 - pow(maxf(0.0, t - 0.85) / 0.15, 2.0))
	var font_size := maxi(
		12,
		int(round((22.0 if judgment_kind == "critical" else 20.0) * content_scale))
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline + Vector2(1.5, 2.0) * content_scale,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		Color(0.02, 0.012, 0.008, 0.72 * alpha)
	)
	canvas.draw_string_outline(
		ThemeDB.fallback_font,
		baseline,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		maxi(3, int(round(6.0 * content_scale))),
		Color(0.05, 0.028, 0.018, 0.92 * alpha)
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		Color(color, alpha)
	)


func _draw_training_card_ordinal(
	canvas: CanvasItem,
	card_rect: Rect2,
	ordinal: int,
	content_scale: float
) -> void:
	if not card_rect.has_area() or ordinal <= 0:
		return
	var center := Vector2(
		card_rect.position.x - 6.0 * content_scale,
		card_rect.get_center().y
	)
	var radius := 10.0 * content_scale
	var shadow_center := center + Vector2(1.5, 2.0) * content_scale
	var shadow_points := PackedVector2Array([
		shadow_center + Vector2(0.0, -radius),
		shadow_center + Vector2(radius, 0.0),
		shadow_center + Vector2(0.0, radius),
		shadow_center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(shadow_points, Color(0.02, 0.015, 0.01, 0.34))
	var wood_points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(wood_points, Color(0.20, 0.105, 0.048, 0.98))
	var inset := radius * 0.68
	var brass_points := PackedVector2Array([
		center + Vector2(0.0, -inset),
		center + Vector2(inset, 0.0),
		center + Vector2(0.0, inset),
		center + Vector2(-inset, 0.0),
	])
	canvas.draw_colored_polygon(brass_points, Color(0.62, 0.42, 0.18, 0.78))
	var font := ThemeDB.fallback_font
	canvas.draw_string(
		font,
		center + Vector2(-radius, radius * 0.37),
		str(ordinal),
		HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0,
		maxi(8, int(round(10.0 * content_scale))),
		Color(0.97, 0.90, 0.72, 0.98)
	)


func _draw_training_stats_panel(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var renderer: Object = render_context.get("card_renderer", null)
	if renderer == null or not renderer.has_method("draw_tower_training_stats_panel"):
		return
	var stats_rect: Rect2 = model.get("training_stats_rect", Rect2())
	var uses_training_c01: bool = _training_ui_art_catalog.is_ready()
	if uses_training_c01 and _draw_training_ui_art_texture(
		canvas,
		TowerTrainingUiArtCatalog.ROLE_STATS_PANEL,
		stats_rect
	):
		_training_ui_c01_last_draw_receipt["stats_panel_draw_count"] = 1
	var stats_content_window := (
		TowerTrainingUiArtCatalog.get_stats_content_window(stats_rect)
		if uses_training_c01
		else Rect2()
	)
	var stats_highlight: Dictionary = {}
	# GRT-043: the prevalent idle frame does not scan cards or allocate a
	# highlight model. The existing pointer gate opens only for transition,
	# press, or receipt frames.
	if bool(model.get("has_pointer_visuals", false)):
		stats_highlight = resolve_training_stats_highlight(
			model.get("actions", []),
			model.get("interaction_visuals", [])
		)
	if uses_training_c01:
		_training_ui_c01_last_draw_receipt["stats_content_window"] = (
			stats_content_window
		)
		_training_ui_c01_last_draw_receipt["stats_highlight"] = (
			stats_highlight.duplicate(true)
		)
	renderer.call(
		"draw_tower_training_stats_panel",
		canvas,
		stats_rect,
		model.get("pointer_position", Vector2(-1.0, -1.0)),
		model.get("view_size", Vector2(760.0, 750.0)),
		render_context.get("icon_renderer", null),
		render_context.get("training_stats_tooltip_overlay", null),
		uses_training_c01,
		stats_content_window,
		str(stats_highlight.get("stat_key", "")),
		float(stats_highlight.get("hover_blend", 0.0))
	)


static func resolve_training_stats_highlight(
	actions_value: Variant,
	interaction_visuals_value: Variant
) -> Dictionary:
	if not (actions_value is Array) or not (interaction_visuals_value is Array):
		return {}
	var actions := actions_value as Array
	var interaction_visuals := interaction_visuals_value as Array
	var strongest_blend := 0.0
	var result: Dictionary = {}
	for action_index in range(mini(actions.size(), interaction_visuals.size())):
		if not (actions[action_index] is Dictionary):
			continue
		if not (interaction_visuals[action_index] is Dictionary):
			continue
		var visual := interaction_visuals[action_index] as Dictionary
		var hover_blend := clampf(float(visual.get("hover_blend", 0.0)), 0.0, 1.0)
		if hover_blend <= strongest_blend or hover_blend <= 0.0:
			continue
		var action := actions[action_index] as Dictionary
		var payload_value: Variant = action.get("payload", {})
		var payload: Dictionary = (
			payload_value as Dictionary if payload_value is Dictionary else {}
		)
		var choice_value: Variant = payload.get("choice", {})
		var choice: Dictionary = (
			choice_value as Dictionary if choice_value is Dictionary else {}
		)
		var stat_key := str(choice.get("training_stat_key", "")).strip_edges()
		if stat_key.is_empty():
			continue
		strongest_blend = hover_blend
		result = {
			"action_index": action_index,
			"stat_key": stat_key,
			"hover_blend": hover_blend,
		}
	return result


func _draw_training_ui_art_texture(
	canvas: CanvasItem,
	role: String,
	rect: Rect2
) -> bool:
	if canvas == null or not rect.has_area() or not _training_ui_art_catalog.is_ready():
		return false
	var texture: Texture2D = _training_ui_art_catalog.get_texture(role)
	if texture == null:
		return false
	canvas.draw_texture_rect(texture, rect, false, Color.WHITE)
	return true


func _draw_training_slot_shadow(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> void:
	if not slot_rect.has_area():
		return
	var shadow_center := Vector2(
		slot_rect.get_center().x,
		stage_rect.end.y - 15.0 * content_scale
	)
	canvas.draw_line(
		shadow_center - Vector2(48.0 * content_scale, 0.0),
		shadow_center + Vector2(48.0 * content_scale, 0.0),
		Color(0.02, 0.015, 0.012, 0.20),
		22.0 * content_scale
	)
	canvas.draw_line(
		shadow_center - Vector2(34.0 * content_scale, 0.0),
		shadow_center + Vector2(34.0 * content_scale, 0.0),
		Color(0.72, 0.42, 0.18, 0.08),
		7.0 * content_scale
	)


func _draw_training_character(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	visual_model: Dictionary
) -> void:
	if not slot_rect.has_area():
		return
	var draw_size: Vector2 = _vector2(
		visual_model.get("draw_size", Vector2(160.0, 160.0))
	) * content_scale
	var floor_y := stage_rect.end.y - 13.0 * content_scale
	var center_x := (
		slot_rect.get_center().x
		+ float(visual_model.get("character_offset_x", 0.0)) * content_scale
	)
	var destination := Rect2(
		Vector2(center_x - draw_size.x * 0.5, floor_y - draw_size.y),
		draw_size
	)
	var sprite_value: Variant = visual_model.get("sprite", {})
	if sprite_value is Dictionary:
		var sprite := sprite_value as Dictionary
		var texture_value: Variant = sprite.get("texture", null)
		var source_rect: Rect2 = sprite.get("region", Rect2())
		if texture_value is Texture2D and source_rect.has_area():
			canvas.draw_texture_rect_region(
				texture_value as Texture2D,
				destination,
				source_rect,
				Color.WHITE,
				false,
				true
			)
			return
	_draw_training_character_fallback(
		canvas,
		destination,
		str(visual_model.get("character_type", "smasher")),
		str(visual_model.get("weapon_kind", "paddle")),
		bool(visual_model.get("active", false))
	)


func _draw_training_character_fallback(
	canvas: CanvasItem,
	destination: Rect2,
	character_type: String,
	weapon_kind: String,
	strike_active: bool
) -> void:
	# A missing cache entry must remain visible. These are filled silhouettes,
	# never a silent/empty draw, and the weapon mark remains character-specific.
	var scale_value := destination.size.x / 160.0
	var feet := Vector2(destination.get_center().x, destination.end.y - 9.0 * scale_value)
	var body_color := Color(0.18, 0.24, 0.30, 0.96)
	var light_color := Color(0.56, 0.82, 0.92, 0.88)
	match character_type:
		"viper":
			body_color = Color(0.29, 0.11, 0.43, 0.96)
			light_color = Color(0.44, 0.92, 0.94, 0.90)
		"soldier":
			body_color = Color(0.20, 0.31, 0.17, 0.96)
			light_color = Color(0.72, 0.84, 0.40, 0.90)
		"optimus":
			body_color = Color(0.16, 0.35, 0.47, 0.98)
			light_color = Color(0.56, 0.92, 1.0, 0.92)
		"blacksmith":
			body_color = Color(0.42, 0.25, 0.10, 0.98)
			light_color = Color(1.0, 0.66, 0.24, 0.92)
	canvas.draw_line(
		feet,
		feet + Vector2(0.0, -74.0 * scale_value),
		body_color,
		34.0 * scale_value
	)
	canvas.draw_circle(
		feet + Vector2(0.0, -98.0 * scale_value),
		22.0 * scale_value,
		body_color
	)
	canvas.draw_line(
		feet + Vector2(-22.0, -51.0) * scale_value,
		feet + Vector2(25.0, -49.0) * scale_value,
		light_color,
		10.0 * scale_value
	)
	var weapon_origin := feet + Vector2(24.0, -52.0) * scale_value
	var reach := 14.0 if strike_active else 0.0
	match weapon_kind:
		"firearm":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(53.0 + reach, -10.0) * scale_value,
				Color(0.12, 0.14, 0.12, 1.0),
				13.0 * scale_value
			)
			canvas.draw_circle(
				weapon_origin + Vector2(55.0 + reach, -10.0) * scale_value,
				5.0 * scale_value,
				light_color
			)
		"hammer":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(39.0 + reach, -32.0) * scale_value,
				Color(0.27, 0.16, 0.08, 1.0),
				8.0 * scale_value
			)
			canvas.draw_line(
				weapon_origin + Vector2(29.0 + reach, -39.0) * scale_value,
				weapon_origin + Vector2(49.0 + reach, -23.0) * scale_value,
				light_color,
				18.0 * scale_value
			)
		"arm_blade":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(50.0 + reach, -21.0) * scale_value,
				light_color,
				7.0 * scale_value
			)
		"energy_paddle":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(52.0 + reach, -4.0) * scale_value,
				Color(0.28, 0.86, 1.0, 0.84),
				18.0 * scale_value
			)
		_:
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(54.0 + reach, -2.0) * scale_value,
				light_color,
				14.0 * scale_value
			)


func _draw_training_dummy(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	rotation_radians: float
) -> Vector2:
	if not slot_rect.has_area():
		return Vector2.ZERO
	var pivot := resolve_training_dummy_floor_pivot(
		slot_rect,
		stage_rect,
		content_scale
	)
	if _training_dummy_texture != null:
		_draw_training_dummy_bitmap(
			canvas,
			pivot,
			content_scale,
			rotation_radians
		)
	else:
		_draw_training_dummy_placeholder(
			canvas,
			pivot,
			content_scale,
			rotation_radians
		)
	return pivot


static func resolve_training_dummy_floor_pivot(
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> Vector2:
	return Vector2(
		slot_rect.get_center().x,
		stage_rect.end.y - TRAINING_DUMMY_FLOOR_OFFSET_PX * content_scale
	)


static func training_dummy_bitmap_local_rect(content_scale: float) -> Rect2:
	return Rect2(
		-TRAINING_DUMMY_TEXTURE_PIVOT * content_scale,
		Vector2(TRAINING_DUMMY_TEXTURE_SIZE) * content_scale
	)


func _draw_training_dummy_bitmap(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	# Both the approved bitmap and S6's three wobble tiers rotate around the
	# exact floor-contact pivot. Reset the temporary draw transform immediately
	# so the impact, message, cards, and stats retain their existing coordinates.
	canvas.draw_set_transform(pivot, rotation_radians, Vector2.ONE)
	canvas.draw_texture_rect(
		_training_dummy_texture,
		training_dummy_bitmap_local_rect(content_scale),
		false
	)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_training_dummy_placeholder(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	var wood := Color(0.31, 0.17, 0.075, 1.0)
	var straw := Color(0.78, 0.57, 0.24, 0.98)
	var straw_light := Color(0.96, 0.77, 0.38, 0.90)
	var tie := Color(0.48, 0.12, 0.08, 0.96)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-31.0, -3.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(31.0, -3.0) * content_scale, rotation_radians),
		wood,
		14.0 * content_scale
	)
	canvas.draw_line(
		pivot,
		_training_dummy_point(pivot, Vector2(0.0, -123.0) * content_scale, rotation_radians),
		wood,
		17.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(0.0, -35.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(0.0, -112.0) * content_scale, rotation_radians),
		straw,
		43.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-52.0, -101.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(52.0, -101.0) * content_scale, rotation_radians),
		straw,
		15.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-45.0, -101.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(45.0, -101.0) * content_scale, rotation_radians),
		straw_light,
		7.0 * content_scale
	)
	var head_center := _training_dummy_point(
		pivot,
		Vector2(0.0, -143.0) * content_scale,
		rotation_radians
	)
	canvas.draw_circle(head_center, 23.0 * content_scale, straw)
	canvas.draw_circle(
		head_center + Vector2(-5.0, -5.0) * content_scale,
		8.0 * content_scale,
		Color(1.0, 0.84, 0.48, 0.22)
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-23.0, -71.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(23.0, -71.0) * content_scale, rotation_radians),
		tie,
		9.0 * content_scale
	)


func _draw_training_impact_effect(
	canvas: CanvasItem,
	dummy_pivot: Vector2,
	content_scale: float,
	progress: float,
	rotation_radians: float,
	impact_directions: Array,
	impact_point_offsets: Array
) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var impact := _training_dummy_point(
		dummy_pivot,
		Vector2(-34.0, -104.0) * content_scale,
		rotation_radians
	)
	var spread := (18.0 + 40.0 * t) * content_scale
	var broad_alpha := 0.02 * (1.0 - t)
	canvas.draw_circle(
		impact,
		(23.0 + 38.0 * t) * content_scale,
		Color(1.0, 0.58, 0.18, 0.075 * (1.0 - t))
	)
	canvas.draw_circle(
		impact + Vector2(8.0, -4.0) * content_scale * t,
		(11.0 + 17.0 * t) * content_scale,
		Color(1.0, 0.88, 0.50, 0.12 * (1.0 - t))
	)
	var resolved_directions: Array = impact_directions
	if resolved_directions.is_empty():
		resolved_directions = [
			Vector2(-1.0, -0.20),
			Vector2(-0.72, -0.72),
			Vector2(0.12, -1.0),
			Vector2(0.72, -0.54),
		]
	for direction in resolved_directions:
		var unit_direction: Vector2 = (direction as Vector2).normalized()
		var inner := impact + unit_direction * spread * 0.18
		var outer := impact + unit_direction * spread
		canvas.draw_line(
			inner,
			outer,
			Color(1.0, 0.64, 0.22, broad_alpha),
			22.0 * content_scale
		)
		canvas.draw_line(
			inner,
			outer,
			Color(1.0, 0.83, 0.42, 0.16 * (1.0 - t)),
			7.0 * content_scale
		)
	var resolved_point_offsets: Array = impact_point_offsets
	if resolved_point_offsets.is_empty():
		resolved_point_offsets = [
			Vector2(-19.0, -12.0),
			Vector2(15.0, -22.0),
			Vector2(24.0, 7.0),
		]
	for point_offset in resolved_point_offsets:
		var drift: Vector2 = point_offset as Vector2
		canvas.draw_circle(
			impact + drift * content_scale * (0.45 + t),
			(2.8 - 1.2 * t) * content_scale,
			Color(1.0, 0.92, 0.58, 0.72 * (1.0 - t))
		)


func _training_dummy_point(
	pivot: Vector2,
	local_point: Vector2,
	rotation_radians: float
) -> Vector2:
	return pivot + local_point.rotated(rotation_radians)


func build_balance_row_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var row_rect := _screen_rect(BALANCE_ROW_RECT, safe_scale, content_offset)
	var gap := BALANCE_ENTRY_GAP * safe_scale
	var entry_width := (row_rect.size.x - gap) * 0.5
	var entry_size := Vector2(entry_width, row_rect.size.y)
	var entries: Array[Dictionary] = []
	for index in range(2):
		var entry_rect := Rect2(
			row_rect.position + Vector2(float(index) * (entry_width + gap), 0.0),
			entry_size
		)
		var icon_size := BALANCE_ICON_SIZE * safe_scale
		var icon_center := Vector2(
			entry_rect.position.x + BALANCE_ICON_LEFT_PAD * safe_scale + icon_size * 0.5,
			entry_rect.get_center().y
		)
		var text_left := icon_center.x + icon_size * 0.5 + BALANCE_TEXT_GAP * safe_scale
		entries.append({
			"currency": "muhon" if index == 0 else "gold",
			"rect": entry_rect,
			"icon_center": icon_center,
			"icon_size": icon_size,
			"text_rect": Rect2(
				Vector2(text_left, entry_rect.position.y),
				Vector2(maxf(0.0, entry_rect.end.x - text_left), entry_rect.size.y)
			),
		})
	return {
		"row_rect": row_rect,
		"entries": entries,
		"uses_background_box": false,
	}


func _draw_balance_entry(
	canvas: CanvasItem,
	entry: Dictionary,
	label: String,
	content_scale: float = 1.0
) -> void:
	var rect: Rect2 = entry.get("rect", Rect2())
	var icon_center: Vector2 = entry.get("icon_center", rect.get_center())
	var icon_size := maxf(1.0, float(entry.get("icon_size", BALANCE_ICON_SIZE * content_scale)))
	if str(entry.get("currency", "")) == "muhon":
		CommonStarpointVisualHost.draw_muhon_fallback(
			canvas,
			icon_center,
			icon_size * 0.34,
			1.0,
			0.62,
			false,
			0.0
		)
	else:
		_draw_gold_coin_icon(canvas, icon_center, icon_size, content_scale)
	var text_rect: Rect2 = entry.get("text_rect", rect)
	var font_size := maxi(10, int(round(BALANCE_FONT_SIZE * content_scale)))
	var baseline := Vector2(
		text_rect.position.x,
		rect.position.y + (rect.size.y - float(font_size)) * 0.5 + float(font_size) * 0.82
	)
	var outline_size := maxi(1, int(round(BALANCE_TEXT_OUTLINE_SIZE * content_scale)))
	canvas.draw_string_outline(
		ThemeDB.fallback_font,
		baseline,
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		outline_size,
		Color(PAPER, 0.94)
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline,
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		INK
	)


func _draw_gold_coin_icon(
	canvas: CanvasItem,
	center: Vector2,
	size: float,
	content_scale: float
) -> void:
	var radius := maxf(4.0, size * 0.5)
	canvas.draw_circle(center, radius, Color(0.78, 0.55, 0.14, 1.0))
	canvas.draw_circle(
		center,
		maxf(1.0, radius - 1.8 * content_scale),
		Color(1.0, 0.82, 0.26, 1.0)
	)
	canvas.draw_arc(
		center,
		maxf(1.0, radius - 3.0 * content_scale),
		0.0,
		TAU,
		20,
		Color(0.80, 0.56, 0.16, 0.45),
		maxf(1.0, content_scale),
		true
	)
	canvas.draw_circle(
		center + Vector2(-radius * 0.26, -radius * 0.30),
		maxf(1.0, radius * 0.26),
		Color(1.0, 0.95, 0.66, 0.55)
	)


static func build_modal_action_row_visual_plan(
	rect: Rect2,
	visual_state: Dictionary,
	content_scale: float = 1.0
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var hover_blend := clampf(float(visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(visual_state.get("pressed", false))
	var content_offset := Vector2(
		0.0,
		-5.0 * safe_scale * hover_blend + (2.0 * safe_scale if pressed else 0.0)
	)
	return {
		"hover_blend": hover_blend,
		"pressed": pressed,
		"content_offset": content_offset,
		"visual_rect": Rect2(rect.position + content_offset, rect.size),
		"pointer_strength": maxf(hover_blend, 0.58 if pressed else 0.0),
		"border_inset": (6.0 if pressed else 4.0) * safe_scale,
		"other_dim_amount": clampf(
			float(visual_state.get("other_dim_amount", 0.0)),
			0.0,
			0.12
		),
	}


func _draw_campfire_action_row(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float = 1.0,
	visual_state: Dictionary = {},
	reduced_lod: bool = false
) -> void:
	var visual_plan := build_modal_action_row_visual_plan(
		rect,
		visual_state,
		content_scale
	)
	var visual_rect: Rect2 = visual_plan.get("visual_rect", rect)
	var enabled := bool(action.get("enabled", true))
	var hovered := float(visual_plan.get("hover_blend", 0.0)) > 0.0
	var pressed := bool(visual_plan.get("pressed", false))
	var receipt: Dictionary = _campfire_unified_button_drawer.draw_chrome(
		canvas,
		visual_rect,
		enabled,
		selected and enabled,
		hovered,
		pressed,
		reduced_lod
	)
	receipt["action_id"] = str(action.get("id", ""))
	receipt["label"] = str(action.get("label", ""))
	receipt["cost_text"] = str(action.get("cost_text", ""))
	receipt["enabled"] = enabled
	receipt["selected"] = selected
	receipt["hit_rect"] = rect
	receipt["visual_rect"] = visual_rect
	receipt["live_text"] = true
	_last_campfire_button_draw_receipts.append(receipt.duplicate(true))

	var label_rect: Rect2 = receipt.get(
		"label_rect",
		visual_rect.grow_individual(
			-34.0 * content_scale,
			-7.0 * content_scale,
			-34.0 * content_scale,
			-7.0 * content_scale
		)
	)
	var text_color := PAPER if enabled else Color(SEALED, 0.86)
	var cost_width := minf(92.0 * content_scale, label_rect.size.x * 0.28)
	var label_width := maxf(1.0, label_rect.size.x - cost_width - 8.0 * content_scale)
	var baseline_y := label_rect.position.y + minf(
		25.0 * content_scale,
		label_rect.size.y * 0.70
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(label_rect.position.x, baseline_y),
		str(action.get("label", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		label_width,
		maxi(10, int(round(16.0 * content_scale))),
		text_color
	)
	var campfire_cost_muhon := int(action.get("cost_muhon", 0))
	if campfire_cost_muhon > 0:
		MuhonCostGlyph.draw_aligned(
			canvas,
			ThemeDB.fallback_font,
			campfire_cost_muhon,
			Vector2(label_rect.end.x - cost_width, baseline_y),
			cost_width,
			HORIZONTAL_ALIGNMENT_RIGHT,
			maxi(9, int(round(14.0 * content_scale))),
			text_color
		)


func _draw_modal_action_row(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float = 1.0,
	visual_state: Dictionary = {},
	reduced_lod: bool = false
) -> void:
	# Spring's leave and browse-return actions both retain the end_work ID.
	var secondary := str(action.get("id", "")) == "end_work"
	_draw_node_modal_unified_button(
		canvas, rect, action, selected and not secondary,
		content_scale, visual_state, reduced_lod
	)


func _node_modal_button_visual(model: Dictionary, index: int) -> Dictionary:
	var visuals: Array = model.get("interaction_visuals", [])
	if index < visuals.size() and visuals[index] is Dictionary:
		return visuals[index] as Dictionary
	return {
		"hover_blend": 1.0 if index == int(model.get("hovered_index", -1)) else 0.0,
		"pressed": index == int(model.get("pressed_index", -1)),
	}


func _draw_node_modal_unified_button(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	primary: bool,
	content_scale: float,
	visual_state: Dictionary,
	reduced_lod: bool,
	centered: bool = false,
	surface: String = "modal_action_row"
) -> void:
	var visual_plan := build_modal_action_row_visual_plan(
		rect,
		visual_state,
		content_scale
	)
	var visual_rect: Rect2 = visual_plan.get("visual_rect", rect)
	var enabled := bool(action.get("enabled", true))
	var button_start := MetaPerf.begin()
	var receipt: Dictionary = _campfire_unified_button_drawer.draw_chrome(
		canvas, visual_rect, enabled, primary and enabled,
		float(visual_plan.get("hover_blend", 0.0)) > 0.0,
		bool(visual_plan.get("pressed", false)), reduced_lod
	)
	MetaPerf.finish("button.chrome", button_start)
	button_start = MetaPerf.begin()
	var label_rect: Rect2 = receipt.get("label_rect", Rect2())
	var label := str(action.get("label", ""))
	var cost := str(action.get("cost_text", ""))
	var font := ThemeDB.fallback_font
	var text_color := PAPER if enabled else Color(SEALED, 0.86)
	var cost_muhon := int(action.get("cost_muhon", 0))
	var gap := 8.0 * content_scale if not cost.is_empty() else 0.0
	var cost_size := (
		MuhonCostGlyph.fit_font_size(
			font, cost_muhon, maxi(9, int(round(14.0 * content_scale))), 9,
			label_rect.size.x * 0.35
		)
		if cost_muhon > 0
		else _node_modal_fitted_font_size(
			font, cost, maxi(9, int(round(14.0 * content_scale))),
			label_rect.size.x * 0.35, label_rect.size.y
		)
	)
	var cost_width := (
		MuhonCostGlyph.measure(font, cost_muhon, cost_size).x
		if cost_muhon > 0
		else _node_modal_text_size(font, cost, cost_size).x
	)
	var label_width := maxf(1.0, label_rect.size.x - cost_width - gap)
	var label_size := _node_modal_fitted_font_size(
		font, label, maxi(10, int(round(16.0 * content_scale))),
		label_width, label_rect.size.y
	)
	var baseline := label_rect.get_center().y + (
		font.get_ascent(label_size) - font.get_descent(label_size)
	) * 0.5
	canvas.draw_string(
		font, Vector2(label_rect.position.x, baseline), label,
		HORIZONTAL_ALIGNMENT_CENTER if centered and cost.is_empty() else HORIZONTAL_ALIGNMENT_LEFT,
		label_width, label_size, text_color
	)
	if cost_muhon > 0:
		# 무혼 cost draws as "<amount> <soul orb>"; `cost_text` stays for receipts.
		MuhonCostGlyph.draw(
			canvas, font, cost_muhon,
			Vector2(label_rect.end.x - cost_width, label_rect.get_center().y + (
				font.get_ascent(cost_size) - font.get_descent(cost_size)
			) * 0.5), cost_size, text_color
		)
	elif not cost.is_empty():
		canvas.draw_string(
			font, Vector2(label_rect.end.x - cost_width, label_rect.get_center().y + (
				font.get_ascent(cost_size) - font.get_descent(cost_size)
			) * 0.5), cost, HORIZONTAL_ALIGNMENT_RIGHT, cost_width, cost_size, text_color
		)
	# Keep the shop's existing draw budget receipt honest after replacing its
	# two flat rectangles with nine texture-region draws.
	var chrome_draw_ops := 9 if bool(receipt.get("nine_patch", false)) else 3
	if not bool(receipt.get("nine_patch", false)) and not reduced_lod and enabled and str(receipt.get("state", "")) != "pressed":
		chrome_draw_ops += 1
	receipt.merge({
		"surface": surface, "action_id": str(action.get("id", "")),
		"label": label, "cost_text": cost, "enabled": enabled,
		"hit_rect": rect, "visual_rect": visual_rect, "live_text": true,
		"label_font_size": label_size, "label_available_width": label_width,
		"label_measured_width": _node_modal_text_size(font, label, label_size).x,
		"cost_measured_width": cost_width,
		"draw_ops": chrome_draw_ops + 1 + (0 if cost.is_empty() else 1),
		"label_top": baseline - font.get_ascent(label_size),
		"label_bottom": baseline + font.get_descent(label_size),
	})
	_last_node_modal_button_draw_receipts.append(receipt)
	MetaPerf.finish("button.text", button_start)


static func _node_modal_text_size(font: Font, text: String, size: int) -> Vector2:
	return _node_button_text_cache.measure(font, text, size)


static func _node_modal_fitted_font_size(
	font: Font, text: String, preferred: int, width: float, height: float
) -> int:
	return _node_button_text_cache.fit_size(font, text, preferred, width, height)


func get_node_button_text_cache_status() -> Dictionary:
	return _node_button_text_cache.get_status()


func _draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	var font := ThemeDB.fallback_font
	_draw_route_wind_effect(canvas, flow, width, height)
	for target_variant in flow.get_route_aim_targets():
		var target: Dictionary = target_variant
		var target_position := _vector2(target.get("position", Vector2.ZERO))
		var target_radius := float(target.get("draw_radius", TowerAscentTuning.TEMP_ROUTE_TARGET_DRAW_RADIUS))
		var target_fill := CINNABAR_DARK if bool(target.get("enraged", false)) else PAPER_DEEP
		canvas.draw_circle(target_position, target_radius, target_fill)
		canvas.draw_circle(target_position, target_radius, CINNABAR, false, 3.0)
		var icon_presentation: Dictionary = target.get("icon_presentation", {})
		var icon_texture_value: Variant = icon_presentation.get("icon_texture", null)
		if icon_texture_value is Texture2D:
			var icon_size := Vector2.ONE * target_radius * 1.72
			canvas.draw_texture_rect(
				icon_texture_value as Texture2D,
				Rect2(target_position - icon_size * 0.5, icon_size),
				false
			)
		else:
			var fallback_label := str(icon_presentation.get(
				"fallback_label",
				target.get("label", "행로")
			))
			var label_rect := Rect2(
				target_position.x - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_WIDTH * 0.5,
				target_position.y - target_radius - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_GAP - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_HEIGHT,
				TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_WIDTH,
				TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_HEIGHT
			)
			canvas.draw_rect(label_rect, Color(0.04, 0.025, 0.02, 0.86), true)
			canvas.draw_rect(label_rect, GOLD, false, 1.5)
			canvas.draw_string(font, label_rect.position + Vector2(0.0, 21.0), fallback_label, HORIZONTAL_ALIGNMENT_CENTER, label_rect.size.x, 16, PAPER)
	_draw_route_pickups(canvas, flow)
	_draw_route_pickup_feedback(canvas, flow)
	_draw_route_arrival_flash(canvas, flow)
	_draw_route_aim_gauge(canvas, flow)
	_draw_route_wind_indicator(canvas, flow, width)
	var hint_x := width * 0.5 - 300.0
	# Zero-margin full bleed puts the persistent top bar over the legacy first
	# baseline. Keep both hints below it; narrow route pixels stay unchanged.
	var hint_y := 64.0 if TowerAscentTuning.PlayfieldWidthPolicy.is_full_bleed(width) else 42.0
	canvas.draw_string(font, Vector2(hint_x, hint_y), "서브로 다음 행로의 표적을 맞히세요", HORIZONTAL_ALIGNMENT_CENTER, 600.0, 18, PAPER)
	canvas.draw_string(font, Vector2(hint_x, hint_y + 22.0), "명중할 때까지 다시 서브할 수 있습니다", HORIZONTAL_ALIGNMENT_CENTER, 600.0, 15, Color(PAPER, 0.82))


func _draw_route_wind_effect(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> int:
	if (
		canvas == null
		or not (canvas is CanvasItem)
		or flow == null
		or not flow.has_method("get_route_wind_visual_state")
	):
		return 0
	if flow.has_method("has_visible_route_wind_indicator"):
		if not bool(flow.has_visible_route_wind_indicator()):
			return 0
	elif (
		not flow.has_method("get_route_wind_model")
		or not TowerAscentRouteWindPolicy.is_indicator_visible(flow.get_route_wind_model())
	):
		return 0
	return _route_wind_effect_renderer.draw_wind_particles(
		flow.get_route_wind_visual_state(),
		canvas as CanvasItem,
		Vector2.ZERO,
		1.0,
		Rect2(0.0, 0.0, width, height)
	)


func debug_draw_route_wind_effect(canvas: Object, flow: Object) -> int:
	return _draw_route_wind_effect(canvas, flow)


func debug_draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	_draw_route_aim(canvas, flow, width, height)


func _draw_route_pickups(canvas: Object, flow: Object) -> void:
	if not flow.has_method("get_route_pickups"):
		return
	for pickup_variant in flow.get_route_pickups():
		var pickup: Dictionary = pickup_variant
		var center := _vector2(pickup.get("position", Vector2.ZERO))
		var radius := maxf(4.0, float(pickup.get(
			"draw_radius",
			TowerAscentTuning.TEMP_ROUTE_PICKUP_DRAW_RADIUS
		)))
		match str(pickup.get("kind", "")):
			TowerAscentRoutePickupState.KIND_EMBER:
				if _ember_pickup_drawer != null and _ember_pickup_drawer.has_method("draw_ember_pickup"):
					_ember_pickup_drawer.draw_ember_pickup(canvas, center, radius, 1.0)
				else:
					canvas.draw_circle(center, radius, Color(0.25, 0.85, 0.95))
			TowerAscentRoutePickupState.KIND_GOLD:
				_draw_gold_coin_icon(canvas, center, radius * 1.55, 1.0)
			TowerAscentRoutePickupState.KIND_MUHON:
				CommonStarpointVisualHost.draw_muhon_fallback(
					canvas,
					center,
					radius * 0.52,
					1.0,
					0.72,
					false,
					0.0
				)
			TowerAscentRoutePickupState.KIND_ACTIVE_ITEM:
				canvas.draw_circle(center, radius, Color(CINNABAR_DARK, 0.72))
				canvas.draw_circle(center, radius, GOLD, false, 2.0)
				var icon_size := Vector2.ONE * radius * 1.82
				canvas.draw_texture_rect(
					ROUTE_PICKUP_BAG_TEXTURE,
					Rect2(center - icon_size * 0.5, icon_size),
					false
				)


func debug_draw_route_pickups(canvas: Object, flow: Object) -> void:
	_draw_route_pickups(canvas, flow)


func _draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	if (
		canvas == null
		or flow == null
		or not flow.has_method("get_route_pickup_feedback_draw_models")
	):
		return 0
	var event_models: Array = flow.get_route_pickup_feedback_draw_models()
	var rendered_fragments: int = _route_collision_fx_renderer.draw_pickup_events(
		canvas,
		event_models
	)
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var center: Vector2 = event.get("center", Vector2.ZERO)
		var alpha := clampf(float(event.get("alpha", 0.0)), 0.0, 1.0)
		var is_gold := str(event.get("kind", "")) == TowerAscentRoutePickupFeedbackState.KIND_GOLD
		var core_color: Color = (
			TowerAscentRouteCollisionFxRenderer.GOLD_CORE
			if is_gold
			else TowerAscentRouteCollisionFxRenderer.MUHON_CORE
		)
		if canvas.has_method("draw_string"):
			var reward_text := str(event.get("reward_text", ""))
			var reward_font := ThemeDB.fallback_font
			if not reward_text.is_empty() and reward_font != null:
				var reward_offset_y := float(event.get("reward_offset_y", 0.0))
				var reward_position := center + Vector2(-42.0, -30.0 + reward_offset_y)
				if canvas.has_method("draw_string_outline"):
					canvas.draw_string_outline(
						reward_font,
						reward_position,
						reward_text,
						HORIZONTAL_ALIGNMENT_CENTER,
						84.0,
						18,
						3,
						Color(0.10, 0.06, 0.02, alpha * 0.78)
					)
				canvas.draw_string(
					reward_font,
					reward_position,
					reward_text,
					HORIZONTAL_ALIGNMENT_CENTER,
					84.0,
					18,
					Color(core_color, alpha)
				)
	return rendered_fragments


func debug_draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	return _draw_route_pickup_feedback(canvas, flow)


func _draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	if (
		canvas == null
		or flow == null
		or not flow.has_method("get_route_arrival_flash_visual_model")
	):
		return 0
	var model: Dictionary = flow.get_route_arrival_flash_visual_model()
	return _route_collision_fx_renderer.draw_arrival_flash(canvas, model)


func debug_draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	return _draw_route_arrival_flash(canvas, flow)


func get_route_collision_fx_debug_snapshot() -> Dictionary:
	return _route_collision_fx_renderer.get_debug_snapshot()


func get_floor_reveal_presentation_prewarm_snapshot() -> Dictionary:
	return TowerAscentFloorRevealPresentation.build_prewarm_snapshot()


func get_route_collision_fx_prewarm_debug_snapshot() -> Dictionary:
	return TowerAscentRouteCollisionFxRenderer.get_prewarm_debug_snapshot()


func _draw_route_wind_indicator(canvas: Object, flow: Object, width: float = 760.0) -> void:
	if (
		not flow.has_method("get_route_aim_gauge_model")
		or not flow.has_method("get_route_wind_model")
	):
		return
	# GRT-043: calm route entries exit before the gauge/wind draw models are
	# built. A gate inside the panel painter would still build-then-discard.
	if flow.has_method("has_visible_route_wind_indicator"):
		if not bool(flow.has_visible_route_wind_indicator()):
			return
	elif not TowerAscentRouteWindPolicy.is_indicator_visible(
		flow.get_route_wind_model()
	):
		return
	var gauge_model: Dictionary = flow.get_route_aim_gauge_model()
	if not bool(gauge_model.get("visible", false)):
		return
	_draw_route_wind_indicator_model(
		canvas,
		_vector2(gauge_model.get("origin", Vector2.ZERO)),
		flow.get_route_wind_model(),
		width
	)


func debug_draw_route_wind_indicator(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary
) -> void:
	_draw_route_wind_indicator_model(canvas, origin, wind_model)


func debug_draw_route_wind_from_flow(canvas: Object, flow: Object) -> void:
	_draw_route_wind_indicator(canvas, flow)


func _draw_route_wind_indicator_model(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary,
	width: float = 760.0
) -> void:
	if not TowerAscentRouteWindPolicy.is_indicator_visible(wind_model):
		return
	var panel := _route_wind_panel_rect(origin, width)
	var frame_index := resolve_route_wind_vane_frame_index(wind_model)
	if _draw_route_wind_vane_atlas_frame(canvas, panel, frame_index):
		return
	_draw_route_wind_indicator_procedural(canvas, panel, wind_model)


func debug_draw_route_wind_vane_atlas_frame(
	canvas: Object,
	origin: Vector2,
	frame_index: int
) -> bool:
	return _draw_route_wind_vane_atlas_frame(
		canvas,
		_route_wind_panel_rect(origin),
		frame_index
	)


func resolve_route_wind_vane_frame_index(wind_model: Dictionary) -> int:
	var direction := clampi(int(wind_model.get("direction", 0)), -1, 1)
	var strength_level := clampi(int(wind_model.get("strength_level", 0)), 0, 3)
	if direction < 0 and strength_level > 0:
		return ROUTE_WIND_VANE_FRAME_LEFT_WEAK + strength_level - 1
	if direction > 0 and strength_level > 0:
		return ROUTE_WIND_VANE_FRAME_RIGHT_WEAK + strength_level - 1
	return ROUTE_WIND_VANE_FRAME_CALM


func _route_wind_panel_rect(origin: Vector2, width: float = 760.0) -> Rect2:
	var panel_size := TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_SIZE
	var panel_x := (
		origin.x
		+ TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
		+ TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_GAP
	)
	if panel_x + panel_size.x > width - 12.0:
		panel_x = (
			origin.x
			- TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
			- TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_GAP
			- panel_size.x
		)
	return Rect2(
		Vector2(panel_x, origin.y - panel_size.y * 0.5),
		panel_size
	)


func _draw_route_wind_vane_atlas_frame(
	canvas: Object,
	panel: Rect2,
	frame_index: int
) -> bool:
	if (
		_route_wind_vane_atlas_texture == null
		or not canvas.has_method("draw_texture_rect_region")
		or frame_index < 0
		or frame_index >= ROUTE_WIND_VANE_ATLAS_FRAMES
	):
		return false
	var expected_texture_size := Vector2(
		float(ROUTE_WIND_VANE_FRAME_SIZE.x * ROUTE_WIND_VANE_ATLAS_COLS),
		float(ROUTE_WIND_VANE_FRAME_SIZE.y * ROUTE_WIND_VANE_ATLAS_ROWS)
	)
	if _route_wind_vane_atlas_texture.get_size() != expected_texture_size:
		return false
	var source_rect := Rect2(
		Vector2(
			float(frame_index * ROUTE_WIND_VANE_FRAME_SIZE.x),
			0.0
		),
		Vector2(ROUTE_WIND_VANE_FRAME_SIZE)
	)
	# draw_texture_rect_region consumes pixel source rects directly. No
	# draw_polygon UVs are involved, so GRT-033 normalization cannot regress.
	canvas.draw_texture_rect_region(
		_route_wind_vane_atlas_texture,
		panel,
		source_rect
	)
	return true


func _draw_route_wind_indicator_procedural(
	canvas: Object,
	panel: Rect2,
	wind_model: Dictionary
) -> void:
	var center := panel.get_center()
	canvas.draw_rect(panel, Color(0.04, 0.025, 0.02, 0.88), true)
	canvas.draw_rect(panel, GOLD, false, 1.5)
	canvas.draw_line(
		Vector2(panel.position.x + 10.0, center.y),
		Vector2(panel.end.x - 10.0, center.y),
		Color(PAPER, 0.42),
		1.5,
		true
	)
	var direction := clampi(int(wind_model.get("direction", 0)), -1, 1)
	var strength_level := clampi(int(wind_model.get("strength_level", 0)), 0, 3)
	var cell_size := TowerAscentTuning.TEMP_ROUTE_WIND_STRENGTH_CELL_SIZE
	var cell_gap := TowerAscentTuning.TEMP_ROUTE_WIND_STRENGTH_CELL_GAP
	for side in [-1, 1]:
		for level in range(1, 4):
			var distance := 12.0 + float(level - 1) * (cell_size.x + cell_gap)
			var cell_center := center + Vector2(float(side) * distance, 10.0)
			var cell := Rect2(cell_center - cell_size * 0.5, cell_size)
			var active: bool = direction == int(side) and level <= strength_level
			if active:
				canvas.draw_rect(cell, Color(CINNABAR, 0.92), true)
			else:
				canvas.draw_rect(cell, Color(PAPER, 0.34), false, 1.0)
	canvas.draw_circle(center, 3.5, Color("fff1a6"))
	if direction == 0 or strength_level == 0:
		canvas.draw_circle(center, 8.0, Color(GOLD, 0.72), false, 1.5)
		return
	var arrow_direction := Vector2(float(direction), 0.0)
	var arrow_tip := center + arrow_direction * 42.0
	var arrow_base := center + arrow_direction * 12.0
	var perpendicular := Vector2(0.0, 1.0)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			arrow_tip,
			arrow_base + perpendicular * 6.0,
			arrow_base - perpendicular * 6.0,
		]),
		Color("ffcf59")
	)


func _draw_route_aim_gauge(canvas: Object, flow: Object) -> void:
	_draw_route_aim_gauge_with_textures(
		canvas,
		flow,
		ROUTE_AIM_GAUGE_FAN_TEXTURE,
		ROUTE_AIM_GAUGE_ARROW_TEXTURE
	)


func debug_draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	_draw_route_aim_gauge_with_textures(canvas, flow, fan_texture, arrow_texture)


func _draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	if not flow.has_method("get_route_aim_gauge_model"):
		return
	var model: Dictionary = flow.get_route_aim_gauge_model()
	if not bool(model.get("visible", false)):
		return
	var origin := _vector2(model.get("origin", Vector2.ZERO))
	var radius := TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
	var min_angle := deg_to_rad(float(model.get(
		"min_degrees",
		TowerAscentTuning.TEMP_ROUTE_AIM_MIN_DEGREES
	)))
	var max_angle := deg_to_rad(float(model.get(
		"max_degrees",
		TowerAscentTuning.TEMP_ROUTE_AIM_MAX_DEGREES
	)))
	var angle := deg_to_rad(float(model.get("angle_degrees", 0.0)))
	if not (fan_texture is Texture2D) or not (arrow_texture is Texture2D):
		_draw_route_aim_gauge_procedural(
			canvas,
			origin,
			radius,
			min_angle,
			max_angle,
			angle
		)
		return
	var fan := fan_texture as Texture2D
	var arrow := arrow_texture as Texture2D
	var texture_scale := (
		radius / TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_TEXTURE_RADIUS_PX
	)
	var fan_size := fan.get_size() * texture_scale
	var fan_pivot := fan_size * TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_PIVOT_RATIO
	canvas.draw_texture_rect(
		fan,
		Rect2(origin - fan_pivot, fan_size),
		false,
		Color.WHITE,
		false
	)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_center := (
		origin
		+ arrow_direction
		* radius
		* TowerAscentTuning.TEMP_ROUTE_AIM_ARROW_ORBIT_RATIO
	)
	var arrow_half_size := arrow.get_size() * texture_scale * 0.5
	var axis_x := Vector2(cos(angle), sin(angle))
	var axis_y := Vector2(-axis_x.y, axis_x.x)
	var points := PackedVector2Array([
		arrow_center - axis_x * arrow_half_size.x - axis_y * arrow_half_size.y,
		arrow_center + axis_x * arrow_half_size.x - axis_y * arrow_half_size.y,
		arrow_center + axis_x * arrow_half_size.x + axis_y * arrow_half_size.y,
		arrow_center - axis_x * arrow_half_size.x + axis_y * arrow_half_size.y,
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		uvs,
		arrow
	)


func _draw_route_aim_gauge_procedural(
	canvas: Object,
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	angle: float
) -> void:
	var outer_fan := _build_route_aim_fan(origin, radius, min_angle, max_angle, 28)
	var inner_fan := _build_route_aim_fan(origin, radius - 8.0, min_angle, max_angle, 28)
	canvas.draw_colored_polygon(outer_fan, Color(CINNABAR_DARK, 0.42))
	canvas.draw_colored_polygon(inner_fan, Color(GOLD, 0.18))
	canvas.draw_arc(
		origin,
		radius + 3.0,
		-PI * 0.5 + min_angle,
		-PI * 0.5 + max_angle,
		28,
		Color(CINNABAR, 0.16),
		12.0,
		true
	)
	canvas.draw_arc(
		origin,
		radius,
		-PI * 0.5 + min_angle,
		-PI * 0.5 + max_angle,
		28,
		Color(GOLD, 0.88),
		3.0,
		true
	)
	for tick_index in range(7):
		var ratio := float(tick_index) / 6.0
		var tick_angle := lerpf(min_angle, max_angle, ratio)
		var tick_direction := Vector2(sin(tick_angle), -cos(tick_angle))
		canvas.draw_line(
			origin + tick_direction * (radius - 10.0),
			origin + tick_direction * (radius - 3.0),
			Color(PAPER, 0.58),
			2.0,
			true
		)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_end := origin + arrow_direction * (radius - 6.0)
	canvas.draw_line(origin, arrow_end, Color(CINNABAR, 0.25), 10.0, true)
	canvas.draw_line(origin, arrow_end, Color("ffcf59"), 4.0, true)
	var perpendicular := Vector2(-arrow_direction.y, arrow_direction.x)
	var arrow_head := PackedVector2Array([
		arrow_end + arrow_direction * 7.0,
		arrow_end - arrow_direction * 5.0 + perpendicular * 5.0,
		arrow_end - arrow_direction * 5.0 - perpendicular * 5.0,
	])
	canvas.draw_colored_polygon(arrow_head, Color("fff1a6"))
	canvas.draw_circle(origin, 6.0, Color(CINNABAR, 0.28))
	canvas.draw_circle(origin, 3.0, Color("fff1a6"))


func _build_route_aim_fan(
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	segments: int
) -> PackedVector2Array:
	var points := PackedVector2Array([origin])
	for index in range(segments + 1):
		var ratio := float(index) / float(segments)
		var angle := lerpf(min_angle, max_angle, ratio)
		points.append(origin + Vector2(sin(angle), -cos(angle)) * radius)
	return points


func _draw_map_transition(canvas: CanvasItem, flow: Object) -> void:
	var progress: float = clampf(float(flow.get_map_transition_progress()), 0.0, 1.0)
	var current: Vector2 = flow.get_rest_node_position()
	var target: Vector2 = flow.get_selected_target_position()
	var marker := current.lerp(target, progress)
	canvas.draw_circle(marker, 12.0 + 3.0 * sin(progress * PI), CINNABAR)
	canvas.draw_circle(marker, 18.0, GOLD, false, 3.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(80.0, 704.0),
		"선택한 행로로 이동 중",
		HORIZONTAL_ALIGNMENT_CENTER,
		600.0,
		20,
		INK
	)


func _draw_fake_ending_teaser(canvas: CanvasItem, flow: Object) -> void:
	var model: Dictionary = (
		flow.get_ending_view_model()
		if flow.has_method("get_ending_view_model")
		else {}
	)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.02, 0.012, 0.01, 0.84), true)
	var panel := Rect2(104.0, 214.0, 552.0, 292.0)
	canvas.draw_rect(panel, Color("201813"), true)
	canvas.draw_rect(panel, CINNABAR, false, 4.0)
	canvas.draw_rect(panel.grow(-12.0), GOLD, false, 1.5)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(144.0, 286.0), str(model.get("title", "가짜 끝")), HORIZONTAL_ALIGNMENT_CENTER, 472.0, 30, PAPER)
	canvas.draw_line(Vector2(166.0, 310.0), Vector2(594.0, 310.0), Color(GOLD, 0.72), 2.0)
	canvas.draw_string(font, Vector2(132.0, 374.0), str(model.get("body", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 24, Color("f3dba8"))
	canvas.draw_string(font, Vector2(132.0, 454.0), str(model.get("prompt", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 15, Color(PAPER, 0.78))


func _draw_ending_choice(canvas: CanvasItem, flow: Object) -> void:
	_last_node_modal_button_draw_receipts.clear()
	var model: Dictionary = (
		flow.get_ending_choice_view_model()
		if flow.has_method("get_ending_choice_view_model")
		else {}
	)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.02, 0.012, 0.01, 0.84), true)
	var panel := Rect2(104.0, 156.0, 552.0, 430.0)
	canvas.draw_rect(panel, Color("f3e1b8"), true)
	canvas.draw_rect(panel, CINNABAR_DARK, false, 5.0)
	canvas.draw_rect(panel.grow(-12.0), GOLD, false, 1.5)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(144.0, 226.0), str(model.get("title", "왕의 시련")), HORIZONTAL_ALIGNMENT_CENTER, 472.0, 30, INK)
	canvas.draw_string(font, Vector2(132.0, 286.0), str(model.get("body", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 17, INK_SOFT)
	var actions: Array = model.get("actions", [])
	var selected_index := int(model.get("selected_index", 0))
	for index in range(actions.size()):
		var rect := Rect2(158.0, 382.0 + float(index) * 64.0, 444.0, 50.0)
		var selected := index == selected_index
		_draw_node_modal_unified_button(
			canvas, rect, actions[index] as Dictionary, selected, 1.0,
			{"hover_blend": 1.0 if selected else 0.0},
			BattleRenderQuality.is_fps_cap_lod_active() or BattleRenderQuality.is_high_refresh_lod_active(),
			true, "ending_choice"
		)
	canvas.draw_string(font, Vector2(132.0, 548.0), str(model.get("prompt", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 14, CINNABAR_DARK)


func prepare_settlement(model: Dictionary, restart: bool = true, icon_renderer: Object = null) -> void:
	_settlement_renderer.set_guardian_icon_renderer(icon_renderer)
	_settlement_renderer.prepare(model, restart)


func update_settlement(delta: float, model: Dictionary) -> void:
	_settlement_renderer.prepare(model, false)
	_settlement_renderer.update(delta)


func handle_settlement_pointer(event: InputEvent) -> bool:
	return _settlement_renderer.handle_pointer(event)


func get_settlement_renderer() -> Object:
	return _settlement_renderer


func _draw_run_settlement(canvas: CanvasItem, _flow: Object) -> void:
	_settlement_renderer.draw(canvas)


func _draw_gauntlet_transition(canvas: CanvasItem, flow: Object) -> void:
	var model: Dictionary = (
		flow.get_gauntlet_transition_view_model()
		if flow.has_method("get_gauntlet_transition_view_model")
		else {}
	)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.018, 0.012, 0.01, 0.9), true)
	var panel := Rect2(104.0, 170.0, 552.0, 390.0)
	canvas.draw_rect(panel, Color("201813"), true)
	canvas.draw_rect(panel, CINNABAR, false, 5.0)
	canvas.draw_rect(panel.grow(-12.0), GOLD, false, 1.5)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(144.0, 242.0), str(model.get("title", "4천왕 연전")), HORIZONTAL_ALIGNMENT_CENTER, 472.0, 30, PAPER)
	canvas.draw_line(Vector2(166.0, 268.0), Vector2(594.0, 268.0), Color(GOLD, 0.72), 2.0)
	canvas.draw_string(font, Vector2(132.0, 322.0), str(model.get("body", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 19, Color("f3dba8"))
	var opponent: Dictionary = model.get("opponent", {})
	canvas.draw_rect(Rect2(176.0, 352.0, 408.0, 54.0), Color(CINNABAR_DARK, 0.82), true)
	canvas.draw_string(
		font,
		Vector2(176.0, 387.0),
		str(opponent.get("display_name", "4천왕 슬롯")),
		HORIZONTAL_ALIGNMENT_CENTER,
		408.0,
		20,
		PAPER
	)
	canvas.draw_string(font, Vector2(132.0, 450.0), str(model.get("preserve", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 15, Color(PAPER, 0.82))
	canvas.draw_string(font, Vector2(132.0, 516.0), str(model.get("prompt", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 15, Color(GOLD, 0.9))


func _clip_line_to_rect(
	start: Vector2,
	finish: Vector2,
	rect: Rect2
) -> PackedVector2Array:
	var delta := finish - start
	var minimum_t := 0.0
	var maximum_t := 1.0
	var checks := [
		Vector2(-delta.x, start.x - rect.position.x),
		Vector2(delta.x, rect.end.x - start.x),
		Vector2(-delta.y, start.y - rect.position.y),
		Vector2(delta.y, rect.end.y - start.y),
	]
	for check_variant in checks:
		var check: Vector2 = check_variant
		var denominator: float = check.x
		var numerator: float = check.y
		if is_zero_approx(denominator):
			if numerator < 0.0:
				return PackedVector2Array()
			continue
		var ratio: float = numerator / denominator
		if denominator < 0.0:
			minimum_t = maxf(minimum_t, ratio)
		else:
			maximum_t = minf(maximum_t, ratio)
		if minimum_t > maximum_t:
			return PackedVector2Array()
	return PackedVector2Array([
		start + delta * minimum_t,
		start + delta * maximum_t,
	])


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO
