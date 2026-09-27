extends SceneTree

# Byeori (blacksmith) upper-body Live2D candidate QA.
# Production character-select renderer at 1920x1080 Vulkan. The idle / click /
# chest candidate pages live OUTSIDE res:// and are injected in memory only
# (uncompressed ImageTexture). The catalog, imports and prewarm stay untouched,
# so this is candidate visual evidence, not promotion signoff.
# --production skips the injection: the promoted catalog entry and its imported
# BPTC/ASTC VRAM pages play through the same captures (compression A/B leg A;
# the uncompressed candidate captures are leg B).

const SelectScene := preload("res://scenes/character_select.tscn")
const SelectData := preload("res://scripts/ui/character_select_data.gd")
const SelectionState := preload("res://scripts/core/game_selection_state.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const MotionConfig := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const STEP := 0.021
const TARGET_SIZE := Vector2i(1920, 1080)

var failures: Array[String] = []
var starts: Array[String] = []
var output := ""
var capture_rect := Rect2i()
var production := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--visual-qa"):
		quit(2)
		return
	var set_path := ""
	for arg in args:
		if arg.begins_with("--set="):
			set_path = arg.trim_prefix("--set=").replace("\\", "/")
	var reverse := args.has("--reverse-no-chest-rect")
	production = args.has("--production")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(set_path))
	if not (parsed is Dictionary):
		_expect(false, "Candidate set JSON must exist: " + set_path)
		_finish(null, {})
		return
	var candidate: Dictionary = parsed
	output = str(candidate["output_dir"]) + ("/runtime_vulkan_production" if production else "/runtime_vulkan")
	if reverse:
		output += "_reverse"
	for arg in args:
		if arg.begins_with("--output-suffix="):
			output += arg.trim_prefix("--output-suffix=")
	DirAccess.make_dir_recursive_absolute(output)
	_expect(RenderingServer.get_current_rendering_driver_name().to_lower().contains("vulkan"), "Vulkan required")
	DisplayServer.window_set_size(TARGET_SIZE)
	get_root().size = TARGET_SIZE
	var state: Node = get_root().get_node_or_null("GameSelectionState")
	if state == null:
		state = SelectionState.new()
		state.name = "GameSelectionState"
		get_root().add_child(state)
	for value in SelectData.get_characters():
		if str(value.get("id", "")) == "blacksmith":
			state.set_character(value.duplicate(true))
	var screen: Control = SelectScene.instantiate()
	screen.auto_start_battle = false
	get_root().add_child(screen)
	for _tick in range(120):
		await process_frame
	var selected := -1
	for index in range(screen.characters.size()):
		if str(screen.characters[index].get("id", "")) == "blacksmith":
			selected = index
			screen._select_index(index)
	_expect(selected >= 0, "blacksmith must be selectable")
	var preview := screen.get_node("LivePreview") as Control
	for _tick in range(1800):
		if preview.get("fullframe_sheet_texture") != null and not bool(preview.get("fullframe_loading")):
			break
		await process_frame
	_expect(preview.get("fullframe_sheet_texture") != null, "Current production idle must load first")
	preview.set_process(false)
	preview.set("preview_vfx_enabled", false)
	if preview.has_method("_clear_preview_vfx"):
		preview.call("_clear_preview_vfx")
	preview.set("look_offset", Vector2.ZERO)
	# Control rects are in canvas (design 2020x1246, stretch canvas_items) units; the
	# captured root texture is in window pixels, so scale the crop into window pixels.
	var canvas_to_window := Vector2(TARGET_SIZE) / get_root().get_visible_rect().size
	var grow := 60.0
	var global_rect := preview.get_global_rect().grow(grow)
	capture_rect = Rect2i(Vector2i(global_rect.position * canvas_to_window),
		Vector2i(global_rect.size * canvas_to_window)).intersection(Rect2i(Vector2i.ZERO, TARGET_SIZE))
	await _capture(preview, "production_idle_f000")

	var byeori: Dictionary = preview.get("character").duplicate(true)
	if production:
		# --- promoted catalog entry: nothing injected ------------------------------
		for texture_value in preview.get("fullframe_page_textures"):
			_expect(texture_value is CompressedTexture2D, "Production idle pages are imported VRAM textures")
		_expect(not bool(byeori.get("live2d_outer_haze_enabled", false)), "Production keeps the optional outer haze off")
		_expect(byeori.get("chest_click_hit_rect", Rect2()) == _rect(candidate["chest_click_hit_rect"]), "Catalog chest rect matches the reviewed candidate rect")
		_expect(byeori.get("live2d_trim_rect", Rect2()) == _rect(candidate["idle"]["trim_rect_cell_px"]), "Catalog trim matches the reviewed candidate trim")
		_expect(bool(byeori.get("click_motion_voice_disabled", false)) and str(byeori.get("chest_click_motion_voice_path", "x")) == "", "Production reactions are silent")
	else:
		# --- idle candidate injection ----------------------------------------------
		var idle: Dictionary = candidate["idle"]
		var idle_pages: Array = _pages_with_counts(idle["pages"])
		var idle_textures: Array[Texture2D] = []
		for page in idle_pages:
			var texture := _load_page_texture(str(page["path"]), idle)
			if texture == null:
				_finish(screen, candidate)
				return
			idle_textures.append(texture)
			await process_frame
		var idle_trim := _rect(idle["trim_rect_cell_px"])
		preview.set("fullframe_loading_page_textures", idle_textures)
		preview.set("fullframe_loading_page_configs", idle_pages)
		preview.call("_finish_paged_fullframe_sheet_load", {"path": str(idle_pages[0]["path"]), "pages": idle_pages,
			"cols": 5, "rows": 5, "count": 97, "interval": STEP, "trim_rect": idle_trim})
		byeori["live2d_outer_haze_enabled"] = false
		byeori["live2d_trim_rect"] = idle_trim
		# Same holds as the promoted catalog (click 2.10 s, chest 2.04 s).
		_apply_one_shot_keys(byeori, "click_motion", candidate["click"], 2.10)
		_apply_one_shot_keys(byeori, "chest_click_motion", candidate["chest"], 2.04)
		byeori["click_motion_voice_disabled"] = true
		byeori["chest_click_motion_voice_path"] = ""
		byeori["chest_click_hit_rect"] = _rect(candidate["chest_click_hit_rect"])
	if reverse:
		byeori.erase("chest_click_hit_rect")
	preview.set("character", byeori)
	screen.characters[selected] = byeori
	_expect(int(preview.get("fullframe_count")) == 97, "97 idle frames reachable")
	_expect((preview.get("fullframe_page_textures") as Array).size() == 4, "Four idle pages resident")
	_expect(is_equal_approx(float(preview.get("fullframe_interval")), STEP), "Idle 97 x 0.021 cadence")
	for key in ["click_motion", "chest_click_motion"]:
		var config: Dictionary = MotionConfig.build_preview_click_motion_config(byeori) if key == "click_motion" \
			else MotionConfig.build_preview_chest_click_motion_config(byeori)
		_expect(int(config.get("count", 0)) == 97 and is_equal_approx(float(config.get("interval", 0.0)), STEP), key + " 97 x 0.021 config")
		_expect((config.get("pages", []) as Array).size() == 4, key + " four pages")
	if not failures.is_empty():
		_finish(screen, candidate)
		return
	var idle_texture: Texture2D = preview.get("fullframe_sheet_texture")
	for frame_index in range(97):
		preview.set("elapsed", float(frame_index) * STEP + 0.0001)
		await _capture(preview, "idle_%03d" % frame_index)
	for frame_index in [0, 1]:
		preview.set("elapsed", float(97 + frame_index) * STEP + 0.0001)
		await _capture(preview, "idle_wrap_%03d" % frame_index)
	preview.one_shot_started.connect(func(context: String) -> void: starts.append(context))

	# --- routing: chest point vs face point through the real input owner ------------
	preview.set("elapsed", 0.0001)
	var chest_hit: Rect2 = preview.call("get_live2d_region_rect", _rect(candidate["chest_click_hit_rect"]))
	var face_hit: Rect2 = preview.call("get_live2d_region_rect", _rect(candidate["face_probe_rect"]))
	_expect(chest_hit.has_area() and face_hit.has_area(), "Hit regions resolve in the fitted idle rect")
	var chest_point := preview.position + chest_hit.get_center()
	var face_point := preview.position + face_hit.get_center()
	_expect(bool(screen.call("_is_preview_chest_click", byeori, chest_point)) == (not reverse), "Chest point routes to chest only when the hit rect exists")
	_expect(not bool(screen.call("_is_preview_chest_click", byeori, face_point)), "Face point never routes to chest")
	var report_extra := {"chest_hit_rect_screen": [chest_hit.position.x, chest_hit.position.y, chest_hit.size.x, chest_hit.size.y],
		"face_probe_rect_screen": [face_hit.position.x, face_hit.position.y, face_hit.size.x, face_hit.size.y],
		"hit_rect_units": "preview-local canvas units; window px = (preview global position + rect) * canvas_to_window",
		"preview_global_position": [preview.get_global_rect().position.x, preview.get_global_rect().position.y],
		"canvas_to_window": [TARGET_SIZE.x / get_root().get_visible_rect().size.x, TARGET_SIZE.y / get_root().get_visible_rect().size.y]}
	if reverse:
		_click(screen, chest_point)
		await _wait_one_shot(preview)
		_expect(starts.size() == 1 and starts[0] == "preview_click", "Without a chest rect the chest point falls back to the normal click")
		_finish(screen, candidate, report_extra)
		return

	for mode in ["chest", "click"]:
		preview.set("elapsed", 96.0 * STEP + 0.0001)
		await _capture(preview, mode + "_idle_last")
		var before := starts.size()
		_click(screen, chest_point if mode == "chest" else face_point)
		await _wait_one_shot(preview)
		_expect(bool(preview.get("one_shot_active")), mode + " starts through the screen input owner")
		_expect(starts.size() == before + 1, mode + " starts exactly once")
		if starts.size() > before:
			# HEAD's chest route starts with an empty context; newer screens name it.
			var contexts: Array = ["preview_chest_click", ""] if mode == "chest" else ["preview_click"]
			_expect(contexts.has(starts[before]), mode + " request context")
		var playing_pages: Array = preview.get("fullframe_page_configs")
		_expect(playing_pages.size() == 4 and str((playing_pages[0] as Dictionary).get("path", "")).contains(mode), mode + " plays its own pages")
		_expect(int(preview.get("fullframe_count")) == 97, mode + " 97 frames reachable")
		_click(screen, chest_point if mode == "chest" else face_point)
		_expect(starts.size() == before + 1, mode + " re-entry is blocked while playing")
		preview.set("one_shot_transition_duration", 0.0)
		for index in range(97):
			preview.set("elapsed", float(index) * STEP + 0.0001)
			_expect(int(preview.call("get_one_shot_frame_index")) == index, "%s forward frame %d" % [mode, index])
			await _capture(preview, "%s_%03d" % [mode, index])
		var hold := float(preview.get("one_shot_min_duration"))
		_expect(hold >= 97.0 * STEP, mode + " holds at least the 97-frame timeline")
		preview.set("elapsed", hold - 0.001)
		preview.call("_process", 0.0)
		_expect(bool(preview.get("one_shot_active")), mode + " holds until min duration")
		preview.call("_process", 0.01)
		_expect(not bool(preview.get("one_shot_active")), mode + " finishes")
		# Return seam as the player sees it: restart mode puts idle back at F0 and the
		# 0.12 s return blend runs over it. Capture the blend itself, 30 ms apart.
		for step in range(6):
			await _capture(preview, "%s_return_%03dms" % [mode, step * 30])
			preview.call("_process", 0.03)
		await _capture(preview, mode + "_idle_after")
		_expect(preview.get("fullframe_sheet_texture") == idle_texture, mode + " restores the candidate idle texture")
		_expect(int(preview.get("fullframe_count")) == 97, mode + " restores 97 idle frames")
		_expect((preview.get("fullframe_page_textures") as Array).size() == 4, mode + " restores four idle pages")
		# Mid-loop entry with the real 0.10 s transition (review MAT-05): the player
		# can click at any idle phase, not only at the idle's last frame.
		for entry_frame in [20, 68]:
			preview.set("elapsed", float(entry_frame) * STEP + 0.0001)
			var before_entry := starts.size()
			_click(screen, chest_point if mode == "chest" else face_point)
			await _wait_one_shot(preview)
			_expect(starts.size() == before_entry + 1, "%s mid-loop entry from idle F%d starts once" % [mode, entry_frame])
			for step in range(6):
				await _capture(preview, "%s_entry_f%02d_%03dms" % [mode, entry_frame, step * 25])
				preview.call("_process", 0.025)
			preview.set("elapsed", 2.2)
			preview.call("_process", 0.0)
			preview.call("_process", 0.2)
			_expect(not bool(preview.get("one_shot_active")), "%s mid-loop entry from F%d finishes" % [mode, entry_frame])
	_finish(screen, candidate, report_extra)


func _apply_one_shot_keys(character: Dictionary, prefix: String, state: Dictionary, min_duration: float) -> void:
	var pages := _pages_with_counts(state["pages"])
	for page in pages:
		# A path may already be resident (shared pages); never re-register it.
		if Loader.get_cached_texture(str(page["path"])) != null:
			continue
		var texture := _load_page_texture(str(page["path"]), state)
		if texture != null:
			Loader.store_texture(str(page["path"]), texture)
	character[prefix + "_sheet_path"] = str(pages[0]["path"])
	character[prefix + "_pages"] = pages
	character[prefix + "_disabled"] = false
	character[prefix + "_cols"] = 5
	character[prefix + "_rows"] = 5
	character[prefix + "_count"] = 97
	character[prefix + "_interval"] = STEP
	character[prefix + "_min_interval"] = 0.01
	character[prefix + "_min_duration"] = min_duration
	character[prefix + "_trim_transparent_source"] = true
	character[prefix + "_trim_rect"] = _rect(state["trim_rect_cell_px"])
	character[prefix + "_float_motion_enabled"] = false
	character[prefix + "_align_bottom_to_cutline"] = true
	character[prefix + "_transition_duration"] = 0.10
	character[prefix + "_return_transition_duration"] = 0.12
	character[prefix + "_restore_elapsed_mode"] = "restart"
	character[prefix + "_stage_scale"] = 1.0
	character[prefix + "_stage_x_offset_ratio"] = 0.0
	character[prefix + "_stage_y_offset_ratio"] = 0.0


func _pages_with_counts(values: Array) -> Array:
	var pages: Array = []
	for value in values:
		var page: Dictionary = value
		pages.append({"path": str(page["path"]), "cols": 5, "rows": 5, "count": int(page["count"])})
	return pages


func _load_page_texture(path: String, state: Dictionary) -> Texture2D:
	var image := Image.load_from_file(path)
	var cell: Array = state["cell"]
	_expect(image != null and image.get_size() == Vector2i(int(cell[0]) * 5, int(cell[1]) * 5), "Declared page size " + path)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)


func _wait_one_shot(preview: Control) -> void:
	for _tick in range(900):
		if bool(preview.get("one_shot_active")):
			return
		preview.call("_process", 0.0)
		await process_frame


func _rect(values: Variant) -> Rect2:
	var list: Array = values
	return Rect2(float(list[0]), float(list[1]), float(list[2]), float(list[3]))


func _click(screen: Control, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = position
	screen.call("_gui_input", event)


func _capture(preview: Control, label: String) -> void:
	# _process() lets look_offset follow the OS cursor; pin it so captures compare.
	preview.set("look_offset", Vector2.ZERO)
	preview.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := get_root().get_texture().get_image()
	_expect(frame.get_size() == TARGET_SIZE, "Acceptance resolution 1920x1080")
	var cropped := frame.get_region(capture_rect) if capture_rect.has_area() else frame
	_expect(cropped.save_png(output + "/" + label + ".png") == OK, "Capture saved " + label)


func _finish(screen: Control, candidate: Dictionary, extra: Dictionary = {}) -> void:
	var scope := "Production 1920x1080 Vulkan character-select renderer; candidate pages injected in memory as uncompressed ImageTexture; catalog/import/prewarm untouched; not promotion signoff"
	if production:
		scope = "Production 1920x1080 Vulkan character-select renderer; promoted catalog entry with its imported BPTC/ASTC VRAM pages; nothing injected"
	var report := {"status": "pass" if failures.is_empty() else "fail", "failures": failures, "starts": starts,
		"scope": scope,
		"driver": RenderingServer.get_current_rendering_driver_name(), "size": [1920, 1080],
		"capture_rect": [capture_rect.position.x, capture_rect.position.y, capture_rect.size.x, capture_rect.size.y],
		"frames_per_state": 97, "interval": STEP, "optional_aura_enabled": false, "voices": "disabled for QA"}
	report.merge(extra)
	if output != "":
		var file := FileAccess.open(output + "/report.json", FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report, "  "))
			file.close()
	if screen != null:
		screen.queue_free()
	await process_frame
	print("byeori_live2d_candidate_qa: ", report["status"])
	quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
