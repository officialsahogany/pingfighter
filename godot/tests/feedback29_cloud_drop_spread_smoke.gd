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
#  - 코덱스 재리뷰 P2(2026-09-19): 판정 조각은 쿼드가 아니라 구름 PNG 의 불투명 실루엣(실측 UV 사각 두 개) 안에 있다. 리뷰 반례:
#    500ms, 중심 667, 공 (792, 717.5) 는 앞 겹 쿼드 안이지만 투명 텍셀 위 → 무적중. 상수 사각은 실제 PNG 알파로 다시 잰다.
#  - 사용자 2026-09-25: 공이 닿은 조각 둘레만 흩어진다. 판정 항목 id 는 조각 고정 키(puff_key)이고, 흩어진 조각은 판정·표시에서 빠지며
#    표현기는 그 자리에서 작은 조각 셋이 날아가며 옅어지는 파편을 scatter_msec 동안 그린다(결정적, RNG 무접촉).
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Presentation := preload("res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd")
const Geometry := preload("res://scripts/characters/smasher_nimbus_wave_geometry.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const PRESENTATION_PATH := "res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd"
const RENDERER_PATH := "res://scripts/stages/stage1/stage1_player_actor_renderer.gd"

const CENTER_X := 380.0
const FLOOR_Y := 700.0
const PADDLE := Vector2(155.0, 50.0)
const CLOUD_TEXTURE_PATH := "res://assets/sprites/skills/smasher_wheel_vfx/pungun_cloud_puff.png"

var _failures: Array[String] = []
var _cloud_image: Image = null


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
	_consumed_pieces_scatter()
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
		var segment_keys: Array[int] = []
		var segments: Array[Rect2] = Geometry.hit_segments(float(sample[0]) / 1000.0, full_half, float(Nimbus.WAVE_SPREAD_MSEC) / 1000.0, 1.0, CENTER_X, FLOOR_Y, PADDLE.y, {}, segment_keys)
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
				matches = matches and Rect2(entry["rect"]) == segments[index] and Rect2(entry["bounce_rect"]) == rect and str(entry["source"]) == "nimbus_wave" and int(entry["id"]) == segment_keys[index]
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


func _cloud_alpha_image() -> Image:
	if _cloud_image == null:
		_cloud_image = Image.load_from_file(ProjectSettings.globalize_path(CLOUD_TEXTURE_PATH))
	return _cloud_image


# 월드 점 → 조각(center/size/rotation/flip)의 텍스처 UV. 쿼드 밖이면 (-1, -1).
func _puff_uv(point: Vector2, puff: Dictionary) -> Vector2:
	var local: Vector2 = (point - Vector2(puff["center"])).rotated(-float(puff["rotation"]))
	var size: Vector2 = Vector2(puff["size"])
	var uv := Vector2(local.x / size.x + 0.5, local.y / size.y + 0.5)
	if bool(puff.get("flip", false)):
		uv.x = 1.0 - uv.x
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return Vector2(-1.0, -1.0)
	return uv


func _cloud_alpha_at_uv(uv: Vector2) -> float:
	var image := _cloud_alpha_image()
	var x := clampi(int(floor(uv.x * float(image.get_width()))), 0, image.get_width() - 1)
	var y := clampi(int(floor(uv.y * float(image.get_height()))), 0, image.get_height() - 1)
	return image.get_pixel(x, y).a


# 축 정렬 사각의 모서리·변 중점·중심(9점)이 전부 어느 한 조각의 쿼드 안이면서 그 자리 텍셀 alpha ≥ 문턱인가(= 그려진 구름 실루엣 안).
func _rect_on_opaque_cloud(rect: Rect2, puffs: Array[Dictionary], alpha_min: float) -> bool:
	var samples := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
		Vector2(rect.get_center().x, rect.position.y), Vector2(rect.get_center().x, rect.end.y),
		Vector2(rect.position.x, rect.get_center().y), Vector2(rect.end.x, rect.get_center().y), rect.get_center()]
	for puff in puffs:
		var ok := true
		for sample in samples:
			var uv := _puff_uv(sample, puff)
			ok = ok and uv.x >= 0.0 and _cloud_alpha_at_uv(uv) >= alpha_min
		if ok:
			return true
	return false


# 공 사각 전체가 어떤 조각에서도 불투명 텍셀을 덮지 않는가(공 안 격자 샘플 전부 alpha < 문턱 또는 쿼드 밖).
func _rect_on_transparent_only(rect: Rect2, puffs: Array[Dictionary], alpha_min: float) -> bool:
	for gx in range(7):
		for gy in range(7):
			var sample := rect.position + Vector2(rect.size.x * float(gx) / 6.0, rect.size.y * float(gy) / 6.0)
			for puff in puffs:
				var uv := _puff_uv(sample, puff)
				if uv.x >= 0.0 and _cloud_alpha_at_uv(uv) >= alpha_min:
					return false
	return true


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
		var on_cloud := true
		var unpadded := true
		for entry in entries:
			contained = contained and _rect_inside_some_puff(Rect2(entry["rect"]), front)
			on_cloud = on_cloud and _rect_on_opaque_cloud(Rect2(entry["rect"]), front, Geometry.PUFF_OPAQUE_ALPHA_MIN)
			unpadded = unpadded and is_zero_approx(float(entry.get("hitbox_padding", 5.0)))
		_expect(contained, "every judgment segment sits inside a drawn front puff at %dms (%d segments)" % [age_msec, entries.size()])
		_expect(on_cloud, "every judgment segment sits on opaque cloud texels (alpha >= %.2f) at %dms" % [Geometry.PUFF_OPAQUE_ALPHA_MIN, age_msec])
		_expect(unpadded, "wave segments switch the detector's 5px contact padding off at %dms" % age_msec)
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
		# 대조군: 끝 조각 근처(x±24)·끝 조각 높이의 공은 맞는다(판정이 조각을 따라 올라가 있다).
		var tip_hit := false
		for candidate_x in [ball.x - 24.0, ball.x - 12.0, ball.x, ball.x + 12.0, ball.x + 24.0]:
			for candidate_y in [636.0, 648.0, 660.0]:
				var candidate := Vector2(candidate_x, candidate_y)
				var candidate_hit: Dictionary = Detector.new().check_paddles(candidate, Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
				tip_hit = tip_hit or str(candidate_hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave"
		_expect(tip_hit, "a ball at the curled tip's own height is hit (%dms, x≈%.0f)" % [int(review[0]), ball.x])
		# 반사 가상 패들 = 보이는 구름 전체(bounce_rect), 조각 하나가 아니다.
		var center_hit: Dictionary = Detector.new().check_paddles(Vector2(667.0, 700.0), Vector2(0.0, 12.0), 28.6, review_context.duplicate(true))
		_expect(str(center_hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave" and float(center_hit.get("paddle_w", 0.0)) >= (PADDLE.x * 0.5 + Nimbus.WAVE_REACH) * 2.0 - 0.01, "the wave hit reports the whole visible bank as its paddle width (%dms, %.1f)" % [int(review[0]), float(center_hit.get("paddle_w", 0.0))])
	# 1c) 코덱스 재리뷰 반례(2026-09-19): 공 (792, 717.5) 는 가운데 큰 조각 쿼드의 오른쪽 아래(텍스처 투명 여백) 위에 있다.
	#     쿼드 기준 판정은 맞았고(RED 반증: 실루엣 사각 대신 전체 UV 로 되돌리면 적중), 실루엣 판정은 무적중.
	var alpha_state := _review_state(500, 667.0)
	var alpha_wave: Dictionary = alpha_state.get_actor_draw_context()["smoke_puffs"][0]
	var alpha_puffs := Presentation.build_puffs(alpha_wave)
	var alpha_ball := Vector2(792.0, 717.5)
	var alpha_ball_rect := Rect2(alpha_ball - Vector2(14.3, 14.3), Vector2(28.6, 28.6))
	_expect(not _rect_misses_every_puff(alpha_ball_rect, _front_puffs(alpha_puffs)), "the transparent-margin review ball does overlap a drawn front quad (500ms, %s)" % str(alpha_ball))
	_expect(_rect_on_transparent_only(alpha_ball_rect, alpha_puffs, 0.01), "the transparent-margin review ball covers only alpha≈0 texels of every quad (500ms, %s)" % str(alpha_ball))
	var alpha_context: Dictionary = alpha_state.get_ball_collision_context()
	alpha_context.merge({"player_pos": Vector2(589.5, 650), "player_paddle_size": PADDLE, "player_collision_cooldown": 0.0, "hitbox_padding": 0.0})
	var alpha_hit: Dictionary = Detector.new().check_paddles(alpha_ball, Vector2(0.0, 12.0), 28.6, alpha_context.duplicate(true))
	_expect(str(alpha_hit.get("warp_gate_afterimage_source", "")) != "nimbus_wave", "a ball on the texture's transparent margin is not hit by the wave (500ms, %s)" % str(alpha_ball))
	# 1d) 실루엣 상수 = 실제 PNG: 두 UV 사각 안의 텍셀이 전부 alpha ≥ 문턱이고, 몸통 사각은 실루엣의 뚜렷한 몫이다.
	var image := _cloud_alpha_image()
	_expect(image != null and image.get_width() == 256 and image.get_height() == 256, "cloud puff texture is the 256x256 source PNG")
	if image != null:
		var opaque_total := 0
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a >= Geometry.PUFF_OPAQUE_ALPHA_MIN:
					opaque_total += 1
		for uv_rect_value in Geometry.PUFF_OPAQUE_UV_RECTS:
			var uv_rect: Rect2 = uv_rect_value
			var x0 := int(round(uv_rect.position.x * float(image.get_width())))
			var y0 := int(round(uv_rect.position.y * float(image.get_height())))
			var x1 := int(round(uv_rect.end.x * float(image.get_width())))
			var y1 := int(round(uv_rect.end.y * float(image.get_height())))
			var all_opaque := x1 > x0 and y1 > y0
			for y in range(y0, y1):
				for x in range(x0, x1):
					all_opaque = all_opaque and image.get_pixel(x, y).a >= Geometry.PUFF_OPAQUE_ALPHA_MIN
			_expect(all_opaque, "opaque UV rect %s is filled with alpha >= %.2f texels in the real PNG" % [str(uv_rect), Geometry.PUFF_OPAQUE_ALPHA_MIN])
		var body: Rect2 = Geometry.PUFF_OPAQUE_UV_RECTS[0]
		_expect(body.size.x * body.size.y * 65536.0 >= float(opaque_total) * 0.35, "the body rect covers a substantial share of the silhouette (%.0f of %d texels)" % [body.size.x * body.size.y * 65536.0, opaque_total])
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
	# 가운데 조각의 실루엣 몸통(텍스처 왼쪽 30%)은 조각 중심의 왼쪽에 있다 → x=365.
	var inside := Vector2(CENTER_X - 15.0, 660.0)
	var hit: Dictionary = Detector.new().check_paddles(inside, Vector2(0.0, 12.0), 28.6, context.duplicate(true))
	_expect(str(hit.get("warp_gate_afterimage_source", "")) == "nimbus_wave", "a ball inside the visible centre puff's opaque body is hit by the wave (100ms, x=%.0f)" % inside.x)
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


# 사용자 2026-09-25 "공이 닿은 부분만 흩어지면서 없어지게": 착지 중심 조각을 맞히면 그 둘레의 앞·뒤 겹 조각이 제자리 그림과 판정에서
# 빠지고, 흩어진 직후엔 조각마다 파편 셋이 위로 날아가며 옅어진다. 파편은 scatter_msec 뒤 사라지고 나머지 장막은 그대로 남는다.
func _consumed_pieces_scatter() -> void:
	var state: Object = _review_state(600)
	state._wave_floor_y = FLOOR_Y
	var full_half: float = PADDLE.x * 0.5 + Nimbus.WAVE_REACH
	var hit_key: int = Geometry.puff_key(0, 1)
	_expect(state.consume_wave_hit(hit_key, Vector2(CENTER_X, FLOOR_Y + 12.0)), "a hit on the centre piece scatters it")
	var wave: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
	var consumed: Dictionary = wave.get("consumed", {})
	var front_consumed := 0
	for key in consumed:
		if not Geometry.key_is_back(int(key)):
			front_consumed += 1
	_expect(consumed.has(hit_key) and front_consumed >= 2 and front_consumed < Geometry.front_puff_count(full_half) and consumed.size() > front_consumed, "the hit piece and its overlapping neighbours scatter on both layers, not the whole bank (front %d, all %d)" % [front_consumed, consumed.size()])
	var intact := Presentation.build_puffs(_wave(600))
	var intact_bodies := 0
	for puff in intact:
		if not bool(puff.get("wisp", false)):
			intact_bodies += 1
	var scattering := Presentation.build_puffs(wave)
	var bodies := 0
	var shards := 0
	for puff in scattering:
		if bool(puff.get("scatter", false)):
			shards += 1
		elif not bool(puff.get("wisp", false)):
			bodies += 1
	_expect(bodies == intact_bodies - consumed.size() and shards == consumed.size() * Presentation.SCATTER_SHARDS, "scattered pieces leave the bank and burst into shards (%d bodies of %d, %d shards)" % [bodies, intact_bodies, shards])
	var keys_after: Array[int] = []
	Geometry.hit_segments(0.6, full_half, float(Nimbus.WAVE_SPREAD_MSEC) / 1000.0, 1.0, CENTER_X, FLOOR_Y, PADDLE.y, consumed, keys_after)
	var judged_consumed := false
	for key in keys_after:
		judged_consumed = judged_consumed or consumed.has(key)
	_expect(not keys_after.is_empty() and not judged_consumed, "scattered pieces leave the judgment too, the rest still judges (%d)" % keys_after.size())
	var hit_center := CENTER_X
	for puff in scattering:
		if bool(puff.get("scatter", false)):
			continue
		_expect(absf(Vector2(puff["center"]).x - hit_center) > Geometry.CONSUME_MIN_RADIUS_PX * 0.5 or bool(puff.get("wisp", false)), "no intact body stays drawn over the scattered spot (x=%.1f)" % Vector2(puff["center"]).x)
	state._wave_clock_msec += 210
	var half_way: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
	var start_shards: Array[Dictionary] = []
	for puff in scattering:
		if bool(puff.get("scatter", false)):
			start_shards.append(puff)
	var mid_shards: Array[Dictionary] = []
	for puff in Presentation.build_puffs(half_way):
		if bool(puff.get("scatter", false)):
			mid_shards.append(puff)
	var every_shard_rose_and_faded := not start_shards.is_empty() and mid_shards.size() == start_shards.size()
	for index in range(mini(start_shards.size(), mid_shards.size())):
		var rise: float = Vector2(start_shards[index]["center"]).y - Vector2(mid_shards[index]["center"]).y
		var faded: bool = Color(mid_shards[index]["color"]).a < Color(start_shards[index]["color"]).a * 0.5 and Color(mid_shards[index]["color"]).a > 0.0
		every_shard_rose_and_faded = every_shard_rose_and_faded and rise > 10.0 and faded
	_expect(every_shard_rose_and_faded, "half way through, every shard has drifted up over 10px and faded below half (%d shards)" % mid_shards.size())
	state._wave_clock_msec += Nimbus.WAVE_SCATTER_MSEC
	var settled := Presentation.build_puffs(state.get_actor_draw_context()["smoke_puffs"][0])
	var settled_shards := 0
	var settled_bodies := 0
	for puff in settled:
		if bool(puff.get("scatter", false)):
			settled_shards += 1
		elif not bool(puff.get("wisp", false)):
			settled_bodies += 1
	_expect(settled_shards == 0 and settled_bodies == bodies, "after the scatter the shards are gone and the rest of the bank remains (%d shards, %d bodies)" % [settled_shards, settled_bodies])
	seed(5151)
	var expected := randi()
	seed(5151)
	_expect(Presentation.build_puffs(wave) == Presentation.build_puffs(wave), "scatter layout is deterministic")
	_expect(randi() == expected, "scattering never touches the global RNG")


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
