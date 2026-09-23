extends RefCounted

# 호란(commando) 전투 조준 커서 — 사용자 제안 2026-09-23 "호란 플레이시 전투노드 안에서 마우스커서
# 아이콘을 이런 식으로(붉은 조준경)". OS 하드웨어 커서를 바꾼다: 게임 캔버스에 그리는 레티클과 달리
# 입력 지연이 없고 일시정지 메뉴·컷인에 덮이지 않는다. 창 배율과 무관하게 원래 픽셀 크기(48px)로 뜬다.
#
# Input.set_custom_mouse_cursor 는 프로세스 전역 상태다. 전투에서 이 커서를 켜고 끄는 곳은 이
# 모듈 하나이고, 설치 여부도 인스턴스가 아니라 정적 상태로 들고 있어 씬 퇴장(release_static)이
# 인스턴스 없이 되돌릴 수 있다.
#
# 켜짐 = 호란 + 포인터가 있는 플랫폼(모바일·헤드리스 제외) + 전투가 실제로 도는 물리 틱
# (battle_physics_gate_coordinator.should_block 이 false). 로고·착지·서브 인트로, 모달(일시정지·보상
# 선택·신화 획득), 노드 지도, 결과·패배 화면에서는 기본 화살표로 돌아간다. OS 반영은 바뀔 때만 한다.
#
# 패드 사용 버튼 누름(CommandoAimState.is_pointer_available 의 한 갈래)은 여기서 보지 않는다:
# 커서가 버튼을 누를 때마다 깜박이게 된다. 조준 자체가 그 동안 포인터를 무시하는 것으로 충분하다.

const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
# Image 로 임포트한다(.import importer="image"). Texture2D 를 넘기면 설치할 때마다 GPU 되읽기가
# 일어나(모달을 닫고 전투로 돌아오는 순간마다) 프레임이 멈춘다. Image 는 CPU 에만 있다.
# preload 는 프레임 컨트롤러 스크립트의 스레드 프리웜(선택 확정 시점)에 함께 실린다. 프레임
# 컨트롤러는 워커 스레드에서 생성되고 생성자 계약이 "에셋 IO 없음"이라 생성 시 load 는 쓰지 않는다.
const RETICLE_IMAGE_PATH := "res://assets/ui/cursors/horan_aim_reticle.svg"
const RETICLE_IMAGE: Image = preload(RETICLE_IMAGE_PATH)
const CURSOR_SHAPE := Input.CURSOR_ARROW
const CURSOR_HOTSPOT := Vector2(24.0, 24.0)

static var _installed := false
static var _install_count := 0
static var _pointer_platform_cached := -1
static var _pointer_platform_override := -1

var _character_runtime: Object = PlayerCharacterRuntime.new()


static func should_show(character_is_commando: bool, pointer_platform: bool, gameplay_live: bool) -> bool:
	return character_is_commando and pointer_platform and gameplay_live


static func is_pointer_platform() -> bool:
	if _pointer_platform_override >= 0:
		return _pointer_platform_override == 1
	if _pointer_platform_cached < 0:
		var no_pointer := (
			OS.has_feature("mobile")
			or OS.has_feature("android")
			or OS.has_feature("ios")
			or DisplayServer.get_name().to_lower().contains("headless")
		)
		_pointer_platform_cached = 0 if no_pointer else 1
	return _pointer_platform_cached == 1


static func is_installed() -> bool:
	return _installed


static func get_install_count() -> int:
	return _install_count


# 씰 전용: 헤드리스에서도 설치 경로를 태운다. -1 = 실제 플랫폼 판정.
static func set_pointer_platform_override_for_test(value: int) -> void:
	_pointer_platform_override = value


# 물리 틱마다 1회. gameplay_live 는 호출부가 이미 계산한 게이트 결과를 넘긴다
# (should_block 은 부작용이 있어 두 번 부르면 안 된다).
func reconcile(owner: Object, gameplay_live: bool) -> void:
	var character_is_commando := false
	if gameplay_live and owner != null:
		character_is_commando = bool(_character_runtime.is_commando(owner.get("selected_character_type")))
	_apply(should_show(character_is_commando, is_pointer_platform(), gameplay_live))


static func release_static() -> void:
	_apply(false)


static func _apply(show: bool) -> void:
	if show == _installed:
		return
	if show:
		Input.set_custom_mouse_cursor(RETICLE_IMAGE, CURSOR_SHAPE, CURSOR_HOTSPOT)
		_install_count += 1
	else:
		Input.set_custom_mouse_cursor(null, CURSOR_SHAPE)
	_installed = show
