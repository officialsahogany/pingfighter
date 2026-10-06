extends SceneTree

# 산적 방망이강타 기합 게이지·타격광 Vulkan 실창 캡처 (2026-09-27).
#
# 실창(windowed, Vulkan)에서 실제 산적 목책 수채 배경·산적 고프레임 전투 렌더러(타격 준비·응축·휘두름 시트)·기존 금빛 응축광 위에 production
# 렌더러(tower_sanjeok_club_renderer → tower_sanjeok_club_fx_host)를 올린다. production 상태
# (tower_sanjeok_combat_state 의 굴린 응축·스윙·발사, 발사 틱의 히트스톱·감쇠 흔들림 요청)를 60 Hz 로
# 몰고, 히트스톱 동안은 프레임 흐름처럼 공·회복 시계를 세운다. 판정은 호스트 유/무 캡처 차분이다.
#   - 게이지: 변화 bbox 가 산적 발밑 게이지 사각(빛 여유 포함) 안, 채움 앞쪽은 불씨색, 끝이 더 밝다.
#   - 타격: 0.03 s 섬광 반경 안 밝아진 화소가 충분하고, 벽 쪽 타격에서도 좌우 레터박스는 무변화다.
# --sequence 는 미리보기 영상용 60 fps 프레임 열과 휘두름·타격 큐 시각을 리시트에 남긴다.
#
# 실행: ./tools/run_tower_sanjeok_club_strike_vulkan_qa.ps1 -Resolutions @('1280x720','1920x1080')

const State := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const ClubRenderer := preload("res://scripts/tower_ascent/tower_sanjeok_club_renderer.gd")
const ClubHost := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_host.gd")
const ChargeRenderer := preload("res://scripts/tower_ascent/tower_sanjeok_charge_renderer.gd")
const CombatArt := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const Highframe := preload("res://scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd")
const RoundFlow := preload("res://scripts/core/round_flow_state.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")

const WIDTH := 760.0
const HEIGHT := 750.0
const BACKGROUND_PATH := "res://assets/sprites/tower/combat/sanjeok/map/sanjeok_stockade_watercolor_imagegen_v1.png"
const BOSS_PADDLE := Vector2(100.0, 40.0)
const BOSS_DRAW := Vector2(152.0, 152.0)
const VISUAL_OFFSET := 30.0
const BALL_RADIUS := 14.3
const LETTERBOX := Color(0.02, 0.02, 0.03, 1.0)

class FieldWorld:
	extends Node2D
	var background: Texture2D
	var highframe: Highframe
	var boss_context: Dictionary = {}
	var last_pose_key := ""
	var game_offset := Vector2.ZERO
	var render_scale := 1.0
	var shake := Vector2.ZERO
	var boss_pos := Vector2.ZERO
	var ball_pos := Vector2.ZERO
	var charge_context: Dictionary = {}

	func _draw() -> void:
		draw_set_transform(game_offset + shake * render_scale, 0.0, Vector2.ONE * render_scale)
		if background != null:
			# Cover the 760x750 field with the 16:9 watercolor, cropped at the sides like the arena.
			var size := Vector2(background.get_size())
			var src_w := size.y * (760.0 / 750.0)
			draw_texture_rect_region(background, Rect2(0.0, 0.0, 760.0, 750.0), Rect2((size.x - src_w) * 0.5, 0.0, src_w, size.y))
		ChargeRenderer.draw(self, charge_context, Vector2.ZERO)
		if highframe != null and not boss_context.is_empty():
			# The production high-frame renderer picks the club pose from the state's keys and
			# places the cell on the feet line (the stage 1 boss renderer's call order).
			var center := Vector2(boss_pos.x + 50.0, boss_pos.y + 20.0 + 30.0)
			var selection: Dictionary = highframe.select(boss_context, center.x)
			if not selection.is_empty():
				last_pose_key = str(selection["key"])
				var placed: Dictionary = highframe.place(center, Vector2(152.0, 152.0))
				draw_texture_rect_region(selection["texture"], placed["sprite_rect"], selection["source_rect"])
		draw_circle(ball_pos, 14.3, Color(0.98, 0.95, 0.86, 1.0))
		draw_circle(ball_pos + Vector2(-4.0, -4.0), 4.5, Color(1.0, 1.0, 1.0, 0.85))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

var _failures: Array[String] = []
var _view := Vector2i(1280, 720)
var _tag := "candidate"
var _output := "res://.godot/sanjeok_club_qa/captures"
var _sequence := false
var _receipt: Dictionary = {}
var _world: FieldWorld
var _renderer: RefCounted
var _canvas: Node2D
var _layout: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("tower_sanjeok_club_strike_vulkan_qa requires a real window")
		quit(2)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--out="):
			_output = arg.trim_prefix("--out=")
		elif arg == "--sequence":
			_sequence = true
	DirAccess.make_dir_recursive_absolute(_absolute(_output))
	AudioServer.set_bus_mute(0, true)
	RenderingServer.set_default_clear_color(LETTERBOX)
	_geometry()
	seed(20260927)
	_layout = Layout.new().build_game_layout(Vector2(_view), WIDTH, HEIGHT)
	_canvas = Node2D.new()
	_canvas.name = "Canvas"
	root.add_child(_canvas)
	_world = FieldWorld.new()
	_world.background = load(BACKGROUND_PATH)
	_world.highframe = Highframe.new()
	_world.highframe.prewarm_assets()
	_world.game_offset = _layout.game_offset
	_world.render_scale = _layout.render_scale
	_canvas.add_child(_world)
	var sheets: Dictionary = _world.highframe.get_asset_status()
	_expect(_world.background != null and bool(sheets.get("club_charge", false)) and bool(sheets.get("club_swing", false)), "real stockade floor and club sheets loaded")
	_renderer = ClubRenderer.new()
	while not bool(_renderer.prewarm_assets_step()):
		pass
	_renderer.prewarm_runtime_nodes(_canvas)
	_expect(_renderer.host != null and _renderer.host.is_inside_tree(), "production renderer attached the club host")
	await process_frame
	await _static_scenario("center", Vector2(330.0, 25.0))
	await _static_scenario("wall", Vector2(-20.0, 25.0))
	if _sequence:
		await _record_sequence()
	_receipt["view"] = str(_view)
	_receipt["field"] = str(Rect2(_layout.game_offset, _layout.game_size))
	_receipt["render_scale"] = _layout.render_scale
	_receipt["renderer"] = RenderingServer.get_current_rendering_method()
	_receipt["failures"] = _failures.duplicate()
	var file := FileAccess.open(_output.path_join("%s_club_strike_%dx%d_receipt.json" % [_tag, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(_receipt, "\t"))
	file.close()
	print("SANJEOK_CLUB_STRIKE_VULKAN ", JSON.stringify(_receipt))
	_renderer.clear_transient_canvas_items()
	_canvas.free()
	await process_frame
	await _finish()


func _base_context(state: Object, boss_pos: Vector2, ball_pos: Vector2, ball_vel: Vector2) -> Dictionary:
	var context := {
		"boss_sprite_identity": "sanjeok", "current_stage": 1, "ball_active": true,
		"game_offset": _layout.game_offset, "game_size": _layout.game_size, "render_scale": _layout.render_scale,
		"width": WIDTH, "height": HEIGHT, "boss_pos": boss_pos, "boss_paddle_size": BOSS_PADDLE,
		"boss_hitbox_height": BOSS_PADDLE.y, "boss_sprite_draw_size": BOSS_DRAW, "boss_visual_center_y_offset": VISUAL_OFFSET,
		"ball_pos": ball_pos, "ball_vel": ball_vel,
	}
	context.merge(state.get_draw_context(), true)
	context["sanjeok_charge_glow"] = _load_charge("sanjeok_charge_glow")
	context["sanjeok_charge_mote"] = _load_charge("sanjeok_charge_mote")
	return context


var _charge_textures: Dictionary = {}


func _load_charge(key: String) -> Texture2D:
	if not _charge_textures.has(key):
		_charge_textures[key] = load(CombatArt.CHARGE_TEXTURES[key])
	return _charge_textures[key]


func _new_state(boss_pos: Vector2, contact: Vector2, deps: Dictionary, charge_frames: float) -> Object:
	var state := State.new()
	state.seed_charge_rng(3)
	state.cooldown_remaining_frames = 0.0
	state.register_boss_hit(Vector2(0.0, -20.0), {"ball_pos": contact, "boss_pos": boss_pos}, deps, 20.0, 26.5)
	# Pin the rolled length for a reproducible capture; the smoke seals the roll itself.
	state.charge_total_frames = charge_frames
	state.charge_remaining_frames = charge_frames
	return state


func _static_scenario(label: String, boss_pos: Vector2) -> void:
	var contact := Vector2(boss_pos.x + 50.0, boss_pos.y + BOSS_PADDLE.y + BALL_RADIUS)
	var round_state := RoundFlow.new()
	var feedback := Feedback.new()
	var deps := {"round_state": round_state, "feedback": feedback}
	var state := _new_state(boss_pos, contact, deps, 90.0)
	var host: Object = _renderer.host
	var clock := 5_000_000
	state.advance_ball_hold(54.0, {}, {}, deps)
	_world.boss_pos = boss_pos
	_world.ball_pos = contact
	var context := _base_context(state, boss_pos, contact, Vector2.ZERO)
	_world.charge_context = context
	_world.boss_context = context
	_renderer.clear_transient_canvas_items()
	var baseline: Image = await _capture("%s_%s_charge_baseline" % [_tag, label])
	host.sync(context, Vector2.ZERO, clock)
	var gauge: Image = await _capture("%s_%s_gauge_60" % [_tag, label])
	var gauge_rect: Rect2 = ClubHost.gauge_rect(context)
	var screen_rect := Rect2(_to_screen(gauge_rect.position), gauge_rect.size * _layout.render_scale)
	var allowance := screen_rect.grow(gauge_rect.size.y * 2.2 * _layout.render_scale)
	var changed := _changed_bbox(gauge, baseline, _region(allowance.grow(40.0)))
	_expect(changed.has_area() and allowance.encloses(changed), "%s: gauge change stays inside its rect + glow allowance (%s in %s)" % [label, str(changed), str(allowance)])
	_expect(changed.size.x >= screen_rect.size.x * 0.9, "%s: gauge spans its width (%s vs %.1f)" % [label, str(changed), screen_rect.size.x])
	var channel := gauge_rect.grow(-ClubHost.GAUGE_CHANNEL_INSET - ClubHost.GAUGE_FILL_INSET)
	var ember := gauge.get_pixelv(Vector2i(_to_screen(Vector2(channel.position.x + channel.size.x * 0.15, channel.get_center().y))))
	var tip_x := channel.position.x + channel.size.x * float(context["sanjeok_club_charge_progress"])
	var tip := gauge.get_pixelv(Vector2i(_to_screen(Vector2(tip_x - 1.0, channel.get_center().y))))
	_expect(ember.r > ember.g and ember.g > ember.b and ember.r > 0.45, "%s: early fill reads ember (%s)" % [label, str(ember)])
	_expect(_luma(tip) > _luma(ember), "%s: the fill tip is the brightest point (%s vs %s)" % [label, str(tip), str(ember)])
	_receipt["%s_gauge" % label] = {"rect_screen": str(screen_rect), "changed": str(changed), "ember": str(ember), "tip": str(tip), "progress": context["sanjeok_club_charge_progress"]}
	# Swing, then the contact tick through the production release.
	state.advance_ball_hold(state.charge_remaining_frames - 3.0, {}, {}, deps)
	context = _base_context(state, boss_pos, contact, Vector2.ZERO)
	_world.charge_context = context
	_world.boss_context = context
	host.sync(context, Vector2.ZERO, clock + 100_000)
	await _capture("%s_%s_swing" % [_tag, label])
	_expect(_world.last_pose_key == "club_swing", "%s: swing pose in the last 0.1 s (%s)" % [label, _world.last_pose_key])
	state.advance_ball_hold(10.0, {}, {}, deps)
	state.impact_usec = clock + 200_000
	_expect(round_state.get_hitstop_state().is_active(), "%s: production release requested the hitstop" % label)
	var impact_context := _base_context(state, boss_pos, contact, state.impact_velocity)
	_world.charge_context = impact_context
	_world.boss_context = impact_context
	# The baseline must not sync: the first sync that sees the new serial starts the strike.
	_renderer.clear_transient_canvas_items()
	var impact_baseline: Image = await _capture("%s_%s_impact_baseline" % [_tag, label])
	host.sync(impact_context, Vector2.ZERO, clock + 230_000)
	var flash: Image = await _capture("%s_%s_impact_030ms" % [_tag, label])
	var contact_screen := _to_screen(contact)
	var lit := _brightened(flash, impact_baseline, contact_screen, 60.0 * _layout.render_scale, 0.30)
	var disc_px := PI * pow(28.0 * _layout.render_scale, 2.0)
	_expect(lit >= disc_px, "%s: the contact flash brightens its core (%d px >= %d)" % [label, lit, int(disc_px)])
	var leak := _letterbox_changes(flash, impact_baseline)
	_expect(leak == 0, "%s: no light leaks into the letterbox (%d px)" % [label, leak])
	for step: Array in [[330_000, "impact_130ms"], [420_000, "impact_220ms"], [560_000, "impact_360ms"]]:
		var moved := contact + Vector2(0.0, maxf(0.0, (float(step[0]) - 200_000.0) / 1_000_000.0 - ClubHost.HITSTOP_SECONDS) * 60.0 * state.impact_velocity.y)
		_world.ball_pos = moved
		var flight := _base_context(state, boss_pos, moved, state.impact_velocity)
		host.sync(flight, Vector2.ZERO, clock + int(step[0]))
		await _capture("%s_%s_%s" % [_tag, label, str(step[1])])
	var faded := _base_context(state, boss_pos, contact, state.impact_velocity)
	faded["sanjeok_club_gauge_burst"] = -1.0
	host.sync(faded, Vector2.ZERO, clock + 200_000 + int(ClubHost.IMPACT_DURATION * 1_000_000.0) + 10_000)
	_expect(not host.visible, "%s: the host retires after the strike" % label)
	_receipt["%s_impact" % label] = {"contact_screen": str(contact_screen), "lit_px": lit, "disc_px": int(disc_px), "letterbox_leak": leak}


# 60 fps frames from mid-charge to the ball's flight, driven like the frame
# flow: the release tick requests the hitstop, frozen frames advance only the
# hitstop, and then the ball flies while recovery ticks on the effects path.
func _record_sequence() -> void:
	var boss_pos := Vector2(330.0, 25.0)
	var contact := Vector2(boss_pos.x + 50.0, boss_pos.y + BOSS_PADDLE.y + BALL_RADIUS)
	var round_state := RoundFlow.new()
	var feedback := Feedback.new()
	var deps := {"round_state": round_state, "feedback": feedback, "audio": self}
	var state := _new_state(boss_pos, contact, deps, 84.0)
	var hitstop: Object = round_state.get_hitstop_state()
	var host: Object = _renderer.host
	_renderer.clear_transient_canvas_items()
	var ball := contact
	var velocity := Vector2.ZERO
	_world.boss_pos = boss_pos
	var dir := _absolute(_output).path_join("%s_sequence_%dx%d" % [_tag, _view.x, _view.y])
	DirAccess.make_dir_recursive_absolute(dir)
	_cue_frames.clear()
	var frames := 150
	for frame in frames:
		_current_frame = frame
		var now := 10_000_000 + int(float(frame) * 1_000_000.0 / 60.0)
		if hitstop.is_active():
			hitstop.advance(1.0)
		elif state.is_holding_ball():
			state.advance_ball_hold(1.0, {}, {}, deps)
			if not state.is_holding_ball():
				state.impact_usec = now
				velocity = state.impact_velocity
		else:
			ball += velocity
			state.update(1.0, {"current_stage": 1, "ball_active": true, "ball_pos": ball, "ball_vel": velocity, "boss_pos": boss_pos})
		feedback.update(1.0 / 60.0, 1)
		var shake: Vector2 = feedback.get_shake_offset()
		_world.ball_pos = ball
		_world.shake = shake
		var context := _base_context(state, boss_pos, ball, velocity)
		_world.charge_context = context
		_world.boss_context = context
		host.sync(context, shake, now)
		var image: Image = await _capture("", false)
		image.save_jpg(dir.path_join("frame_%04d.jpg" % frame), 0.92)
		if ball.y > HEIGHT + 40.0:
			frames = frame + 1
			break
	_receipt["sequence"] = {"dir": dir, "fps": 60, "cues": _cue_frames.duplicate(), "charge_frames": 84.0, "hitstop_frames": State.IMPACT_HITSTOP_FRAMES}


var _cue_frames: Dictionary = {}
var _current_frame := 0


# Audio stand-in for the sequence: record which frame each cue lands on.
func play_sanjeok_club_swing() -> void:
	_cue_frames["swing"] = _current_frame


func play_sanjeok_club_crack() -> void:
	_cue_frames["crack"] = _current_frame


func _capture(name: String, save: bool = true) -> Image:
	for frame in range(3):
		_geometry()
		_world.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution %s" % str(image.get_size() if image != null else Vector2i.ZERO))
	if save and image != null and not name.is_empty():
		var path := _output.path_join("%s_%dx%d.png" % [name, _view.x, _view.y])
		image.save_png(_absolute(path))
		_receipt["capture_" + name] = path
	return image


func _to_screen(game: Vector2) -> Vector2:
	return _layout.game_offset + game * float(_layout.render_scale)


func _region(rect: Rect2) -> Rect2i:
	var clipped := rect.intersection(Rect2(Vector2.ZERO, Vector2(_view)))
	return Rect2i(Vector2i(clipped.position.floor()), Vector2i(clipped.size.ceil()))


func _changed_bbox(image: Image, baseline: Image, region: Rect2i) -> Rect2:
	var min_x := region.end.x
	var min_y := region.end.y
	var max_x := region.position.x - 1
	var max_y := region.position.y - 1
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var a := image.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if absf(a.r - b.r) > 0.06 or absf(a.g - b.g) > 0.06 or absf(a.b - b.b) > 0.06:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2()
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x + 1, max_y - min_y + 1))


func _brightened(image: Image, baseline: Image, center: Vector2, radius: float, delta: float) -> int:
	var region := _region(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	var count := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if Vector2(x, y).distance_to(center) <= radius and _luma(image.get_pixel(x, y)) - _luma(baseline.get_pixel(x, y)) >= delta:
				count += 1
	return count


func _letterbox_changes(image: Image, baseline: Image) -> int:
	var field := Rect2(_layout.game_offset, _layout.game_size)
	var count := 0
	for y in range(0, _view.y, 2):
		for x in range(0, _view.x, 2):
			if field.grow(1.0).has_point(Vector2(x, y)):
				continue
			var a := image.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if absf(a.r - b.r) > 0.02 or absf(a.g - b.g) > 0.02 or absf(a.b - b.b) > 0.02:
				count += 1
	return count


func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722


func _absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path


func _geometry() -> void:
	# GRT: a stretched root shrinks the framebuffer and turns pixel probes vacuous.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	DisplayServer.window_set_size(_view)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	await process_frame
	if _failures.is_empty():
		print("tower_sanjeok_club_strike_vulkan_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
