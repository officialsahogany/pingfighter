extends SceneTree

# 배치 V1 — 보스 피격 바디 과노출 플래시 씰.
#
# 접촉 지점 이펙트가 아니라 보스 스프라이트 "본체"가 맞는 순간 반응하는지를
# 본다. 검증하는 것:
#   1. 비활성 = 완전한 항등 (캔버스 머티리얼을 건드리지도 않는다).
#   2. 60Hz 스텝 포락 — 단계별 프레임 수와 세기 표가 실제 값과 일치한다.
#   3. 강도 3단(일반 / 드라이브 / 파워 스매시)의 피크가 실제로 갈린다.
#   4. 머티리얼 설치 / 복원 (기존 머티리얼이 있든 없든).
#   5. 전기 스턴 동시 적용 합성 — 서로를 지우지도, 두 배로 밝아지지도 않는다.
#   6. 라운드 정리(animation_state.reset())가 진행 중인 플래시를 지운다.
#   7. 생산 경로 — post-hit 핸들러 → 이벤트 라우터 → 애니메이션 상태 3단 라우팅.
#   8. 스테이지 라우팅 — 8개 보스 액터 렌더러 전부가 실제 _draw 안에서
#      begin_body_flash 를 호출해 유니폼을 쓴다(양/음 레그 각각).
#
# 역레그(공허 GREEN 반증): `--force-flash-zero` 사용자 인자를 주면 씰이
# 플래시 상태를 강제로 0 으로 만든 채 같은 양성 단언을 돌린다. 그때 이 씰은
# 반드시 RED 가 되어야 한다. 코드를 고치지 않는 인플레이스 토글이다.

const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const BossActorAnimationState := preload("res://scripts/characters/boss_actor_animation_state.gd")
const ActorAnimationState := preload("res://scripts/characters/actor_animation_state.gd")
const PaddleBounceEventRouter := preload("res://scripts/ball/paddle_bounce_event_router.gd")
const PaddleBounceBossPostHitHandler := preload("res://scripts/ball/paddle_bounce_boss_post_hit_handler.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")

const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const Stage2BossActorRenderer := preload("res://scripts/stages/stage2/stage2_boss_actor_renderer.gd")
const Stage3BossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")
const Stage4BossActorRenderer := preload("res://scripts/stages/stage4/stage4_ponk_boss_actor_renderer.gd")
const Stage5BossActorRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd")
const Stage6BossActorRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd")
const Stage7BossActorRenderer := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
const Stage8BossActorRenderer := preload("res://scripts/stages/stage8/stage8_minotaur_boss_actor_renderer.gd")

const RENDERER_SOURCE_PATHS := [
	"res://scripts/stages/stage1/stage1_boss_actor_renderer.gd",
	"res://scripts/stages/stage2/stage2_boss_actor_renderer.gd",
	"res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd",
	"res://scripts/stages/stage4/stage4_ponk_boss_actor_renderer.gd",
	"res://scripts/stages/stage5/stage5_hongryun_boss_actor_renderer.gd",
	"res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd",
	"res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd",
	"res://scripts/stages/stage8/stage8_minotaur_boss_actor_renderer.gd",
]

const DRAW_CONTEXT_SOURCE_PATH := "res://scripts/core/battle_draw_actor_context.gd"

# 셰이더 산식의 CPU 거울. 프래그먼트와 같은 식으로 계산해 표를 찍는다.
# 진짜 픽셀 판정은 실창(Vulkan) 캡처가 담당하고, 여기서는 "값이 실제로
# 얼마나 올라가는가"를 수치로 남긴다.
const PROBE_BASE := Color(0.42, 0.30, 0.26, 1.0)

var _failures: Array[String] = []
var _force_zero := false


class DrawProbeCanvas:
	extends Node2D

	var renderer: Object = null
	var actor_context: Dictionary = {}
	var completed := false

	func _draw() -> void:
		if renderer != null:
			renderer.draw(self, actor_context, Vector2.ZERO)
		completed = true


class RecordingAnimationState:
	extends RefCounted

	var flash_tiers: Array[int] = []

	func trigger_boss_hit_flash(tier: int) -> void:
		flash_tiers.append(tier)


class RecordingEventRouter:
	extends RefCounted

	var flash_calls: Array[Dictionary] = []
	var hit_anim_calls := 0

	func apply_drive_boss_counter(
		ball_vel: Vector2,
		ball_spin_strength: float,
		drive_speed_increase: float,
		_drive_ball_active: bool,
		drive_hit_boss: bool,
		_deps: Dictionary
	) -> Dictionary:
		return {
			"ball_vel": ball_vel,
			"ball_spin_strength": ball_spin_strength,
			"drive_speed_increase": drive_speed_increase,
			"drive_hit_boss": drive_hit_boss,
		}

	func end_power_smashing_on_boss_counter(
		ball_vel: Vector2,
		_power_state: Object,
		_deps: Dictionary,
		_ball_pos: Vector2,
		_context: Dictionary
	) -> Vector2:
		return ball_vel

	func trigger_boss_hit_anim(_boss_vel: float, _context: Dictionary, _deps: Dictionary) -> void:
		hit_anim_calls += 1

	func trigger_boss_hit_flash(drive_active: bool, power_active: bool, _deps: Dictionary) -> void:
		flash_calls.append({"drive": drive_active, "power": power_active})


func _init() -> void:
	# 표준 스모크 래퍼는 사용자 인자를 넘길 통로가 없다. 그래서 역레그
	# 토글은 환경변수로도 받는다(자식 프로세스가 환경을 상속한다).
	if OS.get_environment("PINGFIGHTER_V1_FORCE_FLASH_ZERO") == "1":
		_force_zero = true
	for argument in OS.get_cmdline_user_args():
		if str(argument) == "--force-flash-zero":
			_force_zero = true
	call_deferred("_run")


func _run() -> void:
	if _force_zero:
		print("[BossHitFlashCounterproof] forced_flash_strength=0 expected_red=true")
	_verify_inactive_is_identity()
	_verify_envelope_tables()
	_verify_tier_peaks_separate()
	_verify_material_install_and_restore()
	_verify_electric_stun_composition()
	_verify_round_cleanup_clears_flash()
	_verify_production_trigger_routing()
	_verify_draw_context_forwarding()
	_verify_renderer_wrap_source_seal()
	await _verify_stage_renderer_routing()
	_print_measurement_table()

	if _failures.is_empty():
		print("boss_hit_flash_visual_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# ------------------------------------------------------------------ 레그 1
func _verify_inactive_is_identity() -> void:
	var empty_context: Dictionary = {}
	_expect(not HitFlashVisual.is_active(empty_context), "플래그 없는 컨텍스트는 비활성이어야 한다")
	_expect(is_equal_approx(HitFlashVisual.strength(empty_context), 0.0), "비활성 세기는 정확히 0 이어야 한다")

	var canvas := Node2D.new()
	var marker := CanvasItemMaterial.new()
	canvas.material = marker
	var token: Variant = HitFlashVisual.begin_body_flash(canvas, empty_context)
	_expect(typeof(token) == TYPE_BOOL and not bool(token), "비활성 begin_body_flash 는 bool 센티널 false 를 돌려줘야 한다")
	_expect(is_same(canvas.material, marker), "비활성 begin_body_flash 는 캔버스 머티리얼을 건드리지 않아야 한다")
	HitFlashVisual.end_body_flash(canvas, token)
	_expect(is_same(canvas.material, marker), "센티널 end_body_flash 는 캔버스 머티리얼을 건드리지 않아야 한다")
	canvas.free()


# ------------------------------------------------------------------ 레그 2
func _verify_envelope_tables() -> void:
	var expected := {
		BossActorAnimationState.DAMAGE_FLASH_TIER_NORMAL: [0.62, 0.62, 0.341, 0.1488, 0.0496],
		BossActorAnimationState.DAMAGE_FLASH_TIER_DRIVE: [0.82, 0.82, 0.82, 0.574, 0.3444, 0.164, 0.0574],
		BossActorAnimationState.DAMAGE_FLASH_TIER_POWER: [1.0, 1.0, 1.0, 1.0, 0.84, 0.60, 0.38, 0.22, 0.10],
	}
	for tier in expected.keys():
		var expected_steps: Array = expected[tier]
		var measured: Array = _sample_envelope(int(tier))
		_expect(
			measured.size() == expected_steps.size(),
			"단계 %d 포락 프레임 수는 %d 여야 한다 (실측 %d)" % [int(tier), expected_steps.size(), measured.size()]
		)
		var limit: int = min(measured.size(), expected_steps.size())
		for index in range(limit):
			_expect(
				is_equal_approx(snappedf(float(measured[index]), 0.0001), snappedf(float(expected_steps[index]), 0.0001)),
				"단계 %d 프레임 %d 세기는 %.4f 여야 한다 (실측 %.4f)" % [int(tier), index, float(expected_steps[index]), float(measured[index])]
			)

	var state := BossActorAnimationState.new()
	state.trigger_damage_flash(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER)
	_expect(state.is_damage_flash_active(), "점화 직후에는 플래시가 살아 있어야 한다")
	for _i in range(64):
		state.update(BossActorAnimationState.DAMAGE_FLASH_STEP_SEC, {})
	_expect(not state.is_damage_flash_active(), "포락이 끝나면 플래시가 스스로 꺼져야 한다")
	_expect(is_equal_approx(state.get_damage_flash_strength(), 0.0), "꺼진 플래시 세기는 잔여 없이 0 이어야 한다")


func _verify_tier_peaks_separate() -> void:
	var normal_peak: float = BossActorAnimationState.get_damage_flash_peak(
		BossActorAnimationState.DAMAGE_FLASH_TIER_NORMAL
	)
	var drive_peak: float = BossActorAnimationState.get_damage_flash_peak(
		BossActorAnimationState.DAMAGE_FLASH_TIER_DRIVE
	)
	var power_peak: float = BossActorAnimationState.get_damage_flash_peak(
		BossActorAnimationState.DAMAGE_FLASH_TIER_POWER
	)
	_expect(normal_peak < drive_peak and drive_peak < power_peak, "피크 세기는 일반 < 드라이브 < 파워 순이어야 한다")
	var normal_len: int = BossActorAnimationState.get_damage_flash_curve(
		BossActorAnimationState.DAMAGE_FLASH_TIER_NORMAL
	).size()
	var drive_len: int = BossActorAnimationState.get_damage_flash_curve(
		BossActorAnimationState.DAMAGE_FLASH_TIER_DRIVE
	).size()
	var power_len: int = BossActorAnimationState.get_damage_flash_curve(
		BossActorAnimationState.DAMAGE_FLASH_TIER_POWER
	).size()
	_expect(normal_len < drive_len and drive_len < power_len, "지속 프레임 수도 일반 < 드라이브 < 파워 순이어야 한다")
	_expect(
		HitFlashVisual.tier_tint(BossActorAnimationState.DAMAGE_FLASH_TIER_NORMAL)
			!= HitFlashVisual.tier_tint(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER),
		"단계별 색온도가 갈려야 한다"
	)


# ------------------------------------------------------------------ 레그 4
func _verify_material_install_and_restore() -> void:
	var context := _flash_context(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER, 1.0, false)
	var canvas := Node2D.new()
	var previous_material := CanvasItemMaterial.new()
	canvas.material = previous_material
	var token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	_expect(is_same(canvas.material, HitFlashVisual.get_shader_material()), "활성 플래시는 캔버스에 플래시 셰이더 머티리얼을 설치해야 한다")
	_expect(is_same(token, previous_material), "begin_body_flash 는 직전 머티리얼을 그대로 돌려줘야 한다")
	HitFlashVisual.end_body_flash(canvas, token)
	_expect(is_same(canvas.material, previous_material), "end_body_flash 는 직전 머티리얼을 정확히 복원해야 한다")

	canvas.material = null
	var null_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	# 계약은 "bool 센티널과 구분되는가"이지 TYPE_NIL 이냐가 아니다. 타입이 붙은
	# null Object 참조를 typeof 가 어떻게 보고하든 end_body_flash 의 분기는
	# TYPE_BOOL 여부만 보고, 복원 결과(아래 단언)가 최종 판정이다.
	_expect(typeof(null_token) != TYPE_BOOL, "머티리얼이 없던 캔버스의 토큰은 bool 센티널과 구분되어야 한다")
	_expect(null_token == null, "머티리얼이 없던 캔버스의 토큰은 빈 참조여야 한다")
	HitFlashVisual.end_body_flash(canvas, null_token)
	_expect(canvas.material == null, "null 토큰 복원은 머티리얼을 다시 비워야 한다")
	canvas.free()
	previous_material = null


# ------------------------------------------------------------------ 레그 5
func _verify_electric_stun_composition() -> void:
	var solo_peak: float = HitFlashVisual.effective_strength(1.0, false)
	var combined_peak: float = HitFlashVisual.effective_strength(1.0, true)
	_expect(combined_peak < solo_peak, "전기 스턴 동시 적용 시 합산 피크가 단독 플래시 피크를 넘으면 안 된다")
	_expect(combined_peak > 0.0, "전기 스턴이 걸렸다고 플래시가 지워지면 안 된다")
	_expect(
		is_equal_approx(combined_peak, HitFlashVisual.STUN_GAIN),
		"합성 게인은 STUN_GAIN(%.2f) 이어야 한다" % HitFlashVisual.STUN_GAIN
	)

	var stun_context := _flash_context(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER, 1.0, true)
	_expect(ElectricStunVisual.is_active(stun_context), "합성 픽스처는 전기 스턴이 살아 있어야 한다")
	_expect(
		ElectricStunVisual.body_modulate(stun_context) != Color.WHITE,
		"플래시가 걸려도 전기 스턴 틴트(정점 색)는 그대로 살아 있어야 한다"
	)
	var canvas := Node2D.new()
	var token: Variant = HitFlashVisual.begin_body_flash(canvas, stun_context)
	var material: ShaderMaterial = HitFlashVisual.get_shader_material()
	_expect(
		is_equal_approx(float(material.get_shader_parameter("stun_blend")), 1.0),
		"전기 스턴 동시 적용 시 셰이더 stun_blend 가 1 이어야 한다"
	)
	HitFlashVisual.end_body_flash(canvas, token)

	var solo_context := _flash_context(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER, 1.0, false)
	token = HitFlashVisual.begin_body_flash(canvas, solo_context)
	_expect(
		is_equal_approx(float(material.get_shader_parameter("stun_blend")), 0.0),
		"전기 스턴이 없으면 stun_blend 가 0 으로 돌아와야 한다"
	)
	HitFlashVisual.end_body_flash(canvas, token)
	canvas.free()


# ------------------------------------------------------------------ 레그 6
func _verify_round_cleanup_clears_flash() -> void:
	var animation_state := ActorAnimationState.new()
	animation_state.trigger_boss_hit_flash(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER)
	_expect(animation_state.boss_state.is_damage_flash_active(), "파사드 점화가 보스 상태까지 도달해야 한다")
	var live_context: Dictionary = animation_state.get_draw_context()
	_expect(bool(live_context.get("boss_hit_flash_active", false)), "드로우 컨텍스트가 활성 플래시를 실어 날라야 한다")
	_expect(float(live_context.get("boss_hit_flash_strength", 0.0)) > 0.0, "드로우 컨텍스트 세기가 0 이면 안 된다")
	animation_state.reset()
	_expect(not animation_state.boss_state.is_damage_flash_active(), "라운드 정리(reset)가 진행 중인 플래시를 지워야 한다")
	var cleared_context: Dictionary = animation_state.get_draw_context()
	_expect(not bool(cleared_context.get("boss_hit_flash_active", true)), "reset 후 드로우 컨텍스트는 비활성이어야 한다")
	_expect(is_equal_approx(float(cleared_context.get("boss_hit_flash_strength", 1.0)), 0.0), "reset 후 세기는 0 이어야 한다")


# ------------------------------------------------------------------ 레그 7
func _verify_production_trigger_routing() -> void:
	var router := PaddleBounceEventRouter.new()
	var recorder := RecordingAnimationState.new()
	var deps := {"animation_state": recorder}
	router.trigger_boss_hit_flash(false, false, deps)
	router.trigger_boss_hit_flash(true, false, deps)
	router.trigger_boss_hit_flash(false, true, deps)
	router.trigger_boss_hit_flash(true, true, deps)
	_expect(
		recorder.flash_tiers == [
			HitFlashVisual.TIER_NORMAL,
			HitFlashVisual.TIER_DRIVE,
			HitFlashVisual.TIER_POWER,
			HitFlashVisual.TIER_POWER,
		],
		"라우터 3단 매핑이 어긋났다 (실측 %s)" % str(recorder.flash_tiers)
	)

	# 생산 소유자가 실제로 호출하는지. paddle_bounce_boss_post_hit_handler 가
	# 보스 피격 후처리 소유자다.
	var handler := PaddleBounceBossPostHitHandler.new()
	var event_router := RecordingEventRouter.new()
	var context := {"boss_vel": 0.0, "current_stage": 1}
	handler.apply(
		Vector2(300.0, 80.0),
		Vector2(2.0, -6.0),
		0.0,
		0.0,
		true,
		false,
		true,
		context,
		{},
		event_router
	)
	_expect(event_router.hit_anim_calls == 1, "post-hit 핸들러는 기존 공격 모션 훅을 그대로 유지해야 한다")
	_expect(event_router.flash_calls.size() == 1, "post-hit 핸들러가 바디 플래시를 정확히 한 번 점화해야 한다")
	if not event_router.flash_calls.is_empty():
		var call_args: Dictionary = event_router.flash_calls[0]
		_expect(bool(call_args.get("drive", false)), "드라이브 볼 접촉은 drive 인자를 켜야 한다")
		_expect(bool(call_args.get("power", false)), "파워 스매시 접촉은 power 인자를 켜야 한다")

	# 반대 레그: 평타는 두 인자 모두 꺼진 상태로 들어와야 한다.
	var plain_router := RecordingEventRouter.new()
	handler.apply(
		Vector2(300.0, 80.0),
		Vector2(2.0, -6.0),
		0.0,
		0.0,
		false,
		false,
		false,
		{"boss_vel": 0.0, "current_stage": 1},
		{},
		plain_router
	)
	_expect(plain_router.flash_calls.size() == 1, "평타에서도 바디 플래시는 점화되어야 한다")
	if not plain_router.flash_calls.is_empty():
		var plain_args: Dictionary = plain_router.flash_calls[0]
		_expect(not bool(plain_args.get("drive", true)), "평타는 drive 인자가 꺼져야 한다")
		_expect(not bool(plain_args.get("power", true)), "평타는 power 인자가 꺼져야 한다")


# ------------------------------------------------------------------ 레그 8
func _verify_draw_context_forwarding() -> void:
	# battle_draw_actor_context 는 병합이 아니라 명시 허용목록이다(GRT-017).
	# 키가 목록에 없으면 렌더러까지 도달하지 않는다.
	var source := FileAccess.get_file_as_string(DRAW_CONTEXT_SOURCE_PATH)
	for key in ["boss_hit_flash_active", "boss_hit_flash_strength", "boss_hit_flash_tier"]:
		_expect(
			source.contains('"%s": animation_context.get("%s"' % [key, key]),
			"battle_draw_actor_context 가 %s 를 명시적으로 전달해야 한다" % key
		)


func _verify_renderer_wrap_source_seal() -> void:
	for path in RENDERER_SOURCE_PATHS:
		var source := FileAccess.get_file_as_string(str(path))
		_expect(
			source.contains("HitFlashVisual.begin_body_flash(canvas, context)"),
			"%s 가 바디 드로우를 begin_body_flash 로 감싸야 한다" % str(path)
		)
		_expect(
			source.contains("HitFlashVisual.end_body_flash(canvas, flash_token)"),
			"%s 가 바디 드로우 뒤 end_body_flash 로 복원해야 한다" % str(path)
		)


# ------------------------------------------------------------------ 레그 9
func _verify_stage_renderer_routing() -> void:
	var cases := [
		{"stage": 1, "renderer": Stage1BossActorRenderer.new()},
		{"stage": 2, "renderer": Stage2BossActorRenderer.new()},
		{"stage": 3, "renderer": Stage3BossActorRenderer.new()},
		{"stage": 4, "renderer": Stage4BossActorRenderer.new()},
		{"stage": 5, "renderer": Stage5BossActorRenderer.new()},
		{"stage": 6, "renderer": Stage6BossActorRenderer.new()},
		{"stage": 7, "renderer": Stage7BossActorRenderer.new()},
		{"stage": 8, "renderer": Stage8BossActorRenderer.new()},
	]
	var material: ShaderMaterial = HitFlashVisual.get_shader_material()
	for case_value in cases:
		var case_data: Dictionary = case_value
		var stage_id: int = int(case_data.get("stage", 0))
		var renderer: Object = case_data.get("renderer", null)
		# 생산과 같은 프리웜 소유자 경로. stage3 은 프리웜이 끝나기 전에는
		# draw() 초입에서 바디 드로우 전에 return 하므로, 프리웜을 끝내지
		# 않고 재면 배선이 맞아도 0 이 나온다(환경 RED).
		if renderer != null and renderer.has_method("prewarm_assets"):
			renderer.prewarm_assets()

		# 양성 레그 — 파워 스매시 피크가 걸린 프레임.
		material.set_shader_parameter("flash_strength", 0.0)
		var active_context: Dictionary = _stage_context(stage_id)
		active_context.merge(_flash_context(BossActorAnimationState.DAMAGE_FLASH_TIER_POWER, 1.0, false), true)
		await _draw_once(renderer, active_context)
		var measured: float = float(material.get_shader_parameter("flash_strength"))
		_expect(
			is_equal_approx(measured, 1.0),
			"stage%d 보스 액터 렌더러가 바디 드로우에 플래시를 걸어야 한다 (유니폼 실측 %.4f)" % [stage_id, measured]
		)

		# 음성 레그 — 플래시가 없으면 유니폼을 건드리지도 않아야 한다.
		material.set_shader_parameter("flash_strength", 0.5)
		await _draw_once(renderer, _stage_context(stage_id))
		var idle_measured: float = float(material.get_shader_parameter("flash_strength"))
		_expect(
			is_equal_approx(idle_measured, 0.5),
			"stage%d 는 플래시가 없을 때 셰이더 유니폼을 쓰면 안 된다 (센티널 0.5 → 실측 %.4f)" % [stage_id, idle_measured]
		)
	material.set_shader_parameter("flash_strength", 0.0)


func _draw_once(renderer: Object, context: Dictionary) -> void:
	var canvas := DrawProbeCanvas.new()
	canvas.renderer = renderer
	canvas.actor_context = context
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(canvas.completed, "프로브 캔버스가 실제 _draw 안에서 렌더러를 호출해야 한다")
	canvas.queue_free()
	await process_frame


# ------------------------------------------------------------------- 측정 표
func _print_measurement_table() -> void:
	# stun_rgb 는 stun_blend=1(시안-백색 틴트 + STUN_GAIN) 만 반영한 값이다.
	# 전기 스턴이 정점 색으로 실어 보내는 시안 modulate 는 시간에 따라
	# 맥동하므로 여기서는 COLOR.rgb=white 로 두고 찍는다.
	print("[BossHitFlashEnvelope] step_hz=60 base_rgb=%.2f/%.2f/%.2f vertex_color=white" % [PROBE_BASE.r, PROBE_BASE.g, PROBE_BASE.b])
	for tier in [
		BossActorAnimationState.DAMAGE_FLASH_TIER_NORMAL,
		BossActorAnimationState.DAMAGE_FLASH_TIER_DRIVE,
		BossActorAnimationState.DAMAGE_FLASH_TIER_POWER,
	]:
		var label: String = ["normal", "drive", "power"][int(tier)]
		var steps: Array = _sample_envelope(int(tier))
		var peak_strength: float = float(steps[0]) if not steps.is_empty() else 0.0
		var peak_pixel: Color = _shader_reference(PROBE_BASE, peak_strength, int(tier), false)
		var stun_pixel: Color = _shader_reference(PROBE_BASE, peak_strength, int(tier), true)
		print(
			"[BossHitFlashEnvelope] tier=%s frames=%d duration_ms=%.1f peak_s=%.3f peak_rgb=%.3f/%.3f/%.3f stun_rgb=%.3f/%.3f/%.3f" % [
				label,
				steps.size(),
				float(steps.size()) * BossActorAnimationState.DAMAGE_FLASH_STEP_SEC * 1000.0,
				peak_strength,
				peak_pixel.r, peak_pixel.g, peak_pixel.b,
				stun_pixel.r, stun_pixel.g, stun_pixel.b,
			]
		)
		print("[BossHitFlashEnvelope] tier=%s steps=%s" % [label, str(steps)])


## boss_hit_flash.gdshader fragment() 의 CPU 거울. 표를 찍기 위한 것이고,
## 최종 판정은 실창 Vulkan 픽셀 캡처가 한다.
func _shader_reference(base: Color, flash_strength: float, tier: int, stun: bool) -> Color:
	var tint: Color = HitFlashVisual.tier_tint(tier)
	if stun:
		tint = HitFlashVisual.STUN_TINT
	var s: float = HitFlashVisual.effective_strength(flash_strength, stun)
	var over: float = s * s * HitFlashVisual.OVEREXPOSE_GAIN
	return Color(
		min(1.0, lerpf(base.r, tint.r, s) + tint.r * over),
		min(1.0, lerpf(base.g, tint.g, s) + tint.g * over),
		min(1.0, lerpf(base.b, tint.b, s) + tint.b * over),
		1.0
	)


# ------------------------------------------------------------------- 헬퍼
func _sample_envelope(tier: int) -> Array:
	var state := BossActorAnimationState.new()
	state.trigger_damage_flash(tier)
	var samples: Array = []
	for _i in range(48):
		if not state.is_damage_flash_active():
			break
		samples.append(state.get_damage_flash_strength())
		state.update(BossActorAnimationState.DAMAGE_FLASH_STEP_SEC, {})
	return samples


## 역레그 토글이 걸리면 플래시 상태를 전부 0 으로 비운다. 그래도 양성 단언은
## 그대로 돌기 때문에 씰이 실제로 RED 가 되는지 확인할 수 있다.
func _flash_context(tier: int, flash_strength: float, electric_stun: bool) -> Dictionary:
	if _force_zero:
		return {
			"boss_hit_flash_active": false,
			"boss_hit_flash_strength": 0.0,
			"boss_hit_flash_tier": -1,
			"boss_electric_stun_active": electric_stun,
		}
	return {
		"boss_hit_flash_active": true,
		"boss_hit_flash_strength": flash_strength,
		"boss_hit_flash_tier": tier,
		"boss_electric_stun_active": electric_stun,
	}


func _stage_context(stage_id: int) -> Dictionary:
	return {
		"current_stage": stage_id,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(110.0, 18.0),
		"boss_hitbox_height": 40.0,
		"boss_vel": 0.0,
		"game_offset": Vector2.ZERO,
		"game_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
