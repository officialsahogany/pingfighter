extends SceneTree

# 피드백28 D2(2026-09-17): 무혼/금화/불씨 획득 순간 플레이어 패들 주변에서 가는 빛줄기가 위로 솟구치고 잔별이 반짝인다
# (참고 영상: 세로 광선 막대 + 4각 반짝임). 무혼 보라·금화 노랑·불씨 파랑. 순수 표시(벽시계·독립 RNG·고정 풀·할당 없음).
# 트리거: 전투 무혼 획득(starpoint_collection_reward_policy), 경로 선택 공 발사 획득(tower_ascent_flow_map_progress).
# 그리기: 전투 임팩트 패스·ROUTE_AIM 플레이어 패스(battle_playfield_effects_drawer). 서브/리셋에서 clear.
# 피드백29-13 v2: 몸을 감싸는 오오라(글로우 텍스처 3겹) + 폭이 제각각인 줄기 16개(머리 글린트) + 더 빠른 상승(수명 0.62초).
# 코덱스 리뷰 P2(2026-09-18): 가산 합성은 재질을 유지하는 전용 FX CanvasItem(currency_gain_rise_fx_host)이 담당한다.
# 앞 겹(줄기·잔별·글린트)은 호스트 레이어가, 오오라는 캐릭터 뒤 훅 자리가 그린다. 호스트는 부트 프리웜이 만들고,
# 살아 있는 이벤트가 없으면 내려가며, 리셋·전투 종료 정리 경계(BattleFxRegistry)에서도 내려간다.
# 코덱스 리뷰 P2 2건(67b98d41e, 2026-09-19): (1) 탑 진입·이벤트 전투 복귀의 suspend 가 배틀 스코프를 숨겨도 ROUTE_AIM
# 픽업 솟구침은 보여야 한다 → 호스트는 지도 국면 스코프에 붙는다. (2) 경화수월 좌우 반전 중 호스트는 플레이어와 같은
# 플레이필드 변환을 써야 한다 → 후속(2026-09-19): 씬 드로어가 BattleFxRegistry.sync_playfield_mirror 로 스코프를 뒤집고
# 호스트는 unmirrored 배치만 한다(스코프 부착 호스트 전부에 같은 반전이 걸린다).
const Rise := preload("res://scripts/effects/currency_gain_rise_state.gd")
const SceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const FxHost := preload("res://scripts/effects/currency_gain_rise_fx_host.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const Flare := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const Policy := preload("res://scripts/stages/common/starpoint_collection_reward_policy.gd")
const EffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const Catalog := preload("res://scripts/resources/gameplay_effect_audio_module_catalog.gd")
const BootPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")

var _failures: Array[String] = []


class RecorderCanvas extends RefCounted:
	var primitives := 0
	var textured := 0
	var colors: Array[Color] = []
	var textured_rects: Array[Rect2] = []
	var min_y := INF
	var max_y := -INF
	func draw_primitive(points: PackedVector2Array, point_colors: PackedColorArray, _uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		primitives += 1
		if texture != null:
			textured += 1
			textured_rects.append(Rect2(points[0], points[2] - points[0]))
		for point in points:
			min_y = minf(min_y, point.y)
			max_y = maxf(max_y, point.y)
		colors.append(point_colors[2])


class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class MirrorCanvas extends Node2D:
	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := false


class BattleOnlyHost extends "res://scripts/core/battle_field_fx_host.gd":
	func tear_down(free_self: bool = false) -> void:
		super.tear_down(free_self)


class PerkState extends RefCounted:
	var collected := 0
	func collect_star_points(_amount: int, _character: String, _catalog: Object, _owner: Object, _registry: Object) -> bool:
		collected += 1
		return false


func _init() -> void:
	_model_contract()
	_draw_contract()
	_aura_and_pace_contract()
	_combat_trigger()
	_route_trigger_contract()
	_registration()
	_material_contract()
	call_deferred("_finish")


func _finish() -> void:
	await _fx_host_contract()
	await _map_phase_and_mirror_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_currency_gain_rise_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# 코덱스 리뷰 P2: 상태는 캔버스 재질을 만지지 않고, 실전 프레임 경로는 호스트 동기화다.
func _material_contract() -> void:
	var state_source: String = FileAccess.get_file_as_string("res://scripts/effects/currency_gain_rise_state.gd")
	_expect(not state_source.contains(".material = ") and not state_source.contains("previous_material"), "the state never swaps a canvas material inside draw")
	_expect(state_source.contains("func sync_fx_host(") and state_source.contains("func prewarm_runtime_nodes(owner: Object)") and state_source.contains("func prewarm_assets_step()"), "the state owns the host through the boot prewarm hooks and a per-frame sync")
	var clear_body: String = state_source.substr(state_source.find("func clear() -> void:"), 400)
	_expect(clear_body.contains("hide_fx_host()"), "clear() (serve/reset cleanup) hides the host")
	var host_source: String = FileAccess.get_file_as_string("res://scripts/effects/currency_gain_rise_fx_host.gd")
	_expect(host_source.begins_with('extends "res://scripts/core/battle_field_fx_host.gd"') and host_source.contains("_layer.material = _additive_material") and host_source.contains("state.draw(self, shake_offset, now_msec, false, true)"), "the host is a battle FX host whose drawing layer holds the additive material and draws the front layers only")
	var drawer_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_playfield_effects_drawer.gd")
	_expect(drawer_source.count("sync_currency_gain_rise_fx(canvas, registry, shake_offset, draw_context)") == 2 and drawer_source.count("draw_currency_gain_rise(canvas, registry, shake_offset)") == 0, "both frame passes (impact / ROUTE_AIM player) sync the host instead of drawing on the shell canvas")
	_expect(FxHost.Z_INDEX == 10 and FxHost.HOST_NAME == "CurrencyGainRiseFxHost", "host sits on the playfield FX layer (z 10)")


func _map_phase_and_mirror_contract() -> void:
	var canvas := MirrorCanvas.new()
	canvas.name = "RiseMirrorSealCanvas"
	root.add_child(canvas)
	var registry := Registry.new()
	var rise: Object = Rise.new()
	registry.modules["currency_gain_rise_state"] = rise
	registry.modules["battle_view_layout"] = Layout.new()
	var drawer: Object = EffectsDrawer.new()
	rise.prewarm_runtime_nodes(canvas)
	var host: Node2D = rise.get_fx_host() as Node2D
	_expect(host != null and host.get_parent() != null and BattleFxRegistry.is_map_phase_scope(host.get_parent()) and str(host.get_parent().name) == BattleFxRegistry.MAP_PHASE_SCOPE_NAME, "the rise host attaches to the map-phase scope")
	if host == null:
		return
	# 대조군: 전투 전용 호스트는 여전히 배틀 스코프에 붙는다.
	var battle_only := BattleOnlyHost.new()
	battle_only.name = "RiseSealBattleOnlyHost"
	battle_only.attach_to_canvas(canvas)
	_expect(battle_only.get_parent() != null and str(battle_only.get_parent().name) == BattleFxRegistry.SCOPE_NAME and battle_only.is_visible_in_tree(), "negative control: a battle-only host still attaches to the battle scope")
	var anchor := Vector2(300.0, 650.0)
	var width := 1334.0
	rise.play("gold", anchor, Time.get_ticks_msec())
	var draw_context := {"width": width, "context_owner": canvas}
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, draw_context)
	_expect(host.visible and host.is_visible_in_tree(), "battle: a live rise is effectively visible")
	# 탑 진입·이벤트 전투 복귀와 같은 suspend: 배틀 스코프는 숨고 등록 호스트는 전부 tear_down 된다.
	BattleFxRegistry.suspend_from_canvas(canvas)
	_expect(not host.visible and not battle_only.visible, "suspend tears every registered host down, the rise host included")
	battle_only.show()
	_expect(battle_only.visible and not battle_only.is_visible_in_tree(), "negative: a battle-only host cannot show through the suspended battle scope")
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, draw_context)
	_expect(host.visible and host.is_visible_in_tree() and host.can_process(), "ROUTE_AIM after event combat: the live rise re-activates and is effectively visible under the map-phase scope (%s)" % str(host.get_debug_status()))
	BattleFxRegistry.resume_from_canvas(canvas)
	_expect(battle_only.is_visible_in_tree() and host.is_visible_in_tree(), "resume reveals the battle scope; the map-phase scope was never hidden")
	# 경화수월 반전: 호스트 좌표 = 씬 드로어 플레이필드 변환의 플레이어 좌표.
	var layout: Dictionary = Layout.new().build_game_layout(canvas.get_viewport_rect().size, width, 750.0)
	var surface := {"context_owner": canvas, "width": width, "game_offset": layout.game_offset, "render_scale": layout.render_scale, "shake_offset": Vector2.ZERO}
	var scene: Object = SceneDrawer.new()
	for mirrored: bool in [false, true]:
		canvas.stage3_alice_mirror_active = mirrored
		drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, draw_context)
		var transform_state: Dictionary = scene._resolve_playfield_transform(surface)
		# 씬 드로어 _draw_transformed_playfield_scene 과 같은 축: origin.x − width·rs/2.
		BattleFxRegistry.sync_playfield_mirror(canvas, bool(transform_state.mirrored), float(transform_state.origin.x) - width * absf(float(transform_state.scale.x)) * 0.5)
		var player_screen: Vector2 = transform_state.origin + anchor * Vector2(transform_state.scale)
		var rise_screen: Vector2 = host.to_global(anchor)
		_expect(bool(transform_state.mirrored) == mirrored and player_screen.distance_to(rise_screen) < 0.01 and bool(host.get_debug_status().mirrored) == mirrored and host.scale.x > 0.0, "mirror=%s: the rise host shares the player's playfield transform through its scope (player %s, rise %s)" % [str(mirrored), str(player_screen), str(rise_screen)])
		_expect((battle_only.get_global_transform().x.x < 0.0) == mirrored, "mirror=%s: every battle-scope host receives the same flip" % str(mirrored))
		# Control.get_global_rect() 는 뒤집힌 변환에서 부호가 섞이므로(결정식 음수) 모서리를 직접 변환해 x 범위를 잰다.
		var clip: Control = host.get_node("CurrencyGainRisePlayfieldClip") as Control
		var clip_xform: Transform2D = clip.get_global_transform()
		var corner_a: Vector2 = clip_xform * Vector2.ZERO
		var corner_b: Vector2 = clip_xform * clip.size
		var clip_left: float = minf(corner_a.x, corner_b.x)
		var clip_right: float = maxf(corner_a.x, corner_b.x)
		_expect(absf(clip_left - layout.game_offset.x) < 0.01 and absf(clip_right - (layout.game_offset.x + width * layout.render_scale)) < 0.01, "mirror=%s: the playfield clip still covers exactly the playfield (%.1f..%.1f)" % [str(mirrored), clip_left, clip_right])
	# 반전 플래그는 스테이지3 앨리스에서만 산다(다른 스테이지의 같은 플래그는 무시).
	canvas.current_stage = 1
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, draw_context)
	var stage1_transform: Dictionary = scene._resolve_playfield_transform(surface)
	BattleFxRegistry.sync_playfield_mirror(canvas, bool(stage1_transform.mirrored), 0.0)
	_expect(not bool(stage1_transform.mirrored) and not bool(host.get_debug_status().mirrored) and not bool(host.get_debug_status().layout_mirrored), "negative: the mirror flag outside stage 3 alice flips neither the scene transform nor the scope")
	BattleFxRegistry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


func _fx_host_contract() -> void:
	var canvas := Node2D.new()
	canvas.name = "RiseSealCanvas"
	root.add_child(canvas)
	var registry := Registry.new()
	var rise: Object = Rise.new()
	registry.modules["currency_gain_rise_state"] = rise
	var drawer: Object = EffectsDrawer.new()
	var build_count_before: int = FxHost.get_material_build_count_for_tests()
	# 1) 부트 프리웜이 호스트 노드 그래프를 만든다(첫 획득 프레임에 생성 없음).
	_expect(rise.prewarm_assets_step(), "prewarm_assets_step builds the additive material and flare textures")
	rise.prewarm_runtime_nodes(canvas)
	var host: Node = rise.get_fx_host()
	_expect(host != null and host.is_inside_tree() and BattleFxRegistry.find_host(canvas, FxHost.HOST_NAME) == host, "boot prewarm attaches the host to the canvas through the battle FX registry")
	if host == null:
		return
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.children_built) and bool(status.layer_material_additive) and bool(status.playfield_clip_ok) and bool(status.interpolation_off) and int(status.z_index) == FxHost.Z_INDEX and not bool(status.host_visible), "prewarmed host: clip + additive layer material, z 10, interpolation off, hidden until a pickup (%s)" % str(status))
	_expect(host.get_layer().material == FxHost.peek_material() and FxHost.peek_material() != null and FxHost.peek_material().shader != null, "the layer keeps the shared additive material (not a per-draw swap)")
	# 2) 살아 있는 이벤트: 드로어 동기화가 호스트를 켜고, 레이어가 앞 겹(줄기·잔별·글린트)을 가산 재질로 그린다.
	var anchor := Vector2(400.0, 700.0)
	rise.play("muhon", anchor, Time.get_ticks_msec() - 200)
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2(2.0, -3.0), {})
	status = host.get_debug_status()
	_expect(bool(status.host_visible) and bool(status.layer_has_state) and host.process_mode == Node.PROCESS_MODE_INHERIT, "a live rise activates the host (%s)" % str(status))
	await process_frame
	await process_frame
	status = host.get_debug_status()
	var counts: Dictionary = rise.get_last_draw_counts()
	_expect(int(status.layer_draw_count) >= 1 and int(status.layer_last_drawn) == Rise.STREAKS_PER_EVENT + Rise.SPARKLES_PER_EVENT and int(counts.aura) == 0 and int(counts.streaks) == Rise.STREAKS_PER_EVENT, "the host layer drew every streak and sparkle and no aura (%s, %s)" % [str(status), str(counts)])
	_expect(FxHost.get_material_build_count_for_tests() == build_count_before + (0 if build_count_before > 0 else 1) and host.get_layer().material == FxHost.peek_material(), "the draw path never rebuilds or swaps the material (%d)" % FxHost.get_material_build_count_for_tests())
	# 3) 이벤트가 끝난 프레임: 드로어가 호스트를 내린다(상태 참조도 끊는다). reset 도 즉시 내린다.
	rise.reset()
	_expect(not host.visible and not bool(host.get_debug_status().layer_has_state), "reset hides the host and drops the state reference")
	rise.play("gold", anchor, Time.get_ticks_msec() - int(Rise.EVENT_LIFETIME_SEC * 1000.0) - 50)
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, {})
	_expect(not host.visible, "an expired event leaves the host down")
	rise.play("ember", anchor, Time.get_ticks_msec() - 100)
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, {})
	_expect(host.visible, "a fresh pickup brings the host back")
	# 4) 정리 경계(GRT-062): 전투 종료 tear_down_from_canvas 가 내리고, 다음 획득이 다시 켠다.
	BattleFxRegistry.tear_down_from_canvas(canvas)
	_expect(not host.visible and host.process_mode == Node.PROCESS_MODE_DISABLED, "battle teardown lowers the host")
	drawer.sync_currency_gain_rise_fx(canvas, registry, Vector2.ZERO, {})
	_expect(host.visible and host.process_mode == Node.PROCESS_MODE_INHERIT, "re-activation restores process mode and visibility")
	# 5) 기록기(노드가 아닌 캔버스)는 호스트 없이 같은 앞 겹을 직접 받는다.
	var recorder := RecorderCanvas.new()
	drawer.sync_currency_gain_rise_fx(recorder, registry, Vector2.ZERO, {})
	var recorder_counts: Dictionary = rise.get_last_draw_counts()
	_expect(recorder.primitives > 0 and int(recorder_counts.aura) == 0 and int(recorder_counts.streaks) > 0, "recorder canvases fall back to a direct front-layer draw (%s)" % str(recorder_counts))
	# 6) 미캐시 모듈(획득이 한 번도 없었음)은 아무것도 만들지 않는다(핫패스 콜드 생성 금지).
	var empty_registry := Registry.new()
	drawer.sync_currency_gain_rise_fx(canvas, empty_registry, Vector2.ZERO, {})
	_expect(BattleFxRegistry.find_host(canvas, FxHost.HOST_NAME) == host, "no rise module: the drawer neither creates nor touches hosts")
	rise.reset()
	canvas.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _model_contract() -> void:
	_expect(Rise.color_for("muhon") == Color(0.74, 0.46, 1.0) and Rise.color_for("gold") == Color(1.0, 0.86, 0.36) and Rise.color_for("ember") == Color(0.46, 0.80, 1.0), "colors: 무혼 보라·금화 노랑·불씨 파랑")
	var rise: Object = Rise.new()
	_expect(not rise.has_visible_work(1000) and rise.play("coin", Vector2.ZERO, 1000) == -1, "idle model draws nothing; unknown kinds are refused")
	var slot: int = rise.play("muhon", Vector2(400.0, 700.0), 1000)
	_expect(slot == 0 and rise.has_visible_work(1000) and rise.live_event_count(1000) == 1 and rise.event_kind(0) == "muhon" and rise.event_anchor(0) == Vector2(400.0, 700.0), "play registers one live event at the anchor")
	_expect(rise.has_visible_work(1000 + int(Rise.EVENT_LIFETIME_SEC * 1000.0) - 10) and not rise.has_visible_work(1000 + int(Rise.EVENT_LIFETIME_SEC * 1000.0) + 10), "an event lives for %.2fs" % Rise.EVENT_LIFETIME_SEC)
	for index in range(Rise.MAX_EVENTS + 2):
		rise.play("gold", Vector2(500.0, 700.0), 2000 + index)
	_expect(rise.live_event_count(2100) == Rise.MAX_EVENTS and rise.get_play_count() == Rise.MAX_EVENTS + 3, "the fixed pool overwrites the oldest slot instead of growing")
	rise.reset()
	_expect(not rise.has_visible_work(2100) and rise.live_event_count(2100) == 0, "reset clears every event")
	# 표시 RNG 는 독립·결정적: 같은 순서로 두 번 만들면 같은 기하.
	var a: Object = Rise.new()
	var b: Object = Rise.new()
	a.play("ember", Vector2(300.0, 700.0), 5000)
	b.play("ember", Vector2(300.0, 700.0), 5000)
	var ca := RecorderCanvas.new()
	var cb := RecorderCanvas.new()
	a.draw(ca, Vector2.ZERO, 5400)
	b.draw(cb, Vector2.ZERO, 5400)
	_expect(ca.primitives > 0 and ca.primitives == cb.primitives and is_equal_approx(ca.min_y, cb.min_y), "presentation geometry is seeded and deterministic (%d primitives)" % ca.primitives)


func _draw_contract() -> void:
	var rise: Object = Rise.new()
	var anchor := Vector2(400.0, 700.0)
	rise.play("muhon", anchor, 1000)
	var early := RecorderCanvas.new()
	rise.draw(early, Vector2.ZERO, 1040)
	var early_counts: Dictionary = rise.get_last_draw_counts()
	var mid := RecorderCanvas.new()
	rise.draw(mid, Vector2.ZERO, 1250)
	var mid_counts: Dictionary = rise.get_last_draw_counts()
	# v2: 줄기마다 발광 띠·심·머리 글린트(텍스처) 3장, 잔별 2장, 오오라 3장.
	var expected_quads: int = Rise.STREAKS_PER_EVENT * 3 + Rise.SPARKLES_PER_EVENT * 2 + Rise.AURA_QUADS_PER_EVENT
	_expect(int(mid_counts.streaks) == Rise.STREAKS_PER_EVENT and int(mid_counts.sparkles) == Rise.SPARKLES_PER_EVENT and int(mid_counts.aura) == Rise.AURA_QUADS_PER_EVENT and mid.primitives == expected_quads, "mid-life: every streak, sparkle and aura layer is drawn as draw_primitive quads (%s, %d)" % [mid_counts, mid.primitives])
	_expect(int(early_counts.streaks) < Rise.STREAKS_PER_EVENT and int(early_counts.streaks) > 0, "streaks stagger in over the first %.2fs (%d at 40ms)" % [Rise.STREAK_DELAY_MAX, int(early_counts.streaks)])
	var later := RecorderCanvas.new()
	rise.draw(later, Vector2.ZERO, 1450)
	_expect(mid.min_y < anchor.y - 40.0 and later.min_y < mid.min_y - 30.0, "the streaks keep rising upward from the paddle (0.25s top %.0f, 0.45s top %.0f)" % [mid.min_y, later.min_y])
	var tinted := 0
	for color in mid.colors:
		if color.b > color.r and color.r > color.g and color.a > 0.05:
			tinted += 1
	_expect(tinted >= Rise.STREAKS_PER_EVENT * 2, "streak glow and core tails carry the kind color (purple: %d)" % tinted)
	var late := RecorderCanvas.new()
	rise.draw(late, Vector2.ZERO, 1000 + int(Rise.EVENT_LIFETIME_SEC * 1000.0) + 50)
	_expect(late.primitives == 0, "after the lifetime nothing is drawn")
	var shaken := RecorderCanvas.new()
	rise.draw(shaken, Vector2(0.0, 30.0), 1250)
	_expect(is_equal_approx(shaken.min_y, mid.min_y + 30.0), "shake offset shifts the drawing")


func _aura_and_pace_contract() -> void:
	# 더 빠르게: 수명·상승 속도·지연.
	_expect(Rise.EVENT_LIFETIME_SEC <= 0.65 and Rise.STREAK_RISE_MIN >= 300.0 and Rise.STREAK_RISE_MAX >= 550.0 and Rise.STREAK_DELAY_MAX <= 0.18, "v2 pace: shorter life, faster rise, tighter stagger")
	_expect(Rise.STREAK_WIDTH_MAX > Rise.STREAK_WIDTH_MIN * 2.0 and Rise.STREAKS_PER_EVENT >= 16, "v2 streaks vary in width and there are more of them")
	# 오오라 포락: 빠르게 켜지고 커지며 떠오르다 사라진다.
	var start: Vector3 = Rise.aura_envelope(0.0)
	var peak: Vector3 = Rise.aura_envelope(Rise.AURA_ATTACK_SEC)
	var late: Vector3 = Rise.aura_envelope(Rise.EVENT_LIFETIME_SEC * 0.85)
	var end: Vector3 = Rise.aura_envelope(Rise.EVENT_LIFETIME_SEC)
	_expect(is_zero_approx(start.x) and is_equal_approx(peak.x, 1.0) and late.x < 0.5 and late.x > 0.0 and is_zero_approx(end.x), "aura alpha attacks in %.2fs and fades out by the end (%.2f/%.2f/%.2f/%.2f)" % [Rise.AURA_ATTACK_SEC, start.x, peak.x, late.x, end.x])
	_expect(start.y < late.y and late.y < end.y + 0.001 and start.z > late.z, "aura swells and rises over the life")
	# 텍스처: 프리웜된 글로우로 오오라 3장(바깥·안쪽·발치 고리) + 줄기 머리 글린트. 몸통(패들 위)을 감싸는 크기.
	Flare.prewarm()
	_expect(Flare.peek_glow_texture() != null and Flare.peek_sparkle_texture() != null, "flare textures are prewarmed for the aura and glints")
	var rise: Object = Rise.new()
	var anchor := Vector2(400.0, 700.0)
	rise.play("gold", anchor, 1000)
	var canvas := RecorderCanvas.new()
	rise.draw(canvas, Vector2.ZERO, 1150)
	var counts: Dictionary = rise.get_last_draw_counts()
	_expect(int(counts.aura) == Rise.AURA_QUADS_PER_EVENT and canvas.textured == Rise.AURA_QUADS_PER_EVENT + int(counts.streaks), "aura layers and streak head glints are textured quads (%d textured, %s)" % [canvas.textured, counts])
	if canvas.textured_rects.size() >= 3:
		var outer: Rect2 = canvas.textured_rects[0]
		var ring: Rect2 = canvas.textured_rects[2]
		_expect(outer.size.x >= 130.0 and outer.size.y >= 160.0 and outer.get_center().y < anchor.y - 30.0, "the outer aura wraps the body above the paddle (%s)" % str(outer))
		_expect(ring.size.y < ring.size.x * 0.4 and absf(ring.get_center().y - anchor.y) < 12.0, "the ground ring sits flat at the feet (%s)" % str(ring))
	# 프리웜 전(텍스처 없음)에는 오오라·글린트를 건너뛰고 줄기·잔별만 그린다(드로우 경로에서 굽지 않는다).
	Flare.reset_for_test()
	var bare := RecorderCanvas.new()
	var bare_rise: Object = Rise.new()
	Flare.reset_for_test()
	bare_rise.play("muhon", anchor, 1000)
	bare_rise.draw(bare, Vector2.ZERO, 1150)
	var bare_counts: Dictionary = bare_rise.get_last_draw_counts()
	_expect(int(bare_counts.aura) == 0 and bare.textured == 0 and int(bare_counts.streaks) > 0 and Flare.peek_glow_texture() == null, "without prewarmed textures the draw path never bakes and skips the aura (%s)" % str(bare_counts))
	Flare.prewarm()


func _combat_trigger() -> void:
	# 전투 무혼 획득: 보상 정책이 등록된 표시 모듈에 플레이어 패들 가운데를 넘긴다.
	var registry := Registry.new()
	var rise: Object = Rise.new()
	registry.modules["currency_gain_rise_state"] = rise
	var perk := PerkState.new()
	var context := {"registry": registry, "player_pos": Vector2(300.0, 700.0), "player_paddle_size": Vector2(155.0, 50.0), "selected_character_type": "smasher"}
	var deps := {"runtime_perk_state": perk}
	Policy.collect_starpoint_reward(context, deps)
	_expect(perk.collected == 1 and rise.get_play_count() == 1 and rise.event_kind(0) == "muhon" and rise.event_anchor(0) == Vector2(377.5, 725.0), "combat starpoint pickup plays a purple rise at the paddle centre (%s)" % rise.event_anchor(0))
	# 등록 안 된 레지스트리는 무해.
	var bare := {"registry": Registry.new(), "player_pos": Vector2(300.0, 700.0)}
	Policy.collect_starpoint_reward(bare, deps)
	_expect(perk.collected == 2, "no rise module: the reward still collects")
	# 드로어 패스: 살아 있을 때만 그린다(경로 플레이어 패스와 전투 임팩트 패스가 같은 헬퍼를 쓴다).
	var drawer: Object = EffectsDrawer.new()
	var canvas := RecorderCanvas.new()
	rise.play("gold", Vector2(300.0, 700.0), Time.get_ticks_msec() - 300)
	drawer.draw_currency_gain_rise(canvas, registry, Vector2.ZERO)
	_expect(canvas.primitives > 0, "the effects drawer draws a live rise (300ms in)")
	rise.reset()
	var idle := RecorderCanvas.new()
	drawer.draw_currency_gain_rise(idle, registry, Vector2.ZERO)
	_expect(idle.primitives == 0, "idle: the drawer skips the pass")
	var source: String = FileAccess.get_file_as_string("res://scripts/core/battle_playfield_effects_drawer.gd")
	_expect(source.count("sync_currency_gain_rise_fx(canvas, registry, shake_offset, draw_context)") == 2, "both the impact pass and the ROUTE_AIM player pass sync the rise host")
	# 피드백29-13: 오오라는 "불투명 배경 뒤·플레이어 스프라이트 앞" 슬롯(lingpet_body_draw 훅)에, 줄기·잔별은 캐릭터 앞 패스에.
	var scene_source: String = FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	_expect(scene_source.count("effects_drawer.install_currency_gain_rise_aura_hook(actor_context, registry, shake_offset)") == 2, "both the combat actor pass and the ROUTE_AIM player pass install the aura hook")
	var actors_start := scene_source.find("install_lingpet_draw_hooks(actor_context, lingpet_body_runtime, shake_offset)")
	_expect(actors_start >= 0 and scene_source.find("install_currency_gain_rise_aura_hook(", actors_start) < scene_source.find("effects_drawer.draw_actors(", actors_start), "combat pass: the aura hook is installed after the lingpet hooks and before the actor draw")
	var route_start := scene_source.find("func draw_tower_route_player(")
	_expect(route_start >= 0 and scene_source.find("install_currency_gain_rise_aura_hook(", route_start) < scene_source.find("effects_drawer.draw_tower_route_player(", route_start), "route pass: the aura hook is installed before the player draw")
	var actor_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
	_expect(actor_source.find("(lingpet_body_hook as Callable).call(canvas)") >= 0, "the player actor renderer still invokes the pre-sprite hook")
	rise.play("ember", Vector2(300.0, 700.0), Time.get_ticks_msec() - 200)
	var order: Array[String] = []
	var chained_canvas := RecorderCanvas.new()
	var actor_context := {"lingpet_body_draw": func(_body_canvas: Object) -> void: order.append("lingpet")}
	_expect(drawer.install_currency_gain_rise_aura_hook(actor_context, registry, Vector2.ZERO), "a live rise installs the aura hook")
	var hook: Callable = actor_context["lingpet_body_draw"]
	hook.call(chained_canvas)
	order.append("after")
	_expect(chained_canvas.primitives == Rise.AURA_QUADS_PER_EVENT and chained_canvas.textured == Rise.AURA_QUADS_PER_EVENT and order == ["lingpet", "after"], "the hook draws the aura layers then chains the previous lingpet body hook (%d, %s)" % [chained_canvas.primitives, str(order)])
	var front_only := RecorderCanvas.new()
	drawer.draw_currency_gain_rise(front_only, registry, Vector2.ZERO)
	var front_counts: Dictionary = rise.get_last_draw_counts()
	_expect(front_only.primitives > 0 and front_only.textured == int(front_counts.streaks) and int(front_counts.aura) == 0, "the front pass draws streaks and sparkles without the aura (%s)" % str(front_counts))
	rise.reset()
	var idle_context := {}
	_expect(not drawer.install_currency_gain_rise_aura_hook(idle_context, registry, Vector2.ZERO) and idle_context.is_empty(), "no live rise leaves the actor context untouched")


func _route_trigger_contract() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(source.count("_play_currency_gain_rise(pickup_kind)") == 2 and source.contains("func _play_currency_gain_rise(kind: String)"), "route pickups (gold/muhon and ember) trigger the rise at the player paddle")
	var cleanup: String = FileAccess.get_file_as_string("res://scripts/ball/ball_round_cleanup.gd")
	_expect(cleanup.contains('get_cached_instance("currency_gain_rise_state")'), "serve/reset cleanup clears the rise state")
	var registry := Registry.new()
	var rise: Object = Rise.new()
	registry.modules["currency_gain_rise_state"] = rise
	rise.play("gold", Vector2(100.0, 700.0))
	RoundCleanup.new().reset_for_serve({"registry": registry})
	_expect(not rise.has_visible_work(), "reset_for_serve clears a live rise")


func _registration() -> void:
	_expect(Catalog.MODULES.has("currency_gain_rise_state") and str(Catalog.MODULES["currency_gain_rise_state"].get("path", "")) == "res://scripts/effects/currency_gain_rise_state.gd", "catalog module registered")
	_expect(BootPlan.get_selected_character_runtime_module_keys("smasher").has("currency_gain_rise_state"), "boot warmup creates the module before the first pickup (no lazy init in the pickup path)")
