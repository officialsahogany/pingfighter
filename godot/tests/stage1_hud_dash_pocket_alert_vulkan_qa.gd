extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 활주구슬 주머니 경고(Claude FX 레인, 2026-09-27) 실창 Vulkan 증거. 제품 스트레치(canvas_items/expand, 기준
# 2020x1246)로 그리고 캔버스→프레임버퍼는 root.get_final_transform() 으로 변환해 판정한다.
#   idle    : 공이 주머니에서 솟는 중(갇힘 아님) → 경고 없음. 기준 화면.
#   alert   : 같은 자리에서 떨어지는 중 → 경고가 선 뒤(무장·페이드 인 이후 실시간 260ms).
#   alert_b : 90ms 뒤 한 장 더 — 맥동·진행파가 살아 있으면 경고 영역이 달라진다.
#   lod_a/b : 정적 HUD LOD(고주사율 LOD 강제) — 경고는 그대로 그려지고(빛 픽셀 > 0) 두 장이 같다(맥동 없음).
#   rescue  : 실 활주 접촉 → 실 드라이버 한 틱(반동 발사) → 구출 피어남(구슬 후광이 idle 보다 밝다), 문구는 사라진다.
# 판정 영역(프레임버퍼 px): 경고 문구 띠(구슬 위 오른쪽), 구슬 후광 고리(1.08R..1.45R, 화살 쪽 제외), 화살 띠(구슬 왼쪽
# 아래 호 앞), 전장 밖 오른쪽 띠(클립 누출 = 0, 띠가 없으면 NOT_APPLICABLE 로 기록).

const PRODUCT_CONTENT_SCALE := Vector2i(2020, 1246)
const HudLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Alert := preload("res://scripts/effects/hud_dash_pocket_alert_presentation.gd")
const AlertHost := preload("res://scripts/effects/hud_dash_pocket_alert_fx_host.gd")
const BallRenderInterpolation := preload("res://scripts/ball/ball_render_interpolation.gd")

const LUMA_DELTA := 0.10


func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "rally" or _stage != 1:
		return image
	await _run_pocket_alert_qa()
	return image


func _run_pocket_alert_qa() -> void:
	var registry: Object = _main.get("gameplay_modules")
	var alert: Object = _module("hud_dash_pocket_alert_presentation")
	var driver: Object = _module("battle_scene_ball_update_driver")
	var hits: Object = _module("hud_obstacle_hit_state")
	var dwell: Object = _module("hud_bumper_dwell_state")
	_expect(alert != null, "boot prewarm created the pocket alert presentation")
	if alert == null:
		return
	var host: Node = alert.get_fx_host()
	_expect(host != null and not host.visible, "boot prewarm attached the hidden alert host before the first alert")
	var width := Policy.get_width(_main)
	var anchors: Dictionary = HudLayout.get_field_anchors(width, 750.0, "smasher")
	var orb: Vector2 = anchors.player_dash_center
	var orb_r := float(HudLayout.PILLAR_ORB_RADIUS_BASE)
	var pocket := Vector2(width - 18.0, 640.0)
	# 제품 스트레치.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size = PRODUCT_CONTENT_SCALE
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var previous_max_fps := Engine.max_fps
	# idle: 솟는 공.
	dwell.reset()
	hits.reset()
	alert.reset()
	_place_ball(pocket, Vector2(0.5, -9.0))
	var idle := await _frame_after(120, "pocket_idle")
	_expect(host != null and not host.visible, "a rising pocket ball raises no alert")
	var canvas_size: Vector2 = root.get_visible_rect().size
	var to_fb: Transform2D = root.get_final_transform()
	var fb_scale: float = to_fb.get_scale().x
	var layout: Dictionary = Layout.new().build_game_layout(canvas_size, width, 750.0)
	var scale := float(layout.render_scale)
	var offset: Vector2 = layout.game_offset
	var orb_px: Vector2 = to_fb * (offset + orb * scale)
	var orb_r_px := orb_r * scale * fb_scale
	# alert: 떨어지는 공(주머니).
	_place_ball(pocket, Vector2(1.5, 7.0))
	var lit := await _frame_after(260, "pocket_alert")
	_expect(host != null and host.visible and is_equal_approx(float(alert.get_level()), 1.0), "falling pocket ball raises the full alert through the production drawer (level %.2f)" % float(alert.get_level()))
	var status: Dictionary = host.get_debug_status() if host != null else {}
	var clip_origin_fb: Vector2 = to_fb * Rect2(status.get("clip_rect", Rect2())).position
	var text_rect_fb := _union_fb(to_fb, Rect2(status.get("headline_rect", Rect2())), Rect2(status.get("call_rect", Rect2())), clip_origin_fb)
	var chevron_rects: Array = status.get("chevron_rects", [])
	var chevron_rect_fb := Rect2()
	for rect_value in chevron_rects:
		var rect_fb := _rect_fb(to_fb, rect_value, clip_origin_fb)
		chevron_rect_fb = rect_fb if not chevron_rect_fb.has_area() else chevron_rect_fb.merge(rect_fb)
	var text_changed := _count_changed(idle, lit, text_rect_fb.grow(2.0))
	var text_red := _count_red_text(lit, text_rect_fb)
	var halo := _count_halo(idle, lit, orb_px, orb_r_px, chevron_rect_fb)
	var chevron_lit := _count_brighter(idle, lit, chevron_rect_fb, 0.12)
	_expect(text_changed > 400, "warning lines drawn on the right above the orb (%d px)" % text_changed)
	_expect(text_red > 40, "headline reads in warning red (%d px)" % text_red)
	_expect(halo > 150, "warm halo around the dash orb (%d px)" % halo)
	_expect(chevron_lit > 40, "light chevrons lead into the orb (%d px)" % chevron_lit)
	_expect(text_rect_fb.end.y < orb_px.y - orb_r_px, "warning lines sit above the orb in the framebuffer")
	# 벽에 붙은 공 자체의 발광 입자는 원래 전장 가장자리를 넘는다(경고와 무관, 4차 실행 실측 244px 전부 공 반경 78px
	# 안) → 공 주변 원은 빼고, 나머지 띠(후광·물결·위험 빛 기둥이 벽 너머로 뻗는 높이)에서 누출 0 을 단언한다.
	var ball_px: Vector2 = to_fb * (offset + pocket * scale)
	var ball_exclude := 90.0 * fb_scale
	var leak := _outside_right_leak(idle, lit, offset, width, scale, to_fb, ball_px, ball_exclude)
	if leak >= 0:
		_expect(leak == 0, "nothing leaks past the playfield right edge (GRT-045) (%d px)" % leak)
	# 맥동·진행파가 살아 있다(공 자체의 반짝임은 판정에서 뺀다).
	var lit_b := await _frame_after(90, "pocket_alert_b")
	var animated := _count_changed(lit, lit_b, chevron_rect_fb.merge(Rect2(orb_px - Vector2(orb_r_px, orb_r_px) * 1.5, Vector2(orb_r_px, orb_r_px) * 3.0)), ball_px, ball_exclude)
	_expect(animated > 20, "pulse and chevron wave animate between frames (%d px)" % animated)
	# 정적 LOD(고주사율 LOD 강제): 그려지되 멈춰 있다.
	Engine.max_fps = 144
	var lod_a := await _frame_after(140, "pocket_alert_static_lod_a")
	var lod_b := await _frame_after(90, "pocket_alert_static_lod_b")
	var lod_status: Dictionary = host.get_debug_status() if host != null else {}
	Engine.max_fps = previous_max_fps
	_expect(bool(lod_status.get("static_lod", false)), "high-refresh LOD reaches the alert host as static LOD")
	var lod_lit := _count_halo(idle, lod_a, orb_px, orb_r_px, chevron_rect_fb) + _count_brighter(idle, lod_a, chevron_rect_fb, 0.12)
	# 멈춤 판정은 문구·화살 띠만(구슬 액체는 셰이더 시간으로 움직일 수 있어 뺀다).
	var lod_frozen := _count_changed(lod_a, lod_b, chevron_rect_fb.grow(4.0), ball_px, ball_exclude) + _count_changed(lod_a, lod_b, text_rect_fb.grow(2.0), ball_px, ball_exclude)
	_expect(lod_lit > 150, "static LOD still draws the halo and chevrons (%d px)" % lod_lit)
	_expect(lod_frozen <= 6, "static LOD is frame-stable (%d px changed)" % lod_frozen)
	# 구출: 실 활주 접촉 → 실 드라이버 한 틱 → 반동 발사.
	_place_ball(pocket, Vector2(1.5, 7.0))
	await _frame_after(60, "pocket_alert_before_rescue")
	hits.register_paddle_hit("player_dash", "dash", -1, Time.get_ticks_msec())
	driver.update_ball(_main, registry, 1.0 / 60.0)
	var launched: Vector2 = _as_vec2(_main.get("ball_vel"))
	_expect(launched.y < 0.0, "production driver launches the pocket ball upward on the dash contact (%s)" % [launched])
	# 물리를 멈춘 채(프로세스 꺼짐) 발사된 공 자리에서 구출 피어남만 본다. 피어남(420ms)이 시작된 첫 드로우를 바로
	# 잡는다 — 실시간 대기 + PNG 저장 시간이 끼면 부하 큰 기계에서 판정 시각이 피어남 뒤로 밀린다(1차 실행 실측).
	var flare := -1.0
	for _frame in range(12):
		_main.queue_redraw()
		await process_frame
		flare = float(alert.get_clear_flare_progress(Time.get_ticks_msec()))
		if flare >= 0.0:
			break
	var trapped_after_launch := bool(alert.is_trapped())
	var rescue := await _frame_after(0, "pocket_rescue_flare", 1)
	_expect(flare >= 0.0 and not trapped_after_launch, "rescue by the dash recoil shows the clear flare (%.2f)" % flare)
	var bloom := _count_brighter(idle, rescue, Rect2(orb_px - Vector2(orb_r_px, orb_r_px) * 1.3, Vector2(orb_r_px, orb_r_px) * 2.6), 0.18)
	_expect(bloom > 200, "the orb blooms brighter than idle on the rescue (%d px)" % bloom)
	# 문구는 구출 뒤 CLEAR_FADE_OUT_MSEC(110ms) 안에 사라지고, 피어남(420ms)은 그 뒤에도 남는다.
	# 문구 소멸은 붉은 헤드라인 글자 픽셀로 잰다(피어남의 금빛이 문구 영역까지 번져 "바뀐 픽셀"은 남는다, 3차 실행 실측).
	var rescue_late := await _frame_after(int(Alert.CLEAR_FADE_OUT_MSEC) + 40, "pocket_rescue_late")
	var text_after := _count_red_text(rescue_late, text_rect_fb)
	_expect(text_after <= maxi(8, text_red / 10), "red warning text is gone after the rescue fade (%d red px, alert had %d)" % [text_after, text_red])
	_expect(float(alert.get_clear_flare_progress(Time.get_ticks_msec())) >= 0.0 or host == null or not host.visible, "the bloom outlives the text fade or has just ended")
	print("HB_FX_POCKET_ALERT view=", _view, " fb_scale=", fb_scale, " canvas=", canvas_size,
		" text=", text_changed, " red=", text_red, " halo=", halo, " chevrons=", chevron_lit, " animated=", animated,
		" lod_lit=", lod_lit, " lod_frozen=", lod_frozen, " bloom=", bloom, " text_after=", text_after,
		" leak=", str(leak) if leak >= 0 else "NOT_APPLICABLE", " host=", status)
	# 정리: 하네스의 다음 캡처(벽 섬광)가 쓰는 자리로 돌린다.
	alert.reset()
	dwell.reset()
	hits.reset()
	_place_ball(Vector2(width - 50.0, 375.0), Vector2.ZERO)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO


func _place_ball(pos: Vector2, vel: Vector2) -> void:
	_main.set("ball_active", true)
	_main.set("ball_pos", pos)
	_main.set("ball_prev", pos)
	_main.set("ball_vel", vel)
	_main.set("skip_ball_motion_step", false)
	_main.set("ball_impact_boost", 1.0)
	# 렌더 보간(ball_pos_prev + 리셋 플래그)도 물리 위치로 맞춘다. 물리가 멈춘 하네스에서 이걸 빼면 공이 옛 보간 자리에
	# 그려져 판정 영역을 가로지른다(3차 실행 실측: 정적 LOD 멈춤 판정 2284px 가 전부 공).
	BallRenderInterpolation.reset_ball_interpolation_on_owner(_main)


# 실시간 msec 동안 다시 그린 뒤 프레임버퍼를 읽어 저장한다(경고 시계가 실시간 ms 라 프레임 수가 아니라 시간으로 흘린다).
func _frame_after(msec: int, label: String, min_frames: int = 3) -> Image:
	var start := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - start < msec or frames < min_frames:
		_main.queue_redraw()
		await process_frame
		frames += 1
		if frames > 600:
			break
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path := _output.path_join("%s_%s_stage1_%dx%d_%s.png" % [_tag, _variant, _view.x, _view.y, label])
	_expect(image != null and image.save_png(ProjectSettings.globalize_path(path)) == OK, "save " + label)
	print("HB_FX_POCKET_CAPTURE ", path)
	return image


func _rect_fb(to_fb: Transform2D, rect_value: Variant, clip_origin_fb: Vector2) -> Rect2:
	var rect: Rect2 = rect_value
	var fb_scale := to_fb.get_scale().x
	return Rect2(clip_origin_fb + rect.position * fb_scale, rect.size * fb_scale)


func _union_fb(to_fb: Transform2D, a: Rect2, b: Rect2, clip_origin_fb: Vector2) -> Rect2:
	return _rect_fb(to_fb, a, clip_origin_fb).merge(_rect_fb(to_fb, b, clip_origin_fb))


func _in_bounds(image: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height()


func _count_changed(a: Image, b: Image, rect: Rect2, exclude_center: Vector2 = Vector2.INF, exclude_radius: float = 0.0) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y) + 1):
		for x in range(int(rect.position.x), int(rect.end.x) + 1):
			if not _in_bounds(a, x, y):
				continue
			if exclude_center != Vector2.INF and Vector2(x, y).distance_to(exclude_center) < exclude_radius:
				continue
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > LUMA_DELTA:
				count += 1
	return count


func _count_brighter(a: Image, b: Image, rect: Rect2, threshold: float) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y) + 1):
		for x in range(int(rect.position.x), int(rect.end.x) + 1):
			if not _in_bounds(a, x, y):
				continue
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if (q.r + q.g + q.b) - (p.r + p.g + p.b) > threshold:
				count += 1
	return count


func _count_red_text(image: Image, rect: Rect2) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y) + 1):
		for x in range(int(rect.position.x), int(rect.end.x) + 1):
			if not _in_bounds(image, x, y):
				continue
			var p := image.get_pixel(x, y)
			if p.r > 0.85 and p.r - p.g > 0.30 and p.r - p.b > 0.35:
				count += 1
	return count


# 후광 고리(1.08R..1.45R) 중 화살 띠를 뺀 곳에서 따뜻하게 밝아진 픽셀.
func _count_halo(a: Image, b: Image, center: Vector2, radius: float, exclude: Rect2) -> int:
	var count := 0
	var outer := radius * 1.45
	for y in range(int(center.y - outer), int(center.y + outer) + 1):
		for x in range(int(center.x - outer), int(center.x + outer) + 1):
			if not _in_bounds(a, x, y):
				continue
			var d := Vector2(x, y).distance_to(center)
			if d < radius * 1.08 or d > outer or exclude.grow(4.0).has_point(Vector2(x, y)):
				continue
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if (q.r + q.g) - (p.r + p.g) > 0.10 and q.r >= q.b:
				count += 1
	return count


# 전장 오른쪽 밖 띠(프레임버퍼)에서 바뀐 픽셀. 띠가 없으면 -1.
func _outside_right_leak(a: Image, b: Image, offset: Vector2, width: float, scale: float, to_fb: Transform2D, exclude_center: Vector2, exclude_radius: float) -> int:
	var right_edge: Vector2 = to_fb * (offset + Vector2(width, 0.0) * scale)
	var bottom: Vector2 = to_fb * (offset + Vector2(width, 750.0) * scale)
	var band_start := int(ceilf(right_edge.x)) + 1
	if band_start >= a.get_width() - 1:
		return -1
	# 구슬 위 문구 띠부터 바닥선까지(후광 1.8R·위험 빛 기둥이 벽 너머로 뻗는 높이).
	var top: Vector2 = to_fb * (offset + Vector2(width, 480.0) * scale)
	return _count_changed(a, b, Rect2(Vector2(band_start, top.y), Vector2(a.get_width() - band_start, bottom.y - top.y)), exclude_center, exclude_radius)


func _as_vec2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO
