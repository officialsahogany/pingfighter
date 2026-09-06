extends RefCounted

# 구슬 액체 경로 영수증 (피드백23-E1).
#
# 액체는 셰이더 호스트 경로와 기존 `pillar_liquid_drawer` CPU 경로를 둘 다
# 갖는다. GRT-040 은 "폴백이 조용히 기본이 되는" 공허 GREEN 을 금지하므로,
# 어느 경로가 실제로 그렸는지를 생산 코드가 직접 기록하고 씰이 그 값을 읽는다.
# 씰이 셰이더 경로를 관통했는지 검사할 때 이 영수증이 유일한 증거다.
#
# 기록은 표시 전용이고 게임플레이 상태가 아니다. 정적 저장소를 쓰는 이유는
# 드로우 체인이 RefCounted 인스턴스를 여러 개 두고 있어 인스턴스 단위로는
# 씰이 라이브 값을 집을 수 없기 때문이다.

const ROUTE_SHADER := "shader"
const ROUTE_FALLBACK := "fallback"

static var _routes: Dictionary = {}
static var _shader_frames: int = 0
static var _fallback_frames: int = 0


static func record_shader(slot_key: String) -> void:
	_routes[slot_key] = ROUTE_SHADER
	_shader_frames += 1


static func record_fallback(slot_key: String, reason: String = "") -> void:
	_routes[slot_key] = ROUTE_FALLBACK
	_fallback_frames += 1
	if not reason.is_empty():
		_routes["%s.reason" % slot_key] = reason


static func get_route(slot_key: String) -> String:
	return str(_routes.get(slot_key, ""))


static func get_reason(slot_key: String) -> String:
	return str(_routes.get("%s.reason" % slot_key, ""))


static func build_receipt() -> Dictionary:
	return {
		"routes": _routes.duplicate(true),
		"shader_calls": _shader_frames,
		"fallback_calls": _fallback_frames,
	}


static func reset() -> void:
	_routes.clear()
	_shader_frames = 0
	_fallback_frames = 0
