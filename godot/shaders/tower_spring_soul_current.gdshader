shader_type canvas_item;
render_mode blend_add;
uniform bool exclusion_enabled = false;
uniform vec4 exclusion_rect_px = vec4(0.0);

// 수호의 샘터 영혼 물살.
// 절차로 구운 water_band 조각을 축 방향으로 흘려서 샘물이 조각상을 감고
// 도는 물살을 만든다. head_bias 는 물살 선두를 밝혀 방향감을 준다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float scroll_speed : hint_range(0.0, 6.0) = 1.6;
uniform float fade_softness : hint_range(0.0, 1.0) = 0.20;
uniform float pulse_amp : hint_range(0.0, 0.6) = 0.18;
uniform float head_bias : hint_range(0.0, 1.0) = 0.35;
uniform float ripple_amp : hint_range(0.0, 0.2) = 0.035;
uniform vec4 tint : source_color = vec4(0.62, 0.97, 0.86, 1.0);
uniform vec4 soul_tint : source_color = vec4(1.0, 0.92, 0.66, 1.0);

void fragment() {
	vec2 uv = UV;

	// 물살은 길이 방향으로 흐르고, 폭 방향으로 잔물결을 탄다.
	vec2 duv = uv;
	duv.x = fract(uv.x - elapsed * scroll_speed * 0.17);
	duv.y = clamp(uv.y + sin(uv.x * 12.56637 - elapsed * 2.7) * ripple_amp, 0.0, 1.0);

	vec4 tex = texture(TEXTURE, duv);
	vec3 col = tex.rgb * tex.a;
	float lum = max(max(col.r, col.g), col.b);

	float tip_left = smoothstep(0.0, fade_softness, uv.x);
	float tip_right = smoothstep(1.0, 1.0 - fade_softness, uv.x);
	float along = tip_left * tip_right;

	float edge_top = smoothstep(0.0, 0.20, uv.y);
	float edge_bottom = smoothstep(1.0, 0.80, uv.y);
	float across = edge_top * edge_bottom;

	float pulse = (1.0 - pulse_amp) + pulse_amp * sin(elapsed * 4.4 - uv.x * 6.28318);
	float head = mix(1.0, smoothstep(0.15, 0.95, uv.x), head_bias);

	vec3 shaded = mix(tint.rgb, soul_tint.rgb, head_bias * smoothstep(0.55, 1.0, uv.x));

	float alpha = lum * along * across * pulse * head * envelope;
	COLOR = vec4(col * shaded * intensity * envelope, alpha * COLOR.a);
	if (exclusion_enabled && FRAGCOORD.x >= exclusion_rect_px.x && FRAGCOORD.y >= exclusion_rect_px.y
		&& FRAGCOORD.x < exclusion_rect_px.z && FRAGCOORD.y < exclusion_rect_px.w) {
		COLOR.a = 0.0;
	}
}
