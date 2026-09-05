# 배치 H 수정1 결과 — 중간 후보, 수락 미달

요청: `stutter_audit_0902_h_rev1_codex_handoff.md`.
기준 HEAD: `1f2a117e31679740ca4fa90b6832373b9eae99c5`.
후보 브랜치: `codex/stutter-h-rev1-1f2a117e3-20260905`.
편집: `D:\codex_tmp\bosspong_stutter_h_rev1_1f2a117e3`.
측정: 지정 게이트 `D:\codex_tmp\bosspong_g_gate_4e6817c99`, 위 HEAD + 후보 오버레이.

**전체 수락은 RED다.** 최종 3레그는 **579 / 636 / 641프레임**, **16.67 / 19.11 / 17.73초**다.
20초·p50·무오염 조건은 3/3, 600프레임 조건은 1/3이다. 빈손 프레임 20% 조건도 미달이다.
지시문의 1,000프레임 이하 중간 보고에 해당하는 후보이며, 착지·푸시는 하지 않는다.

## 1. 구현과 소유권

- 확정 연출 시트 요청 직후 같은 프레임에 `battle_entry_script_prewarm.gd`가 선택 캐릭터/스테이지 계획,
  결과 화면·서비스, 아이템 helper, 기존 7그룹 오디오 경로를 등록한다. 직접 전투 진입은 부트 step 0에서 등록한다.
- `boot_script_request_queue.gd`와 `ProjectResourceLoader` 오디오 큐는 각각 엔진 in-flight 8개다.
  등록·실제 제출·완료 프레임, cache hit, terminal get 횟수를 분리 기록한다.
  제출한 요청은 외부 캐시가 채워져도 terminal get 이전에 닫지 않는다. 취소·소비자 release/cache clear 이후에도 root pump가 회수한다.
- `ScriptInstanceCache`는 준비된 스크립트를 받아 쓰며 인스턴스는 기존 레지스트리별로 유지한다.
  부트 완료 시 전역 큐는 해제하고, 전투 warmup 인스턴스가 완료 스크립트를 보관하여 인트로로 미뤄진 결과 서비스도 재사용하게 한다.
  전투 종료 시 이 참조를 해제한다. 실제 최종 3레그 모두 종료 leak line 0이다.
- 완료 오디오는 기존 재사용 harvest worker에서 여러 스트림을 묶어 회수한다.
  메타데이터 구성은 `game_audio_setup_manifest.gd`로 옮겨 조기 등록과 정상 setup이 같은 7그룹을 사용한다.
  BGM 전체 풀은 포함하지 않으며 선택 스테이지 prime 경로를 유지한다.
- 대기 중 이미 준비된 active/mythic helper graph, 수호령/rail, perk, 선택 캐릭터의 순수 자산 준비를 진행한다.
  24ms deadline와 호출 상한을 사용한다. 자산 진행 라벨을 항목별로 보관하여 공유 라벨 변화가 가짜 진행으로 처리되지 않게 했다.
  update/ball/draw 완료 순서, owner/context 적용, 노드 부착, intro/PSO, 첫 redraw 장벽은 유지한다.
- 아이템 helper 95개의 공통 preload graph는 비동기로 읽는 별도 script bundle이다.
  스모크가 두 정본 helper registry와 경로 집합의 일치를 검사한다. 캐릭터별 runtime 목록과 stage lookahead는 warmup plan으로 이동했다.

`battle_resources.gd`는 수정하지 않았다. 본 트리의 타 세션 리팩터를 후보에 복사하지 않았다.
기존 H 텍스처 배치·선택 캐릭터 필터·fallback을 유지했고, FPS 설정이나 연출 길이를 변경하지 않았다.

## 2. 전후 3레그

Godot 4.6.2, Windows, RTX 5070, windowed Mobile/Vulkan. 모든 레그는 fresh process와 별도 userdata,
smasher champion S1, dwell 1초, attribution, `-StopAtWarmup`이다.
게이트 import 및 OS 파일 캐시는 재사용하며 OS 캐시를 비우는 실험은 하지 않았다.

| 조건 | 레그 ID (`stutter_g_` 뒤) | 프레임 | 벽시계 s | 전체 p50 ms | 최대 프레임 ms | companion |
|---|---|---:|---:|---:|---:|---:|
| HEAD | 49156_20260905110800739 | 2382 | 42.533 | 13.890 | 1321.487 | 0 |
| HEAD | 5988_20260905110854564 | 1632 | 28.524 | 13.890 | 855.583 | 0 |
| HEAD | 32028_20260905110931119 | 1661 | 28.873 | 13.891 | 787.607 | 0 |
| 최종 후보 | 21172_20260905130138234 | 579 | 16.667 | 13.987 | 3588.078 | 0 |
| 최종 후보 | 49840_20260905130202772 | 636 | 19.114 | 13.962 | 4176.749 | 0 |
| 최종 후보 | 40644_20260905130229735 | 641 | 17.727 | 13.919 | 3740.337 | 0 |

중앙값 기준 프레임 61.7%, 벽시계 38.6% 감소다. **최대 단일 로딩 프레임은 악화했다.**
후보의 가장 긴 프레임은 메뉴에서 main 씬으로 넘어오는 구간이다. 그 내부의 컴파일/씬 생성/초기화 기여도 분리는 미검증이다.
이를 24ms 작업 예산으로 완전히 제한했다고 주장하지 않는다. 예산은 협력식이며 단일 호출을 중간에 끊지 못한다.

최종 matrix: `stutter_g_matrix_19732_20260905130134631`.
원자료 루트: `D:\codex_tmp\bosspong_g_gate_4e6817c99\godot\.godot\codex_captures`.
분석/래퍼 로그: `D:\tmp\stutter_audit_0902\h_rev1_20260905`의 `release_matrix.log`,
`release_score.json`, `release_acceptance.json`, `before_after_score.json`.

## 3. H1-1 — 요청 시각과 대기

**0프레임은 큐 등록 시각이다. 모든 엔진 요청이 2프레임 안에 제출됐다는 뜻이 아니다.**
277개 script와 213개 audio를 한 번에 등록하고, 엔진 제출은 각각 8개 창으로 제한한다.
등록을 조기 요청으로 해석한 구현이다. 지시문을 “모든 엔진 API 호출 ≤2프레임”으로 해석하면 해당 조건은 미달이다.

| 최종 레그 순서 | 1 | 2 | 3 |
|---|---:|---:|---:|
| script/audio 최대 등록 프레임 | 0 / 0 | 0 / 0 | 0 / 0 |
| script/audio 최대 실제 제출 프레임 | 393 / 333 | 449 / 337 | 434 / 358 |
| script/audio 최대 완료 프레임 | 448 / 335 | 451 / 342 | 461 / 377 |
| script/audio peak in-flight | 8 / 8 | 8 / 8 | 8 / 8 |
| script/audio terminal get 수 | 158 / 206 | 158 / 206 | 158 / 205 |
| script/instance/audio status poll 합 | 23 | 49 | 87 |

동일 suffix 집계의 HEAD poll 합은 **473 / 325 / 374**다.
집계에는 기존 `loading.status_poll`뿐 아니라 새 admission 대기의 `pending.status_poll`도 포함한다.
라벨 이름이 바뀌었다는 이유로 대기를 0으로 처리하지 않는다. 서로 다른 서브스텝의 프레임은 겹칠 수 있다.

결과 화면 script는 세 레그 모두 엔진 제출 0, 완료 108 / 111 / 111프레임이다.
`battle_resources`는 세 레그 모두 이미 컴파일된 캐시에서 0프레임 완료여서 추가 엔진 요청이 없다.
Tower flow script는 제출 108 / 111 / 111, 완료 146 / 147 / 146이다.
HEAD의 `resource_script_wait_frames`도 이번 기준에서는 모두 0이었다. 관제탑의 다른 기준에서 측정한 280을 현재 HEAD의 전 값으로 재사용하지 않았다.

결과 화면 `use_sub_threads=true`는 명시적 `-HRev1Variant result_subthreads`로 시험했다
(`stutter_g_33908_20260905123257737`: 실제 flag true, submit 0, complete 104,
642프레임·17.788초). 같은 당시 구현의 false 3회는 complete 101 / 106 / 109,
641 / 610 / 654프레임·17.69 / 17.61 / 17.56초였다. 이 표본에서 true의 이득이 입증되지 않아 false를 유지했다.
이는 최종 코드의 true/false 3대3 통계 검증은 아니다. 초기 환경변수 직접 주입 시도는 래퍼가 변수를 지워
실제 false로 실행됐으므로 true 근거에서 제외했다.

## 4. H1-2 / H1-3 — 대기를 채운 작업과 남은 비용

실제 production warmup controller의 24ms 합성 대기 프레임에서 6ms 작업 4회,
useful work 26,301us를 관측했다. ≥60% 조건 GREEN이다. 작업 하나의 경계에서 멈추므로 소폭 초과할 수 있다.
ready-work fixture를 끄면 useful 0, calls 0, wrapper exit 1로 RED다.

| 실측 step 작업 <1ms | 레그 1 | 레그 2 | 레그 3 |
|---|---:|---:|---:|
| 빈손 / 분류 가능한 warmup 프레임 | 93 / 297 | 110 / 355 | 167 / 359 |
| 비율 | 31.31% | 30.99% | 46.52% |

**≤20%는 미달.** 분모는 controller 분류가 있는 프레임이며 메뉴/씬 생성 구간은 포함하지 않는다.
HEAD의 이 분류 항목은 계측되지 않아 전 값을 0으로 채우지 않았다. 큐 pump/렌더/물리 시간이 step 작업과 동일하다는 주장도 하지 않는다.

아래는 소비자 서브스텝의 프레임 수다. 후보는 `ready_cache.*`로 옮긴 생성·자산 작업까지 보수적으로 합산했다.
공통 비동기 script bundle의 약 100프레임 컴파일 대기는 별도 요청 표에 남아 있으므로, 이 표만 보고 콜드 비용 자체가 사라졌다고 해석하면 안 된다.

| 항목 | HEAD 3레그 | 후보 3레그 | 분해 / 조치 |
|---|---|---|---|
| ball_runtime_128 | 73 / 68 / 93 | 8 / 8 / 8 | sheet 준비 대기; 기존 H 배치와 준비 작업 중첩 |
| battle_scene_config | 70 / 65 / 6 | 1 / 1 / 1 | script/인스턴스 준비; 조기 script 요청 |
| mythic audio_router | 115 / 84 / 96 | 1 / 1 / 1 | 동적 helper script/생성 대기; 공통 비동기 graph + 준비된 helper 생성 |
| mythic context_builder | 92 / 80 / 80 | 1 / 1 / 1 | 위와 같음 |
| mythic throw_bonus | 100 / 59 / 73 | 1 / 1 / 1 | 위와 같음 |
| smasher_overdrive_state | 10 / 9 / 9 | 9 / 9 / 9 | 여러 소비자 + 자산 prewarm; 이번 HEAD에서는 131 재현 안 됨 |
| lingpet_rail_card | 102 / 76 / 76 | 59 / 51 / 61 | 여러 시트의 상태 대기; 요청 8개 lookahead, 잔여 비용 존재 |
| lingpet_egg_runtime | 108 / 62 / 64 | 55 / 60 / 91 | egg/afterglow/companion 등 자산 대기; 완료된 하위 작업만 진행 |
| runtime_perk_state | 88 / 61 / 58 | 6 / 6 / 6 | 여러 소비자 + 준비된 캐시 초기화 |

상위 첫 5개 소비자 스텝은 ≤30이다. rail·egg 전체 비용은 아직 ≤30이 아니다.
후보의 ball 항목 실제 작업 합은 114 / 129 / 118ms이며 이를 “8프레임 ×13.9ms”로 환산한 값과 혼동하지 않는다.

## 5. H1-4 — 분산과 메뉴 경합

`analyze_stutter_h_loading.py`는 레그별 서브스텝 frames/work_ms와 spread를 만들고 clean/contaminated 집단을 분리한다.
`inherited_and_baseline_variance.json`에는 기존 H의 companion 4 / 0 / 2 레그도 보존했다.
오염 레그 2개를 이번 clean 3대3 효과 계산에 넣지 않았다.

| 분산 항목 | HEAD 또는 후보 3레그 | 해석 범위 |
|---|---|---|
| HEAD audio group 0 stream16 loading poll | 127 / 0 / 3 | 작업 10.37 / 0 / 0.35ms인 준비 상태 대기 |
| HEAD battle_scene_config | 70 / 65 / 6 | script 준비/생성 시각 변동 |
| 후보 guardian_egg_assets.3 | 9 / 69 / 15 | 자산 준비 대기; spread 60 |
| 후보 guardian portrait capacity wait | 0 / 58 / 0 | 8개 텍스처 창의 admission 변동 |
| 후보 landing intro | 14 / 58 / 10 | 순서 장벽을 유지한 자산/프레임 대기 |

companion 0에서도 변동은 남는다. OS 파일 캐시·컴파일 락·GPU upload 각각의 인과 기여율은 이 계측으로 분리하지 못했다.

중간 구현에서는 script 요청을 확정 연출 시트보다 먼저 제출하여 메뉴가 247~255프레임으로 늘었다.
시트 요청을 먼저 내는 같은 프레임 내 순서 수정 후 최종 메뉴는 **146 / 147 / 146프레임**으로 돌아왔다
(HEAD 최초 battle pacing 표본 전 메뉴는 149 / 143 / 146프레임).
프로브는 boot flow를 거치지 않고 메뉴 씬에 직접 진입하므로 메뉴 cap 48, battle cap 72다.
중간 전체 p50 20.8ms를 FPS 설정 변경으로 가리지 않았다. 최종 전체 p50은 다시 13.92~13.99ms다.

## 6. 첫 사용·시각 확인과 기준 RED

F grenade S1 실제 획득 → 서브 → KEY_1 첫 사용, 각 fresh process / companion 0:

| 항목 | HEAD | 최종 후보 |
|---|---:|---:|
| active_runtime.grenade 실제 호출 | 1 | 1 |
| 첫 사용 leaf max | 0.147ms | 0.135ms |
| 별도 첫 사용 ring 프레임 | 139 | 144 |
| 첫 사용 samples의 컴포넌트 ≥250ms | 0 | 0 |
| 전체 로그의 playfield n<100 창 | 0 | 1 |
| 전체 로그의 playfield 미관측 창 | 13 | 10 |
| partial 창 Boundary proc max | 미관측 | 5.51ms |
| 전체 로그 ≥250ms label-window hits | 0 | 8 (전투 미관측 intro 창 1개, 중첩 라벨) |

정지 지표의 불완전한 창을 성능 GREEN 창으로 승격하지 않는다. 첫 사용 leaf ≤4ms는 확인했지만,
전체 아이템·캐릭터·스테이지 F 행렬과 사용자 실플레이는 미검증이다.
F 최종 로그: `f_final_grenade_capture.log`; raw leg `stutter_f_probe_battle_49180_20260905130011029`.

측정 samples/ring을 고정한 뒤 저장한 `final.png`를 직접 확인했다. 실제 Vulkan 전투/라운드 점수판,
필러·캐릭터·HUD가 렌더됐다. display owner가 창을 3072×1670으로 설정하여 캡처도 그 크기다.
760×750 출력 캡처 또는 전후 픽셀 동일성 검증으로 인증하지 않는다.

F S1 clear 하이라이트 경로는 후보와 HEAD 모두 `highlight never became active; no first-frame proof`,
wrapper exit 1 / serious 6으로 실패했다. 동일한 종료 RID/resource 오류도 양쪽에서 발생했다.
기준 leg `stutter_f_probe_battle_47388_20260905124721423`, 후보 leg `stutter_f_probe_battle_48480_20260905124451903`.
이는 기준 재현 RED로 분리하며 후보에서 수리하지 않았다. 하이라이트 첫 프레임 시각 증거는 없다.

## 7. 게이트와 판정

- focused: 새 요청 소유권/재진입/수명/실제 controller 스모크, 기존 H, ScriptInstanceCache,
  update plan, boot resources, result registry, 기존 E pacing, BGM, UI SFX, active prewarm, 메뉴 cancel GREEN.
  최종 새 스모크: `stutter_h_rev1_loading_requests_smoke: ok failures=0`,
  `Smoke summary: PASS=1 FAIL=0 TOTAL=1`, `All Godot smoke tests passed.`
- 역검증: ready-work off → useful 0 / failures 1 / wrapper exit 1;
  audio owner guard off → 외부 캐시 조기 완료·terminal get 누락 검출 / wrapper exit 1.
  각각 원복 후 GREEN. `red_ready_work.log`, `red_audio_owner.log`, `final_cached_reentry.log`.
- 인접 스모크 중 FakeActiveItemRuntime에 optional 메서드가 없는 경우의 호출 오류는 후보 수정 후 GREEN.
  문서에만 남고 실제 없는 `game_audio_setup_controller_owner_smoke.gd` 호출은 실행 실수로 분리했고,
  실제 존재하는 BGM/UI/boot 경로를 검증했다. 없는 테스트를 통과 목록에 넣지 않았다.
- touched warning scan: **17 scripts**, `Godot warning scan passed with no GDScript warnings.`
- headless load: `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.`
- `git diff --check`, analyzer self-test, `agent harness verification: ok`.
  CI/pre-push에 새 smoke 1개를 동일하게 등록했다. 전체 nightly suite를 실행했다는 뜻은 아니다.
- 최종 matrix: `STUTTER_G_MATRIX_COLLECTED exit=0 matrix=attribution legs=3 acceptance=diagnostic_only`.
  세 하위 wrapper 모두 `STUTTER_G_PROBE_OK exit=0 companion_events=0 acceptance=diagnostic_only exit_leaks=0`.
- 엄격 analyzer: **`H_REV1_ACCEPTANCE_EXIT=2`**, `acceptance_3_of_3=false`.

**확정:** 조기 큐 등록·8개 한도·요청 회수, 소비자 poll ≤150, 첫 5개 소비자 단계 ≤30,
합성 utilization, 20초/p50 3/3, 선택 캐릭터 필터, 대상 grenade 첫 사용.
**미달/유예:** 600프레임 3/3, 실측 빈손 ≤20%, 모든 엔진 제출 ≤2프레임의 문자 그대로의 조건,
3.59~4.18초 단일 main 진입 프레임, rail/egg 잔여 대기.
**기준 RED:** F clear 하이라이트 진입 실패와 종료 리소스 오류.
**미검증:** 장시간/전체 F 행렬, 사용자 한 판, 정확한 760×750 전후 픽셀, 컴파일/OS/GPU 경합의 독립 인과 분해.

후속 우선순위는 main 씬 전환의 load/instantiate 경계를 나누어 긴 프레임을 계측하고,
guardian portrait·egg·Stage 1 배경의 남은 텍스처 admission 대기를 줄이는 것이다.
프리웜을 첫 전투 사용으로 미루거나 장벽/연출/FPS를 바꿔 기준을 맞추지 않는다.
