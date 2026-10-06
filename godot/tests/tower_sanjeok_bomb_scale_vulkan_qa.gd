extends SceneTree

# 산적 화약탄 FX 호스트 1334 풀블리드 Vulkan 캡처 (SB-1, 2026-09-16).
#
# 실창(windowed, Vulkan)에서 1334×750 전장을 뷰에 맞춘 뒤 production 렌더러
# (tower_sanjeok_bomb_renderer.draw → tower_sanjeok_bomb_fx_host.sync — 액터 렌더러가 매 프레임
# 부르는 그 진입점)에 production 폭탄 상태(tower_sanjeok_bomb_state.update 로 실제 투척·착탄·폭발)를
# 넣고 비행 1장 + 폭발 1장을 찍는다. 픽셀 판정(호스트 유/무 캡처 차분의 bbox):
#   - 폭발: 가로/세로 지름 비 1.00 ± 0.03 (옛 비균일 scale 은 1.755).
#   - 비행: 착탄점 신관 링 bbox 비 1.00 ± 0.03, 42px 투사체 bbox 비 == 아이콘 알파 bbox 비 ± 0.08.
#   - 반증(같은 실행 안): 옛 game_size/(760,750) scale 을 강제한 뒤 다시 재면 폭발 비 > 1.5 (지표 비공허).
# 텍스처는 --source-dir 의 본 트리 원본 PNG(폭화탄 아이콘·진뢰탄 스탬프)를 sha256 과 함께 리시트에
# 기록해 주입한다. 사각형/픽스처 폴백 캡처는 수용하지 않는다.
#
# 실행: ./tools/run_sanjeok_bomb_scale_vulkan_qa.ps1 -Resolutions @('1334x750','2020x1246')

const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_renderer.gd")
const GrenadeRenderer := preload("res://scripts/items/active_item_throw_grenade_renderer.gd")
const Explosion := preload("res://scripts/effects/grenade_explosion_drawer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")

const BACKDROP := Color(0.05, 0.06, 0.10, 1.0)
const WIDTH := 1334.0
const HEIGHT := 750.0
const LEGACY_FIELD := Vector2(760.0, 750.0)
const SOURCE_ART := {
	"projectile": "sprites/items/pokhwatan_icon_imagegen_v1.png",
	"stamp": "sprites/effects/items/jinroe_tan/jinroe_tan_impact_stamp_imagegen_v1.png",
}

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
		draw_rect(Rect2(player_pos, Vector2(100.0, 40.0)), Color(0.2, 0.4, 0.55, 1.0), true)

var _failures: Array[String] = []
var _view := Vector2i(1334, 750)
var _tag := "candidate"
var _source_dir := "D:/main/bosspong/godot/assets"
var _output := "res://.godot/sb1_sanjeok_bomb_scale/captures"
var _receipt: Dictionary = {}
var _icon_ratio := 1.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("tower_sanjeok_bomb_scale_vulkan_qa requires a real window")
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
	_expect(hydrated, "projectile / stamp source art hydrated from --source-dir (fallback is not acceptance)")
	if not hydrated:
		await _finish()
		return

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
	# The bomb lands on the player center; park the fixture paddle mid-height at game x=380 so the
	# full circle stays inside the clip, and so the in-run counterproof (x * 1.755 = 667) also fits.
	backdrop.player_pos = Vector2(330.0, 355.0)
	canvas.add_child(backdrop)

	var renderer := Renderer.new()
	renderer.prewarm_assets()
	renderer.prewarm_runtime_nodes(canvas)
	var host: Node2D = renderer.host
	_expect(host != null and host.is_inside_tree(), "production renderer attached the prewarmed host")
	if host == null:
		await _finish()
		return
	await process_frame

	var bomb := Bomb.new()
	bomb.cooldown_remaining_frames = 0.0
	var context := {
		"current_stage": 1, "ball_active": true, "boss_sprite_identity": "sanjeok",
		"width": WIDTH, "height": HEIGHT, "game_offset": game_offset, "game_size": layout.game_size, "render_scale": render_scale,
		"boss_pos": backdrop.boss_pos, "boss_paddle_width": 100.0,
		"player_pos": backdrop.player_pos, "player_paddle_size": Vector2(100.0, 40.0),
	}
	var to_screen := func(game: Vector2) -> Vector2:
		return game_offset + game * render_scale
	bomb.update(1.0, context, {}, false)
	# 피드백28 B7: 준비동작 — 보스 손의 폭탄이 실제 프레임버퍼에 그려진다(표적 링 없음).
	_expect(bomb.is_winding_up() and bomb.bombs.is_empty(), "production bomb state starts the wind-up on the 1334 field")
	bomb.update(Bomb.WINDUP_FRAMES * 0.5, context, {}, false)
	var baseline: Image = await _capture(backdrop, renderer, canvas, context, {}, "%s_baseline" % _tag)
	var windup: Image = await _capture(backdrop, renderer, canvas, context, bomb.get_draw_context(), "%s_windup" % _tag)
	var hand_box := _changed_bbox(windup, baseline, _region(to_screen.call(host.layer.hand), GrenadeRenderer.GRENADE_DRAW_SIZE * render_scale * 1.6))
	_expect(hand_box.size.x >= GrenadeRenderer.GRENADE_DRAW_SIZE * render_scale * 0.5 and hand_box.size.y >= GrenadeRenderer.GRENADE_DRAW_SIZE * render_scale * 0.5, "wind-up: the held bomb is visible at the boss hand (%s)" % str(hand_box))
	var player_center: Vector2 = backdrop.player_pos + Vector2(50.0, 20.0)
	var early_ring := _changed_bbox(windup, baseline, _region(to_screen.call(player_center), 40.0 * render_scale))
	_expect(not early_ring.has_area(), "wind-up: no target ring on the player before the throw (%s)" % str(early_ring))
	_receipt["windup"] = {"hand_game": str(host.layer.hand), "release_game": str(bomb.windup_hand_position), "hand_bbox": str(hand_box), "progress": bomb.get_windup_progress()}
	bomb.update(Bomb.WINDUP_FRAMES * 0.5, context, {}, false)
	_expect(bomb.bombs.size() == 1, "production bomb state threw on the 1334 field after the wind-up")
	if bomb.bombs.is_empty():
		await _finish()
		return
	var target: Vector2 = bomb.bombs[0]["target_position"]
	_expect(target.is_equal_approx(backdrop.player_pos + Vector2(50.0, 20.0)), "target = fixture player center %s" % str(target))
	# Mid flight: t = 0.5 -> rotation 360 (axis aligned icon), apex of the parabola.
	bomb.update(Bomb.FLIGHT_FRAMES * 0.5, context, {}, false)
	var projectile_pos: Vector2 = bomb.bombs[0]["position"]
	bomb.bombs[0]["trail"] = []
	var flight: Image = await _capture(backdrop, renderer, canvas, context, bomb.get_draw_context(), "%s_flight" % _tag)
	var debug: Dictionary = host.get_debug_state()
	_expect(Vector2(debug.clip_size) == Vector2(WIDTH, HEIGHT), "production host clip is (1334, 750), got %s" % str(debug.clip_size))
	_expect(host.position.is_equal_approx(game_offset) and host.scale.is_equal_approx(Vector2.ONE * render_scale), "host maps game units through game_offset / uniform render_scale")
	var ring_half := Bomb.EXPLOSION_RADIUS / 0.72 * render_scale
	var ring_box := _changed_bbox(flight, baseline, _region(to_screen.call(target), ring_half + 8.0))
	var ring_ratio := _ratio(ring_box)
	_expect(absf(ring_ratio - 1.0) <= 0.03, "flight: fuse ring bbox w/h == 1.00 ± 0.03, got %.3f (%s)" % [ring_ratio, str(ring_box)])
	var projectile_box := _changed_bbox(flight, baseline, _region(to_screen.call(projectile_pos), GrenadeRenderer.GRENADE_DRAW_SIZE * render_scale))
	var projectile_ratio := _ratio(projectile_box)
	_expect(absf(projectile_ratio - _icon_ratio) <= 0.08, "flight: 42px projectile bbox w/h == icon alpha bbox ratio %.3f ± 0.08, got %.3f (%s)" % [_icon_ratio, projectile_ratio, str(projectile_box)])
	_receipt["flight"] = {"projectile_game": str(projectile_pos), "projectile_bbox": str(projectile_box), "projectile_ratio": projectile_ratio, "icon_ratio": _icon_ratio, "ring_bbox": str(ring_box), "ring_ratio": ring_ratio}

	# Land and detonate through the production fuse; elapsed 2 frames = fire ring at full radius 133.
	bomb.update(Bomb.FUSE_FRAMES - (Bomb.FLIGHT_FRAMES * 0.5), context, {}, false)
	_expect(bomb.bombs.is_empty() and bomb.explosion_zones.size() == 1, "production detonation after the 3 s fuse")
	bomb.update(2.0, context, {}, false)
	var explosion: Image = await _capture(backdrop, renderer, canvas, context, bomb.get_draw_context(), "%s_explosion" % _tag)
	var blast_half := Bomb.EXPLOSION_RADIUS * 1.35 * render_scale
	var blast_box := _changed_bbox(explosion, baseline, _region(to_screen.call(target), blast_half))
	var blast_ratio := _ratio(blast_box)
	_expect(absf(blast_ratio - 1.0) <= 0.03, "explosion: circle bbox w/h == 1.00 ± 0.03, got %.3f (%s)" % [blast_ratio, str(blast_box)])
	var expected_diameter := Bomb.EXPLOSION_RADIUS * 2.0 * render_scale
	_expect(blast_box.size.x >= expected_diameter * 0.95, "explosion: measured width %.1f covers the 133-radius circle (%.1f)" % [blast_box.size.x, expected_diameter])
	_receipt["explosion"] = {"target_game": str(target), "bbox": str(blast_box), "ratio": blast_ratio, "expected_diameter_px": expected_diameter}

	# Counterproof inside the same run: the old non-uniform host scale must read as ~1.755, or the metric is vacuous.
	host.scale = Vector2(layout.game_size) / LEGACY_FIELD
	var legacy: Image = await _capture(backdrop, renderer, canvas, context, {}, "%s_explosion_legacy_scale" % _tag, false)
	var legacy_center: Vector2 = game_offset + target * host.scale
	var legacy_box := _changed_bbox(legacy, baseline, _region(legacy_center, blast_half * 1.9))
	var legacy_ratio := _ratio(legacy_box)
	_expect(legacy_ratio > 1.5, "counterproof: forced game_size/(760,750) scale reads non-uniform (> 1.5), got %.3f (%s)" % [legacy_ratio, str(legacy_box)])
	_receipt["counterproof"] = {"forced_scale": str(host.scale), "bbox": str(legacy_box), "ratio": legacy_ratio}

	_receipt["view"] = str(_view)
	_receipt["width"] = WIDTH
	_receipt["field"] = str(Rect2(game_offset, layout.game_size))
	_receipt["render_scale"] = render_scale
	_receipt["clip_size"] = str(debug.clip_size)
	_receipt["renderer"] = RenderingServer.get_current_rendering_method()
	_receipt["failures"] = _failures.duplicate()
	var file := FileAccess.open(_output.path_join("%s_sanjeok_bomb_scale_%dx%d_receipt.json" % [_tag, _view.x, _view.y]), FileAccess.WRITE)
	file.store_string(JSON.stringify(_receipt, "\t"))
	file.close()
	print("SANJEOK_BOMB_SCALE_VULKAN ", JSON.stringify(_receipt))
	renderer.clear_transient_canvas_items()
	canvas.free()
	await process_frame
	await _finish()


func _capture(backdrop: FieldBackdrop, renderer: RefCounted, canvas: Node2D, context: Dictionary, draw_state: Dictionary, name: String, resync: bool = true) -> Image:
	if resync:
		var frame_context := context.duplicate()
		frame_context.merge(draw_state, true)
		renderer.draw(canvas, frame_context, Vector2.ZERO)
	for frame in range(4):
		_geometry()
		backdrop.queue_redraw()
		if renderer.host != null and renderer.host.layer != null:
			renderer.host.layer.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	_expect(DisplayServer.window_get_size() == _view, "actual window resolution %s" % str(DisplayServer.window_get_size()))
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution")
	if image != null:
		var path := _output.path_join("%s_%dx%d.png" % [name, _view.x, _view.y])
		_expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "save capture " + name)
		print("SANJEOK_BOMB_SCALE_CAPTURE ", path)
		_receipt["capture_" + name] = path
	return image


func _hydrate_textures() -> bool:
	var sources := {}
	var paths := {"projectile": GrenadeRenderer.POKHWATAN_PROJECTILE_PATH, "stamp": Explosion.POKHWATAN_IMPACT_STAMP_PATH}
	for key: String in SOURCE_ART:
		var source: String = _source_dir.path_join(SOURCE_ART[key])
		if not FileAccess.file_exists(source):
			push_error("missing source art: " + source)
			return false
		var image := Image.load_from_file(source)
		if image == null or image.is_empty():
			push_error("unreadable source art: " + source)
			return false
		Loader.store_texture(paths[key], ImageTexture.create_from_image(image))
		sources[key] = {"source": source, "sha256": FileAccess.get_sha256(source), "size": str(image.get_size())}
		if key == "projectile":
			var alpha_box := image.get_used_rect()
			_icon_ratio = float(alpha_box.size.x) / maxf(1.0, float(alpha_box.size.y))
			sources[key]["alpha_bbox"] = str(alpha_box)
	_receipt["sources"] = sources
	return true


func _region(center: Vector2, half: float) -> Rect2i:
	var rect := Rect2(center - Vector2.ONE * half, Vector2.ONE * half * 2.0).intersection(Rect2(Vector2.ZERO, Vector2(_view)))
	return Rect2i(Vector2i(rect.position.floor()), Vector2i(rect.size.ceil()))


func _changed_bbox(image: Image, baseline: Image, region: Rect2i) -> Rect2:
	var min_x := region.end.x
	var min_y := region.end.y
	var max_x := region.position.x - 1
	var max_y := region.position.y - 1
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var a := image.get_pixel(x, y)
			var b := baseline.get_pixel(x, y)
			if absf(a.r - b.r) > 0.06 or absf(a.g - b.g) > 0.06 or absf(a.b - b.b) > 0.06:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x or max_y < min_y:
		return Rect2()
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x + 1, max_y - min_y + 1))


func _ratio(box: Rect2) -> float:
	return box.size.x / box.size.y if box.size.y > 0.0 else 0.0


func _geometry() -> void:
	# GRT: a stretched root shrinks the framebuffer and turns pixel probes vacuous.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	DisplayServer.window_set_size(_view)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	await process_frame
	if _failures.is_empty():
		print("tower_sanjeok_bomb_scale_vulkan_qa: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
