extends SceneTree

# 상승무공 「잔향」 절차 FX 호스트 씰(배치 CG).
#
# 봉인 대상
#   - 조각 베이크 사다리(스텝당 픽셀 예산)와 GRT-003 캐시-조회-전용 계약
#   - ADD 조각의 밝은 코어(GRT-047) / 스트레치·회전 쿼드용 투명 모서리
#   - 분리형 호스트: 셰이더 + 잔상 ADD 층 + 파티클 2겹 + 트윈, 물리 보간 OFF(GRT-039),
#     빛점 파티클은 월드 좌표(패들이 지나간 자리에 남는다)
#   - 가시성 게이트 밖 매 프레임 동기화(꺼지는 프레임에도 호스트가 호출을 받는다)
#   - 만료 틱 동시 소멸: active=false 동기화가 페이드 없이 즉시 호스트를 끈다
#   - clear_visuals / reset_round / reset_all / 만료 틱이 바인딩된 호스트까지 관통
#   - 실제 부트 스텝이 호스트를 생성·부착·바인딩한다(호출자 부재 = GRT-063)
#   - 잔상 슬롯 풀: 40회 스폰 뒤에도 풀 용량이 늘지 않는다
#   - 역방향: 셰이더 로드를 끊으면 모듈러 경로가 스스로 RED 를 낸다

const ReverbTextureCache := preload(
	"res://scripts/characters/perk_fusion_reverb_texture_cache.gd"
)
const ReverbFxHost := preload(
	"res://scripts/characters/perk_fusion_reverb_fx_host.gd"
)
const PerkFusionReverbVfxState := preload(
	"res://scripts/characters/perk_fusion_reverb_vfx_state.gd"
)
const PerkFusionByproductRuntime := preload(
	"res://scripts/characters/perk_fusion_byproduct_runtime.gd"
)
const BattlePlayfieldSceneDrawer := preload(
	"res://scripts/core/battle_playfield_scene_drawer.gd"
)
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

var _failures: Array[String] = []


class OwnerFixture:
	extends RefCounted
	var player_pos := Vector2(100.0, 676.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0


class FakeReverbHost:
	extends Node
	var sync_calls := 0
	var last_active := false
	var last_state: Dictionary = {}
	var reset_calls := 0

	func sync_state(state: Dictionary, active: bool) -> void:
		sync_calls += 1
		last_active = active
		last_state = state.duplicate(false)

	func reset_host() -> void:
		reset_calls += 1


class FakeRegistry:
	extends RefCounted
	var runtime_perk_state: Object = null

	func get_cached_instance(key: String) -> Object:
		if key == "runtime_perk_state":
			return runtime_perk_state
		return null


class FakeRuntimePerkState:
	extends RefCounted
	var host: Object = null
	var snapshot: Dictionary = {}

	func get_perk_fusion_reverb_fx_host() -> Object:
		return host

	func get_perk_fusion_reverb_fx_snapshot() -> Dictionary:
		return snapshot


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_bake_ladder_and_cache_contract()
	_verify_piece_pixels()
	_verify_state_route_and_echo_pool()
	await _verify_host_pipeline_and_expiry_cut()
	_verify_ungated_sync_reaches_the_host_when_reverb_is_off()
	_verify_real_boot_step_binds_the_reverb_host()
	_verify_screen_state_mapping()
	_verify_cleanup_paths_reach_the_bound_host()
	_verify_no_immediate_mode_strokes_remain()
	await _verify_reverse_leg_reds_without_resources()
	if _failures.is_empty():
		print("perk_fusion_reverb_fx_host_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


# 프리웜 전에는 조회가 null 이어야 한다(미스 시 굽지 않는다 — GRT-003).
func _verify_bake_ladder_and_cache_contract() -> void:
	ReverbTextureCache.reset_for_test()
	_expect(
		ReverbTextureCache.get_texture("echo_plate") == null,
		"a cache miss must never bake on the draw path"
	)
	_expect(not ReverbTextureCache.is_prewarmed(), "reset_for_test should clear the prewarm flag")
	var steps := 0
	var slowest_ms := 0
	var piece_ms: Array[String] = []
	while steps < 128:
		var started := Time.get_ticks_msec()
		var done: bool = ReverbTextureCache.prewarm_step()
		var elapsed := Time.get_ticks_msec() - started
		if done:
			break
		steps += 1
		slowest_ms = maxi(slowest_ms, elapsed)
		piece_ms.append("%d:%dms" % [steps, elapsed])
		await process_frame
	print("perk_fusion_reverb_fx_host_smoke: bake steps %s" % ", ".join(piece_ms))
	_expect(
		steps == ReverbTextureCache.expected_prewarm_steps(),
		"the ladder should take its declared row-band step count (%d steps, expected %d)" % [
			steps,
			ReverbTextureCache.expected_prewarm_steps(),
		]
	)
	_expect(
		slowest_ms <= 220,
		"no single bake step may stall the loading frame (slowest %dms)" % slowest_ms
	)
	_expect(ReverbTextureCache.is_prewarmed(), "the ladder should finish prewarmed")
	_expect(ReverbTextureCache.has_all_pieces(), "every reverb piece should be baked after the ladder")
	for role: String in ReverbTextureCache.PIECE_ROLES:
		_expect(
			ReverbTextureCache.get_texture(role) is Texture2D,
			"piece %s should be baked after the ladder" % role
		)


# ADD 조각은 가운데(또는 띠)가 찬 밝은 RGB 여야 하고(GRT-047), 모든 조각은
# 스트레치/회전 쿼드에서 사각 테두리가 드러나지 않도록 모서리 알파가 0 이어야 한다.
func _verify_piece_pixels() -> void:
	for role: String in ReverbTextureCache.PIECE_ROLES:
		var texture: Texture2D = ReverbTextureCache.get_texture(role)
		if texture == null:
			_failures.append("piece %s missing for pixel inspection" % role)
			continue
		var image: Image = texture.get_image()
		var width := image.get_width()
		var height := image.get_height()
		var probe := Vector2i(width / 2, height / 2)
		if role == "ripple_ring":
			probe = Vector2i(int(float(width) * 0.86), height / 2)
		elif role == "mote":
			probe = Vector2i(width / 2, int(float(height) * 0.29))
		var sample := image.get_pixel(probe.x, probe.y)
		var luma := maxf(sample.r, maxf(sample.g, sample.b)) * sample.a
		_expect(
			luma > 0.35,
			"ADD piece %s needs a filled bright body at %s, measured %.3f" % [role, str(probe), luma]
		)
		# 금빛 틴트가 살아야 한다: 조각은 백색 기반이라 r 채널이 죽으면 안 된다.
		_expect(
			sample.r > 0.55,
			"piece %s must keep its red channel so the gold tint survives (r=%.3f)" % [role, sample.r]
		)
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(width - 1, 0),
			Vector2i(0, height - 1),
			Vector2i(width - 1, height - 1),
		]:
			_expect(
				image.get_pixel(corner.x, corner.y).a <= 0.02,
				"piece %s corner %s must stay transparent for stretched quads" % [role, str(corner)]
			)
	var plate: Texture2D = ReverbTextureCache.get_texture("echo_plate")
	if plate != null:
		var plate_image := plate.get_image()
		var edge := plate_image.get_pixel(plate_image.get_width() / 2, 2)
		_expect(
			edge.a < 0.30,
			"the echo plate edge should dissolve like mist instead of ending in a hard border (a=%.3f)" % edge.a
		)


func _verify_state_route_and_echo_pool() -> void:
	var state := PerkFusionReverbVfxState.new()
	_expect(
		state.get_visual_route() == "fallback_plate",
		"without a bound host the prewarmed state should report the fallback plate route"
	)
	var host := FakeReverbHost.new()
	state.bind_fx_host(host)
	_expect(
		state.get_visual_route() == "modular_host",
		"a bound host should put the state on the modular host route"
	)
	_expect(
		str(state.get_snapshot().get("reverb_vfx_visual_route", "")) == "modular_host",
		"the snapshot should publish the live visual route"
	)
	var owner := OwnerFixture.new()
	state.trigger()
	state.advance(1.0 / 60.0, owner, true, 3.0)
	for _index in range(40):
		owner.player_pos.x += 12.0
		state.advance(0.08, owner, true, 2.0)
	var stats: Dictionary = state.get_echo_pool_stats()
	_expect(
		int(stats.get("active", 0)) == PerkFusionReverbVfxState.MAX_ECHO_COUNT,
		"continuous movement should keep the echo train at its hard cap (%d)" % int(stats.get("active", 0))
	)
	_expect(
		int(stats.get("active", 0)) + int(stats.get("free", 0)) == PerkFusionReverbVfxState.ECHO_POOL_SIZE,
		"echo records must come from the fixed slot pool, never from per-spawn allocation"
	)
	var fx_snapshot: Dictionary = state.get_fx_snapshot()
	_expect(
		fx_snapshot.get("echoes", null) is Array
			and (fx_snapshot.get("echoes") as Array).size() == PerkFusionReverbVfxState.MAX_ECHO_COUNT,
		"the host snapshot should expose the live echo records"
	)
	_expect(
		float(fx_snapshot.get("move_ratio", 0.0)) > 0.0,
		"moving should publish a positive move ratio for the shader doppler and trail motes"
	)
	_expect(
		is_equal_approx(float(fx_snapshot.get("remaining_sec", -1.0)), 2.0),
		"the remaining buff seconds should reach the host for the expiry fade"
	)
	# 만료 틱: 상태가 꺼지면 호스트도 같은 틱에 리셋된다.
	state.advance(0.02, owner, false)
	_expect(host.reset_calls >= 1, "the expiry tick must reset the bound host through clear_visuals")
	_expect(int(state.get_echo_pool_stats().get("free", 0)) == PerkFusionReverbVfxState.ECHO_POOL_SIZE, "expiry should return every echo slot to the pool")
	host.free()


func _verify_host_pipeline_and_expiry_cut() -> void:
	ReverbFxHost.reset_prewarm_for_test()
	var host: Control = ReverbFxHost.new()
	get_root().add_child(host)
	host.prewarm_node_pipeline()
	var status: Dictionary = host.get_pipeline_status()
	_expect(bool(status.get("shader_ready", false)), "the reverb wave shader resource should load")
	_expect(bool(status.get("children_built", false)), "the host should build its child pipeline")
	_expect(bool(status.get("bridge_is_child", false)), "the bridge node should be a child of the host")
	_expect(bool(status.get("echo_layer_ready", false)), "the ADD echo layer should hang under the bridge")
	_expect(
		int(status.get("particle_layer_count", 0)) == 2,
		"reverb needs both particle layers (trail motes + activation sparks)"
	)
	_expect(bool(status.get("trail_world_space", false)), "trail motes must live in world space so they stay where the paddle was")
	_expect(
		int(status.get("texture_pieces_ready", 0)) == int(status.get("texture_piece_total", -1)),
		"the host should see every baked piece"
	)
	_expect(
		bool(status.get("physics_interpolation_off", false)),
		"discrete reposition overlay hosts must disable physics interpolation (GRT-039)"
	)
	_expect(bool(status.get("clip_enabled", false)), "the host must clip to the playfield canvas (GRT-045)")
	_expect(bool(status.get("modular_route_ready", false)), "the modular route should be ready")

	host.sync_state(_reverb_state(true, 1, 0.9, 2), true)
	await process_frame
	await process_frame
	var active_status: Dictionary = host.get_pipeline_status()
	_expect(bool(active_status.get("visible", false)), "an active reverb should make the host visible")
	_expect(bool(active_status.get("trail_emitting", false)), "an active reverb should emit the trail motes")
	_expect(bool(active_status.get("burst_emitting", false)), "activation should fire the spark burst")
	_expect(float(active_status.get("envelope", 0.0)) > 0.0, "the activation tween should raise the shader envelope")
	_expect(float(active_status.get("core_heat", 0.0)) > 0.0, "activation should light the shader core heat")
	_expect(int(active_status.get("echo_count", 0)) == 2, "the host should read the shared echo records")
	# 잔상 층은 큐된 리드로우로 그려진다. 프로브 캔버스로 직접 호출해 개수만 센다.
	var probe := _EchoProbe.new()
	probe.host = host
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.drawn_count == 2, "the echo layer should draw one plate pair per echo (%d)" % probe.drawn_count)
	probe.queue_free()

	# 재발동(serial 증가)은 버스트를 다시 터뜨리고 코어를 다시 달군다.
	host.sync_state(_reverb_state(true, 2, 1.0, 2), true)
	_expect(
		is_equal_approx(float(host.get_pipeline_status().get("core_heat", 0.0)), 1.0),
		"a trigger serial bump should reheat the core to full"
	)

	# 만료 틱 동시 소멸: active=false 는 페이드 없이 즉시 끈다.
	host.sync_state(_reverb_state(false, 2, 0.0, 0), false)
	var off_status: Dictionary = host.get_pipeline_status()
	_expect(not bool(off_status.get("visible", true)), "an inactive sync must hide the host on the same tick")
	_expect(
		not bool(off_status.get("trail_emitting", true)) and not bool(off_status.get("burst_emitting", true)),
		"an inactive sync must stop every particle layer"
	)
	_expect(
		is_zero_approx(float(off_status.get("envelope", 1.0))) and is_zero_approx(float(off_status.get("core_heat", 1.0))),
		"an inactive sync must clear the shader envelopes"
	)
	_expect(int(off_status.get("echo_count", 99)) == 0, "an inactive sync must drop the echo reference")
	host.queue_free()
	await process_frame


class _EchoProbe:
	extends Node2D
	var host: Object = null
	var drawn_count := -1

	func _draw() -> void:
		if host == null:
			return
		host.draw_echo_layer(self)
		drawn_count = int(host.get_pipeline_status().get("echo_draw_count", -1))


# 잔향이 꺼진 프레임에도 드로어는 호스트에 도달해야 한다.
func _verify_ungated_sync_reaches_the_host_when_reverb_is_off() -> void:
	var fake_host := FakeReverbHost.new()
	var perk_state := FakeRuntimePerkState.new()
	perk_state.host = fake_host
	perk_state.snapshot = {
		"active": false,
		"player_center": Vector2(177.5, 701.0),
		"player_size": Vector2(155.0, 50.0),
		"move_direction": Vector2.RIGHT,
		"trigger_serial": 3,
		"echoes": [],
	}
	var registry := FakeRegistry.new()
	registry.runtime_perk_state = perk_state
	BattlePlayfieldSceneDrawer.sync_perk_fusion_reverb_fx(
		registry,
		{"game_offset": Vector2(20.0, 10.0), "game_size": Vector2(760.0, 750.0), "render_scale": 1.0},
		Vector2.ZERO
	)
	_expect(fake_host.sync_calls == 1, "the inactive reverb should still reach the host once per frame")
	_expect(
		not fake_host.last_active,
		"an inactive reverb must sync with active=false so the host can shut its layers down"
	)
	fake_host.free()


# 생산 부트 스텝이 실제로 잔향 호스트를 만들어 배틀 씬에 붙이고 상태에 바인딩하는지.
# 호출자 0이면 호스트는 영영 null이고 잔향은 폴백 판만 남는다(GRT-063).
func _verify_real_boot_step_binds_the_reverb_host() -> void:
	var controller := BattleBootResourcePrewarmController.new()
	var state := RuntimePerkState.new()
	var owner := Node.new()
	get_root().add_child(owner)
	var module_getter := func(key: String) -> Object:
		return state if key == "runtime_perk_state" else null
	var step_done := false
	for _step_index: int in range(96):
		if bool(controller.prewarm_runtime_perk_overlay_resources_step(owner, module_getter)):
			step_done = true
			break
	_expect(step_done, "the real boot step should finish its ward + reverb bake ladders")
	var host: Node = state.get_perk_fusion_reverb_fx_host()
	_expect(
		host != null and host.is_inside_tree() and host.get_parent() == owner,
		"boot prewarm must create and attach the reverb host under the battle scene"
	)
	_expect(
		host != null and host.has_method("sync_state") and host.has_method("reset_host") and host.has_method("draw_echo_layer"),
		"the bound host should be the real reverb FX host"
	)
	_expect(
		host != null and bool(host.get_pipeline_status().get("modular_route_ready", false)),
		"the boot-created host should come out with its modular route ready"
	)
	var ward_host: Node = state.get_perk_fusion_spellbreaker_ward_fx_host()
	_expect(
		ward_host != null and ward_host != host,
		"the reverb host must be a separate node from the ward host"
	)
	var attached_child_count := owner.get_child_count()
	controller.battle_runtime_perk_overlay_prewarmed = false
	controller.prewarm_runtime_perk_overlay_resources_step(owner, module_getter)
	_expect(
		owner.get_child_count() == attached_child_count,
		"re-running the boot step must not attach a duplicate reverb host"
	)
	# 상태 계약: 호스트가 바인딩된 생산 경로에서는 즉시모드가 아무것도 그리지 않는다.
	_expect(
		str(state.get_perk_fusion_reverb_fx_snapshot().get("visual_route", "")) == "modular_host",
		"the production state must report the modular host route after boot"
	)
	owner.free()


func _verify_screen_state_mapping() -> void:
	var echoes := [{"id": 1}]
	var mapped: Dictionary = BattlePlayfieldSceneDrawer.build_reverb_screen_state(
		{
			"active": true,
			"player_center": Vector2(380.0, 700.0),
			"player_size": Vector2(155.0, 50.0),
			"move_direction": Vector2.LEFT,
			"move_ratio": 0.7,
			"flash_ratio": 0.5,
			"remaining_sec": 1.2,
			"trigger_serial": 4,
			"echoes": echoes,
		},
		{
			"game_offset": Vector2(120.0, 30.0),
			"game_size": Vector2(760.0, 750.0),
			"render_scale": 1.5,
			"pillar_hud_static_lod": true,
		},
		Vector2(4.0, -2.0)
	)
	_expect(
		(mapped.get("screen_pos", Vector2.ZERO) as Vector2).is_equal_approx(
			Vector2(120.0, 30.0) + (Vector2(380.0, 700.0) + Vector2(4.0, -2.0)) * 1.5
		),
		"the host must sit at offset + (player center + shake) * render scale"
	)
	_expect(
		(mapped.get("clip_position", Vector2.ONE) as Vector2).is_equal_approx(Vector2(120.0, 30.0))
		and (mapped.get("clip_size", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(760.0, 750.0)),
		"the host clip must be the rendered full game canvas"
	)
	_expect(
		int(mapped.get("trigger_serial", -1)) == 4
			and is_equal_approx(float(mapped.get("move_ratio", 0.0)), 0.7)
			and is_equal_approx(float(mapped.get("flash_ratio", 0.0)), 0.5)
			and is_equal_approx(float(mapped.get("remaining_sec", 0.0)), 1.2)
			and bool(mapped.get("static_lod", false)),
		"trigger serial, move ratio, flash ratio, remaining seconds and LOD should reach the host"
	)
	_expect(
		mapped.get("echoes", null) == echoes,
		"echo records must pass through by reference, never duplicated per frame"
	)


# 득점·서브 대기·라운드 재시작·리셋·취소·만료가 전부 지나는 정리 경로가 호스트를
# 직접 끈다.
func _verify_cleanup_paths_reach_the_bound_host() -> void:
	var runtime := PerkFusionByproductRuntime.new()
	var fake_host := FakeReverbHost.new()
	runtime.bind_reverb_fx_host(fake_host)
	_expect(runtime.get_reverb_fx_host() == fake_host, "the byproduct runtime should return the bound reverb host")
	var owner := OwnerFixture.new()
	var owned := [PerkFusionByproductRuntime.REVERB_ID]
	runtime.on_skill_used(owned)
	runtime.update(1.0 / 60.0, owned, owner)
	_expect(bool(runtime.get_reverb_fx_snapshot().get("active", false)), "an owned Chosik use should activate the reverb host snapshot")
	var resets_before_round := fake_host.reset_calls
	runtime.reset_round()
	_expect(fake_host.reset_calls > resets_before_round, "round cleanup must reset the bound reverb host, not only the logical state")
	runtime.on_skill_used(owned)
	runtime.update(1.0 / 60.0, owned, owner)
	var resets_before_full := fake_host.reset_calls
	runtime.reset()
	_expect(fake_host.reset_calls > resets_before_full, "a full reset must also reset the reverb host")
	runtime.on_skill_used(owned)
	runtime.update(1.0 / 60.0, owned, owner)
	var resets_before_expiry := fake_host.reset_calls
	runtime.update(3.01, owned, owner)
	_expect(
		fake_host.reset_calls > resets_before_expiry and not runtime.has_visible_effects(),
		"the gameplay expiry tick must reset the reverb host on the same tick"
	)
	_expect(
		not bool(runtime.get_reverb_fx_snapshot().get("active", true)),
		"the reverb fx snapshot should report inactive after expiry"
	)
	fake_host.free()


# 폐기된 선 이펙트가 돌아오지 않도록: 잔향 상태·호스트에는 draw_arc / draw_line /
# draw_polyline / draw_colored_polygon / draw_circle 호출이 없어야 한다.
func _verify_no_immediate_mode_strokes_remain() -> void:
	for path: String in [
		"res://scripts/characters/perk_fusion_reverb_vfx_state.gd",
		"res://scripts/characters/perk_fusion_reverb_fx_host.gd",
	]:
		var source := FileAccess.get_file_as_string(path)
		for banned: String in ["draw_arc(", "draw_line(", "draw_polyline(", "draw_colored_polygon(", "draw_circle("]:
			_expect(
				not source.contains("canvas.%s" % banned),
				"%s must not stroke outlines or rays with %s" % [path, banned]
			)
		_expect(source.contains("draw_primitive("), "%s should submit its quads through draw_primitive (GRT-066)" % path)
	var shader_source := FileAccess.get_file_as_string("res://shaders/perk_fusion_reverb_wave.gdshader")
	_expect(shader_source.contains("blend_add"), "the reverb wave shader must be an ADD layer")
	_expect(
		not shader_source.contains("* alpha,") and not shader_source.contains("*= alpha"),
		"the ADD shader must not premultiply rgb by alpha (GRT-065)"
	)


# 역방향 RED: 셰이더 로드를 강제로 실패시키면 모듈러 경로가 준비 안 됨으로
# 떨어지고 호스트는 아무것도 켜지 않는다.
func _verify_reverse_leg_reds_without_resources() -> void:
	OS.set_environment(ReverbFxHost.FORCE_SHADER_LOAD_FAILURE_ENV, "1")
	ReverbFxHost.reset_prewarm_for_test()
	var host: Control = ReverbFxHost.new()
	get_root().add_child(host)
	host.prewarm_node_pipeline()
	_expect(
		not bool(host.is_modular_route_ready()),
		"a failed shader load must report the modular route as not ready"
	)
	host.sync_state(_reverb_state(true, 1, 0.9, 1), true)
	var status: Dictionary = host.get_pipeline_status()
	_expect(
		not bool(status.get("visible", true)),
		"a broken modular route must leave the host hidden instead of half rendering"
	)
	_expect(
		not bool(status.get("trail_emitting", true)),
		"a broken modular route must not emit particles"
	)
	host.queue_free()
	await process_frame
	OS.set_environment(ReverbFxHost.FORCE_SHADER_LOAD_FAILURE_ENV, "")
	ReverbFxHost.reset_prewarm_for_test()
	var repaired: Control = ReverbFxHost.new()
	get_root().add_child(repaired)
	repaired.prewarm_node_pipeline()
	_expect(
		bool(repaired.is_modular_route_ready()),
		"clearing the forced failure should restore the modular route"
	)
	repaired.queue_free()
	await process_frame


func _reverb_state(active: bool, trigger_serial: int, flash_ratio: float, echo_count: int) -> Dictionary:
	var echoes: Array = []
	for index in range(echo_count):
		echoes.append({
			"id": index + 1,
			"center": Vector2(160.0 + float(index) * 14.0, 700.0),
			"size": Vector2(155.0, 50.0),
			"direction": Vector2.RIGHT,
			"age_sec": 0.05 * float(index + 1),
		})
	return {
		"active": active,
		"screen_pos": Vector2(380.0, 700.0),
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"shake_offset": Vector2.ZERO,
		"player_center": Vector2(380.0, 700.0),
		"player_size": Vector2(155.0, 50.0),
		"move_direction": Vector2.RIGHT,
		"move_ratio": 0.5,
		"phase_sec": 0.4,
		"flash_ratio": flash_ratio,
		"remaining_sec": 2.4,
		"intensity": 1.0,
		"trigger_serial": trigger_serial,
		"echoes": echoes,
		"echo_lifetime_sec": 0.44,
		"static_lod": false,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
