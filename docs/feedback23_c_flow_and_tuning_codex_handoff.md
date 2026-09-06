# 지시문 피드백23 배치 C — 포웅귀 쿨타임 조정·새 런 시작 흐름(스토리 → 지도·1층 제목 → 첫 노드 → 전투) (Codex)

발행: 관제탑 2026-09-06. 원문: `피드백23.hwpx` 7·12.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-c-flow-tuning-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## C1 — 포웅귀 스킬 쿨타임 (원문 7)

목표: 면화폭뢰 **18초**, 심광충파 **15초**, 면운산화 **25초**, 사혼포옹 **60초**.

관제탑 확정 현황 (`scripts/stages/stage3/stage3_teddy_bear_boss_state.gd`, 포웅귀 = 3층 `teddy_bear` 변형):

| 스킬 | id | 상수 | 현재 | 목표 |
|---|---|---|---|---|
| 면운산화 | cotton_throw | `COTTON_THROW_COOLDOWN_SEC` :16 | 12.0 | 25.0 |
| 면화폭뢰 | cotton_bomb | `COTTON_BOMB_COOLDOWN_SEC` :27 | 9.0 | 18.0 |
| 사혼포옹 | deadly_hug | `DEADLY_HUG_COOLDOWN_SEC` :44 (`900/LEGACY_FPS`) | 15.0 | 60.0 |
| 심광충파 | heart_beam | `HEART_BEAM_COOLDOWN_SEC` :52 | 9.0 | 15.0 |

각 `*_INITIAL_COOLDOWN_SEC` 별칭(:17, :28, :45, :53)은 총량과 같다(GRT-060 즉시-ready 금지). 재장전 :296/:346/:499/:563, 감소 :150-154.

지시:
1. 네 상수를 목표값으로. `*_INITIAL_*` 은 **설계 결정**이 필요하다 — 첫 대기가 60초(사혼포옹)면 한 판에 못 볼 수 있다. 초기 대기는
   `min(총량, 현행 초기값)` 로 두고(사혼포옹 15초 유지, 나머지도 현행 초기값 유지), 파일에 이유 주석. GRT-060 문서·씰 매트릭스의
   "initial ≤ total" 계약에 맞는지 확인하고 어긋나면 씰 갱신.
2. 씰 갱신: `boss_gauge_to_cooldown_conversion_smoke.gd:48-51, :123-126`·`boss_skill_card_cooldown_contract_smoke.gd:44-47, :366-392,
   :1000-1010, :1132-1133`·`boss_skill_card_pity_gate_contract_smoke.gd:63` 가 리터럴이 아닌 **상수 참조**로 통과하는지 확인, 리터럴이면
   상수 참조로 바꾼다(GRT-054). 역방향: 사혼포옹 60 → 15 복귀 시 신설 값 단언 RED.
3. 밸런스 확인 1판: 3층 포웅귀 실플레이 로그(BattlePerf 아님)로 각 스킬 첫 발동 시각·재발동 간격 ≥ 목표를 표로 보고. HUD 카드의
   쿨다운 링 표시가 60초를 정상 표현하는지 캡처 1장.

## C2 — 새 런 시작 흐름 (원문 12)

원문: "시작카드 선택 → 스토리 → 전투 노드 진입이 아니라, 스토리 → 노드 지도 화면에서 현재 층 알림 텍스트(1층)를 보여 주고 첫 노드에
진입한 뒤 전투 노드 진입으로".

관제탑 확정 현황:
- 오케스트레이터 `scripts/core/battle_scene_stage_intro_flow_lifecycle.gd:9-89 begin_stage_landing_intro`: 펭귄 로고 → 시작 카드
  (:27-39, `tower_start_card_state.begin`) → 한미량 서막(:43-56, `stage1_han_miryang_prologue_presentation.begin`, BGM 브릿지) →
  (7층 아카무 영상) → `stage_landing_intro.begin` → 볼 스폰 → **첫 전투**. 지도는 첫 승리 뒤 `battle_scene_match_flow_driver.gd:537-546
  _try_start_tower_ascent_vertical_slice → tower_ascent_flow_runtime.begin_vertical_slice` 에서 처음 열린다(PHASE_ROUTE_AIM).
- 새 런은 `_prepare_tower_ascent_vertical_slice`(:518) → `prepare_vertical_slice_combat`(`tower_ascent_flow_map_progress.gd:49`)로
  곧장 `PHASE_COMBAT`; 그래프 빌드가 1층을 이미 revealed 로 표시(:566-570). 1층 제목은 표시 전용 인트로 창
  `tower_ascent_flow_runtime.gd:38-41`(`_run_intro_title_start_sec`, revealed_floor ≤ 1)에서 **첫 전투 뒤 지도가 열릴 때** 나온다.
  `floor_reveal_state.begin_if_needed` 는 2층부터(:882-885).
- 씰: `tower_start_card_smoke`(:1056-1091 부트 워밍업/토큰/서막 우선), `stage1_han_miryang_prologue_smoke`, `stutter_h_rev2_transition_smoke`,
  `stutter_b_boot_warmup_smoke`, `tower_ascent_vertical_slice_smoke`(:468-519 시작 카드 결과, :756 "prepared combat resolution must not
  activate the map over victory loot", :796, :822), `tower_ascent_run_state_smoke`, `floor_one_boss_identity_smoke`.

설계 목표:
1. 새 런: 시작 카드 → 서막 → **지도(1층 노드 그래프) 표시 + 1층 제목 리빌**(`begin_visible_animation` 계약: 검은 막 아래에서 소모
   금지, FB2-9) → 플레이어가 첫 노드를 고르고 경로 발사 → 도착 노드가 전투면 전투 진입, 비전투면 해당 모달.
2. 1층 제목은 이 지도 첫 표시에서 **정확히 1회**(`tower_floor_entry_title_production_smoke` 의 1회 표시 계약을 1층으로 확장).
   기존 표시 전용 인트로 창(:38-41)은 이 경로로 통합하거나 제거(이중 표시 금지).
3. 서막 BGM 브릿지(:54)는 지도 BGM(`tower_node_bgm_controller`/지도 진입 전환 FB16 B)으로 자연스럽게 넘어간다. 첫 전투 BGM 은
   노드 진입 시.
4. 시작 카드 결과 기록(`tower_ascent_vertical_slice_smoke:468-519`)·부트 워밍업 순서·서막 입력 우선 계약은 불변.
5. 첫 노드가 전투가 아닐 수도 있게 그래프가 허용하면 그대로 따른다(1층 첫 열이 전부 전투인지 로스터/그래프에서 확인해 보고).

지시:
1. `begin_stage_landing_intro` 의 서막 완료 훅에서 `stage_landing_intro`/볼 스폰 대신 지도 진입(`begin_vertical_slice` 계열의
   "첫 방문" 변형)으로 분기. 지도 → 노드 도착 → 전투 진입은 기존 MAP_TRANSITION → 전투 준비 경로(`prepare_vertical_slice_combat`
   의 도착 노드 버전)를 그대로 쓴다. 새 오케스트레이션은 `main.gd` 가 아니라 기존 소유 모듈에 둔다.
2. 새 런 첫 지도의 모달 게이트·물리 차단·입력 라우터(시작 카드 → 서막 → 지도) 순서를 `battle_scene_modal_gate_controller.gd:162-172`
   와 인트로 프레임 컨트롤러에 반영. 프리웜: 지도 자산이 첫 전투 전에 필요해지므로 부트 워밍업 플랜에 지도 오버레이/노드 배경
   프리웜이 포함되는지 확인(콜드 진입 스톨 측정, GRT-042).
3. 씰: `tower_ascent_vertical_slice_smoke` 신규 레그 — 새 런에서 서막 완료 → `is_map_overlay_active`/ROUTE_AIM, 1층 제목 starts==1·
   duration≈2.0·obscured 0, 첫 노드 선택 → 전투 진입 → 승리 → 기존 흐름 회귀 없음. :756 레그는 의미 유지(승리 전리품 위 지도 미활성).
   `tower_start_card_smoke`·서막 씰·`floor_one_boss_identity_smoke` GREEN. 역방향: 분기 제거 시 신규 레그 RED.
4. 실창 캡처 3장: 서막 직후 지도+1층 제목, 첫 노드 선택 발사, 도착 후 전투 진입. 로그 SCRIPT ERROR 0.

## 공통
표준 게이트 전체, CI/pre-push 락스텝. C2 는 흐름 변경이라 `stutter_h_rev2_transition_smoke`·부트 워밍업 씰과 F5 진입(EF-3)이
깨지지 않는지 함께 확인.

## 보고
C1 표(상수·초기값 결정·실플레이 간격), C2 흐름도(모듈/함수 순서), 씰 정/역 라인, 캡처, 브랜치 tip SHA·접촉 경로.
