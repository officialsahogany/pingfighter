# 자동저장 득점 프레임 회귀 수리 후보

대상: `frame_cost_regression_20260911_codex_handoff.md` 절 2.
기준 HEAD: `127f8260b6bfecbf8bacb1e46ecd25471d22d6fb`.
격리 브랜치: `codex/score-checkpoint-defer-20260911`.
격리 트리: `D:/codex_tmp/bosspong_score_checkpoint_defer_20260911`.
본 트리 편집·착지·푸시 없음. 사용자 지시에 따라 11경로를 격리 브랜치에
커밋하여 보존하며, 착지는 관제탑 소유다.

**기능 게이트 통과, 착지 준비. 성능 검증은 착지 후 P1 소유.** 양성 smoke 3회는 모두
`PASS=1 FAIL=0`, 래퍼 exit 0이다. 불씨 OFF/ON, 새 프로세스 왕복,
실패/폐기/종료 계약을 확인했다. 성능 반복 측정은 아직 0개다.

## 구현과 경계

생산 호출 경로는 `match_score_event_controller.handle_score_event`의 마지막
accepted edge → `tower_combat_checkpoint_gate.accepted_score`다. 지정된
`battle_scene_match_event_driver`의 호출은 진입·복원 준비이며, 득점 시 큰
동기 비용의 직접 소유자는 체크포인트 게이트였다. 원래 게이트는 이 자리에서
빌드 캡처, 전체 `export_snapshot`, 소유자 이미지, 기반 저장본 깊은 복사,
fingerprint, `request_snapshot`의 참조 검사·깊은 복사까지 수행했다.
디스크 쓰기와 최종 인코딩은 이미 S2 워커에 있었다.

득점 시에는 run/node/stage/점수와 sequence, 시간, 참조만 기록한다.
기존 코디네이터의 단일 캡처 슬롯이 이를 소유한다. 정상 실행에서
`Engine.get_process_frames()`가 득점 프레임을 넘기 전에는 반복 `poll()`도
캡처를 실행하지 않는다. 다음 프레임의 서브 대기 중 전체 live image를
메인 스레드에서 함께 캡처한 뒤 기존 `request_snapshot`을 발행한다.
워커는 계속 데이터 전용이며 live Godot 소유자를 읽지 않는다.

캡처를 미룬 구간도 dirty이며 기존 점수판 결과를 잠근다. 이전 점수의 durable
receipt로 새 서브를 열 수 없다. run/node/stage/점수가 달라지면 캡처를 거절한다.
소모·경제·RNG·점수 이미지는 지연된 한 캡처 호출에서 함께 생성한다.
일반 COMBAT/ROUTE_AIM의 persistable export 제한은 유지했다.

10초 실패 예산, 재시도, 명시적 저장 없이 계속, 실패 모달, 입력 전달,
실제 durable 뒤 결과 1회 해제는 유지한다. 새 상태 `capture_pending`은
코디네이터 상태에 별도로 표시하며 기존 `pending_count`는
스냅샷 대기 슬롯 0/1의 의미를 유지한다.

`request_delete`는 캡처 슬롯을 먼저 취소한 뒤 기존 직렬 세대 barrier를
발행한다. reset/복원 준비도 슬롯을 취소한다. 정상 종료는 admission을 닫기
전에 캡처를 배출하고 기존 bounded drain을 사용한다. 오버레이 teardown도
소유자가 살아 있을 때 이를 배출한다. **즉시 종료는 예외적으로 득점과 같은
프레임에 캡처할 수 있다.** 저장 누락 없이 종료하려는 경로이며 정상 플레이의
프레임 지연을 우회하는 호출은 아니다.

진행 중이던 한 랠리의 재시도는 남는다. 이미 확정된 여러 실점과 불씨를
되살리는 문제를 막는 정책이지, 강제종료 악용을 완전히 없애는 정책은 아니다.

## 검증

기능 검사 시간은 성능 수용값이 아니다.

| 검사 | 결과 | 래퍼 exit | 증거 로그 |
|---|---|---:|---|
| S2 비동기 저장 + 새 캡처 큐 | 241 assertions, failures=[]; PASS=1 FAIL=0 | 0 | `s2_final.log` |
| S5 불씨 OFF | write 76 + read 158 + wait 181 + supervisor 16 = 431, failures=[] | 0 | `s5_off_sealed.log` |
| S5 불씨 ON | write 76 + read 158 + wait 181 + supervisor 16 = 431, failures=[] | 0 | `s5_on_sealed.log` |
| 즉시 캡처 역검사 | 의도한 RED, 새 단언 14개 실패 | 1 | `s5_inline_reverse.log` |
| 접촉 경고 검사 | 8/8, warnings 없음 | 0 | `warning_sealed.log` |
| headless load | graceful shutdown terminal, load passed | 0 | `load_sealed.log` |
| 커밋 전 diff check / allowlist / index | 11개 경로, staging 전 index 비어 있음 | 0 | `candidate_manifest.json` |

- 기존 S2 씰에 다음 프레임 실행, 반복 poll, 삭제 완료 뒤 늦은 콜백,
  즉시 종료·씬 종료 배출, reset 취소를 추가했다. 실제 private disk를 사용한다.
- 기존 S5 씰의 write/read/wait와 불씨 OFF/ON을 유지했다. 실제 accepted score
  경로에서 같은 프레임 요청 0회와 다음 프레임 요청 1회를 확인한다.
- S5 실제 게이트에서 노드·스테이지·점수 변경, reset, 즉시 drain,
  삭제 후 늦은 poll/retry를 검사한다. 파괴적 검사는 별도 private slot을 쓴다.
- `S5_DEFER_REVERSE=inline`은 fixture 코디네이터만 즉시 캡처로 되돌린다.
  새 회귀 단언이 실제 실패하는지 확인한다. 제품 코드에 역검사 토글은 없다.
- 새 프로세스의 priority를 BelowNormal로 확인하도록 S5 supervisor를 보강했다.
  모든 wrapper 출력과 child exit, terminal은 외부 증거 폴더에 남긴다.

## 성능: 반복 측정 미실행

사용자는 별도 레인 측정을 기다리지 말고 지금 격리 커밋을 보존하도록 지시했다.
성능 검증은 배치 P1이 착지 후 한 번 측정하는 것으로 대체한다. 이 후보의
새 성능 레그는 0개다. `performance_accepted=false`. 개선 폭은 미확정이다.

S5 본 기능 세션도 `tower_combat_checkpoint_gate.gd`를 수정하고 있으므로
착지 시 관제탑의 3-way 병합이 필요하다. 이 후보는 득점 비용 지연과 그에
필수적인 대기·취소·종료 배출만 포함하며, 다른 S5 로직을 추가로 수정하지 않는다.

제공 로그와 기존 `D:/tmp/live_play_20260910_loadout/label_cost.py`를 직접 재실행했다.
stage 1,2,3의 유효 창은 어제 265개, 오늘 354개였으며 인계 수치를 재현했다.

| 동일 라벨 | 제공 어제 | 제공 오늘 | 후보 반복 측정 |
|---|---:|---:|---|
| `physics.score_event.match_flow_driver` | 0.264 ms | 1.437 ms | 미실행 |
| `physics.score_event.match_flow.controller` | 0.149 ms | 1.260 ms | 미실행 |

이는 기존 로그의 재분석이며 이번 후보의 전후 실험 결과가 아니다. 제공된
5.11% → 27.68% 더블링 창 비율도 후보 개선값으로 쓰지 않는다.
관측된 레그 간 편차 0.424 ms를 유지하고, 관제탑이 정한 같은 로드아웃·렌더러·
해상도·동일 라벨로 반복 전후 레그를 수집해야 한다. M1의 `n>=100` 및 기존
메타 창 제외 규칙과 더블링 창 정의를 그대로 사용하고 단일 레그로 확정하지 않는다.

## 증거와 변경 범위

증거 루트: `D:/tmp/score_checkpoint_defer_20260911/`.
격리 캐시는 오류에서 확인한 리소스만 원본·`.import`·생성물 SHA256을 대조하여
복사했다. 본 트리/에디터 캐시 수정이나 headless import는 하지 않았다.
초기 캐시 누락, 검사 fixture 및 로그 디렉터리 경합의 중간 실패는 별도 로그에
보존하며 최종 GREEN으로 소급하지 않는다.

변경 allowlist는 런타임 3개, 검사 5개, 문서 3개, 총 11개다.

1. `godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd`
2. `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
3. `godot/scripts/tower_ascent/tower_combat_save_overlay.gd`
4. `godot/tests/support/tower_combat_capture_queue_fixture.gd` (신규)
5. `godot/tests/support/tower_combat_checkpoint_fixture.gd`
6. `godot/tests/support/tower_combat_wait_fixture.gd`
7. `godot/tests/tower_combat_checkpoint_smoke.gd`
8. `godot/tests/tower_ascent_run_save_async_smoke.gd`
9. `docs/godot_port_architecture.md`
10. `docs/godot_module_ownership_ledger.md`
11. 본 보고서

점수 컨트롤러, 점수판, 지정 match-event driver, 저장 스키마/codec/store/worker는
편집하지 않았다. 시각 요소 변경이 없어 별도 Vulkan 픽셀 수용 대상은 아니다.
