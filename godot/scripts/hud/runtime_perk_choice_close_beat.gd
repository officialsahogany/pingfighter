extends RefCounted

# 무공 선택 닫힘 여운 (화면 전환 연출 조사 2026-09-23 §5-1 "무공 선택 닫힘").
#
# 전투 중 무공 카드를 고르면 확정 프레임에 모달 전체(판, 제목, 카드 3장)가 한 번에 사라지고,
# 패들 위에서는 무혼 흡수(0.7초)만 따로 돌았다. 고른 카드와 흡수가 이어져 보이지 않았다.
# 이제 확정 순간 판과 좌우 명패는 0.24초에 걸쳐 걷히고, 고른 카드는 탑 보상 카드 흡수와 같은
# 어휘로(살짝 들렸다가 곡선을 그리며 줄어든다) 패들로 날아가 무혼 흡수의 도착 섬광에 맞춰 스민다.
#
# 게임 계약은 그대로다. 무공은 클릭 프레임에 적용되고 모달도 그 프레임에 닫힌다(다음 선택 연쇄,
# 재개 안전, 쿨타임 재개 순서 불변). 이 여운은 닫힌 뒤 이미 0.7초 동안 전장 위에 그려지던 흡수
# 창을 타는 표시 전용 겹이다. 흡수가 시작되지 않는 닫힘(다음 선택 연쇄, 해금 쇼케이스, 교체
# 대기, 비행 해금)에는 실리지 않는다.
#
# 그리기: 카드는 카드 렌더러의 _draw_card 를 원점 중심 사각형으로 불러 캔버스 변환으로 옮기고
# 줄인다(글자까지 같이 줄어든다). HUD 패스는 항등 변환 위라 그리고 나서 항등으로 되돌린다.
# 고르지 않은 카드는 알파 없이 모양으로 물러난다(가라앉으며 점으로 접힘). 빛 텍스처는 스크립트
# 적재 때 한 번 굽는다(그리기 중 생성 없음, GRT-003).

const RuntimePerkStarpointAbsorption := preload(
	"res://scripts/characters/runtime_perk_starpoint_absorption.gd"
)

const BACKDROP_FADE_SEC := 0.24
# 들림 구간과 날아감 구간. 들림 높이와 배율, 끝 배율은 탑 보상 카드 흡수와 같은 값이다.
const LIFT_SEC := 0.10
const LIFT_PX := 30.0
const LIFT_SCALE := 1.055
const END_SCALE := 0.12
# 무혼 흡수(0.7초)가 도착 섬광을 여는 순간(진행 85%)에 카드가 패들에 닿는다.
const ARRIVAL_SEC := RuntimePerkStarpointAbsorption.DURATION * 0.85
# 곡선의 옆 휨과 위 휨(탑 보상 카드 흡수와 같은 모양).
const CURVE_SIDE_PX := 52.0
const CURVE_RISE_PX := 66.0
# 받아 드는 빛. 확정 프레임에 고른 카드 위에서 가장 밝고 0.18초에 걷힌다. 열린 모달의 호버 카드 면
# (능력치 표)과 날아가는 카드 면(메달리온)이 다른데, 그 바뀌는 순간을 이 빛이 덮는다(선이 아니라
# 가운데가 찬 빛).
const FLASH_COLOR := Color(1.0, 0.92, 0.72)
const FLASH_PEAK_ALPHA := 0.85
const FLASH_END_SEC := 0.18
const FLASH_SIZE_RATIO := 1.25
const GLOW_TEXTURE_SIZE := 64
# 고르지 않은 카드는 0.16초 동안 가라앉으며 점으로 접힌다.
const DISMISS_SEC := 0.16
const DISMISS_DROP_PX := 18.0
const DISMISS_END_SCALE := 0.05

static var _glow_texture: Texture2D = _bake_glow_texture()
static var _last_draw_serial := 0
static var _last_card_scale := 0.0
static var _last_card_center := Vector2.ZERO
static var _last_backdrop_alpha := 0.0
static var _last_dismissed_count := 0


static func backdrop_alpha(age: float) -> float:
	return 1.0 - smoothstep(0.0, BACKDROP_FADE_SEC, maxf(0.0, age))


static func is_card_in_flight(age: float) -> bool:
	return age >= 0.0 and age < ARRIVAL_SEC


static func card_scale(age: float) -> float:
	if age < LIFT_SEC:
		return lerpf(1.0, LIFT_SCALE, _ease_out_cubic(age / LIFT_SEC))
	return lerpf(LIFT_SCALE, END_SCALE, _ease_in_out_cubic(_flight_t(age)))


static func card_center(source_rect: Rect2, target: Vector2, age: float) -> Vector2:
	var source := source_rect.get_center()
	var lifted := source + Vector2(0.0, -LIFT_PX)
	if age < LIFT_SEC:
		return source.lerp(lifted, _ease_out_cubic(age / LIFT_SEC))
	var eased := _ease_in_out_cubic(_flight_t(age))
	var side := -1.0 if source.x > target.x else 1.0
	var control := (lifted + target) * 0.5 + Vector2(side * CURVE_SIDE_PX, -CURVE_RISE_PX)
	var inverse := 1.0 - eased
	return lifted * inverse * inverse + control * 2.0 * inverse * eased + target * eased * eased


static func flash_alpha(age: float) -> float:
	if age < 0.0 or age >= FLASH_END_SEC:
		return 0.0
	var remaining := 1.0 - age / FLASH_END_SEC
	return FLASH_PEAK_ALPHA * remaining * remaining


static func is_dismissing(age: float) -> bool:
	return age >= 0.0 and age < DISMISS_SEC


static func dismiss_scale(age: float) -> float:
	return lerpf(1.0, DISMISS_END_SCALE, _ease_in_cubic(age / DISMISS_SEC))


static func dismiss_drop(age: float) -> float:
	return DISMISS_DROP_PX * _ease_in_cubic(age / DISMISS_SEC)


# 여운이 실린 활성 흡수 효과(복사 없음). 없으면 빈 dict.
static func get_effect(runtime_state: Object) -> Dictionary:
	return RuntimePerkStarpointAbsorption.get_choice_close_effect_from_runtime_state(runtime_state)


# 판과 명패는 호출자(오버레이 렌더러)가 backdrop_alpha 로 그린다. 여기서는 물러나는 두 카드,
# 날아가는 고른 카드, 그 위의 받아 드는 빛을 그린다. 흡수 목표가 아직 풀리지 않은 첫 프레임은
# 화면 아래 가운데로 향한다.
static func draw_card_flight(
	canvas: CanvasItem,
	view_size: Vector2,
	effect: Dictionary,
	cards: Object,
	icon_renderer: Object
) -> void:
	if canvas == null or effect.is_empty():
		return
	var close: Dictionary = effect.get(RuntimePerkStarpointAbsorption.CHOICE_CLOSE_KEY, {})
	var source_rect: Rect2 = close.get("card_rect", Rect2())
	var choice: Dictionary = close.get("choice", {})
	if not source_rect.has_area() or choice.is_empty():
		return
	var age := maxf(0.0, float(effect.get("age", 0.0)))
	var card_time := float(close.get("animation_time", 0.0)) + age
	_last_draw_serial += 1
	_last_backdrop_alpha = backdrop_alpha(age)
	_last_card_scale = 0.0
	_last_dismissed_count = 0
	if cards == null or not cards.has_method("_draw_card"):
		return
	if is_dismissing(age):
		var shrink := dismiss_scale(age)
		var drop := dismiss_drop(age)
		for other_value in (close.get("others", []) as Array):
			var other: Dictionary = other_value
			var other_rect: Rect2 = other.get("card_rect", Rect2())
			var other_choice: Dictionary = other.get("choice", {})
			if not other_rect.has_area() or other_choice.is_empty():
				continue
			_draw_card_at(
				canvas, cards, other_choice, other_rect,
				other_rect.get_center() + Vector2(0.0, drop), shrink,
				false, 0.0, int(other.get("paper_variant", 0)), card_time, icon_renderer
			)
			_last_dismissed_count += 1
	if not is_card_in_flight(age):
		return
	var target: Vector2 = effect.get("target_pos", Vector2.ZERO)
	if target == Vector2.ZERO:
		target = Vector2(view_size.x * 0.5, view_size.y * 0.92)
	var center := card_center(source_rect, target, age)
	var scale_factor := card_scale(age)
	_last_card_center = center
	_last_card_scale = scale_factor
	_draw_card_at(
		canvas, cards, choice, source_rect, center, scale_factor,
		true, 1.0, int(close.get("paper_variant", 0)), card_time, icon_renderer
	)
	var flash := flash_alpha(age)
	if flash > 0.001 and _glow_texture != null:
		var flash_size := source_rect.size * scale_factor * FLASH_SIZE_RATIO
		canvas.draw_texture_rect(
			_glow_texture,
			Rect2(center - flash_size * 0.5, flash_size),
			false,
			Color(FLASH_COLOR, flash)
		)


static func get_last_draw_receipt() -> Dictionary:
	return {
		"serial": _last_draw_serial,
		"card_scale": _last_card_scale,
		"card_center": _last_card_center,
		"backdrop_alpha": _last_backdrop_alpha,
		"dismissed_count": _last_dismissed_count,
	}


static func _draw_card_at(
	canvas: CanvasItem,
	cards: Object,
	choice: Dictionary,
	rect: Rect2,
	center: Vector2,
	scale_factor: float,
	selected: bool,
	selection_blend: float,
	paper_variant: int,
	card_time: float,
	icon_renderer: Object
) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(scale_factor, scale_factor))
	# 인자 8개로 부른다. 커밋된 _draw_card 는 8인자이고, 작업 중인 다른 레인이 9번째(full_card_hover,
	# 기본값 false)를 붙이는 중이다. 8인자는 두 서명 모두에 맞는다(동적 호출 인자 수 트랩 GRT-048).
	cards.call(
		"_draw_card",
		canvas,
		choice,
		Rect2(-rect.size * 0.5, rect.size),
		selected,
		card_time,
		icon_renderer,
		selection_blend,
		paper_variant
	)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _flight_t(age: float) -> float:
	return clampf((age - LIFT_SEC) / maxf(0.001, ARRIVAL_SEC - LIFT_SEC), 0.0, 1.0)


static func _ease_out_cubic(t: float) -> float:
	var inverse := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inverse * inverse * inverse


static func _ease_in_cubic(t: float) -> float:
	var clamped := clampf(t, 0.0, 1.0)
	return clamped * clamped * clamped


static func _ease_in_out_cubic(t: float) -> float:
	var clamped := clampf(t, 0.0, 1.0)
	if clamped < 0.5:
		return 4.0 * clamped * clamped * clamped
	var f := -2.0 * clamped + 2.0
	return 1.0 - f * f * f * 0.5


static func _bake_glow_texture() -> Texture2D:
	var image := Image.create(GLOW_TEXTURE_SIZE, GLOW_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var center := Vector2(GLOW_TEXTURE_SIZE - 1, GLOW_TEXTURE_SIZE - 1) * 0.5
	var radius := float(GLOW_TEXTURE_SIZE) * 0.5
	for y in range(GLOW_TEXTURE_SIZE):
		for x in range(GLOW_TEXTURE_SIZE):
			var falloff := 1.0 - clampf(Vector2(x, y).distance_to(center) / radius, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, falloff * falloff * (3.0 - 2.0 * falloff)))
	return ImageTexture.create_from_image(image)
