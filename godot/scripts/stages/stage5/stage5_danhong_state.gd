extends RefCounted

const BossSlowTiers := preload("res://scripts/status/boss_slow_tiers.gd")
const BossSkillParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")

const MARK_INITIAL_SEC := 3.5
const MARK_COOLDOWN_SEC := 6.5
const BARRIER_INITIAL_SEC := 2.0
const BARRIER_COOLDOWN_SEC := 16.0
const BARRIER_DURATION_SEC := 9.0
const WARNING_SEC := 1.0
const FIRE_SEC := 0.35
const RITUAL_INTERVAL_SEC := 1.55
const WEAKNESS_SEC := 1.5
const FIRE_WIDTH := 76.0
const TALISMAN_SIZE := Vector2(66.0, 84.0)
const TALISMAN_Y := 214.0
const TALISMAN_SWAY_X := 6.5
const TALISMAN_BOB_Y := 7.5
const TALISMAN_TILT_RAD := 0.095
const TALISMAN_VANISH_SEC := 0.54
const SOURCE_ID := "danhong_ritual_break"
const CONFUSION_SOURCE_ID := "danhong_talisman_vanish"
const FREEZE_KEYS := [
	"stopwatch_freeze_active", "active_item_stopwatch_freeze_active",
	"perk_resume_freeze_active", "power_smashing_freeze_active",
	"viper_dmk_freeze_active", "viper_nerve_strike_freeze_active",
]

var mark_cooldown := MARK_INITIAL_SEC
var barrier_cooldown := BARRIER_INITIAL_SEC
var barrier_remaining := 0.0
var ritual_remaining := 0.0
var weakness_remaining := 0.0
var hit_immunity_remaining := 0.0
var cast_remaining := 0.0
var clock_sec := 0.0
var cycle_id := 0
var talismans: Array[Dictionary] = []
var fires: Array[Dictionary] = []
var break_flashes: Array[Dictionary] = []
var ritual_queue: Array[float] = []
var status := "charging"
var cast_kind := ""
var enraged_active := false
var collision_enabled := false
var _break_serial := 0
var _status_owner: Object = null
var _last_context: Dictionary = {}


func reset() -> void:
	reset_round()
	mark_cooldown = MARK_INITIAL_SEC
	barrier_cooldown = BARRIER_INITIAL_SEC
	clock_sec = 0.0
	cycle_id += 1


func reset_round() -> void:
	talismans.clear()
	fires.clear()
	break_flashes.clear()
	ritual_queue.clear()
	barrier_remaining = 0.0
	ritual_remaining = 0.0
	weakness_remaining = 0.0
	hit_immunity_remaining = 0.0
	cast_remaining = 0.0
	cast_kind = ""
	collision_enabled = false
	status = "paused"
	_clear_owned_slow()


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 1)) != 5 or str(context.get("stage_boss_variant", "")) != "danhong":
		reset()
		return {}
	_status_owner = deps.get("status_effect_state", null) as Object
	_last_context = context
	enraged_active = bool(context.get("enraged_boss_active", false))
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		reset_round()
		return {}
	if _is_frozen(context):
		collision_enabled = false
		return {}
	if _boss_disabled(context):
		reset_round()
		return {}
	collision_enabled = true
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step
	weakness_remaining = maxf(0.0, weakness_remaining - step)
	hit_immunity_remaining = maxf(0.0, hit_immunity_remaining - step)
	cast_remaining = maxf(0.0, cast_remaining - step)
	if cast_remaining <= 0.0:
		cast_kind = ""
	_update_fires(step, context, deps)
	for index in range(break_flashes.size() - 1, -1, -1):
		break_flashes[index]["remaining"] = float(break_flashes[index]["remaining"]) - step
		if float(break_flashes[index]["remaining"]) <= 0.0:
			break_flashes.remove_at(index)
	var cooldown_paused := bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	if not cooldown_paused:
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		mark_cooldown = maxf(0.0, mark_cooldown - cooldown_step)
		barrier_cooldown = maxf(0.0, barrier_cooldown - cooldown_step)
	if barrier_remaining > 0.0:
		barrier_remaining = maxf(0.0, barrier_remaining - step)
		_update_talisman_sway()
		if barrier_remaining <= 0.0:
			_begin_ritual(context, deps)
	if not ritual_queue.is_empty():
		ritual_remaining = maxf(0.0, ritual_remaining - step)
		if ritual_remaining <= 0.0 and fires.is_empty():
			_spawn_fire(ritual_queue.pop_front(), "ritual", context, deps)
			ritual_remaining = RITUAL_INTERVAL_SEC
	if not cooldown_paused and weakness_remaining <= 0.0:
		if barrier_cooldown <= 0.0 and talismans.is_empty() and ritual_queue.is_empty() and fires.is_empty():
			barrier_cooldown = BARRIER_COOLDOWN_SEC
			if not BossSkillParryGate.try_parry("danhong_talisman_barrier", "금줄결계", context, deps):
				_open_barrier(context)
		if mark_cooldown <= 0.0 and ritual_queue.is_empty() and fires.is_empty() and not _ball_near_player(context):
			mark_cooldown = MARK_COOLDOWN_SEC
			var player_rect := _player_rect(context)
			_spawn_fire(player_rect.get_center().x, "mark", context, deps)
	status = "weakness" if weakness_remaining > 0.0 else ("ritual" if not ritual_queue.is_empty() or _has_fire("ritual") else ("barrier" if barrier_remaining > 0.0 else "charging"))
	return {"stage5_danhong_active": true}


func _open_barrier(context: Dictionary) -> void:
	cycle_id += 1
	barrier_remaining = BARRIER_DURATION_SEC
	cast_kind = "barrier"
	cast_remaining = 0.55
	var width := float(context.get("width", 760.0))
	for index in range(3):
		var center := Vector2(width * (0.24 + float(index) * 0.26), TALISMAN_Y)
		talismans.append({
			"index": index,
			"base_center": center,
			"rect": Rect2(center - TALISMAN_SIZE * 0.5, TALISMAN_SIZE),
			"tilt": 0.0,
			"phase": float(index) * 2.15,
			"spawn_clock": clock_sec,
			"alive": true,
		})
	_update_talisman_sway()


func _update_talisman_sway() -> void:
	for talisman in talismans:
		if not bool(talisman.get("alive", false)):
			continue
		var base_c: Vector2 = talisman.get("base_center", (talisman["rect"] as Rect2).get_center())
		var phase: float = float(talisman.get("phase", 0.0))
		var dx := sin(clock_sec * 1.85 + phase * 1.25) * TALISMAN_SWAY_X
		var dy := cos(clock_sec * 2.55 + phase) * TALISMAN_BOB_Y
		var cur_center := base_c + Vector2(dx, dy)
		talisman["rect"] = Rect2(cur_center - TALISMAN_SIZE * 0.5, TALISMAN_SIZE)
		talisman["tilt"] = sin(clock_sec * 2.25 + phase) * TALISMAN_TILT_RAD


func _begin_ritual(context: Dictionary, deps: Dictionary) -> void:
	for talisman in talismans:
		if bool(talisman["alive"]):
			ritual_queue.append((talisman["rect"] as Rect2).get_center().x)
	talismans.clear()
	if ritual_queue.is_empty():
		return
	if BossSkillParryGate.try_parry("danhong_samjae_burn", "삼재소각", context, deps):
		ritual_queue.clear()
		return
	# Existing marks finish before the first ritual column. Each column has its
	# own full warning and fixed x; casting never follows the player afterward.
	ritual_remaining = 0.0
	cast_kind = "ritual"
	cast_remaining = 0.8


func _spawn_fire(x: float, kind: String, context: Dictionary, deps: Dictionary) -> void:
	if kind == "mark" and BossSkillParryGate.try_parry("danhong_ash_mark", "잿불낙인", context, deps):
		return
	var width := float(context.get("width", 760.0))
	var field_height := float(context.get("height", 750.0))
	fires.append({"x": clampf(x, FIRE_WIDTH * 0.5, width - FIRE_WIDTH * 0.5), "bottom": field_height - 10.0, "age": 0.0, "kind": kind, "hit": false})
	cast_kind = kind
	cast_remaining = 0.5
	_play_audio(deps, "play_throw_before")


func _update_fires(step: float, context: Dictionary, deps: Dictionary) -> void:
	for index in range(fires.size() - 1, -1, -1):
		var fire: Dictionary = fires[index]
		var previous_age := float(fire["age"])
		var age := previous_age + step
		fire["age"] = age
		if previous_age < WARNING_SEC and age >= WARNING_SEC:
			_play_audio(deps, "play_molotov_explosion")
		if age >= WARNING_SEC + FIRE_SEC:
			fires.remove_at(index)
			continue
		if age < WARNING_SEC or bool(fire["hit"]):
			continue
		var fire_rect := Rect2(float(fire["x"]) - FIRE_WIDTH * 0.5, float(fire["bottom"]) - 195.0, FIRE_WIDTH, 205.0)
		if not fire_rect.intersects(_player_rect(context)):
			continue
		fire["hit"] = true
		if hit_immunity_remaining > 0.0 or _player_immune(context, deps):
			continue
		hit_immunity_remaining = 0.75
		if _status_owner != null and _status_owner.has_method("apply_status"):
			_status_owner.apply_status("player", "stun", 9.0, {"cleansable": true, "visual": "danhong_ash"}, "danhong_ash")
		var feedback: Object = deps.get("feedback", null) as Object
		if feedback != null and feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(0.06, 1.2)


func query_talisman_collision(from_pos: Vector2, to_pos: Vector2, ball_vel: Vector2, ball_size: float) -> Dictionary:
	if not collision_enabled or barrier_remaining <= 0.0 or ball_vel.y >= 0.0 or to_pos.y >= from_pos.y:
		return {}
	for talisman in talismans:
		if not bool(talisman["alive"]):
			continue
		var rect := (talisman["rect"] as Rect2).grow(maxf(0.5, ball_size * 0.5))
		var bottom := rect.end.y
		if from_pos.y < bottom or to_pos.y > bottom:
			continue
		var fraction := (bottom - from_pos.y) / (to_pos.y - from_pos.y)
		var impact := from_pos.lerp(to_pos, fraction)
		if impact.x < rect.position.x or impact.x > rect.end.x:
			continue
		return {"event": "stage5_danhong_talisman", "ball_pos": impact + Vector2(0.0, 0.1), "ball_vel": Vector2(ball_vel.x, absf(ball_vel.y)), "impact_pos": impact, "talisman_index": int(talisman["index"]), "danhong_cycle_id": cycle_id}
	return {}


func commit_talisman_hit(hit: Dictionary, deps: Dictionary = {}) -> bool:
	if int(hit.get("danhong_cycle_id", -1)) != cycle_id or barrier_remaining <= 0.0:
		return false
	var index := int(hit.get("talisman_index", -1))
	if index < 0 or index >= talismans.size() or not bool(talismans[index]["alive"]):
		return false
	var broken_talisman: Dictionary = talismans[index]
	broken_talisman["alive"] = false
	var remaining_alive := alive_talisman_count()
	var break_step := clampi(2 - remaining_alive, 0, 2)
	var hit_vel: Vector2 = hit.get("ball_vel", Vector2.ZERO)
	_break_serial += 1
	break_flashes.append({
		"id": _break_serial,
		"pos": (broken_talisman["rect"] as Rect2).get_center(),
		"size": TALISMAN_SIZE,
		"tilt": float(broken_talisman.get("tilt", 0.0)),
		"hit_dir": clampf(hit_vel.x * 0.12, -1.0, 1.0),
		"remaining": TALISMAN_VANISH_SEC,
		"total": TALISMAN_VANISH_SEC,
		"break_step": break_step,
		"final_break": remaining_alive == 0,
	})
	_play_or_fallback(deps, "play_stage5_danhong_talisman_break", break_step, "play_wall_hit", 12.0)
	_status_owner = deps.get("status_effect_state", _status_owner) as Object
	if _status_owner != null and _status_owner.has_method("apply_status") and not _player_immune(_last_context, deps):
		_status_owner.apply_status(
			"player",
			"confusion",
			TALISMAN_VANISH_SEC * 60.0,
			{"cleansable": true, "visual": "danhong_talisman_vanish"},
			CONFUSION_SOURCE_ID
		)
	if remaining_alive == 0:
		talismans.clear()
		barrier_remaining = 0.0
		ritual_queue.clear()
		weakness_remaining = WEAKNESS_SEC
		cast_kind = "broken"
		cast_remaining = WEAKNESS_SEC
		if _status_owner != null and _status_owner.has_method("apply_status"):
			_status_owner.apply_status("boss", "slow", WEAKNESS_SEC * 60.0, {"multiplier": BossSlowTiers.MEDIUM, "clear_on_waiting_for_serve": true}, SOURCE_ID)
	return true


func alive_talisman_count() -> int:
	var count := 0
	for talisman in talismans:
		if bool(talisman["alive"]):
			count += 1
	return count


func get_actor_draw_context() -> Dictionary:
	return {"stage5_danhong_active": true, "stage5_danhong": {"talismans": talismans, "fires": fires, "break_flashes": break_flashes, "barrier_remaining": barrier_remaining, "weakness_remaining": weakness_remaining, "cast_kind": cast_kind, "cast_remaining": cast_remaining, "clock_sec": clock_sec, "enraged_active": enraged_active}}


func get_hud_context() -> Dictionary:
	return {
		"stage5_boss_skill_hud_active": true,
		"stage5_boss_skill_hud_boss_name": "잿불무녀 단홍",
		"stage5_boss_skill_hud_status": status,
		"stage5_danhong_active": true,
		"stage5_boss_skill_hud_skills": [
			_skill("danhong_ash_mark", "잿불낙인", "발밑에 낙인을 새깁니다. 1초 뒤 불기둥이 솟으니 위치를 유도하고 벗어나세요.", mark_cooldown, MARK_COOLDOWN_SEC, _has_fire("mark")),
			_skill("danhong_talisman_barrier", "금줄결계", "공으로 부적 세 장을 깨세요. 전부 깨면 의식이 중단되고 단홍이 느려집니다.", barrier_cooldown, BARRIER_COOLDOWN_SEC, barrier_remaining > 0.0),
			_skill("danhong_samjae_burn", "삼재소각", "결계가 끝나면 남은 부적마다 불기둥이 한 번씩 솟습니다.", barrier_remaining, BARRIER_DURATION_SEC, not ritual_queue.is_empty() or _has_fire("ritual")),
		],
	}


func _has_fire(kind: String) -> bool:
	for fire in fires:
		if str(fire.get("kind", "")) == kind:
			return true
	return false


func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool) -> Dictionary:
	var ritual := id == "danhong_samjae_burn"
	var locked := ritual and barrier_remaining <= 0.0 and not active
	var ready := not locked and remaining <= 0.0
	return {"id": id, "name": title, "label": title, "description": description, "status": "locked" if locked else ("casting" if active else ("ready" if ready else "charging")), "ready": ready and not ritual, "active": active, "cooldown_remaining": remaining, "cooldown_total": total, "progress": 0.0 if locked else clampf(1.0 - remaining / total, 0.0, 1.0), "color": Color("c86843"), "cooldown_contract": "dependent_cycle" if ritual else "time", "initial_ready_allowed": false, "trigger_type": "instant"}


func _is_frozen(context: Dictionary) -> bool:
	for key in FREEZE_KEYS:
		if bool(context.get(key, false)):
			return true
	return false


func _boss_disabled(context: Dictionary) -> bool:
	if is_instance_valid(_status_owner) and _status_owner.has_method("has_status") and bool(_status_owner.has_status("boss", "stun")):
		return true
	return float(context.get("boss_stun_timer", context.get("boss_stunned_timer", 0.0))) > 0.0 or bool(context.get("status_boss_stunned", false)) or bool(context.get("boss_confused", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false))


func _player_immune(context: Dictionary, deps: Dictionary) -> bool:
	if bool(context.get("boss_skill_immune", false)) or bool(context.get("active_item_boss_skill_immune", false)):
		return true
	if BossSkillParryGate.is_active(context, deps):
		return true
	var active: Object = deps.get("active_item_runtime", null) as Object
	if active != null:
		for method in ["is_boss_skill_immune", "is_player_boss_skill_immune", "is_magic_anti_active"]:
			if active.has_method(method) and bool(active.call(method)):
				return true
	return false


func _player_rect(context: Dictionary) -> Rect2:
	var position: Vector2 = context.get("player_pos", Vector2(302.5, 690.0))
	var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
	return Rect2(position, size)


func _ball_near_player(context: Dictionary) -> bool:
	var velocity: Vector2 = context.get("ball_vel", Vector2.ZERO)
	var position: Vector2 = context.get("ball_pos", Vector2.ZERO)
	return velocity.y > 0.0 and position.y > _player_rect(context).position.y - 150.0


func _clear_owned_slow() -> void:
	if is_instance_valid(_status_owner) and _status_owner.has_method("clear_status"):
		_status_owner.clear_status("boss", "slow", SOURCE_ID)
		_status_owner.clear_status("player", "stun", "danhong_ash")
		_status_owner.clear_status("player", "confusion", CONFUSION_SOURCE_ID)


func _play_audio(deps: Dictionary, method: String, argument: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null or not audio.has_method(method):
		return
	if argument == null:
		audio.call(method)
	else:
		audio.call(method, argument)


func _play_or_fallback(deps: Dictionary, method: String, value: Variant, fallback_method: String, fallback_value: Variant) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null:
		return
	if audio.has_method(method):
		if value == null:
			audio.call(method)
		else:
			audio.call(method, value)
	elif audio.has_method(fallback_method):
		if fallback_value == null:
			audio.call(fallback_method)
		else:
			audio.call(fallback_method, fallback_value)
