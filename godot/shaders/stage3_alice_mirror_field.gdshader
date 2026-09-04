shader_type canvas_item;
render_mode blend_add, unshaded;

// 경화수월(鏡花水月) 수면-거울 장(場) 셰이더. 옥토선자 궁극기 배경 겹.
//
// 피드백22 CC 재설계(2026-09-04). 이전 세대는 blend_add(= dst + rgb * a)인데도
// 마지막 줄이 `COLOR = vec4(tone * alpha, alpha)` 여서 알파를 두 번 곱했고,
// 최대 alpha 가 0.09 였으므로 실화면 기여가 tone * 0.09^2 = tone * 0.008,
// 즉 2/255 로 사실상 보이지 않았다. 이번 세대는 rgb 를 프리멀티플라이하지 않고
// (dst + tone * alpha) 발광 예산을 알파 하나로만 잡는다.
//
// 정체성: 거울 축(UV.x = 0.5)에 대해 완전 좌우 대칭이다. 이 스킬은 플레이필드를
// X 로 뒤집으므로 장 자체가 "좌우가 서로의 반사"로 읽혀야 한다.
//
// 겹: (1) 접힌 수면 코스틱 그물 (2) 동심 잔물결 (3) 달빛 기둥
//     (4) 은선 이음매 + 진입 폭발 (5) 프리즘 분광 (6) 가장자리 비네트
//
// GRT-046: 화면공간 프래그먼트 클립은 캔버스 단위가 아니라 프레임버퍼 px 로 받는다.

uniform vec4 cyan_tone : source_color = vec4(0.28, 0.92, 1.0, 1.0);
uniform vec4 violet_tone : source_color = vec4(0.58, 0.24, 0.92, 1.0);
uniform vec4 moon_tone : source_color = vec4(0.82, 1.0, 0.94, 1.0);
uniform float effect_phase = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 2.5) = 1.0;
uniform float seam_gain : hint_range(0.0, 2.0) = 1.0;
uniform float entry_burst : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_ceiling : hint_range(0.02, 1.0) = 0.46;

uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;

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

	if (envelope <= 0.002) {
		discard;
	}

	float detail = max(0.25, detail_scale);
	// effect_phase 는 mirror_elapsed * 60(레거시 프레임). 초 축도 같이 쓴다.
	float frames = effect_phase;
	float seconds = effect_phase * 0.0166667;

	// 거울 축 접기: 좌우가 서로의 반사가 되도록 |x - 0.5| 로 UV 를 접는다.
	float sx = abs(UV.x - 0.5);
	vec2 folded = vec2(0.5 - sx, UV.y);
	vec2 centered = vec2(UV.x - 0.5, UV.y - 0.5) * vec2(1.0, 1.06);
	float radius = length(centered);

	// (1) 수면 코스틱 그물 — 접힌 UV 위 2옥타브 fbm.
	vec2 caustic_uv = folded * vec2(3.6, 2.4) * detail;
	float caustic = fbm(caustic_uv + vec2(seconds * 0.13, -seconds * 0.09));
	caustic += 0.55 * fbm(caustic_uv * 2.15 + vec2(-seconds * 0.11, seconds * 0.16));
	caustic = clamp(caustic * 0.62 + 0.5, 0.0, 1.0);
	// 지수를 낮춰 그물이 실제로 읽히게 한다(3.2 는 백열 뒤로 묻혔다).
	float caustic_net = pow(caustic, 2.0);

	// (2) 동심 잔물결 — 중앙에서 퍼지는 얇은 고리.
	float ripple_freq = mix(20.0, 32.0, detail);
	float ripple = sin(radius * ripple_freq - frames * 0.105);
	ripple = pow(max(ripple, 0.0), 5.0);
	float ripple_reach = 1.0 - smoothstep(0.04, 1.05, radius * 1.55);

	// (3) 달빛 기둥 — 이음매를 따라 아래로 흐르는 넓은 빛기둥(좌우 대칭).
	float column = exp(-pow(sx * 5.8, 2.0)) * smoothstep(-0.08, 0.58, UV.y);
	column *= 0.62 + 0.38 * sin(UV.y * 24.0 - frames * 0.13);

	// (4) 거울 이음매 — 거울 면이 갈라지는 축. 진입/해제에서 폭발한다.
	// 싸구려 선 금지: 1px 짜리 sx*86 코어는 ADD 에서 흰 줄로 포화해 화면을 가르는
	// 렌더 아티팩트로 읽혔다. 좁은 코어를 버리고 넓은 빛기둥 두 겹 + 세로 결로
	// 만든다(빛으로, 선으로가 아니라).
	float seam_core = exp(-pow(sx * 22.0, 2.0));
	float seam_halo = exp(-pow(sx * 6.5, 2.0));
	float seam_breath = 0.58 + 0.42 * sin(frames * 0.075);
	float seam_grain = 0.70 + 0.30 * sin(UV.y * 9.0 - frames * 0.055);
	float seam = (seam_core * 0.55 + seam_halo * 0.45) * seam_breath * seam_grain * seam_gain;
	seam += seam_halo * entry_burst * 1.15;

	// (5) 프리즘 분광 — 이음매 근처에서만 색이 갈라진다.
	float prism = (1.0 - smoothstep(0.0, 0.30, sx)) * (0.35 + 0.65 * entry_burst);
	vec3 split = vec3(
		sin(sx * 34.0 - frames * 0.06) * 0.5 + 0.5,
		sin(sx * 34.0 - frames * 0.06 + 2.094) * 0.5 + 0.5,
		sin(sx * 34.0 - frames * 0.06 + 4.189) * 0.5 + 0.5
	);

	// (6) 가장자리 비네트 — 필러 쪽으로 갈수록 장을 죽인다.
	// GLSL smoothstep 은 edge0 >= edge1 이면 정의되지 않는다. 역방향은 1.0 - 으로.
	float veil = 1.0 - smoothstep(0.10, 1.22, radius);

	vec3 water = mix(violet_tone.rgb, cyan_tone.rgb, caustic);
	vec3 tone = mix(water, moon_tone.rgb, clamp(column * 0.55 + seam * 0.85, 0.0, 1.0));
	tone = mix(tone, tone * (0.55 + split * 0.9), prism * 0.55);

	// 발광 예산 배분: 질감(코스틱·잔물결)이 다수, 이음매는 거들 뿐.
	// 이전 배분(seam 0.30)은 중앙이 포화해 나머지 겹을 전부 삼켰다.
	float glow = caustic_net * 0.42 + ripple * ripple_reach * 0.26 + column * 0.13;
	float alpha = (glow * veil + seam * 0.15) * envelope * intensity;
	alpha = clamp(alpha, 0.0, alpha_ceiling) * clip_fade;

	// 프리멀티플라이 금지: blend_add 가 rgb 에 alpha 를 한 번 곱한다.
	COLOR = vec4(tone, alpha);
}
