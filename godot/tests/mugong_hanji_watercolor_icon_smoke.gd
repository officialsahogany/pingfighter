extends SceneTree

const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const GENERAL := ["overload_circuit", "reverb", "golden_trajectory", "static_field", "triumph_kindle", "recycle_protocol", "meridian_expand"]
const RARE := ["core_stabilize", "limit_break", "dual_catalyst", "linked_arsenal", "returning_light_step", "spellbreaker_guard", "spectral_twin_throw"]
const SPECIAL_STATIC := ["dash_amplification", "banana_master", "kick_enhance"]
const SPECIAL_SHEET := ["instant_gauge_full", "instant_monkey_blessing"]

class NoSheetIcons:
	extends "res://scripts/hud/runtime_perk_icon_renderer.gd"
	func _get_sheet_texture(_path: String) -> Texture2D:
		return null

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var renderer := Icons.new()
	var fallback := NoSheetIcons.new()
	var jobs := renderer._build_prewarm_asset_jobs()
	for value: String in GENERAL + RARE + SPECIAL_STATIC + SPECIAL_SHEET:
		var animated := value in RARE or value in SPECIAL_SHEET
		var size := 512 if value in SPECIAL_SHEET else (128 if value in RARE else 256)
		var path: String = renderer._get_static_path(value)
		_expect(renderer.covered_ids().has(value), value + " covered by production owner")
		_expect(jobs.has({"type": "texture", "path": path}), value + " static prewarm registration")
		var still := Image.load_from_file(ProjectSettings.globalize_path(path))
		if still == null:
			_expect(false, value + " missing static"); continue
		_expect(still.get_size() == Vector2i(size, size), value + " static dimensions")
		_check_alpha(still, value)
		renderer._run_prewarm_asset_job({"type": "texture", "path": path})
		var loaded: Texture2D = renderer._get_texture(path)
		_expect(loaded != null and loaded.get_size() == Vector2(size, size), value + " materialized production texture dimensions")
		var source: Dictionary = renderer._get_icon_source(value)
		_expect(source.get("texture") != null, value + " production source")
		if not animated:
			_expect(not Icons.PERK_SHEET_PATHS.has(value), value + " must stay static")
			_expect(source.get("region", Rect2()) == Rect2(), value + " static source has no atlas region")
			continue
		var sheet_path := str(Icons.PERK_SHEET_PATHS[value])
		_expect(jobs.has({"type": "sheet", "path": sheet_path}), value + " sheet prewarm registration")
		renderer._run_prewarm_asset_job({"type": "sheet", "path": sheet_path})
		var texture: Texture2D = renderer._get_sheet_texture(sheet_path)
		_expect(source.get("texture") == texture, value + " sheet takes precedence")
		_expect(source.get("region", Rect2()).size == Vector2(size, size), value + " production slice dimensions")
		var sheet := Image.load_from_file(ProjectSettings.globalize_path(sheet_path))
		_expect(sheet != null and sheet.get_size() == Vector2i(size * 8, size), value + " horizontal eight-frame contract")
		if sheet != null:
			for frame in range(8):
				var cell := sheet.get_region(Rect2i(frame * size, 0, size, size))
				_check_alpha(cell, "%s frame %d" % [value, frame])
				if frame == 0:
					_expect(cell.get_data() == still.get_data(), value + " fallback exactly equals frame0")
		var interval := 110 if value in SPECIAL_SHEET else 250
		_expect(renderer.get_icon_frame_interval_msec(value) == interval, value + " cadence unchanged")
		for tick in [0, interval - 1, interval, interval * 7, interval * 8]:
			_expect(Icons.get_icon_frame_index_for_time(value, 8, tick, false) == (tick / interval) % 8, value + " frame boundary/wrap")
			_expect(Icons.get_icon_frame_index_for_time(value, 8, tick, true) == 0, value + " static LOD reverse leg")
		var missing_source: Dictionary = fallback._get_icon_source(value)
		_expect(missing_source.get("texture") != null, value + " missing sheet still draws static fallback")
		_expect(missing_source.get("region", Rect2()) == Rect2(), value + " missing sheet cannot leave stale atlas region")
	var banana := "res://assets/sprites/perks/banana_master_perk_icon.png"
	_expect(bool(Icons.VRAM_COMPRESSED_ICON_PATHS.get(banana, false)), "banana imported VRAM exception preserved")
	_expect(renderer._get_texture(banana) is CompressedTexture2D, "banana uses materialized imported texture")
	if _failures.is_empty():
		print("mugong_hanji_watercolor_icon_smoke: ok static=19 sheets=9 fallback=9 cadence=9 prewarm=28 banana_import=ok")
		quit(0)
	else:
		for failure: String in _failures: push_error(failure)
		quit(1)

func _check_alpha(image: Image, label: String) -> void:
	var n := image.get_width()
	_expect(image.get_pixel(n / 2, n / 2).a >= 0.95, label + " opaque center")
	for i in range(n):
		if image.get_pixel(i, 0).a != 0.0 or image.get_pixel(i, n - 1).a != 0.0 or image.get_pixel(0, i).a != 0.0 or image.get_pixel(n - 1, i).a != 0.0:
			_expect(false, label + " transparent outer boundary"); return

func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)
