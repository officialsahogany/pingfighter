extends SceneTree

# 2층 원숭이 모듈 스크립트 대기 씰(2026-10-05). Stage2PillarSceneDrawer 의 예열 사다리는 원숭이
# HUD 렌더러·전투 모듈을 가져오기 전에 레지스트리의 스레드 스크립트 읽기를 요청하고, 준비될 때까지
# get_instance 를 부르지 않는다(로딩 프레임 동기 읽기·컴파일 금지, 10/05 실플레이 446ms·1035ms).
# 준비 확인 API 가 없는 공급자는 예전처럼 바로 가져온다. 생산 레지스트리가 같은 이름의 API 를
# 그대로 갖는지도 확인한다(이름이 바뀌면 대기가 조용히 꺼진다).

const Drawer := preload("res://scripts/stages/stage2/stage2_pillar_scene_drawer.gd")
const REGISTRY_PATH := "res://scripts/resources/gameplay_module_registry.gd"
const MONKEY_KEYS: Array[String] = ["tower_monkey_skill_hud_renderer", "tower_monkey_combat_state"]
const UNREADY_POLLS := 3


class PrewarmedModule:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func get_prewarm_debug_label() -> String:
		return "fixture"


class GatedRegistry:
	extends RefCounted

	var ready_after := {}
	var polls := {}
	var requests := {}
	var gets: Array[String] = []
	var early_gets: Array[String] = []
	var modules := {}

	func request_threaded_script(key: String, _use_sub_threads: bool = true) -> bool:
		requests[key] = int(requests.get(key, 0)) + 1
		return false

	func is_threaded_script_ready(key: String) -> bool:
		polls[key] = int(polls.get(key, 0)) + 1
		return int(polls[key]) > int(ready_after.get(key, 0))

	func get_instance(key: String) -> Object:
		gets.append(key)
		if int(polls.get(key, 0)) <= int(ready_after.get(key, 0)):
			early_gets.append(key)
		if not modules.has(key):
			modules[key] = PrewarmedModule.new()
		return modules[key]


class LegacyProvider:
	extends RefCounted

	var gets: Array[String] = []

	func get_instance(key: String) -> Object:
		gets.append(key)
		return PrewarmedModule.new()


var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_gated_registry_waits()
	_verify_legacy_provider_fetches_directly()
	_verify_production_registry_api()
	await process_frame
	if not _failed:
		print("stage2_monkey_module_script_gate_smoke: ok")
	quit(1 if _failed else 0)


func _new_drawer() -> Object:
	var drawer: Object = Drawer.new()
	# The shared Stage 1 HUD step has its own seals; this seal isolates the monkey steps.
	drawer.hud_scene_drawer = null
	return drawer


func _verify_gated_registry_waits() -> void:
	var registry := GatedRegistry.new()
	for key in MONKEY_KEYS:
		registry.ready_after[key] = UNREADY_POLLS
	var drawer := _new_drawer()
	var getter := Callable(registry, "get_instance")
	var calls := 0
	var waits := 0
	while not bool(drawer.prewarm_assets_step(getter, "smasher")) and calls < 64:
		calls += 1
		if str(drawer.get_prewarm_debug_label()).ends_with(".script_wait"):
			waits += 1
	_check(calls < 64, "drawer prewarm must finish once the monkey scripts are ready")
	_check(registry.early_gets.is_empty(), "no monkey module may be fetched before its script is ready: %s" % [registry.early_gets])
	for key in MONKEY_KEYS:
		_check(int(registry.requests.get(key, 0)) >= 1, "%s script must be requested on the threaded reader" % key)
		_check(registry.gets.count(key) >= 1, "%s must be fetched once its script is ready" % key)
	_check(waits == UNREADY_POLLS * MONKEY_KEYS.size(), "each unready poll must yield its own loading frame, got %d waits" % waits)


func _verify_legacy_provider_fetches_directly() -> void:
	var provider := LegacyProvider.new()
	var drawer := _new_drawer()
	var getter := Callable(provider, "get_instance")
	var calls := 0
	while not bool(drawer.prewarm_assets_step(getter, "smasher")) and calls < 16:
		calls += 1
	_check(calls == 3, "a provider without the readiness API keeps the one-step-per-module ladder, got %d" % calls)
	_check(provider.gets == MONKEY_KEYS, "the legacy provider fetches both monkey modules directly: %s" % [provider.gets])


func _verify_production_registry_api() -> void:
	var script: Script = load(REGISTRY_PATH)
	var names := {}
	if script != null:
		for method in script.get_script_method_list():
			names[str(method.get("name", ""))] = true
	for name in ["request_threaded_script", "is_threaded_script_ready", "get_instance"]:
		_check(names.has(name), "GameplayModuleRegistry must keep %s() for the drawer's script gate" % name)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
