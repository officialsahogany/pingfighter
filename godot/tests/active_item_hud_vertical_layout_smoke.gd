extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/hud/active_item_hud_layout.gd")
const Interaction := preload("res://scripts/hud/active_item_hud_interaction_controller.gd")
const TrayPanel := preload("res://scripts/hud/active_item_hud_panel_renderer.gd")
const Renderer := preload("res://scripts/hud/active_item_hud_renderer.gd")
const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
var _failures: Array[String] = []

func _init() -> void:
	_verify_reference_art()
	var builder := Layout.new()
	var interaction := Interaction.new()
	for scale: float in [1.0, 1920.0 / 1334.0, 2560.0 / 1334.0]:
		var offset := Vector2(0, 80)
		var size := Vector2(Policy.STAGE1_PLAYFIELD_WIDTH, 750) * scale
		var layout := builder.build_layout(Vector2(size.x, size.y + 160), offset, size, Policy.STAGE1_PLAYFIELD_WIDTH, 5, 3)
		_expect(layout.orientation == "vertical", "wide vertical")
		_expect(is_equal_approx(layout.main_box_rect.end.x, offset.x + (Policy.STAGE1_PLAYFIELD_WIDTH - 34.0) * scale), "tray right edge")
		_expect(layout.overflow_box_rect.position.y >= layout.main_box_rect.end.y, "overflow below main")
		for i in range(5):
			var rect: Rect2 = layout.slot_rects[i]
			_expect(is_equal_approx(rect.position.x, layout.slot_rects[0].position.x), "vertical x")
			if i > 0:
				_expect(rect.position.y > layout.slot_rects[i - 1].end.y, "separate increasing y")
			_expect(interaction.resolve_hovered_slot(layout, 5, rect.get_center()) == i, "production hit test follows rendered slot")
			_expect(interaction.resolve_hovered_slot(layout, 5, rect.position - Vector2.ONE) == -1, "gap is not a slot")
		var empty := builder.build_layout(Vector2(size.x, size.y + 160), offset, size, Policy.STAGE1_PLAYFIELD_WIDTH, 0, 3)
		_expect(empty.slot_rects.size() == 3 and not empty.overflow_visible, "empty sockets still visible")
	var old := builder.build_layout(Vector2(1280, 800), Vector2(260, 25), Vector2(760, 750), 760.0, 3, 3)
	_expect(old.orientation == "horizontal", "760 horizontal")
	_expect(old.main_box_rect == Rect2(571, 777, 138, 50), "760 original panel exact")
	_expect(old.slot_rects == [Rect2(575, 781, 42, 42), Rect2(619, 781, 42, 42), Rect2(663, 781, 42, 42)], "760 original slot rectangles")
	_finish()


func _verify_reference_art() -> void:
	var path := TexturePaths.ACTIVE_ITEM_TRAY_FRAME_TEXTURE_PATH
	_expect(FileAccess.file_exists(path + ".import"), "tray has an exportable import sidecar")
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null and image.get_size() == Vector2i(1024, 1536), "tray retains the measured source size")
	if image != null:
		_expect(image.get_pixel(0, 0).a == 0 and image.get_pixel(1023, 1535).a == 0, "tray exterior is transparent")
		_expect(image.get_pixel(512, 750).a > 0.98, "quiet dark interior hides the field below the slots")
	var count := 0
	for spec: Dictionary in Resources.new()._get_core_texture_specs():
		if str(spec.get("path", "")) == path:
			count += 1
			_expect(bool(spec.get("prefer_imported", false)), "tray joins compressed core prewarm")
	_expect(count == 1, "tray is prewarmed once")
	Loader.evict_cached_texture(path)
	_expect(TrayPanel.get_frame_texture() == null, "missing cache leaves the procedural fallback reachable without loading")
	var texture := Loader.load_imported_texture(path)
	_expect(texture is CompressedTexture2D and TrayPanel.get_frame_texture() == texture, "panel reads the imported prewarmed texture")
	_expect("frame_texture" in Renderer.PANEL_FIELDS, "retained panel invalidates on cache eviction/restoration")
	var builder := Layout.new()
	var panel := TrayPanel.new()
	for capacity in range(1, 9):
		var layout: Dictionary = builder.build_layout(Vector2(1334, 750), Vector2.ZERO, Vector2(1334, 750), 1334, capacity, capacity)
		var slices: Array[Dictionary] = panel.get_art_slices(layout.main_box_rect)
		_expect(slices.size() == (7 if capacity == 8 else 3), "capacity-specific flower/compact rail slices")
		var bounds := Rect2()
		for piece: Dictionary in slices:
			var target: Rect2 = piece.target
			_expect(target.has_area(), "no inverted or empty slice")
			_expect(Rect2(Vector2.ZERO, TrayPanel.SOURCE_SIZE).encloses(piece.source), "slices remain inside authored pixels")
			bounds = bounds.merge(target) if bounds.has_area() else target
		_expect(Rect2(0, 0, 1334, 750).encloses(bounds), "tray art stays on screen")
		_expect(bounds.position.y > 208.0 and bounds.end.y < 574.0, "expanded tray clears both neighboring orb ornaments")
		for slot: Rect2 in layout.slot_rects:
			_expect(bounds.encloses(slot), "art encloses every unchanged live slot")
		_expect(panel.get_art_slices(layout.main_box_rect) == slices, "unchanged geometry reuses its slices")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _failures.is_empty():
		print("active_item_hud_vertical_layout_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
