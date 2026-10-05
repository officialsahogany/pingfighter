extends SceneTree

# 호란 화기 배치 5 현장 그림 씰(2026-09-24): 화조뢰 = 발톱에 비격진천뢰를 쥔 불새 시트, 신기화전 = 비차가 떨어뜨리는
# 비격진천뢰 2발, 벽력완구 탄 = 같은 비격진천뢰. 자세 계산(칸·좌우·기울기·심지 방향·낙하 그림자), 런타임 표현 상태
# (facing·flap_phase), 투하 지점 상수와 해석기의 lockstep, 프리웜 일정을 잠근다. 픽셀은 실창 QA 가 본다.

const Assets := preload("res://scripts/stages/stage1/stage1_commando_firearm_assets.gd")
const Renderer := preload("res://scripts/stages/stage1/stage1_commando_firearm_renderer.gd")
const DroneState := preload("res://scripts/characters/commando_firearm_suicide_drone_state.gd")
const SupportProjectileResolver := preload("res://scripts/characters/commando_firearm_support_projectile_resolver.gd")
const BowlingTrapGeometry := preload("res://scripts/characters/commando_firearm_bowling_trap_geometry.gd")

const FIREBIRD_PATH := "res://assets/sprites/effects/commando_suicide_drone_field_firebird_sheet_hwangyeok_v1.png"
const BICHA_PATH := "res://assets/sprites/effects/commando_fire_support_bicha_hwangyeok_v1.png"
const SHELL_PATH := "res://assets/sprites/effects/commando_bigyeok_jincheonroe_shell_hwangyeok_v1.png"

var _failures: Array[String] = []


func _init() -> void:
	_verify_assets_and_paths()
	_verify_prewarm_loads_firebird_and_shell()
	_verify_drone_presentation_state()
	_verify_drone_field_pose()
	_verify_bigyeok_shell_pose()
	_verify_support_shell_drop_shadow()
	_verify_release_offset_matches_resolver()
	_verify_identity_labels()
	_verify_bowling_trap_pot_placement()
	if _failures.is_empty():
		print("commando_hwangyeok_field_art_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_assets_and_paths() -> void:
	# GRT-004: 매 프레임 그리는 경로는 실제 파일이 있어야 한다(없으면 매 프레임 재조회).
	for path in [FIREBIRD_PATH, BICHA_PATH, SHELL_PATH]:
		_expect(FileAccess.file_exists(path), "%s should exist" % path)
		_expect(FileAccess.file_exists(path + ".import"), "%s.import should exist" % path)
	_expect(Assets.SUICIDE_DRONE_FIELD_SHEET_PATH == FIREBIRD_PATH, "화조뢰 field sheet constant should point at the firebird sheet")
	_expect(Assets.SUPPORT_AIRCRAFT_TEXTURE_PATH == BICHA_PATH, "fire-support aircraft should be the 비차")
	_expect(Assets.BIGYEOK_SHELL_TEXTURE_PATH == SHELL_PATH, "비격진천뢰 constant should point at the shell")
	_expect(Assets.SUPPORT_BOMB_TEXTURE_PATH == SHELL_PATH, "신기화전 포탄 should share the 비격진천뢰 shell")
	var sheet: Texture2D = Assets.load_suicide_drone_field_sheet_texture()
	_expect(sheet != null and sheet.get_size() == Vector2(1024.0, 1024.0), "firebird sheet should load at 1024x1024")
	var shell: Texture2D = Assets.load_support_bomb_texture()
	_expect(shell != null and shell.get_size() == Vector2(256.0, 256.0), "비격진천뢰 shell should load at 256x256")
	var aircraft: Texture2D = Assets.load_support_aircraft_texture()
	_expect(aircraft != null and aircraft.get_size() == Vector2(1024.0, 512.0), "비차 should load at 1024x512")
	_expect(Assets.SUICIDE_DRONE_FIELD_SHEET_COLS * Assets.SUICIDE_DRONE_FIELD_SHEET_ROWS == Assets.SUICIDE_DRONE_FIELD_SHEET_FRAME_COUNT, "firebird grid should hold every frame")


func _verify_prewarm_loads_firebird_and_shell() -> void:
	# 프리웜 일정이 불새·포탄을 실제로 싣는다(첫 그리기 프레임의 동기 로드 금지).
	Renderer.suicide_drone_field_sheet_texture = null
	Renderer.support_bomb_texture = null
	Renderer.reset_prewarm_cache_for_test()
	# Bitmap chunks wait on worker reads, so the guard is wall time, not a call count.
	var deadline := Time.get_ticks_msec() + 20000
	while not Renderer.prewarm_assets_step() and Time.get_ticks_msec() < deadline:
		pass
	_expect(Time.get_ticks_msec() < deadline, "renderer prewarm should finish")
	_expect(Renderer.suicide_drone_field_sheet_texture != null, "renderer prewarm should load the firebird sheet")
	_expect(Renderer.support_bomb_texture != null and Renderer.support_bomb_texture.resource_path == SHELL_PATH, "renderer prewarm should load the shared 비격진천뢰 shell")


func _verify_drone_presentation_state() -> void:
	var profile := {"life_frames": 3600.0, "max_speed": 14.0, "acceleration": 1.2, "radius": 24.0}
	var left_launch: Dictionary = DroneState.build_projectile(profile, Vector2(400.0, 600.0), Vector2(200.0, 300.0), 1, Vector2(400.0, 600.0), Vector2(48.0, 48.0), 14.0, 1.2, 3600.0, 6.0, 18.0)
	_expect(float(left_launch.get("facing", 0.0)) < 0.0, "a drone launched toward the left should start facing left")
	var drone: Dictionary = DroneState.build_projectile(profile, Vector2(400.0, 600.0), Vector2(500.0, 300.0), 2, Vector2(400.0, 600.0), Vector2(48.0, 48.0), 14.0, 1.2, 3600.0, 6.0, 18.0)
	_expect(float(drone.get("facing", 0.0)) > 0.0, "a drone launched toward the right should start facing right")
	_expect(is_zero_approx(float(drone.get("flap_phase", -1.0))), "flap phase should start at zero")
	for i in range(4):
		drone = DroneState.apply_input(drone, Vector2(-1.0, 0.0), 1.2, 14.0, 18.0, 2.0)
	_expect(float(drone.get("facing", 0.0)) < 0.0, "steering left should turn the firebird left")
	for i in range(60):
		drone = DroneState.apply_input(drone, Vector2.ZERO, 1.2, 14.0, 18.0, 2.0)
	var velocity: Vector2 = drone.get("velocity", Vector2.ONE)
	_expect(absf(velocity.x) < 0.8, "coasting should bleed the horizontal speed below the turn threshold")
	_expect(float(drone.get("facing", 0.0)) < 0.0, "a hovering firebird should keep its last facing")
	drone = DroneState.apply_input(drone, Vector2(0.0, -1.0), 1.2, 14.0, 18.0, 2.0)
	_expect(float(drone.get("facing", 0.0)) < 0.0, "pure vertical steering should not flip the firebird")
	var hover := drone.duplicate(true)
	hover["velocity"] = Vector2.ZERO
	hover["speed"] = 0.0
	hover["flap_phase"] = 0.0
	var advanced: Dictionary = DroneState.advance_active_projectile(hover, 1.0, Vector2(760.0, 750.0), Vector2(48.0, 48.0), 18.0)
	_expect(is_equal_approx(float(advanced.get("flap_phase", 0.0)), 14.0 / 60.0), "a hovering firebird should flap at 14 frames per second")
	var dash := drone.duplicate(true)
	dash["velocity"] = Vector2(14.0, 0.0)
	dash["speed"] = 14.0
	dash["flap_phase"] = 0.0
	var dashed: Dictionary = DroneState.advance_active_projectile(dash, 1.0, Vector2(760.0, 750.0), Vector2(48.0, 48.0), 18.0)
	_expect(is_equal_approx(float(dashed.get("flap_phase", 0.0)), 14.0 / 60.0 * 1.6), "a firebird at top speed should flap 60% faster")
	var wrap := drone.duplicate(true)
	wrap["flap_phase"] = 15.9
	var wrapped: Dictionary = DroneState.advance_active_projectile(wrap, 1.0, Vector2(760.0, 750.0), Vector2(48.0, 48.0), 18.0)
	_expect(float(wrapped.get("flap_phase", 99.0)) < 16.0, "flap phase should wrap inside the sixteen-frame sheet")


func _verify_drone_field_pose() -> void:
	var level: Dictionary = Renderer.resolve_drone_field_pose({"velocity": Vector2(10.0, 0.0), "facing": 1.0, "max_speed": 14.0, "flap_phase": 5.7})
	_expect(int(level.get("frame", -1)) == 5, "flap phase 5.7 should show frame 5")
	_expect(level.get("uv_rect", Rect2()) == Rect2(0.25, 0.25, 0.25, 0.25), "frame 5 should sample the second cell of the second row")
	_expect(not bool(level.get("flip_h", true)), "a right-facing firebird should not be mirrored")
	_expect(is_zero_approx(float(level.get("tilt", 1.0))), "level flight should not tilt")
	var left: Dictionary = Renderer.resolve_drone_field_pose({"velocity": Vector2(-10.0, 0.0), "facing": -1.0, "max_speed": 14.0, "flap_phase": 0.0})
	_expect(bool(left.get("flip_h", false)), "a left-facing firebird should be mirrored")
	var climb_right: Dictionary = Renderer.resolve_drone_field_pose({"velocity": Vector2(0.0, -14.0), "facing": 1.0, "max_speed": 14.0})
	_expect(is_equal_approx(float(climb_right.get("tilt", 0.0)), -PI / 6.0), "climbing to the right should lift the beak 30 degrees (counter-clockwise)")
	var climb_left: Dictionary = Renderer.resolve_drone_field_pose({"velocity": Vector2(0.0, -14.0), "facing": -1.0, "max_speed": 14.0})
	_expect(is_equal_approx(float(climb_left.get("tilt", 0.0)), PI / 6.0), "climbing to the left should lift the mirrored beak (clockwise)")
	var overspeed: Dictionary = Renderer.resolve_drone_field_pose({"velocity": Vector2(0.0, 40.0), "facing": 1.0, "max_speed": 14.0})
	_expect(is_equal_approx(float(overspeed.get("tilt", 0.0)), PI / 6.0), "tilt should clamp at 30 degrees")
	var last: Dictionary = Renderer.resolve_drone_field_pose({"flap_phase": 15.99})
	_expect(int(last.get("frame", -1)) == 15 and last.get("uv_rect", Rect2()) == Rect2(0.75, 0.75, 0.25, 0.25), "frame 15 should sample the last cell")
	var wrapped: Dictionary = Renderer.resolve_drone_field_pose({"flap_phase": 16.4})
	_expect(int(wrapped.get("frame", -1)) == 0, "a phase past the sheet should wrap to frame 0")


func _verify_bigyeok_shell_pose() -> void:
	var pos := Vector2(300.0, 300.0)
	var up: Dictionary = Renderer.resolve_bigyeok_shell_pose(pos, Vector2(0.0, -1.0), 22.0)
	var fuse_up: Vector2 = up.get("fuse_tip", pos)
	_expect(fuse_up.y > pos.y + 8.0 and absf(fuse_up.x - pos.x) < 0.01, "a shell flying up should trail its fuse below the ball")
	_expect(is_equal_approx(float(up.get("quad_size", 0.0)), 22.0 * 256.0 / 170.0), "the 170px sphere should scale to the requested diameter")
	var center_up: Vector2 = up.get("quad_center", pos)
	_expect(center_up.y > pos.y, "the image centre sits on the fuse side of the sphere centre")
	var right: Dictionary = Renderer.resolve_bigyeok_shell_pose(pos, Vector2(1.0, 0.0), 26.0)
	var fuse_right: Vector2 = right.get("fuse_tip", pos)
	_expect(fuse_right.x < pos.x - 8.0 and absf(fuse_right.y - pos.y) < 0.01, "a shell flying right should trail its fuse to the left")


func _verify_support_shell_drop_shadow() -> void:
	var altitude: float = Renderer.SUPPORT_AIRCRAFT_SHADOW_OFFSET.y - Renderer.SUPPORT_SHELL_RELEASE_OFFSET
	_expect(altitude > 20.0, "the released shell should start clearly above its shadow")
	var release: Dictionary = Renderer.resolve_support_shell_drop_shadow({"support_flight_frames": 90.0, "max_life_frames": 102.0, "life_frames": 102.0})
	_expect(is_zero_approx(float(release.get("progress", 1.0))), "a freshly released shell has no flight progress")
	_expect(is_equal_approx((release.get("shadow_offset", Vector2.ZERO) as Vector2).y, altitude), "the shadow starts under the 비차 shadow")
	var midway: Dictionary = Renderer.resolve_support_shell_drop_shadow({"support_flight_frames": 90.0, "max_life_frames": 102.0, "life_frames": 57.0})
	_expect(is_equal_approx((midway.get("shadow_offset", Vector2.ZERO) as Vector2).y, altitude * 0.5), "halfway through the flight the shadow is halfway in")
	var impact: Dictionary = Renderer.resolve_support_shell_drop_shadow({"support_flight_frames": 90.0, "max_life_frames": 102.0, "life_frames": 12.0})
	_expect(is_zero_approx((impact.get("shadow_offset", Vector2.ONE) as Vector2).y), "the shell meets its shadow when it reaches the wall")


func _verify_release_offset_matches_resolver() -> void:
	var aircraft_pos := Vector2(300.0, 320.0)
	var projectile: Dictionary = SupportProjectileResolver.build_projectile(
		Vector2(380.0, 22.0), {}, "fire_support", 1, 1, 0, 760.0, 750.0, 320.0, 0.0, 0.0, 0.0,
		aircraft_pos, 22.0, 90.0, 150.0, "opponent_wall"
	)
	var start: Vector2 = projectile.get("pos", Vector2.ZERO)
	_expect(is_equal_approx(start.y - aircraft_pos.y, Renderer.SUPPORT_SHELL_RELEASE_OFFSET), "renderer release offset should match where the resolver launches the shell")
	_expect(is_equal_approx(float(projectile.get("support_flight_frames", 0.0)), 90.0), "the resolver should expose the flight frames the drop shadow reads")


func _verify_identity_labels() -> void:
	var renderer: Object = Renderer.new()
	var report: Dictionary = renderer.build_visual_identity_report({
		"commando_firearm_projectiles": [
			{"weapon_id": "bazooka", "kind": "rocket"},
			{"weapon_id": "fire_support", "kind": "support"},
			{"weapon_id": "suicide_drone", "kind": "drone"},
		],
		"commando_firearm_support_calls": [{"aircraft_active": true}],
	})
	var layers: Array = report.get("layers", [])
	for layer in ["bazooka:bigyeok_shell_fuse_smoke", "fire_support:bigyeok_shell_drop", "suicide_drone:firebird_bomb_carrier", "fire_support:aircraft_hanji_wind"]:
		_expect(layers.has(layer), "visual identity report should expose %s" % layer)
	for stale in ["suicide_drone:manual_drone_rotor", "bazooka:accelerating_rocket_smoke", "fire_support:aircraft_motion_trails"]:
		_expect(not layers.has(stale), "visual identity report should not keep the retired %s label" % stale)


func _verify_bowling_trap_pot_placement() -> void:
	# 사용자 2026-09-24 "질려포통이 너무 아래에 있어서 하단이 안보임": 기본 설치 자리(y 740)에서 단지 바닥이 필드(750) 안에
	# 서야 하고, 설치·포획·발사 세 그림의 단지가 같은 크기·같은 바닥선이어야 한다(상태가 바뀔 때 튀지 않게).
	var install_pos: Vector2 = BowlingTrapGeometry.get_install_pos(
		{"player_pos": Vector2(302.5, 700.0), "paddle_width": 155.0, "paddle_height": 50.0}, 760.0, 750.0, 60.0, 20.0, 0.6
	)
	_expect(is_equal_approx(install_pos.y, 740.0), "default install position should sit 10px above the field floor (got %s)" % install_pos)
	for entry in [
		{"name": "installed", "pot": Renderer.BOWLING_TRAP_INSTALLED_POT, "content_bottom": 474.0},
		{"name": "capture", "pot": Renderer.BOWLING_TRAP_CAPTURE_POT, "content_bottom": 488.0},
		{"name": "launch", "pot": Renderer.BOWLING_TRAP_LAUNCH_POT, "content_bottom": 479.0},
	]:
		var pot: Dictionary = entry["pot"]
		var rect: Rect2 = Renderer.resolve_bowling_trap_pot_rect(install_pos, pot)
		var cell_to_world: float = rect.size.y / Renderer.BOWLING_TRAP_SPRITE_CELL
		var ground_y: float = rect.position.y + float(pot["ground"]) * cell_to_world
		_expect(is_equal_approx(ground_y, install_pos.y), "%s pot should stand on the install position (ground %.2f)" % [entry["name"], ground_y])
		var content_bottom: float = rect.position.y + float(entry["content_bottom"]) * cell_to_world
		_expect(content_bottom <= 750.0, "%s pot should not run below the field floor (bottom %.2f)" % [entry["name"], content_bottom])
		_expect(is_equal_approx(rect.get_center().x, install_pos.x), "%s pot should be centred on the trap" % entry["name"])
	_verify_bowling_trap_pot_constants_match_art()


# 크기 맞춤은 상수의 배 폭·바닥선이 실제 원화와 같을 때만 의미가 있다(상수끼리 비교는 항상 참이다).
# 원본 PNG 첫 칸에서 단지 배 폭(가장 넓은 짙은 갈색 행)과 바닥선(마지막 불투명 행)을 재어 상수와 대조한다.
func _verify_bowling_trap_pot_constants_match_art() -> void:
	for entry in [
		{"name": "installed", "path": Assets.BOWLING_TRAP_INSTALLED_TEXTURE_PATH, "pot": Renderer.BOWLING_TRAP_INSTALLED_POT},
		{"name": "capture", "path": Assets.BOWLING_TRAP_CAPTURE_SHEET_PATH, "pot": Renderer.BOWLING_TRAP_CAPTURE_POT},
		{"name": "launch", "path": Assets.BOWLING_TRAP_LAUNCH_SHEET_PATH, "pot": Renderer.BOWLING_TRAP_LAUNCH_POT},
	]:
		var image := Image.load_from_file(ProjectSettings.globalize_path(str(entry["path"])))
		if image == null or image.is_empty():
			_expect(false, "%s art should load from %s" % [entry["name"], entry["path"]])
			continue
		image.convert(Image.FORMAT_RGBA8)
		var cell := image.get_region(Rect2i(0, 0, 512, 512))
		var widest := 0
		var last_opaque_row := -1
		for y in range(200, 512):
			var left := -1
			var right := -1
			for x in range(512):
				var c := cell.get_pixel(x, y)
				if c.a > 0.03:
					last_opaque_row = y
				if y <= 500 and y % 2 == 0 and c.a > 0.78 and c.r < 0.59 and c.r > c.b:
					if left < 0:
						left = x
					right = x
			if left >= 0:
				widest = maxi(widest, right - left)
		var pot: Dictionary = entry["pot"]
		_expect(absf(float(widest) - float(pot["belly"])) <= 6.0, "%s pot belly constant %.0f should match the art (%d)" % [entry["name"], float(pot["belly"]), widest])
		_expect(absf(float(last_opaque_row + 1) - float(pot["ground"])) <= 6.0, "%s pot ground constant %.0f should match the art (%d)" % [entry["name"], float(pot["ground"]), last_opaque_row + 1])


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
