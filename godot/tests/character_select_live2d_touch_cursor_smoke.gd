extends SceneTree

const TouchCursor := preload("res://scripts/ui/character_select_live2d_touch_cursor.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")

var _failure_count := 0


class PreviewProbe:
	extends Control

	func is_point_in_live2d_region(local_position: Vector2, region: Rect2) -> bool:
		if size.x <= 0.0 or size.y <= 0.0:
			return false
		var normalized := Vector2(local_position.x / size.x, local_position.y / size.y)
		return region.has_point(normalized)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(FileAccess.file_exists(TouchCursor.CURSOR_TEXTURE_PATH), "touch-hand cursor SVG should exist")
	var cursor_texture := load(TouchCursor.CURSOR_TEXTURE_PATH) as Texture2D
	_expect(cursor_texture != null, "touch-hand cursor SVG should import as Texture2D")
	if cursor_texture != null:
		_expect(cursor_texture.get_size() == Vector2(48.0, 48.0), "touch-hand cursor should remain 48x48")
	_expect(
		FileAccess.file_exists(TouchCursor.CHEST_HOVER_CURSOR_TEXTURE_PATH),
		"chest-hover touch cursor SVG should exist"
	)
	var chest_cursor_texture := load(TouchCursor.CHEST_HOVER_CURSOR_TEXTURE_PATH) as Texture2D
	_expect(chest_cursor_texture != null, "chest-hover touch cursor SVG should import as Texture2D")
	if chest_cursor_texture != null:
		_expect(
			chest_cursor_texture.get_size() == Vector2(48.0, 48.0),
			"chest-hover touch cursor should remain 48x48"
		)
	if cursor_texture != null and chest_cursor_texture != null:
		var cursor_image := cursor_texture.get_image()
		var chest_cursor_image := chest_cursor_texture.get_image()
		_expect(
			cursor_image.get_data() != chest_cursor_image.get_data(),
			"chest-hover cursor should use distinct imported pixels"
		)
		_expect(
			_average_visible_red_bias(chest_cursor_image) >
			_average_visible_red_bias(cursor_image) + 0.10,
			"chest-hover cursor should be clearly redder than the normal hand"
		)
	_expect(TouchCursor.CURSOR_HOTSPOT == Vector2(22.0, 4.0), "cursor hotspot should align with the fingertip")

	_expect(
		TouchCursor.should_activate("ufo_player", false, true, true, false),
		"Han Miryang Live2D hover should activate the touch-hand cursor"
	)
	_expect(
		TouchCursor.should_activate("soldier", false, true, true, false),
		"Horan Live2D hover should activate the shared touch-hand cursor"
	)
	_expect(
		TouchCursor.should_activate("serin", false, true, true, false),
		"every other selected Live2D character should use the shared touch-hand cursor"
	)
	_expect(
		not TouchCursor.should_activate("", false, true, true, false),
		"an empty character selection must keep the normal cursor"
	)
	_expect(
		not TouchCursor.should_activate("ufo_player", true, true, true, false),
		"confirm intro must suppress the touch-hand cursor"
	)
	_expect(
		not TouchCursor.should_activate("ufo_player", false, true, false, false),
		"empty preview space must keep the normal cursor"
	)
	_expect(
		TouchCursor.should_activate("ufo_player", false, true, false, true),
		"an active cursor should remain stable while the click reaction replaces the idle sheet"
	)
	_expect(
		not TouchCursor.should_activate("ufo_player", false, false, true, true),
		"a hidden preview must restore the normal cursor"
	)
	_verify_production_update_chest_hover()

	var screen_source := FileAccess.get_file_as_string("res://scripts/ui/character_select_screen.gd")
	_expect(screen_source.contains("CharacterSelectLive2DTouchCursor.new()"), "character select should own the cursor controller")
	_expect(screen_source.contains("_live2d_touch_cursor.setup(self)"), "character select should install the cursor during setup")
	_expect(screen_source.contains("_live2d_touch_cursor.update("), "character select should update the cursor from the production hover path")
	_expect(screen_source.contains("_live2d_touch_cursor.teardown(self)"), "character select should restore the cursor on teardown")
	_expect(CharacterSelectScreen != null, "character-select screen should parse with cursor wiring")
	_finish()


func _verify_production_update_chest_hover() -> void:
	var owner := Control.new()
	owner.size = Vector2(240.0, 180.0)
	root.add_child(owner)
	var preview := PreviewProbe.new()
	preview.position = Vector2(20.0, 20.0)
	preview.size = Vector2(100.0, 100.0)
	owner.add_child(preview)
	var preview_rect := Rect2(preview.position, preview.size)
	var character := {
		"id": "viper",
		"chest_click_hit_rect": Rect2(0.20, 0.34, 0.42, 0.20),
		"chest_click_motion_sheet_path": "res://test/chest_motion.png",
	}
	var cursor := TouchCursor.new()
	cursor.setup(owner)
	cursor.update(owner, preview, character, Vector2(90.0, 90.0), preview_rect, false)
	_expect(cursor.is_active(), "ordinary Live2D hover should keep the touch cursor active")
	_expect(not cursor.is_chest_hover(), "ordinary Live2D hover should keep the normal hand color")
	cursor.update(owner, preview, character, Vector2(50.0, 62.0), preview_rect, false)
	_expect(cursor.is_chest_hover(), "production update should tint the hand over the chest hit rect")
	cursor.update(owner, preview, character, Vector2(50.0, 62.0), preview_rect, true)
	_expect(not cursor.is_chest_hover(), "an interaction lock should clear the chest tint")
	character["chest_click_motion_disabled"] = true
	cursor.update(owner, preview, character, Vector2(50.0, 62.0), preview_rect, false)
	_expect(cursor.is_active(), "a disabled chest reaction should still allow ordinary Live2D hover")
	_expect(not cursor.is_chest_hover(), "a disabled chest reaction must not advertise a red chest hover")
	cursor.teardown(owner)
	owner.queue_free()


func _average_visible_red_bias(image: Image) -> float:
	if image == null or image.is_empty():
		return -1.0
	var total := 0.0
	var visible_pixels := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if color.a <= 0.05:
				continue
			total += color.r - (color.g + color.b) * 0.5
			visible_pixels += 1
	return total / float(maxi(1, visible_pixels))


func _finish() -> void:
	if _failure_count > 0:
		quit(1)
		return
	print("character_select_live2d_touch_cursor_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failure_count += 1
	push_error(message)
