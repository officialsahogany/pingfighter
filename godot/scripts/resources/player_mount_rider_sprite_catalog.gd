extends RefCounted

# 탑다운 탑승 라이더(N) 시트 카탈로그 — S3-a 슬라이스 A.
# 정본 계약: docs/lingpet_topdown_mount_render_contract.md §A-2.
#
# 왜 펫 카탈로그가 아니라 여기인가:
#   라이더 착석 포즈는 **캐릭터 자산**이지 수호령 자산이 아니다. 펫 visuals(평면
#   dict)에 캐릭터 5키를 넣으면 마운트 가능 펫이 늘 때마다 5줄씩 복제되어 데이터가
#   M×N으로 불어난다 — docs/sprite_socket_composition_contract.md 레인 C의 M+N
#   표준("조합 0벌")이 금지한 회귀다.
#
# 왜 경로만 담는 paths 파일이 아닌가:
#   캐릭터마다 셀·그리드·draw_size가 다르다(발토르 128 vs 나머지 160,
#   battle_draw_actor_context.gd:18/:330-331). 경로와 규격이 서로 다른 파일에 살면
#   어긋났을 때 조용히 오슬라이스된다. 한 엔트리가 둘을 함께 소유한다.
#
# 키는 PlayerCharacterRuntime.normalize() 결과 문자열과 **동일**해야 한다
# (soldier / blacksmith / optimus — 별칭 commando / baltor / io 를 키로 쓰지 않는다).
#
# 2026-08-15 현재 1차 지원 범위인 한미량·호란·세린 3종이 저작됐고 백린의
# shipped topdown 모델이 이 셋에만 열린다. blacksmith·optimus는 빈 경로로
# fail-closed 하며, 착석 자산이 추가될 때 같은 M+N 계약으로 자연스럽게 확장한다.

# actor context 의 `textures` dict 에서 라이더 시트를 찾는 키의 **단일 정본**.
# battle_resources(저장) · 준비도 게이트(조회) · actor context(발행) 가 전부 이 함수
# 하나만 호출한다 — 문자열을 각자 재작성하면 드리프트하고, 링펫 모듈이 소유하면
# 리소스 계층이 링펫을 역참조하는 소유권 역전이 된다.
const TEXTURE_CACHE_KEY_PREFIX := "player_mount_rider_seated_"
const MOUNT_TRANSITION_TEXTURE_CACHE_KEY_PREFIX := "player_mount_rider_transition_"

# 별칭 → 정본 id. PlayerCharacterRuntime.normalize() 를 그대로 쓰지 않는 이유:
# 그 함수는 **미지의 값을 smasher 로 폴백**한다(player_character_runtime.gd:11-22).
# 오타 하나가 "스매셔 라이더"로 둔갑해 fail-closed 가 깨진다.
# 여기서는 아는 별칭만 풀고 모르는 값은 버린다.
#
# ⚠️ 탑승 준비도 경로에서는 **normalize() 선행 호출을 금지한다.** 먼저 통과시키면
#    미지 값이 이미 smasher 로 바뀐 뒤라 아래 strict 판정이 거부할 기회를 잃고,
#    준비도 게이트가 "스매셔 N"으로 잘못 열린다. 원시 character id 를 그대로
#    canonical_character_id() 에 넘길 것.
const CHARACTER_ID_ALIASES := {
	"commando": "soldier",
	"baltor": "blacksmith",
	"kohaku": "blacksmith",
	"io": "optimus",
}

# ⚠️ **draw_size 는 셀 크기이지 캐릭터 크기가 아니다.** 승인 기준은 draw_size 자체가
# 아니라 런타임 불투명 본체 높이 90~98px(M 210 대비 ≈0.46)다. 그래서 같은 512 셀도
# bbox 에 따라 116 / 120 / 101 로 보정한다.
#
# 실제 승마 자세는 부츠가 엉덩이 아래로 내려오므로 라이더 rect 하단을 seat point 로
# 쓸 수 없다. 각 엔트리의 `seat_socket`은 **라이더 소스 셀 로컬 픽셀**이며 실제
# 엉덩이·허벅지 접촉 띠를 가리킨다. 런타임은 이 N 소켓을 M 안장 소켓에 맞춘다.
#
# 이 비율은 **탑승 전용 presentation-scale 예외**이며 일반 캐릭터 크기 정본으로
# 전파 금지.
#
# 자산·소켓·크기 정본:
# assets/sprites/player_mount_riders/standard_saddle_riders_3char_v1_manifest.json
const RIDERS := {
	"smasher": {
		"path": "res://assets/sprites/player_mount_riders/hanmiryang_standard_saddle_rider_v1.png",
		"cols": 1,
		"rows": 1,
		"frame_count": 1,
		"draw_size": Vector2(116.0, 116.0),
		"seat_socket": Vector2(256.0, 323.0),
	},
	"viper": {
		"path": "res://assets/sprites/player_mount_riders/serin_standard_saddle_rider_v1.png",
		"cols": 1,
		"rows": 1,
		"frame_count": 1,
		"draw_size": Vector2(101.0, 101.0),
		"seat_socket": Vector2(256.0, 370.0),
	},
	"soldier": {
		"path": "res://assets/sprites/player_mount_riders/horan_standard_saddle_rider_v1.png",
		"cols": 1,
		"rows": 1,
		"frame_count": 1,
		"draw_size": Vector2(120.0, 120.0),
		"seat_socket": Vector2(256.0, 370.0),
	},
	"blacksmith": {
		"path": "",
		"cols": 1,
		"rows": 1,
		"frame_count": 1,
		"draw_size": Vector2(94.0, 94.0),
		"seat_socket": Vector2.ZERO,
	},
	"optimus": {
		"path": "",
		"cols": 1,
		"rows": 1,
		"frame_count": 1,
		"draw_size": Vector2(94.0, 94.0),
		"seat_socket": Vector2.ZERO,
	},
}

# 탑승 시작 모션은 캐릭터별 선택 자산이다. 등재되지 않은 캐릭터는 종전처럼 즉시
# 착석하며, 현재는 요청 범위인 한미량만 전환을 가진다. 같은 안장 socket 좌표와
# draw_size를 사용해 전환 마지막 프레임에서 정지 착석 N으로 교체될 때 M이 흔들리지
# 않게 한다.
const MOUNT_TRANSITIONS := {
	"smasher": {
		"path": "res://assets/sprites/player_mount_riders/hanmiryang_standard_saddle_mount_transition_v1.png",
		"cols": 4,
		"rows": 4,
		"frame_count": 16,
		"frame_interval": 0.05,
		"draw_size": Vector2(116.0, 116.0),
		"seat_socket": Vector2(256.0, 323.0),
	},
}


# 별칭을 풀어 정본 id 로. 모르는 값은 빈 문자열(fail-closed) — normalize() 와 달리
# smasher 로 폴백하지 않는다.
static func canonical_character_id(character_id: String) -> String:
	var value := character_id.strip_edges().to_lower()
	if value == "":
		return ""
	if RIDERS.has(value):
		return value
	if CHARACTER_ID_ALIASES.has(value):
		return str(CHARACTER_ID_ALIASES[value])
	return ""


# actor context textures dict 의 라이더 키. 저장·조회·발행이 공유하는 유일 정본.
static func get_texture_cache_key(character_id: String) -> String:
	return texture_cache_key_from_canonical(canonical_character_id(character_id))


# 이미 정본화된 id 로 키만 만든다(재정규화 회피 — resolver 가 1회 계산해 보존한다).
static func texture_cache_key_from_canonical(canonical_id: String) -> String:
	if canonical_id == "" or not RIDERS.has(canonical_id):
		return ""
	return "%s%s" % [TEXTURE_CACHE_KEY_PREFIX, canonical_id]


static func get_mount_transition_texture_cache_key(character_id: String) -> String:
	return mount_transition_texture_cache_key_from_canonical(canonical_character_id(character_id))


static func mount_transition_texture_cache_key_from_canonical(canonical_id: String) -> String:
	if canonical_id == "" or not MOUNT_TRANSITIONS.has(canonical_id):
		return ""
	return "%s%s" % [MOUNT_TRANSITION_TEXTURE_CACHE_KEY_PREFIX, canonical_id]


# 운영 준비도 게이트와 합성 런타임이 공유하는 N 규격 구조 검증. 실제 텍스처 셀
# 경계 안인지 여부는 Texture2D 크기가 준비된 draw 경로에서 추가로 확인한다.
static func is_valid_rider_spec(spec: Dictionary) -> bool:
	if str(spec.get("path", "")).strip_edges() == "":
		return false
	for key in ["cols", "rows", "frame_count"]:
		var value: Variant = spec.get(key, null)
		if not (value is int) or int(value) <= 0:
			return false
	var cols := int(spec["cols"])
	var rows := int(spec["rows"])
	if int(spec["frame_count"]) > cols * rows:
		return false
	var draw_value: Variant = spec.get("draw_size", null)
	if not (draw_value is Vector2):
		return false
	var draw_size: Vector2 = draw_value
	if not is_finite(draw_size.x) or not is_finite(draw_size.y) or draw_size.x <= 0.0 or draw_size.y <= 0.0:
		return false
	var seat_value: Variant = spec.get("seat_socket", null)
	if not (seat_value is Vector2):
		return false
	var seat_socket: Vector2 = seat_value
	return (
		is_finite(seat_socket.x)
		and is_finite(seat_socket.y)
		and seat_socket.x >= 0.0
		and seat_socket.y >= 0.0
	)


# 준비도 게이트용 실텍스처 경계 검증. 경로를 새로 로드하지 않고 이미 BattleResources가
# 발행한 Texture2D만 받는다. 좌표가 셀 밖이면 준비도를 열지 않아 N만 단독으로 그려지는
# 실패를 막는다.
static func is_valid_rider_spec_for_texture(spec: Dictionary, texture: Texture2D) -> bool:
	if texture == null or not is_valid_rider_spec(spec):
		return false
	var texture_size := texture.get_size()
	var cols := int(spec["cols"])
	var rows := int(spec["rows"])
	if texture_size.x <= 0 or texture_size.y <= 0:
		return false
	var cell_size := Vector2(texture_size) / Vector2(float(cols), float(rows))
	var seat_socket: Vector2 = spec["seat_socket"]
	return seat_socket.x <= cell_size.x and seat_socket.y <= cell_size.y


static func is_valid_mount_transition_spec(spec: Dictionary) -> bool:
	if not is_valid_rider_spec(spec):
		return false
	var interval_value: Variant = spec.get("frame_interval", null)
	return (
		(interval_value is float or interval_value is int)
		and is_finite(float(interval_value))
		and float(interval_value) > 0.0
	)


# 미등재 캐릭터 / 경로 미저작이면 빈 dict (fail-closed).
# 준비도 게이트는 이 빈 dict 를 "N 미준비"로 읽는다.
static func get_rider(character_id: String) -> Dictionary:
	return get_rider_from_canonical(canonical_character_id(character_id))


# 이미 정본화된 id 전용. resolver 가 canonical 을 1회 계산해 보존하므로 재정규화를
# 하지 않는다 — "canonical 1회" 계약을 코드로 고정하는 지점이다.
static func get_rider_from_canonical(canonical_id: String) -> Dictionary:
	if canonical_id == "" or not RIDERS.has(canonical_id):
		return {}
	var entry: Dictionary = RIDERS[canonical_id] as Dictionary
	if str(entry.get("path", "")).strip_edges() == "":
		return {}
	return entry.duplicate(true)


# 전환 미저작은 오류가 아니라 "즉시 착석" 의미의 빈 dict다.
static func get_mount_transition(character_id: String) -> Dictionary:
	return get_mount_transition_from_canonical(canonical_character_id(character_id))


static func get_mount_transition_from_canonical(canonical_id: String) -> Dictionary:
	if canonical_id == "" or not MOUNT_TRANSITIONS.has(canonical_id):
		return {}
	var entry: Dictionary = MOUNT_TRANSITIONS[canonical_id] as Dictionary
	if str(entry.get("path", "")).strip_edges() == "":
		return {}
	return entry.duplicate(true)


# 경로 유무와 무관하게 선언된 규격만 필요할 때(씰 / 문서화용). 미등재면 빈 dict.
static func get_rider_spec(character_id: String) -> Dictionary:
	var canonical := canonical_character_id(character_id)
	if canonical == "":
		return {}
	return (RIDERS[canonical] as Dictionary).duplicate(true)


static func get_rider_path(character_id: String) -> String:
	var canonical := canonical_character_id(character_id)
	if canonical == "":
		return ""
	return str((RIDERS[canonical] as Dictionary).get("path", "")).strip_edges()


static func has_rider_sheet(character_id: String) -> bool:
	return get_rider_path(character_id) != ""


static func get_character_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_id in RIDERS.keys():
		ids.append(str(raw_id))
	return ids
