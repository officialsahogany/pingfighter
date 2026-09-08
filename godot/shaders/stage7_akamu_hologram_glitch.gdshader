shader_type canvas_item;
render_mode blend_mix, unshaded;

// Stage 7 아카무 고스트 "몸통" 셰이더 (blend_mix).
//
// 배치 V3 분리 근거 — 두 셰이더는 채널이 아니라 **합성 역할**로 갈린다.
//   * 이 파일: 보스 아틀라스 프레임을 읽어 가리는(occluding) 반투명 몸통을
//     만든다. 홀로그램 허수아비, 탈출 잔상, 초고속 환영, 분신이 전부 같은
//     "보스 프레임을 글리치로 재현한 몸"이라 한 파이프라인으로 충분하다.
//     채널 차이는 전부 uniform 값(팔레트/글리치 세기/스캔 밀도/절단선)이며
//     분기 uniform 이 없다 — 그래서 PSO 도 하나다.
//   * stage7_akamu_afterimage.gdshader: blend_add 로 빛만 더한다. 몸통이
//     아니라 잔상 스트리크, 접지 발광, 붕괴 섬광 같은 가산 광원 담당.
// 하나로 합치지 않은 이유는 `render_mode` 가 셰이더 단위 상수라서다. 몸통은
// blend_mix, 빛은 blend_add 여야 하고 이건 uniform 으로 바꿀 수 없다.
//
// 규율
//   * 절차 닫힌 둘레 스트로크 금지. 테두리는 스프라이트 알파 기울기에서
//     뽑은 채움 림 발광이다(선이 아니라 빛).
//   * 시간축 난수는 전부 `seed` + `elapsed` 에서 뽑는다. 셰이크 위치를
//     시드로 쓰면 화면이 흔들릴 때 글리치가 같이 튄다.
//   * 아틀라스 셀 밖 샘플링 금지. 찢김/색분리 오프셋은 region 로컬 좌표에서
//     범위를 벗어나면 알파 0 이다. 안 그러면 옆 프레임이 새어 나온다.

// 스프라이트 region 을 정규화 텍스처 UV 로 받은 값. Sprite2D 가
// region_enabled 일 때 UV 는 아틀라스 전역 좌표라서 로컬로 되돌려야 한다.
uniform vec2 region_uv_min = vec2(0.0, 0.0);
uniform vec2 region_uv_size = vec2(1.0, 1.0);

uniform float elapsed = 0.0;
// 안정 원점 시드. 개체 id 등 프레임 간 변하지 않는 값에서 만든다.
uniform float seed = 0.0;
uniform float alpha_scale = 1.0;

// 0 이면 전부 보이고, 1 이면 전부 사라진다. 로컬 y 가 이 값보다 위(작음)면
// 증발한 영역이다. 분신 등장(아래에서 위로 차오름)과 홀로그램/분신 소멸
// (위에서 아래로 증발)이 같은 절단선 하나로 표현된다.
uniform float cut_low : hint_range(0.0, 1.0) = 0.0;
// 절단선 위의 뜨거운 경계 밴드 두께(로컬 단위).
uniform float cut_edge_width : hint_range(0.0, 0.5) = 0.05;

uniform float glitch : hint_range(0.0, 1.0) = 0.5;
uniform float tear_bands = 18.0;
// 로컬 단위 색분리 폭.
uniform float chroma_local : hint_range(0.0, 0.25) = 0.012;
uniform float scan_density = 26.0;
uniform float scan_speed = 0.9;
uniform float scan_depth : hint_range(0.0, 1.0) = 0.45;
// 아래로 흐르는 밝은 주사 띠의 세기.
uniform float sweep_gain : hint_range(0.0, 3.0) = 0.9;
uniform float sweep_speed = 0.55;
uniform float noise_depth : hint_range(0.0, 1.0) = 0.18;
uniform float flicker : hint_range(0.0, 1.0) = 0.0;
uniform float rim_gain : hint_range(0.0, 4.0) = 1.1;
// 원본 색을 얼마나 남길지. 0 이면 순수 틴트 실루엣, 1 이면 원본 색 유지.
uniform float source_color_mix : hint_range(0.0, 1.0) = 0.0;

uniform vec3 tint : source_color = vec3(0.62, 0.90, 1.0);
uniform vec3 hot_color : source_color = vec3(0.80, 0.98, 1.0);

varying vec4 v_modulate;

float hash11(float x) {
	return fract(sin(x * 127.1) * 43758.5453123);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

// region 안에서만 샘플한다. 밖이면 완전 투명 — 아틀라스 이웃 셀 누출 차단.
#define sample_local(luv) (((luv).x < 0.0 || (luv).x > 1.0 || (luv).y < 0.0 || (luv).y > 1.0) ? vec4(0.0) : texture(TEXTURE, region_uv_min + (luv) * region_uv_size))

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 local = (UV - region_uv_min) / max(region_uv_size, vec2(0.000001));

	// 1겹: 수평 슬라이스 찢김. 밴드별 해시로 일부 밴드만 어긋난다.
	float band = floor(local.y * max(tear_bands, 1.0));
	float band_rand = hash21(vec2(band, seed + floor(elapsed * 14.0)));
	float tear_gate = step(1.0 - glitch * 0.55, band_rand);
	float tear = (band_rand * 2.0 - 1.0) * glitch * 0.085 * tear_gate;
	vec2 body_uv = vec2(local.x + tear, local.y);

	// 2겹: 색분리. r 과 b 를 반대로 밀어 실루엣 가장자리에 프린지를 남긴다.
	float split = chroma_local * (0.35 + glitch);
	vec4 c_mid = sample_local(body_uv);
	float a_r = sample_local(body_uv + vec2(split, 0.0)).a;
	float a_b = sample_local(body_uv - vec2(split, 0.0)).a;

	float base_a = c_mid.a;
	if (base_a <= 0.0005 && a_r <= 0.0005 && a_b <= 0.0005) {
		discard;
	}

	float lum = dot(c_mid.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(tint * (0.42 + lum * 0.92), c_mid.rgb, source_color_mix);
	col += vec3(max(a_r - base_a, 0.0), 0.0, max(a_b - base_a, 0.0)) * (0.55 + glitch * 0.8);

	// 3겹: 알파 기울기 림 발광. 채움 광량이고 스트로크가 아니다.
	float e = 0.008;
	float rim_sum =
		sample_local(body_uv + vec2(-e, 0.0)).a
		+ sample_local(body_uv + vec2(e, 0.0)).a
		+ sample_local(body_uv + vec2(0.0, -e)).a
		+ sample_local(body_uv + vec2(0.0, e)).a;
	float rim = clamp(base_a * 4.0 - rim_sum, 0.0, 1.0);
	col += hot_color * rim * rim_gain * (0.75 + 0.35 * sin(elapsed * 6.0 + seed * 3.1));

	// 4겹: 채움 스캔 밴드. 얇은 선이 아니라 밝기 변조다.
	float scan = 0.5 + 0.5 * sin((local.y * scan_density - elapsed * scan_speed * 6.0) * 6.2831853);
	float scan_mask = 1.0 - scan_depth * (1.0 - scan);
	col *= mix(1.0, 0.72 + 0.55 * scan, scan_depth);

	// 5겹: 아래로 훑고 지나가는 밝은 주사 띠.
	float sweep_y = fract(elapsed * sweep_speed + seed * 0.37);
	float sweep = smoothstep(0.11, 0.0, abs(local.y - sweep_y));
	col += hot_color * sweep * sweep_gain;

	// 6겹: 간섭 노이즈 + 플리커.
	float n = hash21(floor(vec2(local.x * 90.0, local.y * 150.0)) + floor(elapsed * 22.0) + seed);
	float alpha = base_a * scan_mask * (1.0 - noise_depth + noise_depth * n);
	float flick = step(flicker * 0.30, hash11(floor(elapsed * 28.0) + seed * 7.3));
	alpha *= mix(1.0 - flicker * 0.75, 1.0, flick);
	alpha += sweep * base_a * 0.28;

	// 7겹: 증발 절단선 + 뜨거운 경계 밴드.
	float alive = step(cut_low, local.y);
	float cut_edge = smoothstep(cut_edge_width, 0.0, abs(local.y - cut_low)) * step(0.0005, cut_low);
	col += hot_color * cut_edge * 1.7;
	alpha = alpha * alive + cut_edge * base_a * 0.85;

	alpha = clamp(alpha * alpha_scale, 0.0, 1.0);
	if (alpha <= 0.002) {
		discard;
	}
	COLOR = vec4(col * v_modulate.rgb, alpha * v_modulate.a);
}
