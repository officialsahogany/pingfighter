extends SceneTree

const PREWARMER_SOURCE_PATH := "res://scripts/core/battle_pso_prewarmer.gd"
const BOOT_SOURCE_PATH := "res://scripts/core/battle_boot_resource_prewarm_controller.gd"

var _failures: Array[String] = []


func _init() -> void:
	var source := FileAccess.get_file_as_string(PREWARMER_SOURCE_PATH)
	_verify_shader_inventory(source)
	_verify_required_first_battle_draw_families(source)
	_verify_stage_routing(source)
	if _failures.is_empty():
		print("battle_shader_pso_coverage_seal_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_shader_inventory(source: String) -> void:
	var discovered: Array[String] = []
	for file_name in DirAccess.get_files_at("res://shaders"):
		if str(file_name).ends_with(".gdshader"):
			discovered.append("res://shaders/%s" % str(file_name))
	discovered.sort()
	var covered := _extract_dictionary_paths(source, "const SHADER_PSO_COVERAGE := {")
	covered.sort()
	_expect(
		discovered == covered,
		"every res://shaders/*.gdshader file must declare its real prewarm owner"
	)


func _verify_required_first_battle_draw_families(source: String) -> void:
	for required_path in [
		"res://shaders/runtime_perk_hud_activation_aura.gdshader",
		"res://shaders/stage3_poungui_spirit_glow.gdshader",
		"res://shaders/stage3_teddy_skill_fx.gdshader",
		"res://shaders/viper_wall_leap_body_heat.gdshader",
	]:
		_expect(
			source.contains('"%s":' % required_path),
			"first-battle shader coverage must include %s" % required_path
		)
	_expect(
		source.contains('"stage2_arachne_web_primitives":'),
		"procedural PSO coverage must include Arachne spiderweb primitives"
	)
	for dispatch_name in [
		"_prewarm_viper_wall_leap_body_heat_shader",
		"_prewarm_stage3_teddy_shader_states",
		"_prewarm_stage2_arachne_web_primitives",
		"_prewarm_stage3_alice_mirror_field_shader",
		"_prewarm_tower_reward_upgrade_success_flame_shader",
		"_prewarm_tower_guardian_spring_ritual_shader_states",
	]:
		_expect(
			_function_body(source, "func _prewarm_draw_step").contains(dispatch_name),
			"staged PSO draw must dispatch %s" % dispatch_name
		)
	_expect(
		source.contains("const WARMUP_DRAW_STEPS := 31"),
		"PSO lifetime must retain all 31 staged draw families"
	)


func _verify_stage_routing(source: String) -> void:
	_expect(
		_function_body(source, "func _prewarm_stage3_teddy_shader_states").contains("stage_id != 3"),
		"Poungui/Teddy shader warmup must remain stage-3-only"
	)
	_expect(
		_function_body(source, "func _prewarm_stage2_arachne_web_primitives").contains("stage_id != 2"),
		"Arachne primitive warmup must remain stage-2-only"
	)
	var boot_source := FileAccess.get_file_as_string(BOOT_SOURCE_PATH)
	_expect(
		_function_body(boot_source, "func _attach_battle_pso_prewarmer").contains(
			"prewarmer.stage_id = stage_id"
		),
		"boot owner must pass the current stage into the PSO prewarmer before attach"
	)


func _extract_dictionary_paths(source: String, signature: String) -> Array[String]:
	var paths: Array[String] = []
	var start := source.find(signature)
	if start < 0:
		return paths
	var finish := source.find("\n}", start)
	if finish < 0:
		return paths
	for raw_line in source.substr(start, finish - start).split("\n"):
		var line := str(raw_line).strip_edges()
		if not line.begins_with('"res://'):
			continue
		var closing_quote := line.find('":')
		if closing_quote > 1:
			paths.append(line.substr(1, closing_quote - 1))
	return paths


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_function := source.find("\nfunc ", start + signature.length())
	if next_function < 0:
		return source.substr(start)
	return source.substr(start, next_function - start)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
