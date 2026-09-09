extends SceneTree

# 스테이지 2 지맥진동 원본 파리티 = **통합 카메라**.
#
# 실전 루프(`pingfighter.py:191379~191458`)는 셰이크가 있으면 SCREEN 을 temp
# surface 로 바꿔 그린다. 스테이지 2 는 `stage2_unified_camera` 로
# `screen_shake_offset_x/y` 를 **일시적으로 0 으로 만든 뒤**(:191386)
# `draw_field()` + `draw_objects()` 를 돌리므로 temp 위에서는 배경도 액터도
# 오프셋이 없다. 마지막에 오프셋을 되돌리고
# `SCREEN.blit(temp_surface, (shake_x, shake_y))`(:191458) 로 배경·액터를 포함한
# **월드 전체를 한 번** 민다 — 원본 주석 그대로 "월드 전체를 한 번에 흔들어야
# 지면이 들썩이는 느낌이 산다".
#
# 그래서 이 씰은 좌표식을 다시 계산하지 않고, 실제 합성 경로
# `BattleSceneDrawer._draw_transformed_playfield_scene()` 을 통과시킨 뒤 **캡처된
# 픽셀**에서 지면 표식과 액터 표식의 이동량을 각각 잰다. 가짜는 registry 하나뿐
# (`battle_playfield_scene_drawer` 자리에 표식 드로어를 꽂는다) — 변환과 셰이크
# 인자는 전부 생산 코드가 만든다. 표식 드로어는 실제 렌더러 계약을 흉내 낸다:
# 지면은 `shake_offset` 을 무시하고(스테이지 2 배경), 액터는 좌표에 더한다.
#
# 반증 레그 두 개가 과거 두 회귀를 각각 재현한다:
#   `actor_counter`(3a369fbea) 액터에 -shake -> 지면만 움직임
#   `actor_plus`  (801343eb5) 액터에 +shake, 변환은 0 -> 지면이 고정됨
# 통합 카메라에서는 두 표식이 **같은 양** 움직여야 한다.

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Stage2QuakeScreenShakeState := preload(
	"res://scripts/stages/stage2/stage2_quake_screen_shake_state.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const GAME_OFFSET := Vector2(630.0, 248.0)
const RENDER_SCALE := 1.0
# 두 표식은 겹치지 않는 별도 색으로 그려 캡처에서 따로 무게중심을 구한다.
const GROUND_MARK_POS := Vector2(240.0, 360.0)
const ACTOR_MARK_POS := Vector2(520.0, 360.0)
const GROUND_MARK_COLOR := Color(0.05, 1.0, 0.10, 1.0)
const ACTOR_MARK_COLOR := Color(1.0, 0.05, 0.95, 1.0)
const MARK_RADIUS := 9.0
# 캡처 무게중심은 안티앨리어싱 가장자리 때문에 정수로 떨어지지 않는다.
const CENTROID_TOLERANCE_PX := 0.75
# 지맥진동 1회 지속(80프레임). 표본은 이 구간의 최대 진폭 프레임을 쓴다.
const QUAKE_DURATION := 80.0 / 60.0

var _failures: Array[String] = []
var _probe: UnifiedCameraProbe = null
var _output_dir := "res://.tmp/battle_shake_unified_camera"


# 생산 `_draw_playfield_scene()` 이 호출하는 자리에 꽂히는 표식 드로어.
# 실제 렌더러 계약을 그대로 흉내 낸다 — 스테이지 배경은 `shake_offset` 을
# 소비하지 않고, 액터·공·이펙트는 좌표에 더한다.
class MarkSceneDrawer:
	extends RefCounted

	var actor_shake_mode := "production"
	# 반증 레그 전용. 생산 경로는 렌더러에 ZERO 를 넘기므로 과거 회귀를 재현하려면
	# surface 의 셰이크를 따로 들고 있어야 한다 — 받은 인자를 뒤집어서는 재현되지
	# 않는다(`-ZERO == ZERO`).
	var regression_shake := Vector2.ZERO
	var received_shake := Vector2.ZERO
	var draw_calls := 0

	func draw(
		canvas: CanvasItem,
		_registry: Object,
		shake_offset: Vector2,
		_width: float,
		_height: float,
		_pillar_width: float
	) -> void:
		received_shake = shake_offset
		draw_calls += 1
		# 스테이지 2 배경(`stage2_playfield_renderer.draw` 의 `_shake_offset`)처럼
		# 셰이크를 소비하지 않는 지면 표식.
		canvas.draw_circle(GROUND_MARK_POS, MARK_RADIUS, GROUND_MARK_COLOR)
		# 액터 렌더러 계약: `context["shake_offset"]` 를 좌표에 더한다.
		var actor_offset := shake_offset
		match actor_shake_mode:
			"actor_counter":
				actor_offset = -regression_shake
			"actor_plus":
				actor_offset = regression_shake
		canvas.draw_circle(
			ACTOR_MARK_POS + actor_offset,
			MARK_RADIUS,
			ACTOR_MARK_COLOR
		)


# 셰이크를 변환에 싣지 않는 반증 레그용 드로어. 생산 드로어를 건드리지 않고
# `_draw_transformed_playfield_scene` 대신 같은 합성을 재현한다.
class FakeRegistry:
	extends RefCounted

	var scene_drawer: Object = null

	func get_instance(key: String) -> Object:
		if key == "battle_playfield_scene_drawer":
			return scene_drawer
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class UnifiedCameraProbe:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null
	var surface: Dictionary = {}
	# "production" = 실제 `_draw_transformed_playfield_scene` 을 통과시킨다.
	# "transform_zero" = 반증 레그 전용으로 변환에서 셰이크만 뺀 합성을 재현한다.
	var composite_mode := "production"

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color.BLACK, true)
		# 헤드리스 레그는 캡처를 건너뛰므로 드로어가 주입되지 않은 채로도 _draw 가
		# 한 번 돈다. 가드가 없으면 'Nonexistent function ... in base Nil' 이 나고
		# 표준 러너가 그것을 실패로 승격한다(GRT-040).
		if drawer == null or registry == null or surface.is_empty():
			return
		if composite_mode == "production":
			drawer._draw_transformed_playfield_scene(self, registry, surface)
			return
		var zero_shake_surface := surface.duplicate()
		zero_shake_surface["shake_offset"] = Vector2.ZERO
		drawer._draw_transformed_playfield_scene(self, registry, zero_shake_surface)


func _init() -> void:
	_parse_args()
	get_root().size = VIEW_SIZE
	RenderingServer.set_default_clear_color(Color.BLACK)
	_probe = UnifiedCameraProbe.new()
	get_root().add_child(_probe)
	call_deferred("_run")


func _run() -> void:
	_verify_production_composite_contract()
	if DisplayServer.get_name().to_lower().find("headless") >= 0:
		print(
			"battle_shake_unified_camera_pixel_smoke: "
			+ "pixel QA skipped under headless display server"
		)
		_finish()
		return

	var quake_offset := _resolve_quake_offset()
	_expect(
		quake_offset.length() > 8.0,
		"the sampled jungle-quake offset must be a real impact-phase shake (got %s)"
			% str(quake_offset)
	)

	var rest: Dictionary = await _capture_marks(Vector2.ZERO, "production", "rest")
	var shaken: Dictionary = await _capture_marks(quake_offset, "production", "quake")
	if rest.is_empty() or shaken.is_empty():
		_finish()
		return

	var expected_shift := quake_offset * RENDER_SCALE
	var ground_shift: Vector2 = shaken["ground"] - rest["ground"]
	var actor_shift: Vector2 = shaken["actor"] - rest["actor"]
	print(
		"battle_shake_unified_camera_pixel_smoke: quake_offset=%s expected=%s ground=%s actor=%s"
			% [str(quake_offset), str(expected_shift), str(ground_shift), str(actor_shift)]
	)
	_expect(
		ground_shift.distance_to(expected_shift) <= CENTROID_TOLERANCE_PX,
		"the ground must heave with the world (measured %s, expected %s)"
			% [str(ground_shift), str(expected_shift)]
	)
	_expect(
		actor_shift.distance_to(expected_shift) <= CENTROID_TOLERANCE_PX,
		"the actors must move with the world (measured %s, expected %s)"
			% [str(actor_shift), str(expected_shift)]
	)
	_expect(
		ground_shift.distance_to(actor_shift) <= CENTROID_TOLERANCE_PX,
		"unified camera: ground and actors must move together (ground %s vs actor %s)"
			% [str(ground_shift), str(actor_shift)]
	)

	# 반증 1 — 3a369fbea: 액터에 -shake. 지면만 움직이고 액터는 화면상 정지한다.
	var counter: Dictionary = await _capture_marks(quake_offset, "actor_counter", "counterproof_actor_counter")
	if not counter.is_empty():
		var counter_actor_shift: Vector2 = counter["actor"] - rest["actor"]
		print(
			"battle_shake_unified_camera_pixel_smoke: counterproof actor_counter actor=%s"
				% str(counter_actor_shift)
		)
		_expect(
			counter_actor_shift.length() <= CENTROID_TOLERANCE_PX,
			"counterproof must reproduce 3a369fbea's pinned actors (measured %s)"
				% str(counter_actor_shift)
		)

	# 반증 2 — 801343eb5: 변환에서 셰이크를 빼고 액터에만 +shake. 지면이 고정된다.
	var plus: Dictionary = await _capture_marks(quake_offset, "actor_plus", "counterproof_actor_plus", "transform_zero")
	if not plus.is_empty():
		var plus_ground_shift: Vector2 = plus["ground"] - rest["ground"]
		print(
			"battle_shake_unified_camera_pixel_smoke: counterproof actor_plus ground=%s"
				% str(plus_ground_shift)
		)
		_expect(
			plus_ground_shift.length() <= CENTROID_TOLERANCE_PX,
			"counterproof must reproduce 801343eb5's frozen ground (measured %s)"
				% str(plus_ground_shift)
		)

	print("battle_shake_unified_camera_pixel_smoke: captures=4")
	_finish()


# 이 씰이 재는 것은 합성 결과이지만, 합성에 들어가는 두 값이 생산 코드에서 온다는
# 사실 자체도 못박아 둔다. 셰이크를 액터 인자로 흘리는 회귀는 여기서도 걸린다.
func _verify_production_composite_contract() -> void:
	var source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_drawer.gd"
	)
	_expect(
		source.find("_draw_playfield_scene(\n\t\t\tcanvas,\n\t\t\tregistry,\n\t\t\tVector2.ZERO,") >= 0,
		"the playfield scene pass must hand renderers ZERO — the transform owns the shake"
	)
	_expect(
		source.find("var origin := game_offset + shake_offset * render_scale") >= 0,
		"the playfield transform must carry the shake for the whole world"
	)
	_expect(
		source.find("resolve_actor_counter_shake") < 0
		and source.find("resolve_playfield_draw_shake") < 0,
		"the retired per-actor shake helpers must not come back"
	)
	var wrapper_source := FileAccess.get_file_as_string(
		"res://tools/run_battle_shake_unified_camera_visual_qa.ps1"
	)
	_expect(
		wrapper_source.find("-AllowDuringPlay") >= 0,
		"windowed shake QA must use the standard live-process guard"
	)
	_expect(
		wrapper_source.find("2020x1246") >= 0
		and wrapper_source.find("--rendering-driver") >= 0
		and wrapper_source.find("vulkan") >= 0,
		"windowed shake QA must pin the 2020x1246 Vulkan acceptance surface"
	)


# 지맥진동 한 회 전체를 돌려 가장 크게 흔드는 프레임을 고른다. 임의의 한 프레임을
# 고르면 표본이 작을 때 씰이 약해지고 threshold 가 깨지기 쉽다.
func _resolve_quake_offset() -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260910
	var best := Vector2.ZERO
	var timer := QUAKE_DURATION
	while timer > 0.0:
		var offset: Vector2 = Stage2QuakeScreenShakeState.get_offset(
			timer,
			QUAKE_DURATION,
			rng
		)
		if offset.length() > best.length():
			best = offset
		timer -= 1.0 / 60.0
	return best


func _capture_marks(
	shake_offset: Vector2,
	actor_shake_mode: String,
	capture_id: String,
	composite_mode: String = "production"
) -> Dictionary:
	var scene_drawer := MarkSceneDrawer.new()
	scene_drawer.actor_shake_mode = actor_shake_mode
	scene_drawer.regression_shake = shake_offset
	var registry := FakeRegistry.new()
	registry.scene_drawer = scene_drawer
	_probe.drawer = BattleSceneDrawer.new()
	_probe.registry = registry
	_probe.composite_mode = composite_mode
	_probe.surface = {
		"width": PLAYFIELD_SIZE.x,
		"height": PLAYFIELD_SIZE.y,
		"pillar_width": 80.0,
		"render_scale": RENDER_SCALE,
		"game_offset": GAME_OFFSET,
		"shake_offset": shake_offset,
	}
	_probe.queue_redraw()
	for _frame in range(4):
		await process_frame
	_expect(
		scene_drawer.draw_calls == 1,
		"the production playfield pass must reach the mark drawer exactly once (%s)" % capture_id
	)
	var texture := get_root().get_texture()
	if texture == null:
		_expect(false, "windowed QA must obtain the viewport texture (%s)" % capture_id)
		return {}
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		_expect(false, "windowed QA must obtain a non-empty viewport image (%s)" % capture_id)
		return {}
	_expect(
		image.get_size() == VIEW_SIZE,
		"capture must use the exact 2020x1246 acceptance resolution (%s)" % capture_id
	)
	_save_capture(image, capture_id)
	var ground := _measure_centroid(image, GROUND_MARK_COLOR)
	var actor := _measure_centroid(image, ACTOR_MARK_COLOR)
	if ground.is_empty() or actor.is_empty():
		_expect(false, "both marks must be visible in the capture (%s)" % capture_id)
		return {}
	return {
		"ground": ground["centroid"] as Vector2,
		"actor": actor["centroid"] as Vector2,
	}


# 표식 색과 가장 가까운 픽셀들의 무게중심. 안티앨리어싱 가장자리를 빼려고
# 채도가 충분한 픽셀만 센다.
func _measure_centroid(image: Image, target: Color) -> Dictionary:
	var sum := Vector2.ZERO
	var count := 0
	var size := image.get_size()
	for y in range(size.y):
		for x in range(size.x):
			var pixel := image.get_pixel(x, y)
			if pixel.a < 0.5:
				continue
			if (
				absf(pixel.r - target.r) > 0.20
				or absf(pixel.g - target.g) > 0.20
				or absf(pixel.b - target.b) > 0.20
			):
				continue
			sum += Vector2(float(x), float(y))
			count += 1
	if count <= 0:
		return {}
	return {"centroid": sum / float(count), "pixels": count}


func _save_capture(image: Image, capture_id: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir))
	var path := "%s/%s.png" % [_output_dir, capture_id]
	if image.save_png(path) == OK:
		print("battle_shake_unified_camera_pixel_smoke: capture=%s"
			% ProjectSettings.globalize_path(path))


func _parse_args() -> void:
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("--output-dir="):
			_output_dir = text.substr("--output-dir=".length())


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("battle_shake_unified_camera_pixel_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
