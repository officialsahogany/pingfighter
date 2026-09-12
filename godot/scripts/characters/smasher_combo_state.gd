extends RefCounted

const SmasherComboEffectState := preload("res://scripts/characters/smasher_combo_effect_state.gd")
const SmasherComboProgressState := preload("res://scripts/characters/smasher_combo_progress_state.gd")
const SmasherComboRules := preload("res://scripts/characters/smasher_combo_rules.gd")

var effect_state: Object = SmasherComboEffectState.new()
var progress_state: Object = SmasherComboProgressState.new()
var rules: Object = SmasherComboRules.new()


func reset_combo() -> void:
	progress_state.reset_combo()


func clear_effects() -> void:
	effect_state.reset()
	progress_state.clear_gauge_smooth()


func start_dash_combo_grace() -> void:
	progress_state.start_dash_combo_grace()


func update_timers(fps_scale: float) -> void:
	progress_state.update_timers(fps_scale)
	effect_state.update(fps_scale)


func register_hit(_pos: Vector2) -> void:
	progress_state.register_hit()


func start_effect(_pos: Vector2, _new_combo_count: int) -> void:
	effect_state.reset()


func get_effective_combo() -> int:
	return progress_state.get_effective_combo()


func get_gauge_bonus_pct(check_combo_count: int) -> float:
	return rules.get_gauge_bonus_pct(check_combo_count, progress_state.get_min_skill_count())


func get_gauge_gain(base_gain: float) -> float:
	return rules.get_gauge_gain(base_gain, progress_state.get_combo_count(), progress_state.get_min_skill_count())


func get_combo_color(check_combo_count: int) -> Color:
	return rules.get_combo_color(check_combo_count)


func get_combo_glow_color(check_combo_count: int) -> Color:
	return rules.get_combo_glow_color(check_combo_count)


func get_combo_count() -> int:
	return progress_state.get_combo_count()


func get_dash_combo_grace_timer() -> float:
	return progress_state.get_dash_combo_grace_timer()


func get_dash_combo_grace_count() -> int:
	return progress_state.get_dash_combo_grace_count()


func is_effect_active() -> bool:
	return effect_state.is_active()


func has_particles() -> bool:
	return effect_state.has_particles()


func get_effect_timer_frames() -> float:
	return effect_state.get_timer_frames()


func get_effect_pos() -> Vector2:
	return effect_state.get_pos()


func get_effect_count() -> int:
	return effect_state.get_count()


func get_particles() -> Array[Dictionary]:
	return effect_state.get_particles()


func get_gauge_smooth() -> float:
	return progress_state.get_gauge_smooth()


func get_min_skill_count() -> int:
	return progress_state.get_min_skill_count()


func get_effect_duration_frames() -> float:
	return effect_state.get_effect_duration_frames()


func get_dash_combo_grace_frames() -> float:
	return progress_state.get_dash_combo_grace_frames()


func get_gauge_max_count() -> float:
	return progress_state.get_gauge_max_count()


## 캐릭터 옆 세로 콤보 바(stage1_smasher_combo_side_gauge_renderer.gd)가
## 읽는 평면 키를 actor 컨텍스트에 제자리 기록한다(프레임당 Dictionary 할당
## 없음). 가시 조건은 옛 필러 게이지와 동일: 콤보(또는 대시 유예 콤보)가
## 살아 있거나 게이지 잔량이 아직 스르륵 빠지는 중.
func write_side_gauge_draw_context(target: Dictionary) -> void:
	var combo_count: int = progress_state.get_combo_count()
	var grace_count: int = progress_state.get_dash_combo_grace_count()
	var gauge_smooth: float = progress_state.get_gauge_smooth()
	var display_combo: int = combo_count if combo_count > 0 else grace_count
	var visible: bool = display_combo > 0 or gauge_smooth > 0.01
	target["smasher_combo_side_gauge_visible"] = visible
	if not visible:
		return
	var in_grace: bool = combo_count == 0 and grace_count > 0
	var grace_ratio: float = 1.0
	var grace_frames: float = progress_state.get_dash_combo_grace_frames()
	if in_grace and grace_frames > 0.0:
		grace_ratio = clamp(progress_state.get_dash_combo_grace_timer() / grace_frames, 0.0, 1.0)
	var combo_for_color: int = max(1, display_combo)
	target["smasher_combo_display_count"] = display_combo
	target["smasher_combo_in_grace"] = in_grace
	target["smasher_combo_grace_ratio"] = grace_ratio
	target["smasher_combo_gauge_progress"] = clamp(gauge_smooth, 0.0, 1.0)
	target["smasher_combo_gauge_max_count"] = int(progress_state.get_gauge_max_count())
	target["smasher_combo_color"] = rules.get_combo_color(combo_for_color)
	target["smasher_combo_glow_color"] = rules.get_combo_glow_color(combo_for_color)
