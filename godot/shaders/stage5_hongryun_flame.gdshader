// 홍련(紅龍) 전용 화염 셰이더.
//
// 이 셰이더가 따로 있는 이유. stage5 홍련폭염 3단계는 오랫동안 신화 아이템용
// `mythic_writhe` / WritheEmber 계열을 빌려 썼다. 그 계열은 "꿈틀거리는 균열"이
// 정체성이라 위로 올라가는 대류가 없고, 화심과 외염의 색온도가 갈리지 않고,
// 실루엣이 원형 그대로 남고, 잔불이 없다. 화염 보스에는 넷 다 필요하다.
//
// 겹이 아니라 픽셀 안에서 네 가지를 만든다.
//   1. 상승 대류    — UV 를 위로 흘리는 fbm 워프. radial_flow 로 응축/질주/폭발.
//   2. 색온도 분리  — 연료량(heat) 을 외염 → 중염 → 화심 램프로 사상.
//   3. 혀 끝        — 각방향 노이즈가 외곽 밴드만 깎아 실루엣을 들쭉날쭉하게.
//   4. 잔불         — 위로 흐르는 셀 노이즈 스파클. 선이 아니라 빛점이다.
//
// GRT-065. `blend_add` 는 이미 SRC_ALPHA 로 곱해 더한다. 여기서 rgb 에 alpha 를
// 한 번 더 곱하면 발광이 alpha^2 로 죽는다. 최종 rgb 는 alpha 와 곱하지 않는다.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;

uniform float elapsed = 0.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.0;

// 상승 대류. rise_speed 는 위로 흐르는 속도, radial_flow 는 흐름의 방사 성분.
// 음수 = 안으로 빨려드는 응축(charge), 0 부근 = 흘러가는 질주(trail),
// 양수 = 밖으로 터지는 폭발(burst).
uniform float rise_speed : hint_range(0.0, 4.0) = 1.0;
uniform float radial_flow : hint_range(-2.0, 2.0) = 0.0;
uniform float turbulence : hint_range(0.0, 0.35) = 0.10;
uniform float turbulence_scale : hint_range(1.0, 14.0) = 4.2;

// 불규칙한 혀 끝. 외곽 밴드에서만 연료를 깎아 원형 실루엣을 무너뜨린다.
uniform float tongue_scale : hint_range(1.0, 28.0) = 9.0;
uniform float tongue_depth : hint_range(0.0, 0.9) = 0.30;
uniform float tongue_sharpness : hint_range(0.3, 6.0) = 1.9;
uniform float tongue_speed : hint_range(0.0, 8.0) = 1.6;
uniform float tongue_band_start : hint_range(0.0, 0.5) = 0.12;
uniform float tongue_band_end : hint_range(0.0, 0.7) = 0.46;

// 화심 / 중염 / 외염 색온도 분리.
uniform vec4 core_color : source_color = vec4(1.00, 0.96, 0.82, 1.0);
uniform vec4 mid_color : source_color = vec4(1.00, 0.58, 0.14, 1.0);
uniform vec4 outer_color : source_color = vec4(0.86, 0.12, 0.05, 1.0);
uniform float core_bias : hint_range(0.05, 0.95) = 0.58;
uniform float core_gain : hint_range(0.2, 3.0) = 1.15;
// 외염 알파 감마. 1.0 이면 선형이라 바깥 붉은 띠가 투명해져 사라진다.
// 낮출수록 외염이 살아나고 불의 몸집이 커진다.
uniform float outer_alpha_gamma : hint_range(0.3, 1.5) = 0.62;
// 간극 채움. 용린 고리 굽기는 성긴 다이아몬드 격자라 비늘 사이가 그대로
// 비어 낱개 점으로 읽힌다. 동심 파동으로 그 사이를 빛으로 메운다.
// 선을 그어 메우지 않는다.
uniform float fill_gain : hint_range(0.0, 2.0) = 0.35;
uniform float fill_frequency : hint_range(4.0, 48.0) = 22.0;

// 잔불. 위로 떠오르는 스파클 셀.
uniform vec4 ember_color : source_color = vec4(1.00, 0.74, 0.28, 1.0);
uniform float ember_density : hint_range(0.0, 1.0) = 0.40;
uniform float ember_rise : hint_range(0.0, 6.0) = 1.4;
uniform float ember_scale : hint_range(4.0, 40.0) = 17.0;
uniform float ember_gain : hint_range(0.0, 3.0) = 1.0;

uniform float flicker_speed : hint_range(0.0, 30.0) = 7.0;
uniform float flicker_depth : hint_range(0.0, 1.0) = 0.32;
uniform float breath_amp : hint_range(0.0, 0.6) = 0.16;
uniform float breath_speed : hint_range(0.0, 8.0) = 2.0;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.7))) * 24634.6345);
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
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (screen_clip_enabled && (any(lessThan(screen_px, screen_clip_min_px))
			|| any(greaterThanEqual(screen_px, screen_clip_max_px)))) {
		discard;
	}
	vec2 uv = UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);
	vec2 radial = vec2(0.0, -1.0);
	if (dist > 0.0015) {
		radial = center / dist;
	}
	float angle = atan(center.y, center.x);

	// 1. 상승 대류. 화염은 위로 오른다. 방사 성분이 단계 성격(응축/질주/폭발)을
	//    가른다. 워프 자체가 흐름이므로 여기서 선을 그리지 않는다.
	vec2 convect = vec2(0.0, -1.0) * rise_speed + radial * radial_flow;
	vec2 flow_uv = uv * turbulence_scale + convect * elapsed * 0.30;
	vec2 warp = vec2(fbm(flow_uv), fbm(flow_uv + vec2(5.21, 1.37)));
	vec2 duv = clamp(uv + warp * turbulence, vec2(0.0), vec2(1.0));

	vec4 fuel_sample = texture(TEXTURE, duv);
	// 연료 텍스처는 r 을 1.0 으로 고정하고 g/b 로 "화염 깊이"를 싣는다.
	// max() 를 쓰면 r 이 항상 이겨서 깊이 신호가 통째로 사라진다.
	float fuel_lum = dot(fuel_sample.rgb, vec3(0.30, 0.45, 0.25));
	float fuel = fuel_sample.a * (0.35 + 0.65 * fuel_lum);

	// 3. 혀 끝. 각방향 노이즈로 바깥 밴드만 깎는다. 화심은 건드리지 않아야
	//    "심지는 단단하고 끝만 흔들린다"로 읽힌다.
	float tongue_raw = vnoise(vec2(
		angle * tongue_scale + elapsed * tongue_speed,
		dist * 3.4 + elapsed * tongue_speed * 0.45
	)) * 0.5 + 0.5;
	float tongue = pow(clamp(tongue_raw, 0.0, 1.0), tongue_sharpness);
	float outer_band = smoothstep(tongue_band_start, tongue_band_end, dist);
	float heat = fuel * mix(1.0, tongue, clamp(tongue_depth * outer_band, 0.0, 1.0));

	// 저주파 흔들림. 섹터별로 다른 위상이라 통짜로 깜빡이지 않는다.
	float flick = vnoise(vec2(elapsed * flicker_speed, angle * 2.4)) * 0.5 + 0.5;
	heat *= 1.0 - flicker_depth + flicker_depth * flick;

	// 2. 색온도 분리. 연료가 얕은 곳은 외염(적), 중간은 중염(주황),
	//    깊은 곳은 화심(백금).
	float temp = clamp(heat * core_gain, 0.0, 1.0);
	vec3 col = mix(outer_color.rgb, mid_color.rgb, smoothstep(0.0, core_bias, temp));
	col = mix(col, core_color.rgb, smoothstep(core_bias, 1.0, temp));

	// 4. 잔불. 셀 격자가 위로 흐르고 셀마다 하나의 빛점만 산다.
	//
	// 격자를 화면 축에 그대로 두면 정사각 점 배열이 눈에 보인다(1차 실창
	// 캡처에서 마름모 점이 줄맞춰 깔렸다). 셀 좌표를 무리수 각도로 돌리고
	// 지터를 셀 반폭 가까이 키워 축 정렬을 깬다. 그리고 fuel 이 아니라
	// heat 으로 게이팅해서 혀 끝 바깥에는 잔불이 살지 않게 한다.
	float ember_rot = 0.5535;
	mat2 ember_skew = mat2(
		vec2(cos(ember_rot), -sin(ember_rot)),
		vec2(sin(ember_rot), cos(ember_rot))
	);
	vec2 ember_uv = (ember_skew * vec2(uv.x, uv.y + elapsed * ember_rise * 0.16)) * ember_scale;
	vec2 ember_cell = floor(ember_uv);
	vec2 ember_local = fract(ember_uv) - vec2(0.5);
	vec2 ember_jitter = hash22(ember_cell) * 0.46;
	float spark = 1.0 - smoothstep(0.02, 0.15, length(ember_local - ember_jitter));
	float alive = step(1.0 - ember_density, hash21(ember_cell));
	float ember_twinkle = 0.55 + 0.45 * sin(elapsed * 6.0 + hash21(ember_cell + vec2(7.0)) * 6.2831);
	float ember = spark * alive * ember_twinkle * heat;
	col += ember_color.rgb * ember * ember_gain;

	// 간극 채움. 성긴 굽기의 빈 곳을 동심 파동 빛으로 메운다.
	//
	// 게이트를 원본 alpha 로 잡으면 안 된다. 메워야 할 간극이 바로 alpha 0
	// 인 곳이라, 채움이 정확히 필요한 자리에서만 꺼진다(5차 캡처까지 비늘
	// 점이 남은 원인). 넓은 반경 4탭으로 흐리게 떠서 "비늘이 깔린 띠" 전체를
	// 게이트로 쓴다. 실루엣 바깥은 흐린 값도 0 이라 빛이 새지 않는다.
	float blur_r = 0.035;
	float fuel_blur = (
		texture(TEXTURE, clamp(duv + vec2(blur_r, 0.0), vec2(0.0), vec2(1.0))).a
		+ texture(TEXTURE, clamp(duv - vec2(blur_r, 0.0), vec2(0.0), vec2(1.0))).a
		+ texture(TEXTURE, clamp(duv + vec2(0.0, blur_r), vec2(0.0), vec2(1.0))).a
		+ texture(TEXTURE, clamp(duv - vec2(0.0, blur_r), vec2(0.0), vec2(1.0))).a
	) * 0.25;
	float fill_wave = sin(dist * fill_frequency - elapsed * (rise_speed + 0.5) * 4.0) * 0.5 + 0.5;
	fill_wave = pow(fill_wave, 3.0);
	float fill = fill_wave * max(fuel, fuel_blur) * fill_gain;
	col += mix(mid_color.rgb, core_color.rgb, temp) * fill;

	float breath = 1.0 - breath_amp + breath_amp * sin(elapsed * breath_speed);
	// 외염이 보이려면 낮은 heat 영역의 알파를 감마로 들어올려야 한다. 선형
	// 알파를 쓰면 바깥쪽이 "어두운 빨강 x 낮은 알파" 가 되어 통째로 사라지고
	// 화심만 남는다(1차 캡처에서 불이 아니라 별로 읽힌 원인).
	float body_alpha = pow(clamp(heat, 0.0, 1.0), outer_alpha_gamma);
	float alpha = clamp(body_alpha + ember * 0.55 + fill * 0.70, 0.0, 1.0) * breath;

	// rgb 는 alpha 와 곱하지 않는다(GRT-065). 호스트의 modulate 가 봉투다.
	COLOR = vec4(col * intensity * COLOR.rgb, alpha * COLOR.a);
}
