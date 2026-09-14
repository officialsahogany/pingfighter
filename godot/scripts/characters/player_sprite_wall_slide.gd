extends RefCounted

# 벽 끝 여백 상쇄 (player sprite wall slide)
#
# 플레이어 스프라이트는 160x160 셀을 물리 패들 rect 중앙에 정렬해 그리고, 셀 안의
# 몸통은 좌우 투명 여백을 끼고 있다. 셀과 패들이 둘 다 `player_paddle_scale`
# (= paddle_width / 155) 로 커지므로 그 여백도 배율만큼 같이 커진다. 결과적으로
# 패들이 벽에 완전히 붙어도 캐릭터 그림은 벽에서 `(셀 여백 - 2.5) x 배율` 만큼
# 떨어진 채 멈추고, 패들이 커질수록 그 틈이 선형으로 벌어진다.
#   기본 패들(155) 코만도 유휴 = 49.5px / 2배 패들 = 99px
#
# 여기서는 벽 근처에서 스프라이트 draw rect만 벽쪽으로 민다.
# **물리 패들 rect와 공 판정은 건드리지 않는다** — 시각 전용 보정이다.
#
# ── 앵커 정의와 그 두 제약 ────────────────────────────────────────────────
# 여백 값은 `player_sprite_body_insets.gd` 생성 표에서 읽는다. 기본값은 그 시트 전
# 프레임의 raw bbox 최소 여백이고, 이동량 예산을 만족하는 시트는 프레임별 여백을
# 추가로 싣는다. **더 느슨할 수는 없다.**
#
# (1) 더 느슨하면 필러를 덮어쓴다. 전투 드로우 순서는
#     `_draw_pillar_scene -> _draw_transformed_playfield_scene -> post-playfield
#     pillar HUD`(battle_scene_drawer.draw)이고 `draw_set_transform` 은 **클립이
#     아니다** → 벽 밖으로 밀린 픽셀은 필러 배경 **위에** 그려져 그대로 보인다.
#     ⭐"필러 크롬이 나중에 덮는다"는 거짓 — 배경을 다시 그리는 draw_pillar_overlay
#     경로는 공 스폰 오버레이 split-pass 전용이다. 그래서 측정 기준도 가시성
#     임계값이 아니라 **alpha>0**(0이 아닌 모든 알파)이다.
# (2) **프레임별로는 더 좁아도 된다** — 그게 모든 프레임을 벽에 닿게 하는 유일한
#     방법이고, 각 프레임 자기 bbox 를 쓰므로 누출은 구조적으로 0이다. 비용은
#     그려진 가장자리가 고정되는 대신 **몸이 움직이는 것**이고, 그 크기는 프레임간
#     인셋 차이와 같다. 작으면 안 보이고 커지면 지터로 읽히므로, 생성기가 인접
#     프레임(루프 포함) 최대 이동량이 `MAX_PER_FRAME_MOTION_PX` 이내인 시트에만
#     프레임별 앵커를 싣는다. 초과 시트는 시트 앵커를 쓰고 잔여를 받아들인다.
#
# ⚠️**플레이필드 클립은 이 잔여를 못 줄인다.** 클립은 앵커가 raw bbox 보다 느슨해도
# 안 새게 해줄 뿐이고, 잔여는 프레임별 편차라 클립과 무관하다. 발/몸통 밴드 앵커도
# 실측했는데 유휴는 좋아지지만(바이퍼 유휴 12→1px) 이동·질주는 다리가 흔들려 오히려
# 악화된다(5→27px, 23→60px). 진단값은 생성 표의 `SHEET_RESIDUAL_PX` /
# `SHEET_MOTION_PX` 에 있다.
#
# 램프: 벽까지 남은 거리 d 에 대해 offset = gap * (1 - d/span)^2 (span 안에서만).
# 2제곱이라 진입 시점의 속도 변화가 0이고, 보정이 벽 직전에 몰려 "벽을 짚는"
# 것처럼 읽힌다. 중앙부에서는 정확히 0이라 패들 중앙 대비 어긋남이 없다.

const PlayerSpriteBodyInsets := preload("res://scripts/resources/player_sprite_body_insets.gd")

## 표에 없는 시트. **유효한 0 인셋과 반드시 구분해야 한다** — 셀(160)이 패들(155)
## 보다 넓어 그림 rect 는 항상 벽 밖으로 2.5px x 배율 나가므로, 여백이 0인 시트
## (셀 가장자리까지 그림이 찬 바이퍼 플라잉킥 등)도 클램프 대상이다. 둘을
## Vector2.ZERO 하나로 합치면 정확히 그 시트가 무방비로 필러를 침범한다.
const UNKNOWN_INSET := Vector2(-1.0, -1.0)

# 램프 폭 = gap 의 몇 배까지 벌릴지. 크게 잡을수록 보정이 완만해지지만 캐릭터가
# 패들 중앙에서 벗어난 채 움직이는 구간이 넓어진다.
const RAMP_SPAN_GAP_RATIO := 5.0
# 작은 gap 에서도 램프가 너무 급해지지 않도록 하는 최소 폭.
const RAMP_SPAN_MIN_PX := 150.0


## 표에 등재된 시트인가(유효한 0 인셋 포함).
static func has_known_inset(inset_ratios: Vector2) -> bool:
	return inset_ratios.x >= 0.0 and inset_ratios.y >= 0.0


## 현재 그려질 시트의 좌/우 벽 앵커 여백 비율(셀 폭 대비)을 돌려준다.
## 표에 없는 텍스처(옵티머스 플레이스홀더, 무기 프롭 등)는 UNKNOWN_INSET 이며
## 슬라이드도 클램프도 걸지 않는다 — 여백을 모르므로 판정 자체가 불가능하다.
## `region` 을 주면 그 프레임의 앵커를 쓴다(등재된 시트에 한해). 안 주거나 프레임별
## 앵커가 없는 시트는 시트 앵커로 떨어진다.
static func get_sheet_inset_ratios(
	texture: Object,
	flip_h: bool = false,
	region: Variant = null
) -> Vector2:
	if not (texture is Texture2D):
		return UNKNOWN_INSET
	var source: Texture2D = texture.diffuse_texture if texture is CanvasTexture else texture
	var resource_path: String = source.resource_path if source != null else ""
	if resource_path.is_empty():
		return UNKNOWN_INSET
	var ratios: Variant = PlayerSpriteBodyInsets.SHEET_BODY_INSET_RATIOS.get(resource_path, null)
	if not (ratios is Vector2):
		return UNKNOWN_INSET
	var typed_ratios: Vector2 = ratios
	if region is Rect2:
		var per_frame: Vector2 = _resolve_cell_inset(resource_path, region)
		if has_known_inset(per_frame):
			typed_ratios = per_frame
	# 좌우 반전 렌더(`_draw_flipped_texture_region`)에서는 여백도 뒤집힌다.
	if flip_h:
		return Vector2(typed_ratios.y, typed_ratios.x)
	return typed_ratios


## 스프라이트 draw rect에 더할 x 오프셋. 왼쪽 벽 근처면 음수, 오른쪽이면 양수.
static func resolve_offset_x(
	player_pos_x: float,
	paddle_width: float,
	draw_width: float,
	play_left: float,
	play_right: float,
	inset_ratios: Vector2
) -> float:
	if draw_width <= 0.0 or paddle_width <= 0.0 or not has_known_inset(inset_ratios):
		return 0.0
	var travel: float = (play_right - play_left) - paddle_width
	if travel <= 1.0:
		return 0.0
	var half_travel: float = travel * 0.5
	# 셀이 패들보다 넓으면 음수 = 스프라이트가 이미 패들 밖으로 나가 있다.
	var centered_margin: float = (paddle_width - draw_width) * 0.5
	var distance_to_left: float = maxf(0.0, player_pos_x - play_left)
	var distance_to_right: float = maxf(0.0, (play_right - paddle_width) - player_pos_x)
	# 두 램프는 각각 half_travel 안에서만 살아 있으므로 절대 동시에 켜지지 않는다.
	if distance_to_left <= distance_to_right:
		return -_ramp(centered_margin + inset_ratios.x * draw_width, distance_to_left, half_travel)
	return _ramp(centered_margin + inset_ratios.y * draw_width, distance_to_right, half_travel)


## 시트의 세로 여백(top, bottom 비율). 회전 클램프 전용.
static func get_sheet_vertical_inset_ratios(texture: Object) -> Vector2:
	if not (texture is Texture2D):
		return UNKNOWN_INSET
	var source: Texture2D = texture.diffuse_texture if texture is CanvasTexture else texture
	var resource_path: String = source.resource_path if source != null else ""
	if resource_path.is_empty():
		return UNKNOWN_INSET
	var ratios: Variant = PlayerSpriteBodyInsets.SHEET_VERTICAL_INSET_RATIOS.get(resource_path, null)
	if not (ratios is Vector2):
		return UNKNOWN_INSET
	return ratios


## 최종 합성 rect(타격 런지 / 듀얼 글리치 흔들림 / **회전**까지 얹힌 상태)에서
## 그려진 내용이 벽선을 넘지 않도록 되민다. 벽 슬라이드는 draw size 확정 시점에
## 계산되므로 그 뒤에 붙는 변형들을 알 수 없다 — 바깥쪽 타격(±14px), 글리치
## 흔들림(±3px), 그리고 **투척 포즈 / 코어 플립 회전**(±30°)을 여기서 막는다.
##
## ⚠️회전은 `_draw_rotated_texture_region` 이 **rect 중심 기준**으로 돌리므로,
## 축정렬 인셋만 보면 회전 후 실제 opaque 픽셀이 그만큼 삐져나간다(바이퍼 투척
## 시트 30°에서 1배 25.8px / 2배 51.6px). 내용 박스를 중심 기준으로 회전시킨
## AABB 로 판정해야 한다 — 그래서 세로 여백이 필요하다.
## `shake_offset_x` 는 화면 전체가 같이 흔들리는 값이라 판정에서 제외한다.
static func clamp_body_inside_walls(
	rect: Rect2,
	inset_ratios: Vector2,
	play_left: float,
	play_right: float,
	shake_offset_x: float = 0.0,
	rotation_degrees: float = 0.0,
	vertical_inset_ratios: Vector2 = UNKNOWN_INSET
) -> Rect2:
	# 유효한 0 인셋은 클램프해야 한다(셀 오버행). 미등재만 건너뛴다.
	if rect.size.x <= 0.0 or not has_known_inset(inset_ratios):
		return rect
	var unshaken_x: float = rect.position.x - shake_offset_x
	var body_left: float = unshaken_x + inset_ratios.x * rect.size.x
	var body_right: float = unshaken_x + rect.size.x - inset_ratios.y * rect.size.x
	if absf(rotation_degrees) > 0.01:
		var span: Vector2 = _rotated_content_span_x(
			rect, inset_ratios, vertical_inset_ratios, rotation_degrees
		)
		body_left = unshaken_x + span.x
		body_right = unshaken_x + span.y
	if body_left < play_left:
		rect.position.x += play_left - body_left
	elif body_right > play_right:
		rect.position.x -= body_right - play_right
	return rect


## 회전 후 그려진 내용의 x 범위(rect 원점 기준 [min, max]).
## 내용 박스를 rect 중심 기준으로 회전시킨 AABB 다.
static func _rotated_content_span_x(
	rect: Rect2,
	inset_ratios: Vector2,
	vertical_inset_ratios: Vector2,
	rotation_degrees: float
) -> Vector2:
	var left: float = inset_ratios.x * rect.size.x
	var right: float = rect.size.x - inset_ratios.y * rect.size.x
	# 세로 여백을 모르면 셀 전체 높이로 본다 — 보수적이라 절대 덜 막지 않는다.
	var top := 0.0
	var bottom: float = rect.size.y
	if has_known_inset(vertical_inset_ratios):
		top = vertical_inset_ratios.x * rect.size.y
		bottom = rect.size.y - vertical_inset_ratios.y * rect.size.y
	var half_width: float = (right - left) * 0.5
	var half_height: float = (bottom - top) * 0.5
	if half_width <= 0.0 or half_height <= 0.0:
		return Vector2(left, right)
	var radians: float = deg_to_rad(rotation_degrees)
	var cos_a: float = absf(cos(radians))
	var sin_a: float = absf(sin(radians))
	# 내용 중심은 rect 중심과 어긋날 수 있고, 그 오프셋도 같이 회전한다.
	var offset := Vector2((left + right) * 0.5 - rect.size.x * 0.5, (top + bottom) * 0.5 - rect.size.y * 0.5)
	var rotated_center_x: float = rect.size.x * 0.5 + offset.rotated(radians).x
	var aabb_half_width: float = half_width * cos_a + half_height * sin_a
	return Vector2(rotated_center_x - aabb_half_width, rotated_center_x + aabb_half_width)


## 프레임별 앵커 조회. region 은 소스 시트 픽셀 좌표계의 셀 rect 다.
static func _resolve_cell_inset(resource_path: String, region: Rect2) -> Vector2:
	var entry: Variant = PlayerSpriteBodyInsets.SHEET_CELL_INSETS.get(resource_path, null)
	if not (entry is Dictionary):
		return UNKNOWN_INSET
	var table: Dictionary = entry
	var cell: Vector2 = table.get("cell", Vector2.ZERO)
	var cols: int = int(table.get("cols", 0))
	if cell.x <= 0.0 or cell.y <= 0.0 or cols <= 0:
		return UNKNOWN_INSET
	# region 이 이 시트의 격자와 맞지 않으면(다른 셀 크기로 그리는 호출) 포기한다.
	if not is_equal_approx(region.size.x, cell.x) or not is_equal_approx(region.size.y, cell.y):
		return UNKNOWN_INSET
	var col: int = int(round(region.position.x / cell.x))
	var row: int = int(round(region.position.y / cell.y))
	if col < 0 or col >= cols or row < 0:
		return UNKNOWN_INSET
	var insets: Array = table.get("insets", [])
	var index: int = (row * cols + col) * 2
	if index < 0 or index + 1 >= insets.size():
		return UNKNOWN_INSET
	return Vector2(float(insets[index]), float(insets[index + 1]))


static func _ramp(gap: float, distance_to_wall: float, half_travel: float) -> float:
	if gap <= 0.0 or half_travel <= 0.0:
		return 0.0
	var span: float = minf(maxf(gap * RAMP_SPAN_GAP_RATIO, RAMP_SPAN_MIN_PX), half_travel)
	if span <= 0.0 or distance_to_wall >= span:
		return 0.0
	var approach: float = 1.0 - distance_to_wall / span
	return gap * approach * approach
