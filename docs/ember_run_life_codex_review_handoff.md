# 불씨 배치 1 — 코덱스 착지 전 리뷰 전달

- 리뷰 대상: `codex/ember-run-life-rules-20260907`, tip `c14b40e36`, 기준 `1bf183cbc`.
- 판정: **착지 보류. 아래 저장·회귀 검증, 페이즈 종료 정책, 병합 충돌 보완 후 재검토.**
- 이 문서는 위 tip의 리뷰 결과다. 코드 수정·착지·병합본 실행 검증은 하지 않았다.

## 동의

1. 판정 일원화: `battle_scene_match_flow_driver.gd:226/385/494` 교체 확인. loot/show/ball의 대소 비교는 질의 API가 없는 객체의 fallback.
2. 층 전환 +2: 이력 + 단조 층값의 중복 방지 구현 동의 (`godot/scripts/tower_ascent/tower_ascent_run_state.gd:434`).
3. 승자의 여유: 25% 예약, 필수 무공 자리 보존, 새로고침 시 구매 가능 여부 재조회 동의.
4. 컨티뉴: 불씨 모드의 보유량 무관 차단, 복원 주입·번들 지급 0 처리 동의.

## 필수 보완

### 1. [P1] 기존 저장 스모크 2개 회귀

- `godot/tests/tower_ascent_snapshot_recovery_smoke.gd:164`
- `godot/tests/tower_event_combat_lifecycle_smoke.gd:247`
- 직접 실행: **기준 PASS 2 / 후보 기본값 FAIL 2 / 후보 불씨 플래그 off PASS 2**. 둘 다 CI/pre-push 등록 항목이다.
- 원인: 기존 테스트가 보석 컨티뉴를 기대한다. 기존 단언은 off 픽스처로 보존하고 on 레그를 추가할 것.
- 신규 `ember_run_life_rules_smoke.gd:303/322`는 RunState만 복원한다. ROUTE_AIM 스냅샷은 FlowOwner의 안정 경계 검사도 통과하지 못한다.
- **지도 전환·노드 모달·정산·이벤트 전투** 각각에서 `export_persistable_snapshot → 새 FlowOwner.restore_snapshot → 진행 재개`를 검증할 것. 현재치·최대치·층값·지급 이력·카드 구매 횟수/이력 유지와 층 +2 재지급 방지 포함.

### 2. [P2] 2불씨 페이즈 종료 정책·검증

- 환산 산술은 맞다: 2불씨에서 기존 임계 3은 첫 득점, 4/6/7은 종료 득점.
- README의 “각 소유자의 종료/리셋 경계를 따른다”만으로 실제 처리 순서는 확정되지 않는다.
- `stage2_arachne_boss_state.gd:226`은 종료 득점에도 rage_pending을 예약하며, `stage4_ponk_runtime_coordinator.gd:121`은 종료 여부를 전달하지 않는다. **종료 후 오발동을 재현한 것은 아니다.**
- 수치 재튜닝은 보류하되, 보스별 종료 우선·신규 페이즈 예약/실행 허용 여부를 명시할 것. 권장: 종료 득점에서는 새 페이즈 예약/실행 금지.
- 2불씨 마지막 득점 → 결과 화면 → 다음 전투까지 pending/FX 정리 검증 필요. 현 생산 상태 테스트는 3불씨 퐁크 맵·아카무 각성만 확인한다 (`ember_run_life_rules_smoke.gd:220`).

### 3. F 수정5·R1 통합

- F `dad7875e8`: driver의 round restart 변경과 불씨의 승리 질의 3헝크는 직접 충돌하지 않음. R1 `9fbdb1a3b`은 driver 무변경.
- 각각 `git merge-tree` 확인: F는 `godot/tools/run_stutter_f_probe.ps1` 충돌. **SamplesOnly + ember_rules 옵션 모두 보존**, 레인 검사 중복 정리.
- R1은 `godot/scripts/tower_ascent/tower_ascent_map_generator.gd`와 소유권 원장 충돌.
- 불씨의 `seed_node_embers()`(`map_generator.gd:242`)를 **R1 realm 분리 후, 캐시 공개 전**으로 이관. R1 캐시 입력(`:72`)에 불씨 플래그도 반영하여 on/off 결과 혼용 방지. 캐시 반환 때마다 재배정하지 말 것.
- 통합 후 판정 3:4 → 보상 → 다음 전투, 층 +2, 맵 불씨 고정, F/R1 관련 게이트와 CI/pre-push 목록 일치 재확인.

검증 참고: 신규 불씨 스모크 PASS, 기준→후보 `diff --check` PASS. 전체 CI 통과나 병합본 실행 통과를 의미하지 않는다.
