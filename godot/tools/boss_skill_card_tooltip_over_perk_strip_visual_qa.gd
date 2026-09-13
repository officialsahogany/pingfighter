extends SceneTree

# 보스 스킬카드 툴팁 × 좌측 보유 무공 스트립 그리기 순서 Vulkan 픽셀 QA
# (2026-09-13 사용자 지적: 넓은 레터박스에서 카드 호버 툴팁이 스트립에 가려졌다.
#  사용자 결정: 자리는 기존(카드 옆) 그대로, 스트립 위에 보이게).
#
# 배틀 씬 패스 순서는 보스 카드 HUD(툴팁 포함) → 퍽 스트립. 생산 경로와 같은 순서로
# 공용 스펙 툴팁을 그리고 실제 스트립 레이아웃 사각을 불투명 마젠타로 덮는다.
#  - before: 지연 창 없음(옛 동작) → 툴팁이 스트립 아래 깔려 툴팁 사각 안에 마젠타가 보인다.
#  - after : begin → 툴팁(미룸) → 스트립 → flush → 같은 자리에서 툴팁이 스트립 위에 보인다.
# windowed(Vulkan) 전용. 캡처는 SubViewport 오프스크린이라 창 크기와 무관하다.

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const PerkStrip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/boss_skill_card_tooltip_over_perk_strip"
const OUTPUT_NAME := "tooltip_over_perk_strip_before_after_vulkan.png"
# 사용자 스크린샷 기하(넓은 데스크톱 레터박스): 게임 높이 1440 → HUD 배율 1.92,
# 좌측 필러 840. 카드 왼쪽 기본 자리가 스트립 x 범위와 겹치는 카드 rect.
const VIEW_SIZE := Vector2(3140.0, 1440.0)
const GAME_OFFSET := Vector2(840.0, 0.0)
const GAME_SIZE := Vector2(1460.0, 1440.0)
const CARD_RECT := Rect2(Vector2(300.0, 500.0), Vector2(380.0, 120.0))
const STRIP_ENTRY_COUNT := 6
const STRIP_COVER := Color(1.0, 0.0, 1.0, 1.0)
const BACKDROP := Color(0.05, 0.06, 0.09, 1.0)
const PANEL_SCALE := 0.5

var _failures: Array[String] = []


class ScenarioCanvas:
	extends Node2D

	var deferred := false
	var strip_rect := Rect2()
	var skill: Dictionary = {}
	var tooltip_info: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), BACKDROP)
		draw_line(Vector2(GAME_OFFSET.x, 0.0), Vector2(GAME_OFFSET.x, VIEW_SIZE.y), Color(0.3, 0.8, 0.3, 0.8), 2.0)
		draw_rect(CARD_RECT, Color(0.35, 0.28, 0.16, 1.0))
		draw_rect(CARD_RECT, Color(0.9, 0.8, 0.5, 1.0), false, 2.0)
		if deferred:
			BossSkillCardHudSpec.begin_tooltip_deferral()
		# 배틀 패스 1: 보스 카드 HUD 툴팁(생산 경로 = 공용 스펙; 창이 열려 있으면 미뤄진다).
		BossSkillCardHudSpec.draw_skill_tooltip(
			self, skill, CARD_RECT, VIEW_SIZE, GAME_OFFSET.x, tooltip_info,
			BossSkillCardHudSpec.get_scale_factor(GAME_OFFSET.x),
			{"background_color": Color(0.055, 0.045, 0.035, 0.94), "inner_color": Color(0.15, 0.11, 0.07, 0.54)}
		)
		# 배틀 패스 2: 퍽 스트립이 그 위에 칠해진다(불투명 마젠타로 대체).
		draw_rect(strip_rect, STRIP_COVER)
		if deferred:
			BossSkillCardHudSpec.flush_deferred_tooltip(self)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var strip_renderer := PerkStrip.new()
	var strip_layout: Dictionary = strip_renderer.get_strip_layout(STRIP_ENTRY_COUNT, GAME_OFFSET, GAME_SIZE)
	_expect(bool(strip_layout.get("visible", false)), "fixture: perk strip must be visible in the wide letterbox")
	var strip_rect: Rect2 = strip_renderer.get_strip_entry_rect(strip_layout, 0).merge(
		strip_renderer.get_strip_entry_rect(strip_layout, STRIP_ENTRY_COUNT - 1))
	print("[BossSkillCardTooltipOverStripQA] strip_rect=%s card_rect=%s" % [strip_rect, CARD_RECT])

	var skill := {"id": "ure_lightning", "status": "charging", "progress": 0.10, "color": Color(0.55, 0.75, 1.0, 1.0)}
	var tooltip_info := {
		"name": "낙뢰",
		"trigger": "자동발동",
		"cooldown": "쿨타임 14초",
		"description": "세 곳에 차례로 번개가 떨어집니다. 맞으면 잠시 감전됩니다.",
	}

	var before: Image = await _capture(false, strip_rect, skill, tooltip_info)
	var after: Image = await _capture(true, strip_rect, skill, tooltip_info)

	# 카드 옆 기본 자리(스펙과 같은 식: 폭 168*배율, 틈 8*배율, 세로 중앙). 높이는 최소
	# 높이만 써서 실제 툴팁의 부분집합을 조사한다.
	var tooltip_scale: float = BossSkillCardHudSpec.get_tooltip_scale(BossSkillCardHudSpec.get_scale_factor(GAME_OFFSET.x))
	var gap: float = maxf(4.0, round(BossSkillCardHudSpec.TOOLTIP_GAP_BASE * tooltip_scale))
	var width: float = BossSkillCardHudSpec.TOOLTIP_WIDTH_BASE * tooltip_scale
	var probe_height: float = 58.0 * tooltip_scale
	var slot := Rect2(
		Vector2(CARD_RECT.position.x - width - gap, CARD_RECT.position.y + CARD_RECT.size.y * 0.5 - probe_height * 0.5),
		Vector2(width, probe_height)
	)
	_expect(slot.intersects(strip_rect), "fixture must reproduce the defect: the card-side tooltip slot overlaps the strip")

	var before_covered := _count_color(before, slot, STRIP_COVER)
	var after_covered := _count_color(after, slot, STRIP_COVER)
	var before_painted := _count_tooltip_pixels(before, slot)
	var after_painted := _count_tooltip_pixels(after, slot)
	var after_bounds: Rect2 = _find_tooltip_bounds(after, Rect2(Vector2.ZERO, Vector2(GAME_OFFSET.x - 4.0, VIEW_SIZE.y)))
	print("[BossSkillCardTooltipOverStripQA] slot=%s after_bounds=%s" % [slot, after_bounds])
	print("[BossSkillCardTooltipOverStripQA] BEFORE_COVERED=%d AFTER_COVERED=%d BEFORE_PAINTED=%d AFTER_PAINTED=%d VULKAN=true" % [before_covered, after_covered, before_painted, after_painted])
	_expect(before_covered > 500, "before-leg must observe the strip covering the card-side tooltip slot (non-vacuous RED observation)")
	_expect(after_covered == 0, "after-leg: no strip pixel may remain inside the tooltip slot (tooltip drawn on top)")
	_expect(after_painted > before_painted, "after-leg paints more tooltip pixels in the same slot than the covered before-leg")
	_expect(after_painted > 500, "after-leg must actually paint the tooltip panel in its card-side slot")
	_expect(after_bounds.has_area() and absf(after_bounds.position.x - slot.position.x) <= 2.0, "after-leg tooltip must stay at the card-side slot (not repositioned)")
	_expect(after_bounds.intersects(strip_rect), "after-leg tooltip visibly overlaps the strip area, i.e. it is drawn over the strip")
	_expect(after_bounds.end.x <= CARD_RECT.position.x, "after-leg tooltip stays left of the card")

	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create tooltip-over-strip capture directory")
	else:
		var crop := Rect2i(0, 0, int(GAME_OFFSET.x) + 40, int(VIEW_SIZE.y))
		var before_crop := before.get_region(crop)
		var after_crop := after.get_region(crop)
		var panel_size := Vector2i(int(crop.size.x * PANEL_SCALE), int(crop.size.y * PANEL_SCALE))
		before_crop.resize(panel_size.x, panel_size.y, Image.INTERPOLATE_BILINEAR)
		after_crop.resize(panel_size.x, panel_size.y, Image.INTERPOLATE_BILINEAR)
		var comparison := Image.create(panel_size.x * 2 + 16, panel_size.y, false, Image.FORMAT_RGBA8)
		comparison.fill(Color("110e0c"))
		comparison.blit_rect(before_crop, Rect2i(Vector2i.ZERO, panel_size), Vector2i.ZERO)
		comparison.blit_rect(after_crop, Rect2i(Vector2i.ZERO, panel_size), Vector2i(panel_size.x + 16, 0))
		var output_path := output_dir.path_join(OUTPUT_NAME)
		_expect(comparison.save_png(output_path) == OK, "before/after tooltip-over-strip capture must save")
		print("[BossSkillCardTooltipOverStripQA] evidence=%s" % output_path)

	if _failures.is_empty():
		print("boss_skill_card_tooltip_over_perk_strip_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _capture(deferred: bool, strip_rect: Rect2, skill: Dictionary, tooltip_info: Dictionary) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := ScenarioCanvas.new()
	canvas.deferred = deferred
	canvas.strip_rect = strip_rect
	canvas.skill = skill
	canvas.tooltip_info = tooltip_info
	viewport.add_child(canvas)
	root.add_child(viewport)
	await process_frame
	canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	root.remove_child(viewport)
	viewport.queue_free()
	return image


func _is_color(pixel: Color, color: Color, epsilon: float) -> bool:
	return absf(pixel.r - color.r) < epsilon and absf(pixel.g - color.g) < epsilon and absf(pixel.b - color.b) < epsilon


# 영역 안에서 바탕·마젠타·카드가 아닌 픽셀의 경계 상자(툴팁 패널). 없으면 빈 Rect2.
func _find_tooltip_bounds(image: Image, region: Rect2) -> Rect2:
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	var x0 := maxi(0, int(floor(region.position.x)))
	var y0 := maxi(0, int(floor(region.position.y)))
	var x1 := mini(image.get_width(), int(ceil(region.end.x)))
	var y1 := mini(image.get_height(), int(ceil(region.end.y)))
	var card_zone := CARD_RECT.grow(3.0)
	for y in range(y0, y1):
		for x in range(x0, x1):
			if card_zone.has_point(Vector2(x, y)):
				continue
			var pixel := image.get_pixel(x, y)
			if _is_color(pixel, BACKDROP, 0.02) or _is_color(pixel, STRIP_COVER, 0.05):
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2()
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x + 1, max_y - min_y + 1))


func _count_color(image: Image, rect: Rect2, color: Color) -> int:
	var count := 0
	var x0 := maxi(0, int(floor(rect.position.x)))
	var y0 := maxi(0, int(floor(rect.position.y)))
	var x1 := mini(image.get_width(), int(ceil(rect.end.x)))
	var y1 := mini(image.get_height(), int(ceil(rect.end.y)))
	for y in range(y0, y1):
		for x in range(x0, x1):
			if _is_color(image.get_pixel(x, y), color, 0.05):
				count += 1
	return count


# 툴팁 패널 픽셀: 바탕(남색)도 마젠타도 아닌 픽셀.
func _count_tooltip_pixels(image: Image, rect: Rect2) -> int:
	var count := 0
	var x0 := maxi(0, int(floor(rect.position.x)))
	var y0 := maxi(0, int(floor(rect.position.y)))
	var x1 := mini(image.get_width(), int(ceil(rect.end.x)))
	var y1 := mini(image.get_height(), int(ceil(rect.end.y)))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel := image.get_pixel(x, y)
			if not _is_color(pixel, BACKDROP, 0.02) and not _is_color(pixel, STRIP_COVER, 0.05):
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
