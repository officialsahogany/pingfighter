extends SceneTree

# 호란(commando runtime) 회화 재정렬 + 트윈스틱 조준 뼈대 실창 QA (2026-09-22).
# 실제 1층 전투를 760x750 실창 Vulkan 으로 부트해 제품 렌더를 캡처한다:
#   조준 대기 3띠(가운데/왼쪽/오른쪽) · 이동 중 조준(걷기 방향 × 띠) · 단총통 지연 발사(스냅샷 방향으로
#   발사체가 나가고 사후 반동이 오버레이를 민다) · 활주 진입/홀드 · 후딜 복귀 · 곤봉 타격.
# 무기 오버레이는 draw_primitive 라 몸 시트 기록에 남지 않으므로, 오버레이 텍스처를 뺀 캡처와의
# 픽셀 차이가 그립 앵커 주변 상자 안에만 있는지로 판정한다(있어야 할 곳에 있고, 다른 곳엔 없다).
# Env: HORAN_TWIN_STICK_QA_OUTPUT = 절대 출력 경로.

const Controller := preload("res://scripts/characters/commando_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const CommandoAimState := preload("res://scripts/characters/commando_aim_state.gd")

const OVERLAY_TEXTURE_KEY := "commando_weapon_aim_dan_chongtong"
const OVERLAY_BOX_HALF := 40.0
const OVERLAY_MIN_DIFF_PIXELS := 40
const OVERLAY_NEIGHBOURHOOD_PX := 150.0

class Reader:
	extends RefCounted
	var snapshot: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return snapshot


var battle: Node
var registry: Object
var reader := Reader.new()
var controller := Controller.new()
var applier := ResultApplier.new()
var aim_state: Object
var deps: Dictionary
var controls: Dictionary
var frame := 0
var _pointer: Vector2 = Vector2.ZERO
var _output: String = OS.get_environment("HORAN_TWIN_STICK_QA_OUTPUT")
var _records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("HORAN_TWIN_STICK_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = Vector2i(760, 750)
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "soldier", "runtime_id": "soldier", "name": "호란"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_boot_warmup_finished") and battle._is_boot_warmup_finished() and battle._is_battle_initialized() and battle._is_mobile_touch_scene_ready():
			break
		await process_frame
	if battle == null or not battle._is_boot_warmup_finished():
		_fail("production boot did not finish")
		return
	battle.set_process(false)
	battle.set_physics_process(false)
	registry = battle.get("gameplay_modules")
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	# 서브 인트로(맥동하는 구슬·링)는 오버레이 차분을 흐리므로 끝낸다(다른 실창 QA 와 같은 처리).
	registry.get_instance("stage_ball_spawn_intro").reset()
	deps = DepsBuilder.new().build_deps(registry, "soldier")
	deps["input_reader"] = reader
	deps["dash_input_reader"] = reader
	controls = DepsBuilder.new().build_config("soldier", battle)
	aim_state = registry.get_instance("commando_aim_state")
	if aim_state == null or deps.get("commando_aim_state", null) != aim_state:
		_fail("commando_aim_state must be the shared registry instance in the control deps")
		return
	battle.set("player_pos", Vector2(float(battle.get("playfield_width")) * 0.5 - 77.5, float(battle.get("player_pos").y)))
	battle.set("player_speed", 0.0)
	# 공은 그리지 않는다: 전역 물리 보간이 텔레포트한 공을 몇 프레임에 걸쳐 미끄러뜨려(GRT-039)
	# 오버레이 유무 차분에 공 픽셀이 섞인다(투척 조준 실창 QA 와 같은 처리).
	battle.set("ball_active", false)
	battle.set("ball_pos", Vector2(600.0, 220.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().size = Vector2i(760, 750)
	var hand: Vector2 = _hand_origin()
	# 1) 조준 대기 3띠.
	_pointer = hand + Vector2(0.0, -400.0)
	for index in range(12):
		await _tick()
	if not await _capture("aim_idle_center", "horan_rear_aim_idle_center_"):
		return
	if not _expect_snapshot("center", 0.0):
		return
	if not await _verify_overlay_visible("aim_idle_center"):
		return
	_pointer = hand + Vector2(-400.0, -400.0)
	for index in range(6):
		await _tick()
	if not await _capture("aim_idle_left", "horan_rear_aim_idle_left_"):
		return
	if not _expect_snapshot("left", -45.0):
		return
	if not await _verify_overlay_visible("aim_idle_left"):
		return
	_pointer = hand + Vector2(400.0, -400.0)
	for index in range(6):
		await _tick()
	if not await _capture("aim_idle_right", "horan_rear_aim_idle_right_"):
		return
	if not _expect_snapshot("right", 45.0):
		return
	if not await _verify_overlay_visible("aim_idle_right"):
		return
	# 2) 이동 중 조준: 걷기 방향 × 띠.
	for index in range(14):
		await _tick({"direction": -1.0, "left_pressed": true})
	if not await _capture("aim_walk_left_right", "horan_rear_aim_walk_left_right_"):
		return
	_pointer = _hand_origin() + Vector2(-400.0, -400.0)
	for index in range(28):
		await _tick({"direction": 1.0, "right_pressed": true})
	if not await _capture("aim_walk_right_left", "horan_rear_aim_walk_right_left_"):
		return
	_pointer = _hand_origin() + Vector2(0.0, -400.0)
	for index in range(8):
		await _tick({"direction": 1.0, "right_pressed": true})
	if not await _capture("aim_walk_right_center", "horan_rear_aim_walk_right_center_"):
		return
	for index in range(10):
		await _tick()
	# 3) 단총통 지연 발사: 좌클릭 → 24프레임 뒤 격발. 발사체는 포인터 방향(우상 45도)으로 나간다.
	_pointer = _hand_origin() + Vector2(400.0, -400.0)
	for index in range(6):
		await _tick()
	var firearm: Object = registry.get_instance("commando_firearm_runtime")
	var projectiles_before: int = (firearm.get("projectiles") as Array).size()
	await _tick({"action_pressed": true, "action_just_pressed": true, "mouse_left_pressed": true, "mouse_left_just_pressed": true})
	var pistol_state: Dictionary = firearm.get_actor_draw_context().get("commando_firearm_pistol_state", {})
	if float(pistol_state.get("fire_delay_frames", 0.0)) <= 0.0:
		_fail("left click did not start the pistol windup (fire_delay_frames=%s)" % str(pistol_state.get("fire_delay_frames", "?")))
		return
	for index in range(11):
		await _tick()
	if not await _capture("fire_windup", "horan_rear_aim_idle_right_"):
		return
	var windup_guard := 0
	while windup_guard < 40:
		pistol_state = firearm.get_actor_draw_context().get("commando_firearm_pistol_state", {})
		if float(pistol_state.get("fire_delay_frames", 0.0)) <= 0.0:
			break
		await _tick()
		windup_guard += 1
	pistol_state = firearm.get_actor_draw_context().get("commando_firearm_pistol_state", {})
	if float(pistol_state.get("post_fire_animation_frames", 0.0)) <= 0.0:
		_fail("delayed pistol fire did not open the post-fire window")
		return
	if not await _capture("fire_recoil", "horan_rear_aim_idle_right_"):
		return
	var projectiles: Array = firearm.get("projectiles")
	if projectiles.size() <= projectiles_before:
		_fail("delayed pistol fire spawned no projectile")
		return
	var shot: Dictionary = projectiles[projectiles.size() - 1]
	var velocity: Vector2 = shot.get("velocity", shot.get("vel", Vector2.ZERO))
	var expected_direction: Vector2 = CommandoAimState.direction_from_angle(45.0)
	if velocity.length() <= 0.001 or velocity.normalized().dot(expected_direction) < 0.98:
		_fail("pistol projectile must fly along the pointer (45 deg up-right), got velocity %s" % str(velocity))
		return
	_records.append({"leg": "fire_projectile", "velocity": str(velocity), "expected_direction": str(expected_direction), "pos": str(shot.get("pos", Vector2.ZERO))})
	if not await _verify_overlay_visible("fire_recoil"):
		return
	for index in range(40):
		await _tick()
	# 4) 활주 = 스프린트 런지 시트(진입 0% / 홀드 80%). 공용 대시 상태를 포크한다.
	var dash_facade: Object = registry.get_instance("smasher_dash_state")
	if dash_facade == null:
		_fail("smasher_dash_state (shared dash state) missing")
		return
	var dash_state: Object = dash_facade.motion_state
	dash_state.dash_active = true
	dash_state.dash_direction = -1.0
	dash_state.dash_timer = 15.0
	dash_state.dash_elapsed_frames = 0.0
	battle.set("player_speed", -6.0)
	if not await _capture("dash_sprint_left_entry", "horan_rear_dash_sprint_left_"):
		return
	var entry_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not entry_region.begins_with("[P: (0.0, 0.0)"):
		_fail("dash entry must start at the sprint sheet's first cell (0,0), got %s" % entry_region)
		return
	dash_state.dash_timer = 3.0
	dash_state.dash_elapsed_frames = 12.0
	if not await _capture("dash_sprint_left_hold", "horan_rear_dash_sprint_left_"):
		return
	var hold_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not hold_region.begins_with("[P: (480.0, 160.0)"):
		_fail("late dash must hold the final sprint cell (480,160), got %s" % hold_region)
		return
	dash_state.dash_direction = 1.0
	battle.set("player_speed", 6.0)
	if not await _capture("dash_sprint_right_hold", "horan_rear_dash_sprint_right_"):
		return
	# 5) 활주 후딜 복귀: 전용 복귀 시트 0→7 순재생 (후딜 진행 0 / 0.4 / 0.9).
	dash_state.dash_active = false
	dash_state.dash_timer = 0.0
	dash_state.dash_elapsed_frames = 0.0
	dash_state.dash_recovery_total_frames = 42.0
	dash_state.dash_stun_timer = 42.0
	battle.set("player_speed", 0.0)
	if not await _capture("dash_recovery_start", "horan_rear_dash_recover_right_"):
		return
	var recovery_start_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not recovery_start_region.begins_with("[P: (0.0, 0.0)"):
		_fail("recovery must start at the recover sheet's first cell (0,0), got %s" % recovery_start_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.6
	if not await _capture("dash_recovery_mid", "horan_rear_dash_recover_right_"):
		return
	var recovery_mid_region: String = str(_records[_records.size() - 1].get("region", ""))
	if recovery_mid_region.begins_with("[P: (480.0, 160.0)") or recovery_mid_region.begins_with("[P: (0.0, 0.0)"):
		_fail("mid recovery must show an intermediate recover cell, got %s" % recovery_mid_region)
		return
	dash_state.dash_stun_timer = 42.0 * 0.1
	if not await _capture("dash_recovery_end", "horan_rear_dash_recover_right_"):
		return
	var recovery_end_region: String = str(_records[_records.size() - 1].get("region", ""))
	if not recovery_end_region.begins_with("[P: (480.0, 160.0)"):
		_fail("late recovery must hold the recover sheet's last cell (480,160), got %s" % recovery_end_region)
		return
	dash_facade.reset_round()
	battle.set("player_speed", 0.0)
	await _tick()
	# 6) 공 접촉 곤봉 타격(우측 강타, 좌측은 미러).
	var animation: Object = registry.get_instance("actor_animation_state")
	if animation == null:
		_fail("actor_animation_state missing")
		return
	animation.player_state.trigger_hit(0.8, true, 0.72, 1.0, 2, 8)
	await _tick()
	if not await _capture("club_strike_right", "horan_rear_attack_club_strike_"):
		return
	animation.reset()
	animation.player_state.trigger_hit(-0.8, true, 0.72, 1.0, 2, 8)
	await _tick()
	if not await _capture("club_strike_left", "horan_rear_attack_club_strike_"):
		return
	animation.reset()
	await _tick()
	var file := FileAccess.open(_output.path_join("runtime_frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_records, "\t"))
	file.close()
	deps.clear()
	registry = null
	battle = null
	print("horan_twin_stick_windowed_qa: ok captures=%d root=760x750" % _records.size())
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _hand_origin() -> Vector2:
	var player_pos: Vector2 = battle.get("player_pos")
	var paddle_size := Vector2(float(battle.get("player_paddle_width")), float(battle.get("player_paddle_height")))
	return player_pos + paddle_size * 0.5


func _tick(input: Dictionary = {}) -> void:
	reader.snapshot = input
	# 액터 업데이트 드라이버(_sample_commando_aim)와 같은 순서: 컨트롤러보다 먼저 포인터를 잡아 config 에 싣는다.
	aim_state.set_override({"available": true, "position": _pointer})
	aim_state.sample(battle, registry, _hand_origin(), str(deps["commando_weapon_controller"].current_weapon_id))
	controls["commando_aim_snapshot"] = aim_state.get_snapshot()
	var result: Dictionary = controller.update(1.0 / 60.0, frame, battle.get("player_pos"), float(battle.get("player_speed")), controls, deps)
	frame += 1
	applier.apply_player_result(battle, registry, result)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame


func _expect_snapshot(band: String, angle_degrees: float) -> bool:
	var snapshot: Dictionary = aim_state.get_snapshot()
	if str(snapshot.get("band", "")) != band or absf(float(snapshot.get("angle_degrees", 999.0)) - angle_degrees) > 0.5:
		_fail("aim snapshot mismatch: expected band=%s angle=%.1f, got %s" % [band, angle_degrees, str(snapshot)])
		return false
	return true


func _capture(label: String, expected_prefix: String) -> bool:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var drawn: Dictionary = actor.player_renderer.sprite_renderer.get_last_drawn_sprite()
	var texture: Texture2D = drawn.get("texture")
	var path: String = texture.resource_path if texture != null else ""
	if not path.get_file().begins_with(expected_prefix):
		_fail("production rendered the wrong sheet for %s: %s (expected %s*)" % [label, path, expected_prefix])
		return false
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != Vector2i(760, 750) or capture.save_png(_output.path_join(label + ".png")) != OK:
		_fail("capture failed: " + label)
		return false
	_records.append({
		"leg": label, "source": path, "region": str(drawn.get("region")), "dest": str(drawn.get("dest_rect")),
		"aim": str(aim_state.get_snapshot()),
	})
	print("HORAN_CAPTURE %s source=%s" % [label, path.get_file()])
	return true


# 오버레이 유무 차분: 무기 텍스처를 뺀 캡처와 비교해 그립 앵커 주변 상자 안에서만 픽셀이 달라야 한다.
# 배경 불티·서브 인트로 링처럼 프레임마다 스스로 움직이는 픽셀은 같은 상태의 두 캡처(A, B)가 서로
# 다른 자리로 골라내 판정에서 뺀다(오버레이 차분 = B vs 무오버레이 C, 단 A≠B 인 픽셀 제외).
func _verify_overlay_visible(label: String) -> bool:
	var first_with := Image.load_from_file(_output.path_join(label + ".png"))
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var with_overlay := get_root().get_texture().get_image()
	with_overlay.save_png(_output.path_join(label + "_with_again.png"))
	var textures: Dictionary = battle.get("battle_textures")
	var overlay_texture: Variant = textures.get(OVERLAY_TEXTURE_KEY, null)
	if not (overlay_texture is Texture2D):
		_fail("battle_textures must carry the hand cannon overlay for " + label)
		return false
	textures.erase(OVERLAY_TEXTURE_KEY)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var without_overlay := get_root().get_texture().get_image()
	textures[OVERLAY_TEXTURE_KEY] = overlay_texture
	without_overlay.save_png(_output.path_join(label + "_no_overlay.png"))
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var dest: Rect2 = actor.player_renderer.sprite_renderer.get_last_drawn_sprite().get("dest_rect", Rect2())
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(get_root().size), float(battle.get("playfield_width")), 750.0)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var snapshot: Dictionary = aim_state.get_snapshot()
	var muzzle_cell: Vector2 = snapshot.get("muzzle_source", Vector2.ZERO)
	var muzzle_world: Vector2 = dest.position + muzzle_cell * (dest.size / Vector2(160.0, 160.0))
	var muzzle_screen: Vector2 = game_offset + muzzle_world * render_scale
	var inside := 0
	var outside := 0
	var animated := 0
	for y in range(with_overlay.get_height()):
		for x in range(with_overlay.get_width()):
			var pixel: Color = with_overlay.get_pixel(x, y)
			if pixel.is_equal_approx(without_overlay.get_pixel(x, y)):
				continue
			if not pixel.is_equal_approx(first_with.get_pixel(x, y)):
				animated += 1
				continue
			var delta: Vector2 = Vector2(x, y) - muzzle_screen
			if absf(delta.x) <= OVERLAY_BOX_HALF * render_scale + 4.0 and absf(delta.y) <= OVERLAY_BOX_HALF * render_scale + 4.0:
				inside += 1
			elif (Vector2(x, y) - dest.get_center() * render_scale - game_offset).length() <= OVERLAY_NEIGHBOURHOOD_PX:
				# 캐릭터 이웃 안에서 총구 상자 밖 = 오버레이가 엉뚱한 자리(앵커 사상 오류). 레일 장식 흔들림처럼
				# 캐릭터에서 먼 느린 배경 애니메이션은 오버레이일 수 없으니 세지 않는다.
				outside += 1
	_records.append({"leg": label + "_overlay_diff", "inside": inside, "outside": outside, "animated": animated, "muzzle_screen": str(muzzle_screen), "render_scale": render_scale})
	print("HORAN_OVERLAY %s inside=%d outside=%d animated=%d muzzle_screen=%s" % [label, inside, outside, animated, str(muzzle_screen)])
	if inside < OVERLAY_MIN_DIFF_PIXELS:
		_fail("%s: weapon overlay must change at least %d pixels near the muzzle, got %d" % [label, OVERLAY_MIN_DIFF_PIXELS, inside])
		return false
	# 오버레이가 엉뚱한 자리에 그려지면 inside 가 0 에 가까워져 위 검사가 먼저 잡는다. 여기는 캐릭터 이웃
	# 안에서 총구 상자 밖에 더 많이 그려진 경우(앵커 사상이 어긋난 경우)만 잡는 보조 가드.
	if outside > inside:
		_fail("%s: weapon overlay changed %d pixels away from the muzzle box (inside %d)" % [label, outside, inside])
		return false
	return true


func _fail(message: String) -> void:
	push_error("HORAN-QA " + message)
	quit(1)
