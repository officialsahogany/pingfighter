extends RefCounted

const ACQUISITION_CINEMATIC_SCRIPT_PATH := "res://scripts/items/mythic_item_acquisition_cinematic_v2.gd"
const MythicAcquisitionCinematic := preload("res://scripts/items/mythic_item_acquisition_cinematic_v2.gd")
const MythicAcquisitionCinematicStagedHost := preload(
	"res://scripts/items/mythic_item_acquisition_cinematic_staged_host.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MythicItemCatalogIconMetadata := preload("res://scripts/items/mythic_item_catalog_icon_metadata.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const PREWARM_TIME_BUDGET_USEC := 8000
const THREADED_HOST_BUILD_REVERSE_FIXTURE_ENV := "STUTTER_H_THREADED_CINEMATIC_BUILD_FIXTURE"

var _item_texture_prewarm_paths: Array[String] = []
var _item_texture_prewarm_index := 0
var _item_textures_prewarmed := false
var _host_prewarm_step_index := 0
var _host_prewarm_candidate: Node2D = null
var _host_build_worker: Thread = null
var _host_prewarm_debug_label := "host.create"
var _host_built_on_main := false
var host_build_elapsed_usec := 0

const CONTINUE_HINT_TEXT := "클릭해 계속"


func prewarm(runtime: Object, owner: Object = null, registry: Object = null) -> void:
	while not prewarm_step(runtime, owner, registry):
		pass


func prewarm_step(
	runtime: Object,
	owner: Object = null,
	registry: Object = null,
	budget_usec: int = PREWARM_TIME_BUDGET_USEC
) -> bool:
	var deadline_usec := Time.get_ticks_usec() + maxi(budget_usec, 0)
	if not prewarm_static_assets_step():
		return false
	if not prewarm_item_textures_step(_remaining_budget_usec(deadline_usec)):
		return false
	if not (owner is Node):
		return true
	if runtime.acquisition_cinematic == null:
		if not _prewarm_host_creation_step(runtime, owner):
			return false
	if runtime.acquisition_cinematic.has_method("prewarm_runtime_nodes_step"):
		while not bool(runtime.acquisition_cinematic.call("prewarm_runtime_nodes_step")):
			if Time.get_ticks_usec() >= deadline_usec:
				return false
	runtime.acquisition_cinematic.reset(registry)
	_host_prewarm_debug_label = "done"
	return true


func get_prewarm_debug_label() -> String:
	return _host_prewarm_debug_label


func _prewarm_host_creation_step(runtime: Object, owner: Object) -> bool:
	match _host_prewarm_step_index:
		0:
			_host_prewarm_debug_label = "host.create"
			_host_prewarm_candidate = MythicAcquisitionCinematicStagedHost.new()
			_host_prewarm_candidate.begin_incremental_prewarm()
			_host_prewarm_step_index = 1
			return false
		1:
			_host_prewarm_debug_label = "host.build_request"
			if not OS.has_environment(THREADED_HOST_BUILD_REVERSE_FIXTURE_ENV):
				# Texture preparation has already finished. This retained graph is
				# mostly RenderingServer-backed materials and nodes. Build on the
				# server's owner thread; the reverse fixture measures worker waits.
				var started := Time.get_ticks_usec()
				_host_prewarm_candidate.call("build_detached_runtime_nodes")
				host_build_elapsed_usec = Time.get_ticks_usec() - started
				_host_built_on_main = true
				_host_prewarm_step_index = 2
				return false
			_host_build_worker = Thread.new()
			var start_error := _host_build_worker.start(
				Callable(self, "_build_host_nodes_on_worker").bind(_host_prewarm_candidate)
			)
			if start_error != OK:
				push_error("Failed to start mythic cinematic staged host builder")
				_host_build_worker = null
				_host_prewarm_candidate = null
				_host_prewarm_step_index = 0
				return false
			_host_prewarm_step_index = 2
			return false
		2:
			_host_prewarm_debug_label = "host.build_poll"
			if _host_built_on_main:
				_host_built_on_main = false
				_host_prewarm_step_index = 3
				return false
			if _host_build_worker == null:
				_host_prewarm_step_index = 0
				return false
			if _host_build_worker.is_alive():
				return false
			_host_build_worker.wait_to_finish()
			_host_build_worker = null
			_host_prewarm_step_index = 3
			return false
		3:
			_host_prewarm_debug_label = "host.attach"
			if _host_prewarm_candidate != null:
				(owner as Node).add_child(_host_prewarm_candidate)
				runtime.acquisition_cinematic = _host_prewarm_candidate
			_host_prewarm_candidate = null
			_host_prewarm_step_index = 4
			return false
		4:
			_host_prewarm_step_index = 0
			return true
	return false


func _build_host_nodes_on_worker(host: Node2D) -> void:
	if host != null and is_instance_valid(host):
		host.call("build_detached_runtime_nodes")


# Warms the per-item mythic icon sheets into the ProjectResourceLoader path
# cache so trigger()'s _load_item_texture does not pay a cold texture load
# inside the first-pickup store sample. Sheets are 7~39KB each; the whole
# batch is a few ms on a loading/intro frame.
func prewarm_item_textures() -> void:
	while not prewarm_item_textures_step():
		pass


func prewarm_item_textures_step(budget_usec: int = PREWARM_TIME_BUDGET_USEC) -> bool:
	if _item_textures_prewarmed:
		return true
	var deadline_usec := Time.get_ticks_usec() + maxi(budget_usec, 0)
	if _item_texture_prewarm_paths.is_empty():
		var seen_paths: Dictionary = {}
		for path_value in MythicItemCatalogIconMetadata.MYTHIC_ICON_SHEET_PATHS.values():
			var path := str(path_value)
			if path != "" and not seen_paths.has(path):
				seen_paths[path] = true
				_item_texture_prewarm_paths.append(path)
		for path_value in RuntimePerkIconRenderer.PERK_SHEET_PATHS.values():
			var path := str(path_value)
			if path != "" and not seen_paths.has(path):
				seen_paths[path] = true
				_item_texture_prewarm_paths.append(path)
	while _item_texture_prewarm_index < _item_texture_prewarm_paths.size():
		ProjectResourceLoader.load_imported_texture(
			_item_texture_prewarm_paths[_item_texture_prewarm_index]
		)
		_item_texture_prewarm_index += 1
		if Time.get_ticks_usec() >= deadline_usec:
			return false
	_item_textures_prewarmed = true
	_item_texture_prewarm_paths.clear()
	_item_texture_prewarm_index = 0
	return true


func _remaining_budget_usec(deadline_usec: int) -> int:
	return maxi(deadline_usec - Time.get_ticks_usec(), 0)


func reset(runtime: Object, registry: Object = null) -> void:
	if runtime.acquisition_cinematic != null:
		runtime.acquisition_cinematic.reset(registry)


func is_active(runtime: Object) -> bool:
	return runtime.acquisition_cinematic != null and runtime.acquisition_cinematic.is_active()


func start(
	runtime: Object,
	acquired_item_data: Dictionary,
	pickup_position: Vector2,
	owner: Object,
	registry: Object = null,
	target_player_center_override: Vector2 = Vector2.INF,
	context_constants: Dictionary = {},
	fallback_player_center: Vector2 = Vector2.ZERO
) -> bool:
	if acquired_item_data.is_empty():
		return false
	if not should_use_item_data(acquired_item_data):
		return false
	prewarm_assets()
	if runtime.acquisition_cinematic == null and not ensure_host(runtime, owner):
		return false
	runtime.acquisition_cinematic.trigger(
		acquired_item_data,
		pickup_position,
		resolve_player_center(owner, context_constants, fallback_player_center) if target_player_center_override == Vector2.INF else target_player_center_override,
		registry
	)
	return true


func handle_input(runtime: Object, event: InputEvent, registry: Object = null) -> bool:
	if runtime.acquisition_cinematic == null:
		return false
	return runtime.acquisition_cinematic.handle_input(event, registry)


func get_snapshot(runtime: Object) -> Dictionary:
	if runtime.acquisition_cinematic == null:
		return {}
	return runtime.acquisition_cinematic.get_snapshot()


func update(
	runtime: Object,
	delta: float,
	registry: Object = null,
	owner: Object = null
) -> void:
	if runtime.acquisition_cinematic == null:
		return
	var was_active: bool = runtime.acquisition_cinematic.is_active()
	var previous_snapshot: Dictionary = (
		runtime.acquisition_cinematic.get_snapshot()
		if was_active and runtime.acquisition_cinematic.has_method("get_snapshot")
		else {}
	)
	runtime.acquisition_cinematic.update(delta, registry)
	_sync_continue_hint(runtime.acquisition_cinematic)
	if was_active and not runtime.acquisition_cinematic.is_active():
		_notify_natural_completion(previous_snapshot, owner, registry)


func _sync_continue_hint(cinematic: Object) -> void:
	if cinematic == null or not cinematic.has_method("get_snapshot"):
		return
	var description_value: Variant = cinematic.get("_description_label")
	if not (description_value is Label):
		return
	var description_label := description_value as Label
	var snapshot_value: Variant = cinematic.call("get_snapshot")
	var snapshot: Dictionary = snapshot_value if snapshot_value is Dictionary else {}
	var item_data_value: Variant = snapshot.get("item_data", {})
	var item_data: Dictionary = item_data_value if item_data_value is Dictionary else {}
	var base_description := str(item_data.get("reveal_description", ""))
	var waiting_for_click := (
		cinematic.has_method("is_waiting_for_click")
		and bool(cinematic.call("is_waiting_for_click"))
	)
	description_label.text = base_description
	if waiting_for_click:
		var hint := LanguageSettings.translate_text(CONTINUE_HINT_TEXT)
		description_label.text = (
			"%s\n%s" % [base_description, hint]
			if not base_description.is_empty()
			else hint
		)


func _notify_natural_completion(
	previous_snapshot: Dictionary,
	owner: Object,
	registry: Object
) -> void:
	var item_data_value: Variant = previous_snapshot.get("item_data", {})
	var item_data: Dictionary = item_data_value if item_data_value is Dictionary else {}
	var perk_id: String = str(
		item_data.get("perk_id", item_data.get("id", ""))
	).strip_edges()
	if perk_id == "" or registry == null or not registry.has_method("get_instance"):
		return
	var runtime_perk_state: Object = registry.get_instance("runtime_perk_state")
	if (
		runtime_perk_state != null
		and runtime_perk_state.has_method("on_angel_blessing_acquisition_cinematic_finished")
	):
		runtime_perk_state.on_angel_blessing_acquisition_cinematic_finished(
			perk_id,
			owner,
			registry
		)


func get_cinematic_script() -> Variant:
	return MythicAcquisitionCinematic


func prewarm_assets() -> void:
	var cinematic_script: Variant = get_cinematic_script()
	if cinematic_script != null and cinematic_script.has_method("prewarm_assets"):
		cinematic_script.prewarm_assets()
		return
	while not prewarm_static_assets_step():
		pass


func prewarm_static_assets() -> void:
	prewarm_assets()


func prewarm_static_assets_step() -> bool:
	var cinematic_script: Variant = get_cinematic_script()
	if cinematic_script == null:
		return true
	if cinematic_script.has_method("prewarm_assets_step"):
		return bool(cinematic_script.prewarm_assets_step())
	if cinematic_script.has_method("prewarm_assets"):
		cinematic_script.prewarm_assets()
	return true


func ensure_host(runtime: Object, owner: Object) -> bool:
	if runtime.acquisition_cinematic != null:
		return true
	if not (owner is Node):
		return false
	var cinematic_script: Variant = get_cinematic_script()
	if cinematic_script == null:
		return false
	var node: Node2D = cinematic_script.new()
	(owner as Node).add_child(node)
	runtime.acquisition_cinematic = node
	return true


func should_use_item_data(item_data: Dictionary) -> bool:
	var cinematic_script: Variant = get_cinematic_script()
	if cinematic_script == null:
		return false
	return bool(cinematic_script.should_use_item_data(item_data))


func resolve_player_center(
	owner: Object,
	context_constants: Dictionary = {},
	fallback_player_center: Vector2 = Vector2.ZERO
) -> Vector2:
	var cinematic_script: Variant = get_cinematic_script()
	if cinematic_script == null:
		return fallback_player_center
	return cinematic_script.resolve_player_center(owner, context_constants)
