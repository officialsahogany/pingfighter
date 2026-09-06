extends RefCounted

# 구슬 액체 셰이더의 LOD 손잡이 (피드백23-E1).
#
# 세 호출자(플레이어 활주 / 보스 활주 / 기력)가 같은 규칙으로 `detail_scale`
# 을 뽑도록 한 곳에 둔다. 지시문 E1-2: fast LOD 와 정적 LOD 에서는 파도 / 띠 /
# 기포를 줄이되 깊이 그라디언트와 메니스커스는 유지한다. 셰이더는
# `detail_scale` 0 에서도 그 둘을 그린다.
#
# 임계값은 CPU 경로와 락스텝이다. `pillar_liquid_drawer` 는 quality_scale
# <= 0.60 을 fast LOD, < 0.85 를 일반 LOD 로 본다. BattleRenderQuality 는 stock
# FPS 캡에서 0.58 을 보고하므로 실제 화면은 fast 티어다.

const FAST_LOD_SCALE := 0.60
const LOD_SCALE := 0.85

const DETAIL_STATIC := 0.0
const DETAIL_FAST := 0.55
const DETAIL_LOD := 0.80
const DETAIL_FULL := 1.0


static func detail_scale(context: Dictionary) -> float:
	if bool(context.get("pillar_hud_static_lod", false)):
		return DETAIL_STATIC
	return detail_scale_for_quality(float(context.get("hud_lod_scale", 1.0)))


static func detail_scale_for_quality(quality_scale: float) -> float:
	if quality_scale <= FAST_LOD_SCALE:
		return DETAIL_FAST
	if quality_scale < LOD_SCALE:
		return DETAIL_LOD
	return DETAIL_FULL
