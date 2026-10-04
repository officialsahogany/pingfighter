extends SceneTree

const Geometry := preload("res://scripts/stages/stage4/stage4_playfield_geometry.gd")
const Map := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Bird := preload("res://scripts/stages/stage4/stage4_bird_event.gd")
const Monk := preload("res://scripts/stages/stage4/stage4_brazier_monk_event.gd")
const Moon := preload("res://scripts/stages/stage4/stage4_moon_event.gd")
const Destruction := preload("res://scripts/stages/stage4/stage4_temple_destruction_event.gd")
const Ponk := preload("res://scripts/stages/stage4/stage4_ponk_skill_state.gd")
const Builder := preload("res://scripts/stages/stage4/stage4_ponk_fx_context_builder.gd")
const Renderer := preload("res://scripts/stages/stage4/stage4_playfield_renderer.gd")
const Hud := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const CardSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
var failures: Array[String] = []
var assertions := 0

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	for width in [760.0, 1334.0]:
		_check_runtime(width)
		_check_hud(width)
	await _check_ripple_warp_units()
	if failures.is_empty():
		print("stage4_wide_geometry_smoke: ok assertions=", assertions)
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _check_runtime(width: float) -> void:
	var map := Map.new()
	var bird := Bird.new()
	var monk := Monk.new()
	var moon := Moon.new()
	var destruction := Destruction.new()
	var state := Ponk.new()
	var deps := {"stage4_bird_event": bird, "stage4_brazier_monk_event": monk,
		"stage4_moon_event": moon, "stage4_temple_destruction_event": destruction, "stage4_ponk_skill_state": state}
	var context := {"current_stage": 4, "width": width, "height": 750.0, "ball_active": false, "waiting_for_serve": true,
		"boss_pos": Geometry.boss_origin({"width": width}), "boss_paddle_size": Vector2(100, 40),
		"player_pos": Geometry.player_origin({"width": width}), "player_paddle_size": Vector2(155, 50)}
	map.update(0.0, context, deps)
	for event: Object in [map, bird, monk, moon, destruction]:
		_expect(event.playfield_width == width, "production map fanout carries width to " + event.get_script().resource_path)
	_expect(bird.force_spawn_bird("right"), "spawn right bird")
	_expect(bird.crows[0].x == width + 50.0, "right bird enters beyond real wall")
	bird.crows[0].x = width - 10.0
	bird.crows[0].vx = 0.0
	bird.update(0.01, context)
	_expect(bird.crows.size() == 1, "bird survives wide wing")
	bird.crows[0].x = width + 101.0
	bird.update(0.01, context)
	_expect(bird.crows.is_empty(), "bird exits beyond real wall")
	_expect(map.get_brazier_position() == Vector2(width * 0.5, 570), "brazier follows midpoint")
	if width > 760.0:
		_expect(not map.check_smoke_touches_brazier(380, 570, 5, deps), "old midpoint cannot light wide brazier")
	_expect(map.check_smoke_touches_brazier(width * 0.5, 570, 5, deps), "smoke lights visible brazier")
	_expect(monk.monks.size() == 5, "brazier spawns five monks")
	_expect(monk.monks[2].x == width * 0.5, "monk spawn aligned to temple entrance")
	_expect(monk.get_brazier_position() == map.get_brazier_position(), "facade and monk agree")
	for entry: Dictionary in monk.monks:
		_expect(entry.target_x >= width * (100.0 / 760.0) and entry.target_x <= width * (500.0 / 760.0), "monk roam lanes are width fractions")
	monk.trigger_smoke_grenade_monk_return()
	monk._start_returning(monk.monks[0])
	_expect(monk.monks[0].target_x == width * 0.5, "return lane targets moved entrance")
	moon.textures_loaded = true
	moon.force_spawn_moon_fragments(1, Vector2(width * 0.85, 600))
	_expect(moon._get_fragment_origin().x == width + 24.0 and moon.moon_fragments[0].x >= width + 16.0 and moon.moon_fragments[0].x <= width + 36.0, "moon launches from real right boundary with unchanged jitter")
	_expect(moon._get_temple_hitbox() == Rect2(width * 0.5 - 130, 120, 260, 330), "temple collision recenters with unchanged size")
	moon.moon_fragments[0].x = width - 10
	moon.moon_fragments[0].y = 500.0
	moon.moon_fragments[0].vx = 0.0
	moon.moon_fragments[0].vy = 0.0
	moon.update(0.01, context)
	_expect(not moon.moon_fragments[0].impact, "moon fragment survives wide wing")
	moon.moon_fragments[0].x = width + 100
	moon.update(0.01, context)
	_expect(moon.moon_fragments[0].impact, "moon fragment retires beyond real boundary")
	destruction.start_destruction_animation("wide_seal")
	for tick in range(65):
		destruction.update(0.1, context)
	_expect(destruction.destruction_phase >= Destruction.PHASE_COLLAPSING, "real destruction wave reaches temple")
	_expect(destruction._wave_start().x == width + 24 and destruction._wave_target().x == width * 0.5, "wave endpoints follow width")
	_expect(not destruction.collapse_debris.is_empty(), "collapse generates real payload")
	var renderer := Renderer.new()
	_expect(renderer._object_scale(Vector2(width / 760.0, 1.0)) == Vector2.ONE, "runtime payload and sprite sizes are not widened twice")
	var layout := Layout.new().build_game_layout(Vector2(1920, 1080), width, 750)
	context.merge(layout, true)
	var fx := Builder.new().build_illusion(context, state._illusion_state, 1.0)
	var expected := Rect2(layout.game_offset, layout.game_size) if width > 760 else Rect2()
	_expect(fx.clip_rect_canvas.is_equal_approx(expected), "wide ripple gets policy field rectangle; mobile retains full screen")
	state.reset()
	map.reset()
	for event: Object in [bird, monk, moon, destruction]:
		event.reset()
		_expect(event.playfield_width == 760.0, "reset clears width before next entry")

func _check_hud(width: float) -> void:
	var state := Ponk.new()
	var layout := Layout.new().build_game_layout(Vector2(1920, 1080), width, 750.0)
	var context := {"current_stage": 4, "width": width, "view_size": Vector2(1920, 1080)}
	context.merge(layout)
	context.merge(state.get_skill_card_hud_context())
	var cards := Hud.new().build_card_layout(context)
	_expect(not cards.is_empty(), "Ponk cards present at width " + str(width))
	if not cards.is_empty():
		_expect(cards.rects.size() == 3, "all three skill cards present")
		if width > 760:
			_expect(Rect2(layout.game_offset, layout.game_size).encloses(CardSpec.get_tray_rect(cards.stack_rect, context)), "wide tray stays inside field")
	state.reset()

# GRT-046: the wide ripple clip is framebuffer px, but its warp (intensity_px /
# chroma_offset_px) is canvas units on both layouts. Halving content_scale_size
# forces a 4K-like stretch so the two spaces differ; the production sync must
# then put the same 27-unit warp on screen as mobile.
func _check_ripple_warp_units() -> void:
	var window := get_root()
	var restore_scale_size := window.content_scale_size
	window.content_scale_size = Vector2i(maxi(1, window.size.x / 2), maxi(1, window.size.y / 2))
	var stretch := window.get_final_transform().get_scale()
	_expect(stretch.x > 1.5 and stretch.y > 1.5, "ripple warp seal needs a non-unit stretch, got " + str(stretch))
	for width in [760.0, 1334.0]:
		var canvas := Node2D.new()
		window.add_child(canvas)
		var view := canvas.get_viewport_rect().size
		var state := Ponk.new()
		state.force_activate_illusion()
		state.set("illusion_timer_frames", 270.0)
		var context := {"current_stage": 4, "width": width, "height": 750.0}
		context.merge(Layout.new().build_game_layout(view, width, 750.0), true)
		# The first sync parents the host deferred; the second runs inside the tree.
		state._presentation_coordinator.sync_illusion_fx_host(canvas, context, true)
		await process_frame
		state._presentation_coordinator.sync_illusion_fx_host(canvas, context, true)
		var host: Node = canvas.get_node_or_null("PonkIllusionRippleFxHost")
		_expect(host != null and host.is_inside_tree(), "production sync parents the ripple host at width " + str(width))
		if host != null:
			var status: Dictionary = host.get_debug_status()
			# The shader shifts SCREEN_UV by intensity_px / view_size_px, and the
			# framebuffer is the canvas view stretched, so canvas warp = that * view.
			var warp: Vector2 = float(status.intensity_px) * view / (status.view_size_px as Vector2)
			_expect(warp.is_equal_approx(Vector2(27.0, 27.0)), "ripple warp at width %s stays 27 canvas units under stretch %s, got %s" % [str(width), str(stretch), str(warp)])
			if width > 760.0:
				var clip: Rect2 = state._presentation_coordinator.build_illusion_fx_context(context, canvas).clip_rect_canvas
				var clip_px: Rect2 = window.get_final_transform() * canvas.get_canvas_transform() * clip
				_expect(bool(status.clip_enabled) and (status.clip_rect_px as Rect2).is_equal_approx(clip_px), "wide ripple clip stays in framebuffer px")
				_expect(not clip_px.is_equal_approx(clip), "stretched clip differs from its canvas rect, so the warp leg is not vacuous")
		state.reset()
		canvas.free()
	window.content_scale_size = restore_scale_size

func _expect(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures.append(message)
