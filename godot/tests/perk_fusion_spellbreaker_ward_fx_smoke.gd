extends SceneTree

# 파법호신결 결계 마법진 절차 FX 씰(피드백22 CB).
#
# 봉인 대상
#   - 조각 베이크 사다리(로딩 스텝 하나당 조각 하나)와 GRT-003 캐시-조회-전용 계약
#   - ADD 조각의 밝은 코어(GRT-047) / 회전 쿼드용 투명 모서리
#   - 즉시모드 드로 경로가 baked_fragments 를 타는지(폴백은 프리웜 없을 때만)
#   - 분리형 호스트: 셰이더 + 파티클 2겹 + 트윈, 물리 보간 OFF(GRT-039)
#   - 가시성 게이트 밖 매 프레임 동기화(꺼지는 프레임에도 호스트가 호출을 받는다)
#   - 득점/라운드 리셋 정리 경로가 호스트를 직접 끈다(GRT-063 계열 사고 방지)
#   - 역방향: 조각/셰이더가 없으면 모듈러 경로가 스스로 RED 를 낸다

const WardTextureCache := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_texture_cache.gd"
)
const WardFxHost := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_fx_host.gd"
)
const SpellbreakerGuardState := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_guard_state.gd"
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
const EmberTextureCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

const ADD_PIECES: Array[String] = ["sigil_disc", "rune_plate", "halo", "shard", "beam"]

var _failures: Array[String] = []


class FakeWardHost:
	extends Node
	var sync_calls := 0
	var last_active := false
	var last_state: Dictionary = {}
	var reset_calls := 0

	func sync_state(state: Dictionary, active: bool) -> void:
		sync_calls += 1
		last_active = active
		last_state = state.duplicate(true)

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

	func get_perk_fusion_spellbreaker_ward_fx_host() -> Object:
		return host

	func get_perk_fusion_spellbreaker_ward_fx_snapshot() -> Dictionary:
		return snapshot


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_bake_ladder_and_cache_contract()
	_verify_piece_pixels()
	_verify_visual_route_switches_on_prewarm()
	await _verify_host_pipeline_and_cleanup()
	_verify_ungated_sync_reaches_the_host_when_the_ward_is_closed()
	_verify_real_boot_step_binds_the_ward_host()
	_verify_screen_state_mapping()
	_verify_round_cleanup_resets_the_bound_host()
	await _verify_reverse_leg_reds_without_resources()
	if _failures.is_empty():
		print("perk_fusion_spellbreaker_ward_fx_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


# 프리웜 전에는 조회가 null 이어야 한다(미스 시 굽지 않는다 — GRT-003).
# 사다리는 조각 하나당 한 스텝만 굽는다.
func _verify_bake_ladder_and_cache_contract() -> void:
	WardTextureCache.reset_for_test()
	_expect(
		WardTextureCache.get_texture("sigil_disc") == null,
		"a cache miss must never bake on the draw path"
	)
	_expect(not WardTextureCache.is_prewarmed(), "reset_for_test should clear the prewarm flag")
	var steps := 0
	var slowest_ms := 0
	var piece_ms: Array[String] = []
	while steps < 128:
		var started := Time.get_ticks_msec()
		var done: bool = WardTextureCache.prewarm_step()
		var elapsed := Time.get_ticks_msec() - started
		if done:
			break
		steps += 1
		slowest_ms = maxi(slowest_ms, elapsed)
		piece_ms.append("%d:%dms" % [steps, elapsed])
		await process_frame
	print("perk_fusion_spellbreaker_ward_fx_smoke: bake steps %s" % ", ".join(piece_ms))
	_expect(
		steps == WardTextureCache.expected_prewarm_steps(),
		"the ladder should take its declared row-band step count (%d steps, expected %d)" % [
			steps,
			WardTextureCache.expected_prewarm_steps(),
		]
	)
	# 로딩 페이싱: 한 스텝이 프레임을 통째로 잡아먹으면 조각을 쪼갠 의미가 없다.
	_expect(
		slowest_ms <= 220,
		"no single bake step may stall the loading frame (slowest %dms)" % slowest_ms
	)
	_expect(WardTextureCache.is_prewarmed(), "the ladder should finish prewarmed")
	for role: String in WardTextureCache.PIECE_ROLES:
		_expect(
			WardTextureCache.get_texture(role) is Texture2D,
			"piece %s should be baked after the ladder" % role
		)


# ADD 조각은 가운데가 찬 밝은 RGB 여야 하고(GRT-047), 모든 조각은 회전 쿼드에서
# 사각 테두리가 드러나지 않도록 모서리 알파가 0 이어야 한다.
func _verify_piece_pixels() -> void:
	for role: String in ADD_PIECES:
		var texture: Texture2D = WardTextureCache.get_texture(role)
		if texture == null:
			_failures.append("piece %s missing for pixel inspection" % role)
			continue
		var image: Image = texture.get_image()
		var width := image.get_width()
		var height := image.get_height()
		var center := image.get_pixel(width / 2, height / 2)
		var luma := maxf(center.r, maxf(center.g, center.b)) * center.a
		_expect(
			luma > 0.35,
			"ADD piece %s needs a filled bright core, measured %.3f" % [role, luma]
		)
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(width - 1, 0),
			Vector2i(0, height - 1),
			Vector2i(width - 1, height - 1),
		]:
			_expect(
				image.get_pixel(corner.x, corner.y).a <= 0.02,
				"piece %s corner %s must stay transparent for rotated quads" % [role, str(corner)]
			)
	var talisman: Texture2D = WardTextureCache.get_texture("talisman")
	if talisman != null:
		var paper: Color = talisman.get_image().get_pixel(
			talisman.get_width() / 2,
			int(float(talisman.get_height()) * 0.62)
		)
		_expect(
			paper.a > 0.5 and paper.r > 0.45,
			"the talisman piece should bake real hanji paper colour, got %s" % str(paper)
		)


func _verify_visual_route_switches_on_prewarm() -> void:
	var state := SpellbreakerGuardState.new()
	_expect(
		state.get_visual_route() == "baked_fragments",
		"a prewarmed cache should put the production draw on the baked-fragment route"
	)
	WardTextureCache.reset_for_test()
	_expect(
		state.get_visual_route() == "fallback_primitives",
		"an unprewarmed cache must fall back instead of drawing nothing"
	)
	_expect(
		str(state.get_snapshot().get("spellbreaker_guard_visual_route", "")) == "fallback_primitives",
		"the snapshot should publish the live visual route"
	)
	WardTextureCache.prewarm()
	_expect(
		state.get_visual_route() == "baked_fragments",
		"prewarm should restore the baked-fragment route"
	)


func _verify_host_pipeline_and_cleanup() -> void:
	WardFxHost.reset_prewarm_for_test()
	var host: Control = WardFxHost.new()
	get_root().add_child(host)
	host.prewarm_node_pipeline()
	var status: Dictionary = host.get_pipeline_status()
	_expect(bool(status.get("shader_ready", false)), "the ward shader resource should load")
	_expect(bool(status.get("children_built", false)), "the host should build its child pipeline")
	_expect(bool(status.get("bridge_is_child", false)), "the bridge node should be a child of the host")
	_expect(
		int(status.get("particle_layer_count", 0)) == 2,
		"the ward needs both particle layers (talisman motes + break shards)"
	)
	_expect(
		int(status.get("texture_pieces_ready", 0)) == int(status.get("texture_piece_total", -1)),
		"the host should see every baked piece"
	)
	_expect(
		bool(status.get("physics_interpolation_off", false)),
		"discrete reposition overlay hosts must disable physics interpolation (GRT-039)"
	)
	_expect(bool(status.get("modular_route_ready", false)), "the modular route should be ready")

	host.sync_state(_ward_state(true, 1, 0), true)
	await process_frame
	await process_frame
	var active_status: Dictionary = host.get_pipeline_status()
	_expect(bool(active_status.get("visible", false)), "an open ward should make the host visible")
	_expect(
		bool(active_status.get("talisman_emitting", false)),
		"an open ward should emit the talisman motes"
	)
	_expect(
		float(active_status.get("envelope", 0.0)) > 0.0,
		"the activation tween should raise the shader envelope"
	)

	host.sync_state(_ward_state(true, 1, 1), true)
	var parried_status: Dictionary = host.get_pipeline_status()
	_expect(
		float(parried_status.get("parry_flash", 0.0)) > 0.0,
		"a parry serial bump should light the break flash"
	)
	_expect(
		bool(parried_status.get("shard_emitting", false)),
		"a parry should fire the break shard burst"
	)
	_expect(
		float(parried_status.get("break_wave", 9.0)) < 1.0,
		"the break shock ring should start near the ward before expanding"
	)

	# 논리 가시성이 false 로 떨어져도 호스트는 남는다. 정리 경로가 끈다.
	host.reset_host()
	var reset_status: Dictionary = host.get_pipeline_status()
	_expect(not bool(reset_status.get("visible", true)), "reset_host should hide the ward host")
	_expect(
		not bool(reset_status.get("talisman_emitting", true))
		and not bool(reset_status.get("shard_emitting", true)),
		"reset_host should stop every particle layer"
	)
	_expect(
		is_zero_approx(float(reset_status.get("envelope", 1.0)))
		and is_zero_approx(float(reset_status.get("parry_flash", 1.0))),
		"reset_host should clear the shader envelopes"
	)
	host.queue_free()
	await process_frame


# 결계가 닫힌 프레임에도 드로어는 호스트에 도달해야 한다. 가시성 게이트 안으로
# 들어가면 마지막 프레임에 셰이더/파티클이 켜진 채 남는다.
func _verify_ungated_sync_reaches_the_host_when_the_ward_is_closed() -> void:
	var fake_host := FakeWardHost.new()
	var perk_state := FakeRuntimePerkState.new()
	perk_state.host = fake_host
	perk_state.snapshot = {
		"active": false,
		"visible_effects": false,
		"ward_center": Vector2(380.0, 700.0),
		"ward_radius": 74.0,
		"elapsed_seconds": 0.0,
		"spin": 0.0,
		"intensity": 1.0,
		"activation_serial": 3,
		"parry_serial": 2,
	}
	var registry := FakeRegistry.new()
	registry.runtime_perk_state = perk_state
	BattlePlayfieldSceneDrawer.sync_perk_fusion_spellbreaker_ward_fx(
		registry,
		{"game_offset": Vector2(20.0, 10.0), "game_size": Vector2(760.0, 750.0), "render_scale": 1.0},
		Vector2.ZERO
	)
	_expect(fake_host.sync_calls == 1, "the closed ward should still reach the host once per frame")
	_expect(
		not fake_host.last_active,
		"a closed ward must sync with active=false so the host can shut its layers down"
	)
	fake_host.free()


# 생산 부트 스텝이 실제로 결계 호스트를 만들어 배틀 씬에 붙이고 상태에 바인딩하는지.
# 가짜 호스트를 직접 바인딩하는 검증만 있으면 "생성 소유자가 아예 없는" 사고를
# 못 잡는다 — 호출자 0이면 호스트는 영영 null이고 셰이더·파티클 겹이 조용히 사라진다
# (GRT-063: 독안개·샘터 초상이 같은 계열이었다).
func _verify_real_boot_step_binds_the_ward_host() -> void:
	var controller := BattleBootResourcePrewarmController.new()
	var state := RuntimePerkState.new()
	var owner := Node.new()
	get_root().add_child(owner)
	var module_getter := func(key: String) -> Object:
		return state if key == "runtime_perk_state" else null
	var step_done := false
	# The shared boot step now prepares the Ember atlas in bounded row bands.
	# Keep the original allowance for all other owners and count the declared atlas ladder.
	for _step_index: int in range(64 + EmberTextureCache.expected_prewarm_steps()):
		if bool(controller.prewarm_runtime_perk_overlay_resources_step(owner, module_getter)):
			step_done = true
			break
	_expect(step_done, "the real boot step should finish its ward bake ladder")
	var host: Node = state.get_perk_fusion_spellbreaker_ward_fx_host()
	_expect(
		host != null and host.is_inside_tree() and host.get_parent() == owner,
		"boot prewarm must create and attach the ward host under the battle scene"
	)
	_expect(
		host != null and host.has_method("sync_state") and host.has_method("reset_host"),
		"the bound host should be the real ward FX host"
	)
	var attached_child_count := owner.get_child_count()
	controller.battle_runtime_perk_overlay_prewarmed = false
	controller.prewarm_runtime_perk_overlay_resources_step(owner, module_getter)
	_expect(
		owner.get_child_count() == attached_child_count,
		"re-running the boot step must not attach a duplicate ward host"
	)
	owner.free()


func _verify_screen_state_mapping() -> void:
	var mapped: Dictionary = BattlePlayfieldSceneDrawer.build_spellbreaker_ward_screen_state(
		{
			"active": true,
			"ward_center": Vector2(380.0, 700.0),
			"ward_radius": 74.0,
			"activation_serial": 2,
			"parry_serial": 1,
		},
		{
			"game_offset": Vector2(120.0, 30.0),
			"game_size": Vector2(760.0, 750.0),
			"render_scale": 1.5,
		},
		Vector2(4.0, -2.0)
	)
	_expect(
		(mapped.get("screen_pos", Vector2.ZERO) as Vector2).is_equal_approx(
			Vector2(120.0, 30.0) + (Vector2(380.0, 700.0) + Vector2(4.0, -2.0)) * 1.5
		),
		"the host must sit at offset + (ward center + shake) * render scale"
	)
	_expect(
		(mapped.get("clip_position", Vector2.ONE) as Vector2).is_equal_approx(Vector2(120.0, 30.0))
		and (mapped.get("clip_size", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(760.0, 750.0)),
		"the host clip must be the rendered full game canvas"
	)
	_expect(
		int(mapped.get("parry_serial", -1)) == 1 and int(mapped.get("activation_serial", -1)) == 2,
		"activation and parry serials should reach the host"
	)


# 득점·서브 대기·라운드 재시작·리셋·취소가 전부 지나는 라운드 정리 경로가
# 호스트를 직접 끈다.
func _verify_round_cleanup_resets_the_bound_host() -> void:
	var runtime := PerkFusionByproductRuntime.new()
	var fake_host := FakeWardHost.new()
	runtime.bind_spellbreaker_ward_fx_host(fake_host)
	runtime.try_activate_spellbreaker_guard(["spellbreaker_guard"], 0.0, Vector2(380.0, 700.0))
	_expect(runtime.is_spellbreaker_guard_active(), "the ward should be open before cleanup")
	runtime.reset_round()
	_expect(
		fake_host.reset_calls >= 1,
		"round cleanup must reset the bound ward host, not only the logical state"
	)
	var full_reset_host := FakeWardHost.new()
	runtime.bind_spellbreaker_ward_fx_host(full_reset_host)
	runtime.reset()
	_expect(full_reset_host.reset_calls >= 1, "a full reset must also reset the ward host")
	var snapshot: Dictionary = runtime.get_spellbreaker_ward_fx_snapshot()
	_expect(
		not bool(snapshot.get("active", true)),
		"the ward fx snapshot should report the closed ward after cleanup"
	)
	fake_host.free()
	full_reset_host.free()


# 역방향 RED: 셰이더 로드를 강제로 실패시키면 모듈러 경로가 준비 안 됨으로
# 떨어지고 호스트는 아무것도 켜지 않는다. 씰이 공허 GREEN 이 아님을 증명한다.
func _verify_reverse_leg_reds_without_resources() -> void:
	OS.set_environment(WardFxHost.FORCE_SHADER_LOAD_FAILURE_ENV, "1")
	WardFxHost.reset_prewarm_for_test()
	var host: Control = WardFxHost.new()
	get_root().add_child(host)
	host.prewarm_node_pipeline()
	_expect(
		not bool(host.is_modular_route_ready()),
		"a failed shader load must report the modular route as not ready"
	)
	host.sync_state(_ward_state(true, 1, 0), true)
	var status: Dictionary = host.get_pipeline_status()
	_expect(
		not bool(status.get("visible", true)),
		"a broken modular route must leave the host hidden instead of half rendering"
	)
	_expect(
		not bool(status.get("talisman_emitting", true)),
		"a broken modular route must not emit particles"
	)
	host.queue_free()
	await process_frame
	OS.set_environment(WardFxHost.FORCE_SHADER_LOAD_FAILURE_ENV, "")
	WardFxHost.reset_prewarm_for_test()
	var repaired: Control = WardFxHost.new()
	get_root().add_child(repaired)
	repaired.prewarm_node_pipeline()
	_expect(
		bool(repaired.is_modular_route_ready()),
		"clearing the forced failure should restore the modular route"
	)
	repaired.queue_free()
	await process_frame


func _ward_state(active: bool, activation_serial: int, parry_serial: int) -> Dictionary:
	return {
		"active": active,
		"screen_pos": Vector2(380.0, 700.0),
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"ward_radius": 74.0,
		"elapsed_seconds": 0.4,
		"spin": 0.2,
		"intensity": 1.0,
		"activation_serial": activation_serial,
		"parry_serial": parry_serial,
		"static_lod": false,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
