extends SceneTree

# 득점의 손맛 실험 스위치 봉인 (설계 조사 제안서 B절, 2026-09-29).
#
# 계약:
#  1. 문법: env on/off/all/쉼표 목록, 파일(빈 파일 = 기본 묶음), env 가 파일보다 우선, 모르는 기능은 버린다.
#  2. 실제 플레이 기본값은 보스 다음 스킬 게이지와 수호령 다음 스킬 게이지 둘(사용자 2026-10-04 "게이지만 켜서",
#     수호령 게이지 "시작하자", 둘 다 연출만). 스크립트 스모크는 그 기본값과 플래그 파일을 무시하고 꺼진다(파일·기본값
#     하나로 스모크 기대값이 바뀌지 않게).
#  3. 꺼져 있으면 생산 배선이 바뀌지 않는다: 부트 7단계 모듈 목록·효과/매치 deps·기력 산식·기세 단계.
#  4. 켜면 같은 배선이 살아난다(반증: 꺼진 판정이 공허 GREEN 이 아님을 보인다).

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Runtime := preload("res://scripts/core/scoring_feel_runtime.gd")
const BootPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const EffectsCoreDeps := preload("res://scripts/core/battle_update_effects_core_deps_builder.gd")
const MatchStateDeps := preload("res://scripts/core/battle_update_match_state_deps_builder.gd")
const Router := preload("res://scripts/ball/paddle_bounce_event_router.gd")
const Catalog := preload("res://scripts/resources/gameplay_effect_audio_module_catalog.gd")

var _failures: Array[String] = []


class SentinelRegistry:
	extends RefCounted
	var sentinel := RefCounted.new()
	var requested: Array[String] = []

	func get_instance(key: String) -> Object:
		requested.append(key)
		return sentinel if key == "scoring_feel_runtime" else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class IntensityFake:
	extends RefCounted
	var tier := 3

	func get_rally_tier() -> int:
		return tier


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 반드시 맨 앞: 런타임 인스턴스를 만들기 전의 리소스 캐시를 본다.
	_lazy_telegraph_contract()
	_grammar_contract()
	_default_off_contract()
	_flag_file_ignored_in_scripted_runs_contract()
	_override_contract()
	_wiring_off_and_on_contract()
	_momentum_formula_contract()
	Experiment.reset_cache_for_test()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("scoring_feel_experiment_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# 공 경로(event router·post-hit handler)는 정적 함수 때문에 런타임 스크립트를 늘 preload 한다. 그 사슬이 B6 스크립트와
# 카드 레일 스펙(구운 표식 정적 텍스처)까지 끌어오면 실험을 꺼도 실리는 것이 바뀐다. 런타임 인스턴스가 생길 때만 싣는다.
func _lazy_telegraph_contract() -> void:
	var lazy_paths: Array[String] = [
		Runtime.BOSS_HIT_TELEGRAPH_STATE_PATH,
		Runtime.BOSS_HIT_TELEGRAPH_SOURCES_PATH,
		Runtime.BOSS_HIT_TELEGRAPH_PRESENTATION_PATH,
		Runtime.BOSS_NEXT_SKILL_SOURCE_PATH,
		Runtime.BOSS_NEXT_SKILL_PRESENTATION_PATH,
		"res://scripts/stages/common/boss_skill_card_hud_spec.gd",
	]
	for path in lazy_paths:
		_expect(not ResourceLoader.has_cached(path), "the ball path (router + runtime script) does not load %s while no runtime exists" % path.get_file())
	var runtime: Object = Runtime.new()
	_expect(runtime.get("telegraph_presentation") != null, "a runtime instance builds its telegraph")
	_expect(ResourceLoader.has_cached(Runtime.BOSS_HIT_TELEGRAPH_PRESENTATION_PATH), "positive control: a runtime instance does load the telegraph script")
	_expect(runtime.get("next_skill_presentation") != null and ResourceLoader.has_cached(Runtime.BOSS_NEXT_SKILL_PRESENTATION_PATH), "positive control: a runtime instance builds the next-skill gauge")


func _grammar_contract() -> void:
	var default_bundle := ["stagger", "score_beat", "sweet_spot", "momentum", "hit_telegraph", "boss_next_skill", "guardian_next_skill"]
	_expect(Experiment.resolve_features("", false).is_empty(), "no env and no flag file = off")
	for raw in ["on", "1", "TRUE", " yes "]:
		var on_features: Dictionary = Experiment.resolve_features(raw, false)
		_expect(_keys(on_features) == default_bundle, "env '%s' enables the default bundle (got %s)" % [raw, _keys(on_features)])
		_expect(not on_features.has("controlled_curve"), "env '%s' keeps the controlled curve off" % raw)
	var all_features: Dictionary = Experiment.resolve_features("all", false)
	_expect(all_features.size() == 8 and all_features.has("controlled_curve"), "env 'all' adds the controlled curve")
	_expect(_keys(Experiment.resolve_features("boss_next_skill", false)) == ["boss_next_skill"], "the next-skill gauge can be tried alone")
	_expect(Experiment.resolve_features("off", true, "").is_empty(), "env off beats an existing flag file")
	_expect(Experiment.resolve_features("0", true, "all").is_empty(), "env 0 beats flag file content")
	_expect(_keys(Experiment.resolve_features("", true, "")) == default_bundle, "an empty flag file enables the default bundle")
	_expect(_keys(Experiment.resolve_features("", true, " stagger , sweet_spot ")) == ["stagger", "sweet_spot"], "flag file comma list enables exactly those features")
	_expect(Experiment.resolve_features("", true, "off").is_empty(), "flag file 'off' keeps everything off")
	_expect(_keys(Experiment.resolve_features("stagger,bogus", false)) == ["stagger"], "unknown feature ids are dropped")
	_expect(_keys(Experiment.resolve_features("controlled_curve", true, "on")) == ["controlled_curve"], "a non-empty env list wins over the file")
	# 실제 플레이 기본값(사용자 2026-10-04 착지 결정 "게이지만 켜서", 수호령 게이지 "시작하자").
	_expect(Experiment.GAME_DEFAULT_FEATURES == ["boss_next_skill", "guardian_next_skill"], "the real-play default is the two presentation-only next-skill gauges (got %s)" % [Experiment.GAME_DEFAULT_FEATURES])
	_expect(_keys(Experiment.resolve_features("", false, "", true)) == ["boss_next_skill", "guardian_next_skill"], "real play with no env and no flag file: only the two next-skill gauges")
	_expect(_keys(Experiment.resolve_features("guardian_next_skill", false)) == ["guardian_next_skill"], "the guardian gauge can be tried alone")
	_expect(Experiment.resolve_features("", false, "", false).is_empty(), "a scripted run with no env and no flag file: everything off")
	_expect(Experiment.resolve_features("off", false, "", true).is_empty(), "env off turns the real-play default off too")
	_expect(_keys(Experiment.resolve_features("", true, "stagger", true)) == ["stagger"], "a flag file list replaces the real-play default")
	_expect(Experiment.resolve_features("", true, "off", true).is_empty(), "a flag file 'off' turns the real-play default off")


func _default_off_contract() -> void:
	Experiment.reset_cache_for_test()
	var env_value := OS.get_environment(Experiment.ENV_KEY).strip_edges()
	if env_value.is_empty():
		_expect(not Experiment.is_any_enabled(), "default (no env) is off")
		_expect(Experiment.get_source() == "default_off", "default source is default_off (got %s)" % Experiment.get_source())
		for feature in Experiment.ALL_FEATURES:
			_expect(not Experiment.is_enabled(feature), "default leaves %s off" % feature)
	else:
		_expect(Experiment.get_source() == "env", "an explicit env value is the source when set")
	_expect(Experiment.is_automated_test_run(), "a scripted smoke run is detected as automated")


func _flag_file_ignored_in_scripted_runs_contract() -> void:
	if not OS.get_environment(Experiment.ENV_KEY).strip_edges().is_empty():
		return
	var existed_before := FileAccess.file_exists(Experiment.FLAG_PATH)
	if existed_before:
		# 개발자가 실험을 켜 둔 트리: 파일을 건드리지 않고 무시 판정만 본다.
		Experiment.reset_cache_for_test()
		_expect(not Experiment.is_any_enabled(), "an existing flag file is ignored by scripted smokes")
		return
	var file := FileAccess.open(Experiment.FLAG_PATH, FileAccess.WRITE)
	if file == null:
		_expect(false, "could not create a temporary flag file for the ignore leg")
		return
	file.store_string("all")
	file.close()
	Experiment.reset_cache_for_test()
	var enabled_with_file := Experiment.is_any_enabled()
	# 곧바로 지운다(이 트리에서 실제 플레이가 실험을 켜지 않게).
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Experiment.FLAG_PATH))
	_expect(not FileAccess.file_exists(Experiment.FLAG_PATH), "the temporary flag file is removed")
	_expect(not enabled_with_file, "a flag file does not enable the experiment inside a scripted smoke")
	# 반증: 같은 내용을 순수 판정에 넣으면 켜진다(무시는 실행 종류 판정 때문이지 문법 때문이 아니다).
	_expect(Experiment.resolve_features("", true, "all").size() == Experiment.ALL_FEATURES.size(), "negative control: the same file text parses as all features")
	Experiment.reset_cache_for_test()


func _override_contract() -> void:
	Experiment.debug_set_features(["stagger", "nope"])
	_expect(Experiment.is_enabled("stagger"), "debug override enables stagger")
	_expect(not Experiment.is_enabled("sweet_spot"), "debug override leaves unlisted features off")
	_expect(not Experiment.is_enabled("nope"), "debug override drops unknown ids")
	_expect(Experiment.get_enabled_features() == ["stagger"], "enabled feature list is exact")
	_expect(Experiment.get_source() == "debug_override", "override source is reported")
	Experiment.debug_clear_override()
	_expect(Experiment.get_source() != "debug_override", "clearing the override resolves again")


func _wiring_off_and_on_contract() -> void:
	_expect(Catalog.MODULES.has("scoring_feel_runtime"), "runtime module is registered in the effect catalog")
	_expect(
		str((Catalog.MODULES.get("scoring_feel_runtime", {}) as Dictionary).get("path", "")) == "res://scripts/core/scoring_feel_runtime.gd",
		"catalog path points at the runtime"
	)
	Experiment.debug_set_features([])
	var off_keys: Array = BootPlan.get_selected_character_runtime_module_keys("smasher")
	_expect(not off_keys.has("scoring_feel_runtime"), "off: boot step 7 does not prewarm the experiment")
	var off_registry := SentinelRegistry.new()
	var off_effects: Dictionary = EffectsCoreDeps.new().build_deps(off_registry)
	var off_match: Dictionary = MatchStateDeps.new().build_deps(off_registry)
	_expect(off_effects.get("scoring_feel_runtime", "missing") == null, "off: effects deps carry a null runtime")
	_expect(off_match.get("scoring_feel_runtime", "missing") == null, "off: match-state deps carry a null runtime")
	_expect(not off_registry.requested.has("scoring_feel_runtime"), "off: the registry is never asked to build the runtime")
	_expect(not off_effects.has("ball_intensity"), "effects deps never gain ball_intensity (existing consumers would change)")

	Experiment.debug_set_features(["stagger"])
	var on_keys: Array = BootPlan.get_selected_character_runtime_module_keys("smasher")
	_expect(on_keys.has("scoring_feel_runtime"), "on: boot step 7 prewarms the experiment (GRT-063)")
	_expect(on_keys.find("scoring_feel_runtime") == on_keys.size() - 1, "on: the runtime is appended last (sibling module indices stay put, GRT-035)")
	var on_registry := SentinelRegistry.new()
	var on_effects: Dictionary = EffectsCoreDeps.new().build_deps(on_registry)
	var on_match: Dictionary = MatchStateDeps.new().build_deps(on_registry)
	_expect(on_effects.get("scoring_feel_runtime", null) == on_registry.sentinel, "on: effects deps carry the registry runtime")
	_expect(on_match.get("scoring_feel_runtime", null) == on_registry.sentinel, "on: match-state deps carry the registry runtime")
	Experiment.debug_clear_override()


func _momentum_formula_contract() -> void:
	var base: float = Router.compute_gauge_gain_per_hit(50.0, null, null, null, false)
	_expect(is_equal_approx(base, 50.0), "stats-panel call (no tier) keeps the base gain")
	var collector: Array = []
	var boosted: float = Router.compute_gauge_gain_per_hit(50.0, null, null, null, false, collector, 3)
	_expect(is_equal_approx(boosted, 65.0), "tier 3 momentum gives +30%% (got %.2f)" % boosted)
	_expect(collector.size() == 1 and str((collector[0] as Dictionary).get("source", "")) == "rally_momentum", "momentum records its own collector step")
	var horn: float = Router.compute_gauge_gain_per_hit(50.0, null, null, null, true, null, 5)
	_expect(is_zero_approx(horn), "horn strawberry transform still replaces the gain (momentum does not leak in)")

	var deps := {"ball_intensity": IntensityFake.new()}
	Experiment.debug_set_features([])
	_expect(Runtime.resolve_momentum_tier(deps) == 0, "off: momentum tier is 0 even mid-rally")
	Experiment.debug_set_features(["momentum"])
	_expect(Runtime.resolve_momentum_tier(deps) == 3, "on: momentum tier follows the live rally tier")
	Experiment.debug_set_features(["stagger"])
	_expect(Runtime.resolve_momentum_tier(deps) == 0, "momentum is its own switch (stagger alone does not boost energy)")
	Experiment.debug_clear_override()


func _keys(features: Dictionary) -> Array:
	var ordered: Array = []
	for feature in Experiment.ALL_FEATURES:
		if features.has(feature):
			ordered.append(feature)
	return ordered


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("scoring_feel_experiment_smoke: " + label)
