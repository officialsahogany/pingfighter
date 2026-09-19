# 무공 아이콘 한지 수채화 재제작 지시문 (2026-09-19)

사용자 결정(2026-09-19): 화풍은 초식 아이콘과 같은 **수채화·핸드페인티드**로 통일한다. 형식은 다르다 —
초식 = 남청 바탕 금테 구슬, 무공 = **한지 원판 + 낙관(담채 인장)**. 인물 규칙 (b): 세린 전용 무공만 상징형,
다른 무공·수련 메달의 민화식 인물은 유지. 합일 부산물 14종은 한지 인장으로 편입한다.

근거·현황: [코덱스 조사](D:/codex_tmp/mugong_style_audit_20260919/REPORT.md),
[제작 초안](D:/codex_tmp/mugong_style_audit_20260919/NEXT_PRODUCTION_PLAN.md),
[공통 아트 기준](art_direction.md). 이 문서는 Claude 검수(관제탑)의 확정 지시문이다.

## 제작 범위 (정지 19 + 8프레임 시트 9)

| 단계 | 대상 | 정지 | 시트 | 프레임 계약 |
| --- | --- | ---: | ---: | --- |
| 1 | 합일 부산물 일반 7: overload_circuit, reverb, golden_trajectory, static_field, triumph_kindle, recycle_protocol, meridian_expand | 7 | 0 | `perks/fusion_byproducts/<id>_orb.png` (현 64px → 256px 이상) |
| 1 | 합일 부산물 희귀 7: core_stabilize, limit_break, dual_catalyst, linked_arsenal, returning_light_step, spellbreaker_guard, spectral_twin_throw | 7 | 7 | 시트 `<id>_orb_sheet.png` 1024×128 8프레임 250ms + 정지 fallback `<id>_orb.png` |
| 2 | dash_amplification, banana_master | 2 | 0 | `perks/<id>_perk_icon.png` 정지 (새 애니메이션 추가 금지) |
| 2 | instant_gauge_full, instant_monkey_blessing | 2 | 2 | 시트 `<id>_perk_icon_sheet.png` 4096×512 8프레임 110ms + 정지 |
| 3 | kick_enhance(천각심법, 세린 전용) | 1 | 0 | `perks/kick_enhance_mugong_icon.png` 256², 인물 없음(발·타격 잔영) |

카탈로그 rarity·ID·경로·프레임 수·간격은 바꾸지 않는다. 경로 전환(런타임 배선)은 격리 브랜치에서만 한다.

## 공통 프롬프트 문구 (모든 항목에 그대로 포함)

> Hand-painted Korean Joseon folk-art perk emblem on a round sheet of hanji paper: soft watercolor ink-wash
> (담채), broad pigment masses with gently bleeding secondary edges, matte surface, muted mid-low saturation
> (deep ink, ochre, cinnabar, muted jade, indigo accents), one large clear central symbol readable at 32 px,
> small details reduced, no dry rubbing/crackle texture, no thin scratchy lines, no neon, no glass or metal
> gloss, no 3D bevel, no pixel outline, no text. Square RGBA, genuine alpha 0 outside the paper disc and at all
> four corners, disc fills ~94% of the canvas, centred. Same brush language and value range as the
> 환격전 skill-orb watercolor set (chosik_unified_20260918), but on paper, not a navy orb.

## 프레임 규칙

- 종이: 얇고 차분한 한지 색면(기준 평균색 RGB 216/195/166 — 2026-09-19 정지 19종 검수에서 코덱스 후보 톤을 세트 기준으로 채택; 워시 51종도 이 톤으로 맞춤). 찢김·균열·노이즈 과다 금지.
- 일반(합일 일반 7 + 단계 2·3): 작은 **붉은 낙관 1개**(추상 인장, 글자 없음), 위치는 우하단 고정.
- 희귀(합일 희귀 7): 같은 한지·낙관 + **얇은 무광 금박 가장자리**만 추가. 두꺼운 금속 링·보석·베벨 금지.
- 32px에서 낙관·금박이 중심 상징보다 먼저 읽히면 실패.
- 시트: 8프레임 동안 종이·낙관·금박·중심 위치·외곽 알파 고정, **내부 영기만** 움직인다. 첫 프레임을 정지 fallback 으로 쓴다.
- 배경 구름·소용돌이를 전 아이콘에 반복하지 않는다(초식 지시문과 같은 원칙).

## 항목별 모티프 (코덱스 초안 검수 통과, 그대로 사용)

- overload_circuit 벽력추진: 공 하나 + 넓은 진홍·보라 번개 붓질(추진 신호, 전자 회로 아님).
- reverb 잔향: 하나의 영기 표식에서 뒤로 겹치는 먹 메아리 3개, 조용한 보라 파문.
- golden_trajectory 황금 궤적: 황토 금빛 공이 돌 모서리에서 한 번 튀는 궤적.
- static_field 정전기장: 잔잔한 원형 결계 + 큰 남색 전기 가지 몇 개(조준 UI 아님).
- triumph_kindle 개선점화: 얕은 전통 화로 속 불씨 하나, 넓은 붓 불꽃과 옅은 연기.
- recycle_protocol 절처봉생: 붉은 활주 구슬 한 쌍을 되채우는 넓은 귀환 먹획 2개(재활용 화살표 아님).
- meridian_expand 기맥 확장: 중앙 기맥이 새로 열린 큰 빈 인장 공간으로 갈라짐(네트워크 아님).
- core_stabilize 합일 안정화: 흔들리는 먹 흐름 2개가 중앙 단사 인장에 가라앉음.
- limit_break 한계 돌파: 두꺼운 먹 경계가 열리고 황토 붓획 하나가 뚫고 오름(UP 화살표·검 배지 아님).
- dual_catalyst 이중 촉매: 옅은 비취·단사 안료 방울 두 개가 맞물림(원자 그래픽 아님).
- linked_arsenal 연환병장: 전통 장비 부적 두 개가 넓은 먹 호로 연결됨.
- returning_light_step 회광환보: 되돌아오는 발자국 하나 + 달빛 먹 궤적 하나(전신 인물·전기 청색 금지).
- spellbreaker_guard 파법호신결: 큰 적대 먹획이 잔잔한 원형 보호 인장에 꺾임(육각 네온 방패 아님).
- spectral_twin_throw 허실쌍투: 뚜렷한 투척 실루엣 하나 + 부드러운 잔영 하나, 남보라 안료.
- dash_amplification 활주구슬: 붉은 활주 구슬 상징 유지, 한지 위 따뜻한 무광 붉은 구슬(유리 반사·금속 고리 금지).
- banana_master 바나나의달인: 읽히는 바나나 정확히 두 개 + 잔잔한 보색 먹 호(보라 소용돌이 금지).
- instant_gauge_full 풀게이징: 전통 기(氣) 그릇에 차오르는 먹 영기와 넓은 상승 호흡(배터리·충전 기호 금지).
- instant_monkey_blessing 원숭이은혜: 보급 꾸러미를 든 민화 원숭이, 단순한 얼굴(광택 마스코트 금지).
- kick_enhance 천각심법: 장화/발 타격 + 자주·와인색 잔영 하나, 얼굴·전신 없음(세린 초식 v5 와 같은 언어).

## 검수·승격 게이트 (코덱스 → 관제탑)

1. 정지 실루엣을 먼저 승인받은 뒤 같은 형태로 시트를 만든다. 시트 없이 정지만 승격하지 않는다.
2. 모든 프레임 + 32/48/96px 축소 + 기존 슬롯(TAB·선택 카드) 합성 비교표를 `docs/art_candidates/mugong_hanji_20260919/` 에 둔다.
3. 알파: 네 모서리 0, 원판 밖 완전 투명, 중앙 ≥ 0.95. 원본 SHA-256 기록.
4. 런타임 배선(아이콘 경로 맵·시트 우선 경로·프리웜·bananamaster 임포트 예외)은 격리 브랜치에서 하고 씰·경고 스캔·헤드리스·Vulkan 캡처를 붙인다. 본 트리 편집 금지, 착지는 관제탑.
5. 화풍 판정은 관제탑이 초식 통합본(chosik_unified_20260918)과 나란히 놓고 한다.

한 줄 지시: `docs/art/mugong_hanji_watercolor_directive_20260919.md 대로 무공 아이콘 정지 19 + 시트 9 를 한지 수채화로 제작해 docs/art_candidates/mugong_hanji_20260919/ 에 후보·비교표·SHA 를 두고, 런타임 배선은 격리 브랜치 커밋·SHA 보고·본 트리 편집 금지·착지는 관제탑.`
