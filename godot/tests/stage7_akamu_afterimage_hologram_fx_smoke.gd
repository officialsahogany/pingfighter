extends SceneTree

# 배치 V3 — stage7 아카무 잔상 / 홀로그램 / 초고속 셰이더 FX 포커스 스모크.
#
# 덮는 것
#   1) 홀로그램 생성 -> 붕괴(증발 절단선 + Tween 섬광)
#   2) 초고속 진입 -> 이탈 (리본 스트리크 / 웨이크 / 환영)
#   3) 분신 생성(등장) -> 소멸
#   4) 생명주기 씰: 득점/서브/리셋/취소 경로(clear_transient_canvas_items,
#      reset)에서 잔여 0. **초고속 도중 라운드가 끝나는 경로를 포함한다.**
#   5) 프리웜 전 로딩 프레임에는 호스트가 소유권을 갖지 않는다(벡터 폴백 유지).
#
# 역레그(RED 반증): 환경변수 STAGE7_V3_COUNTERPROOF 에 채널 이름을 넣으면 그
# 채널의 페이로드만 비우고 **양성 단언은 그대로 둔다**. 그러면 그 단언이 RED 가
# 되는 것이 보인다 = 단언이 공허하지 않다는 증명.
#   STAGE7_V3_COUNTERPROOF=superspeed | hologram | clone | lifecycle
#
# 헤드리스 러너에는 실제 래스터가 없다. 픽셀 판정은 실창(Vulkan) 캡처 게이트가
# 따로 담당하고, 여기서는 노드/유니폼/생명주기 계약만 본다.

const Stage7AkamuPlayfieldRenderer := preload(
	"res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd"
)
const Stage7AkamuAfterimageFxHost := preload(
	"res://scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd"
)
const Stage7AkamuVfxTextureCache := preload(
	"res://scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd"
)
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

const COUNTERPROOF_ENV := "STAGE7_V3_COUNTERPROOF"
const HOST_NAME := "Stage7AkamuAfterimageFxHost"
const GLITCH_SHADER_PATH := "res://shaders/stage7_akamu_hologram_glitch.gdshader"
const LIGHT_SHADER_PATH := "res://shaders/stage7_akamu_afterimage.gdshader"
const RENDERER_SOURCE_PATH := "res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd"
const HOST_SOURCE_PATH := "res://scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd"

var _failures: Array[String] = []
var _counterproof := ""


class FakeCloneFrameSource:
	extends RefCounted

	var frame_texture: Texture2D = null
	var source_rect := Rect2(0.0, 0.0, 64.0, 64.0)

	func get_shadow_clone_frame_spec(_context: Dictionary) -> Dictionary:
		if frame_texture == null:
			return {}
		return {"texture": frame_texture, "source_rect": source_rect}


class FxDrawProbe:
	extends Node2D

	var renderer: Object = null
	var context: Dictionary = {}
	var shake_offset := Vector2.ZERO
	var draw_count := 0
	var underlay_count := 0

	func _draw() -> void:
		draw_count += 1
		renderer.draw_underlay(self, context, shake_offset)
		underlay_count += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_counterproof = OS.get_environment(COUNTERPROOF_ENV).strip_edges().to_lower()
	if _counterproof != "":
		print("stage7_akamu_afterimage_hologram_fx_smoke: counterproof leg = %s" % _counterproof)

	_verify_source_contracts()
	_verify_pso_coverage_seal()
	_verify_bake_ladder()

	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)

	var frame_source := FakeCloneFrameSource.new()
	frame_source.frame_texture = _build_frame_texture()

	var renderer: Object = Stage7AkamuPlayfieldRenderer.new()
	renderer.set_clone_sprite_source(frame_source)

	var probe := FxDrawProbe.new()
	probe.renderer = renderer
	probe.context = _build_context(true, true, true)
	viewport.add_child(probe)

	# ── 레그 0: 프리웜 전. 호스트는 만들어지지 않고 벡터 폴백이 유지된다.
	Stage7AkamuVfxTextureCache.debug_clear()
	Stage7AkamuAfterimageFxHost.debug_reset_static_cache()
	await _draw_frames(probe, 4)
	_expect(probe.draw_count > 0, "probe should execute a real CanvasItem draw pass")
	_expect(
		BattleFxRegistry.find_host(probe, HOST_NAME) == null,
		"pre-prewarm loading frames must not create the FX host (hot-path lazy init ban)"
	)

	# ── 레그 1: 프리웜 후 호스트가 세 채널을 가져간다.
	renderer.prewarm_assets()
	_expect(
		Stage7AkamuAfterimageFxHost.is_pipeline_ready(),
		"prewarm should leave both shaders and every baked fragment ready"
	)
	await _draw_frames(probe, 6)
	# 공용 스코프 부착이라 호스트는 캔버스 직계가 아니다. 레지스트리로 찾는다.
	var host: Node = BattleFxRegistry.find_host(probe, HOST_NAME)
	_expect(host != null, "prewarmed draw should attach the stage7 afterimage FX host")
	if host == null:
		_finish()
		return
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.get("children_built", false)), "host should build its node pool")
	_expect(bool(status.get("active", false)), "host should be visible while channels are live")
	_expect(
		bool(status.get("playfield_clip_active", false)),
		"host must clip to the 760x750 playfield (GRT-045)"
	)
	_expect(
		bool(status.get("layers_clipped_to_playfield", false)),
		"every FX layer must be parented under the playfield clip"
	)
	_expect(int(status.get("z_index", 0)) == Stage7AkamuAfterimageFxHost.Z_INDEX
		and not bool(status.get("z_as_relative", true)),
		"host z ordering should be absolute at the declared stage FX index")

	# 초고속: 시간축 스트리크 리본 + 웨이크 + 환영.
	_expect(
		bool(status.get("trail_ribbon_visible", false)),
		"superspeed entry should raise the time-axis streak ribbon"
	)
	_expect(
		int(status.get("trail_ribbon_point_count", 0)) >= 3,
		"streak ribbon should span the trail samples, not draw one quad per ghost"
	)
	_expect(
		bool(status.get("wake_streak_visible", false)),
		"dash wake should render as an ink quad instead of draw_line strokes"
	)
	_expect(
		bool(status.get("wake_sparks_emitting", false)),
		"dash wake should emit its speed sparks while dashing"
	)
	_expect(
		int(status.get("superspeed_ghost_visible_count", 0)) == 2,
		"both undelayed superspeed ghosts should render (delayed one must stay hidden)"
	)

	# 홀로그램 + 탈출 잔상.
	_expect(
		bool(status.get("hologram_body_visible", false)),
		"hologram scarecrow body should render through the glitch shader"
	)
	_expect(
		bool(status.get("hologram_halo_visible", false)),
		"hologram should carry its additive halo (light, not stroke)"
	)
	_expect(
		int(status.get("escape_ghost_visible_count", 0)) == 2,
		"both escape afterimages should render through the glitch shader"
	)

	# 분신: 등장 1 + 소멸 1, 각각 접지 발광을 동반한다.
	_expect(
		int(status.get("clone_body_visible_count", 0)) == 2,
		"emerging and dying clones should both render"
	)
	_expect(
		int(status.get("clone_glow_visible_count", 0)) == 2,
		"each clone should carry the identity ground glow that separates it from the real boss"
	)
	_verify_channel_uniforms(host)

	# ── 레그 2: 역레그(채널별 비활성). 페이로드를 비우면 그 채널이 사라진다.
	probe.context = _build_context(false, true, true)
	await _draw_frames(probe, 3)
	status = host.get_debug_status()
	_expect(
		not bool(status.get("trail_ribbon_visible", false))
			and not bool(status.get("wake_streak_visible", false))
			and int(status.get("superspeed_ghost_visible_count", 0)) == 0,
		"superspeed exit must drop the ribbon, wake, and every ghost"
	)
	_expect(
		bool(status.get("hologram_body_visible", false))
			and int(status.get("clone_body_visible_count", 0)) == 2,
		"disabling superspeed must not disturb the hologram or clone channels"
	)

	probe.context = _build_context(false, false, true)
	await _draw_frames(probe, 3)
	status = host.get_debug_status()
	_expect(
		not bool(status.get("hologram_body_visible", false))
			and not bool(status.get("hologram_halo_visible", false))
			and int(status.get("escape_ghost_visible_count", 0)) == 0,
		"hologram collapse must drop the body, halo, and escape ghosts"
	)
	# 허수아비가 사라진 프레임에 붕괴 섬광 Tween 이 한 번 걸린다.
	_expect(
		bool(status.get("collapse_flash_visible", false))
			or bool(status.get("collapse_tween_running", false)),
		"hologram disappearance should fire the Tween-driven collapse flash once"
	)

	probe.context = _build_context(false, false, false)
	await _draw_frames(probe, 3)
	status = host.get_debug_status()
	_expect(
		int(status.get("clone_body_visible_count", 0)) == 0
			and int(status.get("clone_glow_visible_count", 0)) == 0,
		"clone despawn must drop both the body and its ground glow"
	)

	# ── 레그 3: 생명주기 씰. **초고속 도중 라운드가 끝나는 경로**.
	probe.context = _build_context(true, true, true)
	await _draw_frames(probe, 3)
	status = host.get_debug_status()
	_expect(
		int(status.get("residual_visual_count", 0)) > 0,
		"lifecycle seal setup should leave live visuals before the round boundary"
	)
	# 득점/서브/라운드 재시작/리셋/취소가 전부 지나는 공용 정리 질의.
	if _counterproof != "lifecycle":
		renderer.clear_transient_canvas_items()
	await _advance(2)
	status = host.get_debug_status()
	_expect(
		int(status.get("residual_visual_count", 0)) == 0,
		"round cleanup during superspeed must leave zero residual afterimage/clone visuals"
	)
	_expect(
		not bool(status.get("collapse_tween_running", false)),
		"round cleanup must kill the collapse flash tween"
	)
	_expect(
		not bool(status.get("wake_sparks_emitting", false)),
		"round cleanup must stop the wake spark emitter"
	)
	_expect(
		int(status.get("trail_ribbon_point_count", 0)) == 0,
		"round cleanup must clear the streak ribbon points"
	)

	# 프로덕션 라운드 경계는 상태 소유자가 배열을 비운 뒤에도 계속 그린다
	# (clear_round_transients -> 빈 페이로드). 그 프레임에도 잔여가 없어야 한다.
	probe.context = _build_context(false, false, false)
	await _draw_frames(probe, 3)
	status = host.get_debug_status()
	_expect(
		int(status.get("residual_visual_count", 0)) == 0,
		"drawing with cleared state-owner payloads must leave zero residual FX visuals"
	)

	# reset() 도 같은 단일 질의를 지난다(스테이지 이탈 / result).
	probe.context = _build_context(true, true, true)
	await _draw_frames(probe, 3)
	renderer.reset()
	await _advance(2)
	status = host.get_debug_status()
	_expect(
		int(status.get("residual_visual_count", 0)) == 0,
		"renderer.reset() must leave zero residual FX visuals"
	)

	# ── 레그 4: 재활성 씰. 공용 FX 베이스의 tear_down 은 process_mode 를 끈다.
	# 다음 라운드의 첫 활성 sync_state 가 그것을 되돌리지 못하면 호스트는
	# 보이기만 하고 죽어 있다(파티클·Tween 정지).
	_expect(
		host.process_mode == Node.PROCESS_MODE_DISABLED,
		"tear_down should leave the shared-base host process-disabled"
	)
	probe.context = _build_context(true, true, true)
	await _draw_frames(probe, 3)
	_expect(
		host.process_mode == Node.PROCESS_MODE_INHERIT,
		"the next active sync_state must restore process mode after tear_down"
	)
	_expect(host.visible, "the reactivated host must become visible again")
	# 아래 두 줄은 재활성 시 sync_state 가 방출/가시성 플래그를 다시 세우는지
	# 만 본다. process_mode 결함은 관측하지 못한다 — 프로세스가 꺼져도 이
	# 플래그들은 참이고, 파티클이 실제로 도는지는 헤드리스에서 보이지 않는다.
	# 재활성 결함을 잡는 것은 위의 process_mode 단언 하나뿐이다(반증 확인).
	status = host.get_debug_status()
	_expect(
		int(status.get("residual_visual_count", 0)) > 0,
		"the reactivated host must draw live visuals again"
	)
	_expect(
		bool(status.get("wake_sparks_emitting", false)),
		"the reactivated host must resume its wake spark emitter"
	)

	# ── 레그 4b: 재활성 뒤 프로세스가 **실제로 도는가**.
	#
	# 위 두 줄이 못 잡는 축을 여기서 잡는다. 붕괴 Tween 은 `create_tween()` 으로
	# 만들어져 이 호스트에 바인드되므로 process_mode 가 꺼져 있으면 생성은 되지만
	# 경과가 0 에 멈춘다. 홀로그램을 내려 붕괴를 유발한 뒤 경과가 늘어나는지 본다.
	#
	# 역레그 `process_mode`: 재활성 직후 프로세스를 도로 꺼서 이 단언이 실제로
	# RED 가 되는 것을 보인다(단언이 공허하지 않다는 증명).
	probe.context = _build_context(true, false, true)
	await _draw_frames(probe, 2)
	status = host.get_debug_status()
	_expect(
		bool(status.get("collapse_tween_running", false)),
		"dropping the hologram after reactivation should start the collapse tween"
	)
	var elapsed_first: float = float(status.get("collapse_tween_elapsed", 0.0))
	# ⚠ 여기서부터는 `sync_state` 를 더 돌리지 않는다(`_advance`, 드로우 없음).
	# `sync_state` 는 활성 프레임마다 `set_active(true)` 로 process_mode 를
	# 복원하므로, 계속 그리면서 프로세스를 끄면 다음 프레임에 즉시 되살아나
	# 반증이 무효가 된다(1차 시도에서 실제로 그렇게 통과했다).
	# 이 구간의 유일한 변수는 process_mode 이고, Tween 은 드로우와 무관하게
	# 트리 틱으로 전진하므로 정상 레그는 그대로 늘어난다.
	if _counterproof == "process_mode":
		host.process_mode = Node.PROCESS_MODE_DISABLED
	await _advance(4)
	status = host.get_debug_status()
	var elapsed_second: float = float(status.get("collapse_tween_elapsed", 0.0))
	_expect(
		elapsed_second > elapsed_first,
		(
			"the reactivated host must actually tick — collapse tween elapsed must advance"
			+ " (%.4f -> %.4f)"
		) % [elapsed_first, elapsed_second]
	)

	viewport.queue_free()
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("stage7_akamu_afterimage_hologram_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _advance(frames: int) -> void:
	for _index in range(frames):
		await process_frame


# CanvasItem 은 큐가 걸린 프레임에만 다시 그린다. 호스트는 deferred add 라서
# 첫 드로 프레임에는 아직 트리 밖이다 — 프레임마다 다시 큐를 걸어야 소유권
# 이양이 실제로 일어난다.
func _draw_frames(probe: FxDrawProbe, frames: int) -> void:
	for _index in range(frames):
		probe.queue_redraw()
		await process_frame


# ------------------------------------------------------------- fixtures

func _build_frame_texture() -> Texture2D:
	# 보스 시트 대역. 가운데만 불투명해서 림/절단선 계산이 실제로 도는 형상.
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(8, 56):
		for x in range(8, 56):
			image.set_pixel(x, y, Color(0.85, 0.70, 0.55, 1.0))
	return ImageTexture.create_from_image(image)


func _build_context(superspeed: bool, hologram: bool, clones: bool) -> Dictionary:
	# 역레그: 지목된 채널만 비우고 양성 단언은 그대로 둔다 -> RED 가 나와야 한다.
	var superspeed_on := superspeed and _counterproof != "superspeed"
	var hologram_on := hologram and _counterproof != "hologram"
	var clones_on := clones and _counterproof != "clone"
	var context := {
		"current_stage": 7,
		"game_offset": Vector2(0.0, 0.0),
		"render_scale": 1.0,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"stage7_akamu_superspeed_active": superspeed_on,
		"stage7_akamu_superspeed_dash_direction": 1 if superspeed_on else 0,
		"stage7_akamu_superspeed_trails": [],
		"stage7_akamu_superspeed_afterimages": [],
		"stage7_akamu_superspeed_dark_particles": [],
		"stage7_akamu_afterimages": [],
		"stage7_akamu_hologram": {},
		"stage7_akamu_clones": [],
		"stage7_akamu_starpoint_drops": [],
		"stage7_akamu_starpoint_particles": [],
		"stage7_akamu_shurikens": [],
		"stage7_akamu_particles": [],
		"stage7_akamu_aura": {},
		"stage7_akamu_wind_aura": {},
	}
	if superspeed_on:
		context["stage7_akamu_superspeed_trails"] = [
			{"kind": "superspeed_trail", "center": Vector2(260.0, 120.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.70},
			{"kind": "superspeed_trail", "center": Vector2(310.0, 122.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.70},
			{"kind": "superspeed_trail", "center": Vector2(360.0, 124.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.70},
			{"kind": "superspeed_trail", "center": Vector2(410.0, 126.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.70},
		]
		context["stage7_akamu_superspeed_afterimages"] = [
			{"kind": "superspeed_ghost", "index": 0, "center": Vector2(400.0, 120.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.70, "delay_remaining_sec": 0.0},
			{"kind": "superspeed_ghost", "index": 1, "center": Vector2(370.0, 120.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.55, "delay_remaining_sec": 0.0},
			# 지연 중인 고스트는 그리면 안 된다.
			{"kind": "superspeed_ghost", "index": 2, "center": Vector2(340.0, 120.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.5, "alpha": 0.45, "delay_remaining_sec": 0.12},
		]
	if hologram_on:
		context["stage7_akamu_hologram"] = {
			"active": true,
			"center": Vector2(380.0, 220.0),
			"size": Vector2(100.0, 40.0),
			"visual_scale": 0.6,
			"alpha": 0.70,
			"remaining_sec": 0.30,
			"total_sec": 0.80,
		}
		context["stage7_akamu_afterimages"] = [
			{"kind": "escape", "index": 0, "center": Vector2(300.0, 300.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.6, "alpha": 0.80, "progress": 0.35},
			{"kind": "escape", "index": 1, "center": Vector2(340.0, 300.0), "size": Vector2(100.0, 40.0), "visual_scale": 0.6, "alpha": 0.60, "progress": 0.75},
		]
	if clones_on:
		context["stage7_akamu_clones"] = [
			{"id": 0, "center": Vector2(200.0, 430.0), "size": Vector2(110.0, 96.0), "alpha": 0.70, "phase": "emerging", "emerge_progress": 0.45, "death_progress": 0.0, "golden": false, "hop_offset": 0.0},
			{"id": 1, "center": Vector2(520.0, 430.0), "size": Vector2(110.0, 96.0), "alpha": 0.70, "phase": "dying", "emerge_progress": 1.0, "death_progress": 0.40, "golden": true, "hop_offset": 0.0},
		]
	return context


# --------------------------------------------------------------- verifies

# 유니폼이 실제로 실려 있는지 본다. 노드가 보이기만 하고 셰이더가 기본값이면
# 표현이 죽은 것이라 "보인다"는 단언만으로는 공허하다.
func _verify_channel_uniforms(host: Node) -> void:
	var hologram_body: Node = host.get_node_or_null(
		"AkamuAfterimagePlayfieldClip/AkamuHologramBody"
	)
	_expect(hologram_body != null, "hologram body sprite should exist under the playfield clip")
	if hologram_body == null:
		return
	var material := (hologram_body as Sprite2D).material as ShaderMaterial
	_expect(material != null and material.shader != null, "hologram body should carry the glitch shader")
	if material == null or material.shader == null:
		return
	_expect(
		material.shader.resource_path == GLITCH_SHADER_PATH,
		"hologram body must use the MIX glitch shader, not the ADD light shader"
	)
	var region_size: Variant = material.get_shader_parameter("region_uv_size")
	_expect(
		region_size is Vector2 and (region_size as Vector2).x > 0.0,
		"glitch shader must receive the normalized atlas region so it cannot bleed neighbouring cells"
	)
	_expect(
		float(material.get_shader_parameter("alpha_scale")) > 0.0,
		"hologram alpha envelope should reach the shader"
	)
	# 2026-09-25 묵선: 허깨비는 이제 먹 그림자다. 셰이더 기본값(찢김 0.5·스캔 0.45·시안 틴트)이 아니라
	# 호스트가 실은 값인지 본다: 찢김·스캔·색분리 0, 먹 틴트, 진홍 테 빛.
	_expect(
		is_zero_approx(float(material.get_shader_parameter("glitch")))
			and is_zero_approx(float(material.get_shader_parameter("scan_depth")))
			and is_zero_approx(float(material.get_shader_parameter("chroma_local"))),
		"the ink decoy must switch the hologram tear, scan and colour split off"
	)
	var decoy_tint: Variant = material.get_shader_parameter("tint")
	var decoy_hot: Variant = material.get_shader_parameter("hot_color")
	_expect(
		# 먹 틴트 휘도는 약 0.32(분신 가독성용으로 한 단계 밝힘), 옛 시안 홀로그램은 약 0.84.
		decoy_tint is Color and (decoy_tint as Color).get_luminance() < 0.45
			and (decoy_tint as Color).b < (decoy_tint as Color).r + 0.1,
		"the decoy body must be ink-dark, not the cyan hologram tint (got %s)" % str(decoy_tint)
	)
	_expect(
		decoy_hot is Color and (decoy_hot as Color).r > (decoy_hot as Color).b + 0.4,
		"the decoy rim light must be crimson (got %s)" % str(decoy_hot)
	)

	var ribbon: Node = host.get_node_or_null(
		"AkamuAfterimagePlayfieldClip/AkamuSuperspeedTrailRibbon"
	)
	_expect(ribbon is Line2D, "superspeed trail should be a Line2D streak ribbon")
	if ribbon is Line2D:
		var ribbon_material := (ribbon as Line2D).material as ShaderMaterial
		# 2026-10-05: 극정호신 꼬리는 금빛 가산 광원이 아니라 은은한 어두운 보라 먹(MIX)이다.
		_expect(
			ribbon_material != null
				and ribbon_material.shader != null
				and ribbon_material.shader.resource_path == GLITCH_SHADER_PATH,
			"trail ribbon must be MIX ink on the body shader, not the ADD light shader"
		)
		_expect(
			(ribbon as Line2D).texture_mode == Line2D.LINE_TEXTURE_STRETCH,
			"trail ribbon must stretch its streak texture along the motion axis"
		)
		if ribbon_material != null:
			var ribbon_tint: Variant = ribbon_material.get_shader_parameter("tint")
			_expect(
				ribbon_tint is Color and (ribbon_tint as Color).get_luminance() < 0.2
					and (ribbon_tint as Color).b > (ribbon_tint as Color).g + 0.08
					and (ribbon_tint as Color).r > (ribbon_tint as Color).g,
				"trail ribbon ink must be dark purple, not gold (got %s)" % str(ribbon_tint)
			)
			var ribbon_alpha: Variant = ribbon_material.get_shader_parameter("alpha_scale")
			_expect(
				(ribbon_alpha is float or ribbon_alpha is int) and float(ribbon_alpha) <= 0.6,
				"trail ribbon ink must stay subtle (got %s)" % str(ribbon_alpha)
			)
	var wake: Node = host.get_node_or_null(
		"AkamuAfterimagePlayfieldClip/AkamuSuperspeedDashWake"
	)
	_expect(wake is Sprite2D, "dash wake should be a sprite quad")
	if wake is Sprite2D:
		var wake_material := (wake as Sprite2D).material as ShaderMaterial
		_expect(
			wake_material != null
				and wake_material.shader != null
				and wake_material.shader.resource_path == GLITCH_SHADER_PATH,
			"dash wake must be MIX ink like the ribbon"
		)

	var clone_glow: Node = host.get_node_or_null(
		"AkamuAfterimagePlayfieldClip/AkamuCloneGroundGlow0"
	)
	_expect(clone_glow is Sprite2D, "clone ground glow sprite should exist")
	if clone_glow is Sprite2D:
		var glow_material := (clone_glow as Sprite2D).material as ShaderMaterial
		_expect(
			glow_material != null
				and glow_material.shader != null
				and glow_material.shader.resource_path == LIGHT_SHADER_PATH,
			"clone identity glow must be additive light, not a stroke"
		)


func _verify_source_contracts() -> void:
	_expect(
		ResourceLoader.exists(GLITCH_SHADER_PATH),
		"MIX body shader must exist: %s" % GLITCH_SHADER_PATH
	)
	_expect(
		ResourceLoader.exists(LIGHT_SHADER_PATH),
		"ADD light shader must exist: %s" % LIGHT_SHADER_PATH
	)

	var glitch_source := FileAccess.get_file_as_string(GLITCH_SHADER_PATH)
	var light_source := FileAccess.get_file_as_string(LIGHT_SHADER_PATH)
	_expect(
		glitch_source.find("render_mode blend_mix") >= 0,
		"body shader must stay MIX so ghosts still occlude"
	)
	_expect(
		light_source.find("render_mode blend_add") >= 0,
		"light shader must stay ADD"
	)
	# GRT-065: ADD 에 rgb x alpha 를 넣으면 빛이 alpha 제곱으로 죽는다.
	_expect(
		light_source.find("COLOR = vec4(col * v_modulate.rgb, alpha * v_modulate.a);") >= 0,
		"ADD output must not premultiply rgb by alpha (GRT-065)"
	)
	# 아틀라스 셀 누출 차단.
	_expect(
		glitch_source.find("region_uv_min") >= 0 and glitch_source.find("sample_local") >= 0,
		"body shader must clamp every displaced sample to its own atlas region"
	)

	var host_source := FileAccess.get_file_as_string(HOST_SOURCE_PATH)
	_expect(
		host_source.find("clip_contents = true") >= 0,
		"FX host must clip through Control.clip_contents"
	)
	_expect(
		host_source.find("_playfield_clip.clip_children") < 0,
		"clip_children mask clipping is banned for ADD sprites (GRT-045 ledger note)"
	)
	# 셰이크 위치를 시드로 쓰지 않는다.
	_expect(
		host_source.find("31.0 + float(int(entry.get(\"id\", slot))) * 1.93") >= 0,
		"clone glitch seed must come from the stable entity id, not the shake position"
	)
	_expect(
		host_source.find("_apply_params(material, ") >= 0
			and host_source.find("for key_value in params:") >= 0,
		"per-frame uniform bundles must iterate const dictionaries (no draw-path allocation)"
	)

	var renderer_source := FileAccess.get_file_as_string(RENDERER_SOURCE_PATH)
	_expect(
		renderer_source.find("_sync_afterimage_fx_host(") >= 0,
		"playfield renderer must route the three channels through the FX host"
	)
	_expect(
		renderer_source.find("if not fx_host_owns_channels:") >= 0,
		"vector primitive fallback must be skipped while the FX host owns the channels"
	)
	_expect(
		renderer_source.find("AfterimageFxHost.is_pipeline_ready()") >= 0,
		"host must not be created before its shaders and baked fragments are ready"
	)


func _verify_pso_coverage_seal() -> void:
	for shader_path in [GLITCH_SHADER_PATH, LIGHT_SHADER_PATH]:
		_expect(
			BattlePsoPrewarmer.SHADER_PSO_COVERAGE.has(shader_path),
			"every res://shaders/*.gdshader must declare its prewarm owner: %s" % shader_path
		)
	var prewarmer_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_pso_prewarmer.gd"
	)
	_expect(
		prewarmer_source.find("_prewarm_stage7_akamu_afterimage_shader_states()") >= 0,
		"staged PSO draw must dispatch the stage7 afterimage shader states"
	)
	# GRT-035: 형제 배치가 스텝을 추가하면 WARMUP_DRAW_STEPS 리터럴 고정 검사는
	# 이 씰과 무관하게 RED 가 된다. 계약은 "스테이지7 이 자기 스텝을 새로 만들지
	# 않고 기존 stage7 스텝에 올라탄다"이므로 owner 문자열을 직접 본다.
	for shader_path in [GLITCH_SHADER_PATH, LIGHT_SHADER_PATH]:
		_expect(
			String(BattlePsoPrewarmer.SHADER_PSO_COVERAGE.get(shader_path, "")) == "battle_pso.step23_stage7",
			"stage7 afterimage prewarm must ride the existing stage7 step, not add a new one: %s" % shader_path
		)


func _verify_bake_ladder() -> void:
	Stage7AkamuVfxTextureCache.debug_clear()
	Stage7AkamuAfterimageFxHost.debug_reset_static_cache()
	_expect(
		not Stage7AkamuAfterimageFxHost.is_pipeline_ready(),
		"cleared pipeline should report not ready"
	)
	var steps := 0
	while not Stage7AkamuAfterimageFxHost.prewarm_assets_step():
		steps += 1
		if steps > 32:
			break
	_expect(
		Stage7AkamuAfterimageFxHost.is_pipeline_ready(),
		"afterimage prewarm should finish within bounded steps"
	)
	# 베이크 사다리가 셰이더 로드보다 앞선다.
	_expect(
		Stage7AkamuVfxTextureCache.get_texture(Stage7AkamuVfxTextureCache.KEY_SPEED_STREAK) != null
			and Stage7AkamuVfxTextureCache.get_texture(
				Stage7AkamuVfxTextureCache.KEY_SOFT_GLOW
			) != null,
		"speed streak and soft glow fragments must be baked by the ladder"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
