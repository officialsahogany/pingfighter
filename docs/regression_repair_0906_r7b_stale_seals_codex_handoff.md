# 지시문 R7-B — 9/3 이후 의도된 변경에 낡은 씰 7종 갱신 (+ stutter_h 씰 1건은 H 레인 회신)

- 발행: 관제탑 2026-09-06. 기준 HEAD 는 발행 시점 최신(`836a807da` 이후). 락스텝은 **커밋본 기준 불변**.
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에 커밋하라.** 트리 위생 규칙(skip-smudge·캐시 복사 금지·lock 금지) 유지.
- 배타 측정 레인 플래그(`D:\tmp\stutter_audit_0902\LANE_BUSY.flag`)가 있으면 Godot 를 띄우는 게이트를 미루고 기다려라.

## 배경

9/6 클린 HEAD 전체 스모크(`docs/regression_run_0906_evidence/`)에서 9/3 기준선 PASS → HEAD RED 로 바뀐 것 중, **본 트리(WIP 포함)에서도 RED**
인 8건을 커밋 단위로 귀속했다. 7건은 **오너의 의도된 변경**(피드백22·수리R9·배치 H·FB6-9·스크립트 이벤트 프레임워크)에 씰 기대값이
따라가지 않은 것이다. 생산 배선은 8건 모두 온전했다. 즉 런타임 회귀가 아니라 **씰 부채**다.

| # | 씰 | RED 원인 (의도된 변경) | 원인 커밋 |
|---|---|---|---|
| 1 | `gaksital_vision_fan_throw_smoke` | `stage1_gaksital_fan_throw_skill_state.gd` `WINDUP_FRAMES` 30→48 (ED-1, 0.8초 정지 투척 클립). 씰은 30프레임만 진행 후 `fans[0]` 읽음 → OOB | `8c47a4eee` |
| 2 | `gaksital_vision_input_exclusivity_smoke` | `smasher_overdrive_state.gd` 가 RMB 즉시 발동 → arm 후 패들 바운스 발동으로 바뀜. `update_input` 결과에 `activated` 없음(`armed` 만) | `93350c065` |
| 3 | `game_audio_lingpet_acquisition_audio_owner_smoke` | 프리웜 투영이 `game_audio.gd` → `game_audio_setup_manifest.gd` 로 분리. 씰이 파사드 텍스트에서 `get_prewarm_stream_paths()` 호출을 grep | `80af9c6de` |
| 4 | `game_audio_stage7_akamu_audio_owner_smoke` | 위와 동일 메커니즘 | `80af9c6de` |
| 5 | `mystic_dice_paddle_effect_smoke` | `_ensure_mystic_dice_paddle_fx_host` 호출이 `prewarm_runtime_perk_overlay_resources_step` 본문 밖(`_finish_runtime_perk_overlay_icons_and_dice`)으로 이동. 씰은 스텝 본문 추출로 검사 | `80af9c6de` → `1a7a4fa24` |
| 6 | `tower_audition_build_smoke` | `tower_ascent_boss_registry.gd` 4~7층 stand-in 이 `null` 자리표시로 바뀜, `get_floor_slots()` 가 Dictionary 만 세어 1 반환. 씰은 3 기대 | `3f03519f6` |
| 7 | `tower_noncombat_node_background_contract_smoke` | `_resolve_modal_kind_for_graph_node` → `_resolve_background_kind_for_graph_node` 개명. 프리웜 순서는 온전, 씰이 옛 이름 grep | `52222507a` |

**제외(회신만):** `stutter_h_loading_frame_count_smoke` — `1f2a117e3` 이 후보 blob 기준으로 RED 인 채 착지한 씰(기준선엔 파일 자체가 없음).
본 트리 `battle_resources.gd` WIP 는 `request_texture_threaded_batch` 호출이 0 이라 라이브도 RED. **H 레인 소유** — 이 배치에서 건드리지 말고
"어느 leg 가 RED 인지(peak_pending 창 / 아이템 init)" 만 로그로 보고하라.

## 요구

1. 씰 7종을 **의도된 변경의 계약에 맞춰** 갱신하라. 각 씰이 원래 검증하던 성질(예: #1 부채 스폰 타이밍, #2 해제 후 신선한 코드 입력 가능,
   #3·4 프리웜 경로 투영의 소유, #5 FX 호스트 생성 소유자, #6 층당 슬롯 수 계약, #7 프리웜이 MAP_TRANSITION 보다 먼저) 을 **새 계약에서 같은
   강도로** 검증해야 한다. 단순 삭제·완화 금지. 텍스트 grep 씰(#3·4·5·7)은 이동한 실제 오너 파일을 읽도록 대상 파일을 바꿔라.
2. 리터럴 기대값 유지(소스 상수를 읽어 자기참조로 만들지 말 것). #1 은 48 을 리터럴로, #6 은 "Dictionary 슬롯 1 + null 2" 인지 "3 슬롯" 계약이
   무엇인지 `3f03519f6` 메시지·`get_floor_slots` 주석에서 확정해 그 계약을 단언하라.
3. **반증 레그**: 각 씰에서 원인 커밋 이전 동작(예: `WINDUP_FRAMES` 30, `activated` 반환, 파사드 안 grep)을 임시 토글로 되돌리면 RED 가 나야 한다
   (GRT-040 공허 GREEN 금지). 토글은 커밋하지 마라.
4. 씰 7종 전/후 로그, 변경 파일 워닝 스캔, `git diff --check`. 관련 오너 스모크(`gaksital_*`, `smasher_overdrive_*`, `game_audio_*`,
   `mystic_dice_*`, `tower_audition_*`, `tower_noncombat_*`) 신규 RED 0.
5. **격리 브랜치에 커밋하고 tip 을 보고하라.** 트리 크기(GB)도.

## 수용 기준

- 7 씰 GREEN + 각 반증 레그 RED 로그, 관련 오너 스모크 신규 RED 0, 씰 강도 유지 설명, stutter_h 회신.

## 보고 형식

씰별 (변경 요약 / 전후 로그 / 반증 로그) 표 / 오너 스모크 결과 / stutter_h 회신 / 트리 크기 / 후보 tip.
