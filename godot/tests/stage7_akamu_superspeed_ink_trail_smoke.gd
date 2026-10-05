extends SceneTree

# 묵선 극정호신 활주 꼬리 봉인(2026-10-05 사용자 "극정호신 발동하는동안 묵선이 활주할때 뒤에 이어지는
# 노란황금이펙트가 선이 평행이안맞고 어긋나는느낌, 그리고 이펙트가 너무과함 은은한 어두운 보라색으로").
# 와이드(1334)에서 리본 점·환영은 패들 히트박스 중심, 웨이크는 방어막 중심에 앵커돼 서로 다른 높이에
# 그려졌고, 금빛 가산 광원(머리 광원이 조각 경계에서 잘린 상자, 사각 반짝이 셀, 기울어진 필라멘트)이었다.
# 생산 상태 소유자로 실제 활주 꼬리를 만들고 생산 렌더러 -> FX 호스트 경로로 그려서 본다.
#   1) 꼬리 점·환영 중심이 보스 몸 그림 중심 높이에 선다(760·1334).
#   2) 웨이크·리본·환영이 한 높이에 늘어서고, 웨이크 머리·리본 머리는 몸 뒤로 물러난다(멈춘 뒤에도).
#   3) 웨이크·리본은 MIX 먹(어두운 보라, 옅은 농도, 가로지르는 띠 없음), 환영도 어두운 보라, 불티는 옅은 보라.
#   4) 스트리크 조각의 위아래 끝 행은 투명이다(사각 경계 없음).
# 픽셀 판정(밝음·보랏빛·세로 정렬)은 실창 Vulkan 캡처가 따로 맡는다.

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Geometry := preload("res://scripts/stages/stage7/stage7_akamu_geometry_state.gd")
const Renderer := preload("res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd")
const Host := preload("res://scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd")
const VfxTextureCache := preload("res://scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/core/battle_update_context.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

const GLITCH_SHADER_PATH := "res://shaders/stage7_akamu_hologram_glitch.gdshader"
const HOST_NAME := "Stage7AkamuAfterimageFxHost"
const DASH_STEP_PX := 26.0
const DASH_TICKS := 12
const HOLD_TICKS := 20
# 돌진 시트의 뒤쪽 몸 끝은 몸 중심 뒤 27~60px 다. 먹 머리는 적어도 이만큼 뒤에서 시작해야 몸통을 덮지 않는다.
const MIN_INK_HEAD_GAP_PX := 24.0

# 반증 러너가 변형 상태·호스트·조각 캐시 스크립트를 끼우는 자리.
var _state_script: Script = State
var _host_script: Script = Host
var _cache_script: Script = VfxTextureCache
var _superspeed_script: Script = null
var _failures: Array[String] = []


class FrameSource:
	extends RefCounted

	var frame_texture: Texture2D = null

	func get_shadow_clone_frame_spec(_context: Dictionary) -> Dictionary:
		if frame_texture == null:
			return {}
		return {"texture": frame_texture, "source_rect": Rect2(0.0, 0.0, 64.0, 64.0)}


class DrawProbe:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}

	func _draw() -> void:
		renderer.draw_underlay(self, context, Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _run_legs()
	_finish()


func _run_legs() -> void:
	_verify_streak_fragment_edges()
	for width: float in [760.0, 1334.0]:
		await _verify_dash_trail(width)


func _verify_streak_fragment_edges() -> void:
	_cache_script.prewarm()
	var texture: Texture2D = _cache_script.get_texture(VfxTextureCache.KEY_SPEED_STREAK)
	_expect(texture != null, "speed streak fragment should bake")
	if texture == null:
		return
	var image: Image = texture.get_image()
	_expect(image != null and not image.is_empty(), "speed streak fragment should expose its pixels")
	if image == null or image.is_empty():
		return
	var edge_alpha := 0.0
	for x in range(image.get_width()):
		edge_alpha = maxf(edge_alpha, image.get_pixel(x, 0).a)
		edge_alpha = maxf(edge_alpha, image.get_pixel(x, image.get_height() - 1).a)
	_expect(edge_alpha <= 0.01, "streak top/bottom rows must be transparent so ink shows no box edge (got %.3f)" % edge_alpha)
	var core_alpha: float = image.get_pixel(int(image.get_width() * 0.85), image.get_height() / 2).a
	_expect(core_alpha > 0.6, "streak core near the head should stay dense (got %.3f)" % core_alpha)


func _verify_dash_trail(width: float) -> void:
	var label := "w%d" % int(width)
	var owner: Object = Fixture.SelectionOwner.new()
	owner.set("current_stage", 7)
	owner.set("playfield_width", width)
	owner.set("ball_active", true)
	var boss_pos := Vector2(width * 0.72 - 50.0, Policy.get_boss_lane_y(width))
	owner.set("boss_pos", boss_pos)
	var state: Object = _state_script.new()
	if _superspeed_script != null:
		state.set("_superspeed_state", _superspeed_script.new())
		_expect((state.get("_superspeed_state") as Object).get_script() == _superspeed_script, "%s variant Superspeed owner should be injected" % label)
	state.debug_seed_rng(20261005)
	state.update(0.0, _context(owner))
	state.debug_force_complete_awakening(boss_pos)
	state.debug_set_superspeed_cooldown_remaining(0.0)
	state.debug_set_gauge(500.0)
	_expect(state.debug_start_superspeed(_context(owner)), "%s Superspeed should start" % label)
	for _tick in range(30):
		state.update(1.0 / 60.0, _context(owner))
	_expect(not state.is_gameplay_freeze_active(), "%s Superspeed activation freeze should release" % label)
	# 보스 AI 처럼 왼쪽 활주를 알리고 위치를 프레임마다 옮긴다.
	state.notify_superspeed_dash_started(boss_pos, Vector2(100.0, 40.0), -1, width * 0.30, 18.0)
	for _tick in range(DASH_TICKS):
		boss_pos.x -= DASH_STEP_PX
		owner.set("boss_pos", boss_pos)
		state.update(1.0 / 60.0, _context(owner))

	var body := _body_center(owner)
	var hitbox_center := boss_pos + Vector2(50.0, 20.0)
	_expect(
		is_equal_approx(body.y - hitbox_center.y, 44.0 if width > Policy.DEFAULT_PLAYFIELD_WIDTH else 12.0),
		"%s body center should sit below the paddle hitbox center by the drawn-body offset" % label
	)
	var actor: Dictionary = state.get_actor_draw_context()
	var trails: Array = actor.get("stage7_akamu_superspeed_trails", [])
	var ghosts: Array = actor.get("stage7_akamu_superspeed_afterimages", [])
	_expect(trails.size() >= 4, "%s the dash should leave trail samples (%d)" % [label, trails.size()])
	var off_trails := 0
	for value in trails:
		if not is_equal_approx(_as_vector2((value as Dictionary).get("center")).y, body.y):
			off_trails += 1
	_expect(off_trails == 0, "%s trail samples should sit on the body center height %.1f (%d off)" % [label, body.y, off_trails])
	var live_ghosts := 0
	var off_ghosts := 0
	for value in ghosts:
		var ghost: Dictionary = value
		if float(ghost.get("delay_remaining_sec", 0.0)) > 0.0:
			continue
		live_ghosts += 1
		if not is_equal_approx(_as_vector2(ghost.get("center")).y, body.y):
			off_ghosts += 1
	_expect(live_ghosts >= 2, "%s the dash should release afterimages (%d)" % [label, live_ghosts])
	_expect(off_ghosts == 0, "%s afterimages should follow the body center height (%d off)" % [label, off_ghosts])

	# 생산 렌더러 -> FX 호스트 경로로 그린다.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(width), 750)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var renderer: Object = Renderer.new()
	var source := FrameSource.new()
	source.frame_texture = _frame_texture()
	renderer.set_clone_sprite_source(source)
	var probe := DrawProbe.new()
	probe.renderer = renderer
	probe.context = _draw_context(state, owner, width)
	viewport.add_child(probe)
	renderer.prewarm_assets()
	if _host_script != Host:
		# 변형 호스트를 먼저 붙이면 렌더러가 레지스트리에서 찾아 입양한다.
		_host_script.prewarm_assets()
		var variant_host: Node = _host_script.new()
		variant_host.name = HOST_NAME
		variant_host.attach_to_canvas(probe)
		variant_host.prewarm_runtime_nodes()
	await _draw_frames(probe, 6)
	var host: Node = BattleFxRegistry.find_host(probe, HOST_NAME)
	_expect(host != null and host.get_script() == _host_script, "%s the renderer should drive the afterimage host" % label)
	if host != null:
		_verify_host_dash(host, body, label)

	# 멈춘 뒤: 몸 위에 쌓이는 새 점은 리본에 이어지지 않는다.
	state.notify_superspeed_dash_finished(boss_pos)
	for _tick in range(HOLD_TICKS):
		state.update(1.0 / 60.0, _context(owner))
	probe.context = _draw_context(state, owner, width)
	await _draw_frames(probe, 3)
	if host != null:
		_verify_host_hold(host, body, label)
	viewport.queue_free()
	await process_frame


func _verify_host_dash(host: Node, body: Vector2, label: String) -> void:
	var clip: Node = host.get_node_or_null("AkamuAfterimagePlayfieldClip")
	var wake := clip.get_node_or_null("AkamuSuperspeedDashWake") as Sprite2D if clip != null else null
	var ribbon := clip.get_node_or_null("AkamuSuperspeedTrailRibbon") as Line2D if clip != null else null
	var sparks := clip.get_node_or_null("AkamuSuperspeedWakeSparks") as GPUParticles2D if clip != null else null
	_expect(wake != null and wake.visible, "%s dash wake should show while dashing" % label)
	_expect(ribbon != null and ribbon.visible, "%s trail ribbon should show while dashing" % label)
	if wake != null:
		_expect(is_equal_approx(wake.position.y, body.y), "%s wake should run along the body center height (%.1f vs %.1f)" % [label, wake.position.y, body.y])
		# 왼쪽 활주: 뒤는 +x. 쿼드 머리(보스 쪽) 끝 = 중심 - 길이/2.
		var wake_texture_width: float = wake.region_rect.size.x if wake.region_enabled else float(wake.texture.get_width())
		var head_x: float = wake.position.x - absf(wake.scale.x) * wake_texture_width * 0.5
		_expect(head_x - body.x >= MIN_INK_HEAD_GAP_PX, "%s wake head should start behind the body (gap %.1f)" % [label, head_x - body.x])
		_verify_ink_material(wake.material as ShaderMaterial, "%s wake" % label)
	if ribbon != null:
		_expect(ribbon.get_point_count() >= 3, "%s ribbon should span the dash samples (%d)" % [label, ribbon.get_point_count()])
		_verify_ribbon_points(ribbon, body, label + " dash")
		_verify_ink_material(ribbon.material as ShaderMaterial, "%s ribbon" % label)
	var live_ghosts := 0
	for child in clip.get_children():
		if not (child is Sprite2D) or not str(child.name).begins_with("AkamuSuperspeedGhost") or not (child as Sprite2D).visible:
			continue
		live_ghosts += 1
		var ghost := child as Sprite2D
		_expect(is_equal_approx(ghost.position.y, body.y), "%s ghost %s should stand on the body center height (%.1f vs %.1f)" % [label, ghost.name, ghost.position.y, body.y])
		var material := ghost.material as ShaderMaterial
		var tint: Variant = material.get_shader_parameter("tint") if material != null else null
		_expect(_is_dark_purple(tint, 0.45), "%s ghost tint should be dark purple, not gold (got %s)" % [label, str(tint)])
		var ghost_alpha: Variant = material.get_shader_parameter("alpha_scale") if material != null else null
		_expect(_number_at_most(ghost_alpha, 0.5), "%s ghosts should stay faint (got %s)" % [label, str(ghost_alpha)])
	_expect(live_ghosts >= 2, "%s afterimage ghosts should render (%d)" % [label, live_ghosts])
	if sparks != null:
		var process := sparks.process_material as ParticleProcessMaterial
		var mote: Color = process.color if process != null else Color.WHITE
		_expect(mote.b > mote.g + 0.2 and mote.r > mote.g and mote.a <= 0.5, "%s wake motes should be faint violet (got %s)" % [label, str(mote)])
		_expect(sparks.amount <= 12, "%s wake motes should be sparse (%d)" % [label, sparks.amount])


func _verify_host_hold(host: Node, body: Vector2, label: String) -> void:
	var ribbon := host.get_node_or_null("AkamuAfterimagePlayfieldClip/AkamuSuperspeedTrailRibbon") as Line2D
	if ribbon == null:
		_expect(false, "%s hold should keep the ribbon node" % label)
		return
	_expect(ribbon.visible and ribbon.get_point_count() >= 2, "%s the dash path should linger behind the held boss" % label)
	_verify_ribbon_points(ribbon, body, label + " hold")


func _verify_ribbon_points(ribbon: Line2D, body: Vector2, label: String) -> void:
	var off_height := 0
	var on_body := 0
	for index in range(ribbon.get_point_count()):
		var point := ribbon.get_point_position(index)
		if not is_equal_approx(point.y, body.y):
			off_height += 1
		if point.distance_to(body) < 30.0:
			on_body += 1
	_expect(off_height == 0, "%s ribbon should be one straight band on the body center height (%d off)" % [label, off_height])
	_expect(on_body == 0, "%s ribbon head must not paint ink over the body (%d points inside 30px)" % [label, on_body])


func _verify_ink_material(material: ShaderMaterial, label: String) -> void:
	_expect(
		material != null and material.shader != null and material.shader.resource_path == GLITCH_SHADER_PATH,
		"%s should be MIX ink (body shader), not the ADD light shader" % label
	)
	if material == null:
		return
	_expect(_is_dark_purple(material.get_shader_parameter("tint"), 0.2), "%s ink should be dark purple (got %s)" % [label, str(material.get_shader_parameter("tint"))])
	var ink_alpha: Variant = material.get_shader_parameter("alpha_scale")
	_expect(_number_at_most(ink_alpha, 0.6), "%s ink should stay subtle (got %s)" % [label, str(ink_alpha)])
	# 주사 띠 알파 보정은 sweep_gain 과 따로 남는다: 시드 0·속도 0 이면 띠가 조각 위 끝(알파 0)에 선다.
	for parameter in ["glitch", "scan_depth", "sweep_gain", "noise_depth", "flicker", "rim_gain", "source_color_mix", "sweep_speed", "seed"]:
		var value: Variant = material.get_shader_parameter(parameter)
		_expect((value is float or value is int) and is_zero_approx(float(value)), "%s %s must stay off (got %s)" % [label, parameter, str(value)])


func _number_at_most(value: Variant, limit: float) -> bool:
	if not (value is float or value is int):
		return false
	return float(value) <= limit + 0.000001


func _is_dark_purple(value: Variant, max_luminance: float) -> bool:
	if not (value is Color):
		return false
	var color: Color = value
	return color.get_luminance() < max_luminance and color.b > color.g + 0.08 and color.r > color.g


func _context(owner: Object) -> Dictionary:
	var context: Dictionary = Context.new().build_effects_context(owner, null)
	context["waiting_for_serve"] = false
	return context


func _draw_context(state: Object, owner: Object, width: float) -> Dictionary:
	var context: Dictionary = state.get_actor_draw_context().duplicate()
	context.merge({
		"current_stage": 7,
		"width": width,
		"height": 750.0,
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"boss_pos": owner.get("boss_pos"),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
	}, true)
	return context


func _body_center(owner: Object) -> Vector2:
	var context := _context(owner)
	return Geometry.body_center(
		owner.get("boss_pos"),
		Vector2(100.0, 40.0),
		40.0,
		float(context.get("width", Policy.DEFAULT_PLAYFIELD_WIDTH)),
		1.0
	)


func _frame_texture() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(6, 58):
		for x in range(14, 50):
			image.set_pixel(x, y, Color(0.18, 0.14, 0.16, 1.0))
	return ImageTexture.create_from_image(image)


func _draw_frames(probe: DrawProbe, frames: int) -> void:
	for _index in range(frames):
		probe.queue_redraw()
		await process_frame


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2(-9999.0, -9999.0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("stage7_akamu_superspeed_ink_trail_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
