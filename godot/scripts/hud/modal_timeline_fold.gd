extends RefCounted

# 공용 모달 닫힘 접힘 (화면 전환 연출 조사 2026-09-23 §4·§5-1).
#
# 조사에서 가장 흔한 갭은 "닫힘이 없다"였다. 열림 연출이 좋은 창도 확정 프레임에
# active=false 또는 animation_time=0.0 을 함께 써서 칼로 자르듯 사라졌다. 이 게임의
# 모달 다수는 이미 animation_time 하나로 열림 램프(배경·크롬·글자·항목 순차)를 계산하므로,
# 닫힐 때 그 시계를 되감기만 하면 모든 겹이 렌더러 수정 없이 거꾸로 접힌다. 나중에 열린
# 겹이 먼저 접히는(후입선출) 순서도 저절로 나온다.
#
# 곡선: TAB 원장의 닫힘과 같은 의미다(역재생 그대로가 아니라 남은 구간을 제곱).
#   draw_time = from_time * r * r,  r = 1 - elapsed / seconds
# 초반에 빨리 접히고 끝에서 가라앉는다. 중간 시점에 이미 3/4 이 접혀 "닫는 중"이 바로 읽힌다.
# from_time 은 열림 타임라인의 정착 시각으로 자른다. 오래 열려 있던 창이 큰 animation_time 을
# 되감느라 닫힘 대부분을 "완전히 열린 평원"에서 허비하지 않게 하기 위해서다.
#
# 소유자 계약: 접히는 동안 모달의 is_active() 는 참으로 남겨 게임을 멈춘 채 접는다
# (퐁은 재개 직후 공이 판에 가려지면 안 된다). advance() 가 true 를 돌려준 프레임에
# 소유자가 실제 닫기(active=false 와 부수 정리)를 한다. 접히는 동안 입력은 소유자가 버린다.

const DEFAULT_CLOSE_SECONDS := 0.2

var _active := false
var _from_time := 0.0
var _elapsed := 0.0
var _seconds := DEFAULT_CLOSE_SECONDS


# current_time: 지금 모달이 그리고 있는 열림 시계 값. settle_time: 열림 타임라인이 끝나는 시각.
# 접힘 길이는 열린 정도에 비례한다: 다 열린 창은 seconds, 반쯤 열리다 닫힌 창은 그 절반,
# 막 연 창(시계 0)은 다음 프레임에 바로 끝난다(접을 것이 없는데 기다리게 하지 않는다).
func begin(current_time: float, settle_time: float, seconds: float = DEFAULT_CLOSE_SECONDS) -> void:
	var settle := maxf(settle_time, 0.001)
	_active = true
	_from_time = clampf(current_time, 0.0, settle)
	_elapsed = 0.0
	_seconds = maxf(seconds * (_from_time / settle), 0.001)


func cancel() -> void:
	_active = false
	_elapsed = 0.0
	_from_time = 0.0


func is_active() -> bool:
	return _active


# 한 프레임 진행. 접힘이 끝난 그 프레임에만 true 를 돌려주고 스스로 내려간다.
func advance(delta: float) -> bool:
	if not _active:
		return false
	_elapsed += maxf(0.0, delta)
	if _elapsed >= _seconds:
		_active = false
		return true
	return false


# 이번 프레임에 그릴 열림 시계 값. 접힘이 끝났거나 내려가 있으면 0(= 완전히 접힘).
func get_time() -> float:
	if not _active:
		return 0.0
	return fold_time(_from_time, _elapsed, _seconds)


func get_progress() -> float:
	if not _active:
		return 1.0
	return clampf(_elapsed / _seconds, 0.0, 1.0)


static func fold_time(from_time: float, elapsed: float, seconds: float) -> float:
	var remaining := 1.0 - clampf(elapsed / maxf(seconds, 0.001), 0.0, 1.0)
	return maxf(from_time, 0.0) * remaining * remaining
