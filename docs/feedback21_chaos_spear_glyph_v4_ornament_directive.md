# 피드백21 후속 — 혼천흑창 진법 v4 지시 (v3 "원형 띠" 반려: 문양·겹·화려함을 v1 수준으로 되살려라)

발행: 2026-09-02 관제탑. 사용자 확인 결과(착지 `a8aeb3916` 실플레이): "이전 링피아 때보다 문양이 부족하고
화려한 멋이 줄었다. 그냥 원형 띠 같다." 원인은 관제탑의 v3 지시가 **중심 투명·이중 링만** 요구해 v1 이 갖던
3겹 구조(바깥 문자 띠·중간 당초 띠·중앙 8각 성문 + 필라멘트)를 전부 걷어낸 것. 환격전 문양 어휘는 유지하고
**밀도와 겹은 v1 으로 복귀**한다. 파열 v3·창 v2 는 그대로.

## v4 구성 (v1 을 겹 단위로 1:1 치환)

| v1 겹 | v4 치환 | 비고 |
| --- | --- | --- |
| 바깥 황금 룬 문자 띠(두꺼움) | **전서(篆書) 부적 획 띠**, 두께 v1 과 동일, 고동금 `#c99a3a`+자색 외광 | 문자로 읽히지 않는 획, 룬 금지 |
| 중간 보라 당초(唐草) 띠 | **뇌문(雷紋)·운문(雲紋) 연속 띠**, 자색 `#8a2be2` 위 밝은 획 | 동양 기물 테두리 문양 |
| 안쪽 가는 링 + 8점 | **팔방위 인장 8개**(작은 부적 도장) + 방사 붓획 8줄 | 방사 획이 중심과 띠를 잇는다 |
| 중앙 8각 마젠타 성문 | **중앙 성문(星紋)**: 8각 먹 붓획 별 + 마젠타 코어 광대 + 태극/팔괘 암시 | 크기 v1 과 동일(원반 지름의 ~35%) |
| 성문 밖 번개 필라멘트 | **먹 튐(잉크 스플래터) 필라멘트** 마젠타 발광 | 번개 지그재그 금지 |

- 중앙은 **비우지 않는다**. 성문은 있되 창·파열이 위에 얹히므로 코어 알파는 70% 이내, 성문 바깥 원반 여백은
  알파 0(v1 도 그랬다).
- 팔레트 v1 의 화려함 기준: 밝은 마젠타 `#ff4ff0` 하이라이트, 자색 본체, 고동금 획. 발광은 겹마다 넣어
  "빛"으로 화려하게(선 둘레 금지 규칙).
- 계약 동일: 1024², 중심 정렬, 지름 v1 ±5%. v1·v3 와 **3장 나란히** 검토판 + 100px 축소판(축소에서도 v1 만큼
  복잡하게 읽혀야 한다 — v3 는 100px 에서 띠 두 줄로 뭉개졌다).

## 프롬프트 뼈대(imagegen)

"top-down circular Eastern mystic seal array (陣法), three concentric ornate bands: outer thick band of
seal-script talisman brush glyphs in antique gold on deep violet, middle band of continuous thunder-pattern
(雷紋) and cloud scroll, inner ring with eight small red-violet stamp seals at compass points and eight radial
ink brush spokes; center emblem an eight-pointed ink-brush star with bright magenta glowing core and faint
taegeuk/bagua hint; ink splatter filaments glowing magenta radiating from the center; layered glow, rich and
dense like a legendary skill magic circle; transparent background, no runes, no Latin, no lightning bolts".

## 배선

승인 후 `GLYPH_TEXTURE_PATH` 만 v4 로 교체, 씰의 glyph SHA·lit 값 갱신, Vulkan 발동·꽂힘 캡처 2장. 표준 게이트.
