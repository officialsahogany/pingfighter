extends RefCounted

# 초식 툴팁 크롬(2026-10-05 재작업). 그림은 Codex imagegen 조각을 한 장 아틀라스로 묶은 것이고
# (원본·누끼·측정: docs/art_candidates/skill_tooltip_chrome_20261005/), 전투 부팅 예열(battle_resources 핵심 텍스처)이
# ProjectResourceLoader 캐시에 올려 둔다. 그리기는 캐시 엿보기만 하므로 _draw 에서 디스크를 읽지 않는다.
# 아틀라스가 아직 없으면(예열 전·헤드리스 시험) draw_* 는 false 를 돌려주고, 호출자가 절차식 판으로 그린다.
#
# 조각 자르기 방식
#   v3    세로 3분할: 윗캡·아랫캡은 폭 맞춤 균일 배율, 가운데만 세로로 늘인다(툴팁 폭은 고정이라 가로는 안 늘어남).
#   h3    가로 3분할: 좌·우 캡은 높이 맞춤 균일 배율, 가운데만 가로로 늘인다("초식" 표지처럼 글자 폭이 언어마다 다름).
#   nine  9분할: 모서리 크기 = 원본 여백 × base_per_src × scale_factor.
#   fit   통째로 dest 에 맞춘다.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const ATLAS_PATH := "res://assets/ui/skill_tooltip/skill_tooltip_chrome_atlas_imagegen_v1.png"

# 사용자 수락 2026-10-05: A 안(절제 — 가는 묵은 금 이중테·작은 매듭·윗변 작은 구름문).
# rect = 아틀라스 안 px. 값은 tools/skill_tooltip/pack_skill_tooltip_chrome_atlas.py 가 쓴 매니페스트
# (assets/ui/skill_tooltip/skill_tooltip_chrome_atlas_imagegen_v1_manifest.json)와 같다.
const PIECES := {
	"frame": {"rect": Rect2(4.0, 4.0, 922.0, 1452.0), "mode": "v3", "top": 103.0, "bottom": 83.0, "rim": 17.0},
	"header_plate": {"rect": Rect2(930.0, 4.0, 860.0, 118.0), "mode": "v3", "top": 29.0, "bottom": 29.0},
	"section_plate": {"rect": Rect2(1478.0, 406.0, 441.0, 109.0), "mode": "nine", "margins": [17.0, 17.0, 17.0, 17.0], "base_per_src": 0.352941},
	"preview_window": {"rect": Rect2(930.0, 406.0, 544.0, 147.0), "mode": "nine", "margins": [32.0, 26.0, 31.0, 26.0], "base_per_src": 0.34375, "content_inset": [25.0, 15.0, 25.0, 15.0]},
	"keycap": {"rect": Rect2(1169.0, 557.0, 118.0, 114.0), "mode": "nine", "margins": [15.0, 14.0, 14.0, 18.0], "base_per_src": 0.333333},
	"seal_plate": {"rect": Rect2(930.0, 557.0, 235.0, 63.0), "mode": "h3", "left": 8.0, "right": 8.0},
	"preview_backdrop": {"rect": Rect2(930.0, 126.0, 760.0, 276.0), "mode": "fit"},
	"icon_qi": {"rect": Rect2(1291.0, 557.0, 33.0, 56.0), "mode": "fit"},
	"icon_cooldown": {"rect": Rect2(1328.0, 557.0, 34.0, 56.0), "mode": "fit"},
}
# 틀 테두리 두께(왼·위·오른·아래, 툴팁 1배 px). 툴팁은 이만큼 바깥으로 커지고 안쪽 배치는 예전과 같다.
# 왼쪽·위는 모서리 매듭(약 20px)을 머리띠 판이 피하는 폭이다.
const FRAME_INSET_BASE := Vector4(16.0, 14.0, 16.0, 14.0)
# 머리띠 판을 글자 자리 밖(틀 여백 쪽)으로 넓히는 폭(툴팁 1배 px). 판 끝 장식이 제목 첫 글자를 덮지 않게 한다.
const HEADER_OUTSET_BASE := 2.0


static func _pieces() -> Dictionary:
	return PIECES


static func get_frame_inset_base() -> Vector4:
	return FRAME_INSET_BASE


static func get_header_outset_base() -> float:
	return HEADER_OUTSET_BASE if is_ready() else 0.0


static func get_prewarm_paths() -> Array[String]:
	var paths: Array[String] = []
	if not _pieces().is_empty():
		paths.append(ATLAS_PATH)
	return paths


static func get_texture() -> Texture2D:
	if _pieces().is_empty():
		return null
	return ProjectResourceLoader.get_cached_texture(ATLAS_PATH)


static func is_ready() -> bool:
	return get_texture() != null


static func has_piece(piece_id: String) -> bool:
	return _pieces().has(piece_id)


# dest 에 조각을 그린다. scale_factor 는 툴팁 배율(nine 의 모서리 크기에만 쓴다). 그렸으면 true.
static func draw_piece(canvas: CanvasItem, piece_id: String, dest: Rect2, scale_factor: float = 1.0, modulate: Color = Color.WHITE) -> bool:
	if canvas == null or dest.size.x <= 0.0 or dest.size.y <= 0.0:
		return false
	var texture := get_texture()
	var pieces := _pieces()
	if texture == null or not pieces.has(piece_id):
		return false
	var piece: Dictionary = pieces[piece_id]
	var source: Rect2 = piece.get("rect", Rect2())
	if source.size.x <= 0.0 or source.size.y <= 0.0:
		return false
	match str(piece.get("mode", "fit")):
		"v3":
			_draw_v3(canvas, texture, source, float(piece.get("top", 0.0)), float(piece.get("bottom", 0.0)), dest, modulate)
		"h3":
			_draw_h3(canvas, texture, source, float(piece.get("left", 0.0)), float(piece.get("right", 0.0)), dest, modulate)
		"nine":
			var margins: Array = piece.get("margins", [0.0, 0.0, 0.0, 0.0])
			var k: float = float(piece.get("base_per_src", 1.0)) * maxf(0.01, scale_factor)
			_draw_nine(canvas, texture, source, margins, k, dest, modulate)
		_:
			canvas.draw_texture_rect_region(texture, dest, source, modulate)
	return true


# 조각 안쪽의 글자·내용 자리(dest 기준). 매니페스트의 content_inset(원본 px)을 v3/h3 는 균일 배율로, nine 은 k 로 바꾼다.
static func get_content_rect(piece_id: String, dest: Rect2, scale_factor: float = 1.0) -> Rect2:
	var pieces := _pieces()
	if not pieces.has(piece_id):
		return dest
	var piece: Dictionary = pieces[piece_id]
	var source: Rect2 = piece.get("rect", Rect2())
	var inset: Array = piece.get("content_inset", [0.0, 0.0, 0.0, 0.0])
	var k := 1.0
	match str(piece.get("mode", "fit")):
		"v3":
			k = dest.size.x / maxf(1.0, source.size.x)
		"h3":
			k = dest.size.y / maxf(1.0, source.size.y)
		"nine":
			k = float(piece.get("base_per_src", 1.0)) * maxf(0.01, scale_factor)
		_:
			k = dest.size.x / maxf(1.0, source.size.x)
	return Rect2(
		dest.position + Vector2(float(inset[0]), float(inset[1])) * k,
		dest.size - Vector2(float(inset[0]) + float(inset[2]), float(inset[1]) + float(inset[3])) * k
	)


static func _draw_v3(canvas: CanvasItem, texture: Texture2D, source: Rect2, top: float, bottom: float, dest: Rect2, modulate: Color) -> void:
	var k: float = dest.size.x / source.size.x
	var top_h: float = top * k
	var bottom_h: float = bottom * k
	var shrink := 1.0
	if top_h + bottom_h > dest.size.y:
		shrink = dest.size.y / maxf(1.0, top_h + bottom_h)
	top_h *= shrink
	bottom_h *= shrink
	var mid_h: float = maxf(0.0, dest.size.y - top_h - bottom_h)
	var src_mid_h: float = maxf(0.0, source.size.y - top - bottom)
	canvas.draw_texture_rect_region(texture, Rect2(dest.position, Vector2(dest.size.x, top_h)), Rect2(source.position, Vector2(source.size.x, top)), modulate)
	if mid_h > 0.0 and src_mid_h > 0.0:
		canvas.draw_texture_rect_region(
			texture,
			Rect2(dest.position + Vector2(0.0, top_h), Vector2(dest.size.x, mid_h)),
			Rect2(source.position + Vector2(0.0, top), Vector2(source.size.x, src_mid_h)),
			modulate
		)
	canvas.draw_texture_rect_region(
		texture,
		Rect2(Vector2(dest.position.x, dest.end.y - bottom_h), Vector2(dest.size.x, bottom_h)),
		Rect2(Vector2(source.position.x, source.end.y - bottom), Vector2(source.size.x, bottom)),
		modulate
	)


static func _draw_h3(canvas: CanvasItem, texture: Texture2D, source: Rect2, left: float, right: float, dest: Rect2, modulate: Color) -> void:
	var k: float = dest.size.y / source.size.y
	var left_w: float = left * k
	var right_w: float = right * k
	var shrink := 1.0
	if left_w + right_w > dest.size.x:
		shrink = dest.size.x / maxf(1.0, left_w + right_w)
	left_w *= shrink
	right_w *= shrink
	var mid_w: float = maxf(0.0, dest.size.x - left_w - right_w)
	var src_mid_w: float = maxf(0.0, source.size.x - left - right)
	canvas.draw_texture_rect_region(texture, Rect2(dest.position, Vector2(left_w, dest.size.y)), Rect2(source.position, Vector2(left, source.size.y)), modulate)
	if mid_w > 0.0 and src_mid_w > 0.0:
		canvas.draw_texture_rect_region(
			texture,
			Rect2(dest.position + Vector2(left_w, 0.0), Vector2(mid_w, dest.size.y)),
			Rect2(source.position + Vector2(left, 0.0), Vector2(src_mid_w, source.size.y)),
			modulate
		)
	canvas.draw_texture_rect_region(
		texture,
		Rect2(Vector2(dest.end.x - right_w, dest.position.y), Vector2(right_w, dest.size.y)),
		Rect2(Vector2(source.end.x - right, source.position.y), Vector2(right, source.size.y)),
		modulate
	)


static func _draw_nine(canvas: CanvasItem, texture: Texture2D, source: Rect2, margins: Array, k: float, dest: Rect2, modulate: Color) -> void:
	var src_l: float = float(margins[0])
	var src_t: float = float(margins[1])
	var src_r: float = float(margins[2])
	var src_b: float = float(margins[3])
	var dl: float = src_l * k
	var dt: float = src_t * k
	var dr: float = src_r * k
	var db: float = src_b * k
	var fit_x := minf(1.0, dest.size.x / maxf(1.0, dl + dr))
	var fit_y := minf(1.0, dest.size.y / maxf(1.0, dt + db))
	dl *= fit_x
	dr *= fit_x
	dt *= fit_y
	db *= fit_y
	var xs_src := [source.position.x, source.position.x + src_l, source.end.x - src_r, source.end.x]
	var ys_src := [source.position.y, source.position.y + src_t, source.end.y - src_b, source.end.y]
	var xs_dst := [dest.position.x, dest.position.x + dl, dest.end.x - dr, dest.end.x]
	var ys_dst := [dest.position.y, dest.position.y + dt, dest.end.y - db, dest.end.y]
	for row in range(3):
		for col in range(3):
			var s := Rect2(Vector2(xs_src[col], ys_src[row]), Vector2(xs_src[col + 1] - xs_src[col], ys_src[row + 1] - ys_src[row]))
			var d := Rect2(Vector2(xs_dst[col], ys_dst[row]), Vector2(xs_dst[col + 1] - xs_dst[col], ys_dst[row + 1] - ys_dst[row]))
			if s.size.x <= 0.0 or s.size.y <= 0.0 or d.size.x <= 0.0 or d.size.y <= 0.0:
				continue
			canvas.draw_texture_rect_region(texture, d, s, modulate)
