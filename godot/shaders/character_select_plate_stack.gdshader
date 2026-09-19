shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// 피드백30-10 코덱스 리뷰 P2 후속(2026-09-19): 주인공 선택 배경판/문양 고리의 판 더미를 사각형 한 장에서 합성한다.
// 판마다 (텍스처, 몫×덮임률, UV 변환) 을 받아 프리멀티플라이 색과 알파를 "가중 합산" 한다:
//   rgb = Σ w_i · tex_i.rgb · tex_i.a,  a = Σ w_i · tex_i.a   (Σ 몫 = 1, w_i = 몫_i × 덮임률 A)
// 불투명 배경판에서는 TextureRect 를 겹쳐 그린 것과 픽셀 동일하고(색은 몫의 선형 배합, 덮임률 A 불변),
// 투명 문양 고리에서는 순서에 무관한 선형 배합이라 같은 텍스처의 몫을 합쳐도 합성이 정확히 보존된다(P3 후속).
// 판 수 상한은 8: 같은 텍스처의 몫을 합치므로 판 수 ≤ 서로 다른 배경 수(주인공 ≤ 8) 이다.

const int MAX_PLATES = 8;

uniform sampler2D plate0 : filter_linear, repeat_disable;
uniform sampler2D plate1 : filter_linear, repeat_disable;
uniform sampler2D plate2 : filter_linear, repeat_disable;
uniform sampler2D plate3 : filter_linear, repeat_disable;
uniform sampler2D plate4 : filter_linear, repeat_disable;
uniform sampler2D plate5 : filter_linear, repeat_disable;
uniform sampler2D plate6 : filter_linear, repeat_disable;
uniform sampler2D plate7 : filter_linear, repeat_disable;
// xy = UV 배율, zw = UV 오프셋 (uv' = uv * xy + zw). 덮기(cover) 자르기는 CPU 가 계산한다.
uniform vec4 plate_uv[8];
// 판의 몫 × 덮임률(0..1). 합 = 덮임률.
uniform float plate_weight[8];
uniform int plate_count = 0;

vec4 sample_plate(int index, vec2 uv) {
	if (index == 0) { return texture(plate0, uv); }
	if (index == 1) { return texture(plate1, uv); }
	if (index == 2) { return texture(plate2, uv); }
	if (index == 3) { return texture(plate3, uv); }
	if (index == 4) { return texture(plate4, uv); }
	if (index == 5) { return texture(plate5, uv); }
	if (index == 6) { return texture(plate6, uv); }
	return texture(plate7, uv);
}

void fragment() {
	vec3 rgb = vec3(0.0);
	float alpha = 0.0;
	int count = clamp(plate_count, 0, MAX_PLATES);
	for (int index = 0; index < MAX_PLATES; index++) {
		if (index >= count) {
			break;
		}
		vec2 uv = UV * plate_uv[index].xy + plate_uv[index].zw;
		vec4 sampled = sample_plate(index, uv);
		float weight = max(plate_weight[index], 0.0);
		rgb += sampled.rgb * sampled.a * weight;
		alpha += sampled.a * weight;
	}
	COLOR = vec4(rgb, clamp(alpha, 0.0, 1.0)) * COLOR.a;
}
