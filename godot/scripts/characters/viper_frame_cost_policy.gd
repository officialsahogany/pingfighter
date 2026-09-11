extends RefCounted

# Read once per process. Both A/B legs use identical observation labels.
static var baseline: bool = OS.get_environment("STUTTER_M7_BASELINE") == "1"
static var profile: bool = OS.get_environment("STUTTER_M7_PROFILE") == "1"


static func begin(deps: Dictionary) -> int:
	if not profile:
		return 0
	var logger: Object = deps.get("perf_logger", null)
	return int(logger.begin_sample()) if logger != null else 0


static func end(deps: Dictionary, label: String, started: int) -> void:
	if started <= 0:
		return
	var logger: Object = deps.get("perf_logger", null)
	if logger != null:
		logger.finish_sample("physics.viper.m7." + label, started)
