shader_type canvas_item;
render_mode blend_mix, unshaded;

// 탑 노드 선택 경로의 오색 영기 구슬(무지개 자석 구체, 사용자 2026-10-05).
// tower_route_collision_fx_host 의 구슬 레이어가 이 재질을 들고 사각 하나로 그린다(즉시 드로우 캔버스의 재질 교체는
// 명령별로 적용되지 않는다). 그리기마다 바뀌는 값은 정점색으로 받는다 — fragment 의 COLOR 는 정점색×텍스처라
// vertex 에서 varying 으로 넘긴다:
//   r = 터짐 진행(0 = 떠 있는 구슬, 0 초과 = 맞은 뒤 부풀며 빛으로 풀려 흩어짐)
//   g = 시계(초 / CLOCK_PERIOD_SEC, 0..1)   b = 색상 위상(0..1)   a = 전체 불투명도
// 색은 색동(적·주황·황·녹·청·자·분홍)을 부드럽게 잇고 채도를 눌러 형광을 피한다(art_direction 4·11절).
// 구슬 둘레 코로나도 이 사각 안에서 면으로 칠하므로 선(stroke)이나 닫힌 고리 도형이 없다.

const float SPHERE_RADIUS = 0.56;
const float CLOCK_PERIOD_SEC = 64.0;
const float TAU_F = 6.28318531;

const vec3 PALETTE[7] = vec3[7](
	vec3(0.93, 0.31, 0.30),
	vec3(0.98, 0.58, 0.22),
	vec3(0.98, 0.86, 0.32),
	vec3(0.42, 0.82, 0.43),
	vec3(0.28, 0.70, 0.93),
	vec3(0.58, 0.41, 0.93),
	vec3(0.95, 0.46, 0.73)
);

varying vec4 v_params;


vec3 saekdong(float hue) {
	float scaled = fract(hue) * 7.0;
	int index = int(floor(scaled)) % 7;
	int next_index = (index + 1) % 7;
	return mix(PALETTE[index], PALETTE[next_index], smoothstep(0.0, 1.0, fract(scaled)));
}


void vertex() {
	v_params = COLOR;
}


void fragment() {
	float burst = clamp(v_params.r, 0.0, 1.0);
	float clock = v_params.g * CLOCK_PERIOD_SEC;
	float hue_phase = v_params.b;
	float opacity = clamp(v_params.a, 0.0, 1.0);
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float burst_ease = 1.0 - pow(1.0 - burst, 3.0);
	float radius = SPHERE_RADIUS * (1.0 + 0.42 * burst_ease);
	float rn = r / radius;

	// 코로나: 구슬 둘레의 옅은 오색 영기(면). 맞으면 바깥으로 번지며 사라진다.
	float corona_hue = angle / TAU_F + clock * 0.07 + hue_phase;
	vec3 corona_color = mix(saekdong(corona_hue), vec3(1.0, 0.96, 0.88), 0.32);
	float corona_band = 1.0 - smoothstep(radius * 0.9, 1.0, r);
	float corona_alpha = corona_band * corona_band * 0.22 * (0.82 + 0.18 * sin(clock * 2.1)) * (1.0 - burst_ease);

	// 구슬 몸: 소용돌이치는 색동 띠 + 기운 결 + 따뜻한 흰 심 + 무지갯빛 테 + 유리 광택.
	float z = sqrt(max(0.0, 1.0 - min(rn * rn, 1.0)));
	vec3 normal = normalize(vec3(p / radius, z + 0.0001));
	float swirl = angle + (1.0 - rn) * 2.6 - clock * 0.85;
	float hue = swirl / TAU_F + rn * 0.28 + 0.08 * sin(angle * 3.0 + clock * 1.6 + rn * 6.0) + hue_phase;
	vec3 base = saekdong(hue);
	float filament = 0.5 + 0.5 * sin(angle * 5.0 - clock * 2.4 + rn * 10.0 + 1.6 * sin(clock * 0.9 + rn * 5.0));
	filament = filament * filament * filament;
	vec3 light_dir = normalize(vec3(-0.42, -0.58, 0.70));
	vec3 body = base * (0.72 + 0.34 * max(dot(normal, light_dir), 0.0));
	body += saekdong(hue + 0.33) * filament * 0.46 * (1.0 - rn);
	float heart = exp(-rn * rn * 6.0) * (0.86 + 0.14 * sin(clock * 3.3));
	body = mix(body, vec3(1.0, 0.97, 0.90), heart * 0.60);
	float rim = pow(1.0 - z, 2.4);
	body = mix(body, saekdong(hue + 0.5) * 1.25, rim * 0.50);
	float glint = pow(max(dot(reflect(-light_dir, normal), vec3(0.0, 0.0, 1.0)), 0.0), 28.0);
	body += vec3(glint * 0.62);

	// 맞은 순간: 구슬 자체가 흰 빛으로 부풀었다가(그림을 얹지 않는다) 테두리부터 부드럽게 옅어진다.
	// 투명한 띠로 구멍을 뚫지 않는다 — 밝은 몸 사이로 어두운 배경이 날카롭게 비친다(2026-10-05 실화면).
	float flash = burst > 0.0 ? 1.0 - smoothstep(0.0, 0.40, burst) : 0.0;
	body = mix(body, vec3(1.0, 0.98, 0.94), flash * 0.75);
	float unwind = burst > 0.0 ? 0.86 + 0.14 * sin(swirl * 3.0 + burst * 9.0) : 1.0;
	body *= unwind;
	float burst_fade = burst > 0.0 ? 1.0 - smoothstep(0.30, 0.95, burst) : 1.0;
	float rim_fade = burst > 0.0 ? 1.0 - smoothstep(0.50, 1.0, rn) * smoothstep(0.20, 0.85, burst) : 1.0;
	float body_alpha = (1.0 - smoothstep(0.94, 1.0, rn)) * 0.97 * burst_fade * rim_fade;

	float out_alpha = body_alpha + corona_alpha * (1.0 - body_alpha);
	vec3 out_rgb = (body * body_alpha + corona_color * corona_alpha * (1.0 - body_alpha)) / max(out_alpha, 0.0001);
	COLOR = vec4(clamp(out_rgb, 0.0, 1.0), out_alpha * opacity);
}
