extends SceneTree

# 활주 후딜 복귀 씰 (2026-09-20 사용자: "활주가 순식간에 지나가 어떤 모션인지 안 보인다.
# 후딜 동안 마지막 활주 자세에서 원래 자세로 되돌아오는 모션을 하면 어떨까").
# 계약(stage1_player_sprite_renderer):
#   1) 활주가 끝나고 후딜(dash_recovering)이 도는 동안 move 비활성 상태에서 대기 시트 대신
#      복귀 모션을 그린다: 전용 복귀 시트(player_dash_recover_*_texture, 한미량 2026-09-20
#      "대시 후 복귀 동작을 하나 제작")가 있으면 0→7 순재생, 없으면(세린) 활주 시트를 홀드
#      프레임(7)→0 으로 되감는다 (홀드 시퀀스 캐릭터만),
#   2) 후딜 진행 앞 80% 에 걸쳐 단조(순재생=증가, 되감기=감소), 이후 끝 프레임(서 있는 앵커) 유지,
#   3) 되감기 첫 프레임 = 활주 홀드 셀(480,160)이라 활주→후딜 전환에 점프가 없다,
#   4) 후딜 생략(total 0)·후딜 아님·활주 시트 없음·홀드 시퀀스 없는 캐릭터는 옛 동작(대기) 그대로,
#   5) 복귀는 마지막 활주 방향 시트를 쓴다(player_walk_direction 은 speed 0 이면 dash_direction).

const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")

const HOLD_FRAME := 7
const HOLD_CELL := Vector2(480.0, 160.0)
const PROGRESS_SWEEP: Array[float] = [0.0, 0.1, 0.25, 0.4, 0.55, 0.7, 0.79, 0.8, 0.95, 1.0]

var _failures: Array[String] = []
var _renderer: Object = Stage1PlayerSpriteRenderer.new()
var _dash_left: Texture2D = _make_texture(640, 320)
var _dash_right: Texture2D = _make_texture(640, 320)
var _recover_left: Texture2D = _make_texture(640, 320)
var _recover_right: Texture2D = _make_texture(640, 320)
var _idle: Texture2D = _make_texture(640, 320)
var _walk: Texture2D = _make_texture(640, 320)


func _init() -> void:
	for character in ["smasher", "viper", "blacksmith"]:
		_verify_return_sweep(character)
	_verify_recover_sheet_sweep()
	_verify_seam_with_active_hold()
	_verify_direction_follows_last_dash()
	_verify_legacy_paths_untouched()
	if _failures.is_empty():
		print("player_dash_recovery_return_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _make_texture(width: int, height: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(width, height, false, Image.FORMAT_RGBA8))


func _context(character: String, recovering: bool, progress: float, total_frames: float = 42.0, direction: int = -1, dash_active: bool = false, has_dash_sheet: bool = true, has_recover_sheet: bool = false) -> Dictionary:
	return {
		"player_dash_recover_left_texture": _recover_left if has_recover_sheet else null,
		"player_dash_recover_right_texture": _recover_right if has_recover_sheet else null,
		"has_player_dash_recover_sheet": has_recover_sheet,
		"selected_character_type": character,
		"player_speed": 0.0,
		"player_walk_direction": direction,
		"dash_active": dash_active,
		"dash_timer": 0.0,
		"dash_elapsed_frames": 0.0,
		"dash_direction": float(direction),
		"dash_recovering": recovering,
		"dash_recovery_total_frames": total_frames,
		"dash_recovery_progress": progress,
		"has_player_directional_dash_sheet": has_dash_sheet,
		"player_directional_dash_frame_count": 8,
		"player_directional_dash_grid_cols": 4,
		"player_directional_dash_cell_width": 160.0,
		"player_directional_dash_cell_height": 160.0,
		"player_dash_left_texture": _dash_left if has_dash_sheet else null,
		"player_dash_right_texture": _dash_right if has_dash_sheet else null,
		"player_idle_sprite_texture": _idle,
		"player_idle_frame": 0,
		"player_idle_frame_count": 8,
		"player_idle_grid_cols": 4,
		"player_idle_grid_rows": 2,
		"player_walk_left_texture": _walk,
		"player_walk_right_texture": _walk,
		"player_sprite_frame": 0,
	}


func _resolve(context: Dictionary, move_active: bool = false) -> Dictionary:
	return _renderer.resolve_current_sprite(
		context,
		Rect2(Vector2(500.0, 600.0), Vector2(160.0, 160.0)),
		move_active,
		Vector2(500.0, 700.0),
		Vector2(155.0, 50.0),
		Vector2.ZERO
	)


func _frame_of(region: Variant) -> int:
	if not (region is Rect2):
		return -1
	var rect: Rect2 = region
	return int(rect.position.x / 160.0) + int(rect.position.y / 160.0) * 4


func _verify_return_sweep(character: String) -> void:
	var previous_frame: int = HOLD_FRAME
	for progress in PROGRESS_SWEEP:
		var context: Dictionary = _context(character, true, progress)
		var resolved: Dictionary = _resolve(context)
		_expect(resolved.get("texture", null) == _dash_left,
			"%s 후딜 %.2f: 대기 시트가 아니라 활주 시트를 되감아야 한다" % [character, progress])
		var frame: int = _frame_of(resolved.get("region", null))
		_expect(frame == _renderer.call("_get_player_dash_recovery_frame", context),
			"%s 후딜 %.2f: draw 경로 프레임(%d)이 복귀 프레임 계산과 다르다" % [character, progress, frame])
		_expect(frame <= previous_frame,
			"%s 후딜 %.2f: 되감기는 단조 감소여야 한다 (%d -> %d)" % [character, progress, previous_frame, frame])
		if progress <= 0.0:
			_expect(frame == HOLD_FRAME, "%s 후딜 시작은 홀드 프레임 %d 여야 한다 (got %d)" % [character, HOLD_FRAME, frame])
		if progress >= 0.8:
			_expect(frame == 0, "%s 후딜 %.2f: 80%% 이후는 0 프레임(앵커 포즈)을 들어야 한다 (got %d)" % [character, progress, frame])
		previous_frame = frame
	# 되감기 도중 실제로 중간 프레임을 거친다(홀드→0 으로 점프하지 않는다).
	var mid_frame: int = _frame_of(_resolve(_context(character, true, 0.4)).get("region", null))
	_expect(mid_frame > 0 and mid_frame < HOLD_FRAME, "%s 후딜 40%%: 중간 프레임을 거쳐야 한다 (got %d)" % [character, mid_frame])


func _verify_recover_sheet_sweep() -> void:
	# 전용 복귀 시트가 있으면 되감기가 아니라 복귀 시트를 0→7 로 순재생한다.
	var previous_frame: int = -1
	for progress in PROGRESS_SWEEP:
		var context: Dictionary = _context("smasher", true, progress, 42.0, -1, false, true, true)
		var resolved: Dictionary = _resolve(context)
		_expect(resolved.get("texture", null) == _recover_left,
			"복귀 시트 %.2f: 활주 시트 되감기가 아니라 전용 복귀 시트를 그려야 한다" % progress)
		var frame: int = _frame_of(resolved.get("region", null))
		_expect(frame >= previous_frame, "복귀 시트 %.2f: 순재생은 단조 증가여야 한다 (%d -> %d)" % [progress, previous_frame, frame])
		if progress <= 0.0:
			_expect(frame == 0, "복귀 시트 시작은 0 프레임(서핑 홀드 포즈)이어야 한다 (got %d)" % frame)
		if progress >= 0.8:
			_expect(frame == HOLD_FRAME, "복귀 시트 %.2f: 80%% 이후는 마지막 프레임(앵커)을 들어야 한다 (got %d)" % [progress, frame])
		previous_frame = frame
	var mid_frame: int = _frame_of(_resolve(_context("smasher", true, 0.4, 42.0, -1, false, true, true)).get("region", null))
	_expect(mid_frame > 0 and mid_frame < HOLD_FRAME, "복귀 시트 40%%: 중간 프레임을 거쳐야 한다 (got %d)" % mid_frame)
	var right: Dictionary = _resolve(_context("smasher", true, 0.2, 42.0, 1, false, true, true))
	_expect(right.get("texture", null) == _recover_right, "오른쪽 활주 뒤 후딜은 오른쪽 복귀 시트를 써야 한다")
	# 복귀 시트가 없는 캐릭터(세린)는 되감기 폴백 그대로.
	var fallback: Dictionary = _resolve(_context("viper", true, 0.0))
	_expect(fallback.get("texture", null) == _dash_left and _frame_of(fallback.get("region", null)) == HOLD_FRAME,
		"복귀 시트가 없으면 활주 시트 되감기(홀드 프레임부터)로 폴백해야 한다")


func _verify_seam_with_active_hold() -> void:
	# 활주 마지막 프레임(홀드) 과 후딜 첫 프레임이 같은 셀이어야 전환에 점프가 없다.
	var active_context: Dictionary = _context("smasher", false, 0.0, 42.0, -1, true)
	active_context["dash_timer"] = 3.0
	active_context["dash_elapsed_frames"] = 12.0
	var active_region: Rect2 = _renderer.call("_get_player_directional_dash_region", active_context)
	var recovery_region: Variant = _resolve(_context("smasher", true, 0.0)).get("region", null)
	_expect(active_region.position == HOLD_CELL, "픽스처 무효: 활주 홀드 셀이 (480,160)이 아니다 (%s)" % str(active_region.position))
	_expect(recovery_region is Rect2 and (recovery_region as Rect2).position == active_region.position,
		"후딜 첫 프레임은 활주 홀드 셀과 같아야 한다 (%s vs %s)" % [str(recovery_region), str(active_region.position)])


func _verify_direction_follows_last_dash() -> void:
	var right: Dictionary = _resolve(_context("smasher", true, 0.2, 42.0, 1))
	_expect(right.get("texture", null) == _dash_right, "오른쪽 활주 뒤 후딜은 오른쪽 활주 시트를 되감아야 한다")
	var left: Dictionary = _resolve(_context("viper", true, 0.2, 42.0, -1))
	_expect(left.get("texture", null) == _dash_left, "왼쪽 활주 뒤 후딜은 왼쪽 활주 시트를 되감아야 한다")


func _verify_legacy_paths_untouched() -> void:
	var not_recovering: Dictionary = _resolve(_context("smasher", false, 1.0))
	_expect(not_recovering.get("texture", null) == _idle, "후딜이 아니면 대기 시트여야 한다")
	var skip_recovery: Dictionary = _resolve(_context("smasher", true, 0.0, 0.0))
	_expect(skip_recovery.get("texture", null) == _idle, "후딜 생략(total 0)은 복귀 모션 없이 대기 시트여야 한다")
	var no_sheet: Dictionary = _resolve(_context("smasher", true, 0.0, 42.0, -1, false, false))
	_expect(no_sheet.get("texture", null) == _idle, "방향 활주 시트가 없으면 대기 시트여야 한다")
	# 벼리는 2026-09-28 새 활주 시트로 홀드 계약에 들어왔다. 계약 없는 캐릭터 예시는 옵티머스.
	var no_contract: Dictionary = _resolve(_context("optimus", true, 0.0))
	_expect(no_contract.get("texture", null) == _idle, "홀드 시퀀스 계약이 없는 캐릭터는 옛 동작(대기) 그대로여야 한다")
	# 후딜 중 연쇄 활주로 다시 활주가 서면 활주 분기(진행 프레임)가 이긴다.
	var chained: Dictionary = _context("smasher", true, 0.5, 42.0, -1, true)
	chained["dash_timer"] = 15.0
	var chained_resolved: Dictionary = _resolve(chained, true)
	_expect(chained_resolved.get("texture", null) == _dash_left and _frame_of(chained_resolved.get("region", null)) == 0,
		"후딜 중 연쇄 활주는 활주 진행(0 프레임부터)이 되감기보다 우선해야 한다")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
