extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage4/stage4_ure_assets.gd")
const State := preload("res://scripts/stages/stage4/stage4_ure_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync_state() resizes the clip to the context width so the
# wide (1334) field is fully covered instead of being cut at 760.
const FIELD_SIZE := Vector2(760.0, 750.0)

class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO
	var boss_center := Vector2(380.0, 95.0)
	var field_width := 760.0

	func _draw() -> void:
		var frame := int(float(state.get("clock_sec", 0.0)) * 16.0) % 16
		for strike: Dictionary in state.get("strikes", []):
			var x := float(strike["x"])
			if bool(strike["fired"]):
				var bolt_frame := clampi(int(float(strike["age"]) / 0.22 * 16.0), 0, 15)
				_stamp("lightning", Rect2(Vector2(x - 40.0, 8.0) + shake, Vector2(80.0, 728.0)), bolt_frame, 0.95)
			else:
				var opacity := 0.65 + clampf(1.0 - float(strike["remaining"]), 0.0, 1.0) * 0.35
				_stamp("lightning", Rect2(Vector2(x - 40.0, 8.0) + shake, Vector2(80.0, 728.0)), 0, 0.18)
				_stamp("ring", Rect2(Vector2(x - 40.0, 680.0) + shake, Vector2(80.0, 45.0)), frame, opacity)
		if float(state.get("wave_warning", 0.0)) > 0.0:
			_stamp("ring", Rect2(Vector2(55.0, 112.0) + shake, Vector2(field_width - 110.0, 36.0)), frame, 0.6)
		if bool(state.get("wave_active", false)) or float(state.get("break_flash", 0.0)) > 0.0:
			var opacity := 0.85 if bool(state.get("wave_active", false)) else float(state.get("break_flash", 0.0)) / 0.3
			_stamp("ring", Rect2(Vector2(-60.0, float(state.get("wave_y", 130.0)) - 20.0) + shake, Vector2(field_width + 120.0, 40.0)), frame, opacity)
		if float(state.get("counter_remaining", 0.0)) > 0.0:
			_stamp("ring", Rect2(boss_center + shake - Vector2(54.0, 23.0), Vector2(108.0, 46.0)), frame, 0.8)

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
	_clip.name = "UrePlayfieldClip"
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
	if int(context.get("current_stage", 0)) != 4 or str(context.get("stage_boss_variant", "")) != "ure" or not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))
	_paint.state = context.get("stage4_ure", {})
	_paint.shake = shake
	var pos: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	var size: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	_paint.boss_center = pos + Vector2(size.x * 0.5, 65.0)
	_paint.queue_redraw()
	show()

func tear_down(free_self: bool = false) -> void:
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	super.tear_down(free_self)

func get_debug_state() -> Dictionary:
	return {"visible": visible, "clip_contents": _clip != null and _clip.clip_contents, "clip_size": _clip.size if _clip != null else Vector2.ZERO, "field_width": _paint.field_width if _paint != null else 0.0, "state_empty": _paint == null or _paint.state.is_empty()}
