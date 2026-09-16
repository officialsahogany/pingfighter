extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

class Owner extends RefCounted:
	var current_stage := 1
	var playfield_width := 760.0

class Flow extends RefCounted:
	var active := true
	var phase := "COMBAT"
	func is_active() -> bool:
		return active
	func get_phase_name() -> String:
		return phase

class Registry extends RefCounted:
	var flow_id := 0
	func get_cached_instance(key: String) -> Object:
		return instance_from_id(flow_id) if key == "tower_ascent_flow_owner" and flow_id != 0 else null

var _failures: Array[String] = []


func _init() -> void:
	_expect(Policy.get_boss_movement_scale(760.0) == 1.0, "760 boss movement unchanged")
	_expect(is_equal_approx(Policy.get_boss_movement_scale(1334.0), 1334.0 / 760.0), "wide boss crossing-time ratio")
	_expect(Policy.get_player_movement_scale(760.0) == 1.0, "760 player movement unchanged")
	_expect(is_equal_approx(Policy.get_player_movement_scale(1334.0), Policy.PLAYER_WIDE_MOVEMENT_SCALE) and Policy.PLAYER_WIDE_MOVEMENT_SCALE == 1.5, "wide player movement scale 1.5 (PW-6 B, user decision)")
	_expect(Policy.get_player_dash_distance_scale(760.0) == 1.0 and is_equal_approx(Policy.get_player_dash_distance_scale(1334.0), 1.3), "wide dash distance scale 1.3, 760 unchanged")
	var owner := Owner.new()
	var registry := Registry.new()
	var flow := Flow.new()
	_expect(Policy.get_width(null) == 760.0, "null fallback")
	_expect(Policy.width_for_stage(1) == Policy.STAGE1_PLAYFIELD_WIDTH, "stage 1 width")
	for stage in range(2, 8):
		_expect(Policy.width_for_stage(stage) == 1334.0, "PW-9 released stage width")
	_expect(Policy.width_for_stage(8) == 760.0, "unreleased stage width")
	_expect(Policy.apply_stage_entry(owner) == Policy.STAGE1_PLAYFIELD_WIDTH and owner.playfield_width == Policy.STAGE1_PLAYFIELD_WIDTH, "entry writes width")
	_expect(Policy.sync_frame(owner, null) == Policy.STAGE1_PLAYFIELD_WIDTH, "no registry preserves entry")
	_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, "no flow preserves entry")
	registry.flow_id = flow.get_instance_id()
	flow.active = false
	_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, "inactive flow preserves entry")
	flow.active = true
	# PW-11(2026-09-16): 전투 화면 위에 그려지는 탑 비전투 국면(등정 종료·엔딩 선택·가짜 엔딩·연전 전환)과 NPC 노드
	# 모달(D1 가정)은 더 이상 760 으로 내려가지 않는다 — 층 폭을 유지하고, 760 에서 들어와도 층 폭으로 올린다.
	for phase in ["NODE_MODAL", "RUN_SETTLEMENT", "ENDING_CHOICE", "GAUNTLET_TRANSITION", "FAKE_ENDING_TEASER"]:
		owner.playfield_width = Policy.STAGE1_PLAYFIELD_WIDTH
		flow.phase = phase
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " retains battle width (PW-11)")
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " idempotent")
		owner.playfield_width = 760.0
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH and owner.playfield_width == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " promotes 760 to battle width (PW-11)")
	# 미공개 층(8)은 국면과 무관하게 760: 국면 목록이 폭을 만들어내지 않는다(반대 레그).
	owner.current_stage = 8
	for phase in ["COMBAT", "RUN_SETTLEMENT", "NODE_MODAL"]:
		owner.playfield_width = Policy.STAGE1_PLAYFIELD_WIDTH
		flow.phase = phase
		_expect(Policy.sync_frame(owner, registry) == 760.0, phase + " unreleased stage stays 760")
	owner.current_stage = 1
	flow.phase = "UNKNOWN_PHASE"
	owner.playfield_width = Policy.STAGE1_PLAYFIELD_WIDTH
	_expect(Policy.sync_frame(owner, registry) == 760.0, "unlisted phase demotes to 760 (closed list)")
	_expect(Policy.BATTLE_WIDTH_FLOW_PHASES.size() == 8 and not Policy.BATTLE_WIDTH_FLOW_PHASES.has("MAP_OVERLAY"), "battle-width phase list is the closed PW-11 set without MAP_OVERLAY")
	# 760 저작 패널 중앙 정렬 오프셋(PW-11): 그리기·히트가 같은 값을 쓴다.
	_expect(Policy.get_legacy_panel_offset_x(1334.0) == 287.0, "legacy panel offset (1334-760)/2 = 287")
	_expect(Policy.get_legacy_panel_offset_x(760.0) == 0.0 and Policy.get_legacy_panel_offset_x(760.00006) == 0.0, "legacy panel offset 0 at 760 (and float-noise 760)")
	for phase in ["COMBAT", "MAP_TRANSITION", "ROUTE_AIM"]:
		owner.playfield_width = 760.0
		flow.phase = phase
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " promotes")
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " idempotent")
	flow.phase = "MAP_OVERLAY"
	for width in [760.0, Policy.STAGE1_PLAYFIELD_WIDTH]:
		owner.playfield_width = width
		_expect(Policy.sync_frame(owner, registry) == width, "overlay retains underlying width")
	owner.current_stage = 2
	flow.phase = "COMBAT"
	_expect(Policy.sync_frame(owner, registry) == 1334.0, "stage 2 combat")
	_expect(Policy.apply_stage_entry(owner) == 1334.0, "stage 2 entry")
	if _failures.is_empty():
		print("battle_playfield_width_policy_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
