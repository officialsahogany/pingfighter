extends SceneTree

# Windowed Vulkan evidence for the Hwangyeokjeon Guardian Spirit roster.
# Baekrin and Nekuring are intentionally absent from this capture.

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(1920, 1080)
const OUTPUT_DIR := "res://../images/guardian_spirit_hwangyeokjeon_roster_redesign/qa/godot"
const MANIFEST_PATH := "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/runtime_asset_manifest.json"
const PETS := [
	{"id": "maribo", "name": "마리보"},
	{"id": "lunabi", "name": "달벳"},
	{"id": "milkring", "name": "밀쿠"},
	{"id": "volty", "name": "볼탄"},
	{"id": "lumion", "name": "벼락여우"},
	{"id": "orbi", "name": "세라비"},
	{"id": "red_dragon", "name": "파루키라스"},
	{"id": "koyora", "name": "살각시"},
	{"id": "monkeyring", "name": "빠나몽"},
	{"id": "rabi", "name": "모락모랑"},
	{"id": "onimaru", "name": "방망깨비"},
	{"id": "rahoset", "name": "라호세트"},
	{"id": "orosha", "name": "오로샤"},
]


class RosterCanvas:
	extends Node2D

	var entries: Array[Dictionary] = []
	var visual_key := "cutin_anim"
	var heading := "환격전 수호령 · 등장 연출"

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("07141d"), true)
		draw_circle(Vector2(960.0, 544.0), 510.0, Color(0.10, 0.27, 0.31, 0.28))
		draw_circle(Vector2(960.0, 544.0), 455.0, Color(0.05, 0.11, 0.17, 0.96))
		draw_string(ThemeDB.fallback_font, Vector2(64.0, 58.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, Color("f4ddb0"))
		for index in range(entries.size()):
			_draw_entry(index, entries[index])

	func _draw_entry(index: int, entry: Dictionary) -> void:
		var column := index % 4
		var row := int(index / 4)
		var card := Rect2(48.0 + column * 468.0, 86.0 + row * 242.0, 448.0, 224.0)
		draw_style_box(_card_style(index), card)
		var texture: Texture2D = entry.get("texture") as Texture2D
		var cols := int(entry.get("cols", 1))
		var rows := int(entry.get("rows", 1))
		var frame_count := int(entry.get("frame_count", 1))
		var sample_frame := mini(frame_count - 1, maxi(0, int(round(float(frame_count - 1) * 0.28))))
		var source_size := texture.get_size() / Vector2(float(cols), float(rows))
		var source := Rect2(
			Vector2(float(sample_frame % cols), float(int(sample_frame / cols))) * source_size,
			source_size
		)
		var art_rect := Rect2(card.position + Vector2(12.0, 12.0), Vector2(250.0, 200.0))
		draw_texture_rect_region(texture, art_rect, source)
		draw_string(
			ThemeDB.fallback_font,
			card.position + Vector2(275.0, 82.0),
			str(entry.get("name", "")),
			HORIZONTAL_ALIGNMENT_LEFT,
			156.0,
			24,
			Color("fff2d2")
		)
		draw_string(
			ThemeDB.fallback_font,
			card.position + Vector2(275.0, 115.0),
			str(entry.get("id", "")),
			HORIZONTAL_ALIGNMENT_LEFT,
			156.0,
			15,
			Color(0.61, 0.78, 0.80)
		)
		draw_string(
			ThemeDB.fallback_font,
			card.position + Vector2(275.0, 145.0),
			"%s · %d/%d" % [visual_key, sample_frame + 1, frame_count],
			HORIZONTAL_ALIGNMENT_LEFT,
			156.0,
			13,
			Color(0.64, 0.67, 0.70)
		)

	func _card_style(index: int) -> StyleBoxFlat:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.055, 0.105, 0.14, 0.96)
		style.border_color = Color("b68a47") if index % 2 == 0 else Color("4f9090")
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		return style


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("guardian_spirit_hwangyeokjeon_roster_capture requires a windowed display server")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("guardian_spirit_hwangyeokjeon_roster_capture requires the Vulkan mobile renderer")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create Guardian Spirit capture directory")
		quit(1)
		return
	if not await _capture_roster("cutin_anim", "환격전 수호령 · 등장 연출", output_dir.path_join("guardian_spirit_cutin_runtime_vulkan.png")):
		quit(1)
		return
	if not await _capture_roster("companion_idle", "환격전 수호령 · 전투 동행", output_dir.path_join("guardian_spirit_companion_runtime_vulkan.png")):
		quit(1)
		return
	print("guardian_spirit_hwangyeokjeon_roster_capture: ok")
	print("guardian_spirit_hwangyeokjeon_roster_capture: evidence=", output_dir)
	quit(0)


func _capture_roster(visual_key: String, heading: String, output_path: String) -> bool:
	var manifest_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (manifest_value is Dictionary):
		push_error("failed to parse Guardian Spirit runtime asset manifest")
		return false
	var pet_specs: Dictionary = (manifest_value as Dictionary).get("pets", {})
	var entries: Array[Dictionary] = []
	for pet_value in PETS:
		var pet := pet_value as Dictionary
		var pet_id := str(pet.get("id", ""))
		var path := LingpetCatalog.get_visual_path(pet_id, visual_key)
		if path == "" and visual_key == "companion_idle":
			path = LingpetCatalog.get_visual_path(pet_id, "companion_walk")
		# The cut-in sources are archival 7168px sheets. Read the display-matched
		# imported texture so QA exercises the same 768px/cell path as gameplay
		# instead of decoding every raw PNG into RAM.
		var texture := ProjectResourceLoader.load_imported_texture(path, "", "")
		if texture == null:
			push_error("failed to load %s for %s: %s" % [visual_key, pet_id, path])
			return false
		var group_key := "cutin" if visual_key == "cutin_anim" else "companion"
		var pet_spec: Dictionary = pet_specs.get(pet_id, {})
		var group_spec: Dictionary = pet_spec.get(group_key, {})
		entries.append({
			"id": pet_id,
			"name": str(pet.get("name", "")),
			"texture": texture,
			"cols": int(group_spec.get("cols", 1)),
			"rows": int(group_spec.get("rows", 1)),
			"frame_count": int(group_spec.get("frames", 1)),
		})
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := RosterCanvas.new()
	canvas.entries = entries
	canvas.visual_key = visual_key
	canvas.heading = heading
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(output_path) != OK:
		push_error("failed to save Guardian Spirit render capture: %s" % output_path)
		viewport.queue_free()
		return false
	viewport.queue_free()
	await process_frame
	return true
