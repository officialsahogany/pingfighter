extends SceneTree

# 층 전환 로딩의 포웅귀 예열 분할 씰(2026-10-05). 유령불·곰발바닥 조각은 로딩 프레임마다 줄 단위로
# 나눠 굽되 통째 굽기와 바이트가 같고, 테디 효과 노드 파이프라인은 기반과 스킬 채널 4개를 호출마다
# 하나씩 짓는다. 생산 사다리(Stage3VariantBossRenderer.prewarm_assets_step)를 관통하고,
# L1_DISABLE_PREWARM_SLICING=1 역방향은 예전처럼 조각 하나를 한 호출에 굽는다.

const PounguiTextureCache := preload("res://scripts/stages/stage3/stage3_poungui_fx_texture_cache.gd")
const TeddySkillFxHost := preload("res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd")
const VariantBossRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const SLICED_ROLES: Array[String] = ["ghost_flame", "plush_paw"]
const NODE_PIPELINE_STAGES := 5

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.unset_environment(LoadingCursor.REVERSE_ENV)
	_verify_row_fill_matches_whole_bake()
	_verify_cache_ladder_slices_two_pieces()
	_verify_reverse_env_bakes_one_piece_per_step()
	_verify_node_pipeline_staged()
	_verify_production_ladder()
	TeddySkillFxHost.reset_static_for_test()
	await process_frame
	if not _failed:
		print("stage3_poungui_prewarm_slicing_smoke: ok")
	quit(1 if _failed else 0)


func _verify_row_fill_matches_whole_bake() -> void:
	var flame_whole: Image = PounguiTextureCache._build_ghost_flame_image()
	var flame_rows := Image.create(PounguiTextureCache.GHOST_FLAME_WIDTH, PounguiTextureCache.GHOST_FLAME_HEIGHT, false, Image.FORMAT_RGBA8)
	var y := 0
	while y < PounguiTextureCache.GHOST_FLAME_HEIGHT:
		var y_to := mini(PounguiTextureCache.GHOST_FLAME_HEIGHT, y + 7)
		PounguiTextureCache._fill_ghost_flame_rows(flame_rows, y, y_to)
		y = y_to
	_check(flame_whole.get_data() == flame_rows.get_data(), "ghost_flame row fills must match the whole bake byte for byte")
	var paw_whole: Image = PounguiTextureCache._build_plush_paw_image()
	var paw_rows := Image.create(PounguiTextureCache.PLUSH_PAW_SIZE, PounguiTextureCache.PLUSH_PAW_SIZE, false, Image.FORMAT_RGBA8)
	y = 0
	while y < PounguiTextureCache.PLUSH_PAW_SIZE:
		var y_to := mini(PounguiTextureCache.PLUSH_PAW_SIZE, y + 5)
		PounguiTextureCache._fill_plush_paw_rows(paw_rows, y, y_to)
		y = y_to
	_check(paw_whole.get_data() == paw_rows.get_data(), "plush_paw row fills must match the whole bake byte for byte")


func _ladder_steps_by_role() -> Dictionary:
	var steps := {}
	var previous := PounguiTextureCache.get_piece_count()
	var max_new := 0
	var calls := 0
	while calls < 4096:
		calls += 1
		if PounguiTextureCache.prewarm_step():
			break
		var role := PounguiTextureCache.get_prewarm_debug_label().get_slice(".", 0)
		steps[role] = int(steps.get(role, 0)) + 1
		var now := PounguiTextureCache.get_piece_count()
		max_new = maxi(max_new, now - previous)
		previous = now
	steps["__max_new"] = max_new
	return steps


func _verify_cache_ladder_slices_two_pieces() -> void:
	TeddySkillFxHost.reset_static_for_test()
	var steps := _ladder_steps_by_role()
	_check(PounguiTextureCache.is_prewarmed(), "sliced ladder must finish")
	_check(int(steps["__max_new"]) <= 1, "a ladder step must never finish more than one piece")
	for role in PounguiTextureCache.PIECE_ROLES:
		var count := int(steps.get(role, 0))
		if role in SLICED_ROLES:
			_check(count >= 3, "%s must span several loading frames (rows, then upload), got %d" % [role, count])
		else:
			_check(count == 1, "%s keeps its single-step bake, got %d" % [role, count])
	var expected := {
		"ghost_flame": PounguiTextureCache._build_ghost_flame_image(),
		"plush_paw": PounguiTextureCache._build_plush_paw_image(),
	}
	for role in SLICED_ROLES:
		var image: Image = expected[role]
		image.generate_mipmaps()
		var texture: Texture2D = PounguiTextureCache.get_texture(role)
		var baked: Image = texture.get_image() if texture != null else null
		_check(baked != null and baked.get_data() == image.get_data(), "%s sliced texture must equal the whole bake with mipmaps" % role)


func _verify_reverse_env_bakes_one_piece_per_step() -> void:
	OS.set_environment(LoadingCursor.REVERSE_ENV, "1")
	TeddySkillFxHost.reset_static_for_test()
	var steps := _ladder_steps_by_role()
	OS.unset_environment(LoadingCursor.REVERSE_ENV)
	for role in SLICED_ROLES:
		_check(int(steps.get(role, 0)) == 1, "reverse slicing env must bake %s in one step" % role)
	_check(PounguiTextureCache.is_prewarmed(), "reverse ladder must finish")


func _descendant_count(node: Node) -> int:
	var total := 0
	for child in node.get_children():
		total += 1 + _descendant_count(child)
	return total


func _verify_node_pipeline_staged() -> void:
	TeddySkillFxHost.reset_static_for_test()
	TeddySkillFxHost.prewarm_assets()
	var staged := TeddySkillFxHost.new()
	var false_steps := 0
	var ready_early := false
	while not staged.prewarm_node_pipeline_step():
		false_steps += 1
		ready_early = ready_early or staged.is_modular_route_ready()
		if false_steps > 32:
			break
	_check(false_steps == NODE_PIPELINE_STAGES - 1, "node pipeline must build one stage per call, got %d unfinished calls" % false_steps)
	_check(not ready_early, "the modular route must stay closed until the last stage")
	_check(staged.is_modular_route_ready() and int(staged.get_build_stage()) == NODE_PIPELINE_STAGES, "staged pipeline must finish ready")
	_check(not staged.visible, "a staged host must stay hidden after prewarm")
	var whole := TeddySkillFxHost.new()
	whole.prewarm_node_pipeline()
	_check(whole.is_modular_route_ready(), "the synchronous pipeline still builds in one call")
	var staged_count := _descendant_count(staged)
	_check(staged_count > 0 and staged_count == _descendant_count(whole), "staged and synchronous pipelines must build the same nodes")
	staged.free()
	whole.free()


func _verify_production_ladder() -> void:
	TeddySkillFxHost.reset_static_for_test()
	var renderer: Object = VariantBossRenderer.new()
	var labels: Array[String] = []
	var calls := 0
	while not bool(renderer.get("_teddy_skill_fx_prewarmed")) and calls < 4096:
		renderer.prewarm_assets_step()
		labels.append(str(renderer.get_prewarm_debug_label()))
		calls += 1
	var flame_rows := 0
	var flame_upload := 0
	var pipeline_stages: Array[String] = []
	for label in labels:
		if label.begins_with("teddy.texture_piece.ghost_flame.rows_"):
			flame_rows += 1
		elif label == "teddy.texture_piece.ghost_flame.upload":
			flame_upload += 1
		elif label.begins_with("teddy.node_pipeline."):
			pipeline_stages.append(label)
	_check(flame_rows >= 2 and flame_upload == 1, "production ladder must bake ghost_flame over row steps and one upload step")
	var expected_stages: Array[String] = []
	for stage in range(1, NODE_PIPELINE_STAGES + 1):
		expected_stages.append("teddy.node_pipeline.%d" % stage)
	_check(pipeline_stages == expected_stages, "production ladder must build the node pipeline one stage per call: %s" % [pipeline_stages])
	var host: Object = renderer.get("_teddy_skill_fx_host")
	_check(host != null and bool(host.is_modular_route_ready()), "production ladder must leave the teddy host ready")
	renderer = null


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
