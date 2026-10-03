extends SceneTree

# 기획서 결정 1 '분노 표시(보스 오라)' 3a: 탑 분노 전투(enraged_boss_active)에서 모든 보스에 그리는
# 상태 없는 분노 오라와 홍련 인페르노 분노 연출 연결. 그리기 컨텍스트가 분노 값을 싣고, 공용 상태
# 오버레이(2~8층)와 1층 보스 렌더러가 실제 그리기 콜백에서 오라를 그리며, 숨김·혼 승천 스냅샷·조각 미베이크
# 프레임에는 그리지 않는다. 위치는 시간과 번호의 해시라 같은 시각이면 같은 쿼드가 나온다.

const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const StatusOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const BattleDrawActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BattleDrawPlayfieldSceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const HongryunState := preload("res://scripts/stages/stage5/stage5_hongryun_state.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
# 지굴왕·거미각시·포웅귀의 새 스프라이트 렌더러(다른 레인 작업이라 아직 미커밋일 수 있음). 파일이 있으면
# 몸통 틴트 경로를 따라야 한다. 거미각시·포웅귀는 공용 몸통 색조 함수, 지굴왕은 직접 곱한다.
const OPTIONAL_SPRITE_TINT_ROUTES := {
	"res://scripts/stages/stage2/stage2_molewang_sprite_renderer.gd": "BossEnragedVisual.body_modulate(context)",
	"res://scripts/stages/stage2/stage2_geomigaksi_sprite_renderer.gd": "ElectricStunVisual.body_modulate(context)",
	"res://scripts/stages/stage3/stage3_poungui_sprite_renderer.gd": "ElectricStunVisual.body_modulate(context)",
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
			_expect(FileAccess.get_file_as_string(path).contains(str(OPTIONAL_SPRITE_TINT_ROUTES[path])), "%s should carry the enraged body tint" % path)
	var tetriser_source := FileAccess.get_file_as_string("res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd")
	_expect(tetriser_source.contains("src, _enraged_body_modulate)"), "Tetriser should draw its body frame with the enraged flush member")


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
