extends SceneTree

const VIEW_SIZE := Vector2i(1180, 760)
const OUTPUT_PATH := (
	"res://assets/art_candidates/feedback19_cd/rare_ascension/qa/"
	+ "rare_ascension_candidate_v2_runtime_1x_1180x760.png"
)
const MANIFEST_PATH := (
	"res://assets/art_candidates/feedback19_cd/rare_ascension/candidate_manifest.json"
)
const FRAME_SIZE := 128
const FRAME_COUNT := 8
const FRAME_INTERVAL_MSEC := 250
const DISPLAY_SIZE := 64.0
const RIM_INNER_RADIUS := 43.5
const INTERNAL_MOTION_MIN_PIXELS := 1000
const ALPHA_NOISE_THRESHOLD := 8.0 / 255.0

const DISPLAY_NAMES: Array[String] = [
	"합일 안정화",
	"한계 돌파",
	"이중 촉매",
	"연환병장",
	"회광환보",
	"파법호신결",
]
const CURRENT_PATHS: Array[String] = [
	"res://assets/sprites/perks/fusion_byproducts/core_stabilize_orb.png",
	"res://assets/sprites/perks/fusion_byproducts/limit_break_orb.png",
	"res://assets/sprites/perks/fusion_byproducts/dual_catalyst_orb.png",
	"res://assets/sprites/perks/fusion_byproducts/linked_arsenal_orb.png",
	"res://assets/sprites/perks/fusion_byproducts/returning_light_step_orb.png",
	"res://assets/sprites/perks/fusion_byproducts/spellbreaker_guard_orb.png",
]
const SHEET_PATHS: Array[String] = [
	"res://assets/art_candidates/feedback19_cd/rare_ascension/core_stabilize_icon_sheet_candidate_v2.png",
	"res://assets/art_candidates/feedback19_cd/rare_ascension/limit_break_icon_sheet_candidate_v2.png",
	"res://assets/art_candidates/feedback19_cd/rare_ascension/dual_catalyst_icon_sheet_candidate_v1.png",
	"res://assets/art_candidates/feedback19_cd/rare_ascension/linked_arsenal_icon_sheet_candidate_v1.png",
	"res://assets/art_candidates/feedback19_cd/rare_ascension/returning_light_step_icon_sheet_candidate_v2.png",
	"res://assets/art_candidates/feedback19_cd/rare_ascension/spellbreaker_guard_icon_sheet_candidate_v1.png",
]
const CORE_V1_PATH := (
	"res://assets/art_candidates/feedback19_cd/rare_ascension/"
	+ "core_stabilize_icon_sheet_candidate_v1.png"
)
const RETURNING_LIGHT_V1_PATH := (
	"res://assets/art_candidates/feedback19_cd/rare_ascension/"
	+ "returning_light_step_icon_sheet_candidate_v1.png"
)


class CandidateCanvas:
	extends Node2D

	var current_textures: Array[Texture2D] = []
	var sheet_textures: Array[Texture2D] = []
	var draw_count := 0
	var animation_frame := 0
	var frames_seen: Dictionary = {}
	var animation_enabled := true

	func _process(_delta: float) -> void:
		if not animation_enabled:
			return
		var next_frame := int(Time.get_ticks_msec() / FRAME_INTERVAL_MSEC) % FRAME_COUNT
		if next_frame == animation_frame:
			return
		animation_frame = next_frame
		frames_seen[animation_frame] = true
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("080b12"))
		draw_string(
			ThemeDB.fallback_font,
			Vector2(24.0, 38.0),
			"피드백19 CD-2 희귀 상승무공 후보 v2 - 64px 1:1 Vulkan 재제출",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			24,
			Color("f5d484")
		)
		_draw_header("현재", 164.0)
		for frame in range(FRAME_COUNT):
			_draw_header("F%d" % (frame + 1), 260.0 + float(frame) * 88.0)
		_draw_header("정적", 1020.0)
		_draw_header("루프", 1092.0)
		for row in range(DISPLAY_NAMES.size()):
			var y := 76.0 + float(row) * 110.0
			var row_color := Color(0.07, 0.09, 0.14, 0.98)
			draw_rect(Rect2(16.0, y - 8.0, 1148.0, 96.0), row_color)
			draw_rect(
				Rect2(16.0, y - 8.0, 1148.0, 96.0),
				Color(0.30, 0.46, 0.78, 0.65),
				false,
				1.0
			)
			draw_string(
				ThemeDB.fallback_font,
				Vector2(28.0, y + 40.0),
				DISPLAY_NAMES[row],
				HORIZONTAL_ALIGNMENT_LEFT,
				120.0,
				18,
				Color("e8edf5")
			)
			draw_texture_rect(
				current_textures[row],
				Rect2(164.0, y, DISPLAY_SIZE, DISPLAY_SIZE),
				false
			)
			for frame in range(FRAME_COUNT):
				var target := Rect2(
					260.0 + float(frame) * 88.0,
					y,
					DISPLAY_SIZE,
					DISPLAY_SIZE
				)
				var source := Rect2(
					float(frame * FRAME_SIZE),
					0.0,
					float(FRAME_SIZE),
					float(FRAME_SIZE)
				)
				draw_texture_rect_region(sheet_textures[row], target, source)
			var static_source := Rect2(0.0, 0.0, FRAME_SIZE, FRAME_SIZE)
			draw_texture_rect_region(
				sheet_textures[row],
				Rect2(1036.0, y + 16.0, 32.0, 32.0),
				static_source
			)
			var loop_source := Rect2(
				float(animation_frame * FRAME_SIZE),
				0.0,
				float(FRAME_SIZE),
				float(FRAME_SIZE)
			)
			draw_texture_rect_region(
				sheet_textures[row],
				Rect2(1092.0, y, DISPLAY_SIZE, DISPLAY_SIZE),
				loop_source
			)
		draw_count += 1

	func _draw_header(text: String, x: float) -> void:
		draw_string(
			ThemeDB.fallback_font,
			Vector2(x, 62.0),
			text,
			HORIZONTAL_ALIGNMENT_CENTER,
			64.0,
			15,
			Color("b8c5dc")
		)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		return
	var manifest_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(MANIFEST_PATH)
	)
	if not (manifest_value is Dictionary):
		_fail("candidate manifest failed to load")
		return
	var manifest := manifest_value as Dictionary
	if (
		str(manifest.get("status", "")) != "approval_pending"
		or bool(manifest.get("runtime_wiring", true))
	):
		_fail("candidate approval boundary must remain pending and unwired")
		return
	var manifest_candidates: Variant = manifest.get("candidates", [])
	if not (manifest_candidates is Array) or (manifest_candidates as Array).size() != 6:
		_fail("candidate manifest must contain six rare ascension icons")
		return
	var sheet_paths: Array[String] = SHEET_PATHS.duplicate()
	var negative_fixture := _negative_fixture()
	if negative_fixture == "core_rim":
		sheet_paths[0] = CORE_V1_PATH
	elif negative_fixture == "alpha_cleanup":
		sheet_paths[4] = RETURNING_LIGHT_V1_PATH
	if not negative_fixture.is_empty():
		print(
			"feedback19_cd_rare_ascension_candidate_visual_qa: negative_fixture=%s"
			% negative_fixture
		)
	var current_textures: Array[Texture2D] = []
	var sheet_textures: Array[Texture2D] = []
	var sheet_images: Array[Image] = []
	for path in CURRENT_PATHS:
		var current_image := _load_source_image(path)
		if current_image == null:
			return
		current_textures.append(ImageTexture.create_from_image(current_image))
	for path in sheet_paths:
		var sheet_image := _load_source_image(path)
		if sheet_image == null:
			return
		if sheet_image.get_size() != Vector2i(FRAME_SIZE * FRAME_COUNT, FRAME_SIZE):
			_fail("candidate sheet geometry mismatch: %s" % path)
			return
		sheet_images.append(sheet_image)
		sheet_textures.append(ImageTexture.create_from_image(sheet_image))
	if not _assert_frozen_rim(sheet_images[0], "core_stabilize"):
		return
	if not _assert_frozen_rim(sheet_images[1], "limit_break"):
		return
	if not _assert_alpha_cleanup(sheet_images[1], 121, "limit_break"):
		return
	if not _assert_alpha_cleanup(sheet_images[4], 123, "returning_light_step"):
		return
	if not _assert_single_visible_component(sheet_images[1], "limit_break"):
		return
	if not _assert_single_visible_component(sheet_images[4], "returning_light_step"):
		return
	for index in range(sheet_images.size()):
		if not _assert_internal_motion(sheet_images[index], DISPLAY_NAMES[index]):
			return
		if not _assert_static_lod(sheet_images[index], DISPLAY_NAMES[index]):
			return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_PATH.get_base_dir())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CandidateCanvas.new()
	canvas.current_textures = current_textures
	canvas.sheet_textures = sheet_textures
	viewport.add_child(canvas)
	canvas.frames_seen[canvas.animation_frame] = true
	canvas.queue_redraw()
	var start_msec := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start_msec < FRAME_INTERVAL_MSEC * 4:
		await process_frame
	await RenderingServer.frame_post_draw
	if canvas.frames_seen.size() < 4:
		_fail("candidate loop did not advance through four frames")
		return
	canvas.animation_enabled = false
	canvas.animation_frame = 0
	canvas.queue_redraw()
	for _settle_frame in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := viewport.get_texture().get_image()
	if capture == null or capture.is_empty():
		_fail("candidate capture was empty")
		return
	if canvas.draw_count <= 0:
		_fail("candidate canvas was not drawn")
		return
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_PATH)
	if capture.save_png(absolute_output) != OK:
		_fail("candidate capture save failed")
		return
	print("feedback19_cd_rare_ascension_candidate_visual_qa: rim_lock=ok core=8/8 limit=8/8")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: alpha_cleanup=ok limit_break returning_light_step")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: internal_motion=ok sheets=6 frames=8")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: candidate_frame_advancement=ok frames_seen=%d" % canvas.frames_seen.size())
	print("feedback19_cd_rare_ascension_candidate_visual_qa: runtime_1x=ok icon_px=64 vulkan=ok")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: static_lod=ok frame=0 icon_px=32")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: runtime_wiring=absent approval=pending")
	print("feedback19_cd_rare_ascension_candidate_visual_qa: evidence=%s" % absolute_output)
	print("feedback19_cd_rare_ascension_candidate_visual_qa: ok")
	quit(0)


func _load_source_image(path: String) -> Image:
	var image := Image.new()
	var error := image.load(ProjectSettings.globalize_path(path))
	if error != OK or image.is_empty():
		_fail("source image load failed: %s" % path)
		return null
	return image


func _negative_fixture() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--negative-fixture="):
			return argument.trim_prefix("--negative-fixture=")
	return ""


func _assert_frozen_rim(image: Image, label: String) -> bool:
	var radius_squared := RIM_INNER_RADIUS * RIM_INNER_RADIUS
	for frame in range(1, FRAME_COUNT):
		for y in range(FRAME_SIZE):
			for x in range(FRAME_SIZE):
				var delta := Vector2(float(x) - 63.5, float(y) - 63.5)
				if delta.length_squared() < radius_squared:
					continue
				if image.get_pixel(frame * FRAME_SIZE + x, y) != image.get_pixel(x, y):
					_fail("%s outer rim differs in frame %d" % [label, frame + 1])
					return false
	return true


func _assert_alpha_cleanup(image: Image, start_y: int, label: String) -> bool:
	for frame in range(FRAME_COUNT):
		for y in range(start_y, FRAME_SIZE):
			for x in range(FRAME_SIZE):
				if image.get_pixel(frame * FRAME_SIZE + x, y).a > 0.0:
					_fail("%s retained bottom alpha in frame %d" % [label, frame + 1])
					return false
	return true


func _assert_single_visible_component(image: Image, label: String) -> bool:
	for frame in range(FRAME_COUNT):
		var visited := PackedByteArray()
		visited.resize(FRAME_SIZE * FRAME_SIZE)
		var component_count := 0
		for y in range(FRAME_SIZE):
			for x in range(FRAME_SIZE):
				var pixel_index := y * FRAME_SIZE + x
				if visited[pixel_index] != 0:
					continue
				visited[pixel_index] = 1
				if image.get_pixel(frame * FRAME_SIZE + x, y).a <= ALPHA_NOISE_THRESHOLD:
					continue
				component_count += 1
				var queue: Array[int] = [pixel_index]
				var queue_index := 0
				while queue_index < queue.size():
					var packed := queue[queue_index]
					queue_index += 1
					var pixel_x := packed % FRAME_SIZE
					var pixel_y := int(packed / FRAME_SIZE)
					for offset_y in range(-1, 2):
						for offset_x in range(-1, 2):
							if offset_x == 0 and offset_y == 0:
								continue
							var next_x := pixel_x + offset_x
							var next_y := pixel_y + offset_y
							if (
								next_x < 0
								or next_x >= FRAME_SIZE
								or next_y < 0
								or next_y >= FRAME_SIZE
							):
								continue
							var next_index := next_y * FRAME_SIZE + next_x
							if visited[next_index] != 0:
								continue
							visited[next_index] = 1
							if (
								image.get_pixel(frame * FRAME_SIZE + next_x, next_y).a
								> ALPHA_NOISE_THRESHOLD
							):
								queue.append(next_index)
		if component_count != 1:
			_fail(
				"%s frame %d retained %d visible components"
				% [label, frame + 1, component_count]
			)
			return false
	return true


func _assert_internal_motion(image: Image, label: String) -> bool:
	var radius_squared := RIM_INNER_RADIUS * RIM_INNER_RADIUS
	for frame in range(1, FRAME_COUNT):
		var changed_pixels := 0
		for y in range(FRAME_SIZE):
			for x in range(FRAME_SIZE):
				var delta := Vector2(float(x) - 63.5, float(y) - 63.5)
				if delta.length_squared() >= radius_squared:
					continue
				var first := image.get_pixel(x, y)
				var current := image.get_pixel(frame * FRAME_SIZE + x, y)
				if maxf(first.a, current.a) < 0.25:
					continue
				var color_delta := (
					absf(first.r - current.r)
					+ absf(first.g - current.g)
					+ absf(first.b - current.b)
				)
				if color_delta > 0.12:
					changed_pixels += 1
		if changed_pixels < INTERNAL_MOTION_MIN_PIXELS:
			_fail("%s frame %d lost internal animation" % [label, frame + 1])
			return false
	return true


func _assert_static_lod(image: Image, label: String) -> bool:
	var static_frame := image.get_region(Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE))
	static_frame.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	var visible_pixels := 0
	for y in range(static_frame.get_height()):
		for x in range(static_frame.get_width()):
			if static_frame.get_pixel(x, y).a > 0.15:
				visible_pixels += 1
	if visible_pixels < 120:
		_fail("%s static LOD became unreadable" % label)
		return false
	return true


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
