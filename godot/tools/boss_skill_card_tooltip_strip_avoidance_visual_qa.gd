extends SceneTree

# 보스 스킬카드 툴팁 × 좌측 보유 무공 스트립 가림 Vulkan 픽셀 QA
# (2026-09-13 사용자 지적: 넓은 레터박스에서 카드 호버 툴팁이 스트립에 가려졌다).
#
# 배틀 패스 순서는 보스 카드 HUD(툴팁 포함) → 퍽 스트립이므로 스트립이 툴팁 위에
# 칠해진다. 이 QA 는 같은 순서로 공용 스펙 툴팁을 그린 뒤 실제 스트립 레이아웃
# 사각을 불투명 마젠타로 덮고, 툴팁 사각 안에 마젠타가 남는지 픽셀로 센다.
#  - before: avoid_rect 없음(옛 배치) → 툴팁이 스트립 아래 깔려 마젠타가 보인다(RED 관측).
#  - after : avoid_rect=스트립 → 툴팁 사각 안에 마젠타 0 이어야 한다.
# windowed(Vulkan) 전용. 캡처는 SubViewport 오프스크린이라 창 크기와 무관하다.

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const PerkStrip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/boss_skill_card_tooltip_strip_avoidance"
const OUTPUT_NAME := "tooltip_strip_avoidance_before_after_vulkan.png"
# 사용자 스크린샷 기하(넓은 데스크톱 레터박스): 게임 높이 1440 → HUD 배율 1.92,
# 좌측 필러 840. 카드는 트레이 안쪽 카드 rect(스트립과 카드 사이가 툴팁 폭보다 좁다).
const VIEW_SIZE := Vector2(3140.0, 1440.0)
const GAME_OFFSET := Vector2(840.0, 0.0)
const GAME_SIZE := Vector2(1460.0, 1440.0)
const CARD_RECT := Rect2(Vector2(300.0, 500.0), Vector2(380.0, 120.0))
const STRIP_ENTRY_COUNT := 6
const STRIP_COVER := Color(1.0, 0.0, 1.0, 1.0)
const PANEL_SCALE := 0.5

var _failures: Array[String] = []


class ScenarioCanvas:
	extends Node2D

	var avoid_rect := Rect2()
	var strip_rect := Rect2()
	var skill: Dictionary = {}
	var tooltip_info: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.05, 0.06, 0.09, 1.0))
		draw_line(Vector2(GAME_OFFSET.x, 0.0), Vector2(GAME_OFFSET.x, VIEW_SIZE.y), Color(0.3, 0.8, 0.3, 0.8), 2.0)
		draw_rect(CARD_RECT, Color(0.35, 0.28, 0.16, 1.0))
		draw_rect(CARD_RECT, Color(0.9, 0.8, 0.5, 1.0), false, 2.0)
		# 배틀 패스 1: 보스 카드 HUD 툴팁(생산 경로 = 공용 스펙).
		BossSkillCardHudSpec.draw_skill_tooltip(
			self, skill, CARD_RECT, VIEW_SIZE, GAME_OFFSET.x, tooltip_info,
			BossSkillCardHudSpec.get_scale_factor(GAME_OFFSET.x),
			{"background_color": Color(0.055, 0.045, 0.035, 0.94), "inner_color": Color(0.15, 0.11, 0.07, 0.54)},
			avoid_rect
		)
		# 배틀 패스 2: 퍽 스트립이 그 위에 칠해진다(불투명 마젠타로 대체).
		draw_rect(strip_rect, STRIP_COVER)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var strip_layout: Dictionary = PerkStrip.new().get_strip_layout(STRIP_ENTRY_COUNT, GAME_OFFSET, GAME_SIZE)
	_expect(bool(strip_layout.get("visible", false)), "fixture: perk strip must be visible in the wide letterbox")
	var strip_renderer := PerkStrip.new()
	var strip_rect: Rect2 = strip_renderer.get_strip_entry_rect(strip_layout, 0).merge(
		strip_renderer.get_strip_entry_rect(strip_layout, STRIP_ENTRY_COUNT - 1))
	print("[BossSkillCardTooltipStripQA] strip_rect=%s card_rect=%s" % [strip_rect, CARD_RECT])

	var skill := {"id": "ure_lightning", "status": "charging", "progress": 0.10, "color": Color(0.55, 0.75, 1.0, 1.0)}
	var tooltip_info := {
		"name": "낙뢰",
		"trigger": "자동발동",
		"cooldown": "쿨타임 14초",
		"description": "세 곳에 차례로 번개가 떨어집니다. 맞으면 잠시 감전됩니다.",
	}

	var before: Image = await _capture(Rect2(), strip_rect, skill, tooltip_info)
	var after: Image = await _capture(strip_rect, strip_rect, skill, tooltip_info)

	# before: 옛 자리(회피 없음)는 스펙 헬퍼로 재구성(높이는 최소 높이 = 실제 툴팁의 부분집합).
	var scale_factor: float = BossSkillCardHudSpec.get_scale_factor(GAME_OFFSET.x)
	var tooltip_scale: float = BossSkillCardHudSpec.get_tooltip_scale(scale_factor)
	var gap: float = maxf(4.0, round(BossSkillCardHudSpec.TOOLTIP_GAP_BASE * tooltip_scale))
	var legacy_width: float = BossSkillCardHudSpec.resolve_tooltip_width(CARD_RECT, tooltip_scale, gap)
	var probe_height: float = 58.0 * tooltip_scale
	var legacy_pos: Vector2 = BossSkillCardHudSpec.resolve_tooltip_position(CARD_RECT, VIEW_SIZE, GAME_OFFSET.x, legacy_width, probe_height, gap)
	var legacy_rect := Rect2(legacy_pos, Vector2(legacy_width, probe_height))
	# after: 레이아웃 내부값에 기대지 않고 픽셀에서 툴팁 경계 상자를 찾는다(필러 안,
	# 카드·스트립·바탕이 아닌 픽셀). 스트립이 덮은 픽셀은 마젠타라 상자에 안 들어온다.
	var after_rect: Rect2 = _find_tooltip_bounds(after, Rect2(Vector2.ZERO, Vector2(GAME_OFFSET.x - 4.0, VIEW_SIZE.y)))
	print("[BossSkillCardTooltipStripQA] legacy_rect=%s after_bounds=%s" % [legacy_rect, after_rect])

	_expect(legacy_rect.intersects(strip_rect), "fixture must reproduce the defect: legacy tooltip slot overlaps the strip")
	var before_covered := _count_color(before, legacy_rect, STRIP_COVER)
	var before_painted := _count_tooltip_pixels(before, legacy_rect)
	var after_painted := _count_tooltip_pixels(after, after_rect)
	var after_covered := _count_color(after, after_rect, STRIP_COVER)
	print("[BossSkillCardTooltipStripQA] BEFORE_COVERED=%d AFTER_COVERED=%d BEFORE_PAINTED=%d AFTER_PAINTED=%d VULKAN=true" % [before_covered, after_covered, before_painted, after_painted])
	_expect(before_covered > 500, "before-leg must observe the strip covering the legacy tooltip slot (non-vacuous RED observation)")
	_expect(after_rect.has_area(), "after-leg must paint a tooltip somewhere on the pillar")
	_expect(after_covered == 0, "after-leg tooltip must not be covered by the perk strip")
	_expect(not after_rect.intersects(strip_rect), "after-leg tooltip bounds must not intersect the strip rect")
	_expect(after_painted > 500, "after-leg must actually paint the tooltip panel")
	_expect(after_rect.end.x <= CARD_RECT.position.x, "after-leg tooltip should stay on the pillar side, left of the card")
	# 이 픽스처의 설명은 축소 폭에서 2줄 캡을 넘치므로 폭을 유지하고 스트립 아래로 피해야 한다.
	_expect(after_rect.size.x >= legacy_width - 2.0, "after-leg keeps the full tooltip width instead of truncating the description")
	_expect(after_rect.position.y >= strip_rect.end.y, "after-leg dodges below the strip's vertical span")

	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create tooltip strip avoidance capture directory")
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
		_expect(comparison.save_png(output_path) == OK, "before/after tooltip strip avoidance capture must save")
		print("[BossSkillCardTooltipStripQA] evidence=%s" % output_path)

	if _failures.is_empty():
		print("boss_skill_card_tooltip_strip_avoidance_visual_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _capture(avoid_rect: Rect2, strip_rect: Rect2, skill: Dictionary, tooltip_info: Dictionary) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := ScenarioCanvas.new()
	canvas.avoid_rect = avoid_rect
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


# 영역 안에서 바탕·마젠타·카드가 아닌 픽셀의 경계 상자(툴팁 패널). 없으면 빈 Rect2.
func _find_tooltip_bounds(image: Image, region: Rect2) -> Rect2:
	var backdrop := Color(0.05, 0.06, 0.09, 1.0)
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	var x0 := maxi(0, int(floor(region.position.x)))
	var y0 := maxi(0, int(floor(region.position.y)))
	var x1 := mini(image.get_width(), int(ceil(region.end.x)))
	var y1 := mini(image.get_height(), int(ceil(region.end.y)))
	for y in range(y0, y1):
		for x in range(x0, x1):
			if CARD_RECT.grow(3.0).has_point(Vector2(x, y)):
				continue
			var pixel := image.get_pixel(x, y)
			var is_backdrop := absf(pixel.r - backdrop.r) < 0.02 and absf(pixel.g - backdrop.g) < 0.02 and absf(pixel.b - backdrop.b) < 0.02
			var is_cover := absf(pixel.r - STRIP_COVER.r) < 0.05 and absf(pixel.g - STRIP_COVER.g) < 0.05 and absf(pixel.b - STRIP_COVER.b) < 0.05
			if is_backdrop or is_cover:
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
			var pixel := image.get_pixel(x, y)
			if absf(pixel.r - color.r) < 0.05 and absf(pixel.g - color.g) < 0.05 and absf(pixel.b - color.b) < 0.05:
				count += 1
	return count


# 툴팁 패널 픽셀: 배경(0.05 계열 어두운 갈색)도 캔버스 바탕(0.05,0.06,0.09 남색)과
# 다르고, 테두리/글자는 밝다. 바탕색과 마젠타가 아닌 픽셀을 센다.
func _count_tooltip_pixels(image: Image, rect: Rect2) -> int:
	var count := 0
	var backdrop := Color(0.05, 0.06, 0.09, 1.0)
	var x0 := maxi(0, int(floor(rect.position.x)))
	var y0 := maxi(0, int(floor(rect.position.y)))
	var x1 := mini(image.get_width(), int(ceil(rect.end.x)))
	var y1 := mini(image.get_height(), int(ceil(rect.end.y)))
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel := image.get_pixel(x, y)
			var is_backdrop := absf(pixel.r - backdrop.r) < 0.02 and absf(pixel.g - backdrop.g) < 0.02 and absf(pixel.b - backdrop.b) < 0.02
			var is_cover := absf(pixel.r - STRIP_COVER.r) < 0.05 and absf(pixel.g - STRIP_COVER.g) < 0.05 and absf(pixel.b - STRIP_COVER.b) < 0.05
			if not is_backdrop and not is_cover:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
