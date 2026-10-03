extends RefCounted

const Parry := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const Slow := preload("res://scripts/status/boss_slow_tiers.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const THUNDER_INITIAL := 3.0
const THUNDER_COOLDOWN := 14.0
const WAVE_INITIAL := 7.0
const WAVE_COOLDOWN := 12.0
const COUNTER_INITIAL := 11.0
const COUNTER_COOLDOWN := 18.0
const STRIKE_WARNING := 1.0
const STRIKE_DURATION := 0.22
const STRIKE_WIDTH := 58.0
# 낙뢰 지점은 전장 양 끝에서 이만큼 안쪽으로 붙는다(760 전장의 옛 60~700 클램프와 같은 여백).
const STRIKE_EDGE_MARGIN := 60.0
const WAVE_WARNING := 0.7
const WAVE_SPEED := 230.0
const COUNTER_DURATION := 2.4
# 삼박낙뢰·진동파 피격은 둘 다 감전 경직: 일반 stun 과 같은 행동 불능이지만
# `electric_stun` 플래그로 별 대신 감전 연출(몸 떨림·청백 틴트·아크·"감전" 띠)을 낸다.
# 지속은 보스 감전(천뢰진경 1.0s·뇌령주 0.8s)에 맞춰 감전 루프 소리가 들릴 길이로.
const THUNDER_STUN_FRAMES := 30.0
# 진동파는 몸으로 못 피하고 공으로만 끊는 대신 놓친 대가를 낙뢰보다 크게(0.8s).
const WAVE_STUN_FRAMES := 48.0
const SHOCK_SOURCES := ["ure_thunder", "ure_wave"]
const ELECTRIC_STUN_DATA := {"cleansable": true, "electric_stun": true, "suppress_stun_stars": true, "visual": "ure_thunder"}
const FREEZE_KEYS := ["stopwatch_freeze_active", "active_item_stopwatch_freeze_active", "perk_resume_freeze_active", "power_smashing_freeze_active", "viper_dmk_freeze_active", "viper_nerve_strike_freeze_active"]

# 전장 폭(context.width). 낙뢰 겨냥·진동파 가로 판정·FX 클립이 모두 이 값을 쓴다(760 고정 금지, 코덱스 리뷰 P1).
var field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
var thunder_cooldown := THUNDER_INITIAL
var wave_cooldown := WAVE_INITIAL
var counter_cooldown := COUNTER_INITIAL
var strikes: Array[Dictionary] = []
var wave_warning := 0.0
var wave_active := false
var wave_y := 130.0
var wave_prev_y := 130.0
var wave_player_pending := false
var wave_id := 0
var waves_blocked := 0
var break_flash := 0.0
var counter_remaining := 0.0
var counter_consumed := false
var weakness_remaining := 0.0
var cast_remaining := 0.0
var clock_sec := 0.0
var hit_immunity := 0.0
var collision_enabled := false
var cooldowns_paused := false
var _status: Object
var _audio: Object
# 감전 루프(electricshock.wav)는 보스 감전과 공유하는 플레이어 하나라 에지에서만
# play/stop 한다. 매 프레임 stop 을 부르면 뇌령주가 켠 보스 감전 소리를 끊는다.
var _shock_loop_active := false

func reset() -> void:
	reset_round()
	thunder_cooldown = THUNDER_INITIAL
	wave_cooldown = WAVE_INITIAL
	counter_cooldown = COUNTER_INITIAL
	clock_sec = 0.0
	waves_blocked = 0
	wave_id += 1

func reset_round() -> void:
	strikes.clear()
	wave_warning = 0.0
	wave_active = false
	wave_player_pending = false
	break_flash = 0.0
	counter_remaining = 0.0
	counter_consumed = false
	weakness_remaining = 0.0
	cast_remaining = 0.0
	hit_immunity = 0.0
	collision_enabled = false
	if is_instance_valid(_status):
		_status.clear_status("player", "stun", "ure_thunder")
		_status.clear_status("player", "stun", "ure_wave")
		_status.clear_status("boss", "slow", "ure_opening")
	_sync_shock_audio(false)

func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 0)) != 4 or str(context.get("stage_boss_variant", "")) != "ure":
		reset()
		return {}
	_status = deps.get("status_effect_state", null) as Object
	_audio = deps.get("audio", deps.get("game_audio", null)) as Object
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
	cooldowns_paused = bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step
	cast_remaining = maxf(0.0, cast_remaining - step)
	break_flash = maxf(0.0, break_flash - step)
	hit_immunity = maxf(0.0, hit_immunity - step)
	weakness_remaining = maxf(0.0, weakness_remaining - step)
	_update_strikes(step, context, deps)
	if counter_remaining > 0.0:
		counter_remaining = maxf(0.0, counter_remaining - step)
		if counter_remaining <= 0.0 and not counter_consumed:
			weakness_remaining = 1.2
			if is_instance_valid(_status):
				_status.apply_status("boss", "slow", 72.0, {"multiplier": Slow.WEAK}, "ure_opening")
	if wave_active and not wave_player_pending:
		wave_prev_y = wave_y
		wave_y += WAVE_SPEED * step
		var player := player_rect(context)
		# The post-motion stage callback resolves player contact, so the ball
		# can intercept this wave during the same physics frame first.
		wave_player_pending = wave_prev_y <= player.end.y + 12.0 and wave_y >= player.position.y - 12.0
		if wave_y > 790.0 and not wave_player_pending:
			wave_active = false
	if wave_warning > 0.0:
		wave_warning = maxf(0.0, wave_warning - step)
		if wave_warning <= 0.0:
			wave_active = true
			wave_y = 130.0
			wave_prev_y = wave_y
			wave_id += 1
	if not cooldowns_paused:
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		thunder_cooldown = maxf(0.0, thunder_cooldown - cooldown_step)
		wave_cooldown = maxf(0.0, wave_cooldown - cooldown_step)
		counter_cooldown = maxf(0.0, counter_cooldown - cooldown_step)
		if thunder_cooldown <= 0.0 and _can_start():
			thunder_cooldown = THUNDER_COOLDOWN
			if not Parry.try_parry("ure_triple_thunder", "삼박낙뢰", context, deps):
				var center := player_rect(context).get_center().x
				for index in range(3):
					var x := clamp_strike_x(center + float(index - 1) * 180.0)
					strikes.append({"x": x, "remaining": STRIKE_WARNING + float(index) * 0.9, "age": 0.0, "fired": false, "hit": false})
				cast_remaining = 0.65
				_play(deps, "play_throw_before")
		if wave_cooldown <= 0.0 and _can_start():
			wave_cooldown = WAVE_COOLDOWN
			if not Parry.try_parry("ure_shock_wave", "진동파", context, deps):
				wave_warning = WAVE_WARNING
				cast_remaining = WAVE_WARNING
				_play(deps, "play_throw_before")
		if counter_cooldown <= 0.0 and _can_start():
			counter_cooldown = COUNTER_COOLDOWN
			if not Parry.try_parry("ure_drum_counter", "뇌고반격", context, deps):
				counter_remaining = COUNTER_DURATION
				counter_consumed = false
	_sync_shock_audio(is_player_shocked())
	return {"stage4_ure_active": true}

func is_player_shocked() -> bool:
	if not is_instance_valid(_status) or not _status.has_method("get_status_source"):
		return false
	for source: String in SHOCK_SOURCES:
		var entry: Dictionary = _status.get_status_source("player", "stun", source)
		if not entry.is_empty() and float(entry.get("remaining_frames", 0.0)) > 0.0:
			return true
	return false

func _sync_shock_audio(active: bool) -> void:
	if _shock_loop_active == active:
		return
	_shock_loop_active = active
	if _audio == null:
		return
	if _audio.has_method("sync_electric_shock_loop"):
		_audio.sync_electric_shock_loop(active)
	elif active and _audio.has_method("play_electric_shock_loop"):
		_audio.play_electric_shock_loop()
	elif not active and _audio.has_method("stop_electric_shock_loop"):
		_audio.stop_electric_shock_loop()

func _can_start() -> bool:
	return cast_remaining <= 0.0 and strikes.is_empty() and wave_warning <= 0.0 and not wave_active and counter_remaining <= 0.0 and weakness_remaining <= 0.0

func _update_strikes(step: float, context: Dictionary, deps: Dictionary) -> void:
	for index in range(strikes.size() - 1, -1, -1):
		var strike: Dictionary = strikes[index]
		if not bool(strike["fired"]):
			strike["remaining"] = maxf(0.0, float(strike["remaining"]) - step)
			if float(strike["remaining"]) > 0.0:
				continue
			strike["fired"] = true
			_play(deps, "play_wall_hit", 12.0)
		else:
			strike["age"] = float(strike["age"]) + step
		if float(strike["age"]) >= STRIKE_DURATION:
			strikes.remove_at(index)
			continue
		var zone := Rect2(float(strike["x"]) - STRIKE_WIDTH * 0.5, 0.0, STRIKE_WIDTH, 750.0)
		if not bool(strike["hit"]) and zone.intersects(player_rect(context)):
			strike["hit"] = true
			if hit_immunity <= 0.0 and not player_immune(context, deps):
				hit_immunity = 0.8
				if is_instance_valid(_status):
					_status.apply_status("player", "stun", THUNDER_STUN_FRAMES, ELECTRIC_STUN_DATA.duplicate(), "ure_thunder")

func register_boss_hit(context: Dictionary, deps: Dictionary = {}) -> bool:
	if not collision_enabled or cooldowns_paused or is_frozen(context) or boss_disabled(context) or counter_remaining <= 0.0 or counter_consumed:
		return false
	counter_consumed = true
	counter_remaining = 0.0
	if Parry.try_parry("ure_drum_counter", "뇌고반격", context, deps):
		return false
	strikes.append({"x": clamp_strike_x(player_rect(context).get_center().x), "remaining": STRIKE_WARNING, "age": 0.0, "fired": false, "hit": false, "counter": true})
	cast_remaining = 0.6
	_play(deps, "play_throw_before")
	return true

func query_wave_collision(from: Vector2, to: Vector2, velocity: Vector2, ball_size: float) -> Dictionary:
	if not collision_enabled or not wave_active:
		return {}
	var radius := 10.0 + ball_size * 0.5
	var low := minf(wave_prev_y, wave_y) - radius
	var high := maxf(wave_prev_y, wave_y) + radius
	var ratio := 0.0
	if from.y < low:
		if to.y < low or to.y <= from.y:
			return {}
		ratio = (low - from.y) / (to.y - from.y)
	elif from.y > high:
		if to.y > high or to.y >= from.y:
			return {}
		ratio = (high - from.y) / (to.y - from.y)
	var point := from.lerp(to, ratio)
	if point.x < 0.0 or point.x > field_width:
		return {}
	return {"event": "stage4_ure_wave", "wave_id": wave_id, "ball_pos": point, "ball_vel": velocity}

func commit_wave_collision(hit: Dictionary) -> bool:
	if not collision_enabled or not wave_active or int(hit.get("wave_id", -1)) != wave_id or str(hit.get("event", "")) != "stage4_ure_wave":
		return false
	wave_active = false
	wave_player_pending = false
	waves_blocked += 1
	break_flash = 0.3
	return true

func resolve_ball_collision(_scene: Dictionary, context: Dictionary, deps: Dictionary = {}) -> bool:
	if not collision_enabled or not wave_active or not wave_player_pending or is_frozen(context):
		return false
	wave_active = false
	wave_player_pending = false
	if not player_immune(context, deps) and is_instance_valid(_status):
		_status.apply_status("player", "stun", WAVE_STUN_FRAMES, ELECTRIC_STUN_DATA.duplicate(), "ure_wave")
	return false

func get_actor_draw_context() -> Dictionary:
	return {"stage4_ure_active": true, "stage4_ure": {"field_width": field_width, "strikes": strikes, "wave_warning": wave_warning, "wave_active": wave_active, "wave_y": wave_y, "break_flash": break_flash, "counter_remaining": counter_remaining, "weakness_remaining": weakness_remaining, "cast_remaining": cast_remaining, "clock_sec": clock_sec}}

func get_hud_context() -> Dictionary:
	return {"stage4_ponk_gauge_visible": false, "stage4_ponk_boss_skill_hud_active": true, "stage4_ponk_boss_skill_hud_boss_name": "뇌고장군 우레", "stage4_ponk_boss_skill_hud_skills": [
		_skill("ure_triple_thunder", "삼박낙뢰", "예고된 세 곳에 차례로 번개가 떨어집니다. 맞으면 잠시 감전됩니다.", thunder_cooldown, THUNDER_COOLDOWN, _has_strike(false)),
		_skill("ure_shock_wave", "진동파", "내려오는 충격파를 공으로 끊으세요. 놓치면 잠시 감전됩니다.", wave_cooldown, WAVE_COOLDOWN, wave_warning > 0.0 or wave_active),
		_skill("ure_drum_counter", "뇌고반격", "반격 자세 중 타격하면 발밑에 낙뢰를 예고합니다. 타격 없이 끝나면 우레가 잠시 느려집니다.", counter_cooldown, COUNTER_COOLDOWN, counter_remaining > 0.0 or _has_strike(true)),
	]}

func _has_strike(counter: bool) -> bool:
	for strike: Dictionary in strikes:
		if bool(strike.get("counter", false)) == counter:
			return true
	return false

func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool) -> Dictionary:
	var ready := remaining <= 0.0 and not active and collision_enabled and not cooldowns_paused and _can_start()
	return {"id": id, "name": title, "label": title, "description": description, "trigger": "자동 자세 · 타격 시 반격" if id == "ure_drum_counter" else "자동", "status": "casting" if active else ("ready" if ready else "charging"), "ready": ready, "active": active, "cooldown_remaining": remaining, "cooldown_total": total, "progress": 1.0 if active else clampf(1.0 - remaining / total, 0.0, 1.0), "color": Color("d4b572"), "cooldown_contract": "time", "initial_ready_allowed": false, "trigger_type": "instant", "trigger_chance": 1.0}

static func width_of(context: Dictionary) -> float:
	return maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))

func clamp_strike_x(x: float) -> float:
	return clampf(x, STRIKE_EDGE_MARGIN, maxf(STRIKE_EDGE_MARGIN, field_width - STRIKE_EDGE_MARGIN))

func is_frozen(context: Dictionary) -> bool:
	for key in FREEZE_KEYS:
		if bool(context.get(key, false)):
			return true
	return false

func boss_disabled(context: Dictionary) -> bool:
	if is_instance_valid(_status) and bool(_status.has_status("boss", "stun")):
		return true
	return float(context.get("boss_stun_timer", 0.0)) > 0.0 or bool(context.get("status_boss_stunned", false)) or bool(context.get("active_item_boss_stun_active", false)) or bool(context.get("boss_confused", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false))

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
	return Rect2(context.get("player_pos", Vector2(302.5, 690.0)), context.get("player_paddle_size", Vector2(155.0, 50.0)))

func _play(deps: Dictionary, method: String, value: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null or not audio.has_method(method):
		return
	if value == null:
		audio.call(method)
	else:
		audio.call(method, value)
