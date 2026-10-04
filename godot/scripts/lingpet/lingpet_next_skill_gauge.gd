extends RefCounted

# 수호령 다음 스킬 게이지 (득점의 손맛 실험 기능 guardian_next_skill, 2026-10-04, Claude 절차 FX 레인).
#
# 왜: 사용자 2026-10-04 "수호령도 지금 좌측에 생명력게이지를 없애고 (어차피 생명력은 초식슬롯에서 영혼소환술로 남은
# 생명력을 확인할 수 있으니) 보스와 동일하게 스킬엠블럼을 추가하는거 어때" → "시작하자".
#
# 모양: 수호령 몸 왼쪽(지금까지 세로 지속시간 바가 서던 자리, 왼쪽 벽에 막히면 오른쪽)에 보스 다음 스킬 게이지와 같은
# 엠블럼 한 장과 그 고리에 매달린 충전 캡슐을 0.8배로. 판은 남색·금(내 편), 보스 판은 먹·주홍(적).
#  - 연출은 boss_next_skill_presentation 을 그대로 쓴다(configure 로 배율·카탈로그만 바꾼다). 페이드·채움 추종·
#    바뀜·터짐·준비/시전 맥박이 보스 게이지와 같다. 빛 색은 수호령 카드 레일 색(LingpetRailCard.ACCENT).
#  - 다음 스킬 = 수호령 스킬 카드 레일과 같은 표면(runtime.get_rail_card_surface)을 같은 해석
#    (LingpetRailCard.build_entries_from_surface)으로 읽은 카드 중 먼저 나올 하나. 순서는 레일 정렬
#    (BossSkillCardHudSpec.compare_skill_entries_by_next_activation)과 같다: 준비된 카드, 남은 쿨다운이 짧은 카드,
#    같으면 id. 시전 중인 카드는 다른 후보가 없을 때만. 권한형(백린의안장 탑승 토글)은 충전이 없어 뺀다.
#  - 엠블럼 = 수호령 스킬 엠블럼 카탈로그(Codex 레인, CATALOG_PATH, 보스 카탈로그와 같은 정적 API). 아직 없으면
#    판 자리를 연출의 판-없음 대체(카드 색 빛 띠)가 맡는다.
#  - 이 게이지가 켜진 동안 지속시간 바는 그리지 않는다. 남은 지속시간은 영혼소환술 칸과 TAB 패널이 보여 준다.
#
# 규칙:
#  - 소유자 = lingpet_egg_runtime. 표본·시계는 런타임 update(물리 틱, 수호령 상태 맨 끝 _sync_owner 뒤. 같은 프레임의
#    레일 그리기가 그 표면 캐시를 다시 쓴다), 그리기는 런타임 공통 게이지 패스(몸 표현 뒤, 몸 최종 알파)에서.
#  - 표본은 3프레임마다(초당 20번). 그리기는 읽기만 하고 할당하지 않는다(좌우 판정 값 하나만 갱신).
#  - 연출·레일 카드·카탈로그 스크립트는 기능이 켜졌을 때 프리웜(런타임 프리웜 = 전투 진입 로딩 공통 10단계)에서만
#    싣는다. 공 경로 지연 계약(scoring_feel_experiment_smoke)이 보는 연출 스크립트를 런타임 preload 사슬에 넣지 않는다.
#  - 프리웜 전에는 게이지가 없고 지속시간 바가 그대로 나온다(핫 경로 지연 생성 금지, GRT-003).
#  - 정리: 필드 정리·스테이지 전환·테스트 리셋에서 clear(), 수호령 상태가 아니게 되면 런타임이 clear_if_active().

const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")

const PRESENTATION_PATH := "res://scripts/effects/boss_next_skill_presentation.gd"
const RAIL_CARD_PATH := "res://scripts/stages/common/lingpet_rail_card.gd"
# 수호령 스킬 엠블럼 카탈로그(Codex 레인: 게이트 GA·GB 수락 뒤 런타임 R 이 만든다). 보스 카탈로그와 같은 정적 API
# (peek_plate·peek_emblem·get_symbol_alpha_rect·prewarm_ids·prewarm_step).
const CATALOG_PATH := "res://scripts/lingpet/guardian_skill_emblem_catalog.gd"

# 보스 판(게임 좌표 30x40)의 0.8배 = 24x32(1080p 약 35x46px, 문양 약 22px).
const SCALE := 0.8
const SAMPLE_FRAMES := 3.0
# 직전 표본에서 이만큼 찼던 카드가 시전에 들어가거나 크게 줄면 "나갔다"(보스 게이지와 같은 판정).
const FIRE_FILL := 0.85
# 수호령 카드 레일 색(LingpetRailCard.ACCENT).
const ACCENT := Color(0.333, 0.855, 1.0)
const ACTIVATION_MODEL_PERMIT := "interaction_permit"

# 자리(게임 좌표). 몸 반폭은 지속시간 바와 같은 근사(SD 시트는 셀보다 몸이 좁다, BODY_HALF_WIDTH_RATIO).
const DEFAULT_BODY_PX := 82.0
const BODY_HALF_WIDTH_RATIO := 0.30
# 몸통이 넓은 수호령만 따로 둔다(그리는 크기 대비 몸 반폭). 10/04 실제 1층 전투 4K 화면에 15마리를 세워 보니
# 0.30 자리의 판이 몸통을 덮는 수호령은 업구렁이(둥근 똬리가 0.43 까지 뻗음) 하나였다. 날개·꼬리·소품 끝에
# 닿는 정도는 그대로 둔다(사용자 "간격 조정": 몸이 넓은 수호령만 바깥으로).
const BODY_HALF_WIDTH_RATIO_BY_PET := {"orosha": 0.45}
# 판의 보이는 몸(보스 판 알파 경계 155/192). 판 사각 가장자리가 아니라 이 가장자리가 몸 옆 SIDE_GAP 에 선다.
const PLATE_VISIBLE_WIDTH_RATIO := 155.0 / 192.0
const SIDE_GAP := 3.0
const WALL_MARGIN := 4.0
# 오른쪽으로 넘긴 뒤 왼쪽 자리가 이만큼 더 넓어져야 돌아온다(벽 근처에서 서성일 때 좌우 깜빡임 방지).
const SIDE_HYSTERESIS := 20.0

var _presentation: Object = null
var _rail_card: Script = null
var _catalog: Script = null
# 판 사각(배율 반영)의 반폭과, 판 위 끝~캡슐 아래 끝 묶음의 가운데가 판 중심보다 얼마나 아래인가(프리웜 때 연출에서 잰다).
var _plate_half_width := 12.0
var _center_lift := 15.0
var _sample_frames := SAMPLE_FRAMES
var _card := ""
var _card_fill := 0.0
var _card_casting := false
var _side := -1.0
var _last_center := Vector2.ZERO
var _sample_count := 0
var _draw_count := 0


# 전투 진입 로딩(런타임 프리웜). 기능이 꺼져 있으면 아무것도 싣지 않는다 → 지속시간 바가 그대로.
func prewarm() -> void:
	if _presentation != null:
		return
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_GUARDIAN_NEXT_SKILL):
		return
	var presentation_script := load(PRESENTATION_PATH) as Script
	var rail_card := load(RAIL_CARD_PATH) as Script
	if presentation_script == null or rail_card == null:
		return
	_rail_card = rail_card
	_catalog = load(CATALOG_PATH) as Script if ResourceLoader.exists(CATALOG_PATH) else null
	presentation_script.prewarm_assets()
	var bounds: Rect2 = presentation_script.gauge_bounds_at(Vector2.ZERO, SCALE)
	_plate_half_width = bounds.size.x * 0.5
	_center_lift = (bounds.position.y + bounds.end.y) * 0.5
	_presentation = presentation_script.new()
	_presentation.configure(SCALE, _catalog)


# 이 게이지가 지속시간 바 자리를 맡는가(켜졌고 프리웜을 거쳤다).
func replaces_duration_gauge() -> bool:
	return _presentation != null


# 물리 틱마다(수호령 상태). summoned = 수호령이 지금 소환돼 있다. runtime = get_rail_card_surface() 를 가진 소유자.
func tick(delta: float, summoned: bool, runtime: Object) -> void:
	if _presentation == null:
		return
	_sample_frames += maxf(0.0, delta) * 60.0
	if _sample_frames >= SAMPLE_FRAMES:
		_sample_frames = 0.0
		_sample(summoned, runtime)
	_presentation.update(delta, summoned)


# 공통 게이지 패스(몸 표현 뒤). body_center = 몸이 실제로 그려진 중심(걷기 앵커 보정 포함), opacity = 몸 최종 알파,
# pet_id = 지금 수호령(몸 반폭 보정). 반환 = 그린 명령 수.
func draw(canvas: CanvasItem, body_center: Vector2, opacity: float, field_width: float, body_px: float, pet_id: String = "") -> int:
	if _presentation == null or canvas == null or opacity <= 0.0:
		return 0
	if not _presentation.has_visible_work():
		return 0
	var px: float = body_px if body_px > 0.0 else DEFAULT_BODY_PX
	var body_ratio: float = body_half_width_ratio(pet_id)
	_side = resolve_side(body_center.x, px, _side, field_width, _plate_half_width, body_ratio)
	if _side == 0.0:
		return 0
	_last_center = gauge_center(body_center, px, _side, _plate_half_width, _center_lift, body_ratio)
	var drawn := int(_presentation.draw_at(canvas, _last_center, opacity))
	if drawn > 0:
		_draw_count += 1
	return drawn


func clear() -> void:
	if _presentation != null:
		_presentation.clear()
	_card = ""
	_card_fill = 0.0
	_card_casting = false
	_sample_frames = SAMPLE_FRAMES
	_side = -1.0


# 수호령 상태가 아닐 때 런타임이 틱마다 부른다. 남은 것이 있을 때만 지운다.
func clear_if_active() -> void:
	if not _card.is_empty() or (_presentation != null and _presentation.has_visible_work()):
		clear()


func get_presentation() -> Object:
	return _presentation


func get_debug_state() -> Dictionary:
	var state: Dictionary = {}
	if _presentation != null:
		state = _presentation.get_debug_state()
	state["replaces_duration_gauge"] = _presentation != null
	state["catalog_ready"] = _catalog != null
	state["gauge_side"] = _side
	state["last_center"] = _last_center
	state["sample_count"] = _sample_count
	state["draw_count"] = _draw_count
	state["sampled_card"] = _card
	return state


func _sample(summoned: bool, runtime: Object) -> void:
	_sample_count += 1
	var entries: Array = []
	if summoned and runtime != null and runtime.has_method("get_rail_card_surface"):
		var surface: Variant = runtime.get_rail_card_surface()
		if surface is Dictionary and not (surface as Dictionary).is_empty():
			entries = _rail_card.build_entries_from_surface(surface as Dictionary)
	var fired := detect_fired(entries, _card, _card_fill, _card_casting)
	var entry := pick_next(entries)
	var has_card := not entry.is_empty()
	var card_id := str(entry.get("id", ""))
	var fill := fill_of(entry)
	var casting := has_card and is_casting(entry)
	_presentation.ingest(
		card_id,
		fill,
		has_card and is_ready(entry),
		casting,
		color_of(entry),
		false,
		0.0,
		fired
	)
	_card = card_id
	_card_fill = fill
	_card_casting = casting


# 먼저 나올 발동형 카드 하나. 시전 중인 카드는 다른 후보가 없을 때만, 권한형은 뺀다.
static func pick_next(entries: Array) -> Dictionary:
	var best: Dictionary = {}
	var casting: Dictionary = {}
	for value in entries:
		if not (value is Dictionary):
			continue
		var entry: Dictionary = value
		if is_permit(entry) or str(entry.get("id", "")).is_empty():
			continue
		if is_casting(entry):
			if casting.is_empty() or comes_before(entry, casting):
				casting = entry
			continue
		if best.is_empty() or comes_before(entry, best):
			best = entry
	return best if not best.is_empty() else casting


# 레일 정렬과 같은 순서(발동형 수호령 카드의 상태는 시전·준비·충전 셋): 준비 = 0, 충전 = 남은 쿨다운, 같으면 id.
static func comes_before(a: Dictionary, b: Dictionary) -> bool:
	var value_a := next_activation_value(a)
	var value_b := next_activation_value(b)
	if not is_equal_approx(value_a, value_b):
		return value_a < value_b
	return str(a.get("id", "")) < str(b.get("id", ""))


static func next_activation_value(entry: Dictionary) -> float:
	if is_casting(entry):
		return -1.0
	if is_ready(entry):
		return 0.0
	return maxf(0.0, float(entry.get("cooldown_remaining", 0.0)))


# 직전 카드가 방금 나갔는가: 직전 표본에서 거의 찼고 시전 중이 아니던 카드가 이제 시전 중이거나 크게 줄었다.
static func detect_fired(entries: Array, previous_card: String, previous_fill: float, previous_casting: bool) -> bool:
	if previous_card.is_empty() or previous_casting or previous_fill < FIRE_FILL:
		return false
	for value in entries:
		if not (value is Dictionary):
			continue
		var entry: Dictionary = value
		if str(entry.get("id", "")) != previous_card or is_permit(entry):
			continue
		return is_casting(entry) or fill_of(entry) < previous_fill - 0.5
	return false


static func is_permit(entry: Dictionary) -> bool:
	return str(entry.get("activation_model", "")) == ACTIVATION_MODEL_PERMIT


static func is_casting(entry: Dictionary) -> bool:
	return str(entry.get("status", "charging")) == "casting"


static func is_ready(entry: Dictionary) -> bool:
	return bool(entry.get("ready", false)) or str(entry.get("status", "")) == "ready"


# 레일 카드가 채우는 양과 같다(시전·준비 = 가득, 그 밖에는 progress).
static func fill_of(entry: Dictionary) -> float:
	if entry.is_empty():
		return 0.0
	if is_casting(entry) or is_ready(entry):
		return 1.0
	return clampf(float(entry.get("progress", 0.0)), 0.0, 1.0)


static func color_of(entry: Dictionary) -> Color:
	var value: Variant = entry.get("color", ACCENT)
	return value if value is Color else ACCENT


# 왼쪽이 기본. 왼쪽 벽에 막히면 오른쪽, 오른쪽에서는 왼쪽 자리가 되돌림 여유만큼 넓어져야 돌아온다.
# 몸 중심이 전장 밖(출격형 진입·퇴장)이거나 양쪽 다 막히면 0(숨김). 벽 안으로 밀어 넣지 않는다. 밀면 몸은 화면 밖인데
# 게이지만 벽에 떠 있다(지속시간 바의 출격형 유령 UI 봉인과 같은 이유).
static func resolve_side(body_center_x: float, body_px: float, current_side: float, field_width: float, plate_half_width: float, body_ratio: float = BODY_HALF_WIDTH_RATIO) -> float:
	if body_center_x < 0.0 or body_center_x > field_width:
		return 0.0
	var left_x: float = plate_center_x(body_center_x, body_px, -1.0, plate_half_width, body_ratio)
	var right_x: float = plate_center_x(body_center_x, body_px, 1.0, plate_half_width, body_ratio)
	var left_room: float = left_x - plate_half_width - WALL_MARGIN
	var right_ok: bool = right_x + plate_half_width <= field_width - WALL_MARGIN
	if current_side > 0.0:
		if left_room >= SIDE_HYSTERESIS or (not right_ok and left_room >= 0.0):
			return -1.0
		return 1.0 if right_ok else 0.0
	if left_room >= 0.0:
		return -1.0
	return 1.0 if right_ok else 0.0


# 판 중심 x: 판의 보이는 가장자리가 몸의 보이는 가장자리(그리는 크기 x body_ratio)에서 SIDE_GAP 떨어진다.
static func plate_center_x(body_center_x: float, body_px: float, side: float, plate_half_width: float, body_ratio: float = BODY_HALF_WIDTH_RATIO) -> float:
	var reach: float = body_px * body_ratio + SIDE_GAP + plate_half_width * PLATE_VISIBLE_WIDTH_RATIO
	return body_center_x + reach * (1.0 if side > 0.0 else -1.0)


# 판 위 끝~캡슐 아래 끝 묶음의 가운데가 몸 중심 높이에 오게 판 중심을 올린다.
static func gauge_center(body_center: Vector2, body_px: float, side: float, plate_half_width: float, center_lift: float, body_ratio: float = BODY_HALF_WIDTH_RATIO) -> Vector2:
	return Vector2(plate_center_x(body_center.x, body_px, side, plate_half_width, body_ratio), body_center.y - center_lift)


# 수호령별 몸 반폭 비율(보정표에 없으면 지속시간 바와 같은 0.30).
static func body_half_width_ratio(pet_id: String) -> float:
	return float(BODY_HALF_WIDTH_RATIO_BY_PET.get(pet_id, BODY_HALF_WIDTH_RATIO))
