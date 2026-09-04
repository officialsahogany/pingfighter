extends RefCounted


const THROW_WINDUP_ITEM_NAMES := {
	"grenade": true,
	"flare": true,
	"tear_gas": true,
	"dynamite": true,
	"molotov": true,
	"boomerang": true,
	"banana": true,
	"soap": true,
}


static func is_throw_windup_item(item_name: String) -> bool:
	return bool(THROW_WINDUP_ITEM_NAMES.get(item_name.strip_edges(), false))


static func get_throw_windup_item_names() -> Array[String]:
	var result: Array[String] = []
	for item_name_value: Variant in THROW_WINDUP_ITEM_NAMES.keys():
		result.append(str(item_name_value))
	result.sort()
	return result


# 허실쌍투 허상 전용 난수원. 원본 투척은 기존 전역 randf 경로를 그대로 쓰고,
# 허상 pending_throw 에만 이 키로 자체 RandomNumberGenerator 가 실린다. 그래야
# 복제가 권위 난수열을 한 칸도 밀지 않는다(트리거 롤 1회는 별도 게임플레이 판정).
# 시드는 시계 기반이라 전역 RNG 를 소모하지 않는다.
const CLONE_RNG_KEY := "spectral_twin_throw_clone_rng"
const CLONE_RNG_SALT := 0x5717A11


# 시드는 **이미 뽑힌 트리거 롤**과 안정된 pending 데이터에서만 만든다. 벽시계를
# 쓰면 허상의 조준·속도가 실행 시각에 의존해 시드 재현·리플레이가 깨진다.
static func make_clone_rng(roll_unit: float, pending_throw: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([
		CLONE_RNG_SALT,
		roll_unit,
		str(pending_throw.get("item_name", "")),
		pending_throw.get("target_position", Vector2.ZERO),
	])
	return rng


static func clone_randf_range(pending_throw: Dictionary, from_value: float, to_value: float) -> float:
	var rng_value: Variant = pending_throw.get(CLONE_RNG_KEY, null)
	if rng_value is RandomNumberGenerator:
		return (rng_value as RandomNumberGenerator).randf_range(from_value, to_value)
	return randf_range(from_value, to_value)


static func clone_randf(pending_throw: Dictionary) -> float:
	var rng_value: Variant = pending_throw.get(CLONE_RNG_KEY, null)
	if rng_value is RandomNumberGenerator:
		return (rng_value as RandomNumberGenerator).randf()
	return randf()


static func clone_randi(pending_throw: Dictionary) -> int:
	var rng_value: Variant = pending_throw.get(CLONE_RNG_KEY, null)
	if rng_value is RandomNumberGenerator:
		return (rng_value as RandomNumberGenerator).randi()
	return randi()
