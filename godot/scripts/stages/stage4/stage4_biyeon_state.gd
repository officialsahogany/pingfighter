extends RefCounted

const ParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const BossFullSkillCutinState := preload("res://scripts/stages/common/boss_full_skill_cutin_state.gd")
const PlayerKnockbackImmunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")

# Skill 1: 횡풍베기 (Crosswind)
const WIND_INITIAL := 2.5
const WIND_COOLDOWN := 10.0
const WIND_WARNING := 1.0
const WIND_DURATION := 3.0
const WIND_Y := 350.0
const WIND_INITIAL_DEFLECT_DEG := 6.0
const WIND_CURVE_TOTAL_DEG := 52.0
const WIND_CURVE_HOOK_TOTAL_DEG := 68.0
const WIND_CURVE_MAX_ANGLE_DEG := 68.0
const WIND_CURVE_DURATION := 0.34
const WIND_ENRAGED_INITIAL_DEFLECT_DEG := 14.0
const WIND_ENRAGED_CURVE_DURATION := 0.50
const WIND_ENRAGED_FIRST_BREAK_DEG := 68.0
const WIND_ENRAGED_COUNTER_SNAP_DEG := 108.0
const WIND_ENRAGED_MAX_ANGLE_DEG := 74.0
const WIND_CURVE_TRAIL_FADE_DURATION := 0.36
const WIND_CURVE_TRAIL_MAX := 30
const WIND_DEFLECT_FX_DURATION := 0.42
const WIND_HIT_PULSE_DURATION := 0.30

# Skill 2 (Ultimate with Cut-in): 청풍 회오리 (Azure Vortex — grows from left/right floor & roams)
const VORTEX_INITIAL := 7.0
const VORTEX_COOLDOWN := 15.0
const VORTEX_SLASH_DURATION := 0.55
const VORTEX_SPAWN_AT_SLASH_REMAINING := 0.28
const VORTEX_DURATION := 4.4
const VORTEX_GROW_DURATION := 1.15
const VORTEX_SHRINK_DURATION := 0.55
const VORTEX_MIN_SCALE := 0.28
const VORTEX_RADIUS := 94.0
const VORTEX_ENRAGED_SIZE_MULTIPLIER := 1.5
const VORTEX_Y := 615.0
const VORTEX_ROAM_Y_MIN := 595.0
const VORTEX_ROAM_Y_MAX := 640.0
const VORTEX_ROAM_SPEED_MIN := 185.0
const VORTEX_ROAM_SPEED_MAX := 340.0
const VORTEX_ROAM_TRAIL_MAX := 14
const VORTEX_PLAYER_TOSS_DURATION := 1.05
const VORTEX_PLAYER_TOSS_ARC_HEIGHT := 125.0
const VORTEX_ENRAGED_PLAYER_TOSS_DURATION := 1.25
const VORTEX_ENRAGED_PLAYER_TOSS_ARC_HEIGHT := 142.0
const VORTEX_PLAYER_IMMUNITY := 1.05
const VORTEX_BALL_SPIN_DURATION := 0.36
const VORTEX_BALL_REENTRY_CD := 0.45
const VORTEX_BALL_MIN_SPEED := 10.5
const VORTEX_BALL_LAUNCH_BOOST := 1.06

# Skill 3: 바람장막 (Wind Veil — aura + 50% move speed + Serin-class vertical flight)
const VEIL_INITIAL := 10.0
const VEIL_COOLDOWN := 17.0
const VEIL_CAST_DURATION := 0.45
const VEIL_DURATION := 5.0
const VEIL_ENRAGED_DURATION := 8.0
const VEIL_SPEED_MULTIPLIER := 1.5
const VEIL_MAX_DEPTH := 200.0
const VEIL_VERTICAL_SPEED := 260.0
const VEIL_RETURN_SPEED := 300.0
const VEIL_RETARGET_MIN := 0.48
const VEIL_RETARGET_MAX := 0.92

const FREEZE_KEYS := [
	"stopwatch_freeze_active",
	"active_item_stopwatch_freeze_active",
	"perk_resume_freeze_active",
	"power_smashing_freeze_active",
	"viper_dmk_freeze_active",
	"viper_nerve_strike_freeze_active",
]

var rng := RandomNumberGenerator.new()
var full_skill_cutin_state := BossFullSkillCutinState.new()

# Playfield width tracked from context.width (supports both 760 and 1334 wide fields).
var field_width := WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
var wind_cooldown := WIND_INITIAL
var vortex_cooldown := VORTEX_INITIAL
var veil_cooldown := VEIL_INITIAL

# Crosswind state
var enraged_active := false
var wind_remaining := 0.0
var wind_enraged := false
var wind_direction := 1
var wind_hit_pulse := 0.0
var wind_curve_remaining := 0.0
var wind_curve_enraged := false
var wind_curve_duration := WIND_CURVE_DURATION
var wind_curve_direction := 1
var wind_curve_vertical_sign := 1.0
var wind_curve_total_rad := 0.0
var wind_curve_ball_pos := Vector2.ZERO
var wind_curve_ball_vel := Vector2.ZERO
var wind_curve_trail: Array[Vector2] = []
var wind_curve_trail_fade := 0.0
var wind_deflections: Array[Dictionary] = []
var wind_cycle := 0
var wind_contacts := 0

# Azure Vortex (Ultimate) state
var vortex_slash_remaining := 0.0
var vortex_spawn_pending := false
var vortex_remaining := 0.0
var vortex_enraged := false
var vortex_pos := Vector2(380.0, VORTEX_Y)
var vortex_spawn_side := -1
var vortex_scale := VORTEX_MIN_SCALE
var vortex_roam_target := Vector2(380.0, VORTEX_Y)
var vortex_roam_retarget_timer := 0.0
var vortex_roam_trail: Array[Vector2] = []
var vortex_cycle := 0
var vortex_player_toss_remaining := 0.0
var vortex_player_toss_duration := VORTEX_PLAYER_TOSS_DURATION
var vortex_player_toss_arc_height := VORTEX_PLAYER_TOSS_ARC_HEIGHT
var vortex_player_toss_start := Vector2.ZERO
var vortex_player_toss_target_x := 302.5
var vortex_player_toss_floor_y := 690.0
var vortex_player_toss_pos := Vector2.ZERO
var vortex_player_immunity := 0.0
var vortex_player_toss_count := 0
var vortex_ball_spin_remaining := 0.0
var vortex_ball_spin_angle := 0.0
var vortex_ball_spin_start_radius := 44.0
var vortex_ball_saved_speed := VORTEX_BALL_MIN_SPEED
var vortex_ball_pos := Vector2.ZERO
var vortex_ball_trail: Array[Vector2] = []
var vortex_ball_reentry_cd := 0.0
var vortex_ball_force_release := false
var vortex_ball_contacts := 0

# Wind Veil (Aura + vertical flight) state
var veil_remaining := 0.0
var veil_enraged := false
var veil_offset_y := 0.0
var veil_target_offset_y := 0.0
var veil_retarget_timer := 0.0
var veil_boss_base_y := 25.0
var veil_boss_base_y_set := false
var veil_boss_pos := Vector2(330.0, 25.0)
var veil_boss_size := Vector2(100.0, 40.0)
var veil_casts := 0

# Shared pose/lifecycle state
var cast_remaining := 0.0
var clock_sec := 0.0
var collision_enabled := false
var _cooldowns_paused := false
var _status_owner: Object = null


func _init() -> void:
	rng.randomize()


func reset() -> void:
	reset_round()
	wind_cooldown = WIND_INITIAL
	vortex_cooldown = VORTEX_INITIAL
	veil_cooldown = VEIL_INITIAL
	clock_sec = 0.0
	wind_cycle = 0
	wind_contacts = 0
	vortex_cycle = 0
	vortex_player_toss_count = 0
	vortex_ball_contacts = 0
	veil_casts = 0
	veil_boss_base_y = 25.0
	veil_boss_base_y_set = false


func reset_round() -> void:
	full_skill_cutin_state.reset()
	wind_remaining = 0.0
	wind_enraged = false
	wind_hit_pulse = 0.0
	wind_curve_remaining = 0.0
	wind_curve_enraged = false
	wind_curve_duration = WIND_CURVE_DURATION
	wind_curve_vertical_sign = 1.0
	wind_curve_total_rad = 0.0
	wind_curve_ball_pos = Vector2.ZERO
	wind_curve_ball_vel = Vector2.ZERO
	wind_curve_trail.clear()
	wind_curve_trail_fade = 0.0
	wind_deflections.clear()
	vortex_slash_remaining = 0.0
	vortex_spawn_pending = false
	vortex_remaining = 0.0
	vortex_enraged = false
	vortex_scale = VORTEX_MIN_SCALE
	vortex_roam_retarget_timer = 0.0
	vortex_roam_trail.clear()
	vortex_player_toss_remaining = 0.0
	vortex_player_toss_duration = VORTEX_PLAYER_TOSS_DURATION
	vortex_player_toss_arc_height = VORTEX_PLAYER_TOSS_ARC_HEIGHT
	vortex_player_immunity = 0.0
	vortex_ball_spin_remaining = 0.0
	vortex_ball_trail.clear()
	vortex_ball_reentry_cd = 0.0
	vortex_ball_force_release = false
	veil_remaining = 0.0
	veil_enraged = false
	veil_offset_y = 0.0
	veil_target_offset_y = 0.0
	veil_retarget_timer = 0.0
	cast_remaining = 0.0
	collision_enabled = false


func is_full_skill_cutin_active() -> bool:
	return full_skill_cutin_state.is_active()


func advance_full_skill_cutin(delta: float) -> void:
	full_skill_cutin_state.advance(delta)


func cancel_full_skill_cutin() -> void:
	full_skill_cutin_state.reset()


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if int(context.get("current_stage", 1)) != 4 or str(context.get("stage_boss_variant", "")) != "biyeon":
		reset()
		return {}
	_status_owner = deps.get("status_effect_state", null) as Object
	enraged_active = bool(context.get("enraged_boss_active", context.get("boss_enraged", false)))
	field_width = width_of(context)
	var bpos: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	var bsize: Vector2 = context.get("boss_paddle_size", Vector2(float(context.get("boss_paddle_width", 100.0)), float(context.get("boss_hitbox_height", 40.0))))
	veil_boss_pos = bpos
	veil_boss_size = bsize
	if not veil_boss_base_y_set:
		veil_boss_base_y = bpos.y
		veil_boss_base_y_set = true
	if not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		reset_round()
		return {}
	if is_full_skill_cutin_active():
		collision_enabled = false
		return {"stage4_biyeon_active": true, "stage4_biyeon_cutin_active": true}
	if is_frozen(context):
		collision_enabled = false
		return {}
	if boss_disabled(context):
		var release_ball := vortex_ball_spin_remaining > 0.0 or vortex_ball_force_release
		var saved_speed := vortex_ball_saved_speed
		var saved_vortex_pos := vortex_pos
		reset_round()
		if release_ball:
			vortex_ball_force_release = true
			vortex_ball_saved_speed = saved_speed
			vortex_pos = saved_vortex_pos
		return {}
	collision_enabled = true
	_cooldowns_paused = bool(context.get("active_item_boss_skill_cooldown_paused", context.get("active_item_tear_gas_cooldown_pause_active", false))) or bool(context.get("lingpet_star_coil_freeze_boss_skill_cd", false))
	var step := clampf(delta, 0.0, 0.1)
	clock_sec += step

	# Crosswind timers & FX decay
	wind_remaining = maxf(0.0, wind_remaining - step)
	wind_hit_pulse = maxf(0.0, wind_hit_pulse - step)
	if wind_curve_remaining <= 0.0 and wind_curve_trail_fade > 0.0:
		wind_curve_trail_fade = maxf(0.0, wind_curve_trail_fade - step)
		if wind_curve_trail_fade <= 0.0:
			wind_curve_trail.clear()
	for index in range(wind_deflections.size() - 1, -1, -1):
		wind_deflections[index]["remaining"] = float(wind_deflections[index]["remaining"]) - step
		if float(wind_deflections[index]["remaining"]) <= 0.0:
			wind_deflections.remove_at(index)

	# Shared pose & immunity timers
	cast_remaining = maxf(0.0, cast_remaining - step)
	vortex_player_immunity = maxf(0.0, vortex_player_immunity - step)
	vortex_ball_reentry_cd = maxf(0.0, vortex_ball_reentry_cd - step)

	# Azure Vortex slash & active tornado update
	_update_vortex(step, context, deps)

	# Wind Veil flight update
	_update_wind_veil(step, context)

	# Cooldown progression & skill triggers
	if not _cooldowns_paused:
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		wind_cooldown = maxf(0.0, wind_cooldown - cooldown_step)
		vortex_cooldown = maxf(0.0, vortex_cooldown - cooldown_step)
		veil_cooldown = maxf(0.0, veil_cooldown - cooldown_step)
		var busy_casting := cast_remaining > 0.0 or vortex_slash_remaining > 0.0
		if wind_cooldown <= 0.0 and wind_remaining <= 0.0 and not busy_casting:
			wind_cooldown = WIND_COOLDOWN
			if not ParryGate.try_parry("biyeon_crosswind", "횡풍베기", context, deps):
				wind_cycle += 1
				wind_direction = 1 if wind_cycle % 2 == 1 else -1
				wind_enraged = enraged_active
				wind_remaining = WIND_WARNING + WIND_DURATION
				cast_remaining = 0.6
				busy_casting = true
				_play(deps, "play_throw_before")
		if vortex_cooldown <= 0.0 and vortex_remaining <= 0.0 and vortex_slash_remaining <= 0.0 and not busy_casting:
			vortex_cooldown = VORTEX_COOLDOWN
			if not ParryGate.try_parry("biyeon_azure_vortex", "청풍 회오리", context, deps):
				_begin_azure_vortex(context, deps)
				busy_casting = true
		if veil_cooldown <= 0.0 and veil_remaining <= 0.0 and not busy_casting:
			veil_cooldown = VEIL_COOLDOWN
			if not ParryGate.try_parry("biyeon_wind_veil", "바람장막", context, deps):
				_begin_wind_veil(deps)
	return {"stage4_biyeon_active": true}


func _begin_azure_vortex(_context: Dictionary, deps: Dictionary) -> void:
	vortex_cycle += 1
	vortex_enraged = enraged_active
	vortex_spawn_side = -1 if rng.randi_range(0, 1) == 0 else 1
	var margin := _vortex_roam_margin()
	var spawn_x := margin if vortex_spawn_side < 0 else maxf(margin, field_width - margin)
	vortex_pos = Vector2(spawn_x, VORTEX_Y)
	vortex_scale = VORTEX_MIN_SCALE
	vortex_roam_trail.clear()
	vortex_roam_trail.append(vortex_pos)
	vortex_roam_target = _pick_vortex_roam_target(-vortex_spawn_side)
	vortex_roam_retarget_timer = rng.randf_range(0.75, 1.15)
	vortex_slash_remaining = VORTEX_SLASH_DURATION
	vortex_spawn_pending = true
	full_skill_cutin_state.begin()
	_play(deps, "play_full_skill_cutin")


func _begin_wind_veil(deps: Dictionary) -> void:
	veil_casts += 1
	veil_enraged = enraged_active
	cast_remaining = VEIL_CAST_DURATION
	veil_remaining = VEIL_ENRAGED_DURATION if veil_enraged else VEIL_DURATION
	veil_target_offset_y = rng.randf_range(95.0, VEIL_MAX_DEPTH * 0.88)
	veil_retarget_timer = rng.randf_range(VEIL_RETARGET_MIN, VEIL_RETARGET_MAX)
	_play(deps, "play_stage4_biyeon_wind_veil")


func _vortex_roam_margin() -> float:
	return clampf(field_width * 0.16, 90.0, 220.0)


func _pick_vortex_roam_target(prefer_dir: int = 0) -> Vector2:
	var margin := _vortex_roam_margin()
	var min_x := margin
	var max_x := maxf(min_x, field_width - margin)
	var span := max_x - min_x
	var tx := rng.randf_range(min_x, max_x)
	if span > 120.0:
		var target_dir := prefer_dir if prefer_dir != 0 else (-1 if vortex_pos.x > field_width * 0.5 else 1)
		if target_dir > 0:
			tx = rng.randf_range(clampf(vortex_pos.x + span * 0.25, min_x, max_x), max_x)
		else:
			tx = rng.randf_range(min_x, clampf(vortex_pos.x - span * 0.25, min_x, max_x))
	var ty := rng.randf_range(VORTEX_ROAM_Y_MIN, VORTEX_ROAM_Y_MAX)
	return Vector2(tx, ty)


func _current_vortex_size_mult() -> float:
	return VORTEX_ENRAGED_SIZE_MULTIPLIER if vortex_enraged else 1.0


func _current_vortex_radius() -> float:
	return VORTEX_RADIUS * _current_vortex_size_mult() * clampf(vortex_scale, VORTEX_MIN_SCALE, 1.0)


func _update_vortex(step: float, context: Dictionary, deps: Dictionary) -> void:
	if vortex_slash_remaining > 0.0:
		vortex_slash_remaining = maxf(0.0, vortex_slash_remaining - step)
		if vortex_spawn_pending and vortex_slash_remaining <= VORTEX_SPAWN_AT_SLASH_REMAINING:
			vortex_spawn_pending = false
			vortex_remaining = VORTEX_DURATION
			vortex_scale = VORTEX_MIN_SCALE
			_play(deps, "play_stage4_biyeon_azure_vortex")
	if vortex_remaining > 0.0:
		vortex_remaining = maxf(0.0, vortex_remaining - step)
		var elapsed := VORTEX_DURATION - vortex_remaining
		var grow_t := clampf(elapsed / VORTEX_GROW_DURATION, 0.0, 1.0)
		var grow_eased := 1.0 - pow(1.0 - grow_t, 2.0)
		var shrink_t := clampf(vortex_remaining / VORTEX_SHRINK_DURATION, 0.0, 1.0)
		vortex_scale = lerpf(VORTEX_MIN_SCALE, 1.0, grow_eased) * lerpf(0.25, 1.0, shrink_t)
		# Roam dynamically back and forth across the lower arena as the whirlwind grows.
		vortex_roam_retarget_timer = maxf(0.0, vortex_roam_retarget_timer - step)
		var to_target := vortex_roam_target - vortex_pos
		if to_target.length() < 36.0 or vortex_roam_retarget_timer <= 0.0:
			vortex_roam_target = _pick_vortex_roam_target(0)
			vortex_roam_retarget_timer = rng.randf_range(0.65, 1.15)
			to_target = vortex_roam_target - vortex_pos
		var roam_speed := lerpf(VORTEX_ROAM_SPEED_MIN, VORTEX_ROAM_SPEED_MAX, grow_eased)
		if to_target.length_squared() > 1.0:
			var sway := Vector2(0.0, sin(clock_sec * 5.2) * 32.0)
			vortex_pos += (to_target.normalized() * roam_speed + sway) * step
			var margin := _vortex_roam_margin()
			vortex_pos.x = clampf(vortex_pos.x, margin * 0.75, maxf(margin * 0.75, field_width - margin * 0.75))
			vortex_pos.y = clampf(vortex_pos.y, VORTEX_ROAM_Y_MIN, VORTEX_ROAM_Y_MAX)
		if vortex_roam_trail.is_empty() or vortex_roam_trail[vortex_roam_trail.size() - 1].distance_squared_to(vortex_pos) >= 64.0:
			vortex_roam_trail.append(vortex_pos)
			if vortex_roam_trail.size() > VORTEX_ROAM_TRAIL_MAX:
				vortex_roam_trail.remove_at(0)
		_check_vortex_player_hit(context, deps)
	elif not vortex_roam_trail.is_empty():
		vortex_roam_trail.clear()
	if vortex_player_toss_remaining > 0.0:
		vortex_player_toss_remaining = maxf(0.0, vortex_player_toss_remaining - step)
		var toss_dur := maxf(0.01, vortex_player_toss_duration)
		var t := clampf(1.0 - vortex_player_toss_remaining / toss_dur, 0.0, 1.0)
		var smooth_t := t * t * (3.0 - 2.0 * t)
		var ease_x := lerpf(smooth_t, 1.0 - pow(1.0 - t, 1.75), 0.35)
		var x := lerpf(vortex_player_toss_start.x, vortex_player_toss_target_x, ease_x)
		var arc_u := pow(t, 0.86)
		var arc := pow(maxf(0.0, sin(PI * arc_u)), 1.55)
		var y := vortex_player_toss_floor_y - arc * vortex_player_toss_arc_height
		vortex_player_toss_pos = Vector2(x, y)


func _check_vortex_player_hit(context: Dictionary, deps: Dictionary) -> void:
	if vortex_player_toss_remaining > 0.0 or vortex_player_immunity > 0.0:
		return
	var p_rect := player_rect(context)
	var center := p_rect.get_center()
	var hit_radius := _current_vortex_radius() + p_rect.size.x * 0.26
	if center.distance_squared_to(vortex_pos) > hit_radius * hit_radius:
		return
	if player_immune(context, deps):
		return
	if PlayerKnockbackImmunity.try_block_player_knockback(deps, context, "biyeon_azure_vortex"):
		vortex_player_immunity = 0.65
		return
	vortex_player_toss_count += 1
	vortex_player_toss_start = p_rect.position
	var floor_y := float(context.get("player_floor_y", WidthPolicy.get_player_lane_y(field_width, p_rect.size.y)))
	vortex_player_toss_floor_y = maxf(p_rect.position.y, floor_y)
	vortex_player_toss_target_x = _pick_toss_target_x(p_rect.size.x)
	vortex_player_toss_duration = VORTEX_ENRAGED_PLAYER_TOSS_DURATION if vortex_enraged else VORTEX_PLAYER_TOSS_DURATION
	vortex_player_toss_arc_height = VORTEX_ENRAGED_PLAYER_TOSS_ARC_HEIGHT if vortex_enraged else VORTEX_PLAYER_TOSS_ARC_HEIGHT
	vortex_player_toss_remaining = vortex_player_toss_duration
	vortex_player_toss_pos = p_rect.position
	vortex_player_immunity = vortex_player_toss_duration + VORTEX_PLAYER_IMMUNITY
	_play(deps, "play_stage4_biyeon_vortex_toss")


func _pick_toss_target_x(paddle_width: float) -> float:
	var side_margin := maxf(44.0, field_width * 0.16)
	var min_x := side_margin
	var max_x := maxf(min_x, field_width - paddle_width - side_margin)
	if max_x - min_x < 80.0:
		return min_x
	if vortex_enraged:
		# Enraged crimson vortex hurls the player dramatically farther toward the opposite side of the arena.
		var span := max_x - min_x
		var far_min := min_x
		var far_max := min_x + span * 0.28
		if vortex_pos.x < field_width * 0.5:
			far_min = max_x - span * 0.28
			far_max = max_x
		var best_far := rng.randf_range(far_min, far_max)
		var min_far_sep := minf(560.0, span * 0.72)
		for _attempt in range(8):
			var candidate := rng.randf_range(far_min, far_max)
			if absf((candidate + paddle_width * 0.5) - vortex_pos.x) >= min_far_sep:
				return candidate
			if absf((candidate + paddle_width * 0.5) - vortex_pos.x) > absf((best_far + paddle_width * 0.5) - vortex_pos.x):
				best_far = candidate
		return best_far
	var best_x := rng.randf_range(min_x, max_x)
	var min_sep := minf(260.0, (max_x - min_x) * 0.42)
	for _attempt in range(8):
		var candidate := rng.randf_range(min_x, max_x)
		if absf((candidate + paddle_width * 0.5) - vortex_pos.x) >= min_sep:
			return candidate
		if absf((candidate + paddle_width * 0.5) - vortex_pos.x) > absf((best_x + paddle_width * 0.5) - vortex_pos.x):
			best_x = candidate
	return best_x


func _update_wind_veil(step: float, context: Dictionary) -> void:
	if veil_remaining > 0.0:
		veil_remaining = maxf(0.0, veil_remaining - step)
		veil_retarget_timer = maxf(0.0, veil_retarget_timer - step)
		if veil_retarget_timer <= 0.0:
			var ball_pos: Vector2 = context.get("ball_pos", Vector2(field_width * 0.5, 375.0))
			var ball_vel: Vector2 = context.get("ball_vel", Vector2.ZERO)
			if ball_vel.y < -0.5 and ball_pos.y < 440.0 and rng.randf() < 0.65:
				# Swoop forward (deeper into the arena) or lift high to vary intercept timing.
				veil_target_offset_y = rng.randf_range(120.0, VEIL_MAX_DEPTH) if veil_offset_y < 105.0 else rng.randf_range(20.0, 95.0)
			else:
				veil_target_offset_y = rng.randf_range(24.0, VEIL_MAX_DEPTH)
			veil_retarget_timer = rng.randf_range(VEIL_RETARGET_MIN, VEIL_RETARGET_MAX)
		var hover := sin(clock_sec * 4.8) * 14.0
		var desired := clampf(veil_target_offset_y + hover, 0.0, VEIL_MAX_DEPTH)
		veil_offset_y = move_toward(veil_offset_y, desired, VEIL_VERTICAL_SPEED * step)
	elif veil_offset_y > 0.0:
		veil_offset_y = maxf(0.0, veil_offset_y - VEIL_RETURN_SPEED * step)


func apply_player_motion_override(result: Dictionary, _owner: Object = null) -> bool:
	if vortex_player_toss_remaining <= 0.0:
		return false
	result["player_pos"] = vortex_player_toss_pos
	result["player_speed"] = 0.0
	return true


func apply_boss_motion_override(result: Dictionary, _owner: Object = null) -> bool:
	if veil_remaining <= 0.0 and veil_offset_y <= 0.001:
		return false
	var pos: Vector2 = result.get("boss_pos", veil_boss_pos)
	var base_y := veil_boss_base_y if veil_boss_base_y_set else pos.y
	var next_pos := Vector2(pos.x, base_y + veil_offset_y)
	result["boss_pos"] = next_pos
	veil_boss_pos = next_pos
	return true


func get_boss_ai_speed_multiplier() -> float:
	return VEIL_SPEED_MULTIPLIER if veil_remaining > 0.0 else 1.0


func register_boss_hit(_context: Dictionary, _deps: Dictionary = {}) -> bool:
	return false


func apply_ball_motion(scene: Dictionary, context: Dictionary, fps_scale: float = 1.0) -> bool:
	if is_frozen(context):
		return false
	# Always release a captured ball if Biyeon was stunned/disabled mid-spin so the ball can never stall at zero velocity.
	if vortex_ball_force_release:
		vortex_ball_force_release = false
		_release_vortex_ball(scene)
		return true
	if not collision_enabled:
		return false
	var applied := false
	# Azure Vortex captured ball: whirl around inside the tornado, then launch back toward Biyeon.
	# IMPORTANT: Never set skip_ball_motion_step=true here. BallUpdateController returns early on
	# skip_ball_motion_step before calling _apply_stage_background_ball_motion, which would deadlock
	# this spin loop forever. Setting ball_vel=ZERO with skip_ball_motion_step=false matches Ponk's
	# meditation control contract and keeps this callback running every physics frame until release.
	if vortex_ball_spin_remaining > 0.0:
		var dt := clampf(fps_scale / 60.0, 0.0, 0.05)
		if vortex_remaining <= 0.0:
			vortex_ball_spin_remaining = 0.0
		else:
			vortex_ball_spin_remaining = maxf(0.0, vortex_ball_spin_remaining - dt)
		vortex_ball_spin_angle += dt * 44.0
		var progress := clampf(1.0 - vortex_ball_spin_remaining / VORTEX_BALL_SPIN_DURATION, 0.0, 1.0)
		var radius := lerpf(vortex_ball_spin_start_radius, 22.0, sin(progress * PI * 0.75))
		vortex_ball_pos = vortex_pos + Vector2(cos(vortex_ball_spin_angle), sin(vortex_ball_spin_angle)) * radius
		vortex_ball_pos.y = minf(vortex_ball_pos.y, 645.0)
		vortex_ball_trail.append(vortex_ball_pos)
		if vortex_ball_trail.size() > 22:
			vortex_ball_trail.remove_at(0)
		if vortex_ball_spin_remaining > 0.0:
			scene["ball_pos"] = vortex_ball_pos
			scene["ball_vel"] = Vector2.ZERO
			scene["skip_ball_motion_step"] = false
			scene["stage4_biyeon_vortex_spinning"] = true
			return true
		_release_vortex_ball(scene)
		return true

	# Crosswind billiard-spin progressive curve
	if wind_curve_remaining > 0.0:
		var velocity: Vector2 = scene.get("ball_vel", Vector2.ZERO)
		var ball_pos: Vector2 = scene.get("ball_pos", wind_curve_ball_pos)
		if velocity.length_squared() <= 0.0001 or (wind_curve_vertical_sign != 0.0 and signf(velocity.y) != wind_curve_vertical_sign):
			wind_curve_remaining = 0.0
		else:
			var dt := clampf(fps_scale / 60.0, 0.0, 0.05)
			if dt > 0.0:
				var prev_remaining := wind_curve_remaining
				wind_curve_remaining = maxf(0.0, wind_curve_remaining - dt)
				var u0 := clampf(1.0 - prev_remaining / maxf(0.001, wind_curve_duration), 0.0, 1.0)
				var u1 := clampf(1.0 - wind_curve_remaining / maxf(0.001, wind_curve_duration), 0.0, 1.0)
				var turn_rad := 0.0
				var max_rad := deg_to_rad(WIND_ENRAGED_MAX_ANGLE_DEG if wind_curve_enraged else WIND_CURVE_MAX_ANGLE_DEG)
				if wind_curve_enraged:
					turn_rad = _enraged_wind_curve_rad(u1, wind_curve_direction) - _enraged_wind_curve_rad(u0, wind_curve_direction)
				else:
					var s0 := pow(u0, 0.85)
					var s1 := pow(u1, 0.85)
					var weight_fraction := 0.5 * (cos(PI * s0) - cos(PI * s1))
					turn_rad = float(wind_curve_direction) * wind_curve_total_rad * weight_fraction
				var cur_angle := atan2(velocity.x, absf(velocity.y))
				var next_angle := clampf(cur_angle + turn_rad, -max_rad, max_rad)
				var next_velocity := Vector2(sin(next_angle), signf(velocity.y) * cos(next_angle)) * velocity.length()
				scene["ball_vel"] = next_velocity
				scene["stage4_biyeon_wind_curve"] = true
				wind_curve_ball_pos = ball_pos
				wind_curve_ball_vel = next_velocity
				wind_curve_trail_fade = WIND_CURVE_TRAIL_FADE_DURATION
				if wind_curve_trail.is_empty() or wind_curve_trail[wind_curve_trail.size() - 1].distance_squared_to(ball_pos) >= 4.0:
					wind_curve_trail.append(ball_pos)
					if wind_curve_trail.size() > WIND_CURVE_TRAIL_MAX:
						wind_curve_trail.remove_at(0)
				applied = true
	return applied


func _enraged_wind_curve_rad(u: float, dir: int) -> float:
	# Wicked two-phase crimson snake-whip S-curve:
	# Phase 1 (0.00..0.44): breaks hard in wind_direction (+68 deg),
	# Phase 2 (0.44..1.00): snaps violently back the opposite direction (-108 deg).
	var t := clampf(u, 0.0, 1.0)
	var first_rad := deg_to_rad(WIND_ENRAGED_FIRST_BREAK_DEG)
	if t <= 0.44:
		var p := t / 0.44
		return float(dir) * first_rad * (0.5 * (1.0 - cos(PI * p)))
	var q := (t - 0.44) / 0.56
	var counter_rad := deg_to_rad(WIND_ENRAGED_COUNTER_SNAP_DEG)
	return float(dir) * (first_rad - counter_rad * (0.5 * (1.0 - cos(PI * pow(q, 0.90)))))


func _release_vortex_ball(scene: Dictionary) -> void:
	var launch_angle := deg_to_rad(rng.randf_range(-48.0, 48.0))
	var launch_speed := maxf(vortex_ball_saved_speed * VORTEX_BALL_LAUNCH_BOOST, VORTEX_BALL_MIN_SPEED)
	var launch_vel := Vector2(sin(launch_angle), -cos(launch_angle)) * launch_speed
	var size_mult := _current_vortex_size_mult()
	var release_x := clampf(vortex_pos.x + sin(launch_angle) * 28.0 * size_mult, 24.0, maxf(24.0, field_width - 24.0))
	var release_y := clampf(vortex_pos.y - VORTEX_RADIUS * size_mult * 0.72, 120.0, 620.0)
	scene["ball_pos"] = Vector2(release_x, release_y)
	scene["ball_vel"] = launch_vel
	scene["skip_ball_motion_step"] = false
	scene["stage4_biyeon_vortex_launched"] = true
	vortex_ball_spin_remaining = 0.0
	vortex_ball_reentry_cd = VORTEX_BALL_REENTRY_CD
	vortex_ball_trail.clear()


func query_collision(from: Vector2, to: Vector2, velocity: Vector2, ball_size: float) -> Dictionary:
	if not collision_enabled:
		return {}
	var closest := 2.0
	var result := {}
	if wind_remaining > 0.0 and wind_remaining <= WIND_DURATION and absf(to.y - from.y) > 0.0001:
		if (from.y < WIND_Y and to.y >= WIND_Y) or (from.y > WIND_Y and to.y <= WIND_Y):
			closest = (WIND_Y - from.y) / (to.y - from.y)
			var contact_pos := from.lerp(to, closest)
			var init_deg := WIND_ENRAGED_INITIAL_DEFLECT_DEG if wind_enraged else WIND_INITIAL_DEFLECT_DEG
			var clamp_deg := WIND_ENRAGED_MAX_ANGLE_DEG if wind_enraged else 65.0
			var angle := clampf(atan2(velocity.x, absf(velocity.y)) + float(wind_direction) * deg_to_rad(init_deg), deg_to_rad(-clamp_deg), deg_to_rad(clamp_deg))
			var next_velocity := Vector2(sin(angle), signf(velocity.y) * cos(angle)) * velocity.length()
			result = {
				"event": "stage4_biyeon_wind",
				"wind_cycle": wind_cycle,
				"wind_direction": wind_direction,
				"enraged": wind_enraged,
				"contact_pos": contact_pos,
				"in_vel": velocity,
				"ball_pos": contact_pos + next_velocity.normalized() * 0.5,
				"ball_vel": next_velocity,
			}
	if vortex_remaining > 0.20 and vortex_ball_spin_remaining <= 0.0 and vortex_ball_reentry_cd <= 0.0:
		var travel := to - from
		var length_sq := travel.length_squared()
		var ratio := clampf((vortex_pos - from).dot(travel) / length_sq, 0.0, 1.0) if length_sq > 0.0001 else 0.0
		var hit_point := from.lerp(to, ratio)
		var catch_r := _current_vortex_radius() * 0.80 + ball_size * 0.5
		if ratio <= closest and hit_point.distance_squared_to(vortex_pos) <= catch_r * catch_r:
			result = {
				"event": "stage4_biyeon_vortex",
				"vortex_cycle": vortex_cycle,
				"enraged": vortex_enraged,
				"contact_pos": hit_point,
				"in_vel": velocity,
				"ball_pos": hit_point,
				"ball_vel": Vector2.ZERO,
			}
	return result


func commit_collision(hit: Dictionary) -> bool:
	if not collision_enabled:
		return false
	var ev := str(hit.get("event", ""))
	if ev == "stage4_biyeon_wind":
		if int(hit.get("wind_cycle", -1)) != wind_cycle or wind_remaining <= 0.0 or wind_remaining > WIND_DURATION:
			return false
		wind_contacts += 1
		wind_hit_pulse = WIND_HIT_PULSE_DURATION
		var dir: int = int(hit.get("wind_direction", wind_direction))
		var in_vel: Vector2 = hit.get("in_vel", hit.get("ball_vel", Vector2.ZERO))
		var out_vel: Vector2 = hit.get("ball_vel", in_vel)
		var contact_pos: Vector2 = hit.get("contact_pos", hit.get("ball_pos", Vector2(field_width * 0.5, WIND_Y)))
		var counter_wind: bool = in_vel.x * float(dir) < -0.5
		var curve_deg := WIND_CURVE_HOOK_TOTAL_DEG if counter_wind else WIND_CURVE_TOTAL_DEG
		wind_curve_enraged = wind_enraged
		wind_curve_duration = WIND_ENRAGED_CURVE_DURATION if wind_enraged else WIND_CURVE_DURATION
		wind_curve_remaining = wind_curve_duration
		wind_curve_direction = dir
		wind_curve_vertical_sign = signf(out_vel.y) if absf(out_vel.y) > 0.0001 else 1.0
		wind_curve_total_rad = deg_to_rad(curve_deg)
		wind_curve_ball_pos = contact_pos
		wind_curve_ball_vel = out_vel
		wind_curve_trail.clear()
		wind_curve_trail.append(contact_pos)
		wind_curve_trail_fade = WIND_CURVE_TRAIL_FADE_DURATION
		wind_deflections.append({
			"pos": contact_pos,
			"in_vel": in_vel,
			"out_vel": out_vel,
			"direction": dir,
			"enraged": wind_enraged,
			"remaining": WIND_DEFLECT_FX_DURATION,
			"duration": WIND_DEFLECT_FX_DURATION,
		})
		if wind_deflections.size() > 4:
			wind_deflections.remove_at(0)
		return true
	if ev == "stage4_biyeon_vortex":
		if int(hit.get("vortex_cycle", -1)) != vortex_cycle or vortex_remaining <= 0.0 or vortex_ball_spin_remaining > 0.0:
			return false
		var in_vel: Vector2 = hit.get("in_vel", Vector2(0.0, 12.0))
		var contact_pos: Vector2 = hit.get("contact_pos", hit.get("ball_pos", vortex_pos))
		vortex_ball_contacts += 1
		vortex_ball_saved_speed = maxf(in_vel.length(), VORTEX_BALL_MIN_SPEED)
		vortex_ball_spin_remaining = VORTEX_BALL_SPIN_DURATION
		var offset := contact_pos - vortex_pos
		vortex_ball_spin_angle = offset.angle() if offset.length_squared() > 1.0 else 0.0
		vortex_ball_spin_start_radius = clampf(offset.length(), 28.0, 58.0)
		vortex_ball_pos = contact_pos
		vortex_ball_trail.clear()
		vortex_ball_trail.append(contact_pos)
		# Clear active crosswind curve if ball enters vortex.
		wind_curve_remaining = 0.0
		return true
	return false


func get_actor_draw_context() -> Dictionary:
	return {"stage4_biyeon_active": true, "stage4_biyeon": {
		"field_width": field_width,
		"enraged_active": enraged_active,
		"wind_remaining": wind_remaining,
		"wind_enraged": wind_enraged,
		"wind_direction": wind_direction,
		"wind_hit_pulse": wind_hit_pulse,
		"wind_deflections": wind_deflections,
		"wind_curve_remaining": wind_curve_remaining,
		"wind_curve_enraged": wind_curve_enraged,
		"wind_curve_duration": wind_curve_duration,
		"wind_curve_direction": wind_curve_direction,
		"wind_curve_ball_pos": wind_curve_ball_pos,
		"wind_curve_ball_vel": wind_curve_ball_vel,
		"wind_curve_trail": wind_curve_trail,
		"wind_curve_trail_fade": wind_curve_trail_fade,
		"vortex_slash_remaining": vortex_slash_remaining,
		"vortex_remaining": vortex_remaining,
		"vortex_enraged": vortex_enraged,
		"vortex_size_mult": _current_vortex_size_mult(),
		"vortex_pos": vortex_pos,
		"vortex_scale": vortex_scale,
		"vortex_radius": _current_vortex_radius(),
		"vortex_roam_trail": vortex_roam_trail,
		"vortex_player_toss_remaining": vortex_player_toss_remaining,
		"vortex_player_toss_duration": vortex_player_toss_duration,
		"vortex_player_toss_pos": vortex_player_toss_pos,
		"vortex_ball_spin_remaining": vortex_ball_spin_remaining,
		"vortex_ball_pos": vortex_ball_pos,
		"vortex_ball_trail": vortex_ball_trail,
		"veil_remaining": veil_remaining,
		"veil_enraged": veil_enraged,
		"veil_offset_y": veil_offset_y,
		"veil_max_depth": VEIL_MAX_DEPTH,
		"veil_boss_pos": veil_boss_pos,
		"veil_boss_size": veil_boss_size,
		"cast_remaining": cast_remaining,
		"clock_sec": clock_sec,
	}}


func get_hud_context() -> Dictionary:
	return {"stage4_ponk_gauge_visible": false, "stage4_ponk_boss_skill_hud_active": true, "stage4_ponk_boss_skill_hud_boss_name": "청풍검객 비연", "stage4_ponk_boss_skill_hud_skills": [
		_skill("biyeon_crosswind", "횡풍베기", "중앙의 바람 방향을 보세요. 1초 뒤 공이 당구공 스핀처럼 크게 휘어집니다.", wind_cooldown, WIND_COOLDOWN, wind_remaining > 0.0, false),
		_skill("biyeon_azure_vortex", "청풍 회오리", "좌우 바닥에서 소용돌이가 점점 커지며 이리저리 돌아다닙니다. 닿으면 공중으로 날려 던져지며, 공이 닿으면 빙글 돌다 비연 쪽으로 날아갑니다.", vortex_cooldown, VORTEX_COOLDOWN, vortex_slash_remaining > 0.0 or vortex_remaining > 0.0 or is_full_skill_cutin_active(), true),
		_skill("biyeon_wind_veil", "바람장막", "몸 주위에 바람 오오라를 두르고 이동속도가 50% 증가하며, 전장 위아래를 자유롭게 날아다닙니다.", veil_cooldown, VEIL_COOLDOWN, veil_remaining > 0.0, false),
	]}


func _skill(id: String, title: String, description: String, remaining: float, total: float, active: bool, is_ultimate: bool) -> Dictionary:
	var busy := cast_remaining > 0.0 or vortex_slash_remaining > 0.0
	var ready := remaining <= 0.0 and not active and collision_enabled and not _cooldowns_paused and not busy
	return {
		"id": id,
		"name": title,
		"label": title,
		"description": description,
		"status": "casting" if active else ("ready" if ready else "charging"),
		"ready": ready,
		"active": active,
		"cooldown_remaining": remaining,
		"cooldown_total": total,
		"progress": 1.0 if active else clampf(1.0 - remaining / total, 0.0, 1.0),
		"color": Color("6ce3c4") if is_ultimate else Color("9bcabb"),
		"cooldown_contract": "time",
		"initial_ready_allowed": false,
		"trigger": "자동",
		"trigger_type": "instant",
		"trigger_chance": 1.0,
	}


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


func _play(deps: Dictionary, method: String, argument: Variant = null) -> void:
	var audio: Object = deps.get("audio", deps.get("game_audio", null)) as Object
	if audio == null or not audio.has_method(method):
		return
	if argument == null:
		audio.call(method)
	else:
		audio.call(method, argument)
