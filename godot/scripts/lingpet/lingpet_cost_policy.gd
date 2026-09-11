extends RefCounted

# One source supports the unchanged BEFORE path and the optimized AFTER path.
# Read once, never poll environment variables from a frame callback.
static var optimized: bool = OS.get_environment("STUTTER_M4_BASELINE") != "1"
