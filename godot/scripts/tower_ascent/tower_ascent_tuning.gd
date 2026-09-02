extends RefCounted

# TEMP: §6에서 상자 등급 수치가 확정될 때까지 한곳에서만 조정한다.
const CHEST_NORMAL_BASE_WEIGHT := 75.0
const CHEST_SUPREME_ART_BASE_WEIGHT := 20.0
const CHEST_SECRET_CHOSIK_BASE_WEIGHT := 5.0
const CHEST_FLOOR_NORMAL_WEIGHT_REDUCTION := 1.5
const CHEST_FLOOR_SUPREME_WEIGHT_BONUS := 1.0
const CHEST_FLOOR_SECRET_WEIGHT_BONUS := 0.5
const CHEST_RISK_NORMAL_WEIGHT_REDUCTION := 8.0
const CHEST_RISK_SUPREME_WEIGHT_BONUS := 5.0
const CHEST_RISK_SECRET_WEIGHT_BONUS := 3.0

# TEMP: Phase A only establishes the single rarity schema and the ownership of
# the per-match cap. Product tuning may replace these values without moving the
# runtime owners or adding another acquisition-specific rarity field.
const TEMP_FIELD_ACTIVE_RARITIES := ["common"]
const TEMP_NORMAL_CHEST_ACTIVE_RARITIES := ["common", "rare"]
const TEMP_SHOP_REGULAR_ACTIVE_RARITIES := ["common", "rare"]
const TEMP_SHOP_PREMIUM_ACTIVE_RARITIES := ["legendary", "mythic"]

# Live Tower matches keep the Phase A per-match cap owner, with a practical
# range for the regular 32-80 second spawn cadence.
const REGULAR_SPAWN_BUDGET_MIN := 2
const REGULAR_SPAWN_BUDGET_MAX := 4

# TEMP: Phase B establishes generated floor/row ownership. Product tuning may
# change only these values while the 12-floor and floor-gate contracts remain
# fixed. S3 derives combat allocation from the NPC distribution contract rather
# than an independent extra-combat-row budget.
# Feedback 6 A: only standard segment floors 2..8 consume the expanded budget.
# Floor 1, floors 9..12, and the audition topology retain the previous budget.
const TEMP_OPTIONAL_ROWS_PER_FLOOR := 2
const TEMP_UNCHANGED_OPTIONAL_ROWS_PER_FLOOR := 1
const TEMP_DENSE_OPTIONAL_ROW_SEGMENT_FLOOR_MIN := 2
const TEMP_DENSE_OPTIONAL_ROW_SEGMENT_FLOOR_MAX := 8
# 피드백6 A 후속: v15의 우회 가능 추가 보스는 기존 NPC를 전환한다.
# 128시드 실측에서 시드당 생성 노드는 63개이고, 최대 boss 비율은
# 0.206349, 최소 NPC:boss는 3.846154다. 아래 값은 실측 경계가 아니라
# 향후 조정에도 유지할 보수적인 제품 안전 한계다.
const TEMP_GENERATED_BOSS_NODE_MAX_RATIO := 0.38
const TEMP_GENERATED_NPC_PER_BOSS_MIN := 1.65
const TEMP_MAP_DEGREE_TWO_MIN_RATIO := 0.70
const TEMP_NODE_TYPE_WEIGHTS := {
	"shop": 2,
	"training": 2,
	"fallen_monk": 1,
	"guardian_spring": 1,
	# The concealed question node inherits the combined 2:1 Rest/Taiji map
	# budget. Event identity is selected independently by its run-local pool.
	"question": 3,
}

# TEMP: v1.6 fixes the two-target/one-target layout contract but leaves final
# battle-scene target sizing and placement to product tuning.
const TEMP_ROUTE_TARGET_LEFT_X := 220.0
const TEMP_ROUTE_TARGET_RIGHT_X := 540.0
const TEMP_ROUTE_TARGET_CENTER_X := 380.0
const TEMP_ROUTE_TARGET_Y := 165.0
const TEMP_ROUTE_TARGET_DRAW_RADIUS := 30.0
const TEMP_ROUTE_TARGET_HIT_RADIUS := 49.0
const TEMP_ROUTE_TARGET_LABEL_WIDTH := 184.0
const TEMP_ROUTE_TARGET_LABEL_HEIGHT := 30.0
const TEMP_ROUTE_TARGET_LABEL_GAP := 8.0
const TEMP_ROUTE_AIM_MIN_DEGREES := -55.0
const TEMP_ROUTE_AIM_MAX_DEGREES := 55.0
const TEMP_ROUTE_AIM_SWEEP_PERIOD_SECONDS := 2.4
const TEMP_ROUTE_AIM_ENTRY_ARM_SECONDS := 0.35
# Live feedback 2026-08-22: the route serve read as too fast to aim, so this
# is a deliberate 30 percent cut from the original 522.0. 피드백2 7항
# (2026-08-23): still too fast in live play, so a further 25 percent cut
# (522.0 -> 365.4 -> 274.0). 피드백5 8항 (2026-08-25): the user's explicit
# +50 percent direction sets 411.0 even though it is faster than the rejected
# 365.4; wall/paddle acceleration is removed in the same change, so contact is
# now a pure reflection. Misses only lengthen flight; there is no timeout.
const TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND := 411.0
const TEMP_ROUTE_AIM_GAUGE_RADIUS := 58.0
const TEMP_ROUTE_AIM_GAUGE_PLAYER_GAP := 100.0
const TEMP_ROUTE_AIM_GAUGE_PIVOT_RATIO := Vector2(0.5, 0.875)
const TEMP_ROUTE_AIM_GAUGE_TEXTURE_RADIUS_PX := 88.0
const TEMP_ROUTE_AIM_ARROW_ORBIT_RATIO := 0.72
# 피드백2 6항 (2026-08-23): the 2026-08-21 "bias-only, no in-flight force"
# ruling is reversed by the user's follow-up feedback. Wind now applies a
# lateral acceleration to the route ball per physics frame (x delta x 60
# convention), scaled by strength level 1..3. Feedback 5 Q6 (2026-08-25)
# reswept 0.014, 0.012, 0.010, and 0.009 at the live 411px/s serve speed; all
# four preserved full two-target reachability, so 0.014 is the highest
# enumerated GREEN candidate. Battle weather owns its own constants
# (weather_event_state.gd); never share them here.
const TEMP_ROUTE_WIND_FLIGHT_FORCE_PER_FRAME := 0.014
const TEMP_ROUTE_WIND_PANEL_SIZE := Vector2(112.0, 36.0)
const TEMP_ROUTE_WIND_PANEL_GAP := 14.0
const TEMP_ROUTE_WIND_STRENGTH_CELL_SIZE := Vector2(12.0, 7.0)
const TEMP_ROUTE_WIND_STRENGTH_CELL_GAP := 3.0
const TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MIN := 2
const TEMP_ROUTE_PICKUP_CURRENCY_COUNT_MAX := 5
const ROUTE_PICKUP_GOLD_AMOUNT := 100
const TEMP_ROUTE_PICKUP_PLACEMENT_RECT := Rect2(70.0, 235.0, 620.0, 310.0)
const TEMP_ROUTE_PICKUP_DRAW_RADIUS := 18.0
const TEMP_ROUTE_PICKUP_HIT_RADIUS := 20.0
const TEMP_ROUTE_PICKUP_MIN_CENTER_GAP := 58.0
const TEMP_ROUTE_PICKUP_MIN_TARGET_CENTER_GAP := 86.0
const TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP := 38.0
const TEMP_ROUTE_PICKUP_ROUTE_ORIGIN := Vector2(380.0, 665.0)
const TEMP_ROUTE_PICKUP_PLACEMENT_ATTEMPTS := 96
const TEMP_ROUTE_PICKUP_FALLBACK_GRID_STEP := Vector2(58.0, 54.0)

# TEMP: the map-view overlay establishes the information hierarchy while its
# final mobile/readability sizing is still product-tuning work.
const TEMP_MAP_OVERLAY_NODE_RADIUS := 8.0
const TEMP_MAP_OVERLAY_CURRENT_RING_RADIUS := 14.0
const TEMP_MAP_OVERLAY_NODE_LABEL_FONT_SIZE := 10
const TEMP_MAP_OVERLAY_NODE_LABEL_OFFSET_X := 11.0
const TEMP_MAP_OVERLAY_NODE_LABEL_WIDTH := 110.0
const TEMP_MAP_OVERLAY_STATE_LABEL_WIDTH := 48.0
# TEMP: v1.12 fixes the transition beats and proportional fullscreen-map
# skeleton. Product tuning may adjust these values in place, but must not move
# the clock out of the tower flow or restore absolute layout caps.
const TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC := 0.25
const TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC := 0.25
# Author timing in the repository's 60-frame convention. The production
# physics clock runs at 72 Hz, so this exact second occupies 72 physics ticks.
const TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC := 60.0 / 60.0
const TEMP_MAP_TRANSITION_TRAVEL_SEC := 1.60
const TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC := 0.35
const TEMP_MAP_TRANSITION_MAP_FADE_OUT_SEC := 0.28
const TEMP_NODE_MODAL_FADE_IN_SEC := 0.25
const TEMP_MAP_OVERLAY_FADE_SEC := 0.18
const TEMP_MAP_OUTER_MARGIN_RATIO := 0.024
const TEMP_MAP_SIDE_GUTTER_RATIO := 0.130
const TEMP_MAP_LANE_SPAN_RATIO := 0.290
const TEMP_MAP_ART_SIZE_RATIO := 0.720
const TEMP_MAP_CONTENT_TOP_RATIO := 0.1025
const TEMP_MAP_CONTENT_BOTTOM_RATIO := 0.1925
# TEMP: v1.13 replaces full-map disclosure with a vertically tracked map.
# Keep the zoom and focus policy in the shared tuning table until product feel
# tuning is final; the camera owner still enforces a minimum 2x scale.
const TEMP_MAP_CAMERA_ZOOM := 2.15
const TEMP_MAP_CAMERA_FOCUS_Y_RATIO := 0.50
const TEMP_MAP_CAMERA_BOUNDARY_ART_PADDING_RATIO := 0.78
# The transition begins at the established v1.13 crop, then narrows enough to
# read as an intro without hiding the next route row.
const TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER := 1.0
const TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER := 1.18
# A wheel notch reuses the already-approved intro scale step. The absolute
# ceiling is exactly the largest production walker-camera zoom that existed
# before free zoom, so this input slice does not demand a higher-resolution map
# source than the current renderer already displays.
const TEMP_MAP_WHEEL_ZOOM_STEP_MULTIPLIER := TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER
const TEMP_MAP_DEFAULT_ZOOMOUT_NOTCHES := 4.0
const TEMP_MAP_DEFAULT_ZOOMOUT_DIVISOR := pow(
	TEMP_MAP_WHEEL_ZOOM_STEP_MULTIPLIER,
	TEMP_MAP_DEFAULT_ZOOMOUT_NOTCHES
)
const TEMP_MAP_WHEEL_ZOOM_MAX := (
	TEMP_MAP_CAMERA_ZOOM * TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER
)
# The map becomes visible first, then a newly reached floor owns this pause.
# The existing one-second walker intro and travel beats resume unchanged after
# the reveal completes.
const TEMP_MAP_FLOOR_REVEAL_SEC := 2.0
const TEMP_MAP_PATH_CURVE_MIN_RATIO := 0.10
const TEMP_MAP_PATH_CURVE_MAX_RATIO := 0.24
const TEMP_MAP_PATH_CURVE_SKEW_RATIO := 0.08
const TEMP_MAP_PATH_ENDPOINT_CLEARANCE_RATIO := 0.68
const TEMP_MAP_PATH_SAMPLE_MIN := 18
const TEMP_MAP_PATH_SAMPLE_MAX := 42
const TEMP_MAP_PATH_DOT_GAP_ART_RATIO := 0.32
const TEMP_MAP_PATH_DOT_OUTER_RADIUS_ART_RATIO := 0.072
const TEMP_MAP_PATH_DOT_INNER_RADIUS_ART_RATIO := 0.030
const TEMP_MAP_PATH_DOT_CIRCLE_SEGMENTS := 10
# The frame-cost ceiling is 768 visible route dots * two polygon draws. Bitmap
# clouds reserve their thirteen-per-floor worst case from the same 1536 ceiling;
# cached projection widens dot spacing while preserving every stable edge ID.
const TEMP_MAP_PATH_DRAW_CALL_BUDGET := 1536

# TEMP: v1.12 keeps the exhausted reward board visible briefly before the
# route flow resumes. Final presentation timing remains product-tuning work.
const TEMP_REWARD_PICK_EMPTY_BOARD_HOLD_SEC := 0.60

# TEMP: v1.12 fixes the starting-card structure while final presentation
# timing remains product-tuning work. Keep this table independent from the
# four-card boss reward picker; the two flows have different contracts.
const TEMP_START_CARD_TOTAL_COUNT := 3
const TEMP_START_CARD_MIN_CHOSIK_COUNT := 1
const TEMP_START_CARD_MAX_CHOSIK_COUNT := 2
const TEMP_START_CARD_TWO_CHOSIK_CHANCE := 0.50
const TEMP_START_CARD_MUGONG_START_LEVEL := 2
const TEMP_START_CARD_PICK_LIMIT := 1
const TEMP_START_CARD_MIN_TOTAL_CANDIDATES := 3
const TEMP_START_CARD_OFFER_VERSION := 1
const TEMP_START_CARD_FOOTER_RESERVE_PX := 0.0
const TEMP_START_CARD_BACKDROP_ALPHA := 1.0
const TEMP_START_CARD_INTRO_ANIM_SEC := 0.28
const TEMP_START_CARD_ABSORB_DURATION_SEC := 0.78
const TEMP_START_CARD_FAILSAFE_TIMEOUT_SEC := 60.0
const TEMP_START_CARD_COUNTDOWN_WINDOW_SEC := 10.0
const TEMP_START_CARD_COLD_BUILD_BUDGET_MS := 8.0

# Feedback 12 Z18: Y2 active-item stock has one authoritative per-item price
# table. Shop generation and restored-stock migration may only look up this
# table; rarity and field/chest weights are never pricing inputs.
const SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID := {
	"gauge_charge": 200,
	"life_elixir": 400,
	"vitamin_pill": 300,
	"lingpet_spirit_water": 500,
	"lingpet_egg": 700,
	"aipill": 300,
	"pandora_box": 800,
	"mystic_dice": 500,
	"grenade": 250,
	"flare": 300,
	"tear_gas": 200,
	"dynamite": 400,
	"molotov": 300,
	"stopwatch": 350,
	"magnet_field": 300,
	"long_boost": 250,
	"regeneration_potion": 350,
	"holy_barrier": 400,
	"dash_boost": 300,
	"wall": 200,
	"trampoline": 300,
	"campfire": 150,
	"boomerang": 250,
	"banana": 300,
	"soap": 250,
	"spider_mine": 300,
	"elixir_of_mastery": 1500,
}
const TEMP_PHASE_C_SHOP_CAPSULE_PRICE := 200
# GRT-054: Tower shop purchase prices use the one-based node floor. Floor 1
# keeps the base price; every later floor compounds this multiplier once.
const SHOP_PURCHASE_PRICE_FLOOR_MULTIPLIER := 1.10
const SHOP_ACTIVE_ITEM_SELL_PRICE_RATIO := 0.50
const TEMP_PHASE_C_TRAINING_STAT_BASE_COST := 1
const TEMP_PHASE_C_TRAINING_STAT_COST_STEP_SUCCESSES := 2
const TEMP_PHASE_C_TRAINING_MUGONG_COST := 2
const CHOSIK_SELECTION_MUHON_COST := 4
const TEMP_PHASE_C_SPRING_ENHANCE_COST := 1
const TEMP_SPRING_PRAYER_COST_STEP := 2
const TEMP_SPRING_PRAYER_STAT_BONUS_PCT := 3.0
const GUARDIAN_SPRING_BROWSE_BASE_PRICE_GOLD := 300.0
const GUARDIAN_SPRING_BROWSE_ACTIVE_PRICE_GOLD := 720.0
const GUARDIAN_SPRING_BROWSE_PASSIVE_PRICE_GOLD := 520.0
const GUARDIAN_SPRING_BROWSE_VITALITY_PRICE_GOLD := 220.0
const GUARDIAN_SPRING_BROWSE_DEFENSE_PRICE_GOLD := 160.0
const GUARDIAN_SPRING_BROWSE_MOVE_PRICE_GOLD := 100.0
const GUARDIAN_SPRING_BROWSE_VIGOR_PRICE_GOLD := 100.0
const GUARDIAN_SPRING_BROWSE_FLOOR_MULTIPLIER := 1.10
const TEMP_PHASE_C_REST_RESTORE_PER_NODE := 1


static func guardian_spring_enhance_cost(success_count_at_node: int) -> int:
	return TEMP_PHASE_C_SPRING_ENHANCE_COST + maxi(0, success_count_at_node)


static func guardian_spring_browse_price_gold(
	current_floor: int,
	loadout: Dictionary,
	stat_roll: Dictionary
) -> int:
	var quality := guardian_spring_normalized_quality(loadout, stat_roll)
	var base_price := (
		GUARDIAN_SPRING_BROWSE_BASE_PRICE_GOLD
		+ GUARDIAN_SPRING_BROWSE_ACTIVE_PRICE_GOLD * float(quality.get("active", 0.0))
		+ GUARDIAN_SPRING_BROWSE_PASSIVE_PRICE_GOLD * float(quality.get("passive", 0.0))
		+ GUARDIAN_SPRING_BROWSE_VITALITY_PRICE_GOLD * float(quality.get("vitality", 0.0))
		+ GUARDIAN_SPRING_BROWSE_DEFENSE_PRICE_GOLD * float(quality.get("defense", 0.0))
		+ GUARDIAN_SPRING_BROWSE_MOVE_PRICE_GOLD * float(quality.get("move", 0.0))
		+ GUARDIAN_SPRING_BROWSE_VIGOR_PRICE_GOLD * float(quality.get("vigor", 0.0))
	)
	var floor_price := base_price * pow(
		GUARDIAN_SPRING_BROWSE_FLOOR_MULTIPLIER,
		float(maxi(1, current_floor) - 1)
	)
	return roundi(floor_price / 10.0) * 10


static func guardian_spring_normalized_quality(
	loadout: Dictionary,
	stat_roll: Dictionary
) -> Dictionary:
	var active_level := clampi(int(loadout.get("active_skill_level", 1)), 1, 3)
	var passive_level := clampi(int(loadout.get("passive_skill_level", 1)), 1, 3)
	var second_active_id := str(loadout.get("second_active_skill_id", "")).strip_edges()
	var second_passive_id := str(loadout.get("second_passive_skill_id", "")).strip_edges()
	var second_active_level := clampi(int(loadout.get("second_active_skill_level", 1)), 1, 3)
	var second_passive_level := clampi(int(loadout.get("second_passive_skill_level", 1)), 1, 3)
	var active := 0.55 * float(active_level - 1) / 2.0
	if not second_active_id.is_empty():
		active += 0.25 + 0.20 * float(second_active_level - 1) / 2.0
	var passive := 0.55 * float(passive_level - 1) / 2.0
	if not second_passive_id.is_empty():
		passive += 0.25 + 0.20 * float(second_passive_level - 1) / 2.0
	return {
		"active": clampf(active, 0.0, 1.0),
		"passive": clampf(passive, 0.0, 1.0),
		"vitality": clampf((float(stat_roll.get("duration_pool_max", 100.0)) - 100.0) / 100.0, 0.0, 1.0),
		"defense": clampf((float(stat_roll.get("defense_or_appearance", 0.15)) - 0.15) / 0.65, 0.0, 1.0),
		"move": clampf((float(stat_roll.get("patrol_speed_default", 120.0)) - 120.0) / 380.0, 0.0, 1.0),
		"vigor": clampf((float(stat_roll.get("hit_gauge_gain", 40.0)) - 40.0) / 80.0, 0.0, 1.0),
	}


static func guardian_spring_quality_score(
	loadout: Dictionary,
	stat_roll: Dictionary
) -> float:
	var quality := guardian_spring_normalized_quality(loadout, stat_roll)
	return clampf(
		0.30 * float(quality.get("active", 0.0))
		+ 0.22 * float(quality.get("passive", 0.0))
		+ 0.16 * float(quality.get("vitality", 0.0))
		+ 0.12 * float(quality.get("defense", 0.0))
		+ 0.10 * float(quality.get("move", 0.0))
		+ 0.10 * float(quality.get("vigor", 0.0)),
		0.0,
		1.0
	)


static func guardian_star_rating_for_score(score: float) -> int:
	var normalized_score := clampf(score, 0.0, 1.0)
	if normalized_score < 0.20:
		return 1
	if normalized_score < 0.40:
		return 2
	if normalized_score < 0.60:
		return 3
	if normalized_score < 0.80:
		return 4
	return 5

# TEMP: Remaining shell boss slots reuse existing Godot bosses until their
# content tracks replace the stand-ins. Ported variants route from the boss
# registry itself and must not retain duplicate entries here.
const TEMP_BOSS_STANDIN_BY_SLOT := {
	"floor_04_shell_01": {"stage": 4, "boss_id": "ponk"},
	"floor_04_shell_02": {"stage": 4, "boss_id": "ponk"},
	"floor_05_shell_01": {"stage": 5, "boss_id": "hongryun"},
	"floor_05_shell_02": {"stage": 5, "boss_id": "hongryun"},
	"floor_06_shell_01": {"stage": 6, "boss_id": "tetriser"},
	"floor_06_shell_02": {"stage": 6, "boss_id": "tetriser"},
	"floor_07_shell_01": {"stage": 7, "boss_id": "akamu_rigo"},
	"floor_07_shell_02": {"stage": 7, "boss_id": "akamu_rigo"},
	"floor_08_shell_01": {"stage": 8, "boss_id": "minotaur"},
	"floor_08_shell_02": {"stage": 8, "boss_id": "minotaur"},
	"floor_09_fake_ending": {"stage": 8, "boss_id": "minotaur"},
	"floor_10_shell_01": {"stage": 6, "boss_id": "tetriser"},
	"floor_10_shell_02": {"stage": 7, "boss_id": "akamu_rigo"},
	"floor_10_shell_03": {"stage": 8, "boss_id": "minotaur"},
	"floor_11_king_01": {"stage": 4, "boss_id": "ponk"},
	"floor_11_king_02": {"stage": 5, "boss_id": "hongryun"},
	"floor_11_king_03": {"stage": 6, "boss_id": "tetriser"},
	"floor_11_king_04": {"stage": 7, "boss_id": "akamu_rigo"},
	"floor_12_true_ending": {"stage": 8, "boss_id": "minotaur"},
}

# Canonical §3.5 parity value. League scaling remains a later tuning input;
# the base opportunity roll is 10% and is resolved once during map generation.
const NORMAL_BOSS_ENRAGED_CHANCE := 0.10


static func get_shop_active_item_gold_price(item_id: String) -> int:
	var normalized := item_id.strip_edges()
	if not SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID.has(normalized):
		return -1
	return int(SHOP_ACTIVE_ITEM_GOLD_PRICE_BY_ID[normalized])


static func shop_purchase_price_gold(base_price: int, floor_number: int) -> int:
	if base_price < 0:
		return -1
	var normalized_base := base_price
	var normalized_floor := maxi(1, floor_number)
	# Deliberate reverse leg for the Feedback19 CE production-path smoke.
	if OS.get_environment("FEEDBACK19_CE_REMOVE_SHOP_FLOOR_SCALING") == "1":
		return normalized_base
	return roundi(
		float(normalized_base)
		* pow(SHOP_PURCHASE_PRICE_FLOOR_MULTIPLIER, normalized_floor - 1)
	)
