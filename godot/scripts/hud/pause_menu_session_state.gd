extends RefCounted

const ModalTimelineFold := preload("res://scripts/hud/modal_timeline_fold.gd")

var active := false
var options_open := false
var options_only := false
var animation_time := 0.0
var selected_index := 0
var dragging_slider := ""
var main_dial_time := 0.0
# 설정 페이지 전환 앵커(화면 전환 연출 조사 2026-09-23). 전투 경로는 본판이 이미 열린 뒤 설정으로
# 들어오는데 open_options_page() 가 animation_time 을 되감지 않아, 0.18초 grow·슬라이드가 첫 프레임에
# 이미 끝나 있었다(코드엔 있으나 실경로에서 한 번도 재생되지 않던 공허 모션). 페이지 램프는 이 앵커 기준.
var page_anchor_time := 0.0
# 재개(ESC·계속하기) 닫힘 접힘. 접히는 동안 active 는 참이다(전투는 멈춘 채 접힌다).
var _close_fold := ModalTimelineFold.new()
var _close_fold_finished := false


func open_main() -> void:
	active = true
	options_open = false
	options_only = false
	animation_time = 0.0
	selected_index = 0
	dragging_slider = ""
	main_dial_time = 0.0
	page_anchor_time = 0.0
	_cancel_close_fold()


func close() -> void:
	active = false
	options_open = false
	options_only = false
	selected_index = 0
	dragging_slider = ""
	main_dial_time = 0.0
	page_anchor_time = 0.0
	_cancel_close_fold()


func begin_options(direct_options_only: bool) -> void:
	active = true
	options_only = direct_options_only
	animation_time = 0.0
	page_anchor_time = 0.0
	_cancel_close_fold()


func open_options_page() -> void:
	options_open = true
	selected_index = 0
	dragging_slider = ""
	page_anchor_time = animation_time


func close_options_page() -> void:
	options_open = false
	selected_index = 0
	dragging_slider = ""


# 현재 페이지가 열린 뒤 흐른 시간. 타이틀 직행(begin_options)은 앵커 0 이라 종전과 같다.
func get_page_time() -> float:
	return maxf(0.0, animation_time - page_anchor_time)


# settle_time: 본판 열림 타임라인이 끝나는 시각. 이미 접는 중이거나 닫혀 있으면 false.
func begin_close_fold(settle_time: float) -> bool:
	if not active or _close_fold.is_active():
		return false
	_close_fold.begin(animation_time, settle_time)
	_close_fold_finished = false
	return true


func is_closing() -> bool:
	return _close_fold.is_active()


# 접힘이 끝난 프레임에 한 번만 true. 소유자가 이때 실제 close() 를 부른다.
func consume_close_fold_finished() -> bool:
	var finished := _close_fold_finished
	_close_fold_finished = false
	return finished


func advance(delta: float, dial_cycle_seconds: float) -> bool:
	if not active:
		return false
	main_dial_time = fposmod(main_dial_time + delta, maxf(dial_cycle_seconds, 0.001))
	if _close_fold.is_active():
		if _close_fold.advance(delta):
			_close_fold_finished = true
			animation_time = 0.0
		else:
			animation_time = _close_fold.get_time()
		return true
	animation_time += delta
	return true


func _cancel_close_fold() -> void:
	_close_fold.cancel()
	_close_fold_finished = false
