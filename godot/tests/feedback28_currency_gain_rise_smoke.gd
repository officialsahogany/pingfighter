extends SceneTree

# 피드백28 D2(2026-09-17): 무혼/금화/불씨 획득 순간 플레이어 패들 주변에서 가는 빛줄기가 위로 솟구치고 잔별이 반짝인다
# (참고 영상: 세로 광선 막대 + 4각 반짝임). 무혼 보라·금화 노랑·불씨 파랑. 순수 표시(벽시계·독립 RNG·고정 풀·할당 없음).
# 트리거: 전투 무혼 획득(starpoint_collection_reward_policy), 경로 선택 공 발사 획득(tower_ascent_flow_map_progress).
# 그리기: 전투 임팩트 패스·ROUTE_AIM 플레이어 패스(battle_playfield_effects_drawer). 서브/리셋에서 clear.
# 피드백29-13 v2: 몸을 감싸는 오오라(글로우 텍스처 3겹) + 폭이 제각각인 줄기 16개(머리 글린트) + 더 빠른 상승(수명 0.62초).
const Rise := preload("res://scripts/effects/currency_gain_rise_state.gd")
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
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_currency_gain_rise_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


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
	_expect(source.count("draw_currency_gain_rise(canvas, registry, shake_offset)") == 2, "both the impact pass and the ROUTE_AIM player pass call the rise drawer")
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
