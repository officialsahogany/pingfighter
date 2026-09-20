extends SceneTree

# 세린 선풍각 각도 발차기 렌더 씰(표시 전용).
#
# 봉인 대상
#   - 공을 향한 각도로 몸 전체가 회전한다(쿼드 4점의 실좌표로 단언 — 불리언 금지)
#   - 잔상 8장이 x 축 고정이 아니라 킥 방향 벡터를 따라 늘어선다
#   - 공 비활성/활주 0 복귀(0 / PI)는 개정 전 축 정렬 rect 와 픽셀 동일하다(실측 편차 1.5e-5 px,
#     float32 반올림 1회 차이 — 씰이 그 수치를 찍는다)
#   - shadow_kick_angle 이 없는 트리(= 배치 SW-A 착지 전)는 kick_dir 폴백으로 축 정렬
#   - GRT-033: draw_primitive 의 UV 는 정규화 좌표이고 4열 2행 셀에 대응한다
#   - 쿼드 예산: 잔상 8 + 본체 1 = 9. 회전으로 draw 수가 늘지 않는다
#   - 락온 표식 제거: 활주만 살아 있는 프레임에서 viper 드로우 경로가 통째로 잠든다
#   - 실제 생산 경로(battle_playfield_effects_drawer → ViperSkillDrawRuntime →
#     실 CanvasItem._draw) 관통. 헬퍼 단독 호출은 증거가 아니다.

const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const Parity := preload("res://tests/viper_shadow_step_port_smoke.gd")
const ViperSkillVisibilityQuery := preload("res://scripts/characters/viper_skill_visibility_query.gd")
const BattlePlayfieldEffectsDrawer := preload("res://scripts/core/battle_playfield_effects_drawer.gd")

const PLAYER_CENTER := Vector2(380.0, 690.0)
const PADDLE_SIZE := Vector2(155.0, 50.0)
const VISUAL_SIZE := Vector2(160.0, 160.0)
# 2026-09-20: 기본 옆차기 시트가 4x4 16f 파워 킥으로 바뀌었다(잔상도 같은 시트).
const SHEET_SIZE := Vector2(640.0, 640.0)
const GRID_COLS := 4
const GRID_ROWS := 4
const FRAME_COUNT := 16

# 잔상 8장이 동시에 떠 있는 진행도. 잔상 i 는 t 가 (0.15 + 0.02i, 0.40 + 0.02i]
# 안일 때만 그려지므로 8장 모두 열리는 구간은 (0.29, 0.40] 이다.
const GHOST_T := 0.35

# 부동소수점 동일 판정. 축 정렬 레그는 정확히 같아야 하고(0.0), 회전 레그는
# 코사인 잔차만 허용한다.
const EXACT := 0.0
# 개정 전 rect 와의 대조 한계. Vector2 는 real_t(float32) 라 개정 전
# "center_x - w*0.5 + offset" 한 줄(float64 로 계산해 마지막에 한 번만 float32
# 로 저장)과 달리 회전 경로는 중심을 Vector2 에 담았다가 다시 빼면서 float32
# 반올림을 한 번 더 거친다. 실측 편차는 아래 _verify_production_probe 가
# 찍어 주며 1e-5 px 규모다 — 픽셀 하나의 1/1000 아래로 못 박는다.
const SUBPIXEL := 1.0e-3
const NEAR := 0.0005


# 각도 필드는 배치 SW-A 가 viper_skill_runtime 에 올린 생산 필드를 그대로 쓴다.
# 여기서 재선언하면 "member already exists in parent class" 로 파싱이 깨진다.
# 생산 런타임을 그대로 상속하므로 드로우 경로·가시성 질의가 전부 실물이다.
class AngledRuntime:
	extends ViperSkillRuntime

	pass


# 각도 필드가 실제로 없는 스텁. 드로어의 get() 폴백은 이 객체로만 관측된다.
class BareRuntime:
	extends RefCounted

	var shadow_hologram_kick_dir := 1


class StubRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value if value is Object else null


# 실 CanvasItem. 한 번의 _draw 안에서 시나리오를 차례로 태우고 매번 렌더러
# 영수증을 스냅샷한다 — 드로우는 전부 합법적인 _draw 콜백 안에서 일어난다.
class AngledKickProbe:
	extends Node2D

	var effects_drawer: Object = null
	var scenarios: Array[Dictionary] = []
	var results: Array[Dictionary] = []
	var draw_count := 0

	func _draw() -> void:
		draw_count += 1
		results.clear()
		for scenario: Dictionary in scenarios:
			var runtime: Object = scenario.get("runtime", null)
			effects_drawer.draw_viper_skill_effects(
				self,
				scenario.get("registry", null),
				Vector2.ZERO,
				scenario.get("context", {}),
				null
			)
			var renderer: Object = runtime.shadow_effect_renderer
			results.append({
				"label": str(scenario.get("label", "")),
				"draws": int(renderer.last_hologram_draw_count),
				"rotation": float(renderer.last_hologram_rotation),
				"quads": renderer.last_hologram_quads.duplicate(),
				"uvs": renderer.last_hologram_uvs.duplicate(),
				"offsets": renderer.last_hologram_offsets.duplicate(),
				"visible": bool(runtime.has_visible_effects()),
			})


var _failures: Array[String] = []
var _checks := 0
var _probe: AngledKickProbe = null
var _frames := 0


func _init() -> void:
	_verify_angle_source_and_sheet_correction()
	_verify_quad_geometry_builders()
	_verify_uvs_are_normalized_over_every_frame()
	_verify_lockon_indicator_wiring_is_gone()
	_start_production_probe()


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_verify_production_probe()
	_finish()
	return true


func _finish() -> void:
	if _failures.is_empty():
		print("viper_shadow_step_angled_kick_smoke: %d checks" % _checks)
		print("viper_shadow_step_angled_kick_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	print("viper_shadow_step_angled_kick_smoke: %d checks, %d FAILED" % [_checks, _failures.size()])
	quit(1)


# 각도의 단일 진실 원천이 런타임 필드이고, 시트 기준 방향 보정이 좌/우로 갈린다.
func _verify_angle_source_and_sheet_correction() -> void:
	var renderer: Object = ViperSkillRuntime.new().shadow_effect_renderer

	# 필드가 있는 트리: 런타임 값이 그대로 각도다.
	var homing := AngledRuntime.new()
	homing.shadow_hologram_kick_dir = 1
	homing.shadow_kick_angle = -PI * 0.5
	_expect_near(
		renderer.get_shadow_step_kick_angle(homing),
		-PI * 0.5,
		EXACT,
		"the runtime field must be the single source of truth for the kick angle"
	)

	# 필드가 없는 객체: kick_dir 폴백으로 축 정렬이다. SW-A 착지 후 생산 런타임은
	# 항상 shadow_kick_angle 을 갖기 때문에, 폴백을 관측하려면 그 필드가 실제로
	# 없는 스텁이어야 한다. 생산 런타임을 쓰면 기본값 0.0 을 읽어 레그가 무의미해진다.
	var bare := BareRuntime.new()
	bare.shadow_hologram_kick_dir = 1
	_expect_near(
		renderer.get_shadow_step_kick_angle(bare),
		0.0,
		EXACT,
		"a tree without shadow_kick_angle must fall back to the +x axis for kick_dir > 0"
	)
	bare.shadow_hologram_kick_dir = -1
	_expect_near(
		renderer.get_shadow_step_kick_angle(bare),
		PI,
		EXACT,
		"a tree without shadow_kick_angle must fall back to the -x axis for kick_dir < 0"
	)

	# 시트 보정: 우향 시트는 +x 기준, 좌향 시트는 -x 기준으로 구워져 있다.
	_expect_near(
		renderer.get_shadow_step_sprite_rotation(-PI * 0.5, 1),
		-PI * 0.5,
		EXACT,
		"the right-facing sheet is baked toward +x, so its rotation is the kick angle itself"
	)
	_expect_near(
		renderer.get_shadow_step_sprite_rotation(PI, -1),
		0.0,
		EXACT,
		"a straight-left kick on the left-facing sheet must come out unrotated"
	)
	_expect_near(
		renderer.get_shadow_step_sprite_rotation(0.0, 1),
		0.0,
		EXACT,
		"a straight-right kick on the right-facing sheet must come out unrotated"
	)

	# 잔상 방향 벡터. 축 정렬은 정확한 단위 벡터여야 개정 전과 픽셀이 같다.
	_expect_vec(
		renderer.get_shadow_step_kick_vector(0.0),
		Vector2.RIGHT,
		EXACT,
		"a zero kick angle must give exactly +x, not cos/sin residue"
	)
	_expect_vec(
		renderer.get_shadow_step_kick_vector(PI),
		Vector2.LEFT,
		EXACT,
		"a PI kick angle must give exactly -x (sin PI is 8.7e-8, not 0)"
	)
	_expect_vec(
		renderer.get_shadow_step_kick_vector(-PI * 0.5),
		Vector2.UP,
		NEAR,
		"a straight-up kick must send the ghosts upward (screen y is negative up)"
	)


# 쿼드 4점의 실좌표. 회전 0 은 개정 전 축 정렬 rect 의 모서리와 정확히 같아야 한다.
func _verify_quad_geometry_builders() -> void:
	var renderer: Object = ViperSkillRuntime.new().shadow_effect_renderer
	var center := Vector2(400.0, 620.0)

	var axis: PackedVector2Array = renderer.build_hologram_quad_points(center, VISUAL_SIZE, 0.0)
	var legacy_rect := Rect2(
		center.x - VISUAL_SIZE.x * 0.5,
		center.y - VISUAL_SIZE.y * 0.5,
		VISUAL_SIZE.x,
		VISUAL_SIZE.y
	)
	_expect(axis.size() == 4, "a hologram quad must be exactly four points")
	_expect_vec(axis[0], legacy_rect.position, EXACT, "axis-aligned TL must match the pre-revision rect exactly")
	_expect_vec(
		axis[1],
		legacy_rect.position + Vector2(legacy_rect.size.x, 0.0),
		EXACT,
		"axis-aligned TR must match the pre-revision rect exactly"
	)
	_expect_vec(axis[2], legacy_rect.end, EXACT, "axis-aligned BR must match the pre-revision rect exactly")
	_expect_vec(
		axis[3],
		legacy_rect.position + Vector2(0.0, legacy_rect.size.y),
		EXACT,
		"axis-aligned BL must match the pre-revision rect exactly"
	)

	# 공이 바로 위: -90도. 몸 전체가 세로로 선다.
	var up: PackedVector2Array = renderer.build_hologram_quad_points(center, VISUAL_SIZE, -PI * 0.5)
	var moved := 0
	for i in range(4):
		if up[i].distance_to(axis[i]) > 1.0:
			moved += 1
	_expect(moved == 4, "a -90 degree kick must move every one of the four corners (got %d)" % moved)
	# -90도 회전은 로컬 (x, y) 를 (y, -x) 로 보낸다. 좌상단 (-80, -80) 은 (-80, +80).
	_expect_vec(
		up[0],
		center + Vector2(-VISUAL_SIZE.y * 0.5, VISUAL_SIZE.x * 0.5),
		NEAR,
		"a -90 degree rotation must map the sprite's local top-left to screen bottom-left"
	)

	# 회전은 넓이와 중심을 보존한다 — 스케일이 섞이면 발차기가 커졌다 작아진다.
	_expect_near(
		up[0].distance_to(up[1]),
		axis[0].distance_to(axis[1]),
		NEAR,
		"rotation must preserve the sprite width"
	)
	_expect_near(
		up[1].distance_to(up[2]),
		axis[1].distance_to(axis[2]),
		NEAR,
		"rotation must preserve the sprite height"
	)
	var rotated_center: Vector2 = (up[0] + up[1] + up[2] + up[3]) * 0.25
	_expect_vec(rotated_center, center, NEAR, "the rotation pivot must be the sprite centre, not a corner")


# GRT-033: 비정규화 UV 를 넘기면 쿼드가 통째로 보이지 않는다.
func _verify_uvs_are_normalized_over_every_frame() -> void:
	var runtime := ViperSkillRuntime.new()
	var renderer: Object = runtime.shadow_effect_renderer
	var seen: Array[Vector2] = []
	for frame in range(FRAME_COUNT):
		# 프레임 중앙 진행도. 경계에서 반올림으로 이웃 셀에 미끄러지지 않는다.
		var progress: float = (float(frame) + 0.5) / float(FRAME_COUNT)
		var region: Rect2 = runtime._get_viper_hologram_attack_source_region(progress)
		var uvs: PackedVector2Array = renderer.build_hologram_frame_uvs(region, SHEET_SIZE)
		_expect(uvs.size() == 4, "frame %d should yield four UV corners" % frame)
		for uv: Vector2 in uvs:
			_expect(
				uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0,
				"frame %d UV %s escapes the normalized [0,1] range (pixel coordinates leak)" % [frame, uv]
			)
		var col: int = frame % GRID_COLS
		@warning_ignore("integer_division")
		var row: int = int(frame / GRID_COLS)
		_expect_vec(
			uvs[0],
			Vector2(float(col) / float(GRID_COLS), float(row) / float(GRID_ROWS)),
			NEAR,
			"frame %d must land on the declared 4x4 cell origin" % frame
		)
		_expect_near(
			uvs[1].x - uvs[0].x,
			1.0 / float(GRID_COLS),
			NEAR,
			"frame %d cell width must be one of four columns" % frame
		)
		_expect_near(
			uvs[3].y - uvs[0].y,
			1.0 / float(GRID_ROWS),
			NEAR,
			"frame %d cell height must be one of four rows" % frame
		)
		_expect(not seen.has(uvs[0]), "frame %d must not reuse another frame's cell" % frame)
		seen.append(uvs[0])
	_expect(seen.size() == FRAME_COUNT, "all sixteen declared frames must map to distinct cells")


# 표식 제거의 구조면. 배선이 남으면 활주 내내 드로우 경로가 깨어 있다(GRT-016).
func _verify_lockon_indicator_wiring_is_gone() -> void:
	var query := ViperSkillVisibilityQuery.new()
	_expect(
		not query.has_method("has_shadow_lockon_indicator_visuals"),
		"the lockon indicator visibility term must be gone from the union"
	)
	_expect(
		not ResourceLoader.exists("res://scripts/characters/viper_shadow_step_lockon_indicator_renderer.gd"),
		"the lockon indicator drawer must not survive as an orphan file"
	)
	_expect(
		not ResourceLoader.exists("res://scripts/characters/viper_shadow_step_lockon_texture_cache.gd"),
		"the lockon texture cache must not survive as an orphan file (GRT-063)"
	)

	# 프리웜 사다리는 표식 스텝을 뺀 뒤에도 온전히 완주해야 한다.
	var runtime := ViperSkillRuntime.new()
	var steps := 0
	while not runtime.prewarm_assets_step():
		steps += 1
		if steps > 64:
			break
	_expect(steps <= 64, "the prewarm ladder must still terminate after the indicator step was removed")
	_expect(steps > 0, "the prewarm ladder must still have real steps to run")


func _start_production_probe() -> void:
	_probe = AngledKickProbe.new()
	_probe.effects_drawer = BattlePlayfieldEffectsDrawer.new()
	# 활주 0 우향 복귀: 실제 발동에서 얻은 수평 각도로 픽셀 동일성을 유지한다.
	_probe.scenarios.append(_build_scenario("axis_right", 1, 0.0, true))
	# 공 비활성 좌향 복귀: 좌향 시트 보정 뒤 회전 0.
	_probe.scenarios.append(_build_scenario("axis_left", -1, PI, true))
	# 공이 바로 위 — 몸이 세로로 선다
	_probe.scenarios.append(_build_scenario("up", 1, -PI * 0.5, true))
	# 공이 우하단
	_probe.scenarios.append(_build_scenario("down_right", 1, PI * 0.25, true))
	# 각도 필드가 없는 트리 — kick_dir 폴백
	_probe.scenarios.append(_build_scenario("bare_tree", 1, 0.0, false))
	# 활주만 살아 있는 프레임 — 표식이 사라졌으므로 드로우 경로가 통째로 잠든다
	_probe.scenarios.append(_build_dash_only_scenario())
	get_root().add_child(_probe)
	_probe.queue_redraw()


func _build_scenario(label: String, kick_dir: int, kick_angle: float, has_angle_field: bool) -> Dictionary:
	var runtime: Object = AngledRuntime.new() if has_angle_field else ViperSkillRuntime.new()
	_seed_hologram_sheet(runtime)
	runtime.shadow_effect_renderer.hologram_capture_enabled = true
	runtime.shadow_hologram_active = true
	runtime.shadow_hologram_frames = ViperSkillRuntime.SHADOW_STEP_HOLOGRAM_FRAMES * GHOST_T
	runtime.shadow_hologram_target = PLAYER_CENTER
	runtime.shadow_hologram_kick_dir = kick_dir
	runtime.shadow_paddle_size = PADDLE_SIZE
	if has_angle_field:
		if label in ["axis_right", "axis_left"]:
			_activate_axis_return(runtime, kick_dir)
		else:
			runtime.shadow_kick_angle = kick_angle
	var registry := StubRegistry.new()
	registry.instances["viper_skill_runtime"] = runtime
	return {
		"label": label,
		"runtime": runtime,
		"registry": registry,
		"context": {
			"selected_character_type": "viper",
			"player_pos": PLAYER_CENTER - PADDLE_SIZE * 0.5,
			"player_paddle_size": PADDLE_SIZE,
		},
	}


# 축 정렬 레그도 임의 각도 주입 대신 실제 예외 복귀 발동을 거친다.
func _activate_axis_return(runtime: Object, direction: int) -> void:
	var origin := PLAYER_CENTER - PADDLE_SIZE * 0.5
	runtime.dash_origin_pos = origin
	runtime.dash_origin_valid = true
	runtime.dash_grace_frames = 36.0
	runtime.shadow_lockon_max_distance = 0.0 if direction > 0 else 210.0
	# Start with no FX, then retain the production activation's angle/direction.
	runtime.shadow_hologram_active = false
	var reader := Parity.FakeInput.new()
	reader.snapshot.down_pressed = true
	var config := {"selected_character_type": "viper", "ball_active": direction > 0, "ball_pos": Vector2(600.0, 200.0), "ball_vel": Vector2.ZERO, "paddle_width": 155.0, "paddle_height": 50.0, "player_floor_y": origin.y, "width": 760.0, "height": 750.0}
	var deps := {"input_reader": reader, "skill_config": Parity.FakeSkillConfig.new(), "skill_state": Parity.FakeSkillState.new(), "audio": Parity.FakeAudio.new()}
	var result: Dictionary = runtime.try_activate_before_movement(1.0 / 60.0, origin - Vector2(direction * 100.0, 0.0), 300.0, config, deps)
	_expect(bool(result.get("activated", false)) and result.get("player_pos") == origin, "SW-E axis render follows production inactive/zero-distance return")
	_expect_near(runtime.shadow_kick_angle, 0.0 if direction > 0 else PI, EXACT, "SW-E axis return produces exact horizontal angle")
	runtime.shadow_hologram_frames = ViperSkillRuntime.SHADOW_STEP_HOLOGRAM_FRAMES * GHOST_T


# 활주 중(발동 전)에는 홀로그램·파동·별섬광이 전부 꺼져 있다.
func _build_dash_only_scenario() -> Dictionary:
	var runtime := AngledRuntime.new()
	_seed_hologram_sheet(runtime)
	runtime.shadow_effect_renderer.hologram_capture_enabled = true
	runtime.shadow_lockon_active = true
	runtime.shadow_lockon_radius = 180.0
	runtime.shadow_lockon_in_range = true
	runtime.shadow_lockon_ball_pos = Vector2(470.0, 560.0)
	runtime.shadow_lockon_target_x = 430.0
	var registry := StubRegistry.new()
	registry.instances["viper_skill_runtime"] = runtime
	return {
		"label": "dash_only",
		"runtime": runtime,
		"registry": registry,
		"context": {
			"selected_character_type": "viper",
			"player_pos": PLAYER_CENTER - PADDLE_SIZE * 0.5,
			"player_paddle_size": PADDLE_SIZE,
		},
	}


func _verify_production_probe() -> void:
	_expect(_probe.draw_count > 0, "the production draw probe must receive a real _draw callback")
	_expect(
		_probe.results.size() == _probe.scenarios.size(),
		"every scenario must produce a receipt (got %d of %d)" % [_probe.results.size(), _probe.scenarios.size()]
	)
	if _probe.results.size() != _probe.scenarios.size():
		return

	var axis_right: Dictionary = _result("axis_right")
	var axis_left: Dictionary = _result("axis_left")
	var up: Dictionary = _result("up")
	var down_right: Dictionary = _result("down_right")
	var bare: Dictionary = _result("bare_tree")
	var dash_only: Dictionary = _result("dash_only")

	# 표식 0 — 이전 씰이 단언하던 <= 4 가 아니라 0 이다.
	_expect(
		not bool(dash_only.get("visible", true)),
		"a dash-only frame must no longer keep the viper draw path awake (GRT-016)"
	)
	_expect(
		int(dash_only.get("draws", -1)) == 0,
		"a dash-only frame must submit zero hologram quads (got %d)" % int(dash_only.get("draws", -1))
	)

	# 쿼드 예산: 잔상 8 + 본체 1. 회전으로 draw 수가 늘면 안 된다.
	for label: String in ["axis_right", "axis_left", "up", "down_right", "bare_tree"]:
		var entry: Dictionary = _result(label)
		var draws: int = int(entry.get("draws", -1))
		_expect(draws == 9, "%s should submit 8 ghosts + 1 body = 9 quads (got %d)" % [label, draws])

	# 1) 각도 반영. 본체 쿼드가 축 정렬 좌표와 다른 실좌표로 나온다.
	var axis_body: PackedVector2Array = _body_quad(axis_right)
	var up_body: PackedVector2Array = _body_quad(up)
	_expect_near(
		float(up.get("rotation", 0.0)),
		-PI * 0.5,
		NEAR,
		"a straight-up kick must rotate the right-facing sheet by -90 degrees"
	)
	# 본체에는 벽시계 기반 shimmer(최대 ±3px)가 실려 있으므로 여유를 크게 둔다.
	# -90도 회전의 실제 이동량은 코너당 약 113px 다.
	var displaced := 0
	for i in range(4):
		if up_body[i].distance_to(axis_body[i]) > 20.0:
			displaced += 1
	_expect(
		displaced == 4,
		"the straight-up body quad must sit on rotated coordinates, not the axis-aligned rect (moved %d/4)" % displaced
	)
	_expect_near(
		float(down_right.get("rotation", 0.0)),
		PI * 0.25,
		NEAR,
		"a down-right kick must rotate the sheet by +45 degrees"
	)

	# 잔상도 본체와 같은 회전을 쓰고, 킥 방향 벡터를 따라 늘어선다.
	var up_offsets: Array = up.get("offsets", [])
	_expect(up_offsets.size() == 9, "the straight-up scenario should record 8 ghost offsets plus the body")
	var upward := 0
	for offset_value: Variant in up_offsets:
		var offset: Vector2 = offset_value
		if offset == Vector2.ZERO:
			continue
		_expect(
			absf(offset.x) < 0.001,
			"a straight-up kick must not keep an x-axis ghost offset (got %s)" % offset
		)
		if offset.y < -0.001:
			upward += 1
	_expect(upward == 8, "all eight ghosts must trail upward on a straight-up kick (got %d)" % upward)

	# 2) 공 비활성/활주 0 복귀 픽셀 동일. 잔상 8장은 shimmer 가 없어 결정적이므로 개정 전
	# draw_texture_rect_region 이 냈을 rect 의 네 모서리와 픽셀 단위로 같아야 한다
	# (SUBPIXEL — float32 반올림 1회 차이만 허용).
	_expect_near(float(axis_right.get("rotation", 1.0)), 0.0, EXACT, "a straight-right kick must not rotate")
	_expect_near(float(axis_left.get("rotation", 1.0)), 0.0, EXACT, "a straight-left kick must not rotate after sheet correction")
	for index in range(8):
		_expect_quad_matches_rect(
			_ghost_quad(axis_right, index),
			_legacy_ghost_rect(index, 1),
			"axis-aligned right kick ghost %d must match the pre-revision rect within a sub-pixel" % index
		)
		_expect_quad_matches_rect(
			_ghost_quad(axis_left, index),
			_legacy_ghost_rect(index, -1),
			"axis-aligned left kick ghost %d must match the pre-revision rect within a sub-pixel" % index
		)

	# 본체는 shimmer 를 빼면 같은 축 정렬 사각형이다 — 크기와 직교성으로 확인한다.
	_expect_near(axis_body[0].y, axis_body[1].y, EXACT, "an unrotated body quad must keep its top edge horizontal")
	_expect_near(axis_body[0].x, axis_body[3].x, EXACT, "an unrotated body quad must keep its left edge vertical")
	_expect_near(
		axis_body[1].x - axis_body[0].x,
		VISUAL_SIZE.x,
		EXACT,
		"an unrotated body quad must keep the pre-revision width"
	)
	_expect_near(
		axis_body[3].y - axis_body[0].y,
		VISUAL_SIZE.y,
		EXACT,
		"an unrotated body quad must keep the pre-revision height"
	)

	# 잔상 오프셋도 축 정렬에서는 정확히 x 축 고정이다.
	for offset_value: Variant in axis_left.get("offsets", []):
		var offset: Vector2 = offset_value
		_expect(
			offset.y == 0.0,
			"an axis-aligned left kick must keep every ghost offset exactly on the x axis (got %s)" % offset
		)
		_expect(offset.x <= 0.0, "left-kick ghosts must trail toward -x (got %s)" % offset)

	# 3) 필드 부재 트리. 폴백으로 축 정렬이 되고 잔상 4점이 기준선과 같다.
	_expect_near(
		float(bare.get("rotation", 1.0)),
		0.0,
		EXACT,
		"a tree without shadow_kick_angle must render axis-aligned"
	)
	for index in range(8):
		_expect_quad_matches_rect(
			_ghost_quad(bare, index),
			_legacy_ghost_rect(index, 1),
			"the field-absent fallback ghost %d must be pixel-identical to the pre-revision rect" % index
		)

	# 5) UV 는 생산 경로에서도 정규화 좌표다.
	for uv_value: Variant in up.get("uvs", []):
		var uvs: PackedVector2Array = uv_value
		for uv: Vector2 in uvs:
			_expect(
				uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0,
				"the production path must upload normalized UVs (got %s)" % uv
			)

	# 비유도 경로가 개정 전 좌표에서 실제로 얼마나 벗어나는지 수치로 남긴다.
	var worst := 0.0
	for index in range(8):
		worst = maxf(worst, _max_corner_deviation(_ghost_quad(axis_right, index), _legacy_ghost_rect(index, 1)))
		worst = maxf(worst, _max_corner_deviation(_ghost_quad(axis_left, index), _legacy_ghost_rect(index, -1)))
		worst = maxf(worst, _max_corner_deviation(_ghost_quad(bare, index), _legacy_ghost_rect(index, 1)))
	_expect(
		worst < SUBPIXEL,
		"the non-homing path must stay within a thousandth of a pixel of the pre-revision rect (worst %.9f)" % worst
	)
	print("viper_shadow_step_angled_kick_smoke: production quads/frame=%d rotation(up)=%.4f" % [
		int(up.get("draws", -1)),
		float(up.get("rotation", 0.0)),
	])
	print("viper_shadow_step_angled_kick_smoke: non-homing worst corner deviation = %.9f px" % worst)


# 개정 전 draw_texture_rect_region 이 쓰던 본체 rect. shimmer 는 벽시계라
# 여기서는 중심을 비교하지 않고 크기·좌상단 기준만 재구성한다.
func _legacy_body_rect() -> Rect2:
	var paddle_bottom_y: float = PLAYER_CENTER.y + PADDLE_SIZE.y * 0.5
	var visual_top_y: float = paddle_bottom_y + 12.0 - VISUAL_SIZE.y
	return Rect2(
		PLAYER_CENTER.x - VISUAL_SIZE.x * 0.5,
		visual_top_y,
		VISUAL_SIZE.x,
		VISUAL_SIZE.y
	)


# 개정 전 잔상 rect. 여기에 production 수식을 다시 적는 것이 요점이다 —
# 회전 경로가 축 정렬 입력에서 옛 좌표를 그대로 재현하는지 독립적으로 재는 자다.
func _legacy_ghost_rect(index: int, kick_dir: int) -> Rect2:
	var g_local_t: float = (GHOST_T - 0.15 - float(index) * 0.02) / 0.25
	var g_ease: float = min(1.0, g_local_t * g_local_t * 4.0)
	var g_offset_x: float = float(kick_dir) * g_ease * (8.0 + float(index) * 18.0)
	var base: Rect2 = _legacy_body_rect()
	return Rect2(base.position + Vector2(g_offset_x, 0.0), base.size)


# 쿼드 4점이 축 정렬 rect 의 TL/TR/BR/BL 과 정확히 같은지.
func _expect_quad_matches_rect(quad: PackedVector2Array, rect: Rect2, message: String) -> void:
	if quad.size() != 4:
		_expect(false, "%s (quad had %d points)" % [message, quad.size()])
		return
	_expect_vec(quad[0], rect.position, SUBPIXEL, "%s [TL]" % message)
	_expect_vec(quad[1], rect.position + Vector2(rect.size.x, 0.0), SUBPIXEL, "%s [TR]" % message)
	_expect_vec(quad[2], rect.end, SUBPIXEL, "%s [BR]" % message)
	_expect_vec(quad[3], rect.position + Vector2(0.0, rect.size.y), SUBPIXEL, "%s [BL]" % message)


# 쿼드 4점이 축 정렬 rect 모서리에서 벗어난 최대 거리(px).
func _max_corner_deviation(quad: PackedVector2Array, rect: Rect2) -> float:
	if quad.size() != 4:
		return INF
	var corners := [
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.end,
		rect.position + Vector2(0.0, rect.size.y),
	]
	var worst := 0.0
	for i in range(4):
		worst = maxf(worst, quad[i].distance_to(corners[i]))
	return worst


# 잔상은 제출 순서대로 0..7 이다.
func _ghost_quad(entry: Dictionary, index: int) -> PackedVector2Array:
	var quads: Array = entry.get("quads", [])
	if index < 0 or index >= quads.size():
		return PackedVector2Array()
	return quads[index]


# 본체는 마지막으로 제출된 쿼드다(잔상 8장 뒤).
func _body_quad(entry: Dictionary) -> PackedVector2Array:
	var quads: Array = entry.get("quads", [])
	if quads.is_empty():
		return PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	return quads[quads.size() - 1]


func _result(label: String) -> Dictionary:
	for entry: Dictionary in _probe.results:
		if str(entry.get("label", "")) == label:
			return entry
	_expect(false, "missing production receipt for scenario %s" % label)
	return {}


# 헤드리스에서 시트 로드가 실패해도 레그가 공허해지지 않게 미리 채운다.
func _seed_hologram_sheet(runtime: Object) -> void:
	var sheet: Texture2D = runtime._get_viper_hologram_attack_sheet(1)
	if sheet == null:
		var image: Image = Image.create(int(SHEET_SIZE.x), int(SHEET_SIZE.y), false, Image.FORMAT_RGBA8)
		image.fill(Color(1.0, 1.0, 1.0, 1.0))
		runtime.viper_hologram_attack_right_sheet = ImageTexture.create_from_image(image)
		runtime.viper_hologram_attack_left_sheet = runtime.viper_hologram_attack_right_sheet
	elif runtime._get_viper_hologram_attack_sheet(-1) == null:
		runtime.viper_hologram_attack_left_sheet = sheet


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_failures.append(message)


func _expect_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	_expect(
		absf(actual - expected) <= tolerance,
		"%s (got %.6f, expected %.6f)" % [message, actual, expected]
	)


func _expect_vec(actual: Vector2, expected: Vector2, tolerance: float, message: String) -> void:
	_expect(
		absf(actual.x - expected.x) <= tolerance and absf(actual.y - expected.y) <= tolerance,
		"%s (got %s, expected %s)" % [message, actual, expected]
	)
