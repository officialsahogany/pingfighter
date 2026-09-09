extends RefCounted

## Short combat pause, measured in 60 Hz reference frames, never render frames.
## Owned by round_flow_state; independent of cinematic/cut-in freeze owners.
const IMPACT_FRAMES := 6.0
const REFERENCE_HZ := 60.0
const MAX_FRAMES := 60.0

var remaining_frames := 0.0


func request_frames(frames: float) -> void:
	if is_finite(frames):
		remaining_frames = maxf(remaining_frames, clampf(frames, 0.0, MAX_FRAMES))


func advance(fps_scale: float) -> void:
	remaining_frames = maxf(0.0, remaining_frames - maxf(0.0, fps_scale))
	if remaining_frames < 0.000001:
		remaining_frames = 0.0


func is_active() -> bool:
	return remaining_frames > 0.0


func reset() -> void:
	remaining_frames = 0.0


static func from_round(round_state: Object) -> Object:
	if round_state != null and round_state.has_method("get_hitstop_state"):
		return round_state.get_hitstop_state()
	return null
