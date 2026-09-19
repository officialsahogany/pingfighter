extends SceneTree

# 피드백30 (2026-09-19) 주인공 선택 화면 실창 Vulkan 캡처: 제품 씬(character_select.tscn)을 수용 해상도로 띄워
# 한미량 정지 화면, 세린으로 교체 직후(배경 교차 페이드·주인공 떠오름) 0.15초/0.35초/정착 프레임을 저장한다.
# 판정: 교체 직후 프레임은 정착 프레임과 달라야 하고(연출 존재), 배경판 교차 페이드는 0.55초 뒤에도 진행 중(1.1초)이어야 한다.
const Scene := preload("res://scenes/character_select.tscn")
const CharacterSelectLayout := preload("res://scripts/ui/character_select_layout.gd")
const SIZE := Vector2i(2020, 1246)
var output := "D:/tmp/feedback30_visual"
var viewport: SubViewport
var screen: Control
var preview: Control
var failures: Array[String] = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("feedback30 requires windowed Forward+ Vulkan")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.size = Vector2(1010, 623)
	root.add_child(display)
	root.size = Vector2i(1010, 623)
	screen = Scene.instantiate()
	screen.auto_start_battle = false
	screen.entry_background_prewarm.clear_runtime_state()
	screen.entry_background_prewarm = null
	viewport.add_child(screen)
	screen.set_deferred("size", Vector2(SIZE))
	await _select("ufo_player", true)
	var settled_han := await _capture("01_han_miryang_settled")
	# 교체: 세린. 화면·프리뷰의 process 를 켠 채 실제 시계로 0.15초·0.35초·1.4초 시점을 잡는다.
	await _select("viper", false)
	var host: Control = screen.get("_backdrop_host")
	await _wait_seconds(0.15)
	var switch_early := await _capture("02_serin_switch_0150ms")
	var status_early: Dictionary = host.call("get_runtime_status")
	await _wait_seconds(0.20)
	var switch_mid := await _capture("03_serin_switch_0350ms")
	await _wait_seconds(0.25)
	var status_after_reveal: Dictionary = host.call("get_runtime_status")
	await _wait_seconds(0.9)
	var settled_serin := await _capture("04_serin_settled")
	var status_settled: Dictionary = host.call("get_runtime_status")
	_expect(float(status_early.get("backdrop_crossfade", 1.0)) < 0.6 and bool(status_early.get("previous_backplate_visible", false)), "0.15s after the switch the previous backplate is still under the incoming one (%.2f)" % float(status_early.get("backdrop_crossfade", -1.0)))
	_expect(float(status_after_reveal.get("backdrop_crossfade", 1.0)) < 1.0, "the backdrop crossfade outlasts the hero reveal (%.2f at 0.6s)" % float(status_after_reveal.get("backdrop_crossfade", -1.0)))
	_expect(is_equal_approx(float(status_settled.get("backdrop_crossfade", 0.0)), 1.0) and not bool(status_settled.get("previous_backplate_visible", true)), "the crossfade settles on the new backplate")
	var diff_early := _diff_pixels(switch_early, settled_serin)
	var diff_mid := _diff_pixels(switch_mid, settled_serin)
	var diff_characters := _diff_pixels(settled_han, settled_serin)
	_expect(diff_early > 20000 and diff_mid > 5000, "the switch frames differ from the settled frame (%d / %d)" % [diff_early, diff_mid])
	_expect(diff_characters > 50000, "Han Miryang and Serin settled frames differ (%d)" % diff_characters)
	# 검수용 부분 확대: 두루마리 헤더(난이도·대표 초식), 정보 구획, 선택 패, 초상화 인장, 직업 패, 뒤로/LANGUAGE.
	var rail: Rect2 = CharacterSelectLayout.full_body_rail_rect(Vector2(SIZE))
	var bar: Dictionary = CharacterSelectLayout.action_bar_layout(Vector2(SIZE), screen.LEAGUE_BUTTONS)
	var confirm: Rect2 = bar.get("confirm", Rect2())
	var back: Rect2 = bar.get("back", Rect2())
	var language: Rect2 = CharacterSelectLayout.language_button_rect(Vector2(SIZE))
	var column: Rect2 = CharacterSelectLayout.card_column_rect(Vector2(SIZE))
	_save_crop(settled_serin, Rect2(rail.position, Vector2(rail.size.x, 420.0)), "05_crop_rail_header")
	_save_crop(settled_serin, Rect2(Vector2(rail.position.x, rail.end.y - 330.0), Vector2(rail.size.x, 330.0)), "06_crop_rail_info_and_select")
	_save_crop(settled_serin, confirm.grow(30.0), "07_crop_select_button")
	_save_crop(settled_serin, Rect2(column.position - Vector2(30.0, 0.0), Vector2(column.size.x + 60.0, column.size.y)), "08_crop_roster_column")
	_save_crop(settled_serin, Rect2(Vector2(back.position.x - 20.0, language.position.y - 20.0), Vector2(maxf(back.end.x, language.end.x) - back.position.x + 40.0, back.end.y - language.position.y + 40.0)), "09_crop_back_language")
	var preview_rect: Rect2 = CharacterSelectLayout.preview_rect(Vector2(SIZE))
	_save_crop(settled_serin, Rect2(Vector2(preview_rect.position.x, preview_rect.end.y - 240.0), Vector2(preview_rect.size.x * 0.55, 240.0)), "10_crop_nameplate_plaque")
	_save_crop(settled_serin, Rect2(Vector2(column.position.x - 20.0, 20.0), Vector2(700.0, 120.0)), "11_crop_header_title")
	if failures.is_empty():
		print("feedback30_character_select_visual_qa: PASS output=%s" % output)
	else:
		for failure in failures:
			push_error(failure)
	await _finish()


func _finish() -> void:
	for _frame in range(5):
		await process_frame
	quit(0 if failures.is_empty() else 1)


func _wait_seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _select(character_id: String, freeze: bool) -> void:
	screen.set_process(true)
	for index in screen.characters.size():
		if str(screen.characters[index].get("id", "")) == character_id:
			screen.call("_select_index", index)
			break
	preview = screen.get_node("LivePreview")
	preview.set_process(true)
	if not freeze:
		return
	for _frame in range(1200):
		await process_frame
		if preview.get("fullframe_sheet_texture") != null and not bool(preview.get("fullframe_loading")):
			break
	_expect(preview.get("fullframe_sheet_texture") != null, "%s idle must load" % character_id)
	await _wait_seconds(1.5)


func _capture(label: String) -> Image:
	screen.queue_redraw()
	preview.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image()
	_expect(result.get_size() == SIZE, "Every capture must be 2020x1246")
	_expect(result.save_png(output + "/" + label + ".png") == OK, "Capture must save: %s" % label)
	return result


func _save_crop(image: Image, rect: Rect2, label: String) -> void:
	var clamped := rect.intersection(Rect2(Vector2.ZERO, Vector2(SIZE)))
	if not clamped.has_area():
		return
	var crop := image.get_region(Rect2i(clamped))
	_expect(crop.save_png(output + "/" + label + ".png") == OK, "Crop must save: %s" % label)


func _diff_pixels(a: Image, b: Image) -> int:
	var count := 0
	for y in range(0, SIZE.y, 4):
		for x in range(0, SIZE.x, 4):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
