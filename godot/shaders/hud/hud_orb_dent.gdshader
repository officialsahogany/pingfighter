shader_type canvas_item;
render_mode unshaded;

// HUD 큰 구슬(기력·활주·보스 오브) 범퍼 눌림 — 스크린 리드 젤리 변형.
//
// 구슬은 배틀 셸의 즉시 드로우(아틀라스 셀 + 오프스크린 액체 블릿 + 유리 + 글자)라
// 재질을 걸 수 없다. 그래서 BackBufferCopy 로 이미 그려진 구슬 픽셀을 읽어, 공이
// 닿은 림 지점 P 주변을 안쪽(법선 반대)으로 눌러 넣는다. 이미 화면에 있는 액체·
// 유리·글자·프레임이 한 덩어리로 눌리므로 "젤리 구슬" 로 읽힌다.
//
// 좌표: 전부 캔버스 px. SCREEN_UV × view_size_px 가 캔버스 px 다(canvas_items
// 스트레치는 캔버스 전체를 균일 배율하므로 SCREEN_UV 정규화와 일치, GRT-046).
//
// 변형 규칙(픽셀 p 가 보여줄 원본 위치 src):
//   fall  = P 로부터의 거리 감쇠(구슬 반경 × cap_ratio 안에서 0..1, 제곱으로 접촉점 집중)
//   inner = 구슬 안쪽 마스크(림 밖 1.25R 부터 0) — 바닥·주변 HUD 는 건드리지 않는다.
//   push  = -contact_dir × depth × fall × inner            (접촉점 주변이 안으로 밀림)
//         + tangent × sign × depth × bulge × fall × (1-fall) (부피 보존 옆 부풀림)
//   src   = p - push  →  p 에는 원래 p+법선쪽(공 쪽) 에 있던 내용이 보인다 = 안으로 눌림.
//   spring 국면엔 접촉점에서 퍼지는 감쇠 링 파동(ripple) 을 더한다.
//   crease: 눌린 골에 얕은 그늘, 반대편 림에 얇은 하이라이트로 입체감.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 view_size_px = vec2(2020.0, 1246.0);
uniform vec2 orb_center_px = vec2(0.0, 0.0);
uniform float orb_radius_px = 80.0;
// 구슬 중심 → 접촉점 단위 벡터(= 공의 법선). 캔버스 y-down 그대로.
uniform vec2 contact_dir = vec2(0.0, -1.0);
// 현재 눌림 깊이(px, 캔버스). 음수면 뒤울림(바깥으로 부풀어 오름).
uniform float depth_px = 0.0;
uniform float max_depth_px = 18.0;
uniform float cap_ratio : hint_range(0.3, 1.5) = 0.95;
uniform float bulge : hint_range(0.0, 1.0) = 0.35;
// 링 파동: 진폭(px)·위상(rad)·파장(px).
uniform float ripple_amp_px = 0.0;
uniform float ripple_phase = 0.0;
uniform float ripple_wavelength_px = 40.0;
uniform float crease_shade : hint_range(0.0, 1.0) = 0.28;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 safe_view = max(view_size_px, vec2(1.0));
	vec2 p = SCREEN_UV * safe_view;
	vec2 rel = p - orb_center_px;
	float r = length(rel);
	float R = max(orb_radius_px, 1.0);
	vec2 P = orb_center_px + contact_dir * R;
	float d = length(p - P);
	float fall = 1.0 - smoothstep(0.0, R * cap_ratio, d);
	fall = fall * fall;
	float inner = 1.0 - smoothstep(R * 1.05, R * 1.25, r);
	float env = strength;
	vec2 tangent = vec2(-contact_dir.y, contact_dir.x);
	float side = dot(p - P, tangent);
	// 옆 부풀림의 부호는 법선 축에서 매끄럽게 0 을 지난다(부호 함수는 축을 따라 찢김을 만든다).
	float side_sign = clamp(side / (0.25 * R), -1.0, 1.0);
	vec2 push = -contact_dir * depth_px * fall * inner * env;
	push += tangent * side_sign * abs(depth_px) * bulge * fall * (1.0 - fall) * inner * env;
	vec2 src = p - push;
	if (ripple_amp_px > 0.0001) {
		// 파동 기울기(amp × 2π/λ)가 작아야 글자·문양이 찢기지 않는다: 진폭은 작고 파장은 길게,
		// 접촉점 근처에 집중.
		float wave = sin(d / max(ripple_wavelength_px, 1.0) * 6.2831853 - ripple_phase);
		float ring_env = exp(-1.6 * d / R) * inner * env;
		src += normalize(p - P + vec2(0.0001)) * wave * ripple_amp_px * ring_env;
	}
	vec4 col = texture(screen_tex, clamp(src / safe_view, vec2(0.0), vec2(1.0)));
	// 골 그늘: 눌린 깊이에 비례, 접촉점에 집중. 림 반대편 얇은 하이라이트로 탄성 부풀림 암시.
	float depth_ratio = clamp(depth_px / max(max_depth_px, 1.0), -1.0, 1.0);
	float shade = crease_shade * max(depth_ratio, 0.0) * fall * inner * env;
	col.rgb *= 1.0 - shade;
	float far_rim = 1.0 - smoothstep(0.0, R * 0.35, length(p - (orb_center_px - contact_dir * R)));
	col.rgb += vec3(0.10, 0.10, 0.12) * far_rim * max(depth_ratio, 0.0) * bulge * env;
	COLOR = col;
}
