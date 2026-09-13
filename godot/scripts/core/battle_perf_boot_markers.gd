extends RefCounted

# Per battle-scene identity: retries/transition frames cannot print a second pair.
# Unix wall time matches BattlePerf-Samples and D2's contention sidecar clock.
static var _owner_id := 0
static var _first_frame_printed := false


static func begin(owner: Object) -> void:
	if owner == null or _owner_id == owner.get_instance_id():
		return
	_owner_id = owner.get_instance_id()
	_first_frame_printed = false
	_emit("begin")


static func first_battle_frame(owner: Object) -> void:
	if owner == null or _owner_id != owner.get_instance_id() or _first_frame_printed:
		return
	_first_frame_printed = true
	_emit("first_battle_frame")


static func _emit(phase: String) -> void:
	if OS.get_environment("PINGFIGHTER_BATTLE_PERF_LOG") != "1":
		return
	print("[BattlePerf-Boot] wall=%.6f phase=%s ticks_usec=%d owner=%d" % [
		Time.get_unix_time_from_system(), phase, Time.get_ticks_usec(), _owner_id,
	])
