extends SceneTree

# 호란 무기 8종 손 오버레이 실창 QA (2026-09-23, 환격전 화기 배치 3 검수).
# 실제 1층 전투를 760x750 실창 Vulkan 으로 부트해, 무기마다 가운데·오른쪽 조준 대기를 캡처한다.
# 오버레이는 draw_primitive 라 몸 시트 기록에 남지 않으므로, 그 무기의 오버레이 텍스처를 뺀 캡처와의
# 픽셀 차이가 그 무기 그림이 닿을 수 있는 총구 반경(앵커 표의 draw_size·muzzle) 안에만 있는지로 판정한다.
# 트윈스틱 QA 는 단총통 하나만 보므로, 앵커 표에 새 무기 그림이 들어올 때 이 QA 로 손에 쥔 모습을 본다.
# Env: HORAN_WEAPON_OVERLAY_QA_OUTPUT = 절대 출력 경로.

const Controller := preload("res://scripts/characters/commando_player_controller.gd")
const DepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const ResultApplier := preload("res://scripts/core/battle_scene_actor_update_result_applier.gd")
const CommandoAimAnchorTable := preload("res://scripts/characters/commando_aim_anchor_table.gd")
const CommandoFirearmOriginGeometry := preload("res://scripts/characters/commando_firearm_origin_geometry.gd")

const WEAPONS := ["pistol", "commando_pistol", "ak47", "net_gun", "fire_support", "bazooka", "bowling_trap", "suicide_drone"]
const AIM_LEGS := [
	{"band": "center", "offset": Vector2(0.0, -400.0), "angle": 0.0},
	{"band": "right", "offset": Vector2(400.0, -400.0), "angle": 45.0},
]
const CELL_SIZE := 160.0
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
var _output: String = OS.get_environment("HORAN_WEAPON_OVERLAY_QA_OUTPUT")
var _records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("HORAN_WEAPON_OVERLAY_QA_OUTPUT is required")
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
	# 서브 인트로(맥동하는 구슬·링)는 오버레이 차분을 흐리므로 끝낸다(트윈스틱 실창 QA 와 같은 처리).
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
	# 오버레이 유무 차분에 공 픽셀이 섞인다.
	battle.set("ball_active", false)
	battle.set("ball_pos", Vector2(600.0, 220.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().size = Vector2i(760, 750)
	var weapons: Object = deps["commando_weapon_controller"]
	var skill_config: Object = deps.get("skill_config", null)
	if skill_config == null:
		_fail("control deps must carry the Commando skill config")
		return
	for weapon_id: String in WEAPONS:
		# 컨트롤러가 매 틱 스킬 설정의 장착 목록으로 무기를 다시 맞추므로(sync_equipped_permanent) 무기는
		# 스킬 설정에 장착해 쥐여 준다. 공유 슬롯 한도에 걸리지 않게 한 번에 하나만 장착한다.
		skill_config.equipped_permanent = [] if weapon_id == "pistol" else [weapon_id]
		await _tick()
		if not weapons.set_current_weapon(weapon_id):
			_fail("could not hold " + weapon_id)
			return
		# 조준형이 아닌 화기(벽력완구·질려포통·화조뢰)는 포인터가 어디 있든 가운데 띠·각 0 으로 곧게 든다(사용자 2026-09-24).
		var aims: bool = CommandoFirearmOriginGeometry.is_pointer_aim_weapon(weapon_id, "pistol")
		for leg in AIM_LEGS:
			_pointer = _hand_origin() + Vector2(leg["offset"])
			for index in range(12):
				await _tick()
			var label := "%s_aim_%s" % [weapon_id, leg["band"]]
			var expected_band: String = str(leg["band"]) if aims else "center"
			var expected_angle: float = float(leg["angle"]) if aims else 0.0
			if str(weapons.current_weapon_id) != weapon_id:
				_fail("%s: the weapon controller dropped %s (holding %s)" % [label, weapon_id, str(weapons.current_weapon_id)])
				return
			if not await _capture(label, "horan_rear_aim_idle_%s_" % expected_band):
				return
			if not _expect_snapshot(label, expected_band, expected_angle):
				return
			if not await _verify_overlay_visible(label, weapon_id):
				return
	var file := FileAccess.open(_output.path_join("runtime_frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_records, "\t"))
	file.close()
	deps.clear()
	registry = null
	battle = null
	print("horan_weapon_overlay_windowed_qa: ok weapons=%d captures=%d root=760x750" % [WEAPONS.size(), WEAPONS.size() * AIM_LEGS.size()])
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


func _expect_snapshot(label: String, band: String, angle_degrees: float) -> bool:
	var snapshot: Dictionary = aim_state.get_snapshot()
	if str(snapshot.get("band", "")) != band or absf(float(snapshot.get("angle_degrees", 999.0)) - angle_degrees) > 0.5:
		_fail("%s: aim snapshot mismatch, expected band=%s angle=%.1f, got %s" % [label, band, angle_degrees, str(snapshot)])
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


# 오버레이 유무 차분: 그 무기의 텍스처를 뺀 캡처와 비교해 총구 반경 안에서만 픽셀이 달라야 한다.
# 같은 상태의 두 캡처(A, B)가 서로 다른 픽셀(배경 불티 등)은 판정에서 뺀다.
func _verify_overlay_visible(label: String, weapon_id: String) -> bool:
	var overlay: Dictionary = CommandoAimAnchorTable.get_weapon_overlay(weapon_id)
	var texture_key := str(overlay.get("texture_key", ""))
	var textures: Dictionary = battle.get("battle_textures")
	var overlay_texture: Variant = textures.get(texture_key, null)
	if not (overlay_texture is Texture2D):
		_fail("battle_textures must carry the %s overlay (%s) for %s" % [weapon_id, texture_key, label])
		return false
	var first_with := Image.load_from_file(_output.path_join(label + ".png"))
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var with_overlay := get_root().get_texture().get_image()
	textures.erase(texture_key)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var without_overlay := get_root().get_texture().get_image()
	textures[texture_key] = overlay_texture
	without_overlay.save_png(_output.path_join(label + "_no_overlay.png"))
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var dest: Rect2 = actor.player_renderer.sprite_renderer.get_last_drawn_sprite().get("dest_rect", Rect2())
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(get_root().size), float(battle.get("playfield_width")), 750.0)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var cell_scale: float = dest.size.x / CELL_SIZE
	var snapshot: Dictionary = aim_state.get_snapshot()
	var muzzle_cell: Vector2 = snapshot.get("muzzle_source", Vector2.ZERO)
	var muzzle_screen: Vector2 = game_offset + (dest.position + muzzle_cell * cell_scale) * render_scale
	var draw_size: Vector2 = overlay.get("draw_size", Vector2.ZERO)
	var muzzle: Vector2 = overlay.get("muzzle", Vector2.ZERO)
	# 총구에서 그림의 가장 먼 모서리까지(회전해도 이 반경 밖으로 나가지 않는다).
	var reach: float = Vector2(draw_size.x * 0.5, draw_size.y - muzzle.y).length() * cell_scale * render_scale + 4.0
	var character_center: Vector2 = game_offset + dest.get_center() * render_scale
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
			var point := Vector2(x, y)
			if (point - muzzle_screen).length() <= reach:
				inside += 1
			elif (point - character_center).length() <= OVERLAY_NEIGHBOURHOOD_PX:
				outside += 1
	_records.append({"leg": label + "_overlay_diff", "weapon": weapon_id, "texture_key": texture_key, "inside": inside, "outside": outside, "animated": animated, "reach": reach, "muzzle_screen": str(muzzle_screen)})
	print("HORAN_OVERLAY %s key=%s inside=%d outside=%d animated=%d reach=%.1f" % [label, texture_key, inside, outside, animated, reach])
	if inside < OVERLAY_MIN_DIFF_PIXELS:
		_fail("%s: %s overlay must change at least %d pixels within its muzzle reach, got %d" % [label, weapon_id, OVERLAY_MIN_DIFF_PIXELS, inside])
		return false
	# 반경 밖 변화는 필터링 번짐 몇 픽셀까지만 허용한다(앵커 사상이 어긋나면 수백 픽셀이 밖으로 나간다).
	if outside > maxi(4, inside / 50):
		_fail("%s: %s overlay changed %d pixels beyond its muzzle reach (inside %d)" % [label, weapon_id, outside, inside])
		return false
	return true


func _fail(message: String) -> void:
	push_error("HORAN-WEAPON-QA " + message)
	quit(1)
