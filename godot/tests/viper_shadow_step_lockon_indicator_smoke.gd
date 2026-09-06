extends SceneTree

# 세린 선풍각 활주 반경 락온 표식 씰(표시 전용 FX).
#
# 봉인 대상
#   - 조각 베이크 사다리(행 밴드 스텝 예산)와 GRT-003 캐시-조회-전용 계약
#   - GRT-063 부트 소유자: viper_skill_runtime.prewarm_assets() 가 실제로 굽는다
#   - 런타임 필드 부재(= Codex 착지 전) → draw 0
#   - active / in_range / 축소 LOD 조합별 draw 수(예산 ≤ 4)
#   - 반지름이 매 프레임 변해도 재베이크 0(영수증 = 캐시 bake_count)
#   - 리셋(득점·서브 대기·라운드 재시작·취소가 들어오는 같은 경로) 후 즉시 0
#   - 가시성 게이트: 활주 중에는 다른 shadow_step 비주얼이 전부 꺼져 있어서
#     락온 항이 없으면 드로우 경로가 통째로 조기 return 한다(GRT-016)
#   - 실제 생산 드로우 경로(ViperSkillDrawRuntime → 실 CanvasItem._draw) 관통
#   - 프레젠테이션 전용: 전역/게임플레이 RNG 를 한 번도 소비하지 않는다
#   - GRT-066: 4점 텍스처 쿼드는 draw_primitive 로만 낸다(닫힌 둘레 stroke 금지)
#   - 역방향: 정리 훅(clear)을 건너뛰면 리셋 뒤에도 페이드 잔존이 그려진다

const LockonTextureCache := preload("res://scripts/characters/viper_shadow_step_lockon_texture_cache.gd")
const LockonIndicatorRenderer := preload("res://scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperSkillDrawRuntime := preload("res://scripts/characters/viper_skill_draw_runtime.gd")
const ViperSkillVisibilityQuery := preload("res://scripts/characters/viper_skill_visibility_query.gd")
const BattlePlayfieldEffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")

const PLAYER_CENTER := Vector2(380.0, 690.0)
const PADDLE_SIZE := Vector2(155.0, 50.0)
const SILHOUETTE_CONSTANTS := {
	"base_visual_size": Vector2(160.0, 160.0),
	"base_paddle_width": 155.0,
	"feet_offset": 12.0,
	"hologram_frames": 30.0,
	"starburst_frames": 5,
}


# Codex 가 viper_skill_runtime 에 올릴 프레젠테이션 필드를 그대로 얹은 픽스처.
# 생산 런타임을 그대로 상속하므로 드로우 경로·가시성 질의·리셋이 전부 실물이다.
class LockonRuntime:
	extends ViperSkillRuntime

	# shadow_lockon_* 5필드는 Codex 착지 cfb414819 이후 부모 viper_skill_runtime 이 소유한다.
	# 여기서 다시 선언하면 "member already exists in parent class" 파싱 오류(착지 시 관제탑 개정).
	pass


class RecordingCanvas:
	extends RefCounted

	var calls: Array[Dictionary] = []

	func draw_primitive(
		points: PackedVector2Array,
		colors: PackedColorArray,
		_uvs: PackedVector2Array,
		texture: Texture2D = null
	) -> void:
		calls.append({
			"name": "primitive",
			"points": points.duplicate(),
			"color": colors[0] if colors.size() > 0 else Color.WHITE,
			"texture": texture,
		})

	func draw_texture_rect_region(
		texture: Texture2D,
		rect: Rect2,
		_src_rect: Rect2,
		modulate: Color = Color.WHITE,
		_transpose: bool = false,
		_clip_uv: bool = true
	) -> void:
		calls.append({
			"name": "texture_rect_region",
			"rect": rect,
			"color": modulate,
			"texture": texture,
		})

	func reset() -> void:
		calls.clear()

	func count(kind: String) -> int:
		var total := 0
		for call_entry: Dictionary in calls:
			if str(call_entry.get("name", "")) == kind:
				total += 1
		return total


class StubRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value if value is Object else null


class ProductionDrawProbe:
	extends Node2D

	var effects_drawer: Object = null
	var registry: Object = null
	var draw_context: Dictionary = {}
	var draw_count := 0
	var indicator_draw_count := -1

	# 실제 생산 진입점을 그대로 탄다: battle_playfield_effects_drawer 가 드로우
	# 컨텍스트에서 패들 중심을 실어 viper 드로우 경로로 넘긴다. 여기서 레이아웃
	# 공급을 빼면 표식이 조용히 사라지는 반쪽 랜딩이 된다(GRT-031).
	func _draw() -> void:
		draw_count += 1
		effects_drawer.draw_viper_skill_effects(self, registry, Vector2.ZERO, draw_context, null)
		indicator_draw_count = LockonIndicatorRenderer.get_last_draw_count()


var _failures: Array[String] = []
var _checks := 0
var _probe: ProductionDrawProbe = null
var _frames := 0


func _init() -> void:
	# LOD 판정을 환경에 맡기지 않는다. 90 은 두 LOD 밴드 사이다 — viper 이펙트는
	# 상한 72 이하에서 fps 캡 LOD, 120 이상에서 고주사 LOD 로 이미 축소되므로
	# 그냥 돌리면 "본 변형" 레그가 통째로 축소 변형으로 미끄러진다.
	Engine.max_fps = 90
	_verify_bake_ladder_and_cache_contract()
	_verify_piece_pixels()
	_verify_boot_owner_bakes_the_pieces()
	_verify_missing_fields_draw_nothing()
	_verify_draw_budget_table()
	_verify_radius_sweep_never_rebakes()
	_verify_visibility_gate_carries_the_lockon_term()
	_verify_reset_clears_immediately_and_reverse_leg()
	_verify_presentation_only_rng()
	_verify_no_immediate_mode_strokes_remain()
	_verify_draw_order_places_the_indicator_below_the_hologram()
	_start_production_draw_probe()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_verify_production_draw_probe()
	_finish()
	return true


func _finish() -> void:
	if _failures.is_empty():
		print("viper_shadow_step_lockon_indicator_smoke: %d checks" % _checks)
		print("viper_shadow_step_lockon_indicator_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	print("viper_shadow_step_lockon_indicator_smoke: %d checks, %d FAILED" % [_checks, _failures.size()])
	quit(1)


# 프리웜 전에는 조회가 null 이어야 한다(미스 시 굽지 않는다 — GRT-003).
func _verify_bake_ladder_and_cache_contract() -> void:
	LockonTextureCache.reset_cache_for_test()
	for role: String in LockonTextureCache.PIECE_ROLES:
		_expect(
			LockonTextureCache.get_texture(role) == null,
			"a cache miss must never bake on the draw path (%s)" % role
		)
	_expect(not LockonTextureCache.is_prewarmed(), "reset_cache_for_test should clear the prewarm flag")
	_expect(LockonTextureCache.get_bake_count() == 0, "reset_cache_for_test should clear the bake receipt")
	var steps := 0
	while steps < 256:
		if LockonTextureCache.prewarm_step():
			break
		steps += 1
	_expect(
		steps == LockonTextureCache.expected_prewarm_steps(),
		"the bake ladder should take its declared row-band step count (%d steps, expected %d)" % [
			steps,
			LockonTextureCache.expected_prewarm_steps(),
		]
	)
	_expect(steps > LockonTextureCache.PIECE_ROLES.size(), "a whole piece per step would blow the loading frame budget")
	_expect(LockonTextureCache.is_prewarmed(), "the ladder should finish prewarmed")
	_expect(
		LockonTextureCache.get_bake_count() == LockonTextureCache.PIECE_ROLES.size(),
		"every declared piece should be baked exactly once"
	)
	for role: String in LockonTextureCache.PIECE_ROLES:
		_expect(LockonTextureCache.get_texture(role) != null, "piece %s should be available after prewarm" % role)
	print("viper_shadow_step_lockon_indicator_smoke: bake ladder steps=%d pieces=%d" % [
		steps,
		LockonTextureCache.get_bake_count(),
	])


# 회전 쿼드로 그려지므로 모서리가 완전히 비어야 하고, 원환은 "선"이 아니라
# 압력이 실린 채움이어야 한다(옅은 안쪽 채움 포함).
func _verify_piece_pixels() -> void:
	var ring: Texture2D = LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING)
	if ring == null:
		_failures.append("ring piece missing for pixel inspection")
		return
	var image: Image = ring.get_image()
	var size: int = image.get_width()
	var center: int = int((size - 1) * 0.5)
	_expect(image.get_pixel(0, 0).a <= 0.001, "the ring piece must leave its corners empty (rotating quad)")
	_expect(image.get_pixel(size - 1, 0).a <= 0.001, "the ring piece must leave its corners empty (rotating quad)")
	var inner: float = image.get_pixel(center, center).a
	_expect(
		inner > 0.0 and inner <= 0.14,
		"the ring interior should carry only the faint fill gradient (got %.3f)" % inner
	)
	var band_x: int = center + int(round(float(center) * LockonTextureCache.RING_RADIUS_RATIO))
	var band: float = image.get_pixel(clampi(band_x, 0, size - 1), center).a
	_expect(band > 0.5, "the brush ring band should be a filled stroke, not a hairline (got %.3f)" % band)
	_expect(band > inner * 4.0, "the ring stroke must read far stronger than the interior wash")

	var glow: Texture2D = LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING_GLOW)
	var glow_image: Image = glow.get_image()
	var glow_size: int = glow_image.get_width()
	var glow_center: int = int((glow_size - 1) * 0.5)
	var glow_band_x: int = glow_center + int(round(float(glow_center) * LockonTextureCache.RING_GLOW_RADIUS_RATIO))
	_expect(
		glow_image.get_pixel(clampi(glow_band_x, 0, glow_size - 1), glow_center).a > 0.2,
		"the glow piece should carry a readable band around the ring radius"
	)
	_expect(glow_image.get_pixel(0, 0).a <= 0.001, "the glow piece must leave its corners empty")

	var mark: Texture2D = LockonTextureCache.get_texture(LockonTextureCache.PIECE_MARK)
	var mark_image: Image = mark.get_image()
	var mark_size: int = mark_image.get_width()
	var mark_center: int = int((mark_size - 1) * 0.5)
	# 인장은 공을 덮지 않는다 — 가운데는 비어 있고 고리가 공 둘레에 앉는다.
	_expect(
		mark_image.get_pixel(mark_center, mark_center).a <= 0.05,
		"the ball mark must leave its centre open so the ball stays readable"
	)
	# 정확히 한 픽셀을 짚지 않고 가운데 행의 반지름 구간을 훑는다 — 조각 치수가
	# 바뀌어도 "고리가 있다 / 먹 윤곽이 있다" 자체를 본다.
	var mark_ring: Color = _brightest_in_band(mark_image, 0.52, 0.78)
	_expect(mark_ring.a > 0.6, "the ball mark ring should be a solid jade stroke (got %.3f)" % mark_ring.a)
	_expect(mark_ring.r > 0.5, "the mark ring must stay bright so the jade tint reads (got %.3f)" % mark_ring.r)
	var mark_contour: Color = _darkest_opaque_in_band(mark_image, 0.68, 0.86)
	_expect(
		mark_contour.a > 0.3 and mark_contour.r < 0.3,
		"the mark needs a dark ink contour so it survives on a bright ball (a %.3f v %.3f)" % [
			mark_contour.a,
			mark_contour.r,
		]
	)
	_expect(mark_image.get_pixel(0, 0).a <= 0.001, "the ball mark must leave its corners empty")


# GRT-063: 드로우 경로는 캐시 조회만 하므로 부트 소유자가 없으면 표식은 영영 null 이다.
func _verify_boot_owner_bakes_the_pieces() -> void:
	LockonTextureCache.reset_cache_for_test()
	_expect(
		LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING) == null,
		"the boot-owner leg must start from a cold cache"
	)
	var runtime: Object = ViperSkillRuntime.new()
	runtime.prewarm_assets()
	_expect(
		LockonTextureCache.is_prewarmed(),
		"viper_skill_runtime.prewarm_assets() is the declared boot owner of the lockon pieces (GRT-063)"
	)
	_expect(
		LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING) != null,
		"the loadout prewarm ladder should leave the ring piece resident"
	)


# 필드가 없는 런타임(get() 이 null)이면 아무것도 그리지 않는다. 부모 viper_skill_runtime 은
# Codex 착지 cfb414819 이후 필드를 소유하므로 부재 객체는 맨 RefCounted 로 만든다(착지 시 관제탑 개정).
func _verify_missing_fields_draw_nothing() -> void:
	var runtime: Object = RefCounted.new()
	_expect(
		runtime.get(&"shadow_lockon_active") == null,
		"this seal's premise is an object without the lockon fields"
	)
	var canvas := RecordingCanvas.new()
	LockonIndicatorRenderer.clear()
	var count: int = LockonIndicatorRenderer.draw(
		runtime,
		canvas,
		Vector2.ZERO,
		_build_layout(),
		SILHOUETTE_CONSTANTS,
		1.0,
		1000
	)
	_expect(count == 0, "a runtime without lockon fields must draw nothing")
	_expect(canvas.calls.is_empty(), "a runtime without lockon fields must not touch the canvas")
	var query := ViperSkillVisibilityQuery.new()
	_expect(
		not query.has_shadow_lockon_indicator_visuals(runtime),
		"the visibility term must be false while the fields are absent"
	)


# active / in_range / 축소 LOD 조합별 draw 수. 예산은 프레임당 4 다.
func _verify_draw_budget_table() -> void:
	var runtime := LockonRuntime.new()
	_seed_hologram_sheet(runtime)
	var canvas := RecordingCanvas.new()
	var rows: Array[String] = []

	# 비활성 = 0.
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_active = false
	runtime.shadow_lockon_radius = 140.0
	_expect(_draw_at(runtime, canvas, 1.0, 1000) == 0, "an inactive lockon must draw nothing")
	rows.append("inactive=0")

	# 활주 거리 0 = 유도가 없다 = 표식도 없다.
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 0.0
	_expect(_draw_at(runtime, canvas, 1.0, 1000) == 0, "a zero dash distance must draw nothing")
	rows.append("radius0=0")

	# 활성 · 범위 밖 = 글로우 + 원환.
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_radius = 140.0
	runtime.shadow_lockon_in_range = false
	# 첫 프레임은 등장 포락이 0 이라 아무것도 안 나온다(0.08초 스케일 인).
	_expect(_draw_at(runtime, canvas, 1.0, 1000) == 0, "the appear envelope should start from nothing")
	canvas.reset()
	var out_of_range: int = _draw_at(runtime, canvas, 1.0, 1200)
	_expect(out_of_range == 2, "active + out of range should draw the glow and the ring only (got %d)" % out_of_range)
	_expect(canvas.count("primitive") == 2, "both out-of-range layers should be draw_primitive quads")
	_expect(canvas.count("texture_rect_region") == 0, "no prediction silhouette outside the lock range")
	rows.append("out_of_range=%d" % out_of_range)

	# 활성 · 범위 안 = 글로우 + 원환 + 공 마커 + 유도 예고.
	canvas.reset()
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	runtime.shadow_lockon_target_x = 430.0
	var in_range: int = _draw_at(runtime, canvas, 1.0, 1300)
	_expect(in_range == 4, "active + in range should draw exactly the four budgeted layers (got %d)" % in_range)
	_expect(canvas.count("primitive") == 3, "glow, ring and ball mark are draw_primitive quads")
	_expect(canvas.count("texture_rect_region") == 1, "the prediction silhouette reuses the hologram texture")
	rows.append("in_range=%d" % in_range)

	# 계약: shadow_lockon_target_x 는 클램프된 패들 **좌상단** x 다. 실루엣 중심으로
	# 그대로 쓰면 패들 폭 절반만큼 왼쪽으로 밀린다
	# (docs/serin_whirlwind_kick_homing_contract.md).
	var silhouette_rect: Rect2 = _find_rect(canvas, "texture_rect_region")
	var expected_center_x: float = runtime.shadow_lockon_target_x + PADDLE_SIZE.x * 0.5
	_expect(
		absf(silhouette_rect.position.x + silhouette_rect.size.x * 0.5 - expected_center_x) < 0.01,
		"the prediction silhouette centre should be target_x + paddle_width/2 (got %.2f, expected %.2f)" % [
			silhouette_rect.position.x + silhouette_rect.size.x * 0.5,
			expected_center_x,
		]
	)

	# 금박 전이: 락온되면 원환 색이 자주에서 금박으로 간다.
	var gold_color: Color = _find_ring_color(canvas)
	canvas.reset()
	runtime.shadow_lockon_in_range = false
	_draw_at(runtime, canvas, 1.0, 1400)
	var violet_color: Color = _find_ring_color(canvas)
	_expect(gold_color.g > violet_color.g, "the ring should brighten toward gold on lock-on")
	_expect(violet_color.b > violet_color.g, "the idle ring should read violet")

	# 축소 LOD: 글로우·펄스 생략, 원환·마커 본체 유지(UI-004).
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_in_range = true
	_draw_at(runtime, canvas, 0.48, 2000)
	canvas.reset()
	var reduced: int = _draw_at(runtime, canvas, 0.48, 2200)
	_expect(reduced == 3, "reduced LOD should drop the glow quad and keep ring + mark + prediction (got %d)" % reduced)
	_expect(canvas.count("primitive") == 2, "reduced LOD keeps the ring and the ball mark")
	_expect(reduced < in_range, "the reduced LOD variant must be cheaper than the full one")
	rows.append("reduced_lod=%d" % reduced)

	# 고주사 LOD 는 effect_lod_scale 이 1.0 이어도 같은 축소 변형을 타야 한다.
	Engine.max_fps = 144
	LockonIndicatorRenderer.clear()
	canvas.reset()
	_draw_at(runtime, canvas, 1.0, 3000)
	canvas.reset()
	var high_refresh: int = _draw_at(runtime, canvas, 1.0, 3200)
	Engine.max_fps = 90
	_expect(
		high_refresh == 3,
		"high-refresh LOD should take the same reduced variant at full effect scale (got %d)" % high_refresh
	)
	rows.append("high_refresh=%d" % high_refresh)

	for row: String in rows:
		var value: int = int(row.split("=")[1])
		_expect(value <= 4, "the per-frame draw budget is 4 (%s)" % row)
	print("viper_shadow_step_lockon_indicator_smoke: draw budget %s" % ", ".join(rows))


# 반지름이 매 프레임 변해도 조각을 다시 굽지 않는다 — 쿼드 스케일만 바뀐다.
func _verify_radius_sweep_never_rebakes() -> void:
	var runtime := LockonRuntime.new()
	_seed_hologram_sheet(runtime)
	var canvas := RecordingCanvas.new()
	LockonIndicatorRenderer.clear()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	var bakes_before: int = LockonTextureCache.get_bake_count()
	var widest := 0.0
	var narrowest := 1.0e9
	var max_draws := 0
	# 등장 포락을 먼저 연다 — 첫 프레임의 빈 draw 가 최소 span 을 0 으로 만들면
	# "쿼드가 실제로 커졌다"는 단언이 공허해진다.
	runtime.shadow_lockon_radius = 20.0
	_draw_at(runtime, canvas, 1.0, 4000)
	for frame in range(90):
		canvas.reset()
		runtime.shadow_lockon_radius = 20.0 + float(frame) * 3.1
		max_draws = maxi(max_draws, _draw_at(runtime, canvas, 1.0, 5000 + frame * 16))
		var span: float = _find_quad_span(canvas)
		widest = maxf(widest, span)
		narrowest = minf(narrowest, span)
	_expect(
		LockonTextureCache.get_bake_count() == bakes_before,
		"a growing radius must never rebake a piece (receipt %d -> %d)" % [
			bakes_before,
			LockonTextureCache.get_bake_count(),
		]
	)
	_expect(widest > narrowest * 3.0, "the sweep should actually have resized the ring quad")
	_expect(max_draws <= 4, "the budget must hold across the whole sweep (peak %d)" % max_draws)
	print("viper_shadow_step_lockon_indicator_smoke: radius sweep rebakes=0 span %.1f -> %.1f peak_draws=%d" % [
		narrowest,
		widest,
		max_draws,
	])


# 활주 중에는 다른 shadow_step 비주얼이 전부 꺼져 있다. 락온 항이 없으면 드로우
# 경로가 통째로 조기 return 해서 표식이 영영 안 그려진다(GRT-016).
func _verify_visibility_gate_carries_the_lockon_term() -> void:
	var runtime := LockonRuntime.new()
	var query := ViperSkillVisibilityQuery.new()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 120.0
	_expect(
		not query.has_shadow_step_visuals(runtime),
		"the premise: no legacy shadow_step visual is live during the dash window"
	)
	_expect(
		query.has_shadow_lockon_indicator_visuals(runtime),
		"an active lockon with a positive radius should be visible"
	)
	_expect(
		query.has_visible_effects(runtime),
		"has_visible_effects must carry the lockon term or the whole viper draw path early-returns"
	)
	runtime.shadow_lockon_active = false
	_expect(
		not query.has_visible_effects(runtime),
		"the reverse leg: with the lockon down, nothing else keeps the viper draw path alive"
	)
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 0.0
	_expect(
		not query.has_shadow_lockon_indicator_visuals(runtime),
		"a zero radius must not keep the draw path awake"
	)


# 득점·서브 대기·라운드 재시작·리셋·취소가 전부 들어오는 reset_round 경로.
func _verify_reset_clears_immediately_and_reverse_leg() -> void:
	var runtime := LockonRuntime.new()
	_seed_hologram_sheet(runtime)
	var canvas := RecordingCanvas.new()
	LockonIndicatorRenderer.clear()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 160.0
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	_draw_at(runtime, canvas, 1.0, 9000)
	canvas.reset()
	_expect(_draw_at(runtime, canvas, 1.0, 9200) == 4, "the lockon should be live before the reset")

	# 역방향 먼저: 정리 훅 없이 active 만 내리면 페이드 잔존이 남는다.
	canvas.reset()
	runtime.shadow_lockon_active = false
	var residue: int = _draw_at(runtime, canvas, 1.0, 9240)
	_expect(
		residue > 0,
		"reverse leg: without the cleanup hook the 0.12s fade still paints after the window closes"
	)

	# 생산 경로 리셋: viper_skill_runtime.reset_round → ViperSkillResetRuntime → clear().
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_active = true
	_draw_at(runtime, canvas, 1.0, 9400)
	_expect(_draw_at(runtime, canvas, 1.0, 9600) > 0, "the lockon should be live before the round reset")
	runtime.reset_round({"preserve_ignition_aura": false, "preserve_dual_glitch": false})
	_expect(
		LockonIndicatorRenderer.get_last_draw_count() == 0,
		"reset_round must zero the indicator receipt immediately"
	)
	canvas.reset()
	runtime.shadow_lockon_active = false
	_expect(
		_draw_at(runtime, canvas, 1.0, 9620) == 0,
		"nothing may survive the round reset into the next rally (GRT-062)"
	)
	_expect(canvas.calls.is_empty(), "the canvas must stay untouched after the round reset")

	# 필드가 0 으로 초기화된 상태(리셋 직후 런타임)도 방어적으로 0 이다.
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 0.0
	_expect(_draw_at(runtime, canvas, 1.0, 9800) == 0, "a reset-zeroed radius must draw nothing")

	# 발동 프레임: 런타임이 5필드를 통째로 0 으로 내린다(clear_lockon). 그래도
	# 0.12초 페이드가 마지막 반지름으로 살아 있어야 한다 — 여기서 즉시 0 이 되면
	# 표식이 발동과 함께 툭 꺼진다.
	LockonIndicatorRenderer.clear()
	canvas.reset()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 150.0
	runtime.shadow_lockon_in_range = true
	_draw_at(runtime, canvas, 1.0, 10000)
	_expect(_draw_at(runtime, canvas, 1.0, 10200) == 4, "the lockon should be live right before activation")
	runtime.shadow_lockon_active = false
	runtime.shadow_lockon_radius = 0.0
	runtime.shadow_lockon_in_range = false
	runtime.shadow_lockon_target_x = 0.0
	canvas.reset()
	var activation_fade: int = _draw_at(runtime, canvas, 1.0, 10240)
	_expect(activation_fade > 0, "the activation frame should hand over to the 0.12s fade, not cut to black")
	var fade_span: float = _find_quad_span(canvas)
	_expect(
		fade_span > 300.0,
		"the fade must keep the last shown radius, not collapse to the zeroed field (span %.1f)" % fade_span
	)
	_expect(_draw_at(runtime, canvas, 1.0, 10400) == 0, "the fade should be finished 0.12s after activation")


# 표식은 시간만 쓴다. 전역 RNG 를 한 번도 당기지 않는다.
func _verify_presentation_only_rng() -> void:
	var runtime := LockonRuntime.new()
	_seed_hologram_sheet(runtime)
	var canvas := RecordingCanvas.new()
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 150.0
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)

	seed(20260907)
	var expected: int = randi()
	seed(20260907)
	LockonIndicatorRenderer.clear()
	for frame in range(60):
		canvas.reset()
		_draw_at(runtime, canvas, 1.0, 12000 + frame * 16)
	_expect(
		randi() == expected,
		"the indicator must not consume the authoritative RNG stream (presentation time only)"
	)
	for source_path: String in [
		"res://scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd",
		"res://scripts/characters/viper_shadow_step_lockon_texture_cache.gd",
	]:
		var source: String = FileAccess.get_file_as_string(source_path)
		for banned: String in ["randf(", "randi(", "randf_range(", "randi_range(", "RandomNumberGenerator", "pick_random(", "rand_from_seed("]:
			_expect(
				not source.contains(banned),
				"%s must stay RNG-free (%s)" % [source_path, banned]
			)


# 절차 이펙트를 싸구려 선으로 때우지 않는다. 4점 텍스처 쿼드는 draw_primitive 다(GRT-066).
func _verify_no_immediate_mode_strokes_remain() -> void:
	var source: String = FileAccess.get_file_as_string(
		"res://scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd"
	)
	for banned: String in ["draw_arc(", "draw_line(", "draw_polyline(", "draw_colored_polygon(", "draw_circle("]:
		_expect(
			not source.contains("canvas.%s" % banned),
			"the lockon indicator must not stroke outlines with %s" % banned
		)
	_expect(source.contains("draw_primitive("), "the lockon quads should be submitted through draw_primitive (GRT-066)")


# 표식은 파동/홀로그램보다 아래 겹이다.
func _verify_draw_order_places_the_indicator_below_the_hologram() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/characters/viper_skill_draw_runtime.gd")
	var indicator_at: int = source.find("ViperShadowStepLockonIndicatorRenderer.draw(")
	var wave_at: int = source.find("draw_shadow_step_wave(")
	var hologram_at: int = source.find("draw_shadow_step_hologram(")
	_expect(indicator_at >= 0, "the viper draw order should call the lockon indicator")
	_expect(wave_at > indicator_at, "the lockon indicator must be drawn under the shadow wave")
	_expect(hologram_at > indicator_at, "the lockon indicator must be drawn under the shadow hologram")


func _start_production_draw_probe() -> void:
	var runtime := LockonRuntime.new()
	_seed_hologram_sheet(runtime)
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 180.0
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	runtime.shadow_lockon_target_x = 430.0
	# 등장 포락을 미리 열어 둔다(실 캔버스 프레임은 벽시계로 돈다).
	LockonIndicatorRenderer.clear()
	var warmup := RecordingCanvas.new()
	var now: int = Time.get_ticks_msec()
	LockonIndicatorRenderer.draw(runtime, warmup, Vector2.ZERO, _build_layout(), SILHOUETTE_CONSTANTS, 1.0, now - 400)
	var registry := StubRegistry.new()
	registry.instances["viper_skill_runtime"] = runtime
	_probe = ProductionDrawProbe.new()
	_probe.effects_drawer = BattlePlayfieldEffectsDrawer.new()
	_probe.registry = registry
	# 실제 드로우 컨텍스트 키(좌상단 player_pos + 패들 치수)만 준다 —
	# 중심 계산은 생산 코드가 한다.
	_probe.draw_context = {
		"selected_character_type": "viper",
		"player_pos": PLAYER_CENTER - PADDLE_SIZE * 0.5,
		"player_paddle_size": PADDLE_SIZE,
	}
	get_root().add_child(_probe)
	_probe.queue_redraw()


func _verify_production_draw_probe() -> void:
	_expect(_probe.draw_count > 0, "the production draw probe should receive a real _draw callback")
	_expect(
		_probe.indicator_draw_count == 4,
		"the production ViperSkillDrawRuntime path should submit all four lockon layers (got %d)" % _probe.indicator_draw_count
	)
	print("viper_shadow_step_lockon_indicator_smoke: production path draws=%d" % _probe.indicator_draw_count)


func _draw_at(runtime: Object, canvas: Object, lod_scale: float, now_msec: int) -> int:
	return LockonIndicatorRenderer.draw(
		runtime,
		canvas,
		Vector2.ZERO,
		_build_layout(),
		SILHOUETTE_CONSTANTS,
		lod_scale,
		now_msec
	)


func _build_layout() -> Dictionary:
	return {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"player_center": PLAYER_CENTER,
		"player_paddle_size": PADDLE_SIZE,
	}


func _build_draw_runtime_constants() -> Dictionary:
	return {
		"viper_hologram_base_visual_size": Vector2(160.0, 160.0),
		"viper_hologram_base_paddle_width": 155.0,
		"viper_hologram_feet_offset": 12.0,
		"shadow_step_hologram_frames": 30.0,
		"shadow_step_starburst_frames": 5,
	}


# 헤드리스에서 시트 로드가 실패해도 예고 실루엣 레그가 공허해지지 않게 미리 채운다.
func _seed_hologram_sheet(runtime: Object) -> void:
	var sheet: Texture2D = runtime._get_viper_hologram_attack_sheet(1)
	if sheet == null:
		var image: Image = Image.create(640, 320, false, Image.FORMAT_RGBA8)
		image.fill(Color(1.0, 1.0, 1.0, 1.0))
		runtime.viper_hologram_attack_right_sheet = ImageTexture.create_from_image(image)
		runtime.viper_hologram_attack_left_sheet = runtime.viper_hologram_attack_right_sheet
	elif runtime._get_viper_hologram_attack_sheet(-1) == null:
		runtime.viper_hologram_attack_left_sheet = sheet


# 가운데 행에서 반지름 비율 구간 안 가장 불투명한 픽셀.
func _brightest_in_band(image: Image, inner: float, outer: float) -> Color:
	var best := Color(0.0, 0.0, 0.0, 0.0)
	var size: int = image.get_width()
	var center: float = (float(size) - 1.0) * 0.5
	var row: int = int(round(center))
	for x in range(size):
		var ratio: float = absf(float(x) - center) / max(1.0, center)
		if ratio < inner or ratio > outer:
			continue
		var pixel: Color = image.get_pixel(x, row)
		if pixel.a > best.a:
			best = pixel
	return best


# 같은 구간에서 "칠해져 있으면서 가장 어두운" 픽셀 — 먹 윤곽을 찾는다.
func _darkest_opaque_in_band(image: Image, inner: float, outer: float) -> Color:
	var best := Color(1.0, 1.0, 1.0, 0.0)
	var size: int = image.get_width()
	var center: float = (float(size) - 1.0) * 0.5
	var row: int = int(round(center))
	for x in range(size):
		var ratio: float = absf(float(x) - center) / max(1.0, center)
		if ratio < inner or ratio > outer:
			continue
		var pixel: Color = image.get_pixel(x, row)
		if pixel.a > 0.25 and pixel.r < best.r:
			best = pixel
	return best


func _find_rect(canvas: RecordingCanvas, kind: String) -> Rect2:
	for call_entry: Dictionary in canvas.calls:
		if str(call_entry.get("name", "")) == kind:
			var value: Variant = call_entry.get("rect", Rect2())
			if value is Rect2:
				return value
	return Rect2()


# 원환은 두 번째 primitive 다(첫 번째는 글로우). 축소 LOD 에서는 첫 번째가 원환이다.
func _find_ring_color(canvas: RecordingCanvas) -> Color:
	var primitives: Array[Dictionary] = []
	for call_entry: Dictionary in canvas.calls:
		if str(call_entry.get("name", "")) == "primitive":
			primitives.append(call_entry)
	if primitives.size() >= 2:
		var value: Variant = primitives[1].get("color", Color.WHITE)
		if value is Color:
			return value
	if primitives.size() == 1:
		var single: Variant = primitives[0].get("color", Color.WHITE)
		if single is Color:
			return single
	return Color.WHITE


func _find_quad_span(canvas: RecordingCanvas) -> float:
	for call_entry: Dictionary in canvas.calls:
		if str(call_entry.get("name", "")) != "primitive":
			continue
		var value: Variant = call_entry.get("points", PackedVector2Array())
		if value is PackedVector2Array:
			var points: PackedVector2Array = value
			if points.size() == 4:
				return points[0].distance_to(points[1])
	return 0.0


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
