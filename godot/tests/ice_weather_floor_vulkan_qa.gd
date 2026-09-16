extends SceneTree

# 빙결(ice) 날씨 바닥 빙하 연출 실창 Vulkan QA(실플레이 9차, 2026-09-16).
# 제품 부트(한미량, 1층) → 날씨 없음 캡처 → debug_force_weather_event("ice") → 몇 프레임 update 로 반짝임 스폰 →
# 캡처 2장(광택 띠 위상 다른 두 시점). 판정: 빙결 캡처가 무날씨보다 바닥 띠(하단 96px)에서 밝고 푸르며,
# 필드 밖(레터박스)은 변하지 않는다. 캡처는 content_scale DISABLED(제품 스트레치 공허 GREEN 방지).

const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const OUTPUT := "res://../docs/qa/ice_weather_floor_20260916/"
const WINDOW := Vector2i(760, 750)

var battle: Node
var registry: Object
var weather: Object
var _wide := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_wide = "--ice-wide" in OS.get_cmdline_user_args()
	var window_size: Vector2i = Vector2i(1334, 750) if _wide else WINDOW
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = window_size
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "ufo_player", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_boot_warmup_finished") and battle._is_boot_warmup_finished() and battle._is_battle_initialized() and battle._is_mobile_touch_scene_ready():
			break
		await process_frame
	if battle == null or not battle._is_boot_warmup_finished():
		_fail("production boot did not finish")
		return
	print("ICE-QA production boot ready")
	battle.set_process(false)
	battle.set_physics_process(false)
	registry = battle.get("gameplay_modules")
	registry.get_instance("round_flow_state").pause_serve_for_intro()
	weather = registry.get_instance("weather_event_state")
	battle.set("player_pos", Vector2(300.0, 700.0))
	battle.set("ball_active", true)
	battle.set("ball_pos", Vector2(500.0, 300.0))
	battle.set("ball_vel", Vector2.ZERO)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_root().content_scale_size = Vector2i.ZERO
	get_root().size = window_size
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var suffix := "_wide" if _wide else ""
	var before: Image = await _capture("00_no_weather" + suffix)
	if before == null:
		return
	var result: Dictionary = weather.debug_force_weather_event("ice", battle, registry)
	if not bool(result.get("started", false)):
		_fail("ice weather did not start: %s" % str(result))
		return
	for frame in range(40):
		weather.update(battle, registry, 1.0 / 60.0)
	var ice_a: Image = await _capture("01_ice_floor" + suffix)
	if ice_a == null:
		return
	for frame in range(90):
		weather.update(battle, registry, 1.0 / 60.0)
		await process_frame
	var ice_b: Image = await _capture("02_ice_floor_later" + suffix)
	if ice_b == null:
		return
	# 화면 위 플레이필드 사각형 = 제품 뷰 레이아웃(game_offset/game_size). 창 바닥이 아니라 필드 바닥을 잰다.
	var context: Dictionary = weather.get_weather_context()
	var layout: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(window_size), float(context.get("width", 760.0)), 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var size: Vector2 = layout.get("game_size", Vector2(window_size))
	var scale: float = float(layout.get("render_scale", 1.0))
	var field_left: int = int(offset.x)
	var field_top: int = int(offset.y)
	var field_width: int = int(size.x)
	var field_height: int = int(size.y)
	var band: int = maxi(8, int(float(WeatherEventRenderer.ICE_RINK_HEIGHT) * scale))
	print("ICE-QA field rect=%s scale=%.3f band=%d" % [Rect2(offset, size), scale, band])
	var floor_before := _mean_region(before, field_left, field_top + field_height - band, field_width, band)
	var floor_ice := _mean_region(ice_a, field_left, field_top + field_height - band, field_width, band)
	var mid_before := _mean_region(before, field_left, field_top + field_height / 2 - 48, field_width, 96)
	var mid_ice := _mean_region(ice_a, field_left, field_top + field_height / 2 - 48, field_width, 96)
	print("ICE-QA floor before=%s ice=%s | mid before=%s ice=%s | sheen delta=%.4f" % [floor_before, floor_ice, mid_before, mid_ice, _mean_delta(ice_a, ice_b)])
	var ok := true
	if not (floor_ice.get_luminance() > floor_before.get_luminance() + 0.05):
		push_error("ICE-QA floor band is not brighter under ice (%.3f vs %.3f)" % [floor_ice.get_luminance(), floor_before.get_luminance()])
		ok = false
	if not (floor_ice.b > floor_before.b + 0.04 and floor_ice.b >= floor_ice.r):
		push_error("ICE-QA floor band is not colder/bluer under ice")
		ok = false
	# 실플레이 12차(2026-09-17): 필드 가운데는 얼음이 덮지 않는다(옛 전체 빙하판 폐기). 반짝임 입자도 띠 안에만.
	if absf(mid_ice.get_luminance() - mid_before.get_luminance()) > 0.012:
		push_error("ICE-QA mid field must stay untouched by the ice bands (%.3f vs %.3f)" % [mid_ice.get_luminance(), mid_before.get_luminance()])
		ok = false
	var ceiling_before := _mean_region(before, field_left, field_top, field_width, band)
	var ceiling_ice := _mean_region(ice_a, field_left, field_top, field_width, band)
	if not (ceiling_ice.get_luminance() > ceiling_before.get_luminance() + 0.03 and ceiling_ice.b > ceiling_before.b + 0.02):
		push_error("ICE-QA boss-side ceiling band is not frosted (%.3f vs %.3f)" % [ceiling_ice.get_luminance(), ceiling_before.get_luminance()])
		ok = false
	if field_top >= 8:
		var margin_before := _mean_region(before, field_left, 0, field_width, field_top - 4)
		var margin_ice := _mean_region(ice_a, field_left, 0, field_width, field_top - 4)
		if absf(margin_ice.get_luminance() - margin_before.get_luminance()) > 0.01:
			push_error("ICE-QA letterbox outside the field changed under ice")
			ok = false
	if not ok:
		quit(1)
		return
	print("ice_weather_floor_vulkan_qa: ok captures=3%s" % ("wide" if _wide else ""))
	quit(0)


func _mean_region(image: Image, x0: int, y0: int, w: int, h: int) -> Color:
	var sum := Color(0.0, 0.0, 0.0, 0.0)
	var count := 0
	for y in range(y0, mini(image.get_height(), y0 + h), 3):
		for x in range(x0, mini(image.get_width(), x0 + w), 3):
			sum += image.get_pixel(x, y)
			count += 1
	return sum / float(maxi(1, count))


func _mean_delta(a: Image, b: Image) -> float:
	var total := 0.0
	var count := 0
	for y in range(0, a.get_height(), 6):
		for x in range(0, a.get_width(), 6):
			var pa: Color = a.get_pixel(x, y)
			var pb: Color = b.get_pixel(x, y)
			total += absf(pa.r - pb.r) + absf(pa.g - pb.g) + absf(pa.b - pb.b)
			count += 1
	return total / float(maxi(1, count))


func _capture(label: String) -> Image:
	battle.request_battle_redraw()
	battle._flush_battle_redraw_request()
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := get_root().get_texture().get_image()
	var expected: Vector2i = Vector2i(1334, 750) if _wide else WINDOW
	if capture.get_size() != expected or capture.save_png(OUTPUT + label + ".png") != OK:
		_fail("capture size/save failed: " + label)
		return null
	print("ICE-QA captured %s" % label)
	return capture


func _fail(message: String) -> void:
	push_error("ICE-QA " + message)
	quit(1)
