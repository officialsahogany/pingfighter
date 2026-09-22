extends SceneTree

# 배치 V5 — stage5 홍련 전용 화염 셰이더 포커스 스모크.
#
# 덮는 것.
#   1. 전용 셰이더가 실재하고 화염 4요소(대류·색온도 분리·혀 끝·잔불)의
#      유니폼을 전부 들고 있는가. GRT-065(rgb×alpha) 씰 포함.
#   2. charge 진입 / charge 피크 프리셋 전환.
#   3. trail 이동.
#   4. burst 트리거 / 연속 재트리거(직전 burst 즉시 종료 계약).
#   5. 역레그. 세 호스트 전부 해제 시 자식 스프라이트·파티클이 내려가는가.
#   6. 신화 아이템 회귀. WritheEmber 프리셋과 공유 굽기가 그대로인가.
#   7. 프리웜 소유자 선언과 실제 디스패치.
#
# 공허 GREEN 방지. 단언 개수를 세고 하한을 강제한다. 어느 레그가 조용히
# abort 하면 개수가 모자라 RED 가 된다.

const ChargeHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd")
const TrailHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd")
const BurstHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_burst_fx_host.gd")
const WritheEmber := preload("res://scripts/effects/writhe_ember_material.gd")
const MolotovFxHost := preload("res://scripts/items/active_item_molotov_fx_host.gd")
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")

const FLAME_SHADER_PATH := "res://shaders/stage5_hongryun_flame.gdshader"
const PREWARMER_SOURCE_PATH := "res://scripts/core/battle_pso_prewarmer.gd"
const MIN_ASSERTIONS := 58

var _failures: Array[String] = []
var _assertions := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_dedicated_flame_shader()
	await _verify_charge_phase()
	await _verify_trail_phase()
	await _verify_burst_phase()
	_verify_mythic_writhe_regression()
	_verify_prewarm_ownership()

	_expect(
		_assertions >= MIN_ASSERTIONS,
		"vacuous-GREEN guard: only %d assertions ran (expected >= %d)"
			% [_assertions, MIN_ASSERTIONS]
	)

	if _failures.is_empty():
		print("stage5_hongryun_inferno_flame_shader_smoke: ok (%d assertions)" % _assertions)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# ---------------------------------------------------------------------------
# 1. 전용 셰이더 실재 + 화염 4요소 + GRT-065
# ---------------------------------------------------------------------------
func _verify_dedicated_flame_shader() -> void:
	_expect(
		ResourceLoader.exists(FLAME_SHADER_PATH),
		"stage5 must own a dedicated flame shader at %s" % FLAME_SHADER_PATH
	)
	var shader: Shader = load(FLAME_SHADER_PATH) as Shader
	_expect(shader != null, "dedicated flame shader must load as a Shader resource")
	if shader == null:
		return
	var code := str(shader.code)
	_expect(code.contains("render_mode blend_add"), "flame shader must render additively")

	# 화염 4요소가 유니폼으로 실재하는지. 이름이 사라지면 프리셋이 조용히
	# no-op 이 되므로 프리셋 표와 셰이더를 같이 묶어 둔다.
	for uniform_name in [
		"rise_speed",      # 상승 대류
		"radial_flow",     # 단계 성격(응축/질주/폭발)
		"core_color",      # 화심
		"mid_color",       # 중염
		"outer_color",     # 외염
		"tongue_scale",    # 혀 끝
		"tongue_depth",
		"ember_density",   # 잔불
		"ember_rise",
	]:
		_expect(
			code.contains("uniform float %s" % uniform_name)
				or code.contains("uniform vec4 %s" % uniform_name),
			"flame shader must expose the '%s' uniform" % uniform_name
		)

	# GRT-065. blend_add 는 이미 SRC_ALPHA 로 곱해 더한다. 최종 rgb 를 alpha 로
	# 한 번 더 곱하면 발광이 alpha^2 로 죽는다.
	var final_line := ""
	for raw_line in code.split("\n"):
		var line := str(raw_line).strip_edges()
		if line.begins_with("COLOR = "):
			final_line = line
	_expect(final_line != "", "flame shader must assign COLOR in fragment()")
	_expect(
		not final_line.contains("col * alpha") and not final_line.contains("* alpha,"),
		"GRT-065: flame shader must not premultiply rgb by its own alpha (%s)" % final_line
	)

	# 프리셋 표가 셰이더와 같은 언어를 쓰는지. 6개 전부 있어야 세 단계가
	# 각자 성격을 갖는다.
	for preset_name in [
		"hongryun_flame_charge",
		"hongryun_flame_charge_peak",
		"hongryun_flame_dragon_ring",
		"hongryun_flame_trail",
		"hongryun_flame_burst",
		"hongryun_flame_burst_ring",
	]:
		_expect(
			ChargeHost.has_flame_preset(preset_name),
			"flame preset table must carry '%s'" % preset_name
		)

	# 단계별 성격은 radial_flow 부호로 갈린다. 응축<0, 폭발>0.
	var charge_flow: float = float(ChargeHost.FLAME_PRESETS["hongryun_flame_charge"]["radial_flow"])
	var burst_flow: float = float(ChargeHost.FLAME_PRESETS["hongryun_flame_burst"]["radial_flow"])
	_expect(charge_flow < 0.0, "charge preset must pull flow inward (condense)")
	_expect(burst_flow > 0.0, "burst preset must push flow outward (explode)")

	# 연료 텍스처는 화염병 아이템이 공유하는 동심원 굽기와 별개 자산이어야 한다.
	var flame_tex: Texture2D = ChargeHost._get_flame_core_texture()
	var shared_tex: Texture2D = ChargeHost._get_heat_texture()
	_expect(flame_tex != null, "flame fuel texture must bake")
	_expect(shared_tex != null, "shared molotov heat texture must still bake")
	_expect(
		not is_same(flame_tex, shared_tex),
		"flame fuel field must be its own bake, not a rename of the shared heat texture"
	)


# ---------------------------------------------------------------------------
# 2. charge 진입 / 피크
# ---------------------------------------------------------------------------
func _verify_charge_phase() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = ChargeHost.new()
	canvas.add_child(host)
	await process_frame

	host.sync_state(_charge_state(0.10), true)
	await process_frame
	_expect(host.visible, "charge host must be visible on phase entry")
	_expect(_layer_count(host.get_node("PlayfieldClip/Layers")) == 3, "charge host must keep its 3-layer stack")
	var heat: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoChargeHeatCore") as Sprite2D
	var ring: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoChargeDragonRing") as Sprite2D
	var embers: GPUParticles2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoChargeEmberParticles") as GPUParticles2D
	_expect(heat != null, "charge host must own the heat core sprite")
	_expect(ring != null, "charge host must own the dragon ring sprite")
	_expect(embers != null, "charge host must own the ember particles")
	if heat == null or ring == null or embers == null:
		canvas.queue_free()
		return
	_expect(heat.visible, "charge heat core must be visible on entry")
	_expect(ring.visible, "charge dragon ring must be visible on entry")
	_expect(embers.emitting, "charge embers must emit on entry")

	# 두 셰이더 스프라이트가 전용 화염 셰이더를 쓰는지. WritheEmber 대여 종료.
	var heat_mat: ShaderMaterial = heat.material as ShaderMaterial
	var ring_mat: ShaderMaterial = ring.material as ShaderMaterial
	_expect(
		ChargeHost.is_flame_material(heat_mat),
		"charge heat core must use the dedicated flame shader"
	)
	_expect(
		ChargeHost.is_flame_material(ring_mat),
		"charge dragon ring must use the dedicated flame shader"
	)
	_expect(
		not WritheEmber.is_material_using_shader(heat_mat),
		"charge heat core must no longer borrow the mythic writhe shader"
	)
	_expect(
		is_same(heat.texture, ChargeHost._get_flame_core_texture()),
		"charge heat core must be fuelled by the flame field bake"
	)

	var entry_status: Dictionary = host.get_debug_status()
	_expect(
		str(entry_status.get("preset", "")) == "hongryun_flame_charge",
		"charge entry must run the condense preset (got '%s')" % str(entry_status.get("preset", ""))
	)
	_expect(bool(entry_status.get("shader_ready", false)), "charge shader must report ready")

	# 피크. ratio 가 임계값을 넘으면 더 뜨거운 프리셋으로 갈아탄다.
	host.sync_state(_charge_state(0.95), true)
	await process_frame
	var peak_status: Dictionary = host.get_debug_status()
	_expect(
		str(peak_status.get("preset", "")) == "hongryun_flame_charge_peak",
		"charge peak must swap to the hotter preset (got '%s')" % str(peak_status.get("preset", ""))
	)
	_expect(
		ChargeHost.is_flame_material(heat.material as ShaderMaterial),
		"charge peak must stay on the same shader (uniform-only retune, no PSO churn)"
	)

	# 5. 역레그. 해제하면 자식이 전부 내려가야 한다.
	host.sync_state({}, false)
	await process_frame
	var released: Dictionary = host.get_debug_status()
	_expect(not host.visible, "released charge host must hide itself")
	_expect(not bool(released.get("active", true)), "released charge host must report inactive")
	_expect(not heat.visible, "released charge host must hide the heat core sprite")
	_expect(not ring.visible, "released charge host must hide the dragon ring sprite")
	_expect(not embers.emitting, "released charge host must stop the ember particles")

	canvas.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 3. trail 이동
# ---------------------------------------------------------------------------
func _verify_trail_phase() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = TrailHost.new()
	canvas.add_child(host)
	await process_frame

	host.sync_state(_trail_state(Vector2(220.0, 300.0), 0.2), true)
	await process_frame
	_expect(host.visible, "trail host must be visible while the trail runs")
	_expect(_layer_count(host.get_node("PlayfieldClip/Layers")) == 3, "trail host must keep its 3-layer stack")
	var head: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoTrailHeadCore") as Sprite2D
	var ring: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoTrailDragonRing") as Sprite2D
	var embers: GPUParticles2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoTrailEmberParticles") as GPUParticles2D
	_expect(head != null and ring != null and embers != null, "trail host must own all three layers")
	if head == null or ring == null or embers == null:
		canvas.queue_free()
		return
	_expect(
		ChargeHost.is_flame_material(head.material as ShaderMaterial),
		"trail head must use the dedicated flame shader"
	)
	_expect(
		is_same(head.texture, ChargeHost._get_flame_core_texture()),
		"trail head must be fuelled by the flame field bake"
	)
	var first_pos := host.position
	var first_head_scale := head.scale

	# 이동 + 성장. head 가 실제로 따라가고 커져야 "질주"가 읽힌다.
	host.sync_state(_trail_state(Vector2(540.0, 210.0), 3.6), true)
	await process_frame
	_expect(host.position != first_pos, "trail host must follow the trail head position")
	_expect(
		head.scale.x > first_head_scale.x,
		"trail head must grow as the trail picks up speed"
	)
	_expect(head.visible and ring.visible, "trail layers must stay visible while running")

	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("head_shader_ready", false)), "trail head shader must report ready")

	# 5. 역레그.
	host.sync_state({}, false)
	await process_frame
	var released: Dictionary = host.get_debug_status()
	_expect(not host.visible, "released trail host must hide itself")
	_expect(not bool(released.get("active", true)), "released trail host must report inactive")
	_expect(not head.visible, "released trail host must hide the head sprite")
	_expect(not ring.visible, "released trail host must hide the dragon ring sprite")
	_expect(not embers.emitting, "released trail host must stop the ember particles")

	canvas.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 4. burst 트리거 / 연속 재트리거
# ---------------------------------------------------------------------------
func _verify_burst_phase() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = BurstHost.new()
	canvas.add_child(host)
	await process_frame

	host.trigger_burst(Vector2(300.0, 400.0), false, 1.0, 1.0)
	await process_frame
	_expect(host.visible, "burst host must be visible right after trigger")
	_expect(_layer_count(host.get_node("PlayfieldClip/Layers")) == 3, "burst host must keep its 3-layer stack")
	var core: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoBurstCore") as Sprite2D
	var ring: Sprite2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoBurstRing") as Sprite2D
	var embers: GPUParticles2D = host.get_node_or_null("PlayfieldClip/Layers/InfernoBurstEmberParticles") as GPUParticles2D
	_expect(core != null and ring != null and embers != null, "burst host must own all three layers")
	if core == null or ring == null or embers == null:
		canvas.queue_free()
		return
	_expect(core.visible and ring.visible, "burst core and ring must show on trigger")

	var core_mat: ShaderMaterial = core.material as ShaderMaterial
	var ring_mat: ShaderMaterial = ring.material as ShaderMaterial
	_expect(ChargeHost.is_flame_material(core_mat), "burst core must use the dedicated flame shader")
	_expect(ChargeHost.is_flame_material(ring_mat), "burst ring must use the dedicated flame shader")
	_expect(
		not WritheEmber.is_material_using_shader(core_mat),
		"burst core must no longer borrow the mythic writhe shader"
	)
	_expect(
		is_same(core.texture, ChargeHost._get_flame_core_texture()),
		"burst core must be fuelled by the flame field bake"
	)
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("core_shader_ready", false)), "burst core shader must report ready")
	_expect(bool(status.get("ring_shader_ready", false)), "burst ring shader must report ready")

	# 연속 재트리거 계약. 직전 burst 를 즉시 끝내고 새 burst 로 재시작한다.
	# 살아 있는 tween 이 두 개가 되면 강도가 겹쳐 튄다.
	# 헤드리스 idle 프레임은 델타가 아주 작을 수 있으므로 한 프레임만 보고
	# 판정하면 흔들린다. 램프가 올라올 때까지 유한 횟수로 기다린다.
	var mid_intensity := 0.0
	for _step in range(24):
		await process_frame
		mid_intensity = float(host.get_debug_status().get("intensity", -1.0))
		if mid_intensity > 0.0:
			break
	_expect(mid_intensity > 0.0, "burst intensity must ramp up during the fade-in leg")
	host.trigger_burst(Vector2(480.0, 220.0), true, 1.0, 1.0)
	var restart_intensity: float = float(host.get_debug_status().get("intensity", -1.0))
	_expect(
		restart_intensity == 0.0,
		"re-trigger must reset intensity to 0 (previous burst ended immediately), got %f"
			% restart_intensity
	)
	_expect(
		host.position.is_equal_approx(Vector2(480.0, 220.0)),
		"re-trigger must move the burst host to the new position"
	)
	_expect(host.visible, "re-triggered burst must stay active")

	# 5. 역레그.
	host.tear_down(false)
	await process_frame
	var released: Dictionary = host.get_debug_status()
	_expect(not host.visible, "released burst host must hide itself")
	_expect(not bool(released.get("active", true)), "released burst host must report inactive")
	_expect(not core.visible, "released burst host must hide the core sprite")
	_expect(not ring.visible, "released burst host must hide the ring sprite")
	_expect(not embers.emitting, "released burst host must stop the ember particles")
	_expect(
		float(released.get("intensity", -1.0)) == 0.0,
		"released burst host must zero its intensity"
	)

	canvas.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 6. 신화 아이템 회귀
# ---------------------------------------------------------------------------
# 열화병 액티브 아이템(화조뢰·용염토식 공유 지대)은 WritheEmber 의
# `hongryun_inferno_charge`(잔불 바닥) / `hongryun_inferno_burst`(착탄 플래시)
# 프리셋과 charge 호스트의 공유 heat 굽기를 그대로 쓴다. 불꽃 본체는 2026-09-22
# 부터 전용 `fire_zone_flame.gdshader`(MIX)라 홍련 셰이더와 무관하다. V5 가
# 홍련을 전용 셰이더로 옮기면서 그쪽을 건드리지 않았는지 여기서 못 박는다.
func _verify_mythic_writhe_regression() -> void:
	for preset_name in [
		"hongryun_inferno_charge",
		"hongryun_inferno_burst",
	]:
		_expect(
			WritheEmber.has_preset(preset_name),
			"molotov item still consumes WritheEmber preset '%s'; it must survive" % preset_name
		)
	_expect(
		ChargeHost._get_heat_texture() != null,
		"molotov item still consumes the shared concentric heat bake"
	)
	_expect(
		ChargeHost._get_dragon_ring_texture() != null,
		"stage5 dragon ring bake must survive (charge host still owns it)"
	)

	var molotov_status: Dictionary = MolotovFxHost.build_pipeline_status()
	for key in [
		"molotov_fx_host_shader_floor_ready",
		"molotov_fx_host_shader_flame_ready",
		"molotov_fx_host_shader_burst_ready",
		"molotov_fx_host_scorch_ready",
		"molotov_fx_host_smoke_ready",
	]:
		_expect(
			bool(molotov_status.get(key, false)),
			"molotov pipeline status '%s' must stay ready after the stage5 shader swap" % key
		)
	_expect(
		int(molotov_status.get("molotov_fx_host_layers", 0)) == 7,
		"molotov item must keep its own 7-layer stack"
	)
	_expect(
		MolotovFxHost.get_flame_shader() != ChargeHost.get_flame_shader(),
		"fire zone flame body must be its own MIX shader family, not the stage5 ADD flame shader"
	)


# ---------------------------------------------------------------------------
# 7. 프리웜 소유자 선언 + 실제 디스패치
# ---------------------------------------------------------------------------
func _verify_prewarm_ownership() -> void:
	_expect(
		BattlePsoPrewarmer.SHADER_PSO_COVERAGE.has(FLAME_SHADER_PATH),
		"the dedicated flame shader must declare a real prewarm owner in SHADER_PSO_COVERAGE"
	)
	var source := FileAccess.get_file_as_string(PREWARMER_SOURCE_PATH)
	_expect(source != "", "prewarmer source must be readable")
	_expect(
		_function_body(source, "func _prewarm_draw_step").contains(
			"_prewarm_stage5_hongryun_flame_shader"
		),
		"staged PSO draw must dispatch the stage5 flame shader warmup"
	)
	var warm_body := _function_body(source, "func _prewarm_stage5_hongryun_flame_shader")
	_expect(warm_body != "", "the stage5 flame warmup function must exist")
	_expect(
		warm_body.contains("stage_id != 5"),
		"stage5 flame shader warmup must stay stage-5-only"
	)
	_expect(
		warm_body.contains("Stage5HongryunFlameShader"),
		"stage5 flame warmup must publish the real shader, not a stand-in"
	)

	# charge 호스트 프리웜은 셰이더와 연료 굽기를 둘 다 세워야 한다. 여기서
	# 빠지면 첫 charge 프레임에 192x192 굽기가 통째로 들어간다.
	ChargeHost.prewarm_assets()
	var pipeline: Dictionary = ChargeHost.build_pipeline_status()
	_expect(
		bool(pipeline.get("stage5_hongryun_inferno_charge_shader_ready", false)),
		"charge pipeline status must report the flame shader ready after prewarm"
	)
	_expect(
		bool(pipeline.get("stage5_hongryun_inferno_charge_heat_texture_ready", false)),
		"charge pipeline status must report the flame fuel bake ready after prewarm"
	)
	_expect(
		str(pipeline.get("stage5_hongryun_inferno_charge_flame_shader_path", "")) == FLAME_SHADER_PATH,
		"charge pipeline status must name the dedicated flame shader path"
	)
	_expect(
		bool(pipeline.get("stage5_hongryun_inferno_charge_shared_heat_texture_ready", false)),
		"charge prewarm must keep baking the shared molotov heat texture"
	)
	var trail_pipeline: Dictionary = TrailHost.build_pipeline_status()
	_expect(
		bool(trail_pipeline.get("stage5_hongryun_inferno_trail_shader_ready", false)),
		"trail pipeline status must report the flame preset ready"
	)
	var burst_pipeline: Dictionary = BurstHost.build_pipeline_status()
	_expect(
		bool(burst_pipeline.get("stage5_hongryun_inferno_burst_shader_ready", false)),
		"burst pipeline status must report both burst presets ready"
	)


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
func _charge_state(ratio: float) -> Dictionary:
	return {
		"phase_active": true,
		"ball_pos": Vector2(380.0, 320.0),
		"render_scale": 1.0,
		"charge_ratio": ratio,
		"enraged": false,
		"quality_scale": 1.0,
	}


func _trail_state(head_pos: Vector2, elapsed: float) -> Dictionary:
	return {
		"phase_active": true,
		"head_pos": head_pos,
		"render_scale": 1.0,
		"trail_elapsed_sec": elapsed,
		"enraged": false,
		"quality_scale": 1.0,
	}


func _layer_count(host: Node) -> int:
	var count := 0
	for child in host.get_children():
		if child is Sprite2D or child is GPUParticles2D:
			count += 1
	return count


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_function := source.find("\nfunc ", start + signature.length())
	if next_function < 0:
		return source.substr(start)
	return source.substr(start, next_function - start)


func _expect(condition: bool, message: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(message)
