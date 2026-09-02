extends SceneTree


func _init() -> void:
	print("runner timeout fixture: waiting")
	while true:
		OS.delay_msec(1000)
