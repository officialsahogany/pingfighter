extends SceneTree

# 연묘 비전·봉혼궤 실전투 Vulkan QA (사용자 재설계 2026-09-27).
# 실제 main.tscn 부트(세이브 격리, 3스테이지) → 보스 앞 실제 착지 위치에 열린 상자와
# 3.5초째 연기를 주입 → 프로덕션 전투 드로어(셸 NEAREST 필터·플레이필드 변환·실배경)로
# 캡처한다. 연기 전/후 캡처 차분으로 "판정 원 바로 안쪽은 보이고 바로 바깥은 그대로"와
# 벽 쪽 연기가 플레이필드 밖으로 새지 않는지를 판정한다.

const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const YeonmyoVisionChosikState := preload("res://scripts/characters/yeonmyo_vision_chosik_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const STATE_KEY := "yeonmyo_vision_chosik_state"
const EDGE_SAMPLE_OFFSET := 4.0
const EDGE_SAMPLE_DIRECTIONS := 48
const VISIBLE_DELTA := 0.02
const INSIDE_VISIBLE_MIN_RATIO := 0.90
const OUTSIDE_CHANGED_MAX_RATIO := 0.05
# Some builds draw the scoreboard over the playfield's top band. HUD correctly
# covers effects there, so those samples say nothing about the smoke edge. The
# boss touches the cloud at its hitbox bottom (y~65-71), below this band.
const TOP_HUD_BAND := 44.0

var failures: Array[String] = []
var output_directory := "res://.tmp/yeonmyo_bonghongwe_battle_qa"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var before := Isolation.canonical_hashes()
	_expect(DisplayServer.get_name() != "headless", "full-path capture requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "full-path capture requires Vulkan")
	var run_id := "battle_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	output_directory = output_directory.path_join(run_id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	TowerFixture.begin_legacy_campaign()
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "스매셔"})
	selection.set_stage(3)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var owner: Node = packed.instantiate()
	var paths := Isolation.install(owner, run_id)
	if paths.is_empty():
		owner.free()
		push_error("save isolation failed before scene entry")
		quit(1)
		return
	root.add_child(owner)
	current_scene = owner
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "main.tscn must finish actual battle startup")
	owner.set_process(false)
	owner.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	var registry: Object = owner.get("gameplay_modules")
	var field_width: float = PlayfieldWidthPolicy.get_width(owner)
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(VIEW_SIZE), field_width, 750.0)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	print("bonghongwe battle viewport=%s field_width=%s offset=%s scale=%s" % [VIEW_SIZE, field_width, game_offset, render_scale])
	owner.set("ball_active", false)
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var state: Object = registry.get_instance(STATE_KEY)
	_expect(state != null, "the battle registry must own the Yeonmyo Vision state")
	if state == null:
		await _finish(owner, before)
		return
	if state.has_method("prewarm_assets_step"):
		var prewarm_deadline := Time.get_ticks_msec() + 20000
		while not bool(state.prewarm_assets_step()) and Time.get_ticks_msec() < prewarm_deadline:
			await process_frame
	var baseline: Image = await _capture(owner, "00_before_smoke")

	var boss_pos: Vector2 = owner.get("boss_pos")
	var boss_width := float(owner.get("boss_paddle_width"))
	var boss_height_value: Variant = owner.get("boss_hitbox_height")
	var boss_height := float(boss_height_value) if boss_height_value != null else 40.0
	var boss_rect := Rect2(boss_pos, Vector2(boss_width, boss_height))
	# Production landing: the targeted boss center plus the 70px forward offset.
	var chest_pos := boss_rect.get_center() + Vector2(0.0, YeonmyoVisionChosikState.THROW_TARGET_FORWARD_OFFSET)
	_inject_open_smoke(state, chest_pos, 3.5, field_width)
	var smoke_image: Image = await _capture(owner, "01_smoke_3_5s")
	_verify_edge_pixels(state, baseline, smoke_image, game_offset, render_scale, field_width, boss_rect, chest_pos)

	_inject_open_smoke(state, chest_pos, 0.5, field_width)
	await _capture(owner, "02_smoke_0_5s")

	# Wall-side cloud: must stop at the playfield edge.
	var wall_chest := Vector2(40.0, chest_pos.y)
	_inject_open_smoke(state, wall_chest, 6.0, field_width)
	var wall_image: Image = await _capture(owner, "03_wall_smoke_6s")
	_verify_wall_clip(state, baseline, wall_image, game_offset, render_scale)

	state.reset_round({})
	await _finish(owner, before)


func _inject_open_smoke(state: Object, chest_pos: Vector2, smoke_elapsed: float, field_width: float) -> void:
	state.phase = "open"
	state.chest_opened = true
	state.chest_pos = chest_pos
	state.landing_elapsed = YeonmyoVisionChosikState.LANDING_SETTLE_SEC
	state.smoke_elapsed = smoke_elapsed
	state.visual_time = smoke_elapsed
	state.field_size = Vector2(field_width, 750.0)


func _verify_edge_pixels(
	state: Object,
	baseline: Image,
	smoke_image: Image,
	game_offset: Vector2,
	render_scale: float,
	field_width: float,
	boss_rect: Rect2,
	chest_pos: Vector2
) -> void:
	if baseline == null or smoke_image == null:
		_expect(false, "edge pixel check needs both captures")
		return
	var center: Vector2 = state.get_smoke_center()
	var radius: float = state.get_smoke_radius()
	var field := Rect2(Vector2.ZERO, Vector2(field_width, 750.0))
	var excluded_boss := boss_rect.grow(12.0)
	var excluded_chest := Rect2(chest_pos - Vector2(34.0, 40.0), Vector2(68.0, 64.0))
	var valid := 0
	var inside_visible := 0
	var outside_changed := 0
	var under_top_hud := 0
	for index in range(EDGE_SAMPLE_DIRECTIONS):
		var direction := Vector2.from_angle(TAU * float(index) / float(EDGE_SAMPLE_DIRECTIONS))
		var inside := center + direction * (radius - EDGE_SAMPLE_OFFSET)
		var outside := center + direction * (radius + EDGE_SAMPLE_OFFSET)
		if not field.has_point(inside) or not field.has_point(outside):
			continue
		if inside.y < TOP_HUD_BAND or outside.y < TOP_HUD_BAND:
			under_top_hud += 1
			continue
		if excluded_boss.has_point(inside) or excluded_boss.has_point(outside):
			continue
		if excluded_chest.has_point(inside) or excluded_chest.has_point(outside):
			continue
		valid += 1
		if _pixel_delta(baseline, smoke_image, game_offset + inside * render_scale) >= VISIBLE_DELTA:
			inside_visible += 1
		if _pixel_delta(baseline, smoke_image, game_offset + outside * render_scale) >= VISIBLE_DELTA:
			outside_changed += 1
	print("bonghongwe battle edge r=%.1f valid=%d inside_visible=%d outside_changed=%d skipped_top_hud_band=%d" % [radius, valid, inside_visible, outside_changed, under_top_hud])
	_expect(valid >= EDGE_SAMPLE_DIRECTIONS / 3, "enough edge samples lie inside the field (%d)" % valid)
	_expect(
		float(inside_visible) >= float(valid) * INSIDE_VISIBLE_MIN_RATIO,
		"smoke is visible just inside the contact circle in real battle (%d/%d)" % [inside_visible, valid]
	)
	_expect(
		float(outside_changed) <= float(valid) * OUTSIDE_CHANGED_MAX_RATIO,
		"real battle pixels just outside the contact circle stay unchanged (%d/%d changed)" % [outside_changed, valid]
	)


func _verify_wall_clip(state: Object, baseline: Image, wall_image: Image, game_offset: Vector2, render_scale: float) -> void:
	if baseline == null or wall_image == null:
		_expect(false, "wall clip check needs both captures")
		return
	var center: Vector2 = state.get_smoke_center()
	var radius: float = state.get_smoke_radius()
	var reach := _pixel_delta(baseline, wall_image, game_offset + Vector2(3.0, center.y) * render_scale)
	print("bonghongwe battle wall reach delta=%.3f" % reach)
	_expect(reach >= VISIBLE_DELTA, "the wall-side cloud visibly reaches the field edge (%.3f)" % reach)
	var leaked := 0
	var checked := 0
	var top := int(game_offset.y + (center.y - radius) * render_scale)
	var bottom := int(game_offset.y + (center.y + radius) * render_scale)
	if game_offset.x >= 4.0:
		for y in range(maxi(0, top), mini(VIEW_SIZE.y, bottom), 4):
			checked += 1
			if _pixel_delta(baseline, wall_image, Vector2(game_offset.x - 3.0, float(y))) >= VISIBLE_DELTA:
				leaked += 1
	if game_offset.y >= 4.0:
		for x in range(int(game_offset.x), int(game_offset.x + (center.x + radius) * render_scale), 4):
			checked += 1
			if _pixel_delta(baseline, wall_image, Vector2(float(x), game_offset.y - 3.0)) >= VISIBLE_DELTA:
				leaked += 1
	print("bonghongwe battle wall leak checked=%d leaked=%d" % [checked, leaked])
	_expect(leaked == 0, "wall-side smoke must not paint outside the playfield (%d/%d)" % [leaked, checked])


func _pixel_delta(a: Image, b: Image, screen_point: Vector2) -> float:
	var pixel := Vector2i(roundi(screen_point.x), roundi(screen_point.y))
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= a.get_width() or pixel.y >= a.get_height():
		return 0.0
	var ca: Color = a.get_pixelv(pixel)
	var cb: Color = b.get_pixelv(pixel)
	return maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))


func _capture(owner: Node, label: String) -> Image:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == VIEW_SIZE, "capture must preserve the acceptance viewport %s" % str(VIEW_SIZE))
	if captured != null:
		var path := output_directory.path_join(label + ".png")
		_expect(captured.save_png(path) == OK, "capture must save successfully")
		print("bonghongwe battle capture=%s" % ProjectSettings.globalize_path(path))
	return captured


func _finish(owner: Node, before: Dictionary) -> void:
	current_scene = null
	owner.queue_free()
	for _frame in range(6):
		await process_frame
	TowerFixture.end_feature_flag_scope()
	var after := Isolation.canonical_hashes()
	_expect(before == after, "canonical saves must have identical SHA256 after the QA")
	if failures.is_empty():
		print("yeonmyo_vision_bonghongwe_battle_visual_qa: ok")
	else:
		for failure in failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
