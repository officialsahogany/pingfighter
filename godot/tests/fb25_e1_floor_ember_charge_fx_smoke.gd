extends SceneTree

# 피드백25 E1 층 전환 불씨 비행 씰. B 모델 픽스처(count 3)로 t 별 비행체·헤일로 수, 도착 후 0,
# 스킵 후 0, 경계 tear_down 뒤 자식 활성 0, 스코프 suspend 예외 근거, 부트 프리웜 6단계,
# 드로어 프로덕션 패스(B 픽스처 + 실제 드로어)를 단언한다. 역방향은 run_fb25_e1_floor_ember_fx_reverse.ps1.
const HostScript := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const FxBase := preload("res://scripts/core/battle_field_fx_host.gd")
const Boot := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Drawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Fixture := preload("res://tests/support/fb25_b_floor_ember_fixture.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const VIEW := Rect2(0, 0, 1520, 1500)

var failures: Array[String] = []
var checks := 0
var _boot_drawer: RefCounted = null


class ScopedProbe:
	extends FxBase
	func tear_down(free_self: bool = false) -> void:
		super.tear_down(free_self)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Pieces.prewarm()
	await verify_model_fixture()
	await verify_rev1_visibility()
	await verify_scope_exception()
	await verify_boot_step()
	await verify_production_draw_pass()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	for failure: String in failures:
		push_error(failure)
	print("FB25_E1_CHECKS checks=%d failures=%s" % [checks, str(failures)])
	print("fb25_e1_floor_ember_charge_fx_smoke: %s" % ["ok" if failures.is_empty() else "FAILED"])
	quit(0 if failures.is_empty() else 1)


func make_host(canvas: Node) -> Node2D:
	var host: Node2D = HostScript.new()
	host.attach(canvas)
	var steps := 0
	while not host.prewarm() and steps < 8:
		steps += 1
		await process_frame
	expect(host.is_prewarmed() and steps >= 1 and steps <= 3, "prewarm needs the warm frame then parks (%d steps)" % steps)
	expect(host.tails.get_parent() == host and host.halos[0].get_parent() == host and not host.tails.visible, "warm draw returns particles and halo to the host, hidden")
	expect(host.active_layer_count() == 0 and not host.visible and not host.playing, "boot leaves no live presentation")
	return host


func make_model(count: int, hud: bool) -> Charge:
	if hud:
		Row.last_player_layout = {"anchor": Vector2(700.0, 30.0), "direction": -1.0, "pitch": 24.0, "height": 18.0, "socket_center_y": 38.0}
		Row.last_player_frame = Engine.get_process_frames()
	else:
		Row.last_player_layout = {}
		Row.last_player_frame = -1
	var charge := Charge.new()
	charge.prepare(2, count, 1, 7, Vector2(400.0, 500.0))
	charge.begin(1 + count, null, null, Vector2(760.0, 20.0))
	return charge


func verify_model_fixture() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = await make_host(canvas)
	var charge := make_model(3, true)
	var model: Dictionary = charge.get_visual_model()
	expect(model.active and model.count == 3 and model.hud_available and model.targets.size() == 3, "count 3 model fixture with HUD targets")
	var times: PackedFloat32Array = model.arrival_times
	var duration := Tuning.floor_ember_charge_duration(3)
	# t 별 활성 비행체: 출발 전 배지만 → i 출발 → 도착 후 헤일로.
	var timeline: Array = [
		[0.10, 0, 0, true], [Tuning.EMBER_CHARGE_LEAD + 0.05, 1, 0, true], [times[0] - Tuning.EMBER_CHARGE_FLIGHT + Tuning.EMBER_CHARGE_STAGGER + 0.05, 2, 0, true],
		[times[2] - Tuning.EMBER_CHARGE_FLIGHT + 0.05, 3, 0, false], [times[0] + 0.05, 2, 1, false], [times[1] + 0.05, 1, 2, false],
		[times[2] + 0.05, 0, 2, false], [times[2] + 0.30, 0, 0, false], [duration - 0.05, 0, 0, false],
	]
	for step: Array in timeline:
		charge.sample(float(step[0]))
		host.sync(model, VIEW, false)
		expect(host.playing and host.visible, "host stays live at t=%.2f" % float(step[0]))
		expect(host.flight_count() == int(step[1]), "flights at t=%.2f expected %d got %d" % [float(step[0]), int(step[1]), host.flight_count()])
		expect(host.halo_count() == int(step[2]), "halos at t=%.2f expected %d got %d" % [float(step[0]), int(step[2]), host.halo_count()])
		expect(host.badge.visible == bool(step[3]), "badge at t=%.2f expected %s" % [float(step[0]), str(step[3])])
	charge.sample(duration + 0.01)
	host.sync(model, VIEW, false)
	expect(not model.active and not host.playing and host.active_layer_count() == 0 and not host.visible, "natural completion tears the host down (arrived 0 live)")
	print("FB25_E1_PHASE natural_completion")
	# 궤적·도착 헤일로 (B 의 arrived 는 앞으로만 진행하므로 시각 순서대로 샘플한다).
	charge = make_model(3, true)
	model = charge.get_visual_model()
	var first_target: Vector2 = model.targets[0]
	# 피드백28 A8: 비행은 ease-in(quad) 이라 경로 중점은 시간 sqrt(0.5) 에 온다.
	charge.sample(Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT * sqrt(0.5))
	host.sync(model, VIEW, false)
	var mid: Vector2 = host.flames[0].position
	expect(mid.y < lerpf(float(model.origin.y), first_target.y, 0.5) - 20.0 and mid.x > minf(first_target.x, float(model.origin.x)) - 60.0 and mid.x < maxf(first_target.x, float(model.origin.x)) + 60.0, "mid flight arcs above the chord (convex upward bezier)")
	expect(host.tails.visible and host.tails.get_parent() == host, "tail emitter live during flight")
	charge.sample(times[0] - 0.02)
	host.sync(model, VIEW, false)
	var flight: Vector2 = host.flames[0].position
	expect(flight.distance_to(first_target) < 40.0 and flight.y >= first_target.y - 40.0, "flight 0 nearly lands on its slot before arrival")
	charge.sample(times[0] + 0.02)
	host.sync(model, VIEW, false)
	expect(host.halos[0].position == first_target and host.halos[0].modulate.a > 0.1 and not host.flames[0].visible, "arrival halo pops on the adjacent HUD slot")
	# 스킵: 비행 즉시 소거·마지막 헤일로 1회·0.25s 뒤 0.
	expect(host.flight_count() == 2 and host.halo_count() == 1, "pre-skip state: two flights, one halo")
	charge.sample(times[0] + 0.05)
	charge.skip()
	host.sync(model, VIEW, false)
	expect(model.skipped and host.flight_count() == 0 and host.halo_count() == 1 and not host.badge.visible, "skip removes every flight and keeps one final halo")
	expect(host.halos[2].visible and not host.halos[0].visible, "final halo sits on the last slot only")
	# 제품의 B 시계는 스킵에서 세그먼트 끝으로 점프한다(리뷰 P2). 한 프레임의 점프가 마지막 헤일로를 끝내면 안 된다.
	model.elapsed_sec = duration + 0.01
	host.sync(model, VIEW, false)
	expect(host.playing and host.halo_count() == 1 and host.halos[2].visible, "B clock jump after skip does not expire the final halo in one frame")
	var skip_syncs := 1
	while host.playing and skip_syncs < 40:
		model.elapsed_sec += 1.0 / 72.0
		host.sync(model, VIEW, false)
		skip_syncs += 1
	expect(not host.playing and host.active_layer_count() == 0, "skip halo ends and the host closes")
	expect(skip_syncs >= int(HostScript.HALO_POP * 60.0) and skip_syncs <= int(HostScript.HALO_POP * 72.0) + 2, "skip halo lifetime is presentation-bounded (%d syncs)" % skip_syncs)
	print("FB25_E1_PHASE skip")
	# 경계: clear() 뒤 sync → 자식 활성 0. 도중 clear 도 동일.
	charge = make_model(3, true)
	model = charge.get_visual_model()
	charge.sample(times[1] - 0.05)
	host.sync(model, VIEW, false)
	expect(host.playing and host.flight_count() >= 1, "live before boundary")
	charge.clear()
	host.sync(model, VIEW, false)
	var live_children := 0
	for child: Node in host.get_children():
		if child is CanvasItem and (child as CanvasItem).visible:
			live_children += 1
	expect(not host.playing and live_children == 0 and not host.tails.emitting, "map boundary clear leaves 0 active children")
	# HUD 없는 프레임: 폴백 targets 로 같은 연출(사라지지 않음).
	charge = make_model(2, false)
	model = charge.get_visual_model()
	expect(not model.hud_available, "fallback model without HUD")
	charge.sample(times[0] - 0.05)
	host.sync(model, VIEW, false)
	expect(host.playing and host.flight_count() == 2 and host.flames[0].position.y < 520.0, "fallback targets still fly")
	charge.sample(Tuning.floor_ember_charge_duration(2) + 0.01)
	host.sync(model, VIEW, false)
	expect(not host.playing, "fallback run closes")
	# 저성능 LOD 는 타임라인 동일.
	charge = make_model(3, true)
	model = charge.get_visual_model()
	charge.sample(times[1] + 0.05)
	host.sync(model, VIEW, true)
	expect(host.reduced_fx and host.flight_count() == 1 and host.halo_count() == 2, "LOD keeps the timeline")
	charge.clear()
	host.sync(model, VIEW, true)
	canvas.free()
	await process_frame
	expect(not is_instance_valid(host), "canvas release frees the attached host")
	print("FB25_E1_PHASE fixture_done")


func verify_scope_exception() -> void:
	# 근거: 탑 진입이 스코프를 suspend 하므로 스코프 자식은 지도 국면에 숨는다. 이 호스트는 캔버스 직속.
	var canvas := Node2D.new()
	root.add_child(canvas)
	var scoped := ScopedProbe.new()
	scoped.name = "ScopedControl"
	scoped.attach_to_canvas(canvas)
	var host: Node2D = await make_host(canvas)
	FxRegistry.suspend_from_canvas(canvas)
	await process_frame
	scoped.show()
	expect(not scoped.is_visible_in_tree(), "control: scoped battle host is hidden while the canvas scope is suspended")
	var charge := make_model(2, true)
	var model: Dictionary = charge.get_visual_model()
	charge.sample(Tuning.EMBER_CHARGE_LEAD + 0.1)
	host.sync(model, VIEW, false)
	expect(host.is_visible_in_tree() and host.top_level and host.get_parent() == canvas, "E1 host renders under a suspended scope as a top_level canvas child")
	FxRegistry.resume_from_canvas(canvas)
	charge.clear()
	host.sync(model, VIEW, false)
	FxRegistry.tear_down_from_canvas(canvas, true)
	canvas.free()
	await process_frame


func verify_rev1_visibility() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = await make_host(canvas)
	expect(host.tails.amount == 384 and is_equal_approx(host.tails.lifetime, 0.42) and is_equal_approx(HostScript.TAIL_RATE, 60.0), "rev1 tails: double pool/rate, lifetime +40 percent")
	var charge := make_model(1, true)
	var model: Dictionary = charge.get_visual_model()
	var quad := 18.0 / Pieces.FLAME_BODY_HEIGHT_RATIO / float(Pieces.FLAME_CELL)
	for point: Vector2 in [Vector2(0.0, 1.8), Vector2(0.85, 2.4), Vector2(1.0, 1.35)]:
		expect(is_equal_approx(host.flight_scale_at(point.x), point.y), "rev1 scale curve at %.2f = %.2f" % [point.x, point.y])
		# Invert the production quad ease-in (피드백28 A8) to sample the actual Sprite2D scale,
		# including the last visible frame immediately before B's arrival edge.
		var progress := minf(point.x, 0.999)
		var time := float(model.arrival_times[0]) - Tuning.EMBER_CHARGE_FLIGHT + Tuning.EMBER_CHARGE_FLIGHT * sqrt(progress)
		charge.sample(time)
		var before := var_to_str(model)
		host.sync(model, VIEW, false)
		expect(host.flames[0].visible and absf(host.flames[0].scale.y / quad - point.y) < 0.01, "rev1 sprite scale consumes curve at %.2f" % point.x)
		expect(var_to_str(model) == before, "rev1 host never mutates the B model")
	charge.clear()
	host.sync(model, VIEW, false)
	# Contract fixture for B rev2 before landing: active zero count and empty buffers.
	charge.prepare(2, 3, 7, 7, Vector2(400, 500))
	charge.begin(7, null, null, Vector2(760, 20))
	model.active = true
	model.requested = 3
	model.clamped = true
	model.elapsed_sec = 0.15
	var full_before := var_to_str(model)
	host.sync(model, VIEW, false)
	expect(model.targets.is_empty() and model.arrival_times.is_empty() and host.flight_count() == 0 and host.halo_count() == 0, "rev1 full row: zero flights/arrival halos, empty targets/times")
	expect(host.playing and host.badge.visible and host.badge.position.y < model.origin.y and host.launch_glow.visible and host.launch_glow.modulate.a > 0.1 and host.swirl_active and host.tails.visible, "rev1 full row: lift/glow/swirl active")
	expect(var_to_str(model) == full_before, "rev1 full model including requested/clamped is read-only")
	model.elapsed_sec = 0.31
	host.sync(model, VIEW, false)
	expect(not host.launch_glow.visible and host.badge.visible and host.swirl_active, "rev1 launch glow ends at LEAD, full swirl continues")
	model.elapsed_sec = 0.50
	host.sync(model, VIEW, false)
	expect(host.playing and model.active and not host.badge.visible and not host.swirl_active and not host.tails.visible and host.active_layer_count() == 0, "rev1 full presentation ends at 0.5s without ending B segment")
	model.active = false
	host.sync(model, VIEW, false)
	expect(not host.playing and not host.visible, "rev1 full row inactive boundary closes")
	model.active = true
	model.elapsed_sec = 0.15
	host.sync(model, VIEW, true)
	expect(host.reduced_fx and host.swirl_active, "rev1 full LOD retains swirl timing")
	model.skipped = true
	host.sync(model, VIEW, true)
	expect(host.active_layer_count() == 0 and not host.swirl_active, "rev1 full skip removes lift/glow/swirl without a fake arrival")
	charge.clear()
	host.sync(model, VIEW, true)
	expect(not host.playing and host.active_layer_count() == 0, "rev1 full clear tears down all layers")
	canvas.free()
	await process_frame
	print("FB25_E1_REV1 scale_points=3 full_flights=0 lift_glow_swirl=ok readonly=ok cleanup=ok")


func _boot_module(key: String) -> Object:
	return _boot_drawer if key == "battle_scene_drawer" else null


func verify_boot_step() -> void:
	_boot_drawer = Drawer.new()
	var canvas := Node2D.new()
	root.add_child(canvas)
	var controller := Boot.new()
	controller.set("_perk_overlay_node_prewarm_step", 6)
	var calls := 0
	while not controller._finish_runtime_perk_overlay_node_step(canvas, Callable(self, "_boot_module")) and calls < 8:
		calls += 1
		await process_frame
	var host: Node2D = _boot_drawer.get_floor_ember_charge_fx_host()
	expect(host != null and host.get_parent() == canvas and host.is_prewarmed(), "boot step 6 attaches and warms the drawer-owned host")
	expect(calls >= 1 and str(controller.stage_runtime_prewarm_detail_label) == "floor_ember_charge_fx", "boot step yields once with the E1 label")
	expect(int(controller.get("_perk_overlay_node_prewarm_step")) == 6, "step index is preserved until the caller advances it")
	expect(host.active_layer_count() == 0 and not host.visible, "boot leaves no live E1 presentation")
	controller = null
	_boot_drawer = null
	await process_frame
	expect(host == null or not is_instance_valid(host), "drawer destruction frees its attached host")
	canvas.free()
	await process_frame
	print("FB25_E1_PHASE boot_step")


func verify_production_draw_pass() -> void:
	Loader.load_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
	Fixture.MapHint.prewarm()
	Fixture.InfoHint.prewarm()
	var fixture := Fixture.new()
	var canvas := Fixture.SurfaceCanvas.new()
	canvas.fixture = fixture
	canvas.view_size = Vector2(1520, 1500)
	root.add_child(canvas)
	var steps := 0
	while not canvas.battle.prewarm_floor_ember_charge_fx(canvas) and steps < 8:
		steps += 1
		await process_frame
	var host: Node2D = canvas.battle.get_floor_ember_charge_fx_host()
	expect(host != null and host.get_parent() == canvas and host.is_prewarmed(), "production drawer owns the warmed host")
	fixture.configure(2)
	fixture.base.run.reveal_floor(2)
	fixture.start_transition()
	var fade: Object = fixture.flow.get("_transition_fade_state")
	var charge_start: float = fade.get_ember_charge_start_sec()
	# 피드백28 A8: ease-in 이라 출발 직후엔 아직 출발점 곁이다 → 두 번째 비행이 뜨기 직전(0.15s)에 본다.
	fixture.advance_until(charge_start + Tuning.EMBER_CHARGE_LEAD + 0.15)
	await render(canvas)
	var model: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
	expect(fixture.surface_receipt().late_calls == 1, "late top-bar pass drew before the E1 sync")
	expect(model.active and model.count == 3 and model.hud_available, "production charge model with actual HUD targets")
	expect(host.playing and host.flight_count() == 1 and host.badge.visible, "draw pass syncs the flight from the production model")
	expect(host.flames[0].position.distance_to(model.origin) > 20.0 and host.flames[0].position.distance_to(model.targets[0]) > 20.0, "flight 0 is between the badge origin and its slot")
	fixture.advance_until(charge_start + float(model.arrival_times[0]) + 0.05)
	await render(canvas)
	expect(model.arrived[0] == 1 and host.halo_count() == 1 and host.halos[0].position == model.targets[0], "arrival halo lands on the production slot centre")
	fixture.advance_until(charge_start + Tuning.floor_ember_charge_duration(3) + 0.01)
	await render(canvas)
	expect(not model.active and not host.playing and host.active_layer_count() == 0, "segment end closes the host through the draw pass")
	# B rev2 model consumed by the unchanged production drawer (no B source edit).
	model.active = true
	model.count = 0
	model.requested = 3
	model.clamped = true
	model.targets = PackedVector2Array()
	model.arrival_times = PackedFloat32Array()
	model.arrived = PackedByteArray()
	model.elapsed_sec = 0.15
	await render(canvas)
	expect(host.playing and host.flight_count() == 0 and host.badge.visible and host.launch_glow.visible and host.swirl_active, "rev1 full model reaches host through production drawer")
	fixture.flow.get("_floor_ember_charge").clear()
	await render(canvas)
	expect(not host.playing and host.active_layer_count() == 0, "rev1 full model clears through production drawer")
	# 스킵 경로도 드로어 패스를 통해 닫힌다.
	fixture.configure(2)
	fixture.start_transition()
	fixture.advance_until(charge_start + 0.3)
	await render(canvas)
	expect(host.playing and host.badge.visible, "second transition restarts the host")
	# B rev2 admits a fresh confirm only after 0.80s.
	fixture.advance_until(charge_start + 0.9)
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	fixture.flow.handle_input(event)
	await render(canvas)
	expect(model.skipped and host.flight_count() == 0 and host.halo_count() == 1, "skip through production input leaves one halo")
	# 제품 프레임 순서(드로어 draw → frame_controller 의 per-frame suspend): 스킵은 모델을 즉시 끄지만 마지막
	# 헤일로(HALO_POP)는 호스트가 마쳐야 한다. 국면이 아직 MAP_TRANSITION 이면 suspend 가 닫지 않는다(리뷰 P2).
	canvas.battle.suspend_runtime_perk_activation_fx(fixture.base.registry)
	expect(not model.active and host.playing and host.halo_count() == 1, "same-frame suspend after skip keeps the final halo (model inactive, stage still MAP_TRANSITION)")
	# 스킵 뒤 매 프레임 제품 순서(전환 갱신 → 드로어 sync → suspend): B 시계는 이미 세그먼트 끝이고 지도
	# 페이드아웃(0.28s)이 흐른다. 호스트는 자기 시계로 HALO_POP 를 채운 뒤 페이드아웃 안에서 스스로 닫힌다.
	var skip_frames := 0
	while host.playing and skip_frames < 40:
		fixture.advance_until(float(fade.get("_transition_elapsed_sec")) + 1.0 / 72.0)
		await render(canvas)
		canvas.battle.suspend_runtime_perk_activation_fx(fixture.base.registry)
		skip_frames += 1
		if skip_frames == 4:
			expect(host.playing and host.halo_count() == 1 and host.halos[2].visible, "final halo still visible 4 frames after the skip (B clock already past the segment end)")
	expect(not host.playing and host.active_layer_count() == 0, "skip halo ends and the host closes itself before the map fade-out ends (%d frames)" % skip_frames)
	expect(skip_frames >= int(HostScript.HALO_POP * 60.0) and str(fixture.flow.get_phase_name()) == "MAP_TRANSITION", "skip halo outlives HALO_POP frames and closes while still in MAP_TRANSITION")
	fixture.advance_until(fade.get_map_transition_duration_sec())
	await render(canvas)
	fixture.flow.update_selective(0.0)
	await render(canvas)
	expect(not host.playing and host.active_layer_count() == 0, "transition completion closes the host")
	# 프론트모스트 오버레이 suspend(battle_scene_frame_controller → drawer.suspend_runtime_perk_activation_fx)는
	# 탑 MAP_TRANSITION 자체가 오버레이라 지도 국면 매 프레임 온다. 살아 있는 충전은 지나가야 하고(실플레이
	# 미표시 사고 2026-09-14), 모델이 꺼진 뒤(스코프 이탈)에만 닫는다.
	fixture.configure(2)
	fixture.start_transition()
	fixture.advance_until(charge_start + 0.5)
	await render(canvas)
	expect(host.playing, "live before suspend")
	canvas.battle.suspend_runtime_perk_activation_fx(fixture.base.registry)
	expect(host.playing and host.visible and host.flight_count() >= 1, "per-frame frontmost-overlay suspend keeps the live charge (production MAP_TRANSITION)")
	# 무대 이탈: 전환 완료로 국면이 MAP_TRANSITION 을 떠난 뒤의 suspend 는 아직 재생 중인 호스트를 닫는다.
	fixture.advance_until(fade.get_map_transition_duration_sec())
	expect(str(fixture.flow.get_phase_name()) != "MAP_TRANSITION", "transition completion leaves MAP_TRANSITION before the stage-exit suspend")
	expect(host.playing, "host still playing when the stage-exit suspend arrives (no draw pass in between)")
	canvas.battle.suspend_runtime_perk_activation_fx(fixture.base.registry)
	expect(not host.playing and host.active_layer_count() == 0, "suspend after the stage exit tears the host down")
	fixture.close()
	canvas.free()
	await process_frame
	print("FB25_E1_PHASE production_draw_pass")


# 한 프레임만 기다린다: B 의 hud_available 창은 "마지막 띠 드로우 프레임 >= 현재-1" 이라 두 프레임을
# 넘기면 모델이 폴백 targets 로 돌아간다(프로덕션은 같은 드로우 안에서 읽으므로 무관).
func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
