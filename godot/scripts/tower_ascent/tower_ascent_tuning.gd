extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ROUTE_TARGET_LEFT_FRACTION := 220.0 / PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH
const ROUTE_TARGET_RIGHT_FRACTION := 1.0 - ROUTE_TARGET_LEFT_FRACTION
const ROUTE_TARGET_CENTER_FRACTION := 0.5
const ROUTE_PICKUP_LEFT_FRACTION := 70.0 / PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH
const ROUTE_PICKUP_WIDTH_FRACTION := 620.0 / PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH

# Reserved and unused. Combat enrage itself is enraged_boss_active (2026-10-03).
const EMBER_ENRAGED_BONUS_RESERVED := 1
const EMBER_FLOOR_GRANT_BASE := 1
const EMBER_FLOOR_GRANT_MIN := 2
const EMBER_FLOOR_GRANT_MAX := 4
const EMBER_CHARGE_LEAD := 0.30
const EMBER_CHARGE_FLIGHT := 0.42
const EMBER_CHARGE_STAGGER := 0.16
const EMBER_CHARGE_HOLD := 0.40
const EMBER_CHARGE_MIN_SEC := 1.20
const EMBER_CHARGE_SKIP_SEC := 0.80
# 피드백26-8/9(2026-09-16, 사용자 단순화): 3층·6층 입장 시 불씨 최대치 +1 → 전량 회복. 연출은 최대치
# 증가(새 받침이 먼저 켜짐)가 앞서고, 그다음 회복 비행. 다른 층은 기존 전투 수 기반 지급 그대로.
const EMBER_MAX_BONUS_FLOORS: Array[int] = [3, 6]
const EMBER_MAX_BONUS := 1
const EMBER_MAX_REVEAL_SEC := 0.55


static func floor_ember_amount(fights: int) -> int:
	return clampi(EMBER_FLOOR_GRANT_BASE + fights, EMBER_FLOOR_GRANT_MIN, EMBER_FLOOR_GRANT_MAX)


static func floor_ember_max_bonus(floor_number: int) -> int:
	return EMBER_MAX_BONUS if floor_number in EMBER_MAX_BONUS_FLOORS else 0


# 층 입장 지급 계획: {"amount": 지급 수, "max_bonus": 최대치 증가}. 보너스 층은 새 최대치까지 전량 회복.
static func floor_ember_grant(floor_number: int, fights: int, current: int, maximum: int, cap: int) -> Dictionary:
	var bonus := floor_ember_max_bonus(floor_number)
	if bonus > 0:
		var next_max := mini(cap, maximum + bonus)
		return {"amount": maxi(0, next_max - current), "max_bonus": next_max - maximum}
	return {"amount": floor_ember_amount(fights), "max_bonus": 0}


static func floor_ember_charge_duration(count: int, max_bonus: int = 0) -> float:
	var reveal := EMBER_MAX_REVEAL_SEC if max_bonus > 0 else 0.0
	var flight_duration := reveal + EMBER_CHARGE_LEAD + EMBER_CHARGE_FLIGHT + (count - 1) * EMBER_CHARGE_STAGGER + EMBER_CHARGE_HOLD if count > 0 else reveal
	return maxf(flight_duration, EMBER_CHARGE_MIN_SEC + reveal)


static func ember_floor(node: Dictionary) -> int:
	return maxi(1, int(node.get("segment_floor", node.get("floor", 1))))


# 보스 불씨 범위(사용자 2026-10-05): 층 대표 보스·중간 보스 구분 없이 노드의 게임플레이 층으로만 정한다.
# 인덱스 = 층 - 1. 마지막 칸(9층 7~8)은 그보다 높은 층(10~12층)에도 쓴다.
const BOSS_EMBER_RANGE_BY_FLOOR: Array[Vector2i] = [
	Vector2i(3, 4), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5),
	Vector2i(4, 6), Vector2i(5, 6), Vector2i(5, 6), Vector2i(6, 7),
	Vector2i(7, 8),
]


static func ember_range_for_node(node: Dictionary) -> Vector2i:
	return BOSS_EMBER_RANGE_BY_FLOOR[mini(ember_floor(node), BOSS_EMBER_RANGE_BY_FLOOR.size()) - 1]


static func ember_for_node(node: Dictionary) -> int:
	return maxi(1, int(node.get("boss_ember", ember_range_for_node(node).x)))


static func seed_node_embers(graph: Dictionary, map_seed: int) -> void:
	# Separate map-local stream: topology and all combat RNG stay untouched.
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash("%d:ember_nodes_v1" % map_seed))
	for phase in graph.get("phases", []):
		for node in phase.get("nodes", []):
			if str(node.get("kind", "")) not in ["boss", "combat"]:
				continue
			var limits := ember_range_for_node(node)
			node["boss_ember"] = rng.randi_range(limits.x, limits.y)

const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)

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
const TEMP_ROUTE_TARGET_LEFT_X := PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH * ROUTE_TARGET_LEFT_FRACTION
const TEMP_ROUTE_TARGET_RIGHT_X := PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH * ROUTE_TARGET_RIGHT_FRACTION
const TEMP_ROUTE_TARGET_CENTER_X := PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH * ROUTE_TARGET_CENTER_FRACTION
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
const TEMP_ROUTE_PICKUP_PLACEMENT_RECT := Rect2(
	PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH * ROUTE_PICKUP_LEFT_FRACTION, 235.0,
	PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH * ROUTE_PICKUP_WIDTH_FRACTION, 310.0
)


static func route_pickup_placement_rect(width: float) -> Rect2:
	return Rect2(width * ROUTE_PICKUP_LEFT_FRACTION, 235.0, width * ROUTE_PICKUP_WIDTH_FRACTION, 310.0)


static func route_acquisition_target(width: float) -> Vector2:
	return Vector2(width * ROUTE_TARGET_CENTER_FRACTION, 690.0)
const TEMP_ROUTE_PICKUP_DRAW_RADIUS := 18.0
const TEMP_ROUTE_PICKUP_HIT_RADIUS := 20.0
const TEMP_ROUTE_PICKUP_MIN_CENTER_GAP := 58.0
const TEMP_ROUTE_PICKUP_MIN_TARGET_CENTER_GAP := 86.0
const TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP := 38.0
const TEMP_ROUTE_PICKUP_ROUTE_ORIGIN := Vector2(380.0, 665.0)
const TEMP_ROUTE_PICKUP_PLACEMENT_ATTEMPTS := 96
const TEMP_ROUTE_PICKUP_FALLBACK_GRID_STEP := Vector2(58.0, 54.0)
# 오색 영기 구슬(무지개 자석 구체, 사용자 2026-10-05): 노드 선택 경로에 드물게 나오는 특수 보너스. 공이 맞히면
# 그 경로에 남은 무혼·불씨·금화·꾸러미가 플레이어에게 천천히 끌려와(약 5초) 도착하는 순간 지급된다. 등장 판정은 경로
# 진입당 한 번이고 불씨처럼 별도 스트림이라 기존 금화·무혼·아이템 자리와 게임플레이 RNG 는 그대로다.
const ROUTE_MAGNET_ORB_CHANCE := 0.10
# 구슬 크기(사용자 2026-10-05 "무지개사이즈 -30% 감소"): 처음 24 -> 16.8. 구슬 몸통 반지름 = 그림 반지름이고
# 후광·터짐·셰이더 사각은 모두 이 값에서 비례로 나오므로 이 한 값이 크기 전체를 정한다.
const ROUTE_MAGNET_ORB_DRAW_RADIUS := 16.8
# 판정 반지름 + 공 반지름(약 14.3) < TEMP_ROUTE_PICKUP_MIN_PATH_CENTER_GAP(38): 발사 지점→노드 직선 통로를 비켜 놓인
# 구슬은 곧장 노드로 쏜 공에 닿지 않는다(다른 픽업과 같은 보장). 보이는 몸통과 맞는 자리가 어긋나지 않게 그림과 같은
# 비율로 줄인다(22 -> 15.4, 몸통보다 조금 안쪽).
const ROUTE_MAGNET_ORB_HIT_RADIUS := 15.4
# 끌려오는 보너스가 모이는 자리 = 플레이어 패들 가운데에서 이만큼 위(몸 쪽).
const ROUTE_MAGNET_ANCHOR_OFFSET := Vector2(0.0, -26.0)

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
	"lingpet_egg": 1000,
	"aipill": 300,
	"pandora_box": 800,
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
const TEMP_PHASE_C_TRAINING_STAT_COST_STEP_SUCCESSES := 1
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
# 프리미엄 생명력(130초 이상) 개체 할증(사용자 2026-09-22: 그런 개체는 3000금화 이상).
# 다른 항이 전부 0 이어도 1층에서 300 + 220 + 2800 = 3320G 로 3000G 를 넘긴다.
const GUARDIAN_SPRING_BROWSE_VITALITY_PREMIUM_PRICE_GOLD := 2800.0
const GUARDIAN_SPRING_BROWSE_VITALITY_PREMIUM_RANGE_PRICE_GOLD := 500.0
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
		+ (
			GUARDIAN_SPRING_BROWSE_VITALITY_PREMIUM_PRICE_GOLD
			if bool(quality.get("premium_vitality", false))
			else 0.0
		)
		+ GUARDIAN_SPRING_BROWSE_VITALITY_PREMIUM_RANGE_PRICE_GOLD * float(quality.get("vitality_premium", 0.0))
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
	return LingpetGuardianStarPresentation.normalized_quality(loadout, stat_roll)


static func guardian_spring_quality_score(
	loadout: Dictionary,
	stat_roll: Dictionary
) -> float:
	return float(LingpetGuardianStarPresentation.compute_from_loadout_and_stats(
		loadout,
		stat_roll
	).get("guardian_quality_score", 0.0))


static func guardian_star_rating_for_score(score: float) -> int:
	return LingpetGuardianStarPresentation.star_rating_for_score(score)

# TEMP: Remaining shell boss slots reuse existing Godot bosses until their
# content tracks replace the stand-ins. Ported variants route from the boss
# registry itself and must not retain duplicate entries here.
const TEMP_BOSS_STANDIN_BY_SLOT := {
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
