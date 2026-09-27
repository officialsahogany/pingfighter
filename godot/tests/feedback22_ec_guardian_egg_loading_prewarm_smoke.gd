extends SceneTree

const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const LingpetAcquireCutinOverlayHost := preload(
	"res://scripts/hud/lingpet_acquire_cutin_overlay_host.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")

const PRODUCTION_HOST_MAX_FRAMES := 600

var _failures: Array[String] = []
var _host: Object = null


class FakeCutinHost:
	extends RefCounted
	var polls_by_pet: Dictionary = {}
	var completed_pet_ids: Array[String] = []

	func prewarm_pet_assets_step(
		pet_id: String,
		_allow_sync_fallback: bool = false,
		_perf_logger: Object = null,
		_perf_label_prefix: String = ""
	) -> bool:
		var polls := int(polls_by_pet.get(pet_id, 0)) + 1
		polls_by_pet[pet_id] = polls
		if polls < 2:
			return false
		completed_pet_ids.append(pet_id)
		return true


# Retains one acquisition family at a time: its hatch-time step streams a whole
# family, so the loading pass must stay on the boot entry for every pet.
class FakeFamilyHost:
	extends FakeCutinHost
	var boot_polls_by_pet: Dictionary = {}
	var boot_completed_pet_ids: Array[String] = []

	func prewarm_boot_pet_assets_step(
		pet_id: String,
		_perf_logger: Object = null,
		_perf_label_prefix: String = ""
	) -> bool:
		var polls := int(boot_polls_by_pet.get(pet_id, 0)) + 1
		boot_polls_by_pet[pet_id] = polls
		if polls < 2:
			return false
		boot_completed_pet_ids.append(pet_id)
		return true


# The production host with its hatch-time sheet loader stubbed, so the loading
# pass reaches the real boot-entry signature without decoding cut-in sheets.
class ProductionHostProbe:
	extends LingpetAcquireCutinOverlayHost
	var hatch_step_calls: Array = []

	func prewarm_pet_assets_step(
		pet_id: String = DEFAULT_PET_ID,
		allow_sync_fallback: bool = false,
		_perf_logger: Object = null,
		_perf_label_prefix: String = ""
	) -> bool:
		hatch_step_calls.append([pet_id, allow_sync_fallback])
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var expected: Array[String] = LingpetCatalog.get_pet_ids()

	# A host without a boot entry keeps the full per-pet warm.
	var legacy := FakeCutinHost.new()
	var controller := _drain_fake_pass(legacy)
	_expect(legacy.completed_pet_ids == expected, "loading owner must prewarm every hatchable Guardian in catalog order")
	_expect(bool(controller.battle_guardian_egg_cutin_assets_prewarmed), "loading owner must retain its completion gate")
	var call_count_before := legacy.completed_pet_ids.size()
	_expect(controller._prewarm_guardian_egg_cutin_assets_step(Callable(self, "_get_module")), "completed loading prewarm must remain idempotent")
	_expect(legacy.completed_pet_ids.size() == call_count_before, "completion gate must prevent repeated texture work")

	var family := FakeFamilyHost.new()
	var family_controller := _drain_fake_pass(family)
	_expect(family.boot_completed_pet_ids == expected, "loading owner must visit every hatchable Guardian through the host boot entry")
	_expect(
		family.polls_by_pet.is_empty(),
		"loading owner must not stream a retained-family host's hatch-time step (%d pets streamed)" % family.polls_by_pet.size()
	)
	_expect(bool(family_controller.battle_guardian_egg_cutin_assets_prewarmed), "boot-entry pass must retain its completion gate")

	# The dynamic call must match the production boot-entry signature.
	var probe := ProductionHostProbe.new()
	_host = probe
	var pet_id: String = expected[0] if not expected.is_empty() else "maribo"
	var production_controller := BattleBootResourcePrewarmController.new()
	production_controller.battle_guardian_egg_cutin_prewarm_pet_ids = [pet_id]
	var frames := 0
	while not production_controller._prewarm_guardian_egg_cutin_assets_step(Callable(self, "_get_module")):
		frames += 1
		if frames > PRODUCTION_HOST_MAX_FRAMES:
			_failures.append("production host boot entry did not finish for %s" % pet_id)
			break
		await process_frame
	_expect(probe.has_method("prewarm_boot_pet_assets_step"), "production cut-in host must expose the loading boot entry")
	_expect(probe.hatch_step_calls.size() <= 1, "boot entry must not repeat the hatch-time warm")
	for call_args in probe.hatch_step_calls:
		_expect(
			str(call_args[0]) == pet_id and not bool(call_args[1]),
			"boot entry may only delegate a no-sync-fallback warm of the visited pet"
		)

	if _failures.is_empty():
		print("feedback22_ec_guardian_egg_loading_prewarm_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _drain_fake_pass(host: Object) -> BattleBootResourcePrewarmController:
	_host = host
	var controller := BattleBootResourcePrewarmController.new()
	var guard := 0
	while not controller._prewarm_guardian_egg_cutin_assets_step(Callable(self, "_get_module")):
		guard += 1
		if guard > LingpetCatalog.get_pet_ids().size() * 4 + 8:
			_failures.append("staged Guardian Egg cut-in prewarm did not terminate")
			break
	return controller


func _get_module(key: String) -> Object:
	return _host if key == "lingpet_acquire_cutin_overlay_host" else null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
