shader_type canvas_item;
render_mode blend_add, unshaded;

// 포웅귀(teddy_bear) 스킬 FX 발광(ADD) 셰이더 — "정령광(spirit glow)".
// 밝은 코어를 가진 절차 텍스처(정령 불꽃·매듭 고리·심장 코어·소프트 글로우)에
// fbm UV 뒤틀림·바깥으로 흐르는 펄스·섹터 깜빡임·숨 알파를 입힌다. 색은 텍스처
// 밝기 램프(edge -> hot -> core)로 결정되므로 같은 조각을 유니폼만 바꿔 네 스킬이
// 공유한다(민트 귀화 / 진홍-금 매듭 / 장미 심광 / 크림-분홍 솜빛).
//
// GRT-047: ADD는 어두운 텍스처에 더할 빛이 없다. 이 셰이더가 받는 조각은 전부
// 가운데가 찬 밝은 RGB로 베이크되어 있어야 한다.
// GRT-045/046: 화면 픽셀 fragment clip 내장(기본 비활성).

uniform float elapsed = 0.0;
uniform float intensity : hint_range(0.0, 2.5) = 1.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float distort_strength : hint_range(0.0, 0.15) = 0.04;
uniform float rise : hint_range(-2.0, 2.0) = 0.0;
uniform float flow_speed = 2.2;
uniform float flow_scale = 16.0;
uniform float flow_gain : hint_range(0.0, 1.5) = 0.45;
uniform float flicker_speed = 6.0;
uniform float flicker_amp : hint_range(0.0, 0.6) = 0.15;
uniform float breath_amp : hint_range(0.0, 0.6) = 0.14;
uniform float breath_speed = 2.3;
// 바닥 인장처럼 납작하게 눕힌 조각은 스프라이트를 돌리지 않고 UV만 돌린다(GRT-056:
// 회전한 쿼드의 AABB가 바닥선을 뚫는다). 라디안.
uniform float uv_rotation = 0.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(0.72, 1.0, 0.90, 1.0);
uniform vec4 edge_color : source_color = vec4(0.22, 0.80, 0.62, 1.0);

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
		float t = clamp(edge / screen_clip_feather_px, 0.0, 1.0);
		clip_fade = t * t * (3.0 - 2.0 * t);
	}

	float detail = max(0.25, detail_scale);
	vec2 centered = UV - vec2(0.5);
	if (abs(uv_rotation) > 0.0001) {
		float cs = cos(uv_rotation);
		float sn = sin(uv_rotation);
		centered = vec2(centered.x * cs - centered.y * sn, centered.x * sn + centered.y * cs);
	}
	vec2 base_uv = centered + vec2(0.5);
	float dist = length(centered);
	vec2 warp = vec2(
		fbm(base_uv * 4.0 * detail + vec2(elapsed * 0.50, -elapsed * rise)),
		fbm(base_uv * 4.0 * detail + vec2(-elapsed * 0.40, elapsed * 0.60 + elapsed * rise))
	);
	vec2 duv = clamp(base_uv + warp * distort_strength, vec2(0.0), vec2(1.0));
	vec4 piece = texture(TEXTURE, duv);
	float bright = max(piece.r, max(piece.g, piece.b)) * piece.a;

	vec3 col = mix(edge_color.rgb, hot_color.rgb, smoothstep(0.12, 0.58, bright));
	col = mix(col, core_color.rgb, smoothstep(0.58, 0.96, bright));

	float flow_phase = dist * flow_scale - elapsed * flow_speed;
	float flow = pow(sin(flow_phase) * 0.5 + 0.5, 5.0);
	float flicker = 1.0 - flicker_amp + flicker_amp * (
		0.5 + 0.5 * vnoise(vec2(floor(elapsed * flicker_speed), dist * 5.0))
	);
	col *= (1.0 + flow * flow_gain) * flicker;

	float breath = 1.0 - breath_amp + breath_amp * sin(elapsed * breath_speed);
	COLOR = vec4(
		col * bright * intensity * v_modulate.rgb,
		piece.a * envelope * breath * clip_fade * v_modulate.a
	);
}
