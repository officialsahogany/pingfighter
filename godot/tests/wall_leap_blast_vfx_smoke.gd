extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")

const VIEW_SIZE := Vector2i(760, 430)
const DRAW_OFFSET := Vector2(0.0, 72.0)
const WINDOWED_CAPTURE_PATH := "res://.godot/codex_logs/wall_leap_body_detonation_windowed.png"
const FUSE_CAPTURE_PATH := "res://.godot/codex_logs/wall_leap_body_heat_windowed.png"
const LATE_SHARDS_CAPTURE_PATH := "res://.godot/codex_logs/wall_leap_rev10_late_shards_windowed.png"
const SECONDARY_CAPTURE_PATH := "res://.godot/codex_logs/wall_leap_secondary_blast_windowed.png"
const SMOKE_PATH := "res://assets/sprites/characters/viper/wall_leap_raid/serin_blast_smoke_bloom_imagegen_v1.png"
const SHARDS_PATH := "res://assets/sprites/characters/viper/wall_leap_raid/serin_blast_blade_shards_imagegen_v1.png"
const RING_PATH := "res://assets/sprites/characters/viper/wall_leap_raid/serin_blast_shock_ring_imagegen_v1.png"
const BACKGROUND_COLOR := Color(0.02, 0.03, 0.06)

var _support := Support.new()
var _failures: Array[String] = []


class BlastCanvas:
	extends Node2D
	var wall_leap_state: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND_COLOR, true)
		draw_set_transform(DRAW_OFFSET)
		wall_leap_state.draw_effects(self, Vector2.ZERO, {
			"game_offset": DRAW_OFFSET,
			"render_scale": 1.0,
		})
		draw_set_transform(Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var fixture: Dictionary = _make_committed_blast_fixture(50.0)
	var runtime: Object = fixture["runtime"]
	var wall_state: Object = runtime.wall_leap_state
	_verify_source_contract()
	_verify_texture_alpha_contract(SMOKE_PATH, Vector2i(1024, 1024))
	_verify_texture_alpha_contract(SHARDS_PATH, Vector2i(512, 512))
	_verify_texture_alpha_contract(RING_PATH, Vector2i(1024, 1024))
	var pipeline: Dictionary = wall_state.get_blast_vfx_pipeline_status()
	_expect(int(pipeline.get("wall_leap_blast_texture_layer_count", 0)) == 3, "Serin blast must expose exactly three authored texture pieces")
	_expect(int(pipeline.get("wall_leap_fx_texture_layer_count", 0)) == 3, "body-heat FUSE must not keep the rejected detached powder-charge layer alive")
	_expect(str(pipeline.get("wall_leap_blast_smoke_blend_mode", "")) == "mix", "ink smoke must retain MIX blending")
	_expect(str(pipeline.get("wall_leap_blast_blade_shards_blend_mode", "")) == "add", "blade shards must use ADD blending")
	_expect(str(pipeline.get("wall_leap_blast_shock_ring_blend_mode", "")) == "add", "shock ring must use ADD blending")
	_expect(bool(pipeline.get("wall_leap_blast_texture_pieces_ready", false)), "all three dedicated Serin blast textures must load through the runtime pipeline")
	_expect(bool(pipeline.get("wall_leap_fx_texture_pieces_ready", false)), "all three Serin blast textures must load through the runtime pipeline")
	_expect(is_equal_approx(float(pipeline.get("wall_leap_fuse_body_heat_seconds", 0.0)), 0.70), "body heat must own the full committed 0.7-second FUSE warning")
	_expect(float(pipeline.get("wall_leap_blast_body_core_seconds", 0.0)) > 0.10, "body detonation must expose a visible white-hot core window")
	_expect(float(pipeline.get("wall_leap_blast_shards_tail_seconds", 0.0)) > float(pipeline.get("wall_leap_blast_core_seconds", 0.0)), "blade shards must outlive the accepted smoke/ring body")
	var snapshot: Dictionary = runtime.get_snapshot()
	_expect(bool(snapshot.get("wall_leap_raid_blast_vfx_active", false)), "RMB commit must start the blast presentation")
	_expect(bool(snapshot.get("wall_leap_raid_blast_vfx_hit", false)), "aligned blast presentation must retain its hit accent")
	_expect(snapshot.get("wall_leap_raid_blast_vfx_origin", Vector2.ZERO) != Vector2.ZERO, "blast presentation must retain a world-space origin")
	_expect(runtime.has_visible_effects(), "active blast must keep the Viper draw fanout open")
	var shakes: Array[Vector2] = fixture["feedback"].shakes
	_expect(shakes.size() == 1, "blast commit must trigger exactly one impact shake")
	if shakes.size() == 1:
		_expect(shakes[0].is_equal_approx(Vector2(0.12, 7.0)), "aligned blast must use the authored 0.12s / 7.0 impact shake")

	wall_state.prewarm_assets()
	if DisplayServer.get_name().to_lower().find("headless") < 0:
		await _verify_fuse_render(_make_mid_fuse_fixture())
		_support.advance_frames(fixture, 6)
		await _verify_rendered_layers(wall_state)
		await _verify_late_shards_render(_make_late_blast_fixture())

	_support.advance_frames(fixture, 14)
	snapshot = runtime.get_snapshot()
	_expect(str(snapshot.get("wall_leap_raid_state", "")) == "idle", "blast fixture must finish the return before testing its detached tail")
	_expect(bool(snapshot.get("wall_leap_raid_blast_vfx_active", false)), "blast afterglow must survive the return landing")
	_expect(runtime.has_visible_effects(), "detached afterglow must keep the production visibility query open")
	_expect(bool(snapshot.get("wall_leap_raid_secondary_blast_pending", false)) and not bool(snapshot.get("wall_leap_raid_secondary_blast_vfx_active", true)), "secondary blast must still be waiting before its 0.4-second delay")
	_expect(shakes.size() == 1, "no secondary shake may fire before the 0.4-second delay")

	_support.advance_frames(fixture, 13)
	snapshot = runtime.get_snapshot()
	_expect(bool(snapshot.get("wall_leap_raid_secondary_blast_vfx_active", false)), "secondary blast presentation must be alive after the 0.4-second delay")
	_expect((snapshot.get("wall_leap_raid_secondary_blast_vfx_origin", Vector2.INF) as Vector2).is_equal_approx(fixture["committed_body_center"]), "secondary blast must erupt from the primary detonation origin")
	_expect(shakes.size() == 2, "secondary detonation must trigger exactly one extra shake")
	if shakes.size() == 2:
		_expect(shakes[1].is_equal_approx(Vector2(0.10, 3.6)), "already-hit boss must receive the lighter secondary miss-shake, not a second impact")
	if DisplayServer.get_name().to_lower().find("headless") < 0:
		await _verify_secondary_blast_render(_make_secondary_blast_fixture())

	_support.advance_frames(fixture, 27)
	snapshot = runtime.get_snapshot()
	_expect(not bool(snapshot.get("wall_leap_raid_blast_vfx_active", true)), "blast afterglow must self-clear after its bounded lifetime")
	_expect(not bool(snapshot.get("wall_leap_raid_secondary_blast_vfx_active", true)), "secondary blast presentation must self-clear after its bounded lifetime")
	_expect(not runtime.has_visible_effects(), "visibility query must close after the detached blast tail expires")
	var expired_host_status: Dictionary = wall_state.get_blast_vfx_host_status()
	_expect(not bool(expired_host_status.get("smoke_visible", false)), "blast expiry must hide the detached MIX smoke layer outside the draw gate")
	_expect(not bool(expired_host_status.get("blade_shards_visible", false)), "blast expiry must hide the detached ADD shard layer outside the draw gate")
	_expect(not bool(expired_host_status.get("shock_ring_visible", false)), "blast expiry must hide the detached ADD ring layer outside the draw gate")

	var miss_fixture: Dictionary = _make_committed_blast_fixture(231.0)
	var miss_snapshot: Dictionary = miss_fixture["runtime"].get_snapshot()
	_expect(bool(miss_snapshot.get("wall_leap_raid_blast_vfx_active", false)), "a range miss must still render the committed explosion")
	_expect(not bool(miss_snapshot.get("wall_leap_raid_blast_vfx_hit", true)), "a range miss must not render the boss hit accent")
	var miss_shakes: Array[Vector2] = miss_fixture["feedback"].shakes
	_expect(miss_shakes.size() == 1 and miss_shakes[0].is_equal_approx(Vector2(0.12, 5.2)), "a range miss must retain the lighter explosion shake")
	_support.advance_frames(miss_fixture, 27)
	miss_snapshot = miss_fixture["runtime"].get_snapshot()
	_expect(bool(miss_snapshot.get("wall_leap_raid_secondary_blast_vfx_active", false)) and not bool(miss_snapshot.get("wall_leap_raid_secondary_blast_vfx_hit", true)), "a 231px miss must still render the secondary blast without a hit accent")
	var extended_fixture: Dictionary = _make_committed_blast_fixture(230.0)
	_expect(not bool(extended_fixture["runtime"].get_snapshot().get("wall_leap_raid_blast_vfx_hit", true)), "230px boss must miss the primary 50px blast")
	_support.advance_frames(extended_fixture, 27)
	var extended_snapshot: Dictionary = extended_fixture["runtime"].get_snapshot()
	_expect(bool(extended_snapshot.get("wall_leap_raid_secondary_blast_vfx_hit", false)), "230px boss must be caught by the secondary blast accent")
	var extended_shakes: Array[Vector2] = extended_fixture["feedback"].shakes
	_expect(extended_shakes.size() == 2 and extended_shakes[1].is_equal_approx(Vector2(0.10, 5.6)), "secondary hit must use the authored 0.10s / 5.6 impact shake")
	extended_fixture["runtime"].reset()
	miss_fixture["runtime"].reset()
	miss_snapshot = miss_fixture["runtime"].get_snapshot()
	_expect(not bool(miss_snapshot.get("wall_leap_raid_blast_vfx_active", true)), "runtime reset must tear down an active blast presentation")
	_expect(not miss_fixture["runtime"].has_visible_effects(), "runtime reset must close the blast draw fanout")
	_finish()


func _make_committed_blast_fixture(offset: float) -> Dictionary:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.advance_frames(fixture, 16)
	var player_center_x: float = (fixture["player_pos"] as Vector2).x + 77.5
	fixture["context"]["boss_pos"] = Vector2(player_center_x + offset - 50.0, 25.0)
	_support.route_once(fixture, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	var fuse_snapshot: Dictionary = fixture["runtime"].get_snapshot()
	_expect(str(fuse_snapshot.get("wall_leap_raid_state", "")) == "fuse", "production RMB route must arm FUSE before the visual commit")
	_expect(fuse_snapshot.get("wall_leap_raid_fuse_visual_center", Vector2.ZERO) != Vector2.ZERO, "FUSE must expose the burning-wick telegraph center")
	var fuse_start: Dictionary = fixture["runtime"].wall_leap_state.get_fuse_visual_snapshot()
	_expect(is_zero_approx(float(fuse_start.get("body_heat_ratio", -1.0))), "newly armed FUSE must begin from Serin's normal infiltration tint")
	var start_draw_context: Dictionary = fixture["runtime"].wall_leap_state.get_actor_draw_context()
	var start_modulate: Color = start_draw_context.get("player_sprite_modulate", Color.BLACK)
	_support.advance_frames(fixture, 21)
	var fuse_mid: Dictionary = fixture["runtime"].wall_leap_state.get_fuse_visual_snapshot()
	_expect(absf(float(fuse_mid.get("heat_progress", 0.0)) - 0.5) <= 0.03, "half of the 0.7-second FUSE must expose half-time body heating")
	var mid_modulate: Color = (fixture["runtime"].wall_leap_state.get_actor_draw_context() as Dictionary).get("player_sprite_modulate", Color.BLACK)
	_expect(mid_modulate.r > start_modulate.r + 0.35 and mid_modulate.r > mid_modulate.g * 1.8, "Serin's sprite itself must be visibly red-hot by mid-FUSE")
	_expect(mid_modulate.a > start_modulate.a + 0.18, "body heating must make Serin solid enough to read as the charge source")
	_support.advance_frames(fixture, 20)
	var late_fuse: Dictionary = fixture["runtime"].wall_leap_state.get_fuse_visual_snapshot()
	var late_modulate: Color = late_fuse.get("body_modulate", Color.BLACK)
	_expect(float(late_fuse.get("body_heat_ratio", 0.0)) > 0.98, "late FUSE must reach the white-hot body phase before detonation")
	_expect(late_modulate.r > 1.85 and late_modulate.g > mid_modulate.g + 0.35 and late_modulate.a >= 0.98, "late FUSE must push the red body toward a bright white-orange core")
	var committed_body_center: Vector2 = late_fuse.get("body_center", Vector2.ZERO)
	_support.advance_frames(fixture, 2)
	var committed_snapshot: Dictionary = fixture["runtime"].get_snapshot()
	_expect((committed_snapshot.get("wall_leap_raid_blast_vfx_origin", Vector2.INF) as Vector2).is_equal_approx(committed_body_center), "blast must erupt from Serin's final heated body center")
	fixture["committed_body_center"] = committed_body_center
	return fixture


func _make_mid_fuse_fixture() -> Dictionary:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.advance_frames(fixture, 16)
	_support.route_once(fixture, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	_support.advance_frames(fixture, 21)
	return fixture


func _make_late_blast_fixture() -> Dictionary:
	var fixture := _make_committed_blast_fixture(50.0)
	_support.advance_frames(fixture, 29)
	return fixture


func _make_secondary_blast_fixture() -> Dictionary:
	var fixture := _make_committed_blast_fixture(230.0)
	_support.advance_frames(fixture, 35)
	return fixture


# 2차 폭발 픽셀 씰: 1차 폭발 잔광(파편)만 남은 0.5초 시점에 원점 좌우 ±230px 분출 지점(가로 ±40·위 110px)에서
# 따뜻한 픽셀을 센다. 같은 시점을 2차 폭발 없이 그리면(강제 비활성) 그 자리는 어둡다 — 비공허 대조.
# 가운데(원점 ±60px)는 2차가 있어도 따뜻한 픽셀이 늘지 않아야 한다 — 두 분출이 띠로 이어지지 않는다는 씰.
func _verify_secondary_blast_render(fixture: Dictionary) -> void:
	var wall_state: Object = fixture["runtime"].wall_leap_state
	var snapshot: Dictionary = fixture["runtime"].get_snapshot()
	_expect(bool(snapshot.get("wall_leap_raid_secondary_blast_vfx_active", false)), "secondary render fixture must capture the live secondary blast")
	var origin: Vector2 = snapshot.get("wall_leap_raid_secondary_blast_vfx_origin", Vector2.ZERO) + DRAW_OFFSET
	var with_secondary := await _render_wall_state_capture(wall_state, SECONDARY_CAPTURE_PATH)
	wall_state.secondary_blast_vfx_active = false
	var without_secondary := await _render_wall_state_capture(wall_state, "")
	wall_state.secondary_blast_vfx_active = true
	if with_secondary == null or without_secondary == null:
		_expect(false, "secondary blast seal must render both comparison frames")
		return
	var lit_with := _count_lateral_warm_pixels(with_secondary, origin)
	var lit_without := _count_lateral_warm_pixels(without_secondary, origin)
	var center_with := _count_center_warm_pixels(with_secondary, origin)
	var center_without := _count_center_warm_pixels(without_secondary, origin)
	print("wall_leap_secondary_eruption_warm_pixels: with=%d without=%d center_with=%d center_without=%d" % [lit_with, lit_without, center_with, center_without])
	_expect(lit_with >= 1800, "secondary blast must raise a readable flame eruption at both ±230px points (measured 3676 at 0.18s)")
	_expect(lit_with > lit_without * 3 + 200, "eruption warm footprint must come from the secondary blast, not the primary tail")
	_expect(center_with <= center_without + 40, "the two eruptions must stay separate: no warm band may bridge the origin")


func _render_wall_state_capture(wall_state: Object, capture_path: String) -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := BlastCanvas.new()
	canvas.wall_leap_state = wall_state
	viewport.add_child(canvas)
	wall_state.prewarm_runtime_nodes(canvas)
	canvas.queue_redraw()
	for _index in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image != null and not image.is_empty() and not capture_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_path.get_base_dir()))
		_expect(image.save_png(ProjectSettings.globalize_path(capture_path)) == OK, "secondary blast capture must save for visual review")
	viewport.queue_free()
	await process_frame
	return image if image != null and not image.is_empty() else null


func _count_lateral_warm_pixels(image: Image, origin: Vector2) -> int:
	var count := 0
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		for dx in range(190, 271):
			var x := int(round(origin.x + side * float(dx)))
			if x < 0 or x >= image.get_width():
				continue
			for dy in range(-124, 21):
				var y := int(round(origin.y + float(dy)))
				if y < 0 or y >= image.get_height():
					continue
				if _is_warm_pixel(image.get_pixel(x, y)):
					count += 1
	return count


func _count_center_warm_pixels(image: Image, origin: Vector2) -> int:
	var count := 0
	for dx in range(-60, 61):
		var x := int(round(origin.x + float(dx)))
		if x < 0 or x >= image.get_width():
			continue
		for dy in range(-60, 41):
			var y := int(round(origin.y + float(dy)))
			if y < 0 or y >= image.get_height():
				continue
			if _is_warm_pixel(image.get_pixel(x, y)):
				count += 1
	return count


func _is_warm_pixel(color: Color) -> bool:
	return color.r > 0.40 and color.g > 0.14 and color.r > color.b * 1.6


func _verify_fuse_render(fixture: Dictionary) -> void:
	var wall_state: Object = fixture["runtime"].wall_leap_state
	var fuse_projection: Dictionary = wall_state.get_fuse_visual_snapshot()
	_expect(absf(float(fuse_projection.get("heat_progress", 0.0)) - 0.5) <= 0.03, "windowed fuse fixture must capture the half-heated body state")
	var body_center: Vector2 = fuse_projection.get("body_center", Vector2.ZERO)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := BlastCanvas.new()
	canvas.wall_leap_state = wall_state
	viewport.add_child(canvas)
	wall_state.prewarm_runtime_nodes(canvas)
	canvas.queue_redraw()
	for _index in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	_expect(image != null and not image.is_empty(), "body-heat FUSE must render through a real CanvasItem")
	if image != null and not image.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FUSE_CAPTURE_PATH.get_base_dir()))
		_expect(image.save_png(ProjectSettings.globalize_path(FUSE_CAPTURE_PATH)) == OK, "windowed body-heat capture must save for visual review")
		var heat_pixels := _count_body_heat_pixels(image, body_center + DRAW_OFFSET, 92.0)
		print("wall_leap_body_heat_pixels: %d" % heat_pixels)
		_expect(heat_pixels >= 900, "mid-FUSE must wrap Serin's body center in a gameplay-readable red heat footprint")
	var host_status: Dictionary = wall_state.get_blast_vfx_host_status()
	_expect(int(host_status.get("layer_count", 0)) == 3, "Wall-Leap host must retain only the three committed blast textures")
	_expect(not bool(host_status.get("smoke_visible", true)) and not bool(host_status.get("blade_shards_visible", true)) and not bool(host_status.get("shock_ring_visible", true)), "FUSE must not wake the accepted explosion body before commit")
	viewport.queue_free()
	await process_frame
	fixture["runtime"].reset()


func _verify_rendered_layers(wall_state: Object) -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := BlastCanvas.new()
	canvas.wall_leap_state = wall_state
	viewport.add_child(canvas)
	wall_state.prewarm_runtime_nodes(canvas)
	canvas.queue_redraw()
	for _index in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	_expect(image != null and not image.is_empty(), "blast VFX seal must render through a real CanvasItem")
	if image != null and not image.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WINDOWED_CAPTURE_PATH.get_base_dir()))
		_expect(image.save_png(ProjectSettings.globalize_path(WINDOWED_CAPTURE_PATH)) == OK, "windowed Serin blast capture must save for visual review")
		var warm_pixels := 0
		var ink_pixels := 0
		var changed_pixels := 0
		var outside_playfield_pixels := 0
		var body_core_pixels := 0
		var background := BACKGROUND_COLOR
		var blast_center: Vector2 = wall_state.get_snapshot().get("wall_leap_raid_blast_vfx_origin", Vector2.ZERO) + DRAW_OFFSET
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var color := image.get_pixel(x, y)
				var delta := absf(color.r - background.r) + absf(color.g - background.g) + absf(color.b - background.b)
				if delta > 0.10:
					changed_pixels += 1
					if y < int(DRAW_OFFSET.y):
						outside_playfield_pixels += 1
				if color.r > 0.48 and color.g > 0.16 and color.r > color.b * 1.25:
					warm_pixels += 1
				if color.b > color.r * 1.10 and color.b > 0.075 and color.r < 0.34:
					ink_pixels += 1
				if Vector2(float(x), float(y)).distance_to(blast_center) <= 64.0 and color.r > 0.72 and color.g > 0.22 and color.r > color.b * 1.25:
					body_core_pixels += 1
		_expect(changed_pixels > 6000, "three-piece Serin blast must cover a substantial textured footprint")
		_expect(warm_pixels > 850, "blast must retain a readable white-gold and orange overpressure core")
		_expect(ink_pixels > 280, "MIX smoke must preserve a visible ink-blue outer mass on the dark field")
		_expect(body_core_pixels > 700, "detonation must visibly expand from Serin's body-sized white-red core")
		_expect(outside_playfield_pixels == 0, "detached MIX/ADD blast layers must not leak above the playfield clip")
	var host_status: Dictionary = wall_state.get_blast_vfx_host_status()
	_expect(int(host_status.get("layer_count", 0)) == 3, "rendered Wall-Leap host must own only the three blast texture layers")
	_expect(int(host_status.get("blast_layer_count", 0)) == 3, "accepted explosion body must remain exactly three texture layers")
	_expect(bool(host_status.get("playfield_clip_active", false)), "rendered blast host must keep all three layers under the playfield clip")
	_expect(int(host_status.get("smoke_blend_mode", -1)) == CanvasItemMaterial.BLEND_MODE_MIX, "rendered smoke node must use MIX instead of ADD")
	_expect(int(host_status.get("blade_shards_blend_mode", -1)) == CanvasItemMaterial.BLEND_MODE_ADD, "rendered shard node must use ADD")
	_expect(int(host_status.get("shock_ring_blend_mode", -1)) == CanvasItemMaterial.BLEND_MODE_ADD, "rendered shock ring node must use ADD")
	viewport.queue_free()
	await process_frame


func _verify_late_shards_render(fixture: Dictionary) -> void:
	var wall_state: Object = fixture["runtime"].wall_leap_state
	var snapshot: Dictionary = fixture["runtime"].get_snapshot()
	_expect(bool(snapshot.get("wall_leap_raid_blast_vfx_active", false)), "late-shards fixture must remain alive after the accepted 0.46-second blast body")
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := BlastCanvas.new()
	canvas.wall_leap_state = wall_state
	viewport.add_child(canvas)
	wall_state.prewarm_runtime_nodes(canvas)
	canvas.queue_redraw()
	for _index in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	_expect(image != null and not image.is_empty(), "late violet ember seal must render through a real CanvasItem")
	if image != null and not image.is_empty():
		_expect(image.save_png(ProjectSettings.globalize_path(LATE_SHARDS_CAPTURE_PATH)) == OK, "late violet ember capture must save for visual review")
		var blast_center: Vector2 = snapshot.get("wall_leap_raid_blast_vfx_origin", Vector2.ZERO) + DRAW_OFFSET
		var violet_pixels := _count_late_violet_pixels(image, blast_center, 175.0)
		print("wall_leap_rev10_late_violet_pixels: %d" % violet_pixels)
		_expect(violet_pixels >= 240, "blade-shard layer must leave a strict violet ember footprint after the orange blast body expires")
	var host_status: Dictionary = wall_state.get_blast_vfx_host_status()
	_expect(not bool(host_status.get("smoke_visible", true)), "accepted smoke body must be gone in the late violet-tail frame")
	_expect(not bool(host_status.get("shock_ring_visible", true)), "accepted shock ring must be gone in the late violet-tail frame")
	_expect(bool(host_status.get("blade_shards_visible", false)), "blade shards must remain visible after smoke and ring expire")
	viewport.queue_free()
	await process_frame


func _count_body_heat_pixels(image: Image, center: Vector2, radius: float) -> int:
	var count := 0
	var min_x := maxi(0, int(floor(center.x - radius)))
	var max_x := mini(image.get_width(), int(ceil(center.x + radius)))
	var min_y := maxi(0, int(floor(center.y - radius)))
	var max_y := mini(image.get_height(), int(ceil(center.y + radius)))
	var radius_squared := radius * radius
	for y in range(min_y, max_y):
		for x in range(min_x, max_x):
			if Vector2(float(x), float(y)).distance_squared_to(center) > radius_squared:
				continue
			var color := image.get_pixel(x, y)
			var body_red := color.r > 0.18 and color.r > color.g * 1.65 and color.r > color.b * 1.25
			if body_red:
				count += 1
	return count


func _count_late_violet_pixels(image: Image, center: Vector2, radius: float) -> int:
	var count := 0
	var min_x := maxi(0, int(floor(center.x - radius)))
	var max_x := mini(image.get_width(), int(ceil(center.x + radius)))
	var min_y := maxi(0, int(floor(center.y - radius)))
	var max_y := mini(image.get_height(), int(ceil(center.y + radius)))
	var radius_squared := radius * radius
	for y in range(min_y, max_y):
		for x in range(min_x, max_x):
			if Vector2(float(x), float(y)).distance_squared_to(center) > radius_squared:
				continue
			var color := image.get_pixel(x, y)
			if color.b > 0.15 and color.r > 0.10 and color.b > color.g * 1.12 and color.r > color.g * 1.02:
				count += 1
	return count


func _verify_source_contract() -> void:
	var runtime_source := FileAccess.get_file_as_string("res://scripts/characters/viper_skill_wall_leap_runtime.gd")
	var host_source := FileAccess.get_file_as_string("res://scripts/characters/viper_wall_leap_blast_fx_host.gd")
	var facade_source := FileAccess.get_file_as_string("res://scripts/characters/viper_skill_runtime.gd")
	var draw_router_source := FileAccess.get_file_as_string("res://scripts/characters/viper_skill_draw_runtime.gd")
	var player_sprite_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
	var body_heat_shader_source := FileAccess.get_file_as_string("res://shaders/viper_wall_leap_body_heat.gdshader")
	_expect(runtime_source.contains("ViperWallLeapBlastFxHost"), "Wall-Leap runtime must delegate the blast to the dedicated Serin host")
	_expect(facade_source.contains("wall_leap_state.prewarm_runtime_nodes(owner)"), "Viper facade prewarm must build the Wall-Leap host before the first visible blast")
	_expect(draw_router_source.contains("wall_leap_state.draw_effects(canvas, shake_offset, node_fx_layout)"), "production Viper draw router must pass screen layout into the Wall-Leap host")
	_expect(runtime_source.contains("_draw_body_heat_telegraph") and runtime_source.contains("FUSE_BODY_RED_MODULATE"), "FUSE must heat Serin's body instead of an external prop")
	_expect(host_source.contains("ViperWallLeapBodyCoreFx") and runtime_source.contains("_start_blast_vfx(_presentation_body_center(config)"), "blast must expand from Serin's rendered body center under the clipped host")
	_expect(player_sprite_source.contains("ViperWallLeapBodyHeatShader") and body_heat_shader_source.contains("mix(source.rgb, heated_body, heat_mix)"), "production player sprite renderer must recolor Serin's authored body pixels instead of only multiplying blue source channels")
	_expect(not runtime_source.contains("BLAST_RAY_COUNT"), "rev7 evenly spaced procedural rays must stay removed")
	_expect(not runtime_source.contains("_draw_blast_ring"), "rev7 cyan-violet double shockwave helper must stay removed")
	_expect(not runtime_source.contains("ImpactShockwaveTextureCache"), "Wall-Leap must not fall back to the generic sci-fi ring cache")
	_expect(host_source.contains(SMOKE_PATH) and host_source.contains(SHARDS_PATH) and host_source.contains(RING_PATH), "dedicated host must keep all three accepted rev9 blast texture paths")
	_expect(not host_source.contains("serin_blast_powder_charge") and not runtime_source.contains("FUSE_WICK_POINTS"), "rejected powder charge and burning wick must leave the live render pipeline")
	_expect(host_source.contains("BLEND_MODE_MIX") and host_source.contains("BLEND_MODE_ADD"), "dedicated host source must preserve the MIX/ADD material split")
	_expect(runtime_source.contains("BLAST_BODY_VANISH_SECONDS") and runtime_source.contains("BLAST_SHARDS_TAIL_SECONDS"), "body disappearance and late-shards lifetime must remain explicit runtime contracts")


func _verify_texture_alpha_contract(path: String, expected_size: Vector2i) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null and not image.is_empty(), "%s must decode as a PNG" % path)
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == expected_size, "%s must keep its authored target resolution" % path)
	_expect(image.detect_alpha(), "%s must contain real alpha rather than a baked checkerboard/background" % path)
	var width := image.get_width()
	var height := image.get_height()
	var horizontal_margins_clear := true
	for x in range(width):
		if image.get_pixel(x, 0).a > 0.001 or image.get_pixel(x, height - 1).a > 0.001:
			horizontal_margins_clear = false
			break
	var vertical_margins_clear := true
	for y in range(height):
		if image.get_pixel(0, y).a > 0.001 or image.get_pixel(width - 1, y).a > 0.001:
			vertical_margins_clear = false
			break
	_expect(horizontal_margins_clear, "%s must keep transparent top/bottom margins" % path)
	_expect(vertical_margins_clear, "%s must keep transparent left/right margins" % path)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_blast_vfx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
