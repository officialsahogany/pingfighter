extends SceneTree

# RS-FX-1/RS-FX-2 검기파 FX 씰: 표시 전용 컨텍스트 키, 접촉 불티, 보스 파열, 프리웜 고정, 슬롯 회수,
# 롤백 칼날 쿼드(즉시 드로우)/파열 밝기/클립 픽셀(실창 레그), RNG 차분, 잔광 draw_line 0.
# RS-FX-2(사용자 결정 2026-09-14): 칼날 본체는 RS-3 의 월담야습 트레일 비트맵 틴트 쿼드로 되돌아갔다.
# 헤드리스 러너는 픽셀 레그(6·7)를 건너뛴다. run_ricochet_slash_fx_vulkan_qa.ps1 이 그 정본이다.

const Support := preload("res://tests/wall_leap_test_support.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BallPhysics := preload("res://scripts/ball/ball_physics.gd")
const WallBounce := preload("res://scripts/ball/wall_bounce_controller.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Runtime := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")
const Host := preload("res://scripts/characters/viper_ricochet_slash_fx_host.gd")
const Pieces := preload("res://scripts/characters/viper_ricochet_blade_texture_cache.gd")
const WallLeap := preload("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
const Registry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")


class IntensityProbe:
	extends RefCounted
	var hits: Array[String] = []
	func register_hit(who: String) -> void:
		hits.append(who)
	func get_last_hit_by() -> String:
		return hits.back() if not hits.is_empty() else ""

const RUNTIME_SOURCE := "res://scripts/characters/viper_skill_ricochet_slash_runtime.gd"
const HOST_SOURCE := "res://scripts/characters/viper_ricochet_slash_fx_host.gd"
const CAPTURE_DIR := "res://.godot/codex_logs/ricochet_slash_fx"
const VIEW_SIZE := Vector2i(760, 750)
const BACKGROUND := Color(0.035, 0.06, 0.10)
const LAUNCH_VELOCITY := Vector2(21.36115, -17.92413)

var support := Support.new()
var failures: Array[String] = []
var checks := 0
var canvas: Node2D = null


class FxCanvas:
	extends Node2D
	var runtime: Object = null
	var layout: Dictionary = {}
	var draw_legacy := false
	var legacy_texture: Texture2D = null
	var draw_background := true

	func _draw() -> void:
		if draw_background:
			draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
		if runtime == null:
			return
		if draw_legacy:
			# 임시 표현(RS-5 이전): 월담야습 트레일 비트맵을 붉게 틴트한 쿼드. 면적 비교 기준.
			for projectile in runtime.projectiles:
				var center: Vector2 = projectile["pos"]
				var along: Vector2 = (projectile["vel"] as Vector2).normalized()
				var across := along.orthogonal()
				var points := PackedVector2Array([center - along * 122.0 - across * 32.0, center + along * 26.0 - across * 32.0,
					center + along * 26.0 + across * 32.0, center - along * 122.0 + across * 32.0])
				var source: Rect2 = WallLeap.BLADE_TRAIL_SOURCE_RECT
				var uv0 := source.position / legacy_texture.get_size()
				var uv1 := source.end / legacy_texture.get_size()
				draw_primitive(points, PackedColorArray([Runtime.BLADE_TINT]), PackedVector2Array([uv0, Vector2(uv1.x, uv0.y), uv1, Vector2(uv0.x, uv1.y)]), legacy_texture)
			return
		runtime.draw_effects(self, Vector2.ZERO, layout)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	canvas = Node2D.new()
	canvas.name = "RicochetFxSealCanvas"
	root.add_child(canvas)
	await _test_schema()
	await _test_embers()
	await _test_boss_burst()
	await _test_prewarm_fixed()
	await _test_slot_reclaim()
	_test_rng_and_sources()
	if DisplayServer.get_name().to_lower().find("headless") < 0:
		await _test_rollback_quad_pixels()
		await _test_burst_pixels()
		await _test_playfield_clip()
	else:
		print("RSFX pixel legs skipped (headless); run tools/run_ricochet_slash_fx_vulkan_qa.ps1")
	for failure in failures:
		push_error(failure)
	print("RSFX checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("viper_ricochet_slash_fx_smoke: ok")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


# ---------------------------------------------------------------------------
# 픽스처 (viper_ricochet_slash_smoke 와 같은 생산 경로)
# ---------------------------------------------------------------------------

func fixture(gauge: float = 500.0) -> Dictionary:
	var f := support.make_fixture(gauge)
	f.skill_config.equipped_skills = ["ricochet_slash", "blade_rush", "shadow_step", "dual_glitch", "wall_leap_raid"]
	f.deps["ball_intensity"] = IntensityProbe.new()
	f.deps.status_effect_state = Status.new()
	return f


func projectile(f: Dictionary, pos: Vector2, velocity: Vector2) -> Dictionary:
	var p := {"pos": pos, "vel": velocity, "life_frames": 96.0, "ball_hit_cooldown": 0.0, "gauge_awarded": false, "boss_hit": false, "trail": []}
	f.runtime.ricochet_slash_state.projectiles.append(p)
	return p


func fly(f: Dictionary, step: float = 1.0, overrides: Dictionary = {}) -> Dictionary:
	var scene := {"ball_active": true, "ball_pos": Vector2(100.0, 300.0), "ball_vel": Vector2(0.0, 7.0), "special_gauge": f.special_gauge}
	scene.merge(overrides, true)
	Motion.new().apply_viper_chaos_spear(scene, step, f.context, f.deps)
	f.special_gauge = scene.special_gauge
	return scene


func prepare_push_physics(f: Dictionary) -> void:
	f.deps.motion_stepper = Stepper.new()
	f.deps.ball_physics = BallPhysics.new()
	f.deps.wall_bounce_controller = WallBounce.new()
	f.deps.audio = null
	f["ball_update"] = BallUpdate.new()


# RS-6 캡슐 기하: 앞끝 = pos + dir×26, 접촉 원 = 반지름 22 + 공 14.3 = 36.3. 정면은 앞끝에서 dir×36.3,
# 빗맞음은 앞끝 중심 원 위에서 접선 오프셋(법선이 앞끝 반구 위에서 기운다). 옆면 배치는 같은 프레임
# 이탈(RS-6 알려진 한계)이라 빗맞음 픽스처로 쓰지 않는다.
func push_scene(f: Dictionary, p: Dictionary, tangent_offset: float = 0.0) -> Dictionary:
	var direction: Vector2 = p.vel.normalized()
	var along := Runtime.CAPSULE_FRONT + sqrt(36.3 * 36.3 - tangent_offset * tangent_offset)
	return {"ball_active": true, "ball_pos": p.pos + direction * along + direction.orthogonal() * tangent_offset,
		"ball_vel": direction * 8.0 + direction.orthogonal() * signf(tangent_offset) * 8.0,
		"special_gauge": f.special_gauge, "max_ball_speed": 26.0}


func ball_frame(f: Dictionary, scene: Dictionary) -> void:
	if not f.has("ball_update"):
		prepare_push_physics(f)
	var context: Dictionary = f.context.duplicate()
	context.merge(scene, true)
	var update: Dictionary = f.ball_update.update(1.0 / 60.0, context, f.deps)
	scene.merge(update.get("snapshot", {}), true)
	f.special_gauge = scene.special_gauge


func sync(f: Dictionary) -> Node:
	return f.runtime.ricochet_slash_state.sync_fx_host(canvas, Vector2.ZERO, {"game_offset": Vector2.ZERO, "render_scale": 1.0})


# 실창 레그: 볼 패스 1틱 + 그 캔버스의 호스트 동기화(생산 경로의 프레임당 draw 와 같은 순서).
func tick(f: Dictionary, fx_canvas: Node2D) -> void:
	fly(f)
	f.runtime.ricochet_slash_state.sync_fx_host(fx_canvas, Vector2.ZERO, fx_canvas.layout)


func host_of(f: Dictionary) -> Node:
	f.runtime.ricochet_slash_state.prewarm_runtime_nodes(canvas)
	return f.runtime.ricochet_slash_state.get_fx_host()


func entry(f: Dictionary, index: int = 0) -> Dictionary:
	var entries: Array = f.runtime.get_actor_draw_context().get("ricochet_slash_projectiles", [])
	return entries[index] if index < entries.size() else {}


# process_frame 은 그 프레임의 Tween/파티클 처리보다 먼저 발신된다. 시간이 찬 뒤 한 프레임 더
# 기다려야 마지막 델타가 Tween 에도 반영된다.
func wait_seconds(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		await process_frame
		elapsed += root.get_process_delta_time()
	await process_frame


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)


func near(actual: float, expected: float, message: String, tolerance: float = 0.01) -> void:
	expect(absf(actual - expected) <= tolerance, "%s actual=%.4f expected=%.4f" % [message, actual, expected])


# ---------------------------------------------------------------------------
# 1. 스키마
# ---------------------------------------------------------------------------

# RS-11 해제 관측: 카오스(블랙홀) 인수는 칼날을 살려 둔 채 부착만 끝내므로(released_frame 1회) 표시 해제를 관측하기 좋다.
# 보스 접촉 해제는 칼날 캡슐이 곧바로 보스에 닿아 칼날까지 사라져 다음 프레임 엔트리가 없다.
func place_release_boss(f: Dictionary, _p: Dictionary, _scene: Dictionary) -> void:
	f.runtime.chaos_state = "blackhole"
	f.runtime.chaos_target = Vector2(380.0, 300.0)


func capsule_closest(p: Dictionary, same_time_pos: Vector2, ball_pos: Vector2) -> Vector2:
	var direction: Vector2 = p.vel.normalized()
	return Geometry2D.get_closest_point_to_segment(ball_pos, same_time_pos - direction * Runtime.CAPSULE_BACK, same_time_pos + direction * Runtime.CAPSULE_FRONT)


func _test_schema() -> void:
	var f := fixture(320.0)
	var p := projectile(f, Vector2(300, 600), LAUNCH_VELOCITY)
	var scene := push_scene(f, p)
	var ball_before: Vector2 = scene.ball_pos
	ball_frame(f, scene)
	var e := entry(f)
	expect(e.has("contact") and e.has("released_frame"), "leg1 entry exposes contact and released_frame")
	var contact: Dictionary = e.get("contact", {})
	for key in ["active", "point", "normal", "slip"]:
		expect(contact.has(key), "leg1 contact has " + key)
	expect(bool(contact.get("active", false)), "leg1 frontal push contact active")
	expect(float(contact.get("slip", 1.0)) <= 0.02, "leg1 frontal slip <= 0.02 (%.4f)" % float(contact.get("slip", 1.0)))
	expect((contact.get("normal", Vector2.ZERO) as Vector2).is_normalized(), "leg1 contact normal is unit")
	# 같은 시점 검기 위치 = 스텝 전(p.pos - p.vel). 정면이면 최근접점은 캡슐 앞끝이다.
	var same_time: Vector2 = p.pos - p.vel
	var front: Vector2 = same_time + p.vel.normalized() * Runtime.CAPSULE_FRONT
	var closest := capsule_closest(p, same_time, ball_before)
	near(closest.distance_to(front), 0.0, "leg1 frontal closest point is the capsule front tip", 0.01)
	near((contact.get("point", Vector2.ZERO) as Vector2).distance_to(closest), Runtime.PROJECTILE_RADIUS, "leg1 contact point 22px from the capsule-axis closest point", 0.05)
	near((contact.get("point", Vector2.ZERO) as Vector2).distance_to(front + p.vel.normalized() * Runtime.PROJECTILE_RADIUS), 0.0, "leg1 frontal contact point == front + dir x 22", 0.05)
	expect(not bool(e.get("released_frame", true)), "leg1 frontal push not released")
	var snapshot_entry: Dictionary = f.runtime.get_snapshot().get("ricochet_slash_projectiles", [{}])[0]
	expect(not snapshot_entry.has("contact") and not snapshot_entry.has("released_frame"), "leg1 gameplay snapshot schema unchanged")
	# RS-11: 옆면 접촉도 붙는다(slip 0, 접촉점 = 칼날 끝). 해제는 보스 rect 접촉(칼날은 살아 있음)으로 관측한다.
	var g := fixture(320.0)
	var gp := projectile(g, Vector2(300, 600), LAUNCH_VELOCITY)
	var gscene := push_scene(g, gp, 18.0)
	ball_frame(g, gscene)
	var glancing: Dictionary = entry(g).get("contact", {})
	expect(bool(glancing.get("active", false)), "leg1 side contact attaches")
	expect(float(glancing.get("slip", 1.0)) <= 0.02, "leg1 attached slip 0 (%.4f)" % float(glancing.get("slip", 1.0)))
	near((glancing.get("point", Vector2.ZERO) as Vector2).distance_to(gp.pos - gp.vel + gp.vel.normalized() * (Runtime.CAPSULE_FRONT + Runtime.PROJECTILE_RADIUS)), 0.0, "leg1 attached contact point == front + dir x 26", 0.05)
	ball_frame(g, gscene)
	expect(bool(entry(g).get("contact", {}).get("active", false)) and not bool(entry(g).get("released_frame", true)), "leg1 still attached on frame 1")
	place_release_boss(g, gp, gscene)
	ball_frame(g, gscene)
	for _frame in range(4):
		if bool(entry(g).get("released_frame", false)):
			break
		ball_frame(g, gscene)
	expect(bool(entry(g).get("released_frame", false)), "leg1 takeover release frame sets released_frame")
	expect(not bool(entry(g).get("contact", {}).get("active", true)), "leg1 released contact inactive")
	ball_frame(g, gscene)
	expect(not bool(entry(g).get("released_frame", true)), "leg1 released_frame false on the following frame")
	var b := fixture()
	var before: Dictionary = b.runtime.get_actor_draw_context().get("ricochet_slash_boss_hit", {})
	for key in ["active", "pos", "dir", "serial"]:
		expect(before.has(key), "leg1 boss_hit has " + key)
	var serial_before := int(before.get("serial", -1))
	projectile(b, Vector2(350, 40), LAUNCH_VELOCITY)
	fly(b)
	var hit: Dictionary = b.runtime.get_actor_draw_context().get("ricochet_slash_boss_hit", {})
	expect(bool(hit.get("active", false)), "leg1 boss hit frame active")
	expect(int(hit.get("serial", 0)) == serial_before + 1, "leg1 boss hit serial +1")
	expect((hit.get("dir", Vector2.ZERO) as Vector2).is_normalized() and (hit.get("dir", Vector2.ZERO) as Vector2).x > 0.0, "leg1 boss hit dir is blade direction")
	fly(b)
	var after: Dictionary = b.runtime.get_actor_draw_context().get("ricochet_slash_boss_hit", {})
	expect(not bool(after.get("active", true)) and int(after.get("serial", 0)) == serial_before + 1, "leg1 boss hit inactive next frame, serial retained")
	print("RSFX leg1 frontal_slip=%.5f glancing_slip=%.4f boss_serial=%d" % [float(contact.get("slip", 1.0)), float(glancing.get("slip", 0.0)), int(hit.get("serial", 0))])


# ---------------------------------------------------------------------------
# 2. 접촉 불티
# ---------------------------------------------------------------------------

func _test_embers() -> void:
	var f := fixture(320.0)
	var host := host_of(f)
	expect(host != null and host.is_inside_tree(), "leg2 prewarm attaches the host to the canvas")
	var p := projectile(f, Vector2(300, 600), LAUNCH_VELOCITY)
	var scene := push_scene(f, p)
	ball_frame(f, scene)
	sync(f)
	var slot: Dictionary = host.get_slot_status(0)
	expect(bool(slot.get("embers_emitting", false)), "leg2 frontal contact emits embers")
	near(float(slot.get("embers_amount_ratio", 0.0)), 0.35, "leg2 frontal amount_ratio 0.35", 0.02)
	expect(int(slot.get("embers_amount", 0)) == Host.EMBER_AMOUNT, "leg2 ember amount 14")
	expect(bool(slot.get("ember_material_is_copy", false)), "leg2 slot material is a duplicate of the base")
	expect(bool(slot.get("fixed_seed", false)), "leg2 slot emitters use fixed seeds")
	var g := fixture(320.0)
	var ghost := host_of(g)
	var gp := projectile(g, Vector2(300, 600), LAUNCH_VELOCITY)
	var gscene := push_scene(g, gp, 18.0)
	ball_frame(g, gscene)
	sync(g)
	var gslot: Dictionary = ghost.get_slot_status(0)
	expect(bool(gslot.get("embers_emitting", false)), "leg2 side contact emits embers")
	near(float(gslot.get("embers_amount_ratio", 0.0)), 0.35, "leg2 attached side contact amount_ratio 0.35 (RS-11: slip 0)", 0.02)
	var restarts_before := int(gslot.get("release_restart_count", -1))
	ball_frame(g, gscene)
	sync(g)
	expect(not bool(entry(g).get("released_frame", true)) and bool(ghost.get_slot_status(0).get("embers_emitting", false)), "leg2 frame 1 still emitting, no release yet")
	place_release_boss(g, gp, gscene)
	ball_frame(g, gscene)
	for _frame in range(4):
		if bool(entry(g).get("released_frame", false)):
			break
		sync(g)
		ball_frame(g, gscene)
	expect(bool(entry(g).get("released_frame", false)), "leg2 fixture reached the actual release frame")
	sync(g)
	sync(g)
	gslot = ghost.get_slot_status(0)
	expect(int(gslot.get("release_restart_count", 0)) == restarts_before + 1, "leg2 release restart exactly once with two syncs in one frame (%d)" % int(gslot.get("release_restart_count", 0)))
	expect(int(gslot.get("release_amount", 0)) == Host.RELEASE_BURST_AMOUNT, "leg2 release burst amount 20")
	expect(float(gslot.get("ribbon_pulse", 0.0)) > 0.0, "leg2 release starts the ribbon pulse")
	ball_frame(g, gscene)
	sync(g)
	gslot = ghost.get_slot_status(0)
	expect(not bool(gslot.get("embers_emitting", true)), "leg2 embers stop on the frame after release")
	expect(int(gslot.get("release_restart_count", 0)) == restarts_before + 1, "leg2 no second release restart")
	await wait_seconds(0.16)
	gslot = ghost.get_slot_status(0)
	expect(is_zero_approx(float(gslot.get("ribbon_pulse", 1.0))), "leg2 ribbon pulse decays to 0 after 0.12s")
	print("RSFX leg2 frontal_ratio=%.3f glancing_ratio=%.3f release_restarts=%d" % [float(slot.get("embers_amount_ratio", 0.0)), float(gslot.get("embers_amount_ratio", 0.0)), int(gslot.get("release_restart_count", 0))])


# ---------------------------------------------------------------------------
# 3. 보스 적중 파열
# ---------------------------------------------------------------------------

func _test_boss_burst() -> void:
	var f := fixture()
	var host := host_of(f)
	projectile(f, Vector2(350, 40), LAUNCH_VELOCITY)
	sync(f)
	var status: Dictionary = host.get_pipeline_status()
	var restarts_before := int(status.get("burst_restart_count", -1))
	var flash_before := int(status.get("flash_tween_start_count", -1))
	fly(f)
	sync(f)
	sync(f)
	status = host.get_pipeline_status()
	expect(int(status.get("burst_restart_count", 0)) == restarts_before + 1, "leg3 burst restart once for one serial (%d)" % int(status.get("burst_restart_count", 0)))
	expect(int(status.get("flash_tween_start_count", 0)) == flash_before + 1, "leg3 flash tween started once")
	expect(bool(status.get("flash_visible", false)) and float(status.get("flash_alpha", 0.0)) > 0.5, "leg3 flash visible and bright on the hit frame")
	expect(int(status.get("burst_amount", 0)) + int(status.get("burst_back_amount", 0)) == 26, "leg3 burst 21 + 5 fragments")
	expect(bool(status.get("burst_emitting", false)), "leg3 fragments emitting on the hit frame")
	await wait_seconds(0.30)
	sync(f)
	status = host.get_pipeline_status()
	expect(not bool(status.get("burst_emitting", true)) and not bool(status.get("burst_back_emitting", true)), "leg3 fragments stop within 0.30s")
	expect(is_zero_approx(float(status.get("flash_alpha", 1.0))) and not bool(status.get("flash_visible", true)), "leg3 flash alpha 0 after 0.30s")
	expect(int(status.get("burst_restart_count", 0)) == restarts_before + 1, "leg3 no extra restart after the hit")
	print("RSFX leg3 burst_restarts=%d flash_starts=%d" % [int(status.get("burst_restart_count", 0)), int(status.get("flash_tween_start_count", 0))])


# ---------------------------------------------------------------------------
# 4. 프리웜 고정 (신규 생성 0)
# ---------------------------------------------------------------------------

func _test_prewarm_fixed() -> void:
	var f := fixture()
	var host := host_of(f)
	var status: Dictionary = host.get_pipeline_status()
	expect(bool(status.get("assets_prewarmed", false)) and int(status.get("piece_count", 0)) == Pieces.PIECE_ROLES.size() and Pieces.PIECE_ROLES.size() == 3, "leg4 three pieces baked (ribbon/ember/shard)")
	expect(bool(status.get("children_built", false)) and bool(status.get("tweens_built", false)), "leg4 children/tweens exist after prewarm")
	expect(bool(status.get("blade_sprites_absent", false)), "leg4 rollback: host owns no blade/glow sprite (only the flash sprite)")
	expect(Pieces.get_texture("blade") == null and Pieces.get_texture("blade_glow") == null, "leg4 rollback: blade/glow pieces are not baked")
	expect(not ResourceLoader.exists("res://shaders/viper_ricochet_blade.gdshader"), "leg4 rollback: blade shader removed")
	expect(int(Pieces.expected_prewarm_steps()) >= 3, "leg4 bake ladder is sliced (%d steps)" % Pieces.expected_prewarm_steps())
	expect(bool(status.get("physics_interpolation_off", false)), "leg4 host physics interpolation off (GRT-039)")
	expect(bool(status.get("clip_enabled", false)) and status.get("clip_size", Vector2.ZERO) == Vector2(760.0, 750.0), "leg4 playfield clip 760x750 (GRT-045)")
	var slot0: Dictionary = host.get_slot_status(0)
	var slot1: Dictionary = host.get_slot_status(1)
	expect(not slot0.has("blade_material_id") and not slot1.has("blade_material_id") and bool(slot0.get("ember_material_is_copy", false)) and bool(slot1.get("ember_material_is_copy", false)), "leg4 slots own particle materials only")
	var ids := _instance_ids(host)
	var texture_creates := Pieces.get_texture_create_count()
	var tween_creates := int(status.get("tween_create_count", -1))
	var boss_serial_expected := 0
	for frame in range(200):
		var state: Object = f.runtime.ricochet_slash_state
		match frame % 50:
			0:
				state.reset(false)
				var p := projectile(f, Vector2(300, 600), LAUNCH_VELOCITY)
				var scene := push_scene(f, p)
				ball_frame(f, scene)
				sync(f)
			10:
				projectile(f, Vector2(752.0 - LAUNCH_VELOCITY.x * 2.0, 500), LAUNCH_VELOCITY)
				fly(f)
				sync(f)
			30:
				state.reset(false)
				projectile(f, Vector2(350, 40), LAUNCH_VELOCITY)
				fly(f)
				boss_serial_expected += 1
				sync(f)
			_:
				fly(f)
				sync(f)
		await process_frame
	expect(_instance_ids(host) == ids, "leg4 ShaderMaterial/ParticleProcessMaterial/ImageTexture/Tween instance ids fixed over 200 synced frames")
	expect(Pieces.get_texture_create_count() == texture_creates, "leg4 no ImageTexture created during sync")
	expect(int(host.get_pipeline_status().get("tween_create_count", -1)) == tween_creates, "leg4 no Tween created during sync")
	expect(int(host.get_pipeline_status().get("burst_restart_count", 0)) >= 1, "leg4 scenario exercised boss bursts")
	print("RSFX leg4 ids=%s texture_creates=%d tween_creates=%d" % [str(ids.size()), texture_creates, tween_creates])


func _instance_ids(host: Node) -> Array:
	var ids: Array = []
	for role in Pieces.PIECE_ROLES:
		var texture: Texture2D = Pieces.get_texture(role)
		ids.append(texture.get_instance_id() if texture != null else 0)
	for index in range(Host.SLOT_COUNT):
		var slot: Dictionary = host.get_slot_status(index)
		for key in ["ember_material_id", "release_material_id", "spark_material_id", "tween_id"]:
			ids.append(int(slot.get(key, 0)))
		ids.append(bool(slot.get("tween_valid", false)))
	var status: Dictionary = host.get_pipeline_status()
	ids.append(int(status.get("burst_material_id", 0)))
	ids.append(int(status.get("flash_tween_id", 0)))
	ids.append(bool(status.get("flash_tween_valid", false)))
	return ids


# ---------------------------------------------------------------------------
# 5. 슬롯 회수 / 호스트 정지
# ---------------------------------------------------------------------------

func _test_slot_reclaim() -> void:
	var f := fixture()
	var host := host_of(f)
	projectile(f, Vector2(350, 40), LAUNCH_VELOCITY)
	sync(f)
	expect(int(host.get_slot_status(0).get("fx_id", -1)) >= 0, "leg5 live blade bound to slot 0")
	fly(f)
	sync(f)
	var slot: Dictionary = host.get_slot_status(0)
	expect(int(slot.get("fx_id", 0)) < 0 and not bool(slot.get("tween_running", true)), "leg5 boss hit reclaims the slot on the same frame (no blade fade tween after the rollback)")
	expect(bool(host.get_pipeline_status().get("burst_emitting", false)) and bool(host.get_pipeline_status().get("flash_visible", false)), "leg5 burst and flash run without a slot")
	await wait_seconds(0.20)
	sync(f)
	expect(bool(host.get_pipeline_status().get("visible", false)), "leg5 host still visible while the tail runs")
	for index in range(int(Runtime.FX_TAIL_FRAMES)):
		fly(f)
		if f.runtime.ricochet_slash_state.has_visible_effects():
			sync(f)
	expect(not f.runtime.ricochet_slash_state.has_visible_effects(), "leg5 tail closes the visibility query")
	expect(not bool(host.get_pipeline_status().get("visible", true)), "leg5 host hidden with 0 blades and 0 particles")
	var g := fixture(320.0)
	var ghost := host_of(g)
	var gp := projectile(g, Vector2(300, 600), LAUNCH_VELOCITY)
	var gscene := push_scene(g, gp)
	ball_frame(g, gscene)
	sync(g)
	expect(bool(ghost.get_slot_status(0).get("embers_emitting", false)), "leg5 reset fixture is emitting before reset")
	g.runtime.ricochet_slash_state.reset()
	var gstatus: Dictionary = ghost.get_pipeline_status()
	expect(not bool(gstatus.get("visible", true)), "leg5 reset() hides the host immediately")
	for index in range(Host.SLOT_COUNT):
		var s: Dictionary = ghost.get_slot_status(index)
		expect(not bool(s.get("embers_emitting", true)) and not bool(s.get("release_emitting", true)) and not bool(s.get("sparks_emitting", true)) and int(s.get("fx_id", 0)) < 0, "leg5 reset() stops slot %d emitters" % index)
	expect(not bool(gstatus.get("burst_emitting", true)) and not bool(gstatus.get("flash_visible", true)), "leg5 reset() stops burst and flash")
	print("RSFX leg5 reclaim ok tail=%d" % int(Runtime.FX_TAIL_FRAMES))


# ---------------------------------------------------------------------------
# 8. RNG 차분 / 9. 소스 계약
# ---------------------------------------------------------------------------

func _test_rng_and_sources() -> void:
	seed(34112)
	var expected := randi()
	seed(34112)
	var f := fixture(320.0)
	host_of(f)
	var p := projectile(f, Vector2(300, 600), LAUNCH_VELOCITY)
	var scene := push_scene(f, p, 18.0)
	for frame in range(200):
		match frame:
			0, 1, 2, 3:
				ball_frame(f, scene)
			40:
				projectile(f, Vector2(752.0 - LAUNCH_VELOCITY.x * 2.0, 500), LAUNCH_VELOCITY)
				fly(f)
			120:
				f.runtime.ricochet_slash_state.reset(false)
				projectile(f, Vector2(350, 40), LAUNCH_VELOCITY)
				fly(f)
			_:
				fly(f)
		sync(f)
	expect(randi() == expected, "leg8 global RNG unchanged across launch/push/release/reflect/hit frames with host sync")
	var runtime_source := FileAccess.get_file_as_string(RUNTIME_SOURCE)
	var host_source := FileAccess.get_file_as_string(HOST_SOURCE)
	expect(not runtime_source.contains("draw_line("), "leg9 runtime draw path has no draw_line")
	expect(not runtime_source.contains("_draw_blast_vfx_fallback"), "leg9 runtime no longer calls the Wall-Leap blast fallback")
	expect(not runtime_source.contains("draw_sparkle("), "leg9 runtime no longer draws the sparkle fallback")
	expect(runtime_source.contains("draw_primitive(_ribbon_points"), "leg9 ribbon uses draw_primitive quads (GRT-066)")
	var draw_body := runtime_source.substr(runtime_source.find("func draw_effects("))
	draw_body = draw_body.substr(0, draw_body.find("\nfunc _draw_trail_ribbon"))
	expect(draw_body.contains("WallLeap.BLADE_TRAIL_SOURCE_RECT") and draw_body.contains("BLADE_TINT") and draw_body.contains("along * 122.0") and draw_body.contains("along * 26.0"), "leg9 rollback: draw_effects draws the RS-3 tinted trail quad (along -122/+26)")
	expect(not host_source.contains("Sprite2D.new") or host_source.count("Sprite2D.new") == 1, "leg9 rollback: host builds only the flash sprite")
	expect(not host_source.contains("viper_ricochet_blade.gdshader"), "leg9 rollback: host has no blade shader reference")
	expect(host_source.begins_with('extends "res://scripts/core/battle_field_fx_host.gd"'), "leg9 host extends the battle FX base")
	expect(not host_source.contains("RandomNumberGenerator") and not host_source.contains("randf") and not host_source.contains("randi"), "leg9 host owns no RNG (particle randomness is engine-internal, fixed seeds)")
	expect(not host_source.contains(".kill()"), "leg9 host never kills its reusable tweens")
	expect(host_source.contains("use_fixed_seed = true"), "leg9 emitters use fixed seeds")
	print("RSFX leg8 rng ok leg9 sources ok")


# ---------------------------------------------------------------------------
# 6. 롤백 칼날 쿼드 (실창): 즉시 드로우 쿼드가 RS-3 캡처 수치 이상으로 그려지고 호스트에는 칼날이 없다.
# ---------------------------------------------------------------------------

func _test_rollback_quad_pixels() -> void:
	var f := fixture(320.0)
	f.runtime.wall_leap_state.prewarm_assets()
	f.runtime.prewarm_assets()
	var viewport := _make_viewport()
	var fx_canvas := FxCanvas.new()
	fx_canvas.runtime = f.runtime.ricochet_slash_state
	fx_canvas.layout = {"game_offset": Vector2.ZERO, "render_scale": 1.0}
	viewport.add_child(fx_canvas)
	f.runtime.ricochet_slash_state.prewarm_runtime_nodes(fx_canvas)
	var host: Node = f.runtime.ricochet_slash_state.get_fx_host()
	expect(f.runtime.ricochet_slash_state._presentation._blade_trail_texture != null, "leg6 rollback quad texture bound through the production prewarm")
	var p := projectile(f, Vector2(300, 520), LAUNCH_VELOCITY)
	for index in range(6):
		tick(f, fx_canvas)
	var on_image := await _capture(viewport, fx_canvas, CAPTURE_DIR.path_join("blade_rollback_quad.png"))
	fx_canvas.runtime = null
	host.set_active(false)
	var off_image := await _capture(viewport, fx_canvas, "")
	var stats := _quad_stats(on_image, p)
	var off_stats := _quad_stats(off_image, p)
	fx_canvas.runtime = f.runtime.ricochet_slash_state
	fx_canvas.draw_legacy = true
	fx_canvas.legacy_texture = f.runtime.wall_leap_state._blade_trail_texture
	expect(fx_canvas.legacy_texture != null, "leg6 legacy trail texture available for the RS-3 baseline")
	var legacy_image := await _capture(viewport, fx_canvas, CAPTURE_DIR.path_join("blade_rs3_reference.png"))
	fx_canvas.draw_legacy = false
	var legacy_stats := _quad_stats(legacy_image, p)
	var red_delta: int = int(stats["red"]) - int(off_stats["red"])
	var legacy_red: int = int(legacy_stats["red"]) - int(off_stats["red"])
	expect(legacy_red > 0 and red_delta >= legacy_red, "leg6 rollback quad red pixels in the quad rect >= RS-3 capture (new=%d rs3=%d)" % [red_delta, legacy_red])
	expect(bool(host.get_pipeline_status().get("blade_sprites_absent", false)), "leg6 host draws no blade sprite behind the quad")
	print("RSFX leg6 rollback quad red=%d rs3_red=%d off_red=%d body=%d rs3_body=%d" % [red_delta, legacy_red, int(off_stats["red"]), int(stats["body"]), int(legacy_stats["body"])])
	viewport.queue_free()
	await process_frame


# RS-3 쿼드 rect(along -122/+26 → 중심은 pos 뒤 48px, 반길이 74, 반폭 32) 안의 붉은 픽셀/본체 픽셀.
func _quad_stats(image: Image, p: Dictionary) -> Dictionary:
	var along: Vector2 = (p["vel"] as Vector2).normalized()
	var across := along.orthogonal()
	var center: Vector2 = (p["pos"] as Vector2) - along * 48.0
	var half_len := 74.0 + 4.0
	var half_wid := 32.0 + 4.0
	var body := 0
	var red := 0
	var x0 := maxi(0, int(center.x - 120.0))
	var x1 := mini(image.get_width() - 1, int(center.x + 120.0))
	var y0 := maxi(0, int(center.y - 120.0))
	var y1 := mini(image.get_height() - 1, int(center.y + 120.0))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var local := Vector2(float(x) + 0.5, float(y) + 0.5) - center
			if absf(local.dot(along)) > half_len or absf(local.dot(across)) > half_wid:
				continue
			var color := image.get_pixel(x, y)
			var delta := absf(color.r - BACKGROUND.r) + absf(color.g - BACKGROUND.g) + absf(color.b - BACKGROUND.b)
			if delta > 0.18:
				body += 1
			if color.r > 0.35 and color.r > color.b * 1.5:
				red += 1
	return {"body": body, "red": red}


func _test_burst_pixels() -> void:
	var f := fixture()
	var viewport := _make_viewport()
	var fx_canvas := FxCanvas.new()
	fx_canvas.runtime = f.runtime.ricochet_slash_state
	fx_canvas.layout = {"game_offset": Vector2.ZERO, "render_scale": 1.0}
	viewport.add_child(fx_canvas)
	f.runtime.ricochet_slash_state.prewarm_runtime_nodes(fx_canvas)
	# 검기 경로 (300,520) + n*(21.36,-17.92) 위에 보스 rect 를 둔다: n=8 에서 (471,377) 적중.
	f.context.boss_pos = Vector2(430.0, 350.0)
	projectile(f, Vector2(300, 520), LAUNCH_VELOCITY)
	for index in range(4):
		tick(f, fx_canvas)
	await wait_seconds(0.12)
	var blade_image := await _capture(viewport, fx_canvas, "")
	var blade_bright := _count_bright(blade_image, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
	var guard := 0
	while not f.runtime.ricochet_slash_state.projectiles.is_empty() and guard < 40:
		tick(f, fx_canvas)
		guard += 1
	expect(f.runtime.ricochet_slash_state.projectiles.is_empty() and guard < 40, "leg6 burst fixture hits the boss (ticks=%d)" % guard)
	var boss_hit: Dictionary = f.runtime.get_actor_draw_context().get("ricochet_slash_boss_hit", {})
	var hit_pos: Vector2 = boss_hit.get("pos", Vector2.ZERO)
	expect(int(boss_hit.get("serial", 0)) >= 1, "leg6 boss hit serial recorded")
	# 파티클은 실시간, 상태는 틱: 캡처 = 틱 상한(+3). 실시간 하한은 _capture 의 2 프레임 +
	# frame_post_draw 가 준다(폭발성 1.0 이라 첫 처리 프레임에 전부 방출된다).
	for index in range(3):
		tick(f, fx_canvas)
	var hit_image := await _capture(viewport, fx_canvas, CAPTURE_DIR.path_join("boss_hit_plus3.png"))
	var hit_bright := _count_bright(hit_image, Rect2(hit_pos - Vector2(200, 200), Vector2(400, 400)))
	expect(hit_bright >= blade_bright * 4 and hit_bright >= 400, "leg6 burst +3 frames bright pixels >= 4x blade capture and >= 400 (hit=%d blade=%d)" % [hit_bright, blade_bright])
	for index in range(12):
		tick(f, fx_canvas)
	await wait_seconds(0.24)
	var late_image := await _capture(viewport, fx_canvas, CAPTURE_DIR.path_join("boss_hit_plus15.png"))
	var late_bright := _count_bright(late_image, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)))
	expect(late_bright == 0, "leg6 +15 frames leaves 0 bright pixels (%d)" % late_bright)
	print("RSFX leg6 burst blade_bright=%d hit_bright=%d late_bright=%d" % [blade_bright, hit_bright, late_bright])
	viewport.queue_free()
	await process_frame


func _count_bright(image: Image, region: Rect2) -> int:
	var count := 0
	var x0 := maxi(0, int(region.position.x))
	var y0 := maxi(0, int(region.position.y))
	var x1 := mini(image.get_width() - 1, int(region.end.x))
	var y1 := mini(image.get_height() - 1, int(region.end.y))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var color := image.get_pixel(x, y)
			if maxf(color.r, maxf(color.g, color.b)) >= 0.85:
				count += 1
	return count


# ---------------------------------------------------------------------------
# 7. 플레이필드 클립 (실창, 렌더 스케일 1.25)
# ---------------------------------------------------------------------------

func _test_playfield_clip() -> void:
	var viewport := _make_viewport()
	var fx_canvas := FxCanvas.new()
	# 플레이필드 우측 가장자리가 스크린 x=700 에 오도록 배치. 그 오른쪽은 플레이필드 밖이다.
	fx_canvas.layout = {"game_offset": Vector2(700.0 - 760.0 * 1.25, 0.0), "render_scale": 1.25}
	viewport.add_child(fx_canvas)
	var f := fixture()
	fx_canvas.runtime = f.runtime.ricochet_slash_state
	f.runtime.ricochet_slash_state.prewarm_runtime_nodes(fx_canvas)
	f.context.boss_pos = Vector2(690.0, 380.0)
	var clipped := await _capture_edge_burst(f, viewport, fx_canvas, true, CAPTURE_DIR.path_join("clip_scale_1_25.png"))
	var outside := _count_changed(clipped, Rect2(701.0, 0.0, 59.0, 750.0))
	var inside := _count_changed(clipped, Rect2(560.0, 300.0, 140.0, 300.0))
	expect(outside == 0, "leg7 no burst/flash pixels outside the playfield at render scale 1.25 (%d)" % outside)
	expect(inside > 200, "leg7 burst/flash still render inside the playfield edge (%d)" % inside)
	var leaked := await _capture_edge_burst(f, viewport, fx_canvas, false, "")
	var leaked_outside := _count_changed(leaked, Rect2(701.0, 0.0, 59.0, 750.0))
	expect(leaked_outside > 0, "leg7 clip is load-bearing: disabling it leaks burst/flash pixels outside (%d)" % leaked_outside)
	print("RSFX leg7 outside=%d inside=%d leaked_without_clip=%d" % [outside, inside, leaked_outside])
	viewport.queue_free()
	await process_frame


# 보스 rect 를 우측 가장자리(x 690~790)에 두고 검기가 그 프레임에 적중하도록 배치한다. 적중 pos(~701,382)의
# 섬광(가시 반경 56×1.6 → 1.25 배율에서 ~112px)과 파편이 플레이필드 밖(스크린 x>700)까지 뻗는다.
# 칼날 쿼드는 적중 프레임에 검기가 사라지므로 캡처에 없다(즉시 드로우 쿼드는 호스트 클립 대상이 아니다).
func _capture_edge_burst(f: Dictionary, viewport: SubViewport, fx_canvas: FxCanvas, clip_enabled: bool, path: String) -> Image:
	var host: Node = f.runtime.ricochet_slash_state.get_fx_host()
	host.set_clip_enabled_for_tests(clip_enabled)
	var restarts_before := int(host.get_pipeline_status().get("burst_restart_count", 0))
	projectile(f, Vector2(680.0, 400.0), LAUNCH_VELOCITY)
	tick(f, fx_canvas)
	expect(f.runtime.ricochet_slash_state.projectiles.is_empty() and int(host.get_pipeline_status().get("burst_restart_count", 0)) == restarts_before + 1, "leg7 edge fixture hits the boss on the first tick (clip=%s)" % str(clip_enabled))
	var image := await _capture(viewport, fx_canvas, path)
	host.set_clip_enabled_for_tests(true)
	host.set_active(false)
	return image


func _count_changed(image: Image, region: Rect2) -> int:
	var count := 0
	var x0 := maxi(0, int(region.position.x))
	var y0 := maxi(0, int(region.position.y))
	var x1 := mini(image.get_width() - 1, int(region.end.x))
	var y1 := mini(image.get_height() - 1, int(region.end.y))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var color := image.get_pixel(x, y)
			if absf(color.r - BACKGROUND.r) + absf(color.g - BACKGROUND.g) + absf(color.b - BACKGROUND.b) > 0.06:
				count += 1
	return count


func _make_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _capture(viewport: SubViewport, fx_canvas: Node2D, path: String) -> Image:
	fx_canvas.queue_redraw()
	for index in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	expect(image != null and not image.is_empty(), "pixel leg must render through a real viewport")
	if image != null and not image.is_empty() and not path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "capture must save: " + path)
	return image
