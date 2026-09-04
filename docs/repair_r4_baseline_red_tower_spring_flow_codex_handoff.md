# 지시문 수리R4 — 본 트리 선재 RED 4종 (타워 흐름·샘터) (Codex)

발행: 관제탑 2026-09-05. 격리 워크트리 신규 `codex/repair-r4-baseline-red-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고. 기준은 착수 시점 최신 HEAD.
⚠ **완전 체크아웃 필요**(희소 트리는 스모크가 컴파일 단계에서 죽는다). 새 트리는
`.godot/imported` 가 비어 headless 가 RED 다 — 형제 트리에서 임포트 캐시를 복사(robocopy)해
씨딩하라. 에디터가 열린 본 트리에서 `--import` 금지.

## 대상 — CF 착지(b5d3154ac) 때 ON/OFF 토글로 "후보 무관·본 트리 선재"로 확정된 4건

각각 **먼저 원인을 특정해 보고**하고 고쳐라. 단언을 지워 GREEN 을 만드는 수리는 반송이다.
기대값을 바꿀 때는 왜 그 값이 정답인지 생산 수식·정본 커밋으로 근거를 대라.

### 1. `tower_ascent_flow_owner_refactor_smoke`
- 단언: `tower_ascent_flow_runtime.gd` ≤ 500줄, `tower_ascent_flow_state.gd` 의 `.new()` == 19.
- 실측(HEAD 348dc6c55): runtime **785줄**, state `.new()` **35**.
- 이 씰의 의도는 "퍼블릭 흐름 소유자는 facade 크기를 유지하고, 공유 의존은 eager 필드"다.
  285줄 초과와 `.new()` 16개 증가가 정당한 착지분의 누적인지, 분리해야 할 덩어리인지
  `git log -L`/blame 으로 갈라 보고하라. 원칙: **씰의 의도는 유지**한다. 상한을 800 으로
  올리는 식의 수리는 근거(어느 커밋이 왜 넣었는지, 왜 분리가 불가한지) 없이는 반송.
  분리가 맞으면 오너 모듈로 빼고 `docs/godot_module_ownership_ledger.md` 에 기록하라.
  `.new()` 19→35 는 eager 의존이 늘어난 것이면 씰 숫자를 정본으로 갱신하되 목록을
  씰에 명시하라(숫자만 바꾸지 말 것).

### 2. `tower_guardian_spring_chosik_bridge_smoke` — 종료 시 누수
- `55 RID allocations of type DummyTexture leaked` / `204 resources still in use` (headless).
- 테스트 자체가 `.new()` 10회, `free/queue_free` 0회다. 픽스처 정리 부재인지 생산 코드가
  `_notification(PREDELETE)`/`tear_down` 에서 텍스처를 놓지 않는 것인지 가르라.
  생산 누수면 고치고, 픽스처 누수면 픽스처를 고친다. 수리 후 `--verbose` 로 잔여 0 확인.

### 3. `tower_guardian_spring_rest_card_adapter_smoke` — 모닥불 메뉴 3단언
- "the second RPG activation must open the campfire menu" / "exactly its three forced choices" /
  "card top corner must share rendered hit geometry"(`:351`·`:359`·`:361`).
- 피드백17-W(모닥불) 착지 이후 어댑터 계약이 바뀐 것인지, 어댑터가 실제로 깨진 것인지
  실창에서 모닥불을 두 번 열어 확인하라. 세 번째 단언은 GRT-022(그린 자리≠클릭 자리)
  계열이니 픽셀 좌표로 검증하라.

### 4. `tower_guardian_spring_stage2_smoke` — 수련 4% 기대
- `:226` "prayer +6 percentage points and amplified 4% training must compose to +12.8%" →
  `get_player_speed_multiplier()==1.128`.
- EB rev1(e0783a035)이 유운보 수련을 **3%** 로 확정했으므로 4% 전제가 낡았다. 기대값은
  생산 수식(`runtime_perk_state.get_player_speed_multiplier`)에서 3%·mastery 1.7·기도 +6pp 로
  **도출**해 적고, 도출식을 주석으로 남겨라. 1.128 을 손으로 1.111 로 바꾸는 식은 반송.

## 범위 밖
- PSO 씰 2종 RED(미추적 WIP 셰이더 `player_rain_wetness`·`vfx_forge_preview` 미선언)는
  소유자 판정 사안이다. 건드리지 말고 보고서에 "소유자 필요"로만 적어라.
- 하이라이트 frame-lane(수리R3)·`warp_gate_port_smoke` 더티판·`smasher_warp_gate_presentation_smoke`
  미추적판은 타 WIP 다. 손대지 마라.

## 게이트
표준 전체. 4종 + 접촉 오너 스모크, `.gd` 편집마다 경고 스캔 `-Paths`, headless, `git diff --check`.
각 수리의 **역방향 RED**(수리 되돌린 사본에서 해당 단언만 RED). CI·pre-push 등재 변경 시 락스텝.

## 보고
4건 각각: 원인 / 수리 / 정·역 터미널 라인. 분리 리팩터가 있으면 이동 표(원 파일→새 오너).
