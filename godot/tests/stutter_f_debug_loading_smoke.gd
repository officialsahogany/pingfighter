extends SceneTree

const Switcher := preload("res://scripts/core/battle_debug_menu_switcher.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const PerkPicker := preload("res://scripts/hud/runtime_perk_debug_picker.gd")
const LingpetPicker := preload("res://scripts/core/lingpet_debug_picker.gd")
const ResourcePrewarm := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const EntryPlan := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

var _failures: Array[String] = []


class Overlay:
	extends RefCounted
	var open := false
	func toggle(_owner: Object = null) -> void:
		open = not open
	func close() -> void:
		open = false
	func is_open() -> bool:
		return open
	func is_active() -> bool:
		return open


class CreatingRegistry:
	extends RefCounted
	var instances: Dictionary = {"battle_scene_modal_gate_controller": ModalGate.new()}
	var cold: Array[String] = []
	func get_instance(key: String) -> Object:
		if not instances.has(key):
			cold.append(key)
			instances[key] = Overlay.new()
		return instances[key]
	func get_cached_instance(key: String) -> Object:
		return instances.get(key)


class Owner:
	extends RefCounted
	var selected_character_type := "smasher"
	var redraws := 0
	func queue_redraw() -> void:
		redraws += 1


class Catalog:
	extends RefCounted
	var calls := 0
	var entries: Array = [{"id": "a", "name": "alpha", "max_level": 5}]
	func get_debug_perk_entries(_character: String = "") -> Array:
		calls += 1
		return entries


class CatalogRegistry:
	extends RefCounted
	var catalog: Object
	func get_instance(_key: String) -> Object:
		return catalog


class CountingPerkPicker:
	extends PerkPicker
	var warmed: Array[String] = []
	func _prewarm_text_entry(_font: Font, entry: Variant) -> void:
		warmed.append(str(entry.get("id", "")))


class StagedAsset:
	extends RefCounted
	var calls := 0
	func prewarm_assets_step(_catalog: Object = null, _owner: Object = null, _icons: Object = null) -> bool:
		calls += 1
		return calls >= 3


class AssetRegistry:
	extends RefCounted
	var perk := StagedAsset.new()
	var pet := StagedAsset.new()
	func get_instance(key: String) -> Object:
		return perk if key == "runtime_perk_debug_picker" else pet if key == "lingpet_debug_picker" else null


class LoadingController:
	extends ResourcePrewarm
	var scripts_ready := false
	var modules: Array[String] = []
	func _require_threaded_module_instance_ready(_getter: Callable, key: String) -> bool:
		if scripts_ready and not modules.has(key):
			modules.append(key)
		return scripts_ready


class CountingLingpetPicker:
	extends LingpetPicker
	var texture_requests: Array[String] = []
	func _get_entries() -> Array:
		return [
			{"id": "a", "visuals": {"companion_walk": "a.png"}},
			{"id": "b", "visuals": {"companion_walk": "b.png"}},
			{"id": "c", "visuals": {"companion_walk": "c.png"}},
		]
	func _get_texture(path: String) -> Texture2D:
		texture_requests.append(path)
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_cache_only_closing()
	_check_perk_cache_context()
	_check_staged_perk_text()
	_check_loading_completion()
	_check_lingpet_chunks()
	if _failures.is_empty():
		print("stutter_f_debug_loading_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _check_cache_only_closing() -> void:
	var registry := CreatingRegistry.new()
	var switcher := Switcher.new()
	var owner := Owner.new()
	var getter := Callable(registry, "get_instance")
	switcher.close_all(getter)
	switcher._is_debug_menu_open("ball_speed", getter)
	_expect(registry.cold.is_empty(), "Closing/status of unopened debug menus must not create them")
	registry = CreatingRegistry.new()
	getter = Callable(registry, "get_instance")
	switcher.switch_menu("stage_picker", owner, getter)
	_expect(registry.cold == ["stage_debug_picker"], "A direct cold stage open must create only the selected picker")
	switcher.switch_menu("stage_picker", owner, getter)
	_expect(not bool(registry.instances["stage_debug_picker"].open), "Same-key stage input must close the cached picker")
	switcher.switch_menu("weather_picker", owner, getter)
	_expect(registry.cold == ["stage_debug_picker", "weather_debug_picker"], "Direct switching must not construct unrelated closed menus")
	_expect(owner.redraws == 3 and bool(registry.instances["weather_debug_picker"].open), "Direct switching must preserve redraw and selected open behavior")


func _check_perk_cache_context() -> void:
	var prior_override: String = LanguageSettings._test_locale_override
	var prior_locale: String = TranslationServer.get_locale()
	var prior_conversion: bool = ConversionFlags.is_enabled()
	LanguageSettings.set_test_locale_override("ko")
	var owner := Owner.new()
	var catalog := Catalog.new()
	var registry := CatalogRegistry.new()
	registry.catalog = catalog
	var picker := PerkPicker.new()
	picker.prewarm_assets(catalog, owner)
	picker._tooltip_layout_cache["retained"] = {"value": 1}
	picker.prewarm_assets(catalog, owner)
	_expect(picker._tooltip_layout_cache.has("retained"), "Repeated ready prewarm must retain tooltip layouts")
	picker.toggle()
	picker.handle_input(InputEventMouseMotion.new(), owner, registry, Vector2(760, 750))
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	picker.handle_input(key, owner, registry, Vector2(760, 750))
	_expect(catalog.calls == 1, "Input and tab events must reuse the entries prepared during loading")
	owner.selected_character_type = "viper"
	picker._get_cached_entries(catalog, owner)
	_expect(catalog.calls == 2, "Character changes must invalidate custom catalogue entries")
	LanguageSettings.set_test_locale_override("en")
	picker._get_cached_entries(catalog, owner)
	_expect(catalog.calls == 3, "Locale changes must invalidate localized entries")
	ConversionFlags.debug_set_enabled(not prior_conversion)
	picker._get_cached_entries(catalog, owner)
	_expect(catalog.calls == 4, "Conversion catalogue changes must invalidate entries")
	var replacement := Catalog.new()
	picker._get_cached_entries(replacement, owner)
	_expect(replacement.calls == 1, "Replacing the catalogue must invalidate the previous catalogue cache")
	var empty := Catalog.new()
	empty.entries = []
	picker._get_cached_entries(empty, owner)
	picker._get_cached_entries(empty, owner)
	_expect(empty.calls == 1, "An empty catalogue must be retained as a valid cached result")
	ConversionFlags.debug_set_enabled(prior_conversion)
	LanguageSettings.set_test_locale_override(prior_override)
	TranslationServer.set_locale(prior_locale)


func _check_staged_perk_text() -> void:
	var picker: Object = CountingPerkPicker.new()
	_expect(picker.has_method("prewarm_assets_step"), "Perk text must expose staged loading preparation")
	if not picker.has_method("prewarm_assets_step"):
		return
	var catalog := Catalog.new()
	catalog.entries = [{"id": "a"}, {"id": "b"}, {"id": "c"}, {"id": "d"}, {"id": "e"}]
	var completed := false
	var calls := 0
	while not completed and calls < 16:
		var before: int = picker.warmed.size()
		completed = bool(picker.prewarm_assets_step(catalog, null, null))
		_expect(picker.warmed.size() - before <= 2, "One perk step must touch at most two entries")
		if not completed:
			_expect(not bool(picker._text_prewarmed), "Perk readiness must remain false while text is unfinished")
		calls += 1
	_expect(completed and picker.warmed == ["a", "b", "c", "d", "e"], "Staged text must prepare all entries in order")
	picker.prewarm_assets_step(catalog, null, null)
	_expect(picker.warmed.size() == 5 and catalog.calls == 1, "Completed text preparation must be idempotent")


func _check_loading_completion() -> void:
	var previous_reverse := OS.get_environment("STUTTER_F5_DEBUG_BOOT_REVERSE")
	OS.set_environment("STUTTER_F5_DEBUG_BOOT_REVERSE", "0")
	var controller := LoadingController.new()
	var registry := AssetRegistry.new()
	var getter := Callable(registry, "get_instance")
	var done := controller._run_stage_runtime_prewarm_step(null, getter, 1, 5)
	_expect(not done and registry.perk.calls == 0, "Production loading step must wait for debug module readiness")
	controller.scripts_ready = true
	var calls := 0
	while not done and calls < 64:
		done = controller._run_stage_runtime_prewarm_step(null, getter, 1, 5)
		calls += 1
	_expect(done and registry.perk.calls == 3 and registry.pet.calls == 3, "Loading must finish both staged debug asset owners before advancing")
	for module: String in ["stage_debug_picker", "lingpet_debug_picker", "battle_scene_modal_gate_controller"]:
		_expect(controller.modules.has(module), "Loading must instantiate the actual debug consumer: " + module)
	var requests: Array[Dictionary] = EntryPlan.collect_script_requests("smasher", 1)
	for path: String in ["res://scripts/core/stage_debug_picker.gd", "res://scripts/core/lingpet_debug_picker.gd"]:
		var found := false
		for request: Dictionary in requests:
			found = found or str(request.get("path", "")) == path
		_expect(found, "Entry must queue the debug script before staged construction: " + path)
	OS.set_environment("STUTTER_F5_DEBUG_BOOT_REVERSE", previous_reverse)


func _check_lingpet_chunks() -> void:
	var picker: Object = CountingLingpetPicker.new()
	_expect(picker.has_method("prewarm_assets_step"), "Lingpet card preparation must expose staged loading")
	if not picker.has_method("prewarm_assets_step"):
		return
	for expected_count in [1, 2, 3]:
		_expect(not bool(picker.prewarm_assets_step()), "A pet texture chunk must yield before the completion barrier")
		_expect(picker.texture_requests.size() == expected_count, "A pet chunk must request exactly one card texture")
	_expect(bool(picker.prewarm_assets_step()), "Pet presentation data must finish after the texture chunks")
	picker._prewarm_card_textures()
	_expect(picker.texture_requests.size() == 3, "First open must reuse the prewarmed pet card textures")
	picker.clear_for_tests()
	picker.prewarm_assets_step()
	_expect(picker.texture_requests.size() == 4, "Clearing pet caches must reset the loading cursor")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
