extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage4/stage4_biyeon_assets.gd")
const State := preload("res://scripts/stages/stage4/stage4_biyeon_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync_state() resizes the clip to the context width so the
# wide (1334) field is fully covered instead of being cut at 760.
const FIELD_SIZE := Vector2(760.0, 750.0)

class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO
	var field_width := 760.0

	func _draw() -> void:
		var clock := float(state.get("clock_sec", 0.0))
		var frame := int(clock * 16.0) % 16
		var remaining := float(state.get("wind_remaining", 0.0))
		if remaining > 0.0:
			var warning := remaining > 3.0
			var opacity := 0.28 + (4.0 - remaining) * 0.2 if warning else 0.72
			# Only FX direction is reflected. Character sheets are never flipped.
			var direction := int(state.get("wind_direction", 1))
			# 횡풍은 전장 전폭을 덮는다(충돌은 x 제한이 없으므로 그림도 같은 폭).
			draw_set_transform(Vector2(field_width * 0.5, 350.0) + shake, 0.0, Vector2(float(direction), 1.0))
			_stamp("wind", Rect2(-field_width * 0.5, -46.0, field_width, 92.0), frame, opacity)
			draw_set_transform(Vector2.ZERO)
		if float(state.get("blades_warning", 0.0)) > 0.0:
			var origin: Vector2 = state.get("blade_origin", Vector2.ZERO)
			var target: Vector2 = state.get("blade_target", Vector2.ZERO)
			var heading := (target - origin).normalized()
			for offset in [-17.0, 0.0, 17.0]:
				var velocity := heading.rotated(deg_to_rad(float(offset)))
				_blade(origin + velocity * 65.0, velocity, frame, 0.4)
		for blade: Dictionary in state.get("blades", []):
			_blade(blade["pos"], blade["velocity"], frame, 1.0)
		for flash: Dictionary in state.get("flashes", []):
			var pos: Vector2 = flash["pos"]
			_stamp("wind", Rect2(pos + shake - Vector2(40.0, 16.0), Vector2(80.0, 32.0)), frame, float(flash["remaining"]) / 0.25)

	func _blade(pos: Vector2, velocity: Vector2, frame: int, opacity: float) -> void:
		draw_set_transform(pos + shake, velocity.angle() + PI * 0.5)
		_stamp("blade", Rect2(-12.0, -28.0, 24.0, 56.0), frame, opacity)
		draw_set_transform(Vector2.ZERO)

	func _stamp(key: String, rect: Rect2, frame: int, opacity: float) -> void:
		var texture := Assets.get_texture(key)
		if texture != null:
			draw_texture_rect_region(texture, rect, Assets.fx_region(key, frame), Color(1.0, 1.0, 1.0, opacity))

var _clip: Control
var _paint: BitmapLayer

func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	_clip = Control.new()
	_clip.name = "BiyeonPlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)
	_paint = BitmapLayer.new()
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.size = FIELD_SIZE
	_clip.add_child(_paint)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_level = true
	z_as_relative = false
	z_index = 6
	hide()

static func field_size(context: Dictionary) -> Vector2:
	return Vector2(State.width_of(context), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))

func _apply_field_size(size: Vector2) -> void:
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size
	_paint.field_width = size.x

func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	var enabled := int(context.get("current_stage", 0)) == 4 and str(context.get("stage_boss_variant", "")) == "biyeon" and bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", false))
	if not enabled:
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))
	_paint.state = context.get("stage4_biyeon", {})
	_paint.shake = shake
	_paint.queue_redraw()
	show()

func tear_down(free_self: bool = false) -> void:
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	super.tear_down(free_self)

func get_debug_state() -> Dictionary:
	return {"visible": visible, "clip_contents": _clip != null and _clip.clip_contents, "clip_size": _clip.size if _clip != null else Vector2.ZERO, "field_width": _paint.field_width if _paint != null else 0.0, "state_empty": _paint == null or _paint.state.is_empty()}
