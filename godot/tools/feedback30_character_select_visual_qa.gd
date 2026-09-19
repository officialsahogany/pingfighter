extends SceneTree

# 피드백30 (2026-09-19) 주인공 선택 화면 실창 Vulkan 캡처: 제품 씬(character_select.tscn)을 수용 해상도로 띄워
# 한미량 정지 화면, 세린으로 교체 직후(배경 교차 페이드·주인공 떠오름) 0.15초/0.35초/정착 프레임을 저장한다.
# 판정: 교체 직후 프레임은 정착 프레임과 달라야 하고(연출 존재), 배경판 교차 페이드는 0.55초 뒤에도 진행 중(1.1초)이어야 한다.
const Scene := preload("res://scenes/character_select.tscn")
const CharacterSelectLayout := preload("res://scripts/ui/character_select_layout.gd")
const CharacterSelectPreviewVfxHost := preload("res://scripts/ui/character_select_preview_vfx_host.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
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
	await _backdrop_continuity_probe()
	if failures.is_empty():
		print("feedback30_character_select_visual_qa: PASS output=%s" % output)
	else:
		for failure in failures:
			push_error(failure)
	await _finish()


# 코덱스 리뷰 P2(2026-09-19) 픽셀 연속성: 배경 호스트만 별도 뷰포트에 띄우고(이동·호버 고정) 두 경계를 잰다.
#  (a) 한미량→세린 전환 0.15초 뒤 호란 재선택: 재선택 프레임 전후 픽셀 차 = 0 에 가까워야 한다(진행 중 합성 보존).
#  (b) 완료 경계(1.099→1.100초): 옛 판을 숨겨도 픽셀 차가 없어야 한다(총 덮임률 불변).
#  대조군: 정상 전환 시작 프레임, 같은 주인공 재선택 = 픽셀 차 0. 표본 = 4픽셀 간격, 채널 최대 차 ≥ 3/255 계수.
func _backdrop_continuity_probe() -> void:
	var probe_view := SubViewport.new()
	probe_view.size = SIZE
	probe_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(probe_view)
	var host: Control = CharacterSelectPreviewVfxHost.new()
	host.size = Vector2(SIZE)
	probe_view.add_child(host)
	host.call("set_stage_rect", CharacterSelectLayout.preview_rect(Vector2(SIZE)))
	var characters: Array = CharacterSelectData.get_characters()
	var han: Dictionary = _find_character(characters, "ufo_player")
	var serin: Dictionary = _find_character(characters, "viper")
	var horan: Dictionary = _find_character(characters, "soldier")
	host.call("set_character", han)
	host.set_process(false)
	_pin_host(host)
	await _settle_probe(probe_view)
	var first := await _probe_capture(probe_view, "p1_han_settled")
	# 정상 전환 시작: 전환 프레임 전후 차 0.
	host.call("set_character", serin)
	_pin_host(host)
	var switch_start := await _probe_capture(probe_view, "p2_switch_start")
	_expect_continuity(first, switch_start, "single switch start", 0.0005)
	# 진행 중 0.15초 → 1ms 대조군 → 호란 재선택.
	_step_host(host, 0.15)
	var mid := await _probe_capture(probe_view, "p3_mid_before")
	_step_host(host, 0.001)
	var mid_control := await _probe_capture(probe_view, "p4_one_ms_control")
	_expect_continuity(mid, mid_control, "1ms control", 0.002)
	host.call("set_character", horan)
	_pin_host(host)
	var interrupted := await _probe_capture(probe_view, "p5_interrupted_after")
	_expect_continuity(mid_control, interrupted, "interrupted re-select", 0.0005)
	# 완료 경계: 1.099 → 1.100.
	_step_host(host, CharacterSelectPreviewVfxHost.BACKDROP_CROSSFADE_SECONDS - 0.001)
	var before_end := await _probe_capture(probe_view, "p6_endpoint_before")
	_step_host(host, 0.002)
	var after_end := await _probe_capture(probe_view, "p7_endpoint_after")
	_expect_continuity(before_end, after_end, "completion endpoint", 0.0005)
	var status: Dictionary = host.call("get_runtime_status")
	_expect(int(status.get("backdrop_plate_count", 0)) == 1 and not bool(status.get("previous_backplate_visible", true)), "the endpoint settles on one plate")
	# 같은 주인공 재선택 대조군.
	host.call("set_character", horan)
	_pin_host(host)
	var same := await _probe_capture(probe_view, "p8_same_character_control")
	_expect_continuity(after_end, same, "same character control", 0.0005)
	# 코덱스 리뷰 후속 (c) 상한 경로: 로스터 전원을 0.1초 간격으로 두 바퀴 — 모든 교체 프레임이 연속이어야 한다.
	var cycle_index := 0
	for cycle in range(2):
		for character_value in characters:
			if not character_value is Dictionary:
				continue
			_step_host(host, 0.1)
			var pre_switch := await _probe_capture(probe_view, "p9_cycle_%02d_before" % cycle_index)
			host.call("set_character", character_value)
			_pin_host(host)
			var post_switch := await _probe_capture(probe_view, "p9_cycle_%02d_after" % cycle_index)
			_expect_continuity(pre_switch, post_switch, "roster cycle switch %d" % cycle_index, 0.0005)
			cycle_index += 1
	var cycle_status: Dictionary = host.call("get_runtime_status")
	_expect(int(cycle_status.get("backdrop_plate_count", 0)) <= 8, "the roster cycle stays within the 8-plate shader (%d)" % int(cycle_status.get("backdrop_plate_count", 0)))
	# (d) 진행 중 같은 주인공 자료 갱신(LANGUAGE 경로의 끝 = host.set_character(같은 id)): 연속.
	_step_host(host, 0.15)
	var before_refresh := await _probe_capture(probe_view, "p10_refresh_before")
	host.call("set_character", _find_character(characters, str(cycle_status.get("character_id", ""))))
	_pin_host(host)
	var after_refresh := await _probe_capture(probe_view, "p11_refresh_after")
	_expect_continuity(before_refresh, after_refresh, "same-id refresh mid-fade", 0.0005)
	# (e) 셰이더 합성 = TextureRect 합성: 정착한 한 판(문양 고리 숨김)을 기준 뷰포트(TextureRect, cover, 알파 0.88)와 대조.
	_step_host(host, 3.0)
	host.call("set_character", han)
	_pin_host(host)
	_step_host(host, 3.0)
	var mandala_quad: CanvasItem = host.get_node_or_null("CharacterMandala")
	if mandala_quad != null:
		mandala_quad.visible = false
	var shader_settled := await _probe_capture(probe_view, "p12_shader_settled")
	var reference_view := SubViewport.new()
	reference_view.size = SIZE
	reference_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(reference_view)
	var reference_outer := ColorRect.new()
	reference_outer.color = Color(0.018, 0.020, 0.034, 0.98)
	reference_outer.size = Vector2(SIZE)
	reference_view.add_child(reference_outer)
	var reference_inner := ColorRect.new()
	reference_inner.color = Color(0.026, 0.032, 0.052, 0.92)
	reference_inner.size = Vector2(SIZE)
	reference_view.add_child(reference_inner)
	var reference_plate := TextureRect.new()
	reference_plate.texture = load(CharacterSelectPreviewVfxHost.get_backplate_texture_path("ufo_player"))
	reference_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reference_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	reference_plate.size = Vector2(SIZE) * 1.036
	var reference_drift := Vector2(sin(1.0 * 0.31) * float(SIZE.x) * 0.008, cos(1.0 * 0.27 + 0.8) * float(SIZE.y) * 0.006)
	reference_plate.position = -Vector2(SIZE) * 0.018 + reference_drift
	reference_plate.modulate = Color(1.0, 1.0, 1.0, CharacterSelectPreviewVfxHost.BACKPLATE_TARGET_ALPHA)
	reference_view.add_child(reference_plate)
	await _settle_probe(reference_view)
	var reference_shot := await _probe_capture(reference_view, "p13_texture_rect_reference")
	_expect_continuity(shader_settled, reference_shot, "shader stack vs TextureRect reference", 0.001)
	reference_view.queue_free()
	# (f) 코덱스 리뷰 P3: 투명 문양 고리의 중복 판 병합 — A→B(0.55초)→A(몫 1/3 시점)→C, 호버 1. 병합 프레임 전후 연속.
	if mandala_quad != null:
		mandala_quad.visible = true
	_step_host(host, 3.0, 1.0)
	host.call("set_character", serin)
	_step_host(host, 0.55, 1.0)
	host.call("set_character", han)
	var third_share_linear := 0.0
	for step in range(1, 2001):
		third_share_linear = float(step) / 2000.0
		if third_share_linear * third_share_linear * (3.0 - 2.0 * third_share_linear) >= 1.0 / 3.0:
			break
	_step_host(host, third_share_linear * CharacterSelectPreviewVfxHost.BACKDROP_CROSSFADE_SECONDS, 1.0)
	var merge_status: Dictionary = host.call("get_runtime_status")
	var merge_before := await _probe_capture(probe_view, "p14_ring_merge_before_hover1")
	host.call("set_character", horan)
	_pin_host(host, 1.0)
	var merge_after := await _probe_capture(probe_view, "p15_ring_merge_after_hover1")
	_expect_continuity(merge_before, merge_after, "ring duplicate merge (hover 1)", 0.0005)
	var merged_status: Dictionary = host.call("get_runtime_status")
	_expect(int(merge_status.get("mandala_plate_count", 0)) == 3 and int(merged_status.get("mandala_plate_count", 0)) == 3, "the ring stack merges the duplicate plate on the switch (%d → %d)" % [int(merge_status.get("mandala_plate_count", 0)), int(merged_status.get("mandala_plate_count", 0))])
	# 다른 주인공 정착 대조군: 전환이 실제로 배경을 바꿨는지(한미량 vs 호란).
	var changed := _changed_fraction(first, same)
	_expect(changed > 0.05, "the backdrop really changed across characters (%.3f)" % changed)
	host.call("clear_runtime_state")
	host.queue_free()
	probe_view.queue_free()
	await process_frame


func _pin_host(host: Control, hover: float = 0.0) -> void:
	# set_character → set_active(true) 가 process 를 다시 켠다: 표본 사이에 시계·드리프트가 흐르지 않게 매번 끈다.
	host.set_process(false)
	host.set("_elapsed", 1.0)
	host.set("_hover_target", hover)
	host.set("_hover_amount", hover)
	host.call("_update_runtime_uniforms")
	# 꽃잎 파티클은 난수 흐름이라 표본에서 뺀다(uniform 갱신이 visible 을 켜므로 매번 다시 끈다).
	var mote: Node = host.get_node_or_null("PlumPetalParticles")
	if mote != null:
		mote.set("visible", false)


func _step_host(host: Control, seconds: float, hover: float = 0.0) -> void:
	host.call("_process", seconds)
	_pin_host(host, hover)


func _settle_probe(view: SubViewport) -> void:
	for _frame in range(3):
		await process_frame
	await RenderingServer.frame_post_draw


func _probe_capture(view: SubViewport, label: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	_expect(image.save_png(output + "/" + label + ".png") == OK, "Probe capture must save: %s" % label)
	return image


func _changed_fraction(a: Image, b: Image) -> float:
	var changed := 0
	var total := 0
	for y in range(0, SIZE.y, 4):
		for x in range(0, SIZE.x, 4):
			total += 1
			var pa := a.get_pixel(x, y)
			var pb := b.get_pixel(x, y)
			var delta: float = maxf(absf(pa.r - pb.r), maxf(absf(pa.g - pb.g), absf(pa.b - pb.b)))
			if delta * 255.0 >= 3.0:
				changed += 1
	return float(changed) / float(maxi(1, total))


func _expect_continuity(a: Image, b: Image, label: String, allowed_fraction: float) -> void:
	var changed := _changed_fraction(a, b)
	_expect(changed <= allowed_fraction, "%s: %.4f of samples moved >= 3/255 (allowed %.4f)" % [label, changed, allowed_fraction])
	print("FB30_CONTINUITY %s changed_fraction=%.5f" % [label, changed])


func _find_character(characters: Array, character_id: String) -> Dictionary:
	for value in characters:
		if value is Dictionary and str((value as Dictionary).get("id", "")) == character_id:
			return value
	return {}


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
