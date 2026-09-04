extends RefCounted

const CommandoFirearmAudioResolver := preload("res://scripts/characters/commando_firearm_audio_resolver.gd")

const FIRE_SUPPORT_EXPLOSION_SHAKE_AMOUNT := 1.6
const FIRE_SUPPORT_EXPLOSION_SHAKE_INTENSITY := 10.0
# pingfighter.py:112103, 95854-95859 — 10f 동안 X 6px/Y 4.8px에서 0까지 선형 감쇠.
const BAZOOKA_EXPLOSION_SHAKE_DURATION := 10.0 / 60.0
const BAZOOKA_EXPLOSION_SHAKE_PEAK_X := 6.0
const BAZOOKA_EXPLOSION_SHAKE_PEAK_Y := 4.8


static func spawn_shared_impact_particles(
	pos: Vector2,
	color: Color,
	velocity: Vector2,
	intensity: float,
	deps: Dictionary
) -> void:
	var impact_effects: Object = deps.get("impact_effects", null)
	if impact_effects == null or not impact_effects.has_method("spawn_hit_particles"):
		return
	impact_effects.spawn_hit_particles(pos, color, velocity, intensity, velocity.length())


static func trigger_hit_feedback(feedback_profile: Dictionary, deps: Dictionary) -> void:
	var feedback: Object = deps.get("feedback", null)
	if feedback == null:
		return
	var shake_amount: float = float(feedback_profile.get("shake_amount", 0.04))
	var shake_intensity: float = float(feedback_profile.get("shake_intensity", 1.2))
	if feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(shake_amount, shake_intensity)
	elif feedback.has_method("set_screen_shake"):
		feedback.set_screen_shake(shake_amount, shake_intensity)


static func trigger_explosion_screen_shake(weapon_id: String, deps: Dictionary) -> void:
	var feedback: Object = deps.get("feedback", null)
	if feedback == null:
		return
	if weapon_id == "fire_support":
		if feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(FIRE_SUPPORT_EXPLOSION_SHAKE_AMOUNT, FIRE_SUPPORT_EXPLOSION_SHAKE_INTENSITY)
		elif feedback.has_method("set_screen_shake"):
			feedback.set_screen_shake(FIRE_SUPPORT_EXPLOSION_SHAKE_AMOUNT, FIRE_SUPPORT_EXPLOSION_SHAKE_INTENSITY)
	elif weapon_id == "bazooka":
		if feedback.has_method("max_decaying_screen_shake"):
			feedback.max_decaying_screen_shake(
				BAZOOKA_EXPLOSION_SHAKE_DURATION,
				BAZOOKA_EXPLOSION_SHAKE_PEAK_X,
				BAZOOKA_EXPLOSION_SHAKE_PEAK_Y
			)
		elif feedback.has_method("max_screen_shake"):
			feedback.max_screen_shake(BAZOOKA_EXPLOSION_SHAKE_DURATION, BAZOOKA_EXPLOSION_SHAKE_PEAK_X)
	else:
		return


static func trigger_boss_hit_animation(context: Dictionary, deps: Dictionary) -> void:
	var animation_state: Object = deps.get("animation_state", null)
	if animation_state == null or not animation_state.has_method("trigger_boss_hit"):
		return
	animation_state.trigger_boss_hit(
		float(context.get("boss_vel", 0.0)),
		bool(context.get("boss_has_hit_sprite", false))
	)


static func register_ball_hit_pulse(
	pos: Vector2,
	velocity: Vector2,
	intensity: float,
	weapon_id: String,
	deps: Dictionary,
	base_weapon_id: String
) -> void:
	var ball_effects: Object = deps.get("ball_effects", null)
	if ball_effects == null or not ball_effects.has_method("register_hit_pulse"):
		return
	ball_effects.register_hit_pulse(
		pos,
		velocity,
		clamp(intensity, 0.0, 1.0),
		CommandoFirearmAudioResolver.get_ball_hit_pulse_kind(weapon_id, base_weapon_id)
	)
