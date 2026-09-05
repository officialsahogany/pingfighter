extends Node

const Scripts := preload("res://scripts/resources/boot_script_request_queue.gd")
const Resources := preload("res://scripts/resources/project_resource_loader.gd")


func _process(_delta: float) -> void:
	# Root-owned, so cancellation and menu teardown cannot orphan a requester.
	Resources.try_resolve_finished_threaded_prewarm()
	Scripts.pump()
	Resources.pump_boot_audio_requests()
	if not Scripts.active and Resources.boot_audio_pending.is_empty() and Resources.boot_audio_in_flight.is_empty():
		set_process(false)


func _exit_tree() -> void:
	Scripts.pump()
	Scripts.release_completed()
