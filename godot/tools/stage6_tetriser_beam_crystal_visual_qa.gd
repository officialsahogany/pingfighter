extends SceneTree

# 배치 V2 실창(Vulkan) 픽셀 QA — stage6 테트리서 초인 광선 / 크리스탈 실드.
#
# 구조 GREEN 은 픽셀 증거가 아니다(GRT-045). 여기서는 760x750 실 해상도로
# 레이저 3단계와 크리스탈 실드 3상태를 각각 캡처하고, 밝은 픽셀 분포로
# "겹이 실제로 화면에 났는가"를 수치로 확인한다.
#
# 프레임 비용도 여기서 잰다. Node2D 는 queue_redraw 없이는 한 번만 그리므로
# 1프레임 표본은 콜드 아티팩트다. 냉간 진입(프리웜 없이 첫 draw)과 정상 상태
# (120프레임 평균)를 따로 기록한다.

const PlayfieldRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
const CrystalShieldState := preload("res://scripts/stages/stage6/stage6_tetriser_crystal_shield_state.gd")
const FxTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_fx_texture_cache.gd")

const VIEW := Vector2i(760, 750)
const BOSS_POS := Vector2(330.0, 25.0)
const BOSS_SIZE := Vector2(100.0, 40.0)
const LASER_TARGET := Vector2(380.0, 690.0)
const OUT_DIR := "d:/tmp/stage6_v2_qa"
const LIT_THRESHOLD := 0.35
const STEADY_FRAMES := 120
const WARMUP_FRAMES := 30

var _failed := false
var _canvas: Node2D = null
var _report: Array[String] = []


class ProbeCanvas:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}
	var draw_usec: int = 0

	func _draw() -> void:
		if renderer == null:
			return
		var start: int = Time.get_ticks_usec()
		renderer.draw(self, context, Vector2.ZERO, null)
		draw_usec = Time.get_ticks_usec() - start


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().find("headless") >= 0:
		print("stage6_tetriser_beam_crystal_visual_qa: pixel QA skipped under headless display server")
		print("stage6_tetriser_beam_crystal_visual_qa: ok")
		quit(0)
		return

	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_root().size = VIEW
	get_root().content_scale_size = VIEW
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.035, 1.0))

	# --- 냉간 진입 1: 스테이지 진입 프리웜 체인의 실제 비용.
	# 조각 캐시는 static 이라 프로세스당 한 번만 진짜로 차갑다. 그래서 이
	# 측정이 반드시 첫 번째여야 한다(뒤로 밀면 no-op 을 재게 된다).
	_expect(not FxTextureCache.is_prewarmed(), "fx texture cache must still be cold at QA start")
	var renderer: Object = PlayfieldRenderer.new()
	var prewarm_start: int = Time.get_ticks_usec()
	var guard: int = 0
	while not renderer.prewarm_assets_step() and guard < 64:
		guard += 1
	var prewarm_usec: int = Time.get_ticks_usec() - prewarm_start
	_report.append(
		"cold_prewarm_chain_usec=%d steps=%d (stage-entry bake of every fx fragment + shader load)"
			% [prewarm_usec, guard]
	)
	_expect(FxTextureCache.is_prewarmed(), "prewarm chain must bake every fx fragment")

	_canvas = ProbeCanvas.new()
	_canvas.renderer = renderer
	get_root().add_child(_canvas)

	# --- 냉간 진입 2: 프리웜 뒤 첫 전투 draw 프레임 비용.
	_canvas.context = _laser_context("firing", 0.25)
	_canvas.queue_redraw()
	await process_frame
	_report.append("cold_first_battle_draw_usec=%d (after prewarm; no bake in this frame)" % _canvas.draw_usec)

	# --- 레이저 3단계 캡처.
	var charging: Dictionary = await _capture("laser_charging", _laser_context("charging", 0.75), 8)
	var firing: Dictionary = await _capture("laser_firing", _laser_context("firing", 0.25), 4)
	var afterglow: Dictionary = await _capture("laser_afterglow", _laser_context("", 0.0), 2)

	_expect(int(charging.get("lit", 0)) > 0, "charging telegraph must light pixels")
	_expect(int(firing.get("lit", 0)) > 0, "firing beam must light pixels")
	_expect(
		int(firing.get("lit", 0)) > int(charging.get("lit", 0)),
		"firing must be brighter/wider than the charging telegraph (charging lit=%d firing lit=%d)"
			% [int(charging.get("lit", 0)), int(firing.get("lit", 0))]
	)
	_expect(int(afterglow.get("lit", 0)) > 0, "afterglow must still light pixels after the state machine goes idle")
	_expect(
		int(afterglow.get("lit", 0)) < int(firing.get("lit", 0)),
		"afterglow must be dimmer/narrower than firing (afterglow lit=%d firing lit=%d)"
			% [int(afterglow.get("lit", 0)), int(firing.get("lit", 0))]
	)

	# --- 레이저 겹을 완전히 걷어낸 뒤에 크리스탈을 캡처한다.
	# 잔광은 호스트 소유 타이머라 컨텍스트가 비어도 0.55초 더 산다. 그걸 남긴
	# 채로 실드를 재면 세로 빔 픽셀이 평균 반경을 끌어올린다(첫 실행 238px).
	# 이건 QA 격리 문제이지 런타임 결함이 아니다.
	_canvas.renderer.clear_transient_canvas_items()
	_canvas.context = _base_context()
	_canvas.queue_redraw()
	for _i in range(4):
		await process_frame
	var residue: Dictionary = await _capture("beam_teardown_residue", _base_context(), 3)
	_expect(
		int(residue.get("lit", 0)) == 0,
		"clear_transient_canvas_items must leave zero lit pixels before the crystal legs (found %d)"
			% int(residue.get("lit", 0))
	)

	# --- 크리스탈 실드 3상태 캡처.
	var forming_state: Object = CrystalShieldState.new()
	forming_state.start_activation(Vector2(380.0, 375.0))
	forming_state.update(0.6, _shield_update_context())
	var forming: Dictionary = await _capture("crystal_forming", _shield_context(forming_state), 6)

	var active_state: Object = CrystalShieldState.new()
	active_state.debug_start(Vector2(380.0, 375.0), true)
	var active: Dictionary = await _capture("crystal_active", _shield_context(active_state), 6)

	var hit_context: Dictionary = _shield_context(active_state)
	var hit_blocks: Array = []
	var raw_blocks: Array = hit_context.get("stage6_tetriser_crystal_shield_blocks", []) as Array
	for idx in range(raw_blocks.size()):
		var value: Variant = raw_blocks[idx]
		if not (value is Dictionary):
			continue
		var block: Dictionary = (value as Dictionary).duplicate(true)
		if idx < 3:
			block["evaporating"] = true
			block["alpha"] = 0.72
			block["size"] = float(block.get("size", 16.0)) * 1.45
		hit_blocks.append(block)
	hit_context["stage6_tetriser_crystal_shield_blocks"] = hit_blocks
	var hit: Dictionary = await _capture("crystal_hit", hit_context, 6)

	_expect(int(forming.get("lit", 0)) > 0, "forming shield must light pixels")
	_expect(int(active.get("lit", 0)) > 0, "active shield must light pixels")
	_expect(int(hit.get("lit", 0)) > 0, "hit shield must still light pixels while shards fly")

	# 실드 링 반경은 기존 픽셀 씰(165 +- 10)과 같은 방식으로 역산한다.
	var active_radius: float = float(active.get("mean_radius", -1.0))
	_expect(
		active_radius > 0.0 and absf(active_radius - CrystalShieldState.ORBIT_RADIUS) <= 12.0,
		"drawn active shield ring radius must stay on the %.0fpx orbit (measured %.1fpx)"
			% [CrystalShieldState.ORBIT_RADIUS, active_radius]
	)
	_report.append("crystal_active_mean_radius_px=%.1f (expected %.0f)" % [active_radius, CrystalShieldState.ORBIT_RADIUS])

	# --- 정상 상태 프레임 비용: 발사 중 120프레임.
	# 앞선 crystal 레그가 호스트를 free 했으므로 여기서 다시 지어진다. 그 재건
	# 프레임과 첫 GPU 업로드는 정상 상태가 아니라 콜드 아티팩트다(GRT 계열
	# "1프레임 표본 = 콜드"). 워밍업 프레임을 따로 기록하고 평균에서 뺀다.
	_canvas.context = _laser_context("firing", 0.25)
	var warmup_peak: int = 0
	for _i in range(WARMUP_FRAMES):
		_canvas.queue_redraw()
		await process_frame
		warmup_peak = maxi(warmup_peak, _canvas.draw_usec)
	_report.append(
		"host_rebuild_warmup_peak_usec=%d over %d frames (host reconstruction + first GPU upload)"
			% [warmup_peak, WARMUP_FRAMES]
	)
	var samples: Array[int] = []
	var total_usec: int = 0
	var peak_usec: int = 0
	for _i in range(STEADY_FRAMES):
		_canvas.queue_redraw()
		await process_frame
		samples.append(_canvas.draw_usec)
		total_usec += _canvas.draw_usec
		peak_usec = maxi(peak_usec, _canvas.draw_usec)
	samples.sort()
	var steady_avg: float = float(total_usec) / float(STEADY_FRAMES)
	var p95: int = samples[mini(samples.size() - 1, int(floor(float(samples.size()) * 0.95)))]
	_report.append(
		"steady_state_draw_usec avg=%.1f p95=%d peak=%d over %d frames (firing beam + hosts live)"
			% [steady_avg, p95, peak_usec, STEADY_FRAMES]
	)

	for line in _report:
		print("stage6_tetriser_beam_crystal_visual_qa: %s" % line)
	_finish()


func _finish() -> void:
	if _canvas != null:
		_canvas.queue_free()
	if _failed:
		quit(1)
		return
	print("stage6_tetriser_beam_crystal_visual_qa: ok")
	quit(0)


# 지정 컨텍스트를 몇 프레임 그린 뒤 캡처하고 밝은 픽셀 통계를 낸다.
# fx_host 는 call_deferred 로 붙으므로 최소 두 프레임이 필요하다.
func _capture(label: String, context: Dictionary, frames: int) -> Dictionary:
	_canvas.context = context
	for _i in range(maxi(3, frames)):
		_canvas.queue_redraw()
		await process_frame
	var texture := get_root().get_texture()
	if texture == null:
		_expect(false, "%s: viewport texture unavailable" % label)
		return {}
	var image := texture.get_image()
	if image == null or image.is_empty():
		_expect(false, "%s: viewport image unavailable" % label)
		return {}
	var path: String = "%s/%s.png" % [OUT_DIR, label]
	if image.save_png(path) != OK:
		_report.append("%s: capture path not writable (%s)" % [label, path])
	var center: Vector2 = _canvas.get_global_transform_with_canvas() * Vector2(380.0, 375.0)
	var scale_px: float = maxf(0.0001, _canvas.get_global_transform_with_canvas().get_scale().x)
	var lit: int = 0
	var radius_total: float = 0.0
	var brightness_total: float = 0.0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			var sum: float = color.r + color.g + color.b
			if sum <= LIT_THRESHOLD:
				continue
			lit += 1
			brightness_total += sum
			radius_total += Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
	var mean_radius: float = -1.0
	if lit > 0:
		mean_radius = (radius_total / float(lit)) / scale_px
	_report.append(
		"%s: lit_px=%d mean_brightness=%.3f mean_radius_px=%.1f -> %s"
			% [label, lit, (brightness_total / maxf(1.0, float(lit))), mean_radius, path]
	)
	return {"lit": lit, "mean_radius": mean_radius}


func _base_context() -> Dictionary:
	return {
		"boss_pos": BOSS_POS,
		"boss_paddle_size": BOSS_SIZE,
		"game_offset": Vector2.ZERO,
		"game_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"width": 760.0,
		"height": 750.0,
	}


func _laser_context(state: String, progress: float) -> Dictionary:
	var context: Dictionary = _base_context()
	if state == "":
		context["stage6_tetriser_laser"] = {}
		return context
	context["stage6_tetriser_laser"] = {
		"state": state,
		"progress": progress,
		"target": LASER_TARGET,
	}
	return context


func _shield_update_context() -> Dictionary:
	var context: Dictionary = _base_context()
	context["current_stage"] = 6
	context["player_score"] = 0
	return context


func _shield_context(shield: Object) -> Dictionary:
	var context: Dictionary = _base_context()
	context.merge(shield.get_actor_draw_context(), true)
	return context


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
