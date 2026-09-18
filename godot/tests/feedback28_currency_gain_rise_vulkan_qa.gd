extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 피드백28 D2 실창 Vulkan 캡처: 전투 랠리 프레임에서 무혼/금화/불씨 획득 솟구침을 실제 표시 모듈(registry)로 틀고,
# 플레이어 패들 위쪽 띠에서 종류 색으로 밝아진 프레임버퍼 픽셀을 센다.
# 코덱스 리뷰 P2(2026-09-18): 가산 재질이 실제 합성에 적용되는지를 리뷰 프로브 방식(같은 호스트·같은 상태·고정 시각,
# SubViewport 두 장)으로 결정적으로 대조한다 — 제품 호스트 vs 레이어 재질을 뗀 대조군의 픽셀 차가 0 이면 결함. 전투 장면 안의
# 프레임 비교는 공·보스·배경 애니메이션 때문에 시각 잡음이 커서(수만 픽셀) 판정에 쓰지 않는다.
const RiseFxHost := preload("res://scripts/effects/currency_gain_rise_fx_host.gd")
const RiseState := preload("res://scripts/effects/currency_gain_rise_state.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const PROBE_SIZE := Vector2i(320, 480)


class ProbeBackground extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(PROBE_SIZE)), Color(0.58, 0.46, 0.28))


# (제품 vs 재질 해제 픽셀 차, 제품 vs 대조군 띠 휘도 합 차). 호스트는 실제 클래스·실제 상태·고정 시각 10250ms(재생 후 250ms: 줄기 16개가 전부 켜진 뒤).
func _material_probe() -> Dictionary:
	var state: Object = RiseState.new()
	state.play("muhon", Vector2(160.0, 400.0), 10000)
	var views: Array[SubViewport] = []
	var hosts: Array[Node] = []
	for mode in range(2):
		var view := SubViewport.new()
		view.size = PROBE_SIZE
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		view.add_child(ProbeBackground.new())
		var canvas := Node2D.new()
		canvas.name = "ProbeCanvas%d" % mode
		view.add_child(canvas)
		var host: Node = RiseFxHost.new()
		host.name = RiseFxHost.HOST_NAME
		host.attach_to_canvas(canvas, false)
		host.prewarm_runtime_nodes()
		if mode == 1:
			host.get_layer().material = null
		host.sync(state, {"game_offset": Vector2.ZERO, "render_scale": 1.0, "game_size": Vector2(760.0, 750.0)}, Vector2.ZERO, 10250, true)
		views.append(view)
		hosts.append(host)
	for frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var images: Array[Image] = []
	for index in range(2):
		var image: Image = views[index].get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path(_output.path_join("%s_material_probe_%s.png" % [_tag, "on" if index == 0 else "off"])))
		images.append(image)
	var diff := 0
	var luminance_gain := 0.0
	for y in range(PROBE_SIZE.y):
		for x in range(PROBE_SIZE.x):
			var on_px := images[0].get_pixel(x, y)
			var off_px := images[1].get_pixel(x, y)
			if on_px != off_px:
				diff += 1
			luminance_gain += on_px.get_luminance() - off_px.get_luminance()
	var drawn: int = int(hosts[0].get_debug_status().get("layer_last_drawn", 0))
	for index in range(2):
		BattleFxRegistry.tear_down_from_canvas(views[index].get_child(1), true)
		views[index].queue_free()
	return {"diff": diff, "luminance_gain": luminance_gain, "drawn": drawn}

func _capture(label: String) -> Image:
	if label != "rally" or _stage != 1:
		return await super._capture(label)
	var rise: Object = _module("currency_gain_rise_state")
	_expect(rise != null, "production registry owns currency_gain_rise_state")
	var before := await super._capture("rise_before")
	var player_pos: Vector2 = _main.get("player_pos")
	var paddle := Vector2(float(_main.get("player_paddle_width")), float(_main.get("player_paddle_height")))
	var anchor := player_pos + paddle * 0.5
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), Policy.get_width(_main), 750.0)
	var scale := float(layout.render_scale)
	var kinds := ["muhon", "gold", "ember"]
	var counts := {}
	for kind in kinds:
		# 검수용 정점 프레임(150ms: 오오라 최대·줄기 상승 초입) — 판정은 아래 380ms 띠 계수만.
		rise.reset()
		rise.play(kind, anchor, Time.get_ticks_msec() - 150)
		await super._capture("rise_peak_%s" % kind)
		rise.reset()
		rise.play(kind, anchor, Time.get_ticks_msec() - 380)
		var shot := await super._capture("rise_%s" % kind)
		var tinted := 0
		var band_top := int(layout.game_offset.y + (anchor.y - 210.0) * scale)
		var band_bottom := int(layout.game_offset.y + (anchor.y + 20.0) * scale)
		var band_left := int(layout.game_offset.x + (anchor.x - 90.0) * scale)
		var band_right := int(layout.game_offset.x + (anchor.x + 90.0) * scale)
		for y in range(maxi(0, band_top), mini(_view.y, band_bottom)):
			for x in range(maxi(0, band_left), mini(_view.x, band_right)):
				var after_px := shot.get_pixel(x, y)
				var before_px := before.get_pixel(x, y)
				if after_px.get_luminance() - before_px.get_luminance() > 0.06:
					tinted += 1
		counts[kind] = tinted
		_expect(tinted > 120, "%s rise lights framebuffer pixels above the paddle (%d)" % [kind, tinted])
	# 가산 합성 대조(코덱스 리뷰 P2): 제품 프레임 경로가 호스트를 쓰는지 + 결정적 프로브의 제품 vs 재질 해제 픽셀 차.
	rise.reset()
	rise.play("muhon", anchor, Time.get_ticks_msec() - 150)
	await super._capture("rise_host_frame")
	var host: Node = rise.get_fx_host()
	_expect(host != null and host.is_inside_tree() and host.visible and int(host.get_debug_status().get("layer_last_drawn", 0)) > 0, "the production frame path draws the rise through the dedicated FX host")
	_expect(host != null and host.get_layer().material == RiseFxHost.peek_material() and RiseFxHost.peek_material() != null, "the production host layer holds the shared additive material")
	rise.reset()
	var probe: Dictionary = await _material_probe()
	_expect(int(probe.drawn) == RiseState.STREAKS_PER_EVENT + RiseState.SPARKLES_PER_EVENT, "probe host drew every streak and sparkle (%d)" % int(probe.drawn))
	_expect(int(probe.diff) > 2000 and float(probe.luminance_gain) > 50.0, "the additive material changes the composited pixels: production vs material-off diff %d, luminance gain %.1f" % [int(probe.diff), float(probe.luminance_gain)])
	print("FB28_D2_VULKAN counts=%s material_probe=%s resolution=%s" % [counts, probe, _view])
	return await super._capture("rally")
