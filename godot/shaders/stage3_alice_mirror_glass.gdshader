shader_type canvas_item;
render_mode blend_add, unshaded;

// 경화수월 거울-유리 조각(ADD) 셰이더. 절차 베이크 조각(달 원반 / 코스틱 베일)에
// 물 굴절 UV 뒤틀림, 은도금 쓸림 띠, 프리즘 분광, 숨 알파를 입힌다.
//
// 피드백22 CC(2026-09-04). 같은 셰이더를 유니폼만 바꿔 세 스프라이트가 공유한다.
//   - 수면 판(pane): 넓고 흐린 코스틱 베일, 낮은 intensity, 느린 sweep
//   - 참달(true moon): 밝은 코어, sweep 강함
//   - 허달(false moon): 같은 조각을 낮은 intensity + 높은 prism 으로 (허상)
//
// GRT-047: ADD 는 어두운 조각에 더할 빛이 없다. 이 셰이더가 받는 조각은 전부
// 가운데가 찬 밝은 RGB 로 굽는다.
// 프리멀티플라이 금지 — blend_add 가 rgb 에 alpha 를 한 번 곱한다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float distort_strength : hint_range(0.0, 0.14) = 0.035;
uniform float sweep_speed = 0.62;
uniform float sweep_width : hint_range(0.02, 0.9) = 0.22;
uniform float sweep_gain : hint_range(0.0, 2.0) = 0.75;
uniform float prism : hint_range(0.0, 1.0) = 0.25;
uniform float breath_amp : hint_range(0.0, 0.6) = 0.14;
uniform float breath_speed = 1.7;
uniform float alpha_ceiling : hint_range(0.02, 1.0) = 0.85;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(0.78, 1.0, 0.94, 1.0);
uniform vec4 edge_color : source_color = vec4(0.30, 0.74, 0.96, 1.0);

uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;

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
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (screen_clip_enabled && (
		screen_px.x < screen_clip_min_px.x
		|| screen_px.y < screen_clip_min_px.y
		|| screen_px.x >= screen_clip_max_px.x
		|| screen_px.y >= screen_clip_max_px.y
	)) {
		discard;
	}
	float clip_fade = 1.0;
	if (screen_clip_enabled && screen_clip_feather_px > 0.5) {
		vec2 lo = screen_px - screen_clip_min_px;
		vec2 hi = screen_clip_max_px - screen_px;
		float edge = min(min(lo.x, lo.y), min(hi.x, hi.y));
		float e = clamp(edge / screen_clip_feather_px, 0.0, 1.0);
		clip_fade = e * e * (3.0 - 2.0 * e);
	}

	float detail = max(0.25, detail_scale);
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);

	// 물 굴절 — 조각 UV 를 fbm 으로 흔든다.
	vec2 warp = vec2(
		fbm(UV * 3.6 * detail + vec2(elapsed * 0.31, -elapsed * 0.22)),
		fbm(UV * 3.6 * detail + vec2(-elapsed * 0.26, elapsed * 0.35))
	);
	vec2 duv = clamp(UV + warp * distort_strength, vec2(0.0), vec2(1.0));

	// 프리즘 분광 — 채널별로 굴절량을 살짝 다르게 준다(허상 읽기).
	vec2 split = centered * prism * 0.045;
	float pr = texture(TEXTURE, clamp(duv + split, vec2(0.0), vec2(1.0))).r;
	vec4 piece = texture(TEXTURE, duv);
	float pb = texture(TEXTURE, clamp(duv - split, vec2(0.0), vec2(1.0))).b;
	vec3 sampled = vec3(pr, piece.g, pb);
	// 밝기는 RGB 만으로 잡는다. 여기에 piece.a 를 곱하면 아래 alpha 에서 한 번 더
	// 곱해져 알파가 제곱이 되고(= 헤일로가 0.16 배로 사라진다) 프리멀티플라이와
	// 같은 실수를 반복하게 된다.
	float bright = max(sampled.r, max(sampled.g, sampled.b));

	// 흰 코어로 가는 문턱을 높인다. 0.56 에서 흰색을 섞으면 밝게 구운 조각이
	// 통째로 백열해 옥빛/얼룩이 전부 씻겨나간다(달이 흰 공이 되던 원인).
	vec3 col = mix(edge_color.rgb, hot_color.rgb, smoothstep(0.06, 0.62, bright));
	col = mix(col, core_color.rgb, smoothstep(0.86, 1.0, bright));

	// 은도금 쓸림 — 조각을 가로지르는 밝은 띠.
	float sweep_phase = fract(elapsed * sweep_speed);
	float sweep_axis = (UV.x + UV.y) * 0.5;
	// pow(음수, 2.0) 은 GLSL 에서 정의되지 않는다. 제곱은 곱으로 쓴다.
	float sweep_offset = (sweep_axis - sweep_phase) / max(0.02, sweep_width);
	float sweep = exp(-(sweep_offset * sweep_offset));
	col *= 1.0 + sweep * sweep_gain;

	float breath = 1.0 - breath_amp + breath_amp * sin(elapsed * breath_speed);
	// GLSL smoothstep 은 edge0 >= edge1 이면 정의되지 않는다. 역방향은 1.0 - 으로.
	float rim = 1.0 - smoothstep(0.30, 0.52, dist);
	float alpha = piece.a * bright * envelope * intensity * breath * rim;
	alpha = clamp(alpha, 0.0, alpha_ceiling) * clip_fade * v_modulate.a;

	COLOR = vec4(col * v_modulate.rgb, alpha);
}
