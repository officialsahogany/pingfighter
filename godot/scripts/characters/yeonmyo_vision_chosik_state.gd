extends RefCounted

const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const YeonmyoVisionChosikRenderer := preload(
	"res://scripts/characters/yeonmyo_vision_chosik_renderer.gd"
)

const SKILL_ID := CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID
const COST := CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_COST
const BASE_COOLDOWN_SEC := CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_COOLDOWN
const STATUS_SOURCE := "yeonmyo_vision_bonghongwe"
const THROW_DURATION_SEC := 0.82
const THROW_PEAK_HEIGHT := 150.0
const THROW_ROTATION_RADIANS := PI * 1.35
const THROW_TARGET_FORWARD_OFFSET := 70.0
const THROW_TARGET_SIDE_MARGIN := 40.0
const LANDING_SETTLE_SEC := 0.34
const CHEST_LIFETIME_SEC := 12.0
# The boss merely passing the chest opens it (user decision 2026-09-27). The chest
# lands 70px in front of the boss center, so a radius around the chest can never
# reach a boss walking its lane. Test the boss lane instead: the swept hitbox
# x-span must cross the chest column, within a vertical reach above the chest.
const CHEST_PASS_HALF_WIDTH := 26.0
const CHEST_PASS_REACH_ABOVE := 72.0
const CHEST_PASS_REACH_BELOW := 24.0
# A larger single-tick move is a relocation (round reset, scripted move), not a
# pass. Only its end position is tested.
const CHEST_PASS_MAX_SWEEP := 96.0
# The opened chest vents smoke for 7 seconds while its radius keeps widening.
# Afterwards the cloud dissolves in half a second (visual only, no confusion);
# kept short so visible-but-harmless smoke barely exists.
const SMOKE_EMIT_SEC := 7.0
const SMOKE_FADE_SEC := 0.5
const SMOKE_RADIUS_START := 36.0
const SMOKE_RADIUS_END := 140.0
const SMOKE_GROWTH_EXPONENT := 1.6
# The cloud billows out of the chest mouth, just above the chest center.
const SMOKE_CENTER_LIFT := 14.0
# Confusion lasts only while touching: entering and leaving use the same drawn
# circle (no exit grace). Refresh a short owned entry on every
# contact frame and clear the owned source on the first frame outside, like the
# lingpet doll curse. A missed clear still self-heals within these frames.
const SMOKE_CONTACT_REFRESH_FRAMES := 4.0
const DEFAULT_FIELD_SIZE := Vector2(760.0, 750.0)

var cooldown_remaining := 0.0
var cooldown_duration := BASE_COOLDOWN_SEC
var phase := "idle"
var throw_elapsed := 0.0
var active_remaining := 0.0
var landing_elapsed := 0.0
var smoke_elapsed := 0.0
var visual_time := 0.0
var throw_start_pos := Vector2.ZERO
var throw_target_pos := Vector2.ZERO
var throw_ground_pos := Vector2.ZERO
var throw_height := 0.0
var throw_rotation := 0.0
var throw_scale := 1.0
var chest_pos := Vector2.ZERO
var chest_opened := false
# Tower checkpoint schema field. It now latches "the boss touched this cast's
# smoke at least once"; confusion itself follows live contact.
var smoke_confusion_consumed := false
var field_size := DEFAULT_FIELD_SIZE
var _open_pending := false
var _boss_in_smoke := false
var _last_down_pressed := false
var _cached_status_effect_state: Object = null
var renderer: Object = YeonmyoVisionChosikRenderer.new()


func update(
	delta: float,
	input_snapshot: Dictionary,
	modifier_pressed: bool,
	player_pos: Vector2,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	var safe_delta := maxf(0.0, delta)
	cooldown_remaining = maxf(0.0, cooldown_remaining - safe_delta)
	visual_time += safe_delta
	_cache_runtime_deps(deps)
	_capture_field_size(config)
	_update_effects(safe_delta, config, deps)

	var down_pressed := bool(input_snapshot.get("down_pressed", false))
	var down_edge := down_pressed and not _last_down_pressed
	_last_down_pressed = down_pressed
	if not modifier_pressed or not down_edge:
		return {"activated": false, "movement_locked": false}
	if not _can_activate(config, deps):
		return {"activated": false, "movement_locked": false}
	return _activate(player_pos, config, deps)


func is_ready(special_gauge: float, equipped: bool = true) -> bool:
	return (
		equipped
		and cooldown_remaining <= 0.0
		and phase == "idle"
		and special_gauge >= COST
	)


func is_movement_locked() -> bool:
	return false


func has_visible_effects() -> bool:
	return phase in ["throw", "closed", "open"]


func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if renderer != null and has_visible_effects():
		renderer.draw(canvas, get_snapshot(), shake_offset)


func get_cooldown_ratio() -> float:
	return clampf(cooldown_remaining / maxf(0.001, cooldown_duration), 0.0, 1.0)


func get_snapshot() -> Dictionary:
	return {
		"cooldown_remaining": cooldown_remaining,
		"cooldown_ratio": get_cooldown_ratio(),
		"phase": phase,
		"throw_elapsed": throw_elapsed,
		"throw_duration": THROW_DURATION_SEC,
		"active_remaining": active_remaining,
		"chest_lifetime": CHEST_LIFETIME_SEC,
		"landing_elapsed": landing_elapsed,
		"landing_settle_duration": LANDING_SETTLE_SEC,
		"smoke_elapsed": smoke_elapsed,
		"smoke_emit_duration": SMOKE_EMIT_SEC,
		"smoke_fade_duration": SMOKE_FADE_SEC,
		"throw_start_pos": throw_start_pos,
		"throw_target_pos": throw_target_pos,
		"throw_ground_pos": throw_ground_pos,
		"throw_height": throw_height,
		"throw_rotation": throw_rotation,
		"throw_scale": throw_scale,
		"chest_pos": chest_pos,
		"smoke_center": get_smoke_center(),
		"smoke_radius": get_smoke_radius(),
		"smoke_alpha": get_smoke_alpha(),
		"field_size": field_size,
		"chest_opened": chest_opened,
		"boss_in_smoke": _boss_in_smoke,
		"smoke_confusion_consumed": smoke_confusion_consumed,
		"visual_time": visual_time,
	}


# Single owner of the smoke geometry: the renderer draws exactly this circle and
# the contact test uses exactly this circle.
func get_smoke_radius() -> float:
	if phase != "open":
		return 0.0
	var progress := clampf(smoke_elapsed / SMOKE_EMIT_SEC, 0.0, 1.0)
	var growth := 1.0 - pow(1.0 - progress, SMOKE_GROWTH_EXPONENT)
	return lerpf(SMOKE_RADIUS_START, SMOKE_RADIUS_END, growth)


func get_smoke_center() -> Vector2:
	return chest_pos - Vector2(0.0, SMOKE_CENTER_LIFT)


func get_smoke_alpha() -> float:
	if phase != "open":
		return 0.0
	# Full strength for the whole vent: while contact can confuse, the drawn edge
	# must stay at its calibrated visibility.
	if smoke_elapsed <= SMOKE_EMIT_SEC:
		return 1.0
	var fade := clampf(1.0 - (smoke_elapsed - SMOKE_EMIT_SEC) / SMOKE_FADE_SEC, 0.0, 1.0)
	return fade * fade


func is_boss_in_smoke() -> bool:
	return _boss_in_smoke


func reset_round(deps: Dictionary = {}) -> void:
	_cache_runtime_deps(deps)
	_clear_owned_confusion()
	phase = "idle"
	throw_elapsed = 0.0
	active_remaining = 0.0
	landing_elapsed = 0.0
	smoke_elapsed = 0.0
	visual_time = 0.0
	throw_start_pos = Vector2.ZERO
	throw_target_pos = Vector2.ZERO
	throw_ground_pos = Vector2.ZERO
	throw_height = 0.0
	throw_rotation = 0.0
	throw_scale = 1.0
	chest_pos = Vector2.ZERO
	chest_opened = false
	smoke_confusion_consumed = false
	_open_pending = false
	_boss_in_smoke = false
	_last_down_pressed = false


func reset_cooldowns() -> void:
	cooldown_remaining = 0.0


func advance_cooldowns_by_msec(bonus_msec: int, _time_now: int = -1) -> int:
	var bonus_seconds := float(maxi(0, bonus_msec)) / 1000.0
	if bonus_seconds <= 0.0 or cooldown_remaining <= 0.0:
		return 0
	cooldown_remaining = maxf(0.0, cooldown_remaining - bonus_seconds)
	return 1


func reduce_all_cooldowns_by_fraction(fraction: float, _time_now: int = -1) -> int:
	var safe_fraction := clampf(fraction, 0.0, 0.95)
	if safe_fraction <= 0.0 or cooldown_remaining <= 0.0:
		return 0
	cooldown_remaining = maxf(0.0, cooldown_remaining - cooldown_duration * safe_fraction)
	return 1


func reset() -> void:
	reset_round()
	cooldown_remaining = 0.0
	cooldown_duration = BASE_COOLDOWN_SEC


func _activate(player_pos: Vector2, config: Dictionary, deps: Dictionary) -> Dictionary:
	phase = "throw"
	throw_elapsed = 0.0
	active_remaining = 0.0
	landing_elapsed = 0.0
	smoke_elapsed = 0.0
	visual_time = 0.0
	throw_height = 0.0
	throw_rotation = 0.0
	throw_scale = 1.0
	chest_opened = false
	smoke_confusion_consumed = false
	_open_pending = false
	_boss_in_smoke = false
	var player_width := maxf(1.0, float(config.get("paddle_width", 155.0)))
	var player_height := maxf(1.0, float(config.get("paddle_height", 50.0)))
	throw_start_pos = player_pos + Vector2(player_width * 0.5, player_height * 0.15)
	var boss_pos := _as_vector2(config.get("boss_pos", Vector2(380.0, 45.0)), Vector2(380.0, 45.0))
	var boss_width := maxf(1.0, float(config.get("boss_paddle_width", 100.0)))
	var boss_height := maxf(1.0, float(config.get("boss_hitbox_height", 40.0)))
	throw_target_pos = boss_pos + Vector2(
		boss_width * 0.5,
		boss_height * 0.5 + THROW_TARGET_FORWARD_OFFSET
	)
	# Wide desktop stages are 1334px; a 760px literal would drop the chest far
	# from a boss on the right half (sibling Vision states clamp to config width).
	throw_target_pos.x = clampf(
		throw_target_pos.x,
		THROW_TARGET_SIDE_MARGIN,
		maxf(THROW_TARGET_SIDE_MARGIN, field_size.x - THROW_TARGET_SIDE_MARGIN)
	)
	throw_target_pos.y = clampf(throw_target_pos.y, 80.0, 650.0)
	throw_ground_pos = throw_start_pos
	chest_pos = throw_start_pos

	var cooldown := BASE_COOLDOWN_SEC
	var skill_config: Object = deps.get("skill_config", null)
	if skill_config != null and skill_config.has_method("get_cooldown_seconds"):
		cooldown = maxf(0.0, float(skill_config.get_cooldown_seconds(SKILL_ID)))
	cooldown_remaining = cooldown
	cooldown_duration = maxf(0.001, cooldown)
	var next_gauge := maxf(0.0, float(config.get("special_gauge", 0.0)) - COST)
	var owner: Object = deps.get("owner", null)
	if owner != null:
		owner.set("special_gauge", next_gauge)
	_play_activation_audio(deps)
	return {"activated": true, "movement_locked": false, "special_gauge": next_gauge}


func _update_effects(delta: float, config: Dictionary, deps: Dictionary) -> void:
	if phase == "throw":
		throw_elapsed = minf(THROW_DURATION_SEC, throw_elapsed + delta)
		var progress := clampf(throw_elapsed / THROW_DURATION_SEC, 0.0, 1.0)
		# The ground projection travels at a steady horizontal velocity while the
		# chest follows an actual gravity parabola above it. Keeping those two
		# quantities separate lets the renderer attach a moving shadow without a
		# player-to-chest tether line.
		throw_ground_pos = throw_start_pos.lerp(throw_target_pos, progress)
		throw_height = 4.0 * THROW_PEAK_HEIGHT * progress * (1.0 - progress)
		throw_rotation = THROW_ROTATION_RADIANS * progress
		throw_scale = 1.0 + (throw_height / THROW_PEAK_HEIGHT) * 0.12
		chest_pos = throw_ground_pos - Vector2(0.0, throw_height)
		if progress >= 1.0:
			phase = "closed"
			chest_pos = throw_target_pos
			throw_ground_pos = throw_target_pos
			throw_height = 0.0
			throw_rotation = 0.0
			throw_scale = 1.0
			active_remaining = CHEST_LIFETIME_SEC
			landing_elapsed = 0.0
			_play_audio(deps, "play_stage3_chest_land")
		return
	if phase == "closed":
		landing_elapsed = minf(LANDING_SETTLE_SEC, landing_elapsed + delta)
		# A pass during the landing bounce is remembered and the lid opens once the
		# chest has settled, so a boss crossing right at landing is never missed.
		if not _open_pending and _boss_passes_chest(config, deps):
			_open_pending = true
		if _open_pending and landing_elapsed >= LANDING_SETTLE_SEC:
			_open_chest(deps)
			_update_smoke_contact(config, deps)
			return
		active_remaining = maxf(0.0, active_remaining - delta)
		if active_remaining <= 0.0:
			phase = "idle"
		return
	if phase != "open":
		return
	smoke_elapsed += delta
	_update_smoke_contact(config, deps)
	if smoke_elapsed >= SMOKE_EMIT_SEC + SMOKE_FADE_SEC:
		_release_smoke_contact()
		phase = "idle"


func _open_chest(deps: Dictionary) -> void:
	chest_opened = true
	_open_pending = false
	phase = "open"
	smoke_elapsed = 0.0
	active_remaining = 0.0
	# Lid pop (the old result-box open cue) layered with the smoke vent (user
	# 2026-09-28: "둘다 같이 쓰자", vent from 1.1s past smokebomb's own lid pop).
	_play_audio(deps, "play_result_box_open")
	_play_audio(deps, "play_stage3_bonghongwe_vent")


func _boss_passes_chest(config: Dictionary, deps: Dictionary) -> bool:
	var boss_width := maxf(1.0, float(config.get("boss_paddle_width", 100.0)))
	var boss_height := maxf(1.0, float(config.get("boss_hitbox_height", 40.0)))
	var current_pos := _as_vector2(config.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var previous_pos := current_pos
	var owner: Object = deps.get("owner", null)
	if owner != null:
		current_pos = _get_owner_vector2(owner, "boss_pos", current_pos)
		previous_pos = _get_owner_vector2(owner, "boss_pos_prev", current_pos)
	if previous_pos.distance_to(current_pos) > CHEST_PASS_MAX_SWEEP:
		previous_pos = current_pos
	var swept_left := minf(previous_pos.x, current_pos.x)
	var swept_right := maxf(previous_pos.x, current_pos.x) + boss_width
	if swept_right < chest_pos.x - CHEST_PASS_HALF_WIDTH or swept_left > chest_pos.x + CHEST_PASS_HALF_WIDTH:
		return false
	var swept_top := minf(previous_pos.y, current_pos.y)
	var swept_bottom := maxf(previous_pos.y, current_pos.y) + boss_height
	return (
		swept_bottom >= chest_pos.y - CHEST_PASS_REACH_ABOVE
		and swept_top <= chest_pos.y + CHEST_PASS_REACH_BELOW
	)


func _update_smoke_contact(config: Dictionary, deps: Dictionary) -> void:
	# Only venting smoke is hazardous; the short fade after it is visual only.
	if smoke_elapsed > SMOKE_EMIT_SEC or _is_boss_status_immune(config, deps):
		_release_smoke_contact()
		return
	if not _is_boss_touching_smoke(config, deps):
		_release_smoke_contact()
		return
	if not _apply_confusion(SMOKE_CONTACT_REFRESH_FRAMES):
		return
	_boss_in_smoke = true
	smoke_confusion_consumed = true
	# Confusion only blocks new dashes; a dash already in flight would carry the
	# boss straight through the smoke, so contact ends it without recovery stun.
	var ai_state: Object = deps.get("boss_ai_state", null)
	if ai_state != null and ai_state.has_method("get_dash_token_snapshot"):
		var dash_snapshot_value: Variant = ai_state.get_dash_token_snapshot()
		if (
			dash_snapshot_value is Dictionary
			and bool((dash_snapshot_value as Dictionary).get("active", false))
			and ai_state.has_method("cancel_dash_without_stun")
		):
			ai_state.cancel_dash_without_stun(deps.get("audio", null))


func _is_boss_touching_smoke(config: Dictionary, deps: Dictionary) -> bool:
	var boss_width := maxf(1.0, float(config.get("boss_paddle_width", 100.0)))
	var boss_height := maxf(1.0, float(config.get("boss_hitbox_height", 40.0)))
	var boss_pos := _as_vector2(config.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var owner: Object = deps.get("owner", null)
	if owner != null:
		boss_pos = _get_owner_vector2(owner, "boss_pos", boss_pos)
	var center := get_smoke_center()
	var radius := get_smoke_radius()
	var nearest := Vector2(
		clampf(center.x, boss_pos.x, boss_pos.x + boss_width),
		clampf(center.y, boss_pos.y, boss_pos.y + boss_height)
	)
	return nearest.distance_squared_to(center) <= radius * radius


func _release_smoke_contact() -> void:
	if not _boss_in_smoke:
		return
	_boss_in_smoke = false
	_clear_owned_confusion()


func _apply_confusion(duration_frames: float) -> bool:
	if _cached_status_effect_state == null or not _cached_status_effect_state.has_method("apply_status"):
		return false
	_cached_status_effect_state.apply_status(
		"boss",
		"confusion",
		duration_frames,
		{},
		STATUS_SOURCE
	)
	return true


func _clear_owned_confusion() -> void:
	if _cached_status_effect_state != null and _cached_status_effect_state.has_method("clear_status"):
		_cached_status_effect_state.clear_status("boss", "confusion", STATUS_SOURCE)


func _cache_runtime_deps(deps: Dictionary) -> void:
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null:
		_cached_status_effect_state = status_effect_state


func _can_activate(config: Dictionary, deps: Dictionary) -> bool:
	if phase != "idle" or cooldown_remaining > 0.0:
		return false
	if not bool(config.get("ball_active", false)) or bool(config.get("player_skill_input_locked", false)):
		return false
	var skill_config: Object = deps.get("skill_config", null)
	if skill_config == null or not skill_config.has_method("is_skill_equipped"):
		return false
	if not bool(skill_config.is_skill_equipped(SKILL_ID)):
		return false
	return float(config.get("special_gauge", 0.0)) >= COST


func _is_boss_status_immune(config: Dictionary, deps: Dictionary) -> bool:
	if int(config.get("current_stage", 0)) != 2:
		return false
	if bool(config.get("stage2_speed_defense_status_immunity_active", false)) or bool(config.get("stage2_speed_defense_active", false)):
		return true
	var registry: Object = deps.get("registry", null)
	var stage2_state: Object = null
	if registry != null and registry.has_method("get_instance"):
		stage2_state = registry.get_instance("stage2_boss_skill_state")
	return stage2_state != null and stage2_state.has_method("is_boss_status_immune") and bool(stage2_state.is_boss_status_immune())


func _capture_field_size(config: Dictionary) -> void:
	var width := float(config.get("width", 0.0))
	var height := float(config.get("height", 0.0))
	if width > 0.0:
		field_size.x = width
	if height > 0.0:
		field_size.y = height


func _get_owner_vector2(owner: Object, property_name: String, fallback: Vector2) -> Vector2:
	var value: Variant = owner.get(property_name)
	return value if value is Vector2 else fallback


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback


func _play_activation_audio(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio == null:
		return
	if audio.has_method("play_stage3_dollcurse"):
		audio.play_stage3_dollcurse()
	elif audio.has_method("play_whip"):
		audio.play_whip()


func _play_audio(deps: Dictionary, method_name: String) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method(method_name):
		audio.call(method_name)
