extends SceneTree

# 피드백30-6 코덱스 리뷰(2026-09-19): compact(760×750) 주인공 선택 화면의 뒤로 / LANGUAGE 규격 버튼 라벨이 줄임표 없이
# 들어가는지 실제 Vulkan 렌더로 본다. 2020×1246 은 대조군. 각 해상도의 제품 씬을 SubViewport 에 그려 PNG 로 남기고,
# 버튼 사각과 라벨 자리(드로어 라벨 안전 여백 반영)를 영수증으로 찍는다.
const Scene := preload("res://scenes/character_select.tscn")
const Layout := preload("res://scripts/ui/character_select_layout.gd")
const Drawer := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")
# 코덱스 재리뷰 P3(2026-09-19): 420×700 은 LANGUAGE 버튼이 제목에 양보하는 가장 좁은 표본(제목 `주인공 선택` 줄임표 없음).
const SIZES := [Vector2i(420, 700), Vector2i(760, 750), Vector2i(2020, 1246)]

var output := "D:/tmp/feedback30_compact_buttons_visual"
var failures: Array[String] = []


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--output="):
			output = str(arg).trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		push_error("feedback30 compact buttons QA requires a windowed Vulkan renderer")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	for size_value in SIZES:
		var size: Vector2i = size_value
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var screen: Control = Scene.instantiate()
		screen.auto_start_battle = false
		screen.entry_background_prewarm.clear_runtime_state()
		screen.entry_background_prewarm = null
		viewport.add_child(screen)
		screen.set_deferred("size", Vector2(size))
		for _frame in range(60):
			await process_frame
		screen.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var tag := "%dx%d" % [size.x, size.y]
		_expect(image != null and image.get_size() == size, "capture must be %s" % tag)
		_expect(image.save_png(output + "/character_select_%s.png" % tag) == OK, "capture must save at %s" % tag)
		var bar: Dictionary = Layout.action_bar_layout(Vector2(size), screen.LEAGUE_BUTTONS)
		var back: Rect2 = bar.get("back", Rect2())
		var language: Rect2 = Layout.language_button_rect(Vector2(size))
		var inset: Vector4 = Drawer.LABEL_SAFE_INSET
		var title_width: float = Layout.compact_header_title_width(Vector2(size)) if size.x < Layout.DESKTOP_BREAKPOINT else -1.0
		print("[Feedback30CompactButtonsQA] %s back=%s label_width=%.0f language=%s label_width=%.0f title_width=%.0f" % [tag, back, back.size.x - inset.x - inset.z - 8.0, language, language.size.x - inset.x - inset.z - 8.0, title_width])
		screen.queue_free()
		viewport.queue_free()
		await process_frame
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("feedback30_compact_buttons_visual_qa: ok")
	quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
