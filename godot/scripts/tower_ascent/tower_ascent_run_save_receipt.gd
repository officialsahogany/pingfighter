extends RefCounted

# Retained by a caller that needs a particular write, independently of the
# coordinator's bounded diagnostic history. Observing never joins a thread.
var request_id := 0
var operation := "snapshot"
var _state := "queued"
var _generation := 0
var _reason := "queued"


func get_status() -> Dictionary:
	return {"request_id": request_id, "operation": operation, "state": _state,
		"durable": _state == "durable", "generation": _generation, "reason": _reason,
		"terminal": _state in ["durable", "superseded", "cancelled", "rejected"]}


func is_durable() -> bool:
	return _state == "durable"


func update(state: String, reason: String = "", generation: int = 0) -> void:
	_state = state
	_reason = reason if not reason.is_empty() else state
	_generation = generation
