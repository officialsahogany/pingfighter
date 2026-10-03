extends RefCounted

const ParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WIND_INITIAL := 2.5
const WIND_COOLDOWN := 10.0
const WIND_WARNING := 1.0
const WIND_DURATION := 3.0
const WIND_Y := 350.0
const BLADES_INITIAL := 5.5
const BLADES_COOLDOWN := 13.0
const BLADES_WARNING := 0.6
const BLADE_SPEED := 330.0
const BLADE_RADIUS := 12.0
# 검기는 전장 좌우 바깥으로 이만큼 나가야 소멸한다(760 전장의 옛 -80~840 과 같은 여백).
const BLADE_EXIT_MARGIN := 80.0
const SLASH_INITIAL := 9.0
const SLASH_COOLDOWN := 16.0
const SLASH_BOOST := 1.18
const FREEZE_KEYS := ["stopwatch_freeze_active", "active_item_stopwatch_freeze_active", "perk_resume_freeze_active", "power_smashing_freeze_active", "viper_dmk_freeze_active", "viper_nerve_strike_freeze_active"]

# 전장 폭(context.width). 검기 소멸 경계·횡풍 그림 폭·FX 클립이 모두 이 값을 쓴다(760 고정 금지, 코덱스 리뷰 P2).
var field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
var wind_cooldown := WIND_INITIAL
var blades_cooldown := BLADES_INITIAL
var slash_cooldown := SLASH_INITIAL
var wind_remaining := 0.0
var wind_direction := 1
var blades_warning := 0.0
var blades: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var cast_remaining := 0.0
var slash_remaining := 0.0
var slash_pending := false
var clock_sec := 0.0
var hit_immunity := 0.0
var cycle_id := 0
var wind_cycle := 0
var wind_contacts := 0
var blades_blocked := 0
var collision_enabled := false
var _cooldowns_paused := false
var _blade_origin := Vector2.ZERO
var _blade_target := Vector2.ZERO
var _status_owner: Object = null


func reset() -> void:
	reset_round()
	wind_cooldown = WIND_INITIAL
	blades_cooldown = BLADES_INITIAL
	slash_cooldown = SLASH_INITIAL
	clock_sec = 0.0
	wind_cycle = 0
	wind_contacts = 0
	blades_blocked = 0
	cycle_id += 1


func reset_round() -> void:
	wind_remaining = 0.0
	blades_warning = 0.0
	blades.clear()
	flashes.clear()
	cast_remaining = 0.0
	slash_remaining = 0.0
	slash_pending = false
	hit_immunity = 0.0
	collision_enabled = false
	if is_instance_valid(_status_owner) and _status_owner.has_method("clear_status"):
		_status_owner.clear_status("player", "slow", "biyeon_blade")


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 1)) != 4 or str(context.get("stage_boss_variant", "")) != "biyeon":
		reset()
		return {}
	_status_owner = deps.get("status_effect_state", null) as Object
	field_width = width_of(context)
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		reset_round()
		return {}
	if is_frozen(context):
		collision_enabled = false
		return {}
	if boss_disabled(context):
		reset_round()
		return {}
	collision_enabled = true
	_cooldowns_paused = bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step
	wind_remaining = maxf(0.0, wind_remaining - step)
	cast_remaining = maxf(0.0, cast_remaining - step)
	slash_remaining = maxf(0.0, slash_remaining - step)
	hit_immunity = maxf(0.0, hit_immunity - step)
	for index in range(flashes.size() - 1, -1, -1):
		flashes[index]["remaining"] = float(flashes[index]["remaining"]) - step
		if float(flashes[index]["remaining"]) <= 0.0:
			flashes.remove_at(index)
	_update_blades(step, context, deps)
	if blades_warning > 0.0:
		blades_warning = maxf(0.0, blades_warning - step)
		if blades_warning <= 0.0:
			_spawn_blades(deps)
	if not _cooldowns_paused:
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		wind_cooldown = maxf(0.0, wind_cooldown - cooldown_step)
		blades_cooldown = maxf(0.0, blades_cooldown - cooldown_step)
		slash_cooldown = maxf(0.0, slash_cooldown - cooldown_step)
		if wind_cooldown <= 0.0 and wind_remaining <= 0.0 and cast_remaining <= 0.0:
			wind_cooldown = WIND_COOLDOWN
			if not ParryGate.try_parry("biyeon_crosswind", "횡풍베기", context, deps):
				wind_cycle += 1
				wind_direction = 1 if wind_cycle % 2 == 1 else -1
				wind_remaining = WIND_WARNING + WIND_DURATION
				cast_remaining = 0.6
				_play(deps, "play_throw_before")
		if blades_cooldown <= 0.0 and blades_warning <= 0.0 and blades.is_empty() and cast_remaining <= 0.0:
			blades_cooldown = BLADES_COOLDOWN
			if not ParryGate.try_parry("biyeon_leaf_blades", "낙엽삼섬", context, deps):
				_begin_blades(context, deps)
	return {"stage4_biyeon_active": true}


func _begin_blades(context: Dictionary, deps: Dictionary) -> void:
	cycle_id += 1
	var boss_pos: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	var boss_size: Vector2 = context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0))))
	_blade_origin = boss_pos + Vector2(boss_size.x * 0.5, 80.0)
	_blade_target = player_rect(context).get_center()
	blades_warning = BLADES_WARNING
	cast_remaining = BLADES_WARNING + 0.3
	_play(deps, "play_throw_before")


func _spawn_blades(deps: Dictionary) -> void:
	var aim := (_blade_target - _blade_origin).normalized()
	if aim.y < 0.45:
		aim = Vector2(0.0, 1.0)
	for index in range(3):
		var velocity := aim.rotated(deg_to_rad(float(index - 1) * 17.0)) * BLADE_SPEED
		blades.append({"id": index, "cycle": cycle_id, "pos": _blade_origin, "velocity": velocity, "age": 0.0})
	_play(deps, "play_wall_hit", 8.0)


func _update_blades(step: float, context: Dictionary, deps: Dictionary) -> void:
	var target := player_rect(context).grow(BLADE_RADIUS)
	for index in range(blades.size() - 1, -1, -1):
		var blade: Dictionary = blades[index]
		var from: Vector2 = blade["pos"]
		var to: Vector2 = from + (blade["velocity"] as Vector2) * step
		blade["pos"] = to
		blade["age"] = float(blade["age"]) + step
		if _segment_rect(from, to, target):
			flashes.append({"pos": to, "remaining": 0.25})
			blades.remove_at(index)
			if hit_immunity <= 0.0 and not player_immune(context, deps):
				hit_immunity = 0.75
				if is_instance_valid(_status_owner) and _status_owner.has_method("apply_status"):
					_status_owner.apply_status("player", "slow", 27.0, {"multiplier": 0.65, "cleansable": true}, "biyeon_blade")
		elif to.y > 790.0 or to.x < -BLADE_EXIT_MARGIN or to.x > field_width + BLADE_EXIT_MARGIN or float(blade["age"]) > 4.0:
			blades.remove_at(index)


func register_boss_hit(context: Dictionary, deps: Dictionary = {}) -> bool:
	if not collision_enabled or _cooldowns_paused or slash_cooldown > 0.0 or is_frozen(context) or boss_disabled(context):
		return false
	slash_cooldown = SLASH_COOLDOWN
	if ParryGate.try_parry("biyeon_gale_strike", "질풍일섬", context, deps):
		return false
	slash_pending = true
	slash_remaining = 1.0
	_play(deps, "play_wall_hit", 12.0)
	return true


func apply_ball_motion(scene: Dictionary, context: Dictionary) -> bool:
	if not slash_pending or not collision_enabled or is_frozen(context):
		return false
	var velocity: Vector2 = scene.get("ball_vel", Vector2.ZERO)
	if velocity.y <= 0.0:
		slash_pending = false
		return false
	slash_pending = false
	scene["ball_vel"] = velocity * SLASH_BOOST
	scene["stage4_biyeon_gale_strike"] = true
	return true


func query_collision(from: Vector2, to: Vector2, velocity: Vector2, ball_size: float) -> Dictionary:
	if not collision_enabled:
		return {}
	var closest := 2.0
	var result := {}
	if wind_remaining > 0.0 and wind_remaining <= WIND_DURATION and absf(to.y - from.y) > 0.0001:
		if (from.y < WIND_Y and to.y >= WIND_Y) or (from.y > WIND_Y and to.y <= WIND_Y):
			closest = (WIND_Y - from.y) / (to.y - from.y)
			var angle := clampf(atan2(velocity.x, absf(velocity.y)) + float(wind_direction) * deg_to_rad(20.0), deg_to_rad(-65.0), deg_to_rad(65.0))
			var next_velocity := Vector2(sin(angle), signf(velocity.y) * cos(angle)) * velocity.length()
			result = {"event": "stage4_biyeon_wind", "wind_cycle": wind_cycle, "ball_pos": from.lerp(to, closest) + next_velocity.normalized() * 0.5, "ball_vel": next_velocity}
	var travel := to - from
	var length_sq := travel.length_squared()
	for blade: Dictionary in blades:
		var center: Vector2 = blade["pos"]
		var ratio := clampf((center - from).dot(travel) / length_sq, 0.0, 1.0) if length_sq > 0.0001 else 0.0
		if ratio <= closest and from.lerp(to, ratio).distance_squared_to(center) <= pow(BLADE_RADIUS + ball_size * 0.5, 2):
			closest = ratio
			result = {"event": "stage4_biyeon_blade", "cycle": int(blade["cycle"]), "blade_id": int(blade["id"]), "ball_pos": from.lerp(to, ratio), "ball_vel": velocity}
	return result


func commit_collision(hit: Dictionary) -> bool:
	if not collision_enabled:
		return false
	if str(hit.get("event", "")) == "stage4_biyeon_wind":
		if int(hit.get("wind_cycle", -1)) != wind_cycle or wind_remaining <= 0.0 or wind_remaining > WIND_DURATION:
			return false
		wind_contacts += 1
		return true
	if str(hit.get("event", "")) != "stage4_biyeon_blade":
		return false
	for index in range(blades.size()):
		if int(blades[index]["cycle"]) == int(hit.get("cycle", -1)) and int(blades[index]["id"]) == int(hit.get("blade_id", -1)):
			flashes.append({"pos": blades[index]["pos"], "remaining": 0.25})
			blades.remove_at(index)
			blades_blocked += 1
			return true
	return false


func get_actor_draw_context() -> Dictionary:
	return {"stage4_biyeon_active": true, "stage4_biyeon": {"field_width": field_width, "wind_remaining": wind_remaining, "wind_direction": wind_direction, "blades": blades, "flashes": flashes, "cast_remaining": cast_remaining, "blades_warning": blades_warning, "blade_origin": _blade_origin, "blade_target": _blade_target, "slash_remaining": slash_remaining, "slash_ready": slash_cooldown <= 0.0, "clock_sec": clock_sec}}


func get_hud_context() -> Dictionary:
	return {"stage4_ponk_gauge_visible": false, "stage4_ponk_boss_skill_hud_active": true, "stage4_ponk_boss_skill_hud_boss_name": "청풍검객 비연", "stage4_ponk_boss_skill_hud_skills": [
		_skill("biyeon_crosswind", "횡풍베기", "중앙의 바람 방향을 보세요. 1초 뒤 공의 각도가 그쪽으로 꺾입니다.", wind_cooldown, WIND_COOLDOWN, wind_remaining > 0.0, false),
		_skill("biyeon_leaf_blades", "낙엽삼섬", "부채꼴 검기 세 줄을 피하거나 공으로 쳐서 없애세요.", blades_cooldown, BLADES_COOLDOWN, blades_warning > 0.0 or not blades.is_empty(), false),
		_skill("biyeon_gale_strike", "질풍일섬", "준비 후 다음 보스 타구가 빨라집니다. 미리 받는 위치를 잡으세요.", slash_cooldown, SLASH_COOLDOWN, slash_remaining > 0.0, true),
	]}


func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool, on_hit: bool) -> Dictionary:
	var ready := remaining <= 0.0 and not active and collision_enabled and not _cooldowns_paused and (on_hit or cast_remaining <= 0.0)
	return {"id": id, "name": title, "label": title, "description": description, "status": "casting" if active else ("ready" if ready else "charging"), "ready": ready, "active": active, "cooldown_remaining": remaining, "cooldown_total": total, "progress": 1.0 if active else clampf(1.0 - remaining / total, 0.0, 1.0), "color": Color("9bcabb"), "cooldown_contract": "time", "initial_ready_allowed": false, "trigger": "다음 보스 타격" if on_hit else "자동", "trigger_type": "on_boss_hit" if on_hit else "instant", "trigger_chance": 1.0}


static func width_of(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))


func is_frozen(context: Dictionary) -> bool:
	for key in FREEZE_KEYS:
		if bool(context.get(key, false)):
			return true
	return false


func boss_disabled(context: Dictionary) -> bool:
	if is_instance_valid(_status_owner) and _status_owner.has_method("has_status") and bool(_status_owner.has_status("boss", "stun")):
		return true
	return float(context.get("boss_stun_timer", context.get("boss_stunned_timer", 0.0))) > 0.0 or bool(context.get("status_boss_stunned", false)) or bool(context.get("boss_confused", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false))


func player_immune(context: Dictionary, deps: Dictionary) -> bool:
	if ParryGate.is_active(context, deps) or bool(context.get("boss_skill_immune", false)) or bool(context.get("active_item_boss_skill_immune", false)):
		return true
	var runtime: Object = deps.get("active_item_runtime", null) as Object
	if runtime != null:
		for method in ["is_boss_skill_immune", "is_player_boss_skill_immune", "is_magic_anti_active"]:
			if runtime.has_method(method) and bool(runtime.call(method)):
				return true
	var cleanse: Object = deps.get("smasher_cleanse_state", null) as Object
	return cleanse != null and cleanse.has_method("is_active") and bool(cleanse.is_active())


func player_rect(context: Dictionary) -> Rect2:
	return Rect2(context.get("player_pos", Vector2(302.5, 690.0)), context.get("player_paddle_size", Vector2(155.0, 50.0)))


func _segment_rect(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	if rect.has_point(from) or rect.has_point(to):
		return true
	var delta := to - from
	var low := 0.0
	var high := 1.0
	for axis in range(2):
		if absf(delta[axis]) < 0.0001:
			if from[axis] < rect.position[axis] or from[axis] > rect.end[axis]:
				return false
			continue
		var first := (rect.position[axis] - from[axis]) / delta[axis]
		var last := (rect.end[axis] - from[axis]) / delta[axis]
		low = maxf(low, minf(first, last))
		high = minf(high, maxf(first, last))
		if low > high:
			return false
	return true


func _play(deps: Dictionary, method: String, argument: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null or not audio.has_method(method):
		return
	if argument == null:
		audio.call(method)
	else:
		audio.call(method, argument)
