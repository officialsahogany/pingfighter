extends "res://scripts/stages/stage3/stage3_boss_skill_state.gd"

const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const TeddyBearBossState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")
const AliceBossState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")

var teddy_bear_state: Object = TeddyBearBossState.new()
var alice_state: Object = AliceBossState.new()
var active_variant := "yeonmyo"


func reset() -> void:
	super.reset()
	if teddy_bear_state != null:
		teddy_bear_state.reset()
	if alice_state != null:
		alice_state.reset()


func reset_round(deps: Dictionary = {}) -> void:
	if active_variant == "teddy_bear":
		teddy_bear_state.reset_round()
	elif active_variant == "alice":
		alice_state.reset_round(deps)
		var had_starpoints := _starpoint_state != null and bool(_starpoint_state.has_runtime_state())
		if _starpoint_state != null:
			_starpoint_state.clear()
			if had_starpoints:
				_starpoint_state.hide_all_existing_visual_hosts()
	else:
		super.reset_round()


func update(delta: float, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if not _select_explicit_variant(context):
		return {}
	if active_variant == "teddy_bear":
		return teddy_bear_state.update(delta, context, deps)
	if active_variant == "alice":
		var alice_deps := deps.duplicate(false)
		alice_deps["stage3_starpoint_state"] = _starpoint_state
		if int(context.get("current_stage", 3)) == 3:
			_starpoint_state.update(clampf(delta, 0.0, 0.05) * 60.0, context, alice_deps)
		return alice_state.update(delta, context, alice_deps)
	return super.update(delta, context, deps)


func register_boss_hit(ball_vel: Vector2, context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if not _select_explicit_variant(context):
		return {}
	if active_variant == "teddy_bear":
		return teddy_bear_state.register_boss_hit(ball_vel, context, deps)
	if active_variant == "alice":
		return alice_state.register_boss_hit(ball_vel, context, deps)
	return super.register_boss_hit(ball_vel, context, deps)


func handle_score_event(scoring_side: String, score_result: Dictionary, deps: Dictionary = {}) -> void:
	if active_variant == "teddy_bear":
		teddy_bear_state.handle_score_event(scoring_side, score_result, deps)
	elif active_variant == "alice":
		alice_state.handle_score_event(scoring_side, score_result, deps)
	else:
		super.handle_score_event(scoring_side, score_result, deps)


func get_hud_context(stage_background: Object = null, context: Dictionary = {}) -> Dictionary:
	if active_variant == "teddy_bear":
		return teddy_bear_state.get_hud_context(stage_background, context)
	if active_variant == "alice":
		return alice_state.get_hud_context(stage_background, context)
	return super.get_hud_context(stage_background, context)


func get_actor_draw_context(copy_arrays: bool = false) -> Dictionary:
	if active_variant == "teddy_bear":
		return teddy_bear_state.get_actor_draw_context(copy_arrays)
	if active_variant == "alice":
		var alice_context: Dictionary = alice_state.get_actor_draw_context(copy_arrays)
		alice_context.merge(_starpoint_state.get_actor_draw_context(copy_arrays), true)
		return alice_context
	return super.get_actor_draw_context(copy_arrays)


func get_boss_gauge_progress() -> float:
	if active_variant in ["teddy_bear", "alice"]:
		return 0.0
	return super.get_boss_gauge_progress()


# HUD bumper payload readies the selected card; the normal trigger still casts it.
func reset_slot_cooldown(skill_id: String) -> bool:
	if active_variant == "teddy_bear":
		match skill_id:
			"cotton_throw": teddy_bear_state.cotton_throw_cooldown = 0.0
			"cotton_bomb": teddy_bear_state.cotton_bomb_cooldown = 0.0
			"deadly_hug": teddy_bear_state.deadly_hug_cooldown = 0.0
			"heart_beam": teddy_bear_state.heart_beam_cooldown = 0.0
			_: return false
	elif active_variant == "alice":
		match skill_id:
			"mirror_world": alice_state.mirror_cooldown = 0.0
			"size_shift": alice_state.size_shift_cooldown = 0.0
			"rabbit_projectile": alice_state.rabbit_cooldown = 0.0
			_: return false
	else:
		match skill_id:
			"tear_shower": _tear_shower_state.tears_cooldown = 0.0
			"curse_chest": _curse_chest_state.curse_cooldown = 0.0
			"psycho_ball": _psychoball_state.psycho_cooldown = 0.0
			_: return false
	return true


func is_curse_reverse_active() -> bool:
	return false if active_variant in ["teddy_bear", "alice"] else super.is_curse_reverse_active()


func is_psychoball_hitstop_active() -> bool:
	return false if active_variant in ["teddy_bear", "alice"] else super.is_psychoball_hitstop_active()


func is_kuromi_awakening_active() -> bool:
	if active_variant == "teddy_bear":
		return teddy_bear_state.is_kuromi_awakening_active()
	if active_variant == "alice":
		return alice_state.is_kuromi_awakening_active()
	return super.is_kuromi_awakening_active()


func is_kuromi_ball_hidden() -> bool:
	return false if active_variant in ["teddy_bear", "alice"] else super.is_kuromi_ball_hidden()


func force_kuromi_awake() -> void:
	if active_variant == "teddy_bear":
		teddy_bear_state.force_kuromi_awake()
	elif active_variant == "alice":
		alice_state.force_kuromi_awake()
	else:
		super.force_kuromi_awake()


func is_deadly_hug_dash_blocked() -> bool:
	return active_variant == "teddy_bear" and teddy_bear_state.is_deadly_hug_dash_blocked()


func get_snapshot() -> Dictionary:
	if active_variant == "teddy_bear":
		return teddy_bear_state.get_snapshot()
	if active_variant == "alice":
		var alice_snapshot: Dictionary = alice_state.get_snapshot()
		alice_snapshot.merge(_starpoint_state.get_snapshot(), true)
		return alice_snapshot
	return super.get_snapshot()


# 스테이지 진입(탑 노드 전환 리셋 직후) 시 오너의 변형 보스를 즉시 고른다.
# `update()` 는 공 생성 인트로 동안 호출되지 않으므로, 이 훅이 없으면 이전
# 노드의 `active_variant` 가 인트로 내내 draw/HUD/AI 컨텍스트로 새어 나간다.
# 반환값은 _select_explicit_variant 와 같다(키 부재·미포팅 변형이면 false, 유지).
func sync_variant_for_stage_entry(context: Dictionary) -> bool:
	return _select_explicit_variant(context)


func _select_explicit_variant(context: Dictionary) -> bool:
	# An ABSENT key means the caller lost the variant context, so fail closed
	# rather than routing a variant boss into the default boss logic. A key that
	# is PRESENT but empty is the legitimate campaign state: entering at stage 1
	# normalizes to "" and no non-tower transition ever rewrites the owner field,
	# so "" must still resolve to this stage's default boss.
	if not context.has("stage_boss_variant"):
		return false
	var requested: Variant = context.get("stage_boss_variant", "")
	if str(requested).strip_edges().is_empty():
		active_variant = StageBossVariantCatalog.get_default_variant(3)
		return true
	if not StageBossVariantCatalog.is_ported_variant(3, requested):
		return false
	active_variant = StageBossVariantCatalog.normalize_variant(3, requested)
	return true
