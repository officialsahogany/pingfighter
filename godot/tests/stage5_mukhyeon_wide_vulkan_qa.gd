extends SceneTree

# 묵현 FX 호스트 1334 풀블리드 Vulkan 캡처.
#
# 실창(windowed, Vulkan)에서 1334×750 전장을 뷰에 맞춘 뒤 production FX 호스트
# (stage5_mukhyeon_fx_host.sync_state — 액터 렌더러가 매 프레임 부르는 그 진입점)에
# 포탈 활성·파편 경고·낙하 파편 상태를 넣고 한 장을 찍는다. 픽셀 판정:
#   - 포탈 스탬프가 width×0.25 / width×0.75 (333.5 / 1000.5) 에 있고,
#     오른쪽 포탈(x=1000.5 > 760)이 실제로 그려진다 = 760 클립에 잘리지 않는다.
#   - 옛 760 절대 좌표(190 / 570, y=300)에는 포탈 픽셀이 없다.
#   - 파편 경고 스탬프가 width×[130,380,630]/760 열에 있다.
# 텍스처는 --source-dir 의 본 트리 원본 PNG(미추적 WIP 자산)를 sha256 과 함께
# 리시트에 기록해 주입한다. 사각형 폴백 캡처는 수용하지 않는다.
#
# 실행: ./tools/run_stage5_wide_vulkan_qa.ps1 -Script res://tests/stage5_mukhyeon_wide_vulkan_qa.gd -Resolutions @('1920x1080')

const MukhyeonState := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const MukhyeonFxHost := preload("res://scripts/stages/stage5/stage5_mukhyeon_fx_host.gd")
const Assets := preload("res://scripts/stages/stage5/stage5_mukhyeon_assets.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")

const BACKDROP := Color(0.05, 0.06, 0.10, 1.0)
const WIDTH := 1334.0
const HEIGHT := 750.0

class FieldBackdrop:
	extends Node2D
	var game_offset := Vector2.ZERO
	var render_scale := 1.0
	var width := 1334.0
	var boss_pos := Vector2.ZERO
	var player_pos := Vector2.ZERO

	func _draw() -> void:
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		draw_rect(Rect2(Vector2.ZERO, Vector2(width, 750.0)), BACKDROP, true)
		# 760 authored edge guide: anything right of this line proves the wide clip.
		draw_line(Vector2(760.0, 0.0), Vector2(760.0, 750.0), Color(0.55, 0.12, 0.12, 1.0), 1.0)
		draw_rect(Rect2(boss_pos, Vector2(100.0, 40.0)), Color(0.35, 0.25, 0.5, 1.0), true)
		draw_rect(Rect2(player_pos, Vector2(155.0, 50.0)), Color(0.2, 0.4, 0.55, 1.0), true)

var _failures: Array[String] = []
var _view := Vector2i(1920, 1080)
var _tag := "candidate"
var _source_dir := "D:/main/bosspong/godot/assets/sprites/stage5/mukhyeon"
var _output := "res://.godot/stage5_mukhyeon_wide/captures"
var _receipt: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("stage5_mukhyeon_wide_vulkan_qa requires a real window")
		quit(2)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--source-dir="):
			_source_dir = arg.trim_prefix("--source-dir=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	AudioServer.set_bus_mute(0, true)
	_geometry()
	_expect(Policy.is_full_bleed(WIDTH), "1334 is full bleed on desktop")
	var hydrated := _hydrate_textures()
	_expect(hydrated, "portal / shard source art hydrated from --source-dir (fallback is not acceptance)")
	if not hydrated:
		await _finish()
		return
	while not Assets.prewarm_assets_step():
		pass
	_expect(Assets.get_texture("portal") != null and Assets.get_texture("shard") != null, "portal / shard textures resident after prewarm")

	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), WIDTH, HEIGHT)
	var game_offset: Vector2 = layout.game_offset
	var render_scale: float = layout.render_scale
	var canvas := Node2D.new()
	canvas.name = "Canvas"
	root.add_child(canvas)
	var backdrop := FieldBackdrop.new()
	backdrop.game_offset = game_offset
	backdrop.render_scale = render_scale
	backdrop.width = WIDTH
	backdrop.boss_pos = Vector2((WIDTH - 100.0) * 0.5, Policy.get_boss_lane_y(WIDTH))
	backdrop.player_pos = Vector2((WIDTH - 155.0) * 0.5, Policy.get_player_lane_y(WIDTH))
	canvas.add_child(backdrop)

	var state: RefCounted = MukhyeonState.new()
	var context := {
		"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false,
		"width": WIDTH, "height": HEIGHT, "game_offset": game_offset, "render_scale": render_scale,
		"boss_pos": backdrop.boss_pos, "boss_paddle_size": Vector2(100.0, 40.0),
		"player_pos": backdrop.player_pos, "player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(WIDTH * 0.5, 500.0),
	}
	state.update(1.0 / 60.0, context)
	_expect(is_equal_approx(state.width(), WIDTH), "state width follows the 1334 context")
	state.portal_remaining = MukhyeonState.PORTAL_DURATION
	state.shard_warning = MukhyeonState.SHARD_WARNING
	state.charge_cooldown = 0.0
	# One falling shard on the right authored column, already below the warning row.
	var shard_pos := Vector2(state.shard_x(2), 420.0)
	state.shards.append({"id": 2, "cycle": state.cycle, "pos": shard_pos, "prev": shard_pos, "player_pending": false})
	context.merge(state.get_actor_draw_context(), true)

	var host: Node2D = MukhyeonFxHost.new()
	host.name = "MukhyeonBitmapFx"
	host.prewarm_node_pipeline()
	host.attach_to_canvas(canvas, false)
	await process_frame
	host.sync_state(context, Vector2.ZERO)
	var debug: Dictionary = host.get_debug_state()
	_expect(debug.clip_size == Vector2(WIDTH, HEIGHT), "production host clip is (1334, 750), got %s" % str(debug.clip_size))
	_expect(host.position.is_equal_approx(game_offset) and host.scale.is_equal_approx(Vector2.ONE * render_scale), "host maps game units through game_offset / render_scale")

	for frame in range(6):
		_geometry()
		backdrop.queue_redraw()
		host.get("_paint").queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	_expect(DisplayServer.window_get_size() == _view, "actual window resolution %s" % str(DisplayServer.window_get_size()))
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution")
	if image != null:
		var path := _output.path_join("%s_mukhyeon_1334_%dx%d.png" % [_tag, _view.x, _view.y])
		_expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "save capture")
		print("MUKHYEON_WIDE_CAPTURE ", path)
		_receipt["capture"] = path
		_pixel_checks(image, state, game_offset, render_scale)

	_receipt["view"] = str(_view)
	_receipt["width"] = WIDTH
	_receipt["field"] = str(Rect2(game_offset, layout.game_size))
	_receipt["render_scale"] = render_scale
	_receipt["clip_size"] = str(debug.clip_size)
	_receipt["portal_x"] = [state.portal_x(0), state.portal_x(1)]
	_receipt["shard_x"] = [state.shard_x(0), state.shard_x(1), state.shard_x(2)]
	_receipt["renderer"] = RenderingServer.get_current_rendering_method()
	_receipt["failures"] = _failures.duplicate()
	var file := FileAccess.open(_output.path_join("%s_mukhyeon_1334_%dx%d_receipt.json" % [_tag, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(_receipt, "\t"))
	file.close()
	print("MUKHYEON_WIDE_VULKAN ", JSON.stringify(_receipt))
	host.tear_down(false)
	canvas.free()
	await process_frame
	await _finish()


func _hydrate_textures() -> bool:
	var sources := {}
	# Every catalog key, so the production prewarm loop hits the cache and stays silent.
	for key: String in Assets.KEYS:
		var source := _source_dir.path_join("mukhyeon_%s_autosprite_v1.png" % key)
		if not FileAccess.file_exists(source):
			push_error("missing source art: " + source)
			return false
		var image := Image.load_from_file(source)
		if image == null or image.is_empty():
			push_error("unreadable source art: " + source)
			return false
		Loader.store_texture(Assets.path_for(key), ImageTexture.create_from_image(image))
		sources[key] = {"source": source, "sha256": FileAccess.get_sha256(source), "size": str(image.get_size())}
	_receipt["sources"] = sources
	return true


func _pixel_checks(image: Image, state: RefCounted, game_offset: Vector2, render_scale: float) -> void:
	var to_screen := func(game: Vector2) -> Vector2i:
		return Vector2i((game_offset + game * render_scale).round())
	var probes := {}
	for index in range(2):
		var center: Vector2 = state.portal_rect(index).get_center()
		var count := _foreground_count(image, to_screen.call(center), 10)
		probes["portal_%d" % index] = {"game": str(center), "foreground_px": count}
		_expect(count > 40, "portal %d stamp visible at game x=%.1f (foreground px=%d)" % [index, center.x, count])
	_expect(state.portal_x(1) > 760.0, "right portal sits beyond the 760 authored edge (x=%.1f)" % state.portal_x(1))
	for stale_x in [190.0, 570.0]:
		var count := _foreground_count(image, to_screen.call(Vector2(stale_x, MukhyeonState.PORTAL_Y)), 10)
		probes["stale_portal_%d" % int(stale_x)] = count
		_expect(count == 0, "no portal pixels at the 760 absolute x=%.0f (foreground px=%d)" % [stale_x, count])
	for index in range(3):
		var center := Vector2(state.shard_x(index), MukhyeonState.SHARD_SPAWN_Y)
		var count := _foreground_count(image, to_screen.call(center), 6)
		probes["shard_warning_%d" % index] = {"game": str(center), "foreground_px": count}
		_expect(count > 10, "shard warning %d stamp visible at game x=%.1f (foreground px=%d)" % [index, center.x, count])
	var falling := _foreground_count(image, to_screen.call(Vector2(state.shard_x(2), 420.0)), 6)
	probes["falling_shard"] = falling
	_expect(falling > 10, "falling shard on the right column visible (foreground px=%d)" % falling)
	_receipt["probes"] = probes


func _geometry() -> void:
	# GRT: a stretched root shrinks the framebuffer and turns pixel probes vacuous.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	DisplayServer.window_set_size(_view)


func _foreground_count(image: Image, center: Vector2i, radius: int) -> int:
	var count := 0
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var pixel := image.get_pixel(x, y)
			if absf(pixel.r - BACKDROP.r) > 0.08 or absf(pixel.g - BACKDROP.g) > 0.08 or absf(pixel.b - BACKDROP.b) > 0.08:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	await process_frame
	if _failures.is_empty():
		print("stage5_mukhyeon_wide_vulkan_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
