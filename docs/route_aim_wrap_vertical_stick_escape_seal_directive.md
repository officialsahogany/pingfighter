# 노드 경로 무제한 wrap — 수직 고착 탈출 씰 승격 (관제탑, 2026-09-04)

발행: 관제탑. 기준 HEAD = 하단 무제한 wrap 착지 커밋.
격리 워크트리 신규 `codex/route-wrap-escape-seal-20260904`.
**금지**: 본 트리 직접 편집·통합·푸시. 보고 후 대기.

## 왜 필요한가

하단 무제한 wrap 착지로 경로 선택의 종료 조건은 **물리적 노드 명중 단일 경로**가
되었다. 비행 예산도 자동 회수도 없다. 따라서 "모든 합법 발사는 유한 시간에
노드를 맞힌다"가 **소프트락을 막는 유일한 불변식**이다.

후보 세션은 합법 발사 4,096개를 전수 측정해 최대 3.267초 내 탈출을 확인했고,
그 근거로 최소 |vx| 클램프를 넣지 않았다. 관제탑은 그 판단 자체는 수용한다.

문제는 **그 측정이 저장소에 남지 않았다**는 것이다. 착지 워크트리 전수 검색
결과 하네스·로그·씰·미추적 파일이 모두 0건이다(`4096`/`3.267`/`escape`/
`vertical_stick` 4축). 즉 지금 이 불변식은 **회귀 방어가 없다**. 다음 중
어느 것이라도 조용히 불변식을 깨뜨릴 수 있다.

- `TEMP_ROUTE_AIM_MIN/MAX_DEGREES`(현재 ±55.0) 또는
  `TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND`(411.0) 변경
- `_normalize_route_bounce_velocity` 의 속도 정규화 규칙 변경
- 바람 정책(`TowerAscentRouteWindPolicy`) 세기·방향 분포 변경
- 노드 배치 생성기 변경으로 세로 통로가 넓어지는 경우

## 지시

1. **탈출 씰을 CI 등재 스모크로 승격**하라. 위치는
   `godot/tests/tower_ascent_route_wrap_escape_smoke.gd` 를 권장한다.
   픽스처 비행 경로(`_update_fixture_flight`)를 써도 좋으나, 각도·속도·바람·
   노드 배치는 **생산 튜닝에서 파생**하라(하드코딩 금지 — 단, 기대 상한값
   자체는 항진명제 회피를 위해 리터럴로 박아라).
2. **표본 공간을 문서화하고 단언하라.** 최소 요구:
   - 각도: `TEMP_ROUTE_AIM_MIN_DEGREES`~`MAX_DEGREES` 전 구간 균등 표본
     (후보가 쓴 4,096개 이상). 표본 수를 상수로 노출하라.
   - 바람: calm 포함 전 세기·양방향.
   - 노드 배치: 선택지 1개·2개·3개 이상 각각.
3. **적대 표본을 반드시 포함하라.** 균등 표본만으로는 부족하다.
   - `0.0°`(정확히 수직) × **calm 바람** × 노드가 그 x 열에 없는 배치.
     이것이 이론상 유일한 영구 고착 후보다. 탈출하면 그 근거를,
     탈출하지 못하면 **최소 |vx| 클램프가 필요하다는 반증**을 보고하라.
   - `±0.01°` 근수직 2종(부호 양쪽).
4. **상한 단언**: 각 표본의 탈출까지 경과 시간 ≤ 상한(후보 측정 3.267초에
   여유를 둔 리터럴, 예 `5.0`). 최댓값·표본수·최악 표본의 각도/바람을
   터미널 라인으로 출력하라(`route_wrap_escape: samples=N max_sec=X ...`).
5. **역방향 RED**: 최소 |vx| 클램프를 넣지 않은 현행에서 통과하고,
   `_wrap_route_ball_from_bottom` 을 "속도 x 성분을 0으로 만드는" 사본으로
   바꾸면 RED 가 되는지 확인하라. 공허 GREEN 이 아님을 그 RED 로 증명하라.
6. CI(`.github/workflows/godot-ci.yml`)와 pre-push
   (`godot/tools/run_pre_push_checks.ps1`) **양쪽에 각 1회** 등재하라.
   현행 락스텝(둘 다 1회)을 깨지 마라.

## 하지 말 것

- 사용자 확정 사양을 되돌리지 마라: 비행 예산·자동 회수·랜덤 노드 선택(AD-2)은
  폐기됐다. 탈출 보장은 **씰로** 하는 것이지 종료 조건을 되살려서 하는 게 아니다.
- 측정 결과가 나쁘다고 임의로 클램프를 넣지 마라. 반증이 나오면 **보고하고
  사용자 판정을 받아라**(고착이 실재하면 최소 |vx| 클램프 값도 사용자 확정 대상).

## 참고

- 구현 소유자: `godot/scripts/tower_ascent/tower_ascent_route_serve_runtime.gd`
  (`_wrap_route_ball_from_bottom`, `_normalize_route_bounce_velocity`)
- 사양 정본: `docs/route_aim_ball_wrap_unlimited_directive.md`
- 원장 계약: `docs/godot_module_ownership_ledger.md` (wrap 소유 문단)
