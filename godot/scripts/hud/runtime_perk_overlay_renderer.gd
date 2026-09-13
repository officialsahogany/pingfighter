extends RefCounted

const RuntimePerkTooltipCopy := preload("res://scripts/hud/runtime_perk_tooltip_copy.gd")

const Fb24Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Fb24RewardPanel := preload("res://scripts/ui/fb24_reward_panel_drawer.gd")
var _fb24_reward_panel := Fb24RewardPanel.new()

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const UnlockSwapChromeDrawer := preload("res://scripts/hud/unlock_swap_chrome_drawer.gd")
const UnlockSwapLayout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")
var _unlock_swap_chrome := UnlockSwapChromeDrawer.new()

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const CharacterInfoOverlayPerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const CharacterInfoOverlayTooltipPresenter := preload("res://scripts/hud/character_info_overlay_tooltip_presenter.gd")
# 하단 능력치 원장은 캐릭터 정보창과 "같은 값 / 같은 그림"이어야 하므로 행 조립기,
# 드로어, 색/스케일 상수를 전부 그쪽에서 그대로 끌어 쓴다. 여기서 상수를 다시
# 타이핑하면 두 화면이 조용히 갈라진다.
const CharacterInfoOverlayState := preload("res://scripts/hud/character_info_overlay_state.gd")
const CharacterInfoOverlayOwnerState := preload("res://scripts/hud/character_info_overlay_owner_state.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterInfoOverlayStatsPresenter := preload("res://scripts/hud/character_info_overlay_stats_presenter.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkEffectiveLevels := preload("res://scripts/characters/runtime_perk_effective_levels.gd")
const RuntimePerkEffectiveStatQuerySurface := preload(
	"res://scripts/characters/runtime_perk_effective_stat_query_surface.gd"
)
const RuntimePerkTrainingStatPreview := preload("res://scripts/characters/runtime_perk_training_stat_preview.gd")
const RuntimePerkOverflowDescriptions := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const RuntimePerkDescriptionEmphasis := preload("res://scripts/hud/runtime_perk_description_emphasis.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TutorialHintKeycapRenderer := preload("res://scripts/hud/tutorial_hint_keycap_renderer.gd")
const ActiveItemHudSlotIconRenderer := preload("res://scripts/hud/active_item_hud_slot_icon_renderer.gd")
const AngelBlessingRollOverlayHost := preload("res://scripts/hud/angel_blessing_roll_overlay_host.gd")
const MysticDiceOverlayRenderer := preload("res://scripts/hud/mystic_dice_overlay_renderer.gd")
const PerkFusionOverlayRenderer := preload("res://scripts/hud/perk_fusion_overlay_renderer.gd")
const PerkFusionColdBootCinematic := preload("res://scripts/hud/perk_fusion_cold_boot_cinematic.gd")
const HwangyeokUnifiedButtonDrawer := preload(
	"res://scripts/ui/hwangyeok_unified_button_drawer.gd"
)
const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerRewardPickUpgradeLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd"
)
const TowerRewardPickMugongSwapLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_mugong_swap_layout.gd"
)
const TowerRewardUpgradeSuccessFxHost := preload(
	"res://scripts/hud/tower_reward_upgrade_success_fx_host.gd"
)
const TowerShopNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)

const SHOP_LUCKY_POUCH_FALLBACK_GLYPH := "?"
const SHOP_LUCKY_POUCH_ICON_PATH := (
	"res://assets/sprites/items/lucky_pouch_icon_hq_v1.png"
)
const CARD_RADIUS := 8.0
const PANEL_RADIUS := 8.0
const CHOICE_MODAL_PARTICLE_DRAW_LIMIT := 10
const CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO := 0.68
const CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT := 6
const CHOICE_FLIGHT_SOURCE_RING_COUNT := 1
const CHOICE_FLIGHT_ARRIVAL_RING_COUNT := 1
# Starpoint absorption: small spiral-descent visual that plays after the perk
# modal fully closes. Mirrors the data layout written by
# runtime_perk_state.gd's `_start_starpoint_absorption_effect` /
# `_update_starpoint_absorption_effect`.
const STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS := 24
# 흡수되는 것은 방금 주운 무혼이므로 필드 드롭과 같은 팔레트를 공유한다.
# 여기서 색을 다시 타이핑하면 리브랜드가 이 표면만 조용히 놓친다.
const STARPOINT_ABSORPTION_GLOW_COLOR := CommonStarpointVisualHost.MUHON_GLOW_COLOR
const STARPOINT_ABSORPTION_CORE_COLOR := CommonStarpointVisualHost.MUHON_CORE_COLOR
const STARPOINT_ABSORPTION_BURST_COLOR := CommonStarpointVisualHost.MUHON_OUTLINE_COLOR
const TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO := 0.22
const TEMP_TOWER_REWARD_ABSORB_LIFT_PX := 30.0
const TOWER_START_NOTICE_OFFSET_Y := 24.0
const TOWER_START_COUNTDOWN_OFFSET_Y := 62.0
const FLIGHT_SOURCE_ARC_SEGMENTS := 10
const FLIGHT_CORE_ARC_SEGMENTS := 8
const FLIGHT_ARRIVAL_ARC_SEGMENTS := 10
const PERK_UNLOCK_SYMBOL_ARC_SEGMENTS := 20
const PERK_FALLBACK_SYMBOL_ARC_SEGMENTS := 24
const CARD_ICON_MEDALLION_WIDTH_RATIO := 0.51
const CARD_ICON_MEDALLION_HEIGHT_RATIO := 0.315
const CARD_ICON_DRAW_SCALE := 1.04
const CARD_ICON_MEDALLION_MIN_SIZE := 34.0
# 메달리온 바깥 그림자 링은 draw_circle(medallion_radius + 5)로 그려진다. 여백
# 계산은 반드시 이 링까지 포함해야 한다.
const CARD_MEDALLION_RADIUS_RATIO := 0.56
const CARD_MEDALLION_RIM_PAD := 5.0
# 이름판 상단 비율. _draw_card의 그리기와 메달리온 밴드 계산이 같은 값을 읽는다.
const CARD_NAMEPLATE_TOP_RATIO := 0.386
const CARD_NAMEPLATE_HEIGHT_RATIO := 0.092
# S3 reuses the two colors that previously painted the entire numeric-effect line
# and the friendly body line. Only their ownership changes: body stays dark ink,
# numeric/time/multiplier segments receive the existing warm-brown accent.
const CARD_DESCRIPTION_BODY_COLOR := Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
const CARD_DESCRIPTION_EMPHASIS_COLOR := Color(96.0 / 255.0, 55.0 / 255.0, 26.0 / 255.0)
# MC-D: 카드 호버 변형에서 능력치 행 묶음과 fine_print 사이 간격(px).
const CARD_HOVER_FINE_PRINT_GAP := 6.0
# 메달리온이 앉을 수 있는 세로 밴드 = [종이 상단 + 위 여백, 이름판 상단 - 아래 여백].
# 카드 높이 390 -> 316 축소(2026-08-06) 뒤 비율식 반지름(0.315 * h * 0.56 + 5)이
# 밴드보다 커져 바깥 링이 상단 황동 테두리를 파고들고(라이브 1.32배율에서 종이면
# 위로 약 1px) 하단은 이름판에 3px 물렸다. 이제 비율은 "희망 크기"일 뿐이고 실제
# 크기는 밴드가 정한다. 봉인:
# runtime_perk_traditional_choice_ui_smoke._verify_card_medallion_clearance
const CARD_MEDALLION_TOP_CLEARANCE_RATIO := 0.017
const CARD_MEDALLION_TOP_CLEARANCE_MIN := 4.0
const CARD_MEDALLION_TOP_CLEARANCE_MAX := 9.0
const CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO := 0.013
const CARD_MEDALLION_BOTTOM_CLEARANCE_MIN := 3.0
const CARD_MEDALLION_BOTTOM_CLEARANCE_MAX := 7.0
const CARD_SELECTION_TRANSITION_MSEC := 160.0
const CARD_SELECTION_LIFT := 5.0
const CARD_SELECTION_SCALE := 0.028
# "현재 무공" 슬롯의 성급 금박 명패. 폰트는 셀 폭에 비례하는데 명패 높이가 16px
# 리터럴로 고정돼 있어, 셀이 커지면 어두운 글자가 명패 아래 어두운 셀 위로 흘러
# "글자 하단이 잘렸다"로 읽혔다(2026-08-07). 높이는 실제 폰트 메트릭에서 뽑는다.
# 성장 경지가 없는(max_level == 1) 무공 중, 명패에 전용 등급 문구를 실어야 하는
# 계열. 프레젠터가 `_level_text`로 정본 문구를 내려 준다(합일 -> "합일"). 단일
# 습득형의 범용 태그(고유 / 비급 / 절세무공)는 여기 넣지 않는다 -- 그건 TAB
# 정보창의 넓은 셀 계약이고, 이 좁은 명패는 "무엇으로 얻은 칸인가"만 말한다.
const STATUS_BADGE_TAG_TREES := ["fusion"]
const STATUS_DEFAULT_HEADING := "◆ 현재 무공"
const STATUS_BADGE_FONT_RATIO := 0.19
const STATUS_BADGE_MIN_FONT := 9
const STATUS_BADGE_VERTICAL_PADDING := 3.0
const STATUS_BADGE_HORIZONTAL_PADDING := 4.0
const STATUS_BADGE_BOTTOM_MARGIN_RATIO := 0.045
const STATUS_BADGE_BOTTOM_MARGIN_MIN := 4.0
# `_draw_text_centered`가 쓰는 baseline 근사 계수. 박스 안에 글자를 가두는 계산은
# 이 계수를 그대로 되짚어야 draw와 어긋나지 않는다.
const TEXT_CENTER_BASELINE_RATIO := 0.35
const TRADITIONAL_ORNAMENT_ATLAS_PATH := "res://assets/ui/runtime_perk/runtime_perk_inkwash_ornament_atlas_imagegen_v1.png"
const TRADITIONAL_CARD_PAPER_TEXTURE_PATH := "res://assets/ui/runtime_perk/runtime_perk_hanji_card_surface_imagegen_v2.png"
const TOWER_REWARD_UPGRADE_CHROME_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_chrome_imagegen_v1.png"
)
const TOWER_REWARD_UPGRADE_CHROME_SIZE := Vector2i(1536, 1024)
const TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_chrome_imagegen_v1_manifest.json"
)
const TOWER_REWARD_CURRENT_OWNED_STAMP_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_current_owned_stamp_imagegen_v1.png"
)
const TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE := Vector2i(64, 64)
const PREWARM_ASSETS_STEP_TRADITIONAL_ORNAMENT := 0
const PREWARM_ASSETS_STEP_TRADITIONAL_PAPER := 1
const PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_CHROME := 2
const PREWARM_ASSETS_STEP_TOWER_REWARD_CURRENT_STAMP := 3
const PREWARM_ASSETS_STEP_UNLOCK_PANEL := 4
const PREWARM_ASSETS_STEP_MYTHIC_LIGHTBURST := 5
const PREWARM_ASSETS_STEP_MYTHIC_SMOKE := 6
const PREWARM_ASSETS_STEP_ANGEL_BLESSING := 7
const PREWARM_ASSETS_STEP_MYSTIC_DICE := 8
const PREWARM_ASSETS_STEP_FUSION_OVERLAY := 9
const PREWARM_ASSETS_STEP_UNIFIED_BUTTONS := 10
const PREWARM_ASSETS_STEP_FUSION_COLD_BOOT := 11
const PREWARM_ASSETS_STEP_TEXT_CACHE := 12
const PREWARM_ASSETS_STEP_DONE := 13
const TITLE_TEXT := "무공 수련!"
const UNLOCK_SHOWCASE_PANEL_TEXTURE_PATH := "res://assets/sprites/hud/runtime_perk_unlock_showcase_panel_imagegen_v1.png"
const UNLOCK_SHOWCASE_PANEL_ASPECT := 1939.0 / 811.0
const UNLOCK_SHOWCASE_PANEL_MIN_WIDTH := 520.0
const UNLOCK_SHOWCASE_PANEL_MAX_WIDTH := 690.0
const UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN := 84.0
const UNLOCK_SHOWCASE_TITLE_TEXT := "새 초식 습득!"
const UNLOCK_SHOWCASE_PROMPT_TEXT := "아무 키나 눌러 계속"
const TITLE_FONT_SIZE := 44
const TOWER_REWARD_BALANCE_FONT_SIZE := 52.0
const TOWER_REWARD_BALANCE_MIN_FONT_SIZE := 42
const TOWER_REWARD_BALANCE_ICON_FONT_RATIO := 0.92
const TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO := 0.42
const TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO := 1.32
const TOWER_REWARD_BALANCE_TITLE_OFFSET := 164.0
const TOWER_REWARD_BALANCE_RIGHT_MARGIN := 18.0
const TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO := 0.10
const TOWER_REWARD_ACQUISITION_FONT_RATIO := 0.65
const TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE := 14
const TOWER_REWARD_ACQUISITION_TOP_GAP := 2.0
const TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO := 1.28
const MYTHIC_REVEAL_LIGHTBURST_PATH := "res://assets/sprites/hud/mythic_reveal_lightburst_v1.png"
const MYTHIC_REVEAL_SMOKE_PATH := "res://assets/sprites/hud/mythic_reveal_smoke_v1.png"
const MYTHIC_REVEAL_DURATION := 1.5
const MYTHIC_GOLD_DEEP := Color(1.0, 178.0 / 255.0, 44.0 / 255.0)
const MYTHIC_GOLD_BRIGHT := Color(1.0, 224.0 / 255.0, 120.0 / 255.0)
const MYTHIC_GOLD_HIGHLIGHT := Color(1.0, 247.0 / 255.0, 214.0 / 255.0)
const MYTHIC_GOLD_AMBER := Color(1.0, 150.0 / 255.0, 30.0 / 255.0)
const MYTHIC_ORNAMENT_SPARKLE_COUNT := 7
const MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT := 5
const MYTHIC_ORNAMENT_CROWN_MIN_REF := 70.0
const TITLE_SHADOW_DRAW_COUNT := 1
const TEXT_FIT_CACHE_LIMIT := 160
const TEXT_SIZE_CACHE_LIMIT := 160
# 능력치 행 재조립 주기(ms). 모달이 열려 있는 동안 게임플레이는 멈춰 있어
# 수치가 바뀌지 않지만, 어떤 경로로든 값이 갱신되면 늦어도 이 주기 안에는
# 따라잡도록 안전망을 둔다.
const STATS_BAND_REBUILD_INTERVAL_MSEC := 500
const TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC := 800
const TRAINING_STAT_PREVIEW_VISIBLE_MSEC := 400
const TRAINING_STAT_PREVIEW_FADE_GAIN := 1.25
const TRAINING_STAT_PREVIEW_FADE_BIAS := 0.125
const TOWER_NODE_HOVER_ICON_SCALE := 1.08
const TOWER_NODE_HOVER_LIFT := 5.0
const TOWER_NODE_OTHER_DIM_ALPHA := 0.10
const TOWER_NODE_HOVER_DETAIL_ROW_LIMIT := 3
const TOWER_NODE_COMPACT_CARD_MAX_ASPECT := 0.70
const TOWER_NODE_COMPACT_CARD_BASE_WIDTH := 216.66667
const TOWER_NODE_COMPACT_CARD_BASE_HEIGHT := 106.0
const TOWER_NODE_DESCRIPTION_ROW_LIMIT := 3
const TOWER_NODE_BONUS_BADGE_ROW_LIMIT := 1
# CharacterInfoOverlayStatsPresenter.build_player_stat_rows is the canonical
# row order. Training hover may only target these exact indices; an unsupported
# key must resolve to -1 rather than lighting an unrelated row.
const TRAINING_STAT_ROW_INDEX_BY_KEY := {
	"move_speed_bonus_pct": 0,
	"paddle_size_bonus_pct": 1,
	"hit_gauge_bonus_pct": 2,
	"max_gauge_flat": 3,
	"dash_distance_bonus_pct": 4,
	"dash_recovery_reduction_pct": 5,
	"dash_recharge_reduction_pct": 6,
	"active_item_cooldown_reduction_pct": 7,
	"posture_correction_pct": 8,
	"active_item_slot_bonus": 9,
}

var _fallback_font: Font = null
var _tower_node_compact_font: FontVariation = null
var _tower_node_compact_font_base: Font = null
var _tower_node_compact_font_spacing := -1
var _draw_now_msec := 0
var _draw_time_override_msec := -1
var _title_text_size := Vector2.ZERO
var _title_text_line: TextLine = null
var _title_text_line_font_id := 0
var _title_text_line_font_size := 0
var _title_text_line_language := ""
var _title_text_line_source := ""
var _text_fit_cache: Dictionary = {}
var _text_size_cache: Dictionary = {}
var _text_cache_font_id := 0
var _back_glow_stylebox: StyleBoxFlat = null
# Per-card description wrap cache: rebuilt only when the choice set or card
# width changes (the modal redraws every frame for its animation).
var _card_desc_cache_signature := 0
var _card_desc_cache: Array = []
# MC-D: 마지막 draw 에서 실제로 호버 변형(능력치)을 그린 카드 인덱스. 씰 영수증용.
var _last_card_desc_hovered_index := -1
var _choice_visual_signature := 0
var _choice_visual_index := -1
var _choice_visual_previous_index := -1
var _choice_visual_transition_started_msec := 0
var _tower_reward_slot_session_id := -1
var _tower_reward_slot_keys: Array[String] = []
var _tower_reward_slot_highlight_keys: Array[String] = []
var _tower_reward_hover_preview_signature := 0
var _tower_reward_hover_preview_cache_valid := false
var _tower_reward_hover_preview_model: Dictionary = {}
var _tower_reward_hover_preview_build_count := 0
var _tower_reward_hover_grid_signature := 0
var _tower_reward_hover_grid_cache_valid := false
var _tower_reward_hover_grid_entries: Array = []
var _tower_reward_hover_grid_build_count := 0
var _tower_reward_hover_effective_levels: Object = RuntimePerkEffectiveLevels.new()
var _tower_reward_hover_effective_query_surface: Object = RuntimePerkEffectiveStatQuerySurface.new()
var _tower_reward_hover_landing_projection_count := 0
var _tower_reward_landing_draw_count := 0
var _tower_reward_material_draw_count := 0
var _tower_reward_upgrade_layout: Object = TowerRewardPickUpgradeLayout.new()
var _tower_reward_mugong_swap_layout: Object = TowerRewardPickMugongSwapLayout.new()
var _last_tower_reward_upgrade_lod_trace := ""
var _last_tower_reward_upgrade_lod_reason := ""
var _last_tower_reward_upgrade_draw_receipt: Dictionary = {}
var _last_tower_reward_absorption_draw_receipt: Dictionary = {}
var _last_tower_reward_status_badge_draw_receipt: Dictionary = {}
var _tower_reward_upgrade_success_fx_host: Node2D = TowerRewardUpgradeSuccessFxHost.new()
var _tower_reward_upgrade_success_host_attachment_pending := false
var _tower_active_item_icon_renderer: Object = ActiveItemHudSlotIconRenderer.new()
# prewarm_assets가 채우는 디스크리트 프리웜 캐시 — draw 핫패스는 조회만
# 한다(미스 시 절차 폴백, 핫패스 로드 금지 트랩).
var _unlock_showcase_panel_texture: Texture2D = null
var _mythic_reveal_lightburst_texture: Texture2D = null
var _mythic_reveal_smoke_texture: Texture2D = null
var _traditional_ornament_atlas_texture: Texture2D = null
var _traditional_card_paper_texture: Texture2D = null
var _tower_reward_upgrade_chrome_texture: Texture2D = null
var _tower_reward_current_owned_stamp_texture: Texture2D = null
var _shop_lucky_pouch_icon_texture: Texture2D = null
var _last_shop_lucky_pouch_draw_source := "not_drawn"
var _last_tower_reward_upgrade_chrome_source := "none"

# 하단 능력치 원장 캐시. 행 조립(build_player_stat_rows)은 레지스트리 모듈을
# 여러 개 훑는 비싼 작업이라 시그니처가 바뀔 때만 다시 만들고, 매 프레임에는
# 프레젠터의 표시 캐시 갱신 + 드로우만 돌린다.
var _stats_character_runtime: Object = PlayerCharacterRuntime.new()
var _training_stat_preview: Object = RuntimePerkTrainingStatPreview.new()
var _training_stat_preview_signature := 0
var _training_stat_preview_model: Dictionary = {}
var _tower_node_hover_layout_signature := 0
var _tower_node_hover_layout_model: Dictionary = {}
var _tower_node_hover_layout_build_count := 0
var _tower_node_feedback_dynamic_layer_draw_count := 0
var _stats_rows: Array = []
var _stats_rows_signature := 0
var _stats_rows_built_msec := 0
var _stats_row_cache: Array = []
var _stats_label_cache: Array[String] = []
var _reward_stats_title := ""
var _reward_stats_title_key: Array = []
var _reward_stats_title_build_count := 0
var _last_tower_reward_polish_receipt: Dictionary = {}
var _stats_value_cache: Array[String] = []
var _stats_color_cache: Array[Color] = []
var _stats_value_width_cache: Array[float] = []
var _stats_value_width_text_cache: Array[String] = []
var _stats_value_width_size_cache: Array[int] = []
var _stats_value_width_font_id_cache: Array[int] = []
# 드로어가 행 rect를 append하는 출력 버퍼. 기본 인자([])를 그대로 쓰면 GDScript가
# 기본값 배열 인스턴스를 재사용해 프레임마다 무한히 늘어난다 — 소유 버퍼를 넘기고
# 매 프레임 비운다.
var _stats_hover_row_rects: Array = []
var _stats_hover_data: Dictionary = {}
var _tower_training_stats_rows: Array = []
var _tower_training_stats_row_cache: Array = []
var _tower_training_stats_label_cache: Array[String] = []
var _tower_training_stats_value_cache: Array[String] = []
var _tower_training_stats_color_cache: Array[Color] = []
var _tower_training_stats_value_width_cache: Array[float] = []
var _tower_training_stats_value_width_text_cache: Array[String] = []
var _tower_training_stats_value_width_size_cache: Array[int] = []
var _tower_training_stats_value_width_font_id_cache: Array[int] = []
var _tower_training_stats_hover_row_rects: Array = []
var _tower_training_stats_hover_data: Dictionary = {}
var _tower_training_stats_prepare_count := 0
var _tower_training_stats_last_draw_receipt: Dictionary = {}


# 시스템 카드 모달 전용 렌더러(오버레이 소유 — draw 밖 prewarm_assets에서
# 함께 프리웜).
var _mystic_dice_overlay_renderer: Object = MysticDiceOverlayRenderer.new()
var _perk_fusion_overlay_renderer: Object = PerkFusionOverlayRenderer.new()
var _hwangyeok_unified_button_drawer: Object = HwangyeokUnifiedButtonDrawer.new()
var _prewarm_assets_step_index := 0
var _prewarm_assets_complete := false


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		_tower_reward_upgrade_success_fx_host.queue_free()
	_tower_reward_upgrade_success_fx_host = null


func prewarm_assets() -> void:
	Fb24Sockets.prewarm()
	_fb24_reward_panel.prewarm()
	_unlock_swap_chrome.prewarm_assets()
	prewarm_traditional_choice_assets()
	if _unlock_showcase_panel_texture == null:
		_unlock_showcase_panel_texture = ProjectResourceLoader.load_texture(
			UNLOCK_SHOWCASE_PANEL_TEXTURE_PATH,
			"Missing unlock showcase panel texture: %s",
			"Failed to load unlock showcase panel texture: %s"
		)
	if _mythic_reveal_lightburst_texture == null:
		_mythic_reveal_lightburst_texture = ProjectResourceLoader.load_texture(
			MYTHIC_REVEAL_LIGHTBURST_PATH,
			"Missing mythic reveal lightburst texture: %s",
			"Failed to load mythic reveal lightburst texture: %s"
		)
	if _mythic_reveal_smoke_texture == null:
		_mythic_reveal_smoke_texture = ProjectResourceLoader.load_texture(
			MYTHIC_REVEAL_SMOKE_PATH,
			"Missing mythic reveal smoke texture: %s",
			"Failed to load mythic reveal smoke texture: %s"
		)
	AngelBlessingRollOverlayHost.prewarm_assets()
	_mystic_dice_overlay_renderer.prewarm_assets()
	_perk_fusion_overlay_renderer.prewarm_assets()
	_hwangyeok_unified_button_drawer.prewarm_assets()
	PerkFusionColdBootCinematic.prewarm_assets()
	var font: Font = _get_font()
	if font == null:
		_prewarm_assets_complete = true
		return
	_prepare_text_caches()
	_get_title_text_line(font)
	_get_title_text_size(font)
	for sample in [
		{"text": TITLE_TEXT, "size": TITLE_FONT_SIZE},
		{"text": UNLOCK_SHOWCASE_TITLE_TEXT, "size": 24},
		{"text": UNLOCK_SHOWCASE_PROMPT_TEXT, "size": 14},
		{"text": "1성", "size": 18},
		{"text": "극성", "size": 18},
		{"text": "극성 +1", "size": 18},
		{"text": "Lv.1", "size": 18},
		{"text": "+1", "size": 11},
		{"text": "A", "size": 12},
		{"text": "G", "size": 20},
		{"text": "...", "size": 12},
	]:
		_get_text_size(font, str(sample.get("text", "")), int(sample.get("size", 14)))
	_get_fitted_text(font, TITLE_TEXT, 18, 12, 180.0)
	_prewarm_assets_complete = true


func prewarm_tower_training_ui_dependencies() -> Dictionary:
	# The flow renderer owns the C01 bundle; this renderer owns the live card
	# typography, complete legacy fallback, and reused UI-007 button textures.
	prewarm_traditional_choice_assets()
	_hwangyeok_unified_button_drawer.prewarm_assets()
	_prepare_text_caches()
	return {
		"traditional_fallback_ready": (
			_traditional_ornament_atlas_texture != null
			and _traditional_card_paper_texture != null
		),
		"ui007_prewarmed": true,
		"live_text_ready": _get_font() != null,
	}


func prewarm_assets_step() -> bool:
	if not Fb24Sockets.prewarm_step():
		return false
	if not _fb24_reward_panel.prewarm_step():
		return false
	if not _unlock_swap_chrome.prewarm_assets_step():
		return false
	if _prewarm_assets_complete:
		return true
	match _prewarm_assets_step_index:
		PREWARM_ASSETS_STEP_TRADITIONAL_ORNAMENT:
			var ornament_result := ProjectResourceLoader.prewarm_texture_threaded_step(TRADITIONAL_ORNAMENT_ATLAS_PATH)
			if not bool(ornament_result.get("done", false)):
				return false
			_traditional_ornament_atlas_texture = ornament_result.get("texture", null) as Texture2D
		PREWARM_ASSETS_STEP_TRADITIONAL_PAPER:
			var paper_result := ProjectResourceLoader.prewarm_texture_threaded_step(TRADITIONAL_CARD_PAPER_TEXTURE_PATH)
			if not bool(paper_result.get("done", false)):
				return false
			_traditional_card_paper_texture = paper_result.get("texture", null) as Texture2D
		PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_CHROME:
			if OS.get_environment("FEEDBACK13_V3_BITMAP_ROUTE_REVERSE") == "1":
				_tower_reward_upgrade_chrome_texture = null
			else:
				var upgrade_chrome_result := ProjectResourceLoader.prewarm_texture_threaded_step(
					TOWER_REWARD_UPGRADE_CHROME_PATH
				)
				if not bool(upgrade_chrome_result.get("done", false)):
					return false
				_tower_reward_upgrade_chrome_texture = upgrade_chrome_result.get(
					"texture",
					null
				) as Texture2D
		PREWARM_ASSETS_STEP_TOWER_REWARD_CURRENT_STAMP:
			var current_stamp_result := ProjectResourceLoader.prewarm_texture_threaded_step(
				TOWER_REWARD_CURRENT_OWNED_STAMP_PATH
			)
			if not bool(current_stamp_result.get("done", false)):
				return false
			_tower_reward_current_owned_stamp_texture = current_stamp_result.get(
				"texture",
				null
			) as Texture2D
		PREWARM_ASSETS_STEP_UNLOCK_PANEL:
			var panel_result := ProjectResourceLoader.prewarm_texture_threaded_step(UNLOCK_SHOWCASE_PANEL_TEXTURE_PATH)
			if not bool(panel_result.get("done", false)):
				return false
			_unlock_showcase_panel_texture = panel_result.get("texture", null) as Texture2D
		PREWARM_ASSETS_STEP_MYTHIC_LIGHTBURST:
			var lightburst_result := ProjectResourceLoader.prewarm_texture_threaded_step(MYTHIC_REVEAL_LIGHTBURST_PATH)
			if not bool(lightburst_result.get("done", false)):
				return false
			_mythic_reveal_lightburst_texture = lightburst_result.get("texture", null) as Texture2D
		PREWARM_ASSETS_STEP_MYTHIC_SMOKE:
			var smoke_result := ProjectResourceLoader.prewarm_texture_threaded_step(MYTHIC_REVEAL_SMOKE_PATH)
			if not bool(smoke_result.get("done", false)):
				return false
			_mythic_reveal_smoke_texture = smoke_result.get("texture", null) as Texture2D
		PREWARM_ASSETS_STEP_ANGEL_BLESSING:
			if not AngelBlessingRollOverlayHost.prewarm_assets_step():
				return false
		PREWARM_ASSETS_STEP_MYSTIC_DICE:
			_mystic_dice_overlay_renderer.prewarm_assets()
		PREWARM_ASSETS_STEP_FUSION_OVERLAY:
			if not _perk_fusion_overlay_renderer.prewarm_assets_step():
				return false
		PREWARM_ASSETS_STEP_UNIFIED_BUTTONS:
			if not _hwangyeok_unified_button_drawer.prewarm_assets_step():
				return false
		PREWARM_ASSETS_STEP_FUSION_COLD_BOOT:
			if not PerkFusionColdBootCinematic.prewarm_assets_step():
				return false
		PREWARM_ASSETS_STEP_TEXT_CACHE:
			var font: Font = _get_font()
			if font != null:
				_prepare_text_caches()
				_get_title_text_line(font)
				_get_title_text_size(font)
		_:
			_prewarm_assets_step_index = 0
			_prewarm_assets_complete = true
			return true
	_prewarm_assets_step_index += 1
	return false


func get_prewarm_assets_debug_label() -> String:
	if not _unlock_swap_chrome.is_prewarmed():
		return "unlock_swap_chrome"
	return str({
		PREWARM_ASSETS_STEP_TRADITIONAL_ORNAMENT: "traditional_ornament",
		PREWARM_ASSETS_STEP_TRADITIONAL_PAPER: "traditional_paper",
		PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_CHROME: "tower_reward_upgrade_chrome",
		PREWARM_ASSETS_STEP_TOWER_REWARD_CURRENT_STAMP: "tower_reward_current_stamp",
		PREWARM_ASSETS_STEP_UNLOCK_PANEL: "unlock_panel",
		PREWARM_ASSETS_STEP_MYTHIC_LIGHTBURST: "mythic_lightburst",
		PREWARM_ASSETS_STEP_MYTHIC_SMOKE: "mythic_smoke",
		PREWARM_ASSETS_STEP_ANGEL_BLESSING: "angel_blessing",
		PREWARM_ASSETS_STEP_MYSTIC_DICE: "mystic_dice",
		PREWARM_ASSETS_STEP_FUSION_OVERLAY: "fusion_overlay",
		PREWARM_ASSETS_STEP_UNIFIED_BUTTONS: "unified_buttons",
		PREWARM_ASSETS_STEP_FUSION_COLD_BOOT: "fusion_cold_boot",
		PREWARM_ASSETS_STEP_TEXT_CACHE: "text_cache",
	}.get(_prewarm_assets_step_index, "done"))


func prewarm_traditional_choice_assets() -> void:
	Fb24Sockets.prewarm()
	_fb24_reward_panel.prewarm()
	_hwangyeok_unified_button_drawer.prewarm_assets()
	if _traditional_ornament_atlas_texture == null:
		_traditional_ornament_atlas_texture = ProjectResourceLoader.load_texture(
			TRADITIONAL_ORNAMENT_ATLAS_PATH,
			"Missing traditional perk ornament atlas: %s",
			"Failed to load traditional perk ornament atlas: %s"
		)
	if _traditional_card_paper_texture == null:
		_traditional_card_paper_texture = ProjectResourceLoader.load_texture(
			TRADITIONAL_CARD_PAPER_TEXTURE_PATH,
			"Missing traditional perk card paper texture: %s",
			"Failed to load traditional perk card paper texture: %s"
		)
	if (
		_tower_reward_upgrade_chrome_texture == null
		and OS.get_environment("FEEDBACK13_V3_BITMAP_ROUTE_REVERSE") != "1"
	):
		_tower_reward_upgrade_chrome_texture = ProjectResourceLoader.load_imported_texture(
			TOWER_REWARD_UPGRADE_CHROME_PATH,
			"Missing approved Tower reward upgrade chrome: %s",
			"Failed to load approved Tower reward upgrade chrome: %s"
		)
	if _tower_reward_current_owned_stamp_texture == null:
		_tower_reward_current_owned_stamp_texture = ProjectResourceLoader.load_imported_texture(
			TOWER_REWARD_CURRENT_OWNED_STAMP_PATH,
			"Missing approved current-owned Tower reward stamp: %s",
			"Failed to load approved current-owned Tower reward stamp: %s"
		)
	if _traditional_ornament_atlas_texture != null:
		_traditional_ornament_atlas_texture.get_size()
	if _traditional_card_paper_texture != null:
		_traditional_card_paper_texture.get_size()
	if _tower_reward_upgrade_chrome_texture != null:
		_tower_reward_upgrade_chrome_texture.get_size()
	if _tower_reward_current_owned_stamp_texture != null:
		_tower_reward_current_owned_stamp_texture.get_size()


func get_tower_reward_upgrade_chrome_status() -> Dictionary:
	var ready := _is_tower_reward_upgrade_chrome_ready()
	return {
		"path": TOWER_REWARD_UPGRADE_CHROME_PATH,
		"manifest_path": TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH,
		"source_size": TOWER_REWARD_UPGRADE_CHROME_SIZE,
		"placement": "uniform_aspect_fit",
		"approved_draw_policy": "bitmap_chrome_plus_live_content_only",
		"approved_chrome_promoted": ready,
		"source": "approved_imagegen_v1" if ready else "procedural_resource_load_fallback",
		"last_draw_source": _last_tower_reward_upgrade_chrome_source,
	}


func _is_tower_reward_upgrade_chrome_ready() -> bool:
	return (
		_tower_reward_upgrade_chrome_texture != null
		and Vector2i(_tower_reward_upgrade_chrome_texture.get_size())
		== TOWER_REWARD_UPGRADE_CHROME_SIZE
	)


func _is_tower_reward_current_owned_stamp_ready() -> bool:
	return (
		_tower_reward_current_owned_stamp_texture != null
		and _get_tower_reward_current_owned_stamp_source_size()
		== TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE
	)


func _get_tower_reward_current_owned_stamp_source_size() -> Vector2i:
	if _tower_reward_current_owned_stamp_texture == null:
		return Vector2i.ZERO
	return Vector2i(_tower_reward_current_owned_stamp_texture.get_size())


func prewarm_tower_reward_upgrade_success_fx() -> void:
	_ensure_tower_reward_upgrade_success_fx_host()
	_tower_reward_upgrade_success_fx_host.call("prewarm_node_pipeline")


func reset_tower_reward_upgrade_success_fx() -> void:
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		_tower_reward_upgrade_success_fx_host.call("reset_host")


func get_tower_reward_upgrade_success_fx_status() -> Dictionary:
	if (
		_tower_reward_upgrade_success_fx_host == null
		or not is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		return {}
	var status_value: Variant = _tower_reward_upgrade_success_fx_host.call(
		"get_pipeline_status"
	)
	return status_value as Dictionary if status_value is Dictionary else {}


func has_visible_effects(
	runtime_state: Object,
	mythic_item_runtime: Object = null
) -> bool:
	if _runtime_state_has_visible_effects(runtime_state):
		return true
	if mythic_item_runtime != null and mythic_item_runtime.has_method("is_activation_effect_active"):
		if bool(mythic_item_runtime.is_activation_effect_active()):
			return true
	return false


func draw(
	canvas: CanvasItem,
	runtime_state: Object,
	catalog: Object,
	view_size: Vector2,
	icon_renderer: Object = null,
	mythic_item_runtime: Object = null,
	perf_logger: Object = null
) -> void:
	if canvas == null or runtime_state == null or not runtime_state.has_method("is_choice_active"):
		return
	_capture_draw_msec()
	_prepare_text_caches()
	if not bool(runtime_state.is_choice_active()):
		var inactive_start: int = _perf_begin(perf_logger)
		_draw_feedback(canvas, runtime_state, view_size)
		_perf_end(perf_logger, "hud.perk_overlay.feedback", inactive_start)
		inactive_start = _perf_begin(perf_logger)
		_draw_mythic_item_effect(canvas, mythic_item_runtime, view_size)
		_perf_end(perf_logger, "hud.perk_overlay.mythic_effect", inactive_start)
		# Starpoint absorption fires AFTER the modal closes, so the renderer must
		# read its state from the inactive branch as well. Snapshot is cheap when
		# the effect dict is empty (just one Dictionary.get + early return).
		inactive_start = _perf_begin(perf_logger)
		_draw_starpoint_absorption_effect(canvas, runtime_state)
		_perf_end(perf_logger, "hud.perk_overlay.starpoint_absorption", inactive_start)
		return

	var sample_start: int = _perf_begin(perf_logger)
	var snapshot: Dictionary = runtime_state.get_snapshot()
	_perf_end(perf_logger, "hud.perk_overlay.snapshot", sample_start)
	# 퍽 융합 모달(S1~S4): 표준 선택 카드 대신 전용 렌더러가 그린다 —
	# raw choice_active는 유지되므로 이 라우팅이 카드 드로우보다 먼저 오고,
	# 융합 모달 활성 중 일반 카드는 그리지 않는다.
	if runtime_state.has_method("is_perk_fusion_modal_active") and bool(runtime_state.is_perk_fusion_modal_active()):
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
		sample_start = _perf_begin(perf_logger)
		_perk_fusion_overlay_renderer.draw(
			canvas,
			runtime_state.get_perk_fusion_modal_snapshot(),
			catalog,
			view_size,
			icon_renderer,
			self,
			_hwangyeok_unified_button_drawer
		)
		_perf_end(perf_logger, "hud.perk_overlay.perk_fusion_modal", sample_start)
		return
	# 신비의 주사위 모달(D1~D3): 표준 선택 카드 대신 전용 렌더러가 그린다 —
	# raw choice_active는 유지되므로 이 라우팅이 카드 드로우보다 먼저 온다.
	if runtime_state.has_method("is_mystic_dice_modal_active") and bool(runtime_state.is_mystic_dice_modal_active()):
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
		sample_start = _perf_begin(perf_logger)
		_mystic_dice_overlay_renderer.draw(
			canvas,
			runtime_state.get_mystic_dice_modal_snapshot(),
			runtime_state.get_mystic_dice_snapshot(),
			view_size
		)
		_perf_end(perf_logger, "hud.perk_overlay.mystic_dice_modal", sample_start)
		return
	if runtime_state.has_method("is_unlock_showcase_active") and bool(runtime_state.is_unlock_showcase_active()):
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
		sample_start = _perf_begin(perf_logger)
		_draw_particles(canvas, snapshot)
		_perf_end(perf_logger, "hud.perk_overlay.unlock_showcase_particles", sample_start)
		sample_start = _perf_begin(perf_logger)
		_draw_unlock_showcase(canvas, snapshot, view_size, icon_renderer)
		_perf_end(perf_logger, "hud.perk_overlay.unlock_showcase", sample_start)
		return
	if runtime_state.has_method("has_pending_unlock_swap") and bool(runtime_state.has_pending_unlock_swap()):
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
		sample_start = _perf_begin(perf_logger)
		_draw_particles(canvas, snapshot)
		_perf_end(perf_logger, "hud.perk_overlay.swap_particles", sample_start)
		sample_start = _perf_begin(perf_logger)
		_draw_unlock_swap_dialog(canvas, runtime_state, snapshot, view_size, icon_renderer)
		_perf_end(perf_logger, "hud.perk_overlay.swap_dialog", sample_start)
		sample_start = _perf_begin(perf_logger)
		_draw_feedback(canvas, runtime_state, view_size)
		_perf_end(perf_logger, "hud.perk_overlay.feedback", sample_start)
		return
	var choices: Array = _get_array(snapshot.get("current_choices", []))
	if choices.is_empty():
		return

	var selected_index: int = int(snapshot.get("selected_index", 0))
	sample_start = _perf_begin(perf_logger)
	var layout: Dictionary = runtime_state.build_layout(view_size)
	_perf_end(perf_logger, "hud.perk_overlay.layout", sample_start)

	var animation_time: float = float(snapshot.get("animation_time", 0.0))
	var backdrop_alpha: float = clamp(animation_time / 0.18, 0.0, 1.0)
	RuntimePerkTraditionalChrome.draw_backdrop(canvas, view_size, backdrop_alpha, _traditional_ornament_atlas_texture)
	_draw_training_signage(canvas, view_size, backdrop_alpha)
	sample_start = _perf_begin(perf_logger)
	_draw_particles(canvas, snapshot)
	_perf_end(perf_logger, "hud.perk_overlay.particles", sample_start)
	sample_start = _perf_begin(perf_logger)
	var layout_scale: float = float(layout.get("layout_scale", 1.0))
	_draw_title(canvas, _get_vector2(layout.get("title_pos", Vector2.ZERO)), animation_time, layout_scale)
	_perf_end(perf_logger, "hud.perk_overlay.title", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_mythic_reveal_backdrop(canvas, runtime_state, choices, view_size, animation_time)
	_perf_end(perf_logger, "hud.perk_overlay.mythic_reveal", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_cards(canvas, runtime_state, choices, selected_index, view_size, animation_time, icon_renderer)
	_perf_end(perf_logger, "hud.perk_overlay.cards", sample_start)
	sample_start = _perf_begin(perf_logger)
	# 레거시 전투 내 모달은 마우스 호버가 selected_index 로 흡수되므로 포커스 카드가 능력치를 보인다.
	_draw_per_card_descriptions(canvas, runtime_state, choices, selected_index, layout, animation_time, selected_index)
	_perf_end(perf_logger, "hud.perk_overlay.description", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_status_panel(canvas, runtime_state, snapshot, catalog, _get_rect2(layout.get("panel_rect", Rect2())), icon_renderer, view_size)
	_perf_end(perf_logger, "hud.perk_overlay.status_panel", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_stats_band(
		canvas,
		runtime_state,
		snapshot,
		_get_rect2(layout.get("stats_rect", Rect2())),
		view_size,
		icon_renderer,
		null,
		choices,
		runtime_state.get_card_rects(view_size) if runtime_state.has_method("get_card_rects") else []
	)
	_perf_end(perf_logger, "hud.perk_overlay.stats_band", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_pending_hint(canvas, snapshot, _get_vector2(layout.get("hint_pos", Vector2.ZERO)), runtime_state, layout_scale)
	_perf_end(perf_logger, "hud.perk_overlay.pending_hint", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_feedback(canvas, runtime_state, view_size)
	_perf_end(perf_logger, "hud.perk_overlay.feedback", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_mythic_item_effect(canvas, mythic_item_runtime, view_size)
	_perf_end(perf_logger, "hud.perk_overlay.mythic_effect", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_choice_flight_effect(canvas, _get_dict(snapshot.get("choice_flight_effect", {})), icon_renderer)
	_perf_end(perf_logger, "hud.perk_overlay.choice_flight", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_starpoint_absorption_effect(canvas, runtime_state)
	_perf_end(perf_logger, "hud.perk_overlay.starpoint_absorption", sample_start)


func draw_tower_start_card(
	canvas: CanvasItem,
	view_model: Dictionary,
	runtime_state: Object,
	_catalog: Object,
	icon_renderer: Object,
	view_size: Vector2,
	_snapshot: Dictionary,
	mouse_pos: Vector2,
	perf_logger: Object = null
) -> void:
	if canvas == null:
		return
	var sample_start := _perf_begin(perf_logger)
	_capture_draw_msec()
	_prepare_text_caches()
	_perf_end(perf_logger, "draw.tower_start_card.prepare", sample_start)
	sample_start = _perf_begin(perf_logger)
	var animation_time := float(view_model.get("animation_time", 0.0))
	var alpha := clampf(
		animation_time / TowerAscentTuning.TEMP_START_CARD_INTRO_ANIM_SEC,
		0.0,
		1.0
	)
	var layout: Dictionary = _get_dict(view_model.get("layout", {}))
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	var selected_index := int(view_model.get("selected_index", 0))
	var layout_scale := float(layout.get("layout_scale", 1.0))
	canvas.draw_rect(
		Rect2(Vector2.ZERO, view_size),
		Color(0.0, 0.0, 0.0, TowerAscentTuning.TEMP_START_CARD_BACKDROP_ALPHA),
		true
	)
	_draw_particles(canvas, _snapshot)
	_draw_title(
		canvas,
		_get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0))),
		animation_time,
		minf(layout_scale, 1.0),
		str(view_model.get("title", ""))
	)
	_sync_choice_visual_selection(choices, selected_index)
	_perf_end(perf_logger, "draw.tower_start_card.chrome", sample_start)
	sample_start = _perf_begin(perf_logger)
	var absorb_elapsed := float(view_model.get("absorb_elapsed_sec", -1.0))
	var absorb_duration := maxf(
		0.001,
		float(view_model.get("absorb_duration_sec", 1.0))
	)
	var absorb_progress := clampf(absorb_elapsed / absorb_duration, 0.0, 1.0)
	var absorption: Dictionary = _get_dict(view_model.get("absorption_effect", {}))
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		var was_selected := bool(choice.get("start_card_selected", false))
		if was_selected and absorb_elapsed >= 0.0 and not absorption.is_empty():
			var animated_rect := _build_tower_reward_absorbing_rect(rect, absorption)
			_draw_tower_reward_absorption(canvas, rect, absorption)
			_draw_card(
				canvas,
				choice,
				animated_rect,
				false,
				1.0,
				icon_renderer,
				_choice_visual_blend(index),
				index
			)
			continue
		if was_selected and absorb_elapsed >= 0.0:
			var pulse := sin(absorb_progress * PI)
			canvas.draw_rect(
				rect.grow(4.0 + 8.0 * pulse),
				Color(0.96, 0.76, 0.32, (0.30 + 0.28 * pulse) * alpha),
				false,
				2.0 + pulse
			)
		_draw_card(
			canvas,
			choice,
			rect,
			selected,
			animation_time,
			icon_renderer,
			_choice_visual_blend(index),
			index
		)
		if not bool(choice.get("enabled", true)) and not was_selected:
			canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, 0.46 * alpha), true)
	_perf_end(perf_logger, "draw.tower_start_card.cards", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_per_card_descriptions(
		canvas,
		runtime_state,
		choices,
		selected_index,
		layout,
		animation_time,
		_hovered_card_index(view_model, mouse_pos)
	)
	_perf_end(perf_logger, "draw.tower_start_card.descriptions", sample_start)
	sample_start = _perf_begin(perf_logger)
	var hint_pos := _get_vector2(
		layout.get("hint_pos", Vector2(view_size.x * 0.5, view_size.y - 34.0))
	)
	_draw_text_centered(
		canvas,
		str(view_model.get("status_text", "")),
		hint_pos,
		clampi(int(round(16.0 * layout_scale)), 13, 21),
		Color(0.91, 0.86, 0.72, alpha)
	)
	var notice_text := str(view_model.get("random_autoselect_notice_text", ""))
	if not notice_text.is_empty():
		_draw_text_centered(
			canvas,
			notice_text,
			hint_pos + Vector2(0.0, TOWER_START_NOTICE_OFFSET_Y * layout_scale),
			clampi(int(round(14.0 * layout_scale)), 12, 18),
			Color(0.82, 0.80, 0.72, alpha)
		)
	var countdown_seconds := int(view_model.get("countdown_seconds", 0))
	if countdown_seconds > 0:
		_draw_text_centered(
			canvas,
			str(countdown_seconds),
			hint_pos + Vector2(0.0, TOWER_START_COUNTDOWN_OFFSET_Y * layout_scale),
			clampi(int(round(34.0 * layout_scale)), 26, 42),
			Color(0.96, 0.76, 0.32, alpha)
		)
	_perf_end(perf_logger, "draw.tower_start_card.footer", sample_start)
	sample_start = _perf_begin(perf_logger)
	# MC-D: 무공 카드는 카드 안에서 설명↔능력치 전환(위 descriptions). 떠 있는 패널은 초식 카드만.
	_draw_hovered_tower_chosik_tooltip(canvas, view_model, view_size, mouse_pos)
	_perf_end(perf_logger, "draw.tower_start_card.tooltip", sample_start)


func build_tower_node_card_text_layout(
	action: Dictionary,
	rect: Rect2,
	visual_state: Dictionary = {}
) -> Dictionary:
	_prepare_text_caches()
	var choice := _tower_node_card_choice(action)
	var description := str(choice.get("description", "")).strip_edges()
	if description.is_empty():
		description = str(choice.get("detail", "")).strip_edges()
	# The card rect is already in screen space. An absolute pixel-height gate
	# would flip back to the legacy layout at a large Vulkan viewport, so the
	# compact service-card profile is identified by its scale-invariant aspect.
	var compact_card := (
		rect.size.y / maxf(1.0, rect.size.x)
		<= TOWER_NODE_COMPACT_CARD_MAX_ASPECT
	)
	var compact_scale := (
		maxf(0.01, minf(
			rect.size.x / TOWER_NODE_COMPACT_CARD_BASE_WIDTH,
			rect.size.y / TOWER_NODE_COMPACT_CARD_BASE_HEIGHT
		))
		if compact_card
		else 1.0
	)
	var font_size := (
		clampi(int(round(12.0 * compact_scale)), 11, 18)
		if compact_card
		else clampi(int(round(rect.size.x * 0.056)), 11, 13)
	)
	var training_c01_chrome := bool(visual_state.get("training_c01_chrome", false))
	var text_width := (
		maxf(24.0, rect.size.x * 0.63)
		if training_c01_chrome
		else maxf(24.0, rect.size.x - (22.0 if compact_card else 28.0))
	)
	var text_font := (
		_get_tower_node_compact_font(compact_scale)
		if compact_card
		else _get_font()
	)
	var description_wrap := _wrap_text_px_with_budget(
		description,
		font_size,
		text_width,
		TOWER_NODE_DESCRIPTION_ROW_LIMIT,
		text_font
	)
	var description_rows: Array = description_wrap.get("lines", [])
	var unreserved_description_row_count := description_rows.size()
	var unavailable_reason_row_reserved := (
		compact_card
		and not bool(action.get("enabled", true))
		and not str(action.get("unavailable_reason", "")).strip_edges().is_empty()
		and not description_rows.is_empty()
	)
	var unavailable_reason_row_omitted_count := 0
	if unavailable_reason_row_reserved:
		# GRT-021: the unavailable receipt owns the lower compact text lane. Yield
		# one complete description row; vertically clipping the last row can turn
		# its remaining glyphs into a different promise. At the 760px logical size
		# the same sentence may wrap to one extra row, so keep yielding whole rows
		# until the last retained baseline clears the fixed receipt lane.
		while not description_rows.is_empty():
			description_rows.resize(description_rows.size() - 1)
			unavailable_reason_row_omitted_count += 1
			if description_rows.is_empty():
				break
			var last_description_baseline := (
				rect.position.y
				+ 64.0 * compact_scale
				+ float(description_rows.size() - 1) * 12.0 * compact_scale
			)
			var unavailable_reason_center_y := rect.end.y - 31.0 * compact_scale
			if (
				absf(last_description_baseline - unavailable_reason_center_y)
				>= float(font_size)
			):
				break
	var description_row_budget := description_rows.size()
	var strict_text_budget := bool(choice.get("tower_node_strict_text_budget", false))
	var description_hidden_by_budget := (
		strict_text_budget
		and (
			int(description_wrap.get("discarded_line_count", 0)) > 0
			or unavailable_reason_row_reserved
		)
	)
	if description_hidden_by_budget:
		# GRT-021: Spring/Rest presentation sentences are semantic contracts.
		# When the entire sentence cannot fit, omit it instead of drawing a clipped
		# fragment that can be read as a different outcome.
		description_rows = []
	var bonus_badge_text := str(choice.get("bonus_badge_text", "")).strip_edges()
	var bonus_badge_font_size := clampi(int(round(10.0 * compact_scale)), 9, 18)
	var bonus_badge_rows: Array[String] = []
	var bonus_badge_hidden_by_budget := false
	if compact_card and not bonus_badge_text.is_empty():
		while (
			bonus_badge_font_size > 9
			and text_font != null
			and _get_text_size(
				text_font,
				bonus_badge_text,
				bonus_badge_font_size
			).x > text_width
		):
			bonus_badge_font_size -= 1
		var badge_fits_one_row := (
			text_font != null
			and _get_text_size(text_font, bonus_badge_text, bonus_badge_font_size).x <= text_width
		)
		if badge_fits_one_row and TOWER_NODE_BONUS_BADGE_ROW_LIMIT >= 1:
			bonus_badge_rows.append(bonus_badge_text)
		else:
			# GRT-021: the bonus promise is semantic. If the complete Korean copy
			# cannot consume one additional row, omit the entire badge instead of
			# showing an ellipsis that can be mistaken for a different rule.
			bonus_badge_hidden_by_budget = true
	return {
		"choice": choice,
		"compact_card": compact_card,
		"compact_scale": compact_scale,
		"training_c01_chrome": training_c01_chrome,
		"text_width": text_width,
		"text_font": text_font,
		"description_font_size": font_size,
		"description_rows": description_rows,
		"unreserved_description_row_count": unreserved_description_row_count,
		"description_row_budget": description_row_budget,
		"unavailable_reason_row_reserved": unavailable_reason_row_reserved,
		"unavailable_reason_row_omitted_count": unavailable_reason_row_omitted_count,
		# GRT-021: this is the count of rows actually appended by the same
		# width-aware builder consumed by draw_tower_node_card below.
		"appended_description_row_count": description_rows.size(),
		"source_description_row_count": int(description_wrap.get("source_line_count", 0)),
		"description_hidden_by_budget": description_hidden_by_budget,
		"bonus_badge_text": bonus_badge_text,
		"bonus_badge_font_size": bonus_badge_font_size,
		"bonus_badge_rows": bonus_badge_rows,
		"bonus_badge_visible": bonus_badge_rows.size() == 1,
		"bonus_badge_hidden_by_budget": bonus_badge_hidden_by_budget,
		"appended_bonus_badge_row_count": bonus_badge_rows.size(),
		"appended_text_row_count": description_rows.size() + bonus_badge_rows.size(),
	}


func build_tower_node_hover_detail_layout(
	action: Dictionary,
	rect: Rect2
) -> Dictionary:
	_prepare_text_caches()
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	var presentation_value: Variant = payload.get("presentation", {})
	var presentation: Dictionary = (
		(presentation_value as Dictionary).duplicate(true)
		if presentation_value is Dictionary
		else {}
	)
	var choice := _tower_node_card_choice(action)
	if bool(choice.get("hide_hover_detail", false)):
		return {
			"rows": [],
			"font_size": 10,
			"appended_hover_row_count": 0,
			"source_hover_semantic_row_count": 0,
			"hidden_by_budget": false,
			"hidden_by_spoiler_gate": true,
		}
	var layout_signature := hash([
		action,
		rect.size,
		LanguageSettings.get_language(),
		_text_cache_font_id,
	])
	if (
		layout_signature == _tower_node_hover_layout_signature
		and not _tower_node_hover_layout_model.is_empty()
	):
		return _tower_node_hover_layout_model.duplicate(true)
	_tower_node_hover_layout_signature = layout_signature
	_tower_node_hover_layout_build_count += 1
	var current_text := str(presentation.get("current", "")).strip_edges()
	var result_text := str(presentation.get("result", "")).strip_edges()
	var target_text := str(presentation.get(
		"target",
		choice.get("name", action.get("label", ""))
	)).strip_edges()
	var cost_text := str(action.get("cost_text", "")).strip_edges()
	var reason_text := str(action.get("unavailable_reason", "")).strip_edges()
	var accumulated_text := str(
		choice.get("training_accumulated_tooltip", "")
	).strip_edges()
	var source_rows: Array[String] = []
	if not accumulated_text.is_empty():
		# Feedback20 DA-2: the card already owns its name and cost. Give the
		# training-only hover budget to the requested count/accumulated row so long
		# Spanish and Russian copies cannot be truncated behind duplicate card text.
		source_rows.append(accumulated_text)
	else:
		if not current_text.is_empty() or not result_text.is_empty():
			source_rows.append(TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_HOVER_CURRENT_RESULT,
				{"current": current_text, "result": result_text}
			))
		if not target_text.is_empty() and not cost_text.is_empty():
			source_rows.append(TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_HOVER_TARGET_COST,
				{"target": target_text, "cost": cost_text}
			))
		elif not target_text.is_empty():
			source_rows.append(target_text)
		elif not cost_text.is_empty():
			source_rows.append(cost_text)
	if not reason_text.is_empty():
		source_rows.append(TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_HOVER_REJECTION,
			{"reason": reason_text}
		))
	var font_size := clampi(int(round(rect.size.x * 0.050)), 10, 12)
	var rows: Array[String] = []
	var strict_text_budget := bool(presentation.get("strict_text_budget", false))
	var hidden_by_budget := false
	if strict_text_budget:
		var font := _get_font()
		if font != null:
			var complete_rows: Array[String] = []
			for source_row in source_rows:
				for wrapped_row in _wrap_text_px_all(
					font,
					source_row,
					font_size,
					maxf(24.0, rect.size.x - 24.0)
				):
					complete_rows.append(str(wrapped_row))
			if complete_rows.size() <= TOWER_NODE_HOVER_DETAIL_ROW_LIMIT:
				rows = complete_rows
			else:
				hidden_by_budget = true
	else:
		for source_row in source_rows:
			var remaining := TOWER_NODE_HOVER_DETAIL_ROW_LIMIT - rows.size()
			if remaining <= 0:
				break
			var wrapped := _wrap_text_px(
				source_row,
				font_size,
				maxf(24.0, rect.size.x - 24.0),
				remaining
			)
			for wrapped_row in wrapped:
				rows.append(str(wrapped_row))
	_tower_node_hover_layout_model = {
		"rows": rows,
		"font_size": font_size,
		# GRT-021: this is the actual append count after all semantic rows have
		# competed for the shared three-row budget.
		"appended_hover_row_count": rows.size(),
		"source_hover_semantic_row_count": source_rows.size(),
		"hidden_by_budget": hidden_by_budget,
	}
	return _tower_node_hover_layout_model.duplicate(true)


static func tower_node_compact_hover_owns_description_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	# GRT-021 whole-row yield: the compact training card has no reserved bottom
	# hover lane, so while any hover detail row is visible it owns the
	# description grid whole-row instead of overprinting the idle rows.
	return compact_card and hover_detail_row_count > 0


static func tower_node_compact_hover_consumes_badge_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	# A full three-row hover detail spills into the compact footer lane, so a
	# fixed-exception badge yields as a whole for that frame rather than overprinting.
	return compact_card and hover_detail_row_count >= TOWER_NODE_HOVER_DETAIL_ROW_LIMIT


static func tower_node_hover_detail_alpha(
	compact_card: bool,
	hover_blend: float
) -> float:
	# 코덱스 리뷰(8/23): compact 카드는 설명 행이 통째로 양보하므로 상세가
	# 블렌드로 떠오르면 진입 120ms·이탈 90ms 동안 레인이 비어 보인다.
	# 콘텐츠 교체는 원자적으로 — 호버가 살아 있는 동안 상세는 완전 불투명,
	# 하강 페이드는 양보 없는 레거시 프로파일만 유지한다.
	if compact_card:
		return 1.0 if hover_blend > 0.0 else 0.0
	return clampf(hover_blend, 0.0, 1.0)


static func tower_node_hover_detail_row_baseline(
	rect: Rect2,
	compact_card: bool,
	compact_scale: float,
	detail_index: int
) -> float:
	# Compact cards route the hover detail through the scaled description grid;
	# only the tall legacy profile keeps the reserved bottom-anchored 58px lane.
	if compact_card:
		return (
			rect.position.y
			+ 64.0 * compact_scale
			+ float(detail_index) * 12.0 * compact_scale
		)
	return rect.end.y - 58.0 + float(detail_index) * 17.0


static func should_draw_tower_node_bonus_badge(
	text_layout: Dictionary,
	visual_state: Dictionary
) -> bool:
	return (
		bool(text_layout.get("compact_card", false))
		and (text_layout.get("bonus_badge_rows", []) as Array).size() == 1
		and float(visual_state.get("success_progress", -1.0)) < 0.0
		and float(visual_state.get("rejection_progress", -1.0)) < 0.0
	)


func draw_tower_shop_item_cell(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	selected: bool,
	hovered: bool,
	enabled: bool,
	icon_renderer: Object = null,
	active_item_hud_visuals: Object = null
) -> void:
	draw_tower_shop_product_card(
		canvas,
		{"payload": {"choice": choice}, "cost_gold": int(choice.get("price", 0))},
		rect,
		selected,
		hovered,
		enabled,
		icon_renderer,
		active_item_hud_visuals
	)


static func build_tower_shop_product_card_layout(
	action: Dictionary,
	rect: Rect2
) -> Dictionary:
	var payload_value: Variant = action.get("payload", {})
	var payload: Dictionary = payload_value as Dictionary if payload_value is Dictionary else {}
	var choice_value: Variant = payload.get("choice", {})
	var choice: Dictionary = choice_value as Dictionary if choice_value is Dictionary else {}
	var inner_rect := rect.grow(-7.0)
	var icon_rect := Rect2(
		Vector2(inner_rect.position.x, inner_rect.position.y + 10.0),
		Vector2(inner_rect.size.x, minf(112.0, rect.size.y * 0.42))
	)
	var name_rect := Rect2(
		Vector2(inner_rect.position.x, icon_rect.end.y + 7.0),
		Vector2(inner_rect.size.x, 34.0)
	)
	var footer_rect := Rect2(
		Vector2(inner_rect.position.x, rect.end.y - 39.0),
		Vector2(inner_rect.size.x, 30.0)
	)
	var description_rect := Rect2(
		Vector2(inner_rect.position.x, name_rect.end.y + 5.0),
		Vector2(inner_rect.size.x, maxf(0.0, footer_rect.position.y - name_rect.end.y - 10.0))
	)
	var description := LanguageSettings.translate_text(str(choice.get("description", ""))).strip_edges()
	var description_font_size := 11
	var description_visible := not description.is_empty() and description_rect.size.y >= 16.0
	var font := ThemeDB.fallback_font
	while description_visible and description_font_size > 9:
		if font.get_string_size(
			description,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			description_font_size
		).x <= description_rect.size.x:
			break
		description_font_size -= 1
	if description_visible:
		description_visible = font.get_string_size(
			description,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			description_font_size
		).x <= description_rect.size.x
	var price := maxi(0, int(action.get("cost_gold", choice.get("price", 0))))
	var price_text := str(action.get("price_text", "")).strip_edges()
	if price_text.is_empty():
		price_text = str(price)
	return {
		"choice": choice,
		"inner_rect": inner_rect,
		"icon_rect": icon_rect,
		"name_rect": name_rect,
		"description_rect": description_rect,
		"description": description,
		"description_font_size": description_font_size,
		"description_visible": description_visible,
		"footer_rect": footer_rect,
		"price": price,
		"price_text": price_text,
	}


func draw_tower_shop_product_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	hovered: bool,
	enabled: bool,
	icon_renderer: Object = null,
	active_item_hud_visuals: Object = null
) -> Dictionary:
	if canvas == null or not rect.has_area():
		return {"draw_ops": 0, "description_drawn": false}
	var layout := build_tower_shop_product_card_layout(action, rect)
	var choice: Dictionary = layout.get("choice", {})
	var rarity := str(choice.get("rarity", "common"))
	var premium := rarity in ["legendary", "mythic"] or bool(choice.get("is_unique", false))
	var fill := Color(0.075, 0.052, 0.038, 0.97)
	var border := Color(0.53, 0.39, 0.19, 0.90)
	if premium:
		fill = Color(0.13, 0.065, 0.025, 0.98)
		border = Color(0.94, 0.64, 0.20, 0.98)
	if hovered:
		fill = fill.lightened(0.13)
		border = Color(1.0, 0.84, 0.40, 1.0)
	var draw_ops := 0
	canvas.draw_rect(rect, fill, true)
	canvas.draw_rect(rect, border, false, 2.0 if hovered or selected else 1.0)
	draw_ops += 2
	if premium:
		canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 5.0)), Color(0.96, 0.56, 0.14, 0.84), true)
		draw_ops += 1
	if selected:
		canvas.draw_rect(Rect2(rect.position, Vector2(4.0, rect.size.y)), Color(1.0, 0.77, 0.25, 0.96), true)
		draw_ops += 1
	var icon_rect: Rect2 = layout.get("icon_rect", Rect2())
	_draw_tower_node_card_icon(canvas, choice, icon_rect, icon_renderer, active_item_hud_visuals)
	draw_ops += 1
	var name_rect: Rect2 = layout.get("name_rect", Rect2())
	_draw_text_centered_fitted(
		canvas,
		str(choice.get("name", action.get("label", ""))),
		name_rect.get_center() + Vector2(0.0, 1.0),
		13,
		Color(0.96, 0.89, 0.72, 1.0),
		name_rect.size.x,
		10
	)
	draw_ops += 1
	var description_drawn := bool(layout.get("description_visible", false))
	if description_drawn:
		var description_rect: Rect2 = layout.get("description_rect", Rect2())
		_draw_text_centered_fitted(
			canvas,
			str(layout.get("description", "")),
			description_rect.get_center(),
			int(layout.get("description_font_size", 9)),
			Color(0.73, 0.68, 0.59, 0.94),
			description_rect.size.x,
			int(layout.get("description_font_size", 9))
		)
		draw_ops += 1
	var footer_rect: Rect2 = layout.get("footer_rect", Rect2())
	canvas.draw_line(
		Vector2(footer_rect.position.x, footer_rect.position.y),
		Vector2(footer_rect.end.x, footer_rect.position.y),
		Color(0.65, 0.48, 0.24, 0.72),
		1.0
	)
	var coin_center := Vector2(footer_rect.position.x + 12.0, footer_rect.get_center().y + 1.0)
	canvas.draw_circle(coin_center, 7.0, Color(0.74, 0.48, 0.08, 1.0))
	canvas.draw_circle(coin_center, 4.8, Color(1.0, 0.78, 0.18, 1.0))
	draw_ops += 3
	_draw_text_right(
		canvas,
		str(layout.get("price_text", int(layout.get("price", 0)))),
		Vector2(footer_rect.end.x - 1.0, footer_rect.get_center().y + 5.0),
		13,
		Color(1.0, 0.83, 0.34, 1.0)
	)
	draw_ops += 1
	if not enabled:
		canvas.draw_rect(rect.grow(-1.0), Color(0.04, 0.03, 0.025, 0.62), true)
		canvas.draw_line(
			rect.position + Vector2(7.0, 7.0),
			rect.end - Vector2(7.0, 7.0),
			Color(0.72, 0.24, 0.20, 0.90),
			2.0
		)
		draw_ops += 2
	return {"draw_ops": draw_ops, "description_drawn": description_drawn}


func draw_tower_shop_owned_slot(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	hovered: bool,
	icon_renderer: Object = null,
	active_item_hud_visuals: Object = null
) -> Dictionary:
	if canvas == null or not rect.has_area():
		return {"draw_ops": 0, "filled": false}
	var filled := not choice.is_empty() and not bool(choice.get("empty_slot", false))
	var sale_selected := bool(choice.get("sale_selected", false))
	var fill := Color(0.055, 0.042, 0.034, 0.88) if not filled else Color(0.10, 0.068, 0.042, 0.96)
	var border := Color(0.37, 0.29, 0.20, 0.82)
	if sale_selected:
		fill = Color(0.18, 0.095, 0.035, 0.98)
		border = Color(1.0, 0.76, 0.22, 1.0)
	elif hovered:
		border = Color(0.91, 0.68, 0.30, 1.0)
	canvas.draw_rect(rect, fill, true)
	canvas.draw_rect(rect, border, false, 2.0 if hovered or sale_selected else 1.0)
	var draw_ops := 2
	if filled:
		_draw_tower_node_card_icon(
			canvas,
			choice,
			rect.grow(-6.0),
			icon_renderer,
			active_item_hud_visuals
		)
		draw_ops += 1
	else:
		canvas.draw_string(
			ThemeDB.fallback_font,
			rect.get_center() + Vector2(-5.0, 5.0),
			"·",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			16,
			Color(0.52, 0.43, 0.33, 0.66)
		)
		draw_ops += 1
	return {"draw_ops": draw_ops, "filled": filled}


func prewarm_tower_shop_cells(
	actions: Array,
	owned_items: Array,
	layout: Dictionary,
	active_item_hud_visuals: Object = null
) -> Dictionary:
	var player_rects: Array[Rect2] = []
	var stock_rects: Array[Rect2] = []
	var exact_player_rects: Array = layout.get("shop_owned_slot_rects", [])
	var exact_stock_rects: Array = layout.get("shop_stock_card_rects", [])
	var player_visible_count := mini(owned_items.size(), exact_player_rects.size())
	for visible_index in range(player_visible_count):
		if not (exact_player_rects[visible_index] is Rect2):
			continue
		player_rects.append(exact_player_rects[visible_index] as Rect2)
		var choice_value: Variant = owned_items[visible_index]
		if (
			not (choice_value is Dictionary)
			or bool((choice_value as Dictionary).get("empty_slot", false))
		):
			continue
		_prewarm_tower_shop_choice(choice_value as Dictionary, active_item_hud_visuals)
	var stock_visible_index := 0
	for action_value in actions:
		if not (action_value is Dictionary):
			continue
		var action := action_value as Dictionary
		if str(action.get("id", "")) == TowerShopNodeModalState.ACTION_END_WORK:
			continue
		if stock_visible_index >= exact_stock_rects.size():
			break
		if exact_stock_rects[stock_visible_index] is Rect2:
			stock_rects.append(exact_stock_rects[stock_visible_index] as Rect2)
		var payload_value: Variant = action.get("payload", {})
		if payload_value is Dictionary:
			var choice_value: Variant = (payload_value as Dictionary).get("choice", {})
			if choice_value is Dictionary:
				_prewarm_tower_shop_choice(
					choice_value as Dictionary,
					active_item_hud_visuals
				)
		stock_visible_index += 1
	return {
		"player_rects": player_rects,
		"stock_rects": stock_rects,
		"player_count": player_rects.size(),
		"stock_count": stock_rects.size(),
	}


func _prewarm_tower_shop_choice(
	choice: Dictionary,
	active_item_hud_visuals: Object
) -> void:
	if str(choice.get("card_content_kind", "")) == "capsule":
		_prewarm_shop_lucky_pouch_icon()
	var item_data_value: Variant = choice.get("item_data", {})
	if item_data_value is Dictionary and not (item_data_value as Dictionary).is_empty():
		_tower_active_item_icon_renderer.prewarm_item_icon(
			item_data_value as Dictionary,
			active_item_hud_visuals
		)


func _prewarm_shop_lucky_pouch_icon() -> void:
	if _shop_lucky_pouch_icon_texture != null:
		return
	_shop_lucky_pouch_icon_texture = ProjectResourceLoader.load_imported_texture(
		SHOP_LUCKY_POUCH_ICON_PATH,
		"Missing approved shop lucky-pouch icon: %s",
		"Failed to load approved shop lucky-pouch icon: %s"
	)
	if _shop_lucky_pouch_icon_texture != null:
		_shop_lucky_pouch_icon_texture.get_size()


func get_shop_lucky_pouch_icon_status() -> Dictionary:
	return {
		"path": SHOP_LUCKY_POUCH_ICON_PATH,
		"ready": _shop_lucky_pouch_icon_texture != null,
		"source": (
			"approved_imagegen_v1"
			if _shop_lucky_pouch_icon_texture != null
			else "procedural_load_failure_fallback"
		),
		"last_draw_source": _last_shop_lucky_pouch_draw_source,
	}


func draw_tower_node_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int = 0,
	active_item_hud_visuals: Object = null,
	visual_state: Dictionary = {}
) -> Dictionary:
	if canvas == null or not rect.has_area():
		return {}
	_capture_draw_msec()
	var text_layout := build_tower_node_card_text_layout(action, rect, visual_state)
	var choice: Dictionary = text_layout.get("choice", {})
	if str(choice.get("presentation_mode", "")) == "hero":
		return _draw_tower_node_hero_card(
			canvas,
			action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			active_item_hud_visuals,
			visual_state,
			text_layout
		)
	if bool(visual_state.get("canonical_reward_card_spec", false)):
		return _draw_tower_node_canonical_reward_card(
			canvas,
			action,
			rect,
			selected,
			icon_renderer,
			paper_variant,
			visual_state,
			text_layout
		)
	var compact_card := bool(text_layout.get("compact_card", false))
	var compact_scale := float(text_layout.get("compact_scale", 1.0))
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var rejection_shake := content_offset.x
	var enabled := bool(action.get("enabled", true))
	var rarity := str(choice.get("rarity", "common"))
	var premium := (
		bool(choice.get("is_unique", false))
		or rarity in ["legendary", "mythic"]
	)
	var training_c01_chrome := bool(visual_state.get("training_c01_chrome", false))
	var paper_rect := rect.grow(-7.0 * compact_scale)
	if not training_c01_chrome:
		paper_rect = RuntimePerkTraditionalChrome.draw_card_base(
			canvas,
			rect,
			false,
			premium,
			1.0,
			0.5,
			paper_variant,
			_traditional_ornament_atlas_texture,
			_traditional_card_paper_texture
		)
	if selected and not training_c01_chrome:
		canvas.draw_rect(rect.grow(-1.0), Color(1.0, 0.86, 0.47, 0.96), false, 3.0)
	if not visual_state.is_empty() and (hover_blend > 0.0 or pressed):
		var node_accent: Color = _get_color(visual_state.get("node_accent", Color(1.0, 0.72, 0.30)))
		if not training_c01_chrome:
			var inner_rect := rect.grow(-float(visual_plan.get("border_inset", 4.0)))
			var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
			canvas.draw_rect(
				Rect2(inner_rect.position + Vector2(2.0, 3.0), inner_rect.size),
				Color(0.06, 0.04, 0.02, 0.22 * pointer_strength),
				false,
				3.0
			)
			canvas.draw_rect(
				inner_rect,
				Color(node_accent, 0.94 * pointer_strength),
				false,
				1.0 + 1.4 * hover_blend
			)
			_tower_node_feedback_dynamic_layer_draw_count += 2

	var icon_color := _get_color(choice.get(
		"icon_color",
		Color(100.0 / 255.0, 150.0 / 255.0, 1.0)
	))
	var training_icon_content_rect: Rect2 = visual_state.get(
		"training_c01_icon_content_rect",
		Rect2()
	)
	var icon_center := (
		(
			training_icon_content_rect.get_center()
			if training_icon_content_rect.has_area()
			else rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.285)
		) + content_offset
		if training_c01_chrome
		else rect.position + (
			Vector2(25.0, 25.0) * compact_scale
			if compact_card
			else Vector2(38.0, 39.0)
		) + content_offset
	)
	var icon_radius := (
		minf(rect.size.x * 0.055, rect.size.y * 0.18)
		if training_c01_chrome
		else (15.0 * compact_scale if compact_card else 24.0)
	)
	if not training_c01_chrome:
		canvas.draw_circle(icon_center, icon_radius + 4.0, Color(0.17, 0.12, 0.08, 0.96))
		canvas.draw_circle(icon_center, icon_radius, Color(0.07, 0.10, 0.12, 0.97))
		canvas.draw_arc(icon_center, icon_radius, 0.0, TAU, 28, Color(icon_color, 0.76), 1.6)
	elif selected or hover_blend > 0.0 or pressed:
		var c01_focus_strength := maxf(0.68 if selected else 0.0, hover_blend)
		if pressed:
			c01_focus_strength = 1.0
		canvas.draw_arc(
			icon_center,
			icon_radius + 3.0 * compact_scale,
			0.0,
			TAU,
			32,
			Color(icon_color, 0.74 + 0.24 * c01_focus_strength),
			1.4 + 1.2 * c01_focus_strength
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	_draw_tower_node_card_icon(
		canvas,
		choice,
		Rect2(
			icon_center
			- Vector2.ONE
			* (13.0 * compact_scale if compact_card else 20.0)
			* float(visual_plan.get("icon_scale", 1.0)),
			Vector2.ONE
			* (26.0 * compact_scale if compact_card else 40.0)
			* float(visual_plan.get("icon_scale", 1.0))
		),
		icon_renderer,
		active_item_hud_visuals
	)

	var nameplate := (
		Rect2(
			rect.position + Vector2(rect.size.x * 0.285, rect.size.y * 0.17) + content_offset,
			Vector2(rect.size.x * 0.59, rect.size.y * 0.23)
		)
		if training_c01_chrome
		else Rect2(
			Vector2(
				rect.position.x + (48.0 * compact_scale if compact_card else 70.0),
				rect.position.y + (8.0 * compact_scale if compact_card else 14.0)
			) + content_offset,
			Vector2(
				maxf(48.0, rect.size.x - (60.0 * compact_scale if compact_card else 83.0)),
				22.0 * compact_scale if compact_card else 29.0
			)
		)
	)
	if not training_c01_chrome:
		RuntimePerkTraditionalChrome.draw_nameplate(
			canvas,
			nameplate,
			selected,
			premium,
			1.0
		)
	var node_accent: Color = _get_color(visual_state.get("node_accent", Color(1.0, 0.72, 0.30)))
	if hover_blend > 0.0 and not training_c01_chrome:
		canvas.draw_rect(nameplate.grow(-2.0), Color(node_accent, 0.88 * hover_blend), false, 2.0)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	var name := str(choice.get("name", action.get("label", "")))
	_draw_text_centered_fitted(
		canvas,
		name,
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(13.0 * compact_scale)), 11, 22) if compact_card else 15,
		Color(0.94, 0.87, 0.72).lerp(node_accent, 0.76 * hover_blend),
		nameplate.size.x - 12.0,
		clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 10
	)
	var rank_text := _level_text(choice)
	_draw_text_centered_fitted(
		canvas,
		rank_text,
		(
			Vector2(
				rect.position.x
				+ (rect.size.x * 0.43 if training_c01_chrome else 88.0 * compact_scale)
				+ content_offset.x,
				rect.position.y
				+ (rect.size.y * 0.48 if training_c01_chrome else 45.0 * compact_scale)
				+ content_offset.y
			)
			if compact_card
			else Vector2(nameplate.get_center().x, rect.position.y + 58.0 + content_offset.y)
		),
		clampi(int(round(10.0 * compact_scale)), 9, 18) if compact_card else 12,
		_level_color(choice, premium, 1.0),
		(
			rect.size.x * 0.27
			if training_c01_chrome
			else 80.0 * compact_scale
		) if compact_card else nameplate.size.x - 8.0,
		clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9
	)
	if compact_card and hover_blend <= 0.0:
		var training_cost_content_rect: Rect2 = visual_state.get(
			"training_c01_cost_content_rect",
			Rect2()
		)
		_draw_action_cost_centered_fitted(
			canvas,
			action,
			(
				training_cost_content_rect.get_center() + content_offset
				if training_c01_chrome and training_cost_content_rect.has_area()
				else Vector2(
					rect.end.x
						- (
							rect.size.x * 0.13
							if training_c01_chrome
							else 43.0 * compact_scale
						)
						+ content_offset.x,
					rect.position.y
						+ (
							rect.size.y * 0.48
							if training_c01_chrome
							else 45.0 * compact_scale
						)
						+ content_offset.y
				)
			),
			clampi(int(round(14.0 * compact_scale)), 11, 24),
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			(
				maxf(1.0, training_cost_content_rect.size.x - 2.0 * compact_scale)
				if training_c01_chrome and training_cost_content_rect.has_area()
				else 78.0 * compact_scale
			),
			clampi(int(round(9.0 * compact_scale)), 9, 16)
		)
	canvas.draw_line(
		Vector2(
			(
				rect.position.x + rect.size.x * 0.29
				if training_c01_chrome
				else paper_rect.position.x + (10.0 * compact_scale if compact_card else 10.0)
			),
			rect.position.y + (
				rect.size.y * 0.53
				if training_c01_chrome
				else (54.0 * compact_scale if compact_card else 76.0)
			)
		) + content_offset,
		Vector2(
			(
				rect.position.x + rect.size.x * 0.87
				if training_c01_chrome
				else paper_rect.end.x - (10.0 * compact_scale if compact_card else 10.0)
			),
			rect.position.y + (
				rect.size.y * 0.53
				if training_c01_chrome
				else (54.0 * compact_scale if compact_card else 76.0)
			)
		) + content_offset,
		Color(0.45, 0.34, 0.20, 0.48),
		compact_scale if compact_card else 1.0
	)

	var description_rows: Array = text_layout.get("description_rows", [])
	var description_font_size := int(text_layout.get("description_font_size", 12))
	var text_font_value: Variant = text_layout.get("text_font", null)
	var text_font: Font = text_font_value as Font if text_font_value is Font else _get_font()
	var description_row_step := 12.0 * compact_scale if compact_card else 16.0
	var detail_layout := {}
	var suppress_hover_detail := _tower_node_strict_receipt_owns_detail_area(
		action,
		success_progress,
		rejection_progress
	)
	if hover_blend > 0.0 and not suppress_hover_detail:
		detail_layout = build_tower_node_hover_detail_layout(
			action,
			Rect2(
				rect.position + Vector2(rect.size.x * 0.28, 0.0),
				Vector2(rect.size.x * 0.66, rect.size.y)
			) if training_c01_chrome else rect
		)
	var detail_rows: Array = detail_layout.get("rows", [])
	var compact_hover_detail_active := tower_node_compact_hover_owns_description_lane(
		compact_card,
		detail_rows.size()
	)
	if not compact_hover_detail_active:
		for row_index in range(description_rows.size()):
			_draw_text_fitted(
				canvas,
				str(description_rows[row_index]),
				Vector2(
					(
						rect.position.x + rect.size.x * 0.29
						if training_c01_chrome
						else rect.position.x + (11.0 * compact_scale if compact_card else 14.0)
					),
						rect.position.y
						+ (
							rect.size.y * 0.64
							if training_c01_chrome
							else (64.0 * compact_scale if compact_card else 96.0)
						)
						+ float(row_index) * description_row_step
						+ content_offset.y
				),
				description_font_size,
				Color(0.24, 0.19, 0.14, 0.96),
				(
					rect.size.x * 0.63
					if training_c01_chrome
					else rect.size.x - (22.0 * compact_scale if compact_card else 28.0)
				),
				clampi(int(round(11.0 * compact_scale)), 11, 16) if compact_card else 10,
				text_font
			)
	var bonus_badge_rows: Array = text_layout.get("bonus_badge_rows", [])
	# The compact rail has one shared footer lane. A success/rejection receipt
	# temporarily owns that lane, so keep a steady fixed-exception badge intact at idle
	# but remove it as a whole while the authoritative receipt is visible
	# (GRT-021). Drawing both makes two complete Korean promises collide.
	var bonus_badge_drawn := (
		should_draw_tower_node_bonus_badge(text_layout, visual_state)
		and not tower_node_compact_hover_consumes_badge_lane(
			compact_card,
			detail_rows.size()
		)
	)
	if bonus_badge_drawn:
		# The old footer baseline sat on the lower brass edge at the live Vulkan
		# scale. An 18-unit bottom inset leaves the complete fourth row above the
		# frame while the 64/10 description grid retains all three budgeted rows.
		var badge_rect := Rect2(
			Vector2(
				(
					rect.position.x + rect.size.x * 0.29
					if training_c01_chrome
					else rect.position.x + 10.0 * compact_scale
				),
				rect.end.y - (
					26.0 * compact_scale
					if training_c01_chrome
					else 18.0 * compact_scale
				)
			) + content_offset,
			Vector2(
				rect.size.x * 0.63
				if training_c01_chrome
				else rect.size.x - 20.0 * compact_scale,
				11.0 * compact_scale
			)
		)
		canvas.draw_rect(badge_rect, Color(0.54, 0.31, 0.08, 0.12), true)
		_draw_text_centered_fitted(
			canvas,
			str(bonus_badge_rows[0]),
			badge_rect.get_center(),
			int(text_layout.get("bonus_badge_font_size", 10)),
			Color(0.50, 0.22, 0.06, 0.96),
			badge_rect.size.x - 8.0 * compact_scale,
			9
		)

	var reason := str(action.get("unavailable_reason", "")).strip_edges()
	if detail_rows.size() > 0:
		var detail_font_size := int(detail_layout.get("font_size", 11))
		if compact_card:
			detail_font_size = mini(detail_font_size, description_font_size)
		for detail_index in range(detail_rows.size()):
			var detail_color := Color(0.30, 0.20, 0.10).lerp(node_accent, 0.35)
			detail_color.a = tower_node_hover_detail_alpha(compact_card, hover_blend)
			_draw_text_fitted(
				canvas,
				str(detail_rows[detail_index]),
				Vector2(
					(
						rect.position.x + rect.size.x * 0.29
						if training_c01_chrome
						else rect.position.x
							+ (11.0 * compact_scale if compact_card else 12.0)
					)
						+ content_offset.x,
					tower_node_hover_detail_row_baseline(
						rect,
						compact_card,
						compact_scale,
						detail_index
					) + content_offset.y
				),
				detail_font_size,
				detail_color,
				(
					rect.size.x * 0.63
					if training_c01_chrome
					else rect.size.x - (22.0 * compact_scale if compact_card else 24.0)
				),
				clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9,
				text_font if compact_card else null
			)
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(
			rect.grow(-7.0 * compact_scale if training_c01_chrome else -5.0),
			Color(0.10, 0.09, 0.08, 0.32),
			true
		)
		_draw_text_centered_fitted(
			canvas,
			reason,
			Vector2(
				rect.get_center().x,
				rect.end.y - (31.0 * compact_scale if compact_card else 42.0)
			),
			clampi(int(round(11.0 * compact_scale)), 10, 19) if compact_card else 11,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 22.0,
			clampi(int(round(9.0 * compact_scale)), 9, 16) if compact_card else 9
		)
	if hover_blend <= 0.0 and not compact_card:
		_draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 17.0 + content_offset.y),
			12,
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 22.0,
			9
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-7.0), Color(0.62, 0.10, 0.08, 0.18 + 0.18 * (1.0 - rejection_progress)), false, 3.0)
		_draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + rejection_shake, rect.end.y - 27.0),
			11,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 22.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(
			rect.grow(-7.0 * compact_scale if training_c01_chrome else -2.0),
			Color(0.03, 0.025, 0.02, other_dim_amount),
			true
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["bonus_badge_drawn"] = bonus_badge_drawn
	text_layout["hover_detail_layout"] = detail_layout
	return text_layout


func _draw_tower_node_canonical_reward_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int,
	visual_state: Dictionary,
	text_layout: Dictionary
) -> Dictionary:
	var choice: Dictionary = _get_dict(text_layout.get("choice", {})).duplicate(true)
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var node_accent := _get_color(visual_state.get(
		"node_accent",
		Color(1.0, 0.72, 0.30)
	))
	_draw_card(
		canvas,
		choice,
		rect,
		selected,
		1.0,
		icon_renderer,
		hover_blend,
		paper_variant
	)
	if hover_blend > 0.0 or pressed:
		var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
		canvas.draw_rect(
			rect.grow(-float(visual_plan.get("border_inset", 4.0))),
			Color(node_accent, 0.94 * pointer_strength),
			false,
			1.5 + 1.5 * hover_blend
		)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	var detail_layout: Dictionary = {}
	if (
		hover_blend > 0.0
		and not _tower_node_strict_receipt_owns_detail_area(
			action,
			success_progress,
			rejection_progress
		)
	):
		detail_layout = build_tower_node_hover_detail_layout(action, rect)
	var detail_rows: Array = _get_array(detail_layout.get("rows", []))
	var visible_rows: Array = (
		detail_rows
		if not detail_rows.is_empty()
		else _get_array(text_layout.get("description_rows", []))
	)
	var font_size := (
		int(detail_layout.get("font_size", 11))
		if not detail_rows.is_empty()
		else int(text_layout.get("description_font_size", 12))
	)
	var first_baseline_y := rect.position.y + rect.size.y * 0.63
	# GRT-021 / AA1: the live Korean maximum-level summaries can wrap to
	# multiple rows. Derive the step from the same font that paints those rows;
	# a fixed 14px step let adjacent glyph bounds touch even after the four-card
	# layout received more vertical room.
	var canonical_description_font := _get_font()
	var row_step := maxf(
		14.0,
		canonical_description_font.get_height(font_size) + 2.0
		if canonical_description_font != null
		else 14.0
	)
	var description_text_rects: Array[Rect2] = []
	for row_index in range(visible_rows.size()):
		var row_color := Color(0.24, 0.19, 0.14, 0.96)
		if not detail_rows.is_empty():
			row_color = Color(0.30, 0.20, 0.10).lerp(node_accent, 0.35)
			row_color.a = hover_blend
		var row_center := Vector2(
			rect.get_center().x + content_offset.x,
			first_baseline_y + float(row_index) * row_step + content_offset.y
		)
		description_text_rects.append(_centered_fitted_text_bounds(
			str(visible_rows[row_index]),
			row_center,
			font_size,
			rect.size.x * 0.82,
			9
		))
		_draw_text_centered_fitted(
			canvas,
			str(visible_rows[row_index]),
			row_center,
			font_size,
			row_color,
			rect.size.x * 0.82,
			9
		)
	if not detail_rows.is_empty():
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	var enabled := bool(action.get("enabled", true))
	var reason := str(action.get("unavailable_reason", "")).strip_edges()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(rect.grow(-6.0), Color(0.10, 0.09, 0.08, 0.30), true)
		_draw_text_centered_fitted(
			canvas,
			reason,
			Vector2(rect.get_center().x, rect.end.y - 36.0),
			11,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 28.0,
			9
		)
	if hover_blend <= 0.0:
		_draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(
				rect.get_center().x + content_offset.x,
				rect.end.y - 16.0 + content_offset.y
			),
			12,
			Color(0.35, 0.22, 0.09) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 28.0,
			9
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-7.0), Color(0.62, 0.10, 0.08, 0.22), false, 3.0)
		_draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 27.0),
			11,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 28.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(rect.grow(-2.0), Color(0.03, 0.025, 0.02, other_dim_amount), true)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["canonical_reward_card_spec"] = true
	text_layout["medallion_geometry"] = get_card_medallion_geometry(rect)
	text_layout["hover_detail_layout"] = detail_layout
	text_layout["description_text_rects"] = description_text_rects
	return text_layout


func _draw_tower_node_hero_card(
	canvas: CanvasItem,
	action: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object,
	paper_variant: int,
	active_item_hud_visuals: Object,
	visual_state: Dictionary,
	text_layout: Dictionary
) -> Dictionary:
	var choice: Dictionary = text_layout.get("choice", {})
	var visual_plan := build_tower_node_card_visual_plan(visual_state)
	var hover_blend := float(visual_plan.get("hover_blend", 0.0))
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var success_progress := float(visual_state.get("success_progress", -1.0))
	var content_offset: Vector2 = visual_plan.get("content_offset", Vector2.ZERO)
	var enabled := bool(action.get("enabled", true))
	var node_accent: Color = _get_color(visual_state.get(
		"node_accent",
		Color(0.24, 0.55, 0.76)
	))
	var paper_rect := RuntimePerkTraditionalChrome.draw_card_base(
		canvas,
		rect,
		false,
		false,
		1.0,
		0.5,
		paper_variant,
		_traditional_ornament_atlas_texture,
		_traditional_card_paper_texture
	)
	if selected:
		canvas.draw_rect(rect.grow(-1.0), Color(1.0, 0.86, 0.47, 0.96), false, 3.0)
	if hover_blend > 0.0 or pressed:
		var pointer_strength := maxf(hover_blend, 0.58 if pressed else 0.0)
		var inner_rect := rect.grow(-float(visual_plan.get("border_inset", 4.0)))
		canvas.draw_rect(
			Rect2(inner_rect.position + Vector2(3.0, 4.0), inner_rect.size),
			Color(0.03, 0.06, 0.10, 0.24 * pointer_strength),
			false,
			4.0
		)
		canvas.draw_rect(
			inner_rect,
			Color(node_accent, 0.94 * pointer_strength),
			false,
			1.0 + 1.6 * hover_blend
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2

	var icon_size := minf(rect.size.x * 0.31, rect.size.y * 0.29)
	var icon_center := Vector2(
		rect.get_center().x,
		rect.position.y + rect.size.y * 0.25
	) + content_offset
	var icon_scale := float(visual_plan.get("icon_scale", 1.0))
	var icon_rect := Rect2(
		icon_center - Vector2.ONE * icon_size * 0.5 * icon_scale,
		Vector2.ONE * icon_size * icon_scale
	)
	canvas.draw_circle(icon_center, icon_size * 0.58, Color(0.14, 0.11, 0.08, 0.96))
	canvas.draw_circle(icon_center, icon_size * 0.52, Color(0.06, 0.10, 0.14, 0.97))
	canvas.draw_arc(
		icon_center,
		icon_size * 0.52,
		0.0,
		TAU,
		36,
		Color(node_accent, 0.76),
		2.0
	)
	_draw_tower_node_card_icon(
		canvas,
		choice,
		icon_rect.grow(-icon_size * 0.10),
		icon_renderer,
		active_item_hud_visuals
	)

	var nameplate := Rect2(
		Vector2(rect.position.x + rect.size.x * 0.12, rect.position.y + rect.size.y * 0.43)
			+ content_offset,
		Vector2(rect.size.x * 0.76, rect.size.y * 0.105)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(canvas, nameplate, selected, false, 1.0)
	if hover_blend > 0.0:
		canvas.draw_rect(nameplate.grow(-2.0), Color(node_accent, 0.88 * hover_blend), false, 2.0)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	_draw_text_centered_fitted(
		canvas,
		str(choice.get("name", action.get("label", ""))),
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(rect.size.x * 0.047)), 16, 26),
		Color(0.94, 0.87, 0.72).lerp(node_accent, 0.76 * hover_blend),
		nameplate.size.x - 18.0,
		13
	)
	_draw_text_centered_fitted(
		canvas,
		_level_text(choice),
		Vector2(rect.get_center().x + content_offset.x, rect.position.y + rect.size.y * 0.59 + content_offset.y),
		clampi(int(round(rect.size.x * 0.035)), 13, 20),
		Color(0.16, 0.31, 0.40) if enabled else Color(0.35, 0.30, 0.26),
		rect.size.x * 0.76,
		11
	)
	canvas.draw_line(
		Vector2(paper_rect.position.x + rect.size.x * 0.10, rect.position.y + rect.size.y * 0.63),
		Vector2(paper_rect.end.x - rect.size.x * 0.10, rect.position.y + rect.size.y * 0.63),
		Color(0.45, 0.34, 0.20, 0.48),
		1.0
	)
	var description_rows: Array = text_layout.get("description_rows", [])
	var description_font_size := clampi(int(text_layout.get("description_font_size", 13)) + 1, 12, 18)
	for row_index in range(description_rows.size()):
		_draw_text_centered_fitted(
			canvas,
			str(description_rows[row_index]),
			Vector2(
				rect.get_center().x + content_offset.x,
				rect.position.y + rect.size.y * 0.69 + float(row_index) * 20.0 + content_offset.y
			),
			description_font_size,
			Color(0.24, 0.19, 0.14, 0.96),
			rect.size.x * 0.82,
			10
		)

	var detail_layout := {}
	var suppress_hover_detail := _tower_node_strict_receipt_owns_detail_area(
		action,
		success_progress,
		rejection_progress
	)
	if hover_blend > 0.0 and not suppress_hover_detail:
		detail_layout = build_tower_node_hover_detail_layout(action, rect)
		var detail_rows: Array = detail_layout.get("rows", [])
		var detail_font_size := int(detail_layout.get("font_size", 11))
		for detail_index in range(detail_rows.size()):
			var detail_color := Color(0.20, 0.26, 0.30).lerp(node_accent, 0.38)
			detail_color.a = hover_blend
			_draw_text_centered_fitted(
				canvas,
				str(detail_rows[detail_index]),
				Vector2(
					rect.get_center().x + content_offset.x,
					rect.end.y - 74.0 + float(detail_index) * 18.0 + content_offset.y
				),
				detail_font_size,
				detail_color,
				rect.size.x - 32.0,
				9
			)
		_tower_node_feedback_dynamic_layer_draw_count += detail_rows.size()
	if not enabled and hover_blend <= 0.0:
		canvas.draw_rect(rect.grow(-7.0), Color(0.07, 0.08, 0.10, 0.30), true)
		_draw_text_centered_fitted(
			canvas,
			str(action.get("unavailable_reason", "")),
			Vector2(rect.get_center().x, rect.end.y - 42.0),
			13,
			Color(0.49, 0.12, 0.10),
			rect.size.x - 36.0,
			10
		)
	if hover_blend <= 0.0:
		_draw_action_cost_centered_fitted(
			canvas,
			action,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 18.0 + content_offset.y),
			13,
			Color(0.23, 0.30, 0.36) if enabled else Color(0.35, 0.30, 0.26),
			rect.size.x - 36.0,
			10
		)
	var receipt_message := str(visual_state.get("receipt_message", "")).strip_edges()
	if success_progress >= 0.0:
		_draw_tower_node_success_receipt(
			canvas,
			rect,
			receipt_message,
			success_progress,
			node_accent
		)
	if rejection_progress >= 0.0 and not receipt_message.is_empty():
		canvas.draw_rect(rect.grow(-9.0), Color(0.62, 0.10, 0.08, 0.22), false, 3.0)
		_draw_text_centered_fitted(
			canvas,
			receipt_message,
			Vector2(rect.get_center().x + content_offset.x, rect.end.y - 31.0),
			12,
			Color(0.63, 0.08, 0.06),
			rect.size.x - 36.0,
			9
		)
		_tower_node_feedback_dynamic_layer_draw_count += 2
	var other_dim_amount := clampf(float(visual_state.get("other_dim_amount", 0.0)), 0.0, 0.12)
	if other_dim_amount > 0.0:
		canvas.draw_rect(rect.grow(-2.0), Color(0.03, 0.025, 0.02, other_dim_amount), true)
		_tower_node_feedback_dynamic_layer_draw_count += 1
	text_layout["hover_detail_layout"] = detail_layout
	return text_layout


func _tower_node_strict_receipt_owns_detail_area(
	action: Dictionary,
	success_progress: float,
	rejection_progress: float
) -> bool:
	if success_progress < 0.0 and rejection_progress < 0.0:
		return false
	var payload_value: Variant = action.get("payload", {})
	if not (payload_value is Dictionary):
		return false
	var presentation_value: Variant = (payload_value as Dictionary).get(
		"presentation",
		{}
	)
	return (
		presentation_value is Dictionary
		and bool((presentation_value as Dictionary).get("strict_text_budget", false))
	)


func build_tower_node_card_visual_plan(visual_state: Dictionary) -> Dictionary:
	var hover_blend := clampf(float(visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(visual_state.get("pressed", false))
	var rejection_progress := float(visual_state.get("rejection_progress", -1.0))
	var rejection_shake := 0.0
	if rejection_progress >= 0.0:
		rejection_shake = (
			sin(rejection_progress * TAU * 3.0)
			* 6.0
			* (1.0 - clampf(rejection_progress, 0.0, 1.0))
		)
	return {
		"hover_blend": hover_blend,
		"content_offset": Vector2(
			rejection_shake,
			-TOWER_NODE_HOVER_LIFT * hover_blend + (2.0 if pressed else 0.0)
		),
		"border_inset": 6.0 if pressed else 4.0,
		"icon_scale": lerpf(1.0, TOWER_NODE_HOVER_ICON_SCALE, hover_blend),
	}


func reset_tower_node_feedback_debug_counters() -> void:
	_tower_node_feedback_dynamic_layer_draw_count = 0
	_tower_node_hover_layout_signature = 0
	_tower_node_hover_layout_model.clear()
	_tower_node_hover_layout_build_count = 0


func get_tower_node_feedback_debug_counters() -> Dictionary:
	return {
		"hover_layout_build_count": _tower_node_hover_layout_build_count,
		"dynamic_layer_draw_count": _tower_node_feedback_dynamic_layer_draw_count,
		"training_preview_build_count": int(_training_stat_preview.get("build_count")),
	}


func _draw_tower_node_success_receipt(
	canvas: CanvasItem,
	rect: Rect2,
	message: String,
	progress: float,
	accent: Color
) -> void:
	var safe_progress := clampf(progress, 0.0, 1.0)
	var pulse := sin(safe_progress * PI)
	var alpha := clampf(1.0 - maxf(0.0, safe_progress - 0.74) / 0.26, 0.0, 1.0)
	var center := Vector2(rect.get_center().x, rect.end.y - 47.0)
	canvas.draw_circle(center, 31.0 + 7.0 * pulse, Color(accent, (0.16 + 0.20 * pulse) * alpha))
	canvas.draw_arc(center, 25.0, 0.0, TAU, 28, Color(accent, 0.92 * alpha), 3.0)
	canvas.draw_line(center + Vector2(-10.0, 0.0), center + Vector2(-2.0, 9.0), Color(1.0, 0.94, 0.70, alpha), 4.0, true)
	canvas.draw_line(center + Vector2(-2.0, 9.0), center + Vector2(13.0, -10.0), Color(1.0, 0.94, 0.70, alpha), 4.0, true)
	if not message.is_empty():
		_draw_text_centered_fitted(
			canvas,
			message,
			Vector2(rect.get_center().x, rect.end.y - 17.0),
			11,
			Color(accent, alpha),
			rect.size.x - 18.0,
			9
		)
	_tower_node_feedback_dynamic_layer_draw_count += 5


func _draw_tower_node_card_icon(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	active_item_hud_visuals: Object
) -> void:
	var content_kind := str(choice.get("card_content_kind", ""))
	var item_data_value: Variant = choice.get("item_data", {})
	if content_kind == "guardian_spring_mystery":
		var mystery_center := rect.get_center()
		var mystery_radius := minf(rect.size.x, rect.size.y) * 0.34
		canvas.draw_circle(mystery_center, mystery_radius, Color(0.07, 0.16, 0.14, 0.90))
		canvas.draw_arc(
			mystery_center,
			mystery_radius,
			0.0,
			TAU,
			24,
			Color(0.58, 0.90, 0.75, 0.82),
			2.0
		)
		_draw_text_centered_fitted(
			canvas,
			"?",
			mystery_center + Vector2(0.0, mystery_radius * 0.18),
			maxi(18, int(round(mystery_radius * 1.15))),
			Color(0.82, 1.0, 0.91),
			mystery_radius * 1.2,
			14
		)
		return
	if content_kind == "guardian_portrait":
		if (
			icon_renderer != null
			and icon_renderer.has_method("draw_guardian_portrait")
			and bool(icon_renderer.call(
				"draw_guardian_portrait",
				canvas,
				str(choice.get("guardian_pet_id", "")),
				rect,
				1.0,
				true
			))
		):
			return
		_draw_perk_symbol(
			canvas,
			rect,
			_get_color(choice.get("icon_color", Color(0.37, 0.72, 0.66))),
			"guardian",
			str(choice.get("guardian_pet_id", "")),
			1.0
		)
		return
	if (
		content_kind == "active_item"
		and item_data_value is Dictionary
		and not (item_data_value as Dictionary).is_empty()
	):
		_tower_active_item_icon_renderer.draw_icon(
			canvas,
			rect,
			item_data_value as Dictionary,
			1.0,
			active_item_hud_visuals
		)
		return
	if content_kind in ["capsule", "chance_gem"]:
		_draw_tower_supply_symbol(canvas, rect, content_kind, choice)
		return
	_draw_icon(canvas, icon_renderer, choice, rect, 1.0)


func _draw_tower_supply_symbol(
	canvas: CanvasItem,
	rect: Rect2,
	content_kind: String,
	choice: Dictionary
) -> void:
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.34
	var color := _get_color(choice.get("icon_color", Color(0.58, 0.76, 0.92)))
	if content_kind == "chance_gem":
		var gem_points := PackedVector2Array([
			center + Vector2(0.0, -radius),
			center + Vector2(radius * 0.82, -radius * 0.18),
			center + Vector2(radius * 0.48, radius),
			center + Vector2(-radius * 0.48, radius),
			center + Vector2(-radius * 0.82, -radius * 0.18),
		])
		canvas.draw_colored_polygon(gem_points, Color(color, 0.90))
		canvas.draw_polyline(gem_points, Color(0.90, 0.96, 1.0), 1.5, true)
		canvas.draw_line(
			center + Vector2(-radius * 0.52, -radius * 0.18),
			center + Vector2(radius * 0.52, -radius * 0.18),
			Color(0.90, 0.96, 1.0, 0.82),
			1.2
		)
		return
	canvas.draw_circle(
		center,
		radius,
		Color(0.16, 0.11, 0.06, 0.92)
	)
	if content_kind == "capsule" and _shop_lucky_pouch_icon_texture != null:
		var icon_size := radius * 1.82
		canvas.draw_texture_rect(
			_shop_lucky_pouch_icon_texture,
			Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size),
			false
		)
		_last_shop_lucky_pouch_draw_source = "approved_imagegen_v1"
	else:
		_draw_text_centered_fitted(
			canvas,
			SHOP_LUCKY_POUCH_FALLBACK_GLYPH,
			center + Vector2(0.0, radius * 0.18),
			maxi(18, int(round(radius * 1.15))),
			Color(1.0, 0.94, 0.70),
			radius * 1.2,
			14
		)
		_last_shop_lucky_pouch_draw_source = "procedural_load_failure_fallback"
	# The shared circular shop frame is always the foreground pass. The approved
	# transparent pouch replaces only the former glyph, so no-frame and baked-
	# double-frame variants cannot enter the live path.
	canvas.draw_arc(
		center,
		radius,
		0.0,
		TAU,
		24,
		Color(color, 0.94),
		2.0
	)


func _tower_node_card_choice(action: Dictionary) -> Dictionary:
	var payload_value: Variant = action.get("payload", {})
	if payload_value is Dictionary:
		var choice_value: Variant = (payload_value as Dictionary).get("choice", {})
		if choice_value is Dictionary and not (choice_value as Dictionary).is_empty():
			return (choice_value as Dictionary).duplicate(true)
	return {
		"id": str(action.get("id", "")),
		"name": str(action.get("label", "")),
		"description": "",
		"level_text": "",
	}


func draw_tower_reward_pick(
	canvas: CanvasItem,
	view_model: Dictionary,
	runtime_state: Object,
	catalog: Object,
	icon_renderer: Object,
	view_size: Vector2,
	snapshot: Dictionary,
	mouse_pos: Vector2
) -> void:
	if canvas == null:
		return
	_capture_draw_msec()
	_prepare_text_caches()
	var animation_time := float(view_model.get("animation_time", 0.0))
	var alpha := clampf(animation_time / 0.18, 0.0, 1.0)
	var layout: Dictionary = _get_dict(view_model.get("layout", {}))
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	var inline_modal: Dictionary = _get_dict(
		view_model.get("inline_modal", view_model.get("modal", {}))
	)
	var board_mouse_pos := mouse_pos if inline_modal.is_empty() else Vector2(-1.0, -1.0)
	var reward_hover_preview := _resolve_tower_reward_hover_preview(
		choices,
		rects,
		board_mouse_pos,
		snapshot
	)
	var absorption_by_slot: Dictionary = _tower_reward_absorption_by_slot(view_model)
	var absorption_target_keys: Dictionary = {}
	var absorption_target_key_list: Array[String] = []
	var absorption_trail_counts: Array[int] = []
	var absorption_static_hud_lod := false
	var absorption_high_refresh_lod := false
	var continue_enabled := bool(view_model.get("continue_enabled", true))
	var continue_blocked_reason := str(view_model.get(
		"continue_blocked_reason",
		""
	))
	for effect_value: Variant in _get_array(
		view_model.get("purchase_absorption_effects", [])
	):
		var effect := _get_dict(effect_value)
		var target_key := str(effect.get("target_key", ""))
		if (
			bool(effect.get("blank_destination_cell", false))
			and not target_key.is_empty()
		):
			absorption_target_keys[target_key] = true
			if target_key not in absorption_target_key_list:
				absorption_target_key_list.append(target_key)
		absorption_trail_counts.append(int(effect.get("trail_count", 3)))
		absorption_static_hud_lod = (
			absorption_static_hud_lod
			or bool(effect.get("static_hud_lod", false))
		)
		absorption_high_refresh_lod = (
			absorption_high_refresh_lod
			or bool(effect.get("high_refresh_lod", false))
		)
	var absorption_draw_sequence: Array[String] = []
	_last_tower_reward_absorption_draw_receipt = {
		"flight_count": 0,
		"blanked_target_count": 0,
		"blanked_target_keys": [],
		"target_keys": absorption_target_key_list.duplicate(),
		"overlay_after_ledger": false,
		"draw_sequence": absorption_draw_sequence,
		"static_hud_lod": absorption_static_hud_lod,
		"high_refresh_lod": absorption_high_refresh_lod,
		"trail_counts": absorption_trail_counts,
		"continue_enabled": continue_enabled,
		"continue_blocked": not continue_enabled,
		"continue_blocked_reason": continue_blocked_reason,
	}
	var selected_index := int(view_model.get("selected_index", 0))
	var reward_part_start := MetaPerf.begin()
	RuntimePerkTraditionalChrome.draw_backdrop(
		canvas,
		view_size,
		alpha,
		_traditional_ornament_atlas_texture
	)
	MetaPerf.finish("renderer.backdrop", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_draw_particles(canvas, snapshot)
	var font := _get_font()
	var title_pos := _get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0)))
	var layout_scale := float(layout.get("layout_scale", 1.0))
	var reward_title_scale := minf(layout_scale, 1.0)
	var top_bar: Dictionary = _get_dict(view_model.get("top_bar_layout", {}))
	var board_rect: Rect2 = top_bar.get("board_rect", Rect2())
	var caption := build_tower_reward_caption(view_model, view_size)
	var caption_rect: Rect2 = caption.title_caption_rect
	title_pos = caption_rect.get_center()
	_last_tower_reward_polish_receipt = caption.duplicate()
	canvas.draw_string(font, caption.baseline, str(view_model.get("title", "")),
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(caption.font_size), Color(0.93, 0.80, 0.50, alpha))
	var balance_rows := build_tower_reward_balance_rows(
		view_size,
		title_pos,
		reward_title_scale,
		str(view_model.get("balance_text", ""))
	)
	for balance_row in balance_rows:
		if not board_rect.has_area():
			_draw_tower_reward_balance_row(canvas, balance_row, alpha)
	var acquisition_rows := build_tower_reward_acquisition_rows(
		view_size,
		balance_rows,
		str(view_model.get("acquisition_text", ""))
	)
	for acquisition_row in acquisition_rows:
		_draw_tower_reward_acquisition_row(canvas, acquisition_row, alpha)
	_last_tower_reward_polish_receipt["acquisition_rows"] = acquisition_rows
	MetaPerf.finish("renderer.title_text_particles", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_sync_choice_visual_selection(choices, selected_index)
	var deferred_absorptions: Array[Dictionary] = []
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var rect := rects[index] as Rect2
		var selected := index == selected_index
		var spent := bool(choice.get("reward_pick_spent", false))
		var absorption: Dictionary = _get_dict(absorption_by_slot.get(index, {}))
		if spent:
			if not absorption.is_empty():
				deferred_absorptions.append({
					"choice": choice,
					"rect": rect,
					"effect": absorption,
					"choice_index": index,
				})
			continue
		_draw_card(
			canvas,
			choice,
			rect,
			selected,
			animation_time,
			icon_renderer,
			_choice_visual_blend(index),
			index
		)
		var strip := Rect2(rect.position + Vector2(0.0, rect.size.y + 3.0), Vector2(rect.size.x, 28.0))
		var enabled := bool(choice.get("reward_pick_enabled", true))
		canvas.draw_rect(strip, Color(0.07, 0.055, 0.04, 0.92 * alpha), true)
		canvas.draw_rect(strip, Color(0.74, 0.55, 0.25, 0.85 * alpha), false, 1.0)
		var strip_color := (
			Color(0.62, 0.62, 0.62, alpha)
			if spent or not enabled
			else Color(0.96, 0.84, 0.52, alpha)
		)
		if not spent and choice.has("reward_pick_cost"):
			# Card price reads "<amount> <soul orb>"; the localized
			# `reward_pick_price_text` stays for receipts and tooltips.
			MuhonCostGlyph.draw_aligned(
				canvas,
				font,
				int(choice.get("reward_pick_cost", 0)),
				strip.position + Vector2(0.0, 21.0),
				strip.size.x,
				HORIZONTAL_ALIGNMENT_CENTER,
				19,
				strip_color
			)
		else:
			canvas.draw_string(
				font,
				strip.position + Vector2(0.0, 20.0),
				str(view_model.get("spent_text", "")) if spent else str(choice.get("reward_pick_price_text", "")),
				HORIZONTAL_ALIGNMENT_CENTER,
				strip.size.x,
				16,
				strip_color
			)
		if not enabled:
			canvas.draw_rect(rect, Color(0.02, 0.02, 0.025, 0.28 * alpha), true)
	MetaPerf.finish("renderer.cards", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_draw_per_card_descriptions(
		canvas,
		runtime_state,
		choices,
		selected_index,
		layout,
		animation_time,
		_hovered_card_index(view_model, board_mouse_pos)
	)
	MetaPerf.finish("renderer.descriptions", reward_part_start)
	reward_part_start = MetaPerf.begin()
	_draw_status_panel(
		canvas,
		runtime_state,
		snapshot,
		catalog,
		_get_rect2(layout.get("panel_rect", Rect2())),
		icon_renderer,
		view_size,
		board_mouse_pos,
		int(view_model.get("reward_session_id", -1)),
		reward_hover_preview,
		(
			_get_dict(view_model.get("status_interaction_model", {}))
			if reward_hover_preview.is_empty()
			else {}
		),
		str(view_model.get(
			"status_title",
			TowerRewardPickLocalization.text("owned_upgrade_title")
		)),
		str(view_model.get(
			"status_upgrade_cta",
			TowerRewardPickLocalization.text("owned_upgrade_cta")
		)),
		str(view_model.get(
			"status_max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		)),
		absorption_target_keys,
		true
	)
	MetaPerf.finish("renderer.status_panel", reward_part_start)
	reward_part_start = MetaPerf.begin()
	absorption_draw_sequence.append("ledger")
	for deferred_value: Dictionary in deferred_absorptions:
		var deferred_choice := _get_dict(deferred_value.get("choice", {}))
		var source_rect := _get_rect2(deferred_value.get("rect", Rect2()))
		var absorption := _get_dict(deferred_value.get("effect", {}))
		if str(absorption.get("destination_kind", "")) == "top_bar_muhon":
			continue # Emitted above the single late band, before the screen fade.
		var choice_index := int(deferred_value.get("choice_index", -1))
		var animated_rect := _build_tower_reward_absorbing_rect(
			source_rect,
			absorption
		)
		_draw_tower_reward_absorption(canvas, source_rect, absorption)
		_draw_card(
			canvas,
			deferred_choice,
			animated_rect,
			false,
			1.0,
			icon_renderer,
			_choice_visual_blend(choice_index),
			choice_index
		)
		absorption_draw_sequence.append("flight:%d" % choice_index)
	_last_tower_reward_absorption_draw_receipt["flight_count"] = (
		deferred_absorptions.size()
	)
	_last_tower_reward_absorption_draw_receipt["overlay_after_ledger"] = (
		not deferred_absorptions.is_empty()
		and not absorption_draw_sequence.is_empty()
		and absorption_draw_sequence[0] == "ledger"
	)
	_draw_stats_band(
		canvas,
		runtime_state,
		snapshot,
		_get_rect2(layout.get("stats_rect", Rect2())),
		view_size,
		icon_renderer,
		board_mouse_pos,
		choices,
		rects,
		true
	)
	MetaPerf.finish("renderer.absorption_stats", reward_part_start)
	var continue_rect := _get_rect2(view_model.get("continue_rect", Rect2()))
	const CONTINUE_FONT_SIZE := 28
	var continue_baseline := Vector2(continue_rect.position.x,
		continue_rect.get_center().y + float(CONTINUE_FONT_SIZE) * 0.36)
	_last_tower_reward_polish_receipt["continue_rect"] = continue_rect
	_last_tower_reward_polish_receipt["continue_font_size"] = CONTINUE_FONT_SIZE
	_last_tower_reward_polish_receipt["continue_baseline"] = continue_baseline
	var status_size := _get_title_text_size(font, 14, str(view_model.get("status_text", "")))
	_last_tower_reward_polish_receipt["status_text_rect"] = Rect2(
		Vector2(continue_rect.position.x - 22.0 - status_size.x,
			continue_rect.get_center().y + 5.0 - font.get_ascent(14)), status_size)
	_last_tower_reward_polish_receipt["status_counter_text_count"] = int(
		_last_tower_reward_status_badge_draw_receipt.get("status_counter_text_count", 0))
	_hwangyeok_unified_button_drawer.draw_chrome(
		canvas, continue_rect, continue_enabled, true,
		continue_rect.has_point(board_mouse_pos),
		continue_rect.has_point(board_mouse_pos) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		false
	)
	canvas.draw_string(
		font,
		continue_baseline,
		str(view_model.get("continue_text", "")),
		HORIZONTAL_ALIGNMENT_CENTER,
		continue_rect.size.x,
		CONTINUE_FONT_SIZE,
		(
			Color(0.98, 0.92, 0.76, alpha)
			if continue_enabled
			else Color(0.58, 0.56, 0.50, 0.82 * alpha)
		)
	)
	canvas.draw_string(
		font,
		Vector2(36.0, continue_rect.get_center().y + 5.0),
		str(view_model.get("status_text", "")),
		HORIZONTAL_ALIGNMENT_RIGHT,
		maxf(0.0, continue_rect.position.x - 58.0),
		14,
		Color(0.82, 0.80, 0.72, alpha)
	)
	# MC-D: 무공 카드는 카드 안에서 설명↔능력치 전환(위 descriptions). 떠 있는 패널은 초식 카드만.
	_draw_hovered_tower_chosik_tooltip(canvas, view_model, view_size, board_mouse_pos)
	if not inline_modal.is_empty():
		_draw_tower_reward_inline_modal(
			canvas,
			inline_modal,
			icon_renderer,
			view_size
		)
	else:
		reset_tower_reward_upgrade_success_fx()


func draw_tower_reward_top_bar_absorptions(canvas: CanvasItem, view_model: Dictionary, icon_renderer: Object) -> void:
	var choices: Array = _get_array(view_model.get("choices", []))
	var rects: Array = _get_array(view_model.get("card_rects", []))
	for value: Variant in _get_array(view_model.get("purchase_absorption_effects", [])):
		var effect := _get_dict(value)
		if str(effect.get("destination_kind", "")) != "top_bar_muhon":
			continue
		var index := int(effect.get("slot_index", -1))
		if index < 0 or index >= choices.size() or index >= rects.size():
			continue
		var source: Rect2 = rects[index]
		_draw_tower_reward_absorption(canvas, source, effect)
		_draw_card(canvas, choices[index], _build_tower_reward_absorbing_rect(source, effect), false,
			1.0, icon_renderer, _choice_visual_blend(index), index)


func build_tower_reward_upgrade_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	var cards: Array = _get_array(modal_model.get("cards", []))
	var show_all_levels := bool(modal_model.get("show_all_levels", false))
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var card_count: int = cards.size()
	if show_all_levels:
		card_count = maxi(card_count, int(modal_model.get("max_level", 1)))
	else:
		card_count = maxi(card_count, 2 if has_next_level else 1)
	return _tower_reward_upgrade_layout.build_layout(
		view_size,
		card_count,
		show_all_levels,
		has_next_level,
		_is_tower_reward_upgrade_chrome_ready()
	)


func get_tower_reward_upgrade_action_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> String:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	return str(_tower_reward_upgrade_layout.action_at(layout, position))


func get_tower_reward_upgrade_card_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	return int(_tower_reward_upgrade_layout.get_card_index_at(layout, position))


func get_last_tower_reward_upgrade_lod_trace() -> String:
	return _last_tower_reward_upgrade_lod_trace


func get_last_tower_reward_upgrade_lod_reason() -> String:
	return _last_tower_reward_upgrade_lod_reason


func get_last_tower_reward_upgrade_draw_receipt() -> Dictionary:
	return _last_tower_reward_upgrade_draw_receipt.duplicate(true)


func get_last_tower_reward_absorption_draw_receipt() -> Dictionary:
	return _last_tower_reward_absorption_draw_receipt.duplicate(true)


func get_last_tower_reward_status_badge_draw_receipt() -> Dictionary:
	return _last_tower_reward_status_badge_draw_receipt.duplicate(true)


func build_tower_reward_mugong_swap_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	return _tower_reward_mugong_swap_layout.build_layout(
		_get_array(modal_model.get("candidates", [])).size(),
		view_size
	)


func get_tower_reward_mugong_swap_option_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	return int(_tower_reward_mugong_swap_layout.get_option_index_at(layout, position))


func is_tower_reward_mugong_swap_cancel_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> bool:
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	return bool(_tower_reward_mugong_swap_layout.is_cancel_at(layout, position))


func build_tower_reward_upgrade_stat_rows(
	previous_text: String,
	current_text: String
) -> Array[Dictionary]:
	var previous_segments := _tower_reward_upgrade_stat_segments(previous_text)
	var current_segments := _tower_reward_upgrade_stat_segments(current_text)
	var rows: Array[Dictionary] = []
	for index in range(current_segments.size()):
		var current_segment := str(current_segments[index])
		var delta_labels: Array[String] = []
		if index < previous_segments.size():
			delta_labels = _tower_reward_numeric_delta_labels(
				str(previous_segments[index]),
				current_segment
			)
		rows.append({
			"text": current_segment,
			"delta": " ".join(delta_labels),
			"deltas": delta_labels,
		})
	return rows


func build_tower_reward_upgrade_card_content_layout(
	card_model: Dictionary,
	card_rect: Rect2
) -> Dictionary:
	var content_rect := Rect2(
		card_rect.position + Vector2(card_rect.size.x * 0.08, card_rect.size.y * 0.585),
		Vector2(card_rect.size.x * 0.84, card_rect.size.y * 0.35)
	)
	var preferred_font_size: int = clampi(int(round(card_rect.size.x * 0.046)), 10, 18)
	var font_size := preferred_font_size
	var packed_rows: Array[Dictionary] = []
	var capacity := 1
	while font_size >= 9:
		var line_height: float = float(font_size + 5)
		capacity = maxi(1, int(floor(content_rect.size.y / line_height)))
		packed_rows = _pack_tower_reward_upgrade_card_rows(
			card_model,
			content_rect.size.x,
			font_size
		)
		var fits_horizontal := _tower_reward_upgrade_rows_fit_width(
			packed_rows,
			content_rect.size.x,
			font_size
		)
		if (packed_rows.size() <= capacity and fits_horizontal) or font_size == 9:
			var baseline_y: float = content_rect.position.y + float(font_size)
			for row_index in range(packed_rows.size()):
				(packed_rows[row_index] as Dictionary)["baseline"] = Vector2(
					content_rect.position.x,
					baseline_y + float(row_index) * line_height
				)
			return {
				"content_rect": content_rect,
				"font_size": font_size,
				"line_height": line_height,
				"rows": packed_rows,
				"row_capacity": capacity,
				"fits": packed_rows.size() <= capacity and fits_horizontal,
				"fits_horizontal": fits_horizontal,
				"last_baseline_y": (
					baseline_y + float(maxi(0, packed_rows.size() - 1)) * line_height
				),
			}
		font_size -= 1
	return {}


func draw_tower_reward_upgrade_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	if canvas == null:
		return false
	var cards: Array = _get_array(modal_model.get("cards", []))
	if cards.is_empty():
		return false
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	var approved_chrome_ready := _is_tower_reward_upgrade_chrome_ready()
	var layout_uses_approved_chrome := (
		str(layout.get("layout_source", "")) == "approved_imagegen_v1"
	)
	if approved_chrome_ready != layout_uses_approved_chrome:
		layout = build_tower_reward_upgrade_layout(view_size, modal_model)
	var panel_rect: Rect2 = _get_rect2(layout.get("panel_rect", Rect2()))
	if not panel_rect.has_area():
		return false
	var static_hud_lod := bool(modal_model.get("static_hud_lod", false))
	var high_refresh_lod := bool(modal_model.get("high_refresh_lod", false))
	var reduced_lod := static_hud_lod or high_refresh_lod
	_last_tower_reward_upgrade_lod_trace = "reduced-visible" if reduced_lod else "full"
	_last_tower_reward_upgrade_lod_reason = (
		"fps_cap"
		if static_hud_lod
		else ("high_refresh" if high_refresh_lod else "normal")
	)
	var card_rects: Array = _get_array(layout.get("card_rects", []))
	var upgrade_success := _get_dict(modal_model.get("upgrade_success", {}))
	var upgrade_success_active := bool(upgrade_success.get("active", false))
	var normal_card_count := 0 if upgrade_success_active else mini(cards.size(), card_rects.size())
	var transition_card_count := (
		1
		if (
			upgrade_success_active
			and not _get_dict(upgrade_success.get("display_card", {})).is_empty()
			and _get_rect2(upgrade_success.get("target_rect", Rect2())).has_area()
		)
		else 0
	)
	var current_highlight_count := 0
	var receipt_cards: Array = (
		[_get_dict(upgrade_success.get("display_card", {}))]
		if upgrade_success_active
		else cards
	)
	for receipt_card_value: Variant in receipt_cards:
		if (
			receipt_card_value is Dictionary
			and bool((receipt_card_value as Dictionary).get("is_current_level", false))
		):
			current_highlight_count += 1
	var baked_card_band_covered := (
		approved_chrome_ready
		and (
			upgrade_success_active
			or bool(layout.get("cover_baked_card_band", false))
		)
	)
	var card_shell_count := transition_card_count
	if not upgrade_success_active:
		card_shell_count = (
			normal_card_count
			if (
				not approved_chrome_ready
				or bool(layout.get("draw_card_shells", false))
			)
			else 0
		)
	var draw_mode := "compare"
	if upgrade_success_active:
		draw_mode = "transition_%s" % str(upgrade_success.get("display_stage", "current"))
	elif bool(modal_model.get("show_all_levels", false)):
		draw_mode = "show_all"
	elif not bool(modal_model.get("has_next_level", true)):
		draw_mode = "max_rank"
	_last_tower_reward_upgrade_draw_receipt = {
		"mode": draw_mode,
		"normal_card_count": normal_card_count,
		"transition_card_count": transition_card_count,
		"card_shell_count": card_shell_count,
		"baked_card_band_covered": baked_card_band_covered,
		"current_highlight_count": current_highlight_count,
		"current_owned_stamp_expected_count": current_highlight_count,
		"current_owned_stamp_draw_count": 0,
		"current_owned_stamp_approved_draw_count": 0,
		"current_owned_stamp_fallback_draw_count": 0,
		"current_owned_stamp_source": "none",
		"current_owned_stamp_rects": [],
		"current_owned_stamp_paints": [],
		"current_owned_stamp_asset_path": TOWER_REWARD_CURRENT_OWNED_STAMP_PATH,
		"current_owned_stamp_source_size": (
			_get_tower_reward_current_owned_stamp_source_size()
		),
		"current_owned_stamp_expected_source_size": TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE,
		"current_owned_stamp_asset_ready": _is_tower_reward_current_owned_stamp_ready(),
		"reduced_lod": reduced_lod,
		"current_owned_stamp_reduced_lod_visible": false,
		"muhon_waiver_feedback_expected": not str(
			upgrade_success.get("muhon_waiver_text", "")
		).is_empty(),
		"muhon_waiver_feedback_draw_count": 0,
		"muhon_waiver_feedback_reduced_lod_visible": false,
	}
	if approved_chrome_ready:
		_draw_tower_reward_upgrade_approved_modal(
			canvas,
			modal_model,
			icon_renderer,
			layout,
			reduced_lod
		)
		_draw_tower_reward_upgrade_muhon_waiver_feedback(
			canvas,
			upgrade_success,
			layout,
			reduced_lod
		)
		_last_tower_reward_upgrade_chrome_source = "approved_imagegen_v1"
		_sync_tower_reward_upgrade_success_fx(canvas, modal_model)
		return true
	RuntimePerkTraditionalChrome.draw_backdrop(
		canvas,
		view_size,
		1.0,
		_traditional_ornament_atlas_texture
	)
	_draw_tower_reward_upgrade_atmosphere(canvas, panel_rect, reduced_lod)
	RuntimePerkTraditionalChrome.draw_status_ledger(canvas, panel_rect, 1.0)
	_last_tower_reward_upgrade_chrome_source = "procedural_resource_load_fallback"
	var title := str(modal_model.get("title", ""))
	if not title.is_empty():
		var title_scale := float(layout.get("reference_scale", 1.0))
		RuntimePerkTraditionalChrome.draw_title_plaque(
			canvas,
			Rect2(
				panel_rect.position + Vector2(panel_rect.size.x * 0.22, 30.0 * title_scale),
				Vector2(panel_rect.size.x * 0.56, 78.0 * title_scale)
			),
			1.0
		)
		_draw_text_centered(
			canvas,
			title,
			panel_rect.position + Vector2(panel_rect.size.x * 0.5, 72.0 * float(layout.get("reference_scale", 1.0))),
			clampi(int(round(27.0 * float(layout.get("reference_scale", 1.0)))), 17, 30),
			Color(1.0, 225.0 / 255.0, 142.0 / 255.0)
		)
	_draw_tower_reward_modal_back_arrow(
		canvas,
		_get_rect2(layout.get("back_arrow_rect", Rect2())),
		str(modal_model.get("hover_action", "")) == "back_arrow",
		str(modal_model.get("pressed_action", "")) == "back_arrow"
	)
	if upgrade_success_active:
		var display_card := _get_dict(upgrade_success.get("display_card", {}))
		var target_rect := _get_rect2(upgrade_success.get(
			"target_rect",
			layout.get("transition_card_rect", Rect2())
		))
		if not display_card.is_empty() and target_rect.has_area():
			_draw_tower_reward_upgrade_card(
				canvas,
				display_card,
				target_rect,
				icon_renderer,
				0
			)
	else:
		for index in range(mini(cards.size(), card_rects.size())):
			if not (cards[index] is Dictionary) or not (card_rects[index] is Rect2):
				continue
			_draw_tower_reward_upgrade_card(
				canvas,
				cards[index] as Dictionary,
				card_rects[index] as Rect2,
				icon_renderer,
				index
			)
	var arrow_rect: Rect2 = _get_rect2(layout.get("arrow_rect", Rect2()))
	if arrow_rect.has_area() and not upgrade_success_active:
		_draw_tower_reward_upgrade_arrow(canvas, arrow_rect, reduced_lod)
	_draw_tower_reward_upgrade_checkbox(
		canvas,
		_get_rect2(layout.get("checkbox_rect", Rect2())),
		bool(modal_model.get("show_all_levels", false)),
		str(modal_model.get(
			"show_all_text",
			TowerRewardPickLocalization.text("upgrade_show_all")
		)),
		str(modal_model.get("hover_action", "")) == "checkbox",
		str(modal_model.get("pressed_action", "")) == "checkbox"
	)
	_draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("back_button_rect", Rect2())),
		str(modal_model.get("back_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		false,
		"",
		str(modal_model.get("hover_action", "")) == "back",
		str(modal_model.get("pressed_action", "")) == "back",
		reduced_lod
	)
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var confirm_enabled := bool(modal_model.get(
		"confirm_enabled",
		modal_model.get("can_upgrade", true)
	))
	var confirm_text := str(modal_model.get(
		"confirm_text",
		TowerRewardPickLocalization.text("upgrade_confirm")
	))
	var secondary_text := ""
	if has_next_level:
		secondary_text = str(modal_model.get(
			"cost_text",
			TowerRewardPickLocalization.text(
				"upgrade_cost",
				{"amount": maxi(0, int(modal_model.get("cost", 0)))}
			)
		))
	else:
		confirm_text = str(modal_model.get(
			"max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		))
	_draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("confirm_button_rect", Rect2())),
		confirm_text,
		confirm_enabled,
		true,
		secondary_text,
		str(modal_model.get("hover_action", "")) == "confirm",
		str(modal_model.get("pressed_action", "")) == "confirm",
		reduced_lod
	)
	_draw_tower_reward_upgrade_muhon_waiver_feedback(
		canvas,
		upgrade_success,
		layout,
		reduced_lod
	)
	_sync_tower_reward_upgrade_success_fx(canvas, modal_model)
	return true


func _draw_tower_reward_upgrade_muhon_waiver_feedback(
	canvas: CanvasItem,
	upgrade_success: Dictionary,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	var text := str(upgrade_success.get("muhon_waiver_text", "")).strip_edges()
	if text.is_empty():
		return
	var panel_rect := _get_rect2(layout.get("panel_rect", Rect2()))
	var card_band_rect := _get_rect2(layout.get("card_band_rect", Rect2()))
	if not panel_rect.has_area() or not card_band_rect.has_area():
		return
	var scale := maxf(0.001, float(layout.get("reference_scale", 1.0)))
	var ribbon_size := Vector2(
		minf(panel_rect.size.x * 0.52, 560.0 * scale),
		38.0 * scale
	)
	var ribbon_rect := Rect2(
		Vector2(
			panel_rect.get_center().x - ribbon_size.x * 0.5,
			card_band_rect.position.y - ribbon_size.y - 5.0 * scale
		),
		ribbon_size
	)
	canvas.draw_rect(ribbon_rect, Color(0.025, 0.075, 0.095, 0.94), true)
	canvas.draw_rect(ribbon_rect, Color(0.38, 0.92, 0.91, 0.92), false, maxf(1.0, 1.5 * scale))
	_draw_text_centered_fitted(
		canvas,
		text,
		ribbon_rect.get_center() + Vector2(0.0, 5.0 * scale),
		clampi(int(round(18.0 * scale)), 13, 22),
		Color(0.78, 1.0, 0.94),
		ribbon_rect.size.x - 24.0 * scale,
		12
	)
	_last_tower_reward_upgrade_draw_receipt["muhon_waiver_feedback_draw_count"] = 1
	_last_tower_reward_upgrade_draw_receipt[
		"muhon_waiver_feedback_reduced_lod_visible"
	] = reduced_lod


func _draw_tower_reward_upgrade_approved_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	var chrome_rect: Rect2 = _get_rect2(layout.get("chrome_rect", Rect2()))
	if not chrome_rect.has_area():
		return
	canvas.draw_texture_rect(
		_tower_reward_upgrade_chrome_texture,
		chrome_rect,
		false
	)
	var scale := maxf(0.001, float(layout.get("reference_scale", 1.0)))
	var origin := _get_vector2(layout.get("reference_origin", Vector2.ZERO))
	var title := str(modal_model.get("title", ""))
	if not title.is_empty():
		_draw_text_centered_fitted(
			canvas,
			title,
			origin + Vector2(768.0, 90.0) * scale,
			clampi(int(round(30.0 * scale)), 18, 34),
			Color(1.0, 225.0 / 255.0, 142.0 / 255.0),
			620.0 * scale,
			14
		)
	var upgrade_success := _get_dict(modal_model.get("upgrade_success", {}))
	var upgrade_success_active := bool(upgrade_success.get("active", false))
	if upgrade_success_active or bool(layout.get("cover_baked_card_band", false)):
		_draw_tower_reward_upgrade_dynamic_card_band(
			canvas,
			_get_rect2(layout.get("card_band_rect", Rect2())),
			reduced_lod
		)
	_draw_tower_reward_approved_back_overlay(
		canvas,
		_get_rect2(layout.get("back_arrow_rect", Rect2())),
		str(modal_model.get("hover_action", "")) == "back_arrow",
		str(modal_model.get("pressed_action", "")) == "back_arrow"
	)
	var cards: Array = _get_array(modal_model.get("cards", []))
	var card_rects: Array = _get_array(layout.get("card_rects", []))
	if upgrade_success_active:
		var display_card := _get_dict(upgrade_success.get("display_card", {}))
		var target_rect := _get_rect2(upgrade_success.get(
			"target_rect",
			layout.get("transition_card_rect", Rect2())
		))
		if not display_card.is_empty() and target_rect.has_area():
			_draw_tower_reward_upgrade_card(
				canvas,
				display_card,
				target_rect,
				icon_renderer,
				0
			)
	else:
		var draw_card_shells := bool(layout.get("draw_card_shells", false))
		for index in range(mini(cards.size(), card_rects.size())):
			if not (cards[index] is Dictionary) or not (card_rects[index] is Rect2):
				continue
			if draw_card_shells:
				_draw_tower_reward_upgrade_card(
					canvas,
					cards[index] as Dictionary,
					card_rects[index] as Rect2,
					icon_renderer,
					index
				)
			else:
				_draw_tower_reward_upgrade_card_content_only(
					canvas,
					cards[index] as Dictionary,
					card_rects[index] as Rect2,
					icon_renderer
				)
	var arrow_rect := _get_rect2(layout.get("arrow_rect", Rect2()))
	if arrow_rect.has_area() and not upgrade_success_active:
		_draw_tower_reward_upgrade_arrow(canvas, arrow_rect, reduced_lod)
	_draw_tower_reward_approved_checkbox_content(
		canvas,
		_get_rect2(layout.get("checkbox_rect", Rect2())),
		bool(modal_model.get("show_all_levels", false)),
		str(modal_model.get(
			"show_all_text",
			TowerRewardPickLocalization.text("upgrade_show_all")
		)),
		str(modal_model.get("hover_action", "")) == "checkbox",
		str(modal_model.get("pressed_action", "")) == "checkbox"
	)
	_draw_tower_reward_approved_button_content(
		canvas,
		_get_rect2(layout.get("back_button_rect", Rect2())),
		str(modal_model.get("back_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		"",
		str(modal_model.get("hover_action", "")) == "back",
		str(modal_model.get("pressed_action", "")) == "back",
		reduced_lod
	)
	var has_next_level := bool(modal_model.get(
		"has_next_level",
		modal_model.get("can_upgrade", true)
	))
	var confirm_enabled := bool(modal_model.get(
		"confirm_enabled",
		modal_model.get("can_upgrade", true)
	))
	var confirm_text := str(modal_model.get(
		"confirm_text",
		TowerRewardPickLocalization.text("upgrade_confirm")
	))
	var secondary_text := ""
	if has_next_level:
		secondary_text = str(modal_model.get(
			"cost_text",
			TowerRewardPickLocalization.text(
				"upgrade_cost",
				{"amount": maxi(0, int(modal_model.get("cost", 0)))}
			)
		))
	else:
		confirm_text = str(modal_model.get(
			"max_rank_text",
			TowerRewardPickLocalization.text("upgrade_max_rank")
		))
	_draw_tower_reward_approved_button_content(
		canvas,
		_get_rect2(layout.get("confirm_button_rect", Rect2())),
		confirm_text,
		confirm_enabled,
		secondary_text,
		str(modal_model.get("hover_action", "")) == "confirm",
		str(modal_model.get("pressed_action", "")) == "confirm",
		reduced_lod
	)


func _draw_tower_reward_upgrade_dynamic_card_band(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool
) -> void:
	if not rect.has_area():
		return
	var fill := Color(5.0 / 255.0, 13.0 / 255.0, 19.0 / 255.0, 0.985)
	canvas.draw_rect(rect.grow(5.0), fill, true)
	canvas.draw_rect(
		rect.grow(2.0),
		Color(128.0 / 255.0, 94.0 / 255.0, 47.0 / 255.0, 0.76),
		false,
		2.0
	)
	if reduced_lod:
		return
	var center_y := rect.get_center().y
	canvas.draw_line(
		Vector2(rect.position.x + 12.0, center_y),
		Vector2(rect.end.x - 12.0, center_y),
		Color(77.0 / 255.0, 133.0 / 255.0, 128.0 / 255.0, 0.12),
		1.0
	)


func _draw_tower_reward_upgrade_card_content_only(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	var choice: Dictionary = _get_dict(card_model.get("choice", card_model)).duplicate(true)
	var display_level := int(card_model.get(
		"display_level",
		card_model.get("level", choice.get("next_level", choice.get("level", 1)))
	))
	choice["next_level"] = display_level
	choice["level"] = display_level
	var compact := rect.size.y < 250.0
	if compact:
		var icon_size := clampf(minf(rect.size.x * 0.22, rect.size.y * 0.58), 36.0, 74.0)
		var icon_center := rect.position + Vector2(icon_size * 0.72, rect.size.y * 0.50)
		_draw_icon(
			canvas,
			icon_renderer,
			choice,
			Rect2(icon_center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size),
			1.0
		)
		var name_center := Vector2(
			rect.position.x + rect.size.x * 0.64,
			rect.position.y + rect.size.y * 0.35
		)
		_draw_text_centered_fitted(
			canvas,
			str(choice.get("name", "")),
			name_center,
			clampi(int(round(rect.size.x * 0.055)), 12, 24),
			Color(48.0 / 255.0, 39.0 / 255.0, 29.0 / 255.0),
			rect.size.x * 0.62,
			10
		)
		_draw_text_centered(
			canvas,
			_level_text(choice),
			Vector2(name_center.x, rect.position.y + rect.size.y * 0.56),
			clampi(int(round(rect.size.x * 0.045)), 11, 18),
			Color(112.0 / 255.0, 79.0 / 255.0, 38.0 / 255.0)
		)
	else:
		_draw_tower_reward_upgrade_card_identity(canvas, choice, rect, icon_renderer)
	if compact:
		_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)
		return
	var content_layout := build_tower_reward_upgrade_card_content_layout(card_model, rect)
	var content_rect: Rect2 = content_layout.get("content_rect", Rect2())
	var font_size := int(content_layout.get("font_size", 12))
	for row_value: Variant in _get_array(content_layout.get("rows", [])):
		var row: Dictionary = _get_dict(row_value)
		var baseline: Vector2 = row.get("baseline", Vector2.ZERO)
		var row_text := str(row.get("text", ""))
		_draw_text(
			canvas,
			"- %s" % row_text,
			baseline,
			font_size,
			Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
		)
		var delta := str(row.get("delta", ""))
		if delta.is_empty():
			continue
		var delta_width := _get_text_size(_get_font(), delta, font_size).x
		_draw_text(
			canvas,
			delta,
			Vector2(maxf(baseline.x, content_rect.end.x - delta_width), baseline.y),
			font_size,
			Color(24.0 / 255.0, 112.0 / 255.0, 61.0 / 255.0)
		)
	_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)


func _draw_tower_reward_upgrade_card_identity(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	var icon_color := _get_color(choice.get(
		"icon_color",
		Color(100.0 / 255.0, 150.0 / 255.0, 1.0)
	))
	var rarity := str(choice.get("rarity", "common"))
	var is_premium := (
		bool(choice.get("is_unique", false))
		or rarity == "legendary"
		or rarity == "mythic"
	)
	var medallion := get_card_medallion_geometry(rect)
	var icon_size := float(medallion.get("icon_size", 56.0))
	var icon_center: Vector2 = medallion.get("center", rect.get_center())
	var medallion_radius := float(medallion.get(
		"radius",
		icon_size * CARD_MEDALLION_RADIUS_RATIO
	))
	canvas.draw_circle(
		icon_center,
		medallion_radius + CARD_MEDALLION_RIM_PAD,
		Color(44.0 / 255.0, 31.0 / 255.0, 20.0 / 255.0, 0.94)
	)
	canvas.draw_circle(
		icon_center,
		medallion_radius + 1.0,
		Color(17.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, 0.96)
	)
	canvas.draw_arc(
		icon_center,
		medallion_radius + 2.0,
		0.0,
		TAU,
		32,
		Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.90),
		2.0
	)
	canvas.draw_arc(
		icon_center,
		medallion_radius - 3.0,
		0.0,
		TAU,
		32,
		Color(icon_color.r, icon_color.g, icon_color.b, 0.48),
		1.2
	)
	var icon_draw_size := icon_size * CARD_ICON_DRAW_SCALE
	_draw_icon(
		canvas,
		icon_renderer,
		choice,
		Rect2(
			icon_center - Vector2.ONE * icon_draw_size * 0.5,
			Vector2.ONE * icon_draw_size
		),
		1.0
	)
	RuntimePerkTraditionalChrome.draw_medallion_finish(
		canvas,
		icon_center,
		medallion_radius,
		bool(choice.get("is_gold_conversion", false)),
		1.0
	)
	var nameplate_h := clampf(rect.size.y * CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var nameplate_y := float(medallion.get(
		"nameplate_top",
		rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO
	))
	var nameplate := Rect2(
		Vector2(rect.position.x + 18.0, nameplate_y),
		Vector2(maxf(40.0, rect.size.x - 36.0), nameplate_h)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(
		canvas,
		nameplate,
		false,
		is_premium,
		1.0
	)
	var name_color := (
		Color(1.0, 218.0 / 255.0, 116.0 / 255.0)
		if is_premium
		else Color(235.0 / 255.0, 222.0 / 255.0, 188.0 / 255.0)
	)
	_draw_text_centered_fitted(
		canvas,
		str(choice.get("name", "")),
		nameplate.get_center() + Vector2(0.0, 1.0),
		clampi(int(round(rect.size.x * 0.072)), 13, 24),
		name_color,
		nameplate.size.x - 16.0,
		11
	)
	var rank_y := nameplate.end.y + maxf(14.0, rect.size.y * 0.045)
	_draw_text_centered(
		canvas,
		_level_text(choice),
		Vector2(rect.get_center().x, rank_y),
		clampi(int(round(rect.size.x * 0.057)), 11, 18),
		_level_color(choice, is_premium, 1.0)
	)


func _draw_tower_reward_upgrade_current_highlight(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2
) -> void:
	if not bool(card_model.get("is_current_level", false)):
		return
	var border := rect.grow(-maxf(4.0, rect.size.x * 0.018))
	# Preserve the stamp anchor while confining current-state light to the icon ring.
	var radius := minf(rect.size.x, rect.size.y) * 0.23
	var center := Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.23)
	canvas.draw_circle(center, radius, Color(1.0, 0.82, 0.36, 0.16))
	var stamp_receipt := _paint_tower_reward_current_owned_stamp(canvas, rect, border)
	if bool(stamp_receipt.get("drawn", false)):
		_record_tower_reward_current_owned_stamp_draw(stamp_receipt)


func _paint_tower_reward_current_owned_stamp(
	canvas: CanvasItem,
	card_rect: Rect2,
	border: Rect2
) -> Dictionary:
	var stamp_size := clampf(card_rect.size.x * 0.125, 26.0, 36.0)
	stamp_size = minf(stamp_size, minf(border.size.x, border.size.y))
	var stamp_half := stamp_size * 0.5
	var seal_center := border.position + Vector2(border.size.x * 0.10, border.size.y * 0.075)
	seal_center.x = clampf(
		seal_center.x,
		border.position.x + stamp_half + 2.0,
		border.end.x - stamp_half - 2.0
	)
	seal_center.y = clampf(
		seal_center.y,
		border.position.y + stamp_half + 2.0,
		border.end.y - stamp_half - 2.0
	)
	var stamp_rect := Rect2(
		seal_center - Vector2.ONE * stamp_half,
		Vector2.ONE * stamp_size
	)
	if _is_tower_reward_current_owned_stamp_ready():
		canvas.draw_texture_rect(
			_tower_reward_current_owned_stamp_texture,
			stamp_rect,
			false
		)
		return {
			"drawn": true,
			"source": "approved_imagegen_v1",
			"rect": stamp_rect,
			"card_rect": card_rect,
			"border_rect": border,
			"contained": border.grow(0.01).encloses(stamp_rect),
		}
	var seal_radius := clampf(card_rect.size.x * 0.026, 4.0, 9.0)
	canvas.draw_circle(seal_center, seal_radius + 3.0, Color(20.0 / 255.0, 39.0 / 255.0, 43.0 / 255.0, 0.94))
	canvas.draw_circle(seal_center, seal_radius, Color(1.0, 211.0 / 255.0, 101.0 / 255.0, 0.96))
	var fallback_rect := Rect2(
		seal_center - Vector2.ONE * (seal_radius + 3.0),
		Vector2.ONE * (seal_radius + 3.0) * 2.0
	)
	return {
		"drawn": true,
		"source": "procedural_fallback",
		"rect": fallback_rect,
		"card_rect": card_rect,
		"border_rect": border,
		"contained": border.grow(0.01).encloses(fallback_rect),
	}


func _record_tower_reward_current_owned_stamp_draw(stamp_receipt: Dictionary) -> void:
	if _last_tower_reward_upgrade_draw_receipt.is_empty():
		return
	var source := str(stamp_receipt.get("source", "none"))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_draw_count"] = (
		int(_last_tower_reward_upgrade_draw_receipt.get(
			"current_owned_stamp_draw_count",
			0
		)) + 1
	)
	if source == "approved_imagegen_v1":
		_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_approved_draw_count"] = (
			int(_last_tower_reward_upgrade_draw_receipt.get(
				"current_owned_stamp_approved_draw_count",
				0
			)) + 1
		)
	elif source == "procedural_fallback":
		_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_fallback_draw_count"] = (
			int(_last_tower_reward_upgrade_draw_receipt.get(
				"current_owned_stamp_fallback_draw_count",
				0
			)) + 1
		)
	var previous_source := str(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_source",
		"none"
	))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_source"] = (
		source
		if previous_source in ["none", source]
		else "mixed"
	)
	var stamp_rects: Array = _get_array(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_rects",
		[]
	))
	stamp_rects.append(_get_rect2(stamp_receipt.get("rect", Rect2())))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_rects"] = stamp_rects
	var stamp_paints: Array = _get_array(_last_tower_reward_upgrade_draw_receipt.get(
		"current_owned_stamp_paints",
		[]
	))
	stamp_paints.append(stamp_receipt.duplicate(true))
	_last_tower_reward_upgrade_draw_receipt["current_owned_stamp_paints"] = stamp_paints
	if bool(_last_tower_reward_upgrade_draw_receipt.get("reduced_lod", false)):
		_last_tower_reward_upgrade_draw_receipt[
			"current_owned_stamp_reduced_lod_visible"
		] = true


func _draw_tower_reward_approved_back_overlay(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool,
	pressed: bool
) -> void:
	if not rect.has_area() or not (hovered or pressed):
		return
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.46
	canvas.draw_circle(
		center,
		radius,
		Color(0.20, 0.86, 0.80, 0.10 if hovered and not pressed else 0.18)
	)
	canvas.draw_arc(center, radius, 0.0, TAU, 36, Color(0.42, 0.96, 0.88, 0.72), 2.0)


func _draw_tower_reward_approved_checkbox_content(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool,
	pressed: bool
) -> void:
	if not rect.has_area():
		return
	if hovered or pressed:
		canvas.draw_rect(
			rect.grow(3.0),
			Color(0.18, 0.78, 0.72, 0.08 if hovered and not pressed else 0.14),
			true
		)
	var box_size := minf(rect.size.y * 0.68, 32.0)
	var box := Rect2(
		Vector2(rect.position.x, rect.get_center().y - box_size * 0.5),
		Vector2.ONE * box_size
	)
	if checked:
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.18, box.size.y * 0.54),
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			box.position + Vector2(box.size.x * 0.84, box.size.y * 0.18),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
	_draw_text_fitted(
		canvas,
		label,
		Vector2(box.end.x + 12.0, rect.get_center().y + 7.0),
		clampi(int(round(rect.size.y * 0.34)), 12, 22),
		Color(235.0 / 255.0, 219.0 / 255.0, 178.0 / 255.0),
		maxf(1.0, rect.end.x - box.end.x - 12.0),
		10
	)


func _draw_tower_reward_approved_button_content(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	secondary: String,
	hovered: bool,
	pressed: bool,
	reduced_lod: bool
) -> void:
	if not rect.has_area():
		return
	var overlay_rect := rect.grow(-6.0 if pressed else -3.0)
	if hovered and enabled:
		canvas.draw_rect(
			overlay_rect,
			Color(0.35, 0.96, 0.86, 0.08 if reduced_lod else 0.13),
			true
		)
	elif pressed and enabled:
		canvas.draw_rect(overlay_rect, Color(0.01, 0.03, 0.04, 0.24), true)
	elif not enabled:
		canvas.draw_rect(overlay_rect, Color(0.02, 0.03, 0.04, 0.38), true)
	var label_center := rect.get_center() + Vector2(0.0, -7.0 if not secondary.is_empty() else 1.0)
	_draw_text_centered_fitted(
		canvas,
		label,
		label_center,
		clampi(int(round(rect.size.y * 0.27)), 13, 25),
		Color(247.0 / 255.0, 234.0 / 255.0, 198.0 / 255.0, 1.0 if enabled else 0.55),
		rect.size.x - 32.0,
		11
	)
	if not secondary.is_empty():
		_draw_text_centered_fitted(
			canvas,
			secondary,
			rect.get_center() + Vector2(0.0, rect.size.y * 0.22),
			clampi(int(round(rect.size.y * 0.15)), 9, 14),
			Color(230.0 / 255.0, 205.0 / 255.0, 143.0 / 255.0, 0.92),
			rect.size.x - 30.0,
			8
		)


func _sync_tower_reward_upgrade_success_fx(
	canvas: CanvasItem,
	modal_model: Dictionary
) -> void:
	var success_value: Variant = modal_model.get("upgrade_success", {})
	var success_model: Dictionary = (
		success_value as Dictionary
		if success_value is Dictionary
		else {}
	)
	if success_model.is_empty() or not bool(success_model.get("active", false)):
		reset_tower_reward_upgrade_success_fx()
		return
	_ensure_tower_reward_upgrade_success_fx_host()
	if (
		_tower_reward_upgrade_success_fx_host.get_parent() == null
		and not _tower_reward_upgrade_success_host_attachment_pending
	):
		_tower_reward_upgrade_success_host_attachment_pending = true
		canvas.call_deferred("add_child", _tower_reward_upgrade_success_fx_host)
	_tower_reward_upgrade_success_fx_host.call("sync_effect", success_model)


func _ensure_tower_reward_upgrade_success_fx_host() -> void:
	if (
		_tower_reward_upgrade_success_fx_host != null
		and is_instance_valid(_tower_reward_upgrade_success_fx_host)
	):
		return
	_tower_reward_upgrade_success_fx_host = TowerRewardUpgradeSuccessFxHost.new()
	_tower_reward_upgrade_success_host_attachment_pending = false


func _draw_tower_reward_upgrade_atmosphere(
	canvas: CanvasItem,
	panel_rect: Rect2,
	reduced_lod: bool
) -> void:
	var mist_count := 2 if reduced_lod else 5
	for mist_index in range(mist_count):
		var ratio := (float(mist_index) + 0.5) / float(mist_count)
		var mist_y := panel_rect.position.y + panel_rect.size.y * (0.18 + ratio * 0.62)
		var half_width := panel_rect.size.x * (0.22 + 0.055 * float(mist_index % 3))
		canvas.draw_line(
			Vector2(panel_rect.get_center().x - half_width, mist_y),
			Vector2(panel_rect.get_center().x + half_width, mist_y + 5.0),
			Color(0.46, 0.73, 0.76, 0.025 if reduced_lod else 0.045),
			12.0 if reduced_lod else 18.0
		)
	var star_count := 4 if reduced_lod else 10
	for star_index in range(star_count):
		var side := -1.0 if star_index % 2 == 0 else 1.0
		var tier := float(star_index / 2)
		var center := panel_rect.get_center() + Vector2(
			side * (panel_rect.size.x * 0.42 - fmod(tier * 19.0, 48.0)),
			-panel_rect.size.y * 0.34 + tier * 48.0
		)
		var radius := 2.0 + float(star_index % 3)
		canvas.draw_line(center - Vector2(radius, 0.0), center + Vector2(radius, 0.0), Color(1.0, 0.78, 0.35, 0.42), 1.0)
		canvas.draw_line(center - Vector2(0.0, radius), center + Vector2(0.0, radius), Color(1.0, 0.91, 0.62, 0.52), 1.0)


func draw_tower_reward_mugong_swap_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	if canvas == null:
		return false
	var candidates: Array = _get_array(modal_model.get("candidates", []))
	if candidates.is_empty():
		return false
	var layout: Dictionary = _get_dict(modal_model.get("layout", {}))
	if layout.is_empty():
		layout = build_tower_reward_mugong_swap_layout(view_size, modal_model)
	var panel_rect: Rect2 = _get_rect2(layout.get("panel_rect", Rect2()))
	if not panel_rect.has_area():
		return false
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 12.0 / 255.0, 0.78))
	RuntimePerkTraditionalChrome.draw_status_ledger(canvas, panel_rect, 1.0)
	var scale: float = float(layout.get("scale", 1.0))
	_draw_text_centered(
		canvas,
		str(modal_model.get(
			"title",
			TowerRewardPickLocalization.text("mugong_swap_title")
		)),
		_get_vector2(layout.get("title_pos", panel_rect.get_center())),
		clampi(int(round(24.0 * scale)), 16, 27),
		Color(1.0, 225.0 / 255.0, 125.0 / 255.0)
	)
	var new_name := str(modal_model.get("new_name", ""))
	_draw_text_centered(
		canvas,
		str(modal_model.get(
			"new_label",
			TowerRewardPickLocalization.text("mugong_swap_new_label", {"name": new_name})
		)),
		_get_vector2(layout.get("new_skill_pos", panel_rect.get_center())),
		clampi(int(round(15.0 * scale)), 11, 17),
		Color(210.0 / 255.0, 225.0 / 255.0, 240.0 / 255.0)
	)
	var selected_index: int = clampi(
		int(modal_model.get("selected_index", 0)),
		0,
		candidates.size() - 1
	)
	var option_rects: Array = _get_array(layout.get("option_rects", []))
	for index in range(mini(candidates.size(), option_rects.size())):
		if not (candidates[index] is Dictionary) or not (option_rects[index] is Rect2):
			continue
		_draw_tower_reward_mugong_swap_option(
			canvas,
			candidates[index] as Dictionary,
			option_rects[index] as Rect2,
			index == selected_index,
			icon_renderer
		)
	_draw_text_centered(
		canvas,
		str(modal_model.get(
			"hint_text",
			TowerRewardPickLocalization.text("mugong_swap_hint")
		)),
		_get_vector2(layout.get("hint_pos", panel_rect.end - Vector2(panel_rect.size.x * 0.5, 58.0))),
		clampi(int(round(13.0 * scale)), 10, 15),
		Color(170.0 / 255.0, 180.0 / 255.0, 210.0 / 255.0)
	)
	_draw_tower_reward_modal_button(
		canvas,
		_get_rect2(layout.get("cancel_rect", Rect2())),
		str(modal_model.get("cancel_text", TowerRewardPickLocalization.text("upgrade_back"))),
		true,
		false
	)
	return true


func _draw_tower_reward_inline_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> void:
	match str(modal_model.get("kind", "")):
		"upgrade":
			draw_tower_reward_upgrade_modal(canvas, modal_model, icon_renderer, view_size)
		"mugong_replace", "mugong_swap":
			draw_tower_reward_mugong_swap_modal(canvas, modal_model, icon_renderer, view_size)


func _tower_reward_upgrade_stat_segments(text: String) -> Array[String]:
	var normalized := text.replace("\r\n", "\n").replace("\r", "\n")
	var result: Array[String] = []
	for line_value: Variant in normalized.split("\n", false):
		for segment_value: Variant in str(line_value).split(",", false):
			var segment := str(segment_value).strip_edges()
			if not segment.is_empty():
				result.append(segment)
	return result


func _tower_reward_numeric_delta_labels(
	previous_text: String,
	current_text: String
) -> Array[String]:
	var previous_tokens: Array[Dictionary] = RuntimePerkDescriptionEmphasis.numeric_tokens(
		previous_text
	)
	var current_tokens: Array[Dictionary] = RuntimePerkDescriptionEmphasis.numeric_tokens(
		current_text
	)
	var labels: Array[String] = []
	for token_index in range(mini(previous_tokens.size(), current_tokens.size())):
		var previous_token: Dictionary = previous_tokens[token_index]
		var current_token: Dictionary = current_tokens[token_index]
		if str(previous_token.get("unit_key", "")) != str(current_token.get("unit_key", "")):
			continue
		var delta := absf(
			float(current_token.get("value", 0.0))
			- float(previous_token.get("value", 0.0))
		)
		if delta <= 0.0001:
			continue
		labels.append("(▲%s%s)" % [
			_tower_reward_delta_number(delta),
			str(current_token.get("unit", "")),
		])
	return labels


func _tower_reward_delta_number(delta: float) -> String:
	if is_equal_approx(delta, round(delta)):
		return str(int(round(delta)))
	return ("%.2f" % delta).trim_suffix("0").trim_suffix(".")


func _pack_tower_reward_upgrade_card_rows(
	card_model: Dictionary,
	max_width: float,
	font_size: int
) -> Array[Dictionary]:
	var source_rows: Array = _get_array(card_model.get("stat_rows", []))
	if source_rows.is_empty():
		var choice: Dictionary = _get_dict(card_model.get("choice", card_model))
		var description := str(card_model.get(
			"description",
			choice.get("description", "")
		))
		var previous_description := str(card_model.get("previous_description", ""))
		if not previous_description.is_empty():
			source_rows = build_tower_reward_upgrade_stat_rows(
				previous_description,
				description
			)
		else:
			for segment: String in _tower_reward_upgrade_stat_segments(description):
				source_rows.append({"text": segment, "delta": ""})
	var packed: Array[Dictionary] = []
	for source_value: Variant in source_rows:
		var source: Dictionary = _get_dict(source_value)
		var text := str(source.get("text", "")).strip_edges()
		var delta := str(source.get("delta", "")).strip_edges()
		if text.is_empty() and delta.is_empty():
			continue
		var prefix_width := _get_text_size(_get_font(), "• ", font_size).x
		var delta_width := _get_text_size(_get_font(), delta, font_size).x
		var delta_gap := (
			_get_text_size(_get_font(), "  ", font_size).x
			if not delta.is_empty()
			else 0.0
		)
		var text_width := maxf(
			1.0,
			max_width - prefix_width - delta_width - delta_gap
		)
		var wrapped: Array = _wrap_text_px(text, font_size, text_width, 12)
		if wrapped.is_empty() and not text.is_empty():
			wrapped.append(text)
		for line_index in range(wrapped.size()):
			packed.append({
				"text": str(wrapped[line_index]),
				"delta": delta if line_index == wrapped.size() - 1 else "",
			})
		if wrapped.is_empty() and not delta.is_empty():
			packed.append({"text": "", "delta": delta})
	return packed


func _tower_reward_upgrade_rows_fit_width(
	rows: Array[Dictionary],
	max_width: float,
	font_size: int
) -> bool:
	var font := _get_font()
	for row: Dictionary in rows:
		var line := "• %s" % str(row.get("text", ""))
		var delta := str(row.get("delta", ""))
		if not delta.is_empty():
			line += "  %s" % delta
		if _get_text_size(font, line, font_size).x > max_width + 0.5:
			return false
	return true


func _draw_tower_reward_upgrade_card(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	paper_variant: int
) -> void:
	var choice: Dictionary = _get_dict(card_model.get("choice", card_model)).duplicate(true)
	var display_level: int = int(card_model.get(
		"display_level",
		card_model.get("level", choice.get("next_level", choice.get("level", 1)))
	))
	choice["next_level"] = display_level
	choice["level"] = display_level
	var role := str(card_model.get("role", "level"))
	var cool_tone: bool = role == "next" or bool(card_model.get("cool_tone", false))
	_draw_card(canvas, choice, rect, false, 1.0, icon_renderer, 0.0, paper_variant)
	if cool_tone:
		canvas.draw_rect(
			rect.grow(-7.0),
			Color(120.0 / 255.0, 195.0 / 255.0, 220.0 / 255.0, 0.12),
			true
		)
		canvas.draw_rect(
			rect.grow(-5.0),
			Color(112.0 / 255.0, 196.0 / 255.0, 225.0 / 255.0, 0.88),
			false,
			2.0
		)
	var content_layout := build_tower_reward_upgrade_card_content_layout(card_model, rect)
	var content_rect: Rect2 = content_layout.get("content_rect", Rect2())
	var font_size: int = int(content_layout.get("font_size", 12))
	var text_color := (
		Color(22.0 / 255.0, 54.0 / 255.0, 65.0 / 255.0)
		if cool_tone
		else Color(50.0 / 255.0, 42.0 / 255.0, 34.0 / 255.0)
	)
	for row_value: Variant in _get_array(content_layout.get("rows", [])):
		var row: Dictionary = _get_dict(row_value)
		var baseline: Vector2 = row.get("baseline", Vector2.ZERO)
		var row_text := str(row.get("text", ""))
		_draw_text(canvas, "• %s" % row_text, baseline, font_size, text_color)
		var delta := str(row.get("delta", ""))
		if delta.is_empty():
			continue
		var delta_width := _get_text_size(_get_font(), delta, font_size).x
		_draw_text(
			canvas,
			delta,
			Vector2(maxf(baseline.x, content_rect.end.x - delta_width), baseline.y),
			font_size,
			Color(24.0 / 255.0, 112.0 / 255.0, 61.0 / 255.0)
		)
	_draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)


func _draw_tower_reward_upgrade_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool = false
) -> void:
	var center := rect.get_center()
	var pulse := 0.55 if reduced_lod else 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.007)
	var color := Color(1.0, 194.0 / 255.0, 62.0 / 255.0, 0.82 + 0.18 * pulse)
	var tail_left := Vector2(rect.position.x, center.y)
	var head_base_x: float = rect.position.x + rect.size.x * 0.56
	canvas.draw_line(tail_left, Vector2(head_base_x, center.y), color, maxf(3.0, rect.size.y * 0.09))
	var points := PackedVector2Array([
		Vector2(head_base_x, rect.position.y + rect.size.y * 0.18),
		Vector2(rect.end.x, center.y),
		Vector2(head_base_x, rect.end.y - rect.size.y * 0.18),
	])
	canvas.draw_colored_polygon(points, color)


func _draw_tower_reward_upgrade_checkbox(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	if not rect.has_area():
		return
	var box_size: float = minf(rect.size.y * 0.52, 28.0)
	var box := Rect2(
		Vector2(rect.position.x, rect.get_center().y - box_size * 0.5),
		Vector2.ONE * box_size
	)
	if pressed:
		box = box.grow(-2.0)
	var box_fill := Color(8.0 / 255.0, 16.0 / 255.0, 25.0 / 255.0, 0.94)
	if hovered:
		box_fill = Color(20.0 / 255.0, 55.0 / 255.0, 61.0 / 255.0, 0.98)
	canvas.draw_rect(box.grow(3.0) if hovered and not pressed else box, Color(0.35, 0.86, 0.82, 0.13), true)
	canvas.draw_rect(box, box_fill)
	canvas.draw_rect(box, Color(1.0, 211.0 / 255.0, 101.0 / 255.0, 1.0 if hovered else 0.90), false, 2.5 if hovered else 2.0)
	if checked:
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.18, box.size.y * 0.54),
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
		canvas.draw_line(
			box.position + Vector2(box.size.x * 0.42, box.size.y * 0.80),
			box.position + Vector2(box.size.x * 0.84, box.size.y * 0.18),
			Color(1.0, 224.0 / 255.0, 132.0 / 255.0),
			3.0
		)
	_draw_text_fitted(
		canvas,
		label,
		Vector2(box.end.x + 12.0, rect.get_center().y + 7.0),
		clampi(int(round(rect.size.y * 0.34)), 12, 22),
		Color(235.0 / 255.0, 219.0 / 255.0, 178.0 / 255.0),
		maxf(1.0, rect.end.x - box.end.x - 12.0),
		10
	)


func _draw_tower_reward_modal_back_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	if not rect.has_area():
		return
	var center := rect.get_center() + (Vector2(0.0, 2.0) if pressed else Vector2.ZERO)
	var radius: float = minf(rect.size.x, rect.size.y) * (0.37 if pressed else 0.42)
	if hovered:
		canvas.draw_circle(center, radius + 7.0, Color(0.32, 0.86, 0.82, 0.15))
	canvas.draw_circle(center, radius, Color(16.0 / 255.0, 45.0 / 255.0, 52.0 / 255.0, 0.98) if hovered else Color(12.0 / 255.0, 22.0 / 255.0, 31.0 / 255.0, 0.97))
	canvas.draw_arc(center, radius, 0.0, TAU, 32, Color(1.0, 207.0 / 255.0, 96.0 / 255.0, 1.0 if hovered else 0.95), 3.0 if hovered else 2.0)
	var left := center - Vector2(radius * 0.50, 0.0)
	var right := center + Vector2(radius * 0.43, 0.0)
	canvas.draw_line(left, right, Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)
	canvas.draw_line(left, center - Vector2(radius * 0.12, radius * 0.36), Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)
	canvas.draw_line(left, center + Vector2(-radius * 0.12, radius * 0.36), Color(1.0, 232.0 / 255.0, 177.0 / 255.0), 4.0)


func _draw_tower_reward_modal_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	secondary: String = "",
	hovered: bool = false,
	pressed: bool = false,
	reduced_lod: bool = false
) -> void:
	draw_hwangyeok_unified_button(
		canvas,
		rect,
		label,
		enabled,
		primary,
		secondary,
		hovered,
		pressed,
		reduced_lod
	)


func draw_hwangyeok_unified_button(
	canvas: CanvasItem,
	rect: Rect2,
	label: String,
	enabled: bool,
	primary: bool,
	secondary: String = "",
	hovered: bool = false,
	pressed: bool = false,
	reduced_lod: bool = false
) -> Dictionary:
	if not rect.has_area():
		return {}
	var chrome_receipt: Dictionary = _hwangyeok_unified_button_drawer.draw_chrome(
		canvas,
		rect,
		enabled,
		primary,
		hovered,
		pressed,
		reduced_lod
	)
	var label_rect := _get_rect2(chrome_receipt.get("label_rect", Rect2()))
	if not label_rect.has_area():
		label_rect = Rect2(
			rect.position + Vector2(34.0, 7.0),
			Vector2(maxf(0.0, rect.size.x - 68.0), maxf(0.0, rect.size.y - 14.0))
		)
		if pressed and enabled:
			label_rect.position += Vector2(0.0, 2.0)
	var press_offset_y := label_rect.get_center().y - rect.get_center().y
	var label_font_size := clampi(int(round(rect.size.y * 0.31)), 13, 25)
	var label_min_font_size := 11
	var secondary_font_size := 0
	var secondary_min_font_size := 0
	var label_center := Vector2(label_rect.get_center().x, rect.get_center().y + press_offset_y)
	var secondary_center := label_center
	var two_line_vertical_gap := 0.0
	var label_max_width := maxf(20.0, label_rect.size.x)
	var label_fit: Dictionary = {}
	var secondary_fit: Dictionary = {}
	if not secondary.is_empty():
		# Fit and place both baselines from real font ascent/descent inside the
		# measured ornament-safe rect. At the 420x560 contract that rect is only
		# about 91x19, so full-hit-rect percentages can look separated while still
		# clipping the approved frame's safe center.
		label_font_size = clampi(int(round(rect.size.y * 0.27)), 10, 25)
		label_min_font_size = 7
		secondary_font_size = clampi(int(round(rect.size.y * 0.15)), 7, 14)
		secondary_min_font_size = 5
		var pair_fit := _fit_live_button_text_pair(
			label,
			secondary,
			label_font_size,
			label_min_font_size,
			secondary_font_size,
			secondary_min_font_size,
			label_max_width,
			label_rect.size.y
		)
		label_fit = _get_dict(pair_fit.get("label_fit", {}))
		secondary_fit = _get_dict(pair_fit.get("secondary_fit", {}))
		label_font_size = int(label_fit.get("font_size", label_font_size))
		secondary_font_size = int(secondary_fit.get(
			"font_size",
			secondary_font_size
		))
		var requested_gap := float(pair_fit.get("vertical_gap", 0.0))
		var label_line_height := _live_button_fit_line_height(label_fit)
		var secondary_line_height := _live_button_fit_line_height(secondary_fit)
		var block_height := label_line_height + requested_gap + secondary_line_height
		var block_top := label_rect.position.y + maxf(
			0.0,
			(label_rect.size.y - block_height) * 0.5
		)
		var label_baseline := block_top + float(label_fit.get("ascent", 0.0))
		var secondary_baseline := (
			block_top
			+ label_line_height
			+ requested_gap
			+ float(secondary_fit.get("ascent", 0.0))
		)
		label_center.y = label_baseline - float(label_fit.get(
			"measured_height",
			0.0
		)) * 0.35
		secondary_center = Vector2(
			label_rect.get_center().x,
			secondary_baseline - float(secondary_fit.get(
				"measured_height",
				0.0
			)) * 0.35
		)
	else:
		label_fit = _get_live_button_text_fit(
			label,
			label_font_size,
			label_min_font_size,
			label_max_width
		)
		label_font_size = int(label_fit.get("font_size", label_font_size))
	var label_draw_bounds := _live_button_text_draw_bounds(label_fit, label_center)
	var secondary_draw_bounds := Rect2()
	if not secondary.is_empty():
		secondary_draw_bounds = _live_button_text_draw_bounds(
			secondary_fit,
			secondary_center
		)
		two_line_vertical_gap = secondary_draw_bounds.position.y - label_draw_bounds.end.y
	_draw_text_centered_fitted(
		canvas,
		label,
		label_center,
		label_font_size,
		Color(247.0 / 255.0, 234.0 / 255.0, 198.0 / 255.0, 1.0 if enabled else 0.55),
		label_max_width,
		label_min_font_size
	)
	if not secondary.is_empty():
		_draw_text_centered_fitted(
			canvas,
			secondary,
			secondary_center,
			secondary_font_size,
			Color(230.0 / 255.0, 205.0 / 255.0, 143.0 / 255.0, 0.92),
			label_max_width,
			secondary_min_font_size
		)
	chrome_receipt["label"] = label
	chrome_receipt["secondary"] = secondary
	chrome_receipt["live_text"] = true
	chrome_receipt["label_center"] = label_center
	chrome_receipt["label_font_size"] = label_font_size
	chrome_receipt["secondary_center"] = secondary_center
	chrome_receipt["secondary_font_size"] = secondary_font_size
	chrome_receipt["label_fit"] = label_fit
	chrome_receipt["secondary_fit"] = secondary_fit
	chrome_receipt["label_max_width"] = label_max_width
	chrome_receipt["label_draw_bounds"] = label_draw_bounds
	chrome_receipt["secondary_draw_bounds"] = secondary_draw_bounds
	chrome_receipt["label_safe_vertical_contained"] = (
		label_rect.grow(0.01).encloses(label_draw_bounds)
		and (
			secondary.is_empty()
			or label_rect.grow(0.01).encloses(secondary_draw_bounds)
		)
	)
	chrome_receipt["two_line_vertical_gap"] = two_line_vertical_gap
	chrome_receipt["two_line_overlap_free"] = (
		secondary.is_empty() or two_line_vertical_gap >= -0.01
	)
	return chrome_receipt


func _get_live_button_text_fit(
	text: String,
	font_size: int,
	min_font_size: int,
	max_width: float
) -> Dictionary:
	var translated_text := LanguageSettings.translate_text(text)
	var font := _get_font()
	if font == null or translated_text.is_empty() or max_width <= 0.0:
		return {
			"source_text": text,
			"translated_text": translated_text,
			"text": "",
			"font_size": font_size,
			"width": 0.0,
			"measured_height": 0.0,
			"ascent": 0.0,
			"descent": 0.0,
			"max_width": max_width,
			"ellipsized": false,
		}
	var fit := _get_fitted_text(
		font,
		translated_text,
		font_size,
		min_font_size,
		max_width
	)
	var fitted_text := str(fit.get("text", ""))
	var fitted_font_size := int(fit.get("font_size", font_size))
	var measured_size := _get_text_size(font, fitted_text, fitted_font_size)
	return {
		"source_text": text,
		"translated_text": translated_text,
		"text": fitted_text,
		"font_size": fitted_font_size,
		"width": measured_size.x,
		"measured_height": measured_size.y,
		"ascent": font.get_ascent(fitted_font_size),
		"descent": font.get_descent(fitted_font_size),
		"max_width": max_width,
		"ellipsized": fitted_text != translated_text,
	}


func _fit_live_button_text_pair(
	label: String,
	secondary: String,
	label_font_size: int,
	label_min_font_size: int,
	secondary_font_size: int,
	secondary_min_font_size: int,
	max_width: float,
	max_height: float
) -> Dictionary:
	var requested_label_size := label_font_size
	var requested_secondary_size := secondary_font_size
	var vertical_gap := minf(2.0, maxf(1.0, max_height * 0.08))
	var label_fit: Dictionary = {}
	var secondary_fit: Dictionary = {}
	for _attempt in range(32):
		label_fit = _get_live_button_text_fit(
			label,
			requested_label_size,
			label_min_font_size,
			max_width
		)
		secondary_fit = _get_live_button_text_fit(
			secondary,
			requested_secondary_size,
			secondary_min_font_size,
			max_width
		)
		var line_height := (
			_live_button_fit_line_height(label_fit)
			+ _live_button_fit_line_height(secondary_fit)
		)
		if line_height + vertical_gap <= max_height + 0.01:
			break
		var fitted_label_size := int(label_fit.get(
			"font_size",
			requested_label_size
		))
		var fitted_secondary_size := int(secondary_fit.get(
			"font_size",
			requested_secondary_size
		))
		var label_room := fitted_label_size - label_min_font_size
		var secondary_room := fitted_secondary_size - secondary_min_font_size
		if label_room > 0 and label_room >= secondary_room:
			requested_label_size = fitted_label_size - 1
		elif secondary_room > 0:
			requested_secondary_size = fitted_secondary_size - 1
		else:
			vertical_gap = maxf(0.0, max_height - line_height)
			break
	return {
		"label_fit": label_fit,
		"secondary_fit": secondary_fit,
		"vertical_gap": vertical_gap,
	}


func _live_button_fit_line_height(fit: Dictionary) -> float:
	return maxf(
		0.0,
		float(fit.get("ascent", 0.0)) + float(fit.get("descent", 0.0))
	)


func _live_button_text_draw_bounds(fit: Dictionary, center: Vector2) -> Rect2:
	var width := maxf(0.0, float(fit.get("width", 0.0)))
	var measured_height := maxf(0.0, float(fit.get("measured_height", 0.0)))
	var ascent := maxf(0.0, float(fit.get("ascent", 0.0)))
	var descent := maxf(0.0, float(fit.get("descent", 0.0)))
	var baseline_y := center.y + measured_height * 0.35
	return Rect2(
		Vector2(center.x - width * 0.5, baseline_y - ascent),
		Vector2(width, ascent + descent)
	)


func _draw_tower_reward_mugong_swap_option(
	canvas: CanvasItem,
	candidate_model: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object
) -> void:
	var entry: Dictionary = _get_dict(
		candidate_model.get("entry", candidate_model)
	).duplicate(true)
	var draw_id := str(candidate_model.get(
		"draw_key",
		entry.get("id", entry.get("_draw_id", ""))
	))
	entry["id"] = draw_id
	var locked := bool(candidate_model.get("locked", false))
	var pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.006)
	if selected and not locked:
		canvas.draw_rect(
			rect.grow(6.0),
			Color(1.0, 190.0 / 255.0, 80.0 / 255.0, 0.18 + 0.10 * pulse),
			false,
			2.0
		)
	canvas.draw_rect(rect, Color(24.0 / 255.0, 31.0 / 255.0, 46.0 / 255.0, 0.96))
	var border_color := Color(1.0, 205.0 / 255.0, 90.0 / 255.0, 0.90 if selected else 0.42)
	if locked:
		border_color = Color(150.0 / 255.0, 150.0 / 255.0, 160.0 / 255.0, 0.70 if selected else 0.35)
	canvas.draw_rect(rect, border_color, false, 2.0 if selected else 1.2)
	var content_layout := build_unlock_swap_option_content_layout(rect)
	var icon_rect: Rect2 = _get_rect2(content_layout.get("icon_rect", Rect2()))
	canvas.draw_rect(icon_rect, Color(10.0 / 255.0, 14.0 / 255.0, 24.0 / 255.0, 0.88))
	_draw_icon(canvas, icon_renderer, entry, icon_rect.grow(-4.0), 1.0)
	var label := str(candidate_model.get("name", entry.get("name", draw_id)))
	var rank_text := str(candidate_model.get(
		"rank_text",
		entry.get("_level_text", "")
	))
	if not rank_text.is_empty() and not locked:
		label = "%s  %s" % [label, rank_text]
	var label_layout := build_tower_reward_mugong_swap_label_layout(candidate_model, rect)
	var label_center: Vector2 = _get_vector2(label_layout.get("label_center", rect.get_center()))
	var label_font_size := int(label_layout.get("label_font_size", 14))
	var label_font: Font = _get_font()
	if label_font != null:
		# 라벨 자리는 가운데 앵커다. 왼쪽 정렬로 그리면 이름이 카드 중앙에서
		# 시작해 오른쪽 테두리 밖으로 넘친다(형제 unlock_swap_chrome_drawer 와 동일).
		var fit: Dictionary = _get_fitted_text(
			label_font,
			LanguageSettings.translate_text(label),
			label_font_size,
			10,
			float(label_layout.get("name_max_width", rect.size.x - 24.0))
		)
		var fitted_text := str(fit.get("text", ""))
		if not fitted_text.is_empty():
			var fitted_size := int(fit.get("font_size", label_font_size))
			var measured: Vector2 = _get_text_size(label_font, fitted_text, fitted_size)
			canvas.draw_string(
				label_font,
				Vector2(label_center.x - measured.x * 0.5, label_center.y),
				fitted_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				fitted_size,
				Color(0.66, 0.68, 0.74) if locked else Color(0.94, 0.97, 1.0)
			)
	if locked:
		# 잠금 칸: 아이콘·이름은 읽히되 선택 가능한 칸과 구분되도록 어둡게 덮고,
		# "교체 불가" 배지는 그 위에 통째로 얹는다(말줄임 없음).
		canvas.draw_rect(rect, Color(6.0 / 255.0, 8.0 / 255.0, 14.0 / 255.0, 0.48))
		var tag_rect: Rect2 = _get_rect2(label_layout.get("tag_rect", Rect2()))
		var locked_tag := str(label_layout.get("tag_text", ""))
		if tag_rect.has_area() and not locked_tag.is_empty():
			canvas.draw_rect(tag_rect, Color(10.0 / 255.0, 12.0 / 255.0, 20.0 / 255.0, 0.92))
			canvas.draw_rect(tag_rect, Color(0.86, 0.72, 0.42, 0.55), false, 1.0)
			_draw_text_right(
				canvas,
				locked_tag,
				_get_vector2(label_layout.get("tag_baseline", tag_rect.end)),
				int(label_layout.get("tag_font_size", 11)),
				Color(0.90, 0.76, 0.46, 0.98)
			)


func build_tower_reward_mugong_swap_label_layout(
	candidate_model: Dictionary,
	rect: Rect2
) -> Dictionary:
	# 이름은 카드 라벨 폭 전체를 가운데 정렬로 쓰고 말줄임한다. 잠금 칸의
	# "교체 불가" 태그는 이름 줄과 폭을 다투지 않도록 카드 우상단 배지 자리에
	# 통째로(말줄임 없이) 그린다. 이름과 한 문자열로 합치면 긴 합일 이름이
	# 말줄임될 때 태그가 먼저 잘려 사라진다.
	var content_layout := build_unlock_swap_option_content_layout(rect)
	var label_font_size := int(content_layout.get("label_font_size", 14))
	var full_width: float = rect.size.x - 24.0
	var label_center: Vector2 = _get_vector2(
		content_layout.get("label_baseline", rect.get_center())
	)
	var locked := bool(candidate_model.get("locked", false))
	var tag_text := str(candidate_model.get("locked_tag_text", "")) if locked else ""
	var tag_font_size: int = maxi(9, label_font_size - 3)
	var tag_width := 0.0
	var tag_rect := Rect2()
	var tag_baseline := Vector2.ZERO
	var font: Font = _get_font()
	if not tag_text.is_empty() and font != null:
		var translated_tag := LanguageSettings.translate_text(tag_text)
		tag_width = _get_text_size(font, translated_tag, tag_font_size).x
		var tag_height: float = font.get_height(tag_font_size)
		var pad_x := 5.0
		var pad_y := 2.0
		var tag_size := Vector2(tag_width + pad_x * 2.0, tag_height + pad_y * 2.0)
		tag_rect = Rect2(
			Vector2(rect.end.x - 6.0 - tag_size.x, rect.position.y + 6.0),
			tag_size
		)
		tag_baseline = Vector2(
			tag_rect.end.x - pad_x,
			tag_rect.position.y + pad_y + font.get_ascent(tag_font_size)
		)
	return {
		"label_baseline": label_center,
		"label_center": label_center,
		"label_font_size": label_font_size,
		"label_top": label_center.y - (font.get_ascent(label_font_size) if font != null else float(label_font_size)),
		"full_width": full_width,
		"name_max_width": full_width,
		"tag_text": tag_text,
		"tag_font_size": tag_font_size,
		"tag_width": tag_width,
		"tag_rect": tag_rect,
		"tag_baseline": tag_baseline,
	}


func _build_perk_status_tooltip_layout(
	skill: Dictionary, anchor_rect: Rect2, view_size: Vector2,
	runtime_state: Object = null, action_hint: String = ""
) -> Dictionary:
	var detail := str(skill.get("detail", ""))
	var stats := _perk_stats_for_level(skill, runtime_state)
	var left_body := detail if not detail.is_empty() else stats
	var level_text := str(skill.get("_level_text", ""))
	if level_text.is_empty():
		level_text = LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	var stat_entries: Array = _perk_status_tooltip_stat_entries(skill, runtime_state)
	var pad := 12.0
	var gap := 10.0
	var line_h := 20.0
	var left_w := minf(300.0, view_size.x * 0.44)
	var action_height := 30.0 if not action_hint.is_empty() else 0.0
	var fixed_h := 20.0 + 22.0 + (19.0 if level_text != "" else 2.0) + 8.0 + action_height
	var body_limit := 6
	var copy_rows := _perk_tooltip_body_rows(left_body, str(skill.get("fine_print", "")), left_w - pad * 2.0, body_limit)
	var body_lines: Array = copy_rows.get("lines", []) as Array
	var left_h := fixed_h + float(body_lines.size()) * line_h
	var has_right := not stat_entries.is_empty()
	var right_w := minf(214.0, view_size.x - left_w - gap - 20.0)
	var right_rows: Array = []
	for entry_value in stat_entries:
		var entry := _get_dict(entry_value)
		var text := str(entry.get("text", ""))
		var wrap_limit := 2
		for wrapped in _wrap_text_px(text, 14, right_w - pad * 2.0, wrap_limit):
			right_rows.append({
				"text": str(wrapped),
				"color": _get_color(entry.get("color", Color(0.72, 0.86, 1.0))),
				"strikethrough": bool(entry.get("strikethrough", false)),
			})
	var right_h := 52.0 + float(right_rows.size()) * line_h
	var total_size := Vector2(left_w + (gap + right_w if has_right else 0.0), maxf(left_h, right_h if has_right else 0.0))
	var position := Vector2(anchor_rect.position.x - 6.0, anchor_rect.position.y - total_size.y - 12.0)
	if position.y < 8.0:
		position.y = anchor_rect.end.y + 12.0
	position.x = clampf(position.x, 8.0, maxf(8.0, view_size.x - total_size.x - 8.0))
	position.y = clampf(position.y, 8.0, maxf(8.0, view_size.y - total_size.y - 8.0))
	return {
		"skill": skill, "anchor_rect": anchor_rect, "view_size": view_size,
		"left_rect": Rect2(position, Vector2(left_w, left_h)),
		"right_rect": Rect2(position + Vector2(left_w + gap, 0.0), Vector2(right_w, right_h)) if has_right else Rect2(),
		"tooltip_rect": Rect2(position, total_size), "copy_rows": copy_rows,
		"body_lines": body_lines, "right_rows": right_rows, "rank_entries": stat_entries,
	}


func _draw_hovered_tower_chosik_tooltip(
	canvas: CanvasItem,
	view_model: Dictionary,
	view_size: Vector2,
	mouse_pos: Vector2
) -> void:
	var tooltip_context := _get_dict(view_model.get("chosik_tooltip_context", {}))
	var tooltip_renderer: Object = tooltip_context.get("renderer", null)
	var registry: Object = tooltip_context.get("registry", null)
	if (
		canvas == null
		or tooltip_renderer == null
		or registry == null
		or not tooltip_renderer.has_method("draw_card_tooltip")
	):
		return
	var choices := _get_array(view_model.get("choices", []))
	var rects := _get_array(view_model.get("card_rects", []))
	var avoid_rects: Array[Rect2] = []
	for value in rects:
		if value is Rect2:
			avoid_rects.append(value as Rect2)
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		var choice := choices[index] as Dictionary
		var card_rect := rects[index] as Rect2
		if not card_rect.has_point(mouse_pos):
			continue
		if (
			bool(choice.get("reward_pick_spent", false))
			or bool(choice.get("reward_pick_absorbing", false))
			or bool(choice.get("start_card_absorbing", false))
		):
			return
		tooltip_renderer.call(
			"draw_card_tooltip",
			canvas,
			registry,
			view_size,
			_get_dict(tooltip_context.get("scene_context", {})),
			choice,
			card_rect,
			avoid_rects,
			mouse_pos
		)
		return


func build_tower_reward_balance_rows(
	view_size: Vector2,
	title_pos: Vector2,
	title_scale: float,
	text: String
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var font := _get_font()
	if font == null or text.is_empty() or view_size.x <= 0.0 or view_size.y <= 0.0:
		return rows
	var safe_scale := maxf(0.1, title_scale)
	var font_size := maxi(
		TOWER_REWARD_BALANCE_MIN_FONT_SIZE,
		int(round(TOWER_REWARD_BALANCE_FONT_SIZE * safe_scale))
	)
	var icon_size := float(font_size) * TOWER_REWARD_BALANCE_ICON_FONT_RATIO
	var text_gap := icon_size * TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO
	var font_ascent := font.get_ascent(font_size)
	var font_descent := font.get_descent(font_size)
	var row_height := maxf(
		float(font_size) * TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO,
		font_ascent + font_descent
	)
	var text_size := font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	var row_width := icon_size + text_gap + text_size.x
	var row_rect := Rect2(
		Vector2(
			title_pos.x + TOWER_REWARD_BALANCE_TITLE_OFFSET * safe_scale,
			title_pos.y - row_height * 0.5
		),
		Vector2(row_width, row_height)
	)
	var right_margin := TOWER_REWARD_BALANCE_RIGHT_MARGIN * safe_scale
	if (
		row_rect.position.x < 0.0
		or row_rect.position.y < 0.0
		or row_rect.end.x > view_size.x - right_margin
		or row_rect.end.y > view_size.y
	):
		return rows
	var icon_center := Vector2(
		row_rect.position.x + icon_size * 0.5,
		row_rect.get_center().y
	)
	var text_left := icon_center.x + icon_size * 0.5 + text_gap
	var text_baseline_y := (
		row_rect.get_center().y + (font_ascent - font_descent) * 0.5
	)
	var text_glyph_bounds := Rect2(
		Vector2(text_left, text_baseline_y - font_ascent),
		Vector2(text_size.x, font_ascent + font_descent)
	)
	rows.append({
		"rect": row_rect,
		"icon_center": icon_center,
		"icon_size": icon_size,
		"text": text,
		"text_rect": Rect2(
			Vector2(text_left, row_rect.position.y),
			Vector2(maxf(0.0, row_rect.end.x - text_left), row_rect.size.y)
		),
		"font_size": font_size,
		"text_baseline": Vector2(text_left, text_baseline_y),
		"text_glyph_bounds": text_glyph_bounds,
		"icon_text_center_delta_y": absf(
			icon_center.y - text_glyph_bounds.get_center().y
		),
	})
	return rows


func _draw_tower_reward_balance_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	var rect: Rect2 = row.get("rect", Rect2())
	var icon_center: Vector2 = row.get("icon_center", rect.get_center())
	var icon_size := float(row.get("icon_size", 0.0))
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		icon_center,
		icon_size * 0.34,
		alpha,
		0.72,
		false,
		0.0
	)
	var text_rect: Rect2 = row.get("text_rect", rect)
	var font_size := int(row.get("font_size", TOWER_REWARD_BALANCE_MIN_FONT_SIZE))
	var font := _get_font()
	if font == null:
		return
	var baseline: Vector2 = row.get(
		"text_baseline",
		Vector2(
			text_rect.position.x,
			text_rect.get_center().y
			+ (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		)
	)
	var outline_size := maxi(
		1,
		int(round(float(font_size) * TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO))
	)
	canvas.draw_string_outline(
		font,
		baseline,
		str(row.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		outline_size,
		Color(0.02, 0.015, 0.01, alpha * 0.92)
	)
	canvas.draw_string(
		font,
		baseline,
		str(row.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		text_rect.size.x,
		font_size,
		Color(0.96, 0.82, 0.45, alpha)
	)


func build_tower_reward_acquisition_rows(
	view_size: Vector2,
	balance_rows: Array[Dictionary],
	text: String
) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var font := _get_font()
	if font == null or text.is_empty() or balance_rows.size() != 1:
		return rows
	var balance_row: Dictionary = balance_rows[0]
	var balance_rect: Rect2 = balance_row.get("rect", Rect2())
	var balance_text_rect: Rect2 = balance_row.get("text_rect", balance_rect)
	var balance_font_size := int(balance_row.get(
		"font_size",
		TOWER_REWARD_BALANCE_MIN_FONT_SIZE
	))
	var font_size := maxi(
		TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE,
		int(round(float(balance_font_size) * TOWER_REWARD_ACQUISITION_FONT_RATIO))
	)
	var row_height := float(font_size) * TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO
	var text_size := font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	var row_rect := Rect2(
		Vector2(
			balance_text_rect.position.x,
			balance_rect.end.y + TOWER_REWARD_ACQUISITION_TOP_GAP
		),
		Vector2(text_size.x, row_height)
	)
	if (
		row_rect.position.x < 0.0
		or row_rect.position.y < 0.0
		or row_rect.end.x > view_size.x - TOWER_REWARD_BALANCE_RIGHT_MARGIN
		or row_rect.end.y > view_size.y
	):
		return rows
	rows.append({
		"rect": row_rect,
		"text": text,
		"font_size": font_size,
	})
	return rows


func _draw_tower_reward_acquisition_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	var font := _get_font()
	if font == null:
		return
	var rect: Rect2 = row.get("rect", Rect2())
	var font_size := int(row.get("font_size", TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE))
	var baseline := Vector2(
		rect.position.x,
		rect.position.y + (rect.size.y - float(font_size)) * 0.5 + font.get_ascent(font_size)
	)
	var text := str(row.get("text", ""))
	canvas.draw_string_outline(
		font,
		baseline,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		1,
		Color(0.02, 0.015, 0.01, alpha * 0.88)
	)
	canvas.draw_string(
		font,
		baseline,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x,
		font_size,
		Color(0.91, 0.76, 0.44, alpha)
	)


func _tower_reward_absorption_by_slot(view_model: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for value in _get_array(view_model.get("purchase_absorption_effects", [])):
		var effect: Dictionary = _get_dict(value)
		var slot_index: int = int(effect.get("slot_index", -1))
		if slot_index >= 0:
			result[slot_index] = effect
	return result


func get_tower_reward_polish_receipt() -> Dictionary:
	return _last_tower_reward_polish_receipt.duplicate(true)


func build_tower_reward_caption(view_model: Dictionary, view_size: Vector2) -> Dictionary:
	var layout := _get_dict(view_model.get("layout", {}))
	var font := _get_font()
	var font_size := clampi(int(round(20.0 * minf(float(layout.get("layout_scale", 1.0)), 1.0))), 16, 22)
	var title := str(view_model.get("title", ""))
	var text_size := _get_title_text_size(font, font_size, title)
	var center := _get_vector2(layout.get("title_pos", Vector2(view_size.x * 0.5, 72.0)))
	var board: Rect2 = _get_dict(view_model.get("top_bar_layout", {})).get("board_rect", Rect2())
	var first_drawn_y := INF
	var drawn_rects: Array[Rect2] = []
	var cards := _get_array(view_model.get("card_rects", []))
	for index in range(cards.size()):
		var rect := _get_rect2(cards[index])
		# Reserve the full selection lift, including the outgoing card during hover transitions.
		var drawn_size := rect.size * (1.0 + CARD_SELECTION_SCALE)
		var drawn := Rect2(rect.get_center() - Vector2(0.0, CARD_SELECTION_LIFT) - drawn_size * 0.5, drawn_size)
		drawn_rects.append(drawn)
		first_drawn_y = minf(first_drawn_y, drawn.position.y)
	if board.has_area() and is_finite(first_drawn_y):
		center.y = (board.end.y + first_drawn_y) * 0.5
		if first_drawn_y - board.end.y < float(font_size) + 6.0:
			center.y = board.end.y + 4.0 + text_size.y * 0.5
	var rect := Rect2(Vector2(view_size.x * 0.5, center.y) - text_size * 0.5, text_size)
	return {"title_caption_rect": rect, "font_size": font_size,
		"baseline": rect.position + Vector2(0.0, font.get_ascent(font_size)),
		"board_rect": board, "drawn_card_rects": drawn_rects}


func _fit_tower_reward_title_position(
	title_pos: Vector2,
	title_source: String,
	title_scale: float,
	card_rects: Array,
	selected_index: int
) -> Vector2:
	var font := _get_font()
	if font == null or card_rects.is_empty():
		return title_pos
	var title_font_size := clampi(
		int(round(float(TITLE_FONT_SIZE) * title_scale)),
		34,
		58
	)
	var text_size := _get_title_text_size(font, title_font_size, title_source)
	var plaque_height := maxf(72.0, text_size.y + 34.0 * title_scale)
	var first_drawn_y := INF
	for index in range(card_rects.size()):
		if not (card_rects[index] is Rect2):
			continue
		var rect := card_rects[index] as Rect2
		var drawn_y := rect.position.y
		if index == selected_index:
			drawn_y -= CARD_SELECTION_LIFT + rect.size.y * CARD_SELECTION_SCALE * 0.5
		first_drawn_y = minf(first_drawn_y, drawn_y)
	if not is_finite(first_drawn_y):
		return title_pos
	return Vector2(title_pos.x, minf(title_pos.y, first_drawn_y - plaque_height * 0.5))


func build_tower_acquisition_absorbing_rect(
	source_rect: Rect2,
	effect: Dictionary
) -> Rect2:
	return _build_tower_reward_absorbing_rect(source_rect, effect)


func draw_tower_acquisition_absorption(
	canvas: CanvasItem,
	source_rect: Rect2,
	effect: Dictionary
) -> void:
	_draw_tower_reward_absorption(canvas, source_rect, effect)


func _build_tower_reward_absorbing_rect(source_rect: Rect2, effect: Dictionary) -> Rect2:
	var progress: float = clampf(float(effect.get("progress", 0.0)), 0.0, 1.0)
	var center: Vector2 = _tower_reward_absorption_position(source_rect, effect, progress)
	var scale_factor: float
	if progress < TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO:
		scale_factor = lerpf(1.0, 1.055, _ease_out_cubic(progress / TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO))
	else:
		var flight_t: float = (progress - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO) / (1.0 - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO)
		scale_factor = lerpf(1.055, 0.12, _ease_in_out_cubic(flight_t))
	var size: Vector2 = source_rect.size * maxf(0.08, scale_factor)
	return Rect2(center - size * 0.5, size)


func _tower_reward_absorption_position(source_rect: Rect2, effect: Dictionary, progress: float) -> Vector2:
	var source: Vector2 = source_rect.get_center()
	var lifted: Vector2 = source + Vector2(0.0, -TEMP_TOWER_REWARD_ABSORB_LIFT_PX)
	if progress < TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO:
		return source.lerp(lifted, _ease_out_cubic(progress / TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO))
	var flight_t: float = clampf(
		(progress - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO) / (1.0 - TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO),
		0.0,
		1.0
	)
	var eased: float = _ease_in_out_cubic(flight_t)
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2(380.0, 690.0)))
	var side: float = -1.0 if source.x > target.x else 1.0
	var control: Vector2 = (lifted + target) * 0.5 + Vector2(side * 52.0, -66.0)
	var inv: float = 1.0 - eased
	return lifted * inv * inv + control * 2.0 * inv * eased + target * eased * eased


func _draw_tower_reward_absorption(canvas: CanvasItem, source_rect: Rect2, effect: Dictionary) -> void:
	var progress: float = clampf(float(effect.get("progress", 0.0)), 0.0, 1.0)
	var head_pos: Vector2 = _tower_reward_absorption_position(source_rect, effect, progress)
	var trail_count := clampi(int(effect.get("trail_count", 3)), 0, 3)
	for trail_index in range(trail_count, 0, -1):
		var trail_progress: float = maxf(0.0, progress - float(trail_index) * 0.045)
		var trail_pos: Vector2 = _tower_reward_absorption_position(source_rect, effect, trail_progress)
		var trail_alpha: float = (1.0 - float(trail_index) * 0.20) * (1.0 - progress * 0.58)
		CommonStarpointVisualHost.draw_muhon_fallback(
			canvas,
			trail_pos,
			maxf(3.0, 8.0 - float(trail_index)),
			trail_alpha,
			0.72,
			false,
			progress * 7.0 - float(trail_index) * 0.7
		)
	CommonStarpointVisualHost.draw_muhon_fallback(
		canvas,
		head_pos,
		lerpf(11.0, 5.0, progress),
		clampf(1.0 - progress * 0.42, 0.0, 1.0),
		1.0,
		false,
		progress * 8.0
	)
	if progress > 0.80:
		var burst_t: float = (progress - 0.80) / 0.20
		var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2(380.0, 690.0)))
		canvas.draw_arc(
			target,
			lerpf(8.0, 42.0, _ease_out_cubic(burst_t)),
			0.0,
			TAU,
			STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS,
			Color(STARPOINT_ABSORPTION_BURST_COLOR.r, STARPOINT_ABSORPTION_BURST_COLOR.g, STARPOINT_ABSORPTION_BURST_COLOR.b, (1.0 - burst_t) * 0.82),
			maxf(1.0, 3.2 * (1.0 - burst_t))
		)


func _runtime_state_has_visible_effects(runtime_state: Object) -> bool:
	if runtime_state == null:
		return false
	if runtime_state.has_method("is_choice_active") and bool(runtime_state.is_choice_active()):
		return true
	if runtime_state.has_method("is_choice_flight_active") and bool(runtime_state.is_choice_flight_active()):
		return true
	if runtime_state.has_method("is_starpoint_absorption_active") and bool(runtime_state.is_starpoint_absorption_active()):
		return true
	if runtime_state.has_method("has_feedback") and bool(runtime_state.has_feedback()):
		return true
	if runtime_state.has_method("get_snapshot"):
		var snapshot: Dictionary = _get_dict(runtime_state.get_snapshot())
		if float(snapshot.get("feedback_timer", 0.0)) > 0.0 and str(snapshot.get("feedback_text", "")) != "":
			return true
		var flight_effect: Dictionary = _get_dict(snapshot.get("choice_flight_effect", {}))
		if bool(flight_effect.get("active", false)):
			return true
		var absorption_effect: Dictionary = _get_dict(snapshot.get("starpoint_absorption_effect", {}))
		if bool(absorption_effect.get("active", false)):
			return true
	return false


func _draw_title(
	canvas: CanvasItem,
	center: Vector2,
	animation_time: float,
	layout_scale: float = 1.0,
	title_source: String = TITLE_TEXT
) -> void:
	var font: Font = _get_font()
	if font == null:
		return
	var alpha: float = clamp(animation_time / 0.22, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var title_font_size: int = clampi(int(round(float(TITLE_FONT_SIZE) * layout_scale)), 34, 58)
	var title_line: TextLine = _get_title_text_line(font, title_font_size, title_source)
	if title_line == null:
		return
	var text_size: Vector2 = _get_title_text_size(font, title_font_size, title_source)
	var plaque_size := Vector2(max(300.0, text_size.x + 128.0 * layout_scale), max(72.0, text_size.y + 34.0 * layout_scale))
	var plaque_rect := Rect2(center - plaque_size * 0.5, plaque_size)
	RuntimePerkTraditionalChrome.draw_title_plaque(canvas, plaque_rect, alpha)
	var pos := center - Vector2(text_size.x * 0.5, text_size.y * 0.28)
	var canvas_rid: RID = canvas.get_canvas_item()
	for glow in range(TITLE_SHADOW_DRAW_COUNT, 0, -1):
		title_line.draw(
			canvas_rid,
			pos + Vector2(float(glow), float(glow)) * 0.75,
			Color(1.0, 190.0 / 255.0, 70.0 / 255.0, alpha * 0.24 * float(glow))
		)
	title_line.draw(canvas_rid, pos, Color(230.0 / 255.0, 190.0 / 255.0, 98.0 / 255.0, alpha))


func _draw_training_signage(canvas: CanvasItem, view_size: Vector2, alpha: float) -> void:
	if alpha <= 0.001 or view_size.x < 620.0:
		return
	var plaque_size := Vector2(31.0, min(126.0, view_size.y * 0.19))
	var y: float = max(82.0, view_size.y * 0.20)
	_draw_vertical_plaque(canvas, Rect2(Vector2(18.0, y), plaque_size), "수련", alpha)
	_draw_vertical_plaque(canvas, Rect2(Vector2(view_size.x - plaque_size.x - 18.0, y), plaque_size), "환격전", alpha)


func _draw_vertical_plaque(canvas: CanvasItem, rect: Rect2, text: String, alpha: float) -> void:
	canvas.draw_rect(Rect2(rect.position + Vector2(2.0, 3.0), rect.size), Color(0.0, 0.0, 0.0, 0.28 * alpha))
	canvas.draw_rect(rect, Color(20.0 / 255.0, 30.0 / 255.0, 37.0 / 255.0, 0.94 * alpha))
	canvas.draw_rect(rect, Color(151.0 / 255.0, 112.0 / 255.0, 52.0 / 255.0, 0.80 * alpha), false, 1.5)
	var chars: Array[String] = []
	for character: String in LanguageSettings.translate_text(text):
		chars.append(character)
	if chars.is_empty():
		return
	var step: float = min(24.0, (rect.size.y - 16.0) / float(chars.size()))
	var start_y: float = rect.get_center().y - step * float(chars.size() - 1) * 0.5
	for index: int in range(chars.size()):
		_draw_text_centered(
			canvas,
			chars[index],
			Vector2(rect.get_center().x, start_y + float(index) * step),
			14,
			Color(214.0 / 255.0, 181.0 / 255.0, 111.0 / 255.0, alpha)
		)


func _get_title_text_size(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> Vector2:
	if (
		_title_text_size == Vector2.ZERO
		or _title_text_line_font_size != font_size
		or _title_text_line_source != title_source
	):
		var title_line: TextLine = _get_title_text_line(font, font_size, title_source)
		if title_line != null:
			_title_text_size = title_line.get_size()
		else:
			_title_text_size = font.get_string_size(
				LanguageSettings.translate_text(title_source),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size
			)
	return _title_text_size


func _get_title_text_line(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> TextLine:
	if font == null:
		return null
	var font_id: int = font.get_instance_id()
	var language := LanguageSettings.get_language()
	if (
		_title_text_line != null
		and _title_text_line_font_id == font_id
		and _title_text_line_font_size == font_size
		and _title_text_line_language == language
		and _title_text_line_source == title_source
	):
		return _title_text_line
	var title_line := TextLine.new()
	if not title_line.add_string(LanguageSettings.translate_text(title_source), font, font_size):
		return null
	_title_text_line = title_line
	_title_text_line_font_id = font_id
	_title_text_line_font_size = font_size
	_title_text_line_language = language
	_title_text_line_source = title_source
	_title_text_size = title_line.get_size()
	return _title_text_line


func _draw_cards(canvas: CanvasItem, runtime_state: Object, choices: Array, selected_index: int, view_size: Vector2, animation_time: float, icon_renderer: Object) -> void:
	var rects: Array = runtime_state.get_card_rects(view_size)
	_sync_choice_visual_selection(choices, selected_index)
	for index in range(min(choices.size(), rects.size())):
		var choice: Dictionary = _get_dict(choices[index])
		var rect: Rect2 = rects[index]
		var selected: bool = index == selected_index
		_draw_card(canvas, choice, rect, selected, animation_time, icon_renderer, _choice_visual_blend(index), index)


func _sync_choice_visual_selection(choices: Array, selected_index: int) -> void:
	var signature: int = hash(choices)
	if signature != _choice_visual_signature or _choice_visual_index < 0:
		_choice_visual_signature = signature
		_choice_visual_index = selected_index
		_choice_visual_previous_index = -1
		_choice_visual_transition_started_msec = _get_draw_msec() - int(CARD_SELECTION_TRANSITION_MSEC)
		return
	if selected_index == _choice_visual_index:
		return
	_choice_visual_previous_index = _choice_visual_index
	_choice_visual_index = selected_index
	_choice_visual_transition_started_msec = _get_draw_msec()


func _choice_visual_blend(index: int) -> float:
	var elapsed: float = float(_get_draw_msec() - _choice_visual_transition_started_msec)
	var progress: float = clamp(elapsed / CARD_SELECTION_TRANSITION_MSEC, 0.0, 1.0)
	var eased: float = progress * progress * (3.0 - 2.0 * progress)
	if index == _choice_visual_index:
		return eased
	if index == _choice_visual_previous_index:
		return 1.0 - eased
	return 0.0


# 메달리온(원형 아이콘 판)의 최종 지오메트리 정본. 그리기와 봉인 스모크가 같은
# 함수를 통과해야 "코드상 여백이 있는데 화면은 붙어 있다"가 재발하지 않는다.
static func get_card_medallion_geometry(rect: Rect2) -> Dictionary:
	var paper_top: float = rect.position.y + RuntimePerkTraditionalChrome.CARD_PAPER_INSET
	var nameplate_top: float = rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO
	var top_clearance: float = clampf(
		rect.size.y * CARD_MEDALLION_TOP_CLEARANCE_RATIO,
		CARD_MEDALLION_TOP_CLEARANCE_MIN,
		CARD_MEDALLION_TOP_CLEARANCE_MAX
	)
	var bottom_clearance: float = clampf(
		rect.size.y * CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO,
		CARD_MEDALLION_BOTTOM_CLEARANCE_MIN,
		CARD_MEDALLION_BOTTOM_CLEARANCE_MAX
	)
	var band_top: float = paper_top + top_clearance
	var band_bottom: float = max(band_top, nameplate_top - bottom_clearance)
	var band_radius: float = (band_bottom - band_top) * 0.5
	var icon_size: float = min(
		rect.size.x * CARD_ICON_MEDALLION_WIDTH_RATIO,
		rect.size.y * CARD_ICON_MEDALLION_HEIGHT_RATIO
	)
	# 밴드가 비율보다 우선한다 -- 넘치면 테두리/이름판을 파고든다.
	icon_size = min(icon_size, (band_radius - CARD_MEDALLION_RIM_PAD) / CARD_MEDALLION_RADIUS_RATIO)
	icon_size = max(CARD_ICON_MEDALLION_MIN_SIZE, icon_size)
	return {
		"center": Vector2(rect.get_center().x, (band_top + band_bottom) * 0.5),
		"radius": icon_size * CARD_MEDALLION_RADIUS_RATIO,
		"icon_size": icon_size,
		"band_top": band_top,
		"band_bottom": band_bottom,
		"paper_top": paper_top,
		"nameplate_top": nameplate_top,
	}


func _draw_card(canvas: CanvasItem, choice: Dictionary, rect: Rect2, selected: bool, animation_time: float, icon_renderer: Object, selection_blend: float = 0.0, paper_variant: int = 0) -> void:
	var card_part_start := MetaPerf.begin()
	# The hit target remains the stable layout rect. Only the painted card lifts and
	# grows, so mouse/keyboard ownership cannot drift during the 160 ms transition.
	var visual_scale: float = 1.0 + CARD_SELECTION_SCALE * selection_blend
	var visual_size: Vector2 = rect.size * visual_scale
	var visual_center: Vector2 = rect.get_center() + Vector2(0.0, -CARD_SELECTION_LIFT * selection_blend)
	rect = Rect2(visual_center - visual_size * 0.5, visual_size)
	var icon_color: Color = _get_color(choice.get("icon_color", Color(100.0 / 255.0, 150.0 / 255.0, 1.0)))
	var is_gold_conversion: bool = bool(choice.get("is_gold_conversion", false))
	if is_gold_conversion:
		# The reward remains legible as gold, but its surrounding engraving uses
		# aged brass instead of the former mobile-game yellow highlight.
		icon_color = Color(148.0 / 255.0, 109.0 / 255.0, 58.0 / 255.0)
	var rarity: String = str(choice.get("rarity", "common"))
	var is_mythic: bool = rarity == "mythic"
	var is_unique: bool = bool(choice.get("is_unique", false)) or rarity == "legendary"
	# 절세무공(mythic)은 레전더리보다 상위 프리미엄 — 골드 배경/테두리/이름을 공유하고,
	# 소유 그리드와 동일한 금빛 오너먼트(뒤 글로우 + 위 프레임)를 선택 카드에도 입힌다.
	var is_premium: bool = is_unique or is_mythic
	var is_dowsing_bonus: bool = bool(choice.get("is_dowsing_goggles_bonus", false))
	var pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.006)
	var alpha: float = clamp(animation_time / 0.24, 0.0, 1.0) * lerpf(0.89, 1.0, selection_blend)

	# 금빛 오너먼트 글로우는 카드 배경보다 뒤에 깔린다(bg 이전). 프레임은 함수 말미에.
	if is_mythic:
		_draw_mythic_ornament_glow(canvas, rect, alpha, 0.9)

	if is_dowsing_bonus:
		var jade_glow := Color(104.0 / 255.0, 169.0 / 255.0, 151.0 / 255.0, (0.16 + 0.12 * pulse) * alpha)
		canvas.draw_rect(rect.grow(7.0), jade_glow, false, 2.0)
	_draw_character_outer_glow(canvas, rect, str(choice.get("character_restriction", "")), alpha * 0.42, pulse)

	MetaPerf.finish("card.glow", card_part_start)
	card_part_start = MetaPerf.begin()
	var paper_rect: Rect2 = RuntimePerkTraditionalChrome.draw_card_base(
		canvas,
		rect,
		selected,
		is_premium,
		alpha,
		pulse,
		paper_variant,
		_traditional_ornament_atlas_texture,
		_traditional_card_paper_texture
	)
	_draw_character_edge(canvas, rect.grow(-3.0), str(choice.get("character_restriction", "")), alpha * 0.46, pulse)

	MetaPerf.finish("card.base_border", card_part_start)
	card_part_start = MetaPerf.begin()
	var medallion: Dictionary = get_card_medallion_geometry(rect)
	var icon_size: float = float(medallion.get("icon_size", 56.0))
	var icon_center: Vector2 = medallion.get("center", rect.get_center())
	var medallion_radius: float = float(medallion.get("radius", icon_size * CARD_MEDALLION_RADIUS_RATIO))
	canvas.draw_circle(icon_center, medallion_radius + CARD_MEDALLION_RIM_PAD, Color(44.0 / 255.0, 31.0 / 255.0, 20.0 / 255.0, 0.94 * alpha))
	canvas.draw_circle(icon_center, medallion_radius + 1.0, Color(17.0 / 255.0, 25.0 / 255.0, 30.0 / 255.0, 0.96 * alpha))
	canvas.draw_arc(icon_center, medallion_radius + 2.0, 0.0, TAU, 32, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.90 * alpha), 2.0)
	canvas.draw_arc(icon_center, medallion_radius - 3.0, 0.0, TAU, 32, Color(icon_color.r, icon_color.g, icon_color.b, 0.48 * alpha), 1.2)
	# Source PNGs already carry transparent breathing room around their ink disc.
	# Fill the medallion with that disc while keeping a narrow dark-metal reveal.
	var icon_draw_size: float = icon_size * CARD_ICON_DRAW_SCALE
	var icon_rect := Rect2(icon_center - Vector2.ONE * icon_draw_size * 0.5, Vector2.ONE * icon_draw_size)
	_draw_icon(canvas, icon_renderer, choice, icon_rect, alpha)
	RuntimePerkTraditionalChrome.draw_medallion_finish(
		canvas,
		icon_center,
		medallion_radius,
		is_gold_conversion,
		alpha
	)

	MetaPerf.finish("card.medallion_icon", card_part_start)
	card_part_start = MetaPerf.begin()
	var nameplate_h: float = clamp(rect.size.y * CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var nameplate_y: float = float(medallion.get("nameplate_top", rect.position.y + rect.size.y * CARD_NAMEPLATE_TOP_RATIO))
	var nameplate := Rect2(
		Vector2(paper_rect.position.x + 8.0, nameplate_y),
		Vector2(max(40.0, paper_rect.size.x - 16.0), nameplate_h)
	)
	RuntimePerkTraditionalChrome.draw_nameplate(canvas, nameplate, selected, is_premium, alpha)
	var name := str(choice.get("name", "알 수 없음"))
	var name_color: Color = Color(235.0 / 255.0, 222.0 / 255.0, 188.0 / 255.0, alpha)
	if is_premium:
		name_color = Color(1.0, 218.0 / 255.0, 116.0 / 255.0, alpha)
	var name_size: int = clampi(int(round(rect.size.x * 0.072)), 13, 24)
	_draw_text_centered_fitted(canvas, name, nameplate.get_center() + Vector2(0.0, 1.0), name_size, name_color, nameplate.size.x - 16.0, 11)
	var rank_text := _level_text(choice)
	var rank_size: int = clampi(int(round(rect.size.x * 0.057)), 11, 18)
	var rank_y: float = nameplate.end.y + max(14.0, rect.size.y * 0.045)
	_draw_text_centered(canvas, rank_text, Vector2(rect.get_center().x, rank_y), rank_size, _level_color(choice, is_premium, alpha))
	canvas.draw_line(
		Vector2(paper_rect.position.x + 13.0, rank_y + 12.0),
		Vector2(paper_rect.end.x - 13.0, rank_y + 12.0),
		Color(116.0 / 255.0, 87.0 / 255.0, 50.0 / 255.0, 0.38 * alpha),
		1.0
	)

	if is_dowsing_bonus:
		var bonus_badge := Rect2(rect.position + Vector2(8.0, 8.0), Vector2(30.0, 18.0))
		canvas.draw_rect(bonus_badge, Color(20.0 / 255.0, 52.0 / 255.0, 47.0 / 255.0, 0.94 * alpha))
		canvas.draw_rect(bonus_badge, Color(108.0 / 255.0, 169.0 / 255.0, 151.0 / 255.0, 0.82 * alpha), false, 1.0)
		_draw_text_centered(canvas, "+1", bonus_badge.get_center() + Vector2(0.0, 1.0), 11, Color(205.0 / 255.0, 225.0 / 255.0, 202.0 / 255.0, alpha))

	if _shows_character_unlock_badge(choice):
		var badge_rect := Rect2(Vector2(rect.end.x - 32.0, rect.position.y + 8.0), Vector2(24.0, 18.0))
		canvas.draw_rect(badge_rect, Color(18.0 / 255.0, 32.0 / 255.0, 42.0 / 255.0, 0.92 * alpha))
		canvas.draw_rect(badge_rect, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.82 * alpha), false, 1.0)
		_draw_text_centered(canvas, "A", badge_rect.get_center() + Vector2(0.0, 1.0), 12, Color(236.0 / 255.0, 220.0 / 255.0, 178.0 / 255.0, alpha))

	# 절세무공 금빛 프레임(오너먼트)은 카드 내용 전부 위에 — 소유 그리드와 동일한 프리미엄 표현.
	if is_mythic:
		_draw_mythic_ornament_frame(canvas, rect, alpha, 0.9)
	MetaPerf.finish("card.nameplate_text_finish", card_part_start)


func _draw_unlock_showcase(canvas: CanvasItem, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	var showcase: Dictionary = _get_dict(snapshot.get("unlock_showcase", {}))
	if not bool(showcase.get("active", false)):
		return
	var font: Font = _get_font()
	if font == null:
		return
	var age: float = float(showcase.get("age", 0.0))
	var alpha: float = clamp(age / 0.18, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var skill_id: String = str(showcase.get("skill_id", ""))
	var skill_data: Dictionary = _get_dict(showcase.get("skill_data", {}))
	var choice: Dictionary = _get_dict(showcase.get("choice", {}))
	var color: Color = _get_color(skill_data.get("color", choice.get("icon_color", Color(90.0 / 255.0, 190.0 / 255.0, 1.0))))
	var skill_name: String = str(skill_data.get("korean", skill_data.get("name", choice.get("name", skill_id))))
	var how_to_use: String = _normalize_keycap_message(str(skill_data.get("how_to_use", "")))
	var motion_hint: String = str(skill_data.get("motion_hint", ""))
	var panel_width: float = min(max(UNLOCK_SHOWCASE_PANEL_MIN_WIDTH, view_size.x - UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN), UNLOCK_SHOWCASE_PANEL_MAX_WIDTH)
	var panel_height: float = panel_width / UNLOCK_SHOWCASE_PANEL_ASPECT
	var panel_rect := Rect2(
		Vector2(floor((view_size.x - panel_width) * 0.5), floor((view_size.y - panel_height) * 0.5)),
		Vector2(panel_width, panel_height)
	)
	var pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.006)
	_draw_unlock_showcase_backplate(canvas, panel_rect, color, alpha, pulse)

	var title_center := panel_rect.position + Vector2(panel_rect.size.x * 0.5, panel_rect.size.y * 0.165)
	_draw_text_centered(canvas, UNLOCK_SHOWCASE_TITLE_TEXT, title_center + Vector2(0.0, 1.0), 25, Color(color.r, color.g * 0.62, color.b, 0.24 * alpha))
	_draw_text_centered(canvas, UNLOCK_SHOWCASE_TITLE_TEXT, title_center, 25, Color(1.0, 235.0 / 255.0, 150.0 / 255.0, alpha))

	var icon_size: float = clamp(panel_rect.size.y * 0.31, 76.0, 92.0)
	var icon_center := panel_rect.position + Vector2(panel_rect.size.x * 0.157, panel_rect.size.y * 0.515)
	var icon_rect := Rect2(icon_center - Vector2(icon_size, icon_size) * 0.5, Vector2(icon_size, icon_size))
	canvas.draw_circle(icon_center, icon_size * (0.78 + 0.04 * pulse), Color(color.r, color.g, color.b, 0.14 * alpha))
	canvas.draw_circle(icon_center, icon_size * 0.62, Color(4.0 / 255.0, 7.0 / 255.0, 15.0 / 255.0, 0.82 * alpha))
	canvas.draw_arc(icon_center, icon_size * 0.63, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.66 * alpha), 2.0)
	var icon_choice := choice.duplicate(true)
	icon_choice["id"] = skill_id
	icon_choice["icon_id"] = skill_id
	icon_choice["icon_color"] = color
	_draw_icon(canvas, icon_renderer, icon_choice, icon_rect.grow(-8.0), alpha)

	var text_left: float = panel_rect.position.x + panel_rect.size.x * 0.30
	var text_width: float = max(110.0, panel_rect.end.x - text_left - panel_rect.size.x * 0.075)
	var name_y: float = panel_rect.position.y + panel_rect.size.y * (0.49 if motion_hint != "" else 0.53)
	_draw_text_fitted(canvas, skill_name, Vector2(text_left, name_y), 30, Color(0.97, 0.99, 1.0, alpha), text_width, 18)
	if motion_hint != "":
		_draw_text_fitted(canvas, motion_hint, Vector2(text_left, name_y + 32.0), 15, Color(185.0 / 255.0, 205.0 / 255.0, 230.0 / 255.0, 0.94 * alpha), text_width, 11)

	if how_to_use != "":
		var keycap_y: float = panel_rect.position.y + panel_rect.size.y * 0.735
		var available_width: float = max(120.0, text_width)
		var keycap_font_size: int = TutorialHintKeycapRenderer.fit_font_size(font, how_to_use, available_width, 23, 13)
		TutorialHintKeycapRenderer.draw_centered_line(canvas, font, how_to_use, Vector2(text_left + text_width * 0.5, keycap_y), keycap_font_size, alpha)

	var blink: float = 0.55 + 0.45 * sin(float(_get_draw_msec()) * 0.005)
	_draw_text_centered(
		canvas,
		UNLOCK_SHOWCASE_PROMPT_TEXT,
		Vector2(panel_rect.get_center().x, min(view_size.y - 26.0, panel_rect.end.y + 20.0)),
		14,
		Color(185.0 / 255.0, 200.0 / 255.0, 225.0 / 255.0, (0.58 + 0.34 * blink) * alpha)
	)


func _draw_unlock_showcase_backplate(canvas: CanvasItem, panel_rect: Rect2, color: Color, alpha: float, pulse: float) -> void:
	for grow in [12.0, 6.0]:
		canvas.draw_rect(panel_rect.grow(grow), Color(color.r, color.g, color.b, (0.055 + 0.035 * pulse) * alpha), false, max(1.0, 3.0 - grow * 0.12))
	var texture: Texture2D = _get_unlock_showcase_panel_texture()
	if texture != null:
		canvas.draw_texture_rect(texture, panel_rect, false, Color(1.0, 1.0, 1.0, alpha))
		return
	canvas.draw_rect(panel_rect, Color(12.0 / 255.0, 18.0 / 255.0, 32.0 / 255.0, 0.95 * alpha))
	canvas.draw_rect(panel_rect, Color(color.r, color.g, color.b, 0.76 * alpha), false, 2.4)
	canvas.draw_line(panel_rect.position + Vector2(24.0, panel_rect.size.y * 0.30), Vector2(panel_rect.end.x - 24.0, panel_rect.position.y + panel_rect.size.y * 0.30), Color(color.r, color.g, color.b, 0.34 * alpha), 1.0)




# 조회 전용 게터 3종(draw 핫패스): 로드는 prewarm_assets()가 소유한다.
# 프리웜되지 않은 cold 렌더러(플라자/결과화면 등 별도 인스턴스)에서는
# null을 돌려 절차 폴백이 그려진다 — 첫 표시 프레임 디스크 로드 금지.
func _get_unlock_showcase_panel_texture() -> Texture2D:
	return _unlock_showcase_panel_texture


func _get_mythic_reveal_lightburst_texture() -> Texture2D:
	return _mythic_reveal_lightburst_texture


func _get_mythic_reveal_smoke_texture() -> Texture2D:
	return _mythic_reveal_smoke_texture


func _draw_mythic_reveal_backdrop(
	canvas: CanvasItem,
	_runtime_state: Object,
	choices: Array,
	view_size: Vector2,
	animation_time: float
) -> void:
	if canvas == null or view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	if not _choices_include_mythic(choices):
		return
	var age: float = clampf(animation_time, 0.0, MYTHIC_REVEAL_DURATION)
	var alpha: float = clampf(age / 0.20, 0.0, 1.0) * clampf((MYTHIC_REVEAL_DURATION - age) / 0.72, 0.0, 1.0)
	if alpha <= 0.003:
		return
	var center := view_size * 0.5
	var base_size: float = max(view_size.x, view_size.y)
	var pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.004)
	var lightburst: Texture2D = _get_mythic_reveal_lightburst_texture()
	if lightburst != null:
		var light_size := Vector2(base_size * (0.82 + 0.05 * pulse), base_size * (0.54 + 0.03 * pulse))
		canvas.draw_texture_rect(
			lightburst,
			Rect2(center - light_size * 0.5, light_size),
			false,
			Color(1.0, 1.0, 1.0, 0.42 * alpha)
		)
	else:
		canvas.draw_circle(center, base_size * 0.30, Color(1.0, 0.72, 0.18, 0.10 * alpha))
	var smoke: Texture2D = _get_mythic_reveal_smoke_texture()
	if smoke != null:
		var drift := Vector2(sin(float(_get_draw_msec()) * 0.0017) * 18.0, -age * 12.0)
		var smoke_size := Vector2(base_size * 0.94, base_size * 0.50)
		canvas.draw_texture_rect(
			smoke,
			Rect2(center - smoke_size * 0.5 + drift, smoke_size),
			false,
			Color(1.0, 0.92, 0.72, 0.26 * alpha)
		)


func _choices_include_mythic(choices: Array) -> bool:
	for choice in choices:
		if choice is Dictionary and str(choice.get("rarity", "")).to_lower() == "mythic":
			return true
	return false



func _normalize_keycap_message(text: String) -> String:
	var words: Array = []
	for raw_word in text.split(" ", false):
		words.append(_normalize_joined_keycap_token(str(raw_word)))
	return " ".join(words)


func _normalize_joined_keycap_token(token: String) -> String:
	for separator in ["/", "-", "+"]:
		if token.find(separator) < 0:
			continue
		var pieces: PackedStringArray = token.split(separator, false)
		if pieces.size() < 2:
			continue
		var normalized: Array = []
		var all_key_tokens := true
		for piece in pieces:
			var clean_piece: String = str(piece).strip_edges()
			if clean_piece == "" or not TutorialHintKeycapRenderer.KEYCAP_TOKENS.has(clean_piece):
				all_key_tokens = false
				break
			normalized.append(clean_piece)
		if all_key_tokens:
			return (" %s " % separator).join(normalized)
	return token


func draw_standalone_unlock_swap_dialog(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	view_size: Vector2,
	icon_renderer: Object = null
) -> bool:
	if (
		canvas == null
		or runtime_state == null
		or not runtime_state.has_method("has_pending_unlock_swap")
		or not bool(runtime_state.has_pending_unlock_swap())
	):
		return false
	_capture_draw_msec()
	_prepare_text_caches()
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 20.0 / 255.0, 0.68))
	_draw_unlock_swap_dialog(canvas, runtime_state, snapshot, view_size, icon_renderer)
	return true


func build_unlock_swap_option_content_layout(rect: Rect2) -> Dictionary:
	return UnlockSwapLayout.build_option_content_layout(rect)


func get_unlock_swap_chrome_receipt() -> Dictionary:
	return _unlock_swap_chrome.last_receipt.duplicate(true)


func _draw_unlock_swap_dialog(canvas: CanvasItem, runtime_state: Object, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	var swap: Dictionary = _get_dict(snapshot.get("pending_unlock_swap", {}))
	var candidates: Array = _get_array(swap.get("candidates", []))
	if candidates.is_empty():
		return
	var selected_index: int = clampi(int(snapshot.get("unlock_swap_selected_index", 0)), 0, candidates.size() - 1)
	var layout: Dictionary = runtime_state.build_unlock_swap_layout(view_size)
	var rects: Array = runtime_state.get_unlock_swap_option_rects(view_size)
	var mouse: Vector2 = runtime_state.get_status_hover_mouse_pos() if runtime_state.has_method("get_status_hover_mouse_pos") else Vector2(-1, -1)
	_unlock_swap_chrome.draw(canvas, swap, selected_index, layout, rects, icon_renderer, mouse)

func _draw_character_edge(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	if restriction == "":
		return
	var theme: Dictionary = _character_edge_theme(restriction, alpha, pulse)
	if theme.is_empty():
		return
	var main: Color = theme.get("main", Color(0.0, 0.0, 0.0, 0.0))
	var accent: Color = theme.get("accent", main)
	var highlight: Color = theme.get("highlight", accent)
	var fast_pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.0108)
	var marker: String = str(theme.get("marker", "energy"))

	# Inner glow band (Python parity: 7-layer inset, brightest near edge fading inward).
	for inset in range(1, 8):
		var band_alpha: float = clamp((0.42 + 0.22 * pulse) - float(inset) * 0.048, 0.0, 1.0) * alpha
		if band_alpha <= 0.003:
			continue
		canvas.draw_rect(rect.grow(-float(inset)), Color(main.r, main.g, main.b, band_alpha), false, 1.0)

	# Pulsing main accent border (stronger than the card's static border).
	var main_alpha: float = (0.65 + 0.25 * pulse) * alpha
	canvas.draw_rect(rect.grow(1.0), Color(accent.r, accent.g, accent.b, main_alpha), false, 2.0)

	# Inner highlight line (close to white at peak pulse).
	var hl_alpha: float = (0.34 + 0.26 * pulse) * alpha
	canvas.draw_rect(rect.grow(-3.0), Color(highlight.r, highlight.g, highlight.b, hl_alpha), false, 1.0)

	var corner_len: float = min(18.0, rect.size.x * 0.16)
	var corner_accent := Color(accent.r, accent.g, accent.b, (0.62 + 0.22 * pulse) * alpha)
	var corner_highlight := Color(highlight.r, highlight.g, highlight.b, (0.48 + 0.24 * pulse) * alpha)
	_draw_character_edge_corners(canvas, rect, corner_accent, corner_highlight, corner_len)

	if marker == "poison":
		_draw_viper_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	elif marker == "mecha":
		_draw_optimus_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	elif marker == "tactical":
		_draw_soldier_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)
	else:
		_draw_smasher_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)


func _draw_character_outer_glow(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	if restriction == "":
		return
	var theme: Dictionary = _character_edge_theme(restriction, alpha, pulse)
	if theme.is_empty():
		return
	var main: Color = theme.get("main", Color(0.0, 0.0, 0.0, 0.0))
	var sb: StyleBoxFlat = _get_back_glow_stylebox()
	var corner_radius: int = int(clamp(round(rect.size.y * 0.18), 8.0, 16.0))
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	for grow in [8.0, 6.0, 4.0, 2.0]:
		var alpha_byte: float = (50.0 - grow * 5.0) + pulse * 25.0
		var glow_alpha: float = clamp(alpha_byte / 255.0, 0.0, 1.0) * alpha
		if glow_alpha <= 0.003:
			continue
		sb.bg_color = Color(main.r, main.g, main.b, glow_alpha)
		canvas.draw_style_box(sb, rect.grow(grow))


func _get_back_glow_stylebox() -> StyleBoxFlat:
	if _back_glow_stylebox == null:
		_back_glow_stylebox = StyleBoxFlat.new()
		_back_glow_stylebox.anti_aliasing = true
		_back_glow_stylebox.anti_aliasing_size = 1.0
	return _back_glow_stylebox


func _character_edge_theme(restriction: String, alpha: float = 1.0, pulse: float = 0.5) -> Dictionary:
	match restriction:
		"smasher":
			return {
				"main": Color(0.0, 200.0 / 255.0, 1.0, alpha),
				"accent": Color(120.0 / 255.0, 240.0 / 255.0, 1.0, alpha),
				"highlight": Color(210.0 / 255.0, 1.0, 1.0, alpha),
				"marker": "energy",
				"pulse": pulse,
			}
		"viper":
			return {
				"main": Color(160.0 / 255.0, 0.0, 220.0 / 255.0, alpha),
				"accent": Color(200.0 / 255.0, 80.0 / 255.0, 1.0, alpha),
				"highlight": Color(240.0 / 255.0, 160.0 / 255.0, 1.0, alpha),
				"marker": "poison",
				"pulse": pulse,
			}
		"optimus":
			return {
				"main": Color(1.0, 140.0 / 255.0, 0.0, alpha),
				"accent": Color(1.0, 200.0 / 255.0, 80.0 / 255.0, alpha),
				"highlight": Color(1.0, 230.0 / 255.0, 150.0 / 255.0, alpha),
				"marker": "mecha",
				"pulse": pulse,
			}
		"soldier", "commando":
			return {
				"main": Color(80.0 / 255.0, 200.0 / 255.0, 60.0 / 255.0, alpha),
				"accent": Color(150.0 / 255.0, 240.0 / 255.0, 110.0 / 255.0, alpha),
				"highlight": Color(210.0 / 255.0, 1.0, 190.0 / 255.0, alpha),
				"marker": "tactical",
				"pulse": pulse,
			}
		_:
			return {}


func _draw_character_edge_corners(canvas: CanvasItem, rect: Rect2, accent: Color, highlight: Color, corner_len: float) -> void:
	var left: float = rect.position.x + 5.0
	var right: float = rect.end.x - 5.0
	var top: float = rect.position.y + 5.0
	var bottom: float = rect.end.y - 5.0
	var corners: Array[Dictionary] = [
		{"point": Vector2(left, top), "dir": Vector2(1.0, 1.0)},
		{"point": Vector2(right, top), "dir": Vector2(-1.0, 1.0)},
		{"point": Vector2(left, bottom), "dir": Vector2(1.0, -1.0)},
		{"point": Vector2(right, bottom), "dir": Vector2(-1.0, -1.0)},
	]
	for corner in corners:
		var point: Vector2 = corner.get("point", Vector2.ZERO)
		var dir: Vector2 = corner.get("dir", Vector2.ONE)
		canvas.draw_line(point, point + Vector2(corner_len * dir.x, 0.0), accent, 2.0)
		canvas.draw_line(point, point + Vector2(0.0, corner_len * dir.y), accent, 2.0)
		canvas.draw_line(point, point + Vector2(corner_len * 0.56 * dir.x, 0.0), highlight, 1.0)


func _draw_smasher_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	_pulse: float,
	fast_pulse: float
) -> void:
	# 4-corner lightning sparks (Python: 15-frame cycle, phases 0..9 render with
	# size 4 → 3 → 2 px depending on phase, brightest at phase 0).
	var phase_base: int = int(float(_get_draw_msec()) * 0.06)
	var corners: Array[Vector2] = [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - 7.0, rect.position.y + 6.0),
		Vector2(rect.position.x + 6.0, rect.end.y - 7.0),
		rect.end - Vector2(7.0, 7.0),
	]
	for ci in range(corners.size()):
		var spark_phase: int = (phase_base + ci * 5) % 15
		if spark_phase >= 10:
			continue
		var spark_alpha: float = clamp((220.0 - float(spark_phase) * 18.0) / 255.0, 0.0, 1.0) * alpha
		if spark_alpha <= 0.005:
			continue
		var spark_r: float = 4.0 if spark_phase < 3 else (3.0 if spark_phase < 6 else 2.0)
		if spark_phase < 3:
			canvas.draw_circle(corners[ci], spark_r + 1.0, Color(main.r, main.g, main.b, spark_alpha * 0.5))
		canvas.draw_circle(corners[ci], spark_r, Color(highlight.r, highlight.g, highlight.b, spark_alpha))

	# Top/bottom zig-zag energy lines (Python: 8 segments, jitter 3px).
	var top_y: float = rect.position.y + 2.0
	var bottom_y: float = rect.end.y - 3.0
	var inner_left: float = rect.position.x + 10.0
	var inner_w: float = rect.size.x - 20.0
	var line_alpha: float = clamp((90.0 + 50.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	var energy_color := Color(accent.r, accent.g, accent.b, line_alpha)
	var time_ms: float = float(_get_draw_msec())
	for si in range(8):
		var sx1: float = inner_left + inner_w * float(si) / 8.0
		var sx2: float = inner_left + inner_w * float(si + 1) / 8.0
		var jitter: float = sin(time_ms * 0.024 + float(si) * 1.2) * 3.0
		canvas.draw_line(Vector2(sx1, top_y + jitter), Vector2(sx2, top_y - jitter), energy_color, 1.0)
		canvas.draw_line(Vector2(sx1, bottom_y - jitter), Vector2(sx2, bottom_y + jitter), energy_color, 1.0)

	# Left/right vertical electric lines (Python: 5 segments, jitter 2px, dimmer).
	var inner_top: float = rect.position.y + 10.0
	var inner_h: float = rect.size.y - 20.0
	var side_alpha: float = clamp((70.0 + 40.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	var side_color := Color(main.r, main.g, main.b, side_alpha)
	for si in range(5):
		var sy1: float = inner_top + inner_h * float(si) / 5.0
		var sy2: float = inner_top + inner_h * float(si + 1) / 5.0
		var jitter: float = sin(time_ms * 0.021 + float(si) * 1.8) * 2.0
		canvas.draw_line(Vector2(rect.position.x + 2.0 + jitter, sy1), Vector2(rect.position.x + 2.0 - jitter, sy2), side_color, 1.0)
		canvas.draw_line(Vector2(rect.end.x - 3.0 - jitter, sy1), Vector2(rect.end.x - 3.0 + jitter, sy2), side_color, 1.0)


func _draw_viper_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	_pulse: float,
	_fast_pulse: float
) -> void:
	# 12 poison smoke particles travelling along the perimeter (Python parity).
	var poison_count := 12
	var time_ms: float = float(_get_draw_msec())
	var inset := 4.0
	var inner_w: float = max(1.0, rect.size.x - inset * 2.0)
	var inner_h: float = max(1.0, rect.size.y - inset * 2.0)
	var perim: float = 2.0 * (inner_w + inner_h)
	for pi in range(poison_count):
		var vt: float = fmod(time_ms * 0.0015 + float(pi) * (TAU / float(poison_count)), TAU)
		if vt < 0.0:
			vt += TAU
		var pos_on_perim: float = (vt / TAU) * perim
		var px: float = 0.0
		var py: float = 0.0
		if pos_on_perim < inner_w:
			px = rect.position.x + inset + pos_on_perim
			py = rect.position.y + 3.0
		elif pos_on_perim < inner_w + inner_h:
			px = rect.end.x - inset
			py = rect.position.y + inset + (pos_on_perim - inner_w)
		elif pos_on_perim < 2.0 * inner_w + inner_h:
			px = rect.end.x - inset - (pos_on_perim - inner_w - inner_h)
			py = rect.end.y - inset
		else:
			px = rect.position.x + 3.0
			py = rect.end.y - inset - (pos_on_perim - 2.0 * inner_w - inner_h)
		var p_alpha: float = clamp((160.0 + 70.0 * sin(time_ms * 0.009 + float(pi))) / 255.0, 0.0, 1.0) * alpha
		if p_alpha <= 0.005:
			continue
		var pr: float = 3.0 if pi % 4 == 0 else 2.0
		var pc: Color = highlight if pi % 3 == 0 else accent
		# Soft halo around bigger particles.
		if pr >= 3.0:
			canvas.draw_circle(Vector2(px, py), pr + 2.0, Color(main.r, main.g, main.b, p_alpha * 0.33))
		canvas.draw_circle(Vector2(px, py), pr, Color(pc.r, pc.g, pc.b, p_alpha))

	# 4 corner poison puddles (Python: dim outer pool + bright inner core).
	var v_corners: Array[Vector2] = [
		rect.position + Vector2(6.0, 6.0),
		Vector2(rect.end.x - 7.0, rect.position.y + 6.0),
		Vector2(rect.position.x + 6.0, rect.end.y - 7.0),
		rect.end - Vector2(7.0, 7.0),
	]
	for vi in range(v_corners.size()):
		var va: float = clamp((100.0 + 60.0 * sin(time_ms * 0.0048 + float(vi) * 1.5)) / 255.0, 0.0, 1.0) * alpha
		if va <= 0.005:
			continue
		canvas.draw_circle(v_corners[vi], 4.0, Color(main.r, main.g, main.b, va * 0.5))
		canvas.draw_circle(v_corners[vi], 2.0, Color(accent.r, accent.g, accent.b, va))


func _draw_optimus_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	pulse: float,
	_fast_pulse: float
) -> void:
	# L-shape gear/circuit corner decorations (Python: 4 corners, 2 thick + 2 thin lines each).
	var corner_len: float = 14.0
	var ca: float = clamp((180.0 + 60.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if ca > 0.005:
		var ax := Color(accent.r, accent.g, accent.b, ca)
		var hx := Color(highlight.r, highlight.g, highlight.b, ca * 0.5)
		var lx: float = rect.position.x
		var rx: float = rect.end.x
		var ty: float = rect.position.y
		var by: float = rect.end.y
		# top-left
		canvas.draw_line(Vector2(lx + 3.0, ty + 6.0), Vector2(lx + 3.0, ty + 6.0 + corner_len), ax, 2.0)
		canvas.draw_line(Vector2(lx + 3.0, ty + 6.0), Vector2(lx + 3.0 + corner_len, ty + 6.0), ax, 2.0)
		canvas.draw_line(Vector2(lx + 5.0, ty + 8.0), Vector2(lx + 5.0, ty + 8.0 + corner_len - 4.0), hx, 1.0)
		canvas.draw_line(Vector2(lx + 5.0, ty + 8.0), Vector2(lx + 5.0 + corner_len - 4.0, ty + 8.0), hx, 1.0)
		# top-right
		canvas.draw_line(Vector2(rx - 4.0, ty + 6.0), Vector2(rx - 4.0, ty + 6.0 + corner_len), ax, 2.0)
		canvas.draw_line(Vector2(rx - 4.0, ty + 6.0), Vector2(rx - 4.0 - corner_len, ty + 6.0), ax, 2.0)
		canvas.draw_line(Vector2(rx - 6.0, ty + 8.0), Vector2(rx - 6.0, ty + 8.0 + corner_len - 4.0), hx, 1.0)
		canvas.draw_line(Vector2(rx - 6.0, ty + 8.0), Vector2(rx - 6.0 - corner_len + 4.0, ty + 8.0), hx, 1.0)
		# bottom-left
		canvas.draw_line(Vector2(lx + 3.0, by - 7.0), Vector2(lx + 3.0, by - 7.0 - corner_len), ax, 2.0)
		canvas.draw_line(Vector2(lx + 3.0, by - 7.0), Vector2(lx + 3.0 + corner_len, by - 7.0), ax, 2.0)
		canvas.draw_line(Vector2(lx + 5.0, by - 9.0), Vector2(lx + 5.0, by - 9.0 - corner_len + 4.0), hx, 1.0)
		canvas.draw_line(Vector2(lx + 5.0, by - 9.0), Vector2(lx + 5.0 + corner_len - 4.0, by - 9.0), hx, 1.0)
		# bottom-right
		canvas.draw_line(Vector2(rx - 4.0, by - 7.0), Vector2(rx - 4.0, by - 7.0 - corner_len), ax, 2.0)
		canvas.draw_line(Vector2(rx - 4.0, by - 7.0), Vector2(rx - 4.0 - corner_len, by - 7.0), ax, 2.0)
		canvas.draw_line(Vector2(rx - 6.0, by - 9.0), Vector2(rx - 6.0, by - 9.0 - corner_len + 4.0), hx, 1.0)
		canvas.draw_line(Vector2(rx - 6.0, by - 9.0), Vector2(rx - 6.0 - corner_len + 4.0, by - 9.0), hx, 1.0)

	# 6 top/bottom circuit dots (Python: pulsing per-dot phase).
	var time_ms: float = float(_get_draw_msec())
	for di in range(6):
		var dx: float = rect.position.x + rect.size.x * float(di + 1) / 7.0
		var dp: float = sin(time_ms * 0.009 + float(di) * 0.9)
		var da: float = clamp((130.0 + 70.0 * dp) / 255.0, 0.0, 1.0) * alpha
		if da <= 0.005:
			continue
		var dr: float = 2.0 if dp > 0.5 else 1.0
		canvas.draw_circle(Vector2(dx, rect.position.y + 4.0), dr, Color(accent.r, accent.g, accent.b, da))
		canvas.draw_circle(Vector2(dx, rect.end.y - 5.0), dr, Color(accent.r, accent.g, accent.b, da))

	# Vertical-sweeping scanline.
	var scan_pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0036)
	var scan_y: float = rect.position.y + 6.0 + (rect.size.y - 12.0) * scan_pulse
	var scan_alpha: float = clamp((40.0 + 25.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if scan_alpha > 0.004:
		canvas.draw_line(
			Vector2(rect.position.x + 4.0, scan_y),
			Vector2(rect.end.x - 5.0, scan_y),
			Color(main.r, main.g, main.b, scan_alpha),
			1.0
		)


func _draw_soldier_edge_marks(
	canvas: CanvasItem,
	rect: Rect2,
	main: Color,
	accent: Color,
	highlight: Color,
	alpha: float,
	pulse: float,
	fast_pulse: float
) -> void:
	# 4 corner tactical crosses with bright center dot.
	var marker_corners: Array[Vector2] = [
		rect.position + Vector2(9.0, 9.0),
		Vector2(rect.end.x - 10.0, rect.position.y + 9.0),
		Vector2(rect.position.x + 9.0, rect.end.y - 10.0),
		rect.end - Vector2(10.0, 10.0),
	]
	var ma: float = clamp((180.0 + 60.0 * fast_pulse) / 255.0, 0.0, 1.0) * alpha
	if ma > 0.005:
		var marker_color := Color(accent.r, accent.g, accent.b, ma)
		var center_color := Color(highlight.r, highlight.g, highlight.b, ma)
		for mc in marker_corners:
			canvas.draw_line(mc + Vector2(-4.0, 0.0), mc + Vector2(4.0, 0.0), marker_color, 2.0)
			canvas.draw_line(mc + Vector2(0.0, -4.0), mc + Vector2(0.0, 4.0), marker_color, 2.0)
			canvas.draw_circle(mc, 1.4, center_color)

	# Vertical dashed side lines.
	var dash_len: float = 5.0
	var gap: float = 5.0
	var dl_a: float = clamp((100.0 + 50.0 * pulse) / 255.0, 0.0, 1.0) * alpha
	if dl_a <= 0.005:
		return
	var dash_color := Color(main.r, main.g, main.b, dl_a)

	var dy: float = rect.position.y + 16.0
	var dy_end: float = rect.end.y - 16.0
	while dy < dy_end:
		var dy_stop: float = min(dy + dash_len, dy_end)
		canvas.draw_line(Vector2(rect.position.x + 2.0, dy), Vector2(rect.position.x + 2.0, dy_stop), dash_color, 2.0)
		canvas.draw_line(Vector2(rect.end.x - 3.0, dy), Vector2(rect.end.x - 3.0, dy_stop), dash_color, 2.0)
		dy += dash_len + gap

	# Horizontal dashed top/bottom lines (Python parity addition).
	var dx: float = rect.position.x + 16.0
	var dx_end: float = rect.end.x - 16.0
	while dx < dx_end:
		var dx_stop: float = min(dx + dash_len, dx_end)
		canvas.draw_line(Vector2(dx, rect.position.y + 2.0), Vector2(dx_stop, rect.position.y + 2.0), dash_color, 1.0)
		canvas.draw_line(Vector2(dx, rect.end.y - 3.0), Vector2(dx_stop, rect.end.y - 3.0), dash_color, 1.0)
		dx += dash_len + gap


# Soft golden surround halo for mythic perks. MUST be drawn BEHIND the card/cell
# (before its opaque bg) -- drawn on top it would veil the whole interior in an amber
# haze. Fills rounded styleboxes larger than `rect`; the bg then masks the inner portion
# so only the outer bloom ring shows and the interior stays clean.
func _draw_mythic_ornament_glow(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	if alpha <= 0.003:
		return
	intensity = clampf(intensity, 0.0, 1.0)
	var time_ms: float = float(_get_draw_msec())
	var pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0042)
	var ref: float = min(rect.size.x, rect.size.y)
	var scale_ref: float = clampf(ref / 120.0, 0.42, 1.0)
	var sb: StyleBoxFlat = _get_back_glow_stylebox()
	var corner_radius: int = int(clamp(round(ref * 0.16), 6.0, 18.0))
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	var bloom_base: float = (0.11 + 0.13 * pulse) * (0.58 + 0.42 * intensity)
	for grow in [16.0, 11.0, 7.0, 3.0]:
		var g: float = grow * scale_ref
		var bloom_alpha: float = clampf(bloom_base - g * 0.0048, 0.0, 1.0) * alpha
		if bloom_alpha <= 0.003:
			continue
		sb.bg_color = Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, bloom_alpha)
		canvas.draw_style_box(sb, rect.grow(g))


# Golden FRAME ornament for mythic perks: ornate double frame, corner filigree with gem
# studs, orbiting sparkles, and a crown gem (large surfaces only). Every draw sits ON the
# rect edge or OUTSIDE it, so the card/cell interior is never tinted. Draw this AFTER the
# card bg/icon/text; pair it with _draw_mythic_ornament_glow behind.
func _draw_mythic_ornament_frame(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	if alpha <= 0.003:
		return
	intensity = clampf(intensity, 0.0, 1.0)
	var time_ms: float = float(_get_draw_msec())
	var pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0042)
	var fast_pulse: float = 0.5 + 0.5 * sin(time_ms * 0.0091)
	var ref: float = min(rect.size.x, rect.size.y)
	var scale_ref: float = clampf(ref / 120.0, 0.42, 1.0)

	# Ornate double frame.
	var outer := rect.grow(2.0 * scale_ref)
	canvas.draw_rect(outer, Color(MYTHIC_GOLD_DEEP.r, MYTHIC_GOLD_DEEP.g, MYTHIC_GOLD_DEEP.b, (0.72 + 0.20 * pulse) * alpha), false, max(1.6, 2.6 * scale_ref))
	canvas.draw_rect(rect.grow(-1.5 * scale_ref), Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, (0.50 + 0.28 * pulse) * alpha), false, max(1.0, 1.4 * scale_ref))

	# Corner filigree brackets + gem studs.
	var corner_len: float = clampf(ref * 0.22, 9.0, 30.0)
	var inset: float = 3.0 * scale_ref
	var lx: float = rect.position.x + inset
	var rx: float = rect.end.x - inset
	var ty: float = rect.position.y + inset
	var by: float = rect.end.y - inset
	var bracket := Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, (0.80 + 0.18 * pulse) * alpha)
	var shine := Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, (0.58 + 0.32 * fast_pulse) * alpha)
	var bracket_w: float = max(1.6, 2.4 * scale_ref)
	var corners: Array = [
		[Vector2(lx, ty), Vector2(1.0, 1.0)],
		[Vector2(rx, ty), Vector2(-1.0, 1.0)],
		[Vector2(lx, by), Vector2(1.0, -1.0)],
		[Vector2(rx, by), Vector2(-1.0, -1.0)],
	]
	var gem_r: float = max(1.8, 2.8 * scale_ref)
	for corner in corners:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		canvas.draw_line(p, p + Vector2(corner_len * d.x, 0.0), bracket, bracket_w)
		canvas.draw_line(p, p + Vector2(0.0, corner_len * d.y), bracket, bracket_w)
		canvas.draw_line(p + Vector2(2.0 * d.x, 2.0 * d.y), p + Vector2(corner_len * 0.58 * d.x, 2.0 * d.y), shine, max(1.0, bracket_w * 0.5))
		canvas.draw_circle(p, gem_r, Color(MYTHIC_GOLD_DEEP.r, MYTHIC_GOLD_DEEP.g, MYTHIC_GOLD_DEEP.b, alpha))
		canvas.draw_circle(p, gem_r * 0.5, shine)

	# Orbiting golden sparkles on a path just outside the frame.
	var sparkle_path := rect.grow(3.5 * scale_ref)
	var count: int = MYTHIC_ORNAMENT_SPARKLE_COUNT if ref >= MYTHIC_ORNAMENT_CROWN_MIN_REF else MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT
	var perim: float = 2.0 * (sparkle_path.size.x + sparkle_path.size.y)
	for si in range(count):
		var travel: float = fmod(time_ms * 0.00017 + float(si) / float(count), 1.0) * perim
		var sp: Vector2 = _perimeter_point(sparkle_path, travel)
		var twinkle: float = 0.5 + 0.5 * sin(time_ms * 0.006 + float(si) * 1.7)
		var s_alpha: float = clampf((0.34 + 0.66 * twinkle) * (0.68 + 0.32 * intensity), 0.0, 1.0) * alpha
		if s_alpha <= 0.02:
			continue
		_draw_gold_sparkle(canvas, sp, (2.4 + 1.7 * twinkle) * scale_ref, s_alpha)

	# Crown gem accent (large surfaces only -- skipped on the compact tray cell).
	if ref >= MYTHIC_ORNAMENT_CROWN_MIN_REF:
		var crown_center := Vector2(rect.get_center().x, rect.position.y - 7.0 * scale_ref)
		var gs: float = (5.0 + 0.8 * pulse) * scale_ref
		var gem := PackedVector2Array([
			crown_center + Vector2(0.0, -gs * 1.35),
			crown_center + Vector2(gs, 0.0),
			crown_center + Vector2(0.0, gs * 1.35),
			crown_center + Vector2(-gs, 0.0),
		])
		canvas.draw_circle(crown_center, gs * 2.0, Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, 0.42 * alpha))
		canvas.draw_colored_polygon(gem, Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, alpha))
		canvas.draw_circle(crown_center, gs * 0.42, Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, alpha))


# Classic 8-point gold twinkle: soft halo, crossed rays, bright core. Convex-only
# draws (circles + lines) so there is no concave-polygon triangulation risk.
func _draw_gold_sparkle(canvas: CanvasItem, center: Vector2, size: float, alpha: float) -> void:
	canvas.draw_circle(center, size * 1.7, Color(MYTHIC_GOLD_AMBER.r, MYTHIC_GOLD_AMBER.g, MYTHIC_GOLD_AMBER.b, alpha * 0.32))
	var ray := Color(MYTHIC_GOLD_HIGHLIGHT.r, MYTHIC_GOLD_HIGHLIGHT.g, MYTHIC_GOLD_HIGHLIGHT.b, alpha)
	var diag_ray := Color(MYTHIC_GOLD_BRIGHT.r, MYTHIC_GOLD_BRIGHT.g, MYTHIC_GOLD_BRIGHT.b, alpha * 0.72)
	canvas.draw_line(center - Vector2(size, 0.0), center + Vector2(size, 0.0), ray, 1.3)
	canvas.draw_line(center - Vector2(0.0, size), center + Vector2(0.0, size), ray, 1.3)
	var diag: float = size * 0.52
	canvas.draw_line(center - Vector2(diag, diag), center + Vector2(diag, diag), diag_ray, 0.9)
	canvas.draw_line(center - Vector2(diag, -diag), center + Vector2(diag, -diag), diag_ray, 0.9)
	canvas.draw_circle(center, max(1.0, size * 0.34), ray)


# Walk the perimeter of `r` by `dist` pixels (clockwise from the top-left corner).
func _perimeter_point(r: Rect2, dist: float) -> Vector2:
	var w: float = max(1.0, r.size.x)
	var h: float = max(1.0, r.size.y)
	var d: float = fposmod(dist, 2.0 * (w + h))
	if d < w:
		return Vector2(r.position.x + d, r.position.y)
	d -= w
	if d < h:
		return Vector2(r.end.x, r.position.y + d)
	d -= h
	if d < w:
		return Vector2(r.end.x - d, r.end.y)
	d -= w
	return Vector2(r.position.x, r.end.y - d)


# Per-card description columns (2026-07-09 request): instead of one shared panel
# that only shows the selected/hovered perk, every perk's description is laid out
# at once in a column directly under its own card. The selected card's column is
# brighter. Wrapped lines are cached and only recomputed when the choice set or
# card width changes (the modal redraws every frame for its animation).
# MC-D (사용자 결정 2026-09-12): 무공 카드 설명 영역은 호버 여부로 내용이 바뀐다.
# 평소 = 본문(detail)만, 호버 = 성급별 능력치 행(제공 성급 강조) + fine_print. 떠 있는
# 툴팁 패널 대신 카드 안에서 전환한다. `hovered_index` 는 실제 마우스가 올라간 카드
# (시작/보상 카드) 또는 레거시 모달의 포커스 카드다. 두 변형은 캐시에 미리 감겨 있어
# 호버 프레임에 wrap/할당이 없다(GRT-003).
func _draw_per_card_descriptions(canvas: CanvasItem, runtime_state: Object, choices: Array, selected_index: int, layout: Dictionary, animation_time: float, hovered_index: int = -1) -> void:
	if choices.is_empty():
		return
	var alpha: float = clamp(animation_time / 0.3, 0.0, 1.0)
	if alpha <= 0.001:
		return
	var card_size: Vector2 = _get_vector2(layout.get("card_size", Vector2(250.0, 126.0)))
	var cards_start: Vector2 = _get_vector2(layout.get("cards_start", Vector2.ZERO))
	var card_gap: float = float(layout.get("card_gap", 16.0))
	var desc_rect: Rect2 = _get_rect2(layout.get("desc_rect", Rect2()))
	if card_size.x <= 0.0 or desc_rect.size.y <= 0.0:
		return
	_ensure_card_desc_cache(choices, card_size.x, runtime_state, desc_rect.size.y)
	_last_card_desc_hovered_index = -1
	for i in range(min(choices.size(), _card_desc_cache.size())):
		var choice: Dictionary = _get_dict(choices[i])
		if bool(choice.get("reward_pick_spent", false)) or bool(choice.get("start_card_absorbing", false)):
			continue
		var col_x: float = cards_start.x + float(i) * (card_size.x + card_gap)
		var block := Rect2(Vector2(col_x, desc_rect.position.y), Vector2(card_size.x, desc_rect.size.y))
		var hovered := i == hovered_index and _card_desc_hover_swaps(_get_dict(_card_desc_cache[i]))
		if hovered:
			_last_card_desc_hovered_index = i
		_draw_card_description_block(canvas, choice, _get_dict(_card_desc_cache[i]), block, i == selected_index, alpha, hovered)


# 마우스가 올라간 카드 인덱스(시작/보상 카드 공용). 흡수 중·소비된 카드는 -1.
func _hovered_card_index(view_model: Dictionary, mouse_pos: Vector2) -> int:
	var choices := _get_array(view_model.get("choices", []))
	var rects := _get_array(view_model.get("card_rects", []))
	for index in range(mini(choices.size(), rects.size())):
		if not (choices[index] is Dictionary) or not (rects[index] is Rect2):
			continue
		if not _get_rect2(rects[index]).has_point(mouse_pos):
			continue
		var choice := _get_dict(choices[index])
		if bool(choice.get("reward_pick_spent", false)) or bool(choice.get("reward_pick_absorbing", false)) or bool(choice.get("start_card_absorbing", false)):
			return -1
		return index
	return -1


static func _card_desc_hover_swaps(cached: Dictionary) -> bool:
	var hover_value: Variant = cached.get("hover", {})
	return hover_value is Dictionary and bool((hover_value as Dictionary).get("swaps", false))


func _draw_card_description_block(canvas: CanvasItem, choice: Dictionary, cached: Dictionary, rect: Rect2, selected: bool, alpha: float, hovered: bool = false) -> void:
	var icon_color: Color = _get_color(choice.get("icon_color", Color.WHITE))
	var accent_lines: Array = _get_array(cached.get("accent_lines", []))
	var body_lines: Array = _get_array(cached.get("body_lines", []))
	var accent_segment_lines: Array = _get_array(cached.get("accent_segment_lines", []))
	var body_segment_lines: Array = _get_array(cached.get("body_segment_lines", []))
	var font_size: int = int(cached.get("font_size", 14))
	var fine_print_gap_index := -1
	if hovered and _card_desc_hover_swaps(cached):
		var hover: Dictionary = _get_dict(cached.get("hover", {}))
		accent_lines = []
		accent_segment_lines = []
		body_lines = _get_array(hover.get("lines", []))
		body_segment_lines = _get_array(hover.get("segment_lines", []))
		font_size = int(hover.get("font_size", font_size))
		fine_print_gap_index = int(hover.get("fine_print_gap_index", -1))
	var line_h: float = float(font_size + 4)
	var box := Rect2(rect.position + Vector2(14.0, 3.0), rect.size - Vector2(28.0, 6.0))
	if selected:
		canvas.draw_rect(box, Color(188.0 / 255.0, 143.0 / 255.0, 66.0 / 255.0, 0.055 * alpha))
	var rule_color := Color(94.0 / 255.0, 70.0 / 255.0, 42.0 / 255.0, (0.56 if selected else 0.34) * alpha)
	canvas.draw_line(box.position, Vector2(box.end.x, box.position.y), rule_color, 1.0)
	var seal_center := box.position + Vector2(4.0, 7.0)
	canvas.draw_circle(seal_center, 2.3, Color(icon_color.r, icon_color.g, icon_color.b, 0.60 * alpha))

	var text_x: float = box.position.x + 8.0
	var y: float = box.position.y + float(font_size) + 8.0

	var body_color := Color(CARD_DESCRIPTION_BODY_COLOR.r, CARD_DESCRIPTION_BODY_COLOR.g, CARD_DESCRIPTION_BODY_COLOR.b, 0.96 * alpha)
	var emphasis_color := Color(CARD_DESCRIPTION_EMPHASIS_COLOR.r, CARD_DESCRIPTION_EMPHASIS_COLOR.g, CARD_DESCRIPTION_EMPHASIS_COLOR.b, alpha)
	for line_index in range(accent_lines.size()):
		var segments: Array = (
			_get_array(accent_segment_lines[line_index])
			if line_index < accent_segment_lines.size()
			else RuntimePerkDescriptionEmphasis.split_segments(str(accent_lines[line_index]))
		)
		_draw_card_description_segments(canvas, segments, Vector2(text_x, y), font_size, body_color, emphasis_color)
		y += line_h

	if not body_lines.is_empty():
		if not accent_lines.is_empty():
			y += 2.0
		for line_index in range(body_lines.size()):
			if line_index == fine_print_gap_index:
				y += CARD_HOVER_FINE_PRINT_GAP
			var segments: Array = (
				_get_array(body_segment_lines[line_index])
				if line_index < body_segment_lines.size()
				else RuntimePerkDescriptionEmphasis.split_segments(str(body_lines[line_index]))
			)
			_draw_card_description_segments(canvas, segments, Vector2(text_x, y), font_size, body_color, emphasis_color)
			y += line_h


func _draw_card_description_segments(
	canvas: CanvasItem,
	segments: Array,
	baseline: Vector2,
	font_size: int,
	body_color: Color,
	emphasis_color: Color
) -> void:
	var font := _get_font()
	if font == null:
		return
	var x := baseline.x
	for segment_value in segments:
		if not (segment_value is Dictionary):
			continue
		var segment := segment_value as Dictionary
		var text := str(segment.get("text", ""))
		if text == "":
			continue
		var color := emphasis_color if bool(segment.get("emphasized", false)) else body_color
		canvas.draw_string(font, Vector2(x, baseline.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
		x += _get_text_size(font, text, font_size).x


# Rebuilds the wrapped description lines only when the choice set or card width
# changes; the per-frame draw path then just blits the cached lines.
#
# Layout intent (2026-07-09 readability pass): the card already shows the name and
	# the 경지/비급/즉시/골드 tag, so the description column does NOT repeat them. It shows
# at most two tiers:
#  - accent = the numeric effect (`description`), highlighted, ONLY for scaling perks
	#    where the number is the point (성급-tagged). Unlock/instant/gold perks skip it
#    because their `description` just restates the card name ("빙혼비격 초식 비급").
#  - body = the friendly `detail` sentence. Falls back to `description` when `detail`
#    is absent or collapses to the same text (the non-Korean locale summary case).
func _ensure_card_desc_cache(
	choices: Array,
	card_width: float,
	runtime_state: Object = null,
	description_height: float = -1.0
) -> void:
	var signature: int = hash([
		hash(choices),
		int(round(card_width)),
		int(round(description_height)),
		_perk_polish_cache_signature(runtime_state),
	])
	if signature == _card_desc_cache_signature and not _card_desc_cache.is_empty():
		return
	_card_desc_cache_signature = signature
	_card_desc_cache = []
	var inner_width: float = max(20.0, card_width - 44.0)
	var compact_many_cards: bool = choices.size() >= 5 and card_width < 160.0
	# S2 keeps the normal 18px target, but a single exhaustive mechanics card
	# (사독귀일) needs the established compact-card 10px floor to retain every row.
	# The catalog seal records which entries reach this floor across all locales.
	var minimum_font_size := 10
	var description_font_size: int = clampi(int(round(card_width / 16.4)), minimum_font_size, 18)
	var legacy_body_line_limit := 2 if compact_many_cards else 3
	for choice_value in choices:
		var choice: Dictionary = _get_dict(choice_value)
		var description := str(choice.get("description", ""))
		description = LanguageSettings.translate_text(description)
		description = RuntimePerkOverflowDescriptions.append_polish_delta(
			description,
			str(choice.get("id", "")),
			int(choice.get("next_level", choice.get("level", 1))),
			runtime_state
		)
		var detail := LanguageSettings.translate_text(str(choice.get("detail", "")))
		var has_distinct_detail: bool = detail != "" and detail.strip_edges() != description.strip_edges()
		# Training has no Mugong level by contract, but its repeatable stat delta is
		# still the primary card information and must retain the numeric accent.
		var is_training: bool = bool(choice.get("is_physique_training", false))
		var is_scaling: bool = _is_scaling_perk_choice(choice)
		var accent_text := ""
		var body_text := ""
		if is_training and has_distinct_detail:
			accent_text = description
			body_text = detail
		elif has_distinct_detail:
			# MC-D: 성급 무공의 수치 줄은 카드 면(평소)에서 빠지고 호버 변형으로 간다.
			body_text = detail
		else:
			body_text = description
		var fitted: Dictionary = _fit_card_description_text(
			accent_text,
			body_text,
			description_font_size,
			minimum_font_size,
			inner_width,
			description_height,
			legacy_body_line_limit
		)
		var accent_wrap: Dictionary = fitted.get("accent_wrap", _empty_wrap_result())
		var body_wrap: Dictionary = fitted.get("body_wrap", _empty_wrap_result())
		# Collapsed summaries (non-Korean fallback: description == detail) carry no
		# distinct rank text, so they never swap into a rank list.
		var hover: Dictionary = _build_card_hover_variant(
			choice,
			runtime_state,
			is_scaling and not is_training and has_distinct_detail,
			description,
			body_text,
			description_font_size,
			minimum_font_size,
			inner_width,
			description_height
		)
		_card_desc_cache.append({
			"font_size": int(fitted.get("font_size", description_font_size)),
			"accent_lines": accent_wrap.get("lines", []),
			"body_lines": body_wrap.get("lines", []),
			"accent_segment_lines": RuntimePerkDescriptionEmphasis.split_lines(accent_wrap.get("lines", [])),
			"body_segment_lines": RuntimePerkDescriptionEmphasis.split_lines(body_wrap.get("lines", [])),
			"source_line_count": int(accent_wrap.get("source_line_count", 0)) + int(body_wrap.get("source_line_count", 0)),
			"appended_line_count": int(accent_wrap.get("appended_line_count", 0)) + int(body_wrap.get("appended_line_count", 0)),
			"discarded_line_count": int(accent_wrap.get("discarded_line_count", 0)) + int(body_wrap.get("discarded_line_count", 0)),
			"discarded_character_count": int(accent_wrap.get("discarded_character_count", 0)) + int(body_wrap.get("discarded_character_count", 0)),
			"required_text_height": float(fitted.get("required_text_height", 0.0)),
			"available_text_height": float(fitted.get("available_text_height", 0.0)),
			"fits_height": bool(fitted.get("fits_height", true)),
			"hover": hover,
		})


# MC-D 호버 변형. 성급 무공 = 1성~최대 성급(제공 성급이 오버플로면 그 성급까지)의
# 능력치 행, 제공 성급 행은 줄 전체 강조. 그 아래 6px 띄우고 fine_print 행.
# 비성급 카드(비급·화기·절세·즉시·골드) = 본문 + fine_print (fine_print 없으면 전환 없음).
# 예산(카드 설명 영역, 폰트 하한 10px)을 넘기면 fine_print 부터 통째로 생략하고 그래도
# 넘기면 폰트 하한에서 `fits_height=false` 를 남긴다. 잘라 그리지 않는다(GRT-021).
func _build_card_hover_variant(
	choice: Dictionary,
	runtime_state: Object,
	is_scaling_mugong: bool,
	offered_description: String,
	rest_body_text: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float
) -> Dictionary:
	var fine_print := LanguageSettings.translate_text(str(choice.get("fine_print", ""))).strip_edges()
	var rows: Array = []  # [{text, offered}]
	var rank_row_count := 0
	if is_scaling_mugong:
		var perk_id := str(choice.get("id", ""))
		var descriptions: Dictionary = _get_dict(choice.get("descriptions", {}))
		var max_level := maxi(1, int(choice.get("max_level", 1)))
		var offered := maxi(1, int(choice.get("next_level", choice.get("level", 1))))
		var top_rank := maxi(max_level, offered)
		for rank in range(1, top_rank + 1):
			var text := ""
			if rank == offered and offered_description.strip_edges() != "":
				text = offered_description
			else:
				text = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(perk_id, descriptions, rank, runtime_state)
			if text.strip_edges() == "":
				continue
			rows.append({
				"text": "%s: %s" % [LanguageSettings.format_mugong_level(rank, max_level), text],
				"offered": rank == offered,
			})
		rank_row_count = rows.size()
	else:
		if fine_print == "":
			return {"swaps": false, "lines": [], "segment_lines": [], "rank_row_count": 0, "fine_print_line_count": 0, "fine_print_omitted": false, "fits_height": true, "font_size": preferred_font_size}
		if rest_body_text.strip_edges() != "":
			rows.append({"text": rest_body_text, "offered": false})
	if rows.is_empty() and fine_print == "":
		return {"swaps": false, "lines": [], "segment_lines": [], "rank_row_count": 0, "fine_print_line_count": 0, "fine_print_omitted": false, "fits_height": true, "font_size": preferred_font_size}
	var fitted := _fit_card_hover_text(rows, fine_print, preferred_font_size, minimum_font_size, inner_width, description_height)
	var lines: Array = []
	var segment_lines: Array = []
	var offered_line_indices: Array = []
	var row_wraps: Array = fitted.get("row_wraps", [])
	for row_index in range(row_wraps.size()):
		var wrap: Dictionary = _get_dict(row_wraps[row_index])
		var offered := bool(_get_dict(rows[row_index]).get("offered", false))
		for line_value in _get_array(wrap.get("lines", [])):
			var line := str(line_value)
			var segments: Array = RuntimePerkDescriptionEmphasis.split_segments(line)
			if offered:
				# 제공 성급 행은 줄 전체를 강조색으로. 토큰 분할은 유지해 공용 강조 소유자의
				# 수치 세그먼트 계약(S3 씰)이 그대로 관통한다.
				offered_line_indices.append(lines.size())
				var emphasized: Array = []
				for segment_value in segments:
					var segment: Dictionary = _get_dict(segment_value).duplicate()
					segment["emphasized"] = true
					emphasized.append(segment)
				segments = emphasized
			segment_lines.append(segments)
			lines.append(line)
	var fine_wrap: Dictionary = _get_dict(fitted.get("fine_wrap", _empty_wrap_result()))
	var fine_lines: Array = _get_array(fine_wrap.get("lines", []))
	var rank_line_count := lines.size()
	if not fine_lines.is_empty():
		for line_value in fine_lines:
			segment_lines.append(RuntimePerkDescriptionEmphasis.split_segments(str(line_value)))
			lines.append(str(line_value))
	return {
		"swaps": true,
		"font_size": int(fitted.get("font_size", preferred_font_size)),
		"lines": lines,
		"segment_lines": segment_lines,
		"rank_row_count": rank_row_count,
		"rank_line_count": rank_line_count,
		"offered_line_indices": offered_line_indices,
		"fine_print_line_count": fine_lines.size(),
		"fine_print_omitted": bool(fitted.get("fine_print_omitted", false)),
		"fine_print_gap_index": rank_line_count if not fine_lines.is_empty() and rank_line_count > 0 else -1,
		"appended_line_count": lines.size(),
		"discarded_line_count": int(fitted.get("discarded_line_count", 0)),
		"required_text_height": float(fitted.get("required_text_height", 0.0)),
		"available_text_height": float(fitted.get("available_text_height", 0.0)),
		"fits_height": bool(fitted.get("fits_height", true)),
	}


func _fit_card_hover_text(
	rows: Array,
	fine_print: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float
) -> Dictionary:
	var available_text_height := INF if description_height <= 0.0 else maxf(0.0, description_height - 6.0)
	var attempts: Array = [true, false] if fine_print != "" else [false]
	var last: Dictionary = {}
	for with_fine in attempts:
		for candidate_font_size in range(preferred_font_size, minimum_font_size - 1, -1):
			var row_wraps: Array = []
			var row_line_count := 0
			var discarded := 0
			for row_value in rows:
				var wrap := _wrap_text_px_with_budget(str(_get_dict(row_value).get("text", "")), candidate_font_size, inner_width, 10000)
				row_wraps.append(wrap)
				row_line_count += int(wrap.get("appended_line_count", 0))
				discarded += int(wrap.get("discarded_line_count", 0))
			var fine_wrap: Dictionary = _wrap_text_px_with_budget(fine_print, candidate_font_size, inner_width, 10000) if with_fine else _empty_wrap_result()
			var fine_line_count := int(fine_wrap.get("appended_line_count", 0))
			discarded += int(fine_wrap.get("discarded_line_count", 0))
			var line_count := row_line_count + fine_line_count
			var required := 0.0
			if line_count > 0:
				required = float(candidate_font_size + 8) + float(line_count) * float(candidate_font_size + 4)
				if row_line_count > 0 and fine_line_count > 0:
					required += CARD_HOVER_FINE_PRINT_GAP
			last = {
				"font_size": candidate_font_size,
				"row_wraps": row_wraps,
				"fine_wrap": fine_wrap,
				"fine_print_omitted": fine_print != "" and not with_fine,
				"discarded_line_count": discarded,
				"required_text_height": required,
				"available_text_height": available_text_height,
				"fits_height": required <= available_text_height,
			}
			if required <= available_text_height:
				return last
	return last


func _fit_card_description_text(
	accent_text: String,
	body_text: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float,
	legacy_body_line_limit: int
) -> Dictionary:
	# Direct helper callers predating S2 do not know the layout rect. Preserve their
	# explicit max-line contract; the production start/reward path always passes it.
	if description_height <= 0.0:
		var legacy_accent := _wrap_text_px_with_budget(accent_text, preferred_font_size, inner_width, 2) if accent_text != "" else _empty_wrap_result()
		var legacy_body := _wrap_text_px_with_budget(body_text, preferred_font_size, inner_width, legacy_body_line_limit)
		return {
			"font_size": preferred_font_size,
			"accent_wrap": legacy_accent,
			"body_wrap": legacy_body,
			"required_text_height": _description_text_height(preferred_font_size, legacy_accent, legacy_body),
			"available_text_height": INF,
			"fits_height": true,
		}
	var available_text_height := maxf(0.0, description_height - 6.0)
	for candidate_font_size in range(preferred_font_size, minimum_font_size - 1, -1):
		var accent_wrap := _wrap_text_px_with_budget(accent_text, candidate_font_size, inner_width, 10000) if accent_text != "" else _empty_wrap_result()
		var body_wrap := _wrap_text_px_with_budget(body_text, candidate_font_size, inner_width, 10000)
		var required_text_height := _description_text_height(candidate_font_size, accent_wrap, body_wrap)
		if required_text_height <= available_text_height:
			return {
				"font_size": candidate_font_size,
				"accent_wrap": accent_wrap,
				"body_wrap": body_wrap,
				"required_text_height": required_text_height,
				"available_text_height": available_text_height,
				"fits_height": true,
			}
	# Keep the full wrapped copy in the cache even when authored text cannot fit at
	# the readability floor. The structural seal will fail on fits_height instead
	# of allowing a silent ellipsis to turn the layout RED into a visual GREEN.
	var floor_accent := _wrap_text_px_with_budget(accent_text, minimum_font_size, inner_width, 10000) if accent_text != "" else _empty_wrap_result()
	var floor_body := _wrap_text_px_with_budget(body_text, minimum_font_size, inner_width, 10000)
	return {
		"font_size": minimum_font_size,
		"accent_wrap": floor_accent,
		"body_wrap": floor_body,
		"required_text_height": _description_text_height(minimum_font_size, floor_accent, floor_body),
		"available_text_height": available_text_height,
		"fits_height": false,
	}


func _description_text_height(font_size: int, accent_wrap: Dictionary, body_wrap: Dictionary) -> float:
	var accent_count := int(accent_wrap.get("appended_line_count", 0))
	var body_count := int(body_wrap.get("appended_line_count", 0))
	if accent_count + body_count <= 0:
		return 0.0
	return (
		float(font_size + 8)
		+ float(accent_count + body_count) * float(font_size + 4)
		+ (2.0 if accent_count > 0 and body_count > 0 else 0.0)
	)


func _perk_polish_cache_signature(runtime_state: Object) -> int:
	if runtime_state == null:
		return 0
	if runtime_state.has_method("get_perk_amplify_multiplier"):
		return int(round(float(runtime_state.call("get_perk_amplify_multiplier", "common_swiftness")) * 10000.0))
	if runtime_state.has_method("_get_perk_amplify_multiplier"):
		return int(round(float(runtime_state.call("_get_perk_amplify_multiplier", "common_swiftness")) * 10000.0))
	return 0


# Width-aware word wrap (the plain _wrap_text is char-count based and would overflow
# the narrow per-card columns). Measures with the cached font metrics.
func _wrap_text_px(text: String, font_size: int, max_px: float, max_lines: int) -> Array:
	return _wrap_text_px_with_budget(text, font_size, max_px, max_lines).get("lines", [])


# GRT-021: description rows used to disappear silently at max_lines. Keep the
# production result and its source/appended/discarded counts together so seals
# can assert the rows that the drawer will actually receive.
func _wrap_text_px_with_budget(
	text: String,
	font_size: int,
	max_px: float,
	max_lines: int,
	font_override: Font = null
) -> Dictionary:
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "" or max_lines <= 0 or max_px <= 4.0:
		return _empty_wrap_result()
	var source_lines: Array = _wrap_text_px_all(font, text, font_size, max_px)
	var appended_lines: Array = source_lines.slice(0, mini(max_lines, source_lines.size()))
	var discarded_line_count: int = maxi(0, source_lines.size() - appended_lines.size())
	var discarded_character_count := 0
	if discarded_line_count > 0:
		for line_index in range(appended_lines.size(), source_lines.size()):
			discarded_character_count += str(source_lines[line_index]).length()
		if not appended_lines.is_empty():
			var unclipped_last := str(appended_lines[appended_lines.size() - 1])
			var clipped_last := _append_clip_ellipsis(font, unclipped_last, font_size, max_px)
			discarded_character_count += maxi(0, unclipped_last.length() - maxi(0, clipped_last.length() - 3))
			appended_lines[appended_lines.size() - 1] = clipped_last
	return {
		"lines": appended_lines,
		"source_line_count": source_lines.size(),
		"appended_line_count": appended_lines.size(),
		"discarded_line_count": discarded_line_count,
		"discarded_character_count": discarded_character_count,
	}


func _empty_wrap_result() -> Dictionary:
	return {
		"lines": [],
		"source_line_count": 0,
		"appended_line_count": 0,
		"discarded_line_count": 0,
		"discarded_character_count": 0,
	}


func _wrap_text_px_all(font: Font, text: String, font_size: int, max_px: float) -> Array:
	var lines: Array = []
	var normalized_text := text.replace("\r\n", "\n").replace("\r", "\n")
	for paragraph_value in normalized_text.split("\n", true):
		var paragraph := str(paragraph_value)
		if paragraph == "":
			lines.append("")
			continue
		lines.append_array(_wrap_text_px_paragraph(font, paragraph, font_size, max_px))
	return lines


func _wrap_text_px_paragraph(font: Font, text: String, font_size: int, max_px: float) -> Array:
	var lines: Array = []
	var current := ""
	for word in text.split(" ", false):
		# A single token wider than the column -- a long word, or a space-less CJK run
		# (Korean/Japanese/Chinese text often has no break spaces at all) -- must be split
		# at the character level, or it overflows the card. Flush the pending line first.
		if _get_text_size(font, word, font_size).x > max_px:
			if current != "":
				lines.append(current)
				current = ""
			for ch in word:
				if current != "" and _get_text_size(font, current + ch, font_size).x > max_px:
					lines.append(current)
					current = ch
				else:
					current += ch
			continue
		var trial: String = word if current == "" else current + " " + word
		if current != "" and _get_text_size(font, trial, font_size).x > max_px:
			lines.append(current)
			current = word
		else:
			current = trial
	if current != "":
		lines.append(current)
	return lines


# 줄 예산을 넘겨 버려진 텍스트가 있으면 마지막 줄에 잘림 표시를 붙인다.
# 표시가 없으면 "좌우로 움직이는 속도가" 처럼 서술어 앞에서 끊긴 조각이
# 완결된 문장처럼 읽히고, 5장 압축 카드에서는 문장 하나가 통째로 사라진 것도
# 화면상 구분되지 않는다(러너는 줄 수만 세므로 씰도 이를 통과시킨다).
func _append_clip_ellipsis(font: Font, line: String, font_size: int, max_px: float) -> String:
	var suffix := "..."
	var trimmed := line.strip_edges(false, true)
	while trimmed != "" and _get_text_size(font, trimmed + suffix, font_size).x > max_px:
		trimmed = trimmed.substr(0, trimmed.length() - 1).strip_edges(false, true)
	if trimmed == "":
		return suffix
	return trimmed + suffix


func build_tower_reward_status_interaction_model(
	runtime_state: Object,
	catalog: Object,
	snapshot: Dictionary,
	panel_rect: Rect2,
	reward_hover_preview: Dictionary = {},
	owner_raw_projection: bool = false
) -> Dictionary:
	var levels: Dictionary = _get_dict(snapshot.get("runtime_skill_levels", {}))
	var slot_status: Dictionary = _get_dict(snapshot.get("perk_slot_status", {}))
	if (
		slot_status.is_empty()
		and not bool(snapshot.get("perk_slot_status_cached", false))
		and catalog != null
		and catalog.has_method("get_perk_slot_status")
	):
		# Keep the runtime state in the slot context so fusion refunds and other
		# projection-owned adjustments stay identical to the painted ledger.
		slot_status = _get_dict(catalog.call(
			"get_perk_slot_status",
			levels,
			runtime_state
		))
	# owner_raw_projection=true is the REWARD mutation surface only (강화 선택면·
	# 비교 모달): painted rank must match raw upgrade eligibility/cost/commit.
	# The default (false) keeps effective-level projection for every other
	# consumer of this shared builder — notably the in-battle perk-choice
	# overlay's `_draw_status_panel` fallback path (GRT-041: 전투/TAB=투영 정본).
	var acquired: Array = _build_acquired_perks_for_snapshot(
		levels,
		catalog,
		runtime_state,
		snapshot,
		owner_raw_projection
	)
	var slot_limit: int = max(1, int(slot_status.get("limit", 6)))
	var grid_entries: Array = _build_status_slot_grid(
		acquired,
		slot_limit,
		reward_hover_preview
	)
	var display_slots: int = max(1, grid_entries.size())
	var cells: Array[Dictionary] = []
	for index in range(display_slots):
		var entry: Dictionary = _get_dict(grid_entries[index])
		var is_empty := bool(entry.get("_empty_slot", false))
		var canonical_id := str(entry.get("_sort_id", entry.get("id", "")))
		var tree := str(entry.get("tree", "")).to_lower()
		var base_level: int = int(entry.get(
			"base_level",
			levels.get(canonical_id, entry.get("level", 0))
		))
		var effective_level: int = int(entry.get("level", base_level))
		var max_level: int = maxi(1, int(entry.get("max_level", 1)))
		var slot_cell_index: int = int(entry.get(
			"_slot_cell_index",
			entry.get("slot_cell_index", 0)
		))
		var is_projected_non_mugong := tree in ["fusion", "mystic_dice"]
		var upgrade_inspectable := (
			not is_empty
			and not canonical_id.is_empty()
			and levels.has(canonical_id)
			and not is_projected_non_mugong
		)
		var upgrade_read_only_reason := (
			RuntimePerkCatalog.get_tower_upgrade_read_only_reason(entry)
			if upgrade_inspectable
			else ""
		)
		var upgrade_read_only_reason_text := ""
		if not upgrade_read_only_reason.is_empty():
			upgrade_read_only_reason_text = TowerRewardPickLocalization.text(
				"upgrade_%s_read_only" % upgrade_read_only_reason
			)
		var target_key := ""
		if not canonical_id.is_empty():
			target_key = "fusion:%s" % canonical_id if tree == "fusion" else (
				"perk:%s:cell:%d" % [canonical_id, slot_cell_index]
			)
		cells.append({
			"index": index,
			"rect": _get_status_slot_rect(panel_rect, index, display_slots),
			"entry": entry,
			"draw_key": str(entry.get("id", entry.get("_draw_id", ""))),
			"canonical_id": canonical_id,
			"target_key": target_key,
			"base_level": base_level,
			"effective_level": effective_level,
			"max_level": max_level,
			"slot_cell_index": slot_cell_index,
			"is_empty": is_empty,
			"upgrade_inspectable": upgrade_inspectable,
			"can_upgrade": (
				upgrade_inspectable
				and upgrade_read_only_reason.is_empty()
				and base_level < max_level
			),
			"upgrade_read_only_reason": upgrade_read_only_reason,
			"upgrade_read_only_reason_text": upgrade_read_only_reason_text,
			"replacement_eligible": (
				not is_empty
				and not bool(entry.get("_slot_free_cell", false))
				and not canonical_id.is_empty()
			),
		})
	return {
		"panel_rect": panel_rect,
		"levels": levels,
		"slot_status": slot_status,
		"slot_limit": slot_limit,
		"acquired": acquired,
		"grid_entries": grid_entries,
		"display_slots": display_slots,
		"cells": cells,
	}


func get_tower_reward_status_cell_at(
	interaction_model: Dictionary,
	position: Vector2,
	require_upgrade_inspectable: bool = true
) -> Dictionary:
	for cell_value: Variant in _get_array(interaction_model.get("cells", [])):
		var cell: Dictionary = _get_dict(cell_value)
		if require_upgrade_inspectable and not bool(cell.get("upgrade_inspectable", false)):
			continue
		var rect: Rect2 = _get_rect2(cell.get("rect", Rect2()))
		if rect.has_point(position):
			return cell.duplicate(true)
	return {}


func _draw_status_panel(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	catalog: Object,
	rect: Rect2,
	icon_renderer: Object,
	view_size: Vector2 = Vector2.ZERO,
	mouse_pos_override: Variant = null,
	reward_session_id: int = -1,
	reward_hover_preview: Dictionary = {},
	interaction_model: Dictionary = {},
	title_text: String = "",
	upgrade_cta_text: String = "",
	max_rank_text: String = "",
	absorption_target_keys: Dictionary = {},
	owner_raw_projection: bool = false
) -> void:
	var fb24_panel := owner_raw_projection and _fb24_reward_panel.draw(canvas, rect)
	if not fb24_panel:
		RuntimePerkTraditionalChrome.draw_status_ledger(canvas, rect)

	# The shared interaction builder is now the sole owner of
	# `_build_status_slot_grid(...)`; its cells preserve the assembler's
	# `_empty_slot` flag for both drawing and hit testing.
	var status_model := interaction_model
	var used_fallback := status_model.is_empty()
	if status_model.is_empty():
		status_model = build_tower_reward_status_interaction_model(
			runtime_state,
			catalog,
			snapshot,
			rect,
			reward_hover_preview,
			owner_raw_projection
		)
	_last_tower_reward_status_badge_draw_receipt = {
		"used_fallback": used_fallback,
		"owner_raw_projection": owner_raw_projection,
		"status_counter_text_count": 0,
		"badges": [],
	}
	var levels: Dictionary = _get_dict(status_model.get("levels", {}))
	var pending: int = int(snapshot.get("pending_skill_choices", 0))
	var gold: int = int(snapshot.get("gold_from_perks", 0))
	# 배율 기준값은 RuntimePerkChoiceLayout의 원장 기준 높이(142)와 짝이다 --
	# 한쪽만 옮기면 원장 글자 크기가 통째로 달라진다.
	var status_scale: float = clamp(rect.size.y / 142.0, 0.72, 1.32)
	var status_font_size: int = clampi(int(round(13.0 * status_scale)), 11, 17)

	var resolved_heading := (
		"◆ %s" % title_text
		if not title_text.is_empty()
		else STATUS_DEFAULT_HEADING
	)
	var heading_position := rect.position + Vector2(17.0 * status_scale, 28.0 * status_scale)
	if fb24_panel:
		var label_rect := _fb24_reward_panel.title_rect(rect)
		heading_position = label_rect.position + Vector2(4.0, label_rect.size.y * 0.74)
	_draw_text(canvas, resolved_heading, heading_position, clampi(int(round(16.0 * status_scale)), 13, 21), Color(220.0 / 255.0, 185.0 / 255.0, 105.0 / 255.0))
	var counter_rect: Rect2 = _get_status_counter_rect(rect)
	if fb24_panel:
		counter_rect = _fb24_reward_panel.information_rect(rect)
	else:
		RuntimePerkTraditionalChrome.draw_status_counter_board(canvas, counter_rect)
	# Keep the bitmap information well empty on rewards. The ordinary choice
	# overlay retains its counters; full-slot rejection remains on reward cards.
	if not fb24_panel:
		var counter_x: float = counter_rect.end.x - 10.0 * status_scale
		var counter_step: float = counter_rect.size.y / 4.0
		_draw_text_right(canvas, "선택 대기: %d" % pending, Vector2(counter_x, counter_rect.position.y + counter_step), status_font_size, Color(214.0 / 255.0, 209.0 / 255.0, 185.0 / 255.0))
		_draw_text_right(canvas, "무공 골드: %d" % gold, Vector2(counter_x, counter_rect.position.y + counter_step * 2.0), status_font_size, Color(229.0 / 255.0, 192.0 / 255.0, 107.0 / 255.0))
		_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] = 2
		var slot_status: Dictionary = _get_dict(status_model.get("slot_status", {}))
		if not slot_status.is_empty():
			var slot_count: int = int(slot_status.get("count", 0))
			var slot_limit: int = int(slot_status.get("limit", 0))
			if slot_limit > 0:
				var slot_color := Color(151.0 / 255.0, 190.0 / 255.0, 170.0 / 255.0, 0.95)
				if slot_count >= slot_limit:
					slot_color = Color(205.0 / 255.0, 145.0 / 255.0, 82.0 / 255.0, 0.98)
				_draw_text_right(canvas, "슬롯 %d/%d" % [slot_count, slot_limit], Vector2(counter_x, counter_rect.position.y + counter_step * 3.0), status_font_size, slot_color)
				_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] += 1
				if slot_count >= slot_limit:
					_draw_text_right(canvas, get_full_slot_hint(), Vector2(counter_x, counter_rect.end.y - 7.0), max(9, status_font_size - 2), Color(218.0 / 255.0, 177.0 / 255.0, 111.0 / 255.0, 0.90))
					_last_tower_reward_status_badge_draw_receipt["status_counter_text_count"] += 1

	# Owned perks EXCLUDE active-skill unlocks (fold 후처리에서 제외); they
	# live in the 5-orb skill HUD and do not consume a perk slot. 실경로 fold:
	# 스냅샷의 융합 projection을 소비하는 4인자 빌더가 정본 — 융합 소스 퍽은
	# 개별 아이콘으로 재등장하지 않고 재료쌍 합성 셀 하나로 접힌다.
	var acquired: Array = _get_array(status_model.get("acquired", []))
	var reward_highlight_keys: Array[String] = []
	if reward_session_id >= 0:
		var current_slot_keys := _collect_perk_slot_keys(acquired)
		if reward_session_id != _tower_reward_slot_session_id:
			_tower_reward_slot_session_id = reward_session_id
			_tower_reward_slot_keys = current_slot_keys.duplicate()
			_tower_reward_slot_highlight_keys.clear()
		elif current_slot_keys != _tower_reward_slot_keys:
			_tower_reward_slot_highlight_keys.assign(
				resolve_tower_reward_slot_highlight_keys(
					_tower_reward_slot_keys,
					current_slot_keys
				)
			)
			_tower_reward_slot_keys = current_slot_keys.duplicate()
		reward_highlight_keys = _tower_reward_slot_highlight_keys
	# Full perk-slot grid like the character-info panel (2026-07-09 request): one cell per
	# perk-slot-limit, owned perks filled, the rest drawn as empty slots. 빈칸 산정은
	# acquired.size()가 아니라 프레젠터 공용 조립기를 관통한다 — 슬롯 비소모
	# 퍽(_slot_free_cell)이 빈칸을 잠식하면 카운터(5/7)와 그리드 빈칸 수가
	# 어긋난다(코덱스 v1 P1).
	var grid_entries: Array = _get_array(status_model.get("grid_entries", []))
	var cells: Array = _get_array(status_model.get("cells", []))
	var display_slots: int = max(1, int(status_model.get(
		"display_slots",
		grid_entries.size()
	)))
	var reward_hover_material_keys: Dictionary = _get_dict(
		reward_hover_preview.get("material_keys", {})
	)
	var reward_hover_fade := (
		training_stat_preview_alpha_at(_get_draw_msec())
		if not reward_hover_preview.is_empty()
		else 0.0
	)

	var mouse_pos: Vector2 = Vector2(-1.0, -1.0)
	if mouse_pos_override is Vector2:
		mouse_pos = mouse_pos_override as Vector2
	elif runtime_state != null and runtime_state.has_method("get_status_hover_mouse_pos"):
		mouse_pos = runtime_state.get_status_hover_mouse_pos()
	var hovered_skill: Dictionary = {}
	var hovered_icon_rect := Rect2()
	var hovered_skill_key := ""
	var hovered_cell: Dictionary = {}

	for idx in range(display_slots):
		var cell: Dictionary = _get_dict(cells[idx]) if idx < cells.size() else {}
		var slot_rect: Rect2 = _get_rect2(
			cell.get("rect", _get_status_slot_rect(rect, idx, display_slots))
		)
		var skill: Dictionary = _get_dict(
			cell.get("entry", grid_entries[idx] if idx < grid_entries.size() else {})
		)
		var absorption_target_key := str(cell.get("target_key", ""))
		var is_absorption_destination := (
			not absorption_target_key.is_empty()
			and bool(absorption_target_keys.get(absorption_target_key, false))
		)
		if bool(skill.get("_empty_slot", false)) or is_absorption_destination:
			# Empty slot: a recessed talisman board and seal, not a modern plus button.
			Fb24Sockets.draw_reward(canvas, slot_rect)
			if is_absorption_destination:
				_last_tower_reward_absorption_draw_receipt["blanked_target_count"] = (
					int(_last_tower_reward_absorption_draw_receipt.get(
						"blanked_target_count",
						0
					)) + 1
				)
				var blanked_keys: Array = _get_array(
					_last_tower_reward_absorption_draw_receipt.get(
						"blanked_target_keys",
						[]
					)
				)
				blanked_keys.append(absorption_target_key)
				_last_tower_reward_absorption_draw_receipt["blanked_target_keys"] = (
					blanked_keys
				)
			if bool(skill.get("_reward_hover_landing_slot", false)):
				_draw_tower_reward_landing_preview(canvas, slot_rect, reward_hover_fade)
			continue
		var is_mythic: bool = str(skill.get("rarity", "")).to_lower() == "mythic"
		var skill_key := _get_perk_slot_key(skill)
		if slot_rect.has_point(mouse_pos):
			hovered_skill = skill
			hovered_icon_rect = slot_rect
			hovered_skill_key = skill_key
			hovered_cell = cell
		var color: Color = _get_color(skill.get("icon_color", Color(100.0 / 255.0, 150.0 / 255.0, 1.0)))
		var socket_strength := 1.0 if reward_highlight_keys.has(skill_key) or slot_rect.has_point(mouse_pos) else (0.45 if is_mythic else 0.0)
		Fb24Sockets.draw_reward(canvas, slot_rect, color, socket_strength)
		var icon_rect := Fb24Sockets.icon_rect(slot_rect)
		_draw_icon(canvas, icon_renderer, skill, icon_rect, 1.0)
		var badge_text: String = get_status_badge_text(skill)
		if badge_text != "":
			var badge_draws: Array = _get_array(
				_last_tower_reward_status_badge_draw_receipt.get("badges", [])
			)
			badge_draws.append({
				"canonical_id": str(cell.get("canonical_id", skill.get("id", ""))),
				"badge_text": badge_text,
				"base_level": int(cell.get("base_level", skill.get("base_level", 0))),
				"effective_level": int(cell.get("effective_level", skill.get("level", 0))),
			})
			_last_tower_reward_status_badge_draw_receipt["badges"] = badge_draws
			var badge_rect := Fb24Sockets.draw_badge_plate(canvas, slot_rect)
			_draw_text_centered_fitted(
				canvas,
				badge_text,
				badge_rect.get_center(),
				14,
				Color(0.94, 0.84, 0.55),
				badge_rect.size.x,
				8
			)
		if reward_hover_material_keys.has(skill_key):
			_draw_tower_reward_material_preview(canvas, slot_rect, reward_hover_fade)

	# Owned-perk hover tooltip (2026-07-09 request): mirrors the character-info perk
	# tooltip -- left = friendly detail, right = "능력치" numeric breakdown. Drawn last
	# so it sits on top of the status row.
	if (
		not hovered_skill.is_empty()
		and _get_perk_slot_key(hovered_skill) == hovered_skill_key
		and view_size.x > 0.0
	):
		var action_hint := get_tower_reward_status_action_hint(
			hovered_cell,
			upgrade_cta_text,
			max_rank_text
		)
		_draw_perk_status_tooltip(
			canvas,
			hovered_skill,
			hovered_icon_rect,
			view_size,
			runtime_state,
			icon_renderer,
			action_hint
		)


static func get_tower_reward_status_action_hint(
	status_cell: Dictionary,
	upgrade_cta_text: String,
	max_rank_text: String
) -> String:
	if not bool(status_cell.get("upgrade_inspectable", false)):
		return ""
	if bool(status_cell.get("can_upgrade", false)):
		return upgrade_cta_text
	var read_only_reason_text := str(
		status_cell.get("upgrade_read_only_reason_text", "")
	).strip_edges()
	return read_only_reason_text if not read_only_reason_text.is_empty() else max_rank_text


static func resolve_tower_reward_slot_highlight_keys(
	previous_keys: Array,
	current_keys: Array
) -> Array:
	var previous_set: Dictionary = {}
	for key_value: Variant in previous_keys:
		var key := str(key_value)
		if not key.is_empty():
			previous_set[key] = true
	var result: Array = []
	for key_value: Variant in current_keys:
		var key := str(key_value)
		if not key.is_empty() and not previous_set.has(key) and not result.has(key):
			result.append(key)
	return result


func _resolve_tower_reward_hover_preview(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2,
	snapshot: Dictionary
) -> Dictionary:
	var hovered_choice: Dictionary = hovered_tower_reward_preview_choice(
		choices,
		card_rects,
		mouse_pos
	)
	# GRT-043: an idle reward board must stop before even reading the cached slot
	# snapshot. The previous model may remain cached, but it is never drawn after
	# the pointer leaves an eligible card.
	if hovered_choice.is_empty():
		return {}
	var slot_status: Dictionary = _get_dict(snapshot.get("perk_slot_status", {}))
	# Hash the cheap snapshot inputs first. The effective-level projection belongs
	# strictly behind this cache gate, not on every fade-only redraw.
	var signature := hash([
		hovered_choice,
		slot_status,
		_get_dict(snapshot.get("runtime_skill_levels", {})),
		_get_dict(snapshot.get("effective_runtime_skill_levels", {})),
		maxi(0, int(snapshot.get("item_perk_level_bonus", 0))),
		bool(snapshot.get("viper_ignition_aura_active", false)),
	])
	if (
		not _tower_reward_hover_preview_cache_valid
		or signature != _tower_reward_hover_preview_signature
	):
		var landing_level := _resolve_tower_reward_hover_landing_level(
			hovered_choice,
			snapshot
		)
		_tower_reward_hover_preview_cache_valid = true
		_tower_reward_hover_preview_signature = signature
		_tower_reward_hover_preview_build_count += 1
		_tower_reward_hover_preview_model = build_tower_reward_hover_preview(
			hovered_choice,
			slot_status,
			landing_level
		)
	return _tower_reward_hover_preview_model


func _resolve_tower_reward_hover_landing_level(
	hovered_choice: Dictionary,
	snapshot: Dictionary
) -> int:
	var perk_id := str(hovered_choice.get("id", "")).strip_edges()
	var current_level := int(hovered_choice.get("current_level", 0))
	var next_level := int(hovered_choice.get("next_level", current_level + 1))
	if perk_id.is_empty() or next_level <= current_level:
		return next_level
	# Reuse the same pure effective-level projection as the purchased ledger. The
	# reward snapshot already owns every input, so hover adds no catalog/runtime
	# lookup to the draw path.
	var projected_base_levels: Dictionary = _get_dict(
		snapshot.get("runtime_skill_levels", {})
	).duplicate(true)
	projected_base_levels[perk_id] = next_level
	_tower_reward_hover_landing_projection_count += 1
	return maxi(
		0,
		int(_tower_reward_hover_effective_query_surface.project_runtime_skill_level_from_snapshot(
			_tower_reward_hover_effective_levels,
			_get_dict(snapshot.get("runtime_skill_levels", {})),
			_get_dict(snapshot.get("effective_runtime_skill_levels", {})),
			projected_base_levels,
			maxi(0, int(snapshot.get("item_perk_level_bonus", 0))),
			bool(snapshot.get("viper_ignition_aura_active", false)),
			perk_id
		))
	)


static func _tower_reward_hover_slot_cost_increase(choice: Dictionary) -> int:
	var current_level := int(choice.get("current_level", 0))
	var next_level := int(choice.get("next_level", current_level + 1))
	if next_level <= current_level:
		return 0
	return maxi(
		0,
		RuntimePerkCatalog.get_slot_cost_for_level(choice, next_level)
		- RuntimePerkCatalog.get_slot_cost_for_level(choice, current_level)
	)


static func hovered_tower_reward_preview_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	for index in range(mini(choices.size(), card_rects.size())):
		var choice_value: Variant = choices[index]
		var rect_value: Variant = card_rects[index]
		if not (choice_value is Dictionary) or not (rect_value is Rect2):
			continue
		if not (rect_value as Rect2).has_point(mouse_pos):
			continue
		var choice := choice_value as Dictionary
		if (
			bool(choice.get("reward_pick_spent", false))
			or not bool(choice.get("reward_pick_enabled", true))
		):
			return {}
		var reward_kind := str(choice.get("reward_pick_kind", ""))
		if reward_kind == "fusion":
			return choice
		if reward_kind != "mugong" and reward_kind != "supreme":
			return {}
		# Most owned upgrades reuse their cells. dash_amplification is the explicit
		# count-per-slot exception, so the hover gate follows canonical slot-cost
		# growth instead of assuming every current_level > 0 choice is slot-neutral.
		if _tower_reward_hover_slot_cost_increase(choice) <= 0:
			return {}
		return choice
	return {}


static func build_tower_reward_hover_preview(
	hovered_choice: Dictionary,
	perk_slot_status: Dictionary,
	landing_level: int = -1
) -> Dictionary:
	var material_keys: Dictionary = {}
	var landing_key_levels: Dictionary = {}
	var reward_kind := str(hovered_choice.get("reward_pick_kind", ""))
	if reward_kind == "fusion":
		var source_value: Variant = hovered_choice.get("eligible_sources", [])
		if source_value is Array:
			for source_id_value: Variant in source_value as Array:
				var source_id := str(source_id_value)
				if not source_id.is_empty():
					material_keys[source_id] = true
		return {
			"material_keys": material_keys,
			"landing_key_levels": landing_key_levels,
			"empty_slot_requests": 0,
			"slot_full": false,
		}
	if reward_kind != "mugong" and reward_kind != "supreme":
		return {}
	var current_level := int(hovered_choice.get("current_level", 0))
	var next_level := int(hovered_choice.get("next_level", current_level + 1))
	var perk_id := str(hovered_choice.get("id", ""))
	var slot_cost_increase := _tower_reward_hover_slot_cost_increase(hovered_choice)
	if perk_id.is_empty() or slot_cost_increase <= 0:
		return {}
	var slot_limit := int(perk_slot_status.get("limit", 0))
	var slot_count := int(perk_slot_status.get("count", 0))
	var slot_full := bool(perk_slot_status.get("is_full", false))
	if slot_limit > 0 and slot_count + slot_cost_increase > slot_limit:
		slot_full = true
	if slot_limit <= 0:
		return {}
	if slot_full:
		# W1 owns the disabled/full explanation. This preview deliberately adds no
		# second warning treatment and leaves the existing ledger hint untouched.
		return {
			"material_keys": material_keys,
			"landing_key_levels": landing_key_levels,
			"empty_slot_requests": 0,
			"slot_full": true,
		}
	landing_key_levels[perk_id] = next_level if landing_level < 0 else landing_level
	return {
		"material_keys": material_keys,
		"landing_key_levels": landing_key_levels,
		"empty_slot_requests": slot_cost_increase,
		"slot_full": false,
	}


static func build_tower_reward_hover_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary
) -> Array:
	var request_count := maxi(0, int(hover_preview.get("empty_slot_requests", 0)))
	var landing_value: Variant = hover_preview.get("landing_key_levels", {})
	if request_count <= 0 or not (landing_value is Dictionary):
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			maxi(1, slot_limit)
		)
	var landing_key_levels := landing_value as Dictionary
	# The production interpreter emits one landing identity whose request_count
	# may span multiple cells (dash_amplification). Multiple identities have no
	# defined allocation contract, so fail closed instead of letting the first
	# sorted key starve every later key.
	if landing_key_levels.size() != 1:
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			maxi(1, slot_limit)
		)
	var existing_keys: Dictionary = {}
	# This cache survives draw frames, so it must not retain aliases to the
	# caller's live acquired-entry dictionaries. The preview updates matching
	# cells to their projected level in place, but it must preserve the non-hover
	# display order. New destination cells follow the owned slot-consuming cells
	# so hovering another reward card never moves the player's current Mugong.
	var preview_acquired: Array = acquired.duplicate(true)
	for entry_value: Variant in acquired:
		if not (entry_value is Dictionary):
			continue
		var entry := entry_value as Dictionary
		var entry_key := str(entry.get("_sort_id", entry.get("id", entry.get("skill_id", ""))))
		if not entry_key.is_empty():
			existing_keys[entry_key] = int(existing_keys.get(entry_key, 0)) + 1
	var landing_keys: Array = landing_key_levels.keys()
	landing_keys.sort()
	var inserted_count := 0
	for key_value: Variant in landing_keys:
		if inserted_count >= request_count:
			break
		var landing_key := str(key_value)
		if landing_key.is_empty():
			continue
		var projected_level := int(landing_key_levels.get(key_value, 1))
		var existing_count := int(existing_keys.get(landing_key, 0))
		var matching_cell_index := 0
		for preview_entry_value: Variant in preview_acquired:
			if not (preview_entry_value is Dictionary):
				continue
			var preview_entry := preview_entry_value as Dictionary
			var preview_key := str(
				preview_entry.get("_sort_id", preview_entry.get("id", preview_entry.get("skill_id", "")))
			)
			if preview_key != landing_key:
				continue
			preview_entry["level"] = projected_level
			preview_entry["_slot_cell_index"] = matching_cell_index
			matching_cell_index += 1
		while inserted_count < request_count:
			preview_acquired.append({
				"id": landing_key,
				"_sort_id": landing_key,
				"level": projected_level,
				"_slot_cell_index": existing_count + inserted_count,
				"_empty_slot": true,
				"_reward_hover_landing_slot": true,
			})
			inserted_count += 1
	return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
		preview_acquired,
		maxi(1, slot_limit)
	)


func get_tower_reward_hover_preview_build_count_for_tests() -> int:
	return _tower_reward_hover_preview_build_count


func get_tower_reward_hover_grid_build_count_for_tests() -> int:
	return _tower_reward_hover_grid_build_count


func get_tower_reward_hover_landing_projection_count_for_tests() -> int:
	return _tower_reward_hover_landing_projection_count


func get_tower_reward_landing_draw_count_for_tests() -> int:
	return _tower_reward_landing_draw_count


func get_tower_reward_material_draw_count_for_tests() -> int:
	return _tower_reward_material_draw_count


func _draw_tower_reward_landing_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	if fade <= 0.0:
		return
	Fb24Sockets.draw_reward(canvas, slot_rect, Color(0.22, 0.88, 1.0), fade)
	_tower_reward_landing_draw_count += 1


func _draw_tower_reward_material_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	if fade <= 0.0:
		return
	Fb24Sockets.draw_reward(canvas, slot_rect, Color(1.0, 0.32, 0.46), fade)
	_tower_reward_material_draw_count += 1


func _collect_perk_slot_keys(acquired: Array) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in acquired:
		var skill := _get_dict(value)
		var key := _get_perk_slot_key(skill)
		if not key.is_empty():
			result.append(key)
	return result


func _get_perk_slot_key(skill: Dictionary) -> String:
	return str(skill.get("id", skill.get("skill_id", "")))


# 수련장 능력치 패널은 캐릭터 정보창의 10행 정본을 이벤트 시점에만 복제한다.
# 모달 열기와 성공한 수련 직후에 이 함수를 호출하고, draw는 아래의 표시 캐시만
# 읽는다(GRT-017/GRT-028). 따라서 같은 프레임에 값이 갱신되면서도 대기 프레임에는
# 레지스트리 조회나 행 조립이 없다.
func prepare_tower_training_stats_panel(owner: Object, registry: Object) -> Dictionary:
	if owner == null or registry == null:
		return {"prepared": false, "row_count": 0}
	var runtime_state: Object = null
	if registry.has_method("get_cached_instance"):
		var cached_value: Variant = registry.call("get_cached_instance", "runtime_perk_state")
		if cached_value is Object:
			runtime_state = cached_value as Object
	if runtime_state == null and registry.has_method("get_instance"):
		var instance_value: Variant = registry.call("get_instance", "runtime_perk_state")
		if instance_value is Object:
			runtime_state = instance_value as Object
	_tower_training_stats_rows = CharacterInfoOverlayStatsPresenter.build_player_stat_rows(
		owner,
		registry,
		_stats_character_runtime,
		runtime_state,
		null,
		null,
		"",
		[],
		-1,
		null,
		CharacterInfoOverlayState.SPECIAL_GAUGE_MAX,
		CharacterInfoOverlayState.PLAYER_BASE_PADDLE_WIDTH,
		CharacterInfoOverlayState.BASE_ACTIVE_ITEM_SLOT_COUNT,
		CharacterInfoOverlayState.STAT_BUFF_COLOR,
		CharacterInfoOverlayState.STAT_DEBUFF_COLOR,
		true
	)
	CharacterInfoOverlayStatsPresenter.refresh_player_stat_cache(
		_tower_training_stats_rows,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		true,
		_tower_training_stats_row_cache,
		_tower_training_stats_label_cache,
		_tower_training_stats_value_cache,
		_tower_training_stats_color_cache,
		_tower_training_stats_value_width_cache,
		_tower_training_stats_value_width_text_cache,
		_tower_training_stats_value_width_size_cache,
		_tower_training_stats_value_width_font_id_cache
	)
	_tower_training_stats_prepare_count += 1
	return {
		"prepared": not _tower_training_stats_rows.is_empty(),
		"row_count": _tower_training_stats_rows.size(),
		"prepare_count": _tower_training_stats_prepare_count,
	}


func draw_tower_training_stats_panel(
	canvas: CanvasItem,
	rect: Rect2,
	mouse_pos: Vector2,
	view_size: Vector2,
	icon_renderer: Object = null,
	tooltip_overlay: Object = null,
	training_c01_chrome: bool = false,
	training_content_rect: Rect2 = Rect2(),
	highlighted_stat_key: String = "",
	highlight_blend: float = 0.0
) -> Dictionary:
	if canvas == null or not rect.has_area() or _tower_training_stats_rows.is_empty():
		_tower_training_stats_last_draw_receipt = {
			"drawn": false,
			"visible_row_count": 0,
		}
		return {"drawn": false, "visible_row_count": 0}
	var font := _get_font()
	if font == null:
		# ⚠️수령을 갱신하지 않으면 아무것도 그리지 않은 프레임에서 직전 hover
		# 수령이 스테일로 읽힌다(형제 조기반환과 같은 계약을 지킨다).
		_tower_training_stats_last_draw_receipt = {
			"drawn": false,
			"visible_row_count": 0,
		}
		return {"drawn": false, "visible_row_count": 0}
	var inner := rect.grow(-maxf(12.0, rect.size.y * 0.055))
	if training_c01_chrome and training_content_rect.has_area():
		inner = training_content_rect
	if not training_c01_chrome:
		inner = RuntimePerkTraditionalChrome.draw_training_stats_ledger(canvas, rect)
	var row_count := mini(
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		_tower_training_stats_rows.size()
	)
	var visible_capacity := CharacterInfoOverlayStatsPresenter.player_stat_rows_visible_capacity(
		inner,
		row_count,
		training_c01_chrome
	)
	# Canonical order is also the character-info priority order. If a future
	# viewport cannot hold all rows, draw only the highest-priority prefix with a
	# freshly derived row budget; never enter the presenter's clipping branch.
	var draw_row_count := mini(row_count, visible_capacity)
	var highlighted_row_index := tower_training_stat_row_index(highlighted_stat_key)
	var safe_highlight_blend := clampf(highlight_blend, 0.0, 1.0)
	if highlighted_row_index < 0 or highlighted_row_index >= draw_row_count:
		highlighted_row_index = -1
		safe_highlight_blend = 0.0
	_tower_training_stats_hover_row_rects.clear()
	_tower_training_stats_hover_data.clear()
	CharacterInfoOverlayStatsPresenter.draw_cached_player_stat_rows(
		canvas,
		font,
		TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STATS_TITLE
		),
		inner,
		draw_row_count,
		_tower_training_stats_label_cache,
		_tower_training_stats_value_cache,
		_tower_training_stats_color_cache,
		_tower_training_stats_value_width_cache,
		_tower_training_stats_value_width_text_cache,
		_tower_training_stats_value_width_size_cache,
		_tower_training_stats_value_width_font_id_cache,
		CharacterInfoOverlayState.ACCENT_BLUE,
		CharacterInfoOverlayState.TEXT_DIM,
		CharacterInfoOverlayState.OVERLAY_GRID_EMPTY_TEXT,
		CharacterInfoOverlayState.UI_TEXT_SCALE,
		mouse_pos,
		_tower_training_stats_hover_data,
		_tower_training_stats_hover_row_rects,
		highlighted_row_index,
		safe_highlight_blend,
		training_c01_chrome
	)
	if (
		not _tower_training_stats_hover_data.is_empty()
		and view_size.x > 0.0
		and tooltip_overlay != null
		and tooltip_overlay.has_method("_draw_tooltip")
	):
		tooltip_overlay._draw_tooltip(
			canvas,
			_tower_training_stats_hover_data,
			mouse_pos,
			view_size,
			font,
			icon_renderer
		)
	# UI-008 판정은 입력 술어가 아니라 프레젠터가 이번 패스에서 실제로 발행한
	# 드로우 수령에서 온다(GRT-040 공허 씰 방지).
	var draw_receipt: Dictionary = (
		CharacterInfoOverlayStatsPresenter.take_player_stat_draw_receipt()
	)
	var highlight_text_draws: int = int(draw_receipt.get("highlight_text_draw_count", 0))
	var highlight_glow_draws: int = int(draw_receipt.get("highlight_glow_draw_count", 0))
	var highlight_row_has_gauge: bool = bool(draw_receipt.get("highlight_row_has_gauge", false))
	_tower_training_stats_last_draw_receipt = {
		"drawn": true,
		"visible_row_count": draw_row_count,
		"compacted_by_priority": draw_row_count < row_count,
		"training_c01_chrome": training_c01_chrome,
		"flat_backing_drawn": not training_c01_chrome,
		"content_rect": inner,
		"highlight_stat_key": (
			highlighted_stat_key if highlighted_row_index >= 0 else ""
		),
		"highlight_row_index": highlighted_row_index,
		"highlight_drawn_row_index": int(draw_receipt.get("highlight_row_index", -1)),
		"highlight_blend": safe_highlight_blend,
		"highlight_rect_draw_count": int(draw_receipt.get("rect_draw_count", 0)),
		"highlight_text_draw_count": highlight_text_draws,
		"highlight_glow_draw_count": highlight_glow_draws,
		"highlight_row_has_gauge": highlight_row_has_gauge,
		"highlight_gauge_rect": draw_receipt.get("highlight_gauge_rect", Rect2()),
		"highlight_gauge_fill_ratio": float(
			draw_receipt.get("highlight_gauge_fill_ratio", -1.0)
		),
		"highlight_gauge_hover_end_x": float(
			draw_receipt.get("highlight_gauge_hover_end_x", -1.0)
		),
		"highlight_text_and_gauge_drawn": (
			highlight_text_draws > 0
			and (highlight_glow_draws > 0 or not highlight_row_has_gauge)
		),
	}
	return _tower_training_stats_last_draw_receipt.duplicate(true)


func get_tower_training_stats_snapshot_for_tests() -> Dictionary:
	return {
		"prepare_count": _tower_training_stats_prepare_count,
		"row_count": _tower_training_stats_rows.size(),
		"labels": _tower_training_stats_label_cache.duplicate(),
		"values": _tower_training_stats_value_cache.duplicate(),
		"colors": _tower_training_stats_color_cache.duplicate(),
		"last_draw_receipt": _tower_training_stats_last_draw_receipt.duplicate(true),
	}


static func tower_training_stat_row_index(stat_key: String) -> int:
	return int(TRAINING_STAT_ROW_INDEX_BY_KEY.get(stat_key.strip_edges(), -1))


static func tower_training_stats_visible_capacity(rect: Rect2) -> int:
	var inner := rect.grow(-11.0)
	return CharacterInfoOverlayStatsPresenter.player_stat_rows_visible_capacity(
		inner,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		false
	)


# 하단 능력치 원장(2026-08-06 요청): "어디가 부족한지 보고 수련/무공을 고를 수
# 있게" 캐릭터 정보창의 플레이어 능력치 10행을 퍽 선택 화면 하단에 그대로 싣는다.
# 행 조립기와 드로어는 캐릭터 정보창과 같은 프레젠터를 관통한다 -- 여기서 값을
# 다시 계산하면 두 화면이 갈라진다.
func _draw_stats_band(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	rect: Rect2,
	view_size: Vector2 = Vector2.ZERO,
	icon_renderer: Object = null,
	mouse_pos_override: Variant = null,
	preview_choices: Array = [],
	preview_card_rects: Array = [],
	reward_personal_title: bool = false
) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if runtime_state == null or not runtime_state.has_method("get_stats_context_registry"):
		return
	var registry: Object = runtime_state.get_stats_context_registry()
	var owner: Object = runtime_state.get_stats_context_owner()
	if registry == null or owner == null:
		return
	var font: Font = _get_font()
	if font == null:
		return
	# 모달 입력 핸들러가 매 motion마다 갱신하는 원시 포인터 -- 무공 슬롯 hover와
	# 같은 소스다.
	var mouse_pos: Vector2 = Vector2(-1.0, -1.0)
	if mouse_pos_override is Vector2:
		mouse_pos = mouse_pos_override as Vector2
	elif runtime_state.has_method("get_status_hover_mouse_pos"):
		mouse_pos = runtime_state.get_status_hover_mouse_pos()
	var hovering: bool = rect.has_point(mouse_pos)
	var stats_start := MetaPerf.begin()
	_refresh_stats_rows(owner, registry, snapshot, hovering)
	if reward_personal_title:
		_refresh_reward_stats_title(owner, registry)
		_last_tower_reward_polish_receipt["stats_title"] = _reward_stats_title
		_last_tower_reward_polish_receipt["stats_title_build_count"] = _reward_stats_title_build_count
	MetaPerf.finish("stats.rows", stats_start)
	if _stats_rows.is_empty():
		return
	stats_start = MetaPerf.begin()
	var inner: Rect2 = RuntimePerkTraditionalChrome.draw_stats_ledger(canvas, rect)
	MetaPerf.finish("stats.ledger", stats_start)
	stats_start = MetaPerf.begin()
	_stats_hover_row_rects.clear()
	# _fill_hover_data는 hover된 행이 있을 때만 dict를 덮어쓴다 -- 직접 비우지
	# 않으면 마우스가 띠 밖으로 나가도 지난 프레임 툴팁이 계속 뜬다.
	_stats_hover_data.clear()
	CharacterInfoOverlayStatsPresenter.draw_cached_player_stat_rows(
		canvas,
		font,
		_reward_stats_title if reward_personal_title else "플레이어 능력치",
		inner,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		_stats_label_cache,
		_stats_value_cache,
		_stats_color_cache,
		_stats_value_width_cache,
		_stats_value_width_text_cache,
		_stats_value_width_size_cache,
		_stats_value_width_font_id_cache,
		CharacterInfoOverlayState.ACCENT_BLUE,
		CharacterInfoOverlayState.TEXT_DIM,
		CharacterInfoOverlayState.OVERLAY_GRID_EMPTY_TEXT,
		CharacterInfoOverlayState.UI_TEXT_SCALE,
		mouse_pos,
		_stats_hover_data,
		_stats_hover_row_rects
	)
	MetaPerf.finish("stats.text_rows", stats_start)
	stats_start = MetaPerf.begin()
	var training_preview: Dictionary = _resolve_training_stat_preview(
		runtime_state,
		snapshot,
		owner,
		registry,
		preview_choices,
		preview_card_rects,
		mouse_pos
	)
	if bool(training_preview.get("visible", false)):
		CharacterInfoOverlayStatsPresenter.draw_player_stat_preview_segment(
			canvas,
			inner,
			CharacterInfoOverlayState.STAT_ROW_COUNT,
			int(training_preview.get("row_index", -1)),
			float(training_preview.get("current_fill_ratio", -1.0)),
			float(training_preview.get("projected_fill_ratio", -1.0)),
			CharacterInfoOverlayState.UI_TEXT_SCALE,
			training_stat_preview_alpha_at(_get_draw_msec())
		)
	MetaPerf.finish("stats.preview", stats_start)
	if not _stats_hover_data.is_empty() and view_size.x > 0.0:
		_draw_stats_row_tooltip(canvas, registry, font, mouse_pos, view_size, icon_renderer)


func _resolve_training_stat_preview(
	runtime_state: Object,
	snapshot: Dictionary,
	owner: Object,
	registry: Object,
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	var hovered_choice: Dictionary = hovered_training_choice(choices, card_rects, mouse_pos)
	# GRT-043: the expensive production-row projection is strictly hover-gated.
	# Retaining a previous cached model is harmless; it is never drawn after the
	# pointer leaves the card.
	if hovered_choice.is_empty():
		return {}
	var signature := hash([
		hovered_choice,
		snapshot.get("runtime_skill_levels", {}),
		snapshot.get("item_perk_level_bonus", 0),
		snapshot.get("physique_training", {}),
		snapshot.get("reward_pick_spent_flags", []),
		_stats_rows_signature,
		owner.get_instance_id() if owner != null else 0,
		registry.get_instance_id() if registry != null else 0,
	])
	if signature != _training_stat_preview_signature:
		_training_stat_preview_signature = signature
		_training_stat_preview_model = _training_stat_preview.build_preview(
			runtime_state,
			hovered_choice,
			owner,
			registry,
			_stats_character_runtime
		)
	return _training_stat_preview_model


static func hovered_training_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	for index in range(mini(choices.size(), card_rects.size())):
		var choice_value: Variant = choices[index]
		var rect_value: Variant = card_rects[index]
		if not (choice_value is Dictionary) or not (rect_value is Rect2):
			continue
		if not (rect_value as Rect2).has_point(mouse_pos):
			continue
		var choice := choice_value as Dictionary
		if (
			not bool(choice.get("is_physique_training", false))
			or bool(choice.get("reward_pick_spent", false))
			or not bool(choice.get("reward_pick_enabled", true))
		):
			return {}
		return choice
	return {}


# The projected segment fades in and out on a raised cosine instead of hard
# toggling. The curve is stretched past both rails and clamped so the segment
# still rests at full and at zero for a short beat, which reads as "appears and
# disappears" without the strobe of a square wave.
static func training_stat_preview_alpha_at(draw_msec: int) -> float:
	var cycle: int = maxi(1, TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC)
	var phase: float = float(posmod(draw_msec, cycle)) / float(cycle)
	var raised: float = 0.5 + 0.5 * cos(TAU * phase)
	return clampf(raised * TRAINING_STAT_PREVIEW_FADE_GAIN - TRAINING_STAT_PREVIEW_FADE_BIAS, 0.0, 1.0)


static func is_training_stat_preview_visible_at(draw_msec: int) -> bool:
	return training_stat_preview_alpha_at(draw_msec) > 0.5


func set_training_stat_preview_draw_msec_for_tests(draw_msec: int) -> void:
	_draw_time_override_msec = draw_msec


func get_training_stat_preview_build_count_for_tests() -> int:
	return int(_training_stat_preview.build_count)


# 능력치 행 hover 툴팁(설명 + 원인별 증감). 캐릭터 정보창의 툴팁 드로어를 그대로
# 빌려 쓴다 -- 같은 hover_data 계약이라 배선만 하면 두 화면이 픽셀까지 같은
# 툴팁을 그린다. 여기서 별도 드로어를 새로 쓰면 정보창과 서서히 갈라진다.
# 모듈 해석은 hover 프레임에서만 한다: 마우스를 올리지 않으면 조회 자체가 없고,
# 배틀/광장에서는 이미 살아 있는 인스턴스라 캐시 히트로 끝난다.
func _draw_stats_row_tooltip(
	canvas: CanvasItem,
	registry: Object,
	font: Font,
	mouse_pos: Vector2,
	view_size: Vector2,
	icon_renderer: Object
) -> void:
	if registry == null or not registry.has_method("get_instance"):
		return
	var info_overlay: Object = null
	if registry.has_method("get_cached_instance"):
		info_overlay = registry.get_cached_instance("character_info_overlay")
	if info_overlay == null:
		info_overlay = registry.get_instance("character_info_overlay")
	if info_overlay == null or not info_overlay.has_method("_draw_tooltip"):
		return
	info_overlay._draw_tooltip(canvas, _stats_hover_data, mouse_pos, view_size, font, icon_renderer)


# 표시 캐시(아이콘/게이지/툴팁 정적 배열)는 캐릭터 정보창과 공유되므로 매 프레임
# 다시 실어 준다 -- 조립만 시그니처 기반으로 건너뛴다.
func _refresh_reward_stats_title(owner: Object, registry: Object) -> void:
	var character_runtime: Object = CharacterInfoOverlayOwnerState.get_instance(registry, "player_character_runtime")
	if character_runtime == null:
		character_runtime = _stats_character_runtime
	var character_type := CharacterInfoOverlayOwnerState.character_type_from_owner(owner, character_runtime)
	var key: Array = [owner.get_instance_id() if owner != null else 0, character_type, LanguageSettings.get_language()]
	if key == _reward_stats_title_key:
		return
	_reward_stats_title_key = key
	var personal_name := CharacterInfoOverlayOwnerState.character_display_name_from_owner(owner, character_type)
	# The baseline owner table still contains old lore names. Its documented
	# source is the character-select roster; resolve that once without changing TAB.
	for entry: Dictionary in CharacterSelectData.get_characters():
		if str(entry.get("runtime_id", entry.get("id", ""))) == character_type:
			personal_name = str(entry.get("character_name", personal_name))
			break
	_reward_stats_title = LanguageSettings.format_character_stats_title(personal_name)
	_reward_stats_title_build_count += 1


func _refresh_stats_rows(owner: Object, registry: Object, snapshot: Dictionary, include_breakdown: bool = false) -> void:
	# include_breakdown은 시그니처의 일부다 -- 빼면 hover 진입 프레임이 캐시
	# 히트로 넘어가 증감 내역이 영원히 비어 있는 채로 굳는다(Lazy Applied-Key
	# Re-Apply Trap과 같은 형태).
	var signature: int = hash([
		owner.get_instance_id() if owner != null else 0,
		CharacterInfoOverlayOwnerState.owner_value(owner, "selected_character_type", "smasher"),
		LanguageSettings.get_language(),
		snapshot.get("runtime_skill_levels", {}),
		snapshot.get("physique_training", {}),
		snapshot.get("reward_pick_spent_flags", []),
		snapshot.get("pending_skill_choices", 0),
		hash(snapshot.get("current_choices", [])),
		include_breakdown,
	])
	var now_msec: int = _get_draw_msec()
	if (
		_stats_rows.is_empty()
		or signature != _stats_rows_signature
		or now_msec - _stats_rows_built_msec > STATS_BAND_REBUILD_INTERVAL_MSEC
	):
		_stats_rows_signature = signature
		_stats_rows_built_msec = now_msec
		# 소스별 증감 내역은 hover 툴팁 전용이라 마우스가 띠 위에 있을 때만
		# 조립한다(캐릭터 정보창의 hover 게이팅과 같은 이유).
		var stat_build_start := MetaPerf.begin()
		_stats_rows = CharacterInfoOverlayStatsPresenter.build_player_stat_rows(
			owner,
			registry,
			_stats_character_runtime,
			null,
			null,
			null,
			"",
			[],
			-1,
			null,
			CharacterInfoOverlayState.SPECIAL_GAUGE_MAX,
			CharacterInfoOverlayState.PLAYER_BASE_PADDLE_WIDTH,
			CharacterInfoOverlayState.BASE_ACTIVE_ITEM_SLOT_COUNT,
			CharacterInfoOverlayState.STAT_BUFF_COLOR,
			CharacterInfoOverlayState.STAT_DEBUFF_COLOR,
			include_breakdown
		)
		MetaPerf.finish("stats.build_rows", stat_build_start)
	if _stats_rows.is_empty():
		return
	var stat_cache_start := MetaPerf.begin()
	CharacterInfoOverlayStatsPresenter.refresh_player_stat_cache(
		_stats_rows,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		false,
		_stats_row_cache,
		_stats_label_cache,
		_stats_value_cache,
		_stats_color_cache,
		_stats_value_width_cache,
		_stats_value_width_text_cache,
		_stats_value_width_size_cache,
		_stats_value_width_font_id_cache
	)
	MetaPerf.finish("stats.refresh_cache", stat_cache_start)


# 성급 금박 명패 문구의 정본.
# - 일반 슬롯 셀(다중 점유)은 셀 개수가 곧 수량이라 명패 없음. 명시적 분류
#   태그가 있는 카운트형 무공은 가짜 성급을 막기 위해 태그를 유지한다.
# - 합일처럼 전용 등급 문구를 가진 계열은 프레젠터가 내려 준 `_level_text`를
#   그대로 쓴다. 여기서 "합일"을 다시 타이핑하면 다국어가 갈라진다.
# - 절세무공은 단일 습득형이어도 정본 등급 태그를 유지한다. 그 밖의 단일
#   습득형은 명패를 생략하고, 성장형은 1성 ~ 극성을 표시한다.
func get_status_badge_text(skill: Dictionary) -> String:
	if str(skill.get("rank_tag", "")).strip_edges() != "":
		return LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	if bool(skill.get("is_slot_cell", false)) or bool(skill.get("_is_slot_cell", false)):
		return ""
	if STATUS_BADGE_TAG_TREES.has(str(skill.get("tree", ""))):
		return str(skill.get("_level_text", "")).strip_edges()
	if int(skill.get("max_level", 1)) <= 1:
		if str(skill.get("rarity", "")).strip_edges().to_lower() == "mythic":
			return LanguageSettings.format_mugong_rank(
				skill,
				int(skill.get("level", 1))
			)
		return ""
	return LanguageSettings.format_mugong_level(
		mini(int(skill.get("level", 1)), int(skill.get("max_level", 1))),
		int(skill.get("max_level", 1))
	)


# 성급 금박 명패의 지오메트리 정본 -- 그리기와 봉인 스모크가 같은 함수를 통과한다.
# 명패 높이는 폰트 메트릭(ascent + descent)에서 파생되고, 글자 중심은 잉크 기준으로
# 보정해 넘긴다. `_draw_text_centered`가 baseline = center.y + h * 0.35라는 근사를
# 쓰기 때문에, 박스 중심을 그대로 넘기면 폰트가 커질수록 글자가 아래로 밀린다.
func get_status_badge_geometry(slot_rect: Rect2, badge_text: String) -> Dictionary:
	var font_size: int = max(STATUS_BADGE_MIN_FONT, int(round(slot_rect.size.x * STATUS_BADGE_FONT_RATIO)))
	var metrics: Dictionary = _get_boxed_text_metrics(badge_text, font_size)
	var line_height: float = float(metrics.get("line_height", float(font_size)))
	var badge_h: float = line_height + STATUS_BADGE_VERTICAL_PADDING * 2.0
	var badge_w: float = float(metrics.get("width", 0.0)) + STATUS_BADGE_HORIZONTAL_PADDING * 2.0
	var badge_bottom: float = slot_rect.end.y - max(
		STATUS_BADGE_BOTTOM_MARGIN_MIN,
		slot_rect.size.y * STATUS_BADGE_BOTTOM_MARGIN_RATIO
	)
	var rect := Rect2(
		Vector2(slot_rect.get_center().x - badge_w * 0.5, badge_bottom - badge_h),
		Vector2(badge_w, badge_h)
	)
	return {
		"rect": rect,
		"font_size": font_size,
		"line_height": line_height,
		"text_center": Vector2(rect.get_center().x, rect.get_center().y - float(metrics.get("ink_offset", 0.0))),
	}


# 번역 후 실측한 폭/줄높이와, `_draw_text_centered`의 baseline 근사가 만드는
# "잉크 중심 - 박스 중심" 어긋남을 함께 돌려준다.
func _get_boxed_text_metrics(text: String, font_size: int) -> Dictionary:
	var font: Font = _get_font()
	if font == null:
		return {"width": 0.0, "line_height": float(font_size), "ink_offset": 0.0}
	var translated: String = LanguageSettings.translate_text(text)
	var measured: Vector2 = _get_text_size(font, translated, font_size)
	var ascent: float = font.get_ascent(font_size)
	var descent: float = font.get_descent(font_size)
	return {
		"width": measured.x,
		"line_height": max(measured.y, ascent + descent),
		"ink_offset": measured.y * TEXT_CENTER_BASELINE_RATIO - (ascent - descent) * 0.5,
	}


func _get_status_slot_rect(panel_rect: Rect2, index: int, display_slots: int) -> Rect2:
	var safe_slots: int = max(1, display_slots)
	var icons_left: float = panel_rect.position.x + 18.0
	var counter_width: float = clamp(panel_rect.size.x * 0.20, 136.0, 246.0)
	var counter_col_left: float = panel_rect.end.x - counter_width
	var avail_w: float = max(60.0, counter_col_left - icons_left - 8.0)
	var minimum_gap: float = clamp(panel_rect.size.x * 0.009, 6.0, 10.0)
	var fit_width: float = (avail_w - minimum_gap * float(max(0, safe_slots - 1))) / float(safe_slots)
	# 셀 상한 116 -> 96 (2026-08-06 "퍽 슬롯도 좀더 작게"). 원장 높이가 함께
	# 내려갔으므로 높이 비율은 0.60 -> 0.62로 올려 셀이 원장 안에서 갖는 비중을
	# 유지한다.
	var slot_width_limit: float = minf(96.0, panel_rect.size.y * 0.62)
	var slot_width: float = clamp(fit_width, 34.0, slot_width_limit)
	var gap: float = minimum_gap
	if safe_slots > 1:
		gap = clamp((avail_w - slot_width * float(safe_slots)) / float(safe_slots - 1), minimum_gap, 34.0)
	var row_width: float = slot_width * float(safe_slots) + gap * float(max(0, safe_slots - 1))
	var row_left: float = icons_left + max(0.0, (avail_w - row_width) * 0.5)
	var row_offset: float = clamp(panel_rect.size.y * 0.235, 40.0, 54.0)
	var slot_height: float = clamp(min(panel_rect.size.y - row_offset - 18.0, slot_width * 1.24), 34.0, 124.0)
	var row_y: float = panel_rect.position.y + row_offset
	return Rect2(
		Vector2(row_left + float(index) * (slot_width + gap), row_y),
		Vector2(slot_width, slot_height)
	)


func _get_status_counter_rect(panel_rect: Rect2) -> Rect2:
	var scale: float = clamp(panel_rect.size.y / 142.0, 0.72, 1.32)
	var width: float = clamp(panel_rect.size.x * 0.20 - 16.0, 120.0, 228.0)
	var height: float = clamp(panel_rect.size.y - 30.0 * scale, 86.0, 150.0)
	return Rect2(
		Vector2(panel_rect.end.x - width - 12.0 * scale, panel_rect.position.y + 14.0 * scale),
		Vector2(width, height)
	)


func _perk_stats_for_level(skill: Dictionary, runtime_state: Object = null) -> String:
	var descriptions: Dictionary = _get_dict(skill.get("descriptions", {}))
	if descriptions.is_empty():
		return ""
	var level: int = int(skill.get("level", 1))
	# Effective level may exceed the base cap (transcendent_crown / sage_ring):
	# resolve_stats_text generates the Lv.6+ stat line from the runtime scaling
	# patterns (Korean), falling back to the highest defined level description
	# for unregistered perks and non-Korean locales.
	var stats: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		str(skill.get("id", "")),
		descriptions,
		level,
		runtime_state
	)
	stats = RuntimePerkOverflowDescriptions.append_polish_status(
		stats,
		str(skill.get("id", "")),
		runtime_state
	)
	if stats != "":
		return stats
	var max_level: int = int(skill.get("max_level", 1))
	return str(descriptions.get(max_level, ""))


# Comma-split the numeric stat string into right-panel lines. Returns [] (single
# panel) when the stats are empty or identical to the friendly detail -- the
# non-Korean locale collapse where localize_perk_data rewrites both to one summary.
func _perk_stat_lines(stats: String, detail: String) -> Array:
	var trimmed_stats := stats.strip_edges()
	if trimmed_stats == "" or trimmed_stats == detail.strip_edges():
		return []
	var out: Array = []
	for piece in trimmed_stats.split(",", false):
		var text: String = str(piece).strip_edges()
		if text != "":
			out.append(text)
	return out


# 슬롯 그리드 조립(코덱스 v1 P1): 슬롯 비소모 퍽(_slot_free_cell)은 빈칸
# 산정에서 제외하고 그리드 뒤에 별도 표시한다 — 프레젠터 공용 조립기 재사용
# (acquired.size() 기준 빈칸 계산은 5/7+비소모 1에서 빈칸 1로 어긋난다).
func _build_status_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary = {}
) -> Array:
	var normalized_slot_limit: int = max(1, slot_limit)
	if hover_preview.is_empty():
		return CharacterInfoOverlayPerkPresenter.build_slot_grid_entries(
			acquired,
			normalized_slot_limit
		)
	var signature := hash([
		hash(hover_preview),
		hash(acquired),
		normalized_slot_limit,
	])
	if (
		not _tower_reward_hover_grid_cache_valid
		or signature != _tower_reward_hover_grid_signature
	):
		_tower_reward_hover_grid_cache_valid = true
		_tower_reward_hover_grid_signature = signature
		_tower_reward_hover_grid_build_count += 1
		_tower_reward_hover_grid_entries = build_tower_reward_hover_slot_grid(
			acquired,
			normalized_slot_limit,
			hover_preview
		)
	return _tower_reward_hover_grid_entries


# 우측 능력치 패널 엔트리(코덱스 v1 P2): 일반 퍽은 descriptions[level]
# (overflow 연동) 콤마 분해, 융합/주사위 projection 엔트리는 descriptions
# 사전 없이 단수 description(태그 스탯 라인)으로 오므로 공용 파서
# build_perk_stat_entries로 라우팅해 색·취소선 메타데이터를 보존한다.
func _perk_status_tooltip_stat_entries(skill: Dictionary, runtime_state: Object = null) -> Array:
	var stats := _perk_stats_for_level(skill, runtime_state)
	if stats == "":
		stats = str(skill.get("description", ""))
	return CharacterInfoOverlayPerkPresenter.build_perk_stat_entries(stats, str(skill.get("detail", "")))


var _last_perk_tooltip_copy_rows: Dictionary = {}


func _perk_tooltip_body_rows(body: String, fine_print: String, width: float, line_limit: int) -> Dictionary:
	return RuntimePerkTooltipCopy.append_fine_print(
		_wrap_text_px(body, 15, width, line_limit),
		_wrap_text_px(fine_print, 15, width, fine_print.length() + 1),
		line_limit
	)


func _draw_perk_status_tooltip(
	canvas: CanvasItem,
	skill: Dictionary,
	anchor_rect: Rect2,
	view_size: Vector2,
	runtime_state: Object = null,
	icon_renderer_override: Object = null,
	action_hint: String = "",
	tooltip_layout: Dictionary = {}
) -> void:
	var name := str(skill.get("name", ""))
	var accent: Color = _get_color(skill.get("icon_color", Color(0.55, 0.72, 1.0)))
	# 단일/카운트형 무공은 성장 경지 대신 "절세무공"/"고유" 태그를 쓴다. 융합/주사위
	# projection 엔트리는 자기 라벨(_level_text: "융합" 등)을
	# 이미 실어 오므로 그것을 우선한다.
	var level_text := str(skill.get("_level_text", ""))
	if level_text == "":
		level_text = LanguageSettings.format_mugong_rank(skill, int(skill.get("level", 1)))
	var fusion_sections: Array = skill.get("fusion_sections", []) as Array
	if str(skill.get("tree", "")) == "fusion" and fusion_sections.size() == 3:
		CharacterInfoOverlayTooltipPresenter.draw_fusion_tooltip(
			canvas,
			{
				"anchor_rect": anchor_rect,
				"tooltip_kind": "fusion",
			},
			anchor_rect.get_center(),
			view_size,
			_get_font(),
			accent,
			name,
			level_text,
			fusion_sections,
			Color(0.86, 0.91, 0.98),
			Color(12.0 / 255.0, 16.0 / 255.0, 28.0 / 255.0, 0.97),
			Callable(self, "_draw_status_fusion_text"),
			Callable(self, "_wrap_status_fusion_text"),
			Callable(self, "_status_fusion_subtitle_color"),
			Callable(self, "_draw_status_fusion_icon").bind(icon_renderer_override)
		)
		return

	var layout := tooltip_layout if not tooltip_layout.is_empty() else _build_perk_status_tooltip_layout(skill, anchor_rect, view_size, runtime_state, action_hint)
	var pad := 12.0
	var line_h := 20.0
	var left_rect: Rect2 = layout["left_rect"]
	var right_rect: Rect2 = layout["right_rect"]
	var px := left_rect.position.x
	var py := left_rect.position.y
	var body_lines: Array = layout["body_lines"]
	var right_rows: Array = layout["right_rows"]
	var has_right := right_rect.size != Vector2.ZERO
	_last_perk_tooltip_copy_rows = layout["copy_rows"]
	canvas.draw_rect(left_rect, Color(12.0 / 255.0, 16.0 / 255.0, 28.0 / 255.0, 0.97))
	canvas.draw_rect(left_rect, Color(accent.r, accent.g, accent.b, 0.85), false, 2.0)
	var tx: float = px + pad
	var ty: float = py + 24.0
	_draw_text(canvas, name, Vector2(tx, ty), 16, Color(1.0, 1.0, 1.0))
	ty += 22.0
	if level_text != "":
		_draw_text(canvas, level_text, Vector2(tx, ty), 13, Color(1.0, 0.84, 0.5))
		ty += 19.0
	else:
		ty += 2.0
	var drawn_body_rows := 0
	for line in body_lines:
		_draw_text(canvas, str(line), Vector2(tx, ty), 15, Color(0.86, 0.91, 0.98))
		ty += line_h
		drawn_body_rows += 1
	_last_perk_tooltip_copy_rows["drawn_line_count"] = drawn_body_rows
	assert(drawn_body_rows == int(_last_perk_tooltip_copy_rows.get("appended_line_count", -1)))
	if not action_hint.is_empty():
		var action_y: float = left_rect.end.y - 25.0
		canvas.draw_line(
			Vector2(left_rect.position.x + pad, action_y - 12.0),
			Vector2(left_rect.end.x - pad, action_y - 12.0),
			Color(accent.r, accent.g, accent.b, 0.46),
			1.0
		)
		_draw_text_centered_fitted(
			canvas,
			action_hint,
			Vector2(left_rect.get_center().x, action_y),
			14,
			Color(1.0, 218.0 / 255.0, 116.0 / 255.0),
			left_rect.size.x - pad * 2.0,
			10
		)

	if not has_right:
		return

	# Right panel: "능력치" numeric breakdown.
	var rx: float = right_rect.position.x
	canvas.draw_rect(right_rect, Color(18.0 / 255.0, 22.0 / 255.0, 40.0 / 255.0, 0.97))
	canvas.draw_rect(right_rect, Color(1.0, 140.0 / 255.0, 70.0 / 255.0, 0.85), false, 2.0)
	_draw_text(canvas, "능력치", Vector2(rx + pad, py + 24.0), 14, Color(1.0, 215.0 / 255.0, 85.0 / 255.0))
	var ry: float = py + 24.0 + 22.0
	for row_value in right_rows:
		var row: Dictionary = _get_dict(row_value)
		var row_color: Color = _get_color(row.get("color", Color(0.72, 0.86, 1.0)))
		var row_text := str(row.get("text", ""))
		_draw_text(canvas, row_text, Vector2(rx + pad, ry), 14, row_color)
		if bool(row.get("strikethrough", false)):
			# 융합 삭제 옵션 취소선(TAB 툴팁과 동일 메타 보존).
			var strike_w: float = _get_text_size(_get_font(), row_text, 14).x
			canvas.draw_line(Vector2(rx + pad, ry - 4.0), Vector2(rx + pad + strike_w, ry - 4.0), Color(row_color.r, row_color.g, row_color.b, 0.85), 1.2)
		ry += line_h


func _draw_status_fusion_text(
	canvas: CanvasItem,
	_font: Font,
	text: String,
	baseline_x: float,
	baseline_y: float,
	size: int,
	color: Color
) -> void:
	_draw_text(canvas, text, Vector2(baseline_x, baseline_y), size, color)


func _wrap_status_fusion_text(
	_font: Font,
	text: String,
	size: int,
	max_width: float,
	max_lines: int
) -> Array:
	var result: Array = []
	for paragraph_value: Variant in text.split("\n"):
		var remaining := max_lines - result.size()
		if remaining <= 0:
			break
		result.append_array(_wrap_text_px(str(paragraph_value), size, max_width, remaining))
	return result


func _status_fusion_subtitle_color(color: Color) -> Color:
	return Color(color.r, color.g, color.b, 0.95)


func _draw_status_fusion_icon(
	canvas: CanvasItem,
	icon_id: String,
	rect: Rect2,
	icon_renderer_override: Object
) -> bool:
	if icon_renderer_override == null or not icon_renderer_override.has_method("draw_icon"):
		return false
	return bool(icon_renderer_override.draw_icon(canvas, icon_id, rect, 1.0, true))


func _draw_pending_hint(canvas: CanvasItem, snapshot: Dictionary, pos: Vector2, runtime_state: Object, layout_scale: float = 1.0) -> void:
	var selectable: bool = runtime_state.has_method("is_selectable") and bool(runtime_state.is_selectable())
	var text := "마우스 클릭 또는 ← → / Enter 로 선택"
	if not selectable:
		text = "선택지를 불러오는 중"
	var hint_font_size: int = clampi(int(round(13.0 * layout_scale)), 11, 17)
	var font: Font = _get_font()
	if font != null:
		var text_size: Vector2 = _get_text_size(font, LanguageSettings.translate_text(text), hint_font_size)
		var hint_rect := Rect2(pos - Vector2(text_size.x * 0.5 + 42.0 * layout_scale, 19.0 * layout_scale), Vector2(text_size.x + 84.0 * layout_scale, 34.0 * layout_scale))
		RuntimePerkTraditionalChrome.draw_hint_ribbon(canvas, hint_rect)
	_draw_text_centered(canvas, text, pos, hint_font_size, Color(218.0 / 255.0, 214.0 / 255.0, 193.0 / 255.0, 0.96))
	var pending: int = int(snapshot.get("pending_skill_choices", 0))
	if pending > 1:
		_draw_text_centered(canvas, "추가 %d개" % (pending - 1), pos + Vector2(0.0, -22.0 * layout_scale), max(10, hint_font_size - 1), Color(220.0 / 255.0, 185.0 / 255.0, 105.0 / 255.0, 0.95))


func _draw_feedback(canvas: CanvasItem, runtime_state: Object, view_size: Vector2) -> void:
	if runtime_state == null or not runtime_state.has_method("get_snapshot"):
		return
	var snapshot: Dictionary = runtime_state.get_snapshot()
	var timer: float = float(snapshot.get("feedback_timer", 0.0))
	var text: String = str(snapshot.get("feedback_text", ""))
	if timer <= 0.0 or text == "":
		return
	var alpha: float = clamp(timer, 0.0, 1.0)
	var center := Vector2(view_size.x * 0.5, view_size.y * 0.20 - (1.0 - alpha) * 16.0)
	var font: Font = _get_font()
	if font == null:
		return
	var size := 18
	var text_size: Vector2 = _get_text_size(font, text, size)
	var bg := Rect2(center - Vector2(text_size.x * 0.5 + 16.0, 22.0), Vector2(text_size.x + 32.0, 34.0))
	canvas.draw_rect(bg, Color(12.0 / 255.0, 18.0 / 255.0, 32.0 / 255.0, 0.72 * alpha))
	canvas.draw_rect(bg, Color(1.0, 215.0 / 255.0, 90.0 / 255.0, 0.58 * alpha), false, 1.0)
	canvas.draw_string(font, center - Vector2(text_size.x * 0.5, -5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, Color(1.0, 230.0 / 255.0, 130.0 / 255.0, alpha))


func _draw_mythic_item_effect(canvas: CanvasItem, mythic_item_runtime: Object, view_size: Vector2) -> void:
	if mythic_item_runtime != null and mythic_item_runtime.has_method("draw_activation_effect"):
		mythic_item_runtime.draw_activation_effect(canvas, view_size)


func _draw_particles(canvas: CanvasItem, snapshot: Dictionary) -> void:
	var particles: Array = _get_array(snapshot.get("particles", []))
	var particle_start: int = _recent_start(particles, CHOICE_MODAL_PARTICLE_DRAW_LIMIT)
	for particle_index in range(particle_start, particles.size()):
		var particle_value: Variant = particles[particle_index]
		var particle: Dictionary = _get_dict(particle_value)
		var pos: Vector2 = _get_vector2(particle.get("position", Vector2.ZERO))
		if pos == Vector2.ZERO:
			continue
		var age: float = float(particle.get("age", 0.0))
		var life_ratio: float = clamp(1.0 - age / 1.45, 0.0, 1.0)
		if life_ratio <= 0.0:
			continue
		var color: Color = _get_color(particle.get("color", Color.WHITE))
		var size: float = float(particle.get("size", 3.0))
		if life_ratio >= CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO:
			canvas.draw_circle(pos, size * (1.0 + 0.4 * life_ratio), Color(color.r, color.g, color.b, 0.18 * life_ratio))
		canvas.draw_circle(pos, size, Color(color.r, color.g, color.b, 0.76 * life_ratio))


func _draw_choice_flight_effect(canvas: CanvasItem, effect: Dictionary, icon_renderer: Object) -> void:
	if not bool(effect.get("active", false)):
		return
	var age: float = max(0.0, float(effect.get("age", 0.0)))
	var duration: float = max(0.001, float(effect.get("duration", 1.86)))
	var progress: float = clamp(age / duration, 0.0, 1.0)
	var source: Vector2 = _get_vector2(effect.get("source_pos", Vector2.ZERO))
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2.ZERO))
	if source == Vector2.ZERO or target == Vector2.ZERO:
		return
	var color: Color = _get_color(effect.get("icon_color", Color(0.45, 0.75, 1.0)))
	var pulse: float = 0.5 + 0.5 * sin(float(_get_draw_msec()) * 0.018)
	_draw_choice_flight_source_card_fade(canvas, _get_rect2(effect.get("source_rect", Rect2())), color, progress)
	_draw_choice_flight_source_burst(canvas, source, color, progress, pulse)
	_draw_choice_flight_particles(canvas, source, target, effect, color, age)
	_draw_choice_flight_core(canvas, source, target, effect, icon_renderer, color, age, duration, pulse)
	_draw_choice_flight_arrival(canvas, target, color, progress, pulse)


func _draw_choice_flight_source_card_fade(canvas: CanvasItem, source_rect: Rect2, color: Color, progress: float) -> void:
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
		return
	var alpha: float = clamp(progress * 3.0, 0.0, 1.0)
	canvas.draw_rect(source_rect.grow(3.0), Color(color.r, color.g, color.b, 0.22 * alpha), false, 2.0)
	canvas.draw_rect(source_rect, Color(4.0 / 255.0, 8.0 / 255.0, 18.0 / 255.0, 0.46 * alpha))


func _draw_choice_flight_source_burst(canvas: CanvasItem, source: Vector2, color: Color, progress: float, pulse: float) -> void:
	var alpha: float = clamp(1.0 - progress * 3.2, 0.0, 1.0)
	if alpha <= 0.0:
		return
	for ring in range(CHOICE_FLIGHT_SOURCE_RING_COUNT):
		var ring_t: float = clamp(progress * 3.0 - float(ring) * 0.18, 0.0, 1.0)
		if ring_t <= 0.0:
			continue
		var radius: float = lerpf(14.0 + float(ring) * 8.0, 74.0 + float(ring) * 12.0, _ease_out_cubic(ring_t))
		canvas.draw_arc(source, radius, 0.0, TAU, FLIGHT_SOURCE_ARC_SEGMENTS, Color(color.r, color.g, color.b, alpha * (0.32 - float(ring) * 0.07)), 2.2)
	canvas.draw_circle(source, 24.0 + pulse * 8.0, Color(color.r, color.g, color.b, alpha * 0.18))


func _draw_choice_flight_particles(canvas: CanvasItem, source: Vector2, target: Vector2, effect: Dictionary, base_color: Color, age: float) -> void:
	var particles: Array = _get_array(effect.get("particles", []))
	var particle_start: int = _recent_start(particles, CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT)
	for particle_index in range(particle_start, particles.size()):
		var value: Variant = particles[particle_index]
		var particle: Dictionary = _get_dict(value)
		var delay: float = float(particle.get("delay", 0.0))
		var duration: float = max(0.001, float(particle.get("duration", 0.75)))
		var t: float = clamp((age - delay) / duration, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var eased: float = _ease_in_out_cubic(t)
		var arc: float = float(particle.get("arc", 64.0))
		var side_offset: float = float(particle.get("side_offset", 0.0)) * float(particle.get("side", 1.0))
		var pos: Vector2 = _choice_flight_bezier(source, target, eased, arc, side_offset)
		var prev_pos: Vector2 = _choice_flight_bezier(source, target, clamp(eased - 0.035, 0.0, 1.0), arc, side_offset)
		var fade: float = sin(t * PI)
		var color: Color = _get_color(particle.get("color", base_color))
		var size: float = float(particle.get("size", 3.0)) * (0.75 + 0.45 * fade)
		canvas.draw_line(prev_pos, pos, Color(color.r, color.g, color.b, 0.32 * fade), max(1.0, size * 0.65))
		canvas.draw_circle(pos, size * 2.3, Color(color.r, color.g, color.b, 0.11 * fade))
		canvas.draw_circle(pos, size, Color(color.r, color.g, color.b, 0.78 * fade))


func _draw_choice_flight_core(
	canvas: CanvasItem,
	source: Vector2,
	target: Vector2,
	effect: Dictionary,
	icon_renderer: Object,
	color: Color,
	age: float,
	duration: float,
	pulse: float
) -> void:
	var core_t: float = clamp((age - 0.10) / max(0.001, duration * 0.76), 0.0, 1.0)
	var eased: float = _ease_out_cubic(core_t)
	var pos: Vector2 = _choice_flight_bezier(source, target, eased, 104.0, 0.0)
	var alpha: float = clamp(sin(clamp(core_t, 0.0, 1.0) * PI) * 1.25, 0.0, 1.0)
	if core_t >= 0.96:
		alpha *= clamp(1.0 - (core_t - 0.96) / 0.04, 0.0, 1.0)
	if alpha <= 0.0:
		return
	var size: float = lerpf(62.0, 34.0, eased) * (1.0 + 0.05 * pulse)
	var rect := Rect2(pos - Vector2(size, size) * 0.5, Vector2(size, size))
	canvas.draw_circle(pos, size * 0.72, Color(color.r, color.g, color.b, 0.24 * alpha))
	canvas.draw_arc(pos, size * 0.58, -PI * 0.35 + age * 5.0, PI * 1.55 + age * 5.0, FLIGHT_CORE_ARC_SEGMENTS, Color(1.0, 1.0, 1.0, 0.55 * alpha), 2.2)
	var icon_choice: Dictionary = _get_dict(effect.get("choice", {})).duplicate(true)
	var skill_id: String = str(effect.get("skill_id", ""))
	if skill_id != "":
		icon_choice["id"] = skill_id
	_draw_icon(canvas, icon_renderer, icon_choice, rect.grow(-6.0), alpha)


func _draw_choice_flight_arrival(canvas: CanvasItem, target: Vector2, color: Color, progress: float, pulse: float) -> void:
	var arrival: float = clamp((progress - 0.56) / 0.44, 0.0, 1.0)
	if arrival <= 0.0:
		return
	var settle: float = _ease_out_cubic(arrival)
	for ring in range(CHOICE_FLIGHT_ARRIVAL_RING_COUNT):
		var local_t: float = clamp(arrival - float(ring) * 0.12, 0.0, 1.0)
		if local_t <= 0.0:
			continue
		var radius: float = lerpf(88.0 + float(ring) * 12.0, 22.0 + float(ring) * 5.0, _ease_out_cubic(local_t))
		var alpha: float = (1.0 - local_t) * 0.34 + 0.12
		canvas.draw_arc(target, radius, 0.0, TAU, FLIGHT_ARRIVAL_ARC_SEGMENTS, Color(color.r, color.g, color.b, alpha * (1.0 - float(ring) * 0.18)), 2.4)
	var core_radius: float = lerpf(4.0, 19.0 + pulse * 2.0, settle)
	canvas.draw_circle(target, core_radius * 1.85, Color(color.r, color.g, color.b, 0.16 * settle))
	canvas.draw_circle(target, core_radius, Color(color.r, color.g, color.b, 0.58 * settle))
	canvas.draw_circle(target, max(2.0, core_radius * 0.38), Color(1.0, 1.0, 1.0, 0.78 * settle))


func _choice_flight_bezier(source: Vector2, target: Vector2, t: float, arc: float, side_offset: float) -> Vector2:
	var direction: Vector2 = target - source
	var normal := Vector2.ZERO
	if direction.length() > 0.001:
		normal = Vector2(-direction.y, direction.x).normalized()
	var control: Vector2 = (source + target) * 0.5 + Vector2(0.0, -arc) + normal * side_offset
	var inv: float = 1.0 - t
	return source * inv * inv + control * 2.0 * inv * t + target * t * t


# Starpoint absorption visual. Reads `starpoint_absorption_effect` straight off
# the runtime state's snapshot (rather than recomputing here) because the state
# is responsible for translating playfield -> screen each frame so the target
# tracks the moving paddle. Effect phases:
#   [0.00, 0.85]  star spirals from above-the-head source down into the player
#                 body with a sparkle trail and ease-in acceleration
#   [0.85, 1.00]  arrival burst ring + central flash, alpha fading out
func _draw_starpoint_absorption_effect(canvas: CanvasItem, runtime_state: Object) -> void:
	if canvas == null or runtime_state == null:
		return
	if not runtime_state.has_method("get_snapshot"):
		return
	var snapshot: Dictionary = _get_dict(runtime_state.get_snapshot())
	var effect: Dictionary = _get_dict(snapshot.get("starpoint_absorption_effect", {}))
	if not bool(effect.get("active", false)):
		return
	var age: float = float(effect.get("age", 0.0))
	var duration: float = max(0.001, float(effect.get("duration", 0.7)))
	var progress: float = clamp(age / duration, 0.0, 1.0)
	var source: Vector2 = _get_vector2(effect.get("source_pos", Vector2.ZERO))
	var target: Vector2 = _get_vector2(effect.get("target_pos", Vector2.ZERO))
	if source == Vector2.ZERO or target == Vector2.ZERO:
		# Update hasn't translated the playfield position yet (first frame after
		# trigger before update tick fires, or owner / view_size missing). Skip
		# rendering until coords resolve so we don't draw a star at (0,0).
		return
	var screen_scale: float = max(0.1, float(effect.get("screen_scale", 1.0)))
	var flight_progress: float = clamp(progress / 0.85, 0.0, 1.0)
	# Ease-in acceleration so the star "drops" into the body rather than
	# coasting at constant velocity. Pow(2.0) gives a clean parabolic feel.
	var eased: float = pow(flight_progress, 2.0)
	var center: Vector2 = source.lerp(target, eased)
	# Spiral offset shrinks to zero on arrival. Negative orbit dir for visual
	# rotation feel; radius scales with screen scale so a zoomed-out viewport
	# doesn't drown the spiral.
	var spiral_angle: float = age * 7.0
	var spiral_radius: float = 22.0 * screen_scale * (1.0 - flight_progress)
	var head_pos: Vector2 = center + Vector2(cos(spiral_angle), sin(spiral_angle)) * spiral_radius
	# --- Sparkle trail (deterministic from particles list) ---
	var particles: Array = _get_array(effect.get("particles", []))
	_draw_starpoint_absorption_trail(canvas, source, target, particles, age, flight_progress, screen_scale)
	# --- Main star + outer glow (during flight phase) ---
	if flight_progress < 1.0:
		var star_size: float = (15.0 - flight_progress * 5.0) * screen_scale
		var head_alpha: float = clampf(1.0 - flight_progress * 0.35, 0.0, 1.0)
		# 흡수되는 것은 방금 주운 무혼이므로 필드 드롭과 같은 합성을 그대로 쓴다.
		# 여기서 실루엣을 따로 만들면 같은 보상이 두 모습으로 갈라진다.
		CommonStarpointVisualHost.draw_muhon_fallback(canvas, head_pos, star_size, head_alpha, 1.0, false, age * 6.0)
	# --- Arrival burst (last 15% of effect) ---
	if progress > 0.85:
		var burst_t: float = clamp((progress - 0.85) / 0.15, 0.0, 1.0)
		var burst_radius: float = lerpf(8.0 * screen_scale, 46.0 * screen_scale, _ease_out_cubic(burst_t))
		var burst_alpha: float = (1.0 - burst_t) * 0.85
		canvas.draw_arc(
			target,
			burst_radius,
			0.0,
			TAU,
			STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS,
			Color(STARPOINT_ABSORPTION_BURST_COLOR.r, STARPOINT_ABSORPTION_BURST_COLOR.g, STARPOINT_ABSORPTION_BURST_COLOR.b, burst_alpha),
			max(1.6, 3.4 * screen_scale * (1.0 - burst_t))
		)
		# Soft inner flash that collapses inward as the burst expands.
		var flash_alpha: float = (1.0 - burst_t) * 0.55
		canvas.draw_circle(target, 18.0 * screen_scale * (1.0 - burst_t * 0.4), Color(STARPOINT_ABSORPTION_CORE_COLOR.r, STARPOINT_ABSORPTION_CORE_COLOR.g, STARPOINT_ABSORPTION_CORE_COLOR.b, flash_alpha))


func _draw_starpoint_absorption_trail(
	canvas: CanvasItem,
	source: Vector2,
	target: Vector2,
	particles: Array,
	age: float,
	flight_progress: float,
	screen_scale: float
) -> void:
	if particles.is_empty():
		return
	# Each particle lags behind the main star by a fixed phase offset so the
	# overall trail looks like a comet tail. Particles ALSO orbit the descending
	# centerline so the trail has a swirling, magical feel rather than a flat
	# line.
	for particle_value in particles:
		if not (particle_value is Dictionary):
			continue
		var particle: Dictionary = particle_value
		var phase: float = float(particle.get("phase", 0.0))
		var radius_seed: float = float(particle.get("radius_seed", 0.5))
		var twinkle_seed: float = float(particle.get("twinkle_seed", 0.5))
		var orbit_dir: float = float(particle.get("orbit_dir", 1.0))
		var lag: float = (radius_seed + 0.15) * 0.18  # 0.027..0.207
		var local_progress: float = clamp(flight_progress - lag, 0.0, 1.0)
		if local_progress <= 0.0:
			continue
		var local_eased: float = pow(local_progress, 2.0)
		var spine: Vector2 = source.lerp(target, local_eased)
		var orbit_angle: float = phase + age * 5.5 * orbit_dir
		var orbit_radius: float = (8.0 + radius_seed * 12.0) * screen_scale * (1.0 - local_progress * 0.7)
		var pos: Vector2 = spine + Vector2(cos(orbit_angle), sin(orbit_angle)) * orbit_radius
		var twinkle: float = 0.55 + 0.45 * sin(age * 6.0 + twinkle_seed * TAU)
		var size: float = max(1.2, (2.6 - local_progress * 1.2) * screen_scale)
		var alpha: float = clampf((1.0 - local_progress) * 0.85 * twinkle, 0.0, 1.0)
		canvas.draw_circle(pos, size * 2.4, Color(STARPOINT_ABSORPTION_GLOW_COLOR.r, STARPOINT_ABSORPTION_GLOW_COLOR.g, STARPOINT_ABSORPTION_GLOW_COLOR.b, alpha * 0.35))
		canvas.draw_circle(pos, size, Color(STARPOINT_ABSORPTION_CORE_COLOR.r, STARPOINT_ABSORPTION_CORE_COLOR.g, STARPOINT_ABSORPTION_CORE_COLOR.b, alpha))


func _recent_start(values: Array, render_limit: int) -> int:
	if render_limit <= 0:
		return values.size()
	return max(0, values.size() - render_limit)


func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - clamp(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv


func _ease_in_out_cubic(t: float) -> float:
	var clamped: float = clamp(t, 0.0, 1.0)
	if clamped < 0.5:
		return 4.0 * clamped * clamped * clamped
	var f: float = -2.0 * clamped + 2.0
	return 1.0 - f * f * f * 0.5


func _draw_icon(canvas: CanvasItem, icon_renderer: Object, skill: Dictionary, rect: Rect2, alpha: float) -> void:
	var skill_id: String = str(skill.get("icon_id", skill.get("id", "")))
	if icon_renderer != null and icon_renderer.has_method("draw_icon"):
		if bool(icon_renderer.draw_icon(canvas, skill_id, rect, alpha, true)):
			return
	_draw_perk_symbol(canvas, rect, _get_color(skill.get("icon_color", Color.WHITE)), str(skill.get("tree", "")), skill_id, alpha)


func _draw_perk_symbol(canvas: CanvasItem, rect: Rect2, color: Color, tree: String, skill_id: String, alpha: float) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = min(rect.size.x, rect.size.y) * 0.36
	var c := Color(color.r, color.g, color.b, alpha)
	var hi := Color(1.0, 1.0, 1.0, 0.82 * alpha)
	if skill_id == "convert_to_gold":
		canvas.draw_circle(center, radius, Color(1.0, 200.0 / 255.0, 40.0 / 255.0, 0.95 * alpha))
		_draw_text_centered(canvas, "G", center + Vector2(0.0, 2.0), int(radius * 1.35), Color(70.0 / 255.0, 42.0 / 255.0, 0.0, alpha))
	elif skill_id == "mystic_dice":
		# 절차 팔자윷 폴백: PNG 로드가 실패해도 미색 몸체·옻칠 캡·적색
		# 매듭의 3가락 다발로 읽히게 한다. 액티브 아이콘과 같은 실루엣이다.
		var yut_body := Color(0.94, 0.82, 0.56, alpha)
		var yut_cap := Color(0.24, 0.09, 0.035, alpha)
		var yut_outline := Color(0.035, 0.02, 0.012, alpha)
		var yut_cord := Color(0.86, 0.12, 0.09, alpha)
		for yut_spec: Array in [
			[Vector2(-0.54, 0.58), Vector2(0.38, -0.58)],
			[Vector2(-0.34, -0.62), Vector2(0.52, 0.55)],
			[Vector2(-0.64, 0.02), Vector2(0.62, -0.05)],
		]:
			var start_offset: Vector2 = yut_spec[0]
			var finish_offset: Vector2 = yut_spec[1]
			var start: Vector2 = center + start_offset * radius
			var finish: Vector2 = center + finish_offset * radius
			canvas.draw_line(start, finish, yut_outline, maxf(3.8, radius * 0.36), true)
			canvas.draw_line(start, finish, yut_body, maxf(2.4, radius * 0.22), true)
			canvas.draw_circle(start, maxf(1.5, radius * 0.13), yut_cap)
			canvas.draw_circle(finish, maxf(1.5, radius * 0.13), yut_cap)
		canvas.draw_circle(center, maxf(1.7, radius * 0.16), yut_cord)
	elif tree.find("unlock") >= 0:
		canvas.draw_circle(center, radius, Color(c.r, c.g, c.b, 0.36 * alpha))
		canvas.draw_arc(center, radius, -PI * 0.75, PI * 0.75, PERK_UNLOCK_SYMBOL_ARC_SEGMENTS, c, 3.0)
		canvas.draw_line(center + Vector2(-radius * 0.45, 0.0), center + Vector2(radius * 0.45, 0.0), hi, 2.0)
		canvas.draw_line(center + Vector2(0.0, -radius * 0.45), center + Vector2(0.0, radius * 0.45), hi, 2.0)
	elif tree == "dash":
		var points: PackedVector2Array = [
			center + Vector2(-radius * 0.8, radius * 0.5),
			center + Vector2(-radius * 0.1, -radius * 0.8),
			center + Vector2(radius * 0.05, -radius * 0.15),
			center + Vector2(radius * 0.8, -radius * 0.35),
			center + Vector2(radius * 0.05, radius * 0.8),
			center + Vector2(-radius * 0.08, radius * 0.15),
		]
		canvas.draw_colored_polygon(points, c)
		canvas.draw_polyline(points, hi, 1.2, true)
	elif tree == "item":
		canvas.draw_rect(Rect2(center - Vector2(radius * 0.75, radius * 0.52), Vector2(radius * 1.5, radius * 1.05)), Color(c.r, c.g, c.b, 0.72 * alpha))
		canvas.draw_line(center + Vector2(-radius * 0.55, -radius * 0.62), center + Vector2(radius * 0.55, -radius * 0.62), hi, 2.0)
		canvas.draw_line(center + Vector2(0.0, -radius * 0.75), center + Vector2(0.0, radius * 0.55), hi, 1.4)
	else:
		canvas.draw_circle(center, radius, Color(c.r, c.g, c.b, 0.36 * alpha))
		canvas.draw_arc(center, radius, 0.0, TAU, PERK_FALLBACK_SYMBOL_ARC_SEGMENTS, c, 2.4)
		canvas.draw_circle(center, radius * 0.36, hi)


# 런타임 선택 상태 패널이 스냅샷의 접힌 융합 projection을 그대로 소비한다
# (TAB presenter와 같은 fold — 융합 소스 퍽을 개별 셀로 재드로우하지 않고
# 재료쌍 합성 아이콘 키 하나로 라우팅).
func _build_acquired_perks_for_snapshot(
	levels: Dictionary,
	catalog: Object,
	runtime_state: Object,
	snapshot: Dictionary,
	owner_raw_projection: bool = false
) -> Array:
	var entries: Array = CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		levels,
		catalog,
		runtime_state,
		snapshot,
		{},
		[],
		Color.WHITE,
		Color.WHITE,
		owner_raw_projection
	)
	# 상태 패널의 아이콘 라우팅은 엔트리 id를 그대로 아이콘 키로 쓴다 —
	# 융합 셀은 재료쌍 합성 키(리비전 포함)로 승격한다(TAB은 id=fusion_id와
	# _draw_id를 분리 유지하는 것과 대비되는 소비자별 계약).
	var filtered: Array = []
	for entry_value: Variant in entries:
		if not (entry_value is Dictionary):
			filtered.append(entry_value)
			continue
		var entry: Dictionary = entry_value as Dictionary
		# 오버레이 "현재 퍽" 계약: 액티브 스킬 해금 퍽(unlocks_skill)은 5-orb
		# 스킬 HUD 소유라 무조건 제외한다 — TAB 프레젠터의 "장착된 해금만
		# 숨김"(equipped lookup) 계약과 다른 소비자별 규칙.
		if str(entry.get("unlocks_skill", "")).strip_edges() != "":
			continue
		# The presenter has already applied the canonical level-desc/id-asc order.
		# Keep that original identity before the status consumer swaps a fusion id
		# for its composite icon key; hover projection uses it to match and update
		# the same owned cell without changing that cell's display position.
		var sort_id := str(entry.get("_sort_id", entry.get("id", "")))
		if not sort_id.is_empty():
			entry["_sort_id"] = sort_id
		var draw_id := str(entry.get("_draw_id", ""))
		if draw_id.begins_with("perk_fusion_pair:"):
			entry["id"] = draw_id
		# 오버레이 상태 패널 계약(dash-token 슬롯 셀 스모크): 셀 플래그를
		# 평면 키(is_slot_cell)로 미러한다 — TAB 프레젠터는 _프리픽스 내부
		# 키(_is_slot_cell)를 쓰는 소비자별 계약.
		if bool(entry.get("_is_slot_cell", false)):
			entry["is_slot_cell"] = true
			entry["slot_cell_index"] = int(entry.get("_slot_cell_index", 0))
			entry["slot_cell_total"] = int(entry.get("_slot_cell_total", 1))
		filtered.append(entry)
	return filtered


# 레거시 3인자 진입점: snapshot 없는 호출을 정본 4인자 fold로 위임한다
# (별도 자체 빌더를 유지하면 projection 미인지 dead 경로가 재발한다).
func _build_acquired_perks(levels: Dictionary, catalog: Object, runtime_state: Object = null) -> Array:
	return _build_acquired_perks_for_snapshot(levels, catalog, runtime_state, {})


func _level_text(choice: Dictionary) -> String:
	if bool(choice.get("hide_level_text", false)):
		return ""
	var override := str(choice.get("level_text", ""))
	if override != "":
		return override
	if bool(choice.get("is_physique_training", false)):
		return LanguageSettings.translate_text("기초 수련")
	if bool(choice.get("is_gold_conversion", false)):
		return LanguageSettings.translate_text("골드")
	if bool(choice.get("is_instant", false)):
		return LanguageSettings.translate_text("즉시")
	# 호란 화기는 무공 비급이 아니라 노획·개조 병기의 밀조도다(병렬 갈래 계약).
	if bool(choice.get("is_weapon_unlock", false)):
		return LanguageSettings.translate_text("밀조도")
	if bool(choice.get("is_skill_manual", false)):
		return LanguageSettings.translate_text("비급")
	if _shows_character_unlock_badge(choice):
		return LanguageSettings.translate_text("비급")
	# 1회성 무공은 경지 대신 태그 — mythic 레어리티는 "절세무공",
	# 그 외는 "고유". 선택 카드와 획득 패널이 같은
	# 라우팅(LanguageSettings)을 쓴다.
	return LanguageSettings.format_mugong_rank(choice, int(choice.get("next_level", 1)))


func _long_level_text(choice: Dictionary) -> String:
	var override := str(choice.get("long_level_text", ""))
	if override != "":
		return override
	if bool(choice.get("is_physique_training", false)):
		return "  (%s)" % LanguageSettings.translate_text("기초 수련")
	if bool(choice.get("is_gold_conversion", false)):
		return "  (500골드)"
	if bool(choice.get("is_instant", false)):
		return "  (즉시 효과)"
	if bool(choice.get("is_weapon_unlock", false)):
		return "  (%s)" % LanguageSettings.translate_text("화기 밀조도")
	if bool(choice.get("is_skill_manual", false)):
		return "  (%s)" % LanguageSettings.translate_text("초식 비급")
	if _shows_character_unlock_badge(choice):
		return "  (%s)" % LanguageSettings.translate_text("초식 비급")
	if str(choice.get("rank_tag", "")).strip_edges() != "":
		return "  (%s)" % _level_text(choice)
	if not _is_scaling_perk_choice(choice):
		return "  (%s)" % _level_text(choice)
	return "  (%s)" % LanguageSettings.format_mugong_level_transition(
		int(choice.get("current_level", 0)),
		int(choice.get("next_level", 1)),
		int(choice.get("max_level", 1))
	)


func _is_scaling_perk_choice(choice: Dictionary) -> bool:
	return (
		int(choice.get("max_level", 1)) > 1
		and not bool(choice.get("is_gold_conversion", false))
		and not bool(choice.get("is_instant", false))
		and not bool(choice.get("is_skill_manual", false))
		and not _shows_character_unlock_badge(choice)
	)


func _shows_character_unlock_badge(choice: Dictionary) -> bool:
	return int(choice.get("max_level", 1)) <= 1 and str(choice.get("character_restriction", "")) != ""


func _level_color(choice: Dictionary, unique: bool, alpha: float) -> Color:
	if unique:
		return Color(105.0 / 255.0, 67.0 / 255.0, 18.0 / 255.0, alpha)
	if bool(choice.get("is_gold_conversion", false)):
		return Color(92.0 / 255.0, 68.0 / 255.0, 22.0 / 255.0, alpha)
	if bool(choice.get("is_instant", false)):
		return Color(38.0 / 255.0, 100.0 / 255.0, 82.0 / 255.0, alpha)
	# Warm parchment needs a dark ink rank. The previous yellow 1성/2성 sat too
	# close to the hanji luminance and disappeared during play.
	return Color(76.0 / 255.0, 50.0 / 255.0, 28.0 / 255.0, alpha)


func _wrap_text(text: String, max_chars: int, max_lines: int) -> Array:
	var lines: Array = []
	var remaining := text.strip_edges()
	while remaining.length() > max_chars and lines.size() < max_lines:
		lines.append(remaining.substr(0, max_chars))
		remaining = remaining.substr(max_chars).strip_edges()
	if remaining != "" and lines.size() < max_lines:
		lines.append(remaining)
	return lines


static func get_full_slot_hint() -> String:
	# 가득 시 실제 규칙은 '새 슬롯-소모 퍽만 제외'다: flag ON에서는 보유
	# 강화에 더해 비소모 후보(슬롯 확장·해금·즉시·골드·수호령)가 전부 계속
	# 나온다 — 특정 부류만 콕 집는 문구는 실제 후보와 다시 어긋난다.
	if PerkConversionFlags.is_enabled():
		return LanguageSettings.translate_text("강화·비소모 퍽만")
	return LanguageSettings.translate_text("보유 퍽 강화만")


func _draw_text(canvas: CanvasItem, text: String, baseline: Vector2, font_size: int, color: Color) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "":
		return
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_text_fitted(
	canvas: CanvasItem,
	text: String,
	baseline: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10,
	font_override: Font = null
) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "" or max_width <= 0.0:
		return
	var fit: Dictionary = _get_fitted_text(font, text, font_size, min_font_size, max_width)
	var fitted_text: String = str(fit.get("text", ""))
	var fitted_size: int = int(fit.get("font_size", font_size))
	if fitted_text == "":
		return
	canvas.draw_string(font, baseline, fitted_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted_size, color)


func _draw_text_centered_fitted(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	var draw_layout := _centered_fitted_text_layout(
		text,
		center,
		font_size,
		max_width,
		min_font_size
	)
	if draw_layout.is_empty():
		return
	var font: Font = draw_layout.get("font", null)
	canvas.draw_string(
		font,
		draw_layout.get("baseline", center),
		str(draw_layout.get("text", "")),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		int(draw_layout.get("font_size", font_size)),
		color
	)


# Node-card cost lane: a 무혼 cost draws as "<amount> <soul orb>" through the
# shared glyph; every other cost (gold, free, mixed copy) keeps its text.
func _draw_action_cost_centered_fitted(
	canvas: CanvasItem,
	action: Dictionary,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	var cost_muhon := int(action.get("cost_muhon", 0))
	if cost_muhon > 0:
		MuhonCostGlyph.draw_centered_fitted(
			canvas,
			_get_font(),
			cost_muhon,
			center,
			font_size,
			color,
			max_width,
			min_font_size
		)
		return
	_draw_text_centered_fitted(
		canvas,
		str(action.get("cost_text", "")),
		center,
		font_size,
		color,
		max_width,
		min_font_size
	)


func _centered_fitted_text_bounds(
	text: String,
	center: Vector2,
	font_size: int,
	max_width: float,
	min_font_size: int = 10
) -> Rect2:
	return _get_rect2(_centered_fitted_text_layout(
		text,
		center,
		font_size,
		max_width,
		min_font_size
	).get("bounds", Rect2()))


func _centered_fitted_text_layout(
	text: String,
	center: Vector2,
	font_size: int,
	max_width: float,
	min_font_size: int
) -> Dictionary:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "" or max_width <= 0.0:
		return {}
	var fit: Dictionary = _get_fitted_text(font, text, font_size, min_font_size, max_width)
	var fitted_text: String = str(fit.get("text", ""))
	var fitted_size: int = int(fit.get("font_size", font_size))
	if fitted_text.is_empty():
		return {}
	var measured: Vector2 = _get_text_size(font, fitted_text, fitted_size)
	var baseline := center - Vector2(measured.x * 0.5, -measured.y * 0.35)
	return {
		"font": font,
		"text": fitted_text,
		"font_size": fitted_size,
		"baseline": baseline,
		"bounds": Rect2(
			Vector2(baseline.x, baseline.y - font.get_ascent(fitted_size)),
			Vector2(measured.x, font.get_height(fitted_size))
		),
	}


func _draw_text_right(canvas: CanvasItem, text: String, right_baseline: Vector2, font_size: int, color: Color) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = _get_font()
	if font == null or text == "":
		return
	var measured: Vector2 = _get_text_size(font, text, font_size)
	canvas.draw_string(font, right_baseline - Vector2(measured.x, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _get_fitted_text(font: Font, text: String, font_size: int, min_font_size: int, max_width: float) -> Dictionary:
	var cache_key: String = "%d|%d|%d|%d|%s" % [
		font.get_instance_id(),
		font_size,
		min_font_size,
		int(ceil(max_width)),
		text,
	]
	if _text_fit_cache.has(cache_key):
		var cached_fit: Variant = _text_fit_cache[cache_key]
		if cached_fit is Dictionary:
			return cached_fit
	var fitted_size: int = font_size
	while fitted_size > min_font_size and _get_text_size(font, text, fitted_size).x > max_width:
		fitted_size -= 1
	var fitted_text: String = text
	if _get_text_size(font, fitted_text, fitted_size).x > max_width:
		fitted_text = _ellipsize_to_width(font, text, max_width, fitted_size)
	var fit := {
		"text": fitted_text,
		"font_size": fitted_size,
	}
	_store_limited_cache(_text_fit_cache, cache_key, fit, TEXT_FIT_CACHE_LIMIT)
	return fit


func _ellipsize_to_width(font: Font, text: String, max_width: float, font_size: int) -> String:
	var suffix := "..."
	if _get_text_size(font, suffix, font_size).x > max_width:
		return ""
	var output := text
	while output.length() > 0:
		var candidate := output + suffix
		if _get_text_size(font, candidate, font_size).x <= max_width:
			return candidate
		output = output.substr(0, output.length() - 1)
	return suffix


func _draw_text_centered(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	font_override: Font = null
) -> void:
	text = LanguageSettings.translate_text(text)
	var font: Font = font_override if font_override != null else _get_font()
	if font == null or text == "":
		return
	var size: Vector2 = _get_text_size(font, text, font_size)
	canvas.draw_string(font, center - Vector2(size.x * 0.5, -size.y * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _prepare_text_caches() -> void:
	var font: Font = _get_font()
	var font_id := 0
	if font != null:
		font_id = font.get_instance_id()
	if _text_cache_font_id == font_id:
		return
	_text_cache_font_id = font_id
	_text_fit_cache.clear()
	_text_size_cache.clear()


func _get_tower_node_compact_font(compact_scale: float) -> Font:
	var base := _get_font()
	if base == null:
		return base
	# At the rail's 8-10px Korean size the fallback font can let adjacent
	# syllable boxes touch. Keep the adjustment scoped to compact tower cards;
	# wider cards and every other HUD surface retain the canonical font metrics.
	var spacing := maxi(1, int(round(compact_scale)))
	if (
		_tower_node_compact_font == null
		or _tower_node_compact_font_base != base
		or _tower_node_compact_font_spacing != spacing
	):
		var variation := FontVariation.new()
		variation.base_font = base
		variation.set_spacing(TextServer.SPACING_GLYPH, spacing)
		_tower_node_compact_font = variation
		_tower_node_compact_font_base = base
		_tower_node_compact_font_spacing = spacing
	return _tower_node_compact_font


func _get_text_size(font: Font, text: String, font_size: int) -> Vector2:
	var cache_key: String = "%d|%d|%s" % [font.get_instance_id(), font_size, text]
	if _text_size_cache.has(cache_key):
		var cached_size: Variant = _text_size_cache[cache_key]
		if cached_size is Vector2:
			return cached_size
	var size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	_store_limited_cache(_text_size_cache, cache_key, size, TEXT_SIZE_CACHE_LIMIT)
	return size


func _store_limited_cache(cache: Dictionary, key: String, value: Variant, limit: int) -> void:
	if limit <= 0:
		return
	if not cache.has(key) and cache.size() >= limit:
		var keys: Array = cache.keys()
		if not keys.is_empty():
			cache.erase(keys[0])
	cache[key] = value


func _get_font() -> Font:
	if _fallback_font == null:
		_fallback_font = ThemeDB.fallback_font
	return _fallback_font


func _capture_draw_msec() -> void:
	_draw_now_msec = (
		_draw_time_override_msec
		if _draw_time_override_msec >= 0
		else Time.get_ticks_msec()
	)


func _get_draw_msec() -> int:
	if _draw_time_override_msec >= 0:
		return _draw_time_override_msec
	if _draw_now_msec <= 0:
		return Time.get_ticks_msec()
	return _draw_now_msec


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _get_rect2(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
