extends SceneTree

# 실플레이 12차(2026-09-18, 4K 16:9 프레임 레이아웃): 전장 좌표계의 전면 덮개가 전장 750 만 덮어 상단 바 밑 여백·하단 띠
# (바닥 가장자리 rows 거울)가 밝은 가로줄로 남았다. 전광판 그림자(scoreboard_overlay_letterbox_band_smoke)에 이어
#   1) 서브 대기 배너·라운드 재시작 안내의 어둡기(serve_wait_indicator_renderer),
#   2) 공 생성 연출의 균일 플래시(stage_ball_spawn_intro_fx_host: 클립 밖 덮개 층),
#   3) 3층 쿠로미 각성 어둡기(stage3_actor_renderer)
#   4) 전장 크기만 받던 덮개 4곳: 바이퍼 환영각 정지 어둡기(viper_skill_kick_effect_renderer), 바알 장화 시네마틱 틴트
#      (baal_boots_effect_renderer), 루미온 낙뢰·잔나비 포효 화면 플래시(lingpet_solar_bolt/wild_roar_renderer) — 호출자가
#      전장 단위 띠(letterbox_band)를 넘기고 WideFloor.cover_rect_for_band 로 덮는다
# 가 풀블리드 세로 띠까지 덮는지, 760 레거시·띠 0 컨텍스트는 종전 전장 사각형인지 봉인한다. 좌우 띠(액자 기둥)는 덮지 않는다.
const View := preload("res://scripts/core/battle_view_layout.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const SpawnHost := preload("res://scripts/core/stage_ball_spawn_intro_fx_host.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const SERVE_PATH := "res://scripts/hud/serve_wait_indicator_renderer.gd"
const STAGE3_PATH := "res://scripts/stages/stage3/stage3_actor_renderer.gd"
const VIPER_KICK_PATH := "res://scripts/characters/viper_skill_kick_effect_renderer.gd"
const BAAL_PATH := "res://scripts/items/baal_boots_effect_renderer.gd"
const SOLAR_PATH := "res://scripts/lingpet/lingpet_solar_bolt_renderer.gd"
const ROAR_PATH := "res://scripts/lingpet/lingpet_wild_roar_renderer.gd"
const SkillHost := preload("res://scripts/lingpet/lingpet_skill_runtime_host.gd")
const SolarSkill := preload("res://scripts/lingpet/lingpet_solar_bolt_skill.gd")
const RoarSkill := preload("res://scripts/lingpet/lingpet_wild_roar_skill.gd")

var _failures: Array[String] = []
var _wide_context: Dictionary = {}
var _legacy_context := {"game_offset": Vector2(0.0, 30.0), "render_scale": 1.0, "width": 760.0, "height": HEIGHT}


# CanvasItem 의 네이티브 draw 호출은 정적 타입 매개변수로 가로챌 수 없다: production 본문을 canvas:Object 로 넓혀 컴파일한다.
class RectRecorder:
	extends RefCounted
	var rects: Array[Rect2] = []

	func draw_rect(rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		rects.append(rect)

	func draw_string(_font: Font, _pos: Vector2, _text: String, _align: int = 0, _width: float = -1.0, _size: int = 16, _color: Color = Color.WHITE, _jst: int = 3, _dir: int = 0, _ori: int = 0) -> void:
		pass

	func draw_line(_a: Vector2, _b: Vector2, _color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		pass

	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _modulate: Color = Color.WHITE, _transpose: bool = false) -> void:
		pass

	func draw_texture_rect_region(_texture: Texture2D, _rect: Rect2, _src: Rect2, _modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		pass

	func draw_arc(_c: Vector2, _r: float, _a: float, _b: float, _n: int, _color: Color, _w: float = -1.0, _aa: bool = false) -> void:
		pass

	func draw_circle(_c: Vector2, _r: float, _color: Color, _filled: bool = true, _w: float = -1.0, _aa: bool = false) -> void:
		pass

	func draw_polygon(_pts: PackedVector2Array, _colors: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), _tex: Texture2D = null) -> void:
		pass

	func draw_colored_polygon(_pts: PackedVector2Array, _color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _tex: Texture2D = null) -> void:
		pass

	func draw_set_transform(_pos: Vector2, _rot: float = 0.0, _scale: Vector2 = Vector2.ONE) -> void:
		pass

	func draw_char(_font: Font, _pos: Vector2, _ch: String, _size: int = 16, _color: Color = Color.WHITE) -> float:
		return 0.0


class FakeViperRuntime:
	extends RefCounted
	var field_width := 1334.0
	var dmk_freeze_active := true
	var dmk_text_active := false
	var dmk_freeze_frames := 30.0
	var dmk_text_frames := 0.0
	var dmk_text_pos := Vector2.ZERO
	var dmk_kick_origin := Vector2.ZERO


class FakeWeatherState:
	extends RefCounted
	var absorb_center := Vector2(667.0, 375.0)
	var cinematic_active := true
	var cinematic_total_frames := 90.0
	var cinematic_timer_frames := 45.0
	var round_effect_active := false


class FakeEffectState:
	extends RefCounted
	var absorb_particles: Array = []
	var aura_particles: Array = []
	var projectiles: Array = []


class FakeIntroRenderer:
	extends RefCounted

	func _draw_spawn(_canvas: CanvasItem) -> void:
		pass

	func _current_phase() -> int:
		return 1


func _init() -> void:
	var layout: Dictionary = View.new().build_game_layout(Vector2(3838, 2154), WIDE, HEIGHT)
	_wide_context = {"game_offset": layout.game_offset, "render_scale": layout.render_scale, "width": WIDE, "height": HEIGHT}
	var band: float = WideFloor.grade_band_field_px(_wide_context, WIDE)
	_expect(absf(band - 44.0) < 0.05, "4K frame top band is 44 field units (%.3f)" % band)
	var expected := Rect2(0.0, -band, WIDE, HEIGHT + band * 2.0)
	_serve_wait(band, expected)
	_stage3(expected)
	_spawn_host(layout, band)
	_field_size_covers(band, expected)
	_lingpet_plumbing(band)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("full_bleed_cover_band_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _compile(path: String, signatures: Array[String]) -> GDScript:
	var source: String = FileAccess.get_file_as_string(path)
	for signature in signatures:
		_expect(source.count(signature) == 1, "%s must retain its CanvasItem signature: %s" % [path, signature])
		source = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object"))
	var script := GDScript.new()
	script.source_code = source
	_expect(script.reload() == OK, "recording copy of %s compiles" % path)
	return script


func _serve_wait(band: float, expected: Rect2) -> void:
	var script := _compile(SERVE_PATH, [
		"func _draw_serve_banner(\n\tcanvas: CanvasItem,",
		"func _draw_round_restart_notice(\n\tcanvas: CanvasItem,",
		"func _draw_text_centered(\n\tcanvas: CanvasItem,",
	])
	if script == null or not script.can_instantiate():
		return
	var renderer: Object = script.new()
	var banner := RectRecorder.new()
	renderer._draw_serve_banner(banner, WIDE, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE, _wide_context)
	_expect(not banner.rects.is_empty() and banner.rects[0] == expected, "serve banner dim spans the vertical letterbox bands (%s)" % str(banner.rects))
	var notice := RectRecorder.new()
	renderer._draw_round_restart_notice(notice, WIDE, HEIGHT, {"round_restart_notice_timer": 0.3, "round_restart_notice_duration": 1.0}, _wide_context)
	_expect(not notice.rects.is_empty() and notice.rects[0] == expected, "round restart dim spans the vertical letterbox bands (%s)" % str(notice.rects))
	var legacy := RectRecorder.new()
	renderer._draw_serve_banner(legacy, 760.0, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE, _legacy_context)
	_expect(not legacy.rects.is_empty() and legacy.rects[0] == Rect2(0.0, 0.0, 760.0, HEIGHT), "760 legacy serve dim stays the field rect (%s)" % str(legacy.rects))
	var bare := RectRecorder.new()
	renderer._draw_serve_banner(bare, WIDE, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE)
	_expect(not bare.rects.is_empty() and bare.rects[0] == Rect2(0.0, 0.0, WIDE, HEIGHT), "missing layout context falls back to the field rect")
	_expect(band > 0.0, "band fixture is positive")


func _stage3(expected: Rect2) -> void:
	var script := _compile(STAGE3_PATH, ["func _draw_kuromi_awakening_overlay(canvas: CanvasItem, context: Dictionary) -> void:"])
	if script == null or not script.can_instantiate():
		return
	var renderer: Object = script.new()
	var context := _wide_context.duplicate()
	context["stage3_kuromi_awakening"] = true
	var recorder := RectRecorder.new()
	renderer._draw_kuromi_awakening_overlay(recorder, context)
	_expect(not recorder.rects.is_empty() and recorder.rects[0] == expected, "kuromi awakening dim spans the vertical letterbox bands (%s)" % str(recorder.rects))


func _spawn_host(layout: Dictionary, band: float) -> void:
	var host := SpawnHost.new()
	get_root().add_child(host)
	host.set_intro_renderer(FakeIntroRenderer.new())
	host.begin_fx(Vector2(667.0, 375.0), Vector2(667.0, 672.0), 26.6175, 2.0, 0.75, 1.25, true)
	host.sync_layout({"game_offset": layout.game_offset, "render_scale": layout.render_scale, "game_size": layout.game_size})
	var status: Dictionary = host.get_debug_status()
	_expect(absf(float(status.get("letterbox_band", 0.0)) - band) < 0.05, "spawn host tracks the letterbox band (%.3f)" % float(status.get("letterbox_band", 0.0)))
	var cover: Rect2 = status.get("flash_cover_rect", Rect2())
	_expect(is_equal_approx(cover.position.y, -band) and is_equal_approx(cover.size.y, HEIGHT + band * 2.0) and is_equal_approx(cover.size.x, WIDE) and is_zero_approx(cover.position.x), "spawn flash cover spans the vertical bands only (%s)" % str(cover))
	_expect(bool(status.get("flash_cover_outside_clip", false)), "spawn flash cover lives outside the playfield clip and below it in draw order")
	_expect(bool(status.get("playfield_clip_active", false)), "playfield clip stays exactly the field (rays/particles remain clipped)")
	# 760 레거시 레이아웃: 띠 0, 덮개 = 전장.
	host.sync_layout({"game_offset": Vector2(12.0, 18.0), "render_scale": 1.25})
	var legacy_status: Dictionary = host.get_debug_status()
	var legacy_cover: Rect2 = legacy_status.get("flash_cover_rect", Rect2())
	_expect(is_zero_approx(float(legacy_status.get("letterbox_band", 1.0))) and legacy_cover == Rect2(Vector2.ZERO, Vector2(760.0, HEIGHT)), "760 legacy spawn cover stays the field rect (%s)" % str(legacy_cover))
	host.tear_down(true)
	host.queue_free()


# 전장 크기만 받는 덮개 4곳: 호출자가 넘긴 letterbox_band 로 덮개가 위·아래로 늘고, 0 이면 전장 사각형 그대로다.
func _field_size_covers(band: float, expected: Rect2) -> void:
	var field_size := Vector2(WIDE, HEIGHT)
	var field_rect := Rect2(Vector2.ZERO, field_size)
	# 바이퍼 환영각 정지 어둡기
	var kick := _compile(VIPER_KICK_PATH, ["func draw_phantom_kick_show_overlay(\n\tcanvas: CanvasItem,"])
	if kick != null and kick.can_instantiate():
		var renderer: Object = kick.new()
		var wide := RectRecorder.new()
		renderer.draw_phantom_kick_show_overlay(wide, Vector2.ZERO, FakeViperRuntime.new(), 60.0, 80.0, band)
		_expect(not wide.rects.is_empty() and wide.rects[0] == expected, "viper DMK freeze dim spans the vertical letterbox bands (%s)" % str(wide.rects))
		var flat := RectRecorder.new()
		renderer.draw_phantom_kick_show_overlay(flat, Vector2.ZERO, FakeViperRuntime.new(), 60.0, 80.0)
		_expect(not flat.rects.is_empty() and flat.rects[0] == field_rect, "viper DMK freeze dim without a band stays the field rect")
	# 바알 장화 시네마틱 틴트
	var baal := _compile(BAAL_PATH, ["func draw(\n\tcanvas: CanvasItem,", "func _draw_absorb_text(canvas: CanvasItem,"])
	if baal != null and baal.can_instantiate():
		var renderer: Object = baal.new()
		var wide := RectRecorder.new()
		renderer.draw(wide, Vector2.ZERO, FakeWeatherState.new(), FakeEffectState.new(), field_size, Color.RED, band)
		_expect(not wide.rects.is_empty() and wide.rects[0] == expected, "baal boots cinematic tint spans the vertical letterbox bands (%s)" % str(wide.rects))
		var flat := RectRecorder.new()
		renderer.draw(flat, Vector2.ZERO, FakeWeatherState.new(), FakeEffectState.new(), field_size, Color.RED)
		_expect(not flat.rects.is_empty() and flat.rects[0] == field_rect, "baal boots tint without a band stays the field rect")
	# 루미온 낙뢰 화면 플래시
	var solar := _compile(SOLAR_PATH, ["func _draw_screen_flash(\n\tcanvas: CanvasItem,"])
	if solar != null and solar.can_instantiate():
		var renderer: Object = solar.new()
		var effects: Array[Dictionary] = [{"lightning": 0.2}]
		var wide := RectRecorder.new()
		renderer._draw_screen_flash(wide, effects, field_size, 0.2, 0.6, band)
		_expect(not wide.rects.is_empty() and wide.rects[0] == expected, "solar bolt screen flash spans the vertical letterbox bands (%s)" % str(wide.rects))
		var flat := RectRecorder.new()
		renderer._draw_screen_flash(flat, effects, field_size, 0.2, 0.6)
		_expect(not flat.rects.is_empty() and flat.rects[0] == field_rect, "solar bolt flash without a band stays the field rect")
	# 잔나비 포효 화면 플래시
	var roar := _compile(ROAR_PATH, ["func _draw_screen_flash(\n\tcanvas: CanvasItem,"])
	if roar != null and roar.can_instantiate():
		var renderer: Object = roar.new()
		var wide := RectRecorder.new()
		# 산왕호령 섬광은 발동 순간 0.12 초만 번쩍인다(2026-10-06): 발동 직후 시각(타이머 0.99 / 1.0)에서 띠 덮개를 본다.
		renderer._draw_screen_flash(wide, field_size, 0.99, 1.0, 0.6, 0.4, band)
		_expect(not wide.rects.is_empty() and wide.rects[0] == expected, "wild roar screen flash spans the vertical letterbox bands (%s)" % str(wide.rects))
		var flat := RectRecorder.new()
		renderer._draw_screen_flash(flat, field_size, 0.99, 1.0, 0.6, 0.4)
		_expect(not flat.rects.is_empty() and flat.rects[0] == field_rect, "wild roar flash without a band stays the field rect")
	# 공용 helper 계약
	_expect(WideFloor.cover_rect_for_band(field_size, band) == expected and WideFloor.cover_rect_for_band(field_size, 0.0) == field_rect and WideFloor.cover_rect_for_band(field_size, -5.0) == field_rect, "cover_rect_for_band extends vertically only and clamps negative bands")


# 배관: 알 런타임 → 스킬 호스트 → 스킬(_letterbox_band) → 렌더러. 호스트가 두 스킬에 띠를 넘기고, 스킬은 렌더러 호출에 넘긴다.
func _lingpet_plumbing(band: float) -> void:
	var solar: Object = SolarSkill.new()
	var roar: Object = RoarSkill.new()
	_expect(solar.has_method("set_letterbox_band") and roar.has_method("set_letterbox_band"), "solar bolt and wild roar skills accept the letterbox band")
	solar.set_letterbox_band(band)
	roar.set_letterbox_band(band)
	_expect(is_equal_approx(float(solar.get("_letterbox_band")), band) and is_equal_approx(float(roar.get("_letterbox_band")), band), "skills retain the band for their next draw")
	solar.set_letterbox_band(-3.0)
	_expect(is_zero_approx(float(solar.get("_letterbox_band"))), "negative band clamps to zero")
	# 호스트 전달은 두 스킬 모두 0 에서 출발해야 편측 전달이 드러난다.
	solar.set_letterbox_band(0.0)
	roar.set_letterbox_band(0.0)
	var host: Object = SkillHost.new()
	host.set("_solar_bolt_skill", solar)
	host.set("_wild_roar_skill", roar)
	host.set_letterbox_band(band)
	_expect(is_equal_approx(float(solar.get("_letterbox_band")), band) and is_equal_approx(float(roar.get("_letterbox_band")), band), "skill host forwards the band to both flash skills")
	for source_spec in [
		["res://scripts/lingpet/lingpet_egg_runtime.gd", "_skill_runtime_host.set_letterbox_band(WideFloor.grade_band_field_px(_draw_context,"],
		["res://scripts/characters/viper_skill_draw_runtime.gd", "WideFloor.grade_band_field_px(node_fx_layout, runtime.field_width))"],
		["res://scripts/items/mythic_item_field_effect_renderer.gd", "WideFloor.grade_band_field_px(draw_context, field_size.x)"],
		["res://scripts/lingpet/lingpet_solar_bolt_skill.gd", "SCREEN_FLASH_ALPHA,\n\t\t_letterbox_band\n"],
		["res://scripts/lingpet/lingpet_wild_roar_skill.gd", "SCREEN_FLASH_DRAW_ALPHA_CAP,\n\t\t_letterbox_band\n"],
	]:
		var source: String = FileAccess.get_file_as_string(str(source_spec[0]))
		_expect(source.contains(str(source_spec[1])), "%s passes the letterbox band down the draw path" % str(source_spec[0]))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
