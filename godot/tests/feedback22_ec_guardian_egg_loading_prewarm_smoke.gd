extends SceneTree

const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")

var _failures: Array[String] = []
var _host := FakeCutinHost.new()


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


func _init() -> void:
	var controller := BattleBootResourcePrewarmController.new()
	var guard := 0
	while not controller._prewarm_guardian_egg_cutin_assets_step(Callable(self, "_get_module")):
		guard += 1
		if guard > LingpetCatalog.get_pet_ids().size() * 4 + 8:
			_failures.append("staged Guardian Egg cut-in prewarm did not terminate")
			break
	var expected: Array[String] = LingpetCatalog.get_pet_ids()
	_expect(_host.completed_pet_ids == expected, "loading owner must prewarm every hatchable Guardian in catalog order")
	_expect(bool(controller.battle_guardian_egg_cutin_assets_prewarmed), "loading owner must retain its completion gate")
	var call_count_before := _host.completed_pet_ids.size()
	_expect(controller._prewarm_guardian_egg_cutin_assets_step(Callable(self, "_get_module")), "completed loading prewarm must remain idempotent")
	_expect(_host.completed_pet_ids.size() == call_count_before, "completion gate must prevent repeated texture work")
	if _failures.is_empty():
		print("feedback22_ec_guardian_egg_loading_prewarm_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _get_module(key: String) -> Object:
	return _host if key == "lingpet_acquire_cutin_overlay_host" else null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
