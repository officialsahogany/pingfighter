extends RefCounted

const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const PORTAL_INITIAL := 3.0
const PORTAL_COOLDOWN := 17.0
const PORTAL_WARNING := 1.0
const PORTAL_DURATION := 5.0
const PORTAL_Y := 300.0
# Authored on the 760 field as x = 190 / 570. Wide fields keep the same ratio
# so the mirrors sit at the quarter points of whatever width the context has.
const PORTAL_X_RATIO := [0.25, 0.75]
const PORTAL_HALF := Vector2(20.0, 28.0)
const SHARD_INITIAL := 7.0
const SHARD_COOLDOWN := 14.0
const SHARD_WARNING := 0.9
const SHARD_SPEED := 240.0
const SHARD_SPAWN_Y := 160.0
# Authored 760-field columns; mapped by width / 760 like stage3 authored_x.
const SHARD_X_AUTHORED := [130.0, 380.0, 630.0]
const SHARD_HALF := Vector2(14.0, 24.0)
const CHARGE_INITIAL := 10.0
const CHARGE_COOLDOWN := 12.0
const CHARGE_MULTIPLIER := 1.18
const FREEZE_KEYS := ["stopwatch_freeze_active", "active_item_stopwatch_freeze_active", "perk_resume_freeze_active", "power_smashing_freeze_active", "viper_dmk_freeze_active", "viper_nerve_strike_freeze_active"]

var portal_cooldown := PORTAL_INITIAL
var shard_cooldown := SHARD_INITIAL
var charge_cooldown := CHARGE_INITIAL
var portal_warning := 0.0
var portal_remaining := 0.0
var shard_warning := 0.0
var shards: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var charge_flash := 0.0
var cast_remaining := 0.0
var clock_sec := 0.0
var hit_immunity := 0.0
var collision_enabled := false
var cooldowns_paused := false
var cycle := 0
var portal_uses := 0
var shards_blocked := 0
var _status: Object
# Field width of the last update() context. query_collision() has no context
# argument, so the portal / shard rects are resolved from this cached width.
var _field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
var _portal_x: Array[float] = [190.0, 570.0]
var _shard_x: Array[float] = [130.0, 380.0, 630.0]


static func width_of(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))


static func portal_x_for(field_width: float, index: int) -> float:
	return field_width * float(PORTAL_X_RATIO[index])


static func shard_x_for(field_width: float, index: int) -> float:
	return float(SHARD_X_AUTHORED[index]) * (field_width / WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)


static func boss_center_x_for(field_width: float) -> float:
	return field_width * 0.5


func width() -> float:
	return _field_width


func portal_x(index: int) -> float:
	return _portal_x[index]


func shard_x(index: int) -> float:
	return _shard_x[index]


func set_field_width(field_width: float) -> void:
	var next := maxf(1.0, field_width)
	if is_equal_approx(next, _field_width):
		return
	_field_width = next
	_portal_x.resize(PORTAL_X_RATIO.size())
	for index in range(PORTAL_X_RATIO.size()):
		_portal_x[index] = portal_x_for(next, index)
	_shard_x.resize(SHARD_X_AUTHORED.size())
	for index in range(SHARD_X_AUTHORED.size()):
		_shard_x[index] = shard_x_for(next, index)

func reset() -> void:
	reset_round()
	portal_cooldown = PORTAL_INITIAL
	shard_cooldown = SHARD_INITIAL
	charge_cooldown = CHARGE_INITIAL
	clock_sec = 0.0
	cycle += 1
	portal_uses = 0
	shards_blocked = 0

func reset_round() -> void:
	portal_warning = 0.0
	portal_remaining = 0.0
	shard_warning = 0.0
	shards.clear()
	flashes.clear()
	charge_flash = 0.0
	cast_remaining = 0.0
	hit_immunity = 0.0
	collision_enabled = false
	if is_instance_valid(_status):
		_status.clear_status("player", "stun", "mukhyeon_shard")

func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 0)) != 5 or str(context.get("stage_boss_variant", "")) != "mukhyeon":
		reset()
		return {}
	set_field_width(width_of(context))
	_status = deps.get("status_effect_state", null) as Object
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
	cooldowns_paused = bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step
	cast_remaining = maxf(0.0, cast_remaining - step)
	charge_flash = maxf(0.0, charge_flash - step)
	hit_immunity = maxf(0.0, hit_immunity - step)
	for index in range(flashes.size() - 1, -1, -1):
		flashes[index]["remaining"] = float(flashes[index]["remaining"]) - step
		if float(flashes[index]["remaining"]) <= 0.0:
			flashes.remove_at(index)
	portal_remaining = maxf(0.0, portal_remaining - step)
	if portal_warning > 0.0:
		portal_warning = maxf(0.0, portal_warning - step)
		if portal_warning <= 0.0:
			portal_remaining = PORTAL_DURATION
	for shard: Dictionary in shards:
		if bool(shard["player_pending"]):
			continue
		shard["prev"] = shard["pos"]
		shard["pos"] = (shard["pos"] as Vector2) + Vector2(0.0, SHARD_SPEED * step)
		shard["player_pending"] = _segment_ratio(shard["prev"], shard["pos"], player_rect(context).grow_individual(SHARD_HALF.x, SHARD_HALF.y, SHARD_HALF.x, SHARD_HALF.y)) >= 0.0
	for index in range(shards.size() - 1, -1, -1):
		if (shards[index]["pos"] as Vector2).y > 800.0 and not bool(shards[index]["player_pending"]):
			shards.remove_at(index)
	if shard_warning > 0.0:
		shard_warning = maxf(0.0, shard_warning - step)
		if shard_warning <= 0.0:
			for index in range(SHARD_X_AUTHORED.size()):
				var pos := Vector2(shard_x(index), SHARD_SPAWN_Y)
				shards.append({"id": index, "cycle": cycle, "pos": pos, "prev": pos, "player_pending": false})
	if not cooldowns_paused:
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		portal_cooldown = maxf(0.0, portal_cooldown - cooldown_step)
		shard_cooldown = maxf(0.0, shard_cooldown - cooldown_step)
		charge_cooldown = maxf(0.0, charge_cooldown - cooldown_step)
		if portal_cooldown <= 0.0 and _can_auto():
			portal_cooldown = PORTAL_COOLDOWN
			if not Parry.try_parry("mukhyeon_mirror_gate", "쌍경전이", context, deps):
				cycle += 1
				portal_warning = PORTAL_WARNING
				cast_remaining = PORTAL_WARNING
				_play(deps, "play_throw_before")
		if shard_cooldown <= 0.0 and _can_auto():
			shard_cooldown = SHARD_COOLDOWN
			if not Parry.try_parry("mukhyeon_shard_rain", "파경비", context, deps):
				cycle += 1
				shard_warning = SHARD_WARNING
				cast_remaining = SHARD_WARNING
				_play(deps, "play_throw_before")
	return {"stage5_mukhyeon_active": true}

func _can_auto() -> bool:
	return portal_warning <= 0.0 and portal_remaining <= 0.0 and shard_warning <= 0.0 and shards.is_empty()

func register_boss_contact(context: Dictionary, deps: Dictionary = {}) -> float:
	if not collision_enabled or cooldowns_paused or charge_cooldown > 0.0 or is_frozen(context) or boss_disabled(context):
		return 1.0
	charge_cooldown = CHARGE_COOLDOWN
	if Parry.try_parry("mukhyeon_tempered_hit", "경화타", context, deps):
		return 1.0
	charge_flash = 0.4
	_play(deps, "play_wall_hit", 12.0)
	return CHARGE_MULTIPLIER

func portal_rect(index: int) -> Rect2:
	return Rect2(Vector2(portal_x(index), PORTAL_Y) - PORTAL_HALF, PORTAL_HALF * 2.0)

func query_collision(from: Vector2, to: Vector2, velocity: Vector2, ball_size: float) -> Dictionary:
	if not collision_enabled:
		return {}
	var best := {}
	var best_ratio := 2.0
	var radius := ball_size * 0.5
	if portal_remaining > 0.0 and velocity.y < -0.1:
		for index in range(PORTAL_X_RATIO.size()):
			var center := Vector2(portal_x(index), PORTAL_Y)
			var ratio := _segment_ratio(from, to, portal_rect(index).grow(radius))
			if ratio >= 0.0 and ratio < best_ratio:
				best_ratio = ratio
				var point := from.lerp(to, ratio)
				# 반대 거울 아래로 나와 플레이어 쪽으로 되쏘아진다. 거울 위로 상승 방향
				# 그대로 내보내면 묵현이 제 초식에 실점한다 (사용자 2026-09-22).
				var exit_pos := Vector2(portal_x(1 - index) + clampf(point.x - center.x, -PORTAL_HALF.x, PORTAL_HALF.x), PORTAL_Y + PORTAL_HALF.y + radius + 2.0)
				best = {"event": "stage5_mukhyeon_portal", "cycle": cycle, "ball_pos": exit_pos, "ball_vel": Vector2(velocity.x, absf(velocity.y)), "entry": point}
	for shard: Dictionary in shards:
		var previous: Vector2 = shard["prev"]
		var current: Vector2 = shard["pos"]
		var half := SHARD_HALF + Vector2.ONE * radius
		var ratio := _segment_ratio(from - previous, to - current, Rect2(-half, half * 2.0))
		if ratio >= 0.0 and ratio < best_ratio:
			best_ratio = ratio
			best = {"event": "stage5_mukhyeon_shard", "cycle": shard["cycle"], "shard_id": shard["id"], "ball_pos": from.lerp(to, ratio), "ball_vel": velocity}
	return best

func commit_collision(hit: Dictionary, deps: Dictionary = {}) -> bool:
	if not collision_enabled or int(hit.get("cycle", -1)) != cycle:
		return false
	if str(hit.get("event", "")) == "stage5_mukhyeon_portal":
		if portal_remaining <= 0.0:
			return false
		portal_remaining = 0.0
		portal_uses += 1
		flashes.append({"pos": hit["entry"], "remaining": 0.3, "portal": true})
		flashes.append({"pos": hit["ball_pos"], "remaining": 0.3, "portal": true})
		_play(deps, "play_throw_before")
		return true
	if str(hit.get("event", "")) != "stage5_mukhyeon_shard":
		return false
	for index in range(shards.size()):
		if int(shards[index]["id"]) == int(hit.get("shard_id", -1)):
			flashes.append({"pos": shards[index]["pos"], "remaining": 0.3, "portal": false})
			shards.remove_at(index)
			shards_blocked += 1
			_play(deps, "play_wall_hit", 8.0)
			return true
	return false

func resolve_player_hits(context: Dictionary, deps: Dictionary = {}) -> void:
	if not collision_enabled or is_frozen(context):
		return
	for index in range(shards.size() - 1, -1, -1):
		if not bool(shards[index]["player_pending"]):
			continue
		shards.remove_at(index)
		if hit_immunity <= 0.0 and not player_immune(context, deps):
			hit_immunity = 0.7
			if is_instance_valid(_status):
				_status.apply_status("player", "stun", 12.0, {"cleansable": true}, "mukhyeon_shard")

func get_actor_draw_context() -> Dictionary:
	# portal_x / shard_x are the cached arrays the collision rects use, so the FX
	# host stamps and the judgement rects share one width formula.
	return {"stage5_mukhyeon_active": true, "stage5_mukhyeon": {"portal_warning": portal_warning, "portal_remaining": portal_remaining, "shard_warning": shard_warning, "shards": shards, "flashes": flashes, "charge_ready": charge_cooldown <= 0.0, "charge_flash": charge_flash, "cast_remaining": cast_remaining, "clock_sec": clock_sec, "width": _field_width, "portal_x": _portal_x, "shard_x": _shard_x}}

func get_hud_context() -> Dictionary:
	return {"stage5_boss_skill_hud_active": true, "stage5_boss_skill_hud_boss_name": "흑경술사 묵현", "stage5_boss_skill_hud_skills": [
		_skill("mukhyeon_mirror_gate", "쌍경전이", "올라가는 공이 거울에 닿으면 반대편 거울 아래로 되쏘아집니다. 속도는 그대로이니 받을 자리를 다시 잡으세요.", portal_cooldown, PORTAL_COOLDOWN, portal_warning > 0.0 or portal_remaining > 0.0, false),
		_skill("mukhyeon_shard_rain", "파경비", "내려오는 거울 파편을 공으로 깨거나 사이로 피하세요.", shard_cooldown, SHARD_COOLDOWN, shard_warning > 0.0 or not shards.is_empty(), false),
		_skill("mukhyeon_tempered_hit", "경화타", "손거울이 빛나면 다음 보스 타구가 18% 빨라집니다. 미리 받는 위치를 잡으세요.", charge_cooldown, CHARGE_COOLDOWN, charge_flash > 0.0, true),
	]}

func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool, on_hit: bool) -> Dictionary:
	var ready := remaining <= 0.0 and not active and collision_enabled and not cooldowns_paused and (on_hit or _can_auto())
	return {"id": id, "name": title, "label": title, "description": description, "trigger": "다음 보스 타격" if on_hit else "자동", "status": "casting" if active else ("ready" if ready else "charging"), "ready": ready, "active": active, "cooldown_remaining": remaining, "cooldown_total": total, "progress": 1.0 if active else clampf(1.0 - remaining / total, 0.0, 1.0), "color": Color("b297d5"), "cooldown_contract": "time", "initial_ready_allowed": false, "trigger_type": "on_boss_hit" if on_hit else "instant", "trigger_chance": 1.0}

func is_frozen(context: Dictionary) -> bool:
	for key in FREEZE_KEYS:
		if bool(context.get(key, false)):
			return true
	return false

func boss_disabled(context: Dictionary) -> bool:
	if is_instance_valid(_status) and _status.has_method("has_status") and bool(_status.has_status("boss", "stun")):
		return true
	return float(context.get("boss_stun_timer", context.get("boss_stunned_timer", 0.0))) > 0.0 or bool(context.get("status_boss_stunned", false)) or bool(context.get("active_item_boss_stun_active", false)) or bool(context.get("boss_confused", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false))

func player_immune(context: Dictionary, deps: Dictionary) -> bool:
	if Parry.is_active(context, deps) or bool(context.get("boss_skill_immune", false)) or bool(context.get("active_item_boss_skill_immune", false)):
		return true
	var runtime: Object = deps.get("active_item_runtime", null) as Object
	if runtime != null:
		for method in ["is_boss_skill_immune", "is_player_boss_skill_immune", "is_magic_anti_active"]:
			if runtime.has_method(method) and bool(runtime.call(method)):
				return true
	var cleanse: Object = deps.get("smasher_cleanse_state", null) as Object
	return cleanse != null and cleanse.has_method("is_active") and bool(cleanse.is_active())

func player_rect(context: Dictionary) -> Rect2:
	var size: Vector2 = context.get("player_paddle_size", Vector2(155.0, 50.0))
	var fallback := Vector2((_field_width - size.x) * 0.5, 690.0)
	return Rect2(context.get("player_pos", fallback), size)

func _segment_ratio(from: Vector2, to: Vector2, rect: Rect2) -> float:
	var delta := to - from
	var low := 0.0
	var high := 1.0
	for axis in range(2):
		if absf(delta[axis]) < 0.00001:
			if from[axis] < rect.position[axis] or from[axis] > rect.end[axis]:
				return -1.0
			continue
		var first := (rect.position[axis] - from[axis]) / delta[axis]
		var last := (rect.end[axis] - from[axis]) / delta[axis]
		low = maxf(low, minf(first, last))
		high = minf(high, maxf(first, last))
		if low > high:
			return -1.0
	return low

func _play(deps: Dictionary, method: String, value: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null or not audio.has_method(method):
		return
	if value == null:
		audio.call(method)
	else:
		audio.call(method, value)
