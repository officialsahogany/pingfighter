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
		var back := center - direction * 80.0
		var front := center + direction * 26.0
		var normal := direction.orthogonal() * 22.0
		draw_line(back + normal, front + normal, color, stroke, true)
		draw_line(back - normal, front - normal, color, stroke, true)
		draw_arc(front, 22.0, direction.angle() - PI * 0.5, direction.angle() + PI * 0.5, 24, color, stroke, true)
		draw_arc(back, 22.0, direction.angle() + PI * 0.5, direction.angle() + PI * 1.5, 24, color, stroke, true)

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

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	rs4 = OS.get_cmdline_user_args().has("--rs4")
	rs5 = OS.get_cmdline_user_args().has("--rs5")
	rs6 = OS.get_cmdline_user_args().has("--rs6")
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
	if rs4 or rs5 or rs6:
		f.deps.motion_stepper = BallStepper.new()
		f.deps.ball_physics = BallPhysics.new()
	if rs5 or rs6:
		f.deps.wall_bounce_controller = WallBounce.new()
		f.deps.audio = null
	if rs6:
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
	if rs6:
		await capture_rs6()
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
	if rs4 or rs5 or rs6:
		var ball_context: Dictionary = f.context.duplicate()
		ball_context.merge(scene, true)
		var updated: Dictionary = BallUpdate.new().update(delta, ball_context, f.deps)
		scene.merge(updated.get("snapshot", {}), true)
	else:
		motion.apply_viper_chaos_spear(scene, delta * 60.0, f.context, f.deps)
	f.special_gauge = scene.special_gauge
	canvas.actor = f.runtime.get_actor_draw_context()
	canvas.actor.merge(textures, true)
	frame += 1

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
	var prefix := "rs6_" if rs6 else ("rs5_" if rs5 else ("rs4_" if rs4 else ("rs2_" if rs2 else "")))
	var path := OUTPUT.path_join(prefix + label + ".png")
	capture_image.save_png(path)
	print("RS1 capture=%s size=%s x=%.3f gauge=%.1f" % [path, capture_image.get_size(), f.player_pos.x, f.special_gauge])
	if rs6:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("RS6 label=%s kind=%d hits=%d previous_pos=%s pos=%s previous_ball=%s contact_ball=%s post_step_ball=%s carrying=%s" % [label, p.get("ball_contact_kind", 0), f.deps.ball_intensity.hits, canvas.previous_pos, p.pos, canvas.previous_ball, canvas.contact_ball, scene.ball_pos, p.get("carrying", false)])
	if rs4 or rs5:
		var p: Dictionary = f.runtime.ricochet_slash_state.projectiles[0]
		print("%s label=%s ball=%s projectile=%s velocity=%s carrying=%s remaining=%.1f skip=%s" % ["RS5" if rs5 else "RS4", label, scene.ball_pos, p.pos, scene.ball_vel, p.get("carrying", false), p.get("carry_frames_left", 0.0), scene.get("skip_ball_motion_step", false)])
