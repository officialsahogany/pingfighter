extends SceneTree
const Fixture := preload("res://tests/support/hud_bumper_payload_fixture.gd")
var failures: Array[String] = []
func expect(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
func finish(name: String) -> void:
	Fixture.dispose_all()
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print(name + ": ok")
	quit(0 if failures.is_empty() else 1)
