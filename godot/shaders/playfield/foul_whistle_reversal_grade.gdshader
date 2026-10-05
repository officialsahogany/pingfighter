shader_type canvas_item;
render_mode unshaded;

// 반전결 발동 연출(2026-10-05) 화면 등급: 그 순간의 전장을 먹빛 수묵으로 가라앉힌다(멈춤·되감기 동안).
// 가운데를 축으로 아주 약하게 시계 반대로 감기고(되감기), 재시작 박자에 가운데부터 붓 자국 같은 가장자리로 색이 번져
// 돌아온다. 모든 위치·반경 유니폼은 프레임버퍼 픽셀이다(호스트가 캔버스 단위를 최종 변환으로 바꿔 넘긴다, GRT-046).
// 주홍 낙관·금빛 등 반전결 자신의 색은 이 등급 위에 그려져 수묵 속에서 홀로 색을 띤다.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 center_px = vec2(640.0, 360.0);
uniform float grade_amount = 0.0;
uniform float restore_radius_px = 0.0;
uniform float restore_feather_px = 96.0;
uniform float swirl = 0.0;
uniform float swirl_radius_px = 520.0;
uniform float vignette_radius_px = 900.0;
// 수묵 바탕의 어두운 끝: 반전결의 먹 붓 획(거의 검정)보다 늘 밝게 둬서 어두운 스테이지에서도 획이 선다.
uniform vec4 wash_dark : source_color = vec4(0.27, 0.26, 0.28, 1.0);
uniform vec4 paper_color : source_color = vec4(0.89, 0.86, 0.79, 1.0);
uniform float keep_color = 0.10;
uniform float grain = 0.05;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 frag_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 d = frag_px - center_px;
	float r = length(d);
	// 되감기 비틀림: 가운데일수록 크게, swirl_radius_px 밖은 0. 양수면 화면에서 시계 반대로 감겨 보인다.
	float fall = 1.0 - smoothstep(0.0, max(1.0, swirl_radius_px), r);
	float ang = swirl * fall * fall;
	float cs = cos(ang);
	float sn = sin(ang);
	vec2 sample_px = center_px + vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs);
	vec3 src = texture(screen_tex, clamp(sample_px * SCREEN_PIXEL_SIZE, vec2(0.0), vec2(1.0))).rgb;
	// 수묵 톤: 밝기를 옅은 먹 → 한지 사이로 옮기고(검은 획이 설 자리) 원래 색은 조금만 남긴다.
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	vec3 ink = mix(wash_dark.rgb, paper_color.rgb, smoothstep(0.0, 0.85, lum));
	ink = mix(ink, src, keep_color);
	float vignette = smoothstep(vignette_radius_px * 0.45, max(1.0, vignette_radius_px), r);
	ink *= 1.0 - 0.22 * vignette;
	ink *= 1.0 - grain + 2.0 * grain * hash12(floor(frag_px * 0.5));
	// 색이 돌아오는 파동: 가장자리가 붓 자국처럼 일렁인다(정수 배 각주파수라 각도 경계에서 끊기지 않는다).
	float theta = atan(d.y, d.x);
	float wobble = 0.5 * sin(theta * 5.0 + 1.3) + 0.3 * sin(theta * 9.0 - 0.7) + 0.2 * sin(theta * 14.0 + 2.1);
	float front = restore_radius_px * (1.0 + 0.07 * wobble);
	float restore = 1.0 - smoothstep(front - max(1.0, restore_feather_px), front, r);
	if (restore_radius_px <= 0.5) {
		restore = 0.0;
	}
	float amount = clamp(grade_amount, 0.0, 1.0) * (1.0 - restore);
	COLOR = vec4(mix(src, ink, amount), 1.0);
}
