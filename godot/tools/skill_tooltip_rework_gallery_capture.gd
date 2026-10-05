extends SceneTree

# 초식 툴팁 재작업(2026-10-05) 검수판. 실제 툴팁 렌더러의 _draw_tooltip 과 미리보기 렌더러를 실창(Vulkan)에서
# 그려 PNG 로 남긴다. 전투 부팅 예열을 흉내 내려고 미리보기 인물 시트·공·툴팁 크롬을 ProjectResourceLoader 로
# 먼저 읽어 둔다(제품에서는 battle_resources 02단계가 같은 캐시를 채운다).
# 툴팁·미리보기 창마다 캔버스(자식 노드)를 하나씩 둔다. 미리보기 장면은 캔버스마다 붙는 잘라내기 자식에 그려지기 때문이다.
# previews 모드는 화면에 다 들어가지 않으면 쪽을 나눠 모든 종류를 남긴다(previews_p<쪽>_t<시각>.png).
# 인자: --out=<dir> --mode=tooltips|previews --scale=<float> --samples=<n> --step_ms=<int> --no_assets --chrome_atlas=<후보 PNG>

const TooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const PreviewRenderer := preload("res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")

const EXTRA_TEXTURE_PATHS := [
	"res://assets/sprites/ball_runtime_128.png",
]
const PREVIEW_CELL_BASE := Vector2(276.0, 100.0)
const PREVIEW_GAP := Vector2(10.0, 22.0)


class GalleryCell:
	extends Node2D

	var job: Callable = Callable()

	func _draw() -> void:
		if job.is_valid():
			job.call(self)

var _out_dir := ""
var _mode := "tooltips"
var _scale := 2.0
var _samples := 4
var _step_ms := 650
var _load_assets := true
var _chrome_atlas := ""
var _canvas: Node2D = null
var _cells: Array[GalleryCell] = []
var _tooltip_renderer: Object = null
var _preview_renderer: Object = null
var _time_ms := 0
var _failed := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--mode="):
			_mode = arg.substr(7)
		elif arg.begins_with("--scale="):
			_scale = float(arg.substr(8))
		elif arg.begins_with("--samples="):
			_samples = int(arg.substr(10))
		elif arg.begins_with("--step_ms="):
			_step_ms = int(arg.substr(10))
		elif arg == "--no_assets":
			_load_assets = false
		elif arg.begins_with("--chrome_atlas="):
			_chrome_atlas = arg.substr(15)
	if _out_dir.is_empty():
		_out_dir = ProjectSettings.globalize_path("res://.godot/codex_captures/skill_tooltip_rework")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _run() -> void:
	if _load_assets:
		_prewarm_textures()
	_install_candidate_chrome()
	_tooltip_renderer = TooltipRenderer.new()
	_preview_renderer = _tooltip_renderer.effect_preview_renderer
	_canvas = Node2D.new()
	_canvas.name = "GalleryCanvas"
	root.add_child(_canvas)
	RenderingServer.set_default_clear_color(Color(0.10, 0.11, 0.13))
	var pages: Array = _build_preview_pages() if _mode == "previews" else [[]]
	for page_index in range(pages.size()):
		if _mode == "previews":
			_build_preview_cells(pages[page_index])
		else:
			_build_tooltip_cells()
		# 잘라내기 자식은 첫 그리기에서 만들어져 다음 프레임에 붙는다.
		for frame in range(3):
			_redraw_cells()
			await process_frame
		for sample in range(_samples):
			_time_ms = 1000 + sample * _step_ms
			_set_time_override(_time_ms)
			_redraw_cells()
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var page_tag := "_p%d" % page_index if pages.size() > 1 else ""
			var path := _out_dir.path_join("%s%s_t%05d.png" % [_mode, page_tag, _time_ms])
			var err := image.save_png(path)
			if err != OK:
				push_error("save failed %s" % path)
				_failed = true
			print("[TooltipReworkGallery] saved %s %dx%d" % [path, image.get_width(), image.get_height()])
	print("skill_tooltip_rework_gallery_capture: %s" % ("FAILED" if _failed else "ok"))
	quit(1 if _failed else 0)


func _clear_cells() -> void:
	for cell in _cells:
		cell.queue_free()
	_cells.clear()


func _add_cell(job: Callable) -> void:
	var cell := GalleryCell.new()
	cell.job = job
	_canvas.add_child(cell)
	_cells.append(cell)


func _redraw_cells() -> void:
	for cell in _cells:
		cell.queue_redraw()


# 수락 전 후보 아틀라스는 자산 폴더에 넣지 않는다: 바깥 경로 PNG 를 읽어 제품 경로 키로 캐시에 꽂는다.
func _install_candidate_chrome() -> void:
	var chrome_path := "res://scripts/hud/skill_tooltip_chrome.gd"
	var chrome_script: Variant = load(chrome_path) if ResourceLoader.exists(chrome_path) else null
	if chrome_script == null:
		return
	if _chrome_atlas.is_empty():
		return
	var image := Image.load_from_file(_chrome_atlas)
	if image == null or image.is_empty():
		push_error("candidate atlas load failed %s" % _chrome_atlas)
		_failed = true
		return
	ProjectResourceLoader.store_texture(str(chrome_script.ATLAS_PATH), ImageTexture.create_from_image(image))
	print("[TooltipReworkGallery] candidate chrome %s" % _chrome_atlas)


func _set_time_override(time_ms: int) -> void:
	if _preview_renderer != null and "preview_time_override_ms" in _preview_renderer:
		_preview_renderer.set("preview_time_override_ms", time_ms)


func _prewarm_textures() -> void:
	var paths: Array[String] = []
	var actor_path := "res://scripts/hud/skill_orb_tooltip_preview_actor_sprites.gd"
	var actor_script: Variant = load(actor_path) if ResourceLoader.exists(actor_path) else null
	if actor_script != null:
		for path in actor_script.get_all_sheet_paths():
			paths.append(str(path))
	for path in EXTRA_TEXTURE_PATHS:
		paths.append(str(path))
	var chrome_script: Variant = load("res://scripts/hud/skill_tooltip_chrome.gd") if ResourceLoader.exists("res://scripts/hud/skill_tooltip_chrome.gd") else null
	if chrome_script != null:
		for path in chrome_script.get_prewarm_paths():
			paths.append(str(path))
	var loaded := 0
	for path in paths:
		if ProjectResourceLoader.load_texture(path) != null:
			loaded += 1
		else:
			print("[TooltipReworkGallery] missing texture %s" % path)
	print("[TooltipReworkGallery] prewarmed %d/%d textures" % [loaded, paths.size()])


func _skill_entries() -> Array:
	return [
		["viper", ViperSkillConfig.SKILL_DATA, "marshal_kick"],
		["viper", ViperSkillConfig.SKILL_DATA, "blade_rush"],
		["smasher", SmasherSkillConfig.SKILL_DATA, "drive"],
		["commando", CommandoSkillConfig.SKILL_DATA, "supply_drop"],
	]


func _build_tooltip_cells() -> void:
	_clear_cells()
	var view_size: Vector2 = root.get_visible_rect().size
	var x := 16.0
	for entry in _skill_entries():
		var character: String = entry[0]
		var data_map: Dictionary = entry[1]
		var skill_name: String = entry[2]
		if not data_map.has(skill_name):
			continue
		var skill_data: Dictionary = (data_map[skill_name] as Dictionary).duplicate(true)
		var hover_context := {
			"scale_factor": _scale,
			"view_size": view_size,
			"game_offset": Vector2(x - 10.0 * _scale, 0.0),
			"mouse_pos": Vector2(0.0, view_size.y * 0.5),
			"selected_character_type": character,
			"special_gauge": 200.0,
			"skill_state": null,
			"runtime_perk_state": null,
			"nimbus_ride": {},
		}
		_add_cell(func(target: CanvasItem) -> void: _tooltip_renderer.call("_draw_tooltip", target, hover_context, skill_data))
		x += 330.0 * _scale + 16.0


# 모든 효과 종류를 화면에 들어가는 만큼씩 쪽으로 나눈다.
func _build_preview_pages() -> Array:
	var entries: Array = []
	for character_entry in [["smasher", SmasherSkillConfig.SKILL_DATA], ["viper", ViperSkillConfig.SKILL_DATA], ["commando", CommandoSkillConfig.SKILL_DATA]]:
		var data_map: Dictionary = character_entry[1]
		for skill_name in data_map.keys():
			var data: Dictionary = data_map[skill_name]
			entries.append([str(character_entry[0]), str(skill_name), str(data.get("effect_type", "")), data.get("color", Color.WHITE)])
	var view: Vector2 = root.get_visible_rect().size
	var cell := PREVIEW_CELL_BASE * _scale
	var cols := maxi(1, int((view.x - 10.0) / (cell.x + PREVIEW_GAP.x)))
	var rows := maxi(1, int((view.y - 18.0) / (cell.y + PREVIEW_GAP.y)))
	var per_page := cols * rows
	var pages: Array = []
	for start in range(0, entries.size(), per_page):
		pages.append(entries.slice(start, mini(entries.size(), start + per_page)))
	print("[TooltipReworkGallery] previews=%d page=%dx%d pages=%d" % [entries.size(), cols, rows, pages.size()])
	return pages


func _build_preview_cells(entries: Array) -> void:
	_clear_cells()
	var cell := PREVIEW_CELL_BASE * _scale
	var cols := maxi(1, int((root.get_visible_rect().size.x - 10.0) / (cell.x + PREVIEW_GAP.x)))
	var font: Font = ThemeDB.fallback_font
	for index in range(entries.size()):
		var entry: Array = entries[index]
		@warning_ignore("integer_division")
		var pos := Vector2(10.0 + float(index % cols) * (cell.x + PREVIEW_GAP.x), 18.0 + float(index / cols) * (cell.y + PREVIEW_GAP.y))
		var rect := Rect2(pos, cell)
		_add_cell(func(target: CanvasItem) -> void:
			target.draw_rect(rect, Color(0.04, 0.06, 0.10), true)
			_tooltip_renderer.call("_draw_effect_preview_window", target, rect, str(entry[2]), entry[3], _scale, str(entry[0]))
			target.draw_string(font, pos + Vector2(2.0, -4.0), "%s/%s (%s)" % [entry[0], entry[1], entry[2]], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(0.85, 0.85, 0.80))
		)
