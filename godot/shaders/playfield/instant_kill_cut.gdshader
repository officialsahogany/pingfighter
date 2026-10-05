shader_type canvas_item;
render_mode unshaded;

// 즉살 연출(2026-10-05) 화면 읽기: 이미 그려진 보스 그림 자체를 먹 일획의 선을 따라 두 쪽으로 어긋나게 하고(선 양쪽이
// 선 방향으로 서로 반대로 미끄러지고 살짝 벌어진다) 하얗게 질리게 한다. 벌어진 틈은 주홍빛으로 달아오른다.
// 위에 그림을 얹는 대신 대상 자체를 변형한다. 영향은 보스 시각 중심에서 radius_px 안쪽만이고 가장자리로 갈수록 0 이라
// 영역 밖은 원래 화면 그대로다. 호스트가 이 사각형을 전장과 겹치는 부분으로 자르고(상단 HUD 는 베지 않는다, GRT-045)
// 읽기 자리도 field_rect_px 안으로 묶는다. 모든 위치·길이 유니폼은 프레임버퍼 픽셀이다(호스트가 캔버스 단위를 최종
// 변환으로 바꿔 넘긴다, GRT-046).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 center_px = vec2(640.0, 120.0);
uniform vec2 line_point_px = vec2(640.0, 120.0);
uniform vec2 line_dir = vec2(0.0, -1.0);
uniform float radius_px = 200.0;
uniform float shift_px = 0.0;
uniform float gap_px = 0.0;
uniform float flash = 0.0;
uniform float seam = 0.0;
uniform float seam_width_px = 8.0;
uniform vec4 seam_color : source_color = vec4(1.0, 0.56, 0.30, 1.0);
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
// 전장 사각형(프레임버퍼 픽셀, x0 y0 x1 y1).
uniform vec4 field_rect_px = vec4(-1000000.0, -1000000.0, 1000000.0, 1000000.0);
// 전장 가장자리 안쪽으로 가름·질림이 사그라지는 폭(직선 경계 자국 없음).
uniform float field_feather_px = 12.0;

void fragment() {
	vec2 frag_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 dir = normalize(line_dir);
	vec2 normal = vec2(-dir.y, dir.x);
	float across = dot(frag_px - line_point_px, normal);
	float side = clamp(across / 1.5, -1.0, 1.0);
	float r = length(frag_px - center_px);
	float fall = 1.0 - smoothstep(radius_px * 0.55, max(1.0, radius_px), r);
	vec2 inside = min(frag_px - field_rect_px.xy, field_rect_px.zw - frag_px);
	fall *= smoothstep(0.0, max(1.0, field_feather_px), min(inside.x, inside.y));
	vec2 offset = (dir * shift_px * side + normal * gap_px * side) * fall;
	vec2 read_px = clamp(frag_px - offset, field_rect_px.xy + vec2(0.5), field_rect_px.zw - vec2(0.5));
	vec3 src = texture(screen_tex, clamp(read_px * SCREEN_PIXEL_SIZE, vec2(0.0), vec2(1.0))).rgb;
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	vec3 blanched = mix(vec3(lum), flash_color.rgb, 0.65);
	vec3 col = mix(src, blanched, clamp(flash * fall, 0.0, 1.0) * 0.85);
	float band = max(seam_width_px, gap_px * 1.6 + 1.5);
	float seam_k = exp(-(across * across) / (band * band)) * seam * fall;
	col += seam_color.rgb * seam_k;
	COLOR = vec4(col, 1.0);
}
