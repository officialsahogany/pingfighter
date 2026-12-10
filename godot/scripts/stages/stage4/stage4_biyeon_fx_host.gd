extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage4/stage4_biyeon_assets.gd")
const State := preload("res://scripts/stages/stage4/stage4_biyeon_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync_state() resizes the clip to the context width so the
# wide (1334) field is fully covered instead of being cut at 760.
const FIELD_SIZE := Vector2(760.0, 750.0)

class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO
	var field_width := 760.0

	func _c(enraged: bool, calm: Color, crimson: Color) -> Color:
		return crimson if enraged else calm

	func _draw() -> void:
		var clock := float(state.get("clock_sec", 0.0))
		var frame := int(clock * 16.0) % 16
		var enraged_now := bool(state.get("enraged_active", false))
		var wind_red := bool(state.get("wind_enraged", enraged_now))
		var remaining := float(state.get("wind_remaining", 0.0))
		var hit_pulse := clampf(float(state.get("wind_hit_pulse", 0.0)) / State.WIND_HIT_PULSE_DURATION, 0.0, 1.0)
		if remaining > 0.0:
			var warning := remaining > 3.0
			var opacity := 0.28 + (4.0 - remaining) * 0.2 if warning else minf(0.96, 0.72 + hit_pulse * 0.24)
			# Only FX direction is reflected. Character sheets are never flipped.
			var direction := int(state.get("wind_direction", 1))
			# 횡풍은 전장 전폭을 덮는다(충돌은 x 제한이 없으므로 그림도 같은 폭).
			draw_set_transform(Vector2(field_width * 0.5, 350.0) + shake, 0.0, Vector2(float(direction), 1.0))
			var band_h := 92.0 + hit_pulse * 14.0
			if wind_red:
				# Crimson backing aura so enraged red crosswind pops unmistakably against the dark pagoda.
				draw_rect(Rect2(-field_width * 0.5, -band_h * 0.34, field_width, band_h * 0.68), Color(0.76, 0.06, 0.10, opacity * (0.20 if warning else 0.34)))
				_stamp_tinted("wind", Rect2(-field_width * 0.5, -band_h * 0.5, field_width, band_h), frame, Color(1.90, 0.26, 0.22, opacity))
				if not warning and hit_pulse > 0.05:
					_stamp_tinted("wind", Rect2(-field_width * 0.5, -band_h * 0.42, field_width, band_h * 0.84), (frame + 3) % 16, Color(2.0, 0.52, 0.42, hit_pulse * 0.55))
			else:
				_stamp("wind", Rect2(-field_width * 0.5, -band_h * 0.5, field_width, band_h), frame, opacity)
				if not warning and hit_pulse > 0.05:
					_stamp_tinted("wind", Rect2(-field_width * 0.5, -band_h * 0.42, field_width, band_h * 0.84), (frame + 3) % 16, Color(0.84, 1.0, 0.94, hit_pulse * 0.48))
			draw_set_transform(Vector2.ZERO)
		for deflection: Dictionary in state.get("wind_deflections", []):
			_draw_wind_deflection(deflection, frame)
		_draw_wind_curve_trail()
		_draw_wind_curve_vortex(clock)
		_draw_vortex_slash(clock)
		_draw_azure_vortex(clock, frame)
		_draw_wind_veil_aura(clock, frame)

	func _draw_vortex_slash(clock: float) -> void:
		var slash_rem := float(state.get("vortex_slash_remaining", 0.0))
		if slash_rem <= 0.0:
			return
		var red := bool(state.get("vortex_enraged", state.get("enraged_active", false)))
		var t := clampf(1.0 - slash_rem / State.VORTEX_SLASH_DURATION, 0.0, 1.0)
		var bpos: Vector2 = (state.get("veil_boss_pos", Vector2(field_width * 0.5 - 50.0, 25.0)) as Vector2) + shake
		var bsize: Vector2 = state.get("veil_boss_size", Vector2(100.0, 40.0)) as Vector2
		var origin := bpos + Vector2(bsize.x * 0.5, bsize.y + 28.0)
		var target: Vector2 = (state.get("vortex_pos", Vector2(field_width * 0.5, State.VORTEX_Y)) as Vector2) + shake
		var fade := sin(t * PI)
		var c_outer := _c(red, Color(0.38, 0.94, 0.80, fade * 0.72), Color(0.95, 0.16, 0.20, fade * 0.80))
		var c_core := _c(red, Color(0.95, 1.0, 0.96, fade * 0.94), Color(1.0, 0.86, 0.84, fade * 0.95))
		var c_beam := _c(red, Color(0.56, 0.98, 0.86, fade * 0.52), Color(0.98, 0.24, 0.24, fade * 0.62))
		var c_ring := _c(red, Color(0.62, 0.98, 0.86, fade * 0.82), Color(1.0, 0.34, 0.30, fade * 0.88))
		# Dramatic downward sweeping sword crescent from Biyeon.
		var sweep_r := (72.0 + t * 96.0) * (1.18 if red else 1.0)
		var sweep_a0 := -0.35 + t * 1.15
		var sweep_a1 := sweep_a0 + 1.95
		draw_arc(origin, sweep_r, sweep_a0, sweep_a1, 22, c_outer, 14.0 * (1.0 - t * 0.35), true)
		draw_arc(origin, sweep_r - 7.0, sweep_a0 + 0.15, sweep_a1 - 0.1, 20, c_core, 5.0 * (1.0 - t * 0.3), true)
		# Wind shockline plunging from Biyeon down to the tornado spawn point.
		var head := origin.lerp(target, clampf(t * 1.65, 0.0, 1.0))
		draw_line(origin, head, c_beam, (12.0 if red else 10.0) * fade + 1.5, true)
		draw_line(origin, head, c_core, 3.2 * fade + 1.0, true)
		# Gathering swirl ring at the bottom tornado point.
		var gather_r := lerpf(155.0 if red else 118.0, 46.0 if red else 34.0, t)
		draw_arc(target, gather_r, clock * 14.0, clock * 14.0 + TAU * 0.72, 24, c_ring, 4.5 if red else 4.0, true)

	func _draw_azure_vortex(clock: float, frame: int) -> void:
		var rem := float(state.get("vortex_remaining", 0.0))
		var toss_rem := float(state.get("vortex_player_toss_remaining", 0.0))
		var toss_dur := maxf(0.01, float(state.get("vortex_player_toss_duration", State.VORTEX_PLAYER_TOSS_DURATION)))
		var ball_spin_rem := float(state.get("vortex_ball_spin_remaining", 0.0))
		var red := bool(state.get("vortex_enraged", state.get("enraged_active", false)))
		var pos: Vector2 = (state.get("vortex_pos", Vector2(field_width * 0.5, State.VORTEX_Y)) as Vector2) + shake
		var size_mult := clampf(float(state.get("vortex_size_mult", 1.5 if red else 1.0)), 1.0, 1.8)
		var v_scale := clampf(float(state.get("vortex_scale", 1.0)), 0.15, 1.2)
		var draw_scale := v_scale * size_mult
		var r_now := float(state.get("vortex_radius", State.VORTEX_RADIUS * draw_scale))
		if rem > 0.0:
			var life := clampf(rem / State.VORTEX_DURATION, 0.0, 1.0)
			var enter := clampf((State.VORTEX_DURATION - rem) / 0.18, 0.0, 1.0)
			var exit_fade := clampf(rem / State.VORTEX_SHRINK_DURATION, 0.0, 1.0)
			var vis := enter * exit_fade
			# Sweeping floor wake behind the roaming whirlwind
			var roam_raw: Variant = state.get("vortex_roam_trail", [])
			if roam_raw is Array:
				var rtrail: Array = roam_raw
				var rpts := PackedVector2Array()
				for item in rtrail:
					if item is Vector2:
						rpts.append((item as Vector2) + Vector2(0.0, 28.0 * draw_scale) + shake)
				if rpts.size() >= 2:
					var rcnt := rpts.size() - 1
					for ri in range(rcnt):
						var rf := float(ri + 1) / float(rcnt)
						var c_wake := _c(red, Color(0.42, 0.90, 0.78, vis * rf * rf * 0.34), Color(0.92, 0.16, 0.20, vis * rf * rf * 0.42))
						draw_line(rpts[ri], rpts[ri + 1], c_wake, 22.0 * rf * draw_scale + 3.0, true)
			# Ground suction halo scaled dynamically (1.5x larger when enraged!)
			var base_y := 28.0 * draw_scale
			draw_circle(pos + Vector2(0.0, base_y), r_now * 0.95, _c(red, Color(0.16, 0.52, 0.48, vis * 0.22), Color(0.58, 0.06, 0.10, vis * 0.28)))
			draw_arc(pos + Vector2(0.0, base_y), r_now * 0.98, 0.0, TAU, 32, _c(red, Color(0.54, 0.96, 0.84, vis * 0.55), Color(0.98, 0.24, 0.24, vis * 0.68)), maxf(1.5, 3.2 * draw_scale), true)
			# Stacked elliptical tornado funnel spiraling upward (height & width scale by draw_scale)
			var funnel_h := 132.0 * draw_scale
			for tier in range(6):
				var frac := float(tier) / 5.0
				var sway := sin(clock * 11.0 + frac * 4.2) * (6.0 + frac * 11.0) * draw_scale
				var cy := pos.y + 34.0 * draw_scale - frac * funnel_h
				var rx := lerpf(r_now * 0.34, r_now * 1.15, frac)
				var ry := rx * 0.30
				var spin := clock * (15.0 + (1.0 - frac) * 8.0) + frac * 2.4
				var pts_outer := PackedVector2Array()
				var pts_inner := PackedVector2Array()
				for seg in range(18):
					var ang := spin + float(seg) / 17.0 * (TAU * 0.78)
					pts_outer.append(Vector2(pos.x + sway + cos(ang) * rx, cy + sin(ang) * ry))
					pts_inner.append(Vector2(pos.x + sway + cos(ang + 0.35) * rx * 0.72, cy + sin(ang + 0.35) * ry * 0.72))
				var c_tier_out := _c(red, Color(0.46, 0.95, 0.82, vis * (0.48 + frac * 0.34)), Color(0.96, 0.16, 0.20, vis * (0.56 + frac * 0.34)))
				var c_tier_in := _c(red, Color(0.95, 1.0, 0.96, vis * (0.58 + frac * 0.28)), Color(1.0, 0.76, 0.68, vis * (0.64 + frac * 0.28)))
				draw_polyline(pts_outer, c_tier_out, maxf(1.6, (6.0 - frac * 1.4) * draw_scale), true)
				draw_polyline(pts_inner, c_tier_in, maxf(1.1, 2.6 * draw_scale), true)
			# Bitmap wind-ribbon swirl accents integrated into the funnel
			for k in range(2):
				var w_frac := fmod(clock * 1.4 + float(k) * 0.5, 1.0)
				var wy := pos.y + 24.0 * draw_scale - w_frac * funnel_h * 0.84
				var ww := lerpf(96.0, 210.0, w_frac) * draw_scale
				var wh := (34.0 + w_frac * 14.0) * draw_scale
				var w_dir := 1.0 if k == 0 else -1.0
				draw_set_transform(Vector2(pos.x, wy), sin(clock * 7.0 + float(k)) * 0.08, Vector2(w_dir, 1.0))
				var w_tint := _c(red, Color(0.84, 1.0, 0.94, vis * sin(w_frac * PI) * 0.74), Color(1.90, 0.28, 0.24, vis * sin(w_frac * PI) * 0.82))
				_stamp_tinted("wind", Rect2(-ww * 0.5, -wh * 0.5, ww, wh), (frame + k * 7) % 16, w_tint)
				draw_set_transform(Vector2.ZERO)
			# Rising wind-leaf slivers spiraling up the funnel
			for leaf in range(6):
				var lp := fmod(clock * 1.8 + float(leaf) / 6.0, 1.0)
				var lang := clock * 12.0 + float(leaf) * 1.1
				var lrad := lerpf(r_now * 0.42, r_now * 1.18, lp)
				var lpos := Vector2(pos.x + cos(lang) * lrad, pos.y + 30.0 * draw_scale - lp * funnel_h * 1.05 + sin(lang) * lrad * 0.24)
				var ldir := Vector2(-sin(lang), -0.45).normalized() * (14.0 * maxf(0.5, draw_scale))
				var c_leaf := _c(red, Color(0.96, 1.0, 0.93, vis * sin(lp * PI) * 0.92), Color(1.0, 0.62, 0.44, vis * sin(lp * PI) * 0.95))
				draw_line(lpos - ldir * 0.5, lpos + ldir * 0.5, c_leaf, maxf(1.4, 2.8 * draw_scale), true)
			draw_circle(pos, (14.0 + sin(clock * 18.0) * 3.0) * draw_scale, _c(red, Color(0.88, 1.0, 0.96, vis * (0.28 + 0.18 * life)), Color(1.0, 0.36, 0.32, vis * (0.34 + 0.20 * life))))
		# Captured ball spiral wake inside the tornado
		if ball_spin_rem > 0.0:
			var btrail_raw: Variant = state.get("vortex_ball_trail", [])
			if btrail_raw is Array:
				var btrail: Array = btrail_raw
				var bpts := PackedVector2Array()
				for item in btrail:
					if item is Vector2:
						bpts.append((item as Vector2) + shake)
				if bpts.size() >= 2:
					var cnt := bpts.size() - 1
					for i in range(cnt):
						var f := float(i + 1) / float(cnt)
						draw_line(bpts[i], bpts[i + 1], _c(red, Color(0.50, 0.97, 0.85, f * 0.65), Color(0.98, 0.20, 0.22, f * 0.72)), 11.0 * f + 2.0, true)
						draw_line(bpts[i], bpts[i + 1], _c(red, Color(0.98, 1.0, 0.98, f * 0.95), Color(1.0, 0.88, 0.84, f * 0.95)), 3.6 * f + 1.0, true)
		# Airborne wind swirl hugging the tossed player
		if toss_rem > 0.0:
			var toss_life := clampf(toss_rem / toss_dur, 0.0, 1.0)
			var ppos: Vector2 = (state.get("vortex_player_toss_pos", Vector2.ZERO) as Vector2) + shake + Vector2(77.5, 25.0)
			for ring in range(2):
				var ra := clock * 20.0 + float(ring) * PI
				draw_arc(ppos, 46.0 + float(ring) * 14.0, ra, ra + 2.4, 16, _c(red, Color(0.62, 0.99, 0.88, toss_life * 0.88), Color(0.98, 0.26, 0.24, toss_life * 0.90)), 3.8, true)
				draw_arc(ppos, 38.0 + float(ring) * 10.0, ra + 0.4, ra + 2.1, 14, _c(red, Color(0.96, 1.0, 0.97, toss_life * 0.90), Color(1.0, 0.86, 0.82, toss_life * 0.92)), 1.8, true)

	func _draw_wind_veil_aura(clock: float, frame: int) -> void:
		var rem := float(state.get("veil_remaining", 0.0))
		var offset_y := float(state.get("veil_offset_y", 0.0))
		if rem <= 0.0 and offset_y <= 2.0:
			return
		var red := bool(state.get("veil_enraged", state.get("enraged_active", false)))
		var vis := clampf(rem / 0.35, 0.0, 1.0) if rem > 0.0 else clampf(offset_y / 32.0, 0.0, 1.0)
		var bpos: Vector2 = (state.get("veil_boss_pos", Vector2(field_width * 0.5 - 50.0, 25.0)) as Vector2) + shake
		var bsize: Vector2 = state.get("veil_boss_size", Vector2(100.0, 40.0)) as Vector2
		var center := bpos + Vector2(bsize.x * 0.5, bsize.y + 6.0)
		var feet := bpos + Vector2(bsize.x * 0.5, bsize.y + 46.0)
		# Translucent emerald (calm) or crimson (enraged) wind-veil dome around Biyeon
		var dome_r := 54.0 + sin(clock * 8.0) * 3.5
		draw_circle(center, dome_r, _c(red, Color(0.42, 0.94, 0.80, vis * 0.14), Color(0.92, 0.14, 0.18, vis * 0.18)))
		draw_arc(center, dome_r, 0.0, TAU, 32, _c(red, Color(0.58, 0.98, 0.86, vis * 0.64), Color(0.98, 0.24, 0.24, vis * 0.74)), 3.0, true)
		draw_arc(center, dome_r - 5.0, clock * 6.0, clock * 6.0 + TAU * 0.65, 24, _c(red, Color(0.95, 1.0, 0.96, vis * 0.78), Color(1.0, 0.82, 0.76, vis * 0.84)), 1.8, true)
		# Three orbiting helical wind ribbons wrapping around Biyeon's body
		for k in range(3):
			var phase := clock * (9.5 + float(k) * 2.2) + float(k) * (TAU / 3.0)
			var y_off := sin(phase * 0.55) * 26.0
			var rx := 58.0 + float(k) * 6.0
			var ry := 18.0
			var pts := PackedVector2Array()
			for i in range(15):
				var ang := phase + float(i) / 14.0 * 2.3
				pts.append(Vector2(center.x + cos(ang) * rx, center.y + y_off + sin(ang) * ry))
			draw_polyline(pts, _c(red, Color(0.56, 0.98, 0.86, vis * 0.76), Color(0.98, 0.22, 0.22, vis * 0.82)), 3.6, true)
			draw_polyline(pts, _c(red, Color(0.96, 1.0, 0.97, vis * 0.86), Color(1.0, 0.86, 0.82, vis * 0.90)), 1.5, true)
		# Updraft wind ring & wisps under boots while floating
		var updraft_w := 112.0 + sin(clock * 12.0) * 10.0
		draw_set_transform(feet + Vector2(0.0, 6.0), 0.0, Vector2(1.0, 1.0))
		_stamp_tinted("wind", Rect2(-updraft_w * 0.5, -18.0, updraft_w, 36.0), (frame + 5) % 16, _c(red, Color(0.84, 1.0, 0.94, vis * 0.62), Color(1.90, 0.28, 0.24, vis * 0.72)))
		draw_set_transform(Vector2.ZERO)
		for g in range(3):
			var gp := fmod(clock * 2.2 + float(g) / 3.0, 1.0)
			var gx := feet.x + (float(g) - 1.0) * 28.0
			var gy := feet.y + 22.0 - gp * 54.0
			draw_line(Vector2(gx, gy + 14.0), Vector2(gx, gy), _c(red, Color(0.82, 1.0, 0.94, vis * sin(gp * PI) * 0.72), Color(1.0, 0.54, 0.44, vis * sin(gp * PI) * 0.80)), 2.2, true)

	func _draw_wind_deflection(deflection: Dictionary, frame: int) -> void:
		var dur := maxf(0.001, float(deflection.get("duration", State.WIND_DEFLECT_FX_DURATION)))
		var rem := clampf(float(deflection.get("remaining", 0.0)), 0.0, dur)
		if rem <= 0.0:
			return
		var red := bool(deflection.get("enraged", state.get("wind_enraged", state.get("enraged_active", false))))
		var t := 1.0 - rem / dur
		var fade := (1.0 - t) * (1.0 - t * 0.25)
		var pos: Vector2 = (deflection.get("pos", Vector2.ZERO) as Vector2) + shake
		var dir := float(int(deflection.get("direction", 1)))
		var out_vel: Vector2 = deflection.get("out_vel", Vector2(dir * 0.35, 1.0)) as Vector2
		var v_sign := signf(out_vel.y) if absf(out_vel.y) > 0.0001 else 1.0
		# Directional bitmap gust bursting outward along the crosswind ribbon.
		var gust_shift := Vector2(dir * (20.0 + t * 112.0), v_sign * (4.0 + t * 18.0))
		var gust_w := 164.0 + t * 140.0
		var gust_h := 58.0 - t * 16.0
		draw_set_transform(pos + gust_shift, dir * v_sign * -0.10, Vector2(dir, 1.0))
		_stamp_tinted("wind", Rect2(-gust_w * 0.5, -gust_h * 0.5, gust_w, gust_h), (frame + int(t * 10.0)) % 16, _c(red, Color(0.86, 1.0, 0.94, fade * 0.90), Color(1.95, 0.28, 0.24, fade * 0.94)))
		draw_set_transform(Vector2.ZERO)
		# Expanding swirling crescents at the contact point.
		var base_r := 18.0 + t * 44.0
		var spin := t * 4.8 * dir
		for k in range(2):
			var a0 := spin + float(k) * PI
			var span := (2.15 - t * 0.45) * dir
			draw_arc(pos, base_r, a0, a0 + span, 16, _c(red, Color(0.56, 0.96, 0.84, fade * 0.78), Color(0.98, 0.20, 0.22, fade * 0.86)), maxf(1.2, 4.4 * (1.0 - t * 0.6)), true)
			draw_arc(pos, base_r * 0.76, a0 + 0.35 * dir, a0 + span * 0.85, 14, _c(red, Color(0.96, 1.0, 0.96, fade * 0.88), Color(1.0, 0.84, 0.80, fade * 0.92)), maxf(1.0, 2.2 * (1.0 - t * 0.5)), true)
		# Three delicate curved wind-leaf wisps whipping sideways in wind_direction.
		for s in range(3):
			var phase := clampf(t * 1.15 - float(s) * 0.08, 0.0, 1.0)
			var wisp_a := fade * (1.0 - phase * 0.55) * 0.85
			var arc_y := sin(phase * PI) * v_sign * (18.0 + float(s) * 9.0)
			var w_pos := pos + Vector2(dir * (18.0 + phase * (110.0 + float(s) * 32.0)), (float(s) - 1.0) * 16.0 + arc_y)
			var w_ang := dir * v_sign * (0.28 - phase * 0.45)
			var w_tip := Vector2(cos(w_ang), sin(w_ang)) * dir * (16.0 - phase * 5.0)
			draw_line(w_pos - w_tip * 0.5, w_pos + w_tip * 0.5, _c(red, Color(0.95, 1.0, 0.94, wisp_a), Color(1.0, 0.58, 0.46, wisp_a)), maxf(1.4, 3.2 - phase * 1.5), true)

	func _draw_wind_curve_trail() -> void:
		var trail_raw: Variant = state.get("wind_curve_trail", [])
		if not (trail_raw is Array):
			return
		var trail: Array = trail_raw
		var curve_rem := float(state.get("wind_curve_remaining", 0.0))
		var fade_rem := float(state.get("wind_curve_trail_fade", 0.0))
		var alpha_scale := 1.0 if curve_rem > 0.0 else clampf(fade_rem / State.WIND_CURVE_TRAIL_FADE_DURATION, 0.0, 1.0)
		if alpha_scale <= 0.01:
			return
		var red := bool(state.get("wind_curve_enraged", state.get("wind_enraged", state.get("enraged_active", false))))
		var pts := PackedVector2Array()
		for item in trail:
			if item is Vector2:
				pts.append((item as Vector2) + shake)
		if curve_rem > 0.0:
			var live_pos: Vector2 = (state.get("wind_curve_ball_pos", Vector2.ZERO) as Vector2) + shake
			if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(live_pos) > 2.0:
				pts.append(live_pos)
		if pts.size() < 2:
			return
		var count := pts.size() - 1
		for i in range(count):
			var frac := float(i + 1) / float(count)
			var a := frac * frac * alpha_scale
			draw_line(pts[i], pts[i + 1], _c(red, Color(0.42, 0.94, 0.80, a * 0.46), Color(0.95, 0.14, 0.18, a * 0.56)), 18.0 * frac + 2.5, true)
			draw_line(pts[i], pts[i + 1], _c(red, Color(0.74, 0.99, 0.90, a * 0.78), Color(1.0, 0.42, 0.34, a * 0.84)), 8.0 * frac + 1.4, true)
			draw_line(pts[i], pts[i + 1], _c(red, Color(0.98, 1.0, 0.97, a * 0.94), Color(1.0, 0.90, 0.86, a * 0.96)), 3.0 * frac + 0.9, true)

	func _draw_wind_curve_vortex(clock: float) -> void:
		var curve_rem := float(state.get("wind_curve_remaining", 0.0))
		if curve_rem <= 0.0:
			return
		var red := bool(state.get("wind_curve_enraged", state.get("wind_enraged", state.get("enraged_active", false))))
		var curve_dur := maxf(0.001, float(state.get("wind_curve_duration", State.WIND_CURVE_DURATION)))
		var life := clampf(curve_rem / curve_dur, 0.0, 1.0)
		var ball_pos: Vector2 = (state.get("wind_curve_ball_pos", Vector2.ZERO) as Vector2) + shake
		var dir := float(int(state.get("wind_curve_direction", 1)))
		var spin_angle := clock * (36.0 if red else 28.0) * dir
		var radius := (25.0 if red else 22.0) + (1.0 - life) * 6.0
		# Two fast-orbiting crescents showing active billiard English spin on the ball.
		for k in range(2):
			var start_ang := spin_angle + float(k) * PI
			var arc_span := 2.05 * dir
			draw_arc(ball_pos, radius, start_ang, start_ang + arc_span, 14, _c(red, Color(0.50, 0.97, 0.84, life * 0.90), Color(0.98, 0.18, 0.22, life * 0.94)), 4.6 * life + 1.4, true)
			draw_arc(ball_pos, radius - 4.0, start_ang + 0.25 * dir, start_ang + arc_span * 0.85, 12, _c(red, Color(0.97, 1.0, 0.97, life * 0.95), Color(1.0, 0.86, 0.82, life * 0.96)), 2.3 * life + 0.9, true)
			var tail_start := ball_pos + Vector2(cos(start_ang + arc_span), sin(start_ang + arc_span)) * radius
			var tail_end := tail_start + Vector2(dir * 20.0, 0.0).rotated(0.32 * float(k - 0.5))
			draw_line(tail_start, tail_end, _c(red, Color(0.88, 1.0, 0.94, life * 0.80), Color(1.0, 0.56, 0.44, life * 0.86)), 2.2, true)

	func _stamp(key: String, rect: Rect2, frame: int, opacity: float) -> void:
		_stamp_tinted(key, rect, frame, Color(1.0, 1.0, 1.0, opacity))

	func _stamp_tinted(key: String, rect: Rect2, frame: int, modulate: Color) -> void:
		var texture := Assets.get_texture(key)
		if texture != null:
			draw_texture_rect_region(texture, rect, Assets.fx_region(key, frame), modulate)

var _clip: Control
var _paint: BitmapLayer

func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	_clip = Control.new()
	_clip.name = "BiyeonPlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)
	_paint = BitmapLayer.new()
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.size = FIELD_SIZE
	_clip.add_child(_paint)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_level = true
	z_as_relative = false
	z_index = 6
	hide()

static func field_size(context: Dictionary) -> Vector2:
	return Vector2(State.width_of(context), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))

func _apply_field_size(size: Vector2) -> void:
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size
	_paint.field_width = size.x

func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	var enabled := int(context.get("current_stage", 0)) == 4 and str(context.get("stage_boss_variant", "")) == "biyeon" and bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", false))
	if not enabled:
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))
	_paint.state = context.get("stage4_biyeon", {})
	_paint.shake = shake
	_paint.queue_redraw()
	show()

func tear_down(free_self: bool = false) -> void:
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	super.tear_down(free_self)

func get_debug_state() -> Dictionary:
	return {"visible": visible, "clip_contents": _clip != null and _clip.clip_contents, "clip_size": _clip.size if _clip != null else Vector2.ZERO, "field_width": _paint.field_width if _paint != null else 0.0, "state_empty": _paint == null or _paint.state.is_empty()}
