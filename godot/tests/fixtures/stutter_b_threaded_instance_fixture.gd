extends RefCounted

var initialized := false


func _init() -> void:
	OS.delay_msec(80)
	initialized = true
