extends "res://scripts/stages/stage4/stage4_ponk_skill_state.gd"

const BiyeonState := preload("res://scripts/stages/stage4/stage4_biyeon_state.gd")
const UreState := preload("res://scripts/stages/stage4/stage4_ure_state.gd")
var variant := "ponk"
var biyeon: RefCounted = BiyeonState.new()
var ure: RefCounted = UreState.new()
var full_skill_cutin_state: Object:
	get:
		if variant == "biyeon":
			return biyeon.full_skill_cutin_state
		if variant == "ure":
			return ure.full_skill_cutin_state
		return null


func is_full_skill_cutin_active() -> bool:
	if variant == "biyeon":
		return biyeon.is_full_skill_cutin_active()
	if variant == "ure":
		return ure.is_full_skill_cutin_active()
	return false


func advance_full_skill_cutin(delta: float) -> void:
	if variant == "biyeon":
		biyeon.advance_full_skill_cutin(delta)
	elif variant == "ure":
		ure.advance_full_skill_cutin(delta)


func cancel_full_skill_cutin() -> void:
	biyeon.cancel_full_skill_cutin()
	ure.cancel_full_skill_cutin()


func apply_player_motion_override(result: Dictionary, owner: Object = null) -> bool:
	if variant == "biyeon":
		return biyeon.apply_player_motion_override(result, owner)
	if variant == "ure":
		return ure.apply_player_motion_override(result, owner)
	return false


func apply_boss_motion_override(result: Dictionary, owner: Object = null) -> bool:
	if variant == "biyeon":
		return biyeon.apply_boss_motion_override(result, owner)
	if variant == "ure":
		return ure.apply_boss_motion_override(result, owner)
	return false


func get_boss_ai_speed_multiplier() -> float:
	if variant == "biyeon":
		return biyeon.get_boss_ai_speed_multiplier()
	if variant == "ure":
		return ure.get_boss_ai_speed_multiplier()
	return 1.0


func set_variant(value: String, deps: Dictionary = {}) -> void:
	var next := value if value in ["biyeon", "ure"] else "ponk"
	if next == variant:
		return
	super.reset_round(deps)
	super.reset()
	biyeon.reset()
	ure.reset()
	variant = next


func reset() -> void:
	super.reset()
	biyeon.reset()
	ure.reset()


func reset_round(deps: Dictionary = {}) -> void:
	super.reset_round(deps)
	biyeon.reset_round()
	ure.reset_round()


func update(delta: float, context: Dictionary = {}, deps: Dictionary = {}) -> Dictionary:
	set_variant(str(context.get("stage_boss_variant", "")), deps)
	if variant == "ure":
		return ure.update(delta, context, deps)
	return biyeon.update(delta, context, deps) if variant == "biyeon" else super.update(delta, context, deps)


func handle_score_event(scoring_side: String, score_result: Dictionary, deps: Dictionary = {}) -> void:
	if variant == "ure":
		ure.reset_round()
	elif variant == "biyeon":
		biyeon.reset_round()
	else:
		super.handle_score_event(scoring_side, score_result, deps)


func register_boss_hit(ball_vel: Vector2, context: Dictionary = {}, deps: Dictionary = {}) -> Dictionary:
	set_variant(str(context.get("stage_boss_variant", variant)), deps)
	if variant == "ure":
		ure.register_boss_hit(context, deps)
		return ure.get_hud_context()
	if variant == "biyeon":
		biyeon.register_boss_hit(context, deps)
		return biyeon.get_hud_context()
	return super.register_boss_hit(ball_vel, context, deps)


func apply_gauge_delta(delta: float) -> Dictionary:
	if variant == "ure":
		return ure.get_hud_context()
	return biyeon.get_hud_context() if variant == "biyeon" else super.apply_gauge_delta(delta)


func apply_ball_motion(scene: Dictionary, context: Dictionary = {}, deps: Dictionary = {}, fps_scale: float = 1.0) -> bool:
	set_variant(str(context.get("stage_boss_variant", variant)), deps)
	if variant == "ure":
		return ure.apply_ball_motion(scene, context, deps, fps_scale)
	return biyeon.apply_ball_motion(scene, context, fps_scale) if variant == "biyeon" else super.apply_ball_motion(scene, context, deps, fps_scale)


func resolve_ball_collision(scene: Dictionary, context: Dictionary = {}, deps: Dictionary = {}) -> bool:
	if variant == "ure":
		return ure.resolve_ball_collision(scene, context, deps)
	return false if variant == "biyeon" else super.resolve_ball_collision(scene, context, deps)


func get_hud_context() -> Dictionary:
	if variant == "ure":
		return ure.get_hud_context()
	return biyeon.get_hud_context() if variant == "biyeon" else super.get_hud_context()


func get_skill_card_hud_context(owner: Object = null, context: Dictionary = {}) -> Dictionary:
	if variant == "ure":
		return ure.get_hud_context()
	return biyeon.get_hud_context() if variant == "biyeon" else super.get_skill_card_hud_context(owner, context)


func get_actor_draw_context(copy_arrays: bool = false) -> Dictionary:
	if variant == "ure":
		return ure.get_actor_draw_context()
	return biyeon.get_actor_draw_context() if variant == "biyeon" else super.get_actor_draw_context(copy_arrays)


func query_biyeon_collision(from: Vector2, to: Vector2, velocity: Vector2, ball_size: float) -> Dictionary:
	return biyeon.query_collision(from, to, velocity, ball_size) if variant == "biyeon" else {}


func commit_biyeon_collision(hit: Dictionary) -> bool:
	return variant == "biyeon" and biyeon.commit_collision(hit)
