shader_type canvas_item;
render_mode blend_add;
uniform bool exclusion_enabled = false;
uniform vec4 exclusion_rect_px = vec4(0.0);

// 수호의 샘터 옥 장막.
// 절차로 구운 jade_veil / lotus_seal / ripple_ring 조각을 도메인 워프해서
// 옥의 결이 물속에서 흔들리는 것처럼 만든다. 선을 긋지 않고 조각의 충전
// 알파를 굴절·발광으로만 움직인다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float surge : hint_range(0.0, 1.0) = 0.0;
uniform float distort_strength : hint_range(0.0, 0.08) = 0.018;
uniform float flow_speed : hint_range(0.0, 6.0) = 1.0;
uniform float vein_speed : hint_range(0.0, 4.0) = 0.85;
uniform float breath_amp : hint_range(0.0, 0.6) = 0.16;
uniform float caustic_scale : hint_range(0.0, 48.0) = 19.0;
uniform float core_clear_strength : hint_range(0.0, 1.0) = 0.0;
uniform float core_clear_radius : hint_range(0.0, 0.5) = 0.22;
uniform float core_clear_softness : hint_range(0.01, 0.5) = 0.16;
uniform float detail_scale : hint_range(0.0, 1.0) = 1.0;
uniform vec4 jade_color : source_color = vec4(0.34, 0.86, 0.70, 1.0);
uniform vec4 water_color : source_color = vec4(0.83, 0.99, 0.96, 1.0);
uniform vec4 soul_color : source_color = vec4(1.0, 0.90, 0.60, 1.0);

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0)),
				   dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
			   mix(dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
				   dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered);

	// 도메인 워프: 옥 결이 물살에 밀리는 굴절.
	vec2 warp = vec2(
		vnoise(uv * 4.2 + vec2(elapsed * 0.31, 0.0)),
		vnoise(uv * 4.2 + vec2(0.0, elapsed * 0.37))
	);
	warp += detail_scale * 0.5 * vec2(
		vnoise(uv * 8.6 - vec2(elapsed * 0.19, 0.0)),
		vnoise(uv * 8.6 - vec2(0.0, elapsed * 0.24))
	);
	vec2 duv = uv + warp * distort_strength * (0.55 + 0.45 * surge);

	vec4 tex = texture(TEXTURE, duv);
	vec3 col = tex.rgb * tex.a;
	float lum = max(max(col.r, col.g), col.b);

	// 중심 비우기: 떠오른 아이콘/조각상이 빛에 잡아먹히지 않게.
	float core_mask = smoothstep(core_clear_radius, core_clear_radius + core_clear_softness, dist);
	float core_keep = mix(1.0 - core_clear_strength, 1.0, core_mask);
	lum *= core_keep;
	col *= core_keep;

	// 물비늘: 중심에서 퍼지는 캐스틱 파문.
	float caustic = sin(dist * caustic_scale - elapsed * flow_speed * 5.4) * 0.5 + 0.5;
	caustic = pow(caustic, 4.0);

	// 옥 결 반짝임.
	float vein = vnoise(vec2(elapsed * vein_speed, dist * 7.4)) * 0.5 + 0.5;

	vec3 tinted = mix(jade_color.rgb, water_color.rgb, vein);
	col = mix(col, tinted * lum, 0.42);
	col += caustic * lum * 0.46 * water_color.rgb;
	col += surge * lum * 0.34 * soul_color.rgb;

	float breath = 1.0 - breath_amp + breath_amp * sin(elapsed * 2.1);
	// 샘터에는 승인된 의식 배판/고리가 이미 중앙을 밝히고 있다. 여기서 더
	// 크게 더하면 조각상 손바닥이 흰색으로 날아간다(9/4 실창 캡처에서 실측).
	float amplitude = envelope * (0.46 + 0.30 * surge);

	COLOR = vec4(col * amplitude, lum * breath * amplitude * COLOR.a);
	if (exclusion_enabled && FRAGCOORD.x >= exclusion_rect_px.x && FRAGCOORD.y >= exclusion_rect_px.y
		&& FRAGCOORD.x < exclusion_rect_px.z && FRAGCOORD.y < exclusion_rect_px.w) {
		COLOR.a = 0.0;
	}
}
