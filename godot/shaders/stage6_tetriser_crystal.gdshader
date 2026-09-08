shader_type canvas_item;
render_mode blend_add, unshaded;

// Stage 6 테트리서 크리스탈 실드 결정 발광(ADD) 셰이더.
//
// 절차 베이크 조각(stage6_tetriser_fx_texture_cache.gd 의 crystal_body)을
// 방사 봉투로 받아, draw_rect 네 개가 못 만드는 겹을 픽셀로 합성한다.
//
//   1) 육각 패싯 본체   — 각 면이 서로 다른 밝기로 꺾인다(결정 굴절)
//   2) 내부 반사 스윕   — 면을 타고 도는 밝은 띠(내부 반사)
//   3) 색분산 가장자리  — R/G/B 를 서로 다른 반지름에서 읽어 무지개 테
//   4) 중심 코스틱      — 네 갈래 채움 별빛 + 백열 코어
//   5) 파쇄             — 피격 증발 시 면 단위로 갈라져 바깥으로 날아간다
//
// 인스턴스 변주는 MODEL_MATRIX 원점 해시에서 뽑는다. 24개 스프라이트가
// 머티리얼 하나를 공유해도 각 결정이 다른 각도/위상으로 읽힌다.
// 파쇄량은 COLOR.a 로 전달한다(상태 쪽 alpha 는 증발 중일 때만 1 미만).
//
// GRT-047 / GRT-065 동일. 선을 긋지 않는다. 모든 겹은 채움 + 페더다.

uniform float elapsed = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float facet_count : hint_range(3.0, 10.0) = 6.0;
uniform float refraction : hint_range(0.0, 1.5) = 1.0;
uniform float dispersion : hint_range(0.0, 0.2) = 0.055;
uniform float formation : hint_range(0.0, 1.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.62, 0.94, 1.0, 1.0);

varying vec4 v_modulate;
varying float v_seed;

const float TAU_F = 6.28318530718;

float hash11(float p) {
	return fract(sin(p * 78.233) * 43758.5453);
}

// 정n각형 반지름 계수. r <= poly_radius(a) 이면 다각형 내부다.
float poly_radius(float a, float n) {
	float seg = TAU_F / n;
	return cos(seg * 0.5) / max(0.0001, cos(mod(a, seg) - seg * 0.5));
}

void vertex() {
	v_modulate = COLOR;
	// 인스턴스별 변주: 이 쿼드의 월드 원점을 해시한다.
	vec2 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	v_seed = fract(sin(dot(origin, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	float piece_alpha = piece.a * envelope;
	if (piece_alpha <= 0.002) {
		discard;
	}

	float detail = max(0.25, detail_scale);
	float shatter = clamp(1.0 - v_modulate.a, 0.0, 1.0);
	float seed = v_seed;
	float spin = elapsed * 0.55 + seed * TAU_F;

	vec2 centered = UV - vec2(0.5);
	float r = length(centered) * 2.0;
	float a = atan(centered.y, centered.x) + spin;

	float n = max(3.0, facet_count);
	float seg = TAU_F / n;
	float facet_id = floor((a + seg * 0.5) / seg);
	float facet_local = (mod(a + seg * 0.5, seg) / seg) - 0.5;   // -0.5 ~ 0.5

	// --- 파쇄: 면마다 다른 방향/속도로 갈라져 나간다.
	float shard_push = shatter * (0.28 + 0.42 * hash11(facet_id + seed * 7.0));
	float body_r = r - shard_push;

	// --- 1) 육각 패싯 본체. 다각형 안쪽을 통째로 채운다(스트로크 없음).
	// 다각형 안쪽을 넓게 채운다. 실루엣이 결정으로 읽히려면 몸통이 먼저
	// 보여야 한다 — 중심 코스틱만 밝으면 반짝이 점으로 읽힌다.
	float pr = poly_radius(a, n);
	// 페더가 넓으면 육각 실루엣이 뭉개져 둥근 빛덩이로 읽힌다(실창 캡처 확인).
	// 가장자리를 좁게 잡아 면과 모서리가 보이게 한다.
	float edge_soft = mix(0.06, 0.26, shatter);
	float body = 1.0 - smoothstep(pr * (0.84 - edge_soft), pr * 0.90, body_r);
	// 면마다 다른 밝기 = 결정이 빛을 꺾는 읽기. 대비를 넓게 벌린다.
	float facet_shade = 0.38 + 0.62 * hash11(facet_id + floor(seed * 32.0));
	// 면 안에서도 모서리로 갈수록 밝아지는 채움 그라디언트.
	facet_shade *= 0.72 + 0.56 * pow(abs(facet_local) * 2.0, 1.6);
	body *= facet_shade;

	// --- 2) 내부 반사 스윕. 면을 타고 도는 밝은 띠.
	float sweep_phase = a * 1.0 - elapsed * 1.85 + seed * TAU_F;
	float sweep = pow(max(0.0, cos(sweep_phase)), 9.0);
	float inner_reflect = sweep * (1.0 - smoothstep(0.15, 0.80, body_r)) * refraction;
	// 두 번째 반사(반대 방향)로 결정 안이 겹쳐 보이게 한다.
	float sweep2 = pow(max(0.0, cos(-a * 2.0 + elapsed * 1.15 + seed * 3.3)), 14.0);
	inner_reflect += sweep2 * (1.0 - smoothstep(0.05, 0.62, body_r)) * refraction * 0.55;

	// --- 4) 중심 코스틱: 백열 코어 + 네 갈래 채움 별빛.
	float caustic_core = pow(clamp(1.0 - body_r * 1.35, 0.0, 1.0), 1.8);
	// 별빛 갈래는 결정 안에서만 약하게. 강하면 결정이 아니라 반짝이로 읽힌다.
	float star = pow(abs(cos(a * 2.0 - spin * 0.4)), 6.0) * pow(clamp(1.0 - body_r, 0.0, 1.0), 1.4);
	float caustic = caustic_core * 0.62 + star * 0.20;

	// --- 형성 중: 아직 응결되지 않아 안쪽이 덜 여물고 겉이 더 흐릿하다.
	float form = clamp(formation, 0.0, 1.0);
	float form_gain = mix(0.55, 1.0, form);
	float form_noise = 0.85 + 0.15 * sin(body_r * 14.0 * detail - elapsed * 5.0 + seed * 9.0);

	// --- 6) 바깥 헤일로. 결정 뒤에 까는 넓은 채움 빛(별도 스프라이트 없이 같은 겹에서).
	float halo = pow(clamp(1.0 - r, 0.0, 1.0), 3.4) * 0.42;

	float energy = clamp((body * 1.15 + inner_reflect * 0.72 + caustic * 0.9 + halo) * form_gain * form_noise, 0.0, 3.0);
	energy *= 1.0 - shatter * 0.35;
	if (energy <= 0.002) {
		discard;
	}

	// --- 3) 색분산: R/G/B 를 서로 다른 반지름에서 읽어 가장자리에 무지개 테.
	float disp = dispersion * (0.5 + 0.5 * refraction);
	float band_r = 1.0 - smoothstep(pr * 0.44, pr * 0.80, body_r - disp);
	float band_g = 1.0 - smoothstep(pr * 0.44, pr * 0.80, body_r);
	float band_b = 1.0 - smoothstep(pr * 0.44, pr * 0.80, body_r + disp);
	vec3 split = vec3(band_r, band_g, band_b);

	vec3 tint = v_modulate.rgb;
	vec3 col = mix(rim_color.rgb * tint, tint, clamp(energy * 0.9, 0.0, 1.0));
	col *= mix(vec3(1.0), split, 0.55);
	col = mix(col, core_color.rgb, clamp(caustic * 0.85 + inner_reflect * 0.45, 0.0, 1.0));

	float alpha = clamp(piece_alpha * energy * pow(1.0 - shatter, 0.8), 0.0, 1.0);
	COLOR = vec4(col * intensity, alpha);
}
