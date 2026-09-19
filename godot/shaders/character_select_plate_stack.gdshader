shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// 피드백30-10 코덱스 리뷰 P2 후속(2026-09-19): 주인공 선택 배경판/문양 고리의 판 더미를 사각형 한 장에서 합성한다.
// 판마다 (텍스처, 알파, UV 변환) 을 받아 0(아래)부터 위로 "over" 사슬을 쌓는다 — TextureRect 를 겹쳐 그린 것과 같은 결과다.
// 판 수 상한은 8: 주인공 수(≤ 8)만큼의 서로 다른 배경만 존재하므로 같은 텍스처의 몫을 합치면 상한에 닿지 않는다.
// 출력은 프리멀티플라이 알파(blend_premul_alpha) — 알파가 있는 문양 고리도 정확히 겹친다.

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
uniform float plate_alpha[8];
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
		float source_alpha = clamp(sampled.a * plate_alpha[index], 0.0, 1.0);
		rgb = sampled.rgb * source_alpha + rgb * (1.0 - source_alpha);
		alpha = source_alpha + alpha * (1.0 - source_alpha);
	}
	COLOR = vec4(rgb, alpha) * COLOR.a;
}
