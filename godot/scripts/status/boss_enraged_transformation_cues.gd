extends RefCounted

# 탑 분노 전투 시작 변신(boss_enraged_transformation_visual.gd)의 소리와 화면 흔들림. 효과 경로
# (battle_effects_update_controller)가 feedback 리셋 직후 매 프레임 부른다.
# 진행도(round_flow_state, 변신 중이 아니면 -1)가 떨림 시작·폭발 지점을 넘는 프레임에 한 번씩 낸다. 진행도만 비교하므로
# 한 프레임에 여러 번 불려도(따라잡기 틱) 두 번 내지 않고, 진행도가 줄면 새 변신으로 본다.
# 변신은 서브 대기 중에 돌기 때문에 효과 경로가 반복음 정리용으로 비우는 audio 가 아니라 원래 audio 를 받는다.
# 소리는 고정 음높이라 전역 난수를 쓰지 않는다(GameAudio.play_boss_enraged_transformation_*).

const Visual := preload("res://scripts/status/boss_enraged_transformation_visual.gd")

const BURST_SHAKE_SEC := 0.55
const BURST_SHAKE_X_PX := 12.0
const BURST_SHAKE_Y_PX := 8.0
# 떨림 후반(세기 0.55 이상)에는 화면 전체가 미세하게 웅웅 떤다(터지기 직전 최대 1.6px).
const RUMBLE_FROM := 0.55
const RUMBLE_MAX_PX := 1.6

var _last_progress := -1.0
# 씰 훅: 낸 떨림·폭발 신호 수.
var debug_charge_cues := 0
var debug_burst_cues := 0


func update(progress: float, feedback: Object, audio: Object) -> void:
	if progress < 0.0:
		_last_progress = -1.0
		return
	if progress < _last_progress:
		_last_progress = -1.0
	if _last_progress < Visual.TREMBLE_START and progress >= Visual.TREMBLE_START and progress < Visual.BURST_AT:
		debug_charge_cues += 1
		if audio != null and audio.has_method("play_boss_enraged_transformation_charge"):
			audio.play_boss_enraged_transformation_charge()
	if _last_progress < Visual.BURST_AT and progress >= Visual.BURST_AT:
		debug_burst_cues += 1
		if audio != null and audio.has_method("play_boss_enraged_transformation_burst"):
			audio.play_boss_enraged_transformation_burst()
		if feedback != null and feedback.has_method("max_decaying_screen_shake"):
			feedback.max_decaying_screen_shake(BURST_SHAKE_SEC, BURST_SHAKE_X_PX, BURST_SHAKE_Y_PX)
	_last_progress = progress
	var strength := Visual.tremble_strength(progress)
	if strength > RUMBLE_FROM and feedback != null and feedback.has_method("push_fixed_shake_offset"):
		var t := progress * Visual.DURATION
		var amplitude := RUMBLE_MAX_PX * (strength - RUMBLE_FROM) / (1.0 - RUMBLE_FROM)
		feedback.push_fixed_shake_offset(Vector2(sin(TAU * 19.0 * t), cos(TAU * 27.0 * t)) * amplitude)
