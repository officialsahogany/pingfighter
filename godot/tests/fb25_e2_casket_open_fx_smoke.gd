extends SceneTree

# 피드백25 E2 금기개함 개함 연출 씰. C 픽스처(실제 선택 상태·렌더러·크롬)와 프로덕션 드로우 경로
# (pandora runtime draw_selection → renderer → chrome + E2 sync)로 t 경계별 활성 겹, 스킵(t 점프) 뒤
# 잔존 0, 확정 뒤 tear_down, 경계 정리, 미장착 런 프리웜 0, LOD 타임라인 동일을 단언한다.
# 역방향(자체 시계 사본 → 스킵 레그 RED)은 run_fb25_e2_casket_fx_reverse.ps1.
const HostScript := preload("res://scripts/effects/pandora_casket_open_fx_host.gd")
const Fixture := preload("res://tests/support/fb25_c_casket_fixture.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const VIEW := Vector2(760, 750)

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	await verify_unequipped_gate()
	await verify_production_timeline()
	await verify_direct_lod_and_late_begin()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("FB25_E2_CHECKS checks=%d failures=%s" % [checks, str(failures)])
	print("fb25_e2_casket_open_fx_smoke: %s" % ["ok" if failures.is_empty() else "FAILED"])
	quit(0 if failures.is_empty() else 1)


func verify_unequipped_gate() -> void:
	var cold := Fixture.new()
	var canvas := Node2D.new()
	root.add_child(canvas)
	expect(cold.pandora.prewarm_chrome_step(cold.runtime, canvas), "unequipped prewarm completes immediately")
	expect(cold.runtime.pandora_legacy_selection_renderer.open_fx == null and canvas.get_child_count() == 0, "unequipped run creates no E2 host or canvas child")
	cold.runtime.owned = true
	expect(cold.pandora.prewarm_chrome_step(cold.runtime, canvas) and cold.runtime.pandora_legacy_selection_renderer.open_fx == null, "owned-but-unequipped still creates no E2 host")
	# Late equip through the production update lane creates and warms the renderer-owned host.
	cold.runtime.equipped = true
	cold.start(canvas)
	var steps := 0
	while cold.runtime.pandora_legacy_selection_renderer.is_open_fx_prewarm_pending(true) and steps < 400:
		cold.pandora.update_selection_overlay(cold.runtime, 1.0 / 60.0)
		steps += 1
		await process_frame
	var late: Node2D = cold.runtime.pandora_legacy_selection_renderer.open_fx
	expect(late != null and late.is_prewarmed() and late.get_parent() == canvas, "late equip warms a renderer-created host on the selection owner canvas (%d steps)" % steps)
	cold.pandora.clear_runtime(cold.runtime)
	cold.runtime.pandora_legacy_selection_renderer = null
	await process_frame
	expect(not is_instance_valid(late), "renderer destruction frees its attached host")
	canvas.free()
	await process_frame
	print("FB25_E2_PHASE unequipped_gate")


func verify_production_timeline() -> void:
	var fixture := Fixture.new()
	var runtime := fixture.runtime
	runtime.equipped = true
	var renderer: Object = runtime.pandora_legacy_selection_renderer
	# Injectable class (reverse copies swap HostScript); the renderer still owns/attaches/syncs it.
	renderer.open_fx = HostScript.new()
	var canvas := Fixture.Surface.new()
	canvas.runtime = runtime
	canvas.pandora = fixture.pandora
	canvas.view = VIEW
	root.add_child(canvas)
	var deadline := Time.get_ticks_msec() + 30000
	while not fixture.pandora.prewarm_chrome_step(runtime, canvas) and Time.get_ticks_msec() < deadline:
		await process_frame
	var host: Node2D = renderer.open_fx
	var chrome: Object = renderer.chrome
	expect(chrome.is_prewarmed() and host.is_prewarmed() and host.get_parent() == canvas and not host.visible, "equipped lane warms chrome and the E2 host together")
	expect(host.flare.get_parent() == host and host.gold.get_parent() == host and not host.gold.visible and not host.gold.emitting, "warm draws park every node hidden under the host")
	expect(host.active_layer_count() == 0 and not host.playing, "boot leaves no live presentation")
	var state: Object = runtime.pandora_legacy_selection_state
	fixture.start(canvas)
	# [t, transient layers, afterglow, burst, pops, landings]
	var timeline: Array = [
		[0.30, 0, false, 0, 0, 0], [0.50, 4, false, 0, 0, 0], [0.76, 8, true, 1, 0, 0], [1.00, 5, true, 1, 1, 0],
		[1.20, 4, true, 1, 3, 0], [1.42, 3, true, 1, 3, 1], [1.60, 3, true, 1, 3, 3], [1.85, 1, true, 1, 3, 3],
		[2.10, 1, true, 1, 3, 3], [2.30, 0, true, 1, 3, 3],
	]
	for step: Array in timeline:
		state.timer_frames = float(step[0]) * 60.0
		await render(canvas)
		expect(host.playing and host.visible, "host live at t=%.2f" % float(step[0]))
		expect(host.transient_layer_count() == int(step[1]), "transient layers at t=%.2f expected %d got %d" % [float(step[0]), int(step[1]), host.transient_layer_count()])
		expect(host.afterglow.visible == bool(step[2]), "afterglow at t=%.2f expected %s" % [float(step[0]), str(step[2])])
		expect(host.burst_count == int(step[3]) and host.pop_count == int(step[4]) and host.landing_count == int(step[5]),
			"events at t=%.2f expected burst %d pops %d landings %d got %d/%d/%d" % [float(step[0]), int(step[3]), int(step[4]), int(step[5]), host.burst_count, host.pop_count, host.landing_count])
	expect(host.skip_count == 0, "monotonic clock never counts as a skip")
	state.timer_frames = 0.5 * 60.0
	await render(canvas)
	expect(host.skip_count == 1 and host.burst_count == 1 and host.transient_layer_count() == 4, "clock rewind (restart) retires transients and re-reads the seam")
	# Seam geometry follows C's lid points; the flare/afterglow sit at C's launch origin.
	var body := Layout.animated_body_rect(VIEW, 0.5)
	var left := Layout.lid_point(HostScript.LID_FRONT_EDGE[0], body, 0.5)
	var right := Layout.lid_point(HostScript.LID_FRONT_EDGE[1], body, 0.5)
	expect(host.seam.position.is_equal_approx((left + right) * 0.5) and absf(host.seam.rotation - (right - left).angle()) < 0.001, "seam band lies on C's painted lid front edge")
	expect(left.y > body.position.y + body.size.y * 0.35 and left.y < body.position.y + body.size.y * 0.55, "lid front edge sits on the casket seam, not the canvas margin")
	state.timer_frames = 0.80 * 60.0
	await render(canvas)
	var origin := body.position + Vector2(body.size.x * 0.5, body.size.y * 0.29)
	expect(host.flare.position.distance_to(origin) < body.size.y * 0.1 and host.sweep.position.is_equal_approx(body.get_center()), "flare at C's launch origin, sweep centred on the body")
	expect(host.sweep.texture == chrome.textures[0] and host.sweep.scale.is_equal_approx(body.size / host.sweep.texture.get_size()), "sweep uses C's body texture at the body rect (texture alpha = clip)")
	# Skip: C jumps the timer to SELECTABLE_START; passed events never fire, transients vanish.
	fixture.start(canvas)
	state.timer_frames = 0.50 * 60.0
	await render(canvas)
	expect(host.transient_layer_count() == 4 and host.burst_count == 0, "pre-skip seam only")
	expect(state.skip_intro(), "C skip accepted after SKIP_START")
	await render(canvas)
	expect(host.skip_count == 1 and host.transient_layer_count() == 0 and host.burst_count == 0 and not host.gold.visible and host.pop_count == 0 and host.landing_count == 0, "skip jump: no residual transient, no retroactive burst/pops/landings")
	expect(host.afterglow.visible and host.afterglow.modulate.a > 0.3, "open casket afterglow remains after skip")
	# Confirmation tail fades the afterglow; the finished grant retires the host.
	fixture.pandora.confirm_selection(runtime, 1, canvas)
	expect(state.confirming, "confirmation started")
	state.confirm_timer_frames = Layout.CONFIRM_DURATION * 60.0 * 0.5
	await render(canvas)
	expect(host.afterglow.visible and host.afterglow.modulate.a < 0.35, "confirm tail fades the afterglow")
	fixture.pandora.update_selection_overlay(runtime, Layout.CONFIRM_DURATION)
	expect(not state.active and not host.playing and host.active_layer_count() == 0 and not host.visible, "finished confirmation tears the host down")
	# Boundary normalize while live.
	fixture.start(canvas)
	state.timer_frames = 1.0 * 60.0
	await render(canvas)
	expect(host.playing and host.transient_layer_count() > 0, "live before boundary")
	fixture.pandora.normalize_selection_for_boundary(runtime)
	expect(not host.playing and host.active_layer_count() == 0, "boundary normalize retires the host")
	# Inactive state observed by the draw pass also closes it.
	fixture.start(canvas)
	state.timer_frames = 1.0 * 60.0
	await render(canvas)
	state.clear_selection(true)
	host.sync(state, chrome.textures[0], VIEW, false)
	expect(not host.playing, "inactive state through the draw pass closes the host")
	canvas.free()
	await process_frame
	print("FB25_E2_PHASE production_timeline")


func verify_direct_lod_and_late_begin() -> void:
	var fixture := Fixture.new()
	fixture.runtime.equipped = true
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = HostScript.new()
	host.attach(canvas)
	var steps := 0
	while not host.prewarm() and steps < 8:
		steps += 1
		await process_frame
	expect(host.is_prewarmed(), "direct host prewarm")
	var state: Object = fixture.runtime.pandora_legacy_selection_state
	fixture.start(canvas)
	state.timer_frames = 0.50 * 60.0
	host.sync(state, null, VIEW, true)
	state.timer_frames = 0.80 * 60.0
	host.sync(state, null, VIEW, true)
	expect(host.reduced_fx and host.flare.visible and host.gold.visible and not host.sweep.visible and host.burst_count == 1, "LOD keeps the timeline (fewer particles); no body texture hides only the sweep")
	for t: float in [1.0, 1.2, 1.4, 1.6, 1.85, 2.1, 2.35]:
		state.timer_frames = t * 60.0
		host.sync(state, null, VIEW, true)
	expect(host.transient_layer_count() == 0 and host.afterglow.visible and host.pop_count == 3 and host.landing_count == 3 and host.skip_count == 0, "LOD run settles like the full run")
	host.tear_down()
	# A late first frame (host joins at t=1.0) never fires the events already passed.
	state.timer_frames = 1.0 * 60.0
	host.sync(state, null, VIEW, false)
	expect(host.playing and host.burst_count == 0 and host.pop_count == 0 and not host.gold.visible and not host.sparks.visible and host.flare.visible and host.afterglow.visible, "late begin marks passed events without emitting (time-window sprites still show)")
	host.tear_down()
	canvas.free()
	await process_frame
	print("FB25_E2_PHASE direct_lod_late_begin")


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
