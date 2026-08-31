extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleDrawContext := preload("res://scripts/core/battle_draw_context.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleScenePillarDrawPass := preload(
	"res://scripts/core/battle_scene_pillar_draw_pass.gd"
)
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkFusionIconKey := preload("res://scripts/characters/perk_fusion_icon_key.gd")
const PerkFusionLocalization := preload(
	"res://scripts/characters/perk_fusion_localization.gd"
)
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const StageRuntimeRouter := preload("res://scripts/stages/stage_runtime_router.gd")
const Stage1FallbackPillarRenderer := preload(
	"res://scripts/stages/stage1/stage1_fallback_pillar_renderer.gd"
)
const Stage1PillarBackground := preload(
	"res://scripts/stages/stage1/stage1_pillar_background.gd"
)
const Stage1PillarSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PRODUCTION_PILLAR_WIDTH := 80.0
const OUTER_VARIATION_MIN_PIXELS := 1000
const OUTPUT_DIR := "res://.godot/codex_captures/feedback15_ascension_result"
const HIGH_REFRESH_FPS := 144
const STATIC_FPS := 48
const SOURCE_IDS: Array[String] = ["heavenly_cape", "poseidon_trident"]
const ONE_BYPRODUCT_IDS: Array[String] = ["static_field"]
const THREE_BYPRODUCT_IDS: Array[String] = [
	"static_field",
	"reverb",
	"core_stabilize",
]
const REQUIRED_ICON_IDS: Array[String] = [
	"heavenly_cape",
	"poseidon_trident",
	"static_field",
	"reverb",
	"core_stabilize",
]
const FUSION_ID := "fusion_feedback15_ascension_visual_qa"
const FUSION_REVISION := 1


class RevealRuntimeState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}
	var modal_snapshot: Dictionary = {}

	func is_choice_active() -> bool:
		return true

	func is_perk_fusion_modal_active() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {
			"choice_active": true,
			"current_choices": [],
		}

	func get_perk_fusion_modal_snapshot() -> Dictionary:
		return modal_snapshot.duplicate(true)

	func get_perk_fusion_display_projection() -> Dictionary:
		return {}


class FixtureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class SilentBossSkillHudRenderer:
	extends RefCounted

	# Keep this visual fixture scoped to the modal and outer background. The
	# production Stage 1 HUD owner still resolves its dependency, but the
	# unrelated boss card contributes no pixels to this acceptance capture.
	func draw(_canvas: CanvasItem, _context: Dictionary) -> void:
		pass


class SilentBossSkillCooldownState:
	extends RefCounted

	func get_hud_context() -> Dictionary:
		return {}


class ProductionCanvas:
	extends Node2D

	var registry: Object = null
	var drawer: Object = BattleSceneDrawer.new()
	var production_draw_calls := 0
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var selected_character_type := "smasher"
	var battle_textures: Dictionary = {}
	var active_item_slots: Array = []
	var runtime_perk_gold := 0
	var special_gauge := 0.0
	var special_gauge_max := 500.0

	func _draw() -> void:
		production_draw_calls += 1
		drawer.draw(
			self,
			registry,
			{
				"view_size": Vector2(VIEW_SIZE),
				"width": PLAYFIELD_SIZE.x,
				"height": PLAYFIELD_SIZE.y,
				"pillar_width": PRODUCTION_PILLAR_WIDTH,
			}
		)


var _old_max_fps := 0
var _output_dir := ""
var _last_error := ""
var _viewport: SubViewport = null
var _canvas: ProductionCanvas = null
var _registry: FixtureRegistry = null
var _runtime_state: RevealRuntimeState = null
var _catalog: Object = null
var _icon_renderer: Object = null
var _overlay_renderer: Object = null
var _fusion_renderer: Object = null
var _battle_view_layout: Object = null
var _battle_draw_context: Object = null
var _pillar_draw_pass: Object = null
var _stage_runtime_router: Object = null
var _stage1_pillar_scene_drawer: Object = null
var _stage1_pillar_background: Object = null
var _stage1_fallback_pillar_renderer: Object = null
var _production_game_rect := Rect2()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_max_fps = int(Engine.max_fps)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback15 ascension-result visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Feedback15 ascension-result visual QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method().to_lower() != "mobile":
		_fail("Feedback15 ascension-result visual QA requires the mobile renderer")
		return

	LanguageSettings.set_test_locale_override("ko")
	_output_dir = ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_fail("Feedback15 ascension-result capture directory could not be created")
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)

	_runtime_state = RevealRuntimeState.new()
	_registry = FixtureRegistry.new()
	_catalog = RuntimePerkCatalog.new()
	_icon_renderer = RuntimePerkIconRenderer.new()
	_overlay_renderer = RuntimePerkOverlayRenderer.new()
	_fusion_renderer = _resolve_fusion_renderer()
	_battle_view_layout = BattleViewLayout.new()
	_battle_draw_context = BattleDrawContext.new()
	_pillar_draw_pass = BattleScenePillarDrawPass.new()
	_stage_runtime_router = StageRuntimeRouter.new()
	_stage1_pillar_scene_drawer = Stage1PillarSceneDrawer.new()
	_stage1_pillar_background = Stage1PillarBackground.new()
	_stage1_fallback_pillar_renderer = Stage1FallbackPillarRenderer.new()

	_registry.instances = {
		"battle_view_layout": _battle_view_layout,
		"battle_draw_context": _battle_draw_context,
		"battle_scene_pillar_draw_pass": _pillar_draw_pass,
		"stage_runtime_router": _stage_runtime_router,
		"stage1_pillar_scene_drawer": _stage1_pillar_scene_drawer,
		"stage1_pillar_background": _stage1_pillar_background,
		"stage1_fallback_pillar_renderer": _stage1_fallback_pillar_renderer,
		"stage1_dalji_boss_skill_hud_renderer": SilentBossSkillHudRenderer.new(),
		"stage1_dalji_boss_skill_cooldown_state": SilentBossSkillCooldownState.new(),
		"runtime_perk_state": _runtime_state,
		"runtime_perk_catalog": _catalog,
		"runtime_perk_icon_renderer": _icon_renderer,
		"runtime_perk_overlay_renderer": _overlay_renderer,
	}
	if not _prewarm_real_assets():
		_fail(_last_error)
		return
	_canvas = ProductionCanvas.new()
	_canvas.registry = _registry
	_viewport.add_child(_canvas)

	var one_result: Dictionary = await _capture_case(
		"01_one_acquired_reference_high_refresh",
		ONE_BYPRODUCT_IDS,
		HIGH_REFRESH_FPS,
		"high_refresh"
	)
	if one_result.is_empty():
		_fail(_last_error)
		return
	var three_high_result: Dictionary = await _capture_case(
		"02_three_acquired_high_refresh",
		THREE_BYPRODUCT_IDS,
		HIGH_REFRESH_FPS,
		"high_refresh"
	)
	if three_high_result.is_empty():
		_fail(_last_error)
		return

	Engine.max_fps = STATIC_FPS
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_fail("48 FPS did not activate the production FPS-cap/static HUD LOD")
		return
	var three_static_result: Dictionary = await _capture_case(
		"03_three_acquired_static_lod",
		THREE_BYPRODUCT_IDS,
		STATIC_FPS,
		"fps_cap"
	)
	if three_static_result.is_empty():
		_fail(_last_error)
		return

	var one_image: Image = one_result.get("image", null) as Image
	var three_high_image: Image = three_high_result.get("image", null) as Image
	var three_static_image: Image = three_static_result.get("image", null) as Image
	var three_receipt: Dictionary = three_high_result.get("receipt", {}) as Dictionary
	var modal_rect_value: Variant = three_receipt.get("panel_rect", Rect2())
	var modal_rect: Rect2 = modal_rect_value as Rect2 if modal_rect_value is Rect2 else Rect2()
	var one_vs_three_changed := _count_changed_pixels_in_rect(
		one_image,
		three_high_image,
		modal_rect
	)
	var high_vs_static_changed := _count_changed_pixels_in_rect(
		three_high_image,
		three_static_image,
		modal_rect
	)
	var outer_variation_pixels := _count_outer_variation_pixels(one_image)
	if not modal_rect.has_area():
		_fail("production reveal receipt did not expose the modal comparison rect")
		return
	if one_vs_three_changed <= 0:
		_fail("one-acquired and three-acquired captures must differ")
		return
	if high_vs_static_changed != 0:
		_fail(
			"identical three-acquired snapshots changed by %d pixels under static LOD"
			% high_vs_static_changed
		)
		return
	if outer_variation_pixels < OUTER_VARIATION_MIN_PIXELS:
		_fail(
			"production outer pillar/background remained flat (%d varied samples)"
			% outer_variation_pixels
		)
		return
	if _canvas.production_draw_calls < 3:
		_fail("BattleSceneDrawer production route did not draw every capture")
		return

	var one_receipt: Dictionary = one_result.get("receipt", {}) as Dictionary
	print(
		"feedback15_ascension_result_visual_qa: production_route=BattleSceneDrawer>RuntimePerkOverlayRenderer>PerkFusionOverlayRenderer calls=%d outer_route=BattleScenePillarDrawPass>Stage1PillarSceneDrawer>Stage1PillarBackground"
		% _canvas.production_draw_calls
	)
	print(
		"feedback15_ascension_result_visual_qa: receipt_one=filled:%d empty:%d zero_text:%d legacy_summary:%d"
		% [
			int(one_receipt.get("filled_count", -1)),
			int(one_receipt.get("empty_count", -1)),
			int(one_receipt.get("empty_text_draw_count", -1)),
			int(one_receipt.get("legacy_summary_draw_count", -1)),
		]
	)
	print(
		"feedback15_ascension_result_visual_qa: receipt_three=filled:%d empty:%d zero_text:%d legacy_summary:%d"
		% [
			int(three_receipt.get("filled_count", -1)),
			int(three_receipt.get("empty_count", -1)),
			int(three_receipt.get("empty_text_draw_count", -1)),
			int(three_receipt.get("legacy_summary_draw_count", -1)),
		]
	)
	print(
		"feedback15_ascension_result_visual_qa: pixels=one_vs_three_changed:%d high_vs_static_changed:%d"
		% [one_vs_three_changed, high_vs_static_changed]
	)
	print(
		"feedback15_ascension_result_visual_qa: outer_background_variation_pixels=%d"
		% outer_variation_pixels
	)
	print(
		"feedback15_ascension_result_visual_qa: fps=high:%d static:%d static_lod=fps_cap"
		% [HIGH_REFRESH_FPS, STATIC_FPS]
	)
	print(
		"feedback15_ascension_result_visual_qa: prewarm=backdrop+real_catalog+real_icons+outer_stage1 ids=%s"
		% ",".join(REQUIRED_ICON_IDS)
	)
	print(
		"feedback15_ascension_result_visual_qa: runtime=windowed_vulkan_mobile display=%s renderer=%s device=%s"
		% [
			DisplayServer.get_name(),
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print("feedback15_ascension_result_visual_qa: captures=3")
	print("feedback15_ascension_result_visual_qa: output_dir=%s" % _output_dir)
	_cleanup()
	await process_frame
	await RenderingServer.frame_post_draw
	print("feedback15_ascension_result_visual_qa: ok")
	# Let this coroutine return so its Image/receipt locals release before the
	# SceneTree shuts down; quitting from inside the live coroutine produces a
	# false ObjectDB leak diagnostic in non-verbose Vulkan runs.
	call_deferred("_quit_success")


func _quit_success() -> void:
	quit(0)


func _prewarm_real_assets() -> bool:
	if (
		_battle_view_layout == null
		or _battle_draw_context == null
		or _pillar_draw_pass == null
		or _stage_runtime_router == null
		or _stage1_pillar_scene_drawer == null
		or _stage1_pillar_background == null
	):
		_last_error = "production outer pillar owner chain was not available"
		return false
	var battle_layout: Dictionary = _battle_view_layout.build_game_layout(
		Vector2(VIEW_SIZE),
		PLAYFIELD_SIZE.x,
		PLAYFIELD_SIZE.y
	)
	_production_game_rect = Rect2(
		battle_layout.get("game_offset", Vector2.ZERO) as Vector2,
		battle_layout.get("game_size", Vector2.ZERO) as Vector2
	)
	if not _production_game_rect.has_area():
		_last_error = "production BattleViewLayout did not resolve the playfield rect"
		return false
	_stage1_pillar_background.call(
		"prewarm_assets",
		Vector2(VIEW_SIZE),
		_production_game_rect.position,
		_production_game_rect.size
	)
	var hanji_texture: Variant = _stage1_pillar_background.get("hanji_texture")
	if not (hanji_texture is Texture2D):
		_last_error = "production Stage1 pillar background did not prewarm"
		return false
	_stage1_pillar_scene_drawer.call(
		"prewarm_assets",
		Callable(_registry, "get_instance"),
		"smasher",
		"dalji"
	)
	if _fusion_renderer == null or not _fusion_renderer.has_method("prewarm_assets"):
		_last_error = "actual PerkFusionOverlayRenderer was not available"
		return false
	_fusion_renderer.call("prewarm_assets")
	var textures_value: Variant = _fusion_renderer.get("_textures")
	var textures: Dictionary = textures_value if textures_value is Dictionary else {}
	if not (textures.get("backdrop", null) is Texture2D):
		_last_error = "existing perk-fusion backdrop did not prewarm"
		return false

	if _catalog == null or not _catalog.has_method("get_perk_data"):
		_last_error = "actual RuntimePerkCatalog was not available"
		return false
	if str((_catalog.get_perk_data("heavenly_cape") as Dictionary).get("name", "")) != "천문개결":
		_last_error = "actual catalog did not resolve 천문개결"
		return false
	if str((_catalog.get_perk_data("poseidon_trident") as Dictionary).get("name", "")) != "쌍룡회류":
		_last_error = "actual catalog did not resolve 쌍룡회류"
		return false

	if _icon_renderer == null or not _icon_renderer.has_method("has_icon"):
		_last_error = "actual RuntimePerkIconRenderer was not available"
		return false
	if not _icon_renderer.has_method("prewarm_assets"):
		_last_error = "actual RuntimePerkIconRenderer did not expose its prewarm path"
		return false
	_icon_renderer.call("prewarm_assets")
	for icon_id: String in REQUIRED_ICON_IDS:
		if not bool(_icon_renderer.call("has_icon", icon_id)):
			_last_error = "real icon prewarm failed for %s" % icon_id
			return false
	for byproduct_id: String in THREE_BYPRODUCT_IDS:
		var display_name := PerkFusionLocalization.byproduct_name(byproduct_id).strip_edges()
		var description := PerkFusionLocalization.byproduct_detail(byproduct_id).strip_edges()
		if display_name.is_empty() or display_name == byproduct_id:
			_last_error = "real byproduct name was unavailable for %s" % byproduct_id
			return false
		if description.is_empty():
			_last_error = "real byproduct description was unavailable for %s" % byproduct_id
			return false
	var pair_id := PerkFusionIconKey.build(FUSION_ID, FUSION_REVISION, SOURCE_IDS)
	if (
		not _icon_renderer.has_method("prepare_fusion_pair_icon")
		or not bool(_icon_renderer.call(
			"prepare_fusion_pair_icon",
			pair_id,
			RuntimePerkIconRenderer.FUSION_PAIR_DEFAULT_SIZE,
			true
		))
	):
		_last_error = "real fusion-pair icon prewarm failed"
		return false
	return true


func _capture_case(
	name: String,
	byproduct_ids: Array[String],
	fps: int,
	lod_label: String
) -> Dictionary:
	Engine.max_fps = fps
	_runtime_state.modal_snapshot = _build_reveal_snapshot(byproduct_ids)
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw

	var receipt := _get_last_reveal_draw_receipt()
	var receipt_error := _validate_receipt(receipt, byproduct_ids)
	if not receipt_error.is_empty():
		_last_error = "%s: %s" % [name, receipt_error]
		return {}
	var image: Image = _viewport.get_texture().get_image()
	var output_path := _output_dir.path_join("%s.png" % name)
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_last_error = "%s did not produce a %dx%d image" % [name, VIEW_SIZE.x, VIEW_SIZE.y]
		return {}
	if image.save_png(output_path) != OK:
		_last_error = "%s could not save %s" % [name, output_path]
		return {}
	print(
		"feedback15_ascension_result_capture: %s acquired=%d lod=%s filled=%d empty=%d"
		% [
			output_path,
			byproduct_ids.size(),
			lod_label,
			int(receipt.get("filled_count", -1)),
			int(receipt.get("empty_count", -1)),
		]
	)
	return {
		"image": image,
		"receipt": receipt,
	}


func _build_reveal_snapshot(byproduct_ids: Array[String]) -> Dictionary:
	var record := {
		"fusion_id": FUSION_ID,
		"created_revision": FUSION_REVISION,
		"sources": SOURCE_IDS.duplicate(),
		"outcome": "byproduct",
		"raw_outcome": "byproduct",
		"option_penalties": {},
		"deleted_options": {},
		"commit_value_snapshots": {},
		"byproducts": byproduct_ids.duplicate(),
		"byproduct_payloads": {},
		"slot_reduction": 1,
	}
	return {
		"phase": "reveal",
		"candidate_ids": [],
		"highlight_index": 0,
		"selected_source_ids": SOURCE_IDS.duplicate(),
		"animation_remaining": 0.0,
		"committed_record": record,
	}


func _resolve_fusion_renderer() -> Object:
	if _overlay_renderer == null:
		return null
	var renderer_value: Variant = _overlay_renderer.get("_perk_fusion_overlay_renderer")
	return renderer_value as Object if renderer_value is Object else null


func _get_last_reveal_draw_receipt() -> Dictionary:
	var target: Object = _fusion_renderer
	if target == null or not target.has_method("get_last_reveal_draw_receipt"):
		target = _overlay_renderer
	if target == null or not target.has_method("get_last_reveal_draw_receipt"):
		return {}
	var value: Variant = target.call("get_last_reveal_draw_receipt")
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _validate_receipt(receipt: Dictionary, expected_ids: Array[String]) -> String:
	if receipt.is_empty():
		return "actual renderer did not publish get_last_reveal_draw_receipt()"
	if str(receipt.get("mode", "")) != "ascension":
		return "reveal receipt mode was not ascension"
	if int(receipt.get("slot_count", -1)) != 3:
		return "reveal receipt did not retain exactly three slot frames"
	if int(receipt.get("filled_count", -1)) != expected_ids.size():
		return "filled slot count did not match the committed record"
	if int(receipt.get("empty_count", -1)) != 3 - expected_ids.size():
		return "empty slot count did not preserve the remaining frames"
	if int(receipt.get("empty_text_draw_count", -1)) != 0:
		return "an empty slot drew placeholder text"
	if int(receipt.get("legacy_summary_draw_count", -1)) != 0:
		return "the deleted shared one-line summary still drew"
	var panel_rect_value: Variant = receipt.get("panel_rect", Rect2())
	if not (panel_rect_value is Rect2) or not (panel_rect_value as Rect2).has_area():
		return "reveal receipt did not expose the painted modal panel"
	var receipt_ids := _nonempty_string_ids(receipt.get("slot_ids", []))
	if receipt_ids != expected_ids:
		return "slot IDs were not injected in committed-record order: %s" % str(receipt_ids)
	var card_band_width_ratio := float(receipt.get("card_band_width_ratio", 0.0))
	if card_band_width_ratio < 0.55 or card_band_width_ratio > 0.65:
		return "three-card band width ratio fell outside 55-65 percent"
	var main_icon_scale := float(receipt.get("main_icon_scale_vs_legacy", 0.0))
	if main_icon_scale < 1.7 or main_icon_scale > 2.0:
		return "main fusion icon did not stay within the requested 1.7-2.0 scale"
	return ""


func _nonempty_string_ids(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if not (value is Array):
		return result
	for id_value: Variant in value as Array:
		var icon_id := str(id_value).strip_edges()
		if not icon_id.is_empty():
			result.append(icon_id)
	return result


func _count_changed_pixels(first: Image, second: Image) -> int:
	if first == null or second == null or first.is_empty() or second.is_empty():
		return -1
	if first.get_size() != second.get_size():
		return -1
	var first_copy := first.duplicate()
	var second_copy := second.duplicate()
	first_copy.convert(Image.FORMAT_RGBA8)
	second_copy.convert(Image.FORMAT_RGBA8)
	var first_data: PackedByteArray = first_copy.get_data()
	var second_data: PackedByteArray = second_copy.get_data()
	if first_data.size() != second_data.size():
		return -1
	var changed := 0
	for byte_index in range(0, first_data.size(), 4):
		if (
			first_data[byte_index] != second_data[byte_index]
			or first_data[byte_index + 1] != second_data[byte_index + 1]
			or first_data[byte_index + 2] != second_data[byte_index + 2]
			or first_data[byte_index + 3] != second_data[byte_index + 3]
		):
			changed += 1
	return changed


func _count_changed_pixels_in_rect(first: Image, second: Image, rect: Rect2) -> int:
	if first == null or second == null or first.is_empty() or second.is_empty():
		return -1
	if first.get_size() != second.get_size() or not rect.has_area():
		return -1
	var bounds := Rect2i(Vector2i.ZERO, first.get_size())
	var region := Rect2i(rect).intersection(bounds)
	if not region.has_area():
		return -1
	return _count_changed_pixels(first.get_region(region), second.get_region(region))


func _count_outer_variation_pixels(image: Image) -> int:
	if image == null or image.is_empty() or not _production_game_rect.has_area():
		return -1
	var copy := image.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	var reference: Color = copy.get_pixel(0, 0)
	var varied := 0
	for y in range(0, copy.get_height(), 4):
		for x in range(0, copy.get_width(), 4):
			if _production_game_rect.has_point(Vector2(float(x), float(y))):
				continue
			var sample: Color = copy.get_pixel(x, y)
			if (
				absf(sample.r - reference.r)
				+ absf(sample.g - reference.g)
				+ absf(sample.b - reference.b)
				> 0.04
			):
				varied += 1
	return varied


func _cleanup() -> void:
	Engine.max_fps = _old_max_fps
	LanguageSettings.set_test_locale_override("")
	if _overlay_renderer != null and _overlay_renderer.has_method("reset"):
		_overlay_renderer.call("reset")
	if _registry != null:
		_registry.instances.clear()
	if _stage1_pillar_background != null and _stage1_pillar_background.has_method("reset"):
		_stage1_pillar_background.call("reset")
	if _stage1_pillar_scene_drawer != null and _stage1_pillar_scene_drawer.has_method("reset_prewarm_cache"):
		_stage1_pillar_scene_drawer.call("reset_prewarm_cache")
	_fusion_renderer = null
	_overlay_renderer = null
	_icon_renderer = null
	_catalog = null
	_runtime_state = null
	_battle_view_layout = null
	_battle_draw_context = null
	_pillar_draw_pass = null
	_stage_runtime_router = null
	_stage1_pillar_scene_drawer = null
	_stage1_pillar_background = null
	_stage1_fallback_pillar_renderer = null
	_production_game_rect = Rect2()
	_registry = null
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.free()
	_viewport = null
	_canvas = null


func _fail(message: String) -> void:
	_cleanup()
	push_error(message)
	quit(1)
