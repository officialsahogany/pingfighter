extends Node2D

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")

const HOST_NAME := "LoadingInkHazeHost"
const HOST_Z_INDEX := 2850
const INK_BODY_PATH := "res://assets/ui/loading/hwangyeok_ink_body_l1_v1.png"
const INK_TENDRIL_PATH := "res://assets/ui/loading/hwangyeok_ink_tendril_l2_v1.png"
const INK_WISP_PATH := "res://assets/ui/loading/hwangyeok_ink_wisp_l3_v1.png"
const INK_COLOR := Color(0.30, 0.32, 0.38, 1.0)
# Preserve the authored cool ink polarity and reveal more of its internal alpha
# gradation instead of lifting the whole screen toward flat gray fog.
const HAZE_VISIBILITY_GAIN := 1.36
const L1_UPPER_MAX_ALPHA := 0.22
const L1_SOURCE_MAX_ALPHA := 0.70
const L2_MAX_ALPHA := 0.78
const L3_MAX_ALPHA := 0.34
const COPY_PROTECTION_BUFFER_PX := 24.0
# 도움말 보호선(화면 ~89%)은 "여기까지 그려도 안전하다"는 상한이지 구도가 아니다.
# 보호선까지 먹을 채우면 바닥에 눌어붙어 읽히므로, 실제 소멸선은 화면 높이의
# 이 비율에서 끝낸다. 종단선 아래 쿼드는 그대로 두고 화면공간에서만 잘라내며,
# 페더 / 웨이브 / 상승 스팬 / 발원 램프도 같은 비율로 함께 올라간다.
const COMPOSITION_TERMINAL_RATIO := 0.66
const TERMINAL_FEATHER_PX := 128.0
const TERMINAL_WAVE_AMPLITUDE_PX := 36.0
const TERMINAL_WAVE_PERIOD_PX := 520.0
# The boot loading composition has no help copy. Spend that free lower band on
# a deeper origin and a wider vertical read, while the battle path keeps the
# conservative copy-protection profile above.
const BOOT_COPY_PROTECTION_BUFFER_PX := 12.0
const BOOT_TERMINAL_FEATHER_PX := TERMINAL_FEATHER_PX
const BOOT_TERMINAL_WAVE_AMPLITUDE_PX := TERMINAL_WAVE_AMPLITUDE_PX
# A missed render frame must not turn wall-clock time into a large texture
# teleport on the next frame. At 30 FPS or better this is a no-op; longer
# stalls are queued and caught up through bounded steps instead of being shown
# as one discontinuous jump.
const MAX_VISUAL_STEP_SECONDS := 1.0 / 30.0
const VISUAL_CATCHUP_RATE := 1.5
const L1_DOMAIN_WARP_STRENGTH := 0.012
const L1_RISE_EXPANSION := 0.085
const L1_RISE_DISSIPATION := 0.45
const L1_SOURCE_TOP_RATIO := 0.45
const L1_SOURCE_FULL_RATIO := 0.60
const L1_SOURCE_WIDTH_RATIO := 0.86
const L1_SOURCE_DOMAIN_WARP_STRENGTH := 0.016
const L1_SOURCE_RISE_EXPANSION := 0.040
const L1_SOURCE_SCROLL_PHASE_PX := 317.0
const PREWARM_ASSET_PATHS := [
	INK_BODY_PATH,
	INK_TENDRIL_PATH,
	INK_WISP_PATH,
]
const PLAIN_CLIPPED_SHADER_HEADER := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float haze_elapsed = 0.0;
uniform float haze_warp_strength = 0.0;
uniform float haze_rise_expansion = 0.0;
uniform float haze_rise_dissipation = 0.0;
uniform float haze_rise_span_px = 720.0;
uniform bool haze_origin_ramp_enabled = false;
uniform vec2 haze_origin_ramp_px = vec2(0.0, 1.0);
uniform bool haze_mask_enabled = false;
uniform sampler2D haze_mask : filter_linear, repeat_disable;
uniform vec4 haze_mask_rect_px = vec4(0.0, 0.0, 1.0, 1.0);
uniform float haze_mask_outside_alpha = 1.0;
uniform float haze_mask_inside_alpha = 1.0;
"""
const PLAIN_CLIPPED_SHADER_FRAGMENT_TAIL := """
	vec2 haze_uv = UV;
	float haze_screen_rise = 1.0 - clamp(SCREEN_UV.y, 0.0, 1.0);
	float haze_expand = 1.0 + haze_rise_expansion * haze_screen_rise;
	haze_uv.x = 0.5 + (haze_uv.x - 0.5) / haze_expand;
	vec2 haze_warp_primary = vec2(
		sin(haze_uv.y * 6.28318530718 + haze_elapsed * 0.23),
		cos(haze_uv.x * 6.28318530718 - haze_elapsed * 0.17)
	);
	vec2 haze_warp_secondary = vec2(
		sin(haze_uv.y * 12.56637061436 - haze_elapsed * 0.13 + 1.9),
		cos(haze_uv.x * 12.56637061436 + haze_elapsed * 0.19 + 4.1)
	);
	haze_uv += (haze_warp_primary + haze_warp_secondary * 0.45) * haze_warp_strength;
	haze_uv.x = clamp(haze_uv.x, 0.0, 1.0);
	vec4 tex = texture(TEXTURE, haze_uv);
	float haze_shape_alpha = 1.0;
	if (haze_rise_dissipation > 0.001) {
		float haze_rise_t = clamp(
			(screen_clip_max_px.y - screen_px.y) / max(haze_rise_span_px, 1.0),
			0.0,
			1.0
		);
		haze_shape_alpha *= 1.0 - haze_rise_t * haze_rise_dissipation;
	}
	if (haze_origin_ramp_enabled) {
		float haze_origin_t = clamp(
			(screen_px.y - haze_origin_ramp_px.x) / max(haze_origin_ramp_px.y - haze_origin_ramp_px.x, 1.0),
			0.0,
			1.0
		);
		haze_shape_alpha *= haze_origin_t * haze_origin_t * (3.0 - 2.0 * haze_origin_t);
	}
	float haze_mask_alpha = 1.0;
	if (haze_mask_enabled) {
		vec2 mask_uv = (screen_px - haze_mask_rect_px.xy) / haze_mask_rect_px.zw;
		float motif_alpha = 0.0;
		if (all(greaterThanEqual(mask_uv, vec2(0.0))) && all(lessThan(mask_uv, vec2(1.0)))) {
			// The authored RGB is flat 26; only alpha contains the brushwork.
			motif_alpha = texture(haze_mask, mask_uv).a;
		}
		haze_mask_alpha = mix(haze_mask_outside_alpha, haze_mask_inside_alpha, motif_alpha);
	}
	COLOR = vec4(tex.rgb * COLOR.rgb, tex.a * COLOR.a * screen_clip_edge_fade * haze_shape_alpha * haze_mask_alpha);
}
"""

static var _plain_clipped_shader: Shader = null
const MENU_PREFER_LIVE_VIEWPORT := true
static var _menu_handoff: Dictionary = {}

var _l1: Sprite2D = null
var _l1_source: Sprite2D = null
var _l2a: Sprite2D = null
var _l2b: Sprite2D = null
var _l3: Sprite2D = null
var _l1_material: ShaderMaterial = null
var _l1_source_material: ShaderMaterial = null
var _l3_material: ShaderMaterial = null
var _l2a_material: ShaderMaterial = null
var _l2b_material: ShaderMaterial = null
var _resolved_view_size := Vector2.ZERO
var _protection_y := 0.0
var _terminal_feather_px := TERMINAL_FEATHER_PX
var _terminal_wave_amp_px := TERMINAL_WAVE_AMPLITUDE_PX
var _terminal_wave_period_px := TERMINAL_WAVE_PERIOD_PX
var _canvas_to_framebuffer := Transform2D.IDENTITY
var _composition_terminal_y := 0.0
var _composition_scale := 1.0
var _l1_source_top_y := 0.0
var _l1_source_full_y := 0.0
var _visual_elapsed_seconds := 0.0
var _last_source_elapsed_seconds := -1.0
var _absorbed_stall_seconds := 0.0
var _pending_visual_seconds := 0.0
var _fade_alpha := 0.0
var _boot_lightweight := false
var _menu_mask_rect := Rect2()
var _menu_mask_outside_alpha := 1.0
var _menu_mask_inside_alpha := 1.0


# Single-use value handoff. No Node/material references survive scene teardown.
func publish_menu_handoff(loading_elapsed: float) -> void:
	_menu_handoff = {
		"loading_elapsed": loading_elapsed,
		"view_size": _resolved_view_size,
		"visual_elapsed_seconds": _visual_elapsed_seconds,
		"last_source_elapsed_seconds": _last_source_elapsed_seconds,
		"pending_visual_seconds": _pending_visual_seconds,
		"absorbed_stall_seconds": _absorbed_stall_seconds,
	}


static func clear_menu_handoff() -> void:
	_menu_handoff = {}


static func consume_menu_handoff() -> Dictionary:
	var handoff := _menu_handoff
	clear_menu_handoff()
	return handoff


func seed_menu_visual_clock(handoff: Dictionary) -> void:
	_visual_elapsed_seconds = float(handoff.get("visual_elapsed_seconds", 0.0))
	_last_source_elapsed_seconds = float(handoff.get("last_source_elapsed_seconds", 0.0))
	_pending_visual_seconds = float(handoff.get("pending_visual_seconds", 0.0))
	_absorbed_stall_seconds = float(handoff.get("absorbed_stall_seconds", 0.0))


static func prewarm_assets(boot_lightweight: bool = false) -> void:
	_get_plain_clipped_shader()
	_load_texture_for_prewarm(INK_BODY_PATH, "L1 body")
	if boot_lightweight:
		return
	_load_texture_for_prewarm(INK_TENDRIL_PATH, "L2 tendril")
	_load_texture_for_prewarm(INK_WISP_PATH, "L3 wisp")
	WritheEmberMaterial.prewarm()
	WritheEmberMaterial.prewarm_screen_clipped()


static func prewarm_assets_threaded_step(cursor: int, boot_lightweight: bool = false) -> Dictionary:
	var asset_count := 1 if boot_lightweight else PREWARM_ASSET_PATHS.size()
	var next_cursor := clampi(cursor, 0, asset_count)
	if next_cursor < asset_count:
		var path := str(PREWARM_ASSET_PATHS[next_cursor])
		var label := str(["L1 body", "L2 tendril", "L3 wisp"][next_cursor])
		var result := ProjectResourceLoader.prewarm_texture_threaded_step(
			path,
			"LoadingInkHazeHost: missing %s texture" % label,
			"LoadingInkHazeHost: failed to load %s texture" % label,
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
			false,
			true
		)
		if not bool(result.get("done", false)):
			return {"done": false, "cursor": next_cursor}
		next_cursor += 1
		# Keep each texture handoff to one rendered frame. Even a cache hit should
		# not batch all resource/material setup into the loading animation frame.
		if next_cursor < asset_count:
			return {"done": false, "cursor": next_cursor}
	_get_plain_clipped_shader()
	if not boot_lightweight:
		WritheEmberMaterial.prewarm()
		WritheEmberMaterial.prewarm_screen_clipped()
	return {"done": true, "cursor": next_cursor}


static func resolve_stage(elapsed_sec: float, force_settled: bool) -> Dictionary:
	var elapsed := maxf(0.0, elapsed_sec)
	var l1_alpha := 1.0
	var l1_scale := 1.0
	var l2_alpha := 1.0
	var l3_alpha := 1.0
	if not force_settled:
		if elapsed < 0.10:
			var drop_t := _smoothstep(elapsed / 0.10)
			l1_alpha = lerpf(0.0, 0.22, drop_t)
			l1_scale = lerpf(0.55, 0.78, _ease_out_cubic(elapsed / 0.10))
		elif elapsed < 0.38:
			var bloom_t := (elapsed - 0.10) / 0.28
			l1_alpha = lerpf(0.22, 1.0, _smoothstep(bloom_t))
			l1_scale = lerpf(0.78, 1.0, _ease_out_cubic(bloom_t))
		l2_alpha = _smoothstep((elapsed - 0.16) / 0.22)
		l3_alpha = _smoothstep((elapsed - 0.24) / 0.14)
	return {
		"l1_alpha": l1_alpha,
		"l1_scale": l1_scale,
		"l2_alpha": l2_alpha,
		"l3_alpha": l3_alpha,
		"l1_scroll_y": elapsed * 14.0,
		"l1_source_scroll_y": L1_SOURCE_SCROLL_PHASE_PX + elapsed * 18.0,
		"l2a_scroll_y": elapsed * 26.0,
		"l2b_scroll_y": elapsed * 22.0,
		"l3_scroll_y": elapsed * 40.0,
		"l1_sway_x": sin(elapsed * 0.031 * TAU) * 26.0,
		"l2a_sway_x": sin(elapsed * 0.053 * TAU + 1.90) * 18.0,
		"l2b_sway_x": sin(elapsed * 0.041 * TAU + 4.10) * 22.0,
		"l3_sway_x": sin(elapsed * 0.083 * TAU + 3.30) * 12.0,
		"l1_breath": _resolve_breath(elapsed, 0.047, 0.14, 0.00),
		"l2a_breath": _resolve_breath(elapsed, 0.071, 0.18, 1.90),
		"l2b_breath": _resolve_breath(elapsed, 0.061, 0.18, 4.10),
		"l3_breath": _resolve_breath(elapsed, 0.109, 0.22, 3.30),
	}


func _init() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = HOST_Z_INDEX
	# 전역 물리 보간이 켜진 상태에서 같은 프레임에 (0,0)에서 최종 위치로
	# 옮기면 첫 로딩 프레임에 중앙 유령이 생긴다. 이 호스트는 렌더러 시계로만
	# 움직이는 정적 오버레이라 보간할 이유가 없다.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func show_loading(
	view_size: Vector2,
	elapsed_seconds: float,
	force_settled: bool = false,
	boot_lightweight: bool = false,
	fade_alpha: float = 1.0,
	prefer_live_viewport: bool = false,
	smooth_visual_time: bool = true
) -> void:
	view_size = _resolve_view_size(view_size, prefer_live_viewport)
	_resolved_view_size = view_size
	var view_scale := LoadingCameoCatalog.get_view_scale(view_size)
	var protection_buffer_px := BOOT_COPY_PROTECTION_BUFFER_PX if boot_lightweight else COPY_PROTECTION_BUFFER_PX
	var terminal_feather_px := BOOT_TERMINAL_FEATHER_PX if boot_lightweight else TERMINAL_FEATHER_PX
	var terminal_wave_amp_px := BOOT_TERMINAL_WAVE_AMPLITUDE_PX if boot_lightweight else TERMINAL_WAVE_AMPLITUDE_PX
	_canvas_to_framebuffer = _resolve_canvas_to_framebuffer_transform()
	_protection_y = LoadingCameoCatalog.get_copy_band_y(view_size) - protection_buffer_px * view_scale
	_composition_terminal_y = resolve_composition_terminal_y(view_size, _protection_y)
	_composition_scale = resolve_composition_scale(view_size, _protection_y)
	_terminal_feather_px = terminal_feather_px * view_scale * _composition_scale
	_terminal_wave_amp_px = terminal_wave_amp_px * view_scale * _composition_scale
	_terminal_wave_period_px = TERMINAL_WAVE_PERIOD_PX * view_scale
	var visual_elapsed := _resolve_visual_elapsed(elapsed_seconds) if smooth_visual_time else maxf(0.0, elapsed_seconds)
	var state := resolve_stage(visual_elapsed, force_settled)
	var global_fade := clampf(fade_alpha, 0.0, 1.0)
	_fade_alpha = global_fade
	_boot_lightweight = boot_lightweight
	var any_visible := false

	var body_texture := ProjectResourceLoader.get_cached_texture(INK_BODY_PATH)
	if body_texture != null:
		_ensure_l1(body_texture)
		var l1_scale := float(state.get("l1_scale", 1.0))
		var l1_size := Vector2(view_size.x * 0.92, view_size.y * 1.55) * l1_scale
		_sync_plain_layer(
			_l1,
			body_texture,
			Vector2(view_size.x * 0.46 + float(state.get("l1_sway_x", 0.0)) * view_scale, 0.0),
			l1_size,
			float(state.get("l1_scroll_y", 0.0)),
			L1_UPPER_MAX_ALPHA * HAZE_VISIBILITY_GAIN * float(state.get("l1_alpha", 0.0)) * float(state.get("l1_breath", 1.0)) * global_fade,
			visual_elapsed,
			L1_DOMAIN_WARP_STRENGTH,
			L1_RISE_EXPANSION,
			L1_RISE_DISSIPATION,
			view_size.y * _composition_scale,
			false,
			Vector2.ZERO
		)
		_l1_source_top_y = view_size.y * L1_SOURCE_TOP_RATIO * _composition_scale
		_l1_source_full_y = view_size.y * L1_SOURCE_FULL_RATIO * _composition_scale
		# L1 원본은 정사각형이다. 하부 창 높이로 눌러 담으면 먹 덩어리가 가로 띠로
		# 찌그러지므로 정사각 비율을 유지하고, 하부 한정은 화면공간 알파 램프만 맡는다.
		var source_size := Vector2.ONE * view_size.x * L1_SOURCE_WIDTH_RATIO * l1_scale
		_sync_plain_layer(
			_l1_source,
			body_texture,
			Vector2(view_size.x * 0.46 + float(state.get("l1_sway_x", 0.0)) * view_scale * 0.65, 0.0),
			source_size,
			float(state.get("l1_source_scroll_y", 0.0)),
			L1_SOURCE_MAX_ALPHA * HAZE_VISIBILITY_GAIN * float(state.get("l1_alpha", 0.0)) * float(state.get("l1_breath", 1.0)) * global_fade,
			visual_elapsed + 2.70,
			L1_SOURCE_DOMAIN_WARP_STRENGTH,
			L1_SOURCE_RISE_EXPANSION,
			0.0,
			view_size.y * _composition_scale,
			true,
			Vector2(_l1_source_top_y, _l1_source_full_y)
		)
		any_visible = _l1.visible or _l1_source.visible
	else:
		_hide_sprite(_l1)
		_hide_sprite(_l1_source)

	if not boot_lightweight:
		var tendril_texture := ProjectResourceLoader.get_cached_texture(INK_TENDRIL_PATH)
		if tendril_texture != null:
			_ensure_l2_sprites(tendril_texture)
			_sync_writhe_layer(
				_l2a,
				_l2a_material,
				tendril_texture,
				Vector2(view_size.x * 0.27 + float(state.get("l2a_sway_x", 0.0)) * view_scale, 0.0),
				Vector2(view_size.x * 0.46, view_size.y * 1.35),
				float(state.get("l2a_scroll_y", 0.0)),
				L2_MAX_ALPHA * HAZE_VISIBILITY_GAIN * float(state.get("l2_alpha", 0.0)) * float(state.get("l2a_breath", 1.0)) * global_fade,
				visual_elapsed + 1.90
			)
			_sync_writhe_layer(
				_l2b,
				_l2b_material,
				tendril_texture,
				Vector2(view_size.x * 0.71 + float(state.get("l2b_sway_x", 0.0)) * view_scale, 0.0),
				Vector2(view_size.x * 0.40, view_size.y * 1.35),
				float(state.get("l2b_scroll_y", 0.0)),
				L2_MAX_ALPHA * HAZE_VISIBILITY_GAIN * float(state.get("l2_alpha", 0.0)) * float(state.get("l2b_breath", 1.0)) * global_fade,
				visual_elapsed + 4.10
			)
			any_visible = any_visible or _l2a.visible or _l2b.visible
		else:
			_hide_sprite(_l2a)
			_hide_sprite(_l2b)

		var wisp_texture := ProjectResourceLoader.get_cached_texture(INK_WISP_PATH)
		if wisp_texture != null:
			_ensure_l3(wisp_texture)
			# 우하단 카메오 감쇠는 별도 풀스크린 마스크 대신 폭을 줄이고 왼쪽으로
			# 편향해 해결한다. 하단 보호는 모든 레이어에 같은 클램프를 쓴다.
			_sync_plain_layer(
				_l3,
				wisp_texture,
				Vector2(view_size.x * 0.45 + float(state.get("l3_sway_x", 0.0)) * view_scale, 0.0),
				Vector2(view_size.x * 0.86, view_size.y * 1.70),
				float(state.get("l3_scroll_y", 0.0)),
				L3_MAX_ALPHA * HAZE_VISIBILITY_GAIN * float(state.get("l3_alpha", 0.0)) * float(state.get("l3_breath", 1.0)) * global_fade,
				visual_elapsed,
				0.0,
				0.0,
				0.0,
				view_size.y * _composition_scale,
				false,
				Vector2.ZERO
			)
			any_visible = any_visible or _l3.visible
		else:
			_hide_sprite(_l3)
	else:
		_hide_sprite(_l2a)
		_hide_sprite(_l2b)
		_hide_sprite(_l3)
	visible = any_visible


func hide_loading() -> void:
	clear_menu_morph()
	visible = false
	_resolved_view_size = Vector2.ZERO
	_protection_y = 0.0
	_canvas_to_framebuffer = Transform2D.IDENTITY
	_composition_terminal_y = 0.0
	_composition_scale = 1.0
	_reset_visual_clock()
	for sprite in [_l1, _l1_source, _l2a, _l2b, _l3]:
		_hide_sprite(sprite)


func tear_down() -> void:
	hide_loading()
	for sprite in [_l1, _l1_source, _l2a, _l2b, _l3]:
		if sprite == null or not is_instance_valid(sprite):
			continue
		sprite.texture = null
		sprite.material = null
	_l1 = null
	_l1_source = null
	_l2a = null
	_l2b = null
	_l3 = null
	_l1_material = null
	_l1_source_material = null
	_l3_material = null
	_l2a_material = null
	_l2b_material = null


func get_debug_state() -> Dictionary:
	var visible_count := 0
	for sprite in [_l1, _l1_source, _l2a, _l2b, _l3]:
		if sprite != null and is_instance_valid(sprite) and sprite.visible:
			visible_count += 1
	return {
		"menu_mask_rect": _menu_mask_rect,
		"menu_mask_outside_alpha": _menu_mask_outside_alpha,
		"menu_mask_inside_alpha": _menu_mask_inside_alpha,
		"visible": visible,
		"fade_alpha": _fade_alpha,
		"boot_lightweight": _boot_lightweight,
		"stage": resolve_stage(_visual_elapsed_seconds, false),
		"l1_scroll_y": _l1.region_rect.position.y if _l1 != null else 0.0,
		"l1_source_scroll_y": _l1_source.region_rect.position.y if _l1_source != null else 0.0,
		"l1_shader_elapsed": _l1_material.get_shader_parameter("haze_elapsed") if _l1_material != null else 0.0,
		"l1_source_shader_elapsed": _l1_source_material.get_shader_parameter("haze_elapsed") if _l1_source_material != null else 0.0,
		"sprite_count": _count_valid_sprites(),
		"visible_sprite_count": visible_count,
		"resolved_view_size": _resolved_view_size,
		"protection_y": _protection_y,
		"terminal_feather_px": _terminal_feather_px,
		"terminal_wave_amp_px": _terminal_wave_amp_px,
		"terminal_wave_period_px": _terminal_wave_period_px,
		"canvas_to_framebuffer_scale": _canvas_to_framebuffer.get_scale(),
		"composition_terminal_y": _composition_terminal_y,
		"composition_scale": _composition_scale,
		"clip_max_framebuffer_y": canvas_y_to_framebuffer(_canvas_to_framebuffer, _composition_terminal_y),
		"l1_source_top_y": _l1_source_top_y,
		"l1_source_full_y": _l1_source_full_y,
		"visual_elapsed_seconds": _visual_elapsed_seconds,
		"last_source_elapsed_seconds": _last_source_elapsed_seconds,
		"absorbed_stall_seconds": _absorbed_stall_seconds,
		"pending_visual_seconds": _pending_visual_seconds,
		"physics_interpolation_off": physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"l1_material_id": _l1_material.get_instance_id() if _l1_material != null else 0,
		"l1_source_material_id": _l1_source_material.get_instance_id() if _l1_source_material != null else 0,
		"l3_material_id": _l3_material.get_instance_id() if _l3_material != null else 0,
		"l2a_material_id": _l2a_material.get_instance_id() if _l2a_material != null else 0,
		"l2b_material_id": _l2b_material.get_instance_id() if _l2b_material != null else 0,
		"l1_alpha": _l1.self_modulate.a if _l1 != null else 0.0,
		"l1_source_alpha": _l1_source.self_modulate.a if _l1_source != null else 0.0,
		"l2a_alpha": _l2a.self_modulate.a if _l2a != null else 0.0,
		"l2b_alpha": _l2b.self_modulate.a if _l2b != null else 0.0,
		"l3_alpha": _l3.self_modulate.a if _l3 != null else 0.0,
		"opaque_bottom_y": _protection_y,
	}


func get_visual_elapsed_seconds() -> float:
	return _visual_elapsed_seconds


# MT-B only uses the boot plain-clipped layers. No particle targets or motif
# draw node: these uniforms retain moving smoke inside the authored silhouette.
func sync_menu_morph(mask: Texture2D, canvas_rect: Rect2, outside_alpha: float, inside_alpha: float) -> void:
	_menu_mask_rect = _canvas_to_framebuffer * canvas_rect
	_menu_mask_outside_alpha = clampf(outside_alpha, 0.0, 1.0)
	_menu_mask_inside_alpha = clampf(inside_alpha, 0.0, 1.0)
	for shader_material in [_l1_material, _l1_source_material]:
		if shader_material == null:
			continue
		shader_material.set_shader_parameter("haze_mask_enabled", mask != null)
		shader_material.set_shader_parameter("haze_mask", mask)
		shader_material.set_shader_parameter("haze_mask_rect_px", Vector4(_menu_mask_rect.position.x, _menu_mask_rect.position.y, _menu_mask_rect.size.x, _menu_mask_rect.size.y))
		shader_material.set_shader_parameter("haze_mask_outside_alpha", _menu_mask_outside_alpha)
		shader_material.set_shader_parameter("haze_mask_inside_alpha", _menu_mask_inside_alpha)
		# Reveal the whole authored footprint as the outer smoke clears. Keep
		# scroll/position/scale untouched; only extend the old clipping boundary.
		var full_terminal := maxf(_composition_terminal_y, canvas_rect.end.y + _terminal_feather_px + _terminal_wave_amp_px)
		var terminal := lerpf(_composition_terminal_y, full_terminal, 1.0 - _menu_mask_outside_alpha)
		shader_material.set_shader_parameter("screen_clip_max_px", Vector2(100000.0, canvas_y_to_framebuffer(_canvas_to_framebuffer, terminal)))


func clear_menu_morph() -> void:
	_menu_mask_rect = Rect2()
	_menu_mask_outside_alpha = 1.0
	_menu_mask_inside_alpha = 1.0
	for shader_material in [_l1_material, _l1_source_material]:
		if shader_material != null:
			shader_material.set_shader_parameter("haze_mask_enabled", false)
			shader_material.set_shader_parameter("haze_mask", null)


func _ensure_l1(texture: Texture2D) -> void:
	if _l1 == null:
		_l1 = _create_plain_sprite("InkL1")
		_l1_material = _l1.material as ShaderMaterial
	if _l1_source == null:
		_l1_source = _create_plain_sprite("InkL1Source")
		_l1_source_material = _l1_source.material as ShaderMaterial
	_l1.texture = texture
	_l1_source.texture = texture


func _ensure_l2_sprites(texture: Texture2D) -> void:
	if _l2a == null:
		_l2a = _create_region_sprite("InkL2a")
		_l2a_material = WritheEmberMaterial.build_screen_clipped_material("hwangyeok_ink_haze")
		_l2a.material = _l2a_material
	if _l2b == null:
		_l2b = _create_region_sprite("InkL2b")
		_l2b_material = WritheEmberMaterial.build_screen_clipped_material("hwangyeok_ink_haze")
		_l2b.material = _l2b_material
	_l2a.texture = texture
	_l2b.texture = texture


func _ensure_l3(texture: Texture2D) -> void:
	if _l3 == null:
		_l3 = _create_plain_sprite("InkL3")
		_l3_material = _l3.material as ShaderMaterial
	_l3.texture = texture


func _create_plain_sprite(sprite_name: String) -> Sprite2D:
	var sprite := _create_region_sprite(sprite_name)
	var material := ShaderMaterial.new()
	material.shader = _get_plain_clipped_shader()
	sprite.material = material
	return sprite


func _create_region_sprite(sprite_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = sprite_name
	sprite.centered = true
	sprite.region_enabled = true
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.visible = false
	add_child(sprite)
	return sprite


func _sync_plain_layer(
	sprite: Sprite2D,
	texture: Texture2D,
	center: Vector2,
	target_size: Vector2,
	scroll_y: float,
	alpha: float,
	shader_elapsed: float,
	warp_strength: float,
	rise_expansion: float,
	rise_dissipation: float,
	rise_span_px: float,
	origin_ramp_enabled: bool,
	origin_ramp_px: Vector2
) -> void:
	_sync_geometry(sprite, texture, center, target_size, scroll_y, alpha)
	var material := sprite.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("haze_elapsed", shader_elapsed)
		material.set_shader_parameter("haze_warp_strength", warp_strength)
		material.set_shader_parameter("haze_rise_expansion", rise_expansion)
		material.set_shader_parameter("haze_rise_dissipation", rise_dissipation)
		# 아래 두 값은 셰이더에서 `screen_px`(프레임버퍼 픽셀)와 직접 비교된다.
		# 캔버스 단위로 올리면 스트레치 배율만큼 램프 위치가 위로 밀린다.
		material.set_shader_parameter(
			"haze_rise_span_px",
			canvas_length_to_framebuffer(_canvas_to_framebuffer, rise_span_px)
		)
		material.set_shader_parameter("haze_origin_ramp_enabled", origin_ramp_enabled)
		material.set_shader_parameter(
			"haze_origin_ramp_px",
			Vector2(
				canvas_y_to_framebuffer(_canvas_to_framebuffer, origin_ramp_px.x),
				canvas_y_to_framebuffer(_canvas_to_framebuffer, origin_ramp_px.y)
			)
		)
	_sync_screen_clip_material(material)


func _sync_writhe_layer(
	sprite: Sprite2D,
	material: ShaderMaterial,
	texture: Texture2D,
	center: Vector2,
	target_size: Vector2,
	scroll_y: float,
	alpha: float,
	shader_elapsed: float
) -> void:
	_sync_geometry(sprite, texture, center, target_size, scroll_y, alpha)
	if material != null:
		material.set_shader_parameter("elapsed", shader_elapsed)
		_sync_screen_clip_material(material)


func _sync_geometry(
	sprite: Sprite2D,
	texture: Texture2D,
	center: Vector2,
	target_size: Vector2,
	scroll_y: float,
	alpha: float
) -> void:
	var texture_size := Vector2(texture.get_size())
	# region_rect.position.y가 스크롤하므로 텍스처 종단 페더는 쿼드 하단에 고정되지
	# 않는다. 쿼드 하단을 보호선에 핀 고정하고, 재질의 화면공간 페더가 스크롤
	# 위상과 무관하게 하단을 넓고 비정형적인 화면공간 소산으로 끝낸다.
	var protected_bottom := _protection_y
	sprite.position = Vector2(center.x, protected_bottom - target_size.y * 0.5)
	sprite.scale = target_size / texture_size
	sprite.region_rect = Rect2(Vector2(0.0, scroll_y), texture_size)
	sprite.self_modulate = Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, clampf(alpha, 0.0, 1.0))
	sprite.visible = sprite.self_modulate.a > 0.0001


func _resolve_view_size(requested_view_size: Vector2, prefer_live_viewport: bool) -> Vector2:
	if prefer_live_viewport and is_inside_tree():
		var viewport := get_viewport()
		if viewport != null:
			var live_size := viewport.get_visible_rect().size
			if live_size.x > 1.0 and live_size.y > 1.0:
				return live_size
	if requested_view_size.x > 1.0 and requested_view_size.y > 1.0:
		return requested_view_size
	return LoadingCameoCatalog.REFERENCE_VIEW_SIZE


func _count_valid_sprites() -> int:
	var count := 0
	for sprite in [_l1, _l1_source, _l2a, _l2b, _l3]:
		if sprite != null and is_instance_valid(sprite):
			count += 1
	return count


static func _load_texture_for_prewarm(path: String, label: String) -> void:
	ProjectResourceLoader.load_imported_texture(
		path,
		"LoadingInkHazeHost: missing %s texture" % label,
		"LoadingInkHazeHost: failed to load %s texture" % label
	)


func _resolve_visual_elapsed(source_elapsed_seconds: float) -> float:
	var source_elapsed := maxf(0.0, source_elapsed_seconds)
	if _last_source_elapsed_seconds < 0.0 or source_elapsed + 0.000001 < _last_source_elapsed_seconds:
		_visual_elapsed_seconds = source_elapsed
		_last_source_elapsed_seconds = source_elapsed
		_pending_visual_seconds = 0.0
		return _visual_elapsed_seconds
	var source_delta := maxf(0.0, source_elapsed - _last_source_elapsed_seconds)
	_pending_visual_seconds += source_delta
	var catchup_step_limit := minf(MAX_VISUAL_STEP_SECONDS, source_delta * VISUAL_CATCHUP_RATE)
	var visual_delta := minf(_pending_visual_seconds, catchup_step_limit)
	_visual_elapsed_seconds += visual_delta
	_pending_visual_seconds -= visual_delta
	_absorbed_stall_seconds += maxf(0.0, source_delta - visual_delta)
	_last_source_elapsed_seconds = source_elapsed
	return _visual_elapsed_seconds


func _reset_visual_clock() -> void:
	_visual_elapsed_seconds = 0.0
	_last_source_elapsed_seconds = -1.0
	_absorbed_stall_seconds = 0.0
	_pending_visual_seconds = 0.0


static func _get_plain_clipped_shader() -> Shader:
	if _plain_clipped_shader != null:
		return _plain_clipped_shader
	_plain_clipped_shader = Shader.new()
	_plain_clipped_shader.code = (
		PLAIN_CLIPPED_SHADER_HEADER
		+ WritheEmberMaterial.SCREEN_CLIP_UNIFORMS
		+ "\nvoid fragment() {\n"
		+ WritheEmberMaterial.SCREEN_CLIP_FRAGMENT_GUARD
		+ PLAIN_CLIPPED_SHADER_FRAGMENT_TAIL
	)
	return _plain_clipped_shader


# ⚠️ 좌표 공간 계약: screen-clip 셰이더는 `SCREEN_UV / SCREEN_PIXEL_SIZE`
# = **프레임버퍼(실제 렌더타깃) 픽셀**로 비교하는데, `_protection_y` / 페더 /
# 웨이브는 `get_visible_rect().size`에서 파생된 **캔버스(2D 논리) 단위**다.
# project.godot 가 `stretch/mode="canvas_items"` + `aspect="expand"` 라 창 크기가
# 기준 해상도(2020x1246)와 다르면 두 공간이 스트레치 배율만큼 어긋난다.
# 변환 없이 올리면 종단선이 **항상 같은 절대 프레임버퍼 y**에 고정돼, 화면이
# 클수록 구도가 위로 올라간다(창 1684px→66%, 전체화면 2160px→52%).
func _sync_screen_clip_material(material: ShaderMaterial) -> void:
	if material == null:
		return
	material.set_shader_parameter("screen_clip_enabled", true)
	material.set_shader_parameter("screen_clip_min_px", Vector2(-100000.0, -100000.0))
	material.set_shader_parameter(
		"screen_clip_max_px",
		Vector2(100000.0, canvas_y_to_framebuffer(_canvas_to_framebuffer, _composition_terminal_y))
	)
	material.set_shader_parameter(
		"screen_clip_feather_px",
		canvas_length_to_framebuffer(_canvas_to_framebuffer, _terminal_feather_px)
	)
	material.set_shader_parameter(
		"screen_clip_bottom_wave_amp_px",
		canvas_length_to_framebuffer(_canvas_to_framebuffer, _terminal_wave_amp_px)
	)
	material.set_shader_parameter(
		"screen_clip_bottom_wave_period_px",
		canvas_length_to_framebuffer(_canvas_to_framebuffer, _terminal_wave_period_px, false)
	)


# 캔버스(스프라이트 position 이 사는 공간) → 프레임버퍼 픽셀.
# get_canvas_transform()이 CanvasLayer/카메라 변환을, 뷰포트 final transform이
# 스트레치 배율을 담는다. 트리 밖이나 비정상 스케일이면 항등(=변환 없음).
func _resolve_canvas_to_framebuffer_transform() -> Transform2D:
	if not is_inside_tree():
		return Transform2D.IDENTITY
	var viewport := get_viewport()
	if viewport == null:
		return Transform2D.IDENTITY
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	var xform_scale := xform.get_scale()
	if xform_scale.x <= 0.0001 or xform_scale.y <= 0.0001:
		return Transform2D.IDENTITY
	return xform


# 구도 종단선. 보호선은 상한으로만 남고, 실제 소멸은 화면 높이 비율에서 끝난다.
static func resolve_composition_terminal_y(view_size: Vector2, protection_y: float) -> float:
	return minf(protection_y, maxf(0.0, view_size.y) * COMPOSITION_TERMINAL_RATIO)


# 종단선을 끌어올린 만큼 페더 / 웨이브 / 상승 스팬 / 발원 램프도 같이 올린다.
# 종단선만 올리고 램프를 두면 발원부가 종단선에 눌려 두께가 사라진다.
static func resolve_composition_scale(view_size: Vector2, protection_y: float) -> float:
	if protection_y <= 1.0:
		return 1.0
	return resolve_composition_terminal_y(view_size, protection_y) / protection_y


static func canvas_y_to_framebuffer(canvas_to_framebuffer: Transform2D, canvas_y: float) -> float:
	return (canvas_to_framebuffer * Vector2(0.0, canvas_y)).y


static func canvas_length_to_framebuffer(
	canvas_to_framebuffer: Transform2D,
	length_px: float,
	vertical: bool = true
) -> float:
	var xform_scale := canvas_to_framebuffer.get_scale()
	return length_px * maxf(0.0001, xform_scale.y if vertical else xform_scale.x)


static func _hide_sprite(sprite: Sprite2D) -> void:
	if sprite != null and is_instance_valid(sprite):
		sprite.visible = false


static func _resolve_breath(elapsed: float, frequency: float, amplitude: float, phase: float) -> float:
	return 1.0 - amplitude + amplitude * sin(elapsed * frequency * TAU + phase)


static func _smoothstep(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _ease_out_cubic(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)
