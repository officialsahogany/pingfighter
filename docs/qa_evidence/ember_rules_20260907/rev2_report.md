# 불씨 배치 1 rev2 — 저장·종료 페이즈·R1

대상은 `codex/ember-run-life-rules-20260907` 격리 후보다. rev1 부모는
`fd1575e7b4314a0c23cee0d03cf513ba6f079c27`, R1 병합 기준은
`b1aa3b84adf9f7c56a4bc9774245d0277c465b70`이다. 본 트리 편집·착지·푸시는 하지 않는다.
F 수정5 이후 최종 착지는 관제탑이 수행한다. 출처별 파일 해시와 검증 로그의
줄 번호는 [rev2 receipt](rev2_receipt.json)에 고정한다.

## P1: 저장 복원과 불씨 패배

두 기존 씰의 보석 컨티뉴 단언을 삭제하지 않고 환경 변수를 저장·복구하는
off 레그로 유지했다. on 레그는 실제 FlowOwner의 패배 처리를 두 번 호출한
뒤에도 보석 3개를 쓰지 않고 정산에 진입하며, 확인을 두 번 눌러도 종료 콜백은
한 번만 실행됨을 검증한다.

기존 보충 초안은 이벤트 패배 직전에 보석을 0으로 바꿨다. rev2는 그 변경을
제거해, 남은 보석이 있으면 별도 패배 화면 경로로 빠져 FlowOwner의 저장 가능한
정산 상태를 만들지 못하는 결함을 재현했다. 수정은
`tower_ascent_flow_ending_progress.resolve_defeat`의 정산 분기 한 곳이다.

| 씰 | off 레그 | on 레그 |
|---|---|---|
| `tower_ascent_snapshot_recovery_smoke` | `EMBER_SAVE_RECOVERY off legacy_retry=1 gem_spent=1 callback_once=1` | `EMBER_SAVE_RECOVERY on settlement=1 prompt=0 gems_preserved=3 exit_once=1` |
| `tower_event_combat_lifecycle_smoke` | `EMBER_EVENT_LIFECYCLE off retry_prompt=1 gem_spent=1 callback_once=1` | `EMBER_EVENT_LIFECYCLE on settlement=1 prompt=0 gems_preserved=3 exit_once=1` |

각 경계는 `export_persistable_snapshot → 새 FlowOwner.restore_snapshot → 진행 재개`를
거친다. 현재치·최대치·게임플레이 층값·비어 있지 않은 층 지급 이력·카드 횟수/전투
이력을 대조하고 이미 받은 층의 +2 재지급을 거부한다. `ROUTE_AIM`은 저장 불가로 유지한다.
주입한 구 보석은 패배 처리에서 소비되지 않는다. 저장 복원 시 구 보석을 0으로
정규화하는 기존 불씨 이행 정책은 그대로이며, 이를 불씨 필드 보존과 구분해 단언한다.

| 저장 경계 | 실행 표식 | 재개 결과 |
|---|---|---|
| 지도 전환 | `EMBER_RESTORE MAP_TRANSITION full_owner=1 resume=1 repeated_restore=2 floor_once=1 fields=all` | 2층→3층 확정 도착, 새 층 +2 한 번 |
| 노드 모달 | `EMBER_RESTORE NODE_MODAL full_owner=1 resume=event_combat fields=all floor_once=1` | 이벤트 선택 후 전투 진입 |
| 이벤트 전투 | `EMBER_RESTORE COMBAT full_owner=1 resume=victory fields=all floor_once=1` | 동일 encounter의 승리 처리 후 원본 모달 |
| 정산 | `EMBER_RESTORE RUN_SETTLEMENT full_owner=1 resume=exit fields=all continue=0 floor_once=1` | 불씨 0 유지, 정산 확인으로 종료 한 번 |

## P2: 종료 득점 우선

환산 수치와 임계값은 그대로다. 종료된 불씨 전투에서는
`match_score_state.boss_phase_trigger_score`가 -1을 반환하고, 각 소유자가
기존 pending/FX를 정리한다. effects 문맥에도 `match_finished`를 전달한다.
보스별 임계·종료 정책은 [README GRT-053 표](README.md#grt-053--보스-페이즈-환산)에 있다.

쿠로미의 `force_awake`는 점수 임계 질의를 우회하므로 업데이트 앞에서도 종료를
검사한다. 앨리스·테디를 포함해 첫 득점에서 시작한 각성과 파편이 마지막 득점 이후
다시 실행되지 않도록 점수/업데이트 양쪽에서 닫는다.

`ember_run_life_rules_smoke`의 2불씨 경로 10개는 아라크네·두더지·청린귀,
쿠로미·앨리스·테디, 폰크, 테트리서, 아카무, 미노타우로스다. 실제 점수 이벤트와
effects 문맥 → `stage_clear_result_show_state_data.build_show_state` →
`match_reset_controller.reset_for_stage_transition`을 호출해 결과 상태와 다음 전투의
pending/FX를 확인한다. 이는 실제 소유자 호출 검증이며 10보스 전체의 시각 연출 인증은 아니다.

표식: `EMBER_PHASE terminal_score_to_result_to_next=10 effect_context=1 result_show_owner=1 next_reset_owner=1 nonterminal_controls=3`.
미노타우로스 각성은 원래 비활성 scaffold이며, 이번 작업에서 새 기술을 켜지 않는다.

## R1 및 F5 접점

R1의 7번째 생성 단계에서 realm 분리·무결성 검사 이후, 청사진 공개 전에 불씨를
한 번 배정한다. 캐시 키의 여섯 번째 값은 불씨 플래그다. 반환은 deep copy다.
off의 기존 해시 12개와 on→off→on 변경, 소비자 변조 격리, 고정 불씨 범위를 검증했다.

- `feedback23_r1_static_cache_smoke: ok graph_cases=12 cache_hits=12 rng=12 mutation_isolation=12 font_invalidation=ok`
- `EMBER_BLUEPRINT seven_stages=1 flag_roundtrip=on_off_on immutable=1 seeded_once=1`

`run_stutter_f_probe.ps1 -SamplesOnly`는 `--ember-rules`와 함께 전달되며 상세 로그와
프레임 링을 끄고 샘플만 수집한다. `handle_round_restart`와 `_get_match_flow_deps`의
정규화 본문 해시는 최초 후보 기준과 동일하다. 두 보호 함수에 rev2 수정은 없다.

## 검증과 제한

- P1 수정 전 두 씰 RED, 수정 후 둘 다 GREEN. 정산 진입과 지연된 종료 콜백을 실제로 반증했다.
- 강제 각성을 포함한 종료 검증은 수정 전 쿠로미 RED, 수정 후 GREEN.
- R1 키에서 플래그를 제거하는 임시 반증은 RED, 복구 뒤 GREEN. 임시 변경은 남기지 않았다.
- 핵심 씰 묶음 4/4 GREEN. 보스·매치·F 회귀 묶음은 9/10 GREEN이며 아래 기존 연결 실패 하나를 분리했다.
- `stage8_minotaur_wiring_smoke`는 effects deps와 include-all reset deps의 두 단언이 실패한다.
  rev2 미노타우로스 변경을 제거해도 같은 두 오류다. 테스트·deps builder·ball deps는
  R1 기준과 동일하다. 현재 CI/pre-push 미등록 진단이다. 이번 종료 정책 회귀로
  분류하거나 범위를 넓혀 수정하지 않는다.
- 기존 `tower_ascent_rest_node_smoke` 40오류, `tower_reward_pick_upgrade_rework_smoke` 3오류는
  관제탑 및 rev1의 기준 재현으로 분리 유지한다. 이번에 전체 nightly를 다시 실행하지 않았다.
- 기존 보충 기록의 `stage4_ponk_illusion_ripple_smoke` 37오류도 기준 재현으로 분리된 상태다.
  [보충 인계 기록](rev1_supplement_report.md)은 rev2 수정 이전 증거로 보존하며 최종 소스를 대신 인증하지 않는다.
- 접촉 GDScript 38개 경고 0, graceful headless load 종료, CI/pre-push 437/437 일치, diff check 통과.
- 동시 프로세스가 있는 기능 증거는 `performance_accepted=false`이며 성능 착지 승인이 아니다.

## 최종 F 기능 검증

| 프로브 | 결과 | 실행 폴더 |
|---|---|---|
| `-SamplesOnly --ember-rules`, 반복 서브 30초 | 목표4/손실목표7, 187회 서브, 종료 직전 재준비1회, exit0/serious0 | `stutter_f_probe_battle_2292_20260907203550762` |
| `-SamplesOnly --ember-rules --diagnose-clear` | 4:0 확정 승리, 실제 승리 연출 수집, exit0/serious0 | `stutter_f_probe_battle_21676_20260907203730230` |
| Vulkan 불씨 경계 QA | 33검사 통과, 2020×1246 캡처6장, exit0/serious0 | `stutter_f_probe_ember_rules_19020_20260907203838357` |

두 실행은 `samples_only=true`, 측정 플래그 `battle_perf_log`/`battle_perf_samples`,
동시 Godot 0개로 끝났다. 자식 엔진 초기 우선순위 보정 이력과 측정 전 BelowNormal
게이트는 receipt에 보존한다. 전용 성능 수용 실험을 수행한 것은 아니므로
`performance_accepted=false`를 유지한다.

Vulkan에서는 보상 카드·경로·패배 정산 캡처를 직접 확인했다. 카드의 임시 원형 아이콘과
보스 초상 placeholder는 배치 2 미통합 상태로 남는다. 패배 패널 위의 원형 광원도
기존 보충 캡처와 같이 보여 전체 잔류 FX의 시각적 정리까지 인증하지 않는다.
QA 종료 시 기존 샘터 호스트를 fixture가 먼저 detach하는 제한
(`spring_host_pre_detached=true`, `production_shutdown_certified=false`)을 유지했다.
