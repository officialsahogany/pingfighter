extends RefCounted

# 실점 파단 — 공이 골라인을 넘는 프레임의 필드 반응 (연출 조사 2026-09-23 P1 / W1).
#
# 왜: 득점 순간의 피드백이 전부 화면 맨 위 미니 불씨 줄 안에서만 일어났다.
# `ember_top_mini_row_renderer.gd`가 지는 쪽 불씨 칸을 흔들고 희게 띄운 뒤 끄는데,
# 그 순간 플레이어의 눈은 골라인 근처의 공에 있다. 원인(공이 선을 넘음)이 일어난
# 자리에는 아무 표시가 없고 결과(불씨가 꺼짐)만 시선 밖에서 재생돼 인과가 끊겨
# 있었다. 이 상태는 공이 나간 자리에 "지는 쪽 불씨와 같은 색"의 파단을 놓아 둘을 잇는다.
# 벽 충돌 한 번에는 액자 레일 술 장식이 흔들리는데 목숨 한 개가 날아가는 순간에는
# 필드가 무반응이던 중요도 역전을 되돌리는 것이 목적이다.
#
# RNG 계약(AGENTS "Presentation randomness must not advance authoritative gameplay RNG"):
# 이 상태는 전역 RNG 를 한 번도 소비하지 않는다.
#   - 흩어짐은 자체 `RandomNumberGenerator` + 발동 시리얼 파생 시드라 결정적이다.
#   - 셰이크는 `get_shake_offset()`의 난수 채널(randf_range)이 아니라 결정적
#     `push_fixed_shake_offset` 채널을 쓴다(스테이지2 지진·오딘의 눈 시네마틱 선례).
# 득점은 라운드 경계라 여기서 전역 RNG 를 전진시키면 이후 굴림(링펫 알 등)의
# 스트림이 통째로 밀린다.
#
# 셰이크 방향(오딘의 눈 주석의 교훈): 주파수가 다른 sin/cos 조합은 실제 길이가
# 0~√2×강도로 요동한다. 여기서는 "결정적 단위 방향 × 감쇠 포락 × 단일 sin"만 쓴다.
# 골라인 법선(공이 나간 쪽)이 주축이고 가로 성분은 공의 가로 속도 부호만 받는다.
#
# 드로우 무할당(GRT-003/063): 파편은 발동 시 한 번 채우고 그 뒤에는 제자리 갱신만
# 한다. 빛은 부트에서 이미 프리웜된 `ImpactFlareTextureCache` 의 베이크 텍스처로만
# 그린다 — 새 셰이더가 없으므로 PSO 프리웜 단계도 늘지 않는다. 선은 쓰지 않는다
# (사용자 규칙 "이펙트=선 금지, 빛으로").
#
# 생명주기(GRT-062): 득점·서브 대기·라운드 재시작·리셋·취소 경계에서 `clear()`.
# 하나의 시계(`_elapsed`)만 쓴다(GRT-007: 해석자·틱·드로어가 같은 키를 본다).

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

# 미니 불씨 줄과 같은 색. 파단이 "지금 꺼지는 저 불씨"와 같은 색이어야 인과가 읽힌다.
# 출처: scripts/hud/ember_top_mini_row_renderer.gd (PLAYER/BOSS CORE·HALO).
const PLAYER_EMBER_CORE := Color(0.93, 0.99, 1.0)
const PLAYER_EMBER_HALO := Color(0.20, 0.62, 0.92)
const BOSS_EMBER_CORE := Color(1.0, 0.67, 0.43)
const BOSS_EMBER_HALO := Color(0.80, 0.17, 0.12)
# 양쪽 파단이 같은 양으로 읽히게 맞추는 공통 목표 휘도(_halo_color 주석 참조).
# 플레이어 헤일로 휘도(≈0.55) 바로 아래라 플레이어 쪽은 손대지 않고 보스 쪽만 올라간다.
const HALO_TARGET_LUMINANCE := 0.52

const TOTAL_SEC := 0.55
const BAND_SEC := 0.22
const SHAKE_SEC := 0.26
# 실점은 승리가 아니라 상실이다. 진폭은 벽 충돌보다 크되 필살기보다 작게 둔다.
const SHAKE_PEAK_PX := 6.4
const SHAKE_FREQ_HZ := 11.0
const SHAKE_DECAY := 9.0
const SHAKE_LATERAL_RATIO := 0.28

# 파단 띠: 교차점에서 가장 밝고 골라인을 따라 좌우로 잦아든다.
const BAND_NODES := 9
const BAND_SPAN_PX := 132.0
const BAND_CORE_RADIUS_PX := 32.0
# 베이크 글로우의 실제 가시 반경은 요청 반경의 약 0.55배다
# (reference: impact_flare_glow_texture_visible_radius).
const GLOW_VISIBLE_RATIO := 0.55
# 그을음 겹(빛 아래): 살짝 더 넓게, 같은 색상의 먹빛으로.
const SOOT_RADIUS_RATIO := 1.34
const SOOT_ALPHA_RATIO := 0.52
const SOOT_TINT := 0.14

const SHARD_COUNT := 14
const SHARD_LIFE_MIN := 0.26
const SHARD_LIFE_MAX := 0.52
const SHARD_SPEED_MIN := 96.0
const SHARD_SPEED_MAX := 268.0
const SHARD_SPREAD_RAD := 1.02
# 파편은 필드 안으로 튀었다가 다시 골라인 밖으로 끌려 나가며 사라진다("빠져나간 빛").
const SHARD_DRAIN_ACCEL := 690.0
const SHARD_RADIUS_MIN := 2.6
const SHARD_RADIUS_MAX := 6.2
const BALL_SPEED_REFERENCE := 26.0

var _active := false
var _elapsed := 0.0
var _conceding_side := ""
var _breach_pos := Vector2.ZERO
var _normal := Vector2.DOWN
var _lateral_sign := 0.0
var _force := 0.0
var _serial := 0
var _shards: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
# 씰 관측용: 전역 RNG 무소비를 증명할 때 이 값이 발동마다 오르는지 본다.
var _trigger_count := 0


# 공이 골라인을 넘은 프레임에 볼 경로가 부른다.
# conceding_side: 불씨를 잃는 쪽("player" | "boss"). 득점한 쪽이 아니다.
# breach_pos: 공이 선을 넘은 지점(전장 좌표). y 는 호출자가 골라인으로 고정해 준다.
# ball_vel: px/frame.
func trigger(
	conceding_side: String,
	breach_pos: Vector2,
	ball_vel: Vector2,
	field_size: Vector2
) -> void:
	var side: String = "player" if conceding_side == "player" else "boss"
	var width: float = maxf(1.0, field_size.x)
	var height: float = maxf(1.0, field_size.y)
	_active = true
	_elapsed = 0.0
	_conceding_side = side
	# 플레이어가 실점하면 아래 골라인, 보스가 실점하면 위 골라인이다.
	var goal_y: float = height if side == "player" else 0.0
	_breach_pos = Vector2(clampf(breach_pos.x, 0.0, width), goal_y)
	# 법선은 공이 빠져나간 방향(필드 바깥).
	_normal = Vector2(0.0, 1.0) if side == "player" else Vector2(0.0, -1.0)
	_lateral_sign = signf(ball_vel.x)
	_force = clampf(ball_vel.length() / BALL_SPEED_REFERENCE, 0.35, 1.45)
	_trigger_count += 1
	_serial += 1
	# 전역 RNG 와 분리된 결정적 시드. 같은 시리얼·같은 지점이면 같은 그림이 나온다.
	_rng.seed = hash(Vector3(float(_serial), _breach_pos.x, float(1 if side == "player" else 0)))
	_fill_shards()


# 프레임당 1회. feedback 이 있으면 결정적 셰이크 오프셋을 민다.
# 반드시 feedback.update(프레임 리셋) 이후에 불려야 한다 — 앞서 밀면 리셋에 지워진다.
func update(delta: float, feedback: Object = null) -> void:
	if not _active:
		return
	_elapsed += maxf(0.0, delta)
	if _elapsed >= TOTAL_SEC:
		clear()
		return
	_update_shards(delta)
	_push_shake(feedback)


func has_visible_work() -> bool:
	return _active


func get_elapsed() -> float:
	return _elapsed


func get_conceding_side() -> String:
	return _conceding_side


func get_breach_position() -> Vector2:
	return _breach_pos


func get_trigger_count() -> int:
	return _trigger_count


# 득점·서브 대기·라운드 재시작·리셋·취소 경계가 부른다(GRT-062).
func clear() -> void:
	_active = false
	_elapsed = 0.0
	_conceding_side = ""
	_force = 0.0
	for shard: Dictionary in _shards:
		shard["life"] = 0.0
	_shards.clear()


# 플레이필드 즉시 드로우 경로. 할당 없음 — 베이크 텍스처만 그린다.
func draw(canvas: Object, shake_offset: Vector2 = Vector2.ZERO) -> int:
	if not _active or canvas == null or not (canvas is CanvasItem):
		return 0
	var target: CanvasItem = canvas as CanvasItem
	var drawn: int = 0
	drawn += _draw_band(target, shake_offset)
	drawn += _draw_shards(target, shake_offset)
	return drawn


# 씰/디버그 관측면.
func get_debug_state() -> Dictionary:
	return {
		"active": _active,
		"elapsed": _elapsed,
		"conceding_side": _conceding_side,
		"breach_pos": _breach_pos,
		"normal": _normal,
		"force": _force,
		"shard_count": _shards.size(),
		"live_shards": _live_shard_count(),
		"trigger_count": _trigger_count,
		"serial": _serial,
	}


func _fill_shards() -> void:
	_shards.clear()
	# 안쪽(-법선)이 기준 방향이다: 빛이 필드 안으로 튀었다가 다시 밖으로 끌려 나간다.
	var inward: Vector2 = -_normal
	var base_angle: float = inward.angle()
	for index in range(SHARD_COUNT):
		var spread: float = _rng.randf_range(-SHARD_SPREAD_RAD, SHARD_SPREAD_RAD)
		# 공의 가로 진행 방향으로 부채를 살짝 기울인다(비스듬히 들어간 공은 비스듬히 터진다).
		var angle: float = base_angle + spread + _lateral_sign * 0.22
		var speed: float = _rng.randf_range(SHARD_SPEED_MIN, SHARD_SPEED_MAX) * _force
		var life: float = _rng.randf_range(SHARD_LIFE_MIN, SHARD_LIFE_MAX)
		_shards.append({
			"pos": _breach_pos + Vector2(_rng.randf_range(-7.0, 7.0), 0.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"life": life,
			"max_life": life,
			"radius": _rng.randf_range(SHARD_RADIUS_MIN, SHARD_RADIUS_MAX),
			"spin": _rng.randf_range(0.65, 1.0),
		})


func _update_shards(delta: float) -> void:
	if _shards.is_empty():
		return
	var drain: Vector2 = _normal * SHARD_DRAIN_ACCEL * delta
	for shard: Dictionary in _shards:
		var life: float = float(shard["life"])
		if life <= 0.0:
			continue
		var velocity: Vector2 = shard["vel"]
		velocity += drain
		shard["vel"] = velocity
		shard["pos"] = (shard["pos"] as Vector2) + velocity * delta
		shard["life"] = maxf(0.0, life - delta)


func _push_shake(feedback: Object) -> void:
	if feedback == null or not feedback.has_method("push_fixed_shake_offset"):
		return
	if _elapsed >= SHAKE_SEC:
		return
	# 결정적 단일 sin × 지수 감쇠. 난수 채널을 건드리지 않는다.
	var envelope: float = exp(-SHAKE_DECAY * _elapsed) * SHAKE_PEAK_PX * _force
	var swing: float = sin(TAU * SHAKE_FREQ_HZ * _elapsed)
	var direction: Vector2 = _normal + Vector2(_lateral_sign * SHAKE_LATERAL_RATIO, 0.0)
	feedback.push_fixed_shake_offset(direction.normalized() * envelope * swing)


func _draw_band(canvas: CanvasItem, shake_offset: Vector2) -> int:
	if _elapsed >= BAND_SEC:
		return 0
	var progress: float = clampf(_elapsed / BAND_SEC, 0.0, 1.0)
	# 첫 프레임부터 보여야 한다(한 프레임 공백 금지) — 바닥 0.12 를 깐 뒤 제곱 페이드.
	var alpha: float = maxf(0.12, pow(1.0 - progress, 1.8))
	var core: Color = _core_color()
	var halo: Color = _halo_color()
	var soot: Color = _soot_color()
	var origin: Vector2 = _breach_pos + shake_offset
	var drawn: int = 0
	# 교차점이 가장 밝고 골라인을 따라 좌우로 잦아드는 빛의 띠. 선을 쓰지 않는다.
	for index in range(BAND_NODES):
		var t: float = 0.0 if BAND_NODES <= 1 else float(index) / float(BAND_NODES - 1)
		var offset_x: float = (t - 0.5) * 2.0 * BAND_SPAN_PX * (0.45 + progress * 0.85)
		var taper: float = 1.0 - absf(t - 0.5) * 2.0
		taper = maxf(0.0, taper)
		var node_alpha: float = alpha * (0.22 + taper * 0.78)
		if node_alpha <= 0.01:
			continue
		var radius: float = (BAND_CORE_RADIUS_PX * (0.45 + taper * 0.55) * _force) / GLOW_VISIBLE_RATIO
		var node_center: Vector2 = origin + Vector2(offset_x, 0.0)
		# 그을음이 먼저, 빛이 그 위에. 어두운 바닥에서는 빛이, 밝은 한지 바닥에서는
		# 그을음이 대비를 만든다(둘 중 하나만으로는 한쪽 바닥에서 사라진다).
		ImpactFlareTextureCache.draw_glow(
			canvas, node_center, radius * SOOT_RADIUS_RATIO, soot, node_alpha * SOOT_ALPHA_RATIO
		)
		ImpactFlareTextureCache.draw_glow(
			canvas, node_center, radius, halo, node_alpha * 0.92
		)
		drawn += 2
	# 교차점의 심: 흰 스파클 + 방사 버스트. 실점 지점이 어디였는지가 한 점으로 읽힌다.
	ImpactFlareTextureCache.draw_glow(
		canvas,
		origin,
		BAND_CORE_RADIUS_PX * 1.9 * _force * SOOT_RADIUS_RATIO / GLOW_VISIBLE_RATIO,
		soot,
		alpha * SOOT_ALPHA_RATIO * 1.15
	)
	ImpactFlareTextureCache.draw_burst(
		canvas, origin, BAND_CORE_RADIUS_PX * 1.9 * _force, halo, alpha * 0.5
	)
	ImpactFlareTextureCache.draw_sparkle(
		canvas, origin, BAND_CORE_RADIUS_PX * 0.82 * _force, core, alpha * 0.88
	)
	return drawn + 3


func _draw_shards(canvas: CanvasItem, shake_offset: Vector2) -> int:
	if _shards.is_empty():
		return 0
	var core: Color = _core_color()
	var halo: Color = _halo_color()
	var soot: Color = _soot_color()
	var drawn: int = 0
	for shard: Dictionary in _shards:
		var life: float = float(shard["life"])
		if life <= 0.0:
			continue
		var max_life: float = maxf(0.001, float(shard["max_life"]))
		var remain: float = clampf(life / max_life, 0.0, 1.0)
		var alpha: float = remain * remain
		if alpha <= 0.01:
			continue
		var pos: Vector2 = (shard["pos"] as Vector2) + shake_offset
		var radius: float = float(shard["radius"]) * (0.55 + remain * 0.65)
		ImpactFlareTextureCache.draw_glow(
			canvas, pos, radius * SOOT_RADIUS_RATIO / GLOW_VISIBLE_RATIO, soot, alpha * SOOT_ALPHA_RATIO
		)
		ImpactFlareTextureCache.draw_glow(canvas, pos, radius / GLOW_VISIBLE_RATIO, halo, alpha * 0.72)
		ImpactFlareTextureCache.draw_sparkle(
			canvas, pos, radius * float(shard["spin"]) * 0.62, core, alpha * 0.85
		)
		drawn += 3
	return drawn


func _live_shard_count() -> int:
	var count: int = 0
	for shard: Dictionary in _shards:
		if float(shard["life"]) > 0.0:
			count += 1
	return count


func _core_color() -> Color:
	return PLAYER_EMBER_CORE if _conceding_side == "player" else BOSS_EMBER_CORE


# 두 불씨의 헤일로는 휘도가 다르다(플레이어 파랑 0.55 vs 보스 진홍 0.30). 상수를 그대로
# 그리면 같은 반경·같은 알파인데도 보스 쪽 파단이 실창에서 45% 적게 읽혔다(실측:
# lit 630 vs 1129). 어느 쪽이 실점했든 읽히는 양은 같아야 하므로, 색상(정체성)은 두고
# 밝기만 자기 불씨의 심 쪽으로 끌어올려 공통 목표 휘도에 맞춘다.
# 상수 자체는 미니 불씨 줄과 일치한 채로 남는다(인과 색 씰은 상수를 본다).
func _halo_color() -> Color:
	var halo: Color = PLAYER_EMBER_HALO if _conceding_side == "player" else BOSS_EMBER_HALO
	var halo_luminance: float = _luminance(halo)
	if halo_luminance >= HALO_TARGET_LUMINANCE:
		return halo
	var core: Color = _core_color()
	var core_luminance: float = _luminance(core)
	if core_luminance <= halo_luminance + 0.001:
		return halo
	var blend: float = clampf(
		(HALO_TARGET_LUMINANCE - halo_luminance) / (core_luminance - halo_luminance),
		0.0,
		1.0
	)
	return halo.lerp(core, blend)


# 그을음: 같은 색상의 먹빛. 밝은 한지 바닥에서 대비를 만드는 유일한 성분이다
# (밝은 바닥에서는 빛을 밝게 할수록 대비가 줄어든다 — 실창 실측으로 확인).
func _soot_color() -> Color:
	var halo: Color = _halo_color()
	return Color(halo.r * SOOT_TINT, halo.g * SOOT_TINT, halo.b * SOOT_TINT)


func _luminance(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
