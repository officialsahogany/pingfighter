extends SceneTree

const CharacterLivePreview := preload("res://scripts/ui/character_live_preview.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var character := _find_character("ufo_player")
	_expect(not character.is_empty(), "Han Miryang character data should exist")
	if character.is_empty():
		_finish()
		return

	var preview := CharacterLivePreview.new()
	preview.size = Vector2(800.0, 760.0)
	get_root().add_child(preview)
	var still := load(str(character.get("live2d_preview_still_path", ""))) as Texture2D
	preview.set_character(character, still)
	for _frame in range(600):
		if preview.get("fullframe_sheet_texture") != null and not bool(preview.get("fullframe_loading")):
			break
		await process_frame

	var page_textures: Array = preview.get("fullframe_page_textures")
	var page_configs: Array = preview.get("fullframe_page_configs")
	_expect(page_textures.size() == 8, "Han Miryang idle should load all eight painting-B 1024 pages")
	_expect(page_configs.size() == 8, "Han Miryang idle should retain eight page geometry records")
	_expect(int(preview.get("fullframe_count")) == 194, "paged idle should expose all 194 frames")
	if page_textures.size() == 8 and page_configs.size() == 8:
		_verify_frame_source(preview, page_textures, page_configs, 24, 0, Rect2(4096.0, 4096.0, 1024.0, 1024.0))
		_verify_frame_source(preview, page_textures, page_configs, 25, 1, Rect2(0.0, 0.0, 1024.0, 1024.0))
		_verify_frame_source(preview, page_textures, page_configs, 50, 2, Rect2(0.0, 0.0, 1024.0, 1024.0))
		_verify_frame_source(preview, page_textures, page_configs, 96, 3, Rect2(1024.0, 4096.0, 1024.0, 1024.0))
		_verify_frame_source(preview, page_textures, page_configs, 193, 7, Rect2(3072.0, 3072.0, 1024.0, 1024.0))

	var click_config := {
		"path": str(character.get("click_motion_sheet_path", "")),
		"pages": character.get("click_motion_pages", []),
		"cols": int(character.get("click_motion_cols", 4)),
		"rows": int(character.get("click_motion_rows", 4)),
		"count": int(character.get("click_motion_count", 49)),
		"interval": float(character.get("click_motion_interval", 0.042)),
		"min_duration": float(character.get("click_motion_min_duration", 2.10)),
		"transition_duration": float(character.get("click_motion_transition_duration", 0.10)),
		"return_transition_duration": float(character.get("click_motion_return_transition_duration", 0.12)),
		"restore_after_finish": true,
		"restore_elapsed_mode": "restart",
		"trim_transparent_source": true,
		"trim_rect": character.get("click_motion_trim_rect", Rect2()),
	}
	_expect(bool(preview.play_fullframe_one_shot(click_config)), "Han Miryang click should start from the paged idle")
	for _frame in range(600):
		if not preview.is_one_shot_loading():
			break
		await process_frame
	var click_page_textures: Array = preview.get("fullframe_page_textures")
	var click_page_configs: Array = preview.get("fullframe_page_configs")
	_expect(click_page_textures.size() == 8 and click_page_textures != page_textures, "click should replace the idle with its own eight pages")
	_expect(click_page_configs == character.get("click_motion_pages", []), "click should install its authored page geometry")
	_expect(int(preview.get("fullframe_cols")) == 5 and int(preview.get("fullframe_rows")) == 5, "paged click should use its declared 5x5 geometry")
	_expect(int(preview.get("fullframe_count")) == 193, "paged click should expose all 193 frames")
	preview.set("elapsed", maxf(float(click_config.min_duration), 193.0 * float(click_config.interval)) + 0.01)
	preview.call("_update_one_shot_state")
	_expect((preview.get("fullframe_page_textures") as Array).size() == 8, "click return should restore all eight idle pages")
	_expect(int(preview.get("fullframe_count")) == 194, "click return should restore the full paged frame count")
	_expect(preview.get("fullframe_page_textures") == page_textures, "click return should restore the original idle textures")
	_expect(is_zero_approx(float(preview.get("elapsed"))), "restart semantics should return to the neutral idle frame")
	_expect(preview.get("return_transition_texture") != null, "pristine click should retain its final page for the return crossfade")
	_expect(preview.get("return_transition_page_textures") == click_page_textures, "return blend should retain click pages rather than stale idle pages")

	preview.queue_free()
	await process_frame
	_finish()


func _verify_frame_source(
	preview: Control,
	page_textures: Array,
	page_configs: Array,
	frame_index: int,
	expected_page: int,
	expected_rect: Rect2
) -> void:
	var source: Dictionary = preview.call(
		"_resolve_frame_source",
		frame_index,
		preview.get("fullframe_sheet_texture"),
		int(preview.get("fullframe_cols")),
		int(preview.get("fullframe_rows")),
		page_textures,
		page_configs
	)
	_expect(source.get("texture", null) == page_textures[expected_page], "frame %d should resolve to idle page %d" % [frame_index, expected_page])
	_expect(source.get("rect", Rect2()) == expected_rect, "frame %d should resolve to the expected page-local cell" % frame_index)


func _find_character(character_id: String) -> Dictionary:
	for value in CharacterSelectData.get_characters():
		if value is Dictionary and str((value as Dictionary).get("id", "")) == character_id:
			return value
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("character_live_preview_paged_sheet_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
