# 지시문 끊김조사 0902 배치 B 수정 4차 — 잔여 단일 수확·생성 호출(0.3~1.4초) 분할

발행: 2026-09-02 관제탑. 수정 3차 후보 `098b65ff1` 은 **착지**했다(`bec41e2ad`). 프레임 수는 적용 전
이하로 돌아왔고(−13%), 스텝 11/16/18 프레임 기준도 통과했다. 그러나 단일 호출 하나가 통째로 예산을
넘기는 자리가 남아 부트 워밍업 최대 프레임은 아직 0.5~1.5초다. 이번 라운드는 그 호출들을 쪼갠다.
기준선은 `bec41e2ad` 이후 최신 HEAD. 격리 워크트리 `C:\Users\woduq\.codex\tmp\bosspong_stutter_b_rev1_9d1a289be`
를 최신 HEAD 로 갱신해 재사용하라. **본 트리 편집·통합·푸시 금지.**

## 착지 시 관제탑이 손댄 것 (참고)

- `game_audio_setup_controller.gd` 요청 루프의 8ms 예산 게이트를 제거했다. 요청은 싸고 겹침이 목적인데
  경합 시 첫 요청이 8ms 를 넘으면 두 번째 요청이 다음 프레임으로 밀려 오너 스모크
  `game_audio_setup_controller_owner_smoke`(본 트리 미추적 WIP) 의 "두 콜드 스트림 겹침" 레그가 깨졌다.
  수확 루프만 예산을 쓴다. 그 스모크의 소스 씰 1줄도 시간 예산 계약으로 바꿨다(미커밋).
- `battle_resources.gd` 의 `get_transition_texture_prewarm_debug_label` 은 본 트리 WIP 가 같은 이름의
  함수를 컨트롤러 위임형으로 갖고 있어 워크트리에는 WIP 판만 남겼다(HEAD 에는 후보 판). WIP 착지 시
  HEAD 판과 충돌하니 그 소유자가 합친다. 후보는 이 파일을 더 건드리지 마라.

## 잔여 정지 (본 트리, 경합: 플레이 세션 AboveNormal + 에디터 + 타세션 스모크 2개, 77.9s/3,607 프레임)

| 라벨 | max | 성격 |
|---|---|---|
| `17_stage_runtime_resources.02_mythic_cinematic` | 871ms | 획득 시네마틱 호스트 생성. v2 파일은 본 트리 미커밋 리팩터라 후보에서 제외됐고, runtime 쪽 `prewarm_runtime_nodes_step` duck-typing 만 있다 |
| `17_stage_runtime_resources.11_tower_ascent_runtime` (`module=tower_ascent_flow_owner phase=instance` 414ms) | 516ms | 스크립트 인스턴스 생성 자체가 0.4초 |
| `17_stage_runtime_resources.03_perk_overlay.icon_renderer.job_390.guardian_portrait` | 376ms | imported texture 한 장 수확 |
| `17_stage_runtime_resources.12_stage1_han_miryang_prologue` | 358ms | 단일 호출 |
| `13_modules_update_runtime.prewarm_update.28_effects_deps.finalize` | 355ms | 단일 호출 |
| `17_stage_runtime_resources.05_character_info_prewarm` | 343ms | n=41 중 1회 |
| `08_audio_setup.sub_00.stream_08` | 1,397ms(앞선 실행) | WAV 한 스트림의 `load_threaded_get` 수확 |

후보 측 보고(에디터만 동반)의 잔여: `step08 stream_22` 2,387ms, `step10_finish_resources` 1,621ms,
`step18.asset_13_player_victory_sheet` 740ms, `step18.result_box_fx_done` 724ms.

## B-rev4 요구

1. **수확 비용의 정체.** `load_threaded_get()` 한 번이 0.7~2.4초인 스트림/텍스처는 스레드가 디코드를
   끝내지 못한 채 메인 스레드가 마무리(finalize)를 떠안는 경우다. 각 항목에 대해 (a) 스레드 상태가
   `THREAD_LOAD_LOADED` 인지 확인한 뒤에만 수확하는지, (b) WAV 는 GRT-036 결함으로 재파싱이 일어나는지,
   (c) 텍스처는 raw PNG 디코드가 메인에서 도는지를 라벨로 가르고, 원인별로 고쳐라(LOADED 전 수확 금지,
   결함 WAV 는 인테이크 정리 목록 보고, raw 는 imported 우선).
2. **생성 비용 분할.** `tower_ascent_flow_owner` 인스턴스 0.4초, 신화 시네마틱 호스트 0.87초,
   effects_deps.finalize 0.36초, han_miryang_prologue 0.36초는 생성/초기화 함수 내부를 단계 함수로 쪼개
   예산 배칭에 태워라(수정 3차의 `SUBSTEP_TIME_BUDGET_USEC` 패턴). 신화 시네마틱은 v2 파일을 건드리지
   말고 runtime 이 호스트 생성을 나누는 방향으로.
3. **씰.** 항목마다 "한 호출 ≤ 250ms" 가 아니라 "한 호출이 K 단계로 나뉘고 예산 소진 시 다음 프레임" 레그
   + 원복 RED. `stutter_b_boot_warmup_smoke` 의 프레임 수 상수는 그대로 유지(프레임 인플레이션 금지).
4. **측정.** `git lfs checkout` 후 같은 트리 교대 2회 이상, 스텝별 프레임 표 + 라벨 max 표, 동반 프로세스
   기록. 워크트리 LFS 포인터 상태로 잰 텍스처/오디오 수치는 무효다.

## 수용 기준

- 총 프레임 ≤ 수정 3차 착지 기준(교대 평균) × 1.05, 벽시계 ≤ 기준.
- 단독 헤드리스(LFS 실파일) 단일 프레임 ≤ 250ms, >100ms 프레임 수 ≤ 기준.
- 표준 게이트 GREEN, 락스텝 동수, `battle_resources.gd`·`mythic_item_acquisition_cinematic_v2.gd`·
  `skill_cutin_drive_renderer.gd` 미포함.

## 보고 형식

교대 표 + 스텝별 프레임 표 + 라벨 max 표 + 항목별 원인 한 줄. 격리 후보 tip 회신. 착지는 관제탑이 한다.
