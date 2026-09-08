shader_type canvas_item;
render_mode blend_add, unshaded;

// Stage 7 아카무 잔상/발광 "빛" 셰이더 (blend_add).
//
// 배치 V3 분리 근거는 stage7_akamu_hologram_glitch.gdshader 머리말과 한 쌍이다.
// 몸통은 blend_mix, 빛은 blend_add 여야 하는데 `render_mode` 는 셰이더 단위
// 상수라서 uniform 으로 전환할 수 없다. 그래서 두 파일이다. 채널(홀로그램/
// 초고속/분신)로 쪼개지 않았기 때문에 이 두 장이 아홉 개 드로 헬퍼를 전부
// 덮는다.
//
// 입력 텍스처는 언제나 절차 베이크 조각(스트리크 기저 / 소프트 글로우)이다.
// 보스 아틀라스를 이 셰이더로 읽지 않는다 — 아틀라스 샘플링은 몸통 셰이더가
// 독점하고, 여기서는 region 산술이 필요 없다.
//
// GRT-065: blend_add 에 rgb 를 알파로 미리 곱해 넣으면 빛이 alpha 제곱으로
// 죽는다. 아래 출력은 rgb 를 프리멀티플라이하지 않는다.
//
// 시드는 안정 원점(개체 id / 채널 상수)에서 받는다. 셰이크 위치를 시드로
// 쓰면 화면이 흔들릴 때 잔상 무늬가 같이 튄다.

uniform float elapsed = 0.0;
uniform float seed = 0.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.0;

// 스트리크 진행축 프로파일. u=0 이 꼬리, u=1 이 머리다.
uniform float head_bias : hint_range(0.0, 1.0) = 0.86;
uniform float taper : hint_range(0.2, 4.0) = 1.6;
uniform float head_bloom_gain : hint_range(0.0, 4.0) = 1.3;

// 시간축으로 흐르는 필라멘트. 잔상이 "반투명 복사"가 아니라 흐르는
// 스트리크로 읽히게 하는 핵심 겹이다.
uniform float striation_density = 7.0;
uniform float striation_skew = 3.0;
uniform float flow_speed = 2.2;
uniform float striation_gain : hint_range(0.0, 2.0) = 0.55;

// 진행축 색분리 폭(UV 단위).
uniform float chroma_uv : hint_range(0.0, 0.2) = 0.014;
uniform float sparkle : hint_range(0.0, 1.0) = 0.45;
uniform float sparkle_cells_u = 22.0;
uniform float sparkle_cells_v = 6.0;

// 저주파 맥동. 접지 발광/헤일로처럼 흐르지 않는 광원용.
uniform float pulse_speed = 2.4;
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.0;

uniform vec3 core_color : source_color = vec3(1.0, 0.72, 0.36);
uniform vec3 edge_color : source_color = vec3(1.0, 0.28, 0.08);

varying vec4 v_modulate;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float base = texture(TEXTURE, uv).a;
	if (base <= 0.0005) {
		discard;
	}

	// 1겹: 진행축 몸통. 머리가 밝고 꼬리로 갈수록 옅어진다.
	float head = clamp(uv.x, 0.0, 1.0);
	float body = base * mix(0.18, 1.0, pow(head, taper));

	// 2겹: 시간축 필라멘트. u 로 기울인 사인 띠가 elapsed 로 흘러간다.
	float phase = (uv.y * striation_density + uv.x * striation_skew - elapsed * flow_speed) * 6.2831853;
	float fil = pow(0.5 + 0.5 * sin(phase + seed * 5.7), 3.0);

	// 3겹: 진행축 색분리. 텍스처 알파 차이를 그대로 빛 프린지로 쓴다.
	float a_r = texture(TEXTURE, uv + vec2(chroma_uv, 0.0)).a;
	float a_b = texture(TEXTURE, uv - vec2(chroma_uv, 0.0)).a;

	vec3 col = mix(edge_color, core_color, pow(head, 2.0));
	col += vec3(max(a_r - base, 0.0), 0.0, max(a_b - base, 0.0)) * 0.9;
	col += core_color * fil * striation_gain;

	// 4겹: 머리 광원. 채움 가우시안이라 둘레 선이 생기지 않는다.
	float du = (uv.x - head_bias) * 4.5;
	float dv = (uv.y - 0.5) * 3.2;
	float bloom = exp(-du * du) * exp(-dv * dv);
	col += core_color * bloom * head_bloom_gain;

	// 5겹: 결정적 빛점. 프레임 해시라 gameplay RNG 를 건드리지 않는다.
	vec2 cell = floor(vec2(uv.x * sparkle_cells_u, uv.y * sparkle_cells_v));
	float sp = hash21(cell + floor(elapsed * 12.0) + seed);
	float spark = step(1.0 - sparkle * 0.10, sp) * base;
	col += vec3(1.0, 0.96, 0.90) * spark * 0.85;

	float pulse = 1.0 - pulse_depth + pulse_depth * (0.5 + 0.5 * sin(elapsed * pulse_speed + seed * 2.3));
	float alpha = clamp(
		(body * (0.55 + 0.45 * fil) + bloom * 0.55 + spark * 0.45) * intensity * pulse,
		0.0,
		1.0
	);
	if (alpha <= 0.002) {
		discard;
	}

	// GRT-065: rgb 는 알파로 프리멀티플라이하지 않는다.
	COLOR = vec4(col * v_modulate.rgb, alpha * v_modulate.a);
}
