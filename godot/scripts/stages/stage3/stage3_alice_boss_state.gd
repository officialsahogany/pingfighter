extends RefCounted
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")
const MatchScoreRules := preload("res://scripts/core/match_score_state.gd")

const PlayerKnockbackImmunity := preload("res://scripts/stages/common/player_knockback_immunity.gd")
const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const BossSkillParryGate := preload("res://scripts/stages/common/boss_skill_parry_gate.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Stage3KuromiAwakeningState := preload(
	"res://scripts/stages/stage3/stage3_kuromi_awakening_state.gd"
)

const STAGE_ID := 3
const VARIANT_ID := "alice"
const WIDTH := Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
const HEIGHT := 750.0
const LEGACY_FPS := 60.0
const DEFAULT_BALL_SIZE := 28.6
const MIRROR_DURATION_SEC := 180.0 / LEGACY_FPS
const MIRROR_COOLDOWN_SEC := 70.0
const MIRROR_INITIAL_COOLDOWN_SEC := MIRROR_COOLDOWN_SEC
const MIRROR_FADE_SEC := 30.0 / LEGACY_FPS
# 발동 시 공 속도 -30% (사용자 결정 2026-09-13). 발동 프레임 한 번만 적용.
const MIRROR_BALL_SPEED_SCALE := 0.7
const MIRROR_BANNER_DURATION_SEC := 0.85
const MIRROR_SPEECH_DURATION_SEC := 120.0 / LEGACY_FPS
const MIRROR_PRESENTATION_SEED := 0x0A11CE
const MIRROR_BANNER_KEY := "stage3.alice.mirror.banner"
const MIRROR_SPEECH_KEYS: Array[String] = [
	"stage3.alice.mirror.speech.0",
	"stage3.alice.mirror.speech.1",
	"stage3.alice.mirror.speech.2",
]
const MIRROR_SPEECH_FALLBACKS: Array[String] = [
	"경화수월의 경지로 들라..",
	"실상과 허상이 뒤바뀌리라..",
	"어느 쪽이 참인지 알겠느냐..?",
]

const SIZE_SHIFT_DURATION_SEC := 240.0 / LEGACY_FPS
const SIZE_SHIFT_COOLDOWN_SEC := 28.0  # 6.0 → 28.0 (사용자 결정 2026-09-13)
const SIZE_SHIFT_INITIAL_COOLDOWN_SEC := SIZE_SHIFT_COOLDOWN_SEC

const RABBIT_COOLDOWN_SEC := 18.0  # 480f(8.0s) → 18.0 (사용자 결정 2026-09-13)
const RABBIT_INITIAL_COOLDOWN_SEC := RABBIT_COOLDOWN_SEC
const RABBIT_WINDUP_SEC := 30.0 / LEGACY_FPS
const RABBIT_COUNT_MIN := 3
const RABBIT_COUNT_MAX := 4
const RABBIT_BASE_SPEED := 3.5
const RABBIT_HIT_RADIUS := 20.0
const RABBIT_LIFETIME_SEC := 300.0 / LEGACY_FPS
const RABBIT_PERCH_DURATION_SEC := 120.0 / LEGACY_FPS
const RABBIT_HOMING_PER_FRAME := 0.02
const RABBIT_GOLDEN_CHANCE := 0.30
const PARRY_ELIGIBLE_SKILL_IDS: Array[String] = ["size_shift"]
const PARRY_EXCLUDED_SKILL_IDS: Array[String] = ["mirror_world", "rabbit_projectile"]
# 옥토선자 스프라이트 시계. 물리 update 가 경과 시간과 진행도만 공개하고,
# 렌더러가 시트마다 선언된 칸 수로 바꾼다(렌더러에는 시계가 없다).
const SPRITE_CLOCK_WRAP_SEC := 3600.0
const SPRITE_TURN_DURATION_SEC := 0.44
# A reversal must hold this long before the twirl plays, so ball-tracking
# jitter does not spin her every few frames.
const SPRITE_TURN_HOLD_SEC := 0.08
const RABBIT_NORMAL_BURST_COLORS: Array[Color] = [Color("ffffff"), Color("ffdcdc"), Color("ffc8c8")]
const RABBIT_GOLDEN_BURST_COLORS: Array[Color] = [Color("ffeb8c"), Color("ffd750"), Color("f0c83c")]

var rng := RandomNumberGenerator.new()
var presentation_rng := RandomNumberGenerator.new()
var _kuromi_awakening_state: Object = Stage3KuromiAwakeningState.new(rng)
var hit_timer := 0.0
var status := "charging"
var _sprite_loop_motion := "idle"
var _sprite_loop_elapsed := 0.0
var _sprite_elapsed := 0.0
var _sprite_facing := 0
var _sprite_pending_facing := 0
var _sprite_pending_time := 0.0
var _sprite_turn_time := -1.0

var mirror_active := false
var mirror_timer := 0.0
var mirror_cooldown := MIRROR_INITIAL_COOLDOWN_SEC
var mirror_elapsed := 0.0
var mirror_banner_timer := 0.0
var mirror_speech_timer := 0.0
var mirror_activation_serial := 0
var mirror_dialogue_index := -1
var mirror_banner_text := ""
var mirror_speech_text := ""

var size_shift_active := false
var size_shift_timer := 0.0
var size_shift_cooldown := SIZE_SHIFT_INITIAL_COOLDOWN_SEC
var size_shift_scale := 1.0
var original_ball_size := DEFAULT_BALL_SIZE

var rabbit_active := false
var rabbit_windup := 0.0
var rabbit_cooldown := RABBIT_INITIAL_COOLDOWN_SEC
var rabbit_projectiles: Array = []
var perched_rabbits: Array = []
var rabbit_burst_particles: Array = []


func _init() -> void:
	rng.seed = 33043
	presentation_rng.seed = MIRROR_PRESENTATION_SEED


func reset() -> void:
	_kuromi_awakening_state.reset()
	mirror_activation_serial = 0
	presentation_rng.seed = MIRROR_PRESENTATION_SEED
	_reset_round_effects()
	mirror_cooldown = MIRROR_INITIAL_COOLDOWN_SEC
	size_shift_cooldown = SIZE_SHIFT_INITIAL_COOLDOWN_SEC
	rabbit_cooldown = RABBIT_INITIAL_COOLDOWN_SEC


func reset_round(deps: Dictionary = {}) -> void:
	_reset_round_effects(deps)


func _reset_round_effects(deps: Dictionary = {}) -> void:
	_kuromi_awakening_state.reset_round_effects()
	hit_timer = 0.0
	status = "charging"
	_sprite_loop_motion = "idle"
	_sprite_loop_elapsed = 0.0
	_sprite_elapsed = 0.0
	_sprite_facing = 0
	_sprite_pending_facing = 0
	_sprite_pending_time = 0.0
	_sprite_turn_time = -1.0
	mirror_active = false
	mirror_timer = 0.0
	mirror_elapsed = 0.0
	mirror_banner_timer = 0.0
	mirror_speech_timer = 0.0
	mirror_dialogue_index = -1
	mirror_banner_text = ""
	mirror_speech_text = ""
	size_shift_active = false
	size_shift_timer = 0.0
	size_shift_scale = 1.0
	rabbit_active = false
	rabbit_windup = 0.0
	rabbit_projectiles.clear()
	perched_rabbits.clear()
	rabbit_burst_particles.clear()
	var owner: Object = deps.get("owner", null)
	if owner != null:
		owner.set("ball_size", maxf(4.0, original_ball_size))
		owner.set("stage3_alice_mirror_active", false)
		owner.set("stage3_alice_mirror_ratio", 0.0)
	original_ball_size = DEFAULT_BALL_SIZE


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if MatchScoreRules.is_boss_phase_terminal(context):
		_kuromi_awakening_state.reset()
		return {}
	if not _is_alice_context(context):
		return {}
	_kuromi_awakening_state.configure_playfield(context)
	var step := clampf(delta, 0.0, 0.05)
	_update_sprite_clock(step, context)
	_kuromi_awakening_state.maybe_start(MatchScoreRules.boss_phase_trigger_score(context), deps)
	_kuromi_awakening_state.update(step, deps)
	hit_timer = maxf(0.0, hit_timer - step)
	if not _is_cooldown_paused(context):
		# 분노 공통 강화(기획서 결정 1): 쿨타임이 줄어드는 속도만 효과 컨텍스트 배율로 키운다.
		var cooldown_step: float = step * float(context.get("boss_skill_cooldown_tick_scale", 1.0))
		mirror_cooldown = maxf(0.0, mirror_cooldown - cooldown_step)
		size_shift_cooldown = maxf(0.0, size_shift_cooldown - cooldown_step)
		rabbit_cooldown = maxf(0.0, rabbit_cooldown - cooldown_step)
	var result := {}
	if can_trigger_mirror_world() and _can_auto_activate_mirror(context):
		_activate_mirror(deps)
		var ball_vel := _as_vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
		if ball_vel != Vector2.ZERO:
			result["ball_vel"] = ball_vel * MIRROR_BALL_SPEED_SCALE
	_update_mirror(step)
	_update_size_shift(step)
	_update_rabbits(step, context, deps)
	_update_burst_particles(step)
	status = _resolve_status()
	result["ball_size"] = _get_effective_ball_size()
	result["stage3_alice_mirror_active"] = mirror_active
	result["stage3_alice_mirror_ratio"] = _get_mirror_fade_ratio()
	return result


func _update_sprite_clock(step: float, context: Dictionary) -> void:
	var velocity := float(context.get("boss_vel", 0.0))
	var motion := "idle" if absf(velocity) < 0.2 else ("walk_left" if velocity < 0.0 else "walk_right")
	if motion != _sprite_loop_motion:
		_sprite_loop_motion = motion
		_sprite_loop_elapsed = 0.0
	else:
		_sprite_loop_elapsed = fmod(_sprite_loop_elapsed + step, SPRITE_CLOCK_WRAP_SEC)
	_sprite_elapsed = fmod(_sprite_elapsed + step, SPRITE_CLOCK_WRAP_SEC)
	_update_sprite_turn(step, motion)


func _update_sprite_turn(step: float, motion: String) -> void:
	if _sprite_turn_time >= 0.0:
		_sprite_turn_time += step
		if _sprite_turn_time >= SPRITE_TURN_DURATION_SEC:
			_sprite_turn_time = -1.0
	var direction := -1 if motion == "walk_left" else (1 if motion == "walk_right" else 0)
	if direction == 0 or direction == _sprite_facing:
		_sprite_pending_facing = 0
		_sprite_pending_time = 0.0
		return
	if _sprite_facing == 0:
		# The first step after a round reset only picks a facing.
		_sprite_facing = direction
		return
	if _sprite_pending_facing != direction:
		_sprite_pending_facing = direction
		_sprite_pending_time = 0.0
	_sprite_pending_time += step
	if _sprite_pending_time >= SPRITE_TURN_HOLD_SEC:
		_sprite_facing = direction
		_sprite_pending_facing = 0
		_sprite_pending_time = 0.0
		if _sprite_turn_time < 0.0:
			_sprite_turn_time = 0.0


func can_trigger_mirror_world() -> bool:
	return not mirror_active and mirror_cooldown <= 0.0


func can_trigger_size_shift() -> bool:
	return (
		not size_shift_active
		and size_shift_cooldown <= 0.0
		and not mirror_active
	)


func can_trigger_rabbit_projectile() -> bool:
	return (
		not rabbit_active
		and rabbit_windup <= 0.0
		and rabbit_cooldown <= 0.0
	)


func _get_next_hit_skill_id() -> String:
	if can_trigger_size_shift():
		return "size_shift"
	if can_trigger_rabbit_projectile():
		return "rabbit_projectile"
	return ""


func register_boss_hit(_ball_vel: Vector2, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if not _is_alice_context(context):
		return {}
	hit_timer = 0.35
	var size_triggered := false
	var rabbit_triggered := false
	var parried_skill_id := ""
	match _get_next_hit_skill_id():
		"size_shift":
			if BossSkillParryGate.try_parry("size_shift", "여의변화", context, deps):
				size_shift_cooldown = SIZE_SHIFT_COOLDOWN_SEC
				parried_skill_id = "size_shift"
			else:
				_activate_size_shift(context, deps)
				size_triggered = true
		"rabbit_projectile":
			_activate_rabbits()
			rabbit_triggered = true
	status = _resolve_status()
	return {
		"alice_mirror_triggered": false,
		"alice_size_shift_triggered": size_triggered,
		"alice_rabbit_triggered": rabbit_triggered,
		"alice_parried_skill_id": parried_skill_id,
		"ball_size": _get_effective_ball_size(),
		"stage3_alice_mirror_active": mirror_active,
		"stage3_alice_mirror_ratio": _get_mirror_fade_ratio(),
	}


func handle_score_event(scoring_side: String, score_result: Dictionary, deps: Dictionary = {}) -> void:
	if MatchScoreRules.is_boss_phase_terminal(score_result):
		_kuromi_awakening_state.reset()
		return
	if scoring_side == "player":
		_kuromi_awakening_state.maybe_start(MatchScoreRules.boss_phase_trigger_score(score_result), deps)


func is_kuromi_awakening_active() -> bool:
	return _kuromi_awakening_state.is_active()


func force_kuromi_awake() -> void:
	_kuromi_awakening_state.force_awake()


func _activate_mirror(deps: Dictionary) -> void:
	mirror_activation_serial += 1
	mirror_banner_timer = MIRROR_BANNER_DURATION_SEC
	mirror_speech_timer = MIRROR_SPEECH_DURATION_SEC
	mirror_dialogue_index = presentation_rng.randi_range(0, MIRROR_SPEECH_KEYS.size() - 1)
	mirror_banner_text = LanguageSettings.translate(MIRROR_BANNER_KEY, "경화수월!")
	mirror_speech_text = LanguageSettings.translate(
		MIRROR_SPEECH_KEYS[mirror_dialogue_index],
		MIRROR_SPEECH_FALLBACKS[mirror_dialogue_index]
	)
	mirror_active = true
	mirror_timer = MIRROR_DURATION_SEC
	mirror_elapsed = 0.0
	mirror_cooldown = MIRROR_COOLDOWN_SEC
	# clue.wav is absent from the Godot asset set; dollcurse is the existing
	# Stage 3 magical one-shot used as the explicit port fallback.
	_play_audio(deps, "play_stage3_dollcurse")


func _update_mirror(step: float) -> void:
	mirror_banner_timer = maxf(0.0, mirror_banner_timer - step)
	mirror_speech_timer = maxf(0.0, mirror_speech_timer - step)
	if not mirror_active:
		return
	mirror_elapsed += step
	mirror_timer = maxf(0.0, mirror_timer - step)
	if mirror_timer <= 0.0:
		mirror_active = false
		mirror_elapsed = 0.0


func _activate_size_shift(context: Dictionary, deps: Dictionary, forced_scale: float = 0.0) -> void:
	size_shift_active = true
	size_shift_timer = SIZE_SHIFT_DURATION_SEC
	size_shift_cooldown = SIZE_SHIFT_COOLDOWN_SEC
	original_ball_size = maxf(4.0, float(context.get("ball_size", DEFAULT_BALL_SIZE)))
	size_shift_scale = forced_scale if forced_scale > 0.0 else (2.0 if rng.randf() < 0.5 else 0.5)
	_play_audio(deps, "play_lingpet_gravity_accel_cast")


func _update_size_shift(step: float) -> void:
	if not size_shift_active:
		return
	size_shift_timer = maxf(0.0, size_shift_timer - step)
	if size_shift_timer <= 0.0:
		size_shift_active = false
		size_shift_scale = 1.0


func _get_effective_ball_size() -> float:
	if size_shift_active:
		return maxf(4.0, original_ball_size * size_shift_scale)
	return maxf(4.0, original_ball_size)


func _activate_rabbits() -> void:
	rabbit_windup = RABBIT_WINDUP_SEC
	rabbit_cooldown = RABBIT_COOLDOWN_SEC
	rabbit_active = true


func _launch_rabbits(context: Dictionary, deps: Dictionary) -> void:
	rabbit_projectiles.clear()
	var start := _get_boss_bottom_center(context)
	var target := _get_player_center(context)
	var distance := maxf(1.0, start.distance_to(target))
	var base_angle := start.angle_to_point(target)
	for _index in range(rng.randi_range(RABBIT_COUNT_MIN, RABBIT_COUNT_MAX)):
		var angle := base_angle + deg_to_rad(rng.randf_range(-18.0, 18.0))
		var flight_frames := rng.randf_range(120.0, 180.0)
		var speed := maxf(distance / flight_frames, RABBIT_BASE_SPEED * 0.8)
		# Legacy consumes the independent 30% golden roll after angle/flight
		# and before the projectile presentation/target rolls.
		var is_golden := rng.randf() < RABBIT_GOLDEN_CHANCE
		rabbit_projectiles.append({
			"pos": start + Vector2(rng.randf_range(-15.0, 15.0), 0.0),
			"vel": Vector2.from_angle(angle) * speed,
			"remaining": RABBIT_LIFETIME_SEC,
			"hop_phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(16.0, 22.0),
			"ear_angle": rng.randf_range(-0.2, 0.2),
			"target": target + Vector2(rng.randf_range(-30.0, 30.0), 0.0),
			"golden": is_golden,
		})
	_play_audio(deps, "play_lingpet_dwarf_magic_cast")


func _update_rabbits(step: float, context: Dictionary, deps: Dictionary) -> void:
	if rabbit_windup > 0.0:
		rabbit_windup = maxf(0.0, rabbit_windup - step)
		if rabbit_windup <= 0.0:
			_launch_rabbits(context, deps)
		return
	var player_center := _get_player_center(context)
	var player_radius := _get_player_size(context).x * 0.5
	for index in range(rabbit_projectiles.size() - 1, -1, -1):
		var rabbit: Dictionary = rabbit_projectiles[index]
		rabbit["remaining"] = float(rabbit.get("remaining", 0.0)) - step
		rabbit["hop_phase"] = float(rabbit.get("hop_phase", 0.0)) + 0.15 * step * LEGACY_FPS
		var pos := _as_vector2(rabbit.get("pos", Vector2.ZERO), Vector2.ZERO)
		var vel := _as_vector2(rabbit.get("vel", Vector2.ZERO), Vector2.ZERO)
		if _is_point_in_smoke(pos, context, deps):
			rabbit_projectiles.remove_at(index)
			continue
		if pos.y < player_center.y:
			var target := _as_vector2(rabbit.get("target", player_center), player_center)
			var direction := pos.direction_to(target)
			vel += direction * RABBIT_HOMING_PER_FRAME * step * LEGACY_FPS
		var hop_offset := absf(sin(float(rabbit["hop_phase"]))) * 8.0
		pos += (vel - Vector2(0.0, hop_offset * 0.1)) * step * LEGACY_FPS
		rabbit["pos"] = pos
		rabbit["vel"] = vel
		var expired := (
			float(rabbit["remaining"]) <= 0.0
			or pos.x < -30.0
			or pos.x > Geometry.width(context) + 30.0
			or pos.y < -30.0
			or pos.y > HEIGHT + 60.0
		)
		if expired:
			rabbit_projectiles.remove_at(index)
		elif pos.distance_to(player_center) < RABBIT_HIT_RADIUS + player_radius:
			perched_rabbits.append({
				"offset_x": pos.x - player_center.x,
				"remaining": RABBIT_PERCH_DURATION_SEC,
				"knockback_clock": 30.0 / LEGACY_FPS,
				"hop_phase": rabbit["hop_phase"],
				"taunt_phase": 0.0,
				"size": rabbit["size"],
				"direction": -1 if rng.randi_range(0, 1) == 0 else 1,
				"golden": bool(rabbit.get("golden", false)),
			})
			rabbit_projectiles.remove_at(index)
			_play_audio(deps, "play_lingpet_dwarf_magic_hit")
		else:
			rabbit_projectiles[index] = rabbit
	_update_perched_rabbits(step, context, deps)
	rabbit_active = rabbit_windup > 0.0 or not rabbit_projectiles.is_empty() or not perched_rabbits.is_empty()


func _update_perched_rabbits(step: float, context: Dictionary, deps: Dictionary) -> void:
	var player_center := _get_player_center(context)
	var player_size := _get_player_size(context)
	var dash_snapshot: Dictionary = context.get("dash_snapshot", {})
	var dash_active := bool(dash_snapshot.get("active", false))
	for index in range(perched_rabbits.size() - 1, -1, -1):
		var rabbit: Dictionary = perched_rabbits[index]
		var size := float(rabbit.get("size", 18.0))
		var pos := Vector2(player_center.x + float(rabbit.get("offset_x", 0.0)), player_center.y - player_size.y * 0.5 - size)
		if _is_point_in_smoke(pos, context, deps) or dash_active:
			if dash_active:
				var is_golden := bool(rabbit.get("golden", false))
				_spawn_rabbit_burst(pos, is_golden)
				_play_audio(deps, "play_lingpet_dwarf_magic_hit")
				if is_golden:
					_spawn_golden_rabbit_muhon(pos, context, deps)
			perched_rabbits.remove_at(index)
			continue
		rabbit["remaining"] = float(rabbit.get("remaining", 0.0)) - step
		rabbit["hop_phase"] = float(rabbit.get("hop_phase", 0.0)) + 0.25 * step * LEGACY_FPS
		rabbit["taunt_phase"] = float(rabbit.get("taunt_phase", 0.0)) + 0.10 * step * LEGACY_FPS
		rabbit["offset_x"] = float(rabbit.get("offset_x", 0.0)) + int(rabbit.get("direction", 1)) * 1.5 * step * LEGACY_FPS
		var half_width := maxf(0.0, player_size.x * 0.5 - 5.0)
		if float(rabbit["offset_x"]) > half_width:
			rabbit["offset_x"] = half_width
			rabbit["direction"] = -1
		elif float(rabbit["offset_x"]) < -half_width:
			rabbit["offset_x"] = -half_width
			rabbit["direction"] = 1
		rabbit["knockback_clock"] = float(rabbit.get("knockback_clock", 0.0)) - step
		if float(rabbit["knockback_clock"]) <= 0.0:
			rabbit["knockback_clock"] += 30.0 / LEGACY_FPS
			_apply_rabbit_knockback(int(rabbit.get("direction", 1)), context, deps)
		if float(rabbit["remaining"]) <= 0.0:
			perched_rabbits.remove_at(index)
		else:
			perched_rabbits[index] = rabbit


func _apply_rabbit_knockback(direction: int, context: Dictionary, deps: Dictionary) -> void:
	if (
		PlayerKnockbackImmunity.is_cleanse_immune(deps, context)
		or PlayerKnockbackImmunity.try_block_player_knockback(deps, context, "alice_rabbit")
	):
		return
	var movement_state: Object = deps.get("movement_state", null)
	if movement_state != null and movement_state.has_method("start_knockback"):
		movement_state.start_knockback(float(direction) * 8.0, 18.0, 0.86, false, true)


func _spawn_rabbit_burst(pos: Vector2, golden: bool = false) -> void:
	var palette: Array[Color] = RABBIT_GOLDEN_BURST_COLORS if golden else RABBIT_NORMAL_BURST_COLORS
	for _index in range(10):
		var velocity := Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(2.0, 6.0)
		velocity.y -= 2.0
		rabbit_burst_particles.append({
			"pos": pos,
			"vel": velocity,
			"life": rng.randf_range(15.0, 30.0) / LEGACY_FPS,
			"max_life": 30.0 / LEGACY_FPS,
			"color": palette[rng.randi_range(0, palette.size() - 1)],
		})


func _spawn_golden_rabbit_muhon(pos: Vector2, context: Dictionary, deps: Dictionary) -> void:
	var starpoint_state: Object = deps.get("stage3_starpoint_state", null)
	if starpoint_state == null or not starpoint_state.has_method("spawn_drop_at"):
		return
	starpoint_state.spawn_drop_at(pos, deps, context, true, false, "golden_rabbit")


func _update_burst_particles(step: float) -> void:
	for index in range(rabbit_burst_particles.size() - 1, -1, -1):
		var particle: Dictionary = rabbit_burst_particles[index]
		var velocity := _as_vector2(particle.get("vel", Vector2.ZERO), Vector2.ZERO)
		velocity.y += 0.18 * step * LEGACY_FPS
		particle["pos"] = _as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + velocity * step * LEGACY_FPS
		particle["vel"] = velocity
		particle["life"] = float(particle.get("life", 0.0)) - step
		if float(particle["life"]) <= 0.0:
			rabbit_burst_particles.remove_at(index)
		else:
			rabbit_burst_particles[index] = particle


func get_hud_context(_stage_background: Object = null, _context: Dictionary = {}) -> Dictionary:
	var next_hit_skill_id := _get_next_hit_skill_id()
	return {
		"stage3_boss_skill_hud_active": true,
		"stage3_boss_skill_hud_boss_name": str(
			StageBossVariantCatalog.get_entry(STAGE_ID, VARIANT_ID).get("display_name", "보스")
		),
		"stage3_boss_skill_hud_status": status,
		"stage3_boss_skill_hud_show_boss_gauge": false,
		"stage3_boss_skill_hud_skills": [
			_build_skill("mirror_world", "경화수월", mirror_active, mirror_cooldown, MIRROR_COOLDOWN_SEC, Color("c8d9ff"), can_trigger_mirror_world(), BossSkillTriggerClass.TRIGGER_INSTANT),
			_build_skill("size_shift", "여의변화", size_shift_active, size_shift_cooldown, SIZE_SHIFT_COOLDOWN_SEC, Color("79e7ff"), next_hit_skill_id == "size_shift", BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT),
			_build_skill("rabbit_projectile", "옥토비탄", rabbit_active or rabbit_windup > 0.0, rabbit_cooldown, RABBIT_COOLDOWN_SEC, Color("ffc2df"), next_hit_skill_id == "rabbit_projectile", BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT),
		],
	}


func get_actor_draw_context(copy_arrays: bool = false) -> Dictionary:
	var actor_context := {
		"stage_boss_variant": VARIANT_ID,
		"oktoseonja_loop_motion": _sprite_loop_motion,
		"oktoseonja_loop_elapsed": _sprite_loop_elapsed,
		"oktoseonja_stun_elapsed": _sprite_elapsed,
		"oktoseonja_facing": _sprite_facing,
		"oktoseonja_turn_active": _sprite_turn_time >= 0.0,
		"oktoseonja_turn_progress": clampf(maxf(0.0, _sprite_turn_time) / SPRITE_TURN_DURATION_SEC, 0.0, 1.0),
		"oktoseonja_mirror_cast_progress": (
			clampf(1.0 - mirror_banner_timer / MIRROR_BANNER_DURATION_SEC, 0.0, 1.0)
			if mirror_active and mirror_banner_timer > 0.0
			else -1.0
		),
		"stage3_alice_hit_ratio": hit_timer / 0.35,
		"stage3_alice_mirror_active": mirror_active,
		"stage3_alice_mirror_ratio": _get_mirror_fade_ratio(),
		"stage3_alice_mirror_phase": mirror_elapsed * LEGACY_FPS,
		"stage3_alice_mirror_banner_timer": mirror_banner_timer,
		"stage3_alice_mirror_speech_timer": mirror_speech_timer,
		"stage3_alice_mirror_activation_serial": mirror_activation_serial,
		"stage3_alice_mirror_dialogue_index": mirror_dialogue_index,
		"stage3_alice_mirror_banner_text": mirror_banner_text,
		"stage3_alice_mirror_speech_text": mirror_speech_text,
		"stage3_alice_size_shift_ratio": size_shift_timer / SIZE_SHIFT_DURATION_SEC,
		"stage3_alice_size_shift_scale": size_shift_scale if size_shift_active else 1.0,
		"stage3_alice_rabbit_windup_ratio": rabbit_windup / RABBIT_WINDUP_SEC,
		"stage3_alice_rabbit_projectiles": _draw_array(rabbit_projectiles, copy_arrays),
		"stage3_alice_perched_rabbits": _draw_array(perched_rabbits, copy_arrays),
		"stage3_alice_rabbit_burst_particles": _draw_array(rabbit_burst_particles, copy_arrays),
	}
	actor_context.merge(_kuromi_awakening_state.get_actor_draw_context(copy_arrays), true)
	return actor_context


func get_snapshot() -> Dictionary:
	var snapshot := get_actor_draw_context(true)
	snapshot.merge({
		"status": status,
		"mirror_cooldown": mirror_cooldown,
		"size_shift_cooldown": size_shift_cooldown,
		"rabbit_cooldown": rabbit_cooldown,
		"ball_size": _get_effective_ball_size(),
	}, true)
	return snapshot


func _get_mirror_fade_ratio() -> float:
	if not mirror_active:
		return 0.0
	return minf(1.0, minf(mirror_elapsed / MIRROR_FADE_SEC, mirror_timer / MIRROR_FADE_SEC))


func _build_skill(id: String, label: String, active: bool, cooldown: float, total: float, color: Color, ready: bool, trigger_type: String) -> Dictionary:
	var cooldown_progress := clampf(1.0 - cooldown / maxf(total, 0.001), 0.0, 1.0)
	var skill_status := "casting" if active else ("ready" if ready else "charging")
	return {
		"id": id,
		"label": label,
		"status": skill_status,
		"cooldown_remaining": cooldown,
		"cooldown_total": total,
		"progress": 1.0 if active else cooldown_progress,
		"ready": ready,
		"cooldown_contract": "time",
		"initial_ready_allowed": false,
		"trigger_type": trigger_type,
		"color": color,
	}


func _resolve_status() -> String:
	if mirror_active:
		return "mirror_world"
	if size_shift_active:
		return "size_shift"
	if rabbit_active or rabbit_windup > 0.0:
		return "rabbit_projectile"
	return "charging"


func _is_alice_context(context: Dictionary) -> bool:
	return int(context.get("current_stage", STAGE_ID)) == STAGE_ID and str(context.get("stage_boss_variant", "")) == VARIANT_ID


func _is_cooldown_paused(context: Dictionary) -> bool:
	return bool(context.get(
		"active_item_boss_skill_cooldown_paused",
		context.get("active_item_tear_gas_cooldown_pause_active", false)
	))


func _can_auto_activate_mirror(context: Dictionary) -> bool:
	return (
		bool(context.get("ball_active", false))
		and not bool(context.get("waiting_for_serve", false))
		and not bool(context.get("lingpet_puppet_grab_active", false))
		and not bool(context.get("stage2_molewang_tunnel_scripted_active", false))
	)


func _get_boss_bottom_center(context: Dictionary) -> Vector2:
	var pos := _as_vector2(context.get("boss_pos", Geometry.boss_origin(context)), Geometry.boss_origin(context))
	return pos + Vector2(float(context.get("boss_paddle_width", 100.0)) * 0.5, float(context.get("boss_hitbox_height", 40.0)))


func _get_player_center(context: Dictionary) -> Vector2:
	return _as_vector2(context.get("player_pos", Geometry.player_origin(context)), Geometry.player_origin(context)) + _get_player_size(context) * 0.5


func _get_player_size(context: Dictionary) -> Vector2:
	return _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))


func _is_point_in_smoke(pos: Vector2, context: Dictionary, deps: Dictionary) -> bool:
	for value in _get_smoke_zones(context, deps):
		if not (value is Dictionary):
			continue
		var zone: Dictionary = value
		var opacity := float(zone.get("opacity", 0.0))
		var threshold := 50.0 if opacity > 1.0 else 0.20
		if opacity <= threshold:
			continue
		var center := _as_vector2(zone.get("center", zone.get("pos", Vector2.ZERO)), Vector2.ZERO)
		var radius_x := maxf(1.0, float(zone.get("radius_x", zone.get("radius", 1.0))))
		var radius_y := maxf(1.0, float(zone.get("radius_y", zone.get("radius", radius_x))))
		var relative := pos - center
		if relative.x * relative.x / (radius_x * radius_x) + relative.y * relative.y / (radius_y * radius_y) <= 1.0:
			return true
	return false


func _get_smoke_zones(context: Dictionary, deps: Dictionary) -> Array:
	for key in ["stage3_smoke_zones", "smoke_zones", "active_item_tear_gas_zones", "tear_gas_zones"]:
		var value: Variant = context.get(key, [])
		if value is Array and not value.is_empty():
			return value
	var runtime: Object = deps.get("active_item_runtime", null)
	if runtime != null and runtime.has_method("get_tear_gas_zones"):
		var zones: Variant = runtime.get_tear_gas_zones()
		if zones is Array:
			return zones
	return []


func _draw_array(source: Array, copy_arrays: bool) -> Array:
	return source.duplicate(true) if copy_arrays else source


func _play_audio(deps: Dictionary, method: String) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method(method):
		audio.call(method)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
