# 선풍각 공용 히트스톱 SW-D 결과 (2026-09-10)

공용 짧은 히트스톱과 선풍각의 유도·비유도·5초 패들 폴백 결선을 완료했다.
기본 강도는 **60Hz 기준 6프레임(0.1초)**이며 겹침은 최대값이다.
필수 반증 5개와 복원 후 최종 게이트가 통과한 **후보**다. 메인 통합·푸시는 하지 않았다.

## 후보와 작업 공간

- 기준: `cb5d28ad78250c6a8c8c7a0b04943a67d02a27ff`
- 후보 브랜치: `codex/hitstop-owner-20260910`
- 재사용: `D:/claude_tmp/bosspong_v2_gate_45e53995`; 시작 시 index/worktree dirty 0 확인.
- 기존 `claude/vfx-v2-stage6-tetriser-20260908` ref는
  `8f43ddbf5b15120baac86f7d854d1c8a3e2bfbdb`로 보존했다.
- 새 worktree를 만들지 않았고 메인의 WIP, 사용자 Godot/editor, SW-C 트리를 변경하지 않았다.
  같은 트리의 검증 엔진은 순차 실행했다. 콘솔 런처와 실제 자식은 한 엔진 실행이다.

## 소유 경계와 적용 결정

[공용 계약](short_hitstop_contract.md)에 API·소유자·업데이트·리셋 경로를 기록했다.

`short_hitstop_state`는 남은 정지량만 소유하며 `round_flow_state`가 생성·보유한다.
기존 round deps와 프리웜을 사용하므로 새 전역 카운터나 시네마틱 프리즈 의존성이 없다.
프레임 흐름은 입구, 입력 직후, 공 접촉 직후에 정지를 확인한다. 타격이 발생한 틱의
나머지 업데이트를 막고, 처리한 게이트가 반환하여 유지·감소를 중복 실행하지 않는다.

공/플레이어/보스 이동과 스킬·전투 상태 타이머는 정지한다. 실제 오디오/피드백
쿨다운과 루프 동기화, 기존 공·충격·세린 파티클 수명은 계속 갱신한다.
독립 FX 호스트는 자체 수명 처리를 계속한다. 벽시계 기반 스킬 쿨다운과 발동 앵커는
정지한 물리 시간만큼 밀며, 소수 밀리초를 누적하여 6틱에 100ms를 보전한다.
정지 중 새 공 파티클/RNG 소비는 만들지 않는다. 공 보간 기준점도 현재 좌표로 고정하며
기존 `request_battle_redraw()` 콜백을 사용한다.

**5초 패들 폴백도 적용했다.** 해당 경로는 일반 바운스가 아니라 선풍각의 속도·곡선·보상
처리를 사용하는 단발 타격이며 같은 `apply_hit` 소비 가드에 합류한다.
유도·비유도·폴백 각각 요청 1회, 소비 후 재호출 0회와 빗나감 요청 0회를 검증했다.
일반 패들 바운스 경로에는 요청을 추가하지 않았다.

득점, 서브 준비/대기, 라운드 재시작, 게임 리셋, 인트로 경계 및 씬 퇴장/취소가 즉시 비운다.
온라인의 별도 시뮬레이션도 같은 소유자를 사용하며 호스트 양 패들/공, 클라이언트 예측과
스냅샷 재실행을 정지한다. 정지 스냅샷 보간을 차단하고 일반 전송 주기가 1Hz여도
정지/해제 6개 패킷을 보낸다. 패킷 필드 추가로 프로토콜은 **3**이며 양쪽 버전이 같아야 한다.
온라인 MVP에 없는 캐릭터 스킬 자체를 이식하거나 실제 원격 대전까지 검증한 것은 아니다.

## 최종 검증

모든 실행은 고유 로그, 명시적 `-AllowDuringPlay`, 호출자 및 실제 Godot 자식
BelowNormal 검증, `finally`의 호출자 우선순위 복원을 사용했다.
최종 스모크는 자식 20개/177회, warning 2개/20회, load 2개/194회,
Vulkan 2개/262회 우선순위 확인을 통과했다.

| 검증 | 결과 및 증거 |
| --- | --- |
| 집중·회귀 스모크 | [PASS=10 FAIL=0 TOTAL=10, WRAPPER_EXIT=0](qa_evidence/sw_d_20260910/final_smokes.txt) |
| 변경 .gd warning | [20개, 경고 0, WRAPPER_EXIT=0](qa_evidence/sw_d_20260910/final_warnings.txt) / [정확한 경로](qa_evidence/sw_d_20260910/final_warning_paths.txt) |
| Headless load | [graceful shutdown, WRAPPER_EXIT=0](qa_evidence/sw_d_20260910/final_load.txt) |
| 실제 Vulkan | [short_hitstop_visual_qa: ok, SWD_QA_OK exit=0, WRAPPER_EXIT=0](qa_evidence/sw_d_20260910/final_vulkan.txt) |
| CI/pre-push | [각 456개, 신규 테스트 각 1회, comm -3 차이 0](qa_evidence/sw_d_20260910/ci_lockstep.txt) |
| diff 검사 | 작업 diff 및 최종 staged diff의 `git diff --check` 통과 |

스모크 10개는 신규 `short_hitstop`, `viper_shadow_step_lockon`,
`viper_shadow_step_port`, `gameplay_loop_audio_cleanup`,
`battle_scene_frame_controller_modal_loop_audio`, `stutter_b_boot_warmup`,
`online_match_mvp`, `online_session_loopback`,
`runtime_perk_skill_cooldown_pause`, `character_info_skill_cooldown_pause`다.
집중 목록 비교가 nightly 전체 실행을 의미하지는 않는다.

생산 프레임 게이트의 공 좌표는 `(380,350)`으로 6틱 유지 후 7틱째 `(380,342)`로
이동했다. 플레이어·보스도 같은 기간 고정됐다. 오디오 갱신/루프 동기화는 각각 6회,
오디오·피드백 쿨다운은 `1.0 → 0.9`, 파티클 수명은 `20 → 14`였다.
스킬 프레임 타이머는 유지되고 발동/쿨다운 앵커는 정확히 100ms 이동했다.

## 필수 RED 반증

각 항목을 한 번에 하나씩 임시 변경하고 실제 저장소 래퍼로 실행했다.
아래 모두 `Smoke summary: PASS=0 FAIL=1 TOTAL=1`, `WRAPPER_EXIT=1`이고
자식 우선순위 검증은 True였다. 각 변경을 즉시 복원했으며 최종 10개 GREEN은 복원본이다.

| 임시 오류 | 검출한 로그 인용 |
| --- | --- |
| 겹침을 합산 | [ERROR: SWD-2 overlap uses max, never sum](qa_evidence/sw_d_20260910/red_overlap_priority.txt) |
| 유지 분기보다 앞에서 반환 | [ERROR: SWD-4 audio maintenance exactly six updates and loop syncs](qa_evidence/sw_d_20260910/red_maintenance_priority.txt); 오디오·피드백 쿨다운과 파티클 수명도 실패 |
| 감소를 1.0으로 고정 | [ERROR: SWD-5 rate-independent time hz=144 elapsed=0.041667](qa_evidence/sw_d_20260910/red_rate_priority.txt); 72Hz도 0.083333초로 실패 |
| 리셋 제거 | [ERROR: SWD-6 immediate reset: start_scoreboard_wait](qa_evidence/sw_d_20260910/red_reset_priority.txt); 리셋 7경로와 온라인 취소도 실패 |
| 선풍각 요청 제거 | [ERROR: SWD-7 exactly one six-frame request: homing](qa_evidence/sw_d_20260910/red_wiring_priority.txt); wave/paddle도 실패 |

## 72/144 FPS 제한의 실제 창 측정

렌더 프레임 수로 세지 않고 `delta * 60`으로 감소시켰다. 독립 물리율 검사는
60Hz 6틱/0.100000초, 72Hz 8틱/0.111111초, 144Hz 15틱/0.104167초였다.
후자의 차이는 마지막 물리 틱의 양자화이며 모두 0.1초 이상, 0.1초+1틱 이내다.

실제 창은 Godot 4.6.2/Vulkan mobile, 760×750, VSync off, 물리 60Hz다.
실제 main 씬의 셸 물리 진입점을 호출하고 입력 이벤트로 유도 타격을 일으켰다.
매 렌더 프레임의 현재/이전 공 좌표와 7틱째 이동 재개 시각을 기록했다.
일반 자동 물리 호출은 꺼서 같은 틱의 중복 실행을 방지했다.

| Engine.max_fps | 3회 정지 시간(ms) | 연속 렌더 관측 수 |
| --- | --- | --- |
| 72 | 96.467 / 96.325 / 96.557 | 7 / 7 / 7 |
| 144 | 100.308 / 103.648 / 103.481 | 14 / 15 / 15 |

[엔진 원문 로그](qa_evidence/sw_d_20260910/vulkan_engine.txt)에서 모든 시행의
틱 1~6과 연속 렌더 좌표는 `ball=(500.0,610.0)`,
`previous=(500.0,610.0)`이다. 7틱째 `(508.2214,595.9572)`로 재개했다.
관측 시간은 약 0.1초로 유지됐으며 144 FPS 제한에서 절반으로 줄어들지 않았다.
이는 타격 정지의 시간·렌더 증거이며 독점 성능 측정이나 모든 스테이지 QA는 아니다.

[72 캡처](qa_evidence/sw_d_20260910/hitstop_72.png)와
[144 캡처](qa_evidence/sw_d_20260910/hitstop_144.png)의 타격 위치/표현을 직접 확인했다.
캡처 readback은 위 시간 측정과 분리했다. 정지 증거는 단일 이미지가 아니라 연속 좌표 로그다.

## 해결한 환경 문제와 남은 범위

- 첫 Vulkan 실행은 누락된 `nekuring_cutin_anim` lossless import 캐시 때문에
  [실패](qa_evidence/sw_d_20260910/initial_vulkan_cache_failure.txt)했다.
  원본과 .import SHA256이 동일한 기존 트리에서 해당 7,043,102바이트 캐시와
  매칭 .md5만 복구했다. 소스/import 설정 변경이나 headless import는 없었다.
  [복구 영수증](qa_evidence/sw_d_20260910/cache_repair.json); 최종 검증 후 D: 여유 80.936GiB.
- 초기 검증 감시는 런처 종료와 readback이 겹친 상황에서
  [스모크 10개 통과 후 우선순위 게이트 실패](qa_evidence/sw_d_20260910/priority_monitor_exit_race.txt)를 남겼다.
  종료 여부를 재확인하고 살아 있는 프로세스의 마지막 우선순위/오류를 기록하도록
  보완한 후 위 최종 게이트를 다시 통과했다.
- 최종 Vulkan의 serious error는 0이다. 다만 map_seed 누락, Writhe preset,
  두 미등록 모듈 키, 종료 ObjectDB 경고가 남았다. 이들 비소유 경고는 수정하지 않았으며
  별도 baseline 실행으로 회귀 여부를 판정한 것은 아니다. Headless load에는 누수가 없었다.
- SW-C 변경 통합, 메인 landing, 푸시, nightly 전체 및 실제 원격 대전은 수행하지 않았다.
  요청된 SW-D 후보 게이트에 남은 차단 항목은 없다.

증거 사본은 UTF-8/LF와 줄 끝 공백 제거만 정규화했다.
[SHA256 목록](qa_evidence/sw_d_20260910/sha256.json)에 증거 파일 해시를 보관한다.
