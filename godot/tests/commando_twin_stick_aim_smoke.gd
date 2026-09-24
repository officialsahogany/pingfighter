extends SceneTree

# 호란 트윈스틱 조준 뼈대 씰 (사용자 결정 2026-09-22: 1. 트윈스틱식 = 화기를 들면 항상 마우스를
# 따라 조준, 2. 이동 중에도 조준 자세, 3. 뼈대 먼저 = 몸 시트는 빈 그립, 무기는 임시 오버레이).
# 계약:
#   1) commando_aim_state: 각 = 손→포인터(0 위, + 오른쪽)를 ±80 으로 접고, 띠는 18/12 히스테리시스,
#      set_override 로 포인터를 흉내내면 스냅샷(available/angle/band/direction/muzzle_source)이 서고
#      포인터 불가면 available=false·muzzle_source=ZERO(옛 보스 자동 조준 경로).
#   2) 발사 기하(commando_firearm_origin_geometry): 스냅샷이 살아 있으면 조준형 화기는 보스 자동
#      목표 대신 포인터 방향으로 쏘고 총구는 muzzle_source 셀 좌표를 플레이어 rect 로 사상한 자리.
#      스냅샷 없음·vertical_launch·비조준 무기(질려포통 등)는 옛 경로. 신기화전(support) 목표 =
#      포인터 자리(전장 클램프). 지연 발사 갱신 키 목록에 스냅샷이 들어 있다(격발 순간의 조준).
#   3) draw 컨텍스트: 회화 조준 시트가 로드되면 대기/걷기 대신 띠·이동 방향에 맞는 조준 시트,
#      프레임별 그립 앵커, 무기 오버레이(단총통 12x34 · 피벗 (6,31) · 총구 (6,1)),
#      가운데 띠만 몸 뒤(behind). 포인터 불가 → 가운데 띠·각 0.
#   4) 렌더러: 조준 활성이면 대기/걷기 대신 조준 시트 셀(resolve 경로), 활주 활성이면 활주가 이긴다.
#      오버레이 쿼드: 그립(피벗) = 앵커 월드 좌표, 총구는 조준 방향, 반동은 총구 반대, rect 배율 추종.
#   5) 활주 홀드 계약 soldier = {start 0, hold 7, hold_start 0.55}.
#   6) 배선: 레지스트리 카탈로그·컨트롤 deps 빌더·액터 업데이트 드라이버가 같은 모듈 키를 쓴다.

const CommandoAimState := preload("res://scripts/characters/commando_aim_state.gd")
const CommandoAimAnchorTable := preload("res://scripts/characters/commando_aim_anchor_table.gd")
const CommandoFirearmOriginGeometry := preload("res://scripts/characters/commando_firearm_origin_geometry.gd")
const CommandoFirearmRuntime := preload("res://scripts/characters/commando_firearm_runtime.gd")
const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const PlayerControlDepsBuilder := preload("res://scripts/core/battle_update_player_control_deps_builder.gd")
const GameplayActorModuleCatalog := preload("res://scripts/resources/gameplay_actor_module_catalog.gd")
const BattleCommandoSpritePaths := preload("res://scripts/resources/battle_commando_sprite_paths.gd")

const FIELD_SIZE := Vector2(760.0, 750.0)
const CELL_SIZE := Vector2(160.0, 160.0)
const FOOT_OFFSET := 12.0
const ORIGIN := Vector2(497.5, 679.0)
const AIM_SHEET_KEYS := [
	"commando_player_aim_idle_left_sheet", "commando_player_aim_idle_center_sheet", "commando_player_aim_idle_right_sheet",
	"commando_player_aim_walk_left_left_sheet", "commando_player_aim_walk_left_center_sheet", "commando_player_aim_walk_left_right_sheet",
	"commando_player_aim_walk_right_left_sheet", "commando_player_aim_walk_right_center_sheet", "commando_player_aim_walk_right_right_sheet",
]

var _failures: Array[String] = []
var _textures: Dictionary = {}


func _init() -> void:
	_textures = BattleResources.new().load_all({
		"selected_character_type": "soldier",
		"current_stage": 1,
		"include_all_characters": false,
		"include_all_stages": false,
		"include_result_sheets": false,
	})
	_verify_aim_sheets_load()
	_verify_angle_and_direction()
	_verify_band_hysteresis()
	_verify_sample_snapshot()
	_verify_anchor_table()
	_verify_spawn_geometry_follows_pointer()
	_verify_spawn_geometry_legacy_paths()
	_verify_draw_context_selects_aim_sheet()
	_verify_retired_weapon_sheets()
	_verify_renderer_aim_branch()
	_verify_overlay_quad()
	_verify_dash_contract()
	_verify_wiring()
	if _failures.is_empty():
		print("commando_twin_stick_aim_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_aim_sheets_load() -> void:
	for key in AIM_SHEET_KEYS:
		var sheet: Variant = _textures.get(key, null)
		_expect(sheet is Texture2D, "soldier must load %s" % key)
		if sheet is Texture2D:
			_expect((sheet as Texture2D).get_size() == Vector2(640.0, 320.0), "%s must be a 4x2 160px sheet" % key)
	_expect(_textures.get("commando_weapon_aim_hand_cannon", null) is Texture2D, "soldier must load the hand cannon overlay")
	# 무기 오버레이 등록부 계약(환격전 화기 리디자인이 한 줄씩 추가할 자리):
	#   (1) 등재된 키는 전부 실제로 로드돼야 하고(없는 파일 등재 = 부트 로드 실패, GRT-004),
	#   (2) 조준 테이블이 가리키는 `commando_weapon_aim_*` 키는 전부 등재돼 있어야 한다
	#       (등재 없이 가리키면 오버레이가 조용히 사라진다).
	var overlay_registry: Dictionary = BattleCommandoSpritePaths.COMMANDO_WEAPON_AIM_OVERLAY_PATHS
	_expect(not overlay_registry.is_empty(), "the weapon aim overlay registry must not be empty")
	for overlay_key in overlay_registry:
		_expect(_textures.get(overlay_key, null) is Texture2D, "registered aim overlay %s must load for the soldier" % str(overlay_key))
		_expect(str(overlay_registry[overlay_key]).begins_with("res://"), "aim overlay %s must declare a res:// path" % str(overlay_key))
	for weapon_id in CommandoAimAnchorTable.WEAPON_OVERLAYS:
		var texture_key: String = str((CommandoAimAnchorTable.WEAPON_OVERLAYS[weapon_id] as Dictionary).get("texture_key", ""))
		if not texture_key.begins_with("commando_weapon_aim_"):
			continue
		_expect(overlay_registry.has(texture_key), "%s points at unregistered aim overlay %s" % [str(weapon_id), texture_key])
	for key in ["commando_player_dash_left_sheet", "commando_player_dash_right_sheet", "commando_player_dash_recover_left_sheet", "commando_player_dash_recover_right_sheet"]:
		_expect(_textures.get(key, null) is Texture2D, "soldier must load %s" % key)


func _verify_angle_and_direction() -> void:
	_expect(is_zero_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN + Vector2(0.0, -200.0))), "pointer straight up = 0 degrees")
	_expect(is_equal_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN + Vector2(200.0, -200.0)), 45.0), "pointer up-right = +45")
	_expect(is_equal_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN + Vector2(-200.0, -200.0)), -45.0), "pointer up-left = -45")
	_expect(is_equal_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN + Vector2(300.0, 0.0)), 80.0), "pointer level right clamps to +80")
	_expect(is_equal_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN + Vector2(-50.0, 300.0)), -80.0), "pointer below-left clamps to -80")
	_expect(is_zero_approx(CommandoAimState.angle_toward(ORIGIN, ORIGIN)), "pointer on the hand = 0")
	var direction: Vector2 = CommandoAimState.direction_from_angle(45.0)
	_expect(direction.is_equal_approx(Vector2(sin(PI / 4.0), -cos(PI / 4.0))), "direction_from_angle(45) points up-right")
	_expect(CommandoAimState.direction_from_angle(0.0).is_equal_approx(Vector2.UP), "direction_from_angle(0) = UP")


func _verify_band_hysteresis() -> void:
	_expect(CommandoAimState.band_for_angle(17.9, "center") == "center", "17.9 from center stays center")
	_expect(CommandoAimState.band_for_angle(18.0, "center") == "right", "18 from center enters right")
	_expect(CommandoAimState.band_for_angle(-18.0, "center") == "left", "-18 from center enters left")
	_expect(CommandoAimState.band_for_angle(13.0, "right") == "right", "13 from right stays right (exit 12)")
	_expect(CommandoAimState.band_for_angle(11.9, "right") == "center", "11.9 from right returns to center")
	_expect(CommandoAimState.band_for_angle(-20.0, "right") == "left", "-20 from right jumps to left")
	_expect(CommandoAimState.band_for_angle(-13.0, "left") == "left", "-13 from left stays left")
	_expect(CommandoAimState.band_for_angle(-11.9, "left") == "center", "-11.9 from left returns to center")
	_expect(CommandoAimState.band_for_angle(25.0, "left") == "right", "25 from left jumps to right")


func _verify_sample_snapshot() -> void:
	var state: Object = CommandoAimState.new()
	state.set_override({"available": true, "position": ORIGIN + Vector2(200.0, -200.0)})
	state.sample(null, null, ORIGIN, "pistol")
	var snapshot: Dictionary = state.get_snapshot()
	_expect(bool(snapshot.get("available", false)), "override pointer must make the snapshot available")
	_expect(is_equal_approx(float(snapshot.get("angle_degrees", 0.0)), 45.0), "snapshot angle follows the pointer (45)")
	_expect(str(snapshot.get("band", "")) == "right", "45 degrees lands in the right band")
	_expect((snapshot.get("direction", Vector2.ZERO) as Vector2).is_equal_approx(CommandoAimState.direction_from_angle(45.0)), "snapshot direction matches the angle")
	_expect(snapshot.get("origin", Vector2.ZERO) == ORIGIN, "snapshot keeps the hand origin")
	_expect(str(snapshot.get("weapon_id", "")) == "pistol", "snapshot keeps the weapon id")
	var expected_muzzle: Vector2 = CommandoAimAnchorTable.get_frame_anchor("aim_idle_right", 0) + Vector2(0.0, -28.0).rotated(deg_to_rad(45.0))
	_expect((snapshot.get("muzzle_source", Vector2.ZERO) as Vector2).is_equal_approx(expected_muzzle), "muzzle_source = right idle anchor + rotated (muzzle - pivot)")
	# 손에 너무 가까운 포인터는 이전 각을 유지한다.
	state.set_override({"available": true, "position": ORIGIN + Vector2(2.0, -2.0)})
	state.sample(null, null, ORIGIN, "pistol")
	_expect(is_equal_approx(float(state.get_snapshot().get("angle_degrees", 0.0)), 45.0), "pointer inside MIN_POINTER_DISTANCE keeps the previous angle")
	# 히스테리시스는 sample 을 거쳐도 산다: 45 → 13 은 right 유지, 11 은 center.
	state.set_override({"available": true, "position": ORIGIN + Vector2(tan(deg_to_rad(13.0)) * 300.0, -300.0)})
	state.sample(null, null, ORIGIN, "pistol")
	_expect(str(state.get_snapshot().get("band", "")) == "right", "13 degrees after right stays right through sample()")
	state.set_override({"available": true, "position": ORIGIN + Vector2(tan(deg_to_rad(11.0)) * 300.0, -300.0)})
	state.sample(null, null, ORIGIN, "pistol")
	_expect(str(state.get_snapshot().get("band", "")) == "center", "11 degrees after right returns to center through sample()")
	_expect(bool(snapshot.get("pointer_aim_weapon", false)), "the pistol snapshot is flagged as a pointer-aim weapon")
	# 조준형이 아닌 화기는 포인터를 따라 기울지 않는다(사용자 2026-09-24): 가운데 띠·각 0·곧게 선 총구.
	for weapon_id in ["bazooka", "bowling_trap", "suicide_drone"]:
		var held: Object = CommandoAimState.new()
		held.set_override({"available": true, "position": ORIGIN + Vector2(200.0, -200.0)})
		held.sample(null, null, ORIGIN, weapon_id)
		var locked: Dictionary = held.get_snapshot()
		_expect(bool(locked.get("available", false)), "%s keeps the pointer available" % weapon_id)
		_expect(not bool(locked.get("pointer_aim_weapon", true)), "%s is not a pointer-aim weapon" % weapon_id)
		_expect(str(locked.get("band", "")) == "center" and is_zero_approx(float(locked.get("angle_degrees", 1.0))), "%s is held upright (centre band, angle 0) with the pointer up-right" % weapon_id)
		_expect((locked.get("direction", Vector2.ZERO) as Vector2).is_equal_approx(Vector2.UP), "%s direction stays straight up" % weapon_id)
		_expect((locked.get("muzzle_source", Vector2.ZERO) as Vector2).is_equal_approx(CommandoAimAnchorTable.resolve_muzzle_source("center", weapon_id, 0.0)), "%s muzzle is the upright centre-band tip" % weapon_id)
		_expect((locked.get("pointer", Vector2.ZERO) as Vector2).is_equal_approx(ORIGIN + Vector2(200.0, -200.0)), "%s still records the pointer" % weapon_id)
		var held_context: Dictionary = _build_draw_context(locked, 0.0, {"commando_weapon_controller": FakeWeaponController.new(weapon_id)})
		_expect(str(held_context.get("commando_aim_animation", "")) == "aim_idle_center" and is_zero_approx(float(held_context.get("commando_aim_angle_degrees", 1.0))), "%s draws the upright centre pose while held" % weapon_id)
		held.sample(null, null, ORIGIN, "pistol")
		var resumed: Dictionary = held.get_snapshot()
		_expect(str(resumed.get("band", "")) == "right" and is_equal_approx(float(resumed.get("angle_degrees", 0.0)), 45.0), "switching from %s back to a pointer-aim weapon aims again on the next tick" % weapon_id)
	# 포인터 불가.
	state.set_override({"available": false})
	state.sample(null, null, ORIGIN, "ak47")
	var unavailable: Dictionary = state.get_snapshot()
	_expect(not bool(unavailable.get("available", true)), "unavailable pointer must clear available")
	_expect(unavailable.get("muzzle_source", Vector2.ONE) == Vector2.ZERO, "unavailable pointer must clear muzzle_source")
	_expect(str(unavailable.get("weapon_id", "")) == "ak47", "weapon id is recorded even without a pointer")
	# 헤드리스 = 실제 포인터 불가(오버레이 없음).
	_expect(not CommandoAimState.is_pointer_available(null), "null owner has no pointer")
	var real: Dictionary = CommandoAimState.resolve_pointer(null, null)
	_expect(not bool(real.get("available", true)), "headless resolve_pointer reports unavailable")


func _verify_anchor_table() -> void:
	for animation_id in CommandoAimAnchorTable.FRAME_ANCHORS.keys():
		var frames: Array = CommandoAimAnchorTable.FRAME_ANCHORS[animation_id]
		_expect(frames.size() == 8, "%s must author 8 frame anchors" % animation_id)
		for frame in range(frames.size()):
			var anchor: Vector2 = frames[frame]
			_expect(anchor.x > 0.0 and anchor.x < 160.0 and anchor.y > 0.0 and anchor.y < 160.0, "%s frame %d anchor must sit inside the cell" % [animation_id, frame])
	# 옆 띠 앵커는 뻗은 팔 쪽에 있다.
	_expect(CommandoAimAnchorTable.get_frame_anchor("aim_idle_left", 0).x < 70.0, "left idle anchor sits on the left arm")
	_expect(CommandoAimAnchorTable.get_frame_anchor("aim_idle_right", 0).x > 95.0, "right idle anchor sits on the right arm")
	# 가운데 띠 앵커는 머리 중심(≈82)보다 오른쪽이어야 한다 — 가슴 중앙에서 올리면 총이 정수리를 타고 올라간다.
	_expect(CommandoAimAnchorTable.get_frame_anchor("aim_idle_center", 0).x >= 95.0, "center anchor sits right of the head centre, not on the crown")
	_expect(CommandoAimAnchorTable.get_frame_anchor("missing", 0) == Vector2.ZERO, "unknown animation has no anchor")
	_expect(CommandoAimAnchorTable.get_frame_anchor("aim_idle_left", 99) == CommandoAimAnchorTable.get_frame_anchor("aim_idle_left", 7), "frame index clamps")
	_expect(CommandoAimAnchorTable.resolve_animation(false, -1, "left") == "aim_idle_left", "idle + left band")
	_expect(CommandoAimAnchorTable.resolve_animation(true, -1, "right") == "aim_walk_left_right", "walking left + right band")
	_expect(CommandoAimAnchorTable.resolve_animation(true, 1, "center") == "aim_walk_right_center", "walking right + center band")
	_expect(CommandoAimAnchorTable.resolve_animation(false, 1, "bogus") == "aim_idle_center", "unknown band falls back to center")
	_expect(CommandoAimAnchorTable.is_overlay_behind_body("center") and not CommandoAimAnchorTable.is_overlay_behind_body("left") and not CommandoAimAnchorTable.is_overlay_behind_body("right"), "only the center band draws the overlay behind the body")
	var pistol: Dictionary = CommandoAimAnchorTable.get_weapon_overlay("pistol")
	_expect(pistol.get("draw_size", Vector2.ZERO) == Vector2(14.0, 34.0) and pistol.get("pivot", Vector2.ZERO) == Vector2(7.0, 30.0) and pistol.get("muzzle", Vector2.ZERO) == Vector2(7.0, 2.0), "dan chongtong overlay dims")
	_expect(CommandoAimAnchorTable.get_weapon_overlay("unknown_weapon") == pistol, "unknown weapon falls back to the hand cannon")
	_expect(str(CommandoAimAnchorTable.get_weapon_overlay("ak47").get("texture_key", "")) == "commando_weapon_aim_yeonju_chongtong", "ak47 uses the hwangyeok yeonju chongtong overlay")
	var bazooka: Dictionary = CommandoAimAnchorTable.get_weapon_overlay("bazooka")
	_expect(str(bazooka.get("texture_key", "")) == "commando_weapon_aim_byeokryeok_wangu", "bazooka uses the painted mortar overlay")
	_expect(bazooka.get("draw_size", Vector2.ZERO) == Vector2(28.0, 50.0) and bazooka.get("pivot", Vector2.ZERO) == Vector2(14.0, 42.0) and bazooka.get("muzzle", Vector2.ZERO) == Vector2(14.0, 4.0), "bazooka fixed-anchor dimensions")
	var bowling_trap: Dictionary = CommandoAimAnchorTable.get_weapon_overlay("bowling_trap")
	_expect(str(bowling_trap.get("texture_key", "")) == "commando_weapon_aim_jillyeo_potong", "bowling trap uses the painted jar overlay")
	_expect(bowling_trap.get("draw_size", Vector2.ZERO) == Vector2(26.0, 32.0) and bowling_trap.get("pivot", Vector2.ZERO) == Vector2(13.0, 28.0) and bowling_trap.get("muzzle", Vector2.ZERO) == Vector2(13.0, 4.0), "bowling trap fixed-anchor dimensions")
	var suicide_drone: Dictionary = CommandoAimAnchorTable.get_weapon_overlay("suicide_drone")
	_expect(str(suicide_drone.get("texture_key", "")) == "commando_weapon_aim_hwajo_roe", "suicide drone uses the painted fire-bird kite overlay")
	_expect(suicide_drone.get("draw_size", Vector2.ZERO) == Vector2(44.0, 40.0) and suicide_drone.get("pivot", Vector2.ZERO) == Vector2(22.0, 36.0) and suicide_drone.get("muzzle", Vector2.ZERO) == Vector2(22.0, 3.0), "suicide drone fixed-anchor dimensions")
	# 가운데 띠 축 단축: 길이(y)만 줄고 폭(x)·텍스처는 그대로, 옆 띠는 손대지 않는다.
	var center_pistol: Dictionary = CommandoAimAnchorTable.get_weapon_overlay("pistol", "center")
	_expect(is_equal_approx(CommandoAimAnchorTable.get_band_axis_scale("center"), 0.85), "center band foreshortens the overlay axis")
	_expect(is_equal_approx(CommandoAimAnchorTable.get_band_axis_scale("left"), 1.0) and is_equal_approx(CommandoAimAnchorTable.get_band_axis_scale("right"), 1.0), "side bands keep the full overlay length")
	_expect(is_equal_approx((center_pistol.get("draw_size", Vector2.ZERO) as Vector2).y, 34.0 * 0.85), "center band shortens draw_size.y")
	_expect(is_equal_approx((center_pistol.get("draw_size", Vector2.ZERO) as Vector2).x, 14.0), "center band keeps the overlay width")
	_expect(is_equal_approx((center_pistol.get("pivot", Vector2.ZERO) as Vector2).y, 30.0 * 0.85) and is_equal_approx((center_pistol.get("muzzle", Vector2.ZERO) as Vector2).y, 2.0 * 0.85), "center band scales pivot and muzzle with the axis")
	_expect(str(center_pistol.get("texture_key", "")) == "commando_weapon_aim_dan_chongtong", "axis scaling keeps the texture key")
	_expect(CommandoAimAnchorTable.get_weapon_overlay("pistol", "left") == CommandoAimAnchorTable.get_weapon_overlay("pistol"), "an unscaled band returns the authored entry")
	# ★ 표시 = 물리: 발사 기하 총구도 같은 단축을 받는다.
	var center_muzzle: Vector2 = CommandoAimAnchorTable.resolve_muzzle_source("center", "pistol", 0.0)
	var center_anchor: Vector2 = CommandoAimAnchorTable.get_frame_anchor("aim_idle_center", 0)
	_expect(is_equal_approx(center_muzzle.y, center_anchor.y - 28.0 * 0.85), "center band muzzle_source follows the foreshortened axis")


func _base_config() -> Dictionary:
	return {
		"player_pos": Vector2(420.0, 654.0),
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"boss_pos": Vector2(330.0, 50.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
	}


func _snapshot(angle_degrees: float, band: String, pointer: Vector2, weapon_id: String = "pistol") -> Dictionary:
	return {
		"available": true,
		"angle_degrees": angle_degrees,
		"direction": CommandoAimState.direction_from_angle(angle_degrees),
		"band": band,
		"pointer": pointer,
		"origin": ORIGIN,
		"weapon_id": weapon_id,
		"muzzle_source": CommandoAimAnchorTable.resolve_muzzle_source(band, weapon_id, angle_degrees),
	}


func _spawn(weapon_id: String, config: Dictionary, profile: Dictionary) -> Dictionary:
	return CommandoFirearmOriginGeometry.build_firearm_spawn_geometry_state(
		weapon_id, config, profile, FIELD_SIZE, CELL_SIZE, FOOT_OFFSET,
		Vector2(118.0, 82.0), Vector2(134.0, 69.0), Vector2(106.0, 82.0), "pistol"
	)


func _verify_spawn_geometry_follows_pointer() -> void:
	var config: Dictionary = _base_config()
	var pointer: Vector2 = ORIGIN + Vector2(200.0, -200.0)
	config["commando_aim_snapshot"] = _snapshot(45.0, "right", pointer)
	var geometry: Dictionary = _spawn("commando_pistol", config, {"angle_offset": 0.0})
	_expect(bool(geometry.get("pointer_aimed", false)), "pistol with a live snapshot is pointer aimed")
	var muzzle_source: Vector2 = (config["commando_aim_snapshot"] as Dictionary)["muzzle_source"]
	var expected_origin: Vector2 = CommandoFirearmOriginGeometry.get_commando_fire_sheet_world_pos(config, muzzle_source, FIELD_SIZE, CELL_SIZE, FOOT_OFFSET)
	_expect((geometry.get("origin", Vector2.ZERO) as Vector2).is_equal_approx(expected_origin), "origin = muzzle_source mapped through the player rect")
	_expect((geometry.get("aim_origin", Vector2.ZERO) as Vector2).is_equal_approx(expected_origin), "aim_origin follows the muzzle")
	var direction: Vector2 = geometry.get("direction", Vector2.ZERO)
	_expect(direction.is_equal_approx(CommandoAimState.direction_from_angle(45.0)), "fire direction = pointer direction (not the boss)")
	var target: Vector2 = geometry.get("target", Vector2.ZERO)
	_expect(target.is_equal_approx(expected_origin + direction * CommandoFirearmOriginGeometry.POINTER_AIM_TARGET_DISTANCE), "target sits far along the aim direction")
	# 신기화전: 낙하 지점 = 포인터(전장 클램프).
	var support_config: Dictionary = _base_config()
	support_config["commando_aim_snapshot"] = _snapshot(-30.0, "left", Vector2(-40.0, 120.0), "fire_support")
	var support: Dictionary = _spawn("fire_support", support_config, {"kind": "support", "angle_offset": 0.0})
	_expect(bool(support.get("pointer_aimed", false)), "fire support is pointer aimed")
	_expect((support.get("target", Vector2.ONE) as Vector2).is_equal_approx(Vector2(0.0, 120.0)), "support target = pointer clamped into the field")
	# ak47 / 투망총통도 조준형.
	for weapon_id in ["ak47", "net_gun"]:
		var weapon_config: Dictionary = _base_config()
		weapon_config["commando_aim_snapshot"] = _snapshot(-45.0, "left", ORIGIN + Vector2(-200.0, -200.0), weapon_id)
		var weapon_geometry: Dictionary = _spawn(weapon_id, weapon_config, {"angle_offset": 0.0})
		_expect(bool(weapon_geometry.get("pointer_aimed", false)), "%s is pointer aimed" % weapon_id)
		_expect((weapon_geometry.get("direction", Vector2.ZERO) as Vector2).is_equal_approx(CommandoAimState.direction_from_angle(-45.0)), "%s fires along the pointer" % weapon_id)


func _verify_spawn_geometry_legacy_paths() -> void:
	var boss_target: Vector2 = CommandoFirearmOriginGeometry.get_boss_target_pos(_base_config(), FIELD_SIZE.x)
	# 스냅샷 없음 → 보스 자동 조준.
	var no_snapshot: Dictionary = _spawn("commando_pistol", _base_config(), {"angle_offset": 0.0})
	_expect(not bool(no_snapshot.get("pointer_aimed", true)), "no snapshot = legacy boss aim")
	_expect((no_snapshot.get("target", Vector2.ZERO) as Vector2).is_equal_approx(boss_target), "legacy target = boss hitbox center")
	# 스냅샷 불가 → 보스 자동 조준.
	var unavailable_config: Dictionary = _base_config()
	unavailable_config["commando_aim_snapshot"] = {"available": false, "direction": Vector2.RIGHT, "muzzle_source": Vector2(10.0, 10.0)}
	var unavailable: Dictionary = _spawn("commando_pistol", unavailable_config, {"angle_offset": 0.0})
	_expect(not bool(unavailable.get("pointer_aimed", true)), "unavailable snapshot = legacy boss aim")
	_expect((unavailable.get("target", Vector2.ZERO) as Vector2).is_equal_approx(boss_target), "unavailable snapshot keeps the boss target")
	# 벽력완구(수직 발사)·질려포통·화조뢰는 스냅샷이 있어도 옛 경로.
	var live_config: Dictionary = _base_config()
	live_config["commando_aim_snapshot"] = _snapshot(45.0, "right", ORIGIN + Vector2(200.0, -200.0), "bazooka")
	var vertical: Dictionary = _spawn("bazooka", live_config, {"vertical_launch": true, "angle_offset": 0.0})
	_expect(not bool(vertical.get("pointer_aimed", true)), "vertical launch ignores the pointer")
	_expect((vertical.get("direction", Vector2.ZERO) as Vector2).is_equal_approx(Vector2.UP), "vertical launch still fires straight up")
	# 2026-09-23: 옛 발사 시트 은퇴 → 발사구 = 가운데 띠·각 0 의 오버레이 끝(그리는 자세와 같은 자리).
	var upright_muzzle: Vector2 = CommandoAimAnchorTable.resolve_muzzle_source(CommandoAimAnchorTable.BAND_CENTER, "bazooka", 0.0)
	var upright_origin: Vector2 = CommandoFirearmOriginGeometry.get_commando_fire_sheet_world_pos(live_config, upright_muzzle, FIELD_SIZE, CELL_SIZE, FOOT_OFFSET)
	_expect((vertical.get("origin", Vector2.ZERO) as Vector2).is_equal_approx(upright_origin), "vertical launch spawns at the upright aim-overlay muzzle")
	var legacy_vertical: Dictionary = _spawn("bazooka", _base_config(), {"vertical_launch": true, "angle_offset": 0.0})
	var legacy_origin: Vector2 = CommandoFirearmOriginGeometry.get_commando_fire_sheet_world_pos(_base_config(), Vector2(134.0, 69.0), FIELD_SIZE, CELL_SIZE, FOOT_OFFSET)
	_expect((legacy_vertical.get("origin", Vector2.ZERO) as Vector2).is_equal_approx(legacy_origin), "without an aim snapshot the vertical launch keeps the legacy fire-sheet muzzle")
	var trap: Dictionary = _spawn("bowling_trap", live_config, {"kind": "trap", "angle_offset": 0.0})
	_expect(not bool(trap.get("pointer_aimed", true)), "bowling trap ignores the pointer")
	var drone: Dictionary = _spawn("suicide_drone", live_config, {"kind": "drone", "angle_offset": 0.0})
	_expect(not bool(drone.get("pointer_aimed", true)), "suicide drone ignores the pointer")
	_expect(not CommandoFirearmOriginGeometry.is_pointer_aim_weapon("bowling_trap", "pistol"), "bowling trap is not a pointer-aim weapon")
	_expect(CommandoFirearmOriginGeometry.is_pointer_aim_weapon("pistol", "pistol") and CommandoFirearmOriginGeometry.is_pointer_aim_weapon("fire_support", "pistol"), "pistol / fire support are pointer-aim weapons")
	_expect(CommandoFirearmRuntime.PISTOL_PENDING_FIRE_GEOMETRY_KEYS.has("commando_aim_snapshot"), "delayed pistol fire must refresh the aim snapshot until the shot resolves")


func _build_draw_context(snapshot: Variant, player_speed: float, extra_deps: Dictionary = {}) -> Dictionary:
	var deps: Dictionary = {
		"commando_firearm_runtime": FakeFirearmRuntime.new(),
	}
	if snapshot != null:
		deps["commando_aim_state"] = FakeAimState.new(snapshot)
	for key in extra_deps.keys():
		deps[key] = extra_deps[key]
	return BattleDrawActorContext.new().build({
		"selected_character_type": "soldier",
		"textures": _textures,
		"player_speed": player_speed,
	}, deps)


func _verify_draw_context_selects_aim_sheet() -> void:
	var idle_right: Dictionary = _build_draw_context(_snapshot(45.0, "right", ORIGIN + Vector2(200.0, -200.0)), 0.0)
	_expect(bool(idle_right.get("commando_aim_active", false)), "aim sheets loaded → aim active")
	_expect(bool(idle_right.get("commando_aim_pointer_available", false)), "pointer available flows into the draw context")
	_expect(str(idle_right.get("commando_aim_animation", "")) == "aim_idle_right", "idle + right band → aim_idle_right")
	_expect(idle_right.get("commando_aim_sheet", null) == _textures.get("commando_player_aim_idle_right_sheet"), "aim sheet texture = right idle sheet")
	_expect(is_equal_approx(float(idle_right.get("commando_aim_angle_degrees", 0.0)), 45.0), "aim angle flows into the draw context")
	_expect(idle_right.get("commando_aim_anchor", Vector2.ZERO) == CommandoAimAnchorTable.get_frame_anchor("aim_idle_right", 0), "anchor = right idle frame 0")
	_expect(idle_right.get("commando_aim_overlay_texture", null) == _textures.get("commando_weapon_aim_dan_chongtong"), "pistol overlay = dan chongtong")
	_expect(idle_right.get("commando_aim_overlay_draw_size", Vector2.ZERO) == Vector2(14.0, 34.0), "overlay draw size flows through")
	_expect(not bool(idle_right.get("commando_aim_overlay_behind", true)), "right band draws the overlay in front")
	_expect(not bool(idle_right.get("commando_pistol_fire_active", true)), "legacy pistol fire sheet stays off under aim")

	var walk_left_center: Dictionary = _build_draw_context(_snapshot(5.0, "center", ORIGIN + Vector2(10.0, -200.0)), -3.0)
	_expect(str(walk_left_center.get("commando_aim_animation", "")) == "aim_walk_left_center", "walking left + center band → aim_walk_left_center")
	_expect(walk_left_center.get("commando_aim_sheet", null) == _textures.get("commando_player_aim_walk_left_center_sheet"), "walk sheet texture = left/center")
	_expect(bool(walk_left_center.get("commando_aim_overlay_behind", false)), "center band draws the overlay behind the body")
	_expect(is_equal_approx((walk_left_center.get("commando_aim_overlay_draw_size", Vector2.ZERO) as Vector2).y, 34.0 * 0.85), "the draw context hands the renderer the foreshortened center length")

	var walk_right_left: Dictionary = _build_draw_context(_snapshot(-40.0, "left", ORIGIN + Vector2(-200.0, -200.0)), 3.0)
	_expect(str(walk_right_left.get("commando_aim_animation", "")) == "aim_walk_right_left", "walking right + left band → aim_walk_right_left")

	# 포인터 불가 → 가운데 띠, 각 0, 오버레이는 그대로(위를 향함).
	var no_pointer: Dictionary = _build_draw_context({"available": false, "band": "right", "angle_degrees": 60.0}, 0.0)
	_expect(bool(no_pointer.get("commando_aim_active", false)), "aim sheet still replaces idle without a pointer")
	_expect(not bool(no_pointer.get("commando_aim_pointer_available", true)), "pointer unavailable is reported")
	_expect(str(no_pointer.get("commando_aim_band", "")) == "center" and is_zero_approx(float(no_pointer.get("commando_aim_angle_degrees", 1.0))), "no pointer → center band, angle 0")
	# 조준 상태 모듈이 없어도(구형 deps) 가운데 띠로 선다.
	var no_state: Dictionary = _build_draw_context(null, 0.0)
	_expect(str(no_state.get("commando_aim_animation", "")) == "aim_idle_center", "missing aim state → center idle")

	# 무기별 오버레이: ak47 은 환격전 연주총통 텍스처.
	var ak_context: Dictionary = _build_draw_context(_snapshot(0.0, "center", ORIGIN + Vector2(0.0, -200.0), "ak47"), 0.0, {"commando_weapon_controller": FakeWeaponController.new("ak47")})
	_expect(ak_context.get("commando_aim_overlay_texture", null) == _textures.get("commando_weapon_aim_yeonju_chongtong"), "ak47 overlay = yeonju chongtong sprite")

	# 조준 시트를 빼면(옛 텍스처 세트) 조준이 서지 않는다.
	var legacy_textures: Dictionary = _textures.duplicate()
	for key in AIM_SHEET_KEYS:
		legacy_textures.erase(key)
	var legacy: Dictionary = BattleDrawActorContext.new().build({
		"selected_character_type": "soldier",
		"textures": legacy_textures,
		"player_speed": 0.0,
	}, {"commando_firearm_runtime": FakeFirearmRuntime.new(), "commando_aim_state": FakeAimState.new(_snapshot(45.0, "right", ORIGIN))})
	_expect(not bool(legacy.get("commando_aim_active", false)) and not legacy.has("commando_aim_sheet"), "without aim sheets the legacy idle/walk path stays (no aim keys merged)")


# 2026-09-23: 벽력완구 발사·질려포통 설치·화조뢰 조종의 옛 몸 시트(은퇴한 옛 캐릭터)를 쓰지 않는다.
func _verify_retired_weapon_sheets() -> void:
	var snapshot: Dictionary = _snapshot(45.0, "right", ORIGIN + Vector2(200.0, -200.0), "bazooka")
	var bazooka_fire := {"active": true, "weapon_id": "bazooka", "timer_frames": 20.0, "timer_max_frames": 40.0, "frame_count": 8}
	var bazooka: Dictionary = _build_draw_context(snapshot, 0.0, {
		"commando_weapon_controller": FakeWeaponController.new("bazooka"),
		"commando_firearm_runtime": FakeFirearmRuntime.new(bazooka_fire),
	})
	_expect(not bool(bazooka.get("commando_weapon_fire_active", true)), "bazooka fire must not draw the legacy full-body fire sheet")
	_expect(bool(bazooka.get("commando_aim_active", false)), "bazooka fire keeps the painted aim body")
	_expect(str(bazooka.get("commando_aim_band", "")) == "center" and is_zero_approx(float(bazooka.get("commando_aim_angle_degrees", 1.0))), "vertical launch stands in the centre band at angle 0")
	_expect(is_equal_approx(float(bazooka.get("commando_aim_recoil_px", 0.0)), 2.5), "vertical launch recoil follows the fire window")
	var bazooka_key := str((CommandoAimAnchorTable.WEAPON_OVERLAYS["bazooka"] as Dictionary)["texture_key"])
	_expect(bazooka.get("commando_aim_overlay_texture", null) == _textures.get(bazooka_key), "bazooka fire draws its weapon overlay")
	for weapon_id in ["bowling_trap", "suicide_drone"]:
		var release := {"active": true, "weapon_id": weapon_id, "timer_frames": 10.0, "timer_max_frames": 20.0, "frame_count": 8}
		var released: Dictionary = _build_draw_context(_snapshot(-30.0, "left", ORIGIN + Vector2(-200.0, -200.0), weapon_id), 0.0, {
			"commando_weapon_controller": FakeWeaponController.new(weapon_id),
			"commando_firearm_runtime": FakeFirearmRuntime.new(release),
		})
		_expect(not bool(released.get("commando_weapon_fire_active", true)), "%s must not draw the legacy full-body sheet" % weapon_id)
		_expect(bool(released.get("commando_aim_active", false)), "%s keeps the painted aim body" % weapon_id)
		_expect(released.get("commando_aim_overlay_texture", "missing") == null, "%s leaves the hands during its window (no overlay)" % weapon_id)
		var idle: Dictionary = _build_draw_context(_snapshot(-30.0, "left", ORIGIN + Vector2(-200.0, -200.0), weapon_id), 0.0, {
			"commando_weapon_controller": FakeWeaponController.new(weapon_id),
		})
		_expect(idle.get("commando_aim_overlay_texture", null) is Texture2D, "%s is held again outside its window" % weapon_id)
	# 조준 시트가 없는 옛 텍스처 세트에서는 옛 발사 시트가 폴백으로 남는다.
	var legacy_textures: Dictionary = _textures.duplicate()
	for key in AIM_SHEET_KEYS:
		legacy_textures.erase(key)
	var legacy: Dictionary = BattleDrawActorContext.new().build({
		"selected_character_type": "soldier",
		"textures": legacy_textures,
		"player_speed": 0.0,
	}, {"commando_firearm_runtime": FakeFirearmRuntime.new(bazooka_fire), "commando_weapon_controller": FakeWeaponController.new("bazooka")})
	_expect(bool(legacy.get("commando_weapon_fire_active", false)), "without aim sheets the legacy fire sheet remains the fallback")


func _verify_renderer_aim_branch() -> void:
	var renderer: Object = Stage1PlayerSpriteRenderer.new()
	var aim_sheet: Texture2D = _textures.get("commando_player_aim_idle_right_sheet")
	var idle_sheet: Texture2D = _textures.get("commando_player_idle_sheet")
	var dash_sheet: Texture2D = _textures.get("commando_player_dash_right_sheet")
	var context: Dictionary = {
		"selected_character_type": "soldier",
		"player_speed": 0.0,
		"player_walk_direction": 1,
		"commando_aim_active": true,
		"commando_aim_sheet": aim_sheet,
		"commando_aim_frame": 5,
		"commando_aim_anchor": Vector2(104.0, 82.0),
		"commando_aim_overlay_texture": _textures.get("commando_weapon_aim_hand_cannon"),
		"commando_aim_overlay_draw_size": Vector2(12.0, 34.0),
		"commando_aim_overlay_pivot": Vector2(6.0, 31.0),
		"commando_aim_angle_degrees": 45.0,
		"player_idle_sprite_texture": idle_sheet,
		"player_idle_frame": 0,
		"player_idle_frame_count": 8,
		"player_idle_grid_cols": 4,
		"player_idle_grid_rows": 2,
		"player_walk_left_texture": idle_sheet,
		"player_walk_right_texture": idle_sheet,
		"player_sprite_frame": 0,
		"has_player_directional_dash_sheet": true,
		"player_dash_left_texture": dash_sheet,
		"player_dash_right_texture": dash_sheet,
		"player_directional_dash_frame_count": 8,
		"player_directional_dash_grid_cols": 4,
		"player_directional_dash_cell_width": 160.0,
		"player_directional_dash_cell_height": 160.0,
		"dash_active": false,
		"dash_direction": 1.0,
		"dash_elapsed_frames": 0.0,
		"dash_timer": 0.0,
		"dash_recovering": false,
	}
	var rect := Rect2(Vector2(500.0, 600.0), Vector2(160.0, 160.0))
	var resolved: Dictionary = renderer.resolve_current_sprite(context, rect, false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved.get("texture", null) == aim_sheet, "aim active + idle → the aim sheet replaces the idle sheet")
	_expect(resolved.get("region", Rect2()) == Rect2(160.0, 160.0, 160.0, 160.0), "aim frame 5 = cell (1,1)")
	# 걷는 중에도 조준 시트(걷기 시트 아님).
	var walking: Dictionary = context.duplicate()
	walking["player_speed"] = 3.0
	var resolved_walk: Dictionary = renderer.resolve_current_sprite(walking, rect, true, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved_walk.get("texture", null) == aim_sheet, "aim active + walking → still the aim sheet (context already picked the walk band sheet)")
	# 활주가 이긴다.
	var dashing: Dictionary = context.duplicate()
	dashing["dash_active"] = true
	dashing["player_speed"] = 8.0
	dashing["dash_timer"] = 0.2
	var resolved_dash: Dictionary = renderer.resolve_current_sprite(dashing, rect, true, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved_dash.get("texture", null) == dash_sheet, "dash active → the sprint sheet wins over the aim sheet")
	# 조준 비활성이면 옛 대기.
	var inactive: Dictionary = context.duplicate()
	inactive["commando_aim_active"] = false
	var resolved_idle: Dictionary = renderer.resolve_current_sprite(inactive, rect, false, Vector2(500.0, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved_idle.get("texture", null) == idle_sheet, "aim inactive → idle sheet")


func _verify_overlay_quad() -> void:
	var points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var rect := Rect2(Vector2(500.0, 600.0), Vector2(160.0, 160.0))
	var anchor := Vector2(104.0, 82.0)
	var context: Dictionary = {
		"commando_aim_anchor": anchor,
		"commando_aim_overlay_draw_size": Vector2(12.0, 34.0),
		"commando_aim_overlay_pivot": Vector2(6.0, 31.0),
		"commando_aim_angle_degrees": 0.0,
		"commando_aim_recoil_px": 0.0,
	}
	_expect(Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad(context, rect, points), "quad fills for a valid context")
	var anchor_world: Vector2 = rect.position + anchor
	_expect(points[0].is_equal_approx(anchor_world - Vector2(6.0, 31.0)), "angle 0: top-left = anchor - pivot")
	_expect(points[1].is_equal_approx(points[0] + Vector2(12.0, 0.0)) and points[3].is_equal_approx(points[0] + Vector2(0.0, 34.0)), "angle 0: axis-aligned 12x34 quad")
	var muzzle_world: Vector2 = points[0] + Vector2(6.0, 1.0)
	_expect(muzzle_world.is_equal_approx(anchor_world + Vector2(0.0, -30.0)), "angle 0: muzzle sits 30px straight above the grip")
	# 45도: 피벗은 그대로 앵커, 총구는 조준 방향으로 30px.
	context["commando_aim_angle_degrees"] = 45.0
	Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad(context, rect, points)
	var axis_x: Vector2 = (points[1] - points[0]) / 12.0
	var axis_y: Vector2 = (points[3] - points[0]) / 34.0
	_expect(axis_x.is_equal_approx(Vector2(cos(PI / 4.0), sin(PI / 4.0))) and axis_y.is_equal_approx(Vector2(-sin(PI / 4.0), cos(PI / 4.0))), "angle 45: quad axes are rotated by +45")
	var pivot_world: Vector2 = points[0] + axis_x * 6.0 + axis_y * 31.0
	_expect(pivot_world.is_equal_approx(anchor_world), "angle 45: the grip stays on the anchor")
	var muzzle_45: Vector2 = points[0] + axis_x * 6.0 + axis_y * 1.0
	_expect((muzzle_45 - anchor_world).is_equal_approx(CommandoAimState.direction_from_angle(45.0) * 30.0), "angle 45: muzzle lies 30px along the aim direction")
	# 반동: 총구 반대 방향(+axis_y)으로 밀린다.
	context["commando_aim_recoil_px"] = 5.0
	Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad(context, rect, points)
	var recoiled_pivot: Vector2 = points[0] + axis_x * 6.0 + axis_y * 31.0
	_expect((recoiled_pivot - anchor_world).is_equal_approx(axis_y * 5.0), "recoil shifts the whole overlay 5px against the muzzle")
	# rect 배율 추종(패들 1.25배).
	context["commando_aim_recoil_px"] = 0.0
	context["commando_aim_angle_degrees"] = 0.0
	var scaled := Rect2(Vector2(500.0, 600.0), Vector2(200.0, 200.0))
	Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad(context, scaled, points)
	_expect(points[0].is_equal_approx(scaled.position + anchor * 1.25 - Vector2(6.0, 31.0) * 1.25), "scaled rect scales anchor and pivot")
	_expect((points[1] - points[0]).is_equal_approx(Vector2(15.0, 0.0)) and (points[3] - points[0]).is_equal_approx(Vector2(0.0, 42.5)), "scaled rect scales the draw size")
	# 앵커 없음 / 크기 0 → 그리지 않는다.
	_expect(not Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad({"commando_aim_anchor": Vector2.ZERO, "commando_aim_overlay_draw_size": Vector2(12.0, 34.0)}, rect, points), "no anchor → no quad")
	_expect(not Stage1PlayerSpriteRenderer.fill_commando_aim_overlay_quad({"commando_aim_anchor": anchor, "commando_aim_overlay_draw_size": Vector2.ZERO}, rect, points), "zero size → no quad")


func _verify_dash_contract() -> void:
	var renderer: Object = Stage1PlayerSpriteRenderer.new()
	var contract: Dictionary = renderer.call("_get_dash_sequence_contract", {"selected_character_type": "soldier"})
	_expect(int(contract.get("start", -1)) == 0 and int(contract.get("hold", -1)) == 7 and is_equal_approx(float(contract.get("hold_start", 0.0)), 0.55), "soldier dash contract = {0, 7, 0.55}")
	_expect(bool(renderer.call("_character_has_dash_hold_sequence", {"selected_character_type": "soldier"}, 7)), "soldier has a dash hold sequence")
	_expect(not bool(renderer.call("_character_has_dash_hold_sequence", {"selected_character_type": "soldier"}, 3)), "a 4-frame sheet has no hold sequence")


func _verify_wiring() -> void:
	var spec: Dictionary = GameplayActorModuleCatalog.new().get_spec("commando_aim_state")
	_expect(str(spec.get("path", "")) == "res://scripts/characters/commando_aim_state.gd", "actor module catalog registers commando_aim_state")
	var registry := FakeRegistry.new()
	var deps: Dictionary = PlayerControlDepsBuilder.new().build_deps(registry, "soldier")
	_expect(deps.get("commando_aim_state", null) == registry.instances["commando_aim_state"], "control deps expose commando_aim_state for the soldier")
	var smasher_deps: Dictionary = PlayerControlDepsBuilder.new().build_deps(registry, "smasher")
	_expect(smasher_deps.get("commando_aim_state", null) == null, "non-commando characters get no aim state")
	var driver_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_scene_actor_update_driver.gd")
	var sample_index: int = driver_source.find("_sample_commando_aim(owner, registry, config, player_control_deps)")
	var controller_index: int = driver_source.find("var result: Dictionary = controller.update(")
	_expect(sample_index >= 0 and controller_index > sample_index, "the update driver samples the aim before the player controller runs")
	_expect(driver_source.find('config["commando_aim_snapshot"] = aim_state.get_snapshot()') >= 0, "the update driver publishes the snapshot into config")


class FakeRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func _init() -> void:
		for key in ["commando_aim_state", "smasher_input_reader", "viper_input_reader", "player_movement_state", "runtime_perk_state", "commando_firearm_runtime", "commando_weapon_controller"]:
			instances[key] = RefCounted.new()

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


class FakeAimState:
	extends RefCounted
	var _snapshot: Dictionary

	func _init(snapshot: Dictionary) -> void:
		_snapshot = snapshot.duplicate(true)

	func get_snapshot() -> Dictionary:
		return _snapshot


class FakeWeaponController:
	extends RefCounted
	var current_weapon_id: String = "pistol"

	func _init(weapon_id: String) -> void:
		current_weapon_id = weapon_id


class FakeFirearmRuntime:
	extends RefCounted
	var _weapon_fire_sheet_state: Dictionary = {}

	func _init(weapon_fire_sheet_state: Dictionary = {}) -> void:
		_weapon_fire_sheet_state = weapon_fire_sheet_state

	func get_actor_draw_context() -> Dictionary:
		return {
			"commando_firearm_weapon_fire_sheet_state": _weapon_fire_sheet_state,
			"commando_firearm_projectiles": [],
			"commando_firearm_muzzle_flashes": [],
			"commando_firearm_impact_flashes": [],
			"commando_firearm_lingering_effects": [],
			"commando_firearm_shell_casings": [],
			"commando_firearm_pistol_feedbacks": [],
			"commando_firearm_pistol_state": {
				"fire_delay_frames": 0.0,
				"fire_delay_max_frames": 24.0,
				"post_fire_animation_frames": 0.0,
				"post_fire_animation_max_frames": 18.0,
			},
			"commando_firearm_slingshot_state": {},
			"commando_firearm_ak47_state": {},
			"commando_firearm_bazooka_state": {},
			"commando_firearm_net_gun_state": {},
			"commando_firearm_bowling_trap_state": {},
			"commando_firearm_suicide_drone_state": {},
			"commando_firearm_support_calls": [],
			"commando_firearm_bowling_traps": [],
		}
