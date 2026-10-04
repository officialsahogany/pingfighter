extends RefCounted

const TransitionPresentation := preload("res://scripts/tower_ascent/tower_transition_presentation_renderer.gd")

const CommonNode := preload("res://scripts/tower_ascent/tower_common_node_renderer.gd")

const NodeBackdrops := preload("res://scripts/tower_ascent/tower_node_backdrop_renderer.gd")

const RoutePresentation := preload("res://scripts/tower_ascent/tower_route_presentation_renderer.gd")

const MapPresentation := preload("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")

const MapRenderModel := preload("res://scripts/tower_ascent/tower_map_render_model.gd")

const MapRouteGeometry := preload("res://scripts/tower_ascent/tower_map_route_geometry.gd")
var _map_route_geometry := MapRouteGeometry.new()

const ShopPresentation := preload("res://scripts/tower_ascent/tower_shop_presentation_renderer.gd")

const SpringRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_renderer.gd")
const SpringPrayerResultRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd")

const BalanceRenderer := preload("res://scripts/tower_ascent/tower_balance_renderer.gd")
var _balance_renderer := BalanceRenderer.new()
var _route_presentation := RoutePresentation.new(_balance_renderer)
var _shop_presentation := ShopPresentation.new(_balance_renderer)

const EventPresentation := preload("res://scripts/tower_ascent/tower_event_presentation_renderer.gd")

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")
var _node_buttons := NodeButtons.new()
var _transition_presentation := TransitionPresentation.new(_node_buttons)
var _spring_renderer := SpringRenderer.new(_node_buttons, _balance_renderer)
var _event_presentation := EventPresentation.new(_node_buttons)

const NodeVisualPolicy := preload("res://scripts/tower_ascent/tower_node_visual_policy.gd")

const CampfirePresentation := preload("res://scripts/tower_ascent/tower_campfire_presentation_renderer.gd")

const TrainingPresentation := preload("res://scripts/tower_ascent/tower_training_presentation_renderer.gd")
var _training_presentation := TrainingPresentation.new()
var _node_backdrops := NodeBackdrops.new(_training_presentation, _spring_renderer, _event_presentation)
var _common_node := CommonNode.new(_training_presentation, _shop_presentation, _node_buttons, _balance_renderer, _node_backdrops)

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const TextLayoutCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
static var _node_button_text_cache:
	get:
		return NodeButtons._node_button_text_cache
	set(value):
		NodeButtons._node_button_text_cache = value
const FBootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")
const TowerAscentEmberMapHudRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd"
)
const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)
var _floor_title_chrome:
	get:
		return _map_presentation._floor_title_chrome
	set(value):
		_map_presentation._floor_title_chrome = value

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
const CharacterInfoOverlayTextureDrawer = TrainingPresentation.CharacterInfoOverlayTextureDrawer
const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)
const ProjectResourceLoader = TrainingPresentation.ProjectResourceLoader
const TowerTrainingUiArtCatalog = TrainingPresentation.TowerTrainingUiArtCatalog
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
const SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH = ShopPresentation.SHOP_GOLD_FLOAT_ICON_TEXTURE_PATH
const SHOP_GOLD_FLOAT_ICON_TEXTURE := preload(
	"res://assets/sprites/perks/convert_to_gold_perk_icon.png"
)

const ROUTE_AIM_GAUGE_FAN_PATH = RoutePresentation.ROUTE_AIM_GAUGE_FAN_PATH
const ROUTE_AIM_GAUGE_ARROW_PATH = RoutePresentation.ROUTE_AIM_GAUGE_ARROW_PATH
const ROUTE_AIM_GAUGE_FAN_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png"
)
const ROUTE_AIM_GAUGE_ARROW_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png"
)
const ROUTE_WIND_VANE_ATLAS_PATH = RoutePresentation.ROUTE_WIND_VANE_ATLAS_PATH
const ROUTE_WIND_VANE_ATLAS_COLS = RoutePresentation.ROUTE_WIND_VANE_ATLAS_COLS
const ROUTE_WIND_VANE_ATLAS_ROWS = RoutePresentation.ROUTE_WIND_VANE_ATLAS_ROWS
const ROUTE_WIND_VANE_ATLAS_FRAMES = RoutePresentation.ROUTE_WIND_VANE_ATLAS_FRAMES
const ROUTE_WIND_VANE_FRAME_SIZE = RoutePresentation.ROUTE_WIND_VANE_FRAME_SIZE
const ROUTE_WIND_VANE_FRAME_CALM = RoutePresentation.ROUTE_WIND_VANE_FRAME_CALM
const ROUTE_WIND_VANE_FRAME_LEFT_WEAK = RoutePresentation.ROUTE_WIND_VANE_FRAME_LEFT_WEAK
const ROUTE_WIND_VANE_FRAME_LEFT_MEDIUM := 2
const ROUTE_WIND_VANE_FRAME_LEFT_STRONG := 3
const ROUTE_WIND_VANE_FRAME_RIGHT_WEAK = RoutePresentation.ROUTE_WIND_VANE_FRAME_RIGHT_WEAK
const ROUTE_WIND_VANE_FRAME_RIGHT_MEDIUM := 5
const ROUTE_WIND_VANE_FRAME_RIGHT_STRONG := 6
const ROUTE_PICKUP_BAG_TEXTURE := preload(
	"res://assets/sprites/perks/item_bag_expansion_perk_icon.png"
)
const TRAINING_DUMMY_TEXTURE_PATH = TrainingPresentation.TRAINING_DUMMY_TEXTURE_PATH
const TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH
const TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH = TrainingPresentation.TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH
# 피드백2 10항: 수련장 모달 크롬을 캐릭터 정보창의 한지+족자 액자 계열로.
# 자산은 정보창 정본 경로를 그대로 공유하고(GRT-042: 무거운 오버레이 코어를
# 콜드 생성하지 않고 텍스처만 직접 로드), static setter 주입식 공용 드로어를
# 재사용한다.
const TRAINING_HANJI_SURFACE_TEXTURE_PATH = TrainingPresentation.TRAINING_HANJI_SURFACE_TEXTURE_PATH
const TRAINING_LEDGER_FRAME_TEXTURE_PATH = TrainingPresentation.TRAINING_LEDGER_FRAME_TEXTURE_PATH
const TRAINING_DUMMY_TEXTURE_SIZE = TrainingPresentation.TRAINING_DUMMY_TEXTURE_SIZE
const TRAINING_DUMMY_TEXTURE_PIVOT = TrainingPresentation.TRAINING_DUMMY_TEXTURE_PIVOT
const TRAINING_DUMMY_VISIBLE_BOUNDS = TrainingPresentation.TRAINING_DUMMY_VISIBLE_BOUNDS
const TRAINING_DUMMY_FLOOR_OFFSET_PX = TrainingPresentation.TRAINING_DUMMY_FLOOR_OFFSET_PX
const TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE
const TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT
const TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
const TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT
const TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM = TrainingPresentation.TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
const TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE = TrainingPresentation.TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE
const TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO = TrainingPresentation.TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO

const NODE_ART_PATHS = MapRenderModel.NODE_ART_PATHS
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

const PLAYFIELD_SIZE = RoutePresentation.PLAYFIELD_SIZE
const MAP_RECT = MapPresentation.MAP_RECT
const MAP_SCROLL_TILE_SIZE = MapRenderModel.MAP_SCROLL_TILE_SIZE
const MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX = MapRenderModel.MAP_SCROLL_BAND_SEAM_OVERLAP_WORLD_PX
const MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX = MapRenderModel.MAP_SCROLL_BAND_SOURCE_EDGE_GUARD_WORLD_PX
const MAP_SCROLL_ROW_PITCH = MapRenderModel.MAP_SCROLL_ROW_PITCH
const MAP_SCROLL_NODE_ART_SIZE = MapRenderModel.MAP_SCROLL_NODE_ART_SIZE
const MAP_SCROLL_ROUTE_BRUSH_WIDTH = MapRouteGeometry.MAP_SCROLL_ROUTE_BRUSH_WIDTH
const MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH = MapRouteGeometry.MAP_SCROLL_ROUTE_BRUSH_TILE_LENGTH
const MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE = MapRouteGeometry.MAP_SCROLL_ROUTE_BRUSH_TILE_STRIDE
const MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO = MapRenderModel.MAP_SCROLL_ROUTE_ENDPOINT_CLEARANCE_RATIO
const MAP_SCROLL_PLAQUE_SIZE = MapPresentation.MAP_SCROLL_PLAQUE_SIZE
const MODAL_RECT = ShopPresentation.MODAL_RECT
const MAP_NODE_RADIUS = MapPresentation.MAP_NODE_RADIUS
const ACTIVE_NODE_RADIUS = MapPresentation.ACTIVE_NODE_RADIUS
const BALANCE_ROW_RECT = BalanceRenderer.BALANCE_ROW_RECT
const BALANCE_ENTRY_GAP = BalanceRenderer.BALANCE_ENTRY_GAP
const BALANCE_ICON_SIZE = BalanceRenderer.BALANCE_ICON_SIZE
const BALANCE_ICON_LEFT_PAD = BalanceRenderer.BALANCE_ICON_LEFT_PAD
const BALANCE_TEXT_GAP = BalanceRenderer.BALANCE_TEXT_GAP
const BALANCE_FONT_SIZE = BalanceRenderer.BALANCE_FONT_SIZE
const BALANCE_TEXT_OUTLINE_SIZE = BalanceRenderer.BALANCE_TEXT_OUTLINE_SIZE
const LAYOUT_FLAG_TRAINING_STAGE := "training_stage"
const LAYOUT_FLAG_SHOP_STACKED := "shop_stacked"
const LAYOUT_FLAG_HERO_CARD := "hero_card"
const LAYOUT_FLAG_PAGE_CONTROLS := "page_controls"
const TOWER_SHOP_FRAME_DRAW_OP_CEILING = ShopPresentation.TOWER_SHOP_FRAME_DRAW_OP_CEILING
const CAMPFIRE_BODY_DRAW_SIZE = CampfirePresentation.CAMPFIRE_BODY_DRAW_SIZE
const CAMPFIRE_WISP_DRAW_SIZE = CampfirePresentation.CAMPFIRE_WISP_DRAW_SIZE
const CAMPFIRE_FLAME_DRAW_SIZE = CampfirePresentation.CAMPFIRE_FLAME_DRAW_SIZE
const CAMPFIRE_WISP_GATHER_HEIGHT_RATIO = CampfirePresentation.CAMPFIRE_WISP_GATHER_HEIGHT_RATIO
# UI-009 measured sockets in the 512px dormant-hearth source.  The dark
# ellipse is the bowl's usable inner window; the narrow band immediately
# below it is the painted inner rim where the flame sprite must terminate.
const CAMPFIRE_BODY_SOURCE_SIZE = CampfirePresentation.CAMPFIRE_BODY_SOURCE_SIZE
const CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT = CampfirePresentation.CAMPFIRE_BRAZIER_INNER_WINDOW_SOURCE_RECT
const CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT = CampfirePresentation.CAMPFIRE_BRAZIER_RIM_BAND_SOURCE_RECT
const CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y = CampfirePresentation.CAMPFIRE_LOWER_LOG_TOP_SOURCE_Y
const FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV = CampfirePresentation.FEEDBACK18_BA_LEGACY_FLAME_ANCHOR_ENV
const CAMPFIRE_WISP_STARTS = CampfirePresentation.CAMPFIRE_WISP_STARTS

const INK = MapPresentation.INK
const INK_SOFT = MapPresentation.INK_SOFT
const PAPER = MapPresentation.PAPER
const PAPER_DEEP = MapPresentation.PAPER_DEEP
const CINNABAR = MapPresentation.CINNABAR
const CINNABAR_DARK = MapPresentation.CINNABAR_DARK
const GOLD = MapPresentation.GOLD
const SEALED = MapPresentation.SEALED
const SCRIPTED_EVENT_NORMAL_TEXT_COLOR = EventPresentation.SCRIPTED_EVENT_NORMAL_TEXT_COLOR
const SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR = EventPresentation.SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR
const SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR = EventPresentation.SCRIPTED_EVENT_SHADOW_PORTRAIT_COLOR
const SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR = EventPresentation.SCRIPTED_EVENT_SHADOW_PORTRAIT_BACKDROP_COLOR
const MAP_SURROUND_HUMAN = MapRenderModel.MAP_SURROUND_HUMAN
const MAP_SURROUND_IMMORTAL = MapRenderModel.MAP_SURROUND_IMMORTAL
const MAP_SCROLL_EDGE_INK_SCREEN_PX = MapPresentation.MAP_SCROLL_EDGE_INK_SCREEN_PX
const MAP_SCROLL_EDGE_GAP_RATIO = MapPresentation.MAP_SCROLL_EDGE_GAP_RATIO
const SUBCOVER_ZOOM_EPSILON = MapRenderModel.SUBCOVER_ZOOM_EPSILON

# Fixed base geometry is prepared at construction, never allocated or mutated in draw.
var _scripted_event_portrait_robe_points:
	get:
		return _event_presentation._scripted_event_portrait_robe_points
	set(value):
		_event_presentation._scripted_event_portrait_robe_points = value
var _scripted_event_shadow_body_points:
	get:
		return _event_presentation._scripted_event_shadow_body_points
	set(value):
		_event_presentation._scripted_event_shadow_body_points = value
var _cached_graph_key:
	get:
		return _map_render_model._cached_graph_key
	set(value):
		_map_render_model._cached_graph_key = value
var _cached_render_model: Dictionary:
	get:
		return _map_render_model._cached_render_model
	set(value):
		_map_render_model._cached_render_model = value
var _cached_fullscreen_key:
	get:
		return _map_render_model._cached_fullscreen_key
	set(value):
		_map_render_model._cached_fullscreen_key = value
var _fullscreen_geometry_prewarm: Dictionary:
	get:
		return _map_render_model._fullscreen_geometry_prewarm
	set(value):
		_map_render_model._fullscreen_geometry_prewarm = value
var _route_geometry_cache: Dictionary:
	get:
		return _map_render_model._route_geometry_cache
	set(value):
		_map_render_model._route_geometry_cache = value
var _route_geometry_hit_count:
	get:
		return _map_render_model._route_geometry_hit_count
	set(value):
		_map_render_model._route_geometry_hit_count = value
var _route_geometry_build_count:
	get:
		return _map_render_model._route_geometry_build_count
	set(value):
		_map_render_model._route_geometry_build_count = value
var _cached_fullscreen_model: Dictionary:
	get:
		return _map_render_model._cached_fullscreen_model
	set(value):
		_map_render_model._cached_fullscreen_model = value
# 피드백25 B: 배지 앵커 영수증은 지도 프레젠테이션 렌더러가 소유한다(forwarding).
var last_floor_ember_badge_anchor: Dictionary:
	get:
		return _map_presentation.last_floor_ember_badge_anchor
	set(value):
		_map_presentation.last_floor_ember_badge_anchor = value

var _last_fullscreen_model: Dictionary:
	get:
		return _map_render_model._last_fullscreen_model
	set(value):
		_map_render_model._last_fullscreen_model = value
var _graph_cache_build_count:
	get:
		return _map_render_model._graph_cache_build_count
	set(value):
		_map_render_model._graph_cache_build_count = value
var _fullscreen_cache_build_count:
	get:
		return _map_render_model._fullscreen_cache_build_count
	set(value):
		_map_render_model._fullscreen_cache_build_count = value
var _path_cache_build_count:
	get:
		return _map_render_model._path_cache_build_count
	set(value):
		_map_render_model._path_cache_build_count = value
var _tower_shop_draw_debug_state: Dictionary:
	get:
		return _shop_presentation._tower_shop_draw_debug_state
	set(value):
		_shop_presentation._tower_shop_draw_debug_state = value
var _path_cached_dot_count:
	get:
		return _map_render_model._path_cached_dot_count
	set(value):
		_map_render_model._path_cached_dot_count = value
var _path_cached_dot_gap:
	get:
		return _map_render_model._path_cached_dot_gap
	set(value):
		_map_render_model._path_cached_dot_gap = value
var _path_cached_brush_segment_count:
	get:
		return _map_render_model._path_cached_brush_segment_count
	set(value):
		_map_render_model._path_cached_brush_segment_count = value
var _map_iconography := TowerAscentMapIconography.new()
var _map_icon_bitmap_draw_count_by_kind: Dictionary:
	get:
		return _map_presentation._map_icon_bitmap_draw_count_by_kind
	set(value):
		_map_presentation._map_icon_bitmap_draw_count_by_kind = value
var _map_icon_fallback_draw_count_by_kind: Dictionary:
	get:
		return _map_presentation._map_icon_fallback_draw_count_by_kind
	set(value):
		_map_presentation._map_icon_fallback_draw_count_by_kind = value
var _noncombat_bitmap_draw_count_by_kind: Dictionary:
	get:
		return _node_backdrops._noncombat_bitmap_draw_count_by_kind
	set(value):
		_node_backdrops._noncombat_bitmap_draw_count_by_kind = value
var _noncombat_procedural_draw_count_by_kind: Dictionary:
	get:
		return _node_backdrops._noncombat_procedural_draw_count_by_kind
	set(value):
		_node_backdrops._noncombat_procedural_draw_count_by_kind = value
var _last_rpg_dialogue_draw_receipt: Dictionary = {}
var _campfire_unified_button_drawer: Object:
	get:
		return _node_buttons._campfire_unified_button_drawer
	set(value):
		_node_buttons._campfire_unified_button_drawer = value
var _campfire_presentation := CampfirePresentation.new(_campfire_unified_button_drawer)
var _last_campfire_button_draw_receipts: Array[Dictionary]:
	get:
		return _campfire_presentation._last_campfire_button_draw_receipts
	set(value):
		_campfire_presentation._last_campfire_button_draw_receipts = value
var _last_node_modal_button_draw_receipts: Array[Dictionary]:
	get:
		return _node_buttons._last_node_modal_button_draw_receipts
	set(value):
		_node_buttons._last_node_modal_button_draw_receipts = value
var _last_scripted_event_question_layout: Dictionary:
	get:
		return _event_presentation._last_scripted_event_question_layout
	set(value):
		_event_presentation._last_scripted_event_question_layout = value
var _last_campfire_art_draw_receipt: Dictionary:
	get:
		return _campfire_presentation._last_campfire_art_draw_receipt
	set(value):
		_campfire_presentation._last_campfire_art_draw_receipt = value
var _guardian_spring_capsule_draw_observer_for_tests:
	get:
		return _spring_renderer._guardian_spring_capsule_draw_observer_for_tests
	set(value):
		_spring_renderer._guardian_spring_capsule_draw_observer_for_tests = value
var _map_cloud_layer := TowerAscentMapCloudLayer.new()
var _map_render_model := MapRenderModel.new(_map_route_geometry, _map_iconography, _map_cloud_layer)
var _map_presentation := MapPresentation.new(_map_render_model, _map_route_geometry, _node_buttons, _map_iconography, _map_cloud_layer)
var _floor_reveal_presentation:
	get:
		return _map_presentation._floor_reveal_presentation
	set(value):
		_map_presentation._floor_reveal_presentation = value
var _route_wind_vane_atlas_texture: Texture2D:
	get:
		return _route_presentation._route_wind_vane_atlas_texture
	set(value):
		_route_presentation._route_wind_vane_atlas_texture = value
var _training_dummy_texture: Texture2D:
	get:
		return _training_presentation._training_dummy_texture
	set(value):
		_training_presentation._training_dummy_texture = value
var _training_timing_gauge_frame_texture: Texture2D:
	get:
		return _training_presentation._training_timing_gauge_frame_texture
	set(value):
		_training_presentation._training_timing_gauge_frame_texture = value
var _training_timing_gauge_pointer_texture: Texture2D:
	get:
		return _training_presentation._training_timing_gauge_pointer_texture
	set(value):
		_training_presentation._training_timing_gauge_pointer_texture = value
var _training_hanji_surface_texture: Texture2D:
	get:
		return _training_presentation._training_hanji_surface_texture
	set(value):
		_training_presentation._training_hanji_surface_texture = value
var _training_ledger_frame_texture: Texture2D:
	get:
		return _training_presentation._training_ledger_frame_texture
	set(value):
		_training_presentation._training_ledger_frame_texture = value
var _training_ui_art_catalog: Object:
	get:
		return _training_presentation._training_ui_art_catalog
	set(value):
		_training_presentation._training_ui_art_catalog = value
var _scripted_event_catalog: Object:
	get:
		return _node_backdrops._scripted_event_catalog
	set(value):
		_node_backdrops._scripted_event_catalog = value
const TowerSanjeokPortraitArt := preload("res://scripts/tower_ascent/tower_sanjeok_portrait_art.gd")
var _sanjeok_portrait_art: Object:
	get:
		return _event_presentation._sanjeok_portrait_art
	set(value):
		_event_presentation._sanjeok_portrait_art = value
var _training_ui_c01_last_draw_receipt: Dictionary:
	get:
		return _training_presentation._training_ui_c01_last_draw_receipt
	set(value):
		_training_presentation._training_ui_c01_last_draw_receipt = value
var _route_wind_effect_renderer: Object:
	get:
		return _route_presentation._route_wind_effect_renderer
	set(value):
		_route_presentation._route_wind_effect_renderer = value
var _route_collision_fx_renderer: Object:
	get:
		return _route_presentation._route_collision_fx_renderer
	set(value):
		_route_presentation._route_collision_fx_renderer = value
var _ember_pickup_drawer: Script:
	get:
		return _route_presentation._ember_pickup_drawer
	set(value):
		_route_presentation._ember_pickup_drawer = value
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
		12:
			phase_done = _event_presentation.prewarm_taiji_portrait_assets_step()
	if trace_start > 0:
		FBootTrace.finish("boot.tower.renderer_step.%d" % phase, trace_start)
	if not phase_done:
		return false
	_boot_asset_step += 1
	_boot_assets_prewarmed = _boot_asset_step >= 13
	return _boot_assets_prewarmed


func prewarm_sanjeok_portrait_assets_step() -> bool:
	return _event_presentation.prewarm_sanjeok_portrait_assets_step()


func prewarm_training_ui_art_assets() -> Dictionary:
	return _training_presentation.prewarm_training_ui_art_assets()


func get_training_ui_art_debug_state() -> Dictionary:
	return _training_presentation.get_training_ui_art_debug_state()


func get_training_ui_c01_last_draw_receipt() -> Dictionary:
	return _training_presentation.get_training_ui_c01_last_draw_receipt()


func prewarm_training_hanji_chrome_assets() -> void:
	_training_presentation.prewarm_training_hanji_chrome_assets()


func get_training_hanji_chrome_debug_state() -> Dictionary:
	return _training_presentation.get_training_hanji_chrome_debug_state()


func prewarm_training_dummy_asset() -> void:
	_training_presentation.prewarm_training_dummy_asset()


func get_training_dummy_asset_paths() -> PackedStringArray:
	return _training_presentation.get_training_dummy_asset_paths()


func get_training_dummy_asset_contract() -> Dictionary:
	return _training_presentation.get_training_dummy_asset_contract()


func get_training_dummy_asset_debug_state() -> Dictionary:
	return _training_presentation.get_training_dummy_asset_debug_state()


func debug_set_training_dummy_texture(texture: Variant) -> void:
	_training_presentation.debug_set_training_dummy_texture(texture)


func prewarm_training_timing_gauge_assets() -> void:
	_training_presentation.prewarm_training_timing_gauge_assets()


func get_training_timing_gauge_asset_paths() -> PackedStringArray:
	return _training_presentation.get_training_timing_gauge_asset_paths()


func get_training_timing_gauge_asset_contract() -> Dictionary:
	return _training_presentation.get_training_timing_gauge_asset_contract()


func get_training_timing_gauge_asset_debug_state() -> Dictionary:
	return _training_presentation.get_training_timing_gauge_asset_debug_state()


func debug_set_training_timing_gauge_textures(
	frame_texture: Variant,
	pointer_texture: Variant
) -> void:
	_training_presentation.debug_set_training_timing_gauge_textures(frame_texture, pointer_texture)


func _has_training_timing_gauge_assets() -> bool:
	return _training_presentation._has_training_timing_gauge_assets()


static func _texture_size(texture: Texture2D) -> Vector2i:
	return Vector2i(texture.get_size()) if texture != null else Vector2i.ZERO


static func build_training_timing_gauge_track_rect(gauge_rect: Rect2) -> Rect2:
	return TrainingPresentation.build_training_timing_gauge_track_rect(gauge_rect)


static func build_training_timing_gauge_zone_layout(
	track_rect: Rect2,
	great_left_start: float,
	critical_start: float,
	critical_end: float,
	great_right_end: float,
	erosion_px: float
) -> Dictionary:
	return TrainingPresentation.build_training_timing_gauge_zone_layout(
		track_rect,
		great_left_start,
		critical_start,
		critical_end,
		great_right_end,
		erosion_px
	)


func get_route_aim_gauge_asset_paths() -> PackedStringArray:
	return _route_presentation.get_route_aim_gauge_asset_paths()


static func surround_color_for_realm(realm_kind: String) -> Color:
	return MapRenderModel.surround_color_for_realm(realm_kind)


func get_route_wind_vane_asset_paths() -> PackedStringArray:
	return _route_presentation.get_route_wind_vane_asset_paths()


func get_route_wind_vane_asset_contract() -> Dictionary:
	return _route_presentation.get_route_wind_vane_asset_contract()


func get_route_wind_vane_asset_debug_state() -> Dictionary:
	return _route_presentation.get_route_wind_vane_asset_debug_state()


func debug_set_route_wind_vane_atlas_texture(texture: Variant) -> void:
	_route_presentation.debug_set_route_wind_vane_atlas_texture(texture)


func draw(canvas: CanvasItem, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	if canvas == null or flow == null or not flow.has_method("is_active") or not bool(flow.is_active()):
		return
	var phase_name := str(flow.get_phase_name())
	if phase_name != "ROUTE_AIM":
		# 경로 픽업 광원 호스트는 ROUTE_AIM 프레임만 sync 된다 — 다른 국면 프레임에서 내린다(잔상 방지).
		_route_presentation.hide_route_collision_fx_host()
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
	var model := build_fullscreen_map_model_for_draw(flow, viewport_rect)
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
	return _node_backdrops.build_noncombat_node_background_model(flow, viewport_rect)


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
	_node_backdrops._draw_noncombat_node_background_model(canvas, model)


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
	return _map_render_model.build_fullscreen_map_model(flow, viewport_rect, allow_yield)


func build_fullscreen_map_model_for_draw(flow: Object, viewport_rect: Rect2) -> Dictionary:
	# Per-frame draw only: a route-geometry rebuild is staged across frames while
	# the previous map of the same phase, size and mode stays on screen. Other
	# callers keep the synchronous builder above.
	return _map_render_model.build_fullscreen_map_model(flow, viewport_rect, false, true)


func _build_full_tower_overview_base(flow: Object, active_base: Dictionary) -> Dictionary:
	return _map_render_model._build_full_tower_overview_base(flow, active_base)


func _build_static_fullscreen_map_model(
	base: Dictionary,
	viewport_rect: Rect2,
	fit_content_width: bool = true,
	_prewarm_key: String = "",
	allow_yield: bool = false
) -> Dictionary:
	return _map_render_model._build_static_fullscreen_map_model(
		base,
		viewport_rect,
		fit_content_width,
		_prewarm_key,
		allow_yield
	)


func _build_fullscreen_transition_marker(
	flow: Object,
	base: Dictionary,
	world_rect: Rect2,
	position_by_id: Dictionary,
	edges_value: Variant
) -> Dictionary:
	return _map_render_model._build_fullscreen_transition_marker(flow, base, world_rect, position_by_id, edges_value)


func get_node_art_asset_paths() -> Array[String]:
	var result: Array[String] = []
	for path_value in NODE_ART_PATHS.values():
		var path := str(path_value)
		if not result.has(path):
			result.append(path)
	return result


func build_map_icon_presentation(node: Dictionary) -> Dictionary:
	return _map_presentation.build_map_icon_presentation(node)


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
	_spring_renderer.set_guardian_spring_capsule_draw_observer_for_tests(observer)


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
	return _map_render_model.get_last_fullscreen_camera_offset()


func get_last_fullscreen_camera_model() -> Dictionary:
	return _map_render_model.get_last_fullscreen_camera_model()


func resolve_fullscreen_node_id_at_screen_position(
	screen_position: Vector2
) -> String:
	return _map_render_model.resolve_fullscreen_node_id_at_screen_position(screen_position)


func _draw_fullscreen_map_model(
	canvas: CanvasItem,
	flow: Object,
	model: Dictionary,
	walker_model: Dictionary = {}
) -> void:
	_map_presentation._draw_fullscreen_map_model(canvas, flow, model, walker_model)


func _draw_fullscreen_map_footer(
	canvas: Object,
	panel_rect: Rect2,
	font: Font,
	text_color: Color
) -> void:
	_map_presentation._draw_fullscreen_map_footer(canvas, panel_rect, font, text_color)


func _draw_subcover_scroll_edge_treatment(
	canvas: CanvasItem,
	view_rect: Rect2,
	map_world_rect: Rect2,
	camera_model: Dictionary
) -> void:
	_map_presentation._draw_subcover_scroll_edge_treatment(canvas, view_rect, map_world_rect, camera_model)


func _draw_fullscreen_castle(
	canvas: CanvasItem,
	content_rect: Rect2,
	world_rect: Rect2,
	floor_bands_value: Variant,
	realm_kind: String = "human_realm",
	camera_model: Dictionary = {}
) -> void:
	_map_presentation._draw_fullscreen_castle(
		canvas,
		content_rect,
		world_rect,
		floor_bands_value,
		realm_kind,
		camera_model
	)


func _draw_fullscreen_floor_guides(
	canvas: CanvasItem,
	content_rect: Rect2,
	floor_bands_value: Variant,
	camera_model: Dictionary,
	resolution_by_key_value: Variant,
	map_scale: float = 1.0
) -> void:
	_map_presentation._draw_fullscreen_floor_guides(
		canvas,
		content_rect,
		floor_bands_value,
		camera_model,
		resolution_by_key_value,
		map_scale
	)


func _draw_immortal_realm_backdrop(canvas: CanvasItem, content_rect: Rect2) -> void:
	_map_presentation._draw_immortal_realm_backdrop(canvas, content_rect)


func _draw_locked_phase_hints(
	canvas: CanvasItem,
	panel_rect: Rect2,
	hints_value: Variant
) -> void:
	_map_presentation._draw_locked_phase_hints(canvas, panel_rect, hints_value)


func _draw_floor_reveal_title(
	canvas: CanvasItem,
	view_rect: Rect2,
	reveal_visual: Dictionary
) -> void:
	_map_presentation._draw_floor_reveal_title(canvas, view_rect, reveal_visual)


# 모션 앵커는 D 의 레이아웃에서만 나온다. 크롬이 그리지 않는 프레임
# (비활성 / 알파 0 / 자산 미로드) 에서는 빈 사전을 돌려 모션도 함께 쉰다.
func _build_floor_reveal_motion_anchors(
	view_rect: Rect2,
	reveal_visual: Dictionary
) -> Dictionary:
	return _map_presentation._build_floor_reveal_motion_anchors(view_rect, reveal_visual)


func get_floor_title_chrome_receipt() -> Dictionary:
	return _map_presentation.get_floor_title_chrome_receipt()

func _draw_fullscreen_transition_marker(
	canvas: CanvasItem,
	marker_value: Variant,
	walker_model: Dictionary = {},
	art_size: float = 24.0,
	camera_model: Dictionary = {}
) -> void:
	_map_presentation._draw_fullscreen_transition_marker(
		canvas,
		marker_value,
		walker_model,
		art_size,
		camera_model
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
	return _map_presentation._draw_fullscreen_walker(
		canvas,
		walker_model,
		position,
		facing_right,
		travel_progress,
		art_size,
		marker_scale,
		marker_alpha
	)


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
	_map_presentation._draw_fullscreen_map_node(
		canvas,
		node,
		active_candidate_ids,
		current_node_id,
		selected_target_id,
		pointer_selected_node_id,
		content_rect,
		camera_model
	)


func _draw_map_surface(
	canvas: CanvasItem,
	flow: Object,
	map_overlay: bool = false
) -> void:
	_map_presentation._draw_map_surface(canvas, flow, map_overlay)


func build_render_model(flow: Object) -> Dictionary:
	return _map_render_model.build_render_model(flow)


func build_scroll_background_model(
	floor_bands_value: Variant,
	world_rect: Rect2,
	realm_kind: String,
	resolution_by_key_value: Variant,
	tile_size: Vector2 = MAP_SCROLL_TILE_SIZE
) -> Dictionary:
	return _map_render_model.build_scroll_background_model(
		floor_bands_value,
		world_rect,
		realm_kind,
		resolution_by_key_value,
		tile_size
	)


func get_map_scroll_band_seam_overlap_world_px() -> float:
	return _map_render_model.get_map_scroll_band_seam_overlap_world_px()


func get_map_scroll_band_source_edge_guard_world_px() -> float:
	return _map_render_model.get_map_scroll_band_source_edge_guard_world_px()


func resolve_segment_floor_for_world_y(
	floor_bands_value: Variant,
	world_y: float
) -> int:
	return _map_render_model.resolve_segment_floor_for_world_y(floor_bands_value, world_y)


func _collect_map_scroll_asset_resolutions(flow: Object) -> Dictionary:
	return _map_render_model._collect_map_scroll_asset_resolutions(flow)


func _build_legacy_floor_band_markers(floors_value: Variant, nodes: Array) -> Array[Dictionary]:
	return _map_render_model._build_legacy_floor_band_markers(floors_value, nodes)


func _build_legacy_route_edges(edges_value: Variant, nodes: Array) -> Array[Dictionary]:
	return _map_render_model._build_legacy_route_edges(edges_value, nodes)


func resolve_route_brush_asset_key(
	edge: Dictionary,
	route_history_value: Variant,
	active_candidate_ids_value: Variant,
	current_node_id: String
) -> String:
	return _map_route_geometry.resolve_route_brush_asset_key(
		edge,
		route_history_value,
		active_candidate_ids_value,
		current_node_id
	)


func should_draw_route_edge_in_view(
	edge: Dictionary,
	asset_key: String,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> bool:
	return _map_route_geometry.should_draw_route_edge_in_view(edge, asset_key, clip_rect, camera_model)


func _segment_intersects_rect(from_pos: Vector2, to_pos: Vector2, rect: Rect2) -> bool:
	return _map_route_geometry._segment_intersects_rect(from_pos, to_pos, rect)


func build_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	return _map_route_geometry.build_route_brush_strip(points, map_scale)


func build_completed_route_brush_strip(
	points: PackedVector2Array,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	return _map_route_geometry.build_completed_route_brush_strip(points, map_scale)


func _sample_polyline_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	return _map_route_geometry._sample_polyline_at_distance(points, cumulative_distances, distance)


func _polyline_normal_at_distance(
	points: PackedVector2Array,
	cumulative_distances: PackedFloat32Array,
	distance: float
) -> Vector2:
	return _map_route_geometry._polyline_normal_at_distance(points, cumulative_distances, distance)


func _attach_route_brush_strips(
	edges_value: Variant,
	map_scale: float = 1.0
) -> Array[Dictionary]:
	return _map_route_geometry._attach_route_brush_strips(edges_value, map_scale)


func _route_brush_quads_for_asset(edge: Dictionary, asset_key: String) -> Array:
	return _map_route_geometry._route_brush_quads_for_asset(edge, asset_key)


func _route_brush_segment_count(edges_value: Variant) -> int:
	return _map_route_geometry._route_brush_segment_count(edges_value)


func _packed_points_bounds(points: PackedVector2Array) -> Rect2:
	return _map_route_geometry._packed_points_bounds(points)


func _cached_map_scroll_texture(
	resolution_by_key_value: Variant,
	asset_key: String
) -> Texture2D:
	return _map_presentation._cached_map_scroll_texture(resolution_by_key_value, asset_key)


func _draw_route_brush_strip(
	canvas: CanvasItem,
	brush_quads_value: Variant,
	texture: Texture2D,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> void:
	_map_presentation._draw_route_brush_strip(canvas, brush_quads_value, texture, clip_rect, camera_model)


func _draw_fullscreen_procedural_dotted_edge(
	canvas: CanvasItem,
	edge: Dictionary,
	content_rect: Rect2,
	camera_model: Dictionary,
	art_size: float
) -> void:
	_map_presentation._draw_fullscreen_procedural_dotted_edge(
		canvas,
		edge,
		content_rect,
		camera_model,
		art_size
	)


func _draw_scroll_background_model(
	canvas: CanvasItem,
	model: Dictionary,
	clip_rect: Rect2,
	camera_model: Dictionary = {}
) -> void:
	_map_presentation._draw_scroll_background_model(canvas, model, clip_rect, camera_model)


func _draw_scroll_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	world_target: Rect2,
	clip_rect: Rect2,
	camera_model: Dictionary,
	normalized_source_rect: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
) -> void:
	_map_presentation._draw_scroll_texture_region(
		canvas,
		texture,
		world_target,
		clip_rect,
		camera_model,
		normalized_source_rect
	)


func resolve_scroll_texture_phase_sample(
	point_y: float,
	has_entry: bool,
	projected_entry: Rect2,
	projected_body: Rect2,
	entry_source_rect: Rect2,
	body_source_rect: Rect2
) -> Vector2:
	return _map_presentation.resolve_scroll_texture_phase_sample(
		point_y,
		has_entry,
		projected_entry,
		projected_body,
		entry_source_rect,
		body_source_rect
	)


func _draw_scroll_texture_phase(
	canvas: CanvasItem,
	tile: Dictionary,
	clip_rect: Rect2,
	camera_model: Dictionary
) -> void:
	_map_presentation._draw_scroll_texture_phase(canvas, tile, clip_rect, camera_model)


func get_render_cache_debug_state() -> Dictionary:
	return _map_render_model.get_render_cache_debug_state()


func _draw_title(canvas: CanvasItem, flow: Object, map_overlay: bool = false) -> void:
	_map_presentation._draw_title(canvas, flow, map_overlay)


func _draw_route_map(canvas: CanvasItem, flow: Object, map_overlay: bool = false) -> void:
	_map_presentation._draw_route_map(canvas, flow, map_overlay)


func _draw_floor_bands(
	canvas: CanvasItem,
	floors: Array,
	nodes: Array,
	resolution_by_key_value: Variant = {}
) -> void:
	_map_presentation._draw_floor_bands(canvas, floors, nodes, resolution_by_key_value)


func _draw_floor_plaque(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	clip_rect: Rect2,
	floor_number: int
) -> void:
	_map_presentation._draw_floor_plaque(canvas, texture, target_rect, clip_rect, floor_number)


func build_floor_plaque_target_rect(center: Vector2, map_scale: float = 1.0) -> Rect2:
	return _map_presentation.build_floor_plaque_target_rect(center, map_scale)


func build_horizontal_three_slice_model(
	texture_size: Vector2,
	target_rect: Rect2
) -> Array[Dictionary]:
	return _map_presentation.build_horizontal_three_slice_model(texture_size, target_rect)


func _draw_horizontal_three_slice(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	clip_rect: Rect2
) -> void:
	_map_presentation._draw_horizontal_three_slice(canvas, texture, target_rect, clip_rect)


func _draw_clipped_screen_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	target_rect: Rect2,
	source_rect: Rect2,
	clip_rect: Rect2
) -> void:
	_map_presentation._draw_clipped_screen_texture_region(
		canvas,
		texture,
		target_rect,
		source_rect,
		clip_rect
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
	_map_presentation._draw_map_node(
		canvas,
		node,
		active_candidate_ids,
		current_node_id,
		selected_target_id,
		map_overlay
	)


func _record_map_icon_draw(
	node: Dictionary,
	presentation: Dictionary,
	drew_bitmap: bool
) -> void:
	_map_presentation._record_map_icon_draw(node, presentation, drew_bitmap)


func _increment_draw_count(counts: Dictionary, key: String) -> void:
	_map_presentation._increment_draw_count(counts, key)


func _map_icon_modulate(
	route_locked: bool,
	skipped: bool,
	completed: bool,
	current: bool
) -> Color:
	return _map_presentation._map_icon_modulate(route_locked, skipped, completed, current)


func build_node_modal_backdrop_model(
	node_kind: String,
	viewport_rect: Rect2
) -> Dictionary:
	return _node_backdrops.build_node_modal_backdrop_model(node_kind, viewport_rect)


func _draw_node_modal_backdrop(
	canvas: CanvasItem,
	viewport_rect: Rect2,
	node_kind: String
) -> void:
	_node_backdrops._draw_node_modal_backdrop(canvas, viewport_rect, node_kind)


func _draw_node_modal_gradient(canvas: CanvasItem, model: Dictionary) -> void:
	_node_backdrops._draw_node_modal_gradient(canvas, model)


func _draw_training_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_training_presentation._draw_training_backdrop(canvas, rect, accent)


func _draw_fallen_monk_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_node_backdrops._draw_fallen_monk_backdrop(canvas, rect, accent)


func _draw_guardian_spring_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_spring_renderer._draw_guardian_spring_backdrop(canvas, rect, accent)


func _draw_rest_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_node_backdrops._draw_rest_backdrop(canvas, rect, accent)


func _draw_taiji_elder_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_event_presentation._draw_taiji_elder_backdrop(canvas, rect, accent)


func _draw_scripted_event_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_event_presentation._draw_scripted_event_backdrop(canvas, rect, accent)


func _draw_campfire_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	_campfire_presentation._draw_campfire_presentation(
		canvas,
		model,
		presentation,
		render_context,
		_last_rpg_dialogue_draw_receipt
	)
	_last_rpg_dialogue_draw_receipt = _campfire_presentation.get_dialogue_draw_receipt()


static func _campfire_asset_bundle(render_context: Dictionary) -> Dictionary:
	return CampfirePresentation._campfire_asset_bundle(render_context)


static func _campfire_bitmap_bundle_ready(bundle: Dictionary) -> bool:
	return CampfirePresentation._campfire_bitmap_bundle_ready(bundle)


func _draw_campfire_bitmap_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	bundle: Dictionary,
	content_scale: float,
	content_offset: Vector2,
	fire_center: Vector2
) -> Dictionary:
	return _campfire_presentation._draw_campfire_bitmap_art(
		canvas,
		presentation,
		bundle,
		content_scale,
		content_offset,
		fire_center
	)


func _campfire_wisp_gather_target(
	body_layout: Dictionary,
	fallback: Vector2
) -> Vector2:
	return _campfire_presentation._campfire_wisp_gather_target(body_layout, fallback)


func build_campfire_bitmap_layout(
	fire_center: Vector2,
	content_scale: float = 1.0,
	body_scale: float = 1.0,
	flame_scale: float = 1.0
) -> Dictionary:
	return _campfire_presentation.build_campfire_bitmap_layout(fire_center, content_scale, body_scale, flame_scale)


func _draw_campfire_procedural_art(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	fire_rect: Rect2,
	fire_center: Vector2,
	intensity: float,
	elapsed_sec: float
) -> void:
	_campfire_presentation._draw_campfire_procedural_art(
		canvas,
		presentation,
		content_scale,
		fire_rect,
		fire_center,
		intensity,
		elapsed_sec
	)


func _draw_common_node_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	_node_backdrops._draw_common_node_backdrop(canvas, rect, accent)


func _screen_point(point: Vector2, scale_value: float, offset: Vector2) -> Vector2:
	return offset + point * scale_value


func snap_scroll_background_rect(rect: Rect2) -> Rect2:
	return _map_presentation.snap_scroll_background_rect(rect)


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
	_common_node._draw_node_modal(canvas, model_value, render_context)


static func build_tower_node_card_visual_state(
	node_kind: String,
	canonical_reward_card_spec: bool,
	interaction_visuals: Array,
	action_index: int,
	has_pointer_visuals: bool,
	node_accent: Color
) -> Dictionary:
	return NodeVisualPolicy.build_tower_node_card_visual_state(
		node_kind,
		canonical_reward_card_spec,
		interaction_visuals,
		action_index,
		has_pointer_visuals,
		node_accent
	)


func get_tower_shop_draw_debug_state_for_tests() -> Dictionary:
	return _shop_presentation.get_tower_shop_draw_debug_state_for_tests()


func build_tower_shop_header_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	return _shop_presentation.build_tower_shop_header_layout(content_scale, content_offset)


func _draw_shop_stacked_screen(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> Dictionary:
	return _shop_presentation._draw_shop_stacked_screen(canvas, model, render_context)


func _draw_shop_gold_float_visuals(
	canvas: CanvasItem,
	visuals: Array,
	content_scale: float
) -> Dictionary:
	return _shop_presentation._draw_shop_gold_float_visuals(canvas, visuals, content_scale)


func _draw_shop_item_tooltip(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	_shop_presentation._draw_shop_item_tooltip(canvas, model, render_context)


func _draw_scripted_event_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	_event_presentation._draw_scripted_event_presentation(
		canvas,
		model,
		presentation,
		render_context,
		_last_rpg_dialogue_draw_receipt
	)
	_last_rpg_dialogue_draw_receipt = _event_presentation.get_dialogue_draw_receipt()


func _draw_scripted_event_portrait(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float
) -> void:
	_event_presentation._draw_scripted_event_portrait(canvas, presentation, content_scale)


func _draw_scripted_event_options(
	canvas: CanvasItem,
	presentation: Dictionary,
	content_scale: float,
	model: Dictionary = {},
	render_context: Dictionary = {}
) -> void:
	_event_presentation._draw_scripted_event_options(
		canvas,
		presentation,
		content_scale,
		model,
		render_context
	)


func _draw_taiji_elder_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	_event_presentation._draw_taiji_elder_presentation(
		canvas,
		model,
		presentation,
		render_context,
		_last_rpg_dialogue_draw_receipt
	)
	_last_rpg_dialogue_draw_receipt = _event_presentation.get_dialogue_draw_receipt()


func _draw_taiji_elder_card_label(
	canvas: CanvasItem,
	card_rect_value: Variant,
	label: String,
	content_scale: float
) -> Dictionary:
	return _event_presentation._draw_taiji_elder_card_label(canvas, card_rect_value, label, content_scale)


func _draw_taiji_elder_figure(
	canvas: CanvasItem,
	content_scale: float,
	content_offset: Vector2
) -> void:
	_event_presentation._draw_taiji_elder_figure(canvas, content_scale, content_offset)


func _draw_taiji_elder_offer_card(
	canvas: CanvasItem,
	card: Dictionary,
	rect_value: Variant,
	render_context: Dictionary,
	mythic: bool,
	paper_variant: int,
	pointer_visual_state: Dictionary = {}
) -> void:
	_event_presentation._draw_taiji_elder_offer_card(
		canvas,
		card,
		rect_value,
		render_context,
		mythic,
		paper_variant,
		pointer_visual_state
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
	_event_presentation._draw_taiji_elder_decision_button(
		canvas,
		rect,
		action,
		selected,
		content_scale,
		render_context,
		pointer_visual_state,
		primary
	)


func _draw_taiji_elder_wrapped_text(
	canvas: CanvasItem,
	text_value: String,
	rect: Rect2,
	font_size: int,
	color: Color,
	max_lines: int
) -> void:
	_event_presentation._draw_taiji_elder_wrapped_text(canvas, text_value, rect, font_size, color, max_lines)


func _draw_guardian_spring_presentation(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_presentation(canvas, model, presentation, render_context)


func _draw_guardian_spring_title(
	canvas: CanvasItem,
	model: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_title(canvas, model)


func build_guardian_spring_balance_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	return _spring_renderer.build_guardian_spring_balance_layout(content_scale, content_offset)


func _draw_guardian_spring_balances(canvas: CanvasItem, model: Dictionary) -> void:
	_spring_renderer._draw_guardian_spring_balances(canvas, model)


func _draw_guardian_spring_statue(
	canvas: CanvasItem,
	statue: Texture2D,
	glow: Texture2D,
	presentation: Dictionary,
	ritual: bool
) -> void:
	_spring_renderer._draw_guardian_spring_statue(canvas, statue, glow, presentation, ritual)


func _draw_guardian_spring_statue_prompt(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_statue_prompt(canvas, model, presentation)


func _draw_guardian_spring_dialogue(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_dialogue(canvas, model, presentation)


func _draw_guardian_spring_menu_actions(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_menu_actions(canvas, model, render_context)


func _draw_guardian_spring_ritual(
	canvas: CanvasItem,
	presentation: Dictionary,
	render_context: Dictionary
) -> void:
	if str(presentation.get("phase", "")) == "prayer_result":
		SpringPrayerResultRenderer.draw(canvas, presentation, render_context)
		return
	_spring_renderer._draw_guardian_spring_ritual(canvas, presentation, render_context)


# 호스트는 배틀 씬 캔버스의 자식으로 붙는다. 타워 풀스크린 서피스는 캔버스
# 변환 없이 화면 좌표로 그려지므로, 이미 스케일된 statue_rect 중심을 자식
# 노드 좌표로 그대로 쓸 수 있다.
func _sync_guardian_spring_ritual_fx(
	canvas: CanvasItem,
	presentation: Dictionary,
	center: Vector2
) -> bool:
	return _spring_renderer._sync_guardian_spring_ritual_fx(canvas, presentation, center)


func _draw_guardian_spring_confirmation(
	canvas: CanvasItem,
	presentation: Dictionary,
	reduced_lod: bool = false
) -> void:
	_spring_renderer._draw_guardian_spring_confirmation(canvas, presentation, reduced_lod)


func _draw_guardian_spring_capsules(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary,
	capsule_texture: Texture2D,
	render_context: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_capsules(
		canvas,
		model,
		presentation,
		capsule_texture,
		render_context
	)


func _draw_guardian_spring_capsule_tooltip(
	canvas: CanvasItem,
	action: Dictionary,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_capsule_tooltip(canvas, action, model, render_context)


func build_guardian_spring_capsule_tooltip_model(
	action: Dictionary,
	model: Dictionary
) -> Dictionary:
	return _spring_renderer.build_guardian_spring_capsule_tooltip_model(action, model)


func _draw_guardian_spring_capsule_status(
	canvas: CanvasItem,
	model: Dictionary,
	presentation: Dictionary
) -> void:
	_spring_renderer._draw_guardian_spring_capsule_status(canvas, model, presentation)


func _draw_node_modal_page_controls(
	canvas: CanvasItem,
	model: Dictionary,
	_node_accent: Color,
	content_scale: float,
	reduced_lod: bool = false
) -> void:
	_common_node._draw_node_modal_page_controls(canvas, model, _node_accent, content_scale, reduced_lod)
func _draw_training_stage_layout(
	canvas: CanvasItem,
	model: Dictionary,
	content_scale: float,
	render_context: Dictionary = {}
) -> void:
	_training_presentation._draw_training_stage_layout(canvas, model, content_scale, render_context)


func _draw_training_timing_gauge(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	model: Dictionary
) -> void:
	_training_presentation._draw_training_timing_gauge(canvas, stage_rect, content_scale, model)


func _draw_training_timing_gauge_procedural_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	track_rect: Rect2,
	content_scale: float
) -> void:
	_training_presentation._draw_training_timing_gauge_procedural_frame(
		canvas,
		gauge_rect,
		track_rect,
		content_scale
	)


func _draw_training_timing_gauge_bitmap_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2
) -> void:
	_training_presentation._draw_training_timing_gauge_bitmap_frame(canvas, gauge_rect)


func _draw_training_timing_gauge_frame_patch(
	canvas: CanvasItem,
	destination_rect: Rect2,
	source_rect: Rect2
) -> void:
	_training_presentation._draw_training_timing_gauge_frame_patch(canvas, destination_rect, source_rect)


func _draw_training_timing_gauge_bitmap_pointer(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	marker_x: float,
	marker_modulate: Color
) -> void:
	_training_presentation._draw_training_timing_gauge_bitmap_pointer(
		canvas,
		gauge_rect,
		marker_x,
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
	_training_presentation._draw_training_timing_gauge_procedural_pointer(
		canvas,
		gauge_rect,
		track_rect,
		marker_x,
		marker_color,
		content_scale
	)


static func _training_timing_segment_rect(
	track_rect: Rect2,
	start_ratio: float,
	end_ratio: float
) -> Rect2:
	return TrainingPresentation._training_timing_segment_rect(track_rect, start_ratio, end_ratio)


static func _training_timing_eroded_rect(rect: Rect2, erosion_px: float) -> Rect2:
	return TrainingPresentation._training_timing_eroded_rect(rect, erosion_px)


func _draw_training_judgment_aura(
	canvas: CanvasItem,
	player_slot: Rect2,
	content_scale: float,
	judgment_kind: String,
	progress: float
) -> void:
	_training_presentation._draw_training_judgment_aura(
		canvas,
		player_slot,
		content_scale,
		judgment_kind,
		progress
	)


func _draw_training_judgment_message(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	message_text: String,
	judgment_kind: String,
	progress: float
) -> void:
	_training_presentation._draw_training_judgment_message(
		canvas,
		stage_rect,
		content_scale,
		message_text,
		judgment_kind,
		progress
	)


func _draw_training_card_ordinal(
	canvas: CanvasItem,
	card_rect: Rect2,
	ordinal: int,
	content_scale: float
) -> void:
	_training_presentation._draw_training_card_ordinal(canvas, card_rect, ordinal, content_scale)


func _draw_training_stats_panel(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	_training_presentation._draw_training_stats_panel(canvas, model, render_context)


static func resolve_training_stats_highlight(
	actions_value: Variant,
	interaction_visuals_value: Variant
) -> Dictionary:
	return TrainingPresentation.resolve_training_stats_highlight(actions_value, interaction_visuals_value)


func _draw_training_ui_art_texture(
	canvas: CanvasItem,
	role: String,
	rect: Rect2
) -> bool:
	return _training_presentation._draw_training_ui_art_texture(canvas, role, rect)


func _draw_training_slot_shadow(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> void:
	_training_presentation._draw_training_slot_shadow(canvas, slot_rect, stage_rect, content_scale)


func _draw_training_character(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	visual_model: Dictionary
) -> void:
	_training_presentation._draw_training_character(canvas, slot_rect, stage_rect, content_scale, visual_model)


func _draw_training_character_fallback(
	canvas: CanvasItem,
	destination: Rect2,
	character_type: String,
	weapon_kind: String,
	strike_active: bool
) -> void:
	_training_presentation._draw_training_character_fallback(
		canvas,
		destination,
		character_type,
		weapon_kind,
		strike_active
	)


func _draw_training_dummy(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	rotation_radians: float
) -> Vector2:
	return _training_presentation._draw_training_dummy(canvas, slot_rect, stage_rect, content_scale, rotation_radians)


static func resolve_training_dummy_floor_pivot(
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> Vector2:
	return TrainingPresentation.resolve_training_dummy_floor_pivot(slot_rect, stage_rect, content_scale)


static func training_dummy_bitmap_local_rect(content_scale: float) -> Rect2:
	return TrainingPresentation.training_dummy_bitmap_local_rect(content_scale)


func _draw_training_dummy_bitmap(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	_training_presentation._draw_training_dummy_bitmap(canvas, pivot, content_scale, rotation_radians)


func _draw_training_dummy_placeholder(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	_training_presentation._draw_training_dummy_placeholder(canvas, pivot, content_scale, rotation_radians)


func _draw_training_impact_effect(
	canvas: CanvasItem,
	dummy_pivot: Vector2,
	content_scale: float,
	progress: float,
	rotation_radians: float,
	impact_directions: Array,
	impact_point_offsets: Array
) -> void:
	_training_presentation._draw_training_impact_effect(
		canvas,
		dummy_pivot,
		content_scale,
		progress,
		rotation_radians,
		impact_directions,
		impact_point_offsets
	)


func _training_dummy_point(
	pivot: Vector2,
	local_point: Vector2,
	rotation_radians: float
) -> Vector2:
	return _training_presentation._training_dummy_point(pivot, local_point, rotation_radians)


func build_balance_row_layout(
	content_scale: float = 1.0,
	content_offset: Vector2 = Vector2.ZERO
) -> Dictionary:
	return _balance_renderer.build_balance_row_layout(content_scale, content_offset)


func _draw_balance_entry(
	canvas: CanvasItem,
	entry: Dictionary,
	label: String,
	content_scale: float = 1.0
) -> void:
	_balance_renderer._draw_balance_entry(canvas, entry, label, content_scale)


func _draw_gold_coin_icon(
	canvas: CanvasItem,
	center: Vector2,
	size: float,
	content_scale: float
) -> void:
	_balance_renderer._draw_gold_coin_icon(canvas, center, size, content_scale)


static func build_modal_action_row_visual_plan(
	rect: Rect2,
	visual_state: Dictionary,
	content_scale: float = 1.0
) -> Dictionary:
	return NodeVisualPolicy.build_modal_action_row_visual_plan(rect, visual_state, content_scale)


func _draw_campfire_action_row(
	canvas: CanvasItem,
	rect: Rect2,
	action: Dictionary,
	selected: bool,
	content_scale: float = 1.0,
	visual_state: Dictionary = {},
	reduced_lod: bool = false
) -> void:
	_campfire_presentation._draw_campfire_action_row(
		canvas,
		rect,
		action,
		selected,
		content_scale,
		visual_state,
		reduced_lod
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
	_node_buttons._draw_modal_action_row(
		canvas,
		rect,
		action,
		selected,
		content_scale,
		visual_state,
		reduced_lod
	)


func _node_modal_button_visual(model: Dictionary, index: int) -> Dictionary:
	return _node_buttons._node_modal_button_visual(model, index)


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
	_node_buttons._draw_node_modal_unified_button(
		canvas,
		rect,
		action,
		primary,
		content_scale,
		visual_state,
		reduced_lod,
		centered,
		surface
	)


static func _node_modal_text_size(font: Font, text: String, size: int) -> Vector2:
	return NodeButtons._node_modal_text_size(font, text, size)


static func _node_modal_fitted_font_size(
	font: Font, text: String, preferred: int, width: float, height: float
) -> int:
	return NodeButtons._node_modal_fitted_font_size(font, text, preferred, width, height)


func get_node_button_text_cache_status() -> Dictionary:
	return _node_buttons.get_node_button_text_cache_status()


func _draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	_route_presentation._draw_route_aim(canvas, flow, width, height)


func _draw_route_wind_effect(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> int:
	return _route_presentation._draw_route_wind_effect(canvas, flow, width, height)


func debug_draw_route_wind_effect(canvas: Object, flow: Object) -> int:
	return _route_presentation.debug_draw_route_wind_effect(canvas, flow)


func debug_draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	_route_presentation.debug_draw_route_aim(canvas, flow, width, height)


func _draw_route_pickups(canvas: Object, flow: Object) -> void:
	_route_presentation._draw_route_pickups(canvas, flow)


func debug_draw_route_pickups(canvas: Object, flow: Object) -> void:
	_route_presentation.debug_draw_route_pickups(canvas, flow)


func build_route_pickup_visual_spec(pickup: Dictionary) -> Dictionary:
	return _route_presentation.build_route_pickup_visual_spec(pickup)


func _draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	return _route_presentation._draw_route_pickup_feedback(canvas, flow)


func prewarm_route_collision_fx_host(owner: Object) -> Node:
	return _route_presentation.prewarm_route_collision_fx_host(owner)


func hide_route_collision_fx_host() -> void:
	_route_presentation.hide_route_collision_fx_host()


func get_route_collision_fx_host() -> Node:
	return _route_presentation.get_route_collision_fx_host()


func debug_draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	return _route_presentation.debug_draw_route_pickup_feedback(canvas, flow)


func _draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	return _route_presentation._draw_route_arrival_flash(canvas, flow)


func debug_draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	return _route_presentation.debug_draw_route_arrival_flash(canvas, flow)


func get_route_collision_fx_debug_snapshot() -> Dictionary:
	return _route_presentation.get_route_collision_fx_debug_snapshot()


func get_floor_reveal_presentation_prewarm_snapshot() -> Dictionary:
	return TowerAscentFloorRevealPresentation.build_prewarm_snapshot()


func get_route_collision_fx_prewarm_debug_snapshot() -> Dictionary:
	return _route_presentation.get_route_collision_fx_prewarm_debug_snapshot()


func _draw_route_wind_indicator(canvas: Object, flow: Object, width: float = 760.0) -> void:
	_route_presentation._draw_route_wind_indicator(canvas, flow, width)


func debug_draw_route_wind_indicator(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary
) -> void:
	_route_presentation.debug_draw_route_wind_indicator(canvas, origin, wind_model)


func debug_draw_route_wind_from_flow(canvas: Object, flow: Object) -> void:
	_route_presentation.debug_draw_route_wind_from_flow(canvas, flow)


func _draw_route_wind_indicator_model(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary,
	width: float = 760.0
) -> void:
	_route_presentation._draw_route_wind_indicator_model(canvas, origin, wind_model, width)


func debug_draw_route_wind_vane_atlas_frame(
	canvas: Object,
	origin: Vector2,
	frame_index: int
) -> bool:
	return _route_presentation.debug_draw_route_wind_vane_atlas_frame(canvas, origin, frame_index)


func resolve_route_wind_vane_frame_index(wind_model: Dictionary) -> int:
	return _route_presentation.resolve_route_wind_vane_frame_index(wind_model)


func _route_wind_panel_rect(origin: Vector2, width: float = 760.0) -> Rect2:
	return _route_presentation._route_wind_panel_rect(origin, width)


func _draw_route_wind_vane_atlas_frame(
	canvas: Object,
	panel: Rect2,
	frame_index: int
) -> bool:
	return _route_presentation._draw_route_wind_vane_atlas_frame(canvas, panel, frame_index)


func _draw_route_wind_indicator_procedural(
	canvas: Object,
	panel: Rect2,
	wind_model: Dictionary
) -> void:
	_route_presentation._draw_route_wind_indicator_procedural(canvas, panel, wind_model)


func _draw_route_aim_gauge(canvas: Object, flow: Object) -> void:
	_route_presentation._draw_route_aim_gauge(canvas, flow)


func debug_draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	_route_presentation.debug_draw_route_aim_gauge_with_textures(canvas, flow, fan_texture, arrow_texture)


func _draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	_route_presentation._draw_route_aim_gauge_with_textures(canvas, flow, fan_texture, arrow_texture)


func _draw_route_aim_gauge_procedural(
	canvas: Object,
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	angle: float
) -> void:
	_route_presentation._draw_route_aim_gauge_procedural(canvas, origin, radius, min_angle, max_angle, angle)


func _build_route_aim_fan(
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	segments: int
) -> PackedVector2Array:
	return _route_presentation._build_route_aim_fan(origin, radius, min_angle, max_angle, segments)


func _draw_map_transition(canvas: CanvasItem, flow: Object) -> void:
	_transition_presentation._draw_map_transition(canvas, flow)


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
	_transition_presentation._draw_ending_choice(canvas, flow)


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
	_transition_presentation._draw_gauntlet_transition(canvas, flow)


func _clip_line_to_rect(
	start: Vector2,
	finish: Vector2,
	rect: Rect2
) -> PackedVector2Array:
	return _map_route_geometry._clip_line_to_rect(start, finish, rect)


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO
