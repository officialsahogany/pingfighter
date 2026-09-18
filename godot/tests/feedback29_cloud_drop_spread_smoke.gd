extends SceneTree

# 피드백29-7 (2026-09-18): 운폭낙하 구름 장막 업그레이드.
#  - 상태: 착지점에서 양쪽으로 0.5초 동안 300px(+100) 퍼진다. 판정 사각은 퍼진 앞선까지만(퍼지기 전 자리의 공은 안 맞는다).
#    판정 창은 그대로 1.9초, 표시 알파는 마지막 0.9초 동안 서서히 꺼진다. 표시 컨텍스트가 full_rect/center_x/age/spread 를 싣는다.
#  - 표현기(stage1_nimbus_wave_presentation): 앞선이 닿은 조각부터 0.25초 동안 부풀고, 가운데가 크고 끝으로 갈수록 작으며
#    끝은 위로 말린다(소용돌이 조각). 뒤/앞 두 겹. 페이드는 알파·크기를 같이 줄인다. 전부 결정적(RNG 무접촉), 쿼드 상한.
#  - 배선: 액터 렌더러의 _draw_nimbus_wave 가 표현기에 위임하고 조각 수만큼 4점 쿼드를 그린다.
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Presentation := preload("res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd")
const PRESENTATION_PATH := "res://scripts/stages/stage1/stage1_nimbus_wave_presentation.gd"
const RENDERER_PATH := "res://scripts/stages/stage1/stage1_player_actor_renderer.gd"

const CENTER_X := 380.0
const FLOOR_Y := 700.0
const PADDLE := Vector2(155.0, 50.0)

var _failures: Array[String] = []


class QuadRecorder:
	extends RefCounted
	var quads: Array = []

	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		quads.append({"points": points.duplicate(), "color": colors[0], "texture": texture})


func _init() -> void:
	_state_contract()
	_presentation_layout()
	_presentation_fade_and_determinism()
	_renderer_wiring()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_cloud_drop_spread_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _wave(age_msec: int, alpha: float = 1.0) -> Dictionary:
	var half := PADDLE.x * 0.5 + Nimbus.WAVE_REACH
	return {"source": "nimbus_wave", "full_rect": Rect2(CENTER_X - half, FLOOR_Y, half * 2.0, PADDLE.y), "center_x": CENTER_X,
		"age_msec": age_msec, "spread_msec": Nimbus.WAVE_SPREAD_MSEC, "alpha": alpha, "rect": Rect2()}


func _state_contract() -> void:
	_expect(Nimbus.WAVE_SPREAD_MSEC == 500 and is_equal_approx(Nimbus.WAVE_REACH, 300.0), "wave spreads 300px over 0.5s")
	_expect(Nimbus.WAVE_VISUAL_FADE_MSEC > Nimbus.WAVE_FADE_MSEC and Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC == 1900, "visual fade is slower than the hit window's tail, hit window unchanged")
	var state: Object = Nimbus.new()
	state._paddle_size = PADDLE
	state._wave_spawn_msec = 10000
	state._wave_active_until_msec = 10000 + Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC
	state._wave_floor_y = FLOOR_Y
	state._wave_center_x = CENTER_X
	state._wave_hit_available = true
	for sample in [[0, 0.0], [250, 0.5], [500, 1.0], [900, 1.0]]:
		state._wave_clock_msec = 10000 + int(sample[0])
		var rect: Rect2 = state._wave_rect()
		var expected_half: float = PADDLE.x * 0.5 + Nimbus.WAVE_REACH * float(sample[1])
		_expect(is_equal_approx(rect.size.x, expected_half * 2.0) and is_equal_approx(rect.get_center().x, CENTER_X), "hit rect follows the spreading front at %dms (%.1f)" % [int(sample[0]), rect.size.x])
		var puff: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
		_expect(Rect2(puff["full_rect"]).size.x == (PADDLE.x * 0.5 + Nimbus.WAVE_REACH) * 2.0 and float(puff["center_x"]) == CENTER_X and int(puff["age_msec"]) == int(sample[0]) and int(puff["spread_msec"]) == Nimbus.WAVE_SPREAD_MSEC, "draw context carries the full extent, centre, age and spread at %dms" % int(sample[0]))
	state._wave_clock_msec = 10000 + 1700
	var late: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0]
	_expect(is_equal_approx(float(late["alpha"]), 200.0 / float(Nimbus.WAVE_VISUAL_FADE_MSEC)), "visual alpha eases out over the last 0.9s (%.3f)" % float(late["alpha"]))
	state._wave_clock_msec = 10000 + 900
	_expect(is_equal_approx(float(state.get_actor_draw_context()["smoke_puffs"][0]["alpha"]), 1.0), "visual alpha is full before the fade tail")


func _front_puffs(puffs: Array[Dictionary]) -> Array[Dictionary]:
	var front: Array[Dictionary] = []
	for puff in puffs:
		if Color(puff["color"]).r > 0.9:
			front.append(puff)
	return front


func _presentation_layout() -> void:
	_expect(Presentation.build_puffs(_wave(0)).is_empty(), "nothing is drawn on the landing frame itself")
	var early := Presentation.build_puffs(_wave(100))
	var mid := Presentation.build_puffs(_wave(300))
	var spread := Presentation.build_puffs(_wave(500))
	var full := Presentation.build_puffs(_wave(800))
	_expect(early.size() > 0 and early.size() < mid.size() and mid.size() < spread.size() and spread.size() <= full.size(), "the bank grows outward as the front advances (%d < %d < %d <= %d)" % [early.size(), mid.size(), spread.size(), full.size()])
	_expect(full.size() <= Presentation.MAX_QUADS, "quad count stays under the cap (%d)" % full.size())
	var early_reach := 0.0
	for puff in early:
		early_reach = maxf(early_reach, absf(Vector2(puff["center"]).x - CENTER_X))
	_expect(early_reach < PADDLE.x * 0.5 + Nimbus.WAVE_REACH * 0.4, "at 100ms only the puffs near the landing point have appeared (reach %.1f)" % early_reach)
	var front := _front_puffs(full)
	var centre_size := 0.0
	var tip_size := 0.0
	var centre_y := 0.0
	var tip_y := 0.0
	var tip_x := 0.0
	for puff in front:
		if bool(puff.get("wisp", false)):
			continue
		var dx := absf(Vector2(puff["center"]).x - CENTER_X)
		if dx < 10.0 and Vector2(puff["size"]).x > centre_size:
			centre_size = Vector2(puff["size"]).x
			centre_y = Vector2(puff["center"]).y
		if dx > tip_x:
			tip_x = dx
			tip_size = Vector2(puff["size"]).x
			tip_y = Vector2(puff["center"]).y
	_expect(centre_size > tip_size * 1.8, "the bank is thick at the landing point and thin at the tips (%.1f vs %.1f)" % [centre_size, tip_size])
	_expect(tip_x >= PADDLE.x * 0.5 + Nimbus.WAVE_REACH - Presentation.PUFF_SPACING_PX, "the bank reaches the full extent (%.1f)" % tip_x)
	_expect(centre_y - tip_y >= Presentation.TIP_CURL_LIFT_PX - 2.0 * Presentation.JITTER_PX - 1.0, "the tips curl upward (%.1f)" % (centre_y - tip_y))
	var back := full.size() - front.size()
	_expect(back > 0 and front.size() > back, "a soft back layer sits behind a brighter front layer (%d back, %d front)" % [back, front.size()])
	var wisps := 0
	for puff in front:
		if bool(puff.get("wisp", false)):
			wisps += 1
	_expect(wisps >= 2, "wisps rise from the bank tips (%d)" % wisps)
	var flipped := 0
	for puff in front:
		if bool(puff.get("flip", false)):
			flipped += 1
	_expect(flipped > 0 and flipped < front.size(), "alternate puffs are mirrored so the curl motif does not tile (%d of %d)" % [flipped, front.size()])
	# 앞선 시계 = 판정 사각 시계: 500ms 에 앞선이 끝에 닿고, 그 직후(560ms) 가장 바깥 조각은 아직 부푸는 중이다(800ms 보다 작다).
	var outer_560 := _outermost_front_width(Presentation.build_puffs(_wave(560)))
	var outer_800 := _outermost_front_width(full)
	_expect(outer_560.y > 0.0 and outer_560.y < outer_800.y and absf(outer_560.x - outer_800.x) < Presentation.PUFF_SPACING_PX, "just after the spread the outermost puff is still swelling (%.1f < %.1f)" % [outer_560.y, outer_800.y])


# (가장 바깥 앞 겹 조각의 |dx|, 그 너비). 소용돌이 조각(작은 것)은 뺀다.
func _outermost_front_width(puffs: Array[Dictionary]) -> Vector2:
	var best := Vector2.ZERO
	for puff in _front_puffs(puffs):
		var dx := absf(Vector2(puff["center"]).x - CENTER_X)
		if not bool(puff.get("wisp", false)) and dx > best.x:
			best = Vector2(dx, Vector2(puff["size"]).x)
	return best


func _presentation_fade_and_determinism() -> void:
	var bright := Presentation.build_puffs(_wave(1200, 1.0))
	var faded := Presentation.build_puffs(_wave(1200, 0.5))
	_expect(bright.size() == faded.size(), "fade keeps the same puff set")
	if bright.size() == faded.size() and not bright.is_empty():
		var ok := true
		for index in range(bright.size()):
			ok = ok and is_equal_approx(Color(faded[index]["color"]).a, Color(bright[index]["color"]).a * 0.5)
			ok = ok and Vector2(faded[index]["size"]).x < Vector2(bright[index]["size"]).x
		_expect(ok, "fade halves the alpha and shrinks the puffs together")
	_expect(Presentation.build_puffs(_wave(1200, 0.0)).is_empty(), "a fully faded wave draws nothing")
	seed(4141)
	var expected := randi()
	seed(4141)
	var first := Presentation.build_puffs(_wave(600))
	var second := Presentation.build_puffs(_wave(600))
	_expect(first == second, "layout is deterministic")
	_expect(randi() == expected, "building the bank never touches the global RNG")


func _renderer_wiring() -> void:
	var source: String = FileAccess.get_file_as_string(PRESENTATION_PATH)
	var signature := "func draw(canvas: CanvasItem, texture: Texture2D, wave: Dictionary, shake_offset: Vector2) -> int:"
	var quad_signature := "func _draw_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, rotation: float, color: Color, flipped: bool = false) -> void:"
	_expect(source.count(signature) == 1 and source.count(quad_signature) == 1, "presentation keeps its CanvasItem draw signatures")
	var script := GDScript.new()
	script.source_code = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object")).replace(quad_signature, quad_signature.replace("canvas: CanvasItem", "canvas: Object"))
	_expect(script.reload() == OK, "recording copy of the presentation compiles")
	if script.can_instantiate():
		var presentation: Object = script.new()
		var recorder := QuadRecorder.new()
		var texture := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		var drawn: int = presentation.draw(recorder, texture, _wave(800), Vector2(3.0, -2.0))
		var expected := Presentation.build_puffs(_wave(800))
		_expect(drawn == expected.size() and recorder.quads.size() == expected.size(), "draw emits one textured quad per puff (%d)" % recorder.quads.size())
		if recorder.quads.size() == expected.size() and not expected.is_empty():
			var quad: Dictionary = recorder.quads[0]
			var points: PackedVector2Array = quad["points"]
			var centre := (points[0] + points[2]) * 0.5
			_expect(centre.is_equal_approx(Vector2(expected[0]["center"]) + Vector2(3.0, -2.0)) and quad["texture"] == texture, "quads are centred on the puff plus the shake offset")
		_expect(presentation.draw(recorder, null, _wave(800), Vector2.ZERO) == 0, "no cloud texture → nothing drawn")
	var renderer_source: String = FileAccess.get_file_as_string(RENDERER_PATH)
	_expect(renderer_source.find("_nimbus_wave_presentation.draw(canvas, _nimbus_cloud_texture, wave, shake_offset)") >= 0 and renderer_source.find("stage1_nimbus_wave_presentation.gd") >= 0, "actor renderer delegates the wave to the presentation")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
