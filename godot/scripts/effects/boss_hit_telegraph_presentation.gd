extends RefCounted

# 보스 적중 예고 연출 (득점의 손맛 실험 B6, 2026-09-29).
#
# 왜: 타격 발동 보스 카드 19장 중 발동 직전에 몸으로 알리는 카드는 두 장뿐이다(산적 방망이강타 준비 자세,
# 묵현 경화타 거울 도장). 나머지는 받아친 뒤에야 무엇이 오는지 보인다. 준비된 타격 카드가 이번 반환에 걸릴 때,
# 공이 보스에 닿기 직전 보스 곁에 카드 레일과 같은 주홍 표식을 띄워 "이 공을 받으면 카드가 나간다"를 읽게 한다.
#
# 그리기: 카드 레일이 쓰는 구운 표식(BossSkillCardHudSpec.get_trigger_marker_texture, 64px) 한 장과
# ImpactFlareTextureCache 빛무리만 쓴다. 선(stroke) 없음, 새 셰이더·새 텍스처 없음, 난수 없음.
# 켜짐·꺼짐은 게임플레이 쪽(boss_hit_telegraph_state)이 매 틱 알려 주고, 여기서는 보이는 정도만 부드럽게 따라간다.

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const CINNABAR := Color(0.95, 0.29, 0.16)
const INK := Color(0.07, 0.03, 0.02)
# 글로우 텍스처는 반지름의 55% 까지만 눈에 보인다(impact_flare_texture_cache 계약).
const GLOW_VISIBLE_RATIO := 0.55

const MARK_SIZE := 52.0
const MARK_SIZE_START_RATIO := 0.7
const MARK_RISE_PX := 12.0
const HALO_RADIUS := 40.0
const SOOT_RADIUS := 52.0
const SOOT_ALPHA := 0.42
# 보스 머리 바로 옆. 히트박스는 상투 높이이고 폭(보통 100)이 머리보다 훨씬 넓어서, 히트박스 끝에 두면 표식이
# 머리에서 떨어진 별처럼 뜬다(9/29 4K 실창: 달지 머리 오른쪽 위 돌담 위). 폭의 0.32배 옆, 중심보다 14 아래.
const HEAD_SIDE_RATIO := 0.32
const HEAD_DROP := 14.0
const WALL_MARGIN := 24.0
const FADE_IN_SEC := 0.10
const FADE_OUT_SEC := 0.16
const PULSE_HZ := 6.0

var _visibility := 0.0
var _armed := false
var _side := 1.0
var _approach := 0.0
var _time := 0.0
var _arm_count := 0


# 부트 프리웜(scoring_feel_runtime.prewarm_assets_step). 표식은 카드 레일 스크립트가 로드될 때 이미 구워지지만,
# 실험이 켜진 빌드에서 첫 예고 프레임이 굽기·글로우 생성을 떠안지 않게 여기서 한 번 더 닿는다(GRT-003/063).
static func prewarm_assets() -> void:
	BossSkillCardHudSpec.get_trigger_marker_texture()
	ImpactFlareTextureCache.prewarm()


# 게임플레이 틱마다. approach = 0(창 입구) → 1(접촉), side = 공이 닿을 쪽(보스 중심 기준 부호).
func set_armed(armed: bool, approach: float = 0.0, side: float = 1.0) -> void:
	if armed and not _armed:
		_arm_count += 1
		_time = 0.0
	_armed = armed
	if armed:
		_approach = clampf(approach, 0.0, 1.0)
		_side = -1.0 if side < 0.0 else 1.0


func update(delta: float) -> void:
	var step: float = maxf(0.0, delta)
	_time += step
	if _armed:
		_visibility = minf(1.0, _visibility + step / FADE_IN_SEC)
	else:
		_visibility = maxf(0.0, _visibility - step / FADE_OUT_SEC)


func has_visible_work() -> bool:
	return _visibility > 0.0


func clear() -> void:
	_visibility = 0.0
	_armed = false
	_approach = 0.0
	_time = 0.0


func get_debug_state() -> Dictionary:
	return {
		"armed": _armed,
		"visibility": _visibility,
		"approach": _approach,
		"side": _side,
		"arm_count": _arm_count,
	}


# 표식 중심(떠오르기 전). 벽에 붙은 보스면 반대쪽으로 넘겨 전장 밖으로 나가지 않게 한다.
static func mark_center(boss_pos: Vector2, boss_size: Vector2, side: float, field_width: float) -> Vector2:
	var center_x: float = boss_pos.x + boss_size.x * 0.5
	var reach: float = boss_size.x * HEAD_SIDE_RATIO
	var x: float = center_x + side * reach
	if x < WALL_MARGIN or x > field_width - WALL_MARGIN:
		x = center_x - side * reach
	x = clampf(x, WALL_MARGIN, maxf(WALL_MARGIN, field_width - WALL_MARGIN))
	return Vector2(x, boss_pos.y + boss_size.y * 0.5 + HEAD_DROP)


func draw(canvas: CanvasItem, shake_offset: Vector2, boss_pos: Vector2, boss_size: Vector2, field_width: float) -> int:
	if canvas == null or _visibility <= 0.0 or boss_size.x <= 0.0:
		return 0
	var texture: Texture2D = BossSkillCardHudSpec.get_trigger_marker_texture()
	if texture == null:
		return 0
	var eased: float = _visibility * _visibility * (3.0 - 2.0 * _visibility)
	var center: Vector2 = mark_center(boss_pos, boss_size, _side, field_width) + shake_offset
	center.y -= MARK_RISE_PX * eased
	var pulse: float = 0.5 + 0.5 * sin(_time * TAU * PULSE_HZ)
	var heat: float = 0.55 + 0.45 * _approach
	# 먹빛 받침이 밝은 배경에서도 주홍을 띄우고, 그 위 주홍 빛무리와 레일과 같은 구운 표식.
	ImpactFlareTextureCache.draw_glow(canvas, center, SOOT_RADIUS / GLOW_VISIBLE_RATIO, INK, SOOT_ALPHA * eased)
	ImpactFlareTextureCache.draw_glow(
		canvas,
		center,
		HALO_RADIUS * (0.9 + 0.2 * pulse) / GLOW_VISIBLE_RATIO,
		CINNABAR,
		(0.42 + 0.28 * heat) * eased
	)
	var size: float = MARK_SIZE * lerpf(MARK_SIZE_START_RATIO, 1.0, eased) * (1.0 + 0.06 * pulse * heat)
	canvas.draw_texture_rect(texture, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(1.0, 1.0, 1.0, eased))
	return 3
