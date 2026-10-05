extends RefCounted

# 즉살 연출 상태(2026-10-05). 레지스트리 모듈 "instant_kill_state".
# 사용자 "보스가 공을 바로앞에 두고있을 때 회천비륜으로 공을 맞추거나, 세린의 선풍각으로 공을 맞췄을 때 공이 보스 뒤로
# 넘어가면서 보스가 패배하잖아. 그런 경우에는 '즉살!' 이라는 연출이 뜨게" → "이런 득점이 나올때마다 띄우는걸로".
#
# 흐름:
#   1. 공 타격: 회천비륜 방패·선풍각이 공을 친 순간 instant_kill_shot_rules.record_skill_hit 가 "보스 코앞에서 보스를 관통하는
#      길로 쳤는가"를 보고 ball_intensity 에 후보를 남긴다.
#   2. 득점 초크 포인트(battle_scene_match_event_driver.handle_score_event):
#      capture_score(점수 흐름 앞) — 플레이어 득점이고 후보 뒤로 다른 접촉이 없으면(보스가 막았다면 보스 접촉이 등록된다)
#      후보를 잡는다. 어느 쪽 득점이든 후보는 여기서 소비한다.
#      commit_score(점수 흐름 뒤) — 점수가 받아들여져 득점판이 막 섰을 때만: 연출을 시작하고, 득점판 두루마리를 연출 길이만큼
#      세우고(set_impact_hold), 결승점이 아니면 결정타 징(조금 높은 징)을 친다(결승점은 스테이지 클리어 징이 이미 울린다).
#   3. 효과 갱신(battle_effects_update_controller, 득점판 중에도 돈다)이 update 로 시계를 돌리고 결정적 셰이크를 민다.
#   4. 필드 효과 그리기(battle_playfield_effects_drawer.sync_instant_kill)가 호스트에 배치를 넘긴다.
#
# 표시 전용: 판정·점수·공·게임플레이 RNG 를 건드리지 않는다(셰이크는 결정적 채널, 흩어짐은 회차 시드 해시).
# 생명주기(GRT-062): 리셋·취소·스테이지 전환(match_reset_controller)에서 clear(). 득점 직후 서브 리셋에서는 지우지 않는다
# (연출은 그보다 먼저, 두루마리를 세워 둔 동안 끝난다).
# 프리웜(GRT-003/063): 회천비륜·선풍각을 쓰는 캐릭터(한미량·세린)의 부트 선택 캐릭터 모듈이 텍스처·셰이더 재질·호스트
# 노드 그래프를 만들고 전투 캔버스에 붙인다. 그리기 경로는 붙이기만 한다.

const FxHost := preload("res://scripts/effects/instant_kill_fx_host.gd")
const Renderer := preload("res://scripts/effects/instant_kill_renderer.gd")
const Rules := preload("res://scripts/ball/instant_kill_shot_rules.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")

const FX_HOST_NAME := FxHost.HOST_NAME
# 득점판 두루마리를 세워 두는 시간 = 연출 길이(박자표 끝에서 두루마리가 이어 받는다).
const SCOREBOARD_HOLD_SEC: float = Renderer.FRAME_TOTAL / 60.0
# 보스 그림 시각 중심 = 히트박스 중심 + 이 값(스테이지 1~4 는 보스별 값, 그 밖은 공용 25).
const STAGE_BOSS_VISUAL_CENTER_Y_OFFSET := {1: 25.0, 2: 31.0, 3: 31.0, 4: 34.0}
const DEFAULT_BOSS_VISUAL_CENTER_Y_OFFSET := 25.0
const DEFAULT_BOSS_SIZE := Vector2(100.0, 40.0)
const SKILL_NAME_KO := {
	Rules.SOURCE_SHIELD_KITING: "회천비륜",
	Rules.SOURCE_SHADOW_STEP: "선풍각",
}

# 결정적 셰이크: 가른 선에 수직으로 한 번 크게, 낙관이 내려앉을 때 아래로 한 번 작게.
const SHAKE_PEAK_PX := 9.0
const SHAKE_FREQ_HZ := 12.0
const SHAKE_DECAY := 9.5
const SHAKE_SEC := 0.34
const STAMP_SHAKE_PEAK_PX := 3.6
const STAMP_SHAKE_DECAY := 16.0
const STAMP_SHAKE_SEC := 0.16

# 호스트가 state.get 으로 읽는 공개 필드.
var active := false
var frame := 0.0
var serial := 0
var last_update_msec := 0
var source := ""
var caption := ""
var match_finished := false
var field_width := 760.0
var hit_pos := Vector2.ZERO
var hit_vel := Vector2.ZERO
var pierce := Vector2.ZERO
var dir := Vector2.UP
var stroke_start := Vector2.ZERO
var stroke_end := Vector2.ZERO
var boss_center := Vector2.ZERO
var stamp_center := Vector2.ZERO

var _trigger_count := 0
# 득점판 두루마리 대기는 process 시간으로, 이 시계는 물리 틱으로 흐른다. 둘이 어긋나도(물리 따라잡기 상한 등) 연출이
# 끝나기 전에 두루마리가 덮지 않게, 대기가 아직 걸려 있는 동안은 남은 연출 길이만큼 늘려 둔다.
var _scoreboard_ref: WeakRef = null
var _fx_host: Node = null
var _fx_host_add_pending := false
var _skill_configs: Dictionary = {}


# ---------------------------------------------------------------- 부트 프리웜

func prewarm_assets() -> void:
	FxHost.prewarm_assets()


# 선택 캐릭터 런타임 프리웜(battle_boot_resource_prewarm_controller)이 전투 캔버스(owner)로 부른다.
# 호스트가 전투 캔버스와 함께 사라졌으면 다시 만든다(GRT-063).
func prewarm_runtime_nodes(owner: Object) -> void:
	FxHost.prewarm_assets()
	if not _is_valid_fx_host():
		_fx_host = FxHost.new()
		_fx_host.name = FX_HOST_NAME
		_fx_host_add_pending = false
		_fx_host.call("prewarm_node_pipeline")
	if owner is Node and is_instance_valid(owner) and (owner as Node).is_inside_tree():
		_attach_fx_host(owner as Node)


func get_pipeline_status() -> Dictionary:
	return {
		"assets_ready": FxHost.is_assets_ready(),
		"host_prewarmed": _is_valid_fx_host() and bool(_fx_host.call("has_runtime_nodes")),
		"host_attached": _is_valid_fx_host() and _fx_host.is_inside_tree(),
		"host_add_pending": _fx_host_add_pending,
	}


func get_fx_host() -> Node:
	return _fx_host if _is_valid_fx_host() else null


# ---------------------------------------------------------------- 득점 초크 포인트

# 4a. 점수 흐름(match_flow_driver)보다 먼저. 후보는 어느 쪽 득점이든 여기서 소비한다.
func capture_score(scoring_side: String, registry: Object) -> Dictionary:
	var intensity: Object = _peek(registry, "ball_intensity")
	if intensity == null or not intensity.has_method("peek_instant_kill_candidate"):
		return {}
	var candidate: Dictionary = {}
	if scoring_side == "player":
		candidate = intensity.peek_instant_kill_candidate()
	if intensity.has_method("clear_instant_kill_candidate"):
		intensity.clear_instant_kill_candidate()
	if candidate.is_empty() or not Rules.is_known_source(str(candidate.get("source", ""))):
		return {}
	candidate["scoreboard_was_active"] = _is_scoreboard_active(registry)
	return candidate


# 4b. 점수가 받아들여져 득점판이 막 섰을 때만(취소된 득점·득점판 없는 경로는 연출하지 않는다). 반환 = 발동했는가.
func commit_score(capture: Dictionary, owner: Object, registry: Object) -> bool:
	if capture.is_empty() or bool(capture.get("scoreboard_was_active", true)):
		return false
	var scoreboard: Object = _peek(registry, "scoreboard_state")
	if scoreboard == null or not scoreboard.has_method("is_active") or not bool(scoreboard.is_active()):
		return false
	var finished: bool = scoreboard.has_method("has_pending_game_reset") and bool(scoreboard.has_pending_game_reset())
	trigger(_build_trigger_data(capture, owner, finished))
	if scoreboard.has_method("set_impact_hold"):
		var existing: float = float(scoreboard.get_impact_hold_remaining()) if scoreboard.has_method("get_impact_hold_remaining") else 0.0
		scoreboard.set_impact_hold(maxf(existing, SCOREBOARD_HOLD_SEC))
		_scoreboard_ref = weakref(scoreboard)
	if not finished:
		var audio: Object = _peek(registry, "game_audio")
		if audio != null and audio.has_method("play_decisive_blow_gong"):
			audio.play_decisive_blow_gong()
	return true


func _build_trigger_data(capture: Dictionary, owner: Object, finished: bool) -> Dictionary:
	var boss_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "boss_pos", Vector2.ZERO)
	var boss_size := Vector2(
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_paddle_width", DEFAULT_BOSS_SIZE.x))),
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "boss_hitbox_height", DEFAULT_BOSS_SIZE.y)))
	)
	var stage := int(BattleSceneOwnerReader.get_value(owner, "current_stage", 1))
	var offset_y: float = float(STAGE_BOSS_VISUAL_CENTER_Y_OFFSET.get(stage, DEFAULT_BOSS_VISUAL_CENTER_Y_OFFSET))
	var boss_rect := Rect2(boss_pos, boss_size)
	return {
		"source": str(capture.get("source", "")),
		"hit_pos": _as_vector2(capture.get("hit_pos", Vector2.ZERO)),
		"hit_vel": _as_vector2(capture.get("hit_vel", Vector2.UP)),
		"boss_rect": boss_rect,
		"boss_center": boss_rect.get_center() + Vector2(0.0, offset_y),
		"field_width": PlayfieldWidthPolicy.get_width(owner),
		"match_finished": finished,
		"caption": resolve_skill_caption(str(capture.get("source", ""))),
	}


# ---------------------------------------------------------------- 연출 시계

func trigger(data: Dictionary) -> void:
	source = str(data.get("source", ""))
	caption = str(data.get("caption", ""))
	match_finished = bool(data.get("match_finished", false))
	field_width = maxf(1.0, float(data.get("field_width", 760.0)))
	hit_pos = _as_vector2(data.get("hit_pos", Vector2.ZERO))
	hit_vel = _as_vector2(data.get("hit_vel", Vector2.UP))
	var boss_rect_value: Variant = data.get("boss_rect", Rect2())
	var boss_rect: Rect2 = boss_rect_value if boss_rect_value is Rect2 else Rect2()
	var center := _as_vector2(data.get("boss_center", boss_rect.get_center()))
	var geometry: Dictionary = Renderer.build_geometry(hit_pos, hit_vel, boss_rect, center, field_width)
	pierce = _as_vector2(geometry.get("pierce"))
	dir = _as_vector2(geometry.get("dir"))
	stroke_start = _as_vector2(geometry.get("start"))
	stroke_end = _as_vector2(geometry.get("end"))
	boss_center = _as_vector2(geometry.get("boss_center"))
	stamp_center = _as_vector2(geometry.get("stamp_center"))
	frame = 0.0
	serial += 1
	_trigger_count += 1
	last_update_msec = Time.get_ticks_msec()
	active = true


# 프레임당 1회(효과 갱신 경로, feedback.update 리셋 뒤). 셰이크는 결정적 채널로만 민다.
func update(delta: float, feedback: Object = null) -> void:
	if not active:
		return
	frame += maxf(0.0, delta) * 60.0
	last_update_msec = Time.get_ticks_msec()
	if frame >= Renderer.FRAME_TOTAL:
		clear()
		return
	_keep_scoreboard_held()
	_push_shake(feedback)


func has_visible_work() -> bool:
	return active


func clear() -> void:
	active = false
	frame = 0.0
	_scoreboard_ref = null
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.call("set_active", false)


func get_trigger_count() -> int:
	return _trigger_count


func get_debug_state() -> Dictionary:
	return {
		"active": active,
		"frame": frame,
		"serial": serial,
		"source": source,
		"caption": caption,
		"match_finished": match_finished,
		"pierce": pierce,
		"dir": dir,
		"stroke_start": stroke_start,
		"stroke_end": stroke_end,
		"boss_center": boss_center,
		"stamp_center": stamp_center,
		"trigger_count": _trigger_count,
	}


# 두루마리 대기가 아직 걸려 있을 때만 남은 연출 길이까지 늘린다(이미 풀려 흐르기 시작한 두루마리는 세우지 않는다).
func _keep_scoreboard_held() -> void:
	var board: Object = _scoreboard_ref.get_ref() as Object if _scoreboard_ref != null else null
	if board == null or not board.has_method("get_impact_hold_remaining") or not board.has_method("set_impact_hold"):
		return
	var held: float = float(board.get_impact_hold_remaining())
	if held <= 0.0:
		return
	var remaining: float = (Renderer.FRAME_TOTAL - frame) / 60.0
	if remaining > held:
		board.set_impact_hold(remaining)


func _push_shake(feedback: Object) -> void:
	if feedback == null or not feedback.has_method("push_fixed_shake_offset"):
		return
	var t: float = frame / 60.0
	var offset := Vector2.ZERO
	if t < SHAKE_SEC:
		var across := Vector2(-dir.y, dir.x)
		offset += across * SHAKE_PEAK_PX * exp(-SHAKE_DECAY * t) * sin(TAU * SHAKE_FREQ_HZ * t)
	var land_t: float = t - Renderer.STAMP_LAND / 60.0
	if land_t >= 0.0 and land_t < STAMP_SHAKE_SEC:
		offset += Vector2(0.0, STAMP_SHAKE_PEAK_PX * exp(-STAMP_SHAKE_DECAY * land_t) * cos(TAU * SHAKE_FREQ_HZ * land_t))
	if offset.length_squared() > 0.0001:
		feedback.push_fixed_shake_offset(offset)


# ---------------------------------------------------------------- 그리기 경로(필드 효과 드로어가 부른다)

# layout: battle_playfield_effects_drawer._build_node_fx_layout(game_offset / render_scale / width / mirrored).
func sync_fx_host(canvas: Object, layout: Dictionary, shake_offset: Vector2, quality: float = 1.0) -> bool:
	if not active or not (canvas is Node):
		return false
	if not _is_valid_fx_host():
		return false
	var parent := canvas as Node
	if not _fx_host.is_inside_tree() or not BattleFxRegistry.is_host_on_canvas(_fx_host, parent):
		_attach_fx_host(parent)
		if not _fx_host.is_inside_tree():
			return false
	_fx_host_add_pending = false
	layout["shake_offset"] = shake_offset
	layout["quality"] = quality
	_fx_host.call("sync_state", self, layout)
	return true


func hide_fx_host() -> void:
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.call("set_active", false)


# ---------------------------------------------------------------- 무공 이름

# 득점 때 한 번: 친 무공의 이름을 지금 언어로(스킬 설정의 현지화 경로 그대로).
func resolve_skill_caption(skill_source: String) -> String:
	var fallback: String = str(SKILL_NAME_KO.get(skill_source, ""))
	if fallback == "":
		return ""
	var config: Object = _skill_configs.get(skill_source, null)
	if config == null:
		config = SmasherSkillConfig.new() if skill_source == Rules.SOURCE_SHIELD_KITING else ViperSkillConfig.new()
		_skill_configs[skill_source] = config
	if config == null or not config.has_method("get_skill_data"):
		return fallback
	var data: Variant = config.call("get_skill_data", skill_source)
	if data is Dictionary:
		var name_text := str((data as Dictionary).get("korean", ""))
		if name_text != "":
			return name_text
	return fallback


# ---------------------------------------------------------------- 내부

func _attach_fx_host(parent: Node) -> void:
	if not _is_valid_fx_host() or _fx_host_add_pending:
		return
	_fx_host_add_pending = true
	_fx_host.call("attach_to_canvas", parent, true)


func _is_valid_fx_host() -> bool:
	return _fx_host != null and is_instance_valid(_fx_host) and not _fx_host.is_queued_for_deletion()


func _is_scoreboard_active(registry: Object) -> bool:
	var scoreboard: Object = _peek(registry, "scoreboard_state")
	return scoreboard != null and scoreboard.has_method("is_active") and bool(scoreboard.is_active())


func _peek(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if value is Object and is_instance_valid(value):
		return value as Object
	return null


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO
