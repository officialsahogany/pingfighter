shader_type canvas_item;
render_mode unshaded;

// 산왕호령 충격파(2026-10-06): 이미 그려진 전장(배경·보스·공·패들)을 읽어 포효의 파면을 따라 공기가 일그러지게 한다.
// 위에 고리를 그리는 대신 장면 자체를 굴절시킨다. 파면 앞은 바깥으로 밀리고 뒤는 안으로 당겨져 렌즈처럼 부푼 띠가 지나가고,
// 파면 마루는 등불빛으로 살짝 밝아진다(스크린 블렌드라 어두워지지 않는다). 두 파면(첫 포효 + 메아리)을 함께 받는다.
// 공을 쳐 보내는 쪽(forward)이 세고 뒤쪽은 1 - bias 로 약하다. 호스트가 이 사각형을 전장과 겹치는 부분으로 자르고
// 읽기 자리도 field_rect_px 안으로 묶는다(GRT-045). 모든 위치·길이 유니폼은 프레임버퍼 픽셀이다(호스트가 캔버스 단위를
// 최종 변환으로 바꿔 넘긴다, GRT-046).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 center_px = vec2(640.0, 360.0);
// 화면 좌표(y 아래) 단위 벡터.
uniform vec2 forward = vec2(0.0, -1.0);
// 파면별 (반지름, 반폭, 밀림, 마루 빛). 밀림·빛이 0 이면 그 파면은 없다.
uniform vec4 ring0 = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 ring1 = vec4(0.0, 1.0, 0.0, 0.0);
// 파면별 앞쪽 몰림(뒤쪽 세기 = 1 - bias).
uniform vec2 ring_bias = vec2(0.45, 0.85);
uniform vec4 crest_color : source_color = vec4(1.0, 0.80, 0.48, 1.0);
// 전장 사각형(프레임버퍼 픽셀, x0 y0 x1 y1).
uniform vec4 field_rect_px = vec4(-1000000.0, -1000000.0, 1000000.0, 1000000.0);
// 전장 가장자리 안쪽으로 일그러짐이 사그라지는 폭(직선 경계 자국 없음).
uniform float field_feather_px = 12.0;

// 가우스 미분꼴: 파면 앞(d > 0)은 + , 뒤는 - . 최대 |p| 는 |d| = 0.56 근처에서 약 0.48.
float ring_profile(float r, vec4 ring, out float crest) {
	float d = (r - ring.x) / max(1.0, ring.y);
	float g = exp(-d * d * 1.6);
	crest = g;
	return d * g;
}

void fragment() {
	vec2 frag_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 rel = frag_px - center_px;
	float r = length(rel);
	vec2 dir = r > 0.001 ? rel / r : vec2(0.0, -1.0);
	vec2 fwd = length(forward) > 0.001 ? normalize(forward) : vec2(0.0, -1.0);
	float facing = smoothstep(-0.6, 0.7, dot(dir, fwd));
	vec2 inside = min(frag_px - field_rect_px.xy, field_rect_px.zw - frag_px);
	float field_k = smoothstep(0.0, max(1.0, field_feather_px), min(inside.x, inside.y));
	float c0;
	float c1;
	float p0 = ring_profile(r, ring0, c0);
	float p1 = ring_profile(r, ring1, c1);
	float w0 = mix(1.0 - ring_bias.x, 1.0, facing);
	float w1 = mix(1.0 - ring_bias.y, 1.0, facing);
	float disp = (p0 * ring0.z * w0 + p1 * ring1.z * w1) * field_k;
	vec2 read_px = clamp(frag_px - dir * disp, field_rect_px.xy + vec2(0.5), field_rect_px.zw - vec2(0.5));
	vec3 src = texture(screen_tex, clamp(read_px * SCREEN_PIXEL_SIZE, vec2(0.0), vec2(1.0))).rgb;
	float crest = clamp((c0 * ring0.w * w0 + c1 * ring1.w * w1) * field_k, 0.0, 1.0);
	vec3 lifted = vec3(1.0) - (vec3(1.0) - src) * (vec3(1.0) - crest_color.rgb * crest);
	COLOR = vec4(lifted, 1.0);
}
