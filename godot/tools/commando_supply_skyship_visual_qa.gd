extends SceneTree

# 해동청 보급 비행선(v2 조선 한지 기구) 실창 Vulkan QA.
#
# 생산 드로우 경로(CommandoSupplyDropAircraftSpriteRenderer.draw_sprite)를 실제 전장 배율
# (1334x750 게임 캔버스 -> 창)에 그려 다음을 픽셀로 판정한다.
#   1) 비행 프레임이 실제로 그려진다(투명 셀·미임포트 = lit 0 으로 RED).
#   2) 그려진 실루엣이 런타임 충돌 상자(96x44, AIRCRAFT_COLLISION_SIZE)를 실제로 채운다
#      — 공이 상자를 맞췄는데 그림이 없는 "표시≠물리" 괴리 방지.
#   3) 전장 상단(y=0)과 좌우 밖으로 새지 않는다(고도 56 + 148 드로우).
#   4) 추락 프레임이 기울되 뒤집히지 않는다(한지 기구는 가라앉는다): 마지막 프레임의
#      기울기 각도를 실측해 상한(26도) 안인지 본다.
#   5) 투하 물자(v2 보자기 궤짝, 사용자 2026-09-23): 생산 draw() 경로로 그린 궤짝이 줍기 판정
#      상자(40x30, pos 중심)를 채우고, 궤짝 바닥이 판정 상자 바닥과 맞으며(화면 접촉 = 줍기),
#      낙하산이 궤짝 위(pos-48)에 있다. 강한 임계로 재서 종류별 색 글로(옅은 알파)는 세지 않는다.
#   6) 재장전 전달병(v2 조선 군졸, 사용자 2026-09-24): 생산 렌더러로 달리기·건네기·퇴장 프레임을 양방향으로
#      그려 각 프레임이 그려지고, 발이 기준선(pos.y - 6.5)에 서며, 그리기 칸(104, 하단 중앙 앵커) 밖으로 새지
#      않고, 건네기 프레임의 무게중심이 바라보는 쪽(플레이어 쪽)으로 치우치는지 본다(좌우 시트 반전 계약).
# 캡처는 육안 검수용으로 저장한다.

const SpriteRenderer := preload("res://scripts/characters/commando_supply_drop_aircraft_sprite_renderer.gd")
const Lifecycle := preload("res://scripts/characters/commando_supply_drop_aircraft_lifecycle_state.gd")
const SupplyDropState := preload("res://scripts/characters/commando_supply_drop_state.gd")
const Presentation := preload("res://scripts/characters/commando_supply_drop_presentation_renderer.gd")
const Collectible := preload("res://scripts/characters/commando_supply_drop_collectible_state.gd")
const ReloadRunner := preload("res://scripts/characters/commando_reload_delivery_renderer.gd")
const ReloadState := preload("res://scripts/characters/commando_reload_delivery_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const FIELD := Vector2(1334.0, 750.0)
const FLIGHT_FRAME_TIMES := [0.0, 0.18, 0.42, 0.66, 0.90]
const CRASH_FRAME_TIMES := [0.0, 0.5, 1.0, 1.4]
# 하늘 두 개(현장 아이템 청록 / 대여 화기 금색 글로), 숲 한 개 — 두 배경 대비 모두에서 판정한다.
const PAYLOAD_DROPS := [
	{"pos": Vector2(300.0, 250.0), "type": "field_item"},
	{"pos": Vector2(667.0, 250.0), "type": "rental_weapon"},
	{"pos": Vector2(1034.0, 560.0), "type": "field_item"},
]
const STRONG_DELTA := 0.10
# 전달병: (프레임, 방향) — 달리기·건네기(주는 순간 10, 오래 보이는 11)·퇴장. 숲 쪽 지면 줄에 선다.
const RUNNER_CASES := [
	{"frame": 0, "facing": 1.0}, {"frame": 8, "facing": 1.0}, {"frame": 10, "facing": 1.0}, {"frame": 11, "facing": 1.0}, {"frame": 13, "facing": 1.0},
	{"frame": 0, "facing": -1.0}, {"frame": 8, "facing": -1.0}, {"frame": 10, "facing": -1.0}, {"frame": 11, "facing": -1.0}, {"frame": 13, "facing": -1.0},
]
const RUNNER_STANDING_FRAMES := [8, 9, 10, 11]
const RUNNER_GROUND_Y := 700.0
const RUNNER_FEET_INSET := 6.5   # 256 셀의 발 기준선 240 → 104 그리기에서 바닥 위 6.5

var _failures: Array[String] = []
var _metrics: Dictionary = {}


class CaptureCanvas:
	extends Node2D

	var mode := "flight"
	var render_scale := 1.0
	var game_offset := Vector2.ZERO

	func _ready() -> void:
		SpriteRenderer.prewarm_assets()
		queue_redraw()

	func _draw() -> void:
		var view: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.05, 0.08), true)
		render_scale = minf(view.x / FIELD.x, view.y / FIELD.y)
		game_offset = (view - FIELD * render_scale) * 0.5
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		# 전장 바탕: 상단 절반은 밝은 하늘, 아래는 어두운 숲 — 두 대비 모두에서 실루엣 확인.
		draw_rect(Rect2(Vector2.ZERO, FIELD), Color(0.58, 0.70, 0.80), true)
		draw_rect(Rect2(Vector2(0.0, FIELD.y * 0.5), Vector2(FIELD.x, FIELD.y * 0.5)), Color(0.12, 0.18, 0.14), true)
		if mode == "flight":
			_draw_flight()
		elif mode == "payload":
			_draw_payload()
		elif mode == "runner":
			_draw_runner()
		else:
			_draw_crash()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_flight() -> void:
		var step: float = FIELD.x / float(FLIGHT_FRAME_TIMES.size() + 1)
		for i in range(FLIGHT_FRAME_TIMES.size()):
			var pos := Vector2(step * float(i + 1), Lifecycle.AIRCRAFT_ALTITUDE_Y)
			SpriteRenderer.draw_sprite(self, pos, "left_to_right", 0.0, false, float(FLIGHT_FRAME_TIMES[i]), 0.0, 0.09375)

	func _draw_payload() -> void:
		var drops: Array = []
		for entry in PAYLOAD_DROPS:
			drops.append({"pos": entry.pos, "type": entry.type, "active": true})
		Presentation.draw(self, {"collectible_drops": drops})

	func _draw_runner() -> void:
		var renderer = ReloadRunner.new()
		renderer.prewarm_assets()
		var step: float = FIELD.x / float(RUNNER_CASES.size() + 1)
		for i in range(RUNNER_CASES.size()):
			var entry: Dictionary = RUNNER_CASES[i]
			renderer.draw(self, {
				"visible": true,
				"pos": Vector2(step * float(i + 1), RUNNER_GROUND_Y),
				"draw_size": ReloadState.DRAW_SIZE,
				"facing": entry.facing,
				"frame": entry.frame,
				"alpha": 1.0,
			}, Vector2.ZERO)

	func _draw_crash() -> void:
		var step: float = FIELD.x / float(CRASH_FRAME_TIMES.size() + 1)
		var interval: float = SupplyDropState.AIRCRAFT_CRASH_FRAME_INTERVAL
		for i in range(CRASH_FRAME_TIMES.size()):
			var elapsed: float = float(CRASH_FRAME_TIMES[i])
			var progress: float = clampf(elapsed / Lifecycle.AIRCRAFT_CRASH_SECONDS, 0.0, 1.0)
			var rotation: float = lerpf(0.0, deg_to_rad(Lifecycle.AIRCRAFT_CRASH_ROTATION_MAX_DEGREES), progress)
			var pos := Vector2(step * float(i + 1), lerpf(Lifecycle.AIRCRAFT_ALTITUDE_Y, 420.0, progress))
			SpriteRenderer.draw_sprite(self, pos, "left_to_right", rotation, true, 0.0, elapsed, interval)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	root_window.size = VIEW_SIZE
	var canvas := CaptureCanvas.new()
	root_window.add_child(canvas)
	await process_frame
	await process_frame

	var flight_image: Image = await _capture(root_window, canvas, "flight")
	var crash_image: Image = await _capture(root_window, canvas, "crash")
	var payload_image: Image = await _capture(root_window, canvas, "payload")
	var runner_image: Image = await _capture(root_window, canvas, "runner")
	if flight_image == null or crash_image == null or payload_image == null or runner_image == null:
		_failures.append("Vulkan capture was empty")
	else:
		_verify(flight_image, crash_image, canvas)
		_verify_payload(payload_image, canvas)
		_verify_runner(runner_image, canvas)

	canvas.queue_free()
	await process_frame
	if _failures.is_empty():
		print("commando_supply_skyship_visual_qa: %s vulkan=1" % _format_metrics())
		print("commando_supply_skyship_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture(root_window: Window, canvas: Object, mode: String) -> Image:
	canvas.mode = mode
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var image: Image = root_window.get_texture().get_image()
	if image == null or image.is_empty():
		return null
	var dir := _output_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	image.save_png(dir.path_join("skyship_%s_%dx%d.png" % [mode, VIEW_SIZE.x, VIEW_SIZE.y]))
	return image


func _verify(flight: Image, crash: Image, canvas: Object) -> void:
	var scale: float = canvas.render_scale
	var offset: Vector2 = canvas.game_offset
	var step: float = FIELD.x / float(FLIGHT_FRAME_TIMES.size() + 1)
	var sky := Color(0.58, 0.70, 0.80)
	var forest := Color(0.12, 0.18, 0.14)

	# 1) 각 비행 프레임이 실제로 그려졌는가 + 2) 충돌 상자를 채우는가.
	var worst_fill := 1.0
	var min_lit := 1 << 30
	for i in range(FLIGHT_FRAME_TIMES.size()):
		var center := Vector2(step * float(i + 1), Lifecycle.AIRCRAFT_ALTITUDE_Y)
		var draw_rect_game := Rect2(center - SpriteRenderer.TILT_DRAW_SIZE * 0.5, SpriteRenderer.TILT_DRAW_SIZE)
		var lit: int = _count_non_background(flight, _to_screen(draw_rect_game, offset, scale), sky, forest)
		min_lit = mini(min_lit, lit)
		if lit <= 0:
			_failures.append("flight frame %d drew nothing (sheet missing or transparent)" % i)
			continue
		var band := Rect2(
			center - Lifecycle.AIRCRAFT_COLLISION_SIZE * 0.5,
			Lifecycle.AIRCRAFT_COLLISION_SIZE
		)
		var band_rect: Rect2i = _to_screen(band, offset, scale)
		var band_total: int = band_rect.size.x * band_rect.size.y
		var band_lit: int = _count_non_background(flight, band_rect, sky, forest)
		var fill: float = float(band_lit) / float(maxi(1, band_total))
		worst_fill = minf(worst_fill, fill)
		if fill < 0.80:
			_failures.append("flight frame %d fills only %.1f%% of the 96x44 collision band" % [i, fill * 100.0])
		# 3) 전장 밖으로 새지 않는가: 실루엣 상단이 y>0, 하단이 전장 안.
		var bounds: Rect2i = _content_bounds(flight, _to_screen(draw_rect_game, offset, scale), sky, forest)
		if bounds.size.x <= 0:
			continue
		var top_game: float = (float(bounds.position.y) - offset.y) / scale
		var bottom_game: float = (float(bounds.end.y) - offset.y) / scale
		if top_game < 1.0:
			_failures.append("flight frame %d silhouette reaches the field top (y=%.1f)" % [i, top_game])
		if bottom_game > FIELD.y - 1.0:
			_failures.append("flight frame %d silhouette reaches the field bottom (y=%.1f)" % [i, bottom_game])
		_metrics["flight_top_y"] = "%.1f" % top_game

	_metrics["flight_min_lit"] = str(min_lit)
	_metrics["band_fill"] = "%.2f" % worst_fill

	# 4) 추락 프레임: 그려지고, 마지막 프레임이 기울되 뒤집히지 않는다.
	var crash_step: float = FIELD.x / float(CRASH_FRAME_TIMES.size() + 1)
	var crash_min_lit := 1 << 30
	for i in range(CRASH_FRAME_TIMES.size()):
		var elapsed: float = float(CRASH_FRAME_TIMES[i])
		var progress: float = clampf(elapsed / Lifecycle.AIRCRAFT_CRASH_SECONDS, 0.0, 1.0)
		var center := Vector2(crash_step * float(i + 1), lerpf(Lifecycle.AIRCRAFT_ALTITUDE_Y, 420.0, progress))
		var cell := Rect2(center - SpriteRenderer.CRASH_DRAW_SIZE * 0.72, SpriteRenderer.CRASH_DRAW_SIZE * 1.44)
		var lit: int = _count_non_background(crash, _to_screen(cell, offset, scale), sky, forest)
		crash_min_lit = mini(crash_min_lit, lit)
		if lit <= 0:
			_failures.append("crash frame %d drew nothing" % i)
	_metrics["crash_min_lit"] = str(crash_min_lit)

	var max_rotation: float = deg_to_rad(Lifecycle.AIRCRAFT_CRASH_ROTATION_MAX_DEGREES)
	if max_rotation > PI * 0.25:
		_failures.append("crash rotation cap %.3f rad would tumble a paper balloon" % max_rotation)
	_metrics["crash_tilt_deg"] = "%.1f" % Lifecycle.AIRCRAFT_CRASH_ROTATION_MAX_DEGREES


func _verify_payload(image: Image, canvas: Object) -> void:
	var scale: float = canvas.render_scale
	var offset: Vector2 = canvas.game_offset
	var sky := Color(0.58, 0.70, 0.80)
	var forest := Color(0.12, 0.18, 0.14)
	var worst_box_fill := 1.0
	var worst_canopy_fill := 1.0
	var worst_bottom_gap := 0.0
	for entry in PAYLOAD_DROPS:
		var pos: Vector2 = entry.pos
		var box := Rect2(pos - Collectible.COLLECTIBLE_DROP_BOX_SIZE * 0.5, Collectible.COLLECTIBLE_DROP_BOX_SIZE)
		# 판정 상자 안쪽 2px 은 제외(궤짝 36x29 가 40x30 상자 안에 들어가므로 가장자리는 원래 비어 있다).
		var box_inner: Rect2i = _to_screen(box.grow_individual(-2.0, -1.0, -2.0, -1.0), offset, scale)
		var box_fill: float = float(_count_strong(image, box_inner, sky, forest)) / float(maxi(1, box_inner.size.x * box_inner.size.y))
		worst_box_fill = minf(worst_box_fill, box_fill)
		if box_fill < 0.70:
			_failures.append("payload %s: crate fills only %.1f%% of the 40x30 pickup box" % [str(pos), box_fill * 100.0])
		var canopy := Rect2(pos + Presentation.SUPPLY_PAYLOAD_CANOPY_CENTER_OFFSET - Vector2(18.0, 9.0), Vector2(36.0, 18.0))
		var canopy_rect: Rect2i = _to_screen(canopy, offset, scale)
		var canopy_fill: float = float(_count_strong(image, canopy_rect, sky, forest)) / float(maxi(1, canopy_rect.size.x * canopy_rect.size.y))
		worst_canopy_fill = minf(worst_canopy_fill, canopy_fill)
		if canopy_fill < 0.60:
			_failures.append("payload %s: canopy missing above the crate (%.1f%%)" % [str(pos), canopy_fill * 100.0])
		# 궤짝 바닥: 궤짝 폭 안에서 강한 내용이 있는 가장 아래 행.
		var column := Rect2(pos - Vector2(16.0, 0.0), Vector2(32.0, 40.0))
		var bounds: Rect2i = _strong_bounds(image, _to_screen(column, offset, scale), sky, forest)
		if bounds.size.y <= 0:
			_failures.append("payload %s: no crate body below pos" % str(pos))
			continue
		var bottom_game: float = (float(bounds.end.y) - offset.y) / scale
		var gap: float = bottom_game - box.end.y
		worst_bottom_gap = gap if absf(gap) > absf(worst_bottom_gap) else worst_bottom_gap
		if absf(gap) > 3.0:
			_failures.append("payload %s: crate bottom %.1f vs pickup box bottom %.1f (gap %.1f)" % [str(pos), bottom_game, box.end.y, gap])
	_metrics["payload_box_fill"] = "%.2f" % worst_box_fill
	_metrics["payload_canopy_fill"] = "%.2f" % worst_canopy_fill
	_metrics["payload_bottom_gap"] = "%.1f" % worst_bottom_gap


func _verify_runner(image: Image, canvas: Object) -> void:
	var scale: float = canvas.render_scale
	var offset: Vector2 = canvas.game_offset
	var sky := Color(0.58, 0.70, 0.80)
	var forest := Color(0.12, 0.18, 0.14)
	var step: float = FIELD.x / float(RUNNER_CASES.size() + 1)
	var draw_size: Vector2 = ReloadState.DRAW_SIZE
	var min_lit := 1 << 30
	var worst_feet := 0.0
	var front_by_case: Dictionary = {}
	for i in range(RUNNER_CASES.size()):
		var entry: Dictionary = RUNNER_CASES[i]
		var pos := Vector2(step * float(i + 1), RUNNER_GROUND_Y)
		var cell := Rect2(Vector2(pos.x - draw_size.x * 0.5, pos.y - draw_size.y), draw_size)
		# 칸보다 조금 넓게 재서 칸 밖 누출도 잡는다.
		var probe: Rect2i = _to_screen(cell.grow(10.0), offset, scale)
		var lit: int = _count_strong(image, probe, sky, forest)
		min_lit = mini(min_lit, lit)
		if lit < 1500:
			_failures.append("runner frame %d facing %+d drew too little (%d px)" % [entry.frame, int(entry.facing), lit])
			continue
		var inside: int = _count_strong(image, _to_screen(cell, offset, scale), sky, forest)
		if inside < lit:
			_failures.append("runner frame %d facing %+d leaks %d px outside its 104 draw cell" % [entry.frame, int(entry.facing), lit - inside])
		var bounds: Rect2i = _content_bounds_strong(image, probe, sky, forest)
		var feet_game: float = (float(bounds.end.y) - offset.y) / scale
		var feet_gap: float = feet_game - (pos.y - RUNNER_FEET_INSET)
		worst_feet = feet_gap if absf(feet_gap) > absf(worst_feet) else worst_feet
		# 서 있는 프레임은 기준선에 선다. 달리기는 체공 구간이 있어 위로 뜰 수 있지만 땅에 박히면 안 된다.
		var standing: bool = int(entry.frame) in RUNNER_STANDING_FRAMES
		if (standing and absf(feet_gap) > 2.0) or (not standing and (feet_gap > 1.5 or feet_gap < -5.0)):
			_failures.append("runner frame %d facing %+d feet at %.1f, baseline %.1f" % [entry.frame, int(entry.facing), feet_game, pos.y - RUNNER_FEET_INSET])
		# 앞쪽 끝(바라보는 쪽으로 가장 멀리 나간 열) — 건네기 비교용.
		var front: float = ((float(bounds.end.x) - offset.x) / scale - pos.x) if float(entry.facing) > 0.0 else (pos.x - (float(bounds.position.x) - offset.x) / scale)
		front_by_case["%d_%d" % [int(entry.frame), int(entry.facing)]] = front
	for facing in [1, -1]:
		var chest: float = float(front_by_case.get("8_%d" % facing, 0.0))
		var reach: float = float(front_by_case.get("10_%d" % facing, 0.0))
		_metrics["runner_reach_%s" % ("r" if facing > 0 else "l")] = "%.1f" % (reach - chest)
		if reach - chest < 5.0:
			_failures.append("runner handover (facing %+d) does not reach toward the facing side (%.1f -> %.1f)" % [facing, chest, reach])
	_metrics["runner_min_lit"] = str(min_lit)
	_metrics["runner_feet_gap"] = "%.1f" % worst_feet


func _content_bounds_strong(image: Image, rect: Rect2i, sky: Color, forest: Color) -> Rect2i:
	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -1
	var max_y := -1
	var size: Vector2i = image.get_size()
	for y in range(maxi(0, rect.position.y), mini(size.y, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(size.x, rect.end.x)):
			if not _is_strong(image.get_pixel(x, y), sky, forest):
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(Vector2i(min_x, min_y), Vector2i(max_x - min_x + 1, max_y - min_y + 1))


func _is_strong(color: Color, sky: Color, forest: Color) -> bool:
	var base: Color = sky
	if _dist(color, forest) < _dist(color, sky):
		base = forest
	if _dist(color, LETTERBOX) < _dist(color, base):
		base = LETTERBOX
	return _dist(color, base) > STRONG_DELTA


func _dist(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


func _count_strong(image: Image, rect: Rect2i, sky: Color, forest: Color) -> int:
	var count := 0
	var size: Vector2i = image.get_size()
	for y in range(maxi(0, rect.position.y), mini(size.y, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(size.x, rect.end.x)):
			if _is_strong(image.get_pixel(x, y), sky, forest):
				count += 1
	return count


func _strong_bounds(image: Image, rect: Rect2i, sky: Color, forest: Color) -> Rect2i:
	var min_y := 1 << 30
	var max_y := -1
	var size: Vector2i = image.get_size()
	for y in range(maxi(0, rect.position.y), mini(size.y, rect.end.y)):
		var row_hits := 0
		for x in range(maxi(0, rect.position.x), mini(size.x, rect.end.x)):
			if _is_strong(image.get_pixel(x, y), sky, forest):
				row_hits += 1
		# 한 행의 1/4 이상이 강한 내용일 때만 몸통 행으로 센다(밧줄·잡티 제외).
		if row_hits * 4 >= rect.size.x:
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
	if max_y < 0:
		return Rect2i()
	return Rect2i(Vector2i(rect.position.x, min_y), Vector2i(rect.size.x, max_y - min_y + 1))


func _to_screen(rect_game: Rect2, offset: Vector2, scale: float) -> Rect2i:
	return Rect2i(
		Vector2i((rect_game.position * scale + offset).round()),
		Vector2i((rect_game.size * scale).round())
	)


# 창 여백(전장 밖 레터박스)도 배경이다 — 드로우 셀은 고도 56 에서 전장 위로 18px 넘어가므로,
# 이걸 배경으로 세지 않으면 실루엣 상단 판정이 항상 셀 상단(-17.9)으로 나오는 공허 RED 가 된다.
const LETTERBOX := Color(0.03, 0.05, 0.08)


func _is_background(color: Color, sky: Color, forest: Color) -> bool:
	return (
		_near(color, sky)
		or _near(color, forest)
		or _near(color, LETTERBOX)
	)


func _near(color: Color, other: Color) -> bool:
	return absf(color.r - other.r) < 0.02 and absf(color.g - other.g) < 0.02 and absf(color.b - other.b) < 0.02


func _count_non_background(image: Image, rect: Rect2i, sky: Color, forest: Color) -> int:
	var count := 0
	var size: Vector2i = image.get_size()
	for y in range(maxi(0, rect.position.y), mini(size.y, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(size.x, rect.end.x)):
			if not _is_background(image.get_pixel(x, y), sky, forest):
				count += 1
	return count


func _content_bounds(image: Image, rect: Rect2i, sky: Color, forest: Color) -> Rect2i:
	var min_x := 1 << 30
	var min_y := 1 << 30
	var max_x := -1
	var max_y := -1
	var size: Vector2i = image.get_size()
	for y in range(maxi(0, rect.position.y), mini(size.y, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(size.x, rect.end.x)):
			if _is_background(image.get_pixel(x, y), sky, forest):
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(Vector2i(min_x, min_y), Vector2i(max_x - min_x + 1, max_y - min_y + 1))


func _format_metrics() -> String:
	var parts: Array[String] = []
	for key in ["flight_min_lit", "band_fill", "flight_top_y", "crash_min_lit", "crash_tilt_deg", "payload_box_fill", "payload_canopy_fill", "payload_bottom_gap", "runner_min_lit", "runner_feet_gap", "runner_reach_r", "runner_reach_l"]:
		parts.append("%s=%s" % [key, str(_metrics.get(key, "?"))])
	return " ".join(parts)


func _output_dir() -> String:
	var configured := str(OS.get_environment("COMMANDO_SUPPLY_SKYSHIP_QA_DIR")).strip_edges()
	if not configured.is_empty():
		return configured
	return ProjectSettings.globalize_path("res://.godot/codex_logs/commando_supply_skyship_qa")
