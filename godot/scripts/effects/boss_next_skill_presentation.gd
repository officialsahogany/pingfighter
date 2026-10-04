extends RefCounted

# 보스 다음 스킬 게이지 연출 (득점의 손맛 실험 B7, 2026-10-03, Claude 절차 FX 레인).
#
# 왜: 사용자 2026-10-03 "보스 다음 스킬을 저런식으로 보스 캐릭터 좌측에 게이지처럼 표시하는거 어때 스킬카드가
# 있긴한데 이게 가시성이좀 떨어지더라고". 카드 레일은 왼쪽 기둥에 있어 공·보스를 보는 눈에서 멀다.
#
# 모양: 보스 왼쪽(왼쪽 벽에 붙으면 오른쪽)에 보스 스킬 엠블럼 한 장과, 그 판 아래 고리에 노리개 술처럼 매달린 세로
# 먹빛 캡슐.
#  - 엠블럼 = 놋쇠 세로 패 1장 + 스킬 문양 54장(boss_skill_emblem_catalog, imagegen 수채, 사용자 수락 2026-10-03).
#    레일 카드 그림 가운데 자르기는 주인공이 잘려 보였다(사용자 "미니스킬 아이콘을 따로 제작해야할듯 엠블럼형식으로").
#    판은 게임 좌표 30x40, 문양은 알파 경계로 잘라 판 안쪽 창의 96% 에 맞춘다(게이트 A 검수: 1080p 에서 읽히는 크기).
#    충전 중에는 조금 어둡고 찰수록 밝아지며, 준비되면 카드 색 빛무리가 맥박친다.
#  - 캡슐은 아래에서 위로 카드 색 빛이 차오른다(레일 카드와 같은 채움: 시전·준비 = 가득, 그 밖에는 progress).
#  - 보스 타격 발동 카드(on_boss_hit)는 판 오른쪽 위 구름 장식에 레일과 같은 주홍 타격 표식.
#  - 카드가 나가면 그 문양이 카드 색 빛으로 터지며 커져 사라지고, 다음 엠블럼이 작게 떠올라 자리 잡는다.
#  - 판이 아직 없으면(부트 로딩을 거치지 않은 실행) 카드 색 빛 띠가 판 자리를, 문양이 없는 카드는 안쪽 창의 카드 색
#    빛이 대신한다.
#
# 규칙:
#  - 선을 쓰지 않는다(먹과 빛). 캡슐은 흔들림 띠의 구운 캡슐, 빛은 ImpactFlareTextureCache.
#  - 엠블럼 텍스처는 전투 진입 로딩(battle_boot_resource_prewarm_controller 공통 11단계)이 층마다 준비한다. 여기서는
#    표본마다 카탈로그를 peek 만 하고(파일·로더 일 없음), 그리기는 담아 둔 참조만 쓴다.
#  - 난수 없음. 시계는 update 하나(GRT-007). 드로우는 읽기만 하고 할당하지 않는다.
#  - 공 아래 층에 그린다(배우 바로 다음, 공 효과·공보다 먼저). 게이지가 보스 쪽으로 오는 공을 가리지 않게.
#  - 정리(GRT-062): 리셋·취소·스테이지 전환에서 clear(). 경기가 끝나면 런타임이 다음 리셋까지 숨긴다.
#
# 수호령 다음 스킬 게이지(lingpet_next_skill_gauge, 2026-10-04)도 이 연출을 그대로 쓴다(사용자 "보스와 동일하게
# 스킬엠블럼을 추가"). configure() 로 배율(0.8)과 엠블럼 카탈로그(수호령 남색 판)만 바꾸고, 자리는 호출자가 정해
# draw_at() 으로 그린다. 보스 게이지는 기본값(배율 1, 보스 카탈로그) 그대로라 기하·밝기가 바뀌지 않는다.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BossSkillEmblemCatalog := preload("res://scripts/stages/common/boss_skill_emblem_catalog.gd")
const BossSkillEmblemManifest := preload("res://scripts/stages/common/boss_skill_emblem_manifest.gd")
const ScoringFeelPresentation := preload("res://scripts/effects/scoring_feel_presentation.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const INK := Color(0.06, 0.03, 0.02)
const FALLBACK_CARD_COLOR := Color(0.95, 0.42, 0.22)
# 베이크 글로우의 실제 가시 반경은 요청 반경의 약 0.55배다(impact_flare_glow_texture_visible_radius).
const GLOW_VISIBLE_RATIO := 0.55

# 판 원본(192x256 픽셀)과 매니페스트 실측 안쪽 창·고리. 판은 게임 좌표 30x40(원본의 0.15625배, 같은 3:4).
const PLATE_SOURCE_SIZE := Vector2(192.0, 256.0)
const PLATE_INNER_PX: Rect2 = BossSkillEmblemManifest.PLATE_INNER_RECT
const PLATE_RING_PX: Vector2 = BossSkillEmblemManifest.PLATE_RING_ANCHOR
const PLATE_SIZE := Vector2(30.0, 40.0)
const SYMBOL_FILL := 0.96
# 원본 픽셀 자리: 주홍 타격 표식은 오른쪽 위 구름 장식, 준비 반짝임은 왼쪽 위 구름 장식.
const HIT_MARK_PX := Vector2(165.0, 40.0)
const READY_GLINT_PX := Vector2(28.0, 44.0)
# 판의 보이는 몸(원본 알파 경계 155x238)의 반대각선. 빛무리·먹 받침·터짐 크기의 기준.
const EMBLEM_REACH := 22.0

# 자리(게임 좌표, 보스 패들 히트박스 기준). 히트박스는 상투 높이에 있고 몸은 그 아래로 70~95 내려온다
# (scoring_feel_presentation 의 발밑 띠 주석). 엠블럼은 머리 옆, 캡슐은 몸 옆으로 내려간다.
# 벽·뒤집기 판정용 반폭(판 사각 전체).
const PLATE_RADIUS := PLATE_SIZE.x * 0.5
# 히트박스(폭 100)는 몸보다 넓다. 히트박스 왼쪽 끝에서 3 바깥이면 판의 보이는 오른쪽 끝(원본 좌우 여백 18~19px 안쪽)이
# 머리 옆에 붙는다(10/03 실창 2차의 미니 카드 자리와 같은 선).
const SIDE_GAP := 3.0
const PLATE_DROP := 6.0
const CAPSULE_WIDTH := 7.0
const CAPSULE_LENGTH := 40.0
# 캡슐 머리는 고리 기준점 아래 2 에서 시작한다. 고리 바깥 아래 끝(원본 +18px = 2.8)이 캡슐 머리를 덮어 매달려 보인다.
const CAPSULE_HANG := 2.0
const WALL_MARGIN := 4.0
# 벽 쪽 뒤집기의 되돌림 여유(보스가 경계에서 서성일 때 좌우로 깜빡이지 않게).
const SIDE_HYSTERESIS := 24.0
# 1334 전장(풀블리드)은 보스 카드 레일 틀이 전장 안 왼쪽 위에 있다(10/03 1920x1080 실측: 전장 x 66~193, y 94 부터 아래).
# 왼쪽 게이지가 이 선보다 안으로 들어오면 레일과 겹치므로 오른쪽으로 넘긴다. 760 전장은 레일이 기둥(전장 밖)에 있다.
const WIDE_RAIL_CLEAR_X := 200.0

const FADE_IN_SEC := 0.25
const FADE_OUT_SEC := 0.30
# 표시 채움이 권위 채움을 따라가는 속도(1/초, 지수 접근). 레일 카드의 0.3초 채움 추종과 비슷한 느낌.
const FILL_RATE := 9.0
const SWAP_SEC := 0.24
const FIRE_SEC := 0.42
const READY_PULSE_HZ := 2.4
const CASTING_PULSE_HZ := 5.0
const FIRE_SPARKLES := 6
const HIT_MARK_SIZE := 14.0

var _scale := 1.0
# 엠블럼 카탈로그(정적 API peek_plate·peek_emblem·get_symbol_alpha_rect). null 이면 판·문양 없이 빛 띠로 그린다.
var _catalog: Script = BossSkillEmblemCatalog
var _wanted := false
var _visibility := 0.0
var _time := 0.0
var _side := -1.0
var _card_id := ""
var _plate: Texture2D = null
var _symbol: Texture2D = null
var _symbol_source := Rect2()
var _color := FALLBACK_CARD_COLOR
var _hit_trigger := false
var _trigger_intensity := 0.0
var _target_fill := 0.0
var _display_fill := 0.0
var _ready := false
var _casting := false
var _swap_age := -1.0
var _fire_age := -1.0
var _fire_symbol: Texture2D = null
var _fire_symbol_source := Rect2()
var _fire_color := FALLBACK_CARD_COLOR
var _ingest_count := 0
var _swap_count := 0
var _fire_count := 0


# 부트 프리웜: 캡슐 띠·빛 텍스처·타격 표식(GRT-003/063). 엠블럼은 전투 진입 로딩 11단계가 층마다 준비한다.
static func prewarm_assets() -> void:
	ImpactFlareTextureCache.prewarm()
	ScoringFeelPresentation.bake_capsule_texture()
	BossSkillCardHudSpec.get_trigger_marker_texture()


# 다른 게이지가 이 연출을 빌려 쓸 때(수호령 게이지). scale = 판·캡슐·빛 크기 배율, catalog = 엠블럼 카탈로그 스크립트.
func configure(scale: float, catalog: Script) -> void:
	_scale = maxf(0.1, scale)
	_catalog = catalog
	_plate = null
	_symbol = null
	_symbol_source = Rect2()


func get_scale() -> float:
	return _scale


# 게임플레이 틱마다(표본과 무관하게): 보스 자리로 좌우를 정한다.
func set_anchor(boss_pos: Vector2, _boss_size: Vector2, field_width: float) -> void:
	_side = resolve_side(boss_pos, _side, field_width)


# 표본 하나(런타임이 몇 틱마다). card_id 가 "" 이면 다음 카드가 없다. fired = 직전 카드가 방금 나갔다.
func ingest(
	card_id: String,
	fill: float,
	ready: bool,
	casting: bool,
	color: Color,
	hit_trigger: bool,
	trigger_intensity: float,
	fired: bool
) -> void:
	_ingest_count += 1
	if fired and not _card_id.is_empty():
		_fire_age = 0.0
		_fire_symbol = _symbol
		_fire_symbol_source = _symbol_source
		_fire_color = _color
		_fire_count += 1
	if card_id != _card_id:
		if not card_id.is_empty():
			# 처음 뜨는 카드는 지금 채움 그대로, 바뀐 카드는 아래에서부터 다시 차오른다.
			_display_fill = 0.0 if (not _card_id.is_empty() or fired) else clampf(fill, 0.0, 1.0)
			_swap_age = 0.0
			_swap_count += 1
		_card_id = card_id
	if card_id.is_empty():
		return
	# 카탈로그 peek 은 이미 준비된 참조만 돌려준다(로더·파일 일 없음). 매 표본 다시 보면 로딩이 늦게 끝나도 따라온다.
	if _catalog != null:
		_plate = _catalog.peek_plate()
		_symbol = _catalog.peek_emblem(card_id)
		_symbol_source = _catalog.get_symbol_alpha_rect(card_id) if _symbol != null else Rect2()
	else:
		_plate = null
		_symbol = null
		_symbol_source = Rect2()
	_target_fill = clampf(fill, 0.0, 1.0)
	_ready = ready
	_casting = casting
	_color = color
	_hit_trigger = hit_trigger
	_trigger_intensity = clampf(trigger_intensity, 0.0, 1.0)


func update(delta: float, wanted: bool) -> void:
	var step: float = maxf(0.0, delta)
	_time += step
	_wanted = wanted and not _card_id.is_empty()
	if _wanted:
		_visibility = minf(1.0, _visibility + step / FADE_IN_SEC)
	else:
		_visibility = maxf(0.0, _visibility - step / FADE_OUT_SEC)
	_display_fill += (_target_fill - _display_fill) * (1.0 - exp(-FILL_RATE * step))
	if _swap_age >= 0.0:
		_swap_age += step
		if _swap_age >= SWAP_SEC:
			_swap_age = -1.0
	if _fire_age >= 0.0:
		_fire_age += step
		if _fire_age >= FIRE_SEC:
			_fire_age = -1.0
			_fire_symbol = null
			_fire_symbol_source = Rect2()


func has_visible_work() -> bool:
	return _visibility > 0.0 or _fire_age >= 0.0


func clear() -> void:
	_wanted = false
	_visibility = 0.0
	_card_id = ""
	_plate = null
	_symbol = null
	_symbol_source = Rect2()
	_target_fill = 0.0
	_display_fill = 0.0
	_ready = false
	_casting = false
	_hit_trigger = false
	_trigger_intensity = 0.0
	_swap_age = -1.0
	_fire_age = -1.0
	_fire_symbol = null
	_fire_symbol_source = Rect2()
	_side = -1.0


func get_debug_state() -> Dictionary:
	return {
		"card_id": _card_id,
		"plate_ready": _plate != null,
		"symbol_ready": _symbol != null,
		"symbol_source": _symbol_source,
		"visibility": _visibility,
		"target_fill": _target_fill,
		"display_fill": _display_fill,
		"ready": _ready,
		"casting": _casting,
		"hit_trigger": _hit_trigger,
		"side": _side,
		"swap_active": _swap_age >= 0.0,
		"fire_active": _fire_age >= 0.0,
		"ingest_count": _ingest_count,
		"swap_count": _swap_count,
		"fire_count": _fire_count,
		"scale": _scale,
	}


# 왼쪽이 기본. 왼쪽 벽(1334 전장은 카드 레일)에 닿으면 오른쪽으로, 여유를 두고 다시 멀어지면 왼쪽으로.
static func resolve_side(boss_pos: Vector2, current_side: float, field_width: float = PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH) -> float:
	var left_limit: float = WIDE_RAIL_CLEAR_X if PlayfieldWidthPolicy.is_full_bleed(field_width) else WALL_MARGIN
	var left_edge: float = boss_pos.x - SIDE_GAP - PLATE_RADIUS
	if current_side < 0.0 and left_edge < left_limit:
		return 1.0
	if current_side > 0.0 and left_edge > left_limit + SIDE_HYSTERESIS:
		return -1.0
	return -1.0 if current_side < 0.0 else 1.0


static func emblem_center(boss_pos: Vector2, boss_size: Vector2, side: float, field_width: float) -> Vector2:
	var x: float = boss_pos.x - SIDE_GAP if side < 0.0 else boss_pos.x + boss_size.x + SIDE_GAP
	var low: float = PLATE_RADIUS + WALL_MARGIN
	x = clampf(x, low, maxf(low, field_width - PLATE_RADIUS - WALL_MARGIN))
	return Vector2(x, boss_pos.y + boss_size.y * 0.5 + PLATE_DROP)


static func plate_rect(center: Vector2, grow: float = 1.0) -> Rect2:
	var size: Vector2 = PLATE_SIZE * grow
	return Rect2(center - size * 0.5, size)


# 판 원본 픽셀 자리를 그 판 사각의 게임 좌표로.
static func plate_point(plate: Rect2, source_px: Vector2) -> Vector2:
	return plate.position + source_px * (plate.size.x / PLATE_SOURCE_SIZE.x)


static func inner_window(plate: Rect2) -> Rect2:
	var scale: float = plate.size.x / PLATE_SOURCE_SIZE.x
	return Rect2(plate.position + PLATE_INNER_PX.position * scale, PLATE_INNER_PX.size * scale)


# 문양 알파 경계(원본 사각)를 안쪽 창의 SYMBOL_FILL 에 비율 그대로 맞춘 가운데 사각.
static func symbol_rect(plate: Rect2, source: Rect2) -> Rect2:
	var window := inner_window(plate)
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		return window
	var fit: float = minf(window.size.x * SYMBOL_FILL / source.size.x, window.size.y * SYMBOL_FILL / source.size.y)
	var size: Vector2 = source.size * fit
	return Rect2(window.get_center() - size * 0.5, size)


# 캡슐은 판 고리에 매달린다(고리 기준점 아래 CAPSULE_HANG 부터 세로로). scale = configure 배율(보스 1).
static func capsule_rect(center: Vector2, scale: float = 1.0) -> Rect2:
	var ring: Vector2 = plate_point(plate_rect(center, scale), PLATE_RING_PX)
	return Rect2(Vector2(ring.x - CAPSULE_WIDTH * scale * 0.5, ring.y + CAPSULE_HANG * scale), Vector2(CAPSULE_WIDTH * scale, CAPSULE_LENGTH * scale))


# QA·씰용: 판과 캡슐을 함께 덮는 사각.
static func gauge_bounds(boss_pos: Vector2, boss_size: Vector2, side: float, field_width: float) -> Rect2:
	var center := emblem_center(boss_pos, boss_size, side, field_width)
	return gauge_bounds_at(center)


static func gauge_bounds_at(center: Vector2, scale: float = 1.0) -> Rect2:
	return plate_rect(center, scale).merge(capsule_rect(center, scale))


func get_side() -> float:
	return _side


# 플레이필드 즉시 드로우(배우 다음, 공 아래). boss_pos 는 보간된 렌더 위치. 반환 = 그린 명령 수.
func draw(canvas: CanvasItem, shake_offset: Vector2, boss_pos: Vector2, boss_size: Vector2, field_width: float) -> int:
	if canvas == null or boss_size.x <= 0.0 or not has_visible_work():
		return 0
	return draw_at(canvas, emblem_center(boss_pos, boss_size, _side, field_width) + shake_offset)


# 판 중심을 호출자가 정한다(수호령 게이지: 수호령 몸 옆). opacity = 호출자 쪽 몸의 최종 알파(수호령 페이드·전환).
func draw_at(canvas: CanvasItem, center: Vector2, opacity: float = 1.0) -> int:
	if canvas == null or not has_visible_work():
		return 0
	var body_alpha: float = clampf(opacity, 0.0, 1.0)
	if body_alpha <= 0.0:
		return 0
	var vis: float = _visibility * _visibility * (3.0 - 2.0 * _visibility) * body_alpha
	var drawn := 0
	if vis > 0.0:
		drawn += _draw_capsule(canvas, center, vis)
		drawn += _draw_emblem(canvas, center, vis)
	drawn += _draw_fire(canvas, center, body_alpha)
	return drawn


func _draw_capsule(canvas: CanvasItem, center: Vector2, vis: float) -> int:
	var band: Texture2D = ScoringFeelPresentation.peek_capsule_texture()
	if band == null:
		band = ImpactFlareTextureCache.get_glow_texture()
	if band == null:
		return 0
	var rect: Rect2 = capsule_rect(center, _scale)
	var width: float = CAPSULE_WIDTH * _scale
	var hot: float = 0.0
	if _ready or _casting:
		hot = 0.5 + 0.5 * sin(TAU * (CASTING_PULSE_HZ if _casting else READY_PULSE_HZ) * _time)
	# 먹 그림자(밝은 바닥 대비) → 빈 칸(먹빛 캡슐) → 차오른 빛(카드 색) → 밝은 심 → 차오르는 머리의 반짝임.
	_draw_band(canvas, band, Rect2(rect.position - Vector2(width * 0.8, width * 0.6), rect.size + Vector2(width * 1.6, width * 1.2)), INK, 0.22 * vis)
	_draw_band(canvas, band, Rect2(rect.position - Vector2(_scale, 0.0), rect.size + Vector2(2.0 * _scale, 0.0)), INK, 0.62 * vis)
	var drawn := 2
	var fill: float = clampf(_display_fill, 0.0, 1.0)
	if fill <= 0.002:
		return drawn
	var fill_height: float = maxf(width, rect.size.y * fill)
	var fill_rect := Rect2(Vector2(rect.position.x, rect.end.y - fill_height), Vector2(rect.size.x, fill_height))
	_draw_band(canvas, band, fill_rect, _color, (0.80 + 0.20 * hot) * vis)
	var core_width: float = rect.size.x * 0.40
	var core_rect := Rect2(Vector2(rect.get_center().x - core_width * 0.5, fill_rect.position.y + _scale), Vector2(core_width, maxf(core_width, fill_height - 2.0 * _scale)))
	_draw_band(canvas, band, core_rect, _color.lerp(Color.WHITE, 0.62), (0.70 + 0.25 * hot) * vis)
	drawn += 2
	if fill < 0.999:
		ImpactFlareTextureCache.draw_sparkle(canvas, Vector2(rect.get_center().x, fill_rect.position.y + _scale), (5.0 + 3.0 * fill) * _scale, _color.lerp(Color.WHITE, 0.7), (0.35 + 0.45 * fill) * vis)
		drawn += 1
	return drawn


func _draw_emblem(canvas: CanvasItem, center: Vector2, vis: float) -> int:
	var fill: float = clampf(_display_fill, 0.0, 1.0)
	var pulse: float = 0.0
	if _ready or _casting:
		pulse = 0.5 + 0.5 * sin(TAU * (CASTING_PULSE_HZ if _casting else READY_PULSE_HZ) * _time)
	var grow: float = 1.0
	var swap_alpha: float = 1.0
	if _swap_age >= 0.0:
		var q: float = clampf(_swap_age / SWAP_SEC, 0.0, 1.0)
		var eased: float = q * q * (3.0 - 2.0 * q)
		grow = lerpf(0.55, 1.0, eased)
		swap_alpha = eased
	var plate: Rect2 = plate_rect(center, grow * _scale)
	var reach: float = EMBLEM_REACH * grow * _scale
	var alpha: float = vis * swap_alpha
	# 먹 받침 → 카드 색 빛무리(준비면 맥박) → 판 → 문양 → 타격 표식.
	ImpactFlareTextureCache.draw_glow(canvas, center, reach * 1.25 / GLOW_VISIBLE_RATIO, INK, 0.42 * alpha)
	var halo_alpha: float = 0.20 * fill
	var halo_radius: float = reach * 1.1
	if _ready or _casting:
		# 판 반대각선보다 충분히 커야 판 둘레로 빛이 보인다(10/03 실창 2차: 1.3배는 카드 뒤에 거의 숨었다).
		halo_alpha = 0.55 + 0.25 * pulse
		halo_radius = reach * (1.75 + 0.30 * pulse)
	ImpactFlareTextureCache.draw_glow(canvas, center, halo_radius / GLOW_VISIBLE_RATIO, _color, halo_alpha * alpha)
	var drawn := 2
	# 충전 중에는 판과 문양이 조금 어둡고(문양을 더) 찰수록 밝아진다. 준비·시전은 원래 밝기 위로 맥박.
	var plate_light: float = lerpf(0.72, 0.92, fill)
	var symbol_light: float = lerpf(0.62, 0.95, fill)
	if _casting:
		plate_light = 1.08 + 0.10 * pulse
		symbol_light = 1.10 + 0.10 * pulse
	elif _ready:
		plate_light = 1.0 + 0.08 * pulse
		symbol_light = 1.0 + 0.14 * pulse
	if _plate != null:
		canvas.draw_texture_rect(_plate, plate, false, Color(plate_light, plate_light, plate_light, alpha))
		drawn += 1
		if _symbol != null:
			canvas.draw_texture_rect_region(_symbol, symbol_rect(plate, _symbol_source), _symbol_source, Color(symbol_light, symbol_light, symbol_light, alpha))
		else:
			# 문양이 없는 카드: 판 안쪽 창에 카드 색 빛.
			var window: Rect2 = inner_window(plate)
			ImpactFlareTextureCache.draw_glow(canvas, window.get_center(), window.size.x * 0.5 / GLOW_VISIBLE_RATIO, _color.lerp(Color.WHITE, 0.35), 0.75 * alpha * maxf(0.45, fill))
		drawn += 1
	else:
		# 판을 받기 전: 카드 색 빛(캡슐과 같은 띠를 판의 보이는 몸 크기로).
		var band: Texture2D = ScoringFeelPresentation.peek_capsule_texture()
		var body := Rect2(center - PLATE_SIZE * (grow * _scale) * 0.4, PLATE_SIZE * (grow * _scale) * 0.8)
		if band != null:
			_draw_band(canvas, band, body, _color.lerp(Color.WHITE, 0.25), 0.80 * alpha * maxf(0.5, fill))
		else:
			ImpactFlareTextureCache.draw_glow(canvas, center, body.size.x * 0.5 / GLOW_VISIBLE_RATIO, _color.lerp(Color.WHITE, 0.35), 0.75 * alpha * maxf(0.45, fill))
		drawn += 1
	if _hit_trigger and _trigger_intensity > 0.0:
		var mark: Texture2D = BossSkillCardHudSpec.get_trigger_marker_texture()
		if mark != null:
			var mark_center: Vector2 = plate_point(plate, HIT_MARK_PX)
			var mark_size: float = HIT_MARK_SIZE * grow * _scale
			canvas.draw_texture_rect(mark, Rect2(mark_center - Vector2(mark_size, mark_size) * 0.5, Vector2(mark_size, mark_size)), false, Color(1.0, 1.0, 1.0, _trigger_intensity * alpha))
			drawn += 1
	if _ready and not _casting:
		ImpactFlareTextureCache.draw_sparkle(canvas, plate_point(plate, READY_GLINT_PX), (6.0 + 4.0 * pulse) * _scale, Color.WHITE, (0.35 + 0.45 * pulse) * alpha)
		drawn += 1
	return drawn


# 나간 카드: 그 문양이 카드 색 빛으로 터지며 판 밖으로 커져 사라진다. 판은 다음 엠블럼이 쓴다.
func _draw_fire(canvas: CanvasItem, center: Vector2, opacity: float) -> int:
	if _fire_age < 0.0:
		return 0
	var p: float = clampf(_fire_age / FIRE_SEC, 0.0, 1.0)
	var fade: float = pow(1.0 - p, 1.5) * opacity
	if fade <= 0.01:
		return 0
	var drawn := 0
	var reach: float = PLATE_SIZE.y * 0.45 * _scale
	ImpactFlareTextureCache.draw_glow(canvas, center, reach * (1.4 + 1.4 * p) / GLOW_VISIBLE_RATIO, _fire_color, 0.70 * fade)
	ImpactFlareTextureCache.draw_burst(canvas, center, reach * (1.2 + 1.6 * p), _fire_color.lerp(Color.WHITE, 0.55), 0.75 * fade)
	drawn += 2
	if _fire_symbol != null:
		var burst_plate: Rect2 = plate_rect(center, (1.0 + 0.8 * p) * _scale)
		canvas.draw_texture_rect_region(_fire_symbol, symbol_rect(burst_plate, _fire_symbol_source), _fire_symbol_source, Color(1.25, 1.25, 1.25, fade))
		drawn += 1
	for index in range(FIRE_SPARKLES):
		var angle: float = TAU * float(index) / float(FIRE_SPARKLES) + 0.5
		var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * reach * (0.9 + 1.7 * p)
		ImpactFlareTextureCache.draw_sparkle(canvas, point, 8.0 * (1.0 - 0.5 * p) * _scale, _fire_color.lerp(Color.WHITE, 0.6), 0.9 * fade)
		drawn += 1
	return drawn


static func _draw_band(canvas: CanvasItem, band: Texture2D, rect: Rect2, color: Color, alpha: float) -> void:
	if alpha <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	# 가로로 구운 캡슐을 세로로 세운다(transpose: 둥근 끝이 위·아래). Godot 의 transpose 는 사각형의 가로·세로도
	# 맞바꾸므로(10/03 실창 1차: 세로 캡슐이 가로로 그려졌다) 미리 바꿔 넘긴다.
	canvas.draw_texture_rect(band, Rect2(rect.position, Vector2(rect.size.y, rect.size.x)), false, Color(color.r, color.g, color.b, alpha), true)
