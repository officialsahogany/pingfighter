extends RefCounted

# Synchronous draw scope owned by BattleSceneDrawer. No retained registry/owner
# references and no timers when the existing BattlePerf logger is disabled.
static var _logger: Object = null
static var _prefix := ""


static func enter(logger: Object, prefix: String) -> void:
	_logger = logger
	_prefix = prefix


static func leave() -> void:
	_logger = null
	_prefix = ""


static func begin() -> int:
	return int(_logger.begin_sample()) if _logger != null else 0


static func finish(label: String, start_usec: int) -> void:
	if _logger != null and start_usec > 0:
		_logger.finish_sample(_prefix + "." + label, start_usec)
