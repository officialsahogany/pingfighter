extends SceneTree

# 지굴왕 비전·땅굴파기 실전투 Vulkan QA (2026-10-05).
# 실제 main.tscn 부트(세이브 격리) → 레지스트리가 소유한 실제 땅굴파기 상태를 제품 설정·의존성
# 빌더로 만든 문맥으로 발동 → 단계마다 제품 전투 드로어(셸 필터·플레이필드 변환·실배경·실캐릭터
# 스프라이트)로 캡처한다. 판정(픽셀): 가라앉을 때 발밑 지면선 둔덕이 생기고, 땅속 이동 중에는 몸이
# 사라지며 흙더미가 보이고, 솟구칠 때 보스 발밑이 바뀌고, 복귀 뒤 몸이 제자리에 돌아오며 바위벽이 선다.
# 인자: --stage=N --character=smasher|viper --view=WxH

const Isolation := preload("res://tests/support/battle_qa_save_isolation.gd")
const TowerFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const BattleScenePlayerControlConfigBuilder := preload(
	"res://scripts/core/battle_scene_player_control_config_builder.gd"
)
const MolewangVisionChosikState := preload("res://scripts/characters/molewang_vision_chosik_state.gd")

const STATE_KEY := "molewang_vision_chosik_state"
const SKILL_ID := "molewang_vision_tunnel_raid"
const STEP := 1.0 / 72.0
const VISIBLE_DELTA := 0.06
const CHARACTER_BY_ID := {
	"smasher": {"id": "smasher", "runtime_id": "smasher", "name": "한미량"},
	"viper": {"id": "viper", "runtime_id": "viper", "name": "세린"},
	"soldier": {"id": "soldier", "runtime_id": "soldier", "name": "호란"},
}

var failures: Array[String] = []
var output_directory := "res://.tmp/molewang_tunnel_battle_qa"
var _view := Vector2i(1920, 1080)
var _stage := 1
var _character := "smasher"


class EquippedConfig:
	extends RefCounted

	func is_skill_equipped(skill_id: String) -> bool:
		return skill_id == SKILL_ID

	func get_cooldown_seconds(_skill_id: String) -> float:
		return 30.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--character="):
			_character = arg.trim_prefix("--character=")
	var before := Isolation.canonical_hashes()
	_expect(DisplayServer.get_name() != "headless", "full-path capture requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "full-path capture requires Vulkan")
	AudioServer.set_bus_mute(0, true)
	var run_id := "s%d_%s_%d_%d" % [_stage, _character, OS.get_process_id(), Time.get_ticks_usec()]
	output_directory = output_directory.path_join(run_id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	TowerFixture.begin_legacy_campaign()
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character(CHARACTER_BY_ID.get(_character, CHARACTER_BY_ID["smasher"]))
	selection.set_stage(_stage)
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
	var deadline := Time.get_ticks_msec() + 300000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "main.tscn must finish actual battle startup")
	var registry: Object = owner.get("gameplay_modules")
	# 사용자 저장 화면 설정이 전체화면이어도 제품 경로로 창 모드를 한 번 요청한다(설정 파일은 저장 안 함).
	var view_layout: Object = registry.get_instance("battle_view_layout")
	if view_layout != null and view_layout.has_method("apply_display_mode"):
		view_layout.apply_display_mode(root, "windowed")
	owner.set_process(false)
	owner.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = _view
	for _frame in range(4):
		await process_frame
	var field_width: float = PlayfieldWidthPolicy.get_width(owner)
	var layout: Dictionary = view_layout.build_game_layout(Vector2(_view), field_width, 750.0)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	print("tunnel battle view=%s stage=%d character=%s field_width=%s offset=%s scale=%s" % [_view, _stage, _character, field_width, game_offset, render_scale])
	owner.set("ball_active", false)
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	var state: Object = registry.get_instance(STATE_KEY)
	_expect(state != null, "the battle registry must own the Burrow King Vision state")
	if state == null:
		await _finish(owner, before)
		return
	var prewarm_deadline := Time.get_ticks_msec() + 20000
	while not bool(state.prewarm_assets_step()) and Time.get_ticks_msec() < prewarm_deadline:
		await process_frame
	var idle_image: Image = await _capture(owner, "00_idle")

	var context_builder: Object = registry.get_instance("battle_update_context")
	var character_type := str(owner.get("selected_character_type"))
	var config: Dictionary = BattleScenePlayerControlConfigBuilder.new().build_config(owner, registry, character_type, context_builder)
	var deps: Dictionary = context_builder.build_player_control_deps(registry, character_type, _stage)
	deps["owner"] = owner
	deps["registry"] = registry
	deps["skill_config"] = EquippedConfig.new()
	config["ball_active"] = true
	config["special_gauge"] = 500.0
	var player_pos: Vector2 = owner.get("player_pos")
	var paddle := Vector2(float(config.get("paddle_width", 155.0)), float(config.get("paddle_height", 50.0)))
	var activation: Dictionary = state.update(0.0, {"action_pressed": true, "action_just_pressed": true}, true, player_pos, config, deps)
	_expect(bool(activation.get("activated", false)), "the production state must activate in real battle")
	var body_center := player_pos + Vector2(paddle.x * 0.5, paddle.y - 60.0)

	# 캡처 시각은 단계 상수에서 정한다(전진·후진 속도를 바꿔도 각 단계 한가운데를 찍는다).
	var travel_at: float = MolewangVisionChosikState.DIG_SEC
	var emerge_at: float = travel_at + MolewangVisionChosikState.TRAVEL_SEC
	var return_at: float = emerge_at + MolewangVisionChosikState.EMERGE_SEC
	var surface_at: float = return_at + MolewangVisionChosikState.RETURN_SEC
	var idle_at: float = MolewangVisionChosikState.TRIP_TOTAL_SEC
	var elapsed := 0.0
	elapsed = _advance(state, config, deps, player_pos, elapsed, 0.17)
	var dig_image: Image = await _capture(owner, "01_dig")
	_expect(_changed_ratio(idle_image, dig_image, game_offset, render_scale, Rect2(body_center - Vector2(24.0, 30.0), Vector2(48.0, 40.0))) > 0.20, "the dig must sink the body into the ground")

	elapsed = _advance(state, config, deps, player_pos, elapsed, travel_at + MolewangVisionChosikState.TRAVEL_SEC * 0.65)
	var travel_image: Image = await _capture(owner, "02_travel")
	_expect(str(state.get("phase")) == "travel", "the probe must be underground at %.2f s" % elapsed)
	_expect(_changed_ratio(idle_image, travel_image, game_offset, render_scale, Rect2(body_center - Vector2(24.0, 30.0), Vector2(48.0, 40.0))) > 0.30, "the body must vanish while underground")
	var head: Vector2 = state.get("tunnel_head")
	_expect(_changed_ratio(idle_image, travel_image, game_offset, render_scale, Rect2(head - Vector2(40.0, 30.0), Vector2(80.0, 26.0))) > 0.20, "the tunnel head mound must be visible")

	elapsed = _advance(state, config, deps, player_pos, elapsed, emerge_at + MolewangVisionChosikState.EMERGE_SEC * 0.55)
	var emerge_image: Image = await _capture(owner, "03_emerge")
	var emerge_ground: Vector2 = state.get("emerge_ground")
	_expect(str(state.get("phase")) == "emerge", "the probe must be emerging at %.2f s" % elapsed)
	_expect(bool(state.get("strike_hit")), "the real boss above must be struck")
	_expect(_changed_ratio(idle_image, emerge_image, game_offset, render_scale, Rect2(emerge_ground + Vector2(-50.0, -90.0), Vector2(100.0, 80.0))) > 0.20, "the body must appear under the boss")

	elapsed = _advance(state, config, deps, player_pos, elapsed, return_at + MolewangVisionChosikState.RETURN_SEC * 0.5)
	await _capture(owner, "04_return")

	elapsed = _advance(state, config, deps, player_pos, elapsed, surface_at + MolewangVisionChosikState.SURFACE_SEC * 0.5)
	await _capture(owner, "05_surface")

	# 바위는 TRIP_TOTAL_SEC + 0.3 까지 다 서 있다. 복귀 직후를 찍는다.
	elapsed = _advance(state, config, deps, player_pos, elapsed, idle_at + 0.08)
	var after_image: Image = await _capture(owner, "06_wall_after_return")
	_expect(str(state.get("phase")) == "idle", "the trip must be over by %.2f s" % elapsed)
	# 대기 애니메이션 프레임이 달라 idle 과는 픽셀이 다를 수 있다. 몸이 사라졌던 땅속 캡처와 견줘
	# 같은 자리에 몸이 다시 그려졌는지 본다.
	_expect(_changed_ratio(travel_image, after_image, game_offset, render_scale, Rect2(body_center - Vector2(24.0, 30.0), Vector2(48.0, 40.0))) > 0.30, "the body must stand at its activation spot again")
	var rocks: Array = state.get("rocks")
	_expect(rocks.size() == MolewangVisionChosikState.ROCK_COUNT, "the rock wall must still stand right after the return")
	var rock_visible := 0
	for rock_value: Variant in rocks:
		var rock: Dictionary = rock_value
		var rock_pos: Vector2 = rock.get("pos", Vector2.ZERO)
		if _changed_ratio(idle_image, after_image, game_offset, render_scale, Rect2(rock_pos - Vector2(6.0, 6.0), Vector2(12.0, 12.0))) > 0.30:
			rock_visible += 1
	print("tunnel battle rocks=%d visible=%d" % [rocks.size(), rock_visible])
	_expect(rock_visible >= MolewangVisionChosikState.ROCK_COUNT - 2, "the rock wall must be visible on the player row (%d)" % rock_visible)
	state.reset_round({})
	await _finish(owner, before)


func _advance(state: Object, config: Dictionary, deps: Dictionary, player_pos: Vector2, elapsed: float, target: float) -> float:
	var now := elapsed
	while now + STEP * 0.5 < target:
		state.update(STEP, {}, false, player_pos, config, deps)
		now += STEP
	return now


func _changed_ratio(a: Image, b: Image, game_offset: Vector2, render_scale: float, game_rect: Rect2) -> float:
	if a == null or b == null:
		return 0.0
	var total := 0
	var changed := 0
	var step := maxf(1.0, 2.0 / maxf(0.01, render_scale))
	var y := game_rect.position.y
	while y < game_rect.end.y:
		var x := game_rect.position.x
		while x < game_rect.end.x:
			var pixel := Vector2i(roundi(game_offset.x + x * render_scale), roundi(game_offset.y + y * render_scale))
			if pixel.x >= 0 and pixel.y >= 0 and pixel.x < a.get_width() and pixel.y < a.get_height():
				total += 1
				var ca: Color = a.get_pixelv(pixel)
				var cb: Color = b.get_pixelv(pixel)
				if maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) >= VISIBLE_DELTA:
					changed += 1
			x += step
		y += step
	return float(changed) / float(maxi(1, total))


func _capture(owner: Node, label: String) -> Image:
	owner.request_battle_redraw()
	owner._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = root.get_texture().get_image()
	_expect(captured != null and captured.get_size() == _view, "capture must preserve the acceptance viewport %s" % str(_view))
	if captured != null:
		var path := output_directory.path_join(label + ".png")
		_expect(captured.save_png(path) == OK, "capture must save successfully")
		print("tunnel battle capture=%s" % ProjectSettings.globalize_path(path))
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
		print("molewang_vision_tunnel_raid_battle_visual_qa: ok")
	else:
		for failure in failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
