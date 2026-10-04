extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 득점의 손맛 실험(B1·B2·B4) 실창 Vulkan 증거 (Claude FX 레인, 2026-09-29).
#
# 실제 1층 전투(달지, 불씨 탑 HUD, 풀블리드 1334 전장)를 부트 프리웜까지 띄운 뒤, 생산 드로어가 레지스트리의
# scoring_feel_runtime 을 peek 해 그리는 화면을 찍는다. 헤드리스 스모크는 "명령이 나갔다"까지만 증명한다.
#   sf_gauge70  : 흔들림 70% — 보스 발밑 금빛 띠가 기준 화면보다 밝다(빛 픽셀), 금빛으로 기운다. 띠는 보스 몸과
#                 겹치지 않는다(1차 캡처에서 히트박스 바로 아래 = 달지 눈 높이였던 것을 발밑으로 옮김).
#   sf_pending  : 가득 참·무너짐 대기 — 띠 전체가 핀다(70% 보다 넓다).
#   sf_dizzy    : 무너짐 — 실제 status_effect_state 스턴이 걸려 달지 스턴 시트(헬렐레)·별·금빛 터짐이 그려진다.
#   sf_decisive : 결정타 — 골라인 교차점 빛무리와 "결정타!" 문구.
#   sf_sweet    : 정타 섬광 — 플레이어 패들 접점.
#   sf_cleared  : 반증 — 런타임·상태를 지우면 게이지 영역 변화 화소가 사실상 0(배경만 찍고 GREEN 이 아니다).
#   sf_telegraph: B6 적중 예고 — 보스 머리 옆(공이 닿을 쪽)에 카드 레일과 같은 주홍 표식이 빛으로 뜬다.
#   sf_telegraph_off: 반증 — 무장을 풀면 같은 자리에 밝아진 화소가 남지 않는다.
#   sf_next_charging: B7 보스 다음 스킬 게이지 — 실제 달지 카드 레일(팽이치기 58%)을 읽어 보스 왼쪽에 엠블럼(놋쇠 판 +
#                 팽이치기 문양)과 그 고리에 매달린 먹빛 캡슐이 그려진다(공 아래 층, 생산 드로어 경로). 엠블럼은 전투
#                 진입 로딩(공통 11단계)이 준비한 것이다.
#   sf_next_ready: 상모돌리기 준비 — 문양이 바뀌어 밝아지고 카드 색 빛무리·주홍 타격 표식이 붙는다.
#   sf_next_ready_nomark: 반사실 — 같은 프레임에서 타격 표식만 끄면 판 오른쪽 위의 주홍이 빠진다(표식 판정의 기준).
#   sf_next_fire : 상모돌리기 시전 — 그 문양이 카드 색 빛으로 터지며 커지고, 팽이치기 엠블럼이 다음으로 떠오른다.
#   sf_next_off : 반증 — 기능을 끄면 게이지 자리가 기준 화면으로 돌아간다.

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const Presentation := preload("res://scripts/effects/scoring_feel_presentation.gd")
const Stagger := preload("res://scripts/status/boss_stagger_state.gd")
const TelegraphPresentation := preload("res://scripts/effects/boss_hit_telegraph_presentation.gd")
const NextSkillPresentation := preload("res://scripts/effects/boss_next_skill_presentation.gd")
const EmblemCatalog := preload("res://scripts/stages/common/boss_skill_emblem_catalog.gd")

const CHANGE_DELTA := 0.10
const QA_DELTA := 1.0 / 60.0


func _init() -> void:
	# 부트 7단계가 실험 모듈을 프리웜하도록 부트보다 먼저 켠다(스모크 실행이라 플래그 파일은 무시된다).
	Experiment.debug_set_features(["stagger", "score_beat", "sweet_spot", "momentum", "hit_telegraph", "boss_next_skill"])
	super()


func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "rally" or _stage != 1:
		return image
	await _run_scoring_feel_qa(image)
	return image


func _run_scoring_feel_qa(idle: Image) -> void:
	var runtime: Object = _module("scoring_feel_runtime")
	var status: Object = _module("status_effect_state")
	_expect(runtime != null, "boot created the scoring-feel runtime while the experiment is on")
	_expect(status != null, "production status effect state exists")
	if runtime == null or status == null or idle == null:
		return
	var width := Policy.get_width(_main)
	var canvas_size: Vector2 = root.get_visible_rect().size
	var layout: Dictionary = Layout.new().build_game_layout(canvas_size, width, 750.0)
	var scale := float(layout.render_scale)
	var offset: Vector2 = layout.game_offset
	var to_fb: Transform2D = root.get_final_transform()
	var boss_pos: Vector2 = _main.get("boss_pos")
	var boss_size := Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height")))
	var gauge_field: Rect2 = Presentation.gauge_rect(boss_pos, boss_size)
	# 판정 영역은 옆·아래로만 넓힌다. 위로 넓히면 보스 신발(대기 애니메이션)이 가장자리에 들어와 반증이 흔들린다
	# (9/29 4K 실측: 잔여 80px 전부 영역 맨 윗줄 3px, 달지 발끝).
	var gauge_fb := _field_rect_fb(to_fb, offset, scale, Rect2(gauge_field.position - Vector2(6.0, 0.0), gauge_field.size + Vector2(12.0, 6.0)))
	var boss_fb := _field_rect_fb(to_fb, offset, scale, Rect2(boss_pos - Vector2(70.0, 70.0), boss_size + Vector2(140.0, 150.0)))

	# A. 70%.
	runtime.reset()
	status.reset_round()
	runtime.stagger.charge(Stagger.KIND_EDGE_HIT, 70.0, 0)
	_tick_presentation(runtime, 16, true)
	var gauge70 := await _capture("sf_gauge70")
	var gauge70_lit := _count_changed(idle, gauge70, gauge_fb)
	var gauge70_gold := _count_brighter(idle, gauge70, gauge_fb, 0.08)
	var gauge_warm := _warm_bias(idle, gauge70, gauge_fb)
	_expect(gauge70_lit > 600, "the 70%% gauge draws its band under the boss's feet (%d px)" % gauge70_lit)
	_expect(gauge70_gold > 150, "the filled part is light, not only ink (%d brighter px)" % gauge70_gold)
	_expect(gauge_warm > 0.02, "the fill light leans gold (warm bias %.3f)" % gauge_warm)

	# B. 가득 참·무너짐 대기.
	runtime.stagger.charge(Stagger.KIND_EDGE_HIT, 40.0, 0)
	_expect(runtime.stagger.is_pending_break(), "fixture: the gauge is full and pending")
	_tick_presentation(runtime, 4, true)
	var pending := await _capture("sf_pending")
	var pending_lit := _count_brighter(idle, pending, gauge_fb, 0.08)
	_expect(pending_lit > gauge70_gold, "a full, pending gauge carries more gold light than 70%% (%d vs %d px)" % [pending_lit, gauge70_gold])

	# C. 무너짐(헬렐레): 생산 상태 체계로 스턴을 걸고, 드로우 문맥이 스턴 포즈를 고르게 한다.
	# 채운 공에서는 무너지지 않는다 — 대기를 연 플레이어의 다음 타구(가운데)를 먼저 친다.
	runtime.stagger.note_player_paddle_hit(0.0, boss_pos.x + boss_size.x * 0.5, false, 0)
	var started: bool = runtime.stagger.update(QA_DELTA, -8.0, true, status, 0)
	_expect(started, "the pending break starts toward the boss")
	_expect(bool(status.get_actor_draw_context().get("active_item_boss_stun_active", false)), "the production actor context carries the stun")
	runtime.presentation.trigger_break(boss_pos + boss_size * 0.5)
	_tick_presentation(runtime, 3, false)
	var dizzy := await _capture("sf_dizzy")
	var dizzy_boss := _count_changed(idle, dizzy, boss_fb)
	_expect(dizzy_boss > 400, "the dizzy boss (stun sheet, stars, burst) changes the boss region (%d px)" % dizzy_boss)
	_tick_presentation(runtime, 40, false)
	var dizzy_late := await _frame_after(320, "sf_dizzy_late")
	_expect(_count_changed(idle, dizzy_late, boss_fb) > 200, "the stun pose persists after the burst fades")

	# D. 결정타.
	var breach_x := width * 0.62
	runtime.presentation.trigger_decisive(Vector2(breach_x, -3.0), width)
	_tick_presentation(runtime, 6, false)
	var decisive := await _capture("sf_decisive")
	var top_fb := _field_rect_fb(to_fb, offset, scale, Rect2(Vector2(breach_x - 190.0, 0.0), Vector2(380.0, 230.0)))
	var decisive_lit := _count_changed(idle, decisive, top_fb)
	_expect(decisive_lit > 1500, "the decisive bloom and text light the top of the field (%d px)" % decisive_lit)

	# E. 정타 섬광.
	runtime.reset()
	status.reset_round()
	var player_pos: Vector2 = _main.get("player_pos")
	var paddle_w := float(_main.get("player_paddle_width"))
	var contact := player_pos + Vector2(paddle_w * 0.5, 0.0)
	runtime.presentation.trigger_sweet_spot(contact)
	_tick_presentation(runtime, 2, false)
	var sweet := await _capture("sf_sweet")
	var sweet_fb := _field_rect_fb(to_fb, offset, scale, Rect2(contact - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
	var sweet_lit := _count_changed(idle, sweet, sweet_fb)
	_expect(sweet_lit > 150, "the sweet-spot flash lights the contact point (%d px)" % sweet_lit)

	# F. 반증: 지우면 게이지 자리 변화가 없다.
	runtime.reset()
	status.reset_round()
	var cleared := await _capture("sf_cleared")
	var cleared_lit := _count_changed(idle, cleared, gauge_fb)
	# 보스 발·그림자 애니메이션이 띠 가장자리에 남기는 잔여 변화만 허용한다(영역의 0.2%, 1080p 에서 약 12px).
	var cleared_budget: int = maxi(12, int(gauge_fb.get_area() * 0.002))
	_expect(cleared_lit <= cleared_budget, "negative control: a cleared runtime leaves the gauge band untouched (%d px, budget %d)" % [cleared_lit, cleared_budget])

	# G. B6 적중 예고. 판정 경로(카드 소유자 → 무장)는 boss_hit_telegraph_smoke 가 봉인한다. 여기서는 실제 드로어가
	# 보스 곁에 그리는 빛만 본다. 실제 게임 틱이 표식을 곧바로 끄지 않게 이 구간 동안 판정 기능만 뺀다.
	Experiment.debug_set_features(["stagger", "score_beat", "sweet_spot", "momentum"])
	runtime.telegraph_presentation.set_armed(true, 0.9, 1.0)
	_tick_telegraph(runtime, 10)
	var telegraph := await _capture("sf_telegraph")
	var mark_center: Vector2 = TelegraphPresentation.mark_center(boss_pos, boss_size, 1.0, width)
	# 보스 머리(대기 숨쉬기)를 빼고 표식의 바깥쪽 절반과 빛무리만 본다. 머리를 넣으면 반증이 애니메이션을 센다.
	var mark_field := Rect2(mark_center + Vector2(-6.0, -52.0), Vector2(66.0, 76.0))
	var mark_fb := _field_rect_fb(to_fb, offset, scale, mark_field)
	var telegraph_lit := _count_brighter(idle, telegraph, mark_fb, 0.08)
	var telegraph_warm := _warm_bias(idle, telegraph, mark_fb)
	_expect(telegraph_lit > 150, "the telegraph mark lights beside the boss head (%d brighter px)" % telegraph_lit)
	_expect(telegraph_warm > 0.05, "the mark reads cinnabar, not white (warm bias %.3f)" % telegraph_warm)
	runtime.telegraph_presentation.set_armed(false)
	_tick_telegraph(runtime, 30)
	var telegraph_off := await _capture("sf_telegraph_off")
	var telegraph_off_lit := _count_brighter(idle, telegraph_off, mark_fb, 0.08)
	var telegraph_budget: int = maxi(12, int(mark_fb.get_area() * 0.005))
	_expect(telegraph_off_lit <= telegraph_budget, "negative control: a disarmed telegraph leaves no light beside the boss (%d px, budget %d)" % [telegraph_off_lit, telegraph_budget])

	var next_skill: Dictionary = await _run_next_skill_qa(idle, runtime, status, to_fb, offset, scale, width, boss_pos, boss_size)

	print("SCORING_FEEL_QA view=", _view, " gauge70=", gauge70_lit, " warm=", snappedf(gauge_warm, 0.001),
		" pending=", pending_lit, " dizzy_boss=", dizzy_boss, " decisive=", decisive_lit,
		" sweet=", sweet_lit, " cleared=", cleared_lit, " telegraph=", telegraph_lit,
		" telegraph_warm=", snappedf(telegraph_warm, 0.001), " telegraph_off=", telegraph_off_lit, " gauge_fb=", gauge_fb,
		" next_skill=", next_skill)
	Experiment.debug_clear_override()


# H. B7 보스 다음 스킬 게이지. 이 QA 는 전투 물리를 멈춰 두므로 실험 런타임 틱을 손으로 돌린다(실제 레지스트리의 달지
# 카드 소유자·레일 렌더러를 읽는다). 그리기는 생산 경로(층 드로어 → 효과 드로어 → draw_under_ball) 그대로다.
func _run_next_skill_qa(idle: Image, runtime: Object, status: Object, to_fb: Transform2D, offset: Vector2, scale: float, width: float, boss_pos: Vector2, boss_size: Vector2) -> Dictionary:
	Experiment.debug_set_features(["boss_next_skill"])
	runtime.reset()
	status.reset_round()
	var dalji: Object = _module("stage1_dalji_boss_skill_cooldown_state")
	_expect(dalji != null, "the production dalji card owner exists")
	if dalji == null:
		return {}
	dalji.reset()
	dalji.skill_runtime["spinning_top"]["timer"] = 560.0
	var registry: Object = _main.get("gameplay_modules")
	var context := {
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"ai_mode": "champion",
		"width": width,
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(width * 0.5, 500.0),
		"ball_vel": Vector2(0.0, 6.0),
		"ball_size": 10.0,
		"boss_pos": boss_pos,
		"boss_paddle_width": boss_size.x,
		"boss_hitbox_height": boss_size.y,
		"boss_paddle_size": boss_size,
		"registry": registry,
	}
	await _tick_runtime(runtime, context, 30)
	var gauge_state: Dictionary = runtime.next_skill_presentation.get_debug_state()
	_expect(str(gauge_state.get("card_id", "")) == "spinning_top", "the gauge reads the production rail: 팽이치기 next (got %s)" % gauge_state.get("card_id", ""))
	_expect(EmblemCatalog.peek_plate() != null and EmblemCatalog.peek_emblem("spinning_top") != null and EmblemCatalog.peek_emblem("whip") != null, "battle-entry loading prepared the stage 1 emblems (%s)" % EmblemCatalog.get_prewarm_debug_snapshot())
	_expect(bool(gauge_state.get("plate_ready", false)) and bool(gauge_state.get("symbol_ready", false)), "the gauge holds the loaded plate and symbol (%s)" % gauge_state)
	var side: float = float(gauge_state.get("side", -1.0))
	var center: Vector2 = NextSkillPresentation.emblem_center(boss_pos, boss_size, side, width)
	var plate: Rect2 = NextSkillPresentation.plate_rect(center)
	var bounds: Rect2 = NextSkillPresentation.gauge_bounds(boss_pos, boss_size, side, width).grow(8.0)
	var gauge_fb := _field_rect_fb(to_fb, offset, scale, bounds)
	var window_fb := _field_rect_fb(to_fb, offset, scale, NextSkillPresentation.inner_window(plate))
	var charging := await _capture("sf_next_charging")
	var charging_changed := _count_changed(idle, charging, gauge_fb)
	var charging_detail := _luma_spread(charging, window_fb)
	_expect(charging_changed > 400, "the gauge draws beside the boss (%d px)" % charging_changed)
	_expect(charging_detail > 0.05, "the plate window carries the symbol, not a flat fill (luma spread %.3f)" % charging_detail)

	dalji.reset_slot_cooldown("whip")
	await _tick_runtime(runtime, context, 30)
	gauge_state = runtime.next_skill_presentation.get_debug_state()
	_expect(str(gauge_state.get("card_id", "")) == "whip" and bool(gauge_state.get("ready", false)), "a ready 상모돌리기 takes the gauge (%s)" % gauge_state.get("card_id", ""))
	var ready := await _capture("sf_next_ready")
	var ready_brighter := _count_brighter(charging, ready, gauge_fb, 0.06)
	var mark_center: Vector2 = NextSkillPresentation.plate_point(plate, NextSkillPresentation.HIT_MARK_PX)
	var mark_fb := _field_rect_fb(to_fb, offset, scale, Rect2(mark_center - Vector2(8.0, 8.0), Vector2(16.0, 16.0)))
	var ready_detail := _luma_spread(ready, window_fb)
	var symbol_swap := _count_changed(charging, ready, window_fb)
	_expect(ready_brighter > 120, "ready lights the emblem and its halo (%d brighter px)" % ready_brighter)
	_expect(ready_detail > 0.05, "the ready card shows its own symbol (luma spread %.3f)" % ready_detail)
	_expect(symbol_swap > int(window_fb.get_area() * 0.25), "a different card shows a different symbol (%d of %d px changed)" % [symbol_swap, int(window_fb.get_area())])
	# 표식 판정은 같은 프레임의 반사실과 비교한다. 놋쇠 테·카드 색 빛무리도 따뜻한 색이라 기준 화면 대비로는 표식이
	# 없어도 통과할 수 있다. 이 QA 는 런타임 틱을 손으로만 돌리므로 두 캡처 사이 시계·맥박이 같다.
	var presentation: Object = runtime.next_skill_presentation
	presentation.set("_hit_trigger", false)
	_expect(not bool(presentation.get_debug_state().get("hit_trigger", true)), "fixture: the mark is off for the counterfactual frame")
	var no_mark := await _capture("sf_next_ready_nomark")
	presentation.set("_hit_trigger", true)
	var mark_red := _red_bias(no_mark, ready, mark_fb)
	var mark_px := _count_redder(no_mark, ready, mark_fb, 0.15)
	var mark_rest := _count_changed(no_mark, ready, window_fb)
	# 표식 별은 표식 상자(16x16)의 약 9% 다(10/04 1080p 실측 43/462 px). 그 절반 미만이면 표식이 빠진 것으로 본다.
	_expect(mark_px >= int(mark_fb.get_area() * 0.04), "the boss-hit mark adds cinnabar on the top-right scroll (%d px of %d, red bias %.3f)" % [mark_px, int(mark_fb.get_area()), mark_red])
	_expect(mark_rest <= maxi(12, int(window_fb.get_area() * 0.01)), "and nothing else in the emblem changes with it (%d px in the window)" % mark_rest)

	# 시전: 생산 소비(consume_on_hit)로 상모돌리기를 쓰면 그 카드가 터지고 팽이치기가 다음 카드로 온다.
	_expect(bool(dalji.consume_on_hit("whip", {}, {})), "fixture: the boss contact casts the whip")
	await _tick_runtime(runtime, context, 6)
	gauge_state = runtime.next_skill_presentation.get_debug_state()
	_expect(int(gauge_state.get("fire_count", 0)) == 1 and str(gauge_state.get("card_id", "")) == "spinning_top", "the cast bursts and hands over to 팽이치기 (%s)" % gauge_state)
	var fire := await _capture("sf_next_fire")
	var fire_lit := _count_brighter(idle, fire, _field_rect_fb(to_fb, offset, scale, bounds.grow(24.0)), 0.08)
	_expect(fire_lit > 300, "the cast burst lights around the card (%d brighter px)" % fire_lit)

	Experiment.debug_set_features(["stagger"])
	await _tick_runtime(runtime, context, 40)
	var off := await _capture("sf_next_off")
	var off_changed := _count_changed(idle, off, gauge_fb)
	var off_budget: int = maxi(12, int(gauge_fb.get_area() * 0.004))
	_expect(off_changed <= off_budget, "negative control: switched off, the gauge region returns to the idle frame (%d px, budget %d)" % [off_changed, off_budget])
	runtime.reset()
	return {
		"charging": charging_changed,
		"charging_detail": snappedf(charging_detail, 0.001),
		"ready_detail": snappedf(ready_detail, 0.001),
		"symbol_swap": symbol_swap,
		"ready_brighter": ready_brighter,
		"fire_lit": fire_lit,
		"mark_red": snappedf(mark_red, 0.001),
		"mark_px": mark_px,
		"mark_rest": mark_rest,
		"off": off_changed,
		"gauge_fb": gauge_fb,
		"window_fb": window_fb,
	}


func _tick_runtime(runtime: Object, context: Dictionary, frames: int) -> void:
	for _frame in range(frames):
		runtime.update(QA_DELTA, context, {}, false)
		_main.queue_redraw()
		await process_frame


# 판 창이 문양인지(결이 있다) 납작한 빛 채움인지(고르다) 가른다: 밝기 표준편차.
func _luma_spread(image: Image, rect: Rect2) -> float:
	if image == null:
		return 0.0
	var width: int = image.get_width()
	var height: int = image.get_height()
	var total := 0.0
	var total_sq := 0.0
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			var luma: float = image.get_pixel(x, y).get_luminance()
			total += luma
			total_sq += luma * luma
			count += 1
	if count == 0:
		return 0.0
	var mean: float = total / float(count)
	return sqrt(maxf(0.0, total_sq / float(count) - mean * mean))


func _tick_presentation(runtime: Object, frames: int, gauge_wanted: bool) -> void:
	for _frame in range(frames):
		runtime.presentation.update(QA_DELTA, null, gauge_wanted)


func _tick_telegraph(runtime: Object, frames: int) -> void:
	for _frame in range(frames):
		runtime.telegraph_presentation.update(QA_DELTA)


func _frame_after(msec: int, label: String) -> Image:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		_main.queue_redraw()
		await process_frame
	return await _capture(label)


func _field_rect_fb(to_fb: Transform2D, offset: Vector2, scale: float, rect: Rect2) -> Rect2:
	var top_left: Vector2 = to_fb * (offset + rect.position * scale)
	var bottom_right: Vector2 = to_fb * (offset + rect.end * scale)
	return Rect2(top_left, bottom_right - top_left)


func _count_changed(before: Image, after: Image, rect: Rect2) -> int:
	if before == null or after == null:
		return 0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var x0: int = clampi(int(rect.position.x), 0, width)
	var y0: int = clampi(int(rect.position.y), 0, height)
	var x1: int = clampi(int(rect.end.x), 0, width)
	var y1: int = clampi(int(rect.end.y), 0, height)
	var changed := 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) > CHANGE_DELTA:
				changed += 1
	return changed


func _count_brighter(before: Image, after: Image, rect: Rect2, luma_delta: float) -> int:
	if before == null or after == null:
		return 0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			if after.get_pixel(x, y).get_luminance() - before.get_pixel(x, y).get_luminance() > luma_delta:
				count += 1
	return count


# 주홍이 된 화소 수: (빨강 - 초록)이 문턱보다 크게 는 화소.
func _count_redder(before: Image, after: Image, rect: Rect2, red_delta: float) -> int:
	if before == null or after == null:
		return 0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if (b.r - b.g) - (a.r - a.g) > red_delta:
				count += 1
	return count


# 주홍이 더해진 정도: (빨강 - 초록)의 평균 증가. 놋쇠(노랑)는 빨강과 초록이 같이 움직여 거의 세지 않는다.
func _red_bias(before: Image, after: Image, rect: Rect2) -> float:
	if before == null or after == null:
		return 0.0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var total := 0.0
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			total += (b.r - b.g) - (a.r - a.g)
			count += 1
	return total / maxf(1.0, float(count))


# 빛이 된 화소(밝아진 화소)만 본다. 먹빛 빈 칸은 일부러 어둡게 만드는 층이라 색 판정에서 뺀다.
func _warm_bias(before: Image, after: Image, rect: Rect2) -> float:
	if before == null or after == null:
		return 0.0
	var width: int = mini(before.get_width(), after.get_width())
	var height: int = mini(before.get_height(), after.get_height())
	var total := 0.0
	var count := 0
	for y in range(clampi(int(rect.position.y), 0, height), clampi(int(rect.end.y), 0, height)):
		for x in range(clampi(int(rect.position.x), 0, width), clampi(int(rect.end.x), 0, width)):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			if b.get_luminance() - a.get_luminance() <= 0.08:
				continue
			total += (b.r - b.b) - (a.r - a.b)
			count += 1
	return total / maxf(1.0, float(count))
