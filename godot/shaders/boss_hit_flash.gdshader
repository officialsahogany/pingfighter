shader_type canvas_item;

// 보스 바디 피격 과노출 플래시.
//
// `modulate`(정점 색)는 곱셈 틴트라 원본보다 밝게 만들 수 없다. 피격 순간
// "몸이 하얗게 타오르는" 과노출은 프래그먼트에서 원본 rgb 를 흰색 쪽으로
// 끌어올린 뒤 한 번 더 더해야만 나온다. 그래서 이 항목은 셰이더가 필수다.
//
// 블렌드 계약(GRT-065): 이 셰이더는 blend_mix(기본 알파 블렌딩)로 그린다.
// rgb 를 alpha 로 프리멀티플라이하지 않는다 — `blend_add` + 프리멀티플라이
// 조합에서 빛이 alpha^2 로 죽는 함정을 아예 밟지 않는 경로다. 과노출은
// 애드 블렌딩이 아니라 프래그먼트 내부 가산 + 1.0 클램프로 만든다.
//
// 실루엣 계약: 알파는 원본 시트 알파(source.a)를 그대로 통과시킨다. 알파를
// 부풀리지 않으므로 누끼 경계나 셀 여백이 플래시 때문에 새로 드러나지 않는다.

// 0 = 무반응(항등). 1 = 최대 과노출.
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;
// 피격 강도 단계별 색온도. 일반=따뜻한 호박빛, 드라이브=옅은 크림,
// 파워 스매시=순백. 세게 맞을수록 더 희고 뜨겁게 읽힌다.
// source_color 힌트를 일부러 쓰지 않는다 - 파이프라인이 sRGB/선형 변환을
// 끼워 넣으면 코드가 넣은 값과 셰이더가 본 값이 갈리고, 씰이 찍는 수치가
// 실제 픽셀과 어긋난다. 여기서는 넣은 값이 곧 본 값이어야 한다.
uniform vec4 flash_tint = vec4(1.0, 1.0, 1.0, 1.0);
// 전기 스턴 동시 적용 합성 스위치. 1이면 플래시 색이 시안-백색으로 기울고
// 게인이 STUN_GAIN 만큼 눌린다(합산 밝기가 단독 플래시 피크를 넘지 않게).
uniform float stun_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stun_flash_tint = vec4(0.80, 0.92, 1.0, 1.0);
uniform float stun_gain : hint_range(0.0, 1.0) = 0.82;
// 흰색 쪽으로 끌어올린 뒤 한 번 더 더하는 과노출 항의 계수. s^2 로 곱해서
// 약한 타격은 "따뜻하게 달아오르고", 강한 타격만 순백으로 날아가게 한다.
uniform float overexpose_gain : hint_range(0.0, 1.0) = 0.30;


void fragment() {
	vec4 source = texture(TEXTURE, UV);
	vec3 tint = mix(flash_tint.rgb, stun_flash_tint.rgb, stun_blend);
	float gain = mix(1.0, stun_gain, stun_blend);
	float s = clamp(flash_strength * gain, 0.0, 1.0);
	// COLOR.rgb = 정점 색(렌더러가 이미 넘긴 modulate: 전기 스턴 시안 틴트,
	// EMP 틴트, 무형 알파 등). 지우지 않고 베이스에 곱해 둔 채로 그 위에
	// 플래시를 얹는다 — 두 효과가 서로를 지우지 않는다.
	vec3 base = source.rgb * COLOR.rgb;
	vec3 lifted = mix(base, tint, s);
	vec3 blown = lifted + tint * (s * s) * overexpose_gain;
	COLOR = vec4(min(blown, vec3(1.0)), source.a * COLOR.a);
}
