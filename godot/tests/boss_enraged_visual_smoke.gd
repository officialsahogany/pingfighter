extends SceneTree

# 기획서 결정 1 '분노 표시(보스 오라)' 3a: 탑 분노 전투(enraged_boss_active)에서 모든 보스에 그리는
# 상태 없는 분노 오라와 홍련 인페르노 분노 연출 연결. 그리기 컨텍스트가 분노 값을 싣고, 공용 상태
# 오버레이(2~8층)와 1층 보스 렌더러가 실제 그리기 콜백에서 오라를 그리며, 숨김·혼 승천 스냅샷·조각 미베이크
# 프레임에는 그리지 않는다. 위치는 시간과 번호의 해시라 같은 시각이면 같은 쿼드가 나온다.
# 보강(사용자 2026-10-04 "보강혀라"): 분노면 보스 몸통 프레임을 덧칠 색으로 한 번 더 그려 어두운 몸도
# 원본 가산 틴트처럼 붉게 달아오른다. 평시는 한 번만 그리고, 옥토선자는 기절 밖 모션에도 틴트를 받는다.

const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const StatusOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BattleDrawPlayfieldSceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const HongryunState := preload("res://scripts/stages/stage5/stage5_hongryun_state.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const OktoseonjaRenderer := preload("res://scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd")
# 지굴왕·거미각시·포웅귀의 새 스프라이트 렌더러(다른 레인 작업이라 아직 미커밋일 수 있음). 파일이 있으면
# 모든 모션에서 몸통 틴트와 덧칠을 받아야 한다(기절 모션만 공용 감전 색조를 곱하던 자리는 틴트가 빠진다).
const OPTIONAL_SPRITE_TINT_ROUTES := {
	"res://scripts/stages/stage2/stage2_molewang_sprite_renderer.gd": ["BossEnragedVisual.body_modulate(context)", "BossEnragedVisual.glow_modulate(context)"],
	"res://scripts/stages/stage2/stage2_geomigaksi_sprite_renderer.gd": ["modulate *= BossEnragedVisual.body_modulate(context)", "BossEnragedVisual.glow_modulate(context)"],
	"res://scripts/stages/stage3/stage3_poungui_sprite_renderer.gd": ["var modulate := BossEnragedVisual.body_modulate(context)", "BossEnragedVisual.glow_modulate(context)"],
}
# 분노 몸통 덧칠(보강, 사용자 2026-10-04 "보강혀라"): 보스 몸통 그리기가 덧칠 경로를 거쳐야 한다.
const BODY_GLOW_ROUTES := {
	"res://scripts/stages/stage1/stage1_boss_actor_renderer.gd": [
		"BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), sheet, sprite_rect, region, emp_modulate)",
		"_draw_flipped_body_with_glow(canvas, sheet, region, sprite_rect, emp_modulate, BossEnragedVisual.glow_modulate(context))",
	],
	"res://scripts/stages/stage2/stage2_boss_actor_renderer.gd": [
		"_enraged_glow = BossEnragedVisual.glow_modulate(context)",
		"BossEnragedVisual.draw_body_region(canvas, _enraged_glow, texture, draw_rect, source_rect, modulate)",
	],
	"res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd": [
		"_draw_pose(canvas, pose, feet, ElectricStunVisual.body_modulate(context), BossEnragedVisual.glow_modulate(context))",
		"BossEnragedVisual.draw_body_region(canvas, enraged_glow, texture, target_rect, source_rect, modulate)",
	],
	"res://scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd": [
		"var modulate := BossEnragedVisual.body_modulate(context)",
		"BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture, destination,",
	],
	"res://scripts/stages/stage4/stage4_ponk_boss_actor_renderer.gd": [
		"_draw_body_sheet(canvas, center, hit_active, red, ElectricStunVisual.body_modulate(context), BossEnragedVisual.glow_modulate(context))",
		"BossEnragedVisual.draw_body_region(canvas, enraged_glow, _sheet, dest_rect, src_rect, modulate * electric_modulate)",
	],
	"res://scripts/stages/stage4/stage4_biyeon_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture,"],
	"res://scripts/stages/stage4/stage4_ure_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture,"],
	"res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd": [
		"_draw_pose(canvas, pose, feet, ElectricStunVisual.body_modulate(context), BossEnragedVisual.glow_modulate(context))",
		"BossEnragedVisual.draw_body_region(canvas, enraged_glow, texture, target_rect, source_rect, modulate)",
	],
	"res://scripts/stages/stage5/stage5_danhong_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture,"],
	"res://scripts/stages/stage5/stage5_mukhyeon_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture,"],
	"res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd": [
		"_enraged_glow = BossEnragedVisual.glow_modulate(context)",
		"BossEnragedVisual.draw_body_region(canvas, _enraged_glow, texture, _sheet_target_rect(center, draw_size), src, _enraged_body_modulate)",
	],
	"res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(\n\t\tcanvas,\n\t\tBossEnragedVisual.glow_modulate(context),"],
	"res://scripts/stages/stage8/stage8_minotaur_boss_actor_renderer.gd": ["BossEnragedVisual.draw_body_region(\n\t\tcanvas,\n\t\tBossEnragedVisual.glow_modulate(context),"],
}
# 몸통 색조 계약(ElectricStunVisual.body_modulate)이 없던 보스 렌더러. 몸통 그리기에 붉은 기운을 직접 곱한다.
const BODY_TINT_RENDERERS := [
	"res://scripts/stages/stage4/stage4_biyeon_actor_renderer.gd",
	"res://scripts/stages/stage4/stage4_ure_actor_renderer.gd",
	"res://scripts/stages/stage5/stage5_danhong_actor_renderer.gd",
	"res://scripts/stages/stage5/stage5_mukhyeon_actor_renderer.gd",
	"res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd",
	"res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd",
	"res://scripts/stages/stage8/stage8_minotaur_boss_actor_renderer.gd",
]

const BOSS_POS := Vector2(330.0, 25.0)
const BOSS_PADDLE := Vector2(100.0, 40.0)
const BOSS_HITBOX := 40.0

var _failures: Array[String] = []
var _route_canvas: Node2D = null
var _route_mode := ""
var _route_context: Dictionary = {}
var _route_quads := -1


class FakeCanvas:
	extends RefCounted

	var quads := 0
	var points: Array = []

	func draw_primitive(p: PackedVector2Array, _c: PackedColorArray, _u: PackedVector2Array, _t: Texture2D) -> void:
		quads += 1
		points.append(p.duplicate())


class RectCanvas:
	extends RefCounted

	var draws: Array = []

	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, src_rect: Rect2, modulate: Color = Color.WHITE, transpose: bool = false, clip_uv: bool = true) -> void:
		draws.append({"texture": texture, "rect": rect, "src": src_rect, "modulate": modulate, "transpose": transpose, "clip_uv": clip_uv})


class FakeOwner:
	extends RefCounted

	var data: Dictionary = {}

	func _init(initial: Dictionary) -> void:
		data = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_unbaked_pieces_draw_nothing()
	Pieces.prewarm()
	_verify_direct_aura_gate_and_bounds()
	_verify_aura_is_stateless()
	_verify_draw_contexts_carry_enraged_flag()
	_verify_hongryun_inferno_enraged_key()
	_verify_body_tint()
	_verify_body_glow()
	_verify_body_glow_sources()
	await _verify_body_glow_routes()
	await _verify_status_overlay_route()
	await _verify_stage1_route()

	if _route_canvas != null:
		_route_canvas.queue_free()
	if _failures.is_empty():
		print("boss_enraged_visual_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _enraged_context(extra: Dictionary = {}) -> Dictionary:
	var context := {
		"enraged_boss_active": true,
		"boss_sprite_draw_size": Vector2(160.0, 160.0),
		"boss_visual_center_y_offset": 30.0,
	}
	context.merge(extra, true)
	return context


func _verify_unbaked_pieces_draw_nothing() -> void:
	Pieces.reset_cache_for_test()
	var canvas := FakeCanvas.new()
	var drawn := BossEnragedVisual.draw_aura(canvas, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	_expect(drawn == 0 and canvas.quads == 0, "The aura must not draw (or bake) before the battle boot bakes the ember pieces")


func _verify_direct_aura_gate_and_bounds() -> void:
	var calm := FakeCanvas.new()
	_expect(BossEnragedVisual.draw_aura(calm, {"enraged_boss_active": false}, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0}) == 0 and calm.quads == 0, "A calm battle must not draw the enraged aura")
	for hidden_key in ["boss_soul_snapshot", "boss_soul_ascension_hidden"]:
		var hidden := FakeCanvas.new()
		_expect(BossEnragedVisual.draw_aura(hidden, _enraged_context({hidden_key: true}), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0}) == 0, "%s must hide the enraged aura" % hidden_key)
	var canvas := FakeCanvas.new()
	var drawn := BossEnragedVisual.draw_aura(canvas, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 3.0})
	var full_count: int = BossEnragedVisual.PARTICLE_SLOTS * 2
	_expect(drawn == canvas.quads, "draw_aura must report the quads it submitted (%d vs %d)" % [drawn, canvas.quads])
	_expect(drawn >= 8 and drawn <= full_count and drawn % 2 == 0, "An enraged battle should draw live dark-flame particles as glow + core pairs (drew %d of %d)" % [drawn, full_count])
	var center := BOSS_POS + Vector2(BOSS_PADDLE.x * 0.5, BOSS_HITBOX * 0.5)
	var outside := 0
	for quad_value in canvas.points:
		var quad: PackedVector2Array = quad_value
		for point in quad:
			if absf(point.x - center.x) > BOSS_PADDLE.x * 0.5 + 90.0 or point.y < center.y - 40.0 or point.y > center.y + 200.0:
				outside += 1
	_expect(outside == 0, "Dark-flame particles must start in the boss paddle and drift down, not elsewhere (%d corners outside)" % outside)
	var shaken := FakeCanvas.new()
	BossEnragedVisual.draw_aura(shaken, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2(7.0, -3.0), {"time_sec": 3.0})
	var first: PackedVector2Array = canvas.points[0]
	var moved: PackedVector2Array = shaken.points[0]
	_expect((moved[0] - first[0]).distance_to(Vector2(7.0, -3.0)) < 0.01, "The aura must ride the boss shake offset")


func _verify_aura_is_stateless() -> void:
	var a := FakeCanvas.new()
	var b := FakeCanvas.new()
	var c := FakeCanvas.new()
	BossEnragedVisual.draw_aura(a, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 7.25})
	BossEnragedVisual.draw_aura(b, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 7.25})
	BossEnragedVisual.draw_aura(c, _enraged_context(), BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO, {"time_sec": 7.75})
	_expect(a.points == b.points, "The same time must give the same aura (no hidden state or RNG)")
	_expect(a.points != c.points, "The aura must move over time")


func _verify_draw_contexts_carry_enraged_flag() -> void:
	for enraged in [true, false]:
		var scene: Dictionary = BattleDrawPlayfieldSceneContext.new().build(FakeOwner.new({"enraged_boss_active": enraged, "current_stage": 5}), Vector2.ZERO, null)
		_expect(scene.has("enraged_boss_active") and bool(scene["enraged_boss_active"]) == enraged, "The playfield scene context should carry enraged_boss_active=%s" % str(enraged))
		var actor: Dictionary = BattleDrawActorContext.new().build({
			"current_stage": 5,
			"enraged_boss_active": enraged,
			"boss_pos": BOSS_POS,
			"boss_paddle_size": BOSS_PADDLE,
		}, {})
		_expect(actor.has("enraged_boss_active") and bool(actor["enraged_boss_active"]) == enraged, "The actor context should carry enraged_boss_active=%s to the boss renderers" % str(enraged))


func _verify_hongryun_inferno_enraged_key() -> void:
	var state: Object = HongryunState.new()
	for enraged in [true, false, true]:
		state.update(1.0 / 60.0, {
			"current_stage": 5,
			"stage_boss_variant": "hongryun",
			"enraged_boss_active": enraged,
			"ball_active": false,
			"waiting_for_serve": true,
		}, {})
		var draw_context: Dictionary = state.get_actor_draw_context()
		_expect(bool(draw_context.get("stage5_hongryun_inferno_enraged", not enraged)) == enraged, "Hongryun should publish stage5_hongryun_inferno_enraged=%s from the battle enrage flag" % str(enraged))


# 사용자 2026-10-04 "캐릭터 자체 색감도 좀더 붉은 색조": 분노 전투면 보스 몸이 붉게 달아오른다.
func _verify_body_tint() -> void:
	_expect(BossEnragedVisual.body_modulate({"enraged_boss_active": false}, 1.0) == Color.WHITE, "A calm battle must keep the boss body colour")
	_expect(BossEnragedVisual.body_modulate(_enraged_context({"boss_soul_snapshot": true}), 1.0) == Color.WHITE, "The soul snapshot must keep the boss body colour")
	for time_sec in [0.0, 0.33, 0.66, 1.0]:
		var tint: Color = BossEnragedVisual.body_modulate(_enraged_context(), time_sec)
		_expect(tint.r > 1.2 and tint.b > 1.1 and absf(tint.g - 1.0) < 0.05 and tint.r > tint.b, "An enraged battle should glow the boss body red-violet at t=%.2f (%s)" % [time_sec, str(tint)])
	var shared: Color = ElectricStunVisual.body_modulate(_enraged_context())
	_expect(shared.r > 1.2 and shared.b > 1.1, "The shared boss body modulate should carry the enraged flush (%s)" % str(shared))
	_expect(ElectricStunVisual.body_modulate({"enraged_boss_active": false}) == Color.WHITE, "The shared boss body modulate must stay white in a calm battle without electric stun")
	for path in BODY_TINT_RENDERERS:
		var source := FileAccess.get_file_as_string(path)
		_expect(source.contains("BossEnragedVisual.body_modulate(context)"), "%s should multiply the enraged body flush into its body draw" % path)
	# 돌무지 장군은 _draw_frame 이 컨텍스트를 받지 않아 멤버로 넘긴다. 대입만 남고 그리기에서 빠지면 안 된다.
	for path in OPTIONAL_SPRITE_TINT_ROUTES:
		if FileAccess.file_exists(path):
			var sprite_source := FileAccess.get_file_as_string(path)
			for needle in OPTIONAL_SPRITE_TINT_ROUTES[path]:
				_expect(sprite_source.contains(str(needle)), "%s should carry the enraged body tint and glow in every motion (%s)" % [path, str(needle)])
	var tetriser_source := FileAccess.get_file_as_string("res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd")
	_expect(tetriser_source.contains("src, _enraged_body_modulate)"), "Tetriser should draw its body frame with the enraged flush member")


# 덧칠 색과 그리기: 평시·스냅샷은 덧칠 없음, 분노면 원본보다 조금 강한 알파로 어두운 몸에 붉은빛만 더하고
# 초록·파랑(명암과 색)은 그대로, 밝은 몸은 몸통 틴트 그대로(분홍으로 바래지 않음).
func _verify_body_glow() -> void:
	_expect(BossEnragedVisual.glow_modulate({"enraged_boss_active": false}, 1.0).a == 0.0, "A calm battle must not glow the boss body")
	_expect(BossEnragedVisual.glow_modulate(_enraged_context({"boss_soul_snapshot": true}), 1.0).a == 0.0, "The soul snapshot must not glow the boss body")
	for time_sec in [0.0, 0.33, 0.66, 1.0]:
		var glow: Color = BossEnragedVisual.glow_modulate(_enraged_context(), time_sec)
		var tint: Color = BossEnragedVisual.body_modulate(_enraged_context(), time_sec)
		var no_glow := Color(1.0, 1.0, 1.0, 0.0)
		_expect(glow.a >= 0.28 and glow.a <= 0.41, "The enraged body glow alpha should sit a little above the original additive red (+60~90) at t=%.2f (%.3f)" % [time_sec, glow.a])
		var dark := Color(0.10, 0.10, 0.12)
		var base := _lit(dark, tint, no_glow)
		var lit := _lit(dark, tint, glow)
		_expect(lit.r - base.r >= 0.2, "A dark boss body should flush red under the enraged glow at t=%.2f (R %.3f -> %.3f)" % [time_sec, base.r, lit.r])
		_expect(absf(lit.g - base.g) < 0.01, "The enraged glow must keep the body light and shade (green) at t=%.2f (G %.3f -> %.3f)" % [time_sec, base.g, lit.g])
		_expect(absf(lit.b - base.b) < 0.01 and lit.r > lit.b, "The enraged glow should add red light only (blue unchanged) at t=%.2f (%s)" % [time_sec, str(lit)])
		var stone := Color(0.72, 0.70, 0.66)
		var stone_flush := _lit(stone, tint, no_glow)
		var stone_lit := _lit(stone, tint, glow)
		_expect(stone_lit.r >= stone_flush.r and absf(stone_lit.g - stone_flush.g) < 0.01 and absf(stone_lit.b - stone_flush.b) < 0.01, "Light boss bodies should keep the accepted body tint (no extra pink) under the glow at t=%.2f (%s -> %s)" % [time_sec, str(stone_flush), str(stone_lit)])
		var white := _lit(Color(1.0, 1.0, 1.0), tint, glow)
		_expect(white.g > 0.99 and white.b > 0.99, "White highlights should stay white under the enraged glow (%s)" % str(white))
	var texture := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var rect := Rect2(10.0, 20.0, 30.0, 40.0)
	var region := Rect2(1.0, 2.0, 3.0, 4.0)
	var base_modulate := Color(1.3, 1.01, 1.15, 0.8)
	var calm := RectCanvas.new()
	BossEnragedVisual.draw_body_region(calm, BossEnragedVisual.glow_modulate({"enraged_boss_active": false}), texture, rect, region, base_modulate)
	_expect(calm.draws.size() == 1 and calm.draws[0]["modulate"] == base_modulate, "A calm boss body must be drawn once with its own modulate")
	var enraged_glow: Color = BossEnragedVisual.glow_modulate(_enraged_context(), 0.5)
	var canvas := RectCanvas.new()
	BossEnragedVisual.draw_body_region(canvas, enraged_glow, texture, rect, region, base_modulate)
	_expect(canvas.draws.size() == 2, "An enraged boss body should be drawn twice (body + glow), drew %d" % canvas.draws.size())
	if canvas.draws.size() == 2:
		var body: Dictionary = canvas.draws[0]
		var glow_draw: Dictionary = canvas.draws[1]
		_expect(body["modulate"] == base_modulate, "The body pass must keep the caller modulate")
		_expect(glow_draw["texture"] == texture and glow_draw["rect"] == rect and glow_draw["src"] == region and glow_draw["clip_uv"], "The glow pass must cover the exact same frame")
		var expected := BossEnragedVisual.glow_pass_color(base_modulate, enraged_glow)
		_expect(glow_draw["modulate"] == expected and is_equal_approx(expected.a, base_modulate.a * enraged_glow.a) and is_equal_approx(expected.g, base_modulate.g) and is_equal_approx(expected.b, base_modulate.b), "The glow pass colour should be the caller modulate times the glow gain (%s)" % str(glow_draw["modulate"]))


func _verify_body_glow_sources() -> void:
	for path in BODY_GLOW_ROUTES:
		var source := FileAccess.get_file_as_string(path)
		for needle in BODY_GLOW_ROUTES[path]:
			_expect(source.contains(str(needle)), "%s should draw its boss body through the enraged glow (%s)" % [path, str(needle)])


# 실제 그리기 콜백 경로: 1층(포도대장 돌진 시트, 2026-10-08 부터 고프레임 렌더러가 미리 올린 시트)과 옥토선자(대기·기절 모두).
func _verify_body_glow_routes() -> void:
	var texture := ImageTexture.create_from_image(Image.create(16, 16, false, Image.FORMAT_RGBA8))
	var stage1: Object = Stage1BossActorRenderer.new()
	(stage1.get("pododaejang_highframe_renderer") as Object).prewarm_assets()
	for enraged in [true, false]:
		var stage1_context := _enraged_context({"enraged_boss_active": enraged, "current_stage": 1, "stage1_boss_variant": "podo", "boss_pos": BOSS_POS, "boss_paddle_size": BOSS_PADDLE, "boss_hitbox_height": BOSS_HITBOX, "boss_dash_active": true, "boss_dash_sheet": texture, "boss_dash_frame": 0})
		var passes: int = await _count_glow_passes(stage1, stage1_context)
		_expect(passes == (1 if enraged else 0), "Stage 1 boss body should glow once only in an enraged battle (enraged=%s, passes=%d)" % [str(enraged), passes])
	var okto: Object = OktoseonjaRenderer.new()
	for motion in OktoseonjaRenderer.MOTIONS:
		okto.textures[motion] = texture
		var cells: Array = []
		for _cell in range(okto.frame_count(motion)):
			cells.append(Rect2(0.0, 0.0, 16.0, 16.0))
		okto.regions[motion] = cells
	for case in [[true, false], [true, true], [false, false]]:
		var okto_context := _enraged_context({"enraged_boss_active": case[0], "stage_boss_variant": "alice", "boss_pos": BOSS_POS, "boss_paddle_size": BOSS_PADDLE, "boss_hitbox_height": BOSS_HITBOX, "active_item_boss_stun_active": case[1]})
		BossEnragedVisual.debug_last_glow_base = Color.WHITE
		var okto_passes: int = await _count_glow_passes(okto, okto_context)
		var motion_label := "stun" if bool(case[1]) else "idle"
		if bool(case[0]):
			_expect(okto_passes == 1, "Oktoseonja body should glow in an enraged battle (%s, passes=%d)" % [motion_label, okto_passes])
			_expect(BossEnragedVisual.debug_last_glow_base.r > 1.2, "Oktoseonja body should take the enraged flush in the %s motion, not only stun (%s)" % [motion_label, str(BossEnragedVisual.debug_last_glow_base)])
		else:
			_expect(okto_passes == 0, "Oktoseonja body must not glow in a calm battle (passes=%d)" % okto_passes)


func _count_glow_passes(renderer: Object, context: Dictionary) -> int:
	_route_context = context
	_route_mode = "body"
	await _redraw_route(renderer)
	return BossEnragedVisual.debug_glow_pass_count


# 불투명 픽셀 하나: 바탕(텍스처 x 틴트) 위에 덧칠(텍스처 x 틴트 x 배율, 알파 glow.a)을 일반 합성.
func _lit(pixel: Color, tint: Color, glow: Color) -> Color:
	var base := Color(minf(pixel.r * tint.r, 1.0), minf(pixel.g * tint.g, 1.0), minf(pixel.b * tint.b, 1.0))
	var pass_color := BossEnragedVisual.glow_pass_color(tint, glow)
	var source := Color(minf(pixel.r * pass_color.r, 1.0), minf(pixel.g * pass_color.g, 1.0), minf(pixel.b * pass_color.b, 1.0))
	return base.lerp(source, glow.a)


func _verify_status_overlay_route() -> void:
	var renderer: Object = StatusOverlayRenderer.new()
	for case in [[true, true], [false, false]]:
		_route_quads = -1
		_route_context = _enraged_context({"enraged_boss_active": case[0], "current_stage": 4})
		_route_mode = "overlay"
		await _redraw_route(renderer)
		if bool(case[1]):
			_expect(_route_quads > 0, "The shared boss status overlay pass (Stages 2-8) should draw the enraged aura in a real draw callback")
		else:
			_expect(_route_quads == 0, "The shared boss status overlay pass must not draw the aura in a calm battle")


func _verify_stage1_route() -> void:
	var renderer: Object = Stage1BossActorRenderer.new()
	for case in [[true, true], [false, false]]:
		_route_quads = -1
		_route_context = _enraged_context({"enraged_boss_active": case[0], "current_stage": 1, "stage1_boss_variant": "podo", "boss_pos": BOSS_POS, "boss_paddle_size": BOSS_PADDLE, "boss_hitbox_height": BOSS_HITBOX})
		_route_mode = "stage1"
		await _redraw_route(renderer)
		if bool(case[1]):
			_expect(_route_quads > 0, "Stage 1 boss renderer should draw the enraged aura (it skips the shared status overlay pass)")
		else:
			_expect(_route_quads == 0, "Stage 1 boss renderer must not draw the aura in a calm battle")


func _redraw_route(renderer: Object) -> void:
	if _route_canvas == null:
		_route_canvas = Node2D.new()
		root.add_child(_route_canvas)
	if _route_canvas.draw.is_connected(_on_route_draw):
		_route_canvas.draw.disconnect(_on_route_draw)
	_route_canvas.set_meta("renderer", renderer)
	_route_canvas.draw.connect(_on_route_draw)
	BossEnragedVisual.debug_last_quad_count = -1
	BossEnragedVisual.debug_glow_pass_count = 0
	_route_canvas.queue_redraw()
	await process_frame
	await process_frame
	_route_quads = BossEnragedVisual.debug_last_quad_count


func _on_route_draw() -> void:
	var renderer: Object = _route_canvas.get_meta("renderer")
	if _route_mode == "overlay":
		renderer.draw_boss_status_overlays(_route_canvas, _route_context, BOSS_POS, BOSS_PADDLE, BOSS_HITBOX, Vector2.ZERO)
	else:
		renderer.draw(_route_canvas, _route_context, Vector2.ZERO)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
