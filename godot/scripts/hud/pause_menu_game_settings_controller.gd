extends RefCounted

# 설정 → 게임 탭 소유자: 투척류 아이템 조준 방식(자동 / 수동)의 동기화·순환·선택·초기화와 표시 문구.
# 값의 저장·정규화는 scripts/core/throw_aim_settings.gd 가 소유한다.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ThrowAimSettings := preload("res://scripts/core/throw_aim_settings.gd")

var throw_aim_mode := ThrowAimSettings.THROW_AIM_MODE_DEFAULT


func sync() -> String:
	throw_aim_mode = ThrowAimSettings.get_throw_aim_mode()
	return throw_aim_mode


func cycle(direction: int) -> String:
	if direction == 0:
		return throw_aim_mode
	throw_aim_mode = ThrowAimSettings.cycle_throw_aim_mode(direction)
	return throw_aim_mode


func set_mode(mode: String) -> String:
	throw_aim_mode = ThrowAimSettings.set_throw_aim_mode(mode)
	return throw_aim_mode


func reset() -> String:
	throw_aim_mode = ThrowAimSettings.reset_throw_aim_mode()
	return throw_aim_mode


func is_manual() -> bool:
	return throw_aim_mode == ThrowAimSettings.THROW_AIM_MODE_MANUAL


func get_mode_label(mode: String = "") -> String:
	var resolved := ThrowAimSettings.normalize_throw_aim_mode(mode if not mode.is_empty() else throw_aim_mode)
	if resolved == ThrowAimSettings.THROW_AIM_MODE_AUTO:
		return _text("game.throw_aim.auto", "자동 조준")
	return _text("game.throw_aim.manual", "수동 조준")


func get_mode_note(mode: String = "") -> String:
	var resolved := ThrowAimSettings.normalize_throw_aim_mode(mode if not mode.is_empty() else throw_aim_mode)
	if resolved == ThrowAimSettings.THROW_AIM_MODE_AUTO:
		return _text("game.throw_aim.note.auto", "사용 즉시 보스 쪽으로 던집니다.")
	return _text("game.throw_aim.note.manual", "번호키로 들고 마우스로 겨눈 뒤 좌클릭으로 던집니다.")


func _text(key: String, fallback: String = "") -> String:
	return LanguageSettings.translate(key, fallback)
