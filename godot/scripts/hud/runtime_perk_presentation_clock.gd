extends RefCounted

# One sampled animation time shared by the overlay presenters. Only the facade captures it.

var _draw_now_msec := 0

var _draw_time_override_msec := -1


func set_training_stat_preview_draw_msec_for_tests(draw_msec: int) -> void:
	_draw_time_override_msec = draw_msec


func _capture_draw_msec() -> void:
	_draw_now_msec = (
		_draw_time_override_msec
		if _draw_time_override_msec >= 0
		else Time.get_ticks_msec()
	)


func _get_draw_msec() -> int:
	if _draw_time_override_msec >= 0:
		return _draw_time_override_msec
	if _draw_now_msec <= 0:
		return Time.get_ticks_msec()
	return _draw_now_msec
