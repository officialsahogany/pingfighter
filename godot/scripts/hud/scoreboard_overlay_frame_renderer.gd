extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const SCROLL_TEXTURE_PATH := "res://assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v1.png"
const TRANSFORM_SCROLL_TEXTURE_PATH := "res://assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v2.png"
const SCROLL_PREWARM_TEXTURE_COUNT := 2
# Measured on the 1601x897 v2 bitmap. Inner paper excludes all six knot tips.
const SCORE_WINDOW_RATIO := Rect2(407.0 / 1601.0, 281.0 / 897.0, 787.0 / 1601.0, 346.0 / 897.0)
const SCORE_WINDOW_INNER_RATIO := Rect2(414.0 / 1601.0, 324.0 / 897.0, 773.0 / 1601.0, 263.0 / 897.0)
const SCORE_HALF_MARGIN := 0.02
const SCORE_HALF_GAP := 0.03
const SCROLL_SHADOW_COLOR := Color(0.015, 0.010, 0.018, 0.42)
const FALLBACK_PAPER_COLOR := Color(0.91, 0.82, 0.64, 1.0)
const FALLBACK_INK_COLOR := Color(0.11, 0.07, 0.04, 1.0)

var _scroll_texture: Texture2D = null
var _transform_scroll_texture: Texture2D = null


static func get_score_window_rect(board_rect: Rect2) -> Rect2:
	return Rect2(board_rect.position + board_rect.size * SCORE_WINDOW_RATIO.position,
		board_rect.size * SCORE_WINDOW_RATIO.size)


static func get_score_window_inner_rect(board_rect: Rect2) -> Rect2:
	return Rect2(board_rect.position + board_rect.size * SCORE_WINDOW_INNER_RATIO.position,
		board_rect.size * SCORE_WINDOW_INNER_RATIO.size)


static func get_score_half_rect(board_rect: Rect2, boss_side: bool) -> Rect2:
	var inner := get_score_window_inner_rect(board_rect)
	var gap := inner.size.x * SCORE_HALF_GAP
	var margin := inner.size.x * SCORE_HALF_MARGIN
	var width := (inner.size.x - gap) * 0.5 - margin
	var x := inner.get_center().x + gap * 0.5 if boss_side else inner.position.x + margin
	return Rect2(Vector2(x, inner.position.y), Vector2(width, inner.size.y))


func _init() -> void:
	# ScoreboardRenderer is created by the battle boot warmup plan, so this
	# synchronous cache fill happens before the first visible round result.
	_scroll_texture = ProjectResourceLoader.load_texture(
		SCROLL_TEXTURE_PATH,
		"Round-result Hwangyeokjeon scroll texture is missing: %s",
		"Failed to load round-result Hwangyeokjeon scroll texture: %s"
	)
	_transform_scroll_texture = ProjectResourceLoader.load_texture(
		TRANSFORM_SCROLL_TEXTURE_PATH,
		"Ember transform Hwangyeokjeon scroll texture is missing: %s",
		"Failed to load Ember transform Hwangyeokjeon scroll texture: %s"
	)


func draw(canvas: Node2D, rect: Rect2, alpha: float, ember_transform: bool = false) -> void:
	if canvas == null or rect.size.x <= 2.0 or rect.size.y <= 2.0 or alpha <= 0.001:
		return

	var draw_alpha: float = clamp(alpha, 0.0, 1.0)
	_draw_scroll_shadow(canvas, rect, draw_alpha)
	var texture := get_scroll_texture(ember_transform)
	if texture != null:
		canvas.draw_texture_rect(
			texture,
			rect,
			false,
			Color(1.0, 1.0, 1.0, draw_alpha)
		)
		return

	_draw_fallback_scroll(canvas, rect, draw_alpha)


func get_scroll_texture(ember_transform: bool = false) -> Texture2D:
	return _transform_scroll_texture if ember_transform else _scroll_texture


func _draw_scroll_shadow(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var shadow_rect := Rect2(
		rect.position + Vector2(8.0, 11.0),
		rect.size + Vector2(2.0, 2.0)
	).grow(7.0)
	canvas.draw_rect(
		shadow_rect,
		Color(
			SCROLL_SHADOW_COLOR.r,
			SCROLL_SHADOW_COLOR.g,
			SCROLL_SHADOW_COLOR.b,
			SCROLL_SHADOW_COLOR.a * alpha
		),
		true
	)


func _draw_fallback_scroll(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	var paper_rect := rect.grow(-rect.size.y * 0.07)
	canvas.draw_rect(
		paper_rect,
		Color(FALLBACK_PAPER_COLOR.r, FALLBACK_PAPER_COLOR.g, FALLBACK_PAPER_COLOR.b, alpha)
	)
	canvas.draw_rect(
		paper_rect,
		Color(FALLBACK_INK_COLOR.r, FALLBACK_INK_COLOR.g, FALLBACK_INK_COLOR.b, alpha),
		false,
		3.0
	)
	var roll_radius: float = max(5.0, rect.size.y * 0.055)
	for roll_x in [paper_rect.position.x, paper_rect.end.x]:
		canvas.draw_line(
			Vector2(roll_x, rect.position.y + roll_radius),
			Vector2(roll_x, rect.end.y - roll_radius),
			Color(FALLBACK_INK_COLOR.r, FALLBACK_INK_COLOR.g, FALLBACK_INK_COLOR.b, alpha),
			roll_radius * 1.4
		)
