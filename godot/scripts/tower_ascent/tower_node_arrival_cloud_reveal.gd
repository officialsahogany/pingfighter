extends RefCounted

# 노드 도착 구름 걷힘 (화면 전환 연출 조사 2026-09-23 §5-1 "노드 모달 도착").
#
# 전에는 지도 페이드아웃이 검정 1.0 으로 끝난 뒤, 이미 다 그려진 노드 화면 위의 검은 막이
# 알파만 0.25초 동안 걷혔다(조사 판정: 매 노드 약 0.53초 검정 후 팝). 이제 방금까지 보던
# 지도의 먹구름 벽이 화면 가운데서 위아래로 갈라지며 장면을 연다. 새 비트맵은 없다. 지도
# 구름 벽의 속 채움 타일, 녹는 가장자리, 소용돌이 구름(승인 map_scroll 자산)을 그대로 쓴다.
#
# 시간 계약
# - 첫 프레임은 지도 페이드아웃이 끝난 검정과 같다(검은 막 1.0). 막은 0.08초 안에 걷히고
#   그 뒤로는 구름이 가린다.
# - 가림은 종전 0.25초 안에 거의 끝난다. 0.25초에 화면 가운데 약 80%가 트이고, 남는 것은
#   녹는 가장자리의 옅은 끝자락뿐이다. 종전 가림 시계(get_fullscreen_fade_alpha)는 그대로다.
# - 갈라진 구름이 화면 밖으로 물러나며 옅어지는 꼬리까지 TOTAL_SEC. 입력은 종전처럼 막지 않는다.
#
# 그리기 계약: 정적이고 무할당이다. 재사용 정점 배열 한 벌로 4점 draw_primitive 만 쓴다
# (호출마다 삼각분할이 없다, GRT-066). draw_set_transform 은 건드리지 않는다(GRT-061).
# 텍스처는 지도 진입에서 이미 프리웜된 것을 도착 첫 프레임에 한 번 받아 둔다. 필수 두 장이
# 없으면 false 를 돌려 종전 검은 막 페이드가 그대로 그린다.

const TowerMapScrollAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_map_scroll_asset_catalog.gd"
)
const TowerAscentMapCloudLayer := preload(
	"res://scripts/tower_ascent/tower_ascent_map_cloud_layer.gd"
)

const TOTAL_SEC := 0.60
const REFERENCE_HEIGHT := 750.0
# 검은 막이 걷히는 구간(전체 비율). 지도 페이드아웃 끝의 검정과 첫 프레임을 잇는다.
const VEIL_END_RATIO := 0.14
# 갈라진 구름이 옅어지기 시작하는 지점(전체 비율). 이때 속 채움은 이미 화면 밖이라
# 녹는 가장자리 끝자락만 옅어진다(이음 겹침이 반투명으로 드러나지 않는다).
const BANK_FADE_START_RATIO := 0.46
# 녹는 가장자리 높이(화면 높이 비율). 속 채움 타일도 같은 배율로 그려 지도와 같은 이음이 된다.
# 0.30(지도 세계 배율과 거의 같음)은 전면을 덮을 때 소용돌이가 잘고 번잡했다. 0.40 은 타일을 약 1.33배로
# 키워 큰 먹 덩어리로 읽히게 하고(아트 방향: 큰 색 덩어리, 절제된 디테일) 가장자리도 조금 더 부드럽다.
const FRINGE_HEIGHT_RATIO := 0.40
# 위아래 구름 둑이 서로 반대로 흘러가는 양(화면 높이 비율). 거울상으로 보이지 않게
# 아래 둑의 타일 위상도 비튼다.
const DRIFT_RATIO := 0.08
const BOTTOM_PHASE_RATIO := 0.41
# 갈라지는 틈으로 새는 빛. 선이 아니라 가운데가 가장 밝은 띠다(가산이 아닌 MIX 캔버스라
# 알파를 낮게 둔다).
const LIGHT_COLOR := Color(1.0, 0.92, 0.74)
const LIGHT_PEAK_ALPHA := 0.16
const LIGHT_MIN_HALF_RATIO := 0.02
const LIGHT_RISE_START := 0.02
const LIGHT_RISE_END := 0.12
const LIGHT_FALL_START := 0.26
const LIGHT_FALL_END := 0.60
# 앞 구름(소용돌이)은 둑보다 조금 더 빨리, 옆으로 흐르며 물러난다(시차 깊이).
const MOTIF_PARALLAX_RATIO := 0.10
const MOTIF_DRIFT_RATIO := 0.12
const MOTIF_GROWTH := 0.10
const MOTIF_KEYS: Array[String] = [
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_LARGE,
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_MEDIUM,
	TowerMapScrollAssetCatalog.CLOUD_WISP,
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_MEDIUM,
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_LARGE,
	TowerMapScrollAssetCatalog.CLOUD_WISP,
]
const MOTIF_ON_TOP: Array[bool] = [true, true, true, false, false, false]
const MOTIF_X_RATIOS: Array[float] = [0.14, 0.52, 0.86, 0.30, 0.68, 0.96]
const MOTIF_DEPTH_RATIOS: Array[float] = [0.40, 0.30, 0.52, 0.34, 0.44, 0.26]
const MOTIF_SCALES: Array[float] = [1.30, 1.15, 1.50, 1.20, 1.35, 1.40]
const MOTIF_OPACITIES: Array[float] = [0.94, 0.86, 0.80, 0.88, 0.94, 0.78]
const TEXTURE_KEYS: Array[String] = [
	TowerMapScrollAssetCatalog.CLOUD_WALL_INTERIOR,
	TowerMapScrollAssetCatalog.CLOUD_WALL_DISSOLVE,
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_LARGE,
	TowerMapScrollAssetCatalog.CLOUD_SWIRL_MEDIUM,
	TowerMapScrollAssetCatalog.CLOUD_WISP,
]

static var _quad_points := PackedVector2Array([
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
])
static var _quad_colors := PackedColorArray([
	Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE,
])
static var _quad_uvs := PackedVector2Array([
	Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
])
# 마지막 그리기 영수증(스모크 전용 판독, 그리기 경로는 스칼라만 쓴다).
static var _last_draw_serial := 0
static var _last_quad_count := 0
static var _last_motif_count := 0
static var _last_veil_alpha := 0.0
static var _last_bank_alpha := 0.0
static var _last_light_alpha := 0.0
static var _last_top_edge_y := 0.0
static var _last_bottom_edge_y := 0.0


static func draw_for_flow(canvas: CanvasItem, rect: Rect2, flow: Object, transition_state: Object, map_overlay_closing: bool) -> bool:
	if map_overlay_closing or str(flow.get_phase_name()) != "NODE_MODAL":
		return false
	var elapsed := float(transition_state.get_node_arrival_elapsed_sec())
	if not is_running(elapsed):
		return false
	if not transition_state.has_captured_node_arrival_textures():
		transition_state.capture_node_arrival_textures(resolve_textures(flow))
	return draw(canvas, rect, elapsed, transition_state.get_node_arrival_textures())


static func progress(elapsed_sec: float) -> float:
	return clampf(elapsed_sec / TOTAL_SEC, 0.0, 1.0)


static func is_running(elapsed_sec: float) -> bool:
	return elapsed_sec >= 0.0 and elapsed_sec < TOTAL_SEC


# 둑이 벌어진 정도 0..1. 빨리 열리고 끝에서 가라앉는다(ease-out cubic).
static func travel_ratio(s: float) -> float:
	var remaining := 1.0 - clampf(s, 0.0, 1.0)
	return 1.0 - remaining * remaining * remaining


static func veil_alpha(s: float) -> float:
	return 1.0 - smoothstep(0.0, VEIL_END_RATIO, clampf(s, 0.0, 1.0))


static func bank_alpha(s: float) -> float:
	return 1.0 - smoothstep(BANK_FADE_START_RATIO, 1.0, clampf(s, 0.0, 1.0))


static func light_envelope(s: float) -> float:
	var p := clampf(s, 0.0, 1.0)
	return (
		smoothstep(LIGHT_RISE_START, LIGHT_RISE_END, p)
		* (1.0 - smoothstep(LIGHT_FALL_START, LIGHT_FALL_END, p))
	)


static func fringe_height(rect: Rect2) -> float:
	return rect.size.y * FRINGE_HEIGHT_RATIO


# 둑 가장자리가 가운데에서 출발해 녹는 가장자리까지 화면 밖으로 나가는 거리.
static func travel_distance(rect: Rect2) -> float:
	return rect.size.y * 0.5 + fringe_height(rect)


# 위 둑 속 채움의 아래 끝(= 녹는 가장자리의 시작). 가장자리는 이 아래로 드리운다.
static func top_edge_y(rect: Rect2, s: float) -> float:
	return rect.get_center().y - travel_distance(rect) * travel_ratio(s)


# 아래 둑 속 채움의 위 끝. 가장자리는 이 위로 피어오른다.
static func bottom_edge_y(rect: Rect2, s: float) -> float:
	return rect.get_center().y + travel_distance(rect) * travel_ratio(s)


# 이미 프리웜된 지도 구름 텍스처의 참조만 모은다(적재 없음). 준비 안 된 키는 빠진다.
static func resolve_textures(flow: Object) -> Dictionary:
	var textures := {}
	if flow == null or not flow.has_method("get_map_scroll_asset_resolution"):
		return textures
	for key in TEXTURE_KEYS:
		var resolution: Dictionary = flow.get_map_scroll_asset_resolution(key)
		var texture := resolution.get("texture", null) as Texture2D
		if texture != null and bool(resolution.get("ready", false)):
			textures[key] = texture
	return textures


# true: 이 프레임의 도착 가림을 그렸다(종전 검은 막을 그리지 않는다).
# false: 필수 텍스처가 없다. 호출자가 종전 검은 막 페이드로 그린다.
static func draw(canvas: CanvasItem, rect: Rect2, elapsed_sec: float, textures: Dictionary) -> bool:
	if canvas == null or not rect.has_area():
		return false
	var interior := textures.get(TowerMapScrollAssetCatalog.CLOUD_WALL_INTERIOR, null) as Texture2D
	var dissolve := textures.get(TowerMapScrollAssetCatalog.CLOUD_WALL_DISSOLVE, null) as Texture2D
	if interior == null or dissolve == null or dissolve.get_height() <= 0:
		return false
	var s := progress(elapsed_sec)
	var travel := travel_ratio(s)
	var top_edge := top_edge_y(rect, s)
	var bottom_edge := bottom_edge_y(rect, s)
	var banks := bank_alpha(s)
	var veil := veil_alpha(s)
	_last_draw_serial += 1
	_last_quad_count = 0
	_last_motif_count = 0
	_last_light_alpha = 0.0
	_last_veil_alpha = veil
	_last_bank_alpha = banks
	_last_top_edge_y = top_edge
	_last_bottom_edge_y = bottom_edge
	# 불투명한 막 아래는 보이지 않으니 첫 프레임은 막 한 장만 그린다.
	if veil < 0.999:
		_draw_gap_light(canvas, rect, top_edge, bottom_edge, s)
		if banks > 0.001:
			var tile_scale := fringe_height(rect) / float(dissolve.get_height())
			var drift := rect.size.y * DRIFT_RATIO * travel
			var bottom_phase := float(dissolve.get_width()) * tile_scale * BOTTOM_PHASE_RATIO
			_draw_bank(canvas, rect, interior, dissolve, top_edge, true, -drift, tile_scale, banks)
			_draw_bank(canvas, rect, interior, dissolve, bottom_edge, false, drift + bottom_phase, tile_scale, banks)
			_draw_motifs(canvas, rect, textures, top_edge, bottom_edge, travel, banks)
	if veil > 0.001:
		canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, veil), true)
	return true


static func get_last_draw_receipt() -> Dictionary:
	return {
		"serial": _last_draw_serial,
		"quad_count": _last_quad_count,
		"motif_count": _last_motif_count,
		"veil_alpha": _last_veil_alpha,
		"bank_alpha": _last_bank_alpha,
		"light_alpha": _last_light_alpha,
		"top_edge_y": _last_top_edge_y,
		"bottom_edge_y": _last_bottom_edge_y,
	}


static func _draw_bank(
	canvas: CanvasItem,
	rect: Rect2,
	interior: Texture2D,
	dissolve: Texture2D,
	edge_y: float,
	is_top: bool,
	x_offset: float,
	tile_scale: float,
	alpha: float
) -> void:
	var fringe_h := float(dissolve.get_height()) * tile_scale
	var join_ratio := clampf(TowerAscentMapCloudLayer.DISSOLVE_JOIN_BLEND_RATIO, 0.0, 0.25)
	var join_h := fringe_h * join_ratio
	var dissolve_w := float(dissolve.get_width()) * tile_scale
	var interior_w := float(interior.get_width()) * tile_scale
	# 속 채움은 가장자리와 같은 배율로 그린다. 지도처럼 세로로 늘리면(WALL_INTERIOR_TILE_Y_SCALE)
	# 화면을 덮는 크기에서 소용돌이가 세로 줄무늬로 번져 구름으로 읽히지 않는다(실창 캡처 확인).
	var row_h := float(interior.get_height()) * tile_scale
	if row_h <= 0.5:
		return
	# 지도와 같은 이음: 속 채움이 가장자리 머리(join) 아래까지 내려가고, 가장자리가 그 위에서
	# 0 -> 1 로 스며든다. 아래 둑은 위 둑의 거울상(UV 를 뒤집는다, 음수 크기 사각형은 쓰지 않는다).
	if is_top:
		var row_bottom := edge_y + join_h
		while row_bottom > rect.position.y:
			_draw_tiled_row(canvas, rect, interior, row_bottom - row_h, row_h, interior_w, x_offset, 0.0, 1.0, alpha, alpha)
			row_bottom -= row_h
		_draw_tiled_row(canvas, rect, dissolve, edge_y, join_h, dissolve_w, x_offset, 0.0, join_ratio, 0.0, alpha)
		_draw_tiled_row(canvas, rect, dissolve, edge_y + join_h, fringe_h - join_h, dissolve_w, x_offset, join_ratio, 1.0, alpha, alpha)
		return
	var row_top := edge_y - join_h
	while row_top < rect.end.y:
		_draw_tiled_row(canvas, rect, interior, row_top, row_h, interior_w, x_offset, 1.0, 0.0, alpha, alpha)
		row_top += row_h
	_draw_tiled_row(canvas, rect, dissolve, edge_y - join_h, join_h, dissolve_w, x_offset, join_ratio, 0.0, alpha, 0.0)
	_draw_tiled_row(canvas, rect, dissolve, edge_y - fringe_h, fringe_h - join_h, dissolve_w, x_offset, 1.0, join_ratio, alpha, alpha)


# 가로로 이음매 없이 이어지는 타일(두 텍스처 모두 좌우 끝 열이 같다)을 화면 폭만큼 깐다.
static func _draw_tiled_row(
	canvas: CanvasItem,
	rect: Rect2,
	texture: Texture2D,
	y: float,
	height: float,
	tile_w: float,
	x_offset: float,
	v_top: float,
	v_bottom: float,
	alpha_top: float,
	alpha_bottom: float
) -> void:
	if height <= 0.001 or tile_w <= 1.0:
		return
	if y >= rect.end.y or y + height <= rect.position.y:
		return
	var x := rect.position.x + fposmod(x_offset, tile_w) - tile_w
	while x < rect.end.x:
		if x + tile_w > rect.position.x:
			_draw_quad(canvas, texture, Rect2(x, y, tile_w, height), v_top, v_bottom, alpha_top, alpha_bottom)
		x += tile_w


static func _draw_motifs(
	canvas: CanvasItem,
	rect: Rect2,
	textures: Dictionary,
	top_edge: float,
	bottom_edge: float,
	travel: float,
	alpha: float
) -> void:
	var unit := rect.size.y / REFERENCE_HEIGHT
	var fringe_h := fringe_height(rect)
	var parallax := rect.size.y * MOTIF_PARALLAX_RATIO * travel
	var drift := rect.size.y * MOTIF_DRIFT_RATIO * travel
	var grow := 1.0 + MOTIF_GROWTH * travel
	for index in range(MOTIF_KEYS.size()):
		var texture := textures.get(MOTIF_KEYS[index], null) as Texture2D
		if texture == null:
			continue
		var on_top := MOTIF_ON_TOP[index]
		var motif_size := _motif_world_size(MOTIF_KEYS[index]) * unit * MOTIF_SCALES[index] * grow
		var depth := fringe_h * MOTIF_DEPTH_RATIOS[index]
		var center := Vector2(
			rect.position.x + rect.size.x * MOTIF_X_RATIOS[index] + (-drift if on_top else drift),
			top_edge + depth - parallax if on_top else bottom_edge - depth + parallax
		)
		var target := Rect2(center - motif_size * 0.5, motif_size)
		if not target.intersects(rect):
			continue
		var motif_alpha := alpha * MOTIF_OPACITIES[index]
		_draw_quad(canvas, texture, target, 0.0, 1.0, motif_alpha, motif_alpha)
		_last_motif_count += 1


static func _motif_world_size(asset_key: String) -> Vector2:
	match asset_key:
		TowerMapScrollAssetCatalog.CLOUD_SWIRL_LARGE:
			return Vector2(TowerMapScrollAssetCatalog.CLOUD_SWIRL_LARGE_WORLD_SIZE)
		TowerMapScrollAssetCatalog.CLOUD_SWIRL_MEDIUM:
			return Vector2(TowerMapScrollAssetCatalog.CLOUD_SWIRL_MEDIUM_WORLD_SIZE)
		TowerMapScrollAssetCatalog.CLOUD_WISP:
			return Vector2(TowerMapScrollAssetCatalog.CLOUD_WISP_WORLD_SIZE)
	return Vector2.ZERO


static func _draw_gap_light(
	canvas: CanvasItem,
	rect: Rect2,
	top_edge: float,
	bottom_edge: float,
	s: float
) -> void:
	var envelope := light_envelope(s)
	if envelope <= 0.001:
		return
	var center_y := rect.get_center().y
	var half := clampf(
		(bottom_edge - top_edge) * 0.5,
		rect.size.y * LIGHT_MIN_HALF_RATIO,
		rect.size.y * 0.5
	)
	var peak := Color(LIGHT_COLOR, LIGHT_PEAK_ALPHA * envelope)
	var clear := Color(LIGHT_COLOR, 0.0)
	_draw_color_quad(canvas, Rect2(rect.position.x, center_y - half, rect.size.x, half), clear, peak)
	_draw_color_quad(canvas, Rect2(rect.position.x, center_y, rect.size.x, half), peak, clear)
	_last_light_alpha = peak.a


static func _draw_quad(
	canvas: CanvasItem,
	texture: Texture2D,
	target: Rect2,
	v_top: float,
	v_bottom: float,
	alpha_top: float,
	alpha_bottom: float
) -> void:
	_quad_points[0] = target.position
	_quad_points[1] = Vector2(target.end.x, target.position.y)
	_quad_points[2] = target.end
	_quad_points[3] = Vector2(target.position.x, target.end.y)
	_quad_uvs[0] = Vector2(0.0, v_top)
	_quad_uvs[1] = Vector2(1.0, v_top)
	_quad_uvs[2] = Vector2(1.0, v_bottom)
	_quad_uvs[3] = Vector2(0.0, v_bottom)
	var top_color := Color(1.0, 1.0, 1.0, clampf(alpha_top, 0.0, 1.0))
	var bottom_color := Color(1.0, 1.0, 1.0, clampf(alpha_bottom, 0.0, 1.0))
	_quad_colors[0] = top_color
	_quad_colors[1] = top_color
	_quad_colors[2] = bottom_color
	_quad_colors[3] = bottom_color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	_last_quad_count += 1


static func _draw_color_quad(canvas: CanvasItem, target: Rect2, top_color: Color, bottom_color: Color) -> void:
	if not target.has_area():
		return
	_quad_points[0] = target.position
	_quad_points[1] = Vector2(target.end.x, target.position.y)
	_quad_points[2] = target.end
	_quad_points[3] = Vector2(target.position.x, target.end.y)
	_quad_colors[0] = top_color
	_quad_colors[1] = top_color
	_quad_colors[2] = bottom_color
	_quad_colors[3] = bottom_color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs)
	_last_quad_count += 1
