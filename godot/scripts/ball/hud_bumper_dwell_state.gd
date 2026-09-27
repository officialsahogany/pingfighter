extends RefCounted

# HUD 구슬 범퍼 접촉의 "물리적 눌림" 소유자 — 큰 구슬 3종(기력·플레이어 활주·보스 오브)과
# 초식구슬 5종(스프링).
#
# 공이 접촉 프레임에 즉시 반사되지 않고, 접촉점에서 법선 반대 방향으로 가라앉았다가
# (sink) 잠깐 머문 뒤(hold) 튀어나온다(spring). 그동안 공은 owned-ball skip 계약
# (skip_ball_motion_step, 허공환영 차지·연습모드 홀드와 같은 채널)으로 소유되며,
# 반사 속도(+30%·상한·A9 탈출 보정 적용 완료값)는 접촉 시점에 확정돼 여기 보관됐다가
# 방출 프레임에 그대로 실린다. 페이로드·오디오·히트 펄스는 접촉 프레임 그대로다.
#
# 초식구슬(사용자 결정 2026-09-16): 눌림은 얕고 짧은 스프링 프로필(6px·6f)이고, 방출
# 방향은 물리 반사가 아니라 "전장 중앙 쪽 대각선 위"로 고정된다 — 구슬 군집 하단
# (특히 맨 오른쪽 초식구슬)에 맞은 공이 아래로 떨어져 실점하던 경우를 없앤다. 그 발사
# 방향이 구슬 안쪽을 향하면(아래에서 올려친 공) 물리 반사를 유지한다(터널링 방지).
#
# 표시≠물리 계약: 눌림 깊이는 실제 ball_pos 로 실린다(렌더 오프셋이 아니다).
# 방출 프레임 ball_pos 는 접촉점과 정확히 같고, 그 프레임부터 일반 step_motion 이 돈다.
#
# 시각 소비자(hud_orb_dent_fx_host)는 get_visual_snapshot() 만 읽는다. 구슬 찌그러짐의
# 뒤울림(release 뒤 잔진동)은 호스트 자기 시계라 여기엔 없다.

const DWELL_TOTAL_FRAMES := 8.0
const SINK_END_FRAME := 3.0
const HOLD_END_FRAME := 4.0
# 눌림 깊이(사용자 결정 2026-09-16: 시각적 눌림 2배 → 12→24, 초식 6→12).
const MAX_DEPTH_PX := 24.0
const BIG_ORB_IDS: Array[String] = ["player_gauge", "player_dash", "boss_orb"]

const SKILL_ORB_ID_PREFIX := "skill_orb_"
const SKILL_ORB_TOTAL_FRAMES := 6.0
const SKILL_ORB_SINK_END_FRAME := 2.0
const SKILL_ORB_HOLD_END_FRAME := 3.0
const SKILL_ORB_MAX_DEPTH_PX := 12.0
# 플레이어 쪽 큰 구슬(기력·활주): 물리 반사가 아래(실점 방향)로 향하면 초식구슬처럼 전장
# 중앙 쪽 대각선 위로 바꾼다(사용자 결정 2026-09-16). 위/옆으로 나가는 반사는 그대로.
const PLAYER_BIG_ORB_IDS: Array[String] = ["player_gauge", "player_dash"]
# 초식구슬 스프링 발사: 전장 중앙 쪽 대각선 위. 접촉이 구슬 위쪽이면 더 가파르게,
# 아래쪽이면 더 완만하게(45° ± 10°). 발사 방향이 구슬 안쪽을 향하면 물리 반사 유지.
const SKILL_ORB_LAUNCH_ELEVATION_DEG := 45.0
const SKILL_ORB_LAUNCH_ELEVATION_SWING_DEG := 10.0
const SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT := 0.15
# 군집 갇힘 탈출(사용자 결정 2026-09-16 "5번 정도 튕기다가 빠져나가게"): 패들을 거치지 않은
# HUD 장애물 연속 접촉이 5회에 이르면 그 접촉의 방출을 바꾼다. 기력구슬(허브) 둘레의 초식구슬
# 고리 안쪽 환대(annulus)에 갇힌 공은 고리 사이 틈(≈18px < 공 28.6px)으로는 못 나가므로
# "중앙 쪽 발사"로는 못 빠져나온다 → 눌림 뒤 허브 테두리를 따라(4px 눌린 채) 고리의 열린
# 끝(전장 쪽, +x)까지 굴러간 뒤 마지막 고리 구슬을 비껴 대각선 위(25°)로 튀어나온다(주머니
# 굴림). 굴림 동안 공은 dwell 의 skip 소유 채널에 있어 충돌·스트릭이 없다. 환대 밖(복도 등)은
# 전장 중앙 쪽 1회 발사(복도 축에서 최소 25° 비껴서).
# 가정: 허브는 전장 왼쪽, 고리는 허브 위쪽 반평면에 시계 방향(각도 증가)으로 놓이고 열린
# 쪽이 +x 다(현행 5캐릭터 레이아웃 모두). 고리가 0° 를 가로지르면 굴림하지 않는다.
const CLUSTER_ESCAPE_HITS := 5
const CLUSTER_ESCAPE_MIN_DEVIATION_DEG := 25.0
const POCKET_ROLL_DEPTH_PX := 4.0
const POCKET_ROLL_SPEED_PX := 10.0
const POCKET_ROLL_BLEND_FRAMES := 4.0
const POCKET_ENTRY_MARGIN_DEG := 10.0
const POCKET_EXIT_OVERSHOOT_DEG := 25.0
const POCKET_EXIT_ELEVATION_DEG := 25.0
const POCKET_SCALLOP_SLACK_PX := 16.0
const POCKET_HUB_ID := "player_gauge"

# 맨 오른쪽 초식구슬(고리의 열린 끝, 전장 쪽) 접촉은 어떤 식으로든 위로 나간다(피드백26-5, 2026-09-16):
# 중앙 쪽 발사가 구슬 안쪽을 향해 물리 반사(아래)로 떨어지던 접촉(아래/바깥 아래에서 맞음)은 그 구슬
# 테두리를 따라 바깥 위(45°)까지 굴러(주머니 굴림과 같은 dwell 소유 채널) 대각선 위로 튀어나온다.
const RIM_ROLL_EXIT_ELEVATION_DEG := 45.0
# 액티브 아이템 트레이 밑면 접촉(사용자 결정 2026-09-17): 밑면에 맞은 공은 트레이 아래 모서리(전장 중앙 쪽)로
# 빠져나가 좌측 상단 대각선(전장 중앙 쪽 위)으로 랜덤 각 발사(속력 보존). 밑면 반사가 우측 아래 구석으로 떨어져
# 실점하던 것을 막는다. 각은 게임플레이 결과라 전역 RNG.
const ITEM_TRAY_ID_PREFIXES: Array[String] = ["item_slot_", "item_tray_"]
# 보스 쪽 HUD 장애물(사용자 결정 2026-09-20): 활주구슬(boss_orb) + 스킬카드 트레이(카드·위/아래 캡). 월영참/혈영참
# 검기에 맞아 날아간 공은 이것들을 관통한다(반사·페이로드·눌림 없음). 플레이어 쪽 구슬·아이템 트레이는 대상이 아니다.
const BOSS_ORB_ID := "boss_orb"
const BOSS_SIDE_ID_PREFIXES: Array[String] = ["boss_card_", "boss_tray_cap"]
# 활주 반동 발사(사용자 결정 2026-09-22): 활주구슬(player_dash)과 오른쪽 벽 사이 주머니(36px 틈, 패들 로프가 못 닿는
# 자리)에 들어간 공은 몇 번 튕기다 아래로 떨어져 실점했다. 플레이어가 활주로 그 구슬을 치면(접촉 프레임, 걷기 접촉
# 제외) 구슬 반동이 주머니 쪽 공을 위로 튀겨 올린다. 주머니 = 구슬 중심선 기준 벽 쪽 + 구슬 꼭대기(구슬 r + 공 r)
# 아래. 방향은 수직 위가 기본이고 그 직선이 구슬에 걸리면 벽 쪽 접선까지만 기울인다(최소 앙각 35°). 자유 공이 그
# 기울기로도 못 빠져나가면(구슬 밑) 구슬 테두리를 따라 적도(벽 쪽)까지 굴려 수직 위로 내보낸다(주머니 굴림과 같은
# dwell 소유 채널). 속력은 큰 구슬 반사와 같은 +30%(max_ball_speed 상한). 공이 그 구슬 눌림 중이면 보관된 방출
# 속도를 이 발사로 바꾼다. 기력구슬 쪽은 초식구슬 고리가 있어 대상이 아니다.
const RECOIL_LAUNCH_ORB_IDS: Array[String] = ["player_dash"]
const RECOIL_LAUNCH_SPEED_SCALE := 1.3
const RECOIL_LAUNCH_MIN_ELEVATION_DEG := 35.0
const RECOIL_LAUNCH_CLEARANCE_PX := 1.0
const ITEM_TRAY_UNDERSIDE_MIN_ELEVATION_DEG := 25.0
const ITEM_TRAY_UNDERSIDE_MAX_ELEVATION_DEG := 65.0
const ITEM_TRAY_UNDERSIDE_CLEARANCE_PX := 0.5
const PHASE_NONE := "none"
const PHASE_SINK := "sink"
const PHASE_HOLD := "hold"
const PHASE_SPRING := "spring"
const PHASE_ROLL := "roll"

var _active := false
var _obstacle_id := ""
var _contact_pos := Vector2.ZERO
var _normal := Vector2.UP
var _exit_velocity := Vector2.ZERO
var _elapsed_frames := 0.0
var _serial := 0
var _released_serial := 0
var _obstacle_center := Vector2.ZERO
var _obstacle_radius := 0.0
var _total_frames := DWELL_TOTAL_FRAMES
var _sink_end_frame := SINK_END_FRAME
var _hold_end_frame := HOLD_END_FRAME
var _max_depth_px := MAX_DEPTH_PX
# 마지막 방출의 정체(연출 소유자가 방출 프레임 뒤에도 읽는다). reset() 이 지운다.
var _last_release: Dictionary = {}
# 주머니 굴림(비어 있으면 일반 눌림). build_pocket_roll 결과 + 시작 극좌표·스윕·프레임 수.
var _roll: Dictionary = {}
# 마지막으로 소비한 활주 반동 요청 serial(hud_obstacle_hit_state.paddle_dash_recoil). 단조 — reset() 이 되감지 않는다.
var _recoil_serial_seen := 0
# 성공한 활주 반동 수(방출 속도 교체·즉시 발사·테두리 굴림 시작). 단조 — reset() 이 되감지 않는다. 요청 소비 번호는
# 실패(대상 아닌 구슬·주머니 밖·다른 소유자)에도 오르므로 "구출"을 판정하는 연출(hud_dash_pocket_alert)은 이 값을 본다.
var _recoil_launch_serial := 0


static func is_big_orb(obstacle_id: String) -> bool:
	return obstacle_id in BIG_ORB_IDS


static func is_skill_orb(obstacle_id: String) -> bool:
	return obstacle_id.begins_with(SKILL_ORB_ID_PREFIX)


# 눌림을 타는 장애물: 큰 구슬 3종 + 초식구슬. 아이템 슬롯·보스 카드·트레이 캡은 즉시 반사.
static func is_item_tray(obstacle_id: String) -> bool:
	for prefix in ITEM_TRAY_ID_PREFIXES:
		if obstacle_id.begins_with(prefix):
			return true
	return false


# 검기 관통 대상(보스 활주구슬·스킬카드·카드 트레이 캡). 플레이어 쪽 큰 구슬은 BIG_ORB 라도 false.
static func is_boss_side(obstacle_id: String) -> bool:
	if obstacle_id == BOSS_ORB_ID:
		return true
	for prefix in BOSS_SIDE_ID_PREFIXES:
		if obstacle_id.begins_with(prefix):
			return true
	return false


# 아이템 트레이 장애물(슬롯 면·위/아래 캡) 전체를 감싸는 rect. 트레이가 없으면 빈 Rect2.
static func item_tray_union_rect(hud_obstacles: Array) -> Rect2:
	var union := Rect2()
	var found := false
	for obstacle in hud_obstacles:
		if not (obstacle is Dictionary) or not is_item_tray(str(obstacle.get("id", ""))):
			continue
		var rect: Variant = obstacle.get("rect", null)
		if not (rect is Rect2):
			continue
		union = rect if not found else union.merge(rect)
		found = true
	return union


# 트레이 밑면(normal 아래 = 공이 트레이 아래에서 올라와 맞음) 발사 계획. 밑면이 아니면 빈 Dictionary.
# ball_pos: 트레이 아래 모서리 바깥(전장 중앙 쪽), ball_vel: 그쪽 위 대각선 25~65도(전역 RNG) × 속력.
static func build_item_tray_underside_launch(reflected: Vector2, normal: Vector2, tray: Rect2, ball_radius: float, field_width: float) -> Dictionary:
	if normal.y <= 0.5 or not tray.has_area():
		return {}
	var speed := reflected.length()
	if speed <= 0.0001:
		return {}
	var side := 1.0 if tray.get_center().x <= field_width * 0.5 else -1.0
	var elevation := deg_to_rad(randf_range(ITEM_TRAY_UNDERSIDE_MIN_ELEVATION_DEG, ITEM_TRAY_UNDERSIDE_MAX_ELEVATION_DEG))
	var corner_x := tray.position.x - ball_radius - ITEM_TRAY_UNDERSIDE_CLEARANCE_PX if side < 0.0 else tray.end.x + ball_radius + ITEM_TRAY_UNDERSIDE_CLEARANCE_PX
	return {
		"ball_pos": Vector2(corner_x, tray.end.y + ball_radius + ITEM_TRAY_UNDERSIDE_CLEARANCE_PX),
		"ball_vel": Vector2(side * cos(elevation), -sin(elevation)) * speed,
		"elevation_deg": rad_to_deg(elevation),
	}


static func is_dwell_target(obstacle_id: String) -> bool:
	return is_big_orb(obstacle_id) or is_skill_orb(obstacle_id)


static func is_recoil_launch_orb(obstacle_id: String) -> bool:
	return obstacle_id in RECOIL_LAUNCH_ORB_IDS


# 활주 반동 주머니 판정: 공 중심이 구슬 중심선 기준 벽 쪽(전장 중앙 반대쪽)이고 구슬 꼭대기(구슬 r + 공 r) 아래.
static func is_in_orb_wall_pocket(ball_pos: Vector2, orb_center: Vector2, orb_radius: float, ball_radius: float, field_width: float) -> bool:
	var side := 1.0 if orb_center.x > field_width * 0.5 else -1.0
	if (ball_pos.x - orb_center.x) * side <= 0.0:
		return false
	return ball_pos.y > orb_center.y - orb_radius - ball_radius


# 활주 반동 발사 계획. 주머니 밖이면 빈 dict. "ball_vel" = 발사 속도(속력 +30%·상한), "clean" = 수직 위 직선(또는 최소
# 앙각 안의 벽 쪽 접선)이 구슬 도달 원(구슬 r + 공 r + 여유)에 걸리지 않고, 벽에서 한 번 반사된 뒤(벽 기준 거울상 구슬로
# 펼쳐서 판정)에도 걸리지 않는가. clean 이 아니면 호출자는 굴림으로 대체한다(구슬 밑에서 낮게 쏘면 벽 반사 뒤 구슬
# 옆면에 되맞아 다시 떨어진다).
static func compute_recoil_launch(ball_pos: Vector2, speed: float, ball_radius: float, orb_center: Vector2, orb_radius: float, field_width: float, max_speed: float) -> Dictionary:
	if speed <= 0.0001 or orb_radius <= 0.0 or orb_center == Vector2.INF:
		return {}
	if not is_in_orb_wall_pocket(ball_pos, orb_center, orb_radius, ball_radius, field_width):
		return {}
	var side := 1.0 if orb_center.x > field_width * 0.5 else -1.0
	var to_center := orb_center - ball_pos
	var distance := to_center.length()
	var reach := orb_radius + ball_radius + RECOIL_LAUNCH_CLEARANCE_PX
	var tilt := 0.0
	# 수직 위 직선이 도달 원에 걸리는가: 중심이 공보다 위에 있고 옆 거리가 도달 반경보다 작을 때. 걸리면 벽 쪽으로
	# 접선(중심 방향에서 반각 asin(reach/d))까지 기울인다. 공이 중심선 벽 쪽에 있으므로 벽 쪽 회전은 늘 중심에서 멀어진다.
	if distance > 0.0001 and to_center.y < 0.0 and absf(to_center.x) < reach:
		var half_cone := asin(clampf(reach / distance, 0.0, 1.0))
		var off_axis := acos(clampf(-to_center.y / distance, -1.0, 1.0))
		tilt = maxf(0.0, half_cone - off_axis)
	var max_tilt := deg_to_rad(90.0 - RECOIL_LAUNCH_MIN_ELEVATION_DEG)
	var clean := tilt <= max_tilt + 0.0001
	var direction := Vector2.UP.rotated(side * minf(tilt, max_tilt))
	if clean and tilt > 0.0:
		# 벽 반사 뒤 되맞음: 공 중심이 닿는 벽선(field_width - 공 r / 공 r) 기준 거울상 구슬을 같은 반직선으로 판정한다.
		var wall_line := field_width - ball_radius if side > 0.0 else ball_radius
		var to_mirror := Vector2(wall_line * 2.0 - orb_center.x, orb_center.y) - ball_pos
		if to_mirror.dot(direction) > 0.0 and absf(to_mirror.cross(direction)) < reach:
			clean = false
	var launch_speed := speed * RECOIL_LAUNCH_SPEED_SCALE
	if max_speed > 0.0:
		launch_speed = minf(launch_speed, max_speed)
	return {
		"ball_vel": direction * launch_speed,
		"clean": clean,
	}


# 활주 반동 굴림 계획(clean 발사가 없을 때): 허브 = 활주구슬. 테두리를 따라 벽 쪽 적도(오른쪽 구슬 0°)까지 짧은 쪽으로
# 굴러 수직 위로 방출한다 — 적도 방출점에서 수직 위 직선은 도달 원에 걸리지 않는다.
static func build_recoil_rim_roll(ball_pos: Vector2, speed: float, ball_radius: float, orb_center: Vector2, orb_radius: float, field_width: float, max_speed: float) -> Dictionary:
	if speed <= 0.0001 or ball_radius <= 0.0 or orb_radius <= 0.0 or orb_center == Vector2.INF:
		return {}
	var side := 1.0 if orb_center.x > field_width * 0.5 else -1.0
	var start := ball_pos - orb_center
	if start.length_squared() <= 0.0001:
		return {}
	var exit_angle := 0.0 if side > 0.0 else PI
	var inner := orb_radius + ball_radius
	var launch_speed := speed * RECOIL_LAUNCH_SPEED_SCALE
	if max_speed > 0.0:
		launch_speed = minf(launch_speed, max_speed)
	return {
		"hub_id": "",
		"hub_center": orb_center,
		"hub_radius": orb_radius,
		"inner_radius": inner,
		"roll_radius": inner - POCKET_ROLL_DEPTH_PX,
		"exit_angle": exit_angle,
		"sweep": wrapf(exit_angle - start.angle(), -PI, PI),
		"release_pos": orb_center + Vector2(side, 0.0) * (inner + 0.5),
		"exit_velocity": Vector2.UP * launch_speed,
	}


# id 가 같은 원형 HUD 장애물. 없으면 빈 dict.
static func find_circle_obstacle(hud_obstacles: Array, obstacle_id: String) -> Dictionary:
	for obstacle in hud_obstacles:
		if not (obstacle is Dictionary) or str(obstacle.get("shape", "")) != "circle":
			continue
		if str(obstacle.get("id", "")) == obstacle_id and obstacle.get("center", null) is Vector2:
			return obstacle
	return {}


static func is_player_big_orb(obstacle_id: String) -> bool:
	return obstacle_id in PLAYER_BIG_ORB_IDS


# 플레이어 쪽 큰 구슬 상승 반사: 반사가 아래로 향할 때만 스프링 발사(중앙 쪽 대각선 위)로 대체.
# 발사가 구슬 안쪽을 향하면(아래에서 올려친 공) 물리 반사 유지. 속력(+30% 반영값) 보존.
static func compute_player_orb_updraft(reflected: Vector2, normal: Vector2, obstacle_center: Vector2, field_width: float) -> Vector2:
	if reflected.y <= 0.0:
		return reflected
	return compute_skill_orb_launch(reflected, normal, obstacle_center, field_width)


# 군집 탈출 방향(환대 밖): 접촉점에서 전장 중앙을 향한 단위 벡터(속력 보존). 그 방향이 방금
# 맞은 장애물 안쪽을 향하면 접선 반사로 바깥쪽으로 돌리고, 들어온 속도 축(복도 축)과 거의
# 나란하면 축에서 최소 25° 비껴 내보낸다(마주 보는 두 면 사이 왕복 유지 차단).
static func compute_cluster_escape(reflected: Vector2, normal: Vector2, incoming: Vector2, contact_pos: Vector2, field_width: float, field_height: float = 750.0) -> Vector2:
	var speed := reflected.length()
	if speed <= 0.0001:
		return reflected
	var unit_normal := normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	var to_center := Vector2(field_width * 0.5, field_height * 0.5) - contact_pos
	var direction := to_center.normalized() if to_center.length_squared() > 0.0001 else unit_normal
	if direction.dot(unit_normal) < SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT:
		# 중앙이 방금 맞은 면 뒤에 있으면 면을 따라 중앙 쪽으로 흐르는 접선 성분에 바깥 법선을
		# 섞어 내보낸다.
		var tangential := direction - direction.dot(unit_normal) * unit_normal
		if tangential.length() < 0.5:
			var perpendicular := Vector2(-unit_normal.y, unit_normal.x)
			tangential = perpendicular if perpendicular.dot(to_center) >= 0.0 else -perpendicular
		direction = (tangential.normalized() * 0.8 + unit_normal * 0.6).normalized()
	var min_deviation := deg_to_rad(CLUSTER_ESCAPE_MIN_DEVIATION_DEG)
	if incoming.length_squared() > 0.0001:
		var axis := incoming.normalized()
		if absf(direction.dot(axis)) > cos(min_deviation):
			var along := axis * signf(direction.dot(axis))
			var perpendicular := Vector2(-along.y, along.x)
			if perpendicular.dot(to_center) < 0.0:
				perpendicular = -perpendicular
			var deviated := along * cos(min_deviation) + perpendicular * sin(min_deviation)
			if deviated.dot(unit_normal) < SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT:
				deviated = along * cos(min_deviation) - perpendicular * sin(min_deviation)
			if deviated.dot(unit_normal) >= SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT:
				direction = deviated.normalized()
	return direction * speed


# 주머니 굴림 계획. 접촉점이 허브(기력구슬)+초식구슬 고리의 환대 안(허브 표면 ~ 고리 안쪽면,
# 고리 사이 스캘럽 여유 포함)이고 고리의 각도 범위(입구 여유 10° ~ 출구 오버슛 25°) 안일 때만
# 계획을 돌려주고, 아니면 빈 dict(환대 밖 → 중앙 발사). 출구각 = 마지막 고리 구슬 각 + 그
# 구슬의 각 반폭 + 25°. 방출은 +x 쪽 대각선 위 25°(속력 보존): 두 캐릭터 고리 모두에서 마지막
# 고리 구슬을 ≥ 4px 비껴간다(hud_cluster_escape_smoke 가 기하로 판정).
static func build_pocket_roll(contact_pos: Vector2, speed: float, ball_radius: float, hud_obstacles: Array) -> Dictionary:
	if speed <= 0.0001 or ball_radius <= 0.0:
		return {}
	var hub := Vector2.INF
	var hub_radius := 0.0
	var ring: Array[Vector2] = []
	var ring_radius := 0.0
	for obstacle in hud_obstacles:
		if not (obstacle is Dictionary) or str(obstacle.get("shape", "")) != "circle":
			continue
		var center: Variant = obstacle.get("center", null)
		if not (center is Vector2):
			continue
		var id := str(obstacle.get("id", ""))
		if id == POCKET_HUB_ID:
			hub = center
			hub_radius = float(obstacle.get("radius", 0.0))
		elif is_skill_orb(id):
			ring.append(center)
			ring_radius = float(obstacle.get("radius", 0.0))
	if hub == Vector2.INF or hub_radius <= 0.0 or ring.is_empty() or ring_radius <= 0.0:
		return {}
	var ring_distance := 0.0
	var first_angle := INF
	var last_angle := -INF
	for center in ring:
		ring_distance += hub.distance_to(center)
		var angle := fposmod((center - hub).angle(), TAU)
		first_angle = minf(first_angle, angle)
		last_angle = maxf(last_angle, angle)
	ring_distance /= float(ring.size())
	if last_angle - first_angle > PI:
		return {}
	var half_extent := asin(clampf((ring_radius + ball_radius) / maxf(0.0001, ring_distance), 0.0, 1.0))
	var entry_angle := first_angle - half_extent - deg_to_rad(POCKET_ENTRY_MARGIN_DEG)
	var exit_angle := last_angle + half_extent + deg_to_rad(POCKET_EXIT_OVERSHOOT_DEG)
	var offset := contact_pos - hub
	var inner := hub_radius + ball_radius
	var outer := ring_distance - ring_radius - ball_radius + POCKET_SCALLOP_SLACK_PX
	if offset.length() < inner - 2.0 or offset.length() > outer:
		return {}
	if fposmod(offset.angle() - entry_angle, TAU) > fposmod(exit_angle - entry_angle, TAU):
		return {}
	var elevation := deg_to_rad(POCKET_EXIT_ELEVATION_DEG)
	return {
		"hub_center": hub,
		"hub_radius": hub_radius,
		"inner_radius": inner,
		"roll_radius": inner - POCKET_ROLL_DEPTH_PX,
		"exit_angle": exit_angle,
		"release_pos": hub + Vector2(cos(exit_angle), sin(exit_angle)) * (inner + 0.5),
		"exit_velocity": Vector2(cos(elevation), -sin(elevation)) * speed,
	}


# 고리에서 전장 쪽으로 가장 멀리 나온(중심 x 최대) 초식구슬 id. 없으면 "".
static func rightmost_skill_orb_id(hud_obstacles: Array) -> String:
	var best_id := ""
	var best_x := -INF
	for obstacle in hud_obstacles:
		if not (obstacle is Dictionary):
			continue
		var id := str(obstacle.get("id", ""))
		var center: Variant = obstacle.get("center", null)
		if not is_skill_orb(id) or not (center is Vector2):
			continue
		if (center as Vector2).x > best_x:
			best_x = (center as Vector2).x
			best_id = id
	return best_id


# 맨 오른쪽 초식구슬 테두리 굴림 계획: 허브 = 그 구슬. 출구 = 바깥(전장 중앙 쪽) 대각선 위 45°,
# 스윕은 출구까지 짧은 쪽(부호 있음). 방출 = 출구 방향 그대로(속력 보존) → 반드시 위로 나간다.
static func build_orb_rim_roll(contact_pos: Vector2, speed: float, ball_radius: float, orb_center: Vector2, orb_radius: float, field_width: float) -> Dictionary:
	if speed <= 0.0001 or ball_radius <= 0.0 or orb_radius <= 0.0 or orb_center == Vector2.INF:
		return {}
	var side := 1.0 if orb_center.x <= field_width * 0.5 else -1.0
	var elevation := deg_to_rad(RIM_ROLL_EXIT_ELEVATION_DEG)
	var exit_dir := Vector2(side * cos(elevation), -sin(elevation))
	var exit_angle := exit_dir.angle()
	var start := contact_pos - orb_center
	if start.length_squared() <= 0.0001:
		return {}
	var inner := orb_radius + ball_radius
	var sweep := wrapf(exit_angle - start.angle(), -PI, PI)
	return {
		"hub_id": "",
		"hub_center": orb_center,
		"hub_radius": orb_radius,
		"inner_radius": inner,
		"roll_radius": inner - POCKET_ROLL_DEPTH_PX,
		"exit_angle": exit_angle,
		"sweep": sweep,
		"release_pos": orb_center + exit_dir * (inner + 0.5),
		"exit_velocity": exit_dir * speed,
	}


# 초식구슬 스프링 발사 속도. reflected 는 A9 탈출 보정까지 끝난 물리 반사 속도(속력 보존).
# side: 구슬이 전장 왼쪽 절반이면 +1(오른쪽 위로), 오른쪽 절반이면 -1(왼쪽 위로).
static func compute_skill_orb_launch(reflected: Vector2, normal: Vector2, obstacle_center: Vector2, field_width: float) -> Vector2:
	var speed := reflected.length()
	if speed <= 0.0001:
		return reflected
	var side := 1.0 if obstacle_center.x <= field_width * 0.5 else -1.0
	var unit_normal := normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	# 캔버스 y-down: normal.y < 0 = 구슬 위쪽 접촉 → 더 가파르게.
	var elevation := deg_to_rad(SKILL_ORB_LAUNCH_ELEVATION_DEG - SKILL_ORB_LAUNCH_ELEVATION_SWING_DEG * clampf(unit_normal.y, -1.0, 1.0))
	var launch := Vector2(side * cos(elevation), -sin(elevation))
	if launch.dot(unit_normal) < SKILL_ORB_LAUNCH_MIN_OUTWARD_DOT:
		return reflected
	return launch * speed


func is_active() -> bool:
	return _active


func get_serial() -> int:
	return _serial


func get_exit_velocity() -> Vector2:
	return _exit_velocity


func get_max_depth_px() -> float:
	return _max_depth_px


func get_total_frames() -> float:
	return _total_frames


func is_pocket_roll() -> bool:
	return _active and not _roll.is_empty()


func get_pocket_roll() -> Dictionary:
	return _roll


func get_recoil_serial_seen() -> int:
	return _recoil_serial_seen


func get_recoil_launch_serial() -> int:
	return _recoil_launch_serial


# 활주 반동 발사 소비(공 경로, apply_dwell_ball_motion 뒤·프레임당 1회). 요청은 적중 여부와 무관하게 한 번만 시도한다.
# 요청이 없거나 대상 구슬이 아니면 빈 dict.
#  - 이 구슬 눌림 중(굴림 아님): 보관된 방출 속도를 접촉점 기준 발사로 바꾼다 → {"override": true, "ball_vel"} (방출 프레임에 실린다).
#  - 다른 소유자(ball_owned)·다른 구슬 눌림·굴림 중: 손대지 않는다 → 빈 dict.
#  - 자유 공, 주머니 안: clean 발사면 {"ball_vel"}; 아니면 테두리 굴림을 시작하고 {"roll": true, "ball_vel": ZERO, "skip_ball_motion_step": true}.
#  - 성공(빈 dict 가 아닌 반환)마다 _recoil_launch_serial 을 올린다(get_recoil_launch_serial).
func consume_paddle_dash_recoil(hits: Object, ball_pos: Vector2, ball_vel: Vector2, ball_radius: float, hud_obstacles: Array, field_width: float, max_speed: float, ball_owned: bool) -> Dictionary:
	if hits == null or not hits.has_method("has_pending_paddle_dash_recoil") or not bool(hits.has_pending_paddle_dash_recoil(_recoil_serial_seen)):
		return {}
	var request: Variant = hits.get("paddle_dash_recoil")
	if not (request is Dictionary):
		return {}
	_recoil_serial_seen = int(request.get("serial", _recoil_serial_seen))
	var obstacle_id := str(request.get("obstacle_id", ""))
	if not is_recoil_launch_orb(obstacle_id):
		return {}
	var orb := find_circle_obstacle(hud_obstacles, obstacle_id)
	if orb.is_empty():
		return {}
	var center: Vector2 = orb.get("center", Vector2.INF)
	var radius := float(orb.get("radius", 0.0))
	if _active:
		if _obstacle_id != obstacle_id or not _roll.is_empty():
			return {}
		var held: Dictionary = compute_recoil_launch(_contact_pos, _exit_velocity.length(), ball_radius, center, radius, field_width, max_speed)
		if held.is_empty():
			return {}
		_exit_velocity = held.ball_vel
		_recoil_launch_serial += 1
		return {"override": true, "ball_vel": _exit_velocity}
	if ball_owned:
		return {}
	var launch: Dictionary = compute_recoil_launch(ball_pos, ball_vel.length(), ball_radius, center, radius, field_width, max_speed)
	if launch.is_empty():
		return {}
	if bool(launch.get("clean", false)):
		_recoil_launch_serial += 1
		return {"ball_vel": launch.ball_vel}
	var roll := build_recoil_rim_roll(ball_pos, ball_vel.length(), ball_radius, center, radius, field_width, max_speed)
	if roll.is_empty():
		_recoil_launch_serial += 1
		return {"ball_vel": launch.ball_vel}
	begin_pocket_roll(obstacle_id, ball_pos, (ball_pos - center).normalized(), roll, center, radius)
	_recoil_launch_serial += 1
	return {"roll": true, "ball_vel": Vector2.ZERO, "skip_ball_motion_step": true}


func begin(obstacle_id: String, contact_pos: Vector2, normal: Vector2, exit_velocity: Vector2, obstacle_center: Vector2 = Vector2.INF, obstacle_radius: float = 0.0) -> void:
	_active = true
	_obstacle_id = obstacle_id
	_contact_pos = contact_pos
	_normal = normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP
	_exit_velocity = exit_velocity
	_elapsed_frames = 0.0
	_serial += 1
	_obstacle_center = obstacle_center
	_obstacle_radius = maxf(0.0, obstacle_radius)
	if is_skill_orb(obstacle_id):
		_total_frames = SKILL_ORB_TOTAL_FRAMES
		_sink_end_frame = SKILL_ORB_SINK_END_FRAME
		_hold_end_frame = SKILL_ORB_HOLD_END_FRAME
		_max_depth_px = SKILL_ORB_MAX_DEPTH_PX
	else:
		_total_frames = DWELL_TOTAL_FRAMES
		_sink_end_frame = SINK_END_FRAME
		_hold_end_frame = HOLD_END_FRAME
		_max_depth_px = MAX_DEPTH_PX
	_roll = {}


# 주머니 굴림 눌림: 맞은 구슬의 sink→hold 프로필 뒤 방출 대신 허브 테두리를 따라 출구각까지
# 굴러(반경은 눌린 자리에서 굴림 반경으로 4프레임 블렌드) 계획된 방출 속도로 튀어나온다.
func begin_pocket_roll(obstacle_id: String, contact_pos: Vector2, normal: Vector2, roll: Dictionary, obstacle_center: Vector2 = Vector2.INF, obstacle_radius: float = 0.0) -> void:
	begin(obstacle_id, contact_pos, normal, roll.get("exit_velocity", Vector2.ZERO), obstacle_center, obstacle_radius)
	var hub: Vector2 = roll.get("hub_center", Vector2.ZERO)
	var sunk := _contact_pos - _normal * _max_depth_px
	var start := sunk - hub
	var roll_radius := float(roll.get("roll_radius", 0.0))
	# 계획이 부호 있는 스윕을 주면(구슬 테두리 굴림) 그대로, 아니면 허브 주머니 규약(각도 증가 방향).
	var sweep := float(roll.get("sweep", fposmod(float(roll.get("exit_angle", 0.0)) - start.angle(), TAU)))
	var frames := maxf(2.0, ceilf(absf(sweep) * roll_radius / POCKET_ROLL_SPEED_PX))
	_roll = roll.duplicate()
	_roll["start_radius"] = start.length()
	_roll["start_angle"] = start.angle()
	_roll["sweep"] = sweep
	_roll["frames"] = frames
	_total_frames = _hold_end_frame + frames


func reset() -> void:
	_active = false
	_obstacle_id = ""
	_elapsed_frames = 0.0
	_exit_velocity = Vector2.ZERO
	_roll = {}


# 라운드/서브/취소 정리: 방출 정보까지 지워 다음 라운드에 뒤울림이 새지 않게 한다.
func clear_release_history() -> void:
	_last_release = {}


func get_last_release() -> Dictionary:
	return _last_release


# 프레임마다 skip 조기 반환 앞에서 호출된다. 소유 중이면 위치·정지·skip 을 돌려주고,
# 방출 프레임에는 접촉점·반사 속도·skip 해제를 돌려준 뒤 비활성이 된다.
func apply_dwell_ball_motion(fps_scale: float) -> Dictionary:
	if not _active:
		return {}
	_elapsed_frames += maxf(0.0, fps_scale)
	if _elapsed_frames >= _total_frames:
		var exit_velocity := _exit_velocity
		var contact := _contact_pos
		var rolling := not _roll.is_empty()
		if rolling:
			contact = _roll.get("release_pos", _contact_pos)
		_released_serial = _serial
		_last_release = {
			"obstacle_id": _roll_obstacle_id() if rolling else _obstacle_id,
			"normal": _roll_normal(_elapsed_frames) if rolling else _normal,
			"contact_pos": _roll_contact_pos(_elapsed_frames) if rolling else _contact_pos,
			"serial": _serial,
			"obstacle_center": _roll.get("hub_center", _obstacle_center) if rolling else _obstacle_center,
			"obstacle_radius": float(_roll.get("hub_radius", _obstacle_radius)) if rolling else _obstacle_radius,
			"max_depth_px": MAX_DEPTH_PX if rolling else _max_depth_px,
		}
		reset()
		return {
			"ball_pos": contact,
			"ball_vel": exit_velocity,
			"skip_ball_motion_step": false,
		}
	return {
		"ball_pos": get_current_ball_pos(),
		"ball_vel": Vector2.ZERO,
		"skip_ball_motion_step": true,
	}


# 현재 프레임의 실제 ball_pos: 눌림(sink→hold) 동안은 접촉점에서 법선 반대로 가라앉은 자리,
# 굴림 구간은 허브 극좌표(반경 블렌드·각도 선형 스윕).
func get_current_ball_pos() -> Vector2:
	if not _roll.is_empty() and _elapsed_frames > _hold_end_frame:
		return _roll_ball_pos(_elapsed_frames)
	return _contact_pos - _normal * get_current_depth_px()


# 굴림의 눌림 주체 id: 계획의 hub_id(빈 문자열 = 맞은 구슬 자신), 없으면 허브(기력구슬).
func _roll_obstacle_id() -> String:
	var hub_id := str(_roll.get("hub_id", POCKET_HUB_ID))
	return _obstacle_id if hub_id.is_empty() else hub_id


func _roll_progress(elapsed_frames: float) -> float:
	return clampf((elapsed_frames - _hold_end_frame) / maxf(0.0001, float(_roll.get("frames", 1.0))), 0.0, 1.0)


func _roll_radius_at(elapsed_frames: float) -> float:
	var blend := clampf((elapsed_frames - _hold_end_frame) / POCKET_ROLL_BLEND_FRAMES, 0.0, 1.0)
	blend = blend * blend * (3.0 - 2.0 * blend)
	return lerpf(float(_roll.get("start_radius", 0.0)), float(_roll.get("roll_radius", 0.0)), blend)


func _roll_angle_at(elapsed_frames: float) -> float:
	return float(_roll.get("start_angle", 0.0)) + float(_roll.get("sweep", 0.0)) * _roll_progress(elapsed_frames)


func _roll_normal(elapsed_frames: float) -> Vector2:
	var angle := _roll_angle_at(elapsed_frames)
	return Vector2(cos(angle), sin(angle))


func _roll_ball_pos(elapsed_frames: float) -> Vector2:
	var hub: Vector2 = _roll.get("hub_center", Vector2.ZERO)
	return hub + _roll_normal(elapsed_frames) * _roll_radius_at(elapsed_frames)


# 굴림 중 허브 눌림 깊이: 허브 접촉 반경(허브 r + 공 r)보다 안쪽으로 들어온 만큼(≥ 0).
func _roll_depth_px(elapsed_frames: float) -> float:
	return maxf(0.0, float(_roll.get("inner_radius", 0.0)) - _roll_radius_at(elapsed_frames))


func _roll_contact_pos(elapsed_frames: float) -> Vector2:
	var hub: Vector2 = _roll.get("hub_center", Vector2.ZERO)
	return hub + _roll_normal(elapsed_frames) * float(_roll.get("inner_radius", 0.0))


func get_current_depth_px() -> float:
	return get_depth_px_for_profile(_elapsed_frames, _max_depth_px, _total_frames, _sink_end_frame, _hold_end_frame)


# 큰 구슬 기본 프로필(12px·8f) — 기존 씰·연출 계약 유지.
static func get_depth_px(elapsed_frames: float) -> float:
	return get_depth_px_for_profile(elapsed_frames, MAX_DEPTH_PX, DWELL_TOTAL_FRAMES, SINK_END_FRAME, HOLD_END_FRAME)


static func get_depth_px_for_profile(elapsed_frames: float, max_depth: float, total_frames: float, sink_end: float, hold_end: float) -> float:
	var t := clampf(elapsed_frames, 0.0, total_frames)
	if t <= sink_end:
		# 가라앉기: ease-out(빠르게 들어가 느려짐).
		var u := t / maxf(0.0001, sink_end)
		return max_depth * (1.0 - (1.0 - u) * (1.0 - u))
	if t <= hold_end:
		return max_depth
	# 튀어나오기: ease-in-out.
	var v := (t - hold_end) / maxf(0.0001, total_frames - hold_end)
	var s := v * v * (3.0 - 2.0 * v)
	return max_depth * (1.0 - s)


static func get_phase_for(elapsed_frames: float, sink_end: float = SINK_END_FRAME, hold_end: float = HOLD_END_FRAME) -> String:
	if elapsed_frames <= sink_end:
		return PHASE_SINK
	if elapsed_frames <= hold_end:
		return PHASE_HOLD
	return PHASE_SPRING


func get_visual_snapshot() -> Dictionary:
	if not _active:
		return {}
	if not _roll.is_empty() and _elapsed_frames > _hold_end_frame:
		# 굴림 구간: 굴리는 구슬(허브 주머니 = 기력구슬, 테두리 굴림 = 맞은 초식구슬) 테두리를 따라
		# 움직이는 눌림으로 보인다.
		var roll_depth := _roll_depth_px(_elapsed_frames)
		return {
			"active": true,
			"obstacle_id": _roll_obstacle_id(),
			"contact_pos": _roll_contact_pos(_elapsed_frames),
			"normal": _roll_normal(_elapsed_frames),
			"depth_px": roll_depth,
			"depth_ratio": roll_depth / MAX_DEPTH_PX,
			"max_depth_px": MAX_DEPTH_PX,
			"elapsed_frames": _elapsed_frames,
			"progress": clampf(_elapsed_frames / _total_frames, 0.0, 1.0),
			"phase": PHASE_ROLL,
			"serial": _serial,
			"ball_pos": _roll_ball_pos(_elapsed_frames),
			"obstacle_center": _roll.get("hub_center", _obstacle_center),
			"obstacle_radius": float(_roll.get("hub_radius", _obstacle_radius)),
		}
	var depth := get_current_depth_px()
	return {
		"active": true,
		"obstacle_id": _obstacle_id,
		"contact_pos": _contact_pos,
		"normal": _normal,
		"depth_px": depth,
		"depth_ratio": depth / maxf(0.0001, _max_depth_px),
		"max_depth_px": _max_depth_px,
		"elapsed_frames": _elapsed_frames,
		"progress": clampf(_elapsed_frames / _total_frames, 0.0, 1.0),
		"phase": get_phase_for(_elapsed_frames, _sink_end_frame, _hold_end_frame),
		"serial": _serial,
		"ball_pos": _contact_pos - _normal * depth,
		"obstacle_center": _obstacle_center,
		"obstacle_radius": _obstacle_radius,
	}


# 방출 직후 한 번만 true 를 돌려준다(스플래시 one-shot 게이트용).
func consume_release(serial_seen: int) -> bool:
	return _released_serial > serial_seen
