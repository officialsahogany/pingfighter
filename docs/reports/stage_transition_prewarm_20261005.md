# 층 전환 프리웜 수리·씰·반증 — 2026-10-05

상태: **review_pending**. 비트맵 동기 로드와 미완 요청의 캐시 정리 대기는
수리했다. 전체 단계 50ms 기준, 전체 장면 진입, 진입 예산은 승인 완료가 아니다.

- 기준: `3ab357fa0381653ae6e141ab38579626b6cf843c`.
- 브랜치: `codex/stage-transition-prewarm-20261005`.
- 격리 트리: `F:/codex_tmp/bosspong_stage_transition_20261005`.
- 본 트리 파일 편집·통합·푸시 없음. 본 트리 HEAD는 작업 도중 다른 세션에 의해
  `2989755c97958b3bfcdd13bc27a2ecad6e20ab68`로 진행했다. 이 후보의 기준은 바꾸지 않았다.
- 소스와 `.import`가 일치하는 에셋만 별도 캐시에 준비했다. 원본 에셋 변경은 커밋하지 않는다.

## 변경과 소유 경로

`battle_boot_resource_prewarm_controller` → `stage3_actor_renderer` →
`stage3_playfield_renderer` → `stage3_center_seal_rig`를 유지했다.
리그의 네 텍스처는 기존 LoadingCursor를 통해 호출별로 기다리고, 마지막 텍스처와
체커 굽기를 서로 다른 호출로 분리한다. `L1_DISABLE_PREWARM_SLICING=1`에서는
기존 네 번의 동기 로드를 유지한다. `is_ready()`와 누락 리소스의 null 계약은 유지한다.

LoadingCursor의 새 선택 인수 `wait_for_completion=true`는 정상적인 필수 그림이
디스크 경합으로 1800ms를 넘었다는 이유로 null 확정되는 것을 막는다. 메인 스레드에서
대기하지 않으며, 누락 임포트·종단 실패는 기존 null 계약으로 끝난다. 기존 선택 에셋의
기본 1800ms 제한은 바꾸지 않았다.

같은 동기 병목이 계측된 연묘·옥토선자 시트, 사격 비트맵 7종, 옥토선자 거울 원판,
플레이어 구름도 기존 캐시와 소비 경로를 유지하며 커서로 준비한다. 거울 문구의 폰트
준비는 언어별로 나눴다. 포웅귀는 텍스처 굽기와 노드 준비를 별도 호출로 나누고
각 조각 이름을 기록한다. 절차 이미지·셰이더의 제작 알고리즘은 수정하지 않았다.

2층은 트레이, 카드 커서, 투사체 커서, flare를 분리해 라벨을 내보낸다. 트레이의
간헐적 446ms/투사체 1035ms는 이번 격리 계측에서 재현하지 못했다. 따라서 트레이의
공용 로더 대기 정책을 원인으로 확정하거나 변경하지 않았다.

GRT-005 감사에서 기존 `_drain_threaded_texture_prewarm()`이 캐시 정리 중 미완
요청에도 `load_threaded_get()`을 호출하는 것을 확인했다. 이제 미완 요청을 detach하고
기존 레지스트리가 종단 회수를 소유한다. 완료된 요청의 회수 경로는 유지한다.

## 유효 계측

Godot 4.6.2, RTX 5070, Vulkan Forward Mobile, 1920×1080. 수치는 각 소유자의
**최대 단일 프리웜 호출 ms**다. 실제 컨트롤러/렌더러를 호출하는 집중 프로브이며,
전체 전투 장면의 BattlePerf 결과는 아니다. 사용자 세션이 실행 중이고 OS 캐시를
비우지 않았으므로 독점 실행 성능이나 일정한 개선율을 주장하지 않는다.

| 소유자 | Headless 기준 | Headless 수정 | Vulkan 기준 | Vulkan 수정 |
|---|---:|---:|---:|---:|
| playfield | 869.003 | 9.191 | 262.475 | 8.335 |
| player | 33.951 | 48.266 | 37.687 | 37.006 |
| 연묘 boss | 554.710 | 0.170 | 587.537 | 0.154 |
| variant boss | 1130.933 | **70.316** | 1024.126 | **129.838** |
| Alice mirror | 45.986 | 20.571 | 82.538 | 47.782 |
| skill effects | 20.449 | 15.487 | 14.430 | 23.802 |
| commando firearm | 342.402 | 3.591 | 47.697 | 28.650 |

2층은 수정본만 계측했다. Headless 카드/투사체 최대 0.504/0.117ms,
Vulkan 0.420/0.078ms. 프로브의 `-Baseline`은 3층 소유자만 기준 소스로 바꾸므로
그 실행의 2층 수치를 수정 전 값으로 사용하지 않는다.

남은 50ms 초과는 포웅귀 `ghost_flame` 굽기(Headless 70.316ms, Vulkan 81.215ms),
`plush_paw` 굽기(Vulkan 60.906ms), `node_pipeline`(Vulkan 129.838ms)이다.
한 조각 내부의 절차 베이크/노드 생성 분할은 별도 Claude VFX 소유 영역으로 남긴다.
따라서 전 구간 50ms 수용 기준은 **미달**이다.

유효 원본은 `godot/.godot/stage_transition_evidence/` 아래
`baseline_complete_imports_headless`, `candidate_complete_imports_headless`,
`baseline_complete_imports_vulkan`, `candidate_complete_imports_vulkan`의
`measurements.json`, `wrapper.log`, `godot.log`다. 네 실행 모두 wrapper exit 0과
`stage_transition_prewarm_probe: ok`, 리그 네 장의 CompressedTexture2D 준비를 확인했다.

이전 `before_*`/`after_*` 실행은 비교에서 제외했다. 초기 캐시에 ASTC가 빠져
기준 로더의 모든 dest_files 검사에서 원본 PNG 대체 경로가 선택됐기 때문이다.
해당 에셋의 모든 플랫폼 임포트를 채운 뒤 위 네 실행을 다시 수행했다.

Vulkan의 `playfield.png` 두 장은 1920×1080, **상이 픽셀 0건**이다. 실제 playfield
draw를 호출한 첫 프레임에서 중앙 봉인 그림을 육안 확인했다. 이는 바닥/리그 집중
증거이며, 전체 첫 전투 프레임이나 본 트리의 WIP 수채화까지 승인하는 증거는 아니다.

## 씰과 반증

- `stage_transition_prewarm_smoke`: 생산 컨트롤러→actor→playfield→rig 호출;
  관계없는 여섯 actor 소비자만 준비 완료 스텁으로 둔다. 정확한 생산 리그 메서드를
  계측해 호출마다 동기 로드 0, 여러 프레임에 걸친 완료, 네 장 non-null,
  정상/역행/누락 계약을 검사한다. 구름 캐시와 호스트 준비도 실제 경로로 검사한다.
- 같은 씰이 생산 `clear_caches()`와 `clear_caches_except()`를 실행한다. 네이티브
  status/get 경계만 미완 요청으로 계측해 동기 get 0과 detach 소유권을 검사한다.
- 정상 종료: `STAGE_TRANSITION_CLEANUP sync_gets=0 detached=true`,
  `STAGE_TRANSITION_SEAL calls=32 sync_loads=0 plates=4 failures=0` 및 wrapper PASS.
- 리그 역주입: `STAGE_TRANSITION_PREWARM_REVERSE=1` → wrapper exit 1,
  `calls=14 sync_loads=4 plates=4 failures=2`; 첫 호출 동기 로드와 준비 시점 단언 RED.
- 정리 역주입: `STAGE_TRANSITION_CLEANUP_REVERSE=1` → wrapper exit 1,
  `sync_gets=1 detached=false`, failures=3; 두 캐시 정리 경로의 소유권/비동기 단언 RED.
- 두 반증 모두 `SCRIPT ERROR` 0건. 원본 파일을 역패치하거나 본 트리를 바꾸지 않았다.
- `l1_loading_texture_cursor_smoke`는 오래된 외부 소유자를 배출하지 않는 것,
  선택 에셋 만료, 필수 에셋의 비차단 대기, metadata 작업 정리를 검사한다.
- 추가 집중 GREEN: 중앙 봉인, 바닥 이음새, 옥토선자 14시트/361셀,
  근두운 렌더 소비자. 마지막 `.gd` 23개 warning scan GREEN.
- CI/pre-push 702개 목록이 일치하며 새 씰을 양쪽에 등록했다. diff check GREEN.
  전체 nightly는 실행하지 않았다.

증거 로그: `final_green_bundle.log`(wrapper PASS=6 FAIL=0), `seal_final.log`,
`reverse_rig_final.log`, `reverse_cleanup_final.log`, `final_all_warnings.log`.
전체 load 재검사 로그는 `headless_load_acceptance.log`다.
초기 검사 어댑터 컴파일 실패와 기존 동기 로드 횟수 단언 실패는 수정 후 재검증했다.
`l1`의 기존 8ms wall-clock 단언도 다중 검사 경합 중 한 번 실패했으며 이후 통과했다.

## 미완 검증과 인계

- `run_headless_load_check.ps1`: 네이티브 exit 0이어도 임포트/리소스 오류가 있어
  wrapper RED. loading ink와 선택 화면 등 이 작업 외 에셋의 LFS 포인터/캐시 누락이다.
- `stage3_yeonmyo_highframe_sprite_smoke`: 자체 단언은 ok지만, 간접 로딩한 스매셔
  스킬 orb 등에서 임포트 오류가 나 wrapper RED. 본 트리의 에셋이 기준 커밋과 달라
  그 캐시를 빌리지 않았다. 전체 묶음 GREEN으로 합산하지 않는다.
- `battle_scene_stage_transition_loading_smoke`: 링펫 affinity reset 단언 두 건 RED.
  이 테스트와 직접 생산 owner `battle_scene_match_event_driver`는 기준과 동일하다.
  그 별도 실패를 이번 비트맵 수리에 섞어 고치지 않았다.
- `run_stage3_wide_vulkan_qa.ps1 -Resolutions @('1920x1080') -Variants @('yeonmyo')`:
  전체 장면은 다수의 미준비 오디오/캐시 때문에 wrapper RED. 유효한 전체 진입
  BattlePerf/첫 전투 프레임 증거는 아직 없다.
- `run_entry_loading_budget.ps1 -Legs 3 -LegTimeoutSec 180`: 3회 모두 리소스 오류와
  timeout, 유효 leg 0/3, `verdict=INCOMPLETE`, `read_mib=NA`,
  `quiet_cpu_seconds=NA`. 변화량 산출 불가. 2036MiB 상한과 예산 파일은 변경하지 않았다.
  원본: `entry_budget/summary.json`.

본 트리 WIP 수채화용 변경은 별도
[stage_transition_floor_wip_20261005.patch](stage_transition_floor_wip_20261005.patch)에 있다.
현재 본 트리 대상 `git apply --check --unidiff-zero`만 통과했고 실제 적용·런타임
검증은 하지 않았다. 패치의 끝 문맥을 생략했으므로 적용 시에도 `--unidiff-zero`가 필요하다.
이 후보의 커서/라벨 변경을 통합한 뒤 관제탑이 해당 헝크를 적용해야 한다.

집중 프로브 재실행: `godot/tools/run_stage_transition_prewarm_probe.ps1`
(`-Baseline`, `-Vulkan` 선택). `-Baseline`은 지정 기준 소스만 private `.godot` 아래로
Git export해 후보 파일을 변경하지 않는다. 실험 전에 기준과 일치하는 모든 플랫폼
임포트를 준비해야 한다. 각 실행은 BelowNormal, `-AllowDuringPlay`, 고유 로그를
사용하고 호출자 priority를 finally에서 복원한다.

통합 전 남은 조건은 정확한 기준 에셋으로 전체 load/연묘/실장면/예산 검증,
포웅귀 잔여 호출 50ms 이하, WIP 바닥 적용 후 첫 프레임 검증이다.

## 관제탑 통합 메모 (2026-10-05)

검토에서 착지를 막은 결함 하나를 고쳐 함께 착지했다. 후보의 `wait_for_completion=true`는
`max_msec=0`이라 상한이 없었다. 층 전환 로딩 화면에는 최대 시간이 없으므로, 읽기 작업자 하나가
멈추면 로딩 바가 끝없이 멈춘다(로더 주석의 81·86·92% 플라토 신고와 같은 종류). 이제 필수 그림은
1800ms 선택 기한을 넘어서도 기다리되 `REQUIRED_TEXTURE_DEADLINE_MSEC`(30초, 로더가 적어 둔 긴 대기
단계)에서 끝나고, 그 뒤에는 기존 null 계약을 따른다. `l1_loading_texture_cursor_smoke`에 30초 상한
다리를 더했다. 후보 기준 `3ab357fa0`에서 착지 시점 HEAD로 옮길 때 충돌은 없었다.
포웅귀 잔여 호출(129.8ms)은 절차 굽기라 관제탑이 후속으로 나눈다.
