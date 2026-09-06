shader_type canvas_item;
render_mode blend_mix;

// 필러 HUD 구슬 내부 액체 (활주 토큰 / 보스 활주 / 기력 게이지 공용).
//
// 피드백23-E1. 기존 경로는 프레임마다 정점색 `draw_polygon` 1회 + 표면
// `draw_polyline` 2 + 파도 띠 2 + 버블 원 ≤2 를 CPU 로 그렸고, 실제 화면에
// 나가는 fast LOD 는 13샘플 표면 + 24각 호로 더 거칠었다. 이 셰이더는 그
// 전부를 쿼드 1장 1패스로 대체하고, 대신 CPU 로는 낼 수 없던 깊이
// 그라디언트 / 메니스커스 곡면 / 내벽 프레넬 림 / 상승 기포를 얹는다.
//
// 좌표: UV -> 중심 원점 [-1,1] 의 `p`. `window_radius_norm` 이 액체 원판의
// 반경(쿼드 반폭 기준)이고, 그 안에서 다시 정규화한 `q` 가 단위 원판이다.
// 소켓 실측값은 GDScript 쪽 상수가 소유하고 여기로는 정규화되어 들어온다.
//
// 시간은 전부 `elapsed`(프레젠테이션 벽시계)와 상수 해시에서만 나온다.
// 게임플레이 RNG 를 건드리지 않는다.
//
// GRT-065: 여기는 blend_mix 다. RGB 를 alpha 로 미리 곱하지 않고 스트레이트
// 알파로 내보낸다. 림 발광도 ADD 패스가 아니라 이 MIX 결과의 RGB 에 더한다.

uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float elapsed = 0.0;
// 액체 원판 반경 / 쿼드 반폭. 소켓 실측 상수에서 파생된다.
uniform float window_radius_norm : hint_range(0.05, 1.0) = 0.9;
uniform vec4 top_color : source_color = vec4(0.98, 0.46, 0.36, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.42, 0.10, 0.12, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.70, 1.0);
// 단위 원판 기준 파고. CPU 경로의 `max(3.5, radius * 0.10)` 와 같은 비율.
uniform float wave_amp_norm : hint_range(0.0, 0.5) = 0.10;
// LOD 축소 손잡이. 1 = full, 0.5 근처 = fast LOD, 0 = 정적 HUD LOD.
// 0 에서도 깊이 그라디언트와 메니스커스는 남는다 (파도 / 띠 / 기포만 빠짐).
uniform float detail_scale : hint_range(0.0, 1.0) = 1.0;
uniform float bubble_count : hint_range(0.0, 6.0) = 4.0;
// 토큰 소비 출렁임. GDScript 호스트가 0.4초 동안 1 -> 0 으로 감쇠시킨다.
uniform float slosh_amount : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_tilt : hint_range(0.0, 0.6) = 0.22;
uniform float rim_gain : hint_range(0.0, 2.0) = 1.0;
// 한 픽셀이 단위 원판 좌표로 몇인지. 알리아싱 폭을 해상도와 무관하게 잡는다.
uniform float pixel_norm : hint_range(0.0005, 0.2) = 0.01;

float hash11(float v) {
	return fract(sin(v * 78.233) * 43758.5453);
}

// 표면 높이(단위 원판 y, 아래가 +). 물결 3겹 + 벽 근처 감쇠 + 메니스커스
// 곡면 + 출렁임 기울기. CPU 경로의 파수/속도 비율을 그대로 옮겼다.
// `gate` 는 수면 자체가 존재하는 정도다. 가득 찬 구슬에는 수면이 없다 —
// CPU 경로도 fill >= 0.999 에서 파형 없는 원판(_draw_stable_full_liquid)을 그린다.
// 게이트 없이 파형을 남기면 원판 꼭대기에 배경이 비치는 초승달 틈이 생긴다
// (실캡처의 기력 구슬 fill 1.0 에서 확인).
float surface_height(float x, float base_y, float amp, float t, float detail, float slosh, float gate) {
	float edge = clamp(1.0 - pow(abs(x), 2.2), 0.0, 1.0);
	float primary = sin(x * 3.10 + t * 2.55) * amp;
	float secondary = sin(x * 1.70 - t * 1.85 + 0.7) * amp * 0.34;
	float ripple = sin(x * 5.40 + t * 2.20 + 1.3) * amp * 0.08;
	float drift = sin(t * 2.30) * amp * 0.5;
	float wave = (primary + secondary + ripple + drift) * edge * detail;
	// 출렁임: 수면 전체가 한쪽으로 기울며 빠르게 감쇠하는 성분.
	float slosh_wave = (x * slosh_tilt + sin(x * 2.4 - t * 9.0) * 0.05) * slosh * edge;
	// 메니스커스: 벽에 붙는 쪽이 위로 말려 올라간다(y 는 아래가 +).
	float meniscus = -0.055 * pow(abs(x), 3.0);
	return base_y + (wave + slosh_wave + meniscus) * gate;
}

void fragment() {
	vec4 src = COLOR;
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radius_norm = max(0.05, window_radius_norm);
	float r = length(p);
	float aa = max(0.0005, pixel_norm);

	// 쿼드는 소켓보다 크다. 원판 밖은 즉시 버린다.
	if (r > radius_norm + aa * 3.0 || fill_ratio <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 q = p / radius_norm;
		float qr = length(q);
		float detail = clamp(detail_scale, 0.0, 1.0);
		float t = elapsed;

		float disc = 1.0 - smoothstep(1.0 - aa * 2.0, 1.0, qr);

		float base_y = 1.0 - 2.0 * clamp(fill_ratio, 0.0, 1.0);
		float amp = wave_amp_norm;
		float slosh = clamp(slosh_amount, 0.0, 1.0);
		// 가득 찬 / 텅 빈 양 끝에서 수면 굴곡을 걷어 원판 경계와 정확히 만나게 한다.
		float surface_gate = smoothstep(0.0, 0.04, fill_ratio)
			* (1.0 - smoothstep(0.94, 1.0, fill_ratio));
		float surface_y = surface_height(q.x, base_y, amp, t, detail, slosh, surface_gate);

		// 수면 아래만 액체. 가득 찼을 때는 수면 계산이 원판 위로 나가 버리게
		// 두지 않고 상단 호에 붙인다.
		float body = smoothstep(surface_y - aa * 2.0, surface_y + aa * 2.0, q.y);
		float alpha = body * disc;

		// (a) 깊이 그라디언트.
		// 팔레트 정체성은 구슬 기준 세로 그라디언트가 갖는다(CPU 경로와 동일).
		// 수면 기준으로만 잡으면 반만 찬 구슬이 통째로 top_color 로 떠서
		// 붉은 옻 / 옥 청록 같은 구슬별 색이 날아간다.
		float span = max(0.15, 1.0 - surface_y);
		float surf_depth = clamp((q.y - surface_y) / span, 0.0, 1.0);
		float orb_depth = clamp((q.y + 1.0) * 0.5, 0.0, 1.0);
		vec3 col = mix(top_color.rgb, bottom_color.rgb, pow(orb_depth, 0.85));
		// 수면 근처만 절제해서 밝힌다.
		col = mix(col, top_color.rgb, (1.0 - surf_depth) * 0.18);
		// 바닥 중앙에 아주 옅은 투과광을 남겨 평평한 단색을 피한다.
		col += top_color.rgb * 0.08 * (1.0 - orb_depth) * (1.0 - clamp(qr, 0.0, 1.0));

		// (b) 메니스커스 곡면 + 표면 하이라이트 띠. LOD 와 무관하게 유지한다.
		// GLSL `pow(x, y)` 는 x < 0 에서 정의되지 않는다. 아래 가우시안들은 전부
		// 부호 있는 거리를 제곱하므로 곱셈으로 제곱한다.
		float below = q.y - surface_y;
		float meniscus_t = below / 0.085;
		float meniscus_band = exp(-(meniscus_t * meniscus_t));
		col += glow_color.rgb * meniscus_band * 0.12 * surface_gate;
		float surface_t = below / max(aa * 2.0, 0.018);
		float surface_line = exp(-(surface_t * surface_t));
		col += glow_color.rgb * surface_line * 0.38 * surface_gate;

		// (c) 느린 2겹 파도 띠 (내부 흐름). fast LOD 에서 절반, 정적 LOD 에서 0.
		if (detail > 0.01) {
			for (int i = 0; i < 2; i++) {
				float fi = float(i);
				float k = 0.28 + fi * 0.28;
				float band_y = surface_y + k * span
					+ sin(q.x * 2.2 + t * (2.6 + fi * 0.8) + fi) * amp * 0.9;
				float band_t = (q.y - band_y) / 0.050;
				float band = exp(-(band_t * band_t));
				col += glow_color.rgb * band * 0.060 * detail;
			}
		}

		// (d) 상승 기포. 수면 아래에서 태어나 수면에 닿으며 사라진다.
		if (detail > 0.35) {
			for (int i = 0; i < 6; i++) {
				float fi = float(i);
				if (fi >= bubble_count) {
					break;
				}
				float speed = 0.20 + 0.12 * hash11(fi * 3.7 + 1.0);
				float cyc = fract(t * speed + hash11(fi * 7.1 + 2.0));
				float bx = (hash11(fi * 11.3 + 3.0) * 2.0 - 1.0) * 0.60;
				bx += sin(t * 0.9 + fi * 2.1) * 0.05;
				float by = mix(0.94, surface_y + 0.05, cyc);
				if (by <= surface_y) {
					continue;
				}
				float br = (0.020 + 0.016 * hash11(fi * 5.3 + 4.0)) * (0.55 + 0.45 * cyc);
				float d = length(q - vec2(bx, by));
				// smoothstep 은 edge0 >= edge1 에서 정의되지 않는다. 뒤집어 쓴다.
				float bub = 1.0 - smoothstep(br * 0.35, br, d);
				float life = sin(cyc * 3.14159265);
				col += glow_color.rgb * bub * life * 0.40 * detail;
				// 기포 위쪽의 작은 반사점.
				float d2 = length(q - vec2(bx - br * 0.30, by - br * 0.35));
				col += vec3(1.0) * (1.0 - smoothstep(0.0, br * 0.45, d2)) * life * 0.28 * detail;
			}
		}

		// (e) 내벽 프레넬 림. 유리 안쪽에서 액체가 벽을 타고 밝아지는 성분.
		// blend_mix 라 RGB 를 alpha 로 미리 곱하지 않는다 (GRT-065).
		float fresnel = pow(clamp(qr, 0.0, 1.0), 6.0);
		col += glow_color.rgb * fresnel * 0.16 * rim_gain;
		// 벽 바로 안쪽의 얇은 그림자 선 — 액체가 유리에 닿는 경계를 만든다.
		float contact_t = (qr - 0.965) / 0.030;
		float contact = exp(-(contact_t * contact_t));
		col *= 1.0 - contact * 0.28;

		COLOR = vec4(col, alpha * src.a);
	}
}
