extends SceneTree

# F5 디버그 피커는 "보스만 바꾸기" 용도(사용자 결정 2026-09-14): 실 레지스트리와
# 실 매치 플로우 드라이버를 관통해 F5 로 다른 보스를 고르면 무공/퍽 레벨·스타포인트·
# 골드·장비·패시브·신화 상태·패들 배율·스킬 쿨감 배율은 그대로이고 점수·라운드만
# 리셋되어야 한다. 대조군으로 새 매치 리셋(reset_game)이 같은 상태를 지운다는 것을
# 같은 프로세스에서 보여 씰이 공허하지 않음을 증명한다.

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const State := preload("res://scripts/core/battle_scene_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")


class Owner:
	extends Node2D
	var values: Dictionary = State.DEFAULT_VALUES.duplicate(true)

	func _get(key: StringName) -> Variant:
		return values.get(str(key))

	func _set(key: StringName, value: Variant) -> bool:
		if not values.has(str(key)):
			return false
		values[str(key)] = value
		return true

	func request_battle_redraw() -> void:
		pass

	func set_tower_ascent_guardian_projection(_guardians: Array, _summoning: bool) -> void:
		pass


class FakeAudio:
	extends RefCounted
	var played_stage := 0

	func stop_bgm() -> void:
		pass

	func play_stage_bgm(stage_id: int) -> bool:
		played_stage = stage_id
		return true


class Registry:
	extends "res://scripts/resources/gameplay_module_registry.gd"
	var audio := FakeAudio.new()

	func get_instance(key: String) -> Variant:
		if key == "game_audio":
			return audio
		return super.get_instance(key)

	func get_cached_instance(key: String) -> Variant:
		if key == "game_audio":
			return audio
		return super.get_cached_instance(key)


const PERK_LEVELS := {"item_luck": 2, "common_bulk_up": 1}
const EQUIPMENT := {"weapon": "s5_probe_blade"}
const MYTHIC := {"probe": 1}

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(false)
	var owner := Owner.new()
	root.add_child(owner)
	current_scene = owner
	var registry := Registry.new()
	_seed_progression(owner, registry)
	# 자연 진입한 거미각시(카탈로그 boss_paddle_scale 1.30 → 130×52)에서 출발한다.
	var event_driver: Object = registry.get_instance("battle_scene_match_event_driver")
	event_driver.apply_tower_encounter_identity(owner, {"stage": 2, "variant": "arachne"})
	var ball_context := BallContext.new()
	_expect(_boss_size(ball_context, owner).is_equal_approx(Vector2(130.0, 52.0)), "control: natural Arachne identity sets the 130x52 collision size")
	var score: Object = registry.get_instance("match_score_state")
	score.force_score(2, 1)

	var picker := Picker.new()
	picker.toggle(owner)
	picker.selected_index = picker._find_stage_variant_index(2, "molewang")
	_expect(picker.selected_index >= 0, "picker lists Stage 2 Molewang")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	_expect(picker.handle_input(enter, owner, registry, Vector2(1280, 720)), "production picker accepts the boss switch")
	_expect(owner.current_stage == 2 and owner.stage_boss_variant == "molewang", "F5 switches to Stage 2 Molewang")
	_expect(score.player_score == 0 and score.boss_score == 0, "match score resets for the new boss")
	_check_progression(owner, registry, "after F5 boss switch")
	# 보존형 리셋은 보스 치수를 보존하므로 피커가 선택 보스의 카탈로그 치수를 다시 놓아야
	# 이전 보스의 충돌 크기(130×52)가 지굴왕(100×40)에 남지 않는다.
	_expect(_boss_size(ball_context, owner).is_equal_approx(Vector2(100.0, 40.0)), "F5 Molewang uses Molewang's 100x40 collision size, not the previous Arachne size")
	var stage2_state: Object = registry.get_cached_instance("stage2_boss_skill_state")
	_expect(stage2_state != null and str(stage2_state.get("active_variant")) == "molewang", "stage-2 variant skill state is synced to the new boss before any update tick")

	# 반대 방향: F5 거미각시는 카탈로그 배율(1.30)을 다시 적용한다 — 기본값 리셋이 아니다.
	picker.toggle(owner)
	picker.selected_index = picker._find_stage_variant_index(2, "arachne")
	_expect(picker.handle_input(enter, owner, registry, Vector2(1280, 720)), "production picker accepts the second boss switch")
	_expect(owner.stage_boss_variant == "arachne" and _boss_size(ball_context, owner).is_equal_approx(Vector2(130.0, 52.0)), "F5 Arachne re-applies the catalog paddle scale (130x52)")
	_check_progression(owner, registry, "after second F5 boss switch")

	# 대조군: 새 매치 리셋은 같은 진행 상태를 지운다 — 보존 단언이 공허하지 않다.
	var driver: Object = registry.get_instance("battle_scene_match_flow_driver")
	driver.reset_game(owner, registry, Callable(), Callable())
	var perk_state: Object = registry.get_cached_instance("runtime_perk_state")
	_expect(perk_state.runtime_skill_levels.is_empty() and (owner.get("runtime_perk_levels") as Dictionary).is_empty() and int(owner.get("runtime_perk_starpoints")) == 0 and (owner.get("equipment_slots") as Dictionary).is_empty(), "control: the full new-match reset wipes the same progression")

	current_scene = null
	owner.free()
	# S5 픽스처와 같은 정리: 실 탑 플로우가 만든 런타임 노드/호스트를 먼저 내린다.
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow != null and flow.has_method("_reset_runtime_state"):
		flow.call("_reset_runtime_state")
	registry.clear_all()
	await process_frame
	if _failures.is_empty():
		print("stage_debug_picker_progression_preserved_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _seed_progression(owner: Object, registry: Object) -> void:
	owner.set("current_stage", 1)
	owner.set("selected_character_type", "smasher")
	owner.set("runtime_perk_levels", PERK_LEVELS.duplicate(true))
	owner.set("runtime_perk_starpoints", 7)
	owner.set("runtime_perk_gold", 120)
	owner.set("equipment_slots", EQUIPMENT.duplicate(true))
	owner.set("passive_item_inventory", ["probe_charm"])
	owner.set("mythic_item_state", MYTHIC.duplicate(true))
	owner.set("runtime_paddle_scale", 1.3)
	owner.set("player_paddle_width", 155.0 * 1.3)
	var perk_state: Object = registry.get_instance("runtime_perk_state")
	perk_state.runtime_skill_levels = PERK_LEVELS.duplicate(true)
	var skill_config: Object = registry.get_instance("smasher_skill_config")
	skill_config.runtime_cooldown_multiplier = 0.8


func _check_progression(owner: Object, registry: Object, label: String) -> void:
	var perk_state: Object = registry.get_cached_instance("runtime_perk_state")
	_expect(perk_state != null and perk_state.runtime_skill_levels == PERK_LEVELS, "runtime perk levels survive " + label)
	_expect(owner.get("runtime_perk_levels") == PERK_LEVELS, "owner perk levels survive " + label)
	_expect(int(owner.get("runtime_perk_starpoints")) == 7 and int(owner.get("runtime_perk_gold")) == 120, "starpoints and gold survive " + label)
	_expect(owner.get("equipment_slots") == EQUIPMENT and owner.get("passive_item_inventory") == ["probe_charm"], "equipment and passive inventory survive " + label)
	_expect(owner.get("mythic_item_state") == MYTHIC, "mythic item state survives " + label)
	_expect(is_equal_approx(float(owner.get("runtime_paddle_scale")), 1.3) and is_equal_approx(float(owner.get("player_paddle_width")), 155.0 * 1.3), "paddle scale survives " + label)
	var skill_config: Object = registry.get_cached_instance("smasher_skill_config")
	_expect(skill_config != null and is_equal_approx(float(skill_config.runtime_cooldown_multiplier), 0.8), "skill cooldown multiplier survives " + label)


func _boss_size(ball_context: Object, owner: Object) -> Vector2:
	var context: Dictionary = ball_context.build_update_context(owner)
	return context.get("boss_paddle_size", Vector2.ZERO)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
