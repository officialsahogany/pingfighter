# 지시문 끊김조사 0902 배치 B 수정 2차 — 부트 워밍업 잔여 단일 프레임 슬라이싱 + 결과화면 컴파일 겹치기

발행: 2026-09-02 관제탑. 후보 `43e057c82`(브랜치 `codex/stutter-b-rev1-20260902-9d1a289be`,
기준 `ce5b3e05a`) 검토 결과 **착지** (`999e4691f`). 스텝 11 정지는 잡혔고 벽시계도 줄었다.
그러나 부트 워밍업에는 여전히 0.25~2.9초짜리 단일 프레임이 남아 있어 로딩 화면이 뚝뚝 끊긴다.
이번 라운드는 그 잔여를 정리한다. 기준선은 `999e4691f` 이후 최신 HEAD.
격리 워크트리 `C:\Users\woduq\.codex\tmp\bosspong_stutter_b_rev1_9d1a289be` 를 최신 HEAD 로
갱신해 재사용하라. **본 트리 편집·통합·푸시 금지.**

## 관제탑 판정 근거

후보 보고의 "벽시계 33.5s → 48.1s 악화" 는 기각했다. 두 실행의 스텝 12~18 이 코드 변경과 무관하게
일괄 1.5~10배 느려져 있었다(신화 시네마틱 551→1,761ms, 탑 런타임 1,153→1,958ms, 레일 카드
55→933ms). 관제탑이 같은 워크트리에서 프로덕션 7파일 역패치를 교대 적용해 짝으로 재측정한 결과:

| 레그(따뜻한 캐시, 교대) | 벽시계 | 프레임 | 최대 단일 프레임 | >500ms | >100ms | p99 |
|---|---|---|---|---|---|---|
| 적용 전 1 | 28.95s | 1,485 | 973ms | 2 | 11 | 67.8ms |
| 적용 후 2 | 27.63s | 1,446 | 933ms | 2 | 9 | 59.0ms |
| 적용 전 2 | 28.44s | 1,467 | 990ms | 2 | 10 | 67.8ms |
| 적용 후 3 | 27.79s | 1,443 | 944ms | 2 | 9 | 68.2ms |
| 적용 전 3 | 30.69s | 1,514 | 962ms | 3 | 16 | 103.4ms |

적용 전 평균 29.4s → 적용 후 27.7s. 최대 프레임은 양쪽 모두 텍스처 sub_00·tower_ascent_runtime 로
B 와 무관. (콜드 캐시 첫 실행 43.1s 는 제외. 로그
`D:\tmp\stutter_audit_0902\probe_results\boot_warmup_headless_b_rev1_claude_*.log`.)

착지 후 본 트리 단독 헤드리스(LFS 실파일, WIP 포함, samples 플래그, 에디터 1개 동반):
벽시계 55.8s / 2,440 프레임, 최대 2,884ms, >1s 3, >500ms 5, >100ms 36, p99 137ms.
스텝 11 은 비블로킹 확인(`11.battle_startup_group` max 10.9ms, 대기 폴링 115~120 프레임).
로그 `boot_warmup_headless_main_after_b_rev1_1_20260902_130754883.log`.

착지 시 관제탑이 `stutter_b_boot_warmup_smoke` 의 실 레지스트리 레그를 두 곳 개정했다(본 트리에서
RED 였다): (1) 타이머 앞에서 `battle_perf_logger` 를 먼저 생성 — `run_boot_warmup_step` 이 스텝 작업
전에 로거를 resolve 하므로 콜드 생성 50~75ms 가 스텝 11 에 청구되고 있었다(분해 실험: 레지스트리
생성 18us·spec 13us·엔진 요청 20us·레지스트리 요청 0.9~2.8ms). (2) 준비 대기 타임아웃 30s → 180s —
결과화면 폐쇄(444 스크립트)를 콜드로 단일 로더 스레드에서 컴파일하면 본 트리 단독 10~17s, 에디터
경합 시 30s 를 넘긴다(생산에서는 스텝 0~10 이 대부분 캐시해 두어 약 2s). **이 콜드 컴파일 비용이
겹치기(요구 1)의 근거이자 폐쇄 축소의 근거다.**

## 잔여 정지 표 (본 트리 단독, 착지 후)

| 라벨 | max | 비고 |
|---|---|---|
| `02_texture_resources.sub_00` (`batch_detail.step_00_to_02.00_idle`) | **2,864ms** | 스텝 2 첫 텍스처 잡. 이름 라벨이 없어 무엇을 디코드하는지 불명. 6월 기준선부터 1.8~2.9s 상존 |
| `02_texture_resources.sub_69_smasher_void_phantom_skill_orb` | 894ms | 단일 텍스처 한 장이 0.9s |
| `17_stage_runtime_resources.11_tower_ascent_runtime` | **2,843ms** | 단일 스텝, n=1. 이전 실측 1.1~1.3s 에서 악화 |
| `08_audio_setup` | 892ms | sub_01 225ms + stream_12/24/28/00 각 ~200ms 가 한 프레임에 |
| `17_stage_runtime_resources.02_mythic_cinematic` | 649ms | C 수정1 이 스텝 17 로 옮긴 획득 시네마틱 호스트 생성 |
| `batch.step_00_to_00.00_idle` | 360ms | 스텝 0 진입 |
| `16_stage_intro_resources.01_ball_spawn_intro` | 301ms | |
| `10_finish_resources` | 260ms | |
| `17_stage_runtime_resources.04_perk_debug_deferred` / `05_character_info_prewarm` | 245ms / 245ms | |

후보 측 경합 로그에서만 보인 추가 후보(단독 재확인 필요): `10_lingpet_rail_card` 933ms,
`09_lingpet_runtime.lingpet.overflow_choice_icons` 726ms, `03_perk_overlay.overlay.unified_buttons`
351ms / `fusion_cold_boot` 331ms, `18_stage_clear_result_assets` 325ms, `12_modules_item_runtime.
01_mythic_item_runtime` 263ms, `19_pso_prewarmer` 152ms.

## B-rev2 요구

1. **결과화면 컴파일 겹치기.** 현재 스텝 11 은 결과화면 스크립트(444 스크립트 preload 폐쇄)가
   준비될 때까지 115~240 프레임(2~4초)을 아무 일도 하지 않고 양보한다. 요청을 앞당겨(스텝 1
   텍스처 시작 전, 또는 스텝 8 오디오 이후) 컴파일이 스텝 2~10 과 겹치게 하고 스텝 11 에서만
   준비를 기다려라. 조건: 겹치는 동안 스텝 2~10 의 동기 `load()` 가 로더/GDScriptCache 경합으로
   막히면 안 된다. 스텝 2~10 각 max 가 겹치기 전 대비 +50ms 이내임을 라벨로 증명하라.
   막히면 요청 시점을 옮기거나 폐쇄를 줄여라(`stage_clear_result_handler_registry.gd` 21방향
   preload 지연화 후보).
2. **단일 프레임 슬라이싱.** 목표: 단독 헤드리스 부트 워밍업 단일 프레임 ≤ 250ms. 위 표의
   6건(텍스처 sub_00·void_phantom orb·tower_ascent_runtime·audio_setup·mythic_cinematic·ball_spawn
   _intro/finish_resources)은 각각 원인을 먼저 확정하라(콜드 스크립트 컴파일인지, raw PNG/WAV
   디코드인지, 노드 트리 생성인지, 데이터 빌드인지). 그다음 스레드 선요청 / 잡 분할(프레임당 시간
   예산) / VRAM 압축 임포트 전환 중 맞는 수단을 골라라. 스텝 2 의 `sub_00` 은 먼저 **이름 라벨**을
   붙여 정체를 드러내라(다른 sub 는 이름이 있는데 첫 잡만 없다).
3. **오디오 스텝.** `08_audio_setup` 은 스트림 여러 개를 한 프레임에 디코드한다. 프레임당 스트림
   수 또는 시간 예산으로 나누고, 벤더 WAV 컨테이너 결함(GRT-036, `Not a WAV file … 'vers'` 38건)
   은 별도 목록으로 보고만 하라(이번 범위 밖).
4. **씰.** 슬라이싱마다 스모크 레그를 추가하라: 스텝별 "한 호출이 K 단계로 나뉜다" 와 예산 초과
   시 다음 프레임으로 넘어가는 레그, 그리고 원복 시 RED 인 반증 레그. `stutter_b_boot_warmup_smoke`
   에 겹치기 레그(스텝 11 도달 시 결과 스크립트가 이미 ready 인지)를 추가하라.
5. **측정 규율.** 관제탑 프로브 방식(`change_scene_to_file(main.tscn)` 후 `_is_boot_warmup_finished`
   까지 프레임 델타)으로 적용 전/후를 **같은 트리에서 교대 2회 이상** 재고 평균으로 비교하라.
   실행 직전 `tasklist | findstr Godot` 결과를 보고에 붙여 동반 프로세스를 기록하라. 워크트리는
   LFS 포인터 환경(PNG 실패 242건, WAV 실패 38건)이라 텍스처/오디오 슬라이싱의 절대값이 비대표다.
   `git lfs checkout` 으로 워크트리 실파일을 물질화한 뒤 재라(네트워크 fetch 불필요. 실패하면
   관제탑에 본 트리 재측정을 요청하라).
6. **락스텝** 은 HEAD 목록 기준으로 재작성하라. 새 스모크는 CI·pre-push 양쪽에 등재.

## 알려진 HEAD 결함 (B 범위 밖, 보고만)

클린 워크트리에서 `skill_cutin_overlay_host.gd` 가 HEAD 의 `skill_cutin_drive_renderer.gd` 에 없는
static 6종(`draw_magnum_grip_cutin`·`draw_hanryeongtan_cutin`·`draw_smasher_overdrive_cutin`·
`compute_*_slide_px` 3종)을 호출해 파스 에러 2건 + "Nonexistent function 'new'" 가 난다. DC 착지
`ee7b2d576` 이 호스트만 커밋하고 렌더러 WIP(+558줄)는 본 트리에만 있다. 측정 로그에서 이 오류는
무시하되 보고에 표기하라. 고치지 마라(DC 소유).

## 수용 기준

- 단독 헤드리스(교대 평균): 부트 워밍업 단일 프레임 ≤ 250ms, 벽시계 적용 전 대비 감소.
- 스텝 11 대기 프레임 ≤ 10(겹치기 효과), `11.battle_startup_group` max ≤ 50ms 유지,
  `step_17_to_18` ≤ 50ms 유지, 스텝 2~10 각 max 가 겹치기 전 대비 +50ms 이내.
- 표준 게이트 전체 GREEN(경고 스캔 focused, 관련 스모크, 헤드리스 로드, diff --check), 락스텝 동수.

## 보고 형식

적용 전/후 교대 표 + 라벨 max 표(위 잔여 표와 같은 라벨) + 동반 프로세스 기록 + 각 항목 원인 판정
한 줄. 격리 후보 커밋 tip 을 회신하라. 착지는 관제탑이 한다.
