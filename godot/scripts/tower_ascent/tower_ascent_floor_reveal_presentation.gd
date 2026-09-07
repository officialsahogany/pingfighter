extends RefCounted

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

# 층 제목 등장 / 소멸 모션 계층 (피드백23-E2, 배치 D 착지 위 재구성).
#
# 역할 분담
#   배치 D (`tower_floor_title_chrome_drawer`) 가 흑단 명판 / 인장 / 구름 비트맵과
#   글자를 소유한다. 이 계층은 그 앞뒤에 붙는 **모션**만 소유한다.
#     backdrop (명판 뒤) : 먹 번짐 · 금박 동심 원호 2 · 십자 광선 4
#     -> _floor_title_chrome.draw(...)  (배치 D)
#     overlay  (명판 앞) : 구름 드리프트 · 금박 하이라이트 스윕
#
# 앵커는 발명하지 않는다. D 의 `build_layout(...)["batch_e_anchors"]` 가 주는
# `center` / `seal_center` / `plate_rect` 를 그대로 쓴다. 명판 폭은 로케일별 최장
# 제목에서 나오므로 여기서 따로 계산하면 7개 로케일에서 갈라진다.
#
# 구름도 발명하지 않는다. D 가 승인한 `d3_cloud_*` 를 그대로 받아 드리프트만
# 입힌다. D 는 같은 비트맵을 명판 뒤 고정 위치에 깔고, 여기서는 그 앞으로
# 좌우에서 흘러드는 몇 조각을 더한다 (절차 구름 대역은 폐기 — 실캡처에서 같은
# 덩어리 반복 얼룩으로 읽혔고 애초에 D 소유 자산이다).
#
# 계약 (FB2-9, 그대로)
#   총 2.0초 · 1회 표시 · 클릭 스킵 · 검은 막 아래 소모 금지 · RNG 불변.
#   모든 요소가 걷힘의 단일 `progress` 에서만 파생되므로, 스킵이 progress 를
#   1.0 으로 올리면 같은 프레임에 전부 알파 0 이 된다 (0.15초 조건 충족).
#   시간축 경계는 카탈로그 상수를 참조한다 — 복제하면 글자 알파와 갈라진다.
#
# 성능
#   조각(원호 / 광선 / 먹 / 스윕)은 부트 프리웜에서 한 번만 굽고 draw 는 할당하지
#   않는다 (GRT-063: 프리웜 소유자 등록 필수). 회전 조각은 `draw_set_transform`
#   + 텍스처 쿼드로 내고 `draw_colored_polygon` 은 쓰지 않는다 (GRT-066).

const TowerAscentFloorTitleCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

# 배치 D 의 승인 구름 자산. 로더가 경로로 캐시하므로 D 와 같은 Texture2D 를
# 돌려받는다 (중복 로드 없음, D 파일 무접촉).
const CLOUD_ASSET_ROOT := "res://assets/ui/feedback23_d/"
const CLOUD_ASSET_KEYS: Array[String] = ["d3_cloud_1", "d3_cloud_2", "d3_cloud_3"]

# 타임라인 (progress 0..1 == 0..2.0초).
const INTRO_END := TowerAscentFloorTitleCatalog.TITLE_FADE_IN_END
const HOLD_END := TowerAscentFloorTitleCatalog.TITLE_HOLD_END
# 스윕은 유지 구간 안에서 한 번만 지나간다.
const SWEEP_START := 0.30
const SWEEP_END := 0.56

const ARC_TEXTURE_SIZE := 192
const RAY_TEXTURE_SIZE := Vector2i(20, 144)
const INK_TEXTURE_SIZE := Vector2i(256, 96)
const SWEEP_TEXTURE_SIZE := Vector2i(96, 112)

const ARC_COUNT := 2
const RAY_COUNT := 4
const DRIFT_CLOUD_COUNT := 4

# 먹 번짐은 명판을 대신하지 않는다 (명판은 D 소유). 명판 뒤에 깔리는 가독용
# 번짐이라 넓고 옅다.
const INK_SCALE := 1.45
const INK_ALPHA := 0.22
const INK_BLEED_ALPHA := 0.18

const GOLD := Color(0.86, 0.72, 0.40)
const GOLD_BRIGHT := Color(1.0, 0.93, 0.70)
const INK := Color(0.09, 0.07, 0.055)

# 드리프트 구름 고정 배치. 난수를 쓰지 않는다 (FB2-9 의 RNG 불변 계약).
# x/y 는 plate_rect 크기 대비 비율.
const DRIFT_X_RATIOS: Array[float] = [-0.92, -0.58, 0.58, 0.92]
const DRIFT_Y_RATIOS: Array[float] = [0.22, -0.30, -0.24, 0.28]
const DRIFT_SCALES: Array[float] = [1.00, 0.72, 0.78, 0.92]
const DRIFT_SIGN: Array[float] = [-1.0, -1.0, 1.0, 1.0]
const DRIFT_TEXTURE_INDEX: Array[int] = [0, 1, 2, 1]
const DRIFT_CLOUD_ALPHA := 0.42

static var _ink_texture: Texture2D = null
static var _arc_textures: Array[Texture2D] = []
static var _ray_texture: Texture2D = null
static var _sweep_texture: Texture2D = null
static var _cloud_textures: Array[Texture2D] = []
static var _prewarmed := false
static var _bake_usec := 0

var _last_backdrop_draw_calls := 0
var _last_overlay_draw_calls := 0


# ---- 프리웜 (부트 소유자가 호출) --------------------------------------------
static func prewarm_assets() -> Dictionary:
	if _prewarmed:
		return build_prewarm_snapshot()
	var bake_start := Time.get_ticks_usec()
	_ink_texture = _bake_ink_wash()
	# GRT-051: 타입 배열에 무타입 리터럴을 대입하지 않는다.
	var baked_arcs: Array[Texture2D] = []
	baked_arcs.append(_bake_arc_ring(0.94, 3.0, 24))
	baked_arcs.append(_bake_arc_ring(0.74, 2.0, 12))
	_arc_textures = baked_arcs
	_ray_texture = _bake_ray()
	_sweep_texture = _bake_sweep()
	_bake_usec = Time.get_ticks_usec() - bake_start
	_load_cloud_textures()
	_prewarmed = true
	return build_prewarm_snapshot()


# 배치 D 의 구름 비트맵 연결 훅. 기본 경로는 프리웜이 자동으로 잡지만, 다른
# 승인 자산으로 갈아끼울 때 이 훅으로 넣는다.
static func set_cloud_texture(index: int, texture: Texture2D) -> void:
	if texture == null or index < 0 or index >= CLOUD_ASSET_KEYS.size():
		return
	while _cloud_textures.size() <= index:
		_cloud_textures.append(null)
	_cloud_textures[index] = texture


static func _load_cloud_textures() -> void:
	var loaded: Array[Texture2D] = []
	for key in CLOUD_ASSET_KEYS:
		var texture: Texture2D = ProjectResourceLoader.load_texture(
			"%s%s_imagegen_c01.png" % [CLOUD_ASSET_ROOT, key]
		)
		loaded.append(texture)
	_cloud_textures = loaded


static func build_prewarm_snapshot() -> Dictionary:
	return {
		"prewarmed": _prewarmed,
		"ink_ready": _ink_texture != null,
		"arc_ready": _arc_textures.size() == ARC_COUNT and not _arc_textures.has(null),
		"ray_ready": _ray_texture != null,
		"sweep_ready": _sweep_texture != null,
		"cloud_ready": cloud_art_ready(),
		"cloud_count": _cloud_textures.size(),
		# 부트 베이크 실측. 조각 크기를 올리면 여기가 먼저 커지고 씰이 잡는다
		# (GRT-042).
		"bake_usec": _bake_usec,
		"bake_pixels": (
			INK_TEXTURE_SIZE.x * INK_TEXTURE_SIZE.y
			+ ARC_TEXTURE_SIZE * ARC_TEXTURE_SIZE * ARC_COUNT
			+ RAY_TEXTURE_SIZE.x * RAY_TEXTURE_SIZE.y
			+ SWEEP_TEXTURE_SIZE.x * SWEEP_TEXTURE_SIZE.y
		),
	}


static func cloud_art_ready() -> bool:
	if _cloud_textures.size() < CLOUD_ASSET_KEYS.size():
		return false
	for texture in _cloud_textures:
		if texture == null:
			return false
	return true


static func is_prewarmed() -> bool:
	return _prewarmed


# 역방향 씰 전용: 프리웜 소유자를 부트 플랜에서 뺐을 때를 재현한다.
static func reset_prewarm_for_test() -> void:
	_ink_texture = null
	_arc_textures.clear()
	_ray_texture = null
	_sweep_texture = null
	_cloud_textures.clear()
	_prewarmed = false
	_bake_usec = 0


# ---- 앵커 (배치 D 가 소유, 여기서는 읽기만) ---------------------------------
# D 의 `build_layout(view, floor)["batch_e_anchors"]` 를 그대로 받는다.
static func anchors_from_chrome_layout(layout: Dictionary) -> Dictionary:
	var anchors_value: Variant = layout.get("batch_e_anchors", null)
	if not (anchors_value is Dictionary):
		return {}
	var anchors: Dictionary = anchors_value
	if not (anchors.get("plate_rect", null) is Rect2):
		return {}
	return anchors


# ---- 타임라인 (순수 함수, 씰이 직접 읽는다) --------------------------------
static func build_timeline_model(progress: float, reduced_lod: bool = false) -> Dictionary:
	var t := clampf(progress, 0.0, 1.0)
	var intro := clampf(t / maxf(0.0001, INTRO_END), 0.0, 1.0)
	var outro := clampf((t - HOLD_END) / maxf(0.0001, 1.0 - HOLD_END), 0.0, 1.0)
	var phase := "hold"
	if t < INTRO_END:
		phase = "intro"
	elif t > HOLD_END:
		phase = "outro"
	if t >= 1.0:
		phase = "done"
	var intro_ease := 1.0 - pow(1.0 - intro, 3.0)
	var outro_ease := outro * outro
	var visible := 1.0 - outro_ease

	var hold_t := clampf((t - INTRO_END) / maxf(0.0001, HOLD_END - INTRO_END), 0.0, 1.0)
	var sweep_t := clampf((t - SWEEP_START) / maxf(0.0001, SWEEP_END - SWEEP_START), 0.0, 1.0)
	var sweep_active := t > SWEEP_START and t < SWEEP_END

	# 먹 번짐: 안쪽에서 바깥으로 퍼졌다가, 소멸에는 되레 번지며 알파가 빠진다.
	var ink_alpha := intro_ease * visible
	var ink_scale := lerpf(0.72, 1.0, intro_ease) + outro_ease * 0.14
	var ink_bleed := (1.0 - intro_ease) * 0.6 + outro_ease * 0.8

	var arc_alpha := 0.0
	var arc_scale := 1.0
	var ray_alpha := 0.0
	var ray_length := 0.0
	var sweep_alpha := 0.0
	if not reduced_lod:
		arc_alpha = intro_ease * visible
		arc_scale = lerpf(0.58, 1.0, intro_ease) - outro_ease * 0.22
		ray_alpha = intro_ease * visible * lerpf(1.0, 0.34, hold_t)
		ray_length = lerpf(0.20, 1.0, intro_ease)
		if sweep_active:
			sweep_alpha = sin(sweep_t * PI) * 0.85 * visible

	var cloud_alpha := intro_ease * visible
	# 등장에 좌우에서 흘러들고(1 -> 0), 소멸에 바깥으로 흩어진다(0 -> 1.6).
	var cloud_drift := (1.0 - intro_ease) * 1.0 + hold_t * 0.06 + outro_ease * 1.6

	var cloud_draw_calls := DRIFT_CLOUD_COUNT if cloud_art_ready() else 0
	var backdrop_draw_calls := 1 + (1 if ink_bleed > 0.01 else 0)
	if not reduced_lod:
		backdrop_draw_calls += ARC_COUNT + RAY_COUNT
	if ink_alpha <= 0.003:
		backdrop_draw_calls = 0
	var overlay_draw_calls := cloud_draw_calls if cloud_alpha > 0.003 else 0
	if sweep_alpha > 0.01:
		overlay_draw_calls += 1

	return {
		"phase": phase,
		"progress": t,
		"reduced_lod": reduced_lod,
		"ink_alpha": ink_alpha,
		"ink_scale": ink_scale,
		"ink_bleed": ink_bleed,
		"arc_alpha": arc_alpha,
		"arc_scale": arc_scale,
		# 두 원호는 서로 반대 방향. 유지 구간에서는 아주 느리게만 돈다.
		"arc_rotation_a": intro_ease * 0.62 + hold_t * 0.13,
		"arc_rotation_b": -(intro_ease * 0.48 + hold_t * 0.09),
		"ray_alpha": ray_alpha,
		"ray_length": ray_length,
		"cloud_alpha": cloud_alpha,
		"cloud_drift": cloud_drift,
		"cloud_art_ready": cloud_art_ready(),
		"sweep_alpha": sweep_alpha,
		"sweep_t": sweep_t,
		"backdrop_draw_calls": backdrop_draw_calls,
		"overlay_draw_calls": overlay_draw_calls,
		"cloud_draw_calls": cloud_draw_calls if cloud_alpha > 0.003 else 0,
		"draw_calls": backdrop_draw_calls + overlay_draw_calls,
	}


# ---- 드로우 ----------------------------------------------------------------
# 명판 뒤 층. 호출자는 이 뒤에 배치 D 의 크롬을 그린다.
func draw_backdrop(
	canvas: CanvasItem,
	anchors: Dictionary,
	progress: float,
	reduced_lod: bool = false
) -> Dictionary:
	_last_backdrop_draw_calls = 0
	if canvas == null or not _prewarmed or anchors.is_empty():
		return {}
	var model := build_timeline_model(progress, reduced_lod)
	if str(model.get("phase", "")) == "done":
		model["backdrop_draw_calls_actual"] = 0
		return model
	var plate: Rect2 = anchors["plate_rect"]
	var center: Vector2 = anchors.get("center", plate.get_center())
	var part_start := MetaPerf.begin()
	_draw_ink_wash(canvas, center, plate, model)
	MetaPerf.finish("floor_title.ink", part_start)
	part_start = MetaPerf.begin()
	if not reduced_lod:
		_draw_rays(canvas, center, plate, model)
		_draw_arcs(canvas, center, plate, model)
	MetaPerf.finish("floor_title.gold_arcs_rays", part_start)
	model["backdrop_draw_calls_actual"] = _last_backdrop_draw_calls
	return model


# 명판 앞 층. 배치 D 크롬 위로 구름이 흐르고 금박 스윕이 한 번 지나간다.
func draw_overlay(
	canvas: CanvasItem,
	anchors: Dictionary,
	progress: float,
	reduced_lod: bool = false
) -> Dictionary:
	_last_overlay_draw_calls = 0
	if canvas == null or not _prewarmed or anchors.is_empty():
		return {}
	var model := build_timeline_model(progress, reduced_lod)
	if str(model.get("phase", "")) == "done":
		model["overlay_draw_calls_actual"] = 0
		return model
	var plate: Rect2 = anchors["plate_rect"]
	var center: Vector2 = anchors.get("center", plate.get_center())
	var part_start := MetaPerf.begin()
	_draw_drift_clouds(canvas, plate, model)
	MetaPerf.finish("floor_title.drift_clouds", part_start)
	part_start = MetaPerf.begin()
	if not reduced_lod:
		_draw_sweep(canvas, center, plate, model)
	MetaPerf.finish("floor_title.gold_sweep", part_start)
	model["overlay_draw_calls_actual"] = _last_overlay_draw_calls
	return model


func get_last_draw_call_count() -> int:
	return _last_backdrop_draw_calls + _last_overlay_draw_calls


func _draw_ink_wash(canvas: CanvasItem, center: Vector2, plate: Rect2, model: Dictionary) -> void:
	if _ink_texture == null:
		return
	var alpha := float(model.get("ink_alpha", 0.0))
	if alpha <= 0.003:
		return
	var scale_value := float(model.get("ink_scale", 1.0))
	var bleed := float(model.get("ink_bleed", 0.0))
	if bleed > 0.01:
		var bleed_size := plate.size * (scale_value + bleed * 0.30) * INK_SCALE
		canvas.draw_texture_rect(
			_ink_texture,
			Rect2(center - bleed_size * 0.5, bleed_size),
			false,
			Color(INK, alpha * bleed * INK_BLEED_ALPHA)
		)
		_last_backdrop_draw_calls += 1
	var body_size := plate.size * scale_value * INK_SCALE
	canvas.draw_texture_rect(
		_ink_texture,
		Rect2(center - body_size * 0.5, body_size),
		false,
		Color(INK, alpha * INK_ALPHA)
	)
	_last_backdrop_draw_calls += 1


func _draw_arcs(canvas: CanvasItem, center: Vector2, plate: Rect2, model: Dictionary) -> void:
	var alpha := float(model.get("arc_alpha", 0.0))
	if alpha <= 0.003 or _arc_textures.size() < ARC_COUNT:
		return
	var scale_value := maxf(0.05, float(model.get("arc_scale", 1.0)))
	# 명판을 감싸는 크기. 화면을 도는 거대한 원이 되지 않게 명판 폭에 묶는다.
	var base_diameter := plate.size.x * 1.42
	var rotations := [
		float(model.get("arc_rotation_a", 0.0)),
		float(model.get("arc_rotation_b", 0.0)),
	]
	for index in range(ARC_COUNT):
		var texture: Texture2D = _arc_textures[index]
		if texture == null:
			continue
		var diameter := base_diameter * scale_value * (1.0 if index == 0 else 0.78)
		var size := Vector2(diameter, diameter)
		# 회전 조각은 삼각분할 없는 텍스처 쿼드로 낸다 (GRT-066).
		canvas.draw_set_transform(center, float(rotations[index]), Vector2.ONE)
		canvas.draw_texture_rect(
			texture,
			Rect2(-size * 0.5, size),
			false,
			Color(GOLD, alpha * (0.90 if index == 0 else 0.62))
		)
		# 호출자는 항등 변환에서 이 계층을 부른다 (주변 draw_string 이 전부 절대
		# 좌표다). 그 상태로 되돌린다.
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_last_backdrop_draw_calls += 1


func _draw_rays(canvas: CanvasItem, center: Vector2, plate: Rect2, model: Dictionary) -> void:
	var alpha := float(model.get("ray_alpha", 0.0))
	if alpha <= 0.003 or _ray_texture == null:
		return
	var length_ratio := clampf(float(model.get("ray_length", 0.0)), 0.0, 1.0)
	# 길이를 명판 '폭' 에 묶었더니 넓고 낮은 명판에서 세로 광선이 화면 높이를
	# 가로지르는 실선으로 읽혔다 (실캡처에서 확인). 명판 높이 기준으로 바꿔
	# 십자가 명판을 감싸는 크기가 되게 한다.
	var ray_length := plate.size.y * 1.85 * length_ratio
	var ray_width := plate.size.y * 0.50
	for index in range(RAY_COUNT):
		var angle := float(index) * PI * 0.5
		canvas.draw_set_transform(center, angle, Vector2.ONE)
		canvas.draw_texture_rect(
			_ray_texture,
			Rect2(Vector2(-ray_width * 0.5, -ray_length), Vector2(ray_width, ray_length)),
			false,
			Color(GOLD_BRIGHT, alpha * 0.62)
		)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_last_backdrop_draw_calls += 1


func _draw_drift_clouds(canvas: CanvasItem, plate: Rect2, model: Dictionary) -> void:
	var alpha := float(model.get("cloud_alpha", 0.0))
	if alpha <= 0.003 or not cloud_art_ready():
		return
	var drift := float(model.get("cloud_drift", 0.0))
	var center := plate.get_center()
	for index in range(DRIFT_CLOUD_COUNT):
		var texture: Texture2D = _cloud_textures[DRIFT_TEXTURE_INDEX[index]]
		if texture == null:
			continue
		var width := plate.size.y * 1.85 * DRIFT_SCALES[index]
		var height := width * float(texture.get_height()) / maxf(1.0, float(texture.get_width()))
		var home_x := DRIFT_X_RATIOS[index] * plate.size.x * 0.5
		# drift 1.0 = 화면 바깥(등장 전 / 소멸 후), 0.0 = 제자리.
		var offset_x := home_x + DRIFT_SIGN[index] * drift * plate.size.x * 0.55
		var offset_y := DRIFT_Y_RATIOS[index] * plate.size.y - drift * plate.size.y * 0.10
		var fade := clampf(1.0 - maxf(0.0, drift - 0.6) / 0.9, 0.0, 1.0)
		canvas.draw_texture_rect(
			texture,
			Rect2(center + Vector2(offset_x, offset_y) - Vector2(width, height) * 0.5, Vector2(width, height)),
			false,
			Color(1.0, 1.0, 1.0, alpha * fade * DRIFT_CLOUD_ALPHA)
		)
		_last_overlay_draw_calls += 1


func _draw_sweep(canvas: CanvasItem, center: Vector2, plate: Rect2, model: Dictionary) -> void:
	var sweep_alpha := float(model.get("sweep_alpha", 0.0))
	if sweep_alpha <= 0.01 or _sweep_texture == null:
		return
	var sweep_t := float(model.get("sweep_t", 0.0))
	var sweep_x := lerpf(-plate.size.x * 0.60, plate.size.x * 0.60, sweep_t)
	var sweep_size := Vector2(plate.size.x * 0.24, plate.size.y)
	canvas.draw_texture_rect(
		_sweep_texture,
		Rect2(center + Vector2(sweep_x, 0.0) - sweep_size * 0.5, sweep_size),
		false,
		Color(GOLD_BRIGHT, sweep_alpha)
	)
	_last_overlay_draw_calls += 1


# ---- 조각 베이크 -----------------------------------------------------------
# 전부 프리웜에서 한 번만 돈다. draw 경로에서는 절대 호출하지 않는다.
#
# 비용 주의 (GRT-042): GDScript 픽셀 루프는 `Image.set_pixel` 호출 오버헤드가
# 지배적이라, 알파만 채운 `PackedByteArray` 를 만들어 `create_from_data` 로 한 번에
# 넘긴다. 베이크 시간은 스냅샷에 실려 씰이 상한을 지킨다.
static func _image_from_alpha(size: Vector2i, alpha: PackedFloat32Array) -> Texture2D:
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 4)
	for i in range(size.x * size.y):
		var a := int(round(clampf(alpha[i], 0.0, 1.0) * 255.0))
		var o := i * 4
		bytes[o] = 255
		bytes[o + 1] = 255
		bytes[o + 2] = 255
		bytes[o + 3] = a
	return ImageTexture.create_from_image(
		Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes)
	)


static func _bake_ink_wash() -> Texture2D:
	# 가장자리가 없는 타원형 번짐. 라운드 사각형으로 구웠더니 밝은 지도 위에서
	# 회색 상자처럼 읽혔다 (실캡처에서 확인).
	var size := INK_TEXTURE_SIZE
	var alpha := PackedFloat32Array()
	alpha.resize(size.x * size.y)
	var half := Vector2(float(size.x), float(size.y)) * 0.5
	for y in range(size.y):
		var row := y * size.x
		var ny := (float(y) + 0.5 - half.y) / half.y
		for x in range(size.x):
			var nx := (float(x) + 0.5 - half.x) / half.x
			var d := sqrt(nx * nx + ny * ny)
			var angle := atan2(ny, nx)
			# 먹이 번진 윤곽: 방향에 따라 흔들리는 반경.
			var ragged := (
				sin(angle * 7.0) * 0.030
				+ sin(angle * 13.0 + 1.7) * 0.019
				+ sin(angle * 23.0 + 0.4) * 0.011
			)
			var value := clampf(1.0 - (d + ragged - 0.30) / 0.70, 0.0, 1.0)
			alpha[row + x] = value * value
	return _image_from_alpha(size, alpha)


static func _bake_arc_ring(radius_ratio: float, thickness: float, tick_count: int) -> Texture2D:
	var size := ARC_TEXTURE_SIZE
	var alpha := PackedFloat32Array()
	alpha.resize(size * size)
	var center := float(size) * 0.5
	var ring_radius := float(size) * 0.5 * radius_ratio
	var tick_inner := ring_radius - thickness * 3.2
	var tick_outer := ring_radius - thickness * 0.8
	for y in range(size):
		var row := y * size
		var py := float(y) + 0.5 - center
		for x in range(size):
			var px := float(x) + 0.5 - center
			var r := sqrt(px * px + py * py)
			# 링 본체: 위아래로 트인 두 개의 호 (목업의 동심 원호).
			var angle := atan2(py, px)
			var arc_mask := smoothstep(0.10, 0.42, absf(sin(angle)))
			var band := 1.0 - clampf(absf(r - ring_radius) / thickness, 0.0, 1.0)
			var value := band * arc_mask
			# 눈금: 링 안쪽으로 짧게 뻗은 금박 각인.
			if tick_count > 0 and r > tick_inner and r < tick_outer:
				var tick_phase := fmod(angle + TAU, TAU) / TAU * float(tick_count)
				var tick_local := absf(tick_phase - floorf(tick_phase) - 0.5) * 2.0
				value = maxf(value, clampf((tick_local - 0.80) / 0.20, 0.0, 1.0) * 0.85 * arc_mask)
			alpha[row + x] = clampf(value, 0.0, 1.0)
	return _image_from_alpha(Vector2i(size, size), alpha)


static func _bake_ray() -> Texture2D:
	var size := RAY_TEXTURE_SIZE
	var alpha := PackedFloat32Array()
	alpha.resize(size.x * size.y)
	var half_w := float(size.x) * 0.5
	for y in range(size.y):
		var row := y * size.x
		# 조각 좌표계: y = 0 이 바깥 끝, y = size.y 가 중심.
		var taper := pow(float(y) / float(maxi(1, size.y - 1)), 1.6)
		for x in range(size.x):
			var dx := absf(float(x) + 0.5 - half_w) / half_w
			var core := clampf(1.0 - dx / maxf(0.08, taper), 0.0, 1.0)
			alpha[row + x] = clampf(pow(core, 2.2) * taper, 0.0, 1.0)
	return _image_from_alpha(size, alpha)


static func _bake_sweep() -> Texture2D:
	var size := SWEEP_TEXTURE_SIZE
	var alpha := PackedFloat32Array()
	alpha.resize(size.x * size.y)
	var half_w := float(size.x) * 0.5
	for y in range(size.y):
		var row := y * size.x
		var along := float(y) / float(maxi(1, size.y - 1))
		var vertical := sin(along * PI)
		# 살짝 기운 금박 띠.
		var skew := (along - 0.5) * float(size.x) * 0.35
		for x in range(size.x):
			var dx := absf(float(x) + 0.5 - half_w - skew) / half_w
			alpha[row + x] = clampf(pow(clampf(1.0 - dx, 0.0, 1.0), 3.0) * vertical, 0.0, 1.0)
	return _image_from_alpha(size, alpha)
