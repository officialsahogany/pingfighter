extends RefCounted

const ContentCounts := preload("res://scripts/core/battle_perf_content_counters.gd")

# Diagnostic ingress only. The probe owns attachment and retirement. Producers
# pass integer IDs; disabled tracing never reads a clock or advances any RNG.
static var enabled := false
static var _sink := Callable()


static func attach(sink: Callable) -> void:
	_sink = sink
	enabled = sink.is_valid()


static func detach() -> void:
	enabled = false
	_sink = Callable()


static func emit(code: int, param: int = 0) -> void:
	ContentCounts.observe_event(code)
	if enabled:
		_sink.call(code, param)
