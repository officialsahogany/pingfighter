extends SceneTree

# 스테이지7 아카무 "구름장막" 연막 셰이더 FX 포커스 스모크.
#
# 덮는 것
#   1) 셰이더 계약 — MIX 유지(은신 스킬이라 반드시 가려야 한다). ADD 로 바뀌면
#      보스가 비쳐서 스킬이 무의미해지므로 RED.
#   2) 프리웜 owner 선언 — 새 하위 셰이더가 계약 밖으로 새지 않는다.
#   3) 확장 위상 -> 지속 위상 유니폼 전달(expand / sustain).
#   4) 생명주기 씰 — 득점/서브/리셋/취소(clear_transient_canvas_items, reset)
#      경로에서 잔여 0.
#   5) 프리웜 전에는 호스트가 소유권을 갖지 않는다(절차 폴백 유지). 구름장막은
#      보스를 가리는 게임플레이 계약이라 사라지면 판정 불가가 된다.
#
# 역레그(RED 반증): STAGE7_CLOUD_COUNTERPROOF 에 이름을 넣으면 해당 경로만
# 무력화하고 양성 단언은 그대로 둔다 → 그 단언이 RED 가 되는 것이 보인다.
#   STAGE7_CLOUD_COUNTERPROOF=veil | lifecycle
#
# 헤드리스에는 래스터가 없다. 픽셀 판정은 실창 캡처가 담당하고 여기서는
# 노드/유니폼/생명주기 계약만 본다(GRT-040: 임의 property 대입 금지).

const CloudVeilFxHost := preload(
	"res://scripts/stages/stage7/stage7_akamu_cloud_veil_fx_host.gd"
)
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")

const COUNTERPROOF_ENV := "STAGE7_CLOUD_COUNTERPROOF"
const VEIL_SHADER_PATH := "res://shaders/stage7_akamu_cloud_veil.gdshader"
const RENDERER_SOURCE_PATH := "res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd"
const GAME_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []
var _counterproof := ""


func _init() -> void:
	_counterproof = String(OS.get_environment(COUNTERPROOF_ENV)).strip_edges()
	# GRT-040: SceneTree `_init` 은 러너를 예약만 한다. 여기서 직접 돌면 leg 중단이
	# 조용히 삼켜져 단언 0 건으로 ok 가 찍힐 수 있다.
	call_deferred("_run")


func _run() -> void:
	_verify_shader_contract()
	_verify_prewarm_owner()
	_verify_renderer_fallback_contract()
	_verify_production_prewarm_ladder()
	await _verify_host_lifecycle()
	_finish()


func _verify_shader_contract() -> void:
	var source := FileAccess.get_file_as_string(VEIL_SHADER_PATH)
	_expect(source != "", "cloud veil shader source must load: %s" % VEIL_SHADER_PATH)
	# 은신 스킬 계약. ADD 로 만들면 보스가 비친다.
	_expect(
		source.find("render_mode blend_mix") >= 0,
		"cloud veil shader must stay MIX so the boss is actually concealed"
	)
	_expect(
		source.find("render_mode blend_add") < 0,
		"cloud veil shader must never be ADD (boss would show through)"
	)
	# Godot 4.6 은 내장 TEXTURE 를 사용자 함수 인자로 넘기지 못한다. 이 셰이더는
	# 전량 절차 계산이라 애초에 샘플링이 없어야 한다.
	_expect(
		source.find("texture(TEXTURE") < 0,
		"cloud veil shader must stay sampler-free (Godot cannot pass builtin TEXTURE into helpers)"
	)
	# 겹 단위 치환 계약 — 단순화 금지. 여섯 겹이 이름으로 남아 있어야 한다.
	for token in ["billow", "erode", "front", "slope", "scatter", "mote"]:
		_expect(
			source.find(token) >= 0,
			"cloud veil shader must keep its %s layer (density stack, not a flat ellipse)" % token
		)


func _verify_prewarm_owner() -> void:
	_expect(
		BattlePsoPrewarmer.SHADER_PSO_COVERAGE.has(VEIL_SHADER_PATH),
		"cloud veil shader must declare its prewarm owner: %s" % VEIL_SHADER_PATH
	)
	_expect(
		String(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(VEIL_SHADER_PATH, ""))
			== "battle_pso.step23_stage7",
		"cloud veil prewarm must ride the existing stage7 step, not add a new one"
	)


func _verify_renderer_fallback_contract() -> void:
	var source := FileAccess.get_file_as_string(RENDERER_SOURCE_PATH)
	_expect(
		source.find("_sync_cloud_veil_fx_host(") >= 0,
		"renderer must route the cloud body through the veil host"
	)
	# GRT-031: 표시 없는 브리지 금지. 절차 경로가 폴백으로 살아 있어야 한다.
	_expect(
		source.find("_draw_ellipse(canvas, center, smoke_size * 0.5, fill)") >= 0,
		"procedural cloud fallback must stay (gameplay concealment contract)"
	)
	_expect(
		source.find("_draw_cloud_burst_rings(") >= 0,
		"chakra burst rings must be shared by both the shader path and the fallback"
	)


# ★GRT-063 씰. 이 스모크가 처음에 없어서 셰이더가 라이브에서 한 번도 켜지지
# 않은 채 통과했다(사용자 실플레이 스크린샷으로 발각).
#
# 원래 판본은 `CloudVeilFxHost.prewarm_assets()` 를 **직접** 불러서 파이프라인을
# 준비시켰다. 그런데 생산 호출자들은 렌더러에 `prewarm_assets_step()` 이 있으면
# 그것만 부르고 `prewarm_assets()` 로 내려오지 않는다. 구름장막을 step 사다리에
# 올리지 않았으므로 라이브에서는 영영 준비되지 않았고, 그래도 스모크는 GREEN
# 이었다 — 생산 진입점을 지나지 않은 공허 GREEN.
#
# 그래서 여기서는 **렌더러의 step 사다리만** 돌린다. 사다리에서 빠지면 RED 다.
func _verify_production_prewarm_ladder() -> void:
	CloudVeilFxHost.debug_reset_static_cache()
	var renderer: Object = load(RENDERER_SOURCE_PATH).new()
	var guard: int = 0
	while not bool(renderer.prewarm_assets_step()):
		guard += 1
		if guard > 4096:
			_expect(false, "renderer prewarm ladder must terminate")
			return
	_expect(
		CloudVeilFxHost.is_pipeline_ready(),
		"the production step ladder must leave the cloud veil pipeline ready"
		+ " (prewarm_assets() alone is never called when prewarm_assets_step() exists)"
	)


func _verify_host_lifecycle() -> void:
	CloudVeilFxHost.prewarm_assets()
	_expect(CloudVeilFxHost.is_pipeline_ready(), "cloud veil pipeline must be ready after prewarm")

	var probe := Node2D.new()
	root.add_child(probe)
	var host = CloudVeilFxHost.new()
	# 공용 스코프 부착 계약. 캔버스 직계 add_child 는 베이스가 막는다.
	host.attach_to_canvas(probe)
	await _advance(2)

	_expect(bool(host.has_runtime_nodes()), "host must build its node pool once the pipeline is ready")
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("playfield_clip_ok", false)), "veil must sit under a 760x750 clip_contents Control")
	_expect(bool(status.get("veil_parented_to_clip", false)), "veil quad must be parented to the playfield clip")

	# 확장 위상.
	var state := _build_state(true, 0.45, 0.8)
	if _counterproof == "veil":
		# 역레그: 페이로드만 비우고 양성 단언은 그대로 둔다.
		state["ellipse_size"] = Vector2.ZERO
	host.sync_state(state, true)
	await _advance(1)
	status = host.get_debug_status()
	_expect(bool(status.get("veil_visible", false)), "expanding cloud must show the veil quad")
	_expect(bool(status.get("host_visible", false)), "host must be visible while the cloud is active")

	# 지속 위상.
	host.sync_state(_build_state(false, 1.0, 1.0), true)
	await _advance(1)
	status = host.get_debug_status()
	_expect(bool(status.get("veil_visible", false)), "sustained cloud must keep the veil quad visible")

	# 생명주기: 단일 질의로 전부 내려간다.
	if _counterproof != "lifecycle":
		host.sync_state(_build_state(false, 1.0, 1.0), false)
	await _advance(1)
	status = host.get_debug_status()
	_expect(not bool(status.get("veil_visible", false)), "released cloud must hide the veil quad")
	_expect(
		int(status.get("residual_visual_count", 0)) == 0,
		"released cloud must leave zero residual FX visuals"
	)

	# tear_down 도 같은 질의를 지난다(스테이지 이탈 / 결과 화면).
	host.sync_state(_build_state(false, 1.0, 1.0), true)
	await _advance(1)
	host.tear_down(false)
	await _advance(1)
	status = host.get_debug_status()
	_expect(not bool(status.get("veil_visible", false)), "tear_down() must hide the veil quad")

	# 재활성 씰. 공용 FX 베이스의 tear_down 은 process_mode 를 끈다. 다음
	# 활성 sync_state 가 그것을 되돌리지 못하면 장막은 보이기만 하고 죽어
	# 있다(셰이더 시계·Tween 정지).
	_expect(
		host.process_mode == Node.PROCESS_MODE_DISABLED,
		"tear_down should leave the shared-base host process-disabled"
	)
	host.sync_state(_build_state(false, 1.0, 1.0), true)
	await _advance(1)
	_expect(
		host.process_mode == Node.PROCESS_MODE_INHERIT,
		"the next active sync_state must restore process mode after tear_down"
	)
	_expect(host.visible, "the reactivated host must become visible again")

	probe.queue_free()


func _build_state(expanding: bool, eased_expand: float, alpha: float) -> Dictionary:
	return {
		"game_offset": Vector2(20.0, 10.0),
		"render_scale": 1.0,
		"shake_offset": Vector2(2.0, -1.0),
		"elapsed_sec": 1.25,
		"ellipse_center": GAME_SIZE * 0.5,
		"ellipse_size": Vector2(506.0, 644.0),
		"eased_expand": eased_expand,
		"expanding": expanding,
		"alpha": alpha,
	}


func _advance(frames: int) -> void:
	for _index in range(frames):
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("stage7_akamu_cloud_veil_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
