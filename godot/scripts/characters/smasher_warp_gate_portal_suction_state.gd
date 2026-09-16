extends RefCounted

# 건곤환문 포탈 흡입·반대편 상단 배출 (WG-S1, 2026-09-16).
#
# 소유자 = smasher_warp_gate_state (환문잔영과 같은 하위 상태라 deps/정리/프리웜 등록을 상속한다).
# 공 위치·속도는 공 경로(ball_frame_motion_controller.apply_smasher_warp_gate_portal_suction →
# apply_ball_motion)에서만 바꾸고, 흡인 궤적·섬광 파티클은 이펙트 경로(update_effects)에서 돈다(GRT-018).
# 포획 중 공은 포탈 중심에 정지·skip_ball_motion_step 소유(허공환영 차지와 같은 채널)·화면에서 숨긴다.

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const WarpGateFlashTextureCache := preload("res://scripts/effects/warp_gate_flash_texture_cache.gd")

# 계약 1: 흡입 반경(흡인진 400 보다 작게) / 계약 2(a): 포획 반경.
const WG_SUCTION_RADIUS := 220.0
const WG_CAPTURE_RADIUS := 36.0
# 흡인진(active_item_magnet_field_pull) 과 같은 블렌드 세기·감쇠 지수.
const WG_SUCTION_STRENGTH := 0.125
const WG_SUCTION_FALLOFF_POWER := 0.7
# 계약 2(b): 포탈 x 띠 반폭(게이트 선 ± 이 값) — 포탈 프리젠테이션 목구멍 반폭(size*0.24 ≈ 55~63)과 맞춘다.
const WG_PORTAL_BAND_HALF_WIDTH := 60.0
# 계약 3: 포획 → 배출 지연(60틱 기준, fps_scale 보정) / 배출 포탈이 공보다 먼저 열리는 선행 틱.
const WG_EXIT_DELAY_FRAMES := 60.0
const WG_EXIT_PORTAL_LEAD_FRAMES := 12.0
# 계약 3: 배출 포탈 = 반대편 상단 모서리. y = 보스 열 + WG_EXIT_Y, x = 게이트 선에서 안쪽으로 WG_EXIT_INSET.
const WG_EXIT_Y := 90.0
const WG_EXIT_INSET := 110.0
# 배출 방향: 360도 랜덤(사용자 결정 2026-09-16, 상단 모서리 자동 득점 완화). 수평 ±WG_EXIT_HORIZONTAL_EXCLUSION_DEG 는
# 제외(벽 사이 수평 왕복 방지). 게임플레이 결과이므로 전역 RNG(매치 시드)로 뽑는다 — 표시용 RNG 금지.
const WG_EXIT_HORIZONTAL_EXCLUSION_DEG := 8.0
# 위(보스 쪽) 반원 확률. 사용자 결정(2026-09-16): 위 30% / 아래 70%.
const WG_EXIT_UP_CHANCE := 0.30
# 옛 고정 각(안쪽·위 55도). roll_exit_direction 의 RNG 없는 폴백·문서 참고용.
const WG_EXIT_ANGLE_DEG := 55.0
# 계약 5: 배출 뒤 같은 공 재포획·재흡입 잠금.
const WG_RECAPTURE_LOCK_MSEC := 1500
const WG_RECAPTURE_LOCK_FRAMES := float(WG_RECAPTURE_LOCK_MSEC) * 60.0 / 1000.0
# 배출 속력 하한 폴백(ball_physics 부재 시) — 스테이지1 서브 속력 근사.
const WG_EXIT_SPEED_FALLBACK := 9.68
const WG_EXIT_PLAYER_COLLISION_COOLDOWN := 6.0

# 이펙트(Claude 레인, 절차 드로잉): 흡인 궤적 빛조각 / 포획·배출 섬광.
const STREAK_SPAWN_INTERVAL_FRAMES := 1.5
const STREAK_SPAWN_PER_INTERVAL := 3
const STREAK_CAP := 72
const STREAK_LIFE_MIN_FRAMES := 16.0
const STREAK_LIFE_MAX_FRAMES := 26.0
const FLASH_LIFE_FRAMES := 22.0
const FLASH_CAP := 6
const PRESENTATION_RNG_SEED := 0x574147535543   # "WAGSUC"

const PORTAL_TINT := Color(0.92, 0.45, 1.0)
const PORTAL_CYAN := Color(0.36, 0.92, 1.0)
const PORTAL_HOT := Color(1.0, 0.84, 0.36)
const EXIT_TINT := Color(0.32, 0.92, 1.0)
const EXIT_HOT := Color(0.40, 1.0, 0.96)

var capturing := false
# 포획한 포탈. -1 = 왼쪽, 1 = 오른쪽, 0 = 없음.
var capture_side := 0
var capture_count := 0
var release_count := 0
var _capture_elapsed_frames := 0.0
var _capture_pos := Vector2.ZERO
var _captured_vel := Vector2.ZERO
var _captured_speed := 0.0
var _exit_portal_spawned := false
var _recapture_lock_frames := 0.0

# 이번 물리 프레임의 흡인 시각 정보(공 경로가 쓰고 이펙트 경로가 소비한다).
var _pull_active := false
var _pull_portal_center := Vector2.ZERO
var _pull_ball_pos := Vector2.ZERO
var _pull_ratio := 0.0
var _pull_side := 0
# 들숨 발광 잔여 틱(이펙트 경로가 줄임) — 공 경로가 멈춘 프레임에 stale 발광이 남지 않게 한다.
var _pull_visual_frames := 0.0

var _streaks: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _streak_accumulator := 0.0
var _presentation_rng := RandomNumberGenerator.new()
# 마지막 배출 방향(씰·디버그 표시용).
var last_exit_direction := Vector2.ZERO


func _init() -> void:
	_presentation_rng.seed = PRESENTATION_RNG_SEED


func reset() -> void:
	_clear_capture()
	_recapture_lock_frames = 0.0
	_clear_pull_visual()
	_clear_pull_visual_frames()
	_streaks.clear()
	_flashes.clear()
	_streak_accumulator = 0.0


# 라운드 경계: 대기 중인 배출 취소(계약 6). 이펙트 잔여는 남은 수명만 재생한다.
func reset_round() -> void:
	_clear_capture()
	_recapture_lock_frames = 0.0
	_clear_pull_visual()
	_clear_pull_visual_frames()
	_streak_accumulator = 0.0


func is_ball_captured() -> bool:
	return capturing


func get_capture_side() -> int:
	return capture_side


func get_capture_elapsed_frames() -> float:
	return _capture_elapsed_frames


func get_recapture_lock_frames() -> float:
	return _recapture_lock_frames


func is_pulling() -> bool:
	return _pull_active


func has_visible_effects() -> bool:
	return capturing or _pull_active or _pull_visual_frames > 0.0 or not _streaks.is_empty() or not _flashes.is_empty()


func needs_effect_update() -> bool:
	return capturing or _pull_active or _pull_visual_frames > 0.0 or not _streaks.is_empty() or not _flashes.is_empty()


func get_streak_count() -> int:
	return _streaks.size()


func get_flash_count() -> int:
	return _flashes.size()


func get_status_context() -> Dictionary:
	return {
		"portal_capture_active": capturing,
		"portal_capture_side": capture_side,
		"portal_capture_elapsed_frames": _capture_elapsed_frames,
		"portal_capture_count": capture_count,
		"portal_release_count": release_count,
		"portal_recapture_lock_frames": _recapture_lock_frames,
	}


static func get_portal_center(side: int, gate_lines: Vector2, portal_y: float) -> Vector2:
	return Vector2(gate_lines.x if side < 0 else gate_lines.y, portal_y)


# 배출 포탈 중심: 포획한 쪽의 반대편 상단(왼쪽 포획 → 우측 상단).
static func get_exit_center(captured_side: int, gate_lines: Vector2, boss_y: float) -> Vector2:
	var exit_side: int = -1 if captured_side > 0 else 1
	var exit_x: float = (gate_lines.x + WG_EXIT_INSET) if exit_side < 0 else (gate_lines.y - WG_EXIT_INSET)
	return Vector2(exit_x, boss_y + WG_EXIT_Y)


static func get_exit_direction(captured_side: int) -> Vector2:
	var exit_side: float = -1.0 if captured_side > 0 else 1.0
	var angle: float = deg_to_rad(WG_EXIT_ANGLE_DEG)
	# 필드 안쪽(배출 벽의 반대 방향) x, 보스 방향(위) y.
	return Vector2(-exit_side * cos(angle), -sin(angle))


# 360도 랜덤 배출 방향. 수평 ±8도 띠는 제외해 벽 사이 수평 왕복을 막는다. 각은 전역 RNG 에서 1회 뽑는다.
static func roll_exit_direction() -> Vector2:
	var exclusion: float = deg_to_rad(WG_EXIT_HORIZONTAL_EXCLUSION_DEG)
	var half_span: float = PI * 0.5 - exclusion
	# 위쪽 반원 또는 아래쪽 반원을 고른 뒤, 그 반원 안에서 수평 제외 띠를 뺀 각을 고른다.
	var upward: bool = randf() < WG_EXIT_UP_CHANCE
	var offset: float = randf_range(-half_span, half_span)
	var angle: float = (-PI * 0.5 if upward else PI * 0.5) + offset
	return Vector2(cos(angle), sin(angle))


# ---------------------------------------------------------------------------
# 공 경로
# ---------------------------------------------------------------------------

# 공 경로 틱. skip 조기 반환보다 먼저 불려야 포획 중 공을 붙들고, 배출 프레임에 stale skip 을 직접 내린다.
# 결과 키: ball_pos / ball_vel / skip_ball_motion_step / player_collision_cooldown / boss_collision_cooldown,
# 그리고 소유자만 소비하는 warp_gate_portal_spawn(배출 포탈 버스트 요청).
func apply_ball_motion(
	fps_scale: float,
	context: Dictionary,
	deps: Dictionary,
	gate_active: bool,
	gate_lines: Vector2,
	portal_y: float
) -> Dictionary:
	var safe_scale: float = maxf(0.0, fps_scale)
	if _recapture_lock_frames > 0.0:
		_recapture_lock_frames = maxf(0.0, _recapture_lock_frames - safe_scale)
	_clear_pull_visual()
	if capturing:
		return _tick_capture(safe_scale, context, deps, gate_active, gate_lines)
	if not gate_active:
		return {}
	# 다른 공 소유자(허공환영 차지·HUD 범퍼 눌림·홍련 등)가 붙든 공은 건드리지 않는다.
	if bool(context.get("skip_ball_motion_step", false)):
		return {}
	if bool(context.get("waiting_for_serve", false)) or not bool(context.get("ball_active", true)):
		return {}
	if _recapture_lock_frames > 0.0:
		return {}
	# 계약 1: 보스 타구만. 서브 직후(last_hit_by == "")·플레이어 타구는 당기지 않는다.
	if str(context.get("last_hit_by", "")).strip_edges().to_lower() != "boss":
		return {}
	var ball_vel: Vector2 = _get_vector2(context, "ball_vel", Vector2.ZERO)
	# 내려오는 공(vy > 0)만.
	if ball_vel.y <= 0.0:
		return {}
	var ball_pos: Vector2 = _get_vector2(context, "ball_pos", Vector2.ZERO)
	var boost: float = maxf(0.001, float(context.get("ball_impact_boost", 1.0)))
	var projected_pos: Vector2 = ball_pos + ball_vel * boost * safe_scale

	# 계약 2(b): 포탈 x 띠 안에서 바닥까지 내려오면 포획(이 프레임 이동 예측 포함 → 실점 게이트보다 먼저).
	# 띠 판정 x 는 바닥을 지나는 시점의 x(대각선 낙하; 코덱스 리뷰 f484cc5cb P2-2).
	var floor_capture_y: float = _get_floor_capture_y(context)
	if projected_pos.y >= floor_capture_y and not _player_paddle_covers(ball_pos, projected_pos, context):
		var step_vel: Vector2 = ball_vel * boost * safe_scale
		var floor_ratio: float = clampf((floor_capture_y - ball_pos.y) / step_vel.y, 0.0, 1.0) if step_vel.y > 0.0001 else 1.0
		var floor_x: float = ball_pos.x + step_vel.x * floor_ratio
		for side in [-1, 1]:
			var band_center: Vector2 = get_portal_center(side, gate_lines, portal_y)
			if absf(floor_x - band_center.x) <= WG_PORTAL_BAND_HALF_WIDTH:
				return _begin_capture(side, band_center, ball_vel, context, deps)

	var nearest_side := 0
	var nearest_distance := INF
	var nearest_center := Vector2.ZERO
	for side in [-1, 1]:
		var center: Vector2 = get_portal_center(side, gate_lines, portal_y)
		var distance: float = (center - ball_pos).length()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_side = side
			nearest_center = center
	if nearest_side == 0:
		return {}
	# 계약 2(a): 당겨진 공이 포탈 중심 반경 안으로 들어오면 포획.
	if nearest_distance <= WG_CAPTURE_RADIUS and not _player_paddle_covers(ball_pos, projected_pos, context):
		return _begin_capture(nearest_side, nearest_center, ball_vel, context, deps)
	if nearest_distance > WG_SUCTION_RADIUS or nearest_distance < 5.0:
		return {}
	# 계약 1: 흡인진과 같은 방식 — 속력은 보존하고 방향만 포탈 중심으로 섞는다.
	var current_speed: float = ball_vel.length()
	if current_speed < 0.5:
		return {}
	var pull_ratio: float = pow(1.0 - nearest_distance / WG_SUCTION_RADIUS, WG_SUCTION_FALLOFF_POWER)
	var pull_dir: Vector2 = (nearest_center - ball_pos) / nearest_distance
	var blend: float = clampf(WG_SUCTION_STRENGTH * pull_ratio * safe_scale, 0.0, 0.95)
	var next_vel: Vector2 = ball_vel + pull_dir * current_speed * blend
	var next_speed: float = next_vel.length()
	if next_speed <= 0.1:
		return {}
	_pull_active = true
	_pull_visual_frames = 2.0
	_pull_side = nearest_side
	_pull_portal_center = nearest_center
	_pull_ball_pos = ball_pos
	_pull_ratio = pull_ratio
	return {
		"ball_vel": next_vel / next_speed * current_speed,
		"warp_gate_portal_pull_applied": true,
	}


func _begin_capture(
	side: int,
	portal_center: Vector2,
	ball_vel: Vector2,
	context: Dictionary,
	_deps: Dictionary
) -> Dictionary:
	capturing = true
	capture_side = side
	capture_count += 1
	_capture_elapsed_frames = 0.0
	_capture_pos = portal_center
	_captured_vel = ball_vel
	_captured_speed = ball_vel.length()
	_exit_portal_spawned = false
	_spawn_flash(portal_center, "capture", side)
	return {
		"ball_pos": portal_center,
		"ball_vel": Vector2.ZERO,
		"skip_ball_motion_step": true,
		"player_collision_cooldown": maxf(
			WG_EXIT_PLAYER_COLLISION_COOLDOWN, float(context.get("player_collision_cooldown", 0.0))
		),
		"warp_gate_portal_captured": true,
	}


func _tick_capture(
	safe_scale: float,
	context: Dictionary,
	deps: Dictionary,
	gate_active: bool,
	gate_lines: Vector2
) -> Dictionary:
	# 계약 6: 건곤환문 종료·서브 대기·공 비활성 → 대기 중인 배출 취소. 공은 포획 지점에 원속도로 복원돼
	# 정상 경로(반사/실점/라운드 리셋)를 따른다 — 유령으로 남지 않는다.
	if not gate_active or bool(context.get("waiting_for_serve", false)) or not bool(context.get("ball_active", true)):
		var restore_pos: Vector2 = _capture_pos
		var restore_vel: Vector2 = _captured_vel
		_clear_capture()
		return {
			"ball_pos": restore_pos,
			"ball_vel": restore_vel,
			"skip_ball_motion_step": false,
			"warp_gate_portal_capture_cancelled": true,
		}
	_capture_elapsed_frames += safe_scale
	var boss_y: float = float(context.get("boss_y", 25.0))
	var exit_center: Vector2 = get_exit_center(capture_side, gate_lines, boss_y)
	var exit_side: int = -1 if capture_side > 0 else 1
	var result := {
		"ball_pos": _capture_pos,
		"ball_vel": Vector2.ZERO,
		"skip_ball_motion_step": true,
		"player_collision_cooldown": maxf(
			WG_EXIT_PLAYER_COLLISION_COOLDOWN, float(context.get("player_collision_cooldown", 0.0))
		),
	}
	# 계약 4: 열림 → 배출 → 닫힘. 배출 포탈은 공보다 WG_EXIT_PORTAL_LEAD_FRAMES 먼저 열린다.
	if not _exit_portal_spawned and _capture_elapsed_frames >= WG_EXIT_DELAY_FRAMES - WG_EXIT_PORTAL_LEAD_FRAMES:
		_exit_portal_spawned = true
		result["warp_gate_portal_spawn"] = _build_exit_portal_spawn(exit_center, exit_side)
	if _capture_elapsed_frames < WG_EXIT_DELAY_FRAMES:
		return result

	# 계약 3: 배출. 속력 = 포획 당시 속력(하한 서브 속력), 방향 = 360도 랜덤(수평 ±8도 제외).
	if not _exit_portal_spawned:
		_exit_portal_spawned = true
		result["warp_gate_portal_spawn"] = _build_exit_portal_spawn(exit_center, exit_side)
	var exit_speed: float = maxf(_captured_speed, _get_minimum_exit_speed(deps))
	var exit_direction: Vector2 = roll_exit_direction()
	last_exit_direction = exit_direction
	var exit_vel: Vector2 = exit_direction * exit_speed
	_register_exit_contact(deps)
	_play_exit_audio(deps)
	_spawn_flash(exit_center, "exit", exit_side)
	_recapture_lock_frames = WG_RECAPTURE_LOCK_FRAMES
	release_count += 1
	_clear_capture()
	result["ball_pos"] = exit_center
	result["ball_vel"] = exit_vel
	result["skip_ball_motion_step"] = false
	result["player_collision_cooldown"] = WG_EXIT_PLAYER_COLLISION_COOLDOWN
	result["boss_collision_cooldown"] = 0.0
	result["warp_gate_portal_released"] = true
	return result


func _build_exit_portal_spawn(exit_center: Vector2, exit_side: int) -> Dictionary:
	return {
		"kind": "exit_left" if exit_side < 0 else "exit_right",
		"center": exit_center,
		"side": exit_side,
	}


func _clear_capture() -> void:
	capturing = false
	capture_side = 0
	_capture_elapsed_frames = 0.0
	_capture_pos = Vector2.ZERO
	_captured_vel = Vector2.ZERO
	_captured_speed = 0.0
	_exit_portal_spawned = false


func _clear_pull_visual() -> void:
	_pull_active = false
	_pull_side = 0
	_pull_ratio = 0.0


func _clear_pull_visual_frames() -> void:
	_pull_visual_frames = 0.0


# 바닥 포획 문턱: 공 아랫면이 바닥에 닿는 높이(플레이어 열 아래). 그 위 패들 히트박스는 step_motion 이 먼저 잡는다.
func _get_floor_capture_y(context: Dictionary) -> float:
	var height: float = float(context.get("height", 750.0))
	var ball_radius: float = maxf(1.0, float(context.get("ball_size", 28.6)) * 0.5)
	var player_pos: Vector2 = _get_vector2(context, "player_pos", Vector2(0.0, float(context.get("player_y", 700.0))))
	var paddle_size: Vector2 = _get_vector2(context, "player_paddle_size", Vector2(155.0, 50.0))
	return minf(height - ball_radius, player_pos.y + paddle_size.y)


# 플레이어 패들(히트박스 여유 포함)이 공 아래에 있고 실제로 받아칠 수 있으면 이 프레임의 step_motion 패들 반사가 우선이다.
# 받아칠 수 없는 패들(충돌 쿨다운 중, 공보다 위에 떠 있음: 근두운 등)은 포획을 막지 않는다(코덱스 리뷰 f484cc5cb P2-1).
func _player_paddle_covers(ball_pos: Vector2, projected_pos: Vector2, context: Dictionary) -> bool:
	var player_pos: Vector2 = _get_vector2(context, "player_pos", Vector2(-INF, 0.0))
	if not is_finite(player_pos.x):
		return false
	if float(context.get("player_collision_cooldown", 0.0)) > 0.0:
		return false
	var paddle_size: Vector2 = _get_vector2(context, "player_paddle_size", Vector2(155.0, 50.0))
	var padding: float = float(context.get("hitbox_padding", 5.0))
	var ball_radius: float = maxf(1.0, float(context.get("ball_size", 28.6)) * 0.5)
	# 패들 바닥(패딩 포함)이 공 윗면보다 위면(공 전체가 패들 아래를 지남) 반사가 불가능하다.
	# 공 중심이 아니라 반지름을 포함한 충돌 영역으로 본다(코덱스 재확인 2de6f39e0 P2).
	if player_pos.y + paddle_size.y + padding < ball_pos.y - ball_radius:
		return false
	var left: float = player_pos.x - padding - ball_radius
	var right: float = player_pos.x + paddle_size.x + padding + ball_radius
	for x in [ball_pos.x, projected_pos.x]:
		if x >= left and x <= right:
			return true
	# 건곤환문 거울 패들(문을 반쯤 넘은 패들의 반대편 사본).
	var mirror_offset: float = float(context.get("player_paddle_mirror_offset_x", 0.0))
	if not is_zero_approx(mirror_offset):
		for x in [ball_pos.x, projected_pos.x]:
			if x >= left + mirror_offset and x <= right + mirror_offset:
				return true
	return false


func _get_minimum_exit_speed(deps: Dictionary) -> float:
	var ball_physics: Object = deps.get("ball_physics", null)
	if ball_physics != null and ball_physics.has_method("get_minimum_rally_speed"):
		return maxf(0.1, float(ball_physics.get_minimum_rally_speed()))
	return WG_EXIT_SPEED_FALLBACK


# 계약 3: 배출된 공은 플레이어 타구가 된다(보스가 받아야 하고, 놓치면 플레이어 득점).
func _register_exit_contact(deps: Dictionary) -> void:
	var ball_intensity: Object = deps.get("ball_intensity", null)
	if ball_intensity == null:
		return
	if ball_intensity.has_method("register_contact"):
		ball_intensity.register_contact(
			"warp_gate_portal",
			"player",
			{"source": "warp_gate_portal", "reflection": true}
		)
	elif ball_intensity.has_method("register_hit"):
		ball_intensity.register_hit("player")


func _play_exit_audio(deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio != null and audio.has_method("play_warp_gate_portal_exit"):
		audio.play_warp_gate_portal_exit()


# ---------------------------------------------------------------------------
# 이펙트 경로
# ---------------------------------------------------------------------------

func update_effects(fps_scale: float) -> void:
	var safe_scale: float = maxf(0.0, fps_scale)
	if _pull_active:
		_streak_accumulator += safe_scale
		while _streak_accumulator >= STREAK_SPAWN_INTERVAL_FRAMES:
			_streak_accumulator -= STREAK_SPAWN_INTERVAL_FRAMES
			for _index in range(STREAK_SPAWN_PER_INTERVAL):
				_spawn_streak()
	else:
		_streak_accumulator = 0.0
	_pull_visual_frames = maxf(0.0, _pull_visual_frames - safe_scale)
	_update_streaks(safe_scale)
	_update_flashes(safe_scale)


func _spawn_streak() -> void:
	var rng := _presentation_rng
	var to_portal: Vector2 = _pull_portal_center - _pull_ball_pos
	var distance: float = to_portal.length()
	if distance <= 1.0:
		return
	var axis: Vector2 = to_portal / distance
	var normal := Vector2(-axis.y, axis.x)
	# 공 둘레에서 출발해 포탈 목구멍으로 빨려 들어가는 빛조각. 포탈 → 공 축 위에 흩뿌린다.
	var start_along: float = rng.randf_range(0.0, 0.42) * distance
	var side_spread: float = rng.randf_range(-1.0, 1.0) * (10.0 + 26.0 * (1.0 - _pull_ratio))
	var start: Vector2 = _pull_ball_pos + axis * start_along + normal * side_spread
	var target: Vector2 = _pull_portal_center + normal * rng.randf_range(-6.0, 6.0)
	var life: float = rng.randf_range(STREAK_LIFE_MIN_FRAMES, STREAK_LIFE_MAX_FRAMES) * (1.0 - _pull_ratio * 0.35)
	_streaks.append({
		"start": start,
		"target": target,
		"age": 0.0,
		"life": maxf(6.0, life),
		"length": rng.randf_range(20.0, 44.0),
		"width": rng.randf_range(4.0, 7.5),
		"hot": rng.randf() < 0.3,
		"side": _pull_side,
	})
	while _streaks.size() > STREAK_CAP:
		_streaks.pop_front()


func _update_streaks(safe_scale: float) -> void:
	if _streaks.is_empty():
		return
	var write_index := 0
	for read_index in range(_streaks.size()):
		var streak: Dictionary = _streaks[read_index]
		var age: float = float(streak.get("age", 0.0)) + safe_scale
		if age >= float(streak.get("life", 1.0)):
			continue
		streak["age"] = age
		_streaks[write_index] = streak
		write_index += 1
	if write_index < _streaks.size():
		_streaks.resize(write_index)


func _spawn_flash(center: Vector2, kind: String, side: int) -> void:
	_flashes.append({
		"center": center,
		"kind": kind,
		"side": side,
		"age": 0.0,
		"life": FLASH_LIFE_FRAMES,
	})
	while _flashes.size() > FLASH_CAP:
		_flashes.pop_front()


func _update_flashes(safe_scale: float) -> void:
	if _flashes.is_empty():
		return
	var write_index := 0
	for read_index in range(_flashes.size()):
		var flash: Dictionary = _flashes[read_index]
		var age: float = float(flash.get("age", 0.0)) + safe_scale
		if age >= float(flash.get("life", 1.0)):
			continue
		flash["age"] = age
		_flashes[write_index] = flash
		write_index += 1
	if write_index < _flashes.size():
		_flashes.resize(write_index)


# ---------------------------------------------------------------------------
# 드로잉(게임 좌표, 호출자 transform 위에서 즉시 모드). 선 스트로크 없음 — 빛조각·발광·스파클만(GRT-061).
# ---------------------------------------------------------------------------

func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	_draw_streaks(canvas, shake_offset)
	_draw_flashes(canvas, shake_offset)


func _draw_streaks(canvas: CanvasItem, shake_offset: Vector2) -> void:
	# 흡입 중 포탈 목구멍의 들숨 발광(빛으로, 둘레선 없음). 공 경로가 이번 프레임에 흡인을 표시한 동안만.
	if _pull_active or _pull_visual_frames > 0.0:
		var inhale: float = 0.55 + 0.45 * _pull_ratio
		ImpactFlareTextureCache.draw_glow(canvas, _pull_portal_center + shake_offset, 64.0 + 36.0 * inhale, PORTAL_TINT, 0.14 + 0.12 * inhale)
		ImpactFlareTextureCache.draw_glow(canvas, _pull_portal_center + shake_offset, 26.0 + 14.0 * inhale, PORTAL_CYAN, 0.10 + 0.16 * inhale)
	if _streaks.is_empty():
		return
	var streak_texture: Texture2D = WarpGateFlashTextureCache.get_streak_texture()
	for streak in _streaks:
		var life: float = maxf(1.0, float(streak.get("life", 1.0)))
		var progress: float = clampf(float(streak.get("age", 0.0)) / life, 0.0, 1.0)
		var start: Vector2 = _as_vector2(streak.get("start", Vector2.ZERO), Vector2.ZERO)
		var target: Vector2 = _as_vector2(streak.get("target", Vector2.ZERO), Vector2.ZERO)
		# 포탈로 빨려 들어가며 가속(ease-in), 목구멍 근처에서 짧아지고 밝아진다.
		var eased: float = progress * progress * (3.0 - 2.0 * progress)
		var travel: float = eased * (0.6 + 0.4 * eased)
		var pos: Vector2 = start.lerp(target, travel) + shake_offset
		var axis: Vector2 = (target - start)
		if axis.length_squared() <= 0.001:
			continue
		axis = axis.normalized()
		var fade: float = sin(progress * PI)
		var length: float = float(streak.get("length", 20.0)) * (1.0 - 0.45 * eased)
		var width: float = float(streak.get("width", 4.0)) * (1.0 - 0.3 * eased)
		var is_hot: bool = bool(streak.get("hot", false))
		var body_color: Color = PORTAL_HOT if is_hot else PORTAL_TINT.lerp(PORTAL_CYAN, 0.35 + 0.4 * eased)
		_draw_axis_quad(canvas, streak_texture, pos, axis, length, width, body_color, fade * 0.88)
		ImpactFlareTextureCache.draw_glow(canvas, pos, width * 3.2, body_color, fade * 0.26)


func _draw_flashes(canvas: CanvasItem, shake_offset: Vector2) -> void:
	if _flashes.is_empty():
		return
	for flash in _flashes:
		var life: float = maxf(1.0, float(flash.get("life", 1.0)))
		var progress: float = clampf(float(flash.get("age", 0.0)) / life, 0.0, 1.0)
		var center: Vector2 = _as_vector2(flash.get("center", Vector2.ZERO), Vector2.ZERO) + shake_offset
		var is_exit: bool = str(flash.get("kind", "capture")) == "exit"
		var tint: Color = EXIT_TINT if is_exit else PORTAL_TINT
		var hot: Color = EXIT_HOT if is_exit else PORTAL_HOT
		# 짧은 상승 뒤 빠른 감쇠(입장 번쩍 엔벨로프와 같은 결).
		var envelope: float = clampf(progress / 0.15, 0.0, 1.0) if progress < 0.15 else pow(maxf(0.0, 1.0 - (progress - 0.15) / 0.85), 2.4)
		var spread: float = 1.0 - envelope
		ImpactFlareTextureCache.draw_glow(canvas, center, 46.0 + spread * 54.0, tint, envelope * 0.34)
		ImpactFlareTextureCache.draw_burst(canvas, center, 30.0 + spread * 44.0, hot, envelope * 0.46)
		ImpactFlareTextureCache.draw_glow(canvas, center, 14.0 + spread * 10.0, Color(1.0, 0.98, 0.92), envelope * 0.78)
		for index in range(5):
			var angle: float = float(index) * TAU / 5.0 + progress * 2.6 + (0.9 if is_exit else 0.0)
			var orbit: float = 14.0 + spread * 34.0
			ImpactFlareTextureCache.draw_sparkle(
				canvas,
				center + Vector2(cos(angle) * orbit, sin(angle) * orbit * 0.72),
				3.2 + float(index % 2) * 1.4,
				hot if index % 2 == 0 else tint,
				envelope * 0.55
			)


# 회전 텍스처 쿼드 4점 = draw_primitive(GRT-066), UV 정규화(GRT-033). draw_set_transform 금지(GRT-061).
func _draw_axis_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	axis: Vector2,
	length: float,
	width: float,
	color: Color,
	alpha: float
) -> void:
	if texture == null or alpha <= 0.0 or length <= 0.5 or width <= 0.5:
		return
	var half_axis: Vector2 = axis * (length * 0.5)
	var half_normal := Vector2(-axis.y, axis.x) * (width * 0.5)
	var points := PackedVector2Array([
		center - half_axis - half_normal,
		center + half_axis - half_normal,
		center + half_axis + half_normal,
		center - half_axis + half_normal,
	])
	var tint := Color(color.r, color.g, color.b, alpha)
	var colors := PackedColorArray([tint, tint, tint, tint])
	var uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	canvas.draw_primitive(points, colors, uvs, texture)


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return _as_vector2(source.get(key, fallback), fallback)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
