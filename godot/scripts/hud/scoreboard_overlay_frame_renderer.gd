extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const SCROLL_TEXTURE_PATH := "res://assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v1.png"
const SCROLL_SHADOW_COLOR := Color(0.015, 0.010, 0.018, 0.42)
const FALLBACK_PAPER_COLOR := Color(0.91, 0.82, 0.64, 1.0)
const FALLBACK_INK_COLOR := Color(0.11, 0.07, 0.04, 1.0)

var _scroll_texture: Texture2D = null


func _init() -> void:
	# ScoreboardRenderer is created by the battle boot warmup plan, so this
	# synchronous cache fill happens before the first visible round result.
	_scroll_texture = ProjectResourceLoader.load_texture(
		SCROLL_TEXTURE_PATH,
		"Round-result Hwangyeokjeon scroll texture is missing: %s",
		"Failed to load round-result Hwangyeokjeon scroll texture: %s"
	)


func draw(canvas: Node2D, rect: Rect2, alpha: float) -> void:
	if canvas == null or rect.size.x <= 2.0 or rect.size.y <= 2.0 or alpha <= 0.001:
		return

	var draw_alpha: float = clamp(alpha, 0.0, 1.0)
	_draw_scroll_shadow(canvas, rect, draw_alpha)
	if _scroll_texture != null:
		canvas.draw_texture_rect(
			_scroll_texture,
			rect,
			false,
			Color(1.0, 1.0, 1.0, draw_alpha)
		)
		return

	_draw_fallback_scroll(canvas, rect, draw_alpha)


func get_scroll_texture() -> Texture2D:
	return _scroll_texture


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
