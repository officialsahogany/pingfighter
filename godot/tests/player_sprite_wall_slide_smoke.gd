extends SceneTree

# 벽 끝 여백 상쇄 씰.
#
# 회귀: 플레이어 스프라이트 셀(160)과 물리 패들(155)이 둘 다
# `player_paddle_scale` 로 커지므로 셀 안 투명 여백도 배율만큼 커진다. 그래서
# 패들이 벽에 완전히 붙어도 캐릭터 그림은 벽에서 `(셀 여백 - 2.5) x 배율` 만큼
# 떨어져 멈추고, 패들이 커질수록 그 틈이 선형으로 벌어진다.
#
# 봉인 대상:
#   1. 표 커버리지 — **실제 시트 카탈로그 전체**와 생성 표를 대조한다. 대표
#      몇 장만 확인하면 새 시트가 추가돼도 GREEN이라 드리프트를 못 잡는다.
#   2. 앵커 정책 — 인접 프레임 이동량이 예산(<=6px) 이내인 시트는 프레임별 앵커로
#      전 프레임이 벽에 닿고, 초과 시트만 시트 앵커를 쓴다. 표의 등재 여부가
#      실측 이동량과 일치하는지 대조한다.
#   3. 벽 접촉 — 유휴 / 이동 / 타격을 1.0 / 1.5 / 2.0 배로 실제 draw 관통 검사.
#   4. 타격 런지 + 글리치 흔들림 + **회전**이 그림을 벽 밖으로 밀지 못한다.
#   5. 시간 기반 프레임 시트는 앵커 조회와 draw 가 같은 프레임을 본다.
#   6. 물리 패들 / 공 판정 불변.
#
# 씰은 렌더러의 공개 draw() 를 관통한 뒤 실제 합성된 rect 를 읽는다. 헬퍼를
# 직접 부르는 레그만 두면 draw rect 합성 한 줄이 빠져도 GREEN 이 된다.

const PlayerSpriteWallSlide := preload("res://scripts/characters/player_sprite_wall_slide.gd")
const PlayerSpriteBodyInsets := preload("res://scripts/resources/player_sprite_body_insets.gd")
const Stage1PlayerActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const BattleCommandoSpritePaths := preload("res://scripts/resources/battle_commando_sprite_paths.gd")
const BattleViperSpritePaths := preload("res://scripts/resources/battle_viper_sprite_paths.gd")

const PLAY_LEFT := 0.0
const PLAY_RIGHT := 760.0
const BASE_PADDLE_WIDTH := 155.0
const BASE_CELL_DRAW := 160.0
const PADDLE_SCALES: Array[float] = [1.0, 1.5, 2.0]

var _failures: Array[String] = []
# draw 시그널 콜백이 읽는 컨텍스트. GDScript 람다는 값 캡처라 지역 변수를 재대입해도
# 콜백에는 전달되지 않는다 — 반드시 멤버를 통해 넘긴다.
var _pending_draw_context: Dictionary = {}
var _walk_left_sheet: Texture2D
var _walk_right_sheet: Texture2D


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_table_covers_the_whole_sheet_catalog()
	_test_anchor_matches_independently_measured_body_pixels()
	_test_anchor_is_stable_across_frames_of_a_sheet()
	_test_offset_is_zero_at_midfield()
	_test_larger_paddle_does_not_widen_the_residual_gap()
	_test_slide_never_pushes_the_anchor_past_the_wall()
	_test_zero_inset_is_clamped_but_unknown_is_not()
	_test_per_frame_anchor_touches_every_frame_within_motion_budget()
	_test_flip_swaps_left_and_right_margins()
	_test_clamp_absorbs_hit_lunge_and_glitch_wiggle()
	await _test_live_draw_touches_the_wall_across_scales_and_states()
	await _test_live_zero_inset_flying_kick_stays_inside_the_wall()
	await _test_live_rotated_throw_pose_stays_inside_the_wall()
	await _test_time_based_sheets_pin_the_frame_for_anchor_and_draw()

	if _failures.is_empty():
		print("player_sprite_wall_slide_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


# --- 1. 카탈로그 전수 대조 ----------------------------------------------------

func _test_table_covers_the_whole_sheet_catalog() -> void:
	var table: Dictionary = PlayerSpriteBodyInsets.SHEET_BODY_INSET_RATIOS
	var skipped: Dictionary = PlayerSpriteBodyInsets.SKIPPED_SHEETS
	var sources: Array = PlayerSpriteBodyInsets.SOURCE_SCRIPTS

	# 생성기가 훑는 스크립트 목록 자체가 낡지 않았는지 먼저 본다. 새 캐릭터의
	# sprite_paths 스크립트가 생기면 생성기에도 등록해야 한다.
	var registered_sources := {}
	for source in sources:
		registered_sources[str(source)] = true
	for discovered in _discover_player_sprite_path_scripts():
		_expect(
			registered_sources.has(discovered),
			"%s 가 생성기 SOURCE_SCRIPTS 에 없다 — 그 캐릭터 시트 전체가 벽 보정에서 누락된다"
				% discovered
		)

	var catalog: Array[String] = []
	for source in sources:
		catalog.append_array(_extract_png_paths(str(source)))
	_expect(
		catalog.size() >= 90,
		"시트 카탈로그가 비정상적으로 작다(%d) — SOURCE_SCRIPTS 읽기 실패 의심" % catalog.size()
	)

	var uncovered: Array[String] = []
	for sheet_path in catalog:
		if table.has(sheet_path) or skipped.has(sheet_path):
			continue
		uncovered.append(sheet_path)
	_expect(
		uncovered.is_empty(),
		"생성 표에도 SKIPPED 목록에도 없는 시트 %d장 — py tools/measure_player_sprite_body_insets.py 재실행 필요: %s"
			% [uncovered.size(), uncovered]
	)

	for sheet_path in table.keys():
		var ratios: Variant = table[sheet_path]
		_expect(
			ratios is Vector2 and (ratios as Vector2).x >= 0.0 and (ratios as Vector2).y >= 0.0
				and (ratios as Vector2).x < 0.5 and (ratios as Vector2).y < 0.5,
			"%s 앵커 비율이 범위를 벗어났다: %s" % [sheet_path, ratios]
		)

	# SKIPPED 는 자동 면책 목록이면 안 된다. 생성기가 측정 실패를 전부 여기에
	# 흘려보내면 "지원 안 하는 격자로 만든 새 바디 시트"가 재생성 후에도 보정 0인
	# 채 GREEN이 된다. 아래 두 단언이 그 경로를 막는다.
	for sheet_path in skipped.keys():
		var reason: String = str(skipped[sheet_path])
		_expect(
			reason.length() >= 8 and reason != "missing" and reason != "not a body-sheet grid"
				and reason != "no margin",
			"%s 의 SKIPPED 사유가 자동 생성 문구다(%s) — 생성기 EXPECTED_SKIPS 에 사람이 사유를 적어야 한다"
				% [sheet_path, reason]
		)
		# 실제로 측정 가능한 바디 시트가 면책 목록에 들어가 있으면 그 시트는
		# 보정 없이 조용히 출하된다.
		var texture: Variant = load(sheet_path) if ResourceLoader.exists(sheet_path) else null
		if texture is Texture2D:
			var size: Vector2 = (texture as Texture2D).get_size()
			var measurable: bool = (
				int(size.x) % 160 == 0
				and int(size.y) % 160 == 0
				and _measure_anchor_from_pixels(sheet_path).x > 0.0
			)
			_expect(
				not measurable,
				"%s 는 측정 가능한 바디 시트인데 SKIPPED 에 있다 — 보정 없이 출하된다" % sheet_path
			)


# --- 2. 앵커 독립 재측정 ------------------------------------------------------

func _test_anchor_matches_independently_measured_body_pixels() -> void:
	# 아래 라이브 레그들은 표에서 읽은 앵커를 기대값으로도 쓰므로 표가 통째로
	# 틀려도 통과한다(자기순환). 여기서 실제 PNG 픽셀로 앵커를 다시 계산해
	# 그 순환을 끊는다 — 생성기 회귀와 표 손편집을 함께 잡는다.
	for sheet_path in [
		BattleCommandoSpritePaths.COMMANDO_PLAYER_IDLE_SHEET_PATH,
		BattleCommandoSpritePaths.COMMANDO_PLAYER_WALK_RIGHT_SHEET_PATH,
	]:
		var measured: Vector2 = _measure_anchor_from_pixels(sheet_path)
		if measured.x < 0.0:
			continue
		var texture: Texture2D = load(sheet_path)
		var stored: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false)
		# 누출 0 계약: 앵커는 raw bbox 최소 여백보다 **느슨할 수 없다**. 느슨하면
		# 그만큼의 픽셀이 벽 밖 = 필러 배경 위에 그려진다(플레이필드는 클립 없음).
		_expect(
			stored.x <= measured.x + 0.0001 and stored.y <= measured.y + 0.0001,
			"%s 앵커가 raw 여백보다 느슨하다: 표=%s raw=%s -> 그 차이만큼 필러 위로 샌다"
				% [sheet_path, stored, measured]
		)
		_expect(
			absf(stored.x - measured.x) <= 0.0021 and absf(stored.y - measured.y) <= 0.0021,
			"%s 앵커가 실제 픽셀 재측정과 다르다: 표=%s 실측=%s (생성기 재실행 필요)"
				% [sheet_path, stored, measured]
		)
		# 진단값(SHEET_RESIDUAL_PX)도 실제 픽셀과 대조한다. 이 값이 그 시트에서
		# 벽에 못 닿는 최대 폭이므로, 조용히 늘어나면 아트 회귀 신호다.
		var residual: float = _measure_residual_px(sheet_path)
		var recorded: int = int(PlayerSpriteBodyInsets.SHEET_RESIDUAL_PX.get(sheet_path, -1))
		_expect(
			recorded >= 0 and absf(float(recorded) - residual) <= 1.0,
			"%s 잔여 진단값이 실측과 다르다: 표=%d 실측=%.0f" % [sheet_path, recorded, residual]
		)
		_expect(
			residual <= 4.0,
			"%s 프레임별 잔여가 %.0fpx — 라이브 매트릭스 픽스처로 쓰기엔 벽 접촉이 흔들린다"
				% [sheet_path, residual]
		)


# --- 3. 앵커 안정성 (프레임 추종 금지) ----------------------------------------

func _test_anchor_is_stable_across_frames_of_a_sheet() -> void:
	# region 을 주지 않은 조회는 **시트 앵커**를 돌려줘야 한다. 이게 흔들리면
	# 이동량 예산을 넘는 시트의 폴백 경로가 프레임을 따라가 버린다.
	var sheet_path: String = BattleCommandoSpritePaths.COMMANDO_PLAYER_IDLE_SHEET_PATH
	var texture: Texture2D = load(sheet_path)
	if texture == null:
		_failures.append("앵커 안정성 픽스처 로드 실패: %s" % sheet_path)
		return
	var first: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false)
	_expect(first != Vector2.ZERO, "%s 앵커를 표에서 못 읽었다" % sheet_path)
	# 같은 텍스처를 몇 번을 조회하든, 어떤 프레임을 그리든 같은 값이어야 한다.
	for _i in range(4):
		_expect(
			PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false) == first,
			"시트 앵커가 조회마다 달라진다 — 프레임 추종은 스프라이트를 순간이동시킨다"
		)


# --- 3. 중앙부 무보정 ---------------------------------------------------------

func _test_offset_is_zero_at_midfield() -> void:
	var inset := Vector2(0.30, 0.30)
	var center_x: float = (PLAY_RIGHT - PLAY_LEFT) * 0.5 - BASE_PADDLE_WIDTH * 0.5
	var offset: float = PlayerSpriteWallSlide.resolve_offset_x(
		center_x, BASE_PADDLE_WIDTH, BASE_CELL_DRAW, PLAY_LEFT, PLAY_RIGHT, inset
	)
	_expect(
		is_equal_approx(offset, 0.0),
		"중앙에서는 보정이 0이어야 한다(패들 중앙 대비 어긋남 금지), got %f" % offset
	)


# --- 4. 원 증상: 패들이 커질수록 틈이 벌어진다 --------------------------------

func _test_larger_paddle_does_not_widen_the_residual_gap() -> void:
	var inset: Vector2 = _live_idle_inset()
	if inset == Vector2.ZERO:
		return
	var uncorrected: Array[float] = []
	var corrected: Array[float] = []
	for scale in PADDLE_SCALES:
		var paddle_width: float = BASE_PADDLE_WIDTH * scale
		var draw_width: float = BASE_CELL_DRAW * scale
		var offset: float = PlayerSpriteWallSlide.resolve_offset_x(
			PLAY_LEFT, paddle_width, draw_width, PLAY_LEFT, PLAY_RIGHT, inset
		)
		uncorrected.append(_body_left_edge(PLAY_LEFT, paddle_width, draw_width, inset.x, 0.0) - PLAY_LEFT)
		corrected.append(_body_left_edge(PLAY_LEFT, paddle_width, draw_width, inset.x, offset) - PLAY_LEFT)

	# 대조군: 보정이 없으면 틈이 배율에 비례해 실제로 커진다(회귀의 존재 증명).
	_expect(
		uncorrected[2] > uncorrected[0] * 1.9,
		"보정 없는 틈은 2배 패들에서 ~2배여야 한다(픽스처 무효): %s" % [uncorrected]
	)
	for index in range(PADDLE_SCALES.size()):
		_expect(
			absf(corrected[index]) <= 0.01,
			"패들 배율 %.1f 에서 남은 틈이 0이어야 한다, got %f (보정 전 %f)"
				% [PADDLE_SCALES[index], corrected[index], uncorrected[index]]
		)


# --- 5. 벽 넘침 금지 ----------------------------------------------------------

func _test_slide_never_pushes_the_anchor_past_the_wall() -> void:
	var unknown: float = PlayerSpriteWallSlide.resolve_offset_x(
		PLAY_LEFT, BASE_PADDLE_WIDTH, BASE_CELL_DRAW, PLAY_LEFT, PLAY_RIGHT,
		PlayerSpriteWallSlide.UNKNOWN_INSET
	)
	_expect(
		is_equal_approx(unknown, 0.0),
		"표에 없는 시트는 보정하지 않아야 한다, got %f" % unknown
	)
	# 셀이 패들보다 훨씬 넓으면 centered_margin 이 음수라 gap <= 0 -> 보정 없음.
	var overhanging: float = PlayerSpriteWallSlide.resolve_offset_x(
		PLAY_LEFT, BASE_PADDLE_WIDTH, BASE_PADDLE_WIDTH * 3.0, PLAY_LEFT, PLAY_RIGHT, Vector2(0.05, 0.05)
	)
	_expect(
		is_equal_approx(overhanging, 0.0),
		"이미 벽 밖으로 나가 있는 스프라이트를 더 밀면 안 된다, got %f" % overhanging
	)

	var inset: Vector2 = _live_idle_inset()
	if inset == Vector2.ZERO:
		return
	var worst_overshoot := 0.0
	var x: float = PLAY_LEFT
	while x <= PLAY_RIGHT - BASE_PADDLE_WIDTH:
		var offset: float = PlayerSpriteWallSlide.resolve_offset_x(
			x, BASE_PADDLE_WIDTH, BASE_CELL_DRAW, PLAY_LEFT, PLAY_RIGHT, inset
		)
		worst_overshoot = maxf(
			worst_overshoot,
			PLAY_LEFT - _body_left_edge(x, BASE_PADDLE_WIDTH, BASE_CELL_DRAW, inset.x, offset)
		)
		worst_overshoot = maxf(
			worst_overshoot,
			_body_right_edge(x, BASE_PADDLE_WIDTH, BASE_CELL_DRAW, inset.y, offset) - PLAY_RIGHT
		)
		x += 1.0
	_expect(
		worst_overshoot <= 0.01,
		"보정된 바디 앵커가 벽선을 %fpx 넘어갔다" % worst_overshoot
	)


# --- 5b. 미등재 vs 유효한 0 인셋 --------------------------------------------

func _test_zero_inset_is_clamped_but_unknown_is_not() -> void:
	# 여백 0 시트(셀 가장자리까지 그림이 참)는 "보정 불필요"가 아니다. 셀 160 이
	# 패들 155 보다 넓어 그림 rect 는 벽 밖으로 2.5px x 배율 나가므로, 유효한 0 은
	# 반드시 클램프 대상이어야 한다. 미등재와 한 값으로 뭉치면 여기가 뚫린다.
	_expect(
		PlayerSpriteWallSlide.has_known_inset(Vector2.ZERO),
		"Vector2.ZERO 는 유효한 0 인셋으로 인정돼야 한다"
	)
	_expect(
		not PlayerSpriteWallSlide.has_known_inset(PlayerSpriteWallSlide.UNKNOWN_INSET),
		"UNKNOWN_INSET 은 미등재로 판정돼야 한다"
	)
	for scale in PADDLE_SCALES:
		var paddle_width: float = BASE_PADDLE_WIDTH * scale
		var draw_width: float = BASE_CELL_DRAW * scale
		var overhang: float = (draw_width - paddle_width) * 0.5
		_expect(
			overhang > 0.0,
			"픽스처 무효: 셀이 패들보다 넓지 않으면 이 레그는 의미가 없다"
		)
		# 왼쪽 벽에 붙은 상태의 그림 rect(보정 전) — 이미 overhang 만큼 나가 있다.
		var rect := Rect2(Vector2(PLAY_LEFT - overhang, 600.0), Vector2(draw_width, draw_width))
		var clamped: Rect2 = PlayerSpriteWallSlide.clamp_body_inside_walls(
			rect, Vector2.ZERO, PLAY_LEFT, PLAY_RIGHT
		)
		_expect(
			is_equal_approx(clamped.position.x, PLAY_LEFT),
			"%.1f배: 여백 0 시트가 벽 밖으로 %.2fpx 나간 채 남았다" % [scale, PLAY_LEFT - clamped.position.x]
		)
		var untouched: Rect2 = PlayerSpriteWallSlide.clamp_body_inside_walls(
			rect, PlayerSpriteWallSlide.UNKNOWN_INSET, PLAY_LEFT, PLAY_RIGHT
		)
		_expect(
			untouched == rect,
			"미등재 시트는 여백을 모르므로 클램프하면 안 된다"
		)


# --- 5c. 프레임별 앵커: 전 프레임 접촉 + 이동량 예산 -------------------------

func _test_per_frame_anchor_touches_every_frame_within_motion_budget() -> void:
	# 프레임별 앵커가 실린 시트는 **모든 프레임**이 벽에 닿아야 하고(잔여 0),
	# 그 대가인 스프라이트 이동량은 예산 안이어야 한다. 둘 다 실제 PNG 픽셀로
	# 독립 재측정해 표와 대조한다 — 표만 보면 자기순환이다.
	var budget: int = int(PlayerSpriteBodyInsets.MAX_PER_FRAME_MOTION_PX)
	_expect(budget > 0 and budget <= 12, "이동량 예산이 비정상이다: %d" % budget)

	var cell_table: Dictionary = PlayerSpriteBodyInsets.SHEET_CELL_INSETS
	_expect(cell_table.size() >= 20, "프레임별 앵커 시트가 너무 적다(%d)" % cell_table.size())

	# 표 전체: 프레임별 앵커 등재 여부가 실측 이동량과 일치해야 한다.
	for sheet_path in PlayerSpriteBodyInsets.SHEET_MOTION_PX.keys():
		var motion: int = int(PlayerSpriteBodyInsets.SHEET_MOTION_PX[sheet_path])
		_expect(
			cell_table.has(sheet_path) == (motion <= budget),
			"%s: 이동량 %dpx 인데 프레임별 등재=%s (예산 %d)"
				% [sheet_path, motion, cell_table.has(sheet_path), budget]
		)

	# 대표 시트 2장은 픽셀에서 직접 검증한다.
	for sheet_path in [
		BattleCommandoSpritePaths.COMMANDO_PLAYER_IDLE_SHEET_PATH,
		BattleCommandoSpritePaths.COMMANDO_PLAYER_WALK_RIGHT_SHEET_PATH,
	]:
		var scan: Dictionary = _scan_sheet_margins(sheet_path)
		if scan.is_empty():
			continue
		_expect(
			cell_table.has(sheet_path),
			"%s 는 이동량이 작아 프레임별 앵커가 실려야 한다" % sheet_path
		)
		var texture: Texture2D = load(sheet_path)
		var left: Array = scan["left"]
		var right: Array = scan["right"]
		var cell: float = float(scan["cell"])
		var cols: int = int(load(sheet_path).get_size().x / cell)
		var worst_gap := 0.0
		var worst_motion := 0
		var previous := Vector2.ZERO
		for index in range(left.size()):
			var region := Rect2(
				float(index % cols) * cell, float(index / cols) * cell, cell, cell
			)
			var stored: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false, region)
			# 이 프레임의 앵커는 이 프레임의 실측 여백과 같아야 한다 = 잔여 0.
			worst_gap = maxf(worst_gap, absf(stored.x * cell - float(left[index])))
			worst_gap = maxf(worst_gap, absf(stored.y * cell - float(right[index])))
			if index > 0:
				worst_motion = maxi(worst_motion, int(round(absf(stored.x - previous.x) * cell)))
				worst_motion = maxi(worst_motion, int(round(absf(stored.y - previous.y) * cell)))
			previous = stored
		_expect(
			worst_gap <= 0.51,
			"%s: 프레임별 앵커가 실측 여백과 %.2fpx 어긋난다 = 그만큼 벽에 못 닿는다"
				% [sheet_path, worst_gap]
		)
		_expect(
			worst_motion <= budget,
			"%s: 프레임별 앵커의 스프라이트 이동량이 %dpx 로 예산 %dpx 초과"
				% [sheet_path, worst_motion, budget]
		)


# --- 6. 좌우 반전 -------------------------------------------------------------

func _test_flip_swaps_left_and_right_margins() -> void:
	var sheet_path: String = BattleCommandoSpritePaths.COMMANDO_PLAYER_WALK_LEFT_SHEET_PATH
	var texture: Texture2D = load(sheet_path)
	if texture == null:
		_failures.append("반전 레그 픽스처 로드 실패: %s" % sheet_path)
		return
	var upright: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false)
	var flipped: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, true)
	_expect(upright != Vector2.ZERO, "%s 앵커를 표에서 못 읽었다" % sheet_path)
	_expect(
		is_equal_approx(flipped.x, upright.y) and is_equal_approx(flipped.y, upright.x),
		"flip_h 렌더는 좌우 앵커가 뒤바뀌어야 한다: %s vs %s" % [upright, flipped]
	)


# --- 7. 최종 변형 클램프 ------------------------------------------------------

func _test_clamp_absorbs_hit_lunge_and_glitch_wiggle() -> void:
	var inset := Vector2(0.35, 0.35)
	var draw_w := BASE_CELL_DRAW
	var base_x: float = PLAY_LEFT + BASE_PADDLE_WIDTH * 0.5 - draw_w * 0.5
	var slide: float = PlayerSpriteWallSlide.resolve_offset_x(
		PLAY_LEFT, BASE_PADDLE_WIDTH, draw_w, PLAY_LEFT, PLAY_RIGHT, inset
	)
	# 바깥쪽(-x) 타격 런지 14 + 글리치 흔들림 3 = 앵커가 벽을 17px 넘어간다.
	var lunged := Rect2(Vector2(base_x + slide - 17.0, 600.0), Vector2(draw_w, draw_w))
	var clamped: Rect2 = PlayerSpriteWallSlide.clamp_body_inside_walls(
		lunged, inset, PLAY_LEFT, PLAY_RIGHT
	)
	_expect(
		is_equal_approx(clamped.position.x + inset.x * draw_w, PLAY_LEFT),
		"바깥쪽 타격 런지는 벽선에서 멈춰야 한다, got %f" % (clamped.position.x + inset.x * draw_w)
	)
	# 안쪽(+x) 런지는 작가가 그린 모션이므로 그대로 둔다.
	var inward := Rect2(Vector2(base_x + slide + 14.0, 600.0), Vector2(draw_w, draw_w))
	_expect(
		PlayerSpriteWallSlide.clamp_body_inside_walls(inward, inset, PLAY_LEFT, PLAY_RIGHT) == inward,
		"안쪽 런지는 클램프가 건드리면 안 된다"
	)
	# 화면 흔들림은 벽도 같이 흔드니 판정에서 제외한다.
	var shaken := Rect2(Vector2(base_x + slide - 9.0, 600.0), Vector2(draw_w, draw_w))
	_expect(
		PlayerSpriteWallSlide.clamp_body_inside_walls(shaken, inset, PLAY_LEFT, PLAY_RIGHT, -9.0) == shaken,
		"셰이크만큼의 이동은 클램프 대상이 아니다"
	)


# --- 8. 라이브 draw 관통: 배율 x 상태 매트릭스 --------------------------------

func _test_live_draw_touches_the_wall_across_scales_and_states() -> void:
	var idle_sheet: Texture2D = load(BattleCommandoSpritePaths.COMMANDO_PLAYER_IDLE_SHEET_PATH)
	var walk_left_sheet: Texture2D = load(BattleCommandoSpritePaths.COMMANDO_PLAYER_WALK_LEFT_SHEET_PATH)
	var walk_right_sheet: Texture2D = load(BattleCommandoSpritePaths.COMMANDO_PLAYER_WALK_RIGHT_SHEET_PATH)
	if idle_sheet == null or walk_left_sheet == null or walk_right_sheet == null:
		_failures.append("라이브 레그 픽스처 로드 실패")
		return
	_walk_left_sheet = walk_left_sheet
	_walk_right_sheet = walk_right_sheet
	_expect(
		walk_left_sheet != walk_right_sheet,
		"픽스처 무효: 좌/우 걷기 시트가 같은 리소스면 방향 경로를 변별할 수 없다"
	)

	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var renderer: Object = Stage1PlayerActorRenderer.new()
	# 렌더러는 실제 `_draw()` 안에서만 캔버스를 그릴 수 있으므로 draw 시그널로 몬다.
	canvas.draw.connect(func() -> void:
		if not _pending_draw_context.is_empty():
			renderer.draw(canvas, _pending_draw_context, Vector2.ZERO)
	)

	# 대조군: 타격 픽스처가 실제로 런지를 만드는지 먼저 증명한다. 런지가 0이면
	# 아래 벽 레그들은 유휴와 구별이 안 돼 공허 GREEN이 된다.
	var midfield_x: float = (PLAY_RIGHT - PLAY_LEFT) * 0.5 - BASE_PADDLE_WIDTH * 0.5
	var idle_center: float = await _draw_and_get_rect_center_x(
		canvas, renderer, _build_live_context(idle_sheet, midfield_x, 1.0, false, 0)
	)
	var lunged_center: float = await _draw_and_get_rect_center_x(
		canvas, renderer, _build_live_context(idle_sheet, midfield_x, 1.0, false, -1)
	)
	_expect(
		absf(lunged_center - idle_center) >= 10.0,
		"픽스처 무효: 타격 런지가 %.2fpx 밖에 안 된다 — 타격 레그가 유휴와 동일해진다"
			% absf(lunged_center - idle_center)
	)
	_expect(
		lunged_center < idle_center,
		"player_hit_side=-1 은 왼쪽(바깥) 런지여야 한다: idle=%.2f lunged=%.2f" % [idle_center, lunged_center]
	)

	for scale in PADDLE_SCALES:
		# 유휴 / 이동 / 타격(바깥쪽 런지) 3상태 x 좌우 벽.
		await _assert_live_wall_contact(canvas, renderer, idle_sheet, scale, "유휴", false, 0, false)
		await _assert_live_wall_contact(canvas, renderer, walk_left_sheet, scale, "이동", true, 0, false)
		await _assert_live_wall_contact(canvas, renderer, idle_sheet, scale, "타격(바깥)", false, -1, false)
		await _assert_live_wall_contact(canvas, renderer, idle_sheet, scale, "유휴", false, 0, true)
		# 우측 벽 이동은 walk_direction=1 로 우측 걷기 시트를 태우는 별도 생산 경로다.
		await _assert_live_wall_contact(canvas, renderer, walk_right_sheet, scale, "이동", true, 0, true)
		await _assert_live_wall_contact(canvas, renderer, idle_sheet, scale, "타격(바깥)", false, 1, true)

	# 시각 전용 계약: 컨텍스트의 물리 패들 위치는 draw 로 변하지 않는다.
	_expect(
		_pending_draw_context.get("player_pos", Vector2.ONE).y == 700.0,
		"벽 보정은 시각 전용 — player_pos 를 건드리면 안 된다"
	)
	canvas.queue_free()


func _draw_and_get_rect_center_x(canvas: Node2D, renderer: Object, context: Dictionary) -> float:
	_pending_draw_context = context
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var rect: Rect2 = renderer.get("last_player_visual_rect")
	return rect.position.x + rect.size.x * 0.5


func _assert_live_wall_contact(
	canvas: Node2D,
	renderer: Object,
	sheet: Texture2D,
	scale: float,
	label: String,
	moving: bool,
	hit_side: int,
	right_wall: bool
) -> void:
	var paddle_width: float = BASE_PADDLE_WIDTH * scale
	var player_x: float = (PLAY_RIGHT - paddle_width) if right_wall else PLAY_LEFT
	_pending_draw_context = _build_live_context(
		sheet, player_x, scale, moving, hit_side,
		1 if right_wall else -1,
		_walk_left_sheet,
		_walk_right_sheet
	)
	if moving:
		# 방향 선택 경로 직접 단언: 이 컨텍스트로 렌더러가 고르는 텍스처가 벽
		# 방향에 맞는 시트여야 한다. (인셋만 보면 두 시트 값이 1px 차라 변별력 0)
		var expected_sheet: Texture2D = _walk_right_sheet if right_wall else _walk_left_sheet
		var resolved: Dictionary = renderer.sprite_renderer.resolve_current_sprite(
			_pending_draw_context,
			Rect2(Vector2(player_x, 600.0), Vector2(BASE_CELL_DRAW, BASE_CELL_DRAW)),
			true,
			Vector2(player_x, 700.0),
			Vector2(BASE_PADDLE_WIDTH * scale, 50.0),
			Vector2.ZERO
		)
		_expect(
			resolved.get("texture", null) == expected_sheet,
			"%s벽 %.1f배 이동: walk_direction 경로가 방향에 맞는 시트를 고르지 않았다"
				% ["오른쪽" if right_wall else "왼쪽", scale]
		)
	canvas.queue_redraw()
	await process_frame
	await process_frame

	var rect: Rect2 = renderer.get("last_player_visual_rect")
	# 렌더러가 실제로 그린 프레임의 앵커를 써야 한다. 시트 앵커로 기대값을 만들면
	# 프레임별 앵커가 켜진 시트에서 픽스처가 어긋난다.
	var drawn: Dictionary = renderer.sprite_renderer.resolve_current_sprite(
		_pending_draw_context, rect, moving, Vector2(player_x, 700.0),
		Vector2(BASE_PADDLE_WIDTH * scale, 50.0), Vector2.ZERO
	)
	var inset: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(
		drawn.get("texture", null), bool(drawn.get("flip_h", false)), drawn.get("region", null)
	)
	var wall_name: String = "오른쪽" if right_wall else "왼쪽"
	if rect.size.x <= 0.0:
		_failures.append("%s %.1f배 %s: draw 가 rect 를 남기지 않았다" % [wall_name, scale, label])
		return

	if right_wall:
		var body_right: float = rect.position.x + rect.size.x - inset.y * rect.size.x
		_expect(
			body_right <= PLAY_RIGHT + 0.01,
			"%s벽 %.1f배 %s: 바디가 벽선을 %.2fpx 넘었다" % [wall_name, scale, label, body_right - PLAY_RIGHT]
		)
		if hit_side == 0:
			_expect(
				absf(body_right - PLAY_RIGHT) <= 0.01,
				"%s벽 %.1f배 %s: 바디 우측이 벽선에 닿아야 한다, 틈 %.2fpx"
					% [wall_name, scale, label, PLAY_RIGHT - body_right]
			)
		return

	var body_left: float = rect.position.x + inset.x * rect.size.x
	_expect(
		body_left >= PLAY_LEFT - 0.01,
		"%s벽 %.1f배 %s: 바디가 벽선을 %.2fpx 넘었다" % [wall_name, scale, label, PLAY_LEFT - body_left]
	)
	if hit_side == 0:
		_expect(
			absf(body_left - PLAY_LEFT) <= 0.01,
			"%s벽 %.1f배 %s: 바디 좌측이 벽선에 닿아야 한다, 틈 %.2fpx"
				% [wall_name, scale, label, body_left - PLAY_LEFT]
		)


# --- 9. 시간 기반 프레임 시트 라이브 벽 밀착 (플라잉킥) -----------------------

func _test_live_zero_inset_flying_kick_stays_inside_the_wall() -> void:
	# 플라잉킥은 Time.get_ticks_msec() 로 프레임이 정해지는 시간 기반 시트다.
	# 옛 도트 시트는 셀 가장자리까지 그림이 차 인셋 0(셀 오버행 클램프)이 관심사였고,
	# 회화 세린 시트(2026-09-19)는 여백이 있어 슬라이드가 걸린다. 어느 쪽이든 벽에서
	# 바디가 벽선 안쪽에 있고 정확히 벽선에 닿아야 한다(등재된 인셋 기준).
	var left_sheet: Texture2D = load(BattleViperSpritePaths.VIPER_PLAYER_FLYING_KICK_LEFT_SHEET_PATH)
	var right_sheet: Texture2D = load(BattleViperSpritePaths.VIPER_PLAYER_FLYING_KICK_RIGHT_SHEET_PATH)
	if left_sheet == null or right_sheet == null:
		_failures.append("플라잉킥 픽스처 로드 실패")
		return
	for sheet in [left_sheet, right_sheet]:
		var inset: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(sheet, false)
		_expect(
			PlayerSpriteWallSlide.has_known_inset(inset),
			"%s 가 표에 없다 — 여백 0 시트는 SKIPPED 가 아니라 유효한 0 으로 등재돼야 한다"
				% sheet.resource_path
		)
		_expect(
			inset.x < 0.5 and inset.y < 0.5,
			"픽스처 무효: %s 인셋(%s)이 셀 절반을 넘는다 — 바디가 없는 시트다"
				% [sheet.resource_path, inset]
		)
		# 플라잉킥 프레임은 Time.get_ticks_msec() 로 정해져 draw 와 단언 사이에
		# 바뀔 수 있다. 프레임별 앵커가 실리면 이 레그가 플레이크가 되므로,
		# 시트 앵커(프레임 무관)를 쓰는 상태임을 못 박는다.
		_expect(
			not PlayerSpriteBodyInsets.SHEET_CELL_INSETS.has(sheet.resource_path),
			"%s 에 프레임별 앵커가 실렸다 — 프레임이 시간 기반이라 이 레그가 플레이크가 된다"
				% sheet.resource_path
		)

	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var renderer: Object = Stage1PlayerActorRenderer.new()
	canvas.draw.connect(func() -> void:
		if not _pending_draw_context.is_empty():
			renderer.draw(canvas, _pending_draw_context, Vector2.ZERO)
	)

	for scale in PADDLE_SCALES:
		for kick_dir in [-1, 1]:
			for right_wall in [false, true]:
				var paddle_width: float = BASE_PADDLE_WIDTH * scale
				var player_x: float = (PLAY_RIGHT - paddle_width) if right_wall else PLAY_LEFT
				_pending_draw_context = _build_flying_kick_context(
					left_sheet, right_sheet, kick_dir, player_x, scale
				)
				canvas.queue_redraw()
				await process_frame
				await process_frame
				var rect: Rect2 = renderer.get("last_player_visual_rect")
				var wall_name: String = "오른쪽" if right_wall else "왼쪽"
				var expected_sheet: Texture2D = left_sheet if kick_dir < 0 else right_sheet
				var resolved: Dictionary = renderer.sprite_renderer.resolve_current_sprite(
					_pending_draw_context,
					rect,
					true,
					Vector2(player_x, 700.0),
					Vector2(paddle_width, 50.0),
					Vector2.ZERO
				)
				_expect(
					resolved.get("texture", null) == expected_sheet,
					"%s벽 %.1f배 플라잉킥(dir=%d): 생산 경로가 방향 시트를 고르지 않았다"
						% [wall_name, scale, kick_dir]
				)
				# region 을 넘기지 않는다: 위에서 이 시트가 시트 앵커를 쓴다는 것을
				# 확인했으므로 프레임 드리프트와 무관하게 결정적이다.
				var kick_inset: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(
					resolved.get("texture", null),
					bool(resolved.get("flip_h", false))
				)
				var kick_left: float = rect.position.x + kick_inset.x * rect.size.x
				var kick_right: float = rect.position.x + rect.size.x - kick_inset.y * rect.size.x
				_expect(
					kick_left >= PLAY_LEFT - 0.01,
					"%s벽 %.1f배 플라잉킥(dir=%d): 그림이 왼쪽 벽을 %.2fpx 넘었다"
						% [wall_name, scale, kick_dir, PLAY_LEFT - kick_left]
				)
				_expect(
					kick_right <= PLAY_RIGHT + 0.01,
					"%s벽 %.1f배 플라잉킥(dir=%d): 그림이 오른쪽 벽을 %.2fpx 넘었다"
						% [wall_name, scale, kick_dir, kick_right - PLAY_RIGHT]
				)
				# 벽에 붙어 있으므로 슬라이드 램프가 끝까지 살아 바디가 벽선에 닿아야 한다.
				var touch_gap: float = (PLAY_RIGHT - kick_right) if right_wall else (kick_left - PLAY_LEFT)
				_expect(
					absf(touch_gap) <= 0.01,
					"%s벽 %.1f배 플라잉킥(dir=%d): 바디가 벽선에 닿아야 한다, 틈 %.2fpx"
						% [wall_name, scale, kick_dir, touch_gap]
				)
	canvas.queue_free()


func _build_flying_kick_context(
	left_sheet: Texture2D,
	right_sheet: Texture2D,
	kick_dir: int,
	player_x: float,
	scale: float
) -> Dictionary:
	var context: Dictionary = _build_live_context(null, player_x, scale, false, 0)
	context.erase("player_idle_sprite_texture")
	context["selected_character_type"] = "viper"
	context["viper_flying_kick_active"] = true
	context["has_viper_flying_kick_sheet"] = true
	context["viper_flying_kick_dir"] = kick_dir
	context["viper_flying_kick_left_sheet"] = left_sheet
	context["viper_flying_kick_right_sheet"] = right_sheet
	context["viper_flying_kick_cell_width"] = BASE_CELL_DRAW
	context["viper_flying_kick_cell_height"] = BASE_CELL_DRAW
	context["viper_flying_kick_grid_cols"] = 4
	context["viper_flying_kick_frame_count"] = 8
	return context


# --- 10. 회전(투척 포즈 / 코어 플립) ----------------------------------------

func _test_live_rotated_throw_pose_stays_inside_the_wall() -> void:
	# 회전은 `_draw_rotated_texture_region` 이 rect 중심 기준으로 돌리므로 축정렬
	# 인셋만으로는 막을 수 없다. 실제 PNG opaque 여백에서 만든 내용 박스를 직접
	# 회전시킨 AABB 로 판정한다 — 런타임 공식과 독립된 재계산이다.
	var sheet_path: String = BattleViperSpritePaths.VIPER_PLAYER_THROW_SHEET_PATH
	var sheet: Texture2D = load(sheet_path)
	var scan: Dictionary = _scan_sheet_margins(sheet_path)
	if sheet == null or scan.is_empty():
		_failures.append("투척 시트 픽스처 준비 실패: %s" % sheet_path)
		return

	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var renderer: Object = Stage1PlayerActorRenderer.new()
	canvas.draw.connect(func() -> void:
		if not _pending_draw_context.is_empty():
			renderer.draw(canvas, _pending_draw_context, Vector2.ZERO)
	)

	# 실제 사용 각도: THROW_POSE_HOLD 30도 / THROW_POSE_RELEASE -20도.
	for angle in [30.0, -20.0]:
		for scale in PADDLE_SCALES:
			for right_wall in [false, true]:
				var paddle_width: float = BASE_PADDLE_WIDTH * scale
				var player_x: float = (PLAY_RIGHT - paddle_width) if right_wall else PLAY_LEFT
				_pending_draw_context = _build_throw_context(sheet, angle, player_x, scale)
				canvas.queue_redraw()
				await process_frame
				await process_frame
				var rect: Rect2 = renderer.get("last_player_visual_rect")
				var wall_name: String = "오른쪽" if right_wall else "왼쪽"
				if rect.size.x <= 0.0:
					_failures.append("%s벽 %.1f배 투척 %.0f도: rect 없음" % [wall_name, scale, angle])
					continue
				var span: Vector2 = _independent_rotated_span_x(rect, scan, angle)
				_expect(
					rect.position.x + span.x >= PLAY_LEFT - 0.51,
					"%s벽 %.1f배 투척 %.0f도: 회전 후 그림이 왼쪽 벽을 %.1fpx 넘었다"
						% [wall_name, scale, angle, PLAY_LEFT - (rect.position.x + span.x)]
				)
				_expect(
					rect.position.x + span.y <= PLAY_RIGHT + 0.51,
					"%s벽 %.1f배 투척 %.0f도: 회전 후 그림이 오른쪽 벽을 %.1fpx 넘었다"
						% [wall_name, scale, angle, (rect.position.x + span.y) - PLAY_RIGHT]
				)
	canvas.queue_free()


## 실측 여백에서 만든 내용 박스를 rect 중심 기준으로 회전시킨 x 범위.
func _independent_rotated_span_x(rect: Rect2, scan: Dictionary, angle_degrees: float) -> Vector2:
	var cell: float = float(scan["cell"])
	var left: float = float(_min_of(scan["left"])) / cell * rect.size.x
	var right: float = rect.size.x - float(_min_of(scan["right"])) / cell * rect.size.x
	var top: float = float(_min_of(scan["top"])) / cell * rect.size.y
	var bottom: float = rect.size.y - float(_min_of(scan["bottom"])) / cell * rect.size.y
	var radians: float = deg_to_rad(angle_degrees)
	var center := Vector2(rect.size.x * 0.5, rect.size.y * 0.5)
	var min_x := INF
	var max_x := -INF
	for corner in [
		Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)
	]:
		var rotated: Vector2 = center + (corner - center).rotated(radians)
		min_x = minf(min_x, rotated.x)
		max_x = maxf(max_x, rotated.x)
	return Vector2(min_x, max_x)


func _build_throw_context(sheet: Texture2D, angle: float, player_x: float, scale: float) -> Dictionary:
	var context: Dictionary = _build_live_context(null, player_x, scale, false, 0)
	context.erase("player_idle_sprite_texture")
	context["selected_character_type"] = "viper"
	context["active_item_throw_windup_active"] = true
	context["active_item_throw_windup_progress"] = 0.5
	context["active_item_throw_windup_angle_degrees"] = angle
	context["has_viper_throw_sheet"] = true
	context["viper_throw_sheet"] = sheet
	context["viper_throw_cell_width"] = BASE_CELL_DRAW
	context["viper_throw_cell_height"] = BASE_CELL_DRAW
	context["viper_throw_grid_cols"] = 4
	context["viper_throw_frame_count"] = 8
	return context


# --- 11. 시간 기반 시트: 앵커 조회와 draw 가 같은 프레임 --------------------

func _test_time_based_sheets_pin_the_frame_for_anchor_and_draw() -> void:
	# 호버 / 벽비행 / 플라잉킥은 프레임을 Time.get_ticks_msec() 로 정한다. 앵커
	# 조회(resolve_current_sprite)와 실제 draw 는 별도 호출이므로 ms 경계를 사이에
	# 두면 서로 다른 프레임을 골라 그만큼 새거나 뜬다(벽비행 1배 2px / 2배 4px).
	var hover: Texture2D = load(BattleViperSpritePaths.VIPER_PLAYER_HOVER_LEFT_SHEET_PATH)
	if hover == null:
		_failures.append("호버 시트 로드 실패")
		return
	var renderer: Object = Stage1PlayerActorRenderer.new()
	var base: Dictionary = _build_live_context(null, PLAY_LEFT, 1.0, false, 0)
	base.erase("player_idle_sprite_texture")
	base["selected_character_type"] = "viper"
	base["viper_jetpack_airborne"] = true
	base["has_viper_hover_sheet"] = true
	base["viper_hover_left_sheet"] = hover
	base["viper_hover_right_sheet"] = hover
	base["player_walk_direction"] = -1
	base["viper_hover_cell_width"] = BASE_CELL_DRAW
	base["viper_hover_cell_height"] = BASE_CELL_DRAW
	base["viper_hover_grid_cols"] = 4
	base["viper_hover_frame_count"] = 8
	base["player_sprite_sample_msec"] = 123456

	var probe := Rect2(Vector2(PLAY_LEFT, 600.0), Vector2(BASE_CELL_DRAW, BASE_CELL_DRAW))
	var pinned: Variant = _resolve_hover_region(renderer, base, probe)
	_expect(pinned is Rect2, "호버 생산 경로가 region 을 돌려주지 않았다 — 픽스처 무효")
	for _i in range(3):
		_expect(
			_resolve_hover_region(renderer, base, probe) == pinned,
			"player_sprite_sample_msec 가 실렸는데 조회마다 프레임이 달라진다"
		)
	# 대조군: 샘플 값을 바꾸면 프레임이 따라와야 한다(값이 실제로 소비되는 증거).
	var moved := false
	for candidate in [123456 + 70, 123456 + 140, 123456 + 210, 123456 + 280]:
		base["player_sprite_sample_msec"] = candidate
		if _resolve_hover_region(renderer, base, probe) != pinned:
			moved = true
			break
	_expect(moved, "player_sprite_sample_msec 를 바꿔도 프레임이 안 바뀐다 — 값이 소비되지 않는다")

	# 생산 draw 경로가 컨텍스트에 샘플을 심는지.
	var stamped: Dictionary = _build_live_context(null, PLAY_LEFT, 1.0, false, 0)
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	canvas.draw.connect(func() -> void:
		if not _pending_draw_context.is_empty():
			renderer.draw(canvas, _pending_draw_context, Vector2.ZERO)
	)
	_pending_draw_context = stamped
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		stamped.has("player_sprite_sample_msec"),
		"actor renderer draw() 가 player_sprite_sample_msec 를 심지 않는다 — 시간 기반 시트가 어긋난다"
	)
	canvas.queue_free()


func _resolve_hover_region(renderer: Object, context: Dictionary, probe: Rect2) -> Variant:
	var resolved: Dictionary = renderer.sprite_renderer.resolve_current_sprite(
		context, probe, false, Vector2(PLAY_LEFT, 700.0), Vector2(BASE_PADDLE_WIDTH, 50.0), Vector2.ZERO
	)
	return resolved.get("region", null)


# --- helpers ------------------------------------------------------------------

# 생성기(tools/measure_player_sprite_body_insets.py)와 같은 규칙을 GDScript로
# 다시 구현한다. 목적은 코드 재사용이 아니라 **독립 재측정**이므로 공유하지 않는다.
# 생성기(tools/measure_player_sprite_body_insets.py)와 같은 규칙을 GDScript로
# 다시 구현한다. 목적은 코드 재사용이 아니라 **독립 재측정**이므로 공유하지 않는다.
const ALPHA_FLOOR := 0


func _load_sheet_image(sheet_path: String) -> Image:
	var texture: Texture2D = load(sheet_path)
	if texture == null:
		_failures.append("픽셀 재측정: 텍스처 로드 실패 %s" % sheet_path)
		return null
	var image: Image = texture.get_image()
	if image == null:
		_failures.append("픽셀 재측정: get_image() 실패 %s" % sheet_path)
		return null
	if image.is_compressed():
		if image.decompress() != OK:
			_failures.append("픽셀 재측정: 압축 해제 실패 %s" % sheet_path)
			return null
	return image


## 셀별 raw bbox 좌/우 여백을 픽셀 단위로 돌려준다.
func _scan_sheet_margins(sheet_path: String) -> Dictionary:
	var image: Image = _load_sheet_image(sheet_path)
	if image == null:
		return {}
	var width: int = image.get_width()
	var height: int = image.get_height()
	if width % 160 != 0 or height % 160 != 0:
		return {}
	var cell: int = 160
	var left_margins: Array[int] = []
	var right_margins: Array[int] = []
	var top_margins: Array[int] = []
	var bottom_margins: Array[int] = []
	for row in range(height / cell):
		for col in range(width / cell):
			var first_x := -1
			var last_x := -1
			var first_y := -1
			var last_y := -1
			for x in range(cell):
				for y in range(cell):
					if image.get_pixel(col * cell + x, row * cell + y).a * 255.0 <= ALPHA_FLOOR:
						continue
					if first_x < 0:
						first_x = x
					last_x = x
					if first_y < 0 or y < first_y:
						first_y = y
					if y > last_y:
						last_y = y
			if first_x < 0:
				continue
			left_margins.append(first_x)
			right_margins.append(cell - 1 - last_x)
			top_margins.append(first_y)
			bottom_margins.append(cell - 1 - last_y)
	if left_margins.is_empty():
		return {}
	return {
		"cell": cell,
		"left": left_margins,
		"right": right_margins,
		"top": top_margins,
		"bottom": bottom_margins,
	}


## 앵커는 raw bbox 최소 여백이다 — 더 느슨하면 필러 위에 그려진다.
func _measure_anchor_from_pixels(sheet_path: String) -> Vector2:
	var scan: Dictionary = _scan_sheet_margins(sheet_path)
	if scan.is_empty():
		return Vector2(-1.0, -1.0)
	var cell: float = float(scan["cell"])
	return Vector2(float(_min_of(scan["left"])) / cell, float(_min_of(scan["right"])) / cell)


func _measure_residual_px(sheet_path: String) -> float:
	var scan: Dictionary = _scan_sheet_margins(sheet_path)
	if scan.is_empty():
		return -1.0
	var left: Array = scan["left"]
	var right: Array = scan["right"]
	return float(maxi(_max_of(left) - _min_of(left), _max_of(right) - _min_of(right)))


func _min_of(values: Array) -> int:
	var out: int = int(values[0])
	for value in values:
		out = mini(out, int(value))
	return out


func _max_of(values: Array) -> int:
	var out: int = int(values[0])
	for value in values:
		out = maxi(out, int(value))
	return out


func _live_idle_inset() -> Vector2:
	var texture: Texture2D = load(BattleCommandoSpritePaths.COMMANDO_PLAYER_IDLE_SHEET_PATH)
	if texture == null:
		_failures.append("유휴 시트 로드 실패")
		return Vector2.ZERO
	var inset: Vector2 = PlayerSpriteWallSlide.get_sheet_inset_ratios(texture, false)
	_expect(inset.x > 0.2, "픽스처 무효: 유휴 앵커가 %s 로 너무 작다" % inset)
	return inset


func _discover_player_sprite_path_scripts() -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open("res://scripts/resources")
	if dir == null:
		_failures.append("res://scripts/resources 열기 실패")
		return found
	for file_name in dir.get_files():
		if not file_name.begins_with("battle_") or not file_name.ends_with("_sprite_paths.gd"):
			continue
		if file_name.contains("boss"):
			continue
		found.append("res://scripts/resources/%s" % file_name)
	return found


func _extract_png_paths(script_path: String) -> Array[String]:
	var out: Array[String] = []
	var text: String = FileAccess.get_file_as_string(script_path)
	if text.is_empty():
		_failures.append("소스 스크립트를 읽지 못했다: %s" % script_path)
		return out
	var regex := RegEx.new()
	regex.compile('"(res://assets/sprites/[^"]+\\.png)"')
	for found in regex.search_all(text):
		out.append(found.get_string(1))
	return out


func _build_live_context(
	sheet: Texture2D,
	player_x: float,
	scale: float,
	moving: bool,
	hit_side: int,
	walk_direction: int = -1,
	walk_left_slot: Texture2D = null,
	walk_right_slot: Texture2D = null
) -> Dictionary:
	var draw_size: Vector2 = Vector2(BASE_CELL_DRAW, BASE_CELL_DRAW)
	var context := {
		"player_pos": Vector2(player_x, 700.0),
		"player_paddle_size": Vector2(BASE_PADDLE_WIDTH * scale, 50.0),
		"player_paddle_scale": scale,
		"player_idle_draw_size": draw_size,
		"player_directional_walk_draw_size": draw_size,
		"player_idle_sprite_texture": sheet,
		"player_idle_cell_width": BASE_CELL_DRAW,
		"player_idle_cell_height": BASE_CELL_DRAW,
		"player_idle_grid_cols": 4,
		"player_idle_grid_rows": 2,
		"player_idle_frame": 0,
		"player_idle_frame_count": 8,
		"player_speed": 4.0 if moving else 0.0,
		"player_anim_clock": 0.0,
		"play_left": PLAY_LEFT,
		"play_right": PLAY_RIGHT,
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
	}
	if moving:
		# 좌/우 슬롯을 **둘 다** 실어야 렌더러의 방향 선택이 실제로 갈라진다.
		# 한쪽만 넣으면 방향을 무시해도 같은 텍스처가 나와 레그가 공허해진다.
		context["player_walk_left_texture"] = walk_left_slot
		context["player_walk_right_texture"] = walk_right_slot
		context["player_directional_walk_cell_width"] = BASE_CELL_DRAW
		context["player_directional_walk_cell_height"] = BASE_CELL_DRAW
		context["player_directional_walk_grid_cols"] = 4
		context["player_directional_walk_frame_count"] = 8
		context["player_walk_direction"] = walk_direction
	if hit_side != 0:
		# 타격 런지는 draw() 안에서 player_hit_side * lunge 로 합성된다.
		context["player_hit_active"] = true
		context["player_hit_side"] = hit_side
		context["player_hit_timer"] = 0.36
		context["player_hit_anim_duration"] = 0.36
		context["player_hit_lunge_x"] = 14.0
		context["player_idle_sprite_texture"] = sheet
	return context


func _body_left_edge(
	player_x: float,
	paddle_width: float,
	draw_width: float,
	left_ratio: float,
	slide_x: float
) -> float:
	return player_x + paddle_width * 0.5 - draw_width * 0.5 + slide_x + left_ratio * draw_width


func _body_right_edge(
	player_x: float,
	paddle_width: float,
	draw_width: float,
	right_ratio: float,
	slide_x: float
) -> float:
	return player_x + paddle_width * 0.5 + draw_width * 0.5 + slide_x - right_ratio * draw_width


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
