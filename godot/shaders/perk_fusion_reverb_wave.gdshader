shader_type canvas_item;
render_mode blend_add, unshaded;

// 상승무공 「잔향」 음파 층 발광(ADD) 셰이더.
//
// 절차 베이크 조각(perk_fusion_reverb_texture_cache.gd 의 wave_disc)을 방사
// 봉투로 받아, 즉시모드 쿼드가 못 만드는 "움직이는 겹"만 픽셀로 합성한다:
//   - 패들에서 바깥으로 번지며 옅어지는 동심 음파 고리(채움 밴드, ring_count 겹)
//   - 도플러: 이동 방향 앞쪽은 고리가 촘촘하고 뒤쪽은 늘어진다(flow_dir·move_ratio)
//   - 미세 노이즈 결(공기가 울리는 층)
//   - 발동 순간 코어 백열(core_heat)과 만료 직전 잦아드는 페이드(fade)
//
// GRT-047: ADD 는 어두운 조각에 더할 빛이 없다. 받는 wave_disc 조각은 가운데가
// 찬 밝은 RGB 로 굽혀 있어야 한다.
// GRT-065: 출력 RGB 를 alpha 로 프리멀티플라이하지 않는다. 감쇠는 alpha 채널만.
// 선을 긋지 않는다. 모든 겹은 채움 + 페더다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float core_heat : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float move_ratio : hint_range(0.0, 1.0) = 0.0;
uniform vec2 flow_dir = vec2(1.0, 0.0);
uniform float ring_count : hint_range(2.0, 14.0) = 6.0;
uniform float ring_speed = 3.4;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 2.5) = 1.0;
uniform vec4 fresh_color : source_color = vec4(0.36, 0.96, 1.0, 1.0);
uniform vec4 warm_color : source_color = vec4(1.0, 0.80, 0.24, 1.0);
uniform vec4 core_color : source_color = vec4(0.96, 1.0, 1.0, 1.0);

varying vec4 v_modulate;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(
			dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0)),
			dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)),
			u.x
		),
		mix(
			dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
			dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)),
			u.x
		),
		u.y
	);
}

float fbm2(vec2 p) {
	return 0.62 * vnoise(p) + 0.38 * vnoise(p * 2.1 + vec2(3.7, -1.9));
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	float gate = piece.a * envelope * fade;
	if (gate <= 0.001) {
		discard;
	}

	vec2 centered = (UV - vec2(0.5)) * 2.0;
	// 도플러: 고리 중심을 이동 반대 방향으로 밀어 앞은 촘촘, 뒤는 늘어지게.
	vec2 c = centered + flow_dir * (0.24 * move_ratio);
	float radius = length(c);

	// 동심 음파 고리: 안에서 밖으로 밀리는 채움 밴드. 바깥으로 갈수록 옅다.
	float phase = radius * ring_count * 6.2831853 - elapsed * ring_speed;
	float band = pow(sin(phase) * 0.5 + 0.5, 5.0);
	float ring_body = band * smoothstep(0.10, 0.36, radius) * (1.0 - smoothstep(0.58, 1.0, radius));
	// 울림: 고리 밝기가 천천히 숨 쉰다.
	ring_body *= 0.70 + 0.30 * (0.5 + 0.5 * sin(elapsed * 4.6 + radius * 5.0));

	// 미세 노이즈 결: 공기가 떨리는 층. 디테일 LOD 로 옥타브 비용을 줄인다.
	float detail = max(0.25, detail_scale);
	float grain = 0.78 + 0.22 * (0.5 + fbm2(centered * 8.0 * detail + vec2(elapsed * 0.42, -elapsed * 0.27)));

	// 코어: 상시엔 옅은 청록 심지, 발동 순간엔 백열.
	float core = pow(clamp(1.0 - radius * 2.3, 0.0, 1.0), 1.7);
	float energy = ring_body * 0.66 * grain + core * (0.20 + 1.05 * core_heat);

	// 바깥(오래 퍼진) 고리는 금빛으로 식고 안쪽은 청록으로 신선하다.
	float warmth = smoothstep(0.30, 0.94, radius);
	vec3 col = mix(fresh_color.rgb, warm_color.rgb, warmth * 0.82);
	col = mix(col, core_color.rgb, clamp(core * (0.45 + 0.9 * core_heat), 0.0, 1.0));

	float alpha = clamp(gate * energy * 0.92, 0.0, 1.0);
	COLOR = vec4(col * intensity * v_modulate.rgb, alpha * v_modulate.a);
}
