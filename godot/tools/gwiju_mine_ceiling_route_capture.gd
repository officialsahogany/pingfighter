extends SceneTree

# 귀주뢰 천장(보스 뒷벽) 경로 실창 Vulkan 증거 (사용자 결정 2026-09-20).
# 실제 컨트롤러/로직으로 1334 전장에서 전개 → 바닥 → 옆벽 등반 → 뒷벽 이동 → 봉인 → 매복 → (보스 통과) 폭발 을
# 시뮬레이션하고, 상태 전이/주기 스냅샷을 실제 렌더러로 한 장에 그린다. 손으로 만든 픽스처가 아니라 런타임 상태다.
# Usage: tools/run_gwiju_mine_ceiling_route_capture.ps1

const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemThrowSpiderMineRenderer := preload("res://scripts/items/active_item_throw_spider_mine_renderer.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const FIELD_SIZE := Vector2i(1334, 750)
const OUT_PATH_RESOURCE := "res://../.tmp/gwiju_mine_ceiling_route/evidence/gwiju_mine_ceiling_route_1334x750.png"
const MAX_SIM_FRAMES := 900
const SNAPSHOT_INTERVAL_FRAMES := 18
const BOSS_ARRIVAL_DELAY_FRAMES := 40


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(1000.0, 688.0)
	var player_paddle_width := 155.0
	var boss_pos := Vector2(560.0, PlayfieldWidthPolicy.get_boss_lane_y(1334.0))
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var playfield_width := 1334.0


class CaptureCanvas:
	extends Node2D

	var renderer: Object
	var snapshots: Array[Dictionary] = []
	var particles: Array[Dictionary] = []
	var boss_rect := Rect2()
	var boss_start_rect := Rect2()
	var player_rect := Rect2()
	var trigger_rect := Rect2()
	var labels: Array[Dictionary] = []
	var summary_lines: PackedStringArray = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(FIELD_SIZE)), Color(0.045, 0.055, 0.062))
		var wall := Color(0.70, 0.48, 0.23, 0.70)
		draw_line(Vector2(0.0, 1.5), Vector2(float(FIELD_SIZE.x), 1.5), wall, 3.0)
		draw_line(Vector2(1.5, 0.0), Vector2(1.5, float(FIELD_SIZE.y)), wall, 3.0)
		draw_line(Vector2(float(FIELD_SIZE.x) - 1.5, 0.0), Vector2(float(FIELD_SIZE.x) - 1.5, float(FIELD_SIZE.y)), wall, 3.0)
		draw_rect(boss_start_rect, Color(0.45, 0.22, 0.22, 0.35))
		draw_rect(boss_start_rect, Color(0.75, 0.40, 0.40, 0.6), false, 1.0)
		draw_rect(boss_rect, Color(0.62, 0.22, 0.22, 0.75))
		draw_rect(player_rect, Color(0.22, 0.40, 0.62, 0.75))
		if trigger_rect.size != Vector2.ZERO:
			draw_rect(trigger_rect, Color(1.0, 0.45, 0.20, 0.20))
			draw_rect(trigger_rect, Color(1.0, 0.55, 0.30, 0.85), false, 1.0)
		renderer.draw_spider_mines(self, snapshots, Vector2.ZERO)
		renderer.draw_spider_mine_particles(self, particles, Vector2.ZERO)
		var font: Font = ThemeDB.fallback_font
		for label: Dictionary in labels:
			draw_string(font, label["position"], str(label["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.92, 0.84, 0.65))
		var y := 560.0
		for line: String in summary_lines:
			draw_string(font, Vector2(24.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(0.78, 0.80, 0.74))
			y += 20.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("gwiju_mine_ceiling_route_capture requires a windowed renderer")
		quit(1)
		return
	var output_path: String = ProjectSettings.globalize_path(OUT_PATH_RESOURCE)
	var mkdir_error: Error = DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if mkdir_error != OK:
		push_error("failed to create evidence directory: %d" % mkdir_error)
		quit(1)
		return

	var failures: PackedStringArray = []
	var controller: Object = ActiveItemThrowController.new()
	controller.field_width = float(FIELD_SIZE.x)
	var owner := FakeOwner.new()
	var boss_start_pos: Vector2 = owner.boss_pos
	controller.throw_spider_mine.deploy_mine(controller, owner)
	if controller.get_spider_mines().size() != 1:
		failures.append("deploy should append one mine")

	var canvas := CaptureCanvas.new()
	var seen_states: PackedStringArray = []
	var last_state := ""
	var armed_frame := -1
	var boss_arrival_frame := -1
	var explode_frame := -1
	var frame := 0
	while frame < MAX_SIM_FRAMES:
		controller._update_spider_mines(owner, null, 1.0 / 60.0)
		frame += 1
		var mines: Array = controller.get_spider_mines()
		if mines.is_empty():
			break
		var mine: Dictionary = mines[0]
		var state := str(mine.get("state", ""))
		var changed := state != last_state
		if changed:
			seen_states.append(state)
			var mine_pos: Vector2 = mine.get("position", Vector2.ZERO)
			var label_pos := mine_pos + Vector2(-22.0, 42.0)
			if state == "floor" or state == "spawn":
				label_pos = mine_pos + Vector2(-22.0, -30.0)
			# 같은 자리(봉인/매복/폭발)의 라벨은 계단식으로 내려 겹치지 않게 한다.
			for existing: Dictionary in canvas.labels:
				var existing_pos: Vector2 = existing["position"]
				if abs(existing_pos.x - label_pos.x) < 120.0 and abs(existing_pos.y - label_pos.y) < 14.0:
					label_pos.y += 18.0
			canvas.labels.append({"position": label_pos, "text": "%s f%d (%d,%d)" % [state, frame, int(mine_pos.x), int(mine_pos.y)]})
		# 매복 이후는 첫 스냅샷만 남겨 같은 자리에 겹치지 않게 한다. 폭발 스냅샷은 그 위에 얹는다.
		var keep_snapshot := changed or (frame % SNAPSHOT_INTERVAL_FRAMES == 0 and state != "armed" and state != "embedding")
		if keep_snapshot:
			canvas.snapshots.append(mine.duplicate(true))
		last_state = state
		if state == "armed" and armed_frame < 0:
			armed_frame = frame
			canvas.trigger_rect = controller._get_spider_mine_trigger_rect(mine)
			if not is_equal_approx(float(mine.get("position", Vector2.ZERO).y), 31.0):
				failures.append("armed mine should sit on the ceiling row y=31, got %s" % str(mine.get("position", Vector2.ZERO)))
			if str(mine.get("mount", "")) != "ceiling":
				failures.append("armed mine should be ceiling-mounted, got '%s'" % str(mine.get("mount", "")))
		if armed_frame >= 0 and boss_arrival_frame < 0 and frame == armed_frame + BOSS_ARRIVAL_DELAY_FRAMES:
			# 보스가 공을 쫓아 매복 지점 아래를 지나간다.
			boss_arrival_frame = frame
			owner.boss_pos.x = float(mine.get("ceiling_x", 0.0)) - owner.boss_paddle_width * 0.5 + 8.0
		if state == "exploding":
			explode_frame = frame
			canvas.particles = controller.get_spider_mine_particles().duplicate(true)
			break

	var lane_y: float = PlayfieldWidthPolicy.get_boss_lane_y(float(FIELD_SIZE.x))
	if not is_equal_approx(owner.boss_pos.y, lane_y):
		failures.append("fixture boss lane should match the full-bleed boss lane %s" % str(lane_y))
	for required: String in ["floor", "wall", "ceiling", "embedding", "armed", "exploding"]:
		if not seen_states.has(required):
			failures.append("state '%s' never reached; seen=%s" % [required, ", ".join(seen_states)])
	if explode_frame < 0 or boss_arrival_frame < 0 or explode_frame < boss_arrival_frame:
		failures.append("mine should explode after the boss passes underneath (arrival=%d explode=%d)" % [boss_arrival_frame, explode_frame])
	if explode_frame >= 0 and explode_frame - boss_arrival_frame > 2:
		failures.append("boss under the ceiling inset should trigger within two frames, took %d" % (explode_frame - boss_arrival_frame))
	if controller.spider_mine_slow_timer_frames <= 0.0:
		failures.append("boss-triggered ceiling mine should apply the slow")
	if armed_frame >= 0 and armed_frame + BOSS_ARRIVAL_DELAY_FRAMES >= int(controller.SPIDER_MINE_SELF_DESTRUCT_FRAMES) + armed_frame:
		failures.append("boss arrival should land inside the armed window")

	canvas.renderer = ActiveItemThrowSpiderMineRenderer.new()
	canvas.renderer.prewarm_assets()
	canvas.boss_start_rect = Rect2(boss_start_pos, Vector2(owner.boss_paddle_width, owner.boss_hitbox_height))
	canvas.boss_rect = Rect2(owner.boss_pos, Vector2(owner.boss_paddle_width, owner.boss_hitbox_height))
	canvas.player_rect = Rect2(owner.player_pos, Vector2(owner.player_paddle_width, 50.0))
	var first: Dictionary = controller.get_spider_mines()[0] if not controller.get_spider_mines().is_empty() else {}
	canvas.summary_lines = PackedStringArray([
		"귀주뢰 천장 경로 · 1334x750 실제 컨트롤러 시뮬레이션 (플레이어 x=%d 우측 → side=%s)" % [int(owner.player_pos.x), str(first.get("side", "?"))],
		"wall_x=%s  ceiling_x=%s  ceiling_y=%s  inset_ratio=%s  trigger_reach=%s" % [
			str(first.get("wall_x", "?")), str(first.get("ceiling_x", "?")), str(first.get("ceiling_y", "?")),
			str(controller.SPIDER_MINE_CEILING_INSET_RATIO), str(controller.SPIDER_MINE_CEILING_TRIGGER_REACH),
		],
		"states: %s" % ", ".join(seen_states),
		"armed f%d · boss arrives f%d (x=%d) · explode f%d · slow=%.0f frames" % [armed_frame, boss_arrival_frame, int(owner.boss_pos.x), explode_frame, controller.spider_mine_slow_timer_frames],
		"붉은 반투명 상자 = 매복 감지 사각(천장 몸통 + 아래 감지 폭), 진한 붉은 상자 = 보스 최종 위치, 옅은 상자 = 보스 시작 위치",
	])

	var viewport := SubViewport.new()
	viewport.size = FIELD_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame: int in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var saved := image != null and not image.is_empty() and image.save_png(output_path) == OK
	ProjectResourceLoader.clear_caches()
	if not saved:
		failures.append("failed to save capture: %s" % output_path)
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	print("gwiju_mine_ceiling_route_capture: ok")
	print("gwiju_mine_ceiling_route_capture: evidence=", output_path)
	print("gwiju_mine_ceiling_route_capture: states=", ", ".join(seen_states), " armed_frame=", armed_frame, " explode_frame=", explode_frame)
	quit(0)
