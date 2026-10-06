extends RefCounted

## 지굴왕 비전 · 땅굴파기 (정본: docs/molewang_vision_tunnel_raid_plan.md).
##
## 플레이어가 땅을 파고 들어가 보스 발밑에서 솟아 들이받는다(보스 기절·넉백).
## 잠행 내내 player_pos 는 발동 자리 그대로다. 플레이어는 땅속에 있어 물리 자리가
## 없고, 그림만 경로를 따라간다. 그래서 player_pos 를 읽는 소비자(수호령, HUD 바,
## 게이지)는 손대지 않는다. 막기 불가는 is_player_guard_available() 하나로 공 경로와
## 수호령 소비자에 싣는다. 비운 골문은 판 자리에서 튄 바위벽이 보스가 친 공만
## 되받아친다.

const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const MolewangVisionChosikRenderer := preload(
	"res://scripts/characters/molewang_vision_chosik_renderer.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Stage2AudioRouter := preload("res://scripts/stages/stage2/stage2_audio_router.gd")
const Stage2PillarAssets := preload("res://scripts/stages/stage2/stage2_pillar_assets.gd")
const Stage2QuakeRockDropState := preload(
	"res://scripts/stages/stage2/stage2_quake_rock_drop_state.gd"
)
const Stage2RockFeedbackCoordinator := preload(
	"res://scripts/stages/stage2/stage2_rock_feedback_coordinator.gd"
)
const Stage2RockFragmentMotionState := preload(
	"res://scripts/stages/stage2/stage2_rock_fragment_motion_state.gd"
)
const Stage2RockVisualFactory := preload(
	"res://scripts/stages/stage2/stage2_rock_visual_factory.gd"
)
const Stage2TunnelBurstRockPayloadFactory := preload(
	"res://scripts/stages/stage2/stage2_tunnel_burst_rock_payload_factory.gd"
)
const Stage2WaterCannonPayloadFactory := preload(
	"res://scripts/stages/stage2/stage2_water_cannon_payload_factory.gd"
)

const SKILL_ID := CommonSkillCatalog.MOLEWANG_VISION_TUNNEL_RAID_ID
const COST := CommonSkillCatalog.MOLEWANG_VISION_TUNNEL_RAID_COST
const BASE_COOLDOWN_SEC := CommonSkillCatalog.MOLEWANG_VISION_TUNNEL_RAID_COOLDOWN
const STATUS_SOURCE := "molewang_vision_tunnel_raid"

const PHASE_IDLE := "idle"
const PHASE_DIG := "dig"
const PHASE_TRAVEL := "travel"
const PHASE_EMERGE := "emerge"
const PHASE_RETURN := "return"
const PHASE_SURFACE := "surface"
# 🔶 기본안. 원본(0.50/0.67/0.50/0.83)보다 짧다: 보스는 골문을 비워도 플레이어가
# 늦게 받아치지만, 플레이어가 비운 2.5초는 실점으로 바로 이어진다.
# 땅속 전진(travel)·후진(return) 속도는 기본 0.50초 길의 1.3배다(사용자 2026-10-06 "전진속도,
# 후진속도 30%증가"). 같은 거리를 1/1.3 시간에 가므로 각 0.385초, 잠행 합은 1.90 → 1.67초.
const TUNNEL_SPEED_MULTIPLIER := 1.3
const DIG_SEC := 0.30
const TRAVEL_SEC := 0.50 / TUNNEL_SPEED_MULTIPLIER
const EMERGE_SEC := 0.40
const RETURN_SEC := 0.50 / TUNNEL_SPEED_MULTIPLIER
const SURFACE_SEC := 0.20
const TRIP_TOTAL_SEC := DIG_SEC + TRAVEL_SEC + EMERGE_SEC + RETURN_SEC + SURFACE_SEC
# emerge 안의 박자: 0~RISE 솟기, RISE~SINK 버티기, SINK~1 다시 가라앉기.
const EMERGE_RISE_END := 0.40
const EMERGE_SINK_START := 0.65
# 솟는 몸이 이만큼 올라왔을 때 들이받는 박자(흙 터짐·흔들림·타격음)가 난다.
const EMERGE_STRIKE_BEAT := 0.55
# 박자에 맞춰 몸을 위로 짧게 치솟게 해 머리로 들이받는다(그림만, 자르는 지면선은 그대로).
# 보스·캐릭터마다 몸 키가 달라 지면선 하나로는 머리를 보스 발끝에 딱 맞출 수 없어서 둔다. 🔶
const EMERGE_LUNGE_PX := 22.0
# 보스 히트박스(머리 높이) 아래 변에서 솟는 지면선까지. 보스 몸은 히트박스 아래로 내려와 있고
# 나중에 그려지므로, 90 이면 솟은 몸이 통째로 보스 뒤에 숨었다(실창 캡처 10/05). 몸(약 160 유닛)의
# 머리가 보스 발끝에 맞닿아 아래에서 들이받는 높이로 둔다(190 은 화면에서 30px 떠 보였다). 🔶
const EMERGE_GROUND_DROP := 170.0
# 흙더미·먼지·땅속 머리가 놓이는 지면선. 액터 렌더러는 실제 시트의 아래 여백으로 몸을 자르고,
# 이 상태는 캐릭터 시트의 보통 발끝(본체 rect 아랫변 = 패들 하단 + 12 에서 아래 여백 약 30 위)에
# 둔다. 몸을 자르는 선은 액터 렌더러가, 흙 그림이 놓이는 선은 여기서 정한다.
const SPRITE_FEET_ABOVE_PADDLE_BOTTOM := 18.0
# 원본 땅굴파기가 플레이어에게 거는 값 그대로(기절 60프레임, 넉백 14, 18프레임, 감쇠 0.90).
const BOSS_STUN_FRAMES := 60.0
const BOSS_KNOCKBACK_SPEED := 14.0
const BOSS_KNOCKBACK_FRAMES := 18.0
const BOSS_KNOCKBACK_DECAY := 0.90
const TRAVEL_MOUND_COUNT := 8
const MAX_MOUNDS := 14
const MOUND_LIFE_SEC := 1.25
const MAX_PARTICLES := 96
# 바위벽: 원본 생성기(땅굴 버스트)를 내 골문 앞 띠로 돌린다. 원본은 보스 줄에 겹쳐 떨어지지만,
# 내 줄에 두면 복귀한 몸 아랫단을 바위가 덮어 내 캐릭터가 안 보였다(실창 캡처 10/05). 패들 위 변에서
# 130~160 앞(머리 위쪽)에 떨어뜨린다. 🔶 띠·유지.
# 개수는 원본 8개의 30% 증가(사용자 2026-10-06 "바위 생성량 30%증가") 10.4 를 반올림한 10개다.
const ROCK_COUNT := 10
const ROCK_BAND_NEAR := 130.0
const ROCK_BAND_FAR := 160.0
const ROCK_SIZE_SCALE := 0.5
const ROCK_LAUNCH_STAGGER_SEC := 0.02
# 비운 골문을 잠깐 막는 바위다. 몸이 다 솟은 조금 뒤부터 하나씩 무너진다.
const ROCK_HOLD_SEC := TRIP_TOTAL_SEC + 0.3
const ROCK_CRUMBLE_GAP_MIN_SEC := 0.15
const ROCK_CRUMBLE_GAP_MAX_SEC := 0.30
const ROCK_LAND_FLASH_SEC := 0.30
# 튕긴 공이 바닥과 거의 나란히 미끄러지지 않게 위쪽 성분의 하한(속력 비율).
const ROCK_BOUNCE_MIN_UP_RATIO := 0.35

const DIRT_COLOR := Color(0.62, 0.40, 0.20, 1.0)
const DEBRIS_COLOR := Color(0.43, 0.27, 0.14, 1.0)
const SPARK_COLOR := Color(0.95, 0.76, 0.40, 1.0)

var phase := PHASE_IDLE
var phase_timer := 0.0
var cooldown_remaining := 0.0
var cooldown_duration := BASE_COOLDOWN_SEC
var home_player_pos := Vector2.ZERO
var paddle_size := Vector2(155.0, 50.0)
var home_ground := Vector2.ZERO
var travel_from := Vector2.ZERO
var emerge_ground := Vector2.ZERO
var tunnel_head := Vector2.ZERO
var tunnel_direction := Vector2.ZERO
var strike_beat_done := false
var strike_applied := false
var strike_hit := false
var mounds: Array = []
var particles: Array = []
var rocks: Array = []
var visual_time := 0.0
var _travel_pulse_count := 0
var _rock_clock := 0.0
var _field_width := 760.0
var _field_height := 750.0
var _last_action_pressed := false
# 연출 난수는 게임 난수와 분리한다(AGENTS: presentation randomness). 바위 배치는
# 공 판정에 쓰이므로 따로 둔다.
var _fx_rng := RandomNumberGenerator.new()
var _rock_rng := RandomNumberGenerator.new()
var _rock_visual_factory: Object = Stage2RockVisualFactory.new()
var _rock_payload_factory: Object = Stage2TunnelBurstRockPayloadFactory.new()
var _rock_feedback_coordinator: Object = Stage2RockFeedbackCoordinator.new()
var _rock_fragment_state: Object = Stage2RockFragmentMotionState.new()
var _rock_texture: Texture2D = null
var _rock_debris_texture: Texture2D = null
var _rock_asset_prewarm_done := false
var _rock_debris_asset_prewarm_done := false
var renderer: Object = MolewangVisionChosikRenderer.new()


func _init() -> void:
	_fx_rng.seed = 24051
	_rock_rng.seed = 24052


func update(
	delta: float,
	input_snapshot: Dictionary,
	modifier_pressed: bool,
	player_pos: Vector2,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	_field_width = maxf(1.0, float(config.get("width", 760.0)))
	_field_height = maxf(1.0, float(config.get("height", 750.0)))
	var safe_delta := maxf(0.0, delta)
	visual_time += safe_delta
	cooldown_remaining = maxf(0.0, cooldown_remaining - safe_delta)
	_update_effects(safe_delta, deps)
	var action_pressed := bool(input_snapshot.get("action_pressed", false))
	var action_edge := (
		bool(input_snapshot.get("action_just_pressed", false))
		or (action_pressed and not _last_action_pressed)
	)
	_last_action_pressed = action_pressed
	if phase != PHASE_IDLE:
		_advance_trip(safe_delta, config, deps)
		return {"activated": false, "movement_locked": is_movement_locked()}
	if not modifier_pressed or not action_edge:
		return {"activated": false, "movement_locked": false}
	if not _can_activate(config, deps):
		return {"activated": false, "movement_locked": false}
	return _activate(player_pos, config, deps)


func is_ready(special_gauge: float, equipped: bool = true) -> bool:
	return equipped and cooldown_remaining <= 0.0 and phase == PHASE_IDLE and special_gauge >= COST


## dig 부터 surface 끝까지 플레이어 위치는 발동 자리에 묶이고 입력이 막힌다.
func is_movement_locked() -> bool:
	return phase != PHASE_IDLE


func is_trip_active() -> bool:
	return phase != PHASE_IDLE


## 땅속에 있는 동안(dig~return) 기본 패들은 공을 막지 못한다. surface 부터 다시 막는다.
func is_player_guard_available() -> bool:
	return phase == PHASE_IDLE or phase == PHASE_SURFACE


func has_visible_effects() -> bool:
	return (
		phase != PHASE_IDLE
		or not mounds.is_empty()
		or not particles.is_empty()
		or not rocks.is_empty()
		or not (_rock_fragment_state.fragments as Array).is_empty()
	)


func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if renderer != null and has_visible_effects():
		renderer.draw(canvas, get_draw_snapshot(), shake_offset)


func get_cooldown_ratio() -> float:
	return clampf(cooldown_remaining / maxf(0.001, cooldown_duration), 0.0, 1.0)


func get_phase_progress() -> float:
	return clampf(phase_timer / maxf(0.001, _get_phase_duration(phase)), 0.0, 1.0)


## 0 = 서 있음, 1 = 완전히 묻힘. dig·emerge·surface 의 몸 그림이 지면선에서 잘리는 정도.
func get_bury_ratio() -> float:
	var progress := get_phase_progress()
	match phase:
		PHASE_DIG:
			return _ease_in(progress)
		PHASE_TRAVEL, PHASE_RETURN:
			return 1.0
		PHASE_EMERGE:
			if progress < EMERGE_RISE_END:
				return 1.0 - _ease_out(progress / EMERGE_RISE_END)
			if progress < EMERGE_SINK_START:
				return 0.0
			return _ease_in((progress - EMERGE_SINK_START) / (1.0 - EMERGE_SINK_START))
		PHASE_SURFACE:
			return 1.0 - _ease_out(progress)
	return 0.0


## 플레이어 액터 렌더러가 읽는 그림 계약. 모든 캐릭터에 실린다.
func get_actor_draw_context() -> Dictionary:
	if phase == PHASE_IDLE:
		return {}
	var hidden := phase == PHASE_TRAVEL or phase == PHASE_RETURN
	var visual_pos := home_player_pos
	if phase == PHASE_EMERGE:
		visual_pos = _emerge_player_pos()
	return {
		"molewang_tunnel_vision_active": true,
		"molewang_tunnel_vision_phase": phase,
		"molewang_tunnel_vision_hidden": hidden,
		"molewang_tunnel_vision_player_pos": visual_pos,
		"molewang_tunnel_vision_bury_ratio": get_bury_ratio(),
		"molewang_tunnel_vision_lunge_px": get_lunge_px(),
	}


## emerge 박자 전후로 몸을 위로 치솟게 하는 그림 높이(0 → EMERGE_LUNGE_PX → 0).
func get_lunge_px() -> float:
	if phase != PHASE_EMERGE:
		return 0.0
	var start := EMERGE_RISE_END * EMERGE_STRIKE_BEAT * 0.6
	var progress := get_phase_progress()
	if progress <= start or progress >= EMERGE_SINK_START:
		return 0.0
	var t := (progress - start) / (EMERGE_SINK_START - start)
	return sin(t * PI) * EMERGE_LUNGE_PX


func get_draw_snapshot() -> Dictionary:
	return {
		"phase": phase,
		"phase_progress": get_phase_progress(),
		"bury_ratio": get_bury_ratio(),
		"home_ground": home_ground,
		"emerge_ground": emerge_ground,
		"tunnel_head": tunnel_head,
		"tunnel_direction": tunnel_direction,
		"paddle_size": paddle_size,
		"visual_time": visual_time,
		"mounds": mounds,
		"particles": particles,
		"rocks": rocks,
		"rock_fragments": _rock_fragment_state.fragments,
		"rock_texture": _rock_texture,
		"rock_source_regions": Stage2PillarAssets.ROCK_SOURCE_REGION_DATA,
		"rock_debris_texture": _rock_debris_texture,
		"rock_debris_source_regions": Stage2PillarAssets.ROCK_DEBRIS_SOURCE_REGION_DATA,
		"rock_fragment_life_sec": Stage2RockFeedbackCoordinator.DEFAULT_ROCK_FRAGMENT_LIFE_SEC,
		"width": _field_width,
		"height": _field_height,
	}


func get_snapshot() -> Dictionary:
	return {
		"phase": phase,
		"phase_timer": phase_timer,
		"phase_progress": get_phase_progress(),
		"cooldown_remaining": cooldown_remaining,
		"cooldown_ratio": get_cooldown_ratio(),
		"home_player_pos": home_player_pos,
		"home_ground": home_ground,
		"emerge_ground": emerge_ground,
		"tunnel_head": tunnel_head,
		"strike_beat_done": strike_beat_done,
		"strike_applied": strike_applied,
		"strike_hit": strike_hit,
		"player_guard_available": is_player_guard_available(),
		"movement_locked": is_movement_locked(),
		"mound_count": mounds.size(),
		"particle_count": particles.size(),
		"rock_count": rocks.size(),
		"rocks": rocks.duplicate(true),
	}


## 공 경로(ball_update_controller)가 step_motion 앞에서 부른다. 보스가 친 공이 내려올
## 때만 이번 프레임 이동 선분과 바위 원을 스윕으로 보고, 처음 닿는 바위 하나에 위로
## 반사한다. 맞은 바위는 부서진다.
func apply_ball_motion(
	ball_pos: Vector2,
	ball_vel: Vector2,
	ball_size: float,
	last_hit_by: String,
	fps_scale: float = 1.0
) -> Dictionary:
	if rocks.is_empty():
		return {}
	if last_hit_by.strip_edges().to_lower() != "boss" or ball_vel.y <= 0.0:
		return {}
	var ball_radius := maxf(1.0, ball_size * 0.5)
	var finish := ball_pos + ball_vel * maxf(0.0, fps_scale)
	var best_index := -1
	var best_t := INF
	for rock_index in range(rocks.size()):
		var rock: Dictionary = rocks[rock_index] as Dictionary
		if bool(rock.get("falling", true)) or float(rock.get("drop_delay", 0.0)) > 0.0:
			continue
		var rock_pos := _get_vector2(rock.get("pos", Vector2.ZERO), Vector2.ZERO)
		var reach := maxf(1.0, float(rock.get("radius", 12.5))) + ball_radius
		var hit_t := segment_circle_entry(ball_pos, finish, rock_pos, reach)
		if hit_t < 0.0 or hit_t >= best_t:
			continue
		best_t = hit_t
		best_index = rock_index
	if best_index < 0:
		return {}
	var hit_rock: Dictionary = rocks[best_index] as Dictionary
	var hit_rock_pos := _get_vector2(hit_rock.get("pos", Vector2.ZERO), Vector2.ZERO)
	var contact := ball_pos.lerp(finish, best_t)
	var normal := contact - hit_rock_pos
	if normal.length_squared() <= 0.0001:
		normal = Vector2.UP
	normal = normal.normalized()
	var speed := maxf(0.001, ball_vel.length())
	var reflected := ball_vel.bounce(normal)
	var min_up := speed * ROCK_BOUNCE_MIN_UP_RATIO
	if reflected.y > -min_up:
		reflected = Vector2(reflected.x, -maxf(absf(reflected.y), min_up))
	reflected = reflected.normalized() * speed
	rocks.remove_at(best_index)
	_emit_rock_burst(hit_rock, hit_rock_pos, true)
	return {
		"ball_pos": contact,
		"ball_vel": reflected,
		"molewang_vision_reflected": true,
		"molewang_vision_impact_pos": hit_rock_pos,
		"molewang_vision_broken_rock": hit_rock,
	}


func publish_rock_break_feedback(rock: Dictionary, deps: Dictionary) -> void:
	Stage2AudioRouter.play_rock_break(rock, deps)
	var feedback: Object = deps.get("feedback", null)
	if feedback != null and feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(
			Stage2RockFeedbackCoordinator.HIT_SHAKE_DURATION_SEC,
			Stage2RockFeedbackCoordinator.HIT_SHAKE_STRENGTH
		)


## 잠행만 끝낸다(공 비활성·강제 종료). 바위벽은 라운드 경계가 지운다.
func cancel_trip() -> void:
	if phase == PHASE_IDLE:
		return
	phase = PHASE_IDLE
	phase_timer = 0.0
	tunnel_head = home_ground
	tunnel_direction = Vector2.ZERO


func reset_round(_deps: Dictionary = {}) -> void:
	phase = PHASE_IDLE
	phase_timer = 0.0
	strike_beat_done = false
	strike_applied = false
	strike_hit = false
	tunnel_direction = Vector2.ZERO
	_travel_pulse_count = 0
	_rock_clock = 0.0
	_last_action_pressed = false
	mounds.clear()
	particles.clear()
	rocks.clear()
	_rock_fragment_state.reset()


func reset_cooldowns() -> void:
	cooldown_remaining = 0.0


func reduce_all_cooldowns_by_fraction(reduction_fraction: float, _time_now: int = -1) -> int:
	var fraction := clampf(reduction_fraction, 0.0, 0.95)
	if fraction <= 0.0 or cooldown_remaining <= 0.0:
		return 0
	cooldown_remaining = maxf(0.0, cooldown_remaining - cooldown_duration * fraction)
	return 1


func advance_cooldowns_by_msec(bonus_msec: int, _time_now: int = -1) -> int:
	var bonus_seconds := float(maxi(0, bonus_msec)) / 1000.0
	if bonus_seconds <= 0.0 or cooldown_remaining <= 0.0:
		return 0
	cooldown_remaining = maxf(0.0, cooldown_remaining - bonus_seconds)
	return 1


func reset() -> void:
	reset_round()
	cooldown_remaining = 0.0
	cooldown_duration = BASE_COOLDOWN_SEC


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


## 바위 아틀라스 두 장(지맥진동과 같은 경로라 캐시를 같이 쓴다)과 렌더러의 구운 흙 조각.
func prewarm_assets_step() -> bool:
	if not _rock_asset_prewarm_done:
		if _rock_texture != null:
			_rock_asset_prewarm_done = true
		else:
			var rock_result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
				Stage2PillarAssets.ROCK_TEXTURE_PATH
			)
			if not bool(rock_result.get("done", true)):
				return false
			_rock_texture = rock_result.get("texture", null) as Texture2D
			_rock_asset_prewarm_done = true
		return false
	if not _rock_debris_asset_prewarm_done:
		if _rock_debris_texture != null:
			_rock_debris_asset_prewarm_done = true
		else:
			var debris_result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
				Stage2PillarAssets.ROCK_DEBRIS_TEXTURE_PATH
			)
			if not bool(debris_result.get("done", true)):
				return false
			_rock_debris_texture = debris_result.get("texture", null) as Texture2D
			_rock_debris_asset_prewarm_done = true
		return false
	if renderer != null and renderer.has_method("prewarm_assets"):
		renderer.prewarm_assets()
	return true


func set_rng_seed_for_tests(seed_value: int) -> void:
	_fx_rng.seed = seed_value
	_rock_rng.seed = seed_value + 1


## [0,1] 안에서 선분이 원(반지름 radius)에 처음 들어가는 비율. 안 닿으면 -1.
## 시작점이 이미 원 안이면 0.
static func segment_circle_entry(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	var offset := start - center
	var c := offset.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var segment := finish - start
	var a := segment.length_squared()
	if a <= 0.000001:
		return -1.0
	var b := 2.0 * offset.dot(segment)
	var discriminant := b * b - 4.0 * a * c
	if discriminant < 0.0:
		return -1.0
	var t := (-b - sqrt(discriminant)) / (2.0 * a)
	if t < 0.0 or t > 1.0:
		return -1.0
	return t


func _can_activate(config: Dictionary, deps: Dictionary) -> bool:
	if phase != PHASE_IDLE or cooldown_remaining > 0.0:
		return false
	if not bool(config.get("ball_active", false)):
		return false
	if bool(config.get("player_skill_input_locked", false)) or bool(deps.get("player_skill_input_locked", false)):
		return false
	if bool(deps.get("lingpet_mount_active", false)):
		return false
	var skill_config: Object = deps.get("skill_config", null)
	if skill_config == null or not skill_config.has_method("is_skill_equipped"):
		return false
	if not bool(skill_config.is_skill_equipped(SKILL_ID)):
		return false
	if float(config.get("special_gauge", 0.0)) < COST:
		return false
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("is_player_stun_active") and bool(status_effect_state.is_player_stun_active()):
		return false
	# 토르 방패 판정은 플레이어 위치를 따라가며 막기 불가 플래그를 읽지 않는다. 든 채로
	# 잠행하면 빈 골문을 방패가 혼자 막으므로 든 동안에는 발동하지 않는다.
	var thor_shield: Object = deps.get("blacksmith_thor_shield_state", null)
	if thor_shield != null and thor_shield.has_method("is_guard_active") and bool(thor_shield.is_guard_active()):
		return false
	# 세린 월담야습 잠입과 제트팩 공중, 한미량 근두운 공중은 이미 다른 스크립트가
	# 플레이어 자리를 쥐고 있다.
	var viper_skill_runtime: Object = deps.get("viper_skill_runtime", null)
	if viper_skill_runtime != null and viper_skill_runtime.has_method("is_player_guard_available") and not bool(viper_skill_runtime.is_player_guard_available()):
		return false
	var viper_jetpack_state: Object = deps.get("viper_jetpack_state", null)
	if viper_jetpack_state != null and viper_jetpack_state.has_method("is_airborne") and bool(viper_jetpack_state.is_airborne()):
		return false
	var nimbus_state: Object = deps.get("smasher_nimbus_ride_state", null)
	if nimbus_state != null and nimbus_state.has_method("is_airborne") and bool(nimbus_state.is_airborne()):
		return false
	return true


func _activate(player_pos: Vector2, config: Dictionary, deps: Dictionary) -> Dictionary:
	paddle_size = Vector2(
		maxf(1.0, float(config.get("paddle_width", 155.0))),
		maxf(1.0, float(config.get("paddle_height", 50.0)))
	)
	home_player_pos = player_pos
	home_ground = _ground_for_player_pos(player_pos)
	travel_from = home_ground
	tunnel_head = home_ground
	tunnel_direction = Vector2.ZERO
	emerge_ground = home_ground
	phase = PHASE_DIG
	phase_timer = 0.0
	strike_beat_done = false
	strike_applied = false
	strike_hit = false
	_travel_pulse_count = 0
	# 진행 중 활주는 끊고(달지 비전 선례), 남은 이동 관성도 지운다.
	var dash_state: Object = deps.get("dash_state", null)
	if dash_state != null:
		if dash_state.has_method("cancel_active_without_recovery"):
			dash_state.cancel_active_without_recovery()
		if dash_state.has_method("clear_recovery"):
			dash_state.clear_recovery()
	var movement_state: Object = deps.get("movement_state", null)
	if movement_state != null and movement_state.has_method("reset"):
		movement_state.reset()
	_spawn_mound(home_ground, 0.95)
	_spawn_particles(home_ground, 10, "dust", DIRT_COLOR, 1.5, 4.5, 3.0, 7.0)
	_spawn_particles(home_ground, 6, "debris", DEBRIS_COLOR, 2.5, 6.0, 2.0, 5.0)
	_spawn_rock_wall(config)
	var cooldown := BASE_COOLDOWN_SEC
	var skill_config: Object = deps.get("skill_config", null)
	if skill_config != null and skill_config.has_method("get_cooldown_seconds"):
		cooldown = maxf(0.0, float(skill_config.get_cooldown_seconds(SKILL_ID)))
	cooldown_remaining = cooldown
	cooldown_duration = maxf(0.001, cooldown)
	var next_gauge := maxf(0.0, float(config.get("special_gauge", 0.0)) - COST)
	var owner: Object = deps.get("owner", null)
	if owner != null:
		owner.set("special_gauge", next_gauge)
	Stage2AudioRouter.play_rock_spawn(deps)
	return {
		"activated": true,
		"movement_locked": true,
		"special_gauge": next_gauge,
	}


func _advance_trip(delta: float, config: Dictionary, deps: Dictionary) -> void:
	# 서브 대기·득점 처리처럼 공이 사라지면 그 자리에서 끝낸다. 위치는 원래 그대로다.
	if not bool(config.get("ball_active", false)):
		cancel_trip()
		return
	phase_timer += delta
	var guard := 0
	while phase != PHASE_IDLE and guard < 6:
		guard += 1
		_tick_phase(config, deps)
		var duration := _get_phase_duration(phase)
		if phase == PHASE_IDLE or phase_timer < duration:
			break
		phase_timer -= duration
		_enter_next_phase(config, deps)


func _tick_phase(config: Dictionary, deps: Dictionary) -> void:
	var progress := get_phase_progress()
	match phase:
		PHASE_TRAVEL:
			emerge_ground = _resolve_emerge_ground(config)
			_move_tunnel_head(travel_from, emerge_ground, progress, deps)
		PHASE_EMERGE:
			if not strike_beat_done and progress >= EMERGE_RISE_END * EMERGE_STRIKE_BEAT:
				_play_strike_beat(deps)
			if strike_beat_done and not strike_applied:
				_try_strike_boss(config, deps)
		PHASE_RETURN:
			_move_tunnel_head(emerge_ground, home_ground, progress, deps)


func _enter_next_phase(config: Dictionary, deps: Dictionary) -> void:
	match phase:
		PHASE_DIG:
			phase = PHASE_TRAVEL
			travel_from = home_ground
			_travel_pulse_count = 0
			emerge_ground = _resolve_emerge_ground(config)
		PHASE_TRAVEL:
			# 남은 흙 자국을 마저 찍고 솟는다. 솟는 자리는 이 순간의 보스 아래로 고정한다.
			emerge_ground = _resolve_emerge_ground(config)
			while _travel_pulse_count < TRAVEL_MOUND_COUNT:
				_spawn_travel_pulse(travel_from, emerge_ground, deps)
			tunnel_head = emerge_ground
			phase = PHASE_EMERGE
			_spawn_mound(emerge_ground, 1.15)
			_spawn_particles(emerge_ground, 10, "dust", DIRT_COLOR, 1.5, 4.5, 2.5, 6.0)
		PHASE_EMERGE:
			if not strike_beat_done:
				_play_strike_beat(deps)
			if not strike_applied:
				_try_strike_boss(config, deps)
			phase = PHASE_RETURN
			_travel_pulse_count = 0
			_spawn_particles(emerge_ground, 8, "dust", DIRT_COLOR, 1.5, 4.0, 2.0, 5.0)
		PHASE_RETURN:
			while _travel_pulse_count < TRAVEL_MOUND_COUNT:
				_spawn_travel_pulse(emerge_ground, home_ground, deps)
			tunnel_head = home_ground
			phase = PHASE_SURFACE
			_spawn_mound(home_ground, 1.0)
			_spawn_particles(home_ground, 10, "dust", DIRT_COLOR, 1.5, 4.0, 2.0, 5.5)
			var audio: Object = deps.get("audio", null)
			if audio != null and audio.has_method("play_stage2_molewang_tunnel_spike"):
				audio.play_stage2_molewang_tunnel_spike()
		PHASE_SURFACE:
			phase = PHASE_IDLE
			phase_timer = 0.0
			tunnel_direction = Vector2.ZERO


func _move_tunnel_head(from: Vector2, to: Vector2, progress: float, deps: Dictionary) -> void:
	var previous := tunnel_head
	tunnel_head = from.lerp(to, _ease_in_out(progress))
	var step := tunnel_head - previous
	if step.length_squared() > 0.01:
		tunnel_direction = step.normalized()
	var due := mini(TRAVEL_MOUND_COUNT, int(floor(progress * float(TRAVEL_MOUND_COUNT))))
	while _travel_pulse_count < due:
		_spawn_travel_pulse(from, to, deps)


func _spawn_travel_pulse(from: Vector2, to: Vector2, deps: Dictionary) -> void:
	_travel_pulse_count += 1
	var ratio := float(_travel_pulse_count) / float(TRAVEL_MOUND_COUNT)
	var pulse_pos := from.lerp(to, _ease_in_out(ratio))
	_spawn_mound(pulse_pos, 0.50 + ratio * 0.40)
	_spawn_particles(pulse_pos, 4, "dust", DIRT_COLOR, 1.0, 3.5, 1.5, 4.0)
	# 원본은 흙 자국마다 땅울림을 낸다. 오가는 길 두 번이라 한 번 걸러 낸다.
	if _travel_pulse_count % 2 == 1:
		var audio: Object = deps.get("audio", null)
		if audio != null and audio.has_method("play_stage2_molewang_tunnel_spike"):
			audio.play_stage2_molewang_tunnel_spike()


func _play_strike_beat(deps: Dictionary) -> void:
	strike_beat_done = true
	_spawn_mound(emerge_ground, 1.35)
	_spawn_particles(emerge_ground, 16, "dust", DIRT_COLOR, 2.0, 6.5, 3.0, 8.0)
	_spawn_particles(emerge_ground, 14, "debris", DEBRIS_COLOR, 3.0, 8.5, 2.5, 7.0)
	_spawn_particles(emerge_ground, 4, "spark", SPARK_COLOR, 4.5, 9.0, 1.5, 3.0)
	var feedback: Object = deps.get("feedback", null)
	if feedback != null and feedback.has_method("max_screen_shake"):
		feedback.max_screen_shake(0.10, 4.0)
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_stage2_molewang_tunnel_impact"):
		audio.play_stage2_molewang_tunnel_impact()


func _try_strike_boss(config: Dictionary, deps: Dictionary) -> void:
	var boss_rect := _get_boss_rect(config)
	# 솟는 몸의 기둥: 지면선에서 보스 히트박스 위 변까지. 보스가 제 줄(지면선 위)에 있으면 가로로
	# 겹치는지만 남는다.
	var strike_top := minf(boss_rect.position.y - 10.0, emerge_ground.y - 1.0)
	var strike_rect := Rect2(
		emerge_ground.x - paddle_size.x * 0.5,
		strike_top,
		paddle_size.x,
		emerge_ground.y - strike_top
	)
	if not boss_rect.intersects(strike_rect):
		return
	strike_applied = true
	strike_hit = true
	var hit_pos := Vector2(
		clampf(emerge_ground.x, boss_rect.position.x, boss_rect.end.x),
		boss_rect.end.y
	)
	var impact_effects: Object = deps.get("impact_effects", null)
	if impact_effects != null and impact_effects.has_method("spawn_hit_particles"):
		impact_effects.spawn_hit_particles(hit_pos, DIRT_COLOR, Vector2.UP * 6.0, 1.1, 6.0)
	if _is_boss_status_immune(config, deps):
		return
	var direction := 1.0 if boss_rect.get_center().x >= emerge_ground.x else -1.0
	var status_effect_state: Object = deps.get("status_effect_state", null)
	if status_effect_state != null and status_effect_state.has_method("apply_status"):
		status_effect_state.apply_status(
			"boss",
			"stun",
			BOSS_STUN_FRAMES,
			{
				"source": STATUS_SOURCE,
				"cleansable": true,
				"knockback_vel": direction * BOSS_KNOCKBACK_SPEED,
				"knockback_active": true,
				"knockback_frames": BOSS_KNOCKBACK_FRAMES,
				"knockback_decay_per_frame": BOSS_KNOCKBACK_DECAY,
			},
			STATUS_SOURCE
		)


func _is_boss_status_immune(config: Dictionary, deps: Dictionary) -> bool:
	if int(config.get("current_stage", 0)) != 2:
		return false
	if bool(config.get("stage2_speed_defense_status_immunity_active", false)) or bool(config.get("stage2_speed_defense_active", false)):
		return true
	var registry: Object = deps.get("registry", null)
	if registry == null:
		return false
	var stage2_state: Object = null
	if registry.has_method("get_cached_instance"):
		stage2_state = registry.get_cached_instance("stage2_boss_skill_state")
	elif registry.has_method("get_instance"):
		stage2_state = registry.get_instance("stage2_boss_skill_state")
	return stage2_state != null and stage2_state.has_method("is_boss_status_immune") and bool(stage2_state.is_boss_status_immune())


func _resolve_emerge_ground(config: Dictionary) -> Vector2:
	var boss_rect := _get_boss_rect(config)
	var half_width := paddle_size.x * 0.5
	var center_x := clampf(boss_rect.get_center().x, half_width, maxf(half_width, _field_width - half_width))
	return Vector2(center_x, boss_rect.end.y + EMERGE_GROUND_DROP)


func _emerge_player_pos() -> Vector2:
	return Vector2(
		emerge_ground.x - paddle_size.x * 0.5,
		emerge_ground.y - paddle_size.y + SPRITE_FEET_ABOVE_PADDLE_BOTTOM
	)


func _ground_for_player_pos(player_pos: Vector2) -> Vector2:
	return Vector2(
		player_pos.x + paddle_size.x * 0.5,
		player_pos.y + paddle_size.y - SPRITE_FEET_ABOVE_PADDLE_BOTTOM
	)


func _spawn_rock_wall(config: Dictionary) -> void:
	rocks.clear()
	_rock_clock = 0.0
	_rock_payload_factory.set_playfield_width(_field_width)
	var lane_y := float(config.get("player_floor_y", home_player_pos.y))
	var y_min := lane_y - ROCK_BAND_FAR
	var y_max := lane_y - ROCK_BAND_NEAR
	var origin := Vector2(home_ground.x, home_player_pos.y + paddle_size.y * 0.5)
	var crumble_order: Array[int] = []
	for rock_index in range(ROCK_COUNT):
		crumble_order.append(rock_index)
	for swap_index in range(crumble_order.size() - 1, 0, -1):
		var other := _rock_rng.randi_range(0, swap_index)
		var held := crumble_order[swap_index]
		crumble_order[swap_index] = crumble_order[other]
		crumble_order[other] = held
	var crumble_at: Array[float] = []
	crumble_at.resize(ROCK_COUNT)
	var clock := ROCK_HOLD_SEC
	for order_index in range(crumble_order.size()):
		if order_index > 0:
			clock += _rock_rng.randf_range(ROCK_CRUMBLE_GAP_MIN_SEC, ROCK_CRUMBLE_GAP_MAX_SEC)
		crumble_at[crumble_order[order_index]] = clock
	for rock_index in range(ROCK_COUNT):
		var rock: Dictionary = _rock_payload_factory.build_tunnel_burst_rock(
			rock_index,
			rock_index,
			origin,
			_rock_rng,
			_rock_visual_factory,
			y_min,
			y_max,
			ROCK_SIZE_SCALE,
			ROCK_LAUNCH_STAGGER_SEC,
			crumble_at[rock_index],
			rocks
		)
		rock["crumble_at"] = crumble_at[rock_index]
		rocks.append(rock)


func _update_effects(delta: float, deps: Dictionary) -> void:
	_advance_mounds(delta)
	_advance_particles(delta)
	_rock_fragment_state.advance(delta, _field_height)
	if rocks.is_empty():
		return
	_rock_clock += delta
	for rock_index in range(rocks.size() - 1, -1, -1):
		var rock: Dictionary = rocks[rock_index] as Dictionary
		rock["flash"] = maxf(0.0, float(rock.get("flash", 0.0)) - delta)
		var target_pos := _get_vector2(rock.get("target_pos", rock.get("pos", Vector2.ZERO)), Vector2.ZERO)
		Stage2QuakeRockDropState.update_drop(rock, delta, target_pos, ROCK_LAND_FLASH_SEC, 0.30)
		if _rock_clock >= float(rock.get("crumble_at", ROCK_HOLD_SEC)):
			var decay_pos := _get_vector2(rock.get("pos", Vector2.ZERO), Vector2.ZERO)
			_emit_rock_burst(rock, decay_pos, false)
			Stage2AudioRouter.play_rock_break(rock, deps)
			rocks.remove_at(rock_index)
			continue
		rocks[rock_index] = rock


func _emit_rock_burst(rock: Dictionary, rock_pos: Vector2, upward: bool) -> void:
	var options := {
		"fragment_min_count": Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_MIN_COUNT,
		"fragment_max_count": Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_MAX_COUNT,
		"fragment_bounce": 0.0,
		"fragment_can_hit_boss": false,
		"fragment_size_min": Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SIZE_MIN,
		"fragment_size_max": Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SIZE_MAX,
	}
	if upward:
		options["fragment_gravity"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_GRAVITY
		options["fragment_direction_axis"] = Vector2.UP
		options["fragment_directional_chance"] = 1.0
		options["fragment_direction_spread"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_CONE_HALF_ANGLE
		options["fragment_speed_min"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SPEED_MIN_PER_FRAME * 45.0
		options["fragment_speed_max"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SPEED_MAX_PER_FRAME * 45.0
		options["fragment_spawn_spread"] = float(rock.get("radius", 12.5)) / 2.0
	else:
		options["fragment_gravity"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_GRAVITY
		options["fragment_directional_chance"] = 0.0
		options["fragment_speed_min"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SPEED_MIN_PER_FRAME * 30.0
		options["fragment_speed_max"] = Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_SPEED_MAX_PER_FRAME * 30.0
		options["fragment_spawn_spread"] = float(rock.get("radius", 12.5)) / 2.0
	_rock_feedback_coordinator.emit_fragment_burst(
		rock,
		rock_pos,
		_rock_fragment_state,
		_fx_rng,
		Stage2PillarAssets.ROCK_DEBRIS_SOURCE_REGION_DATA.size(),
		Stage2RockFeedbackCoordinator.DEFAULT_MAX_ROCK_FRAGMENTS,
		Stage2WaterCannonPayloadFactory.DEFAULT_ROCK_FRAGMENT_LIFE_SEC,
		options
	)


func _spawn_mound(pos: Vector2, intensity: float) -> void:
	mounds.append({
		"pos": pos,
		"age": 0.0,
		"life": MOUND_LIFE_SEC,
		"intensity": intensity,
		"seed": _fx_rng.randi_range(0, 1023),
	})
	while mounds.size() > MAX_MOUNDS:
		mounds.pop_front()


func _spawn_particles(
	pos: Vector2,
	count: int,
	kind: String,
	color: Color,
	min_speed: float,
	max_speed: float,
	min_size: float,
	max_size: float
) -> void:
	for _index in range(count):
		var angle := _fx_rng.randf_range(PI * 1.08, PI * 1.92)
		var speed := _fx_rng.randf_range(min_speed, max_speed)
		particles.append({
			"kind": kind,
			"pos": pos + Vector2(_fx_rng.randf_range(-14.0, 14.0), _fx_rng.randf_range(-3.0, 3.0)),
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed),
			"size": _fx_rng.randf_range(min_size, max_size),
			"age": 0.0,
			"life": _fx_rng.randf_range(0.35, 0.75),
			"color": color,
		})
	while particles.size() > MAX_PARTICLES:
		particles.pop_front()


func _advance_mounds(delta: float) -> void:
	for index in range(mounds.size() - 1, -1, -1):
		var mound: Dictionary = mounds[index] as Dictionary
		mound["age"] = float(mound.get("age", 0.0)) + delta
		if float(mound["age"]) >= float(mound.get("life", MOUND_LIFE_SEC)):
			mounds.remove_at(index)


func _advance_particles(delta: float) -> void:
	var frame_step := delta * 60.0
	for index in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[index] as Dictionary
		particle["age"] = float(particle.get("age", 0.0)) + delta
		if float(particle["age"]) >= float(particle.get("life", 0.5)):
			particles.remove_at(index)
			continue
		var velocity := _get_vector2(particle.get("vel", Vector2.ZERO), Vector2.ZERO)
		particle["pos"] = _get_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + velocity * frame_step
		velocity.y += 0.18 * frame_step
		velocity *= pow(0.94, frame_step)
		particle["vel"] = velocity


func _get_phase_duration(phase_id: String) -> float:
	match phase_id:
		PHASE_DIG:
			return DIG_SEC
		PHASE_TRAVEL:
			return TRAVEL_SEC
		PHASE_EMERGE:
			return EMERGE_SEC
		PHASE_RETURN:
			return RETURN_SEC
		PHASE_SURFACE:
			return SURFACE_SEC
	return 1.0


func _get_boss_rect(config: Dictionary) -> Rect2:
	var boss_pos := _get_vector2(config.get("boss_pos", Vector2(330.0, 25.0)), Vector2(330.0, 25.0))
	var boss_width := maxf(1.0, float(config.get("boss_paddle_width", 100.0)))
	var boss_height := maxf(1.0, float(config.get("boss_hitbox_height", 40.0)))
	return Rect2(boss_pos, Vector2(boss_width, boss_height))


static func _ease_in(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x


static func _ease_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


static func _ease_in_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
