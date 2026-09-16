extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# PW-11(실플레이 10차, 2026-09-16) 실창 Vulkan 판정: 탑 등정 종료(RUN_SETTLEMENT) 화면이 전투 폭(1334)을 유지하고
# 760 저작 정산 패널이 (폭−760)/2 = 287 만큼 중앙 정렬되며 어둡기 덮개가 전 폭을 덮는지, 실제 부트·프로덕션 진입
# 경로(begin_run_settlement)로 연 화면의 프레임버퍼에서 잰다.
# 실행: tools/stage1_full_bleed_vulkan_qa.ps1 -QaScript res://tests/tower_settlement_full_bleed_vulkan_qa.gd
#       -Resolutions 2020x1246 -Stages 1 -Variant pw11
const SETTLEMENT_FLOOR := 3

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("stage1_playfield_width_fx_clip_smoke: ok pixel=NOT_RUN headless; use Vulkan wrapper")
		quit(0)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device required")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--variant="):
			_variant = arg.trim_prefix("--variant=")
		elif arg == "--full-bleed":
			_full_bleed = true
			_output = "res://.godot/pw2/captures"
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
	selection.set_stage1_boss_variant("dalji")
	selection.debug_set_tower_map_seed(_map_seed)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	# begin_run_settlement 는 진입 대기 뒤 소유 씬이 current_scene 인지 확인한다(실플레이와 같은 조건).
	current_scene = _main
	create_timer(240.0).timeout.connect(func(): quit(2))
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
	_expect(ready, "production boot prewarm completed")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var registry: Object = _main.get("gameplay_modules")
	var tower: Object = _module("tower_ascent_flow_owner")
	tower.set("_map_overlay_active", false)
	tower.set("_map_overlay_closing", false)
	tower.set("_active", false)
	tower.set("_phase", 0)
	_expect(tower.prepare_vertical_slice_combat(_main, {"registry": registry, "map_seed": _map_seed}), "prepare production Tower HUD")
	_expect(tower.configure_ember_battle(registry, _main), "configure production ember HUD")
	var width := Policy.get_width(_main)
	_expect(width == Policy.width_for_stage(_stage, false), "entry policy width")
	_module("round_flow_state").prepare_serve_after_intro()
	_main.set("player_pos", Vector2(width * 0.5 - float(_main.get("player_paddle_width")) * 0.5, 700.0))
	_module("battle_scene_ball_update_driver").reset_ball(_main, registry)
	_main.set("ball_active", false)
	var combat := await _capture("pw11_combat")
	_expect(str(tower.get_phase_name()) == "COMBAT", "combat before settlement")
	# 프로덕션 진입: begin_run_settlement(패배, 3층) → 기록 갱신·모달 임대·prepare 가 끝난 뒤 RUN_SETTLEMENT.
	var admission: Dictionary = await tower.begin_run_settlement("defeat", SETTLEMENT_FLOOR, "pw11-vulkan-qa", Callable(), _main, registry)
	_expect(bool(admission.get("accepted", false)), "production settlement entry accepted (%s)" % str(admission))
	_expect(str(tower.get_phase_name()) == "RUN_SETTLEMENT", "phase is RUN_SETTLEMENT (%s)" % str(tower.get_phase_name()))
	# 프로덕션 틱(update_selective → update_settlement)으로 카운트업·페이드가 끝난 프레임을 찍는다(_elapsed 1.2s 상한).
	for frame in range(90):
		tower.update_selective(1.0 / 60.0, _main)
		_main.queue_redraw()
		await process_frame
	var image := await _capture("pw11_settlement")
	_expect(Policy.get_width(_main) == width and width == 1334.0, "settlement retains the battle width 1334 (%s)" % str(Policy.get_width(_main)))
	var renderer: Object = tower.get("_renderer").get_settlement_renderer()
	var debug: Dictionary = renderer.get_debug_state()
	_expect(debug.draw.get("field_width", 0.0) == 1334.0 and debug.draw.get("panel_offset_x", -1.0) == 287.0, "live settlement draw receipt width=1334 offset=287 (%s)" % str(debug.draw))
	_expect(debug.layout.panel.position.x == 12.0 + 287.0, "live panel x = 299 (%s)" % str(debug.layout.panel))
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var scale := float(layout.render_scale)
	var offset: Vector2 = layout.game_offset
	if image != null and combat != null:
		# 좌우 여백(전장 x 20~260 / 1074~1314, y 200~550): 전투 프레임보다 어두워야(전 폭 덮개) 하고 좌우가 대칭이어야 한다.
		var left := _region_mean(image, offset, scale, Rect2(20, 200, 240, 350))
		var right := _region_mean(image, offset, scale, Rect2(1074, 200, 240, 350))
		var left_before := _region_mean(combat, offset, scale, Rect2(20, 200, 240, 350))
		var right_before := _region_mean(combat, offset, scale, Rect2(1074, 200, 240, 350))
		var paper := _region_mean(image, offset, scale, Rect2(287 + 40, 100, 200, 30))
		var legacy_left := _region_mean(image, offset, scale, Rect2(40, 100, 200, 30))
		print("PW11_SETTLEMENT view=%s width=%s offset=%s scale=%.3f left=%.4f right=%.4f left_before=%.4f right_before=%.4f paper=%.4f legacy_left=%.4f panel=%s" % [
			_view, width, offset, scale, left, right, left_before, right_before, paper, legacy_left, str(debug.layout.panel)])
		_expect(left < left_before * 0.5 and right < right_before * 0.5, "side margins are dimmed by the full-width overlay (left %.3f<%.3f right %.3f<%.3f)" % [left, left_before, right, right_before])
		_expect(absf(left - right) < 0.02, "dimmed margins symmetric (centred panel)")
		_expect(paper > legacy_left + 0.25, "hanji panel sits at the centred x (paper %.3f vs legacy-left %.3f)" % [paper, legacy_left])
		_expect(offset.x == 0.0 and offset.y > 0.0, "2020x1246 full-bleed layout has no side pillars (offset %s)" % str(offset))
		# 아래 세로 레터박스 띠(전장 y 750~750+band): 바닥 거울이 비치지 않게 패널 덮개색으로 덮인다(전투 프레임 대비 어둡다).
		var band := offset.y / scale
		var band_rect := Rect2(300, 750 + 2.0 / scale, 734, band - 4.0 / scale)
		var band_after := _region_mean(image, offset, scale, band_rect)
		var band_before := _region_mean(combat, offset, scale, band_rect)
		print("PW11_BAND band=%.2f after=%.4f before=%.4f" % [band, band_after, band_before])
		_expect(band > 8.0 / scale and band_after < band_before * 0.5, "bottom letterbox band dimmed with the settlement overlay (%.3f < %.3f)" % [band_after, band_before])
	await _finish()

func _region_mean(image: Image, offset: Vector2, scale: float, field_rect: Rect2) -> float:
	var total := 0.0
	var count := 0
	var x0 := int(offset.x + field_rect.position.x * scale)
	var x1 := int(offset.x + field_rect.end.x * scale)
	var y0 := int(offset.y + field_rect.position.y * scale)
	var y1 := int(offset.y + field_rect.end.y * scale)
	for y in range(maxi(0, y0), mini(image.get_height(), y1), 2):
		for x in range(maxi(0, x0), mini(image.get_width(), x1), 2):
			total += image.get_pixel(x, y).get_luminance()
			count += 1
	return total / float(maxi(1, count))
