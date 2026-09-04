shader_type canvas_item;
render_mode blend_add, unshaded;

// 파법호신결 결계 마법진 발광(ADD) 셰이더.
//
// 절차 베이크 조각(perk_fusion_spellbreaker_ward_texture_cache.gd 의 halo)을
// 방사 봉투로 받아, 즉시모드 쿼드가 못 만드는 "움직이는 겹"만 픽셀로 합성한다:
//   - 안에서 밖으로 밀려나는 법력 파문 띠(ring_count 겹)
//   - 팔괘 8자리를 도는 각 스윕(진법이 돌고 있다는 신호)
//   - 한지 결 노이즈(종이 부적 실체감)
//   - 패링 순간 바깥으로 터지는 파열 충격 띠(break_wave)
//
// GRT-047: ADD 는 어두운 조각에 더할 빛이 없다. 받는 halo 조각은 가운데가 찬
// 밝은 RGB 로 굽혀 있어야 한다.
// 선을 긋지 않는다. 모든 겹은 채움 + 페더다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float parry_flash : hint_range(0.0, 1.0) = 0.0;
uniform float break_wave : hint_range(0.0, 1.6) = 1.6;
uniform float spin = 0.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float ring_count : hint_range(2.0, 16.0) = 7.0;
uniform float ring_speed = 1.45;
uniform float sweep_speed = 0.85;
uniform float intensity : hint_range(0.0, 2.5) = 1.0;
uniform vec4 core_color : source_color = vec4(0.92, 0.99, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(0.52, 0.94, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.30, 0.52, 1.0, 1.0);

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 3; k++) {
		v += a * vnoise(p);
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	float envelope_alpha = piece.a * envelope;
	if (envelope_alpha <= 0.001) {
		discard;
	}

	float detail = max(0.25, detail_scale);
	vec2 centered = UV - vec2(0.5);
	float radius = length(centered) * 2.0;
	float angle = atan(centered.y, centered.x) + spin;

	// 법력 파문: 안에서 밖으로 밀리는 채움 띠 여러 겹.
	float ripple_phase = radius * ring_count - elapsed * ring_speed;
	float ripple = pow(sin(ripple_phase) * 0.5 + 0.5, 4.0);
	float ripple_body = ripple * smoothstep(0.06, 0.42, radius) * (1.0 - smoothstep(0.72, 1.0, radius));

	// 팔괘 스윕: 8자리를 도는 밝은 부채.
	float sweep_angle = angle * 8.0 - elapsed * sweep_speed * 8.0;
	float sweep = pow(max(0.0, cos(sweep_angle)), 8.0);
	float sweep_body = sweep * smoothstep(0.34, 0.66, radius) * (1.0 - smoothstep(0.86, 1.0, radius));

	// 한지 결: 종이 부적 실체감. 디테일 LOD 로 옥타브 비용을 줄인다.
	float grain = 0.82 + 0.18 * (0.5 + fbm(centered * 8.0 * detail + vec2(elapsed * 0.18, -elapsed * 0.12)));

	// 파열 충격 띠: 패링 순간 결계 바깥으로 한 번 터져 나간다.
	float shock = (1.0 - smoothstep(0.0, 0.16, abs(radius - break_wave))) * parry_flash;

	float core_bloom = pow(clamp(1.0 - radius * 1.9, 0.0, 1.0), 2.0);
	float energy = ripple_body * 0.62 + sweep_body * 0.46 + shock * 1.15 + core_bloom * 0.42;
	energy *= grain;

	vec3 col = mix(edge_color.rgb, hot_color.rgb, clamp(energy * 1.25, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(energy * energy * 0.85 + shock * 0.65, 0.0, 1.0));

	float alpha = clamp(envelope_alpha * (0.24 + energy * 0.86 + parry_flash * 0.22), 0.0, 1.0);
	COLOR = vec4(col * intensity * v_modulate.rgb, alpha * v_modulate.a);
}
