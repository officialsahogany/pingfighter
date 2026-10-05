extends RefCounted

# Last-known live boss geometry for Stage 7 Akamu Rigo.
#
# Update, gameplay-freeze, collision, Awakening, and Superspeed consumers all
# share this snapshot so missing or transitional contexts keep one fallback
# contract. The snapshot is data-only and performs no scene mutation.

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const DEFAULT_BOSS_POS := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH * 0.5 - 50.0, WidthPolicy.DEFAULT_BOSS_LANE_Y)
const DEFAULT_BOSS_SIZE := Vector2(100.0, 40.0)
const MIN_VISUAL_SCALE := 0.2
const MAX_VISUAL_SCALE := 1.0
# 묵선 몸 그림 사각형(시트 여백을 뺀 몸 셀)과 히트박스 중심에서 몸 중심까지의 아래 오프셋.
# 보스 스프라이트·각성 고리와 바람 방어막(그림·충돌·폭발 입자)이 body_center() 하나를 같이 쓴다.
# 2026-10-05: 와이드에서 몸만 내려 그리고 방어막은 히트박스 중심에 남아 머리 높이(44px 위)에 떠 있었다.
const BODY_DRAW_SIZE := Vector2(128.0, 128.0)
const BODY_CENTER_Y_OFFSET := 12.0

var boss_pos := DEFAULT_BOSS_POS
var boss_size := DEFAULT_BOSS_SIZE
var visual_scale := MAX_VISUAL_SCALE
var hitbox_height := DEFAULT_BOSS_SIZE.y
var field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH


static func default_position(context: Dictionary) -> Vector2:
	var width := float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	var size: Vector2 = context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), 40.0))
	return Vector2((width - size.x) * 0.5, WidthPolicy.get_boss_lane_y(width))


# 보스 몸 그림 중심. 와이드(풀블리드)는 몸 사각형 위 끝이 보스 열 아래에 오도록 내려 그린다(PW-9).
# 흔들림은 그 클램프 앞에 더한다(스프라이트의 기존 동작 그대로).
static func body_center(
	pos: Vector2,
	size: Vector2,
	hitbox_h: float,
	width: float,
	scale: float,
	shake_offset: Vector2 = Vector2.ZERO
) -> Vector2:
	var draw_height: float = BODY_DRAW_SIZE.y * clampf(scale, MIN_VISUAL_SCALE, MAX_VISUAL_SCALE)
	var center := pos + Vector2(size.x * 0.5, hitbox_h * 0.5 + BODY_CENTER_Y_OFFSET) + shake_offset
	if WidthPolicy.is_full_bleed(width):
		center.y = maxf(center.y, WidthPolicy.get_boss_lane_y(width) + draw_height * 0.5)
	return center


func reset() -> void:
	boss_pos = DEFAULT_BOSS_POS
	boss_size = DEFAULT_BOSS_SIZE
	visual_scale = MAX_VISUAL_SCALE
	hitbox_height = DEFAULT_BOSS_SIZE.y
	field_width = WidthPolicy.DEFAULT_PLAYFIELD_WIDTH


func sync(context: Dictionary) -> void:
	boss_pos = resolve_position(context)
	boss_size = resolve_size(context)
	visual_scale = clampf(
		float(context.get("boss_paddle_shrink_scale", visual_scale)),
		MIN_VISUAL_SCALE,
		MAX_VISUAL_SCALE
	)
	hitbox_height = float(context.get("boss_hitbox_height", boss_size.y))
	field_width = float(context.get("width", field_width))


func set_snapshot(next_boss_pos: Vector2, next_boss_size: Vector2) -> void:
	boss_pos = next_boss_pos
	boss_size = next_boss_size
	hitbox_height = next_boss_size.y


# 마지막 스냅숏 기준 몸 그림 중심. at_boss_pos 로 구름·극정호신 같은 연출 위치를 넘긴다.
func get_body_center(at_boss_pos: Vector2) -> Vector2:
	return body_center(at_boss_pos, boss_size, hitbox_height, field_width, visual_scale)


# 공 경로처럼 키가 덜 실린 컨텍스트도 받는다. 없는 키는 마지막 스냅숏 값을 쓴다.
func resolve_body_center(context: Dictionary) -> Vector2:
	var size := resolve_size(context)
	return body_center(
		resolve_position(context),
		size,
		float(context.get("boss_hitbox_height", size.y)),
		float(context.get("width", field_width)),
		float(context.get("boss_paddle_shrink_scale", visual_scale))
	)


func resolve_position(context: Dictionary) -> Vector2:
	return _as_vector2(context.get("boss_pos", boss_pos), boss_pos)


func resolve_size(context: Dictionary) -> Vector2:
	var legacy_size := Vector2(
		float(context.get("boss_paddle_width", boss_size.x)),
		float(context.get("boss_hitbox_height", boss_size.y))
	)
	return _as_vector2(context.get("boss_paddle_size", legacy_size), boss_size)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
