shader_type canvas_item;
render_mode blend_add, unshaded;

// Stage 6 테트리서 초인 광선 발광(ADD) 셰이더.
//
// 절차 베이크 조각(stage6_tetriser_fx_texture_cache.gd 의 beam_profile /
// beam_ground)을 길이-폭 봉투로 받아, 즉시모드 draw_line 두 줄이 못 만드는
// "겹"만 픽셀로 합성한다.
//
//   layer_mode 0 = 코어      : 흰빛 포화 심지 + 진행 방향 난류 + 선단 와이프
//   layer_mode 1 = 헤일로    : 넓고 무른 발광 + 색수차 가장자리
//   layer_mode 2 = 지면 반사 : 납작한 저주파 번짐(빔이 바닥을 달군다)
//
//   phase_mode 0 = 충전 예고 : 원점으로 빨려드는 에너지 띠, 심지는 아직 얇다
//   phase_mode 1 = 발사      : 완전 개방
//   phase_mode 2 = 잔광      : 흩어지며 위로 흔들리는 열
//
// GRT-047: ADD 는 어두운 조각에 더할 빛이 없다. 받는 조각은 중심이 밝은 RGB.
// GRT-065: RGB 에 알파를 미리 곱하지 않는다. 곱하면 ADD 에서 alpha 제곱으로 죽는다.
// 선을 긋지 않는다. 모든 겹은 채움 + 페더다.

uniform float elapsed = 0.0;
uniform int layer_mode : hint_range(0, 2) = 0;
uniform int phase_mode : hint_range(0, 2) = 1;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float beam_seed = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.72, 0.32, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.34, 0.12, 1.0);

varying vec4 v_modulate;

const float TAU_F = 6.28318530718;

float hash11(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0)),
			dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
		mix(dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
			dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x),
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
	float piece_alpha = piece.a * envelope;
	if (piece_alpha <= 0.002) {
		discard;
	}

	float detail = max(0.25, detail_scale);
	float along = UV.x;                       // 0 = 발사구, 1 = 착탄점
	float across = UV.y * 2.0 - 1.0;          // -1 ~ 1
	float d = abs(across);

	// --- 공통 난류. 빔을 따라 흐르며 폭을 흔든다(움직이는 겹).
	float flow = fbm(vec2(along * 9.0 * detail + beam_seed, across * 2.4 - elapsed * 3.1));
	float wobble = flow * 0.22;

	// --- 겹별 폭 프로파일. 전부 채움이며 둘레 스트로크가 없다.
	float body = 0.0;
	if (layer_mode == 0) {
		// 코어: 세 겹으로 찬 몸통이다. 지수를 낮춰 폭 전체가 빛으로 차게
		// 하고(선으로 읽히지 않게), 그 위에 백열과 심지를 얹는다.
		float core_d = clamp(d * (1.0 + wobble), 0.0, 1.0);
		body = pow(clamp(1.0 - core_d, 0.0, 1.0), 1.6) * 0.95;
		// 안쪽 백열.
		body += pow(clamp(1.0 - core_d * 1.6, 0.0, 1.0), 2.0) * 0.80;
		// 가장 안쪽 심지.
		body += pow(clamp(1.0 - core_d * 3.2, 0.0, 1.0), 2.0) * 0.95;
	} else if (layer_mode == 1) {
		// 헤일로: 넓고 무른 빛. 저주파 맥동으로 숨 쉰다.
		float breath = 0.86 + 0.14 * sin(elapsed * 6.4 + beam_seed);
		body = pow(clamp(1.0 - d, 0.0, 1.0), 1.05) * 1.05 * breath;
		// 가장자리 색수차 띠 — 선이 아니라 부드러운 채움 밴드.
		body += (1.0 - smoothstep(0.0, 0.34, abs(d - 0.62 - wobble * 0.2))) * 0.30;
	} else {
		// 지면 반사: 납작하고 흐린 번짐. 길이 방향 저주파로 일렁인다.
		float shimmer = 0.80 + 0.20 * sin(along * 7.0 - elapsed * 2.2 + beam_seed);
		body = pow(clamp(1.0 - d, 0.0, 1.0), 1.9) * shimmer * 1.15;
	}

	// --- 위상별 봉투.
	float phase_gain = 1.0;
	float travel = 0.0;
	if (phase_mode == 0) {
		// 충전 예고: 착탄 예정점에서 발사구로 빨려드는 에너지 띠.
		// fract 를 그대로 쓰면 띠마다 하드 엣지가 생겨 사각 토막으로 읽힌다
		// (실창 캡처 확인). 연속 주기 함수로 흐르게 만든다.
		float gather = 0.5 + 0.5 * cos(TAU_F * (along * 3.2 + elapsed * 1.35 + beam_seed));
		travel = pow(gather, 4.0) * (0.35 + 0.65 * progress);
		// 심지는 progress 를 따라서만 열린다.
		phase_gain = (0.12 + 0.72 * progress);
		// 착탄 예정점 쪽에 빛이 고인다(예고).
		phase_gain *= 0.55 + 0.75 * pow(along, 2.0);
	} else if (phase_mode == 1) {
		// 발사: 선단 와이프가 앞으로 지나간 뒤 완전 개방.
		// smoothstep 은 edge0 < edge1 이어야 정의된다. 역순으로 넣으면 결과가
		// 정의되지 않으므로 1.0 - smoothstep 으로 뒤집는다.
		// 레이저는 순식간에 닿는다. 선단이 느리면 남은 구간이 가느다란 실선으로
		// 보여서 정확히 "선"으로 읽힌다(첫 실창 캡처에서 확인). 바닥값도 0 이다.
		float head = clamp(progress * 9.0, 0.0, 1.2);
		float wipe = 1.0 - smoothstep(head - 0.22, head, along);
		phase_gain = wipe;
		// 선단 자체가 가장 밝다.
		travel = (1.0 - smoothstep(0.0, 0.10, abs(along - head))) * 1.15 * wipe;
		// 후반 감쇠.
		phase_gain *= 1.0 - 0.35 * smoothstep(0.65, 1.0, progress);
	} else {
		// 잔광: 흩어지며 위로 흔들리는 열. 조각조각 끊긴다.
		float dissipate = 0.5 + 0.5 * fbm(vec2(along * 6.0 * detail - elapsed * 1.4, across * 1.8 + elapsed * 0.9));
		phase_gain = (1.0 - progress) * (0.35 + 0.65 * dissipate);
		travel = pow(clamp(1.0 - d * 1.4, 0.0, 1.0), 3.0) * (1.0 - progress) * 0.45
			* (0.5 + 0.5 * sin(along * 11.0 - elapsed * 5.0 + beam_seed));
	}

	float energy = clamp(body * phase_gain + travel * 0.85, 0.0, 3.0);
	if (energy <= 0.002) {
		discard;
	}

	// --- 색: 바깥은 주홍, 안쪽은 백열. 코어 겹만 완전히 하얗게 탄다.
	vec3 col = mix(edge_color.rgb, hot_color.rgb, clamp(energy * 1.15, 0.0, 1.0));
	float whiten = clamp(energy * energy * 0.7, 0.0, 1.0);
	if (layer_mode == 0) {
		whiten = clamp(whiten + 0.35, 0.0, 1.0);
	}
	col = mix(col, core_color.rgb, whiten);
	// 헤일로 겹은 바깥으로 갈수록 푸른 쪽으로 흩어져 색수차로 읽힌다.
	if (layer_mode == 1) {
		col.b = clamp(col.b + smoothstep(0.35, 0.95, d) * 0.28, 0.0, 1.0);
		col.g = clamp(col.g - smoothstep(0.55, 1.0, d) * 0.12, 0.0, 1.0);
	}
	// 스파클: 빔 안에서 튀는 미세 광점(선이 아니라 점).
	// 길이 방향으로만 해시하면 폭 전체가 켜져서 가로 실선이 생긴다(실창 캡처
	// 확인). 폭 방향 셀까지 넣어 점으로 만든다.
	float spark_cell_along = floor(along * 220.0 * detail);
	float spark_cell_across = floor((across * 0.5 + 0.5) * 5.0);
	float spark = step(
		0.988,
		hash11(spark_cell_along * 7.13 + spark_cell_across * 131.7 + floor(elapsed * 24.0))
	);
	col += vec3(spark * pow(clamp(1.0 - d * 1.8, 0.0, 1.0), 3.0) * 0.5);

	float alpha = clamp(piece_alpha * energy, 0.0, 1.0);
	COLOR = vec4(col * intensity * v_modulate.rgb, alpha * v_modulate.a);
}
