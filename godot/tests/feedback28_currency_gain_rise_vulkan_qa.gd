extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

# 피드백28 D2 실창 Vulkan 캡처: 전투 랠리 프레임에서 무혼/금화/불씨 획득 솟구침을 실제 표시 모듈(registry)로 틀고,
# 플레이어 패들 위쪽 띠에서 종류 색으로 밝아진 프레임버퍼 픽셀을 센다.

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
	rise.reset()
	print("FB28_D2_VULKAN counts=%s resolution=%s" % [counts, _view])
	return await super._capture("rally")
