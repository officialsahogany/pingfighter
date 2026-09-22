// 화염 지대 불꽃 본체 셰이더 (열화병 / 화조뢰 / 용염토식 공유).
//
// 이 셰이더가 따로 있는 이유. 지대 화염은 오랫동안 홍련 inferno 계열 ADD
// 프리셋을 빌려 썼는데, ADD 는 1층 모래 바닥처럼 밝은 지면 위에서 더할 빛이
// 없어 지대가 옅은 얼룩으로 사라졌다(실창 실측: 반생 시점 강한 화염 픽셀이
// 판정 면적의 0.2%). 여기서는 불꽃을 MIX 로 "몸이 있는 색면"으로 그린다.
//
// 픽셀 안에서 만드는 것.
//   1. 바닥 곡선  — 쿼드 아랫변이 지면 타원의 앞쪽 반원을 따른다(가운데가 낮다).
//   2. 기둥       — 가운데가 높고 옆으로 갈수록 낮은 불기둥. life 로 내려앉는다.
//   3. 혀         — 위로 흐르는 fbm 연료가 각 열의 혀 높이를 정한다(연료 > 높이 =
//                   불). 연료가 낮은 열은 깊게 파여 혀 사이가 갈라진다.
//   4. 색면 3단   — 혀 끝까지 남은 열(heat)로 외염(적갈) → 중염(주황) → 화심(담황)
//                   포스터라이즈. 띠가 혀 모양을 따라가 붓으로 칠한 불처럼 읽힌다.
//                   경계는 살짝만 부드럽게(수채 번짐), 큰 색 덩어리로.
//
// 아트 디렉션: 큰 색면 + 단순한 명암 + 깔끔한 실루엣. 선을 긋지 않는다.
// MIX 이므로 GRT-065 의 alpha^2 소멸은 해당 없다. rgb 는 alpha 와 곱하지 않는다.
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform float elapsed = 0.0;
// 봉투. 1 = 전력, 0 = 꺼짐. 기둥 높이와 몸 알파를 함께 끌어내린다.
uniform float life : hint_range(0.0, 1.5) = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;

// 바닥 타원 반높이 / 쿼드 높이. 지면 타원의 앞쪽 반원이 쿼드 아랫변이 된다.
uniform float base_curve : hint_range(0.0, 0.6) = 0.28;
// 기둥 높이 = life * column_scale * ell^column_edge_pow. 가운데가 1, 양끝은 0 으로
// 내려가는 돔. 가장 높은 혀(연료 1)가 기둥 높이 × (fuel_gain + fuel_bias) 까지 닿는다.
uniform float column_scale : hint_range(0.5, 2.5) = 1.20;
uniform float column_edge_pow : hint_range(0.1, 2.0) = 0.55;
// 쿼드 윗변 근처에서 혀를 부드럽게 죽인다(잘린 평평한 꼭대기 방지). v 기준.
uniform float ceiling_start : hint_range(0.0, 1.0) = 0.80;
uniform float ceiling_end : hint_range(0.0, 1.0) = 0.98;

uniform float rise_speed : hint_range(0.0, 4.0) = 1.1;
uniform vec2 noise_scale = vec2(7.0, 1.6);
uniform float detail_mix : hint_range(0.0, 1.0) = 0.15;
// fbm 은 0.5 근처에 몰린다. 대비를 당겨야 혀 사이가 비어 실루엣이 생긴다.
uniform float fuel_contrast : hint_range(0.5, 4.0) = 2.4;
// 실루엣: heat = fuel^tongue_pow * fuel_gain + fuel_bias + base_boost * (1-h)^2 - h.
// heat > 0 인 곳이 불. 각 열의 혀 높이 = 그 열의 연료. tongue_pow < 1 이면 중간
// 연료도 높이 서서 평균 혀가 길어진다. base_boost 는 밑동을 연료와 무관하게
// 이어 붙여 밑동이 끊기지 않게 한다(크면 색 띠가 수평 층으로 눕는다).
uniform float fuel_bias : hint_range(0.0, 1.5) = 0.08;
uniform float fuel_gain : hint_range(0.0, 3.0) = 1.0;
uniform float tongue_pow : hint_range(0.2, 2.0) = 1.25;
uniform float base_boost : hint_range(0.0, 1.5) = 0.06;
// 밑동 알파 페이드(기둥 높이 비율). 불이 그을음 위에 "앉게" 아랫변을 녹인다.
uniform float root_fade : hint_range(0.0, 0.5) = 0.30;
// 바닥 곡선을 살짝 울퉁불퉁하게(칼로 자른 타원 접시로 읽히지 않게).
uniform float base_wobble : hint_range(0.0, 0.1) = 0.025;

// 색면 경계. 각 혀 안에서의 상대 깊이(1 = 밑동, 0 = 혀 끝) 기준이라 띠가 혀
// 모양을 따라 겹겹이 들어간다(붓으로 칠한 불꽃). 혀 끝은 외염, 안쪽은 중염,
// 밑동 쪽은 화심.
uniform float edge_softness : hint_range(0.005, 0.3) = 0.08;
uniform float mid_threshold : hint_range(0.0, 1.0) = 0.22;
uniform float core_threshold : hint_range(0.0, 1.0) = 0.64;

uniform vec4 outer_color : source_color = vec4(0.86, 0.27, 0.08, 1.0);
uniform vec4 mid_color : source_color = vec4(1.00, 0.62, 0.16, 1.0);
uniform vec4 core_color : source_color = vec4(1.00, 0.88, 0.48, 1.0);
uniform float body_alpha : hint_range(0.0, 1.0) = 0.85;

uniform float flicker_speed : hint_range(0.0, 30.0) = 6.0;
uniform float flicker_depth : hint_range(0.0, 1.0) = 0.16;
uniform float sway_amp : hint_range(0.0, 0.3) = 0.05;
uniform float sway_speed : hint_range(0.0, 8.0) = 1.7;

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

// 두 옥타브만 쓴다. 세 번째 옥타브는 혀 실루엣을 톱니처럼 잘게 찢어 놓아
// "큰 색면·깔끔한 실루엣" 방향과 어긋난다. 잔결은 detail 샘플이 조금만 더한다.
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 2; k++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float xc = uv.x * 2.0 - 1.0;
	float ell = sqrt(max(0.0, 1.0 - xc * xc));

	// 1. 바닥 곡선. 가운데(ell=1)는 쿼드 맨 아래, 옆(ell=0)은 base_curve 만큼 위.
	float bottom = 1.0 - base_curve * (1.0 - ell)
		- base_wobble * (vnoise(vec2(uv.x * 7.0, elapsed * 0.7)) * 0.5 + 0.5);
	float v = (bottom - uv.y) / max(0.02, bottom);
	float below_ground = step(bottom, uv.y);

	// 2. 기둥. 옆으로 갈수록 낮고, life 가 줄면 내려앉는다.
	float env = clamp(life, 0.0, 1.5);
	float column = env * column_scale * pow(ell, column_edge_pow);
	float h = max(0.0, v / max(0.02, column));

	// 3. 혀. 연료 fbm 이 위로 흐른다(uv.y 가 클수록 아래이므로 +elapsed 가 상승).
	float sway = sin(elapsed * sway_speed + uv.y * 5.0) * sway_amp * clamp(v, 0.0, 1.0);
	vec2 n_uv = vec2((uv.x + sway) * noise_scale.x, uv.y * noise_scale.y + elapsed * rise_speed);
	float fuel = fbm(n_uv) * 0.5 + 0.5;
	float detail = fbm(n_uv * 2.3 + vec2(7.1, 3.3 + elapsed * rise_speed * 0.6)) * 0.5 + 0.5;
	fuel = mix(fuel, detail, detail_mix);
	fuel = clamp((fuel - 0.5) * fuel_contrast + 0.5, 0.0, 1.0);

	// 구역별 위상 깜빡임(혀 높이가 흔들린다). 통째로 깜빡이지 않는다.
	float flick = vnoise(vec2(elapsed * flicker_speed, uv.x * 3.0)) * 0.5 + 0.5;
	float flicker = 1.0 - flicker_depth + flicker_depth * flick;
	// 쿼드 양옆은 타원 끝으로 갈수록 연료를 접는다. 수직 절단면이 보이면 안 된다.
	float side = smoothstep(0.0, 0.85, ell) * (1.0 - below_ground);
	float base = base_boost * pow(clamp(1.0 - h, 0.0, 1.0), 2.0);
	float tongue_top = ((pow(fuel, tongue_pow) * fuel_gain + fuel_bias) * flicker + base) * side;
	float heat = tongue_top - h;
	// 윗변 천장. 가장 높은 혀도 쿼드 안에서 자연스럽게 사그라든다.
	heat -= smoothstep(ceiling_start, ceiling_end, v) * 2.0;

	// 4. 색면 3단. 혀 안 상대 깊이 = 남은 열 / 그 열의 혀 높이.
	float depth = clamp(heat / max(0.05, tongue_top), 0.0, 1.0);
	float a_body = smoothstep(0.0, edge_softness, heat);
	float m_mid = smoothstep(mid_threshold, mid_threshold + edge_softness, depth);
	float m_core = smoothstep(core_threshold, core_threshold + edge_softness, depth);
	vec3 col = mix(outer_color.rgb, mid_color.rgb, m_mid);
	col = mix(col, core_color.rgb, m_core);

	float root = smoothstep(0.0, root_fade, h);
	float alpha = a_body * body_alpha * root * clamp(env / 0.08, 0.0, 1.0);
	COLOR = vec4(col * intensity * COLOR.rgb, alpha * COLOR.a);
}
