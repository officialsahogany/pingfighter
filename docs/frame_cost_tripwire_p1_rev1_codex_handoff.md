# 배치 P1 rev1 — 측정 레그를 나이틀리 전용으로, pre-push·CI 는 결정적 부분만

관제탑: `bosspong-c4`. 발행 2026-09-11. 대상 후보 `6c63a98b1` (`codex/frame-cost-p1-20260911`).
**반송.** 같은 브랜치 위에 rev 커밋으로 제출하라. 본 트리는 편집하지 마라.

## 반송 사유 — 착지하면 푸시와 CI 가 즉시 영구 차단된다

후보는 `run_stutter_m3_leg.ps1 -FrameCostGate` 를 pre-push·나이틀리·CI 세 곳에 락스텝으로
배선했다. 이 진입점은 `PINGFIGHTER_P1_RUN_CONFIG` 가 없으면
`FRAME_COST_P1_BLOCKED exit=2` 를 내고, 세 호출자 모두 0 이 아니면 throw 한다.

- pre-push 는 수동 래퍼가 아니다. `.git/hooks/pre-push` 가 `godot/` 를 건드린 푸시마다
  `run_pre_push_checks.ps1` 을 자동 실행한다. 착지 즉시 **모든 godot/ 푸시가 막힌다.**
- CI 는 `windows-latest` 다. GPU 도 레인도 없고 상한은 이 기계의 Forward+ 3840x2160 값이다.
  계약서 139~142행이 스스로 "CI·로컬 나이틀리에는 이 조건이 없다"고 적었다. 그러면 CI 는
  영구 RED 다.
- "BLOCKED 는 skip 이 아니다"는 원칙은 옳다. 그러나 **영원히 BLOCKED 인 게이트는 신호가 0**
  이고, 그 사이 푸시를 막는 비용만 남는다. 계약서는 배정 방식을 관제탑에 넘겼으니
  여기서 정한다.

## 관제탑 결정

1. **pre-push 와 CI 는 결정적 부분만 돈다.** `test_frame_cost_p1.py` 수치 반증과
   `frame_cost_p1_context_smoke.gd` 만. 두 목록은 락스텝을 유지한다. 측정 레그 호출은
   두 진입점에서 제거한다.
2. **측정 1레그는 나이틀리 전용이다.** 나이틀리가 창을 **스스로 발급**한다.
   - `manage_stutter_s57_lane.ps1` 로 레인을 획득한다(GUID 토큰·`lane_owner.json`).
     손으로 플래그를 쓰는 경로는 만들지 마라(N3 계약).
   - source receipt·`evidence_root`·`contract_path`·`tag`·`project_path` 를 채운 run config
     를 생성해 `PINGFIGHTER_P1_RUN_CONFIG` 로 넘긴다. evidence 는 밤마다 새 tag 다.
   - `finally` 에서 반드시 반납한다. 반납 실패는 그 자체로 나이틀리 RED 다.
3. **BLOCKED 는 나이틀리 "미완 체크포인트"다.** 레인 점유, 에디터 실행(S57 admission 거부),
   config 생성 실패면 `exit 2` 를 미완으로 기록하고 **나머지 스텝은 계속** 돈다.
   미완은 PASS 가 아니며 다음 밤 재시도다. `exit 1`(상한 초과·INVALID) 만 나이틀리 RED 다.
   이미 있는 `Set-NightlyIncompleteCheckpoint` 를 그대로 쓰되 throw 로 나이틀리 전체를
   끊지 마라.
4. **상한·정책 json·분석기·수치 반증·문서는 그대로다.** 상한 변경 없음. 정책의
   `change_rule` 도 그대로.
5. `py -3.12` 하드코딩은 `py -3` 로. 3.12 전용 기능이 없다면 버전을 못박을 이유가 없다.
   CI 는 `python` 그대로.

## 상한 여유에 대한 기록 (요구 아님)

보정 3레그 최대 대비 여유는 playfield 0.19ms·pillar 0.24ms·flow 0.49ms 다. 정상 레그는
통과한다. 다만 후보의 경합 재측정은 playfield 3.150 으로 상한 3.170 에 0.02ms 다.
그래서 측정 레그는 **무경합 레인에서만** 의미가 있고, 그것이 나이틀리 전용의 이유다.

## 씰

- pre-push 를 run config 없이 실행 → 결정적 스텝만 돌고 exit 0. 측정 레그 호출 0회를
  로그로 단언한다.
- 나이틀리를 레인 점유 상태로 실행(픽스처 경로의 플래그·**실제 레인 플래그 금지**) →
  미완 체크포인트 기록·나머지 스텝 진행·최종 exit 가 RED 가 아님을 단언한다.
- 나이틀리를 레인 자유 상태(픽스처)로 실행 → run config 생성·레그 1회·`finally` 반납
  (플래그 부재·`lane_owner.json` 부재)을 단언한다.
- 레그 RED(픽스처로 상한 초과) → 나이틀리 RED 를 단언한다.
- 각 씰의 역방향 레그를 붙여 값이 결함 축에서 실제로 움직이는지 확인하라.

## 착지

격리 브랜치 `codex/frame-cost-p1-20260911` 위에 rev 커밋. 본 트리 편집 금지.
게이트는 접촉 파일 경고 스캔, headless load, 관련 씰, `git diff --check`.
시험 중 실제 레인 플래그를 건드리지 마라. 다른 배치가 측정 중일 수 있다.
