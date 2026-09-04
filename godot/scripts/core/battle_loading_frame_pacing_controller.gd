extends RefCounted

# Battle loading polls worker completion; it does not advance authoritative
# gameplay. Temporarily remove the user's render/VSync pacing barrier so a
# completed worker is observed within about 4.2ms instead of the 72fps 13.9ms
# interval. The display-settings owner remains untouched: this controller
# snapshots and restores actual engine state without calling
# BattleViewLayout.apply_render_fps_cap(), so physics tick synchronization is
# never entered during loading.
const LOADING_RENDER_FPS_CAP := 240
const LOADING_FRAME_INTERVAL_USEC := 1_000_000.0 / float(LOADING_RENDER_FPS_CAP)
const LOADING_WORK_BUDGET_RATIO := 0.60
const LOADING_WORK_BUDGET_USEC := int(LOADING_FRAME_INTERVAL_USEC * LOADING_WORK_BUDGET_RATIO)

const DISABLE_LOADING_PACING_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_LOADING_PACING_FIXTURE"
)
const DISABLE_NORMAL_RESTORE_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_NORMAL_CAP_RESTORE_FIXTURE"
)
const DISABLE_ABNORMAL_RESTORE_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_ABNORMAL_CAP_RESTORE_FIXTURE"
)

var _active := false
var _original_engine_max_fps := 0
var _original_vsync_mode := DisplayServer.VSYNC_ENABLED
var _physics_ticks_at_begin := 0


static func resolve_loading_engine_cap(original_cap: int) -> int:
	# 0 is the user's unlimited setting; preserve it instead of introducing a
	# new cap. A user-selected cap above 240 must likewise never be lowered.
	if original_cap <= 0:
		return 0
	return maxi(original_cap, LOADING_RENDER_FPS_CAP)


static func get_loading_work_budget_usec() -> int:
	return LOADING_WORK_BUDGET_USEC


func begin_loading_pacing() -> bool:
	if _active:
		return true
	if OS.has_environment(DISABLE_LOADING_PACING_REVERSE_FIXTURE_ENV):
		return false
	_original_engine_max_fps = int(Engine.get("max_fps"))
	_original_vsync_mode = int(DisplayServer.window_get_vsync_mode())
	_physics_ticks_at_begin = int(Engine.physics_ticks_per_second)
	_active = true
	Engine.set("max_fps", resolve_loading_engine_cap(_original_engine_max_fps))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	return true


func maintain_loading_pacing() -> void:
	# Battle initialization reapplies saved window settings once near the end of
	# warmup. Reassert only render/VSync pacing while keeping the original
	# snapshot and physics ticks untouched.
	if not _active:
		return
	Engine.set("max_fps", resolve_loading_engine_cap(_original_engine_max_fps))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func restore_after_loading_screen() -> bool:
	if OS.has_environment(DISABLE_NORMAL_RESTORE_REVERSE_FIXTURE_ENV):
		return false
	return _restore_exact_snapshot()


func restore_after_cancel_or_error() -> bool:
	if OS.has_environment(DISABLE_ABNORMAL_RESTORE_REVERSE_FIXTURE_ENV):
		return false
	return _restore_exact_snapshot()


func is_active() -> bool:
	return _active


func get_snapshot_for_tests() -> Dictionary:
	return {
		"active": _active,
		"original_engine_max_fps": _original_engine_max_fps,
		"original_vsync_mode": _original_vsync_mode,
		"physics_ticks_at_begin": _physics_ticks_at_begin,
	}


func _restore_exact_snapshot() -> bool:
	if not _active:
		return true
	Engine.set("max_fps", _original_engine_max_fps)
	DisplayServer.window_set_vsync_mode(_original_vsync_mode)
	_active = false
	return true
