extends SceneTree

# 호란 화기 배치 5 현장 그림 실창 QA (2026-09-24). 프로덕션 Stage1CommandoFirearmRenderer.draw 를 760x750 실창 Vulkan 에서
# 합성 상태로 그려 픽셀로 판정한다: 불새(좌우·오르내림·날갯짓), 벽력완구 비격진천뢰(심지 불티가 뒤로 끌림),
# 비차 몸통이 투하 포탄을 덮는 그리기 순서, 포탄 낙하 그림자, 제트 비행운(푸른 선) 퇴장.
# Env: HORAN_FIELD_ART_QA_OUTPUT = 절대 출력 경로.

const Renderer := preload("res://scripts/stages/stage1/stage1_commando_firearm_renderer.gd")

const VIEW := Vector2i(760, 750)
const BACKGROUND := Color(0.45, 0.47, 0.48)
const BIRD_BOX := 48
# 비차 앞날개의 불투명 한지 자리(원화 642,144 → 비차 중심 기준 전장 오프셋, 굴림 0).
const BICHA_WING_OFFSET := Vector2(24.3, -20.9)


class Probe:
	extends Node2D

	var renderer: Object = Renderer.new()
	var context: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW)), BACKGROUND, true)
		renderer.draw(self, context, Vector2.ZERO)


var _probe: Probe = null
var _output: String = OS.get_environment("HORAN_FIELD_ART_QA_OUTPUT")
var _metrics: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("HORAN_FIELD_ART_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = VIEW
	Renderer.prewarm_assets()
	_probe = Probe.new()
	get_root().add_child(_probe)
	for i in range(3):
		await process_frame
	if not await _check_firebird():
		return
	if not await _check_bazooka_shell():
		return
	if not await _check_aircraft_covers_released_shell():
		return
	if not await _check_drop_shadow():
		return
	if not await _check_hanji_wind():
		return
	if not await _check_bowling_trap_pot():
		return
	await _capture_in_game_scale_board()
	var file := FileAccess.open(_output.path_join("field_art_metrics.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_metrics, "\t"))
	file.close()
	print("commando_hwangyeok_field_art_windowed_qa: ok root=%dx%d" % [VIEW.x, VIEW.y])
	quit(0)


func _drone(pos: Vector2, velocity: Vector2, facing: float, flap_phase: float) -> Dictionary:
	return {
		"weapon_id": "suicide_drone", "kind": "drone", "pos": pos, "velocity": velocity, "facing": facing,
		"flap_phase": flap_phase, "max_speed": 14.0, "radius": 24.0, "size": Vector2(48.0, 48.0),
		"color": Color(1.0, 0.42, 0.18), "secondary": Color(0.45, 0.86, 1.0),
	}


func _support_shell(pos: Vector2, velocity: Vector2, life_frames: float) -> Dictionary:
	return {
		"weapon_id": "fire_support", "kind": "support", "support_impact_mode": "opponent_wall", "support_spawn_index": 0,
		"support_flight_frames": 90.0, "max_life_frames": 102.0, "life_frames": life_frames,
		"pos": pos, "prev_pos": pos, "velocity": velocity, "radius": 7.0,
		"color": Color(1.0, 0.34, 0.16), "secondary": Color(1.0, 0.82, 0.25),
	}


func _aircraft_call(pos: Vector2) -> Dictionary:
	return {
		"id": 1, "weapon_id": "fire_support", "origin": Vector2(380.0, 700.0), "target": Vector2(380.0, 22.0),
		"aircraft_active": true, "aircraft_pos": pos, "aircraft_velocity": Vector2(10.8, 0.0),
		"aircraft_curve_roll": 0.0, "aircraft_spawn_timer": 30.0, "delay_frames": 0.0, "call_timer_frames": 0.0,
		"color": Color(1.0, 0.34, 0.16), "secondary": Color(1.0, 0.82, 0.25),
	}


func _render(context: Dictionary, label: String) -> Image:
	_probe.context = context
	_probe.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	if image.get_size() != VIEW:
		_fail("capture %s has size %s" % [label, image.get_size()])
		return null
	image.save_png(_output.path_join(label + ".png"))
	return image


func _check_firebird() -> bool:
	var poses := [
		{"key": "level_right", "pos": Vector2(190.0, 190.0), "velocity": Vector2(10.0, 0.0), "facing": 1.0},
		{"key": "level_left", "pos": Vector2(570.0, 190.0), "velocity": Vector2(-10.0, 0.0), "facing": -1.0},
		{"key": "climb_right", "pos": Vector2(190.0, 420.0), "velocity": Vector2(0.0, -14.0), "facing": 1.0},
		{"key": "climb_left", "pos": Vector2(570.0, 420.0), "velocity": Vector2(0.0, -14.0), "facing": -1.0},
	]
	var projectiles: Array = []
	for pose in poses:
		projectiles.append(_drone(pose["pos"], pose["velocity"], pose["facing"], 3.0))
	var image: Image = await _render({"commando_firearm_projectiles": projectiles}, "firebird_poses")
	if image == null:
		return false
	var slope := {}
	for pose in poses:
		var center: Vector2 = pose["pos"]
		var red := _collect(image, center, BIRD_BOX, "red")
		var dark := _collect(image, center, BIRD_BOX, "dark")
		if red.size() < 300:
			_fail("%s: firebird red pixels %d < 300" % [pose["key"], red.size()])
			return false
		var bomb := _centroid(dark)
		var facing: float = pose["facing"]
		if dark.size() < 25 or signf(bomb.x - center.x) != signf(facing):
			_fail("%s: bomb in talons should sit on the facing side (centroid %s, %d px)" % [pose["key"], bomb, dark.size()])
			return false
		slope[pose["key"]] = _head_minus_tail_y(red, center, facing)
		_metrics[pose["key"]] = {"red": red.size(), "dark": dark.size(), "bomb_dx": bomb.x - center.x, "head_minus_tail_y": slope[pose["key"]]}
	if float(slope["climb_right"]) > float(slope["level_right"]) - 4.0 or float(slope["climb_left"]) > float(slope["level_left"]) - 4.0:
		_fail("climbing firebirds should lift the head side: %s" % str(slope))
		return false
	var flap_a: Image = await _render({"commando_firearm_projectiles": [_drone(Vector2(380.0, 380.0), Vector2.ZERO, 1.0, 0.0)]}, "firebird_flap_f0")
	var flap_b: Image = await _render({"commando_firearm_projectiles": [_drone(Vector2(380.0, 380.0), Vector2.ZERO, 1.0, 3.0)]}, "firebird_flap_f3")
	var changed := _count_changed(flap_a, flap_b, Vector2(380.0, 380.0), BIRD_BOX)
	_metrics["flap_changed_pixels"] = changed
	if changed < 200:
		_fail("flap frames 0 and 3 should differ in the wings, got %d changed pixels" % changed)
		return false
	return true


func _check_bazooka_shell() -> bool:
	var pos := Vector2(380.0, 300.0)
	var shell := {
		"weapon_id": "bazooka", "kind": "rocket", "pos": pos, "velocity": Vector2(0.0, -6.0), "radius": 9.0,
		"smoke_trail": [Vector2(380.0, 352.0), Vector2(380.0, 338.0)],
		"color": Color(1.0, 0.46, 0.18), "secondary": Color(1.0, 0.88, 0.38),
	}
	var image: Image = await _render({"commando_firearm_projectiles": [shell]}, "bazooka_shell_up")
	if image == null:
		return false
	# 위로 날 때는 원화가 180도 돌아 그늘이 왼쪽 위로 온다. 어두운 픽셀 무게중심은 그늘 쪽으로 몇 px 치우치므로
	# 중심 허용 5px + 어두운 픽셀 90% 가 구 반경(11px)+1 안에 있는지로 본다.
	var dark_pixels := _collect(image, pos, 20, "dark")
	var ball := _centroid(dark_pixels)
	var inside := 0
	for point in dark_pixels:
		if point.distance_to(pos) <= 12.0:
			inside += 1
	var ember := _collect(image, pos, 34, "ember")
	var ember_center := _centroid(ember)
	_metrics["bazooka_shell"] = {"ball": ball, "dark_pixels": dark_pixels.size(), "dark_inside": inside, "ember": ember_center, "ember_pixels": ember.size()}
	if dark_pixels.size() < 40 or ball.distance_to(pos) > 5.0 or float(inside) < float(dark_pixels.size()) * 0.9:
		_fail("비격진천뢰 ball should sit on the projectile (centroid %s, %d/%d dark px inside)" % [ball, inside, dark_pixels.size()])
		return false
	if ember.size() < 12 or ember_center.y < pos.y + 4.0:
		_fail("fuse embers should trail below a shell flying up (centre %s, %d px)" % [ember_center, ember.size()])
		return false
	return true


func _check_aircraft_covers_released_shell() -> bool:
	var aircraft_pos := Vector2(380.0, 560.0)
	var wing := aircraft_pos + BICHA_WING_OFFSET
	var bare: Image = await _render({"commando_firearm_support_calls": [_aircraft_call(aircraft_pos)]}, "bicha_only")
	var covered: Image = await _render({
		"commando_firearm_support_calls": [_aircraft_call(aircraft_pos)],
		"commando_firearm_projectiles": [_support_shell(wing, Vector2(0.0, -3.7), 102.0)],
	}, "bicha_over_released_shell")
	if bare == null or covered == null:
		return false
	var bare_lum := _mean_luminance(bare, wing, 1)
	var covered_lum := _mean_luminance(covered, wing, 1)
	_metrics["draw_order"] = {"wing_luminance_bare": bare_lum, "wing_luminance_with_shell": covered_lum}
	if bare_lum < 0.62:
		_fail("probe point should be the bright 비차 wing, got luminance %.3f" % bare_lum)
		return false
	if absf(covered_lum - bare_lum) > 0.05:
		_fail("the 비차 body should cover a shell released under it (wing %.3f -> %.3f)" % [bare_lum, covered_lum])
		return false
	return true


func _check_drop_shadow() -> bool:
	var pos := Vector2(380.0, 300.0)
	var probe := pos + Vector2(0.0, Renderer.SUPPORT_AIRCRAFT_SHADOW_OFFSET.y - Renderer.SUPPORT_SHELL_RELEASE_OFFSET)
	var released: Image = await _render({"commando_firearm_projectiles": [_support_shell(pos, Vector2(5.0, 0.0), 102.0)]}, "shell_shadow_release")
	var landing: Image = await _render({"commando_firearm_projectiles": [_support_shell(pos, Vector2(5.0, 0.0), 12.0)]}, "shell_shadow_landing")
	if released == null or landing == null:
		return false
	var background_lum := _luminance(BACKGROUND)
	var released_lum := _mean_luminance(released, probe, 2)
	var landing_lum := _mean_luminance(landing, probe, 2)
	_metrics["drop_shadow"] = {"background": background_lum, "released": released_lum, "landing": landing_lum}
	if released_lum > background_lum - 0.03:
		_fail("a freshly dropped shell should cast its shadow below it (%.3f vs background %.3f)" % [released_lum, background_lum])
		return false
	if landing_lum < background_lum - 0.01:
		_fail("a landing shell's shadow should have moved under the ball (%.3f vs background %.3f)" % [landing_lum, background_lum])
		return false
	return true


func _check_hanji_wind() -> bool:
	var aircraft_pos := Vector2(470.0, 200.0)
	var image: Image = await _render({"commando_firearm_support_calls": [_aircraft_call(aircraft_pos)]}, "bicha_hanji_wind")
	if image == null:
		return false
	var blue := 0
	var bright := 0
	var background_lum := _luminance(BACKGROUND)
	for y in range(int(aircraft_pos.y) - 40, int(aircraft_pos.y) + 40):
		for x in range(int(aircraft_pos.x) - 130, int(aircraft_pos.x) - 48):
			var color := image.get_pixel(x, y)
			if color.b > color.r + 0.08:
				blue += 1
			if _luminance(color) > background_lum + 0.03:
				bright += 1
	_metrics["hanji_wind"] = {"blue_pixels": blue, "bright_pixels": bright}
	if blue > 0:
		_fail("jet-style blue contrails should be gone behind the 비차 (%d blue pixels)" % blue)
		return false
	if bright < 40:
		_fail("hanji wind wisps should lighten the air behind the 비차 (%d pixels)" % bright)
		return false
	return true


func _check_bowling_trap_pot() -> bool:
	# 기본 설치 자리(y 740, 필드 바닥 750)에서 단지 밑동이 보이고, 설치·포획·발사 단지가 같은 크기로 그려진다.
	var pos := Vector2(380.0, 740.0)
	var trap := {"pos": pos, "state": "armed", "width": 60.0, "height": 20.0, "install_progress": 1.0,
		"color": Color(0.95, 0.18, 0.24), "secondary": Color(0.22, 0.10, 0.12)}
	var capturing := trap.duplicate()
	capturing["state"] = "capturing"
	capturing["capture_progress"] = 0.0
	var launch := {"kind": "trap_clamp", "pos": pos, "width": 92.0, "height": 42.0, "timer_frames": 90.0, "max_timer_frames": 90.0,
		"duration_frames": 90.0, "color": Color(0.95, 0.18, 0.24), "secondary": Color(0.22, 0.10, 0.12)}
	var shots := [
		{"label": "trap_installed", "context": {"commando_firearm_bowling_traps": [trap]}},
		{"label": "trap_capturing", "context": {"commando_firearm_bowling_traps": [capturing]}},
		{"label": "trap_launch", "context": {"commando_firearm_lingering_effects": [launch]}},
	]
	var widths: Array[int] = []
	var bottoms: Array[int] = []
	for shot in shots:
		var image: Image = await _render(shot["context"], shot["label"])
		if image == null:
			return false
		var widest := 0
		var lowest := -1
		for y in range(int(pos.y) - 90, VIEW.y):
			var left := -1
			var right := -1
			for x in range(int(pos.x) - 70, int(pos.x) + 70):
				var c := image.get_pixel(x, y)
				# 단지 갈색(r > g >= b). 발사 효과의 붉은 바닥 빛(g < b)은 단지가 아니다.
				if c.r > 0.16 and c.r < 0.66 and c.r > c.b + 0.05 and c.g < c.r and c.g >= c.b:
					if left < 0:
						left = x
					right = x
			if left >= 0:
				lowest = y
				widest = maxi(widest, right - left)
		widths.append(widest)
		bottoms.append(lowest)
	_metrics["bowling_trap_pot"] = {"widths": widths, "lowest_rows": bottoms}
	for i in range(bottoms.size()):
		if bottoms[i] < 0 or bottoms[i] > VIEW.y - 5 or bottoms[i] < int(pos.y) - 8:
			_fail("%s: pot base should sit on the trap line above the field floor (lowest row %d)" % [shots[i]["label"], bottoms[i]])
			return false
	if absi(widths[0] - widths[1]) > 6 or absi(widths[0] - widths[2]) > 6:
		_fail("installed / capture / launch pots should render at one size, widths %s" % str(widths))
		return false
	return true


func _capture_in_game_scale_board() -> void:
	# 판정 없이 사용자 화면 배율(0.65)로 한 장: 비차 + 포탄 둘 + 불새 + 벽력완구 탄.
	_probe.scale = Vector2(0.65, 0.65)
	_probe.position = Vector2(133.0, 131.0)
	await _render({
		"commando_firearm_support_calls": [_aircraft_call(Vector2(300.0, 320.0))],
		"commando_firearm_projectiles": [
			_support_shell(Vector2(250.0, 250.0), Vector2(1.0, -3.7), 80.0),
			_support_shell(Vector2(330.0, 180.0), Vector2(0.5, -3.7), 40.0),
			_drone(Vector2(520.0, 520.0), Vector2(8.0, -4.0), 1.0, 5.0),
			{"weapon_id": "bazooka", "kind": "rocket", "pos": Vector2(200.0, 560.0), "velocity": Vector2(0.0, -6.0), "radius": 9.0,
				"smoke_trail": [Vector2(200.0, 600.0), Vector2(200.0, 585.0)], "color": Color(1.0, 0.46, 0.18), "secondary": Color(1.0, 0.88, 0.38)},
		],
	}, "in_game_scale_board")
	_probe.scale = Vector2.ONE
	_probe.position = Vector2.ZERO


func _collect(image: Image, center: Vector2, half: int, kind: String) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for y in range(maxi(0, int(center.y) - half), mini(VIEW.y, int(center.y) + half)):
		for x in range(maxi(0, int(center.x) - half), mini(VIEW.x, int(center.x) + half)):
			var c := image.get_pixel(x, y)
			var hit := false
			match kind:
				"red":
					hit = c.r > 0.55 and c.g < 0.45 and c.b < 0.35 and c.r - c.b > 0.30
				"dark":
					hit = maxf(c.r, maxf(c.g, c.b)) < 0.24 and maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b)) < 0.10
				"ember":
					# 반투명 불씨 빛이 회색 바탕에 섞인 따뜻한 픽셀.
					hit = c.r > 0.55 and c.r - c.b > 0.16
			if hit:
				points.append(Vector2(x, y))
	return points


func _centroid(points: Array[Vector2]) -> Vector2:
	if points.is_empty():
		return Vector2(-9999.0, -9999.0)
	var sum := Vector2.ZERO
	for point in points:
		sum += point
	return sum / float(points.size())


func _head_minus_tail_y(points: Array[Vector2], center: Vector2, facing: float) -> float:
	var head_sum := 0.0
	var head_n := 0
	var tail_sum := 0.0
	var tail_n := 0
	for point in points:
		if (point.x - center.x) * facing > 0.0:
			head_sum += point.y
			head_n += 1
		else:
			tail_sum += point.y
			tail_n += 1
	if head_n == 0 or tail_n == 0:
		return 0.0
	return head_sum / float(head_n) - tail_sum / float(tail_n)


func _count_changed(a: Image, b: Image, center: Vector2, half: int) -> int:
	if a == null or b == null:
		return 0
	var changed := 0
	for y in range(int(center.y) - half, int(center.y) + half):
		for x in range(int(center.x) - half, int(center.x) + half):
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				changed += 1
	return changed


func _mean_luminance(image: Image, center: Vector2, half: int) -> float:
	var total := 0.0
	var count := 0
	for y in range(int(center.y) - half, int(center.y) + half + 1):
		for x in range(int(center.x) - half, int(center.x) + half + 1):
			total += _luminance(image.get_pixel(x, y))
			count += 1
	return total / float(maxi(1, count))


func _luminance(color: Color) -> float:
	return color.r * 0.299 + color.g * 0.587 + color.b * 0.114


func _fail(message: String) -> void:
	push_error("HORAN-FIELD-ART-QA " + message)
	quit(1)
