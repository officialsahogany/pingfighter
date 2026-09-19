extends SceneTree

# F5 디버그 피커로 전투에 직접 진입하면 매치 리셋(reset_for_continue →
# match_score_state.reset)이 불씨 모드를 끄는데, 자연 전환의 로딩 스텝 2
# (configure_ember_battle)를 밟지 않아 런 중에도 옛 7점제(0:0)로 떨어지고 ember_mode
# 스테이크에 매달린 상단 정보 띠가 사라졌다(사용자 보고 2026-09-19). 실 레지스트리·
# 실 탑 플로우·실 매치 플로우 드라이버를 관통해 (1) 런이 없으면 7점제 그대로,
# (2) 런이 시작된 상태면 F5 뒤에도 현재 노드의 보스 불씨로 불씨 모드가 다시 걸리고
# 스코어보드·HUD 프로젝션이 그것을 읽는지 본다. 역방향은 피커가 예전에 하던 것과
# 같은 리셋만 호출해 불씨 모드가 실제로 꺼지는 것을 같은 프로세스에서 보인다.

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const State := preload("res://scripts/core/battle_scene_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")

const NODE_ID := "f5-ember-node"
const NODE_BOSS_EMBER := 4
const CLASSIC_WIN_GOAL := 7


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

	func stop_bgm() -> void:
		pass

	func play_stage_bgm(_stage_id: int) -> bool:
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


var _failures: Array[String] = []
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var previous_env := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Flags.debug_set_vertical_slice_enabled(false)
	var owner := Owner.new()
	root.add_child(owner)
	current_scene = owner
	var registry := Registry.new()
	owner.set("current_stage", 1)
	owner.set("selected_character_type", "smasher")
	var score: Object = registry.get_instance("match_score_state")
	var ember: Object = registry.get_instance("ember_run_life_state")
	var scoreboard: Object = registry.get_instance("scoreboard_state")
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	_expect(score != null and ember != null and scoreboard != null and flow != null, "real registry provides score, ember, scoreboard and tower flow")

	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	var picker := Picker.new()

	# 1) 런이 없는 진입(연습·온라인 파리티): F5 는 7점제 그대로다.
	_press_f5(picker, owner, registry, enter, 2, "molewang")
	_expect(not bool(score.is_ember_mode()) and int(score.get_win_goal()) == CLASSIC_WIN_GOAL, "no run: F5 keeps the classic 7-point rule")
	_expect(EmberScoreDisplay.cached_projection(registry) == null, "no run: the ember HUD projection stays off")

	# 2) 런 중 자연 진입한 불씨 전투(플레이어 5·보스 3, 1:1 진행)에서 F5 로 보스를 바꾼다.
	var run: Object = flow.get_ember_run_state()
	_expect(bool(run.begin("f5-ember-smoke", {})), "tower run starts")
	run.apply_ember_delta(-2, "test_carried_loss")
	var carried: int = int(run.get_ember())
	_expect(carried > 0 and carried != CLASSIC_WIN_GOAL, "carried player ember is non-default (%d)" % carried)
	flow.set("_graph_node_by_id", {NODE_ID: {"id": NODE_ID, "kind": "combat", "segment_floor": 3, "boss_ember": NODE_BOSS_EMBER}})
	flow.set("_current_node_id", NODE_ID)
	_expect(bool(flow.configure_ember_battle(registry, owner)), "control: natural entry configures the ember battle")
	score.force_score(1, 1)
	_expect(bool(score.is_ember_mode()) and int(score.get_win_goal()) == NODE_BOSS_EMBER, "control: natural entry runs on the node's boss ember")

	_press_f5(picker, owner, registry, enter, 2, "arachne")
	_expect(owner.current_stage == 2 and owner.stage_boss_variant == "arachne", "F5 switches to Stage 2 Arachne")
	_expect(score.player_score == 0 and score.boss_score == 0, "match score resets for the new boss")
	_expect(bool(score.is_ember_mode()), "run active: F5 re-arms the ember rule instead of the classic 7-point rule")
	_expect(int(score.get_win_goal()) == NODE_BOSS_EMBER, "run active: F5 keeps the current node's boss ember goal (%d)" % NODE_BOSS_EMBER)
	_expect(int(score.get_loss_goal()) == carried, "run active: F5 keeps the carried player ember (%d) as the loss goal" % carried)
	_expect(bool(ember.rules_active) and int(ember.player_current) == carried and int(ember.boss_current) == NODE_BOSS_EMBER, "run active: ember run-life state is re-bound to the run after F5")
	_expect(EmberScoreDisplay.cached_projection(registry) != null, "run active: the ember scoreboard/top-bar projection (ember_mode stake) is on after F5")
	_expect(int(scoreboard.win_goal) == NODE_BOSS_EMBER and not bool(scoreboard.deuce_mode), "run active: scoreboard state synced to the ember rule after F5")

	# 3) 역방향: 피커가 예전에 하던 보존형 리셋만 부르면 불씨 모드가 꺼진다 — 위 단언이
	#    공허하지 않다(configure 없이 GREEN 이 아니다).
	var driver: Object = registry.get_instance("battle_scene_match_flow_driver")
	driver.reset_for_continue(owner, registry, Callable(), Callable())
	_expect(not bool(score.is_ember_mode()) and int(score.get_win_goal()) == CLASSIC_WIN_GOAL, "reverse: the preserving match reset alone drops back to the classic rule")
	_expect(EmberScoreDisplay.cached_projection(registry) == null, "reverse: without configure_ember_battle the ember projection is off")

	current_scene = null
	owner.free()
	if flow.has_method("_reset_runtime_state"):
		flow.call("_reset_runtime_state")
	registry.clear_all()
	Flags.debug_clear_vertical_slice_override()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_env)
	await process_frame
	if _failures.is_empty():
		print("stage_debug_picker_ember_rules: no_run_classic=1 run_ember_rearmed=1 reverse_reset_classic=1 checks=%d" % _checks)
		print("stage_debug_picker_ember_rules_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _press_f5(picker: Object, owner: Object, registry: Object, enter: InputEventKey, stage_id: int, variant: String) -> void:
	picker.toggle(owner)
	picker.selected_index = picker._find_stage_variant_index(stage_id, variant)
	_expect(picker.selected_index >= 0, "picker lists Stage %d %s" % [stage_id, variant])
	_expect(picker.handle_input(enter, owner, registry, Vector2(1280, 720)), "production picker accepts Stage %d %s" % [stage_id, variant])


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
