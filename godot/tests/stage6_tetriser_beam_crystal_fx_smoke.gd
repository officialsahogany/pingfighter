extends SceneTree

# 배치 V2 — stage6 테트리서 초인 광선 / 크리스탈 실드 모듈러 FX 씰.
#
# 덮는 것
#   1) 절차 베이크 조각과 셰이더가 프리웜에서 준비된다(그리기 전에).
#   2) 레이저 충전 / 발사 / 잔광 3단계가 서로 다른 겹 구성으로 간다.
#      잔광은 상태 기계에 없는 연출 전용 단계라 호스트가 소유한다.
#   3) 크리스탈 실드 형성 / 활성 / 피격 증발 / 소멸이 겹으로 반영된다.
#   4) 생명주기: 득점·서브·리셋·취소가 지나는 clear_transient_canvas_items 뒤에
#      호스트 노드가 캔버스에 남지 않는다.
#   5) 렌더러가 렌더링 계약을 지킨다: 둘레 스트로크(draw_line/draw_arc/
#      draw_rect 테두리) 없이 채움 쿼드로만 그린다.
#
# 역레그(반증 레그): 호스트를 비활성으로 두면 같은 단언이 RED 가 되는지 보인다.
# 씰이 공허-GREEN 이 아님을 같은 파일에서 증명한다.
#
# 헤드리스에서는 셰이더 컴파일이 일어나지 않는다. 여기서 재는 것은 구조 계약
# (겹 존재/가시성/파라미터/수명)이고, 픽셀은 실창 캡처 게이트가 따로 본다.

const PlayfieldRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd")
const BeamFxHost := preload("res://scripts/stages/stage6/stage6_tetriser_beam_fx_host.gd")
const CrystalFxHost := preload("res://scripts/stages/stage6/stage6_tetriser_crystal_fx_host.gd")
const FxTextureCache := preload("res://scripts/stages/stage6/stage6_tetriser_fx_texture_cache.gd")
const CrystalShieldState := preload("res://scripts/stages/stage6/stage6_tetriser_crystal_shield_state.gd")

const BOSS_POS := Vector2(330.0, 25.0)
const BOSS_SIZE := Vector2(100.0, 40.0)
const LASER_TARGET := Vector2(380.0, 690.0)

var _failures: Array[String] = []


# 렌더러의 draw_* 는 반드시 캔버스의 `_draw()` 안에서 돌아야 한다. 바깥에서
# 부르면 Godot 이 "Drawing is only allowed inside this node's `_draw()`" 를
# 뱉고, 그건 러너가 심각 오류로 잡는다(프로덕션 경로와 같은 규칙).
class ProbeCanvas:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}

	func _draw() -> void:
		if renderer == null:
			return
		renderer.draw(self, context, Vector2.ZERO, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_prewarm_bakes_before_draw()
	await _verify_beam_three_phase_layers()
	await _verify_beam_reverse_leg_is_red_when_inactive()
	await _verify_crystal_shield_layers()
	await _verify_crystal_shatter_burst()
	await _verify_host_lifecycle_cleanup()
	_verify_renderer_has_no_stroke_outlines()
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("stage6_tetriser_beam_crystal_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# --- 1) 프리웜 -------------------------------------------------------------

func _verify_prewarm_bakes_before_draw() -> void:
	var renderer: Object = PlayfieldRenderer.new()
	var guard: int = 0
	while not renderer.prewarm_assets_step() and guard < 64:
		guard += 1
	_expect(guard < 64, "renderer prewarm step chain must terminate")
	_expect(FxTextureCache.is_prewarmed(), "stage6 fx texture cache must be prewarmed by the renderer step chain")
	for role in FxTextureCache.BAKE_STEPS:
		_expect(
			FxTextureCache.get_texture(String(role)) != null,
			"baked fx fragment must exist for role %s" % String(role)
		)
	var status: Dictionary = renderer.get_imagegen_asset_status()
	_expect(
		bool(status.get("stage6_tetriser_beam_shader_ready", false)),
		"beam shader must load in prewarm (res://shaders/stage6_tetriser_beam.gdshader)"
	)
	_expect(
		bool(status.get("stage6_tetriser_crystal_shader_ready", false)),
		"crystal shader must load in prewarm (res://shaders/stage6_tetriser_crystal.gdshader)"
	)
	_expect(
		int(status.get("stage6_tetriser_beam_layer_count", 0)) >= 9,
		"beam host must declare at least 9 distinct layers, got %d" % int(status.get("stage6_tetriser_beam_layer_count", 0))
	)


# --- 2) 레이저 3단계 -------------------------------------------------------

func _verify_beam_three_phase_layers() -> void:
	var renderer: Object = PlayfieldRenderer.new()
	renderer.prewarm_assets()
	var canvas: ProbeCanvas = _make_probe_canvas(renderer)

	# 충전 예고
	await _draw_frame(canvas, _laser_context("charging", 0.6))
	await _draw_frame(canvas, _laser_context("charging", 0.6))
	var charging: Dictionary = renderer.get_beam_fx_host_debug_status()
	_expect(bool(charging.get("built", false)), "beam host must build its layers on the charging frame")
	_expect(String(charging.get("phase", "")) == "charging", "charging laser state must drive the charging phase")
	_expect(bool(charging.get("core_visible", false)), "charging must show the core layer")
	_expect(bool(charging.get("halo_visible", false)), "charging must show the halo layer")
	_expect(bool(charging.get("inrush_emitting", false)), "charging must run the inrush telegraph particles")
	_expect(not bool(charging.get("ember_emitting", true)), "charging must not run the afterglow embers")
	_expect(
		int(charging.get("layer_count", 0)) >= 9,
		"beam host bridge must hold at least 9 layers, got %d" % int(charging.get("layer_count", 0))
	)
	_expect(bool(charging.get("clip_contents", false)), "beam host must clip to the playfield rect (GRT-045)")

	# 발사
	await _draw_frame(canvas, _laser_context("firing", 0.25))
	var firing: Dictionary = renderer.get_beam_fx_host_debug_status()
	_expect(String(firing.get("phase", "")) == "firing", "firing laser state must drive the firing phase")
	_expect(bool(firing.get("ground_visible", false)), "firing must show the ground reflection layer")
	_expect(bool(firing.get("muzzle_visible", false)), "firing must show the muzzle bloom")
	_expect(bool(firing.get("impact_visible", false)), "firing must show the impact bloom")
	_expect(bool(firing.get("muzzle_burst_emitting", false)), "firing must fire the muzzle burst particles")
	_expect(bool(firing.get("impact_scatter_emitting", false)), "firing must fire the impact scatter particles")
	_expect(not bool(firing.get("inrush_emitting", true)), "firing must stop the charge inrush particles")

	# 잔광 — 상태 기계는 idle 로 떨어지지만 호스트가 자기 타이머로 이어 붙인다.
	await _draw_frame(canvas, _laser_context("", 0.0))
	var afterglow: Dictionary = renderer.get_beam_fx_host_debug_status()
	_expect(String(afterglow.get("phase", "")) == "afterglow", "an idle laser state right after firing must run the afterglow phase")
	_expect(bool(afterglow.get("ember_emitting", false)), "afterglow must run the drifting ember layer")
	_expect(
		float(afterglow.get("afterglow_remaining", 0.0)) > 0.0,
		"afterglow must retain a positive remaining window"
	)

	renderer.clear_transient_canvas_items()
	canvas.queue_free()


# --- 3) 역레그 -------------------------------------------------------------

# 같은 단언을 비활성 호스트에 걸면 RED 가 되어야 한다. 하나라도 통과하면
# 위의 GREEN 이 공허하다는 뜻이다.
func _verify_beam_reverse_leg_is_red_when_inactive() -> void:
	var host: Node = BeamFxHost.new()
	BeamFxHost.prewarm_assets()
	get_root().add_child(host)
	await process_frame
	host.sync_state(_beam_host_state("firing", 0.3), true)
	await process_frame
	var live: Dictionary = host.get_debug_status()
	_expect(bool(live.get("core_visible", false)), "reverse-leg control: an active beam host must show its core")

	host.set_active(false)
	var dead: Dictionary = host.get_debug_status()
	var would_have_passed: Array[String] = []
	if bool(dead.get("core_visible", false)):
		would_have_passed.append("core_visible")
	if bool(dead.get("halo_visible", false)):
		would_have_passed.append("halo_visible")
	if bool(dead.get("ground_visible", false)):
		would_have_passed.append("ground_visible")
	if bool(dead.get("muzzle_burst_emitting", false)):
		would_have_passed.append("muzzle_burst_emitting")
	if bool(dead.get("impact_scatter_emitting", false)):
		would_have_passed.append("impact_scatter_emitting")
	if bool(dead.get("visible", false)):
		would_have_passed.append("visible")
	_expect(
		would_have_passed.is_empty(),
		"reverse leg: a deactivated beam host must fail every layer assertion, but these still passed: %s"
			% ", ".join(would_have_passed)
	)
	print(
		"stage6_tetriser_beam_crystal_fx_smoke: reverse leg RED output = %s"
			% JSON.stringify({
				"core_visible": dead.get("core_visible", null),
				"halo_visible": dead.get("halo_visible", null),
				"ground_visible": dead.get("ground_visible", null),
				"muzzle_burst_emitting": dead.get("muzzle_burst_emitting", null),
				"impact_scatter_emitting": dead.get("impact_scatter_emitting", null),
				"visible": dead.get("visible", null),
			})
	)
	host.queue_free()


# --- 4) 크리스탈 실드 ------------------------------------------------------

func _verify_crystal_shield_layers() -> void:
	var renderer: Object = PlayfieldRenderer.new()
	renderer.prewarm_assets()
	var canvas: ProbeCanvas = _make_probe_canvas(renderer)

	# 형성(freeze) 단계
	var shield: Object = CrystalShieldState.new()
	shield.start_activation(BOSS_POS + BOSS_SIZE * 0.5)
	shield.update(0.4, _shield_update_context())
	await _draw_frame(canvas, _shield_context(shield))
	await _draw_frame(canvas, _shield_context(shield))
	var forming: Dictionary = renderer.get_crystal_fx_host_debug_status()
	_expect(bool(forming.get("built", false)), "crystal host must build on the forming frame")
	_expect(bool(forming.get("clip_contents", false)), "crystal host must clip to the playfield rect (GRT-045)")
	_expect(
		int(forming.get("block_sprite_pool", 0)) >= CrystalShieldState.BLOCK_COUNT,
		"crystal host sprite pool must cover all %d shield blocks" % CrystalShieldState.BLOCK_COUNT
	)
	_expect(bool(forming.get("formation_band_visible", false)), "forming must show the filled formation band")
	_expect(bool(forming.get("formation_sweep_visible", false)), "forming must show the formation progress sweep")
	_expect(
		int(forming.get("visible_block_count", 0)) == CrystalShieldState.BLOCK_COUNT,
		"forming must show every shield block, got %d" % int(forming.get("visible_block_count", 0))
	)

	# 활성 단계 — 형성 띠는 꺼지고 결정만 남는다.
	var active_shield: Object = CrystalShieldState.new()
	active_shield.debug_start(BOSS_POS + BOSS_SIZE * 0.5, true)
	await _draw_frame(canvas, _shield_context(active_shield))
	var active: Dictionary = renderer.get_crystal_fx_host_debug_status()
	_expect(not bool(active.get("formation_band_visible", true)), "an active shield must drop the formation band")
	_expect(
		int(active.get("visible_block_count", 0)) == CrystalShieldState.BLOCK_COUNT,
		"an active shield must keep every block lit, got %d" % int(active.get("visible_block_count", 0))
	)

	# 소멸 — 블록이 사라지면 호스트도 꺼진다.
	var empty_context: Dictionary = _shield_context(active_shield)
	empty_context["stage6_tetriser_crystal_shield_blocks"] = []
	await _draw_frame(canvas, empty_context)
	var spent: Dictionary = renderer.get_crystal_fx_host_debug_status()
	_expect(not bool(spent.get("visible", true)), "a spent shield must hide the crystal host")
	_expect(
		int(spent.get("visible_block_count", 1)) == 0,
		"a spent shield must clear every lit block"
	)

	renderer.clear_transient_canvas_items()
	canvas.queue_free()


func _verify_crystal_shatter_burst() -> void:
	var host: Node = CrystalFxHost.new()
	CrystalFxHost.prewarm_assets()
	get_root().add_child(host)
	await process_frame

	var intact: Array = [_crystal_block(Vector2(380.0, 210.0), Vector2(34.0, 110.0), 1.0, false)]
	host.sync_state(_crystal_host_state(intact), true)
	await process_frame
	var before: Dictionary = host.get_debug_status()
	_expect(not bool(before.get("shard_emitting", true)), "an intact shield must not emit shatter shards")
	_expect(int(before.get("tracked_evaporating", -1)) == 0, "an intact shield must track zero evaporating blocks")

	var hit: Array = [_crystal_block(Vector2(380.0, 210.0), Vector2(34.0, 110.0), 0.8, true)]
	host.sync_state(_crystal_host_state(hit), true)
	await process_frame
	var after: Dictionary = host.get_debug_status()
	_expect(bool(after.get("shard_emitting", false)), "a freshly evaporating block must fire a shard burst")
	_expect(int(after.get("tracked_evaporating", 0)) == 1, "the host must track the evaporating block once")

	# 같은 블록이 계속 증발 중이면 버스트를 다시 쏘지 않는다(중복 폭발 방지).
	var emitter_pool: int = int(after.get("shard_emitter_count", 0))
	host.sync_state(_crystal_host_state([_crystal_block(Vector2(380.0, 210.0), Vector2(34.0, 110.0), 0.4, true)]), true)
	await process_frame
	var again: Dictionary = host.get_debug_status()
	_expect(
		int(again.get("tracked_evaporating", 0)) == 1,
		"a still-evaporating block must not be re-tracked as a new hit"
	)
	_expect(emitter_pool > 0, "the host must own a shard emitter pool")

	host.queue_free()


# --- 5) 생명주기 -----------------------------------------------------------

func _verify_host_lifecycle_cleanup() -> void:
	var renderer: Object = PlayfieldRenderer.new()
	renderer.prewarm_assets()
	var canvas: ProbeCanvas = _make_probe_canvas(renderer)

	var context: Dictionary = _laser_context("firing", 0.3)
	var shield: Object = CrystalShieldState.new()
	shield.debug_start(BOSS_POS + BOSS_SIZE * 0.5, true)
	context.merge(_shield_context(shield), true)
	await _draw_frame(canvas, context)
	await _draw_frame(canvas, context)
	_expect(
		canvas.get_node_or_null("Stage6TetriserBeamFxHost") != null,
		"the beam host must be attached to the battle canvas while firing"
	)
	_expect(
		canvas.get_node_or_null("Stage6TetriserCrystalFxHost") != null,
		"the crystal host must be attached to the battle canvas while the shield is up"
	)

	# 득점 / 서브 대기 / 라운드 재시작 / 리셋 / 취소가 지나는 훅.
	renderer.clear_transient_canvas_items()
	await process_frame
	await process_frame
	_expect(
		canvas.get_node_or_null("Stage6TetriserBeamFxHost") == null,
		"clear_transient_canvas_items must free the beam host (logical invisibility is not enough)"
	)
	_expect(
		canvas.get_node_or_null("Stage6TetriserCrystalFxHost") == null,
		"clear_transient_canvas_items must free the crystal host (logical invisibility is not enough)"
	)

	# reset() 은 라운드 사이 훅이다. 노드를 유지하되 반드시 꺼야 한다.
	await _draw_frame(canvas, context)
	await _draw_frame(canvas, context)
	renderer.reset()
	var beam_after_reset: Dictionary = renderer.get_beam_fx_host_debug_status()
	var crystal_after_reset: Dictionary = renderer.get_crystal_fx_host_debug_status()
	_expect(not bool(beam_after_reset.get("visible", true)), "reset must deactivate the beam host")
	_expect(not bool(crystal_after_reset.get("visible", true)), "reset must deactivate the crystal host")

	renderer.clear_transient_canvas_items()
	await process_frame
	canvas.queue_free()


# --- 6) 렌더링 계약 --------------------------------------------------------

# 사용자 확정 규칙: "이펙트는 선 금지, 빛으로". 레이저/크리스탈 구간에서
# draw_line / draw_arc / 테두리 draw_rect 가 다시 들어오면 RED.
func _verify_renderer_has_no_stroke_outlines() -> void:
	var source: String = FileAccess.get_file_as_string(
		"res://scripts/stages/stage6/stage6_tetriser_playfield_renderer.gd"
	)
	_expect(source != "", "renderer source must be readable")
	for section in [
		["func _draw_laser(", "func _draw_emp("],
		["func _draw_crystal_shield(", "func get_imagegen_asset_status("],
	]:
		var start: int = source.find(String(section[0]))
		var finish: int = source.find(String(section[1]))
		_expect(start >= 0 and finish > start, "renderer section %s must be locatable" % String(section[0]))
		if start < 0 or finish <= start:
			continue
		var body: String = source.substr(start, finish - start)
		for banned in ["draw_line(", "draw_arc(", "draw_rect(", "draw_polyline("]:
			_expect(
				not body.contains(banned),
				"%s section must not fall back to stroke outlines (%s)" % [String(section[0]), banned]
			)
		_expect(
			body.contains("draw_primitive("),
			"%s section must draw filled textured quads via draw_primitive (GRT-066)" % String(section[0])
		)


# --- 픽스처 ---------------------------------------------------------------

func _make_probe_canvas(renderer: Object) -> ProbeCanvas:
	var canvas := ProbeCanvas.new()
	canvas.renderer = renderer
	get_root().add_child(canvas)
	return canvas


func _draw_frame(canvas: ProbeCanvas, context: Dictionary) -> void:
	canvas.context = context
	canvas.queue_redraw()
	await process_frame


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


func _beam_host_state(laser_state: String, progress: float) -> Dictionary:
	return {
		"laser_state": laser_state,
		"progress": progress,
		"origin": BOSS_POS + Vector2(BOSS_SIZE.x * 0.5, BOSS_SIZE.y),
		"target": LASER_TARGET,
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"quality_scale": 1.0,
	}


func _crystal_host_state(blocks: Array) -> Dictionary:
	return {
		"blocks": blocks,
		"center": BOSS_POS + BOSS_SIZE * 0.5,
		"radius": CrystalShieldState.ORBIT_RADIUS,
		"formation_progress": 1.0,
		"freeze_active": false,
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"quality_scale": 1.0,
	}


func _crystal_block(position: Vector2, source: Vector2, alpha: float, evaporating: bool) -> Dictionary:
	return {
		"position": position,
		"source": source,
		"size": CrystalShieldState.BLOCK_SIZE,
		"color": Color(0.55, 0.90, 1.0),
		"alpha": alpha,
		"evaporating": evaporating,
	}


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
