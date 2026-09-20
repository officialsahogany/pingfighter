extends RefCounted

const PlayerActorAnimationState := preload("res://scripts/characters/player_actor_animation_state.gd")
const BossActorAnimationState := preload("res://scripts/characters/boss_actor_animation_state.gd")

const PLAYER_HIT_ANIM_DURATION := 0.36
const BOSS_HIT_ANIM_DURATION := 0.60

# Mirrors Python `trigger_smasher_contact_animation` intensity multipliers.
const PLAYER_HIT_INTENSITY_NORMAL := 1.0
const PLAYER_HIT_INTENSITY_DRIVE := 1.5
const PLAYER_HIT_INTENSITY_POWER_SMASH := 2.0

var player_state: Object = PlayerActorAnimationState.new()
var boss_state: Object = BossActorAnimationState.new()


func reset() -> void:
	player_state.reset()
	boss_state.reset()


func update(delta: float, context: Dictionary) -> void:
	player_state.update(delta, context)
	boss_state.update(delta, context)


func trigger_player_hit(
	hit_pos: float,
	has_hit_texture: bool,
	hit_duration: float = PLAYER_HIT_ANIM_DURATION,
	intensity: float = PLAYER_HIT_INTENSITY_NORMAL
) -> void:
	# 접촉 트리거: 임팩트 프레임이 선언된 시트는 접촉 순간에 임팩트 프레임이 보이도록
	# 시작/스냅한다(선행 재생이 이미 돌고 있으면 뒤처진 만큼만 앞당김).
	player_state.trigger_contact_hit(hit_pos, has_hit_texture, hit_duration, intensity)


func trigger_boss_hit(boss_vel: float, has_hit_texture: bool, hit_duration: float = BOSS_HIT_ANIM_DURATION) -> void:
	boss_state.trigger_hit(boss_vel, has_hit_texture, hit_duration)


## 보스 "본체" 피격 과노출 플래시. trigger_boss_hit(공격 모션)과 별개다 -
## 공격 모션은 접촉 전에 선행 재생되고, 플래시는 실제 접촉 프레임에 점화된다.
func trigger_boss_hit_flash(tier: int) -> void:
	boss_state.trigger_damage_flash(tier)


func set_player_pending_contact_offset(offset_x: float) -> void:
	player_state.set_pending_contact_offset(offset_x)


func has_player_pending_contact_offset() -> bool:
	return player_state.has_pending_contact_offset()


func consume_player_pending_contact_offset() -> float:
	return player_state.consume_pending_contact_offset()


func get_player_hit_progress(hit_duration: float) -> float:
	return player_state.get_hit_progress(hit_duration)


func get_draw_context() -> Dictionary:
	var draw_context: Dictionary = player_state.get_draw_context()
	draw_context.merge(boss_state.get_draw_context(), true)
	return draw_context
