extends "res://scripts/stages/stage5/stage5_hongryun_state.gd"

# Keep the historic registry key and Hongryun API. Danhong owns a separate
# skill state; neither boss advances the other boss's clocks or cast state.
const DanhongState := preload("res://scripts/stages/stage5/stage5_danhong_state.gd")
const MukhyeonState := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")

var variant := "hongryun"
var danhong: RefCounted = DanhongState.new()
var mukhyeon: RefCounted = MukhyeonState.new()


func set_variant(value: String, deps: Dictionary = {}) -> void:
	var next := value if value in ["danhong", "mukhyeon"] else "hongryun"
	if next == variant:
		return
	_set_stage5_inferno_mode(false, deps)
	super.reset()
	danhong.reset()
	mukhyeon.reset()
	variant = next


func reset() -> void:
	super.reset()
	danhong.reset()
	mukhyeon.reset()


func reset_round() -> void:
	super.reset_round()
	danhong.reset_round()
	mukhyeon.reset_round()


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	set_variant(str(context.get("stage_boss_variant", "")), deps)
	if variant not in ["danhong", "mukhyeon"]:
		return super.update(delta, context, deps)
	var result: Dictionary = mukhyeon.update(delta, context, deps) if variant == "mukhyeon" else danhong.update(delta, context, deps)
	if int(context.get("current_stage", 1)) == 5 and not _is_timing_frozen(context):
		var frames := clampf(delta, 0.0, 0.1) * 60.0
		_update_starpoint_drops(frames, context, deps)
		_update_starpoint_particles(frames)
	result["skip_ball_motion_step"] = false
	return result


func register_boss_paddle_contact(ball_vel: Vector2, deps: Dictionary = {}, context: Dictionary = {}) -> Dictionary:
	set_variant(str(context.get("stage_boss_variant", variant)), deps)
	if variant == "mukhyeon":
		_roll_boss_hit_starpoint_drops(deps, context)
		return {"stage5_mukhyeon_contact_multiplier": mukhyeon.register_boss_contact(context, deps)}
	if variant == "danhong":
		_roll_boss_hit_starpoint_drops(deps, context)
		return {}
	return super.register_boss_paddle_contact(ball_vel, deps, context)


func get_hud_context(stage_background: Object = null, context: Dictionary = {}) -> Dictionary:
	if str(context.get("stage_boss_variant", variant)) == "mukhyeon":
		return mukhyeon.get_hud_context()
	if str(context.get("stage_boss_variant", variant)) == "danhong":
		return danhong.get_hud_context()
	return super.get_hud_context(stage_background, context)


func get_actor_draw_context() -> Dictionary:
	var result := super.get_actor_draw_context()
	if variant == "mukhyeon":
		result.merge(mukhyeon.get_actor_draw_context(), true)
	if variant == "danhong":
		result.merge(danhong.get_actor_draw_context(), true)
	return result


func query_talisman_collision(from_pos: Vector2, to_pos: Vector2, ball_vel: Vector2, ball_size: float) -> Dictionary:
	if variant != "danhong":
		return {}
	return danhong.query_talisman_collision(from_pos, to_pos, ball_vel, ball_size)


func commit_talisman_hit(hit: Dictionary, deps: Dictionary = {}) -> bool:
	return variant == "danhong" and danhong.commit_talisman_hit(hit, deps)


func query_mukhyeon_collision(from_pos: Vector2, to_pos: Vector2, ball_vel: Vector2, ball_size: float) -> Dictionary:
	return mukhyeon.query_collision(from_pos, to_pos, ball_vel, ball_size) if variant == "mukhyeon" else {}


func commit_mukhyeon_collision(hit: Dictionary, deps: Dictionary = {}) -> bool:
	return variant == "mukhyeon" and mukhyeon.commit_collision(hit, deps)


func resolve_mukhyeon_player_hits(context: Dictionary, deps: Dictionary = {}) -> void:
	if variant == "mukhyeon":
		mukhyeon.resolve_player_hits(context, deps)
