extends SceneTree

const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const CharacterInfoOverlayCore := preload("res://scripts/hud/character_info_overlay_core.gd")
const PerkFusionByproductCatalog := preload(
	"res://scripts/characters/perk_fusion_byproduct_catalog.gd"
)

const RARE_ASCENSION_IDS: Array[String] = [
	"core_stabilize",
	"limit_break",
	"dual_catalyst",
	"linked_arsenal",
	"returning_light_step",
	"spellbreaker_guard",
]
const APPROVED_SHA256 := {
	"core_stabilize": "d33de8f12b29224ae0c097c6ada8e39b8cf2eb4eb20e20ab629d1e548ee0bdf6",
	"limit_break": "da64a8c3fa8ce93cdbaef7e14018fc95b63ecd2b635963364dc45a4a741ddd1e",
	"dual_catalyst": "31679a20b0de763dc99b3bd20facab923789375b3b96ae1dc1051ed780e2f1b3",
	"linked_arsenal": "c66b1466718fdf51ec59db1589fade9c90859375fb27e76c394d67b4330ff3e9",
	"returning_light_step": "b8ee40148d0069a1de71eb4420397064b815f2f08b8ba5386fbdcfb99925a957",
	"spellbreaker_guard": "e4d069e933a956658f3d9b505e298b5cc90b29e1ce7e67035a7224f001ee59cd",
}
const EXPECTED_SHEET_SIZE := Vector2i(1024, 128)
const EXPECTED_FRAME_SIZE := Vector2(128.0, 128.0)
const EXPECTED_FRAME_COUNT := 8
const EXPECTED_FRAME_INTERVAL_MSEC := 250.0
const NORMAL_MAX_FPS := 90
const STATIC_LOD_MAX_FPS := 48
const HIGH_REFRESH_LOD_MAX_FPS := 144
const REMOVED_ROUTE_ENV := "FEEDBACK19_CD2_REMOVED_ROUTE_RED"
const CONSUMER_ROUTE_TOKENS := {
	"res://scripts/hud/runtime_perk_overlay_renderer.gd": [
		"func _draw_icon(",
		"_choice_cards._draw_icon(canvas, icon_renderer, skill, rect, alpha)",
	],
	"res://scripts/hud/runtime_perk_choice_card_renderer.gd": [
		"func _draw_icon(",
		"icon_renderer.draw_icon(",
	],
	"res://scripts/hud/perk_fusion_overlay_renderer.gd": [
		"icon_renderer.draw_icon(canvas, perk_id",
	],
	"res://scripts/hud/character_info_overlay_perk_presenter.gd": [
		"icon_renderer.draw_icon(canvas, perk_id",
	],
	"res://scripts/ui/stage_clear_result_reward_card_draw_helper.gd": [
		"perk_icon_renderer.draw_icon(canvas, perk_id",
	],
}


class ProductionDrawProbe:
	extends Node2D

	var renderer := RuntimePerkIconRenderer.new()
	var ids: Array[String] = []
	var draw_results: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		draw_count += 1
		draw_results.clear()
		for index in range(ids.size()):
			var rect := Rect2(Vector2(8.0 + float(index) * 72.0, 8.0), Vector2(64.0, 64.0))
			draw_results[ids[index]] = renderer.draw_icon(self, ids[index], rect, 1.0, true)


var _failures: Array[String] = []
var _original_max_fps := 0
var _removed_route_fixture := false


func _init() -> void:
	_original_max_fps = int(Engine.max_fps)
	_removed_route_fixture = OS.get_environment(REMOVED_ROUTE_ENV) == "1"
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = NORMAL_MAX_FPS
	var renderer := RuntimePerkIconRenderer.new()
	_verify_catalog_and_registration(renderer)
	_verify_approved_sources(renderer)
	_verify_deterministic_frame_contract()
	_verify_consumer_routes()
	_verify_tab_redraw_lod(renderer)

	var prewarm_jobs: Array = renderer._build_prewarm_asset_jobs()
	for perk_id in RARE_ASCENSION_IDS:
		var sheet_path := _sheet_path(perk_id)
		_expect(
			prewarm_jobs.has({"type": "sheet", "path": sheet_path}),
			"%s should be registered in the production prewarm queue" % perk_id
		)
		renderer._run_prewarm_asset_job({"type": "sheet", "path": sheet_path})
	var prewarmed_sheet_count := renderer._sheet_cache.size()
	for perk_id in RARE_ASCENSION_IDS:
		var sheet_path := _sheet_path(perk_id)
		_expect(renderer._sheet_cache.has(sheet_path), "%s sheet should be prewarmed" % perk_id)

	var probe := ProductionDrawProbe.new()
	probe.renderer = renderer
	probe.ids = RARE_ASCENSION_IDS.duplicate()
	get_root().add_child(probe)
	probe.queue_redraw()
	for _frame in range(3):
		await process_frame
	_expect(probe.draw_count > 0, "production draw probe should receive a CanvasItem draw")
	for perk_id in RARE_ASCENSION_IDS:
		_expect(bool(probe.draw_results.get(perk_id, false)), "%s should draw through the production owner" % perk_id)
	_expect(
		renderer._sheet_cache.size() == prewarmed_sheet_count,
		"steady draws should reuse the prewarmed sheet cache"
	)

	await _verify_live_frame_advancement(renderer)
	_verify_static_lod_region(renderer)
	probe.queue_free()
	await process_frame
	_finish()


func _verify_catalog_and_registration(renderer: Object) -> void:
	var catalog := PerkFusionByproductCatalog.new()
	for perk_id in RARE_ASCENSION_IDS:
		var perk: Dictionary = catalog.get_data(perk_id)
		_expect(not perk.is_empty(), "%s should remain registered as a fusion byproduct" % perk_id)
		_expect(str(perk.get("rarity", "")) == "rare", "%s should remain rare rarity" % perk_id)
		var expected_static_path := "res://assets/sprites/perks/fusion_byproducts/%s_orb.png" % perk_id
		_expect(
			str(RuntimePerkIconRenderer.PERK_ICON_PATHS.get(perk_id, "")) == expected_static_path,
			"%s should retain its static PNG fallback" % perk_id
		)
		var registered_sheet_path := str(
			RuntimePerkIconRenderer.PERK_SHEET_PATHS.get(perk_id, "")
		)
		if _removed_route_fixture and perk_id == RARE_ASCENSION_IDS[0]:
			registered_sheet_path = ""
		_expect(
			registered_sheet_path == _sheet_path(perk_id),
			"%s should register the approved production sheet" % perk_id
		)
		_expect(renderer.has_icon(perk_id), "%s should remain covered by the shared icon owner" % perk_id)
		_expect(renderer.has_animated_icon(perk_id), "%s should be sheet-backed" % perk_id)
		_expect(
			is_equal_approx(renderer.get_icon_frame_interval_msec(perk_id), EXPECTED_FRAME_INTERVAL_MSEC),
			"%s should use the approved 250ms cadence" % perk_id
		)


func _verify_approved_sources(renderer: Object) -> void:
	for perk_id in RARE_ASCENSION_IDS:
		var sheet_path := _sheet_path(perk_id)
		_expect(
			FileAccess.get_sha256(ProjectSettings.globalize_path(sheet_path)) == str(APPROVED_SHA256[perk_id]),
			"%s production sheet should be the exact approved candidate" % perk_id
		)
		var image := Image.new()
		var load_error := image.load(ProjectSettings.globalize_path(sheet_path))
		_expect(load_error == OK, "%s production source PNG should load" % perk_id)
		if load_error == OK:
			_expect(image.get_size() == EXPECTED_SHEET_SIZE, "%s sheet should remain 1024x128" % perk_id)
			for corner in [
				Vector2i(0, 0),
				Vector2i(EXPECTED_SHEET_SIZE.x - 1, 0),
				Vector2i(0, EXPECTED_SHEET_SIZE.y - 1),
				EXPECTED_SHEET_SIZE - Vector2i.ONE,
			]:
				_expect(is_zero_approx(image.get_pixelv(corner).a), "%s should keep transparent sheet corners" % perk_id)
		_expect(ResourceLoader.exists(sheet_path, "Texture2D"), "%s should import as Texture2D" % perk_id)
		var sheet_texture: Texture2D = renderer._get_sheet_texture(sheet_path)
		_expect(sheet_texture != null, "%s should load through ProjectResourceLoader" % perk_id)
		if sheet_texture == null:
			continue
		_expect(
			Vector2i(sheet_texture.get_width(), sheet_texture.get_height()) == EXPECTED_SHEET_SIZE,
			"%s imported sheet should keep authoritative geometry" % perk_id
		)
		var source: Dictionary = renderer._get_icon_source(perk_id)
		_expect(source.get("texture", null) == sheet_texture, "%s should resolve sheet-first" % perk_id)
		_expect(source.get("region", Rect2()).size == EXPECTED_FRAME_SIZE, "%s should slice 128px frames" % perk_id)


func _verify_deterministic_frame_contract() -> void:
	for perk_id in RARE_ASCENSION_IDS:
		_expect(
			RuntimePerkIconRenderer.get_icon_frame_index_for_time(perk_id, EXPECTED_FRAME_COUNT, 0, false) == 0,
			"%s should start at frame zero" % perk_id
		)
		_expect(
			RuntimePerkIconRenderer.get_icon_frame_index_for_time(perk_id, EXPECTED_FRAME_COUNT, 250, false) == 1,
			"%s should advance after one 250ms step" % perk_id
		)
		_expect(
			RuntimePerkIconRenderer.get_icon_frame_index_for_time(perk_id, EXPECTED_FRAME_COUNT, 1250, false) == 5,
			"%s should reach frame five at 1250ms" % perk_id
		)
		_expect(
			RuntimePerkIconRenderer.get_icon_frame_index_for_time(perk_id, EXPECTED_FRAME_COUNT, 2000, false) == 0,
			"%s should loop to frame zero at two seconds" % perk_id
		)
		_expect(
			RuntimePerkIconRenderer.get_icon_frame_index_for_time(perk_id, EXPECTED_FRAME_COUNT, 1250, true) == 0,
			"%s static LOD should hold frame zero" % perk_id
		)


func _verify_consumer_routes() -> void:
	for path in CONSUMER_ROUTE_TOKENS:
		var source := FileAccess.get_file_as_string(path)
		_expect(not source.is_empty(), "consumer route should load: %s" % path)
		for token_value in CONSUMER_ROUTE_TOKENS[path]:
			var token := str(token_value)
			_expect(source.contains(token), "%s should keep shared-owner token %s" % [path, token])


func _verify_tab_redraw_lod(renderer: Object) -> void:
	var overlay := CharacterInfoOverlayCore.new()
	overlay._acquired_perk_draw_id_cache = [RARE_ASCENSION_IDS[0]]
	Engine.max_fps = NORMAL_MAX_FPS
	_expect(renderer.is_icon_animation_active(RARE_ASCENSION_IDS[0]), "normal quality should animate approved sheets")
	_expect(
		overlay._perk_grid_animation_step_msec(renderer, true) == int(EXPECTED_FRAME_INTERVAL_MSEC),
		"TAB grid should redraw only on the 250ms visible-frame cadence"
	)
	Engine.max_fps = STATIC_LOD_MAX_FPS
	_expect(not renderer.is_icon_animation_active(RARE_ASCENSION_IDS[0]), "static LOD should disable animation liveness")
	_expect(
		overlay._perk_grid_animation_step_msec(renderer, true) == 0,
		"static LOD should remove ongoing TAB redraw cost"
	)
	Engine.max_fps = HIGH_REFRESH_LOD_MAX_FPS
	_expect(not renderer.is_icon_animation_active(RARE_ASCENSION_IDS[0]), "high-refresh static LOD should disable animation liveness")
	_expect(
		overlay._perk_grid_animation_step_msec(renderer, true) == 0,
		"high-refresh static LOD should remove ongoing TAB redraw cost"
	)
	Engine.max_fps = NORMAL_MAX_FPS


func _verify_live_frame_advancement(renderer: Object) -> void:
	Engine.max_fps = NORMAL_MAX_FPS
	var perk_id := RARE_ASCENSION_IDS[0]
	var sheet_texture: Texture2D = renderer._get_sheet_texture(_sheet_path(perk_id))
	if sheet_texture == null:
		return
	var first_region: Rect2 = renderer._get_sheet_region(sheet_texture, perk_id)
	await create_timer(0.28).timeout
	var next_region: Rect2 = renderer._get_sheet_region(sheet_texture, perk_id)
	_expect(first_region.position.x != next_region.position.x, "production sheet region should advance in live time")


func _verify_static_lod_region(renderer: Object) -> void:
	for lod_max_fps in [STATIC_LOD_MAX_FPS, HIGH_REFRESH_LOD_MAX_FPS]:
		Engine.max_fps = lod_max_fps
		for perk_id in RARE_ASCENSION_IDS:
			var sheet_texture: Texture2D = renderer._get_sheet_texture(_sheet_path(perk_id))
			if sheet_texture == null:
				continue
			var region: Rect2 = renderer._get_sheet_region(sheet_texture, perk_id)
			_expect(
				region.position == Vector2.ZERO,
				"%s static LOD at %d FPS should draw frame zero" % [perk_id, lod_max_fps]
			)
	Engine.max_fps = NORMAL_MAX_FPS


func _sheet_path(perk_id: String) -> String:
	return "res://assets/sprites/perks/fusion_byproducts/%s_orb_sheet.png" % perk_id


func _finish() -> void:
	Engine.max_fps = _original_max_fps
	if _failures.is_empty():
		print("feedback19_cd2_rare_ascension_icon_wiring_smoke: frame_advancement=ok cadence_msec=250")
		print("feedback19_cd2_rare_ascension_icon_wiring_smoke: static_lod=48+144fps frame0 tab_redraw=0")
		print("feedback19_cd2_rare_ascension_icon_wiring_smoke: consumers=reward+fusion+tab+battle+result")
		print("feedback19_cd2_rare_ascension_icon_wiring_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	if _removed_route_fixture:
		print("feedback19_cd2_removed_route: RED failures=%d" % _failures.size())
	quit(1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
