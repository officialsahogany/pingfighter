extends SceneTree

const Scene := preload("res://scenes/character_select.tscn")
const Data := preload("res://scripts/ui/character_select_data.gd")
const SIZE := Vector2i(2020, 1246)
var output := "D:/tmp/feedback24_f_visual"
var viewport: SubViewport
var screen: Control
var preview: Control
var failures: Array[String] = []
var receipt: Dictionary = {}


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("feedback24 F requires windowed Forward+ Vulkan")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	# Display the same acceptance viewport in the QA window.
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.size = Vector2(1010, 623)
	root.add_child(display)
	root.size = Vector2i(1010, 623)
	screen = Scene.instantiate()
	screen.auto_start_battle = false
	# This capture owns character presentation, with no battle destination.
	# Leave the separately tested entry loader out of the timed playback.
	screen.entry_background_prewarm.clear_runtime_state()
	screen.entry_background_prewarm = null
	viewport.add_child(screen)
	screen.set_deferred("size", Vector2(SIZE))
	await _select("ufo_player")
	var host: Control = screen.get("_backdrop_host")
	host.set_process(false)
	host.set("_elapsed", 1.0)
	host.call("_update_runtime_uniforms")
	var before: Dictionary = host.call("get_runtime_status")
	await _capture("han_miryang_t1")
	await create_timer(2.0).timeout
	host.call("_process", 2.0)
	var after: Dictionary = host.call("get_runtime_status")
	await _capture("han_miryang_t3")
	var rotation_delta := float(after.get("mandala_rotation", 0.0)) - float(before.get("mandala_rotation", 0.0))
	_expect(is_equal_approx(rotation_delta, 0.06), "Han Miryang must rotate 0.06 radians over two seconds")
	receipt["mandala"] = {"sample_seconds": [1, 3], "rotation_radians": [before.get("mandala_rotation"), after.get("mandala_rotation")], "delta": rotation_delta}

	await _select("viper")
	var idle_rect: Rect2 = preview.call("get_live2d_region_rect", Rect2(0, 0, 1, 1))
	await _capture("serin_idle_neutral")
	# Exercise the production confirm gate with an empty destination so QA
	# observes the complete exit flash without replacing the capture scene.
	_expect(bool(screen.call("_try_begin_confirm_intro", screen.characters[screen.selected_index], "")), "Serin production confirm gate must start")
	for _frame in range(1200):
		if not bool(preview.call("is_one_shot_loading")):
			break
		preview.call("_process", 0.0)
		await process_frame
	_expect(not bool(preview.call("is_one_shot_loading")), "Confirm pages must finish loading")
	_expect(int(preview.get("fullframe_count")) == 97, "Production preview must expose 97 confirm frames")
	_expect((preview.get("fullframe_page_textures") as Array).size() == 4, "Production preview must load four confirm pages")
	preview.set("elapsed", 0.0)
	await _capture("serin_confirm_first")
	# Raw seam measurement removes only the test capture's blending; otherwise
	# frame zero would show the old idle texture at alpha 1 and conceal drift.
	var transition: float = preview.get("one_shot_transition_duration")
	preview.set("one_shot_transition_duration", 0.0)
	await _capture("serin_confirm_first_unblended")
	var trim: Rect2 = preview.get("fullframe_trim_relative_rect")
	var art: Rect2 = preview.call("_live2d_art_rect")
	art.position += preview.size * (preview.get("one_shot_stage_offset_ratio") as Vector2)
	var confirm_rect: Rect2 = preview.call("_live2d_stage_fit_rect", trim.size, art)
	if bool(preview.character.get("live2d_align_bottom_to_cutline", false)) and bool(preview.get("one_shot_align_bottom_to_cutline")):
		confirm_rect.position.y += float(preview.call("_character_bottom_cutline_y")) - confirm_rect.end.y
	receipt["seam_geometry"] = {"idle": _rect(idle_rect), "confirm": _rect(confirm_rect), "source_correction_px": [-7.769, 2.016], "visible_cutline_y": preview.call("_character_bottom_cutline_y")}
	var contacts: Array[Image] = []
	for frame in [0, 12, 24, 36, 48, 60, 72, 84, 96]:
		preview.set("elapsed", float(frame) * 0.021 + 0.0001)
		var shot := await _capture("serin_confirm_f%02d" % frame)
		shot.convert(Image.FORMAT_RGBA8)
		contacts.append(shot.get_region(Rect2i(Vector2i(preview.position), Vector2i(preview.size))))
	preview.set("one_shot_transition_duration", transition)
	var contact := Image.create(contacts[0].get_width() * 3, contacts[0].get_height() * 3, false, Image.FORMAT_RGBA8)
	for index in contacts.size():
		contact.blit_rect(contacts[index], Rect2i(Vector2i.ZERO, contacts[index].get_size()), Vector2i(index % 3, int(index / 3)) * contacts[index].get_size())
	contact.save_png(output + "/serin_motion_contact.png")
	var audio: RefCounted = screen.get("_audio_controller")
	var voice: AudioStreamPlayer = audio.get("confirm_voice_player")
	receipt["voice"] = {"path": screen.characters[screen.selected_index].get("confirm_intro_voice_path"), "duration_seconds": voice.stream.get_length() if voice.stream else 0.0, "delay_seconds": audio.get("confirm_voice_delay_remaining"), "reviewed_mouth_open_seconds": [0.504, 1.260]}
	# Also play the complete production reaction and retained voice in real time.
	preview.set("elapsed", 0.0)
	preview.set_process(true)
	screen.set_process(true)
	await create_timer(3.5).timeout
	_expect(not bool(screen.get("_confirm_intro_state").active), "Complete confirm playback and exit flash must finish")
	receipt["renderer"] = RenderingServer.get_current_rendering_method()
	receipt["device"] = RenderingServer.get_video_adapter_name()
	receipt["size"] = [SIZE.x, SIZE.y]
	receipt["preview_rect"] = _rect(Rect2(preview.position, preview.size))
	receipt["failures"] = failures
	receipt["status"] = "PASS" if failures.is_empty() else "FAIL"
	var file := FileAccess.open(output + "/receipt.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t"))
	file.close()
	screen.queue_free()
	await process_frame
	viewport.queue_free()
	display.queue_free()
	await process_frame
	print("feedback24_f_character_select_visual_qa: %s" % receipt.status)
	call_deferred("_finish")


func _finish() -> void:
	for _frame in range(5):
		await process_frame
	quit(0 if failures.is_empty() else 1)


func _select(character_id: String) -> void:
	screen.set_process(true)
	for index in screen.characters.size():
		if str(screen.characters[index].get("id", "")) == character_id:
			screen.call("_select_index", index)
			break
	preview = screen.get_node("LivePreview")
	preview.set_process(true)
	for _frame in range(1200):
		await process_frame
		if preview.get("fullframe_sheet_texture") != null and not bool(preview.get("fullframe_loading")):
			break
	_expect(preview.get("fullframe_sheet_texture") != null, "%s idle must load" % character_id)
	screen.set_process(false)
	preview.set_process(false)
	preview.set("elapsed", 0.0)
	screen.set("animation_time", 0.0)


func _capture(label: String) -> Image:
	screen.queue_redraw()
	preview.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image()
	_expect(result.get_size() == SIZE, "Every capture must be 2020x1246")
	_expect(result.save_png(output + "/" + label + ".png") == OK, "Capture must save: %s" % label)
	return result


func _rect(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
