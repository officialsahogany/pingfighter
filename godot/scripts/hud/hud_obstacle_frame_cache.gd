extends RefCounted

# PW-11-b(2026-09-16): 와이드 전장 HUD 장애물(구슬 링 로프/범퍼) 목록의 프레임당 1회 공유 빌드.
#
# 플레이어 조작 config(battle_scene_player_control_config_builder → hud_rope_context),
# 공 update_context(ball_update_context), 보스 AI context(battle_update_boss_ai_context_builder
# → hud_rope_context) 세 물리 컨텍스트가 같은 물리 프레임에 각자 HudObstacleContext.build +
# HudObstacleLayout.build_obstacles 를 돌리며 무거운 변경-감지 키(모듈 조회 ~30회·렌더러
# rect 해시·퍽 용량 질의)를 세 번 재계산하던 것을, 레지스트리 모듈 하나가 물리 프레임 번호로
# 게이트해 1회만 재계산하고 세 소비자에게 같은 인스턴스를 넘긴다.
#
# 변경-감지 의미는 그대로다: 실제 재빌드 여부는 여전히 HudObstacleContext/HudObstacleLayout 의
# 키가 결정한다. 이 모듈은 "같은 프레임·같은 owner·같은 폭/높이/층이면 키를 다시 평가하지 않는다"
# 만 보탠다. 레지스트리에 없는 픽스처 경로(테스트)는 소비자가 각자의 로컬 빌더로 종전과 같이 돈다.
const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Context := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const Reader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const MODULE_KEY := "hud_obstacle_frame_cache"

var context_builder := Context.new()
var layout := Layout.new()
# 프레임 키가 갈려 컨텍스트 키를 실제로 재평가한 횟수(프레임당 최대 1).
var resolve_count := 0
var _frame := -1
var _owner_id := 0
var _width := 0.0
var _height := 0.0
var _stage := 0
var _context: Dictionary = {}
var _obstacles: Array[Dictionary] = []


# 부트 프리웜이 만든 공유 인스턴스만 돌려준다(캐시 조회 전용, 핫 패스 지연 생성 없음).
static func resolve_shared(registry: Object) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	return registry.get_cached_instance(MODULE_KEY)


func get_context(owner: Object, width: float, height: float = 750.0) -> Dictionary:
	_refresh(owner, width, height)
	return _context


func get_obstacles(owner: Object, width: float, height: float = 750.0) -> Array[Dictionary]:
	_refresh(owner, width, height)
	return _obstacles


# 같은 프레임 안에서 레이아웃 입력을 바꾼 호출자(테스트·디버그 직접 진입)가 강제로 재평가시킨다.
func invalidate() -> void:
	_frame = -1


func _refresh(owner: Object, width: float, height: float) -> void:
	var frame := Engine.get_physics_frames()
	var owner_id := owner.get_instance_id() if owner != null else 0
	var stage := int(Reader.get_value(owner, "current_stage", 1))
	if frame == _frame and owner_id == _owner_id and width == _width and height == _height and stage == _stage:
		return
	var previous: Dictionary = _context
	_context = context_builder.build(owner, width, height)
	# 컨텍스트 빌더는 키가 같으면 같은 Dictionary 인스턴스를 돌려주고, 만든 뒤 변형하지 않는다.
	# 인스턴스·폭·높이가 그대로면 레이아웃 키(geometry/cards 해시)도 같으므로 평가를 건너뛴다.
	if not is_same(previous, _context) or width != _width or height != _height or _obstacles.is_empty():
		_obstacles = layout.build_obstacles(width, height, _context)
	_frame = frame
	_owner_id = owner_id
	_width = width
	_height = height
	_stage = stage
	resolve_count += 1
