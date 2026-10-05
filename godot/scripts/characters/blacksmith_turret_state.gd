extends RefCounted

## 벼리 화차(2026-10-06 1차, 사용자 "건설은 원본 발토르랑 동일하게 하고. 건설 hud열기 랑 키입력도 동일하게").
## 원본 PingFighter 발토르 포탑 건설을 옮긴다:
## - 아무것도 짓지 않은 채 ↓/S 또는 우클릭을 30프레임 누르면 건설 HUD 가 열린다(원본 185600-185745).
## - HUD 에서 1·숫자패드1·아이콘 좌클릭 = 화차 청사진을 발밑에 놓는다. ↓/S·ESC·우클릭 = 닫기.
## - 청사진 70px 안에서 ↓/우클릭을 누르고 있으면 망치질로 기력을 초당 45씩 넣어 220 이 되면 완공한다
##   (원본 handle_blacksmith_turret_input 52677-52887).
## - 1레벨 화차: 보스를 조준하고 300프레임마다 유도 미사일을 쏜다. 미사일은 보스를 기절시키고 밀어내며,
##   보스가 친 공을 몸으로 받아 위로 돌려보내고 그때마다 체력 3 중 1 을 잃는다(원본 57675-58364).
## - 득점(라운드)이 바뀌어도 화차와 청사진은 남는다. 미사일·HUD·망치질만 접는다.
## 시간은 원본 60fps 프레임 단위를 delta x 60 으로 옮긴다(물리 72Hz). 강화·오버드라이브·과열·
## 수동 발사·금화 드랍은 다음 조각이다.
## 그림은 고려청자 화차(2026-10-06 리디자인, blacksmith_turret_renderer.gd): 총통 다발이 보스를 겨누고 신기전을
## 쏜다. 광택·옥빛 기운은 이 상태의 연출 시계(_glow_clock)로 돈다.

const BlacksmithTurretRenderer := preload("res://scripts/characters/blacksmith_turret_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const SKILL_ID := "blacksmith_turret"
const STATUS_SOURCE := "blacksmith_turret"
const ORIGINAL_FPS := 60.0
const BUILD_TIME := 220.0
const GAUGE_DRAIN_PER_SEC := 45.0
const BUILD_RADIUS := 70.0
const BUILD_MENU_HOLD_FRAMES := 30.0
# 72Hz 에서 36틱 x (60/72) 가 부동소수로 29.99999 가 되어 한 틱 늦지 않게 한다.
const FRAME_EPSILON := 0.0001
const BLUEPRINT_SIZE := BlacksmithTurretRenderer.BLUEPRINT_SIZE
const TURRET_SIZE := BlacksmithTurretRenderer.TURRET_SIZE
const GROUND_GAP := 5.0
const COLLISION_EXTRA_TOP := 44.0
const BASE_HP := 3
const FIRE_INTERVAL_FRAMES := 300.0
const AIM_LERP := 0.18
const RECOIL_FRAMES := 12.0
const RECOIL_DISTANCE := 4.8
const PROJECTILE_RADIUS := 12.0
const MISSILE_SPEED := 8.5
const MISSILE_TURN_RATE := 0.12
const MISSILE_LIFE_FRAMES := 360.0
const MISSILE_ACCEL := 0.12
const MISSILE_MAX_SPEED := 24.0
const MISSILE_GRACE_FRAMES := 6.0
const MISSILE_SPAWN_GAP := 2.0
# 원본: 기절 별 6프레임 + 넉백 타이머 6프레임 동안 0.85배씩 줄고, 그 뒤 기절 분기가 남은 속도를 6프레임 더 쓴다.
# 공용 상태 효과로는 12프레임 기절 + 같은 12프레임 넉백(0.85배 감쇠, 총 약 190px)으로 옮긴다.
const BOSS_STUN_FRAMES := 12.0
const BOSS_KNOCKBACK_SPEED := 200.0 / 6.0
const BOSS_KNOCKBACK_DECAY := 0.85
const BALL_BOUNCE_MIN_SPEED := 7.0
const BALL_BOUNCE_X_DAMP := 0.6
const BALL_BOUNCE_GAP := 4.0
const HAMMER_SWING_DURATION := 36.0
# 원본 망치 위상은 짝수 프레임 +2, 홀수 프레임 +1 (평균 1.5).
const HAMMER_PHASE_PER_FRAME := 1.5
# 망치질 동안 벼리 공격 시트(4x4 16칸)에서 드는 칸 2-5 → 내려치는 칸 6-9 를 망치 위상으로 돈다.
const HAMMER_SHEET_FRAMES := [2, 3, 4, 5, 6, 7, 8, 9]
const SMOKE_INTERVAL_FRAMES := 4.0
const MAX_SMOKE_PUFFS := 40
const WELD_SPARK_BLINK_MSEC := 120
const HIT_FLASH_FRAMES := 10.0
# 연출 시계 되감기 길이: 광택(180)·기운(150)·반짝임(96) 주기의 공배수라 되감을 때 튀지 않는다.
const GLOW_CLOCK_WRAP := 7200.0
const CELADON_SHARD_COLOR := Color8(176, 232, 212)
const GILT_SPARK_COLOR := Color8(255, 214, 120)
# 건설 HUD 는 벼리 머리 위(패들 위쪽 끝에서 이만큼 위)에 뜬다.
const MENU_ICON_RAISE := 100.0
const MENU_ICON_MIN_CENTER_Y := 60.0
const TURRET_LABELS := {
	"en": "Hwacha",
	"zh": "火车炮台",
	"ja": "火車",
	"es": "Hwacha",
	"pt-BR": "Hwacha",
	"ru": "Хвача",
}

var menu_open := false
var blueprint_active := false
var blueprint_rect := Rect2()
var build_progress := 0.0
var turret_active := false
var turret_rect := Rect2()
var turret_hp := 0
var fire_timer := 0.0
var display_angle := -PI * 0.5
var recoil_timer := 0.0
var recoil_offset := 0.0
var missiles: Array[Dictionary] = []
var hammer_active := false
var hammer_phase := 0.0
var hammer_side := 1

var _down_hold_frames := 0.0
var _down_first_lock := false
var _last_build_down := false
var _last_left := false
var _last_right := false
var _partial_drain := 0.0
var _smoke_timer := 0.0
var _hit_flash := 0.0
var _glow_clock := 0.0
var _smoke_puffs: Array[Dictionary] = []
var _audio_ref: Object = null
var _impact_effects_ref: Object = null
var _player_pos := Vector2(302.5, 700.0)
var _player_size := Vector2(155.0, 50.0)
var _field_width := 760.0
var _field_height := 750.0
var _menu_pointer := Vector2(-10000.0, -10000.0)
var _menu_label := "화차"
var _menu_label_language := ""
# 효과 갱신은 공이 없거나 서브 대기면 매 틱 반복음을 모두 끈다(battle_effects_update_controller._is_loop_audio_allowed).
# 같은 조건에서 망치 소리를 다시 켜면 틱마다 끊겼다 켜지므로 그때는 일시정지로 둔다.
var _loop_audio_ok := true
var _fx_rng := RandomNumberGenerator.new()
var _view: Dictionary = {}


func _init() -> void:
	# 청자 화차 텍스처와 사각 메시는 모듈이 만들어지는 부트 예열에서 한 번 읽고 굽는다(GRT-003).
	BlacksmithTurretRenderer.prewarm()
	# 연출 난수는 게임플레이 난수와 따로 돈다(AGENTS: presentation randomness).
	_fx_rng.seed = 0x7A11E5


func reset() -> void:
	menu_open = false
	blueprint_active = false
	blueprint_rect = Rect2()
	build_progress = 0.0
	_partial_drain = 0.0
	turret_active = false
	turret_rect = Rect2()
	turret_hp = 0
	fire_timer = 0.0
	display_angle = -PI * 0.5
	recoil_timer = 0.0
	recoil_offset = 0.0
	_hit_flash = 0.0
	_clear_transient()


# 득점·서브 대기·재시작: 화차와 청사진(진행도 포함)은 남기고 날아가던 미사일·HUD·망치질만 접는다(원본).
func reset_round(_deps: Dictionary = {}) -> void:
	_clear_transient()


func force_close_for_character_skill_lock() -> void:
	_clear_transient()


func _clear_transient() -> void:
	menu_open = false
	missiles.clear()
	_smoke_puffs.clear()
	_set_hammer(false)
	_down_hold_frames = 0.0
	_down_first_lock = false
	_last_build_down = false
	_last_left = false
	_last_right = false
	_smoke_timer = 0.0
	_menu_pointer = Vector2(-10000.0, -10000.0)
	_sync_construction_audio(0)


# 플레이어 조작 경로(blacksmith_player_controller)가 물리 프레임마다 한 번 부른다. 입력·건설·화차·미사일이
# 모두 이 한 곳에서 돈다(GRT-018: 타이머마다 갱신 경로 하나).
func update_control(
	delta: float,
	input_snapshot: Dictionary,
	special_gauge: float,
	player_pos: Vector2,
	config: Dictionary,
	deps: Dictionary
) -> Dictionary:
	_player_pos = player_pos
	_player_size = Vector2(
		maxf(1.0, float(config.get("paddle_width", _player_size.x))),
		maxf(1.0, float(config.get("paddle_height", _player_size.y)))
	)
	_field_width = maxf(1.0, float(config.get("play_right", config.get("width", _field_width))))
	_field_height = maxf(1.0, float(config.get("height", _field_height)))
	if deps.get("audio", null) != null:
		_audio_ref = deps.get("audio", null)
	if deps.get("impact_effects", null) != null:
		_impact_effects_ref = deps.get("impact_effects", null)
	var step := maxf(0.0, delta * ORIGINAL_FPS)
	_glow_clock = fmod(_glow_clock + step, GLOW_CLOCK_WRAP)
	_loop_audio_ok = bool(config.get("ball_active", true))
	var gauge := special_gauge
	var input_locked := bool(config.get("player_skill_input_locked", false))
	var horn_locked := bool(config.get("horn_strawberry_skill_input_locked", false))
	if horn_locked and menu_open:
		close_build_menu()
	var down_raw := bool(input_snapshot.get("down_pressed", false))
	var secondary := bool(input_snapshot.get("mouse_right_pressed", input_snapshot.get("secondary_action_pressed", false)))
	var left := bool(input_snapshot.get("left_pressed", false))
	var right := bool(input_snapshot.get("right_pressed", false))
	var build_down := (down_raw or secondary) and not input_locked and not horn_locked
	var down_just := build_down and not _last_build_down
	_update_down_first_lock(build_down, down_just, secondary and not input_locked, left, right)
	_last_build_down = build_down
	_last_left = left
	_last_right = right
	var shield_raised := _is_shield_raised(deps)
	var serve_wait := _is_waiting_for_serve(deps, config)
	# 건설 HUD 열기: 아무것도 짓지 않았을 때만 연다. 서브 대기 중에는 원본도 청사진을 못 놓아서 열지 않는다.
	if build_down:
		if shield_raised or menu_open or serve_wait:
			_down_hold_frames = 0.0
		elif turret_active:
			_down_hold_frames = 0.0
		elif can_open_build_menu():
			_down_hold_frames += step
			if _down_hold_frames >= BUILD_MENU_HOLD_FRAMES - FRAME_EPSILON:
				open_build_menu()
				down_just = false
		else:
			_down_hold_frames = 0.0
	else:
		_down_hold_frames = 0.0
	if menu_open or shield_raised or input_locked or horn_locked or serve_wait:
		_set_hammer(false)
		_sync_construction_audio(1 if blueprint_active and not menu_open and not serve_wait else 0)
	else:
		gauge = _update_build(build_down, step, gauge)
	_update_turret(step, config, deps)
	_update_smoke(step)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - step)
	return {"special_gauge": gauge}


func _update_down_first_lock(build_down: bool, down_just: bool, secondary: bool, left: bool, right: bool) -> void:
	# 원본 ↓ 선입력 락: 방향키 없이 ↓(우클릭)가 먼저 눌리면 활주를 막아 망치질 자리로 걸어갈 수 있게 하고,
	# 우클릭을 누른 채 방향키를 처음 누를 때도 막는다. ↓와 우클릭을 모두 떼면 풀린다.
	var left_just := left and not _last_left
	var right_just := right and not _last_right
	if down_just and not left and not right:
		_down_first_lock = true
	elif (left_just or right_just) and secondary and not down_just:
		_down_first_lock = true
	elif not build_down and not secondary:
		_down_first_lock = false


func _update_build(build_down: bool, step: float, special_gauge: float) -> float:
	var gauge := special_gauge
	var construction_active := false
	var engaged := false
	if blueprint_active and not turret_active:
		if build_down and gauge > 0.0:
			var distance := absf(_get_player_center_x() - blueprint_rect.get_center().x)
			if distance <= BUILD_RADIUS:
				engaged = true
				if not hammer_active:
					hammer_phase = 0.0
				_set_hammer(true)
				hammer_phase = fmod(hammer_phase + HAMMER_PHASE_PER_FRAME * step, HAMMER_SWING_DURATION)
				hammer_side = -1 if blueprint_rect.get_center().x < _get_player_center_x() - 1.0 else 1
				construction_active = true
				_partial_drain += GAUGE_DRAIN_PER_SEC / ORIGINAL_FPS * step
				var units := floorf(_partial_drain)
				if units > 0.0:
					var actual := minf(units, gauge)
					if actual > 0.0:
						gauge -= actual
						_partial_drain -= actual
						build_progress = minf(BUILD_TIME, build_progress + actual)
						_smoke_timer -= step
						if _smoke_timer <= 0.0:
							_smoke_timer += SMOKE_INTERVAL_FRAMES
							# 먼지는 청자 형상이 채워지는 가장자리에서 오른다.
							var fill_y := blueprint_rect.end.y - BlacksmithTurretRenderer.get_construction_height() * build_progress / BUILD_TIME
							_spawn_smoke(Vector2(blueprint_rect.get_center().x + _fx_rng.randf_range(-8.0, 8.0), fill_y + _fx_rng.randf_range(-4.0, 4.0)), 2, 8.0)
						if build_progress >= BUILD_TIME:
							_complete_turret()
							return gauge
	if not engaged:
		_set_hammer(false)
	if construction_active:
		_sync_construction_audio(2 if _loop_audio_ok else 1)
	elif blueprint_active:
		_sync_construction_audio(1)
	else:
		_sync_construction_audio(0)
	return gauge


func _complete_turret() -> void:
	var midbottom := Vector2(blueprint_rect.get_center().x, blueprint_rect.end.y)
	turret_rect = Rect2(midbottom - Vector2(TURRET_SIZE.x * 0.5, TURRET_SIZE.y), TURRET_SIZE)
	turret_active = true
	turret_hp = BASE_HP
	fire_timer = FIRE_INTERVAL_FRAMES
	display_angle = -PI * 0.5
	recoil_timer = 0.0
	recoil_offset = 0.0
	blueprint_active = false
	blueprint_rect = Rect2()
	build_progress = 0.0
	_partial_drain = 0.0
	_set_hammer(false)
	_sync_construction_audio(0)
	_spawn_smoke(Vector2(midbottom.x, midbottom.y - TURRET_SIZE.y * 0.4), 6, 22.0)
	# 가마에서 막 꺼낸 청자처럼 옥빛·금빛 불티가 솟는다.
	if _impact_effects_ref != null and _impact_effects_ref.has_method("spawn_hit_particles"):
		_impact_effects_ref.spawn_hit_particles(Vector2(midbottom.x, midbottom.y - TURRET_SIZE.y * 0.6), CELADON_SHARD_COLOR, Vector2.UP, 0.8, 12.0)
		_impact_effects_ref.spawn_hit_particles(Vector2(midbottom.x, midbottom.y - TURRET_SIZE.y * 0.6), GILT_SPARK_COLOR, Vector2.UP, 0.6, 10.0)
	_play_audio("play_blacksmith_turret_complete")


func _update_turret(step: float, config: Dictionary, deps: Dictionary) -> void:
	if not turret_active:
		if not missiles.is_empty():
			missiles.clear()
		return
	var boss_rect := _get_boss_rect(config)
	var target := boss_rect.get_center() if boss_rect.has_area() else Vector2(_field_width * 0.5, _field_height / 3.0)
	var target_angle := (target - turret_rect.get_center()).angle()
	var delta_angle := wrapf(target_angle - display_angle, -PI, PI)
	display_angle += delta_angle * (1.0 - pow(1.0 - AIM_LERP, step))
	recoil_timer = maxf(0.0, recoil_timer - step)
	recoil_offset = recoil_timer / RECOIL_FRAMES * RECOIL_DISTANCE * BlacksmithTurretRenderer.SX
	fire_timer -= step
	if fire_timer <= 0.0:
		fire_timer += FIRE_INTERVAL_FRAMES
		_fire_missile()
	_update_missiles(step, boss_rect, deps)


func _fire_missile() -> void:
	var direction := Vector2(cos(display_angle), sin(display_angle))
	recoil_timer = RECOIL_FRAMES
	recoil_offset = RECOIL_DISTANCE * BlacksmithTurretRenderer.SX
	var pivot := BlacksmithTurretRenderer.get_head_pivot(turret_rect, display_angle, recoil_offset)
	var spawn := pivot + direction * (BlacksmithTurretRenderer.MUZZLE_DISTANCE + PROJECTILE_RADIUS + MISSILE_SPAWN_GAP)
	missiles.append({
		"pos": spawn,
		"vel": direction * MISSILE_SPEED,
		"speed": MISSILE_SPEED,
		"life": MISSILE_LIFE_FRAMES,
		"grace": MISSILE_GRACE_FRAMES,
	})
	_play_audio("play_blacksmith_turret_fire")


func _update_missiles(step: float, boss_rect: Rect2, deps: Dictionary) -> void:
	if missiles.is_empty():
		return
	var player_rect := Rect2(_player_pos, _player_size)
	var turn := 1.0 - pow(1.0 - MISSILE_TURN_RATE, step)
	var keep: Array[Dictionary] = []
	for missile: Dictionary in missiles:
		var pos: Vector2 = missile["pos"]
		var vel: Vector2 = missile["vel"]
		var speed := float(missile["speed"])
		if boss_rect.has_area():
			var to_target := boss_rect.get_center() - pos
			if to_target.length_squared() > 0.0001:
				vel = vel.lerp(to_target.normalized() * speed, turn)
		speed = minf(MISSILE_MAX_SPEED, speed * pow(1.0 + MISSILE_ACCEL, step))
		if vel.length_squared() > 0.0001:
			vel = vel.normalized() * speed
		pos += vel * step
		missile["pos"] = pos
		missile["vel"] = vel
		missile["speed"] = speed
		missile["life"] = float(missile["life"]) - step
		missile["grace"] = maxf(0.0, float(missile["grace"]) - step)
		if float(missile["life"]) <= 0.0:
			continue
		var margin := PROJECTILE_RADIUS * 2.0
		if pos.x < -margin or pos.x > _field_width + margin or pos.y < -margin or pos.y > _field_height + margin:
			continue
		var missile_rect := Rect2(pos - Vector2.ONE * PROJECTILE_RADIUS, Vector2.ONE * PROJECTILE_RADIUS * 2.0)
		# 벼리 몸과 겹친 미사일은 그대로 지나간다(원본).
		if missile_rect.intersects(player_rect):
			keep.append(missile)
			continue
		if boss_rect.has_area() and missile_rect.intersects(boss_rect):
			_hit_boss(pos, boss_rect, deps)
			continue
		if float(missile["grace"]) <= 0.0 and turret_active and missile_rect.intersects(turret_rect):
			_spawn_spark(pos, Color8(255, 200, 100))
			_play_audio("play_blacksmith_turret_self_hit")
			_damage_turret(1)
			if not turret_active:
				return
			continue
		keep.append(missile)
	missiles = keep


func _hit_boss(pos: Vector2, boss_rect: Rect2, deps: Dictionary) -> void:
	var edge_margin := maxf(10.0, boss_rect.size.x * 0.5)
	var knockback_direction := 1.0
	if boss_rect.position.x <= edge_margin:
		knockback_direction = 1.0
	elif boss_rect.end.x >= _field_width - edge_margin:
		knockback_direction = -1.0
	else:
		knockback_direction = 1.0 if pos.x < boss_rect.get_center().x else -1.0
	var status: Object = deps.get("status_effect_state", null)
	if status != null and status.has_method("apply_status"):
		status.apply_status("boss", "stun", BOSS_STUN_FRAMES, {
			"knockback_vel": knockback_direction * BOSS_KNOCKBACK_SPEED,
			"knockback_active": true,
			"knockback_frames": BOSS_STUN_FRAMES,
			"knockback_decay_per_frame": BOSS_KNOCKBACK_DECAY,
			"knockback_stop_threshold": 0.3,
			"cleansable": true,
		}, STATUS_SOURCE)
	if _impact_effects_ref != null:
		if _impact_effects_ref.has_method("spawn_hit_particles"):
			_impact_effects_ref.spawn_hit_particles(pos, Color8(255, 220, 120), Vector2(knockback_direction, -0.4), 0.8, 14.0)
			_impact_effects_ref.spawn_hit_particles(pos, Color8(255, 130, 60), Vector2(-knockback_direction, -0.2), 0.6, 10.0)
		if _impact_effects_ref.has_method("create_energy_explosion"):
			_impact_effects_ref.create_energy_explosion(pos, 0.55, 0.7)
	_spawn_smoke(pos, 5, 20.0)


# 공 경로(ball_motion_event_processor)가 보스 소유 공이 화차에 닿은 프레임에 부른다.
func notify_ball_hit(impact_pos: Vector2, deps: Dictionary = {}) -> void:
	if not turret_active:
		return
	var audio: Object = deps.get("audio", _audio_ref)
	if audio != null and audio.has_method("play_paddle_hit"):
		audio.play_paddle_hit(impact_pos.x)
	var impact: Object = deps.get("impact_effects", _impact_effects_ref)
	if impact != null and impact.has_method("spawn_hit_particles"):
		impact.spawn_hit_particles(Vector2(turret_rect.get_center().x, turret_rect.position.y), Color8(255, 236, 150), Vector2.UP, 0.7, 12.0)
	_damage_turret(1)


func _damage_turret(amount: int) -> void:
	turret_hp = maxi(0, turret_hp - amount)
	_hit_flash = HIT_FLASH_FRAMES
	if turret_hp <= 0:
		_destroy_turret()


func _destroy_turret() -> void:
	var center := turret_rect.get_center()
	if _impact_effects_ref != null:
		if _impact_effects_ref.has_method("spawn_hit_particles"):
			# 청자 조각과 금테 불티가 튄다.
			_impact_effects_ref.spawn_hit_particles(Vector2(center.x, turret_rect.position.y), CELADON_SHARD_COLOR, Vector2.UP, 1.0, 16.0)
			_impact_effects_ref.spawn_hit_particles(center, GILT_SPARK_COLOR, Vector2.UP, 1.0, 14.0)
		if _impact_effects_ref.has_method("create_energy_explosion"):
			_impact_effects_ref.create_energy_explosion(center, 1.1, 1.0)
	_spawn_smoke(Vector2(center.x, turret_rect.position.y + turret_rect.size.y * 0.3), 7, 20.0)
	_play_audio("play_blacksmith_turret_destroyed")
	turret_active = false
	turret_rect = Rect2()
	turret_hp = 0
	missiles.clear()
	recoil_timer = 0.0
	recoil_offset = 0.0
	_hit_flash = 0.0


func can_open_build_menu() -> bool:
	return not turret_active and not blueprint_active


func open_build_menu() -> bool:
	if not can_open_build_menu():
		return false
	menu_open = true
	_down_hold_frames = 0.0
	_set_hammer(false)
	return true


func close_build_menu() -> void:
	menu_open = false
	_down_hold_frames = 0.0


func is_build_menu_open() -> bool:
	return menu_open


func blocks_dash() -> bool:
	return _down_first_lock


# 건설 HUD 선택(입력 라우터). 원본 blacksmith_select_build_option: 닫고 곧바로 발밑에 청사진을 놓는다.
func select_build_option(option: String) -> bool:
	if option != SKILL_ID and option != "turret":
		return false
	if not menu_open or not can_open_build_menu():
		return false
	close_build_menu()
	return place_blueprint()


func place_blueprint() -> bool:
	if turret_active or blueprint_active:
		return false
	var center_x := clampf(_get_player_center_x(), BLUEPRINT_SIZE.x * 0.5, _field_width - BLUEPRINT_SIZE.x * 0.5)
	var bottom := _field_height - GROUND_GAP
	blueprint_rect = Rect2(Vector2(center_x - BLUEPRINT_SIZE.x * 0.5, bottom - BLUEPRINT_SIZE.y), BLUEPRINT_SIZE)
	blueprint_active = true
	build_progress = 0.0
	_partial_drain = 0.0
	_smoke_timer = 0.0
	_set_hammer(false)
	_spawn_smoke(Vector2(center_x, bottom - 12.0), 6, 24.0)
	_play_audio("play_blacksmith_turret_blueprint")
	return true


func set_menu_pointer(game_pos: Vector2) -> void:
	_menu_pointer = game_pos


func get_menu_icon_rect() -> Rect2:
	var center_y := maxf(MENU_ICON_MIN_CENTER_Y, _player_pos.y - MENU_ICON_RAISE)
	var size := BlacksmithTurretRenderer.BUILD_ICON_SIZE
	return Rect2(Vector2(_get_player_center_x(), center_y) - size * 0.5, size)


func is_menu_point_on_turret_icon(game_pos: Vector2) -> bool:
	return menu_open and get_menu_icon_rect().has_point(game_pos)


# 공 충돌 문맥: 보스가 친 공(마지막 타자가 플레이어가 아닌 공)만 화차 몸에 막힌다.
func get_ball_collision_context(last_hit_by: String) -> Dictionary:
	if not turret_active:
		return {}
	return {
		"blacksmith_turret_active": true,
		"blacksmith_turret_hit_rect": get_ball_hit_rect(),
		"blacksmith_turret_ball_owned_by_player": last_hit_by == "player",
		"blacksmith_turret_bounce_min_speed": BALL_BOUNCE_MIN_SPEED,
		"blacksmith_turret_bounce_x_damp": BALL_BOUNCE_X_DAMP,
		"blacksmith_turret_bounce_gap": BALL_BOUNCE_GAP,
	}


func get_ball_hit_rect() -> Rect2:
	if not turret_active:
		return Rect2()
	var extra_top := float(int(COLLISION_EXTRA_TOP * BlacksmithTurretRenderer.SY))
	return Rect2(turret_rect.position - Vector2(0.0, extra_top), turret_rect.size + Vector2(0.0, extra_top))


# 초식 구슬 준비 표시: 화차가 없고, 남은 건설 기력(220 - 진행도)을 지금 기력이 덮을 때.
func is_hud_ready(special_gauge: float) -> bool:
	return not turret_active and special_gauge >= BUILD_TIME - build_progress


func get_hammer_pose() -> Dictionary:
	if not hammer_active:
		return {"active": false}
	var index := clampi(int(hammer_phase / HAMMER_SWING_DURATION * float(HAMMER_SHEET_FRAMES.size())), 0, HAMMER_SHEET_FRAMES.size() - 1)
	return {"active": true, "frame": int(HAMMER_SHEET_FRAMES[index]), "side": hammer_side}


func has_ground_visual() -> bool:
	return turret_active


func has_overlay_visual() -> bool:
	return blueprint_active or menu_open or not missiles.is_empty() or not _smoke_puffs.is_empty()


func has_visible_effects() -> bool:
	return has_ground_visual() or has_overlay_visual()


func draw_ground(canvas: Object, shake_offset: Vector2) -> void:
	if not has_ground_visual():
		return
	BlacksmithTurretRenderer.draw_ground(canvas, _refresh_view(), shake_offset)


func draw_overlay(canvas: Object, shake_offset: Vector2) -> void:
	if not has_overlay_visual():
		return
	BlacksmithTurretRenderer.draw_overlay(canvas, _refresh_view(), shake_offset)


func get_snapshot() -> Dictionary:
	return {
		"menu_open": menu_open,
		"blueprint_active": blueprint_active,
		"blueprint_rect": blueprint_rect,
		"build_progress": build_progress,
		"turret_active": turret_active,
		"turret_rect": turret_rect,
		"turret_hp": turret_hp,
		"fire_timer": fire_timer,
		"display_angle": display_angle,
		"missile_count": missiles.size(),
		"hammer_active": hammer_active,
		"down_hold_frames": _down_hold_frames,
		"down_first_lock": _down_first_lock,
	}


func _refresh_view() -> Dictionary:
	_view["blueprint_active"] = blueprint_active
	_view["blueprint_rect"] = blueprint_rect
	_view["build_ratio"] = clampf(build_progress / BUILD_TIME, 0.0, 1.0)
	_view["weld_spark_on"] = int(Time.get_ticks_msec() / float(WELD_SPARK_BLINK_MSEC)) % 2 == 0
	_view["turret_active"] = turret_active
	_view["turret_rect"] = turret_rect
	_view["display_angle"] = display_angle
	_view["recoil_offset"] = recoil_offset
	_view["recoil_ratio"] = clampf(recoil_timer / RECOIL_FRAMES, 0.0, 1.0)
	_view["glow_frames"] = _glow_clock
	_view["hit_flash"] = clampf(_hit_flash / HIT_FLASH_FRAMES, 0.0, 1.0)
	_view["missiles"] = missiles
	_view["smoke_puffs"] = _smoke_puffs
	_view["menu_open"] = menu_open
	if menu_open:
		var icon_rect := get_menu_icon_rect()
		_view["menu_icon_rect"] = icon_rect
		_view["menu_hovered"] = icon_rect.has_point(_menu_pointer)
		_view["menu_turret_available"] = can_open_build_menu()
		_view["menu_label"] = _get_menu_label()
	return _view


func _get_menu_label() -> String:
	var language := LanguageSettings.get_language()
	if language != _menu_label_language:
		_menu_label_language = language
		_menu_label = str(TURRET_LABELS.get(language, "화차"))
	return _menu_label


func _set_hammer(active: bool) -> void:
	hammer_active = active
	if not active:
		hammer_phase = 0.0


func _spawn_smoke(origin: Vector2, count: int, spread: float) -> void:
	for _index in range(count):
		if _smoke_puffs.size() >= MAX_SMOKE_PUFFS:
			_smoke_puffs.pop_front()
		var life := _fx_rng.randf_range(26.0, 40.0)
		var shade := _fx_rng.randf_range(0.48, 0.66)
		_smoke_puffs.append({
			"pos": origin + Vector2(_fx_rng.randf_range(-spread, spread) * 0.5, _fx_rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(_fx_rng.randf_range(-0.45, 0.45), _fx_rng.randf_range(-1.2, -0.5)),
			"life": life,
			"max_life": life,
			"size": _fx_rng.randf_range(6.0, 10.0),
			# 옥빛이 도는 잿빛 먼지(청자 화차).
			"color": Color(shade * 0.92, shade, shade * 0.96, 1.0),
		})


func _spawn_spark(pos: Vector2, color: Color) -> void:
	if _impact_effects_ref != null and _impact_effects_ref.has_method("spawn_hit_particles"):
		_impact_effects_ref.spawn_hit_particles(pos, color, Vector2.UP, 0.5, 8.0)


func _update_smoke(step: float) -> void:
	if _smoke_puffs.is_empty():
		return
	var index := _smoke_puffs.size() - 1
	while index >= 0:
		var puff: Dictionary = _smoke_puffs[index]
		var life := float(puff["life"]) - step
		if life <= 0.0:
			_smoke_puffs.remove_at(index)
		else:
			puff["life"] = life
			var vel: Vector2 = puff["vel"]
			puff["pos"] = (puff["pos"] as Vector2) + vel * step
			puff["vel"] = vel * pow(0.97, step)
		index -= 1


func _sync_construction_audio(state: int) -> void:
	if _audio_ref != null and _audio_ref.has_method("sync_blacksmith_turret_construction"):
		_audio_ref.sync_blacksmith_turret_construction(state)


func _play_audio(method: String) -> void:
	if _audio_ref != null and _audio_ref.has_method(method):
		_audio_ref.call(method)


func _get_player_center_x() -> float:
	return _player_pos.x + _player_size.x * 0.5


func _get_boss_rect(config: Dictionary) -> Rect2:
	var boss_pos_value: Variant = config.get("boss_pos", null)
	if not (boss_pos_value is Vector2):
		return Rect2()
	return Rect2(
		boss_pos_value as Vector2,
		Vector2(
			maxf(1.0, float(config.get("boss_paddle_width", 100.0))),
			maxf(1.0, float(config.get("boss_hitbox_height", 40.0)))
		)
	)


func _is_shield_raised(deps: Dictionary) -> bool:
	# 원본: 토르 실드가 펼쳐져 있고 접는 중이 아니면 건설·HUD 를 막는다.
	var shield: Object = deps.get("blacksmith_thor_shield_state", null)
	if shield == null:
		return false
	return bool(shield.get("umbrella_open")) and not bool(shield.get("umbrella_retracting"))


func _is_waiting_for_serve(deps: Dictionary, config: Dictionary) -> bool:
	if bool(config.get("waiting_for_serve", false)):
		return true
	var round_state: Object = deps.get("round_state", null)
	return round_state != null and round_state.has_method("is_waiting_for_serve") and bool(round_state.is_waiting_for_serve())
