extends SceneTree

# 산왕호령 연출(2026-10-06 재작업) 씰. 그림책(lingpet_wild_roar_fx_recipe) · 호스트(lingpet_wild_roar_fx_host) · 정면
# (lingpet_wild_roar_renderer) · 스킬/탑 원숭이 배선을 생산 경로로 확인한다.
## 1) 정면 전달값: 스킬 draw 가 발동 값(시드·번호·머리/발 자리·반경·위쪽·반사·공 자리·자취·섬광 상수·띠)을 한 번 넘긴다.
## 2) 연출 난수 격리: 발동·틱·스냅숏이 전역 난수를 한 칸도 쓰지 않는다(판정 난수는 테스트 값으로 고정), 같은 시드 = 같은 흩어짐.
## 3) 박자 계약: 섬광 0.12 초, 첫 파면·메아리 시각, 사각형 반지름, 잔해 수가 줄어 0 이 된다.
## 4) 굽기: 텍스처 5장, 붓 머리가 꼬리보다 짙고 모든 텍스처의 네 귀퉁이가 투명(사각 상자 자국 없음).
## 5) 호스트 생명주기: 동기화 → 세 겹 그리기·충격파 유니폼(프레임버퍼 픽셀)·전장 클립, 경화수월 반전, 물리 정지 숨김 → 재개,
##    끝 → 내림, 경계 tear_down → 그 회차 차단·새 회차 재활성.
## 6) 생산 부착: 프리웜 전 그리기는 호스트를 만들지 않고 폴백으로 그린다(GRT-063) → 프리웜 뒤 첫 그리기가 지연 부착 → 호스트 경로,
##    레지스트리 경계 정리, 캔버스와 함께 사라진 호스트는 물리 틱(service_host)이 다시 짓는다, 표면이 없으면 폴백.
## 7) 스킬 배선: 실제 스킬 draw 가 호스트를 켜고 cancel 이 내린다.
## 8) 탑 원숭이: 같은 정면을 쓰고 아래(플레이어 쪽)로 쳐 보내며 바닥 먼지·꼬리가 없다. 라운드 리셋이 내린다.
## 9) 소스 계약: 그림책에 선 그리기(draw_arc/draw_line/draw_circle)·draw_set_transform·난수·벽시계가 없다.
## 10) PSO: 셰이더가 step35 소유로 등재되고, 예열 노드가 세 겹·충격파를 그린 뒤 스스로 해제된다.

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const Recipe := preload("res://scripts/lingpet/lingpet_wild_roar_fx_recipe.gd")
const FxHost := preload("res://scripts/lingpet/lingpet_wild_roar_fx_host.gd")
const WildRoarRenderer := preload("res://scripts/lingpet/lingpet_wild_roar_renderer.gd")
const WildRoarSkill := preload("res://scripts/lingpet/lingpet_wild_roar_skill.gd")
const TowerMonkeyCombatState := preload("res://scripts/tower_ascent/tower_monkey_combat_state.gd")
const PLAYFIELD_DRAW_SURFACE_PATH := "res://scripts/core/battle_playfield_draw_surface.gd"
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const WIDE := 1334.0
const EXPECTED_LEG_COUNT := 10

var _failures: Array[String] = []
var _leg_count := 0


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var ball_active := true
	var skip_ball_motion_step := false
	var ball_pos := Vector2(300.0, 390.0)
	var ball_vel := Vector2(0.0, 26.0)
	var ball_size := 28.6
	var lingpet_wild_roar_ball_boost_active := false
	var lingpet_wild_roar_ball_restore_speed := 0.0


class SpyRenderer:
	extends RefCounted

	var prewarm_calls := 0
	var service_calls := 0
	var attach_calls := 0
	var hide_calls := 0
	var draw_calls := 0
	var payload: Array = []

	func prewarm() -> void:
		prewarm_calls += 1

	func service_host() -> void:
		service_calls += 1

	func ensure_host_attached(_canvas: CanvasItem) -> bool:
		attach_calls += 1
		return false

	func hide_effect() -> void:
		hide_calls += 1

	func draw_wild_roar(
		_canvas: CanvasItem,
		shake_offset: Vector2,
		field_size: Vector2,
		view: Object,
		flash_state_alpha: float,
		flash_draw_cap: float,
		letterbox_band: float = 0.0
	) -> void:
		draw_calls += 1
		payload = [shake_offset, field_size, view, flash_state_alpha, flash_draw_cap, letterbox_band]


# 전장 그리기 표면(배치·셰이크)을 실은 채 정면을 부르는 캔버스(전투 씬 드로어의 변환 패스를 흉내 낸다).
class DrawCanvas:
	extends Node2D

	var renderer: Object = null
	var view: Object = null
	var skill: Object = null
	var surface: Dictionary = {}
	var with_surface := true
	var passes := 0

	func _draw() -> void:
		if renderer == null and skill == null:
			return
		passes += 1
		# 전투 씬 드로어의 전장 변환 패스가 하는 일: 그리는 동안만 캔버스 메타에 표면을 올린다.
		if with_surface:
			set_meta(WildRoarRenderer.PLAYFIELD_DRAW_SURFACE_META, surface)
		if skill != null:
			skill.draw(self, Vector2.ZERO)
		elif view != null:
			renderer.draw_wild_roar(self, Vector2.ZERO, Vector2(WIDE, 750.0), view, 200.0 / 255.0, 120.0 / 255.0, 0.0)
		if with_surface:
			remove_meta(WildRoarRenderer.PLAYFIELD_DRAW_SURFACE_META)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 빛 겹은 공용 섬광 텍스처 캐시를 peek 만 한다(전투 부트가 굽는다). 여기서는 부트를 흉내 낸다.
	ImpactFlareTextureCache.prewarm()
	_verify_facade_cast_payload()
	_verify_presentation_rng_isolated()
	_verify_recipe_timeline()
	_verify_baked_textures()
	await _verify_host_lifecycle()
	await _verify_production_attach_and_fallback()
	await _verify_skill_draw_wiring()
	_verify_tower_monkey_path()
	_verify_source_contracts()
	await _verify_pso_coverage_and_warm_node()
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	if _failures.is_empty():
		print("lingpet_wild_roar_renderer_smoke: ok PASS=%d" % _leg_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _launched_skill(owner: FakeOwner, renderer: Object = null) -> Object:
	var skill: Object = WildRoarSkill.new()
	if renderer != null:
		skill.set("_renderer", renderer)
	skill.set_trigger_distances_for_tests([140.0])
	skill.set_jitter_degrees_for_tests([0.0])
	skill.set_fx_seed_for_tests(4242)
	skill.launch(Vector2(300.0, 500.0), owner, {"active_skill_level": 2})
	return skill


# 1) 정면 전달값.
func _verify_facade_cast_payload() -> void:
	_leg_count += 1
	var owner := FakeOwner.new()
	var spy := SpyRenderer.new()
	var skill := _launched_skill(owner, spy)
	skill.prewarm()
	_expect(spy.prewarm_calls == 1, "skill prewarm delegates to the renderer (host + textures)")
	_expect(owner.lingpet_wild_roar_ball_boost_active, "fixture: the roar reflected and boosted the ball")
	owner.ball_pos = Vector2(318.0, 340.0)
	skill.update(1.0 / 60.0, owner, null)
	owner.ball_pos = Vector2(336.0, 290.0)
	skill.update(1.0 / 60.0, owner, null)
	_expect(spy.service_calls == 2, "every physics tick services the host (rebuild requests are honoured off the draw path)")
	skill.set_letterbox_band(37.0)
	var canvas := Node2D.new()
	skill.draw(canvas, Vector2(4.0, -3.0))
	canvas.free()
	_expect(spy.attach_calls == 1 and spy.draw_calls == 1, "draw attaches the host and delegates the composition exactly once")
	if spy.payload.is_empty():
		return
	var view: Object = spy.payload[2]
	_expect(spy.payload[0] == Vector2(4.0, -3.0), "facade forwards the actor shake")
	_expect(spy.payload[1] == Vector2(760.0, 750.0), "facade forwards the playfield size")
	_expect(is_equal_approx(float(spy.payload[3]), 200.0 / 255.0) and is_equal_approx(float(spy.payload[4]), 120.0 / 255.0), "flash state alpha / draw cap stay 200/255 · 120/255")
	_expect(is_equal_approx(float(spy.payload[5]), 37.0), "the letterbox band reaches the renderer (full-bleed flash)")
	_expect(int(view.serial) == 1 and int(view.seed_value) != 0, "cast carries its serial and presentation seed")
	_expect(is_equal_approx(float(view.elapsed), 2.0 / 60.0) and is_equal_approx(float(view.duration), WildRoarSkill.VFX_SECONDS), "cast elapsed follows the physics clock (%.4f)" % float(view.elapsed))
	_expect(view.origin == Vector2(300.0, 500.0) and is_equal_approx(float(view.radius), WildRoarSkill.ROAR_RADIUS_BY_LEVEL[1]), "cast carries the gameplay origin and level radius")
	_expect(view.head_offset == WildRoarSkill.FX_HEAD_OFFSET and view.feet_offset == WildRoarSkill.FX_FEET_OFFSET and bool(view.ground), "guardian roar bursts from the head and kicks dust at the feet")
	_expect(view.forward == Vector2.UP, "guardian roar sends the ball (and the wave bias) upward")
	_expect(bool(view.reflected) and view.ball_pos == Vector2(300.0, 390.0) and Vector2(view.reflect_dir).y < 0.0, "cast carries the reflected hit point and launch direction")
	_expect(view.trail_points.size() == 3 and view.trail_points[2] == Vector2(336.0, 290.0), "the boosted ball leaves one trail point per physics tick (%d)" % view.trail_points.size())
	owner.lingpet_wild_roar_ball_boost_active = false
	skill.update(1.0 / 60.0, owner, null)
	var snap: Dictionary = skill.get_snapshot()
	_expect(not bool(snap.get("wild_roar_trail_capture_active", true)), "trail capture stops when the boost is consumed")
	for _tick in 20:
		skill.update(1.0 / 60.0, owner, null)
	_expect(int(skill.get_snapshot().get("wild_roar_trail_point_count", -1)) == 0, "trail points age out after %.2f s" % Recipe.TRAIL_POINT_LIFE)
	skill.cancel(owner, null)
	_expect(spy.hide_calls == 1, "cancel retires the presentation host")


# 2) 연출 난수 격리(GRT: 연출 난수가 게임 판정 난수를 소비하지 않는다).
func _verify_presentation_rng_isolated() -> void:
	_leg_count += 1
	seed(777)
	var expected := randi()
	seed(777)
	var owner := FakeOwner.new()
	var spy := SpyRenderer.new()
	var skill := _launched_skill(owner, spy)
	for _tick in 6:
		skill.update(1.0 / 60.0, owner, null)
	var probe := Node2D.new()
	skill.draw(probe, Vector2.ZERO)
	probe.free()
	skill.get_snapshot()
	_expect(randi() == expected, "launch + ticks + draw + snapshot consume no global RNG (presentation uses its own generator)")
	var twin := _launched_skill(FakeOwner.new(), SpyRenderer.new())
	_expect(int(twin.get_snapshot().get("wild_roar_fx_seed", -1)) == int(skill.get_snapshot().get("wild_roar_fx_seed", -2)), "the same presentation seed reproduces the same scatter")
	var other: Object = WildRoarSkill.new()
	other.set("_renderer", SpyRenderer.new())
	other.set_trigger_distances_for_tests([140.0])
	other.set_jitter_degrees_for_tests([0.0])
	other.set_fx_seed_for_tests(99)
	other.launch(Vector2(300.0, 500.0), FakeOwner.new(), {"active_skill_level": 2})
	_expect(int(other.get_snapshot().get("wild_roar_fx_seed", -1)) != int(skill.get_snapshot().get("wild_roar_fx_seed", -1)), "a different presentation seed scatters differently")
	_expect(Recipe.count_live_particles(1234, 0.2, true) == Recipe.count_live_particles(1234, 0.2, true), "particle lifetimes are a pure function of seed and time")


# 3) 박자 계약.
func _verify_recipe_timeline() -> void:
	_leg_count += 1
	_expect(is_equal_approx(Recipe.flash_amount(0.0), 1.0) and Recipe.flash_amount(0.13) <= 0.0001, "the screen flash pops and is gone by 0.13 s (no long yellow wash)")
	_expect(Recipe.flash_amount(0.06) > 0.0 and Recipe.flash_amount(0.06) < 1.0, "the flash decays smoothly")
	var r := 211.68
	_expect(Recipe.wave_radius(0.05, r) < Recipe.wave_radius(0.20, r) and Recipe.wave_radius(0.20, r) < Recipe.wave_radius(0.45, r), "the shockwave front expands")
	_expect(is_equal_approx(Recipe.wave_radius(Recipe.WAVE_SECONDS, r), r * Recipe.WAVE_REACH), "the front reaches %.2f x the gameplay radius" % Recipe.WAVE_REACH)
	_expect(Recipe.wave_strength(0.05) > Recipe.wave_strength(0.40) and Recipe.wave_strength(Recipe.WAVE_END) == 0.0, "the first wave fades out by %.2f s" % Recipe.WAVE_END)
	_expect(Recipe.echo_strength(Recipe.ECHO_START - 0.01) == 0.0 and Recipe.echo_strength(Recipe.ECHO_START + 0.10) > 0.0, "the echo wave starts on the arms-up beat (%.2f s)" % Recipe.ECHO_START)
	_expect(not Recipe.is_shockwave_active(Recipe.ECHO_END + 0.01), "the screen-read shockwave switches off after the echo")
	_expect(Recipe.shockwave_extent(r) > r * Recipe.WAVE_REACH + Recipe.WAVE_HALF_WIDTH_END * 2.0, "the screen-read rect covers the farthest front plus its band")
	var early := Recipe.count_live_particles(55, 0.05, true)
	var late := Recipe.count_live_particles(55, 1.0, true)
	_expect(early > late and late > 0 and Recipe.count_live_particles(55, 1.5, true) == 0, "debris thins out and is gone by 1.5 s (%d -> %d)" % [early, late])
	_expect(Recipe.count_live_particles(55, 0.05, true) > Recipe.count_live_particles(55, 0.05, false), "only a grounded caster kicks dust")


# 4) 굽기.
func _verify_baked_textures() -> void:
	_leg_count += 1
	Recipe.reset_for_test()
	Recipe.prewarm_textures()
	_expect(Recipe.is_prewarmed(), "recipe textures bake in one prewarm")
	print("lingpet_wild_roar_renderer_smoke: bake_usec=%d" % Recipe.get_last_bake_usec())
	for key in Recipe.TEXTURE_KEYS:
		var texture := Recipe.get_texture(key)
		_expect(texture != null, "texture %s baked" % key)
		if texture == null:
			continue
		var image := texture.get_image()
		var w := image.get_width() - 1
		var h := image.get_height() - 1
		var corners := image.get_pixel(0, 0).a + image.get_pixel(w, 0).a + image.get_pixel(0, h).a + image.get_pixel(w, h).a
		_expect(corners < 0.02, "texture %s has transparent corners (no square box)" % key)
	var brush := Recipe.get_texture("brush").get_image()
	var head := _mean_alpha(brush, Rect2i(int(brush.get_width() * 0.70), 0, int(brush.get_width() * 0.18), brush.get_height()))
	var tail := _mean_alpha(brush, Rect2i(int(brush.get_width() * 0.04), 0, int(brush.get_width() * 0.18), brush.get_height()))
	_expect(head > tail * 1.6 and head > 0.20, "the wind brush is loaded at the head and dry at the tail (%.3f vs %.3f)" % [head, tail])
	var leaf := Recipe.get_texture("leaf").get_image()
	_expect(leaf.get_pixel(leaf.get_width() / 2, leaf.get_height() / 2 - 2).a > 0.5, "the leaf has a solid body")
	_expect(Recipe.get_texture("dust").get_image().get_pixel(32, 32).a > 0.5, "the dust puff is filled at its center")


# 5) 호스트 생명주기.
func _verify_host_lifecycle() -> void:
	_leg_count += 1
	var host: Node2D = FxHost.new()
	host.prewarm_node_pipeline()
	var canvas := Node2D.new()
	root.add_child(canvas)
	host.attach_to_canvas(canvas, false)
	_expect(BattleFxRegistry.is_host_on_canvas(host, canvas), "host attaches through the shared FX registry (screen scope)")
	var view: Object = _make_view(1, 0.10)
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2(2.0, -1.0), WIDE, false)
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.active) and bool(status.visible), "sync activates the host")
	_expect(bool(status.playfield_clip_active), "overlay layers live inside a field-sized clip (GRT-045)")
	_expect(bool(status.add_layers), "glow and spark layers are additive, matter layer is mix")
	_expect(bool(status.wave_uses_screen_shader) and bool(status.back_buffer_rect), "the shockwave reads the screen through a rect back-buffer copy")
	_expect(Vector2(status.overlay_position).is_equal_approx(Vector2(30.0, 12.0) + Vector2(2.0, -1.0) * 0.8) and is_equal_approx(float(status.overlay_scale), 0.8),
		"overlay = game_offset + shake * render_scale, scale = render_scale (%s)" % str(status.overlay_position))
	await process_frame
	await process_frame
	view.last_update_msec = Time.get_ticks_msec()
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2(2.0, -1.0), WIDE, false)
	await process_frame
	status = host.get_debug_status()
	_expect(int(status.glow_drawn) > 2 and int(status.ink_drawn) > 6 and int(status.spark_drawn) > 4, "three playfield layers draw (%s/%s/%s)" % [status.glow_drawn, status.ink_drawn, status.spark_drawn])
	_expect(bool(status.wave_visible), "the shockwave is on at 0.10 s")
	# 셰이더 유니폼은 프레임버퍼 픽셀이다(GRT-046): 캔버스 단위 기대값을 같은 최종 변환으로 바꿔 비교한다(헤드리스 창은 작아 배율 ≠ 1).
	var to_px: Transform2D = host.get_viewport().get_final_transform() * host.get_canvas_transform()
	var px_scale: float = to_px.get_scale().x
	var ring0: Vector4 = status.wave_ring0
	var expected_radius := Recipe.wave_radius(0.10, 180.0) * 0.8 * px_scale
	_expect(absf(ring0.x - expected_radius) < expected_radius * 0.12 and ring0.z > 0.0 and ring0.w > 0.0, "ring0 = front radius / band / push / crest in framebuffer px (%s vs %.2f)" % [str(ring0), expected_radius])
	var head_screen := Vector2(30.0, 12.0) + (Vector2(400.0, 650.0) + Vector2(0.0, -18.0) + Vector2(2.0, -1.0)) * 0.8
	var head_px: Vector2 = to_px * head_screen
	_expect(Vector2(status.wave_center_px).distance_to(head_px) < 0.5 + px_scale, "the wave centers on the head in framebuffer px (%s vs %s)" % [str(status.wave_center_px), str(head_px)])
	var field_canvas := Rect2(Vector2(30.0, 12.0) + Vector2(2.0, -1.0) * 0.8, Vector2(WIDE, 750.0) * 0.8)
	var field_px: Vector4 = status.wave_field_rect_px
	var expected_field_a: Vector2 = to_px * field_canvas.position
	var expected_field_b: Vector2 = to_px * field_canvas.end
	_expect(Vector2(field_px.x, field_px.y).distance_to(expected_field_a) < 0.5 and Vector2(field_px.z, field_px.w).distance_to(expected_field_b) < 0.5, "the read clamp is the playfield in framebuffer px (%s)" % str(field_px))
	var wave_rect: Rect2 = status.wave_rect
	_expect(wave_rect.position.x >= field_canvas.position.x - 0.5 and wave_rect.position.y >= field_canvas.position.y - 0.5 and wave_rect.end.x <= field_canvas.end.x + 0.5 and wave_rect.end.y <= field_canvas.end.y + 0.5,
		"the screen-read rect stays inside the playfield in canvas units (%s in %s)" % [str(wave_rect), str(field_canvas)])
	# 경화수월 반전: 게임 좌표 점만 뒤집는다.
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, true)
	await process_frame
	var mirrored_view: Object = host.get_draw_view()
	_expect(is_equal_approx(float(mirrored_view.origin.x), WIDE - 400.0) and is_equal_approx(float(mirrored_view.ball_pos.x), WIDE - 430.0), "the alice mirror flips the roar origin and hit point")
	_expect(is_equal_approx(float(mirrored_view.reflect_dir.x), -0.3), "the alice mirror flips the launch direction")
	# 물리 정지(모달): 갱신이 끊기면 숨기고, 다시 흐르면 이어 그린다.
	view.last_update_msec = Time.get_ticks_msec() - 1000
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, false)
	await process_frame
	status = host.get_debug_status()
	_expect(bool(status.stalled) and not bool(status.visible), "a stalled physics clock hides the presentation")
	# 긴 프레임: 생산 순서는 프레임마다 _process(직전 값으로 정지 판정) → 그리기(새 값 동기화)다. 같은 프레임에 새 값이
	# 들어오면 그 자리에서 다시 켠다(2026-10-06 실창 QA: 캡처 프레임마다 숨어 있던 결함). await 직후는 이 프레임의
	# _process 전이라 순서를 직접 만든다.
	host.call("_process", 0.0)
	_expect(not bool(host.get_debug_status().visible), "fixture: this frame's process step judged the stale clock first")
	view.last_update_msec = Time.get_ticks_msec()
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, false)
	status = host.get_debug_status()
	_expect(not bool(status.stalled) and bool(status.visible), "a fresh draw sync re-shows the presentation in the same frame")
	view.last_update_msec = Time.get_ticks_msec()
	view.elapsed = 0.40
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, false)
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.stalled) and bool(status.visible), "the presentation resumes with the physics clock")
	_expect(bool(status.wave_visible) and Vector4(status.wave_ring1).z > 0.0, "the echo wave pushes on the arms-up beat")
	view.elapsed = 1.0
	view.last_update_msec = Time.get_ticks_msec()
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, false)
	await process_frame
	_expect(not bool(host.get_debug_status().wave_visible) and bool(host.get_debug_status().visible), "the screen read stops after the echo while debris still falls")
	view.elapsed = 1.9
	view.last_update_msec = Time.get_ticks_msec()
	host.sync_cast(view, Vector2(30.0, 12.0), 0.8, Vector2.ZERO, WIDE, false)
	await process_frame
	status = host.get_debug_status()
	_expect(not bool(status.active) and not bool(status.visible), "host retires when the presentation ends")
	# 경계 tear_down: 그 회차는 다시 붙지 않고, 새 회차는 붙는다.
	var next: Object = _make_view(2, 0.05)
	host.sync_cast(next, Vector2.ZERO, 1.0, Vector2.ZERO, WIDE, false)
	_expect(bool(host.get_debug_status().active), "a new cast re-activates the host")
	host.tear_down(false)
	host.sync_cast(next, Vector2.ZERO, 1.0, Vector2.ZERO, WIDE, false)
	_expect(not bool(host.get_debug_status().active), "the torn-down serial cannot resurrect after a serve boundary")
	host.sync_cast(_make_view(3, 0.05), Vector2.ZERO, 1.0, Vector2.ZERO, WIDE, false)
	_expect(bool(host.get_debug_status().active), "the next cast is not suppressed")
	canvas.queue_free()
	await process_frame


# 6) 생산 부착 경로.
func _verify_production_attach_and_fallback() -> void:
	_leg_count += 1
	var surface := {"game_offset": Vector2(40.0, 20.0), "render_scale": 0.9, "shake_offset": Vector2(3.0, 0.0), "width": WIDE}
	# a) 프리웜 전: 그리기는 호스트를 만들지 않고 즉시 그리기 폴백으로 그린다(GRT-063).
	var bare: Object = WildRoarRenderer.new()
	var bare_canvas := DrawCanvas.new()
	bare_canvas.renderer = bare
	bare_canvas.view = _make_view(1, 0.10)
	bare_canvas.surface = surface
	root.add_child(bare_canvas)
	for _frame in 2:
		bare_canvas.view.last_update_msec = Time.get_ticks_msec()
		bare_canvas.queue_redraw()
		await process_frame
	_expect(bare.get_host() == null and BattleFxRegistry.find_host(bare_canvas, FxHost.HOST_NAME) == null, "the draw path never allocates the host without prewarm (GRT-063)")
	_expect(str(bare.last_path) == "fallback" and int(bare.last_fallback_draw_count) > 10, "without a host the same recipe draws immediately (%s, %d)" % [bare.last_path, bare.last_fallback_draw_count])
	bare_canvas.queue_free()
	# b) 프리웜 뒤: 첫 그리기가 지연 부착하고, 다음 프레임부터 호스트 경로로 넘긴다.
	var renderer: Object = WildRoarRenderer.new()
	renderer.prewarm()
	var host: Node = renderer.get_host()
	_expect(host != null and not host.is_inside_tree(), "prewarm builds the host before any canvas")
	var canvas := DrawCanvas.new()
	canvas.renderer = renderer
	canvas.view = _make_view(1, 0.10)
	canvas.surface = surface
	root.add_child(canvas)
	for _frame in 4:
		canvas.view.last_update_msec = Time.get_ticks_msec()
		canvas.queue_redraw()
		await process_frame
	_expect(host != null and BattleFxRegistry.is_host_on_canvas(host, canvas) and BattleFxRegistry.has_registered_target(host, canvas), "the prewarmed host attaches to the battle canvas scope and is registered for boundary cleanup (GRT-062)")
	_expect(str(renderer.last_path) == "host", "once attached the facade hands the cast to the host (%s)" % renderer.last_path)
	if host != null:
		var status: Dictionary = host.get_debug_status()
		_expect(bool(status.active) and bool(status.visible), "draw-path sync activates the attached host")
		_expect(Vector2(status.overlay_position).is_equal_approx(Vector2(40.0, 20.0) + Vector2(3.0, 0.0) * 0.9) and is_equal_approx(float(status.overlay_scale), 0.9),
			"overlay follows the playfield draw surface (%s x%.2f)" % [str(status.overlay_position), float(status.overlay_scale)])
		BattleFxRegistry.tear_down_from_canvas(canvas, false)
		canvas.queue_redraw()
		await process_frame
		await process_frame
		_expect(not bool(host.get_debug_status().active), "registry boundary cleanup retires the presentation and it stays down")
	# c) 표면이 없으면(전장 변환 밖) 붙어 있어도 폴백.
	canvas.view = _make_view(2, 0.10)
	canvas.with_surface = false
	canvas.queue_redraw()
	await process_frame
	_expect(str(renderer.last_path) == "fallback", "a draw outside the playfield surface falls back to immediate drawing")
	# d) 캔버스와 함께 사라진 호스트: 그리기는 만들지 않고 요청만, 물리 틱이 다시 짓는다.
	canvas.queue_free()
	await process_frame
	await process_frame
	_expect(renderer.get_host() == null, "the host leaves with its battle canvas")
	var next_canvas := DrawCanvas.new()
	next_canvas.renderer = renderer
	next_canvas.view = _make_view(3, 0.10)
	next_canvas.surface = surface
	root.add_child(next_canvas)
	next_canvas.queue_redraw()
	await process_frame
	_expect(renderer.get_host() == null and str(renderer.last_path) == "fallback", "the draw path only requests a rebuild")
	renderer.service_host()
	var rebuilt: Node = renderer.get_host()
	_expect(rebuilt != null and rebuilt != host, "the next physics tick rebuilds the host")
	for _frame in 4:
		next_canvas.view.last_update_msec = Time.get_ticks_msec()
		next_canvas.queue_redraw()
		await process_frame
	_expect(rebuilt != null and BattleFxRegistry.is_host_on_canvas(rebuilt, next_canvas) and bool(rebuilt.get_debug_status().active), "the rebuilt host presents on the next canvas")
	next_canvas.queue_free()
	await process_frame


# 7) 스킬 배선.
func _verify_skill_draw_wiring() -> void:
	_leg_count += 1
	var owner := FakeOwner.new()
	var skill := _launched_skill(owner)
	skill.prewarm()
	var host: Node = skill.get_renderer().get_host()
	var canvas := DrawCanvas.new()
	canvas.skill = skill
	canvas.surface = {"game_offset": Vector2.ZERO, "render_scale": 1.0, "shake_offset": Vector2.ZERO, "width": 760.0}
	root.add_child(canvas)
	for _frame in 4:
		skill.update(1.0 / 60.0, owner, null)
		canvas.queue_redraw()
		await process_frame
	_expect(host != null and bool(host.get_debug_status().active) and bool(host.get_debug_status().visible), "the real skill draw activates the prewarmed host")
	skill.cancel(owner, null)
	_expect(host != null and not bool(host.get_debug_status().active), "skill cancel retires the host")
	_expect(not owner.lingpet_wild_roar_ball_boost_active, "cancel still clears the owner boost")
	canvas.queue_free()
	await process_frame


# 8) 탑 원숭이.
func _verify_tower_monkey_path() -> void:
	_leg_count += 1
	var state: Object = TowerMonkeyCombatState.new()
	_expect(state.get("_roar_renderer") is WildRoarRenderer, "the tower monkey uses the shared roar renderer")
	state.roar_origin = Vector2(380.0, 70.0)
	state.roar_ball_position = Vector2(400.0, 190.0)
	state.roar_reflect_direction = Vector2(0.2, 0.98)
	state.roar_vfx_remaining_frames = TowerMonkeyCombatState.ROAR_VFX_FRAMES - 12.0
	state.call("_sync_roar_view")
	var view: Object = state.get("_roar_view")
	_expect(view.forward == Vector2.DOWN and not bool(view.ground) and bool(view.reflected), "the boss-side roar sends the wave toward the player, kicks no floor dust and marks the hit")
	_expect(is_equal_approx(float(view.elapsed), 12.0 / 60.0) and is_equal_approx(float(view.radius), TowerMonkeyCombatState.ROAR_RADIUS), "the boss-side roar carries its frame clock and radius")
	_expect(view.trail_points.is_empty(), "the boss-side roar leaves no boosted-ball trail")
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_monkey_combat_state.gd")
	_expect(_method_source(source, "reset_round").contains("_roar_renderer.hide_effect()"), "tower round reset retires the roar host")
	_expect(_method_source(source, "update").contains("_roar_renderer.service_host()"), "tower physics tick services the roar host")


# 9) 소스 계약.
func _verify_source_contracts() -> void:
	_leg_count += 1
	var recipe_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_wild_roar_fx_recipe.gd")
	for forbidden in ["draw_arc(", "draw_line(", "draw_circle(", "draw_polyline(", "draw_set_transform(", "randf", "randi"]:
		_expect(not recipe_source.contains(forbidden), "the recipe never uses %s (no stroke rings, no caller-transform reset, no RNG)" % forbidden)
	for method_name in ["draw_glow_layer", "draw_ink_layer", "draw_spark_layer"]:
		_expect(not _method_source(recipe_source, method_name).contains("Time."), "%s retains no wall clock" % method_name)
	var skill_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_wild_roar_skill.gd")
	_expect(not _method_source(skill_source, "draw").contains("canvas.draw_"), "the skill retains no CanvasItem recipe")
	for retired in ["_spawn_roar_sparks", "_spawn_impact_particles", "_update_particles", "var _particles", "_particles.clear()"]:
		_expect(not skill_source.contains(retired), "the skill retired its global-RNG particle path (%s)" % retired)
	_expect(skill_source.contains("_fx_rng.randi()"), "the presentation seed comes from the skill's own generator")
	var renderer_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_wild_roar_renderer.gd")
	_expect(not _method_source(renderer_source, "draw_wild_roar").contains("FxHost.new()") and not _method_source(renderer_source, "ensure_host_attached").contains("FxHost.new()"), "the draw path never builds the host (GRT-063)")
	# 표면 키는 전장 그리기 표면 스크립트와 같아야 한다(그 스크립트가 있는 빌드에서 대조한다).
	if FileAccess.file_exists(PLAYFIELD_DRAW_SURFACE_PATH):
		var surface_source := FileAccess.get_file_as_string(PLAYFIELD_DRAW_SURFACE_PATH)
		_expect(surface_source.contains("META_KEY := %s" % var_to_str(WildRoarRenderer.PLAYFIELD_DRAW_SURFACE_META)),
			"the renderer reads the same playfield draw-surface meta key the scene drawer publishes")
	var host_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_wild_roar_fx_host.gd")
	_expect(host_source.begins_with("extends \"res://scripts/core/battle_field_fx_host.gd\"") and host_source.contains("super.tear_down("), "the host extends the shared battle FX host and retires through it")


# 10) PSO.
func _verify_pso_coverage_and_warm_node() -> void:
	_leg_count += 1
	_expect(str(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(FxHost.SHOCKWAVE_SHADER_PATH, "")) == "battle_pso.step35", "the shockwave shader names its PSO owner (step35)")
	var prewarmer_source := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	_expect(prewarmer_source.contains("_prewarm_lingpet_wild_roar_shader_state()"), "step35 warms the roar host")
	var canvas := Node2D.new()
	root.add_child(canvas)
	var warm: Node2D = FxHost.new()
	warm.begin_pso_warm()
	warm.attach_to_canvas(canvas, false)
	var drawn := {"glow": 0, "ink": 0, "spark": 0, "wave": false}
	for _frame in FxHost.PSO_WARM_FRAMES + 3:
		if is_instance_valid(warm) and not warm.is_queued_for_deletion():
			var status: Dictionary = warm.get_debug_status()
			drawn.glow = maxi(int(drawn.glow), int(status.glow_drawn))
			drawn.ink = maxi(int(drawn.ink), int(status.ink_drawn))
			drawn.spark = maxi(int(drawn.spark), int(status.spark_drawn))
			drawn.wave = bool(drawn.wave) or bool(status.wave_visible)
		await process_frame
	_expect(int(drawn.glow) > 0 and int(drawn.ink) > 0 and int(drawn.spark) > 0 and bool(drawn.wave), "the warm node draws all layers and the screen read (%s)" % str(drawn))
	_expect(not is_instance_valid(warm), "the warm node frees itself")
	canvas.queue_free()
	await process_frame


func _make_view(serial: int, elapsed: float) -> Object:
	var view: Object = Recipe.CastView.new()
	view.serial = serial
	view.seed_value = 3131 + serial
	view.elapsed = elapsed
	view.duration = 1.8
	view.origin = Vector2(400.0, 650.0)
	view.radius = 180.0
	view.reflected = true
	view.ball_pos = Vector2(430.0, 540.0)
	view.reflect_dir = Vector2(0.3, -0.95)
	view.trail_points = PackedVector2Array([Vector2(430.0, 540.0), Vector2(440.0, 500.0), Vector2(450.0, 460.0)])
	view.trail_times = PackedFloat32Array([maxf(0.0, elapsed - 0.04), maxf(0.0, elapsed - 0.02), elapsed])
	view.last_update_msec = Time.get_ticks_msec()
	view.quality = 1.0
	return view


func _mean_alpha(image: Image, box: Rect2i) -> float:
	var total := 0.0
	var count := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			total += image.get_pixel(x, y).a
			count += 1
	return total / float(maxi(1, count))


func _method_source(source: String, method_name: String) -> String:
	var marker := "func %s(" % method_name
	if source.find(marker) < 0:
		return ""
	return SourceContractFunctionBody.extract(source, "func %s" % method_name)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
