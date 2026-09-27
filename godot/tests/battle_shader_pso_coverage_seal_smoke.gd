extends SceneTree

const PREWARMER_SOURCE_PATH := "res://scripts/core/battle_pso_prewarmer.gd"
const BOOT_SOURCE_PATH := "res://scripts/core/battle_boot_resource_prewarm_controller.gd"
const MenuShaderPrewarmer := preload("res://scripts/core/menu_shader_prewarmer.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var source := FileAccess.get_file_as_string(PREWARMER_SOURCE_PATH)
	_verify_shader_inventory(source)
	_verify_required_first_battle_draw_families(source)
	_verify_stage_routing(source)
	await _verify_menu_shader_warmup()
	if _failures.is_empty():
		print("battle_shader_pso_coverage_seal_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_menu_shader_warmup() -> void:
	var boot_source := FileAccess.get_file_as_string("res://scripts/core/boot_flow_scene.gd")
	_expect(_function_body(boot_source, "func _process").contains("loading_finished = _prewarm_menu_shaders_step()"), "boot completion must wait for menu shader draws")
	var owner := MenuShaderPrewarmer.new()
	root.add_child(owner)
	if DisplayServer.get_name() == "headless":
		_expect(owner.is_complete() and bool(owner.get_status().headless_skip) and int(owner.get_status().draw_frames) == 0, "headless route must explicitly report skipped GPU validation")
		owner.free()
		print("MENU_SHADER_GPU_SKIPPED_HEADLESS")
		return
	_expect(not owner.is_complete(), "material construction alone must not complete GPU warmup")
	owner.warm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for _frame in range(3):
		await process_frame
	_expect(not owner.is_complete(), "disabled offscreen drawing must hold the loading gate")
	owner.warm_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	owner.title_layer.queue_redraw()
	owner.plate_quad.queue_redraw()
	var deadline := Time.get_ticks_msec() + 10000
	while not owner.is_complete() and Time.get_ticks_msec() < deadline:
		await process_frame
	_expect(owner.is_complete() and int(owner.get_status().draw_frames) == 2, "both real shader controls must submit two draws before completion")
	if owner.is_complete():
		var pixels := owner.warm_viewport.get_texture().get_image()
		var coverage := [0, 0]
		for y in range(32):
			for x in range(64):
				if pixels.get_pixel(x, y).a > 0.01:
					coverage[0 if x < 32 else 1] += 1
		_expect(coverage[0] > 0 and coverage[1] > 0, "both menu shader pipelines must produce visible pixels: %s" % [coverage])
		print("MENU_SHADER_GPU_RECEIPT %s coverage=%s" % [owner.get_status(), coverage])
	owner.queue_free()
	await process_frame


func _verify_shader_inventory(source: String) -> void:
	var discovered: Array[String] = []
	_collect_shader_paths("res://shaders", discovered)
	discovered.sort()
	var covered := _extract_dictionary_paths(source, "const SHADER_PSO_COVERAGE := {")
	covered.sort()
	_expect(
		discovered == covered,
		(
			"every res://shaders/**/*.gdshader file must declare its real prewarm owner"
			+ " (unowned=%s, stale=%s)" % [
				_missing_from(discovered, covered),
				_missing_from(covered, discovered),
			]
		)
	)


# res://shaders holds sub-directories (hud/, playfield/). DirAccess.get_files_at
# does not recurse, so before this walk every shader below the root sat outside
# the coverage contract: a new sub-directory shader could ship with no prewarm
# owner at all and this seal still read GREEN.
func _collect_shader_paths(dir_path: String, out: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(dir_path):
		if str(file_name).ends_with(".gdshader"):
			out.append("%s/%s" % [dir_path, str(file_name)])
	for sub_dir in DirAccess.get_directories_at(dir_path):
		_collect_shader_paths("%s/%s" % [dir_path, str(sub_dir)], out)


func _missing_from(left: Array[String], right: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for value in left:
		if not right.has(value):
			result.append(value)
	return result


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
		"_prewarm_boss_hit_flash_shader",
	]:
		_expect(
			_function_body(source, "func _prewarm_draw_step").contains(dispatch_name),
			"staged PSO draw must dispatch %s" % dispatch_name
		)
	# Anti-regression only: later batches may append staged draw families but
	# never drop one. Pinning the exact literal would make every batch that adds
	# a step collide on this single line (GRT-035).
	var declared_steps := _parse_int_constant(source, "const WARMUP_DRAW_STEPS := ")
	_expect(
		declared_steps >= 31,
		"PSO lifetime must retain all staged draw families (declared=%d)" % declared_steps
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


func _parse_int_constant(source: String, signature: String) -> int:
	var start := source.find(signature)
	if start < 0:
		return -1
	var value_start := start + signature.length()
	var finish := source.find("\n", value_start)
	if finish < 0:
		finish = source.length()
	return int(source.substr(value_start, finish - value_start).strip_edges())


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
