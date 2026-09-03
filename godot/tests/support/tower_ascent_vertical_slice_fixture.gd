extends RefCounted

# Test-only reverse switch. Setting this environment variable to 1 deliberately
# disables the compatibility fixture so affected smokes reproduce their pre-fix
# RED. It is not a production feature flag.
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const DISABLE_ENV := "R5C_DISABLE_TOWER_SLICE_FIXTURE"
const UNLOCK_STORE_KEY := "tower_ascent_unlock_store"


class UnlockAllStore:
	extends RefCounted

	var is_unlocked_calls := 0

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		is_unlocked_calls += 1
		return true


class UnlockAllRegistry:
	extends RefCounted

	var _store := UnlockAllStore.new()

	func get_instance(key: String) -> Object:
		return _store if key == UNLOCK_STORE_KEY else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)

	func get_unlock_check_count() -> int:
		return _store.is_unlocked_calls


static func begin_legacy_campaign() -> void:
	if _is_disabled():
		TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
		return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)


static func begin_default_tower_slice() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)


static func end_feature_flag_scope() -> void:
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()


static func build_unlock_all_registry() -> Object:
	if _is_disabled():
		return null
	return UnlockAllRegistry.new()


static func _is_disabled() -> bool:
	return OS.get_environment(DISABLE_ENV).strip_edges() == "1"
