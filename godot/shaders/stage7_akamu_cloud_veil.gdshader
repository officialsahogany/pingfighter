shader_type canvas_item;
render_mode blend_mix;

// 스테이지7 아카무 리고 "구름장막" 연막 본체.
//
// 이전: playfield_renderer 가 채운 타원 1개 + 나선 배치 채움 원 50~60개를 매
// 프레임 쌓았다. 8초간 화면 절반을 덮는 스킬인데 "원 무더기"로 읽혔다.
//
// 은신 스킬이라 반드시 가려야 한다 -> MIX. ADD 로 만들면 보스가 비쳐서
// 스킬이 무의미해진다.
//
// TEXTURE 는 이 셰이더에서 쓰지 않는다. Godot 4.6 은 내장 TEXTURE 를 사용자
// 함수 인자로 넘기지 못해(shader_compiler custom_samplers) 샘플링을 함수로
// 분해할 수 없다. 여기서는 전량 절차 계산이라 그 제약을 아예 만나지 않는다.

// 전개 위상. 0 = 확장 전선이 아직 중심, 1 = 완전 전개.
uniform float expand : hint_range(0.0, 1.0) = 1.0;
// 0 = 확장 중(전선이 살아 있다), 1 = 지속(전선 없음).
uniform float sustain : hint_range(0.0, 1.0) = 1.0;
uniform float elapsed = 0.0;
// 개체 안정 시드. 셰이크 위치를 넣지 말 것 — 흔들 때 무늬가 같이 튄다.
uniform float seed = 0.0;
// 쿼드의 게임 px 반지름. 노이즈 주파수를 화면 크기에 고정한다.
uniform vec2 radius_px = vec2(253.0, 322.0);

uniform vec3 body_color : source_color = vec3(0.176, 0.149, 0.275);
uniform vec3 shadow_color : source_color = vec3(0.071, 0.055, 0.133);
uniform vec3 rim_color : source_color = vec3(0.482, 0.404, 0.706);
uniform vec3 chakra_color : source_color = vec3(0.706, 0.549, 1.0);
uniform vec3 mote_color : source_color = vec3(0.902, 0.851, 1.0);

uniform float billow_gain : hint_range(0.0, 2.0) = 1.0;
uniform float chakra_gain : hint_range(0.0, 3.0) = 1.0;
uniform float mote_gain : hint_range(0.0, 2.0) = 1.0;

varying vec4 v_modulate;

// ⚠ 고전 `fract(sin(dot(p, ...)) * 43758.5)` 해시는 정밀도에 취약하다. mediump
// 경로(모바일 렌더러)에서 넓은 영역이 같은 값으로 뭉쳐 축 정렬 사각형 블록이
// 찍힌다 — 1차 실창 캡처에서 그 상태로 잡혔다. sin 을 쓰지 않고 작은 상수만
// 다루는 highp 해시로 바꾼다.
float hash21(vec2 p) {
	highp vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031);
	p3 += dot(p3, vec3(p3.y, p3.z, p3.x) + vec3(33.33));
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// 회전 누적 fbm. 옥타브마다 돌려서 축 정렬 격자 무늬를 지운다.
float fbm(vec2 p) {
	float total = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		total += amp * vnoise(p);
		p = rot * p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return total;
}

// 도메인 워프. 연기는 흐르는 게 아니라 말려 오른다 — 스크롤이 아니라 워프.
float billow(vec2 p, float t) {
	vec2 w = vec2(
		fbm(p * 0.9 + vec2(0.0, -t * 0.16) + seed),
		fbm(p * 0.9 + vec2(5.2, 1.3 - t * 0.11) + seed)
	);
	float d = fbm(p + (w - 0.5) * 2.4);
	// billow: 접힘을 만들어 뭉게구름 결을 낸다.
	d = 1.0 - abs(d * 2.0 - 1.0);
	return d;
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	// -1..1 정규화 타원 좌표. 마스크가 곧 실루엣이다.
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float radial = length(p);

	// 노이즈는 게임 px 기준으로 돌린다. 쿼드가 커져도 결의 크기가 유지된다.
	vec2 np = p * radius_px * 0.016;
	float t = elapsed;

	float d = billow(np, t) * billow_gain;
	// 연기는 가라앉는다. 아래쪽에 밀도를 실어 바닥에 깔린 층을 만든다.
	d *= mix(0.82, 1.18, clamp(0.5 + p.y * 0.5, 0.0, 1.0));

	// 가장자리 침식. 매끈한 타원이 아니라 찢어진 자락으로 끝난다.
	float erode = fbm(np * 1.7 + vec2(3.1, -t * 0.09)) - 0.5;
	float mask = smoothstep(1.06, 0.42, radial + erode * 0.62);

	// 확장 전선. 지속 위상에서는 sustain=1 이라 전선이 사라진다.
	float front_r = mix(-0.05, 1.35, expand);
	float front = smoothstep(front_r + 0.22, front_r - 0.06, radial);
	front = mix(front, 1.0, sustain);

	float density = clamp(d * mask * front, 0.0, 1.0);
	if (density <= 0.002) {
		discard;
	}

	// 자기 그림자. 밀도 기울기를 유한차분으로 뽑아 위에서 든 빛을 만든다.
	vec2 lit_dir = vec2(-0.55, -0.83);
	float d_off = billow(np + lit_dir * 0.42, t) * billow_gain;
	float slope = clamp((d - d_off) * 1.9, -1.0, 1.0);
	float lit = clamp(0.5 + slope * 0.5, 0.0, 1.0);

	vec3 col = mix(shadow_color, body_color, lit);
	// 자락 림. 얇은 곳일수록 빛이 통과한다.
	float thin = smoothstep(0.55, 0.02, density);
	col += rim_color * thin * lit * 0.55;

	// 차크라 산란. 중심 광원이 연기를 통과하며 번진다 — 얇은 곳에서 더 밝다.
	float pulse = 0.72 + 0.28 * sin(t * 2.1 + seed * 6.0);
	float scatter = exp(-radial * 2.35) * pulse;
	col += chakra_color * scatter * (0.35 + thin * 0.9) * chakra_gain;

	// 부유 정기. 고주파 밝은 알갱이가 결을 따라 떠다닌다.
	//
	// ⚠ 셀 해시를 그대로 임계 처리하면 알갱이가 아니라 **셀 크기 정사각형**이
	// 찍힌다(1차 실창 캡처에서 블록 아티팩트로 잡혔다). 셀 안 반경 감쇠를
	// 곱해서 둥근 점으로 만든다.
	vec2 mp = np * 5.2 + vec2(0.0, -t * 0.55);
	vec2 mcell = floor(mp);
	vec2 mfrac = fract(mp) - vec2(0.5);
	float mote_cell = hash21(mcell);
	float mote_pick = smoothstep(0.982, 0.998, mote_cell);
	// 셀 중심에서 멀어질수록 0. 정사각형 경계가 드러나지 않는다.
	float mote_falloff = smoothstep(0.34, 0.0, length(mfrac));
	float mote_blink = 0.5 + 0.5 * sin(t * 3.4 + mote_cell * 40.0);
	col += mote_color * mote_pick * mote_falloff * mote_blink * density * mote_gain;

	COLOR = vec4(col * v_modulate.rgb, density * v_modulate.a);
}
