# 지시문 배치EI — 누락 자산 2건 (비트맵 레인 · Codex)

발행: 관제탑 2026-09-04. 격리 워크트리 신규
`codex/backlog-ei-missing-assets-20260904`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고.
두 항목 모두 **비트맵/imagegen 레인**이라 정책 `a521b3edc` 기준 Codex 담당이다.
파일이 다른 배치와 겹치지 않는다. 완전 병렬 가능.

## EI-1 — 희귀 상승무공 애니메이션 시트 6/7 (잔여 FB19-10)

원문(피드백19-10): "절세무공 아이콘 그림처럼 희귀 상승무공도 애니메이션 형식으로
그림을 구성해줘."

- 희귀 등급 상승무공은 **7종**인데 애니메이션 시트는 **6종만** 제작·배선됐다.
  `godot/scripts/characters/perk_fusion_byproduct_catalog.gd` 의 `RARE_IDS` 는
  `core_stabilize`, `limit_break`, `dual_catalyst`, `linked_arsenal`,
  `returning_light_step`, `spellbreaker_guard` 에 더해
  **`spectral_twin_throw`(허실쌍투)** 를 포함한다.
- 허실쌍투는 살아 있는 무공이다. 같은 파일에서 `rarity="rare"`,
  `runtime_enabled=true` 이고 효과 모듈
  (`perk_fusion_spectral_twin_throw_state.gd`), 합일 결과 노출
  (`perk_fusion_result_builder.gd`), 7로케일 이름/설명이 모두 있다.
- 그런데 `godot/scripts/hud/runtime_perk_icon_renderer.gd` 의
  `PERK_SHEET_PATHS` 에는 **없다**(관제탑 실측 0건). 정적
  `spectral_twin_throw_orb.png` 만 있어 혼자 정지 아이콘으로 보인다.

### 지시

- 나머지 6종과 **동일한 규격**의 애니메이션 시트를 만들어라. 기준 정본은
  `assets/sprites/perks/fusion_byproducts/*_orb_sheet.png` 6종이다. 프레임 수,
  격자, 셀 여백, 배경 투명도, 발광 강도를 그 6종과 맞춰라.
- 정체성은 기존 정적 orb(`spectral_twin_throw_orb.png`)에서 가져와라. 새 컨셉을
  만들지 마라.
- 아틀라스 격자는 **자산 계약에서 선언**하라. 이미지 치수로 격자를 추정하지 마라
  (격자 권위 규칙). 승격 전 런타임 크기로 전 셀을 확대 렌더해 확인하라.
- 배선: `PERK_SHEET_PATHS` 와 프레임 간격 표 양쪽에 등록해야 한다. 한쪽만
  넣으면 조용히 정지한다.
- **아트 승인 게이트**: 후보 생성 후 관제탑 승인 전 승격·배선 금지.

### 씰

- `RARE_IDS` 전 항목이 `PERK_SHEET_PATHS` 에 존재하는 단언(개수 비교가 아니라
  **집합 차 0** 으로). 앞으로 8번째가 추가돼도 여기서 잡힌다.
- 시트 자산의 실제 치수·알파 검증.

## EI-2 — 보스 활주구슬 HUD 자산화 (잔여 FB15-15)

원문(피드백15-15): "예전 최적화의 잔재인데 보스의 활주구슬 HUD가 원형이 아니라
각이 졌음. 다시 원래대로 원형으로 복원. 그리고 imagegen 으로 제작하면 좋겠음."

- **원형 복원은 이미 됐다.** `godot/scripts/hud/pillar_dash_orb_body_renderer.gd`
  가 `draw_circle` 로 그린다(관제탑 실측). 이 항목의 잔여분은 **imagegen 자산화**
  뿐이다.
- 현재 PNG 참조 0건. 전부 절차 드로우다.

### 지시

- `.claude/skills/ui-hud-generation/SKILL.md` 로 활주구슬 HUD 자산을 생성하라.
  플레이어 구슬과 보스 구슬의 상태(충전/소진/활주불가 감광)를 모두 표현할 수
  있어야 한다. FB19-8-1 로 활주불가 시 어두운 명암 처리가 이미 배선돼 있으니
  그 상태를 자산이 지원해야 한다.
- 절차 드로우를 자산으로 갈아끼울 때 **원형 실루엣과 크기·앵커를 유지**하라.
  HUD 앵커 계약(패들 상대 오프셋)을 건드리지 마라.
- 프리웜 경로를 통해 로드하라. 첫 가시 배틀 프레임에서 동기 로드 금지.
- **아트 승인 게이트** 동일.

### 씰

- 자산 로드 실패 시 기존 절차 드로우로 폴백하는 경로 + 그 폴백이 도달 가능한
  단언(반쪽 랜딩 방지).
- 활주불가 감광 상태가 자산 경로에서도 적용되는 단언.

## 게이트

표준 전체 + 실창 Vulkan 캡처. EI-1 은 32px 판독성, EI-2 는 필러 배경 위 대비를
캡처로 확인하라. 자산 승격은 에디터를 닫지 않고 파일 교체 → 포커스 재임포트
경로를 쓰고, 재임포트가 실제로 materialize 될 때까지 폴링한 뒤 헤드리스로 넘어가라.
에디터가 열린 상태에서 헤드리스 `--import` 를 돌리지 마라.
