extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)
const TowerRpgDialogueChromeAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd"
)
const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)
const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const REMOVED_BUNDLE_ENV := "FEEDBACK16_U1_REMOVED_BUNDLE"
const ASSET_CONTRACTS := {
	"panel_left": {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_left_imagegen_v2.png",
		"size": Vector2i(812, 635),
		"sha256": "429C74B3CE867F96939FF1A5C4A9E052E5D448B05A78B0271AB5FC2EF55B1E55",
	},
	"panel_mid": {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_mid_imagegen_v2.png",
		"size": Vector2i(364, 635),
		"sha256": "59EE712DA089D146B5127A873A268973C8004D7D1EDDD3C83E8B00899444AA44",
	},
	"panel_right": {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_right_imagegen_v2.png",
		"size": Vector2i(840, 635),
		"sha256": "5CDD338B9BE1FABC441321E89F7DD1280069587B1CBE5C03F690D46623860E58",
	},
	"nameplate": {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_nameplate_imagegen_v2.png",
		"size": Vector2i(768, 131),
		"sha256": "78BF83A1548D784D3F70C1BD09FE835E9749910B17DCA8CCBA35209967400227",
	},
	"advance_marker": {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_marker_imagegen_v2.png",
		"size": Vector2i(256, 256),
		"sha256": "2CFD152E52A8CEFDBA9BF41BC37747E742525846C10A45AC99AE410EF0DC8A52",
	},
}


class SyntheticAssetBackend:
	extends RefCounted

	var missing_path_token := ""
	var remove_all := false
	var texture_by_path: Dictionary = {}

	func resource_exists(path: String) -> bool:
		return not remove_all and (
			missing_path_token.is_empty() or not path.contains(missing_path_token)
		)

	func load_resource(path: String) -> Texture2D:
		if not resource_exists(path):
			return null
		if texture_by_path.has(path):
			return texture_by_path[path] as Texture2D
		var size := _size_for_path(path)
		if size == Vector2i.ZERO:
			return null
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.76, 0.58, 0.24, 1.0))
		var texture := ImageTexture.create_from_image(image)
		texture_by_path[path] = texture
		return texture

	func _size_for_path(path: String) -> Vector2i:
		for contract: Dictionary in ASSET_CONTRACTS.values():
			if path == str(contract.path):
				return contract.size
		return Vector2i.ZERO


class DirectDrawCanvas:
	extends Node2D

	var model: Dictionary = {}
	var bundle: Dictionary = {}
	var receipt: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		receipt = TowerRpgDialogueRenderer.draw(
			self,
			model,
			true,
			true,
			bundle
		)
		draw_count += 1


class FlowFixture:
	extends RefCounted

	var node_kind := ""
	var model: Dictionary = {}
	var bundle: Dictionary = {}

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func get_node_modal_kind() -> String:
		return node_kind

	func get_node_modal_view_model(_view_size: Vector2) -> Dictionary:
		return model.duplicate(true)

	func get_node_modal_render_context() -> Dictionary:
		return {
			"node_modal_static_hud_lod": true,
			"rpg_dialogue_chrome_assets": bundle,
		}


class FlowDrawCanvas:
	extends Node2D

	var flow: Object
	var renderer: Object = TowerAscentFlowRenderer.new()
	var receipt: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		renderer.draw_fullscreen_node_modal(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)
		receipt = renderer.get_last_rpg_dialogue_draw_receipt()
		draw_count += 1


var _failures: Array[String] = []
var _removed_bundle_armed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_removed_bundle_armed = OS.get_environment(REMOVED_BUNDLE_ENV) == "1"
	if _removed_bundle_armed:
		print("feedback16_u1_npc_dialogue_chrome_removed_bundle: armed")
	_verify_asset_sources_and_vram_imports()

	var catalog := TowerRpgDialogueChromeAssetCatalog.new()
	var production_bundle := _verify_catalog_cache(catalog)
	var positive_bundle := production_bundle
	if _removed_bundle_armed:
		var removed_backend := SyntheticAssetBackend.new()
		removed_backend.remove_all = true
		var removed_catalog := TowerRpgDialogueChromeAssetCatalog.new(
			Callable(removed_backend, "resource_exists"),
			Callable(removed_backend, "load_resource")
		)
		positive_bundle = removed_catalog.prewarm_all()

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	await _verify_measured_nameplate_content_window(viewport, positive_bundle)

	var taiji_state := TowerRpgDialogueState.new()
	taiji_state.configure(
		"태극노인",
		[
			"흐르는 기운을 읽고 마음을 가라앉혀라.",
			"서두르지 않으면 길은 스스로 모습을 드러낸다.",
		]
	)
	_expect(
		taiji_state.advance_typing(0.10)
		and taiji_state.is_typing()
		and taiji_state.visible_character_count() == 3,
		"Taiji dialogue must retain the production 30-character-per-second typewriter"
	)
	var taiji_typing_model: Dictionary = taiji_state.build_visual_model(Vector2(VIEW_SIZE))
	var taiji_typing_receipt: Dictionary = await _draw_direct(
		viewport,
		taiji_typing_model,
		positive_bundle,
		"Taiji typing"
	)
	_expect_bitmap_receipt(
		taiji_typing_receipt,
		"Taiji typing",
		1,
		0
	)

	_expect(
		str(taiji_state.activate()) == TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING
		and taiji_state.get_line_index() == 0
		and not taiji_state.is_typing(),
		"first Taiji activation must reveal the live line without advancing it"
	)
	var taiji_revealed_model: Dictionary = taiji_state.build_visual_model(Vector2(VIEW_SIZE))
	var taiji_revealed_receipt: Dictionary = await _draw_direct(
		viewport,
		taiji_revealed_model,
		positive_bundle,
		"Taiji revealed"
	)
	_expect_bitmap_receipt(
		taiji_revealed_receipt,
		"Taiji revealed",
		1,
		1
	)
	_expect(
		str(taiji_state.activate()) == TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE
		and taiji_state.get_line_index() == 1
		and taiji_state.is_typing(),
		"second Taiji activation must advance exactly one line and restart typing"
	)

	var campfire_state := TowerCampfirePresentationState.new()
	campfire_state.configure(
		true,
		[
			"불씨가 어둠을 밀어낸다.",
			"잠시 숨을 고르고 다음 길을 생각하자.",
		]
	)
	_expect(campfire_state.ignite(), "campfire fixture must enter its production intro")
	for _step_index in range(3):
		campfire_state.advance(0.5)
	_expect(
		campfire_state.is_intro_dialogue_phase()
		and not campfire_state.is_menu_phase()
		and campfire_state.advance_intro_dialogue()
		and campfire_state.advance(0.10),
		"campfire elapsed time must hold the first line until a click starts line two"
	)
	var campfire_typing_presentation: Dictionary = campfire_state.build_visual_model(
		[],
		Vector2(VIEW_SIZE)
	)
	var campfire_typing_model: Dictionary = campfire_typing_presentation.get(
		"rpg_dialogue",
		{}
	)
	_expect(
		campfire_typing_model.get("nameplate_rect", Rect2()) == Rect2()
		and campfire_typing_model.get("nameplate_chrome_rect", Rect2()) == Rect2()
		and bool(campfire_typing_model.get("typing", false)),
		"campfire monologue must retain typing while suppressing NPC nameplate chrome"
	)
	var campfire_typing_receipt: Dictionary = await _draw_direct(
		viewport,
		campfire_typing_model,
		positive_bundle,
		"campfire typing"
	)
	_expect_bitmap_receipt(
		campfire_typing_receipt,
		"campfire typing",
		0,
		0
	)

	var dialogue_rect: Rect2 = campfire_typing_model.get(
		"dialogue_box_rect",
		Rect2()
	)
	var dialogue_center := dialogue_rect.get_center()
	# FB23-A moved the advance contract from "inside the box only" to "anywhere
	# inside the view that is not a live control", so a background click now
	# arms; only a pointer outside the view itself stays inert.
	_expect(
		not campfire_state.begin_dialogue_press(Vector2(-10.0, -10.0), Vector2(VIEW_SIZE))
		and not campfire_state.release_dialogue_press(Vector2(-10.0, -10.0), Vector2(VIEW_SIZE)),
		"campfire dialogue clicks outside the view must remain inert"
	)
	_expect(
		campfire_state.begin_dialogue_press(Vector2.ZERO, Vector2(VIEW_SIZE))
		and campfire_state.release_dialogue_press(Vector2.ZERO, Vector2(VIEW_SIZE)),
		"campfire dialogue clicks outside the box but inside the view must arm"
	)
	_expect(
		campfire_state.begin_dialogue_press(dialogue_center, Vector2(VIEW_SIZE))
		and campfire_state.release_dialogue_press(dialogue_center, Vector2(VIEW_SIZE))
		and campfire_state.advance_intro_dialogue()
		and campfire_state.is_intro_dialogue_phase()
		and not campfire_state.is_menu_phase(),
		"first campfire dialogue click must reveal the line without opening the menu"
	)
	var campfire_revealed_presentation: Dictionary = campfire_state.build_visual_model(
		[],
		Vector2(VIEW_SIZE)
	)
	var campfire_revealed_model: Dictionary = campfire_revealed_presentation.get(
		"rpg_dialogue",
		{}
	)
	var campfire_revealed_receipt: Dictionary = await _draw_direct(
		viewport,
		campfire_revealed_model,
		positive_bundle,
		"campfire revealed"
	)
	_expect_bitmap_receipt(
		campfire_revealed_receipt,
		"campfire revealed",
		0,
		1
	)
	_expect(
		campfire_state.begin_dialogue_press(dialogue_center, Vector2(VIEW_SIZE))
		and campfire_state.release_dialogue_press(dialogue_center, Vector2(VIEW_SIZE))
		and campfire_state.advance_intro_dialogue()
		and campfire_state.is_menu_phase(),
		"second campfire dialogue click must complete the monologue and open the menu"
	)

	await _verify_missing_nameplate_all_or_nothing(viewport, campfire_revealed_model)
	if not _removed_bundle_armed:
		await _verify_flow_renderer_callsites(
			viewport,
			production_bundle,
			taiji_revealed_model,
			campfire_revealed_presentation
		)

	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print(
			"feedback16_u1_npc_dialogue_chrome_seal: "
			+ "assets=5 vram=5 catalog_cold_loads=5 catalog_cache_hits=1 "
			+ "direct_bitmap_branches=4 fallback=all_or_nothing flow_callsites=2"
		)
		print("feedback16_u1_npc_dialogue_chrome_smoke: ok")
		quit(0)
		return
	if _removed_bundle_armed:
		print(
			"feedback16_u1_npc_dialogue_chrome_removed_bundle: "
			+ "red failures=%d expected=4" % _failures.size()
		)
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_measured_nameplate_content_window(
	viewport: SubViewport,
	bundle: Dictionary
) -> void:
	var long_name := "천하제일장백산태극무극진인"
	var state := TowerRpgDialogueState.new()
	state.configure(long_name, ["긴 이름표 내부 창 봉인"])
	for view_size in [Vector2(VIEW_SIZE), Vector2(2020.0, 1246.0)]:
		var model: Dictionary = state.build_visual_model(view_size)
		var chrome_rect: Rect2 = model.get("nameplate_chrome_rect", Rect2())
		var content_rect: Rect2 = model.get("nameplate_content_rect", Rect2())
		var expected_content := (
			TowerRpgDialogueChromeAssetCatalog.get_nameplate_content_window(chrome_rect)
		)
		var layout := TowerRpgDialogueRenderer.build_nameplate_text_layout(model)
		var available_rect: Rect2 = layout.get("available_rect", Rect2())
		var glyph_rect: Rect2 = layout.get("glyph_rect", Rect2())
		_expect(
			content_rect.is_equal_approx(expected_content)
			and chrome_rect.encloses(content_rect)
			and model.get("nameplate_rect", Rect2()) == content_rect,
			"BC-5 state and renderer must share the measured nameplate inner window"
		)
		_expect(
			bool(layout.get("fits", false))
			and content_rect.encloses(available_rect)
			and available_rect.grow(0.01).encloses(glyph_rect),
			"BC-5 long Korean name must fit width and height inside the inner window"
		)
		_expect(
			is_equal_approx(glyph_rect.get_center().y, available_rect.get_center().y),
			"BC-5 long Korean name must remain vertically centered in the inner window"
		)
	var base_model: Dictionary = state.build_visual_model(Vector2(VIEW_SIZE))
	var receipt := await _draw_direct(
		viewport,
		base_model,
		bundle,
		"long measured nameplate"
	)
	_expect_bitmap_receipt(receipt, "long measured nameplate", 1, 0)


func _verify_asset_sources_and_vram_imports() -> void:
	for asset_key_value in ASSET_CONTRACTS.keys():
		var asset_key := str(asset_key_value)
		var contract: Dictionary = ASSET_CONTRACTS[asset_key]
		var source_path := str(contract.get("path", ""))
		var source_image := Image.new()
		var source_load_error := source_image.load(source_path)
		_expect(
			source_load_error == OK
			and source_image.get_size() == contract.get("size", Vector2i.ZERO)
			and FileAccess.get_sha256(source_path).to_upper() == str(
				contract.get("sha256", "")
			),
			"%s source must retain its approved dimensions and SHA-256" % asset_key
		)
		_expect(
			_verify_vram_import_contract(source_path),
			"%s must retain both materialized BPTC/ASTC VRAM import artifacts" % asset_key
		)


func _verify_vram_import_contract(source_path: String) -> bool:
	var import_config := ConfigFile.new()
	if import_config.load("%s.import" % source_path) != OK:
		return false
	if str(import_config.get_value("remap", "importer", "")) != "texture":
		return false
	if str(import_config.get_value("remap", "type", "")) != "CompressedTexture2D":
		return false
	if str(import_config.get_value("deps", "source_file", "")) != source_path:
		return false
	if int(import_config.get_value("params", "compress/mode", -1)) != 2:
		return false
	if not bool(import_config.get_value("params", "compress/high_quality", false)):
		return false
	if bool(import_config.get_value("params", "mipmaps/generate", true)):
		return false
	if not bool(import_config.get_value("params", "process/fix_alpha_border", false)):
		return false
	if int(import_config.get_value("params", "process/size_limit", -1)) != 0:
		return false
	var metadata_value: Variant = import_config.get_value("remap", "metadata", {})
	if not (metadata_value is Dictionary):
		return false
	var metadata := metadata_value as Dictionary
	if not bool(metadata.get("vram_texture", false)):
		return false
	var formats_value: Variant = metadata.get("imported_formats", [])
	if not (formats_value is Array):
		return false
	var formats := formats_value as Array
	if "s3tc_bptc" not in formats or "etc2_astc" not in formats:
		return false
	var destinations_value: Variant = import_config.get_value("deps", "dest_files", [])
	if not (destinations_value is Array):
		return false
	var destinations := destinations_value as Array
	if destinations.size() != 2:
		return false
	for remap_key in ["path.bptc", "path.astc"]:
		var remap_path := str(import_config.get_value("remap", remap_key, ""))
		if remap_path.is_empty() or remap_path not in destinations:
			return false
		if not FileAccess.file_exists(remap_path):
			return false
		var materialized_file := FileAccess.open(remap_path, FileAccess.READ)
		if materialized_file == null or materialized_file.get_length() <= 0:
			return false
	return true


func _verify_catalog_cache(catalog: Object) -> Dictionary:
	var keys: PackedStringArray = catalog.get_asset_keys()
	_expect(
		keys.size() == ASSET_CONTRACTS.size()
		and keys.has("panel_left")
		and keys.has("panel_mid")
		and keys.has("panel_right")
		and keys.has("nameplate")
		and keys.has("advance_marker"),
		"dialogue chrome catalog must declare exactly the five approved asset keys"
	)
	for asset_key_value in ASSET_CONTRACTS.keys():
		var asset_key := str(asset_key_value)
		var contract: Dictionary = ASSET_CONTRACTS[asset_key]
		_expect(
			str(catalog.resolve_declared_path(asset_key)) == str(contract.get("path", ""))
			and Vector2i(catalog.get_expected_size(asset_key)) == contract.get(
				"size",
				Vector2i.ZERO
			),
			"catalog declaration must retain the approved %s path and dimensions" % asset_key
		)
	var cold: Dictionary = catalog.prewarm_all()
	var cold_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(cold.get("ready", false))
		and not bool(cold.get("fallback_to_procedural", true))
		and not bool(cold.get("cache_hit", true))
		and int(cold.get("entry_count", 0)) == 5
		and int(cold.get("expected_count", 0)) == 5
		and int(cold_debug.get("resource_probe_count", 0)) == 5
		and int(cold_debug.get("resource_load_count", 0)) == 5,
		"catalog cold prewarm must resolve all five production imports exactly once"
	)
	var resolutions_value: Variant = cold.get("resolutions", {})
	var resolutions: Dictionary = (
		resolutions_value as Dictionary
		if resolutions_value is Dictionary
		else {}
	)
	for asset_key_value in ASSET_CONTRACTS.keys():
		var asset_key := str(asset_key_value)
		var resolution_value: Variant = resolutions.get(asset_key, {})
		var resolution: Dictionary = (
			resolution_value as Dictionary
			if resolution_value is Dictionary
			else {}
		)
		_expect(
			bool(resolution.get("ready", false))
			and resolution.get("texture", null) is CompressedTexture2D
			and Vector2i(resolution.get("actual_size", Vector2i.ZERO)) == (
				ASSET_CONTRACTS[asset_key] as Dictionary
			).get("size", Vector2i.ZERO),
			(
				"catalog production prewarm must return the exact imported %s "
				+ "CompressedTexture2D"
			) % asset_key
		)
	var cached: Dictionary = catalog.prewarm_all()
	var cached_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(cached.get("ready", false))
		and bool(cached.get("cache_hit", false))
		and int(cached.get("cold_prewarm_usec", -1)) == 0
		and int(cached_debug.get("cache_hit_count", 0)) == 1
		and int(cached_debug.get("resource_probe_count", 0)) == 5
		and int(cached_debug.get("resource_load_count", 0)) == 5,
		"catalog second prewarm must be a zero-load bundle cache hit"
	)
	return cold


func _draw_direct(
	viewport: SubViewport,
	model: Dictionary,
	bundle: Dictionary,
	label: String
) -> Dictionary:
	var canvas := DirectDrawCanvas.new()
	canvas.model = model.duplicate(true)
	canvas.bundle = bundle
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(5):
		await process_frame
		if canvas.draw_count > 0:
			break
	var receipt := canvas.receipt.duplicate(true)
	_expect(canvas.draw_count > 0, "%s must execute through a real CanvasItem _draw" % label)
	canvas.queue_free()
	await process_frame
	return receipt


func _expect_bitmap_receipt(
	receipt: Dictionary,
	label: String,
	expected_nameplate_count: int,
	expected_marker_count: int
) -> void:
	_expect(
		str(receipt.get("render_mode", "")) == "bitmap"
		and bool(receipt.get("bundle_ready", false))
		and int(receipt.get("panel_bitmap_draw_count", 0)) == 3
		and int(receipt.get("nameplate_bitmap_draw_count", 0)) == expected_nameplate_count
		and int(receipt.get("advance_marker_bitmap_draw_count", 0)) == expected_marker_count
		and int(receipt.get("procedural_chrome_draw_count", 0)) == 0
		and int(receipt.get("procedural_prompt_draw_count", 0)) == 0,
		"%s must use only the complete production bitmap chrome branch" % label
	)


func _verify_missing_nameplate_all_or_nothing(
	viewport: SubViewport,
	campfire_revealed_model: Dictionary
) -> void:
	var backend := SyntheticAssetBackend.new()
	backend.missing_path_token = "nameplate"
	var catalog := TowerRpgDialogueChromeAssetCatalog.new(
		Callable(backend, "resource_exists"),
		Callable(backend, "load_resource")
	)
	var incomplete_bundle: Dictionary = catalog.prewarm_all()
	var debug: Dictionary = catalog.get_debug_state()
	var resolutions_value: Variant = incomplete_bundle.get("resolutions", {})
	var resolutions: Dictionary = (
		resolutions_value as Dictionary
		if resolutions_value is Dictionary
		else {}
	)
	var nameplate_value: Variant = resolutions.get("nameplate", {})
	var nameplate_resolution: Dictionary = (
		nameplate_value as Dictionary
		if nameplate_value is Dictionary
		else {}
	)
	_expect(
		not bool(incomplete_bundle.get("ready", true))
		and bool(incomplete_bundle.get("fallback_to_procedural", false))
		and int(incomplete_bundle.get("entry_count", 0)) == 5
		and int(debug.get("resource_probe_count", 0)) == 5
		and int(debug.get("resource_load_count", 0)) == 4
		and not bool(nameplate_resolution.get("ready", true))
		and str(nameplate_resolution.get("reason", "")) == "missing_imported_asset",
		"one missing nameplate must invalidate the complete five-texture bundle"
	)
	var fallback_receipt: Dictionary = await _draw_direct(
		viewport,
		campfire_revealed_model,
		incomplete_bundle,
		"missing-nameplate campfire"
	)
	_expect(
		str(fallback_receipt.get("render_mode", "")) == "procedural_fallback"
		and not bool(fallback_receipt.get("bundle_ready", true))
		and int(fallback_receipt.get("panel_bitmap_draw_count", -1)) == 0
		and int(fallback_receipt.get("nameplate_bitmap_draw_count", -1)) == 0
		and int(fallback_receipt.get("advance_marker_bitmap_draw_count", -1)) == 0
		and int(fallback_receipt.get("procedural_chrome_draw_count", 0)) == 1
		and int(fallback_receipt.get("procedural_prompt_draw_count", 0)) == 1,
		"missing nameplate must force an all-or-nothing procedural campfire branch"
	)
	var debug_after_draw: Dictionary = catalog.get_debug_state()
	_expect(
		int(debug_after_draw.get("resource_probe_count", 0)) == 5
		and int(debug_after_draw.get("resource_load_count", 0)) == 4,
		"renderer fallback must never perform a late resource probe or load"
	)


func _verify_flow_renderer_callsites(
	viewport: SubViewport,
	bundle: Dictionary,
	taiji_dialogue_model: Dictionary,
	campfire_presentation: Dictionary
) -> void:
	var taiji_flow := FlowFixture.new()
	taiji_flow.node_kind = "taiji_elder"
	taiji_flow.bundle = bundle
	taiji_flow.model = {
		"node_kind": "taiji_elder",
		"title": "태극노인",
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"taiji_elder_presentation": {
			"enabled": true,
			"phase": "dialogue",
			"rpg_dialogue": taiji_dialogue_model,
		},
	}
	var taiji_receipt: Dictionary = await _draw_flow(
		viewport,
		taiji_flow,
		"Taiji production flow renderer"
	)
	_expect_bitmap_receipt(taiji_receipt, "Taiji production flow renderer", 1, 1)

	var campfire_flow := FlowFixture.new()
	campfire_flow.node_kind = "rest"
	campfire_flow.bundle = bundle
	campfire_flow.model = {
		"node_kind": "rest",
		"title": "모닥불",
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"campfire_presentation": campfire_presentation,
	}
	var campfire_receipt: Dictionary = await _draw_flow(
		viewport,
		campfire_flow,
		"campfire production flow renderer"
	)
	_expect_bitmap_receipt(campfire_receipt, "campfire production flow renderer", 0, 1)


func _draw_flow(
	viewport: SubViewport,
	flow: Object,
	label: String
) -> Dictionary:
	var canvas := FlowDrawCanvas.new()
	canvas.flow = flow
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(5):
		await process_frame
		if canvas.draw_count > 0:
			break
	var receipt := canvas.receipt.duplicate(true)
	_expect(
		canvas.draw_count > 0,
		"%s must execute through the fullscreen NODE_MODAL CanvasItem _draw" % label
	)
	canvas.queue_free()
	await process_frame
	return receipt


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
