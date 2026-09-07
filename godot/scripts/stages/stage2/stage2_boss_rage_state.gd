extends RefCounted

var crisis_triggered := false
var pending := false
var active := false
var timer := 0.0
var stomp_count := 0
var final_stomp_done := false
var offset_y := 0.0
var tint := 0.0
var ai_mode := "champion"


func reset() -> void:
	crisis_triggered = false
	pending = false
	active = false
	timer = 0.0
	stomp_count = 0
	final_stomp_done = false
	offset_y = 0.0
	tint = 0.0
	ai_mode = "champion"


func reserve_crisis(context: Dictionary, crisis_player_score: int) -> bool:
	var reservation: Dictionary = get_crisis_reservation(
		context,
		crisis_triggered,
		pending,
		active,
		crisis_player_score
	)
	if not bool(reservation.get("triggered", false)):
		return false
	crisis_triggered = true
	pending = true
	ai_mode = str(reservation.get("ai_mode", "champion"))
	return true


func start() -> bool:
	if not pending or active:
		return false
	pending = false
	active = true
	timer = 0.0
	stomp_count = 0
	final_stomp_done = false
	offset_y = 0.0
	tint = 0.0
	return true


func update(
	delta: float,
	stomp_interval_sec: float,
	buildup_sec: float,
	final_stomp_sec: float,
	total_sec: float,
	max_stomp_count: int
) -> Dictionary:
	var events := {
		"stomp_steps": [],
		"final_stomp": false,
		"finished": false,
	}
	if not active:
		var inactive_visuals: Dictionary = get_inactive_visuals(offset_y, tint, delta)
		offset_y = float(inactive_visuals.get("offset_y", offset_y))
		tint = float(inactive_visuals.get("tint", tint))
		return events

	var previous_timer := timer
	timer += delta
	var visuals: Dictionary = get_visuals(timer, offset_y, buildup_sec, final_stomp_sec, total_sec)
	tint = float(visuals.get("tint", tint))
	offset_y = float(visuals.get("offset_y", offset_y))

	var stomp_steps: Array[int] = get_stomp_steps(
		previous_timer,
		timer,
		stomp_interval_sec,
		buildup_sec,
		max_stomp_count
	)
	for step in stomp_steps:
		stomp_count += 1
		offset_y = get_stomp_offset_y(step)
	events["stomp_steps"] = stomp_steps

	if not final_stomp_done and should_emit_final_stomp(previous_timer, timer, final_stomp_sec):
		final_stomp_done = true
		offset_y = 26.0
		events["final_stomp"] = true
	if is_finished(timer, total_sec):
		active = false
		timer = 0.0
		offset_y = 0.0
		tint = 0.0
		events["finished"] = true
	return events


static func should_trigger_crisis(
	context: Dictionary,
	crisis_triggered: bool,
	boss_rage_pending: bool,
	boss_rage_active: bool,
	crisis_player_score: int
) -> bool:
	if int(context.get("current_stage", 1)) != 2:
		return false
	if crisis_triggered or boss_rage_pending or boss_rage_active:
		return false
	if bool(context.get("ember_mode", false)):
		return bool(context.get("last_ember_both", false))
	var player_score: int = int(context.get("player_score", 0))
	var boss_score: int = int(context.get("boss_score", 0))
	return player_score == crisis_player_score and boss_score <= crisis_player_score


static func get_crisis_reservation(
	context: Dictionary,
	crisis_triggered: bool,
	boss_rage_pending: bool,
	boss_rage_active: bool,
	crisis_player_score: int
) -> Dictionary:
	if not should_trigger_crisis(
		context,
		crisis_triggered,
		boss_rage_pending,
		boss_rage_active,
		crisis_player_score
	):
		return {"triggered": false, "ai_mode": ""}
	return {
		"triggered": true,
		"ai_mode": get_crisis_ai_mode(context),
	}


static func get_crisis_ai_mode(context: Dictionary) -> String:
	var ai_mode: String = str(context.get("ai_mode", context.get("league_mode", "champion")))
	return "mythic" if ai_mode == "mythic" else "champion"


static func get_crisis_rock_count(ai_mode: String, champion_count: int, mythic_count: int) -> int:
	return mythic_count if ai_mode == "mythic" else champion_count


static func get_inactive_visuals(offset_y: float, tint: float, delta: float) -> Dictionary:
	return {
		"offset_y": move_toward(offset_y, 0.0, delta * 120.0),
		"tint": move_toward(tint, 0.0, delta * 2.4),
	}


static func get_visuals(
	timer: float,
	offset_y: float,
	buildup_sec: float,
	final_stomp_sec: float,
	total_sec: float
) -> Dictionary:
	var tint := 0.0
	if timer <= buildup_sec:
		tint = clamp(timer / max(0.001, buildup_sec), 0.0, 1.0)
	elif timer <= final_stomp_sec:
		tint = 1.0
	else:
		var fade: float = 1.0 - (timer - final_stomp_sec) / max(0.001, total_sec - final_stomp_sec)
		tint = clamp(fade, 0.0, 1.0)
	return {
		"tint": tint,
		"offset_y": move_toward(offset_y, 0.0, 4.0),
	}


static func should_emit_final_stomp(previous_timer: float, current_timer: float, final_stomp_sec: float) -> bool:
	return previous_timer < final_stomp_sec and current_timer >= final_stomp_sec


static func get_stomp_steps(
	previous_timer: float,
	current_timer: float,
	interval_sec: float,
	buildup_sec: float,
	max_step_count: int
) -> Array[int]:
	var steps: Array[int] = []
	var previous_step: int = int(floor(previous_timer / interval_sec))
	var current_step: int = int(floor(current_timer / interval_sec))
	if previous_timer >= buildup_sec or current_step <= previous_step:
		return steps
	var max_step: int = min(int(floor(buildup_sec / interval_sec)), max_step_count)
	for step in range(previous_step + 1, min(current_step, max_step) + 1):
		if step > 0:
			steps.append(step)
	return steps


static func get_stomp_offset_y(step: int) -> float:
	return -18.0 if step % 2 == 1 else 12.0


static func is_finished(timer: float, total_sec: float) -> bool:
	return timer > total_sec
