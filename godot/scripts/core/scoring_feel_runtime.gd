extends RefCounted

# 득점의 손맛 실험 런타임 (설계 조사 제안서 B절, 2026-09-29). 레지스트리 키 "scoring_feel_runtime".
#
# 한 벌의 게임플레이 상태(boss_stagger_state)와 한 벌의 연출(scoring_feel_presentation)을 들고,
# 기존 생산 경로의 네 입구가 이 객체 하나만 부른다.
#   1. 플레이어 패들 타격 — paddle_bounce_event_router.register_player_hit (정타 기력, 흔들림 충전)
#   2. 보스 패들 반환 — paddle_bounce_post_hit_handler 보스 분기 (휘둘림·초식 공 반환 충전)
#   3. 효과 틱 — battle_effects_update_controller (무너짐 발동·연출 시계)
#   4. 득점 초크 포인트 — battle_scene_match_event_driver.handle_score_event (결정타·득점 박자)
# 그리기는 battle_playfield_effects_drawer 가 peek 으로만 부른다(미캐시 = 그릴 것 없음).
# 효과 틱은 B6 보스 적중 예고도 돌린다: boss_hit_telegraph_state 가 창(보스 접촉 24프레임 전)을 재고, 창에 든 첫 틱에만
# boss_hit_telegraph_sources 로 카드 소유자를 읽어, 연출 boss_hit_telegraph_presentation 이 보스 곁에 주홍 표식을 띄운다.
# B7 보스 다음 스킬 게이지도 효과 틱이 몇 틱마다 레일과 같은 카드 목록(boss_next_skill_source)을 읽어
# boss_next_skill_presentation 에 넘긴다(그 카드의 엠블럼은 연출이 엠블럼 카탈로그에서 peek). 그 게이지만 공 아래
# 층(draw_under_ball)에 그린다.
#
# 모든 입구는 ScoringFeelExperiment 가 꺼져 있으면(기본값) 아무것도 바꾸지 않는다.
# 온라인 대전 시뮬레이션은 이 입구들을 지나지 않는다.

const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const BossStaggerState := preload("res://scripts/status/boss_stagger_state.gd")
const ScoringFeelPresentation := preload("res://scripts/effects/scoring_feel_presentation.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# B6 스크립트는 경로로만 들고, 실험 인스턴스가 생길 때(_init) 싣는다. 이 스크립트는 공 경로(event router·post-hit
# handler)가 정적 함수 때문에 늘 preload 하므로, 여기서 preload 하면 실험을 꺼도 B6 와 카드 레일 스펙(구운 표식
# 정적 텍스처)까지 딸려 올라온다. 꺼짐은 꺼짐이어야 한다(누수 0 관문 스모크는 종료 때 실린 것에 민감하다).
const BOSS_HIT_TELEGRAPH_STATE_PATH := "res://scripts/stages/common/boss_hit_telegraph_state.gd"
const BOSS_HIT_TELEGRAPH_SOURCES_PATH := "res://scripts/stages/common/boss_hit_telegraph_sources.gd"
const BOSS_HIT_TELEGRAPH_PRESENTATION_PATH := "res://scripts/effects/boss_hit_telegraph_presentation.gd"
# B7 도 같은 이유로 경로로만 든다(카드 레일 스펙·스테이지 라우터를 실험 인스턴스가 생길 때만 싣는다).
const BOSS_NEXT_SKILL_SOURCE_PATH := "res://scripts/stages/common/boss_next_skill_source.gd"
const BOSS_NEXT_SKILL_PRESENTATION_PATH := "res://scripts/effects/boss_next_skill_presentation.gd"

# B4 정타: 기력 획득이 막히지 않은 일반 타격에서만 얹는 보너스(일반 타격 1회분 50 의 절반).
const SWEET_SPOT_GAUGE_BONUS := 25.0
# B5 기세: 랠리 단계마다 기력 획득 +10%(단계 0~5).
const MOMENTUM_ENERGY_STEP := 0.10
# B1 득점 박자: 스코어보드 두루마리가 덮기 전에 멈춘 필드를 보여 주는 시간.
const SCORE_BEAT_NORMAL_SEC := 0.15
const SCORE_BEAT_MATCH_SEC := 0.30
const SCORE_BEAT_DECISIVE_SEC := 0.40
# B6: 효과 문맥의 ball_size 가 없을 때(산적 방망이 준비와 같은 접촉선 규칙).
const TELEGRAPH_DEFAULT_BALL_SIZE := 10.0
# B7: 카드 목록을 읽는 간격(60fps 프레임 기준). 레일은 매 그리기마다 읽는다. 게이지는 초당 20번이면 충분하고
# 사이는 연출이 부드럽게 잇는다.
const NEXT_SKILL_SAMPLE_FRAMES := 3.0
# B7: 직전 표본에서 이만큼 찼던 카드가 시전·소진되거나 크게 줄면 "나갔다"로 본다. 1층 팽이처럼 준비되는 그 틱에
# 바로 시전하는 카드는 표본에 "준비"가 한 번도 안 찍힌다.
const NEXT_SKILL_FIRE_FILL := 0.85
const NEXT_SKILL_FALLBACK_COLOR := Color(0.95, 0.42, 0.22)

var stagger: Object = BossStaggerState.new()
var presentation: Object = ScoringFeelPresentation.new()
var hit_telegraph: Object = null
var telegraph_presentation: Object = null
var _telegraph_sources: Script = null
var next_skill_presentation: Object = null
var _next_skill_source: Script = null
var _next_skill_sample_frames := NEXT_SKILL_SAMPLE_FRAMES
var _next_skill_card := ""
var _next_skill_card_fill := 0.0
var _next_skill_card_casting := false
var _next_skill_hidden_until_reset := false
var _league_raw := ""
var _last_score_result: Dictionary = {}
var _decisive_serial := 0


func _init() -> void:
	hit_telegraph = (load(BOSS_HIT_TELEGRAPH_STATE_PATH) as Script).new()
	telegraph_presentation = (load(BOSS_HIT_TELEGRAPH_PRESENTATION_PATH) as Script).new()
	_telegraph_sources = load(BOSS_HIT_TELEGRAPH_SOURCES_PATH) as Script
	_next_skill_source = load(BOSS_NEXT_SKILL_SOURCE_PATH) as Script
	next_skill_presentation = (load(BOSS_NEXT_SKILL_PRESENTATION_PATH) as Script).new()


func prewarm_assets_step() -> bool:
	ScoringFeelExperiment.prewarm()
	ScoringFeelPresentation.prewarm_assets()
	telegraph_presentation.prewarm_assets()
	# 엠블럼 텍스처는 여기서 싣지 않는다: 전투 진입 로딩 공통 11단계(BossSkillEmblemCatalog)가 그 층 것을 준비한다.
	next_skill_presentation.prewarm_assets()
	return true


func prewarm_runtime_nodes(_owner: Object) -> void:
	pass


static func is_enabled(feature: String) -> bool:
	return ScoringFeelExperiment.is_enabled(feature)


static func read_rally_tier(deps: Dictionary) -> int:
	return _rally_tier_of(deps.get("ball_intensity", null))


# 효과 경로용: 효과 deps 에는 ball_intensity 가 없다(실으면 기존 소비자 동작이 바뀐다). 문맥의 레지스트리를 peek 한다.
static func read_rally_tier_from_registry(registry: Object) -> int:
	if registry == null or not registry.has_method("get_cached_instance"):
		return 0
	var value: Variant = registry.get_cached_instance("ball_intensity")
	if value is Object and is_instance_valid(value):
		return _rally_tier_of(value)
	return 0


static func _rally_tier_of(intensity: Object) -> int:
	if intensity != null and intensity.has_method("get_rally_tier"):
		return clampi(int(intensity.get_rally_tier()), 0, 5)
	return 0


static func momentum_energy_multiplier(rally_tier: int) -> float:
	return 1.0 + MOMENTUM_ENERGY_STEP * float(clampi(rally_tier, 0, 5))


# 기세(B5)가 켜져 있으면 현재 랠리 단계, 아니면 0. compute_gauge_gain_per_hit 의 선택 인자로 들어간다.
static func resolve_momentum_tier(deps: Dictionary) -> int:
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_MOMENTUM):
		return 0
	return read_rally_tier(deps)


static func find(registry: Object) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance("scoring_feel_runtime")


static func peek(registry: Object) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance("scoring_feel_runtime")
	if value is Object and is_instance_valid(value):
		return value
	return null


# 1. 플레이어 패들 타격(공 경로). 반환 = 기력에 더할 정타 보너스.
# gauge_awarded: 이번 타격이 기력 획득 게이트(드라이브·파워·활주·아이필 등)를 통과했는가.
func on_player_paddle_hit(
	ball_pos: Vector2,
	hit_pos: float,
	gauge_awarded: bool,
	context: Dictionary,
	deps: Dictionary
) -> float:
	var bonus := 0.0
	var sweet: bool = absf(hit_pos) < BossStaggerState.SWEET_SPOT_THRESHOLD
	if sweet and gauge_awarded and ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_SWEET_SPOT):
		bonus = SWEET_SPOT_GAUGE_BONUS
		presentation.trigger_sweet_spot(ball_pos)
		var audio: Object = deps.get("audio", null)
		if audio != null and audio.has_method("play_sweet_spot_accent"):
			audio.play_sweet_spot_accent(ball_pos.x)
	if ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_STAGGER):
		_sync_league(str(context.get("ai_mode", "champion")))
		stagger.note_player_paddle_hit(
			hit_pos,
			_boss_center_x(context),
			BossStaggerState.is_boss_debuffed(deps.get("status_effect_state", null)),
			read_rally_tier(deps)
		)
	return bonus


# 2. 보스 패들 반환(공 경로). skill_shot = 들어온 공이 드라이브·파워 스매시였는가.
func on_boss_paddle_return(skill_shot: bool, context: Dictionary, deps: Dictionary) -> void:
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_STAGGER):
		return
	_sync_league(str(context.get("ai_mode", "champion")))
	stagger.note_boss_return(
		_boss_center_x(context),
		float(context.get("width", PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH)),
		skill_shot,
		read_rally_tier(deps)
	)


# 3. 효과 틱(프레임당 1회). hitstop_active 면 연출 시계만 돌리고 게임플레이 판정은 쉰다.
func update(delta: float, context: Dictionary, deps: Dictionary, hitstop_active: bool = false) -> void:
	var stagger_on: bool = ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_STAGGER)
	var feedback: Object = deps.get("feedback", null)
	if stagger_on and not hitstop_active:
		_sync_league(str(context.get("ai_mode", "champion")))
		var ball_vel: Vector2 = _as_vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
		var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
		var boss_size: Vector2 = _effects_boss_size(context)
		# 헬렐레가 무너짐 타구의 비행을 덮도록 접촉선까지 남은 프레임을 넘긴다(B6 예고와 같은 접촉선 식).
		var flight_frames: float = hit_telegraph.frames_to_boss_contact(
			_as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO),
			ball_vel,
			float(context.get("ball_size", TELEGRAPH_DEFAULT_BALL_SIZE)),
			boss_pos,
			boss_size
		)
		var break_started: bool = stagger.update(
			delta,
			ball_vel.y,
			_is_ball_live(context, deps),
			deps.get("status_effect_state", null),
			read_rally_tier_from_registry(context.get("registry", null)),
			flight_frames
		)
		if break_started:
			var boss_center: Vector2 = boss_pos + boss_size * 0.5
			presentation.trigger_break(boss_center)
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_posture_break_accent"):
				audio.play_posture_break_accent(boss_center.x)
	var gauge_wanted: bool = stagger_on and (stagger.get_value() > 0.0 or stagger.is_pending_break())
	presentation.update(delta, feedback, gauge_wanted)
	if ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_HIT_TELEGRAPH) and not hitstop_active:
		_update_hit_telegraph(delta, context, deps)
	telegraph_presentation.update(delta)
	var next_skill_on: bool = ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_BOSS_NEXT_SKILL)
	if next_skill_on and not hitstop_active:
		_update_next_skill(delta, context, deps)
	next_skill_presentation.update(delta, next_skill_on and not _next_skill_hidden_until_reset)


# 3b. B6 보스 적중 예고. 게임플레이를 읽기만 한다. 경타 정지(hitstop) 동안은 공이 서 있으니 창 판정도 쉰다.
func _update_hit_telegraph(delta: float, context: Dictionary, deps: Dictionary) -> void:
	var boss_size: Vector2 = _effects_boss_size(context)
	var needs_read: bool = hit_telegraph.step_window(
		maxf(0.0, delta) * 60.0,
		_as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO),
		_as_vector2(context.get("ball_vel", Vector2.ZERO), Vector2.ZERO),
		float(context.get("ball_size", TELEGRAPH_DEFAULT_BALL_SIZE)),
		_as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO),
		boss_size,
		_is_ball_live(context, deps)
	)
	if needs_read:
		hit_telegraph.commit_evaluation(
			_telegraph_sources.resolve_armed_card(context, context.get("registry", null) as Object, deps)
		)
	telegraph_presentation.set_armed(hit_telegraph.is_armed(), hit_telegraph.get_approach(), hit_telegraph.get_side())


# 3c. B7 보스 다음 스킬 게이지. 게임플레이를 읽기만 한다. 레일과 같은 카드 목록을 NEXT_SKILL_SAMPLE_FRAMES 마다 읽어
# 다음 카드·채움·준비·시전을 넘긴다.
func _update_next_skill(delta: float, context: Dictionary, deps: Dictionary) -> void:
	next_skill_presentation.set_anchor(
		_as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO),
		_effects_boss_size(context),
		float(context.get("width", PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	)
	_next_skill_sample_frames += maxf(0.0, delta) * 60.0
	if _next_skill_sample_frames < NEXT_SKILL_SAMPLE_FRAMES:
		return
	_next_skill_sample_frames = 0.0
	var registry: Object = context.get("registry", null) as Object
	var rail: Dictionary = {}
	if not _next_skill_hidden_until_reset:
		rail = _next_skill_source.read_rail(context, deps, registry)
	var skills: Array = rail.get("skills", [])
	var entry: Dictionary = _next_skill_source.pick_next(skills)
	var fired := false
	if not _next_skill_card.is_empty() and not _next_skill_card_casting and _next_skill_card_fill >= NEXT_SKILL_FIRE_FILL:
		var previous: Dictionary = _next_skill_source.find_entry(skills, _next_skill_card)
		if not previous.is_empty() and (
			bool(_next_skill_source.is_casting(previous))
			or bool(_next_skill_source.is_spent(previous))
			or float(_next_skill_source.fill_of(previous)) < _next_skill_card_fill - 0.5
		):
			fired = true
	var card_id := str(entry.get("id", ""))
	var has_card: bool = not entry.is_empty()
	var fill: float = float(_next_skill_source.fill_of(entry))
	var casting: bool = has_card and bool(_next_skill_source.is_casting(entry))
	next_skill_presentation.ingest(
		card_id,
		fill,
		has_card and bool(_next_skill_source.is_ready(entry)),
		casting,
		_next_skill_source.color_of(entry, NEXT_SKILL_FALLBACK_COLOR),
		has_card and bool(_next_skill_source.is_hit_trigger(entry)),
		float(_next_skill_source.trigger_marker_intensity(entry)) if has_card else 0.0,
		fired
	)
	_next_skill_card = card_id
	_next_skill_card_fill = fill
	_next_skill_card_casting = casting


# 4a. 득점 초크 포인트, 점수 흐름(match_flow_driver)보다 먼저. 상태를 바꾸지 않고 "결정타 자리였는가"만 본다.
# 취소 경로(오딘·반칙 호루라기·부활)는 흐름 안에서 reset_ball 로 상태이상을 지우므로 먼저 읽어야 한다.
func capture_score(scoring_side: String, registry: Object) -> bool:
	if scoring_side != "player":
		return false
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_STAGGER):
		return false
	var status_effect_state: Object = null
	if registry != null and registry.has_method("get_instance"):
		status_effect_state = registry.get_instance("status_effect_state")
	return bool(stagger.is_decisive_window(status_effect_state))


# 4b. 점수가 받아들여져 스코어보드가 막 선 뒤 한 번(취소된 득점에는 부르지 않는다).
# 반환 = {"decisive": bool, "beat_sec": float}.
func commit_score(scoring_side: String, decisive: bool, owner: Object, registry: Object) -> Dictionary:
	_last_score_result = {"decisive": false, "beat_sec": 0.0, "scoring_side": scoring_side}
	var scoreboard_state: Object = null
	if registry != null and registry.has_method("get_instance"):
		scoreboard_state = registry.get_instance("scoreboard_state")
	var match_finished: bool = (
		scoreboard_state != null
		and scoreboard_state.has_method("has_pending_game_reset")
		and bool(scoreboard_state.has_pending_game_reset())
	)
	var decisive_applied := false
	if ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_STAGGER):
		decisive_applied = decisive and scoring_side == "player"
		stagger.resolve_score(scoring_side, decisive_applied)
		if decisive_applied:
			_apply_decisive_blow(owner, registry, match_finished)
		if match_finished:
			stagger.clear_for_match_end()
	# B7: 경기가 끝나면(승패 무관) 다음 전투 경계(reset)까지 게이지를 숨긴다. 쓰러진 보스 곁·탑 지도에 남지 않게.
	if match_finished:
		_next_skill_hidden_until_reset = true
	_last_score_result["decisive"] = decisive_applied
	_last_score_result["beat_sec"] = apply_score_beat(scoreboard_state, decisive_applied)
	return _last_score_result


# 득점 박자(B1). 스코어보드가 이번 득점으로 막 시작했을 때만 건다.
func apply_score_beat(scoreboard_state: Object, decisive: bool) -> float:
	if not ScoringFeelExperiment.is_enabled(ScoringFeelExperiment.FEATURE_SCORE_BEAT):
		return 0.0
	if scoreboard_state == null or not scoreboard_state.has_method("set_impact_hold"):
		return 0.0
	if not scoreboard_state.has_method("is_active") or not bool(scoreboard_state.is_active()):
		return 0.0
	var hold: float = SCORE_BEAT_NORMAL_SEC
	if decisive:
		hold = SCORE_BEAT_DECISIVE_SEC
	elif scoreboard_state.has_method("has_pending_game_reset") and bool(scoreboard_state.has_pending_game_reset()):
		hold = SCORE_BEAT_MATCH_SEC
	scoreboard_state.set_impact_hold(hold)
	return hold


# 결정타 보상과 연출: 기력 가득, 골라인 금빛·문구, 징.
# 기력은 공 경로 스냅샷이 이미 소유자에 적용된 뒤(득점 콜백)라 여기서 쓴 값이 환불되지 않는다(GRT-049).
func _apply_decisive_blow(owner: Object, registry: Object, match_finished: bool) -> void:
	_decisive_serial += 1
	var gauge_max: float = float(BattleSceneOwnerReader.get_value(owner, "special_gauge_max", 500.0))
	if owner != null and gauge_max > 0.0:
		owner.set("special_gauge", gauge_max)
	var ball_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "ball_pos", Vector2.ZERO)
	presentation.trigger_decisive(ball_pos, PlayfieldWidthPolicy.get_width(owner))
	# 매치를 끝내는 결정타는 이미 stage clear 징이 울린다. 두 번 치지 않는다.
	if match_finished or registry == null or not registry.has_method("get_instance"):
		return
	var audio: Object = registry.get_instance("game_audio")
	if audio != null and audio.has_method("play_decisive_blow_gong"):
		audio.play_decisive_blow_gong()


func draw(canvas: CanvasItem, shake_offset: Vector2, draw_context: Dictionary) -> int:
	if canvas == null:
		return 0
	var feel_visible: bool = presentation.has_visible_work()
	var telegraph_visible: bool = telegraph_presentation.has_visible_work()
	if not feel_visible and not telegraph_visible:
		return 0
	var boss_pos: Vector2 = render_boss_pos(draw_context)
	var boss_size: Vector2 = _as_vector2(draw_context.get("boss_paddle_size", Vector2.ZERO), Vector2.ZERO)
	var drawn := 0
	if telegraph_visible:
		drawn += int(telegraph_presentation.draw(
			canvas,
			shake_offset,
			boss_pos,
			boss_size,
			float(draw_context.get("width", PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
		))
	if feel_visible:
		drawn += int(presentation.draw(
			canvas,
			shake_offset,
			boss_pos,
			boss_size,
			stagger.get_fill_ratio(),
			stagger.is_pending_break()
		))
	return drawn


# B7 게이지는 공 아래 층에 따로 그린다(battle_playfield_effects_drawer.draw_scoring_feel_under_ball, 배우 바로 다음).
func draw_under_ball(canvas: CanvasItem, shake_offset: Vector2, draw_context: Dictionary) -> int:
	if canvas == null or next_skill_presentation == null or not next_skill_presentation.has_visible_work():
		return 0
	if bool(draw_context.get("boss_defeated_by_health", false)):
		return 0
	return int(next_skill_presentation.draw(
		canvas,
		shake_offset,
		render_boss_pos(draw_context),
		_as_vector2(draw_context.get("boss_paddle_size", Vector2.ZERO), Vector2.ZERO),
		float(draw_context.get("width", PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	))


# 리셋·취소·스테이지 전환(전투 경계). 득점 직후의 서브 리셋에서는 부르지 않는다.
func reset() -> void:
	stagger.reset()
	presentation.clear()
	hit_telegraph.reset()
	telegraph_presentation.clear()
	_last_score_result = {}
	next_skill_presentation.clear()
	_next_skill_card = ""
	_next_skill_card_fill = 0.0
	_next_skill_card_casting = false
	_next_skill_sample_frames = NEXT_SKILL_SAMPLE_FRAMES
	_next_skill_hidden_until_reset = false


func get_last_score_result() -> Dictionary:
	return _last_score_result


func get_decisive_serial() -> int:
	return _decisive_serial


# 게이지는 보스 스프라이트와 같은 보간 위치를 따라야 고주사율에서 띠가 보스보다 한 틱 늦게 계단지지 않는다.
# battle_draw_actor_context._get_render_boss_pos 와 같은 식(이전 물리 위치 → 현재 위치, 수동 보간 비율).
static func render_boss_pos(draw_context: Dictionary) -> Vector2:
	var current: Vector2 = _as_vector2(draw_context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	if not bool(draw_context.get("boss_render_interpolation_enabled", true)):
		return current
	var previous: Vector2 = _as_vector2(draw_context.get("boss_pos_prev", current), current)
	var last_physics_usec: int = int(draw_context.get("boss_interp_last_physics_usec", 0))
	var fraction: float = 1.0
	if last_physics_usec <= 0:
		fraction = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	else:
		var tick_usec: float = 1000000.0 / maxf(1.0, float(Engine.physics_ticks_per_second))
		fraction = clampf(float(Time.get_ticks_usec() - last_physics_usec) / tick_usec, 0.0, 1.0)
	return previous.lerp(current, fraction)


func _sync_league(raw: String) -> void:
	if raw == _league_raw:
		return
	_league_raw = raw
	stagger.configure_league(raw)


# 효과 문맥은 보스 크기를 폭·히트박스 높이 두 키로 싣는다(공 문맥의 boss_paddle_size 와 다르다).
static func _effects_boss_size(context: Dictionary) -> Vector2:
	return Vector2(
		maxf(1.0, float(context.get("boss_paddle_width", 100.0))),
		maxf(1.0, float(context.get("boss_hitbox_height", 40.0)))
	)


func _boss_center_x(context: Dictionary) -> float:
	var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	return boss_pos.x + boss_size.x * 0.5


func _is_ball_live(context: Dictionary, deps: Dictionary) -> bool:
	if not bool(context.get("ball_active", false)):
		return false
	if bool(context.get("waiting_for_serve", false)):
		return false
	var scoreboard_state: Object = deps.get("scoreboard_state", null)
	if scoreboard_state != null and scoreboard_state.has_method("is_active") and bool(scoreboard_state.is_active()):
		return false
	return true


static func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return fallback
