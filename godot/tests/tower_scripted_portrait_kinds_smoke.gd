extends SceneTree
# expect-zero-object-leaks

const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const Art := preload("res://scripts/tower_ascent/tower_scripted_portrait_art_catalog.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
var _failures: Array[String] = []


class TextureSpy:
	extends RefCounted
	var requests := 0
	func get_cached_texture(_kind: String, _pose: String) -> Texture2D:
		requests += 1
		return null


func _initialize() -> void:
	var sanjeok: Dictionary = Catalog.DESCRIPTORS.sanjeok.duplicate(true)
	_expect(Catalog.validate_descriptor(sanjeok).accepted, "Sanjeok descriptor remains accepted")
	var monkey := sanjeok.duplicate(true)
	monkey.presentation = {"portrait_kind": "monkey", "portrait_pose": "neutral"}
	monkey.final_options = [sanjeok.final_options[0].duplicate(true)]
	for pose: String in Catalog.PORTRAIT_POSES_BY_KIND.monkey:
		monkey.intro_line_keys = [{"text_key": sanjeok.title_key, "portrait_pose": pose}]
		_expect(Catalog.validate_descriptor(monkey).accepted, "monkey pose accepted: %s" % pose)
	for pose in ["closed_sleeve", "sleeve_raised"]:
		monkey.intro_line_keys = [{"text_key": sanjeok.title_key, "portrait_pose": pose}]
		_expect(not Catalog.validate_descriptor(monkey).accepted, "monkey rejects Sanjeok pose: %s" % pose)
	for pose: String in ["angry", "laughing", "absent", "bananas"]:
		var invalid := sanjeok.duplicate(true)
		invalid.intro_line_keys[0].portrait_pose = pose
		_expect(not Catalog.validate_descriptor(invalid).accepted, "Sanjeok rejects monkey pose: %s" % pose)
	var art := Art.new()
	var steps := 1
	while not art.prewarm_step(): steps += 1
	_expect(steps == 8, "three landed Sanjeok plus five monkey preparations use bounded steps")
	_expect(art.get_cached_texture("sanjeok", "neutral") == art.get_cached_texture("sanjeok", "closed_sleeve"), "Sanjeok neutral alias unchanged")
	var warm := art.get_debug_state()
	for pose: String in Catalog.PORTRAIT_POSES_BY_KIND.monkey:
		art.get_cached_texture("monkey", pose)
	_expect(art.get_debug_state() == warm and warm.monkey_probes == 5, "all draw-side cache reads perform zero I/O")
	var renderer := Renderer.new(false)
	var spy := TextureSpy.new()
	renderer.set("_sanjeok_portrait_art", spy)
	var canvas := Node2D.new()
	var presentation := {"portrait_kind": "monkey", "portrait_pose": "absent", "portrait_rect": Rect2(0, 0, 100, 120)}
	renderer.call("_draw_scripted_event_portrait", canvas, presentation, 1.0)
	_expect(spy.requests == 0, "absent exits before requesting portrait texture")
	presentation.portrait_pose = "neutral"
	renderer.call("_draw_scripted_event_portrait", canvas, presentation, 1.0)
	_expect(spy.requests == 1, "missing monkey bitmap exits without drawing a procedural human")
	canvas.free()
	if _failures.is_empty():
		print("tower_scripted_portrait_kinds: sanjeok_unchanged=1 kinds=3 monkey_poses=6 cross_kind_red=6 prewarm_steps=8 draw_io=0 absent_texture_requests=0 missing_monkey_draw=0")
		print("tower_scripted_portrait_kinds_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition: _failures.append(label)
