extends SceneTree

# 초식 툴팁 미리보기 창 잘라내기 실창 픽셀 검사(리뷰 P2 2026-10-05: 확대한 미리보기가 창틀·툴팁 밖으로 샜다).
# 생산 경로(SmasherSkillOrbTooltipRenderer._draw_effect_preview_window → 미리보기 잘라내기 자식)를 효과 종류마다 창 하나씩
# 그리고, 같은 창을 장면 없이(바탕·창틀·빛만) 한 번 더 그린다. 두 그림은 창 안쪽 구멍 밖에서 픽셀이 완전히 같아야 한다.
# 다르면 그 픽셀 수가 장면 유출이다. 효과마다 시계를 고정해 여러 시점(기본 0.3초 간격 16시점)을 찍어 가장 크게 퍼지는 순간도 잡는다.
# 인자: --out=<dir> --scale=<float> --samples=<n> --step_ms=<int> --only=<effect_type>(한 종류만)
#       --no_clip(반증: 생산 잘라내기 자식 대신 그리기 뒤 clip 을 끄는 하위 클래스를 먼저 붙인다. 이때 유출이 0 보다 커야 한다)
# 장면이 아예 안 그려져도 유출은 0 이므로, 효과마다 구멍 안 픽셀도 장면 없음 그림과 달라야(장면이 그려졌어야) 통과한다.
# 결과 줄: [PreviewClipQA] effect=<type> max_spill_px=<n> at_ms=<t> max_inside_px=<n> / skill_tooltip_preview_clip_pixel_qa: ok|FAILED

const TooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const PreviewClipHost := preload("res://scripts/hud/skill_orb_tooltip_preview_clip_host.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActorSprites := preload("res://scripts/hud/skill_orb_tooltip_preview_actor_sprites.gd")
const SkillTooltipChrome := preload("res://scripts/hud/skill_tooltip_chrome.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")

const WINDOW_BASE := Vector2(276.0, 100.0)
const SPILL_MARGIN_BASE := 48.0
const LABEL_HEIGHT := 22.0
# 캐릭터 SKILL_DATA 밖의 미리보기. 비전초식은 공용 카탈로그에서 읽는다(_entries).
const EXTRA_EFFECTS := [
	["odins_eye_dark_swamp", "smasher", Color(0.55, 0.30, 0.85)],
]


class PreviewCell:
	extends Node2D

	var renderer: Object = null
	var window_rect := Rect2()
	var effect_type := ""
	var color := Color.WHITE
	var character := ""
	var scale_factor := 1.0

	func _draw() -> void:
		if renderer != null:
			renderer.call("_draw_effect_preview_window", self, window_rect, effect_type, color, scale_factor, character)


# 반증 전용: 생산 자식과 같은 이름으로 먼저 붙여 렌더러가 이것을 쓰게 한다. 그리기는 그대로 하고 잘라내기만 끈다.
class UnclippedPreviewClipHost:
	extends PreviewClipHost

	func _draw() -> void:
		super._draw()
		RenderingServer.canvas_item_set_clip(get_canvas_item(), false)


class StubPreview:
	extends RefCounted

	var preview_time_override_ms := -1

	func set_actor_character(_character: String) -> void:
		pass

	func draw_in_window(_canvas: CanvasItem, _rect: Rect2, _effect_type: String, _color: Color, _scale: float) -> void:
		pass


var _out_dir := ""
var _scale := 2.0
var _samples := 16
var _step_ms := 300
var _no_clip := false
var _failures: Array[String] = []
var _real: Object = null
var _stub: Object = null


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr(6)
		elif arg.begins_with("--scale="):
			_scale = float(arg.substr(8))
		elif arg.begins_with("--samples="):
			_samples = maxi(1, int(arg.substr(10)))
		elif arg.begins_with("--step_ms="):
			_step_ms = maxi(1, int(arg.substr(10)))
		elif arg == "--no_clip":
			_no_clip = true
	if _out_dir.is_empty():
		_out_dir = ProjectSettings.globalize_path("res://.godot/codex_captures/skill_tooltip_preview_clip")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _run() -> void:
	RenderingServer.set_default_clear_color(Color(0.10, 0.11, 0.13))
	_prewarm_textures()
	_real = TooltipRenderer.new()
	_stub = TooltipRenderer.new()
	_stub.set("effect_preview_renderer", StubPreview.new())
	var entries := _entries()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var only := arg.substr(7)
			entries = entries.filter(func(e: Dictionary) -> bool: return str(e["type"]) == only)
	var view: Vector2 = root.get_visible_rect().size
	var window_px := WINDOW_BASE * _scale
	var margin := SPILL_MARGIN_BASE * _scale
	var pitch := window_px + Vector2(margin * 2.0, margin * 2.0 + LABEL_HEIGHT)
	var cols := maxi(1, int(floor(view.x / pitch.x)))
	var rows := maxi(1, int(floor(view.y / pitch.y)))
	var per_page := cols * rows
	print("[PreviewClipQA] effects=%d scale=%.2f samples=%d step_ms=%d page=%dx%d no_clip=%s chrome=%s" % [entries.size(), _scale, _samples, _step_ms, cols, rows, str(_no_clip), str(SkillTooltipChrome.is_ready())])
	var results := {}
	var page := 0
	for page_start in range(0, entries.size(), per_page):
		var cells: Array = []
		for index in range(page_start, mini(entries.size(), page_start + per_page)):
			var local_index := index - page_start
			var entry: Dictionary = entries[index]
			var cell := PreviewCell.new()
			var origin := Vector2(float(local_index % cols) * pitch.x, floorf(float(local_index) / float(cols)) * pitch.y) + Vector2(margin, margin + LABEL_HEIGHT)
			cell.window_rect = Rect2(origin, window_px)
			cell.effect_type = str(entry["type"])
			cell.color = entry["color"]
			cell.character = str(entry["character"])
			cell.scale_factor = _scale
			cell.renderer = _real
			if _no_clip:
				var unclipped := UnclippedPreviewClipHost.new()
				unclipped.name = PreviewClipHost.NODE_NAME
				unclipped.visible = false
				cell.add_child(unclipped)
			root.add_child(cell)
			cells.append(cell)
		# 잘라내기 자식은 첫 그리기에서 만들어져 다음 프레임에 붙는다.
		for warm in range(2):
			await _render(cells, _real)
			await _render(cells, _stub)
		for cell in cells:
			var host := (cell as Node).get_node_or_null(NodePath(PreviewClipHost.NODE_NAME)) as CanvasItem
			if host == null or not host.is_inside_tree():
				_failures.append("%s: preview clip host was not attached" % (cell as PreviewCell).effect_type)
		for sample in range(_samples):
			var t := 1000 + sample * _step_ms
			_real.get("effect_preview_renderer").set("preview_time_override_ms", t)
			var image_a := await _render(cells, _real)
			var image_b := await _render(cells, _stub)
			var width := image_a.get_width()
			var ints_a := image_a.get_data().to_int32_array()
			var ints_b := image_b.get_data().to_int32_array()
			# 캡처는 창 픽셀, 창 사각형은 캔버스 단위다(project stretch canvas_items·expand). 판정 전에 배율을 곱한다.
			var canvas_to_px := Vector2(float(width) / view.x, float(image_a.get_height()) / view.y)
			if sample == 0 and page == 0:
				print("[PreviewClipQA] canvas_to_px=%s image=%dx%d visible=%s" % [canvas_to_px, width, image_a.get_height(), view])
			for cell in cells:
				var diff := _count_diff(ints_a, ints_b, width, image_a.get_height(), cell, canvas_to_px)
				var key: String = (cell as PreviewCell).effect_type
				var best: Dictionary = results.get(key, {"spill": -1, "at": 0, "inside": 0})
				if diff.x > int(best["spill"]):
					best["spill"] = diff.x
					best["at"] = t
				best["inside"] = maxi(int(best["inside"]), diff.y)
				results[key] = best
			if sample == 0 or sample == int(floor(float(_samples) * 0.5)):
				image_a.save_png(_out_dir.path_join("page%d_t%05d%s.png" % [page, t, "_noclip" if _no_clip else ""]))
		for cell in cells:
			(cell as Node).queue_free()
		await process_frame
		page += 1
	var total_spill := 0
	for entry in entries:
		var key := str(entry["type"])
		var result: Dictionary = results.get(key, {"spill": -1, "at": 0, "inside": 0})
		total_spill += maxi(0, int(result["spill"]))
		print("[PreviewClipQA] effect=%s max_spill_px=%d at_ms=%d max_inside_px=%d" % [key, int(result["spill"]), int(result["at"]), int(result["inside"])])
		if int(result["spill"]) != 0:
			_failures.append("%s spills %d px outside the preview window hole (t=%d ms)" % [key, int(result["spill"]), int(result["at"])])
		if int(result["inside"]) <= 0:
			_failures.append("%s drew no scene inside the preview window hole (a vacuous zero spill)" % key)
	print("[PreviewClipQA] total_spill_px=%d effects=%d evidence=%s" % [total_spill, entries.size(), _out_dir])
	for failure in _failures:
		print("[PreviewClipQA] FAIL " + failure)
	print("skill_tooltip_preview_clip_pixel_qa: %s" % ("ok" if _failures.is_empty() else "FAILED"))
	quit(0 if _failures.is_empty() else 1)


func _entries() -> Array:
	var entries: Array = []
	var seen := {}
	for pair in [["smasher", SmasherSkillConfig.SKILL_DATA], ["viper", ViperSkillConfig.SKILL_DATA], ["commando", CommandoSkillConfig.SKILL_DATA]]:
		var data_map: Dictionary = pair[1]
		for skill_name in data_map.keys():
			var data: Dictionary = data_map[skill_name]
			var effect_type := str(data.get("effect_type", ""))
			if effect_type.is_empty() or seen.has(effect_type):
				continue
			seen[effect_type] = true
			entries.append({"type": effect_type, "character": str(pair[0]), "color": data.get("color", Color.WHITE)})
	for extra in EXTRA_EFFECTS:
		if not seen.has(str(extra[0])):
			seen[str(extra[0])] = true
			entries.append({"type": str(extra[0]), "character": str(extra[1]), "color": extra[2]})
	# 비전초식: 카탈로그의 *_ID 상수마다 스킬 데이터를 읽어 vision_chosik 인 것의 effect_type 을 넣는다(새 비전초식도 자동 포함).
	var constants: Dictionary = (CommonSkillCatalog as Script).get_script_constant_map()
	for constant_name in constants.keys():
		var name_text := str(constant_name)
		if not name_text.ends_with("_ID") or name_text.ends_with("_UNLOCK_ID"):
			continue
		var skill_id := str(constants[constant_name])
		var data: Dictionary = CommonSkillCatalog.get_skill_data(skill_id)
		var effect_type := str(data.get("effect_type", ""))
		if str(data.get("name", "")) != skill_id or not bool(data.get("vision_chosik", false)) or effect_type.is_empty() or seen.has(effect_type):
			continue
		seen[effect_type] = true
		entries.append({"type": effect_type, "character": "viper", "color": data.get("color", Color.WHITE)})
	return entries


func _render(cells: Array, renderer: Object) -> Image:
	for cell in cells:
		(cell as PreviewCell).renderer = renderer
		(cell as CanvasItem).queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


# x = 창 둘레(바깥 여백까지)에서 창 안쪽 구멍을 뺀 자리의 다른 픽셀 수(유출), y = 구멍 안의 다른 픽셀 수(장면이 그려졌다는 증거).
# 행 단위로 먼저 같은지 보고, 다른 행만 픽셀을 센다.
func _count_diff(ints_a: PackedInt32Array, ints_b: PackedInt32Array, width: int, height: int, cell: PreviewCell, canvas_to_px: Vector2) -> Vector2i:
	var inner := cell.window_rect
	if SkillTooltipChrome.is_ready():
		inner = SkillTooltipChrome.get_content_rect("preview_window", cell.window_rect, cell.scale_factor)
	else:
		inner = cell.window_rect.grow(-1.0 * maxf(1.0, cell.scale_factor))
	inner = Rect2(inner.position * canvas_to_px, inner.size * canvas_to_px)
	# 구멍 경계 1px 는 잘라내기·배율 반올림 여유.
	var inner_i := Rect2i(Vector2i(floori(inner.position.x) - 1, floori(inner.position.y) - 1), Vector2i(ceili(inner.size.x) + 3, ceili(inner.size.y) + 3))
	var outer_canvas := cell.window_rect.grow(SPILL_MARGIN_BASE * cell.scale_factor - 2.0)
	var outer := Rect2(outer_canvas.position * canvas_to_px, outer_canvas.size * canvas_to_px)
	var x0 := maxi(0, floori(outer.position.x))
	var x1 := mini(width, ceili(outer.end.x))
	var y0 := maxi(0, floori(outer.position.y))
	var y1 := mini(height, ceili(outer.end.y))
	var count := 0
	var inside := 0
	for y in range(y0, y1):
		var row := y * width
		if ints_a.slice(row + x0, row + x1) == ints_b.slice(row + x0, row + x1):
			continue
		var inside_row := y >= inner_i.position.y and y < inner_i.end.y
		for x in range(x0, x1):
			if ints_a[row + x] == ints_b[row + x]:
				continue
			if inside_row and x >= inner_i.position.x and x < inner_i.end.x:
				inside += 1
			else:
				count += 1
	return Vector2i(count, inside)


func _prewarm_textures() -> void:
	var paths: Array[String] = []
	for path in ActorSprites.get_all_sheet_paths():
		paths.append(path)
	paths.append("res://assets/sprites/ball_runtime_128.png")
	for path in SkillTooltipChrome.get_prewarm_paths():
		paths.append(path)
	var loaded := 0
	for path in paths:
		if ProjectResourceLoader.load_texture(path) != null:
			loaded += 1
	print("[PreviewClipQA] prewarmed %d/%d textures" % [loaded, paths.size()])
