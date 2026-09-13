extends "res://tests/tower_route_resume_serve_smoke.gd"

func _get_modes() -> Array[String]:
	return ["checkpoint_write", "checkpoint_read"]
