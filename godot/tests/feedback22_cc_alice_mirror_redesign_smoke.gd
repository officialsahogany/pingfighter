extends SceneTree

# 피드백22 CC — 옥토선자 경화수월 절차 FX 재설계 씰.
#
# 형제 씰(FB13-V2 모듈러 경로 / FB14-H2 정체성 정리 / H2 셰이더 폴백)은 그대로
# 두고, 이 배치가 새로 세운 계약만 잠근다.
#   1. 절차 조각 6종 + 셰이더 2종(필드/유리)이 프리웜 사다리에서만 만들어진다.
#   2. 겹 구성: 스프라이트 4 / 파티클 3(ADD 2 + MIX 1).
#   3. 좌표 계약(GRT-045): 호스트가 플레이필드 변환을 그대로 복제하고
#      (game_offset + width*render_scale, X 미러) 클립 호스트 + 프래그먼트
#      클립으로 필러 누출을 막는다. 이전 세대는 캔버스 한가운데 무배율이었다.
#   4. 엔벨로프: owner ratio 가 릴리즈를 만든다(어택 전용 하드컷 금지).
#   5. LOD: fps_cap/high_refresh 에서 입자 예산이 실제로 줄어든다.
#   6. 정리 경로: BattleDetachedFxHostRegistry 에 등록되어 득점/서브대기/라운드
#      경계의 tear_down 을 실제로 받는다.
#
# 역방향 RED: set_force_legacy_center_transform_for_tests(true) 가 이전 세대
# 변환을 재현하고, 같은 단언이 그 경로에서 실패함을 같은 실행 안에서 증명한다.

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleDetachedFxHostRegistry := preload(
	"res://scripts/core/battle_detached_fx_host_registry.gd"
)
const Stage3AliceMirrorFxHost := preload(
	"res://scripts/stages/stage3/stage3_alice_mirror_fx_host.gd"
)
const AliceMirrorFixture := preload(
	"res://tests/support/feedback13_alice_mirror_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const GAME_WIDTH := 760.0
const GAME_HEIGHT := 750.0
const RETAINED_LAYER_IDS: Array[String] = [
	"background_base",
	"boss_glow_background",
	"boss_glow_foreground",
	"overlay",
	"flip_mask",
	"banner",
	"speech",
]
const EXPECTED_LAYER_IDS: Array[String] = [
	"mirror_field",
	"caustic_pane",
	"true_moon",
	"false_moon",
	"water_rings",
	"mirror_petals",
	"shard_glints",
]

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 0
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		GAME_WIDTH,
		GAME_HEIGHT
	)
	var render_scale := float(layout.get("render_scale", 1.0))
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var fixture := AliceMirrorFixture.new()
	fixture.build()

	_verify_prewarm(fixture.get_fx_status())

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)

	# --- 서스테인(ratio = 1.0): 겹 구성 + 좌표 계약 + 전량 입자 예산 ---
	# 판정 불변 검사는 _draw_at 안에서 레그마다 돈다.
	var sustain: Dictionary = await _draw_at(fixture, canvas, layout, 1.5)
	_verify_layer_composition(sustain)
	_verify_transform(sustain, game_offset, render_scale, "sustain")
	_expect(
		int(sustain.get("particle_budget", -1))
		== Stage3AliceMirrorFxHost.FULL_PARTICLE_BUDGET,
		"unreduced sustain must run the full %d particle budget"
		% Stage3AliceMirrorFxHost.FULL_PARTICLE_BUDGET
	)
	_expect(
		not bool(sustain.get("lod_reduced", true))
		and str(sustain.get("lod_reason", "")) == "none",
		"unreduced sustain must not report an LOD reduction"
	)
	_expect(
		is_equal_approx(float(sustain.get("release_gain", -1.0)), 1.0)
		and float(sustain.get("edge_burst", 1.0)) <= 0.001,
		"mid-duration sustain must hold full release gain and no seam burst"
	)

	# --- 진입(ratio ~ 0.06)과 해제 직전(ratio ~ 0.06): 릴리즈 엔벨로프 ---
	var entry: Dictionary = await _draw_at(fixture, canvas, layout, 0.03)
	# 배너(0.85s)·말풍선(2.0s)·플립 마스크(ratio<1)는 진입 프레임에서만 전부 살아
	# 있다. 형제 씰(FB14-H2)과 같은 t=0.03 에서 즉시모드 겹 회수를 잠근다.
	_verify_frame_layers(entry)
	var release: Dictionary = await _draw_at(fixture, canvas, layout, 2.97)
	for edge_spec: Array in [["entry", entry], ["release", release]]:
		var label := str(edge_spec[0])
		var edge_status: Dictionary = edge_spec[1]
		_expect(
			float(edge_status.get("release_gain", 1.0)) < 0.30,
			"%s must sit low on the owner fade ratio, not at full field" % label
		)
		_expect(
			float(edge_status.get("edge_burst", 0.0)) > 0.60,
			"%s must drive the mirror seam burst" % label
		)
		_expect(
			float(edge_status.get("effective_envelope", 1.0))
			<= float(edge_status.get("release_gain", 1.0)) + 0.001,
			"%s effective envelope must be gated by the owner fade ratio" % label
		)
	_expect(
		float(release.get("release_gain", 1.0))
		< float(sustain.get("release_gain", 0.0)),
		"the pre-expiry frame must fade below sustain instead of hard cutting"
	)

	# --- LOD: fps_cap / high_refresh 에서 입자 예산이 실제로 줄어든다 ---
	for lod_spec: Array in [[48, "fps_cap"], [144, "high_refresh"]]:
		Engine.max_fps = int(lod_spec[0])
		var lod_status: Dictionary = await _draw_at(fixture, canvas, layout, 1.5)
		_expect(
			str(lod_status.get("lod_reason", "")) == str(lod_spec[1])
			and bool(lod_status.get("lod_reduced", false)),
			"%d FPS must traverse the %s LOD route" % [int(lod_spec[0]), str(lod_spec[1])]
		)
		_expect(
			int(lod_status.get("particle_budget", -1))
			== Stage3AliceMirrorFxHost.REDUCED_PARTICLE_BUDGET,
			"%s LOD must cut the particle budget to %d"
			% [str(lod_spec[1]), Stage3AliceMirrorFxHost.REDUCED_PARTICLE_BUDGET]
		)
		_expect(
			int(lod_status.get("particle_amount", 0)) > 0,
			"%s LOD must retain nonzero shimmer particles" % str(lod_spec[1])
		)
		_verify_transform(lod_status, game_offset, render_scale, str(lod_spec[1]))
	Engine.max_fps = 0

	# --- 역방향 RED: 이전 세대 변환을 재현하면 같은 단언이 실패해야 한다 ---
	fixture.set_force_legacy_center_transform_for_tests(true)
	var legacy: Dictionary = await _draw_at(fixture, canvas, layout, 1.5)
	_expect(
		bool(legacy.get("force_legacy_center_transform_for_tests", false)),
		"reverse leg must report the forced pre-fix transform"
	)
	_expect(
		not _transform_matches(legacy, game_offset, render_scale),
		"reverse leg must NOT satisfy the playfield transform contract"
	)
	_expect(
		_as_vector2(legacy.get("host_position", Vector2.ZERO)).is_equal_approx(
			Vector2(GAME_WIDTH * 0.5, GAME_HEIGHT * 0.5)
		)
		and _as_vector2(legacy.get("host_scale", Vector2.ZERO)).is_equal_approx(Vector2.ONE)
		and not bool(legacy.get("mirrored_transform", true)),
		"reverse leg must reproduce the pre-fix canvas-centre placement"
	)
	_expect(
		not bool(legacy.get("clip_enabled", true))
		and not bool(legacy.get("clip_contents", true)),
		"reverse leg must reproduce the pre-fix unclipped host that leaked into the pillars"
	)
	fixture.set_force_legacy_center_transform_for_tests(false)
	var restored: Dictionary = await _draw_at(fixture, canvas, layout, 1.5)
	_verify_transform(restored, game_offset, render_scale, "restored")

	# --- 정리 경로: 등록된 detached 호스트가 경계에서 실제로 내려간다 ---
	var torn_down := BattleDetachedFxHostRegistry.tear_down_from_canvas(canvas, false)
	_expect(
		torn_down >= 1,
		"the mirror host must be registered for detached FX boundary teardown"
	)
	var after_tear_down: Dictionary = fixture.get_fx_status()
	_expect(
		not bool(after_tear_down.get("active", true))
		and not bool(after_tear_down.get("visible", true))
		and float(after_tear_down.get("effective_envelope", 1.0)) <= 0.001,
		"boundary teardown must drop the mirror host to a fully idle state"
	)

	# --- 비활성 / 리셋 ---
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	var inactive: Dictionary = fixture.get_fx_status()
	_expect(
		not bool(inactive.get("active", true)) and not bool(inactive.get("visible", true)),
		"inactive draw must tear down host activity"
	)
	fixture.reset_renderer()
	var reset_status: Dictionary = fixture.get_fx_status()
	_expect(
		not bool(reset_status.get("active", true))
		and float(reset_status.get("envelope", 1.0)) <= 0.001,
		"Stage 3 reset must preserve mirror host teardown"
	)

	Engine.max_fps = old_max_fps
	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print(
			"feedback22_cc_alice_mirror_layers: sprites=%d particles=%d budget=%d/%d"
			% [
				int(sustain.get("sprite_layer_count", 0)),
				int(sustain.get("particle_layer_count", 0)),
				Stage3AliceMirrorFxHost.FULL_PARTICLE_BUDGET,
				Stage3AliceMirrorFxHost.REDUCED_PARTICLE_BUDGET,
			]
		)
		print(
			"feedback22_cc_alice_mirror_transform: mirrored=true clip=true legacy_center_red=1"
		)
		print("feedback22_cc_alice_mirror_redesign_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _draw_at(
	fixture: Object,
	canvas: DrawHarness,
	layout: Dictionary,
	elapsed: float
) -> Dictionary:
	canvas.context = fixture.build_active_context(elapsed, layout)
	_expect(
		not canvas.context.is_empty()
		and bool(fixture.last_trigger_result.get("stage3_alice_mirror_active", false)),
		"public update route must auto-activate Alice mirror world at t=%.2f" % elapsed
	)
	# 스냅샷은 컨텍스트를 만든 뒤에 잡는다. build_active_context 자체가 컨트롤러를
	# 전진시키므로, 그 전에 잡으면 "드로우가 판정을 바꿨다"고 오판한다.
	var judgment_before: Dictionary = fixture.get_judgment_snapshot()
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	_expect(
		fixture.get_judgment_snapshot() == judgment_before,
		"drawing at t=%.2f must not mutate Alice judgment state" % elapsed
	)
	return fixture.get_fx_status()


func _verify_prewarm(status: Dictionary) -> void:
	_expect(
		bool(status.get("prewarm_complete", false))
		and bool(status.get("assets_prewarmed", false))
		and int(status.get("prewarm_step_count", 0)) == 7,
		"CC prewarm must complete through the seven-step bake ladder"
	)
	_expect(
		int(status.get("procedural_piece_count", 0)) == 6
		and str(status.get("procedural_piece_source", "")) == "procedural_baked_cc",
		"CC must bake six procedural pieces, not promote a new bitmap"
	)
	_expect(
		str(status.get("texture_piece_source", "")) == "approved_imagegen_v1",
		"CC must not repurpose the FB13-V2 identity-bitmap source key"
	)
	_expect(
		str(status.get("shader_load_route", "")) == "dynamic_resource"
		and str(status.get("shader_path", ""))
		== "res://shaders/stage3_alice_mirror_field.gdshader",
		"the mirror field shader must still load dynamically at its pinned path"
	)
	_expect(
		bool(status.get("glass_shader_ready", false))
		and str(status.get("glass_shader_load_route", "")) == "dynamic_resource"
		and str(status.get("glass_shader_path", ""))
		== "res://shaders/stage3_alice_mirror_glass.gdshader",
		"the new mirror glass shader must load dynamically during prewarm"
	)
	_expect(
		str(status.get("identity_bitmap_runtime_role", ""))
		== "resource_load_failure_fallback"
		and bool(status.get("approved_identity_textures_promoted", false)),
		"the approved identity atlas must stay a fallback-only bitmap (FB13/FB14 lockstep)"
	)


func _verify_frame_layers(status: Dictionary) -> void:
	var frame_layers: Dictionary = status.get("frame_layer_invocations", {})
	for layer_id: String in RETAINED_LAYER_IDS:
		_expect(
			int(frame_layers.get(layer_id, 0)) == 1,
			"CC must retain the %s immediate layer exactly once" % layer_id
		)


func _verify_layer_composition(status: Dictionary) -> void:
	_expect(
		str(status.get("background_render_route", ""))
		== "modular_shader_particles_primary",
		"the redesigned host must remain the primary background route"
	)
	var frame_layers: Dictionary = status.get("frame_layer_invocations", {})
	_expect(
		int(frame_layers.get("legacy_identity_bitmap", -1)) == 0
		and int(frame_layers.get("legacy_procedural", -1)) == 0,
		"the healthy CC route must invoke zero legacy identity layers"
	)
	_expect(
		int(status.get("sprite_layer_count", 0)) == 4
		and int(status.get("particle_layer_count", 0)) == 3,
		"CC must run four shader sprites and three particle layers"
	)
	var manifest_value: Variant = status.get("layer_manifest", [])
	var manifest: Array = manifest_value if manifest_value is Array else []
	var manifest_ids: Array[String] = []
	var mix_particle_layers := 0
	var add_particle_layers := 0
	for entry_value: Variant in manifest:
		if not (entry_value is Dictionary):
			continue
		var entry := entry_value as Dictionary
		manifest_ids.append(str(entry.get("id", "")))
		if str(entry.get("kind", "")) != "particles":
			continue
		if str(entry.get("blend", "")) == "mix":
			mix_particle_layers += 1
		elif str(entry.get("blend", "")) == "add":
			add_particle_layers += 1
	_expect(
		manifest_ids == EXPECTED_LAYER_IDS,
		"CC layer manifest must list the seven redesigned layers in order"
	)
	# GRT-047: 어두운 아트 위에서 ADD 만 쌓으면 꽃잎이 읽히지 않는다. 꽃잎은 MIX.
	_expect(
		mix_particle_layers == 1 and add_particle_layers == 2,
		"CC must keep one MIX petal layer beside the two additive particle layers"
	)


func _verify_transform(
	status: Dictionary,
	game_offset: Vector2,
	render_scale: float,
	label: String
) -> void:
	_expect(
		_transform_matches(status, game_offset, render_scale),
		"%s must place the host on the mirrored playfield transform" % label
	)
	_expect(
		bool(status.get("clip_contents", false)) and bool(status.get("clip_enabled", false)),
		"%s must keep the playfield clip host and fragment clip armed" % label
	)
	var clip_min := _as_vector2(status.get("clip_min_px", Vector2.ZERO))
	var clip_max := _as_vector2(status.get("clip_max_px", Vector2.ZERO))
	_expect(
		clip_min.is_equal_approx(game_offset)
		and clip_max.is_equal_approx(
			game_offset + Vector2(GAME_WIDTH, GAME_HEIGHT) * render_scale
		),
		"%s fragment clip must cover exactly the playfield rect in framebuffer px" % label
	)


func _transform_matches(
	status: Dictionary,
	game_offset: Vector2,
	render_scale: float
) -> bool:
	var expected_position := game_offset + Vector2(GAME_WIDTH * render_scale, 0.0)
	var expected_scale := Vector2(-render_scale, render_scale)
	return (
		_as_vector2(status.get("host_position", Vector2.ZERO)).is_equal_approx(
			expected_position
		)
		and _as_vector2(status.get("host_scale", Vector2.ZERO)).is_equal_approx(
			expected_scale
		)
		and bool(status.get("mirrored_transform", false))
	)


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
