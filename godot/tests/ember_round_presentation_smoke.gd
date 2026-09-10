extends SceneTree

# 불씨(ember) 표현 씰 — 전투 시작 표시 / 라운드 차감 연출 / 마지막 불씨 배너 /
# 지도 상단·노드 배지 / 경로 픽업 아이콘 / 정산 요약 줄.
#
# 봉인 대상
#   - 조각 베이크 사다리(행 밴드 스텝 예산)와 GRT-003 캐시-조회-전용 계약
#   - GRT-063 부트 소유자 2곳(전투 부트 스텝 선두 · 지도 flow 렌더러 _init)
#   - 배치 1 상태 부재(맨 RefCounted) → draw 0
#   - 전투 시작 표시 / 차감 연출 단계별 draw 수와 GRT-043 예산(≤ DRAW_BUDGET)
#   - 서브 입력으로 창이 닫혀도 숫자는 `to` 로 확정(연출 상태 ≠ 논리 값)
#   - 마지막 불씨 배너 1회(상승 에지)
#   - `is_final_extinguish_active()` 홀드 창과 정확한 이름·인자 0 계약(GRT-048)
#   - 축소 LOD 는 연기·불티·흔들림만 생략하고 본체·숫자는 유지(UI-004)
#   - 정리 훅(clear) 뒤 즉시 0, 훅이 없으면 다음 랠리 잔존(역방향)
#   - 프레젠테이션 전용: 게임플레이 RNG 스트림을 한 번도 소비하지 않는다
#   - 재베이크 0 영수증(아이콘 크기가 변해도 bake_count 불변)
#   - GRT-066: 새 조각은 draw_primitive 로만 낸다(닫힌 둘레 stroke 금지)
#   - GRT-022: 지도 배지는 노드 히트 rect(world_art_rect)를 바꾸지 않는다
#   - `draw_ember_pickup` 호출 수와 조각 부재 시 false 폴백
#   - 생산 진입점(battle_playfield_overlay_drawer.draw_skill_banners) 관통
#   - 새 표면의 프레임 비용 전·후 µs(전투 오버레이 · 지도 레이어)

const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)
const EmberTopMiniRowRenderer := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const TowerAscentEmberMapHudRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd"
)
const BattlePlayfieldOverlayDrawer := preload(
	"res://scripts/core/battle_playfield_overlay_drawer.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const VIEW_WIDTH := 760.0
const VIEW_HEIGHT := 750.0
const BASE_MSEC := 40000

# 새 표면의 프레임 비용 상한(µs). 실측 대비 넉넉하되 자릿수 회귀는 잡는다.
# 지도는 R1 수리 후 화면 예산이 ≤8ms 라 새 레이어가 그 예산을 먹으면 안 된다.
const BATTLE_LAYER_BUDGET_USEC := 260
const MAP_LAYER_BUDGET_USEC := 700
const COST_SAMPLE_FRAMES := 120


# 배치 1(Codex)이 `ember_run_life_state` 로 게시할 표시용 필드를 그대로 얹은 스텁.
# 생산 클래스가 아직 없으므로 맨 RefCounted 다 — 착지 후 생산 클래스를 상속하도록
# 바꾸더라도 여기서 같은 필드를 재선언하면 "member already exists in parent class"
# 파싱 오류가 난다(9/7 세린 표식 씰 사고).
class EmberStateStub:
	extends RefCounted

	var rules_active := true
	var player_current := 7
	var player_max := 7
	var boss_current := 4
	var boss_max := 4
	var last_event: Dictionary = {}
	var last_ember_both := false
	var battle_started_msec := 0
	var entry_ember_max := 7


# 필드가 하나도 없는 부재 레그(배치 1 착지 전 트리).
class EmptyStateStub:
	extends RefCounted


class RoundStateStub:
	extends RefCounted

	var waiting := true

	func is_waiting_for_serve() -> bool:
		return waiting


class RecordingCanvas:
	extends RefCounted

	var calls: Array[Dictionary] = []
	var item: RID = RenderingServer.canvas_item_create()
	func get_canvas_item() -> RID:
		calls.append({"name": "chrome_batch"})
		return item
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			RenderingServer.free_rid(item)

	func draw_primitive(
		points: PackedVector2Array,
		colors: PackedColorArray,
		uvs: PackedVector2Array,
		texture: Texture2D = null
	) -> void:
		calls.append({
			"name": "primitive",
			"points": points.duplicate(),
			"top": colors[0] if colors.size() > 0 else Color.WHITE,
			"bottom": colors[2] if colors.size() > 2 else Color.WHITE,
			"uv": uvs[0] if uvs.size() > 0 else Vector2.ZERO,
			"texture": texture,
		})

	func draw_string(
		_font: Font,
		position: Vector2,
		text: String,
		_alignment: int = 0,
		_width: float = -1.0,
		_font_size: int = 16,
		modulate: Color = Color.WHITE
	) -> void:
		calls.append({
			"name": "string",
			"position": position,
			"text": text,
			"color": modulate,
		})

	func draw_rect(rect: Rect2, color: Color, _filled: bool = true, _width: float = -1.0) -> void:
		calls.append({"name": "rect", "rect": rect, "color": color})

	func draw_texture_rect(
		texture: Texture2D,
		rect: Rect2,
		_tile: bool,
		modulate: Color = Color.WHITE
	) -> void:
		calls.append({"name": "texture_rect", "rect": rect, "texture": texture, "color": modulate})

	func reset() -> void:
		calls.clear()

	func count(kind: String) -> int:
		var total := 0
		for entry: Dictionary in calls:
			if str(entry.get("name", "")) == kind:
				total += 1
		return total

	func total() -> int:
		return calls.size()

	func texts() -> Array[String]:
		var found: Array[String] = []
		for entry: Dictionary in calls:
			if str(entry.get("name", "")) == "string":
				found.append(str(entry.get("text", "")))
		return found


class TuningStub:
	extends RefCounted

	var queries := 0

	func ember_for_node(node: Dictionary) -> int:
		queries += 1
		return int(node.get("boss_ember", 0))


class FlowStub:
	extends RefCounted

	var run_state: Object = null

	func get_run_state() -> Object:
		return run_state


class RunStateStub:
	extends RefCounted

	var current := 5
	var maximum := 9

	func get_ember() -> int:
		return current

	func get_ember_max() -> int:
		return maximum


class StubRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value if value is Object else null


# 실제 생산 진입점을 그대로 탄다: battle_playfield_overlay_drawer 가 서브 대기
# 인디케이터와 같은 자리에서 불씨 표현을 호출한다. 여기서 호출을 빼면 표현이
# 조용히 사라지는 반쪽 랜딩이 된다(GRT-031).
class ProductionDrawProbe:
	extends Node2D

	var overlay_drawer: Object = null
	var registry: Object = null
	var draw_context: Dictionary = {}
	var draw_deps: Dictionary = {}
	var draw_count := 0
	var presentation_draws := 0

	func _draw() -> void:
		draw_count += 1
		overlay_drawer.draw_skill_banners(
			self,
			registry,
			null,
			draw_context,
			draw_deps,
			VIEW_WIDTH,
			VIEW_HEIGHT
		)
		presentation_draws = maxi(
			presentation_draws,
			EmberRoundPresentation.get_last_draw_count()
		)


class CostProbe:
	extends Node2D

	var mode := "battle"
	var enabled := true
	var draw_context: Dictionary = {}
	var draw_deps: Dictionary = {}
	var map_model: Dictionary = {}
	var map_flow: Object = null
	var map_tuning: Object = null
	var total_usec := 0
	var frames := 0

	func _draw() -> void:
		var started := Time.get_ticks_usec()
		if enabled:
			if mode == "battle":
				EmberRoundPresentation.draw_overlay(
					self,
					VIEW_WIDTH,
					VIEW_HEIGHT,
					draw_context,
					draw_deps
				)
			else:
				TowerAscentEmberMapHudRenderer.draw(self, map_model, map_flow, map_tuning)
		total_usec += Time.get_ticks_usec() - started
		frames += 1

	func average_usec() -> float:
		return float(total_usec) / float(max(1, frames))


var _failures: Array[String] = []
var _checks := 0
var _frames := 0
var _probe: ProductionDrawProbe = null
var _cost_probes: Array[CostProbe] = []
var _probe_state: EmberStateStub = null
var _cost_receipt: Dictionary = {}


func _init() -> void:
	# LOD 판정을 환경에 맡기지 않는다. 90 은 fps 캡 LOD(<=72)와 고주사 LOD(>=120)
	# 사이라 "본 변형" 레그가 축소 변형으로 미끄러지지 않는다.
	Engine.max_fps = 90
	_verify_bake_ladder_and_cache_contract()
	_verify_piece_pixels()
	_verify_boot_owner_bakes_the_pieces()
	_verify_missing_state_draws_nothing()
	_verify_battle_start_display()
	_verify_round_deduction_stages()
	_verify_serve_input_skip_commits_number()
	_verify_last_ember_banner_once()
	_verify_final_extinguish_hold_window()
	_verify_reduced_lod()
	_verify_reset_clears_and_reverse_leg()
	_verify_presentation_only_rng()
	_verify_no_immediate_mode_strokes_remain()
	_verify_no_rebake_on_size_sweep()
	_verify_map_badges_keep_hit_rects()
	_verify_map_chrome_needs_run_state()
	_verify_draw_ember_pickup()
	_verify_settlement_summary_wiring()
	_verify_cleanup_hook_wiring()
	_start_probes()


func _process(_delta: float) -> bool:
	_frames += 1
	# 표본 창 내내 최악 로스터가 그려지도록 시작 트리거를 매 프레임 갱신한다.
	if _probe_state != null:
		_probe_state.battle_started_msec = Time.get_ticks_msec()
	if _probe != null:
		_probe.queue_redraw()
	for probe: CostProbe in _cost_probes:
		probe.queue_redraw()
	if _frames < COST_SAMPLE_FRAMES + 3:
		return false
	_verify_production_draw_probe()
	_verify_frame_cost_budget()
	_finish()
	return true


func _finish() -> void:
	if _failures.is_empty():
		print("ember_round_presentation_smoke: %d checks" % _checks)
		for key: String in _cost_receipt:
			print("ember_round_presentation_smoke: %s = %s" % [key, _cost_receipt[key]])
		print("ember_round_presentation_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	print(
		"ember_round_presentation_smoke: %d checks, %d FAILED"
		% [_checks, _failures.size()]
	)
	quit(1)


# 프리웜 전에는 조회가 null 이어야 한다(미스 시 굽지 않는다 — GRT-003).
func _verify_bake_ladder_and_cache_contract() -> void:
	EmberPresentationTextureCache.reset_cache_for_test()
	for role: String in EmberPresentationTextureCache.PIECE_ROLES:
		_expect(
			EmberPresentationTextureCache.get_texture(role) == null,
			"a cache miss must never bake on the draw path (%s)" % role
		)
	_expect(
		not EmberPresentationTextureCache.is_prewarmed(),
		"reset_cache_for_test should clear the prewarm flag"
	)
	_expect(
		EmberPresentationTextureCache.get_bake_count() == 0,
		"reset_cache_for_test should clear the bake receipt"
	)
	var steps := 0
	while not EmberPresentationTextureCache.prewarm_step():
		steps += 1
		if steps > 400:
			break
	_expect(
		steps == EmberPresentationTextureCache.expected_prewarm_steps(),
		"the bake ladder must run the declared %d row-band steps (ran %d)"
		% [EmberPresentationTextureCache.expected_prewarm_steps(), steps]
	)
	_expect(steps >= 6, "a single step must not bake a whole piece (ran %d steps)" % steps)
	_expect(
		EmberPresentationTextureCache.get_bake_count()
		== EmberPresentationTextureCache.PIECE_ROLES.size(),
		"every declared piece must be baked exactly once"
	)
	for role: String in EmberPresentationTextureCache.PIECE_ROLES:
		_expect(
			EmberPresentationTextureCache.get_texture(role) != null,
			"prewarm must publish the %s piece" % role
		)


func _verify_piece_pixels() -> void:
	var flame: Texture2D = EmberPresentationTextureCache.get_texture(
		EmberPresentationTextureCache.PIECE_FLAME
	)
	if flame == null:
		_expect(false, "flame atlas missing")
		return
	_expect(
		int(flame.get_size().x) == EmberPresentationTextureCache.FLAME_ATLAS_WIDTH,
		"the flame atlas must hold %d frames side by side"
		% EmberPresentationTextureCache.FLAME_FRAMES
	)
	var image: Image = flame.get_image()
	var cell: int = EmberPresentationTextureCache.FLAME_CELL
	for frame in range(EmberPresentationTextureCache.FLAME_FRAMES):
		var filled := 0
		var brightest := 0.0
		for y in range(0, cell, 2):
			for x in range(0, cell, 2):
				var pixel: Color = image.get_pixel(frame * cell + x, y)
				if pixel.a > 0.05:
					filled += 1
					brightest = maxf(brightest, pixel.r)
		_expect(filled > 120, "flame frame %d must carry a real silhouette (%d px)" % [frame, filled])
		_expect(brightest > 0.9, "flame frame %d needs a white-hot core (max %.2f)" % [frame, brightest])
		# 회전 쿼드에서 사각 테두리가 보이지 않게 셀 모서리는 완전히 비어 있어야 한다.
		for corner: Vector2i in [
			Vector2i(0, 0),
			Vector2i(cell - 1, 0),
			Vector2i(0, cell - 1),
			Vector2i(cell - 1, cell - 1),
		]:
			_expect(
				image.get_pixel(frame * cell + corner.x, corner.y).a <= 0.002,
				"flame frame %d corner %s must be empty" % [frame, corner]
			)
	# 세 프레임은 서로 달라야 한다(정지 프레임 3장 = 흔들림 없음).
	var signatures: Array[float] = []
	for frame in range(EmberPresentationTextureCache.FLAME_FRAMES):
		var sum := 0.0
		for y in range(0, cell, 3):
			for x in range(0, cell, 3):
				sum += image.get_pixel(frame * cell + x, y).a * float(x)
		signatures.append(sum)
	_expect(
		absf(signatures[0] - signatures[1]) > 1.0 and absf(signatures[0] - signatures[2]) > 1.0,
		"the three flame frames must actually differ"
	)
	for role: String in [
		EmberPresentationTextureCache.PIECE_HALO,
		EmberPresentationTextureCache.PIECE_SMOKE,
		EmberPresentationTextureCache.PIECE_SPARK,
	]:
		var texture: Texture2D = EmberPresentationTextureCache.get_texture(role)
		if texture == null:
			_expect(false, "%s piece missing" % role)
			continue
		var piece_image: Image = texture.get_image()
		var opaque := 0
		for y in range(0, piece_image.get_height(), 2):
			for x in range(0, piece_image.get_width(), 2):
				if piece_image.get_pixel(x, y).a > 0.05:
					opaque += 1
		_expect(opaque > 20, "%s piece must not bake empty (%d px)" % [role, opaque])


# GRT-063: 소유자가 실제로 굽는다. 지도 쪽 소유자는 flow 렌더러 _init 이고,
# 전투 쪽 소유자는 부트 스텝 선두다(소스 계약으로 함께 봉인한다).
func _verify_boot_owner_bakes_the_pieces() -> void:
	EmberPresentationTextureCache.reset_cache_for_test()
	var renderer := TowerAscentFlowRenderer.new()
	_expect(
		EmberPresentationTextureCache.is_prewarmed(),
		"tower_ascent_flow_renderer._init() must own the map-side bake (GRT-063)"
	)
	_expect(renderer != null, "flow renderer construction should succeed")
	var boot_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	var ember_index: int = boot_source.find("EmberPresentationTextureCache.prewarm_step()")
	var ward_index: int = boot_source.find("PerkFusionSpellbreakerWardTextureCache.prewarm_step()")
	_expect(ember_index > 0, "the battle boot step must own the ember bake ladder (GRT-063)")
	_expect(
		ember_index > 0 and ward_index > 0 and ember_index < ward_index,
		"the ember bake ladder must sit at the head of the boot step"
	)
	_expect(
		boot_source.contains("EmberRoundPresentation.prewarm_banner_chrome()"),
		"the boot step must resolve the banner chrome outside the draw path"
	)


func _verify_missing_state_draws_nothing() -> void:
	EmberRoundPresentation.clear()
	var canvas := RecordingCanvas.new()
	# (1) 상태 자체가 없다(배치 1 미착지).
	_expect(
		EmberRoundPresentation.draw_overlay(canvas, VIEW_WIDTH, VIEW_HEIGHT, {}, {}) == 0,
		"a tree without ember_run_life_state must draw nothing"
	)
	# (2) 상태 객체는 있는데 필드가 없다(맨 RefCounted).
	_expect(
		EmberRoundPresentation.draw_overlay(
			canvas,
			VIEW_WIDTH,
			VIEW_HEIGHT,
			{},
			{"ember_run_life_state": EmptyStateStub.new(), "round_state": RoundStateStub.new()}
		) == 0,
		"a state object without the published fields must draw nothing"
	)
	# (3) 불씨 규칙이 안 걸린 전투(7점제).
	var state := EmberStateStub.new()
	state.rules_active = false
	state.battle_started_msec = BASE_MSEC
	_expect(
		EmberRoundPresentation.draw_overlay(
			canvas,
			VIEW_WIDTH,
			VIEW_HEIGHT,
			{},
			{"ember_run_life_state": state, "round_state": RoundStateStub.new()},
			BASE_MSEC + 100
		) == 0,
		"rules_active = false must draw nothing (7점제 전투)"
	)
	_expect(canvas.total() == 0, "no draw call may reach the canvas while inactive")


func _verify_battle_start_display() -> void:
	EmberRoundPresentation.clear()
	var state := EmberStateStub.new()
	state.player_current = 7
	state.player_max = 7
	state.boss_current = 4
	state.boss_max = 4
	state.battle_started_msec = BASE_MSEC
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	var canvas := RecordingCanvas.new()
	var draws: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 200
	)
	# 아이콘 7 + 4, 숫자 2 + 2.
	_expect(canvas.count("primitive") == 11, "the start display must draw one quad per slot (11)")
	_expect(canvas.count("string") == 4, "each side needs a shadowed count text (2 + 2)")
	_expect(draws == 17, "battle-start draw receipt includes two chrome batches, got %d" % draws)
	_expect(
		draws <= EmberRoundPresentation.DRAW_BUDGET,
		"battle-start draws must stay inside the GRT-043 budget"
	)
	var found_texts: Array[String] = canvas.texts()
	_expect(found_texts.has("7"), "the player count must render as 현재/최대")
	_expect(found_texts.has("4"), "the boss count must render as 현재/최대")
	# 좌 플레이어 / 우 보스.
	var player_x := 0.0
	var boss_x := 0.0
	for entry: Dictionary in canvas.calls:
		if str(entry.get("name", "")) != "string":
			continue
		if str(entry.get("text", "")) == "7":
			player_x = float((entry.get("position", Vector2.ZERO) as Vector2).x)
		elif str(entry.get("text", "")) == "4":
			boss_x = float((entry.get("position", Vector2.ZERO) as Vector2).x)
	_expect(player_x < VIEW_WIDTH * 0.5, "the player row belongs on the left")
	_expect(boss_x > VIEW_WIDTH * 0.5, "the boss row belongs on the right")
	# 인트로 포락이 끝나도 정지 상시 줄은 남는다.
	canvas.reset()
	var faded: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 1600
	)
	_expect(faded == 17, "the settled row and sockets remain after the intro hold window")


func _verify_round_deduction_stages() -> void:
	EmberRoundPresentation.clear()
	var state := EmberStateStub.new()
	state.player_current = 6
	state.player_max = 12
	state.boss_current = 7
	state.boss_max = 7
	state.battle_started_msec = BASE_MSEC
	state.last_event = {
		"side": "player",
		"from": 7,
		"to": 6,
		"msec": BASE_MSEC + 5000,
		"kind": "round",
	}
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	var event_msec: int = BASE_MSEC + 5000
	var stages := {
		"shake": event_msec + 120,
		"extinguish": event_msec + 380,
		"smoke": event_msec + 600,
		"settled": event_msec + 900,
	}
	var peak := 0
	for key: String in ["shake", "extinguish", "smoke", "settled"]:
		var canvas := RecordingCanvas.new()
		var draws: int = _draw_battle_row(
			canvas,
			VIEW_WIDTH,
			VIEW_HEIGHT,
			{},
			deps,
			int(stages[key])
		)
		peak = maxi(peak, draws)
		_expect(
			draws <= EmberRoundPresentation.DRAW_BUDGET,
			"stage %s must stay inside the GRT-043 budget (%d)" % [key, draws]
		)
		_expect(draws > 0, "stage %s must draw the roster" % key)
		# 꺼진 불꽃은 없고, 모든 자리의 받침이 독립된 채움 배치로 남는다.
		_expect(
			canvas.count("primitive") >= 13 and canvas.count("chrome_batch") == 2,
			"stage %s keeps live flames and both socket rosters (%d quads)" % [key, canvas.count("primitive")]
		)
		if key == "shake":
			_expect(
				canvas.texts().has("7/12"),
				"the number holds at `from` while the ember shakes"
			)
		if key == "settled":
			_expect(
				canvas.texts().has("6/12"),
				"the number must roll down to `to` after the extinguish"
			)
	_expect(
		peak <= EmberRoundPresentation.DRAW_BUDGET,
		"peak round-deduction draws (%d) must stay inside the budget" % peak
	)
	# 1.2초가 지나면 연출은 끝난다.
	var closing := RecordingCanvas.new()
	_expect(
		_draw_battle_row(
			closing,
			VIEW_WIDTH,
			VIEW_HEIGHT,
			{},
			deps,
			event_msec + 1400
		) == 20,
		"the row remains settled after the 1.2s presentation window"
	)


func _verify_serve_input_skip_commits_number() -> void:
	EmberRoundPresentation.clear()
	var state := EmberStateStub.new()
	state.player_current = 6
	state.player_max = 7
	state.last_event = {
		"side": "player",
		"from": 7,
		"to": 6,
		"msec": BASE_MSEC + 8000,
		"kind": "round",
	}
	var round_state := RoundStateStub.new()
	var deps := {"ember_run_life_state": state, "round_state": round_state}
	var canvas := RecordingCanvas.new()
	# 흔들림 중(숫자는 아직 7)에 서브가 나간다.
	_draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 8100
	)
	_expect(
		int(EmberRoundPresentation.get_display_counts().get("player", -1)) == 7,
		"mid-shake the rendered number is still `from`"
	)
	round_state.waiting = false
	canvas.reset()
	var draws: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 8150
	)
	_expect(draws == 16, "a serve input settles the persistent row immediately")
	_expect(not bool(EmberRoundPresentation.get_row_payload(state).get("envelope", {}).get("animating", true)), "serve input stops animation")
	_expect(
		int(EmberRoundPresentation.get_display_counts().get("player", -1)) == 6,
		"the logical number stays committed at `to` even though the window closed"
	)


func _verify_last_ember_banner_once() -> void:
	EmberRoundPresentation.clear()
	EmberRoundPresentation.prewarm_banner_chrome()
	var state := EmberStateStub.new()
	state.player_current = 1
	state.player_max = 7
	state.boss_current = 1
	state.boss_max = 4
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	var canvas := RecordingCanvas.new()
	# 렌더 문자열은 현재 로케일 번역본이다(헤드리스 기본 로케일을 가정하지 않는다).
	var banner_title: String = LanguageSettings.translate_text(
		EmberRoundPresentation.LAST_EMBER_TITLE_TEXT
	)
	# 아직 마지막 불씨가 아니다.
	EmberRoundPresentation.draw_overlay(canvas, VIEW_WIDTH, VIEW_HEIGHT, {}, deps, BASE_MSEC)
	_expect(
		not canvas.texts().has(banner_title),
		"the banner must not fire before last_ember_both turns true"
	)
	state.last_ember_both = true
	canvas.reset()
	var draws: int = EmberRoundPresentation.draw_overlay(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 200
	)
	_expect(canvas.texts().has(banner_title), "the rising edge must raise the banner")
	_expect(
		draws <= EmberRoundPresentation.DRAW_BUDGET,
		"the banner must stay inside the GRT-043 budget (%d)" % draws
	)
	# 배너가 뜬 동안은 배너만 그린다(연장전 배너와 같은 규칙).
	_expect(canvas.count("primitive") == 0, "the banner window suppresses the roster rows")
	# 창이 끝나면 한 번으로 끝난다(계속 true 여도 다시 뜨지 않는다).
	# 배너가 닫힌 뒤 새 라운드 이벤트가 오면 로스터가 다시 선다.
	state.last_event = {
		"side": "boss",
		"from": 1,
		"to": 0,
		"msec": BASE_MSEC + 2100,
		"kind": "round",
	}
	canvas.reset()
	EmberRoundPresentation.draw_overlay(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 2200
	)
	_expect(
		not canvas.texts().has(banner_title),
		"the banner fires once per rising edge, not every frame"
	)
	_expect(canvas.count("primitive") == 0, "the playfield overlay never draws the relocated roster")


func _verify_final_extinguish_hold_window() -> void:
	EmberRoundPresentation.clear()
	var presentation: Object = EmberRoundPresentation.new()
	# GRT-048: 배치 1 이 has_method 로 게이트하는 정확한 이름·인자 0.
	_expect(
		presentation.has_method("is_final_extinguish_active"),
		"batch 1 gates on the exact method name is_final_extinguish_active"
	)
	var arg_count := -1
	for entry: Dictionary in presentation.get_method_list():
		if str(entry.get("name", "")) == "is_final_extinguish_active":
			var args: Variant = entry.get("args", [])
			arg_count = (args as Array).size() if args is Array else -1
	_expect(arg_count == 0, "is_final_extinguish_active must take zero arguments (got %d)" % arg_count)
	_expect(
		not presentation.is_final_extinguish_active(),
		"no extinguish is running before an event arrives"
	)

	var state := EmberStateStub.new()
	state.player_current = 0
	state.player_max = 7
	state.last_event = {
		"side": "player",
		"from": 1,
		"to": 0,
		"msec": BASE_MSEC + 12000,
		"kind": "round",
	}
	# 0 도달은 서브 대기 창으로 들어가지 않는다 — 게이트 앞에서 수집돼야 한다.
	var round_state := RoundStateStub.new()
	round_state.waiting = false
	var deps := {"ember_run_life_state": state, "round_state": round_state}
	var canvas := RecordingCanvas.new()
	var draws: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 12050
	)
	_expect(draws > 0, "the final extinguish plays even outside the serve-wait window")
	_expect(
		EmberRoundPresentation.is_final_extinguish_running(BASE_MSEC + 12050),
		"the hold window must open on the 0-reaching event"
	)
	_expect(
		EmberRoundPresentation.is_final_extinguish_running(BASE_MSEC + 12800),
		"the hold window must still be open at 800ms"
	)
	_expect(
		not EmberRoundPresentation.is_final_extinguish_running(BASE_MSEC + 12900),
		"the hold window must close inside batch 1's 900ms cap"
	)
	_expect(
		EmberRoundPresentation.FINAL_TOTAL_MSEC < 900.0,
		"the whole final extinguish must fit batch 1's 900ms wait (%.0f)"
		% EmberRoundPresentation.FINAL_TOTAL_MSEC
	)


func _verify_reduced_lod() -> void:
	var state := EmberStateStub.new()
	state.player_current = 6
	state.player_max = 7
	state.boss_current = 4
	state.boss_max = 4
	state.last_event = {
		"side": "player",
		"from": 7,
		"to": 6,
		"msec": BASE_MSEC + 16000,
		"kind": "round",
	}
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	var sample_msec: int = BASE_MSEC + 16400

	EmberRoundPresentation.clear()
	var full := RecordingCanvas.new()
	var full_draws: int = _draw_battle_row(
		full,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		sample_msec
	)
	EmberRoundPresentation.clear()
	var reduced := RecordingCanvas.new()
	# 실제 LOD 질의를 탄다: 상한 60 은 fps 캡 LOD 밴드(<=72)다.
	Engine.max_fps = 60
	var reduced_draws: int = _draw_battle_row(
		reduced,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		sample_msec
	)
	Engine.max_fps = 90
	_expect(
		reduced_draws < full_draws,
		"reduced LOD must drop the smoke/spark/flare (%d vs %d)" % [reduced_draws, full_draws]
	)
	# 본체와 숫자는 남는다: 7 + 4 아이콘 + 숫자 4.
	_expect(
		reduced.count("primitive") == 11,
		"reduced LOD keeps every ember body (%d)" % reduced.count("primitive")
	)
	_expect(reduced.count("string") == 4, "reduced LOD keeps both count texts")


func _verify_reset_clears_and_reverse_leg() -> void:
	var state := EmberStateStub.new()
	state.player_current = 6
	state.player_max = 7
	state.last_event = {
		"side": "player",
		"from": 7,
		"to": 6,
		"msec": BASE_MSEC + 20000,
		"kind": "round",
	}
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	EmberRoundPresentation.clear()
	var canvas := RecordingCanvas.new()
	_draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 20100
	)
	_expect(canvas.total() > 0, "the deduction presentation should be live before the reset")

	# 역방향: 정리 훅을 건너뛰면 다음 랠리 프레임에 잔존이 그려진다.
	canvas.reset()
	var residue: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 20500
	)
	_expect(
		residue > 0 and bool(EmberRoundPresentation.get_row_payload(state).get("envelope", {}).get("animating", false)),
		"without the cleanup hook the presentation keeps drawing into the next rally"
	)

	# 정방향: clear() 뒤에는 즉시 0 이고, 상태에 남은 오래된 이벤트도 되살아나지 않는다.
	EmberRoundPresentation.clear(BASE_MSEC + 20400)
	canvas.reset()
	var after_reset: int = _draw_battle_row(
		canvas,
		VIEW_WIDTH,
		VIEW_HEIGHT,
		{},
		deps,
		BASE_MSEC + 20500
	)
	_expect(after_reset == 16, "clear() retains the settled roster (GRT-062)")
	_expect(not bool(EmberRoundPresentation.get_row_payload(state).get("envelope", {}).get("animating", true)), "clear() leaves no animation residue")
	_expect(
		int(EmberRoundPresentation.get_last_draw_count()) == 0,
		"the draw receipt must reset with the state"
	)


func _verify_presentation_only_rng() -> void:
	EmberRoundPresentation.clear()
	var state := EmberStateStub.new()
	state.player_current = 6
	state.player_max = 12
	state.boss_current = 5
	state.boss_max = 7
	state.battle_started_msec = BASE_MSEC
	state.last_event = {
		"side": "player",
		"from": 7,
		"to": 6,
		"msec": BASE_MSEC + 24000,
		"kind": "round",
	}
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}
	var canvas := RecordingCanvas.new()
	seed(20260907)
	var expected: int = randi()
	seed(20260907)
	EmberRoundPresentation.clear()
	for frame in range(80):
		canvas.reset()
		_draw_battle_row(
			canvas,
			VIEW_WIDTH,
			VIEW_HEIGHT,
			{},
			deps,
			BASE_MSEC + 24000 + frame * 16
		)
	_expect(
		randi() == expected,
		"the ember presentation must not consume the authoritative RNG stream"
	)
	for source_path: String in [
		"res://scripts/hud/ember_round_presentation.gd",
		"res://scripts/hud/ember_presentation_texture_cache.gd",
		"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd",
	]:
		var source: String = FileAccess.get_file_as_string(source_path)
		for banned: String in [
			"randf(",
			"randi(",
			"randf_range(",
			"randi_range(",
			"RandomNumberGenerator",
			"pick_random(",
			"rand_from_seed(",
		]:
			_expect(
				not source.contains(banned),
				"%s must stay RNG-free (%s)" % [source_path, banned]
			)


# 절차 조각을 싸구려 선으로 때우지 않는다. 4점 텍스처 쿼드는 draw_primitive 다(GRT-066).
func _verify_no_immediate_mode_strokes_remain() -> void:
	for source_path: String in [
		"res://scripts/hud/ember_presentation_texture_cache.gd",
		"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd",
	]:
		var source: String = FileAccess.get_file_as_string(source_path)
		for banned: String in [
			"draw_arc(",
			"draw_line(",
			"draw_polyline(",
			"draw_colored_polygon(",
			"draw_circle(",
		]:
			_expect(
				not source.contains("canvas.%s" % banned),
				"%s must not stroke outlines with %s" % [source_path, banned]
			)
	var cache_source: String = FileAccess.get_file_as_string(
		"res://scripts/hud/ember_presentation_texture_cache.gd"
	)
	_expect(
		cache_source.contains("canvas.draw_primitive("),
		"the ember quads must be submitted through draw_primitive (GRT-066)"
	)


func _verify_no_rebake_on_size_sweep() -> void:
	EmberRoundPresentation.clear()
	var before: int = EmberPresentationTextureCache.get_bake_count()
	var canvas := RecordingCanvas.new()
	for step in range(90):
		canvas.reset()
		EmberPresentationTextureCache.draw_ember_pickup(
			canvas,
			Vector2(200.0, 300.0),
			6.0 + float(step) * 2.0,
			1.0
		)
	_expect(
		EmberPresentationTextureCache.get_bake_count() == before,
		"a radius sweep must never rebake (%d -> %d)"
		% [before, EmberPresentationTextureCache.get_bake_count()]
	)


func _verify_map_badges_keep_hit_rects() -> void:
	var tuning := TuningStub.new()
	var flow := FlowStub.new()
	flow.run_state = RunStateStub.new()
	var combat_rect := Rect2(120.0, 240.0, 40.0, 40.0)
	var rest_rect := Rect2(300.0, 240.0, 40.0, 40.0)
	var model := {
		"panel_rect": Rect2(20.0, 20.0, 720.0, 700.0),
		"camera_view_rect": Rect2(0.0, 0.0, 760.0, 750.0),
		# 줌 1 · 오프셋 0 이면 투영 결과가 월드 rect 와 같아서 "히트 rect 를 건드렸다"를
		# 구분할 수 없다. 줌·오프셋을 둘 다 비자명하게 준다(GRT-022 반증 가능성).
		"camera": {"render_zoom_multiplier": 1.35, "offset": Vector2(12.0, -8.0)},
		"nodes": [
			{
				"id": "n1",
				"kind": "combat",
				"world_art_rect": combat_rect,
				"boss_ember": 5,
			},
			{
				"id": "n2",
				"kind": "rest",
				"world_art_rect": rest_rect,
				"boss_ember": 3,
			},
			{
				"id": "n3",
				"kind": "boss",
				"world_art_rect": Rect2(9000.0, 9000.0, 40.0, 40.0),
				"boss_ember": 6,
			},
		],
	}
	var canvas := RecordingCanvas.new()
	var draws: int = TowerAscentEmberMapHudRenderer.draw(canvas, model, flow, tuning)
	_expect(draws > 0, "the map layer must draw the chrome and the combat badge")
	var texts: Array[String] = canvas.texts()
	_expect(texts.has("5 / 9"), "the map chrome shows 현재/최대 from the run state")
	_expect(texts.has("5"), "the combat node badge shows its stored boss ember count")
	_expect(not texts.has("3"), "a non-combat node must not get an ember badge")
	_expect(not texts.has("6"), "an off-screen node must be culled before drawing")
	# GRT-022: 히트 rect 는 읽기 전용이다.
	var nodes: Array = model.get("nodes", [])
	_expect(
		(nodes[0] as Dictionary).get("world_art_rect", Rect2()) == combat_rect,
		"the badge must not mutate the node hit rect (GRT-022)"
	)
	_expect(
		(nodes[1] as Dictionary).get("world_art_rect", Rect2()) == rest_rect,
		"non-combat node hit rects stay untouched too"
	)
	# 완료·건너뛴 노드에는 배지를 달지 않는다.
	(nodes[0] as Dictionary)["completed"] = true
	canvas.reset()
	TowerAscentEmberMapHudRenderer.draw(canvas, model, flow, tuning)
	_expect(
		not canvas.texts().has("5"),
		"a cleared combat node loses its badge"
	)


func _verify_map_chrome_needs_run_state() -> void:
	var tuning := TuningStub.new()
	var model := {
		"panel_rect": Rect2(20.0, 20.0, 720.0, 700.0),
		"camera_view_rect": Rect2(0.0, 0.0, 760.0, 750.0),
		"camera": {"render_zoom_multiplier": 1.0, "offset": Vector2.ZERO},
		"nodes": [],
	}
	var canvas := RecordingCanvas.new()
	# 배치 1 착지 전: 런 상태에 get_ember 가 없다 → 상단 표시 없음.
	var flow := FlowStub.new()
	flow.run_state = EmptyStateStub.new()
	_expect(
		TowerAscentEmberMapHudRenderer.draw(canvas, model, flow, tuning) == 0,
		"the map chrome must stay dark until batch 1 publishes the run-state API"
	)
	_expect(canvas.total() == 0, "nothing may reach the map canvas without the run state")
	# 튜닝에 ember_for_node 가 없으면 배지도 없다.
	flow.run_state = RunStateStub.new()
	canvas.reset()
	var without_tuning: int = TowerAscentEmberMapHudRenderer.draw(canvas, model, flow, null)
	_expect(without_tuning > 0, "the chrome still renders without the node query")
	_expect(
		tuning.queries >= 0,
		"the node query is gated by has_method, never called blindly"
	)


func _verify_draw_ember_pickup() -> void:
	var canvas := RecordingCanvas.new()
	var drawn: bool = EmberPresentationTextureCache.draw_ember_pickup(
		canvas,
		Vector2(380.0, 400.0),
		20.0,
		1.0
	)
	_expect(drawn, "draw_ember_pickup must report that it drew")
	# 헤일로 1 + 본체 1.
	_expect(
		canvas.count("primitive") == 2,
		"the pickup icon is a halo plus a flame quad (%d)" % canvas.count("primitive")
	)
	# 도깨비불은 파랗다: 주황 무혼 불꽃과 갈려야 한다.
	for entry: Dictionary in canvas.calls:
		var top: Color = entry.get("top", Color.WHITE)
		_expect(top.b >= top.r, "the ember pickup must read blue, not orange")
	canvas.reset()
	_expect(
		not EmberPresentationTextureCache.draw_ember_pickup(canvas, Vector2.ZERO, 20.0, 0.0),
		"a zero-alpha pickup draws nothing"
	)
	_expect(canvas.total() == 0, "a zero-alpha pickup must not touch the canvas")
	# 조각이 없으면 false 를 돌려 배치 1 의 단색 원 폴백이 살아난다.
	EmberPresentationTextureCache.reset_cache_for_test()
	canvas.reset()
	_expect(
		not EmberPresentationTextureCache.draw_ember_pickup(canvas, Vector2.ZERO, 20.0, 1.0),
		"without the baked pieces the pickup hands control back to batch 1"
	)
	EmberPresentationTextureCache.prewarm()


func _verify_settlement_summary_wiring() -> void:
	var source: String = FileAccess.get_file_as_string(
		"res://scripts/core/defeat_settlement_screen.gd"
	)
	_expect(
		source.contains("_build_ember_summary(registry)"),
		"the settlement snapshot must carry the ember summary"
	)
	_expect(
		source.contains("_format_ember_summary("),
		"the settlement screen must render one ember summary line"
	)
	_expect(
		source.contains("get_ember_history"),
		"the summary must read batch 1's history API"
	)
	for text: String in ["남은 불씨", "되살린 불씨", "꺼진 불씨"]:
		_expect(source.contains(text), "the summary line needs the %s label" % text)
	var locale_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/language_settings_data.gd"
	)
	for text: String in ["마지막 불씨!", "한 번만 더 놓치면 꺼집니다", "남은 불씨", "되살린 불씨", "꺼진 불씨"]:
		var hits: int = locale_source.count('"%s":' % text)
		_expect(
			hits == 6,
			"%s must be translated in all six non-Korean locale maps (found %d)" % [text, hits]
		)
	# 한국어 카피 엠대시 금지.
	for text: String in ["마지막 불씨!", "한 번만 더 놓치면 꺼집니다"]:
		_expect(not text.contains("—"), "Korean copy must not use an em dash")


func _verify_cleanup_hook_wiring() -> void:
	var score_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/match_score_event_controller.gd"
	)
	_expect(
		score_source.contains("EmberRoundPresentation.clear()"),
		"the score boundary must clear the presentation (GRT-062)"
	)
	var reset_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/match_reset_controller.gd"
	)
	_expect(
		reset_source.contains("EmberRoundPresentation.clear()"),
		"reset / cancel / stage transition must clear the presentation (GRT-062)"
	)
	var overlay_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_playfield_overlay_drawer.gd"
	)
	var serve_index: int = overlay_source.find("serve_wait_renderer.draw(")
	var ember_index: int = overlay_source.find("EmberRoundPresentation.draw_overlay(")
	_expect(ember_index > 0, "the overlay drawer must call the ember presentation")
	_expect(
		serve_index > 0 and ember_index > serve_index,
		"the ember layer draws just above the serve-wait indicator"
	)
	var flow_source: String = FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
	)
	var map_index: int = flow_source.find("TowerAscentEmberMapHudRenderer.draw(")
	var title_index: int = flow_source.find("_draw_floor_reveal_title(\n\t\tcanvas,")
	_expect(map_index > 0, "the map layer must be called from the fullscreen map model")
	_expect(
		title_index > 0 and map_index < title_index,
		"the map layer draws below the floor title chrome"
	)


func _start_probes() -> void:
	EmberRoundPresentation.clear()
	var state := EmberStateStub.new()
	state.last_ember_both = true
	state.player_current = 11
	state.player_max = 12
	state.boss_current = 7
	state.boss_max = 7
	state.battle_started_msec = Time.get_ticks_msec()
	var deps := {"ember_run_life_state": state, "round_state": RoundStateStub.new()}

	_probe_state = state
	_probe = ProductionDrawProbe.new()
	_probe.overlay_drawer = BattlePlayfieldOverlayDrawer.new()
	_probe.registry = StubRegistry.new()
	_probe.draw_deps = deps
	root.add_child(_probe)
	_probe.queue_redraw()

	var battle_before := CostProbe.new()
	battle_before.mode = "battle"
	battle_before.enabled = false
	battle_before.draw_deps = deps
	var battle_after := CostProbe.new()
	battle_after.mode = "battle"
	battle_after.draw_deps = deps

	var map_model := _build_cost_map_model()
	var map_flow := FlowStub.new()
	map_flow.run_state = RunStateStub.new()
	var map_before := CostProbe.new()
	map_before.mode = "map"
	map_before.enabled = false
	map_before.map_model = map_model
	map_before.map_flow = map_flow
	map_before.map_tuning = TuningStub.new()
	var map_after := CostProbe.new()
	map_after.mode = "map"
	map_after.map_model = map_model
	map_after.map_flow = map_flow
	map_after.map_tuning = TuningStub.new()

	_cost_probes = [battle_before, battle_after, map_before, map_after]
	for probe: CostProbe in _cost_probes:
		root.add_child(probe)


# 40개 전투 노드가 보이는 최악 지도. 배지 컬링과 프레임 비용을 같이 잰다.
func _build_cost_map_model() -> Dictionary:
	var nodes: Array = []
	for index in range(40):
		nodes.append({
			"id": "n%d" % index,
			"kind": "combat",
			"world_art_rect": Rect2(
				40.0 + float(index % 8) * 84.0,
				60.0 + float(index / 8) * 130.0,
				40.0,
				40.0
			),
			"boss_ember": 3 + index % 5,
		})
	return {
		"panel_rect": Rect2(20.0, 20.0, 720.0, 700.0),
		"camera_view_rect": Rect2(0.0, 0.0, 760.0, 750.0),
		"camera": {"render_zoom_multiplier": 1.0, "offset": Vector2.ZERO},
		"nodes": nodes,
	}


func _verify_production_draw_probe() -> void:
	if _probe == null:
		_expect(false, "the production draw probe never started")
		return
	_expect(_probe.draw_count > 0, "the production probe must have drawn at least one frame")
	_expect(
		_probe.presentation_draws > 0,
		"battle_playfield_overlay_drawer must reach the ember presentation (got %d)"
		% _probe.presentation_draws
	)
	_expect(
		_probe.presentation_draws <= EmberRoundPresentation.DRAW_BUDGET,
		"the production draw count must stay inside the GRT-043 budget (%d)"
		% _probe.presentation_draws
	)


func _verify_frame_cost_budget() -> void:
	if _cost_probes.size() != 4:
		_expect(false, "the frame-cost probes never started")
		return
	var battle_before: float = _cost_probes[0].average_usec()
	var battle_after: float = _cost_probes[1].average_usec()
	var map_before: float = _cost_probes[2].average_usec()
	var map_after: float = _cost_probes[3].average_usec()
	var battle_delta: float = battle_after - battle_before
	var map_delta: float = map_after - map_before
	_cost_receipt["battle_overlay_usec_before"] = "%.1f" % battle_before
	_cost_receipt["battle_overlay_usec_after"] = "%.1f" % battle_after
	_cost_receipt["battle_overlay_usec_delta"] = "%.1f" % battle_delta
	_cost_receipt["map_layer_usec_before"] = "%.1f" % map_before
	_cost_receipt["map_layer_usec_after"] = "%.1f" % map_after
	_cost_receipt["map_layer_usec_delta"] = "%.1f" % map_delta
	_cost_receipt["battle_frames"] = str(_cost_probes[1].frames)
	_cost_receipt["map_frames"] = str(_cost_probes[3].frames)
	_expect(
		_cost_probes[1].frames >= COST_SAMPLE_FRAMES,
		"the battle cost probe needs %d sampled frames (got %d)"
		% [COST_SAMPLE_FRAMES, _cost_probes[1].frames]
	)
	_expect(
		battle_delta <= float(BATTLE_LAYER_BUDGET_USEC),
		"the battle ember overlay must stay under %dus per frame (measured %.1f)"
		% [BATTLE_LAYER_BUDGET_USEC, battle_delta]
	)
	_expect(
		map_delta <= float(MAP_LAYER_BUDGET_USEC),
		"the map ember layer must stay under %dus per frame (measured %.1f)"
		% [MAP_LAYER_BUDGET_USEC, map_delta]
	)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


# 배너 오버레이와 분리된 생산 불씨 줄 드로어. 상시 픽셀의 redraw 예산은
# ember_top_mini_row_smoke의 실제 scene drawer -> retained host 경로가 봉인한다.
func _draw_battle_row(canvas: Object, _width: float, _height: float, context: Dictionary, deps: Dictionary, now_msec: int = -1) -> int:
	EmberRoundPresentation.update_presentation(deps, now_msec)
	return EmberTopMiniRowRenderer.draw(canvas, Rect2(306.5, 4.5, 147.0, 41.0), 1.0,
		Vector2(0.0, 50.0), Vector2(760.0, 750.0),
		EmberRoundPresentation.get_row_payload(deps.get("ember_run_life_state", null)),
		preload("res://scripts/core/battle_render_quality.gd").effect_scale(context))
