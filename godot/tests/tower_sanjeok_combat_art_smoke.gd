extends SceneTree

# 탑 산적 전투 그림 계약(2026-10-06 찡그린 투박이 치비 고프레임, docs/sprites/tower_sanjeok.md):
# 단계 진입 프리웜 → 실제 액터 컨텍스트 → 실제 1층 보스 렌더러가 산적 고프레임 렌더러로 넘기는 길.

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const Highframe := preload("res://scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const SanjeokMapArt := preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const Renderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var resources := Resources.new()
	resources.call("_load_stage_boss_textures", 1, true, "podo")
	var textures: Dictionary = resources.get("_resource_cache")
	var builder := ActorContext.new()
	var renderer := Renderer.new()
	var source := {"current_stage": 1, "stage1_boss_variant": "podo", "event_encounter_id": "sanjeok", "textures": textures}
	if OS.get_environment("SANJEOK_ART_REVERSE") == "1":
		source["event_encounter_id"] = ""
	var actor: Dictionary = builder.build(source, {})
	_expect(actor.get("boss_sprite_identity", "") == "sanjeok", "production actor context must select encounter art")
	for alias: String in Art.ALIASES:
		_expect(actor.get(alias) is Texture2D and actor.get(alias) == textures.get(Art.ALIASES[alias]), "production alias: %s" % alias)
	for key: String in Art.CHARGE_TEXTURES:
		_expect(textures.get(key) is Texture2D and actor.get(key) == textures.get(key), "charge bitmap prewarm and actor projection: " + key)
	_expect(Art.POSE_KEYS.size() == 16 and Art.PATHS.size() == Art.POSE_KEYS.size() and Highframe.MOTION_GRIDS.size() == Art.POSE_KEYS.size(), "sixteen poses, each with a path and a declared grid")
	for state: String in Art.POSE_KEYS:
		var texture: Texture2D = textures.get("sanjeok_%s_sheet" % state)
		var grid: Vector3i = Highframe.MOTION_GRIDS.get(state, Vector3i.ZERO)
		_expect(texture != null and texture.get_size() == Vector2(grid.x, grid.y) * Highframe.SOURCE_CELL_SIZE, "asset dimensions follow the declared grid: %s" % state)
		_expect(texture != null and not (texture is ImageTexture), "stage entry reads the imported BPTC sheet, not a decoded PNG: %s" % state)
		_expect(str(Art.PATHS[state]).ends_with("_%dx%d.png" % [grid.x, grid.y]), "file name carries the declared grid: %s" % state)
		_expect(FileAccess.file_exists(Art.PATHS[state] + ".import"), "export import sibling: %s" % state)
		_expect(ProjectResourceLoader.get_cached_texture(str(Art.PATHS[state])) == texture, "the renderer finds the stage-entry texture by path: %s" % state)
		_expect(bool(Art.texture_spec(state).get("prefer_imported", false)), "spec reads the imported sheet: %s" % state)
	# Only the walk slots carry a high-frame sheet; the other shared slots keep Pododaejang's.
	for key in ["boss_idle_sheet", "boss_attack_sheet", "boss_hit_sprite_sheet", "boss_dash_sheet", "boss_stun_sheet"]:
		var shared: Variant = actor.get(key)
		for state: String in Art.POSE_KEYS:
			_expect(shared != textures.get("sanjeok_%s_sheet" % state), "%s must not carry a high-frame sheet (%s)" % [key, state])
	var flags := {"walk": "boss_is_walking", "hit": "boss_hit_active", "dash_right": "boss_dash_active", "stun": "active_item_boss_stun_active", "victory": "boss_victory_active", "defeat": "boss_defeat_active"}
	for pose: String in ["idle", "walk", "hit", "dash_right", "stun", "victory", "defeat"]:
		var probe: Dictionary = actor.duplicate()
		for flag: String in flags.values():
			probe[flag] = false
		if flags.has(pose): probe[flags[pose]] = true
		var selected: Dictionary = renderer.call("_select_sheet", probe)
		_expect(str(selected.get("key", "")) == pose and selected.get("texture") == textures.get("sanjeok_%s_sheet" % pose), "production renderer pose: %s (%s)" % [pose, str(selected.get("key", ""))])
		_expect(str(selected.get("anchor", "")) == "sanjeok" and selected.has("source_rect"), "the high-frame renderer places the cell: %s" % pose)
	for id in ["", "unknown"]:
		source["event_encounter_id"] = id
		var normal: Dictionary = builder.build(source, {})
		_expect(normal.get("boss_sprite_sheet") == textures.get("boss_sprite_sheet"), "ordinary/unknown encounter preserves Pododaejang")
		_expect(normal.get("boss_sprite_identity", "") == "", "ordinary encounter has no skin")
		var podo: Dictionary = renderer.call("_select_sheet", normal)
		_expect(str(podo.get("anchor", "pododaejang")) == "pododaejang" and podo.get("texture") != textures.get("sanjeok_idle_sheet"), "ordinary encounter draws Pododaejang from his own high-frame renderer")
	source["event_encounter_id"] = "sanjeok"
	source["boss_paddle_shrink_scale"] = 0.5
	_expect(builder.build(source, {}).get("boss_sprite_draw_size") == Art.DRAW_SIZE * 0.5, "visual shrink remains composed")
	var result_specs: Array = resources.call("_get_result_texture_specs", "viper", 1, {"stage1_boss_variant": "podo"})
	for state in ["victory", "defeat"]:
		var found := false
		for spec: Dictionary in result_specs:
			if spec.get("path") == Art.PATHS[state] and bool(spec.get("prefer_imported", false)): found = true
		_expect(found, "result prewarm: %s" % state)
	# 결과 시트를 빼는 진입(전환 프리웜 등)에서도 결과 반응까지 16장이 모두 들어온다(전투 중에 그린다).
	var without_results := Resources.new()
	without_results.call("_load_stage_boss_textures", 1, false, "podo")
	var lean: Dictionary = without_results.get("_resource_cache")
	for state: String in Art.POSE_KEYS:
		_expect(lean.get("sanjeok_%s_sheet" % state) is Texture2D, "stage entry without result sheets still loads: %s" % state)
	_verify_encounter_gate()
	_verify_fresh_run_and_transition_markers()
	resources.call("_clear_boss_textures")
	for key: String in Art.CHARGE_TEXTURES:
		_expect(not textures.has(key), "stage exit clears charge bitmap alias: " + key)
	for state: String in Art.POSE_KEYS:
		_expect(not textures.has("sanjeok_%s_sheet" % state), "stage exit clears the sheet key: " + state)
	if failures.is_empty():
		print("tower_sanjeok_combat_art_smoke: ok states=16 aliases=3 regular_reverse=2 shrink=1 result_prewarm=2 encounter_gate=4 fresh_run=3 transition=3")
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)


class FakeFlow:
	extends RefCounted
	var encounter: Dictionary = {}
	func get_event_combat_presentation_encounter() -> Dictionary:
		return encounter


class FakeOwner:
	extends RefCounted
	var current_stage := 1
	var selected_character_type := "smasher"
	var stage1_boss_variant := "podo"


# 캐릭터 선택이 건 새 판 시작 요청(이어하기·시작 카드가 소비한다)을 보여 주는 선택 상태.
class FakeSelection:
	extends RefCounted
	var start_card_pending := false
	func peek_tower_start_card_entry_request() -> bool:
		return start_card_pending


class FakeRunOwner:
	extends FakeOwner
	var selection := FakeSelection.new()
	func get_node_or_null(path: Variant) -> Object:
		return selection if str(path) == "/root/GameSelectionState" else null


# 전환이 넘긴 텍스처 문맥만 받아 두는 battle_resources 대역(실제 읽기는 아래 진짜 Resources 로 잰다).
class ContextRecorder:
	extends RefCounted
	var contexts: Array[Dictionary] = []
	func prewarm_transition_textures_step(context: Dictionary) -> bool:
		contexts.append(context.duplicate())
		return true
	func get_resource_cache() -> Dictionary:
		return {}


class FakeRegistry:
	extends RefCounted
	var resources: Object = null
	func get_instance(key: String) -> Object:
		return resources if key == "battle_resources" else null


class FakeShell:
	extends RefCounted
	var flow: Object = null
	func _get_cached_module(key: String) -> Variant:
		return flow if key == "tower_ascent_flow_owner" else null
	func get_module(key: String) -> Variant:
		return _get_cached_module(key)


# 사용자 2026-10-06 "산적 조우 때만 읽게 분리": 진입 소유자가 지금 조우를 알면 보통 포도대장 전투는 산적 시트를 읽지 않고,
# 조우를 모르는 문맥은 예전처럼 읽는다(산적 전투가 그림을 잃지 않는다).
func _verify_encounter_gate() -> void:
	var sanjeok_paths: Array = []
	for state: String in Art.POSE_KEYS:
		sanjeok_paths.append(str(Art.PATHS[state]))
	var cases := [
		["no marker", {}, true],
		["ordinary podo", {"event_encounter_known": true, "event_encounter_id": ""}, false],
		["other encounter", {"event_encounter_known": true, "event_encounter_id": "monkey"}, false],
		["sanjeok encounter", {"event_encounter_known": true, "event_encounter_id": "sanjeok"}, true],
	]
	for case: Array in cases:
		var gate := Resources.new()
		var context := {"current_stage": 1, "stage1_boss_variant": "podo", "selected_character_type": "smasher", "include_result_sheets": false}
		context.merge(case[1], true)
		var job_paths := {}
		for job: Dictionary in gate.get_transition_texture_prewarm_jobs(context):
			job_paths[str(job.get("path", ""))] = true
		var found := 0
		for path in sanjeok_paths:
			if job_paths.has(path): found += 1
		_expect(found == (sanjeok_paths.size() if bool(case[2]) else 0), "entry specs for %s should %s the Sanjeok sheets (%d)" % [case[0], "carry" if case[2] else "skip", found])
		_expect(job_paths.has(str(Resources.PODODAEJANG_BOSS_IDLE_PATH)), "Pododaejang's own sheets still load for %s" % case[0])
		_expect(job_paths.has(str(SanjeokMapArt.PATHS["sanjeok_map_outer_texture"])) == bool(case[2]), "entry specs for %s should %s the stockade backdrop" % [case[0], "carry" if case[2] else "skip"])
	# 표지가 없는 결과 문맥은 마지막 진입 표지를 쓰고, 단계 종료가 그 표지를 지운다.
	var marked := Resources.new()
	marked.get_transition_texture_prewarm_jobs({"current_stage": 1, "stage1_boss_variant": "podo", "event_encounter_known": true, "event_encounter_id": ""})
	_expect(not _result_has_sanjeok(marked), "result prewarm after an ordinary Pododaejang entry should skip the Sanjeok reactions")
	marked.call("_clear_boss_textures")
	_expect(_result_has_sanjeok(marked), "after stage exit an unmarked result prewarm should load the Sanjeok reactions again")
	marked.get_transition_texture_prewarm_jobs({"current_stage": 1, "stage1_boss_variant": "podo", "event_encounter_known": true, "event_encounter_id": "sanjeok"})
	_expect(_result_has_sanjeok(marked), "result prewarm in the Sanjeok fight should load its reactions")
	# 실제 진입 소유자(부트 프리웜 컨트롤러)가 셸 캐시의 탑 흐름에서 조우를 읽는다(만들지 않는다).
	var controller: Object = load("res://scripts/core/battle_boot_resource_prewarm_controller.gd").new()
	var owner := FakeOwner.new()
	var shell := FakeShell.new()
	var flow := FakeFlow.new()
	shell.flow = flow
	flow.encounter = {"encounter_id": "sanjeok"}
	var built: Dictionary = controller.call("_build_boot_transition_texture_context", owner, Callable(shell, "get_module"))
	_expect(bool(built.get("event_encounter_known", false)) and str(built.get("event_encounter_id", "")) == "sanjeok", "the boot context should name the active Sanjeok encounter")
	flow.encounter = {}
	built = controller.call("_build_resource_context", owner, Callable(shell, "get_module"))
	_expect(bool(built.get("event_encounter_known", false)) and str(built.get("event_encounter_id", "x")) == "", "the boot context should mark an ordinary battle as having no encounter")
	shell.flow = null
	built = controller.call("_build_resource_context", owner, Callable(shell, "get_module"))
	_expect(not built.has("event_encounter_known"), "an uncached flow should leave the encounter unknown")
	built = controller.call("_build_resource_context", owner)
	_expect(not built.has("event_encounter_known"), "a context without a module source should leave the encounter unknown")
	# 실제 진입 단계(코어·플레이어·보스 프리웜, 전환 텍스처, 캐시 마무리)가 모듈 출처를 넘겨야 조우를 안다.
	var boot_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	_expect(boot_source.count("_build_resource_context(owner, module_getter)") == 4 and boot_source.count("_build_boot_transition_texture_context(owner, module_getter)") == 2, "every boot resource step should pass its module source to the context builder")
	_expect(not boot_source.contains("_build_resource_context(owner))") and not boot_source.contains("_build_boot_transition_texture_context(owner))"), "no boot resource step should build its context without the module source")


# 새 판 첫 전투(1층 관문 보스)는 탑 흐름이 아직 없어도 산적 조우가 아니다(2026-10-07 진입 예산: 포도대장
# 첫판마다 산적 그림 약 50MiB). 탑 전환은 다음 전투의 조우를 표지로 넘겨, 앞 전투 표지를 이어 쓰지 않는다.
func _verify_fresh_run_and_transition_markers() -> void:
	var controller: Object = load("res://scripts/core/battle_boot_resource_prewarm_controller.gd").new()
	var shell := FakeShell.new()
	var owner := FakeRunOwner.new()
	owner.selection.start_card_pending = true
	var built: Dictionary = controller.call("_build_resource_context", owner, Callable(shell, "get_module"))
	_expect(bool(built.get("event_encounter_known", false)) and str(built.get("event_encounter_id", "x")) == "", "a fresh run's first battle should be marked as no encounter before the flow exists")
	owner.selection.start_card_pending = false
	built = controller.call("_build_resource_context", owner, Callable(shell, "get_module"))
	_expect(not built.has("event_encounter_known"), "without a pending start card (resume, debug entry) the encounter stays unknown")
	owner.selection.start_card_pending = true
	var flow := FakeFlow.new()
	flow.encounter = {"encounter_id": "sanjeok"}
	shell.flow = flow
	built = controller.call("_build_resource_context", owner, Callable(shell, "get_module"))
	_expect(str(built.get("event_encounter_id", "")) == "sanjeok", "a cached flow still names the encounter first")
	# 실제 전환 단계(_reload_battle_textures)가 battle_resources 에 넘기는 문맥.
	var driver: Object = load("res://scripts/core/battle_scene_match_event_driver.gd").new()
	var recorder := ContextRecorder.new()
	var registry := FakeRegistry.new()
	registry.resources = recorder
	var transitions := [
		["sanjeok event", {"stage": 1, "variant": "podo", "encounter_id": "sanjeok"}, true, "sanjeok"],
		["ordinary node", {"stage": 1, "variant": "podo", "boss_slot_id": "floor_02_podo"}, true, ""],
		["demo transition", {}, false, ""],
	]
	for case: Array in transitions:
		driver.set("_tower_transition_encounter", case[1])
		recorder.contexts.clear()
		driver.call("_reload_battle_textures", FakeOwner.new(), registry, 1)
		var sent: Dictionary = recorder.contexts[0] if not recorder.contexts.is_empty() else {}
		_expect(sent.has("event_encounter_known") == bool(case[2]) and str(sent.get("event_encounter_id", "")) == str(case[3]), "transition context for %s: %s" % [case[0], sent])
	# 진짜 Resources: 보통 포도대장 진입 표지 뒤 산적 전환 문맥이 산적 시트를 다시 싣는다(표지 없는 옛 문맥은 못 싣는다).
	driver.set("_tower_transition_encounter", transitions[0][1])
	recorder.contexts.clear()
	driver.call("_reload_battle_textures", FakeOwner.new(), registry, 1)
	var sanjeok_context: Dictionary = recorder.contexts[0]
	var stale := Resources.new()
	stale.get_transition_texture_prewarm_jobs({"current_stage": 1, "stage1_boss_variant": "podo", "selected_character_type": "smasher", "event_encounter_known": true, "event_encounter_id": ""})
	var unmarked := sanjeok_context.duplicate()
	unmarked.erase("event_encounter_known")
	unmarked.erase("event_encounter_id")
	_expect(_job_has(stale, unmarked, str(Art.PATHS["idle"])) == false, "control: an unmarked context after an ordinary entry reuses its marker and skips the Sanjeok sheets")
	_expect(_job_has(stale, sanjeok_context, str(Art.PATHS["idle"])), "the Sanjeok transition context should load the Sanjeok sheets after an ordinary entry")
	_expect(_job_has(stale, sanjeok_context, str(SanjeokMapArt.PATHS["sanjeok_map_outer_texture"])), "the Sanjeok transition context should load the stockade backdrop")


func _job_has(resources: Object, context: Dictionary, path: String) -> bool:
	for job: Dictionary in resources.get_transition_texture_prewarm_jobs(context):
		if str(job.get("path", "")) == path:
			return true
	return false


func _result_has_sanjeok(resources: Object) -> bool:
	for spec: Dictionary in resources.call("_get_result_texture_specs", "viper", 1, {"stage1_boss_variant": "podo"}):
		if str(spec.get("path", "")) == str(Art.PATHS["victory"]):
			return true
	return false


func _expect(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
