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
// ⚠ MIX 만으로는 부족하다. 1차 판본은 billow 밀도(평균 0.5 안팎)를 **그대로
// 알파**로 썼다. 결과는 고체 위상(alpha=1.0)에서도 본체가 절반쯤 비치는
// 반투명 연기 — 사용자 실플레이에서 "반투명이라 캐릭터가 그대로 보인다"로
// 잡혔다(미끼 픽셀 QA: 미끼 가림 44%). 이 스킬의 목적은 캐릭터 위치를 가려
// 혼란을 주는 것이라 본체는 **불투명**해야 한다. 그래서 알파의 주인은
// 실루엣(core)이고, 밀도 노이즈는 결·자기 그림자·찢어진 자락에만 쓴다.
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
// 지면선. 쿼드 정규화 좌표(-1 위 .. +1 아래) 기준이며 호스트가 착지 y 에서
// 환산해 넣는다. 이 아래로는 연기가 형성되지 않는다.
uniform float ground_v : hint_range(-1.5, 1.5) = 1.0;
// 쿼드가 타원보다 얼마나 넓은가(호스트의 QUAD_MARGIN). 이걸 모르면 마스크
// 임계가 쿼드 경계보다 커져서 자락이 0 에 닿기 전에 쿼드가 끝나고, 좌우가
// 자로 그은 듯 잘린다 — 1차 실창 캡처에서 그 상태로 잡혔다.
uniform float quad_margin : hint_range(1.0, 2.0) = 1.14;

// 2026-09-25 묵선(환격전화): 옛 보랏빛 닌자 연막(보라 몸통·라벤더 테·보랏빛 "차크라") → 먹 연기·잿빛 테·진홍 불티.
uniform vec3 body_color : source_color = vec3(0.157, 0.145, 0.165);
uniform vec3 shadow_color : source_color = vec3(0.059, 0.051, 0.063);
uniform vec3 rim_color : source_color = vec3(0.502, 0.471, 0.459);
uniform vec3 chakra_color : source_color = vec3(0.902, 0.361, 0.282);
uniform vec3 mote_color : source_color = vec3(0.922, 0.882, 0.843);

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
	// 밀도장을 **지면 위 공간에 맞춘다.** 착지 연막은 지면에서 위로 부푼다.
	// 쿼드 중심 대칭으로 두면 밀도의 절반이 지면 아래에 배치됐다가 잘려서
	// 얇은 띠만 남는다(2차 지면 수리 캡처에서 그 상태로 잡혔다).
	// 쿼드 위끝 -> -1, 지면선 -> +GROUND_VY_* 로 다시 매핑한다.
	//
	// ⚠ 지면선을 타원의 맨 아래(+1)에 두면 지면 바로 위 20~30px 가 타원 자락이라
	// 얇아진다 — 플레이어는 지면에 서 있으므로 딱 그 띠가 비친다(미끼 QA 85%).
	// 타원 바닥을 지면 **아래**에 두고 ground_cut 이 평평하게 잘라내면 바닥에
	// 눌러앉은 연기가 되고, 지면 접촉 띠까지 본체가 꽉 찬다.
	//
	// ⚠ 2차(0.55)로도 부족했다. 지면선이 적도보다 한참 아래라 본체 타원이 지면
	// 쪽으로 좁아지고, 실전(플레이어 열 착지, 지면선 781 = 필드 바닥 아래)에서는
	// 화면 바닥 행이 적도 폭의 92% 뿐이라 중앙에서 ±160~240px 비껴 선 플레이어의
	// **바닥 행이 윗행보다 두 배 비쳤다**(실창 QA dx=±240: top 0.20~0.27 / bottom
	// 0.41~0.45; 사용자 실플레이 2026-09-22 "캐릭터 하단이 살짝 보임"). 실루엣을
	// 본체 ∪ 자락으로 만든다: 자락 타원은 지면선을 적도 바로 아래(GROUND_VY_SKIRT)에
	// 두어 접촉 띠가 타원의 가장 넓은 자리다 — 바닥을 따라 옆으로 퍼진 치맛자락.
	// 본체 위쪽 실루엣과 빛(차크라 산란 광원·반투명 내부 가림 마스크)은 종전 좌표를
	// 지켜 수용된 모양과 광원 자리를 바꾸지 않는다.
	const float GROUND_VY_BODY = 0.55;
	const float GROUND_VY_SKIRT = 0.10;
	float span = max(0.35, ground_v + 1.0);
	float vy_body = (p.y + 1.0) / span * (1.0 + GROUND_VY_BODY) - 1.0;
	float vy_skirt = (p.y + 1.0) / span * (1.0 + GROUND_VY_SKIRT) - 1.0;
	// 타원 정규화. 쿼드 경계는 radial = quad_margin 이므로 마스크는 1.0 부근에서
	// 0 에 닿고 자락이 쿼드 안에서 끝난다.
	float radial_body = length(vec2(p.x * quad_margin, vy_body));
	float radial = min(radial_body, length(vec2(p.x * quad_margin, vy_skirt)));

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

	// 착지한 연막이다. 지면 아래로는 형성되지 않는다.
	//
	// 원본 풋프린트는 `CLOUD_EXPAND_TOP`(138px)만큼 **위로만** 넓다(파티클
	// 헤드룸). 타원을 중심 대칭으로 그리면 그 여유가 아래로도 퍼져 바닥을
	// 뚫는다 — 사용자 실플레이에서 "바닥 아래로도 형성된다"로 잡힌 결함이다.
	// 지면선에서 좁게 끊고, 바로 위는 눌려 퍼지는 층으로 둔다.
	// 접촉면은 불규칙해야 한다. 자로 그은 직선은 연기가 아니라 잘린 사각형으로
	// 읽힌다(1차 지면 수리 캡처). 다만 요철은 **위로만** 낸다 — 아래로 흔들면
	// 그만큼 지면을 뚫어 원래 결함이 돌아온다.
	float contact_wave = abs(fbm(vec2(np.x * 1.35, seed * 3.1)) - 0.5) * 0.14;
	float gv = ground_v - contact_wave;
	// 페더는 선 **위쪽으로만** 둔다. 아래로 흘리면 그만큼 지면을 뚫는다.
	// (1차 수리에서 아래로 0.05 를 흘렸다가 실창 QA 가 478px 누출로 잡았다.)
	float ground_cut = 1.0 - smoothstep(gv - 0.07, gv, p.y);
	// 지면 바로 위 눌림. 착지 연기는 바닥을 따라 옆으로 퍼진다.
	float hug = 1.0 + 0.55 * smoothstep(ground_v - 0.42, ground_v - 0.02, p.y);

	float shape = front * ground_cut;
	// 밀도장. 결·자기 그림자·자락(부분 알파)의 근거다. 알파의 주인이 아니다.
	float density = clamp(d * mask * shape * hug, 0.0, 1.0);
	// 불투명 본체. 침식된 타원 안쪽은 밀도와 무관하게 꽉 찬다 — 은신 계약.
	// 침식 진폭은 mask 보다 작게 두어 자락(mask 0.42~1.06 구간)이 본체 밖에
	// 한 겹 더 남는다. 지면선까지 내려간다(플레이어는 지면에 서 있다).
	float core = smoothstep(1.0, 0.74, radial + erode * 0.50) * shape;
	// 커버리지 = 본체 ∪ 자락. 자락은 밀도가 얕은 곳만 부분 알파로 찢어진다.
	float cover = max(core, smoothstep(0.03, 0.40, density));
	if (cover <= 0.002) {
		discard;
	}

	// 자기 그림자. 밀도 기울기를 유한차분으로 뽑아 위에서 든 빛을 만든다.
	vec2 lit_dir = vec2(-0.55, -0.83);
	float d_off = billow(np + lit_dir * 0.42, t) * billow_gain;
	// 본체가 불투명해진 만큼 부피감은 전부 자기 그림자가 진다. 기울기 대비를
	// 올리고 밀도 자체로도 명암을 실어 평평한 채움으로 읽히지 않게 한다.
	float slope = clamp((d - d_off) * 2.6, -1.0, 1.0);
	float lit = clamp(0.5 + slope * 0.5, 0.0, 1.0);

	vec3 col = mix(shadow_color, body_color, lit);
	col *= mix(0.72, 1.16, clamp(d, 0.0, 1.0));
	// 자락 림. 얇은 곳일수록 빛이 통과한다.
	float thin = smoothstep(0.55, 0.02, density);
	col += rim_color * thin * lit * 0.55;

	// 차크라 산란. 중심 광원이 연기를 통과하며 번진다 — 얇은 곳에서 더 밝다.
	float pulse = 0.72 + 0.28 * sin(t * 2.1 + seed * 6.0);
	float scatter = exp(-radial_body * 2.35) * pulse;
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

	// 위상 알파(호스트 modulate). 원본은 연막 전체 위에 같은 알파의 "가림
	// 마스크" 타원(0.7w x 0.6h)을 한 겹 더 얹었다 — 반투명 위상에서도 중심은
	// 두 겹 합성 1-(1-a)^2 로 더 짙다. 그 안쪽 겹을 여기서 재현한다.
	float phase_a = v_modulate.a;
	float inner = smoothstep(0.78, 0.55, radial_body);
	float stacked_a = 1.0 - (1.0 - phase_a) * (1.0 - phase_a);
	float alpha = cover * mix(phase_a, stacked_a, inner * core);

	COLOR = vec4(col * v_modulate.rgb, alpha);
}
