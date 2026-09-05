extends SceneTree

const BattleBootResourcePrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const ITEM_ID := "venom_mist_gauntlet"
const MYTHIC_ITEM_RUNTIME_MODULE_KEY := "mythic_item_runtime"
const REVERSE_FIXTURE_ENV := "VENOM_MIST_DISABLE_BOOT_PREWARM_DISPATCH_FIXTURE"
const MAX_PREWARM_FRAMES := 4096

var _failures: Array[String] = []
var _dispatch_reverse_red_assertions := 0


class SilentAudio:
	extends RefCounted

	func play_active_item() -> void:
		pass

	func play_item_get() -> void:
		pass


class TowerFlowOwner:
	extends RefCounted

	func prewarm_muhon_collection(_owner: Object) -> Dictionary:
		return {"accepted": true, "reason": "target_seal_stub"}


class ProductionRegistryAdapter:
	extends RefCounted

	var production_registry: Object = GameplayModuleRegistry.new()
	var audio := SilentAudio.new()
	var tower_flow_owner := TowerFlowOwner.new()

	func request_threaded_script(key: String) -> bool:
		if key == MYTHIC_ITEM_RUNTIME_MODULE_KEY:
			return bool(production_registry.request_threaded_script(key))
		return true

	func is_threaded_script_ready(key: String) -> bool:
		if key == MYTHIC_ITEM_RUNTIME_MODULE_KEY:
			return bool(production_registry.is_threaded_script_ready(key))
		return true

	func get_instance(key: String) -> Object:
		match key:
			MYTHIC_ITEM_RUNTIME_MODULE_KEY:
				return production_registry.get_instance(key)
			"game_audio":
				return audio
			"tower_ascent_flow_owner":
				return tower_flow_owner
		return null

	func get_cached_mythic_runtime() -> Object:
		return production_registry.get_cached_instance(MYTHIC_ITEM_RUNTIME_MODULE_KEY)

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
		if runtime == null:
			return
		runtime.draw_field_effects(self, null, Vector2.ZERO, null, null, {
			"game_offset": Vector2.ZERO,
			"game_size": Vector2(760.0, 750.0),
			"render_scale": 1.0,
			"selected_character_type": "viper",
		})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var previous_conversion := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(false)
	await _verify_dispatch_removal_turns_production_path_red()
	await _verify_boot_and_stage_transition_rewarm_production_host()
	await _verify_unactivated_boot_host_retires_with_registry()
	_verify_draw_path_keeps_allocation_outside_draw()
	_verify_focused_runner_registration()
	for _cleanup_frame in range(4):
		await process_frame
	PerkConversionFlags.debug_set_enabled(previous_conversion)
	if _failures.is_empty():
		print("venom_mist_boot_prewarm_smoke: production_boot=1 first_activation=1 stage_transition_rewarm=1")
		print("venom_mist_boot_prewarm_smoke: dispatch_reverse_red=%d" % _dispatch_reverse_red_assertions)
		print("venom_mist_boot_prewarm_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_dispatch_removal_turns_production_path_red() -> void:
	var had_previous := OS.has_environment(REVERSE_FIXTURE_ENV)
	var previous_value := OS.get_environment(REVERSE_FIXTURE_ENV)
	OS.set_environment(REVERSE_FIXTURE_ENV, "1")
	var registry := ProductionRegistryAdapter.new()
	var controller := BattleBootResourcePrewarmController.new()
	var canvas := BattleCanvas.new()
	get_root().add_child(canvas)
	_expect(
		await _finish_boot_plan(controller, canvas, registry),
		"dispatch-removal copy must still finish the surrounding boot plan"
	)
	var runtime: Object = registry.get_cached_mythic_runtime()
	_expect(runtime != null, "production module registry must materialize mythic_item_runtime behind the boot gate")
	if runtime != null:
		canvas.runtime = runtime
		_equip_and_activate(runtime, canvas, registry, Vector2(380.0, 96.0))
		await _draw_activation_frames(canvas, runtime, registry, 8.0)
		var status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
		var host_status: Dictionary = status.get("host", {})
		_dispatch_reverse_red_assertions = 0
		if not bool(status.get("host_prewarmed", false)):
			_dispatch_reverse_red_assertions += 1
		if not bool(status.get("host_attached", false)):
			_dispatch_reverse_red_assertions += 1
		if not bool(host_status.get("visible", false)):
			_dispatch_reverse_red_assertions += 1
		_expect(
			_dispatch_reverse_red_assertions == 3,
			"removing the common mythic-runtime dispatch must turn host prewarm, attach, and visibility RED"
		)
		runtime.tear_down_venom_mist_fx(true)
	canvas.queue_free()
	await process_frame
	registry.clear_all()
	_restore_environment(REVERSE_FIXTURE_ENV, had_previous, previous_value)


func _verify_boot_and_stage_transition_rewarm_production_host() -> void:
	var registry := ProductionRegistryAdapter.new()
	var controller := BattleBootResourcePrewarmController.new()
	var canvas := BattleCanvas.new()
	get_root().add_child(canvas)
	_expect(await _finish_boot_plan(controller, canvas, registry), "production boot prewarm plan must finish")
	var runtime: Object = registry.get_cached_mythic_runtime()
	_expect(runtime != null, "production boot must retain the registry-owned mythic runtime instance")
	if runtime == null:
		canvas.queue_free()
		await process_frame
		registry.clear_all()
		return
	canvas.runtime = runtime
	var boot_status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	_expect(bool(boot_status.get("host_prewarmed", false)), "production boot plan must prewarm the Venom Mist host without a fixture call")
	_expect(bool(controller.get("battle_mythic_item_runtime_prewarmed")), "boot completion flag must follow verified host creation")
	_equip_and_activate(runtime, canvas, registry, Vector2(380.0, 96.0))
	await _draw_activation_frames(canvas, runtime, registry, 8.0)
	_assert_attached_visible(runtime, "first production activation")

	runtime.tear_down_venom_mist_fx(true)
	await process_frame
	await process_frame
	_expect(
		not bool(runtime.get_venom_mist_fx_pipeline_status().get("host_prewarmed", true)),
		"stage transition fixture must actually remove the battle-scoped host before re-entry"
	)
	canvas.current_stage = 2
	_expect(await _finish_boot_plan(controller, canvas, registry), "stage-transition runtime prewarm plan must finish")
	var transition_status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	_expect(bool(transition_status.get("host_prewarmed", false)), "stage transition must revalidate and re-prewarm a missing Venom Mist host")
	_equip_and_activate(runtime, canvas, registry, Vector2(380.0, 96.0))
	await _draw_activation_frames(canvas, runtime, registry, 8.0)
	_assert_attached_visible(runtime, "post-transition activation")
	runtime.tear_down_venom_mist_fx(true)
	canvas.queue_free()
	await process_frame
	registry.clear_all()


func _verify_unactivated_boot_host_retires_with_registry() -> void:
	var registry := ProductionRegistryAdapter.new()
	var controller := BattleBootResourcePrewarmController.new()
	var canvas := BattleCanvas.new()
	root.add_child(canvas)
	_expect(await _finish_boot_plan(controller, canvas, registry), "unused-host retirement must traverse production boot")
	var runtime: Object = registry.get_cached_mythic_runtime()
	var host: Node = runtime.field_effect_renderer.get("_venom_mist_fx_host")
	_expect(host != null and host.get_parent() == null, "unused boot host must exist outside the scene tree")
	var host_ref: WeakRef = weakref(host)
	host = null
	runtime = null
	registry.clear_all()
	await process_frame
	_expect(host_ref.get_ref() == null, "registry retirement must free the never-activated prewarmed Venom Mist host")
	print("[R9UnusedVenomHost] retired=%s" % (host_ref.get_ref() == null))
	# Clean the deliberate RED fixture after observing its surviving host.
	if host_ref.get_ref() != null:
		host_ref.get_ref().free()
	canvas.free()


func _finish_boot_plan(controller: Object, owner: Object, registry: Object) -> bool:
	for _frame in range(MAX_PREWARM_FRAMES):
		if controller.prewarm_stage_runtime_resources_step(owner, Callable(registry, "get_instance"), false):
			return true
		await process_frame
	return false


func _equip_and_activate(runtime: Object, owner: BattleCanvas, registry: Object, center: Vector2) -> void:
	_expect(runtime.equip_item(ITEM_ID, owner, registry, {
		"mist_trigger_chance_pct": 100.0,
		"mist_duration_sec": 3.0,
	}, false), "Dokungong must equip through the registry-owned production runtime")
	_expect(
		runtime.try_spawn_venom_mist_at_boss(center, {"registry": registry}, true),
		"Dokungong activation must start Venom Mist through the production runtime API"
	)


func _draw_activation_frames(canvas: BattleCanvas, runtime: Object, registry: Object, frames: float) -> void:
	runtime.venom_mist_runtime.update_runtime(runtime, canvas, registry, frames)
	for _frame in range(4):
		canvas.queue_redraw()
		await process_frame


func _assert_attached_visible(runtime: Object, label: String) -> void:
	var status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	var host_status: Dictionary = status.get("host", {})
	_expect(bool(status.get("host_attached", false)), "%s must attach the boot-owned host" % label)
	_expect(bool(host_status.get("visible", false)), "%s must make the Venom Mist host visible" % label)


func _verify_draw_path_keeps_allocation_outside_draw() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_field_effect_renderer.gd")
	var attach_start := source.find("func _get_or_attach_venom_mist_fx_host")
	var validity_start := source.find("func _is_valid_venom_mist_fx_host", attach_start)
	var attach_source := source.substr(attach_start, validity_start - attach_start) if attach_start >= 0 and validity_start > attach_start else ""
	_expect(not attach_source.contains("VenomMistFxHost.new()"), "draw-time Venom Mist attachment must not allocate a replacement host")
	var qa_source := FileAccess.get_file_as_string("res://tools/venom_mist_boot_prewarm_visual_qa.gd")
	_expect(not qa_source.contains("_runtime.prewarm_assets()"), "Vulkan QA must traverse boot prewarm instead of fixture-direct runtime prewarm")


func _verify_focused_runner_registration() -> void:
	const smoke_path := "res://tests/venom_mist_boot_prewarm_smoke.gd"
	var workflow_source := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://../.github/workflows/godot-ci.yml")
	)
	var pre_push_source := FileAccess.get_file_as_string("res://tools/run_pre_push_checks.ps1")
	_expect(workflow_source.count(smoke_path) == 1, "focused CI must register the Venom Mist boot-prewarm seal exactly once")
	_expect(pre_push_source.count(smoke_path) == 1, "pre-push must register the Venom Mist boot-prewarm seal exactly once")


func _restore_environment(key: String, had_previous: bool, previous_value: String) -> void:
	if had_previous:
		OS.set_environment(key, previous_value)
	else:
		OS.unset_environment(key)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
