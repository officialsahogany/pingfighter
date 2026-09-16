extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Player := preload("res://scripts/characters/viper_player_controller.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")
const Sprite := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const StatusDraw := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const Flare := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const OUTPUT := "res://../docs/qa_evidence/ricochet_slash_20260914"

class IntensityCounter:
	extends RefCounted
	var hits := 0
	func register_hit(_who: String) -> void:
		hits += 1
	func get_last_hit_by() -> String:
		return "player" if hits > 0 else ""

class QaCanvas:
	extends Node2D
	var fixture: Dictionary
	var scene: Dictionary
	var actor: Dictionary
	var label := ""
	var tooltip_visible := false
	var capsule_overlay := false
	var previous_pos := Vector2.ZERO
	var previous_direction := Vector2.RIGHT
	var previous_ball := Vector2.ZERO
	var contact_ball := Vector2.ZERO
	var measure_fx := false
	var show_chaos := false
	var flick_arrow := Vector2.ZERO
	var fx_samples_usec: Array[int] = []
	var sprite := Sprite.new()
	var tooltip := Tooltip.new()
	var status_draw := StatusDraw.new()
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 760, 750), Color(0.035, 0.06, 0.10))
		draw_line(Vector2(8, 0), Vector2(8, 750), Color(0.20, 0.32, 0.44), 2.0)
		draw_line(Vector2(752, 0), Vector2(752, 750), Color(0.20, 0.32, 0.44), 2.0)
		var pos: Vector2 = fixture.player_pos
		var rect := Rect2(pos + Vector2(-2.5, -98.0), Vector2(160, 160))
		sprite.draw(self, actor, rect, false, pos, Vector2(155, 50), Vector2.ZERO)
		draw_rect(Rect2(pos, Vector2(155, 50)), Color(0.35, 0.7, 0.8, 0.4), false)
		var boss_pos: Vector2 = fixture.context.boss_pos
		draw_rect(Rect2(boss_pos, Vector2(100, 40)), Color(0.5, 0.18, 0.2))
		draw_circle(scene.ball_pos, 14.3, Color(0.90, 0.96, 1.0))
		if show_chaos:
			fixture.runtime.fx_host_controller.sync_chaos_spear_fx(fixture.runtime, self, Vector2.ZERO,
				{"game_offset": Vector2.ZERO, "render_scale": 1.0}, fixture.runtime.chaos_spear_effect_renderer,
				45.0, 16.8, 21.6, 180.0, 25.2, 220.0)
		if flick_arrow != Vector2.ZERO:
			draw_line(scene.ball_pos, scene.ball_pos + flick_arrow * 65.0, Color(1.0, 0.85, 0.3), 3.0, true)
			draw_circle(scene.ball_pos + flick_arrow * 65.0, 4, Color(1.0, 0.85, 0.3))
		if measure_fx:
			var started := Time.get_ticks_usec()
			fixture.runtime.ricochet_slash_state.draw_effects(self)
			fx_samples_usec.append(Time.get_ticks_usec() - started)
		else:
			fixture.runtime.ricochet_slash_state.draw_effects(self)
		if capsule_overlay:
			var p: Dictionary = fixture.runtime.ricochet_slash_state.projectiles[0]
			_draw_capsule(previous_pos, previous_direction, Color(0.15, 0.9, 0.95), 3.0)
			_draw_capsule(p.pos, p.vel.normalized(), Color(1.0, 0.65, 0.15), 1.5)
			draw_line(previous_pos + previous_direction * 26.0, p.pos + p.vel.normalized() * 26.0, Color(0.35, 1.0, 0.5), 1.5, true)
			draw_line(previous_ball, contact_ball, Color(0.95, 0.45, 0.8), 1.5, true)
			draw_arc(previous_ball, 14.3, 0, TAU, 32, Color(0.95, 0.45, 0.8), 1.5, true)
			draw_arc(contact_ball, 14.3, 0, TAU, 32, Color(1.0, 0.8, 0.95), 1.5, true)
			draw_string(ThemeDB.fallback_font, Vector2(24, 52), "청록: 이전 캡슐 / 주황: 현재 캡슐 / 초록: 앞끝 스윕", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color.WHITE)
			draw_string(ThemeDB.fallback_font, Vector2(24, 74), "분홍 선: 이전 공 → 접촉 입력 위치 / 흰 공: 정상 스텝 후", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color.WHITE)
		status_draw.draw_boss_status_overlays(self, fixture.deps.status_effect_state.get_actor_draw_context(), boss_pos, Vector2(100, 40), 40.0, Vector2.ZERO)
		draw_string(ThemeDB.fallback_font, Vector2(24, 28), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)
		if tooltip_visible:
			tooltip._draw_tooltip(self, {"scale_factor": 1.0, "view_size": Vector2(760,750), "mouse_pos": Vector2(330,260), "selected_character_type": "viper", "special_gauge": fixture.special_gauge}, fixture.skill_config.get_skill_data("ricochet_slash"))
	func _draw_capsule(center: Vector2, direction: Vector2, color: Color, stroke: float) -> void:
		var radius: float = fixture.runtime.ricochet_slash_state.PROJECTILE_RADIUS
		var back: Vector2 = center - direction * fixture.runtime.ricochet_slash_state.CAPSULE_BACK
		var front: Vector2 = center + direction * fixture.runtime.ricochet_slash_state.CAPSULE_FRONT
		var normal := direction.orthogonal() * radius
		draw_line(back + normal, front + normal, color, stroke, true)
		draw_line(back - normal, front - normal, color, stroke, true)
		draw_arc(front, radius, direction.angle() - PI * 0.5, direction.angle() + PI * 0.5, 24, color, stroke, true)
		draw_arc(back, radius, direction.angle() + PI * 0.5, direction.angle() + PI * 1.5, 24, color, stroke, true)

var f: Dictionary
var scene: Dictionary
var canvas: QaCanvas
var controller := Player.new()
var motion := Motion.new()
var textures: Dictionary
var frame := 0
var rs4 := false
var rs5 := false
var rs6 := false
var rs7 := false
var rs8 := false
var rs8_case_frame := 0
var rs11 := false
var fx1 := false
var fx2 := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	rs4 = OS.get_cmdline_user_args().has("--rs4")
	rs5 = OS.get_cmdline_user_args().has("--rs5")
	rs6 = OS.get_cmdline_user_args().has("--rs6")
	rs7 = OS.get_cmdline_user_args().has("--rs7")
	rs8 = OS.get_cmdline_user_args().has("--rs8")
	rs11 = OS.get_cmdline_user_args().has("--rs11")
	fx1 = OS.get_cmdline_user_args().has("--fx1")
	fx2 = OS.get_cmdline_user_args().has("--fx2")
	if DisplayServer.get_name() == "headless":
		push_error("RS1 requires windowed Vulkan")
		quit(1)
		return
	root.size = Vector2i(760, 750)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	f = Support.new().make_fixture()
	f.skill_config.equipped_skills = ["ricochet_slash"]
	f.deps.status_effect_state = Status.new()
	f.deps.dash_state = Dash.new()
	if rs4 or rs5 or rs6 or rs7 or rs8 or rs11 or fx1 or fx2:
		f.deps.motion_stepper = BallStepper.new()
		f.deps.ball_physics = BallPhysics.new()
	if rs5 or rs6 or rs7 or rs8 or rs11 or fx1 or fx2:
		f.deps.wall_bounce_controller = WallBounce.new()
		f.deps.audio = null
	if rs6 or rs7 or rs8 or rs11:
		f.deps.ball_intensity = IntensityCounter.new()
	textures = {
		"player_attack_left_sheet": Loader.load_texture("res://assets/sprites/characters/viper/viper_subculture_left_attack_sheet.png"),
		"player_attack_right_sheet": Loader.load_texture("res://assets/sprites/characters/viper/viper_subculture_right_attack_sheet.png"),
		"player_walk_left_texture": Loader.load_texture("res://assets/sprites/characters/viper/viper_subculture_left_walk_sheet.png"),
		"player_walk_right_texture": Loader.load_texture("res://assets/sprites/characters/viper/viper_subculture_right_walk_sheet.png"),
		"player_idle_sprite_texture": Loader.load_texture("res://assets/sprites/characters/viper/viper_subculture_idle_sheet.png"),
		"player_idle_grid_cols": 4, "player_idle_grid_rows": 2, "player_idle_frame_count": 8,
		"player_walk_direction": 1,
		"player_directional_attack_grid_cols": 4, "player_directional_attack_grid_rows": 2,
	}
	for key in textures:
		if key.ends_with("sheet") or key.ends_with("texture"):
			if textures[key] == null:
				push_error("RS1 missing production texture " + key)
				quit(1)
				return
	Flare.prewarm()
	f.runtime.wall_leap_state._blade_trail_texture = Loader.load_texture(f.runtime.wall_leap_state.BLADE_TRAIL_TEXTURE_PATH)
	f.runtime.wall_leap_state._blade_burst_texture = Loader.load_texture(f.runtime.wall_leap_state.BLADE_BURST_TEXTURE_PATH)
	f.runtime.ricochet_slash_state.bind_prewarmed_assets(f.runtime.wall_leap_state)
	scene = {"ball_pos": Vector2(100,300), "ball_vel": Vector2(0,7), "ball_active": true, "special_gauge": 500.0}
	canvas = QaCanvas.new()
	canvas.fixture = f
	canvas.scene = scene
	canvas.actor = textures
	root.add_child(canvas)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if rs8:
		f.runtime.ricochet_slash_state.prewarm_runtime_nodes(canvas)
		await capture_rs8()
		return
	if rs11:
		f.runtime.ricochet_slash_state.prewarm_runtime_nodes(canvas)
		f.runtime.fx_host_controller.prewarm_viper_fx_host_step(f.runtime, canvas, 0)
		await capture_rs11()
		return
	if rs7:
		f.runtime.ricochet_slash_state.prewarm_runtime_nodes(canvas)
		f.runtime.fx_host_controller.prewarm_viper_fx_host_step(f.runtime, canvas, 0)
		await capture_rs7()
		return
	if rs6:
		await capture_rs6()
	if fx1 or fx2:
		# RS-FX-1/2: 호스트·슬롯·Tween 을 부트 경로처럼 미리 만든다(드로우 경로 생성 금지).
		f.runtime.prewarm_assets()
		f.runtime.ricochet_slash_state.prewarm_runtime_nodes(canvas)
		if fx2:
			await capture_fx2()
		else:
			await capture_fx1()
		return
	if rs5:
		await capture_rs5()
		return
	if rs4:
		await capture_rs4()
		return
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.05)
	await capture("01_slash_frame_2")
	step(0.046)
	await capture("02_spawn_burst")
	step(0.154)
	await capture("03_recoil_025")
	while f.runtime.ricochet_slash_state.projectiles.size() > 0 and f.runtime.ricochet_slash_state.projectiles[0].vel.x > 0:
		step(1.0 / 60.0)
	await capture("04_first_wall_reflection")
	if f.runtime.ricochet_slash_state.projectiles.is_empty():
		push_error("RS1 missing projectile at reflection")
		quit(1)
		return
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	scene.ball_pos = p.pos + p.vel
	step(1.0 / 60.0)
	await capture("05_ball_hit")
	scene.ball_pos = Vector2(100,300)
	f.context.boss_pos = p.pos + p.vel - Vector2(50,20)
	step(1.0 / 60.0)
	await capture("06_boss_stun")
	canvas.tooltip_visible = true
	await capture("07_tooltip_300px")
	var data: Dictionary = f.skill_config.get_skill_data("ricochet_slash")
	var lines: Array = canvas.tooltip._wrap_text(data.description, ThemeDB.fallback_font, 12, 276.0, 100)
	print("RS1 tooltip_lines=%d budget=%d" % [lines.size(), data.description_max_lines])
	if lines.size() > int(data.description_max_lines):
		push_error("RS1 tooltip budget exceeded")
		quit(1)
		return
	print("ricochet_slash_windowed_qa: ok")
	quit(0)

func step(delta: float, keys: Dictionary = {}) -> void:
	f.input.snapshot = keys
	f.context.special_gauge = f.special_gauge
	var result: Dictionary = controller.update(delta, frame, f.player_pos, 0.0, f.context, f.deps)
	f.player_pos = result.get("player_pos", f.player_pos)
	f.special_gauge = result.get("special_gauge", f.special_gauge)
	scene.special_gauge = f.special_gauge
	if rs4 or rs5 or rs6 or rs7 or rs8 or rs11 or fx1 or fx2:
		var ball_context: Dictionary = f.context.duplicate()
		ball_context.merge(scene, true)
		var updated: Dictionary = BallUpdate.new().update(delta, ball_context, f.deps)
		scene.merge(updated.get("snapshot", {}), true)
	else:
		motion.apply_viper_chaos_spear(scene, delta * 60.0, f.context, f.deps)
	f.special_gauge = scene.special_gauge
	canvas.actor = f.runtime.get_actor_draw_context()
	canvas.actor.merge(textures, true)
	if fx1 or fx2 or rs7 or rs8 or rs11:
		# 생산 경로는 프레임마다 draw → sync 다. 캡처 사이에도 호스트 시계를 틱과 맞춘다.
		f.runtime.ricochet_slash_state.sync_fx_host(canvas, Vector2.ZERO, {"game_offset": Vector2.ZERO, "render_scale": 1.0})
	frame += 1

# RS-11(2026-09-16): 공 판정 2배(반지름 52·앞 64) + 닿은 공은 칼날 끝에 붙어 끝까지 딸려간다. 세 장:
# 옆면 접촉 직후(오프셋이 끝으로 미끄러지는 중) / 벽 반사 뒤에도 부착 / 천장 이탈 해제 직후.
func capture_rs11() -> void:
	step(0, {"right_pressed": true})
	step(0, {})
	step(0, {"right_pressed": true})
	step(0.096)
	var velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	var d := velocity.normalized()
	f.context.boss_pos = Vector2(-2000.0, -2000.0)
	var p := setup_push_case(Vector2(520, 660), velocity, 0.0)
	# 옆면 60px(옛 판정 40.3 밖, 새 판정 66.3 안)에서 접촉.
	scene.ball_pos = p.pos - d * 30.0 + d.orthogonal() * 60.0
	scene.ball_vel = -d * 20.0
	step(1.0 / 60.0)
	if not bool(p.get("carrying", false)) or not bool(scene.get("skip_ball_motion_step", false)):
		push_error("RS11 side contact did not attach")
		quit(1)
		return
	step(1.0 / 60.0)
	await capture("rs11_01_side_attach")
	var reflected := false
	var frames := 2
	while bool(p.get("carrying", false)) and frames < 120:
		var before_x: float = signf(p.vel.x)
		step(1.0 / 60.0)
		frames += 1
		if not reflected and signf(p.vel.x) != before_x:
			reflected = true
			step(1.0 / 60.0)
			frames += 1
			if not bool(p.get("carrying", false)):
				push_error("RS11 wall reflection dropped the ball")
				quit(1)
				return
			await capture("rs11_02_after_wall_still_attached")
	if bool(p.get("carrying", false)) or not reflected or (p.pos as Vector2).y >= -40.0:
		push_error("RS11 carry did not end at the ceiling after a wall reflection (frames=%d reflected=%s y=%.1f)" % [frames, reflected, (p.pos as Vector2).y])
		quit(1)
		return
	if bool(scene.get("skip_ball_motion_step", true)) or scene.ball_vel.length() > 30.001:
		push_error("RS11 release did not hand the ball back at capped blade speed")
		quit(1)
		return
	await capture("rs11_03_ceiling_release")
	print("ricochet_slash_windowed_qa: ok rs11 frames=%d" % frames)
	quit(0)


func capture_rs8() -> void:
	step(0, {"right_pressed": true})
	step(0, {})
	step(0, {"right_pressed": true})
	step(0.096)
	var velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	var d := velocity.normalized()
	var p := setup_push_case(Vector2(250, 650), velocity, 6.0)
	scene.ball_pos = p.pos + d * (32.0 + sqrt(40.3 * 40.3 - 36.0)) + d.orthogonal() * 6.0
	for index in range(13):
		rs8_case_frame = index
		step(1.0 / 60.0)
	if not bool(p.get("carrying", false)) or int(p.get("carry_frames_left", 0)) != 6:
		push_error("RS8 offset6 did not retain push through frame12")
		quit(1)
		return
	await capture("offset6_frame12")
	p = setup_push_case(Vector2(200, 600), velocity, 18.0)
	scene.ball_pos = p.pos + d * (32.0 + sqrt(40.3 * 40.3 - 324.0)) + d.orthogonal() * 18.0
	scene.ball_vel = (-d * 26.0 + d.orthogonal() * 8.0).normalized() * 26.0
	var before := Vector2.ZERO
	for index in range(19):
		rs8_case_frame = index
		before = scene.ball_vel
		step(1.0 / 60.0)
		if not bool(p.get("carrying", false)):
			break
	if rs8_case_frame != 7 or not bool(p.get("released_frame", false)) or scene.ball_vel.distance_to(before) > 0.01:
		push_error("RS8 offset18 free exit frame/velocity failed")
		quit(1)
		return
	await capture("offset18_exit")
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


func capture_rs7() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	var d := velocity.normalized()
	var n := d.orthogonal()
	var p := setup_push_case(Vector2(425, 425), velocity, 0.0)
	scene.ball_pos = p.pos - d * 40.0 + n * 34.3
	scene.ball_vel = -d * 16.0
	scene["previous_ball_pos"] = scene.ball_pos
	setup_capsule_overlay(p)
	step(1.0 / 60.0)
	if bool(p.get("carrying", true)) or not bool(p.get("released_frame", false)) or absf(scene.ball_vel.length() - 16.8) > 0.01:
		push_error("RS7 side flick state/velocity failed")
		quit(1)
		return
	canvas.flick_arrow = scene.ball_vel.normalized()
	await capture("side_flick")
	f.runtime.reset_round(f.deps)
	f.skill_state.refund_skill_cooldown("ricochet_slash")
	f.special_gauge = 500.0
	f.runtime.chaos_state = "blackhole"
	f.runtime.chaos_phase_frames = 20.0
	f.runtime.chaos_target = Vector2(380, 330)
	f.runtime.chaos_current = f.runtime.chaos_target
	scene = {"ball_active": true, "ball_pos": Vector2(380, 330), "ball_vel": Vector2(0, 7), "special_gauge": 500.0}
	canvas.scene = scene
	canvas.capsule_overlay = false
	canvas.flick_arrow = Vector2.ZERO
	canvas.show_chaos = true
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	if f.runtime.ricochet_slash_state.projectiles.size() != 1 or not f.runtime.chaos_ball_motion_owned or not bool(scene.get("skip_ball_motion_step", false)):
		push_error("RS7 blackhole activation/ownership failed blades=%d state=%s chaos=%s owned=%s skip=%s" % [f.runtime.ricochet_slash_state.projectiles.size(), f.runtime.ricochet_slash_state.state, f.runtime.chaos_state, f.runtime.chaos_ball_motion_owned, scene.get("skip_ball_motion_step", false)])
		quit(1)
		return
	# Let the prewarmed production host present the blackhole without another game tick.
	canvas.queue_redraw()
	await create_timer(0.12).timeout
	await capture("blackhole_launch")
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


func capture_rs6() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	var direction := velocity.normalized()
	var p := setup_push_case(Vector2(460, 420), velocity, 0.0)
	scene.ball_pos = p.pos - direction * 70.0 + direction.orthogonal() * 20.0
	scene.ball_vel = Vector2.ZERO
	scene["previous_ball_pos"] = scene.ball_pos
	setup_capsule_overlay(p)
	step(0.0)
	if int(p.get("ball_contact_kind", 0)) != 1 or int(f.deps.ball_intensity.hits) != 1:
		push_error("RS6 tail capsule did not register contact")
		quit(1)
		return
	await capture("tail_contact")
	p = setup_push_case(Vector2(320, 560), velocity, 0.0)
	scene["previous_ball_pos"] = p.pos + direction * 70.0
	scene.ball_pos = scene.previous_ball_pos - direction * 26.0 * 4.0
	scene.ball_vel = -direction * 26.0
	setup_capsule_overlay(p)
	step(4.0 / 60.0)
	if int(p.get("ball_contact_kind", 0)) != 3 or int(f.deps.ball_intensity.hits) != 2:
		push_error("RS6 front sweep did not register contact")
		quit(1)
		return
	await capture("front_sweep")
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


func setup_capsule_overlay(p: Dictionary) -> void:
	canvas.capsule_overlay = true
	canvas.previous_pos = p.pos
	canvas.previous_direction = p.vel.normalized()
	canvas.previous_ball = scene.previous_ball_pos
	canvas.contact_ball = scene.ball_pos


func capture_rs5() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var launch_velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	var p := setup_push_case(Vector2(300, 650), launch_velocity, 0.0)
	for index in range(9):
		step(1.0 / 60.0)
	if not bool(p.get("carrying", false)) or absf(scene.ball_pos.distance_to(p.pos) - 28.3) > 0.5:
		push_error("RS5 frontal push lost contact")
		quit(1)
		return
	await capture("frontal_push_plus_8")
	p = setup_push_case(Vector2(420, 520), launch_velocity, 18.0)
	step(1.0 / 60.0)
	var exit_frame := 0
	var previous_velocity: Vector2 = scene.ball_vel
	for index in range(1, 18):
		previous_velocity = scene.ball_vel
		step(1.0 / 60.0)
		if not bool(p.get("carrying", false)):
			exit_frame = index
			break
	if exit_frame <= 0 or scene.ball_vel.distance_to(previous_velocity) > 0.01:
		push_error("RS5 glancing exit changed velocity or did not release")
		quit(1)
		return
	print("RS5 glancing exit_frame=%d speed=%.4f" % [exit_frame, scene.ball_vel.length()])
	await capture("glancing_exit")
	p = setup_push_case(Vector2(752.0 - launch_velocity.x * 4.0, 500), launch_velocity, 0.0)
	for index in range(6):
		step(1.0 / 60.0)
		if p.vel.x < 0:
			break
	if bool(p.get("carrying", false)) or scene.ball_vel.x >= 0 or scene.ball_pos.x > 745.701:
		push_error("RS5 wall mismatch did not release inward")
		quit(1)
		return
	await capture("wall_reflection")
	canvas.tooltip_visible = true
	await capture("tooltip_300px")
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


# RS-FX-1 실창 6장: 발사 직후 칼날 / 정면 밀기 불티 / 빗맞음 이탈 프레임 / 벽 반사 스파크 /
# 보스 적중 +3프레임 파열 / 적중 +15프레임(잔여 0). 상태(틱)와 파티클(실시간)은 시계가 다르다:
# 캡처 = 틱 상한 + 실시간 하한(settle).
# RS-6 캡슐 기하 배치(fx1 전용): 앞끝 = pos + dir×26, 접촉 원 22 + 14.3 = 36.3. rs4/rs5 레그는 원 판정 배치를 유지한다.
func setup_capsule_push_case(pos: Vector2, velocity: Vector2, offset: float) -> Dictionary:
	var p := setup_push_case(pos, velocity, offset)
	var direction := velocity.normalized()
	scene.ball_pos = pos + direction * (26.0 + sqrt(36.3 * 36.3 - offset * offset)) + direction.orthogonal() * offset
	canvas.scene = scene
	return p


func capture_fx1() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var launch_velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	step(1.0 / 60.0)
	step(1.0 / 60.0)
	await settle(2)
	await capture("01_launch_blade")
	var p := setup_capsule_push_case(Vector2(300, 650), launch_velocity, 0.0)
	for index in range(8):
		step(1.0 / 60.0)
	if not bool(p.get("carrying", false)):
		push_error("FX1 frontal push lost contact")
		quit(1)
		return
	await settle(6)
	await capture("02_frontal_push_embers")
	# 프레임 비용: 검기 2발 + 접촉 불티 중 host sync + 리본 즉시 드로우(viper.skill.ricochet_slash 라벨 구간).
	# 콜드 1프레임은 제외한다. 예산 0.20ms/frame.
	f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(120, 600), "vel": Vector2(-launch_velocity.x, launch_velocity.y), "life_frames": 96.0,
		"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
	canvas.measure_fx = true
	canvas.fx_samples_usec.clear()
	for index in range(61):
		if not bool(p.get("carrying", false)):
			# 접촉이 끝나면 같은 자리에서 다시 정면 밀기를 잡는다(불티 방출 유지). 캡슐 앞끝 + 36.3.
			scene.ball_pos = p.pos + launch_velocity.normalized() * (26.0 + 36.3)
			scene.ball_vel = launch_velocity.normalized() * 8.0
		step(1.0 / 60.0)
		if f.runtime.ricochet_slash_state.projectiles.size() < 2:
			f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(120, 600), "vel": Vector2(-launch_velocity.x, launch_velocity.y), "life_frames": 96.0,
				"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
		canvas.queue_redraw()
		await process_frame
	canvas.measure_fx = false
	var samples: Array[int] = canvas.fx_samples_usec.duplicate()
	if samples.size() > 1:
		samples.remove_at(0)
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	var contact_frames := 0
	print("FX1 frame_cost samples=%d avg_usec=%.1f p50_usec=%d p95_usec=%d max_usec=%d blades=%d budget_usec=200" % [samples.size(), float(total) / maxf(1.0, float(samples.size())), samples[samples.size() / 2] if not samples.is_empty() else -1, samples[int(float(samples.size() - 1) * 0.95)] if not samples.is_empty() else -1, samples.back() if not samples.is_empty() else -1, f.runtime.ricochet_slash_state.projectiles.size()])
	f.runtime.ricochet_slash_state.reset(false)
	f.runtime.clear_blade_hit_speed_cap()
	p = setup_capsule_push_case(Vector2(420, 520), launch_velocity, 18.0)
	step(0.0)
	await settle_seconds(0.12)
	step(1.0 / 60.0)
	var exit_frame := 0
	for index in range(1, 18):
		step(1.0 / 60.0)
		if not bool(p.get("carrying", false)):
			exit_frame = index
			break
	if exit_frame <= 0:
		push_error("FX1 glancing exit did not release")
		quit(1)
		return
	await settle(2)
	await capture("03_glancing_release")
	p = setup_capsule_push_case(Vector2(752.0 - launch_velocity.x * 3.0, 460), launch_velocity, 0.0)
	scene.ball_pos = Vector2(100, 300)
	scene.ball_vel = Vector2(0, 7)
	step(0.0)
	await settle_seconds(0.12)
	for index in range(8):
		step(1.0 / 60.0)
		if p.vel.x < 0:
			break
	if p.vel.x >= 0:
		push_error("FX1 wall reflection did not occur")
		quit(1)
		return
	await settle(2)
	await capture("04_wall_reflection_sparks")
	f.runtime.ricochet_slash_state.reset(false)
	f.runtime.clear_blade_hit_speed_cap()
	scene.ball_pos = Vector2(100, 300)
	scene.ball_vel = Vector2(0, 7)
	# 검기 경로 (300,520) + n*(21.36,-17.92) 위에 보스를 둔다: n=8 에서 적중.
	f.context.boss_pos = Vector2(430.0, 350.0)
	f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(300, 520), "vel": launch_velocity, "life_frames": 96.0,
		"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
	var guard := 0
	while not f.runtime.ricochet_slash_state.projectiles.is_empty() and guard < 40:
		step(1.0 / 60.0)
		guard += 1
	if guard >= 40:
		push_error("FX1 boss hit did not occur")
		quit(1)
		return
	for index in range(3):
		step(1.0 / 60.0)
	await settle(1)
	await capture("05_boss_hit_plus3")
	for index in range(12):
		step(1.0 / 60.0)
	await settle_seconds(0.26)
	await capture("06_boss_hit_plus15")
	var status: Dictionary = f.runtime.ricochet_slash_state.get_fx_host().get_pipeline_status()
	print("FX1 host visible=%s burst_emitting=%s flash_visible=%s burst_restarts=%d" % [status.get("visible"), status.get("burst_emitting"), status.get("flash_visible"), int(status.get("burst_restart_count", 0))])
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


# RS-FX-2 실창 3장: 발사 직후(롤백 쿼드 칼날) / 정면 밀기 불티 / 보스 적중 +3프레임 파열 + 프레임 비용.
func capture_fx2() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var launch_velocity: Vector2 = f.runtime.ricochet_slash_state.projectiles[0].vel
	step(1.0 / 60.0)
	step(1.0 / 60.0)
	await settle(2)
	await capture("01_launch_blade_rollback")
	var p := setup_capsule_push_case(Vector2(300, 650), launch_velocity, 0.0)
	for index in range(8):
		step(1.0 / 60.0)
	if not bool(p.get("carrying", false)):
		push_error("FX2 frontal push lost contact")
		quit(1)
		return
	await settle(6)
	await capture("02_frontal_push_embers")
	f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(120, 600), "vel": Vector2(-launch_velocity.x, launch_velocity.y), "life_frames": 96.0,
		"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
	canvas.measure_fx = true
	canvas.fx_samples_usec.clear()
	for index in range(61):
		if not bool(p.get("carrying", false)):
			scene.ball_pos = p.pos + launch_velocity.normalized() * (26.0 + 36.3)
			scene.ball_vel = launch_velocity.normalized() * 8.0
		step(1.0 / 60.0)
		if f.runtime.ricochet_slash_state.projectiles.size() < 2:
			f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(120, 600), "vel": Vector2(-launch_velocity.x, launch_velocity.y), "life_frames": 96.0,
				"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
		canvas.queue_redraw()
		await process_frame
	canvas.measure_fx = false
	var samples: Array[int] = canvas.fx_samples_usec.duplicate()
	if samples.size() > 1:
		samples.remove_at(0)
	samples.sort()
	var total := 0
	for sample in samples:
		total += sample
	print("FX2 frame_cost samples=%d avg_usec=%.1f p50_usec=%d p95_usec=%d max_usec=%d blades=%d budget_usec=200" % [samples.size(), float(total) / maxf(1.0, float(samples.size())), samples[samples.size() / 2] if not samples.is_empty() else -1, samples[int(float(samples.size() - 1) * 0.95)] if not samples.is_empty() else -1, samples.back() if not samples.is_empty() else -1, f.runtime.ricochet_slash_state.projectiles.size()])
	f.runtime.ricochet_slash_state.reset(false)
	f.runtime.clear_blade_hit_speed_cap()
	scene.ball_pos = Vector2(100, 300)
	scene.ball_vel = Vector2(0, 7)
	f.context.boss_pos = Vector2(430.0, 350.0)
	f.runtime.ricochet_slash_state.projectiles.append({"pos": Vector2(300, 520), "vel": launch_velocity, "life_frames": 96.0,
		"ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []})
	var guard := 0
	while not f.runtime.ricochet_slash_state.projectiles.is_empty() and guard < 40:
		step(1.0 / 60.0)
		guard += 1
	if guard >= 40:
		push_error("FX2 boss hit did not occur")
		quit(1)
		return
	for index in range(3):
		step(1.0 / 60.0)
	await settle(1)
	await capture("03_boss_hit_plus3")
	var status: Dictionary = f.runtime.ricochet_slash_state.get_fx_host().get_pipeline_status()
	print("FX2 host visible=%s blade_sprites_absent=%s burst_restarts=%d" % [status.get("visible"), status.get("blade_sprites_absent"), int(status.get("burst_restart_count", 0))])
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


func settle(frames: int) -> void:
	for index in range(frames):
		await process_frame


func settle_seconds(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		await process_frame
		elapsed += root.get_process_delta_time()
	await process_frame


func setup_push_case(pos: Vector2, velocity: Vector2, offset: float) -> Dictionary:
	f.runtime.ricochet_slash_state.reset(false)
	f.runtime.clear_blade_hit_speed_cap()
	var p := {"pos": pos, "vel": velocity, "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	var direction := velocity.normalized()
	f.special_gauge = 410.0
	scene = {"ball_active": true, "ball_pos": pos + direction * sqrt(28.3 * 28.3 - offset * offset) + direction.orthogonal() * offset,
		"ball_vel": direction * 8.0 + direction.orthogonal() * signf(offset) * 8.0, "special_gauge": 410.0, "max_ball_speed": 26.0}
	canvas.scene = scene
	return p


func capture_rs4() -> void:
	step(0.0, {"right_pressed": true})
	step(0.0, {})
	step(0.0, {"right_pressed": true})
	step(0.096)
	var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
	p.pos = Vector2(500, 650)
	scene.ball_pos = p.pos + p.vel
	step(1.0 / 60.0)
	for index in range(8):
		step(1.0 / 60.0)
	await capture("carry_contact_plus_8")
	while p.vel.x > 0:
		step(1.0 / 60.0)
	await capture("carry_wall_reflection")
	while bool(p.get("carrying", false)):
		step(1.0 / 60.0)
	await capture("carry_released")
	if bool(scene.get("skip_ball_motion_step", true)) or not is_equal_approx(f.runtime.get_blade_hit_speed_cap(), 30.0):
		push_error("RS4 release snapshot/cap failed")
		quit(1)
		return
	canvas.tooltip_visible = true
	await capture("tooltip_300px")
	print("RS4 release speed=%.3f cap=%.1f skip=%s" % [scene.ball_vel.length(), f.runtime.get_blade_hit_speed_cap(), scene.skip_ball_motion_step])
	print("ricochet_slash_windowed_qa: ok")
	quit(0)


func capture(label: String) -> void:
	canvas.label = label
	if rs8:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		canvas.label = "RS8 %s | frame=%d | pushing=%s | released=%s" % [label, rs8_case_frame, p.get("carrying", false), p.get("released_frame", false)]
	if rs7:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		canvas.label = "RS7 %s | v=%.3f | pushing=%s | released=%s" % [label, scene.ball_vel.length(), p.get("carrying", false), p.get("released_frame", false)]
	if rs6:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		canvas.label = "RS6 %s | hit=%d | contact kind=%d | pushing=%s" % [label, f.deps.ball_intensity.hits, p.get("ball_contact_kind", 0), p.get("carrying", false)]
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var rs2 := OS.get_cmdline_user_args().has("--rs2")
	if rs2 and label not in ["02_spawn_burst", "04_first_wall_reflection", "05_ball_hit"]:
		return
	var capture_image := root.get_texture().get_image()
	var prefix := "rs8_" if rs8 else ("rs7_" if rs7 else ("fx2_" if fx2 else ("fx1_" if fx1 else ("rs6_" if rs6 else ("rs5_" if rs5 else ("rs4_" if rs4 else ("rs2_" if rs2 else "")))))))
	var path := OUTPUT.path_join(prefix + label + ".png")
	capture_image.save_png(path)
	print("RS1 capture=%s size=%s x=%.3f gauge=%.1f" % [path, capture_image.get_size(), f.player_pos.x, f.special_gauge])
	if rs8:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("RS8 label=%s frame=%d ball=%s vel=%s speed=%.4f projectile=%s carrying=%s remaining=%.1f released=%s skip=%s" % [label, rs8_case_frame, scene.ball_pos, scene.ball_vel, scene.ball_vel.length(), p.pos, p.get("carrying", false), p.get("carry_frames_left", 0.0), p.get("released_frame", false), scene.get("skip_ball_motion_step", false)])
	if rs7:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("RS7 label=%s ball=%s vel=%s carrying=%s released=%s serial=%d chaos=%s owned=%s skip=%s gauge=%.1f" % [label, scene.ball_pos, scene.ball_vel, p.get("carrying", false), p.get("released_frame", false), p.get("release_serial", 0), f.runtime.chaos_state, f.runtime.chaos_ball_motion_owned, scene.get("skip_ball_motion_step", false), scene.special_gauge])
	if rs6:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("RS6 label=%s kind=%d hits=%d previous_pos=%s pos=%s previous_ball=%s contact_ball=%s post_step_ball=%s carrying=%s" % [label, p.get("ball_contact_kind", 0), f.deps.ball_intensity.hits, canvas.previous_pos, p.pos, canvas.previous_ball, canvas.contact_ball, scene.ball_pos, p.get("carrying", false)])
	if fx1 or fx2:
		var bright := 0
		for y in range(capture_image.get_height()):
			for x in range(capture_image.get_width()):
				var color := capture_image.get_pixel(x, y)
				if maxf(color.r, maxf(color.g, color.b)) >= 0.85:
					bright += 1
		var projectiles: Array = f.runtime.ricochet_slash_state.projectiles
		var entry: Dictionary = f.runtime.get_actor_draw_context().get("ricochet_slash_projectiles", [{}])[0] if not projectiles.is_empty() else {}
		print("%s label=%s blades=%d contact=%s released=%s bright_pixels=%d ball=%s" % ["FX2" if fx2 else "FX1", label, projectiles.size(), str(entry.get("contact", {}).get("active", false)), str(entry.get("released_frame", false)), bright, scene.ball_pos])
		return
	if rs4 or rs5:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("%s label=%s ball=%s projectile=%s velocity=%s carrying=%s remaining=%.1f skip=%s" % ["RS5" if rs5 else "RS4", label, scene.ball_pos, p.pos, scene.ball_vel, p.get("carrying", false), p.get("carry_frames_left", 0.0), scene.get("skip_ball_motion_step", false)])
