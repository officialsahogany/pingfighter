extends SceneTree

const BattleBootResourcePrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const VIEW_SIZE := Vector2i(1180, 680)
const GAME_SIZE := Vector2(760.0, 750.0)
const RENDER_SCALE := 0.80
const GAME_OFFSET := Vector2(286.0, 40.0)
const DEFAULT_EVIDENCE_ROOT := "C:/Users/woduq/bosspong_backups/qa_evidence"
const MAX_PREWARM_FRAMES := 4096

var _runtime: Object = null
var _registry: ProductionRegistryAdapter = null
var _controller: Object = null
var _canvas: BattleCanvas = null
var _evidence_dir := ""
var _counts: Dictionary = {}


class SilentAudio:
	extends RefCounted

	func play_active_item() -> void:
		pass

	func play_item_get() -> void:
		pass


class TowerFlowOwner:
	extends RefCounted

	func prewarm_muhon_collection(_owner: Object) -> Dictionary:
		return {"accepted": true, "reason": "target_qa_stub"}


class ProductionRegistryAdapter:
	extends RefCounted

	var production_registry: Object = GameplayModuleRegistry.new()
	var audio := SilentAudio.new()
	var tower_flow_owner := TowerFlowOwner.new()

	func request_threaded_script(key: String) -> bool:
		if key == "mythic_item_runtime":
			return bool(production_registry.request_threaded_script(key))
		return true

	func is_threaded_script_ready(key: String) -> bool:
		if key == "mythic_item_runtime":
			return bool(production_registry.is_threaded_script_ready(key))
		return true

	func get_instance(key: String) -> Object:
		match key:
			"mythic_item_runtime":
				return production_registry.get_instance(key)
			"game_audio":
				return audio
			"tower_ascent_flow_owner":
				return tower_flow_owner
		return null

	func get_cached_mythic_runtime() -> Object:
		return production_registry.get_cached_instance("mythic_item_runtime")

	func clear_all() -> void:
		production_registry.clear_all()


class BattleCanvas:
	extends Node2D

	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var selected_character_type := "viper"
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var lingpet_state := ""
	var lingpet_id := ""
	var current_lingpet_id := ""
	var lingpet_slots: Array = []
	var lingpet_active_slot_index := -1
	var battle_textures: Dictionary = {}
	var smasher_skill_icon_textures: Dictionary = {}
	var viper_skill_icon_textures: Dictionary = {}
	var commando_skill_icon_textures: Dictionary = {}
	var boss_pos := Vector2(330.0, 42.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var runtime: Object = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.010, 0.014, 0.018, 1.0), true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE * RENDER_SCALE), Color(0.020, 0.045, 0.038, 1.0), true)
		if runtime == null:
			return
		runtime.draw_field_effects(self, null, Vector2.ZERO, null, null, {
			"game_offset": GAME_OFFSET,
			"game_size": GAME_SIZE,
			"render_scale": RENDER_SCALE,
			"selected_character_type": "viper",
		})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("venom_mist_boot_prewarm_visual_qa: windowed Vulkan rendering is required")
		quit(1)
		return
	DisplayServer.window_set_size(VIEW_SIZE)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().size = VIEW_SIZE
	_evidence_dir = _build_evidence_dir()
	if _evidence_dir.is_empty():
		quit(1)
		return
	var previous_conversion := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(false)
	_registry = ProductionRegistryAdapter.new()
	_controller = BattleBootResourcePrewarmController.new()
	_canvas = BattleCanvas.new()
	get_root().add_child(_canvas)
	if not await _finish_boot_plan():
		push_error("venom_mist_boot_prewarm_visual_qa: production boot prewarm plan timed out")
		await _finish(false, previous_conversion)
		return
	_runtime = _registry.get_cached_mythic_runtime()
	if _runtime == null or not bool(_runtime.get_venom_mist_fx_pipeline_status().get("host_prewarmed", false)):
		push_error("venom_mist_boot_prewarm_visual_qa: boot did not prewarm the registry-owned Venom Mist host")
		await _finish(false, previous_conversion)
		return
	_canvas.runtime = _runtime
	if not _runtime.equip_item("venom_mist_gauntlet", _canvas, _registry, {
		"mist_trigger_chance_pct": 100.0,
		"mist_duration_sec": 3.0,
	}, false):
		push_error("venom_mist_boot_prewarm_visual_qa: failed to equip Dokungong")
		await _finish(false, previous_conversion)
		return
	_runtime.try_spawn_venom_mist_at_boss(Vector2(380.0, 420.0), {"registry": _registry}, true)
	_advance_mist(8.0)
	await _settle_draw_frames(14)
	var activation_status: Dictionary = _runtime.get_venom_mist_fx_pipeline_status()
	await _capture("01_activation")
	_canvas.boss_pos = Vector2(330.0, 397.0)
	_advance_mist(6.0)
	await _settle_draw_frames(10)
	var boss_status: Dictionary = _runtime.get_venom_mist_fx_pipeline_status()
	await _capture("02_boss_entry_emphasis")
	var activation_host: Dictionary = activation_status.get("host", {})
	var boss_host: Dictionary = boss_status.get("host", {})
	var activation_count := int(_counts.get("01_activation", 0))
	var boss_count := int(_counts.get("02_boss_entry_emphasis", 0))
	var passed := (
		bool(activation_status.get("host_prewarmed", false))
		and bool(activation_status.get("host_attached", false))
		and bool(activation_host.get("visible", false))
		and not bool(activation_host.get("boss_in_field", true))
		and bool(boss_host.get("visible", false))
		and bool(boss_host.get("boss_in_field", false))
		and float(boss_host.get("boss_emphasis", 0.0)) > 0.0
		and activation_count >= 180
		and boss_count >= activation_count + 40
	)
	_write_manifest(passed, activation_host, boss_host)
	print("venom_mist_boot_prewarm_visual_qa: captures=2")
	print("venom_mist_boot_prewarm_visual_qa: strong_bright activation=%d boss_entry=%d" % [activation_count, boss_count])
	print("venom_mist_boot_prewarm_visual_qa: evidence_dir=%s" % _evidence_dir)
	if not passed:
		push_error("venom_mist_boot_prewarm_visual_qa: production boot/activation/boss-emphasis pixel seal failed")
	await _finish(passed, previous_conversion)


func _finish_boot_plan() -> bool:
	for _frame in range(MAX_PREWARM_FRAMES):
		if _controller.prewarm_stage_runtime_resources_step(_canvas, Callable(_registry, "get_instance"), false):
			return true
		await process_frame
	return false


func _advance_mist(frames: float) -> void:
	_runtime.venom_mist_runtime.update_runtime(_runtime, _canvas, _registry, frames)


func _settle_draw_frames(frame_count: int) -> void:
	for _frame in range(frame_count):
		_canvas.queue_redraw()
		await process_frame


func _capture(label: String) -> void:
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("venom_mist_boot_prewarm_visual_qa: empty capture for %s" % label)
		return
	var path := _evidence_dir.path_join("%s.png" % label)
	var result := image.save_png(path)
	if result != OK:
		push_error("venom_mist_boot_prewarm_visual_qa: save_png failed for %s (%d)" % [path, result])
		return
	_counts[label] = _count_strong_acid_pixels(image)


func _count_strong_acid_pixels(image: Image) -> int:
	var count := 0
	var min_x := int(GAME_OFFSET.x)
	var max_x := mini(image.get_width(), int(GAME_OFFSET.x + GAME_SIZE.x * RENDER_SCALE))
	var min_y := int(GAME_OFFSET.y)
	var max_y := mini(image.get_height(), int(GAME_OFFSET.y + GAME_SIZE.y * RENDER_SCALE))
	for y in range(min_y, max_y):
		for x in range(min_x, max_x):
			var color := image.get_pixel(x, y)
			if color.g >= 0.30 and color.r >= 0.16 and color.g - maxf(color.r, color.b) >= 0.10:
				count += 1
	return count


func _build_evidence_dir() -> String:
	var root := DEFAULT_EVIDENCE_ROOT
	for arg_value: String in OS.get_cmdline_user_args():
		if arg_value.begins_with("--evidence-root="):
			root = arg_value.trim_prefix("--evidence-root=")
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-").replace("T", "_")
	var path := root.path_join("venom_mist_boot_prewarm_%s_%d" % [stamp, OS.get_process_id()])
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error != OK:
		push_error("venom_mist_boot_prewarm_visual_qa: evidence directory create failed (%d): %s" % [error, path])
		return ""
	return path


func _write_manifest(passed: bool, activation_host: Dictionary, boss_host: Dictionary) -> void:
	var manifest := FileAccess.open(_evidence_dir.path_join("manifest.txt"), FileAccess.WRITE)
	if manifest == null:
		push_error("venom_mist_boot_prewarm_visual_qa: manifest create failed")
		return
	manifest.store_line("renderer=windowed_vulkan_mobile")
	manifest.store_line("view=1180x680")
	manifest.store_line("production_boot_owner=res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	manifest.store_line("production_runtime_owner=res://scripts/items/mythic_item_runtime.gd")
	manifest.store_line("fixture_runtime_prewarm_calls=0")
	manifest.store_line("capture_sequence=activation,boss_entry_emphasis")
	manifest.store_line("01_activation.strong_bright=%d" % int(_counts.get("01_activation", -1)))
	manifest.store_line("02_boss_entry_emphasis.strong_bright=%d" % int(_counts.get("02_boss_entry_emphasis", -1)))
	manifest.store_line("01_activation.visible=%s" % str(bool(activation_host.get("visible", false))))
	manifest.store_line("01_activation.boss_in_field=%s" % str(bool(activation_host.get("boss_in_field", false))))
	manifest.store_line("02_boss_entry_emphasis.visible=%s" % str(bool(boss_host.get("visible", false))))
	manifest.store_line("02_boss_entry_emphasis.boss_in_field=%s" % str(bool(boss_host.get("boss_in_field", false))))
	manifest.store_line("02_boss_entry_emphasis.value=%.3f" % float(boss_host.get("boss_emphasis", 0.0)))
	manifest.store_line("result=%s" % ("pass" if passed else "fail"))
	manifest.close()


func _finish(passed: bool, previous_conversion: bool) -> void:
	if _runtime != null:
		_runtime.tear_down_venom_mist_fx(true)
	if _canvas != null:
		_canvas.queue_free()
	await process_frame
	if _registry != null:
		_registry.clear_all()
	PerkConversionFlags.debug_set_enabled(previous_conversion)
	if passed:
		print("venom_mist_boot_prewarm_visual_qa: ok")
	quit(0 if passed else 1)
