extends SceneTree

const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const CharacterInfoOverlayTextureDrawer := preload(
	"res://scripts/hud/character_info_overlay_texture_drawer.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)

const VIEW_SIZE := Vector2i(420, 260)
const LUCKY_POUCH_PATH := "res://assets/sprites/items/lucky_pouch_icon_hq_v1.png"
const BANANA_MASTER_PATH := "res://assets/sprites/perks/banana_master_perk_icon.png"
const ASSET_CONTRACTS := {
	"lucky_pouch": {
		"path": LUCKY_POUCH_PATH,
		"sha256": "51B2983A2E00D982B8177523FCB67B9BB4252518E4E44EEDD54F93FCB0BE98B8",
		"min_small_alpha": 250,
		"min_small_bbox": Vector2i(19, 20),
		"min_ivory": 8,
	},
	"banana_master": {
		"path": BANANA_MASTER_PATH,
		# 5ce1e4f8e / mugong_hanji_20260919/final_manifest.json approved export.
		"sha256": "F3E831E6EA6310E793B419E931CE1F7F0A00FBB11C8AA21714CBE1DE2E4378B9",
		"min_small_alpha": 350,
		"min_small_bbox": Vector2i(22, 22),
		"min_yellow": 30,
	},
}


class TrackingIconRenderer:
	extends RefCounted

	var production: Object = RuntimePerkIconRenderer.new()
	var banana_calls := 0
	var banana_drawn := false

	func begin_frame() -> void:
		banana_calls = 0
		banana_drawn = false

	func draw_icon(
		canvas: CanvasItem,
		skill_id: String,
		rect: Rect2,
		alpha: float = 1.0,
		active: bool = true
	) -> bool:
		var drawn := bool(production.draw_icon(canvas, skill_id, rect, alpha, active))
		if skill_id == "banana_master":
			banana_calls += 1
			banana_drawn = drawn
		return drawn


class PerkGridProbe:
	extends Node2D

	var icon_renderer := TrackingIconRenderer.new()
	var draw_count := 0
	var banana_calls := 0
	var banana_drawn := false
	var rim_pass_count := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.04, 0.06, 0.09))
		var cell := Rect2(155.0, 66.0, 110.0, 110.0)
		var visible_indices: Array[int] = [0]
		var draw_ids: Array[String] = ["banana_master"]
		var draw_colors: Array[Color] = [Color(1.0, 220.0 / 255.0, 60.0 / 255.0)]
		var border_colors: Array[Color] = [Color(1.0, 220.0 / 255.0, 60.0 / 255.0, 0.92)]
		var hover_colors: Array[Color] = [Color(1.0, 235.0 / 255.0, 96.0 / 255.0, 1.0)]
		var level_texts: Array[String] = [""]
		var level_colors: Array[Color] = [Color(1.0, 0.84, 0.42)]
		var hover_texts: Array[String] = [""]
		icon_renderer.begin_frame()
		CharacterInfoOverlayTextureDrawer.set_mugong_seal_rim_trace_enabled_for_tests(
			true
		)
		CharacterInfoOverlayPerkPresenter.draw_grid_cells(
			self,
			ThemeDB.fallback_font,
			{},
			visible_indices,
			-1,
			icon_renderer,
			true,
			[cell],
			[Rect2(cell.position + Vector2(2.0, 2.0), Vector2(106.0, 97.0))],
			[cell.get_center().x],
			[cell.end.y - 4.0],
			draw_ids,
			draw_colors,
			border_colors,
			hover_colors,
			level_texts,
			level_colors,
			hover_texts,
			hover_texts,
			hover_texts,
			{},
			16,
			24,
			Color(0.06, 0.08, 0.11, 0.96),
			Callable(),
			Callable(),
			Callable(self, "_draw_text_centered_xy"),
			Callable()
		)
		banana_calls = icon_renderer.banana_calls
		banana_drawn = icon_renderer.banana_drawn
		rim_pass_count = (
			CharacterInfoOverlayTextureDrawer
			.get_mugong_seal_rim_draw_count_for_tests()
		)
		CharacterInfoOverlayTextureDrawer.set_mugong_seal_rim_trace_enabled_for_tests(
			false
		)
		draw_count += 1

	func _draw_text_centered_xy(
		canvas: CanvasItem,
		font: Font,
		text: String,
		center_x: float,
		center_y: float,
		size: int,
		color: Color
	) -> void:
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
		canvas.draw_string(
			font,
			Vector2(center_x - text_size.x * 0.5, center_y + text_size.y * 0.34),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			size,
			color
		)


class ShopProbe:
	extends Node2D

	var renderer: Object
	var action: Dictionary
	var draw_count := 0
	var receipt: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.04, 0.06, 0.09))
		receipt = renderer.draw_tower_node_card(
			self,
			action,
			Rect2(86.0, 72.0, 248.0, 116.0),
			false,
			null,
			0,
			null
		)
		draw_count += 1


var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_promoted_assets()
	_verify_vram_imports()
	_verify_runtime_maps()
	await _verify_production_draw_paths()
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print(
			"feedback17_y_approved_icon_wiring_seal: "
			+ "promoted=2 vram=2 size=256 small_readability=24 "
			+ "shop_source=approved_imagegen_v1 banana_png_first=1 "
			+ "mugong_rim=underlay1+foreground1 baked_gold_rim=0"
		)
		print("feedback17_y_approved_icon_wiring_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_promoted_assets() -> void:
	for asset_id_value in ASSET_CONTRACTS.keys():
		var asset_id := str(asset_id_value)
		var contract: Dictionary = ASSET_CONTRACTS[asset_id]
		var path := str(contract.get("path", ""))
		_expect(FileAccess.file_exists(path), "%s production PNG must exist" % asset_id)
		_expect(
			_sha256(path) == str(contract.get("sha256", "")),
			"%s production PNG must byte-match the approved candidate" % asset_id
		)
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		_expect(image != null and not image.is_empty(), "%s production PNG must decode" % asset_id)
		if image == null or image.is_empty():
			continue
		_expect(
			Vector2i(image.get_width(), image.get_height()) == Vector2i(256, 256),
			"%s production PNG must be the approved 256px runtime export" % asset_id
		)
		for corner in [
			Vector2i(0, 0),
			Vector2i(image.get_width() - 1, 0),
			Vector2i(0, image.get_height() - 1),
			Vector2i(image.get_width() - 1, image.get_height() - 1),
		]:
			_expect(
				image.get_pixelv(corner).a <= 0.01,
				"%s must retain transparent source corners" % asset_id
			)
		if asset_id == "banana_master":
			# The approved hanji replacement has a paper field and a quiet ink arc.
			# Keep the accepted alpha contract alongside the exact export hash.
			_expect(image.get_pixel(128, 128).a >= 0.95, "Banana Master hanji center must remain opaque")
			for edge in range(256):
				if image.get_pixel(edge, 0).a != 0.0 or image.get_pixel(edge, 255).a != 0.0 or image.get_pixel(0, edge).a != 0.0 or image.get_pixel(255, edge).a != 0.0:
					_expect(false, "Banana Master hanji outer boundary must remain transparent")
					break
			_expect(
				_count_outer_gold_pixels(image) <= 16,
				"Banana Master source must not bake the shared gold orb frame"
			)
		var small := image.duplicate()
		small.resize(24, 24, Image.INTERPOLATE_LANCZOS)
		var metrics := _small_icon_metrics(small)
		_expect(
			int(metrics.get("alpha", 0)) >= int(contract.get("min_small_alpha", 0)),
			"%s must keep a readable alpha silhouette at 24px" % asset_id
		)
		var bbox: Vector2i = metrics.get("bbox", Vector2i.ZERO)
		var min_bbox: Vector2i = contract.get("min_small_bbox", Vector2i.ZERO)
		_expect(
			bbox.x >= min_bbox.x and bbox.y >= min_bbox.y,
			"%s 24px subject bounds must remain readable (got %s)" % [asset_id, bbox]
		)
		if asset_id == "lucky_pouch":
			_expect(
				int(metrics.get("ivory", 0)) >= int(contract.get("min_ivory", 0)),
				"Lucky Pouch question mark must retain ivory strokes at 24px"
			)
		else:
			_expect(
				int(metrics.get("yellow", 0)) >= int(contract.get("min_yellow", 0)),
				"Banana Master must retain both yellow banana masses at 24px"
			)


func _verify_vram_imports() -> void:
	for path in [LUCKY_POUCH_PATH, BANANA_MASTER_PATH]:
		var config := ConfigFile.new()
		var import_path := "%s.import" % path
		_expect(config.load(import_path) == OK, "VRAM import must parse: %s" % path)
		_expect(
			int(config.get_value("params", "compress/mode", -1)) == 2,
			"approved icon must use VRAM compression: %s" % path
		)
		_expect(
			bool(config.get_value("params", "compress/high_quality", false)),
			"approved icon must use high-quality VRAM compression: %s" % path
		)
		var metadata: Dictionary = config.get_value("remap", "metadata", {})
		_expect(
			bool(metadata.get("vram_texture", false)),
			"approved icon import must declare vram_texture: %s" % path
		)
		_expect(
			str(config.get_value("remap", "path.bptc", "")) != ""
			and str(config.get_value("remap", "path.astc", "")) != "",
			"approved icon import must expose BPTC and ASTC outputs: %s" % path
		)


func _verify_runtime_maps() -> void:
	_expect(
		str(RuntimePerkIconRenderer.PERK_ICON_PATHS.get("banana_master", ""))
		== BANANA_MASTER_PATH,
		"Banana Master must resolve through the PNG-first production map"
	)
	_expect(
		bool(RuntimePerkIconRenderer.VRAM_COMPRESSED_ICON_PATHS.get(
			BANANA_MASTER_PATH,
			false
		)),
		"Banana Master renderer must prefer the imported VRAM texture"
	)


func _verify_production_draw_paths() -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	var grid_probe := PerkGridProbe.new()
	viewport.add_child(grid_probe)
	grid_probe.queue_redraw()
	for _frame in range(3):
		await process_frame
	_expect(grid_probe.draw_count > 0, "perk grid probe must execute inside CanvasItem._draw")
	_expect(
		grid_probe.banana_calls == 1 and grid_probe.banana_drawn,
		"production perk grid must choose the Banana Master PNG ahead of fallback"
	)
	_expect(
		grid_probe.rim_pass_count == 2,
		"Mugong grid must draw one shared rim underlay and exactly one foreground rim"
	)
	viewport.remove_child(grid_probe)
	grid_probe.queue_free()
	await process_frame

	var shop_renderer := RuntimePerkOverlayRenderer.new()
	var shop_action := _lucky_pouch_action()
	shop_renderer.prewarm_tower_shop_cells(
		[shop_action],
		[],
		{
			"shop_owned_slot_rects": [],
			"shop_stock_card_rects": [Rect2(86.0, 72.0, 248.0, 116.0)],
		}
	)
	var prewarm_status: Dictionary = shop_renderer.get_shop_lucky_pouch_icon_status()
	_expect(
		bool(prewarm_status.get("ready", false))
		and str(prewarm_status.get("source", "")) == "approved_imagegen_v1",
		"shop prewarm must resolve the approved Lucky Pouch PNG"
	)
	var shop_probe := ShopProbe.new()
	shop_probe.renderer = shop_renderer
	shop_probe.action = shop_action
	viewport.add_child(shop_probe)
	shop_probe.queue_redraw()
	for _frame in range(3):
		await process_frame
	var draw_status: Dictionary = shop_renderer.get_shop_lucky_pouch_icon_status()
	_expect(shop_probe.draw_count > 0, "shop probe must execute inside CanvasItem._draw")
	_expect(not shop_probe.receipt.is_empty(), "production shop card draw must return a receipt")
	_expect(
		str(draw_status.get("last_draw_source", "")) == "approved_imagegen_v1",
		"production shop card must replace the procedural question-mark fallback"
	)
	viewport.queue_free()
	await process_frame


func _lucky_pouch_action() -> Dictionary:
	return {
		"id": "shop_purchase:feedback17-y-approved-pouch",
		"label": "복주머니",
		"cost_gold": 200,
		"cost_text": "200 금화",
		"enabled": true,
		"payload": {"choice": {
			"id": "capsule",
			"name": "복주머니",
			"description": "무작위 액티브 아이템 하나를 획득합니다.",
			"level_text": "행운 물자",
			"rarity": "unknown",
			"card_content_kind": "capsule",
			"icon_color": Color(0.88, 0.55, 0.22),
			"item_data": {},
		}},
	}


func _small_icon_metrics(image: Image) -> Dictionary:
	var alpha_count := 0
	var ivory_count := 0
	var yellow_count := 0
	var min_point := Vector2i(image.get_width(), image.get_height())
	var max_point := Vector2i(-1, -1)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.125:
				alpha_count += 1
				min_point.x = mini(min_point.x, x)
				min_point.y = mini(min_point.y, y)
				max_point.x = maxi(max_point.x, x)
				max_point.y = maxi(max_point.y, y)
			var high := maxf(pixel.r, maxf(pixel.g, pixel.b))
			var low := minf(pixel.r, minf(pixel.g, pixel.b))
			if (
				pixel.a > 0.38
				and pixel.r > 0.62
				and pixel.g > 0.55
				and pixel.b > 0.38
				and high - low < 0.38
			):
				ivory_count += 1
			if pixel.a > 0.38 and pixel.r > 0.70 and pixel.g > 0.45 and pixel.b < 0.38:
				yellow_count += 1
	var bbox := Vector2i.ZERO
	if max_point.x >= min_point.x and max_point.y >= min_point.y:
		bbox = max_point - min_point + Vector2i.ONE
	return {
		"alpha": alpha_count,
		"bbox": bbox,
		"ivory": ivory_count,
		"yellow": yellow_count,
	}


func _count_outer_gold_pixels(image: Image) -> int:
	var count := 0
	var center := Vector2(
		float(image.get_width() - 1) * 0.5,
		float(image.get_height() - 1) * 0.5
	)
	var outer_radius := float(mini(image.get_width(), image.get_height())) * 0.5
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if Vector2(float(x), float(y)).distance_to(center) <= outer_radius * 0.86:
				continue
			var pixel := image.get_pixel(x, y)
			if (
				pixel.a > 0.25
				and pixel.r > 0.65
				and pixel.g > 0.42
				and pixel.b < 0.30
			):
				count += 1
	return count


func _sha256(path: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return ""
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if context.update(bytes) != OK:
		return ""
	return context.finish().hex_encode().to_upper()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
