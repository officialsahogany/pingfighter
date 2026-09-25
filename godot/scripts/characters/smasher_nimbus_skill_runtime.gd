extends RefCounted

# 근두운비행 초식 3장(피드백26-2, 2026-09-16, 사용자 설계):
# 비행 중 기존 초식 슬롯은 쓸 수 없고(동전 뒤집기로 슬롯이 바뀜) 대신 3장이 열린다.
#   천뢰반격(수호령 벼락여우 3성) = 좌클릭 빠르게 2번, 기력 80, 쿨 3초. 궤도 조건 없이 공 위치에 즉시 낙뢰.
#   뇌령주(벼락여우 3성)          = 우클릭 1번,      기력 120, 쿨 6초. 한미량(근두운) 위치에서 위로 직선.
#   운폭낙하                       = S 두 번 탭,     기력 0.  지상으로 내려와 구름장막을 펴고 비행을 끝낸다
#                                     (비행당 1회 = 발동이 곧 비행 종료라 사실상 항상 사용 가능. 30초 쿨은 표시값).
# 소유권: 입력·기력 차감은 조작 경로(smasher_nimbus_ride_state.update_input)가, 실제 발사·갱신·그리기는
# 이펙트 경로(update_effects, owner/registry 가 있는 프레임 뒤쪽)가 맡는다. 발사 요청은 명령 버퍼(_pending)로
# 넘긴다(GRT-050: 막힌 게이트는 입력을 버리지 않고 미룬다). 벼락여우 스킬 런타임을 그대로 빌려 3성 수치로 쏜다.
const ThunderOrbSkill := preload("res://scripts/lingpet/lingpet_thunder_orb_skill.gd")
const SolarBoltSkill := preload("res://scripts/lingpet/lingpet_solar_bolt_skill.gd")
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LaunchFeedbackRouter := preload("res://scripts/lingpet/lingpet_skill_launch_feedback_router.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const SOLAR_BOLT := "nimbus_solar_bolt"
const THUNDER_ORB := "nimbus_thunder_orb"
const CLOUD_DROP := "nimbus_cloud_drop"
# 피드백28 C8(2026-09-17): 비행 중 A A / D D 활주도 카드로 보인다(3번째). 기력 대신 활주 1칸을 쓴다.
# 사용자 2026-09-25 "활주 토큰으로 쓰는 기술이라 따로 쿨타임을 두지 않는 게 좋다": 쿨 5초 → 0(활주 칸 수가 유일한 제한).
const GLIDE_DASH := "nimbus_glide_dash"
const GLIDE_DASH_DASH_TOKEN_COST := 1
const CARD_ORDER: Array[String] = [SOLAR_BOLT, THUNDER_ORB, GLIDE_DASH, CLOUD_DROP]
# 실플레이 9차(2026-09-16): 천뢰반격은 벼락여우 1성과 같게(후속 낙뢰 없음), 뇌령주는 3성.
const SOLAR_BOLT_LEVEL := 1
const THUNDER_ORB_LEVEL := 3
const SKILL_LEVEL := THUNDER_ORB_LEVEL
# 수호령 뇌령주는 바닥(≈700)에서 출발해 폭발 고도(65)까지 ~635px 를 날며 감속한다. 근두운은 훨씬 위에서 쏘므로
# 같은 속도면 감속을 보기도 전에 터진다 → 남은 거리 비율로 속도를 줄여 "빠르게 → 천천히 → 폭발" 을 보존한다.
const THUNDER_ORB_REFERENCE_CLIMB := 635.0
const THUNDER_ORB_MIN_SPEED_SCALE := 0.35
const FOX_PET_ID := "lumion"
const FLIP_MSEC := 320
const CARDS := {
	SOLAR_BOLT: {
		"name": SOLAR_BOLT, "korean": "천뢰반격", "cost": 80.0, "cooldown": 3.0,
		"color": Color(0.98, 0.86, 0.35),
		"description": "근두운 위에서 벼락여우의 천뢰를 불러 공에 낙뢰를 내립니다.\n공은 속도를 보존한 채 보스 쪽으로 되받아쳐집니다(벼락여우 1성).",
		"how_to_use": "비행 중 좌클릭",
		"motion_hint": "황금빛 낙뢰가 공을 때려 위로 되돌림",
		"effect_type": "nimbus_solar_bolt",
	},
	THUNDER_ORB: {
		"name": THUNDER_ORB, "korean": "뇌령주", "cost": 120.0, "cooldown": 6.0,
		"color": Color(0.55, 0.78, 1.0),
		"description": "근두운 위에서 벼락여우의 뇌령주를 위로 쏘아 올립니다.\n뇌구는 처음 빠르게 날아간 뒤 느려지고, 상대 진영에서 폭발해 닿은 보스를 감전시킵니다(3성: 미니 스파크 5회).",
		"how_to_use": "비행 중 우클릭",
		"motion_hint": "푸른 뇌구를 직선으로 발사",
		"effect_type": "nimbus_thunder_orb",
	},
	GLIDE_DASH: {
		"name": GLIDE_DASH, "korean": "근두운활주", "cost": 0.0, "cooldown": 0.0, "show_cooldown": false, "dash_token_cost": GLIDE_DASH_DASH_TOKEN_COST,
		"color": Color(0.88, 0.94, 1.0),
		"description": "비행 중 누른 방향으로 근두운을 미끄러뜨립니다.\n기력 대신 활주 1칸을 소모하며 쿨타임이 없고, 벽에 닿으면 멈춥니다.",
		"how_to_use": "비행 중 A 두 번 또는 D 두 번 탭",
		"motion_hint": "구름을 타고 옆으로 활주",
		"effect_type": "nimbus_glide_dash",
	},
	CLOUD_DROP: {
		"name": CLOUD_DROP, "korean": "운폭낙하", "cost": 0.0, "cooldown": 30.0,
		"color": Color(0.80, 0.92, 1.0),
		"description": "빠르게 지상으로 내려와 구름장막을 발산하고 근두운비행을 종료합니다.\n구름장막은 흩어질 때까지 공을 되받아치고, 공이 닿은 곳만 흩어집니다.",
		"how_to_use": "비행 중 S 두 번 탭",
		"motion_hint": "급강하 뒤 구름 파동",
		"effect_type": "nimbus_cloud_drop",
	},
}
const HUD_ICON_PATHS := {
	SOLAR_BOLT: "res://assets/sprites/skills/smasher_nimbus_solar_bolt_skill_orb.png",
	THUNDER_ORB: "res://assets/sprites/skills/smasher_nimbus_thunder_orb_skill_orb.png",
	GLIDE_DASH: "res://assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png",
	CLOUD_DROP: "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png",
}

var thunder_orb: RefCounted = ThunderOrbSkill.new()
var solar_bolt: RefCounted = SolarBoltSkill.new()
var _launch_feedback: RefCounted = LaunchFeedbackRouter.new()
var _launch_feedback_count: Dictionary = {}
var _card_mode := false
var _flip_started_msec := -1
var _cooldown_until: Dictionary = {}
# 이륙(LAUNCH) 부유 동안 남은 비율(1 → 0). 근두운 상태가 매 조작 틱에 넣는다. 0 보다 크면 카드 4장 모두 못 쓰고 HUD 는 이 비율로
# 짧은 쿨 링을 돌린다(사용자 2026-09-25 "근두운비행 부유하는 동안 초식구슬에 짧게 쿨타임 링").
var _launch_lock_ratio := 0.0
var _pending: Array[Dictionary] = []
var _cast_counts: Dictionary = {}
var _hud_snapshot_cache: Dictionary = {}
var _hud_snapshot_base_id := 0
var _hud_snapshot_language := ""


func reset() -> void:
	thunder_orb.reset()
	solar_bolt.reset()
	_card_mode = false
	_flip_started_msec = -1
	_cooldown_until.clear()
	_launch_lock_ratio = 0.0
	_pending.clear()


func reset_round() -> void:
	# 라운드 전환: 날아가던 뇌구/낙뢰 잔상은 지우되 카드 모드(비행)는 nimbus 상태가 소유한다.
	thunder_orb.reset()
	solar_bolt.reset()
	_pending.clear()


func prewarm() -> void:
	thunder_orb.prewarm()
	solar_bolt.prewarm()


func prewarm_assets_step() -> bool:
	prewarm()
	return true


# ---- 카드 모드(비행 중) ------------------------------------------------------------------------

func begin_card_mode(current_msec: int) -> void:
	if _card_mode:
		return
	_card_mode = true
	_flip_started_msec = current_msec
	_cooldown_until.clear()


func end_card_mode(current_msec: int) -> void:
	_launch_lock_ratio = 0.0
	if not _card_mode:
		return
	_card_mode = false
	_flip_started_msec = current_msec


func set_launch_lock_ratio(ratio: float) -> void:
	_launch_lock_ratio = clampf(ratio, 0.0, 1.0) if _card_mode else 0.0


func get_launch_lock_ratio() -> float:
	return _launch_lock_ratio


func is_card_mode() -> bool:
	return _card_mode


# HUD 가 카드 면을 보여줄지: 카드 모드면 뒤집기 후반부터, 착지 뒤집기면 전반까지 카드 면.
func is_hud_showing_cards(current_msec: int) -> bool:
	var progress := get_flip_progress(current_msec)
	if progress < 0.0:
		return _card_mode
	return _card_mode == (progress >= 0.5)


# HUD/툴팁 공용: 카드 면이면 카드 스냅샷, 아니면 장착 스냅샷 그대로.
static func resolve_hud_snapshot(registry: Object, base_snapshot: Dictionary, current_msec: int) -> Dictionary:
	if registry == null or not registry.has_method("get_cached_instance"):
		return base_snapshot
	var runtime: Object = registry.get_cached_instance("smasher_nimbus_skill_runtime")
	if runtime == null or not runtime.has_method("is_hud_showing_cards") or not bool(runtime.is_hud_showing_cards(current_msec)):
		return base_snapshot
	return runtime.build_hud_snapshot(base_snapshot)


# 동전 뒤집기 진행도(0..1). 뒤집기 중이 아니면 -1. 앞뒤 어느 쪽으로든 같은 곡선.
func get_flip_progress(current_msec: int) -> float:
	if _flip_started_msec < 0:
		return -1.0
	var elapsed := current_msec - _flip_started_msec
	if elapsed < 0 or elapsed >= FLIP_MSEC:
		return -1.0
	return float(elapsed) / float(FLIP_MSEC)


static func get_card_cost(card: String) -> float:
	return float(CARDS.get(card, {}).get("cost", 0.0))


static func get_card_cooldown(card: String) -> float:
	return float(CARDS.get(card, {}).get("cooldown", 0.0))


static func get_card_dash_token_cost(card: String) -> int:
	return int(CARDS.get(card, {}).get("dash_token_cost", 0))


func get_cooldown_remaining_seconds(card: String, current_msec: int) -> float:
	return maxf(0.0, float(int(_cooldown_until.get(card, 0)) - current_msec) / 1000.0)


func get_cooldown_ratio(card: String, current_msec: int) -> float:
	var total := get_card_cooldown(card)
	if total <= 0.0:
		return 0.0
	return clampf(get_cooldown_remaining_seconds(card, current_msec) / total, 0.0, 1.0)


func can_cast(card: String, current_msec: int, special_gauge: float) -> bool:
	if not _card_mode or not CARDS.has(card) or _launch_lock_ratio > 0.0:
		return false
	if card == CLOUD_DROP:
		return true
	# 근두운활주는 기력 비용 0(활주 칸은 호출자인 근두운 상태가 dash_state 로 확인·소모한다) → 쿨만 본다.
	return get_cooldown_remaining_seconds(card, current_msec) <= 0.0 and special_gauge >= get_card_cost(card)


# 조작 경로에서 부른다. 기력 비용을 돌려주고(호출자가 차감) 발사는 이펙트 경로로 미룬다.
func request_cast(card: String, current_msec: int, origin: Vector2) -> float:
	if card == CLOUD_DROP or card == GLIDE_DASH:
		_cast_counts[card] = int(_cast_counts.get(card, 0)) + 1
		_cooldown_until[card] = current_msec + int(get_card_cooldown(card) * 1000.0)
		return 0.0
	_cooldown_until[card] = current_msec + int(get_card_cooldown(card) * 1000.0)
	_pending.append({"card": card, "origin": origin, "msec": current_msec})
	_cast_counts[card] = int(_cast_counts.get(card, 0)) + 1
	return get_card_cost(card)


func get_cast_count(card: String) -> int:
	return int(_cast_counts.get(card, 0))


func get_pending_count() -> int:
	return _pending.size()


# ---- 이펙트 경로 -------------------------------------------------------------------------------

func needs_effect_update() -> bool:
	return not _pending.is_empty() or thunder_orb.is_active() or thunder_orb.has_visible_effects() \
		or solar_bolt.is_active() or solar_bolt.has_visible_effects()


func update_effects(fps_scale: float, context: Dictionary, _effect_deps: Dictionary = {}) -> void:
	var owner: Object = context.get("owner", null)
	var registry: Object = context.get("registry", null)
	if owner != null:
		_flush_pending(owner, registry)
	var delta := maxf(0.0, fps_scale) / 60.0
	if thunder_orb.is_active() or thunder_orb.has_visible_effects():
		thunder_orb.update(delta, owner, registry)
	if solar_bolt.is_active() or solar_bolt.has_visible_effects():
		solar_bolt.update(delta, owner, registry, _solar_bolt_context(registry))


func _flush_pending(owner: Object, registry: Object) -> void:
	if _pending.is_empty():
		return
	var requests := _pending.duplicate()
	_pending.clear()
	for request in requests:
		var origin: Vector2 = request.get("origin", Vector2.ZERO)
		match str(request.get("card", "")):
			THUNDER_ORB:
				var context := _thunder_orb_context()
				context["speed_scale"] = thunder_orb_speed_scale(origin.y, owner)
				thunder_orb.launch(origin, owner, context)
				_play_launch_feedback("lumion_thunder_orb", registry)
			SOLAR_BOLT:
				var context := _solar_bolt_context(registry)
				context["origin"] = origin
				if solar_bolt.launch(origin, owner, context):
					_play_launch_feedback("lumion_solar_bolt", registry)


# 발사 즉시 수호령과 같은 발사음(뇌령주 shot / 천뢰반격 strike). 벼락여우 런타임 호스트의 launch_feedback_router 와 같은 표.
func _play_launch_feedback(skill_id: String, registry: Object) -> void:
	_launch_feedback_count[skill_id] = int(_launch_feedback_count.get(skill_id, 0)) + 1
	if registry != null:
		_launch_feedback.trigger(skill_id, registry)


func get_launch_feedback_count(skill_id: String) -> int:
	return int(_launch_feedback_count.get(skill_id, 0))


# 발사 고도에서 폭발 고도까지의 거리 / 수호령 기준 거리(635). 하한 0.35.
static func thunder_orb_speed_scale(origin_y: float, owner: Object) -> float:
	var target_y: float = ThunderOrbSkill.TARGET_Y_TOP
	if owner != null:
		var wall_y: float = float(owner.get("boss_wall_y")) if owner.get("boss_wall_y") != null else target_y
		target_y = clampf(maxf(target_y, wall_y), ThunderOrbSkill.ORB_RADIUS, PlayfieldWidthPolicy.PLAYFIELD_HEIGHT * 0.35)
	var climb := maxf(0.0, origin_y - target_y)
	return clampf(climb / THUNDER_ORB_REFERENCE_CLIMB, THUNDER_ORB_MIN_SPEED_SCALE, 1.0)


func _thunder_orb_context() -> Dictionary:
	var spec: Dictionary = _fox_skill_spec("lumion_thunder_orb")
	return {
		"active_skill_level": THUNDER_ORB_LEVEL,
		"stun_duration_seconds": float(LingpetCatalog.resolve_level_array_value(spec.get("stun_duration_seconds_by_level", [0.8, 1.152, 1.6]), THUNDER_ORB_LEVEL, 1.6)),
		"explosion_radius": float(LingpetCatalog.resolve_level_array_value(spec.get("explosion_radius_by_level", [136.0, 150.96, 170.0]), THUNDER_ORB_LEVEL, 170.0)),
	}


func _solar_bolt_context(registry: Object) -> Dictionary:
	var spec: Dictionary = _fox_skill_spec("lumion_solar_bolt")
	var context := {"active_skill_level": SOLAR_BOLT_LEVEL, "refire_chance_pct": float(spec.get("refire_chance_pct", 50.0))}
	if registry != null:
		context["registry"] = registry
	return context


static func _fox_skill_spec(skill_id: String) -> Dictionary:
	var pet: Dictionary = LingpetCatalog.get_entry(FOX_PET_ID)
	for entry in pet.get("active_skill_pool", []):
		if entry is Dictionary and str(entry.get("id", "")) == skill_id:
			return entry
	return {}


func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	if thunder_orb.has_visible_effects():
		thunder_orb.draw(canvas, shake_offset)
	if solar_bolt.has_visible_effects():
		solar_bolt.draw(canvas, shake_offset)


func has_visible_effects() -> bool:
	return thunder_orb.has_visible_effects() or solar_bolt.has_visible_effects()


# ---- HUD ---------------------------------------------------------------------------------------

# 비행 중 초식구슬 HUD 용 스냅샷: 장착 초식 5칸 대신 카드 3장. 비용/색/쿨/설명을 같은 키 규약으로 덧붙인다.
# base 스냅샷(장착 초식) 자체는 건드리지 않는다(payload·툴팁 등 다른 소비자는 실제 장착을 본다).
func build_hud_snapshot(base: Dictionary) -> Dictionary:
	var language := LanguageSettings.get_language()
	var base_id := hash([base.get("equipped_skills", []), base.get("max_slots", 5), base.get("cooldown_multiplier", 1.0)])
	if not _hud_snapshot_cache.is_empty() and _hud_snapshot_base_id == base_id and _hud_snapshot_language == language:
		return _hud_snapshot_cache
	var snapshot := base.duplicate()
	snapshot["equipped_skills"] = CARD_ORDER.duplicate()
	var costs: Dictionary = (base.get("skill_costs", {}) as Dictionary).duplicate()
	var colors: Dictionary = (base.get("skill_colors", {}) as Dictionary).duplicate()
	var cooldowns: Dictionary = (base.get("cooldown_seconds", {}) as Dictionary).duplicate()
	var data: Dictionary = (base.get("skill_data", {}) as Dictionary).duplicate()
	for card in CARD_ORDER:
		var spec: Dictionary = CARDS[card]
		costs[card] = float(spec.cost)
		colors[card] = spec.color
		cooldowns[card] = float(spec.cooldown)
		var entry: Dictionary = spec.duplicate()
		entry["korean"] = LanguageSettings.translate_text(str(spec.korean))
		entry["description"] = LanguageSettings.translate_text(str(spec.description))
		entry["how_to_use"] = LanguageSettings.translate_text(str(spec.how_to_use))
		data[card] = entry
	snapshot["skill_costs"] = costs
	snapshot["skill_colors"] = colors
	snapshot["cooldown_seconds"] = cooldowns
	snapshot["skill_data"] = data
	snapshot["nimbus_card_mode"] = true
	_hud_snapshot_cache = snapshot
	_hud_snapshot_base_id = base_id
	_hud_snapshot_language = language
	return snapshot


# 카드 자기 쿨과 이륙 부유 잠금 중 큰 쪽. 부유 동안은 쿨이 없는 카드(활주·운폭낙하)도 남은 이륙만큼 링이 돈다.
func get_hud_cooldown_ratios(current_msec: int) -> Dictionary:
	var ratios := {}
	for card in CARD_ORDER:
		ratios[card] = maxf(get_cooldown_ratio(card, current_msec), _launch_lock_ratio)
	return ratios


# dash_token_ready: 근두운활주는 기력이 아니라 활주 칸을 쓴다(피드백28 C8). HUD 는 dash 스냅샷에서 넘긴다.
func get_hud_ready_overrides(current_msec: int, special_gauge: float, dash_token_ready: bool = true) -> Dictionary:
	var ready := {}
	for card in CARD_ORDER:
		ready[card] = can_cast(card, current_msec, special_gauge) and (card != GLIDE_DASH or dash_token_ready)
	return ready
