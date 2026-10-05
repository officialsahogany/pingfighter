extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)
const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

const VIEW_SIZE := Vector2i(1400, 1050)
# The base game window, where art acceptance is captured.
const ART_VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v4"
const FORGE_SOURCE := "procedural_card_forge_v1"
const PARTICLE_NODE_NAMES := ["CardForgeEmbers", "UpgradeFlameBurstParticles", "CardForgeMotes"]
# A pixel counts as changed when its summed |dR|+|dG|+|dB| exceeds this.
const CHANGE_EPS := 0.08
# At rest the forge must re-emit the copied card exactly (screen-read mapping).
const REST_MAX_PX := 50
# The fuse lights the border band while the card face stays untouched.
const FUSE_BORDER_MIN_PX := 800
const FUSE_FACE_MAX_PX := 50
# The blaze transforms the card face itself without whitewashing it.
const BLAZE_FACE_MIN_PX := 5000
const BLAZE_BLOWOUT_MAX_PERMILLE := 30
const SAME_FRAME_MAX_PX := 50
const FRAME_STEP_MIN_PX := 500
# The tick that swaps in the upgraded card hides both cards in light.
const SWAP_WHITE_MIN_PERMILLE := 970
# The upgraded card holds with a clean face while the gold aura lights the board
# round it, and its rank line paints the new rank in seal vermilion.
const HOLD_FACE_MAX_PX := 300
const HOLD_AURA_MIN_PX := 20000
const HOLD_RANK_VERMILION_MIN_PX := 40
const REST_RANK_VERMILION_MAX_PX := 5
# Nothing of the effect is left on the upgraded card face at the end, and the
# aura is out before the modal comes back.
const CLEAR_FACE_MAX_PX := 300
const CLEAR_AURA_MAX_PX := 300
const TWEEN_SETTLE_MSEC := 350

var _captures := 0
var _static_captures := 0
var _high_refresh_captures := 0
var _pixels := {}
var _map_preview_pixels := PackedInt32Array()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 V4 visual QA requires a real window", 0)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 V4 visual QA requires Vulkan", 0)
		return
	LanguageSettings.set_test_locale_override("ko")
	var old_max_fps := int(Engine.max_fps)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("feedback13 V4 capture directory could not be created", old_max_fps)
		return
	var viewport := _new_viewport(VIEW_SIZE)
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_fail("production reward-pick fixture could not start", old_max_fps)
		return
	if not _start_presentation(fixture):
		_fail("production input could not start the upgrade presentation", old_max_fps)
		return
	Engine.max_fps = 48
	await _settle_activation_tween(fixture)
	var host := _host(fixture)
	var card := _target_rect(fixture)
	if host == null or not card.has_area():
		_fail("production forge host or card rect missing", old_max_fps)
		return
	# Pixel legs judge the shader alone; the embers fly on wall time.
	_set_particles_visible(host, false)
	var face := card.grow(-card.size.x * 0.18)
	var inner := card.grow(-card.size.x * 0.10)
	var band := card.grow(card.size.x * 0.10)
	var wide := card.grow(card.size.x * 0.5)
	# --- rest: the purchase frame re-emits the card exactly (GRT-046 mapping) ---
	var rest := await _capture(fixture, viewport, output_dir, "01_rest_static_lod", "ignition", "fps_cap", "card_forge")
	var rest_hidden := await _capture_host_hidden(host, viewport, output_dir, "01_rest_host_hidden")
	if rest == null or rest_hidden == null:
		_fail("rest captures failed", old_max_fps)
		return
	_pixels["rest"] = _count_changed(rest, rest_hidden, band)
	# --- fuse: the border catches fire, the face does not change yet ---
	fixture.reward_state.update(0.15)
	var fuse := await _capture(fixture, viewport, output_dir, "02_fuse_static_lod", "ignition", "fps_cap", "fuse")
	var fuse_hidden := await _capture_host_hidden(host, viewport, output_dir, "02_fuse_host_hidden")
	if fuse == null or fuse_hidden == null:
		_fail("fuse captures failed", old_max_fps)
		return
	_pixels["fuse_border"] = _count_changed(fuse, fuse_hidden, band) - _count_changed(fuse, fuse_hidden, inner)
	_pixels["fuse_face"] = _count_changed(fuse, fuse_hidden, face)
	# --- blaze: the card face itself burns and glows, never whitewashed ---
	fixture.reward_state.update(0.58)
	var blaze := await _capture(fixture, viewport, output_dir, "03_blaze_static_lod", "wreath", "fps_cap", "blaze")
	var blaze_hidden := await _capture_host_hidden(host, viewport, output_dir, "03_blaze_host_hidden")
	var blaze_again := await _grab(viewport, output_dir, "03_blaze_same_frame", true)
	if blaze == null or blaze_hidden == null or blaze_again == null:
		_fail("blaze captures failed", old_max_fps)
		return
	_pixels["blaze_face"] = _count_changed(blaze, blaze_hidden, face)
	_pixels["blaze_blowout_permille"] = _white_permille(blaze, face, 0.97)
	_pixels["same_frame"] = _count_changed(blaze, blaze_again, wide)
	fixture.reward_state.update(1.0 / 24.0)
	var blaze_next := await _capture(fixture, viewport, output_dir, "04_blaze_next_static_lod", "wreath", "fps_cap", "blaze")
	var next_hidden := await _capture_host_hidden(host, viewport, output_dir, "04_blaze_next_host_hidden")
	if blaze_next == null or next_hidden == null:
		_fail("blaze step captures failed", old_max_fps)
		return
	_pixels["frame_step"] = _count_changed(blaze, blaze_next, wide)
	# --- map preview (M) mid-presentation: the host hides, then resumes the same frame ---
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	fixture.route_key(KEY_M)
	var covered := await _grab_after_redraw(fixture, viewport, output_dir, "05_blaze_map_preview_open")
	fixture.flow.read_only_map_preview_visible = false
	var reopened := await _grab_after_redraw(fixture, viewport, output_dir, "05_blaze_map_preview_closed")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_map_preview_pixels = PackedInt32Array([
		_count_changed(covered, next_hidden, wide),
		_count_changed(reopened, blaze_next, wide),
		_count_changed(reopened, next_hidden, wide),
	])
	# --- high-refresh LOD keeps the whole forge (UI-004) ---
	Engine.max_fps = 144
	if await _capture(fixture, viewport, output_dir, "06_blaze_high_refresh", "wreath", "high_refresh", "blaze") == null:
		_fail("high-refresh capture failed", old_max_fps)
		return
	Engine.max_fps = 48
	# --- swap: the tick that swaps in the upgraded card is white ---
	fixture.reward_state.update(0.8801 - _elapsed(fixture))
	var success := _success(fixture)
	if str(success.get("display_stage", "")) != "upgraded":
		_fail("the swap leg did not reach the upgraded card (elapsed %.4f)" % _elapsed(fixture), old_max_fps)
		return
	var swap := await _capture(fixture, viewport, output_dir, "07_swap_static_lod", "burst", "fps_cap", "flash")
	if swap == null:
		_fail("swap capture failed", old_max_fps)
		return
	_pixels["swap_white_permille"] = _white_permille(swap, card, 0.85)
	# --- hold: the upgraded card rests with a clean face in its gold aura, the
	# rank climb painted on its rank line ---
	fixture.reward_state.update(1.45 - _elapsed(fixture))
	var hold := await _capture(fixture, viewport, output_dir, "07h_hold_static_lod", "burst", "fps_cap", "aura")
	var hold_hidden := await _capture_host_hidden(host, viewport, output_dir, "07h_hold_host_hidden")
	if hold == null or hold_hidden == null:
		_fail("hold captures failed", old_max_fps)
		return
	var card_edge := card.grow(2.0)
	_pixels["hold_face"] = _count_changed(hold, hold_hidden, face)
	_pixels["hold_aura"] = _count_changed(hold, hold_hidden, wide) - _count_changed(hold, hold_hidden, card_edge)
	_pixels["hold_rank_vermilion"] = _vermilion_px(hold, _rank_band(card))
	_pixels["rest_rank_vermilion"] = _vermilion_px(rest, _rank_band(card))
	# --- clear: at the end nothing of the effect is left on the new card ---
	fixture.reward_state.update(float(_success(fixture).get("duration", 0.0)) - 0.01 - _elapsed(fixture))
	var clear := await _capture(fixture, viewport, output_dir, "08_clear_static_lod", "burst", "fps_cap", "reveal")
	var clear_hidden := await _capture_host_hidden(host, viewport, output_dir, "08_clear_host_hidden")
	if clear == null or clear_hidden == null:
		_fail("clear captures failed", old_max_fps)
		return
	_pixels["clear_face"] = _count_changed(clear, clear_hidden, face)
	_pixels["clear_aura"] = _count_changed(clear, clear_hidden, wide) - _count_changed(clear, clear_hidden, card_edge)
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 3
		or int(route_status.get("battle_scene_input_event_count", 0)) < 4
		or str(route_status.get("success_fx_source", "")) != FORGE_SOURCE
		or str(route_status.get("success_fx_parent_name", "")) != str(fixture.owner.name)
	):
		_fail("production route did not reach the card forge host", old_max_fps)
		return
	fixture.dispose()
	viewport.queue_free()
	await process_frame
	var failure := _judge()
	if not failure.is_empty():
		_fail(failure, old_max_fps)
		return
	# --- art acceptance at the base game window, embers included ---
	var art_viewport := _new_viewport(ART_VIEW_SIZE)
	var art_fixture := UpgradeFixture.new()
	if not art_fixture.build(art_viewport, Vector2(ART_VIEW_SIZE)) or not _start_presentation(art_fixture):
		_fail("2020x1246 art-acceptance fixture could not start", old_max_fps)
		return
	await _settle_activation_tween(art_fixture)
	art_fixture.reward_state.update(0.73)
	if await _capture(art_fixture, art_viewport, output_dir, "09_art_2020x1246_blaze", "wreath", "fps_cap", "blaze", ART_VIEW_SIZE) == null:
		_fail("2020x1246 blaze capture failed", old_max_fps)
		return
	art_fixture.reward_state.update(0.16)
	if await _capture(art_fixture, art_viewport, output_dir, "10_art_2020x1246_flash", "burst", "fps_cap", "flash", ART_VIEW_SIZE) == null:
		_fail("2020x1246 flash capture failed", old_max_fps)
		return
	art_fixture.reward_state.update(0.14)
	if await _capture(art_fixture, art_viewport, output_dir, "11_art_2020x1246_reveal", "burst", "fps_cap", "reveal", ART_VIEW_SIZE) == null:
		_fail("2020x1246 reveal capture failed", old_max_fps)
		return
	art_fixture.reward_state.update(0.42)
	if await _capture(art_fixture, art_viewport, output_dir, "12_art_2020x1246_hold", "burst", "fps_cap", "aura", ART_VIEW_SIZE) == null:
		_fail("2020x1246 hold capture failed", old_max_fps)
		return
	art_fixture.dispose()
	art_viewport.queue_free()
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	await process_frame
	print("feedback13_v4_upgrade_success_flame_visual_qa: captures=%d" % _captures)
	print("feedback13_v4_upgrade_success_flame_visual_qa: production_drawer=true production_input=true")
	print("feedback13_v4_upgrade_success_flame_visual_qa: static_hud_captures=%d high_refresh_captures=%d" % [
		_static_captures,
		_high_refresh_captures,
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: card_forge=screen_read source=%s" % FORGE_SOURCE)
	print((
		"feedback13_v4_upgrade_success_flame_visual_qa: forge_pixels rest=%d fuse_border=%d fuse_face=%d"
		+ " blaze_face=%d blaze_blowout_permille=%d same_frame=%d frame_step=%d"
		+ " swap_white_permille=%d hold_face=%d hold_aura=%d hold_rank_vermilion=%d"
		+ " rest_rank_vermilion=%d clear_face=%d clear_aura=%d"
	) % [
		int(_pixels["rest"]),
		int(_pixels["fuse_border"]),
		int(_pixels["fuse_face"]),
		int(_pixels["blaze_face"]),
		int(_pixels["blaze_blowout_permille"]),
		int(_pixels["same_frame"]),
		int(_pixels["frame_step"]),
		int(_pixels["swap_white_permille"]),
		int(_pixels["hold_face"]),
		int(_pixels["hold_aura"]),
		int(_pixels["hold_rank_vermilion"]),
		int(_pixels["rest_rank_vermilion"]),
		int(_pixels["clear_face"]),
		int(_pixels["clear_aura"]),
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: map_preview_pixels open_vs_hidden=%d closed_vs_before=%d closed_vs_hidden=%d" % [
		_map_preview_pixels[0],
		_map_preview_pixels[1],
		_map_preview_pixels[2],
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: ok")
	quit(0)


func _judge() -> String:
	if int(_pixels["rest"]) > REST_MAX_PX:
		return "rest gate: the forge at rest changed %d px (max %d)" % [int(_pixels["rest"]), REST_MAX_PX]
	if int(_pixels["fuse_border"]) < FUSE_BORDER_MIN_PX or int(_pixels["fuse_face"]) > FUSE_FACE_MAX_PX:
		return "fuse gate: border %d px (min %d), face %d px (max %d)" % [
			int(_pixels["fuse_border"]), FUSE_BORDER_MIN_PX, int(_pixels["fuse_face"]), FUSE_FACE_MAX_PX,
		]
	if int(_pixels["blaze_face"]) < BLAZE_FACE_MIN_PX or int(_pixels["blaze_blowout_permille"]) > BLAZE_BLOWOUT_MAX_PERMILLE:
		return "blaze gate: face %d px (min %d), blow-out %d permille (max %d)" % [
			int(_pixels["blaze_face"]), BLAZE_FACE_MIN_PX,
			int(_pixels["blaze_blowout_permille"]), BLAZE_BLOWOUT_MAX_PERMILLE,
		]
	if int(_pixels["same_frame"]) > SAME_FRAME_MAX_PX or int(_pixels["frame_step"]) < FRAME_STEP_MIN_PX:
		return "motion gate: same frame %d px (max %d), 1/24 s step %d px (min %d)" % [
			int(_pixels["same_frame"]), SAME_FRAME_MAX_PX, int(_pixels["frame_step"]), FRAME_STEP_MIN_PX,
		]
	if (
		_map_preview_pixels[0] > SAME_FRAME_MAX_PX
		or _map_preview_pixels[1] > SAME_FRAME_MAX_PX
		or _map_preview_pixels[2] < FRAME_STEP_MIN_PX
	):
		return "map preview gate: open %d px vs hidden (max %d), closed %d px vs before (max %d), closed %d px vs hidden (min %d)" % [
			_map_preview_pixels[0], SAME_FRAME_MAX_PX,
			_map_preview_pixels[1], SAME_FRAME_MAX_PX,
			_map_preview_pixels[2], FRAME_STEP_MIN_PX,
		]
	if int(_pixels["swap_white_permille"]) < SWAP_WHITE_MIN_PERMILLE:
		return "swap gate: only %d permille of the card is white on the swap tick (min %d)" % [
			int(_pixels["swap_white_permille"]), SWAP_WHITE_MIN_PERMILLE,
		]
	if int(_pixels["hold_face"]) > HOLD_FACE_MAX_PX or int(_pixels["hold_aura"]) < HOLD_AURA_MIN_PX:
		return "hold gate: face %d px (max %d), aura %d px on the board (min %d)" % [
			int(_pixels["hold_face"]), HOLD_FACE_MAX_PX,
			int(_pixels["hold_aura"]), HOLD_AURA_MIN_PX,
		]
	if (
		int(_pixels["hold_rank_vermilion"]) < HOLD_RANK_VERMILION_MIN_PX
		or int(_pixels["rest_rank_vermilion"]) > REST_RANK_VERMILION_MAX_PX
	):
		return "rank gate: %d vermilion px on the held rank line (min %d), %d before the upgrade (max %d)" % [
			int(_pixels["hold_rank_vermilion"]), HOLD_RANK_VERMILION_MIN_PX,
			int(_pixels["rest_rank_vermilion"]), REST_RANK_VERMILION_MAX_PX,
		]
	if int(_pixels["clear_face"]) > CLEAR_FACE_MAX_PX or int(_pixels["clear_aura"]) > CLEAR_AURA_MAX_PX:
		return "clear gate: %d px of effect left on the new card face (max %d), %d px of aura on the board (max %d)" % [
			int(_pixels["clear_face"]), CLEAR_FACE_MAX_PX,
			int(_pixels["clear_aura"]), CLEAR_AURA_MAX_PX,
		]
	return ""


func _new_viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	return viewport


func _start_presentation(fixture: Object) -> bool:
	if not fixture.open_upgrade_via_production_input():
		return false
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	return bool(_success(fixture).get("active", false))


# The activation tween runs on wall time once the host enters the tree; let it
# finish so every capture sees the forge at full intensity.
func _settle_activation_tween(fixture: Object) -> void:
	fixture.owner.queue_redraw()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TWEEN_SETTLE_MSEC:
		await process_frame


func _success(fixture: Object) -> Dictionary:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	return success_value as Dictionary if success_value is Dictionary else {}


func _elapsed(fixture: Object) -> float:
	return float(_success(fixture).get("elapsed", 0.0))


func _host(fixture: Object) -> Node2D:
	var value: Variant = fixture.renderer_proxy.renderer.get("_tower_reward_upgrade_success_fx_host")
	return value as Node2D if value is Node2D else null


func _target_rect(fixture: Object) -> Rect2:
	var rect_value: Variant = _success(fixture).get("target_rect", Rect2())
	return rect_value as Rect2 if rect_value is Rect2 else Rect2()


func _set_particles_visible(host: Node2D, shown: bool) -> void:
	for node_name in PARTICLE_NODE_NAMES:
		var particles := host.get_node_or_null(str(node_name)) as CanvasItem
		if particles != null:
			particles.visible = shown


func _capture(
	fixture: Object,
	viewport: SubViewport,
	output_dir: String,
	name: String,
	expected_cut: String,
	expected_lod: String,
	expected_layer: String,
	expected_size: Vector2i = VIEW_SIZE
) -> Image:
	var success := _success(fixture)
	if (
		str(success.get("cut", "")) != expected_cut
		or str(success.get("texture_piece_source", "")) != FORGE_SOURCE
	):
		return null
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	)
	var roles: Array = status.get("visible_piece_roles", []) as Array
	if (
		str(status.get("cut", "")) != expected_cut
		or str(status.get("lod_reason", "")) != expected_lod
		or not bool(status.get("visible", false))
		or not bool(status.get("inside_tree", false))
		or str(status.get("texture_piece_source", "")) != FORGE_SOURCE
		or not roles.has("card_forge")
		or not roles.has(expected_layer)
	):
		return null
	var image := await _grab(viewport, output_dir, name, false, expected_size)
	if image == null:
		return null
	if expected_lod == "high_refresh":
		_high_refresh_captures += 1
	else:
		_static_captures += 1
	print("feedback13_v4_capture: %s cut=%s lod=%s elapsed=%.3f layers=%s" % [
		output_dir.path_join("%s.png" % name),
		expected_cut,
		expected_lod,
		float(status.get("elapsed", -1.0)),
		",".join(PackedStringArray(roles)),
	])
	return image


func _grab_after_redraw(fixture: Object, viewport: SubViewport, output_dir: String, name: String) -> Image:
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	return await _grab(viewport, output_dir, name, false)


# Hides the host WITHOUT a redraw (a redraw would re-sync and show it again).
func _capture_host_hidden(host: Node2D, viewport: SubViewport, output_dir: String, name: String) -> Image:
	host.visible = false
	var image := await _grab(viewport, output_dir, name, true)
	host.visible = true
	return image


func _grab(
	viewport: SubViewport,
	output_dir: String,
	name: String,
	settle: bool,
	expected_size: Vector2i = VIEW_SIZE
) -> Image:
	if settle:
		for _frame_index in range(3):
			await process_frame
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != expected_size:
		return null
	image.convert(Image.FORMAT_RGBA8)
	if image.save_png(output_dir.path_join("%s.png" % name)) != OK:
		return null
	_captures += 1
	return image


func _count_changed(a: Image, b: Image, region: Rect2) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1 << 30
	var count := 0
	var bounds := Rect2i(Vector2i(region.position.floor()), Vector2i(region.size.ceil())).intersection(
		Rect2i(Vector2i.ZERO, a.get_size())
	)
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if _changed(a.get_pixel(x, y), b.get_pixel(x, y)):
				count += 1
	return count


func _changed(c1: Color, c2: Color) -> bool:
	return absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > CHANGE_EPS


func _white_permille(image: Image, region: Rect2, luma_min: float) -> int:
	if image == null:
		return 0
	var bounds := Rect2i(Vector2i(region.position.floor()), Vector2i(region.size.ceil())).intersection(
		Rect2i(Vector2i.ZERO, image.get_size())
	)
	var total := 0
	var white := 0
	for y in range(bounds.position.y, bounds.end.y, 2):
		for x in range(bounds.position.x, bounds.end.x, 2):
			var c := image.get_pixel(x, y)
			total += 1
			if c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722 >= luma_min:
				white += 1
	return int(round(1000.0 * float(white) / float(maxi(total, 1))))


# The card's rank line under its nameplate (the upgrade renderer's rank_y).
func _rank_band(card: Rect2) -> Rect2:
	var nameplate_h := clampf(card.size.y * ChoiceCards.CARD_NAMEPLATE_HEIGHT_RATIO, 27.0, 38.0)
	var rank_y := (
		card.position.y
		+ card.size.y * ChoiceCards.CARD_NAMEPLATE_TOP_RATIO
		+ nameplate_h
		+ maxf(14.0, card.size.y * 0.045)
	)
	return Rect2(card.position.x, rank_y - 16.0, card.size.x, 32.0)


# Seal-vermilion ink (the new rank), which no other mark on the rank line uses.
func _vermilion_px(image: Image, region: Rect2) -> int:
	if image == null:
		return 0
	var bounds := Rect2i(Vector2i(region.position.floor()), Vector2i(region.size.ceil())).intersection(
		Rect2i(Vector2i.ZERO, image.get_size())
	)
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var c := image.get_pixel(x, y)
			if c.r > 0.45 and c.r - c.g > 0.3 and c.r - c.b > 0.3:
				count += 1
	return count


func _fail(message: String, old_max_fps: int) -> void:
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	push_error(message)
	quit(1)
