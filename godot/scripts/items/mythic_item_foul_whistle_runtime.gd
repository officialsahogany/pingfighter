extends RefCounted

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkConversionValues := preload("res://scripts/characters/perk_conversion_values.gd")
const RuntimePerkActivationNotifier := preload(
	"res://scripts/characters/runtime_perk_activation_notifier.gd"
)

const ITEM_FOUL_WHISTLE := "foul_whistle"
# 연출 길이(2.2초): 리셋 박자(RESET_FRAME) 뒤로 재시작 박자와 여운이 이어진다(foul_whistle_reversal_renderer 박자표).
const TOTAL_FRAMES := 132.0
const RESET_FRAME := 70.0
# 반전결 연출이 "재시작!" 을 직접 그린다: 일반 재시작 알림 대신 이 발표자 이름으로 서브 보류만 건다.
const RESTART_NOTICE_PRESENTER := "foul_whistle"
# 발동 순간부터 리셋 박자까지 서브를 묶어 둔다(리셋 전에 서브하면 리셋이 공을 되돌려 놓는다). 리셋 박자에 다시 건다.
const HOLD_UNTIL_RESET_SECONDS := RESET_FRAME / 60.0 + 0.10
const PLAYFIELD_HEIGHT := 750.0


func is_equipped(runtime: Object) -> bool:
	return runtime.roll_query.has_equipped_item_name(runtime, ITEM_FOUL_WHISTLE)


func is_active(runtime: Object) -> bool:
	if PerkConversionFlags.is_enabled():
		return _get_converted_perk_level(runtime, ITEM_FOUL_WHISTLE) > 0
	return is_equipped(runtime)


func get_negate_chance_pct(runtime: Object) -> float:
	if PerkConversionFlags.is_enabled():
		return _get_converted_perk_value(runtime, ITEM_FOUL_WHISTLE, "negate_chance_pct")
	if not is_equipped(runtime):
		return 0.0
	return clamp(runtime.roll_query.get_equipped_roll_sum(runtime, ITEM_FOUL_WHISTLE, "negate_chance_pct"), 0.0, 100.0)


func get_negate_chance(runtime: Object) -> float:
	return get_negate_chance_pct(runtime) / 100.0


# audio_source 는 득점 경로에서는 매치 흐름 deps(Dictionary)다. 그 owner 의 공 위치를 실점 자리로 적어 연출이 거기서 시작한다.
func try_trigger(runtime: Object, loss_type: String = "round", audio_source: Variant = null) -> bool:
	if not is_active(runtime) or runtime.foul_whistle_state.animation_active:
		return false
	var chance: float = get_negate_chance(runtime)
	if chance <= 0.0 or randf() >= chance:
		return false
	runtime.foul_whistle_state.start(loss_type, _resolve_concede_origin(audio_source))
	runtime.audio_router.play_foul_whistle_audio(runtime, audio_source)
	RuntimePerkActivationNotifier.notify_runtime_state(
		runtime.runtime_perk_state_ref,
		ITEM_FOUL_WHISTLE,
		"score_negated",
		{"loss_type": loss_type}
	)
	return true


func consume_reset_ready(runtime: Object) -> bool:
	return runtime.foul_whistle_state.consume_reset_ready()


func is_effect_active(runtime: Object) -> bool:
	return runtime.foul_whistle_state.animation_active


func clear_runtime(runtime: Object) -> void:
	runtime.foul_whistle_state.clear()


# 라운드 경계(신화 reset_round): 반전결 자신의 리셋이 지나가는 경계에서는 재시작 박자·여운을 남긴다.
func clear_round_runtime(runtime: Object) -> void:
	runtime.foul_whistle_state.clear_round()


func update_runtime(runtime: Object, fps_scale: float) -> void:
	runtime.foul_whistle_state.update(fps_scale, RESET_FRAME, TOTAL_FRAMES)


# 플레이어 골라인을 넘은 공의 가로 자리(전장 좌표, 골라인 높이로 고정). 모르면 x < 0(연출이 가운데 아래에서 시작).
static func _resolve_concede_origin(source: Variant) -> Vector2:
	if not (source is Dictionary):
		return Vector2(-1.0, -1.0)
	var owner: Variant = (source as Dictionary).get("owner", null)
	if not (owner is Object) or not is_instance_valid(owner):
		return Vector2(-1.0, -1.0)
	var ball_value: Variant = (owner as Object).get("ball_pos")
	if not (ball_value is Vector2):
		return Vector2(-1.0, -1.0)
	var width_value: Variant = (owner as Object).get("playfield_width")
	var width: float = float(width_value) if width_value != null else 760.0
	var ball: Vector2 = ball_value
	return Vector2(clampf(ball.x, 0.0, maxf(1.0, width)), PLAYFIELD_HEIGHT)


func _get_converted_perk_value(runtime: Object, perk_id: String, key: String) -> float:
	var level := _get_converted_perk_level(runtime, perk_id)
	if level <= 0:
		return 0.0
	return PerkConversionValues.get_value(perk_id, key, level, runtime.runtime_perk_state_ref if runtime != null else null)


func _get_converted_perk_level(runtime: Object, perk_id: String) -> int:
	if runtime != null and runtime.has_method("get_converted_perk_effect_level"):
		return max(0, int(runtime.get_converted_perk_effect_level(perk_id)))
	return 0
