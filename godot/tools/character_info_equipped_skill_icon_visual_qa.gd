extends SceneTree

# 캐릭터 정보창 장착 초식 칸 픽셀 QA. 혈영참(dark_blade)·화랑비천각(core_flip)이 초식을 장착한 뒤에도
# 비급 책 표지와 파란 "+" 획득 표식으로 그려지던 결함(사용자 2026-10-04)의 실창 확인. 반드시 --headless 없이:
#   ./tools/run_character_info_equipped_skill_icon_visual_qa.ps1
# 같은 실 정보창 draw() 를 두 번 찍는다. before = 수정 전 경로(장착 칸이 무공 이름공간 draw_icon 으로 그림),
# after = 현재 렌더러. 판정: before 에서 두 칸에 표식이 있고, after 에서 두 칸의 표식이 0 이며 그림이 바뀌고,
# 나머지 세 칸은 두 장이 픽셀 단위로 같다.

const CharacterInfoOverlay := preload("res://scripts/hud/character_info_overlay.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const ActiveItemHudVisuals := preload("res://scripts/hud/active_item_hud_visuals.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const VIEW_SIZE := Vector2(1456.0, 1090.0)
const OUT_ROOT := "C:/Users/woduq/bosspong_backups/qa_evidence"
const EQUIPPED := ["shadow_step", "marshal_kick", "blade_rush", "dark_blade", "core_flip"]
const SHARED_MANUAL_SKILL_IDS := ["dark_blade", "core_flip"]
const MIN_BEFORE_BADGE_PIXELS := 30
const MIN_CHANGED_ICON_PIXELS := 200

var _summary_lines: Array[String] = []
var _out_dir := ""


class LegacyRouteRenderer:
	extends "res://scripts/hud/runtime_perk_icon_renderer.gd"

	# 수정 전 정보창 경로: 장착 초식 칸이 무공 이름공간(draw_icon)으로 그렸다.
	func draw_skill_icon(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0, active: bool = true, tint: Color = Color.WHITE) -> bool:
		return draw_icon(canvas, skill_id, rect, alpha, active, tint)


class PermissiveOwner:
	extends RefCounted

	var fields: Dictionary = {}

	func _init(initial: Dictionary) -> void:
		fields = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return fields.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		fields[str(property)] = value
		return true

	func queue_redraw() -> void:
		pass


class RegistryStub:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)


class OverlayCanvas:
	extends Node2D

	var overlay: Object
	var owner_ref: Object
	var registry_ref: Object
	var view_size := Vector2(1456.0, 1090.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.07, 0.09, 0.14))
		if overlay != null:
			overlay.draw(self, owner_ref, registry_ref, view_size)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("character_info_equipped_skill_icon_visual_qa must run WITHOUT --headless")
		quit(1)
		return
	LanguageSettings.set_test_locale_override("ko")
	_out_dir = "%s/character_info_equipped_skill_icon_%d_%d" % [OUT_ROOT, Time.get_ticks_usec(), OS.get_process_id()]
	var mkdir_error: Error = DirAccess.make_dir_recursive_absolute(_out_dir)
	_check(mkdir_error == OK, "증적 디렉터리 생성(err=%d)" % mkdir_error)

	var before: Dictionary = await _capture_shot("before_legacy_perk_route", LegacyRouteRenderer.new())
	var after: Dictionary = await _capture_shot("after_skill_route", RuntimePerkIconRenderer.new())
	var before_image: Image = before.get("image")
	var after_image: Image = after.get("image")
	var icon_rects: Array = after.get("icon_rects", [])
	var drawn_ids: Array = after.get("skill_ids", [])
	_check(before_image != null and after_image != null, "두 장 렌더")
	_check(drawn_ids == EQUIPPED, "실 정보창 장착 칸 = 세린 5초식(%s)" % [drawn_ids])
	_check(icon_rects.size() >= EQUIPPED.size(), "장착 칸 아이콘 rect 산출(%d)" % icon_rects.size())
	if before_image != null and after_image != null and icon_rects.size() >= EQUIPPED.size():
		for index in range(EQUIPPED.size()):
			var skill_id := str(EQUIPPED[index])
			var probe := (icon_rects[index] as Rect2).grow(6.0)
			var before_badge := _count_unlock_badge_pixels(before_image, probe)
			var after_badge := _count_unlock_badge_pixels(after_image, probe)
			var changed := _count_changed_pixels(before_image, after_image, probe)
			_summary_lines.append("METRIC %s badge_before=%d badge_after=%d changed=%d" % [skill_id, before_badge, after_badge, changed])
			if SHARED_MANUAL_SKILL_IDS.has(skill_id):
				_check(before_badge >= MIN_BEFORE_BADGE_PIXELS, "%s: 수정 전 경로는 획득 표식을 그린다(재현, %d px)" % [skill_id, before_badge])
				_check(after_badge == 0, "%s: 장착 칸에 획득 표식 없음(%d px)" % [skill_id, after_badge])
				_check(changed >= MIN_CHANGED_ICON_PIXELS, "%s: 책 표지가 초식 구슬로 바뀜(%d px)" % [skill_id, changed])
			else:
				_check(before_badge == 0 and after_badge == 0, "%s: 표식 없음 유지" % skill_id)
				_check(changed == 0, "%s: 그림 불변(%d px)" % [skill_id, changed])

	var failed := false
	for line: String in _summary_lines:
		if line.begins_with("FAIL"):
			failed = true
	_summary_lines.append("RESULT: %s" % ("FAIL" if failed else "PASS"))
	var out := FileAccess.open("%s/summary.txt" % _out_dir, FileAccess.WRITE)
	if out != null:
		for line: String in _summary_lines:
			out.store_line(line)
		out.close()
	for line: String in _summary_lines:
		print("[EquippedSkillIconQA] %s" % line)
	print("[EquippedSkillIconQA] evidence: %s" % _out_dir)
	LanguageSettings.set_test_locale_override("")
	if failed:
		quit(1)
		return
	print("character_info_equipped_skill_icon_visual_qa: ok")
	quit(0)


func _capture_shot(shot_name: String, icon_renderer: Object) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(VIEW_SIZE.x), int(VIEW_SIZE.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)

	var skill_config := ViperSkillConfig.new()
	skill_config.equipped_skills = EQUIPPED.duplicate()
	var registry := RegistryStub.new()
	registry.modules = {
		"runtime_perk_state": RuntimePerkState.new(),
		"runtime_perk_catalog": RuntimePerkCatalog.new(),
		"runtime_perk_icon_renderer": icon_renderer,
		"active_item_hud_visuals": ActiveItemHudVisuals.new(),
		"viper_skill_config": skill_config,
	}
	var owner := PermissiveOwner.new({
		"selected_character_type": "viper",
		"special_gauge": 120.0,
		"special_gauge_max": 500.0,
		"player_paddle_width": 155.0,
		"active_item_slots": [],
		"show_character_info": true,
	})
	var overlay: Object = CharacterInfoOverlay.new()
	# TAB 오픈과 같은 진입 계약: 정보창 프리웜이 렌더러 프리웜(초식 이름공간 소스 포함)까지 마친다.
	overlay.prewarm_assets(owner, registry, Callable(), true, VIEW_SIZE, null)
	overlay.set("active", true)
	overlay.set("animation_time", 10.0)
	overlay.set("_closing", false)
	overlay.set("_closing_start_animation_time", 0.0)
	overlay.set("_opening_input_locked", false)
	var canvas := OverlayCanvas.new()
	canvas.overlay = overlay
	canvas.owner_ref = owner
	canvas.registry_ref = registry
	canvas.view_size = VIEW_SIZE
	viewport.add_child(canvas)
	var mouse_event := InputEventMouseMotion.new()
	mouse_event.position = Vector2(4.0, 4.0)
	mouse_event.global_position = mouse_event.position
	viewport.push_input(mouse_event)
	for _i in range(4):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var save_error: Error = image.save_png("%s/%s.png" % [_out_dir, shot_name])
	_check(save_error == OK, "PNG 저장(%s, err=%d)" % [shot_name, save_error])
	var icon_rects: Array = []
	for rect_value: Variant in overlay.get("_skill_slot_icon_rect_cache"):
		icon_rects.append(rect_value)
	var skill_ids: Array = []
	for id_value: Variant in overlay.get("_skill_slot_id_cache"):
		skill_ids.append(str(id_value))
	var skill_rect: Rect2 = overlay.get("_layout_skill_rect")
	if skill_rect.has_area():
		var crop := image.get_region(Rect2i(skill_rect.grow(8.0).intersection(Rect2(Vector2.ZERO, VIEW_SIZE))))
		crop.save_png("%s/%s_skill_section.png" % [_out_dir, shot_name])
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
	return {"image": image, "icon_rects": icon_rects, "skill_ids": skill_ids}


# 획득 "+" 표식의 시안 원(0, 215, 255) 픽셀.
func _count_unlock_badge_pixels(image: Image, rect: Rect2) -> int:
	var count := 0
	var x0: int = clampi(int(rect.position.x), 0, image.get_width() - 1)
	var y0: int = clampi(int(rect.position.y), 0, image.get_height() - 1)
	var x1: int = clampi(int(rect.end.x), 0, image.get_width())
	var y1: int = clampi(int(rect.end.y), 0, image.get_height())
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.r < 0.25 and pixel.g > 0.70 and pixel.b > 0.90:
				count += 1
	return count


func _count_changed_pixels(a: Image, b: Image, rect: Rect2) -> int:
	var count := 0
	var x0: int = clampi(int(rect.position.x), 0, a.get_width() - 1)
	var y0: int = clampi(int(rect.position.y), 0, a.get_height() - 1)
	var x1: int = clampi(int(rect.end.x), 0, a.get_width())
	var y1: int = clampi(int(rect.end.y), 0, a.get_height())
	for y in range(y0, y1):
		for x in range(x0, x1):
			var pa: Color = a.get_pixel(x, y)
			var pb: Color = b.get_pixel(x, y)
			if absf(pa.r - pb.r) + absf(pa.g - pb.g) + absf(pa.b - pb.b) > 0.06:
				count += 1
	return count


func _check(passed: bool, message: String) -> void:
	_summary_lines.append("%s %s" % ["PASS" if passed else "FAIL", message])
