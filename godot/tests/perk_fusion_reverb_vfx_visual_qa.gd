extends SceneTree

# 상승무공 「잔향」 비헤드리스 픽셀 씰(배치 CG). 실창 Vulkan 에서 실제 호스트를
# 실제 상태·실제 드로어 매핑으로 돌려 네 장을 찍고 픽셀로 판정한다:
#   - 발동 순간: 패들 주변 코어 발광 델타 > 임계(강한 임계 픽셀 카운트)
#   - 이동 중 잔상: 잔상 판이 패들 뒤로 남긴 빛 > 0
#   - 정지 중 상시 층: 플래시가 끝난 뒤에도 음파 층 델타 > 0
#   - 만료 틱 직후: 델타 == 0 (동시 소멸)
#   - 플레이필드 밖(레터박스) 델타 == 0 (GRT-045), 클립을 끄면 누출 > 0 (역방향)
#   - 호스트를 끊으면 코어 발광이 임계 아래로 떨어진다 (역방향: 씰이 공허하지 않다)
# 실행: tools/run_perk_fusion_reverb_vfx_visual_qa.ps1 (--windowed --resolution 960x750).

const PerkFusionReverbVfxState := preload("res://scripts/characters/perk_fusion_reverb_vfx_state.gd")
const ReverbFxHost := preload("res://scripts/characters/perk_fusion_reverb_fx_host.gd")
const BattlePlayfieldSceneDrawer := preload("res://scripts/core/battle_playfield_scene_drawer.gd")

const VIEW_SIZE := Vector2i(960, 750)
const GAME_OFFSET := Vector2(100.0, 0.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const CAPTURE_DIR := "res://.tmp/"
const CAPTURE_ACTIVATION := CAPTURE_DIR + "perk_fusion_reverb_vfx_visual_qa_activation.png"
const CAPTURE_ECHOES := CAPTURE_DIR + "perk_fusion_reverb_vfx_visual_qa_echoes.png"
const CAPTURE_STEADY := CAPTURE_DIR + "perk_fusion_reverb_vfx_visual_qa_steady.png"
const CAPTURE_EXPIRY := CAPTURE_DIR + "perk_fusion_reverb_vfx_visual_qa_expiry.png"
const CAPTURE_SHEET := CAPTURE_DIR + "perk_fusion_reverb_vfx_visual_qa_sheet.png"
const PLAYER_PREVIEW_PATH := "res://assets/sprites/smasher_current_idle.png"

const CORE_RADIUS := 140.0
const CORE_STRONG_THRESHOLD := 0.35
const CORE_MIN_PIXELS := 900
const ECHO_MIN_PIXELS := 300
const STEADY_MIN_PIXELS := 120
const OUTSIDE_MAX_PIXELS := 0


class OwnerFixture:
	extends RefCounted
	var player_pos := Vector2(0.0, 676.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0


class Backdrop:
	extends Node2D
	var owner_fixture: OwnerFixture = null
	var player_texture: Texture2D = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.010, 0.018, 0.038), true)
		# 레터박스(플레이필드 밖)는 더 어둡게 채워 누출을 픽셀로 잡는다.
		draw_rect(Rect2(Vector2.ZERO, Vector2(GAME_OFFSET.x, float(VIEW_SIZE.y))), Color(0.0, 0.0, 0.0), true)
		draw_rect(
			Rect2(Vector2(GAME_OFFSET.x + GAME_SIZE.x, 0.0), Vector2(float(VIEW_SIZE.x) - GAME_OFFSET.x - GAME_SIZE.x, float(VIEW_SIZE.y))),
			Color(0.0, 0.0, 0.0),
			true
		)
		for x in range(0, int(GAME_SIZE.x) + 1, 40):
			draw_rect(Rect2(GAME_OFFSET + Vector2(float(x), 0.0), Vector2(1.0, GAME_SIZE.y)), Color(0.17, 0.28, 0.42, 0.10), true)
		for y in range(30, int(GAME_SIZE.y), 40):
			draw_rect(Rect2(GAME_OFFSET + Vector2(0.0, float(y)), Vector2(GAME_SIZE.x, 1.0)), Color(0.17, 0.28, 0.42, 0.08), true)
		if owner_fixture == null:
			return
		var player_size := Vector2(owner_fixture.player_paddle_width, owner_fixture.player_paddle_height)
		var player_rect := Rect2(GAME_OFFSET + owner_fixture.player_pos, player_size)
		if player_texture != null:
			var texture_size := player_texture.get_size()
			draw_texture_rect(
				player_texture,
				Rect2(
					Vector2(player_rect.get_center().x - texture_size.x * 0.5, player_rect.end.y - texture_size.y + 6.0),
					texture_size
				),
				false
			)
		else:
			draw_rect(player_rect, Color(0.14, 0.20, 0.34, 1.0), true)


class FallbackProbe:
	extends Node2D
	var state: Object = null

	func _draw() -> void:
		if state != null:
			draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE)
			state.draw(self, Vector2.ZERO)


var _viewport: SubViewport = null
var _backdrop: Backdrop = null
var _host: Control = null
var _state: Object = null
var _owner: OwnerFixture = null
var _draw_context: Dictionary = {
	"game_offset": GAME_OFFSET,
	"game_size": GAME_SIZE,
	"render_scale": 1.0,
	"pillar_hud_static_lod": false,
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("perk_fusion_reverb_vfx_visual_qa: capture skipped under headless display server")
		print("perk_fusion_reverb_vfx_visual_qa: ok")
		quit(0)
		return

	ReverbFxHost.prewarm_assets()
	_owner = OwnerFixture.new()
	_state = PerkFusionReverbVfxState.new()
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	get_root().add_child(_viewport)
	_backdrop = Backdrop.new()
	_backdrop.owner_fixture = _owner
	_backdrop.player_texture = load(PLAYER_PREVIEW_PATH) if ResourceLoader.exists(PLAYER_PREVIEW_PATH) else null
	_viewport.add_child(_backdrop)
	_host = ReverbFxHost.new()
	_viewport.add_child(_host)
	_host.prewarm_node_pipeline()
	_state.bind_fx_host(_host)
	if str(_state.get_visual_route()) != "modular_host":
		_fail("the captured reverb must draw through the modular host route")
		return

	# 기준선: 호스트가 한 번도 켜지지 않은 프레임.
	_sync()
	var baseline := await _capture()
	if not _captured(baseline):
		return

	# 1) 발동 순간: 패들이 왼쪽 벽에 붙어 있어 음파·잔상이 레터박스로 새려 한다.
	_state.trigger()
	_state.advance(1.0 / 60.0, _owner, true, 3.0)
	_sync()
	var activation := await _capture()
	if not _captured(activation):
		return
	var core_pixels := _count_strong_changed_in_radius(baseline, activation, _player_screen_center(), CORE_RADIUS, CORE_STRONG_THRESHOLD)
	if activation.save_png(CAPTURE_ACTIVATION) != OK:
		_fail("failed to save the activation capture")
		return
	# 파문이 벽 밖까지 퍼진 시점(플래시 1/3 지점)에서 레터박스 누출을 잰다. 발동
	# 첫 프레임은 파문이 아직 작아 클립 단언이 공허하다.
	_state.advance(0.14, _owner, true, 2.85)
	_sync()
	var activation_late := await _capture()
	if not _captured(activation_late):
		return
	var outside_activation := _count_changed_outside_playfield(baseline, activation_late)

	# 2) 이동 중 잔상: 오른쪽으로 달려 잔상 6장이 뒤에 남는다. 패들이 움직였으므로
	# 호스트만 숨긴 같은 프레임을 이 단계의 기준선으로 다시 찍는다.
	for _step in range(7):
		_owner.player_pos.x += 44.0
		_state.advance(0.072, _owner, true, 2.5)
		_sync()
		await _settle(1)
	var echo_base := await _hidden_baseline()
	var echoes := await _capture()
	if not _captured(echo_base) or not _captured(echoes):
		return
	var echo_pixels := _count_changed_in_band(echo_base, echoes, int(GAME_OFFSET.x), int(_player_screen_center().x) - 60)
	var outside_echoes := _count_changed_outside_playfield(echo_base, echoes)
	if echoes.save_png(CAPTURE_ECHOES) != OK:
		_fail("failed to save the echo capture")
		return

	# 3) 정지 중 상시 층: 플래시(0.46초)가 끝나고 잔상도 다 죽은 뒤 음파 층만 남는다.
	for _step in range(12):
		_state.advance(0.1, _owner, true, 1.3)
		_sync()
		await _settle(1)
	var steady_base := await _hidden_baseline()
	var steady := await _capture()
	if not _captured(steady_base) or not _captured(steady):
		return
	var steady_pixels := _count_changed_in_radius(steady_base, steady, _player_screen_center(), CORE_RADIUS + 60.0, 0.06)
	var steady_snapshot: Dictionary = _state.get_snapshot()
	if steady.save_png(CAPTURE_STEADY) != OK:
		_fail("failed to save the steady capture")
		return

	# 4) 만료 틱 직후: 같은 틱에 호스트가 꺼져 델타 0. 기준선은 만료 직전 프레임에서
	# 호스트만 숨긴 것이라, 리셋이 겹을 못 끄면 그 겹이 그대로 델타로 잡힌다.
	var expiry_base := await _hidden_baseline()
	_state.advance(0.02, _owner, false)
	_sync()
	var expiry := await _capture()
	if not _captured(expiry_base) or not _captured(expiry):
		return
	var expiry_pixels := _count_changed_pixels(expiry_base, expiry)
	if expiry.save_png(CAPTURE_EXPIRY) != OK:
		_fail("failed to save the expiry capture")
		return

	# 역방향 1: 클립을 끄면 같은 시점(플래시 1/3 지점)에 레터박스로 샌다.
	_owner.player_pos.x = 0.0
	_host.set_clip_enabled_for_tests(false)
	_state.trigger()
	_state.advance(1.0 / 60.0, _owner, true, 3.0)
	_sync()
	await _settle(1)
	_state.advance(0.14, _owner, true, 2.85)
	_sync()
	var unclipped := await _capture()
	if not _captured(unclipped):
		return
	var outside_unclipped := _count_changed_outside_playfield(baseline, unclipped)
	_host.set_clip_enabled_for_tests(true)
	_state.advance(0.02, _owner, false)
	_sync()

	# 역방향 2: 호스트를 끊으면 폴백 판만 남아 코어 발광이 임계 아래다.
	_state.bind_fx_host(null)
	var fallback_probe := FallbackProbe.new()
	fallback_probe.state = _state
	_viewport.add_child(fallback_probe)
	_state.trigger()
	_state.advance(1.0 / 60.0, _owner, true, 3.0)
	fallback_probe.queue_redraw()
	var hostless := await _capture()
	if not _captured(hostless):
		return
	var hostless_core := _count_strong_changed_in_radius(baseline, hostless, _player_screen_center(), CORE_RADIUS, CORE_STRONG_THRESHOLD)
	_state.advance(0.02, _owner, false)
	fallback_probe.queue_free()

	print("perk_fusion_reverb_vfx_visual_qa: core=%d echo=%d steady=%d expiry=%d outside(act/echo)=%d/%d unclipped_leak=%d hostless_core=%d flash_left=%.2f echoes_at_steady=%d" % [
		core_pixels,
		echo_pixels,
		steady_pixels,
		expiry_pixels,
		outside_activation,
		outside_echoes,
		outside_unclipped,
		hostless_core,
		float(steady_snapshot.get("reverb_vfx_activation_flash_remaining_sec", -1.0)),
		int(steady_snapshot.get("reverb_vfx_echo_count", -1)),
	])
	if core_pixels < CORE_MIN_PIXELS:
		_fail("activation must light a bright core around the paddle (%d strong pixels < %d)" % [core_pixels, CORE_MIN_PIXELS])
		return
	if echo_pixels < ECHO_MIN_PIXELS:
		_fail("running right must leave lit echo plates behind the paddle (%d pixels < %d)" % [echo_pixels, ECHO_MIN_PIXELS])
		return
	if float(steady_snapshot.get("reverb_vfx_activation_flash_remaining_sec", 1.0)) > 0.0 or int(steady_snapshot.get("reverb_vfx_echo_count", 1)) != 0:
		_fail("the steady capture must be taken after the flash and every echo expired")
		return
	if steady_pixels < STEADY_MIN_PIXELS:
		_fail("the sustained sound-wave layer must stay readable while standing still (%d pixels < %d)" % [steady_pixels, STEADY_MIN_PIXELS])
		return
	if expiry_pixels != 0:
		_fail("the expiry tick must extinguish every layer on the same frame (%d pixels remain)" % expiry_pixels)
		return
	if outside_activation > OUTSIDE_MAX_PIXELS or outside_echoes > OUTSIDE_MAX_PIXELS:
		_fail("reverb must not leak into the letterbox outside the playfield (%d/%d pixels)" % [outside_activation, outside_echoes])
		return
	if outside_unclipped <= 0:
		_fail("reverse leg: disabling the clip should leak into the letterbox, so the clip assertion is vacuous (%d pixels)" % outside_unclipped)
		return
	if hostless_core >= CORE_MIN_PIXELS:
		_fail("reverse leg: without the host the fallback plate must stay below the core threshold (%d pixels)" % hostless_core)
		return

	var sheet := Image.create(VIEW_SIZE.x * 2, VIEW_SIZE.y * 2, false, baseline.get_format())
	var full_rect := Rect2i(Vector2i.ZERO, VIEW_SIZE)
	sheet.blit_rect(activation, full_rect, Vector2i.ZERO)
	sheet.blit_rect(echoes, full_rect, Vector2i(VIEW_SIZE.x, 0))
	sheet.blit_rect(steady, full_rect, Vector2i(0, VIEW_SIZE.y))
	sheet.blit_rect(expiry, full_rect, Vector2i(VIEW_SIZE.x, VIEW_SIZE.y))
	if sheet.save_png(CAPTURE_SHEET) != OK:
		_fail("failed to save the reverb state sheet")
		return
	_host.queue_free()
	_backdrop.queue_free()
	_viewport.queue_free()
	await process_frame
	print("perk_fusion_reverb_vfx_visual_qa: ok")
	for path: String in [CAPTURE_ACTIVATION, CAPTURE_ECHOES, CAPTURE_STEADY, CAPTURE_EXPIRY, CAPTURE_SHEET]:
		print(ProjectSettings.globalize_path(path))
	quit(0)


func _sync() -> void:
	var snapshot: Dictionary = _state.get_fx_snapshot()
	_host.sync_state(
		BattlePlayfieldSceneDrawer.build_reverb_screen_state(snapshot, _draw_context, Vector2.ZERO),
		bool(snapshot.get("active", false))
	)
	_backdrop.queue_redraw()


func _settle(frames: int) -> void:
	for _frame in range(frames):
		await process_frame


func _capture() -> Image:
	_backdrop.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("reverb visual QA should render a non-empty image")
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	return image


# 같은 프레임에서 호스트만 숨긴 기준선. 패들이 움직인 뒤의 단계는 이 기준선과
# 비교해야 호스트가 더한 빛만 델타로 남는다.
func _hidden_baseline() -> Image:
	_host.visible = false
	var image := await _capture()
	_host.visible = true
	return image


func _captured(image: Image) -> bool:
	return image != null and image.get_width() == VIEW_SIZE.x and image.get_height() == VIEW_SIZE.y


func _player_screen_center() -> Vector2:
	return GAME_OFFSET + _owner.player_pos + Vector2(_owner.player_paddle_width, _owner.player_paddle_height) * 0.5


func _count_changed_pixels(first: Image, second: Image) -> int:
	var changed := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			if _delta(first, second, x, y) > 0.06:
				changed += 1
	return changed


func _count_changed_in_radius(first: Image, second: Image, center: Vector2, radius: float, threshold: float) -> int:
	var changed := 0
	var min_x := maxi(0, int(center.x - radius))
	var max_x := mini(VIEW_SIZE.x, int(center.x + radius) + 1)
	var min_y := maxi(0, int(center.y - radius))
	var max_y := mini(VIEW_SIZE.y, int(center.y + radius) + 1)
	for y in range(min_y, max_y):
		for x in range(min_x, max_x):
			if Vector2(float(x), float(y)).distance_to(center) > radius:
				continue
			if _delta(first, second, x, y) > threshold:
				changed += 1
	return changed


func _count_strong_changed_in_radius(first: Image, second: Image, center: Vector2, radius: float, threshold: float) -> int:
	return _count_changed_in_radius(first, second, center, radius, threshold)


func _count_changed_in_band(first: Image, second: Image, x_min: int, x_max: int) -> int:
	var changed := 0
	for y in range(VIEW_SIZE.y):
		for x in range(maxi(0, x_min), mini(VIEW_SIZE.x, x_max)):
			if _delta(first, second, x, y) > 0.12:
				changed += 1
	return changed


func _count_changed_outside_playfield(first: Image, second: Image) -> int:
	var changed := 0
	var right_start := int(GAME_OFFSET.x + GAME_SIZE.x)
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			if x >= int(GAME_OFFSET.x) and x < right_start:
				continue
			if _delta(first, second, x, y) > 0.02:
				changed += 1
	return changed


func _delta(first: Image, second: Image, x: int, y: int) -> float:
	var a := first.get_pixel(x, y)
	var b := second.get_pixel(x, y)
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
