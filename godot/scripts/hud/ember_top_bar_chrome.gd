extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

# Keep the established logical anchors; art_source maps the new painted strip
# onto those same live rectangles. No currency, digit, hint or flame hit area moves.
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const BOARD_SOURCE := Rect2(754, 26, 476, 142)
const WINDOWS: Array[Rect2] = [Rect2(817, 52, 153, 96), Rect2(1019, 52, 153, 96)]
const PLAQUE_WELL := Rect2(43, 43, 450, 111)
const PLAQUE_DIVIDER_X := 261.0
const MODULATE := Color(0.94, 0.94, 0.91, 1.0)
# 끝마감 조각 폭(소스 px): 옥 점 둥근 끝(명판 바깥 끝) 64, 고리+매듭 연결 장식(명판 안쪽 끝) 80.
const END_CAP_SOURCE_WIDTH := 64.0
const END_JOINT_SOURCE_WIDTH := 80.0
const ART_SIZE := Vector2(1920, 819)
# Score apertures retain the original vertical anchor. Every painted slice shares this
# board mapping (logical y 10..168 -> art y 342..464): the board's flower-side rail stubs,
# the plaques and the stretched rail columns are cut from one strip, so a different y origin
# per slice shows as a stepped, cut-off gold rule at each join.
const ART_BOARD := Rect2(708, 342, 504, 122)
const ART_RAIL_TOP := 342.0 + 16.0 * 122.0 / 158.0
const ART_RAIL_HEIGHT := 142.0 * 122.0 / 158.0
const ART_CLOUD := Rect2(1515, 379, 275, 74)
const CLOUD_MODULATE := Color(0.94, 0.94, 0.91, 0.52)
# 0.94 squared leaves 88.36% motif area without moving any information anchors.
const CLOUD_SIZE_RATIO := 0.94
static var _layout_key: Array = []
static var _layout: Dictionary = {}
static var _cloud_key: Array = []
static var _cloud_regions: Array[Rect2] = []


static func texture() -> Texture2D:
	return Loader.get_cached_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH)


static func build_layout(offset: Vector2, size: Vector2, gameplay_width: float = 760.0, hud_rects: Dictionary = {}) -> Dictionary:
	var key: Array = [offset, size, gameplay_width, hud_rects]
	if key == _layout_key:
		return _layout
	_layout_key = key.duplicate(true)
	_layout = _build_layout(offset, size, gameplay_width, hud_rects)
	# Shared geometry is read-only; caller-owned input containers are snapshotted.
	for field in ["windows", "regions"]:
		if _layout.has(field):
			for entry: Variant in _layout[field]:
				if entry is Dictionary:
					entry.make_read_only()
			_layout[field].make_read_only()
	_layout.make_read_only()
	return _layout


static func _build_layout(offset: Vector2, size: Vector2, gameplay_width: float, hud_rects: Dictionary) -> Dictionary:
	var wide := PlayfieldWidthPolicy.is_full_bleed(gameplay_width)
	if offset.y < 20.0 and not wide:
		return {}
	var height: float = minf(maxf(30.0, floorf(41.0 * size.x / gameplay_width)), offset.y * 0.92 * 142.0 / 174.0)
	if wide:
		# 프레임 레이아웃(2026-09-18): 상단 띠(offset.y)는 바 자연 높이(41 전장 단위)만큼 예약된다. 창이 프레임보다
		# 세로로 길어 띠가 더 두꺼우면(16:10) 바가 띠를 따라 최대 1.35배까지 자라 띠와 전장 사이에 빈틈을 남기지 않는다.
		var natural: float = maxf(30.0, floorf(41.0 * size.x / gameplay_width))
		height = clampf(floorf(offset.y * 0.92 * 142.0 / 174.0), natural, floorf(natural * 1.35))
	var scale: float = height / BOARD_SOURCE.size.y
	# 레일 구간. 760 은 전장 폭 그대로(명판은 전장 밖 필러). 풀블리드는 창 전폭: 초광폭(21:9 등)에서는 전장이
	# 창 가운데 놓여 양옆에 레터박스 기둥(offset.x)이 생기는데, 띠는 그 기둥까지 덮어 창 끝에서 끝까지 닫힌다
	# (코덱스 리뷰 2026-09-16: 2560x1080 에서 x 319.52..2240.48 만 채워 양끝 320px 가 비었다). 전장은 뷰
	# 레이아웃이 항상 창 가운데 놓으므로 창 폭 = 2·offset.x + size.x.
	var rail_left: float = offset.x
	var rail_right: float = offset.x + size.x
	if wide:
		rail_left = 0.0
		rail_right = offset.x * 2.0 + size.x
	var board := Rect2(Vector2((rail_left + rail_right) * 0.5 - 238.0 * scale, (offset.y - height) * 0.5), BOARD_SOURCE.size * scale)
	if wide:
		# 풀블리드: 창이 16:9 보다 세로로 길어 위쪽 레터박스 띠(offset.y)가 생겨도 띠는 창 위쪽(y 0)에
		# 붙는다(실플레이 7차, 2026-09-16: 서브 모니터 1594x996 에서 띠 위 50px 가 비었다). 띠가 두꺼우면
		# 전장 위를 그만큼 덮고, 지도/모달 제목은 top_bar_reserved_bottom 으로 아래로 밀린다.
		board.position.y = 0.0
	var plaques: bool = wide or offset.x >= 516.0 * scale + 16.0
	var left_origin := Vector2(offset.x - 515.0 * scale, board.position.y)
	var right_origin := Vector2(offset.x + size.x, board.position.y)
	if wide:
		left_origin.x = rail_left
		right_origin.x = rail_right - 516.0 * scale
	var left_rect := Rect2(left_origin + Vector2(0, -16) * scale, Vector2(565, 158) * scale)
	var right_rect := Rect2(right_origin + Vector2(-50, -16) * scale, Vector2(566, 158) * scale)
	var left_visible: bool = plaques and not _intersects_hud(left_rect, hud_rects.get("left", []))
	var right_visible: bool = plaques and not _intersects_hud(right_rect, hud_rects.get("right", []))
	var well := Rect2(left_origin + Vector2(33, 17) * scale, PLAQUE_WELL.size * scale) if left_visible else Rect2()
	var windows: Array[Rect2] = []
	for source: Rect2 in WINDOWS:
		windows.append(Rect2(board.position + (source.position - BOARD_SOURCE.position) * scale, source.size * scale))
	# Extended board slice retains both inner rings and the top knot. Its body
	# still maps exactly to BOARD_SOURCE / board, with no horizontal distortion.
	var board_slice := Rect2(704, 10, 576, 158)
	var regions: Array[Dictionary] = [
		{"source": Rect2(609, 26, 1, 142), "art_source": Rect2(520, ART_RAIL_TOP, 1, ART_RAIL_HEIGHT), "rect": Rect2(rail_left, board.position.y, board.position.x - rail_left, height)},
		{"source": Rect2(1317, 26, 1, 142), "art_source": Rect2(1228, ART_RAIL_TOP, 1, ART_RAIL_HEIGHT), "rect": Rect2(board.end.x, board.position.y, rail_right - board.end.x, height)},
		{"source": board_slice, "art_source": ART_BOARD, "rect": Rect2(board.position + (board_slice.position - BOARD_SOURCE.position) * scale, board_slice.size * scale)},
	]
	if left_visible:
		regions.append({"source": Rect2(10, 10, 565, 158), "art_source": Rect2(4, 342, 500, 122), "rect": left_rect})
	if right_visible:
		regions.append({"source": Rect2(1410, 10, 566, 158), "art_source": Rect2(1411, 342, 504, 122), "rect": right_rect})
	# 명판이 없는 쪽은 레일이 허공에서 끊긴다. 명판의 바깥 끝 64px(모서리 필리그리 + 옥 점)을
	# 끝마감으로 잘라 레일 끝 **안쪽**에 정확히 맞춰 붙인다. 플레이필드 밖으로 한 px 도 안 나가므로
	# 옆 HUD(보스 구슬 등)와 겹칠 수 없고, 명판이 못 들어가는 어느 해상도에서도 띠가 닫힌다.
	# 끝마감 = 명판이 있을 때와 같은 문법: 레일 → 고리+매듭 연결 장식 → 옥 점 둥근 끝.
	# 연결 장식은 명판 안쪽 끝(좌 500~580 / 우 1400~1480), 둥근 끝은 명판 바깥 끝(좌 10~74 / 우 1912~1976).
	var cap_y: float = board.position.y - 16.0 * scale
	var joint_w: float = END_JOINT_SOURCE_WIDTH * scale
	var tip_w: float = END_CAP_SOURCE_WIDTH * scale
	var left_cap_rect := Rect2(Vector2(rail_left, cap_y), Vector2(tip_w + joint_w, 158.0 * scale))
	var right_cap_rect := Rect2(Vector2(rail_right - tip_w - joint_w, cap_y), Vector2(tip_w + joint_w, 158.0 * scale))
	var left_cap: bool = not left_visible
	var right_cap: bool = not right_visible
	if left_cap:
		regions.append({"source": Rect2(10, 10, END_CAP_SOURCE_WIDTH, 158), "art_source": Rect2(4, 342, 60, 122), "rect": Rect2(left_cap_rect.position, Vector2(tip_w, 158.0 * scale))})
		regions.append({"source": Rect2(500, 10, END_JOINT_SOURCE_WIDTH, 158), "art_source": Rect2(443, 342, 61, 122), "rect": Rect2(left_cap_rect.position + Vector2(tip_w, 0.0), Vector2(joint_w, 158.0 * scale))})
	if right_cap:
		regions.append({"source": Rect2(1400, 10, END_JOINT_SOURCE_WIDTH, 158), "art_source": Rect2(1411, 342, 63, 122), "rect": Rect2(right_cap_rect.position, Vector2(joint_w, 158.0 * scale))})
		regions.append({"source": Rect2(1976 - END_CAP_SOURCE_WIDTH, 10, END_CAP_SOURCE_WIDTH, 158), "art_source": Rect2(1855, 342, 60, 122), "rect": Rect2(right_cap_rect.position + Vector2(joint_w, 0.0), Vector2(tip_w, 158.0 * scale))})
	return {"board_rect": board, "windows": windows, "regions": regions, "full_bleed": wide,
		"rail_left": rail_left, "rail_right": rail_right,
		"left_plaque_visible": left_visible, "right_plaque_visible": right_visible,
		"left_cap_visible": left_cap, "right_cap_visible": right_cap,
		"left_cap_rect": left_cap_rect, "right_cap_rect": right_cap_rect,
		"plaque_count": int(left_visible) + int(right_visible),
		"left_plaque_rect": left_rect, "right_plaque_rect": right_rect,
		"left_plaque_blocked": plaques and not left_visible,
		"currency_rect": well, "currency_divider_x": left_origin.x + 251.0 * scale,
		"groove_center_y": board.position.y + 70.5 * scale,
		"groove_height": 101.0 * scale, "scale": scale,
		# 판 몸체 밖으로 나온 고리 장식(소스 50px) + 여백 12px. 첫 불꽃은 이 안쪽에서 시작한다.
		"flame_inset": 62.0 * scale}


static func _intersects_hud(plaque: Rect2, rects: Array) -> bool:
	for rect: Rect2 in rects:
		if rect.has_area() and plaque.grow(8.0).intersects(rect):
			return true
	return false


static func draw(canvas: Object, layout: Dictionary, atlas: Texture2D) -> int:
	if atlas == null or layout.is_empty():
		return 0
	for region: Dictionary in layout.regions:
		canvas.draw_texture_rect_region(atlas, region.rect, region.art_source, MODULATE)
	return layout.regions.size()


static func build_cloud_regions(layout: Dictionary, protected_rects: Array[Rect2]) -> Array[Rect2]:
	if layout.is_empty():
		return []
	var key: Array = [layout.board_rect, layout.rail_left, layout.rail_right, layout.left_plaque_visible, layout.right_plaque_visible, protected_rects]
	if key == _cloud_key:
		return _cloud_regions
	_cloud_key = key.duplicate(true)
	_cloud_regions = []
	var scale: float = layout.scale
	var gaps: Array[Vector2] = [Vector2(layout.rail_left + 12.0 * scale, layout.rail_right - 12.0 * scale)]
	var blocked: Array[Rect2] = [layout.board_rect.grow(62.0 * scale),
		layout.left_plaque_rect if layout.left_plaque_visible else layout.left_cap_rect,
		layout.right_plaque_rect if layout.right_plaque_visible else layout.right_cap_rect]
	blocked.append_array(protected_rects)
	for rect: Rect2 in blocked:
		if not rect.has_area():
			continue
		var next: Array[Vector2] = []
		var start := rect.position.x - 20.0 * scale
		var end := rect.end.x + 20.0 * scale
		for gap: Vector2 in gaps:
			if end <= gap.x or start >= gap.y:
				next.append(gap)
			else:
				if start > gap.x:
					next.append(Vector2(gap.x, start))
				if end < gap.y:
					next.append(Vector2(end, gap.y))
		gaps = next
	var nominal_width := 240.0 * scale
	var width := nominal_width * CLOUD_SIZE_RATIO
	var height := width * ART_CLOUD.size.y / ART_CLOUD.size.x
	for gap: Vector2 in gaps:
		var count := mini(4, floori((gap.y - gap.x) / (nominal_width + 80.0 * scale)))
		for index in range(count):
			var center_x := gap.x + (gap.y - gap.x) * float(index + 1) / float(count + 1)
			_cloud_regions.append(Rect2(center_x - width * 0.5, float(layout.groove_center_y) - height * 0.5, width, height))
	return _cloud_regions


static func draw_clouds(canvas: Object, layout: Dictionary, atlas: Texture2D, protected_rects: Array[Rect2]) -> int:
	if atlas == null:
		return 0
	var regions := build_cloud_regions(layout, protected_rects)
	for rect: Rect2 in regions:
		canvas.draw_texture_rect_region(atlas, rect, ART_CLOUD, CLOUD_MODULATE)
	return regions.size()
