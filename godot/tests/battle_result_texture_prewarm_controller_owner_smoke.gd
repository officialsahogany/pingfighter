extends SceneTree

const BattleResultTexturePrewarmController := preload(
	"res://scripts/resources/battle_result_texture_prewarm_controller.gd"
)
const TextureStore := preload("res://scripts/resources/battle_texture_spec_store.gd")
const ResourceCache := preload("res://scripts/resources/project_resource_loader.gd")

var _failures: Array[String] = []
var _cache_probe_count: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_deferred_queue_contract()
	_verify_before_first_score_prewarm_is_keyed_and_idempotent()
	_verify_battle_resources_delegates_state_ownership()
	await _verify_real_threaded_handoff_and_cache_receipts()

	if _failures.is_empty():
		print("battle_result_texture_prewarm_controller_owner_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_deferred_queue_contract() -> void:
	var controller: Object = BattleResultTexturePrewarmController.new()
	controller.set("_trace_enabled", true)
	controller.queue_result_texture_prewarm(
		[
			{
				"keys": ["player_victory_sheet"],
				"path": "res://tests/fixtures/deferred_result_texture.png",
			},
		],
		1
	)
	_expect(controller.has_result_texture_prewarm_work(), "queued result work should be observable before its delay elapses")
	_expect(
		not bool(controller.update_result_texture_prewarm(
			Callable(self, "_is_texture_spec_loaded"),
			Callable(self, "_try_store_cached_texture_spec"),
			Callable(self, "_store_texture_spec")
		)),
		"the first update should consume one delay frame without resolving specs"
	)
	_expect(_cache_probe_count == 0, "delay frames should defer cache probing too")
	_expect(
		bool(controller.update_result_texture_prewarm(
			Callable(self, "_is_texture_spec_loaded"),
			Callable(self, "_try_store_cached_texture_spec"),
			Callable(self, "_store_texture_spec")
		)),
		"the next update should finish when the queued spec is already cached"
	)
	_expect(_cache_probe_count == 1, "the queued spec should be cache-probed exactly once after the delay")
	_expect(not controller.has_result_texture_prewarm_work(), "completed cached result work should leave no queued state")
	_expect(not controller.is_threaded_prewarm_in_flight(), "cached result work should not leave a threaded request active")
	var receipt: Dictionary = controller.get_diagnostics()
	_expect(int(receipt.get("delay_updates", 0)) == 1, "receipt must identify the no-work delay frame")
	_expect(int(receipt.get("project_cache_hits", 0)) == 1 and int(receipt.get("threaded_requests", -1)) == 0, "project cache hit must not be called a cold threaded handoff")


func _verify_battle_resources_delegates_state_ownership() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/resources/battle_resources.gd")
	_expect(
		source.find("BattleResultTexturePrewarmController") >= 0,
		"BattleResources should compose the dedicated result texture prewarm controller"
	)
	_expect(
		source.find("var _result_texture_prewarm_jobs") < 0,
		"BattleResources should not retain the result prewarm job queue"
	)
	_expect(
		source.find("var _result_texture_prewarm_pending") < 0,
		"BattleResources should not retain deferred result prewarm state"
	)
	_expect(
		source.find("ResourceLoader.load_threaded_get_status(_result_texture_prewarm_path") < 0,
		"BattleResources should not poll the result texture worker directly"
	)
	_expect(
		source.find("prewarm_result_textures_before_first_score_step") >= 0,
		"BattleResources should expose the loading-stage first-score result prewarm"
	)
	_expect(
		source.find("boss_score_context") >= 0 and source.find("result_specs.append_array") >= 0,
		"first-score prewarm should include both scoring orders and chance-gem resources"
	)


func _verify_before_first_score_prewarm_is_keyed_and_idempotent() -> void:
	_cache_probe_count = 0
	var controller: Object = BattleResultTexturePrewarmController.new()
	var specs := [{
		"keys": ["player_victory_sheet"],
		"path": "res://tests/fixtures/deferred_result_texture.png",
	}]
	_expect(
		bool(controller.prewarm_before_first_score_step(
			"smasher:1:dalji",
			specs,
			Callable(self, "_is_texture_spec_loaded"),
			Callable(self, "_try_store_cached_texture_spec"),
			Callable(self, "_store_texture_spec")
		)),
		"cached first-score result specs should complete during boot"
	)
	_expect(_cache_probe_count == 1, "first-score boot prewarm should probe the result spec once")
	_expect(
		bool(controller.prewarm_before_first_score_step(
			"smasher:1:dalji",
			specs,
			Callable(self, "_is_texture_spec_loaded"),
			Callable(self, "_try_store_cached_texture_spec"),
			Callable(self, "_store_texture_spec")
		)),
		"completed first-score prewarm should remain complete for the same key"
	)
	_expect(_cache_probe_count == 1, "same-key first-score prewarm must not restart")


func _is_texture_spec_loaded(_spec: Dictionary) -> bool:
	return false


func _try_store_cached_texture_spec(_spec: Dictionary) -> bool:
	_cache_probe_count += 1
	return true


func _store_texture_spec(_spec: Dictionary, _texture: Texture2D) -> void:
	pass


func _verify_real_threaded_handoff_and_cache_receipts() -> void:
	var controller := BattleResultTexturePrewarmController.new()
	controller.set("_trace_enabled", true)
	var sink := TextureStore.new()
	var path := "res://tests/fixtures/stutter_e_rev1_batch_texture_a.tres"
	var spec := {"keys": ["result_fixture"], "path": path}
	controller.begin_result_texture_prewarm([spec], sink.is_texture_spec_loaded, sink.try_store_cached_texture_spec, "loading:fixture")
	var done := false
	for _frame in range(240):
		done = controller.update_result_texture_prewarm(sink.is_texture_spec_loaded, sink.try_store_cached_texture_spec, sink.store_texture_spec)
		if done:
			break
		await process_frame
	_expect(done and sink.is_texture_spec_loaded(spec), "real threaded completion must store the texture under its production cache key")
	var receipt := controller.get_diagnostics()
	_expect(int(receipt.get("threaded_requests", 0)) == 1, "cold spec must exercise a real ResourceLoader request")
	var jobs: Array = receipt.get("jobs", [])
	_expect(jobs.size() == 1 and bool(jobs[0].get("texture", false)), "receipt must distinguish a real texture harvest from polling")
	if jobs.size() == 1:
		_expect(jobs[0].has("harvest_usec") and jobs[0].has("store_usec"), "harvest and spec handoff must have separate CPU timings")
	_expect(ResourceCache.get_cached_texture(path) != null, "threaded handoff must also populate the shared project cache")
	controller.queue_result_texture_prewarm([spec], 0)
	_expect(controller.update_result_texture_prewarm(sink.is_texture_spec_loaded, sink.try_store_cached_texture_spec, sink.store_texture_spec), "same-owner score queue must complete from the spec cache")
	receipt = controller.get_diagnostics()
	_expect(int(receipt.get("spec_cache_hits", 0)) == 1 and receipt.get("jobs", []).is_empty(), "warm receipt must prove no texture handoff occurred")
	var second_sink := TextureStore.new()
	controller.queue_result_texture_prewarm([spec], 0)
	_expect(controller.update_result_texture_prewarm(second_sink.is_texture_spec_loaded, second_sink.try_store_cached_texture_spec, second_sink.store_texture_spec), "new owner must reuse the shared project texture")
	_expect(int(controller.get_diagnostics().get("project_cache_hits", 0)) == 1, "new-owner cache reuse must be distinguishable from same-owner spec hits")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
