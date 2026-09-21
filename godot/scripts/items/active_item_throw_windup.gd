extends RefCounted

const ActiveItemThrowAim := preload("res://scripts/items/active_item_throw_aim.gd")


func update_pending_throws(
	pending_throws: Array[Dictionary],
	owner: Object,
	registry: Object,
	release_callback: Callable
) -> Array[Dictionary]:
	if pending_throws.is_empty() or not release_callback.is_valid():
		return pending_throws

	var now_msec: int = Time.get_ticks_msec()
	var next_pending: Array[Dictionary] = []
	for pending_throw in pending_throws:
		# 포인터 조준 홀드는 시계가 아니라 클릭(confirm_aim_hold)이 릴리즈 구간을 연다.
		if ActiveItemThrowAim.is_hold(pending_throw) or now_msec < int(pending_throw.get("release_msec", now_msec)):
			next_pending.append(pending_throw)
			continue
		release_callback.call(owner, pending_throw, registry)
	return next_pending


func release_pending_throw(
	_controller: Object,
	owner: Object,
	pending_throw: Dictionary,
	registry: Object,
	release_callbacks: Dictionary,
	fallback_callback: Callable = Callable()
) -> void:
	var item_name: String = str(pending_throw.get("item_name", "grenade"))
	var callback_value: Variant = release_callbacks.get(item_name, fallback_callback)
	if not (callback_value is Callable):
		return
	var callback: Callable = callback_value
	if callback.is_valid():
		callback.call(owner, pending_throw, registry)


func build_draw_context(
	pending_throws: Array[Dictionary],
	fallback_duration_msec: int,
	hold_angle_degrees: float,
	release_angle_degrees: float
) -> Dictionary:
	# 조준 홀드는 플레이어 자세(기울기·잠금)에 얹지 않는다 — 조준 중엔 자유롭게 움직인다.
	var pending_throw: Dictionary = find_release_windup(pending_throws)
	if pending_throw.is_empty():
		return {
			"active": false,
		}
	var progress: float = get_windup_progress(pending_throw, fallback_duration_msec)
	return {
		"active": true,
		"progress": progress,
		"angle_degrees": get_pose_angle_degrees(progress, hold_angle_degrees, release_angle_degrees),
		"item_name": str(pending_throw.get("item_name", "grenade")),
	}


# 시계로 릴리즈되는 첫 예비동작(조준 홀드 제외). 없으면 빈 사전.
func find_release_windup(pending_throws: Array) -> Dictionary:
	for pending_value in pending_throws:
		if pending_value is Dictionary and not ActiveItemThrowAim.is_hold(pending_value):
			return pending_value
	return {}


func get_windup_progress(pending_throw: Dictionary, fallback_duration_msec: int) -> float:
	var now_msec: int = Time.get_ticks_msec()
	var start_msec: int = int(pending_throw.get("start_msec", now_msec))
	var release_msec: int = int(pending_throw.get("release_msec", start_msec + fallback_duration_msec))
	var duration_msec: int = max(1, release_msec - start_msec)
	return clamp(float(now_msec - start_msec) / float(duration_msec), 0.0, 1.0)


func get_pose_angle_degrees(
	progress: float,
	hold_angle_degrees: float,
	release_angle_degrees: float
) -> float:
	var clamped_progress: float = clamp(progress, 0.0, 1.0)
	if clamped_progress < 0.30:
		return hold_angle_degrees * (clamped_progress / 0.30)
	if clamped_progress < 0.70:
		return hold_angle_degrees
	return lerp(
		hold_angle_degrees,
		release_angle_degrees,
		(clamped_progress - 0.70) / 0.30
	)
