extends SceneTree

const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Ember := preload("res://scripts/core/ember_run_life_state.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const SceneDrawer := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")

const BOX := Rect2(306.5, 4.5, 147.0, 41.0)
const OFFSET := Vector2(0.0, 50.0)
const SIZE := Vector2(760.0, 750.0)
const BASE := 40000

class Recorder:
	extends RefCounted
	var calls: Array[Dictionary] = []
	var item: RID = RenderingServer.canvas_item_create()
	func get_canvas_item() -> RID:
		calls.append({"chrome_batch": true})
		return item
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			RenderingServer.free_rid(item)
	func draw_rect(rect: Rect2, color: Color, _filled: bool = true, _width: float = -1.0) -> void:
		calls.append({"rect": rect, "color": color})
	func draw_texture_rect(_texture: Texture2D, rect: Rect2, _tile: bool, _color: Color = Color.WHITE) -> void:
		calls.append({"rect": rect})
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"points": points.duplicate(), "colors": colors.duplicate(), "uvs": uvs.duplicate(), "texture": texture})
	func draw_string(_font: Font, position: Vector2, text: String, _alignment: int = 0, _width: float = -1.0, font_size: int = 16, color: Color = Color.WHITE) -> void:
		calls.append({"text": text, "position": position, "font_size": font_size, "color": color})

class RoundStub:
	extends RefCounted
	var waiting := true
	func is_waiting_for_serve() -> bool:
		return waiting

class FlowStub:
	extends RefCounted
	var phase := "COMBAT"
	func is_active() -> bool:
		return true
	func get_phase_name() -> String:
		return phase

class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	var cached_null_keys: Array[String] = []
	func get_instance(key: String) -> Object:
		return entries.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return null if key in cached_null_keys else entries.get(key, null)

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	Engine.max_fps = 90
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	preload("res://scripts/hud/pillar_hud_retained_host.gd")._enabled = null
	Cache.prewarm()
	_verify_static_rows()
	_verify_slots_and_geometry()
	_verify_envelopes_lod_rng()
	await _verify_production_retention()
	_verify_dual_driver_banner()
	if failures.is_empty():
		print("ember_top_mini_row_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("ember_top_mini_row_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
		quit(1)


func _state(current: int = 7, maximum: int = 7) -> Object:
	var state := Ember.new()
	state.rules_active = true
	state.player_current = current
	state.player_max = maximum
	state.boss_current = 3
	state.boss_max = 3
	return state


func _payload(state: Object, now: int = BASE, waiting: bool = false) -> Dictionary:
	var round_state := RoundStub.new()
	round_state.waiting = waiting
	Presentation.update_presentation({"ember_run_life_state": state, "round_state": round_state}, now)
	return Presentation.get_row_payload(state)


func _draw(recorder: Object, payload: Dictionary, quality: float = 1.0) -> int:
	return Row.draw(recorder, BOX, 1.0, OFFSET, SIZE, payload, quality)


func _verify_static_rows() -> void:
	Presentation.clear(0)
	var state: Object = _state(4, 7)
	var canvas := Recorder.new()
	var payload: Dictionary = _payload(state)
	var count: int = _draw(canvas, payload)
	_expect(count == 9 and canvas.calls.size() == count, "static seven lit flame quads and two dish batches")
	var flames := 0
	var batches := 0
	var mirrored := 0
	var frames_seen: Dictionary = {}
	var hud_atlas: Texture2D = Cache.get_texture(Cache.PIECE_HUD_FLAME_BLUE)
	var colored := 0
	for call: Dictionary in canvas.calls:
		if call.has("texture"):
			flames += 1
			if call.texture == hud_atlas:
				colored += 1
			# 슬롯 변주: 홀수 슬롯은 UV x 가 뒤집힌다(uvs[0].x > uvs[1].x). 프레임은 u 오프셋으로 구분.
			var uvs: PackedVector2Array = call.uvs
			if uvs[0].x > uvs[1].x:
				mirrored += 1
			frames_seen[snappedf(minf(uvs[0].x, uvs[1].x), 0.01)] = true
		if call.has("chrome_batch"):
			batches += 1
	# 꺼진 자리는 불꽃 실루엣 쿼드가 아니라 접시 배치의 정점색(어둑함)으로만 표현된다.
	_expect(flames == 7 and batches == 2, "current=4/7 vs3: seven lit flames, zero silhouettes, two dish batches")
	_expect(colored == 4, "player side draws the colored HUD atlas (4 lit quads)")
	_expect(mirrored == 3, "odd lit slots mirror the flame (slots 1,3 + boss 1 -> 3 mirrored, got %d)" % mirrored)
	_expect(frames_seen.size() == 3, "static row cycles three baked poses across slots (got %d)" % frames_seen.size())
	var layout: Dictionary = Row.build_side_layout(BOX, 1.0, OFFSET, SIZE, payload, "player")
	var geometry: Dictionary = Row.build_dish_geometry(layout)
	_expect(geometry.points.size() == (4 + 7) * 4, "two rail plates, two cap plates and one textured dish quad per slot")
	_expect(geometry.indices.size() == (4 + 7) * 6, "every plate and dish supplies two triangles")
	_expect(geometry.uvs.size() == geometry.points.size(), "dish batch carries one UV per vertex")
	# 켜진 접시는 불빛 반사 정점색, 꺼진 접시는 어둑한 정점색. 폴백 레일 판(앞 4장)은 흰 패치 UV 에 고정된다.
	var lit_flags: Array[bool] = [true, true, true, true, false, false, false]
	var tinted: Dictionary = Row.build_dish_geometry(layout, "player", lit_flags)
	var dish_tint_ok := true
	for slot in range(7):
		var base: int = (4 + slot) * 4
		var expected_top: Color = Row.DISH_LIT_TOP_PLAYER if lit_flags[slot] else Row.DISH_UNLIT_TOP
		var expected_bottom: Color = Row.DISH_LIT_BOTTOM if lit_flags[slot] else Row.DISH_UNLIT_BOTTOM
		if tinted.colors[base] != expected_top or tinted.colors[base + 2] != expected_bottom:
			dish_tint_ok = false
		if tinted.uvs[base] != Vector2(0.0, 0.0) or tinted.uvs[base + 2] != Vector2(1.0, 1.0):
			dish_tint_ok = false
	for vertex in range(4 * 4):
		if tinted.uvs[vertex] != Cache.DISH_FLAT_UV:
			dish_tint_ok = false
	_expect(dish_tint_ok, "lit dishes carry the reflection tint, unlit dishes the dim tint, rail plates the flat UV")
	var boss_tinted: Dictionary = Row.build_dish_geometry(layout, "boss", [true])
	_expect(boss_tinted.colors[4 * 4] == Row.DISH_LIT_TOP_BOSS, "boss dishes reflect the warm flame")
	# 접시 사각은 슬롯 피치 안에 들어가고 소켓 구간 [SOCKET_TOP, SOCKET_BOTTOM] 을 벗어나지 않는다.
	var dish_rect_ok := true
	for slot in range(7):
		var rect: Rect2 = Row.dish_rect(layout, slot)
		var span_top: float = float(layout.socket_center_y) + float(layout.height) * Row.SOCKET_TOP
		var span_bottom: float = float(layout.socket_center_y) + float(layout.height) * Row.SOCKET_BOTTOM
		if rect.size.x > float(layout.pitch) or rect.position.y < span_top - 0.001 or rect.end.y > span_bottom + 0.001:
			dish_rect_ok = false
		if absf(rect.size.x / rect.size.y - Row.DISH_ASPECT) > 0.001:
			dish_rect_ok = false
	_expect(dish_rect_ok, "dish rects keep the baked aspect inside the pitch and the socket span")
	var later := Recorder.new()
	_draw(later, _payload(state, BASE + 9000))
	_expect(canvas.calls == later.calls, "stationary pixels do not flicker with time")
	state.rules_active = false
	canvas.calls.clear()
	_expect(_draw(canvas, _payload(state)) == 0 and canvas.calls.is_empty(), "rules inactive draws zero")
	_expect(_draw(canvas, {}) == 0, "missing state draws zero")
	print("ROW_STATIC draw=9 lit=7 empty_silhouettes=0 dish_quads_per_slot=1 chrome_batches=2 pixels_time_invariant=true")


func _verify_slots_and_geometry() -> void:
	for maximum in [10, 11, 12]:
		for current in [0, 8, 9, 10, 11, 12]:
			if current > maximum:
				continue
			var state: Object = _state(current, maximum)
			var payload: Dictionary = _payload(state)
			var canvas := Recorder.new()
			var count: int = _draw(canvas, payload)
			var texts: Array[String] = []
			for call: Dictionary in canvas.calls:
				if call.has("text"):
					texts.append(call.text)
			_expect(texts.is_empty(), "no outer count or chip text %d/%d" % [current, maximum])
			_expect(count == current + 5, "lit player slots plus boss3 and two dish batches %d/%d count=%d" % [current, maximum, count])
			var layout: Dictionary = Row.build_side_layout(BOX, 1.0, OFFSET, SIZE, payload, "player")
			_expect(layout.slots == maximum and layout.icon_slots == maximum, "each maximum slot remains individually visible")
			_expect(not layout.has("compressed") and not layout.has("number_center"), "layout reserves no count or chip")
	for resolution: Vector2 in [Vector2(760, 750), Vector2(2020, 1246), Vector2(760, 400)]:
		var game: Dictionary = Layout.new().build_game_layout(resolution, 760.0, 750.0)
		var offset: Vector2 = game.game_offset
		var size: Vector2 = game.game_size
		var scale: float = size.x / 760.0
		var h: float = minf(maxf(30.0, floorf(41.0 * scale)), offset.y * 0.86)
		var box := Rect2(offset.x + (size.x - h * 3.585) * 0.5, maxf(2.0, (offset.y - h) * 0.5), h * 3.585, h)
		var payload: Dictionary = _payload(_state(12, 12))
		var player: Dictionary = Row.build_side_layout(box, scale, offset, size, payload, "player")
		var boss: Dictionary = Row.build_side_layout(box, scale, offset, size, payload, "boss")
		_expect(player.anchor.x < box.position.x and boss.anchor.x > box.end.x, "rows grow outwards")
		_expect(is_equal_approx(player.anchor.y, box.get_center().y) and is_equal_approx(boss.anchor.y, box.get_center().y), "row centers track board")
		for side_layout: Dictionary in [player, boss]:
			var geometry: Dictionary = Row.build_dish_geometry(side_layout)
			for point: Vector2 in geometry.points:
				_expect(point.x >= offset.x and point.x <= offset.x + size.x, "all dishes and rail caps stay inside playfield width")
		if resolution.x == 2020:
			_expect(float(player.height) > 30.0, "large viewport actually grows icons")
	var canvas := Recorder.new()
	_expect(Row.draw(canvas, BOX, 1.0, Vector2(0, 19), SIZE, _payload(_state())) == 0, "thin upper margin exits before rows")
	print("ROW_SLOTS boundaries=10,11,12 slots=maximum outer_text=0")


func _verify_envelopes_lod_rng() -> void:
	var state: Object = _state(6, 12)
	state.boss_current = 7
	state.boss_max = 7
	state.last_event = {"side": "player", "from": 7, "to": 6, "msec": BASE, "kind": "round"}
	Presentation.clear(0)
	seed(20260911)
	var expected: int = randi()
	seed(20260911)
	var before: int = Cache.get_bake_count()
	for elapsed in [100, 400, 650, 950, 1400]:
		var canvas := Recorder.new()
		var payload: Dictionary = _payload(state, BASE + elapsed, true)
		var count: int = _draw(canvas, payload)
		_expect(count == canvas.calls.size() and count <= 40 and count > 0, "round draw budget maximum12 elapsed=%d count=%d" % [elapsed, count])
		print("ROW_PHASE elapsed=%d draw=%d" % [elapsed, count])
		if elapsed == 100:
			_expect(Presentation.get_display_counts().player == 7, "roll holds from during shake")
		if elapsed == 1400:
			_expect(not bool(payload.envelope.animating) and Presentation.get_display_counts().player == 6, "expired event settles once")
	_expect(randi() == expected, "authoritative RNG snapshot unchanged")
	_expect(Cache.get_bake_count() == before, "draw never rebakes")
	# Maximum live density plus the complete extinguish FX is the true budget peak.
	for side: String in ["player", "boss"]:
		Presentation.clear(0)
		var dense: Object = _state(9 if side == "player" else 12, 12)
		dense.boss_current = 7 if side == "player" else 6
		dense.boss_max = 7
		dense.last_event = {"side": side, "from": 10 if side == "player" else 7,
			"to": 9 if side == "player" else 6, "msec": BASE, "kind": "round"}
		var dense_canvas := Recorder.new()
		var dense_count: int = _draw(dense_canvas, _payload(dense, BASE + 400, true))
		_expect(dense_count == dense_canvas.calls.size() and dense_count <= 40, "dense maximum12 chrome+flames+FX budget side=" + side)
		print("ROW_DENSE side=%s draw=%d budget=40" % [side, dense_count])
	# 양쪽 모두 12칸 전부 켜진 상한 스트레스(차감 중이라 from=12 유지): 불꽃 24 + 접시 배치 2 + 최대 FX 6 = 32.
	Presentation.clear(0)
	var maximum_pair: Object = _state(11, 12)
	maximum_pair.boss_current = 12
	maximum_pair.boss_max = 12
	maximum_pair.last_event = {"side": "player", "from": 12, "to": 11, "msec": BASE, "kind": "round"}
	var maximum_canvas := Recorder.new()
	var maximum_count: int = _draw(maximum_canvas, _payload(maximum_pair, BASE + 400, true))
	_expect(maximum_count == 32 and maximum_count == maximum_canvas.calls.size() and Row.DRAW_BUDGET == 40, "maximum pair uses 32 of the fixed 40 draw budget")
	print("ROW_MAXIMUM_PAIR draw=%d budget=40 headroom=%d" % [maximum_count, Row.DRAW_BUDGET - maximum_count])
	Presentation.clear(0)
	var full := Recorder.new()
	var payload: Dictionary = _payload(state, BASE + 400, true)
	var full_draws: int = _draw(full, payload)
	for cap in [60, 144]:
		Engine.max_fps = cap
		var reduced := Recorder.new()
		var draws: int = _draw(reduced, payload, 0.58)
		# 차감 중(400ms < 흔들림 250 + 소멸 300)이라 플레이어는 from=7 개가 켜져 있다: 7 + 보스 7 + 접시 배치 2.
		_expect(draws == 16 and draws < full_draws, "LOD keeps every lit flame and both dish batches cap=%d" % cap)
	Engine.max_fps = 90
	# High-index losses animate their individual slot through the same envelope.
	for remaining in [9, 10, 11]:
		Presentation.clear(0)
		state.player_current = remaining
		state.last_event = {"side": "player", "from": remaining + 1, "to": remaining, "msec": BASE, "kind": "round"}
		var shaking := Recorder.new()
		var still := Recorder.new()
		# 100ms is exactly a zero crossing of the position shake; sample off it.
		var overflow_payload: Dictionary = _payload(state, BASE + 113, true)
		var overflow_draws: int = _draw(shaking, overflow_payload)
		_draw(still, overflow_payload, 0.58)
		var moved := 0
		for index in range(shaking.calls.size()):
			if shaking.calls[index].has("points") and shaking.calls[index].points != still.calls[index].points:
				moved += 1
		_expect(overflow_draws <= 40 and moved == 1,
			"high-index deduction shakes its individual flame and honors LOD remaining=%d" % remaining)
		var extinguishing := Recorder.new()
		_expect(_draw(extinguishing, _payload(state, BASE + 400, true)) <= 40,
			"overflow extinguish budget remaining=%d" % remaining)
	Presentation.clear(0)
	state.player_current = 0
	# 0 event goes through the real Batch 1 duck-typed caller with no serve wait.
	state.last_event = {"side": "player", "from": 1, "to": 0, "msec": Time.get_ticks_msec(), "kind": "round"}
	_payload(state, Time.get_ticks_msec(), false)
	_expect(state.should_hold_final(Presentation.new()), "Batch1 should_hold_final calls exact zero-argument hook")
	_expect(not state.should_hold_final(Presentation.new(), Time.get_ticks_msec() + 901), "Batch1 900ms safety cap remains")
	Presentation.clear()
	_expect(not Presentation.is_final_extinguish_running(), "clear closes final hold")


func _verify_production_retention() -> void:
	Presentation.clear(0)
	var state: Object = _state()
	var score := Score.new()
	score.configure_ember_goal(7, 3)
	var board := Board.new()
	var flow := FlowStub.new()
	var round_state := RoundStub.new()
	round_state.waiting = false
	var registry := Registry.new()
	registry.entries = {"scoreboard_renderer": board, "ember_run_life_state": state,
		"match_score_state": score, "tower_ascent_flow_owner": flow, "round_flow_state": round_state}
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host := Host.new()
	canvas.add_child(host)
	var drawer := SceneDrawer.new()
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 0.0)
	for frame in range(120):
		drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, frame * 0.016)
	_expect(host.redraw_request_count == 1, "static same-key production frames publish once")
	print("ROW_RETAINED static_frames=121 redraw_request_count=%d" % host.redraw_request_count)
	state.player_max = 8
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.0)
	_expect(host.redraw_request_count == 2, "maximum-only change must invalidate retained pixels")
	var count: int = host.redraw_request_count
	state.boss_max = 4
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.1)
	_expect(host.redraw_request_count == count + 1, "boss maximum invalidates too")
	await process_frame
	await process_frame
	_expect(board.top_mini_renderer.last_ember_row_draw_count == 12, "retained render_to preserves all eleven args and row payload (7 + 3 lit flames + 2 dish batches)")
	# A stable score and event within one animation window: key is unchanged.
	state.player_current = 6
	state.last_event = {"side": "player", "from": 7, "to": 6, "msec": Time.get_ticks_msec(), "kind": "round"}
	round_state.waiting = true
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.2)
	count = host.redraw_request_count
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.3)
	_expect(host.redraw_request_count == count + 1, "animated extension keeps deduction advancing with unchanged state key")
	print("ROW_RETAINED animation_redraw_delta=%d" % (host.redraw_request_count - count))
	round_state.waiting = false
	count = host.redraw_request_count
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.4)
	_expect(host.redraw_request_count == count + 1, "animation ending publishes one settled frame")
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 2.5)
	_expect(host.redraw_request_count == count + 1, "settled state stops redrawing")
	flow.phase = "NODE_MODAL"
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 3.0)
	_expect(host.visible and host.is_presentation_visible(), "NODE_MODAL keeps the retained run HUD visible")
	flow.phase = "COMBAT"
	drawer.draw(canvas, {"width": 760.0}, registry, {}, Vector2(0, 19), SIZE, 3.1)
	await process_frame
	await process_frame
	_expect(board.top_mini_renderer.last_ember_row_draw_count == 0, "production top-mini thin-margin gate draws zero")
	score.reset()
	drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 3.2)
	await process_frame
	await process_frame
	_expect(board.top_mini_renderer.last_ember_row_draw_count == 0, "7-point mode suppresses row despite stale Ember state")
	canvas.free()


func _verify_dual_driver_banner() -> void:
	for missing_keys: Array in [["round_flow_state"], ["round_flow_state", "ember_run_life_state"]]:
		Presentation.clear(0)
		var state: Object = _state(1, 7)
		state.boss_current = 1
		state.last_ember_both = true
		var score := Score.new()
		score.configure_ember_goal(7, 3)
		var round_state := RoundStub.new()
		var registry := Registry.new()
		registry.cached_null_keys.assign(missing_keys)
		registry.entries = {"scoreboard_renderer": Board.new(), "ember_run_life_state": state,
			"match_score_state": score, "round_flow_state": round_state}
		var canvas := Node2D.new()
		root.add_child(canvas)
		canvas.add_child(Host.new())
		var drawer := SceneDrawer.new()
		# Production order, same frame: mini first, overlay second. Only cached
		# lookup is missing; raw instances are the exact same objects in both deps.
		drawer.draw(canvas, {"width": 760.0}, registry, {}, OFFSET, SIZE, 0.0)
		var overlay := Recorder.new()
		var now: int = Time.get_ticks_msec()
		var deps := {"ember_run_life_state": state, "round_state": round_state}
		var draws: int = Presentation.draw_overlay(overlay, 760.0, 750.0, {}, deps, now)
		var started: int = Presentation._banner_started_msec
		_expect(draws > 0 and started >= 0, "dual driver cached-only null must not consume the banner")
		Presentation.draw_overlay(overlay, 760.0, 750.0, {}, deps, now + 100)
		_expect(Presentation._banner_started_msec == started, "two drivers start the banner exactly once")
		var expired: int = Presentation.draw_overlay(overlay, 760.0, 750.0, {}, deps, now + 1600)
		_expect(expired == 0 and Presentation._banner_seen_both, "same last-ember state expires without replay")
		print("ROW_DUAL_DRIVER cached_null=%s first_draw=%d starts=%d expired_draw=%d" % [missing_keys, draws, 1 if started >= 0 else 0, expired])
		canvas.free()
	Presentation.clear(0)


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
