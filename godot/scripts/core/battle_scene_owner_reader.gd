extends RefCounted


static func get_value(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	if value == null:
		return fallback
	return value


static func get_vector2(owner: Object, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = get_value(owner, key, fallback)
	if value is Vector2:
		return value
	return fallback


static func get_dictionary(owner: Object, key: String) -> Dictionary:
	var value: Variant = get_value(owner, key, {})
	if value is Dictionary:
		return value
	return {}


static func get_array(owner: Object, key: String) -> Array:
	var value: Variant = get_value(owner, key, [])
	if value is Array:
		return value
	return []


# 경화수월(스테이지3 앨리스) 좌우 반전 활성 여부. 씬 드로어의 플레이필드 변환과 노드 FX 호스트 레이아웃이 같은 판정을
# 공유한다 — 코덱스 리뷰 P2(67b98d41e, 2026-09-19): 솟구침 호스트가 양수 배율만 적용해 반전 중 반대편에 남았다.
static func is_alice_mirror_active(owner: Object) -> bool:
	return (
		int(get_value(owner, "current_stage", 1)) == 3
		and str(get_value(owner, "stage_boss_variant", "")) == "alice"
		and bool(get_value(owner, "stage3_alice_mirror_active", false))
	)


# 드로우 컨텍스트(딕셔너리) 판. stage_boss_variant == "alice" 는 스테이지3에서만 세팅된다.
static func is_alice_mirror_context(context: Dictionary) -> bool:
	return (
		str(context.get("stage_boss_variant", "")) == "alice"
		and bool(context.get("stage3_alice_mirror_active", false))
	)
