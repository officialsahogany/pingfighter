extends RefCounted

# Script resources, rather than instance IDs, share metadata between instances
# without retaining actors or confusing a recycled Object ID with another script.
# Native-only Objects use their engine class as the equivalent schema identity.
static var _methods: Dictionary = {}
static var _scan_count := 0
static var enabled: bool = OS.get_environment("STUTTER_M5_ARITY_BASELINE") != "1"


static func accepts_arg_count(target: Object, method_name: String, arg_count: int) -> bool:
	if not is_instance_valid(target):
		return false
	if not enabled:
		var count: int = _scan(target, method_name)
		return count >= 0 and count >= arg_count
	var script: Script = target.get_script() as Script
	var schema: Variant = script if script != null else target.get_class()
	if not _methods.has(schema):
		_methods[schema] = {}
	var methods: Dictionary = _methods[schema]
	if not methods.has(method_name):
		methods[method_name] = _scan(target, method_name)
	var count: int = int(methods[method_name])
	return count >= 0 and count >= arg_count


static func invalidate_script(script: Script) -> void:
	_methods.erase(script)


# Call after in-place script reload; set_script naturally changes the cache key.
# Also used by production-path reverse seals, never polled during a hit.
static func clear() -> void:
	_methods.clear()
	_scan_count = 0


static func get_scan_count() -> int:
	return _scan_count


static func _scan(target: Object, method_name: String) -> int:
	_scan_count += 1
	for method in target.get_method_list():
		if str(method.get("name", "")) != method_name:
			continue
		var args: Variant = method.get("args", [])
		if args is Array:
			return (args as Array).size()
	return -1
