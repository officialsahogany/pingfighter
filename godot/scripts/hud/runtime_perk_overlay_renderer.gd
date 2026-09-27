extends RefCounted

const StartScreen := preload("res://scripts/hud/runtime_perk_start_screen_renderer.gd")

const RewardScreen := preload("res://scripts/hud/runtime_perk_reward_screen_renderer.gd")

const CardTooltipDispatch := preload("res://scripts/hud/runtime_perk_card_tooltip_dispatcher.gd")

const TitlePresentation := preload("res://scripts/hud/runtime_perk_title_renderer.gd")

const UnlockPresentation := preload("res://scripts/hud/runtime_perk_unlock_presentation_renderer.gd")

const RewardSwap := preload("res://scripts/hud/runtime_perk_reward_swap_renderer.gd")

const RewardUpgrades := preload("res://scripts/hud/runtime_perk_reward_upgrade_renderer.gd")

const SelectionEffects := preload("res://scripts/hud/runtime_perk_selection_effect_renderer.gd")

const OverlayButtons := preload("res://scripts/hud/runtime_perk_button_renderer.gd")

const StatusPanel := preload("res://scripts/hud/runtime_perk_status_panel_renderer.gd")

const TowerNodeCards := preload("res://scripts/hud/runtime_perk_tower_node_card_renderer.gd")

const TowerShopCards := preload("res://scripts/hud/runtime_perk_tower_shop_card_renderer.gd")

const TowerCardIcons := preload("res://scripts/hud/runtime_perk_tower_card_icon_renderer.gd")

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

const PresentationClock := preload("res://scripts/hud/runtime_perk_presentation_clock.gd")
var _presentation_clock := PresentationClock.new()

const CardDescriptions := preload("res://scripts/hud/runtime_perk_card_description_renderer.gd")

const ChoiceLabels := preload("res://scripts/hud/runtime_perk_choice_labels.gd")

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")
var _overlay_text_renderer := OverlayTextRenderer.new()
var _title_presentation := TitlePresentation.new(_overlay_text_renderer)
var _choice_labels := ChoiceLabels.new(_overlay_text_renderer)
var _card_descriptions := CardDescriptions.new(_overlay_text_renderer, _choice_labels)
var _card_tooltip_dispatch := CardTooltipDispatch.new()
var _choice_cards := ChoiceCards.new(_overlay_text_renderer, _choice_labels, _presentation_clock)
var _unlock_presentation := UnlockPresentation.new(_overlay_text_renderer, _choice_cards, _presentation_clock)
var _selection_effects := SelectionEffects.new(_choice_cards, _presentation_clock)
var _tower_card_icons := TowerCardIcons.new(_overlay_text_renderer, _choice_cards)
var _tower_shop_cards := TowerShopCards.new(_overlay_text_renderer, _tower_card_icons)
var _tower_node_cards := TowerNodeCards.new(_overlay_text_renderer, _choice_labels, _choice_cards, _tower_card_icons)
var _status_panel := StatusPanel.new(_overlay_text_renderer, _choice_labels, _choice_cards, _presentation_clock)
var _overlay_buttons := OverlayButtons.new(_overlay_text_renderer)
var _reward_swap := RewardSwap.new(_overlay_text_renderer, _choice_cards, _overlay_buttons, _presentation_clock)
var _reward_upgrades := RewardUpgrades.new(_overlay_text_renderer, _choice_labels, _choice_cards, _overlay_buttons, _presentation_clock)
const ChosikOrbOverlay := preload("res://scripts/hud/chosik_socket_orb_overlay_renderer.gd")
var _chosik_orb_overlay := ChosikOrbOverlay.new(_overlay_text_renderer)

const StatsPanelRenderer := preload("res://scripts/hud/runtime_perk_stats_panel_renderer.gd")
var _stats_panel_renderer := StatsPanelRenderer.new()
var _start_screen := StartScreen.new(_overlay_text_renderer, _choice_cards, _card_descriptions, _selection_effects, _title_presentation, _card_tooltip_dispatch)
var _reward_screen := RewardScreen.new(_overlay_text_renderer, _presentation_clock, _choice_cards, _card_descriptions, _overlay_buttons, _selection_effects, _title_presentation, _card_tooltip_dispatch, _reward_upgrades, _reward_swap, _status_panel, _stats_panel_renderer)

const RuntimePerkTooltipCopy := preload("res://scripts/hud/runtime_perk_tooltip_copy.gd")

const Fb24Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Fb24RewardPanel := preload("res://scripts/ui/fb24_reward_panel_drawer.gd")
var _fb24_reward_panel:
	get:
		return _status_panel._fb24_reward_panel
	set(value):
		_status_panel._fb24_reward_panel = value

const MetaPerf = StatsPanelRenderer.MetaPerf

const UnlockSwapChromeDrawer := preload("res://scripts/hud/unlock_swap_chrome_drawer.gd")
const UnlockSwapLayout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")
var _unlock_swap_chrome:
	get:
		return _unlock_presentation._unlock_swap_chrome
	set(value):
		_unlock_presentation._unlock_swap_chrome = value

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const LanguageSettings = OverlayTextRenderer.LanguageSettings
const CharacterInfoOverlayPerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const CharacterInfoOverlayTooltipPresenter := preload("res://scripts/hud/character_info_overlay_tooltip_presenter.gd")
# 하단 능력치 원장은 캐릭터 정보창과 "같은 값 / 같은 그림"이어야 하므로 행 조립기,
# 드로어, 색/스케일 상수를 전부 그쪽에서 그대로 끌어 쓴다. 여기서 상수를 다시
# 타이핑하면 두 화면이 조용히 갈라진다.
const CharacterInfoOverlayState = StatsPanelRenderer.CharacterInfoOverlayState
const CharacterInfoOverlayStatsPresenter = StatsPanelRenderer.CharacterInfoOverlayStatsPresenter
const PlayerCharacterRuntime = StatsPanelRenderer.PlayerCharacterRuntime
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkEffectiveLevels := preload("res://scripts/characters/runtime_perk_effective_levels.gd")
const RuntimePerkEffectiveStatQuerySurface := preload(
	"res://scripts/characters/runtime_perk_effective_stat_query_surface.gd"
)
const RuntimePerkTrainingStatPreview = StatsPanelRenderer.RuntimePerkTrainingStatPreview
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
const RuntimePerkTraditionalChrome = StatsPanelRenderer.RuntimePerkTraditionalChrome
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const MuhonCostGlyph := preload("res://scripts/hud/muhon_cost_glyph.gd")
const RuntimePerkChoiceCloseBeat := preload("res://scripts/hud/runtime_perk_choice_close_beat.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const TowerAscentNodeModalLocalization = StatsPanelRenderer.TowerAscentNodeModalLocalization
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

const SHOP_LUCKY_POUCH_FALLBACK_GLYPH = TowerCardIcons.SHOP_LUCKY_POUCH_FALLBACK_GLYPH
const SHOP_LUCKY_POUCH_ICON_PATH = TowerCardIcons.SHOP_LUCKY_POUCH_ICON_PATH
const CARD_RADIUS := 8.0
const PANEL_RADIUS := 8.0
const CHOICE_MODAL_PARTICLE_DRAW_LIMIT = SelectionEffects.CHOICE_MODAL_PARTICLE_DRAW_LIMIT
const CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO = SelectionEffects.CHOICE_MODAL_PARTICLE_COMPACT_LIFE_RATIO
const CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT = SelectionEffects.CHOICE_FLIGHT_PARTICLE_DRAW_LIMIT
const CHOICE_FLIGHT_SOURCE_RING_COUNT = SelectionEffects.CHOICE_FLIGHT_SOURCE_RING_COUNT
const CHOICE_FLIGHT_ARRIVAL_RING_COUNT = SelectionEffects.CHOICE_FLIGHT_ARRIVAL_RING_COUNT
# Starpoint absorption: small spiral-descent visual that plays after the perk
# modal fully closes. Mirrors the data layout written by
# runtime_perk_state.gd's `_start_starpoint_absorption_effect` /
# `_update_starpoint_absorption_effect`.
const STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS = SelectionEffects.STARPOINT_ABSORPTION_ARRIVAL_ARC_SEGMENTS
# 흡수되는 것은 방금 주운 무혼이므로 필드 드롭과 같은 팔레트를 공유한다.
# 여기서 색을 다시 타이핑하면 리브랜드가 이 표면만 조용히 놓친다.
const STARPOINT_ABSORPTION_GLOW_COLOR = SelectionEffects.STARPOINT_ABSORPTION_GLOW_COLOR
const STARPOINT_ABSORPTION_CORE_COLOR = SelectionEffects.STARPOINT_ABSORPTION_CORE_COLOR
const STARPOINT_ABSORPTION_BURST_COLOR = SelectionEffects.STARPOINT_ABSORPTION_BURST_COLOR
const TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO = SelectionEffects.TEMP_TOWER_REWARD_ABSORB_LIFT_RATIO
const TEMP_TOWER_REWARD_ABSORB_LIFT_PX = SelectionEffects.TEMP_TOWER_REWARD_ABSORB_LIFT_PX
const TOWER_START_NOTICE_OFFSET_Y = StartScreen.TOWER_START_NOTICE_OFFSET_Y
const TOWER_START_COUNTDOWN_OFFSET_Y = StartScreen.TOWER_START_COUNTDOWN_OFFSET_Y
const FLIGHT_SOURCE_ARC_SEGMENTS = SelectionEffects.FLIGHT_SOURCE_ARC_SEGMENTS
const FLIGHT_CORE_ARC_SEGMENTS = SelectionEffects.FLIGHT_CORE_ARC_SEGMENTS
const FLIGHT_ARRIVAL_ARC_SEGMENTS = SelectionEffects.FLIGHT_ARRIVAL_ARC_SEGMENTS
const PERK_UNLOCK_SYMBOL_ARC_SEGMENTS = ChoiceCards.PERK_UNLOCK_SYMBOL_ARC_SEGMENTS
const PERK_FALLBACK_SYMBOL_ARC_SEGMENTS = ChoiceCards.PERK_FALLBACK_SYMBOL_ARC_SEGMENTS
const CARD_ICON_MEDALLION_WIDTH_RATIO = ChoiceCards.CARD_ICON_MEDALLION_WIDTH_RATIO
const CARD_ICON_MEDALLION_HEIGHT_RATIO = ChoiceCards.CARD_ICON_MEDALLION_HEIGHT_RATIO
const CARD_ICON_DRAW_SCALE = RewardUpgrades.CARD_ICON_DRAW_SCALE
const CARD_ICON_MEDALLION_MIN_SIZE = ChoiceCards.CARD_ICON_MEDALLION_MIN_SIZE
# 메달리온 바깥 그림자 링은 draw_circle(medallion_radius + 5)로 그려진다. 여백
# 계산은 반드시 이 링까지 포함해야 한다.
const CARD_MEDALLION_RADIUS_RATIO = RewardUpgrades.CARD_MEDALLION_RADIUS_RATIO
const CARD_MEDALLION_RIM_PAD = RewardUpgrades.CARD_MEDALLION_RIM_PAD
# 이름판 상단 비율. _draw_card의 그리기와 메달리온 밴드 계산이 같은 값을 읽는다.
const CARD_NAMEPLATE_TOP_RATIO = RewardUpgrades.CARD_NAMEPLATE_TOP_RATIO
const CARD_NAMEPLATE_HEIGHT_RATIO = RewardUpgrades.CARD_NAMEPLATE_HEIGHT_RATIO
# S3 reuses the two colors that previously painted the entire numeric-effect line
# and the friendly body line. Only their ownership changes: body stays dark ink,
# numeric/time/multiplier segments receive the existing warm-brown accent.
const CARD_DESCRIPTION_BODY_COLOR = CardDescriptions.CARD_DESCRIPTION_BODY_COLOR
const CARD_DESCRIPTION_EMPHASIS_COLOR = CardDescriptions.CARD_DESCRIPTION_EMPHASIS_COLOR
# MC-D: 카드 호버 변형에서 능력치 행 묶음과 fine_print 사이 간격(px).
const CARD_HOVER_FINE_PRINT_GAP = CardDescriptions.CARD_HOVER_FINE_PRINT_GAP
# 메달리온이 앉을 수 있는 세로 밴드 = [종이 상단 + 위 여백, 이름판 상단 - 아래 여백].
# 카드 높이 390 -> 316 축소(2026-08-06) 뒤 비율식 반지름(0.315 * h * 0.56 + 5)이
# 밴드보다 커져 바깥 링이 상단 황동 테두리를 파고들고(라이브 1.32배율에서 종이면
# 위로 약 1px) 하단은 이름판에 3px 물렸다. 이제 비율은 "희망 크기"일 뿐이고 실제
# 크기는 밴드가 정한다. 봉인:
# runtime_perk_traditional_choice_ui_smoke._verify_card_medallion_clearance
const CARD_MEDALLION_TOP_CLEARANCE_RATIO = ChoiceCards.CARD_MEDALLION_TOP_CLEARANCE_RATIO
const CARD_MEDALLION_TOP_CLEARANCE_MIN = ChoiceCards.CARD_MEDALLION_TOP_CLEARANCE_MIN
const CARD_MEDALLION_TOP_CLEARANCE_MAX = ChoiceCards.CARD_MEDALLION_TOP_CLEARANCE_MAX
const CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO = ChoiceCards.CARD_MEDALLION_BOTTOM_CLEARANCE_RATIO
const CARD_MEDALLION_BOTTOM_CLEARANCE_MIN = ChoiceCards.CARD_MEDALLION_BOTTOM_CLEARANCE_MIN
const CARD_MEDALLION_BOTTOM_CLEARANCE_MAX = ChoiceCards.CARD_MEDALLION_BOTTOM_CLEARANCE_MAX
const CARD_SELECTION_TRANSITION_MSEC = ChoiceCards.CARD_SELECTION_TRANSITION_MSEC
const CARD_SELECTION_LIFT = TitlePresentation.CARD_SELECTION_LIFT
const CARD_SELECTION_SCALE = TitlePresentation.CARD_SELECTION_SCALE
# "현재 무공" 슬롯의 성급 금박 명패. 폰트는 셀 폭에 비례하는데 명패 높이가 16px
# 리터럴로 고정돼 있어, 셀이 커지면 어두운 글자가 명패 아래 어두운 셀 위로 흘러
# "글자 하단이 잘렸다"로 읽혔다(2026-08-07). 높이는 실제 폰트 메트릭에서 뽑는다.
# 성장 경지가 없는(max_level == 1) 무공 중, 명패에 전용 등급 문구를 실어야 하는
# 계열. 프레젠터가 `_level_text`로 정본 문구를 내려 준다(합일 -> "합일"). 단일
# 습득형의 범용 태그(고유 / 비급 / 절세무공)는 여기 넣지 않는다 -- 그건 TAB
# 정보창의 넓은 셀 계약이고, 이 좁은 명패는 "무엇으로 얻은 칸인가"만 말한다.
const STATUS_BADGE_TAG_TREES = StatusPanel.STATUS_BADGE_TAG_TREES
const STATUS_DEFAULT_HEADING = StatusPanel.STATUS_DEFAULT_HEADING
const STATUS_BADGE_FONT_RATIO = StatusPanel.STATUS_BADGE_FONT_RATIO
const STATUS_BADGE_MIN_FONT = StatusPanel.STATUS_BADGE_MIN_FONT
const STATUS_BADGE_VERTICAL_PADDING = StatusPanel.STATUS_BADGE_VERTICAL_PADDING
const STATUS_BADGE_HORIZONTAL_PADDING = StatusPanel.STATUS_BADGE_HORIZONTAL_PADDING
const STATUS_BADGE_BOTTOM_MARGIN_RATIO = StatusPanel.STATUS_BADGE_BOTTOM_MARGIN_RATIO
const STATUS_BADGE_BOTTOM_MARGIN_MIN = StatusPanel.STATUS_BADGE_BOTTOM_MARGIN_MIN
# `_draw_text_centered`가 쓰는 baseline 근사 계수. 박스 안에 글자를 가두는 계산은
# 이 계수를 그대로 되짚어야 draw와 어긋나지 않는다.
const TEXT_CENTER_BASELINE_RATIO = StatusPanel.TEXT_CENTER_BASELINE_RATIO
const TRADITIONAL_ORNAMENT_ATLAS_PATH := "res://assets/ui/runtime_perk/runtime_perk_inkwash_ornament_atlas_imagegen_v1.png"
const TRADITIONAL_CARD_PAPER_TEXTURE_PATH := "res://assets/ui/runtime_perk/runtime_perk_hanji_card_surface_imagegen_v2.png"
const TOWER_REWARD_UPGRADE_CHROME_PATH = RewardUpgrades.TOWER_REWARD_UPGRADE_CHROME_PATH
const TOWER_REWARD_UPGRADE_CHROME_SIZE = RewardUpgrades.TOWER_REWARD_UPGRADE_CHROME_SIZE
const TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH = RewardUpgrades.TOWER_REWARD_UPGRADE_CHROME_MANIFEST_PATH
const TOWER_REWARD_CURRENT_OWNED_STAMP_PATH = RewardUpgrades.TOWER_REWARD_CURRENT_OWNED_STAMP_PATH
const TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE = RewardUpgrades.TOWER_REWARD_CURRENT_OWNED_STAMP_SIZE
const PREWARM_ASSETS_STEP_TRADITIONAL_ORNAMENT := 0
const PREWARM_ASSETS_STEP_TRADITIONAL_PAPER := 1
const PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_CHROME := 2
const PREWARM_ASSETS_STEP_TOWER_REWARD_CURRENT_STAMP := 3
const PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_FLAME := 4
const PREWARM_ASSETS_STEP_UNLOCK_PANEL := 5
const PREWARM_ASSETS_STEP_MYTHIC_LIGHTBURST := 6
const PREWARM_ASSETS_STEP_MYTHIC_SMOKE := 7
const PREWARM_ASSETS_STEP_ANGEL_BLESSING := 8
const PREWARM_ASSETS_STEP_MYSTIC_DICE := 9
const PREWARM_ASSETS_STEP_FUSION_OVERLAY := 10
const PREWARM_ASSETS_STEP_UNIFIED_BUTTONS := 11
const PREWARM_ASSETS_STEP_FUSION_COLD_BOOT := 12
const PREWARM_ASSETS_STEP_TEXT_CACHE := 13
const PREWARM_ASSETS_STEP_DONE := 14
const TITLE_TEXT = TitlePresentation.TITLE_TEXT
const UNLOCK_SHOWCASE_PANEL_TEXTURE_PATH := "res://assets/sprites/hud/runtime_perk_unlock_showcase_panel_imagegen_v1.png"
const UNLOCK_SHOWCASE_PANEL_ASPECT = UnlockPresentation.UNLOCK_SHOWCASE_PANEL_ASPECT
const UNLOCK_SHOWCASE_PANEL_MIN_WIDTH = UnlockPresentation.UNLOCK_SHOWCASE_PANEL_MIN_WIDTH
const UNLOCK_SHOWCASE_PANEL_MAX_WIDTH = UnlockPresentation.UNLOCK_SHOWCASE_PANEL_MAX_WIDTH
const UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN = UnlockPresentation.UNLOCK_SHOWCASE_PANEL_HORIZONTAL_MARGIN
const UNLOCK_SHOWCASE_TITLE_TEXT = UnlockPresentation.UNLOCK_SHOWCASE_TITLE_TEXT
const UNLOCK_SHOWCASE_PROMPT_TEXT = UnlockPresentation.UNLOCK_SHOWCASE_PROMPT_TEXT
const TITLE_FONT_SIZE = TitlePresentation.TITLE_FONT_SIZE
const TOWER_REWARD_BALANCE_FONT_SIZE = RewardScreen.TOWER_REWARD_BALANCE_FONT_SIZE
const TOWER_REWARD_BALANCE_MIN_FONT_SIZE = RewardScreen.TOWER_REWARD_BALANCE_MIN_FONT_SIZE
const TOWER_REWARD_BALANCE_ICON_FONT_RATIO = RewardScreen.TOWER_REWARD_BALANCE_ICON_FONT_RATIO
const TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO = RewardScreen.TOWER_REWARD_BALANCE_TEXT_GAP_ICON_RATIO
const TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO = RewardScreen.TOWER_REWARD_BALANCE_ROW_HEIGHT_FONT_RATIO
const TOWER_REWARD_BALANCE_TITLE_OFFSET = RewardScreen.TOWER_REWARD_BALANCE_TITLE_OFFSET
const TOWER_REWARD_BALANCE_RIGHT_MARGIN = RewardScreen.TOWER_REWARD_BALANCE_RIGHT_MARGIN
const TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO = RewardScreen.TOWER_REWARD_BALANCE_OUTLINE_FONT_RATIO
const TOWER_REWARD_ACQUISITION_FONT_RATIO = RewardScreen.TOWER_REWARD_ACQUISITION_FONT_RATIO
const TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE = RewardScreen.TOWER_REWARD_ACQUISITION_MIN_FONT_SIZE
const TOWER_REWARD_ACQUISITION_TOP_GAP = RewardScreen.TOWER_REWARD_ACQUISITION_TOP_GAP
const TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO = RewardScreen.TOWER_REWARD_ACQUISITION_ROW_HEIGHT_FONT_RATIO
const MYTHIC_REVEAL_LIGHTBURST_PATH := "res://assets/sprites/hud/mythic_reveal_lightburst_v1.png"
const MYTHIC_REVEAL_SMOKE_PATH := "res://assets/sprites/hud/mythic_reveal_smoke_v1.png"
const MYTHIC_REVEAL_DURATION = UnlockPresentation.MYTHIC_REVEAL_DURATION
const MYTHIC_GOLD_DEEP = ChoiceCards.MYTHIC_GOLD_DEEP
const MYTHIC_GOLD_BRIGHT = ChoiceCards.MYTHIC_GOLD_BRIGHT
const MYTHIC_GOLD_HIGHLIGHT = ChoiceCards.MYTHIC_GOLD_HIGHLIGHT
const MYTHIC_GOLD_AMBER = ChoiceCards.MYTHIC_GOLD_AMBER
const MYTHIC_ORNAMENT_SPARKLE_COUNT = ChoiceCards.MYTHIC_ORNAMENT_SPARKLE_COUNT
const MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT = ChoiceCards.MYTHIC_ORNAMENT_COMPACT_SPARKLE_COUNT
const MYTHIC_ORNAMENT_CROWN_MIN_REF = ChoiceCards.MYTHIC_ORNAMENT_CROWN_MIN_REF
const TITLE_SHADOW_DRAW_COUNT = TitlePresentation.TITLE_SHADOW_DRAW_COUNT
const TEXT_FIT_CACHE_LIMIT = OverlayTextRenderer.TEXT_FIT_CACHE_LIMIT
const TEXT_SIZE_CACHE_LIMIT = OverlayTextRenderer.TEXT_SIZE_CACHE_LIMIT
# 능력치 행 재조립 주기(ms). 모달이 열려 있는 동안 게임플레이는 멈춰 있어
# 수치가 바뀌지 않지만, 어떤 경로로든 값이 갱신되면 늦어도 이 주기 안에는
# 따라잡도록 안전망을 둔다.
const STATS_BAND_REBUILD_INTERVAL_MSEC = StatsPanelRenderer.STATS_BAND_REBUILD_INTERVAL_MSEC
const TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC = StatsPanelRenderer.TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC
const TRAINING_STAT_PREVIEW_VISIBLE_MSEC := 400
const TRAINING_STAT_PREVIEW_FADE_GAIN = StatsPanelRenderer.TRAINING_STAT_PREVIEW_FADE_GAIN
const TRAINING_STAT_PREVIEW_FADE_BIAS = StatsPanelRenderer.TRAINING_STAT_PREVIEW_FADE_BIAS
const TOWER_NODE_HOVER_ICON_SCALE = TowerNodeCards.TOWER_NODE_HOVER_ICON_SCALE
const TOWER_NODE_HOVER_LIFT = TowerNodeCards.TOWER_NODE_HOVER_LIFT
const TOWER_NODE_OTHER_DIM_ALPHA := 0.10
const TOWER_NODE_HOVER_DETAIL_ROW_LIMIT = TowerNodeCards.TOWER_NODE_HOVER_DETAIL_ROW_LIMIT
const TOWER_NODE_COMPACT_CARD_MAX_ASPECT = TowerNodeCards.TOWER_NODE_COMPACT_CARD_MAX_ASPECT
const TOWER_NODE_COMPACT_CARD_BASE_WIDTH = TowerNodeCards.TOWER_NODE_COMPACT_CARD_BASE_WIDTH
const TOWER_NODE_COMPACT_CARD_BASE_HEIGHT = TowerNodeCards.TOWER_NODE_COMPACT_CARD_BASE_HEIGHT
const TOWER_NODE_DESCRIPTION_ROW_LIMIT = TowerNodeCards.TOWER_NODE_DESCRIPTION_ROW_LIMIT
const TOWER_NODE_BONUS_BADGE_ROW_LIMIT = TowerNodeCards.TOWER_NODE_BONUS_BADGE_ROW_LIMIT
# CharacterInfoOverlayStatsPresenter.build_player_stat_rows is the canonical
# row order. Training hover may only target these exact indices; an unsupported
# key must resolve to -1 rather than lighting an unrelated row.
const TRAINING_STAT_ROW_INDEX_BY_KEY = StatsPanelRenderer.TRAINING_STAT_ROW_INDEX_BY_KEY

var _fallback_font: Font:
	get:
		return _overlay_text_renderer._fallback_font
	set(value):
		_overlay_text_renderer._fallback_font = value
var _tower_node_compact_font: FontVariation:
	get:
		return _overlay_text_renderer._tower_node_compact_font
	set(value):
		_overlay_text_renderer._tower_node_compact_font = value
var _tower_node_compact_font_base: Font:
	get:
		return _overlay_text_renderer._tower_node_compact_font_base
	set(value):
		_overlay_text_renderer._tower_node_compact_font_base = value
var _tower_node_compact_font_spacing:
	get:
		return _overlay_text_renderer._tower_node_compact_font_spacing
	set(value):
		_overlay_text_renderer._tower_node_compact_font_spacing = value
var _draw_now_msec:
	get:
		return _presentation_clock._draw_now_msec
	set(value):
		_presentation_clock._draw_now_msec = value
var _draw_time_override_msec:
	get:
		return _presentation_clock._draw_time_override_msec
	set(value):
		_presentation_clock._draw_time_override_msec = value
var _title_text_size:
	get:
		return _title_presentation._title_text_size
	set(value):
		_title_presentation._title_text_size = value
var _title_text_line: TextLine:
	get:
		return _title_presentation._title_text_line
	set(value):
		_title_presentation._title_text_line = value
var _title_text_line_font_id:
	get:
		return _title_presentation._title_text_line_font_id
	set(value):
		_title_presentation._title_text_line_font_id = value
var _title_text_line_font_size:
	get:
		return _title_presentation._title_text_line_font_size
	set(value):
		_title_presentation._title_text_line_font_size = value
var _title_text_line_language:
	get:
		return _title_presentation._title_text_line_language
	set(value):
		_title_presentation._title_text_line_language = value
var _title_text_line_source:
	get:
		return _title_presentation._title_text_line_source
	set(value):
		_title_presentation._title_text_line_source = value
var _text_fit_cache: Dictionary:
	get:
		return _overlay_text_renderer._text_fit_cache
	set(value):
		_overlay_text_renderer._text_fit_cache = value
var _text_size_cache: Dictionary:
	get:
		return _overlay_text_renderer._text_size_cache
	set(value):
		_overlay_text_renderer._text_size_cache = value
var _text_cache_font_id:
	get:
		return _overlay_text_renderer._text_cache_font_id
	set(value):
		_overlay_text_renderer._text_cache_font_id = value
var _back_glow_stylebox: StyleBoxFlat:
	get:
		return _choice_cards._back_glow_stylebox
	set(value):
		_choice_cards._back_glow_stylebox = value
# Per-card description wrap cache: rebuilt only when the choice set or card
# width changes (the modal redraws every frame for its animation).
var _card_desc_cache_signature:
	get:
		return _card_descriptions._card_desc_cache_signature
	set(value):
		_card_descriptions._card_desc_cache_signature = value
var _card_desc_cache: Array:
	get:
		return _card_descriptions._card_desc_cache
	set(value):
		_card_descriptions._card_desc_cache = value
# MC-D: 마지막 draw 에서 실제로 호버 변형(능력치)을 그린 카드 인덱스. 씰 영수증용.
var _last_card_desc_hovered_index:
	get:
		return _card_descriptions._last_card_desc_hovered_index
	set(value):
		_card_descriptions._last_card_desc_hovered_index = value
var _choice_visual_signature:
	get:
		return _choice_cards._choice_visual_signature
	set(value):
		_choice_cards._choice_visual_signature = value
var _choice_visual_index:
	get:
		return _choice_cards._choice_visual_index
	set(value):
		_choice_cards._choice_visual_index = value
var _choice_visual_previous_index:
	get:
		return _choice_cards._choice_visual_previous_index
	set(value):
		_choice_cards._choice_visual_previous_index = value
var _choice_visual_transition_started_msec:
	get:
		return _choice_cards._choice_visual_transition_started_msec
	set(value):
		_choice_cards._choice_visual_transition_started_msec = value
var _tower_reward_slot_session_id:
	get:
		return _status_panel._tower_reward_slot_session_id
	set(value):
		_status_panel._tower_reward_slot_session_id = value
var _tower_reward_slot_keys: Array[String]:
	get:
		return _status_panel._tower_reward_slot_keys
	set(value):
		_status_panel._tower_reward_slot_keys = value
var _tower_reward_slot_highlight_keys: Array[String]:
	get:
		return _status_panel._tower_reward_slot_highlight_keys
	set(value):
		_status_panel._tower_reward_slot_highlight_keys = value
var _tower_reward_hover_preview_signature:
	get:
		return _status_panel._tower_reward_hover_preview_signature
	set(value):
		_status_panel._tower_reward_hover_preview_signature = value
var _tower_reward_hover_preview_cache_valid:
	get:
		return _status_panel._tower_reward_hover_preview_cache_valid
	set(value):
		_status_panel._tower_reward_hover_preview_cache_valid = value
var _tower_reward_hover_preview_model: Dictionary:
	get:
		return _status_panel._tower_reward_hover_preview_model
	set(value):
		_status_panel._tower_reward_hover_preview_model = value
var _tower_reward_hover_preview_build_count:
	get:
		return _status_panel._tower_reward_hover_preview_build_count
	set(value):
		_status_panel._tower_reward_hover_preview_build_count = value
var _tower_reward_hover_grid_signature:
	get:
		return _status_panel._tower_reward_hover_grid_signature
	set(value):
		_status_panel._tower_reward_hover_grid_signature = value
var _tower_reward_hover_grid_cache_valid:
	get:
		return _status_panel._tower_reward_hover_grid_cache_valid
	set(value):
		_status_panel._tower_reward_hover_grid_cache_valid = value
var _tower_reward_hover_grid_entries: Array:
	get:
		return _status_panel._tower_reward_hover_grid_entries
	set(value):
		_status_panel._tower_reward_hover_grid_entries = value
var _tower_reward_hover_grid_build_count:
	get:
		return _status_panel._tower_reward_hover_grid_build_count
	set(value):
		_status_panel._tower_reward_hover_grid_build_count = value
var _tower_reward_hover_effective_levels: Object:
	get:
		return _status_panel._tower_reward_hover_effective_levels
	set(value):
		_status_panel._tower_reward_hover_effective_levels = value
var _tower_reward_hover_effective_query_surface: Object:
	get:
		return _status_panel._tower_reward_hover_effective_query_surface
	set(value):
		_status_panel._tower_reward_hover_effective_query_surface = value
var _tower_reward_hover_landing_projection_count:
	get:
		return _status_panel._tower_reward_hover_landing_projection_count
	set(value):
		_status_panel._tower_reward_hover_landing_projection_count = value
var _tower_reward_landing_draw_count:
	get:
		return _status_panel._tower_reward_landing_draw_count
	set(value):
		_status_panel._tower_reward_landing_draw_count = value
var _tower_reward_material_draw_count:
	get:
		return _status_panel._tower_reward_material_draw_count
	set(value):
		_status_panel._tower_reward_material_draw_count = value
var _tower_reward_upgrade_layout: Object:
	get:
		return _reward_upgrades._tower_reward_upgrade_layout
	set(value):
		_reward_upgrades._tower_reward_upgrade_layout = value
var _tower_reward_mugong_swap_layout: Object:
	get:
		return _reward_swap._tower_reward_mugong_swap_layout
	set(value):
		_reward_swap._tower_reward_mugong_swap_layout = value
var _last_tower_reward_upgrade_lod_trace:
	get:
		return _reward_upgrades._last_tower_reward_upgrade_lod_trace
	set(value):
		_reward_upgrades._last_tower_reward_upgrade_lod_trace = value
var _last_tower_reward_upgrade_lod_reason:
	get:
		return _reward_upgrades._last_tower_reward_upgrade_lod_reason
	set(value):
		_reward_upgrades._last_tower_reward_upgrade_lod_reason = value
var _last_tower_reward_upgrade_draw_receipt: Dictionary:
	get:
		return _reward_upgrades._last_tower_reward_upgrade_draw_receipt
	set(value):
		_reward_upgrades._last_tower_reward_upgrade_draw_receipt = value
var _last_tower_reward_absorption_draw_receipt: Dictionary:
	get:
		return _reward_screen._last_tower_reward_absorption_draw_receipt
	set(value):
		_reward_screen._last_tower_reward_absorption_draw_receipt = value
var _last_tower_reward_status_badge_draw_receipt: Dictionary:
	get:
		return _status_panel._last_tower_reward_status_badge_draw_receipt
	set(value):
		_status_panel._last_tower_reward_status_badge_draw_receipt = value
var _tower_reward_upgrade_success_fx_host: Node2D:
	get:
		return _reward_upgrades._tower_reward_upgrade_success_fx_host
	set(value):
		_reward_upgrades._tower_reward_upgrade_success_fx_host = value
var _tower_reward_upgrade_success_host_attachment_pending:
	get:
		return _reward_upgrades._tower_reward_upgrade_success_host_attachment_pending
	set(value):
		_reward_upgrades._tower_reward_upgrade_success_host_attachment_pending = value
var _tower_active_item_icon_renderer: Object:
	get:
		return _tower_card_icons._tower_active_item_icon_renderer
	set(value):
		_tower_card_icons._tower_active_item_icon_renderer = value
# prewarm_assets가 채우는 디스크리트 프리웜 캐시 — draw 핫패스는 조회만
# 한다(미스 시 절차 폴백, 핫패스 로드 금지 트랩).
var _unlock_showcase_panel_texture: Texture2D:
	get:
		return _unlock_presentation._unlock_showcase_panel_texture
	set(value):
		_unlock_presentation._unlock_showcase_panel_texture = value
var _mythic_reveal_lightburst_texture: Texture2D:
	get:
		return _unlock_presentation._mythic_reveal_lightburst_texture
	set(value):
		_unlock_presentation._mythic_reveal_lightburst_texture = value
var _mythic_reveal_smoke_texture: Texture2D:
	get:
		return _unlock_presentation._mythic_reveal_smoke_texture
	set(value):
		_unlock_presentation._mythic_reveal_smoke_texture = value
var _traditional_ornament_atlas_texture: Texture2D:
	get:
		return _choice_cards._traditional_ornament_atlas_texture
	set(value):
		_choice_cards._traditional_ornament_atlas_texture = value
var _traditional_card_paper_texture: Texture2D:
	get:
		return _choice_cards._traditional_card_paper_texture
	set(value):
		_choice_cards._traditional_card_paper_texture = value
var _tower_reward_upgrade_chrome_texture: Texture2D:
	get:
		return _reward_upgrades._tower_reward_upgrade_chrome_texture
	set(value):
		_reward_upgrades._tower_reward_upgrade_chrome_texture = value
var _tower_reward_current_owned_stamp_texture: Texture2D:
	get:
		return _reward_upgrades._tower_reward_current_owned_stamp_texture
	set(value):
		_reward_upgrades._tower_reward_current_owned_stamp_texture = value
var _shop_lucky_pouch_icon_texture: Texture2D:
	get:
		return _tower_card_icons._shop_lucky_pouch_icon_texture
	set(value):
		_tower_card_icons._shop_lucky_pouch_icon_texture = value
var _last_shop_lucky_pouch_draw_source:
	get:
		return _tower_card_icons._last_shop_lucky_pouch_draw_source
	set(value):
		_tower_card_icons._last_shop_lucky_pouch_draw_source = value
var _last_tower_reward_upgrade_chrome_source:
	get:
		return _reward_upgrades._last_tower_reward_upgrade_chrome_source
	set(value):
		_reward_upgrades._last_tower_reward_upgrade_chrome_source = value

# 하단 능력치 원장 캐시. 행 조립(build_player_stat_rows)은 레지스트리 모듈을
# 여러 개 훑는 비싼 작업이라 시그니처가 바뀔 때만 다시 만들고, 매 프레임에는
# 프레젠터의 표시 캐시 갱신 + 드로우만 돌린다.
var _training_stat_preview_model: Dictionary:
	get:
		return _stats_panel_renderer._training_stat_preview_model
var _tower_node_hover_layout_signature:
	get:
		return _tower_node_cards._tower_node_hover_layout_signature
	set(value):
		_tower_node_cards._tower_node_hover_layout_signature = value
var _tower_node_hover_layout_model: Dictionary:
	get:
		return _tower_node_cards._tower_node_hover_layout_model
	set(value):
		_tower_node_cards._tower_node_hover_layout_model = value
var _tower_node_hover_layout_build_count:
	get:
		return _tower_node_cards._tower_node_hover_layout_build_count
	set(value):
		_tower_node_cards._tower_node_hover_layout_build_count = value
var _tower_node_feedback_dynamic_layer_draw_count:
	get:
		return _tower_node_cards._tower_node_feedback_dynamic_layer_draw_count
	set(value):
		_tower_node_cards._tower_node_feedback_dynamic_layer_draw_count = value
var _reward_stats_title: String:
	get:
		return _stats_panel_renderer._reward_stats_title

var _reward_stats_title_build_count: int:
	get:
		return _stats_panel_renderer._reward_stats_title_build_count

var _stats_label_cache: Array[String]:
	get:
		return _stats_panel_renderer._stats_label_cache
var _stats_value_cache: Array[String]:
	get:
		return _stats_panel_renderer._stats_value_cache
var _stats_color_cache: Array[Color]:
	get:
		return _stats_panel_renderer._stats_color_cache
# 드로어가 행 rect를 append하는 출력 버퍼. 기본 인자([])를 그대로 쓰면 GDScript가
# 기본값 배열 인스턴스를 재사용해 프레임마다 무한히 늘어난다 — 소유 버퍼를 넘기고
# 매 프레임 비운다.
var _stats_hover_row_rects: Array:
	get:
		return _stats_panel_renderer._stats_hover_row_rects


# 시스템 카드 모달 전용 렌더러(오버레이 소유 — draw 밖 prewarm_assets에서
# 함께 프리웜).
var _mystic_dice_overlay_renderer: Object = MysticDiceOverlayRenderer.new()
var _perk_fusion_overlay_renderer: Object = PerkFusionOverlayRenderer.new()
var _hwangyeok_unified_button_drawer: Object:
	get:
		return _overlay_buttons._hwangyeok_unified_button_drawer
	set(value):
		_overlay_buttons._hwangyeok_unified_button_drawer = value
var _prewarm_assets_step_index := 0
var _prewarm_assets_complete := false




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
		PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_FLAME:
			if not _prewarm_tower_reward_upgrade_flame_textures():
				return false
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


# The upgrade-success host draws the card itself through a screen-read shader;
# its only static asset is the procedural ember sprite. Build it here so the
# first purchase frame does no image work (GRT-003).
func _prewarm_tower_reward_upgrade_flame_textures() -> bool:
	TowerRewardUpgradeSuccessFxHost.prewarm_assets()
	return true


func get_prewarm_assets_debug_label() -> String:
	if not _unlock_swap_chrome.is_prewarmed():
		return "unlock_swap_chrome"
	return str({
		PREWARM_ASSETS_STEP_TRADITIONAL_ORNAMENT: "traditional_ornament",
		PREWARM_ASSETS_STEP_TRADITIONAL_PAPER: "traditional_paper",
		PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_CHROME: "tower_reward_upgrade_chrome",
		PREWARM_ASSETS_STEP_TOWER_REWARD_CURRENT_STAMP: "tower_reward_current_stamp",
		PREWARM_ASSETS_STEP_TOWER_REWARD_UPGRADE_FLAME: "tower_reward_upgrade_flame",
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
	return _reward_upgrades.get_tower_reward_upgrade_chrome_status()


func _is_tower_reward_upgrade_chrome_ready() -> bool:
	return _reward_upgrades._is_tower_reward_upgrade_chrome_ready()


func _is_tower_reward_current_owned_stamp_ready() -> bool:
	return _reward_upgrades._is_tower_reward_current_owned_stamp_ready()


func _get_tower_reward_current_owned_stamp_source_size() -> Vector2i:
	return _reward_upgrades._get_tower_reward_current_owned_stamp_source_size()


func prewarm_tower_reward_upgrade_success_fx() -> void:
	_reward_upgrades.prewarm_tower_reward_upgrade_success_fx()


func reset_tower_reward_upgrade_success_fx() -> void:
	_reward_upgrades.reset_tower_reward_upgrade_success_fx()


func get_tower_reward_upgrade_success_fx_status() -> Dictionary:
	return _reward_upgrades.get_tower_reward_upgrade_success_fx_status()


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
		# 무공 선택 닫힘 여운: 판이 걷히고 고른 카드가 패들로 날아간다(표시 전용, 흡수 창 동안).
		# 피드백 글과 흡수 별은 그 위에 그린다.
		var close_start: int = _perf_begin(perf_logger)
		_draw_choice_close_beat(canvas, runtime_state, view_size, icon_renderer)
		_perf_end(perf_logger, "hud.perk_overlay.choice_close_beat", close_start)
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
	_start_screen.draw_tower_start_card(
		canvas,
		view_model,
		runtime_state,
		_catalog,
		icon_renderer,
		view_size,
		_snapshot,
		mouse_pos,
		perf_logger,
		sample_start
	)


func build_tower_node_card_text_layout(
	action: Dictionary,
	rect: Rect2,
	visual_state: Dictionary = {}
) -> Dictionary:
	return _tower_node_cards.build_tower_node_card_text_layout(action, rect, visual_state)


func build_tower_node_hover_detail_layout(
	action: Dictionary,
	rect: Rect2
) -> Dictionary:
	return _tower_node_cards.build_tower_node_hover_detail_layout(action, rect)


static func tower_node_compact_hover_owns_description_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	return TowerNodeCards.tower_node_compact_hover_owns_description_lane(compact_card, hover_detail_row_count)


static func tower_node_compact_hover_consumes_badge_lane(
	compact_card: bool,
	hover_detail_row_count: int
) -> bool:
	return TowerNodeCards.tower_node_compact_hover_consumes_badge_lane(compact_card, hover_detail_row_count)


static func tower_node_hover_detail_alpha(
	compact_card: bool,
	hover_blend: float
) -> float:
	return TowerNodeCards.tower_node_hover_detail_alpha(compact_card, hover_blend)


static func tower_node_hover_detail_row_baseline(
	rect: Rect2,
	compact_card: bool,
	compact_scale: float,
	detail_index: int
) -> float:
	return TowerNodeCards.tower_node_hover_detail_row_baseline(rect, compact_card, compact_scale, detail_index)


static func should_draw_tower_node_bonus_badge(
	text_layout: Dictionary,
	visual_state: Dictionary
) -> bool:
	return TowerNodeCards.should_draw_tower_node_bonus_badge(text_layout, visual_state)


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
	_tower_shop_cards.draw_tower_shop_item_cell(
		canvas,
		choice,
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
	return TowerShopCards.build_tower_shop_product_card_layout(action, rect)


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
	return _tower_shop_cards.draw_tower_shop_product_card(
		canvas,
		action,
		rect,
		selected,
		hovered,
		enabled,
		icon_renderer,
		active_item_hud_visuals
	)


func draw_tower_shop_owned_slot(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	hovered: bool,
	icon_renderer: Object = null,
	active_item_hud_visuals: Object = null
) -> Dictionary:
	return _tower_shop_cards.draw_tower_shop_owned_slot(
		canvas,
		choice,
		rect,
		hovered,
		icon_renderer,
		active_item_hud_visuals
	)


func prewarm_tower_shop_cells(
	actions: Array,
	owned_items: Array,
	layout: Dictionary,
	active_item_hud_visuals: Object = null
) -> Dictionary:
	return _tower_shop_cards.prewarm_tower_shop_cells(actions, owned_items, layout, active_item_hud_visuals)


func _prewarm_tower_shop_choice(
	choice: Dictionary,
	active_item_hud_visuals: Object
) -> void:
	_tower_card_icons._prewarm_tower_shop_choice(choice, active_item_hud_visuals)


func _prewarm_shop_lucky_pouch_icon() -> void:
	_tower_card_icons._prewarm_shop_lucky_pouch_icon()


func get_shop_lucky_pouch_icon_status() -> Dictionary:
	return _tower_card_icons.get_shop_lucky_pouch_icon_status()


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
	return _tower_node_cards.draw_tower_node_card(
		canvas,
		action,
		rect,
		selected,
		icon_renderer,
		paper_variant,
		active_item_hud_visuals,
		visual_state
	)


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
	return _tower_node_cards._draw_tower_node_canonical_reward_card(
		canvas,
		action,
		rect,
		selected,
		icon_renderer,
		paper_variant,
		visual_state,
		text_layout
	)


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
	return _tower_node_cards._draw_tower_node_hero_card(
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


func _tower_node_strict_receipt_owns_detail_area(
	action: Dictionary,
	success_progress: float,
	rejection_progress: float
) -> bool:
	return _tower_node_cards._tower_node_strict_receipt_owns_detail_area(
		action,
		success_progress,
		rejection_progress
	)


func build_tower_node_card_visual_plan(visual_state: Dictionary) -> Dictionary:
	return _tower_node_cards.build_tower_node_card_visual_plan(visual_state)


func reset_tower_node_feedback_debug_counters() -> void:
	_tower_node_cards.reset_tower_node_feedback_debug_counters()


func get_tower_node_feedback_debug_counters() -> Dictionary:
	return {
		"hover_layout_build_count": _tower_node_hover_layout_build_count,
		"dynamic_layer_draw_count": _tower_node_feedback_dynamic_layer_draw_count,
		"training_preview_build_count": _stats_panel_renderer.get_training_stat_preview_build_count_for_tests(),
	}


func _draw_tower_node_success_receipt(
	canvas: CanvasItem,
	rect: Rect2,
	message: String,
	progress: float,
	accent: Color
) -> void:
	_tower_node_cards._draw_tower_node_success_receipt(canvas, rect, message, progress, accent)


func _draw_tower_node_card_icon(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	active_item_hud_visuals: Object
) -> void:
	_tower_card_icons._draw_tower_node_card_icon(canvas, choice, rect, icon_renderer, active_item_hud_visuals)


func _draw_tower_supply_symbol(
	canvas: CanvasItem,
	rect: Rect2,
	content_kind: String,
	choice: Dictionary
) -> void:
	_tower_card_icons._draw_tower_supply_symbol(canvas, rect, content_kind, choice)


func _tower_node_card_choice(action: Dictionary) -> Dictionary:
	return _tower_node_cards._tower_node_card_choice(action)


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
	_reward_screen.draw_tower_reward_pick(
		canvas,
		view_model,
		runtime_state,
		catalog,
		icon_renderer,
		view_size,
		snapshot,
		mouse_pos
	)


func get_tower_reward_polish_receipt() -> Dictionary:
	return _reward_screen.get_tower_reward_polish_receipt()


func build_tower_reward_caption(view_model: Dictionary, view_size: Vector2) -> Dictionary:
	return _reward_screen.build_tower_reward_caption(view_model, view_size)


func draw_tower_reward_top_bar_absorptions(
	canvas: CanvasItem,
	view_model: Dictionary,
	icon_renderer: Object
) -> void:
	if canvas == null:
		return
	_reward_screen.draw_tower_reward_top_bar_absorptions(canvas, view_model, icon_renderer)


# 보상 화면 초식 강화 입구(초식구슬 무리에 얹는 빛·비용·표지·툴팁). layer 는 "under"/"over".
func draw_tower_reward_chosik_orb_layer(
	canvas: CanvasItem,
	overlay_model: Dictionary,
	layer: String,
	cluster: Dictionary
) -> void:
	if canvas == null:
		return
	_overlay_text_renderer._prepare_text_caches()
	_chosik_orb_overlay.draw_layer(canvas, overlay_model, layer, cluster)


func prewarm_tower_reward_chosik_orb_overlay() -> void:
	ChosikOrbOverlay.prewarm()


func get_tower_reward_chosik_orb_receipt() -> Dictionary:
	return _chosik_orb_overlay.get_last_receipt()


func build_tower_reward_upgrade_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	return _reward_upgrades.build_tower_reward_upgrade_layout(view_size, modal_model)


func get_tower_reward_upgrade_action_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> String:
	return _reward_upgrades.get_tower_reward_upgrade_action_at(position, view_size, modal_model)


func get_tower_reward_upgrade_card_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	return _reward_upgrades.get_tower_reward_upgrade_card_index_at(position, view_size, modal_model)


func get_last_tower_reward_upgrade_lod_trace() -> String:
	return _reward_upgrades.get_last_tower_reward_upgrade_lod_trace()


func get_last_tower_reward_upgrade_lod_reason() -> String:
	return _reward_upgrades.get_last_tower_reward_upgrade_lod_reason()


func get_last_tower_reward_upgrade_draw_receipt() -> Dictionary:
	return _reward_upgrades.get_last_tower_reward_upgrade_draw_receipt()


func get_last_tower_reward_absorption_draw_receipt() -> Dictionary:
	return _last_tower_reward_absorption_draw_receipt.duplicate(true)


func get_last_tower_reward_status_badge_draw_receipt() -> Dictionary:
	return _last_tower_reward_status_badge_draw_receipt.duplicate(true)


func build_tower_reward_mugong_swap_layout(
	view_size: Vector2,
	modal_model: Dictionary
) -> Dictionary:
	return _reward_swap.build_tower_reward_mugong_swap_layout(view_size, modal_model)


func build_tower_reward_mugong_swap_label_layout(
	candidate_model: Dictionary,
	rect: Rect2
) -> Dictionary:
	return _reward_swap.build_tower_reward_mugong_swap_label_layout(candidate_model, rect)


func get_tower_reward_mugong_swap_option_index_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> int:
	return _reward_swap.get_tower_reward_mugong_swap_option_index_at(position, view_size, modal_model)


func is_tower_reward_mugong_swap_cancel_at(
	position: Vector2,
	view_size: Vector2,
	modal_model: Dictionary
) -> bool:
	return _reward_swap.is_tower_reward_mugong_swap_cancel_at(position, view_size, modal_model)


func build_tower_reward_upgrade_stat_rows(
	previous_text: String,
	current_text: String
) -> Array[Dictionary]:
	return _reward_upgrades.build_tower_reward_upgrade_stat_rows(previous_text, current_text)


func count_tower_reward_upgrade_card_deltas(card_model: Dictionary) -> int:
	return _reward_upgrades.count_tower_reward_upgrade_card_deltas(card_model)


func build_tower_reward_upgrade_card_content_layout(
	card_model: Dictionary,
	card_rect: Rect2
) -> Dictionary:
	return _reward_upgrades.build_tower_reward_upgrade_card_content_layout(card_model, card_rect)


func draw_tower_reward_upgrade_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	return _reward_upgrades.draw_tower_reward_upgrade_modal(canvas, modal_model, icon_renderer, view_size)


func _draw_tower_reward_upgrade_muhon_waiver_feedback(
	canvas: CanvasItem,
	upgrade_success: Dictionary,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_muhon_waiver_feedback(
		canvas,
		upgrade_success,
		layout,
		reduced_lod
	)


func _draw_tower_reward_upgrade_approved_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	layout: Dictionary,
	reduced_lod: bool
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_approved_modal(
		canvas,
		modal_model,
		icon_renderer,
		layout,
		reduced_lod
	)


func _draw_tower_reward_upgrade_dynamic_card_band(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_dynamic_card_band(canvas, rect, reduced_lod)


func _draw_tower_reward_upgrade_card_content_only(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_card_content_only(canvas, card_model, rect, icon_renderer)


func _draw_tower_reward_upgrade_card_identity(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_card_identity(canvas, choice, rect, icon_renderer)


func _draw_tower_reward_upgrade_current_highlight(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_current_highlight(canvas, card_model, rect)


func _paint_tower_reward_current_owned_stamp(
	canvas: CanvasItem,
	card_rect: Rect2,
	border: Rect2
) -> Dictionary:
	return _reward_upgrades._paint_tower_reward_current_owned_stamp(canvas, card_rect, border)


func _record_tower_reward_current_owned_stamp_draw(stamp_receipt: Dictionary) -> void:
	_reward_upgrades._record_tower_reward_current_owned_stamp_draw(stamp_receipt)


func _draw_tower_reward_approved_back_overlay(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool,
	pressed: bool
) -> void:
	_reward_upgrades._draw_tower_reward_approved_back_overlay(canvas, rect, hovered, pressed)


func _draw_tower_reward_approved_checkbox_content(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool,
	pressed: bool
) -> void:
	_reward_upgrades._draw_tower_reward_approved_checkbox_content(
		canvas,
		rect,
		checked,
		label,
		hovered,
		pressed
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
	_reward_upgrades._draw_tower_reward_approved_button_content(
		canvas,
		rect,
		label,
		enabled,
		secondary,
		hovered,
		pressed,
		reduced_lod
	)


func _sync_tower_reward_upgrade_success_fx(
	canvas: CanvasItem,
	modal_model: Dictionary
) -> void:
	_reward_upgrades._sync_tower_reward_upgrade_success_fx(canvas, modal_model)


func _ensure_tower_reward_upgrade_success_fx_host() -> void:
	_reward_upgrades._ensure_tower_reward_upgrade_success_fx_host()


func _draw_tower_reward_upgrade_atmosphere(
	canvas: CanvasItem,
	panel_rect: Rect2,
	reduced_lod: bool
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_atmosphere(canvas, panel_rect, reduced_lod)


func draw_tower_reward_mugong_swap_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> bool:
	return _reward_swap.draw_tower_reward_mugong_swap_modal(canvas, modal_model, icon_renderer, view_size)


func _draw_tower_reward_inline_modal(
	canvas: CanvasItem,
	modal_model: Dictionary,
	icon_renderer: Object,
	view_size: Vector2
) -> void:
	_reward_screen._draw_tower_reward_inline_modal(canvas, modal_model, icon_renderer, view_size)


func _tower_reward_upgrade_stat_segments(text: String) -> Array[String]:
	return _reward_upgrades._tower_reward_upgrade_stat_segments(text)


func _tower_reward_numeric_delta_labels(
	previous_text: String,
	current_text: String
) -> Array[String]:
	return _reward_upgrades._tower_reward_numeric_delta_labels(previous_text, current_text)


func _tower_reward_delta_number(delta: float) -> String:
	return _reward_upgrades._tower_reward_delta_number(delta)


func _pack_tower_reward_upgrade_card_rows(
	card_model: Dictionary,
	max_width: float,
	font_size: int
) -> Array[Dictionary]:
	return _reward_upgrades._pack_tower_reward_upgrade_card_rows(card_model, max_width, font_size)


func _tower_reward_upgrade_rows_fit_width(
	rows: Array[Dictionary],
	max_width: float,
	font_size: int
) -> bool:
	return _reward_upgrades._tower_reward_upgrade_rows_fit_width(rows, max_width, font_size)


func _draw_tower_reward_upgrade_card(
	canvas: CanvasItem,
	card_model: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	paper_variant: int
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_card(canvas, card_model, rect, icon_renderer, paper_variant)


func _draw_tower_reward_upgrade_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	reduced_lod: bool = false
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_arrow(canvas, rect, reduced_lod)


func _draw_tower_reward_upgrade_checkbox(
	canvas: CanvasItem,
	rect: Rect2,
	checked: bool,
	label: String,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	_reward_upgrades._draw_tower_reward_upgrade_checkbox(canvas, rect, checked, label, hovered, pressed)


func _draw_tower_reward_modal_back_arrow(
	canvas: CanvasItem,
	rect: Rect2,
	hovered: bool = false,
	pressed: bool = false
) -> void:
	_overlay_buttons._draw_tower_reward_modal_back_arrow(canvas, rect, hovered, pressed)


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
	_overlay_buttons._draw_tower_reward_modal_button(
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
	return _overlay_buttons.draw_hwangyeok_unified_button(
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


func _get_live_button_text_fit(
	text: String,
	font_size: int,
	min_font_size: int,
	max_width: float
) -> Dictionary:
	return _overlay_buttons._get_live_button_text_fit(text, font_size, min_font_size, max_width)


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
	return _overlay_buttons._fit_live_button_text_pair(
		label,
		secondary,
		label_font_size,
		label_min_font_size,
		secondary_font_size,
		secondary_min_font_size,
		max_width,
		max_height
	)


func _live_button_fit_line_height(fit: Dictionary) -> float:
	return _overlay_buttons._live_button_fit_line_height(fit)


func _live_button_text_draw_bounds(fit: Dictionary, center: Vector2) -> Rect2:
	return _overlay_buttons._live_button_text_draw_bounds(fit, center)


func _draw_tower_reward_mugong_swap_option(
	canvas: CanvasItem,
	candidate_model: Dictionary,
	rect: Rect2,
	selected: bool,
	icon_renderer: Object
) -> void:
	_reward_swap._draw_tower_reward_mugong_swap_option(canvas, candidate_model, rect, selected, icon_renderer)


func _build_perk_status_tooltip_layout(
	skill: Dictionary, anchor_rect: Rect2, view_size: Vector2,
	runtime_state: Object = null, action_hint: String = ""
) -> Dictionary:
	return _status_panel._build_perk_status_tooltip_layout(skill, anchor_rect, view_size, runtime_state, action_hint)


func _draw_hovered_tower_chosik_tooltip(
	canvas: CanvasItem,
	view_model: Dictionary,
	view_size: Vector2,
	mouse_pos: Vector2
) -> void:
	_card_tooltip_dispatch._draw_hovered_tower_chosik_tooltip(canvas, view_model, view_size, mouse_pos)


func build_tower_reward_balance_rows(
	view_size: Vector2,
	title_pos: Vector2,
	title_scale: float,
	text: String
) -> Array[Dictionary]:
	return _reward_screen.build_tower_reward_balance_rows(view_size, title_pos, title_scale, text)


func _draw_tower_reward_balance_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	_reward_screen._draw_tower_reward_balance_row(canvas, row, alpha)


func build_tower_reward_acquisition_rows(
	view_size: Vector2,
	balance_rows: Array[Dictionary],
	text: String
) -> Array[Dictionary]:
	return _reward_screen.build_tower_reward_acquisition_rows(view_size, balance_rows, text)


func _draw_tower_reward_acquisition_row(
	canvas: CanvasItem,
	row: Dictionary,
	alpha: float
) -> void:
	_reward_screen._draw_tower_reward_acquisition_row(canvas, row, alpha)


func _tower_reward_absorption_by_slot(view_model: Dictionary) -> Dictionary:
	return _reward_screen._tower_reward_absorption_by_slot(view_model)


func _fit_tower_reward_title_position(
	title_pos: Vector2,
	title_source: String,
	title_scale: float,
	card_rects: Array,
	selected_index: int
) -> Vector2:
	return _title_presentation._fit_tower_reward_title_position(
		title_pos,
		title_source,
		title_scale,
		card_rects,
		selected_index
	)


func build_tower_acquisition_absorbing_rect(
	source_rect: Rect2,
	effect: Dictionary
) -> Rect2:
	return _selection_effects.build_tower_acquisition_absorbing_rect(source_rect, effect)


func draw_tower_acquisition_absorption(
	canvas: CanvasItem,
	source_rect: Rect2,
	effect: Dictionary
) -> void:
	_selection_effects.draw_tower_acquisition_absorption(canvas, source_rect, effect)


func _build_tower_reward_absorbing_rect(source_rect: Rect2, effect: Dictionary) -> Rect2:
	return _selection_effects._build_tower_reward_absorbing_rect(source_rect, effect)


func _tower_reward_absorption_position(source_rect: Rect2, effect: Dictionary, progress: float) -> Vector2:
	return _selection_effects._tower_reward_absorption_position(source_rect, effect, progress)


func _draw_tower_reward_absorption(canvas: CanvasItem, source_rect: Rect2, effect: Dictionary) -> void:
	_selection_effects._draw_tower_reward_absorption(canvas, source_rect, effect)


func _runtime_state_has_visible_effects(runtime_state: Object) -> bool:
	return _selection_effects._runtime_state_has_visible_effects(runtime_state)


func _draw_title(
	canvas: CanvasItem,
	center: Vector2,
	animation_time: float,
	layout_scale: float = 1.0,
	title_source: String = TITLE_TEXT
) -> void:
	_title_presentation._draw_title(canvas, center, animation_time, layout_scale, title_source)


func _draw_training_signage(canvas: CanvasItem, view_size: Vector2, alpha: float) -> void:
	_title_presentation._draw_training_signage(canvas, view_size, alpha)


func _draw_vertical_plaque(canvas: CanvasItem, rect: Rect2, text: String, alpha: float) -> void:
	_title_presentation._draw_vertical_plaque(canvas, rect, text, alpha)


func _get_title_text_size(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> Vector2:
	return _title_presentation._get_title_text_size(font, font_size, title_source)


func _get_title_text_line(
	font: Font,
	font_size: int = TITLE_FONT_SIZE,
	title_source: String = TITLE_TEXT
) -> TextLine:
	return _title_presentation._get_title_text_line(font, font_size, title_source)


func _draw_cards(canvas: CanvasItem, runtime_state: Object, choices: Array, selected_index: int, view_size: Vector2, animation_time: float, icon_renderer: Object) -> void:
	_choice_cards._draw_cards(
		canvas,
		runtime_state,
		choices,
		selected_index,
		view_size,
		animation_time,
		icon_renderer
	)


func _sync_choice_visual_selection(choices: Array, selected_index: int) -> void:
	_choice_cards._sync_choice_visual_selection(choices, selected_index)


func _choice_visual_blend(index: int) -> float:
	return _choice_cards._choice_visual_blend(index)


# 메달리온(원형 아이콘 판)의 최종 지오메트리 정본. 그리기와 봉인 스모크가 같은
# 함수를 통과해야 "코드상 여백이 있는데 화면은 붙어 있다"가 재발하지 않는다.
static func get_card_medallion_geometry(rect: Rect2) -> Dictionary:
	return ChoiceCards.get_card_medallion_geometry(rect)


func _draw_card(canvas: CanvasItem, choice: Dictionary, rect: Rect2, selected: bool, animation_time: float, icon_renderer: Object, selection_blend: float = 0.0, paper_variant: int = 0) -> void:
	_choice_cards._draw_card(
		canvas,
		choice,
		rect,
		selected,
		animation_time,
		icon_renderer,
		selection_blend,
		paper_variant
	)


func _draw_unlock_showcase(canvas: CanvasItem, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	_unlock_presentation._draw_unlock_showcase(canvas, snapshot, view_size, icon_renderer)


func _draw_unlock_showcase_backplate(canvas: CanvasItem, panel_rect: Rect2, color: Color, alpha: float, pulse: float) -> void:
	_unlock_presentation._draw_unlock_showcase_backplate(canvas, panel_rect, color, alpha, pulse)




# 조회 전용 게터 3종(draw 핫패스): 로드는 prewarm_assets()가 소유한다.
# 프리웜되지 않은 cold 렌더러(플라자/결과화면 등 별도 인스턴스)에서는
# null을 돌려 절차 폴백이 그려진다 — 첫 표시 프레임 디스크 로드 금지.
func _get_unlock_showcase_panel_texture() -> Texture2D:
	return _unlock_presentation._get_unlock_showcase_panel_texture()


func _get_mythic_reveal_lightburst_texture() -> Texture2D:
	return _unlock_presentation._get_mythic_reveal_lightburst_texture()


func _get_mythic_reveal_smoke_texture() -> Texture2D:
	return _unlock_presentation._get_mythic_reveal_smoke_texture()


func _draw_mythic_reveal_backdrop(
	canvas: CanvasItem,
	_runtime_state: Object,
	choices: Array,
	view_size: Vector2,
	animation_time: float
) -> void:
	_unlock_presentation._draw_mythic_reveal_backdrop(
		canvas,
		_runtime_state,
		choices,
		view_size,
		animation_time
	)


func _choices_include_mythic(choices: Array) -> bool:
	return _unlock_presentation._choices_include_mythic(choices)



func _normalize_keycap_message(text: String) -> String:
	return _unlock_presentation._normalize_keycap_message(text)


func _normalize_joined_keycap_token(token: String) -> String:
	return _unlock_presentation._normalize_joined_keycap_token(token)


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
	return _unlock_presentation.draw_standalone_unlock_swap_dialog(
		canvas,
		runtime_state,
		snapshot,
		view_size,
		icon_renderer
	)


func build_unlock_swap_option_content_layout(rect: Rect2) -> Dictionary:
	return _unlock_presentation.build_unlock_swap_option_content_layout(rect)


func get_unlock_swap_chrome_receipt() -> Dictionary:
	return _unlock_presentation.get_unlock_swap_chrome_receipt()


func _draw_unlock_swap_dialog(canvas: CanvasItem, runtime_state: Object, snapshot: Dictionary, view_size: Vector2, icon_renderer: Object) -> void:
	_unlock_presentation._draw_unlock_swap_dialog(canvas, runtime_state, snapshot, view_size, icon_renderer)

func _draw_character_edge(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	_choice_cards._draw_character_edge(canvas, rect, restriction, alpha, pulse)


func _draw_character_outer_glow(canvas: CanvasItem, rect: Rect2, restriction: String, alpha: float, pulse: float) -> void:
	_choice_cards._draw_character_outer_glow(canvas, rect, restriction, alpha, pulse)


func _get_back_glow_stylebox() -> StyleBoxFlat:
	return _choice_cards._get_back_glow_stylebox()


func _character_edge_theme(restriction: String, alpha: float = 1.0, pulse: float = 0.5) -> Dictionary:
	return _choice_cards._character_edge_theme(restriction, alpha, pulse)


func _draw_character_edge_corners(canvas: CanvasItem, rect: Rect2, accent: Color, highlight: Color, corner_len: float) -> void:
	_choice_cards._draw_character_edge_corners(canvas, rect, accent, highlight, corner_len)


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
	_choice_cards._draw_smasher_edge_marks(canvas, rect, main, accent, highlight, alpha, _pulse, fast_pulse)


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
	_choice_cards._draw_viper_edge_marks(canvas, rect, main, accent, highlight, alpha, _pulse, _fast_pulse)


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
	_choice_cards._draw_optimus_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, _fast_pulse)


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
	_choice_cards._draw_soldier_edge_marks(canvas, rect, main, accent, highlight, alpha, pulse, fast_pulse)


# Soft golden surround halo for mythic perks. MUST be drawn BEHIND the card/cell
# (before its opaque bg) -- drawn on top it would veil the whole interior in an amber
# haze. Fills rounded styleboxes larger than `rect`; the bg then masks the inner portion
# so only the outer bloom ring shows and the interior stays clean.
func _draw_mythic_ornament_glow(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	_choice_cards._draw_mythic_ornament_glow(canvas, rect, alpha, intensity)


# Golden FRAME ornament for mythic perks: ornate double frame, corner filigree with gem
# studs, orbiting sparkles, and a crown gem (large surfaces only). Every draw sits ON the
# rect edge or OUTSIDE it, so the card/cell interior is never tinted. Draw this AFTER the
# card bg/icon/text; pair it with _draw_mythic_ornament_glow behind.
func _draw_mythic_ornament_frame(canvas: CanvasItem, rect: Rect2, alpha: float, intensity: float = 0.6) -> void:
	_choice_cards._draw_mythic_ornament_frame(canvas, rect, alpha, intensity)


# Classic 8-point gold twinkle: soft halo, crossed rays, bright core. Convex-only
# draws (circles + lines) so there is no concave-polygon triangulation risk.
func _draw_gold_sparkle(canvas: CanvasItem, center: Vector2, size: float, alpha: float) -> void:
	_choice_cards._draw_gold_sparkle(canvas, center, size, alpha)


# Walk the perimeter of `r` by `dist` pixels (clockwise from the top-left corner).
func _perimeter_point(r: Rect2, dist: float) -> Vector2:
	return _choice_cards._perimeter_point(r, dist)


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
	_card_descriptions._draw_per_card_descriptions(
		canvas,
		runtime_state,
		choices,
		selected_index,
		layout,
		animation_time,
		hovered_index
	)


# 마우스가 올라간 카드 인덱스(시작/보상 카드 공용). 흡수 중·소비된 카드는 -1.
func _hovered_card_index(view_model: Dictionary, mouse_pos: Vector2) -> int:
	return _card_descriptions._hovered_card_index(view_model, mouse_pos)


static func _card_desc_hover_swaps(cached: Dictionary) -> bool:
	return CardDescriptions._card_desc_hover_swaps(cached)


func _draw_card_description_block(canvas: CanvasItem, choice: Dictionary, cached: Dictionary, rect: Rect2, selected: bool, alpha: float, hovered: bool = false) -> void:
	_card_descriptions._draw_card_description_block(canvas, choice, cached, rect, selected, alpha, hovered)


func _draw_card_description_segments(
	canvas: CanvasItem,
	segments: Array,
	baseline: Vector2,
	font_size: int,
	body_color: Color,
	emphasis_color: Color
) -> void:
	_card_descriptions._draw_card_description_segments(
		canvas,
		segments,
		baseline,
		font_size,
		body_color,
		emphasis_color
	)
#    because their `description` just restates the card name ("빙혼비격 초식 비급").
#  - body = the friendly `detail` sentence. Falls back to `description` when `detail`
#    is absent or collapses to the same text (the non-Korean locale summary case).
func _ensure_card_desc_cache(
	choices: Array,
	card_width: float,
	runtime_state: Object = null,
	description_height: float = -1.0
) -> void:
	_card_descriptions._ensure_card_desc_cache(choices, card_width, runtime_state, description_height)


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
	return _card_descriptions._build_card_hover_variant(
		choice,
		runtime_state,
		is_scaling_mugong,
		offered_description,
		rest_body_text,
		preferred_font_size,
		minimum_font_size,
		inner_width,
		description_height
	)


func _fit_card_hover_text(
	rows: Array,
	fine_print: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float
) -> Dictionary:
	return _card_descriptions._fit_card_hover_text(
		rows,
		fine_print,
		preferred_font_size,
		minimum_font_size,
		inner_width,
		description_height
	)


func _fit_card_description_text(
	accent_text: String,
	body_text: String,
	preferred_font_size: int,
	minimum_font_size: int,
	inner_width: float,
	description_height: float,
	legacy_body_line_limit: int
) -> Dictionary:
	return _card_descriptions._fit_card_description_text(
		accent_text,
		body_text,
		preferred_font_size,
		minimum_font_size,
		inner_width,
		description_height,
		legacy_body_line_limit
	)


func _description_text_height(font_size: int, accent_wrap: Dictionary, body_wrap: Dictionary) -> float:
	return _card_descriptions._description_text_height(font_size, accent_wrap, body_wrap)


func _perk_polish_cache_signature(runtime_state: Object) -> int:
	return _card_descriptions._perk_polish_cache_signature(runtime_state)


# Width-aware word wrap (the plain _wrap_text is char-count based and would overflow
# the narrow per-card columns). Measures with the cached font metrics.
func _wrap_text_px(text: String, font_size: int, max_px: float, max_lines: int) -> Array:
	return _overlay_text_renderer._wrap_text_px(text, font_size, max_px, max_lines)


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
	return _overlay_text_renderer._wrap_text_px_with_budget(text, font_size, max_px, max_lines, font_override)


func _empty_wrap_result() -> Dictionary:
	return _overlay_text_renderer._empty_wrap_result()


func _wrap_text_px_all(font: Font, text: String, font_size: int, max_px: float) -> Array:
	return _overlay_text_renderer._wrap_text_px_all(font, text, font_size, max_px)


func _wrap_text_px_paragraph(font: Font, text: String, font_size: int, max_px: float) -> Array:
	return _overlay_text_renderer._wrap_text_px_paragraph(font, text, font_size, max_px)


# 줄 예산을 넘겨 버려진 텍스트가 있으면 마지막 줄에 잘림 표시를 붙인다.
# 표시가 없으면 "좌우로 움직이는 속도가" 처럼 서술어 앞에서 끊긴 조각이
# 완결된 문장처럼 읽히고, 5장 압축 카드에서는 문장 하나가 통째로 사라진 것도
# 화면상 구분되지 않는다(러너는 줄 수만 세므로 씰도 이를 통과시킨다).
func _append_clip_ellipsis(font: Font, line: String, font_size: int, max_px: float) -> String:
	return _overlay_text_renderer._append_clip_ellipsis(font, line, font_size, max_px)


func build_tower_reward_status_interaction_model(
	runtime_state: Object,
	catalog: Object,
	snapshot: Dictionary,
	panel_rect: Rect2,
	reward_hover_preview: Dictionary = {},
	owner_raw_projection: bool = false
) -> Dictionary:
	return _status_panel.build_tower_reward_status_interaction_model(
		runtime_state,
		catalog,
		snapshot,
		panel_rect,
		reward_hover_preview,
		owner_raw_projection
	)


func get_tower_reward_status_cell_at(
	interaction_model: Dictionary,
	position: Vector2,
	require_upgrade_inspectable: bool = true
) -> Dictionary:
	return _status_panel.get_tower_reward_status_cell_at(interaction_model, position, require_upgrade_inspectable)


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
	_status_panel._draw_status_panel(
		canvas,
		runtime_state,
		snapshot,
		catalog,
		rect,
		icon_renderer,
		view_size,
		mouse_pos_override,
		reward_session_id,
		reward_hover_preview,
		interaction_model,
		title_text,
		upgrade_cta_text,
		max_rank_text,
		absorption_target_keys,
		owner_raw_projection,
		_last_tower_reward_absorption_draw_receipt
	)


static func get_tower_reward_status_action_hint(
	status_cell: Dictionary,
	upgrade_cta_text: String,
	max_rank_text: String
) -> String:
	return StatusPanel.get_tower_reward_status_action_hint(status_cell, upgrade_cta_text, max_rank_text)


static func resolve_tower_reward_slot_highlight_keys(
	previous_keys: Array,
	current_keys: Array
) -> Array:
	return StatusPanel.resolve_tower_reward_slot_highlight_keys(previous_keys, current_keys)


func _resolve_tower_reward_hover_preview(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2,
	snapshot: Dictionary
) -> Dictionary:
	return _status_panel._resolve_tower_reward_hover_preview(choices, card_rects, mouse_pos, snapshot)


func _resolve_tower_reward_hover_landing_level(
	hovered_choice: Dictionary,
	snapshot: Dictionary
) -> int:
	return _status_panel._resolve_tower_reward_hover_landing_level(hovered_choice, snapshot)


static func _tower_reward_hover_slot_cost_increase(choice: Dictionary) -> int:
	return StatusPanel._tower_reward_hover_slot_cost_increase(choice)


static func hovered_tower_reward_preview_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	return StatusPanel.hovered_tower_reward_preview_choice(choices, card_rects, mouse_pos)


static func build_tower_reward_hover_preview(
	hovered_choice: Dictionary,
	perk_slot_status: Dictionary,
	landing_level: int = -1
) -> Dictionary:
	return StatusPanel.build_tower_reward_hover_preview(hovered_choice, perk_slot_status, landing_level)


static func build_tower_reward_hover_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary
) -> Array:
	return StatusPanel.build_tower_reward_hover_slot_grid(acquired, slot_limit, hover_preview)


func get_tower_reward_hover_preview_build_count_for_tests() -> int:
	return _status_panel.get_tower_reward_hover_preview_build_count_for_tests()


func get_tower_reward_hover_grid_build_count_for_tests() -> int:
	return _status_panel.get_tower_reward_hover_grid_build_count_for_tests()


func get_tower_reward_hover_landing_projection_count_for_tests() -> int:
	return _status_panel.get_tower_reward_hover_landing_projection_count_for_tests()


func get_tower_reward_landing_draw_count_for_tests() -> int:
	return _status_panel.get_tower_reward_landing_draw_count_for_tests()


func get_tower_reward_material_draw_count_for_tests() -> int:
	return _status_panel.get_tower_reward_material_draw_count_for_tests()


func _draw_tower_reward_landing_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	_status_panel._draw_tower_reward_landing_preview(canvas, slot_rect, fade)


func _draw_tower_reward_material_preview(
	canvas: Object,
	slot_rect: Rect2,
	fade: float
) -> void:
	_status_panel._draw_tower_reward_material_preview(canvas, slot_rect, fade)


func _collect_perk_slot_keys(acquired: Array) -> Array[String]:
	return _status_panel._collect_perk_slot_keys(acquired)


func _get_perk_slot_key(skill: Dictionary) -> String:
	return _status_panel._get_perk_slot_key(skill)


# 수련장 능력치 패널은 캐릭터 정보창의 10행 정본을 이벤트 시점에만 복제한다.
# 모달 열기와 성공한 수련 직후에 이 함수를 호출하고, draw는 아래의 표시 캐시만
# 읽는다(GRT-017/GRT-028). 따라서 같은 프레임에 값이 갱신되면서도 대기 프레임에는
# 레지스트리 조회나 행 조립이 없다.
func prepare_tower_training_stats_panel(owner: Object, registry: Object) -> Dictionary:
	return _stats_panel_renderer.prepare_tower_training_stats_panel(owner, registry)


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
	return _stats_panel_renderer.draw_tower_training_stats_panel(
		canvas,
		rect,
		mouse_pos,
		view_size,
		icon_renderer,
		tooltip_overlay,
		training_c01_chrome,
		training_content_rect,
		highlighted_stat_key,
		highlight_blend,
		_get_font()
	)


func get_tower_training_stats_snapshot_for_tests() -> Dictionary:
	return _stats_panel_renderer.get_tower_training_stats_snapshot_for_tests()


static func tower_training_stat_row_index(stat_key: String) -> int:
	return StatsPanelRenderer.tower_training_stat_row_index(stat_key)


static func tower_training_stats_visible_capacity(rect: Rect2) -> int:
	return StatsPanelRenderer.tower_training_stats_visible_capacity(rect)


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
	_stats_panel_renderer._draw_stats_band(
		canvas,
		runtime_state,
		snapshot,
		rect,
		view_size,
		icon_renderer,
		mouse_pos_override,
		preview_choices,
		preview_card_rects,
		_get_font(),
		_get_draw_msec(),
		reward_personal_title
	)


func _resolve_training_stat_preview(
	runtime_state: Object,
	snapshot: Dictionary,
	owner: Object,
	registry: Object,
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	return _stats_panel_renderer._resolve_training_stat_preview(
		runtime_state,
		snapshot,
		owner,
		registry,
		choices,
		card_rects,
		mouse_pos
	)


static func hovered_training_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	return StatsPanelRenderer.hovered_training_choice(choices, card_rects, mouse_pos)


# The projected segment fades in and out on a raised cosine instead of hard
# toggling. The curve is stretched past both rails and clamped so the segment
# still rests at full and at zero for a short beat, which reads as "appears and
# disappears" without the strobe of a square wave.
static func training_stat_preview_alpha_at(draw_msec: int) -> float:
	return StatsPanelRenderer.training_stat_preview_alpha_at(draw_msec)


static func is_training_stat_preview_visible_at(draw_msec: int) -> bool:
	return StatsPanelRenderer.is_training_stat_preview_visible_at(draw_msec)


func set_training_stat_preview_draw_msec_for_tests(draw_msec: int) -> void:
	_presentation_clock.set_training_stat_preview_draw_msec_for_tests(draw_msec)


func get_training_stat_preview_build_count_for_tests() -> int:
	return _stats_panel_renderer.get_training_stat_preview_build_count_for_tests()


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
	_stats_panel_renderer._draw_stats_row_tooltip(canvas, registry, font, mouse_pos, view_size, icon_renderer)


# 표시 캐시(아이콘/게이지/툴팁 정적 배열)는 캐릭터 정보창과 공유되므로 매 프레임
# 다시 실어 준다 -- 조립만 시그니처 기반으로 건너뛴다.
func _refresh_reward_stats_title(owner: Object, registry: Object) -> void:
	_stats_panel_renderer._refresh_reward_stats_title(owner, registry)


func _refresh_stats_rows(owner: Object, registry: Object, snapshot: Dictionary, include_breakdown: bool = false) -> void:
	_stats_panel_renderer._refresh_stats_rows(owner, registry, snapshot, include_breakdown, _get_draw_msec())


# 성급 금박 명패 문구의 정본.
# - 일반 슬롯 셀(다중 점유)은 셀 개수가 곧 수량이라 명패 없음. 명시적 분류
#   태그가 있는 카운트형 무공은 가짜 성급을 막기 위해 태그를 유지한다.
# - 합일처럼 전용 등급 문구를 가진 계열은 프레젠터가 내려 준 `_level_text`를
#   그대로 쓴다. 여기서 "합일"을 다시 타이핑하면 다국어가 갈라진다.
# - 절세무공은 단일 습득형이어도 정본 등급 태그를 유지한다. 그 밖의 단일
#   습득형은 명패를 생략하고, 성장형은 1성 ~ 극성을 표시한다.
func get_status_badge_text(skill: Dictionary) -> String:
	return _status_panel.get_status_badge_text(skill)


# 성급 금박 명패의 지오메트리 정본 -- 그리기와 봉인 스모크가 같은 함수를 통과한다.
# 명패 높이는 폰트 메트릭(ascent + descent)에서 파생되고, 글자 중심은 잉크 기준으로
# 보정해 넘긴다. `_draw_text_centered`가 baseline = center.y + h * 0.35라는 근사를
# 쓰기 때문에, 박스 중심을 그대로 넘기면 폰트가 커질수록 글자가 아래로 밀린다.
func get_status_badge_geometry(slot_rect: Rect2, badge_text: String) -> Dictionary:
	return _status_panel.get_status_badge_geometry(slot_rect, badge_text)


# 번역 후 실측한 폭/줄높이와, `_draw_text_centered`의 baseline 근사가 만드는
# "잉크 중심 - 박스 중심" 어긋남을 함께 돌려준다.
func _get_boxed_text_metrics(text: String, font_size: int) -> Dictionary:
	return _status_panel._get_boxed_text_metrics(text, font_size)


func _get_status_slot_rect(panel_rect: Rect2, index: int, display_slots: int) -> Rect2:
	return _status_panel._get_status_slot_rect(panel_rect, index, display_slots)


func _get_status_counter_rect(panel_rect: Rect2) -> Rect2:
	return _status_panel._get_status_counter_rect(panel_rect)


func _perk_stats_for_level(skill: Dictionary, runtime_state: Object = null) -> String:
	return _choice_labels._perk_stats_for_level(skill, runtime_state)


# Comma-split the numeric stat string into right-panel lines. Returns [] (single
# panel) when the stats are empty or identical to the friendly detail -- the
# non-Korean locale collapse where localize_perk_data rewrites both to one summary.
func _perk_stat_lines(stats: String, detail: String) -> Array:
	return _choice_labels._perk_stat_lines(stats, detail)


# 슬롯 그리드 조립(코덱스 v1 P1): 슬롯 비소모 퍽(_slot_free_cell)은 빈칸
# 산정에서 제외하고 그리드 뒤에 별도 표시한다 — 프레젠터 공용 조립기 재사용
# (acquired.size() 기준 빈칸 계산은 5/7+비소모 1에서 빈칸 1로 어긋난다).
func _build_status_slot_grid(
	acquired: Array,
	slot_limit: int,
	hover_preview: Dictionary = {}
) -> Array:
	return _status_panel._build_status_slot_grid(acquired, slot_limit, hover_preview)


# 우측 능력치 패널 엔트리(코덱스 v1 P2): 일반 퍽은 descriptions[level]
# (overflow 연동) 콤마 분해, 융합/주사위 projection 엔트리는 descriptions
# 사전 없이 단수 description(태그 스탯 라인)으로 오므로 공용 파서
# build_perk_stat_entries로 라우팅해 색·취소선 메타데이터를 보존한다.
func _perk_status_tooltip_stat_entries(skill: Dictionary, runtime_state: Object = null) -> Array:
	return _choice_labels._perk_status_tooltip_stat_entries(skill, runtime_state)


var _last_perk_tooltip_copy_rows: Dictionary:
	get:
		return _status_panel._last_perk_tooltip_copy_rows
	set(value):
		_status_panel._last_perk_tooltip_copy_rows = value


func _perk_tooltip_body_rows(body: String, fine_print: String, width: float, line_limit: int) -> Dictionary:
	return _choice_labels._perk_tooltip_body_rows(body, fine_print, width, line_limit)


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
	_status_panel._draw_perk_status_tooltip(
		canvas,
		skill,
		anchor_rect,
		view_size,
		runtime_state,
		icon_renderer_override,
		action_hint,
		tooltip_layout
	)


func _draw_status_fusion_text(
	canvas: CanvasItem,
	_font: Font,
	text: String,
	baseline_x: float,
	baseline_y: float,
	size: int,
	color: Color
) -> void:
	_status_panel._draw_status_fusion_text(canvas, _font, text, baseline_x, baseline_y, size, color)


func _wrap_status_fusion_text(
	_font: Font,
	text: String,
	size: int,
	max_width: float,
	max_lines: int
) -> Array:
	return _status_panel._wrap_status_fusion_text(_font, text, size, max_width, max_lines)


func _status_fusion_subtitle_color(color: Color) -> Color:
	return _status_panel._status_fusion_subtitle_color(color)


func _draw_status_fusion_icon(
	canvas: CanvasItem,
	icon_id: String,
	rect: Rect2,
	icon_renderer_override: Object
) -> bool:
	return _status_panel._draw_status_fusion_icon(canvas, icon_id, rect, icon_renderer_override)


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
	_selection_effects._draw_particles(canvas, snapshot)


func _draw_choice_flight_effect(canvas: CanvasItem, effect: Dictionary, icon_renderer: Object) -> void:
	_selection_effects._draw_choice_flight_effect(canvas, effect, icon_renderer)


func _draw_choice_flight_source_card_fade(canvas: CanvasItem, source_rect: Rect2, color: Color, progress: float) -> void:
	_selection_effects._draw_choice_flight_source_card_fade(canvas, source_rect, color, progress)


func _draw_choice_flight_source_burst(canvas: CanvasItem, source: Vector2, color: Color, progress: float, pulse: float) -> void:
	_selection_effects._draw_choice_flight_source_burst(canvas, source, color, progress, pulse)


func _draw_choice_flight_particles(canvas: CanvasItem, source: Vector2, target: Vector2, effect: Dictionary, base_color: Color, age: float) -> void:
	_selection_effects._draw_choice_flight_particles(canvas, source, target, effect, base_color, age)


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
	_selection_effects._draw_choice_flight_core(
		canvas,
		source,
		target,
		effect,
		icon_renderer,
		color,
		age,
		duration,
		pulse
	)


func _draw_choice_flight_arrival(canvas: CanvasItem, target: Vector2, color: Color, progress: float, pulse: float) -> void:
	_selection_effects._draw_choice_flight_arrival(canvas, target, color, progress, pulse)


func _choice_flight_bezier(source: Vector2, target: Vector2, t: float, arc: float, side_offset: float) -> Vector2:
	return _selection_effects._choice_flight_bezier(source, target, t, arc, side_offset)


# Starpoint absorption visual. Reads `starpoint_absorption_effect` straight off
# the runtime state's snapshot (rather than recomputing here) because the state
# is responsible for translating playfield -> screen each frame so the target
# tracks the moving paddle. Effect phases:
#   [0.00, 0.85]  star spirals from above-the-head source down into the player
#                 body with a sparkle trail and ease-in acceleration
#   [0.85, 1.00]  arrival burst ring + central flash, alpha fading out
func _draw_starpoint_absorption_effect(canvas: CanvasItem, runtime_state: Object) -> void:
	_selection_effects._draw_starpoint_absorption_effect(canvas, runtime_state)


# 무공 선택 닫힘 여운(화면 전환 연출 조사 2026-09-23 §5-1). 판과 좌우 명패는 열림과 같은 부품을
# 걷히는 알파로 다시 그리고(확정 프레임의 알파 1.0 에서 이어진다), 고른 카드 한 장은 같은 카드
# 렌더러로 패들까지 날린다. 여운이 실린 흡수가 없으면 아무것도 그리지 않는다.
func _draw_choice_close_beat(canvas: CanvasItem, runtime_state: Object, view_size: Vector2, icon_renderer: Object) -> void:
	var effect: Dictionary = RuntimePerkChoiceCloseBeat.get_effect(runtime_state)
	if effect.is_empty():
		return
	var backdrop_alpha: float = RuntimePerkChoiceCloseBeat.backdrop_alpha(float(effect.get("age", 0.0)))
	if backdrop_alpha > 0.001:
		RuntimePerkTraditionalChrome.draw_backdrop(canvas, view_size, backdrop_alpha, _traditional_ornament_atlas_texture)
		_draw_training_signage(canvas, view_size, backdrop_alpha)
	RuntimePerkChoiceCloseBeat.draw_card_flight(canvas, view_size, effect, _choice_cards, icon_renderer)


func _draw_starpoint_absorption_trail(
	canvas: CanvasItem,
	source: Vector2,
	target: Vector2,
	particles: Array,
	age: float,
	flight_progress: float,
	screen_scale: float
) -> void:
	_selection_effects._draw_starpoint_absorption_trail(
		canvas,
		source,
		target,
		particles,
		age,
		flight_progress,
		screen_scale
	)


func _recent_start(values: Array, render_limit: int) -> int:
	return _selection_effects._recent_start(values, render_limit)


func _ease_out_cubic(t: float) -> float:
	return _selection_effects._ease_out_cubic(t)


func _ease_in_out_cubic(t: float) -> float:
	return _selection_effects._ease_in_out_cubic(t)


func _draw_icon(canvas: CanvasItem, icon_renderer: Object, skill: Dictionary, rect: Rect2, alpha: float) -> void:
	_choice_cards._draw_icon(canvas, icon_renderer, skill, rect, alpha)


func _draw_perk_symbol(canvas: CanvasItem, rect: Rect2, color: Color, tree: String, skill_id: String, alpha: float) -> void:
	_choice_cards._draw_perk_symbol(canvas, rect, color, tree, skill_id, alpha)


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
	return _status_panel._build_acquired_perks_for_snapshot(
		levels,
		catalog,
		runtime_state,
		snapshot,
		owner_raw_projection
	)


# 레거시 3인자 진입점: snapshot 없는 호출을 정본 4인자 fold로 위임한다
# (별도 자체 빌더를 유지하면 projection 미인지 dead 경로가 재발한다).
func _build_acquired_perks(levels: Dictionary, catalog: Object, runtime_state: Object = null) -> Array:
	return _status_panel._build_acquired_perks(levels, catalog, runtime_state)


func _level_text(choice: Dictionary) -> String:
	return _choice_labels._level_text(choice)


func _long_level_text(choice: Dictionary) -> String:
	return _choice_labels._long_level_text(choice)


func _is_scaling_perk_choice(choice: Dictionary) -> bool:
	return _choice_labels._is_scaling_perk_choice(choice)


func _shows_character_unlock_badge(choice: Dictionary) -> bool:
	return _choice_labels._shows_character_unlock_badge(choice)


func _level_color(choice: Dictionary, unique: bool, alpha: float) -> Color:
	return _choice_labels._level_color(choice, unique, alpha)


func _wrap_text(text: String, max_chars: int, max_lines: int) -> Array:
	return _overlay_text_renderer._wrap_text(text, max_chars, max_lines)


static func get_full_slot_hint() -> String:
	return StatusPanel.get_full_slot_hint()


func _draw_text(canvas: CanvasItem, text: String, baseline: Vector2, font_size: int, color: Color) -> void:
	_overlay_text_renderer._draw_text(canvas, text, baseline, font_size, color)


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
	_overlay_text_renderer._draw_text_fitted(
		canvas,
		text,
		baseline,
		font_size,
		color,
		max_width,
		min_font_size,
		font_override
	)


func _draw_text_centered_fitted(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	max_width: float,
	min_font_size: int = 10
) -> void:
	_overlay_text_renderer._draw_text_centered_fitted(
		canvas,
		text,
		center,
		font_size,
		color,
		max_width,
		min_font_size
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
	_overlay_text_renderer._draw_action_cost_centered_fitted(
		canvas,
		action,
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
	return _overlay_text_renderer._centered_fitted_text_bounds(text, center, font_size, max_width, min_font_size)


func _centered_fitted_text_layout(
	text: String,
	center: Vector2,
	font_size: int,
	max_width: float,
	min_font_size: int
) -> Dictionary:
	return _overlay_text_renderer._centered_fitted_text_layout(text, center, font_size, max_width, min_font_size)


func _draw_text_right(canvas: CanvasItem, text: String, right_baseline: Vector2, font_size: int, color: Color) -> void:
	_overlay_text_renderer._draw_text_right(canvas, text, right_baseline, font_size, color)


func _get_fitted_text(font: Font, text: String, font_size: int, min_font_size: int, max_width: float) -> Dictionary:
	return _overlay_text_renderer._get_fitted_text(font, text, font_size, min_font_size, max_width)


func _ellipsize_to_width(font: Font, text: String, max_width: float, font_size: int) -> String:
	return _overlay_text_renderer._ellipsize_to_width(font, text, max_width, font_size)


func _draw_text_centered(
	canvas: CanvasItem,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color,
	font_override: Font = null
) -> void:
	_overlay_text_renderer._draw_text_centered(canvas, text, center, font_size, color, font_override)


func _prepare_text_caches() -> void:
	_overlay_text_renderer._prepare_text_caches()


func _get_tower_node_compact_font(compact_scale: float) -> Font:
	return _overlay_text_renderer._get_tower_node_compact_font(compact_scale)


func _get_text_size(font: Font, text: String, font_size: int) -> Vector2:
	return _overlay_text_renderer._get_text_size(font, text, font_size)


func _store_limited_cache(cache: Dictionary, key: String, value: Variant, limit: int) -> void:
	_overlay_text_renderer._store_limited_cache(cache, key, value, limit)


func _get_font() -> Font:
	return _overlay_text_renderer._get_font()


func _capture_draw_msec() -> void:
	_presentation_clock._capture_draw_msec()


func _get_draw_msec() -> int:
	return _presentation_clock._get_draw_msec()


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
