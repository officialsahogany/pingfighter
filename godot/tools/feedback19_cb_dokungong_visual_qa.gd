extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_SIZE := Vector2(760.0, 750.0)
const GAME_OFFSET := Vector2(630.0, 248.0)
const BACKGROUND := Color(0.012, 0.018, 0.022, 1.0)
const PLAYFIELD_BACKGROUND := Color(0.025, 0.050, 0.045, 1.0)
const DEFAULT_EVIDENCE_ROOT := "C:/Users/woduq/bosspong_backups/qa_evidence"

var _runtime: Object = null
var _owner: QaOwner = null
var _registry: QaRegistry = null
var _canvas: QaCanvas = null
var _evidence_dir := ""
var _counts: Dictionary = {}
var _lod_statuses: Dictionary = {}


class QaOwner:
	extends RefCounted

	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var selected_character_type := "viper"
	var current_stage := 1
	var boss_pos := Vector2(330.0, 42.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0

	func queue_redraw() -> void:
		pass


class QaAudio:
	extends RefCounted

	func play_active_item() -> void:
		pass

	func play_item_get() -> void:
		pass


class QaRegistry:
	extends RefCounted

	var runtime: Object
	var audio := QaAudio.new()

	func _init(next_runtime: Object) -> void:
		runtime = next_runtime

	func get_instance(key: String) -> Object:
		match key:
			"mythic_item_runtime":
				return runtime
			"game_audio":
				return audio
		return null


class QaCanvas:
	extends Node2D

	var runtime: Object = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), PLAYFIELD_BACKGROUND, true)
		draw_line(GAME_OFFSET, GAME_OFFSET + Vector2(GAME_SIZE.x, 0.0), Color(0.20, 0.34, 0.28, 1.0), 2.0)
		draw_line(GAME_OFFSET + Vector2(0.0, GAME_SIZE.y - 2.0), GAME_OFFSET + GAME_SIZE - Vector2(0.0, 2.0), Color(0.20, 0.34, 0.28, 1.0), 2.0)
		if runtime != null:
			runtime.draw_field_effects(self, null, Vector2.ZERO, null, null, {
				"game_offset": GAME_OFFSET,
				"game_size": GAME_SIZE,
				"render_scale": 1.0,
				"selected_character_type": "viper",
			})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback19_cb_dokungong_visual_qa: windowed Vulkan rendering is required")
		quit(1)
		return
	DisplayServer.window_set_size(VIEW_SIZE)
	get_root().size = VIEW_SIZE
	_evidence_dir = _build_evidence_dir()
	if _evidence_dir.is_empty():
		quit(1)
		return
	var previous_conversion := PerkConversionFlags.is_enabled()
	var previous_max_fps := int(Engine.get("max_fps"))
	PerkConversionFlags.debug_set_enabled(false)
	Engine.set("max_fps", 90)
	BattleRenderQuality.reset_cache_for_test()
	_runtime = MythicItemRuntime.new()
	_owner = QaOwner.new()
	_registry = QaRegistry.new(_runtime)
	while not _runtime.prewarm_initialization_step(false):
		pass
	_runtime.debug_management_menu = null
	_runtime.prewarm_assets()
	if not _runtime.equip_item("venom_mist_gauntlet", _owner, _registry, {
		"mist_trigger_chance_pct": 100.0,
		"mist_duration_sec": 3.0,
	}, false):
		push_error("feedback19_cb_dokungong_visual_qa: failed to equip Dokungong")
		PerkConversionFlags.debug_set_enabled(previous_conversion)
		quit(1)
		return
	_canvas = QaCanvas.new()
	_canvas.runtime = _runtime
	get_root().add_child(_canvas)
	await _capture("00_before_activation")
	_runtime.try_spawn_venom_mist_at_boss(Vector2(380.0, 96.0), {"registry": _registry}, true)
	_advance_mist(7.0)
	_canvas.queue_redraw()
	await process_frame
	_canvas.queue_redraw()
	await process_frame
	for _wait_frame in range(14):
		await process_frame
	await _capture("01_activation")
	_advance_mist(18.0)
	await _capture("02_sustain")
	_lod_statuses["full"] = _runtime.get_venom_mist_fx_pipeline_status().get("host", {})
	_lod_statuses["static_72"] = await _set_production_lod_and_wait(72)
	await _capture("03_static_lod_72")
	_lod_statuses["high_refresh_144"] = await _set_production_lod_and_wait(144)
	await _capture("04_high_refresh_lod_144")
	Engine.set("max_fps", 90)
	BattleRenderQuality.reset_cache_for_test()
	_canvas.queue_redraw()
	await process_frame
	_runtime.venom_mist_timer_frames = 13.0
	await _capture("05_dissipation")
	_runtime.clear_venom_mist_round_state()
	await _capture("06_after_cleanup")
	var before_count: int = int(_counts.get("00_before_activation", 0))
	var activation_count: int = int(_counts.get("01_activation", 0))
	var sustain_count: int = int(_counts.get("02_sustain", 0))
	var dissipation_count: int = int(_counts.get("05_dissipation", 0))
	var cleanup_count: int = int(_counts.get("06_after_cleanup", 0))
	var full_status: Dictionary = _lod_statuses.get("full", {})
	var static_status: Dictionary = _lod_statuses.get("static_72", {})
	var high_refresh_status: Dictionary = _lod_statuses.get("high_refresh_144", {})
	var full_amount := int(full_status.get("particle_effective_amount", 0))
	var full_particle_alpha := float(full_status.get("particle_alpha_scale", 0.0))
	var lod_passed := (
		is_equal_approx(float(static_status.get("quality_scale", 0.0)), BattleRenderQuality.FPS_CAP_EFFECT_SCALE)
		and is_equal_approx(float(high_refresh_status.get("quality_scale", 0.0)), BattleRenderQuality.HIGH_REFRESH_EFFECT_SCALE)
		and int(static_status.get("particle_effective_amount", full_amount)) < full_amount
		and int(high_refresh_status.get("particle_effective_amount", full_amount)) < full_amount
		and float(static_status.get("particle_alpha_scale", full_particle_alpha)) < full_particle_alpha
		and float(high_refresh_status.get("particle_alpha_scale", full_particle_alpha)) < full_particle_alpha
		and bool(static_status.get("core_visible", false))
		and bool(high_refresh_status.get("core_visible", false))
	)
	var passed := (
		activation_count >= before_count + 420
		and sustain_count >= before_count + 700
		and dissipation_count > before_count + 180
		and dissipation_count < sustain_count
		and cleanup_count <= before_count + 8
		and lod_passed
	)
	_write_manifest(passed)
	_runtime.tear_down_venom_mist_fx(true)
	_canvas.queue_free()
	await process_frame
	Engine.set("max_fps", previous_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	PerkConversionFlags.debug_set_enabled(previous_conversion)
	print("feedback19_cb_dokungong_visual_qa: captures=7")
	print("feedback19_cb_dokungong_visual_qa: strong_bright before=%d activation=%d sustain=%d dissipation=%d cleanup=%d" % [before_count, activation_count, sustain_count, dissipation_count, cleanup_count])
	print("feedback19_cb_dokungong_visual_qa: lod full=%d@%.3f static72=%d@%.3f high144=%d@%.3f" % [
		full_amount,
		full_particle_alpha,
		int(static_status.get("particle_effective_amount", 0)),
		float(static_status.get("particle_alpha_scale", 0.0)),
		int(high_refresh_status.get("particle_effective_amount", 0)),
		float(high_refresh_status.get("particle_alpha_scale", 0.0)),
	])
	print("feedback19_cb_dokungong_visual_qa: evidence_dir=%s" % _evidence_dir)
	if not passed:
		push_error("feedback19_cb_dokungong_visual_qa: bright progression or production LOD seal failed")
		quit(1)
		return
	print("feedback19_cb_dokungong_visual_qa: ok")
	quit(0)


func _advance_mist(frames: float) -> void:
	_runtime.venom_mist_runtime.update_runtime(_runtime, _owner, _registry, frames)


func _set_production_lod_and_wait(max_fps: int) -> Dictionary:
	Engine.set("max_fps", max_fps)
	BattleRenderQuality.reset_cache_for_test()
	_canvas.queue_redraw()
	for _frame in range(120):
		await process_frame
	return _runtime.get_venom_mist_fx_pipeline_status().get("host", {})


func _capture(label: String) -> void:
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("feedback19_cb_dokungong_visual_qa: empty capture for %s" % label)
		quit(1)
		return
	var path := _evidence_dir.path_join("%s.png" % label)
	var result := image.save_png(path)
	if result != OK:
		push_error("feedback19_cb_dokungong_visual_qa: save_png failed for %s (%d)" % [path, result])
		quit(1)
		return
	_counts[label] = _count_strong_acid_pixels(image)


func _count_strong_acid_pixels(image: Image) -> int:
	var count := 0
	var min_x := int(GAME_OFFSET.x)
	var max_x := mini(image.get_width(), int(GAME_OFFSET.x + GAME_SIZE.x))
	var min_y := int(GAME_OFFSET.y)
	var max_y := mini(image.get_height(), int(GAME_OFFSET.y + GAME_SIZE.y))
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
	var path := root.path_join("feedback19_cb_dokungong_%s_%d" % [stamp, OS.get_process_id()])
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error != OK:
		push_error("feedback19_cb_dokungong_visual_qa: evidence directory create failed (%d): %s" % [error, path])
		return ""
	return path


func _write_manifest(passed: bool) -> void:
	var manifest := FileAccess.open(_evidence_dir.path_join("manifest.txt"), FileAccess.WRITE)
	if manifest == null:
		push_error("feedback19_cb_dokungong_visual_qa: manifest create failed")
		return
	manifest.store_line("renderer=windowed_vulkan_mobile")
	manifest.store_line("view=2020x1246")
	manifest.store_line("production_owner=res://scripts/items/mythic_item_runtime.gd::draw_field_effects")
	manifest.store_line("capture_sequence=before_activation,activation,sustain,static_lod_72,high_refresh_lod_144,dissipation,after_cleanup")
	for label: String in ["00_before_activation", "01_activation", "02_sustain", "03_static_lod_72", "04_high_refresh_lod_144", "05_dissipation", "06_after_cleanup"]:
		manifest.store_line("%s.strong_bright=%d" % [label, int(_counts.get(label, -1))])
	for lod_label: String in ["full", "static_72", "high_refresh_144"]:
		var status: Dictionary = _lod_statuses.get(lod_label, {})
		manifest.store_line("lod.%s.quality_scale=%.3f" % [lod_label, float(status.get("quality_scale", 0.0))])
		manifest.store_line("lod.%s.particle_effective_amount=%d" % [lod_label, int(status.get("particle_effective_amount", -1))])
		manifest.store_line("lod.%s.particle_alpha_scale=%.3f" % [lod_label, float(status.get("particle_alpha_scale", 0.0))])
	manifest.store_line("result=%s" % ("pass" if passed else "fail"))
	manifest.close()
