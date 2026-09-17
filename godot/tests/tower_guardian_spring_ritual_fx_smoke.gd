extends SceneTree

# CF (피드백22 잔여 FB7-A 손바닥 · FB7-E2 영혼소환술 수락).
# 수호의 샘터 의식 연출이 사용자가 지정한 4종 조합을 실제로 갖췄는지 봉인한다.
#   1. 절차 베이크 텍스처 조각  2. 전용 .gdshader  3. GPUParticles2D  4. Tween
# 시간 축(3.4+0.4 / 3.0)은 승인된 값이므로 바뀌지 않았음도 함께 봉인한다.

const PresentationState := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_state.gd"
)
const FxTextureCache := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_fx_texture_cache.gd"
)
const RitualFxHost := preload(
	"res://scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd"
)
const FlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const ScriptInstanceCache := preload("res://scripts/resources/script_instance_cache.gd")

const HOST_SOURCE_PATH := (
	"res://scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd"
)
const STATE_SOURCE_PATH := (
	"res://scripts/tower_ascent/tower_guardian_spring_presentation_state.gd"
)
const RENDERER_SOURCE_PATH := (
	"res://scripts/tower_ascent/tower_guardian_spring_renderer.gd"
)
const FLOW_STATE_SOURCE_PATH := (
	"res://scripts/tower_ascent/tower_ascent_flow_state.gd"
)
const PSO_SOURCE_PATH := "res://scripts/core/battle_pso_prewarmer.gd"
const JADE_VEIL_SHADER_PATH := "res://shaders/tower_spring_jade_veil.gdshader"
const SOUL_CURRENT_SHADER_PATH := "res://shaders/tower_spring_soul_current.gdshader"

const VIEW_SIZE := Vector2(760.0, 750.0)
const ACQUISITION_TARGET := Vector2(380.0, 690.0)

var _failures: Array[String] = []
var _assertion_count := 0


class DrawHarness:
	extends Node2D

	var renderer: Object = null
	var presentation: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		draw_count += 1
		if renderer == null:
			return
		renderer.call("_draw_guardian_spring_ritual", self, presentation, {})


class ExitHarness:
	extends DrawHarness

	var cache := ScriptInstanceCache.new()
	var host_ref: WeakRef
	var state_ref: WeakRef
	var receipt: Dictionary = {}

	func _exit_tree() -> void:
		# Same lifetime boundary as battle_scene_teardown_lifecycle.exit_tree:
		# the last presentation reference disappears while the parent is busy.
		cache.clear_all()
		receipt["owner_released"] = state_ref.get_ref() == null
		var host: Node = host_ref.get_ref() as Node
		receipt["alive_during_exit"] = is_instance_valid(host)
		receipt["queued_during_exit"] = is_instance_valid(host) and host.is_queued_for_deletion()
		if is_instance_valid(host):
			receipt["inactive_during_exit"] = not bool(host.get_pipeline_status().get("active", true))
			receipt["hidden_during_exit"] = not host.visible


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_procedural_piece_bake()
	_verify_dedicated_shader_files()
	_verify_state_owns_host_before_any_draw()
	_verify_approved_durations_unchanged()
	_verify_source_wiring_and_prewarm_ownership()
	await _verify_ritual_layers_across_phases()
	await _verify_cleanup_and_reverse_red()
	await _verify_owner_release_during_scene_exit()
	# A fresh palm must still finish after the outgoing scene has been retired.
	await _verify_ritual_layers_across_phases()
	if _assertion_count < 60:
		_failures.append(
			"seal is vacuous: only %d assertions executed" % _assertion_count
		)
	if _failures.is_empty():
		print("tower_guardian_spring_ritual_fx_smoke: ok (%d assertions)" % _assertion_count)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# ---------------------------------------------------------------------------
# 1. 절차 베이크 조각
# ---------------------------------------------------------------------------

func _verify_procedural_piece_bake() -> void:
	FxTextureCache.reset_for_test()
	_expect(not FxTextureCache.is_prewarmed(), "cache starts cold for this run")
	_expect(
		FxTextureCache.get_texture("jade_veil") == null,
		"GRT-003 RED: a cold cache read must not bake on the miss path"
	)
	var steps := 0
	while not FxTextureCache.prewarm_step():
		steps += 1
		_expect(steps <= 32, "prewarm ladder terminates")
		if steps > 32:
			break
	_expect(
		steps == FxTextureCache.PIECE_ROLES.size(),
		"prewarm ladder bakes exactly one piece per step (%d)" % steps
	)
	_expect(FxTextureCache.is_prewarmed(), "ladder completes the cache")
	_expect(
		FxTextureCache.get_piece_count() == 7,
		"seven procedural fragments are baked"
	)
	# 조각 크기 계약.
	var expected_sizes := {
		"jade_veil": Vector2i(128, 128),
		"lotus_seal": Vector2i(128, 128),
		"water_band": Vector2i(128, 48),
		"ripple_ring": Vector2i(160, 160),
		"soul_mote": Vector2i(32, 32),
		"spirit_wisp": Vector2i(32, 48),
		"jade_shard": Vector2i(48, 48),
	}
	# ADD 겹은 가운데가 차 있어야 어두운 샘터 배경 위에서 빛이 된다(GRT-047).
	var expected_center_alpha := {
		"jade_veil": 0.60,
		"lotus_seal": 0.45,
		"water_band": 0.30,
		"ripple_ring": 0.15,
		"soul_mote": 0.80,
		"spirit_wisp": 0.30,
		"jade_shard": 0.55,
	}
	for role in FxTextureCache.PIECE_ROLES:
		var texture: Texture2D = FxTextureCache.get_texture(role)
		_expect(texture != null, "%s fragment is baked" % role)
		if texture == null:
			continue
		_expect(
			Vector2i(texture.get_size()) == expected_sizes.get(role, Vector2i.ZERO),
			"%s fragment keeps its declared grid" % role
		)
		# 더미 렌더러를 거치지 않고 같은 빌더로 다시 구운 Image 를 읽는다.
		var image: Image = FxTextureCache.build_image_for_test(role)
		_expect(image != null and not image.is_empty(), "%s fragment rebakes for pixel review" % role)
		if image == null or image.is_empty():
			continue
		_expect(
			Vector2i(texture.get_size()) == image.get_size(),
			"%s cached texture and rebaked image share one grid" % role
		)
		_expect(
			image.get_pixel(0, 0).a < 0.02,
			"%s fragment keeps a transparent outer corner (no square edge)" % role
		)
		var center := image.get_pixel(
			int(image.get_width() * 0.5),
			int(image.get_height() * 0.5)
		)
		_expect(
			center.a >= float(expected_center_alpha.get(role, 0.0)),
			"%s fragment supplies a filled luminous center for ADD" % role
		)
		_expect(
			maxf(maxf(center.r, center.g), center.b) > 0.30,
			"%s fragment bakes bright RGB, not a dark plate" % role
		)
	_expect(
		FxTextureCache.total_baked_pixels() <= 96000,
		"procedural bake budget stays under the Poungui-class ceiling"
	)


# ---------------------------------------------------------------------------
# 2. 전용 셰이더
# ---------------------------------------------------------------------------

func _verify_dedicated_shader_files() -> void:
	for path in [JADE_VEIL_SHADER_PATH, SOUL_CURRENT_SHADER_PATH]:
		_expect(FileAccess.file_exists(path), "%s exists" % path)
		var source := _read_text(path)
		_expect(source.find("shader_type canvas_item") >= 0, "%s is a canvas shader" % path)
		_expect(source.find("render_mode blend_add") >= 0, "%s is additive" % path)
		_expect(source.find("uniform float elapsed") >= 0, "%s takes a runtime clock" % path)
		_expect(source.find("uniform float envelope") >= 0, "%s takes a tween envelope" % path)
		_expect(
			ResourceLoader.exists(path, "Shader"),
			"%s resolves as a Shader resource" % path
		)
	var veil_source := _read_text(JADE_VEIL_SHADER_PATH)
	_expect(
		veil_source.find("core_clear_strength") >= 0,
		"jade veil can clear its core so the risen icon stays readable"
	)
	_expect(
		veil_source.find("float vnoise") >= 0,
		"jade veil warps its baked fragment instead of drawing an outline"
	)
	var current_source := _read_text(SOUL_CURRENT_SHADER_PATH)
	_expect(
		current_source.find("head_bias") >= 0,
		"soul current biases its leading edge for flow direction"
	)
	var pso_source := _read_text(PSO_SOURCE_PATH)
	for path in [JADE_VEIL_SHADER_PATH, SOUL_CURRENT_SHADER_PATH]:
		_expect(
			pso_source.find("\"%s\": \"battle_pso.step30\"" % path) >= 0,
			"%s names a real PSO prewarm owner" % path
		)
	_expect(
		pso_source.find("_prewarm_tower_guardian_spring_ritual_shader_states") >= 0,
		"the PSO prewarmer owns a real spring ritual shader step"
	)


# ---------------------------------------------------------------------------
# 3. 호스트 생성 소유자 (GRT-063)
# ---------------------------------------------------------------------------

func _verify_state_owns_host_before_any_draw() -> void:
	var state: Object = PresentationState.new()
	# GRT-063 은 "호출자 0 이면 영영 null" 이 함정이다. 그래서 생성 소유자가
	# 실제로 도는지를 본다: 프리웜 전에는 null, 프리웜 뒤에는 존재.
	_expect(
		state.get_ritual_fx_host() == null,
		"an un-prewarmed state allocates no node (no engine-exit leak)"
	)
	state.prewarm_ritual_fx()
	var host: Node2D = state.get_ritual_fx_host()
	_expect(
		host != null,
		"GRT-063: the tower-entry prewarm is a real creation owner for the FX host"
	)
	if host == null:
		return
	_expect(
		host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"GRT-039: the overlay host disables physics interpolation at creation"
	)
	_expect(not host.visible, "a freshly prewarmed host stays hidden until a ritual")
	_expect(
		host.get_parent() != null,
		"the prewarmed host is owned by the tree, not only by its RefCounted owner"
	)
	var status: Dictionary = state.get_ritual_fx_status()
	_expect(bool(status.get("host_present", false)), "prewarm keeps the same host")
	_expect(bool(status.get("children_built", false)), "prewarm builds the node layers")
	_expect(
		not bool(status.get("build_failed", true)),
		"the prewarm ladder completed without giving up"
	)
	_expect(bool(status.get("route_ready", false)), "prewarm completes the route")
	_expect(
		str(status.get("shader_load_route", "")) == "dynamic_resource",
		"both spring shaders load through the real resource route"
	)
	_expect(
		int(status.get("shader_material_count", 0)) == 11,
		"eleven shader materials cover ritual pieces and the prebuilt prayer portrait/veil/halo"
	)
	_expect(
		int(status.get("particle_layer_count", 0)) == 4,
		"four GPUParticles2D layers cover ambient, rise, converge and burst"
	)
	_expect(
		int(status.get("current_layer_count", 0)) == 4
		and int(status.get("ripple_layer_count", 0)) == 2,
		"the current and ripple layer counts are the declared ones"
	)
	_expect(
		int(status.get("texture_piece_count", 0)) == 7,
		"the host consumes all seven baked fragments"
	)
	for child in host.get_children():
		if child is GPUParticles2D:
			var particles := child as GPUParticles2D
			_expect(
				particles.texture != null,
				"%s uses a baked fragment, not an untextured point" % particles.name
			)
			_expect(
				particles.process_material is ParticleProcessMaterial,
				"%s owns a real process material" % particles.name
			)
			var canvas_material := particles.material as ShaderMaterial
			_expect(
				canvas_material != null
				and canvas_material.shader != null
				and canvas_material.shader.code.contains("render_mode blend_add")
				and canvas_material.shader.code.contains("exclusion_rect_px"),
				"%s composites additively with confirmation clipping" % particles.name
			)
		elif child is Sprite2D:
			var sprite := child as Sprite2D
			_expect(
				sprite.material is ShaderMaterial,
				"%s is driven by a dedicated shader" % sprite.name
			)
	# 소유자와 같은 계약: 뗀 다음 바깥에서 해제한다.
	# 사다리 상한 실증: 이미 완성된 호스트는 한 스텝 안에 끝난다.
	var extra_steps := 0
	while not host.prewarm_step():
		extra_steps += 1
		if extra_steps > RitualFxHost.PREWARM_STEP_LIMIT:
			break
	_expect(
		extra_steps == 0,
		"a completed ladder reports done immediately instead of rebuilding"
	)
	# 소유자와 같은 계약: 뗀 다음 바깥에서 해제한다.
	host.detach_from_parent()
	host.free()


# ---------------------------------------------------------------------------
# 4. 승인된 시간 축 (바꾸지 않는다)
# ---------------------------------------------------------------------------

func _verify_approved_durations_unchanged() -> void:
	_expect(
		is_equal_approx(PresentationState.PALM_ASCEND_DURATION_SEC, 3.4),
		"palm ascend stays 3.4s"
	)
	_expect(
		is_equal_approx(PresentationState.PALM_REVEAL_DURATION_SEC, 0.4),
		"palm reveal stays 0.4s"
	)
	_expect(
		is_equal_approx(
			PresentationState.PALM_ASCEND_DURATION_SEC
			+ PresentationState.PALM_REVEAL_DURATION_SEC,
			3.8
		),
		"the accepted 3.8s palm window is unchanged"
	)
	_expect(
		is_equal_approx(PresentationState.PALM_ABSORB_DURATION_SEC, 3.0),
		"soul-summon acceptance stays 3.0s"
	)


# ---------------------------------------------------------------------------
# 5. 배선 · 프리웜 소유권 (소스 봉인)
# ---------------------------------------------------------------------------

func _verify_source_wiring_and_prewarm_ownership() -> void:
	var renderer_source := _read_text(RENDERER_SOURCE_PATH)
	var ritual_start := renderer_source.find("func _draw_guardian_spring_ritual(")
	var ritual_end := renderer_source.find("func _draw_guardian_spring_capsules(", ritual_start)
	_expect(ritual_start >= 0 and ritual_end > ritual_start, "ritual renderer slice exists")
	var ritual_source := renderer_source.substr(ritual_start, ritual_end - ritual_start)
	_expect(
		ritual_source.find("_sync_guardian_spring_ritual_fx(canvas, presentation, center)") >= 0,
		"the production ritual draw syncs the procedural FX host every frame"
	)
	_expect(
		ritual_source.find("draw_arc") < 0 and ritual_source.find("draw_polyline") < 0,
		"the ritual keeps the no cheap stroke contract"
	)
	_expect(
		ritual_source.find("for point_index in range(8)") >= 0,
		"the existing deterministic light points survive the FX addition"
	)
	_expect(
		renderer_source.find("func _sync_guardian_spring_ritual_fx(") >= 0,
		"the renderer owns the host attach and sync helper"
	)
	var state_source := _read_text(STATE_SOURCE_PATH)
	_expect(
		state_source.find("_ritual_fx_host = RitualFxHost.new()") >= 0,
		"the presentation state is the real creation owner of the host"
	)
	_expect(
		state_source.find("func _ensure_ritual_fx_host()") >= 0
		and state_source.find("_ensure_ritual_fx_host().prewarm_pipeline()") >= 0,
		"the tower-entry prewarm is the path that actually creates the node"
	)
	_expect(
		state_source.find("NOTIFICATION_PREDELETE") >= 0,
		"the RefCounted owner frees its Node host on predelete"
	)
	_expect(
		state_source.count("_reset_ritual_fx()") >= 4,
		"close, decline and completion paths all reset the retained host"
	)
	_expect(
		state_source.find("RandomNumberGenerator") < 0
		and state_source.find("randf") < 0
		and state_source.find("randi") < 0,
		"the presentation state still cannot advance gameplay RNG"
	)
	var host_source := _read_text(HOST_SOURCE_PATH)
	_expect(
		host_source.find("RandomNumberGenerator") < 0
		and host_source.find("randf") < 0
		and host_source.find("randi") < 0,
		"the FX host consumes no authoritative RNG"
	)
	_expect(
		host_source.find("func _draw(") < 0
		and host_source.find("func _process(") < 0
		and host_source.find("func _physics_process(") < 0,
		"the FX host allocates nothing from a per-frame engine callback"
	)
	_expect(
		host_source.find("PHYSICS_INTERPOLATION_MODE_OFF") >= 0,
		"GRT-039 mitigation stays in the host source"
	)
	# 사다리가 상한 없이 돌면 조각이 하나만 빠져도 타워 진입이 영원히 멈춘다.
	_expect(
		host_source.find("while not prewarm_step()") < 0,
		"the prewarm ladder is never an unbounded while loop"
	)
	_expect(
		host_source.find("PREWARM_STEP_LIMIT") >= 0,
		"the prewarm ladder declares a hard step ceiling"
	)
	var cache_source := _read_text(
		"res://scripts/tower_ascent/tower_guardian_spring_fx_texture_cache.gd"
	)
	_expect(
		cache_source.find("while not prewarm_step()") < 0,
		"the fragment bake ladder is bounded too"
	)
	_expect(
		state_source.find("while not prewarm_ritual_fx_step()") < 0,
		"the owner does not reintroduce an unbounded prewarm loop"
	)
	_expect(
		host_source.find("\tfree()") < 0,
		"the host never frees itself from inside its own method (locked-object leak)"
	)
	_expect(
		state_source.find("_ritual_fx_host.free()") >= 0,
		"the RefCounted owner frees the retained node from outside it"
	)
	var flow_state_source := _read_text(FLOW_STATE_SOURCE_PATH)
	_expect(
		flow_state_source.find("prewarm_guardian_spring_ritual_fx") >= 0,
		"tower stage entry owns the procedural FX prewarm"
	)
	var map_source := _read_text(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	)
	_expect(
		map_source.find("prewarm_guardian_spring_presentation_assets") >= 0,
		"the stage-entry prewarm caller is unchanged"
	)


# ---------------------------------------------------------------------------
# 6. 위상별 겹 구동 (생산 드로우 경로)
# ---------------------------------------------------------------------------

func _verify_ritual_layers_across_phases() -> void:
	var state: Object = PresentationState.new()
	state.prewarm_ritual_fx()
	state.configure(true, ACQUISITION_TARGET)
	_expect(bool(state.reveal_menu()), "statue reveals the menu")
	_expect(
		bool(state.begin_ritual(_palm_action())),
		"palm action starts the ritual"
	)
	var host: Node2D = state.get_ritual_fx_host()
	var harness := DrawHarness.new()
	harness.renderer = FlowRenderer.new()
	root.add_child(harness)

	# ASCEND: 첫 프레임은 아직 트리 밖이므로 값이 즉시 확정된다.
	await _step(harness, state, 0.0)
	var status: Dictionary = host.get_pipeline_status()
	_expect(harness.draw_count > 0, "the production ritual draw ran")
	_expect(bool(status.get("active", false)), "the host activates on the first ritual frame")
	_expect(
		host.get_parent() == harness,
		"the host is reparented onto the real drawing canvas"
	)
	_expect(bool(status.get("visible", false)), "the host becomes visible during the ritual")
	_expect(str(status.get("phase", "")) == "ascend", "the host tracks the ascend phase")
	_expect(float(status.get("envelope", 0.0)) > 0.0, "the envelope opens on the ritual")
	_expect(bool(status.get("ambient_emitting", false)), "ambient soul motes emit")
	_expect(bool(status.get("rise_emitting", false)), "rising spirit wisps emit")
	_expect(
		int(status.get("burst_fire_count", -1)) == 0,
		"the burst layer does not fire during the rise"
	)

	# ASCEND 3.4초 소진 -> REVEAL.
	await _step(harness, state, 3.5)
	status = host.get_pipeline_status()
	_expect(str(status.get("phase", "")) == "reveal", "the host follows into reveal")
	_expect(
		int(status.get("burst_fire_count", 0)) == 1,
		"reveal fires the jade burst exactly once"
	)
	_expect(
		bool(status.get("tween_active", false)),
		"reveal drives a real Tween envelope while the host is in the tree"
	)

	# REVEAL 0.4초 소진 -> CONFIRM (사용자 입력 대기).
	await _step(harness, state, 0.45)
	status = host.get_pipeline_status()
	_expect(str(status.get("phase", "")) == "confirm", "the host holds at confirmation")
	_expect(
		not bool(status.get("rise_emitting", true)),
		"the hold frame stops the rising stream so waiting is not fatiguing"
	)
	_expect(
		not bool(status.get("converge_emitting", true)),
		"nothing converges before the player accepts"
	)

	# 수락 -> ABSORB (FB7-E2).
	_expect(bool(state.confirm_palm_absorption(true)), "acceptance starts absorption")
	await _step(harness, state, 0.0)
	status = host.get_pipeline_status()
	_expect(str(status.get("phase", "")) == "absorb", "acceptance moves the host into absorb")
	_expect(
		bool(status.get("converge_emitting", false)),
		"acceptance turns on the converging soul layer"
	)
	await _step(harness, state, 1.5)
	status = host.get_pipeline_status()
	_expect(float(status.get("surge", 0.0)) > 0.0, "absorption keeps the surge alive")

	# ABSORB 3.0초 소진 -> IMPACT.
	await _step(harness, state, 1.6)
	status = host.get_pipeline_status()
	_expect(str(status.get("phase", "")) == "impact", "absorption lands on impact")
	_expect(
		int(status.get("burst_fire_count", 0)) == 2,
		"impact fires the second and last burst"
	)

	# IMPACT 종료 -> 의식 완료, 호스트 정리.
	await _step(harness, state, 0.45)
	var completed: Dictionary = state.take_completed_action()
	_expect(
		str(completed.get("id", "")) == "guardian_spring:palm",
		"the palm transaction still dispatches after impact"
	)
	status = host.get_pipeline_status()
	_expect(
		not bool(status.get("active", true)) and not bool(status.get("visible", true)),
		"completing the ritual retires the retained host"
	)
	_expect(
		int(status.get("reset_count", 0)) >= 1,
		"completion is a real cleanup path, not a silent no-op"
	)
	harness.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 7. 정리 경로 · 역방향 RED
# ---------------------------------------------------------------------------

func _verify_cleanup_and_reverse_red() -> void:
	# 취소(수락 거부) 경로.
	var state: Object = PresentationState.new()
	state.prewarm_ritual_fx()
	state.configure(true, ACQUISITION_TARGET)
	state.reveal_menu()
	state.begin_ritual(_palm_action())
	var host: Node2D = state.get_ritual_fx_host()
	var harness := DrawHarness.new()
	harness.renderer = FlowRenderer.new()
	root.add_child(harness)
	await _step(harness, state, 3.9)
	_expect(
		str(host.get_pipeline_status().get("phase", "")) == "confirm",
		"the decline fixture reaches confirmation"
	)
	_expect(bool(state.confirm_palm_absorption(false)), "declining returns to the menu")
	_expect(
		not bool(host.get_pipeline_status().get("active", true)),
		"declining retires the retained host"
	)

	# 강제 종료(모달 닫기 / 스테이지 전환) 경로.
	state.begin_ritual(_palm_action())
	await _step(harness, state, 0.2)
	_expect(
		bool(host.get_pipeline_status().get("active", false)),
		"a second ritual re-activates the same retained host"
	)
	state.close_scene()
	var closed_status: Dictionary = host.get_pipeline_status()
	_expect(
		not bool(closed_status.get("active", true))
		and not bool(closed_status.get("visible", true)),
		"close_scene retires the host even mid-ritual"
	)
	_expect(
		not bool(closed_status.get("ambient_emitting", true))
		and not bool(closed_status.get("rise_emitting", true))
		and not bool(closed_status.get("converge_emitting", true)),
		"close_scene stops every particle layer"
	)
	_expect(
		not bool(closed_status.get("tween_active", true)),
		"close_scene kills every running tween"
	)

	# RED 1: 위상이 의식이 아니면 호스트는 아무것도 켜지 않는다.
	_expect(
		not bool(host.call("sync_ritual", {"phase": "menu"})),
		"RED: a menu frame cannot activate the ritual FX host"
	)
	_expect(
		not host.visible,
		"RED: a menu frame leaves the host hidden"
	)

	# RED 2: 리소스 경로가 끊기면 조용히 그리는 대신 라우트가 닫힌다.
	state.begin_ritual(_palm_action())
	host.set_force_resource_failure_for_tests(true)
	_expect(
		not bool(host.is_route_ready()),
		"RED: a broken resource route reports not ready"
	)
	_expect(
		not bool(host.call("sync_ritual", {
			"phase": "ascend",
			"operation": "palm",
			"phase_progress": 0.2,
			"ritual_elapsed_sec": 0.2,
			"content_scale": 1.0,
			"center": Vector2(380.0, 320.0),
			"acquisition_target_pos": ACQUISITION_TARGET,
		})),
		"RED: a broken resource route refuses the ritual sync instead of drawing nothing"
	)
	_expect(not host.visible, "RED: a broken route leaves the host hidden")
	host.set_force_resource_failure_for_tests(false)
	state.close_scene()
	harness.queue_free()
	await process_frame


# ---------------------------------------------------------------------------

func _verify_owner_release_during_scene_exit() -> void:
	for mode in ["attached", "prewarm_only", "pending_binding"]:
		var outgoing := Node2D.new()
		var harness := ExitHarness.new()
		harness.renderer = FlowRenderer.new()
		root.add_child(outgoing)
		outgoing.add_child(harness)
		var state: Object = PresentationState.new()
		state.prewarm_ritual_fx()
		state.configure(true, ACQUISITION_TARGET)
		state.reveal_menu()
		state.begin_ritual(_palm_action())
		var host: Node2D = state.get_ritual_fx_host()
		var host_ref: WeakRef = weakref(host)
		var receipt: Dictionary = {}
		harness.host_ref = host_ref
		harness.state_ref = weakref(state)
		harness.receipt = receipt
		harness.cache.instance_cache["spring"] = state
		if mode == "attached":
			# Keep the last strong state reference here, not in an awaited helper.
			state.advance(0.2)
			harness.presentation = state.build_visual_model([], VIEW_SIZE)
			harness.queue_redraw()
			await process_frame
			await process_frame
			_expect(host.get_parent() == harness, "exit fixture uses the production ritual canvas binding")
			_expect(bool(host.get_pipeline_status().get("active", false)), "exit fixture starts with active palm FX")
		elif mode == "pending_binding":
			host.sync_on_canvas(harness, {"phase": "ascend", "operation": "palm", "center": Vector2(380, 320)})
		state = null
		# Scene changes remove the outgoing scene before its eventual free.
		root.remove_child(outgoing)
		_expect(bool(receipt.get("owner_released", false)), "%s: registry clear releases the last presentation reference" % mode)
		_expect(bool(receipt.get("alive_during_exit", false)), "%s: no immediate free during parent exit" % mode)
		_expect(bool(receipt.get("queued_during_exit", false)), "%s: attached host deletion is deferred" % mode)
		_expect(bool(receipt.get("inactive_during_exit", false)), "%s: effects stop before deferred deletion" % mode)
		_expect(bool(receipt.get("hidden_during_exit", false)), "%s: no outgoing frame remains visible" % mode)
		outgoing.queue_free()
		await process_frame
		await process_frame
		_expect(host_ref.get_ref() == null, "%s: host is freed after the scene transition" % mode)
	# A prewarmed host detached before owner release must also be reclaimed.
	var detached_state: Object = PresentationState.new()
	detached_state.prewarm_ritual_fx()
	var detached_host: Node2D = detached_state.get_ritual_fx_host()
	detached_host.detach_from_parent()
	var detached_ref: WeakRef = weakref(detached_host)
	detached_state = null
	_expect(detached_ref.get_ref() == null, "detached prewarm host is freed without leaking")
	print("guardian_spring_scene_exit: attached/prewarm/pending/detached checked")


func _step(harness: DrawHarness, state: Object, delta: float) -> void:
	if delta > 0.0:
		state.advance(delta)
	harness.presentation = state.build_visual_model([], VIEW_SIZE)
	harness.queue_redraw()
	await process_frame
	await process_frame


func _palm_action() -> Dictionary:
	return {
		"id": "guardian_spring:palm",
		"label": "손바닥을 대본다",
		"enabled": true,
		"payload": {"operation": "palm", "cost": 0},
	}


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, message: String) -> void:
	_assertion_count += 1
	if not condition:
		_failures.append(message)
