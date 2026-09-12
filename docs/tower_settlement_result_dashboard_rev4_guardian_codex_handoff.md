# 지시문 — 등정 종료 대시보드 rev4: 함께한 수호령 표시 (착지 4de7b3f8c 후속)

발행: 2026-09-12 관제탑. 기준선: `4de7b3f8c` 이후 최신 HEAD. **격리 브랜치에서
작업하고 커밋해 SHA 를 보고한다. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
기존 트리 재사용 가능(HEAD 갱신 후 새 브랜치).

사용자 요청(2026-09-12): "같이한 수호령이 있었다면 수호령의 정보도 있었으면
좋겠음". 수호령이 없던 런에는 아무것도 그리지 않는다(빈 태그·빈 소켓 금지).

## G1. 데이터 (정산 개방 시 확정, 복원 동일)

- 원천: `_guardian_spring_node.export_state().active_guardian`
  (`tower_ascent_guardian_spring_node.gd` :1441 — `pet_id`, `display_name`,
  `guardian_run_state`). 활성 수호령이 없고 봉인 이력만 있으면 **마지막 봉인
  수호령**을 `sealed: true` 로 쓴다(둘 다 없으면 `guardian = {}`).
- 성급: 소환 수락 오퍼의 `guardian_star_rating`(`tower_guardian_spring_offer_builder.gd`
  :161~185, 노드 history record :326 의 `effect_result`/오퍼에 남는 값을
  추적해 정본 키를 확정). 못 찾으면 `LingpetGuardianStarPresentation` 의
  `compute_from_profile` 로 재계산하고 보고.
- 스킬: `LingpetCatalog.get_active_skill(pet_id, ...)`/`get_passive_skill` 로
  현재 장착 액티브·패시브 이름(`guardian_run_state` 의 장착 슬롯 기준; 2슬롯
  GRT-024 규칙: `companion_skill_*` 와 `*_1` 모두).
- `lost_build["guardian"]` = `{"pet_id", "display_name", "star_rating": int,
  "sealed": bool, "active_skill_names": [String], "passive_skill_names":
  [String]}` 문자열·정수·불리언만. 뷰모델 `guardian` 에 로케일 재조립
  (`display_name` 은 `LingpetCatalog.get_display_name` 현재 언어 우선,
  저장값 폴백), `title_text` = `LingpetGuardianStarPresentation.format_name(
  이름, 성급)` (★ 글리프 기존 규칙).

## G2. 배치 — 섹션 헤더 줄의 오른쪽 태그

- `이번 등정 결과` 붓띠(y 158~184) 오른쪽 빈 영역(x 300~710)에 **우측 정렬
  태그**: [옥테 소켓 44px 안 수호령 초상] + 두 줄 텍스트(위 `함께한 수호령`
  12px MUTED, 아래 `이름 ★★★` 15px INK; 봉인이면 이름 뒤 `(봉인)` 12px
  MUTED). 소켓은 y 150~194 라 셀 격자를 **8px 아래로** 내린다(row1 200~292,
  row2 304~402, row3 414~572; 푸터 584~ 유지). 레이아웃 함수 한 곳에서
  파생·히트 rect 동일.
- 초상: `runtime_perk_icon_renderer.draw_guardian_portrait(canvas, pet_id, rect,
  alpha)` 는 **캐시 전용**(`_texture_cache` 미적중 시 false). 정산 렌더러의
  정적 `_perks` 인스턴스는 수호령 초상을 프리웜하지 않으므로 두 방법 중
  택일 후 보고: (a) flow 가 `render_context.icon_renderer`(node_progress :117,
  레지스트리 캐시 인스턴스, 컷인·샘터 카드가 이미 초상을 적재)를
  `prepare_settlement` 에 넘겨 정산이 그 인스턴스로 그린다(약한 참조, draw
  에서 `has_method` 게이트), (b) 수호령 소환 확정 시점(정산 개방 아님)에
  정산 렌더러 캐시로 `cutin_art` 1장을 프리웜. 정산 개방·draw 에서 로드
  금지(GRT-003/042). 초상이 없으면 소켓 안 기존 절차 수호령 심볼
  (`_draw_guardian_enhance_placeholder_icon` 계열) 폴백 — 빈 소켓 금지.
- 호버 툴팁(rev2 판 재사용): `이름 ★★★` / `액티브: X, Y` / `패시브: Z`
  최대 3줄. 터치는 눌린 동안만. 마우스 클릭은 기존 확인 동작 유지.
- 수호령이 없으면 태그·소켓 모두 생략하고 셀 격자는 그대로 8px 내린 위치
  유지(유무에 따라 레이아웃이 뛰지 않게).

## G3. 문구 (7개 로케일)

`guardian_with` "함께한 수호령", `guardian_sealed` "(봉인)",
`guardian_active_skills` "액티브: {names}", `guardian_passive_skills`
"패시브: {names}". 플레이어 표기는 `수호령`(Ringpet/Lingpet 은 식별자만).
엠대시 금지.

## 검증

- `tests/tower_ascent_run_settlement_smoke.gd`: 활성 수호령 픽스처(성급 3,
  액티브 2슬롯) → 뷰모델 `guardian` 키·별 글리프·복원 동일; 봉인만 있는
  픽스처 → `sealed`; 없음 → `guardian` 빈 사전.
- `tests/tower_ascent_settlement_renderer_smoke.gd`: 태그 rect 가 헤더 띠와
  row1 사이에 있고 붓띠와 비겹침, 초상 캐시 없음 → 절차 심볼 receipt, 툴팁
  3줄 이내 패널 내부, 수호령 없음 → 태그 draw 0.
- Phase-D 캡처 04(수호령 有)·07(無)·호버 1장. 표준 게이트. 보고는 데이터
  원천(성급 키), 초상 방법 (a)/(b) 선택 근거, 캡처 경로.
