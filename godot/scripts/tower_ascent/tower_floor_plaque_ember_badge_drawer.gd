extends RefCounted

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const LABELS := ["", "+1", "+2", "+3", "+4"]
const INK := Color(0.16, 0.12, 0.08)
# 피드백28 C3~C5(2026-09-18): 배지(불씨 + "+N")는 팻말 나무 안쪽에, 글자는 한지색 + 먹 그림자.
const PAPER := Color("f1dfb8")
const SHADOW := Color(0.19, 0.15, 0.12)
# 팻말 오른쪽 장식 마감(캡) 폭만큼 안쪽에서 배지를 끝낸다(왼쪽 층 숫자 열의 0.75h 와 짝).
const RIGHT_CAP_RATIO := 0.9
const EMPTY_PREVIEW := {}


# 배지 문구: 일반 층은 "+N"(1~4). 최대치 +1 층(피드백26-8/9)은 "MAX+1"(전량 회복은 배지로 세지 않는다).
static func badge_label(preview: Dictionary) -> String:
	if int(preview.get("max_bonus", 0)) > 0:
		return "MAX+%d" % int(preview.get("max_bonus", 0))
	return LABELS[clampi(int(preview.get("amount", 2)), 1, 4)]


# 배지 문구 폭: 실측 문자열 폭 + 0.3em 여백, 옛 "+N" 폭(2.1em) 이상.
static func badge_label_width(font: Font, label: String, font_size: int) -> float:
	var measured: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x if font != null else 0.0
	return maxf(float(font_size) * 2.1, measured + float(font_size) * 0.3)


static func draw(canvas: CanvasItem, plaque: Rect2, clip: Rect2, floor_number: int, model: Dictionary, receipt: Dictionary) -> void:
	var preview: Dictionary = model.get("floor_ember_preview", EMPTY_PREVIEW)
	if preview.is_empty() or floor_number != int(preview.get("floor", 0)):
		return
	var height := plaque.size.y * 0.78
	var font_size := maxi(10, int(round(maxi(12, int(round(plaque.size.y * 0.42))) * 0.9)))
	var label := badge_label(preview)
	# 코덱스 리뷰(c5854949d): "MAX+1" 은 옛 "+N" 폭(2.1em)에 잘려 "MA" 만 보였다 → 문자열 실측 폭 + 여백.
	var number_width := badge_label_width(ThemeDB.fallback_font, label, font_size)
	# C3: 불씨는 팻말 세로 안쪽에 정중앙(위로 삐져나가지 않는다). C4: 배지 묶음은 오른쪽 캡 안쪽에서 끝난다.
	var flame_rect := Rect2(plaque.end.x - plaque.size.y * RIGHT_CAP_RATIO - number_width - height * 0.7,
		plaque.position.y + (plaque.size.y - height) * 0.5, height * 0.7, height)
	var visible := flame_rect.intersection(clip)
	var text_rect := Rect2(flame_rect.end.x, plaque.position.y + plaque.size.y * 0.08, number_width, plaque.size.y * 0.65)
	if not visible.has_area() or not clip.encloses(text_rect):
		return
	var texture := Pieces.get_texture(Pieces.PIECE_HUD_FLAME_BLUE)
	if texture == null:
		texture = Pieces.get_texture(Pieces.PIECE_FLAME)
	if texture == null:
		return
	var time_sec := float(model.get("floor_reveal_visual", EMPTY_PREVIEW).get("drift_time_sec", 0.0))
	var alpha := 0.925 + 0.075 * sin(TAU * time_sec / 2.4)
	var uv := Pieces.flame_frame_uv(0)
	var source := Rect2((visible.position - flame_rect.position) / flame_rect.size * uv.size + uv.position,
		visible.size / flame_rect.size * uv.size)
	source.position *= texture.get_size()
	source.size *= texture.get_size()
	canvas.draw_texture_rect_region(texture, visible, source, Color(1, 1, 1, alpha))
	# C5: "+N" 도 한지색 + 먹 그림자.
	canvas.draw_string(ThemeDB.fallback_font, Vector2(text_rect.position.x + 1.0, plaque.get_center().y + font_size * 0.34 + 1.0),
		label, HORIZONTAL_ALIGNMENT_CENTER, number_width, font_size, Color(SHADOW, alpha))
	canvas.draw_string(ThemeDB.fallback_font, Vector2(text_rect.position.x, plaque.get_center().y + font_size * 0.34),
		label, HORIZONTAL_ALIGNMENT_CENTER, number_width, font_size, Color(PAPER, alpha))
	receipt.floor = floor_number
	receipt.center = flame_rect.get_center()
	receipt.plaque_rect = plaque
	receipt.flame_rect = flame_rect
	receipt.text_rect = text_rect


static func resolve_origin(renderer: Object, floor_number: int) -> Vector2:
	var receipt: Dictionary = renderer.last_floor_ember_badge_anchor
	if int(receipt.floor) == floor_number:
		return receipt.center
	var model: Dictionary = renderer.get("_last_fullscreen_model")
	for band: Dictionary in model.get("floor_bands", []):
		if int(band.get("floor", 0)) != floor_number:
			continue
		var rect: Rect2 = band.get("rect", Rect2())
		var world: Rect2 = renderer.build_floor_plaque_target_rect(Vector2(rect.get_center().x, float(band.get("y", rect.get_center().y))), float(model.get("map_scale", 1.0)))
		var plaque: Rect2 = renderer._camera_world_rect_to_screen(model.get("camera", {}), world)
		return Vector2(plaque.end.x, plaque.get_center().y)
	return Vector2.ZERO
