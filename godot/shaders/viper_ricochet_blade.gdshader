shader_type canvas_item;
render_mode blend_mix, unshaded;

// 세린 검기파(ricochet_slash) 칼날 본체 셰이더 (MIX, RS-FX-1).
//
// 절차 베이크 조각(viper_ricochet_blade_texture_cache.gd 의 blade)을 받아, 정적 조각이
// 못 만드는 "살아 있는 강철" 만 픽셀로 더한다:
//   - breath   : 0.92~1.08 밝기·알파 숨쉬기(주기는 호스트 시계가 준다). 대놓고 발광하지
//                않고 날 선 붉은 강철이 미세하게 숨 쉬는 느낌.
//   - shimmer  : 날끝 능선(베이크 코어, r 채널이 높은 픽셀)을 따라 흐르는 얇은 하이라이트.
//   - life     : 수명 끝 0.2 구간에서 페더가 바깥부터 풀리고 알파가 잦아든다.
//   - slip     : 빗맞음 밀기 중 코어가 0~2px 흔들린다.
//
// 발광은 이 셰이더가 아니라 별도 ADD 글로우 겹이 맡는다(GRT-047/065). 여기서는 MIX 만.
// 선을 긋지 않는다. 모든 겹은 채움 + 페더다.

uniform float flow_time = 0.0;
uniform float edge_shimmer : hint_range(0.0, 0.10) = 0.045;
uniform float breath : hint_range(0.80, 1.20) = 1.0;
uniform float life_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float slip : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shimmer_color : source_color = vec4(1.0, 0.86, 0.72, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 uv = UV;
	// 빗맞음: 코어가 가로축으로 살짝 흔들린다(최대 2px, 조각 높이 64px 기준).
	float wobble_px = slip * 2.0 * sin(flow_time * 41.0 + uv.x * 19.0);
	uv.y += wobble_px / 64.0;
	vec4 piece = texture(TEXTURE, uv);
	if (piece.a <= 0.002) {
		discard;
	}

	// 수명 끝 0.2 구간: 페더 확장(옅은 가장자리부터 풀림) + 알파 감쇠.
	float ending = 1.0 - smoothstep(0.0, 0.20, life_ratio);
	float feather = mix(piece.a, pow(piece.a, 2.2), ending);
	float alpha = feather * pow(1.0 - ending, 1.15);

	// 날끝 결: 능선(베이크 코어) 위를 흐르는 얇은 하이라이트 밴드.
	float ridge = smoothstep(0.74, 0.96, piece.r);
	float phase = fract(uv.x * 1.35 - flow_time * 0.85);
	float band = 1.0 - smoothstep(0.0, 0.14, abs(phase - 0.5));
	float shimmer = clamp(edge_shimmer * 9.0, 0.0, 0.6) * band * ridge;
	vec3 col = mix(piece.rgb, shimmer_color.rgb, shimmer);
	// 본체 전체에는 아주 옅은 광택만(strong 하이라이트 금지).
	col += vec3(0.025, 0.010, 0.006) * band;

	// 숨쉬기: 밝기는 breath 그대로, 알파는 절반만 따라간다.
	col *= breath;
	alpha *= mix(1.0, breath, 0.5);

	COLOR = vec4(col * v_modulate.rgb, clamp(alpha, 0.0, 1.0) * v_modulate.a);
}
