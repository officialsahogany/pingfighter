extends SceneTree

# 공용 모달 닫힘 접힘 + 일시정지 재개 접힘 + 설정 페이지 앵커 봉인
# (화면 전환 연출 조사 2026-09-23 §4·§5-1).
#
#  1. ModalTimelineFold: 남은 구간 제곱 곡선, 정착 시각으로 자른 출발점, 끝 신호 1회.
#  2. 재개(ESC·계속하기)는 접힘을 거쳐 닫힌다. 접히는 동안 is_active() 참(전투 정지), 입력 무시.
#     열림 램프가 거꾸로 접힌다: 나중에 열린 항목이 먼저 접힌다(후입선출).
#  3. 즉시 닫힘 경로는 그대로: 캐릭터 정보 전환·메인 메뉴 나가기·장면 정리·타이틀 직행 설정.
#  4. 설정 페이지 앵커: 전투 경로(본판 → 설정)에서도 0.18초 grow·슬라이드가 첫 프레임부터 재생된다.
#     전에는 공유 animation_time 이 이미 0.18 을 넘어 있어 ratio 1.0 으로 시작했다(공허 모션).

const ModalTimelineFold := preload("res://scripts/hud/modal_timeline_fold.gd")
const PauseMenuOverlay := preload("res://scripts/hud/pause_menu_overlay.gd")
const PauseMenuMainRenderer := preload("res://scripts/hud/pause_menu_main_renderer.gd")
const PauseMenuContentCatalog := preload("res://scripts/hud/pause_menu_content_catalog.gd")

var _failures: Array[String] = []


func _init() -> void:
	_fold_curve_contract()
	_resume_fold_contract()
	_immediate_close_paths()
	_options_page_anchor_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("pause_menu_resume_fold_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _fold_curve_contract() -> void:
	var fold := ModalTimelineFold.new()
	_expect(not fold.is_active() and is_zero_approx(fold.get_time()), "fold: idle fold draws the fully folded time")
	fold.begin(3.0, 0.4, 0.2)
	_expect(fold.is_active(), "fold: begin activates")
	_expect(is_equal_approx(fold.get_time(), 0.4), "fold: a long-open modal starts from its settle time, not its raw clock")
	_expect(not fold.advance(0.1), "fold: midway is not finished")
	_expect(is_equal_approx(fold.get_time(), 0.1), "fold: squared remaining folds 3/4 of the timeline by the midpoint")
	var finished_count := 0
	for _frame in range(10):
		if fold.advance(0.05):
			finished_count += 1
	_expect(finished_count == 1, "fold: the finished signal fires exactly once")
	_expect(not fold.is_active() and is_zero_approx(fold.get_time()), "fold: a finished fold rests fully folded")
	fold.begin(0.25, 0.4)
	_expect(is_equal_approx(fold.get_time(), 0.25), "fold: a modal closed mid-opening folds from where it is (continuous)")
	# 접힘 길이는 열린 정도에 비례: 반쯤 열린 창은 절반 시간, 막 연 창은 다음 프레임에 끝.
	fold.begin(0.2, 0.4, 0.2)
	_expect(not fold.advance(0.09), "fold: a half-open modal is not done before half the close time")
	_expect(fold.advance(0.02), "fold: a half-open modal folds in half the close time")
	fold.begin(0.0, 0.4, 0.2)
	_expect(fold.advance(1.0 / 60.0), "fold: a just-opened modal (clock 0) finishes on the next frame instead of idling 0.2s")
	fold.begin(0.25, 0.4)
	fold.cancel()
	_expect(not fold.is_active(), "fold: cancel drops it")
	_expect(is_equal_approx(ModalTimelineFold.fold_time(0.4, 0.05, 0.2), 0.4 * 0.75 * 0.75), "fold: static helper matches the curve")


func _resume_fold_contract() -> void:
	var menu := PauseMenuOverlay.new()
	menu.open()
	for _frame in range(20):
		menu.update(0.05) # 1.0초: 열림 타임라인 완전 정착
	var entry_count := PauseMenuContentCatalog.get_main_entries().size()
	_expect(entry_count >= 2, "resume: the main page has entries to stagger")
	var settle_time: float = menu.call("_get_main_open_settle_seconds")
	var last_entry_open := PauseMenuMainRenderer.get_main_open_entry_ratio(settle_time, entry_count - 1)
	_expect(last_entry_open >= 0.999, "resume: the settle time really is when the last entry finishes opening")

	var result: Dictionary = menu.handle_input(_key(KEY_ESCAPE), null, null, Vector2(760, 750))
	_expect(str(result.get("action", "")) == PauseMenuContentCatalog.MENU_CONTINUE, "resume: ESC still reports the continue action to the battle")
	_expect(menu.is_active() and menu.is_closing(), "resume: ESC starts a fold and keeps the menu active (battle paused)")
	# 입력이 새면 handled·무액션만으론 안 드러난다: 선택이 움직이는지, 계속하기가 두 번 보고되는지로 잰다.
	var selected_before: int = menu.selected_index
	var swallowed: Dictionary = menu.handle_input(_key(KEY_DOWN), null, null, Vector2(760, 750))
	_expect(bool(swallowed.get("handled", false)), "resume: input during the fold is consumed")
	_expect(menu.selected_index == selected_before, "resume: a move key during the fold does not move the selection")
	var confirm_again: Dictionary = menu.handle_input(_key(KEY_ENTER), null, null, Vector2(760, 750))
	_expect(str(confirm_again.get("action", "")) == "", "resume: confirm during the fold does not report continue a second time")

	menu.update(0.1) # 접힘 중간
	var mid_time: float = menu.animation_time
	_expect(mid_time > 0.0 and mid_time < settle_time * 0.5, "resume: by the midpoint most of the timeline has folded (%.3f)" % mid_time)
	var first_ratio := PauseMenuMainRenderer.get_main_open_entry_ratio(mid_time, 0)
	var last_ratio := PauseMenuMainRenderer.get_main_open_entry_ratio(mid_time, entry_count - 1)
	_expect(last_ratio <= first_ratio, "resume: the last-opened entry folds first (LIFO)")
	_expect(menu.is_active(), "resume: still active mid-fold")
	for _frame in range(6):
		menu.update(0.05)
	_expect(not menu.is_active() and not menu.is_closing(), "resume: the fold ends in a real close")

	# 반증: 즉시 close() 는 접힘 없이 그 자리에서 닫힌다(곡선을 꺼 두면 위 단언이 깨지는지의 대조군).
	menu.open()
	menu.close()
	_expect(not menu.is_active(), "resume control: plain close() is still immediate")


func _immediate_close_paths() -> void:
	var menu := PauseMenuOverlay.new()
	for action in [PauseMenuContentCatalog.MENU_CHARACTER_INFO, PauseMenuContentCatalog.MENU_EXIT_TO_MAIN]:
		menu.open()
		for _frame in range(20):
			menu.update(0.05)
		var result: Dictionary = menu.call("_activate_entry", action, null, null)
		_expect(str(result.get("action", "")) == action, "immediate: %s reports its action" % action)
		_expect(not menu.is_active(), "immediate: %s hands over without a fold" % action)
	menu.open()
	menu.clear_runtime_state()
	_expect(not menu.is_active(), "immediate: scene cleanup closes at once")
	menu.open_options(null, null, true)
	menu.close_animated()
	_expect(not menu.is_active(), "immediate: title-direct options closes at once (no main page to fold)")


func _options_page_anchor_contract() -> void:
	var menu := PauseMenuOverlay.new()
	menu.open()
	for _frame in range(20):
		menu.update(0.05) # 본판이 1초 떠 있은 뒤 설정으로(전투 경로)
	menu.call("_activate_entry", PauseMenuContentCatalog.MENU_OPTIONS, null, null)
	_expect(menu.is_options_open(), "anchor: options page opened from the main page")
	var first_ratio: float = menu.call("_get_options_open_ratio")
	_expect(first_ratio < 0.05, "anchor: the battle path options page starts its grow/slide from zero (%.3f)" % first_ratio)
	menu.update(0.09)
	var mid_ratio: float = menu.call("_get_options_open_ratio")
	_expect(mid_ratio > 0.3 and mid_ratio < 0.999, "anchor: mid-way the options page is still growing (%.3f)" % mid_ratio)
	menu.update(0.2)
	_expect(float(menu.call("_get_options_open_ratio")) >= 0.999, "anchor: the options page settles after 0.18s")
	# 타이틀 직행 설정은 종전과 같다(앵커 0).
	var direct := PauseMenuOverlay.new()
	direct.open_options(null, null, true)
	_expect(float(direct.call("_get_options_open_ratio")) < 0.05, "anchor: title-direct options still starts from zero")


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("pause_menu_resume_fold_smoke: " + message)
