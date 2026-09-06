# R7-B 낡은 씰 7종 갱신 검증 보고

**R7-B 수용 조건 충족:** 씰 7 GREEN, 의도된 반증 10 RED, 관련 오너 신규 RED 0. 오너 전체는 23 GREEN / 기존 5 RED이며, 전체 회귀 GREEN을 뜻하지 않는다.

- 기준 HEAD: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`.
- 격리 브랜치: `codex/r7b-stale-seals-20260906`.
- 격리 트리: `D:/worktrees/r7b-stale-seals-20260906`.
- 범위: 씰 7개와 보고·증거. 생산 코드, H 레인, CI/pre-push 등재 목록 변경 없음. 본 트리 편집·통합·푸시 없음. 착지는 관제탑 소유.
- 실제 후보 SHA는 최종 회신의 이 보고서를 포함한 브랜치 tip으로 식별한다.

## 씰별 변경과 전후·반증 로그

각 GREEN은 테스트 `ok`와 표준 래퍼 exit 0을 모두 만족한다. 각 반증은 래퍼 exit 1이며 파싱·자산 오류 없이 의도한 단언으로 실패했다. 임시 생산 코드 변경은 모두 복원했다.

| 씰 | 유지·보강한 계약 | 수정 전 / 최종 후 | 반증 |
|---|---|---|---|
| `gaksital_vision_fan_throw_smoke` | 실제 보스 windup 48.0 리터럴. 30·47프레임 생성 없음, 48프레임 정확히 1개. 실패 시 OOB 없이 단언 종료. | [RED](regression_repair_0906_r7b_evidence/before_gaksital_vision_fan_throw_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_gaksital_vision_fan_throw_smoke.log) | [reverse_fan_30](regression_repair_0906_r7b_evidence/reverse_fan_30_gaksital_vision_fan_throw_smoke.log) |
| `gaksital_vision_input_exclusivity_smoke` | Shift·해제 전 유지 입력은 준비·발동·패들 발사 모두 차단. 신선한 입력과 Vision 미장착 입력은 무료 준비 후 실제 접촉에서 발동·비용 1 지불. | [RED](regression_repair_0906_r7b_evidence/before_gaksital_vision_input_exclusivity_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_gaksital_vision_input_exclusivity_smoke.log) | [reverse_input_immediate](regression_repair_0906_r7b_evidence/reverse_input_immediate_gaksital_vision_input_exclusivity_smoke.log) / [reverse_input_discard](regression_repair_0906_r7b_evidence/reverse_input_discard_gaksital_vision_input_exclusivity_smoke.log) |
| `game_audio_lingpet_acquisition_audio_owner_smoke` | setup manifest의 투영 소유와 파사드 위임. 실제 6개 경로·순서·앞뒤 앵커 유지. 종료 시 재생 객체의 실제 해제도 확인. | [RED](regression_repair_0906_r7b_evidence/before_game_audio_lingpet_acquisition_audio_owner_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_game_audio_lingpet_acquisition_audio_owner_smoke.log) | [reverse_acquisition_facade](regression_repair_0906_r7b_evidence/reverse_acquisition_facade_game_audio_lingpet_acquisition_audio_owner_smoke.log) |
| `game_audio_stage7_akamu_audio_owner_smoke` | setup manifest의 투영 소유와 파사드 위임. 실제 6개 경로·순서·앞뒤 앵커 유지. | [RED](regression_repair_0906_r7b_evidence/before_game_audio_stage7_akamu_audio_owner_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_game_audio_stage7_akamu_audio_owner_smoke.log) | [reverse_akamu_facade](regression_repair_0906_r7b_evidence/reverse_akamu_facade_game_audio_stage7_akamu_audio_owner_smoke.log) |
| `mystic_dice_paddle_effect_smoke` | 부트→노드 완료→예산 스텝→icons-and-dice→호스트 보증 체인. 실제 씬 부착·중복 방지·드로어 동기·해제·재부트 검사 유지. | [RED](regression_repair_0906_r7b_evidence/before_mystic_dice_paddle_effect_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_mystic_dice_paddle_effect_smoke.log) | [reverse_dice_old_owner](regression_repair_0906_r7b_evidence/reverse_dice_old_owner_mystic_dice_paddle_effect_smoke.log) / [reverse_dice_missing_host](regression_repair_0906_r7b_evidence/reverse_dice_missing_host_mystic_dice_paddle_effect_smoke.log) |
| `tower_audition_build_smoke` | 4~7층 리터럴, 예약 위치 3·Dictionary 1·null 2, 반환 보스 1·ported·층 소유. 그래프 검증 전 슬롯 검사와 생성 실패 단언. | [RED](regression_repair_0906_r7b_evidence/before_import_repair_tower_audition_build_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_tower_final_tower_audition_build_smoke.log) | [reverse_tower_standins](regression_repair_0906_r7b_evidence/reverse_tower_standins_tower_audition_build_smoke.log) |
| `tower_noncombat_node_background_contract_smoke` | map/snapshot 실제 오너의 background-kind 해석. 경로 해석→프리웜→MAP_TRANSITION 순서와 저장 복구의 선택·현재 노드 프리웜 유지. | [RED](regression_repair_0906_r7b_evidence/before_tower_noncombat_node_background_contract_smoke.log) → [GREEN](regression_repair_0906_r7b_evidence/after_tower_noncombat_node_background_contract_smoke.log) | [reverse_background_old_kind](regression_repair_0906_r7b_evidence/reverse_background_old_kind_tower_noncombat_node_background_contract_smoke.log) / [reverse_background_late_prewarm](regression_repair_0906_r7b_evidence/reverse_background_late_prewarm_tower_noncombat_node_background_contract_smoke.log) |

타워 계약 근거: `3f03519f6bf1f629a8a797454d467c34ea4b30b2` 메시지의 층당 3개는 예약 위치다. `FLOOR_BOSS_SLOTS` 주석은 미출하 위치를 null로 유지하고 중복 stand-in을 금지하며, `get_floor_slots()`는 Dictionary만 투영한다. 따라서 4~7층의 플레이 가능 반환 배열은 1개다. 반증은 해당 커밋 이전의 실제 4층 shell 두 행을 복원했다. 현 맵 생성기가 이를 먼저 거부할 수 있어 슬롯 단언을 먼저 실행하고, 비어 있는 생성 결과도 명시적으로 실패 처리한다.

획득 오디오 씰의 종료 정리: 초기 수정안은 단언 통과 후 `AudioStreamGeneratorPlayback`이 간헐적으로 남았다. verbose 5회 중 2회에서 재현했고, [재현 로그 1](regression_repair_0906_r7b_evidence/acquisition_verbose_1_game_audio_lingpet_acquisition_audio_owner_smoke.log) / [재현 로그 5](regression_repair_0906_r7b_evidence/acquisition_verbose_5_game_audio_lingpet_acquisition_audio_owner_smoke.log)에 누수 타입을 기록했다. 무제한 헤드리스 프레임 3회 대신 약한 참조로 실제 재생 객체 해제를 최대 1초 안에 확인한다. 보강 후 독립 5회와 최종 오너 실행 모두 GREEN이며 `expect-zero-object-leaks`는 유지했다.

## 관련 오너 28종

- 수정 전: [28종 결과](regression_repair_0906_r7b_evidence/before_results.json)에 [자산 임포트 복구 후 3종 결과](regression_repair_0906_r7b_evidence/before_import_repair_results.json)를 적용한 기준선은 **16 GREEN / 12 RED**.
- 수정 후: [28종 결과](regression_repair_0906_r7b_evidence/after_results.json)와 [최종 타워 복원 후 확인](regression_repair_0906_r7b_evidence/after_tower_final_results.json)에서 **23 GREEN / 5 RED**, **신규 RED 0**.
- [자동 대조 요약](regression_repair_0906_r7b_evidence/verification_summary.json)은 28개 이름 일치, 대상 7개 GREEN, 반증 10개 exit·단언, 신규 RED 0을 확인한다.

| 남은 기존 RED | 최종 로그의 실패 |
|---|---|
| [game_audio_perk_fusion_combat_audio_owner_smoke](regression_repair_0906_r7b_evidence/after_game_audio_perk_fusion_combat_audio_owner_smoke.log) | 옛 prewarm 위임 위치 및 공유 stage tail setup 위치 단언. |
| [game_audio_smasher_skill_audio_owner_smoke](regression_repair_0906_r7b_evidence/after_game_audio_smasher_skill_audio_owner_smoke.log) | Smasher skill·Power Smash·voice의 옛 prewarm 위임 위치 단언. |
| [game_audio_volume_settings_smoke](regression_repair_0906_r7b_evidence/after_game_audio_volume_settings_smoke.log) | setup_step의 필수 stage BGM player 단언, 종료 시 ObjectDB/44 resources 잔존. |
| [mystic_dice_modal_commit_smoke](regression_repair_0906_r7b_evidence/after_mystic_dice_modal_commit_smoke.log) | D3 pending choice·sequence 소비와 다음 모달·최종 close/ramp 콜백 단언. |
| [tower_noncombat_node_background_retention_smoke](regression_repair_0906_r7b_evidence/after_tower_noncombat_node_background_retention_smoke.log) | rest 작업 완료와 ROUTE_AIM 복귀·playfield-flow 단계 단언. |

이 5개는 수정 전에도 RED였으며 이번 배치의 생산 오너 수리 범위에서 제외했다. 전체 nightly 실행은 이번 증거에 포함하지 않는다.

## 공통 게이트

- [변경 파일 워닝 스캔](regression_repair_0906_r7b_evidence/warnings_20260906165854.log): 7/7 scripts, GDScript warnings 0, 래퍼 exit 0.
- [헤드리스 로드](regression_repair_0906_r7b_evidence/load_20260906171000.log): graceful application shutdown 완료, 래퍼 exit 0.
- [git diff --check](regression_repair_0906_r7b_evidence/diff_check.log): exit 0.
- `measurement lane is busy`는 WAIT로 처리했다. 플래그가 사라진 뒤 재시도했고 실패 수에 넣지 않았다. 저장소 래퍼의 AllowDuringPlay·BelowNormal·고유 로그 정책을 사용했다.

## H 레인 회신

[b13911a97 기준 새 H 실행](regression_repair_0906_r7b_evidence/h_prepared_stutter_h_loading_frame_count_smoke.log)은 **GREEN, 래퍼 exit 0**이다. H 테스트·오너 수정은 없다.

| leg | 관측 | 판정 |
|---|---|---|
| 아이템 init | 207 frames, 21 helpers, done=true, cap=72 | GREEN |
| smasher 요청 창 | done=true, 5 frames, peak_pending=24 | GREEN |
| viper 요청 창 | done=true, 15 frames, peak_pending=24, Viper calls=22 | GREEN |
| 실제 배치 소유 | 3 sheets, terminal harvest 4 frames, plain limit=8 | GREEN |
| 독립 스케줄러 | independent=4 / serial=6 frames | GREEN |

현재 기본 sized-request 창의 상한은 24이며 두 캐릭터 모두 지켰다. 초기 실행은 누락된 Viper terminal texture 때문에 RED였지만 아이템 init·요청 창 단언은 통과했다. 필요한 원본과 임포트를 준비한 새 실행으로 자산 오류도 해소했다. 이 회신은 H 기능 스모크 결과이며 전체 H 성능 수용 판정은 범위 밖이다.

## 트리 위생과 크기

`GIT_LFS_SKIP_SMUDGE=1`로 생성했고 필요한 원본만 로컬 LFS 객체 SHA-256과 대조해 실체화했다. 임포트 캐시 복사·worktree lock은 사용하지 않았다. 초기 포인터 임포트의 `valid=false` 메타데이터는 필요한 경로부터 기준 설정으로 복구해 정상 임포트를 생성했고, 나머지 자동 메타데이터 변경도 복원했다. 생성 캐시·UID·임시 반증·래퍼 진단 토글은 커밋에서 제외했다.

커밋 전 2026-09-07T02:17:14.567030+09:00 측정: **7.258 GB (6.759 GiB), 7,257,869,554 bytes**. 공유 Git 객체 저장소를 제외한 격리 트리 파일 합계다. [측정과 최종 7개 소스 SHA-256](regression_repair_0906_r7b_evidence/source_tree_manifest.json).
