# 지시문 수리R1 — 타워 수련 스냅샷 복원 결함 (Codex)

발행: 관제탑 2026-09-04. 격리 워크트리 신규
`codex/repair-r1-training-snapshot-20260904`. **금지**: 본 트리 편집·통합·푸시.
자기 브랜치에 커밋한 뒤 보고하라. 기준은 착수 시점 최신 HEAD.

⚠ D: 여유가 부족하다. 워크트리는 C: 를 쓰고, 희소 체크아웃을 만들지 마라.
이번 건은 자산이 아니라 로직이므로 완전 체크아웃이 필요하다. 희소 트리에서는
자산 누락으로 전 스모크가 컴파일 단계에서 죽어 진단이 불가능하다(이번 세션 실측).

## 이건 건의문서 항목이 아니다

사용자 요청 구현이 아니라, 관제탑이 배치 검증 중 발견한 **기존 결함 수리**다.
저장하고 다시 불러오면 수련 진행도가 복원되지 않는다. 표시 문제가 아니라
**진행도 소실**이라 실사용 피해가 있다.

## 증상 — HEAD 에서 재현되는 RED

`res://tests/tower_ascent_training_node_smoke.gd` 가 복원 계열 단언 6건으로 실패한다.

```
ERROR: stable training snapshot must restore
ERROR: restored training offers must match byte-for-byte
ERROR: storage-node snapshot must restore
ERROR: snapshot restore must preserve the completed storage-offer node gate
ERROR: legacy six-card storage-offer snapshot must restore
ERROR: legacy v2 offer must migrate without losing its storage presence
```

**귀속은 이미 끝났다.** 관제탑이 EG(수납술 노드 스코프) 4파일을 HEAD 로 되돌린
격리 측정에서도 같은 계열로 7건 실패했다. EG 이전부터 있던 결함이며 최근 배치
어느 것도 원인이 아니다. EG 착지본은 오히려 1건 적다.

## 소유자 단서

- 스냅샷 쓰기/읽기: `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd`
  - 쓰기 `:390-391` — `generated_training_offers`, `training_history`
  - 읽기 `:74-79` — 같은 두 키를 복원하고 `node_resolution_id` 를 `_resolution_ids` 에 재등록
  - `:151` — `training_timing_roll_count`
- 상태 보유: `godot/scripts/tower_ascent/tower_ascent_flow_state.gd:167`
  (`_training_history` 선언), `:373`(런 리셋에서만 clear)
- 수련 게이트 소비: `godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd`

**키 자체는 존재한다.** 그런데 첫 단언이 "must restore" 이므로 `restore_snapshot`
이 **false 를 반환**하는 형태다. 데이터 불일치가 아니라 복원 자체가 거부되고
있을 가능성이 높다. 거기서부터 파라.

## 지시

1. **먼저 왜 false 인지 특정하라.** `restore_snapshot` 의 거부 분기를 전수
   확인하고, 어떤 조건에서 걸리는지 보고에 적어라. 추정으로 고치지 마라.
2. 원인을 고친 뒤 6건이 모두 GREEN 이 되는지 확인하라. **일부만 통과시키고
   나머지 단언을 지우는 수리는 반송 대상이다.**
3. 레거시 마이그레이션 2건(`legacy six-card`, `legacy v2`)은 구 세이브 호환
   경로다. 구 세이브를 못 읽게 만드는 수리는 안 된다.
4. EG 가 방금 바꾼 계약을 존중하라 — 수납술 제한은 **런 1회가 아니라 현재
   수련장 1회**다(착지 `8c47a4eee` 이후). 복원도 그 계약대로 노드 게이트를
   되살려야 한다. 런 단위 게이트로 되돌리지 마라.

## 씰

- 위 6건이 GREEN.
- **역방향**: 수리를 되돌린 사본에서 그 6건이 다시 RED. 공허 GREEN 이 아님을
  증명하라.
- 저장 → 복원 후 **수련 횟수·비용 등차·노드 게이트**가 저장 시점과 같은지
  단언(진행도 소실이 이 항목의 본질이다).
- 새 테스트를 추가하면 CI·pre-push **각 1회** 등재하고 락스텝을 깨지 마라.

## 범위 밖

- 수련 카드 누적값 문구(FB20-19 계열 7로케일 RED)는 이번 범위가 아니다.
  같은 파일을 만지더라도 그 단언은 건드리지 마라. 별도 수리로 뺀다.
- 하이라이트 frame-lane 재프리웜 RED 도 별건이다.

## 게이트

표준 전체. `.gd` 편집마다 `run_warning_scan.ps1 -Paths`,
`run_headless_load_check.ps1`, `git diff --check`, 접촉 오너 스모크.
저장/불러오기 경로라 실창 확인이 유효하다 — 수련 후 저장, 재진입, 상태 유지를
캡처로 보여라.
