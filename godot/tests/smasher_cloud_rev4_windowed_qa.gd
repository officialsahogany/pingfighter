extends "res://tests/smasher_nimbus_ride_windowed_qa.gd"

const PixelTextures := preload("res://scripts/resources/smasher_pixel_textures.gd")
const WallSlide := preload("res://scripts/characters/player_sprite_wall_slide.gd")
var _records: Array[Dictionary] = []
var _output: String = OS.get_environment("HAN_PIXEL_QA_OUTPUT")


func _run_cloud_rev4() -> void:
	if _output.is_empty():
		_fail("HAN_PIXEL_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	for index in range(12):
		await _tick()
	await _capture("ground_idle")
	await _double_tap()
	for index in range(48):
		await _tick()
	for index in range(48):
		await _tick({"up_pressed": true})
	if not state.is_airborne():
		_fail("production double tap did not launch Nimbus")
		return
	await _capture("nimbus_flight")
	# PW-8: Stage 1 runs a 1334-unit field even in a 760px window, so the right
	# wall is derived from the live playfield width, never a 760 literal.
	var right_edge: float = float(battle.get("playfield_width")) - float(battle.get("player_paddle_width"))
	# The harness drives physics through its own control config; keep its clamp
	# on the same field width the production draw context uses.
	controls["play_right"] = float(battle.get("playfield_width"))
	print("NR_ART1_FIELD width=%s right_edge=%s" % [battle.get("playfield_width"), right_edge])
	for edge in [0.0, right_edge]:
		battle.set("player_pos", Vector2(edge, 700.0))
		battle.set("player_speed", 0.0)
		for index in range(3):
			await _tick()
		await _capture("flight_left_wall" if edge == 0.0 else "flight_right_wall")
	state.reset_round()
	for edge in [0.0, right_edge]:
		battle.set("player_pos", Vector2(edge, 700.0))
		battle.set("player_speed", 0.0)
		for index in range(3):
			await _tick()
		await _capture("ground_left_wall" if edge == 0.0 else "ground_right_wall")
	var file := FileAccess.open(_output.path_join("runtime_frames.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_records, "\t"))
	file.close()
	deps.clear()
	registry = null
	state = null
	config = null
	battle = null
	print("smasher_cloud_rev4_windowed_qa: ok captures=6 root=760x750")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


# Signature follows the parent harness (-> Image) so the override parses.
func _capture(label: String) -> Image:
	var physical_size := Vector2(float(battle.get("player_paddle_width")), float(battle.get("player_paddle_height")))
	var physics_before := Rect2(battle.get("player_pos"), physical_size)
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var drawn: Dictionary = actor.player_renderer.sprite_renderer.get_last_drawn_sprite()
	var texture: Texture2D = drawn.get("texture")
	var path := PixelTextures.source_path(texture)
	# Painted realign (2026-09-19): production must render the painted rear-cloud
	# family (idle / walk / dash), never a pixel-gate wrapped sheet.
	if not path.get_file().begins_with("hanmiryang_rear_cloud_") or PixelTextures.is_pixel_path(path) or texture is CanvasTexture:
		_fail("production rendered a different sheet: " + path)
		return null
	var rect: Rect2 = drawn["dest_rect"]
	var region: Rect2 = drawn["region"]
	var insets := WallSlide.get_sheet_inset_ratios(texture, bool(drawn.get("flip_h", false)), region)
	var left := rect.position.x + rect.size.x * insets.x
	var right := rect.end.x - rect.size.x * insets.y
	var field_width: float = float(battle.get("playfield_width"))
	if label.ends_with("_wall") and (left < -0.05 or right > field_width + 0.05 or minf(absf(left), absf(field_width - right)) > 0.05):
		_fail("wall contact differs from measured alpha: %s %.4f..%.4f" % [label, left, right])
		return null
	if Rect2(battle.get("player_pos"), Vector2(float(battle.get("player_paddle_width")), float(battle.get("player_paddle_height")))) != physics_before:
		_fail("drawing changed the physical paddle rect")
		return null
	var capture := get_root().get_texture().get_image()
	if capture.get_size() != Vector2i(760, 750) or capture.save_png(_output.path_join(label + ".png")) != OK:
		_fail("capture failed: " + label)
		return null
	_records.append({"leg": label, "source": path, "region": str(region), "dest": str(rect),
		"body_left": left, "body_right": right, "physical_paddle": str(physics_before),
		"airborne": state.is_airborne(), "nimbus_offset_y": state.offset_y})
	print("NR_ART1_CAPTURE %s source=%s alpha_x=%.4f..%.4f paddle=%s" % [label, path, left, right, physics_before])
	return capture
