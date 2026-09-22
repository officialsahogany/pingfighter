extends RefCounted

# 호란 회화 조준 시트의 손(그립) 앵커 + 무기 오버레이 정본 (2026-09-22, 사용자 결정: 트윈스틱
# 조준 · 이동 중에도 조준 자세 · 뼈대 먼저·오버레이 임시).
#
# 몸 시트는 전부 빈 그립(무기 없음)이고 무기는 오버레이 한 장을 그립 앵커에서 마우스 각으로
# 돌려 얹는다. 앵커는 160x160 셀 좌표(양손 주먹의 중앙), 프레임별 8개. 오버레이는 위(-y)를
# 향해 그린 무기 PNG 이며 `pivot` 은 그립 자리, `muzzle` 은 총구 자리(둘 다 draw_size 단위).
#   overlay_top_left = anchor - pivot            (각 0 일 때)
#   회전은 anchor 를 축으로 aim_angle(0 = 위, + = 오른쪽)만큼.
#   muzzle_source   = anchor + rotate(muzzle - pivot, aim_angle)   ← 발사 기하 총구(셀 좌표)
# 배치 1 오버레이: 단총통·삼안속총·연주총통·투망총통·신기화전은 환격전 회화 원화.
# 범위 밖인 bazooka·bowling_trap·suicide_drone 은 옛 b2v2 원근 스프라이트를 유지한다.

const BAND_LEFT := "left"
const BAND_CENTER := "center"
const BAND_RIGHT := "right"

const ANIM_AIM_IDLE := {
	BAND_LEFT: "aim_idle_left",
	BAND_CENTER: "aim_idle_center",
	BAND_RIGHT: "aim_idle_right",
}
# [걷는 방향][조준 띠]
const ANIM_AIM_WALK := {
	"left": {BAND_LEFT: "aim_walk_left_left", BAND_CENTER: "aim_walk_left_center", BAND_RIGHT: "aim_walk_left_right"},
	"right": {BAND_LEFT: "aim_walk_right_left", BAND_CENTER: "aim_walk_right_center", BAND_RIGHT: "aim_walk_right_right"},
}
const ANIM_DASH := {"left": "dash_left", "right": "dash_right"}
const ANIM_DASH_RECOVER := {"left": "dash_recover_left", "right": "dash_recover_right"}
const ANIM_CLUB_STRIKE := "club_strike"

# 활주·타격 중엔 무기를 그리지 않는다(빈손 스프린트 / 빈손 스윙; 오버레이가 팔을 따라갈 앵커가
# 아직 없다). 조준 시트에만 오버레이를 얹는다.
const OVERLAY_ANIMATIONS := {
	"aim_idle_left": true, "aim_idle_center": true, "aim_idle_right": true,
	"aim_walk_left_left": true, "aim_walk_left_center": true, "aim_walk_left_right": true,
	"aim_walk_right_left": true, "aim_walk_right_center": true, "aim_walk_right_right": true,
}
# 뒷모습에서 정면 조준은 양손이 몸통에 가려지므로 가운데 띠의 오버레이는 몸 뒤에 그려 총구 쪽만
# 머리 옆으로 보이게 한다(옆 띠는 뻗은 팔 끝이 보이므로 몸 앞).
const OVERLAY_BEHIND_BODY_BANDS := {BAND_CENTER: true}

# 띠별 축 방향 단축(foreshortening). 가운데 띠는 화면 위쪽 = 화면 안쪽(보스 쪽)을 겨누는
# 구간이라 총이 카메라에서 멀어지며 짧게 보여야 한다. 전장을 2D 로 펴 놓은 탓에 각만 그대로
# 쓰면 총이 세로로 꼿꼿이 서서 머리 위 모자·안테나처럼 읽힌다(2026-09-22 환격전 화기 리디자인
# 에서 실측: 투망총통 나팔이 머리 위 깔때기, 신기화전이 깃털 관). 길이(y)만 줄이고 폭은 둔다.
# ★ 표시 = 물리: 단축은 그리기와 `resolve_muzzle_source` 에 **같이** 걸린다. 그리기만 줄이면
#   총구 섬광·발사체가 그려지지 않은 총구 끝에서 나온다.
const BAND_AXIS_SCALE := {BAND_CENTER: 0.85}

# 프레임별 그립 앵커(셀 좌표) — 생성 블록. `py tools/author_commando_aim_anchors.py` 로 재측정하고
# 통째로 붙여 넣는다(--check 가 표류를 잡는다). 옆 띠는 팔 대역(62~104행) 실루엣 바깥끝 9px 의 알파
# 중심 = 주먹. 가운데 띠는 양손이 몸통 뒤에 숨어 가슴 높이 상수(82,64)에서 몸 뒤로 그린다.
const FRAME_ANCHORS := {
	"aim_idle_left": [Vector2(54.6, 87.4), Vector2(54.6, 86.1), Vector2(53.3, 85.5), Vector2(53.6, 85.3), Vector2(54.7, 86.2), Vector2(54.5, 86.6), Vector2(53.4, 86.2), Vector2(54.5, 86.5)],
	"aim_idle_center": [Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0)],
	"aim_idle_right": [Vector2(102.6, 82.4), Vector2(102.7, 82.5), Vector2(106.7, 82.1), Vector2(108.6, 81.1), Vector2(106.5, 80.8), Vector2(104.5, 81.7), Vector2(103.7, 82.6), Vector2(102.7, 82.6)],
	"aim_walk_left_left": [Vector2(53.6, 88.8), Vector2(52.7, 87.5), Vector2(52.8, 87.5), Vector2(54.7, 87.9), Vector2(53.6, 88.8), Vector2(51.7, 89.4), Vector2(52.7, 87.6), Vector2(54.6, 88.2)],
	"aim_walk_left_center": [Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0)],
	"aim_walk_left_right": [Vector2(104.3, 83.5), Vector2(104.4, 85.4), Vector2(99.0, 94.3), Vector2(84.7, 82.2), Vector2(86.5, 81.3), Vector2(94.2, 82.7), Vector2(106.4, 84.2), Vector2(105.2, 82.8)],
	"aim_walk_right_left": [Vector2(59.1, 83.1), Vector2(57.0, 80.7), Vector2(55.0, 79.9), Vector2(54.1, 80.2), Vector2(55.2, 81.0), Vector2(58.2, 81.6), Vector2(59.1, 82.3), Vector2(58.9, 84.2)],
	"aim_walk_right_center": [Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0), Vector2(101.0, 66.0)],
	"aim_walk_right_right": [Vector2(104.4, 86.5), Vector2(114.1, 81.9), Vector2(118.0, 80.0), Vector2(105.5, 82.1), Vector2(101.6, 83.9), Vector2(111.8, 81.2), Vector2(116.1, 79.6), Vector2(102.5, 82.7)],
}

# 무기 오버레이. draw_size / pivot / muzzle 은 셀(160) 단위. 텍스처는 위를 향한 무기 그림.
const WEAPON_OVERLAYS := {
	"pistol": {
		"texture_key": "commando_weapon_aim_dan_chongtong",
		"draw_size": Vector2(14.0, 34.0),
		"pivot": Vector2(7.0, 30.0),
		"muzzle": Vector2(7.0, 2.0),
	},
	"commando_pistol": {
		"texture_key": "commando_weapon_aim_saman_sokchong",
		"draw_size": Vector2(18.0, 32.0),
		"pivot": Vector2(9.0, 28.0),
		"muzzle": Vector2(9.0, 2.0),
	},
	"ak47": {
		"texture_key": "commando_weapon_aim_yeonju_chongtong",
		"draw_size": Vector2(20.0, 52.0),
		"pivot": Vector2(10.0, 45.0),
		"muzzle": Vector2(10.0, 2.0),
	},
	"net_gun": {
		"texture_key": "commando_weapon_aim_tumang_chongtong",
		"draw_size": Vector2(26.0, 40.0),
		"pivot": Vector2(13.0, 35.0),
		"muzzle": Vector2(13.0, 3.0),
	},
	"fire_support": {
		"texture_key": "commando_weapon_aim_singi_hwajeon",
		"draw_size": Vector2(30.0, 44.0),
		"pivot": Vector2(15.0, 39.0),
		"muzzle": Vector2(15.0, 3.0),
	},
	"bazooka": {
		"texture_key": "commando_weapon_b2v2_bazooka",
		"draw_size": Vector2(24.0, 84.0),
		"pivot": Vector2(12.0, 62.0),
		"muzzle": Vector2(12.0, 2.0),
	},
	"bowling_trap": {
		"texture_key": "commando_weapon_b2v2_bowling_trap",
		"draw_size": Vector2(24.0, 56.0),
		"pivot": Vector2(12.0, 44.0),
		"muzzle": Vector2(12.0, 2.0),
	},
	"suicide_drone": {
		"texture_key": "commando_weapon_b2v2_suicide_drone",
		"draw_size": Vector2(48.0, 48.0),
		"pivot": Vector2(24.0, 44.0),
		"muzzle": Vector2(24.0, 2.0),
	},
}


static func resolve_animation(moving: bool, walk_direction: int, band: String) -> String:
	var safe_band: String = band if ANIM_AIM_IDLE.has(band) else BAND_CENTER
	if not moving:
		return ANIM_AIM_IDLE[safe_band]
	var direction_key: String = "left" if walk_direction < 0 else "right"
	return ANIM_AIM_WALK[direction_key][safe_band]


static func has_overlay(animation_id: String) -> bool:
	return bool(OVERLAY_ANIMATIONS.get(animation_id, false))


static func is_overlay_behind_body(band: String) -> bool:
	return bool(OVERLAY_BEHIND_BODY_BANDS.get(band, false))


static func get_frame_anchor(animation_id: String, frame_index: int) -> Vector2:
	var frames: Variant = FRAME_ANCHORS.get(animation_id, null)
	if not (frames is Array) or (frames as Array).is_empty():
		return Vector2.ZERO
	var list: Array = frames
	return list[clampi(frame_index, 0, list.size() - 1)]


static func get_band_axis_scale(band: String) -> float:
	return float(BAND_AXIS_SCALE.get(band, 1.0))


# 띠를 주면 축 단축을 반영한 치수를 돌려준다(그리기·발사 기하 공통 진입점).
static func get_weapon_overlay(weapon_id: String, band: String = "") -> Dictionary:
	var entry: Variant = WEAPON_OVERLAYS.get(weapon_id, null)
	var overlay: Dictionary = entry if entry is Dictionary else WEAPON_OVERLAYS["pistol"]
	var axis_scale: float = get_band_axis_scale(band) if band != "" else 1.0
	if is_equal_approx(axis_scale, 1.0):
		return overlay
	var draw_size: Vector2 = overlay.get("draw_size", Vector2.ZERO)
	var pivot: Vector2 = overlay.get("pivot", Vector2.ZERO)
	var muzzle: Vector2 = overlay.get("muzzle", Vector2.ZERO)
	return {
		"texture_key": overlay.get("texture_key", ""),
		"draw_size": Vector2(draw_size.x, draw_size.y * axis_scale),
		"pivot": Vector2(pivot.x, pivot.y * axis_scale),
		"muzzle": Vector2(muzzle.x, muzzle.y * axis_scale),
	}


# 발사 기하용 총구 셀 좌표: 띠의 대기 시트 프레임 0 앵커 기준(걷기 프레임과 몇 px 차는 허용).
static func resolve_muzzle_source(band: String, weapon_id: String, aim_angle_degrees: float) -> Vector2:
	var anchor: Vector2 = get_frame_anchor(resolve_animation(false, 1, band), 0)
	if anchor == Vector2.ZERO:
		return Vector2.ZERO
	var overlay: Dictionary = get_weapon_overlay(weapon_id, band)
	var muzzle_offset: Vector2 = (overlay.get("muzzle", Vector2.ZERO) as Vector2) - (overlay.get("pivot", Vector2.ZERO) as Vector2)
	return anchor + muzzle_offset.rotated(deg_to_rad(aim_angle_degrees))
