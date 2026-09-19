extends SceneTree

# 피드백29-7 (2026-09-18): 운폭낙하 구름 장막 업그레이드.
#  - 상태: 착지점에서 양쪽으로 0.5초 동안 300px(+100) 퍼진다. 판정 사각은 퍼진 앞선까지만(퍼지기 전 자리의 공은 안 맞는다).
#    판정 창은 그대로 1.9초, 표시 알파는 마지막 0.9초 동안 서서히 꺼진다. 표시 컨텍스트가 full_rect/center_x/age/spread 를 싣는다.
#  - 표현기(stage1_nimbus_wave_presentation): 앞선이 닿은 조각부터 0.25초 동안 부풀고, 가운데가 크고 끝으로 갈수록 작으며
#    끝은 위로 말린다(소용돌이 조각). 뒤/앞 두 겹. 페이드는 알파·크기를 같이 줄인다. 전부 결정적(RNG 무접촉), 쿼드 상한.
#  - 배선: 액터 렌더러의 _draw_nimbus_wave 가 표현기에 위임하고 조각 수만큼 4점 쿼드를 그린다.
#  - 코덱스 리뷰 P2(2026-09-18): 표시와 판정이 같은 확장 기준(smasher_nimbus_wave_geometry)을 쓴다. 판정 사각은 언제나 그려진 조각
#    합집합 안에 있고, 그려진 조각 밖의 공은 실제 충돌 검출기에서도 맞지 않는다(리뷰 반례: 100ms, 공 x=510).
#  - 코덱스 리뷰 P2(2026-09-19): 판정은 앞 겹 조각마다의 2D 내접 사각 목록이다(x 뿐 아니라 높이도 그려진 조각 안). 리뷰 반례:
#    500ms, 끝 조각 아래 공 (1012, 710)(중심 667) 은 어떤 조각과도 안 겹치므로 무적중. 반사 각도는 bounce_rect(보이는 구름 전체).
#  - 코덱스 리뷰 P3(2026-09-19): 끝 조각까지 0.5초 안에 다 부푼다(앞선 spread−GROW + 부풀기 GROW).
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Presentation := preload("res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd")
const Geometry := preload("res://scripts/characters/smasher_nimbus_wave_geometry.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const PRESENTATION_PATH := "res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd"
const RENDERER_PATH := "res://scripts/stages/stage1/stage1_player_actor_renderer.gd"

const CENTER_X := 380.0
const FLOOR_Y := 700.0
const PADDLE := Vector2(155.0, 50.0)

var _failures: Array[String] = []


class QuadRecorder:
	extends RefCounted
	var quads: Array = []

	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		quads.append({"points": points.duplicate(), "color": colors[0], "texture": texture})


func _init() -> void:
	_state_contract()
	_judgment_inside_display()
	_presentation_layout()
	_presentation_fade_and_determinism()
	_renderer_wiring()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_cloud_drop_spread_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _wave(age_msec: int, alpha: float = 1.0) -> Dictionary:
	var half := PADDLE.x * 0.5 + Nimbus.WAVE_REACH
	return {"source": "nimbus_wave", "full_rect": Rect2(CENTER_X - half, FLOOR_Y, half * 2.0, PADDLE.y), "center_x": CENTER_X,
		"age_msec": age_msec, "spread_msec": Nimbus.WAVE_SPREAD_MSEC, "alpha": alpha, "rect": Rect2()}


func _state_contract() -> void:
	_expect(Nimbus.WAVE_SPREAD_MSEC == 500 and is_equal_approx(Nimbus.WAVE_REACH, 300.0), "wave spreads 300px over 0.5s")
	_expect(Nimbus.WAVE_VISUAL_FADE_MSEC > Nimbus.WAVE_FADE_MSEC and Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC == 1900, "visual fade is slower than the hit window's tail, hit window unchanged")
	var state: Object = Nimbus.new()
	state._paddle_size = PADDLE
	state._wave_spawn_msec = 10000
	state._wave_active_until_msec = 10000 + Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC
	state._wave_floor_y = FLOOR_Y
	state._wave_center_x = CENTER_X
	state._wave_hit_available = true
	var previous_half := -1.0
	for sample in [[0, 0.0], [100, 0.0], [250, 0.0], [500, 1.0], [600, 1.0], [900, 1.0]]:
		state._wave_clock_msec = 10000 + int(sample[0])
		var rect: Rect2 = state._wave_rect()
		var full_half: float = PADDLE.x * 0.5 + Nimbus.WAVE_REACH
		var expected_half: float = Geometry.visible_half_width(float(sample[0]) / 1000.0, full_half, float(Nimbus.WAVE_SPREAD_MSEC) / 1000.0, PADDLE.y, 1.0)
		var segments: Array[Rect2] = Geometry.hit_segments(float(sample[0]) / 1000.0, full_half, float(Nimbus.WAVE_SPREAD_MSEC) / 1000.0, 1.0, CENTER_X, FLOOR_Y, PADDLE.y)
		var span: Vector2 = Geometry.segments_x_span(segments)
		_expect((segments.is_empty() and is_zero_approx(rect.size.x)) or (is_equal_approx(rect.position.x, span.x) and is_equal_approx(rect.end.x, span.y) and rect.position.y == FLOOR_Y and rect.size.y == PADDLE.y), "bounce rect is the x-union of the visible segments from the shared geometry at %dms (%.1f)" % [int(sample[0]), rect.size.x])
		_expect(expected_half >= previous_half, "the visible front never retreats while spreading (%dms)" % int(sample[0]))
		previous_half = expected_half
		if float(sample[1]) > 0.0:
			# 코덱스 리뷰 P3(2026-09-19): 0.5초에 이미 명목 도달 거리(패들 반폭 + 300) 이상.
			_expect(expected_half >= full_half - 0.01, "the judgment reaches the nominal extent by %dms (%.1f >= %.1f)" % [int(sample[0]), expected_half, full_half])
		var entries: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
		if int(sample[0]) == 0:
			_expect(entries.is_empty() and is_zero_approx(rect.size.x), "no judgment on the landing frame before any puff is visible")
		else:
			var matches := entries.size() == segments.size() and expected_half > 0.0
			for index in range(mini(entries.size(), segments.size())):
				var entry: Dictionary = entries[index]
				matches = matches and Rect2(entry["rect"]) == segments[index] and Rect2(entry["bounce_rect"]) == rect and str(entry["source"]) == "nimbus_wave" and int(entry["id"]) == index
			_expect(matches, "collision context publishes one segment per visible puff plus the shared bounce rect at %dms (%d)" % [int(sample[0]), entries.size()])
		var puff: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
		_expect(Rect2(puff["full_rect"]).size.x == (PADDLE.x * 0.5 + Nimbus.WAVE_REACH) * 2.0 and float(puff["center_x"]) == CENTER_X and int(puff["age_msec"]) == int(sample[0]) and int(puff["spread_msec"]) == Nimbus.WAVE_SPREAD_MSEC, "draw context carries the full extent, centre, age and spread at %dms" % int(sample[0]))
	state._wave_clock_msec = 10000 + 1700
	var late: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
	_expect(is_equal_approx(float(late["alpha"]), 200.0 / float(Nimbus.WAVE_VISUAL_FADE_MSEC)), "visual alpha eases out over the last 0.9s (%.3f)" % float(late["alpha"]))
	state._wave_clock_msec = 10000 + 900
	_expect(is_equal_approx(float(state.get_actor_draw_context()["smoke_puffs"][0]["alpha"]), 1.0), "visual alpha is full before the fade tail")


# 리뷰 반례 픽스처: 패들 155×50, 중심 x=380(기본), 바닥 y=650, 착지 10000ms.
func _review_state(age_msec: int, center_x: float = CENTER_X) -> Object:
	var state: Object = Nimbus.new()
	state._paddle_size = PADDLE
	state._wave_spawn_msec = 10000
	state._wave_active_until_msec = 10000 + Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC
	state._wave_floor_y = 650.0
	state._wave_center_x = center_x
	state._wave_hit_available = true
	state._wave_clock_msec = 10000 + age_msec
	return state


# 그려진 모든 조각(두 겹, 회전 포함)의 x 범위.
func _rendered_span(puffs: Array[Dictionary]) -> Vector2:
	var span := Vector2(INF, -INF)
	for puff in puffs:
		var half: Vector2 = Vector2(puff["size"]) * 0.5
		var angle: float = float(puff["rotation"])
		var extent: float = absf(cos(angle) * half.x) + absf(sin(angle) * half.y)
		span.x = minf(span.x, Vector2(puff["center"]).x - extent)
		span.y = maxf(span.y, Vector2(puff["center"]).x + extent)
	return span


# 점이 회전한 조각 쿼드(center, size, rotation) 안에 있는가.
func _point_in_puff(point: Vector2, puff: Dictionary) -> bool:
	var local: Vector2 = (point - Vector2(puff["center"])).rotated(-float(puff["rotation"]))
	var half: Vector2 = Vector2(puff["size"]) * 0.5
	return absf(local.x) <= half.x + 0.01 and absf(local.y) <= half.y + 0.01


# 축 정렬 사각이 그려진 조각(회전 쿼드) 하나 안에 통째로 들어가는가(네 모서리 전부).
func _rect_inside_some_puff(rect: Rect2, puffs: Array[Dictionary]) -> bool:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for puff in puffs:
		var inside := true
		for corner in corners:
			inside = inside and _point_in_puff(corner, puff)
		if inside:
			return true
	return false


# 축 정렬 사각이 그려진 조각(회전 쿼드) 어느 것과도 안 겹치는가(분리축 정리).
func _rect_misses_every_puff(rect: Rect2, puffs: Array[Dictionary]) -> bool:
	for puff in puffs:
		var center := Vector2(puff["center"])
		var half: Vector2 = Vector2(puff["size"]) * 0.5
		var angle := float(puff["rotation"])
		var axes := [Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT.rotated(angle), Vector2.DOWN.rotated(angle)]
		var quad := [center + Vector2(-half.x, -half.y).rotated(angle), center + Vector2(half.x, -half.y).rotated(angle),
			center + Vector2(half.x, half.y).rotated(angle), center + Vector2(-half.x, half.y).rotated(angle)]
		var rect_points := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		var separated := false
		for axis: Vector2 in axes:
			var a := Vector2(INF, -INF)
			var b := Vector2(INF, -INF)
			for point: Vector2 in quad:
				a = Vector2(minf(a.x, point.dot(axis)), maxf(a.y, point.dot(axis)))
			for point: Vector2 in rect_points:
				b = Vector2(minf(b.x, point.dot(axis)), maxf(b.y, point.dot(axis)))
			if a.y < b.x or b.y < a.x:
				separated = true
				break
		if not separated:
			return false
	return true


func _judgment_inside_display() -> void:
	# 1) 수명 전체에서 판정 조각(+제품 기본 hitbox_padding 5px) ⊆ 그려진 앞 겹 조각 하나(2D, 회전 포함).
	var widest := 0.0
	for age_msec in [30, 60, 100, 150, 250, 400, 500, 560, 800, 1200, 1700, 1890]:
		var state := _review_state(age_msec)
		var wave: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
		var rect := Rect2(wave["rect"])
		var puffs := Presentation.build_puffs(wave)
		var front := _front_puffs(puffs)
		var span := _rendered_span(puffs)
		var entries: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
		if rect.size.x <= 0.0:
			_expect(entries.is_empty(), "no judgment while nothing is visible (%dms)" % age_msec)
			continue
		_expect(not entries.is_empty(), "judgment published at %dms" % age_msec)
		var contained := true
		for entry in entries:
			contained = contained and _rect_inside_some_puff(Rect2(entry["rect"]).grow(5.0), front)
		_expect(contained, "every judgment segment (+5px padding) sits inside a drawn front puff at %dms (%d segments)" % [age_msec, entries.size()])
		_expect(rect.position.x >= span.x - 0.01 and rect.end.x <= span.y + 0.01, "bounce rect stays inside the rendered cloud span at %dms (hit %.1f..%.1f, drawn %.1f..%.1f)" % [age_msec, rect.position.x, rect.end.x, span.x, span.y])
		widest = maxf(widest, rect.size.x)
	_expect(widest >= (PADDLE.x * 0.5 + Nimbus.WAVE_REACH) * 2.0 - 0.01, "the judgment does reach the nominal extent during the hold (%.1f)" % widest)
	# 1b) 코덱스 리뷰 반례(2026-09-19): 끝 조각 아래 빈 공간의 공. 중심 667, 500ms, 공 (1012, 710) 지름 28.6 은 앞 겹 조각 어느 것과도
	#     안 겹치는데(옅은 뒤 겹만 스침) 예전 바닥 사각 판정(650..700 × 보이는 폭)은 맞았다. 이제 실제 검출기도 무적중. 800ms (1012, 714) 도 같다.
	#     더 강하게: 같은 x 에서 두 겹 모두 안 겹치는 가장 높은 공(끝 조각 바로 아래)도 무적중.
	for review in [[500, Vector2(1012.0, 710.0)], [800, Vector2(1012.0, 714.0)]]:
		var review_state := _review_state(int(review[0]), 667.0)
		var review_wave: Dictionary = review_state.get_actor_draw_context()["smoke_puffs"][0]
		var review_puffs := Presentation.build_puffs(review_wave)
		var review_front := _front_puffs(review_puffs)
		var ball: Vector2 = review[1]
		var ball_rect := Rect2(ball - Vector2(14.3, 14.3), Vector2(28.6, 28.6))
		_expect(_rect_misses_every_puff(ball_rect, review_front), "review ball really misses every rendered front puff at %dms (%s)" % [int(review[0]), str(ball)])
		var old_rect := Rect2(review_wave["rect"])
		_expect(old_rect.grow(5.0).intersects(ball_rect), "the old floor-band judgment would have hit the review ball at %dms (%s vs %s)" % [int(review[0]), str(ball_rect), str(old_rect)])
		var review_context: Dictionary = review_state.get_ball_collision_context()
		review_context.merge({"player_pos": Vector2(589.5, 650), "player_paddle_size": PADDLE, "player_collision_cooldown": 0.0, "hitbox_padding": 0.0})
		var review_hit: Dictionary = Detector.new().check_paddles(ball, Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
		_expect(str(review_hit.get("warp_gate_afterimage_source", "")) != "nimbus_wave", "a ball in the empty space under the curled tip is not hit by the wave (%dms, %s)" % [int(review[0]), str(ball)])
		var clear_y := -1.0
		for probe_y in range(690, 760, 2):
			if _rect_misses_every_puff(Rect2(Vector2(ball.x - 14.3, float(probe_y) - 14.3), Vector2(28.6, 28.6)), review_puffs):
				clear_y = float(probe_y)
				break
		_expect(clear_y > 0.0 and clear_y <= 740.0, "there is empty space under the curled tip at x=%.0f within the old floor band (%dms, y=%.0f)" % [ball.x, int(review[0]), clear_y])
		var clear_hit: Dictionary = Detector.new().check_paddles(Vector2(ball.x, clear_y), Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
		_expect(str(clear_hit.get("warp_gate_afterimage_source", "")) != "nimbus_wave", "a ball touching no drawn quad at all is not hit by the wave (%dms, y=%.0f)" % [int(review[0]), clear_y])
		# 대조군: 같은 x 에서 끝 조각 높이의 공은 맞는다(판정이 조각을 따라 올라가 있다).
		var tip_hit := false
		for candidate_y in [640.0, 650.0, 660.0]:
			var candidate := Vector2(ball.x, candidate_y)
			var candidate_hit: Dictionary = Detector.new().check_paddles(candidate, Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
			tip_hit = tip_hit or str(candidate_hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave"
		_expect(tip_hit, "a ball at the curled tip's own height is hit (%dms, x=%.0f)" % [int(review[0]), ball.x])
		# 반사 가상 패들 = 보이는 구름 전체(bounce_rect), 조각 하나가 아니다.
		var center_hit: Dictionary = Detector.new().check_paddles(Vector2(667.0, 700.0), Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
		_expect(str(center_hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave" and float(center_hit.get("paddle_w", 0.0)) >= (PADDLE.x * 0.5 + Nimbus.WAVE_REACH) * 2.0 - 0.01, "the wave hit reports the whole visible bank as its paddle width (%dms, %.1f)" % [int(review[0]), float(center_hit.get("paddle_w", 0.0))])
	# 2) 리뷰 반례(2026-09-18, 앞선이 빨라진 뒤 x=560 으로 옮김): 100ms 에 공(지름 28.6)이 모든 조각 밖 → 실제 충돌 검출기도 무적중.
	#    대조군: 구름 안의 공은 적중.
	var state := _review_state(100)
	var wave: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
	var span := _rendered_span(Presentation.build_puffs(wave))
	var context: Dictionary = state.get_ball_collision_context()
	context.merge({"player_pos": Vector2(302.5, 650), "player_paddle_size": PADDLE, "player_collision_cooldown": 0.0, "hitbox_padding": 0.0})
	var outside := Vector2(560.0, 660.0)
	_expect(outside.x - 14.3 > span.y, "review ball really sits outside every rendered quad at 100ms (ball left %.1f, drawn right %.1f)" % [outside.x - 14.3, span.y])
	var miss: Dictionary = Detector.new().check_paddles(outside, Vector2(0.0, 12.0), 28.6, context.duplicate(true))
	_expect(str(miss.get("warp_gate_afterimage_source", "")) != "nimbus_wave", "a ball outside the rendered cloud is not hit by the wave (100ms, x=560)")
	var inside := Vector2(CENTER_X + 20.0, 660.0)
	var hit: Dictionary = Detector.new().check_paddles(inside, Vector2(0.0, 12.0), 28.6, context.duplicate(true))
	_expect(str(hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave", "a ball inside the visible centre puff is hit by the wave (100ms, x=%.0f)" % inside.x)
	# 3) 지금은 밖이라도 구름이 닿은 뒤(600ms)에는 같은 자리의 공이 맞는다: 판정이 표시와 함께 자란다.
	var later := _review_state(600)
	var later_context: Dictionary = later.get_ball_collision_context()
	later_context.merge({"player_pos": Vector2(302.5, 650), "player_paddle_size": PADDLE, "player_collision_cooldown": 0.0, "hitbox_padding": 0.0})
	var later_hit: Dictionary = Detector.new().check_paddles(outside, Vector2(0.0, 12.0), 28.6, later_context)
	_expect(str(later_hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave", "the same ball is hit once the bank has visibly reached it (600ms)")


func _front_puffs(puffs: Array[Dictionary]) -> Array[Dictionary]:
	var front: Array[Dictionary] = []
	for puff in puffs:
		if Color(puff["color"]).r > 0.9:
			front.append(puff)
	return front


func _presentation_layout() -> void:
	_expect(Presentation.build_puffs(_wave(0)).is_empty(), "nothing is drawn on the landing frame itself")
	var early := Presentation.build_puffs(_wave(100))
	var mid := Presentation.build_puffs(_wave(300))
	var spread := Presentation.build_puffs(_wave(500))
	var full := Presentation.build_puffs(_wave(800))
	_expect(early.size() > 0 and early.size() < mid.size() and mid.size() < spread.size() and spread.size() <= full.size(), "the bank grows outward as the front advances (%d < %d < %d <= %d)" % [early.size(), mid.size(), spread.size(), full.size()])
	_expect(full.size() <= Presentation.MAX_QUADS, "quad count stays under the cap (%d)" % full.size())
	var early_reach := 0.0
	for puff in early:
		early_reach = maxf(early_reach, absf(Vector2(puff["center"]).x - CENTER_X))
	_expect(early_reach < PADDLE.x * 0.5 + Nimbus.WAVE_REACH * 0.4, "at 100ms only the puffs near the landing point have appeared (reach %.1f)" % early_reach)
	var front := _front_puffs(full)
	var centre_size := 0.0
	var tip_size := 0.0
	var centre_y := 0.0
	var tip_y := 0.0
	var tip_x := 0.0
	for puff in front:
		if bool(puff.get("wisp", false)):
			continue
		var dx := absf(Vector2(puff["center"]).x - CENTER_X)
		if dx < 10.0 and Vector2(puff["size"]).x > centre_size:
			centre_size = Vector2(puff["size"]).x
			centre_y = Vector2(puff["center"]).y
		if dx > tip_x:
			tip_x = dx
			tip_size = Vector2(puff["size"]).x
			tip_y = Vector2(puff["center"]).y
	_expect(centre_size > tip_size * 1.8, "the bank is thick at the landing point and thin at the tips (%.1f vs %.1f)" % [centre_size, tip_size])
	_expect(tip_x >= PADDLE.x * 0.5 + Nimbus.WAVE_REACH - Presentation.PUFF_SPACING_PX, "the bank reaches the full extent (%.1f)" % tip_x)
	_expect(centre_y - tip_y >= Presentation.TIP_CURL_LIFT_PX - 2.0 * Presentation.JITTER_PX - 1.0, "the tips curl upward (%.1f)" % (centre_y - tip_y))
	var back := full.size() - front.size()
	_expect(back > 0 and front.size() > back, "a soft back layer sits behind a brighter front layer (%d back, %d front)" % [back, front.size()])
	var wisps := 0
	for puff in front:
		if bool(puff.get("wisp", false)):
			wisps += 1
	_expect(wisps >= 2, "wisps rise from the bank tips (%d)" % wisps)
	var flipped := 0
	for puff in front:
		if bool(puff.get("flip", false)):
			flipped += 1
	_expect(flipped > 0 and flipped < front.size(), "alternate puffs are mirrored so the curl motif does not tile (%d of %d)" % [flipped, front.size()])
	# 코덱스 리뷰 P3(2026-09-19): 0.5초 안에 전체 범위 — 앞선은 (spread − GROW) 에 끝에 닿고, 끝 조각은 spread(500ms) 에 다 부풀어 있다.
	# 그 전(300ms)에는 가장 바깥 조각이 아직 부푸는 중이거나 없다.
	var outer_300 := _outermost_front_width(Presentation.build_puffs(_wave(300)))
	var outer_500 := _outermost_front_width(spread)
	var outer_800 := _outermost_front_width(full)
	_expect(is_equal_approx(Geometry.front_seconds(0.5), 0.5 - Geometry.GROW_SECONDS) and Geometry.GROW_SECONDS > 0.0, "the front leads the swell by GROW_SECONDS so the last puff finishes at the spread time")
	_expect(is_equal_approx(Geometry.growth(0.5, 1.0, 0.5), 1.0) and Geometry.growth(0.5 - Geometry.GROW_SECONDS * 0.5, 1.0, 0.5) < 1.0, "the tip puff is fully grown exactly at 500ms and not before")
	_expect(outer_500.y > 0.0 and is_equal_approx(outer_500.y, outer_800.y) and absf(outer_500.x - outer_800.x) < Presentation.PUFF_SPACING_PX, "at 500ms the outermost puff has its full size (%.1f == %.1f)" % [outer_500.y, outer_800.y])
	_expect(outer_300.y < outer_500.y, "before the spread time the outermost puff is still swelling or absent (%.1f < %.1f)" % [outer_300.y, outer_500.y])


# (가장 바깥 앞 겹 조각의 |dx|, 그 너비). 소용돌이 조각(작은 것)은 뺀다.
func _outermost_front_width(puffs: Array[Dictionary]) -> Vector2:
	var best := Vector2.ZERO
	for puff in _front_puffs(puffs):
		var dx := absf(Vector2(puff["center"]).x - CENTER_X)
		if not bool(puff.get("wisp", false)) and dx > best.x:
			best = Vector2(dx, Vector2(puff["size"]).x)
	return best


func _presentation_fade_and_determinism() -> void:
	var bright := Presentation.build_puffs(_wave(1200, 1.0))
	var faded := Presentation.build_puffs(_wave(1200, 0.5))
	_expect(bright.size() == faded.size(), "fade keeps the same puff set")
	if bright.size() == faded.size() and not bright.is_empty():
		var ok := true
		for index in range(bright.size()):
			ok = ok and is_equal_approx(Color(faded[index]["color"]).a, Color(bright[index]["color"]).a * 0.5)
			ok = ok and Vector2(faded[index]["size"]).x < Vector2(bright[index]["size"]).x
		_expect(ok, "fade halves the alpha and shrinks the puffs together")
	_expect(Presentation.build_puffs(_wave(1200, 0.0)).is_empty(), "a fully faded wave draws nothing")
	seed(4141)
	var expected := randi()
	seed(4141)
	var first := Presentation.build_puffs(_wave(600))
	var second := Presentation.build_puffs(_wave(600))
	_expect(first == second, "layout is deterministic")
	_expect(randi() == expected, "building the bank never touches the global RNG")


func _renderer_wiring() -> void:
	var source: String = FileAccess.get_file_as_string(PRESENTATION_PATH)
	var signature := "func draw(canvas: CanvasItem, texture: Texture2D, wave: Dictionary, shake_offset: Vector2) -> int:"
	var quad_signature := "func _draw_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color, flipped: bool = false) -> void:"
	_expect(source.count(signature) == 1 and source.count(quad_signature) == 1, "presentation keeps its CanvasItem draw signatures")
	var script := GDScript.new()
	script.source_code = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object")).replace(quad_signature, quad_signature.replace("canvas: CanvasItem", "canvas: Object"))
	_expect(script.reload() == OK, "recording copy of the presentation compiles")
	if script.can_instantiate():
		var presentation: Object = script.new()
		var recorder := QuadRecorder.new()
		var texture := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		var drawn: int = presentation.draw(recorder, texture, _wave(800), Vector2(3.0, -2.0))
		var expected := Presentation.build_puffs(_wave(800))
		_expect(drawn == expected.size() and recorder.quads.size() == expected.size(), "draw emits one textured quad per puff (%d)" % recorder.quads.size())
		if recorder.quads.size() == expected.size() and not expected.is_empty():
			var quad: Dictionary = recorder.quads[0]
			var points: PackedVector2Array = quad["points"]
			var centre := (points[0] + points[2]) * 0.5
			_expect(centre.is_equal_approx(Vector2(expected[0]["center"]) + Vector2(3.0, -2.0)) and quad["texture"] == texture, "quads are centred on the puff plus the shake offset")
		_expect(presentation.draw(recorder, null, _wave(800), Vector2.ZERO) == 0, "no cloud texture → nothing drawn")
	var renderer_source: String = FileAccess.get_file_as_string(RENDERER_PATH)
	_expect(renderer_source.find("_nimbus_wave_presentation.draw(canvas, _nimbus_cloud_texture, wave, shake_offset)") >= 0 and renderer_source.find("stage1_nimbus_wave_presentation.gd") >= 0, "actor renderer delegates the wave to the presentation")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
