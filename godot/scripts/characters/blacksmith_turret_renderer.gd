extends RefCounted

## 벼리 화차 그림. 2026-10-06 고려청자 리디자인(사용자 "화차를 고려청자 빛나는 고려청자 재료로 만든 화려한
## 화차스타일로 리디자인" → "화차스럽되 외관이 고려청자의 재질이나 재료를 갖다쓴 느낌" → "가 청자 총통 다발"):
## AutoSprite 정지 에셋(청자 수레·청자 총통 다발·청자 신기전 화살)을 3px = 1유닛(3840x2160 에서 1:1)으로 구운
## 텍스처를 사각 메시로 그린다(굽기 기록 docs/art_candidates/hwacha_celadon_20261006/README.md).
## - 총통 다발은 수레 뒤에서 피벗(화차 바닥 위 31)을 축으로 보스를 겨눈다(Godot 회전 = 조준각 + 90도). 원본 로봇
##   머리는 rotozoom(-각도 + 90) 로 포신 그림이 조준 반대쪽을 향했지만, 다발은 화살 끝이 보스를 향한다.
## - 빛: 옥빛 기운(부드러운 원판 두 겹), 유약 광택 띠(미리 구운 12칸)가 3초마다 수레 → 다발을 훑고, 반짝임 셋이
##   번갈아 켜진다. 발사 순간 통 입구에 불꽃, 날아가는 신기전 뒤에 불꼬리.
## - 건설은 벼리 앞 레이어에서 반투명 옥빛 형상이 아래부터 실제 그림으로 채워진다(벼리가 그 위에서 망치질한다).
## 판정 크기(화차 44x51, 청사진 46x26)는 원본 발토르 1레벨 포탑(pingfighter.py 58788-59515) 그대로다.
## 고정 사각 메시는 처음 한 번 굽고(GRT-066), 텍스처는 부트 예열에서 공용 로더로 읽는다(GRT-003).

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const DESIGN_SIZE := Vector2(37.0, 43.0)
const TURRET_SIZE := Vector2(44.0, 51.0)
const SX := TURRET_SIZE.x / DESIGN_SIZE.x
const SY := TURRET_SIZE.y / DESIGN_SIZE.y
const BLUEPRINT_SIZE := Vector2(46.0, 26.0)
const BUILD_ICON_SIZE := Vector2(42.0, 42.0)

const TEXTURE_DIR := "res://assets/sprites/characters/blacksmith/hwacha/"
const CART_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_cart_v1.png"
const LAUNCHER_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_launcher_v1.png"
const ARROW_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_arrow_v1.png"
const ASSEMBLED_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_assembled_v1.png"
const CART_SHEEN_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_cart_sheen_v1.png"
const LAUNCHER_SHEEN_TEXTURE_PATH := TEXTURE_DIR + "blacksmith_hwacha_launcher_sheen_v1.png"
const TEXTURE_PATHS := [
	CART_TEXTURE_PATH,
	LAUNCHER_TEXTURE_PATH,
	ARROW_TEXTURE_PATH,
	ASSEMBLED_TEXTURE_PATH,
	CART_SHEEN_TEXTURE_PATH,
	LAUNCHER_SHEEN_TEXTURE_PATH,
]

# 텍스처 3px = 1유닛. *_ORIGIN_PX 는 텍스처 안 기준점의 픽셀 자리(수레·조립 = 화차 아래 가운데, 다발 = 피벗,
# 화살 = 가운데). 값은 굽기 스크립트가 낸 layout.json 과 같다.
const PX_PER_UNIT := 3.0
const CART_TEXTURE_PX := Vector2(130.0, 113.0)
const CART_ORIGIN_PX := Vector2(65.0, 111.0)
const LAUNCHER_TEXTURE_PX := Vector2(47.0, 118.0)
const LAUNCHER_ORIGIN_PX := Vector2(23.5, 87.5)
const ARROW_TEXTURE_PX := Vector2(142.0, 47.0)
const ARROW_ORIGIN_PX := Vector2(71.0, 23.5)
const ASSEMBLED_TEXTURE_PX := Vector2(130.0, 183.0)
const ASSEMBLED_ORIGIN_PX := Vector2(65.0, 180.5)
const SHEEN_FRAMES := 12
# 피벗은 화차 바닥 위 31(수레 뒤판 윗변보다 6 아래라 다발 밑동이 뒤판에 가린다), 총구는 통 입구 바로 위.
const PIVOT_HEIGHT := 31.0
const MUZZLE_DISTANCE := 24.0
# 시계는 원본 60fps 프레임(화차 상태가 delta x 60 으로 돌린다). 광택은 180프레임(3초)마다 수레를 36프레임
# 동안 훑고 12프레임 뒤 다발을 훑는다.
const SHEEN_PERIOD_FRAMES := 180.0
const SHEEN_SWEEP_FRAMES := 36.0
const LAUNCHER_SHEEN_DELAY_FRAMES := 12.0
const AURA_PERIOD_FRAMES := 150.0
const GLINT_PERIOD_FRAMES := 96.0
const GLINT_WINDOW := 0.3
# 수레 뒤판 위 반짝임 자리(화차 아래 가운데 기준).
const GLINT_POINTS := [Vector2(-7.0, -31.0), Vector2(6.0, -19.0), Vector2(8.0, -33.0)]
const CELADON_GLOW := Color(0.62, 0.98, 0.84)
const HIT_FLASH_MODULATE := Color(2.6, 2.6, 2.4, 0.6)
# 건설 형상: 조립 그림을 밝게 올린 반투명 옥빛 + 아래부터 채워지는 실제 그림.
const GHOST_MODULATE := Color(1.45, 2.0, 1.85, 0.30)
const GHOST_PULSE_ALPHA := 0.06
const FILL_ALPHA := 0.82
const GAUGE_FILL := Color8(110, 214, 178)
const ICON_ART_HEIGHT := 40.0
# 초식 툴팁은 옛 청사진(46x26) 배율 0.9 로 부른다. 조립 그림(높이 61)을 화차 미리보기(0.52)와 같은 크기로 맞춘다.
const PREVIEW_BLUEPRINT_ART_SCALE := 0.58
# 툴팁 미리보기는 전투 시계가 없으므로 벽시계를 60fps 프레임으로 바꿔 쓴다.
const PREVIEW_FRAMES_PER_MSEC := 0.06

static var _cart_texture: Texture2D = null
static var _launcher_texture: Texture2D = null
static var _arrow_texture: Texture2D = null
static var _assembled_texture: Texture2D = null
static var _cart_sheen_texture: Texture2D = null
static var _launcher_sheen_texture: Texture2D = null
static var _cart_mesh: ArrayMesh = null
static var _launcher_mesh: ArrayMesh = null
static var _arrow_mesh: ArrayMesh = null
static var _assembled_mesh: ArrayMesh = null
static var _icon_mesh: ArrayMesh = null
static var _cart_sheen_meshes: Array[ArrayMesh] = []
static var _launcher_sheen_meshes: Array[ArrayMesh] = []
static var _soft_disc: Texture2D = null
static var _menu_panel_style: StyleBoxFlat = null
static var _menu_glow_style: StyleBoxFlat = null
static var _menu_border_style: StyleBoxFlat = null
static var _menu_border_hover_style: StyleBoxFlat = null
static var _menu_border_dim_style: StyleBoxFlat = null


static func prewarm() -> void:
	if _cart_texture == null:
		_cart_texture = ProjectResourceLoader.load_texture(CART_TEXTURE_PATH, "", "")
	if _launcher_texture == null:
		_launcher_texture = ProjectResourceLoader.load_texture(LAUNCHER_TEXTURE_PATH, "", "")
	if _arrow_texture == null:
		_arrow_texture = ProjectResourceLoader.load_texture(ARROW_TEXTURE_PATH, "", "")
	if _assembled_texture == null:
		_assembled_texture = ProjectResourceLoader.load_texture(ASSEMBLED_TEXTURE_PATH, "", "")
	if _cart_sheen_texture == null:
		_cart_sheen_texture = ProjectResourceLoader.load_texture(CART_SHEEN_TEXTURE_PATH, "", "")
	if _launcher_sheen_texture == null:
		_launcher_sheen_texture = ProjectResourceLoader.load_texture(LAUNCHER_SHEEN_TEXTURE_PATH, "", "")
	if _cart_mesh == null:
		_cart_mesh = _build_quad(get_cart_rect())
		_launcher_mesh = _build_quad(get_launcher_rect())
		_arrow_mesh = _build_quad(_texture_rect(ARROW_TEXTURE_PX, ARROW_ORIGIN_PX))
		_assembled_mesh = _build_quad(get_assembled_rect())
		_icon_mesh = _build_quad(_icon_rect())
	if _cart_sheen_meshes.is_empty():
		for frame in range(SHEEN_FRAMES):
			var uv := Rect2(float(frame) / float(SHEEN_FRAMES), 0.0, 1.0 / float(SHEEN_FRAMES), 1.0)
			_cart_sheen_meshes.append(_build_quad(get_cart_rect(), uv))
			_launcher_sheen_meshes.append(_build_quad(get_launcher_rect(), uv))
	if _soft_disc == null:
		_soft_disc = _build_soft_disc()
	if _menu_panel_style == null:
		_menu_panel_style = _make_style(Color8(15, 20, 30, 180), 12, 0, Color.TRANSPARENT)
		_menu_glow_style = _make_style(Color8(150, 240, 205, 60), 16, 0, Color.TRANSPARENT)
		_menu_border_style = _make_style(Color.TRANSPARENT, 14, 2, Color8(90, 190, 160, 220))
		_menu_border_hover_style = _make_style(Color.TRANSPARENT, 14, 4, Color8(255, 230, 120, 255))
		_menu_border_dim_style = _make_style(Color.TRANSPARENT, 14, 2, Color8(60, 70, 90, 160))


static func is_prewarmed() -> bool:
	return (
		_cart_texture != null
		and _launcher_texture != null
		and _arrow_texture != null
		and _assembled_texture != null
		and _cart_sheen_texture != null
		and _launcher_sheen_texture != null
		and _cart_mesh != null
		and not _cart_sheen_meshes.is_empty()
	)


# 화차 아래 가운데 기준 수레 사각형(유닛).
static func get_cart_rect() -> Rect2:
	return _texture_rect(CART_TEXTURE_PX, CART_ORIGIN_PX)


# 피벗 기준 총통 다발 사각형(화살 끝이 -y).
static func get_launcher_rect() -> Rect2:
	return _texture_rect(LAUNCHER_TEXTURE_PX, LAUNCHER_ORIGIN_PX)


# 화차 아래 가운데 기준 조립 그림(건설 형상·HUD 아이콘) 사각형.
static func get_assembled_rect() -> Rect2:
	return _texture_rect(ASSEMBLED_TEXTURE_PX, ASSEMBLED_ORIGIN_PX)


static func get_construction_height() -> float:
	return ASSEMBLED_ORIGIN_PX.y / PX_PER_UNIT


# 완성된 화차: 플레이어 스프라이트 바로 앞 슬롯(링펫 몸통 훅)에서 그려 벼리가 그 앞에 선다.
static func draw_ground(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null or not is_prewarmed():
		return
	if bool(view.get("turret_active", false)):
		_draw_turret(canvas, view, shake_offset)


static func _draw_turret(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	var rect: Rect2 = view.get("turret_rect", Rect2())
	var clock := float(view.get("glow_frames", 0.0))
	var midbottom := Vector2(rect.get_center().x, rect.end.y) + shake_offset
	var angle := float(view.get("display_angle", -PI * 0.5))
	var pivot := get_head_pivot(rect, angle, float(view.get("recoil_offset", 0.0))) + shake_offset
	var launcher_xform := Transform2D(angle + PI * 0.5, pivot)
	var cart_xform := Transform2D(0.0, midbottom)
	_draw_aura(canvas, midbottom, clock, 1.0)
	canvas.draw_mesh(_launcher_mesh, _launcher_texture, launcher_xform)
	var launcher_sheen := get_sheen_frame(clock - LAUNCHER_SHEEN_DELAY_FRAMES)
	if launcher_sheen >= 0:
		canvas.draw_mesh(_launcher_sheen_meshes[launcher_sheen], _launcher_sheen_texture, launcher_xform)
	canvas.draw_mesh(_cart_mesh, _cart_texture, cart_xform)
	var cart_sheen := get_sheen_frame(clock)
	if cart_sheen >= 0:
		canvas.draw_mesh(_cart_sheen_meshes[cart_sheen], _cart_sheen_texture, cart_xform)
	var flash := clampf(float(view.get("hit_flash", 0.0)), 0.0, 1.0)
	if flash > 0.0:
		var flash_color := HIT_FLASH_MODULATE
		flash_color.a *= flash
		canvas.draw_mesh(_launcher_mesh, _launcher_texture, launcher_xform, flash_color)
		canvas.draw_mesh(_cart_mesh, _cart_texture, cart_xform, flash_color)
	_draw_glints(canvas, midbottom, clock)
	var fire := clampf(float(view.get("recoil_ratio", 0.0)), 0.0, 1.0)
	if fire > 0.0:
		_draw_muzzle_flash(canvas, pivot + Vector2(cos(angle), sin(angle)) * MUZZLE_DISTANCE, fire, 1.0)


# 광택 띠 칸: 주기 앞 SHEEN_SWEEP_FRAMES 동안만 0..SHEEN_FRAMES-1, 그 밖은 -1(그리지 않음).
static func get_sheen_frame(clock_frames: float) -> int:
	var phase := fposmod(clock_frames, SHEEN_PERIOD_FRAMES)
	if phase >= SHEEN_SWEEP_FRAMES:
		return -1
	return clampi(int(phase / SHEEN_SWEEP_FRAMES * float(SHEEN_FRAMES)), 0, SHEEN_FRAMES - 1)


static func _draw_aura(canvas: Object, midbottom: Vector2, clock: float, scale: float) -> void:
	var pulse := 0.5 + 0.5 * sin(clock / AURA_PERIOD_FRAMES * TAU)
	var center := midbottom + Vector2(0.0, -26.0) * scale
	var outer := Vector2(44.0, 34.0) * scale
	canvas.draw_texture_rect(_soft_disc, Rect2(center - outer, outer * 2.0), false, Color(CELADON_GLOW, 0.26 + 0.12 * pulse))
	var inner := Vector2(24.0, 20.0) * scale
	var inner_center := center + Vector2(0.0, -6.0) * scale
	canvas.draw_texture_rect(_soft_disc, Rect2(inner_center - inner, inner * 2.0), false, Color(0.9, 1.0, 0.95, 0.20 + 0.12 * pulse))


static func _draw_glints(canvas: Object, midbottom: Vector2, clock: float) -> void:
	for index in range(GLINT_POINTS.size()):
		var phase := fposmod(clock + float(index) * GLINT_PERIOD_FRAMES / 3.0, GLINT_PERIOD_FRAMES) / GLINT_PERIOD_FRAMES
		if phase >= GLINT_WINDOW:
			continue
		var strength := sin(phase / GLINT_WINDOW * PI)
		var pos: Vector2 = midbottom + (GLINT_POINTS[index] as Vector2)
		_draw_disc(canvas, pos, 1.5 + 6.5 * strength, Color(CELADON_GLOW, 0.7 * strength))
		_draw_disc(canvas, pos, 0.6 + 2.6 * strength, Color(1.0, 1.0, 0.96, strength))


static func _draw_muzzle_flash(canvas: Object, pos: Vector2, fire: float, scale: float) -> void:
	_draw_disc(canvas, pos, (4.0 + 9.0 * fire) * scale, Color(1.0, 0.62, 0.25, 0.55 * fire))
	_draw_disc(canvas, pos, (3.0 + 5.0 * fire) * scale, Color(1.0, 0.88, 0.55, 0.75 * fire))
	_draw_disc(canvas, pos, (1.5 + 2.5 * fire) * scale, Color(1.0, 1.0, 0.95, 0.95 * fire))


static func _draw_disc(canvas: Object, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect(_soft_disc, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


static func get_head_pivot(turret_rect: Rect2, display_angle: float, recoil_offset: float) -> Vector2:
	var forward := Vector2(cos(display_angle), sin(display_angle))
	return Vector2(turret_rect.get_center().x, turret_rect.end.y - PIVOT_HEIGHT) - forward * recoil_offset


static func get_muzzle_point(turret_rect: Rect2, display_angle: float, recoil_offset: float) -> Vector2:
	var forward := Vector2(cos(display_angle), sin(display_angle))
	return get_head_pivot(turret_rect, display_angle, recoil_offset) + forward * MUZZLE_DISTANCE


# 초식 툴팁 미리보기: 같은 텍스처를 축소해 그린다(미리보기 창 좌표, scale = 축소 배율).
static func draw_preview_turret(canvas: Object, midbottom: Vector2, aim_angle: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	var clock := float(Time.get_ticks_msec()) * PREVIEW_FRAMES_PER_MSEC
	var pivot := Vector2(midbottom.x, midbottom.y - PIVOT_HEIGHT * scale)
	_draw_aura(canvas, midbottom, clock, scale)
	canvas.draw_mesh(_launcher_mesh, _launcher_texture, Transform2D(aim_angle + PI * 0.5, Vector2(scale, scale), 0.0, pivot))
	canvas.draw_mesh(_cart_mesh, _cart_texture, Transform2D(0.0, Vector2(scale, scale), 0.0, midbottom))


static func get_preview_muzzle(midbottom: Vector2, aim_angle: float, scale: float) -> Vector2:
	var pivot := Vector2(midbottom.x, midbottom.y - PIVOT_HEIGHT * scale)
	return pivot + Vector2(cos(aim_angle), sin(aim_angle)) * MUZZLE_DISTANCE * scale


static func draw_preview_blueprint(canvas: Object, midbottom: Vector2, ratio: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	var art_scale := scale * PREVIEW_BLUEPRINT_ART_SCALE
	var clock := float(Time.get_ticks_msec()) * PREVIEW_FRAMES_PER_MSEC
	_draw_construction_art(canvas, midbottom, ratio, clock, art_scale, int(Time.get_ticks_msec() / 160.0) % 2 == 0)
	_draw_construction_gauge(canvas, midbottom, ratio, art_scale, scale)


static func draw_preview_missile(canvas: Object, pos: Vector2, angle: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	_draw_arrow_trail(canvas, pos, Vector2(cos(angle), sin(angle)), 1.0, scale)
	canvas.draw_mesh(_arrow_mesh, _arrow_texture, Transform2D(angle, Vector2(scale, scale), 0.0, pos))


# 앞 레이어: 건설 형상·연기·신기전·건설 HUD. 건설 형상은 벼리 발밑에 놓이므로 벼리 앞에 반투명으로 그려야
# 망치질하는 동안 진행이 보인다(뒤에 두면 몸에 가려진다).
static func draw_overlay(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null or not is_prewarmed():
		return
	var clock := float(view.get("glow_frames", 0.0))
	if bool(view.get("blueprint_active", false)):
		_draw_construction(canvas, view, shake_offset, clock)
	var puffs: Array = view.get("smoke_puffs", [])
	for puff_value: Variant in puffs:
		var puff: Dictionary = puff_value
		var life := float(puff.get("life", 0.0))
		var max_life := maxf(0.001, float(puff.get("max_life", 1.0)))
		var fade := clampf(life / max_life, 0.0, 1.0)
		var size := float(puff.get("size", 10.0)) * (1.6 - 0.6 * fade)
		var tint: Color = puff.get("color", Color8(150, 145, 140))
		tint.a *= 0.75 * fade
		var pos: Vector2 = puff.get("pos", Vector2.ZERO)
		canvas.draw_texture_rect(_soft_disc, Rect2(pos + shake_offset - Vector2(size, size), Vector2(size, size) * 2.0), false, tint)
	var missiles: Array = view.get("missiles", [])
	for missile_value: Variant in missiles:
		var missile: Dictionary = missile_value
		var pos: Vector2 = (missile.get("pos", Vector2.ZERO) as Vector2) + shake_offset
		var vel: Vector2 = missile.get("vel", Vector2.RIGHT)
		var angle := vel.angle() if vel.length_squared() > 0.0001 else 0.0
		var flicker := 0.85 + 0.15 * sin(clock * 0.9 + pos.x * 0.05)
		_draw_arrow_trail(canvas, pos, Vector2(cos(angle), sin(angle)), flicker, 1.0)
		canvas.draw_mesh(_arrow_mesh, _arrow_texture, Transform2D(angle, pos))
	if bool(view.get("menu_open", false)):
		_draw_build_menu(canvas, view)


static func _draw_construction(canvas: Object, view: Dictionary, shake_offset: Vector2, clock: float) -> void:
	var rect: Rect2 = view.get("blueprint_rect", Rect2())
	var ratio := clampf(float(view.get("build_ratio", 0.0)), 0.0, 1.0)
	var midbottom := Vector2(rect.get_center().x, rect.end.y) + shake_offset
	_draw_construction_art(canvas, midbottom, ratio, clock, 1.0, bool(view.get("weld_spark_on", false)))
	_draw_construction_gauge(canvas, midbottom, ratio, 1.0, 1.0)


# 반투명 옥빛 형상 위에 실제 그림을 아래부터 ratio 만큼 채우고, 채움 가장자리에 불티를 튀긴다.
static func _draw_construction_art(canvas: Object, midbottom: Vector2, ratio: float, clock: float, scale: float, sparks: bool) -> void:
	var pulse := 0.5 + 0.5 * sin(clock / AURA_PERIOD_FRAMES * TAU)
	var ghost := GHOST_MODULATE
	ghost.a += GHOST_PULSE_ALPHA * pulse
	canvas.draw_mesh(_assembled_mesh, _assembled_texture, Transform2D(0.0, Vector2(scale, scale), 0.0, midbottom), ghost)
	if ratio <= 0.0:
		return
	var art_rect := get_assembled_rect()
	var fill_height := art_rect.size.y * ratio
	var dest := Rect2(
		midbottom + Vector2(art_rect.position.x, art_rect.end.y - fill_height) * scale,
		Vector2(art_rect.size.x, fill_height) * scale
	)
	var source := Rect2(0.0, ASSEMBLED_TEXTURE_PX.y * (1.0 - ratio), ASSEMBLED_TEXTURE_PX.x, ASSEMBLED_TEXTURE_PX.y * ratio)
	canvas.draw_texture_rect_region(_assembled_texture, dest, source, Color(1.0, 1.0, 1.0, FILL_ALPHA))
	if not sparks or ratio >= 1.0:
		return
	# 수레 위로 올라가면 좁은 다발 폭에 맞춰 불티를 모은다.
	var edge_height := (midbottom.y - dest.position.y) / maxf(0.001, scale)
	var spread := 4.0 if edge_height > CART_ORIGIN_PX.y / PX_PER_UNIT - 2.0 else 9.0
	for dx: float in [-spread, 0.0, spread]:
		var spark := Vector2(midbottom.x + dx * scale, dest.position.y)
		_draw_disc(canvas, spark, 6.0 * scale, Color(CELADON_GLOW, 0.4))
		_draw_disc(canvas, spark, 2.6 * scale, Color(1.0, 0.92, 0.66, 0.9))


# 진행 게이지(원본 6px 막대): 형상 꼭대기 위 10.
static func _draw_construction_gauge(canvas: Object, midbottom: Vector2, ratio: float, art_scale: float, gauge_scale: float) -> void:
	var top := midbottom.y - get_construction_height() * art_scale
	var gauge := Rect2(
		Vector2(midbottom.x - BLUEPRINT_SIZE.x * 0.5 * gauge_scale, top - 10.0 * gauge_scale),
		Vector2(BLUEPRINT_SIZE.x, 6.0) * gauge_scale
	)
	canvas.draw_rect(gauge.grow(2.0 * gauge_scale), Color8(40, 50, 70))
	if ratio > 0.0:
		canvas.draw_rect(Rect2(gauge.position, Vector2(floorf(gauge.size.x * clampf(ratio, 0.0, 1.0)), gauge.size.y)), GAUGE_FILL)
	canvas.draw_rect(gauge, Color8(110, 120, 140), false, 1.0)


# 신기전 불꼬리: 꼬리 끝 뒤로 옅어지는 옥빛 연기 세 겹, 그 위에 불꽃 두 겹.
static func _draw_arrow_trail(canvas: Object, pos: Vector2, forward: Vector2, flicker: float, scale: float) -> void:
	var tail := pos - forward * (ARROW_ORIGIN_PX.x / PX_PER_UNIT) * scale
	for index in range(3):
		var back := 12.0 + 10.0 * float(index)
		_draw_disc(canvas, tail - forward * back * scale, (7.0 + 2.5 * float(index)) * scale, Color(0.70, 0.88, 0.80, 0.30 - 0.08 * float(index)))
	_draw_disc(canvas, tail - forward * 5.0 * scale, 8.0 * flicker * scale, Color(1.0, 0.6, 0.22, 0.75))
	_draw_disc(canvas, tail - forward * 2.0 * scale, 4.5 * flicker * scale, Color(1.0, 0.92, 0.6, 0.95))


static func get_menu_icon_rect(player_center_x: float, player_top: float) -> Rect2:
	var center := Vector2(player_center_x, maxf(60.0, player_top - 60.0))
	return Rect2(center - BUILD_ICON_SIZE * 0.5, BUILD_ICON_SIZE)


static func _draw_build_menu(canvas: Object, view: Dictionary) -> void:
	var icon_rect: Rect2 = view.get("menu_icon_rect", Rect2())
	if not icon_rect.has_area():
		return
	var available := bool(view.get("menu_turret_available", true))
	var hovered := available and bool(view.get("menu_hovered", false))
	canvas.draw_style_box(_menu_panel_style, icon_rect.grow(9.0))
	if hovered:
		canvas.draw_style_box(_menu_glow_style, icon_rect.grow(14.0))
		canvas.draw_style_box(_menu_border_hover_style, icon_rect.grow(11.0))
	else:
		var border := _menu_border_style if available else _menu_border_dim_style
		canvas.draw_style_box(border, icon_rect.grow(11.0))
	var icon_center := icon_rect.get_center()
	canvas.draw_mesh(_icon_mesh, _assembled_texture, Transform2D(0.0, icon_center), Color(1.0, 1.0, 1.0, 1.0) if available else Color(0.42, 0.42, 0.42, 1.0))
	var font: Font = ThemeDB.fallback_font
	if font != null:
		# 좌상단 숫자 배지: 흰 원 + 검은 테 + 검은 숫자.
		var badge := icon_rect.position + Vector2(6.0, 6.0)
		canvas.draw_circle(badge, 8.0, Color.WHITE)
		canvas.draw_arc(badge, 7.0, 0.0, TAU, 20, Color.BLACK, 2.0)
		_draw_centered_text(canvas, font, "1", badge, 11, Color.BLACK)
		# 이름표: 원본은 마지막 옵션 이름만 그리는 버그가 있었다. 화차 하나를 아이콘 위 12px 에 그린다.
		var label := str(view.get("menu_label", "화차"))
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14)
		var label_pos := Vector2(icon_center.x - label_size.x * 0.5, icon_rect.position.y - 12.0 - 2.0)
		canvas.draw_string_outline(font, label_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 4, Color(0.0, 0.0, 0.0, 0.75))
		canvas.draw_string(font, label_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color.WHITE if available else Color8(150, 150, 150))


static func _draw_centered_text(canvas: Object, font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var baseline := center.y + (ascent - descent) * 0.5
	canvas.draw_string(font, Vector2(center.x - text_size.x * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


static func _make_style(fill: Color, radius: int, border: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.draw_center = fill.a > 0.0
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = border_color
	style.anti_aliasing = true
	return style


static func _build_soft_disc() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.55, Color(1.0, 1.0, 1.0, 0.55))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func _texture_rect(texture_px: Vector2, origin_px: Vector2) -> Rect2:
	return Rect2(-origin_px / PX_PER_UNIT, texture_px / PX_PER_UNIT)


# 건설 HUD 아이콘: 조립 그림을 높이 ICON_ART_HEIGHT 로 줄여 아이콘 가운데에 둔다.
static func _icon_rect() -> Rect2:
	var art_size := ASSEMBLED_TEXTURE_PX / PX_PER_UNIT
	var size := art_size * (ICON_ART_HEIGHT / art_size.y)
	return Rect2(-size * 0.5, size)


# 텍스처 사각 메시(정점 4, 삼각형 2). uv 는 0..1 정규화(GRT-033).
static func _build_quad(rect: Rect2, uv: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		uv.position,
		Vector2(uv.end.x, uv.position.y),
		uv.end,
		Vector2(uv.position.x, uv.end.y),
	])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
