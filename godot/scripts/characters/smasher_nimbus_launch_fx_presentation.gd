extends RefCounted

# NR-FX-2 rev1 (2026-09-14): 근두운비행 도약 연출 host 의 부트 소유자.
#
# 카탈로그의 Node 형 host 는 RefCounted presentation 모듈이 만들고 부착한다
# (skill_cutin_overlay_host → drive_cutin_fx_host, stage_ball_spawn_intro →
# stage_ball_spawn_intro_fx_host 와 같은 계약). 레지스트리가 Node 를 직접 캐시하면
# 부착되지 않은 경로에서 고아 노드가 되어 종료 ObjectDB 누수로 남기 때문이다.
#
# 부트 계획(`battle_boot_warmup_plan` 스매셔 목록) 의 selected-character 공통 단계가
# `prewarm_assets_step` → `prewarm_runtime_nodes(owner)` 순으로 부른다: 텍스처·
# 머티리얼을 굽고, host 를 배틀 캔버스에 `attach_to_canvas` 로 부착해 둔다. 이후
# 드로우 경로(렌더러)는 BattleFxRegistry 이름 조회만 하고 new/load 를 하지 않는다.
# 스테이지 전환은 같은 씬이라 host 가 살아남고, 직접 진입(F5·이어하기)도 이 공통
# 단계를 지나므로 스테이지와 무관하게 host 가 있다.

const LaunchFxHost := preload("res://scripts/characters/smasher_nimbus_launch_fx_host.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

var _runtime_nodes_owner_id := 0


func prewarm_assets() -> void:
	LaunchFxHost.prewarm_assets()


func prewarm_assets_step() -> bool:
	LaunchFxHost.prewarm_assets()
	return true


func prewarm_runtime_nodes(owner: Object = null) -> void:
	LaunchFxHost.prewarm_assets()
	if not (owner is Node) or not is_instance_valid(owner):
		return
	var canvas: Node = owner as Node
	var existing: Node = BattleFxRegistry.find_host(canvas, LaunchFxHost.HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		if existing.has_method("prewarm_runtime_nodes"):
			existing.prewarm_runtime_nodes()
		_runtime_nodes_owner_id = canvas.get_instance_id()
		return
	var host: Node2D = LaunchFxHost.new()
	host.name = LaunchFxHost.HOST_NAME
	host.visible = false
	host.prewarm_runtime_nodes()
	# 부트 로딩 프레임(draw 밖)이라 즉시 부착한다. 레지스트리가 등록·스코프 부착·
	# 경계 정리(GRT-062)를 함께 소유한다.
	host.attach_to_canvas(canvas, false)
	_runtime_nodes_owner_id = canvas.get_instance_id()


func get_prewarm_debug_status() -> Dictionary:
	var status: Dictionary = LaunchFxHost.build_pipeline_status()
	status["runtime_nodes_owner_id"] = _runtime_nodes_owner_id
	return status


static func find_host(canvas: Node) -> Node:
	if canvas == null or not is_instance_valid(canvas):
		return null
	var host: Node = BattleFxRegistry.find_host(canvas, LaunchFxHost.HOST_NAME)
	if host == null or not is_instance_valid(host) or host.is_queued_for_deletion():
		return null
	return host
