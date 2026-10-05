extends RefCounted
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")

const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const LanguageSettingsLocalePolicy := preload(
	"res://scripts/core/language_settings_locale_policy.gd"
)
const Stage3AliceMirrorFxHost := preload(
	"res://scripts/stages/stage3/stage3_alice_mirror_fx_host.gd"
)
const BattleDetachedFxHostRegistry := preload(
	"res://scripts/core/battle_detached_fx_host_registry.gd"
)

const WIDTH := Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH
const HEIGHT := 750.0
const GEOMETRY_SEED := 0x0A11CE
const SHARD_COUNT := 8
const RING_COUNT := 3
const WAVE_BAND_COUNT := 4
const WAVE_SAMPLE_COUNT := 14
const EDGE_PLATE_COUNT := 6
const CRACK_COUNT := 5
const SPARKLE_COUNT := 12
const VIGNETTE_DRAW_CALLS := 4
const EDGE_PLATE_LAYER_COUNT := 2
const CRACK_LAYER_COUNT := 2
const SPARKLE_LAYER_COUNT := 2
const FLIP_MASK_MAX_DRAW_CALLS := 1
const BANNER_DRAW_CALLS := 5
const SPEECH_DRAW_CALLS := 6
const OVERLAY_DRAW_CALL_CAP := 64
const OVERLAY_STEADY_DRAW_CALLS := (
	VIGNETTE_DRAW_CALLS
	+ EDGE_PLATE_COUNT * EDGE_PLATE_LAYER_COUNT
	+ CRACK_COUNT * CRACK_LAYER_COUNT
	+ SPARKLE_COUNT * SPARKLE_LAYER_COUNT
)
const OVERLAY_ACTIVATION_DRAW_CALLS := (
	OVERLAY_STEADY_DRAW_CALLS
	+ FLIP_MASK_MAX_DRAW_CALLS
	+ BANNER_DRAW_CALLS
	+ SPEECH_DRAW_CALLS
)
const BANNER_DURATION_SEC := 0.85
const SPEECH_DURATION_SEC := 2.0
const BANNER_FADE_SEC := 0.12
const SPEECH_FADE_SEC := 0.16
const BANNER_MAX_TEXT_WIDTH := WIDTH - 192.0
const SPEECH_MAX_TEXT_WIDTH := 376.0
const BANNER_PREFERRED_FONT_SIZE := 42
const BANNER_MIN_FONT_SIZE := 22
const SPEECH_PREFERRED_FONT_SIZE := 22
const SPEECH_MIN_FONT_SIZE := 14
const CRACK_BODY_VERTEX_INDICES: Array[int] = [1, 2, 5, 6]
const CRACK_GLOW_TIP := Color(0.30, 0.86, 1.0, 0.0)
const CRACK_GLOW_BODY := Color(0.30, 0.86, 1.0, 0.30)
const CRACK_CORE_TIP := Color(0.86, 1.0, 0.96, 0.0)
const CRACK_CORE_BODY := Color(0.86, 1.0, 0.96, 0.72)
const BANNER_KEY := "stage3.alice.mirror.banner"
const SPEECH_KEYS: Array[String] = [
	"stage3.alice.mirror.speech.0",
	"stage3.alice.mirror.speech.1",
	"stage3.alice.mirror.speech.2",
]

var _field_width := WIDTH
var _wide_crack_glow_points: Array = []
var _wide_crack_core_points: Array = []

var _font: Font = null
var _wave_points: Array[PackedVector2Array] = []
var _shard_glow_points: Array[PackedVector2Array] = []
var _shard_core_points: Array[PackedVector2Array] = []
var _edge_glow_points: Array[PackedVector2Array] = []
var _edge_core_points: Array[PackedVector2Array] = []
var _crack_glow_points: Array[PackedVector2Array] = []
var _crack_core_points: Array[PackedVector2Array] = []
# 피드백22 CC: 균열을 단색 평면에서 정점 그라디언트 빛줄기로 바꾼다. 드로우콜은
# 그대로(겹 2 x 5)이고 색 배열만 프리웜에서 미리 잡아 draw 경로 할당을 피한다.
var _crack_glow_colors: Array[PackedColorArray] = []
var _crack_core_colors: Array[PackedColorArray] = []
var _sparkle_positions := PackedVector2Array()
var _speech_tail_points := PackedVector2Array()
var _geometry_rng := RandomNumberGenerator.new()
var _banner_font_sizes: Dictionary = {}
var _speech_font_sizes: Dictionary = {}
var _prewarm_step_index := 0
var _prewarm_done := false
var _prewarm_locale_index := 0
var _prewarm_detail := "begin"
var _modular_fx_host: Node2D = Stage3AliceMirrorFxHost.new()
var _host_attachment_pending := false
var _background_render_route := "prewarm_pending"
var _force_legacy_identity_overlap_for_tests := false
var _frame_layer_invocations := {
	"background_base": 0,
	"legacy_identity_bitmap": 0,
	"legacy_procedural": 0,
	"boss_glow_background": 0,
	"boss_glow_foreground": 0,
	"overlay": 0,
	"flip_mask": 0,
	"banner": 0,
	"speech": 0,
}


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if _modular_fx_host == null or not is_instance_valid(_modular_fx_host):
		return
	var parent := _modular_fx_host.get_parent()
	if parent != null:
		parent.remove_child(_modular_fx_host)
	_modular_fx_host.free()
	_modular_fx_host = null


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _prewarm_done:
		return true
	match _prewarm_step_index:
		0:
			_prewarm_detail = "font.locale_%d" % _prewarm_locale_index
			if not _prewarm_font_and_copy_step():
				return false
		1:
			_prewarm_detail = "dynamic_geometry"
			_prewarm_dynamic_geometry()
		2:
			_prewarm_detail = "overlay_geometry"
			_prewarm_overlay_geometry()
		3:
			var fx_step := Stage3AliceMirrorFxHost._prewarm_step_index
			_prewarm_detail = "fx_pipeline." + (Stage3AliceMirrorFxHost.PREWARM_STEPS[fx_step] if fx_step < Stage3AliceMirrorFxHost.PREWARM_STEPS.size() else "nodes")
			# 피드백22 CC: 절차 조각 베이크가 6종으로 늘어 한 스텝에 몰면 로딩
			# 프레임을 잡아먹는다. 호스트 사다리를 그대로 로딩 스텝으로 편다.
			if not _modular_fx_host.prewarm_node_pipeline_step():
				return false
		4:
			_prewarm_detail = "speech_tail"
			_speech_tail_points = PackedVector2Array([
				Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
			])
		_:
			_prewarm_done = true
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	return false


func is_prewarmed() -> bool:
	return _prewarm_done


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func reset() -> void:
	if _modular_fx_host != null and is_instance_valid(_modular_fx_host):
		_modular_fx_host.reset_host()
	_background_render_route = "reset"
	_force_legacy_identity_overlap_for_tests = false
	_reset_frame_layer_invocations()


func draw_background(canvas: CanvasItem, context: Dictionary) -> bool:
	_field_width = Geometry.width(context)
	_reset_frame_layer_invocations()
	var modular_ready := _sync_modular_fx_host(canvas, context)
	if not _is_active(context) or not _prewarm_done:
		_background_render_route = "inactive" if _prewarm_done else "prewarm_pending"
		return false
	var phase := float(context.get("stage3_alice_mirror_phase", 0.0)) * 2.0
	var red := clampf(40.0 + 30.0 * sin(phase * 0.03), 10.0, 70.0) / 255.0
	var green := clampf(20.0 + 40.0 * sin(phase * 0.05 + 1.0), 0.0, 60.0) / 255.0
	var blue := clampf(80.0 + 60.0 * sin(phase * 0.04 + 2.0), 20.0, 140.0) / 255.0
	canvas.draw_rect(
		Rect2(Vector2.ZERO, Vector2(_field_width, HEIGHT)),
		Color(red, green, blue, 1.0),
		true
	)
	_record_frame_layer_invocation("background_base")
	# Feedback14 H2: the shader field and shimmer particles are the healthy
	# primary. The former cloud/crystal bitmap is retained only as the first
	# resource-failure fallback; the original procedural recipe is second-tier.
	if modular_ready:
		_background_render_route = "modular_shader_particles_primary"
		if (
			_force_legacy_identity_overlap_for_tests
			and _modular_fx_host.draw_identity_background(canvas, context)
		):
			_background_render_route = "pre_fix_modular_plus_identity_bitmap_for_tests"
			_record_frame_layer_invocation("legacy_identity_bitmap")
	elif (
		_modular_fx_host != null
		and is_instance_valid(_modular_fx_host)
		and _modular_fx_host.draw_identity_background(canvas, context)
	):
		_background_render_route = "identity_bitmap_resource_fallback"
		_record_frame_layer_invocation("legacy_identity_bitmap")
	else:
		_background_render_route = "procedural_resource_fallback"
		_record_frame_layer_invocation("legacy_procedural")
		_draw_wave_bands(canvas, phase)
		_draw_mirror_shards(canvas, phase)
		_draw_concentric_waves(canvas, phase)
	return true


func draw_boss_glow(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2,
	foreground: bool
) -> bool:
	if not _is_active(context) or not _prewarm_done:
		return false
	var phase := float(context.get("stage3_alice_mirror_phase", 0.0))
	var intensity := get_boss_glow_intensity(phase)
	var boss_pos := _as_vector2(
		context.get("boss_draw_pos", context.get("boss_pos", Geometry.boss_origin(context))),
		Geometry.boss_origin(context)
	)
	var paddle_size := _as_vector2(
		context.get("boss_paddle_size", Vector2(100.0, 40.0)),
		Vector2(100.0, 40.0)
	)
	var center := boss_pos + Vector2(paddle_size.x * 0.5, paddle_size.y * 0.55 + 40.0) + shake_offset
	var alpha := intensity / 255.0
	if foreground:
		_record_frame_layer_invocation("boss_glow_foreground")
		# Bind the white wash to Alice's authored head, torso, sleeves, and
		# skirt instead of reading as one detached circular lamp.
		canvas.draw_circle(center + Vector2(0.0, -46.0), 25.0, Color(1.0, 1.0, 1.0, alpha * 0.58))
		canvas.draw_rect(Rect2(center + Vector2(-19.0, -25.0), Vector2(38.0, 31.0)), Color(1.0, 1.0, 1.0, alpha * 0.48), true)
		canvas.draw_circle(center + Vector2(-24.0, -16.0), 10.0, Color(1.0, 1.0, 1.0, alpha * 0.42))
		canvas.draw_circle(center + Vector2(24.0, -16.0), 10.0, Color(1.0, 1.0, 1.0, alpha * 0.42))
		canvas.draw_circle(center + Vector2(0.0, 16.0), 35.0, Color(1.0, 1.0, 1.0, alpha * 0.38))
	else:
		_record_frame_layer_invocation("boss_glow_background")
		canvas.draw_circle(center + Vector2(0.0, -17.0), 68.0, Color(0.72, 0.94, 1.0, alpha * 0.34))
		canvas.draw_circle(center + Vector2(0.0, -18.0), 49.0, Color(1.0, 1.0, 1.0, alpha * 0.42))
	return true


func draw_foreground(canvas: CanvasItem, context: Dictionary) -> bool:
	_field_width = Geometry.width(context)
	if not _is_active(context) or not _prewarm_done:
		return false
	draw_overlay(canvas, context)
	draw_post_playfield(canvas, context)
	return true


func draw_overlay(canvas: CanvasItem, context: Dictionary) -> bool:
	_field_width = Geometry.width(context)
	if not _is_active(context) or not _prewarm_done:
		return false
	var ratio := clampf(float(context.get("stage3_alice_mirror_ratio", 0.0)), 0.0, 1.0)
	var phase := float(context.get("stage3_alice_mirror_phase", 0.0))
	_record_frame_layer_invocation("overlay")
	_draw_vignette(canvas, ratio)
	_draw_edge_plates(canvas, ratio)
	_draw_filled_cracks(canvas, ratio, phase)
	_draw_sparkles(canvas, ratio, phase)
	return true


func draw_post_playfield(canvas: CanvasItem, context: Dictionary) -> bool:
	_field_width = Geometry.width(context)
	if not _is_active(context) or not _prewarm_done:
		return false
	var ratio := clampf(float(context.get("stage3_alice_mirror_ratio", 0.0)), 0.0, 1.0)
	var mask_alpha := get_flip_mask_alpha(ratio)
	if mask_alpha > 0.001:
		_record_frame_layer_invocation("flip_mask")
		canvas.draw_rect(
			Rect2(Vector2.ZERO, Vector2(_field_width, HEIGHT)),
			Color(0.88, 0.98, 1.0, mask_alpha),
			true
		)
	if _draw_banner(canvas, context):
		_record_frame_layer_invocation("banner")
	if _draw_speech(canvas, context):
		_record_frame_layer_invocation("speech")
	return true


static func get_flip_mask_alpha(ratio: float) -> float:
	# The playfield still performs the proven immediate X flip. The existing
	# 0.5-second owner ratio now drives a broad white/cyan cover, concealing the
	# entry and release snaps while leaving the sustained mirror crisp.
	var safe_ratio := clampf(ratio, 0.0, 1.0)
	return pow(1.0 - safe_ratio, 1.35) * 0.94


static func get_boss_glow_intensity(phase: float) -> float:
	# The legacy mirror background timer advances once in update and once in
	# draw. The owner exposes update phase, so retain the original doubled pulse.
	return 40.0 + 40.0 * absf(sin(phase * 0.12))


static func get_banner_alpha(timer: float) -> float:
	if timer <= 0.0:
		return 0.0
	var elapsed := maxf(0.0, BANNER_DURATION_SEC - timer)
	return clampf(minf(elapsed / BANNER_FADE_SEC, timer / BANNER_FADE_SEC), 0.0, 1.0)


static func get_speech_alpha(timer: float) -> float:
	if timer <= 0.0:
		return 0.0
	var elapsed := maxf(0.0, SPEECH_DURATION_SEC - timer)
	return clampf(minf(elapsed / SPEECH_FADE_SEC, timer / SPEECH_FADE_SEC), 0.0, 1.0)


func get_budget_snapshot() -> Dictionary:
	return {
		"shards": SHARD_COUNT,
		"rings": RING_COUNT,
		"wave_bands": WAVE_BAND_COUNT,
		"edge_plates": EDGE_PLATE_COUNT,
		"cracks": CRACK_COUNT,
		"sparkles": SPARKLE_COUNT,
		"vignette_draw_calls": VIGNETTE_DRAW_CALLS,
		"edge_plate_layers": EDGE_PLATE_LAYER_COUNT,
		"crack_layers": CRACK_LAYER_COUNT,
		"sparkle_layers": SPARKLE_LAYER_COUNT,
		"flip_mask_max_draw_calls": FLIP_MASK_MAX_DRAW_CALLS,
		"banner_draw_calls": BANNER_DRAW_CALLS,
		"speech_draw_calls": SPEECH_DRAW_CALLS,
		"overlay_steady_draw_calls": OVERLAY_STEADY_DRAW_CALLS,
		"overlay_activation_draw_calls": OVERLAY_ACTIVATION_DRAW_CALLS,
		"overlay_draw_call_cap": OVERLAY_DRAW_CALL_CAP,
	}


func get_modular_fx_status() -> Dictionary:
	if _modular_fx_host == null or not is_instance_valid(_modular_fx_host):
		return {
			"background_render_route": _background_render_route,
			"force_legacy_identity_overlap_for_tests": (
				_force_legacy_identity_overlap_for_tests
			),
			"frame_layer_invocations": _frame_layer_invocations.duplicate(true),
		}
	var status: Dictionary = _modular_fx_host.get_pipeline_status()
	status["background_render_route"] = _background_render_route
	status["force_legacy_identity_overlap_for_tests"] = (
		_force_legacy_identity_overlap_for_tests
	)
	status["frame_layer_invocations"] = _frame_layer_invocations.duplicate(true)
	return status


func set_modular_fx_force_resource_fallback_for_tests(enabled: bool) -> void:
	if (
		_modular_fx_host != null
		and is_instance_valid(_modular_fx_host)
		and _modular_fx_host.has_method("set_force_modular_resource_failure_for_tests")
	):
		_modular_fx_host.set_force_modular_resource_failure_for_tests(enabled)


func set_force_legacy_identity_overlap_for_tests(enabled: bool) -> void:
	_force_legacy_identity_overlap_for_tests = enabled


func set_modular_fx_force_legacy_center_transform_for_tests(enabled: bool) -> void:
	if (
		_modular_fx_host != null
		and is_instance_valid(_modular_fx_host)
		and _modular_fx_host.has_method("set_force_legacy_center_transform_for_tests")
	):
		_modular_fx_host.set_force_legacy_center_transform_for_tests(enabled)


func clear_transient_canvas_items() -> void:
	reset()


func _sync_modular_fx_host(canvas: CanvasItem, context: Dictionary) -> bool:
	if not _prewarm_done:
		return false
	if _modular_fx_host == null or not is_instance_valid(_modular_fx_host):
		_modular_fx_host = Stage3AliceMirrorFxHost.new()
		_modular_fx_host.prewarm_node_pipeline()
		_host_attachment_pending = false
	if (
		_modular_fx_host.has_method("is_modular_route_ready")
		and not bool(_modular_fx_host.is_modular_route_ready())
	):
		_modular_fx_host.reset_host()
		return false
	if _modular_fx_host.get_parent() == null and not _host_attachment_pending and canvas is Node:
		_host_attachment_pending = true
		# GRT-062: 득점·서브 대기·라운드 재시작·리셋·취소 경계의 detached 호스트
		# 정리에 등록한다. deferred 부착 전에 등록해야 부착 프레임의 경계 전환도
		# 놓치지 않는다(형제 계약: stage3_variant_boss_renderer).
		BattleDetachedFxHostRegistry.register_target(
			_modular_fx_host,
			canvas as Node,
			BattleDetachedFxHostRegistry.GROUP_CORE_BATTLE_PRESENTATION
		)
		(canvas as Node).call_deferred("add_child", _modular_fx_host)
	_modular_fx_host.sync_effect(context)
	return true


func _reset_frame_layer_invocations() -> void:
	for layer_id in _frame_layer_invocations:
		_frame_layer_invocations[layer_id] = 0


func _record_frame_layer_invocation(layer_id: String) -> void:
	_frame_layer_invocations[layer_id] = int(
		_frame_layer_invocations.get(layer_id, 0)
	) + 1


func get_geometry_fingerprint() -> int:
	return hash([
		_edge_glow_points,
		_edge_core_points,
		_crack_glow_points,
		_crack_core_points,
		_sparkle_positions,
	])


func get_copy_font_size(text: String, banner: bool) -> int:
	if banner:
		return int(_banner_font_sizes.get(text, BANNER_MIN_FONT_SIZE))
	return int(_speech_font_sizes.get(text, SPEECH_MIN_FONT_SIZE))


func _draw_wave_bands(canvas: CanvasItem, phase: float) -> void:
	var band_index := 0
	while band_index < WAVE_BAND_COUNT:
		var points: PackedVector2Array = _wave_points[band_index]
		var sample_index := 0
		var base_y := 105.0 + float(band_index) * 172.0
		var thickness := 38.0 + float(band_index % 2) * 16.0
		while sample_index < WAVE_SAMPLE_COUNT:
			var x := _field_width * float(sample_index) / float(WAVE_SAMPLE_COUNT - 1)
			var y := base_y + sin(x * 0.015 + phase * (0.025 + band_index * 0.004) + band_index) * (24.0 + band_index * 5.0)
			points[sample_index] = Vector2(x, y - thickness * 0.5)
			points[WAVE_SAMPLE_COUNT * 2 - 1 - sample_index] = Vector2(x, y + thickness * 0.5)
			sample_index += 1
		var tone := Color(0.20, 0.82, 0.92, 0.17) if band_index % 2 == 0 else Color(0.62, 0.28, 0.88, 0.19)
		canvas.draw_colored_polygon(points, tone)
		band_index += 1


func _draw_mirror_shards(canvas: CanvasItem, phase: float) -> void:
	var shard_index := 0
	while shard_index < SHARD_COUNT:
		var center := Vector2(
			_field_width * 0.5 + Geometry.authored_x(250.0, _field_width) * sin(phase * 0.02 + 0.8 * shard_index),
			HEIGHT * 0.5 + 200.0 * cos(phase * 0.025 + 1.1 * shard_index)
		)
		var size := clampf(20.0 + 15.0 * sin(phase * 0.03 + shard_index), 5.0, 35.0)
		var alpha := clampf(40.0 + 30.0 * sin(phase * 0.04 + 0.5 * shard_index), 10.0, 70.0) / 255.0
		_set_diamond(_shard_glow_points[shard_index], center, size + 8.0, size * 1.35)
		_set_diamond(_shard_core_points[shard_index], center, size, size * 1.15)
		canvas.draw_colored_polygon(_shard_glow_points[shard_index], Color(0.18, 0.92, 1.0, alpha * 0.72))
		canvas.draw_colored_polygon(_shard_core_points[shard_index], Color(0.70, 0.96, 1.0, alpha * 1.55))
		canvas.draw_circle(center + Vector2(-size * 0.18, -size * 0.24), maxf(1.5, size * 0.12), Color(1.0, 1.0, 1.0, alpha * 2.2))
		shard_index += 1


func _draw_concentric_waves(canvas: CanvasItem, phase: float) -> void:
	var ring_index := 0
	var center := Vector2(_field_width * 0.5, HEIGHT * 0.5)
	while ring_index < RING_COUNT:
		var radius := fmod(1.5 * phase + 100.0 * ring_index, 400.0)
		var alpha := maxf(0.0, 60.0 - radius / 5.0) / 255.0
		if alpha > 0.001 and radius > 2.0:
			var angle := phase * 0.006 + ring_index * 0.8
			var width := 8.0 + ring_index * 2.0
			canvas.draw_arc(center, radius, angle, angle + 2.18, 36, Color(0.30, 0.92, 1.0, alpha), width, true)
			canvas.draw_arc(center, radius, angle + PI, angle + PI + 1.82, 32, Color(0.74, 0.44, 1.0, alpha * 0.9), width, true)
		ring_index += 1


func _draw_vignette(canvas: CanvasItem, ratio: float) -> void:
	if Geometry.WidthPolicy.is_full_bleed(_field_width):
		return
	canvas.draw_rect(Rect2(0.0, 0.0, _field_width, 72.0), Color(0.01, 0.01, 0.05, 0.36 * ratio), true)
	canvas.draw_rect(Rect2(0.0, 0.0, _field_width, 30.0), Color(0.08, 0.02, 0.15, 0.45 * ratio), true)
	canvas.draw_rect(Rect2(0.0, HEIGHT - 72.0, _field_width, 72.0), Color(0.01, 0.01, 0.05, 0.36 * ratio), true)
	canvas.draw_rect(Rect2(0.0, HEIGHT - 30.0, _field_width, 30.0), Color(0.04, 0.12, 0.18, 0.45 * ratio), true)


func _draw_edge_plates(canvas: CanvasItem, ratio: float) -> void:
	if Geometry.WidthPolicy.is_full_bleed(_field_width):
		return
	var plate_index := 0
	while plate_index < EDGE_PLATE_COUNT:
		canvas.draw_colored_polygon(_edge_glow_points[plate_index], Color(0.18, 0.88, 1.0, 0.24 * ratio))
		canvas.draw_colored_polygon(_edge_core_points[plate_index], Color(0.56, 0.30, 0.92, 0.48 * ratio))
		plate_index += 1


func _draw_filled_cracks(canvas: CanvasItem, ratio: float, phase: float) -> void:
	var crack_index := 0
	while crack_index < CRACK_COUNT:
		# 균열마다 위상이 다른 숨. 값은 미리 잡아둔 배열에 덮어쓰므로 draw 경로
		# 할당은 없다(GRT-063 계열의 no-alloc 계약).
		var breath := 0.62 + 0.38 * sin(phase * 0.09 + float(crack_index) * 1.31)
		var glow_alpha := CRACK_GLOW_BODY.a * ratio * breath
		var core_alpha := CRACK_CORE_BODY.a * ratio * breath
		var glow_colors: PackedColorArray = _crack_glow_colors[crack_index]
		var core_colors: PackedColorArray = _crack_core_colors[crack_index]
		for body_index in CRACK_BODY_VERTEX_INDICES:
			glow_colors[body_index] = Color(
				CRACK_GLOW_BODY.r, CRACK_GLOW_BODY.g, CRACK_GLOW_BODY.b, glow_alpha
			)
			core_colors[body_index] = Color(
				CRACK_CORE_BODY.r, CRACK_CORE_BODY.g, CRACK_CORE_BODY.b, core_alpha
			)
		canvas.draw_polygon(_wide_crack_glow_points[crack_index] if Geometry.WidthPolicy.is_full_bleed(_field_width) else _crack_glow_points[crack_index], glow_colors)
		canvas.draw_polygon(_wide_crack_core_points[crack_index] if Geometry.WidthPolicy.is_full_bleed(_field_width) else _crack_core_points[crack_index], core_colors)
		crack_index += 1


func _draw_sparkles(canvas: CanvasItem, ratio: float, phase: float) -> void:
	var sparkle_index := 0
	while sparkle_index < SPARKLE_COUNT:
		var base := _sparkle_positions[sparkle_index]
		base.x = Geometry.authored_x(base.x, _field_width)
		var pulse := 0.55 + 0.45 * sin(phase * 0.12 + sparkle_index * 1.7)
		var pos := base + Vector2(
			sin(phase * 0.018 + sparkle_index) * 4.0,
			cos(phase * 0.021 + sparkle_index * 0.7) * 4.0
		)
		canvas.draw_circle(pos, 9.0 + pulse * 4.0, Color(0.34, 0.90, 1.0, 0.12 * ratio))
		canvas.draw_circle(pos, 2.5 + pulse * 2.0, Color(1.0, 1.0, 1.0, 0.72 * ratio))
		sparkle_index += 1


func _draw_banner(canvas: CanvasItem, context: Dictionary) -> bool:
	var timer := float(context.get("stage3_alice_mirror_banner_timer", 0.0))
	var alpha := get_banner_alpha(timer)
	if alpha <= 0.0 or _font == null:
		return false
	var text := str(context.get("stage3_alice_mirror_banner_text", ""))
	if text.is_empty():
		return false
	var font_size := get_copy_font_size(text, true)
	canvas.draw_rect(Rect2(0.0, 276.0, _field_width, 128.0), Color(0.01, 0.01, 0.04, 0.64 * alpha), true)
	canvas.draw_rect(Rect2(92.0, 292.0, _field_width - 184.0, 96.0), Color(0.16, 0.06, 0.28, 0.76 * alpha), true)
	canvas.draw_rect(Rect2(126.0, 303.0, _field_width - 252.0, 74.0), Color(0.06, 0.32, 0.42, 0.52 * alpha), true)
	canvas.draw_string(_font, Vector2((_field_width - BANNER_MAX_TEXT_WIDTH) * 0.5, 358.0) + Vector2(3.0, 3.0), text, HORIZONTAL_ALIGNMENT_CENTER, BANNER_MAX_TEXT_WIDTH, font_size, Color(0.0, 0.0, 0.0, 0.78 * alpha))
	canvas.draw_string(_font, Vector2((_field_width - BANNER_MAX_TEXT_WIDTH) * 0.5, 358.0), text, HORIZONTAL_ALIGNMENT_CENTER, BANNER_MAX_TEXT_WIDTH, font_size, Color(0.96, 1.0, 1.0, alpha))
	return true


func _draw_speech(canvas: CanvasItem, context: Dictionary) -> bool:
	var timer := float(context.get("stage3_alice_mirror_speech_timer", 0.0))
	var alpha := get_speech_alpha(timer)
	if alpha <= 0.0 or _font == null:
		return false
	var text := str(context.get("stage3_alice_mirror_speech_text", ""))
	if text.is_empty():
		return false
	var font_size := get_copy_font_size(text, false)
	var boss_pos := _as_vector2(
		context.get("boss_draw_pos", context.get("boss_pos", Geometry.boss_origin(context))),
		Geometry.boss_origin(context)
	)
	var paddle_size := _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var visual_boss_x := _field_width - (boss_pos.x + paddle_size.x * 0.5)
	var bubble_width := 400.0
	var bubble_x := clampf(visual_boss_x - bubble_width * 0.5, 24.0, _field_width - bubble_width - 24.0)
	var bubble_y := clampf(boss_pos.y + paddle_size.y + 92.0, 96.0, 208.0)
	canvas.draw_rect(Rect2(bubble_x - 8.0, bubble_y - 8.0, bubble_width + 16.0, 72.0), Color(0.16, 0.03, 0.22, 0.54 * alpha), true)
	canvas.draw_rect(Rect2(bubble_x, bubble_y, bubble_width, 56.0), Color(0.72, 0.24, 0.62, 0.92 * alpha), true)
	canvas.draw_rect(Rect2(bubble_x + 7.0, bubble_y + 7.0, bubble_width - 14.0, 42.0), Color(0.07, 0.05, 0.14, 0.90 * alpha), true)
	var tail_x := clampf(visual_boss_x, bubble_x + 36.0, bubble_x + bubble_width - 36.0)
	_speech_tail_points[0] = Vector2(tail_x - 15.0, bubble_y)
	_speech_tail_points[1] = Vector2(tail_x + 15.0, bubble_y)
	_speech_tail_points[2] = Vector2(visual_boss_x, bubble_y - 28.0)
	canvas.draw_colored_polygon(_speech_tail_points, Color(0.72, 0.24, 0.62, 0.92 * alpha))
	canvas.draw_string(_font, Vector2(bubble_x + 12.0, bubble_y + 38.0) + Vector2(2.0, 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, SPEECH_MAX_TEXT_WIDTH, font_size, Color(0.0, 0.0, 0.0, 0.78 * alpha))
	canvas.draw_string(_font, Vector2(bubble_x + 12.0, bubble_y + 38.0), text, HORIZONTAL_ALIGNMENT_CENTER, SPEECH_MAX_TEXT_WIDTH, font_size, Color(1.0, 0.96, 1.0, alpha))
	return true


func _prewarm_font_and_copy() -> void:
	while not _prewarm_font_and_copy_step():
		pass


func _prewarm_font_and_copy_step() -> bool:
	_font = ThemeDB.fallback_font
	if _prewarm_locale_index == 0:
		_banner_font_sizes.clear()
		_speech_font_sizes.clear()
	if _font == null:
		return true
	var locale_index := _prewarm_locale_index
	if locale_index < LanguageSettingsLocalePolicy.SUPPORTED_LANGUAGES.size():
		var locale: String = LanguageSettingsLocalePolicy.SUPPORTED_LANGUAGES[locale_index]
		var table: Dictionary = LanguageSettingsData.TEXT.get(locale, {})
		var banner_text := str(table.get(BANNER_KEY, BANNER_KEY))
		var banner_size := _fit_font_size(
			banner_text,
			BANNER_MAX_TEXT_WIDTH,
			BANNER_PREFERRED_FONT_SIZE,
			BANNER_MIN_FONT_SIZE
		)
		_banner_font_sizes[banner_text] = banner_size
		_font.get_string_size(banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, banner_size)
		var speech_index := 0
		while speech_index < SPEECH_KEYS.size():
			var speech_text := str(table.get(SPEECH_KEYS[speech_index], SPEECH_KEYS[speech_index]))
			var speech_size := _fit_font_size(
				speech_text,
				SPEECH_MAX_TEXT_WIDTH,
				SPEECH_PREFERRED_FONT_SIZE,
				SPEECH_MIN_FONT_SIZE
			)
			_speech_font_sizes[speech_text] = speech_size
			_font.get_string_size(speech_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, speech_size)
			speech_index += 1
		_prewarm_locale_index += 1
	return _prewarm_locale_index >= LanguageSettingsLocalePolicy.SUPPORTED_LANGUAGES.size()


func _fit_font_size(text: String, max_width: float, preferred_size: int, minimum_size: int) -> int:
	var font_size := preferred_size
	while (
		font_size > minimum_size
		and _font.get_string_size(
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size
		).x > max_width
	):
		font_size -= 1
	return font_size


func _prewarm_dynamic_geometry() -> void:
	_wave_points.clear()
	var band_index := 0
	while band_index < WAVE_BAND_COUNT:
		var points := PackedVector2Array()
		points.resize(WAVE_SAMPLE_COUNT * 2)
		_wave_points.append(points)
		band_index += 1
	_shard_glow_points.clear()
	_shard_core_points.clear()
	var shard_index := 0
	while shard_index < SHARD_COUNT:
		_shard_glow_points.append(_quad(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
		_shard_core_points.append(_quad(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
		shard_index += 1


func _prewarm_overlay_geometry() -> void:
	_geometry_rng.seed = GEOMETRY_SEED
	_edge_core_points = [
		_quad(Vector2(24.0, 18.0), Vector2(270.0, 18.0), Vector2(228.0, 42.0), Vector2(52.0, 42.0)),
		_quad(Vector2(490.0, 18.0), Vector2(736.0, 18.0), Vector2(708.0, 42.0), Vector2(532.0, 42.0)),
		_quad(Vector2(18.0, 112.0), Vector2(42.0, 146.0), Vector2(42.0, 318.0), Vector2(18.0, 282.0)),
		_quad(Vector2(742.0, 432.0), Vector2(718.0, 466.0), Vector2(718.0, 638.0), Vector2(742.0, 602.0)),
		_quad(Vector2(24.0, 732.0), Vector2(270.0, 732.0), Vector2(228.0, 708.0), Vector2(52.0, 708.0)),
		_quad(Vector2(490.0, 732.0), Vector2(736.0, 732.0), Vector2(708.0, 708.0), Vector2(532.0, 708.0)),
	]
	_edge_glow_points.clear()
	var plate_index := 0
	while plate_index < _edge_core_points.size():
		_edge_glow_points.append(_scaled_polygon(_edge_core_points[plate_index], 1.10))
		plate_index += 1
	_crack_glow_points.clear()
	_crack_core_points.clear()
	_crack_glow_colors.clear()
	_crack_core_colors.clear()
	var crack_index := 0
	while crack_index < CRACK_COUNT:
		var start := Vector2(
			_geometry_rng.randf_range(115.0, WIDTH - 115.0),
			_geometry_rng.randf_range(105.0, HEIGHT - 105.0)
		)
		var direction := Vector2.from_angle(_geometry_rng.randf_range(-PI, PI))
		var normal := Vector2(-direction.y, direction.x)
		var length := _geometry_rng.randf_range(82.0, 148.0)
		var bend_a := normal * _geometry_rng.randf_range(-18.0, 18.0)
		var bend_b := normal * _geometry_rng.randf_range(-24.0, 24.0)
		var p0 := start - direction * length * 0.48
		var p1 := start - direction * length * 0.12 + bend_a
		var p2 := start + direction * length * 0.18 + bend_b
		var p3 := start + direction * length * 0.52
		var glow := PackedVector2Array([
			p0 + normal * 8.0, p1 + normal * 10.0, p2 + normal * 7.0, p3 + normal * 2.0,
			p3 - normal * 2.0, p2 - normal * 7.0, p1 - normal * 10.0, p0 - normal * 8.0,
		])
		_crack_glow_points.append(glow)
		_crack_core_points.append(_scaled_polygon(glow, 0.54))
		# 8정점 중 0/3/4/7 이 균열의 양 끝, 1/2/5/6 이 배부른 가운데다.
		# 끝을 투명하게 잡아 폴리곤 모서리가 아니라 빛줄기로 읽히게 한다.
		_crack_glow_colors.append(PackedColorArray([
			CRACK_GLOW_TIP, CRACK_GLOW_BODY, CRACK_GLOW_BODY, CRACK_GLOW_TIP,
			CRACK_GLOW_TIP, CRACK_GLOW_BODY, CRACK_GLOW_BODY, CRACK_GLOW_TIP,
		]))
		_crack_core_colors.append(PackedColorArray([
			CRACK_CORE_TIP, CRACK_CORE_BODY, CRACK_CORE_BODY, CRACK_CORE_TIP,
			CRACK_CORE_TIP, CRACK_CORE_BODY, CRACK_CORE_BODY, CRACK_CORE_TIP,
		]))
		crack_index += 1
	_wide_crack_glow_points = _prewarm_wide_cracks(_crack_glow_points)
	_wide_crack_core_points = _prewarm_wide_cracks(_crack_core_points)
	_sparkle_positions.clear()
	var sparkle_index := 0
	while sparkle_index < SPARKLE_COUNT:
		_sparkle_positions.append(Vector2(
			_geometry_rng.randf_range(58.0, WIDTH - 58.0),
			_geometry_rng.randf_range(58.0, HEIGHT - 58.0)
		))
		sparkle_index += 1


func _prewarm_wide_cracks(source: Array) -> Array:
	var result: Array = []
	for polygon: PackedVector2Array in source:
		var centroid := Vector2.ZERO
		for point in polygon:
			centroid += point
		centroid /= float(polygon.size())
		var shift := Geometry.authored_x(centroid.x, Geometry.WidthPolicy.WIDE_PLAYFIELD_WIDTH) - centroid.x
		var moved := polygon.duplicate()
		for index in range(moved.size()):
			moved[index].x += shift
		result.append(moved)
	return result


func _set_diamond(points: PackedVector2Array, center: Vector2, half_width: float, half_height: float) -> void:
	points[0] = center + Vector2(0.0, -half_height)
	points[1] = center + Vector2(half_width, 0.0)
	points[2] = center + Vector2(0.0, half_height)
	points[3] = center + Vector2(-half_width, 0.0)


func _scaled_polygon(points: PackedVector2Array, scale_value: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	result.resize(points.size())
	var center := Vector2.ZERO
	var index := 0
	while index < points.size():
		center += points[index]
		index += 1
	center /= maxf(1.0, float(points.size()))
	index = 0
	while index < points.size():
		result[index] = center + (points[index] - center) * scale_value
		index += 1
	return result


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, b, c, d])


func _is_active(context: Dictionary) -> bool:
	return (
		str(context.get("stage_boss_variant", "")) == "alice"
		and bool(context.get("stage3_alice_mirror_active", false))
	)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
