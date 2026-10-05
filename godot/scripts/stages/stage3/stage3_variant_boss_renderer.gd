extends RefCounted
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")

const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const PounguiTextureCache := preload("res://scripts/stages/stage3/stage3_poungui_fx_texture_cache.gd")
const OktoseonjaSpriteRenderer := preload("res://scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd")
const Stage3TeddySkillFxHost := preload(
	"res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd"
)

const WIDTH := Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
const HEIGHT := 750.0
const HUG_ZONE_WIDTH := 350.0
const HUG_ZONE_TOP := 600.0
const ELLIPSE_SEGMENTS := 32
const ALICE_ELLIPSE_SEGMENTS := 24

var status_overlay_renderer: Object = StatusEffectOverlayRenderer.new()
var oktoseonja_sprite_renderer: Object = OktoseonjaSpriteRenderer.new()
var _oktoseonja_sprites_prewarmed := false
var _teddy_skill_fx_host: Node2D = Stage3TeddySkillFxHost.new()
var _teddy_skill_fx_host_attachment_pending := false
var _teddy_skill_fx_prewarmed := false
var _teddy_textures_prewarmed := false
var _prewarm_detail := "begin"
var _teddy_skill_fx_render_route := "prewarm_pending"
var _force_teddy_legacy_overlap_for_tests := false
var _legacy_skill_layer_invocations := {
	"cotton_throw": 0,
	"cotton_bomb": 0,
	"deadly_hug": 0,
	"heart_beam": 0,
}


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if _teddy_skill_fx_host == null or not is_instance_valid(_teddy_skill_fx_host):
		return
	var parent := _teddy_skill_fx_host.get_parent()
	if parent != null:
		parent.remove_child(_teddy_skill_fx_host)
	_teddy_skill_fx_host.free()
	_teddy_skill_fx_host = null


func prewarm_assets_step() -> bool:
	if not _teddy_textures_prewarmed:
		_teddy_textures_prewarmed = PounguiTextureCache.prewarm_step()
		_prewarm_detail = "teddy.texture_piece." + PounguiTextureCache.get_prewarm_debug_label()
		return false
	if not _teddy_skill_fx_prewarmed:
		# 절차 텍스처 조각은 로딩 스텝 사다리로 한 조각씩 굽는다(GRT-003/042: 한 스텝에
		# 통째로 얹지 않는다). 조각 굽기가 끝난 다음 스텝에 노드 파이프라인을 만든다.
		_teddy_skill_fx_prewarmed = bool(_teddy_skill_fx_host.prewarm_node_pipeline_step())
		_prewarm_detail = "teddy.node_pipeline.%d" % int(_teddy_skill_fx_host.get_build_stage())
		return false
	if not _oktoseonja_sprites_prewarmed:
		_oktoseonja_sprites_prewarmed = oktoseonja_sprite_renderer.prewarm_assets_step()
		_prewarm_detail = "oktoseonja." + str(oktoseonja_sprite_renderer.get_prewarm_debug_label())
		return false
	return true


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func reset() -> void:
	if _teddy_skill_fx_host != null and is_instance_valid(_teddy_skill_fx_host):
		_teddy_skill_fx_host.reset_host()
	_teddy_skill_fx_render_route = "reset"
	_force_teddy_legacy_overlap_for_tests = false
	_reset_legacy_skill_layer_invocations()


func clear_transient_canvas_items() -> void:
	reset()


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if bool(context.get("boss_soul_snapshot", false)):
		if str(context.get("stage_boss_variant", "")) == "alice":
			_draw_alice(canvas, context, shake_offset)
		elif str(context.get("stage_boss_variant", "")) == "teddy_bear":
			_draw_teddy(canvas, context, shake_offset)
		return
	_reset_legacy_skill_layer_invocations()
	var variant := str(context.get("stage_boss_variant", ""))
	_teddy_skill_fx_render_route = _sync_teddy_skill_fx_host(canvas, context, shake_offset)
	if variant == "alice":
		_draw_alice_size_shift(canvas, context, shake_offset)
		_draw_alice_rabbits(canvas, context, shake_offset)
		_draw_alice(canvas, context, shake_offset)
		draw_status_overlays(canvas, context, shake_offset)
		return
	if variant != "teddy_bear":
		return
	if (
		_teddy_skill_fx_render_route == "legacy_resource_load_fallback"
		or _force_teddy_legacy_overlap_for_tests
	):
		_draw_legacy_deadly_hug_fallback(canvas, context, shake_offset)
	_draw_ghost_curve(canvas, context, shake_offset)
	if (
		_teddy_skill_fx_render_route == "legacy_resource_load_fallback"
		or _force_teddy_legacy_overlap_for_tests
	):
		_draw_legacy_cotton_bomb_fallback(canvas, context, shake_offset)
		_draw_legacy_cotton_throw_fallback(canvas, context, shake_offset)
		_draw_legacy_heart_beam_fallback(canvas, context, shake_offset)
	_draw_teddy(canvas, context, shake_offset)
	_draw_player_slow(canvas, context, shake_offset)
	_draw_whiteout(canvas, context)
	draw_status_overlays(canvas, context, shake_offset)


func draw_status_overlays(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2 = Vector2.ZERO
) -> void:
	if status_overlay_renderer == null or not status_overlay_renderer.has_method("draw_boss_status_overlays"):
		return
	var variant := str(context.get("stage_boss_variant", ""))
	if variant not in ["teddy_bear", "alice"]:
		return
	var boss_pos := _as_vector2(
		context.get("boss_draw_pos", context.get("boss_pos", Geometry.boss_origin(context))),
		Geometry.boss_origin(context)
	)
	var boss_size := _as_vector2(
		context.get("boss_paddle_size", Vector2(100.0, 40.0)),
		Vector2(100.0, 40.0)
	)
	var hitbox_height := float(context.get("boss_hitbox_height", boss_size.y))
	var overlay_y_offset := -26.0 if variant == "alice" else -12.0
	if variant == "alice" and oktoseonja_sprite_renderer.is_ready():
		# Put the status rings on the rabbit's crown, below the top scoreboard band.
		overlay_y_offset = oktoseonja_sprite_renderer.status_overlay_y_offset()
	status_overlay_renderer.draw_boss_status_overlays(
		canvas,
		context,
		boss_pos,
		boss_size,
		hitbox_height,
		shake_offset,
		{"extra_y_offset": overlay_y_offset}
	)


func get_teddy_skill_fx_status() -> Dictionary:
	if _teddy_skill_fx_host == null or not is_instance_valid(_teddy_skill_fx_host):
		return {
			"render_route": _teddy_skill_fx_render_route,
			"legacy_skill_layer_invocations": _legacy_skill_layer_invocations.duplicate(true),
			"legacy_skill_layer_invocation_total": _legacy_skill_layer_invocation_total(),
		}
	var status: Dictionary = _teddy_skill_fx_host.get_pipeline_status()
	status["render_route"] = _teddy_skill_fx_render_route
	status["force_legacy_overlap_for_tests"] = _force_teddy_legacy_overlap_for_tests
	status["legacy_skill_layer_invocations"] = _legacy_skill_layer_invocations.duplicate(true)
	status["legacy_skill_layer_invocation_total"] = _legacy_skill_layer_invocation_total()
	return status


func set_teddy_skill_fx_force_resource_fallback_for_tests(enabled: bool) -> void:
	if (
		_teddy_skill_fx_host != null
		and is_instance_valid(_teddy_skill_fx_host)
		and _teddy_skill_fx_host.has_method("set_force_resource_fallback_for_tests")
	):
		_teddy_skill_fx_host.set_force_resource_fallback_for_tests(enabled)


func set_teddy_skill_fx_force_legacy_overlap_for_tests(enabled: bool) -> void:
	_force_teddy_legacy_overlap_for_tests = enabled


func _sync_teddy_skill_fx_host(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2
) -> String:
	if not _teddy_skill_fx_prewarmed:
		return "prewarm_pending"
	if str(context.get("stage_boss_variant", "")) != "teddy_bear":
		_teddy_skill_fx_host.reset_host()
		return "inactive_variant"
	if (
		_teddy_skill_fx_host.has_method("is_modular_route_ready")
		and not bool(_teddy_skill_fx_host.is_modular_route_ready())
	):
		_teddy_skill_fx_host.reset_host()
		return "legacy_resource_load_fallback"
	if (
		_teddy_skill_fx_host.get_parent() == null
		and not _teddy_skill_fx_host_attachment_pending
		and canvas is Node
	):
		_teddy_skill_fx_host_attachment_pending = true
		# GRT-062: 같은 씬 전투종료/라운드 경계의 detached 호스트 정리에 등록한다.
		# deferred 부착 전에 등록해야 부착 프레임의 경계 전환도 놓치지 않는다.
		BattleDetachedFxHostRegistry.register_target(
			_teddy_skill_fx_host,
			canvas as Node,
			BattleDetachedFxHostRegistry.GROUP_CORE_BATTLE_PRESENTATION
		)
		(canvas as Node).call_deferred("add_child", _teddy_skill_fx_host)
	_teddy_skill_fx_host.sync_effect(context, shake_offset)
	return "approved_modular_host"


func _reset_legacy_skill_layer_invocations() -> void:
	for skill_id in _legacy_skill_layer_invocations:
		_legacy_skill_layer_invocations[skill_id] = 0


func _legacy_skill_layer_invocation_total() -> int:
	var total := 0
	for value: Variant in _legacy_skill_layer_invocations.values():
		total += int(value)
	return total


func _record_legacy_skill_layer_invocation(skill_id: String) -> void:
	_legacy_skill_layer_invocations[skill_id] = int(
		_legacy_skill_layer_invocations.get(skill_id, 0)
	) + 1


func _draw_legacy_cotton_throw_fallback(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2
) -> void:
	if (
		float(context.get("stage3_teddy_cotton_throw_windup_ratio", 0.0)) <= 0.0
		and _as_array(context.get("stage3_teddy_cotton_projectiles", [])).is_empty()
	):
		return
	_record_legacy_skill_layer_invocation("cotton_throw")
	_draw_cotton_throw(canvas, context, shake_offset)


func _draw_legacy_cotton_bomb_fallback(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2
) -> void:
	if (
		float(context.get("stage3_teddy_cotton_bomb_windup_ratio", 0.0)) <= 0.0
		and _as_array(context.get("stage3_teddy_cotton_bombs", [])).is_empty()
		and _as_array(context.get("stage3_teddy_cotton_fragments", [])).is_empty()
	):
		return
	_record_legacy_skill_layer_invocation("cotton_bomb")
	_draw_cotton_bombs(canvas, context, shake_offset)


func _draw_legacy_deadly_hug_fallback(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2
) -> void:
	if (
		not bool(context.get("stage3_teddy_hug_rush_active", false))
		and float(context.get("stage3_teddy_hug_ratio", 0.0)) <= 0.0
	):
		return
	_record_legacy_skill_layer_invocation("deadly_hug")
	_draw_deadly_hug(canvas, context, shake_offset)


func _draw_legacy_heart_beam_fallback(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2
) -> void:
	var projectile: Variant = context.get("stage3_teddy_heart_projectile", {})
	if (
		(not (projectile is Dictionary) or (projectile as Dictionary).is_empty())
		and _as_array(context.get("stage3_teddy_heart_trail", [])).is_empty()
		and _as_array(context.get("stage3_teddy_heart_particles", [])).is_empty()
	):
		return
	_record_legacy_skill_layer_invocation("heart_beam")
	_draw_heart_beam(canvas, context, shake_offset)


func _draw_alice(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if oktoseonja_sprite_renderer.draw(canvas, context, shake_offset):
		return
	# Alice's authored full-body silhouette is taller than the 40px collision
	# paddle, so anchor her below it instead of clipping the head at playfield Y0.
	var center := Geometry.variant_body_center(context, "alice") + shake_offset
	var hit_ratio := clampf(float(context.get("stage3_alice_hit_ratio", 0.0)), 0.0, 1.0)
	center += Vector2(sin(hit_ratio * 29.0) * hit_ratio * 2.0, -sin(hit_ratio * PI) * 3.0)
	var blue := Color("6298e8")
	var blue_dark := Color("315baf")
	var blue_light := Color("98c2ff")
	var apron := Color("f7f3ff")
	var apron_shadow := Color("dcd8eb")
	var gold := Color("f3cd69")
	var gold_dark := Color("b88428")
	var skin := Color("ffdfc6")
	var pink := Color("ff91ba")
	# Shadow, striped stockings and shoes.
	_draw_alice_ellipse(canvas, center + Vector2(0.0, 43.0), Vector2(45.0, 8.0), Color(0.02, 0.02, 0.05, 0.38))
	for side in [-1.0, 1.0]:
		canvas.draw_rect(Rect2(center + Vector2(side * 14.0 - 5.0, 25.0), Vector2(10.0, 19.0)), apron, true)
		canvas.draw_line(center + Vector2(side * 19.0, 31.0), center + Vector2(side * 9.0, 31.0), blue_dark, 2.0, true)
		canvas.draw_line(center + Vector2(side * 19.0, 38.0), center + Vector2(side * 9.0, 38.0), blue_dark, 2.0, true)
		_draw_alice_ellipse(canvas, center + Vector2(side * 16.0, 44.0), Vector2(11.0, 5.0), Color("28243a"))
	# Five-panel royal-blue skirt and white apron.
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-20.0, -2.0), center + Vector2(20.0, -2.0),
		center + Vector2(40.0, 31.0), center + Vector2(-40.0, 31.0),
	]), blue)
	for panel in range(5):
		var x := -32.0 + panel * 16.0
		canvas.draw_line(center + Vector2(x, 25.0), center + Vector2(x * 0.55, 1.0), Color(blue_light, 0.55), 2.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-13.0, 0.0), center + Vector2(13.0, 0.0),
		center + Vector2(23.0, 27.0), center + Vector2(-23.0, 27.0),
	]), apron)
	for x in range(-20, 21, 8):
		canvas.draw_circle(center + Vector2(float(x), 28.0), 3.0, apron_shadow)
	# Torso and puff sleeves.
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-18.0, -24.0), center + Vector2(18.0, -24.0),
		center + Vector2(20.0, 4.0), center + Vector2(-20.0, 4.0),
	]), blue_dark)
	_draw_alice_ellipse(canvas, center + Vector2(-24.0, -16.0), Vector2(10.0, 9.0), blue_light)
	_draw_alice_ellipse(canvas, center + Vector2(24.0, -16.0), Vector2(10.0, 9.0), blue_light)
	canvas.draw_line(center + Vector2(-28.0, -12.0), center + Vector2(-33.0, 10.0), skin, 7.0, true)
	canvas.draw_line(center + Vector2(28.0, -12.0), center + Vector2(33.0, 10.0), skin, 7.0, true)
	# Long blonde hair behind the face.
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-28.0, -62.0), center + Vector2(28.0, -62.0),
		center + Vector2(31.0, 2.0), center + Vector2(18.0, -5.0),
		center + Vector2(8.0, 4.0), center + Vector2(0.0, -6.0),
		center + Vector2(-10.0, 4.0), center + Vector2(-19.0, -5.0),
		center + Vector2(-31.0, 2.0),
	]), gold_dark)
	# Face, bangs, blue bow and expressive eyes.
	_draw_alice_ellipse(canvas, center + Vector2(0.0, -46.0), Vector2(24.0, 23.0), skin)
	_draw_alice_ellipse(canvas, center + Vector2(0.0, -62.0), Vector2(27.0, 15.0), gold)
	for offset in [-15.0, -7.0, 2.0, 11.0]:
		canvas.draw_colored_polygon(PackedVector2Array([
			center + Vector2(offset - 7.0, -60.0), center + Vector2(offset + 7.0, -60.0), center + Vector2(offset, -40.0),
		]), gold)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -68.0), center + Vector2(-19.0, -79.0), center + Vector2(-16.0, -61.0),
	]), blue_dark)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -68.0), center + Vector2(19.0, -79.0), center + Vector2(16.0, -61.0),
	]), blue_dark)
	canvas.draw_circle(center + Vector2(0.0, -68.0), 5.0, blue_light)
	for eye_x in [-9.0, 9.0]:
		_draw_alice_ellipse(canvas, center + Vector2(eye_x, -47.0), Vector2(5.0, 7.0), Color("ffffff"))
		canvas.draw_circle(center + Vector2(eye_x, -46.0), 3.0, blue_dark)
		canvas.draw_circle(center + Vector2(eye_x - 1.0, -48.0), 1.0, Color("ffffff"))
	canvas.draw_arc(center + Vector2(0.0, -35.0), 6.0, 0.15, PI - 0.15, 10, pink, 2.0, true)
	# Hand mirror: the source sprite's defining prop.
	var mirror_center := center + Vector2(42.0, -27.0)
	canvas.draw_line(center + Vector2(33.0, 7.0), mirror_center + Vector2(-2.0, 13.0), Color("b8913b"), 5.0, true)
	_draw_alice_ellipse(canvas, mirror_center, Vector2(14.0, 19.0), Color("c59b46"))
	_draw_alice_ellipse(canvas, mirror_center, Vector2(10.0, 15.0), Color("cfe2ff"))
	canvas.draw_line(mirror_center + Vector2(-6.0, -8.0), mirror_center + Vector2(5.0, 5.0), Color(1.0, 1.0, 1.0, 0.8), 2.0, true)


func _draw_alice_size_shift(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var ratio := clampf(float(context.get("stage3_alice_size_shift_ratio", 0.0)), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var ball_pos := _as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
	var scale_value := float(context.get("stage3_alice_size_shift_scale", 1.0))
	var pulse := 5.0 + sin(ratio * 30.0) * 3.0
	var color := Color("ff91cf") if scale_value > 1.0 else Color("78e7ff")
	canvas.draw_circle(ball_pos, maxf(8.0, float(context.get("ball_size", 28.6)) * 0.5) + pulse, Color(color, 0.35), false, 3.0, true)
	for index in range(6):
		var angle := TAU * float(index) / 6.0 + ratio * 8.0
		canvas.draw_circle(ball_pos + Vector2.from_angle(angle) * (25.0 + pulse), 3.0, Color(color, 0.75))


func _draw_alice_rabbits(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var windup := clampf(float(context.get("stage3_alice_rabbit_windup_ratio", 0.0)), 0.0, 1.0)
	if windup > 0.0:
		var center := _boss_bottom_center(context) + shake_offset
		for index in range(3):
			var angle := (1.0 - windup) * PI * 3.0 + index * TAU / 3.0
			_draw_rabbit(canvas, center + Vector2.from_angle(angle) * 20.0 * windup, 9.0 + 4.0 * (1.0 - windup), 0.0, false, Color(1.0, 0.82, 0.91, 0.82))
	for value in _as_array(context.get("stage3_alice_rabbit_projectiles", [])):
		if value is Dictionary:
			var rabbit: Dictionary = value
			var pos := _as_vector2(rabbit.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
			pos.y -= absf(sin(float(rabbit.get("hop_phase", 0.0)))) * 8.0
			_draw_rabbit(canvas, pos, float(rabbit.get("size", 18.0)), float(rabbit.get("ear_angle", 0.0)), bool(rabbit.get("golden", false)))
	var player_pos := _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO)
	var player_size := _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	var player_center := player_pos + player_size * 0.5
	for value in _as_array(context.get("stage3_alice_perched_rabbits", [])):
		if value is Dictionary:
			var rabbit: Dictionary = value
			var size := float(rabbit.get("size", 18.0))
			var pos := Vector2(player_center.x + float(rabbit.get("offset_x", 0.0)), player_pos.y - size - absf(sin(float(rabbit.get("hop_phase", 0.0)))) * 6.0) + shake_offset
			var taunt_phase := float(rabbit.get("taunt_phase", 0.0))
			var halo_pulse := 1.0 + 0.15 * sin(taunt_phase * 5.0)
			_draw_rabbit(canvas, pos, size, sin(taunt_phase) * 0.18, bool(rabbit.get("golden", false)), Color.TRANSPARENT, halo_pulse)
	for value in _as_array(context.get("stage3_alice_rabbit_burst_particles", [])):
		if value is Dictionary:
			var particle: Dictionary = value
			var alpha := clampf(float(particle.get("life", 0.0)) / maxf(0.001, float(particle.get("max_life", 0.5))), 0.0, 1.0)
			var color: Color = particle.get("color", Color("ffc7db"))
			color.a = alpha
			canvas.draw_circle(_as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset, 3.5, color)


func resolve_alice_rabbit_palette(golden: bool) -> Dictionary:
	if golden:
		return {
			"body": Color("ffe164"),
			"ear_outer": Color("f0c83c"),
			"ear_inner": Color("ffb464"),
			"tail": Color("fff5b4"),
		}
	return {
		"body": Color("fffaf5"),
		"ear_outer": Color("fff5f0"),
		"ear_inner": Color("ffc8c8"),
		"tail": Color("ffffff"),
	}


func _draw_rabbit(
	canvas: CanvasItem,
	center: Vector2,
	size: float,
	ear_angle: float,
	golden: bool = false,
	preview_color: Color = Color.TRANSPARENT,
	halo_pulse: float = 1.0
) -> void:
	var body_size := maxf(6.0, size)
	var palette := resolve_alice_rabbit_palette(golden)
	var body: Color = palette["body"]
	var ear_outer: Color = palette["ear_outer"]
	var ear_inner: Color = palette["ear_inner"]
	var tail: Color = palette["tail"]
	if preview_color.a > 0.0:
		body = preview_color
		ear_outer = preview_color
		ear_inner = preview_color
		tail = preview_color
	if golden:
		var glow_radius := (body_size + 6.0) * maxf(0.8, halo_pulse)
		canvas.draw_circle(center, glow_radius, Color(1.0, 220.0 / 255.0, 90.0 / 255.0, 70.0 / 255.0))
		canvas.draw_circle(center, maxf(2.0, glow_radius - 4.0), Color(1.0, 235.0 / 255.0, 140.0 / 255.0, 110.0 / 255.0))
	canvas.draw_circle(center + Vector2(-body_size * 0.62, body_size * 0.20), body_size * 0.25, tail)
	_draw_alice_ellipse(canvas, center + Vector2(0.0, body_size * 0.18), Vector2(body_size * 0.68, body_size * 0.55), body)
	_draw_alice_ellipse(canvas, center + Vector2(0.0, -body_size * 0.42), Vector2(body_size * 0.50, body_size * 0.48), body)
	var ear_dx := sin(ear_angle) * body_size * 0.25
	var left_ear_center := center + Vector2(-body_size * 0.23 + ear_dx, -body_size)
	var right_ear_center := center + Vector2(body_size * 0.23 - ear_dx, -body_size)
	_draw_alice_ellipse(canvas, left_ear_center, Vector2(body_size * 0.20, body_size * 0.55), ear_outer)
	_draw_alice_ellipse(canvas, right_ear_center, Vector2(body_size * 0.20, body_size * 0.55), ear_outer)
	_draw_alice_ellipse(canvas, left_ear_center, Vector2(body_size * 0.09, body_size * 0.40), ear_inner)
	_draw_alice_ellipse(canvas, right_ear_center, Vector2(body_size * 0.09, body_size * 0.40), ear_inner)
	canvas.draw_circle(center + Vector2(-body_size * 0.18, -body_size * 0.47), maxf(1.5, body_size * 0.08), Color("4b315a"))
	canvas.draw_circle(center + Vector2(body_size * 0.18, -body_size * 0.47), maxf(1.5, body_size * 0.08), Color("4b315a"))
	canvas.draw_circle(center + Vector2(0.0, -body_size * 0.28), maxf(1.4, body_size * 0.07), Color("ff91b8"))


func _draw_alice_ellipse(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	_draw_ellipse_polygon(canvas, center, radii, color, ALICE_ELLIPSE_SEGMENTS)


func _draw_teddy(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var center := Geometry.variant_body_center(context, "teddy_bear") + shake_offset
	var hit_ratio := clampf(float(context.get("stage3_teddy_hit_ratio", 0.0)), 0.0, 1.0)
	var jitter := Vector2(sin(hit_ratio * 31.0) * hit_ratio * 2.0, cos(hit_ratio * 23.0) * hit_ratio)
	center += jitter
	var fur_dark := Color("674022")
	var fur_shadow := Color("825837")
	var fur := Color("a8784e")
	var fur_light := Color("d2af87")
	var belly := Color("e7ceb0")
	var pink := Color("f45b91")
	var pink_dark := Color("9f294f")
	var stitch := Color("50301d")
	_draw_ellipse(canvas, center + Vector2(0.0, 36.0), Vector2(42.0, 9.0), Color(0.02, 0.02, 0.02, 0.38))
	# Legs and paws.
	_draw_ellipse(canvas, center + Vector2(-20.0, 29.0), Vector2(15.0, 24.0), fur_shadow)
	_draw_ellipse(canvas, center + Vector2(20.0, 29.0), Vector2(15.0, 24.0), fur_shadow)
	_draw_ellipse(canvas, center + Vector2(-21.0, 42.0), Vector2(16.0, 8.0), fur_light)
	_draw_ellipse(canvas, center + Vector2(21.0, 42.0), Vector2(16.0, 8.0), fur_light)
	# Arms, including the hit-swing silhouette.
	var swing := sin(hit_ratio * PI) * 18.0
	_draw_ellipse(canvas, center + Vector2(-39.0 - swing, 7.0 - swing * 0.3), Vector2(13.0, 27.0), fur_shadow)
	_draw_ellipse(canvas, center + Vector2(39.0 + swing, 7.0 - swing * 0.3), Vector2(13.0, 27.0), fur_shadow)
	# Right-arm bandage.
	for index in range(3):
		canvas.draw_line(
			center + Vector2(30.0 + index * 4.0, -4.0 + index * 5.0),
			center + Vector2(47.0 + index * 2.0, 2.0 + index * 5.0),
			Color("eee5d8"),
			3.0,
			true
		)
	# Body, belly patch and stitches.
	_draw_ellipse(canvas, center + Vector2(0.0, 12.0), Vector2(37.0, 36.0), fur)
	_draw_ellipse(canvas, center + Vector2(-8.0, 2.0), Vector2(20.0, 24.0), Color(fur_light, 0.35))
	_draw_ellipse(canvas, center + Vector2(0.0, 18.0), Vector2(22.0, 23.0), belly)
	_draw_stitches(canvas, center + Vector2(0.0, 18.0), Vector2(22.0, 23.0), stitch)
	# Burst shoulder seam with exposed cotton.
	canvas.draw_polyline(PackedVector2Array([
		center + Vector2(-31.0, -5.0),
		center + Vector2(-25.0, 0.0),
		center + Vector2(-31.0, 5.0),
		center + Vector2(-24.0, 10.0),
	]), stitch, 3.0, true)
	for cotton_offset in [Vector2(-35.0, -2.0), Vector2(-37.0, 4.0), Vector2(-32.0, 8.0)]:
		canvas.draw_circle(center + cotton_offset, 5.0, Color("fff7ed"))
	# Ears and head.
	_draw_ellipse(canvas, center + Vector2(-25.0, -34.0), Vector2(14.0, 14.0), fur_dark)
	_draw_ellipse(canvas, center + Vector2(25.0, -34.0), Vector2(14.0, 14.0), fur_dark)
	_draw_ellipse(canvas, center + Vector2(-25.0, -34.0), Vector2(8.0, 8.0), fur_light)
	_draw_ellipse(canvas, center + Vector2(25.0, -34.0), Vector2(8.0, 8.0), fur_light)
	_draw_ellipse(canvas, center + Vector2(0.0, -23.0), Vector2(34.0, 29.0), fur)
	_draw_ellipse(canvas, center + Vector2(-8.0, -32.0), Vector2(20.0, 13.0), Color(fur_light, 0.28))
	# Left yandere heart eye.
	_draw_heart(canvas, center + Vector2(-13.0, -26.0), 7.0, pink)
	# Right missing button eye, thread and dangling button.
	canvas.draw_circle(center + Vector2(13.0, -26.0), 6.0, Color("2a1b14"))
	canvas.draw_line(center + Vector2(9.0, -30.0), center + Vector2(17.0, -22.0), pink_dark, 2.0, true)
	canvas.draw_line(center + Vector2(17.0, -30.0), center + Vector2(9.0, -22.0), pink_dark, 2.0, true)
	canvas.draw_line(center + Vector2(14.0, -20.0), center + Vector2(20.0, -9.0), stitch, 1.5, true)
	canvas.draw_circle(center + Vector2(21.0, -7.0), 5.0, Color("1c1715"))
	canvas.draw_circle(center + Vector2(19.5, -8.5), 1.2, Color("d7c0a4"))
	canvas.draw_circle(center + Vector2(22.5, -5.5), 1.2, Color("d7c0a4"))
	# Muzzle, nose and X-stitch mouth.
	_draw_ellipse(canvas, center + Vector2(0.0, -11.0), Vector2(17.0, 12.0), belly)
	_draw_ellipse(canvas, center + Vector2(0.0, -16.0), Vector2(6.0, 4.0), Color("39251c"))
	canvas.draw_line(center + Vector2(-6.0, -9.0), center + Vector2(6.0, -3.0), stitch, 2.0, true)
	canvas.draw_line(center + Vector2(6.0, -9.0), center + Vector2(-6.0, -3.0), stitch, 2.0, true)
	# Safety pin and pink ribbon.
	canvas.draw_arc(center + Vector2(-31.0, -39.0), 9.0, -PI * 0.65, PI * 0.65, 12, Color("d7dde0"), 2.0, true)
	canvas.draw_line(center + Vector2(-37.0, -45.0), center + Vector2(-24.0, -33.0), Color("d7dde0"), 2.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(20.0, -48.0), center + Vector2(8.0, -56.0), center + Vector2(10.0, -43.0),
	]), pink)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(20.0, -48.0), center + Vector2(32.0, -56.0), center + Vector2(30.0, -43.0),
	]), pink)
	canvas.draw_circle(center + Vector2(20.0, -48.0), 5.0, pink_dark)


func _draw_cotton_throw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var windup := clampf(float(context.get("stage3_teddy_cotton_throw_windup_ratio", 0.0)), 0.0, 1.0)
	if windup > 0.0:
		var center := _boss_bottom_center(context) + shake_offset
		for index in range(4):
			var angle := (1.0 - windup) * TAU * 2.0 + index * PI * 0.5
			canvas.draw_circle(center + Vector2.from_angle(angle) * 25.0 * windup, 5.0 + 5.0 * (1.0 - windup), Color(1.0, 0.94, 0.91, 0.75))
	for value in _as_array(context.get("stage3_teddy_cotton_projectiles", [])):
		if not (value is Dictionary):
			continue
		var projectile: Dictionary = value
		var pos := _as_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		var size := float(projectile.get("size", 22.0))
		var pulse := 1.0 + sin(float(projectile.get("wobble", 0.0)) * 2.0) * 0.10
		canvas.draw_circle(pos, size * pulse + 4.0, Color(1.0, 0.62, 0.74, 0.28))
		canvas.draw_circle(pos, size * pulse, Color("fff5f0"))
		canvas.draw_circle(pos + Vector2(-4.0, -5.0), size * 0.45, Color("ffffff"))


func _draw_cotton_bombs(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var windup := clampf(float(context.get("stage3_teddy_cotton_bomb_windup_ratio", 0.0)), 0.0, 1.0)
	if windup > 0.0:
		var center := _boss_bottom_center(context) + shake_offset
		for index in range(5):
			var angle := (1.0 - windup) * TAU * 3.0 + index * TAU / 5.0
			canvas.draw_circle(center + Vector2.from_angle(angle) * 30.0 * windup, 7.0 + 7.0 * (1.0 - windup), Color(1.0, 0.48, 0.65, 0.7))
	for value in _as_array(context.get("stage3_teddy_cotton_bombs", [])):
		if not (value is Dictionary):
			continue
		var bomb: Dictionary = value
		var pos := _as_vector2(bomb.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		var size := float(bomb.get("size", 24.0)) * (1.0 + sin(float(bomb.get("pulse", 0.0)) * 3.0) * 0.15)
		canvas.draw_circle(pos, size + 8.0, Color(1.0, 0.25, 0.3, 0.26), false, 3.0, true)
		canvas.draw_circle(pos, size, Color("ffc8dc"))
		canvas.draw_circle(pos + Vector2(-4.0, -5.0), size * 0.55, Color("fff0f5"))
	for value in _as_array(context.get("stage3_teddy_cotton_fragments", [])):
		if not (value is Dictionary):
			continue
		var fragment: Dictionary = value
		var pos := _as_vector2(fragment.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		var size := float(fragment.get("size", 10.0))
		canvas.draw_circle(pos, size, Color("ffb5cf"))
		canvas.draw_circle(pos + Vector2(-2.0, -2.0), size * 0.45, Color("ffe8f0"))


func _draw_ghost_curve(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	for value in _as_array(context.get("stage3_teddy_ghost_trail", [])):
		if not (value is Dictionary):
			continue
		var trail: Dictionary = value
		var life := clampf(float(trail.get("life", 0.0)), 0.0, 1.0)
		var pos := _as_vector2(trail.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		var size := float(trail.get("size", 14.0))
		canvas.draw_circle(pos, size * (0.7 + life * 0.3), Color(0.58, 0.95, 0.86, life * 0.45), false, 2.0, true)


func _draw_deadly_hug(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if bool(context.get("stage3_teddy_hug_rush_active", false)):
		_draw_hug_silhouette(canvas, Vector2(Geometry.width(context) * 0.5, float(context.get("stage3_teddy_hug_rush_y", 0.0))) + shake_offset, 1.55, Color(0.60, 0.34, 0.25, 0.72))
	var ratio := clampf(float(context.get("stage3_teddy_hug_ratio", 0.0)), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var fade := minf(1.0, (1.0 - ratio) * 10.0) * minf(1.0, ratio * 5.0)
	var zone := Rect2(Geometry.hug_zone(Geometry.width(context)).position + shake_offset, Geometry.hug_zone(Geometry.width(context)).size)
	canvas.draw_rect(zone, Color(0.21, 0.09, 0.05, 0.36 * fade), true)
	canvas.draw_rect(zone, Color(0.72, 0.34, 0.20, 0.75 * fade), false, 3.0, true)
	for x in range(int(zone.position.x), int(zone.end.x) + 1, 30):
		canvas.draw_line(Vector2(x, zone.position.y), Vector2(x, zone.end.y), Color(0.58, 0.35, 0.25, 0.35 * fade), 1.0)
	for y in range(int(zone.position.y), int(zone.end.y) + 1, 30):
		canvas.draw_line(Vector2(zone.position.x, y), Vector2(zone.end.x, y), Color(0.58, 0.35, 0.25, 0.35 * fade), 1.0)
	_draw_ellipse(canvas, zone.get_center() + Vector2(-72.0, 15.0), Vector2(90.0, 25.0), Color(0.57, 0.32, 0.22, 0.24 * fade))
	_draw_ellipse(canvas, zone.get_center() + Vector2(72.0, 15.0), Vector2(90.0, 25.0), Color(0.57, 0.32, 0.22, 0.24 * fade))


func _draw_hug_silhouette(canvas: CanvasItem, center: Vector2, scale_value: float, color: Color) -> void:
	_draw_ellipse(canvas, center + Vector2(0.0, 18.0) * scale_value, Vector2(42.0, 46.0) * scale_value, color)
	canvas.draw_circle(center + Vector2(0.0, -26.0) * scale_value, 28.0 * scale_value, color)
	canvas.draw_circle(center + Vector2(-24.0, -49.0) * scale_value, 12.0 * scale_value, color)
	canvas.draw_circle(center + Vector2(24.0, -49.0) * scale_value, 12.0 * scale_value, color)
	canvas.draw_circle(center + Vector2(-10.0, -29.0) * scale_value, 4.0 * scale_value, Color(0.05, 0.03, 0.03, color.a))
	canvas.draw_circle(center + Vector2(10.0, -29.0) * scale_value, 4.0 * scale_value, Color(0.05, 0.03, 0.03, color.a))


func _draw_heart_beam(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	for value in _as_array(context.get("stage3_teddy_heart_trail", [])):
		if value is Dictionary:
			var trail: Dictionary = value
			_draw_heart(canvas, _as_vector2(trail.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset, 5.0, Color(1.0, 0.32, 0.56, float(trail.get("life", 0.0)) * 0.55))
	var projectile: Variant = context.get("stage3_teddy_heart_projectile", {})
	if projectile is Dictionary and not projectile.is_empty():
		var pos := _as_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		_draw_heart(canvas, pos, float(projectile.get("size", 12.0)), Color("ff6098"))
	for value in _as_array(context.get("stage3_teddy_heart_particles", [])):
		if value is Dictionary:
			var particle: Dictionary = value
			_draw_heart(
				canvas,
				_as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset,
				float(particle.get("size", 4.0)),
				Color(1.0, 0.35, 0.58, clampf(float(particle.get("life", 0.0)), 0.0, 1.0))
			)


func _draw_player_slow(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	var ratio := clampf(float(context.get("stage3_teddy_cotton_slow_ratio", 0.0)), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var pos := _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO)
	var size := _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0))
	_draw_ellipse(canvas, pos + Vector2(size.x * 0.5, size.y - 3.0) + shake_offset, Vector2(size.x * 0.5 + 20.0, 10.0), Color(1.0, 0.45, 0.70, ratio * 0.55))


func _draw_whiteout(canvas: CanvasItem, context: Dictionary) -> void:
	var ratio := clampf(float(context.get("stage3_teddy_blackout_ratio", 0.0)), 0.0, 1.0)
	if ratio > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(Geometry.width(context), HEIGHT)), Color(1.0, 1.0, 1.0, ratio), true)


func _draw_heart(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var lobe := size * 0.48
	canvas.draw_circle(center + Vector2(-lobe, -lobe * 0.35), lobe, color)
	canvas.draw_circle(center + Vector2(lobe, -lobe * 0.35), lobe, color)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-size, 0.0),
		center + Vector2(size, 0.0),
		center + Vector2(0.0, size * 1.25),
	]), color)


func _draw_stitches(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	for index in range(12):
		var angle := TAU * float(index) / 12.0
		var tangent := Vector2(-sin(angle), cos(angle)) * 3.0
		var point := center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
		canvas.draw_line(point - tangent, point + tangent, color, 1.0, true)


func _draw_ellipse(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	_draw_ellipse_polygon(canvas, center, radii, color, ELLIPSE_SEGMENTS)


func _draw_ellipse_polygon(
	canvas: CanvasItem,
	center: Vector2,
	radii: Vector2,
	color: Color,
	segments: int
) -> void:
	var points := build_ellipse_points_for_tests(center, radii, segments)
	# GRT-006: even though the ordered positive-radius ellipse is convex by
	# construction, fail closed before asking draw_colored_polygon to fill an
	# invalid point set. This never mutates the caller-owned canvas transform.
	if Geometry2D.triangulate_polygon(points).is_empty():
		return
	canvas.draw_colored_polygon(points, color)


func build_ellipse_points_for_tests(
	center: Vector2,
	radii: Vector2,
	segments: int = ELLIPSE_SEGMENTS
) -> PackedVector2Array:
	var safe_segments := maxi(3, segments)
	var safe_radii := Vector2(maxf(0.001, radii.x), maxf(0.001, radii.y))
	var points := PackedVector2Array()
	for index in range(safe_segments):
		var angle := TAU * float(index) / float(safe_segments)
		points.append(
			center + Vector2(cos(angle) * safe_radii.x, sin(angle) * safe_radii.y)
		)
	return points


func _boss_bottom_center(context: Dictionary) -> Vector2:
	var pos := _as_vector2(context.get("boss_draw_pos", context.get("boss_pos", Geometry.boss_origin(context))), Geometry.boss_origin(context))
	var size := _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	return pos + Vector2(size.x * 0.5, size.y)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _as_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []
