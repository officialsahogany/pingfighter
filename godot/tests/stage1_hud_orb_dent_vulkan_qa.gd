extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# HUD 큰 구슬 범퍼 눌림(Claude FX 레인) 실창 Vulkan 증거.
#   before  : 공을 기력구슬 옆에 세워 둔 정지 화면.
#   mid     : 접촉 후 3프레임(최대 깊이) — 눌림 셰이더가 접촉 반구를 안으로 밀고, 공 사본이
#             구슬 위(앞)에 납작하게 보인다.
#   release : 방출 + 뒤울림 + 스플래시 프레임.
# 판정은 프레임버퍼 픽셀: 접촉 반구의 변화 픽셀 수가 반대 반구보다 많고(눌림은 접촉 쪽),
# 공 사본 자리(구슬 안쪽)가 before 보다 밝으며, 방출 프레임에 림 밖 스플래시 픽셀이 있다.
#
# ★스트레치: 부모 하네스는 content scale 을 끄고 캡처하지만(캔버스=프레임버퍼), 제품은
# canvas_items/expand(기준 2020x1246) 로 그린다. BackBufferCopy RECT 는 그 조건에서만 검은
# 사각형이 됐다(실플레이 2026-09-15). 그래서 이 QA 는 기본으로 제품 스트레치를 켠 채 눌림을
# 그리고, 캔버스→프레임버퍼는 root.get_final_transform() 으로 변환해 판정한다.
# HB_FX_NO_STRETCH=1 이면 부모와 같은 무스트레치 조건으로 돈다.

const PRODUCT_CONTENT_SCALE := Vector2i(2020, 1246)
const HudLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")


func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "rally" or _stage != 1:
		return image
	var registry: Object = _main.get("gameplay_modules")
	var builder: Object = _module("ball_update_context")
	var dwell: Object = _module("hud_bumper_dwell_state")
	var dent: Object = _module("hud_orb_dent_presentation")
	var driver: Object = _module("battle_scene_ball_update_driver")
	var context: Dictionary = builder.build_update_context(_main)
	var gauge := Vector2(147, 650)
	var resting := gauge + Vector2(55.0 + float(context.ball_size) * 0.5 + 40.0, 0)
	_main.set("ball_pos", resting)
	_main.set("ball_prev", resting)
	_main.set("ball_vel", Vector2.ZERO)
	dwell.reset()
	dent.reset()
	var before: Image = await super._capture("dent_before")
	var stretch := not OS.has_environment("HB_FX_NO_STRETCH")
	if stretch:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_size = PRODUCT_CONTENT_SCALE
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		await process_frame
		_main.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		before = root.get_texture().get_image()
		_expect(before.save_png(ProjectSettings.globalize_path(_output.path_join("%s_%s_stage1_%dx%d_dent_before.png" % [_tag, _variant, _view.x, _view.y]))) == OK, "save stretched before framebuffer")
	# 캔버스 크기·캔버스→프레임버퍼 변환(무스트레치면 항등).
	var canvas_size: Vector2 = root.get_visible_rect().size
	var to_fb: Transform2D = root.get_final_transform()
	var fb_scale: float = to_fb.get_scale().x
	var layout: Dictionary = Layout.new().build_game_layout(canvas_size, Policy.get_width(_main), 750.0)
	var scale := float(layout.render_scale)
	_expect(not stretch or absf(fb_scale - float(_view.y) / float(PRODUCT_CONTENT_SCALE.y)) < 0.01 or absf(fb_scale - float(_view.x) / float(PRODUCT_CONTENT_SCALE.x)) < 0.01, "product stretch applied (fb_scale=%.3f canvas=%s)" % [fb_scale, canvas_size])
	# 접촉: 왼쪽으로 20px/f 로 발사해 첫 스텝에 기력구슬 오른쪽 림에 닿게 한다.
	_main.set("ball_pos", gauge + Vector2(80, 0))
	_main.set("ball_prev", gauge + Vector2(80, 0))
	_main.set("ball_vel", Vector2(-20, 0))
	_main.set("ball_impact_boost", 1.0)
	driver.update_ball(_main, registry, 1.0 / 60.0)
	_expect(dwell.is_active() and _main.get("ball_vel") == Vector2.ZERO, "production driver parks the ball in the dwell at contact")
	var exit_speed: float = dwell.get_exit_velocity().length()
	_expect(exit_speed > 20.0, "exit velocity stored with the +30 percent boost (%.2f)" % exit_speed)
	# 3프레임 더: 최대 깊이(sink 끝).
	for _i in range(3):
		driver.update_ball(_main, registry, 1.0 / 60.0)
	var snapshot: Dictionary = dwell.get_visual_snapshot()
	_expect(is_equal_approx(float(snapshot.get("depth_px", 0.0)), Dwell.MAX_DEPTH_PX), "physics ball at max dent depth (%.2f)" % float(snapshot.get("depth_px", 0.0)))
	var ball_pos: Vector2 = _main.get("ball_pos")
	_expect(ball_pos.x < gauge.x + 55.0 + float(context.ball_size) * 0.5, "ball centre physically inside the rim during the dwell")
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var mid: Image = root.get_texture().get_image()
	var mid_path := _output.path_join("%s_%s_stage1_%dx%d_dent_mid.png" % [_tag, _variant, _view.x, _view.y])
	_expect(mid.save_png(ProjectSettings.globalize_path(mid_path)) == OK, "save mid-dwell framebuffer")
	var host: Node = dent.get_fx_host()
	var status: Dictionary = host.get_debug_status() if host != null else {}
	_expect(host != null and bool(status.get("active", false)) and bool(status.get("ball_copy_active", false)), "dent host active with ball copy during the dwell")
	_expect(absf(float(status.get("depth_px", 0.0)) - Dwell.MAX_DEPTH_PX * scale) < 0.5, "dent depth in canvas px equals physics depth x render scale")
	_expect(int(status.get("copy_mode", -1)) == BackBufferCopy.COPY_MODE_VIEWPORT, "back buffer copy is the whole viewport (RECT goes black under canvas_items stretch)")
	# 픽셀: 접촉 반구(오른쪽) vs 반대 반구(왼쪽) 변화 픽셀. 프레임버퍼 좌표.
	var center: Vector2 = to_fb * (layout.game_offset + gauge * scale)
	var radius := 55.0 * scale * fb_scale
	var changed_contact := 0
	var changed_far := 0
	var samples := 0
	for y in range(int(center.y - radius), int(center.y + radius) + 1):
		for x in range(int(center.x - radius), int(center.x + radius) + 1):
			var rel := Vector2(x, y) - center
			var dist := rel.length()
			if dist > radius * 0.98 or dist < radius * 0.35:
				continue
			samples += 1
			var a := before.get_pixel(x, y)
			var b := mid.get_pixel(x, y)
			var delta := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if delta > 0.10:
				if rel.x > radius * 0.15:
					changed_contact += 1
				elif rel.x < -radius * 0.15:
					changed_far += 1
	_expect(changed_contact > changed_far * 2 and changed_contact > 60, "dent warps the contact hemisphere far more than the far side (contact=%d far=%d)" % [changed_contact, changed_far])
	# 검은 사각형 반증: 반대 반구는 대부분 그대로여야 한다(RECT 복사 결함이면 전부 바뀐다).
	_expect(changed_far < samples / 8, "far hemisphere mostly untouched, no black quad (far=%d of %d)" % [changed_far, samples])
	# 공 사본: 물리 공 위치(구슬 안쪽)가 before(구슬 림/액체)보다 밝다.
	var ball_px: Vector2 = to_fb * (layout.game_offset + ball_pos * scale)
	var ball_win := 4.0 * scale * fb_scale
	var ball_brighter := 0
	var ball_samples := 0
	for y in range(int(ball_px.y - ball_win), int(ball_px.y + ball_win) + 1):
		for x in range(int(ball_px.x - ball_win), int(ball_px.x + ball_win) + 1):
			ball_samples += 1
			var a := before.get_pixel(x, y)
			var b := mid.get_pixel(x, y)
			if (b.r + b.g + b.b) - (a.r + a.g + a.b) > 0.25:
				ball_brighter += 1
	_expect(ball_brighter > ball_samples / 3, "ball copy drawn above the dented orb (%d/%d brighter)" % [ball_brighter, ball_samples])
	# 방출: 5프레임 더 → 방출 프레임(스플래시·뒤울림).
	for _i in range(5):
		driver.update_ball(_main, registry, 1.0 / 60.0)
	_expect(not dwell.is_active() and _main.get("ball_vel").x > 20.0, "dwell released with the boosted exit velocity")
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var release: Image = root.get_texture().get_image()
	var release_path := _output.path_join("%s_%s_stage1_%dx%d_dent_release.png" % [_tag, _variant, _view.x, _view.y])
	_expect(release.save_png(ProjectSettings.globalize_path(release_path)) == OK, "save release framebuffer")
	status = host.get_debug_status() if host != null else {}
	_expect(bool(status.get("active", false)) and int(status.get("last_splash_serial", 0)) >= 1, "wobble host active with a splash after release")
	_expect(float(status.get("depth_px", 0.0)) < 0.0 or float(status.get("ripple_amp_px", 0.0)) > 0.0, "release frame carries outward wobble or ripple")
	# 방출 프레임에 호스트가 dwell 상태로 굳어 있으면 안 된다(드로어 게이트가 방출 프레임을
	# 건너뛰던 결함: 공 사본이 림에 남고 깊이가 최대치로 남는다).
	_expect(not bool(status.get("ball_copy_active", true)), "ball copy hidden once the physics ball is released")
	_expect(float(status.get("depth_px", 0.0)) < Dwell.MAX_DEPTH_PX * scale * 0.5, "dent depth is not frozen at the max-depth value after release")
	# 스플래시 픽셀: 림 밖 1.3R..1.9R(변형 마스크 1.25R 밖) 접촉 쪽 띠에서 before 보다 밝아진
	# 픽셀. 공 자체(before 의 정지 위치·현재 위치, 발광 포함)는 제외한다. 방울이 띠까지
	# 퍼지도록 실시간 80ms 이상 흘린다(뒤울림 300ms·호스트 유예 200ms 안).
	var spread_start := Time.get_ticks_msec()
	var spread_frames := 0
	while Time.get_ticks_msec() - spread_start < 80 and spread_frames < 30:
		await process_frame
		spread_frames += 1
	await RenderingServer.frame_post_draw
	var spread: Image = root.get_texture().get_image()
	var spread_path := _output.path_join("%s_%s_stage1_%dx%d_dent_spread.png" % [_tag, _variant, _view.x, _view.y])
	_expect(spread.save_png(ProjectSettings.globalize_path(spread_path)) == OK, "save spread framebuffer")
	var ball_radius_px := float(context.ball_size) * 0.5 * scale * fb_scale
	var ball_exclude := ball_radius_px * 2.2
	var ball_before_px: Vector2 = to_fb * (layout.game_offset + resting * scale)
	var ball_now_px: Vector2 = to_fb * (layout.game_offset + _as_vec2(_main.get("ball_pos")) * scale)
	var splash_bright := 0
	var splash_samples := 0
	for y in range(int(center.y - radius * 1.6), int(center.y + radius * 1.6) + 1):
		for x in range(int(center.x + radius * 1.3), int(center.x + radius * 1.9) + 1):
			if x < 0 or y < 0 or x >= spread.get_width() or y >= spread.get_height():
				continue
			var px := Vector2(x, y)
			if px.distance_to(ball_before_px) < ball_exclude or px.distance_to(ball_now_px) < ball_exclude:
				continue
			splash_samples += 1
			var a := before.get_pixel(x, y)
			var b := spread.get_pixel(x, y)
			if (b.r + b.g + b.b) - (a.r + a.g + a.b) > 0.30:
				splash_bright += 1
	_expect(splash_bright > 12, "splash droplets visible outside the rim band (%d/%d)" % [splash_bright, splash_samples])
	print("HB_FX_PIXEL view=", _view, " stretch=", stretch, " fb_scale=", fb_scale, " canvas=", canvas_size,
		" contact=", changed_contact, " far=", changed_far, " samples=", samples,
		" ball_copy=", ball_brighter, "/", ball_samples, " splash=", splash_bright, "/", splash_samples,
		" spread_frames=", spread_frames, " exit=", exit_speed,
		" host=", status, " mid=", mid_path, " release=", release_path)
	# 초식구슬 스프링(2026-09-16): 맨 오른쪽 초식구슬에 오른쪽 위에서 내려오는 공 → 6px 눌림,
	# 덴트 호스트가 작은 구슬 기하(r 24)를 쓰고, 방출은 오른쪽 위(실점 방향 아님).
	for _i in range(24):
		await process_frame
	dwell.reset()
	dent.reset()
	var skill_centers: Array = HudLayout.get_field_anchors(Policy.get_width(_main), 750.0, str(_main.get("selected_character_type") if _main.get("selected_character_type") != null else "smasher")).skill_orb_centers
	var skill_orb: Vector2 = skill_centers[skill_centers.size() - 1] if not skill_centers.is_empty() else Vector2(249, 604)
	var skill_radius: float = HudLayout.PLAYER_SKILL_ORB_RADIUS
	var skill_start: Vector2 = skill_orb + Vector2(skill_radius + 30.0, -(skill_radius + 30.0)) * 0.7071 * 1.6
	_main.set("ball_pos", skill_start)
	_main.set("ball_prev", skill_start)
	_main.set("ball_vel", Vector2.ZERO)
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var skill_before: Image = root.get_texture().get_image()
	_main.set("ball_vel", Vector2(-12.0, 12.0))
	var skill_hit := false
	for _i in range(8):
		driver.update_ball(_main, registry, 1.0 / 60.0)
		if dwell.is_active():
			skill_hit = true
			break
	_expect(skill_hit and str(dwell.get_visual_snapshot().get("obstacle_id", "")).begins_with("skill_orb_"), "production driver parks the ball in the skill orb spring dwell")
	var skill_exit: Vector2 = dwell.get_exit_velocity()
	_expect(skill_exit.y < 0.0 and skill_exit.x > 0.0 and is_equal_approx(skill_exit.length(), Vector2(-12.0, 12.0).length()), "skill orb exit velocity goes up-right at the incoming speed (%s)" % str(skill_exit))
	for _i in range(2):
		driver.update_ball(_main, registry, 1.0 / 60.0)
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var skill_mid: Image = root.get_texture().get_image()
	var skill_mid_path := _output.path_join("%s_%s_stage1_%dx%d_dent_skill_mid.png" % [_tag, _variant, _view.x, _view.y])
	_expect(skill_mid.save_png(ProjectSettings.globalize_path(skill_mid_path)) == OK, "save skill orb mid-dwell framebuffer")
	var skill_status: Dictionary = host.get_debug_status() if host != null else {}
	_expect(bool(skill_status.get("active", false)) and bool(skill_status.get("ball_copy_active", false)), "dent host active with ball copy on the skill orb")
	_expect(absf(float(skill_status.get("orb_radius_px", 0.0)) - skill_radius * scale) < 0.5, "dent host uses the skill orb radius (%.2f vs %.2f)" % [float(skill_status.get("orb_radius_px", 0.0)), skill_radius * scale])
	_expect(absf(float(skill_status.get("depth_px", 0.0)) - Dwell.SKILL_ORB_MAX_DEPTH_PX * scale) < 0.5, "skill orb dent depth (profile) x render scale (%.2f)" % float(skill_status.get("depth_px", 0.0)))
	var skill_center_px: Vector2 = to_fb * (layout.game_offset + skill_orb * scale)
	var skill_radius_px := skill_radius * scale * fb_scale
	var skill_changed := 0
	var skill_samples := 0
	for y in range(int(skill_center_px.y - skill_radius_px), int(skill_center_px.y + skill_radius_px) + 1):
		for x in range(int(skill_center_px.x - skill_radius_px), int(skill_center_px.x + skill_radius_px) + 1):
			if Vector2(x, y).distance_to(skill_center_px) > skill_radius_px:
				continue
			skill_samples += 1
			var a := skill_before.get_pixel(x, y)
			var b := skill_mid.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.10:
				skill_changed += 1
	_expect(skill_changed > skill_samples / 12 and skill_changed < skill_samples * 0.7, "skill orb pixels dented but not blanked (%d/%d)" % [skill_changed, skill_samples])
	for _i in range(6):
		driver.update_ball(_main, registry, 1.0 / 60.0)
	_expect(not dwell.is_active() and _main.get("ball_vel").y < 0.0, "skill orb releases the ball upward")
	print("HB_FX_SKILL orb=", skill_orb, " exit=", skill_exit, " changed=", skill_changed, "/", skill_samples, " host=", skill_status, " mid=", skill_mid_path)
	for _i in range(24):
		await process_frame
	# 주머니 굴림(군집 탈출, 2026-09-16): 기력구슬 꼭대기와 바로 위 초식구슬 사이에서 위로 쏘아
	# 덫 핑퐁을 만들고, 5회째 접촉의 눌림이 허브 테두리 굴림으로 이어져 오른쪽 위로 빠져나가는
	# 것을 제품 드라이버로 돌린다. 굴림 중간 프레임을 캡처해 덴트 호스트가 허브(r 55) 위에서
	# 굴림 깊이(4px)로 살아 있고 공 사본이 그려지는지 본다.
	dwell.reset()
	dent.reset()
	var hits: Object = _module("hud_obstacle_hit_state")
	if hits != null and hits.has_method("reset"):
		hits.reset()
	var top_orb: Vector2 = skill_centers[0] if not skill_centers.is_empty() else Vector2(149, 533)
	for c: Vector2 in skill_centers:
		if c.y < top_orb.y:
			top_orb = c
	var trap_start := Vector2(top_orb.x, (top_orb.y + skill_radius + gauge.y - 55.0) * 0.5)
	_main.set("ball_pos", trap_start)
	_main.set("ball_prev", trap_start)
	_main.set("ball_vel", Vector2(0.0, -10.0))
	_main.set("ball_impact_boost", 1.0)
	var roll_started_frame := -1
	for frame in range(120):
		driver.update_ball(_main, registry, 1.0 / 60.0)
		if dwell.is_pocket_roll():
			roll_started_frame = frame
			break
	_expect(roll_started_frame >= 0, "production driver reaches the pocket roll from the gauge/skill-orb trap (frame %d)" % roll_started_frame)
	var roll_frames_total := float(dwell.get_total_frames())
	# hold 끝 + 굴림 절반: 허브 오른쪽 위 테두리를 굴러가는 중.
	var roll_mid_steps := int(Dwell.HOLD_END_FRAME + (roll_frames_total - Dwell.HOLD_END_FRAME) * 0.5)
	for _i in range(roll_mid_steps):
		driver.update_ball(_main, registry, 1.0 / 60.0)
	var roll_snapshot: Dictionary = dwell.get_visual_snapshot()
	_expect(str(roll_snapshot.get("phase", "")) == Dwell.PHASE_ROLL and str(roll_snapshot.get("obstacle_id", "")) == "player_gauge", "mid-roll snapshot rides the hub (%s)" % str(roll_snapshot.get("phase", "")))
	var roll_ball: Vector2 = _main.get("ball_pos")
	_expect(absf(roll_ball.distance_to(gauge) - (55.0 + float(context.ball_size) * 0.5 - Dwell.POCKET_ROLL_DEPTH_PX)) < 0.5 and roll_ball.x > gauge.x, "mid-roll ball sits on the hub rim at roll depth, right of centre (%s)" % str(roll_ball))
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var roll_mid: Image = root.get_texture().get_image()
	var roll_mid_path := _output.path_join("%s_%s_stage1_%dx%d_dent_pocket_roll_mid.png" % [_tag, _variant, _view.x, _view.y])
	_expect(roll_mid.save_png(ProjectSettings.globalize_path(roll_mid_path)) == OK, "save pocket roll mid framebuffer")
	var roll_status: Dictionary = host.get_debug_status() if host != null else {}
	_expect(bool(roll_status.get("active", false)) and bool(roll_status.get("ball_copy_active", false)), "dent host active with ball copy during the roll")
	_expect(absf(float(roll_status.get("orb_radius_px", 0.0)) - 55.0 * scale) < 0.5, "roll dent host uses the hub radius (%.2f)" % float(roll_status.get("orb_radius_px", 0.0)))
	_expect(absf(float(roll_status.get("depth_px", 0.0)) - Dwell.POCKET_ROLL_DEPTH_PX * scale) < 0.5, "roll dent depth is the roll depth x render scale (%.2f)" % float(roll_status.get("depth_px", 0.0)))
	# 공 사본 자리(굴림 중 공 위치)가 before(공이 오른쪽에 쉬던 화면) 보다 달라졌다.
	var roll_ball_px: Vector2 = to_fb * (layout.game_offset + roll_ball * scale)
	var roll_ball_radius_px := float(context.ball_size) * 0.5 * scale * fb_scale
	var roll_changed := 0
	var roll_samples := 0
	for y in range(int(roll_ball_px.y - roll_ball_radius_px), int(roll_ball_px.y + roll_ball_radius_px) + 1):
		for x in range(int(roll_ball_px.x - roll_ball_radius_px), int(roll_ball_px.x + roll_ball_radius_px) + 1):
			if Vector2(x, y).distance_to(roll_ball_px) > roll_ball_radius_px:
				continue
			roll_samples += 1
			var a := before.get_pixel(x, y)
			var b := roll_mid.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.10:
				roll_changed += 1
	_expect(roll_changed > roll_samples / 4, "rolling ball copy visible on the hub rim (%d/%d)" % [roll_changed, roll_samples])
	var released := false
	for _i in range(int(roll_frames_total) + 2):
		driver.update_ball(_main, registry, 1.0 / 60.0)
		if not dwell.is_active():
			released = true
			break
	var roll_exit: Vector2 = _main.get("ball_vel")
	_expect(released and roll_exit.x > 0.0 and roll_exit.y < 0.0, "pocket roll releases the ball up-right into the field (%s)" % str(roll_exit))
	_main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var roll_release: Image = root.get_texture().get_image()
	var roll_release_path := _output.path_join("%s_%s_stage1_%dx%d_dent_pocket_roll_release.png" % [_tag, _variant, _view.x, _view.y])
	_expect(roll_release.save_png(ProjectSettings.globalize_path(roll_release_path)) == OK, "save pocket roll release framebuffer")
	print("HB_FX_POCKET_ROLL start_frame=", roll_started_frame, " total=", roll_frames_total, " mid_ball=", roll_ball, " changed=", roll_changed, "/", roll_samples, " host=", roll_status, " exit=", roll_exit, " mid=", roll_mid_path)
	for _i in range(24):
		await process_frame
	dwell.reset()
	dent.reset()
	_main.set("ball_pos", Vector2(Policy.get_width(_main) * 0.5, 375))
	_main.set("ball_prev", _main.get("ball_pos"))
	_main.set("ball_vel", Vector2.ZERO)
	context.clear()
	registry = null
	builder = null
	dwell = null
	dent = null
	driver = null
	host = null
	return await super._capture("rally")


static func _as_vec2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO
